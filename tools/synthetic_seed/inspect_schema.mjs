// Inventory the captured hosted schema before generating a synthetic dataset.
// This utility has no database connection and never writes hosted data.
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { resolve, dirname } from 'node:path';

const source = resolve(process.argv[2] ?? '.tmp/verified-recovery-20261208-113203/schema.sql');
const output = resolve(process.argv[3] ?? 'tools/synthetic_seed/table_coverage.csv');
const sql = readFileSync(source, 'utf8');
const appSchemas = new Set([
  '_ops', '_reset_backup', 'ai', 'analytics', 'catalog', 'content', 'core',
  'delivery', 'engagement', 'floor', 'hr', 'identity', 'inventory', 'kitchen',
  'loyalty', 'marketing', 'notifications', 'orders', 'payments', 'public',
  'reservations', 'subscriptions', 'websites',
]);
const systemRe = /(?:^|_)(?:audit|logs?|queue|jobs?|receipt|attempt|rate_limit|migration|security_incident|event_outbox|cache|search|snapshot|idempotency)(?:_|$)/i;
const referenceRe = /(?:role|permission|setting|configuration|config|template|preset|definition|tax|status|provider_connection|knowledge_version)/i;
const quote = value => `"${String(value).replaceAll('"', '""')}"`;
const implemented = new Map([
  ['core.branches',['branches_zones',5]],
  ['core.delivery_zones',['branches_zones',20]],
  ['core.delivery_zone_branches',['branches_zones',20]],
  ['catalog.categories',['catalog_120',12]],
  ['catalog.products',['catalog_120',120]],
  ['catalog.option_groups',['options_branch_pricing',3]],
  ['catalog.option_values',['options_branch_pricing',10]],
  ['catalog.product_option_groups',['options_branch_pricing',300]],
  ['catalog.branch_product_pricing',['options_branch_pricing',600]],
  ['catalog.bundles',['commercial_bundles',15]],
  ['catalog.bundle_items',['commercial_bundles',30]],
  ['catalog.product_images',['image_mapping',120]],
  ['marketing.coupons',['commercial_marketing',30]],
  ['marketing.campaigns',['commercial_marketing',20]],
  ['identity.profiles',['people',1000]],
  ['identity.staff_members',['people',40]],
  ['identity.staff_roles',['people',40]],
  ['orders.delivery_representatives',['people',15]],
  ['orders.orders',['orders',5000]],
  ['orders.order_items',['orders',5000]],
  ['orders.order_status_history',['orders',5000]],
  ['kitchen.tickets',['derived_order_trigger',5000]],
  ['kitchen.ticket_items',['derived_order_item_trigger',5000]],
  ['subscriptions.plans',['plans',15]],
  ['subscriptions.subscriptions',['subscriptions',100]],
  ['subscriptions.customer_product_subscriptions',['personal_packages',150]],
  ['subscriptions.customer_product_subscription_items',['personal_packages',150]],
  ['orders.carts',['carts',250]],
  ['orders.cart_items',['carts',250]],
  ['engagement.product_reviews',['reviews',500]],
  ['ai.assistant_conversations',['ai_conversations',100]],
  ['ai.assistant_messages',['ai_conversations',200]],
  ['loyalty.loyalty_accounts',['loyalty',1000]],
  ['loyalty.loyalty_transactions',['loyalty',3000]],
  ['engagement.notifications',['business_triggers_and_notifications',5000]],
  ['payments.payment_transactions',['payments',3000]],
  ['payments.payment_refunds',['payments',50]],
]);
const rows = [];
for (const match of sql.matchAll(/^CREATE TABLE\s+([a-z_]+)\.([a-z_]+)\s*\(/gm)) {
  const [, schema, table] = match;
  if (!appSchemas.has(schema)) continue;
  const kind = schema === '_reset_backup' ? 'old_operational_backup_delete'
    : systemRe.test(table) ? 'system_managed_or_derived'
    : referenceRe.test(table) ? 'preserve_or_review_reference'
    : 'review_business_candidate';
  const [phase,target] = implemented.get(`${schema}.${table}`) ?? ['', ''];
  const notes = schema === '_reset_backup' ? 'old active-database backup row; delete after verified external archive; never seed'
    : phase ? 'local implementation rehearsed; hosted execution pending' : 'review required before seeding';
  rows.push({ schema, table, kind, feature: schema, phase, target, notes });
}
rows.sort((a,b) => `${a.schema}.${a.table}`.localeCompare(`${b.schema}.${b.table}`));
mkdirSync(dirname(output), { recursive: true });
writeFileSync(output, [
  'schema,table,classification,feature,seed_phase,target_count,review_notes',
  ...rows.map(r => [r.schema,r.table,r.kind,r.feature,r.phase,r.target,r.notes].map(quote).join(',')),
].join('\n') + '\n');
console.log(`Inventoried ${rows.length} application tables in ${output}`);
