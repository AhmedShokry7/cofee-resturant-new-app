import { pipeline } from '@huggingface/transformers';
const developmentCases = [
 {lang:'en',q:'query: The customer does not consume dairy.',p:['passage: Prefers plant based milk in coffee.','passage: Enjoys full cream milk.'],relevant:0},
 {lang:'ar',q:'query: العميل لا يشرب الحليب ومشتقاته.',p:['passage: يفضل بدائل الحليب النباتية مع القهوة.','passage: يحب الحليب كامل الدسم.'],relevant:0},
 {lang:'egyptian',q:'query: العميل مش بيحب المكسرات.',p:['passage: حساسية من المكسرات.','passage: يفضل شراب اللوز.'],relevant:0},
 {lang:'en_ar',q:'query: customer prefers oat milk with iced latte',p:['passage: يفضل حليب الشوفان مع الآيس لاتيه.','passage: يحب الشاي الأخضر.'],relevant:0},
 {lang:'ar_en',q:'query: يفضل قهوة خفيفة من غير سكر',p:['passage: Prefers mild coffee without added sugar.','passage: Likes very sweet caramel drinks.'],relevant:0},
 {lang:'saudi',q:'query: وش يطلب غالبا اذا جا الفرع؟',p:['passage: عادة يطلب لاتيه بارد.','passage: غالبا يطلب شاي ساخن.'],relevant:0},
 {lang:'egyptian',q:'query: عايز حاجة من غير سكر خالص',p:['passage: يفضل مشروبات غير محلاة.','passage: يفضل إضافة الكراميل والسكر.'],relevant:0},
 {lang:'en',q:'query: The customer likes quiet places to sit.',p:['passage: يفضل الجلوس في مكان هادئ.','passage: يحب الأماكن المزدحمة.'],relevant:0},
 {lang:'ar',q:'query: يفضل الجلوس في مكان هادئ',p:['passage: Customer prefers a quiet seating area.','passage: Customer likes crowded places.'],relevant:0},
 {lang:'en_ar',q:'query: remembers the previous order was decaf',p:['passage: آخر طلب كان قهوة منزوعة الكافيين.','passage: آخر طلب كان إسبرسو عادي.'],relevant:0},
 {lang:'ar_en',q:'query: آخر مرة طلب لاتيه ساخن',p:['passage: Last order was a hot latte.','passage: Last order was iced tea.'],relevant:0},
 {lang:'saudi',q:'query: العميل يبغى حليب شوفان',p:['passage: Customer wants oat milk.','passage: Customer wants whole milk.'],relevant:0},
 {lang:'ar',q:'query: يفضل قهوة بدون كافيين في الليل',p:['passage: Prefers decaf coffee at night.','passage: Prefers regular espresso late at night.'],relevant:0},
 {lang:'en',q:'query: customer prefers takeaway rather than dining in',p:['passage: يفضل الطلبات الخارجية بدلا من الجلوس.','passage: يفضل تناول الطعام داخل المقهى.'],relevant:0},
 {lang:'ar',q:'query: يفضل الدفع نقدا',p:['passage: Customer prefers to pay in cash.','passage: Customer prefers card payments.'],relevant:0},
 {lang:'mixed',q:'query: يحب iced americano بدون سكر',p:['passage: Likes unsweetened iced Americano.','passage: Likes sweet hot chocolate.'],relevant:0},
 {lang:'en',q:'query: The customer prefers early morning cafe visits.',p:['passage: يفضل زيارة المقهى في الصباح الباكر.','passage: Prefers visiting late at night.'],relevant:0},
 {lang:'ar',q:'query: لا يحب نكهة القرفة في القهوة',p:['passage: Dislikes cinnamon flavor in coffee.','passage: Likes cinnamon rolls and syrup.'],relevant:0},
 {lang:'egyptian',q:'query: بحب القهوة الغامقة ومش بحب الفاتحة',p:['passage: Prefers a dark roast over a light roast.','passage: Prefers light roasted coffee.'],relevant:0},
 {lang:'en_ar',q:'query: Customer enjoys iced drinks during summer',p:['passage: يحب المشروبات المثلجة في الصيف.','passage: يفضل المشروبات الساخنة في الصيف.'],relevant:0},
 {lang:'ar_en',q:'query: ما يحبش المحليات الصناعية',p:['passage: Avoids artificial sweeteners.','passage: Likes zero calorie sweeteners.'],relevant:0},
 {lang:'ar',q:'query: عنده حساسية من الحليب',p:['passage: Has a dairy allergy.','passage: Enjoys cheese and whole milk.'],relevant:0},
 {lang:'saudi',q:'query: يبي مكان هادي يذاكر فيه',p:['passage: Prefers a quiet place to study.','passage: Prefers loud busy places.'],relevant:0},
 {lang:'egyptian',q:'query: بحب أقعد بره في الهوا',p:['passage: Prefers outdoor seating.','passage: Prefers indoor seating.'],relevant:0},
 {lang:'en',q:'query: Customer would rather drink tea than coffee.',p:['passage: يفضل الشاي على القهوة.','passage: Prefers espresso over tea.'],relevant:0},
 {lang:'ar_en',q:'query: prefers decaf espresso after dinner',p:['passage: يفضل إسبرسو منزوع الكافيين بعد العشاء.','passage: يفضل إسبرسو عادي بعد العشاء.'],relevant:0},
 {lang:'mixed',q:'query: العميل prefers takeaway orders',p:['passage: يفضل استلام الطلبات خارج المقهى.','passage: يفضل الجلوس داخل المقهى.'],relevant:0},
 {lang:'saudi',q:'query: وش الحليب اللي يناسبه؟ ما ياخذ لاكتوز',p:['passage: Needs lactose-free milk.','passage: Prefers regular whole milk.'],relevant:0},
 {lang:'ar',q:'query: ما يفضل المشروبات الحلوة كثير',p:['passage: Avoids very sweet drinks.','passage: Loves extra sweet drinks.'],relevant:0},
 {lang:'egyptian',q:'query: مش بيحب ريحة القهوة القوية',p:['passage: Prefers mild coffee aroma.','passage: Prefers strong roasted coffee aroma.'],relevant:0},
 {lang:'en_ar',q:'query: remembers customer prefers table near window',p:['passage: يفضل طاولة بجوار النافذة.','passage: يفضل الجلوس قرب المدخل.'],relevant:0},
];
const isHoldout = process.argv.includes('--holdout');
const isMiniLm = process.argv.includes('--model=minilm');
const modelId = isMiniLm
  ? 'Xenova/paraphrase-multilingual-MiniLM-L12-v2'
  : 'Xenova/multilingual-e5-small';
