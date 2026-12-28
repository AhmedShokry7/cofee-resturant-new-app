// Provision only source-digest-verified Edge values into Zurich. No values logged.
import fs from 'node:fs';
import {createHash,createDecipheriv,scryptSync} from 'node:crypto';
const REF='rvmrcmxktkfjaknohopv',SET=String.raw`D:\source-backup-set-20261226-v8`;
if(process.env.APPROVE_ZURICH_REHEARSAL!==REF||process.env.DEST_PROJECT_REF!==REF||process.env.MIGRATION_BACKUP_SET_DIR!==SET||!process.env.MIGRATION_BACKUP_PASSPHRASE||!process.env.DEST_SUPABASE_ACCESS_TOKEN)throw new Error('Approved Zurich rehearsal and verified recovery materials required');
const key=process.env.MIGRATION_BACKUP_PASSPHRASE,hash=x=>createHash('sha256').update(x).digest('hex');
function unseal(b,magic){if(b.subarray(0,8).toString('ascii')!==magic)throw new Error('Encrypted Edge evidence format mismatch');const d=createDecipheriv('aes-256-gcm',scryptSync(key,b.subarray(8,24),32),b.subarray(24,36));d.setAuthTag(b.subarray(-16));return Buffer.concat([d.update(b.subarray(36,-16)),d.final()])}
const cm=JSON.parse(fs.readFileSync(`${SET}\\configuration\\manifest.json`)),ce=cm.entries.find(x=>x.name==='edge_secrets_v1'),cb=fs.readFileSync(`${SET}\\configuration\\${ce.file}`);
if(hash(cb)!==ce.encrypted_sha256)throw new Error('Source Edge digest ciphertext mismatch');const remote=JSON.parse(unseal(cb,'NCCF0001'));
const em=JSON.parse(fs.readFileSync(`${SET}\\edge_secret_escrow\\manifest.json`)),eb=fs.readFileSync(`${SET}\\edge_secret_escrow\\matched-values.enc`);
if(em.matched_custom_secrets!==10||hash(eb)!==em.encrypted_sha256)throw new Error('Accepted Edge escrow mismatch');
const inputs=[JSON.parse(unseal(eb,'NCES0001'))];
for(const file of ['edge-values-from-config.enc','edge-values-from-vault.enc','edge-values-from-authorized-files.enc','edge-values-from-code-literals.enc'])inputs.push(JSON.parse(unseal(fs.readFileSync(`.tmp/supabase-migration/zurich-rehearsal/${file}`),'NCES0001')));
const values={};for(const part of inputs)for(const [name,value] of Object.entries(part)){if(values[name]!==undefined&&values[name]!==value)throw new Error('Conflicting Edge recovery value');values[name]=value}
if(Object.keys(values).length!==17)throw new Error('Recovered Edge value coverage mismatch');
for(const [name,value] of Object.entries(values)){const source=remote.find(x=>x.name===name);if(!source||hash(value)!==source.value.toLowerCase())throw new Error(`Edge source digest mismatch for ${name}`)}
const url=`https://api.supabase.com/v1/projects/${REF}/secrets`,headers={Authorization:`Bearer ${process.env.DEST_SUPABASE_ACCESS_TOKEN}`};
async function list(){const r=await fetch(url,{headers,signal:AbortSignal.timeout(15000)});if(!r.ok)throw new Error(`Zurich secret inventory HTTP ${r.status}`);return await r.json()}
const existing=await list(),byName=new Map(existing.map(x=>[x.name,x.value]));
const create=[];for(const [name,value] of Object.entries(values)){if(byName.has(name)){if(byName.get(name)!==hash(value))throw new Error(`Existing Zurich secret differs: ${name}`)}else create.push({name,value})}
if(create.length){const r=await fetch(url,{method:'POST',headers:{...headers,'Content-Type':'application/json'},body:JSON.stringify(create),signal:AbortSignal.timeout(30000)});if(r.status!==201)throw new Error(`Zurich Edge secret provisioning HTTP ${r.status}`)}
const after=new Map((await list()).map(x=>[x.name,x.value]));
for(const [name,value] of Object.entries(values))if(after.get(name)!==hash(value))throw new Error(`Zurich Edge secret read-back mismatch: ${name}`);
console.log(JSON.stringify({status:'recovered_edge_secrets_provisioned_and_digest_verified',names:Object.keys(values).sort(),count:Object.keys(values).length,newly_provisioned:create.length,still_missing:remote.filter(x=>!x.name.startsWith('SUPABASE_')&&!Object.hasOwn(values,x.name)).length,functions_deployed:false,values_printed:false,source_unchanged:true}));
