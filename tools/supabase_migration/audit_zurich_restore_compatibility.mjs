// Single consolidated read-only preflight against the captured catalogs and live privileges.
import fs from 'node:fs';
import {createHash,createDecipheriv,scryptSync} from 'node:crypto';
import {createRequire} from 'node:module';
const require=createRequire(import.meta.url),{Client}=require('../../.tmp/pg-bench/node_modules/pg');
const REF='rvmrcmxktkfjaknohopv',SET=String.raw`D:\source-backup-set-20261226-v8`;
if(process.env.DEST_PROJECT_REF!==REF||process.env.MIGRATION_BACKUP_SET_DIR!==SET||!process.env.MIGRATION_BACKUP_PASSPHRASE||process.env.PGSSLMODE!=='verify-full')throw new Error('Target, verified detached set, or recovery key mismatch');
const dir='.tmp/supabase-migration/zurich-rehearsal';
const source=JSON.parse(fs.readFileSync('.tmp/supabase-migration/source-inventory/inventory.json'));
const dest=JSON.parse(fs.readFileSync('.tmp/supabase-migration/destination-inventory/inventory.json'));
const excluded=JSON.parse(fs.readFileSync(`${dir}/excluded-toc.json`));
const manifest=JSON.parse(fs.readFileSync(`${SET}\\database\\manifest.json`));
if(source.source_project_ref!=='webzzasosevzymftgszn'||dest.destination_project_ref!==REF||manifest.snapshot_sha256!==excluded.source_snapshot)throw new Error('Captured project or snapshot identity mismatch');
const countEntry=manifest.files.find(x=>x.kind==='snapshot_counts');
const b=fs.readFileSync(`${SET}\\database\\${countEntry.file}`);
if(createHash('sha256').update(b).digest('hex')!==countEntry.encrypted_sha256)throw new Error('Snapshot count checksum mismatch');
const d=createDecipheriv('aes-256-gcm',scryptSync(process.env.MIGRATION_BACKUP_PASSPHRASE,b.subarray(8,24),32),b.subarray(24,36));d.setAuthTag(b.subarray(-16));
const counts=new Map(Buffer.concat([d.update(b.subarray(36,-16)),d.final()]).toString('utf8').split(/\r?\n/).map(x=>{const i=x.lastIndexOf('|');return [x.slice(0,i),Number(x.slice(i+1))]}));
const lines=fs.readFileSync(`${dir}/main-restore.toc`,'utf8').split(/\r?\n/),selected=lines.filter(x=>/^\d+;/.test(x));
const managed=new Set(['auth','storage','realtime','vault','cron','net','graphql','graphql_public','pgbouncer','extensions']);
const selectedManaged=[];
for(const line of selected){const m=line.match(/^\d+;\s+\d+\s+\d+\s+(TABLE DATA|SEQUENCE SET|TRIGGER|POLICY|FUNCTION|TABLE|VIEW|SEQUENCE|TYPE|INDEX|CONSTRAINT|SCHEMA|EXTENSION|PUBLICATION|EVENT TRIGGER|DEFAULT ACL|ACL)\s+(\S+)\s+(.*)$/);if(m&&managed.has(m[2]))selectedManaged.push({kind:m[1],schema:m[2],object:m[3].replace(/\s+\S+$/,'')})}
const unexpectedManaged=selectedManaged.filter(x=>!['TABLE DATA','SEQUENCE SET','TRIGGER'].includes(x.kind));
const c=new Client({host:process.env.PGHOST,port:5432,user:process.env.PGUSER,password:process.env.PGPASSWORD,database:'postgres',ssl:{ca:fs.readFileSync(process.env.PGSSLROOTCERT,'utf8'),rejectUnauthorized:true},connectionTimeoutMillis:10000});
let catalog;
try{await c.connect();await c.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
  const sql=[
    "SELECT n.nspname AS schema,c.relname AS name,has_table_privilege(current_user,c.oid,'INSERT') AS can_insert FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname IN ('auth','storage','realtime','vault','cron','net') AND c.relkind IN ('r','p')",
    "SELECT n.nspname AS schema,c.relname AS name,has_sequence_privilege(current_user,c.oid,'UPDATE') AS can_set FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname IN ('auth','storage','realtime','vault','cron','net') AND c.relkind='S'",
    "SELECT n.nspname AS schema,c.relname AS name,has_table_privilege(current_user,c.oid,'TRIGGER') AS can_trigger FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace WHERE n.nspname IN ('auth','storage','realtime','vault','cron','net') AND c.relkind IN ('r','p')",
    "SELECT e.extname AS name,e.extversion AS version,n.nspname AS schema FROM pg_extension e JOIN pg_namespace n ON n.oid=e.extnamespace ORDER BY 1",
    "SELECT evtname AS name,evtenabled AS enabled,pg_get_userbyid(evtowner) AS owner FROM pg_event_trigger ORDER BY 1",
    "SELECT count(*)::int AS n FROM pg_trigger t JOIN pg_class c ON c.oid=t.tgrelid JOIN pg_namespace n ON n.oid=c.relnamespace WHERE t.tgenabled='A' AND n.nspname IN ('auth','storage','realtime','vault','cron','net')",
    "SELECT pubname AS name,pg_get_userbyid(pubowner) AS owner FROM pg_publication ORDER BY 1",
    "SELECT current_setting('session_replication_role') AS trigger_mode,(SELECT count(*)::int FROM auth.users) AS auth_users,(SELECT count(*)::int FROM vault.secrets) AS vault_secrets,(SELECT count(*)::int FROM cron.job) AS cron_jobs,(SELECT count(*)::int FROM net.http_request_queue) AS queued,(SELECT count(*)::int FROM pg_namespace WHERE nspname IN ('_ops','ai','catalog','core','orders','payments')) AS app_schemas"
  ];
  const results=[];for(const query of sql)results.push(await c.query(query));
  const [relations,sequences,triggers,extensions,events,always,publication,empty]=results;
  catalog={relations:relations.rows,sequences:sequences.rows,triggers:triggers.rows,extensions:extensions.rows,events:events.rows,always:always.rows[0].n,publication:publication.rows,empty:empty.rows[0]};
  await c.query('COMMIT');
}finally{await c.end().catch(()=>{})}
const rmap=new Map(catalog.relations.map(x=>[`${x.schema}.${x.name}`,x.can_insert]));
const smap=new Map(catalog.sequences.map(x=>[`${x.schema}.${x.name}`,x.can_set]));
const tmap=new Map(catalog.triggers.map(x=>[`${x.schema}.${x.name}`,x.can_trigger]));
const conflicts=[];
for(const x of selectedManaged){const key=`${x.schema}.${x.object}`;
  if(x.kind==='TABLE DATA'&&rmap.get(key)!==true)conflicts.push({kind:x.kind,object:key,reason:'INSERT privilege missing'});
  if(x.kind==='SEQUENCE SET'&&smap.get(key)!==true)conflicts.push({kind:x.kind,object:key,reason:'sequence UPDATE privilege missing'});
  if(x.kind==='TRIGGER'&&tmap.get(`${x.schema}.${x.object.split(' ')[0]}`)!==true)conflicts.push({kind:x.kind,object:key,reason:'TRIGGER privilege missing'});
}
for(const x of unexpectedManaged)conflicts.push({kind:x.kind,object:`${x.schema}.${x.object}`,reason:'unclassified managed DDL'});
const targetRoles=new Set(dest.sections.roles.map(x=>x.name));
for(const line of selected){const owner=line.trim().split(/\s+/).pop();if(!targetRoles.has(owner))conflicts.push({kind:'ROLE',object:owner,reason:'archive owner role absent on destination'})}
const existingManagedSignatures={};
for(const section of ['constraints','indexes','triggers','policies']){
  const target=new Map(dest.sections[section].map(x=>[`${x.schema_name}.${x.relation_name}.${x.name}`,x]));
  const common=source.sections[section].filter(x=>managed.has(x.schema_name)&&target.has(`${x.schema_name}.${x.relation_name}.${x.name}`));
  existingManagedSignatures[section]=common.length;
  for(const x of common)if(JSON.stringify(x)!==JSON.stringify(target.get(`${x.schema_name}.${x.relation_name}.${x.name}`)))conflicts.push({kind:section.toUpperCase(),object:`${x.schema_name}.${x.relation_name}.${x.name}`,reason:'existing managed definition differs'});
}
const targetRelations=new Set(dest.sections.relations.map(x=>`${x.schema_name}.${x.name}`));
const sourceRelations=new Set(source.sections.relations.map(x=>`${x.schema_name}.${x.name}`));
let foreignKeys=0,managedReferences=0;
for(const x of source.sections.constraints.filter(x=>x.contype==='f')){
  foreignKeys++;
  const m=x.definition.match(/\bREFERENCES\s+([a-z_][\w]*)\.([a-z_][\w]*)/i);
  if(!m)continue;
  const ref=`${m[1]}.${m[2]}`;
  if(!sourceRelations.has(ref))conflicts.push({kind:'FK',object:`${x.schema_name}.${x.relation_name}.${x.name}`,reason:'source referenced relation absent from inventory'});
  if(managed.has(m[1])){managedReferences++;if(!targetRelations.has(ref))conflicts.push({kind:'FK',object:`${x.schema_name}.${x.relation_name}.${x.name}`,reason:'managed referenced relation absent on destination'})}
}
const sourceExtensions=new Map(source.sections.extensions.map(x=>[x.name,`${x.version}|${x.schema_name}`]));
for(const [name,expected] of sourceExtensions){const actual=catalog.extensions.find(x=>x.name===name);if(name==='supabase_vault'&&expected==='0.3.1|vault'&&actual?.version==='0.3.2'&&actual?.schema==='vault')continue;if(!actual||`${actual.version}|${actual.schema}`!==expected)conflicts.push({kind:'EXTENSION',object:name,reason:'version or schema mismatch'})}
if(catalog.always)conflicts.push({kind:'TRIGGER',object:'managed',reason:'ALWAYS triggers bypass replica enforcement'});
if(Object.values(catalog.empty).some(x=>x!==0&&x!=='origin'))conflicts.push({kind:'TARGET',object:'Zurich',reason:'not empty or trigger mode not reset'});
const deferred=excluded.excluded.reduce((a,x)=>(a[x.reason]=(a[x.reason]||0)+1,a),{});
for(const [name,n] of [['storage.buckets_vectors',0],['storage.vector_indexes',0],['vault.secrets',5],['cron.job',14],['cron.job_run_details',4329]])if(counts.get(name)!==n)conflicts.push({kind:'SNAPSHOT',object:name,reason:'expected source count changed'});
for(const name of ['issue_graphql_placeholder','issue_pg_cron_access','issue_pg_graphql_access','issue_pg_net_access','pgrst_ddl_watch','pgrst_drop_watch'])if(!catalog.events.some(x=>x.name===name&&x.enabled==='O'&&x.owner==='supabase_admin'))conflicts.push({kind:'EVENT TRIGGER',object:name,reason:'hosted trigger missing or changed'});
const report={status:conflicts.length?'blockers':'compatible_for_guarded_main_restore',snapshot_sha256:manifest.snapshot_sha256,toc_selected:selected.length,toc_excluded:excluded.excluded.length,managed_selected:selectedManaged.reduce((a,x)=>(a[x.kind]=(a[x.kind]||0)+1,a),{}),existing_managed_signatures_compared:existingManagedSignatures,source_foreign_keys:foreignKeys,foreign_keys_to_managed_relations:managedReferences,deferred,source_nonempty_deferred:{'vault.secrets':5,'cron.job':14,'cron.job_run_details':4329},managed_always_triggers:catalog.always,extension_count:catalog.extensions.length,allowed_extension_delta:'supabase_vault 0.3.1 to 0.3.2; decryption proof pending',publication:catalog.publication,conflicts,source_unchanged:true,read_only:true};
fs.writeFileSync(`${dir}/compatibility-audit.json`,JSON.stringify(report,null,2),{mode:0o600});
console.log(JSON.stringify(report));if(conflicts.length)process.exitCode=2;
