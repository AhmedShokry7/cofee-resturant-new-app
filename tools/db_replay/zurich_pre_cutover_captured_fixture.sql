-- Captured-hosted-state fixture for the disposable replay database only.
-- The harness captures pg_cron calls as rows but does not install the
-- 14 pre-cutover Zurich jobs that existed in hosted state. Supply inert rows
-- so the real migration can enforce its exact precondition unchanged.
do $fixture$
declare
  v_expected text[] := array[
    'refresh-materialized-caches',
    'cleanup-expired-rate-limits',
    'subscription-notification-schedule',
    'favorite-discount-notifications',
    'prune-expired-customer-memory',
    'customer-product-subscription-run-schedule',
    'customer-event-reminders',
    'cleanup-catalog-search-rate-limits',
    'moyasar-webhook-receipt-retention',
    'moyasar-worker-telemetry-retention'
  ];
begin
  if (select count(*) from cron.job) <> cardinality(v_expected)
     or exists (select 1 from cron.job where jobname <> all(v_expected))
     or exists (select 1 from unnest(v_expected) expected(name)
                where not exists (select 1 from cron.job where jobname = expected.name)) then
    raise exception 'Zurich captured fixture expected the ten replay-created baseline jobs';
  end if;

  update cron.job set active = false;
  insert into cron.job (jobname, schedule, command, active)
  select format('captured-zurich-inert-%s', lpad(n::text, 2, '0')), '0 0 1 1 *', 'select 1', false
  from generate_series(1, 4) as jobs(n);
end;
$fixture$;

-- The hosted design settings carried this one unavailable source asset; the
-- local baseline migrations do not seed these private settings.
insert into core.app_settings (key, value, value_type, is_public, description)
values
  ('app_design_draft', '{"asset":"https://webzzasosevzymftgszn.supabase.co/storage/v1/object/public/product-images/design/1796903243970155.png"}'::jsonb,
   'json', false, 'Captured pre-cutover design draft'),
  ('app_design_published', '{"asset":"https://webzzasosevzymftgszn.supabase.co/storage/v1/object/public/product-images/design/1796903243970155.png"}'::jsonb,
   'json', false, 'Captured pre-cutover published design')
on conflict (key) do nothing;

-- These rows are hosted operational state, not migration-created state.
-- Recreate their safe, disabled pre-cutover shape in this disposable DB.
do $fixture$
begin
  if (select count(*) from payments.moyasar_worker_dispatch) <> 0 then
    raise exception 'Zurich captured fixture expected no replay-created worker dispatch rows';
  end if;
  insert into payments.moyasar_worker_dispatch (worker, project_ref, enabled)
  values
    ('reconcile', 'webzzasosevzymftgszn', false),
    ('settlement-reconcile', 'webzzasosevzymftgszn', false);

  insert into core.app_settings (key, value, value_type, is_public, description)
  values (
    'email_function_url',
    to_jsonb('https://webzzasosevzymftgszn.supabase.co/functions/v1/send-email'::text),
    'string', false, 'Captured pre-cutover email function URL'
  )
  on conflict (key) do nothing;
end;
$fixture$;
