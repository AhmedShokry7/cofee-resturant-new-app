// Build and verify an offline encrypted recovery set. No source connection is used.
import { createCipheriv, createDecipheriv, createHash, createHmac, randomBytes, scryptSync, timingSafeEqual } from 'node:crypto';
import { spawn } from 'node:child_process';
import { createReadStream, existsSync } from 'node:fs';
import { copyFile, mkdir, readFile, readdir, stat, writeFile } from 'node:fs/promises';
import { join, relative, resolve } from 'node:path';

const SOURCE='webzzasosevzymftgszn';
const root=resolve(import.meta.dirname,'../..');
const privateRoot=resolve(root,'.tmp/supabase-migration');
const key=process.env.MIGRATION_BACKUP_PASSPHRASE;
const target=resolve(process.env.MIGRATION_BACKUP_SET_DIR ?? resolve(process.env.USERPROFILE ?? '', '.supabase-migration-backups/source-backup-set-20261226'));
if (!process.env.USERPROFILE) throw new Error('Recovery profile is unavailable.');
if (!key || key.length<20) throw new Error('Recovery key unavailable.');
const parts={
  database:'database-backup-accepted-20261226',
  storage:'storage-backup-20261226',
  edge:'edge-backup-20261226',
  vault:'vault-backup-20261226',
  configuration:'configuration-backup-20261226',
  edge_secret_escrow:'edge-secret-escrow-deep-20261226',
};
const evidence={inventory:join(privateRoot,'source-inventory/inventory.json'),extensions:join(privateRoot,'source-extensions.json'),extension_relations:join(privateRoot,'extension-table-audit.json')};
const portableEnvelope=resolve(process.env.USERPROFILE ?? '', '.supabase-migration-keys/portable-key.enc');
const MAGIC=Buffer.from('NCIN0001');
async function sha(path) { const hash=createHash('sha256'); for await(const chunk of createReadStream(path)) hash.update(chunk); return hash.digest('hex'); }
function manifestTag(manifest) {
  const content=JSON.stringify({...manifest,manifest_hmac_sha256:undefined});
  return createHmac('sha256',key).update('supabase-recovery-set-v1\n').update(content).digest('hex');
}
async function visit(dir) {
  const found=[];
  for(const item of await readdir(dir,{withFileTypes:true})) {
    const path=join(dir,item.name);
    if(item.isDirectory()) found.push(...await visit(path));
    else if(item.isFile()) found.push(path);
  }
  return found;
}
async function run(script,args) {
  const child=spawn(process.execPath,[join(root,'tools/supabase_migration',script),...args],{env:process.env,stdio:['ignore','ignore','ignore'],windowsHide:true});
  const code=await new Promise(resolveExit=>child.once('close',resolveExit));
  if(code!==0) throw new Error(`${script} offline verification failed.`);
}
function seal(plain) {
  const salt=randomBytes(16),nonce=randomBytes(12);
  const cipher=createCipheriv('aes-256-gcm',scryptSync(key,salt,32),nonce);
  return Buffer.concat([MAGIC,salt,nonce,cipher.update(plain),cipher.final(),cipher.getAuthTag()]);
}
function unseal(encrypted) {
  if(encrypted.length<52) throw new Error('Encrypted member is too short.');
  const cipher=createDecipheriv('aes-256-gcm',scryptSync(key,encrypted.subarray(8,24),32),encrypted.subarray(24,36));
  cipher.setAuthTag(encrypted.subarray(-16));
  return Buffer.concat([cipher.update(encrypted.subarray(36,-16)),cipher.final()]);
}
async function addFile(manifest,path,rel) {
  const destination=join(target,rel);
  await mkdir(resolve(destination,'..'),{recursive:true});
  await copyFile(path,destination);
  manifest.files.push({path:rel.replaceAll('\\','/'),size_bytes:(await stat(destination)).size,sha256:await sha(destination)});
}
async function verify(manifest) {
  if(manifest.source_project_ref!==SOURCE || !manifest.complete || manifest.files.length<50 || !manifest.database_snapshot_sha256) throw new Error('Recovery set manifest is incomplete.');
  if(!/^[a-f0-9]{64}$/.test(manifest.manifest_hmac_sha256??'')||!timingSafeEqual(Buffer.from(manifest.manifest_hmac_sha256,'hex'),Buffer.from(manifestTag(manifest),'hex'))) throw new Error('Recovery set manifest authentication failed.');
  const names=new Set(manifest.files.map(item=>item.path));
  if(names.size!==manifest.files.length) throw new Error('Duplicate recovery set member.');
  for(const required of ['database/manifest.json','database/database.enc','database/roles.enc','database/history.enc','database/pg_net_runtime.enc','database/snapshot_counts.enc','storage/manifest.json.enc','edge/manifest.json','vault/vault-root.enc','configuration/manifest.json','edge_secret_escrow/manifest.json','edge_secret_escrow/matched-values.enc','recovery/portable-key.enc','toolkit/backup_set.mjs','toolkit/portable_key.ps1','documentation/OPERATOR_GUIDE_AR.md','app_config/prepare_flutter_config.ps1']) {
    if(!names.has(required)) throw new Error('Required recovery member missing.');
  }
  for(const entry of manifest.files) {
    if(!entry.path || entry.path.includes('..') || entry.path.startsWith('/')) throw new Error('Unsafe recovery set path.');
    const path=join(target,entry.path);
    if((await stat(path)).size!==entry.size_bytes || await sha(path)!==entry.sha256) throw new Error('Recovery set member checksum mismatch.');
    if(entry.path==='recovery/portable-key.enc') {
      const bytes=await readFile(path);
      if(bytes.length!==84||bytes.subarray(0,8).toString('ascii')!=='NCPK0001') throw new Error('Portable key envelope format mismatch.');
    } else if(entry.path.endsWith('.enc')) unseal(await readFile(path));
  }
  const db=JSON.parse(await readFile(join(target,'database/manifest.json'),'utf8'));
  if(!db.complete||db.source_project_ref!==SOURCE||db.snapshot_sha256!==manifest.database_snapshot_sha256||db.files.length!==5||db.files.some(item=>item.snapshot_sha256!==db.snapshot_sha256)) throw new Error('Database snapshot members disagree.');
  for(const item of db.files) {
    const bytes=await readFile(join(target,'database',item.file));
    if(bytes.length!==item.encrypted_size_bytes||createHash('sha256').update(bytes).digest('hex')!==item.encrypted_sha256) throw new Error('Database inner ciphertext mismatch.');
    const plain=unseal(bytes);
    if(plain.length!==item.plaintext_size_bytes||createHash('sha256').update(plain).digest('hex')!==item.plaintext_sha256) throw new Error('Database inner plaintext mismatch.');
  }
  const storage=JSON.parse(unseal(await readFile(join(target,'storage/manifest.json.enc'))).toString('utf8'));
  if(!storage.complete||storage.source_project_ref!==SOURCE||storage.entries.length!==18) throw new Error('Storage member incomplete.');
  for(const item of storage.entries) {
    const bytes=await readFile(join(target,'storage',item.encrypted_file));
    if(bytes.length!==item.encrypted_size_bytes||createHash('sha256').update(bytes).digest('hex')!==item.encrypted_sha256) throw new Error('Storage inner ciphertext mismatch.');
    const plain=unseal(bytes);
    if(plain.length!==item.size_bytes||createHash('sha256').update(plain).digest('hex')!==item.sha256) throw new Error('Storage inner plaintext mismatch.');
  }
  const edge=JSON.parse(await readFile(join(target,'edge/manifest.json'),'utf8'));
  if(!edge.complete||edge.source_project_ref!==SOURCE||edge.entries.length!==23) throw new Error('Edge member incomplete.');
  for(const item of edge.entries) {
    const bytes=await readFile(join(target,'edge',item.file));
    if(bytes.length!==item.encrypted_size_bytes||createHash('sha256').update(bytes).digest('hex')!==item.encrypted_sha256) throw new Error('Edge inner ciphertext mismatch.');
    const plain=unseal(bytes);
    if(plain.length!==item.size_bytes||createHash('sha256').update(plain).digest('hex')!==item.sha256) throw new Error('Edge inner plaintext mismatch.');
  }
  const escrow=JSON.parse(await readFile(join(target,'edge_secret_escrow/manifest.json'),'utf8'));
  if(!escrow.complete||escrow.source_project_ref!==SOURCE||escrow.matched_custom_secrets!==10||escrow.unmatched_custom_secret_names.length!==17) throw new Error('Edge secret escrow coverage mismatch.');
  for(const name of Object.keys(evidence)) {
    const parsed=JSON.parse(unseal(await readFile(join(target,`evidence/${name}.enc`))).toString('utf8'));
    if(name==='inventory' && parsed.source_project_ref!==SOURCE) throw new Error('Source inventory identity mismatch.');
  }
  process.stdout.write(JSON.stringify({status:'offline_recovery_set_verified',files:manifest.files.length,source_contacted:false,destination_contacted:false,unencrypted_key_in_set:false,portable_key_envelope_in_set:manifest.files.some(item=>item.path==='recovery/portable-key.enc'),full_restoration_verified:false})+'\n');
}
const mode=process.argv[2];
if(!['build','verify'].includes(mode)) throw new Error('Mode must be build or verify.');
if(mode==='build') {
  if (target.startsWith(root+'\\') || target.startsWith(privateRoot+'\\')) throw new Error('Recovery set must be outside Git.');
  if(existsSync(target)) throw new Error('Recovery set target already exists.');
  const db=join(privateRoot,parts.database);
  const inventory=evidence.inventory;
  await run('database_backup.mjs',['--source-ref',SOURCE,'--mode','verify','--output',db]);
  await run('archive_toc.mjs',[db,inventory]);
  await run('archive_data_audit.mjs',[db]);
  await run('storage_export.mjs',['--source-ref',SOURCE,'--inventory',inventory,'--output',join(privateRoot,parts.storage),'--verify']);
  await run('edge_backup.mjs',['--source-ref',SOURCE,'--mode','verify','--inventory',inventory,'--output',join(privateRoot,parts.edge)]);
  await run('vault_key_backup.mjs',['verify',SOURCE]);
  await run('configuration_backup.mjs',['verify',SOURCE]);
  await run('edge_secret_escrow.mjs',['verify','--expanded','--deep']);
  await mkdir(target,{recursive:true});
  const dbManifest=JSON.parse(await readFile(join(db,'manifest.json'),'utf8'));
  const manifest={source_project_ref:SOURCE,complete:false,database_snapshot_sha256:dbManifest.snapshot_sha256,built_at_utc:new Date().toISOString(),files:[]};
  await writeFile(join(target,'manifest.json'),JSON.stringify(manifest,null,2));
  for(const [name,folder] of Object.entries(parts)) {
    const source=join(privateRoot,folder);
    for(const path of await visit(source)) {
      if(path.endsWith('.failure.log')) continue;
      if(path.endsWith('.partial')) throw new Error('Incomplete component in recovery set.');
      await addFile(manifest,path,join(name,relative(source,path)));
    }
  }
  for(const [name,path] of Object.entries(evidence)) {
    const output=join(target,`evidence/${name}.enc`);
    await mkdir(resolve(output,'..'),{recursive:true});
    await writeFile(output,seal(await readFile(path)));
    manifest.files.push({path:`evidence/${name}.enc`,size_bytes:(await stat(output)).size,sha256:await sha(output)});
  }
  if(!existsSync(portableEnvelope)) throw new Error('Portable key envelope is missing.');
  await addFile(manifest,portableEnvelope,'recovery/portable-key.enc');
  for(const path of await visit(join(root,'tools/supabase_migration'))) await addFile(manifest,path,join('toolkit',relative(join(root,'tools/supabase_migration'),path)));
  for(const path of await visit(join(root,'docs/supabase-migration'))) await addFile(manifest,path,join('documentation',relative(join(root,'docs/supabase-migration'),path)));
  await addFile(manifest,join(root,'tools/prepare_flutter_config.ps1'),'app_config/prepare_flutter_config.ps1');
  await addFile(manifest,join(root,'tools/test_prepare_flutter_config.ps1'),'app_config/test_prepare_flutter_config.ps1');
  await addFile(manifest,join(root,'.env.migration.example'),'app_config/.env.migration.example');
  manifest.complete=true;
  manifest.manifest_hmac_sha256=manifestTag(manifest);
  await writeFile(join(target,'manifest.json'),JSON.stringify(manifest,null,2));
  await verify(manifest);
} else {
  await verify(JSON.parse(await readFile(join(target,'manifest.json'),'utf8')));
}
