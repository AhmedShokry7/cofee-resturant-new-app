// Plans, subscriptions, personal packages, and in-app notifications.
// Every notification-producing transaction masks outbound URLs only within
// that transaction, then restores the exact JSON values before COMMIT.
import { createHash } from 'node:crypto';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { spawnSync } from 'node:child_process';
const root=resolve('tools/synthetic_seed'),project='webzzasosevzymftgszn';
const authFile=resolve(root,'.seed_auth_checkpoint.json'),stateFile=resolve(root,'.seed_engagement_checkpoint.json');
if(!existsSync(authFile))throw Error('Auth checkpoint required');
const auth=JSON.parse(readFileSync(authFile,'utf8'));
if(auth.project!==project||Object.keys(auth.created).length!==1040)throw Error('Auth seed incomplete');
const execute=process.argv.includes('--execute');
if(execute&&(process.env.NEW_COFFEE_SEED_TARGET!==project||!process.env.PGPASSWORD))throw Error('Explicit target and database password required');
function id(scope,n){const b=Buffer.from(createHash('sha256').update(`new-coffee-v1:${scope}:${n}`).digest().subarray(0,16));b[6]=(b[6]&15)|64;b[8]=(b[8]&63)|128;const h=b.toString('hex');return `${h.slice(0,8)}-${h.slice(8,12)}-${h.slice(12,16)}-${h.slice(16,20)}-${h.slice(20)}`}
const q=s=>`'${String(s).replaceAll("'","''")}'`;
const customer=n=>auth.created[`customer${String(n).padStart(4,'0')}@newcoffee.example`];
const suppression=`create temporary table seed_channel_restore on commit drop as select key,value from core.app_settings where key in ('email_function_url','push_function_url');
update core.app_settings set value=to_jsonb(''::text) where key in ('email_function_url','push_function_url');`;
const restoration=`update core.app_settings a set value=h.value from seed_channel_restore h where a.key=h.key;
do $$ begin if exists(select 1 from seed_channel_restore h join core.app_settings a using(key) where a.value is distinct from h.value) then raise exception 'outbound channel settings were not restored'; end if; end $$;`;
const phases=[];
const plans=[];
for(let i=0;i<15;i++)plans.push(`insert into subscriptions.plans(id,code,name_ar,name_en,description_ar,description_en,price,duration_days,cups_per_cycle,renewal_policy,auto_renew_supported,all_branches,product_scope,is_active,is_for_sale) values ('${id('plan',i)}',${q(`SYN-PLAN-${i+1}`)},${q(`باقة غيم وسحب ${i+1}`)},${q(`Ghem & Sohob Plan ${i+1}`)},${q('أكواب قهوة مختارة للاستمتاع بها خلال الشهر')},${q('Selected specialty coffee cups to enjoy throughout the month')},${49+i*8},30,${4+(i%6)*2},'manual',false,true,'all',true,true) on conflict (id) do nothing;`);
plans.push(`do $$ begin if (select count(*) from subscriptions.plans where code like 'SYN-PLAN-%')<>15 then raise exception 'plan count mismatch'; end if; end $$;`);
phases.push(['plans',plans,false]);
const subs=[];
for(let i=0;i<100;i++){const n=i+1;subs.push(`insert into subscriptions.subscriptions(id,user_id,plan_id,status,starts_at,ends_at,cups_entitled,cups_used,idempotency_key) values ('${id('subscription',i)}','${customer(n)}','${id('plan',i%15)}','active',now()-interval '${i%20} days',now()+interval '${30-(i%20)} days',${4+(i%6)*2},${i%4},${q(`new-coffee-v1-sub-${i}`)}) on conflict (id) do nothing;`)}
subs.push(`do $$ begin if (select count(*) from subscriptions.subscriptions where idempotency_key like 'new-coffee-v1-sub-%')<>100 then raise exception 'subscription count mismatch'; end if; end $$;`);
phases.push(['subscriptions',subs,true]);
const personal=[];
for(let i=0;i<150;i++){const sid=id('personal_subscription',i),uid=customer((i%1000)+1),product=id('product',i%120);personal.push(`insert into subscriptions.customer_product_subscriptions(id,user_id,name,status,recurrence_type,interval_value,start_date,next_run_at,branch_id,fulfillment_type) values ('${sid}','${uid}',${q(`قهوة غيم وسحب الأسبوعية ${i+1}`)},'active','weekly',1,current_date,'2035-01-01 09:00:00+03','${id('branch',i%5)}','pickup') on conflict (id) do nothing;`);personal.push(`insert into subscriptions.customer_product_subscription_items(id,subscription_id,product_id,quantity) values ('${id('personal_item',i)}','${sid}','${product}',1) on conflict (id) do nothing;`)}
personal.push(`do $$ begin if (select count(*) from subscriptions.customer_product_subscriptions where id in (select subscription_id from subscriptions.customer_product_subscription_items where id='${id('personal_item',0)}'))<>1 then raise exception 'personal package seed failed'; end if; end $$;`);
phases.push(['personal_packages',personal,false]);
const messages=[['تم تجهيز طلبك','Your order is ready','طلبك من غيم وسحب جاهز للاستلام.','Your Ghem & Sohob order is ready for pickup.'],['مكافأة قهوة جديدة','A new coffee reward','مكافأة جديدة بانتظارك في حساب الولاء.','A new reward is waiting in your loyalty account.'],['اكتشف نكهاتنا','Explore our coffee','تذوق مشروباتنا المختارة لهذا الأسبوع.','Discover this week’s selected drinks.'],['مرحبًا بك في غيم وسحب','Welcome to Ghem & Sohob','يسعدنا انضمامك إلى مجتمع القهوة المختصة.','We are glad you joined our specialty coffee community.']];
for(let batch=0;batch<10;batch++){
  const notifications=[];
  for(let j=0;j<190;j++){const i=batch*190+j,m=messages[i%4],uid=customer((i%1000)+1),at=`now()-interval '${Math.floor((1899-i)*365/1900)} days'`;notifications.push(`insert into engagement.notifications(id,user_id,type,title_ar,title_en,body_ar,body_en,dedupe_key,created_at) values ('${id('notification',i)}','${uid}',${q(i%4===1?'loyalty':i%4===2?'promo':i%4===3?'system':'order_status')},${q(m[0])},${q(m[1])},${q(m[2])},${q(m[3])},${q(`new-coffee-v1-note-${i}`)},${at}) on conflict (id) do nothing;`)}
  notifications.push(`do $$ begin if (select count(*) from engagement.notifications where id in (${Array.from({length:190},(_,j)=>q(id('notification',batch*190+j))).join(',')})) <> 190 then raise exception 'notification batch missing'; end if; end $$;`);
  phases.push([`notifications_${String(batch+1).padStart(2,'0')}`,notifications,true]);
}
const state=existsSync(stateFile)?JSON.parse(readFileSync(stateFile,'utf8')):{project,done:[]};if(state.project!==project)throw Error('Checkpoint project mismatch');
const psql=resolve('.tmp/postgres-tools/bin/psql.exe');
const pgHost=process.env.NEW_COFFEE_PG_HOST ?? `db.${project}.supabase.co`;
const pgUser=process.env.NEW_COFFEE_PG_USER ?? 'postgres';
function run(sql){const r=spawnSync(psql,['-X','-v','ON_ERROR_STOP=1','-h',pgHost,'-U',pgUser,'-d','postgres','-f','-'],{input:sql,encoding:'utf8',env:{...process.env,PGCONNECT_TIMEOUT:'15'},maxBuffer:8*1024*1024});if(r.status!==0)throw Error(`Engagement phase failed: ${r.stderr.slice(0,900)}`)}
for(const [name,statements,mask] of phases){const check=statements.at(-1).replace(/^do \$\$ begin /,'').replace(/ end \$\$;$/,'');const body=statements.slice(0,-1).join('\n');const sql=`begin;\nselect pg_advisory_xact_lock(hashtext('new-coffee-synthetic-engagement-seed'));\n${mask?suppression:''}\ndo $seed$ begin\n${body}\n${check}\nend $seed$;\n${mask?restoration:''}\ncommit;\n`;writeFileSync(resolve(root,`${name}.sql`),sql);if(!execute||state.done.includes(name))continue;if(state.done.length===0)run(`do $$ begin if (select count(*) from subscriptions.plans)<>0 or (select count(*) from catalog.products where id in (${Array.from({length:120},(_,i)=>q(id('product',i))).join(',')}))<>120 then raise exception 'engagement seed requires clean baseline and catalog'; end if; end $$;`);run(sql);state.done.push(name);writeFileSync(stateFile,JSON.stringify(state,null,2));}
console.log(execute?'Engagement seed completed':'Generated engagement phases; no hosted writes');

