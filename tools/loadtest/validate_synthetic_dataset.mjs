import { createReadStream } from 'node:fs';
import { createInterface } from 'node:readline';
import path from 'node:path';

const directory = path.resolve(process.argv[2] ?? '.tmp/loadtest/synthetic');
async function* rows(name) {
  const input = createInterface({ input: createReadStream(path.join(directory, `${name}.jsonl`)), crlfDelay: Infinity });
  for await (const line of input) if (line) yield JSON.parse(line);
}
const customers = new Set();
for await (const row of rows('customers')) customers.add(row.id);
const orders = new Set();
for await (const row of rows('orders')) {
  if (!customers.has(row.customer_id)) throw new Error(`order ${row.id} references missing customer ${row.customer_id}`);
  orders.add(row.id);
}
let orderItems = 0;
for await (const row of rows('order_items')) {
  if (!orders.has(row.order_id)) throw new Error(`order item ${row.id} references missing order ${row.order_id}`);
  orderItems++;
}
let loyaltyTransactions = 0;
for await (const row of rows('loyalty_transactions')) {
  if (!customers.has(row.customer_id) || !orders.has(row.order_id)) throw new Error(`loyalty transaction ${row.id} has invalid references`);
  loyaltyTransactions++;
}
console.log(JSON.stringify({ customers: customers.size, orders: orders.size, order_items: orderItems, loyalty_transactions: loyaltyTransactions, foreign_keys: 'valid' }, null, 2));
