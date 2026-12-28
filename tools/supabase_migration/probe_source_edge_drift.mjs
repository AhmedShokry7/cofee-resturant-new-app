// Read-only source check against the accepted encrypted configuration capture.
// Reports changed configuration names, never values or digests.
import fs from 'node:fs';
import path from 'node:path';
import {createHash,createDecipheriv,scryptSync} from 'node:crypto';

const SOURCE='webzzasosevzymftgszn', SET=String.raw`D:\source-backup-set-20261226-v8`;
if(process.env.MIGRATION_BACKUP_SET_DIR!==SET||!process.env.MIGRATION_BACKUP_PASSPHRASE)throw new Error('Detached backup evidence required.');
const token=fs.readFileSync('.env','utf8').split(/\r?\n/).find(x=>x.startsWith('SUPABASE_ACCESS_TOKEN='))?.slice(22).trim().replace(/^(['"])(.*)\1$/,'$2');
if(!token)throw new Error('Authorized source read token unavailable.');
const manifest=JSON.parse(fs.readFileSync(path.join(SET,'configuration','manifest.json'))),e=manifest.entries.find(x=>x.name==='edge_secrets_v1');
const b=fs.readFileSync(path.join(SET,'configuration',e.file)),sha=x=>createHash('sha256').update(x).digest('hex');
if(!manifest.complete||manifest.source_project_ref!==SOURCE||sha(b)!==e.encrypted_sha256)throw new Error('Accepted Edge evidence mismatch.');
const d=createDecipheriv('aes-256-gcm',scryptSync(process.env.MIGRATION_BACKUP_PASSPHRASE,b.subarray(8,24),32),b.subarray(24,36));d.setAuthTag(b.subarray(-16));
const old=JSON.parse(Buffer.concat([d.update(b.subarray(36,-16)),d.final()]).toString('utf8'));
const headers={Authorization:`Bearer ${token}`};
async function get(url){const r=await fetch(url,{headers,signal:AbortSignal.timeout(20000)});if(!r.ok)throw new Error(`Source read failed (HTTP ${r.status}).`);return await r.json()}
const [current,functions]=await Promise.all([get(`https://api.supabase.com/v1/projects/${SOURCE}/secrets`),get(`https://api.supabase.com/v1/projects/${SOURCE}/functions`)]);
const prior=new Map(old.map(x=>[x.name,x.value])),now=new Map(current.map(x=>[x.name,x.value]));
const changed=[...now].filter(([n,v])=>prior.has(n)&&prior.get(n)!==v).map(([n])=>n).sort();
const added=[...now.keys()].filter(n=>!prior.has(n)).sort(),removed=[...prior.keys()].filter(n=>!now.has(n)).sort();
const edge=JSON.parse(fs.readFileSync(path.join(SET,'edge','manifest.json'))),capturedFunctions=new Map(edge.entries.map(x=>[x.slug,x]));
const functionDrift=functions.filter(x=>!capturedFunctions.has(x.slug)||Number(x.version)!==Number(capturedFunctions.get(x.slug).deployed_version)||Boolean(x.verify_jwt)!==Boolean(capturedFunctions.get(x.slug).verify_jwt)).map(x=>x.slug).sort();
console.log(JSON.stringify({status:'source_edge_read_only_drift_check',captured_secrets:old.length,current_secrets:current.length,changed_names:changed,added_names:added,removed_names:removed,current_function_count:functions.length,function_metadata_drift:functionDrift,source_writes:false,values_printed:false}));
