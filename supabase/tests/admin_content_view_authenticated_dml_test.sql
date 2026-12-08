-- Catalog and rollback-only runtime contract for the Admin content bridge.
-- Run only against an isolated Supabase-compatible database after migrations
-- 020, 023, 030, 032, 137, and 20261207085252 have been applied.
\set ON_ERROR_STOP on

with targets(view_name, base_name, policy_name) as (
  values
    ('legal_documents', 'legal_documents', 'legal_admin_write'),
    ('faq_items', 'faq_items', 'faq_admin_write'),
    ('onboarding_slides', 'onboarding_slides', 'onboarding_admin_write')
), invoker_views as (
  select t.view_name,
         c.relkind = 'v'
           and coalesce(c.reloptions, array[]::text[])
               @> array['security_invoker=true']::text[] as is_invoker
    from targets t
    left join pg_class c on c.oid = to_regclass('public.' || t.view_name)
)
select case when count(*) = 3 and bool_and(coalesce(is_invoker, false))
            then 'PASS'
            else 'FAIL: all three public content views must use security_invoker'
       end as content_views_use_invoker
  from invoker_views;

with targets(view_name) as (
  values ('legal_documents'), ('faq_items'), ('onboarding_slides')
)
select case when bool_and(
       has_table_privilege('anon', 'public.' || view_name, 'SELECT')
       and not has_table_privilege('anon', 'public.' || view_name, 'INSERT')
       and not has_table_privilege('anon', 'public.' || view_name, 'UPDATE')
       and not has_table_privilege('anon', 'public.' || view_name, 'DELETE')
       and not has_table_privilege('anon', 'public.' || view_name, 'TRUNCATE')
       and not has_table_privilege('anon', 'public.' || view_name, 'REFERENCES')
       and not has_table_privilege('anon', 'public.' || view_name, 'TRIGGER'))
            then 'PASS'
            else 'FAIL: anon must remain read-only on all content views'
       end as anon_content_views_read_only
  from targets;

with targets(view_name) as (
  values ('legal_documents'), ('faq_items'), ('onboarding_slides')
)
select case when bool_and(
       has_table_privilege('authenticated', 'public.' || view_name, 'SELECT')
       and has_table_privilege('authenticated', 'public.' || view_name, 'INSERT')
       and has_table_privilege('authenticated', 'public.' || view_name, 'UPDATE')
       and has_table_privilege('authenticated', 'public.' || view_name, 'DELETE')
       and not has_table_privilege('authenticated', 'public.' || view_name, 'TRUNCATE')
       and not has_table_privilege('authenticated', 'public.' || view_name, 'REFERENCES')
       and not has_table_privilege('authenticated', 'public.' || view_name, 'TRIGGER'))
            then 'PASS'
            else 'FAIL: authenticated must have only SELECT/INSERT/UPDATE/DELETE on content views'
       end as authenticated_content_view_dml
  from targets;

with targets(base_name) as (
  values ('legal_documents'), ('faq_items'), ('onboarding_slides')
)
select case when bool_and(
       has_table_privilege('authenticated', 'core.' || base_name, 'SELECT')
       and has_table_privilege('authenticated', 'core.' || base_name, 'INSERT')
       and has_table_privilege('authenticated', 'core.' || base_name, 'UPDATE')
       and has_table_privilege('authenticated', 'core.' || base_name, 'DELETE'))
            then 'PASS'
            else 'FAIL: authenticated base-table DML grants required by invoker views are missing'
       end as authenticated_content_base_dml
  from targets;

with targets(policy_name) as (
  values ('legal_admin_write'), ('faq_admin_write'), ('onboarding_admin_write')
), admin_policies as (
  select t.policy_name, p.cmd, p.roles::text[] as roles,
         p.qual, p.with_check
    from targets t
    left join pg_policies p
      on p.schemaname = 'core'
     and p.tablename = case t.policy_name
       when 'legal_admin_write' then 'legal_documents'
       when 'faq_admin_write' then 'faq_items'
       else 'onboarding_slides'
     end
     and p.policyname = t.policy_name
)
select case when count(*) = 3 and bool_and(coalesce(
       cmd = 'ALL'
       and roles = array['authenticated']::text[]
       and coalesce(qual, '') ilike '%settings.write%'
       and coalesce(with_check, '') ilike '%settings.write%', false))
            then 'PASS'
            else 'FAIL: each base-table admin write policy must stay authenticated and require settings.write in USING and WITH CHECK'
       end as content_admin_policies_require_permission
  from admin_policies;

select case when has_table_privilege('authenticated', 'public.app_settings', 'SELECT')
       and not has_table_privilege('authenticated', 'public.app_settings', 'INSERT')
       and not has_table_privilege('authenticated', 'public.app_settings', 'UPDATE')
       and not has_table_privilege('authenticated', 'public.app_settings', 'DELETE')
       and not has_table_privilege('authenticated', 'public.app_settings', 'TRUNCATE')
       and not has_table_privilege('authenticated', 'public.app_settings', 'REFERENCES')
       and not has_table_privilege('authenticated', 'public.app_settings', 'TRIGGER')
            then 'PASS'
            else 'FAIL: authenticated must have SELECT-only access to public.app_settings'
       end as app_settings_select_is_read_only;

