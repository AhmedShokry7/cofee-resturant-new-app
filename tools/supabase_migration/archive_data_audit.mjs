// Inspect selected COPY blocks from encrypted archives without writing plaintext or logging records.
import { createDecipheriv, createHash, scryptSync } from 'node:crypto';
import { spawn } from 'node:child_process';
import { readFile, writeFile } from 'node:fs/promises';
import { join, resolve } from 'node:path';

const root=resolve(import.meta.dirname,'../..');
const privateRoot=resolve(root,'.tmp/supabase-migration');
const directory=resolve(root,process.argv[2]??'.tmp/supabase-migration/database-backup-accepted-20261226');
if(!directory.startsWith(privateRoot+'\\')) throw new Error('Archive must stay private.');
const key=process.env.MIGRATION_BACKUP_PASSPHRASE;
if(!key) throw new Error('Recovery key missing.');
const manifest=JSON.parse(await readFile(join(directory,'manifest.json'),'utf8'));
if(manifest.source_project_ref!=='webzzasosevzymftgszn'||!manifest.complete) throw new Error('Database archive manifest incomplete.');
async function decrypt(kind) {
  const entry=manifest.files.find(item=>item.kind===kind);
  if(!entry) throw new Error(`${kind} missing.`);
  const bytes=await readFile(join(directory,entry.file));
  if(bytes.length!==entry.encrypted_size_bytes||createHash('sha256').update(bytes).digest('hex')!==entry.encrypted_sha256) throw new Error(`${kind} encrypted checksum mismatch.`);
  const cipher=createDecipheriv('aes-256-gcm',scryptSync(key,bytes.subarray(8,24),32),bytes.subarray(24,36));
  cipher.setAuthTag(bytes.subarray(-16));
  const plain=Buffer.concat([cipher.update(bytes.subarray(36,-16)),cipher.final()]);
  if(plain.length!==entry.plaintext_size_bytes||createHash('sha256').update(plain).digest('hex')!==entry.plaintext_sha256) throw new Error(`${kind} plaintext checksum mismatch.`);
  return plain;
}
async function copyBlocks(archive,schema,tables) {
  const child=spawn(resolve(root,'.tmp/postgresql-17.12-portable/pgsql/bin/pg_restore.exe'),['--data-only','--file=-',`--schema=${schema}`,...tables.map(table=>`--table=${table}`)],{stdio:['pipe','pipe','pipe'],windowsHide:true});
  const chunks=[];
  let outputBytes=0;
  child.stdout.on('data',bytes=>{chunks.push(bytes);outputBytes+=bytes.length; if(outputBytes>10_000_000) child.kill();});
  let diagnostic='';
  child.stderr.on('data',bytes=>{diagnostic+=bytes.toString('utf8').slice(0,2048-diagnostic.length);});
  child.stdin.on('error',()=>{});
  const exit=new Promise(resolveExit=>child.once('close',resolveExit));
  child.stdin.end(archive);
  if(await exit!==0) { await writeFile(join(directory,'archive-data-audit.failure.log'),diagnostic); throw new Error(`pg_restore selected ${schema} data failed; details retained privately.`); }
  const blocks=new Map();
  const output=Buffer.concat(chunks).toString('utf8');
  const lines=output.split(/\r?\n/);
  for(let i=0;i<lines.length;i++) {
    const match=lines[i].match(/^COPY ([^ ]+) \(([^)]+)\) FROM stdin;$/);
    if(!match) continue;
    const columns=match[2].split(',').map(item=>item.trim().replaceAll('"',''));
    const rows=[];
    for(i++;i<lines.length&&lines[i]!=='\\.';i++) rows.push(lines[i].split('\t'));
    blocks.set(match[1].replaceAll('"',''),{columns,rows});
  }
  return blocks;
}
const database=await decrypt('database');
const auth=await copyBlocks(database,'auth',['users','identities']);
const users=auth.get('auth.users'),identities=auth.get('auth.identities');
if(!users||!identities) throw new Error('Auth COPY blocks missing.');
const userId=users.columns.indexOf('id'),password=users.columns.indexOf('encrypted_password'),identityUserId=identities.columns.indexOf('user_id');
if(userId<0||password<0||identityUserId<0) throw new Error('Auth identity or hash columns missing.');
const hashes=users.rows.filter(row=>row[password]&&row[password]!=='\\N');
const ids=new Set(users.rows.map(row=>row[userId]));
const identityLinksValid=identities.rows.every(row=>ids.has(row[identityUserId]));
const migrationMain=(await copyBlocks(database,'supabase_migrations',['schema_migrations'])).get('supabase_migrations.schema_migrations');
const migrationSeparate=(await copyBlocks(await decrypt('history'),'supabase_migrations',['schema_migrations'])).get('supabase_migrations.schema_migrations');
if(!migrationMain||!migrationSeparate) throw new Error('Migration ledger COPY block missing.');
const mainRows=migrationMain.rows.map(row=>row.join('\t')).sort();
const separateRows=migrationSeparate.rows.map(row=>row.join('\t')).sort();
const ledgerSame=mainRows.length===separateRows.length&&mainRows.every((row,index)=>row===separateRows[index]);
const versionMain=migrationMain.columns.indexOf('version'),versionSeparate=migrationSeparate.columns.indexOf('version');
const mainByVersion=new Map(migrationMain.rows.map(row=>[row[versionMain],row]));
const separateByVersion=new Map(migrationSeparate.rows.map(row=>[row[versionSeparate],row]));
const migrationFieldDifferences={};
const migrationStatementDifferenceShapes=[];
for(const [version,row] of mainByVersion) {
  const other=separateByVersion.get(version);
  if(!other) continue;
  for(const column of migrationMain.columns) {
    const left=row[migrationMain.columns.indexOf(column)];
    const right=other[migrationSeparate.columns.indexOf(column)];
    if(left!==right) {
      migrationFieldDifferences[column]=(migrationFieldDifferences[column]??0)+1;
      if(column==='statements') {
        let at=0;while(at<Math.min(left?.length??0,right?.length??0)&&left[at]===right[at]) at++;
        migrationStatementDifferenceShapes.push({version_fingerprint:createHash('sha256').update(version).digest('hex').slice(0,12),left_length:left?.length??null,right_length:right?.length??null,first_difference_offset:at,left_character_code:left?.charCodeAt(at)??null,right_character_code:right?.charCodeAt(at)??null});
      }
    }
  }
}
const storage=await copyBlocks(database,'storage',['buckets','objects']);
const vault=(await copyBlocks(database,'vault',['secrets'])).get('vault.secrets');
const cron=(await copyBlocks(database,'cron',['job'])).get('cron.job');
const result={auth_users:users.rows.length,auth_password_hashes:hashes.length,auth_identities:identities.rows.length,identity_links_valid:identityLinksValid,migration_rows_main:mainRows.length,migration_rows_separate:separateRows.length,migration_history_row_multiset_equal:ledgerSame,migration_columns_main:migrationMain.columns,migration_columns_separate:migrationSeparate.columns,migration_version_set_equal:mainByVersion.size===separateByVersion.size&&[...mainByVersion.keys()].every(version=>separateByVersion.has(version)),migration_field_difference_counts:migrationFieldDifferences,migration_statement_difference_shapes:migrationStatementDifferenceShapes,storage_buckets:storage.get('storage.buckets')?.rows.length??null,storage_objects:storage.get('storage.objects')?.rows.length??null,vault_ciphertext_rows:vault?.rows.length??null,cron_jobs:cron?.rows.length??null,restored_environment_verified:false};
process.stdout.write(JSON.stringify(result)+'\n');
if(users.rows.length!==2||hashes.length!==2||identities.rows.length!==2||!identityLinksValid||!ledgerSame||storage.get('storage.objects')?.rows.length!==18||vault?.rows.length!==5||cron?.rows.length!==14) process.exitCode=2;
