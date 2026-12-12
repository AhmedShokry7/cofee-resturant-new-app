// Deterministic twelve-month historical order fixture. No provider calls.
// Run only after Auth, people, core catalog, and the clean-reset gate pass.
import { createHash } from 'node:crypto';
import { existsSync, readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { resolve } from 'node:path';
import { spawnSync } from 'node:child_process';

const root = resolve('tools/synthetic_seed');
const project = 'webzzasosevzymftgszn';
const authFile = resolve(root, '.seed_auth_checkpoint.json');
const stateFile = resolve(root, '.seed_orders_checkpoint.json');
const execute = process.argv.includes('--execute');
if (!existsSync(authFile)) throw Error('Auth checkpoint required');
const auth = JSON.parse(readFileSync(authFile, 'utf8'));
if (auth.project !== project || Object.keys(auth.created).length !== 1040) throw Error('Auth seed not complete');
if (execute && (process.env.NEW_COFFEE_SEED_TARGET !== project || !process.env.PGPASSWORD)) throw Error('Explicit project and database password required');
function id(scope,n) { const b=Buffer.from(createHash('sha256').update(`new-coffee-v1:${scope}:${n}`).digest().subarray(0,16)); b[6]=(b[6]&15)|64; b[8]=(b[8]&63)|128; const h=b.toString('hex'); return `${h.slice(0,8)}-${h.slice(8,12)}-${h.slice(12,16)}-${h.slice(16,20)}-${h.slice(20)}`; }
const q = s => `'${String(s).replaceAll("'", "''")}'`;
const state = existsSync(stateFile) ? JSON.parse(readFileSync(stateFile,'utf8')) : {project,done:[]};
if (state.project !== project) throw Error('Order checkpoint project mismatch');
mkdirSync(root,{recursive:true});
const psql=resolve('.tmp/postgres-tools/bin/psql.exe');
function run(sql){const r=spawnSync(psql,['-X','-v','ON_ERROR_STOP=1','-h',`db.${project}.supabase.co`,'-U','postgres','-d','postgres','-f','-'],{input:sql,encoding:'utf8',env:{...process.env,PGCONNECT_TIMEOUT:'15'},maxBuffer:8*1024*1024}); if(r.status!==0)throw Error(`Order batch failed: ${r.stderr.slice(0,900)}`);}
for(let batch=0;batch<20;batch++){
  const statements=[];
  for(let j=0;j<250;j++){
    const n=batch*250+j;
    const customer=auth.created[`customer${String((n%1000)+1).padStart(4,'0')}@newcoffee.example`];
    const product=id('product',n%120), branch=id('branch',n%5), zone=id('zone',(n%5)*4+(n%4));
    const order=id('order',n), item=id('order_item',n), status=['completed','completed','completed','cancelled','pending','confirmed','preparing','ready','out_for_delivery'][n%9];
    const fulfillment=(n%3===0 || status==='out_for_delivery')?'delivery':'pickup';
    const daysAgo=Math.floor((4999-n)*365/5000), hour=7+(n*7)%15;
    const at=`(date_trunc('day',now()) - interval '${daysAgo} days' + interval '${hour} hours')`;
    const delivery=fulfillment==='delivery'?6+(n%4)*2:0;
    const paid=status==='completed'?'paid':'unpaid';
    statements.push(`insert into orders.orders(id,order_number,user_id,branch_id,fulfillment_type,delivery_zone_id,status,payment_status,subtotal,discount_total,delivery_fee,tax_total,grand_total,idempotency_key,placed_at,completed_at,created_at) select '${order}',${q(`SYN-${String(n+1).padStart(6,'0')}`)},'${customer}','${branch}',${q(fulfillment)},${fulfillment==='delivery'?`'${zone}'`:'null'},${q(status)},${q(paid)},p.base_price,0,${delivery},0,p.base_price+${delivery},${q(`new-coffee-v1-order-${n}`)},${at},${status==='completed'?at:'null'},${at} from catalog.products p where p.id='${product}' on conflict (id) do nothing;`);
    statements.push(`insert into orders.order_items(id,order_id,product_id,product_name_ar,product_name_en,sku_snapshot,image_snapshot,unit_price,quantity,line_total,created_at) select '${item}','${order}',p.id,p.name_ar,p.name_en,p.sku,p.image_url,p.base_price,1,p.base_price,${at} from catalog.products p where p.id='${product}' on conflict (id) do nothing;`);
    statements.push(`insert into orders.order_status_history(id,order_id,to_status,note,created_at) values ('${id('order_history',n)}','${order}',${q(status)},'Synthetic historical fixture',${at}) on conflict (id) do nothing;`);
  }
  const verify=`if (select count(*) from orders.orders where order_number between ${q(`SYN-${String(batch*250+1).padStart(6,'0')}`)} and ${q(`SYN-${String((batch+1)*250).padStart(6,'0')}`)}) <> 250 then raise exception 'order batch count mismatch'; end if;`;
  // One server-side block avoids a network round trip for each order row.
  const sql=`begin;\nselect pg_advisory_xact_lock(hashtext('new-coffee-synthetic-order-seed'));\ndo $seed$ begin\n${statements.join('\n')}\n${verify}\nend $seed$;\ncommit;\n`;
  const name=`orders_${String(batch+1).padStart(2,'0')}`;
  writeFileSync(resolve(root,`${name}.sql`),sql);
  if(!execute || state.done.includes(name))continue;
  if(batch===0)run(`do $$ begin if (select count(*) from orders.orders)<>0 or (select count(*) from catalog.products where id in (${Array.from({length:120},(_,i)=>q(id('product',i))).join(',')}))<>120 then raise exception 'orders seed requires clean baseline and 120 products'; end if; end $$;`);
  run(sql); state.done.push(name); writeFileSync(stateFile,JSON.stringify(state,null,2));
  console.log(`Orders: ${(batch+1)*250}/5000`);
}
console.log(execute?'Order seed completed':'Generated 20 batches; no hosted writes');

