-- Serialize coupon validation and redemption for each coupon row. The check
-- inside the original order implementation then observes redemptions committed
-- by the previous waiter, so global and per-customer limits cannot be exceeded
-- by concurrent checkout transactions.
alter function orders.place_order_impl(
  uuid, text, text, uuid, text, text, uuid
) rename to place_order_impl_without_coupon_lock;

create function orders.place_order_impl(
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
as $fn$
declare
  v_locked_cart_id uuid;
  v_coupon_id uuid;
begin
  if auth.uid() is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;

  -- Match the established idempotency -> cart -> coupon lock order used by
  -- order entry points. In particular, with-lines checkout has already locked
  -- the cart while replacing its contents before it reaches this wrapper.
  select c.id into v_locked_cart_id
    from orders.carts c
   where c.id = p_cart_id
     and c.user_id = auth.uid()
     and c.status = 'active'
   for update;

  if not found then
    return query
      select * from orders.place_order_impl_without_coupon_lock(
        p_cart_id, p_idempotency_key, p_fulfillment_type,
        p_delivery_zone_id, p_coupon_code, p_note, p_address_id
      );
    return;
  end if;

  if nullif(btrim(coalesce(p_coupon_code, '')), '') is not null then
    select c.id into v_coupon_id
      from marketing.coupons c
     where c.code = upper(btrim(p_coupon_code))
     for update;
  end if;

  return query
    select * from orders.place_order_impl_without_coupon_lock(
      p_cart_id, p_idempotency_key, p_fulfillment_type,
      p_delivery_zone_id, p_coupon_code, p_note, p_address_id
    );
end;
$fn$;

revoke all on function orders.place_order_impl(
  uuid, text, text, uuid, text, text, uuid
) from public, anon, authenticated, service_role;
revoke all on function orders.place_order_impl_without_coupon_lock(
  uuid, text, text, uuid, text, text, uuid
) from public, anon, authenticated, service_role;

comment on function orders.place_order_impl(uuid, text, text, uuid, text, text, uuid) is
  'Serializes coupon usage checks by coupon row before invoking the original transaction implementation.';

notify pgrst, 'reload schema';
