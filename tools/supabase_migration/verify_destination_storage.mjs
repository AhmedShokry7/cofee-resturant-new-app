// Read-only, byte-for-byte Storage comparison against the encrypted source manifest.
import { createDecipheriv, createHash } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { resolve } from 'node:path';

const source='webzzasosevzymftgszn';
const ref=process.argv[2];
const manifestPath=resolve(process.argv[3]??'.tmp/supabase-migration/storage-backup-20261226/manifest.json.enc');
const url=process.env.DEST_SUPABASE_URL;
const credential=process.env.DEST_SERVICE_ROLE_KEY;
const backupKey=process.env.MIGRATION_BACKUP_PASSPHRASE;
if(!/^[a-z0-9]{20}$/.test(ref??'')||ref===source||url!==`https://${ref}.supabase.co`)
  throw new Error('Destination identity or URL mismatch.');
if(!credential||!backupKey) throw new Error('Destination or backup credential missing.');
const encrypted=await readFile(manifestPath);
if(encrypted.length<52||encrypted.subarray(0,8).toString('ascii')!=='NCMM0001') throw new Error('Storage manifest format mismatch.');
const {scryptSync}=await import('node:crypto');
const decipher=createDecipheriv('aes-256-gcm',scryptSync(backupKey,encrypted.subarray(8,24),32),encrypted.subarray(24,36));
decipher.setAuthTag(encrypted.subarray(-16));
const manifest=JSON.parse(Buffer.concat([decipher.update(encrypted.subarray(36,-16)),decipher.final()]).toString('utf8'));
if(!manifest.complete||manifest.source_project_ref!==source||!Array.isArray(manifest.entries)||manifest.entries.length!==18)
  throw new Error('Source Storage manifest incomplete.');
const seen=new Set();let bytes=0;
for(const entry of manifest.entries) {
  const identity=`${entry.bucket_id}\0${entry.path}`;
  if(seen.has(identity)||!entry.bucket_id||!entry.path||!/^[a-f0-9]{64}$/.test(entry.sha256)) throw new Error('Invalid Storage source entry.');
  seen.add(identity);
  const endpoint=`${url}/storage/v1/object/authenticated/${encodeURIComponent(entry.bucket_id)}/${entry.path.split('/').map(encodeURIComponent).join('/')}`;
  let response;
  const headers={apikey:credential};
  if(!credential.startsWith('sb_secret_')) headers.Authorization=`Bearer ${credential}`;
  try {response=await fetch(endpoint,{headers,signal:AbortSignal.timeout(30000)});}
  catch {throw new Error('Destination Storage read failed.');}
  if(!response.ok) throw new Error(`Destination Storage object unavailable (HTTP ${response.status}).`);
  const sha=createHash('sha256');let size=0;
  for await(const chunk of response.body) {sha.update(chunk);size+=chunk.length;}
  if(size!==entry.size_bytes||sha.digest('hex')!==entry.sha256) throw new Error('Destination Storage byte parity mismatch.');
  bytes+=size;
}
process.stdout.write(JSON.stringify({status:'destination_storage_bytes_match',objects:seen.size,bytes,read_only:true,source_contacted:false})+'\n');
