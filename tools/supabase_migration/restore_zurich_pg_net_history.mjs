// Preserve historical pg_net responses; never restore or replay outbound requests.
import fs from 'node:fs';
import {createHash,createDecipheriv,scryptSync} from 'node:crypto';
import {createRequire} from 'node:module';
const require=createRequire(import.meta.url),{Client}=require('../../.tmp/pg-bench/node_modules/pg');
const REF='rvmrcmxktkfjaknohopv',SET=String.raw`D:\source-backup-set-20261226-v8`;
if(process.env.APPROVE_ZURICH_REHEARSAL!==REF||process.env.DEST_PROJECT_REF!==REF||process.env.MIGRATION_BACKUP_SET_DIR!==SET||!process.env.MIGRATION_BACKUP_PASSPHRASE||process.env.PGSSLMODE!=='verify-full')throw new Error('Approved Zurich rehearsal and detached recovery material required');
const manifest=JSON.parse(fs.readFileSync(`${SET}\\database\\manifest.json`));
const entry=manifest.files.find(x=>x.kind==='pg_net_runtime'),b=fs.readFileSync(`${SET}\\database\\${entry.file}`);
if(!manifest.complete||entry.snapshot_sha256!==manifest.snapshot_sha256||createHash('sha256').update(b).digest('hex')!==entry.encrypted_sha256)throw new Error('pg_net source snapshot or ciphertext mismatch');
const d=createDecipheriv('aes-256-gcm',scryptSync(process.env.MIGRATION_BACKUP_PASSPHRASE,b.subarray(8,24),32),b.subarray(24,36));d.setAuthTag(b.subarray(-16));const plain=Buffer.concat([d.update(b.subarray(36,-16)),d.final()]);
if(createHash('sha256').update(plain).digest('hex')!==entry.plaintext_sha256)throw new Error('pg_net plaintext checksum mismatch');
const source=JSON.parse(plain.toString('utf8'));
if(source.transaction_read_only!=='on'||source.responses?.length!==78||source.request_queue?.length!==0||!source.request_queue_sequence)throw new Error('pg_net snapshot coverage or side-effect gate failed');
const config={host:process.env.PGHOST,port:5432,user:process.env.PGUSER,password:process.env.PGPASSWORD,database:'postgres',ssl:{ca:fs.readFileSync(process.env.PGSSLROOTCERT,'utf8'),rejectUnauthorized:true},connectionTimeoutMillis:10000};
const c=new Client(config);
try{await c.connect();await c.query('BEGIN');
  await c.query("SET LOCAL statement_timeout = '120s'");
  const pre=await c.query("SELECT (SELECT count(*)::int FROM net._http_response) AS responses,(SELECT count(*)::int FROM net.http_request_queue) AS queue,(SELECT count(*)::int FROM cron.job) AS jobs");
  if(pre.rows[0].responses!==0||pre.rows[0].queue!==0||pre.rows[0].jobs!==0)throw new Error('Destination pg_net runtime is not empty and inert');
  await c.query('INSERT INTO net._http_response SELECT (jsonb_populate_record(NULL::net._http_response, x)).* FROM jsonb_array_elements($1::jsonb) AS x',[JSON.stringify(source.responses)]);
  const post=await c.query("SELECT (SELECT count(*)::int FROM net._http_response) AS responses,(SELECT count(*)::int FROM net.http_request_queue) AS queue");
  if(post.rows[0].responses!==78||post.rows[0].queue!==0)throw new Error('pg_net staged response count mismatch');
  await c.query('COMMIT');
}catch(e){await c.query('ROLLBACK').catch(()=>{});throw e}finally{await c.end().catch(()=>{})}
const sequence=new Client(config);try{await sequence.connect();await sequence.query('SELECT pg_catalog.setval($1::regclass,$2::bigint,$3::boolean)',['net.http_request_queue_id_seq',source.request_queue_sequence.last_value,source.request_queue_sequence.is_called])}finally{await sequence.end().catch(()=>{})}
const check=new Client(config);
try{await check.connect();await check.query('BEGIN READ ONLY');const r=await check.query("SELECT coalesce(jsonb_agg(to_jsonb(r) ORDER BY id),'[]'::jsonb) AS responses,(SELECT count(*)::int FROM net.http_request_queue) AS queue,(SELECT jsonb_build_object('last_value',s.last_value,'is_called',s.is_called) FROM net.http_request_queue_id_seq s) AS sequence FROM net._http_response r");await check.query('COMMIT');
  const canonical=x=>Array.isArray(x)?x.map(canonical):x&&typeof x==='object'?Object.fromEntries(Object.keys(x).sort().map(k=>[k,canonical(x[k])])):x;
  const order=x=>[...x].sort((a,b)=>Number(a.id)-Number(b.id)).map(canonical);
  if(r.rows[0].queue!==0||JSON.stringify(order(r.rows[0].responses))!==JSON.stringify(order(source.responses))||JSON.stringify(canonical(r.rows[0].sequence))!==JSON.stringify(canonical(source.request_queue_sequence)))throw new Error('pg_net exact response or sequence parity failed');
  console.log(JSON.stringify({status:'historical_pg_net_parity_verified',responses:78,queued_requests:0,source_snapshot:manifest.snapshot_sha256,outbound_replayed:false,source_unchanged:true,content_printed:false}));
}finally{await check.end().catch(()=>{})}
