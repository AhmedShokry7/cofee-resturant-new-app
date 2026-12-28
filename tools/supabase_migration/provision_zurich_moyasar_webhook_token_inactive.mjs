// Destination-only Moyasar webhook token. Does not register an endpoint or invoke a function.
import fs from 'node:fs';import os from 'node:os';import path from 'node:path';
import {randomBytes,createHash,createCipheriv,createDecipheriv,scryptSync} from 'node:crypto';
const REF='rvmrcmxktkfjaknohopv',NAME='MOYASAR_WEBHOOK_SECRET_TOKEN',pass=process.env.MIGRATION_BACKUP_PASSPHRASE;
if(process.env.APPROVE_ZURICH_REHEARSAL!==REF||process.env.DEST_PROJECT_REF!==REF||!process.env.DEST_SUPABASE_ACCESS_TOKEN||!pass)throw new Error('Approved Zurich rehearsal and key required');
const file=path.join(os.homedir(),'.supabase-migration-config','zurich-moyasar-webhook.enc'),hash=x=>createHash('sha256').update(x).digest('hex');
let value;
if(fs.existsSync(file)){const b=fs.readFileSync(file);if(b.subarray(0,8).toString()!=='NCMW0001')throw new Error('Webhook escrow format mismatch');const d=createDecipheriv('aes-256-gcm',scryptSync(pass,b.subarray(8,24),32),b.subarray(24,36));d.setAuthTag(b.subarray(-16));value=Buffer.concat([d.update(b.subarray(36,-16)),d.final()]).toString('utf8')}
else{value=randomBytes(36).toString('base64url');const salt=randomBytes(16),nonce=randomBytes(12),c=createCipheriv('aes-256-gcm',scryptSync(pass,salt,32),nonce);fs.writeFileSync(file,Buffer.concat([Buffer.from('NCMW0001'),salt,nonce,c.update(value),c.final(),c.getAuthTag()]),{flag:'wx',mode:0o600})}
if(!/^[A-Za-z0-9_-]{48}$/.test(value))throw new Error('Webhook token format invalid');
const url=`https://api.supabase.com/v1/projects/${REF}/secrets`,headers={Authorization:`Bearer ${process.env.DEST_SUPABASE_ACCESS_TOKEN}`};
async function get(){const r=await fetch(url,{headers,signal:AbortSignal.timeout(20000)});if(!r.ok)throw new Error(`Zurich secrets read ${r.status}`);return new Map((await r.json()).map(x=>[x.name,x.value]))}
const before=await get();if(before.has(NAME)&&before.get(NAME)!==hash(value))throw new Error('Zurich webhook token conflicts with escrow');
if(!before.has(NAME)){const r=await fetch(url,{method:'POST',headers:{...headers,'Content-Type':'application/json'},body:JSON.stringify([{name:NAME,value}]),signal:AbortSignal.timeout(30000)});if(r.status!==201)throw new Error(`Zurich webhook token provision ${r.status}`)}
if((await get()).get(NAME)!==hash(value))throw new Error('Zurich webhook token digest mismatch');
console.log(JSON.stringify({status:'zurich_moyasar_webhook_token_staged',newly_provisioned:!before.has(NAME),encrypted_escrow_outside_git:true,moyasar_endpoint_registered:false,edge_function_deployed:false,values_printed:false,source_unchanged:true}));
