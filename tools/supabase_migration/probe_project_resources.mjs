// GET only; prints selected add-on type/variant, never tokens or response bodies.
import fs from 'node:fs';
function token(file){const text=fs.readFileSync(file,'utf8');return text.split(/\r?\n/).find(x=>x.startsWith('SUPABASE_ACCESS_TOKEN='))?.slice('SUPABASE_ACCESS_TOKEN='.length).trim().replace(/^(['"])(.*)\1$/,'$2')}
for(const [label,ref,file] of [['Seoul source','webzzasosevzymftgszn','.env'],['Zurich candidate','rvmrcmxktkfjaknohopv','.env copy']]){
  try{const r=await fetch(`https://api.supabase.com/v1/projects/${ref}/billing/addons`,{headers:{Authorization:`Bearer ${token(file)}`},signal:AbortSignal.timeout(10000)});const body=r.ok?await r.json():{};console.log(JSON.stringify({label,status:r.status,selected_addons:(body.selected_addons||[]).map(x=>({type:x.type,variant_id:x.variant?.id||null}))}))}
  catch(e){console.log(JSON.stringify({label,error:e.name==='TimeoutError'?'TIMEOUT':'NETWORK'}))}
}
