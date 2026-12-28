// Read-only network benchmark. Reads local env files but emits no credential values.
import fs from 'node:fs';
import dns from 'node:dns/promises';
import net from 'node:net';
import tls from 'node:tls';
import https from 'node:https';
import { performance } from 'node:perf_hooks';
import path from 'node:path';

const N = Number(process.env.BENCH_N || 100);
const CONCURRENCY = Number(process.env.BENCH_CONCURRENCY || 4);
const TIMEOUT = Number(process.env.BENCH_TIMEOUT_MS || 8000);
if (N < 100 || N > 500 || CONCURRENCY < 1 || CONCURRENCY > 8) throw new Error('Unsafe benchmark parameters');

function loadEnv(path) {
  const out = {};
  for (const line of fs.readFileSync(path, 'utf8').split(/\r?\n/)) {
    const match = line.match(/^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*)\s*$/);
    if (match) out[match[1]] = match[2].trim().replace(/^(['"])(.*)\1$/, '$2');
  }
  return out;
}
const source = loadEnv('.env');
const destination = loadEnv('.env copy');
const projects = [
  { label: 'Seoul source', ref: 'webzzasosevzymftgszn', cfg: source },
  { label: 'Zurich candidate', ref: 'rvmrcmxktkfjaknohopv', cfg: destination },
];
for (const p of projects) {
  const u = new URL(p.cfg.SUPABASE_URL);
  if (u.protocol !== 'https:' || u.hostname !== `${p.ref}.supabase.co` || !p.cfg.SUPABASE_PUBLISHABLE_KEY) throw new Error(`${p.label}: missing or mismatched URL/key`);
  p.host = u.hostname;
}
const percentile = (a, q) => a[Math.min(a.length - 1, Math.max(0, Math.ceil(a.length * q) - 1))];
function summary(samples) {
  const good = samples.filter(x => x.ok).map(x => x.ms).sort((a,b) => a-b);
  const errors = samples.filter(x => !x.ok);
  const status = {};
  for (const s of samples) if (s.status !== undefined) status[s.status] = (status[s.status] || 0) + 1;
  return { attempts: samples.length, success: good.length, errors: errors.length,
    timeouts: errors.filter(x => x.timeout).length, status,
    p50_ms: good.length ? percentile(good,.5) : null,
    p95_ms: good.length ? percentile(good,.95) : null,
    p99_ms: good.length ? percentile(good,.99) : null,
    min_ms: good.length ? good[0] : null, max_ms: good.length ? good.at(-1) : null,
    bytes_min: good.length ? Math.min(...samples.filter(x => x.ok).map(x => x.bytes ?? 0)) : null,
    bytes_max: good.length ? Math.max(...samples.filter(x => x.ok).map(x => x.bytes ?? 0)) : null,
    failure_codes: [...new Set(errors.map(x => x.code || 'unknown'))].sort() };
}
async function runSamples(fn) {
  const output = Array(N); let next = 0;
  await Promise.all(Array.from({length: CONCURRENCY}, async () => {
    while (next < N) { const i = next++; output[i] = await fn(); }
  }));
  return summary(output);
}
function elapsed(t) { return Math.round((performance.now()-t)*1000)/1000; }
async function dnsSample(host) {
  const t=performance.now();
  try { const addresses=await dns.lookup(host,{all:true}); return {ok:addresses.length>0,ms:elapsed(t), families:[...new Set(addresses.map(a=>a.family))]}; }
  catch(e) { return {ok:false,ms:elapsed(t),code:e.code||'DNS'}; }
}
function socketSample(host, port, useTls) {
  return new Promise(resolve => {
    const t=performance.now(); let done=false;
    const socket=useTls ? tls.connect({host,port,servername:host,rejectUnauthorized:true}) : net.connect({host,port});
    const finish=(ok,code,timeout=false)=>{if(done)return;done=true;const ms=elapsed(t);socket.destroy();resolve({ok,ms,code,timeout});};
    socket.setTimeout(TIMEOUT,()=>finish(false,'TIMEOUT',true));
    socket.once(useTls?'secureConnect':'connect',()=>finish(true));
    socket.once('error',e=>finish(false,e.code||'SOCKET'));
  });
}
function httpSample(p,path,agent,auth,expected) {
  return new Promise(resolve => {
    const t=performance.now();let done=false;
    const req=https.request({hostname:p.host,port:443,path,method:'GET',agent,
      headers:auth?{apikey:p.cfg.SUPABASE_PUBLISHABLE_KEY,accept:'application/json','cache-control':'no-cache'}:{'cache-control':'no-cache'},
      timeout:TIMEOUT},res=>{
        let bytes=0;res.on('data',chunk=>{bytes+=chunk.length});
        res.on('end',()=>finish(res.statusCode===expected,`HTTP_${res.statusCode}`,false,res.statusCode,bytes));
        res.on('error',e=>finish(false,e.code||'RESPONSE'));
      });
    const finish=(ok,code,timeout=false,status,bytes)=>{if(done)return;done=true;req.destroy();resolve({ok,ms:elapsed(t),code,timeout,status,bytes});};
    req.on('timeout',()=>finish(false,'TIMEOUT',true));
    req.on('error',e=>finish(false,e.code||'HTTP'));
    req.end();
  });
}
async function geo() {
  return new Promise(resolve=>{
    const req=https.get('https://ipwho.is/',{timeout:5000},res=>{let body='';res.on('data',x=>{if(body.length<20000)body+=x});res.on('end',()=>{try{const x=JSON.parse(body);resolve({country:x.country||null,region:x.region||null,city:x.city||null,success:x.success===true})}catch{resolve({success:false})}})});
    req.on('timeout',()=>{req.destroy();resolve({success:false})});req.on('error',()=>resolve({success:false}));
  });
}
const results={timestamp_utc:new Date().toISOString(), workstation_geo:await geo(), n:N, concurrency:CONCURRENCY, timeout_ms:TIMEOUT, projects:{}};
for (const p of projects) {
  const item={ref:p.ref,host:p.host,measurements:{}};
  if(process.env.BENCH_HTTP_ONLY!=='1') {
    item.measurements.dns=await runSamples(()=>dnsSample(p.host));
    item.measurements.tcp_443=await runSamples(()=>socketSample(p.host,443,false));
    item.measurements.tls_443=await runSamples(()=>socketSample(p.host,443,true));
  }
  for (const [name,requestPath,auth,expected] of [['auth_health','/auth/v1/health',true,200],['rest_absent_relation','/rest/v1/__benchmark_probe_absent__?select=id&limit=0',true,404]]) {
    item.measurements[`${name}_cold`]=await runSamples(()=>httpSample(p,requestPath,false,auth,expected));
    const agent=new https.Agent({keepAlive:true,maxSockets:CONCURRENCY,maxFreeSockets:CONCURRENCY});
    await Promise.all(Array.from({length:CONCURRENCY},()=>httpSample(p,requestPath,agent,auth,expected)));
    item.measurements[`${name}_reused`]=await runSamples(()=>httpSample(p,requestPath,agent,auth,expected));
    agent.destroy();
  }
  results.projects[p.label]=item;
  process.stderr.write(`${p.label}: network phases complete\n`);
}
const output=process.argv[2]||'.tmp/supabase-migration/region-benchmark.json';
fs.mkdirSync(path.dirname(output),{recursive:true});
fs.writeFileSync(output,JSON.stringify(results,null,2)+'\n',{mode:0o600});
console.log(`Sanitized metrics saved to ${output}`);
