import { readFileSync } from 'node:fs';
import { createServer } from 'node:http';
import { pathToFileURL } from 'node:url';
import mysql from 'mysql2/promise';
import { Problem, createOrders, validateOrder } from './orders.mjs';

export function createPool(env = process.env) {
  if (!env.MYSQL_USER || !env.MYSQL_PASSWORD || !env.MYSQL_DATABASE) {
    throw new Error('Set MYSQL_USER, MYSQL_PASSWORD and MYSQL_DATABASE.');
  }
  return mysql.createPool({
    host: env.MYSQL_HOST ?? '127.0.0.1', port: Number(env.MYSQL_PORT ?? 13316),
    user: env.MYSQL_USER, password: env.MYSQL_PASSWORD, database: env.MYSQL_DATABASE,
    connectionLimit: 8, queueLimit: 32, dateStrings: true, connectTimeout: 5000,
    ...(env.MYSQL_TLS === '1' && { ssl: {
      rejectUnauthorized: true,
      verifyIdentity: true,
      ...(env.MYSQL_CA_FILE && { ca: readFileSync(env.MYSQL_CA_FILE, 'utf8') }),
    } }),
    ...(env.MYSQL_RSA_PUBLIC_KEY_FILE && {
      serverPublicKey: readFileSync(env.MYSQL_RSA_PUBLIC_KEY_FILE, 'utf8'),
    }),
  });
}

async function parse(request) {
  if (request.headers['content-type']?.split(';')[0] !== 'application/json') {
    throw new Problem(415, 'invalid');
  }
  const chunks = [];
  let bytes = 0;
  for await (const chunk of request) {
    bytes += chunk.length;
    if (bytes > 8192) throw new Problem(413, 'invalid');
    chunks.push(chunk);
  }
  try { return JSON.parse(Buffer.concat(chunks).toString('utf8')); }
  catch { throw new Problem(400, 'invalid'); }
}

export function createApi(orders) {
  return createServer({ headersTimeout: 7000, requestTimeout: 18000 }, async (req, res) => {
    const send = (status, value) => {
      if (res.destroyed) return;
      res.writeHead(status, { 'Content-Type': 'application/json; charset=utf-8',
        'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' });
      res.end(JSON.stringify(value));
    };
    try {
      if (req.method === 'GET' && req.url === '/health') return send(200, { ok: true });
      if (req.method === 'GET' && req.url === '/catalogue') return send(200, await orders.catalogue());
      if (req.method === 'POST' && req.url === '/orders') {
        const order = validateOrder(req.headers['idempotency-key'], await parse(req));
        const result = await orders.submit(order);
        return send(result.created ? 201 : 200, result.receipt);
      }
      return send(404, { code: 'missing' });
    } catch (error) {
      if (error instanceof Problem) return send(error.status, { code: error.code, product: error.product });
      return send(503, { code: 'unavailable' });
    }
  });
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const pool = createPool();
  const api = createApi(createOrders(pool));
  api.listen(Number(process.env.BASKET_PORT ?? 8791), process.env.BASKET_BIND ?? '127.0.0.1',
    () => console.log('Producer Basket API is listening.'));
  for (const signal of ['SIGTERM', 'SIGINT']) {
    process.once(signal, () => api.close(() => pool.end()));
  }
}
