// Compare safe metadata only for the one Edge bundle digest mismatch.
import fs from 'node:fs';
import path from 'node:path';
import { createHash } from 'node:crypto';

const slug = 'moyasar-verify-payment';
const sourceRef = 'webzzasosevzymftgszn';
const manifest = JSON.parse(fs.readFileSync('D:/source-backup-set-20261226-v8/edge/manifest.json', 'utf8'));
const entry = manifest.entries.find((item) => item.slug === slug);
if (!entry) throw new Error('Function is absent from accepted inventory.');
const response = await fetch(`https://api.supabase.com/v1/projects/${sourceRef}/functions`, {
  headers: { Authorization: `Bearer ${process.env.SOURCE_SUPABASE_ACCESS_TOKEN}` },
  signal: AbortSignal.timeout(20000),
});
if (!response.ok) throw new Error(`Seoul function inventory read HTTP ${response.status}.`);
const current = (await response.json()).find((item) => item.slug === slug);
if (!current) throw new Error('Current Seoul function metadata missing.');
const roots = [
  path.resolve('.tmp/supabase-migration/seoul-functions-20261227/supabase/functions', slug),
  path.resolve('supabase/functions', slug),
];
function files(root) {
  const result = [];
  const walk = (dir) => {
    for (const item of fs.readdirSync(dir, { withFileTypes: true })) {
      const full = path.join(dir, item.name);
      if (item.isDirectory()) walk(full);
      else if (!item.name.endsWith('.env') && !item.name.endsWith('.test.ts')) result.push(full);
    }
  };
  walk(root);
  return result.sort();
}
const [privateFiles, repoFiles] = roots.map(files);
const fingerprint = (root, list) => {
  const hash = createHash('sha256');
  for (const file of list) {
    hash.update(path.relative(root, file).replaceAll('\\', '/'));
    hash.update('\0');
    hash.update(fs.readFileSync(file));
    hash.update('\0');
  }
  return hash.digest('hex');
};
const privateDigest = fingerprint(roots[0], privateFiles);
const repoDigest = fingerprint(roots[1], repoFiles);
const entrypoint = path.join(roots[0], 'index.ts');
const rawEntrypointDigest = createHash('sha256').update(fs.readFileSync(entrypoint)).digest('hex');
console.log(JSON.stringify({
  status: 'moyasar_function_drift_classified',
  current_source_metadata: {
    verify_jwt: Boolean(current.verify_jwt),
    updated_at_present: Boolean(current.updated_at),
    version_present: Boolean(current.version),
    source_digest_present: typeof current.source_sha256 === 'string',
    source_digest_matches_raw_entrypoint: current.source_sha256 === rawEntrypointDigest,
    source_digest_matches_path_prefixed_tree: current.source_sha256 === privateDigest,
  },
  accepted_source_digest_matches_current: Boolean(entry.source_sha256_reported) && entry.source_sha256_reported === current.source_sha256,
  accepted_content_digest_matches_current_entrypoint: Boolean(entry.sha256) && entry.sha256 === rawEntrypointDigest,
  accepted_entry_fields: Object.keys(entry).sort(),
  private_workspace_files: privateFiles.length,
  repository_files: repoFiles.length,
  private_and_repository_source_match: privateFiles.length === repoFiles.length && privateDigest === repoDigest,
  values_printed: false,
}));
