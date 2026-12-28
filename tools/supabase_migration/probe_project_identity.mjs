// Management API GET only; outputs allowlisted project metadata and status.
import fs from 'node:fs';
const text=fs.readFileSync('.env','utf8');
const token=text.split(/\r?\n/).find(x=>x.startsWith('SUPABASE_ACCESS_TOKEN='))?.slice('SUPABASE_ACCESS_TOKEN='.length).trim().replace(/^(['"])(.*)\1$/,'$2');
if(!token)throw new Error('Source management token missing');
for(const ref of ['webzzasosevzymftgszn','rvmrcmxktkfjaknohopv']){
  try{
    const response=await fetch(`https://api.supabase.com/v1/projects/${ref}`,{headers:{Authorization:`Bearer ${token}`},signal:AbortSignal.timeout(8000)});
    const body=response.ok?await response.json():{};
    console.log(JSON.stringify({requested_ref:ref,status:response.status,returned_ref:response.ok?body.ref:null,region:response.ok?body.region:null,database_version:response.ok?(body.database?.version||null):null}));
  }catch(e){console.log(JSON.stringify({requested_ref:ref,error:e.name==='TimeoutError'?'TIMEOUT':'NETWORK'}))}
}
