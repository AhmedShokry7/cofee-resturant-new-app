-- Exact seven-function pre-change backup. Function definitions only.
begin;
do $recovery_guard$
declare target record;
begin
 for target in select * from (values ('public.validate_coupon_for_cart(uuid,text,jsonb,bigint)','5f8ce3205d207115cc85bb55a0627f7a','bf28910d3240fea304bcb63af04184d6'),('public.quote_checkout_legacy(uuid,jsonb,text,uuid,text,uuid)','f979ef9d7947161d0bfa8aee389acb8a','17157b09b7ecee866ccb2c29bccc493b'),('public.quote_checkout(uuid,jsonb,text,uuid,text,uuid)','6293533601218edf531e5d0f6e4f2abc','e04fddc3cee0035730b6b4eaa3fd5d46'),('public.quote_checkout(uuid,jsonb,text,uuid,text,uuid,bigint)','dcaafe2443e77816f36227d94b92e6a9','00b40d7cbb006647f69e2fb1fd4eebba'),('public.place_order_with_quote(uuid,jsonb,text,text,numeric,uuid,text,text,uuid,uuid)','da501bfc00ca6aa4f78f77fa04c8feb6','29cf1ba6b41a9e97da02825529971344'),('public.place_order_with_quote(uuid,jsonb,text,text,numeric,uuid,text,text,uuid,uuid,bigint)','11aa2673dcfd8a8bb7884b09e0df7c86','c144812680f28e7c9ec05b38a811e223'),('public.place_order_with_quote_unversioned(uuid,jsonb,text,text,numeric,uuid,text,text,uuid,uuid)','9ae29f2ac87589f4f2a0eeca06f0a55d','ff6ba20d396f1540df811930530a4f9f')) t(signature,original_hash,forward_hash) loop
  if md5(replace(pg_get_functiondef(target.signature::regprocedure),chr(13),''))
     not in (target.original_hash,target.forward_hash) then
   raise exception 'Function changed after this recovery snapshot: %',target.signature;
  end if;
 end loop;
end;
$recovery_guard$;
CREATE OR REPLACE FUNCTION public.validate_coupon_for_cart(p_branch_id uuid, p_code text, p_lines jsonb, p_expected_cart_revision bigint)
 RETURNS TABLE(coupon_id uuid, code text, discount numeric, message text, cart_subtotal numeric, reason_code text, cart_revision bigint)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_uid uuid := auth.uid();
  v_cart_id uuid;
  v_revision bigint;
  v_subtotal numeric;
  v_result record;
begin
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  if p_expected_cart_revision is null then
    raise exception 'cart_revision_required' using errcode = '40001';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(v_uid::text || ':cart', 0));
  select c.id, c.revision into v_cart_id, v_revision
    from orders.carts c where c.user_id = v_uid
      and c.branch_id = p_branch_id and c.status = 'active' for update;
  v_revision := coalesce(v_revision, 0);
  if v_revision <> p_expected_cart_revision
     or (v_cart_id is null and jsonb_array_length(p_lines) > 0)
     or (v_cart_id is not null
         and not orders.cart_lines_match(v_cart_id, p_lines)) then
    raise exception 'cart_revision_conflict'
      using errcode = '40001', detail = format(
        'expected_revision=%s actual_revision=%s',
        p_expected_cart_revision, v_revision);
  end if;
  if v_cart_id is not null then
    perform orders.reprice_cart(v_cart_id,true);
    if not exists (select 1 from orders.carts c
        where c.id=v_cart_id and c.revision=v_revision) then
      raise exception 'cart_revision_conflict' using errcode='40001',
        detail='catalogue prices changed; refresh checkout';
    end if;
  end if;
  select coalesce(round(sum(ci.line_total), 2), 0)
    into v_subtotal
    from orders.cart_items ci where ci.cart_id = v_cart_id;
  perform public.enforce_customer_rate_limit('coupon_validation', 1);
  select * into v_result from marketing.validate_coupon(
    p_code, v_subtotal, p_branch_id
  );
  return query select v_result.coupon_id, v_result.code, v_result.discount,
    v_result.message, v_subtotal, v_result.reason_code,
    coalesce(v_revision, 0);
end;
$function$
;

