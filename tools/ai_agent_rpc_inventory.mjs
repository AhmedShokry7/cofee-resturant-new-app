/** Literal admin Dart RPC inventory compared with registered agent RPC names.
 * Exact name matches are source evidence, not a semantic coverage claim.
 */
import { readFileSync, readdirSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import path from 'node:path';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const featuresRoot = path.join(root, 'app', 'admin_app', 'lib', 'features');
const registryPath = path.join(root, 'supabase', 'functions', 'ai-assistant', 'admin-agent.ts');
const rpcCall = /\.rpc\s*\(\s*(['"])([a-z][a-z0-9_]*)\1/g;
const rpcAny = /\.rpc\s*\(/g;
const tableCall = /\.from\s*\(\s*(['"])([a-z][a-z0-9_]*)\1/g;
const registryRpc = /\brpc:\s*"([a-z][a-z0-9_]*)"/g;

function dartFiles(dir) {
  return readdirSync(dir, { withFileTypes: true }).flatMap((entry) => {
    const target = path.join(dir, entry.name);
    return entry.isDirectory() ? dartFiles(target)
      : entry.isFile() && entry.name.endsWith('.dart') ? [target] : [];
  });
}

export function inventory() {
  const exposed = new Set([...readFileSync(registryPath, 'utf8').matchAll(registryRpc)].map((match) => match[1]));
  const rows = new Map();
  for (const file of dartFiles(featuresRoot).sort()) {
    const feature = path.relative(featuresRoot, file).split(path.sep)[0];
    const source = readFileSync(file, 'utf8');
    const calls = [...source.matchAll(rpcCall)].map((match) => match[2]);
    const row = rows.get(feature) ?? { rpc: new Set(), tables: new Set(), dynamic_rpc_sites: 0 };
    calls.forEach((name) => row.rpc.add(name));
    [...source.matchAll(tableCall)].forEach((match) => row.tables.add(match[2]));
    row.dynamic_rpc_sites += [...source.matchAll(rpcAny)].length - calls.length;
    rows.set(feature, row);
  }
  const features = Object.fromEntries([...rows.entries()].sort(([a], [b]) => a.localeCompare(b)).map(([name, row]) => {
    const rpc = [...row.rpc].sort();
    return [name, {
      literal_rpcs: rpc,
      exact_registry_rpc_matches: rpc.filter((value) => exposed.has(value)),
      unmatched_literal_rpcs: rpc.filter((value) => !exposed.has(value)),
      direct_table_names: [...row.tables].sort(),
      dynamic_rpc_sites: row.dynamic_rpc_sites,
    }];
  }));
  const business = Object.entries(features).filter(([name]) => !['admin_assistant', 'ai_knowledge'].includes(name));
  return {
    method: 'literal Dart .rpc names compared to agent registry rpc names',
    limits: [
      'Exact name match does not prove permission, branch, or argument coverage.',
      'A different agent wrapper may cover a business operation indirectly.',
      'Dynamic RPC names and direct .from table access need manual review.',
    ],
    business_feature_count: business.length,
    business_literal_rpc_pairs: business.reduce((sum, [, row]) => sum + row.literal_rpcs.length, 0),
    business_exact_registry_rpc_pairs: business.reduce((sum, [, row]) => sum + row.exact_registry_rpc_matches.length, 0),
    business_dynamic_rpc_sites: business.reduce((sum, [, row]) => sum + row.dynamic_rpc_sites, 0),
    business_direct_table_names: business.reduce((sum, [, row]) => sum + row.direct_table_names.length, 0),
    features,
  };
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  process.stdout.write(JSON.stringify(inventory(), null, 2) + '\n');
}
