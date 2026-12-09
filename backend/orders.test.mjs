import assert from 'node:assert/strict';
import { randomBytes } from 'node:crypto';
import { once } from 'node:events';
import { test } from 'node:test';
import { createOrders } from './orders.mjs';
import { createApi, createPool } from './server.mjs';

const key = () => randomBytes(32).toString('hex');
const tomatoes = { product: 'tomatoes', quantity: 1, priceMinor: 150 };
const bread = { product: 'bread', quantity: 1, priceMinor: 100 };

async function start(t, orders) {
  const server = createApi(orders);
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  t.after(() => new Promise((resolve) => server.close(resolve)));
  const url = `http://127.0.0.1:${server.address().port}`;
  return {
    get: (path) => fetch(url + path),
    async place(body, intent = key()) {
      const response = await fetch(url + '/orders', {
        method: 'POST', headers: {
          'Content-Type': 'application/json', 'Idempotency-Key': intent,
        },
        body: JSON.stringify(body),
      });
      return { status: response.status, body: await response.json() };
    },
  };
}

test('rejects malformed payloads before accessing the database', async (t) => {
  const api = await start(t, { submit: () => assert.fail('Unexpected submit') });
  const valid = { pickup: 'harbor', items: [tomatoes] };
  for (const [body, intent] of [
    [null],
    [valid, 'bad-key'],
    [{ ...valid, items: [] }],
    [{ ...valid, items: [tomatoes, tomatoes] }],
    [{ ...valid, items: [{ ...tomatoes, quantity: 11 }] }],
    [{ ...valid, items: [{ ...tomatoes, priceMinor: 1.5 }] }],
    [{ ...valid, extra: 'x'.repeat(9000) }],
  ]) {
    const result = await api.place(body, intent);
    assert.equal(result.status, body?.extra ? 413 : 400);
    assert.equal(result.body.code, 'invalid');
  }
  assert.equal((await api.get('/health')).status, 200);
  assert.equal((await api.get('/missing')).status, 404);
});

test('MySQL checkout and catalogue', { skip: process.env.BASKET_LIVE_TEST !== '1' }, async (t) => {
  assert.ok(['127.0.0.1', 'localhost', '::1'].includes(process.env.MYSQL_HOST ?? '127.0.0.1'));
  const pool = createPool();
  const owned = [];
  t.after(async () => {
    try {
      for (const id of owned) {
        await pool.execute('DELETE l FROM order_lines l JOIN orders o ON o.id = l.order_id WHERE o.pickup_id = ?', [id]);
        await pool.execute('DELETE FROM orders WHERE pickup_id = ?', [id]);
        await pool.execute('DELETE FROM inventory WHERE pickup_id = ?', [id]);
        await pool.execute('DELETE FROM pickup_windows WHERE id = ?', [id]);
      }
    } finally {
      await pool.end();
    }
  });
  const api = await start(t, createOrders(pool));
  async function window(breadStock, tomatoStock) {
    const id = `test-${randomBytes(10).toString('hex')}`;
    await pool.execute(`INSERT INTO pickup_windows VALUES
      (?, 'Test window', 'Çeri domates', UTC_DATE() + INTERVAL 3 DAY, '10:00–12:00', UTC_TIMESTAMP() + INTERVAL 1 DAY, 1)`, [id]);
    owned.push(id);
    await pool.execute('INSERT INTO inventory VALUES (?, ?, ?, ?), (?, ?, ?, ?)',
      [id, 'bread', 100, breadStock, id, 'tomatoes', 150, tomatoStock]);
    return id;
  }
  async function inventory(id) {
    const [rows] = await pool.execute('SELECT stock FROM inventory WHERE pickup_id = ? ORDER BY product_id', [id]);
    const [[orders]] = await pool.execute('SELECT COUNT(*) AS count FROM orders WHERE pickup_id = ?', [id]);
    return { stock: rows.map(({ stock }) => stock), orders: orders.count };
  }

  await t.test('exposes the available window and preserves Turkish labels', async () => {
    const id = await window(2, 2);
    const result = await api.get('/catalogue');
    assert.equal(result.status, 200);
    const { currency, windows } = await result.json();
    assert.equal(currency, 'TRY');
    const entry = windows.find((item) => item.id === id);
    assert.equal(entry.name.tr, 'Çeri domates');
    assert.equal(entry.products.find((item) => item.id === 'tomatoes').available, 2);
  });

  await t.test('exactly one of two competing buyers gets the last item', async () => {
    const id = await window(0, 1);
    const payload = { pickup: id, items: [tomatoes] };
    const results = await Promise.all([api.place(payload), api.place(payload)]);
    assert.deepEqual(results.map((item) => item.status).sort(), [201, 409]);
    assert.equal(results.find((item) => item.status === 409).body.code, 'soldOut');
    assert.deepEqual(await inventory(id), { stock: [0, 0], orders: 1 });
  });

  await t.test('replays the same key and canonical basket after the pickup closes', async () => {
    const id = await window(4, 4);
    const intent = key();
    const payload = { pickup: id, items: [bread, tomatoes] };
    const repeated = { ...payload, items: [tomatoes, bread] };
    const results = await Promise.all([api.place(payload, intent), api.place(repeated, intent)]);
    assert.deepEqual(results.map((item) => item.status).sort(), [200, 201]);
    assert.deepEqual(results[0].body, results[1].body);
    assert.equal(results[0].body.totalMinor, 250);
    await pool.execute('UPDATE pickup_windows SET order_until = UTC_TIMESTAMP() WHERE id = ?', [id]);
    assert.deepEqual(await api.place(payload, intent), { status: 200, body: results[0].body });
    assert.equal((await api.place({ ...payload, items: [bread] }, intent)).body.code, 'intentMismatch');
    assert.equal((await api.place(payload)).body.code, 'closed');
    assert.deepEqual(await inventory(id), { stock: [3, 3], orders: 1 });
  });

  await t.test('rolls back changes when a later line sells out or changes price', async () => {
    const soldOut = await window(2, 0);
    const changed = await window(2, 2);
    const results = await Promise.all([
      api.place({ pickup: soldOut, items: [tomatoes, bread] }),
      api.place({ pickup: changed, items: [{ ...tomatoes, priceMinor: 151 }, bread] }),
    ]);
    assert.deepEqual(results.map((result) => [result.status, result.body.code]),
      [[409, 'soldOut'], [409, 'priceChanged']]);
    assert.deepEqual(await inventory(soldOut), { stock: [2, 0], orders: 0 });
    assert.deepEqual(await inventory(changed), { stock: [2, 2], orders: 0 });
  });
});