CREATE OR REPLACE FUNCTION public.quote_checkout_legacy(p_branch_id uuid, p_lines jsonb, p_fulfillment_type text, p_delivery_zone_id uuid DEFAULT NULL::uuid, p_coupon_code text DEFAULT NULL::text, p_address_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(subtotal numeric, discount_total numeric, delivery_fee numeric, tax_total numeric, grand_total numeric, currency_code text, product_discount_total numeric)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_uid uuid := auth.uid();
  v_cart uuid;
  v_subtotal numeric := 0;
  v_discount numeric := 0;
  v_fee numeric := 0;
  v_tax numeric := 0;
  v_total numeric := 0;
  v_rate numeric := 0;
  v_tax_included boolean := false;
  v_currency text;
  v_coupon_reason text;
  v_product_discount numeric := 0;
  v_zone core.delivery_zones%rowtype;
  v_address identity.customer_addresses%rowtype;
begin
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  if p_fulfillment_type not in ('pickup', 'delivery') then
    raise exception 'invalid fulfillment type' using errcode = '22023';
  end if;


  perform pg_advisory_xact_lock(hashtextextended(v_uid::text || ':cart', 0));
  select c.id into v_cart from orders.carts c
   where c.user_id = v_uid and c.branch_id = p_branch_id
     and c.status = 'active' for update;
  if v_cart is null then
    v_cart := orders.replace_customer_cart(p_branch_id, p_lines);
  elsif not orders.cart_lines_match(v_cart, p_lines) then
    raise exception 'cart_revision_conflict' using errcode = '40001',
      detail = 'refresh the cart before requesting checkout pricing';
  end if;
  perform orders.reprice_cart(v_cart, true);
  select coalesce(round(sum(ci.line_total), 2), 0)
    into v_subtotal from orders.cart_items ci where ci.cart_id = v_cart;

  v_product_discount := orders.cart_product_discount(v_cart);

  if p_fulfillment_type = 'delivery' then
    if p_delivery_zone_id is null or p_address_id is null then
      raise exception 'delivery zone and address required' using errcode = '23514';
    end if;
    select dz.* into v_zone
      from core.delivery_zones dz
      join core.delivery_zone_branches dzb on dzb.zone_id = dz.id
     where dz.id = p_delivery_zone_id and dzb.branch_id = p_branch_id
       and dz.is_active;
    if not found then
      raise exception 'delivery zone unavailable' using errcode = '23514';
    end if;
    select a.* into v_address from identity.customer_addresses a
     where a.id = p_address_id and a.user_id = v_uid and a.archived_at is null;
    if not found then
      raise exception 'delivery address not found' using errcode = '23514';
    end if;
    if not core.zone_covers_point(
      p_delivery_zone_id, v_address.latitude, v_address.longitude
    ) then
      raise exception 'delivery address outside selected zone' using errcode = '23514';
    end if;
    if v_subtotal < v_zone.min_order_amount then
      raise exception 'order total below delivery minimum' using errcode = '23514';
    end if;
    v_fee := core.delivery_zone_fee(
      p_delivery_zone_id, p_branch_id, v_address.latitude,
      v_address.longitude, v_subtotal
    );
  end if;

  if nullif(btrim(coalesce(p_coupon_code, '')), '') is not null then
    select v.discount, v.reason_code into v_discount, v_coupon_reason
      from marketing.validate_coupon(
        p_coupon_code, v_subtotal, p_branch_id
      ) v;
    if v_coupon_reason is distinct from 'applied'
       or coalesce(v_discount, 0) <= 0 then
      raise exception 'coupon cannot be applied: %',
        coalesce(v_coupon_reason, 'not_applicable') using errcode = '23514';
    end if;
    v_discount := least(v_discount, v_subtotal);
  end if;

  select b.currency_code, b.tax_rate, b.tax_included
    into v_currency, v_rate, v_tax_included from core.brands b limit 1;
  if not coalesce(v_tax_included, false) then
    v_tax := round((v_subtotal - v_discount) * coalesce(v_rate, 0) / 100, 2);
  end if;
  v_total := round(v_subtotal - v_discount + v_fee + v_tax, 2);
  return query
    select v_subtotal, v_discount, v_fee, v_tax, v_total, v_currency,
           v_product_discount;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.quote_checkout(p_branch_id uuid, p_lines jsonb, p_fulfillment_type text, p_delivery_zone_id uuid DEFAULT NULL::uuid, p_coupon_code text DEFAULT NULL::text, p_address_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(subtotal numeric, discount_total numeric, delivery_fee numeric, tax_total numeric, grand_total numeric, currency_code text, product_discount_total numeric)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_uid uuid := auth.uid();
  v_cart_id uuid;
  v_quote record;
begin
  perform identity.require_customer_verification('online_payment');
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(v_uid::text || ':cart', 0));
  select c.id into v_cart_id from orders.carts c
   where c.user_id = v_uid and c.branch_id = p_branch_id
     and c.status = 'active' for update;
  if v_cart_id is not null and not orders.cart_lines_match(v_cart_id, p_lines) then
    raise exception 'cart_revision_required'
      using errcode = '40001',
            detail = 'refresh the cart before requesting checkout pricing';
  end if;
  select * into v_quote from public.quote_checkout_unversioned(
    p_branch_id, p_lines, p_fulfillment_type, p_delivery_zone_id,
    p_coupon_code, p_address_id
  );
  return query select v_quote.subtotal, v_quote.discount_total,
    v_quote.delivery_fee, v_quote.tax_total, v_quote.grand_total,
    v_quote.currency_code, v_quote.product_discount_total;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.quote_checkout(p_branch_id uuid, p_lines jsonb, p_fulfillment_type text, p_delivery_zone_id uuid, p_coupon_code text, p_address_id uuid, p_expected_cart_revision bigint)
 RETURNS TABLE(subtotal numeric, discount_total numeric, delivery_fee numeric, tax_total numeric, grand_total numeric, currency_code text, product_discount_total numeric, cart_revision bigint)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_uid uuid := auth.uid();
  v_cart_id uuid;
  v_revision bigint;
  v_quote record;
begin
  perform identity.require_customer_verification('online_payment');
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  if p_expected_cart_revision is null then
    raise exception 'cart_revision_required' using errcode = '40001';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(v_uid::text || ':cart', 0));
  select c.id, c.revision into v_cart_id, v_revision
    from orders.carts c where c.user_id = v_uid
      and c.branch_id = p_branch_id and c.status = 'active' for update;
  v_revision := coalesce(v_revision, 0);
  if v_revision <> p_expected_cart_revision then
    raise sqlstate 'PGRST' using
      message = json_build_object('code','40001','message','cart_revision_conflict',
        'details',format(
        'expected_revision=%s actual_revision=%s',
        p_expected_cart_revision, v_revision),'hint',null)::text,
      detail = '{"status":409,"headers":{}}';
  end if;
  select * into v_quote from public.quote_checkout_unversioned(
    p_branch_id, p_lines, p_fulfillment_type, p_delivery_zone_id,
    p_coupon_code, p_address_id
  );
  select c.revision into v_revision from orders.carts c where c.id = v_cart_id;
  if v_revision is null then
    select c.revision into v_revision from orders.carts c
     where c.user_id = v_uid and c.branch_id = p_branch_id
       and c.status = 'active';
  end if;
  return query select v_quote.subtotal, v_quote.discount_total,
    v_quote.delivery_fee, v_quote.tax_total, v_quote.grand_total,
    v_quote.currency_code, v_quote.product_discount_total, v_revision;
