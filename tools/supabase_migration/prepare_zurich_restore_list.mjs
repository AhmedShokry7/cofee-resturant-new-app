// Classify every excluded TOC entry. This prepares a candidate; it never writes a database.
import fs from 'node:fs';
import path from 'node:path';
const tocFile='.tmp/supabase-migration/zurich-restore-main.toc';
const dest=JSON.parse(fs.readFileSync('.tmp/supabase-migration/destination-inventory/inventory.json','utf8'));
const source=JSON.parse(fs.readFileSync('.tmp/supabase-migration/source-inventory/inventory.json','utf8'));
if(dest.destination_project_ref!=='rvmrcmxktkfjaknohopv'||source.source_project_ref!=='webzzasosevzymftgszn')throw new Error('Inventory identity mismatch');
const managed=new Set(['auth','storage','realtime','vault','extensions','cron','net','graphql','graphql_public','pgbouncer','postgrest']);
const by=(items,fn)=>new Set((items||[]).map(fn));
const schemas=by(dest.sections.schemas,x=>x.name),relations=by(dest.sections.relations,x=>`${x.schema_name}.${x.name}`),types=by(dest.sections.types,x=>`${x.schema_name}.${x.name}`),functions=by(dest.sections.functions,x=>`${x.schema_name}.${x.name}(${x.arguments})`),indexes=by(dest.sections.indexes,x=>`${x.schema_name}.${x.name}`),constraints=by(dest.sections.constraints,x=>`${x.schema_name}.${x.relation_name}.${x.name}`),triggers=by(dest.sections.triggers,x=>`${x.schema_name}.${x.relation_name}.${x.name}`),columns=by(dest.sections.columns,x=>`${x.schema_name}.${x.relation_name}.${x.name}`),publications=by(dest.sections.publications,x=>x.name),extensions=by(dest.sections.extensions,x=>x.name);
const managedRelations=(source.sections.relations||[]).filter(x=>managed.has(x.schema_name)&&relations.has(`${x.schema_name}.${x.name}`));
for(const x of managedRelations){const target=dest.sections.relations.find(y=>y.schema_name===x.schema_name&&y.name===x.name);if(x.relkind!==target.relkind||x.relpersistence!==target.relpersistence||x.relrowsecurity!==target.relrowsecurity||x.relforcerowsecurity!==target.relforcerowsecurity)throw new Error(`Existing managed relation differs: ${x.schema_name}.${x.name}`)}
for(const x of (source.sections.columns||[]).filter(x=>managed.has(x.schema_name)&&columns.has(`${x.schema_name}.${x.relation_name}.${x.name}`))){const target=dest.sections.columns.find(y=>y.schema_name===x.schema_name&&y.relation_name===x.relation_name&&y.name===x.name);for(const field of ['data_type','not_null','identity_kind','default_expression'])if(JSON.stringify(x[field])!==JSON.stringify(target[field]))throw new Error(`Existing managed column differs: ${x.schema_name}.${x.relation_name}.${x.name}`)}
const kinds=['MATERIALIZED VIEW DATA','PUBLICATION TABLES IN SCHEMA','SEQUENCE OWNED BY','FK CONSTRAINT','CHECK CONSTRAINT','DEFAULT ACL','TABLE ATTACH','TABLE DATA','SEQUENCE SET','MATERIALIZED VIEW','FOREIGN TABLE','PUBLICATION TABLE','ROW SECURITY','SECURITY LABEL','EVENT TRIGGER','SCHEMA','EXTENSION','TABLE','VIEW','SEQUENCE','TYPE','FUNCTION','INDEX','CONSTRAINT','TRIGGER','POLICY','DEFAULT','COMMENT','ACL','PUBLICATION'];
const content=fs.readFileSync(tocFile,'utf8');const lines=content.split(/\r?\n/);
const reasons={},excluded=[],unknownExamples=[],unknownHeads={};let included=0,unknown=0;
const decision=line=>{
  const body=line.replace(/^\d+;\s+\d+\s+\d+\s+/,'');
  const kind=kinds.find(k=>body.startsWith(`${k} `));if(!kind){unknown++;const head=body.split(' ').slice(0,2).join(' ');unknownHeads[head]=(unknownHeads[head]||0)+1;if(unknownExamples.length<25)unknownExamples.push(body);return null}
  const parts=body.slice(kind.length+1).trim().split(' '),schema=parts[0],rest=parts.slice(1).join(' ');
  const object=rest.replace(/\s+\S+$/,'').trim();
  const key=`${schema}.${object}`;
  if(kind==='EXTENSION'&&extensions.has(rest.trim()))return 'existing_official_extension';
  if(kind==='SCHEMA'&&schemas.has(object))return 'existing_managed_schema';
  if(/realtime\s+messages_2026_12_/.test(body))return 'empty_transient_realtime_partition';
  if(kind==='TABLE DATA'&&['auth.schema_migrations','realtime.schema_migrations','storage.migrations'].includes(key))return 'destination_platform_ledger';
  if(kind==='TABLE DATA'&&key==='cron.job')return 'withheld_active_cron_jobs';
  if(kind==='TABLE DATA'&&key==='cron.job_run_details')return 'preserved_offline_pg_cron_run_history_requires_sequence_owner';
  if(kind==='TABLE DATA'&&['storage.buckets_vectors','storage.vector_indexes'].includes(key))return 'empty_managed_table_no_insert_privilege';
  if(kind==='TABLE DATA'&&key==='vault.secrets')return 'deferred_vault_secret_recovery';
  if(kind==='POLICY'&&schema==='storage')return 'deferred_managed_storage_policy';
  if(kind==='PUBLICATION TABLE'&&schema==='realtime'&&object.startsWith('supabase_realtime_messages_publication '))return 'deferred_managed_realtime_publication_table';
  if(kind==='SEQUENCE SET'&&key==='cron.jobid_seq')return 'withheld_cron_job_sequence';
  if(kind==='SEQUENCE SET'&&key==='cron.runid_seq')return 'deferred_pg_cron_run_sequence_owner';
  if(kind==='EVENT TRIGGER'&&object==='ensure_rls')return 'deferred_hosted_rls_guard_event_trigger';
  if(kind==='EVENT TRIGGER'&&schema==='-'&&['issue_graphql_placeholder','issue_pg_cron_access','issue_pg_graphql_access','issue_pg_net_access','pgrst_ddl_watch','pgrst_drop_watch'].includes(object))return 'existing_hosted_event_trigger';
  if(kind==='DEFAULT ACL'&&schema==='public'&&body.endsWith(' supabase_admin'))return 'existing_hosted_default_acl';
  if(kind==='ACL'&&schema==='pg_catalog'&&object==='FUNCTION pg_reload_conf()')return 'deferred_managed_pg_catalog_acl';
  if(kind==='PUBLICATION'&&object==='supabase_realtime_messages_publication')return 'deferred_managed_realtime_messages_publication';
  if(['TABLE','VIEW','MATERIALIZED VIEW','FOREIGN TABLE','SEQUENCE','SEQUENCE OWNED BY'].includes(kind)&&relations.has(key))return 'existing_managed_relation';
  if(kind==='TYPE'&&types.has(key))return 'existing_managed_type';
  if(kind==='FUNCTION'&&schema==='pgbouncer'&&object==='get_auth(text)')return 'existing_platform_pooler_function';
  if(kind==='FUNCTION'&&managed.has(schema)){
    const m=object.match(/^([^()]+)\((.*)\)$/);
    if(m){
      const arity=m[2]?m[2].split(',').length:0;
      const match=x=>x.schema_name===schema&&x.name===m[1]&&(x.arguments?x.arguments.split(',').filter(a=>!/^\s*OUT\s/i.test(a)).length:0)===arity;
      const src=source.sections.functions.filter(match),dst=dest.sections.functions.filter(match);
      if(src.length===1&&dst.length===1){
        if(JSON.stringify(src[0])!==JSON.stringify(dst[0]))throw new Error(`Existing managed function differs: ${schema}.${m[1]}`);
        return 'existing_managed_function';
      }
    }
  }
  if(kind==='FUNCTION'&&functions.has(key))return 'existing_managed_function';
  if(kind==='INDEX'&&indexes.has(key))return 'existing_managed_index';
  if(['CONSTRAINT','FK CONSTRAINT','CHECK CONSTRAINT'].includes(kind)){const [table,name]=object.split(' ');if(constraints.has(`${schema}.${table}.${name}`))return 'existing_managed_constraint'}
  if(kind==='TRIGGER'){const [table,name]=object.split(' ');if(triggers.has(`${schema}.${table}.${name}`))return 'existing_managed_trigger'}
  if(kind==='DEFAULT'){const [table,name]=object.split(' ');if(columns.has(`${schema}.${table}.${name}`))return 'existing_managed_column_default'}
  if(kind==='ROW SECURITY'&&relations.has(key))return 'existing_managed_rls_flag';
  if(kind==='PUBLICATION'&&publications.has(object))return 'existing_realtime_publication';
  if(['ACL','DEFAULT ACL','COMMENT'].includes(kind)&&((schema==='-'&&/EXTENSION|SCHEMA/.test(rest))||managed.has(schema)))return 'deferred_managed_metadata_or_grants';
  return null;
};
const output=lines.map(line=>{if(!/^\d+;/.test(line))return line;const why=decision(line);if(why){reasons[why]=(reasons[why]||0)+1;excluded.push({id:line.match(/^\d+/)?.[0],reason:why});return `; ${line}`}included++;return line}).join('\n');
if((reasons.withheld_active_cron_jobs||0)!==1||(reasons.destination_platform_ledger||0)!==3||(reasons.empty_transient_realtime_partition||0)<7||unknown!==0)throw new Error('Mandatory safe exclusion or TOC type mismatch');
const folder='.tmp/supabase-migration/zurich-rehearsal';fs.mkdirSync(folder,{recursive:true});
fs.writeFileSync(path.join(folder,'main-restore.toc'),output,{mode:0o600});
fs.writeFileSync(path.join(folder,'excluded-toc.json'),JSON.stringify({source_snapshot:'ab36fa88348d85215e38f8f46928683275a8d9fbe4f8f9b5e473cb20bc6c502a',destination_ref:dest.destination_project_ref,excluded},null,2),{mode:0o600});
console.log(JSON.stringify({status:'candidate_restore_list_prepared',included,excluded:excluded.length,unrecognized_types_included:unknown,unrecognized_heads:unknownHeads,exclusion_reasons:reasons,cron_jobs_will_not_run:true,source_archive_unchanged:true,destination_writes:false}));
