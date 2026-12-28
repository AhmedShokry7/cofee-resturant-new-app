// Provision only operator supplied values for enabled routes. No value is logged.
import fs from 'node:fs';import os from 'node:os';import path from 'node:path';
import {createHash,createDecipheriv,scryptSync} from 'node:crypto';
const REF='rvmrcmxktkfjaknohopv',SET='D:/source-backup-set-20261226-v8',pass=process.env.MIGRATION_BACKUP_PASSPHRASE;
if(process.env.APPROVE_ZURICH_REHEARSAL!==REF||process.env.DEST_PROJECT_REF!==REF||!process.env.DEST_SUPABASE_ACCESS_TOKEN||!pass)throw new Error('Approved Zurich rehearsal and recovery key required');
const config=path.join(os.homedir(),'.supabase-migration-config','zurich-destination.env'),lines=fs.readFileSync(config,'utf8').split(/\r?\n/),values=new Map();
for(const line of lines){if(!line||line.startsWith('#'))continue;const i=line.indexOf('=');if(i>0)values.set(line.slice(0,i),line.slice(i+1))}
const present=x=>typeof x==='string'&&x.length>0&&!/^__.*__$/.test(x);
const required=['BREVO_API_KEY','EMAIL_FROM','FIREBASE_SERVICE_ACCOUNT','MOYASAR_SECRET_KEY'],optional=['GROQ_API_KEY'];
const input={};for(const name of [...required,...optional]){const value=values.get(`EDGE_${name}`);if(present(value))input[name]=value}
const firebaseFile=path.join(os.homedir(),'.supabase-migration-config','zurich-firebase-service-account.json');
if(!input.FIREBASE_SERVICE_ACCOUNT&&fs.existsSync(firebaseFile))input.FIREBASE_SERVICE_ACCOUNT=fs.readFileSync(firebaseFile,'utf8').trim();
if(input.FIREBASE_SERVICE_ACCOUNT){const account=JSON.parse(input.FIREBASE_SERVICE_ACCOUNT),clientFile=path.join(os.homedir(),'.supabase-migration-config','google-services.json'),client=JSON.parse(fs.readFileSync(clientFile,'utf8'));if(account.type!=='service_account'||!account.private_key||!account.client_email||account.project_id!==client.project_info.project_id)throw new Error('Firebase service account does not match the private Zurich application project');input.FIREBASE_SERVICE_ACCOUNT=JSON.stringify(account)}
const invalid=[];
if(input.MOYASAR_SECRET_KEY&&!/^sk_test_/.test(input.MOYASAR_SECRET_KEY)){delete input.MOYASAR_SECRET_KEY;invalid.push('MOYASAR_SECRET_KEY')}
if(input.EMAIL_FROM&&!/^(?:[^<>]+<)?[^\s<>@]+@[^\s<>@]+\.[^\s<>@]+>?$/.test(input.EMAIL_FROM))throw new Error('Email sender format invalid');
const hash=x=>createHash('sha256').update(x).digest('hex'),m=JSON.parse(fs.readFileSync(`${SET}/configuration/manifest.json`)),e=m.entries.find(x=>x.name==='edge_secrets_v1'),b=fs.readFileSync(`${SET}/configuration/${e.file}`);
if(!m.complete||m.source_project_ref!=='webzzasosevzymftgszn'||hash(b)!==e.encrypted_sha256)throw new Error('Source Edge digest archive mismatch');const d=createDecipheriv('aes-256-gcm',scryptSync(pass,b.subarray(8,24),32),b.subarray(24,36));d.setAuthTag(b.subarray(-16));const p=Buffer.concat([d.update(b.subarray(36,-16)),d.final()]);if(hash(p)!==e.plaintext_sha256)throw new Error('Source Edge digest plaintext mismatch');const source=new Map(JSON.parse(p.toString('utf8')).map(x=>[x.name,x.value]));
const pending=required.filter(name=>!input[name]);const exact=Object.keys(input).filter(name=>hash(input[name])===source.get(name));
if(process.argv.includes('--check')){console.log(JSON.stringify({status:'provider_values_presence_checked',supplied_names:Object.keys(input).sort(),required_pending:pending,optional_pending:optional.filter(name=>!input[name]),invalid_or_unsafe:invalid,source_exact_names:exact,values_printed:false,destination_writes:false}));process.exit(0)}
const url=`https://api.supabase.com/v1/projects/${REF}/secrets`,headers={Authorization:`Bearer ${process.env.DEST_SUPABASE_ACCESS_TOKEN}`};
async function list(){const r=await fetch(url,{headers,signal:AbortSignal.timeout(20000)});if(!r.ok)throw new Error(`Zurich Edge secret list ${r.status}`);return new Map((await r.json()).map(x=>[x.name,x.value]))}
const before=await list(),create=[];for(const [name,value] of Object.entries(input)){if(before.has(name)&&before.get(name)!==hash(value))throw new Error(`Existing Zurich provider value conflicts: ${name}`);if(!before.has(name))create.push({name,value})}
if(create.length){const r=await fetch(url,{method:'POST',headers:{...headers,'Content-Type':'application/json'},body:JSON.stringify(create),signal:AbortSignal.timeout(30000)});if(r.status!==201)throw new Error(`Zurich provider secret provisioning ${r.status}`)}
const after=await list();for(const [name,value] of Object.entries(input))if(after.get(name)!==hash(value))throw new Error(`Zurich provider digest read-back mismatch: ${name}`);
console.log(JSON.stringify({status:'zurich_operator_provider_values_staged',provisioned_names:Object.keys(input).sort(),newly_provisioned:create.length,required_pending:pending,optional_pending:optional.filter(name=>!input[name]),invalid_or_unsafe:invalid,source_exact_names:exact,provider_calls_made:false,functions_deployed:false,values_printed:false}));
