-- Store the authoritative checkout captured before the provider is contacted.
-- Legacy intents deliberately remain without a snapshot and require review.
begin;

alter table public.moyasar_checkout_intents
  add column if not exists checkout_snapshot jsonb,
  add column if not exists checkout_snapshot_version integer,
  add column if not exists checkout_snapshot_sha256 text;

alter table public.moyasar_checkout_intents
  add constraint moyasar_checkout_snapshot_shape check (
    (checkout_snapshot is null and checkout_snapshot_version is null
      and checkout_snapshot_sha256 is null)
    or
    (jsonb_typeof(checkout_snapshot) = 'object'
      and checkout_snapshot_version is not null
      and checkout_snapshot_version = 1
      and checkout_snapshot_sha256 is not null
      and checkout_snapshot_sha256 ~ '^[0-9a-f]{64}$')
  );

create or replace function public.guard_moyasar_checkout_snapshot_immutable()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if tg_op = 'DELETE' then
    return old;
  end if;
  if tg_op = 'INSERT' then
    if new.checkout_snapshot is not null and (
         new.checkout_snapshot_version <> 1
      or new.checkout_snapshot->>'payment_id' is distinct from new.payment_id::text
      or new.checkout_snapshot->>'customer_id' is distinct from new.user_id::text
      or (new.checkout_snapshot->>'amount')::numeric is distinct from new.amount
      or upper(new.checkout_snapshot->>'currency_code') is distinct from upper(new.currency_code)
      or new.checkout_snapshot_sha256 is distinct from encode(
           extensions.digest(convert_to(new.checkout_snapshot::text,'UTF8'),'sha256'),
           'hex')
    ) then
      raise exception 'invalid Moyasar checkout snapshot binding'
        using errcode = '23514';
    end if;
    return new;
  end if;
  if old.checkout_snapshot is not null and (
       new.checkout_snapshot is distinct from old.checkout_snapshot
    or new.checkout_snapshot_version is distinct from old.checkout_snapshot_version
    or new.checkout_snapshot_sha256 is distinct from old.checkout_snapshot_sha256
  ) then
    raise exception 'Moyasar checkout snapshot is immutable'
      using errcode = '55000';
  end if;
  if old.checkout_snapshot is null and new.checkout_snapshot is not null then
    raise exception 'Moyasar checkout snapshot must be created at reservation'
      using errcode = '55000';
  end if;
  return new;
end;
$fn$;
revoke all on function public.guard_moyasar_checkout_snapshot_immutable()
  from public, anon, authenticated, service_role;
drop trigger if exists tr_moyasar_checkout_snapshot_immutable
  on public.moyasar_checkout_intents;
create trigger tr_moyasar_checkout_snapshot_immutable
  before insert or update or delete on public.moyasar_checkout_intents
  for each row execute function public.guard_moyasar_checkout_snapshot_immutable();

