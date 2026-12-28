// Stage encrypted recovery components from a detached set, without source access.
import { createDecipheriv, scryptSync } from 'node:crypto';
import { spawn } from 'node:child_process';
import { existsSync } from 'node:fs';
import { copyFile, mkdir, readFile, writeFile } from 'node:fs/promises';
import { join, resolve } from 'node:path';

const set=resolve(process.env.MIGRATION_BACKUP_SET_DIR??'');
const stage=resolve(process.argv[2]??'');
const key=process.env.MIGRATION_BACKUP_PASSPHRASE;
if(!process.env.MIGRATION_BACKUP_SET_DIR||!process.argv[2]||!key||key.length<20) throw new Error('Recovery set, private stage and key are required.');
if(existsSync(stage)||stage===set||stage.startsWith(set+'\\')) throw new Error('Recovery stage already exists or overlaps the backup set.');
if(!stage.includes('\\.tmp\\supabase-migration\\')) throw new Error('Stage must be a fresh private .tmp/supabase-migration child.');
const child=spawn(process.execPath,[join(set,'toolkit/backup_set.mjs'),'verify'],{env:process.env,stdio:'ignore',windowsHide:true});
if(await new Promise(done=>child.once('close',done))!==0) throw new Error('Detached recovery set verification failed.');
const manifest=JSON.parse(await readFile(join(set,'manifest.json'),'utf8'));
function unseal(bytes) {
  const cipher=createDecipheriv('aes-256-gcm',scryptSync(key,bytes.subarray(8,24),32),bytes.subarray(24,36));
  cipher.setAuthTag(bytes.subarray(-16));
  return Buffer.concat([cipher.update(bytes.subarray(36,-16)),cipher.final()]);
}
await mkdir(stage,{recursive:true});
await writeFile(join(stage,'stage-manifest.json'),JSON.stringify({complete:false,source_recovery_set:set,source_snapshot_sha256:manifest.database_snapshot_sha256}));
for(const entry of manifest.files) {
  if(!/^(database|storage|edge|vault|configuration|edge_secret_escrow)\//.test(entry.path)) continue;
  const target=join(stage,entry.path);
  await mkdir(resolve(target,'..'),{recursive:true});
  await copyFile(join(set,entry.path),target);
}
const evidence={inventory:'source-inventory/inventory.json',extensions:'source-extensions.json',extension_relations:'extension-table-audit.json'};
for(const [name,path] of Object.entries(evidence)) {
  const target=join(stage,path);
  await mkdir(resolve(target,'..'),{recursive:true});
  await writeFile(target,unseal(await readFile(join(set,`evidence/${name}.enc`))));
}
await writeFile(join(stage,'stage-manifest.json'),JSON.stringify({complete:true,source_recovery_set:set,source_snapshot_sha256:manifest.database_snapshot_sha256}));
process.stdout.write(JSON.stringify({status:'encrypted_recovery_components_staged',snapshot_sha256:manifest.database_snapshot_sha256,source_contacted:false,destination_contacted:false,restoration_verified:false})+'\n');
