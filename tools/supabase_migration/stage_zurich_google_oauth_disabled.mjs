// Recover the source Google OAuth client into Zurich while keeping it disabled.
import fs from 'node:fs';
import {createDecipheriv,createHash,scryptSync} from 'node:crypto';
const REF='rvmrcmxktkfjaknohopv',SET='D:/source-backup-set-20261226-v8';
if(process.env.APPROVE_ZURICH_REHEARSAL!==REF||process.env.DEST_PROJECT_REF!==REF||process.env.MIGRATION_BACKUP_SET_DIR!==String.raw`D:\source-backup-set-20261226-v8`||!process.env.MIGRATION_BACKUP_PASSPHRASE||!process.env.DEST_SUPABASE_ACCESS_TOKEN)throw new Error('Approved Zurich rehearsal and recovery key required');
const hash=b=>createHash('sha256').update(b).digest('hex');
const m=JSON.parse(fs.readFileSync(`${SET}/configuration/manifest.json`));
const e=m.entries.find(x=>x.name==='auth_v1');
if(!m.complete||m.source_project_ref!=='webzzasosevzymftgszn'||!e)throw new Error('Source Auth archive invalid');
const b=fs.readFileSync(`${SET}/configuration/${e.file}`);
if(hash(b)!==e.encrypted_sha256)throw new Error('Source Auth archive ciphertext mismatch');
const d=createDecipheriv('aes-256-gcm',scryptSync(process.env.MIGRATION_BACKUP_PASSPHRASE,b.subarray(8,24),32),b.subarray(24,36));d.setAuthTag(b.subarray(-16));
const p=Buffer.concat([d.update(b.subarray(36,-16)),d.final()]);
if(hash(p)!==e.plaintext_sha256)throw new Error('Source Auth archive plaintext mismatch');
const source=JSON.parse(p.toString('utf8'));
if(source.external_google_enabled!==true||!source.external_google_client_id||!source.external_google_secret||/^\*+$/.test(source.external_google_secret))throw new Error('Source Google OAuth evidence incomplete');
// The first guarded PATCH of the archived field produced a different opaque
// read-back. Never replay that value or enable Google OAuth from this capture.
// A usable client secret must come from the authorized Google credential store.
if(!process.argv.includes('--inspect'))throw new Error('Archived Google OAuth secret is not independently verifiable; operator credential required');
const url=`https://api.supabase.com/v1/projects/${REF}/config/auth`,headers={Authorization:`Bearer ${process.env.DEST_SUPABASE_ACCESS_TOKEN}`};
async function get(){const r=await fetch(url,{headers,signal:AbortSignal.timeout(20000)});if(!r.ok)throw new Error(`Destination Auth read ${r.status}`);return await r.json()}
const before=await get();
if(before.external_google_enabled!==false)throw new Error('Destination Google OAuth must remain disabled');
if(process.argv.includes('--inspect')){
  const value=before.external_google_secret;
  console.log(JSON.stringify({status:'disabled_google_oauth_secret_readback_shape',client_id_equal:before.external_google_client_id===source.external_google_client_id,nonce_policy_equal:before.external_google_skip_nonce_check===source.external_google_skip_nonce_check,secret_equal:value===source.external_google_secret,destination_equals_hash_of_archived_value:value===hash(source.external_google_secret),secret_type:typeof value,secret_length:typeof value==='string'?value.length:-1,source_secret_length:source.external_google_secret.length,secret_masked:typeof value==='string'&&/^\*+$/.test(value),values_printed:false}));
  process.exit(0);
}
const keys=['external_google_client_id','external_google_secret','external_google_skip_nonce_check'];
const change=Object.fromEntries(keys.filter(k=>before[k]!==source[k]&&!(k==='external_google_secret'&&typeof before[k]==='string'&&/^\*+$/.test(before[k]))).map(k=>[k,source[k]]));
if(Object.keys(change).length){const r=await fetch(url,{method:'PATCH',headers:{...headers,'Content-Type':'application/json'},body:JSON.stringify(change),signal:AbortSignal.timeout(30000)});if(!r.ok)throw new Error(`Destination Auth stage ${r.status}`)}
const after=await get();
const masked=typeof after.external_google_secret==='string'&&/^\*+$/.test(after.external_google_secret);
const mismatches=keys.filter(k=>k!=='external_google_secret'&&after[k]!==source[k]);
if(after.external_google_enabled!==false||mismatches.length||(!masked&&after.external_google_secret!==source.external_google_secret))throw new Error(`Disabled Google OAuth read-back mismatch: ${mismatches.join(',')}; enabled=${after.external_google_enabled}; secret_type=${typeof after.external_google_secret}; secret_length=${typeof after.external_google_secret==='string'?after.external_google_secret.length:-1}; source_length=${source.external_google_secret.length}`);
console.log(JSON.stringify({status:'zurich_google_oauth_credentials_staged_disabled',fields_verified:masked?2:3,secret_readback_masked:masked,fields_changed:Object.keys(change).length,oauth_enabled:false,external_calls_made:false,source_unchanged:true,values_printed:false}));
