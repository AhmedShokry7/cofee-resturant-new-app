// Compare public RPC names and input names only. A match does not establish
// permissions, overload selection, types, defaults or financial behavior.
// Usage: node tools/db_replay/compare_public_rpcs.mjs public-rpcs.json hosted.json
// hosted.json accepts a server-side PostgREST OpenAPI document or a reduced
// {rpc:{name:[...argumentNames]}}. Never write headers or response data.
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';

const read = path => readFileSync(path, 'utf8').replace(/^\uFEFF/, '');
const local = JSON.parse(read(process.argv[2]));
const schema = JSON.parse(read(process.argv[3]));
const hosted = schema.rpc ?? Object.fromEntries(
  Object.entries(schema.paths)
    .filter(([name]) => name.startsWith('/rpc/'))
    .map(([name, path]) => [name.slice(5), (path.post?.parameters ?? [])
      .flatMap(p => Object.keys(p.schema?.properties ?? {}))]),
);
if (!local.quote_checkout || !hosted.quote_checkout) {
  throw new Error('Incomplete inventory. Verify project, role and schema.');
}
const calls = new Map();
function walk(path, app) {
  for (const f of readdirSync(path, { withFileTypes: true })) {
    const file = join(path, f.name).replaceAll('\\', '/');
    if (f.isDirectory()) {
      if (!['node_modules', 'test-fixtures', 'tests'].includes(f.name)) walk(file, app);
      continue;
    }
    if (!/\.(ts|dart)$/.test(file) || /\.test\.ts$/.test(file)) continue;
    const body = read(file);
    const names = new Set();
    for (const pattern of [
      /(?:\.rpc|\b_rpc)(?:<[^;()]+>)?\s*\(\s*['"]([a-z0-9_]+)['"]/g,
      /\buserRpc\(\s*\w+,\s*['"]([a-z0-9_]+)['"]/g,
      /\/rpc\/([a-z0-9_]+)\b/g,
      /\b_rpc\(\s*[^,()]+\?\s*['"]([a-z0-9_]+)['"]\s*:\s*['"]([a-z0-9_]+)['"]/g,
    ]) {
      for (const match of body.matchAll(pattern)) {
        for (const name of match.slice(1)) names.add(name);
      }
    }
    for (const name of names) {
      const refs = calls.get(name) ?? new Set();
      refs.add(app + '/' + (file.split('features/')[1]?.split('/')[0]
        ?? file.split('functions/')[1]?.split('/')[0] ?? 'shared'));
      calls.set(name, refs);
    }
  }
}
walk('lib', 'customer');
walk('app/admin_app/lib', 'admin');
walk('supabase/functions', 'edge');
const definitions = new Map();
for (const file of readdirSync('supabase/migrations').filter(f => f.endsWith('.sql')).sort()) {
  const body = read(join('supabase/migrations', file));
  for (const match of body.matchAll(/create\s+(?:or\s+replace\s+)?function\s+public\.(\w+)\s*\(/gi)) {
    const name = match[1].toLowerCase();
    const versions = definitions.get(name) ?? new Set();
    versions.add(file.split('_')[0]);
    definitions.set(name, versions);
  }
}
const csv = fields => console.log(fields.map(x => '"' + x.replaceAll('"', '""') + '"').join(','));
const names = args => args.filter(x => typeof x === 'string').sort().join(' ');
csv(['RPC', 'Direct callers', 'Local DDL references', 'Local input names',
  'Hosted API input names', 'Local execute anon/user/service', 'Result']);
for (const name of [...new Set([...calls.keys(), ...Object.keys(local), ...Object.keys(hosted)])].sort()) {
  if (!/^[a-zA-Z0-9_]+$/.test(name)) throw new Error('Unexpected RPC identifier');
  const entries = local[name] ?? [];
  const remote = hosted[name];
  const result = !entries.length ? remote ? 'Hosted only' : 'Neither inventory'
    : !remote ? 'Absent from API'
    : entries.length > 1 ? 'Overload review'
    : names(entries[0].args) === names(remote) ? 'Input names match' : 'Input names differ';
  csv([name, [...(calls.get(name) ?? [])].sort().join(' '),
    [...(definitions.get(name) ?? [])].join(' '),
    entries.map(e => names(e.args)).join(' | '), names(remote ?? []),
    entries.map(e => [e.anon, e.user, e.service].map(x => x ? 'Y' : 'N').join('/')).join(' | '),
    result]);
}
