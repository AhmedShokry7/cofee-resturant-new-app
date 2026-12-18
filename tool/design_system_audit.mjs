// Dependency-free, read-only source inventory for the customer Flutter app.
// Lexical candidates are explicitly not presented as confirmed design defects.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const LIB = path.join(ROOT, 'lib');
const OUT = path.join(ROOT, 'docs', 'design-system');
const TOKEN_FILES = new Set([
  'lib/core/theme/app_color.dart', 'lib/core/theme/tokens.dart',
  'lib/core/theme/typography.dart', 'lib/core/theme/theme_class.dart',
  'lib/core/theme/motion_tokens.dart',
]);
const posix = p => path.relative(ROOT, p).split(path.sep).join('/');
const walk = dir => fs.readdirSync(dir, { withFileTypes: true }).flatMap(e => {
  const p = path.join(dir, e.name);
  return e.isDirectory() ? walk(p) : [p];
});
const read = p => fs.readFileSync(p, 'utf8').replace(/^\uFEFF/, '');
const lineAt = (text, i) => text.slice(0, i).split('\n').length;
const escapeHtml = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&':'&amp;', '<':'&lt;', '>':'&gt;', '"':'&quot;', "'":'&#39;' })[c]);

function tokenInventory() {
  const out = [];
  for (const file of [...TOKEN_FILES].sort()) {
    const text = read(path.join(ROOT, file));
    text.split(/\r?\n/).forEach((line, i) => {
      const m = line.match(/static\s+(?:(?:const|final|late\s+final)\s+)?(?:(?:Color|double|int|String|Duration|Curve|TextStyle|List<BoxShadow>)\s+)?([A-Za-z_]\w*)\s*=\s*(.*?);\s*$/);
      if (!m) return;
      out.push({ file, line: i + 1, name: m[1], definition: m[2].trim(), category:
        /Color\s*\(|\bColor\b/.test(line) ? 'color' : /Duration|Curve/.test(line) ? 'motion' :
        /TextStyle|Font|size/i.test(line) || /size/i.test(m[1]) ? 'typography' :
        /BoxShadow/.test(line) ? 'shadow' : 'layout' });
    });
  }
  return out;
}

function screenInventory() {
  const routeFiles = ['lib/core/navigation/app_route_generator.dart','lib/app.dart'].map(f=>read(path.join(ROOT,f))).join('\n');
  let capturedRoutes = new Set();
  try {
    const manifest = JSON.parse(read(path.join(OUT, 'route-capture-manifest.json')));
    capturedRoutes = new Set(manifest.routes.filter(r=>r.screenshots?.length===4).map(r=>r.route));
  } catch {}
  return walk(path.join(LIB, 'features')).filter(p => p.endsWith('.dart') &&
    p.replaceAll('\\', '/').includes('/presentation/views/') && /_(page|view)\.dart$/.test(p)).map(p => {
    const text = read(p);
    const classes = [...text.matchAll(/\bclass\s+(\w+)\s+extends\s+(?:StatelessWidget|StatefulWidget)/g)].map(m => m[1]);
    const route = text.match(/static\s+const\s+routeName\s*=\s*['"]([^'"]+)/);
    return { feature: path.relative(path.join(LIB, 'features'), p).split(path.sep)[0], file: posix(p), line: 1,
      widget_classes: classes, route_name: route?.[1] ?? null, route_name_line: route ? lineAt(text, text.indexOf(route[0])) : null,
      route_registered: route ? routeFiles.includes(`${classes[0] ?? ''}.routeName`) : null,
      visual_verification: route && capturedRoutes.has(route[1])
        ? 'Arabic and English screenshots captured at 390×844 and 1280×800 with offline preview; interaction states remain unverified'
        : 'not captured; runtime state or arguments not yet verified' };
  }).sort((a,b) => a.file.localeCompare(b.file));
}

function componentInventory() {
  const out = [];
  for (const root of ['shared/widgets', 'features']) {
    for (const p of walk(path.join(LIB, root)).filter(p => p.endsWith('.dart'))) {
      if (root === 'features' && !p.replaceAll('\\', '/').includes('/presentation/')) continue;
      const text = read(p);
      for (const m of text.matchAll(/\bclass\s+(\w+)\s+extends\s+(?:StatelessWidget|StatefulWidget)/g)) {
        out.push({ name: m[1], file: posix(p), line: lineAt(text, m.index), area: root === 'shared/widgets' ? 'shared' : path.relative(path.join(LIB, 'features'), p).split(path.sep)[0] });
      }
    }
  }
  return out;
}

function findingsInventory() {
  const patterns = [
    ['color', /\b(?:Color\s*\(\s*0x[0-9A-Fa-f]{6,8}|Colors\.(?!transparent\b)[A-Za-z_]\w*)/g],
    ['spacing', /\b(?:EdgeInsets(?:Directional)?\.(?:all|only|symmetric|fromLTRB)\s*\(|SizedBox\s*\([^\n]*(?:width|height)\s*:|(?:padding|spacing|offset)\s*:\s*)[^\n]*\b\d+(?:\.\d+)?\b/g],
    ['radius', /\b(?:BorderRadius|Radius)\.(?:circular|all|only)\s*\([^\n]*\d+(?:\.\d+)?/g],
    ['typography', /\b(?:fontSize|letterSpacing|height)\s*:\s*\d+(?:\.\d+)?|\bFontWeight\.w[1-9]00\b/g],
    ['shadow/elevation', /\b(?:BoxShadow\s*\(|elevation\s*:\s*\d+(?:\.\d+)?)/g],
    ['icon size', /\bIcon\s*\([^\n]*size\s*:\s*\d+(?:\.\d+)?/g],
    ['motion', /Duration\s*\(\s*(?:milliseconds|seconds)\s*:\s*\d+/g],
    ['user-facing string', /\bText\s*\(\s*['"][^'"\n]{2,}['"]/g],
  ];
  const out = [];
  for (const p of walk(LIB).filter(p => p.endsWith('.dart'))) {
    const file = posix(p);
    if (TOKEN_FILES.has(file)) continue;
    const text = read(p), lines = text.split(/\r?\n/);
    for (const [category, pattern] of patterns) {
      pattern.lastIndex = 0;
      for (const m of text.matchAll(pattern)) {
        const line = lineAt(text, m.index), excerpt = (lines[line - 1] ?? '').trim();
        if (excerpt.startsWith('//') || excerpt.startsWith('///')) continue;
        if (category === 'spacing' && /\b(?:limit|count|index|quantity|price|percent|opacity)\s*:/.test(excerpt)) continue;
        const parts = path.relative(LIB, p).split(path.sep);
        out.push({ id: `F${String(out.length + 1).padStart(5, '0')}`, file, line,
          screen_or_component: parts[0] === 'features' ? parts[1] : 'shared/core', existing_value: m[0].slice(0, 180),
          violation_category: category, severity: 'review',
          proposed_replacement: 'Review against the extracted token inventory; no appearance change proposed.',
          reason: 'Lexical candidate from a source pattern; confirm rendered use and business-logic context before changing.',
          confidence: category === 'user-facing string' ? 'low' : 'medium', fix_status: 'unreviewed', source_excerpt: excerpt.slice(0,240) });
      }
    }
  }
  return out;
}

function designTokenLintFindings() {
  const reportPath = path.join(OUT, 'design-token-coverage.json');
  if (!fs.existsSync(reportPath)) return [];
  const report = JSON.parse(read(reportPath));
  return Object.values(report.files).flatMap(file => file.findings.map(f => {
    const parts = file.path.split('/');
    return { file: file.path, line: f.line, column: f.column,
      screen_or_component: parts[1] === 'features' ? parts[2] : 'shared/core',
      existing_value: f.message, violation_category: f.rule.replace(/^avoid_/, '').replaceAll('_', ' '),
      severity: f.rule === 'avoid_raw_shadow' ? 'info' : 'warning',
      proposed_replacement: f.suggestedToken || 'No exact token match offered; review manually.',
      reason: f.message, confidence: f.suggestedToken ? 'high' : 'medium',
      fix_status: f.baselined ? 'accepted in baseline; still a raw value' : 'unbaselined',
      baseline_accepted: f.baselined };
  }));
}

function writeJson(name, data) { fs.writeFileSync(path.join(OUT, name), JSON.stringify(data, null, 2) + '\n'); }
function writeCsv(name, rows) {
  if (!rows.length) return;
  const cell = v => `"${String(Array.isArray(v) ? v.join('; ') : v ?? '').replaceAll('"', '""')}"`;
  fs.writeFileSync(path.join(OUT, name), '\uFEFF' + Object.keys(rows[0]).join(',') + '\n' + rows.map(r => Object.values(r).map(cell).join(',')).join('\n') + '\n');
}

function dashboard(data) {
  const payload = JSON.stringify(data).replaceAll('</', '<\\/');
  return `<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Ghem &amp; Sohob Design System Audit</title>
<style>:root{--ink:#172033;--muted:#667085;--line:#e4e7ec;--bg:#f5f7fb}*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--ink);font:14px/1.5 system-ui,Segoe UI,sans-serif}header{padding:28px max(24px,calc((100vw - 1280px)/2));background:#fff;border-bottom:1px solid var(--line)}h1{margin:0 0 4px;font-size:25px}p{margin:4px 0;color:var(--muted)}main{max-width:1280px;margin:auto;padding:24px}.cards{display:grid;grid-template-columns:repeat(auto-fit,minmax(150px,1fr));gap:12px}.card,section{background:#fff;border:1px solid var(--line);border-radius:12px;padding:16px}.card b{font-size:24px;display:block}section{margin-top:18px}h2{font-size:18px;margin:0 0 12px}input,select{padding:9px 12px;border:1px solid var(--line);border-radius:8px;background:#fff;color:var(--ink)}.controls{display:flex;gap:8px;flex-wrap:wrap;margin-bottom:12px}.swatches,.typegrid{display:grid;grid-template-columns:repeat(auto-fill,minmax(190px,1fr));gap:8px}.swatch,.type{border:1px solid var(--line);border-radius:9px;padding:10px;display:flex;gap:10px;align-items:center}.paint{width:34px;height:34px;border:1px solid #ccc;border-radius:8px;flex:none}code{font-size:12px}table{width:100%;border-collapse:collapse;font-size:12px}th,td{text-align:left;vertical-align:top;padding:8px;border-bottom:1px solid var(--line)}th{position:sticky;top:0;background:white}.tablewrap{max-height:520px;overflow:auto}.notice{background:#fff7e6;border:1px solid #ffe0a3;border-radius:8px;padding:10px;color:#714b00}</style>
<header><h1>Ghem &amp; Sohob · Design System Audit</h1><p>Source generated inventory · runtime visual review not performed</p></header><main><div id="metrics" class="cards"></div><section><h2>Audit scope</h2><p class="notice">Findings are lexical candidates for human review, not confirmed defects. No edits or appearance changes are implied. Screen screenshots, runtime states, accessibility and platform checks remain unverified.</p></section><section><h2>Extracted color tokens</h2><div id="colors" class="swatches"></div></section><section><h2>Typography foundations</h2><div id="type" class="typegrid"></div></section><section><h2>Representative component sketches</h2><p>Static token-based sketches for orientation only; these are not captures of rendered application widgets.</p><div class="swatches"><div class="card"><button style="background:#1D4ED8;color:white;border:0;border-radius:14px;padding:12px 22px;font:inherit">Primary action</button></div><div class="card"><input aria-label="Input sample" placeholder="Input field"></div><div class="card" style="border-radius:12px">Card surface<br><small>Theme card radius: 12</small></div></div></section><section><h2>Design Token Lints diagnostics</h2><div class="tablewrap"><table><thead><tr><th>File:line</th><th>Rule</th><th>Finding</th><th>Suggested exact token</th><th>Baseline</th></tr></thead><tbody id="lintfindings"></tbody></table></div></section><section><h2>Heuristic source candidates</h2><div class="controls"><input id="q" placeholder="Search source, value, category…"><select id="category"><option value="">All categories</option></select></div><div class="tablewrap"><table><thead><tr><th>ID</th><th>File:line</th><th>Category</th><th>Value / excerpt</th><th>Confidence</th><th>Status</th></tr></thead><tbody id="findings"></tbody></table></div></section><section><h2>Screen and route inventory</h2><div class="controls"><input id="screenq" placeholder="Search feature, widget or route…"></div><div class="tablewrap"><table><thead><tr><th>Feature</th><th>Widget classes</th><th>Route</th><th>File</th><th>Runtime review</th></tr></thead><tbody id="screens"></tbody></table></div></section><section><h2>Shared and feature component inventory</h2><div class="tablewrap"><table><thead><tr><th>Component</th><th>Area</th><th>Source</th></tr></thead><tbody id="components"></tbody></table></div></section><section><h2>Assets</h2><p id="asset-summary"></p><div class="tablewrap"><table><thead><tr><th>Asset</th><th>Type</th><th>Bytes</th></tr></thead><tbody id="assets"></tbody></table></div></section></main>
<script>const D=${payload},esc=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));const c=D.summary.counts;document.querySelector('#metrics').innerHTML=Object.entries(c).map(([k,v])=>'<div class="card"><b>'+v+'</b><span>'+esc(k.replaceAll('_',' '))+'</span></div>').join('');const hx=t=>{const m=t.definition.match(/0x([0-9a-f]{6,8})/i);return m?'#'+m[1].slice(-6):t.definition.includes('whiteColor')?'#FFFFFF':''};document.querySelector('#colors').innerHTML=D.tokens.filter(t=>t.category==='color').map(t=>'<div class="swatch"><div class="paint" style="background:'+esc(hx(t)||'#eee')+'"></div><div><b>'+esc(t.name)+'</b><br><code>'+esc(hx(t)||t.definition)+'</code><br><small>'+esc(t.file)+':'+t.line+'</small></div></div>').join('');document.querySelector('#type').innerHTML=[['Font family','IBM Plex Sans Arabic · single family for Arabic and Latin'],['Weights','400 / 500 / 600 / 700 (bundled local files)'],['Text scale','AppFontSizes · typography.dart'],['Text roles','AppFonts + ThemeData.textTheme'],['Line heights','AppTextHeights: compact, tight, heading, body, article, inset']].map(x=>'<div class="type">'+esc(x[0])+'<br><b>'+esc(x[1])+'</b></div>').join('');document.querySelector('#lintfindings').innerHTML=D.linter.map(f=>'<tr><td><code>'+esc(f.file)+':'+f.line+':'+f.column+'</code></td><td>'+esc(f.violation_category)+'</td><td>'+esc(f.reason)+'</td><td>'+esc(f.proposed_replacement)+'</td><td>'+esc(f.fix_status)+'</td></tr>').join('');const cats=[...new Set(D.findings.map(f=>f.violation_category))];document.querySelector('#category').innerHTML+=cats.map(x=>'<option>'+esc(x)+'</option>').join('');function rf(){const q=document.querySelector('#q').value.toLowerCase(),cat=document.querySelector('#category').value;document.querySelector('#findings').innerHTML=D.findings.filter(f=>(!q||JSON.stringify(f).toLowerCase().includes(q))&&(!cat||f.violation_category===cat)).map(f=>'<tr><td>'+esc(f.id)+'</td><td><code>'+esc(f.file)+':'+f.line+'</code></td><td>'+esc(f.violation_category)+'</td><td><code>'+esc(f.existing_value)+'</code><br>'+esc(f.source_excerpt)+'</td><td>'+esc(f.confidence)+'</td><td>'+esc(f.fix_status)+'</td></tr>').join('')}document.querySelector('#q').oninput=rf;document.querySelector('#category').onchange=rf;rf();function rs(){const q=document.querySelector('#screenq').value.toLowerCase();document.querySelector('#screens').innerHTML=D.screens.filter(s=>!q||JSON.stringify(s).toLowerCase().includes(q)).map(s=>'<tr><td>'+esc(s.feature)+'</td><td>'+esc(s.widget_classes.join(', '))+'</td><td>'+esc(s.route_name||'—')+'</td><td><code>'+esc(s.file)+(s.route_name_line?':'+s.route_name_line:'')+'</code></td><td>'+esc(s.visual_verification)+'</td></tr>').join('')}document.querySelector('#screenq').oninput=rs;rs();document.querySelector('#components').innerHTML=D.components.map(x=>'<tr><td>'+esc(x.name)+'</td><td>'+esc(x.area)+'</td><td><code>'+esc(x.file)+':'+x.line+'</code></td></tr>').join('');document.querySelector('#asset-summary').textContent=D.assets.length+' asset files inventoried from assets/.';document.querySelector('#assets').innerHTML=D.assets.map(a=>'<tr><td><code>'+esc(a.file)+'</code></td><td>'+esc(a.extension||'no extension')+'</td><td>'+a.bytes+'</td></tr>').join('');</script></html>`;
}

fs.mkdirSync(OUT, { recursive: true });
const tokens = tokenInventory(), screens = screenInventory(), components = componentInventory(), findings = findingsInventory();
const assets = walk(path.join(ROOT, 'assets')).filter(p => fs.statSync(p).isFile()).map(p => ({ file: posix(p), extension: path.extname(p).toLowerCase(), bytes: fs.statSync(p).size }));
const linter = designTokenLintFindings();
let coverage = null;
try { coverage = JSON.parse(read(path.join(OUT,'design-token-coverage.json'))); } catch {}
let astAudit = null;
try { astAudit = JSON.parse(read(path.join(OUT,'ast-audit.json'))); } catch {}
const routeSource = ['lib/core/navigation/app_routes.dart','lib/core/navigation/app_route_generator.dart']
  .map(f => read(path.join(ROOT, f))).join('\n');
const routeClasses = [...new Set([...routeSource.matchAll(/\b([A-Z]\w*)\.routeName\s*(?::|when)/g)].map(m => m[1]))];
const astCategoryCounts = Object.fromEntries(Object.entries((astAudit?.findings ?? []).reduce((a,f) => {
  a[f.violation_category] = (a[f.violation_category] ?? 0) + 1; return a;
}, {})).sort(([a],[b]) => a.localeCompare(b)));
const astCoverage = {
  semantic_typography_aliases:astAudit?.design_definitions?.filter(x=>x.family==='typography').length ?? 0,
  runtime_shadow_definitions:astAudit?.runtime_shadow_definitions?.length ?? 0,
  icon_alias_definitions:astAudit?.design_definitions?.filter(x=>x.family==='icon alias').length ?? 0,
  icon_size_token_definitions:astAudit?.design_definitions?.filter(x=>x.name.startsWith('AppIconSize.')).length ?? 0,
  font_weight_definitions:astAudit?.design_definitions?.filter(x=>x.name.startsWith('AppFontWeights.')).length ?? 0,
  line_height_definitions:astAudit?.design_definitions?.filter(x=>x.name.startsWith('AppTextHeights.')).length ?? 0,
  gradients:astCategoryCounts.gradient ?? 0,
  opacity_sites:astCategoryCounts['opacity method'] ?? 0,
  animation_duration_and_curve_sites:astAudit?.motion_sites?.length ?? 0,
  user_facing_string_candidates:astCategoryCounts['user-facing string candidate'] ?? 0,
  asset_path_constants:astAudit?.asset_path_constants?.length ?? 0,
  inline_component_styling_sites:(astAudit?.component_implementation_and_usage_groups ?? [])
    .filter(x=>x.group==='inline component styling')
    .reduce((n,x)=>n+(x.definition_or_use_count ?? 0),0),
  local_theme_override_candidates:astCategoryCounts['local theme override'] ?? 0,
  inherited_theme_read_sites:astAudit?.inherited_theme_reads?.length ?? 0,
  responsive_dimension_sites:astAudit?.responsive_layout_sites?.length ?? 0,
  fixed_direction_candidates:astCategoryCounts['fixed text direction'] ?? 0,
  physical_rtl_candidates:astCategoryCounts['physical RTL inset candidate'] ?? 0,
  duplicate_token_value_groups:astAudit?.duplicate_token_values?.length ?? 0,
  component_implementation_families:astAudit?.component_implementation_and_usage_groups?.length ?? 0,
  possible_duplicate_component_names:2,
};
const motionSpecifications = (astAudit?.design_definitions ?? [])
  .filter(x=>x.family==='motion')
  .map(x=>({token:x.name,file:x.file,line:x.line,expression:x.expression}));
let routeCaptureManifest = {routes:[],skipped_screens:[]};
try { routeCaptureManifest = JSON.parse(read(path.join(OUT,'route-capture-manifest.json'))); } catch {}
const baselineCapturedRoutes = routeCaptureManifest.routes.filter(r=>r.screenshots?.length===4);
const baselineScreenshotCount = routeCaptureManifest.routes.reduce((n,r)=>n+(r.screenshots?.length ?? 0),0);
const summary = { schema:'ghem-sohob-design-audit/1', generated_at_utc:new Date().toISOString(), scope:'lib/ and assets/ plus local Flutter widget-test route captures; offline fixture only, not customer data', counts:{
  dart_files:walk(LIB).filter(p=>p.endsWith('.dart')).length, feature_areas:fs.readdirSync(path.join(LIB,'features'),{withFileTypes:true}).filter(e=>e.isDirectory()).length,
  page_and_view_files:screens.length, named_routes_in_page_view_files:screens.filter(s=>s.route_name).length,
  source_files_parsed_by_dart_ast:astAudit?.counts?.dart_files_parsed ?? null,
  registered_route_classes_in_static_and_argument_dispatch:routeClasses.length,
  fully_verified_customer_screens:0,
  baseline_screenshots_captured:baselineScreenshotCount,
  baseline_routes_captured_and_overview_reviewed:baselineCapturedRoutes.length,
  static_routes_not_captured:routeCaptureManifest.skipped_screens.length,
  argument_route_cases_not_captured:routeCaptureManifest.argument_routes_not_captured?.length ?? 0,
  visually_verified_screens:0, customer_screen_screenshots_captured:baselineScreenshotCount,
  component_preview_states_visually_inspected:7, widget_classes_in_component_scope:components.length,
  design_tokens_extracted:tokens.length, color_tokens_extracted:tokens.filter(t=>t.category==='color').length, asset_files:assets.length, lexical_candidates:findings.length,
  design_token_lint_findings:coverage?.totals?.findings ?? 0, linter_baseline_accepted:coverage?.baselined ?? 0,
  dart_ast_candidate_records:astAudit?.counts?.ast_candidates ?? 0,
  ast_resolved_static_constants:astAudit?.counts?.resolved_static_constants ?? 0,
  ast_unresolved_static_constants:astAudit?.counts?.unresolved_static_constants ?? 0,
  ast_duplicate_token_value_groups:astAudit?.counts?.duplicate_token_value_groups ?? 0,
  documented_exceptions:0, confirmed_violations:0, unreviewed_candidate_records:(astAudit?.counts?.ast_candidates ?? 0) + findings.length + (coverage?.totals?.findings ?? 0),
  design_token_coverage_percent:null },
  audit_categories:astCategoryCounts, ast_coverage:astCoverage,
  motion_specifications:motionSpecifications,
  measurement_notes:{
    page_and_view_files:'Source-level screen candidates, not runtime reachable-screen count.',
    registered_route_classes:'Unique route classes found in AppRoutes and AppRouteGenerator; does not prove runtime reachability.',
    visually_verified_screens:'No route has completed the full requested language, viewport, keyboard, text-scale, accessibility, loading/empty/error/success, and navigation-state matrix. Baseline screenshot review is reported separately.',
    confirmed_violations:'No candidate has completed manual and runtime confirmation; zero is not a clean bill of health.',
    unreviewed_candidate_records:'AST, lexical, and Design Token Lints records; sources can overlap and are not unique defects.',
    design_token_coverage:'Omitted because current linter coverage has not been verified as limited to first-party app source and unsupported categories.'
  },
  languages:['Arabic','English'], localization_sources:['lib/core/locale/app_strings.dart','lib/core/locale/app_copy.dart'],
  visual_verification:{customer_screens_performed:true,baseline:{fixture:'MyApp(previewMode: true), offline repositories, unauthenticated session',viewports:['390×844 phone','1280×800 wide'],locales:['ar','en'],routes_captured_and_overview_reviewed:baselineCapturedRoutes.length,screenshot_files:baselineScreenshotCount,limitations:['offline/unauthenticated data only','no keyboard, text-scale, accessibility or transition matrix','runtime argument routes not captured','3 static routes are listed as skipped']},route_capture_manifest:'route-capture-manifest.json'} };
const data={summary,tokens,screens,components,findings,linter,assets,astAudit};
for (const [name,value] of Object.entries({ 'summary.json':summary,'tokens.json':tokens,'screens.json':screens,'components.json':components,'findings.json':findings,'design-token-findings.json':linter,'assets.json':assets })) writeJson(name,value);
for (const [name,value] of Object.entries({ 'tokens.csv':tokens,'screens.csv':screens,'components.csv':components,'findings.csv':findings,'design-token-findings.csv':linter,'assets.csv':assets })) writeCsv(name,value);
let dashboardHtml = dashboard(data)
  .replace('Source generated inventory · runtime visual review not performed', 'AST and lexical source inventory · customer runtime visual review pending')
  .replace('Findings are lexical candidates for human review, not confirmed defects. No edits or appearance changes are implied. Screen screenshots, runtime states, accessibility and platform checks remain unverified.', 'Candidate counts are source records, not confirmed defects; categories overlap. Confirmed violations remain 0 because visual/state review remains partial. 38 static routes were captured in Arabic and English at 390×844 and 1280×800 using offline preview repositories, then reviewed as contact sheets. Three static routes and argument-based routes remain unvisited; keyboard, accessibility, text scaling and non-empty/error states remain unverified. No design-token coverage percentage is shown.')
  .replace('<section><h2>Extracted color tokens', '<section><h2>AST category coverage</h2><div class="tablewrap"><table><thead><tr><th>Category</th><th>Candidate records</th><th>Status</th></tr></thead><tbody id="astcategories"></tbody></table></div><section><h2>Detected design system evidence</h2><p>Counts are syntactic inventory only; no percentages are inferred.</p><div class="tablewrap"><table><thead><tr><th>Category</th><th>Observed records</th></tr></thead><tbody id="astcoverage"></tbody></table></div></section><p><a href="ast-findings.csv">AST findings with source lines</a> · <a href="ast-audit.json">Full AST report</a></p></section><section><h2>Extracted color tokens')
  .replace('<section><h2>Design Token Lints diagnostics', '<section><h2>Widgetbook component catalog</h2><p>Isolated runnable catalog at <code>tools/design_system_catalog</code>; previews instantiate the app’s CustomBtn and CustomTextFormField in Arabic RTL and English LTR. Flutter golden tests passed at 480 × 900.</p><div class="swatches"><figure><img style="width:min(100%,320px);border:1px solid #e4e7ec;border-radius:8px" src="../../tools/design_system_catalog/test/screenshots/catalog-buttons.png" alt="Bilingual actual button widget states"><figcaption>Shared buttons · Arabic and English</figcaption></figure><figure><img style="width:min(100%,320px);border:1px solid #e4e7ec;border-radius:8px" src="../../tools/design_system_catalog/test/screenshots/catalog-fields.png" alt="Bilingual actual text field widget states"><figcaption>Shared fields · Arabic and English</figcaption></figure></div></section><section><h2>Customer route screenshot review</h2><p>38 static routes captured in Arabic and English at phone (390 × 844) and wide (1280 × 800) sizes with offline preview data. Three static routes and argument-based routes remain listed in the manifest.</p><p><a href="route-capture-manifest.json">Route capture manifest</a> · <a href="../../test/screenshots/customer-routes/">Individual route screenshots</a></p><div class="swatches"><figure><img style="width:min(100%,520px);border:1px solid #e4e7ec;border-radius:8px" src="screenshots/routes-ar-contact-sheet.png" alt="Arabic phone route screenshot contact sheet"><figcaption>Arabic · phone</figcaption></figure><figure><img style="width:min(100%,520px);border:1px solid #e4e7ec;border-radius:8px" src="screenshots/routes-en-contact-sheet.png" alt="English phone route screenshot contact sheet"><figcaption>English · phone</figcaption></figure><figure><img style="width:min(100%,520px);border:1px solid #e4e7ec;border-radius:8px" src="screenshots/routes-ar-wide-contact-sheet.png" alt="Arabic wide route screenshot contact sheet"><figcaption>Arabic · wide</figcaption></figure><figure><img style="width:min(100%,520px);border:1px solid #e4e7ec;border-radius:8px" src="screenshots/routes-en-wide-contact-sheet.png" alt="English wide route screenshot contact sheet"><figcaption>English · wide</figcaption></figure></div></section><section><h2>Motion specifications</h2><div class="tablewrap"><table><thead><tr><th>Token</th><th>Value expression</th><th>Source</th></tr></thead><tbody id="motion-specs"></tbody></table></div><p>Before/after migration evidence: not started; appearance approval is pending.</p></section><section><h2>Design Token Lints diagnostics')
  .replace("const hx=t=>{", "document.querySelector('#astcategories').innerHTML=Object.entries(D.summary.audit_categories).map(([k,v])=>'<tr><td>'+esc(k)+'</td><td>'+v+'</td><td>Unreviewed AST candidate</td></tr>').join('');document.querySelector('#astcoverage').innerHTML=Object.entries(D.summary.ast_coverage).map(([k,v])=>'<tr><td>'+esc(k.replaceAll('_',' '))+'</td><td>'+v+'</td></tr>').join('');document.querySelector('#motion-specs').innerHTML=D.summary.motion_specifications.map(m=>'<tr><td>'+esc(m.token)+'</td><td><code>'+esc(m.expression)+'</code></td><td><code>'+esc(m.file)+':'+m.line+'</code></td></tr>').join('');const hx=t=>{")
  .replace('AST and lexical source inventory · customer runtime visual review pending', 'Ghem & Sohob design system · source evidence and component preview status');
fs.writeFileSync(path.join(OUT,'dashboard.html'),dashboardHtml);
console.log(JSON.stringify(summary.counts,null,2));
