// Compare captured Edge sources with a fresh read-only Seoul CLI download.
// Reports slugs and file counts only; no source code or credential values.
import fs from 'node:fs';
import path from 'node:path';
import { createHash } from 'node:crypto';

const manifest = JSON.parse(fs.readFileSync('D:/source-backup-set-20261226-v8/edge/manifest.json', 'utf8'));
if (!manifest.complete || manifest.entries.length !== 23) throw new Error('Accepted 23-function manifest missing.');
const currentRoot = path.join(process.env.TEMP ?? process.env.TMP, 'seoul-function-refresh', 'supabase', 'functions');
const repoRoot = path.resolve('supabase/functions');
const snapshotRoot = path.resolve('.tmp/supabase-migration/seoul-functions-20261227/supabase/functions');
function tree(root) {
  if (!fs.existsSync(root)) return null;
  const result = new Map();
  const walk = (dir) => {
    for (const item of fs.readdirSync(dir, { withFileTypes: true })) {
      const full = path.join(dir, item.name);
      if (item.isDirectory()) walk(full);
      else if (!item.name.endsWith('.test.ts') && !item.name.endsWith('.env')) {
        const relative = path.relative(root, full).replaceAll('\\', '/');
        result.set(relative, createHash('sha256').update(fs.readFileSync(full)).digest('hex'));
      }
    }
  };
  walk(root);
  return result;
}
function compare(a, b) {
  if (!a || !b) return { exact: false, files_a: a?.size ?? 0, files_b: b?.size ?? 0, file_set_equal: false };
  const names = new Set([...a.keys(), ...b.keys()]);
  const fileSetEqual = a.size === b.size && [...a.keys()].every((name) => b.has(name));
  let changed = 0;
  for (const name of names) if (a.get(name) !== b.get(name)) changed++;
  return { exact: changed === 0, files_a: a.size, files_b: b.size, file_set_equal: fileSetEqual, changed_files: changed };
}
const rows = [];
for (const entry of manifest.entries) {
  const parts = [currentRoot, repoRoot, snapshotRoot].map((root) => tree(path.join(root, entry.slug)));
  rows.push({ slug: entry.slug, current_vs_repo: compare(parts[0], parts[1]), current_vs_snapshot: compare(parts[0], parts[2]) });
}
const shared = [currentRoot, repoRoot, snapshotRoot].map((root) => tree(path.join(root, '_shared')));
console.log(JSON.stringify({
  status: 'edge_source_live_comparison',
  accepted_functions: rows.length,
  current_download_function_dirs: fs.readdirSync(currentRoot, { withFileTypes: true }).filter((x) => x.isDirectory()).length,
  current_vs_repo_mismatches: rows.filter((r) => !r.current_vs_repo.exact).map((r) => r.slug),
  current_vs_snapshot_mismatches: rows.filter((r) => !r.current_vs_snapshot.exact).map((r) => r.slug),
  shared_current_vs_repo: compare(shared[0], shared[1]),
  shared_current_vs_snapshot: compare(shared[0], shared[2]),
  values_printed: false,
}));
