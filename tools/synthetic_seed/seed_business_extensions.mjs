// Additional visible business records. All identities and links are deterministic.
import { createHash } from 'node:crypto';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { spawnSync } from 'node:child_process';

const root = resolve('tools/synthetic_seed');
const project = 'webzzasosevzymftgszn';
const auth = JSON.parse(readFileSync(resolve(root, '.seed_auth_checkpoint.json'), 'utf8'));
if (auth.project !== project || Object.keys(auth.created).length !== 1040) throw Error('Auth seed incomplete');
const execute = process.argv.includes('--execute');
if (execute && (process.env.NEW_COFFEE_SEED_TARGET !== project || !process.env.PGPASSWORD)) throw Error('Explicit hosted target and password required');
const statePath = resolve(root, '.seed_business_extensions_checkpoint.json');
const state = existsSync(statePath) ? JSON.parse(readFileSync(statePath, 'utf8')) : { project, done: [] };
if (state.project !== project) throw Error('Checkpoint project mismatch');
const q = value => `'${String(value).replaceAll("'", "''")}'`;
function id(scope, n) {
  const bytes = Buffer.from(createHash('sha256').update(`new-coffee-v1:${scope}:${n}`).digest().subarray(0, 16));
  bytes[6] = (bytes[6] & 15) | 64;
  bytes[8] = (bytes[8] & 63) | 128;
  const hex = bytes.toString('hex');
  return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20)}`;
}
const customer = n => auth.created[`customer${String(n).padStart(4, '0')}@newcoffee.example`];
const phases = [];

const bannerNames = [
  ['قهوة الصباح المختارة', 'Morning Coffee Picks', 'ابدأ يومك بفنجان من تحميصتنا المختارة.', 'Start your day with one of our carefully roasted coffees.'],
  ['الإسبريسو كما تحبه', 'Espresso Your Way', 'نكهة مركزة وخيارات تناسب ذوقك.', 'Bold flavour with options to suit your taste.'],
  ['انتعاش القهوة الباردة', 'Iced Coffee Refresh', 'مشروبات باردة لأيام الرياض الدافئة.', 'Cool coffee for warm Riyadh days.'],
  ['لحظة ماتشا هادئة', 'A Matcha Moment', 'استمتع بماتشا ناعمة ومتوازنة.', 'Enjoy smooth, balanced matcha.'],
  ['حلوى مع كل رشفة', 'Dessert with Every Sip', 'اختر حلوى طازجة بجانب قهوتك.', 'Pair your coffee with a fresh dessert.'],
  ['حبوب لقهوة البيت', 'Beans for Home', 'خذ تجربة غيم وسحب إلى مطبخك.', 'Bring the Ghem & Sohob experience home.'],
  ['قهوة الفلتر اليومية', 'Daily Filter Coffee', 'نكهات واضحة وتحضير متقن.', 'Clear flavours, carefully brewed.'],
  ['الشكولاتة الدافئة', 'Warm Chocolate', 'كوب غني للحظات الهدوء.', 'A rich cup for a quiet moment.'],
  ['مخبوزات طازجة', 'Fresh Bakery Favourites', 'مخبوزات تكمل طلب قهوتك.', 'Fresh bakes to complete your coffee order.'],
  ['اكتشف نكهات الشاي', 'Explore Our Teas', 'خيارات شاي عطرية لكل وقت.', 'Aromatic tea choices for any time.'],
  ['عروض نهاية الأسبوع', 'Weekend Coffee Picks', 'اختيارات مميزة لعطلتك.', 'Special picks for your weekend.'],
  ['مشروبك المفضل قريب منك', 'Your Favourite Nearby', 'اطلب من أقرب فرع لغيم وسحب.', 'Order from your nearest Ghem & Sohob branch.'],
];
const banners = [];
const bannerCategorySlugs = ['hot-drinks','hot-drinks','cold-drinks','hot-drinks','deserts','coffee-gear-beans','pour-over-coffee','hot-drinks','bakery','hot-drinks','pour-over-coffee','hot-drinks'];
const bannerProductIndices = [0,0,20,50,90,110,40,70,100,60,30,10];
for (let i = 0; i < 12; i++) {
  const b = id('banner', i), p = id('product', bannerProductIndices[i]), slug = bannerCategorySlugs[i];
  const title = bannerNames[i], location = i < 5 ? 'hero' : 'inline';
  banners.push(`insert into marketing.banners(id,title_ar,title_en,subtitle_ar,subtitle_en,image_url,cta_label_ar,cta_label_en,target_type,target_id,sort_order,is_published,display_location) select '${b}',${q(title[0])},${q(title[1])},${q(title[2])},${q(title[3])},p.image_url,'تصفح الآن','Explore now','category',c.id,${i + 1},true,'${location}' from catalog.products p cross join catalog.categories c where p.id='${p}' and c.slug=${q(slug)} on conflict (id) do nothing;`);
  banners.push(`insert into marketing.banner_categories(banner_id,category_id,sort_order) select '${b}',c.id,1 from catalog.categories c where c.slug=${q(slug)} on conflict do nothing;`);
  banners.push(`insert into marketing.banner_products(banner_id,product_id,sort_order) values ('${b}','${p}',1) on conflict do nothing;`);
}
phases.push(['banners', banners, `if (select count(*) from marketing.banners where id in (${Array.from({length:12},(_,i)=>q(id('banner',i))).join(',')}))<>12 then raise exception 'banner seed count mismatch'; end if;`]);

const addresses = [];
const labels = ['المنزل', 'العمل', 'عنوان العائلة'];
for (let i = 1; i <= 1000; i++) {
  const lat = (24.65 + (i % 17) * 0.01).toFixed(4), lon = (46.61 + (i % 19) * 0.01).toFixed(4);
  addresses.push(`insert into identity.customer_addresses(id,user_id,label,details,latitude,longitude,is_default) values ('${id('address',i)}','${customer(i)}',${q(labels[i % 3])},${q(`الرياض، حي ${['النرجس','العليا','الملقا','الربوة','القيروان'][i % 5]}، شارع ${i % 25 + 1}`)},${lat},${lon},true) on conflict (id) do nothing;`);
}
phases.push(['addresses', addresses, `if (select count(*) from identity.customer_addresses where id in ('${id('address',1)}','${id('address',1000)}'))<>2 then raise exception 'address seed mismatch'; end if;`]);

const favorites = [];
for (let i = 1; i <= 500; i++) {
  for (let j = 0; j < 2; j++) favorites.push(`insert into engagement.customer_favorites(id,user_id,product_id) values ('${id('favorite',(i-1)*2+j)}','${customer(i)}','${id('product',(i*7+j)%120)}') on conflict do nothing;`);
}
phases.push(['favorites', favorites, `if (select count(*) from engagement.customer_favorites where id in ('${id('favorite',0)}','${id('favorite',999)}'))<>2 then raise exception 'favorite seed mismatch'; end if;`]);

const stock = [];
for (let branch = 0; branch < 5; branch++) for (let product = 0; product < 120; product++) {
  const amount = 12 + (branch * 13 + product * 7) % 65;
  stock.push(`insert into inventory.branch_stock(branch_id,product_id,quantity_on_hand,quantity_reserved,reorder_level) values ('${id('branch',branch)}','${id('product',product)}',${amount},0,8) on conflict do nothing;`);
}
phases.push(['branch_stock', stock, `if (select count(*) from inventory.branch_stock where branch_id in (${Array.from({length:5},(_,i)=>q(id('branch',i))).join(',')}))<600 then raise exception 'branch stock seed mismatch'; end if;`]);

const psql = resolve('.tmp/postgres-tools/bin/psql.exe');
const pgHost = process.env.NEW_COFFEE_PG_HOST ?? `db.${project}.supabase.co`;
const pgUser = process.env.NEW_COFFEE_PG_USER ?? 'postgres';
for (const [name, statements, check] of phases) {
  const sql = `begin;\nselect pg_advisory_xact_lock(hashtext('new-coffee-business-extensions'));\ndo $seed$ begin\n${statements.join('\n')}\n${check}\nend $seed$;\ncommit;\n`;
  writeFileSync(resolve(root, `extensions_${name}.sql`), sql);
  if (!execute || state.done.includes(name)) continue;
  const result = spawnSync(psql, ['-X','-v','ON_ERROR_STOP=1','-h',pgHost,'-U',pgUser,'-d','postgres','-f','-'], { input: sql, encoding: 'utf8', env: { ...process.env, PGCONNECT_TIMEOUT: '15' }, maxBuffer: 8 * 1024 * 1024 });
  if (result.status !== 0) throw Error(`${name} failed: ${result.stderr.slice(0, 1000)}`);
  state.done.push(name);
  writeFileSync(statePath, JSON.stringify(state, null, 2));
  console.log(`Business extension complete: ${name}`);
}
if (!execute) console.log('Generated four extension phases; no hosted writes.');
