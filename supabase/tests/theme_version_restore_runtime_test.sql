-- Rollback-contained verification that restore appends a new Classic version
-- and leaves the selected historical version intact.
begin;

insert into auth.users (id, email)
values ('d4300000-0000-4000-8000-000000000001', 'theme-restore-manager@test.local');

insert into identity.staff_members (id, user_id, status, full_name, email)
values ('d4400000-0000-4000-8000-000000000001',
        'd4300000-0000-4000-8000-000000000001', 'active',
        'Theme Restore Manager', 'theme-restore-manager@test.local');

insert into identity.staff_roles (staff_id, role_id, branch_id)
select 'd4400000-0000-4000-8000-000000000001', id, null
  from identity.roles where code = 'manager';

set local role authenticated;
do $publish_restore$
declare
  v_source jsonb := '{"schema_version":1,"pages":[{"page":"home","root":{"id":"page-home","type":"page","visible":true,"properties":{},"children":[]}}]}'::jsonb;
  v_intermediate jsonb := '{"schema_version":1,"pages":[{"page":"search","root":{"id":"page-search","type":"page","visible":true,"properties":{},"children":[]}}]}'::jsonb;
  v_first jsonb;
  v_second jsonb;
  v_restore jsonb;
  v_first_number integer;
  v_second_number integer;
begin
  perform set_config(
    'request.jwt.claims',
    '{"sub":"d4300000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}',
    true
  );

  v_first := public.admin_publish_app_design(
    v_source, 'Synthetic restore source', 'Synthetic rollback-only source'
  );
  v_first_number := (v_first ->> 'version_number')::integer;
  perform set_config('test.theme_restore_source_id', v_first ->> 'id', true);
  v_second := public.admin_publish_app_design(
    v_intermediate, 'Synthetic intermediate', 'Synthetic rollback-only intermediate'
  );
  v_second_number := (v_second ->> 'version_number')::integer;
  perform set_config('test.theme_restore_intermediate_id', v_second ->> 'id', true);
  v_restore := public.admin_restore_app_design_version((v_first ->> 'id')::uuid);
  perform set_config('test.theme_restore_first_number', v_first_number::text, true);
  perform set_config('test.theme_restore_second_number', v_second_number::text, true);

  if v_second_number <> v_first_number + 1
     or (v_restore ->> 'version_number')::integer <> v_second_number + 1
     or v_restore ->> 'note' <> ('restored from version ' || v_first_number::text) then
    raise exception 'FAIL: restore did not append the expected version after %: %', v_second_number, v_restore;
  end if;
  perform set_config('test.theme_restore_result_id', v_restore ->> 'id', true);
end
$publish_restore$;
reset role;

do $restore_effects$
declare
  v_source jsonb;
  v_published jsonb;
  v_second_number integer := current_setting('test.theme_restore_second_number')::integer;
begin
  select document into v_source
    from core.app_design_versions
   where id = current_setting('test.theme_restore_source_id')::uuid;
  if v_source is null then
    raise exception 'FAIL: restore removed its source version';
  end if;

  if not exists (
    select 1 from core.app_design_versions
     where id = current_setting('test.theme_restore_intermediate_id')::uuid
       and version_number = v_second_number
       and document #>> '{pages,0,page}' = 'search'
  ) then
    raise exception 'FAIL: restore rewrote the intermediate version';
  end if;

  if not exists (
    select 1 from core.app_design_versions
     where id = current_setting('test.theme_restore_result_id')::uuid
       and version_number = v_second_number + 1
       and name = ('Restored version ' || current_setting('test.theme_restore_first_number'))
       and note = ('restored from version ' || current_setting('test.theme_restore_first_number'))
       and document = v_source
  ) then
    raise exception 'FAIL: restore did not append the original document after version %', v_second_number;
  end if;

  select value into v_published from core.app_settings
   where key = 'app_design_published';
  if v_published is distinct from v_source then
    raise exception 'FAIL: published design does not match restored source';
  end if;
  if v_published #>> '{theme,preset}' = 'modern' then
    raise exception 'FAIL: the rollback fixture published Modern';
  end if;
  if (select count(*) from identity.audit_log
       where entity_type = 'app_design_version'
         and actor_user_id = 'd4300000-0000-4000-8000-000000000001') <> 3 then
    raise exception 'FAIL: publish and restore audit history is incomplete';
  end if;
end
$restore_effects$;

rollback;
