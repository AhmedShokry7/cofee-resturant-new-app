// Restore source pg_cron definitions through the supported scheduling function,
// with every destination job inactive in the same atomic transaction.
import fs from 'node:fs';
import {createHash,createDecipheriv,scryptSync} from 'node:crypto';
import {spawn} from 'node:child_process';
import {createRequire} from 'node:module';
const require=createRequire(import.meta.url),{Client}=require('../../.tmp/pg-bench/node_modules/pg');
const REF='rvmrcmxktkfjaknohopv',SET=String.raw`D:\source-backup-set-20261226-v8`;
if(process.env.APPROVE_ZURICH_REHEARSAL!==REF||process.env.DEST_PROJECT_REF!==REF||process.env.MIGRATION_BACKUP_SET_DIR!==SET||!process.env.MIGRATION_BACKUP_PASSPHRASE||process.env.PGSSLMODE!=='verify-full')throw new Error('Approved Zurich rehearsal and detached recovery material required');
const m=JSON.parse(fs.readFileSync(`${SET}\\database\\manifest.json`)),e=m.files.find(x=>x.kind==='database'),b=fs.readFileSync(`${SET}\\database\\${e.file}`);
if(!m.complete||createHash('sha256').update(b).digest('hex')!==e.encrypted_sha256)throw new Error('Source archive checksum mismatch');
const d=createDecipheriv('aes-256-gcm',scryptSync(process.env.MIGRATION_BACKUP_PASSPHRASE,b.subarray(8,24),32),b.subarray(24,36));d.setAuthTag(b.subarray(-16));const plain=Buffer.concat([d.update(b.subarray(36,-16)),d.final()]);
if(createHash('sha256').update(plain).digest('hex')!==e.plaintext_sha256)throw new Error('Source archive plaintext mismatch');
const original=fs.readFileSync('.tmp/supabase-migration/zurich-restore-main.toc','utf8').split(/\r?\n/);
const toc=original.map(x=>/^\d+;/.test(x)&&!/^6380;/.test(x)?`; ${x}`:x).join('\n');const list='.tmp/supabase-migration/zurich-rehearsal/cron-job-only.toc';fs.writeFileSync(list,toc,{mode:0o600});
const restore=spawn('.tmp/postgresql-17.12-portable/pgsql/bin/pg_restore.exe',['--data-only','--use-list',list,'--file=-'],{stdio:['pipe','pipe','pipe'],windowsHide:true});const chunks=[];restore.stdout.on('data',x=>chunks.push(x));restore.stderr.resume();restore.stdin.on('error',()=>{});restore.stdin.end(plain);if(await new Promise(resolve=>restore.once('close',resolve))!==0)throw new Error('Cron job COPY rendering failed');
const sql=Buffer.concat(chunks).toString('utf8'),block=sql.match(/COPY cron\.job \([^\r\n]+\) FROM stdin;\r?\n[\s\S]*?\r?\n\\\.\r?\n/);
if(!block||block[0].split(/\r?\n/).filter(x=>x.includes('\t')).length!==14)throw new Error('Cron job source coverage mismatch');
const cfg={host:process.env.PGHOST,port:5432,user:process.env.PGUSER,password:process.env.PGPASSWORD,database:'postgres',ssl:{ca:fs.readFileSync(process.env.PGSSLROOTCERT,'utf8'),rejectUnauthorized:true}};
const snapshot=async()=>{const c=new Client(cfg);try{await c.connect();await c.query('BEGIN READ ONLY');const r=await c.query("SELECT (SELECT count(*)::int FROM cron.job) AS jobs,(SELECT count(*)::int FROM cron.job WHERE active) AS active,(SELECT count(*)::int FROM net.http_request_queue) AS queued");await c.query('COMMIT');return r.rows[0]}finally{await c.end().catch(()=>{})}};
const before=await snapshot();if(before.queued!==0||before.active!==0)throw new Error('Destination scheduled or queued work already active');
if(before.jobs===14){console.log(JSON.stringify({status:'cron_jobs_already_staged_inactive',jobs:14,active:0,source_unchanged:true}));process.exit(0)}
if(before.jobs!==0)throw new Error('Partial cron job restore requires reconciliation');
const copy=block[0].replace(/^COPY cron\.job /,'COPY migration_cron_source ');
const compare=`SELECT jobname,schedule,command,nodename,nodeport,database,username FROM migration_cron_source EXCEPT ALL SELECT jobname,schedule,command,nodename,nodeport,database,username FROM cron.job`;
const script=`BEGIN;\nSET LOCAL statement_timeout = '120s';\nCREATE TEMP TABLE migration_cron_source (LIKE cron.job INCLUDING ALL) ON COMMIT DROP;\n${copy}\nSELECT 1 / ((SELECT count(*) = 14 AND count(DISTINCT jobname) = 14 AND bool_and(username = current_user) FROM migration_cron_source)::int);\nSELECT cron.schedule_in_database(s.jobname,s.schedule,s.command,s.database,NULL,false) FROM migration_cron_source s ORDER BY s.jobid;\nSELECT 1 / ((SELECT count(*) = 14 AND count(*) FILTER (WHERE active) = 0 FROM cron.job)::int);\nSELECT 1 / ((SELECT count(*) = 0 FROM (${compare}) q)::int);\nCOMMIT;\n`;
const p=spawn('.tmp/postgresql-17.12-portable/pgsql/bin/psql.exe',['-X','-q','-v','ON_ERROR_STOP=1','-w','-h',process.env.PGHOST,'-p','5432','-U',process.env.PGUSER,'-d','postgres'],{env:{...process.env,PGOPTIONS:''},stdio:['pipe','ignore','pipe'],windowsHide:true});const errors=[];p.stderr.on('data',x=>errors.push(x));p.stdin.on('error',()=>{});p.stdin.end(script);
if(await new Promise(resolve=>p.once('close',resolve))!==0){const x=Buffer.concat(errors).toString('utf8').split(/\r?\n/).find(x=>x.includes('ERROR:'))??'';throw new Error(`Inactive cron restore rolled back: ${x.replace(/'[^']*'/g,"'[redacted]'").slice(0,220)}`)}
const after=await snapshot();if(after.jobs!==14||after.active!==0||after.queued!==0)throw new Error('Destination cron postcondition failed');
console.log(JSON.stringify({status:'cron_definitions_staged_inactive',source_jobs:14,source_active_jobs:9,destination_jobs:after.jobs,destination_active:after.active,queued_requests:after.queued,commands_printed:false,source_unchanged:true}));
