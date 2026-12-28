// Preserve all historical pg_cron run records in a private, inert archive.
// The managed runid sequence cannot be advanced by postgres, so these rows
// cannot safely be loaded into cron.job_run_details before jobs run.
import fs from 'node:fs';
import {createHash,createDecipheriv,scryptSync} from 'node:crypto';
import {spawn} from 'node:child_process';
import {createRequire} from 'node:module';
const require=createRequire(import.meta.url),{Client}=require('../../.tmp/pg-bench/node_modules/pg');
const REF='rvmrcmxktkfjaknohopv',SET=String.raw`D:\source-backup-set-20261226-v8`;
if(process.env.APPROVE_ZURICH_REHEARSAL!==REF||process.env.DEST_PROJECT_REF!==REF||process.env.MIGRATION_BACKUP_SET_DIR!==SET||!process.env.MIGRATION_BACKUP_PASSPHRASE||process.env.PGSSLMODE!=='verify-full')throw new Error('Approved Zurich rehearsal and detached recovery set required');
const m=JSON.parse(fs.readFileSync(`${SET}\\database\\manifest.json`)),e=m.files.find(x=>x.kind==='database'),b=fs.readFileSync(`${SET}\\database\\${e.file}`);
if(!m.complete||createHash('sha256').update(b).digest('hex')!==e.encrypted_sha256)throw new Error('Archive ciphertext mismatch');
const d=createDecipheriv('aes-256-gcm',scryptSync(process.env.MIGRATION_BACKUP_PASSPHRASE,b.subarray(8,24),32),b.subarray(24,36));d.setAuthTag(b.subarray(-16));const plain=Buffer.concat([d.update(b.subarray(36,-16)),d.final()]);
if(createHash('sha256').update(plain).digest('hex')!==e.plaintext_sha256)throw new Error('Archive plaintext mismatch');
const original=fs.readFileSync('.tmp/supabase-migration/zurich-restore-main.toc','utf8').split(/\r?\n/);const toc=original.map(x=>/^\d+;/.test(x)&&!/^6382;/.test(x)?`; ${x}`:x).join('\n');const list='.tmp/supabase-migration/zurich-rehearsal/cron-history-only.toc';fs.writeFileSync(list,toc,{mode:0o600});
const render=spawn('.tmp/postgresql-17.12-portable/pgsql/bin/pg_restore.exe',['--data-only','--use-list',list,'--file=-'],{stdio:['pipe','pipe','pipe'],windowsHide:true});const chunks=[];render.stdout.on('data',x=>chunks.push(x));render.stderr.resume();render.stdin.on('error',()=>{});render.stdin.end(plain);if(await new Promise(resolve=>render.once('close',resolve))!==0)throw new Error('Cron history COPY rendering failed');
const sql=Buffer.concat(chunks).toString('utf8'),block=sql.match(/COPY cron\.job_run_details \(([^\r\n]+)\) FROM stdin;\r?\n([\s\S]*?)\r?\n\\\./);if(!block)throw new Error('Cron history COPY missing');
const columns=block[1].split(',').map(x=>x.trim().replaceAll('"','')),sourceRows=block[2].split(/\r?\n/).filter(Boolean);
if(sourceRows.length!==4329)throw new Error('Cron history source row coverage mismatch');
const cfg={host:process.env.PGHOST,port:5432,user:process.env.PGUSER,password:process.env.PGPASSWORD,database:'postgres',ssl:{ca:fs.readFileSync(process.env.PGSSLROOTCERT,'utf8'),rejectUnauthorized:true}};
const c=new Client(cfg);let exists;
try{await c.connect();await c.query('BEGIN READ ONLY');const q=await c.query("SELECT to_regclass('migration_archive.source_pg_cron_run_details') IS NOT NULL AS exists,(SELECT count(*)::int FROM cron.job_run_details) AS active_history,(SELECT count(*)::int FROM cron.job WHERE active) AS active_jobs,(SELECT count(*)::int FROM net.http_request_queue) AS queued");await c.query('COMMIT');exists=q.rows[0].exists;if(q.rows[0].active_history!==0||q.rows[0].active_jobs!==0||q.rows[0].queued!==0)throw new Error('Historical cron isolation gate failed')}finally{await c.end().catch(()=>{})}
if(!exists){
  const copy=block[0].replace(/^COPY cron\.job_run_details /,'COPY migration_archive.source_pg_cron_run_details ');
  const script=`BEGIN;\nSET LOCAL statement_timeout = '120s';\nCREATE SCHEMA migration_archive;\nREVOKE ALL ON SCHEMA migration_archive FROM PUBLIC;\nCREATE TABLE migration_archive.source_pg_cron_run_details (LIKE cron.job_run_details INCLUDING ALL);\nREVOKE ALL ON migration_archive.source_pg_cron_run_details FROM PUBLIC, anon, authenticated, service_role;\nALTER TABLE migration_archive.source_pg_cron_run_details ENABLE ROW LEVEL SECURITY;\n${copy}\nSELECT 1 / ((SELECT count(*) = 4329 FROM migration_archive.source_pg_cron_run_details)::int);\nCOMMIT;\n`;
  const p=spawn('.tmp/postgresql-17.12-portable/pgsql/bin/psql.exe',['-X','-q','-v','ON_ERROR_STOP=1','-w','-h',process.env.PGHOST,'-p','5432','-U',process.env.PGUSER,'-d','postgres'],{env:{...process.env,PGOPTIONS:''},stdio:['pipe','ignore','pipe'],windowsHide:true});const errors=[];p.stderr.on('data',x=>errors.push(x));p.stdin.on('error',()=>{});p.stdin.end(script);if(await new Promise(resolve=>p.once('close',resolve))!==0){const x=Buffer.concat(errors).toString('utf8').split(/\r?\n/).find(x=>x.includes('ERROR:'))??'';throw new Error(`Private cron history restore rolled back: ${x.replace(/'[^']*'/g,"'[redacted]'").slice(0,220)}`)}
}
const quote=x=>'"'+x.replaceAll('"','""')+'"';const query=`BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;\nSET LOCAL DateStyle TO ISO;\nSET LOCAL IntervalStyle TO postgres;\nSET LOCAL extra_float_digits TO 3;\nSET LOCAL bytea_output TO hex;\nSET LOCAL TimeZone TO 'UTC';\nCOPY (SELECT ${columns.map(quote).join(',')} FROM migration_archive.source_pg_cron_run_details WHERE (SELECT relrowsecurity FROM pg_class WHERE oid='migration_archive.source_pg_cron_run_details'::regclass)) TO STDOUT WITH (FORMAT text);\nCOMMIT;\n`;
const p=spawn('.tmp/postgresql-17.12-portable/pgsql/bin/psql.exe',['-X','-w','-q','-A','-t','-v','ON_ERROR_STOP=1'],{env:process.env,stdio:['pipe','pipe','pipe'],windowsHide:true});const chunks2=[];p.stdout.on('data',x=>chunks2.push(x));p.stderr.resume();p.stdin.end(query);if(await new Promise(resolve=>p.once('close',resolve))!==0)throw new Error('Private cron history readback failed');
const targetRows=Buffer.concat(chunks2).toString('utf8').trim().split(/\r?\n/),fingerprint=rows=>createHash('sha256').update(rows.map(x=>createHash('sha256').update(x).digest('hex')).sort().join('\n')).digest('hex');
if(targetRows.length!==4329||fingerprint(targetRows)!==fingerprint(sourceRows))throw new Error('Private cron history content mismatch');
console.log(JSON.stringify({status:'cron_history_preserved_in_private_destination_archive',records:4329,exact_content:true,active_cron_history_untouched:true,active_jobs:0,outbound_requests:0,source_unchanged:true,record_contents_printed:false}));
