begin;

-- Each cart has a database-owned concurrency token. Existing carts start at
-- revision 1 so pre-upgrade whole-cart requests cannot claim revision 0.
alter table orders.carts
  add column if not exists revision bigint not null default 0;
update orders.carts set revision = 1 where revision = 0;

create table if not exists orders.cart_mutation_receipts (
  user_id uuid not null references identity.profiles(id) on delete cascade,
  operation_id uuid not null,
  cart_id uuid not null references orders.carts(id) on delete cascade,
  request_hash text not null,
  accepted_revision bigint not null,
  created_at timestamptz not null default now(),
  primary key (user_id, operation_id)
);
alter table orders.cart_mutation_receipts enable row level security;
revoke all on orders.cart_mutation_receipts from public, anon, authenticated,
  service_role;

-- Row triggers cover mutations made by the replacement RPC, legacy internal
-- helpers, checkout, and future server-side cart paths. They update only the
-- owning cart and never accept a client timestamp as a version.
create or replace function orders.bump_cart_revision_from_item()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if tg_op = 'DELETE' then
    update orders.carts set revision = revision + 1 where id = old.cart_id;
    return old;
  elsif tg_op = 'UPDATE' then
    if old.cart_id is distinct from new.cart_id then
      update orders.carts set revision = revision + 1 where id = old.cart_id;
      update orders.carts set revision = revision + 1 where id = new.cart_id;
    else
      update orders.carts set revision = revision + 1 where id = new.cart_id;
    end if;
    return new;
  end if;
  update orders.carts set revision = revision + 1 where id = new.cart_id;
  return new;
end;
$fn$;
revoke all on function orders.bump_cart_revision_from_item() from public,
  anon, authenticated, service_role;

drop trigger if exists tr_cart_item_revision on orders.cart_items;
create trigger tr_cart_item_revision
after insert or update or delete on orders.cart_items
for each row execute function orders.bump_cart_revision_from_item();

create or replace function orders.bump_cart_revision_from_option()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_item_id uuid;
  v_cart_id uuid;
begin
  v_item_id := case when tg_op = 'DELETE' then old.cart_item_id
                    else new.cart_item_id end;
  if tg_op = 'UPDATE' and old.cart_item_id is distinct from new.cart_item_id then
    select cart_id into v_cart_id from orders.cart_items where id = old.cart_item_id;
    if v_cart_id is not null then
      update orders.carts set revision = revision + 1 where id = v_cart_id;
    end if;
    select cart_id into v_cart_id from orders.cart_items where id = new.cart_item_id;
  else
    select cart_id into v_cart_id from orders.cart_items where id = v_item_id;
  end if;
  if v_cart_id is not null then
    update orders.carts set revision = revision + 1 where id = v_cart_id;
  end if;
  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$fn$;
revoke all on function orders.bump_cart_revision_from_option() from public,
  anon, authenticated, service_role;
drop trigger if exists tr_cart_option_revision on orders.cart_item_options;
create trigger tr_cart_option_revision
after insert or update or delete on orders.cart_item_options
for each row execute function orders.bump_cart_revision_from_option();

-- Private structural comparison used only to keep pre-versioned checkout
-- clients safe: an old checkout request is allowed only when its line set is
-- already the exact current server line set.
create or replace function orders.cart_lines_match(p_cart_id uuid, p_lines jsonb)
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_count integer;
begin
  if p_lines is null or jsonb_typeof(p_lines) <> 'array' then return false; end if;
  select count(*) into v_count from jsonb_array_elements(p_lines);
  if v_count <> (select count(*) from orders.cart_items where cart_id = p_cart_id) then
    return false;
  end if;
  return not exists (
    select 1
      from jsonb_array_elements(p_lines) as e(line)
     where not exists (
       select 1 from orders.cart_items ci
        where ci.cart_id = p_cart_id
          and ci.product_id = nullif(e.line->>'product_id', '')::uuid
          and ci.quantity = nullif(e.line->>'quantity', '')::integer
          and ci.note = coalesce(e.line->>'note', '')
          and ci.bundle_id is not distinct from
              nullif(e.line->>'bundle_id', '')::uuid
          and coalesce((
            select array_agg(cio.option_value_id order by cio.option_value_id)
              from orders.cart_item_options cio
             where cio.cart_item_id = ci.id
          ), '{}'::uuid[]) = coalesce((
            select array_agg(x.value::uuid order by x.value::uuid)
              from jsonb_array_elements_text(
                coalesce(e.line->'option_value_ids', '[]'::jsonb)
              ) as x(value)
          ), '{}'::uuid[])
     )
  );
