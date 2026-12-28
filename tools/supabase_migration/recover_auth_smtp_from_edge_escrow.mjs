// Match archived Auth SMTP secret against verified Edge escrow without logging values.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {createHash,createDecipheriv,createCipheriv,randomBytes,scryptSync} from 'node:crypto';
const SET='D:/source-backup-set-20261226-v8',key=process.env.MIGRATION_BACKUP_PASSPHRASE;
if(process.env.MIGRATION_BACKUP_SET_DIR!==String.raw`D:\source-backup-set-20261226-v8`||!key)throw new Error('Detached recovery set and key required');
const hash=x=>createHash('sha256').update(x).digest('hex');
function unseal(b,magic){if(b.subarray(0,8).toString()!==magic)throw new Error('Encrypted evidence format mismatch');const d=createDecipheriv('aes-256-gcm',scryptSync(key,b.subarray(8,24),32),b.subarray(24,36));d.setAuthTag(b.subarray(-16));return Buffer.concat([d.update(b.subarray(36,-16)),d.final()])}
const m=JSON.parse(fs.readFileSync(`${SET}/configuration/manifest.json`)),e=m.entries.find(x=>x.name==='auth_v1'),b=fs.readFileSync(`${SET}/configuration/${e.file}`);
if(!m.complete||m.source_project_ref!=='webzzasosevzymftgszn'||hash(b)!==e.encrypted_sha256)throw new Error('Auth archive mismatch');
const plain=unseal(b,'NCCF0001');if(hash(plain)!==e.plaintext_sha256)throw new Error('Auth plaintext mismatch');const auth=JSON.parse(plain.toString('utf8'));
const items=[`${SET}/edge_secret_escrow/matched-values.enc`,...['edge-values-from-config.enc','edge-values-from-vault.enc','edge-values-from-authorized-files.enc','edge-values-from-code-literals.enc'].map(x=>`.tmp/supabase-migration/zurich-rehearsal/${x}`)];
const values={};for(const file of items)Object.assign(values,JSON.parse(unseal(fs.readFileSync(file),'NCES0001').toString('utf8')));
const targets=['smtp_pass','external_google_secret'];const found={};const matches=[];
for(const name of targets){const captured=auth[name];if(typeof captured!=='string'||!captured)continue;for(const [edgeName,value] of Object.entries(values)){if(value===captured||hash(value)===captured.toLowerCase()){found[name]=value;matches.push({auth_field:name,edge_field:edgeName,comparison:value===captured?'exact':'sha256'});break}}}
const out=path.join(os.homedir(),'.supabase-migration-config','auth-secret-edge-matches.enc');
const salt=randomBytes(16),nonce=randomBytes(12),c=createCipheriv('aes-256-gcm',scryptSync(key,salt,32),nonce);
fs.writeFileSync(out,Buffer.concat([Buffer.from('NCAU0001'),salt,nonce,c.update(JSON.stringify(found)),c.final(),c.getAuthTag()]),{mode:0o600});
const provider=typeof auth.smtp_host==='string'&&/resend/i.test(auth.smtp_host)?'resend':typeof auth.smtp_host==='string'&&/brevo|sendinblue/i.test(auth.smtp_host)?'brevo':'other';
console.log(JSON.stringify({status:'auth_to_edge_credential_match_complete',smtp_provider:provider,matches,values_printed:false}));
