// Source Vault root key export. Never prints or stores the root key in plaintext.
import { createCipheriv, createDecipheriv, randomBytes, scryptSync } from 'node:crypto';
import { existsSync } from 'node:fs';
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { join, resolve } from 'node:path';

const SOURCE = 'webzzasosevzymftgszn';
const MAGIC = Buffer.from('NCVK0001');
const root = resolve(import.meta.dirname, '../..');
const privateRoot = resolve(root, '.tmp/supabase-migration');
async function main() {
  const [mode, ref] = process.argv.slice(2);
  if (!['capture','verify'].includes(mode) || ref !== SOURCE) throw new Error('Source identity or mode mismatch.');
  const passphrase = process.env.MIGRATION_BACKUP_PASSPHRASE;
  if (!passphrase || passphrase.length < 20) throw new Error('Backup encryption key is unavailable.');
  const directory = resolve(privateRoot, 'vault-backup-20261226');
  if (!directory.startsWith(privateRoot + '\\')) throw new Error('Unsafe backup path.');
  await mkdir(directory, { recursive: true });
  const path = join(directory, 'vault-root.enc');
  if (mode === 'capture') {
    if (existsSync(path)) throw new Error('Encrypted Vault root already exists.');
    const token = process.env.SOURCE_SUPABASE_ACCESS_TOKEN;
    if (!token) throw new Error('Source read token is unavailable.');
    const response = await fetch(`https://api.supabase.com/v1/projects/${SOURCE}/pgsodium`, { headers: { Authorization: `Bearer ${token}` }, signal: AbortSignal.timeout(20000) });
    if (!response.ok) throw new Error(`Vault root read returned HTTP ${response.status}.`);
    const json = await response.json();
    if (typeof json.root_key !== 'string' || !/^[0-9a-fA-F]{64}$/.test(json.root_key)) throw new Error('Vault root response format is unexpected.');
    const salt = randomBytes(16), nonce = randomBytes(12);
    const cipher = createCipheriv('aes-256-gcm', scryptSync(passphrase, salt, 32), nonce);
    const encrypted = Buffer.concat([MAGIC,salt,nonce,cipher.update(Buffer.from(json.root_key,'utf8')),cipher.final(),cipher.getAuthTag()]);
    await writeFile(path, encrypted);
  }
  const bytes = await readFile(path);
  if (bytes.length < 52 || !bytes.subarray(0,8).equals(MAGIC)) throw new Error('Encrypted Vault key format is invalid.');
  const decipher = createDecipheriv('aes-256-gcm',scryptSync(passphrase,bytes.subarray(8,24),32),bytes.subarray(24,36));
  decipher.setAuthTag(bytes.subarray(-16));
  const value = Buffer.concat([decipher.update(bytes.subarray(36,-16)),decipher.final()]).toString('utf8');
  if (!/^[0-9a-fA-F]{64}$/.test(value)) throw new Error('Decrypted Vault root format is invalid.');
  process.stdout.write(JSON.stringify({ status: mode === 'capture' ? 'encrypted_and_verified' : 'verified', source_project_ref: SOURCE, key_printed: false, destination_key_changed: false, portable_key_escrow_verified: false }) + '\n');
}
main().catch(error => { process.stderr.write(`vault_key_backup: ${error.message}\n`); process.exitCode = 1; });
