-- Rebind Zurich's inert background service routing before cutover.  The exact
-- old/new values are preconditions so this cannot silently rewrite unrelated
-- customer configuration.  Jobs remain inactive and worker tickets are reset.
begin;
set local lock_timeout = '3s';
set local statement_timeout = '30s';

do $migration$
declare
  v_definition text;
  v_source constant text := 'webzzasosevzymftgszn';
  v_destination constant text := 'rvmrcmxktkfjaknohopv';
begin
  if (select count(*) from cron.job) <> 14
     or exists (select 1 from cron.job where active) then
    raise exception 'Zurich cron set changed or contains an active job';
  end if;

  if (select count(*) from payments.moyasar_worker_dispatch
       where worker in ('reconcile', 'settlement-reconcile')) <> 2
     or exists (select 1 from payments.moyasar_worker_dispatch
       where worker in ('reconcile', 'settlement-reconcile')
         and project_ref not in (v_source, v_destination)) then
    raise exception 'Moyasar worker dispatch rows do not match the expected Zurich scope';
  end if;

  if (select count(*) from core.app_settings
       where key in ('email_function_url', 'push_function_url')) <> 2
     or exists (select 1 from core.app_settings
       where key = 'email_function_url'
         and value #>> '{}' not in (
           'https://webzzasosevzymftgszn.supabase.co/functions/v1/send-email',
           'https://rvmrcmxktkfjaknohopv.supabase.co/functions/v1/send-email'))
     or exists (select 1 from core.app_settings
       where key = 'push_function_url'
         and value #>> '{}' not in (
           'https://webzzasosevzymftgszn.supabase.co/functions/v1/send-push',
           'https://rvmrcmxktkfjaknohopv.supabase.co/functions/v1/send-push')) then
    raise exception 'Zurich notification endpoint settings changed from the expected migration values';
  end if;

  update core.app_settings
     set value = to_jsonb('https://rvmrcmxktkfjaknohopv.supabase.co/functions/v1/send-email'::text)
   where key = 'email_function_url';
  update core.app_settings
     set value = to_jsonb('https://rvmrcmxktkfjaknohopv.supabase.co/functions/v1/send-push'::text)
   where key = 'push_function_url';
  update payments.moyasar_worker_dispatch
     set project_ref = v_destination,
         enabled = false
   where worker in ('reconcile', 'settlement-reconcile');

  select pg_catalog.pg_get_functiondef(
    'public.admin_ai_learning_scheduler_set_enabled(boolean,text,text)'::regprocedure
  ) into v_definition;
  if pg_catalog.strpos(v_definition, v_source) = 0 then
    if pg_catalog.strpos(v_definition, v_destination) = 0 then
      raise exception 'Admin AI scheduler URL guard is not the expected deployed definition';
    end if;
  else
    v_definition := pg_catalog.replace(v_definition, v_source, v_destination);
    execute v_definition;
  end if;

  if exists (select 1 from cron.job where active)
     or exists (select 1 from payments.moyasar_worker_dispatch
       where worker in ('reconcile', 'settlement-reconcile')
         and (project_ref <> v_destination or enabled))
     or exists (select 1 from core.app_settings
       where key in ('email_function_url', 'push_function_url')
         and value #>> '{}' like '%webzzasosevzymftgszn%')
     or pg_catalog.strpos(pg_catalog.pg_get_functiondef(
       'public.admin_ai_learning_scheduler_set_enabled(boolean,text,text)'::regprocedure
     ), v_source) > 0 then
    raise exception 'Zurich service routing postcondition failed';
  end if;
end;
$migration$;

commit;
