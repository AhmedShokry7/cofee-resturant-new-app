-- Rollback-only category directory/update scenario. Requires the category
-- directory migration and existing admin assistant catalog action RPCs.
\set ON_ERROR_STOP on
begin;
\ir fixtures/admin_assistant_catalog.sql
create temporary table category_fixture on commit drop as
select c.id, c.name_ar, c.name_en, c.description_ar, c.description_en
from catalog.categories c where c.is_active and length(btrim(c.name_en)) >= 2
   and c.id = :'assistant_category_id'
order by c.name_en limit 1;
grant select on category_fixture to authenticated;
do $$ begin
  if not exists (select 1 from category_fixture) then
    raise exception 'at least one category is required';
  end if;
end $$;
insert into auth.users (id, email)
values ('97f20000-0000-4000-8000-000000000098', 'assistant-category@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email)
values ('97f30000-0000-4000-8000-000000000098', '97f20000-0000-4000-8000-000000000098', 'active', 'Category Editor', 'assistant-category@test.local');
insert into identity.roles (code, name_ar, name_en, is_system)
values ('assistant_category_test', 'اختبار التصنيف', 'Assistant Category Test', false);
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '97f30000-0000-4000-8000-000000000098', r.id, :'assistant_branch_id'::uuid
from identity.roles r where r.code = 'assistant_category_test';
insert into identity.role_permissions (role_id, permission_id)
select r.id, p.id from identity.roles r join identity.permissions p
on p.code = 'catalog.category.write'
where r.code = 'assistant_category_test' on conflict do nothing;
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-000000000098","role":"authenticated","aud":"authenticated","session_id":"97f40000-0000-4000-8000-000000000098"}', true);
do $$
declare
  f record; v_directory jsonb; v_preview jsonb; v_result jsonb; v_readback jsonb;
  v_state_preview jsonb; v_state_result jsonb; v_stale_preview jsonb;
  v_stale_rejected boolean := false;
begin
  select * into f from category_fixture;
  v_directory := public.admin_assistant_category_directory(f.name_en, 30, null);
  if not exists (select 1 from jsonb_array_elements(v_directory->'categories') c
    where c->>'id' = f.id::text and c->>'name_ar' = f.name_ar) then
    raise exception 'category-only search omitted exact fixture: %', v_directory;
  end if;
  v_preview := public.admin_assistant_prepare_category(f.id, jsonb_build_object(
    'name_ar', f.name_ar || ' تعديل',
    'name_en', f.name_en,
    'description_ar', coalesce(f.description_ar, ''),
    'description_en', coalesce(f.description_en, '')
  ));
  v_result := public.admin_assistant_execute_catalog_action((v_preview->>'preview_id')::uuid);
  if v_result->>'ok' <> 'true'
     or v_result->>'action_type' is distinct from 'catalog.category.save'
     or v_result->>'id' is distinct from f.id::text
     or v_result->>'name_ar' is distinct from f.name_ar || ' تعديل' then
    raise exception 'category update did not return the expected entity: %', v_result;
  end if;
  v_readback := public.admin_assistant_category_directory(null, 1, f.id);
  if v_readback->'categories'->0->>'name_ar' <> f.name_ar || ' تعديل'
     or v_readback->'categories'->0->>'name_en' <> f.name_en then
    raise exception 'category fields did not read back correctly: %', v_readback;
  end if;
  v_stale_preview := public.admin_assistant_prepare_category_state(f.id, false);
  -- Simulate an intervening edit through the staff RPC. Direct writes cannot
  -- run the private category search maintenance function as authenticated.
  v_preview := public.admin_assistant_prepare_category(f.id, jsonb_build_object(
    'name_ar', f.name_ar || ' تعديل',
    'name_en', f.name_en || ' stale',
    'description_ar', coalesce(f.description_ar, ''),
    'description_en', coalesce(f.description_en, '')
  ));
  v_result := public.admin_assistant_execute_catalog_action((v_preview->>'preview_id')::uuid);
  if v_result->>'action_type' is distinct from 'catalog.category.save'
     or v_result->>'id' is distinct from f.id::text
     or v_result->>'name_en' is distinct from f.name_en || ' stale' then
    raise exception 'intervening category update failed: %', v_result;
  end if;
  begin
    perform public.admin_assistant_execute_category_state((v_stale_preview->>'preview_id')::uuid);
  exception when sqlstate '40001' then v_stale_rejected := true;
  end;
  if not v_stale_rejected then raise exception 'stale category state preview was accepted'; end if;
  v_state_preview := public.admin_assistant_prepare_category_state(f.id, false);
  v_state_result := public.admin_assistant_execute_category_state((v_state_preview->>'preview_id')::uuid);
  if v_state_result->>'ok' <> 'true' or v_state_result->>'verified' <> 'true'
     or v_state_result->>'category_id' <> f.id::text
     or v_state_result->>'is_active' <> 'false' then
    raise exception 'category state receipt did not verify: %', v_state_result;
  end if;
  if public.admin_assistant_execute_category_state((v_state_preview->>'preview_id')::uuid)->>'is_active' <> 'false' then
    raise exception 'category state replay did not return original receipt';
  end if;
end $$;
rollback;