const cases = isHoldout
  ? JSON.parse(await (await import('node:fs/promises')).readFile(
      new URL('./holdout.json', import.meta.url), 'utf8'))
  : developmentCases;
if (!Array.isArray(cases) || cases.length === 0 || cases.some((item) =>
  !item || typeof item.lang !== 'string' || typeof item.q !== 'string' ||
  !Array.isArray(item.p) || item.p.length !== 2 ||
  !item.p.every((passage) => typeof passage === 'string') ||
  ![0, 1].includes(item.relevant)
)) throw new Error('invalid evaluation case');
const coldStart = performance.now();
const extractor = await pipeline('feature-extraction', modelId, { dtype: 'q8' });
const modelLoadMs = performance.now() - coldStart;
const inferenceMs = [];
async function vector(text){const start=performance.now();const input=isMiniLm?text.replace(/^(query|passage):\s*/,''):text;const output=await extractor(input,{pooling:'mean',normalize:true});inferenceMs.push(performance.now()-start);return Array.from(output.data);}
const cosine=(a,b)=>a.reduce((s,x,i)=>s+x*b[i],0);
const rows=[];
const tokens = (text) => new Set(text.toLowerCase().replace(/^\w+:\s*/, '').match(/[\p{L}\p{N}]+/gu) ?? []);
const overlap = (a,b) => {const x=tokens(a),y=tokens(b);let n=0;for(const token of x)if(y.has(token))n++;return n/Math.max(1,x.size+y.size-n);};
for(let i=0;i<cases.length;i++){const item=cases[i];const passages=i%2===0?item.p:[...item.p].reverse();const relevant=i%2===0?item.relevant:1-item.relevant;const q=await vector(item.q);const ps=await Promise.all(passages.map(vector));const scores=ps.map(p=>cosine(q,p));const lexical=passages.map(p=>overlap(item.q,p));const modelRank=scores[0]>scores[1]?0:scores[1]>scores[0]?1:-1;const lexicalRank=lexical[0]>lexical[1]?0:lexical[1]>lexical[0]?1:-1;rows.push({language:item.lang,modelHit:modelRank===relevant,lexicalHit:lexicalRank===relevant,modelTie:modelRank<0,lexicalTie:lexicalRank<0,scores:scores.map(x=>+x.toFixed(4)),overlap:lexical.map(x=>+x.toFixed(4))});}
const summary=(key)=>({top1:rows.filter(x=>x[key]).length,cases:rows.length,accuracy:rows.filter(x=>x[key]).length/rows.length});
const quantile=(values,q)=>{const sorted=[...values].sort((a,b)=>a-b);return sorted[Math.ceil(q*sorted.length)-1]??0;};
console.log(JSON.stringify({dataset:isHoldout?'held_out_synthetic_v1':'development_probe_v1',model:`${modelId} q8`,modelLoadMs:+modelLoadMs.toFixed(2),embeddingLatencyMs:{calls:inferenceMs.length,p50:+quantile(inferenceMs,.5).toFixed(2),p95:+quantile(inferenceMs,.95).toFixed(2),total:+inferenceMs.reduce((sum,x)=>sum+x,0).toFixed(2)},modelResult:summary('modelHit'),lexicalResult:summary('lexicalHit'),byLanguage:Object.fromEntries([...new Set(rows.map(x=>x.language))].map(l=>[l,{model:rows.filter(x=>x.language===l).filter(x=>x.modelHit).length+'/'+rows.filter(x=>x.language===l).length,lexical:rows.filter(x=>x.language===l).filter(x=>x.lexicalHit).length+'/'+rows.filter(x=>x.language===l).length}])),rows},null,2));

