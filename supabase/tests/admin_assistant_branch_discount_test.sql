-- Rollback-only branch discount integration scenario. Requires at least one
-- active product and active branch in an isolated development database, plus
-- the additive 20261130200000 migration.
\set ON_ERROR_STOP on
begin;
\ir fixtures/admin_assistant_catalog.sql

create temporary table branch_discount_fixture on commit drop as
select b.id as branch_id, p.id as product_id
  from core.branches b
 cross join catalog.products p
 where b.is_active and p.is_active and p.archived_at is null
   and b.id = :'assistant_branch_id' and p.id = :'assistant_product_id'
 order by b.code, p.name_en
 limit 1;
grant select on branch_discount_fixture to authenticated;
do $$
begin
  if not exists (select 1 from branch_discount_fixture) then
    raise exception 'test precondition failed: active branch and product are required';
  end if;
end;
$$;

insert into auth.users (id, email)
values ('97f20000-0000-4000-8000-000000000093', 'assistant-branch-discount@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email)
values ('97f30000-0000-4000-8000-000000000093', '97f20000-0000-4000-8000-000000000093', 'active', 'Branch Discount Author', 'assistant-branch-discount@test.local');
insert into identity.roles (code, name_ar, name_en, is_system)
values ('assistant_branch_discount_test', 'اختبار خصم الفرع', 'Assistant Branch Discount Test', false);
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '97f30000-0000-4000-8000-000000000093', r.id, f.branch_id
  from identity.roles r cross join branch_discount_fixture f
 where r.code = 'assistant_branch_discount_test';
insert into identity.role_permissions (role_id, permission_id)
select r.id, p.id from identity.roles r
join identity.permissions p on p.code = 'catalog.product.write'
where r.code = 'assistant_branch_discount_test'
on conflict do nothing;

set local role authenticated;
select set_config(
  'request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-000000000093","role":"authenticated","aud":"authenticated","session_id":"97f40000-0000-4000-8000-000000000093"}',
  true
);

do $$
declare
  f record;
  v_branches jsonb;
  v_preview jsonb;
  v_stale jsonb;
  v_receipt jsonb;
  v_preview_id uuid;
  v_stale_id uuid;
  v_rejected boolean := false;
begin
  select * into f from branch_discount_fixture;
  v_branches := public.admin_assistant_managed_product_branches();
  if not exists (
    select 1 from jsonb_array_elements(v_branches) b
     where b->>'id' = f.branch_id::text
  ) then raise exception 'managed branch lookup omitted assigned branch'; end if;

  v_preview := public.admin_assistant_prepare_branch_discount(
    f.product_id, f.branch_id, 20, null, null, false, false, false
  );
  v_preview_id := (v_preview->>'preview_id')::uuid;
  v_receipt := public.admin_assistant_execute_branch_discount(v_preview_id);
  if v_receipt->>'ok' <> 'true' or v_receipt->>'verified' <> 'true'
     or v_receipt->'discount_percentage' is distinct from '20'::jsonb
     or v_receipt->>'branch_id' <> f.branch_id::text
     or v_receipt->>'product_id' <> f.product_id::text then
    raise exception 'branch discount receipt was not verified: %', v_receipt;
  end if;
  if public.admin_assistant_execute_branch_discount(v_preview_id) is distinct from v_receipt then
    raise exception 'replayed confirmation did not return the original receipt';
  end if;

  v_stale := public.admin_assistant_prepare_branch_discount(
    f.product_id, f.branch_id, 25, null, null, false, false, false
  );
  v_stale_id := (v_stale->>'preview_id')::uuid;
  insert into catalog.branch_product_pricing (
    branch_id, product_id, discount_percentage, use_general_discount
  ) values (f.branch_id, f.product_id, 26, false)
  on conflict (branch_id, product_id) do update
    set discount_percentage = excluded.discount_percentage;
  begin
    perform public.admin_assistant_execute_branch_discount(v_stale_id);
  exception when sqlstate '40001' then
    v_rejected := true;
  end;
  if not v_rejected then raise exception 'stale branch discount preview was accepted'; end if;
end;
$$;

rollback;
