// Apply only the 38 application Storage policies from the authenticated archive.
import fs from 'node:fs';
import {createHash,createDecipheriv,scryptSync} from 'node:crypto';
import {spawn} from 'node:child_process';
import {createRequire} from 'node:module';
const require=createRequire(import.meta.url),{Client}=require('../../.tmp/pg-bench/node_modules/pg');
const REF='rvmrcmxktkfjaknohopv',SET=String.raw`D:\source-backup-set-20261226-v8`;
if(process.env.APPROVE_ZURICH_REHEARSAL!==REF||process.env.DEST_PROJECT_REF!==REF||process.env.MIGRATION_BACKUP_SET_DIR!==SET||!process.env.MIGRATION_BACKUP_PASSPHRASE||process.env.PGSSLMODE!=='verify-full')throw new Error('Approved Zurich rehearsal and detached recovery set required');
const source=JSON.parse(fs.readFileSync('.tmp/supabase-migration/source-inventory/inventory.json'));
const expected=source.sections.policies.filter(x=>x.schemaname==='storage');if(expected.length!==38)throw new Error('Source Storage policy inventory mismatch');
const manifest=JSON.parse(fs.readFileSync(`${SET}\\database\\manifest.json`)),entry=manifest.files.find(x=>x.kind==='database'),b=fs.readFileSync(`${SET}\\database\\${entry.file}`);
if(!manifest.complete||manifest.source_project_ref!=='webzzasosevzymftgszn'||createHash('sha256').update(b).digest('hex')!==entry.encrypted_sha256)throw new Error('Source archive mismatch');
const d=createDecipheriv('aes-256-gcm',scryptSync(process.env.MIGRATION_BACKUP_PASSPHRASE,b.subarray(8,24),32),b.subarray(24,36));d.setAuthTag(b.subarray(-16));const archive=Buffer.concat([d.update(b.subarray(36,-16)),d.final()]);
if(createHash('sha256').update(archive).digest('hex')!==entry.plaintext_sha256)throw new Error('Archive plaintext mismatch');
const original=fs.readFileSync('.tmp/supabase-migration/zurich-restore-main.toc','utf8').split(/\r?\n/);
const policyLines=original.filter(x=>/^\d+;.* POLICY storage /.test(x));
if(policyLines.length!==38)throw new Error('Storage policy TOC count mismatch');
const ids=new Set(policyLines.map(x=>x.match(/^\d+/)[0]));
const toc=original.map(x=>/^\d+;/.test(x)&&!ids.has(x.match(/^\d+/)[0])?`; ${x}`:x).join('\n');
const list='.tmp/supabase-migration/zurich-rehearsal/storage-policies.toc';fs.writeFileSync(list,toc,{mode:0o600});
const render=spawn('.tmp/postgresql-17.12-portable/pgsql/bin/pg_restore.exe',['--use-list',list,'--no-owner','--file=-'],{stdio:['pipe','pipe','pipe'],windowsHide:true});
const chunks=[];render.stdout.on('data',x=>chunks.push(x));render.stderr.resume();render.stdin.on('error',()=>{});render.stdin.end(archive);
if(await new Promise(resolve=>render.once('close',resolve))!==0)throw new Error('Storage policy SQL rendering failed');
const sql=Buffer.concat(chunks).toString('utf8');if((sql.match(/CREATE POLICY /g)||[]).length!==38||/COPY |INSERT INTO |net\.http_|cron\.schedule/i.test(sql))throw new Error('Policy-only SQL contains unexpected statements');
const conf={host:process.env.PGHOST,port:5432,user:process.env.PGUSER,password:process.env.PGPASSWORD,database:'postgres',ssl:{ca:fs.readFileSync(process.env.PGSSLROOTCERT,'utf8'),rejectUnauthorized:true}};
const read=async()=>{const c=new Client(conf);try{await c.connect();await c.query('BEGIN READ ONLY');const r=await c.query("SELECT schemaname,tablename,policyname,permissive,roles::text,cmd,qual,with_check FROM pg_policies WHERE schemaname='storage' ORDER BY tablename,policyname");await c.query('COMMIT');return r.rows}finally{await c.end().catch(()=>{})}};
const canonical=x=>JSON.stringify(Object.fromEntries(Object.entries(x).sort(([a],[b])=>a.localeCompare(b))));
const same=rows=>rows.length===expected.length&&rows.map(canonical).sort().join('\n')===expected.map(canonical).sort().join('\n');
const before=await read();if(same(before)){console.log(JSON.stringify({status:'storage_policies_already_verified',policies:38,source_unchanged:true}));process.exit(0)}
if(before.length)throw new Error('Partial or conflicting destination Storage policies require reconciliation');
const psql=spawn('.tmp/postgresql-17.12-portable/pgsql/bin/psql.exe',['-X','-q','-v','ON_ERROR_STOP=1','-w','-h',process.env.PGHOST,'-p','5432','-U',process.env.PGUSER,'-d','postgres'],{env:{...process.env,PGOPTIONS:''},stdio:['pipe','ignore','pipe'],windowsHide:true});
const errors=[];psql.stderr.on('data',x=>errors.push(x));psql.stdin.on('error',()=>{});psql.stdin.end(`BEGIN;\nSET LOCAL statement_timeout = '120s';\nSET LOCAL lock_timeout = '5s';\n${sql}\nCOMMIT;\n`);
if(await new Promise(resolve=>psql.once('close',resolve))!==0){const e=Buffer.concat(errors).toString('utf8').split(/\r?\n/).find(x=>x.includes('ERROR:'))??'';throw new Error(`Storage policies transaction rolled back: ${e.replace(/'[^']*'/g,"'[redacted]'").slice(0,240)}`)}
const after=await read();if(!same(after))throw new Error('Destination Storage policy definition parity failed');
console.log(JSON.stringify({status:'storage_policy_parity_verified',policies:38,source_snapshot:manifest.snapshot_sha256,source_unchanged:true}));
