-- Rollback-only contract checks for the server-side refund allocation engine.
\set ON_ERROR_STOP on
begin;

do $test$
declare v_failed boolean:=false;
begin
 if payments.to_minor(12.34,'SAR')<>1234 or
    payments.to_minor(1.234,'BHD')<>1234 or
    payments.to_minor(12,'JPY')<>12 then
   raise exception 'currency minor-unit conversion mismatch';
 end if;
 begin perform payments.to_minor(1.001,'SAR');
 exception when invalid_parameter_value then v_failed:=true; end;
 if not v_failed then raise exception 'over-precise currency amount was accepted'; end if;
 if not (select relrowsecurity from pg_class where oid='payments.moyasar_order_refund_snapshots'::regclass) or
    has_table_privilege('authenticated','payments.moyasar_order_refund_snapshots','select') or
    has_table_privilege('service_role','payments.refund_allocation_units','select') then
   raise exception 'refund snapshot or allocation ledger is exposed to a client role';
 end if;
 if to_regprocedure('public.admin_moyasar_refund_preview(uuid)') is null or
    to_regprocedure('public.admin_request_moyasar_refund_allocation(uuid,jsonb,boolean,text,uuid,bigint)') is null or
    to_regprocedure('public.admin_refund_allocation_policy(uuid,jsonb)') is null or
    to_regprocedure('public.admin_apply_moyasar_refund_effects(uuid)') is null then
   raise exception 'refund allocation RPC is missing';
 end if;
 if position('unallocated_prior_refund' in pg_get_functiondef(
      'public.admin_moyasar_refund_preview(uuid)'::regprocedure))=0 or
    position('prior refund has no item allocation' in pg_get_functiondef(
      'public.admin_request_moyasar_refund_allocation(uuid,jsonb,boolean,text,uuid,bigint)'::regprocedure))=0 then
   raise exception 'snapshot orders with unallocated historical refunds are not routed to manual review';
 end if;
 if not (select condeferrable and condeferred from pg_constraint
     where conrelid='payments.refund_allocation_units'::regclass
       and conname='refund_allocation_units_review_id_fkey') then
   raise exception 'allocation reservation foreign key does not support atomic review creation';
 end if;
 if not exists (
   select 1 from pg_index i
   join pg_class c on c.oid=i.indexrelid
   where i.indrelid='payments.refund_reviews'::regclass
     and c.relname='refund_one_review' and i.indisunique
     and position('refund_id IS NULL' in pg_get_expr(i.indpred,i.indrelid))>0
     and position('pending' in pg_get_expr(i.indpred,i.indrelid))>0
     and position('approved' in pg_get_expr(i.indpred,i.indrelid))>0
     and position('automatic' in pg_get_expr(i.indpred,i.indrelid))>0
 ) then
   raise exception 'refund retry slot is not limited to unresolved pre-dispatch reviews';
 end if;
 if not (select relrowsecurity from pg_class where oid='payments.refund_allocation_loyalty_effects'::regclass) or
    not (select relrowsecurity from pg_class where oid='payments.refund_allocation_inventory_effects'::regclass) or
    has_table_privilege('authenticated','payments.refund_financial_adjustments','select') or
    has_table_privilege('authenticated','payments.refund_allocation_effects','select') then
   raise exception 'refund effect ledgers are directly exposed';
 end if;
 raise notice 'PASS: refund allocation currency precision, RPC presence, client isolation and atomic reservation contract';
end $test$;

rollback;
