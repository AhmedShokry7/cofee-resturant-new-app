// Idempotent GoTrue admin helper for the explicitly synthetic development dataset.
// It creates confirmed example-domain users without invitations or email delivery,
// and can later remove only accounts that are not linked to staff/admin identities.
import { randomBytes } from 'node:crypto';

const project = 'webzzasosevzymftgszn';
const target = process.env.NEW_COFFEE_SEED_TARGET;
const serviceKey = process.env.SUPABASE_SERVICE_ROLE_KEY || process.env.SERVICE_ROLE_KEY;
const action = process.argv[2];
const marker = 'coffee-demo-2026-12';
if (!['seed', 'prune'].includes(action)) throw new Error('Use: node demo_auth_admin.mjs seed|prune');
if (target !== project || !serviceKey) throw new Error('Explicit target and service role key are required');

const base = `https://${project}.supabase.co`;
const headers = { apikey: serviceKey, Authorization: `Bearer ${serviceKey}`, 'Content-Type': 'application/json' };
async function api(path, init = {}) {
  const response = await fetch(`${base}${path}`, { ...init, headers, signal: AbortSignal.timeout(30000) });
  if (!response.ok) throw new Error(`Supabase admin API failed (${response.status})`);
  return response.status === 204 ? null : response.json();
}
async function listUsers() {
  const users = [];
  for (let page = 1; ; page++) {
    const body = await api(`/auth/v1/admin/users?page=${page}&per_page=1000`);
    const batch = Array.isArray(body) ? body : body.users;
    if (!Array.isArray(batch)) throw new Error('Unexpected Auth admin list response');
    users.push(...batch);
    if (batch.length < 1000) return users;
  }
}

const arFirst = ['نورة', 'ريم', 'لينا', 'جود', 'سارة', 'مها', 'دانة', 'هيا', 'ليان', 'أمل', 'عبدالله', 'فيصل', 'عمر', 'سلمان', 'تركي', 'مازن', 'خالد', 'راكان', 'يوسف', 'بدر'];
const arLast = ['العتيبي', 'الحربي', 'القحطاني', 'الشمري', 'الدوسري', 'الغامدي', 'الزهراني', 'السبيعي', 'الشهري', 'المطيري'];
const enFirst = ['Ava', 'Noah', 'Maya', 'Omar', 'Lina', 'Adam', 'Sara', 'Zayn', 'Nora', 'Elias', 'Hana', 'Rayan', 'Mila', 'Sami', 'Layla', 'Yusuf', 'Amira', 'Faris', 'Jana', 'Kareem'];
const enLast = ['Haddad', 'Nasser', 'Rahman', 'Saleh', 'Khalil', 'Mansour', 'Farouk', 'Malik', 'Aziz', 'Darwish'];
const displayName = (i, kind) => i % 2 === 0
  ? `${arFirst[(i * 7 + (kind === 'employee' ? 3 : 0)) % arFirst.length]} ${arLast[(i * 3) % arLast.length]}`
  : `${enFirst[(i * 7) % enFirst.length]} ${enLast[(i * 3) % enLast.length]}`;
const emailFor = (kind, i) => `${kind === 'employee' ? 'demo-employee' : 'demo-customer'}-${String(i + 1).padStart(3, '0')}@newcoffee.example`;

if (action === 'seed') {
  const live = new Map((await listUsers()).map(user => [user.email?.toLowerCase(), user]));
  let created = 0;
  for (const [kind, quantity] of [['customer', 100], ['employee', 10]]) {
    for (let i = 0; i < quantity; i++) {
      const email = emailFor(kind, i);
      const existing = live.get(email);
      if (existing) {
        if (existing.user_metadata?.synthetic_demo !== true || existing.user_metadata?.demo_dataset !== marker || existing.user_metadata?.record_type !== kind) {
          throw new Error(`Refusing to reuse an unrelated Auth account: ${email}`);
        }
        continue;
      }
      const name = displayName(i, kind);
      const user = await api('/auth/v1/admin/users', {
        method: 'POST',
        body: JSON.stringify({
          email,
          password: randomBytes(32).toString('base64url') + 'Aa9!',
          email_confirm: true,
          user_metadata: { full_name: name, synthetic_demo: true, demo_dataset: marker, record_type: kind, locale: i % 2 === 0 ? 'ar' : 'en' },
        }),
      });
      if (!user?.id) throw new Error('Auth create response omitted the user id');
      live.set(email, user);
      created++;
    }
  }
  console.log(JSON.stringify({ action, target: project, customers: 100, employees: 10, created, email_delivery: 'none' }));
} else {
  const staff = await api('/rest/v1/staff_members?select=user_id', { headers: { ...headers, Accept: 'application/vnd.pgrst.object+json', 'Accept-Profile': 'identity', 'Content-Profile': 'identity' } }).catch(async error => {
    throw new Error(`Could not establish protected staff identities; no users were deleted (${error.message})`);
  });
  const admins = await api('/rest/v1/admins?select=user_id', { headers: { ...headers, Accept: 'application/json', 'Accept-Profile': 'identity', 'Content-Profile': 'identity' } });
  const protectedIds = new Set([...(Array.isArray(staff) ? staff : [staff]).map(row => row.user_id), ...(Array.isArray(admins) ? admins : [admins]).map(row => row.user_id)].filter(Boolean));
  const users = await listUsers();
  const keepDemo = user => user.user_metadata?.synthetic_demo === true && user.user_metadata?.demo_dataset === marker;
  const deletions = users.filter(user => !protectedIds.has(user.id) && !keepDemo(user));
  for (const user of deletions) await api(`/auth/v1/admin/users/${encodeURIComponent(user.id)}`, { method: 'DELETE' });
  console.log(JSON.stringify({ action, target: project, removed_nonstaff_users: deletions.length, protected_staff_or_admins: protectedIds.size, synthetic_demo_users_preserved: users.filter(keepDemo).length }));
}