exception when others then
  return false;
end;
$fn$;
revoke all on function orders.cart_lines_match(uuid, jsonb) from public, anon,
  authenticated, service_role;

-- One authenticated read returns the revision and lines from the same DB
-- statement. A missing cart is represented as revision 0 and an empty array;
-- reads do not create customer rows.
create or replace function public.get_my_cart_snapshot(p_branch_id uuid)
returns table (cart_id uuid, revision bigint, lines jsonb)
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  if p_branch_id is null then
    raise exception 'branch required' using errcode = '23514';
  end if;
  return query
  select c.id, c.revision,
         coalesce((
           select jsonb_agg(
             jsonb_build_object(
               'product_id', ci.product_id,
               'quantity', ci.quantity,
               'note', ci.note,
               'unit_price', ci.unit_price,
               'bundle_id', ci.bundle_id,
               'option_value_ids', coalesce((
                 select jsonb_agg(cio.option_value_id order by cio.option_value_id)
                   from orders.cart_item_options cio
                  where cio.cart_item_id = ci.id
               ), '[]'::jsonb)
             ) order by ci.created_at, ci.id
           )
             from orders.cart_items ci
            where ci.cart_id = c.id
         ), '[]'::jsonb)
    from orders.carts c
   where c.user_id = v_uid and c.branch_id = p_branch_id
     and c.status = 'active'
   limit 1;
  if not found then
    return query select null::uuid, 0::bigint, '[]'::jsonb;
  end if;
end;
$fn$;
revoke all on function public.get_my_cart_snapshot(uuid) from public, anon;
grant execute on function public.get_my_cart_snapshot(uuid)
  to authenticated, service_role;

-- A versioned replacement is atomic, conditional, and idempotent. A retry
-- first resolves its receipt; a conflicting first attempt changes nothing.
create or replace function public.replace_cart_versioned(
  p_branch_id uuid,
  p_lines jsonb,
  p_expected_revision bigint,
  p_operation_id uuid
)
returns table (cart_id uuid, revision bigint, lines jsonb)
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
  v_cart_id uuid;
  v_revision bigint;
  v_hash text;
  v_saved_hash text;
begin
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  if p_branch_id is null or p_expected_revision is null or p_operation_id is null then
    raise exception 'branch, expected revision and operation id are required'
      using errcode = '22023';
  end if;
  if p_lines is null or jsonb_typeof(p_lines) <> 'array'
     or jsonb_array_length(p_lines) > 100 then
    raise exception 'invalid cart lines' using errcode = '22023';
  end if;

  perform pg_advisory_xact_lock(hashtextextended(v_uid::text || ':cart', 0));
  v_hash := encode(extensions.digest(
    convert_to(jsonb_build_object('branch', p_branch_id, 'lines', p_lines)::text,
                'UTF8'), 'sha256'), 'hex');

  select r.cart_id, r.request_hash into v_cart_id, v_saved_hash
    from orders.cart_mutation_receipts r
   where r.user_id = v_uid and r.operation_id = p_operation_id;
  if found then
    if v_saved_hash <> v_hash then
      raise exception 'cart operation id reused with a different payload'
        using errcode = '22023';
    end if;
    return query select * from public.get_my_cart_snapshot(p_branch_id);
    return;
  end if;

  select c.id, c.revision into v_cart_id, v_revision
    from orders.carts c
   where c.user_id = v_uid and c.branch_id = p_branch_id
     and c.status = 'active'
   for update;
  v_revision := coalesce(v_revision, 0);
  if v_revision <> p_expected_revision then
    raise exception 'cart_revision_conflict'
      using errcode = '40001',
            detail = format('expected_revision=%s actual_revision=%s',
                            p_expected_revision, v_revision);
  end if;

  v_cart_id := orders.replace_customer_cart(p_branch_id, p_lines);
  select c.revision into v_revision from orders.carts c where c.id = v_cart_id;
  insert into orders.cart_mutation_receipts(
    user_id, operation_id, cart_id, request_hash, accepted_revision
  ) values (v_uid, p_operation_id, v_cart_id, v_hash, v_revision);
  return query select * from public.get_my_cart_snapshot(p_branch_id);
