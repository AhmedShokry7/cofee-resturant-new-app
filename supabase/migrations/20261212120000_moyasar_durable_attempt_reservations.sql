-- Serialize Moyasar attempt allocation across devices before any provider call.
-- Existing rows are preserved. All writes stay behind service_role RPCs.
begin;

create index if not exists ix_moyasar_intents_recovery
  on public.moyasar_checkout_intents (user_id, updated_at desc)
  where status in ('pending','captured','refunding','finalized');
create index if not exists ix_moyasar_tx_recovery
  on payments.payment_transactions (provider, subscription_id, created_at desc)
  where provider = 'moyasar' and status in ('pending','authorized','captured');

create or replace function public.reserve_moyasar_checkout_intent(
  p_user_id uuid, p_payment_id uuid, p_checkout_key text,
  p_checkout_payload jsonb, p_amount numeric, p_currency_code text
)
returns jsonb
language plpgsql security definer set search_path = ''
as $fn$
declare
  v_revision bigint;
  v_existing public.moyasar_checkout_intents%rowtype;
begin
  if auth.role() <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;
  if p_user_id is null or p_payment_id is null or
     nullif(btrim(p_checkout_key),'') is null or
     p_amount is null or p_amount <= 0 or
     p_currency_code !~ '^[A-Z]{3}$' or
     jsonb_typeof(p_checkout_payload) <> 'object' then
    raise exception 'invalid Moyasar checkout attempt' using errcode = '22023';
  end if;
  v_revision := nullif(p_checkout_payload->>'cart_revision','')::bigint;
  if v_revision is null or v_revision < 0 then
    raise exception 'cart revision required' using errcode = '22023';
  end if;
  -- Per-user transaction lock prevents two devices allocating different
  -- provider IDs for the same cart revision, even with different client keys.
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
        and v_existing.currency_code = p_currency_code
        and v_existing.checkout_payload->>'payment_method_code' =
            p_checkout_payload->>'payment_method_code'
    );
  end if;
  insert into public.moyasar_checkout_intents (
    payment_id,user_id,checkout_payload,checkout_key,amount,currency_code,status
  ) values (
    p_payment_id,p_user_id,p_checkout_payload,p_checkout_key,
    p_amount,p_currency_code,'pending'
  );
  return jsonb_build_object(
    'payment_id',p_payment_id,'status','pending','checkout_key',p_checkout_key,
    'amount',p_amount,'currency_code',p_currency_code,'order_id',null,
    'reused',false,'same_checkout',true
  );
end;
$fn$;
revoke all on function public.reserve_moyasar_checkout_intent(
  uuid,uuid,text,jsonb,numeric,text
) from public,anon,authenticated;
grant execute on function public.reserve_moyasar_checkout_intent(
  uuid,uuid,text,jsonb,numeric,text
) to service_role;

create or replace function public.reserve_moyasar_target_attempt(
  p_user_id uuid, p_payment_id uuid, p_order_id uuid,
  p_subscription_id uuid, p_amount numeric, p_currency_code text
)
returns jsonb
language plpgsql security definer set search_path = ''
as $fn$
declare
  v_existing payments.payment_transactions%rowtype;
  v_owner uuid;
  v_payment_status text;
begin
  if auth.role() <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;
  if p_user_id is null or p_payment_id is null or
     (p_order_id is null) = (p_subscription_id is null) or
     p_amount is null or p_amount <= 0 or
     p_currency_code !~ '^[A-Z]{3}$' then
    raise exception 'invalid Moyasar target attempt' using errcode = '22023';
  end if;
  if p_order_id is not null then
    select user_id,payment_status into v_owner,v_payment_status
      from orders.orders where id = p_order_id for update;
    if v_owner <> p_user_id or v_owner is null or v_payment_status = 'paid' then
      raise exception 'order is not payable by this customer' using errcode = '23514';
    end if;
  else
    select user_id,status into v_owner,v_payment_status
      from subscriptions.subscriptions where id = p_subscription_id for update;
    if v_owner <> p_user_id or v_owner is null or
       v_payment_status <> 'pending_payment' then
      raise exception 'subscription is not payable by this customer' using errcode = '23514';
    end if;
  end if;
  select * into v_existing from payments.payment_transactions
   where provider = 'moyasar' and status in ('pending','authorized','captured')
     and ((p_order_id is not null and order_id = p_order_id) or
          (p_subscription_id is not null and subscription_id = p_subscription_id))
   order by created_at asc limit 1 for update;
  if found then
    return jsonb_build_object(
      'payment_id',v_existing.provider_reference,'status',v_existing.status,
      'amount',v_existing.amount,'currency_code',v_existing.currency_code,
      'reused',true,'same_price',v_existing.amount = p_amount and
        v_existing.currency_code = p_currency_code
    );
  end if;
  insert into payments.payment_transactions (
    order_id,subscription_id,provider,provider_reference,
    amount,currency_code,status,verified_by_server
  ) values (
    p_order_id,p_subscription_id,'moyasar',p_payment_id::text,
    p_amount,p_currency_code,'pending',false
  );
  return jsonb_build_object(
    'payment_id',p_payment_id,'status','pending','amount',p_amount,
    'currency_code',p_currency_code,'reused',false,'same_price',true
  );
