-- Staff-only, branch-scoped preparation for a full Moyasar order refund.
-- Provider calls remain in the Edge Function; cancellation happens only after
-- Moyasar confirms the full refund.
alter table payments.payment_refunds alter column provider set default 'moyasar';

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
    raise exception 'missing permission: orders.cancel' using errcode = '42501';
  end if;
  select * into v_order from orders.orders where id=p_order_id for update;
  if not found then raise exception 'order not found' using errcode='P0002'; end if;
  if not identity.can_manage_branch(v_order.branch_id) then
    raise exception 'not permitted for this branch' using errcode='42501';
  end if;
  if v_order.payment_status not in ('paid','authorized','refunded') or v_order.status in ('cancelled','completed') then
    raise exception 'order is not eligible for paid cancellation' using errcode='23514';
  end if;
  if not exists (select 1 from orders.status_transitions t where t.from_status=v_order.status and t.to_status='cancelled' and t.is_allowed) then
    raise exception 'an order in status % can no longer be cancelled', v_order.status using errcode='23514';
  end if;
  select * into v_tx from payments.payment_transactions t
   where t.order_id=v_order.id and t.provider='moyasar' and t.status in ('captured','refunded')
   order by t.created_at desc limit 1 for update;
  if not found or nullif(v_tx.provider_reference,'') is null then
    raise exception 'captured Moyasar payment not found' using errcode='23514';
  end if;
  if (v_order.payment_status <> 'refunded') and (v_order.refund_status in ('pending','unknown') or v_tx.refund_status in ('pending','unknown')) then
    raise exception 'refund is already pending; reconcile it before retrying' using errcode='23514';
  end if;
  select greatest(v_tx.amount - coalesce(sum(confirmed_amount),0), 0)
    into v_refundable from payments.payment_refunds
   where payment_transaction_id=v_tx.id and status='succeeded';
  if v_refundable <= 0 and v_order.payment_status <> 'refunded' then
    raise exception 'no refundable balance remains' using errcode='23514';
  end if;
  return jsonb_build_object('transaction_id',v_tx.id,'amount',v_refundable,
    'currency_code',v_tx.currency_code,'provider_reference',v_tx.provider_reference,
    'order_id',v_order.id,'order_number',v_order.order_number);
end;
$fn$;
revoke all on function public.admin_prepare_order_refund(uuid) from public, anon;
grant execute on function public.admin_prepare_order_refund(uuid) to authenticated;
