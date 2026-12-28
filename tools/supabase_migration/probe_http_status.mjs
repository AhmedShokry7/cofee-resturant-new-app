import fs from 'node:fs';
import https from 'node:https';
for (const file of ['.env','.env copy']) {
  const text=fs.readFileSync(file,'utf8');
  const val=name=>text.split(/\r?\n/).find(x=>x.startsWith(`${name}=`))?.slice(name.length+1).trim().replace(/^(['"])(.*)\1$/,'$2');
  const host=new URL(val('SUPABASE_URL')).hostname,key=val('SUPABASE_PUBLISHABLE_KEY');
  for (const path of ['/auth/v1/health','/rest/v1/__benchmark_probe_absent__?select=id&limit=0']) {
    const result=await new Promise(resolve=>{const req=https.get({hostname:host,path,headers:{apikey:key,Accept:'application/json'},timeout:8000},res=>{let body='';res.on('data',x=>{if(body.length<2048)body+=x});res.on('end',()=>{let code='';try{const o=JSON.parse(body);code=o.code||o.error_code||'';const m=String(o.message||o.msg||o.error||'');if(!code){if(/invalid.*api.*key/i.test(m))code='INVALID_API_KEY';else if(/api key/i.test(m))code='API_KEY_ERROR';else if(/unauthorized/i.test(m))code='UNAUTHORIZED';else code='UNCLASSIFIED'}}catch{code='NON_JSON'}resolve({status:res.statusCode,code})})});req.on('timeout',()=>{req.destroy();resolve({code:'TIMEOUT'})});req.on('error',e=>resolve({code:e.code||'NETWORK'}))});
    console.log(JSON.stringify({file,path,...result}));
  }
}
