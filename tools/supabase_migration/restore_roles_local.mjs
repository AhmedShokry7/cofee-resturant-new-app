// Rehearsal only: restore captured role catalog into the fixed loopback cluster.
import { createDecipheriv, createHash, scryptSync } from 'node:crypto';
import { spawn } from 'node:child_process';
import { readFile } from 'node:fs/promises';
import { join, resolve } from 'node:path';

const SOURCE = 'webzzasosevzymftgszn';
const root = resolve(import.meta.dirname, '../..');
const privateRoot = resolve(root,'.tmp/supabase-migration');
const directory = resolve(root,process.argv[2] ?? '.tmp/supabase-migration/database-backup-20261226');
const dryRun = process.argv.includes('--dry-run');
if (!directory.startsWith(privateRoot + '\\')) throw new Error('Role archive path must be private.');
if (process.env.LOCAL_RESTORE_HOST !== '127.0.0.1' || !['55432','55433'].includes(process.env.LOCAL_RESTORE_PORT)) throw new Error('Role restore target is not an isolated loopback fixture.');
const port = process.env.LOCAL_RESTORE_PORT;
const operator = port === '55433' ? 'supabase_admin' : 'postgres';
const passphrase = process.env.MIGRATION_BACKUP_PASSPHRASE;
if (!passphrase) throw new Error('Backup key is unavailable.');
const manifest = JSON.parse(await readFile(join(directory,'manifest.json'),'utf8'));
if (manifest.source_project_ref !== SOURCE || !manifest.complete) throw new Error('Role manifest identity mismatch.');
const entry = manifest.files.find(file => file.kind === 'roles');
if (!entry) throw new Error('Role archive is missing.');
const bytes = await readFile(join(directory,entry.file));
if (bytes.length !== entry.encrypted_size_bytes || createHash('sha256').update(bytes).digest('hex') !== entry.encrypted_sha256) throw new Error('Encrypted role archive mismatch.');
const decipher = createDecipheriv('aes-256-gcm',scryptSync(passphrase,bytes.subarray(8,24),32),bytes.subarray(24,36));
decipher.setAuthTag(bytes.subarray(-16));
const plain = Buffer.concat([decipher.update(bytes.subarray(36,-16)),decipher.final()]);
if (plain.length !== entry.plaintext_size_bytes || createHash('sha256').update(plain).digest('hex') !== entry.plaintext_sha256) throw new Error('Decrypted role archive mismatch.');
const roles = JSON.parse(plain.toString('utf8'));
if (!Array.isArray(roles.roles) || !Array.isArray(roles.memberships)) throw new Error('Role archive structure is invalid.');
const bin = resolve(root,'.tmp/postgresql-17.12-portable/pgsql/bin/psql.exe');
const args = ['-X','-w','-q','-A','-t','-v','ON_ERROR_STOP=1','-h','127.0.0.1','-p',port,'-U',operator,'-d','postgres'];
async function run(sql) {
  const child = spawn(bin,args,{env:{...process.env,PGHOST:'127.0.0.1',PGPORT:port,PGUSER:operator,PGDATABASE:'postgres',PGSSLMODE:'disable'},stdio:['pipe','pipe','pipe'],windowsHide:true});
  let stdout='',stderr='';
  child.stdout.on('data', chunk => { stdout += chunk.toString('utf8'); });
  child.stderr.on('data', chunk => { stderr += chunk.toString('utf8'); });
  child.stdin.end(sql);
  const code = await new Promise(resolveExit => child.once('close',resolveExit));
  return {code,stdout,stderr};
}
const current = await run('SELECT rolname FROM pg_catalog.pg_roles ORDER BY rolname;\n');
if (current.code !== 0) throw new Error('Local role catalog is unavailable.');
const existing = new Set(current.stdout.split(/\r?\n/).filter(Boolean));
const byOid = new Map(roles.roles.map(role => [role.oid,role.rolname]));
const ident = name => '"' + String(name).replaceAll('"','""') + '"';
const literal = value => "'" + String(value).replaceAll("'","''") + "'";
const flag = (yes,positive,negative) => yes ? positive : negative;
const sql = ['BEGIN;'];
let created = 0,granted = 0;
for (const role of roles.roles) {
  if (existing.has(role.rolname)) {
    if (port === '55433' && role.rolname === 'supabase_admin') sql.push(`ALTER ROLE ${ident(role.rolname)} ${role.rolpassword ? `PASSWORD ${literal(role.rolpassword)}` : 'PASSWORD NULL'};`);
    continue;
  }
  const attributes = [
    flag(role.rolsuper,'SUPERUSER','NOSUPERUSER'), flag(role.rolinherit,'INHERIT','NOINHERIT'),
    flag(role.rolcreaterole,'CREATEROLE','NOCREATEROLE'), flag(role.rolcreatedb,'CREATEDB','NOCREATEDB'),
    flag(role.rolcanlogin,'LOGIN','NOLOGIN'), flag(role.rolreplication,'REPLICATION','NOREPLICATION'),
    flag(role.rolbypassrls,'BYPASSRLS','NOBYPASSRLS'), `CONNECTION LIMIT ${Number(role.rolconnlimit)}`,
    role.rolpassword ? `PASSWORD ${literal(role.rolpassword)}` : 'PASSWORD NULL',
    role.rolvaliduntil ? `VALID UNTIL ${literal(role.rolvaliduntil)}` : ''
  ];
  sql.push(`CREATE ROLE ${ident(role.rolname)} WITH ${attributes.filter(Boolean).join(' ')};`);
  created++;
}
for (const member of roles.memberships) {
  const parent = byOid.get(member.roleid), child = byOid.get(member.member);
  if (!parent || !child) throw new Error('Role membership references an unknown role.');
  sql.push(`GRANT ${ident(parent)} TO ${ident(child)} WITH ADMIN ${member.admin_option ? 'TRUE' : 'FALSE'}, INHERIT ${member.inherit_option ? 'TRUE' : 'FALSE'}, SET ${member.set_option ? 'TRUE' : 'FALSE'};`);
  granted++;
}
sql.push('COMMIT;');
if (dryRun) { process.stdout.write(JSON.stringify({status:'dry_run',roles_to_create:created,memberships_to_grant:granted,sql_printed:false})+'\n'); process.exit(0); }
const outcome = await run(sql.join('\n'));
const blocker = outcome.code === 0 ? null : /admin option|permission denied|must be member|must have/i.test(outcome.stderr) ? 'grant_permission' : /role .*already exists/i.test(outcome.stderr) ? 'existing_role' : 'other_role_restore_error';
process.stdout.write(JSON.stringify({status:outcome.code === 0 ? 'restored_to_local_fixture' : 'failed',roles_created:created,memberships_attempted:granted,blocker,sql_printed:false})+'\n');
process.exitCode = outcome.code ?? 1;
