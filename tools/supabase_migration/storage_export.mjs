// Source-only encrypted Storage export. Requires a private source inventory.
import { createCipheriv, createDecipheriv, createHash, randomBytes, scryptSync } from 'node:crypto';
import { createReadStream, createWriteStream, existsSync } from 'node:fs';
import { appendFile, mkdir, open, readFile, rename, stat, writeFile } from 'node:fs/promises';
import { join, resolve } from 'node:path';
import { Readable, Transform } from 'node:stream';
import { pipeline } from 'node:stream/promises';

const SOURCE = 'webzzasosevzymftgszn';
const MAGIC = Buffer.from('NCSM0001');
const MANIFEST_MAGIC = Buffer.from('NCMM0001');
const RETRIES = 3;
const root = resolve(import.meta.dirname, '../..');
const privateRoot = resolve(root, '.tmp/supabase-migration');
function privatePath(value) {
  const path = resolve(root, value);
  if (path === privateRoot || !path.startsWith(privateRoot + '\\')) throw new Error('Output must be below .tmp/supabase-migration.');
  return path;
}
function options(args) {
  const result = {};
  for (let i = 0; i < args.length; i++) {
    const key = args[i];
    if (key === '--dry-run' || key === '--verify') { result[key] = true; continue; }
    if (!['--source-ref','--inventory','--output'].includes(key) || !args[i + 1]) throw new Error('Invalid arguments.');
    result[key] = args[++i];
  }
  if (result['--source-ref'] !== SOURCE) throw new Error('Source project identity mismatch.');
  result['--inventory'] ??= '.tmp/supabase-migration/source-inventory/inventory.json';
  result['--output'] ??= '.tmp/supabase-migration/storage';
  return result;
}
function safeName(bucket, name) {
  if (!bucket || !name || name.startsWith('/') || name.includes('\\') || name.split('/').some(part => part === '..' || part === '.')) throw new Error('Unsafe Storage object path.');
  return createHash('sha256').update(bucket + '\0' + name).digest('hex') + '.enc';
}
async function shaFile(path) {
  const hash = createHash('sha256');
  for await (const chunk of createReadStream(path)) hash.update(chunk);
  return hash.digest('hex');
}
function encryptManifest(value, passphrase) {
  const salt = randomBytes(16);
  const nonce = randomBytes(12);
  const cipher = createCipheriv('aes-256-gcm', scryptSync(passphrase, salt, 32), nonce);
  const content = Buffer.from(JSON.stringify(value));
  return Buffer.concat([MANIFEST_MAGIC, salt, nonce, cipher.update(content), cipher.final(), cipher.getAuthTag()]);
}
function decryptManifest(bytes, passphrase) {
  if (bytes.length < 52 || !bytes.subarray(0, 8).equals(MANIFEST_MAGIC)) throw new Error('Invalid encrypted Storage manifest.');
  const decipher = createDecipheriv('aes-256-gcm', scryptSync(passphrase, bytes.subarray(8, 24), 32), bytes.subarray(24, 36));
  decipher.setAuthTag(bytes.subarray(-16));
  return JSON.parse(Buffer.concat([decipher.update(bytes.subarray(36, -16)), decipher.final()]).toString('utf8'));
}
async function saveManifest(path, value, passphrase) {
  const partial = path + '.partial';
  await writeFile(partial, encryptManifest(value, passphrase));
  await rename(partial, path);
}
async function fetchSource(url, key) {
  for (let attempt = 1; attempt <= RETRIES; attempt++) {
    try {
      const response = await fetch(url, { headers: { apikey: key, Authorization: `Bearer ${key}` }, signal: AbortSignal.timeout(30000) });
      if (response.ok) return response;
      if (response.status !== 429 && response.status < 500) throw new Error(`Storage read returned HTTP ${response.status}.`);
    } catch (error) {
      if (attempt === RETRIES) throw new Error(`Storage read failed after ${RETRIES} attempts (${error.name}).`);
    }
    await new Promise(done => setTimeout(done, attempt * 1000));
  }
  throw new Error('Storage read failed.');
}
async function verifyOne(path, entry, passphrase) {
  const fileSize = (await stat(path)).size;
  if (fileSize < 52) throw new Error('Invalid encrypted Storage object.');
  const handle = await open(path, 'r');
  const header = Buffer.alloc(36);
  const tag = Buffer.alloc(16);
  try {
    await handle.read(header, 0, 36, 0);
    await handle.read(tag, 0, 16, fileSize - 16);
  } finally { await handle.close(); }
  if (!header.subarray(0, 8).equals(MAGIC)) throw new Error('Invalid encrypted Storage object.');
  const salt = header.subarray(8, 24);
  const nonce = header.subarray(24, 36);
  const decipher = createDecipheriv('aes-256-gcm', scryptSync(passphrase, salt, 32), nonce);
  decipher.setAuthTag(tag);
  const hash = createHash('sha256');
  let size = 0;
  if (fileSize === 52) { decipher.final(); }
  else {
    for await (const chunk of createReadStream(path, { start: 36, end: fileSize - 17 }).pipe(decipher)) { hash.update(chunk); size += chunk.length; }
  }
  if (size !== entry.size_bytes || hash.digest('hex') !== entry.sha256) throw new Error('Storage plaintext checksum mismatch.');
  return true;
}
async function main() {
  const opt = options(process.argv.slice(2));
  const output = privatePath(opt['--output']);
  const inventoryPath = privatePath(opt['--inventory']);
  const inventory = JSON.parse(await readFile(inventoryPath, 'utf8'));
  if (inventory.source_project_ref !== SOURCE) throw new Error('Inventory source identity mismatch.');
  const objects = inventory.sections?.storage_objects;
  if (!Array.isArray(objects) || inventory.gaps.some(gap => gap.startsWith('storage_objects:'))) throw new Error('Storage object inventory is incomplete.');
  const passphrase = process.env.MIGRATION_BACKUP_PASSPHRASE;
  if (!opt['--dry-run'] && (!passphrase || passphrase.length < 20)) throw new Error('A strong MIGRATION_BACKUP_PASSPHRASE is required.');
  if (!opt['--dry-run'] && !opt['--verify'] && !process.env.SOURCE_SERVICE_ROLE_KEY) throw new Error('SOURCE_SERVICE_ROLE_KEY is required for source reads.');
  if (opt['--dry-run']) { process.stdout.write(JSON.stringify({ status: 'dry_run', source_project_ref: SOURCE, objects: objects.length, remote_reads: 0 }) + '\n'); return; }
  await mkdir(output, { recursive: true });
  const manifestPath = join(output, 'manifest.json.enc');
  if (opt['--verify'] && !existsSync(manifestPath)) throw new Error('Encrypted Storage manifest is missing.');
  const manifest = existsSync(manifestPath) ? decryptManifest(await readFile(manifestPath), passphrase) : { source_project_ref: SOURCE, format: 'NCSM0001-aes-256-gcm-scrypt', complete: false, entries: [] };
  if (manifest.source_project_ref !== SOURCE) throw new Error('Storage manifest source identity mismatch.');
  if (opt['--verify'] && !manifest.complete) throw new Error('Storage manifest is incomplete.');
  const seen = new Set();
  for (const object of objects) {
    const bucket = String(object.bucket_id ?? '');
    const name = String(object.name ?? '');
    const file = safeName(bucket, name);
    const identity = bucket + '\0' + name;
    if (seen.has(identity)) throw new Error('Duplicate Storage object in inventory.');
    seen.add(identity);
    let entry = manifest.entries.find(item => item.bucket_id === bucket && item.path === name);
    const path = join(output, file);
    if (entry && existsSync(path) && (await stat(path)).size === entry.encrypted_size_bytes && await shaFile(path) === entry.encrypted_sha256) {
      await verifyOne(path, entry, passphrase);
      continue;
    }
    if (opt['--verify']) throw new Error('Stored object missing or mismatched.');
    const key = process.env.SOURCE_SERVICE_ROLE_KEY;
    const url = `https://${SOURCE}.supabase.co/storage/v1/object/authenticated/${encodeURIComponent(bucket)}/${name.split('/').map(encodeURIComponent).join('/')}`;
    const response = await fetchSource(url, key);
    const salt = randomBytes(16);
    const nonce = randomBytes(12);
    const cipher = createCipheriv('aes-256-gcm', scryptSync(passphrase, salt, 32), nonce);
    const plainHash = createHash('sha256');
    let size = 0;
    const tmp = path + '.partial';
    await writeFile(tmp, Buffer.concat([MAGIC, salt, nonce]));
    await pipeline(Readable.fromWeb(response.body), new Transform({ transform(chunk, _, next) { plainHash.update(chunk); size += chunk.length; next(null, chunk); } }), cipher, createWriteStream(tmp, { flags: 'a' }));
    await appendFile(tmp, cipher.getAuthTag());
    const plainSha = plainHash.digest('hex');
    const actualSize = object.size_bytes == null ? null : Number(object.size_bytes);
    if (actualSize !== null && actualSize !== size) throw new Error('Storage metadata size mismatch.');
    const newEntry = { bucket_id: bucket, path: name, content_type: object.content_type ?? response.headers.get('content-type'), cache_control: object.cache_control ?? response.headers.get('cache-control'), owner: object.owner ?? null, size_bytes: size, sha256: plainSha, encrypted_file: file, encrypted_size_bytes: (await stat(tmp)).size, encrypted_sha256: await shaFile(tmp) };
    await verifyOne(tmp, newEntry, passphrase);
    await rename(tmp, path);
    manifest.entries = manifest.entries.filter(item => !(item.bucket_id === bucket && item.path === name));
    manifest.entries.push(newEntry);
    manifest.complete = false;
    await saveManifest(manifestPath, manifest, passphrase);
  }
  const unexpected = manifest.entries.filter(item => !seen.has(item.bucket_id + '\0' + item.path));
  if (unexpected.length) throw new Error('Storage manifest contains unexpected objects; reconcile deletions before acceptance.');
  manifest.complete = true;
  await saveManifest(manifestPath, manifest, passphrase);
  process.stdout.write(JSON.stringify({ status: opt['--verify'] ? 'verified' : 'exported_and_verified', source_project_ref: SOURCE, objects: objects.length, plaintext_bytes: manifest.entries.reduce((sum, item) => sum + item.size_bytes, 0), manifest: manifestPath }) + '\n');
}
main().catch(error => { process.stderr.write(`storage_export: ${error.message}\n`); process.exitCode = 1; });
