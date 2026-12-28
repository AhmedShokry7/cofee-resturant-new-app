// Destination-only Auth hook signing secrets; no hook is enabled by this tool.
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import {randomBytes,createCipheriv,createDecipheriv,createHash,scryptSync} from 'node:crypto';
const REF='rvmrcmxktkfjaknohopv',NAMES=['SEND_EMAIL_HOOK_SECRET','SEND_SMS_HOOK_SECRET'];
if(process.env.APPROVE_ZURICH_REHEARSAL!==REF||process.env.DEST_PROJECT_REF!==REF||!process.env.DEST_SUPABASE_ACCESS_TOKEN||!process.env.MIGRATION_BACKUP_PASSPHRASE)throw new Error('Approved Zurich rehearsal and recovery key required');
const file=path.join(os.homedir(),'.supabase-migration-config','zurich-hook-secrets.enc');
const pass=process.env.MIGRATION_BACKUP_PASSPHRASE,hash=v=>createHash('sha256').update(v).digest('hex');
function unseal(b){if(b.subarray(0,8).toString()!=='NCHK0001')throw new Error('Hook escrow format mismatch');const d=createDecipheriv('aes-256-gcm',scryptSync(pass,b.subarray(8,24),32),b.subarray(24,36));d.setAuthTag(b.subarray(-16));return JSON.parse(Buffer.concat([d.update(b.subarray(36,-16)),d.final()]).toString('utf8'))}
let values;
if(fs.existsSync(file))values=unseal(fs.readFileSync(file));
else{
  values=Object.fromEntries(NAMES.map(name=>[name,`v1,whsec_${randomBytes(32).toString('base64')}`]));
  const salt=randomBytes(16),nonce=randomBytes(12),c=createCipheriv('aes-256-gcm',scryptSync(pass,salt,32),nonce);
  fs.writeFileSync(file,Buffer.concat([Buffer.from('NCHK0001'),salt,nonce,c.update(JSON.stringify(values)),c.final(),c.getAuthTag()]),{flag:'wx',mode:0o600});
}
if(Object.keys(values).sort().join('|')!==NAMES.slice().sort().join('|')||NAMES.some(name=>!/^v1,whsec_[A-Za-z0-9+/]{42}[A-Za-z0-9+/=]{2}$/.test(values[name])))throw new Error('Hook escrow coverage or format invalid');
const url=`https://api.supabase.com/v1/projects/${REF}/secrets`,headers={Authorization:`Bearer ${process.env.DEST_SUPABASE_ACCESS_TOKEN}`};
async function list(){const r=await fetch(url,{headers,signal:AbortSignal.timeout(20000)});if(!r.ok)throw new Error(`Zurich Edge secret inventory ${r.status}`);return new Map((await r.json()).map(x=>[x.name,x.value]))}
const before=await list(),create=[];
for(const name of NAMES){const digest=hash(values[name]);if(before.has(name)&&before.get(name)!==digest)throw new Error(`Zurich hook secret conflict: ${name}`);if(!before.has(name))create.push({name,value:values[name]})}
if(create.length){const r=await fetch(url,{method:'POST',headers:{...headers,'Content-Type':'application/json'},body:JSON.stringify(create),signal:AbortSignal.timeout(30000)});if(r.status!==201)throw new Error(`Zurich hook secret provisioning ${r.status}`)}
const after=await list();for(const name of NAMES)if(after.get(name)!==hash(values[name]))throw new Error(`Zurich hook secret digest mismatch: ${name}`);
const authUrl=`https://api.supabase.com/v1/projects/${REF}/config/auth`;
async function auth(){const r=await fetch(authUrl,{headers,signal:AbortSignal.timeout(20000)});if(!r.ok)throw new Error(`Zurich Auth config read ${r.status}`);return await r.json()}
const authBefore=await auth();
if(authBefore.hook_send_email_enabled!==false||authBefore.hook_send_sms_enabled!==false)throw new Error('Destination Auth hooks must remain disabled');
const update={hook_send_email_secrets:values.SEND_EMAIL_HOOK_SECRET,hook_send_sms_secrets:values.SEND_SMS_HOOK_SECRET};
const patch=await fetch(authUrl,{method:'PATCH',headers:{...headers,'Content-Type':'application/json'},body:JSON.stringify(update),signal:AbortSignal.timeout(30000)});
if(!patch.ok)throw new Error(`Zurich Auth hook secret stage ${patch.status}`);
const authAfter=await auth();
if(authAfter.hook_send_email_enabled!==false||authAfter.hook_send_sms_enabled!==false)throw new Error('Destination Auth hooks became enabled unexpectedly');
const modes=Object.fromEntries(Object.entries(update).map(([name,value])=>[name,authAfter[name]===value?'exact':authAfter[name]===hash(value)?'digest':'opaque']));
console.log(JSON.stringify({status:'zurich_hook_secrets_escrowed_and_staged_inactive',count:NAMES.length,newly_provisioned:create.length,edge_digest_verified:true,auth_secret_readback_modes:modes,encrypted_escrow_outside_git:true,auth_hooks_enabled:false,source_unchanged:true,values_printed:false}));
