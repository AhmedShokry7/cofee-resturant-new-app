// Encrypt deployed Edge Function bodies without writing plaintext bundles.
import { createCipheriv, createDecipheriv, createHash, randomBytes, scryptSync } from 'node:crypto';
import { existsSync } from 'node:fs';
import { mkdir, readFile, stat, writeFile } from 'node:fs/promises';
import { join, resolve } from 'node:path';

const SOURCE = 'webzzasosevzymftgszn';
const MAGIC = Buffer.from('NCEF0001');
const root = resolve(import.meta.dirname, '../..');
const privateRoot = resolve(root, '.tmp/supabase-migration');
function parse(argv) {
  const option = {};
  for (let i = 0; i < argv.length; i++) {
    if (!['--mode','--source-ref','--inventory','--output'].includes(argv[i]) || !argv[i + 1]) throw new Error('Invalid arguments.');
    option[argv[i]] = argv[++i];
  }
  if (option['--source-ref'] !== SOURCE || !['capture','verify'].includes(option['--mode'])) throw new Error('Source identity or mode mismatch.');
  option['--inventory'] ??= '.tmp/supabase-migration/source-inventory/inventory.json';
  option['--output'] ??= '.tmp/supabase-migration/edge-backup';
  for (const name of ['--inventory','--output']) {
    option[name] = resolve(root, option[name]);
    if (!option[name].startsWith(privateRoot + '\\')) throw new Error('Edge evidence must stay in the private migration directory.');
  }
  return option;
}
function sha(bytes) { return createHash('sha256').update(bytes).digest('hex'); }
function encrypt(bytes, passphrase) {
  const salt = randomBytes(16), nonce = randomBytes(12);
  const cipher = createCipheriv('aes-256-gcm', scryptSync(passphrase, salt, 32), nonce);
  return Buffer.concat([MAGIC,salt,nonce,cipher.update(bytes),cipher.final(),cipher.getAuthTag()]);
}
function decrypt(bytes, passphrase) {
  if (bytes.length < 52 || !bytes.subarray(0,8).equals(MAGIC)) throw new Error('Invalid encrypted function body.');
  const decipher = createDecipheriv('aes-256-gcm', scryptSync(passphrase, bytes.subarray(8,24), 32), bytes.subarray(24,36));
  decipher.setAuthTag(bytes.subarray(-16));
  return Buffer.concat([decipher.update(bytes.subarray(36,-16)),decipher.final()]);
}
async function readBody(slug, token) {
  const url = `https://api.supabase.com/v1/projects/${SOURCE}/functions/${encodeURIComponent(slug)}/body`;
  for (let attempt = 1; attempt <= 3; attempt++) {
    try {
      const response = await fetch(url, { headers: { Authorization: `Bearer ${token}` }, signal: AbortSignal.timeout(30000) });
      if (response.ok) return Buffer.from(await response.arrayBuffer());
      if (response.status !== 429 && response.status < 500) throw new Error(`Function body returned HTTP ${response.status}.`);
    } catch (error) { if (attempt === 3) throw new Error(`Function body read failed (${error.name}).`); }
    await new Promise(done => setTimeout(done, 1000 * attempt));
  }
  throw new Error('Function body read failed.');
}
async function main() {
  const opt = parse(process.argv.slice(2));
  const passphrase = process.env.MIGRATION_BACKUP_PASSPHRASE;
  if (!passphrase || passphrase.length < 20) throw new Error('Backup encryption key is unavailable.');
  if (opt['--mode'] === 'capture' && !process.env.SOURCE_SUPABASE_ACCESS_TOKEN) throw new Error('Source read token is unavailable.');
  const inventory = JSON.parse(await readFile(opt['--inventory'],'utf8'));
  if (inventory.source_project_ref !== SOURCE || !Array.isArray(inventory.sections?.edge_functions) || inventory.gaps.some(g => g.startsWith('Edge Function list unavailable'))) throw new Error('Deployed function inventory is incomplete.');
  const functions = inventory.sections.edge_functions;
  await mkdir(opt['--output'], { recursive: true });
  const manifestPath = join(opt['--output'], 'manifest.json');
  const manifest = existsSync(manifestPath) ? JSON.parse(await readFile(manifestPath,'utf8')) : { source_project_ref: SOURCE, complete: false, entries: [] };
  if (manifest.source_project_ref !== SOURCE) throw new Error('Edge manifest source identity mismatch.');
  for (const fn of functions) {
    const slug = fn.slug;
    if (!/^[a-z0-9-]+$/.test(slug)) throw new Error('Unsafe function slug.');
    const file = `${slug}.enc`;
    const path = join(opt['--output'], file);
    let entry = manifest.entries.find(item => item.slug === slug);
    if (!entry && opt['--mode'] === 'verify') throw new Error('Missing function body in manifest.');
    if (entry) {
      const ciphertext = await readFile(path);
      if (ciphertext.length !== entry.encrypted_size_bytes || sha(ciphertext) !== entry.encrypted_sha256) throw new Error('Encrypted function body mismatch.');
      const body = decrypt(ciphertext, passphrase);
      if (body.length !== entry.size_bytes || sha(body) !== entry.sha256) throw new Error('Function body checksum mismatch.');
      continue;
    }
    const body = await readBody(slug, process.env.SOURCE_SUPABASE_ACCESS_TOKEN);
    const ciphertext = encrypt(body, passphrase);
    await writeFile(path, ciphertext);
    entry = { slug, deployed_version: fn.version, source_sha256_reported: fn.source_sha256 ?? null, verify_jwt: fn.verify_jwt, file, size_bytes: body.length, sha256: sha(body), encrypted_size_bytes: ciphertext.length, encrypted_sha256: sha(ciphertext) };
    manifest.entries.push(entry);
    await writeFile(manifestPath, JSON.stringify(manifest,null,2));
  }
  if (manifest.entries.length !== functions.length || manifest.entries.some(entry => !functions.some(fn => fn.slug === entry.slug))) throw new Error('Unexpected or missing deployed functions.');
  manifest.complete = true;
  await writeFile(manifestPath, JSON.stringify(manifest,null,2));
  process.stdout.write(JSON.stringify({ status: opt['--mode'] === 'verify' ? 'verified' : 'exported_and_verified', source_project_ref: SOURCE, functions: functions.length, body_bytes: manifest.entries.reduce((sum, item) => sum + item.size_bytes, 0), manifest: manifestPath }) + '\n');
}
main().catch(error => { process.stderr.write(`edge_backup: ${error.message}\n`); process.exitCode = 1; });
