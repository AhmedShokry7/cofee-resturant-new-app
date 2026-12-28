// Strict metadata comparison. No catalog section is silently excluded.
import { createHash } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { resolve } from 'node:path';

const root=resolve(import.meta.dirname,'../..');
const privateRoot=resolve(root,'.tmp/supabase-migration');
const sourcePath=resolve(root,process.argv[2]??'.tmp/supabase-migration/source-inventory/inventory.json');
const targetPath=resolve(root,process.argv[3]??'.tmp/supabase-migration/destination-inventory/inventory.json');
const ref=process.argv[4];
if(!sourcePath.startsWith(privateRoot+'\\')||!targetPath.startsWith(privateRoot+'\\')||!/^[a-z0-9]{20}$/.test(ref??'')||ref==='webzzasosevzymftgszn') throw new Error('Private evidence or destination identity mismatch.');
const source=JSON.parse(await readFile(sourcePath,'utf8'));
const target=JSON.parse(await readFile(targetPath,'utf8'));
if(source.source_project_ref!=='webzzasosevzymftgszn'||target.destination_project_ref!==ref||target.destination_region!=='eu-central-2') throw new Error('Inventory project identity mismatch.');
const sections=['schemas','relations','columns','constraints','indexes','functions','triggers','policies','extensions','types','publications','publication_tables','roles','role_memberships','table_grants','sequences','storage_buckets','storage_objects','cron_jobs','migration_ledger','vault_references','edge_functions','management_storage_buckets','auth_config_keys','edge_secret_names'];
function canonical(value) {
  if(Array.isArray(value)) return value.map(canonical);
  if(value&&typeof value==='object') return Object.fromEntries(Object.keys(value).sort().filter(key=>key!=='estimated_rows').map(key=>[key,canonical(value[key])]));
  return value;
}
function digest(value) {return createHash('sha256').update(JSON.stringify(canonical(value))).digest('hex');}
function identity(value) {
  if(typeof value==='string') return value;
  return [value.schema_name??value.schemaname??value.table_schema??value.bucket_id??value.pubname??'',value.relation_name??value.table_name??value.tablename??'',value.name??value.policyname??value.sequencename??value.id??value.version??''].filter(Boolean).join('.').slice(0,180);
}
const results=[];
for(const name of sections) {
  const left=source.sections[name],right=target.sections[name];
  if(!Array.isArray(left)||!Array.isArray(right)) {results.push({section:name,status:'missing_section',source_present:Array.isArray(left),destination_present:Array.isArray(right)});continue;}
  const leftMap=new Map(),rightMap=new Map();
  for(const item of left) {const hash=digest(item),entry=leftMap.get(hash)??{count:0,identity:identity(item)};entry.count++;leftMap.set(hash,entry);}
  for(const item of right) {const hash=digest(item),entry=rightMap.get(hash)??{count:0,identity:identity(item)};entry.count++;rightMap.set(hash,entry);}
  const missing=[],extra=[];
  for(const [hash,item] of leftMap) if(item.count>(rightMap.get(hash)?.count??0)) missing.push({identity:item.identity,count:item.count-(rightMap.get(hash)?.count??0)});
  for(const [hash,item] of rightMap) if(item.count>(leftMap.get(hash)?.count??0)) extra.push({identity:item.identity,count:item.count-(leftMap.get(hash)?.count??0)});
  results.push({section:name,status:missing.length||extra.length?'mismatch':'match',source_count:left.length,destination_count:right.length,missing_count:missing.reduce((sum,item)=>sum+item.count,0),extra_count:extra.reduce((sum,item)=>sum+item.count,0),first_missing:missing.slice(0,6),first_extra:extra.slice(0,6)});
}
const mismatches=results.filter(item=>item.status!=='match');
process.stdout.write(JSON.stringify({status:mismatches.length?'metadata_mismatch':'metadata_match',sections_compared:sections.length,sections_with_mismatch:mismatches.length,excluded_volatile_fields:['relations.estimated_rows'],results})+'\n');
if(mismatches.length) process.exitCode=2;