end;
$fn$;
revoke all on function public.replace_cart_versioned(uuid, jsonb, bigint, uuid)
  from public, anon;
grant execute on function public.replace_cart_versioned(uuid, jsonb, bigint, uuid)
  to authenticated, service_role;

-- Existing clients may still call the old signature. It remains usable only
-- to initialize an empty cart; replacing or clearing an existing cart without
-- a version token is rejected so a stale binary cannot overwrite newer data.
create or replace function public.replace_cart(p_branch_id uuid, p_lines jsonb)
returns table (cart_id uuid, item_count integer, subtotal numeric)
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
  v_cart uuid;
begin
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(v_uid::text || ':cart', 0));
  select c.id into v_cart from orders.carts c
   where c.user_id = v_uid and c.branch_id = p_branch_id
     and c.status = 'active' for update;
  if v_cart is not null and exists (
    select 1 from orders.cart_items ci where ci.cart_id = v_cart
  ) then
    raise exception 'cart_revision_required'
      using errcode = '40001',
            detail = 'upgrade the app to synchronize this cart safely';
  end if;
  v_cart := orders.replace_customer_cart(p_branch_id, p_lines);
  return query select v_cart,
      coalesce(sum(ci.quantity), 0)::integer,
      coalesce(round(sum(ci.line_total), 2), 0)
    from orders.cart_items ci where ci.cart_id = v_cart;
end;
$fn$;
revoke all on function public.replace_cart(uuid, jsonb) from public, anon;
grant execute on function public.replace_cart(uuid, jsonb) to authenticated,
  service_role;

-- Retire the remaining public cart mutators. Internal orders.* functions stay
-- available to server-owned flows; no Customer/Admin client calls these RPCs.
drop function if exists public.get_or_create_cart(uuid);
drop function if exists public.upsert_cart_item(uuid, uuid, integer, text, uuid[], uuid);
drop function if exists public.remove_cart_item(uuid);
drop function if exists public.remove_all_cart_items(uuid);

-- Checkout quotes refresh the server cart before pricing. The current app
-- supplies the revision it read; the same customer advisory lock spans the
-- comparison and the existing pricing transaction. The legacy six-argument
-- endpoint remains safe only when its lines still exactly match the server.
alter function public.quote_checkout(uuid, jsonb, text, uuid, text, uuid)
  rename to quote_checkout_unversioned;
revoke all on function public.quote_checkout_unversioned(
  uuid, jsonb, text, uuid, text, uuid
) from public, anon, authenticated, service_role;

create or replace function public.quote_checkout(
  p_branch_id uuid,
  p_lines jsonb,
  p_fulfillment_type text,
  p_delivery_zone_id uuid,
  p_coupon_code text,
  p_address_id uuid,
  p_expected_cart_revision bigint
)
returns table (
  subtotal numeric,
  discount_total numeric,
  delivery_fee numeric,
  tax_total numeric,
  grand_total numeric,
  currency_code text,
  product_discount_total numeric,
  cart_revision bigint
)
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
  v_cart_id uuid;
  v_revision bigint;
  v_quote record;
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
  if v_revision <> p_expected_cart_revision then
    raise exception 'cart_revision_conflict'
      using errcode = '40001', detail = format(
        'expected_revision=%s actual_revision=%s',
        p_expected_cart_revision, v_revision);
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
$fn$;
revoke all on function public.quote_checkout(
  uuid, jsonb, text, uuid, text, uuid, bigint
) from public, anon;
grant execute on function public.quote_checkout(
  uuid, jsonb, text, uuid, text, uuid, bigint
) to authenticated, service_role;

