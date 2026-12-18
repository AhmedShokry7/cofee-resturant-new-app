-- Enforce coupon-guessing quotas at the authenticated PostgREST boundary.
-- The Edge Function remains a UX preflight; direct RPC calls cannot bypass
-- this transaction-scoped database counter.

create or replace function public.enforce_customer_rate_limit(
  p_endpoint text,
  p_cost bigint default 1
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := auth.uid();
  v_limit bigint;
  v_allowed boolean;
  v_reset timestamptz;
begin
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;

  v_limit := case p_endpoint
    when 'place_order' then 10
    when 'replace_cart' then 60
    when 'coupon_validation' then 30
    else null
  end;
  if v_limit is null then
    raise exception 'unsupported rate limit endpoint' using errcode = '22023';
  end if;
  if p_cost is null or p_cost < 1 or p_cost > 10 then
    raise exception 'invalid rate limit cost' using errcode = '22023';
  end if;

  select r.allowed, r.reset_at
    into v_allowed, v_reset
    from public.increment_rate_limit(
      v_uid, 'db:' || p_endpoint, v_limit, p_cost, 3600
    ) r;
  if not coalesce(v_allowed, false) then
    raise exception 'rate_limit_exceeded'
      using errcode = 'P0001',
            detail = format('retry_at=%s', v_reset);
  end if;
end;
$function$;

revoke all on function public.enforce_customer_rate_limit(text, bigint)
  from public, anon, authenticated, service_role;

-- Preserve the established coupon contracts behind private implementations.
-- The wrappers rate-limit before pricing/replacing a caller's cart, so direct
-- RPC calls receive the same trusted quota as calls made through the app.
alter function public.validate_coupon_for_cart(uuid, text, jsonb)
  rename to validate_coupon_for_cart_unlimited;
revoke all on function public.validate_coupon_for_cart_unlimited(
  uuid, text, jsonb
) from public, anon, authenticated, service_role;

create function public.validate_coupon_for_cart(
  p_branch_id uuid,
  p_code text,
  p_lines jsonb
)
returns table (
  coupon_id uuid,
  code text,
  discount numeric,
  message text,
  cart_subtotal numeric,
  reason_code text
)
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if auth.uid() is null and coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  if auth.uid() is not null then
    perform public.enforce_customer_rate_limit('coupon_validation', 1);
  end if;
  return query
    select * from public.validate_coupon_for_cart_unlimited(
      p_branch_id, p_code, p_lines
    );
end;
$function$;
revoke all on function public.validate_coupon_for_cart(
  uuid, text, jsonb
) from public, anon;
grant execute on function public.validate_coupon_for_cart(
  uuid, text, jsonb
) to authenticated, service_role;

alter function public.validate_coupon(text, numeric, uuid)
  rename to validate_coupon_unlimited;
revoke all on function public.validate_coupon_unlimited(
  text, numeric, uuid
) from public, anon, authenticated, service_role;

create function public.validate_coupon(
  p_code text,
  p_subtotal numeric,
  p_branch_id uuid default null
)
returns table (
  coupon_id uuid,
  code text,
  discount numeric,
  message text,
  reason_code text
)
language plpgsql
security definer
set search_path = ''
as $function$
begin
  if auth.uid() is null and coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  if auth.uid() is not null then
    perform public.enforce_customer_rate_limit('coupon_validation', 1);
  end if;
  return query
    select * from public.validate_coupon_unlimited(
      p_code, p_subtotal, p_branch_id
    );
end;
$function$;
revoke all on function public.validate_coupon(text, numeric, uuid)
  from public, anon;
grant execute on function public.validate_coupon(text, numeric, uuid)
  to authenticated, service_role;

notify pgrst, 'reload schema';
