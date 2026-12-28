// Read-only report of the Zurich Auth redirect hosts; no credential values.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const ref = 'rvmrcmxktkfjaknohopv';
const envPath = path.join(os.homedir(), '.supabase-migration-config', 'zurich-destination.env');
const env = new Map();
for (const line of fs.readFileSync(envPath, 'utf8').split(/\r?\n/)) {
  if (!line || /^\s*#/.test(line)) continue;
  const i = line.indexOf('=');
  if (i > 0) env.set(line.slice(0, i).trim(), line.slice(i + 1));
}
if (env.get('DEST_PROJECT_REF') !== ref) throw new Error('Wrong Zurich project ref.');
const response = await fetch(`https://api.supabase.com/v1/projects/${ref}/config/auth`, {
  headers: { Authorization: `Bearer ${env.get('DEST_SUPABASE_ACCESS_TOKEN')}` },
  signal: AbortSignal.timeout(20000),
});
if (!response.ok) throw new Error(`Zurich Auth read HTTP ${response.status}.`);
const config = await response.json();
function host(value) {
  try { return new URL(value).host; } catch { return 'invalid'; }
}
const raw = config.uri_allow_list;
const urls = Array.isArray(raw)
  ? raw
  : typeof raw === 'string' && raw.trim()
  ? raw.split(',').map((value) => value.trim()).filter(Boolean)
  : [];
console.log(JSON.stringify({
  status: 'zurich_auth_redirects_read_only',
  site_host: host(config.site_url),
  allow_list_type: typeof raw,
  allow_list_count: urls.length,
  allowed_redirect_hosts: urls.map(host),
  google_enabled: config.external_google_enabled === true,
  values_printed: false,
}));