end;
$function$
;

CREATE OR REPLACE FUNCTION public.place_order_with_quote(p_branch_id uuid, p_lines jsonb, p_idempotency_key text, p_fulfillment_type text, p_expected_total numeric, p_delivery_zone_id uuid DEFAULT NULL::uuid, p_coupon_code text DEFAULT NULL::text, p_note text DEFAULT NULL::text, p_address_id uuid DEFAULT NULL::uuid, p_subscription_run_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(order_id uuid, order_number text, subtotal numeric, discount_total numeric, delivery_fee numeric, tax_total numeric, grand_total numeric, points_earned integer, reused_existing_order boolean, product_discount_total numeric)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_uid uuid := auth.uid();
  v_cart_id uuid;
begin
  perform identity.require_customer_verification(CASE WHEN auth.role() = 'service_role' AND current_setting('app.moyasar_snapshot_finalization', true) = 'on' THEN 'online_payment' ELSE 'cash_on_delivery' END);
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(v_uid::text || ':cart', 0));
  if not exists (select 1 from orders.orders o
    where o.user_id = v_uid and o.idempotency_key = p_idempotency_key) then
    select c.id into v_cart_id from orders.carts c
     where c.user_id = v_uid and c.branch_id = p_branch_id
       and c.status = 'active' for update;
    if v_cart_id is not null
       and not orders.cart_lines_match(v_cart_id, p_lines) then
      raise exception 'cart_revision_required'
        using errcode = '40001',
              detail = 'refresh the cart before placing the order';
    end if;
  end if;
  return query select * from public.place_order_with_quote_unversioned(
    p_branch_id, p_lines, p_idempotency_key, p_fulfillment_type,
    p_expected_total, p_delivery_zone_id, p_coupon_code, p_note,
    p_address_id, p_subscription_run_id
  );
