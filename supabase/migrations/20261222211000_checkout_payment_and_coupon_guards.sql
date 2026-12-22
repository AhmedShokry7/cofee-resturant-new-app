-- Hold limited coupon capacity with the existing durable payment intent.
-- Failed/refunded attempts release capacity. Finalization swaps a hold for
-- the actual redemption in the same transaction, under the same coupon lock.
begin;
create index if not exists ix_checkout_unsettled_coupon
  on public.moyasar_checkout_intents ((checkout_snapshot->>'coupon_id'),user_id)
  where status in ('pending','captured','refunding');

create function marketing.require_coupon_capacity(
  p_code text, p_user uuid, p_finalizing_key text
) returns void language plpgsql security definer set search_path = ''
as $fn$
declare
  c marketing.coupons%rowtype;
  held bigint;
  mine bigint;
begin
  if nullif(btrim(p_code),'') is null then return; end if;
  select * into c from marketing.coupons
   where code = upper(btrim(p_code)) for update;
  if not found then raise exception 'invalid coupon' using errcode='23514'; end if;
  select count(*),count(*) filter (where h.user_id=p_user) into held,mine
    from public.moyasar_checkout_intents h
   where h.status in ('pending','captured','refunding')
     and h.checkout_snapshot->>'coupon_id'=c.id::text
     and not (p_finalizing_key is not null and h.user_id=p_user
              and h.checkout_key=p_finalizing_key and h.status='captured');
  if held > 0 and (
     (c.usage_limit is not null and held + (select count(*) from marketing.coupon_redemptions
       where coupon_id=c.id) >= c.usage_limit)
     or (c.per_user_limit is not null and mine + (select count(*) from marketing.coupon_redemptions
       where coupon_id=c.id and user_id=p_user) >= c.per_user_limit)
  ) then
    raise exception 'coupon capacity reserved' using errcode='PT409';
  end if;
end;
$fn$;
revoke all on function marketing.require_coupon_capacity(text,uuid,text)
  from public,anon,authenticated,service_role;

-- Apply bounded, drift-checked changes to the installed wrappers. Keep the
-- current signature, grants, tax logic and immutable snapshot projection.
do $migration$
declare
  src text;
  anchor text;
begin
  src := replace(pg_get_functiondef(
    'public.reserve_moyasar_checkout_intent(uuid,uuid,text,jsonb,numeric,text)'::regprocedure),chr(13),'');
  anchor := 'checkout_key = p_checkout_key' || chr(10) || '       or (';
  if position(anchor in src)=0 then raise exception 'unexpected reservation lookup'; end if;
  src := replace(src,anchor,$body$checkout_key = p_checkout_key
       or (status in ('pending','captured','refunding')
           and checkout_snapshot->>'cart_id' = v_cart_id::text)
       or ($body$);
  anchor := $body$and orders.cart_lines_match(v_cart_id, p_checkout_payload->'lines')$body$;
  if position(anchor in src)=0 then raise exception 'unexpected checkout matching'; end if;
  src := replace(src,anchor,anchor || $body$
        and v_existing.checkout_snapshot->>'cart_id' = v_cart_id::text
        and orders.cart_lines_match(v_cart_id, v_existing.checkout_snapshot->'cart_lines')$body$);
  anchor := 'select * into v_quote from public.quote_checkout(';
  if position(anchor in src)=0 then raise exception 'unexpected checkout pricing'; end if;
  src := replace(src,anchor,$body$if exists (
    select 1 from orders.orders where user_id=p_user_id and idempotency_key=p_checkout_key
  ) then raise exception 'checkout key already used' using errcode='PT409'; end if;
  v_coupon := nullif(upper(btrim(v_coupon)),'');
  perform marketing.require_coupon_capacity(v_coupon,p_user_id,null);
  $body$ || anchor);
  execute src;

  src := pg_get_functiondef('orders.place_order_impl(uuid,text,text,uuid,text,text,uuid)'::regprocedure);
  anchor := $body$if nullif(btrim(coalesce(p_coupon_code, '')), '') is not null then$body$;
  if position(anchor in src)=0 then raise exception 'unexpected order coupon lock'; end if;
  src := replace(src,anchor,$body$if current_setting('app.moyasar_snapshot_finalization',true) is distinct from 'on'
     and exists (select 1 from public.moyasar_checkout_intents i
       where i.user_id=auth.uid() and i.status in ('pending','captured','refunding')
         and (i.checkout_snapshot->>'cart_id'=p_cart_id::text or i.checkout_key=p_idempotency_key)) then
    raise exception 'checkout_payment_pending' using errcode='PT409';
  end if;
  perform marketing.require_coupon_capacity(p_coupon_code,auth.uid(),
    case when current_setting('app.moyasar_snapshot_finalization',true)='on'
         then p_idempotency_key end);
  $body$ || anchor);
  execute src;

  src := pg_get_functiondef('public.finalize_moyasar_checkout(uuid,uuid)'::regprocedure);
  anchor := 'select * into v_intent from public.moyasar_checkout_intents';
  if position(anchor in src)=0 then raise exception 'unexpected intent lock'; end if;
  -- Match reservation's cart-before-intent lock order.
  src := replace(src,anchor,$body$perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(v_user_id::text || ':cart',0));
  $body$ || anchor);
  anchor := $body$v_saved_lines := coalesce(v_saved_lines, '[]'::jsonb);$body$;
  if position(anchor in src)=0 then raise exception 'unexpected cart restore'; end if;
  src := replace(src,anchor,anchor || $body$
    -- A webhook can finish while the app is closed. Never restore the paid
    -- cart as a new purchase. Keep a newer cart, even at the same revision.
    if exists (select 1 from orders.carts c
       where c.id=(v_snapshot->>'cart_id')::uuid and c.user_id=v_user_id
         and c.status='active' and orders.cart_lines_match(c.id,v_snapshot->'cart_lines')) then
      v_saved_lines := '[]'::jsonb;
    end if;$body$);
  anchor := $body$'payment_status', v_saved.payment_status$body$;
  if position(anchor in src)=0 then raise exception 'unexpected finalizer output'; end if;
  src := replace(src,anchor,anchor || $body$,
    'currency_code', v_saved.currency_code,
    'cart_reconciled', true$body$);
  execute src;

  src := pg_get_functiondef(
    'public.reserve_moyasar_target_attempt(uuid,uuid,uuid,uuid,numeric,text)'::regprocedure);
  anchor := 'select * into v_existing from payments.payment_transactions';
  if position(anchor in src)=0 then raise exception 'unexpected target reservation'; end if;
  src := replace(src,anchor,$body$if p_order_id is not null then
    if not exists (select 1 from orders.orders o where o.id=p_order_id
        and o.grand_total=p_amount and o.currency_code=p_currency_code
        and o.status <> 'cancelled' and o.refund_status='none'
        and o.payment_status in ('unpaid','pending','failed'))
       or exists (select 1 from payments.payment_transactions t where t.order_id=p_order_id
         and t.provider is distinct from 'moyasar' and t.status in ('captured','pending','authorized')) then
      raise exception 'order not payable at this price' using errcode='23514';
    end if;
  else
    perform 1 from subscriptions.subscriptions s join subscriptions.plans p on p.id=s.plan_id
     where s.id=p_subscription_id and p.price=p_amount and p.currency_code=p_currency_code
       and p.is_active for share of p;
    if not found then raise exception 'plan not payable at this price' using errcode='23514'; end if;
  end if;
  $body$ || anchor);
  execute src;
end;
$migration$;
notify pgrst, 'reload schema';
commit;
