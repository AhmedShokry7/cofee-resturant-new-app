// Approved destination-only password change. No source request or credential output.
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {randomBytes} from 'node:crypto';
import {createRequire} from 'node:module';
const require=createRequire(import.meta.url),{Client}=require('../../.tmp/pg-bench/node_modules/pg');
if(process.env.APPROVE_ZURICH_REHEARSAL!=='rvmrcmxktkfjaknohopv')throw new Error('Explicit Zurich rehearsal approval gate missing');
const file=path.join(os.homedir(),'.supabase-migration-config','zurich-destination.env');
const text=fs.readFileSync(file,'utf8');
const get=name=>text.split(/\r?\n/).find(x=>x.startsWith(`${name}=`))?.slice(name.length+1).trim();
const ref=get('DEST_PROJECT_REF'),token=get('DEST_SUPABASE_ACCESS_TOKEN'),host=get('PGHOST'),user=get('PGUSER'),old=get('PGPASSWORD'),ca=fs.readFileSync(get('PGSSLROOTCERT'),'utf8');
if(ref!=='rvmrcmxktkfjaknohopv'||get('DEST_REGION')!=='eu-central-2'||!host?.endsWith('.pooler.supabase.com')||user!==`postgres.${ref}`||!old||!token||!ca.startsWith('-----BEGIN CERTIFICATE-----'))throw new Error('Private Zurich config invalid');
const next=randomBytes(48).toString('base64url');
function setValue(content,name,value){const lines=content.split(/\r?\n/);const i=lines.findIndex(x=>x.startsWith(`${name}=`));if(i>=0)lines[i]=`${name}=${value}`;else lines.push(`${name}=${value}`);return lines.join('\n')}
fs.writeFileSync(file,setValue(text,'DEST_NEXT_PGPASSWORD',next));
const response=await fetch(`https://api.supabase.com/v1/projects/${ref}/database/password`,{method:'PATCH',headers:{Authorization:`Bearer ${token}`,'Content-Type':'application/json'},body:JSON.stringify({password:next}),signal:AbortSignal.timeout(30000)});
if(response.status!==200){console.log(JSON.stringify({destination_password_update_status:response.status,connection_verified:false,secret_values_printed:false}));process.exit(2)}
let verified=false,code=null;
for(let i=0;i<8;i++){
  const client=new Client({host,port:5432,user,password:next,database:'postgres',ssl:{ca,rejectUnauthorized:true},connectionTimeoutMillis:8000,query_timeout:8000});
  try{await client.connect();const r=await client.query("BEGIN READ ONLY; SELECT current_setting('transaction_read_only') AS read_only; COMMIT;");verified=Array.isArray(r)&&r[1]?.rows?.[0]?.read_only==='on';if(verified)break}
  catch(e){code=e.code||'CONNECT_FAILURE'}finally{await client.end().catch(()=>{})}
  await new Promise(resolve=>setTimeout(resolve,2000));
}
if(!verified){console.log(JSON.stringify({destination_password_update_status:200,connection_verified:false,error_code:code,secret_values_printed:false,pending_password_saved_privately:true}));process.exit(2)}
const updated=setValue(fs.readFileSync(file,'utf8'),'PGPASSWORD',next).split(/\r?\n/).filter(x=>!x.startsWith('DEST_NEXT_PGPASSWORD=')).join('\n');
fs.writeFileSync(file,updated);
const envCopy='.env copy';
fs.writeFileSync(envCopy,setValue(fs.readFileSync(envCopy,'utf8'),'PASSWORD',next));
console.log(JSON.stringify({destination_password_updated:true,read_only_tls_connection_verified:true,source_contacted:false,secret_values_printed:false}));
