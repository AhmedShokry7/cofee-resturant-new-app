// Decrypts the D: archive in memory and asks pg_restore to render the selected SQL.
// No plaintext disk output or database connection.
import fs from 'node:fs';
import path from 'node:path';
import {createHash,createDecipheriv,scryptSync} from 'node:crypto';
import {spawn} from 'node:child_process';
const set='D:\\source-backup-set-20261226-v8';
if(process.env.MIGRATION_BACKUP_SET_DIR!==set||!process.env.MIGRATION_BACKUP_PASSPHRASE)throw new Error('Verified detached recovery set and key required');
const manifest=JSON.parse(fs.readFileSync(path.join(set,'database','manifest.json'),'utf8'));
const entry=manifest.files.find(x=>x.kind==='database');
if(!manifest.complete||manifest.source_project_ref!=='webzzasosevzymftgszn'||!entry)throw new Error('Database manifest invalid');
const bytes=fs.readFileSync(path.join(set,'database',entry.file));
if(bytes.length!==entry.encrypted_size_bytes||createHash('sha256').update(bytes).digest('hex')!==entry.encrypted_sha256)throw new Error('Archive ciphertext mismatch');
const dec=createDecipheriv('aes-256-gcm',scryptSync(process.env.MIGRATION_BACKUP_PASSPHRASE,bytes.subarray(8,24),32),bytes.subarray(24,36));dec.setAuthTag(bytes.subarray(-16));const plain=Buffer.concat([dec.update(bytes.subarray(36,-16)),dec.final()]);
if(plain.length!==entry.plaintext_size_bytes||createHash('sha256').update(plain).digest('hex')!==entry.plaintext_sha256)throw new Error('Archive plaintext mismatch');
const list='.tmp/supabase-migration/zurich-rehearsal/main-restore.toc';
const restore=spawn('.tmp/postgresql-17.12-portable/pgsql/bin/pg_restore.exe',['--use-list',list,'--no-owner','--file=-'],{stdio:['pipe','pipe','pipe'],windowsHide:true});
const chunks=[];restore.stdout.on('data',b=>chunks.push(b));restore.stderr.resume();restore.stdin.on('error',()=>{});restore.stdin.end(plain);
const code=await new Promise(resolve=>restore.once('close',resolve));if(code!==0)throw new Error('Selected archive SQL rendering failed');
const sql=Buffer.concat(chunks).toString('utf8');
const required=['COPY auth.users ','COPY auth.identities ','COPY storage.buckets ','COPY storage.objects '];
const withheld=['COPY cron.job ','COPY cron.job_run_details ','COPY auth.schema_migrations ','COPY realtime.schema_migrations ','COPY storage.migrations ','COPY vault.secrets ','COPY storage.buckets_vectors ','COPY storage.vector_indexes '];
const checks={required_data_entries:Object.fromEntries(required.map(x=>[x.trim(),sql.includes(x)])),withheld_data_absent:Object.fromEntries(withheld.map(x=>[x.trim(),!sql.includes(x)]))};
if(Object.values(checks.required_data_entries).some(x=>!x)||Object.values(checks.withheld_data_absent).some(x=>!x))throw new Error('Rendered archive violates mandatory data coverage or side-effect exclusion');
console.log(JSON.stringify({status:'selected_archive_sql_rendered',bytes:Buffer.byteLength(sql),...checks,destination_contacted:false,plaintext_written_to_disk:false}));
