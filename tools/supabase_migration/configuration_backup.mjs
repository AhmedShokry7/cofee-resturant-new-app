// Encrypt source project configuration responses; values never enter logs or Git.
import { createCipheriv, createDecipheriv, createHash, randomBytes, scryptSync } from 'node:crypto';
import { existsSync } from 'node:fs';
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { join, resolve } from 'node:path';

const SOURCE = 'webzzasosevzymftgszn';
const MAGIC = Buffer.from('NCCF0001');
const root = resolve(import.meta.dirname, '../..');
const base = resolve(root, '.tmp/supabase-migration');
const directory = join(base, 'configuration-backup-20261226');
const sources = {
  project_v2: `https://api.supabase.com/v2/projects/${SOURCE}/config`,
  auth_v1: `https://api.supabase.com/v1/projects/${SOURCE}/config/auth`,
  edge_secrets_v1: `https://api.supabase.com/v1/projects/${SOURCE}/secrets`,
};
function digest(bytes) { return createHash('sha256').update(bytes).digest('hex'); }
function decrypt(bytes, passphrase) {
  if (bytes.length < 52 || !bytes.subarray(0,8).equals(MAGIC)) throw new Error('Encrypted configuration format mismatch.');
  const cipher = createDecipheriv('aes-256-gcm', scryptSync(passphrase, bytes.subarray(8,24),32), bytes.subarray(24,36));
  cipher.setAuthTag(bytes.subarray(-16));
  return Buffer.concat([cipher.update(bytes.subarray(36,-16)), cipher.final()]);
}
async function main() {
  const [mode, ref] = process.argv.slice(2);
  if (!['capture','verify','summary'].includes(mode) || ref !== SOURCE) throw new Error('Mode or source identity mismatch.');
  const passphrase = process.env.MIGRATION_BACKUP_PASSPHRASE;
  if (!passphrase || passphrase.length < 20) throw new Error('Recovery key unavailable.');
  await mkdir(directory, { recursive: true });
  const manifestPath = join(directory, 'manifest.json');
  if (mode === 'capture' && existsSync(manifestPath)) throw new Error('Configuration backup already exists.');
  const manifest = mode !== 'capture' ? JSON.parse(await readFile(manifestPath, 'utf8')) : { source_project_ref: SOURCE, complete: false, captured_at_utc: new Date().toISOString(), entries: [] };
  if (manifest.source_project_ref !== SOURCE) throw new Error('Manifest source identity mismatch.');
  const summary = {};
  for (const [name,url] of Object.entries(sources)) {
    const file = `${name}.enc`;
    const path = join(directory,file);
    if (mode === 'capture') {
      if (existsSync(path)) throw new Error('Configuration file already exists.');
      const token = process.env.SOURCE_SUPABASE_ACCESS_TOKEN;
      if (!token) throw new Error('Read token unavailable.');
      const response = await fetch(url, { headers: { Authorization: `Bearer ${token}` }, signal: AbortSignal.timeout(30000) });
      if (!response.ok) throw new Error(`${name} read failed with HTTP ${response.status}.`);
      const plain = Buffer.from(await response.arrayBuffer());
      JSON.parse(plain.toString('utf8'));
      const salt = randomBytes(16), nonce = randomBytes(12);
      const cipher = createCipheriv('aes-256-gcm',scryptSync(passphrase,salt,32),nonce);
      const encrypted = Buffer.concat([MAGIC,salt,nonce,cipher.update(plain),cipher.final(),cipher.getAuthTag()]);
      await writeFile(path,encrypted);
      manifest.entries.push({ name,file,plaintext_size_bytes:plain.length,plaintext_sha256:digest(plain),encrypted_size_bytes:encrypted.length,encrypted_sha256:digest(encrypted) });
      await writeFile(manifestPath,JSON.stringify(manifest,null,2));
    }
    const entry = manifest.entries.find(item => item.name === name && item.file === file);
    if (!entry) throw new Error(`${name} missing from manifest.`);
    const encrypted = await readFile(path);
    if (encrypted.length !== entry.encrypted_size_bytes || digest(encrypted) !== entry.encrypted_sha256) throw new Error(`${name} ciphertext mismatch.`);
    const plain = decrypt(encrypted,passphrase);
    if (plain.length !== entry.plaintext_size_bytes || digest(plain) !== entry.plaintext_sha256) throw new Error(`${name} plaintext mismatch.`);
    const parsed = JSON.parse(plain.toString('utf8'));
    if (mode === 'summary') {
      if (name === 'edge_secrets_v1') {
        const classes = Array.isArray(parsed) ? parsed.map(item => typeof item.value !== 'string' ? 'not_string' : /^[a-f0-9]{64}$/i.test(item.value) ? 'hex_digest_shape' : /^\*+$/.test(item.value) ? 'masked' : item.value.length === 0 ? 'empty' : 'other_string') : [];
        summary.edge_secrets = { records: Array.isArray(parsed) ? parsed.length : null, field_names: Array.isArray(parsed) ? [...new Set(parsed.flatMap(item => Object.keys(item)))].sort() : Object.keys(parsed).sort(), value_format_counts: Object.fromEntries([...new Set(classes)].map(label => [label, classes.filter(item => item === label).length])) };
      }
      else summary[name] = { field_count: Object.keys(parsed).length, sections: name === 'project_v2' && parsed.data?.attributes ? Object.keys(parsed.data.attributes).sort() : undefined };
    }
  }
  if (mode === 'capture') { manifest.complete = true; await writeFile(manifestPath,JSON.stringify(manifest,null,2)); }
  if (!manifest.complete || manifest.entries.length !== Object.keys(sources).length) throw new Error('Configuration backup incomplete.');
  process.stdout.write(JSON.stringify({ status: 'verified', source_project_ref: SOURCE, responses: manifest.entries.length, encrypted: true, source_requests_only: true, secret_values_recoverable: 'unverified', ...(mode === 'summary' ? { summary } : {}) })+'\n');
}
main().catch(error => { process.stderr.write(`configuration_backup: ${error.message}\n`); process.exitCode = 1; });
