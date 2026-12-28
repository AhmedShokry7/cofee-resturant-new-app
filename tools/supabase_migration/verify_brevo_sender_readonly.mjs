// Verify the configured sender against the authorized Brevo sender inventory.
// No message is sent and API credentials are never printed.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

function readEnv(file) {
  const values = new Map();
  for (const line of fs.readFileSync(file, 'utf8').split(/\r?\n/)) {
    if (!line || /^\s*#/.test(line)) continue;
    const i = line.indexOf('=');
    if (i > 0) values.set(line.slice(0, i).trim(), line.slice(i + 1).trim().replace(/^['"]|['"]$/g, ''));
  }
  return values;
}
const root = process.cwd();
const app = readEnv(path.join(root, '.env'));
const privateEnv = readEnv(path.join(os.homedir(), '.supabase-migration-config', 'zurich-destination.env'));
const sender = app.get('EMAIL_FROM')?.toLowerCase();
const key = privateEnv.get('EDGE_BREVO_API_KEY');
if (!sender || !key || /^__.*__$/.test(key)) throw new Error('Private Brevo sender inputs missing.');
const response = await fetch('https://api.brevo.com/v3/senders?limit=100&offset=0', {
  headers: { 'api-key': key, accept: 'application/json' },
  signal: AbortSignal.timeout(20000),
});
if (!response.ok) {
  await response.body?.cancel();
  console.log(JSON.stringify({ status: 'brevo_sender_inventory_unavailable', http_status: response.status, values_printed: false }));
  process.exit(2);
}
const body = await response.json();
const senders = Array.isArray(body.senders) ? body.senders : [];
const match = senders.find((item) => String(item.email ?? '').toLowerCase() === sender);
console.log(JSON.stringify({
  status: match?.active === true ? 'brevo_sender_verified_active' : match ? 'brevo_sender_inactive' : 'brevo_configured_sender_not_listed',
  inventory_count: senders.length,
  configured_sender_present: Boolean(match),
  configured_sender_active: match?.active === true,
  sender_value_printed: false,
}));
