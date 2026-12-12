// Deterministic, resumable core business fixture. Requires an empty operational baseline.
// Run `node tools/synthetic_seed/seed_core.mjs --plan` to generate SQL without connecting.
// Hosted execution additionally requires --execute, NEW_COFFEE_SEED_TARGET, PGPASSWORD.
import { createHash } from 'node:crypto';
import { existsSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { spawnSync } from 'node:child_process';

const target = 'webzzasosevzymftgszn';
const root = resolve('tools/synthetic_seed');
const statePath = resolve(root, '.seed_core_checkpoint.json');
const q = value => `'${String(value).replaceAll("'", "''")}'`;
function id(scope, n) {
  const b = Buffer.from(createHash('sha256').update(`new-coffee-v1:${scope}:${n}`).digest().subarray(0, 16));
  b[6] = (b[6] & 15) | 64; b[8] = (b[8] & 63) | 128;
  const h = b.toString('hex');
  return `${h.slice(0,8)}-${h.slice(8,12)}-${h.slice(12,16)}-${h.slice(16,20)}-${h.slice(20)}`;
}
const categories = [
  ['espresso','الإسبريسو','Espresso',12,['إسبريسو','ريستريتو','لونغو','دبل إسبريسو','إسبريسو ماكياتو','كورتادو','بيكولو','إسبريسو بالحبهان','إسبريسو بالبندق','إسبريسو منزوع الكافيين']],
  ['hot-coffee','القهوة الساخنة','Hot Coffee',18,['أمريكانو','لاتيه','كابتشينو','فلات وايت','موكا','سبانيش لاتيه','كاراميل ماكياتو','لاتيه فانيليا','لاتيه قرفة','قهوة بالحليب']],
  ['iced-coffee','القهوة المثلجة','Iced Coffee',21,['آيس أمريكانو','آيس لاتيه','آيس كابتشينو','آيس موكا','آيس سبانيش لاتيه','آيس كراميل','كولد برو بالحليب','آيس فلات وايت','آيس فانيليا لاتيه','آيس بندق لاتيه']],
  ['specialty-coffee','القهوة المختصة','Specialty Coffee',24,['قهوة إثيوبية','قهوة كولومبية','قهوة كينية','قهوة رواندية','قهوة برازيلية','قهوة يمنية','قهوة إندونيسية','قهوة غواتيمالية','قهوة كوستاريكية','قهوة السلفادور']],
  ['filter-coffee','القهوة المقطرة','Filter Coffee',20,['في 60','كيمكس','كاليتا','إيروبرس','سايفون','فرنش برس','قهوة اليوم','تقطير إثيوبي','تقطير كولومبي','تقطير كيني']],
  ['matcha','الماتشا','Matcha',22,['ماتشا لاتيه','آيس ماتشا','ماتشا بالفانيليا','ماتشا بالفراولة','ماتشا بالعسل','ماتشا جوز الهند','ماتشا سبانيش','ماتشا بالتوت','ماتشا بالمانجو','ماتشا بالنعناع']],
  ['tea','الشاي','Tea',14,['شاي أحمر','شاي أخضر','شاي كرك','شاي نعناع','شاي بابونج','شاي ياسمين','شاي خوخ','شاي زنجبيل','شاي ليمون','شاي إنجليزي']],
  ['chocolate','الشوكولاتة','Chocolate',19,['شوكولاتة ساخنة','شوكولاتة داكنة','موكا شوكولاتة','آيس شوكولاتة','شوكولاتة بالنعناع','شوكولاتة بالبندق','شوكولاتة بيضاء','شوكولاتة بالكراميل','شوكولاتة بالمارشميلو','شوكولاتة بالقرفة']],
  ['cold-beverages','المشروبات الباردة','Cold Beverages',17,['ليمون نعناع','شاي خوخ مثلج','عصير برتقال','عصير مانجو','عصير فراولة','موهيتو توت','موهيتو ليمون','سلاش خوخ','سلاش مانجو','ماء فوار بالليمون']],
  ['desserts','الحلويات','Desserts',23,['تشيز كيك','براونيز','تيراميسو','كيك تمر','كيك شوكولاتة','كيك جزر','كوكيز شوكولاتة','كوكيز فستق','كريم بروليه','كيك ليمون']],
  ['bakery','المخبوزات','Bakery',16,['كرواسون زبدة','كرواسون جبن','كرواسون شوكولاتة','دانش تفاح','مافن توت','مافن شوكولاتة','سينابون','فطيرة سبانخ','ساندويتش حلومي','ساندويتش ديك رومي']],
  ['coffee-beans','حبوب القهوة','Coffee Beans',55,['حبوب إثيوبيا','حبوب كولومبيا','حبوب كينيا','حبوب رواندا','حبوب البرازيل','حبوب اليمن','خلطة البيت','خلطة الإسبريسو','حبوب إندونيسيا','حبوب غواتيمالا']],
];
const enNames = ['Classic','House','Signature','Reserve','Light','Rich','Smooth','Roaster’s','Seasonal','Select'];
const branchNames = [
  ['RIY-NARJIS','النرجس','Al Narjis',24.8236,46.6406],
  ['RIY-OLAYA','العليا','Olaya',24.6915,46.6854],
  ['RIY-MALQA','الملقا','Al Malqa',24.7997,46.6072],
  ['RIY-RABWA','الربوة','Al Rabwah',24.6812,46.7477],
  ['RIY-QIRAWAN','القيروان','Al Qirawan',24.8387,46.5809],
];
const phases = [];
const validate = (table, ids) => `do $$ begin if (select count(*) from ${table} where id in (${ids.map(x=>q(x)).join(',')})) <> ${ids.length} then raise exception 'synthetic seed validation failed for ${table}'; end if; end $$;`;
const branchSql = [];
for (const [i, [code, ar, en, lat, lon]] of branchNames.entries()) {
  branchSql.push(`insert into core.branches(id,brand_id,code,name_ar,name_en,address,address_ar,address_en,latitude,longitude,is_active,opens_at,closes_at,legal_name,vat_number) select '${id('branch',i)}',id,${q(code)},${q(`فرع ${ar}`)},${q(`${en} Branch`)},${q(`Riyadh - ${en}`)},${q(`الرياض - ${ar}`)},${q(`Riyadh - ${en}`)},${lat},${lon},true,'07:00','23:00',${q('شركة غيم وسحب التجريبية')},'300000000000003' from core.brands order by created_at,id limit 1 on conflict (id) do update set legal_name=excluded.legal_name,vat_number=excluded.vat_number;`);
  for (let z=0;z<4;z++) {
    const zone=id('zone',i*4+z);
    branchSql.push(`insert into core.delivery_zones(id,brand_id,name_ar,name_en,delivery_fee,min_order_amount,estimated_minutes,is_active,center_latitude,center_longitude,radius_km,priority) select '${zone}',id,${q(`${ar} ${['الشمالي','الشرقي','الجنوبي','الغربي'][z]}`)},${q(`${en} ${['North','East','South','West'][z]}`)},${6+z*2},25,${25+z*5},true,${lat+(z===0?.01:z===2?-.01:0)},${lon+(z===1?.01:z===3?-.01:0)},3,${100+z} from core.brands order by created_at,id limit 1 on conflict (id) do nothing;`);
    branchSql.push(`insert into core.delivery_zone_branches(zone_id,branch_id) values ('${zone}','${id('branch',i)}') on conflict do nothing;`);
  }
}
branchSql.push(validate('core.branches',branchNames.map((_,i)=>id('branch',i))));
branchSql.push(validate('core.delivery_zones',Array.from({length:20},(_,i)=>id('zone',i))));
phases.push(['branches_zones',branchSql]);
const catalogSql=[];
let p=0;
for (const [c, [slug, ar, en, base, names]] of categories.entries()) {
  const cat=id('category',c);
  catalogSql.push(`insert into catalog.categories(id,name_ar,name_en,description_ar,description_en,sort_order,is_active,slug) values ('${cat}',${q(ar)},${q(en)},${q(`مجموعة مختارة من ${ar} محضرة بعناية في غيم وسحب`)},${q(`A carefully prepared ${en.toLowerCase()} selection at Ghem & Sohob`)},${c+1},true,${q(slug)}) on conflict (id) do nothing;`);
  for (let n=0;n<names.length;n++,p++) {
    const price=base+(n%4)*2;
    catalogSql.push(`insert into catalog.products(id,category_id,sku,slug,name_ar,name_en,description_ar,description_en,base_price,is_active,is_featured,prep_minutes,sort_order) values ('${id('product',p)}','${cat}',${q(`GS-${String(p+1).padStart(3,'0')}`)},${q(`${slug}-${n+1}`)},${q(names[n])},${q(`${enNames[n]} ${en}`)},${q(`${names[n]} بمكونات مختارة، يقدم طازجًا في غيم وسحب`)},${q(`${enNames[n]} ${en.toLowerCase()} made fresh with carefully selected ingredients`)},${price},true,${n<2},${slug==='coffee-beans'?0:5},${n+1}) on conflict (id) do nothing;`);
  }
}
catalogSql.push(validate('catalog.categories',categories.map((_,i)=>id('category',i))));
catalogSql.push(validate('catalog.products',Array.from({length:120},(_,i)=>id('product',i))));
phases.push(['catalog_120',catalogSql]);
const optionSql=[];
const groups=[['size','الحجم','Size',[['small','صغير','Small',0],['medium','وسط','Medium',3],['large','كبير','Large',6]]],['milk','نوع الحليب','Milk',[['regular','عادي','Regular',0],['oat','شوفان','Oat',4],['almond','لوز','Almond',4]]],['extras','الإضافات','Extras',[['shot','جرعة إضافية','Extra shot',5],['vanilla','فانيليا','Vanilla',3],['caramel','كراميل','Caramel',3],['cream','كريمة','Cream',3]]]];
for (const [g,[code,ar,en,vals]] of groups.entries()) {
  const gid=id('group',g);
  optionSql.push(`insert into catalog.option_groups(id,code,name_ar,name_en,selection_type,min_select,max_select,is_required,applies_to) values ('${gid}',${q(code)},${q(ar)},${q(en)},${q(code==='extras'?'multiple':'single')},0,${code==='extras'?3:1},false,'products') on conflict (id) do nothing;`);
  for (const [v,[vcode,varName,ven,delta]] of vals.entries()) optionSql.push(`insert into catalog.option_values(id,group_id,code,name_ar,name_en,price_delta,sort_order,is_default) values ('${id('value',g*10+v)}','${gid}',${q(vcode)},${q(varName)},${q(ven)},${delta},${v},${v===0}) on conflict (id) do nothing;`);
}
for(let i=0;i<120;i++) {
  for(let g=0;g<2;g++) optionSql.push(`insert into catalog.product_option_groups(product_id,group_id,sort_order) values ('${id('product',i)}','${id('group',g)}',${g}) on conflict do nothing;`);
  if(i%2===0) optionSql.push(`insert into catalog.product_option_groups(product_id,group_id,sort_order) values ('${id('product',i)}','${id('group',2)}',2) on conflict do nothing;`);
  for(let b=0;b<5;b++) optionSql.push(`insert into catalog.branch_product_pricing(branch_id,product_id,is_available,is_featured,price_override) values ('${id('branch',b)}','${id('product',i)}',true,${i%10===0},${i%13===0?String(18+(i%4)*2):'null'}) on conflict do nothing;`);
}
optionSql.push(validate('catalog.option_groups',groups.map((_,i)=>id('group',i))));
optionSql.push(validate('catalog.option_values',groups.flatMap((g,i)=>g[3].map((_,j)=>id('value',i*10+j)))));
phases.push(['options_branch_pricing',optionSql]);
const commercialSql=[];
for(let i=0;i<15;i++) {
  const bundle=id('bundle',i);
  commercialSql.push(`insert into catalog.bundles(id,name_ar,name_en,description_ar,description_en,bundle_price,sort_order,is_active) values ('${bundle}',${q(`باقة غيم وسحب ${i+1}`)},${q(`Ghem & Sohob Pairing ${i+1}`)},${q('مشروب مختار مع حلوى أو مخبوز طازج')},${q('A selected drink paired with a fresh dessert or bakery item')},${30+(i%5)*5},${i+1},true) on conflict (id) do nothing;`);
  for(let j=0;j<2;j++) commercialSql.push(`insert into catalog.bundle_items(id,bundle_id,product_id,quantity,sort_order) values ('${id('bundle_item',i*2+j)}','${bundle}','${id('product',j===0?i%50:90+i%20)}',1,${j}) on conflict (id) do nothing;`);
}
commercialSql.push(validate('catalog.bundles',Array.from({length:15},(_,i)=>id('bundle',i))));
phases.push(['commercial_bundles',commercialSql]);
const marketingSql=[];
for(let i=0;i<30;i++) {
  const percent=i%3===0, value=percent?10+(i%4)*5:5+(i%4)*3;
  marketingSql.push(`insert into marketing.coupons(id,code,title_ar,title_en,description_ar,description_en,discount_type,discount_value,max_discount,min_order_amount,applies_to,usage_limit,per_user_limit,is_active) values ('${id('coupon',i)}',${q(`GS${String(i+1).padStart(2,'0')}`)},${q(`عرض القهوة ${i+1}`)},${q(`Coffee Offer ${i+1}`)},${q('خصم على طلبك القادم من غيم وسحب')},${q('A saving on your next Ghem & Sohob order')},${q(percent?'percentage':'fixed_amount')},${value},${percent?30:'null'},25,'all',${100+i*10},1,true) on conflict (id) do nothing;`);
}
for(let i=0;i<20;i++) marketingSql.push(`insert into marketing.campaigns(id,name,channel,purpose,status) values ('${id('campaign',i)}',${q(`Ghem & Sohob ${['Coffee Week','New Menu','Loyalty Rewards','Weekend Pairings'][i%4]} ${i+1}`)},${q(['push','email','sms','whatsapp'][i%4])},${q(i%3===0?'loyalty_marketing':'offers')},'draft') on conflict (id) do nothing;`);
marketingSql.push(validate('marketing.coupons',Array.from({length:30},(_,i)=>id('coupon',i))));
marketingSql.push(validate('marketing.campaigns',Array.from({length:20},(_,i)=>id('campaign',i))));
phases.push(['commercial_marketing',marketingSql]);

mkdirSync(root,{recursive:true});
const execute=process.argv.includes('--execute');
if(execute && (process.env.NEW_COFFEE_SEED_TARGET!==target || !process.env.PGPASSWORD)) throw Error('Explicit project target and PGPASSWORD are required.');
const checkpoint=existsSync(statePath)?JSON.parse(readFileSync(statePath,'utf8')):{project_ref:target,done:[]};
if(checkpoint.project_ref!==target) throw Error('Checkpoint project mismatch');
const psql=resolve('.tmp/postgres-tools/bin/psql.exe');
function run(sql) {
  const result=spawnSync(psql,['-X','-v','ON_ERROR_STOP=1','-h',`db.${target}.supabase.co`,'-U','postgres','-d','postgres','-f','-'],{input:sql,encoding:'utf8',env:{...process.env,PGCONNECT_TIMEOUT:'15'},maxBuffer:1024*1024*8});
  if(result.status!==0) throw Error(`psql failed: ${result.stderr.slice(0,1200)}`);
}
for(const [name,statements] of phases) {
  const sql=`begin;\n${statements.join('\n')}\ncommit;\n`;
  writeFileSync(resolve(root,`${name}.sql`),sql);
  if(!execute || checkpoint.done.includes(name)) continue;
  if(checkpoint.done.length===0) run(`do $$ begin if (select count(*) from core.brands) <> 1 or (select count(*) from core.branches) <> 0 or (select count(*) from catalog.categories) <> 0 or (select count(*) from catalog.products) <> 0 then raise exception 'core seed requires one preserved brand and an empty operational baseline'; end if; end $$;`);
  run(sql);
  checkpoint.done.push(name); writeFileSync(statePath,JSON.stringify(checkpoint,null,2));
}
console.log(`Generated ${phases.length} ordered phases. ${execute?'Executed completed phases.':'Plan only; no hosted writes.'}`);
