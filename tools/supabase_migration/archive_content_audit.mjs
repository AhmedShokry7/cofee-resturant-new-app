// Verify every archived table's COPY rows against counts from the same source snapshot.
import { createDecipheriv, createHash, randomBytes, scryptSync } from 'node:crypto';
import { spawn } from 'node:child_process';
import { createRequire } from 'node:module';
import { readFile } from 'node:fs/promises';
import { join, resolve } from 'node:path';

const root=resolve(import.meta.dirname,'../..');
const require=createRequire(import.meta.url);
const privateRoot=resolve(root,'.tmp/supabase-migration');
const directory=resolve(root,process.argv[2]??'.tmp/supabase-migration/database-backup-accepted-20261226');
const detached=resolve('D:/source-backup-set-20261226-v8/database');
if(!directory.startsWith(privateRoot+'\\')&&directory!==detached) throw new Error('Only verified private database archives are supported.');
const key=process.env.MIGRATION_BACKUP_PASSPHRASE;
if(!key) throw new Error('Recovery key missing.');
const manifest=JSON.parse(await readFile(join(directory,'manifest.json'),'utf8'));
if(manifest.source_project_ref!=='webzzasosevzymftgszn'||!manifest.complete||manifest.files.length!==5) throw new Error('Source archive manifest incomplete.');
async function decrypt(kind) {
  const entry=manifest.files.find(item=>item.kind===kind);
  if(!entry||entry.snapshot_sha256!==manifest.snapshot_sha256) throw new Error('Snapshot member mismatch.');
  const encrypted=await readFile(join(directory,entry.file));
  if(encrypted.length!==entry.encrypted_size_bytes||createHash('sha256').update(encrypted).digest('hex')!==entry.encrypted_sha256) throw new Error('Encrypted member checksum mismatch.');
  const cipher=createDecipheriv('aes-256-gcm',scryptSync(key,encrypted.subarray(8,24),32),encrypted.subarray(24,36));
  cipher.setAuthTag(encrypted.subarray(-16));
  const plain=Buffer.concat([cipher.update(encrypted.subarray(36,-16)),cipher.final()]);
  if(plain.length!==entry.plaintext_size_bytes||createHash('sha256').update(plain).digest('hex')!==entry.plaintext_sha256) throw new Error('Plaintext member checksum mismatch.');
  return plain;
}
function fingerprints(rows) {
  const rowHashes=rows.map(row=>createHash('sha256').update(row).digest('hex')).sort();
  return createHash('sha256').update(rowHashes.join('\n')).digest('hex');
}
const child=spawn(resolve(root,'.tmp/postgresql-17.12-portable/pgsql/bin/pg_restore.exe'),['--data-only','--file=-'],{stdio:['pipe','pipe','pipe'],windowsHide:true});
const chunks=[];let size=0;
child.stdout.on('data',bytes=>{chunks.push(bytes);size+=bytes.length;if(size>150_000_000) child.kill();});
child.stderr.resume();
child.stdin.on('error',()=>{});
const exit=new Promise(resolveExit=>child.once('close',resolveExit));
child.stdin.end(await decrypt('database'));
if(await exit!==0) throw new Error('Full archive COPY extraction failed.');
const lines=Buffer.concat(chunks).toString('utf8').split(/\r?\n/);
const tables=new Map();
for(let i=0;i<lines.length;i++) {
  const match=lines[i].match(/^COPY ([^ ]+) \(([^)]+)\) FROM stdin;$/);
  if(!match) continue;
  const name=match[1].replaceAll('"','');
  if(tables.has(name)) throw new Error('Duplicate table COPY block.');
  const columns=match[2].split(',').map(item=>item.trim().replaceAll('"',''));
  const rows=[];
  for(i++;i<lines.length&&lines[i]!=='\\.';i++) rows.push(lines[i]);
  if(lines[i]!=='\\.') throw new Error('Unterminated table COPY block.');
  tables.set(name,{columns,rows:rows.length,sha256:fingerprints(rows)});
}
const countLines=(await decrypt('snapshot_counts')).toString('utf8').trim().split(/\r?\n/);
if(countLines.shift()!=='read_only|on') throw new Error('Source count session was not read-only.');
const counts=new Map();
for(const line of countLines) {
  const split=line.lastIndexOf('|');
  if(split<0||!/^\d+$/.test(line.slice(split+1))) throw new Error('Malformed snapshot count.');
  counts.set(line.startsWith('partition|')?line.split('|')[2]:line.slice(0,split),Number(line.slice(split+1)));
}
const mismatches=[];
for(const [name,entry] of tables) if(counts.get(name)!==entry.rows) mismatches.push({name,archived:entry.rows,snapshot:counts.get(name)??null});
const net=JSON.parse((await decrypt('pg_net_runtime')).toString('utf8'));
const netMatches=net.transaction_read_only==='on'&&counts.get('net._http_response')===net.responses.length&&counts.get('net.http_request_queue')===net.request_queue.length;
const digest=createHash('sha256').update([...tables].sort(([a],[b])=>a.localeCompare(b)).map(([name,item])=>`${name}|${item.rows}|${item.sha256}`).join('\n')).digest('hex');
const result={source_project_ref:manifest.source_project_ref,snapshot_sha256:manifest.snapshot_sha256,main_copy_tables:tables.size,main_copy_rows:[...tables.values()].reduce((sum,item)=>sum+item.rows,0),snapshot_count_entries:countLines.length,table_count_mismatch_count:mismatches.length,first_mismatches:mismatches.slice(0,12),pg_net_rows_match_snapshot:netMatches,content_fingerprint_sha256:digest,plain_row_data_printed:false,restored_content_verified:false};
const destinationRef=process.argv[3];
if(destinationRef) {
  const sourceMode=destinationRef==='--current-source',ref=sourceMode?manifest.source_project_ref:destinationRef;
  if(!/^[a-z0-9]{20}$/.test(ref)||process.env.PGPORT!=='5432'||process.env.PGDATABASE!=='postgres'||!process.env.PGPASSWORD) throw new Error('Comparison identity mismatch.');
  if(process.env.PGSSLMODE!=='verify-full'||!process.env.PGSSLROOTCERT) throw new Error('Verified comparison TLS required.');
  const pooler=/^[a-z0-9.-]+\.pooler\.supabase\.com$/.test(process.env.PGHOST??'')&&process.env.PGUSER===`postgres.${ref}`;
  const direct=process.env.PGHOST===`db.${ref}.supabase.co`&&process.env.PGUSER==='postgres';
  if(!pooler&&!direct||(!sourceMode&&ref===manifest.source_project_ref)) throw new Error('Comparison host or user mismatch.');
  const quoteIdent=value=>'"'+value.replaceAll('"','""')+'"';
  const marker='NCVERIFY_'+randomBytes(16).toString('hex');
  const sql=['BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;',"SET LOCAL statement_timeout TO '90s';","SET LOCAL DateStyle TO ISO;","SET LOCAL IntervalStyle TO postgres;","SET LOCAL extra_float_digits TO 3;","SET LOCAL bytea_output TO hex;","SET LOCAL TimeZone TO 'UTC';","SELECT 'read_only|' || pg_catalog.current_setting('transaction_read_only');"];
  const deferred=sourceMode?new Map():new Map([
    ['cron.job','14 inactive source jobs withheld during rehearsal'],
    ['cron.job_run_details','4329 historical run records preserved in encrypted archive'],
    ['vault.secrets','five values recovered through supported Vault API with new UUIDs and ciphertext'],
    ['storage.objects','physical Storage upload changed backend version and ETag metadata; semantic fields and bytes verified separately'],
  ]);
  if(!sourceMode)for(const [name,item] of tables)if(/^realtime\.messages_2026_12_\d{2}$/.test(name)&&item.rows===0)deferred.set(name,'empty service-managed partition not recreated');
  if(sourceMode){
    const {Client}=require('../../.tmp/pg-bench/node_modules/pg');
    const check=new Client({host:process.env.PGHOST,port:5432,user:process.env.PGUSER,password:process.env.PGPASSWORD,database:'postgres',ssl:{ca:await readFile(process.env.PGSSLROOTCERT,'utf8'),rejectUnauthorized:true},connectionTimeoutMillis:10000,query_timeout:20000});
    try{await check.connect();await check.query('BEGIN READ ONLY');const ro=await check.query("SELECT current_setting('transaction_read_only') AS mode");if(ro.rows[0].mode!=='on')throw new Error('Source partition preflight not read-only');const names=[...tables.keys()].filter(name=>/^realtime\.messages_2026_12_\d{2}$/.test(name));const found=await check.query('SELECT name,to_regclass(name) IS NOT NULL AS present FROM unnest($1::text[]) AS t(name)',[names]);await check.query('COMMIT');for(const x of found.rows)if(!x.present){if(tables.get(x.name)?.rows!==0)throw new Error('Nonempty archived partition missing from source');deferred.set(x.name,'empty service-managed partition retired after snapshot')}}finally{await check.end().catch(()=>{})}
  }
  const entries=[...tables].filter(([name])=>!deferred.has(name)).sort(([a],[b])=>a.localeCompare(b));
  result.explicitly_deferred_exact_tables=[...deferred].map(([name,reason])=>({name,reason}));
  for(let i=0;i<entries.length;i++) {
    const [name,item]=entries[i],parts=name.split('.');
    if(parts.length!==2||item.columns.some(column=>column.includes(',')||column.includes('"'))) throw new Error('Archive identifier needs explicit review.');
    sql.push(`SELECT '${marker}:BEGIN:${i}';`);
    sql.push(`COPY (SELECT ${item.columns.map(quoteIdent).join(',')} FROM ${quoteIdent(parts[0])}.${quoteIdent(parts[1])}) TO STDOUT WITH (FORMAT text);`);
    sql.push(`SELECT '${marker}:END:${i}';`);
  }
  sql.push(`SELECT '${marker}:NET:BEGIN';`);
  sql.push("SELECT pg_catalog.jsonb_build_object('transaction_read_only', pg_catalog.current_setting('transaction_read_only'), 'responses', COALESCE((SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(r)) FROM net._http_response r), '[]'::jsonb), 'request_queue', COALESCE((SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(q)) FROM net.http_request_queue q), '[]'::jsonb), 'request_queue_sequence', (SELECT pg_catalog.jsonb_build_object('last_value',s.last_value,'is_called',s.is_called) FROM net.http_request_queue_id_seq s));");
  sql.push(`SELECT '${marker}:NET:END';`);
  sql.push('COMMIT;');
  const psql=spawn(resolve(root,'.tmp/postgresql-17.12-portable/pgsql/bin/psql.exe'),['-X','-w','-q','-A','-t','-v','ON_ERROR_STOP=1'],{env:{...process.env,PGCONNECT_TIMEOUT:'10'},stdio:['pipe','pipe','pipe'],windowsHide:true});
  const targetChunks=[];let targetSize=0;
  psql.stdout.on('data',bytes=>{targetChunks.push(bytes);targetSize+=bytes.length;if(targetSize>150_000_000) psql.kill();});
  const stderr=[];psql.stderr.on('data',bytes=>{if(stderr.reduce((n,b)=>n+b.length,0)<8192)stderr.push(bytes)});
  const timeout=setTimeout(()=>psql.kill(),30*60*1000);
  const targetExit=new Promise(resolveExit=>psql.once('close',resolveExit));
  psql.stdin.end(sql.join('\n'));
  const code=await targetExit;clearTimeout(timeout);
  if(code!==0){const err=Buffer.concat(stderr).toString('utf8').replace(/[A-Za-z0-9_\-]{24,}/g,'[redacted]').slice(0,350);const progress=[...Buffer.concat(targetChunks).toString('utf8').matchAll(new RegExp(`${marker}:BEGIN:(\\d+)`,'g'))].at(-1)?.[1]??'none';throw new Error(`Read-only COPY content query failed; last_table_index=${progress}; psql=${err}`)}
  const output=Buffer.concat(targetChunks).toString('utf8').trim().split(/\r?\n/);
  if(output.shift()!=='read_only|on') throw new Error('Destination content session was not read-only.');
  let cursor=0;const differences=[];
  for(let i=0;i<entries.length;i++) {
    if(output[cursor++]!==`${marker}:BEGIN:${i}`) throw new Error('Destination COPY framing mismatch.');
    const rows=[];
    while(cursor<output.length&&output[cursor]!==`${marker}:END:${i}`) rows.push(output[cursor++]);
    if(output[cursor++]!==`${marker}:END:${i}`) throw new Error('Destination COPY block incomplete.');
    const [name,item]=entries[i];
    if(rows.length!==item.rows||fingerprints(rows)!==item.sha256) differences.push({name,source_rows:item.rows,destination_rows:rows.length});
  }
  if(output[cursor++]!==`${marker}:NET:BEGIN`) throw new Error('Destination pg_net framing mismatch.');
  const restoredNet=JSON.parse(output[cursor++]);
  if(output[cursor++]!==`${marker}:NET:END`) throw new Error('Destination pg_net output incomplete.');
  const canonical=value=>Array.isArray(value)?value.map(canonical):value&&typeof value==='object'?Object.fromEntries(Object.keys(value).sort().map(key=>[key,canonical(value[key])])):value;
  const arrayDigest=rows=>fingerprints(rows.map(row=>JSON.stringify(canonical(row))));
  const netEqual=restoredNet.transaction_read_only==='on'&&arrayDigest(restoredNet.responses)===arrayDigest(net.responses)&&arrayDigest(restoredNet.request_queue)===arrayDigest(net.request_queue)&&JSON.stringify(canonical(restoredNet.request_queue_sequence))===JSON.stringify(canonical(net.request_queue_sequence));
  result.destination_table_mismatch_count=differences.length;
  result.first_destination_mismatches=differences.slice(0,20);
  result.destination_pg_net_equal=netEqual;
  result.restored_selected_content_verified=differences.length===0&&netEqual;
  result.restored_content_verified=false;
  if(sourceMode){
    result.status='current_source_content_drift_audit';
    result.current_source_table_delta_count=differences.length;
    result.current_source_changed_tables=differences;
    result.current_source_pg_net_equal=netEqual;
    result.source_read_only=true;
    delete result.destination_table_mismatch_count;
    delete result.first_destination_mismatches;
    delete result.destination_pg_net_equal;
    delete result.restored_selected_content_verified;
  }else if(!result.restored_selected_content_verified) process.exitCode=2;
}
process.stdout.write(JSON.stringify(result)+'\n');
if(tables.size!==328||countLines.length!==331||mismatches.length||!netMatches) process.exitCode=2;
