-- Let the existing staff refund preparation identify both provider captures
-- and cashier-confirmed POS captures. The Edge Function handles them through
-- separate paths so counter money is never sent to the Moyasar API.
create or replace function public.admin_prepare_order_refund(p_order_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_order orders.orders%rowtype;
  v_tx payments.payment_transactions%rowtype;
  v_refundable numeric(12,2);
begin
  if not identity.is_staff() or not identity.has_permission('orders.cancel') then
    raise exception 'missing permission: orders.cancel' using errcode='42501';
  end if;
  select * into v_order from orders.orders where id=p_order_id for update;
  if not found then raise exception 'order not found' using errcode='P0002'; end if;
  if not identity.can_manage_branch(v_order.branch_id) then
    raise exception 'not permitted for this branch' using errcode='42501';
  end if;
  if v_order.payment_status not in ('paid','authorized','refunded')
     or v_order.status in ('cancelled','completed') then
    raise exception 'order is not eligible for paid cancellation' using errcode='23514';
  end if;
  if not exists (
    select 1 from orders.status_transitions t
     where t.from_status=v_order.status and t.to_status='cancelled' and t.is_allowed
  ) then
    raise exception 'an order in status % can no longer be cancelled', v_order.status
      using errcode='23514';
  end if;
  select * into v_tx from payments.payment_transactions t
   where t.order_id=v_order.id
     and t.provider in ('moyasar','pos_counter')
     and t.status in ('captured','refunded')
   order by case when t.provider='moyasar' then 0 else 1 end, t.created_at desc
   limit 1 for update;
  if not found then
    raise exception 'captured payment transaction not found' using errcode='23514';
  end if;
  if v_tx.provider='pos_counter' and (
    select count(*) from payments.payment_transactions t
     where t.order_id=v_order.id and t.provider='pos_counter' and t.status='captured'
  ) > 1 then
    raise exception 'split POS tenders must be refunded separately' using errcode='23514';
  end if;
  if v_order.refund_status in ('pending','unknown')
     or v_tx.refund_status in ('pending','unknown') then
    raise exception 'refund is already pending; reconcile it before retrying' using errcode='23514';
  end if;
  select greatest(v_tx.amount - coalesce(sum(confirmed_amount),0), 0)
    into v_refundable from payments.payment_refunds
   where payment_transaction_id=v_tx.id and status='succeeded';
  if v_refundable <= 0 and v_order.payment_status <> 'refunded' then
    raise exception 'no refundable balance remains' using errcode='23514';
  end if;
  return jsonb_build_object(
    'transaction_id',v_tx.id,'amount',v_refundable,
    'currency_code',v_tx.currency_code,'provider_reference',v_tx.provider_reference,
    'provider',v_tx.provider,'order_id',v_order.id,'order_number',v_order.order_number
  );
end;
$fn$;
revoke all on function public.admin_prepare_order_refund(uuid) from public, anon;
grant execute on function public.admin_prepare_order_refund(uuid) to authenticated;

-- A POS counter refund is recorded only after staff explicitly confirms that
-- the money was returned in person. This transaction both writes the durable
-- refund ledger entry and marks the captured counter tender as refunded.
create or replace function public.admin_complete_pos_counter_refund(
  p_order_id uuid,
  p_transaction_id uuid,
  p_amount numeric,
  p_reason text,
  p_idempotency_key text,
  p_staff_user_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_order orders.orders%rowtype;
  v_tx payments.payment_transactions%rowtype;
  v_refund payments.payment_refunds%rowtype;
  v_total numeric(12,2);
  v_id uuid;
begin
  if p_order_id is null or p_transaction_id is null or p_staff_user_id is null
     or p_amount is null or p_amount <= 0 or p_amount <> round(p_amount,2)
     or nullif(btrim(coalesce(p_idempotency_key,'')),'') is null
     or nullif(btrim(coalesce(p_reason,'')),'') is null then
    raise exception 'invalid POS refund request' using errcode='22023';
  end if;
  select * into v_order from orders.orders where id=p_order_id for update;
  if not found then raise exception 'order not found' using errcode='P0002'; end if;
  select * into v_tx from payments.payment_transactions
   where id=p_transaction_id and order_id=p_order_id for update;
  if not found or v_tx.provider <> 'pos_counter' then
    raise exception 'POS counter payment not found' using errcode='23514';
  end if;
  select * into v_refund from payments.payment_refunds
   where payment_transaction_id=v_tx.id and idempotency_key=p_idempotency_key;
  if found then
    if v_refund.status <> 'succeeded' then
      raise exception 'POS refund already exists and needs reconciliation' using errcode='23514';
    end if;
    return jsonb_build_object('ok',true,'refund_id',v_refund.id,'reused',true);
  end if;
  if v_tx.status <> 'captured' or v_order.status in ('cancelled','completed') then
    raise exception 'POS payment is no longer refundable' using errcode='23514';
  end if;
  select coalesce(sum(confirmed_amount),0) into v_total
    from payments.payment_refunds
   where payment_transaction_id=v_tx.id and status='succeeded';
  if v_total + p_amount > v_tx.amount then
    raise exception 'refund exceeds remaining POS payment' using errcode='23514';
  end if;
  insert into payments.payment_refunds (
    payment_transaction_id,order_id,provider,idempotency_key,requested_amount,
    confirmed_amount,currency_code,reason,status,requested_by,completed_at,
    provider_metadata
  ) values (
    v_tx.id,v_order.id,'pos_counter',p_idempotency_key,p_amount,p_amount,
    v_tx.currency_code,left(btrim(p_reason),500),'succeeded',p_staff_user_id,now(),
    jsonb_build_object('method','staff_confirmed_in_person')
  ) returning id into v_id;
  update payments.payment_transactions
     set status=case when v_total + p_amount = v_tx.amount then 'refunded' else 'captured' end,
         refund_status=case when v_total + p_amount = v_tx.amount then 'refunded' else 'partially_refunded' end,
         refunded_at=case when v_total + p_amount = v_tx.amount then now() else null end
   where id=v_tx.id;
  update orders.orders
     set refund_status=case when v_total + p_amount = v_tx.amount then 'refunded' else 'partially_refunded' end,
         payment_status=case when v_total + p_amount = v_tx.amount then 'refunded' else payment_status end
   where id=v_order.id;
  return jsonb_build_object('ok',true,'refund_id',v_id,'reused',false);
end;
$fn$;
revoke all on function public.admin_complete_pos_counter_refund(uuid,uuid,numeric,text,text,uuid)
  from public, anon, authenticated;
grant execute on function public.admin_complete_pos_counter_refund(uuid,uuid,numeric,text,text,uuid)
  to service_role;

notify pgrst, 'reload schema';