end;
$function$
;

CREATE OR REPLACE FUNCTION public.place_order_with_quote(p_branch_id uuid, p_lines jsonb, p_idempotency_key text, p_fulfillment_type text, p_expected_total numeric, p_delivery_zone_id uuid, p_coupon_code text, p_note text, p_address_id uuid, p_subscription_run_id uuid, p_expected_cart_revision bigint)
 RETURNS TABLE(order_id uuid, order_number text, subtotal numeric, discount_total numeric, delivery_fee numeric, tax_total numeric, grand_total numeric, points_earned integer, reused_existing_order boolean, product_discount_total numeric)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
$function$
;

CREATE OR REPLACE FUNCTION public.place_order_with_quote_unversioned(p_branch_id uuid, p_lines jsonb, p_idempotency_key text, p_fulfillment_type text, p_expected_total numeric, p_delivery_zone_id uuid DEFAULT NULL::uuid, p_coupon_code text DEFAULT NULL::text, p_note text DEFAULT NULL::text, p_address_id uuid DEFAULT NULL::uuid, p_subscription_run_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(order_id uuid, order_number text, subtotal numeric, discount_total numeric, delivery_fee numeric, tax_total numeric, grand_total numeric, points_earned integer, reused_existing_order boolean)
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare v_order record; v_run record; v_item_count integer;
begin
  if p_expected_total is null then raise exception 'checkout quote required' using errcode = '22023'; end if;
  if p_subscription_run_id is not null then
    select * into v_run from subscriptions.lock_customer_product_subscription_run(p_subscription_run_id);
    if v_run.branch_id <> p_branch_id or v_run.fulfillment_type <> p_fulfillment_type
       or (v_run.fulfillment_type = 'delivery' and v_run.delivery_address_id is distinct from p_address_id) then
      raise exception 'subscription checkout settings changed' using errcode = '22023';
    end if;
    select count(*) into v_item_count from subscriptions.customer_product_subscription_items i where i.subscription_id = v_run.subscription_id;
    if coalesce(jsonb_typeof(p_lines), '') <> 'array' or jsonb_array_length(p_lines) <> v_item_count or exists (
      select 1 from subscriptions.customer_product_subscription_items i
       where i.subscription_id = v_run.subscription_id and not exists (
         select 1 from jsonb_array_elements(p_lines) line
          where line->>'product_id' = i.product_id::text and coalesce((line->>'quantity')::integer, 0) = i.quantity
       )
    ) then raise exception 'checkout items do not match the scheduled subscription' using errcode = '22023'; end if;
  end if;
  select * into v_order from public.place_order_with_lines(p_branch_id, p_lines, p_idempotency_key, p_fulfillment_type, p_delivery_zone_id, p_coupon_code, p_note, p_address_id);
  if abs(v_order.grand_total - p_expected_total) > 0.005 then raise exception 'checkout total changed; refresh quote' using errcode = '40001'; end if;
  if p_subscription_run_id is not null then perform subscriptions.complete_customer_product_subscription_run(p_subscription_run_id, v_order.order_id); end if;
  return query select v_order.order_id, v_order.order_number, v_order.subtotal, v_order.discount_total, v_order.delivery_fee, v_order.tax_total, v_order.grand_total, v_order.points_earned, v_order.reused_existing_order;
end;
$function$
;

commit;


