-- Scope checkout revision deduplication to the active cart identity.
-- A new cart may legitimately reuse a revision from a previously finalized
-- checkout; retries against the same active cart remain protected.
begin;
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
  -- Cart revisions can restart when a paid checkout closes its cart and a
  -- later purchase creates another cart. Scope revision deduplication to the
  -- actual active cart, and hold the cart lock while making that decision.
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(p_user_id::text || ':cart', 0)
  );
  perform set_config('request.jwt.claim.sub', p_user_id::text, true);
  select c.id into v_cart_id
    from orders.carts c
   where c.user_id = p_user_id and c.branch_id = v_branch
     and c.status = 'active'
   for update;
  select * into v_existing from public.moyasar_checkout_intents
   where user_id = p_user_id
     and status in ('pending','captured','refunding','finalized')
     and (
       checkout_key = p_checkout_key
       or (
         nullif(checkout_payload->>'cart_revision','')::bigint = v_revision
         and (
           checkout_snapshot->>'cart_id' is null
           or checkout_snapshot->>'cart_id' = v_cart_id::text
         )
       )
     )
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
      using errcode = 'PT409', detail = format(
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
      using errcode = 'PT409', detail = 'checkout lines changed';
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

notify pgrst, 'reload schema';
commit;
