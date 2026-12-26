begin;

-- Numeric redemption code beside every subscription QR token.
--
-- Each generated QR token now also carries an 8-digit numeric code that is
-- unique across all tokens. The customer can either show the QR or simply
-- say/type the numbers, and the cashier side accepts either form in both
-- preview and consumption. The code is stored with the token row, so it is
-- born and burned with the same single-use, five-minute lifetime: expiry and
-- `consumed_at` checks are shared, and a spent code can never be replayed.
-- Nothing about the existing hex token changes, so old clients keep working.

alter table subscriptions.qr_tokens
  add column if not exists numeric_code text
    check (numeric_code is null or numeric_code ~ '^[0-9]{8}$');

-- Backfill only still-live tokens (the rest expire within minutes anyway),
-- retrying until the drawn code is not already taken.
do $do$
declare
  r record;
  v_code text;
  v_attempts integer;
begin
  for r in
    select token from subscriptions.qr_tokens
     where numeric_code is null and consumed_at is null and expires_at > now()
  loop
    v_attempts := 0;
    loop
      v_attempts := v_attempts + 1;
      v_code := lpad(((floor(random() * 90000000) + 10000000)::bigint)::text, 8, '0');
      exit when not exists (
        select 1 from subscriptions.qr_tokens where numeric_code = v_code
      ) or v_attempts >= 50;
    end loop;
    update subscriptions.qr_tokens set numeric_code = v_code where token = r.token;
  end loop;
end;
$do$;

create unique index if not exists qr_tokens_numeric_code_key
  on subscriptions.qr_tokens (numeric_code)
  where numeric_code is not null;

-- The same numbers the customer app derives from the token itself when the
-- QR dialog opens (first four token bytes mapped into an 8-digit range), so
-- the printed numbers are redeemable even for a token minted before its
-- stored code was read back. Mirrored in Dart by `_derivedQrNumericCode`.
create or replace function subscriptions.qr_derived_code(p_token text)
returns text
language sql
immutable
strict
set search_path = ''
as $fn$
  select lpad(((
    (('x' || substring(p_token, 1, 2))::bit(8)::int)::bigint * 16777216
    + (('x' || substring(p_token, 3, 2))::bit(8)::int)::bigint * 65536
    + (('x' || substring(p_token, 5, 2))::bit(8)::int)::bigint * 256
    + (('x' || substring(p_token, 7, 2))::bit(8)::int)::bigint
  ) % 90000000 + 10000000)::text, 8, '0');
$fn$;

revoke all on function subscriptions.qr_derived_code(text) from public, anon, authenticated;

