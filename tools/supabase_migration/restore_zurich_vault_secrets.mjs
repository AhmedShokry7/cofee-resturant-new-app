// Restores five Vault values from the encrypted archive alone through the official
// security-definer create_secret API. Plaintext never leaves PostgreSQL or logs.
import fs from 'node:fs';
import {createDecipheriv,createHash,createCipheriv,randomBytes,scryptSync} from 'node:crypto';
import {spawn} from 'node:child_process';
import {createRequire} from 'node:module';
const require=createRequire(import.meta.url),{Client}=require('../../.tmp/pg-bench/node_modules/pg');
const REF='rvmrcmxktkfjaknohopv',SET=String.raw`D:\source-backup-set-20261226-v8`;
if(process.env.APPROVE_ZURICH_REHEARSAL!==REF||process.env.DEST_PROJECT_REF!==REF||process.env.MIGRATION_BACKUP_SET_DIR!==SET||!process.env.MIGRATION_BACKUP_PASSPHRASE||process.env.PGSSLMODE!=='verify-full')throw new Error('Approved Zurich rehearsal and detached recovery material required');
const key=process.env.MIGRATION_BACKUP_PASSPHRASE,manifest=JSON.parse(fs.readFileSync(`${SET}\\database\\manifest.json`));
const entry=manifest.files.find(x=>x.kind==='database'),ciphertext=fs.readFileSync(`${SET}\\database\\${entry.file}`);
if(!manifest.complete||manifest.source_project_ref!=='webzzasosevzymftgszn'||createHash('sha256').update(ciphertext).digest('hex')!==entry.encrypted_sha256)throw new Error('Source archive identity or checksum mismatch');
const dec=createDecipheriv('aes-256-gcm',scryptSync(key,ciphertext.subarray(8,24),32),ciphertext.subarray(24,36));dec.setAuthTag(ciphertext.subarray(-16));const plain=Buffer.concat([dec.update(ciphertext.subarray(36,-16)),dec.final()]);
if(createHash('sha256').update(plain).digest('hex')!==entry.plaintext_sha256)throw new Error('Authenticated archive plaintext mismatch');
const toc=fs.readFileSync('.tmp/supabase-migration/zurich-restore-main.toc','utf8').split(/\r?\n/).map(x=>/^\d+;/.test(x)&&!/^6379;/.test(x)?`; ${x}`:x).join('\n');
fs.writeFileSync('.tmp/supabase-migration/zurich-rehearsal/vault-only.toc',toc,{mode:0o600});
const restore=spawn('.tmp/postgresql-17.12-portable/pgsql/bin/pg_restore.exe',['--data-only','--use-list','.tmp/supabase-migration/zurich-rehearsal/vault-only.toc','--file=-'],{stdio:['pipe','pipe','pipe'],windowsHide:true});
const chunks=[];restore.stdout.on('data',x=>chunks.push(x));restore.stderr.resume();restore.stdin.on('error',()=>{});restore.stdin.end(plain);
if(await new Promise(resolve=>restore.once('close',resolve))!==0)throw new Error('Vault-only archive extraction failed');
const sql=Buffer.concat(chunks).toString('utf8');
const block=sql.match(/COPY vault\.secrets \([^\r\n]+\) FROM stdin;\r?\n[\s\S]*?\r?\n\\\.\r?\n/);
if(!block)throw new Error('Vault COPY block missing');
const rows=block[0].split(/\r?\n/).filter(x=>x.includes('\t')).length;
if(rows!==5)throw new Error('Vault source row coverage mismatch');
const ca=fs.readFileSync(process.env.PGSSLROOTCERT,'utf8'),config={host:process.env.PGHOST,port:5432,user:process.env.PGUSER,password:process.env.PGPASSWORD,database:'postgres',ssl:{ca,rejectUnauthorized:true}};
const check=new Client(config);try{await check.connect();await check.query('BEGIN READ ONLY');const r=await check.query("SELECT (SELECT count(*)::int FROM vault.secrets) AS vault_rows,(SELECT count(*)::int FROM auth.users) AS auth_rows,current_setting('session_replication_role') AS trigger_mode");await check.query('COMMIT');if(r.rows[0].vault_rows!==0||r.rows[0].auth_rows!==2||r.rows[0].trigger_mode!=='origin')throw new Error('Destination Vault is not empty or main restore incomplete')}finally{await check.end().catch(()=>{})}
const copy=block[0].replace(/^COPY vault\.secrets /,'COPY migration_vault_source ');
const decrypt=String.raw`convert_from(vault._crypto_aead_det_decrypt(message => decode(s.secret, 'base64'), additional => convert_to(s.id::text, 'utf8'), key_id => 0::bigint, context => '\x7067736f6469756d'::bytea, nonce => s.nonce), 'utf8')`;
const script=`BEGIN;\nSET LOCAL statement_timeout = '120s';\nCREATE TEMP TABLE migration_vault_source (LIKE vault.secrets INCLUDING ALL) ON COMMIT DROP;\n${copy}\nSELECT 1 / ((SELECT count(*) = 5 FROM migration_vault_source)::int);\nSELECT vault.create_secret(${decrypt},s.name,s.description,s.key_id) FROM migration_vault_source s ORDER BY s.name;\nSELECT 1 / ((SELECT count(*) = 5 FROM migration_vault_source s JOIN vault.decrypted_secrets d ON d.name=s.name AND d.decrypted_secret=${decrypt})::int);\nCOMMIT;\n`;
const psql=spawn('.tmp/postgresql-17.12-portable/pgsql/bin/psql.exe',['-X','-q','-v','ON_ERROR_STOP=1','-w','-h',process.env.PGHOST,'-p','5432','-U',process.env.PGUSER,'-d','postgres'],{env:{...process.env,PGOPTIONS:''},stdio:['pipe','ignore','pipe'],windowsHide:true});
const diagnostics=[];psql.stderr.on('data',x=>diagnostics.push(x));psql.stdin.on('error',()=>{});psql.stdin.end(script);
const code=await new Promise(resolve=>psql.once('close',resolve));
if(code!==0){const salt=randomBytes(16),nonce=randomBytes(12),enc=createCipheriv('aes-256-gcm',scryptSync(key,salt,32),nonce);const message=Buffer.concat(diagnostics);fs.writeFileSync('.tmp/supabase-migration/zurich-rehearsal/vault-failure.enc',Buffer.concat([Buffer.from('NCER0001'),salt,nonce,enc.update(message),enc.final(),enc.getAuthTag()]),{mode:0o600});throw new Error('Vault recovery transaction rolled back; encrypted diagnostic stored')}
const post=new Client(config);try{await post.connect();await post.query('BEGIN READ ONLY');const r=await post.query("SELECT count(*)::int AS n FROM vault.decrypted_secrets WHERE name IN ('assistant_admin_provider_key','assistant_customer_provider_key','assistant_provider_key','email_webhook_secret','push_webhook_secret') AND decrypted_secret IS NOT NULL");await post.query('COMMIT');if(r.rows[0].n!==5)throw new Error('Restored Vault decryption count mismatch');console.log(JSON.stringify({status:'vault_values_recovered_and_decrypted',secrets:5,source_snapshot:manifest.snapshot_sha256,source_ciphertext_preserved:true,source_uuid_preserved:false,source_unchanged:true,plaintext_printed:false}))}finally{await post.end().catch(()=>{})}
