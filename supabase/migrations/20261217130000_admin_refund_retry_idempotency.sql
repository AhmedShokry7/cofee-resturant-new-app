-- Return success for a retry only when the order and payment ledger already
-- prove that the full refund completed and the order was cancelled.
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
  v_confirmed numeric(12,2);
  v_refund_id uuid;
begin
  if not identity.is_staff() or not identity.has_permission('orders.cancel') then
    raise exception 'missing permission: orders.cancel' using errcode='42501';
  end if;
  select * into v_order from orders.orders where id=p_order_id for update;
  if not found then raise exception 'order not found' using errcode='P0002'; end if;
  if not identity.can_manage_branch(v_order.branch_id) then
    raise exception 'not permitted for this branch' using errcode='42501';
  end if;

  if v_order.status='cancelled'
     and v_order.payment_status='refunded'
     and v_order.refund_status='refunded' then
    select * into v_tx from payments.payment_transactions t
     where t.order_id=v_order.id
       and t.provider in ('moyasar','pos_counter')
       and t.status='refunded'
       and t.refund_status='refunded'
     order by case when t.provider='moyasar' then 0 else 1 end, t.created_at desc
     limit 1 for update;
    if found then
      select coalesce(sum(r.confirmed_amount),0)
        into v_confirmed from payments.payment_refunds r
       where r.payment_transaction_id=v_tx.id and r.status='succeeded';
      if v_confirmed=v_tx.amount
         and not exists (
           select 1 from payments.payment_transactions t
            where t.order_id=v_order.id
              and t.provider in ('moyasar','pos_counter')
              and t.status in ('pending','authorized','captured')
         ) then
        select r.id into v_refund_id from payments.payment_refunds r
         where r.payment_transaction_id=v_tx.id and r.status='succeeded'
         order by r.completed_at desc nulls last, r.requested_at desc
         limit 1;
        return jsonb_build_object(
          'transaction_id',v_tx.id,'amount',0,
          'currency_code',v_tx.currency_code,'provider_reference',v_tx.provider_reference,
          'provider',v_tx.provider,'order_id',v_order.id,'order_number',v_order.order_number,
          'refund_id',v_refund_id,'already_refunded',true
        );
      end if;
    end if;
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

notify pgrst, 'reload schema';
