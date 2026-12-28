// Offline archive + read-only destination catalog inspection. No destination mutation.
import {createDecipheriv,createHash,scryptSync} from 'node:crypto';
import {spawn} from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
const dir='.tmp/supabase-migration/database-backup-accepted-20261226';
const manifest=JSON.parse(fs.readFileSync(path.join(dir,'manifest.json'),'utf8'));
const key=process.env.MIGRATION_BACKUP_PASSPHRASE;
if(!key||!manifest.complete||manifest.source_project_ref!=='webzzasosevzymftgszn')throw new Error('Verified source manifest and key required');
function plain(kind){const entry=manifest.files.find(x=>x.kind===kind);if(!entry)throw new Error(`${kind} absent`);const bytes=fs.readFileSync(path.join(dir,entry.file));if(bytes.length!==entry.encrypted_size_bytes||createHash('sha256').update(bytes).digest('hex')!==entry.encrypted_sha256)throw new Error(`${kind} ciphertext mismatch`);const cipher=createDecipheriv('aes-256-gcm',scryptSync(key,bytes.subarray(8,24),32),bytes.subarray(24,36));cipher.setAuthTag(bytes.subarray(-16));const result=Buffer.concat([cipher.update(bytes.subarray(36,-16)),cipher.final()]);if(result.length!==entry.plaintext_size_bytes||createHash('sha256').update(result).digest('hex')!==entry.plaintext_sha256)throw new Error(`${kind} plaintext mismatch`);return result}
const archive=plain('database');
const snapshotCountLines=plain('snapshot_counts').toString('utf8').split(/\r?\n/).filter(Boolean);
const child=spawn('.tmp/postgresql-17.12-portable/pgsql/bin/pg_restore.exe',['--list'],{stdio:['pipe','pipe','ignore'],windowsHide:true});
let toc='';child.stdout.on('data',b=>toc+=b);child.stdin.on('error',()=>{});child.stdin.end(archive);
const exit=await new Promise(resolve=>child.once('close',resolve));if(exit!==0)throw new Error('pg_restore TOC rejected');
fs.writeFileSync('.tmp/supabase-migration/zurich-restore-main.toc',toc,{mode:0o600});
const rows=toc.split(/\r?\n/).filter(x=>/^\d+;/.test(x));
const dest=JSON.parse(fs.readFileSync('.tmp/supabase-migration/destination-inventory/inventory.json','utf8'));
if(dest.destination_project_ref!=='rvmrcmxktkfjaknohopv')throw new Error('Destination identity mismatch');
const detail={archive_entries:rows.length,delayed_cron_job_data:rows.filter(x=>/TABLE DATA cron job\s/.test(x)).length,preserve_destination_managed_ledgers:rows.filter(x=>/TABLE DATA (auth schema_migrations|realtime schema_migrations|storage migrations)\s/.test(x)).length,auth_user_data:rows.filter(x=>/TABLE DATA auth users\s/.test(x)).length,auth_identity_data:rows.filter(x=>/TABLE DATA auth identities\s/.test(x)).length,vault_secret_data:rows.filter(x=>/TABLE DATA vault secrets\s/.test(x)).length,storage_metadata_data:rows.filter(x=>/TABLE DATA storage (buckets|objects)\s/.test(x)).length,extension_entries:rows.filter(x=>/ EXTENSION /.test(x)).length,destination_existing_managed_relations:dest.sections.relations.filter(x=>['auth','storage','realtime','vault','extensions'].includes(x.schema_name)).length,destination_nonzero_tables:(dest.sections.table_counts||[]).filter(x=>Number(x.row_count)>0).map(x=>`${x.schema_name}.${x.table_name}`),snapshot_count_lines:snapshotCountLines.length,snapshot_count_examples:snapshotCountLines.slice(0,5),realtime_partition_counts:snapshotCountLines.filter(x=>x.includes('realtime.messages_'))};
console.log(JSON.stringify({status:'offline_restore_plan_inspected',source_snapshot:manifest.snapshot_sha256,destination_ref:dest.destination_project_ref,read_only:true,...detail}));
