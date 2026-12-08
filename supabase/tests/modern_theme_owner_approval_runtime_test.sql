-- Rollback-contained authorization contract for audited Modern approval.
-- It never publishes a theme or changes the active customer design.
begin;

insert into auth.users (id, email)
values
  ('d4100000-0000-4000-8000-000000000001', 'theme-owner@test.local'),
  ('d4100000-0000-4000-8000-000000000002', 'theme-manager@test.local');

insert into identity.staff_members (id, user_id, status, full_name, email)
values
  ('d4200000-0000-4000-8000-000000000001', 'd4100000-0000-4000-8000-000000000001', 'active', 'Theme Owner Test', 'theme-owner@test.local'),
  ('d4200000-0000-4000-8000-000000000002', 'd4100000-0000-4000-8000-000000000002', 'active', 'Theme Manager Test', 'theme-manager@test.local');

insert into identity.staff_roles (staff_id, role_id, branch_id)
select 'd4200000-0000-4000-8000-000000000001', id, null
  from identity.roles where code = 'owner';
insert into identity.staff_roles (staff_id, role_id, branch_id)
select 'd4200000-0000-4000-8000-000000000002', id, null
  from identity.roles where code = 'manager';

set local role authenticated;
do $runtime$
declare
  v_denied boolean := false;
  v_invalid_note boolean := false;
  v_result jsonb;
  v_message text;
  v_modern jsonb := '{"schema_version":3,"theme":{"preset":"modern","spacing_scale":"spacious","motion_preset":"expressive","component_variants":{"product_card":"editorial","home_header":"editorial","bottom_navigation":"floating"}},"pages":[{"page":"home","root":{"id":"page-home","type":"page","visible":true,"properties":{},"children":[]}}]}'::jsonb;
begin
  perform set_config(
    'request.jwt.claims',
    '{"sub":"d4100000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}',
    true
  );
  begin
    perform public.admin_set_modern_theme_approval(true, 'manager must not approve');
  exception
    when insufficient_privilege then v_denied := true;
  end;
  if not v_denied then
    raise exception 'FAIL: active manager was allowed to approve Modern';
  end if;

  if not identity.has_permission('design.publish') then
    raise exception 'FAIL: manager fixture cannot exercise the publish approval guard';
  end if;
  begin
    perform public.admin_publish_app_design(
      v_modern, 'Synthetic unapproved Modern attempt',
      'Rollback-only owner approval guard test'
    );
    raise exception 'FAIL: Modern was published without owner approval';
  exception
    when SQLSTATE '42501' then
      get stacked diagnostics v_message = message_text;
      if v_message <> 'modern_theme_owner_approval_required' then
        raise exception 'FAIL: Modern publish failed for an unexpected reason: %', v_message;
      end if;
  end;

  perform set_config(
    'request.jwt.claims',
    '{"sub":"d4100000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}',
    true
  );
  begin
    perform public.admin_set_modern_theme_approval(true, '   ');
  exception
    when SQLSTATE '22023' then v_invalid_note := true;
  end;
  if not v_invalid_note then
    raise exception 'FAIL: owner approval accepted a blank note';
  end if;

  v_result := public.admin_set_modern_theme_approval(
    true, 'Synthetic rollback-only approval authorization test'
  );
  if v_result ->> 'approved' <> 'true'
     or v_result ->> 'approved_by' <> 'd4100000-0000-4000-8000-000000000001' then
    raise exception 'FAIL: active owner approval response is incorrect';
  end if;

  v_result := public.admin_set_modern_theme_approval(
    false, 'Synthetic rollback-only revocation authorization test'
  );
  if v_result ->> 'approved' <> 'false' then
    raise exception 'FAIL: active owner revocation response is incorrect';
  end if;
end
$runtime$;
reset role;

do $effects$
begin
  if exists (
    select 1 from core.app_settings
     where key = 'app_design_published'
       and value #>> '{theme,preset}' = 'modern'
  ) then
    raise exception 'FAIL: the authorization test published Modern';
  end if;
  if (select count(*) from identity.audit_log
       where entity_type = 'app_design_theme_approval'
         and actor_user_id = 'd4100000-0000-4000-8000-000000000001') <> 2 then
    raise exception 'FAIL: owner approval and revocation were not both audited';
  end if;
  if exists (
    select 1 from identity.audit_log
     where entity_type = 'app_design_theme_approval'
       and actor_user_id = 'd4100000-0000-4000-8000-000000000002'
  ) then
    raise exception 'FAIL: denied manager approval wrote an audit event';
  end if;
  if exists (
    select 1 from core.app_design_versions
     where published_by = 'd4100000-0000-4000-8000-000000000002'
  ) then
    raise exception 'FAIL: denied manager publication left a version row';
  end if;
  if exists (
    select 1 from identity.audit_log
     where entity_type = 'app_design_version'
       and actor_user_id = 'd4100000-0000-4000-8000-000000000002'
  ) then
    raise exception 'FAIL: denied manager publication left an audit row';
  end if;
  if exists (
    select 1 from core.app_settings
     where key = 'app_design_modern_approval'
       and value ->> 'approved' <> 'false'
  ) then
    raise exception 'FAIL: approval revocation did not leave approval disabled';
  end if;
end
$effects$;

rollback;
