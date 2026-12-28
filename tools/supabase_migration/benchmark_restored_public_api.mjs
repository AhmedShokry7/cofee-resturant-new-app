// Comparable, read-only Customer API requests from the operator's network.
// Emits timing summaries only; never prints keys or response bodies.
import fs from 'node:fs';
import {performance} from 'node:perf_hooks';
import {createHash} from 'node:crypto';
const SOURCE='webzzasosevzymftgszn',DEST='rvmrcmxktkfjaknohopv';
if(process.env.DEST_PROJECT_REF!==DEST||process.env.DEST_SUPABASE_URL!==`https://${DEST}.supabase.co`||!process.env.DEST_PUBLISHABLE_KEY)throw new Error('Verified Zurich public connection required.');
const env=fs.readFileSync('.env','utf8');
function field(name){return env.split(/\r?\n/).find(x=>x.startsWith(`${name}=`))?.slice(name.length+1).trim().replace(/^(['"])(.*)\1$/,'$2')}
const sourceUrl=field('SUPABASE_URL'),sourceKey=field('SUPABASE_PUBLISHABLE_KEY');
if(sourceUrl!==`https://${SOURCE}.supabase.co`||!sourceKey)throw new Error('Authorized Seoul public connection mismatch.');
const endpoints=[
  {name:'products',path:'/rest/v1/products?select=id,slug,name_en,category_id,base_price,is_active&is_active=eq.true&order=sort_order.asc&limit=20'},
  {name:'categories',path:'/rest/v1/categories?select=id,slug,name_en,is_active&is_active=eq.true&order=sort_order.asc&limit=20'},
  {name:'active_branches',path:'/rest/v1/rpc/active_branches'},
];
async function get(project,path){
  const started=performance.now();let response;
  try{response=await fetch(project.url+path,{headers:{apikey:project.key,'Cache-Control':'no-store'},signal:AbortSignal.timeout(12000)});}catch(e){return{ms:performance.now()-started,timeout:e.name==='TimeoutError',error:true,status:0}}
  const bytes=Buffer.from(await response.arrayBuffer());
  return{ms:performance.now()-started,timeout:false,error:!response.ok,status:response.status,body_hash:createHash('sha256').update(bytes).digest('hex'),bytes:bytes.length};
}
const projects=[{name:'Seoul',url:sourceUrl,key:sourceKey},{name:'Zurich',url:process.env.DEST_SUPABASE_URL,key:process.env.DEST_PUBLISHABLE_KEY}];
const pct=(arr,p)=>arr[Math.min(arr.length-1,Math.ceil(arr.length*p)-1)];
const results=[];
for(const endpoint of endpoints){
  const prelim=[];for(const project of projects) prelim.push(await get(project,endpoint.path));
  if(prelim.some(x=>x.error))throw new Error(`Public API preflight failed for ${endpoint.name}: ${prelim.map(x=>x.status).join('/')}`);
  for(const project of projects){let next=0;const samples=new Array(100);await Promise.all(Array.from({length:4},async()=>{for(;;){const i=next++;if(i>=100)break;samples[i]=await get(project,endpoint.path)}}));const timings=samples.filter(x=>!x.error).map(x=>x.ms).sort((a,b)=>a-b);results.push({endpoint:endpoint.name,project:project.name,requests:100,p50_ms:Math.round(pct(timings,0.5)),p95_ms:Math.round(pct(timings,0.95)),p99_ms:Math.round(pct(timings,0.99)),errors:samples.filter(x=>x.error).length,timeouts:samples.filter(x=>x.timeout).length,body_bytes:prelim[projects.indexOf(project)].bytes});}
  const old=prelim[0],newer=prelim[1];results.at(-1).first_response_body_equal_to_seoul=old.body_hash===newer.body_hash;
}
console.log(JSON.stringify({status:'restored_public_api_benchmark_complete',from_operator_network:true,concurrency:4,results,source_writes:false,destination_writes:false,body_values_printed:false}));
