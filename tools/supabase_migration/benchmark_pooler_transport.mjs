// PostgreSQL SSLRequest handshake only; no database authentication or queries.
import fs from 'node:fs';
import path from 'node:path';
import dns from 'node:dns/promises';
import net from 'node:net';
import tls from 'node:tls';
import {performance} from 'node:perf_hooks';
const N=100,C=4,TIMEOUT=8000,ca=fs.readFileSync('.tmp/supabase-migration/prod-ca-2021.crt');
const targets={'Seoul source':'aws-0-ap-northeast-2.pooler.supabase.com','Zurich candidate':'aws-1-eu-central-2.pooler.supabase.com'};
const ms=t=>Math.round((performance.now()-t)*1000)/1000;
function digest(a,key){const good=a.filter(x=>x.ok).map(x=>x[key]).sort((a,b)=>a-b);const q=p=>good[Math.max(0,Math.ceil(good.length*p)-1)];return {attempts:a.length,success:good.length,errors:a.length-good.length,timeouts:a.filter(x=>x.timeout).length,p50_ms:good.length?q(.5):null,p95_ms:good.length?q(.95):null,p99_ms:good.length?q(.99):null,codes:[...new Set(a.filter(x=>!x.ok).map(x=>x.code))]}}
async function batch(fn){const out=Array(N);let next=0;await Promise.all(Array.from({length:C},async()=>{while(next<N){const i=next++;out[i]=await fn()}}));return out}
function handshake(host){return new Promise(resolve=>{const start=performance.now();let sock=net.connect({host,port:5432}),done=false,tcpMs=null;const finish=(ok,code,timeout=false,tlsMs=null)=>{if(done)return;done=true;const totalMs=ms(start);sock.destroy();resolve({ok,code,timeout,tcp_ms:tcpMs,tls_ms:tlsMs,total_ms:totalMs})};sock.setTimeout(TIMEOUT,()=>finish(false,'TIMEOUT',true));sock.once('error',e=>finish(false,e.code||'TCP'));sock.once('connect',()=>{tcpMs=ms(start);const request=Buffer.alloc(8);request.writeInt32BE(8,0);request.writeInt32BE(80877103,4);sock.write(request);sock.once('data',b=>{if(b[0]!==83){finish(false,'SSL_REJECTED');return}const tlsStart=performance.now();sock=tls.connect({socket:sock,servername:host,ca,rejectUnauthorized:true});sock.setTimeout(TIMEOUT,()=>finish(false,'TIMEOUT',true));sock.once('secureConnect',()=>finish(true,null,false,ms(tlsStart)));sock.once('error',e=>finish(false,e.code||'TLS'))})})})}
const out={timestamp_utc:new Date().toISOString(),samples_per_target:N,concurrency:C,targets:{}};
for(const [name,host] of Object.entries(targets)){
  const dnsSamples=await batch(async()=>{const t=performance.now();try{const a=await dns.lookup(host,{all:true});return {ok:a.length>0,dns_ms:ms(t)}}catch(e){return {ok:false,code:e.code||'DNS'}}});
  const samples=await batch(()=>handshake(host));
  out.targets[name]={host,dns:digest(dnsSamples,'dns_ms'),tcp:digest(samples,'tcp_ms'),tls_upgrade:digest(samples,'tls_ms'),tcp_tls_total:digest(samples,'total_ms')};
  process.stderr.write(`${name}: pooler transport complete\n`);
}
const file='.tmp/supabase-migration/pooler-transport-benchmark.json';fs.mkdirSync(path.dirname(file),{recursive:true});fs.writeFileSync(file,JSON.stringify(out,null,2)+'\n',{mode:0o600});console.log(`Sanitized metrics saved to ${file}`);
