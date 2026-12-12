// Builds a reviewed, fail-closed SQL reset draft from the hosted FK catalog.
// This does not connect to or mutate the database.
import fs from 'node:fs';
const dir = new URL('.', import.meta.url);
const csv = (name) => fs.readFileSync(new URL(name, dir), 'utf8').trim().split(/\r?\n/).slice(1);
const rows = csv('../synthetic_seed/table_coverage.csv').map(line => {
  const m=line.match(/^"([^"]+)","([^"]+)"/); if(!m) throw Error(`Bad coverage row: ${line}`);
  return `${m[1]}.${m[2]}`;
});
// Live user tables omitted by the original feature inventory. Infrastructure
// migration log is intentionally excluded.
rows.push(...[
  '_ops.admin_assistant_action_previews','_ops.admin_assistant_banner_state_previews',
  '_ops.admin_assistant_branch_availability_previews','_ops.admin_assistant_branch_discount_previews',
  '_ops.admin_assistant_branch_price_previews','_ops.admin_assistant_campaign_draft_previews',
  '_ops.admin_assistant_category_state_previews','_ops.admin_assistant_delivery_zone_previews',
  '_ops.admin_assistant_kitchen_ticket_previews','_ops.admin_assistant_option_price_previews',
  '_ops.admin_assistant_targeted_campaign_draft_previews','floor.customer_event_requests',
  'floor.reservations','floor.tables','kitchen.ticket_items','kitchen.tickets',
  'orders.delivery_cash_collections','orders.delivery_events',
  'payments.phase13_test_customers','payments.phase13_test_identities',
  'payments.phase13_test_seller_profiles'
]);
const preserve = new Set([
  'ai.admin_knowledge_version_events','ai.admin_knowledge_versions','ai.assistant_admin_config',
  'ai.assistant_provider_policy_acknowledgements','ai.knowledge_articles',
  'core.app_design_templates','core.app_design_theme_presets','core.app_design_versions',
  'core.app_settings','core.brands','core.legal_documents',
  
  'hr.settings','identity.audit_log','identity.permissions','identity.role_permissions',
  'identity.roles','identity.staff_roles','loyalty.loyalty_rules',
  'marketing.provider_connections',
  'orders.status_transitions','payments.payment_methods','public.email_design_settings',
]);
const ownerScoped = new Set(['identity.admins','identity.profiles','identity.staff_members']);
const deferred = new Set(['marketing.jobs']); // scheduled queue needs a separately reviewed pause/flush
const classifications = rows.map(table=>[table,preserve.has(table)?'preserve':ownerScoped.has(table)?'owner_scoped':deferred.has(table)?'defer':'delete']);
const candidates = new Set(classifications.filter(x=>x[1]==='delete').map(x=>x[0]));
const fk = csv('fk_live.csv').map(line=>{const [child,parent,action]=line.split(','); return {child,parent,action};});
// Children must be deleted before parents. Track only edges among candidate tables.
const next=new Map([...candidates].map(t=>[t,new Set()]));
const indegree=new Map([...candidates].map(t=>[t,0]));
for(const {child,parent} of fk){
  if(child===parent || !candidates.has(child) || !candidates.has(parent)) continue;
  // These nullable campaign pointers are cleared within the reset transaction.
  if(child==='marketing.campaigns' && ['marketing.campaign_versions','marketing.campaign_segments'].includes(parent)) continue;
  if(child==='floor.reservations' && parent==='orders.orders') continue;
  if(!next.get(child).has(parent)){next.get(child).add(parent);indegree.set(parent,indegree.get(parent)+1);}
}
const q=[...candidates].filter(t=>indegree.get(t)===0).sort(),order=[];
while(q.length){const t=q.shift();order.push(t);for(const p of next.get(t)){indegree.set(p,indegree.get(p)-1);if(indegree.get(p)===0){q.push(p);q.sort();}}}
const cycles=[...candidates].filter(t=>!order.includes(t));
fs.writeFileSync(new URL('reset_classification.csv',dir),'table,action\n'+classifications.map(x=>x.join(',')).join('\n')+'\n');
let sql=`-- GENERATED REVIEW DRAFT. DO NOT EXECUTE UNTIL ALL PRECONDITIONS BELOW ARE MET.\n-- Target: webzzasosevzymftgszn; source: current hosted FK catalog.\n-- Preserve Owner and all reference/config tables in reset_classification.csv.\n\\set ON_ERROR_STOP on\nBEGIN;\nSELECT pg_advisory_xact_lock(hashtext('new-coffee-operational-reset'));\nDO $guard$ BEGIN\n  IF current_database()<>'postgres' OR current_user<>'postgres' OR (SELECT count(*) FROM auth.users WHERE lower(email)='admin@test.local')<>1 THEN\n    RAISE EXCEPTION 'Target/Owner precondition failed'; END IF;\n  IF (SELECT count(*) FROM orders.invoices)<>25 OR NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgrelid='orders.invoices'::regclass AND tgname='tr_invoices_immutable' AND tgenabled='O' AND md5(pg_get_triggerdef(oid))='abeb7c75ac253968b678964eb4a90d0a') OR md5(pg_get_functiondef('orders.guard_invoice_immutability()'::regprocedure))<>'1eed25e471c5ea956dcfc444c0f4534e' THEN\n    RAISE EXCEPTION 'Invoice protection changed; abort'; END IF;\nEND $guard$;\nCREATE TEMP TABLE reset_invoice_allowlist ON COMMIT DROP AS SELECT id FROM orders.invoices;\nCREATE TEMP TABLE reset_original_invoice_guard ON COMMIT DROP AS SELECT pg_get_functiondef('orders.guard_invoice_immutability()'::regprocedure) AS ddl;\n`;
sql+=`DO $owner_guard$ BEGIN IF (SELECT count(*) FROM identity.staff_members sm JOIN auth.users u ON u.id=sm.user_id WHERE lower(u.email)='admin@test.local')<>1 OR (SELECT count(*) FROM identity.staff_roles sr JOIN identity.staff_members sm ON sm.id=sr.staff_id JOIN identity.roles r ON r.id=sr.role_id JOIN auth.users u ON u.id=sm.user_id WHERE lower(u.email)='admin@test.local' AND r.code='owner')<>1 THEN RAISE EXCEPTION 'Owner staff/role baseline failed'; END IF; END $owner_guard$;\n`;
sql += `UPDATE marketing.campaigns SET current_version_id=NULL, approved_version_id=NULL, segment_id=NULL;\n`;
sql += `UPDATE floor.reservations SET order_id=NULL WHERE order_id IS NOT NULL;\n`;
for(const t of order) {
  if(t==='orders.invoices') sql+=`CREATE OR REPLACE FUNCTION orders.guard_invoice_immutability() RETURNS trigger LANGUAGE plpgsql SET search_path TO '' AS $temporary_invoice_exception$\nBEGIN\n  IF TG_OP='DELETE' THEN\n    IF current_user='postgres' AND EXISTS (SELECT 1 FROM pg_temp.reset_invoice_allowlist WHERE id=OLD.id) THEN RETURN OLD; END IF;\n    RAISE EXCEPTION 'issued invoices and adjustments cannot be deleted' USING errcode='55000';\n  END IF;\n  IF tg_table_name='invoices' THEN\n    IF (to_jsonb(NEW)-'zatca_status') IS DISTINCT FROM (to_jsonb(OLD)-'zatca_status') THEN RAISE EXCEPTION 'issued invoice content is immutable' USING errcode='55000'; END IF;\n  ELSIF to_jsonb(NEW) IS DISTINCT FROM to_jsonb(OLD) THEN RAISE EXCEPTION 'issued invoice adjustment is immutable' USING errcode='55000'; END IF;\n  RETURN NEW;\nEND $temporary_invoice_exception$;\nDELETE FROM orders.invoices WHERE id IN (SELECT id FROM reset_invoice_allowlist);\nDO $restore_body$ DECLARE original_ddl text; BEGIN SELECT ddl INTO STRICT original_ddl FROM reset_original_invoice_guard; EXECUTE original_ddl; END $restore_body$;\nDO $restore$ BEGIN IF EXISTS (SELECT 1 FROM orders.invoices) OR NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgrelid='orders.invoices'::regclass AND tgname='tr_invoices_immutable' AND tgenabled='O' AND md5(pg_get_triggerdef(oid))='abeb7c75ac253968b678964eb4a90d0a') OR md5(pg_get_functiondef('orders.guard_invoice_immutability()'::regprocedure))<>'1eed25e471c5ea956dcfc444c0f4534e' THEN RAISE EXCEPTION 'Invoice protection restore failed'; END IF; END $restore$;\n`;
  else sql+=`DELETE FROM ${t};\n`;
}
sql+=`DELETE FROM identity.staff_roles WHERE staff_id NOT IN (SELECT id FROM identity.staff_members WHERE user_id=(SELECT id FROM auth.users WHERE lower(email)='admin@test.local'));\nDELETE FROM identity.admins WHERE user_id IS DISTINCT FROM (SELECT id FROM auth.users WHERE lower(email)='admin@test.local');\nDELETE FROM identity.staff_members WHERE user_id IS DISTINCT FROM (SELECT id FROM auth.users WHERE lower(email)='admin@test.local');\nDELETE FROM identity.profiles WHERE id IS DISTINCT FROM (SELECT id FROM auth.users WHERE lower(email)='admin@test.local');\n`;
for(const t of order) sql+=`DO $empty$ BEGIN IF EXISTS (SELECT 1 FROM ${t}) THEN RAISE EXCEPTION 'Operational table not empty: ${t}'; END IF; END $empty$;\n`;
sql+=`DO $final_guard$ DECLARE item record; present boolean; BEGIN\n  IF (SELECT count(*) FROM identity.staff_members sm JOIN auth.users u ON u.id=sm.user_id WHERE lower(u.email)='admin@test.local')<>1 OR (SELECT count(*) FROM identity.staff_roles sr JOIN identity.staff_members sm ON sm.id=sr.staff_id JOIN identity.roles r ON r.id=sr.role_id JOIN auth.users u ON u.id=sm.user_id WHERE lower(u.email)='admin@test.local' AND r.code='owner')<>1 OR (SELECT count(*) FROM identity.staff_members)>1 OR (SELECT count(*) FROM identity.staff_roles)>1 OR (SELECT count(*) FROM identity.admins)>0 OR (SELECT count(*) FROM identity.profiles)>0 THEN RAISE EXCEPTION 'Owner/identity postcondition failed'; END IF;\n  FOR item IN SELECT relname FROM pg_class WHERE relnamespace='_reset_backup'::regnamespace AND relkind='r' LOOP EXECUTE format('SELECT EXISTS (SELECT 1 FROM _reset_backup.%I)',item.relname) INTO present; IF present THEN RAISE EXCEPTION 'Old reset backup rows remain in %',item.relname; END IF; END LOOP;\nEND $final_guard$;\n-- Auth users and Storage objects require separate supported API phases.\nCOMMIT;\n`;
if(cycles.length) sql='-- BLOCKED: Nontrivial FK cycles prevent a safe child-first reset without a reviewed resolution.\n-- '+cycles.join(', ')+'\n'+sql.replace(/^/gm,'-- ');
fs.writeFileSync(new URL('reset_operational_draft.sql',dir),sql);
console.log(JSON.stringify({tables:rows.length,delete:candidates.size,preserve:preserve.size,owner_scoped:ownerScoped.size,deferred:deferred.size,cycle_tables:cycles},null,2));