-- Generation: mint the token and its numeric code together. A unique
-- collision on either retries with fresh randomness instead of failing the
-- customer's pass request.
create or replace function subscriptions.generate_qr_token(p_subscription_id uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
  v_sub subscriptions.subscriptions%rowtype;
  v_token text;
  v_code text;
begin
  if v_uid is null then raise exception 'authentication required' using errcode = '42501'; end if;
  select * into v_sub from subscriptions.subscriptions
   where id = p_subscription_id and user_id = v_uid and status = 'active' and ends_at > now();
  if not found then raise exception 'active subscription required' using errcode = 'P0002'; end if;

  loop
    v_token := encode(extensions.gen_random_bytes(16), 'hex');
    v_code := lpad(((floor(random() * 90000000) + 10000000)::bigint)::text, 8, '0');
    begin
      insert into subscriptions.qr_tokens (token, numeric_code, user_id, subscription_id, expires_at)
      values (v_token, v_code, v_uid, v_sub.id, now() + interval '5 minutes');
      exit;
    exception when unique_violation then
      -- Draw again: a collided token or code must never surface twice.
    end;
  end loop;
  return v_token;
end;
$fn$;

-- Owner-only lookup so the customer app can print the numbers belonging to
-- the token it just minted. A token's numbers are that customer's to read,
-- never another account's, and never after the pass is spent or stale.
create or replace function subscriptions.qr_numeric_code(p_token text)
returns text
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
  v_code text;
begin
  if v_uid is null then raise exception 'authentication required' using errcode = '42501'; end if;
  select numeric_code into v_code
    from subscriptions.qr_tokens
   where token = btrim(p_token) and user_id = v_uid
     and expires_at > now() and consumed_at is null;
  if not found then raise exception 'invalid, expired or already used token' using errcode = 'P0002'; end if;
  return v_code;
end;
$fn$;

create or replace function public.subscription_qr_numeric_code(p_token text)
returns text
language sql
stable
security invoker
set search_path = ''
as $fn$ select subscriptions.qr_numeric_code(p_token); $fn$;

revoke all on function subscriptions.qr_numeric_code(text) from public, anon;
revoke all on function public.subscription_qr_numeric_code(text) from public, anon;
grant execute on function public.subscription_qr_numeric_code(text) to authenticated;

-- Cashier preview accepts the hex token or its 8 digits (spaces and dashes
-- typed between digit groups are ignored). Same checks, same errors.
create or replace function subscriptions.preview_qr(p_token text, p_branch_id uuid)
returns table (
  subscription_id uuid,
  plan_name_ar text,
  plan_name_en text,
  customer_name text,
  available_cups integer,
  cups_used integer,
  cups_reserved integer,
  cups_entitled integer,
  ends_at timestamptz,
  token_expires_at timestamptz,
  product_scope text
)
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
  v_token subscriptions.qr_tokens%rowtype;
  v_sub subscriptions.subscriptions%rowtype;
  v_plan subscriptions.plans%rowtype;
  v_input text := regexp_replace(coalesce(p_token, ''), '[\s-]', '', 'g');
begin
  if v_uid is null then raise exception 'authentication required' using errcode = '42501'; end if;
  if identity.has_permission('subscriptions.consume') is not true then
    raise exception 'subscription.consume permission required' using errcode = '42501';
  end if;
  if not identity.can_manage_branch(p_branch_id) then
    raise exception 'branch management required' using errcode = '42501';
  end if;
  if not exists (select 1 from core.branches b where b.id = p_branch_id and b.is_active) then
    raise exception 'branch not active' using errcode = '23514';
  end if;

  select * into v_token from subscriptions.qr_tokens
   where (token = lower(btrim(coalesce(p_token, ''))) or numeric_code = v_input
          or subscriptions.qr_derived_code(token) = v_input)
     and expires_at > now() and consumed_at is null;
  if not found then
    raise exception 'invalid, expired or already used token' using errcode = 'P0002';
  end if;

  select * into v_sub from subscriptions.subscriptions
   where id = v_token.subscription_id and status = 'active' and ends_at > now();
  if not found then
    raise exception 'subscription not active' using errcode = 'P0002';
  end if;

  select * into v_plan from subscriptions.plans where id = v_sub.plan_id;
  if not found then raise exception 'plan not found' using errcode = 'P0002'; end if;

  if not v_plan.all_branches and not exists (
        select 1 from subscriptions.plan_branches pb
         where pb.plan_id = v_plan.id and pb.branch_id = p_branch_id) then
    raise exception 'branch not allowed' using errcode = '42501';
  end if;

  return query select
    v_sub.id,
    v_plan.name_ar,
    v_plan.name_en,
    p.full_name,
    greatest(v_sub.cups_entitled + v_sub.cups_carried_over - v_sub.cups_used - v_sub.cups_reserved, 0),
    v_sub.cups_used,
    v_sub.cups_reserved,
    v_sub.cups_entitled + v_sub.cups_carried_over,
    v_sub.ends_at,
    v_token.expires_at,
    v_plan.product_scope
  from identity.profiles p
  where p.id = v_token.user_id;
end;
$fn$;

-- Consumption accepts either form too, and burns the row by its real token
-- (never by the typed input, which may be the numeric code). The event log
-- records which form was presented.
create or replace function subscriptions.consume_qr(
  p_token text,
  p_branch_id uuid,
  p_product_id uuid,
  p_quantity integer default 1,
  p_idempotency_key text default null
)
returns integer
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
  v_token subscriptions.qr_tokens%rowtype;
  v_sub subscriptions.subscriptions%rowtype;
  v_plan subscriptions.plans%rowtype;
  v_existing integer;
  v_available integer;
  v_remaining integer;
  v_input text := regexp_replace(coalesce(p_token, ''), '[\s-]', '', 'g');
  v_via text;
begin
  if v_uid is null then raise exception 'authentication required' using errcode = '42501'; end if;
  if identity.has_permission('subscriptions.consume') is not true then
    raise exception 'subscription.consume permission required' using errcode = '42501';
  end if;
  if not identity.can_manage_branch(p_branch_id) then
    raise exception 'branch management required' using errcode = '42501';
  end if;
  if not exists (select 1 from core.branches b where b.id = p_branch_id and b.is_active) then
    raise exception 'branch not active' using errcode = '23514';
  end if;
  if not exists (select 1 from catalog.products pr where pr.id = p_product_id and pr.is_active) then
    raise exception 'product not available' using errcode = 'P0002';
  end if;
  if p_quantity is null or p_quantity <= 0 then
    raise exception 'invalid quantity' using errcode = '23514';
  end if;
  if coalesce(btrim(p_idempotency_key), '') = '' then
    raise exception 'idempotency key required' using errcode = '23514';
  end if;

  -- idempotent retry
  select (s.cups_entitled + s.cups_carried_over - s.cups_used - s.cups_reserved)
    into v_existing
    from subscriptions.subscription_usage u
    join subscriptions.subscriptions s on s.id = u.subscription_id
   where u.idempotency_key = p_idempotency_key;
  if found then
    return v_existing;
  end if;

  select * into v_token from subscriptions.qr_tokens
   where (token = lower(btrim(coalesce(p_token, ''))) or numeric_code = v_input
          or subscriptions.qr_derived_code(token) = v_input)
     and expires_at > now() and consumed_at is null
   for update;
  if not found then
    raise exception 'invalid, expired or already used token' using errcode = 'P0002';
  end if;
  v_via := case when (v_input = v_token.numeric_code
                      or v_input = subscriptions.qr_derived_code(v_token.token))
                     and v_input <> v_token.token
                then 'qr_code' else 'qr' end;

  select * into v_sub from subscriptions.subscriptions
   where id = v_token.subscription_id and status = 'active' and ends_at > now()
   for update;
  if not found then
    raise exception 'subscription not active' using errcode = 'P0002';
  end if;

  select * into v_plan from subscriptions.plans where id = v_sub.plan_id;
  if not found then raise exception 'plan not found' using errcode = 'P0002'; end if;

  if not v_plan.all_branches and not exists (
        select 1 from subscriptions.plan_branches pb
         where pb.plan_id = v_plan.id and pb.branch_id = p_branch_id) then
    raise exception 'branch not allowed' using errcode = '42501';
  end if;

  if v_plan.product_scope = 'selected' and not exists (
        select 1 from subscriptions.plan_products pp
         where pp.plan_id = v_plan.id and pp.product_id = p_product_id) then
    raise exception 'product not included' using errcode = '42501';
  end if;

  v_available := v_sub.cups_entitled + v_sub.cups_carried_over - v_sub.cups_used - v_sub.cups_reserved;
  if v_available < p_quantity then
    raise exception 'not enough cups' using errcode = '23514';
  end if;

  insert into subscriptions.subscription_usage
    (subscription_id, branch_id, product_id, quantity, method, idempotency_key, performed_by)
  values
    (v_sub.id, p_branch_id, p_product_id, p_quantity, 'qr', p_idempotency_key, v_uid);

  update subscriptions.subscriptions
     set cups_used = cups_used + p_quantity
   where id = v_sub.id;

  update subscriptions.qr_tokens
     set consumed_at = now()
   where token = v_token.token;

  v_remaining := v_available - p_quantity;

  insert into subscriptions.subscription_events (subscription_id, user_id, event_type, payload)
  values (v_sub.id, v_token.user_id, 'consumed_qr',
          jsonb_build_object('branch', p_branch_id, 'product', p_product_id, 'qty', p_quantity, 'via', v_via));

  return v_remaining;
end;
$fn$;

notify pgrst, 'reload schema';
commit;
