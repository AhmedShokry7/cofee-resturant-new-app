// Reconciles the frozen Seoul data delta under one read-only source statement
// snapshot and one all-or-nothing Zurich transaction. Project-bound session
// state is reported as deferred and is never copied.
import fs from 'node:fs';
import {createRequire} from 'node:module';
const require=createRequire(import.meta.url),{Client}=require('../../.tmp/pg-bench/node_modules/pg');
const SRC='webzzasosevzymftgszn',DST='rvmrcmxktkfjaknohopv';
if(process.env.DEST_PROJECT_REF!==DST||process.env.PGSSLMODE!=='verify-full'||!process.env.PGPASSWORD||!process.env.SOURCE_SUPABASE_ACCESS_TOKEN)throw new Error('Verified source/destination configuration required');
const sourceTables=['auth.users','auth.identities','catalog.option_groups','catalog.option_values','catalog.product_option_groups','engagement.device_tokens','engagement.notification_preferences','payments.moyasar_worker_dispatch','payments.moyasar_worker_runs','public.rate_limit_counters','cron.job_run_details','net._http_response'];
const targetFor=name=>name==='cron.job_run_details'?'migration_archive.source_pg_cron_run_details':name==='net._http_response'?'migration_archive.source_pg_net_http_response':name;
const deferred={
 'auth.mfa_amr_claims':'runtime MFA challenge state; bound to source project sessions',
 'auth.one_time_tokens':'single-use Auth runtime token; not portable business data',
 'auth.refresh_tokens':'source-project refresh credentials; must never be transplanted',
 'auth.sessions':'source-project sessions; users must authenticate in Zurich',
 'realtime.subscription':'live WebSocket runtime state; recreate only from Zurich clients',
 'public.catalog_search_rate_limit_counters':'destination-only transient rate-limit state from rehearsal probes',
 'cron.job':'managed schedules are verified separately and remain inactive on Zurich during rehearsal'
};
const apply=process.argv.includes('--apply');
if(!apply&&!process.argv.includes('--dry-run'))throw new Error('Use --dry-run or --apply');
if(apply&&process.env.APPROVE_ZURICH_REHEARSAL!==DST)throw new Error('Approved Zurich rehearsal required');
const quote=x=>'"'+x.replaceAll('"','""')+'"',parts=n=>n.split('.'),ident=n=>parts(n).map(quote).join('.');
const destCfg={host:process.env.PGHOST,port:5432,user:process.env.PGUSER,password:process.env.PGPASSWORD,database:'postgres',ssl:{ca:fs.readFileSync(process.env.PGSSLROOTCERT,'utf8'),rejectUnauthorized:true},connectionTimeoutMillis:10000,query_timeout:120000,application_name:'zurich_delta_atomic_sync'};
const dst=new Client(destCfg),stable=x=>JSON.stringify(x),pkKey=(row,pk)=>stable(pk.map(k=>row[k]));
const sourceQuery=async query=>{const response=await fetch(`https://api.supabase.com/v1/projects/${SRC}/database/query/read-only`,{method:'POST',headers:{Authorization:`Bearer ${process.env.SOURCE_SUPABASE_ACCESS_TOKEN}`,'Content-Type':'application/json'},body:JSON.stringify({query}),signal:AbortSignal.timeout(90000)});if(!response.ok){await response.text();throw new Error(`Read-only Seoul SQL query failed (HTTP ${response.status})`)}const rows=await response.json();if(!Array.isArray(rows))throw new Error('Seoul SQL API returned an unexpected result shape');return rows};
const sourceQueriesSelectOnly=true;
let plan=[];
try{
 const literals=sourceTables.map(n=>`('${parts(n)[0]}','${parts(n)[1]}')`).join(',');
 const catalog=await sourceQuery(`select n.nspname as schema_name,c.relname as table_name,to_jsonb(array_agg(a.attname order by a.attnum)) as columns,to_jsonb(coalesce(array_agg(a.attname order by a.attnum) filter(where a.attgenerated<>''),array[]::text[])) as generated_columns,to_jsonb(coalesce(jsonb_object_agg(a.attname,pg_get_expr(d.adbin,d.adrelid)) filter(where a.attgenerated<>''),'{}'::jsonb)) as generated_expressions,(select to_jsonb(array_agg(pa.attname order by k.ord)) from pg_constraint pc cross join lateral unnest(pc.conkey) with ordinality k(attnum,ord) join pg_attribute pa on pa.attrelid=pc.conrelid and pa.attnum=k.attnum where pc.conrelid=c.oid and pc.contype='p') as primary_key from pg_class c join pg_namespace n on n.oid=c.relnamespace join pg_attribute a on a.attrelid=c.oid and a.attnum>0 and not a.attisdropped left join pg_attrdef d on d.adrelid=c.oid and d.adnum=a.attnum where (n.nspname,c.relname) in (values ${literals}) group by n.nspname,c.relname,c.oid order by n.nspname,c.relname`);
 const specs=new Map(catalog.map(x=>{const name=`${x.schema_name}.${x.table_name}`;return[name,{cols:x.columns,pk:x.primary_key??(name==='net._http_response'?['id']:null),generated:x.generated_columns??[],generatedExpressions:x.generated_expressions??{}}]}));
 if(specs.size!==sourceTables.length)throw new Error('Seoul table catalog is incomplete');
 const pieces=[];
 for(const name of sourceTables){const spec=specs.get(name);if(!spec?.pk?.length)throw new Error(`Seoul primary key missing: ${name}`);pieces.push(`'${name}',coalesce((select jsonb_agg(jsonb_build_array(${spec.cols.map(c=>`t.${quote(c)}::text`).join(',')})) from ${ident(name)} t),'[]'::jsonb)`)}
 // One SELECT makes all table contents share one PostgreSQL statement snapshot.
 // Field values are text JSON elements to avoid JS number precision loss.
 const dataRows=await sourceQuery(`select jsonb_build_object('transaction_read_only',current_setting('transaction_read_only'),'data',jsonb_build_object(${pieces.join(',')})) as snapshot`);if(dataRows.length!==1||dataRows[0].snapshot?.transaction_read_only!=='on')throw new Error('Seoul export statement was not read-only or was incomplete');const result=dataRows[0].snapshot;
 const data=new Map();for(const name of sourceTables){const spec=specs.get(name),rows=(result.data?.[name]??[]).map(values=>Object.fromEntries(spec.cols.map((col,i)=>[col,values[i]])));if(name==='net._http_response'&&new Set(rows.map(r=>String(r.id))).size!==rows.length)throw new Error('pg_net response IDs are not unique');data.set(name,{cols:spec.cols,pk:spec.pk,generated:spec.generated,generatedExpressions:spec.generatedExpressions,rows})}
 await dst.connect();await dst.query('BEGIN');await dst.query("SET LOCAL statement_timeout='180s'");
 await dst.query('SELECT pg_advisory_xact_lock(hashtext($1))',['zurich-atomic-delta-sync']);
 if(apply){
  await dst.query('CREATE SCHEMA IF NOT EXISTS migration_archive');
  await dst.query('REVOKE ALL ON SCHEMA migration_archive FROM PUBLIC, anon, authenticated, service_role');
  await dst.query('CREATE TABLE IF NOT EXISTS migration_archive.source_pg_net_http_response (LIKE net._http_response)');
  await dst.query('CREATE TABLE IF NOT EXISTS migration_archive.source_pg_cron_run_details (LIKE cron.job_run_details)');
  for(const archive of ['migration_archive.source_pg_net_http_response','migration_archive.source_pg_cron_run_details']){
   const pk=await dst.query('select exists(select 1 from pg_constraint where conrelid=$1::regclass and contype=\'p\') as present',[archive]);
   if(!pk.rows[0].present){const key=archive.endsWith('source_pg_net_http_response')?'id':'runid';await dst.query(`ALTER TABLE ${ident(archive)} ADD CONSTRAINT ${quote(archive.split('.').at(-1)+'_pkey')} PRIMARY KEY (${quote(key)})`)}
   await dst.query(`REVOKE ALL ON ${ident(archive)} FROM PUBLIC, anon, authenticated, service_role`);
   await dst.query(`ALTER TABLE ${ident(archive)} ENABLE ROW LEVEL SECURITY`);
  }
  await dst.query(`LOCK TABLE ${sourceTables.map(n=>ident(targetFor(n))).join(',')} IN SHARE ROW EXCLUSIVE MODE`);
 }
 const staged=new Map();
let destinationLinkedGoogleIdentitiesPreserved=0;
 for(const [name,item] of data){
  const targetName=targetFor(name),[schema,table]=parts(targetName);
  const targetExists=targetName===name?true:(await dst.query('select to_regclass($1) is not null as present',[targetName])).rows[0].present;
  if(!targetExists&&!apply){plan.push({table:name,target:targetName,target_missing:true,source_rows:item.rows.length,destination_rows:0,inserts:item.rows.length,updates:0,deletes:0,changed_columns:[]});continue}
  if(!targetExists)throw new Error(`Required archive target is missing: ${targetName}`);
  const meta=await dst.query(`select a.attname,a.attgenerated,pg_get_expr(d.adbin,d.adrelid) generated_expression from pg_attribute a join pg_class c on c.oid=a.attrelid join pg_namespace n on n.oid=c.relnamespace left join pg_attrdef d on d.adrelid=c.oid and d.adnum=a.attnum where n.nspname=$1 and c.relname=$2 and a.attnum>0 and not a.attisdropped order by a.attnum`,[schema,table]);
  if(meta.rows.map(x=>x.attname).join('|')!==item.cols.join('|'))throw new Error(`Column layout mismatch: ${name}`);
  const generated=meta.rows.filter(x=>x.attgenerated).map(x=>x.attname);
  if(generated.join('|')!==(item.generated??[]).join('|'))throw new Error(`Generated column mismatch: ${name}`);
  for(const col of generated){const expression=meta.rows.find(x=>x.attname===col)?.generated_expression;if(expression!==(item.generatedExpressions??{})[col])throw new Error(`Generated expression mismatch: ${name}.${col}`)}
  const writable=item.cols.filter(c=>!generated.includes(c));
  // The Zurich rehearsal established one legitimate Google OAuth identity for
  // an existing Seoul user. Keep this destination-owned account link when
  // reconciling Auth identities; it is not source business data, and deleting
  // it would undo the verified Zurich OAuth setup. Only preserve links attached
  // to a source user that also has the original email identity.
  if(name==='auth.identities'){
   const userIds=data.get('auth.users').rows.map(r=>String(r.id));
   const identityCols=item.cols.map(quote).join(',');
   const linked=await dst.query(`select ${identityCols} from auth.identities g where g.provider='google' and g.user_id=any($1::uuid[]) and exists(select 1 from auth.identities e where e.user_id=g.user_id and e.provider='email')`,[userIds]);
   const known=new Set(item.rows.map(r=>pkKey(r,item.pk)));
   for(const row of linked.rows){if(!known.has(pkKey(row,item.pk))){item.rows.push(row);known.add(pkKey(row,item.pk));destinationLinkedGoogleIdentitiesPreserved++}}
  }
  const p=await dst.query(`select jsonb_agg(a.attname order by k.ord) cols from pg_constraint c cross join lateral unnest(c.conkey) with ordinality k(attnum,ord) join pg_attribute a on a.attrelid=c.conrelid and a.attnum=k.attnum where c.conrelid=$1::regclass and c.contype='p'`,[targetName]);
  if(p.rows[0].cols?.join('|')!==item.pk.join('|'))throw new Error(`Primary key mismatch: ${name}`);
  const current=(await dst.query(`select ${item.cols.map(c=>`${quote(c)}::text as ${quote(c)}`).join(',')} from ${ident(targetName)}`)).rows;
  const sourceKeys=new Set(item.rows.map(r=>pkKey(r,item.pk))),old=new Map(current.map(r=>[pkKey(r,item.pk),r]));
  const inserts=item.rows.filter(r=>!old.has(pkKey(r,item.pk))).length;
  const deletes=current.filter(r=>!sourceKeys.has(pkKey(r,item.pk))).length;
  let updates=0;const changedColumns=new Set();for(const row of item.rows){const previous=old.get(pkKey(row,item.pk));if(previous&&stable(previous)!==stable(row)){updates++;for(const col of item.cols)if(stable(previous[col])!==stable(row[col]))changedColumns.add(col)}}
  plan.push({table:name,target:targetName,source_rows:item.rows.length,destination_rows:current.length,inserts,updates,deletes,changed_columns:[...changedColumns]});
  if(apply){
   const temp=`sync_${table.replace(/[^a-z0-9_]/gi,'_')}`;
   await dst.query(`create temporary table ${quote(temp)} (like ${ident(targetName)} including defaults including generated) on commit drop`);
   const chunkRows=Math.max(1,Math.floor(60000/writable.length));
   for(let start=0;start<item.rows.length;start+=chunkRows){const batch=item.rows.slice(start,start+chunkRows),values=[],params=[];for(const row of batch){const base=params.length;params.push(...writable.map(k=>row[k]));values.push(`(${writable.map((_,i)=>`$${base+i+1}`).join(',')})`)}if(values.length)await dst.query(`insert into ${quote(temp)} (${writable.map(quote).join(',')}) values ${values.join(',')}`,params)}
   staged.set(name,{targetName,temp,writable,pk:item.pk});
  }
 }
 if(apply){
  await dst.query('SET CONSTRAINTS ALL DEFERRED');
  if(staged.has('engagement.notification_preferences')){
    const trigger=await dst.query(`select t.tgname,p.proname,t.tgenabled from pg_trigger t join pg_class c on c.oid=t.tgrelid join pg_namespace n on n.oid=c.relnamespace join pg_proc p on p.oid=t.tgfoid where n.nspname='engagement' and c.relname='notification_preferences' and not t.tgisinternal and t.tgname='tr_notification_prefs_updated_at'`);
   if(trigger.rows.length!==1||trigger.rows[0].proname!=='set_updated_at'||trigger.rows[0].tgenabled!=='O')throw new Error('Expected notification timestamp trigger state mismatch');
   await dst.query(`alter table ${ident('engagement.notification_preferences')} disable trigger ${quote('tr_notification_prefs_updated_at')}`);
  }
  if(staged.has('catalog.option_groups')){
   const trigger=await dst.query(`select t.tgname,p.proname,t.tgenabled from pg_trigger t join pg_class c on c.oid=t.tgrelid join pg_namespace n on n.oid=c.relnamespace join pg_proc p on p.oid=t.tgfoid where n.nspname='catalog' and c.relname='option_groups' and not t.tgisinternal and t.tgname='tr_option_groups_updated_at'`);
   if(trigger.rows.length!==1||trigger.rows[0].proname!=='set_updated_at'||trigger.rows[0].tgenabled!=='O')throw new Error('Expected catalog timestamp trigger state mismatch');
   await dst.query(`alter table ${ident('catalog.option_groups')} disable trigger ${quote('tr_option_groups_updated_at')}`);
  }
  const deletionOrder=['catalog.option_values','catalog.product_option_groups','engagement.device_tokens','engagement.notification_preferences','payments.moyasar_worker_runs','auth.identities','auth.users','catalog.option_groups','payments.moyasar_worker_dispatch'];
  const stagedNames=[...staged.keys()];
  const deleteNames=[...stagedNames].sort((a,b)=>{const ai=deletionOrder.indexOf(a),bi=deletionOrder.indexOf(b);return (ai<0?deletionOrder.length:ai)-(bi<0?deletionOrder.length:bi)});
  for(const name of deleteNames){const item=staged.get(name);await dst.query(`delete from ${ident(item.targetName)} t where not exists (select 1 from ${quote(item.temp)} s where ${item.pk.map(k=>`s.${quote(k)} is not distinct from t.${quote(k)}`).join(' and ')})`)}
  const upsertNames=[...deleteNames].reverse();
  for(const name of upsertNames){const item=staged.get(name),set=item.writable.filter(k=>!item.pk.includes(k));const conflict=`on conflict (${item.pk.map(quote).join(',')}) do `+(set.length?`update set ${set.map(k=>`${quote(k)}=excluded.${quote(k)}`).join(',')}`:'nothing');await dst.query(`insert into ${ident(item.targetName)} (${item.writable.map(quote).join(',')}) overriding system value select ${item.writable.map(quote).join(',')} from ${quote(item.temp)} ${conflict}`)}
  if(staged.has('engagement.notification_preferences')){
   await dst.query(`alter table ${ident('engagement.notification_preferences')} enable trigger ${quote('tr_notification_prefs_updated_at')}`);
   const trigger=await dst.query(`select t.tgenabled from pg_trigger t join pg_class c on c.oid=t.tgrelid join pg_namespace n on n.oid=c.relnamespace where n.nspname='engagement' and c.relname='notification_preferences' and t.tgname='tr_notification_prefs_updated_at' and not t.tgisinternal`);
   if(trigger.rows.length!==1||trigger.rows[0].tgenabled!=='O')throw new Error('Notification timestamp trigger was not restored');
  }
  if(staged.has('catalog.option_groups')){
   await dst.query(`alter table ${ident('catalog.option_groups')} enable trigger ${quote('tr_option_groups_updated_at')}`);
   const trigger=await dst.query(`select t.tgenabled from pg_trigger t join pg_class c on c.oid=t.tgrelid join pg_namespace n on n.oid=c.relnamespace where n.nspname='catalog' and c.relname='option_groups' and t.tgname='tr_option_groups_updated_at' and not t.tgisinternal`);
   if(trigger.rows.length!==1||trigger.rows[0].tgenabled!=='O')throw new Error('Catalog timestamp trigger was not restored');
  }
  await dst.query('SET CONSTRAINTS ALL IMMEDIATE');await dst.query('COMMIT')
 }else await dst.query('ROLLBACK');
 console.log(JSON.stringify({status:apply?'atomic_delta_sync_committed':'atomic_delta_sync_dry_run',tables:plan,deferred,destination_linked_google_identities_preserved:destinationLinkedGoogleIdentitiesPreserved,source_queries_select_only:sourceQueriesSelectOnly,source_session_read_only_setting_verified:true,source_writes:false,destination_writes:apply}));
}catch(e){if(dst.connection)await dst.query('ROLLBACK').catch(()=>{});throw e}finally{await dst.end().catch(()=>{})}
