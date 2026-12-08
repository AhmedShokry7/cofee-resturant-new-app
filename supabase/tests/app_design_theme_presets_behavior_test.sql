-- Runtime behavior for the shared Theme Studio preset RPCs.
-- All synthetic rows, including audit entries, are rolled back.
\set ON_ERROR_STOP on

begin;

insert into auth.users (id, email) values
  ('e8100000-0000-4000-8000-000000000001', 'theme-manager@test.local'),
  ('e8100000-0000-4000-8000-000000000002', 'theme-cashier@test.local');

insert into core.branches (id, brand_id, code, name_ar, name_en, address)
values (
  'e8300000-0000-4000-8000-000000000001',
  '00000000-0000-4000-8000-000000000001',
  'THEME_PRESET_TEST', 'فرع اختبار', 'Theme Preset Test', 'Synthetic fixture'
);

insert into identity.staff_members (id, user_id, status, full_name, email) values
  ('e8200000-0000-4000-8000-000000000001', 'e8100000-0000-4000-8000-000000000001', 'active', 'Theme Manager', 'theme-manager@test.local'),
  ('e8200000-0000-4000-8000-000000000002', 'e8100000-0000-4000-8000-000000000002', 'active', 'Theme Cashier', 'theme-cashier@test.local');

insert into identity.staff_roles (staff_id, role_id, branch_id)
select 'e8200000-0000-4000-8000-000000000001', id, null
  from identity.roles where code = 'manager';

insert into identity.staff_roles (staff_id, role_id, branch_id)
select 'e8200000-0000-4000-8000-000000000002', id, 'e8300000-0000-4000-8000-000000000001'
  from identity.roles where code = 'cashier';

insert into core.app_settings (key, value, value_type, is_public)
values (
  'app_design_draft',
  '{"schema_version":3,"theme":{},"pages":[{"page":"home","root":{"id":"theme-preset-test-home","type":"page","visible":true,"properties":{},"children":[]}}]}'::jsonb,
  'json', false
)
on conflict (key) do update
  set value = excluded.value,
      value_type = excluded.value_type,
      is_public = false;

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"e8100000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}', true);

do $$
declare
  v_saved jsonb;
begin
  v_saved := public.admin_save_app_design_theme_preset(
    null,
    'Synthetic preset',
    '{"preset":"classic","colors":{"primary":"#C09060"}}'::jsonb
  );
  if v_saved ->> 'name' <> 'Synthetic preset'
     or (v_saved ->> 'schema_version')::integer <> 3
     or v_saved -> 'theme' ->> 'preset' <> 'classic' then
    raise exception 'FAIL: save did not return the validated theme-only preset';
  end if;
  perform set_config('test.theme_preset_id', v_saved ->> 'id', true);
end $$;

do $$
declare
  v_id uuid := current_setting('test.theme_preset_id')::uuid;
  v_saved jsonb;
  v_list jsonb;
begin
  v_list := public.admin_list_app_design_theme_presets();
  if jsonb_array_length(v_list) <> 1 or v_list -> 0 ->> 'id' <> v_id::text then
    raise exception 'FAIL: list did not return the authenticated manager preset';
  end if;

  v_saved := public.admin_save_app_design_theme_preset(
    v_id,
    'Updated preset',
    '{"preset":"modern","spacing_scale":"balanced"}'::jsonb
  );
  if v_saved ->> 'id' <> v_id::text or v_saved ->> 'name' <> 'Updated preset' then
    raise exception 'FAIL: update did not preserve the preset identity';
  end if;

  begin
    perform public.admin_save_app_design_theme_preset(
      null, 'Invalid preset', '{"preset":"arbitrary-code"}'::jsonb
    );
    raise exception 'FAIL: invalid theme preset was accepted';
  exception when sqlstate '22023' then
    null;
  end;
end $$;

-- A cashier is active staff but has no design.edit permission.
select set_config('request.jwt.claims',
  '{"sub":"e8100000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}', true);
do $$
begin
  begin
    perform public.admin_list_app_design_theme_presets();
    raise exception 'FAIL: cashier without design.edit could list presets';
  exception when sqlstate '42501' then
    null;
  end;
end $$;

-- Restore the authorized manager identity to delete and verify audit entries.
select set_config('request.jwt.claims',
  '{"sub":"e8100000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}', true);
select public.admin_delete_app_design_theme_preset(current_setting('test.theme_preset_id')::uuid);
do $$
begin
  if jsonb_array_length(public.admin_list_app_design_theme_presets()) <> 0 then
    raise exception 'FAIL: deleted preset remains in the list';
  end if;
end $$;

reset role;

do $$
begin
  if (select count(*) from identity.audit_log
       where actor_user_id = 'e8100000-0000-4000-8000-000000000001'
         and action in (
           'core.app_design.theme_preset.save',
           'core.app_design.theme_preset.delete'
         )) <> 3 then
    raise exception 'FAIL: save/update/delete operations were not audited exactly once';
  end if;
  if exists (select 1 from core.app_design_theme_presets) then
    raise exception 'FAIL: synthetic preset fixture was not deleted';
  end if;
end $$;

rollback;
