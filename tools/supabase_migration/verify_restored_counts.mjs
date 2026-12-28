// Read-only destination comparison to the encrypted source snapshot, including partitions.
import { createDecipheriv, createHash, scryptSync } from 'node:crypto';
import { spawn } from 'node:child_process';
import { readFile } from 'node:fs/promises';
import { join, resolve } from 'node:path';

const SOURCE='webzzasosevzymftgszn';
const root=resolve(import.meta.dirname,'../..');
const privateRoot=resolve(root,'.tmp/supabase-migration');
const dir=resolve(root,process.argv[2]??'.tmp/supabase-migration/database-backup-accepted-20261226');
const ref=process.argv[3];
if(!dir.startsWith(privateRoot+'\\')||!ref||!/^[a-z0-9]{20}$/.test(ref)||ref===SOURCE) throw new Error('Source evidence or destination identity mismatch.');
if(!process.env.PGPASSWORD||process.env.PGPORT!=='5432'||process.env.PGDATABASE!=='postgres') throw new Error('Destination database connection missing.');
if(process.env.PGSSLMODE!=='verify-full'||!process.env.PGSSLROOTCERT) throw new Error('Verified destination TLS required.');
const pooler=/^[a-z0-9.-]+\.pooler\.supabase\.com$/.test(process.env.PGHOST??'')&&process.env.PGUSER===`postgres.${ref}`;
const direct=process.env.PGHOST===`db.${ref}.supabase.co`&&process.env.PGUSER==='postgres';
if(!pooler&&!direct) throw new Error('Destination host and user do not identify the Zurich project.');
const key=process.env.MIGRATION_BACKUP_PASSPHRASE;
if(!key) throw new Error('Recovery key missing.');
const manifest=JSON.parse(await readFile(join(dir,'manifest.json'),'utf8'));
if(manifest.source_project_ref!==SOURCE||!manifest.complete||!manifest.snapshot_sha256) throw new Error('Source snapshot manifest is incomplete.');
const entry=manifest.files.find(item=>item.kind==='snapshot_counts');
if(!entry||entry.snapshot_sha256!==manifest.snapshot_sha256) throw new Error('Snapshot count file mismatch.');
const encrypted=await readFile(join(dir,entry.file));
if(encrypted.length!==entry.encrypted_size_bytes||createHash('sha256').update(encrypted).digest('hex')!==entry.encrypted_sha256) throw new Error('Count ciphertext checksum mismatch.');
const cipher=createDecipheriv('aes-256-gcm',scryptSync(key,encrypted.subarray(8,24),32),encrypted.subarray(24,36));
cipher.setAuthTag(encrypted.subarray(-16));
const plain=Buffer.concat([cipher.update(encrypted.subarray(36,-16)),cipher.final()]);
if(plain.length!==entry.plaintext_size_bytes||createHash('sha256').update(plain).digest('hex')!==entry.plaintext_sha256) throw new Error('Count plaintext checksum mismatch.');
const sourceLines=plain.toString('utf8').trim().split(/\r?\n/);
if(sourceLines.shift()!=='read_only|on'||sourceLines.length!==331) throw new Error('Source snapshot count coverage mismatch.');
const rootLines=sourceLines.filter(line=>!line.startsWith('partition|'));
const partitionLines=sourceLines.filter(line=>line.startsWith('partition|'));
if(rootLines.length!==324||partitionLines.length!==7) throw new Error('Source root or partition count mismatch.');
const quoteIdent=value=>'"'+value.replaceAll('"','""')+'"';
const quoteLiteral=value=>"'"+value.replaceAll("'","''")+"'";
function nameFromLine(line) { const index=line.lastIndexOf('|'); if(index<0) throw new Error('Malformed source count.'); return line.slice(0,index); }
function tableSql(name,label) {
  const names=name.split('.');
  if(names.length!==2) throw new Error('Unsupported dotted source identifier; inspect and quote explicitly.');
  return `SELECT ${quoteLiteral(label)} || '|' || count(*)::text FROM ${quoteIdent(names[0])}.${quoteIdent(names[1])};`;
}
const queries=['BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;','SELECT \'read_only|\' || pg_catalog.current_setting(\'transaction_read_only\');'];
for(const line of rootLines) queries.push(tableSql(nameFromLine(line),nameFromLine(line)));
const deferredEmptyPartitions=[];
for(const line of partitionLines) {
  const match=line.match(/^partition\|([^|]+)\|([^|]+)\|\d+$/);
  if(!match) throw new Error('Malformed source partition count.');
  if(match[1]==='realtime.messages'&&/^realtime\.messages_2026_12_\d{2}$/.test(match[2])&&line.endsWith('|0')){deferredEmptyPartitions.push(match[2]);continue;}
  queries.push(tableSql(match[2],`partition|${match[1]}|${match[2]}`));
}
queries.push('COMMIT;');
const psql=resolve(root,'.tmp/postgresql-17.12-portable/pgsql/bin/psql.exe');
const child=spawn(psql,['-X','-w','-q','-A','-t','-v','ON_ERROR_STOP=1'],{env:{...process.env,PGCONNECT_TIMEOUT:'10'},stdio:['pipe','pipe','pipe'],windowsHide:true});
const chunks=[]; let length=0;
child.stdout.on('data',bytes=>{chunks.push(bytes);length+=bytes.length;if(length>200000) child.kill();});
const errors=[];child.stderr.on('data',bytes=>errors.push(bytes));
const exit=new Promise(resolveExit=>child.once('close',resolveExit));
child.stdin.end(queries.join('\n'));
if(await exit!==0){const diagnostic=Buffer.concat(errors).toString('utf8').split(/\r?\n/).find(x=>x.includes('ERROR:'))??'';throw new Error(`Read-only destination table-count query failed: ${diagnostic.slice(0,240)}`);}
const targetLines=Buffer.concat(chunks).toString('utf8').trim().split(/\r?\n/);
if(targetLines.shift()!=='read_only|on') throw new Error('Destination count session was not read-only.');
const target=new Map(targetLines.map(line=>[nameFromLine(line),Number(line.slice(line.lastIndexOf('|')+1))]));
const mismatches=[];
for(const line of sourceLines) {
  const name=nameFromLine(line),expected=Number(line.slice(line.lastIndexOf('|')+1));
  if(deferredEmptyPartitions.includes(name.split('|').pop()))continue;
  if(target.get(name)!==expected) mismatches.push({name,expected,actual:target.get(name)??null});
}
process.stdout.write(JSON.stringify({status:mismatches.length?'mismatch':'counts_match',source_snapshot_sha256:manifest.snapshot_sha256,root_tables:rootLines.length,partition_children:partitionLines.length,deferred_empty_partition_children:deferredEmptyPartitions,mismatch_count:mismatches.length,first_mismatches:mismatches.slice(0,20),read_only:true})+'\n');
if(mismatches.length) process.exitCode=2;
