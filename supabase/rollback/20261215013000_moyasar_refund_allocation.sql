begin;
set local lock_timeout='2s';
set local statement_timeout='15s';

do $guard$
begin
 if exists(select from inventory.stock_movements where reference_type='order' and reason='return') or
    exists(select from payments.refund_allocation_effects) or
    exists(select from payments.refund_allocation_loyalty_effects) or
    exists(select from payments.refund_allocation_inventory_effects) or
    exists(select from payments.refund_financial_adjustments) or
    exists(select from payments.refund_allocation_audit) or
    exists(select from payments.refund_allocation_units) or
    exists(select from payments.refund_allocation_plans) or
    exists(select from payments.moyasar_order_refund_snapshots) or
    exists(select from payments.refund_allocation_policies) then
   raise exception 'rollback refused: refund allocation data exists';
 end if;
end $guard$;

drop trigger if exists tr_sync_refund_allocation_result on payments.payment_refunds;
drop trigger if exists tr_sync_refund_allocation_review on payments.refund_reviews;
drop trigger if exists tr_refund_financial_adjustment_immutable on payments.refund_financial_adjustments;
drop trigger if exists tr_refund_allocation_audit_append_only on payments.refund_allocation_audit;
drop trigger if exists tr_capture_moyasar_refund_snapshot on payments.payment_transactions;
drop trigger if exists tr_refund_snapshot_immutable on payments.moyasar_order_refund_snapshots;
drop trigger if exists tr_aa_moyasar_refund_snapshot on public.moyasar_checkout_intents;

create or replace function orders.cancel_order(p_order_id uuid,p_reason text default null)
returns boolean language plpgsql security definer set search_path='' as $fn$
declare v_order orders.orders%rowtype; v_uid uuid:=auth.uid(); v_line record; v_quantity integer;
begin
 select * into v_order from orders.orders where id=p_order_id for update;
 if not found then raise exception 'order % not found',p_order_id using errcode='P0002'; end if;
 if v_order.user_id<>v_uid and not identity.has_permission('orders.cancel') then
   raise exception 'not permitted to cancel this order' using errcode='42501'; end if;
 if v_order.status in ('completed','cancelled') then
   raise exception 'order is already %',v_order.status using errcode='23514'; end if;
 if not exists(select from orders.status_transitions t where t.from_status=v_order.status and t.to_status='cancelled' and t.is_allowed) then
   raise exception 'an order in status % can no longer be cancelled',v_order.status using errcode='23514'; end if;
 if v_order.payment_status in ('paid','authorized') then
   raise exception 'this order was paid: it has to be refunded before it can be cancelled' using errcode='23514'; end if;
 update orders.orders set status='cancelled',cancelled_at=now(),cancel_reason=p_reason where id=p_order_id;
 for v_line in select sm.product_id,sum(sm.quantity_delta)::integer as quantity
   from inventory.stock_movements sm where sm.reference_type='order' and sm.reference_id=p_order_id
    and sm.reason='sale' and sm.quantity_delta<0 group by sm.product_id loop
   v_quantity:=-v_line.quantity;
   update inventory.branch_stock set quantity_on_hand=quantity_on_hand+v_quantity,updated_at=now()
    where branch_id=v_order.branch_id and product_id=v_line.product_id
     and variant_key='00000000-0000-0000-0000-000000000000'::uuid;
   if not found then continue; end if;
   insert into inventory.stock_movements(branch_id,product_id,variant_key,quantity_delta,reason,reference_type,reference_id,actor_user_id,note)
   values(v_order.branch_id,v_line.product_id,'00000000-0000-0000-0000-000000000000'::uuid,
     v_quantity,'cancellation','order',p_order_id,v_uid,p_reason) on conflict do nothing;
 end loop;
 if v_order.loyalty_points_earned>0 then
   perform loyalty.apply_points(v_order.user_id,-v_order.loyalty_points_earned,'refund','order',p_order_id,'points reversed on cancellation');
 end if;
 insert into orders.order_status_history(order_id,from_status,to_status,changed_by,note)
 values(p_order_id,v_order.status,'cancelled',v_uid,p_reason);
 return true;
end $fn$;
revoke all on function orders.cancel_order(uuid,text) from public,anon;
grant execute on function orders.cancel_order(uuid,text) to authenticated,service_role;

drop function if exists payments.sync_refund_allocation_result();
drop function if exists payments.sync_refund_allocation_review();
drop function if exists payments.guard_refund_financial_adjustment();
drop function if exists payments.deny_refund_allocation_audit_mutation();
drop function if exists payments.capture_moyasar_refund_snapshot();
drop function if exists payments.guard_refund_snapshot_immutable();
drop function if exists payments.attach_refund_financial_snapshot();
drop function if exists payments.build_refund_financial_snapshot(jsonb);
drop function if exists payments.to_minor(numeric,text);
drop function if exists payments.currency_minor_digits(text);
drop function if exists public.admin_request_moyasar_refund_allocation(uuid,jsonb,boolean,text,uuid,bigint);
drop function if exists public.admin_moyasar_refund_preview(uuid);
drop function if exists public.admin_refund_allocation_policy(uuid,jsonb);
drop function if exists public.admin_apply_moyasar_refund_effects(uuid);

drop table payments.refund_allocation_effects;
drop table payments.refund_allocation_loyalty_effects;
drop table payments.refund_allocation_inventory_effects;
drop table payments.refund_financial_adjustments;
drop table payments.refund_allocation_audit;
drop table payments.refund_allocation_units;
drop table payments.refund_allocation_plans;
drop table payments.refund_allocation_policies;
drop table payments.moyasar_order_refund_snapshots;
commit;
