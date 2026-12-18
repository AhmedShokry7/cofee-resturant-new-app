-- Run against an isolated database after applying local migrations only.
do $test$
declare
  v_definition text;
begin
  select pg_get_functiondef(
    'orders.place_order_impl(uuid,text,text,uuid,text,text,uuid)'::regprocedure
  ) into v_definition;

  if array_length(regexp_split_to_array(lower(v_definition), 'for update'), 1) - 1 < 2
     or position('v_locked_cart_id' in v_definition) = 0
     or position('v_coupon_id' in v_definition) = 0
     or position('place_order_impl_without_coupon_lock' in v_definition) = 0 then
    raise exception 'order implementation must lock cart then coupon before validation';
  end if;

  if has_function_privilege(
    'authenticated',
    'orders.place_order_impl_without_coupon_lock(uuid,text,text,uuid,text,text,uuid)',
    'EXECUTE'
  ) then
    raise exception 'unlocked order implementation must remain private';
  end if;

  if has_function_privilege(
    'authenticated',
    'orders.place_order_impl(uuid,text,text,uuid,text,text,uuid)',
    'EXECUTE'
  ) then
    raise exception 'internal order implementation must remain private';
  end if;
end;
$test$;
