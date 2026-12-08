-- Claim the captured checkout intent before sending a compensating refund.
-- This serializes the provider side effect against finalize_moyasar_checkout.
begin;

alter table public.moyasar_checkout_intents
  drop constraint if exists moyasar_checkout_intents_status_check;
alter table public.moyasar_checkout_intents
  add constraint moyasar_checkout_intents_status_check
  check (status in (
    'pending', 'captured', 'failed', 'refunding', 'refunded', 'finalized'
  ));

drop index if exists public.uq_moyasar_checkout_active_key;
create unique index uq_moyasar_checkout_active_key
  on public.moyasar_checkout_intents(user_id, checkout_key)
  where status in ('pending', 'captured', 'refunding', 'finalized');

create or replace function public.claim_moyasar_checkout_refund(
  p_payment_id uuid
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_intent public.moyasar_checkout_intents%rowtype;
begin
  if auth.role() <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;
  if p_payment_id is null then
    raise exception 'payment id is required' using errcode = '22023';
  end if;

  select * into v_intent
    from public.moyasar_checkout_intents
   where payment_id = p_payment_id
   for update;
  if not found or v_intent.status <> 'captured' or v_intent.order_id is not null then
    return false;
  end if;

  update public.moyasar_checkout_intents
     set status = 'refunding', updated_at = now()
   where payment_id = p_payment_id
     and status = 'captured'
     and order_id is null;
  return found;
end;
$fn$;

create or replace function public.complete_moyasar_checkout_refund(
  p_payment_id uuid
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_intent public.moyasar_checkout_intents%rowtype;
begin
  if auth.role() <> 'service_role' then
    raise exception 'service role required' using errcode = '42501';
  end if;
  if p_payment_id is null then
    raise exception 'payment id is required' using errcode = '22023';
  end if;

  select * into v_intent
    from public.moyasar_checkout_intents
   where payment_id = p_payment_id
   for update;
  if not found then
    return false;
  end if;
  if v_intent.status = 'refunded' then
    return true;
  end if;
  if v_intent.status <> 'refunding' or v_intent.order_id is not null then
    raise exception 'checkout refund is not pending' using errcode = '23514';
  end if;

  update public.moyasar_checkout_intents
     set status = 'refunded', updated_at = now()
   where payment_id = p_payment_id
     and status = 'refunding'
     and order_id is null;
  return found;
end;
$fn$;

revoke all on function public.claim_moyasar_checkout_refund(uuid)
  from public, anon, authenticated;
grant execute on function public.claim_moyasar_checkout_refund(uuid)
  to service_role;
revoke all on function public.complete_moyasar_checkout_refund(uuid)
  from public, anon, authenticated;
grant execute on function public.complete_moyasar_checkout_refund(uuid)
  to service_role;

comment on function public.claim_moyasar_checkout_refund(uuid) is
  'Atomically reserve a captured checkout for a Moyasar refund, preventing order finalization from racing the provider refund.';
comment on function public.complete_moyasar_checkout_refund(uuid) is
  'Mark a claimed checkout refunded only after Moyasar confirms the full refund.';

notify pgrst, 'reload schema';
commit;
