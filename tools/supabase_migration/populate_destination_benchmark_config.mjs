// Discovers through GET only, then updates the existing private outside-Git file.
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
const env=fs.readFileSync('.env copy','utf8');
const get=name=>env.split(/\r?\n/).find(x=>x.startsWith(`${name}=`))?.slice(name.length+1).trim().replace(/^(['"])(.*)\1$/,'$2');
const token=get('SUPABASE_ACCESS_TOKEN'),password=get('PASSWORD'),url=get('SUPABASE_URL'),publishable=get('SUPABASE_PUBLISHABLE_KEY');
const ref='rvmrcmxktkfjaknohopv';
if(!token||!password||!publishable||url!==`https://${ref}.supabase.co`||/[\r\n]/.test(token+password+publishable))throw new Error('Destination credentials missing or invalid');
async function api(route){const r=await fetch(`https://api.supabase.com${route}`,{headers:{Authorization:`Bearer ${token}`},signal:AbortSignal.timeout(10000)});if(!r.ok)throw new Error(`Management API GET failed: HTTP ${r.status}`);return r.json()}
const project=await api(`/v1/projects/${ref}`);
if(project.ref!==ref||project.region!=='eu-central-2'||project.status!=='ACTIVE_HEALTHY')throw new Error('Zurich destination identity, region, or health mismatch');
const pooler=await api(`/v1/projects/${ref}/config/database/pooler`);
const record=pooler.find(x=>x.db_host&&x.db_user===`postgres.${ref}`&&x.db_name==='postgres');
if(!record||!record.db_host.match(/^[a-z0-9.-]+\.pooler\.supabase\.com$/))throw new Error('No validated pooler record');
const dir=path.join(os.homedir(),'.supabase-migration-config');
const file=path.join(dir,'zurich-destination.env');
if(!fs.statSync(file).isFile())throw new Error('Private destination file missing');
const caPath=path.join(dir,'prod-ca-2021.crt');
const caSource='.tmp/supabase-migration/prod-ca-2021.crt';
if(!fs.readFileSync(caSource,'utf8').startsWith('-----BEGIN CERTIFICATE-----'))throw new Error('CA file invalid');
fs.copyFileSync(caSource,caPath);
const values={DEST_PROJECT_REF:ref,DEST_REGION:project.region,DEST_SUPABASE_URL:url,PGHOST:record.db_host,PGPORT:'5432',PGUSER:`postgres.${ref}`,PGDATABASE:'postgres',PGPASSWORD:password,PGSSLMODE:'verify-full',PGSSLROOTCERT:caPath,DEST_SUPABASE_ACCESS_TOKEN:token,DEST_PUBLISHABLE_KEY:publishable,DEST_POSTGRES_VERSION:project.database?.version||''};
const lines=fs.readFileSync(file,'utf8').split(/\r?\n/);
const seen=new Set();
const updated=lines.map(line=>{const m=line.match(/^([A-Z][A-Z0-9_]*)=/);if(!m||!(m[1] in values))return line;seen.add(m[1]);return `${m[1]}=${values[m[1]]}`});
for(const [name,value] of Object.entries(values))if(!seen.has(name))updated.push(`${name}=${value}`);
fs.writeFileSync(file,updated.join('\n'));
console.log(JSON.stringify({status:'private_destination_config_populated',project_ref:ref,verified_region:project.region,session_pooler_host:record.db_host,remote_methods:['GET'],secret_values_printed:false}));
