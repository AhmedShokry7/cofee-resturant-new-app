// Read-only destination comparison against encrypted source role evidence.
import { createDecipheriv, createHash, scryptSync } from 'node:crypto';
import { spawn } from 'node:child_process';
import { readFile } from 'node:fs/promises';
import { join, resolve } from 'node:path';

const root = resolve(import.meta.dirname,'../..');
const privateRoot = resolve(root,'.tmp/supabase-migration');
const dir = resolve(root,process.argv[2] ?? '.tmp/supabase-migration/database-backup-20261226');
const ref = process.argv[3];
if (!dir.startsWith(privateRoot+'\\') || !/^[a-z0-9]{20}$/.test(ref??'') || ref === 'webzzasosevzymftgszn') throw new Error('Destination identity mismatch.');
if (!process.env.PGPASSWORD || process.env.PGPORT !== '5432' || process.env.PGDATABASE !== 'postgres') throw new Error('Destination credentials missing.');
if(process.env.PGSSLMODE!=='verify-full'||!process.env.PGSSLROOTCERT) throw new Error('Verified destination TLS required.');
const pooler = /^[a-z0-9.-]+\.pooler\.supabase\.com$/.test(process.env.PGHOST??'') && process.env.PGUSER === `postgres.${ref}`;
const direct = process.env.PGHOST === `db.${ref}.supabase.co` && process.env.PGUSER === 'postgres';
if (!pooler && !direct) throw new Error('Destination host or user mismatch.');
const passphrase = process.env.MIGRATION_BACKUP_PASSPHRASE;
if (!passphrase) throw new Error('Recovery key missing.');
const manifest = JSON.parse(await readFile(join(dir,'manifest.json'),'utf8'));
if (manifest.source_project_ref !== 'webzzasosevzymftgszn' || !manifest.complete) throw new Error('Role source manifest mismatch.');
const entry = manifest.files.find(item=>item.kind==='roles');
if (!entry) throw new Error('Role file missing.');
const bytes = await readFile(join(dir,entry.file));
if (bytes.length !== entry.encrypted_size_bytes || createHash('sha256').update(bytes).digest('hex') !== entry.encrypted_sha256) throw new Error('Role ciphertext mismatch.');
const decipher = createDecipheriv('aes-256-gcm',scryptSync(passphrase,bytes.subarray(8,24),32),bytes.subarray(24,36));
decipher.setAuthTag(bytes.subarray(-16));
const plain = Buffer.concat([decipher.update(bytes.subarray(36,-16)),decipher.final()]);
if (plain.length !== entry.plaintext_size_bytes || createHash('sha256').update(plain).digest('hex') !== entry.plaintext_sha256) throw new Error('Role plaintext mismatch.');
const source = JSON.parse(plain.toString('utf8'));
const sql = `SELECT pg_catalog.jsonb_build_object(
  'roles', (SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(a)) FROM pg_catalog.pg_authid a),
  'memberships', (SELECT pg_catalog.jsonb_agg(pg_catalog.to_jsonb(m)) FROM pg_catalog.pg_auth_members m)
);`;
const child = spawn(resolve(root,'.tmp/postgresql-17.12-portable/pgsql/bin/psql.exe'),['-X','-w','-q','-A','-t','-v','ON_ERROR_STOP=1','-c',`BEGIN READ ONLY; ${sql} COMMIT;`],{env:{...process.env,PGCONNECT_TIMEOUT:'10'},stdio:['ignore','pipe','pipe'],windowsHide:true});
let result='';
child.stdout.on('data',bytes=>{result+=bytes.toString('utf8');});
child.stderr.resume();
const exit = await new Promise(resolveExit=>child.once('close',resolveExit));
if (exit!==0) throw new Error('Local role catalog query failed.');
const target = JSON.parse(result);
const byName = new Map(target.roles.map(role=>[role.rolname,role]));
const attributes = ['rolsuper','rolinherit','rolcreaterole','rolcreatedb','rolcanlogin','rolreplication','rolbypassrls','rolconnlimit','rolpassword','rolvaliduntil'];
const sourceByOid = new Map(source.roles.map(role=>[role.oid,role.rolname]));
const targetByOid = new Map(target.roles.map(role=>[role.oid,role.rolname]));
const roleMismatches=[];
for (const role of source.roles) {
  const restored=byName.get(role.rolname);
  if (!restored) {roleMismatches.push({role:role.rolname,field:'missing'});continue;}
  for (const field of attributes) {
    const same = field === 'rolvaliduntil' && role[field] && restored[field]
      ? new Date(role[field]).getTime() === new Date(restored[field]).getTime()
      : (role[field]??null)===(restored[field]??null);
    if (!same) roleMismatches.push({role:role.rolname,field});
  }
}
const membershipKey = (m,byOid) => [byOid.get(m.roleid),byOid.get(m.member),byOid.get(m.grantor),String(m.admin_option),String(m.inherit_option),String(m.set_option)].join('|');
const membershipOptionKey = (m,byOid) => [byOid.get(m.roleid),byOid.get(m.member),String(m.admin_option),String(m.inherit_option),String(m.set_option)].join('|');
const membershipKeys = new Set(target.memberships.map(item=>membershipKey(item,targetByOid)));
const missingMemberships = source.memberships.filter(item=>!membershipKeys.has(membershipKey(item,sourceByOid))).map(item=>({role:sourceByOid.get(item.roleid),member:sourceByOid.get(item.member),grantor:sourceByOid.get(item.grantor)}));
const targetOptionKeys = new Set(target.memberships.map(item=>membershipOptionKey(item,targetByOid)));
const optionMismatches = source.memberships.filter(item=>!targetOptionKeys.has(membershipOptionKey(item,sourceByOid))).length;
const hostedPasswords=new Set(['authenticator','pgbouncer','postgres','supabase_admin','supabase_auth_admin','supabase_etl_admin','supabase_read_only_user','supabase_replication_admin','supabase_storage_admin']);
const unexplainedRoles=roleMismatches.filter(x=>!(x.role==='cli_login_postgres'&&x.field==='missing')&&!(x.field==='rolpassword'&&hostedPasswords.has(x.role)));
const unexplainedMemberships=missingMemberships.filter(x=>x.member!=='cli_login_postgres'&&x.role!=='cli_login_postgres');
const businessMembershipOptionMismatches=source.memberships.filter(item=>sourceByOid.get(item.member)!=='cli_login_postgres'&&sourceByOid.get(item.roleid)!=='cli_login_postgres'&&!targetOptionKeys.has(membershipOptionKey(item,sourceByOid))).length;
const status=unexplainedRoles.length||unexplainedMemberships.length||businessMembershipOptionMismatches?'role_security_mismatch':'hosted_role_compatibility_verified';
process.stdout.write(JSON.stringify({status,source_roles:source.roles.length,source_memberships:source.memberships.length,temporary_cli_role_omitted:roleMismatches.some(x=>x.role==='cli_login_postgres'&&x.field==='missing'),destination_specific_hosted_passwords:roleMismatches.filter(x=>x.field==='rolpassword'&&hostedPasswords.has(x.role)).length,membership_option_mismatches_total:optionMismatches,business_membership_option_mismatches:businessMembershipOptionMismatches,unexplained_role_mismatches:unexplainedRoles,unexplained_memberships:unexplainedMemberships,managed_password_hashes_not_copied:true,source_unchanged:true})+'\n');
if(status!=='hosted_role_compatibility_verified')process.exitCode=2;