end;
$fn$;
revoke all on function public.reserve_moyasar_target_attempt(
  uuid,uuid,uuid,uuid,numeric,text
) from public,anon,authenticated;
grant execute on function public.reserve_moyasar_target_attempt(
  uuid,uuid,uuid,uuid,numeric,text
) to service_role;

-- One transaction commits the verified payment and its business result.
create or replace function public.finalize_moyasar_target_attempt(
  p_payment_id uuid, p_provider_status text
)
returns jsonb
language plpgsql security definer set search_path = ''
as $fn$
declare
  v_tx payments.payment_transactions%rowtype;
  v_order orders.orders%rowtype;
  v_sub subscriptions.subscriptions%rowtype;
begin
  if auth.role() <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;
  if p_payment_id is null or
     p_provider_status not in ('paid','captured','failed','expired','initiated','authorized') then
    raise exception 'invalid payment status' using errcode = '22023';
  end if;
  select * into v_tx from payments.payment_transactions
   where provider = 'moyasar' and provider_reference = p_payment_id::text
   for update;
  if not found then
    raise exception 'payment attempt not found' using errcode = 'P0002';
  end if;
  if v_tx.status = 'captured' then
    if not v_tx.verified_by_server then
      raise exception 'captured transaction lacks verification' using errcode = '23514';
    end if;
    if v_tx.order_id is not null then
      select * into v_order from orders.orders where id = v_tx.order_id for update;
      if not found then raise exception 'paid order missing' using errcode = 'P0002'; end if;
      if v_order.payment_status <> 'paid' then
        update orders.orders set payment_status = 'paid' where id = v_tx.order_id;
      end if;
    else
      perform subscriptions.activate_subscription(v_tx.subscription_id,p_payment_id::text);
    end if;
    return jsonb_build_object('status','captured','order_id',v_tx.order_id,
      'subscription_id',v_tx.subscription_id,'reused',true);
  end if;
  if p_provider_status in ('paid','captured') then
    if v_tx.order_id is not null then
      select * into v_order from orders.orders where id = v_tx.order_id for update;
      if not found or v_order.payment_status = 'paid' then
        raise exception 'another payment already settled this order' using errcode = '23514';
      end if;
    else
      select * into v_sub from subscriptions.subscriptions
       where id = v_tx.subscription_id for update;
      if not found or
         (v_sub.status <> 'pending_payment' and not
           (v_sub.status = 'active' and v_sub.payment_reference = p_payment_id::text)) then
        raise exception 'subscription cannot accept payment' using errcode = '23514';
      end if;
    end if;
    update payments.payment_transactions
       set status = 'captured',verified_by_server = true,paid_at = coalesce(paid_at,now())
     where id = v_tx.id;
    if v_tx.order_id is not null then
      update orders.orders set payment_status = 'paid' where id = v_tx.order_id;
    else
      perform subscriptions.activate_subscription(v_tx.subscription_id,p_payment_id::text);
    end if;
    return jsonb_build_object('status','captured','order_id',v_tx.order_id,
      'subscription_id',v_tx.subscription_id,'reused',false);
  end if;
  if p_provider_status in ('failed','expired') and v_tx.status = 'pending' then
    update payments.payment_transactions set status = 'failed' where id = v_tx.id;
    if v_tx.order_id is not null then
      update orders.orders set payment_status = 'failed'
       where id = v_tx.order_id and payment_status <> 'paid';
    end if;
    return jsonb_build_object('status','failed','reused',false);
  end if;
  return jsonb_build_object('status',v_tx.status,'reused',true);
