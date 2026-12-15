begin;
set local lock_timeout='2s';
set local statement_timeout='12s';

create or replace function public.admin_moyasar_control_status()
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
declare result jsonb;
begin
 if identity.is_staff() is not true or
    identity.has_permission('payments.read') is not true then
   raise exception 'payments.read required' using errcode='42501';
 end if;
 select jsonb_build_object(
  'configuration',jsonb_build_object(
    'mode','not exposed to Admin RPC',
    'source','Moyasar Edge Function runtime configuration',
    'secret_values_exposed',false,
    'available_methods',coalesce((select jsonb_agg(jsonb_build_object(
      'code',m.code,'active',m.is_active,'online',m.is_online,
      'requires_saved_card',m.requires_saved_card) order by m.sort_order,m.code)
      from payments.payment_methods m),'[]'::jsonb)),
  'workers',coalesce((select jsonb_agg(jsonb_build_object(
    'worker',w.worker,'enabled',w.enabled,'last_dispatch',w.issued_at,
    'ticket_consumed',w.consumed_at is not null,'http_status',r.status_code,
    'health',case when not w.enabled then 'disabled'
      when w.issued_at is null then 'enabled; no dispatch recorded'
      when w.consumed_at is not null and r.status_code between 200 and 299 then 'last dispatch succeeded'
      when w.issued_at<now()-interval '4 minutes' then 'dispatch overdue'
      else 'dispatch pending or response unavailable' end)
    order by w.worker)
   from payments.moyasar_worker_dispatch w
   left join net._http_response r on r.id=w.request_id),'[]'::jsonb),
  'webhook',jsonb_build_object(
    'recorded_payment_events',(select count(*) from payments.moyasar_events e
      where (e.branch_id is null and identity.manages_all_branches())
         or identity.can_manage_branch(e.branch_id)),
    'latest_recorded_at',(select max(e.recorded_at) from payments.moyasar_events e
      where (e.branch_id is null and identity.manages_all_branches())
         or identity.can_manage_branch(e.branch_id)),
    'provider_delivery_health','not tracked by a separate webhook receipt table'),
  'notifications',jsonb_build_object(
    'activated',exists(select from payments.moyasar_notification_activation),
    'recorded_events',(select count(*) from payments.moyasar_events e
      where (e.branch_id is null and identity.manages_all_branches())
         or identity.can_manage_branch(e.branch_id)),
    'delivered_events',(select count(*) from payments.moyasar_deliveries d
      join payments.moyasar_events e on e.id=d.event_id
      where (e.branch_id is null and identity.manages_all_branches())
         or identity.can_manage_branch(e.branch_id)),
    'pending_delivery_events',(select count(*) from payments.moyasar_events e
      where ((e.branch_id is null and identity.manages_all_branches())
         or identity.can_manage_branch(e.branch_id))
        and not exists(select from payments.moyasar_deliveries d where d.event_id=e.id))),
  'emergency_suspension',jsonb_build_object(
    'available',false,'reason','No persisted payment-wide suspension control is deployed.'),
  'refund_policy_branches',(select count(*) from payments.refund_policy p
    where identity.can_manage_branch(p.branch_id)),
  'open_recovery_issues',(select count(*) from public.moyasar_reconciliation_issues i
    left join public.moyasar_checkout_intents c on c.payment_id=i.payment_id
    left join payments.payment_transactions t on t.provider='moyasar'
      and t.provider_reference=i.payment_id::text
    left join orders.orders o on o.id=coalesce(c.order_id,t.order_id)
    where i.resolved_at is null and identity.can_manage_branch(
      coalesce((c.checkout_payload->>'branch_id')::uuid,o.branch_id))),
  'open_settlement_issues',(select count(*) from payments.moyasar_settlement_issues i
    where i.resolved_at is null and identity.can_manage_branch(i.branch_id)),
  'financial_records',jsonb_build_object(
    'transactions',(select count(*) from payments.payment_transactions t
      join orders.orders o on o.id=t.order_id where t.provider='moyasar'
       and identity.can_manage_branch(o.branch_id)),
    'refunds',(select count(*) from payments.payment_refunds r
      join payments.payment_transactions t on t.id=r.payment_transaction_id
      join orders.orders o on o.id=t.order_id where r.provider='moyasar'
       and identity.can_manage_branch(o.branch_id)),
    'settlements',(select count(distinct l.settlement_id)
      from payments.moyasar_settlement_lines l
      left join public.moyasar_checkout_intents c on c.payment_id=l.payment_id
      left join payments.payment_transactions t on t.provider='moyasar'
        and t.provider_reference=l.payment_id::text
      left join orders.orders o on o.id=t.order_id
      where identity.can_manage_branch(
        coalesce((c.checkout_payload->>'branch_id')::uuid,o.branch_id)))),
  'live_activation',jsonb_build_object(
    'enabled',false,'available',false,
    'reason','Live activation is intentionally disabled; server runtime mode is not exposed.'),
  'production_readiness',jsonb_build_object(
    'runtime_configuration','not verified through Admin',
    'live_activation','disabled',
    'bank_reconciliation','unavailable',
    'emergency_suspension','unavailable'))
 into result;
 return result;
end $fn$;
revoke all on function public.admin_moyasar_control_status() from public,anon;
grant execute on function public.admin_moyasar_control_status() to authenticated;
notify pgrst,'reload schema';
commit;
