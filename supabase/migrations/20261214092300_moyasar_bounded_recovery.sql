-- Lease in a short transaction. A crashed worker does not need to unlock anything.
create table payments.moyasar_recovery_schedule (
  kind text not null, entity_id uuid not null, payment_id uuid not null,
  phase text not null, attempts integer not null check (attempts between 0 and 8),
  lease_until timestamptz not null, due_at timestamptz not null,
  primary key(kind,entity_id)
);
create index moyasar_schedule_payment on payments.moyasar_recovery_schedule(payment_id);
alter table payments.moyasar_recovery_schedule enable row level security;
revoke all on payments.moyasar_recovery_schedule from public,anon,authenticated;
alter table public.moyasar_reconciliation_issues
  drop constraint moyasar_reconciliation_issues_kind_check,
  add constraint moyasar_reconciliation_issues_kind_check check (kind in
  ('provider_unavailable','payment_mismatch','paid_unfinalized','target_finalization_failed',
   'refund_unconfirmed','unexpected_refund','refund_finalization_failed','retry_exhausted'));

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
      (r.provider_metadata->>'request_started') = 'true',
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
  ), due as (
    select c.*, case when s.phase = c.status then s.attempts else 0 end tries
      from candidates c left join payments.moyasar_recovery_schedule s
        on s.kind=c.kind and s.entity_id=c.entity_id
     where s.entity_id is null or (s.lease_until <= now()
       and (s.phase <> c.status or s.due_at <= now()))
  ), exhausted as (
    insert into public.moyasar_reconciliation_issues(payment_id,kind)
    select distinct payment_id,'retry_exhausted' from due where tries >= 8
    on conflict(payment_id,kind) do update set resolved_at=null,last_seen_at=now()
      where moyasar_reconciliation_issues.resolved_at is not null
  ), batch as (
    select * from due where tries < 8 order by created_at,kind,entity_id limit p_limit
  ), claimed as (
    insert into payments.moyasar_recovery_schedule as s
      (kind,entity_id,payment_id,phase,attempts,lease_until,due_at)
    select kind,entity_id,payment_id,status,tries+1,now()+interval '4 minutes',
      now()+interval '5 minutes' * least(12,1 << tries)
      from batch order by kind,entity_id
    on conflict(kind,entity_id) do update set
      attempts=excluded.attempts,phase=excluded.phase,
      lease_until=excluded.lease_until,due_at=excluded.due_at
    where s.lease_until <= now() and (s.phase<>excluded.phase or s.due_at<=now())
    returning kind,entity_id
  )
  select coalesce(jsonb_agg(to_jsonb(b)-'tries'),'[]'::jsonb) into v_result
    from batch b join claimed using(kind,entity_id);
  return v_result;
end;
$fn$;

create or replace function public.admin_request_moyasar_recheck(p_payment_id uuid)
returns boolean language plpgsql security definer set search_path = ''
as $fn$
declare v_branch uuid; v_found boolean := false;
begin
  if not identity.is_staff() or not identity.has_permission('payments.read') then
    raise exception 'payments.read required' using errcode='42501';
  end if;
  select (i.checkout_payload->>'branch_id')::uuid into v_branch
    from public.moyasar_checkout_intents i where i.payment_id=p_payment_id;
  if found then v_found := true; end if;
  if not v_found then
    select o.branch_id into v_branch
      from payments.payment_transactions t
      left join orders.orders o on o.id=t.order_id
      where t.provider='moyasar' and t.provider_reference=p_payment_id::text
      limit 1;
    if found then v_found := true; end if;
  end if;
  if not v_found then
    if not exists(select 1 from public.moyasar_reconciliation_issues
        where payment_id=p_payment_id) then
      raise exception 'payment not found' using errcode='P0002';
    end if;
    if not identity.manages_all_branches() then
      raise exception 'global payment review required' using errcode='42501';
    end if;
  elsif not identity.can_manage_branch(v_branch) then
    raise exception 'payment branch access denied' using errcode='42501';
  end if;
  update public.moyasar_checkout_intents set last_reconciled_at=null
    where payment_id=p_payment_id;
  update payments.payment_transactions set last_reconciled_at=null
    where provider='moyasar' and provider_reference=p_payment_id::text;
  update payments.payment_refunds r set last_reconciled_at=null
    from payments.payment_transactions t
    where r.payment_transaction_id=t.id and t.provider='moyasar'
      and t.provider_reference=p_payment_id::text;
  update payments.moyasar_recovery_schedule set attempts=0,due_at=now()
    where payment_id=p_payment_id;
  update public.moyasar_reconciliation_issues set resolved_at=now()
    where payment_id=p_payment_id and kind='retry_exhausted' and resolved_at is null;
  perform identity.audit('payments.moyasar_recheck_requested','payment',
    p_payment_id,null,null,v_branch);
  return true;
end;
$fn$;
