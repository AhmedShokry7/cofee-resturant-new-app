-- Atomic, owner-scoped customer bundle aggregate contract.
-- Synthetic fixtures roll back; no linked project is used.
\set ON_ERROR_STOP on

begin;

insert into auth.users (id, email) values
  ('aa130000-0000-4000-8000-000000000001', 'bundle-atomic-a@test.local'),
  ('aa130000-0000-4000-8000-000000000002', 'bundle-atomic-b@test.local');
insert into catalog.categories (id, name_ar, name_en, slug) values
  ('aa130000-0000-4000-8000-000000000010', 'اختبار الحزم', 'Bundle Test', 'bundle-atomic-contract');
insert into catalog.products (id, category_id, sku, slug, name_ar, name_en, base_price) values
  ('aa130000-0000-4000-8000-000000000011', 'aa130000-0000-4000-8000-000000000010', 'BUNDLE-ATOMIC-1', 'bundle-atomic-product-1', 'منتج أول', 'First product', 10),
  ('aa130000-0000-4000-8000-000000000012', 'aa130000-0000-4000-8000-000000000010', 'BUNDLE-ATOMIC-2', 'bundle-atomic-product-2', 'منتج ثان', 'Second product', 20);

set local role authenticated;
select set_config('request.jwt.claims', jsonb_build_object('sub', 'aa130000-0000-4000-8000-000000000001', 'role', 'authenticated', 'aud', 'authenticated')::text, true);
select set_config('request.jwt.claim.sub', 'aa130000-0000-4000-8000-000000000001', true);
select set_config('request.jwt.claim.role', 'authenticated', true);

do $test$
declare
  v_bundle uuid;
  v_denied boolean := false;
