// Confirm whether two restored Vault webhook values exactly match source Edge digests.
import fs from 'node:fs';
import {createHash,createDecipheriv,createCipheriv,randomBytes,scryptSync} from 'node:crypto';
import {createRequire} from 'node:module';
const require=createRequire(import.meta.url),{Client}=require('../../.tmp/pg-bench/node_modules/pg');
const SET=String.raw`D:\source-backup-set-20261226-v8`,REF='rvmrcmxktkfjaknohopv';
if(process.env.MIGRATION_BACKUP_SET_DIR!==SET||process.env.DEST_PROJECT_REF!==REF||!process.env.MIGRATION_BACKUP_PASSPHRASE||process.env.PGSSLMODE!=='verify-full')throw new Error('Verified recovery set and Zurich connection required');
const key=process.env.MIGRATION_BACKUP_PASSPHRASE,manifest=JSON.parse(fs.readFileSync(`${SET}\\configuration\\manifest.json`)),entry=manifest.entries.find(x=>x.name==='edge_secrets_v1'),bytes=fs.readFileSync(`${SET}\\configuration\\${entry.file}`);
const hash=x=>createHash('sha256').update(x).digest('hex');if(hash(bytes)!==entry.encrypted_sha256)throw new Error('Source Edge digest ciphertext mismatch');
const d=createDecipheriv('aes-256-gcm',scryptSync(key,bytes.subarray(8,24),32),bytes.subarray(24,36));d.setAuthTag(bytes.subarray(-16));const plain=Buffer.concat([d.update(bytes.subarray(36,-16)),d.final()]);if(hash(plain)!==entry.plaintext_sha256)throw new Error('Source Edge digest plaintext mismatch');
const remote=JSON.parse(plain.toString('utf8')),c=new Client({host:process.env.PGHOST,port:5432,user:process.env.PGUSER,password:process.env.PGPASSWORD,database:'postgres',ssl:{ca:fs.readFileSync(process.env.PGSSLROOTCERT,'utf8'),rejectUnauthorized:true}});
let rows;try{await c.connect();await c.query('BEGIN READ ONLY');const r=await c.query('SELECT name,decrypted_secret FROM vault.decrypted_secrets');await c.query('COMMIT');rows=r.rows}finally{await c.end().catch(()=>{})}
if(rows.length!==5)throw new Error('Vault secret recovery incomplete');
const matched={};
for(const row of rows)for(const expected of remote){if(expected.name.startsWith('SUPABASE_'))continue;if(hash(row.decrypted_secret)===expected.value.toLowerCase())matched[expected.name]=row.decrypted_secret}
const out='.tmp/supabase-migration/zurich-rehearsal/edge-values-from-vault.enc',salt=randomBytes(16),nonce=randomBytes(12),cipher=createCipheriv('aes-256-gcm',scryptSync(key,salt,32),nonce);fs.writeFileSync(out,Buffer.concat([Buffer.from('NCES0001'),salt,nonce,cipher.update(JSON.stringify(matched)),cipher.final(),cipher.getAuthTag()]),{mode:0o600});
console.log(JSON.stringify({status:'vault_edge_digest_comparison_complete',additional_exact_edge_names:Object.keys(matched),vault_records_checked:rows.length,values_printed:false,source_contacted:false}));
