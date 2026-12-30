// Narrow Zurich AI function deployment. It never deploys the legacy migration
// inventory or modifies cron, secrets, Auth, or business data.
import fs from 'node:fs';
import path from 'node:path';

const REF = 'rvmrcmxktkfjaknohopv';
const ALLOWED = new Set([
  'ai-assistant',
  'admin-ai-agent',
  'admin-ai-agent-worker',
]);
const token = process.env.DEST_SUPABASE_ACCESS_TOKEN;
const mode = process.argv[2];
const requested = process.argv.slice(3);
if (process.env.DEST_PROJECT_REF !== REF || !token) {
  throw new Error('Zurich identity and private Management API token are required');
}
if (!['--bundle-only', '--deploy'].includes(mode)) {
  throw new Error('Choose --bundle-only or --deploy');
}
const selected = requested.length ? requested : [...ALLOWED];
if (
  selected.some((slug) => !ALLOWED.has(slug)) ||
  new Set(selected).size !== selected.length
) {
  throw new Error('Requested function is outside the AI deployment allowlist');
}

const root = path.resolve('supabase/functions');
const api = async (url, init = {}) => fetch(url, {
  ...init,
  headers: { Authorization: `Bearer ${token}`, ...(init.headers ?? {}) },
  signal: AbortSignal.timeout(90000),
});

// The successful project read verifies the configured credential and target
// access. A publish response remains the final deployment-permission check.
const projectResponse = await api(`https://api.supabase.com/v1/projects/${REF}`);
if (!projectResponse.ok) {
  throw new Error(`Zurich project access could not be verified (HTTP ${projectResponse.status})`);
}
const project = await projectResponse.json();
if ((project.id ?? project.ref) !== REF) {
  throw new Error('Management API returned a different project identity');
}

function dependencyClosure(slug) {
  const entry = path.join(root, slug, 'index.ts');
  const seen = new Set();
  const pending = [entry];
  while (pending.length) {
    const file = path.resolve(pending.pop());
    if (!file.startsWith(root + path.sep)) {
      throw new Error(`Function import escaped source root: ${slug}`);
    }
    if (seen.has(file)) continue;
    if (!fs.existsSync(file) || file.endsWith('.test.ts') || file.endsWith('.env')) {
      throw new Error(`Function dependency missing or disallowed: ${slug}`);
    }
    seen.add(file);
    const source = fs.readFileSync(file, 'utf8');
    const imports = /(?:from\s*|import\s*)["']([^"']+)["']/g;
    let match;
    while ((match = imports.exec(source))) {
      const specifier = match[1];
      if (!specifier.startsWith('.')) continue;
      const base = path.resolve(path.dirname(file), specifier);
      const choices = [base, `${base}.ts`, `${base}.tsx`, path.join(base, 'index.ts')];
      const resolved = choices.find((candidate) => fs.existsSync(candidate));
      if (!resolved) throw new Error(`Unresolved local import in ${slug}`);
      pending.push(resolved);
    }
  }
  return [...seen];
}

const verifyJwt = new Map([
  ['ai-assistant', false],
  ['admin-ai-agent', true],
  ['admin-ai-agent-worker', false],
]);
const payload = (slug) => {
  const files = dependencyClosure(slug);
  const form = new FormData();
  form.append('metadata', JSON.stringify({
    entrypoint_path: `${slug}/index.ts`,
    name: slug,
    verify_jwt: verifyJwt.get(slug),
  }));
  for (const file of files) {
    form.append('file', new Blob([fs.readFileSync(file)]), path.relative(root, file).replaceAll('\\', '/'));
  }
  return form;
};

const preflight = [];
for (const slug of selected) {
  const response = await api(
    `https://api.supabase.com/v1/projects/${REF}/functions/deploy?slug=${slug}&bundleOnly=1`,
    { method: 'POST', body: payload(slug) },
  );
  if (!response.ok) {
    await response.body?.cancel();
    throw new Error(`Bundle preflight failed for ${slug} (HTTP ${response.status})`);
  }
  const build = await response.json();
  preflight.push({
    slug,
    bundle_only: true,
    source_digest_present: typeof build.source_sha256 === 'string',
  });
}

const deployed = [];
if (mode === '--deploy') {
  for (const slug of selected) {
    const response = await api(
      `https://api.supabase.com/v1/projects/${REF}/functions/deploy?slug=${slug}`,
      { method: 'POST', body: payload(slug) },
    );
    if (!response.ok) {
      await response.body?.cancel();
      throw new Error(`Deployment failed for ${slug} (HTTP ${response.status})`);
    }
    const result = await response.json();
    deployed.push({ slug, version: result.version ?? result.function?.version ?? null });
  }
}

console.log(JSON.stringify({
  status: mode === '--deploy' ? 'deployed' : 'bundle_preflight_passed',
  project_ref: REF,
  project_access_verified: true,
  checked_functions: selected,
  preflight,
  deployed,
  unrelated_functions_touched: false,
  cron_or_secrets_changed: false,
  secret_values_printed: false,
}));
