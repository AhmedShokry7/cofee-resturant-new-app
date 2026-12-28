// Read-only Brevo event check; prints only counts and event types for one
// operator-supplied recipient. No address, subject, content or IDs are emitted.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
const email = process.env.BREVO_EVENT_RECIPIENT;
if (!email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) throw new Error('Recipient is required.');
const file = path.join(os.homedir(), '.supabase-migration-config', 'zurich-destination.env');
const env = new Map();
for (const line of fs.readFileSync(file, 'utf8').split(/\r?\n/)) {
  const i = line.indexOf('=');
  if (i > 0 && !line.startsWith('#')) env.set(line.slice(0, i).trim(), line.slice(i + 1));
}
const key = env.get('EDGE_BREVO_API_KEY');
if (!key) throw new Error('Private Brevo REST key missing.');
const q = new URLSearchParams({ email, days: '1', limit: '500', sort: 'desc' });
const response = await fetch(`https://api.brevo.com/v3/smtp/statistics/events?${q}`, {
  headers: { 'api-key': key, accept: 'application/json' },
  signal: AbortSignal.timeout(20000),
});
if (!response.ok) {
  console.log(JSON.stringify({ status: 'brevo_event_read_failed', http: response.status, values_printed: false }));
  process.exit(1);
}
const payload = await response.json();
const events = Array.isArray(payload.events) ? payload.events : [];
const latest = events.map((item) => ({ event: String(item.event || ''), date: Date.parse(item.date || '') }))
  .filter((item) => Number.isFinite(item.date))
  .sort((a, b) => b.date - a.date)[0];
console.log(JSON.stringify({
  status: 'brevo_delivery_events_read',
  matched_events_24h: events.length,
  latest_event: latest?.event || null,
  latest_event_age_seconds: latest ? Math.max(0, Math.round((Date.now() - latest.date) / 1000)) : null,
  delivered_events_24h: events.filter((item) => item.event === 'delivered').length,
  values_printed: false,
}));
