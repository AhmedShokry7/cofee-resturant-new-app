// All remote requests are GET. Allowlist outputs; never log response bodies or credentials.
import fs from 'node:fs';
const env=fs.readFileSync('.env copy','utf8');
const get=name=>env.split(/\r?\n/).find(x=>x.startsWith(`${name}=`))?.slice(name.length+1).trim().replace(/^(['"])(.*)\1$/,'$2');
const token=get('SUPABASE_ACCESS_TOKEN');
const ref='rvmrcmxktkfjaknohopv';
if(!token||new URL(get('SUPABASE_URL')).hostname!==`${ref}.supabase.co`)throw new Error('Destination token or URL missing/mismatched');
async function api(path){try{const r=await fetch(`https://api.supabase.com${path}`,{headers:{Authorization:`Bearer ${token}`},signal:AbortSignal.timeout(10000)});return {status:r.status,data:r.ok?await r.json():null}}catch(e){return {status:0,error:e.name==='TimeoutError'?'TIMEOUT':'NETWORK'}}}
const project=await api(`/v1/projects/${ref}`);
const pooler=project.status===200?await api(`/v1/projects/${ref}/config/database/pooler`):{status:null};
const rows=Array.isArray(pooler.data)?pooler.data:[];
const cleaned=rows.map(x=>({host:x.db_host||null,port:x.db_port||null,db_user:x.db_user||null,db_name:x.db_name||null,pool_mode:x.pool_mode||null,max_client_conn:x.max_client_conn??null,default_pool_size:x.default_pool_size??null}));
const output={project:{status:project.status,requested_ref:ref,returned_ref:project.data?.ref||null,region:project.data?.region||null,database_version:project.data?.database?.version||null,project_status:project.data?.status||null},pooler:{status:pooler.status,entries:cleaned}};
if(project.status===200&&(project.data?.ref!==ref||project.data?.region!=='eu-central-2'))throw new Error('Destination identity or Zurich region mismatch');
console.log(JSON.stringify(output,null,2));
