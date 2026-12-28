// Official Management API bundleOnly preflight: no function is published.
import fs from 'node:fs';
import path from 'node:path';
const REF='rvmrcmxktkfjaknohopv';
if(process.env.DEST_PROJECT_REF!==REF||!process.env.DEST_SUPABASE_ACCESS_TOKEN)throw new Error('Zurich identity and token required');
const manifest=JSON.parse(fs.readFileSync('D:/source-backup-set-20261226-v8/edge/manifest.json','utf8'));
if(!manifest.complete||manifest.source_project_ref!=='webzzasosevzymftgszn'||manifest.entries.length!==23)throw new Error('Accepted Edge inventory required');
const retry=new Set(['admin-ai-learning-dispatcher','admin-ai-agent','moyasar-reconcile','admin-ai-learning-worker']);
const selected=process.argv[2]==='--all'?manifest.entries:process.argv[2]==='--retry-failed'?manifest.entries.filter(e=>retry.has(e.slug)):manifest.entries.filter(e=>e.slug===process.argv[2]);
if(!selected.length)throw new Error('Choose a captured function slug or --all');
const root=path.resolve('supabase/functions');
function files(dir){return fs.readdirSync(dir,{withFileTypes:true}).flatMap(e=>e.isDirectory()?files(path.join(dir,e.name)):[path.join(dir,e.name)]).filter(p=>!p.endsWith('.test.ts')&&!p.endsWith('.env'))}
// Some deployed functions import siblings, so include the complete local
// function source tree for the bundler's relative-module resolution.
const shared=files(root);
const output=[];
for(const e of selected){
  const local=files(path.join(root,e.slug));
  if(!local.some(p=>path.basename(p)==='index.ts'))throw new Error(`Missing local source for ${e.slug}`);
  const body=new FormData();
  body.append('metadata',JSON.stringify({entrypoint_path:`${e.slug}/index.ts`,name:e.slug,verify_jwt:e.verify_jwt}));
  for(const p of [...new Set([...local,...shared])])body.append('file',new Blob([fs.readFileSync(p)]),path.relative(root,p).replaceAll('\\','/'));
  let response;try{response=await fetch(`https://api.supabase.com/v1/projects/${REF}/functions/deploy?slug=${e.slug}&bundleOnly=1`,{method:'POST',headers:{Authorization:`Bearer ${process.env.DEST_SUPABASE_ACCESS_TOKEN}`},body,signal:AbortSignal.timeout(90000)})}catch(err){output.push({slug:e.slug,status:'network_error',error:err.name});continue}
  if(!response.ok){
    const raw=await response.text();
    const errorFile=path.resolve('.tmp/supabase-migration/zurich-rehearsal',`bundle-error-${e.slug}.txt`);
    fs.writeFileSync(errorFile,raw,{mode:0o600});
    let detail='';try{const parsed=JSON.parse(raw);detail=String(parsed.message??parsed.error??'')}catch{}
    detail=detail.slice(0,180).replace(/https?:\/\/\S+/g,'[url]').replace(/[A-Za-z0-9_\-]{24,}/g,'[redacted]');
    output.push({slug:e.slug,status:'bundle_failed',http:response.status,detail,error_fields:raw.startsWith('{')?Object.keys(JSON.parse(raw)).slice(0,8):[]});continue;
  }
  const result=await response.json();
  output.push({slug:e.slug,status:'bundled_only',http:response.status,source_sha256_present:typeof result.source_sha256==='string',ezbr_sha256_present:typeof result.ezbr_sha256==='string'});
}
const list=await fetch(`https://api.supabase.com/v1/projects/${REF}/functions`,{headers:{Authorization:`Bearer ${process.env.DEST_SUPABASE_ACCESS_TOKEN}`},signal:AbortSignal.timeout(20000)});
if(!list.ok)throw new Error('Destination function inventory read failed');
const published=await list.json();
console.log(JSON.stringify({status:'edge_bundle_only_preflight',checked:output.length,success:output.filter(x=>x.status==='bundled_only').length,failures:output.filter(x=>x.status!=='bundled_only'),destination_published_functions:published.length,values_printed:false}));
if(output.some(x=>x.status!=='bundled_only')||published.length)process.exitCode=2;
