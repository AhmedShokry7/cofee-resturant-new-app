import fs from 'node:fs';
import {createDecipheriv,scryptSync} from 'node:crypto';
import {spawn} from 'node:child_process';
import {createRequire} from 'node:module';
const require=createRequire(import.meta.url),{Client}=require('../../.tmp/pg-bench/node_modules/pg');
const SET=String.raw`D:\source-backup-set-20261226-v8`;
if(process.env.MIGRATION_BACKUP_SET_DIR!==SET||!process.env.MIGRATION_BACKUP_PASSPHRASE)throw new Error('Detached recovery material required');
const b=fs.readFileSync(`${SET}\\database\\database.enc`),d=createDecipheriv('aes-256-gcm',scryptSync(process.env.MIGRATION_BACKUP_PASSPHRASE,b.subarray(8,24),32),b.subarray(24,36));d.setAuthTag(b.subarray(-16));const plain=Buffer.concat([d.update(b.subarray(36,-16)),d.final()]);
const original=fs.readFileSync('.tmp/supabase-migration/zurich-restore-main.toc','utf8').split(/\r?\n/);const toc=original.map(x=>/^\d+;/.test(x)&&!/^6380;/.test(x)?`; ${x}`:x).join('\n');const list='.tmp/supabase-migration/zurich-rehearsal/cron-job-only.toc';fs.writeFileSync(list,toc,{mode:0o600});
const p=spawn('.tmp/postgresql-17.12-portable/pgsql/bin/pg_restore.exe',['--data-only','--use-list',list,'--file=-'],{stdio:['pipe','pipe','pipe'],windowsHide:true});const chunks=[];p.stdout.on('data',x=>chunks.push(x));p.stderr.resume();p.stdin.on('error',()=>{});p.stdin.end(plain);if(await new Promise(resolve=>p.once('close',resolve))!==0)throw new Error('Cron data rendering failed');
const sql=Buffer.concat(chunks).toString('utf8'),block=sql.match(/COPY cron\.job \(([^\r\n]+)\) FROM stdin;\r?\n([\s\S]*?)\r?\n\\\./);if(!block)throw new Error('Cron job COPY missing');
const cols=block[1].split(',').map(x=>x.trim().replaceAll('"','')),rows=block[2].split(/\r?\n/).filter(Boolean).map(x=>x.split('\t'));
const index=x=>cols.indexOf(x);
const result={jobs:rows.length,unnamed:rows.filter(x=>x[index('jobname')]==='\\N').length,active_in_source:rows.filter(x=>x[index('active')]==='t').length,usernames:[...new Set(rows.map(x=>x[index('username')]))],databases:[...new Set(rows.map(x=>x[index('database')]))],nodes:[...new Set(rows.map(x=>`${x[index('nodename')]}:${x[index('nodeport')]}`))],columns:cols,commands_printed:false,source_contacted:false};
if(process.env.DEST_PROJECT_REF==='rvmrcmxktkfjaknohopv'&&process.env.PGSSLMODE==='verify-full'){
  const c=new Client({host:process.env.PGHOST,port:5432,user:process.env.PGUSER,password:process.env.PGPASSWORD,database:'postgres',ssl:{ca:fs.readFileSync(process.env.PGSSLROOTCERT,'utf8'),rejectUnauthorized:true}});
  try{await c.connect();await c.query('BEGIN READ ONLY');const q=await c.query('SELECT jobname,jobid,active FROM cron.job');await c.query('COMMIT');const target=new Map(q.rows.map(x=>[x.jobname,Number(x.jobid)]));result.destination_jobs=q.rows.length;result.destination_active=q.rows.filter(x=>x.active).length;result.same_job_ids=rows.filter(x=>target.get(x[index('jobname')])===Number(x[index('jobid')])).length}finally{await c.end().catch(()=>{})}
}
console.log(JSON.stringify(result));