-- Exercise security_invoker views as synthetic authenticated staff. The only
-- writes below are isolated fixtures in a transaction that is always rolled
-- back. Manager writes must work through the bridge; a cashier without
-- settings.write must be rejected by the underlying RLS policy.
begin;

insert into auth.users (id, email) values
  ('a4c00000-0000-4000-8000-000000000001', 'content-manager@test.local'),
  ('a4c00000-0000-4000-8000-000000000002', 'content-cashier@test.local');

insert into identity.staff_members (id, user_id, status, full_name, email) values
  ('a4c10000-0000-4000-8000-000000000001', 'a4c00000-0000-4000-8000-000000000001', 'active', 'Content Manager Fixture', 'content-manager@test.local'),
  ('a4c10000-0000-4000-8000-000000000002', 'a4c00000-0000-4000-8000-000000000002', 'active', 'Content Cashier Fixture', 'content-cashier@test.local');

insert into core.branches (id, brand_id, code, name_ar, name_en, address)
values ('a4c20000-0000-4000-8000-000000000001',
        '00000000-0000-4000-8000-000000000001', 'CONTENT_TEST',
        'فرع اختبار', 'Content test branch', 'Synthetic test fixture');

insert into identity.staff_roles (staff_id, role_id, branch_id)
select staff.id, role.id, fixture.branch_id
  from (values
    ('a4c10000-0000-4000-8000-000000000001'::uuid, 'manager', null::uuid),
    ('a4c10000-0000-4000-8000-000000000002'::uuid, 'cashier', 'a4c20000-0000-4000-8000-000000000001'::uuid)
  ) fixture(staff_id, role_code, branch_id)
  join identity.staff_members staff on staff.id = fixture.staff_id
  join identity.roles role on role.code = fixture.role_code;

set local role authenticated;

do $$
declare
  v_id uuid;
  v_denied_id uuid;
  v_affected integer;
begin
  perform set_config('request.jwt.claims',
    '{"sub":"a4c00000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}', true);

  insert into public.legal_documents
    (slug, title_ar, title_en, content_ar, content_en)
  values ('content_bridge_fixture', 'اختبار', 'Fixture', 'اختبار', 'Fixture')
  returning id into v_id;
  update public.legal_documents set title_en = 'Manager updated'
   where id = v_id;
  if not found then raise exception 'FAIL: manager could not update legal document through view'; end if;
  delete from public.legal_documents where id = v_id;
  if not found then raise exception 'FAIL: manager could not delete legal document through view'; end if;

  insert into public.faq_items
    (question_ar, question_en, answer_ar, answer_en)
  values ('سؤال اختبار', 'Fixture question', 'إجابة اختبار', 'Fixture answer')
  returning id into v_id;
  update public.faq_items set question_en = 'Manager updated'
   where id = v_id;
  if not found then raise exception 'FAIL: manager could not update FAQ through view'; end if;
  delete from public.faq_items where id = v_id;
  if not found then raise exception 'FAIL: manager could not delete FAQ through view'; end if;

  insert into public.faq_items
    (question_ar, question_en, answer_ar, answer_en)
  values ('سؤال مرفوض', 'Cashier must not alter this', 'إجابة اختبار', 'Fixture answer')
  returning id into v_denied_id;

  insert into public.onboarding_slides
    (image_url, title_ar, title_en, body_ar, body_en, sort_order)
  values ('https://example.test/fixture.png', 'اختبار', 'Fixture', 'اختبار', 'Fixture', 987654)
  returning id into v_id;
  update public.onboarding_slides set title_en = 'Manager updated'
   where id = v_id;
  if not found then raise exception 'FAIL: manager could not update onboarding slide through view'; end if;
  delete from public.onboarding_slides where id = v_id;
  if not found then raise exception 'FAIL: manager could not delete onboarding slide through view'; end if;

  perform set_config('request.jwt.claims',
    '{"sub":"a4c00000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}', true);
  begin
    insert into public.faq_items
      (question_ar, question_en, answer_ar, answer_en)
    values ('ممنوع', 'Must be denied', 'ممنوع', 'Must be denied');
    raise exception 'FAIL: cashier without settings.write inserted an FAQ';
  exception when insufficient_privilege then
    null;
  end;

  update public.faq_items set question_en = 'Cashier altered this'
   where id = v_denied_id;
  get diagnostics v_affected = row_count;
  if v_affected <> 0 then
    raise exception 'FAIL: cashier without settings.write updated an FAQ';
  end if;

  delete from public.faq_items where id = v_denied_id;
  get diagnostics v_affected = row_count;
  if v_affected <> 0 then
    raise exception 'FAIL: cashier without settings.write deleted an FAQ';
  end if;
end $$;

select 'PASS: manager CRUD through all content views; cashier insert/update/delete denied' as content_view_runtime_rls;

reset role;
rollback;
