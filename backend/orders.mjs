import { createHash, randomBytes } from 'node:crypto';

export class Problem extends Error {
  constructor(status, code, product = null) {
    super(code);
    Object.assign(this, { status, code, product });
  }
}

const hash = (value) => createHash('sha256').update(value).digest();
const validId = (value) => typeof value === 'string' && /^[a-z0-9][a-z0-9_-]{0,31}$/.test(value);
const validPrice = (value) => Number.isInteger(value) && value >= 1 && value <= 10_000_000;
const compareItems = (a, b) => a.product < b.product ? -1 : a.product > b.product ? 1 : 0;

export function validateOrder(key, body) {
  if (typeof key !== 'string' || !/^[a-f0-9]{64}$/.test(key) || !body ||
      !validId(body.pickup) || !Array.isArray(body.items) ||
      body.items.length < 1 || body.items.length > 20) {
    throw new Problem(400, 'invalid');
  }
  const seen = new Set();
  const items = body.items.map((item) => {
    if (!item || !validId(item.product) || seen.has(item.product) ||
        !Number.isInteger(item.quantity) || item.quantity < 1 || item.quantity > 10 ||
        !validPrice(item.priceMinor)) throw new Problem(400, 'invalid');
    seen.add(item.product);
    return { product: item.product, quantity: item.quantity, priceMinor: item.priceMinor };
  }).sort(compareItems);
  return { pickup: body.pickup, items, intent: hash(key),
    fingerprint: hash(JSON.stringify([body.pickup, items])) };
}

const labels = (en, tr) => ({ en, tr });
const pickup = (row) => ({
  id: row.pickup_id ?? row.id,
  name: labels(row.name_en ?? row.pickup_name_en, row.name_tr ?? row.pickup_name_tr),
  date: row.pickup_date,
  slot: row.slot ?? row.pickup_slot,
});

export function createOrders(pool) {
  async function catalogue() {
    const [rows] = await pool.execute(`
      SELECT w.id, w.name_en, w.name_tr, w.pickup_date, w.slot,
             p.id AS product, p.name_en AS product_en, p.name_tr AS product_tr,
             p.unit_en, p.unit_tr, p.image_key, i.price_minor, i.stock
      FROM pickup_windows w
      LEFT JOIN inventory i ON i.pickup_id = w.id
      LEFT JOIN products p ON p.id = i.product_id
      WHERE w.enabled = 1 AND w.order_until > UTC_TIMESTAMP()
      ORDER BY w.pickup_date, w.slot, w.id, p.position, p.id
    `);
    const windows = new Map();
    for (const row of rows) {
      if (!windows.has(row.id)) windows.set(row.id, { ...pickup(row), products: [] });
      if (row.product) windows.get(row.id).products.push({
        id: row.product, name: labels(row.product_en, row.product_tr), unit: labels(row.unit_en, row.unit_tr),
        image: row.image_key, priceMinor: row.price_minor, available: row.stock,
      });
    }
    return { windows: [...windows.values()], currency: 'TRY' };
  }

  async function replay(connection, order) {
    const [[record]] = await connection.execute('SELECT * FROM orders WHERE intent_hash = ?', [order.intent]);
    if (!record) return null;
    if (!record.request_hash.equals(order.fingerprint)) throw new Problem(409, 'intentMismatch');
    const [rows] = await connection.execute(
      'SELECT * FROM order_lines WHERE order_id = ? ORDER BY product_id', [record.id],
    );
    return { code: record.id, pickup: pickup(record), totalMinor: record.total_minor, currency: 'TRY',
      items: rows.map((row) => ({
        product: row.product_id, quantity: row.quantity, priceMinor: row.price_minor,
        name: labels(row.name_en, row.name_tr),
      })),
    };
  }

  async function submit(order) {
    const connection = await pool.getConnection();
    try {
      // A completed intent can be replayed even after a pickup window closes.
      const existing = await replay(connection, order);
      if (existing) return { receipt: existing, created: false };
      await connection.beginTransaction();
      const [[window]] = await connection.execute(`
        SELECT *, enabled = 1 AND order_until > UTC_TIMESTAMP() AS open
        FROM pickup_windows WHERE id = ? FOR SHARE
      `, [order.pickup]);
      if (!window) throw new Problem(409, 'closed');
      const code = randomBytes(16).toString('hex');
      try {
        await connection.execute(`
          INSERT INTO orders (id, intent_hash, request_hash, pickup_id, pickup_name_en, pickup_name_tr, pickup_date, pickup_slot)
          VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        `, [code, order.intent, order.fingerprint, order.pickup, window.name_en, window.name_tr, window.pickup_date, window.slot]);
      } catch (error) {
        if (error.code !== 'ER_DUP_ENTRY') throw error;
        await connection.rollback();
        const repeated = await replay(connection, order);
        if (repeated) return { receipt: repeated, created: false };
        throw error;
      }

      if (!window.open) throw new Problem(409, 'closed');
      const items = [];
      let total = 0;
      for (const item of order.items) {
        const [[entry]] = await connection.execute(`
          SELECT i.stock, i.price_minor, p.name_en, p.name_tr
          FROM inventory i JOIN products p ON p.id = i.product_id
          WHERE i.pickup_id = ? AND i.product_id = ? FOR UPDATE OF i
        `, [order.pickup, item.product]);
        if (!entry || entry.stock < item.quantity) throw new Problem(409, 'soldOut', item.product);
        if (entry.price_minor !== item.priceMinor) throw new Problem(409, 'priceChanged', item.product);
        await connection.execute(
          'UPDATE inventory SET stock = stock - ? WHERE pickup_id = ? AND product_id = ?',
          [item.quantity, order.pickup, item.product],
        );
        await connection.execute(`
          INSERT INTO order_lines (order_id, product_id, quantity, price_minor, name_en, name_tr)
          VALUES (?, ?, ?, ?, ?, ?)
        `, [code, item.product, item.quantity, entry.price_minor, entry.name_en, entry.name_tr]);
        total += item.quantity * entry.price_minor;
        items.push({ ...item, name: labels(entry.name_en, entry.name_tr) });
      }
      await connection.execute('UPDATE orders SET total_minor = ? WHERE id = ?', [total, code]);
      await connection.commit();
      return {
        created: true,
        receipt: { code, pickup: pickup(window), currency: 'TRY', totalMinor: total, items },
      };
    } catch (error) {
      await connection.rollback();
      throw error;
    } finally {
      connection.release();
    }
  }

  return { catalogue, submit };
}