end;
$fn$;
revoke all on function public.finalize_moyasar_target_attempt(uuid,text)
  from public,anon,authenticated;
grant execute on function public.finalize_moyasar_target_attempt(uuid,text)
  to service_role;

alter table public.moyasar_checkout_intents
  add column if not exists last_reconciled_at timestamptz;
alter table payments.payment_transactions
  add column if not exists last_reconciled_at timestamptz;
alter table payments.payment_refunds
  add column if not exists last_reconciled_at timestamptz;

create table if not exists public.moyasar_reconciliation_issues (
  id uuid primary key default extensions.gen_random_uuid(),
  payment_id uuid not null,
  kind text not null check (kind in (
    'provider_unavailable','payment_mismatch','paid_unfinalized',
    'target_finalization_failed','refund_unconfirmed','unexpected_refund',
    'refund_finalization_failed'
  )),
  details jsonb not null default '{}'::jsonb,
  first_seen_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  resolved_at timestamptz,
  unique (payment_id,kind)
);
alter table public.moyasar_reconciliation_issues enable row level security;
revoke all on public.moyasar_reconciliation_issues from public,anon,authenticated;
grant all on public.moyasar_reconciliation_issues to service_role;

create or replace function public.moyasar_reconciliation_candidates(p_limit integer default 100)
returns jsonb
language plpgsql security definer set search_path = ''
as $fn$
declare v_result jsonb;
begin
  if auth.role() <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;
  if p_limit is null or p_limit < 1 or p_limit > 100 then
    raise exception 'invalid reconciliation batch size' using errcode = '22023';
  end if;
  with candidates as (
    select 'checkout'::text kind, i.payment_id, i.payment_id entity_id,
      i.amount, i.currency_code, i.status, i.user_id,
      null::numeric prior_refunded, null::numeric refund_amount,
      null::boolean request_started,
      coalesce(i.last_reconciled_at,i.created_at) created_at
    from public.moyasar_checkout_intents i
    where i.status in ('pending','captured','refunding')
      and (i.last_reconciled_at is null or
           i.last_reconciled_at < now() - interval '4 minutes')
    union all
    select 'target', t.provider_reference::uuid, t.id,
      t.amount, t.currency_code, t.status, null::uuid,
      null::numeric, null::numeric, null::boolean,
      coalesce(t.last_reconciled_at,t.created_at)
    from payments.payment_transactions t
      left join orders.orders o on o.id = t.order_id
      left join subscriptions.subscriptions s on s.id = t.subscription_id
    where t.provider = 'moyasar'
      and t.provider_reference ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
      and (t.status in ('pending','authorized') or
           (t.status = 'captured' and
             ((o.id is not null and o.payment_status <> 'paid') or
              (s.id is not null and s.status <> 'active'))))
      and (t.last_reconciled_at is null or
           t.last_reconciled_at < now() - interval '4 minutes')
    union all
    select 'refund', t.provider_reference::uuid, r.id,
      t.amount, t.currency_code, r.status, null::uuid,
      coalesce((select sum(x.confirmed_amount)
        from payments.payment_refunds x
        where x.payment_transaction_id = t.id and x.status = 'succeeded'),0),
      r.requested_amount,
      ((r.provider_metadata->>'request_started') = 'true'
        or r.status = 'unknown'),
      coalesce(r.last_reconciled_at,r.requested_at)
    from payments.payment_refunds r
      join payments.payment_transactions t on t.id = r.payment_transaction_id
    where r.provider = 'moyasar' and r.status in ('pending','unknown')
      and t.provider_reference ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    union all
    select 'refund_finalization', t.provider_reference::uuid, r.id,
      t.amount, t.currency_code, r.status, null::uuid,
      null::numeric, r.requested_amount, true,
      coalesce(r.last_reconciled_at,r.requested_at)
    from payments.payment_refunds r
      join payments.payment_transactions t on t.id = r.payment_transaction_id
      join orders.orders o on o.id = r.order_id
    where r.provider = 'moyasar' and r.status = 'succeeded'
      and o.refund_status = 'refunded' and o.status <> 'cancelled'
      and t.provider_reference ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
      and (r.last_reconciled_at is null or
           r.last_reconciled_at < now() - interval '4 minutes')
  )
  select coalesce(jsonb_agg(to_jsonb(c)), '[]'::jsonb) into v_result
    from (select * from candidates order by created_at asc limit p_limit) c;
  return v_result;
