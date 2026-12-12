// Supported GoTrue admin API account creation. Never run without an explicit target.
// This phase does not assign application staff roles; those require separate checks.
import { createHmac, createHash } from 'node:crypto';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { spawnSync } from 'node:child_process';

const project='webzzasosevzymftgszn';
const root=resolve('tools/synthetic_seed');
const checkpointPath=resolve(root,'.seed_auth_checkpoint.json');
const credentialsPath=resolve(root,'.seed_auth_credentials.json');
const secret=process.env.NEW_COFFEE_SEED_SECRET;
const key=process.env.SUPABASE_SERVICE_ROLE_KEY;
const execute=process.argv.includes('--execute');
if(execute && (process.env.NEW_COFFEE_SEED_TARGET!==project || !secret || !key)) throw Error('Explicit target, service key, and local seed secret required');
const users=[
  ...Array.from({length:1000},(_,i)=>({kind:'customer',index:i+1,email:`customer${String(i+1).padStart(4,'0')}@newcoffee.example`})),
  ...Array.from({length:25},(_,i)=>({kind:'employee',index:i+1,email:`employee${String(i+1).padStart(3,'0')}@newcoffee.example`})),
  ...Array.from({length:15},(_,i)=>({kind:'representative',index:i+1,email:`representative${String(i+1).padStart(3,'0')}@newcoffee.example`})),
];
const fingerprint=secret?createHash('sha256').update(secret).digest('hex'):null;
const checkpoint=existsSync(checkpointPath)?JSON.parse(readFileSync(checkpointPath,'utf8')):{project,secret_fingerprint:fingerprint,created:{}};
if(checkpoint.project!==project || (fingerprint && checkpoint.secret_fingerprint!==fingerprint)) throw Error('Auth checkpoint target or seed secret mismatch');
if(!execute){console.log(`Planned ${users.length} fictional Auth accounts. No hosted writes.`);process.exit(0)}
const headers={apikey:key,Authorization:`Bearer ${key}`,'Content-Type':'application/json'};
const endpoint=`https://${project}.supabase.co/auth/v1/admin/users`;
const passwordFor=email=>createHmac('sha256',secret).update(`new-coffee-v1:${email}`).digest('base64url').slice(0,24)+'Aa9!';
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
async function request(url,options={}){
  for(let attempt=0;attempt<3;attempt++){
    try{
      const response=await fetch(url,{...options,headers,signal:AbortSignal.timeout(20000)});
      if(response.ok) return response.json();
      if((response.status===429 || response.status>=500) && attempt<2){await sleep(1000*2**attempt);continue}
      throw Error(`Auth admin API HTTP ${response.status}: ${(await response.text()).slice(0,200)}`);
    }catch(e){if(attempt===2 || (e.message?.includes('HTTP') && !e.message.includes('HTTP 429'))) throw e;await sleep(1000*2**attempt)}
  }
}
async function existing(){
  const map=new Map();
  for(let page=1;;page++){
    const result=await request(`${endpoint}?page=${page}&per_page=1000`);
    const list=Array.isArray(result)?result:result.users;
    if(!Array.isArray(list)) throw Error('Unexpected Auth list response');
    for(const user of list) if(user.email) map.set(user.email.toLowerCase(),user.id);
    if(list.length<1000) break;
  }
  return map;
}
const live=await existing();
if(live.has('admin@test.local')===false) throw Error('Existing Owner account missing; Auth seed aborted');
for(const user of users){
  const email=user.email;
  if(checkpoint.created[email]){
    if(live.get(email)!==checkpoint.created[email]) throw Error(`Checkpoint/live Auth mismatch for ${email}`);
    continue;
  }
  if(live.has(email)) throw Error(`Unexpected preexisting synthetic email: ${email}`);
  const created=await request(endpoint,{method:'POST',body:JSON.stringify({email,password:passwordFor(email),email_confirm:true,user_metadata:{synthetic_dataset:'new-coffee-v1',kind:user.kind}})});
  if(!created.id) throw Error(`Auth create response omitted ID for ${email}`);
  checkpoint.created[email]=created.id; live.set(email,created.id);
  writeFileSync(checkpointPath,JSON.stringify(checkpoint,null,2),{mode:0o600});
  if(Object.keys(checkpoint.created).length%50===0) console.log(`Created ${Object.keys(checkpoint.created).length}/${users.length} synthetic Auth accounts`);
}
writeFileSync(credentialsPath,JSON.stringify(users.map(u=>({email:u.email,password:passwordFor(u.email),kind:u.kind,user_id:checkpoint.created[u.email]})),null,2),{mode:0o600});
if(process.platform==='win32') {
  const who=spawnSync('whoami',[],{encoding:'utf8'});
  if(who.status!==0) throw Error('Cannot identify user for credential file ACL');
  const acl=spawnSync('icacls.exe',[credentialsPath,'/inheritance:r','/grant:r',`${who.stdout.trim()}:(F)`,'SYSTEM:(F)'],{encoding:'utf8'});
  if(acl.status!==0) throw Error('Cannot restrict credential file ACL');
}
console.log(`Auth seed complete: ${users.length} synthetic accounts. Credentials saved to ignored local file.`);
