-- Verify app_settings is readable only for public rows and cannot be changed
-- directly by API roles. Run on an isolated database with migrations 005, 020,
-- 023, 030, and 033 plus this migration applied.
begin;

insert into core.app_settings (key, value, value_type, is_public, description)
values
  ('codex_rpc_only_probe_public', '"visible"'::jsonb, 'string', true,
   'Transaction-local access contract fixture'),
  ('codex_rpc_only_probe_private', '"hidden"'::jsonb, 'string', false,
   'Transaction-local access contract fixture')
on conflict (key) do update
  set value = excluded.value,
      value_type = excluded.value_type,
      is_public = excluded.is_public,
      description = excluded.description;

insert into auth.users (id, email)
values ('a4d00000-0000-4000-8000-000000000001', 'settings-manager@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email)
values ('a4d10000-0000-4000-8000-000000000001',
        'a4d00000-0000-4000-8000-000000000001', 'active',
        'Settings Manager Fixture', 'settings-manager@test.local');
insert into identity.staff_roles (staff_id, role_id, branch_id)
select 'a4d10000-0000-4000-8000-000000000001', id, null
  from identity.roles
 where code = 'manager';

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"a4d00000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}', true);

do $test$
begin
  if not exists (
    select 1 from core.app_settings
     where key = 'codex_rpc_only_probe_public'
  ) then
    raise exception 'FAIL: authenticated cannot read an is_public setting';
  end if;

  if exists (
    select 1 from core.app_settings
     where key = 'codex_rpc_only_probe_private'
  ) then
    raise exception 'FAIL: authenticated can read a private setting';
  end if;

  if not exists (
    select 1 from public.app_settings
     where key = 'codex_rpc_only_probe_public'
  ) then
    raise exception 'FAIL: authenticated cannot read public bridge settings';
  end if;

  if exists (
    select 1 from public.app_settings
     where key = 'codex_rpc_only_probe_private'
  ) then
    raise exception 'FAIL: public bridge exposes a private setting';
  end if;

  if has_table_privilege('authenticated', 'core.app_settings', 'INSERT')
     or has_table_privilege('authenticated', 'core.app_settings', 'UPDATE')
     or has_table_privilege('authenticated', 'core.app_settings', 'DELETE')
     or has_table_privilege('authenticated', 'core.app_settings', 'TRUNCATE')
     or has_table_privilege('authenticated', 'public.app_settings', 'INSERT')
     or has_table_privilege('authenticated', 'public.app_settings', 'UPDATE')
     or has_table_privilege('authenticated', 'public.app_settings', 'DELETE')
     or has_table_privilege('authenticated', 'public.app_settings', 'TRUNCATE')
     or has_table_privilege('authenticated', 'core.app_settings', 'REFERENCES')
     or has_table_privilege('authenticated', 'core.app_settings', 'TRIGGER')
     or has_table_privilege('authenticated', 'public.app_settings', 'REFERENCES')
     or has_table_privilege('authenticated', 'public.app_settings', 'TRIGGER') then
    raise exception 'FAIL: authenticated retains a direct settings write privilege';
  end if;

  if exists (
    select 1 from pg_policies
     where schemaname = 'core'
       and tablename = 'app_settings'
       and policyname = 'settings_admin_write'
  ) then
    raise exception 'FAIL: broad settings_admin_write policy remains';
  end if;

  begin
    insert into core.app_settings (key, value, value_type, is_public)
    values ('codex_rpc_only_bypass_core_insert', '"blocked"'::jsonb, 'string', true);
    raise exception 'FAIL: Manager inserted directly into core.app_settings';
  exception when insufficient_privilege then null;
  end;

  begin
    update core.app_settings set value = '"bypassed"'::jsonb
     where key = 'codex_rpc_only_probe_public';
    raise exception 'FAIL: Manager updated core.app_settings directly';
  exception when insufficient_privilege then null;
  end;

  begin
    delete from core.app_settings where key = 'codex_rpc_only_probe_private';
    raise exception 'FAIL: Manager deleted directly from core.app_settings';
  exception when insufficient_privilege then null;
  end;

  begin
    insert into public.app_settings (key, value, value_type, is_public)
    values ('codex_rpc_only_bypass_view_insert', '"blocked"'::jsonb, 'string', true);
    raise exception 'FAIL: Manager inserted directly through public.app_settings';
  exception when insufficient_privilege then null;
  end;

  begin
    update public.app_settings set value = '"bypassed"'::jsonb
     where key = 'codex_rpc_only_probe_public';
    raise exception 'FAIL: Manager updated public.app_settings directly';
  exception when insufficient_privilege then null;
  end;

  begin
    delete from public.app_settings where key = 'codex_rpc_only_probe_private';
    raise exception 'FAIL: Manager deleted directly through public.app_settings';
  exception when insufficient_privilege then null;
  end;
end
$test$;

select 'PASS: settings.write Manager reads public settings and cannot write either relation directly' as app_settings_runtime_privileges;

reset role;
rollback;