end;
$fn$;
revoke all on function public.moyasar_reconciliation_candidates(integer)
  from public,anon,authenticated;
grant execute on function public.moyasar_reconciliation_candidates(integer)
  to service_role;

create or replace function public.touch_moyasar_reconciliation(
  p_kind text, p_entity_id uuid
)
returns void
language plpgsql security definer set search_path = ''
as $fn$
begin
  if auth.role() <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;
  if p_kind = 'checkout' then
    update public.moyasar_checkout_intents set last_reconciled_at = now()
      where payment_id = p_entity_id;
  elsif p_kind = 'target' then
    update payments.payment_transactions set last_reconciled_at = now()
      where id = p_entity_id and provider = 'moyasar';
  elsif p_kind in ('refund','refund_finalization') then
    update payments.payment_refunds set last_reconciled_at = now()
      where id = p_entity_id and provider = 'moyasar';
  else
    raise exception 'invalid reconciliation kind' using errcode = '22023';
  end if;
end;
$fn$;
revoke all on function public.touch_moyasar_reconciliation(text,uuid)
  from public,anon,authenticated;
grant execute on function public.touch_moyasar_reconciliation(text,uuid)
  to service_role;

-- A staff view with branch scope, containing identifiers and statuses only.
create or replace function public.admin_moyasar_reliability_queue()
returns jsonb
language plpgsql security definer set search_path = ''
as $fn$
declare v_result jsonb;
begin
  if not identity.is_staff() or not identity.has_permission('payments.read') then
    raise exception 'payments.read required' using errcode = '42501';
  end if;
  with queue as (
    select i.payment_id, i.order_id,
      (i.checkout_payload->>'branch_id')::uuid branch_id,
      case when i.status = 'captured' then 'paid_unfinalized'
           when i.status = 'refunding' then 'refund_unconfirmed'
           else 'unresolved_payment' end kind,
      i.status, i.amount, i.currency_code, i.updated_at
    from public.moyasar_checkout_intents i
    where i.status in ('captured','refunding') or
      (i.status = 'pending' and i.created_at < now() - interval '10 minutes')
    union all
    select t.provider_reference::uuid, t.order_id, o.branch_id,
      case when t.status = 'captured' then 'paid_unfinalized'
           else 'unresolved_payment' end,
      t.status,t.amount,t.currency_code,t.updated_at
    from payments.payment_transactions t
      left join orders.orders o on o.id = t.order_id
    where t.provider = 'moyasar' and t.order_id is not null
      and t.provider_reference ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
      and ((t.status = 'pending' and t.created_at < now() - interval '10 minutes')
        or (t.status = 'captured' and o.payment_status <> 'paid'))
    union all
    select t.provider_reference::uuid,t.order_id,o.branch_id,
      'refund_unconfirmed',r.status,r.requested_amount,r.currency_code,r.requested_at
    from payments.payment_refunds r
      join payments.payment_transactions t on t.id = r.payment_transaction_id
      join orders.orders o on o.id = r.order_id
    where r.provider = 'moyasar' and r.status in ('pending','unknown')
      and t.provider_reference ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    union all
    select t.provider_reference::uuid,t.order_id,o.branch_id,
      'refund_finalization_failed',r.status,r.requested_amount,r.currency_code,r.requested_at
    from payments.payment_refunds r
      join payments.payment_transactions t on t.id = r.payment_transaction_id
      join orders.orders o on o.id = r.order_id
    where r.provider = 'moyasar' and r.status = 'succeeded'
      and o.refund_status = 'refunded' and o.status <> 'cancelled'
      and t.provider_reference ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
    union all
    select issue.payment_id,coalesce(i.order_id,t.order_id),
      coalesce((i.checkout_payload->>'branch_id')::uuid,o.branch_id),
      'reconciliation_discrepancy',issue.kind,
      coalesce(i.amount,t.amount),coalesce(i.currency_code,t.currency_code),
      issue.last_seen_at
    from public.moyasar_reconciliation_issues issue
      left join public.moyasar_checkout_intents i on i.payment_id = issue.payment_id
      left join payments.payment_transactions t on t.provider = 'moyasar'
        and t.provider_reference = issue.payment_id::text
      left join orders.orders o on o.id = t.order_id
    where issue.resolved_at is null
  )
  select coalesce(jsonb_agg(to_jsonb(q) order by q.updated_at desc),'[]'::jsonb)
    into v_result
    from (select * from queue where identity.can_manage_branch(branch_id)
      order by updated_at desc limit 200) q;
  return v_result;
