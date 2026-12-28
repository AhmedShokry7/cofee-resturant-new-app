// Match authorized local configuration values against captured source digests.
// Never print candidate values or digests; persist matches only as AES-GCM data.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {createHash, createDecipheriv, createCipheriv, randomBytes, scryptSync} from 'node:crypto';

const SET = String.raw`D:\source-backup-set-20261226-v8`;
const ROOT = path.resolve(import.meta.dirname, '../..');
const KEY = process.env.MIGRATION_BACKUP_PASSPHRASE;
if (process.env.MIGRATION_BACKUP_SET_DIR !== SET || !KEY) throw new Error('Verified detached recovery set required.');
const manifest = JSON.parse(fs.readFileSync(path.join(SET,'configuration','manifest.json')));
const authMode=process.argv.includes('--auth-secrets');
const entry = manifest.entries.find(x=>x.name===(authMode?'auth_v1':'edge_secrets_v1'));
if (!manifest.complete || manifest.source_project_ref!=='webzzasosevzymftgszn' || !entry) throw new Error('Source digest evidence missing.');
const hash = value => createHash('sha256').update(value).digest('hex');
const encrypted = fs.readFileSync(path.join(SET,'configuration',entry.file));
if (hash(encrypted)!==entry.encrypted_sha256 || encrypted.subarray(0,8).toString()!=='NCCF0001') throw new Error('Digest ciphertext mismatch.');
const d = createDecipheriv('aes-256-gcm',scryptSync(KEY,encrypted.subarray(8,24),32),encrypted.subarray(24,36));
d.setAuthTag(encrypted.subarray(-16));
const plain = Buffer.concat([d.update(encrypted.subarray(36,-16)),d.final()]);
if (hash(plain)!==entry.plaintext_sha256) throw new Error('Digest plaintext mismatch.');
const source = JSON.parse(plain.toString('utf8'));
const authNames=['external_google_secret','smtp_pass','hook_send_email_secrets','hook_send_sms_secrets'];
const expected = authMode
  ? new Map(authNames.filter(name=>typeof source[name]==='string'&&source[name]).map(name=>[name,/^[0-9a-f]{64}$/i.test(source[name])?source[name].toLowerCase():hash(source[name])]))
  : new Map(source.filter(x=>!x.name.startsWith('SUPABASE_')).map(x=>[x.name,x.value.toLowerCase()]));
const found = {}, provenance = {};
const excluded = new Set(['.git','node_modules','.dart_tool','build','.pub-cache','pgsql','postgresql-17.12-portable','pg-bench','storage-backup-20261226','edge-backup-20261226','database-backup-accepted-20261226','database-backup-final-20261226','database-backup-complete-20261226','database-backup-consistent-20261226','database-backup-20261226','source-backup-set-20261226-v8','logs','Cache','CachedData']);
const allowed = /(?:^\.env(?:\.|$)|\.(?:env|json|jsonl|txt|yaml|yml|toml|ini|properties|ps1|sh|sql|local|bak)$)/i;
const roots = [ROOT,path.join(os.homedir(),'.supabase-migration-config'),path.join(os.homedir(),'.config'),path.join(os.homedir(),'.codex')];
let files=0,candidates=0,dirs=0;
function add(value,file) {
  if(typeof value!=='string'||!value||value.length>10000) return;
  candidates++;
  const digest=hash(value);
  for(const [name,expectedDigest] of expected) if(digest===expectedDigest&&!found[name]) {found[name]=value;provenance[name]=file;}
}
function collectJson(value,file,depth=0) {
  if(depth>16||value===null)return;
  if(typeof value==='string') {add(value,file);return;}
  if(Array.isArray(value)) {for(const v of value) collectJson(v,file,depth+1);return;}
  if(typeof value==='object') for(const v of Object.values(value)) collectJson(v,file,depth+1);
}
function inspect(file) {
  const stat=fs.statSync(file);
  if(stat.size>1_000_000||stat.size===0) return;
  files++;
  const data=fs.readFileSync(file,'utf8');
  if(data.includes('\0')) return;
  if(/\.(?:json|jsonl)$/i.test(file)) {
    try {collectJson(JSON.parse(data),file);} catch {
      for(const line of data.split(/\r?\n/)) try {collectJson(JSON.parse(line),file);} catch {}
    }
  }
  for(const line of data.split(/\r?\n/)) {
    const match=line.match(/^\s*(?:export\s+|\$env:)?(?:["']?)([A-Z][A-Z0-9_]*)(?:["']?)\s*[:=]\s*(.*?)\s*,?\s*$/);
    if(!match)continue;
    const raw=match[2];
    add(raw,file);
    if(raw.length>=2&&((raw[0]==='"'&&raw.at(-1)==='"')||(raw[0]==="'"&&raw.at(-1)==="'"))) add(raw.slice(1,-1),file);
  }
}
function walk(dir,depth=0) {
  if(depth>10||dirs++>15000||!fs.existsSync(dir)) return;
  let entries;try{entries=fs.readdirSync(dir,{withFileTypes:true});}catch{return;}
  for(const e of entries) {
    if(e.isSymbolicLink())continue;
    const file=path.join(dir,e.name);
    if(e.isDirectory()) {if(!excluded.has(e.name))walk(file,depth+1);}
    else if(e.isFile()&&allowed.test(e.name)) try{inspect(file);}catch{}
  }
}
for(const dir of roots) walk(dir);
const out=path.join(ROOT,'.tmp','supabase-migration','zurich-rehearsal',authMode?'auth-values-from-authorized-files.enc':'edge-values-from-authorized-files.enc');
const salt=randomBytes(16),nonce=randomBytes(12),c=createCipheriv('aes-256-gcm',scryptSync(KEY,salt,32),nonce);
fs.writeFileSync(out,Buffer.concat([Buffer.from('NCES0001'),salt,nonce,c.update(JSON.stringify(found)),c.final(),c.getAuthTag()]),{mode:0o600});
console.log(JSON.stringify({status:authMode?'authorized_auth_digest_search_complete':'authorized_local_digest_search_complete',files,candidates,exact_names:Object.keys(found).sort(),exact_name_sources:Object.fromEntries(Object.entries(provenance).map(([name,file])=>[name,path.relative(ROOT,file)])),values_printed:false}));
