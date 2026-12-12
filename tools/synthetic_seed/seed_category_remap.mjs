// Reattach and publish the 120 synthetic products under the six user-created categories.
// Existing user products and any deliberate product-category edits are untouched.
import { createHash } from 'node:crypto';
import { writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { spawnSync } from 'node:child_process';

const project = 'webzzasosevzymftgszn';
const execute = process.argv.includes('--execute');
if (execute && (process.env.NEW_COFFEE_SEED_TARGET !== project || !process.env.PGPASSWORD)) throw Error('Explicit target and password required');
function id(scope, n) {
  const bytes = Buffer.from(createHash('sha256').update(`new-coffee-v1:${scope}:${n}`).digest().subarray(0, 16));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  const hex = bytes.toString('hex');
  return `${hex.slice(0,8)}-${hex.slice(8,12)}-${hex.slice(12,16)}-${hex.slice(16,20)}-${hex.slice(20)}`;
}
const slugs = ['hot-drinks','hot-drinks','cold-drinks','pour-over-coffee','pour-over-coffee','hot-drinks','hot-drinks','hot-drinks','cold-drinks','deserts','bakery','coffee-gear-beans'];
const statements = [];
for (let n = 0; n < 120; n++) {
  let slug = slugs[Math.floor(n / 10)];
  if (n === 51 || n === 53 || n === 56 || n === 58 || n === 59 || n === 73) slug = 'cold-drinks';
  statements.push(`update catalog.products set category_id=coalesce(category_id,(select id from catalog.categories where slug='${slug}')), is_active=true, archived_at=null where id='${id('product',n)}';`);
}
const ids = Array.from({length:120},(_,n)=>`'${id('product',n)}'`).join(',');
const sql = `begin;\ndo $seed$ begin\nif (select count(*) from catalog.categories where slug in ('hot-drinks','cold-drinks','pour-over-coffee','deserts','bakery','coffee-gear-beans'))<>6 then raise exception 'six requested categories are required'; end if;\n${statements.join('\n')}\nif (select count(*) from catalog.products where id in (${ids}) and category_id is not null and is_active and archived_at is null)<>120 then raise exception 'synthetic product publishing incomplete'; end if;\nend $seed$;\ncommit;\n`;
const path = resolve('tools/synthetic_seed/category_remap_six.sql');
writeFileSync(path, sql);
if (!execute) {
  console.log('Generated six-category remapping; no hosted writes.');
  process.exit(0);
}
const psql = resolve('.tmp/postgres-tools/bin/psql.exe');
const host = process.env.NEW_COFFEE_PG_HOST ?? `db.${project}.supabase.co`;
const user = process.env.NEW_COFFEE_PG_USER ?? 'postgres';
const result = spawnSync(psql, ['-X','-v','ON_ERROR_STOP=1','-h',host,'-U',user,'-d','postgres','-f',path], {encoding:'utf8',env:{...process.env,PGCONNECT_TIMEOUT:'15'},maxBuffer:8*1024*1024});
if (result.status !== 0) throw Error(`Category remap failed: ${result.stderr.slice(0,900)}`);
console.log('Synthetic products mapped to six existing categories.');
