// Read-only connection and SELECT 1 benchmark. Never emits credentials or row data.
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import { performance } from 'node:perf_hooks';
const require=createRequire(import.meta.url);
const {Client}=require('../../.tmp/pg-bench/node_modules/pg');
const ca=fs.readFileSync('.tmp/supabase-migration/prod-ca-2021.crt','utf8');
const N=Number(process.env.BENCH_N||100), C=Number(process.env.BENCH_CONCURRENCY||4);
if(N<100||N>500||C<1||C>8)throw new Error('Unsafe benchmark parameters');
function envFile(file){const o={};for(const line of fs.readFileSync(file,'utf8').split(/\r?\n/)){const m=line.match(/^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*)\s*$/);if(m)o[m[1]]=m[2].trim().replace(/^(['"])(.*)\1$/,'$2')}return o}
const src=envFile('.env'), dst=envFile('.env copy');
const targets=[
  {label:'Seoul source',ref:'webzzasosevzymftgszn',host:'aws-0-ap-northeast-2.pooler.supabase.com',user:'postgres.webzzasosevzymftgszn',password:src.PASSWORD},
  {label:'Zurich candidate',ref:'rvmrcmxktkfjaknohopv',host:process.env.DEST_POOLER_HOST||'db.rvmrcmxktkfjaknohopv.supabase.co',user:process.env.DEST_POOLER_HOST?'postgres.rvmrcmxktkfjaknohopv':'postgres',password:dst.PASSWORD},
];
function config(t){return {host:t.host,port:5432,user:t.user,password:t.password,database:'postgres',ssl:{rejectUnauthorized:true,ca},connectionTimeoutMillis:8000,query_timeout:8000,statement_timeout:8000,application_name:'read_only_region_benchmark'}}
const round=x=>Math.round(x*1000)/1000;
function summary(samples){const ok=samples.filter(x=>x.ok).map(x=>x.ms).sort((a,b)=>a-b),err=samples.filter(x=>!x.ok);const q=p=>ok[Math.max(0,Math.ceil(ok.length*p)-1)];return {attempts:samples.length,success:ok.length,errors:err.length,timeouts:err.filter(x=>x.timeout).length,p50_ms:ok.length?q(.5):null,p95_ms:ok.length?q(.95):null,p99_ms:ok.length?q(.99):null,server_execution_p50_ms:(()=>{const a=samples.filter(x=>x.ok&&typeof x.server_ms==='number').map(x=>x.server_ms).sort((a,b)=>a-b);return a.length?a[Math.max(0,Math.ceil(a.length*.5)-1)]:null})(),error_codes:[...new Set(err.map(x=>x.code))]}}
function safeCode(e){return e.code||(/timeout/i.test(e.message)?'TIMEOUT':'CONNECT_OR_QUERY_FAILURE')}
async function runQuery(client){const t=performance.now();try{await client.query('BEGIN READ ONLY');const r=await client.query('EXPLAIN (ANALYZE, FORMAT JSON) SELECT 1');await client.query('COMMIT');const plan=r.rows[0]['QUERY PLAN'][0];return {ok:true,ms:round(performance.now()-t),server_ms:plan['Execution Time']}}catch(e){try{await client.query('ROLLBACK')}catch{}return {ok:false,ms:round(performance.now()-t),code:safeCode(e),timeout:/timeout/i.test(e.message)}}}
async function cold(t){let i=0;const out=Array(N);await Promise.all(Array.from({length:C},async()=>{while(i<N){const j=i++,start=performance.now(),client=new Client(config(t));try{await client.connect();const r=await runQuery(client);out[j]={...r,ms:round(performance.now()-start)}}catch(e){out[j]={ok:false,ms:round(performance.now()-start),code:safeCode(e),timeout:/timeout/i.test(e.message)}}finally{try{await client.end()}catch{}}}}));return summary(out)}
async function reused(t){const clients=[];try{for(let i=0;i<C;i++){const c=new Client(config(t));await c.connect();clients.push(c)}let next=0;const out=Array(N);await Promise.all(clients.map(async c=>{while(next<N){const i=next++;out[i]=await runQuery(c)}}));return summary(out)}finally{await Promise.all(clients.map(c=>c.end().catch(()=>{})))}}
async function metadata(client){await client.query('BEGIN READ ONLY');try{const r=await client.query("SELECT current_setting('transaction_read_only') AS read_only, current_setting('server_version') AS version, current_setting('max_connections') AS max_connections, current_setting('shared_buffers') AS shared_buffers, current_setting('work_mem') AS work_mem, current_setting('max_worker_processes') AS max_worker_processes, (SELECT json_agg(json_build_object('name',extname,'version',extversion) ORDER BY extname) FROM pg_extension) AS extensions");await client.query('COMMIT');return r.rows[0]}catch(e){await client.query('ROLLBACK');throw e}}
const result={timestamp_utc:new Date().toISOString(),samples_per_phase:N,concurrency:C,targets:{}};
for(const t of targets){const item={host:t.host,ref:t.ref,connection_attempted:true};const client=new Client(config(t));const start=performance.now();try{await client.connect();item.initial_connect_ms=round(performance.now()-start);item.metadata=await metadata(client);item.cold=await cold(t);item.reused=await reused(t)}catch(e){item.connect_error=safeCode(e);item.connect_timeout=/timeout/i.test(e.message)}finally{try{await client.end()}catch{}}result.targets[t.label]=item;process.stderr.write(`${t.label}: PostgreSQL phase ${item.connect_error?'blocked':'complete'}\n`)}
const output=process.argv[2]||'.tmp/supabase-migration/postgres-benchmark.json';fs.mkdirSync(path.dirname(output),{recursive:true});fs.writeFileSync(output,JSON.stringify(result,null,2)+'\n',{mode:0o600});console.log(`Sanitized metrics saved to ${output}`);