-- Reservation rechecks the current cart revision and recalculates the quote
-- under the same transaction that binds the immutable server-owned snapshot
-- to the Moyasar given_id. Client-provided prices and line descriptions are
-- never copied into the snapshot.
create or replace function public.reserve_moyasar_checkout_intent(
  p_user_id uuid, p_payment_id uuid, p_checkout_key text,
  p_checkout_payload jsonb, p_amount numeric, p_currency_code text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_revision bigint;
  v_existing public.moyasar_checkout_intents%rowtype;
  v_cart_id uuid;
  v_server_lines jsonb;
  v_quote record;
  v_tax record;
  v_tax_config core.brands%rowtype;
  v_snapshot jsonb;
  v_sha256 text;
  v_branch uuid;
  v_fulfillment text;
  v_zone uuid;
  v_address uuid;
  v_coupon text;
begin
  if auth.role() <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;
  if p_user_id is null or p_payment_id is null or
     nullif(btrim(p_checkout_key),'') is null or
     nullif(btrim(p_checkout_payload->>'idempotency_key'),'') is distinct from p_checkout_key or
     p_amount is null or p_amount <= 0 or
     p_currency_code !~ '^[A-Z]{3}$' or
     jsonb_typeof(p_checkout_payload) <> 'object' then
    raise exception 'invalid Moyasar checkout attempt' using errcode = '22023';
  end if;
  v_revision := nullif(p_checkout_payload->>'cart_revision','')::bigint;
  v_branch := nullif(p_checkout_payload->>'branch_id','')::uuid;
  v_fulfillment := p_checkout_payload->>'fulfillment_type';
  v_zone := nullif(p_checkout_payload->>'delivery_zone_id','')::uuid;
  v_address := nullif(p_checkout_payload->>'address_id','')::uuid;
  v_coupon := nullif(p_checkout_payload->>'coupon_code','');
  if v_revision is null or v_revision < 0 or v_branch is null or
     v_fulfillment not in ('pickup','delivery') then
    raise exception 'checkout revision, branch or fulfillment is invalid'
      using errcode = '22023';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('moyasar-checkout:' || p_user_id::text, 0)
  );
  select * into v_existing from public.moyasar_checkout_intents
   where user_id = p_user_id
     and status in ('pending','captured','refunding','finalized')
     and (checkout_key = p_checkout_key or
          nullif(checkout_payload->>'cart_revision','')::bigint = v_revision)
   order by created_at asc limit 1 for update;
  if found then
    return jsonb_build_object(
      'payment_id',v_existing.payment_id,'status',v_existing.status,
      'checkout_key',v_existing.checkout_key,'amount',v_existing.amount,
      'currency_code',v_existing.currency_code,'order_id',v_existing.order_id,
      'reused',true,'same_checkout',v_existing.checkout_key = p_checkout_key
        and v_existing.amount = p_amount
        and v_existing.checkout_snapshot is not null
        and upper(v_existing.currency_code) = upper(p_currency_code)
        and v_existing.checkout_snapshot->>'branch_id' = v_branch::text
        and v_existing.checkout_snapshot->>'fulfillment_type' = v_fulfillment
        and v_existing.checkout_snapshot->>'delivery_zone_id' is not distinct from v_zone::text
        and v_existing.checkout_snapshot->>'address_id' is not distinct from v_address::text
        and v_existing.checkout_snapshot->>'coupon_code' is not distinct from v_coupon
        and v_existing.checkout_snapshot->>'payment_method_code' =
            p_checkout_payload->>'payment_method_code'
        and v_existing.checkout_snapshot->>'cart_revision' = v_revision::text
        and (v_existing.checkout_snapshot->>'scheduled_pickup_at')::timestamptz
            is not distinct from nullif(p_checkout_payload->>'scheduled_pickup_at','')::timestamptz
        and (v_existing.checkout_snapshot->>'subscription_run_id')::uuid
            is not distinct from nullif(p_checkout_payload->>'subscription_run_id','')::uuid
    );
  end if;

  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(p_user_id::text || ':cart', 0)
  );
  perform set_config('request.jwt.claim.sub', p_user_id::text, true);
  select c.id, c.revision into v_cart_id, v_revision
    from orders.carts c
   where c.user_id = p_user_id and c.branch_id = v_branch
     and c.status = 'active'
   for update;
  v_revision := coalesce(v_revision, 0);
  if v_revision <> nullif(p_checkout_payload->>'cart_revision','')::bigint then
    raise exception 'cart_revision_conflict'
      using errcode = '40001', detail = format(
        'expected_revision=%s actual_revision=%s',
        p_checkout_payload->>'cart_revision', v_revision);
  end if;
  if v_cart_id is null then
    raise exception 'checkout cart not found' using errcode = 'P0002';
  end if;

  select coalesce(jsonb_agg(jsonb_build_object(
      'product_id', ci.product_id,
      'quantity', ci.quantity,
      'note', ci.note,
      'unit_price', ci.unit_price,
      'line_total', ci.line_total,
      'option_value_ids', coalesce((
        select jsonb_agg(cio.option_value_id order by cio.option_value_id)
          from orders.cart_item_options cio where cio.cart_item_id = ci.id
      ), '[]'::jsonb),
      'bundle_id', ci.bundle_id
    ) order by ci.created_at, ci.id), '[]'::jsonb)
    into v_server_lines
    from orders.cart_items ci where ci.cart_id = v_cart_id;
  if jsonb_array_length(v_server_lines) = 0 or
     not orders.cart_lines_match(v_cart_id, p_checkout_payload->'lines') then
    raise exception 'cart_revision_conflict'
      using errcode = '40001', detail = 'checkout lines changed';
  end if;

  select * into v_quote from public.quote_checkout(
    v_branch, v_server_lines, v_fulfillment, v_zone, v_coupon, v_address,
    nullif(p_checkout_payload->>'cart_revision','')::bigint
  );
  if v_quote.grand_total is distinct from p_amount or
     upper(v_quote.currency_code) is distinct from upper(p_currency_code) then
    raise exception 'checkout_quote_mismatch'
      using errcode = '23514';
  end if;
  select * into v_tax_config from core.brands b order by b.created_at limit 1;
  if not found then
    raise exception 'checkout tax configuration is unavailable' using errcode = '55000';
  end if;
  select * into v_tax from orders.calculate_vat_amounts(
    v_quote.subtotal, v_quote.discount_total, v_quote.delivery_fee,
    v_tax_config.tax_rate, v_tax_config.tax_included,
    v_tax_config.delivery_fee_taxable
  );

  select jsonb_build_object(
    'version', 1,
    'payment_id', p_payment_id,
    'customer_id', p_user_id,
    'customer', (select jsonb_build_object(
      'id', p.id, 'full_name', p.full_name, 'email', p.email, 'phone', p.phone)
      from identity.profiles p where p.id = p_user_id),
    'branch_id', v_branch,
    'branch', (select jsonb_build_object(
      'id', b.id, 'brand_id', b.brand_id, 'code', b.code,
      'name_ar', b.name_ar, 'name_en', b.name_en, 'address', b.address,
      'latitude', b.latitude, 'longitude', b.longitude, 'phone', b.phone)
      from core.branches b where b.id = v_branch),
    'cart_id', v_cart_id,
    'cart_revision', v_revision,
    'checkout_key', p_checkout_key,
    'fulfillment_type', v_fulfillment,
    'delivery_zone_id', v_zone,
    'address_id', v_address,
    'delivery_address', case when v_address is null then null else (
      select jsonb_build_object('id', a.id, 'label', a.label,
        'details', a.details, 'latitude', a.latitude, 'longitude', a.longitude)
        from identity.customer_addresses a
       where a.id = v_address and a.user_id = p_user_id and a.archived_at is null
    ) end,
    'coupon_code', v_coupon,
    'coupon_id', (select c.id from marketing.coupons c
      where c.code = upper(v_coupon) limit 1),
    'coupon', (select jsonb_build_object(
      'id', c.id, 'code', c.code, 'title_ar', c.title_ar,
      'title_en', c.title_en, 'discount_type', c.discount_type,
      'discount_value', c.discount_value, 'max_discount', c.max_discount,
      'min_order_amount', c.min_order_amount)
      from marketing.coupons c where c.code = upper(v_coupon)),
    'delivery_zone', (select jsonb_build_object(
      'id', z.id, 'name_ar', z.name_ar, 'name_en', z.name_en,
      'min_order_amount', z.min_order_amount)
      from core.delivery_zones z where z.id = v_zone),
    'scheduled_pickup_at', nullif(p_checkout_payload->>'scheduled_pickup_at','')::timestamptz,
    'subscription_run_id', nullif(p_checkout_payload->>'subscription_run_id','')::uuid,
    'payment_method_code', p_checkout_payload->>'payment_method_code',
    'currency_code', upper(v_quote.currency_code),
    'amount', v_quote.grand_total,
    'subtotal', v_quote.subtotal,
    'discount_total', v_quote.discount_total,
    'product_discount_total', v_quote.product_discount_total,
    'delivery_fee', v_quote.delivery_fee,
    -- quote_checkout exposes VAT in tax_total; the persisted order separately
    -- stores tax_total (added tax) and vat_amount (VAT included or added).
    'tax_total', v_tax.tax_total,
    'taxable_base', v_tax.taxable_base,
    'vat_amount', v_tax.vat_amount,
    'cart_lines', v_server_lines,
    'lines', coalesce((
      select jsonb_agg(jsonb_build_object(
        'cart_item_id', ci.id,
        'product_id', ci.product_id,
        'product_name_ar', p.name_ar,
        'product_name_en', p.name_en,
        'product_description_ar', p.description_ar,
        'product_description_en', p.description_en,
        'sku', p.sku,
        'image_url', p.image_url,
        'quantity', ci.quantity,
        'note', ci.note,
        'unit_price', ci.unit_price,
        'line_total', ci.line_total,
        'bundle_id', ci.bundle_id,
        'bundle_name_ar', b.name_ar,
        'bundle_name_en', b.name_en,
        'bundle_price', b.bundle_price,
        'options', coalesce((
          select jsonb_agg(jsonb_build_object(
            'option_value_id', cio.option_value_id,
            'name_ar', cio.option_name_ar,
            'name_en', cio.option_name_en,
            'price_delta', cio.price_delta
          ) order by cio.option_value_id)
            from orders.cart_item_options cio
           where cio.cart_item_id = ci.id
        ), '[]'::jsonb)
      ) order by ci.created_at, ci.id)
        from orders.cart_items ci
        join catalog.products p on p.id = ci.product_id
        left join catalog.bundles b on b.id = ci.bundle_id
       where ci.cart_id = v_cart_id
    ), '[]'::jsonb),
    'pricing_context', jsonb_build_object(
      'quoted_at', now(),
      'tax_configuration', jsonb_build_object(
        'tax_rate', v_tax_config.tax_rate,
        'tax_included', v_tax_config.tax_included,
        'tax_registration_status', v_tax_config.tax_registration_status,
        'tax_configuration_version', v_tax_config.tax_configuration_version,
        'delivery_fee_taxable', v_tax_config.delivery_fee_taxable)
    )
  ) into v_snapshot;

  if v_address is not null and v_snapshot->'delivery_address' is null then
    raise exception 'delivery address not available for checkout'
      using errcode = '23514';
  end if;
  v_sha256 := encode(extensions.digest(convert_to(v_snapshot::text,'UTF8'),'sha256'),'hex');
  insert into public.moyasar_checkout_intents (
    payment_id,user_id,checkout_payload,checkout_snapshot,
    checkout_snapshot_version,checkout_snapshot_sha256,checkout_key,
    amount,currency_code,status
  ) values (
    p_payment_id,p_user_id,p_checkout_payload,v_snapshot,1,v_sha256,
    p_checkout_key,v_quote.grand_total,upper(v_quote.currency_code),'pending'
  );
  return jsonb_build_object(
    'payment_id',p_payment_id,'status','pending','checkout_key',p_checkout_key,
    'amount',v_quote.grand_total,'currency_code',upper(v_quote.currency_code),
    'order_id',null,'reused',false,'same_checkout',true
  );
