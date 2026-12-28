// Approved destination-only Vault root-key step. Keys stay encrypted on disk and out of output.
import fs from 'node:fs';
import path from 'node:path';
import {createDecipheriv,createCipheriv,randomBytes,scryptSync,timingSafeEqual} from 'node:crypto';
import {createRequire} from 'node:module';
const require=createRequire(import.meta.url),{Client}=require('../../.tmp/pg-bench/node_modules/pg');
const ref='rvmrcmxktkfjaknohopv',set='D:\\source-backup-set-20261226-v8';
if(process.env.APPROVE_ZURICH_REHEARSAL!==ref||process.env.MIGRATION_BACKUP_SET_DIR!==set)throw new Error('Approved Zurich and detached recovery-set gates missing');
const key=process.env.MIGRATION_BACKUP_PASSPHRASE;
if(!key||key.length<20)throw new Error('Portable recovery key not loaded');
const host=process.env.PGHOST,user=process.env.PGUSER,password=process.env.PGPASSWORD,ca=fs.readFileSync(process.env.PGSSLROOTCERT,'utf8'),token=process.env.DEST_SUPABASE_ACCESS_TOKEN;
if(host!=='aws-1-eu-central-2.pooler.supabase.com'||user!==`postgres.${ref}`||!password||!token||process.env.PGSSLMODE!=='verify-full')throw new Error('Zurich configuration invalid');
const client=new Client({host,port:5432,user,password,database:'postgres',ssl:{ca,rejectUnauthorized:true},connectionTimeoutMillis:8000,query_timeout:8000});
try{await client.connect();await client.query('BEGIN READ ONLY');const r=await client.query("SELECT (SELECT count(*) FROM vault.secrets)::int AS vault_rows, (SELECT count(*) FROM pg_catalog.pg_namespace WHERE nspname IN ('_ops','ai','catalog','core','orders','payments'))::int AS app_schemas");await client.query('COMMIT');if(r.rows[0].vault_rows!==0||r.rows[0].app_schemas!==0)throw new Error('Destination is not empty of encrypted/app data')}finally{await client.end().catch(()=>{})}
const input=fs.readFileSync(path.join(set,'vault','vault-root.enc'));
if(input.subarray(0,8).toString('ascii')!=='NCVK0001')throw new Error('Vault encrypted member invalid');
const dec=createDecipheriv('aes-256-gcm',scryptSync(key,input.subarray(8,24),32),input.subarray(24,36));dec.setAuthTag(input.subarray(-16));const sourceRoot=Buffer.concat([dec.update(input.subarray(36,-16)),dec.final()]).toString('utf8');
if(!/^[0-9a-fA-F]{64}$/.test(sourceRoot))throw new Error('Source root format invalid');
async function readRoot(){const r=await fetch(`https://api.supabase.com/v1/projects/${ref}/pgsodium`,{headers:{Authorization:`Bearer ${token}`},signal:AbortSignal.timeout(20000)});if(!r.ok)throw new Error(`Destination root GET HTTP ${r.status}`);const x=await r.json();if(!/^[0-9a-fA-F]{64}$/.test(x.root_key||''))throw new Error('Destination root response invalid');return x.root_key}
const oldRoot=await readRoot();
const backup='.tmp/supabase-migration/zurich-rehearsal-original-vault-root.enc';
if(fs.existsSync(backup))throw new Error('Original destination root backup already exists; refusing replacement');
const salt=randomBytes(16),nonce=randomBytes(12),enc=createCipheriv('aes-256-gcm',scryptSync(key,salt,32),nonce);
fs.writeFileSync(backup,Buffer.concat([Buffer.from('NCVK0002'),salt,nonce,enc.update(Buffer.from(oldRoot,'utf8')),enc.final(),enc.getAuthTag()]),{mode:0o600});
if(timingSafeEqual(Buffer.from(oldRoot,'hex'),Buffer.from(sourceRoot,'hex'))){console.log(JSON.stringify({status:'vault_root_already_matches',destination_original_key_encrypted:true,secret_values_printed:false}));process.exit(0)}
const response=await fetch(`https://api.supabase.com/v1/projects/${ref}/pgsodium`,{method:'PUT',headers:{Authorization:`Bearer ${token}`,'Content-Type':'application/json'},body:JSON.stringify({root_key:sourceRoot}),signal:AbortSignal.timeout(30000)});
if(!response.ok){console.log(JSON.stringify({status:'vault_root_put_failed',http_status:response.status,destination_original_key_encrypted:true,secret_values_printed:false}));process.exit(2)}
const after=await readRoot();
if(!timingSafeEqual(Buffer.from(after,'hex'),Buffer.from(sourceRoot,'hex')))throw new Error('Destination Vault root read-back mismatch');
console.log(JSON.stringify({status:'vault_root_restored_and_read_back',destination_original_key_encrypted:true,source_contacted:false,secret_values_printed:false}));
