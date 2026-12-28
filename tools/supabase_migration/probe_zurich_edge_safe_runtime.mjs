// Live, side-effect-free Edge runtime checks after deploy. These endpoints
// either return generic health text or a static payment return message.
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
const base = env.get('DEST_SUPABASE_URL');
const key = env.get('DEST_PUBLISHABLE_KEY');
if (env.get('DEST_PROJECT_REF') !== ref || base !== `https://${ref}.supabase.co` || !key) {
  throw new Error('Zurich runtime probe config invalid.');
}
const results = [];
for (const slug of ['ai-assistant', 'moyasar-token-callback']) {
  const response = await fetch(`${base}/functions/v1/${slug}`, {
    headers: { apikey: key },
    signal: AbortSignal.timeout(15000),
  });
  const body = await response.text();
  const valid = slug === 'ai-assistant'
    ? response.ok && JSON.parse(body).ok === true
    : response.ok && body.includes('Return to New Coffee');
  results.push({ slug, http_status: response.status, expected_safe_response: valid });
}
console.log(JSON.stringify({
  status: results.every((result) => result.expected_safe_response)
    ? 'zurich_edge_safe_runtime_checks_passed'
    : 'zurich_edge_safe_runtime_checks_incomplete',
  checks: results,
  external_actions_invoked: false,
  business_data_written: false,
  values_printed: false,
}));
if (!results.every((result) => result.expected_safe_response)) process.exitCode = 2;
