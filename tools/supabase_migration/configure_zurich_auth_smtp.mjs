// Stage the private Zurich-only Brevo SMTP key into Supabase Auth.
// Never prints credential values. --check is read-only; --write is guarded.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';

const REF = 'rvmrcmxktkfjaknohopv';
const configPath = path.join(
  os.homedir(),
  '.supabase-migration-config',
  'zurich-destination.env',
);
if (!fs.existsSync(configPath)) throw new Error('Private Zurich config not found.');

function readEnv(file) {
  const values = new Map();
  for (const line of fs.readFileSync(file, 'utf8').split(/\r?\n/)) {
    if (!line || /^\s*#/.test(line)) continue;
    const index = line.indexOf('=');
    if (index < 1) continue;
    values.set(line.slice(0, index).trim(), line.slice(index + 1));
  }
  return values;
}

const env = readEnv(configPath);
const required = [
  'DEST_PROJECT_REF',
  'AUTH_SMTP_HOST',
  'AUTH_SMTP_PORT',
  'AUTH_SMTP_USER',
  'AUTH_SMTP_PASS',
  'AUTH_SMTP_ADMIN_EMAIL',
  'AUTH_SMTP_SENDER_NAME',
  'AUTH_SMTP_MAX_FREQUENCY',
];
const missing = required.filter((key) => {
  const value = env.get(key);
  return !value || /^__.*__$/.test(value);
});
if (missing.length) {
  console.log(JSON.stringify({ status: 'blocked', missing, values_printed: false }));
  process.exit(2);
}
if (env.get('DEST_PROJECT_REF') !== REF) throw new Error('Wrong destination project.');
const port = Number(env.get('AUTH_SMTP_PORT'));
const frequency = Number(env.get('AUTH_SMTP_MAX_FREQUENCY'));
if (!Number.isInteger(port) || port < 1 || port > 65535) throw new Error('Invalid SMTP port.');
if (!Number.isInteger(frequency) || frequency < 1) throw new Error('Invalid SMTP frequency.');
if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(env.get('AUTH_SMTP_ADMIN_EMAIL'))) {
  throw new Error('Invalid Auth sender email format.');
}
if (env.get('AUTH_SMTP_HOST') !== 'smtp-relay.brevo.com') {
  throw new Error('Unexpected SMTP host.');
}

if (process.argv.includes('--check')) {
  console.log(JSON.stringify({
    status: 'private_zurich_smtp_config_ready',
    target: REF,
    host_matches_brevo: true,
    port_valid: true,
    credential_values_printed: false,
    destination_write: false,
  }));
  process.exit(0);
}

if (!process.argv.includes('--write') ||
    process.env.APPROVE_ZURICH_AUTH_SMTP_WRITE !== REF ||
    process.env.DEST_PROJECT_REF !== REF ||
    !process.env.DEST_SUPABASE_ACCESS_TOKEN) {
  throw new Error('Guarded Zurich Auth SMTP write approval required.');
}

const endpoint = `https://api.supabase.com/v1/projects/${REF}/config/auth`;
const headers = {
  Authorization: `Bearer ${process.env.DEST_SUPABASE_ACCESS_TOKEN}`,
  'Content-Type': 'application/json',
};
const get = async () => {
  const response = await fetch(endpoint, {
    headers,
    signal: AbortSignal.timeout(20000),
  });
  if (!response.ok) throw new Error(`Zurich Auth config read HTTP ${response.status}.`);
  return response.json();
};
const before = await get();
const patch = {
  smtp_admin_email: env.get('AUTH_SMTP_ADMIN_EMAIL'),
  smtp_host: env.get('AUTH_SMTP_HOST'),
  smtp_pass: env.get('AUTH_SMTP_PASS'),
  smtp_port: typeof before.smtp_port === 'number' ? port : String(port),
  smtp_user: env.get('AUTH_SMTP_USER'),
  smtp_sender_name: env.get('AUTH_SMTP_SENDER_NAME'),
  smtp_max_frequency: typeof before.smtp_max_frequency === 'number'
    ? frequency
    : String(frequency),
};
const response = await fetch(endpoint, {
  method: 'PATCH',
  headers,
  body: JSON.stringify(patch),
  signal: AbortSignal.timeout(30000),
});
if (!response.ok) throw new Error(`Zurich Auth SMTP update HTTP ${response.status}.`);
const after = await get();
const mismatches = Object.keys(patch).filter((key) => {
  if (key === 'smtp_pass') return typeof after[key] !== 'string' || after[key].length === 0;
  return String(after[key] ?? '') !== String(patch[key]);
});
if (mismatches.length) {
  throw new Error(`Zurich Auth SMTP read-back mismatch: ${mismatches.join(', ')}.`);
}
console.log(JSON.stringify({
  status: 'zurich_auth_smtp_configured',
  target: REF,
  fields_read_back: Object.keys(patch).length,
  password_value_printed: false,
}));
