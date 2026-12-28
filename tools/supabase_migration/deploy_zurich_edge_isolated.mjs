// Deploy captured local Edge sources only while Zurich event sources are inert.
// Runtime probes use OPTIONS only; no payment, message, webhook or AI action is sent.
import fs from 'node:fs';
import path from 'node:path';
import {createRequire} from 'node:module';
const REF='rvmrcmxktkfjaknohopv',SOURCE='webzzasosevzymftgszn';
if(process.env.DEST_PROJECT_REF!==REF||process.env.APPROVE_ZURICH_REHEARSAL!==REF||!process.env.DEST_SUPABASE_ACCESS_TOKEN||!process.env.SOURCE_SUPABASE_ACCESS_TOKEN||process.env.PGSSLMODE!=='verify-full')throw new Error('Approved Zurich rehearsal config required');
const manifest=JSON.parse(fs.readFileSync('D:/source-backup-set-20261226-v8/edge/manifest.json','utf8'));
if(!manifest.complete||manifest.source_project_ref!==SOURCE||manifest.entries.length!==23)throw new Error('Accepted 23-function inventory required');
const checkOnly=process.argv.includes('--check-only'),requested=process.argv.find(x=>manifest.entries.some(e=>e.slug===x));
const selected=requested?manifest.entries.filter(e=>e.slug===requested):manifest.entries;
const root=path.resolve(process.env.EDGE_SOURCE_ROOT??'supabase/functions'),token=process.env.DEST_SUPABASE_ACCESS_TOKEN;
const privateSourceRoot=path.resolve('.tmp/supabase-migration/seoul-functions-20261227/supabase/functions');
if(process.env.EDGE_SOURCE_ROOT&&root!==privateSourceRoot)throw new Error('Edge source override must use the read-only Seoul download workspace');
const sourceListResponse=await fetch(`https://api.supabase.com/v1/projects/${SOURCE}/functions`,{headers:{Authorization:`Bearer ${process.env.SOURCE_SUPABASE_ACCESS_TOKEN}`},signal:AbortSignal.timeout(20000)});
if(!sourceListResponse.ok)throw new Error('Current Seoul Edge inventory read failed');
const sourceList=await sourceListResponse.json();if(sourceList.length!==23)throw new Error('Current Seoul Edge inventory count changed');
const sourceBySlug=new Map(sourceList.map(f=>[f.slug,f]));
const require=createRequire(import.meta.url),{Client}=require('../../.tmp/pg-bench/node_modules/pg');
const db=new Client({host:process.env.PGHOST,port:5432,user:process.env.PGUSER,password:process.env.PGPASSWORD,database:'postgres',ssl:{ca:fs.readFileSync(process.env.PGSSLROOTCERT,'utf8'),rejectUnauthorized:true},connectionTimeoutMillis:10000,query_timeout:15000,application_name:'zurich_edge_isolation_preflight'});
const api=async(url,init={})=>fetch(url,{...init,headers:{Authorization:`Bearer ${token}`,...(init.headers??{})},signal:AbortSignal.timeout(90000)});
const files=dir=>fs.readdirSync(dir,{withFileTypes:true}).flatMap(e=>e.isDirectory()?files(path.join(dir,e.name)):[path.join(dir,e.name)]).filter(p=>!p.endsWith('.test.ts')&&!p.endsWith('.env'));
const out=[];
function dependencyClosure(entry){
 const start=path.join(root,entry.slug,'index.ts'),seen=new Set(),pending=[start];
 while(pending.length){const file=path.resolve(pending.pop());if(seen.has(file))continue;if(!file.startsWith(root+path.sep))throw new Error(`Function import escapes source root: ${entry.slug}`);if(!fs.existsSync(file)||file.endsWith('.test.ts')||file.endsWith('.env'))throw new Error(`Function dependency missing or disallowed: ${entry.slug}`);seen.add(file);const text=fs.readFileSync(file,'utf8');const re=/(?:from\s*|import\s*)["']([^"']+)["']/g;let match;while((match=re.exec(text))){const spec=match[1];if(!spec.startsWith('.'))continue;const base=path.resolve(path.dirname(file),spec),choices=[base,`${base}.ts`,`${base}.tsx`,path.join(base,'index.ts')],resolved=choices.find(fs.existsSync);if(!resolved)throw new Error(`Unresolved local import in ${entry.slug}`);pending.push(resolved)}}
 return [...seen];
}
const payloadFor=entry=>{const local=dependencyClosure(entry),source=sourceBySlug.get(entry.slug);if(!source)throw new Error(`Current Seoul function metadata missing: ${entry.slug}`);const entrypoint=process.env.EDGE_USE_SOURCE_ENTRYPOINT_METADATA==='true'?source.entrypoint_path:`${entry.slug}/index.ts`;const body=new FormData();body.append('metadata',JSON.stringify({entrypoint_path:entrypoint,name:source.name??entry.slug,verify_jwt:Boolean(source.verify_jwt)}));for(const file of local)body.append('file',new Blob([fs.readFileSync(file)]),path.relative(root,file).replaceAll('\\','/'));return body};
try{
 await db.connect();await db.query('BEGIN READ ONLY');
 const cron=await db.query('select count(*)::int n from cron.job where active');
 const net=await db.query("select to_regclass('net.http_request_queue') q");
 let queued=0;if(net.rows[0].q)queued=(await db.query('select count(*)::int n from net.http_request_queue')).rows[0].n;
 await db.query('ROLLBACK');await db.end();
 if(cron.rows[0].n!==0||queued!==0)throw new Error('Zurich scheduled/outbound work is not quiescent');
 const auth=await api(`https://api.supabase.com/v1/projects/${REF}/config/auth`);if(!auth.ok)throw new Error('Zurich Auth hook state could not be read');
 const authConfig=await auth.json();
 if(authConfig.hook_send_email_enabled===true||authConfig.hook_send_sms_enabled===true)throw new Error('Zurich Auth outbound hook is enabled');
 const existingRes=await api(`https://api.supabase.com/v1/projects/${REF}/functions`);if(!existingRes.ok)throw new Error('Zurich function inventory could not be read');
 const existing=await existingRes.json(),known=new Map(existing.map(x=>[x.slug,x]));
 const preflight=[];
 for(const entry of selected){
  const dir=path.join(root,entry.slug);if(!files(dir).some(p=>path.basename(p)==='index.ts'))throw new Error(`Local function source missing: ${entry.slug}`);dependencyClosure(entry);
  let res;
  for(let attempt=1;attempt<=3;attempt++){res=await api(`https://api.supabase.com/v1/projects/${REF}/functions/deploy?slug=${entry.slug}&bundleOnly=1`,{method:'POST',body:payloadFor(entry)});if(res.ok||(res.status!==429&&res.status<500)||attempt===3)break;await res.text();await new Promise(r=>setTimeout(r,attempt*1500))}
  let sourceDigestMatches=null;if(res.ok){try{const build=await res.json(),source=sourceBySlug.get(entry.slug);if(typeof source?.source_sha256==='string')sourceDigestMatches=typeof build.source_sha256==='string'&&build.source_sha256===source.source_sha256}catch{sourceDigestMatches=false}}
  preflight.push({slug:entry.slug,status:res.ok?'bundled':'bundle_failed',http:res.status,source_digest_matches:sourceDigestMatches});
  if(!res.ok){const raw=await res.text();const errorFile=path.resolve('.tmp/supabase-migration/zurich-rehearsal',`deploy-preflight-${entry.slug}.txt`);fs.mkdirSync(path.dirname(errorFile),{recursive:true});fs.writeFileSync(errorFile,raw,{mode:0o600});throw new Error(`Bundle preflight failed for ${entry.slug} (HTTP ${res.status})`)}
 }
 const sourceDigestMismatches=preflight.filter(x=>x.source_digest_matches===false).map(x=>x.slug);
 if(checkOnly){console.log(JSON.stringify({status:'zurich_edge_bundle_preflight_only',bundled:preflight.length,current_source_digests_comparable:preflight.filter(x=>x.source_digest_matches!==null).length,current_source_digests_matching:preflight.filter(x=>x.source_digest_matches===true).length,current_source_digest_mismatches:sourceDigestMismatches,current_source_digests_unreported:preflight.filter(x=>x.source_digest_matches===null).length,published_functions_unchanged:true,external_actions_invoked:false}));process.exit(0)}
 // Deployment starts only after all 23 bundles succeed and isolation preflight passes.
 for(const entry of selected){
  let result;
  for(let attempt=1;attempt<=3;attempt++){
   const res=await api(`https://api.supabase.com/v1/projects/${REF}/functions/deploy?slug=${entry.slug}`,{method:'POST',body:payloadFor(entry)});
   if(res.ok){result=await res.json();break}
   const status=res.status;await res.text();
   if(attempt===3||(status!==429&&status<500))throw new Error(`Deployment failed for ${entry.slug} (HTTP ${status})`);
   await new Promise(r=>setTimeout(r,attempt*1500));
  }
  out.push({slug:entry.slug,status:'deployed',version:result?.version??result?.function?.version??null,verify_jwt:Boolean(sourceBySlug.get(entry.slug)?.verify_jwt)});
 }
 const afterRes=await api(`https://api.supabase.com/v1/projects/${REF}/functions`);if(!afterRes.ok)throw new Error('Deployed function inventory read-back failed');
 const after=await afterRes.json(),afterMap=new Map(after.map(x=>[x.slug,x]));
 const mismatches=selected.filter(e=>{const a=afterMap.get(e.slug),source=sourceBySlug.get(e.slug);return !a||Boolean(a.verify_jwt)!==Boolean(source?.verify_jwt)}).map(e=>e.slug);
 if(mismatches.length)throw new Error(`Function deployment read-back mismatch: ${mismatches.join(',')}`);
 const probes=[];
 for(const entry of selected){
  try{const r=await fetch(`https://${REF}.supabase.co/functions/v1/${entry.slug}`,{method:'OPTIONS',headers:{Origin:'https://localhost', 'Access-Control-Request-Method':'POST'},signal:AbortSignal.timeout(15000)});probes.push({slug:entry.slug,status:r.status});await r.body?.cancel()}catch(e){probes.push({slug:entry.slug,status:'network_error'})}
 }
 console.log(JSON.stringify({status:'zurich_edge_deployed_isolated',project_ref:REF,preflight_bundles:preflight.length,deployed:out.length,inventory_count:after.length,verify_jwt_mismatches:mismatches,options_probes:probes,cron_active_before:cron.rows[0].n,pg_net_queued_before:queued,auth_hooks_enabled_before:{email:authConfig.hook_send_email_enabled===true,sms:authConfig.hook_send_sms_enabled===true},external_actions_invoked:false,values_printed:false}));
}finally{if(db._connected)await db.end().catch(()=>{})}
