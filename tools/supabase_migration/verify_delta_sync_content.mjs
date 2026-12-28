// Exact row-content verification for the frozen Seoul delta and Zurich target.
// No row values, credentials, or content hashes are printed.
import fs from 'node:fs';
import {createRequire} from 'node:module';
const {Client}=createRequire(import.meta.url)('../../.tmp/pg-bench/node_modules/pg');
const SRC='webzzasosevzymftgszn',DST='rvmrcmxktkfjaknohopv';
if(process.env.DEST_PROJECT_REF!==DST||process.env.PGSSLMODE!=='verify-full'||!process.env.PGPASSWORD||!process.env.SOURCE_SUPABASE_ACCESS_TOKEN)throw new Error('Verified source/destination configuration required');
const tables=['auth.users','auth.identities','catalog.option_groups','catalog.option_values','catalog.product_option_groups','engagement.device_tokens','engagement.notification_preferences','payments.moyasar_worker_dispatch','payments.moyasar_worker_runs','public.rate_limit_counters','cron.job_run_details','net._http_response'];
const targetFor=n=>n==='cron.job_run_details'?'migration_archive.source_pg_cron_run_details':n==='net._http_response'?'migration_archive.source_pg_net_http_response':n;
const q=n=>`"${n.replaceAll('"','""')}"`,ident=n=>n.split('.').map(q).join('.');
const api=async query=>{const r=await fetch(`https://api.supabase.com/v1/projects/${SRC}/database/query/read-only`,{method:'POST',headers:{Authorization:`Bearer ${process.env.SOURCE_SUPABASE_ACCESS_TOKEN}`,'Content-Type':'application/json'},body:JSON.stringify({query}),signal:AbortSignal.timeout(90000)});if(!r.ok){await r.text();throw new Error(`Read-only Seoul query failed (HTTP ${r.status})`)}const x=await r.json();if(!Array.isArray(x))throw new Error('Unexpected Seoul query response');return x};
const specsRows=await api(`select n.nspname schema_name,c.relname table_name,to_jsonb(array_agg(a.attname order by a.attnum)) columns,(select to_jsonb(array_agg(pa.attname order by k.ord)) from pg_constraint pc cross join lateral unnest(pc.conkey) with ordinality k(attnum,ord) join pg_attribute pa on pa.attrelid=pc.conrelid and pa.attnum=k.attnum where pc.conrelid=c.oid and pc.contype='p') primary_key from pg_class c join pg_namespace n on n.oid=c.relnamespace join pg_attribute a on a.attrelid=c.oid and a.attnum>0 and not a.attisdropped where (n.nspname,c.relname) in (values ${tables.map(n=>`('${n.split('.')[0]}','${n.split('.')[1]}')`).join(',')}) group by n.nspname,c.relname,c.oid order by 1,2`);
const specs=new Map(specsRows.map(x=>[`${x.schema_name}.${x.table_name}`,{cols:x.columns,pk:x.primary_key??(x.schema_name==='net'&&x.table_name==='_http_response'?['id']:null)}]));
if(specs.size!==tables.length||[...specs.values()].some(x=>!x.pk?.length))throw new Error('Source delta table catalog incomplete');
const selections=[];
for(const n of tables){const s=specs.get(n);selections.push(`'${n}',coalesce((select jsonb_agg(jsonb_build_array(${s.cols.map(c=>`t.${q(c)}::text`).join(',')})) from ${ident(n)} t),'[]'::jsonb)`)}
const sr=await api(`select jsonb_build_object('read_only',current_setting('transaction_read_only'),'data',jsonb_build_object(${selections.join(',')})) snapshot`);
if(sr.length!==1||sr[0].snapshot?.read_only!=='on')throw new Error('Source export was not read-only');
const source=new Map();
for(const n of tables){const spec=specs.get(n),rows=(sr[0].snapshot.data[n]??[]).map(v=>Object.fromEntries(spec.cols.map((c,i)=>[c,v[i]])));source.set(n,rows)}
const d=new Client({host:process.env.PGHOST,port:5432,user:process.env.PGUSER,password:process.env.PGPASSWORD,database:'postgres',ssl:{ca:fs.readFileSync(process.env.PGSSLROOTCERT,'utf8'),rejectUnauthorized:true},connectionTimeoutMillis:10000,query_timeout:120000,application_name:'zurich_delta_content_verify'});
const summary=[];
try{
 await d.connect();await d.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');await d.query("SET LOCAL statement_timeout='120s'");
 const ro=await d.query('select current_setting(\'transaction_read_only\') as mode');if(ro.rows[0].mode!=='on')throw new Error('Zurich verifier transaction is not read-only');
 const sourceUserIds=source.get('auth.users').map(r=>String(r.id));
 const google=await d.query(`select count(*)::int count from auth.identities g join auth.identities e on e.user_id=g.user_id and e.provider='email' where g.provider='google' and g.user_id=any($1::uuid[])`,[sourceUserIds]);
 if(google.rows[0].count!==1)throw new Error('Expected exactly one preserved Zurich Google identity linked to a source user');
 for(const n of tables){const target=targetFor(n),spec=specs.get(n);const x=await d.query(`select ${spec.cols.map(c=>`${q(c)}::text as ${q(c)}`).join(',')} from ${ident(target)}`);let dest=x.rows;
  if(n==='auth.identities')dest=dest.filter(r=>r.provider!=='google');
  const key=r=>JSON.stringify(spec.pk.map(c=>r[c]));const sm=new Map(source.get(n).map(r=>[key(r),r])),dm=new Map(dest.map(r=>[key(r),r]));let changed=0,missing=0,extra=0;const changedColumns=new Set();
  for(const [k,r] of sm){const t=dm.get(k);if(!t){missing++;continue}for(const c of spec.cols)if(JSON.stringify(r[c])!==JSON.stringify(t[c])){changed++;changedColumns.add(c)}}
  for(const k of dm.keys())if(!sm.has(k))extra++;
  const equal=missing===0&&extra===0&&changed===0;
  summary.push({table:n,source_rows:sm.size,destination_rows:dm.size,content_equal:equal,changed_cells:changed,missing_rows:missing,extra_rows:extra,changed_columns:[...changedColumns]});
 }
 await d.query('COMMIT');
}catch(e){await d.query('ROLLBACK').catch(()=>{});throw e}finally{await d.end().catch(()=>{})}
console.log(JSON.stringify({status:summary.every(x=>x.content_equal)?'delta_content_parity_pass':'delta_content_parity_mismatch',source_read_only:true,destination_read_only:true,google_identity_preserved:true,tables:summary}));
if(summary.some(x=>!x.content_equal))process.exitCode=2;
