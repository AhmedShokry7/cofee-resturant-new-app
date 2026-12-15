-- Safe local rollback for the not-yet-hosted Control Center migration.
-- Refuses to erase any control history or operational telemetry.
begin;
set local lock_timeout='2s';
set local statement_timeout='15s';

do $guard$
begin
 if exists(select from payments.moyasar_payment_control where suspended) or
    exists(select from payments.moyasar_payment_control_audit) or
    exists(select from payments.moyasar_webhook_receipts) or
    exists(select from payments.moyasar_worker_runs) then
   raise exception 'rollback refused: operational state or history must be preserved';
 end if;
 if exists(select from identity.role_permissions rp join identity.permissions p on p.id=rp.permission_id
   where p.code in ('payments.methods.configure','payments.suspension.manage','payments.config.read')) then
   raise exception 'rollback refused: new permissions are assigned to roles';
 end if;
end $guard$;

select cron.unschedule(jobid) from cron.job
 where jobname in ('moyasar-webhook-receipt-retention','moyasar-worker-telemetry-retention');

drop trigger if exists moyasar_checkout_suspension_guard on public.moyasar_checkout_intents;
drop trigger if exists moyasar_target_suspension_guard on payments.payment_transactions;
drop function if exists payments.guard_moyasar_payment_entry();

drop function if exists public.admin_moyasar_control_status_v2();
drop function if exists public.admin_moyasar_webhook_health();
drop function if exists public.admin_moyasar_worker_health();
drop function if exists payments.next_cron_occurrence(text,timestamptz);
drop function if exists payments.cron_field_matches(text,integer,integer,integer);
drop function if exists public.prune_moyasar_worker_runs();
drop function if exists public.finish_moyasar_worker_run(uuid,text,integer,text);
drop function if exists public.start_moyasar_worker_run(text);
drop function if exists public.prune_moyasar_webhook_receipts();
drop function if exists public.finish_moyasar_webhook_receipt_v2(bigint,uuid,text,text,text,integer);
drop function if exists public.finish_moyasar_webhook_receipt(bigint,text,text,text,integer);
drop function if exists public.record_moyasar_webhook_receipt(text,text,text,uuid);
drop function if exists public.admin_moyasar_control_audit(bigint);
drop function if exists public.admin_set_moyasar_method(text,boolean,text,boolean);
drop function if exists public.moyasar_payment_entry_gate();
drop function if exists public.admin_set_moyasar_suspension(boolean,text,boolean);

drop table payments.moyasar_worker_runs;
drop table payments.moyasar_webhook_receipts;
drop table payments.moyasar_payment_control_audit;
drop table payments.moyasar_payment_control;
-- Permission catalogue rows are inert without grants. Preserve them because
-- ON CONFLICT cannot distinguish rows created by this migration from rows
-- that were already present before it ran.

notify pgrst,'reload schema';
commit;
