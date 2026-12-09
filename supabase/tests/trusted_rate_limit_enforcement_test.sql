-- Static catalog assertions for the trusted rate-limit boundary.
-- Run against an isolated database after applying local migrations only.
do $test$
declare
  v_definition text;
begin
  if has_function_privilege(
    'authenticated',
    'public.enforce_customer_rate_limit(text,bigint)',
    'EXECUTE'
  ) then
    raise exception 'authenticated must not call the internal quota helper';
  end if;

  select pg_get_functiondef(
    'orders.replace_customer_cart(uuid,jsonb)'::regprocedure
  ) into v_definition;
  if position('enforce_customer_rate_limit' in v_definition) = 0 then
    raise exception 'replace_customer_cart is missing the trusted quota check';
  end if;

  select pg_get_functiondef(
    'orders.place_order(uuid,text,text,uuid,text,text,uuid)'::regprocedure
  ) into v_definition;
  if position('enforce_customer_rate_limit' in v_definition) = 0 then
    raise exception 'place_order is missing the trusted quota check';
  end if;

  select pg_get_functiondef(
    'orders.place_order_with_lines(uuid,jsonb,text,text,uuid,text,text,uuid)'::regprocedure
  ) into v_definition;
  if position('enforce_customer_rate_limit' in v_definition) = 0 then
    raise exception 'place_order_with_lines is missing the trusted quota check';
  end if;

  if has_function_privilege(
    'authenticated',
    'orders.replace_customer_cart_unlimited(uuid,jsonb)',
    'EXECUTE'
  ) or has_function_privilege(
    'authenticated',
    'orders.place_order_unlimited(uuid,text,text,uuid,text,text,uuid)',
    'EXECUTE'
  ) or has_function_privilege(
    'authenticated',
    'orders.place_order_with_lines_unlimited(uuid,jsonb,text,text,uuid,text,text,uuid)',
    'EXECUTE'
  ) then
    raise exception 'unlimited implementation functions must remain private';
  end if;

  select pg_get_functiondef(
    'public.validate_coupon_for_cart(uuid,text,jsonb,bigint)'::regprocedure
  ) into v_definition;
  if position('enforce_customer_rate_limit' in v_definition) = 0 then
    raise exception 'validate_coupon_for_cart is missing the trusted quota check';
  end if;

  select pg_get_functiondef(
    'public.validate_coupon(text,numeric,uuid)'::regprocedure
  ) into v_definition;
  if position('enforce_customer_rate_limit' in v_definition) = 0 then
    raise exception 'validate_coupon is missing the trusted quota check';
  end if;

  if has_function_privilege(
    'anon', 'public.validate_coupon(text,numeric,uuid)', 'EXECUTE'
  ) or has_function_privilege(
    'anon', 'public.validate_coupon_for_cart(uuid,text,jsonb,bigint)', 'EXECUTE'
  ) or has_function_privilege(
    'authenticated', 'public.validate_coupon_unlimited(text,numeric,uuid)', 'EXECUTE'
  ) or has_function_privilege(
    'authenticated', 'public.validate_coupon_for_cart_unlimited(uuid,text,jsonb)', 'EXECUTE'
  ) then
    raise exception 'coupon validation bypass functions must remain private';
  end if;
  if to_regprocedure('public.validate_coupon_for_cart(uuid,text,jsonb)') is not null then
    raise exception 'unversioned cart coupon validation must be unavailable';
  end if;
end;
$test$;