end;
$fn$;
revoke all on function public.admin_moyasar_reliability_queue()
  from public,anon;
grant execute on function public.admin_moyasar_reliability_queue()
  to authenticated;

create or replace function public.customer_moyasar_attempts()
returns jsonb
language plpgsql security definer set search_path = ''
as $fn$
declare v_user_id uuid := auth.uid(); v_result jsonb;
begin
  if v_user_id is null or auth.role() <> 'authenticated' then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  with attempts as (
    select i.payment_id,i.status,i.order_id,null::uuid subscription_id,
      i.amount,i.currency_code,i.created_at,'checkout'::text kind,
      i.checkout_key
    from public.moyasar_checkout_intents i
    where i.user_id = v_user_id and (i.created_at > now() - interval '30 days'
      or i.status in ('pending','captured','refunding'))
    union all
    select t.provider_reference::uuid,
      case when t.status = 'captured' and
        (o.payment_status = 'paid' or s.status = 'active')
        then 'finalized' else t.status end,
      t.order_id,t.subscription_id,
      t.amount,t.currency_code,t.created_at,'target',null::text
    from payments.payment_transactions t
      left join orders.orders o on o.id = t.order_id
      left join subscriptions.subscriptions s on s.id = t.subscription_id
    where t.provider = 'moyasar'
      and t.provider_reference ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
      and (t.created_at > now() - interval '30 days'
        or t.status in ('pending','authorized','captured'))
      and (o.user_id = v_user_id or s.user_id = v_user_id)
  )
  select coalesce(jsonb_agg(to_jsonb(a) order by a.created_at desc),'[]'::jsonb)
    into v_result from (select * from attempts
      order by case when status in ('pending','authorized','captured','refunding')
        then 0 else 1 end, created_at desc limit 100) a;
  return v_result;
end;
$fn$;
revoke all on function public.customer_moyasar_attempts() from public,anon;
grant execute on function public.customer_moyasar_attempts() to authenticated;

-- Reuse existing cancellation bookkeeping after an independently confirmed
-- full refund, even if the original staff request disappeared.
create or replace function public.finalize_moyasar_refunded_order(p_refund_id uuid)
returns jsonb
language plpgsql security definer set search_path = ''
as $fn$
declare
  v_refund payments.payment_refunds%rowtype;
  v_order orders.orders%rowtype;
  v_previous_sub text := current_setting('request.jwt.claim.sub', true);
begin
  if auth.role() <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;
  select * into v_refund from payments.payment_refunds
   where id = p_refund_id and provider = 'moyasar' for update;
  if not found or v_refund.status <> 'succeeded' then
    raise exception 'confirmed Moyasar refund required' using errcode = '23514';
  end if;
  select * into v_order from orders.orders where id = v_refund.order_id for update;
  if not found or v_order.refund_status <> 'refunded' or v_order.user_id is null then
    raise exception 'fully refunded customer order required' using errcode = '23514';
  end if;
  if v_order.status = 'cancelled' then
    return jsonb_build_object('status','cancelled','reused',true);
  end if;
  perform set_config('request.jwt.claim.sub',v_order.user_id::text,true);
  perform orders.cancel_order(v_order.id,'Cancelled after confirmed Moyasar refund');
  perform set_config('request.jwt.claim.sub',coalesce(v_previous_sub,''),true);
  return jsonb_build_object('status','cancelled','reused',false);
end;
$fn$;
revoke all on function public.finalize_moyasar_refunded_order(uuid)
  from public,anon,authenticated;
grant execute on function public.finalize_moyasar_refunded_order(uuid)
  to service_role;

-- Normalize older Moyasar refund claims that may have inherited the original
-- shared-ledger 'tap' default. Later migrations set the default to 'moyasar'.
create or replace function public.identify_moyasar_refund(p_refund_id uuid)
returns void
language plpgsql security definer set search_path = ''
as $fn$
begin
  if auth.role() <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;
  update payments.payment_refunds r set provider = 'moyasar'
    from payments.payment_transactions t
   where r.id = p_refund_id and t.id = r.payment_transaction_id
     and t.provider = 'moyasar' and r.provider in ('tap','moyasar');
  if not found then
    raise exception 'Moyasar refund claim not found' using errcode = 'P0002';
  end if;
end;
$fn$;
revoke all on function public.identify_moyasar_refund(uuid)
  from public,anon,authenticated;
