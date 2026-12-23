-- Rollback-only branch price override scenario. Requires the additive
-- migration plus an active branch/product in an isolated development database.
\set ON_ERROR_STOP on
begin;
\ir fixtures/admin_assistant_catalog.sql
create temporary table price_fixture on commit drop as
select b.id branch_id, p.id product_id, p.base_price
from core.branches b cross join catalog.products p
where b.is_active and p.is_active and p.archived_at is null
   and b.id = :'assistant_branch_id' and p.id = :'assistant_product_id'
order by b.code, p.name_en limit 1;
grant select on price_fixture to authenticated;
do $$ begin
  if not exists (select 1 from price_fixture) then
    raise exception 'active branch and product required';
  end if;
end $$;
insert into catalog.branch_product_pricing
  (branch_id, product_id, price_override, is_available, is_featured)
select branch_id, product_id, 15.50, true, false from price_fixture
on conflict (branch_id, product_id) do update set
  price_override = 15.50, is_available = true, is_featured = false;
insert into auth.users (id, email)
values ('97f20000-0000-4000-8000-000000000097', 'assistant-branch-price@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email)
values ('97f30000-0000-4000-8000-000000000097', '97f20000-0000-4000-8000-000000000097', 'active', 'Branch Price Author', 'assistant-branch-price@test.local');
insert into identity.roles (code, name_ar, name_en, is_system)
values ('assistant_branch_price_test', 'اختبار سعر الفرع', 'Assistant Branch Price Test', false);
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '97f30000-0000-4000-8000-000000000097', r.id, f.branch_id
from identity.roles r cross join price_fixture f
where r.code = 'assistant_branch_price_test';
insert into identity.role_permissions (role_id, permission_id)
select r.id, p.id from identity.roles r join identity.permissions p
on p.code = 'catalog.product.write'
where r.code = 'assistant_branch_price_test' on conflict do nothing;
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-000000000097","role":"authenticated","aud":"authenticated","session_id":"97f40000-0000-4000-8000-000000000097"}', true);
do $$
declare
  f record; v_preview jsonb; v_receipt jsonb; v_stale jsonb; v_clear jsonb;
  v_stale_id uuid; v_rejected boolean := false;
begin
  select * into f from price_fixture;
  v_preview := public.admin_assistant_prepare_branch_price(f.product_id, f.branch_id, 18, false);
  v_receipt := public.admin_assistant_execute_branch_price((v_preview->>'preview_id')::uuid);
  if v_receipt->>'ok' <> 'true' or v_receipt->>'verified' <> 'true'
     or v_receipt->>'product_id' <> f.product_id::text
     or v_receipt->>'branch_id' <> f.branch_id::text
     or v_receipt->'price_override' is distinct from '18'::jsonb
     or v_receipt->>'scope' <> 'this branch only' then
    raise exception 'branch price receipt did not verify: %', v_receipt;
  end if;
  if public.admin_assistant_execute_branch_price((v_preview->>'preview_id')::uuid) is distinct from v_receipt then
    raise exception 'replay did not return the original branch price receipt';
  end if;
  if not exists (select 1 from catalog.branch_product_pricing
    where branch_id = f.branch_id and product_id = f.product_id
      and price_override = 18 and is_available and not is_featured) then
    raise exception 'branch price update changed availability or was not persisted';
  end if;
  v_clear := public.admin_assistant_prepare_branch_price(f.product_id, f.branch_id, null, true);
  v_receipt := public.admin_assistant_execute_branch_price((v_clear->>'preview_id')::uuid);
  if v_receipt->>'price_override' is not null
     or (v_receipt->>'effective_price')::numeric <> f.base_price then
    raise exception 'clearing override did not restore the current base price: %', v_receipt;
  end if;
  v_stale := public.admin_assistant_prepare_branch_price(f.product_id, f.branch_id, 19, false);
  v_stale_id := (v_stale->>'preview_id')::uuid;
  update catalog.branch_product_pricing set price_override = 17
   where branch_id = f.branch_id and product_id = f.product_id;
  begin
    perform public.admin_assistant_execute_branch_price(v_stale_id);
  exception when sqlstate '40001' then v_rejected := true;
  end;
  if not v_rejected then raise exception 'stale branch price preview was accepted'; end if;
end $$;
rollback;