create or replace function public.quote_checkout(
  p_branch_id uuid,
  p_lines jsonb,
  p_fulfillment_type text,
  p_delivery_zone_id uuid default null,
  p_coupon_code text default null,
  p_address_id uuid default null
)
returns table (
  subtotal numeric,
  discount_total numeric,
  delivery_fee numeric,
  tax_total numeric,
  grand_total numeric,
  currency_code text,
  product_discount_total numeric
)
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
  v_cart_id uuid;
  v_quote record;
begin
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
$fn$;
revoke all on function public.quote_checkout(
  uuid, jsonb, text, uuid, text, uuid
) from public, anon;
grant execute on function public.quote_checkout(
  uuid, jsonb, text, uuid, text, uuid
) to authenticated, service_role;

-- The old quote-aware order RPC is kept behind an exact-cart guard. New
-- clients use its revision-bearing overload. The customer lock is held across
-- comparison and order placement, so a concurrent device cannot slip in
-- between the compare and the transaction.
alter function public.place_order_with_quote(
  uuid, jsonb, text, text, numeric, uuid, text, text, uuid, uuid
) rename to place_order_with_quote_unversioned;
revoke all on function public.place_order_with_quote_unversioned(
  uuid, jsonb, text, text, numeric, uuid, text, text, uuid, uuid
) from public, anon, authenticated, service_role;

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
returns table (
  order_id uuid, order_number text, subtotal numeric, discount_total numeric,
  delivery_fee numeric, tax_total numeric, grand_total numeric,
  points_earned integer, reused_existing_order boolean,
  product_discount_total numeric
)
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
  v_cart_id uuid;
  v_revision bigint;
  v_order record;
  v_saved orders.orders%rowtype;
begin
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(v_uid::text || ':cart', 0));
  if not exists (select 1 from orders.orders o
    where o.user_id = v_uid and o.idempotency_key = p_idempotency_key) then
    if p_expected_cart_revision is null then
      raise exception 'cart_revision_required' using errcode = '40001';
    end if;
    select c.id, c.revision into v_cart_id, v_revision from orders.carts c
     where c.user_id = v_uid and c.branch_id = p_branch_id
       and c.status = 'active' for update;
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
  return query select v_order.order_id, v_order.order_number,
    v_order.subtotal, v_order.discount_total, v_order.delivery_fee,
    v_order.tax_total, v_order.grand_total, v_order.points_earned,
    v_order.reused_existing_order,
    coalesce(v_saved.product_discount_total, 0);
end;
$fn$;
revoke all on function public.place_order_with_quote(
  uuid, jsonb, text, text, numeric, uuid, text, text, uuid, uuid, bigint
) from public, anon;
grant execute on function public.place_order_with_quote(
  uuid, jsonb, text, text, numeric, uuid, text, text, uuid, uuid, bigint
) to authenticated, service_role;

-- Backward-compatible checkout requests without a token are accepted only if
-- the supplied lines still match the server cart exactly. This also lets
-- already-created payment intents finish safely after a client upgrade.
create or replace function public.place_order_with_quote(
  p_branch_id uuid,
  p_lines jsonb,
  p_idempotency_key text,
  p_fulfillment_type text,
  p_expected_total numeric,
  p_delivery_zone_id uuid default null,
  p_coupon_code text default null,
  p_note text default null,
  p_address_id uuid default null,
  p_subscription_run_id uuid default null
)
returns table (
  order_id uuid, order_number text, subtotal numeric, discount_total numeric,
  delivery_fee numeric, tax_total numeric, grand_total numeric,
  points_earned integer, reused_existing_order boolean,
  product_discount_total numeric
)
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
  v_cart_id uuid;
begin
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
$fn$;
revoke all on function public.place_order_with_quote(
  uuid, jsonb, text, text, numeric, uuid, text, text, uuid, uuid
) from public, anon;
grant execute on function public.place_order_with_quote(
  uuid, jsonb, text, text, numeric, uuid, text, text, uuid, uuid
) to authenticated, service_role;

