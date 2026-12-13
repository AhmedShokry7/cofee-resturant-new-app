-- Make customer recurring schedule creation recoverable after an unknown RPC outcome.
-- A stable customer key is scoped by owner and bound to the original payload.
alter table subscriptions.customer_product_subscriptions
  add column if not exists idempotency_key text,
  add column if not exists request_fingerprint text;

alter table subscriptions.customer_product_subscriptions
  drop constraint if exists ck_cps_recurrence;
alter table subscriptions.customer_product_subscriptions
  add constraint ck_cps_recurrence check (recurrence_type in ('daily','weekly','monthly'));

create unique index if not exists uq_customer_product_subscriptions_intent
  on subscriptions.customer_product_subscriptions(user_id, idempotency_key)
  where idempotency_key is not null;

create or replace function public.create_customer_product_subscription(p_payload jsonb)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_id uuid := gen_random_uuid();
  v_name text := nullif(btrim(coalesce(p_payload->>'name', '')), '');
  v_recurrence text := lower(btrim(coalesce(p_payload->>'recurrence_type', 'weekly')));
  v_interval integer := coalesce((p_payload->>'interval_value')::int, 1);
  v_start date := coalesce((p_payload->>'start_date')::date, current_date);
  v_first_run timestamptz := coalesce(
    (p_payload->>'first_run_at')::timestamptz,
    (coalesce((p_payload->>'start_date')::date, current_date))::timestamptz
  );
  v_branch uuid := nullif(p_payload->>'branch_id', '')::uuid;
  v_fulfillment text := lower(btrim(coalesce(p_payload->>'fulfillment_type', 'pickup')));
  v_delivery uuid := nullif(p_payload->>'delivery_address_id', '')::uuid;
  v_notes text := nullif(btrim(coalesce(p_payload->>'notes', '')), '');
  v_key text := nullif(btrim(coalesce(p_payload->>'idempotency_key', '')), '');
  v_fingerprint text;
  v_existing uuid;
  v_existing_fingerprint text;
  v_item jsonb;
  v_product uuid;
  v_qty integer;
begin
  if v_uid is null then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if v_key is not null then
    if char_length(v_key) > 120 then
      raise exception 'idempotency key too long' using errcode = '22023';
    end if;
    v_fingerprint := md5((p_payload - 'idempotency_key')::text);
    perform pg_advisory_xact_lock(
      hashtextextended(v_uid::text || ':customer_product_subscription:' || v_key, 0)
    );
    select id, request_fingerprint
      into v_existing, v_existing_fingerprint
      from subscriptions.customer_product_subscriptions
     where user_id = v_uid and idempotency_key = v_key
     for update;
    if found then
      if v_existing_fingerprint is distinct from v_fingerprint then
        raise exception 'idempotency key reused with a different schedule' using errcode = '23505';
      end if;
      return v_existing;
    end if;
  end if;
  if v_recurrence not in ('daily', 'weekly', 'monthly') then
    raise exception 'invalid recurrence_type' using errcode = '42501';
  end if;
  if v_interval < 1 or v_interval > 12 then
    raise exception 'interval_value must be between 1 and 12' using errcode = '22023';
  end if;
  if v_first_run <= now() then
    raise exception 'first order time must be in the future' using errcode = '22023';
  end if;
  if v_fulfillment not in ('pickup', 'delivery') then
    raise exception 'invalid fulfillment_type' using errcode = '22023';
  end if;
  if v_branch is null or not exists (
    select 1 from core.branches b where b.id = v_branch and b.is_active = true
  ) then
    raise exception 'invalid branch' using errcode = '22023';
  end if;
  if v_fulfillment = 'delivery' then
    if v_delivery is null or not exists (
      select 1 from identity.customer_addresses a
       where a.id = v_delivery and a.user_id = v_uid and a.archived_at is null
    ) then
      raise exception 'valid delivery address required' using errcode = '22023';
    end if;
  elsif v_delivery is not null then
    raise exception 'pickup subscription cannot include a delivery address' using errcode = '22023';
  end if;

  insert into subscriptions.customer_product_subscriptions (
    id, user_id, name, status, recurrence_type, interval_value, start_date,
    next_run_at, branch_id, fulfillment_type, delivery_address_id, notes,
    idempotency_key, request_fingerprint
  ) values (
    v_id, v_uid, v_name, 'active', v_recurrence, v_interval, v_start,
    v_first_run, v_branch, v_fulfillment, v_delivery, v_notes,
    v_key, v_fingerprint
  );

  for v_item in
    select value from jsonb_array_elements(coalesce(p_payload->'items', '[]'::jsonb))
  loop
    v_product := nullif(v_item->>'product_id', '')::uuid;
    v_qty := coalesce((v_item->>'quantity')::int, 1);
    if v_product is null or v_qty < 1 or v_qty > 99 then
      raise exception 'invalid subscription item' using errcode = '22023';
    end if;
    if not exists (
      select 1 from catalog.products p where p.id = v_product and p.is_active = true
    ) then
      raise exception 'invalid product' using errcode = '22023';
    end if;
    insert into subscriptions.customer_product_subscription_items (
      subscription_id, product_id, quantity, selected_options, note
    ) values (
      v_id, v_product, v_qty,
      coalesce(v_item->'selected_options', '{}'::jsonb),
      nullif(btrim(coalesce(v_item->>'note', '')), '')
    );
  end loop;

  if not exists (
    select 1 from subscriptions.customer_product_subscription_items i
     where i.subscription_id = v_id
  ) then
    raise exception 'at least one item required' using errcode = '22023';
  end if;
  return v_id;
end;
$$;
revoke all on function public.create_customer_product_subscription(jsonb) from public, anon;
grant execute on function public.create_customer_product_subscription(jsonb) to authenticated;

