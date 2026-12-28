// Restore only application schema ACL entries from the accepted encrypted
// database archive. Managed Supabase schemas are deliberately excluded.
import fs from 'node:fs';
import {createHash,createDecipheriv,scryptSync} from 'node:crypto';
import {spawn} from 'node:child_process';
const REF='rvmrcmxktkfjaknohopv',SET=String.raw`D:\source-backup-set-20261226-v8`;
if(process.env.APPROVE_ZURICH_REHEARSAL!==REF||process.env.DEST_PROJECT_REF!==REF||process.env.MIGRATION_BACKUP_SET_DIR!==SET||!process.env.MIGRATION_BACKUP_PASSPHRASE||process.env.PGSSLMODE!=='verify-full')throw new Error('Approved Zurich rehearsal and detached archive required.');
const names=['ai','ai_eval','catalog','core','engagement','identity','inventory','kitchen','loyalty','marketing','orders','payments','subscriptions'];
const m=JSON.parse(fs.readFileSync(`${SET}\\database\\manifest.json`)),e=m.files.find(x=>x.kind==='database'),b=fs.readFileSync(`${SET}\\database\\${e.file}`),sha=x=>createHash('sha256').update(x).digest('hex');
if(!m.complete||m.source_project_ref!=='webzzasosevzymftgszn'||sha(b)!==e.encrypted_sha256)throw new Error('Accepted database archive mismatch.');
const d=createDecipheriv('aes-256-gcm',scryptSync(process.env.MIGRATION_BACKUP_PASSPHRASE,b.subarray(8,24),32),b.subarray(24,36));d.setAuthTag(b.subarray(-16));const plain=Buffer.concat([d.update(b.subarray(36,-16)),d.final()]);if(sha(plain)!==e.plaintext_sha256)throw new Error('Database plaintext mismatch.');
const sourceToc=fs.readFileSync('.tmp/supabase-migration/zurich-restore-main.toc','utf8').split(/\r?\n/),selected=[];
const toc=sourceToc.map(line=>{if(!/^\d+;/.test(line))return line;const match=line.match(/^\d+;.* ACL - SCHEMA ([^ ]+) postgres$/);if(match&&names.includes(match[1])){selected.push(match[1]);return line}return`; ${line}`}).join('\n');
if(selected.length!==names.length||new Set(selected).size!==names.length)throw new Error('Application schema ACL TOC coverage mismatch.');
const tocPath='.tmp/supabase-migration/zurich-rehearsal/application-schema-acl.toc';fs.writeFileSync(tocPath,toc,{mode:0o600});
const render=spawn('.tmp/postgresql-17.12-portable/pgsql/bin/pg_restore.exe',['--use-list',tocPath,'--file=-'],{stdio:['pipe','pipe','pipe'],windowsHide:true}),chunks=[];render.stdout.on('data',x=>chunks.push(x));render.stderr.resume();render.stdin.on('error',()=>{});render.stdin.end(plain);
if(await new Promise(done=>render.once('close',done))!==0)throw new Error('Application schema ACL render failed.');
const sql=Buffer.concat(chunks).toString('utf8');
const statements=sql.split(/\r?\n/).map(x=>x.trim()).filter(x=>/^(?:GRANT|REVOKE)\s/i.test(x)).map(x=>{if(!x.endsWith(';'))throw new Error('Multiline schema ACL statement requires review.');return x.slice(0,-1)});
if(statements.length<names.length)throw new Error('Insufficient archived ACL statements.');
for(const statement of statements){
  if(!/^(?:GRANT|REVOKE)\s+(?:ALL|USAGE|CREATE)(?:\s*,\s*(?:USAGE|CREATE))?\s+ON\s+SCHEMA\s+(?:"?[a-z_]+"?)\s+(?:TO|FROM)\s+(?:postgres|anon|authenticated|service_role|PUBLIC)(?:\s+WITH\s+GRANT\s+OPTION)?$/i.test(statement))throw new Error('Unreviewed schema ACL statement in archive.');
  const name=statement.match(/\bSCHEMA\s+"?([a-z_]+)"?/i)?.[1];if(!names.includes(name))throw new Error('Managed schema ACL unexpectedly selected.');
}
const script=`BEGIN;\nSET LOCAL statement_timeout='30s';\n${statements.map(x=>x+';').join('\n')}\nCOMMIT;\n`;
const p=spawn('.tmp/postgresql-17.12-portable/pgsql/bin/psql.exe',['-X','-w','-q','-v','ON_ERROR_STOP=1'],{env:{...process.env,PGOPTIONS:''},stdio:['pipe','ignore','pipe'],windowsHide:true}),errors=[];p.stderr.on('data',x=>errors.push(x));p.stdin.on('error',()=>{});p.stdin.end(script);
if(await new Promise(done=>p.once('close',done))!==0){const line=Buffer.concat(errors).toString('utf8').split(/\r?\n/).find(x=>x.includes('ERROR:'))??'';throw new Error(`Schema ACL restore rolled back: ${line.replace(/'[^']*'/g,"'[redacted]'").slice(0,180)}`)}
console.log(JSON.stringify({status:'application_schema_acl_restored',schemas:selected.length,statements:statements.length,managed_schemas_excluded:true,source_unchanged:true,secret_values_printed:false}));
