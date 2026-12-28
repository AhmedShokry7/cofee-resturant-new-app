// Inspect Zurich extension compatibility without installing or changing extensions.
import { spawn } from 'node:child_process';
import { readFile } from 'node:fs/promises';
import { resolve } from 'node:path';

const root=resolve(import.meta.dirname,'../..');
const evidence=resolve(root,process.argv[2]??'.tmp/supabase-migration/source-extensions.json');
const ref=process.argv[3];
if(!evidence.startsWith(resolve(root,'.tmp/supabase-migration')+'\\')||!/^[a-z0-9]{20}$/.test(ref??'')||ref==='webzzasosevzymftgszn') throw new Error('Extension evidence or destination identity mismatch.');
if(!process.env.PGPASSWORD||process.env.PGPORT!=='5432'||process.env.PGDATABASE!=='postgres') throw new Error('Destination database credentials missing.');
if(process.env.PGSSLMODE!=='verify-full'||!process.env.PGSSLROOTCERT) throw new Error('Verified destination TLS required.');
const pooler=/^[a-z0-9.-]+\.pooler\.supabase\.com$/.test(process.env.PGHOST??'')&&process.env.PGUSER===`postgres.${ref}`;
const direct=process.env.PGHOST===`db.${ref}.supabase.co`&&process.env.PGUSER==='postgres';
if(!pooler&&!direct) throw new Error('Destination host or user mismatch.');
const source=JSON.parse(await readFile(evidence,'utf8'));
if(source.read_only!=='on'||source.extensions.length!==8) throw new Error('Source extension audit incomplete.');
const names=source.extensions.map(item=>item.name);
if(names.some(name=>!/^[a-z_-]+$/.test(name))) throw new Error('Unexpected extension name.');
const values=names.map(name=>`'${name}'`).join(',');
const sql=`BEGIN READ ONLY;
SELECT pg_catalog.jsonb_build_object(
  'read_only',pg_catalog.current_setting('transaction_read_only'),
  'installed',(SELECT COALESCE(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
    'name',e.extname,'version',e.extversion,'schema',n.nspname,'relocatable',e.extrelocatable,
    'config_tables',COALESCE((SELECT pg_catalog.jsonb_agg(c.oid::regclass::text ORDER BY c.oid::regclass::text) FROM pg_catalog.pg_class c WHERE c.oid=ANY(e.extconfig)),'[]'::jsonb),
    'config_conditions',e.extcondition,
    'extension_dependencies',COALESCE((SELECT pg_catalog.jsonb_agg(dep.extname ORDER BY dep.extname) FROM pg_catalog.pg_depend d JOIN pg_catalog.pg_extension dep ON d.refclassid='pg_catalog.pg_extension'::regclass AND d.refobjid=dep.oid WHERE d.classid='pg_catalog.pg_extension'::regclass AND d.objid=e.oid),'[]'::jsonb)
  ) ORDER BY e.extname),'[]'::jsonb) FROM pg_catalog.pg_extension e JOIN pg_catalog.pg_namespace n ON n.oid=e.extnamespace WHERE e.extname IN (${values})),
  'available',(SELECT COALESCE(pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object('name',v.name,'version',v.version,'schema',v.schema,'requires',v.requires)),'[]'::jsonb) FROM pg_catalog.pg_available_extension_versions v WHERE v.name IN (${values})),
  'cron_launch_active_jobs',(SELECT setting FROM pg_catalog.pg_settings WHERE name='cron.launch_active_jobs')
);
COMMIT;`;
const child=spawn(resolve(root,'.tmp/postgresql-17.12-portable/pgsql/bin/psql.exe'),['-X','-w','-q','-A','-t','-v','ON_ERROR_STOP=1','-c',sql],{env:{...process.env,PGCONNECT_TIMEOUT:'10'},stdio:['ignore','pipe','pipe'],windowsHide:true});
const chunks=[];child.stdout.on('data',bytes=>chunks.push(bytes));child.stderr.resume();
const code=await new Promise(done=>child.once('close',done));
if(code!==0) throw new Error('Destination extension read-only query failed.');
const result=JSON.parse(Buffer.concat(chunks).toString('utf8'));
if(result.read_only!=='on') throw new Error('Extension query was not read-only.');
const installed=new Map(result.installed.map(item=>[item.name,item]));
const exact=[];
for(const extension of source.extensions) {
  const actual=installed.get(extension.name);
  const available=result.available.some(item=>item.name===extension.name&&item.version===extension.version);
  const availableRecord=result.available.find(item=>item.name===extension.name&&item.version===extension.version);
  const canonical=value=>JSON.stringify((value??[]).slice().sort());
  const configMatch=!!actual&&canonical(actual.config_tables)===canonical(extension.config_tables)&&canonical(actual.config_conditions)===canonical(extension.config_conditions)&&canonical(actual.extension_dependencies)===canonical(extension.extension_dependencies)&&actual.relocatable===extension.relocatable;
  const dependenciesAvailable=!!availableRecord&&canonical(availableRecord.requires)===canonical(extension.available_version_requires);
  exact.push({name:extension.name,source_version:extension.version,source_schema:extension.schema,destination_version:actual?.version??null,destination_schema:actual?.schema??null,exact_version_available:available,dependencies_available:dependenciesAvailable,installed_match:!!actual&&actual.version===extension.version&&actual.schema===extension.schema&&configMatch});
}
const unavailable=exact.filter(item=>!item.exact_version_available||!item.dependencies_available);
const installedMismatches=exact.filter(item=>!item.installed_match);
process.stdout.write(JSON.stringify({status:unavailable.length||installedMismatches.length?'extension_rehearsal_blocked':'extensions_match',exact_versions_unavailable:unavailable.map(item=>item.name),installed_or_schema_mismatches:installedMismatches.map(item=>item.name),cron_launch_active_jobs:result.cron_launch_active_jobs,extensions:exact,read_only:true})+'\n');
if(unavailable.length||installedMismatches.length) process.exitCode=2;
