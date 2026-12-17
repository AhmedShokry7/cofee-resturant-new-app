-- Persist the selected offline checkout method with the order. Online methods
-- continue through the captured-payment finalizer and never use this RPC.
begin;

-- Keep the existing 11 argument RPC safe for older app builds. An unpaid
-- customer order through this path is COD; Moyasar finalization replaces the
-- temporary cash assignment with the verified online method in the same
-- transaction.
create or replace function public.place_order_with_quote(
  p_branch_id uuid,
  p_lines jsonb,
  p_idempotency_key text,
  p_fulfillment_type text,
  p_expected_total numeric,
  p_delivery_zone_id uuid,
  p_coupon_code text,
  p_note text,
  p_address_id uuid,
  p_subscription_run_id uuid,
  p_expected_cart_revision bigint
)
returns table(
  order_id uuid,
  order_number text,
  subtotal numeric,
  discount_total numeric,
  delivery_fee numeric,
  tax_total numeric,
  grand_total numeric,
  points_earned integer,
  reused_existing_order boolean,
  product_discount_total numeric
)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := auth.uid();
  v_cart_id uuid;
  v_revision bigint;
  v_order record;
  v_saved orders.orders%rowtype;
  v_cash_method_id uuid;
begin
  perform identity.require_customer_verification(CASE
    WHEN auth.role() = 'service_role'
      AND current_setting('app.moyasar_snapshot_finalization', true) = 'on'
    THEN 'online_payment'
    ELSE 'cash_on_delivery'
  END);
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(v_uid::text || ':cart', 0));
  if not exists (
    select 1 from orders.orders o
     where o.user_id = v_uid and o.idempotency_key = p_idempotency_key
  ) then
    if p_expected_cart_revision is null then
      raise exception 'cart_revision_required' using errcode = '40001';
    end if;
    select c.id, c.revision into v_cart_id, v_revision
      from orders.carts c
     where c.user_id = v_uid and c.branch_id = p_branch_id
       and c.status = 'active'
     for update;
    v_revision := coalesce(v_revision, 0);
    if v_revision <> p_expected_cart_revision then
      raise exception 'cart_revision_conflict'
        using errcode = '40001', detail = format(
          'expected_revision=%s actual_revision=%s',
          p_expected_cart_revision, v_revision);
    end if;
    if (v_cart_id is null and jsonb_array_length(p_lines) > 0)
       or (v_cart_id is not null
           and not orders.cart_lines_match(v_cart_id, p_lines)) then
      raise exception 'cart_revision_conflict'
        using errcode = '40001',
              detail = 'checkout lines do not match the quoted cart';
    end if;
  end if;
  select * into v_order from public.place_order_with_quote_unversioned(
    p_branch_id, p_lines, p_idempotency_key, p_fulfillment_type,
    p_expected_total, p_delivery_zone_id, p_coupon_code, p_note,
    p_address_id, p_subscription_run_id
  );
  select * into v_saved from orders.orders where id = v_order.order_id;
  if v_saved.payment_status = 'unpaid'
     and v_saved.payment_method_id is null then
    select pm.id into v_cash_method_id
      from public.payment_methods pm
     where lower(pm.code) = 'cash'
       and pm.is_active
       and not pm.is_online
     order by pm.sort_order, pm.created_at
     limit 1;
    if v_cash_method_id is null then
      if auth.role() <> 'service_role'
         or current_setting('app.moyasar_snapshot_finalization', true)
              is distinct from 'on' then
        raise exception 'cash on delivery is unavailable' using errcode = '55000';
      end if;
    else
      update orders.orders
         set payment_method_id = v_cash_method_id,
             updated_at = now()
       where id = v_saved.id
         and user_id = v_uid
         and payment_status = 'unpaid'
         and payment_method_id is null;
      select * into v_saved from orders.orders where id = v_saved.id;
    end if;
  end if;
  return query select
    v_order.order_id,
    v_order.order_number,
    v_order.subtotal,
    v_order.discount_total,
    v_order.delivery_fee,
    v_order.tax_total,
    v_order.grand_total,
    v_order.points_earned,
    v_order.reused_existing_order,
    coalesce(v_saved.product_discount_total, 0);
end;
$function$;

revoke all on function public.place_order_with_quote(
  uuid,jsonb,text,text,numeric,uuid,text,text,uuid,uuid,bigint
) from public, anon;
grant execute on function public.place_order_with_quote(
  uuid,jsonb,text,text,numeric,uuid,text,text,uuid,uuid,bigint
) to authenticated, service_role;

create or replace function public.place_order_with_quote(
  p_branch_id uuid,
  p_lines jsonb,
  p_idempotency_key text,
  p_fulfillment_type text,
  p_expected_total numeric,
  p_delivery_zone_id uuid,
  p_coupon_code text,
  p_note text,
  p_address_id uuid,
  p_subscription_run_id uuid,
  p_expected_cart_revision bigint,
  p_payment_method_code text
)
returns table(
  order_id uuid,
  order_number text,
  subtotal numeric,
  discount_total numeric,
  delivery_fee numeric,
  tax_total numeric,
  grand_total numeric,
  points_earned integer,
  reused_existing_order boolean,
  product_discount_total numeric
)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid uuid := auth.uid();
  v_method_id uuid;
  v_order record;
  v_saved orders.orders%rowtype;
