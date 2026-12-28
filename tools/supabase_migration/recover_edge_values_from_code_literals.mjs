// Match source Edge digests to literals already present in authorized code.
import fs from 'node:fs';import path from 'node:path';
import {createHash,createDecipheriv,createCipheriv,randomBytes,scryptSync} from 'node:crypto';
const SET=String.raw`D:\source-backup-set-20261226-v8`,key=process.env.MIGRATION_BACKUP_PASSPHRASE;
if(process.env.MIGRATION_BACKUP_SET_DIR!==SET||!key)throw new Error('Detached recovery set required.');
const m=JSON.parse(fs.readFileSync(`${SET}\\configuration\\manifest.json`)),e=m.entries.find(x=>x.name==='edge_secrets_v1'),b=fs.readFileSync(`${SET}\\configuration\\${e.file}`),hash=x=>createHash('sha256').update(x).digest('hex');
if(!m.complete||hash(b)!==e.encrypted_sha256)throw new Error('Source evidence mismatch');
const d=createDecipheriv('aes-256-gcm',scryptSync(key,b.subarray(8,24),32),b.subarray(24,36));d.setAuthTag(b.subarray(-16));const remote=JSON.parse(Buffer.concat([d.update(b.subarray(36,-16)),d.final()]).toString('utf8'));
const wanted=new Map(remote.filter(x=>!x.name.startsWith('SUPABASE_')).map(x=>[x.name,x.value.toLowerCase()]));
const found={},files=['supabase','lib','app/admin_app/lib','tools'];let scanned=0,candidates=0;
function walk(dir){if(!fs.existsSync(dir))return;for(const entry of fs.readdirSync(dir,{withFileTypes:true})){if(['node_modules','build','.dart_tool'].includes(entry.name))continue;const file=path.join(dir,entry.name);if(entry.isDirectory())walk(file);else if(entry.isFile()&&/\.(?:ts|js|mjs|dart|sql|toml|ps1)$/.test(entry.name)){const st=fs.statSync(file);if(st.size>1_000_000)continue;scanned++;const text=fs.readFileSync(file,'utf8');for(const x of text.matchAll(/(['"])([^\r\n]{1,250}?)\1/g)){const value=x[2];candidates++;const h=hash(value);for(const [name,digest] of wanted)if(h===digest)found[name]=value}}}}
for(const dir of files)walk(dir);
const out='.tmp/supabase-migration/zurich-rehearsal/edge-values-from-code-literals.enc',salt=randomBytes(16),nonce=randomBytes(12),c=createCipheriv('aes-256-gcm',scryptSync(key,salt,32),nonce);fs.writeFileSync(out,Buffer.concat([Buffer.from('NCES0001'),salt,nonce,c.update(JSON.stringify(found)),c.final(),c.getAuthTag()]),{mode:0o600});
console.log(JSON.stringify({status:'authorized_code_literal_digest_search_complete',files:scanned,candidates,exact_names:Object.keys(found).sort(),values_printed:false}));
