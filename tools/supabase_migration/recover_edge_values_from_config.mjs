// Compare encrypted project/Auth configuration to Edge digest evidence in memory.
// Only exact matches are re-escrowed; no value or digest is printed.
import fs from 'node:fs';
import {createHash,createDecipheriv,createCipheriv,randomBytes,scryptSync} from 'node:crypto';
const SET=String.raw`D:\source-backup-set-20261226-v8`;
if(process.env.MIGRATION_BACKUP_SET_DIR!==SET||!process.env.MIGRATION_BACKUP_PASSPHRASE)throw new Error('Detached recovery set and key required');
const key=process.env.MIGRATION_BACKUP_PASSPHRASE,manifest=JSON.parse(fs.readFileSync(`${SET}\\configuration\\manifest.json`));
if(!manifest.complete||manifest.source_project_ref!=='webzzasosevzymftgszn')throw new Error('Configuration manifest mismatch');
const hash=x=>createHash('sha256').update(x).digest('hex');
function unseal(bytes){if(bytes.subarray(0,8).toString('ascii')!=='NCCF0001')throw new Error('Encrypted configuration format mismatch');const d=createDecipheriv('aes-256-gcm',scryptSync(key,bytes.subarray(8,24),32),bytes.subarray(24,36));d.setAuthTag(bytes.subarray(-16));return Buffer.concat([d.update(bytes.subarray(36,-16)),d.final()])}
function member(name){const e=manifest.entries.find(x=>x.name===name),bytes=fs.readFileSync(`${SET}\\configuration\\${e.file}`);if(hash(bytes)!==e.encrypted_sha256)throw new Error('Configuration ciphertext checksum mismatch');const plain=unseal(bytes);if(hash(plain)!==e.plaintext_sha256)throw new Error('Configuration plaintext checksum mismatch');return JSON.parse(plain.toString('utf8'))}
const remote=member('edge_secrets_v1'),candidates=[];
function collect(value){if(value===null||value===undefined)return;if(typeof value==='string'||typeof value==='number'||typeof value==='boolean'){candidates.push(String(value));return}if(Array.isArray(value)){for(const x of value)collect(x);return}if(typeof value==='object')for(const x of Object.values(value))collect(x)}
collect(member('auth_v1'));collect(member('project_v2'));
// Auth hook values may be encoded as "v1,<secret>" while an Edge setting
// stores only the signing secret. Accept a derived candidate only when its
// digest exactly matches the captured source Edge digest.
const auth=member('auth_v1');
for(const [name,value] of Object.entries(auth)){
  if(!/^hook_.*_secrets$/.test(name)||typeof value!=='string')continue;
  for(const item of value.split(/[\n;]/)){
    const comma=item.indexOf(',');
    if(comma>0&&/^v\d+$/i.test(item.slice(0,comma).trim()))candidates.push(item.slice(comma+1).trim());
    const colon=item.indexOf(':');
    if(colon>0&&/^v\d+$/i.test(item.slice(0,colon).trim()))candidates.push(item.slice(colon+1).trim());
  }
}
const recovered={};for(const item of remote){if(item.name.startsWith('SUPABASE_'))continue;const found=candidates.find(x=>hash(x)===item.value.toLowerCase());if(found!==undefined)recovered[item.name]=found}
const out='.tmp/supabase-migration/zurich-rehearsal/edge-values-from-config.enc',plain=Buffer.from(JSON.stringify(recovered));const salt=randomBytes(16),nonce=randomBytes(12),c=createCipheriv('aes-256-gcm',scryptSync(key,salt,32),nonce);fs.writeFileSync(out,Buffer.concat([Buffer.from('NCES0001'),salt,nonce,c.update(plain),c.final(),c.getAuthTag()]),{mode:0o600});
console.log(JSON.stringify({status:'authorized_config_digest_comparison_complete',candidate_values_checked:candidates.length,additional_exact_edge_names:Object.keys(recovered),values_printed:false,source_contacted:false,destination_contacted:false}));
