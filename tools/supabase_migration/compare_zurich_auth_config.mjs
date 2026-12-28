// Read-only project Auth configuration diff; names only, no values.
import fs from 'node:fs';
import {createHash,createDecipheriv,scryptSync} from 'node:crypto';
const SOURCE='webzzasosevzymftgszn',REF='rvmrcmxktkfjaknohopv',SET=String.raw`D:\source-backup-set-20261226-v8`;
if(process.env.DEST_PROJECT_REF!==REF||process.env.MIGRATION_BACKUP_SET_DIR!==SET||!process.env.MIGRATION_BACKUP_PASSPHRASE||!process.env.DEST_SUPABASE_ACCESS_TOKEN)throw new Error('Verified Zurich config and source archive required.');
const manifest=JSON.parse(fs.readFileSync(`${SET}\\configuration\\manifest.json`)),e=manifest.entries.find(x=>x.name==='auth_v1'),b=fs.readFileSync(`${SET}\\configuration\\${e.file}`);
if(!manifest.complete||manifest.source_project_ref!==SOURCE||createHash('sha256').update(b).digest('hex')!==e.encrypted_sha256)throw new Error('Source Auth evidence mismatch.');
const d=createDecipheriv('aes-256-gcm',scryptSync(process.env.MIGRATION_BACKUP_PASSPHRASE,b.subarray(8,24),32),b.subarray(24,36));d.setAuthTag(b.subarray(-16));
const plain=Buffer.concat([d.update(b.subarray(36,-16)),d.final()]);if(createHash('sha256').update(plain).digest('hex')!==e.plaintext_sha256)throw new Error('Source Auth plaintext mismatch.');
const before=JSON.parse(plain.toString('utf8'));
const r=await fetch(`https://api.supabase.com/v1/projects/${REF}/config/auth`,{headers:{Authorization:`Bearer ${process.env.DEST_SUPABASE_ACCESS_TOKEN}`},signal:AbortSignal.timeout(20000)});
if(!r.ok)throw new Error(`Zurich Auth config read HTTP ${r.status}`);
const after=await r.json();
function flatten(v,p='',out={}){if(v&&typeof v==='object'&&!Array.isArray(v)){for(const [k,x] of Object.entries(v))flatten(x,p?`${p}.${k}`:k,out)}else out[p]=v;return out}
const a=flatten(before),z=flatten(after),all=[...new Set([...Object.keys(a),...Object.keys(z)])].sort();
const changed=all.filter(k=>JSON.stringify(a[k])!==JSON.stringify(z[k]));
const relevant=changed.filter(k=>/provider|smtp|sms|hook|redirect|site_url|jwt|email|phone|oauth|external/i.test(k));
const sourceSecretState={};for(const name of ['external_google_secret','smtp_pass','hook_send_email_secrets','hook_send_sms_secrets']){const v=a[name];sourceSecretState[name]={present:typeof v==='string'&&v.length>0,masked:typeof v==='string'&&/^\*+$/.test(v),different:JSON.stringify(v)!==JSON.stringify(z[name])}}
const sourceControls=Object.fromEntries(['external_google_enabled','hook_send_email_enabled','hook_send_sms_enabled'].map(name=>[name,typeof a[name]==='boolean'?a[name]:'other']));
const phoneNames=['external_phone_enabled','sms_provider','sms_autoconfirm','hook_send_sms_enabled'];
const phoneControls=Object.fromEntries(phoneNames.map(name=>[name,{source:typeof a[name]==='boolean'||name==='sms_provider'?a[name]:'unavailable',destination:typeof z[name]==='boolean'||name==='sms_provider'?z[name]:'unavailable'}]));
console.log(JSON.stringify({status:'auth_config_read_only_diff',source_fields:Object.keys(a).length,destination_fields:Object.keys(z).length,changed_fields:changed.length,relevant_changed_names:relevant,other_changed_count:changed.length-relevant.length,source_secret_state:sourceSecretState,source_controls:sourceControls,phone_controls:phoneControls,values_printed:false,source_contacted:false,destination_writes:false}));