grant execute on function public.identify_moyasar_refund(uuid)
  to service_role;

create or replace function public.mark_moyasar_refund_dispatched(p_refund_id uuid)
returns void
language plpgsql security definer set search_path = ''
as $fn$
begin
  if auth.role() <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;
  update payments.payment_refunds r
     set provider_metadata = r.provider_metadata ||
       jsonb_build_object('request_started',true)
   where r.id=p_refund_id and r.provider='moyasar' and r.status='pending';
  if not found then
    raise exception 'pending Moyasar refund required' using errcode = '23514';
  end if;
end;
$fn$;
revoke all on function public.mark_moyasar_refund_dispatched(uuid)
  from public,anon,authenticated;
grant execute on function public.mark_moyasar_refund_dispatched(uuid)
  to service_role;

create or replace function public.admin_prepare_moyasar_partial_refund(p_order_id uuid)
returns jsonb
language plpgsql security definer set search_path = ''
as $fn$
declare
  v_order orders.orders%rowtype;
  v_tx payments.payment_transactions%rowtype;
  v_refunded numeric(12,2);
begin
  if not identity.is_staff() or not identity.has_permission('orders.cancel') then
    raise exception 'refund permission required' using errcode = '42501';
  end if;
  select * into v_order from orders.orders where id=p_order_id for update;
  if not found or not identity.can_manage_branch(v_order.branch_id) then
    raise exception 'order not found for this branch' using errcode = '42501';
  end if;
  if v_order.status = 'cancelled' or v_order.payment_status <> 'paid' then
    raise exception 'paid order required for partial refund' using errcode = '23514';
  end if;
  select * into v_tx from payments.payment_transactions
   where order_id = v_order.id and provider = 'moyasar' and status = 'captured'
   order by created_at desc limit 1 for update;
  if not found or v_tx.currency_code <> 'SAR' then
    raise exception 'captured SAR Moyasar payment required' using errcode = '23514';
  end if;
  if exists (select 1 from payments.payment_refunds r
      where r.payment_transaction_id=v_tx.id and r.status in ('pending','unknown')) then
    raise exception 'previous refund outcome is unresolved' using errcode = '23514';
  end if;
  select coalesce(sum(confirmed_amount),0) into v_refunded
    from payments.payment_refunds
   where payment_transaction_id=v_tx.id and status='succeeded';
  if v_refunded >= v_tx.amount then
    raise exception 'no refundable balance' using errcode = '23514';
  end if;
  return jsonb_build_object(
    'transaction_id',v_tx.id,'provider_reference',v_tx.provider_reference,
    'transaction_amount',v_tx.amount,'prior_refunded',v_refunded,
    'remaining_amount',v_tx.amount-v_refunded,'currency_code',v_tx.currency_code,
    'order_id',v_order.id
  );
end;
$fn$;
revoke all on function public.admin_prepare_moyasar_partial_refund(uuid)
  from public,anon;
grant execute on function public.admin_prepare_moyasar_partial_refund(uuid)
  to authenticated;

-- Cron invokes a read/reconcile-only Edge Function. Deployment must supply
-- core.app_settings.moyasar_reconcile_url and Vault secret
-- moyasar_reconcile_token before this job can run successfully.
create or replace function public.dispatch_moyasar_reconciliation()
returns boolean
language plpgsql security definer set search_path = ''
as $fn$
declare v_url text; v_token text;
begin
  select value #>> '{}' into v_url from core.app_settings
   where key = 'moyasar_reconcile_url';
  select decrypted_secret into v_token from vault.decrypted_secrets
   where name = 'moyasar_reconcile_token' order by created_at desc limit 1;
  if v_url is null or v_url !~ '^https://[a-z0-9-]+[.]supabase[.]co/functions/v1/moyasar-reconcile$'
     or v_token is null or length(v_token) < 32 then
    return false;
  end if;
  perform net.http_post(url := v_url, body := '{}'::jsonb,
    headers := jsonb_build_object('Content-Type','application/json',
      'x-reconcile-secret',v_token), timeout_milliseconds := 10000);
  return true;
end;
$fn$;
revoke all on function public.dispatch_moyasar_reconciliation()
  from public,anon,authenticated;
do $job$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.schedule('moyasar-reconcile-every-five-minutes',
      '*/5 * * * *', 'select public.dispatch_moyasar_reconciliation();');
  end if;
end;
$job$;

notify pgrst, 'reload schema';
commit;
