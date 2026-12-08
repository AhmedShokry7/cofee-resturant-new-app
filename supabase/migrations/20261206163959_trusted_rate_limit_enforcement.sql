-- Enforce customer rate limits within trusted database operations. The Edge
-- Function remains a UX preflight; direct PostgREST RPC calls cannot bypass
-- these transaction-scoped checks.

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

-- Only owned SECURITY DEFINER functions may invoke the enforcement helper.
revoke all on function public.enforce_customer_rate_limit(text, bigint)
  from public, anon, authenticated, service_role;

-- Wrap cart replacement so direct RPC calls, including empty-cart clears and
-- coupon validation flows that replace the cart, are counted atomically.
alter function orders.replace_customer_cart(uuid, jsonb)
  rename to replace_customer_cart_unlimited;
revoke all on function orders.replace_customer_cart_unlimited(uuid, jsonb)
  from public, anon, authenticated, service_role;

create function orders.replace_customer_cart(
  p_branch_id uuid,
  p_lines jsonb
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $function$
begin
  perform public.enforce_customer_rate_limit('replace_cart', 1);
  return orders.replace_customer_cart_unlimited(p_branch_id, p_lines);
end;
$function$;
revoke all on function orders.replace_customer_cart(uuid, jsonb)
  from public, anon;
grant execute on function orders.replace_customer_cart(uuid, jsonb)
  to authenticated, service_role;

-- The older place_order RPC remains supported. Gate it before repricing,
-- locking the cart, reserving stock, or creating financial rows.
alter function orders.place_order(uuid, text, text, uuid, text, text, uuid)
  rename to place_order_unlimited;
revoke all on function orders.place_order_unlimited(
  uuid, text, text, uuid, text, text, uuid
) from public, anon, authenticated, service_role;

create function orders.place_order(
  p_cart_id uuid,
  p_idempotency_key text,
  p_fulfillment_type text,
  p_delivery_zone_id uuid default null,
  p_coupon_code text default null,
  p_note text default null,
  p_address_id uuid default null
)
returns table (
  order_id uuid,
  order_number text,
  subtotal numeric,
  discount_total numeric,
  delivery_fee numeric,
  tax_total numeric,
  grand_total numeric,
  points_earned integer,
  reused_existing_order boolean
)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := auth.uid();
  v_existing orders.orders%rowtype;
begin
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  if nullif(btrim(coalesce(p_idempotency_key, '')), '') is null then
    raise exception 'idempotency key required' using errcode = '22023';
  end if;
  perform pg_advisory_xact_lock(
    hashtextextended(v_uid::text || ':order:' || p_idempotency_key, 0)
  );
  select * into v_existing
    from orders.orders o
   where o.user_id = v_uid and o.idempotency_key = p_idempotency_key;
  if found then
    return query select v_existing.id, v_existing.order_number,
      v_existing.subtotal, v_existing.discount_total, v_existing.delivery_fee,
      v_existing.tax_total, v_existing.grand_total,
      v_existing.loyalty_points_earned, true;
    return;
  end if;
  perform public.enforce_customer_rate_limit('place_order', 1);
  return query
    select * from orders.place_order_unlimited(
      p_cart_id, p_idempotency_key, p_fulfillment_type,
      p_delivery_zone_id, p_coupon_code, p_note, p_address_id
    );
end;
$function$;
revoke all on function orders.place_order(
  uuid, text, text, uuid, text, text, uuid
) from public, anon;
grant execute on function orders.place_order(
  uuid, text, text, uuid, text, text, uuid
) to authenticated, service_role;

-- The current atomic checkout entry point has a distinct rate bucket from the
-- cart replacement it performs.
alter function orders.place_order_with_lines(
  uuid, jsonb, text, text, uuid, text, text, uuid
) rename to place_order_with_lines_unlimited;
revoke all on function orders.place_order_with_lines_unlimited(
  uuid, jsonb, text, text, uuid, text, text, uuid
) from public, anon, authenticated, service_role;

create function orders.place_order_with_lines(
  p_branch_id uuid,
  p_lines jsonb,
  p_idempotency_key text,
  p_fulfillment_type text,
  p_delivery_zone_id uuid default null,
  p_coupon_code text default null,
  p_note text default null,
  p_address_id uuid default null
)
returns table (
  order_id uuid,
  order_number text,
  subtotal numeric,
  discount_total numeric,
  delivery_fee numeric,
  tax_total numeric,
  grand_total numeric,
  points_earned integer,
  reused_existing_order boolean
)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := auth.uid();
  v_existing orders.orders%rowtype;
begin
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  if nullif(btrim(coalesce(p_idempotency_key, '')), '') is null then
    raise exception 'idempotency key required' using errcode = '22023';
  end if;
  perform pg_advisory_xact_lock(
    hashtextextended(v_uid::text || ':order:' || p_idempotency_key, 0)
  );
  select * into v_existing
    from orders.orders o
   where o.user_id = v_uid and o.idempotency_key = p_idempotency_key;
  if found then
    return query select v_existing.id, v_existing.order_number,
      v_existing.subtotal, v_existing.discount_total, v_existing.delivery_fee,
      v_existing.tax_total, v_existing.grand_total,
      v_existing.loyalty_points_earned, true;
    return;
  end if;
  perform public.enforce_customer_rate_limit('place_order', 1);
  return query
    select * from orders.place_order_with_lines_unlimited(
      p_branch_id, p_lines, p_idempotency_key, p_fulfillment_type,
      p_delivery_zone_id, p_coupon_code, p_note, p_address_id
    );
end;
$function$;
revoke all on function orders.place_order_with_lines(
  uuid, jsonb, text, text, uuid, text, text, uuid
) from public, anon;
grant execute on function orders.place_order_with_lines(
  uuid, jsonb, text, text, uuid, text, text, uuid
) to authenticated, service_role;

-- Re-emit the public bridges so each resolves to the newly guarded internal
-- function while preserving the existing Data API contracts.
create or replace function public.replace_cart(
  p_branch_id uuid,
  p_lines jsonb
)
returns table (cart_id uuid, item_count integer, subtotal numeric)
language plpgsql
security invoker
set search_path = ''
as $function$
declare
  v_cart_id uuid;
begin
  v_cart_id := orders.replace_customer_cart(p_branch_id, p_lines);
  return query
    select v_cart_id,
           coalesce(sum(ci.quantity), 0)::integer,
           coalesce(round(sum(ci.line_total), 2), 0)
      from orders.cart_items ci
     where ci.cart_id = v_cart_id;
end;
$function$;
revoke all on function public.replace_cart(uuid, jsonb) from public, anon;
grant execute on function public.replace_cart(uuid, jsonb)
  to authenticated, service_role;

create or replace function public.place_order(
  p_cart_id uuid,
  p_idempotency_key text,
  p_fulfillment_type text,
  p_delivery_zone_id uuid default null,
  p_coupon_code text default null,
  p_note text default null,
  p_address_id uuid default null
)
returns table (
  order_id uuid,
  order_number text,
  subtotal numeric,
  discount_total numeric,
  delivery_fee numeric,
  tax_total numeric,
  grand_total numeric,
  points_earned integer,
  reused_existing_order boolean
)
language sql
security invoker
set search_path = ''
as $function$
  select * from orders.place_order(
    p_cart_id, p_idempotency_key, p_fulfillment_type,
    p_delivery_zone_id, p_coupon_code, p_note, p_address_id
  );
$function$;
revoke all on function public.place_order(
  uuid, text, text, uuid, text, text, uuid
) from public, anon;
grant execute on function public.place_order(
  uuid, text, text, uuid, text, text, uuid
) to authenticated, service_role;

create or replace function public.place_order_with_lines(
  p_branch_id uuid,
  p_lines jsonb,
  p_idempotency_key text,
  p_fulfillment_type text,
  p_delivery_zone_id uuid default null,
  p_coupon_code text default null,
  p_note text default null,
  p_address_id uuid default null
)
returns table (
  order_id uuid,
  order_number text,
  subtotal numeric,
  discount_total numeric,
  delivery_fee numeric,
  tax_total numeric,
  grand_total numeric,
  points_earned integer,
  reused_existing_order boolean
)
language sql
security invoker
set search_path = ''
as $function$
  select * from orders.place_order_with_lines(
    p_branch_id, p_lines, p_idempotency_key, p_fulfillment_type,
    p_delivery_zone_id, p_coupon_code, p_note, p_address_id
  );
$function$;
revoke all on function public.place_order_with_lines(
  uuid, jsonb, text, text, uuid, text, text, uuid
) from public, anon;
grant execute on function public.place_order_with_lines(
  uuid, jsonb, text, text, uuid, text, text, uuid
) to authenticated, service_role;

notify pgrst, 'reload schema';
