-- Rollback-only integration check for the permission-checked product modifier
-- read. Requires an active product and the additive product options migration.
\set ON_ERROR_STOP on
begin;
\ir fixtures/admin_assistant_catalog.sql

create temporary table product_options_fixture on commit drop as
select p.id as product_id,
       (select count(*)::integer
          from catalog.effective_product_option_groups(p.id)) as expected_groups,
       (select count(ov.id)::integer
          from catalog.effective_product_option_groups(p.id) e
          join catalog.option_values ov on ov.group_id = e.group_id and ov.is_active) as expected_values
  from catalog.products p
 where p.is_active and p.archived_at is null
   and p.id = :'assistant_product_id'
 order by p.name_en
 limit 1;
grant select on product_options_fixture to authenticated;
do $$
begin
  if not exists (select 1 from product_options_fixture) then
    raise exception 'test precondition failed: an active product is required';
  end if;
end;
$$;

insert into auth.users (id, email)
values ('97f20000-0000-4000-8000-000000000094', 'assistant-product-options@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email)
values ('97f30000-0000-4000-8000-000000000094', '97f20000-0000-4000-8000-000000000094', 'active', 'Product Options Reader', 'assistant-product-options@test.local');
insert into identity.roles (code, name_ar, name_en, is_system)
values ('assistant_product_options_test', 'اختبار خيارات المنتج', 'Assistant Product Options Test', false);
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '97f30000-0000-4000-8000-000000000094', r.id, :'assistant_branch_id'::uuid
  from identity.roles r where r.code = 'assistant_product_options_test';
insert into identity.role_permissions (role_id, permission_id)
select r.id, p.id from identity.roles r
join identity.permissions p on p.code = 'catalog.product.write'
where r.code = 'assistant_product_options_test'
on conflict do nothing;

set local role authenticated;
select set_config(
  'request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-000000000094","role":"authenticated","aud":"authenticated","session_id":"97f40000-0000-4000-8000-000000000094"}',
  true
);

do $$
declare
  f record;
  v_result jsonb;
begin
  select * into f from product_options_fixture;
  v_result := public.admin_assistant_product_options(f.product_id);
  if v_result->'product'->>'id' <> f.product_id::text
     or (v_result->>'group_count')::integer <> f.expected_groups
     or (v_result->>'value_count')::integer <> f.expected_values then
    raise exception 'modifier lookup diverged from the shared resolver: %', v_result;
  end if;
  if v_result::text like '%supplier_cost%' or v_result::text like '%internal_note%' then
    raise exception 'modifier lookup leaked an unreviewed field';
  end if;
end;
$$;

rollback;
