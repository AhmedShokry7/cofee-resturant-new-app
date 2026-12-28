// GET only. Persist a revealed destination server key outside Git, never print it.
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
const text=fs.readFileSync('.env copy','utf8');
const token=text.split(/\r?\n/).find(x=>x.startsWith('SUPABASE_ACCESS_TOKEN='))?.slice('SUPABASE_ACCESS_TOKEN='.length).trim().replace(/^(['"])(.*)\1$/,'$2');
if(!token)throw new Error('Destination access token missing');
const ref='rvmrcmxktkfjaknohopv';
const response=await fetch(`https://api.supabase.com/v1/projects/${ref}/api-keys?reveal=true`,{headers:{Authorization:`Bearer ${token}`},signal:AbortSignal.timeout(10000)});
if(!response.ok){console.log(JSON.stringify({status:response.status,server_key_saved:false,secret_values_printed:false}));process.exit(0)}
const keys=await response.json();
const entries=Array.isArray(keys)?keys:[];
const selected=entries.find(x=>x.type==='secret'&&x.name==='default'&&x.api_key?.startsWith('sb_secret_'))||entries.find(x=>x.type==='secret'&&x.api_key?.startsWith('sb_secret_'))||entries.find(x=>x.name==='service_role'&&x.api_key);
if(selected){
  const file=path.join(os.homedir(),'.supabase-migration-config','zurich-destination.env');
  const name='DEST_SERVICE_ROLE_KEY';
  const lines=fs.readFileSync(file,'utf8').split(/\r?\n/);
  const line=`${name}=${selected.api_key}`;
  const index=lines.findIndex(x=>x.startsWith(`${name}=`));
  if(index>=0)lines[index]=line;else lines.push(line);
  fs.writeFileSync(file,lines.join('\n'));
}
console.log(JSON.stringify({status:response.status,key_types:entries.map(x=>({type:x.type,name:x.name})),server_key_saved:!!selected,secret_values_printed:false}));
