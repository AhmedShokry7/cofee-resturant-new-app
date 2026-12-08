#!/usr/bin/env node
// Streams deterministic, synthetic New Coffee-shaped JSONL fixtures; never reads production data.
import { createWriteStream, mkdirSync } from 'node:fs';
import { once } from 'node:events';
import path from 'node:path';

const arg = name => { const i = process.argv.indexOf(`--${name}`); return i < 0 ? null : process.argv[i + 1]; };
const customers = Number(arg('customers') ?? 1000);
const out = path.resolve(arg('out') ?? '.tmp/loadtest/synthetic');
const seedInput = Number(arg('seed') ?? 20261208) >>> 0;
if (!Number.isSafeInteger(customers) || customers < 1 || customers > 1000000) throw new Error('customers must be between 1 and 1,000,000');
mkdirSync(out, { recursive: true });
let state = seedInput || 1;
const random = () => { state ^= state << 13; state ^= state >>> 17; state ^= state << 5; return (state >>> 0) / 4294967296; };
const int = n => Math.floor(random() * n);
const writers = new Map();
function emit(table, row) {
  let stream = writers.get(table);
  if (!stream) { stream = createWriteStream(path.join(out, `${table}.jsonl`), { encoding: 'utf8' }); writers.set(table, stream); }
  if (!stream.write(`${JSON.stringify(row)}\n`)) return once(stream, 'drain');
}
const counts = Object.create(null);
async function row(table, value) { await emit(table, value); counts[table] = (counts[table] ?? 0) + 1; }

for (let i = 1; i <= 10; i++) await row('branches', { id: i, name: `Synthetic branch ${i}`, city: ['Riyadh', 'Jeddah', 'Dammam'][i % 3], active: true });
for (let i = 1; i <= 20; i++) await row('categories', { id: i, name: `Synthetic category ${i}` });
for (let i = 1; i <= 200; i++) await row('products', { id: i, category_id: 1 + (i % 20), name: `Synthetic coffee ${i}`, price_minor: 700 + (i % 2400), active: true });
for (let i = 1; i <= 50; i++) await row('coupons', { id: i, code: `SYNTH${String(i).padStart(3, '0')}`, discount_percent: 5 + (i % 25), active: true });
for (let branch = 1; branch <= 10; branch++) for (let product = 1; product <= 200; product++) await row('inventory', { id: (branch - 1) * 200 + product, branch_id: branch, product_id: product, quantity: 10 + int(500) });
const orderCount = customers * 3;
for (let i = 1; i <= customers; i++) {
  await row('customers', { id: i, email: `customer-${i}@example.invalid`, display_name: `Synthetic Customer ${i}`, created_at: new Date(Date.UTC(2022 + (i % 5), i % 12, 1)).toISOString() });
  if (i % 10 === 0) await row('subscriptions', { id: i / 10, customer_id: i, plan: ['basic', 'plus'][i % 2], status: 'active' });
  for (let j = 0; j < 2; j++) await row('notifications', { id: i * 2 + j, customer_id: i, kind: ['order_update', 'loyalty'][j], read: j === 1 });
  for (let j = 0; j < 3; j++) {
    const orderId = (i - 1) * 3 + j + 1;
    await row('orders', { id: orderId, customer_id: i, branch_id: 1 + (i % 10), status: ['completed', 'preparing', 'delivered'][j], created_at: new Date(Date.UTC(2024 + (j % 3), i % 12, 1)).toISOString() });
    for (let k = 0; k < 1 + (i + j) % 4; k++) await row('order_items', { id: `${orderId}-${k + 1}`, order_id: orderId, product_id: 1 + ((i * 7 + j * 11 + k) % 200), quantity: 1 + ((i + k) % 3) });
    await row('loyalty_transactions', { id: orderId, customer_id: i, order_id: orderId, points: 5 + ((i + j) % 40) });
  }
  for (let j = 0; j < 3; j++) await row('marketing_events', { id: `${i}-${j}`, customer_id: i, event: ['app_open', 'catalog_view', 'search'][j], occurred_at: new Date(Date.UTC(2024 + (j % 3), i % 12, 1)).toISOString() });
}
for (const stream of writers.values()) { stream.end(); await once(stream, 'finish'); }
const manifest = { generated_at: new Date().toISOString(), seed: seedInput, customer_count: customers, order_count: orderCount, files: counts, output_directory: out, synthetic_only: true };
await (await import('node:fs/promises')).writeFile(path.join(out, 'manifest.json'), `${JSON.stringify(manifest, null, 2)}\n`);
console.log(JSON.stringify(manifest, null, 2));
