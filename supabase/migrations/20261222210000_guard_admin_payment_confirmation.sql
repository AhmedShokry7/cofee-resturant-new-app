-- Only an outstanding cash pickup can be collected at the counter here.
-- Provider captures, delivery collection, POS and refunds have dedicated RPCs.
begin;
create or replace function public.admin_update_payment_status(
  p_order_id uuid, p_payment_status text
) returns void
language plpgsql security definer set search_path = ''
as $fn$
declare
  v_order orders.orders%rowtype;
begin
  if identity.is_staff() is not true or
     identity.has_permission('orders.status.update') is not true then
    raise exception 'missing permission: orders.status.update' using errcode='42501';
  end if;
  if p_payment_status is null or p_payment_status not in ('unpaid','pending','paid','failed','refunded') then
    raise exception 'invalid payment status' using errcode='22023';
  end if;
  select * into v_order from orders.orders where id=p_order_id for update;
  if not found then raise exception 'order not found' using errcode='P0002'; end if;
  if identity.can_manage_branch(v_order.branch_id) is not true then
    raise exception 'you do not manage this branch' using errcode='42501';
  end if;
  -- Legacy counter orders may already have the transaction. Only repair
  -- a stale flag when a single exact verified cash capture backs the order.
  if p_payment_status='paid' and v_order.payment_status in ('unpaid','pending','paid')
     and v_order.status <> 'cancelled' and v_order.refund_status='none'
     and v_order.fulfillment_type in ('pickup','dine_in')
     and (select count(*) from payments.payment_transactions where order_id=p_order_id)=1
     and exists (
       select 1 from payments.payment_transactions t
       join payments.payment_methods m on m.id=t.method_id and m.code='cash' and not m.is_online
       where t.order_id=p_order_id and t.provider='pos_counter'
         and t.status='captured' and t.verified_by_server and t.amount=v_order.grand_total
         and t.currency_code=v_order.currency_code and t.refund_status='none'
         and (v_order.payment_method_id is null or t.method_id=v_order.payment_method_id)
     ) then
    update orders.orders set payment_status='paid',updated_at=now()
      where id=p_order_id and payment_status <> 'paid';
    return;
  end if;
  if p_payment_status is distinct from 'paid'
     or v_order.fulfillment_type is distinct from 'pickup'
     or v_order.order_source is distinct from 'online'
     or v_order.status = 'cancelled'
     or v_order.refund_status is distinct from 'none'
     or not exists (select 1 from payments.payment_methods
                    where id=v_order.payment_method_id and code='cash' and not is_online)
  then
    raise exception 'use the dedicated payment or refund workflow' using errcode='42501';
  end if;
  if v_order.payment_status not in ('unpaid','pending')
     or exists (select 1 from payments.payment_transactions where order_id=p_order_id)
  then
    raise exception 'payment requires reconciliation' using errcode='42501';
  end if;
  insert into payments.payment_transactions(
    order_id,method_id,provider,provider_reference,amount,currency_code,
    status,paid_at,verified_by_server
  ) values (
    p_order_id,v_order.payment_method_id,'pos_counter','pickup:'||p_order_id::text,
    v_order.grand_total,v_order.currency_code,'captured',now(),true
  );
  update orders.orders set payment_status='paid',updated_at=now() where id=p_order_id;
end;
$fn$;
revoke all on function public.admin_update_payment_status(uuid,text) from public,anon;
grant execute on function public.admin_update_payment_status(uuid,text) to authenticated;

-- Preserve the installed branch checks and order projection. Fail on drift
-- rather than overwriting newer fields with a historical function body.
do $migration$
declare
  v_source text := pg_get_functiondef('public.admin_orders()'::regprocedure);
  v_anchor text := $anchor$'payment_method_id', o.payment_method_id,$anchor$;
begin
  if position(v_anchor in v_source)=0 or position('payment_method_code' in v_source)>0
     or position('identity.can_manage_branch' in v_source)=0 then
    raise exception 'review admin_orders projection before migration';
  end if;
  execute replace(v_source,v_anchor,v_anchor || $extra$
      'payment_method_code', pm.code,
      'can_collect_pickup_cash', coalesce(pm.code='cash' and not pm.is_online
        and o.fulfillment_type='pickup' and o.order_source='online'
        and o.status <> 'cancelled' and o.refund_status='none' and o.payment_status in ('unpaid','pending')
        and not exists (select 1 from payments.payment_transactions t where t.order_id=o.id),false),$extra$);
end;
$migration$;
notify pgrst, 'reload schema';
commit;
