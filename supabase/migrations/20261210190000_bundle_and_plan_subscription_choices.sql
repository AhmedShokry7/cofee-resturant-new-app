-- Bundle recurrence metadata and a customer-selected renewal preference for
-- paid subscription plans. Renewal preferences do not initiate a card charge;
-- the payment provider's recurring-charge worker is a separate integration.

alter table catalog.bundles
  add column if not exists period_type text,
  add column if not exists auto_renew boolean not null default false;

alter table catalog.bundles
  drop constraint if exists ck_bundles_period_type;

alter table catalog.bundles
  add constraint ck_bundles_period_type
  check (period_type is null or period_type in ('daily', 'weekly', 'monthly', 'yearly'));

update catalog.bundles
   set auto_renew = false
 where period_type is null and auto_renew;

create or replace function subscriptions.set_pending_auto_renew(
  p_subscription_id uuid,
  p_enabled boolean
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;

  update subscriptions.subscriptions s
     set auto_renew = coalesce(p_enabled, false)
   where s.id = p_subscription_id
     and s.user_id = v_uid
     and s.status = 'pending_payment'
     and (
       not coalesce(p_enabled, false)
       or exists (
         select 1
           from subscriptions.plans p
          where p.id = s.plan_id
            and p.auto_renew_supported
       )
     );
  if not found then
    raise exception 'subscription not found or auto renewal unavailable'
      using errcode = 'P0002';
  end if;
  return true;
end;
$fn$;

revoke all on function subscriptions.set_pending_auto_renew(uuid, boolean)
  from public, anon;
grant execute on function subscriptions.set_pending_auto_renew(uuid, boolean)
  to authenticated;

create or replace function public.create_pending_subscription_with_preference(
  p_plan_id uuid,
  p_idempotency_key text,
  p_auto_renew boolean
)
returns uuid
language plpgsql
security invoker
set search_path = ''
as $fn$
declare
  v_id uuid;
begin
  v_id := public.create_pending_subscription(p_plan_id, p_idempotency_key);
  perform subscriptions.set_pending_auto_renew(v_id, p_auto_renew);
  return v_id;
end;
$fn$;

revoke all on function public.create_pending_subscription_with_preference(uuid, text, boolean)
  from public, anon;
grant execute on function public.create_pending_subscription_with_preference(uuid, text, boolean)
  to authenticated;

-- Preserve the customer's checked/unchecked choice when the trusted payment
-- callback activates the pending subscription.
create or replace function subscriptions.activate_subscription(
  p_subscription_id uuid,
  p_payment_reference text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_sub subscriptions.subscriptions%rowtype;
  v_plan subscriptions.plans%rowtype;
  v_prev subscriptions.subscriptions%rowtype;
  v_unused integer;
  v_carry integer := 0;
  v_start timestamptz := now();
  v_end timestamptz;
  v_tx payments.payment_transactions%rowtype;
begin
  if coalesce(btrim(p_payment_reference), '') = '' then
    raise exception 'payment reference required' using errcode = '23514';
  end if;

  select * into v_sub
    from subscriptions.subscriptions
   where id = p_subscription_id
   for update;
  if not found then
    raise exception 'subscription not found' using errcode = 'P0002';
  end if;

  if v_sub.status = 'active' and v_sub.payment_reference = p_payment_reference then
    return v_sub.id;
  end if;
  if v_sub.status <> 'pending_payment' then
    raise exception 'subscription is not pending payment' using errcode = '23514';
  end if;

  select * into v_tx
    from payments.payment_transactions
   where subscription_id = v_sub.id
     and provider_reference = p_payment_reference
     and verified_by_server = true
     and status in ('captured', 'authorized')
   limit 1;
  if not found then
    raise exception 'verified payment not found' using errcode = '42501';
  end if;

  select * into v_plan
    from subscriptions.plans
   where id = v_sub.plan_id and is_active and is_for_sale
   for update;
  if not found then
    raise exception 'plan not available' using errcode = 'P0002';
  end if;

  select * into v_prev
    from subscriptions.subscriptions
   where user_id = v_sub.user_id
     and id <> v_sub.id
     and rollover_applied = false
     and status in ('active', 'expired')
   order by ends_at desc nulls last
   limit 1
   for update;
  if found then
    v_unused := greatest(
      v_prev.cups_entitled + v_prev.cups_carried_over
        - v_prev.cups_used - v_prev.cups_reserved,
      0
    );
    v_carry := least(v_unused, v_plan.rollover_cap_cups);
    update subscriptions.subscriptions
       set status = 'expired', rollover_applied = true
     where id = v_prev.id;
  end if;

  v_end := v_start + (v_plan.duration_days || ' days')::interval;
  update subscriptions.subscriptions
     set status = 'active',
         starts_at = v_start,
         ends_at = v_end,
         cups_entitled = v_plan.cups_per_cycle,
         cups_used = 0,
         cups_carried_over = v_carry,
         cups_reserved = 0,
         bonus_balance = case when v_plan.bonus_type = 'none' then 0 else v_plan.bonus_value end,
         bonus_expires_at = case when v_plan.bonus_expires_with_cycle then v_end else null end,
         auto_renew = v_sub.auto_renew and v_plan.auto_renew_supported,
         payment_reference = p_payment_reference,
         rollover_applied = true
   where id = v_sub.id;

  insert into subscriptions.subscription_events (subscription_id, user_id, event_type, payload)
  values (v_sub.id, v_sub.user_id, 'activated', jsonb_build_object('payment', p_payment_reference, 'carry', v_carry));
  return v_sub.id;
end;
$fn$;
