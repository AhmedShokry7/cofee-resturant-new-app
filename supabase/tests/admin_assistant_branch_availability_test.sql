-- Rollback-only branch availability scenario. Requires the additive migration
-- and one active branch/product in an isolated development database.
\set ON_ERROR_STOP on
begin;
\ir fixtures/admin_assistant_catalog.sql
create temporary table availability_fixture on commit drop as
select b.id branch_id, p.id product_id from core.branches b
cross join catalog.products p
where b.is_active and p.is_active and p.archived_at is null
   and b.id = :'assistant_branch_id' and p.id = :'assistant_product_id'
order by b.code, p.name_en limit 1;
grant select on availability_fixture to authenticated;
do $$ begin
  if not exists (select 1 from availability_fixture) then
    raise exception 'active branch and product required';
  end if;
end $$;
insert into catalog.branch_product_pricing
  (branch_id, product_id, price_override, is_available, is_featured)
select branch_id, product_id, 123.45, true, false from availability_fixture
on conflict (branch_id, product_id) do update set
  price_override = 123.45, is_available = true, is_featured = false;
insert into auth.users (id, email)
values ('97f20000-0000-4000-8000-000000000096', 'assistant-availability@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email)
values ('97f30000-0000-4000-8000-000000000096', '97f20000-0000-4000-8000-000000000096', 'active', 'Availability Author', 'assistant-availability@test.local');
insert into identity.roles (code, name_ar, name_en, is_system)
values ('assistant_availability_test', 'اختبار إتاحة الفرع', 'Assistant Availability Test', false);
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '97f30000-0000-4000-8000-000000000096', r.id, f.branch_id
from identity.roles r cross join availability_fixture f
where r.code = 'assistant_availability_test';
insert into identity.role_permissions (role_id, permission_id)
select r.id, p.id from identity.roles r join identity.permissions p
on p.code = 'catalog.product.write'
where r.code = 'assistant_availability_test' on conflict do nothing;
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-000000000096","role":"authenticated","aud":"authenticated","session_id":"97f40000-0000-4000-8000-000000000096"}', true);
do $$
declare f record; v_preview jsonb; v_receipt jsonb; v_id uuid;
begin
  select * into f from availability_fixture;
  v_preview := public.admin_assistant_prepare_branch_availability(f.product_id, f.branch_id, false);
  v_id := (v_preview->>'preview_id')::uuid;
  v_receipt := public.admin_assistant_execute_branch_availability(v_id);
  if v_receipt->>'ok' <> 'true' or v_receipt->>'verified' <> 'true'
     or v_receipt->>'product_id' <> f.product_id::text
     or v_receipt->>'branch_id' <> f.branch_id::text
     or v_receipt->>'is_available' <> 'false'
     or v_receipt->>'scope' <> 'this branch only' then
    raise exception 'availability receipt did not verify: %', v_receipt;
  end if;
  if public.admin_assistant_execute_branch_availability(v_id)->>'is_available' <> 'false' then
    raise exception 'replay did not return the original availability receipt';
  end if;
  if not exists (select 1 from catalog.branch_product_pricing
    where branch_id = f.branch_id and product_id = f.product_id
      and is_available = false and price_override = 123.45 and not is_featured) then
    raise exception 'availability change failed to preserve branch pricing fields';
  end if;
end $$;
rollback;