-- Pickup scheduling is another order mutation path. Its versioned overload
-- forwards the quote revision; the legacy overload reaches the exact-cart
-- guarded quote endpoint above.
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
  p_expected_cart_revision bigint
)
returns table (
  order_id uuid, order_number text, subtotal numeric, discount_total numeric,
  delivery_fee numeric, tax_total numeric, grand_total numeric,
  points_earned integer, reused_existing_order boolean,
  product_discount_total numeric
)
language plpgsql
security invoker
set search_path = ''
as $fn$
declare
  v_order record;
  v_saved orders.orders%rowtype;
begin
  select * into v_order from public.place_order_with_quote(
    p_branch_id, p_lines, p_idempotency_key, 'pickup', p_expected_total,
    null, p_coupon_code, p_note, p_address_id, p_subscription_run_id,
    p_expected_cart_revision
  );
  if p_scheduled_pickup_at is not null then
    update orders.orders set scheduled_pickup_at = p_scheduled_pickup_at
     where id = v_order.order_id and branch_id = p_branch_id
       and user_id = auth.uid() and fulfillment_type = 'pickup';
  end if;
  select * into v_saved from orders.orders where id = v_order.order_id;
  return query select v_saved.id, v_saved.order_number, v_saved.subtotal,
    v_saved.discount_total, v_saved.delivery_fee, v_saved.tax_total,
    v_saved.grand_total, v_saved.loyalty_points_earned,
    v_order.reused_existing_order, coalesce(v_saved.product_discount_total, 0);
end;
$fn$;
revoke all on function public.place_order_with_pickup_schedule(
  uuid, jsonb, text, numeric, uuid, text, text, uuid, timestamptz, uuid, bigint
) from public, anon;
grant execute on function public.place_order_with_pickup_schedule(
  uuid, jsonb, text, numeric, uuid, text, text, uuid, timestamptz, uuid, bigint
) to authenticated, service_role;

-- Preserve the pre-existing ten-argument schedule endpoint for in-flight
-- requests, but rebind it to the exact-cart-guarded checkout wrapper. The old
-- function body was bound to the renamed internal quote function by OID.
create or replace function public.place_order_with_pickup_schedule(
  p_branch_id uuid,
  p_lines jsonb,
  p_idempotency_key text,
  p_expected_total numeric,
  p_delivery_zone_id uuid default null,
  p_coupon_code text default null,
  p_note text default null,
  p_address_id uuid default null,
  p_scheduled_pickup_at timestamptz default null,
  p_subscription_run_id uuid default null
)
returns table (
  order_id uuid, order_number text, subtotal numeric, discount_total numeric,
  delivery_fee numeric, tax_total numeric, grand_total numeric,
  points_earned integer, reused_existing_order boolean,
  product_discount_total numeric
)
language plpgsql
security invoker
set search_path = ''
as $fn$
declare
  v_order record;
  v_saved orders.orders%rowtype;
begin
  select * into v_order from public.place_order_with_quote(
    p_branch_id, p_lines, p_idempotency_key, 'pickup', p_expected_total,
    null, p_coupon_code, p_note, p_address_id, p_subscription_run_id
  );
  if p_scheduled_pickup_at is not null then
    update orders.orders set scheduled_pickup_at = p_scheduled_pickup_at
     where id = v_order.order_id and branch_id = p_branch_id
       and user_id = auth.uid() and fulfillment_type = 'pickup';
  end if;
  select * into v_saved from orders.orders where id = v_order.order_id;
  return query select v_saved.id, v_saved.order_number, v_saved.subtotal,
    v_saved.discount_total, v_saved.delivery_fee, v_saved.tax_total,
    v_saved.grand_total, v_saved.loyalty_points_earned,
    v_order.reused_existing_order, coalesce(v_saved.product_discount_total, 0);
end;
$fn$;
revoke all on function public.place_order_with_pickup_schedule(
  uuid, jsonb, text, numeric, uuid, text, text, uuid, timestamptz, uuid
) from public, anon;
grant execute on function public.place_order_with_pickup_schedule(
  uuid, jsonb, text, numeric, uuid, text, text, uuid, timestamptz, uuid
) to authenticated, service_role;