end;
$fn$;
revoke all on function public.reserve_moyasar_checkout_intent(
  uuid,uuid,text,jsonb,numeric,text
) from public,anon,authenticated;
grant execute on function public.reserve_moyasar_checkout_intent(
  uuid,uuid,text,jsonb,numeric,text
) to service_role;

-- Finalization consumes the reserved snapshot. It may use the legacy order
-- transaction as an atomic business-effects engine, but restores the current
-- mutable cart before this transaction commits. Any failure rolls back the
-- temporary cart swap and leaves the captured attempt recoverable.
create or replace function public.finalize_moyasar_checkout(
  p_payment_id uuid,
  p_user_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_auth_user_id uuid := auth.uid();
  v_user_id uuid := coalesce(auth.uid(), p_user_id);
  v_intent public.moyasar_checkout_intents%rowtype;
  v_snapshot jsonb;
  v_saved_lines jsonb;
  v_order record;
  v_saved orders.orders%rowtype;
  v_revision bigint;
  v_staged_cart_id uuid;
  v_method_id uuid;
begin
  if v_user_id is null or
     (v_auth_user_id is null and auth.role() <> 'service_role') or
     (v_auth_user_id is not null and p_user_id is not null
       and v_auth_user_id <> p_user_id) then
    raise exception 'authentication required' using errcode = '42501';
  end if;

  select * into v_intent from public.moyasar_checkout_intents
   where payment_id = p_payment_id and user_id = v_user_id for update;
  if not found then
    raise exception 'payment checkout not found' using errcode = 'P0002';
  end if;
  if v_intent.status = 'finalized' and v_intent.order_id is not null then
    select * into v_saved from orders.orders where id = v_intent.order_id;
  else
    if v_intent.status <> 'captured' then
      raise exception 'payment has not been verified' using errcode = '42501';
    end if;
    v_snapshot := v_intent.checkout_snapshot;
    if v_snapshot is null or v_intent.checkout_snapshot_version <> 1 then
      raise exception 'authoritative checkout snapshot missing; manual review required'
        using errcode = '23514';
    end if;
    if v_snapshot->>'payment_id' <> p_payment_id::text
       or v_snapshot->>'customer_id' <> v_user_id::text
       or (v_snapshot->>'amount')::numeric <> v_intent.amount
       or upper(v_snapshot->>'currency_code') <> upper(v_intent.currency_code)
       or v_intent.checkout_snapshot_sha256 is distinct from encode(
            extensions.digest(convert_to(v_snapshot::text,'UTF8'),'sha256'),'hex') then
      raise exception 'authoritative checkout snapshot binding mismatch'
        using errcode = '23514';
    end if;

    perform pg_catalog.pg_advisory_xact_lock(
      pg_catalog.hashtextextended(v_user_id::text || ':cart', 0)
    );
    if v_auth_user_id is null then
      perform set_config('request.jwt.claim.sub', v_user_id::text, true);
    end if;
    select coalesce(jsonb_agg(jsonb_build_object(
        'product_id', ci.product_id,
        'quantity', ci.quantity,
        'note', ci.note,
        'option_value_ids', coalesce((
          select jsonb_agg(cio.option_value_id order by cio.option_value_id)
            from orders.cart_item_options cio where cio.cart_item_id = ci.id
        ), '[]'::jsonb),
        'bundle_id', ci.bundle_id
      ) order by ci.created_at, ci.id), '[]'::jsonb)
      into v_saved_lines
      from orders.carts c join orders.cart_items ci on ci.cart_id = c.id
     where c.user_id = v_user_id and c.branch_id = (v_snapshot->>'branch_id')::uuid
       and c.status = 'active';
    v_saved_lines := coalesce(v_saved_lines, '[]'::jsonb);

    select c.revision into v_revision from orders.carts c
     where c.user_id = v_user_id and c.branch_id = (v_snapshot->>'branch_id')::uuid
       and c.status = 'active' for update;
    perform orders.replace_customer_cart(
      (v_snapshot->>'branch_id')::uuid, v_snapshot->'cart_lines'
    );
    select c.revision, c.id into v_revision, v_staged_cart_id
      from orders.carts c
     where c.user_id = v_user_id and c.branch_id = (v_snapshot->>'branch_id')::uuid
       and c.status = 'active';

    -- replace_customer_cart validates current availability. Restore the
    -- server-quoted line and option prices immediately afterward so later
    -- catalogue price edits cannot change the amount already authorized.
    update orders.cart_items ci
       set unit_price = (line.value->>'unit_price')::numeric,
           line_total = (line.value->>'line_total')::numeric
      from jsonb_array_elements(v_snapshot->'lines') as line(value)
     where ci.cart_id = v_staged_cart_id
       and ci.product_id = (line.value->>'product_id')::uuid
       and ci.quantity = (line.value->>'quantity')::integer
       and ci.note = coalesce(line.value->>'note','')
       and ci.bundle_id is not distinct from
           nullif(line.value->>'bundle_id','')::uuid
       and coalesce((select array_agg(cio.option_value_id order by cio.option_value_id)
         from orders.cart_item_options cio where cio.cart_item_id = ci.id),'{}'::uuid[])
         = coalesce((select array_agg((opt.value->>'option_value_id')::uuid
             order by (opt.value->>'option_value_id')::uuid)
           from jsonb_array_elements(line.value->'options') as opt(value)),'{}'::uuid[]);
    update orders.cart_item_options cio
       set option_name_ar = opt.value->>'name_ar',
           option_name_en = opt.value->>'name_en',
           price_delta = (opt.value->>'price_delta')::numeric
      from orders.cart_items ci,
           jsonb_array_elements(v_snapshot->'lines') as line(value),
           jsonb_array_elements(line.value->'options') as opt(value)
     where ci.id = cio.cart_item_id and ci.cart_id = v_staged_cart_id
       and ci.product_id = (line.value->>'product_id')::uuid
       and ci.quantity = (line.value->>'quantity')::integer
       and ci.note = coalesce(line.value->>'note','')
       and ci.bundle_id is not distinct from
           nullif(line.value->>'bundle_id','')::uuid
       and cio.option_value_id = (opt.value->>'option_value_id')::uuid;
    select c.revision into v_revision from orders.carts c
     where c.id = v_staged_cart_id and c.status = 'active';
    perform set_config('app.moyasar_snapshot_finalization','on',true);

    if nullif(v_snapshot->>'scheduled_pickup_at','') is not null then
      select * into v_order from public.place_order_with_pickup_schedule(
        (v_snapshot->>'branch_id')::uuid, v_snapshot->'cart_lines',
        v_intent.checkout_key, v_intent.amount,
        nullif(v_snapshot->>'delivery_zone_id','')::uuid,
        nullif(v_snapshot->>'coupon_code',''), null,
        nullif(v_snapshot->>'address_id','')::uuid,
        (v_snapshot->>'scheduled_pickup_at')::timestamptz,
        nullif(v_snapshot->>'subscription_run_id','')::uuid,
        v_revision
      );
    else
      select * into v_order from public.place_order_with_quote(
        (v_snapshot->>'branch_id')::uuid, v_snapshot->'cart_lines',
        v_intent.checkout_key, v_snapshot->>'fulfillment_type',
        v_intent.amount,
        nullif(v_snapshot->>'delivery_zone_id','')::uuid,
        nullif(v_snapshot->>'coupon_code',''), null,
        nullif(v_snapshot->>'address_id','')::uuid,
        nullif(v_snapshot->>'subscription_run_id','')::uuid,
        v_revision
      );
    end if;
    perform set_config('app.moyasar_snapshot_finalization','off',true);

    update orders.order_items oi
       set product_name_ar = line.value->>'product_name_ar',
           product_name_en = line.value->>'product_name_en',
           sku_snapshot = line.value->>'sku',
           image_snapshot = line.value->>'image_url',
           bundle_name_ar = coalesce(line.value->>'bundle_name_ar',''),
           bundle_name_en = coalesce(line.value->>'bundle_name_en',''),
           bundle_price_snapshot = nullif(line.value->>'bundle_price','')::numeric
      from jsonb_array_elements(v_snapshot->'lines') as line(value)
     where oi.order_id = v_order.order_id
       and oi.product_id = (line.value->>'product_id')::uuid
       and oi.quantity = (line.value->>'quantity')::integer
       and oi.note = coalesce(line.value->>'note','')
       and oi.bundle_id is not distinct from
           nullif(line.value->>'bundle_id','')::uuid;
    update orders.order_item_options oio
       set option_name_ar = opt.value->>'name_ar',
           option_name_en = opt.value->>'name_en',
           price_delta = (opt.value->>'price_delta')::numeric
      from orders.order_items oi,
           jsonb_array_elements(v_snapshot->'lines') as line(value),
           jsonb_array_elements(line.value->'options') as opt(value)
     where oi.id = oio.order_item_id and oi.order_id = v_order.order_id
       and oi.product_id = (line.value->>'product_id')::uuid
       and oi.quantity = (line.value->>'quantity')::integer
       and oi.note = coalesce(line.value->>'note','')
       and oio.option_value_id = (opt.value->>'option_value_id')::uuid;

    -- Restore the customer's latest cart content. The provider-paid order
    -- keeps its own immutable order lines; newly added items remain in cart.
    perform orders.replace_customer_cart(
      (v_snapshot->>'branch_id')::uuid, v_saved_lines
    );

    select id into v_method_id from payments.payment_methods
     where code = coalesce(v_snapshot->>'payment_method_code','card') limit 1;
    insert into payments.payment_transactions (
      order_id, provider, provider_reference, amount, currency_code,
      status, paid_at, verified_by_server
    ) values (
      v_order.order_id, 'moyasar', p_payment_id::text, v_intent.amount,
      v_intent.currency_code, 'captured', now(), true
    );
    update orders.orders
       set payment_method_id = coalesce(v_method_id, payment_method_id),
           payment_status = 'paid'
     where id = v_order.order_id and user_id = v_user_id;
    update public.moyasar_checkout_intents
       set status = 'finalized', order_id = v_order.order_id,
           updated_at = now()
     where payment_id = p_payment_id;
    select * into v_saved from orders.orders where id = v_order.order_id;
  end if;

  if v_saved.id is null or v_saved.payment_status <> 'paid' then
    raise exception 'verified payment has no paid order' using errcode = '23514';
  end if;
  -- The provider amount binds only the grand total. Also verify every priced
  -- component and tax configuration so a same-total repricing cannot silently
  -- change the accounting breakdown recorded on the order.
  if v_intent.checkout_snapshot is not null then
    if abs(v_saved.subtotal - (v_intent.checkout_snapshot->>'subtotal')::numeric) > 0.005 then
      raise exception 'checkout snapshot subtotal mismatch' using errcode = '23514';
    end if;
    if abs(v_saved.discount_total - (v_intent.checkout_snapshot->>'discount_total')::numeric) > 0.005 then
      raise exception 'checkout snapshot discount mismatch' using errcode = '23514';
    end if;
    if abs(v_saved.product_discount_total - (v_intent.checkout_snapshot->>'product_discount_total')::numeric) > 0.005 then
      raise exception 'checkout snapshot product discount mismatch' using errcode = '23514';
    end if;
    if abs(v_saved.delivery_fee - (v_intent.checkout_snapshot->>'delivery_fee')::numeric) > 0.005 then
      raise exception 'checkout snapshot delivery fee mismatch' using errcode = '23514';
    end if;
    if abs(v_saved.tax_total - (v_intent.checkout_snapshot->>'tax_total')::numeric) > 0.005 then
      raise exception 'checkout snapshot tax total mismatch' using errcode = '23514';
    end if;
    if abs(v_saved.taxable_base - (v_intent.checkout_snapshot->>'taxable_base')::numeric) > 0.005
       or abs(v_saved.vat_amount - (v_intent.checkout_snapshot->>'vat_amount')::numeric) > 0.005 then
      raise exception 'checkout snapshot VAT breakdown mismatch' using errcode = '23514';
    end if;
    if abs(v_saved.grand_total - (v_intent.checkout_snapshot->>'amount')::numeric) > 0.005 then
      raise exception 'checkout snapshot grand total mismatch' using errcode = '23514';
    end if;
    if v_saved.currency_code is distinct from upper(v_intent.checkout_snapshot->>'currency_code') then
      raise exception 'checkout snapshot currency mismatch' using errcode = '23514';
    end if;
    if v_saved.tax_rate_snapshot is distinct from
         (v_intent.checkout_snapshot->'pricing_context'->'tax_configuration'->>'tax_rate')::numeric
       or v_saved.tax_included_snapshot is distinct from
         (v_intent.checkout_snapshot->'pricing_context'->'tax_configuration'->>'tax_included')::boolean
       or v_saved.tax_registration_status_snapshot is distinct from
         (v_intent.checkout_snapshot->'pricing_context'->'tax_configuration'->>'tax_registration_status')
       or v_saved.tax_configuration_version_snapshot is distinct from
         (v_intent.checkout_snapshot->'pricing_context'->'tax_configuration'->>'tax_configuration_version')::integer
       or v_saved.delivery_fee_taxable_snapshot is distinct from
         (v_intent.checkout_snapshot->'pricing_context'->'tax_configuration'->>'delivery_fee_taxable')::boolean then
      raise exception 'checkout snapshot tax configuration mismatch' using errcode = '23514';
    end if;
  end if;
  return jsonb_build_object(
    'order_id', v_saved.id,
    'order_number', v_saved.order_number,
    'subtotal', v_saved.subtotal,
    'discount_total', v_saved.discount_total,
    'delivery_fee', v_saved.delivery_fee,
    'tax_total', v_saved.tax_total,
    'grand_total', v_saved.grand_total,
    'points_earned', v_saved.loyalty_points_earned,
    'product_discount_total', v_saved.product_discount_total,
    'placed_at', v_saved.placed_at,
    'payment_status', v_saved.payment_status
  );
end;
$fn$;
revoke all on function public.finalize_moyasar_checkout(uuid,uuid)
  from public, anon;
grant execute on function public.finalize_moyasar_checkout(uuid,uuid)
  to authenticated, service_role;

-- Checkout order creation still performs availability checks but must leave
-- the immutable quoted prices intact after the finalizer restored them above.
alter function orders.reprice_cart(uuid,boolean)
  rename to reprice_cart_before_moyasar_snapshot;
create function orders.reprice_cart(p_cart_id uuid, p_strict boolean default true)
returns void
language plpgsql security definer set search_path = ''
as $fn$
declare
  v_line record;
  v_price record;
begin
  if current_setting('app.moyasar_snapshot_finalization',true) = 'on' then
    if not exists (select 1 from orders.carts c
      where c.id = p_cart_id and c.user_id = auth.uid() and c.status = 'active') then
      raise exception 'checkout cart not found or not active' using errcode = 'P0002';
    end if;
    for v_line in
      select ci.id, ci.product_id, ci.bundle_id, ci.quantity
        from orders.cart_items ci where ci.cart_id = p_cart_id
    loop
      if v_line.bundle_id is null then
        select * into v_price from catalog.resolve_effective_price(
          (select c.branch_id from orders.carts c where c.id=p_cart_id),
          v_line.product_id,
          (select coalesce(array_agg(cio.option_value_id),'{}'::uuid[])
             from orders.cart_item_options cio where cio.cart_item_id=v_line.id)
        );
        if not coalesce(v_price.is_available,false) then
          raise exception 'snapshot product is no longer available at this branch'
            using errcode = '23514';
        end if;
      elsif not exists (select 1 from catalog.bundles b
        where b.id = v_line.bundle_id and b.is_active
          and (b.starts_at is null or now() >= b.starts_at)
          and (b.ends_at is null or now() < b.ends_at)) then
        raise exception 'snapshot bundle is no longer available'
          using errcode = '23514';
      end if;
    end loop;
    return;
  end if;
  perform orders.reprice_cart_before_moyasar_snapshot(p_cart_id,p_strict);
end;
$fn$;
revoke all on function orders.reprice_cart(uuid,boolean)
  from public,anon,authenticated;
grant execute on function orders.reprice_cart(uuid,boolean)
  to service_role;

notify pgrst, 'reload schema';
commit;
