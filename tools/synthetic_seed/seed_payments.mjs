// Inert payment examples only. Never uses a real provider reference or key.
import { createHash } from 'node:crypto';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { spawnSync } from 'node:child_process';
const root=resolve('tools/synthetic_seed'),project='webzzasosevzymftgszn',statePath=resolve(root,'.seed_payments_checkpoint.json');
const execute=process.argv.includes('--execute');
if(execute&&(process.env.NEW_COFFEE_SEED_TARGET!==project||!process.env.PGPASSWORD))throw Error('Explicit target and database password required');
function id(scope,n){const b=Buffer.from(createHash('sha256').update(`new-coffee-v1:${scope}:${n}`).digest().subarray(0,16));b[6]=(b[6]&15)|64;b[8]=(b[8]&63)|128;const h=b.toString('hex');return `${h.slice(0,8)}-${h.slice(8,12)}-${h.slice(12,16)}-${h.slice(16,20)}-${h.slice(20)}`}
const state=existsSync(statePath)?JSON.parse(readFileSync(statePath,'utf8')):{project,done:[]};if(state.project!==project)throw Error('Checkpoint project mismatch');
const psql=resolve('.tmp/postgres-tools/bin/psql.exe');
const pgHost=process.env.NEW_COFFEE_PG_HOST ?? `db.${project}.supabase.co`;
const pgUser=process.env.NEW_COFFEE_PG_USER ?? 'postgres';
function run(sql){const r=spawnSync(psql,['-X','-v','ON_ERROR_STOP=1','-h',pgHost,'-U',pgUser,'-d','postgres','-f','-'],{input:sql,encoding:'utf8',env:{...process.env,PGCONNECT_TIMEOUT:'15'},maxBuffer:8*1024*1024});if(r.status!==0)throw Error(`Payment phase failed: ${r.stderr.slice(0,900)}`)}
for(let batch=0;batch<12;batch++){const statements=[];for(let j=0;j<250;j++){const n=batch*250+j,tx=id('payment_tx',n),order=id('order',n),cash=n%9<3,cancelled=n%9===3;statements.push(`insert into payments.payment_transactions(id,order_id,provider,provider_reference,amount,currency_code,status,paid_at,verified_by_server,created_at) select '${tx}',o.id,'${cash?'synthetic_cash':'synthetic_sandbox'}',null,o.grand_total,'SAR','${cash?'captured':cancelled?'voided':'pending'}',${cash?'o.placed_at':'null'},false,o.placed_at from orders.orders o where o.id='${order}' on conflict (id) do nothing;`);if(n<450 && n%9===0)statements.push(`insert into payments.payment_refunds(id,payment_transaction_id,order_id,provider,provider_refund_id,idempotency_key,requested_amount,currency_code,reason,status) select '${id('payment_refund',n)}','${tx}',o.id,'synthetic_cash',null,'new-coffee-v1-refund-${n}',o.grand_total,'SAR','Synthetic refund example','pending' from orders.orders o where o.id='${order}' on conflict (id) do nothing;`)}const verify=`if (select count(*) from payments.payment_transactions where id='${id('payment_tx',batch*250)}')<>1 then raise exception 'payment fixture batch failed'; end if;`;const name=`payments_${String(batch+1).padStart(2,'0')}`,sql=`begin;\nselect pg_advisory_xact_lock(hashtext('new-coffee-synthetic-payments'));\ndo $seed$ begin\n${statements.join('\n')}\n${verify}\nend $seed$;\ncommit;\n`;writeFileSync(resolve(root,`${name}.sql`),sql);if(!execute||state.done.includes(name))continue;if(state.done.length===0)run(`do $$ begin if (select count(*) from orders.orders)<>5000 then raise exception 'payment fixture requires 5000 synthetic orders'; end if; end $$;`);run(sql);state.done.push(name);writeFileSync(statePath,JSON.stringify(state,null,2))}
console.log(execute?'Inert payment fixtures complete':'Generated 3000 inert payment fixtures and 50 pending refund examples; no hosted writes');