begin
  if lower(btrim(coalesce(p_payment_method_code, ''))) <> 'cash' then
    raise exception 'offline checkout only supports cash on delivery'
      using errcode = '22023';
  end if;

  select pm.id into v_method_id
    from public.payment_methods pm
   where lower(pm.code) = 'cash'
     and pm.is_active
     and not pm.is_online
   order by pm.sort_order, pm.created_at
   limit 1;
  if v_method_id is null then
    raise exception 'cash on delivery is unavailable' using errcode = '55000';
  end if;

  select * into v_order from public.place_order_with_quote(
    p_branch_id,
    p_lines,
    p_idempotency_key,
    p_fulfillment_type,
    p_expected_total,
    p_delivery_zone_id,
    p_coupon_code,
    p_note,
    p_address_id,
    p_subscription_run_id,
    p_expected_cart_revision
  );

  select * into v_saved from orders.orders o
   where o.id = v_order.order_id and o.user_id = v_uid
   for update;
  if not found then
    raise exception 'placed order is unavailable to the customer'
      using errcode = '42501';
  end if;
  if v_saved.payment_method_id is not null
     and v_saved.payment_method_id <> v_method_id then
    raise exception 'order already has a different payment method'
      using errcode = 'PT409';
  end if;
  if v_saved.payment_status not in ('unpaid', 'paid') then
    raise exception 'order is no longer eligible for cash on delivery'
      using errcode = 'PT409';
  end if;
  if v_saved.payment_method_id is null then
    update orders.orders
       set payment_method_id = v_method_id,
           updated_at = now()
     where id = v_saved.id
       and user_id = v_uid
       and payment_method_id is null
       and payment_status in ('unpaid', 'paid');
    select * into v_saved from orders.orders o where o.id = v_saved.id;
  end if;

  return query select
    v_order.order_id,
    v_order.order_number,
    v_order.subtotal,
    v_order.discount_total,
    v_order.delivery_fee,
    v_order.tax_total,
    v_order.grand_total,
    v_order.points_earned,
    v_order.reused_existing_order,
    coalesce(v_saved.product_discount_total, 0);
end;
$function$;

revoke all on function public.place_order_with_quote(
  uuid,jsonb,text,text,numeric,uuid,text,text,uuid,uuid,bigint,text
) from public, anon;
grant execute on function public.place_order_with_quote(
  uuid,jsonb,text,text,numeric,uuid,text,text,uuid,uuid,bigint,text
) to authenticated;

create or replace function public.place_order_with_pickup_schedule(
  p_branch_id uuid,
  p_lines jsonb,
  p_idempotency_key text,
  p_expected_total numeric,
  p_delivery_zone_id uuid,
  p_coupon_code text,
  p_note text,
  p_address_id uuid,
  p_scheduled_pickup_at timestamptz,
  p_subscription_run_id uuid,
  p_expected_cart_revision bigint,
  p_payment_method_code text
)
returns table(
  order_id uuid,
  order_number text,
  subtotal numeric,
  discount_total numeric,
  delivery_fee numeric,
  tax_total numeric,
  grand_total numeric,
  points_earned integer,
  reused_existing_order boolean,
  product_discount_total numeric
)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_order record;
  v_saved orders.orders%rowtype;
begin
  select * into v_order from public.place_order_with_quote(
    p_branch_id,
    p_lines,
    p_idempotency_key,
    'pickup',
    p_expected_total,
    null,
    p_coupon_code,
    p_note,
    p_address_id,
    p_subscription_run_id,
    p_expected_cart_revision,
    p_payment_method_code
  );
  if p_scheduled_pickup_at is not null then
    update orders.orders
       set scheduled_pickup_at = p_scheduled_pickup_at
     where id = v_order.order_id
       and branch_id = p_branch_id
       and user_id = auth.uid()
       and fulfillment_type = 'pickup';
  end if;
  select * into v_saved from orders.orders where id = v_order.order_id;
  return query select
    v_saved.id,
    v_saved.order_number,
    v_saved.subtotal,
    v_saved.discount_total,
    v_saved.delivery_fee,
    v_saved.tax_total,
    v_saved.grand_total,
    v_saved.loyalty_points_earned,
    v_order.reused_existing_order,
    coalesce(v_saved.product_discount_total, 0);
end;
$function$;

revoke all on function public.place_order_with_pickup_schedule(
  uuid,jsonb,text,numeric,uuid,text,text,uuid,timestamptz,uuid,bigint,text
) from public, anon;
grant execute on function public.place_order_with_pickup_schedule(
  uuid,jsonb,text,numeric,uuid,text,text,uuid,timestamptz,uuid,bigint,text
) to authenticated;

notify pgrst, 'reload schema';
commit;