-- Payment-backed checkout carries the revision returned by its quoted cart.
-- Old payment intents have no token, so their previously quoted lines must
-- still exactly match the current cart through the legacy guarded wrapper.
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
  v_order record;
  v_saved orders.orders%rowtype;
  v_payload jsonb;
  v_method_id uuid;
  v_revision bigint;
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
    v_payload := v_intent.checkout_payload;
    if v_auth_user_id is null then
      perform set_config('request.jwt.claim.sub', v_user_id::text, true);
    end if;
    v_revision := nullif(v_payload->>'cart_revision', '')::bigint;
    if v_revision is null then
      raise exception 'cart_revision_required'
        using errcode = '40001',
              detail = 'payment checkout is missing its quoted cart revision';
    end if;

    if nullif(v_payload->>'scheduled_pickup_at', '') is not null then
      select * into v_order from public.place_order_with_pickup_schedule(
        (v_payload->>'branch_id')::uuid, v_payload->'lines',
        v_payload->>'idempotency_key', v_intent.amount,
        nullif(v_payload->>'delivery_zone_id', '')::uuid,
        nullif(v_payload->>'coupon_code', ''), null,
        nullif(v_payload->>'address_id', '')::uuid,
        (v_payload->>'scheduled_pickup_at')::timestamptz,
        nullif(v_payload->>'subscription_run_id', '')::uuid,
        v_revision
      );
    else
      select * into v_order from public.place_order_with_quote(
        (v_payload->>'branch_id')::uuid, v_payload->'lines',
        v_payload->>'idempotency_key', v_payload->>'fulfillment_type',
        v_intent.amount,
        nullif(v_payload->>'delivery_zone_id', '')::uuid,
        nullif(v_payload->>'coupon_code', ''), null,
        nullif(v_payload->>'address_id', '')::uuid,
        nullif(v_payload->>'subscription_run_id', '')::uuid,
        v_revision
      );
    end if;

    select id into v_method_id from payments.payment_methods
     where code = coalesce(v_payload->>'payment_method_code', 'card') limit 1;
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
revoke all on function public.finalize_moyasar_checkout(uuid, uuid)
  from public, anon;
grant execute on function public.finalize_moyasar_checkout(uuid, uuid)
  to authenticated, service_role;

-- First-release clients must use versioned cart mutations and checkout. Keep
-- legacy implementations private to their SQL callers, but remove their
-- PostgREST execution grants and drop the unversioned whole-cart writer.
drop function if exists public.replace_cart(uuid, jsonb);
revoke all on function public.quote_checkout(
  uuid, jsonb, text, uuid, text, uuid
) from public, anon, authenticated, service_role;
revoke all on function public.place_order_with_quote(
  uuid, jsonb, text, text, numeric, uuid, text, text, uuid, uuid
) from public, anon, authenticated, service_role;
revoke all on function public.place_order_with_pickup_schedule(
  uuid, jsonb, text, numeric, uuid, text, text, uuid, timestamptz, uuid
) from public, anon, authenticated, service_role;
revoke all on function public.place_order_with_lines(
  uuid, jsonb, text, text, uuid, text, text, uuid
) from public, anon, authenticated, service_role;

-- Coupon validation used to rewrite the server cart from client lines without
-- a version token. The revision-aware endpoint checks the locked cart before
-- reading server-priced lines and applying the existing usage-limit rules.
drop function if exists public.validate_coupon_for_cart(uuid, text, jsonb);
create function public.validate_coupon_for_cart(
  p_branch_id uuid,
  p_code text,
  p_lines jsonb,
  p_expected_cart_revision bigint
)
returns table (
  coupon_id uuid,
  code text,
  discount numeric,
  message text,
  cart_subtotal numeric,
  reason_code text,
  cart_revision bigint
)
language plpgsql
security definer
set search_path = ''
as $fn$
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
$fn$;
revoke all on function public.validate_coupon_for_cart(
  uuid, text, jsonb, bigint
) from public, anon;
grant execute on function public.validate_coupon_for_cart(
  uuid, text, jsonb, bigint
) to authenticated, service_role;

notify pgrst, 'reload schema';
commit;
