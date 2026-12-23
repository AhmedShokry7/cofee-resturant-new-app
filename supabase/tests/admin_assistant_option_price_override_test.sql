-- Rollback-only check for confirmation-gated per-product option pricing.
-- Requires an active product with an effective active option value and the
-- additive 20261130220000 migration in an isolated development database.
\set ON_ERROR_STOP on
begin;
\ir fixtures/admin_assistant_catalog.sql

create temporary table option_price_fixture on commit drop as
select p.id as product_id, ov.id as value_id, ov.price_delta as default_delta,
       pvp.price_delta as prior_override
  from catalog.products p
  join lateral catalog.effective_product_option_groups(p.id) e on true
  join catalog.option_groups g on g.id = e.group_id and g.is_active
  join catalog.option_values ov on ov.group_id = g.id and ov.is_active
  left join catalog.product_option_value_pricing pvp
    on pvp.product_id = p.id and pvp.value_id = ov.id
 where p.is_active and p.archived_at is null
   and p.id = :'assistant_product_id' and ov.id = :'assistant_option_value_id'
 order by p.name_en, g.sort_order, ov.sort_order
 limit 1;
grant select on option_price_fixture to authenticated;
do $$ begin
  if not exists (select 1 from option_price_fixture) then
    raise exception 'test precondition failed: active product with effective modifier required';
  end if;
end $$;

insert into auth.users (id, email)
values ('97f20000-0000-4000-8000-000000000095', 'assistant-option-price@test.local');
insert into identity.staff_members (id, user_id, status, full_name, email)
values ('97f30000-0000-4000-8000-000000000095', '97f20000-0000-4000-8000-000000000095', 'active', 'Option Price Author', 'assistant-option-price@test.local');
insert into identity.roles (code, name_ar, name_en, is_system)
values ('assistant_option_price_test', 'اختبار سعر الخيار', 'Assistant Option Price Test', false);
insert into identity.staff_roles (staff_id, role_id, branch_id)
select '97f30000-0000-4000-8000-000000000095', r.id, :'assistant_branch_id'::uuid
  from identity.roles r where r.code = 'assistant_option_price_test';
insert into identity.role_permissions (role_id, permission_id)
select r.id, p.id from identity.roles r
join identity.permissions p on p.code = 'catalog.product.write'
where r.code = 'assistant_option_price_test'
on conflict do nothing;

set local role authenticated;
select set_config(
  'request.jwt.claims',
  '{"sub":"97f20000-0000-4000-8000-000000000095","role":"authenticated","aud":"authenticated","session_id":"97f40000-0000-4000-8000-000000000095"}',
  true
);

do $$
declare
  f record;
  v_preview jsonb;
  v_receipt jsonb;
  v_stale jsonb;
  v_stale_id uuid;
  v_rejected boolean := false;
  v_new_delta numeric;
begin
  select * into f from option_price_fixture;
  v_new_delta := coalesce(f.prior_override, f.default_delta) + 1;
  v_preview := public.admin_assistant_prepare_option_price_override(
    f.product_id, f.value_id, v_new_delta
  );
  if v_preview->>'scope' <> 'this product only'
     or (v_preview->'before'->>'default_delta')::numeric <> f.default_delta then
    raise exception 'preview omitted product scope or group default: %', v_preview;
  end if;
  v_receipt := public.admin_assistant_execute_option_price_override((v_preview->>'preview_id')::uuid);
  if v_receipt->>'ok' <> 'true' or v_receipt->>'verified' <> 'true'
     or v_receipt->>'product_id' <> f.product_id::text
     or v_receipt->>'value_id' <> f.value_id::text
     or (v_receipt->>'price_delta')::numeric <> v_new_delta then
    raise exception 'option override receipt was not verified: %', v_receipt;
  end if;
  if public.admin_assistant_execute_option_price_override((v_preview->>'preview_id')::uuid)
      ->>'price_delta' <> v_new_delta::text then
    raise exception 'replayed confirmation did not return the original receipt';
  end if;
  if (select ov.price_delta from catalog.option_values ov where ov.id = f.value_id)
      is distinct from f.default_delta then
    raise exception 'per-product override changed the shared option default';
  end if;

  v_stale := public.admin_assistant_prepare_option_price_override(
    f.product_id, f.value_id, v_new_delta + 1
  );
  v_stale_id := (v_stale->>'preview_id')::uuid;
  update catalog.product_option_value_pricing
     set price_delta = v_new_delta + 2
   where product_id = f.product_id and value_id = f.value_id;
  begin
    perform public.admin_assistant_execute_option_price_override(v_stale_id);
  exception when sqlstate '40001' then
    v_rejected := true;
  end;
  if not v_rejected then raise exception 'stale option price preview was accepted'; end if;
end;
$$;

rollback;
