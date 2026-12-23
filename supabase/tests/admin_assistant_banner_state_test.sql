-- Rollback-only verification for actor/session-bound banner publication state.
\set ON_ERROR_STOP on
begin;
\ir fixtures/admin_assistant_branch.sql

insert into auth.users (id, email)
values ('97f20000-0000-4000-8000-000000000096', 'assistant-banner-state@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email)
values ('97f30000-0000-4000-8000-000000000096', '97f20000-0000-4000-8000-000000000096', 'active', 'Banner Editor', 'assistant-banner-state@test.local');
insert into identity.roles (code, name_ar, name_en, is_system)
values ('assistant_banner_state_test', 'اختبار نشر البنرات', 'Assistant Banner State Test', false);
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '97f30000-0000-4000-8000-000000000096', r.id, :'assistant_branch_id'::uuid
from identity.roles r where r.code = 'assistant_banner_state_test';
insert into identity.role_permissions (role_id, permission_id)
select r.id, p.id from identity.roles r join identity.permissions p
  on p.code = 'settings.write'
where r.code = 'assistant_banner_state_test' on conflict do nothing;

insert into marketing.banners (title_ar, title_en, image_url, target_type, target_id, is_published)
values ('بنر اختبار', 'Assistant state test', 'https://example.invalid/banner.png', 'none', null, false);

set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-000000000096","role":"authenticated","aud":"authenticated","session_id":"97f40000-0000-4000-8000-000000000096"}', true);

do $$
declare
  v_banner_id uuid;
  v_directory jsonb;
  v_preview jsonb;
  v_receipt jsonb;
  v_stale_preview jsonb;
  v_stale_rejected boolean := false;
  v_title text;
begin
  select id into v_banner_id from marketing.banners where title_en = 'Assistant state test';
  v_directory := public.admin_assistant_banner_directory('Assistant state test', 10, false);
  if v_directory->>'total' <> '1' or v_directory->>'truncated' <> 'false'
     or jsonb_array_length(v_directory->'banners') <> 1
     or (v_directory->'banners'->0->>'is_published') <> 'false'
     or (v_directory->'banners'->0) ? 'image_url' then
    raise exception 'banner directory result is incomplete or exposes hidden fields: %', v_directory;
  end if;
  v_preview := public.admin_assistant_prepare_banner_state(v_banner_id, true);
  if v_preview->>'before_is_published' <> 'false' or v_preview->>'is_published' <> 'true' then
    raise exception 'banner state preview has incorrect before/after values: %', v_preview;
  end if;
  v_receipt := public.admin_assistant_execute_banner_state((v_preview->>'preview_id')::uuid);
  if v_receipt->>'ok' <> 'true' or v_receipt->>'verified' <> 'true'
     or v_receipt->>'is_published' <> 'true' or (v_receipt->>'banner_id')::uuid <> v_banner_id then
    raise exception 'banner state receipt did not verify: %', v_receipt;
  end if;
  if public.admin_assistant_execute_banner_state((v_preview->>'preview_id')::uuid) is distinct from v_receipt then
    raise exception 'banner state replay did not return the stored receipt';
  end if;

  v_stale_preview := public.admin_assistant_prepare_banner_state(v_banner_id, false);
  update marketing.banners set title_en = 'Assistant state test edited' where id = v_banner_id;
  begin
    perform public.admin_assistant_execute_banner_state((v_stale_preview->>'preview_id')::uuid);
  exception when sqlstate '40001' then v_stale_rejected := true;
  end;
  if not v_stale_rejected then raise exception 'stale banner preview was accepted'; end if;
  select title_en into v_title from marketing.banners where id = v_banner_id;
  if v_title <> 'Assistant state test edited' then raise exception 'concurrent banner edit was overwritten'; end if;
end;
$$;

rollback;