begin
  v_bundle := public.save_my_customer_bundle(
    null, 'Weekend coffee', 'Plan ahead', false, true, true,
    jsonb_build_array(
      jsonb_build_object('product_id', 'aa130000-0000-4000-8000-000000000011', 'quantity', 1, 'selected_options', jsonb_build_object('size', 'small')),
      jsonb_build_object('product_id', 'aa130000-0000-4000-8000-000000000012', 'quantity', 2, 'selected_options', '{}'::jsonb)
    )
  );
  if not exists (select 1 from public.customer_bundles where id = v_bundle and user_id = auth.uid())
     or (select count(*) from public.customer_bundle_items where bundle_id = v_bundle) <> 2 then
    raise exception 'FAIL: create did not persist the owned bundle and both items';
  end if;

  begin
    perform public.save_my_customer_bundle(
      v_bundle, 'Partially saved name', 'Must roll back', true, false, true,
      jsonb_build_array(
        jsonb_build_object('product_id', 'aa130000-0000-4000-8000-000000000011', 'quantity', 3, 'selected_options', '{}'::jsonb),
        jsonb_build_object('product_id', 'aa130000-0000-4000-8000-000000000012', 'quantity', 0, 'selected_options', '{}'::jsonb)
      )
    );
    raise exception 'FAIL: invalid item replacement unexpectedly succeeded';
  exception when check_violation then
    null;
  end;
  if not exists (select 1 from public.customer_bundles where id = v_bundle and name = 'Weekend coffee' and is_favorite = false and is_active = true)
     or (select count(*) from public.customer_bundle_items where bundle_id = v_bundle) <> 2 then
    raise exception 'FAIL: failed item replacement left a partially changed aggregate';
  end if;

  perform public.save_my_customer_bundle(
    v_bundle, 'Weekend updated', 'Updated description', true, false, true,
    jsonb_build_array(
      jsonb_build_object('product_id', 'aa130000-0000-4000-8000-000000000012', 'quantity', 3, 'selected_options', jsonb_build_object('size', 'large'), 'note', 'extra hot')
    )
  );
  if not exists (
    select 1 from public.customer_bundles
     where id = v_bundle and name = 'Weekend updated' and is_favorite and not is_active
  ) or not exists (
    select 1 from public.customer_bundle_items
     where bundle_id = v_bundle and product_id = 'aa130000-0000-4000-8000-000000000012'
       and quantity = 3 and selected_options = '{"size":"large"}'::jsonb and note = 'extra hot'
  ) or (select count(*) from public.customer_bundle_items where bundle_id = v_bundle) <> 1 then
    raise exception 'FAIL: valid item replacement did not atomically update the aggregate';
  end if;

  perform public.save_my_customer_bundle(
    v_bundle, 'Weekend updated', 'Updated description', null, null, true, '[]'::jsonb
  );
  if exists (select 1 from public.customer_bundle_items where bundle_id = v_bundle) then
    raise exception 'FAIL: an explicit empty replacement did not clear old items';
  end if;

  perform public.save_my_customer_bundle(
    v_bundle, 'Weekend renamed', null, null, null, false, null
  );
  if not exists (select 1 from public.customer_bundles where id = v_bundle and name = 'Weekend renamed' and is_favorite and not is_active)
     or (select count(*) from public.customer_bundle_items where bundle_id = v_bundle) <> 0 then
    raise exception 'FAIL: metadata-only update changed flags or items';
  end if;

  perform set_config('request.jwt.claims', jsonb_build_object('sub', 'aa130000-0000-4000-8000-000000000002', 'role', 'authenticated', 'aud', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', 'aa130000-0000-4000-8000-000000000002', true);
  begin
    perform public.save_my_customer_bundle(v_bundle, 'Other customer', null, null, null, false, null);
    raise exception 'FAIL: another customer updated this bundle';
  exception when no_data_found then
    null;
  end;
  if public.delete_my_customer_bundle(v_bundle) then
    raise exception 'FAIL: another customer deleted this bundle';
  end if;
  perform set_config('request.jwt.claims', jsonb_build_object('sub', 'aa130000-0000-4000-8000-000000000001', 'role', 'authenticated', 'aud', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', 'aa130000-0000-4000-8000-000000000001', true);
  if not exists (select 1 from public.customer_bundles where id = v_bundle and user_id = 'aa130000-0000-4000-8000-000000000001' and name = 'Weekend renamed') then
    raise exception 'FAIL: cross-customer operation changed the bundle';
  end if;

  perform set_config('request.jwt.claims', jsonb_build_object('sub', 'aa130000-0000-4000-8000-000000000001', 'role', 'authenticated', 'aud', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', 'aa130000-0000-4000-8000-000000000001', true);
  if not public.mark_my_customer_bundle_used(v_bundle) then
    raise exception 'FAIL: owner could not mark the bundle used';
  end if;
  if not public.delete_my_customer_bundle(v_bundle) then
    raise exception 'FAIL: owner could not delete the bundle';
  end if;
  if exists (select 1 from public.customer_bundle_items where bundle_id = v_bundle) then
    raise exception 'FAIL: bundle deletion did not cascade item rows';
  end if;
end
$test$;

reset role;

do $grants$
begin
  if has_function_privilege('anon', 'public.save_my_customer_bundle(uuid,text,text,boolean,boolean,boolean,jsonb)', 'EXECUTE')
     or has_function_privilege('anon', 'public.delete_my_customer_bundle(uuid)', 'EXECUTE')
     or has_function_privilege('anon', 'public.mark_my_customer_bundle_used(uuid)', 'EXECUTE') then
    raise exception 'FAIL: anon can execute a customer bundle mutation RPC';
  end if;
  if not has_function_privilege('authenticated', 'public.save_my_customer_bundle(uuid,text,text,boolean,boolean,boolean,jsonb)', 'EXECUTE')
     or not has_function_privilege('authenticated', 'public.delete_my_customer_bundle(uuid)', 'EXECUTE')
     or not has_function_privilege('authenticated', 'public.mark_my_customer_bundle_used(uuid)', 'EXECUTE') then
    raise exception 'FAIL: authenticated cannot execute the customer bundle RPCs';
  end if;
end
$grants$;

rollback;



