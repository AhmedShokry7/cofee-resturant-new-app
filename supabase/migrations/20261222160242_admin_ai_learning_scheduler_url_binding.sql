-- Pin the scheduled outbound request to the single verified Supabase project.
-- A staff-supplied URL must never be able to exfiltrate the Vault dispatcher
-- credential to another Supabase project.
create or replace function public.admin_ai_learning_scheduler_set_enabled(
  p_enabled boolean, p_project_url text default null, p_publishable_key text default null
)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare
  v_state ai.admin_ai_learning_dispatch_state%rowtype;
  v_url text := regexp_replace(coalesce(p_project_url,''), '/+$', '');
  v_job_id bigint;
  v_command text;
  v_token text;
  v_secret_id uuid;
begin
  if not identity.is_staff() or not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  select * into v_state from ai.admin_ai_learning_dispatch_state where singleton for update;
  select jobid into v_job_id from cron.job where jobname = 'admin-ai-learning-dispatcher';
  if not p_enabled then
    if v_job_id is not null then perform cron.unschedule(v_job_id); end if;
    update ai.admin_ai_learning_dispatch_state
       set enabled = false, dispatch_generation = dispatch_generation + 1,
           dispatcher_auth_hash = null, dispatch_token_hash = null,
           dispatch_lease_expires_at = null, updated_at = now()
     where singleton;
    return jsonb_build_object('enabled',false,'scheduled',false);
  end if;
  if v_url is distinct from 'https://webzzasosevzymftgszn.supabase.co'
     or p_publishable_key is null or length(p_publishable_key) not between 20 and 8192
     or p_publishable_key ~ '[[:space:]]' then
    raise exception 'invalid Supabase project configuration' using errcode = '22023';
  end if;
  if v_state.suspended_reason is not null then
    raise exception 'scheduler is suspended: %', v_state.suspended_reason using errcode = '55000';
  end if;
  v_token := encode(extensions.gen_random_bytes(32),'hex');
  select id into v_secret_id from vault.secrets where name = 'admin_ai_learning_project_url' limit 1;
  if v_secret_id is null then
    perform vault.create_secret(v_url,'admin_ai_learning_project_url','Admin AI learning dispatcher URL');
  else
    perform vault.update_secret(v_secret_id,v_url,'admin_ai_learning_project_url','Admin AI learning dispatcher URL');
  end if;
  select id into v_secret_id from vault.secrets where name = 'admin_ai_learning_publishable_key' limit 1;
  if v_secret_id is null then
    perform vault.create_secret(p_publishable_key,'admin_ai_learning_publishable_key','Public API key used only by the scheduled Edge request');
  else
    perform vault.update_secret(v_secret_id,p_publishable_key,'admin_ai_learning_publishable_key','Public API key used only by the scheduled Edge request');
  end if;
  select id into v_secret_id from vault.secrets where name = 'admin_ai_learning_dispatch_token' limit 1;
  if v_secret_id is null then
    perform vault.create_secret(v_token,'admin_ai_learning_dispatch_token','Rotating internal Admin AI dispatcher credential');
  else
    perform vault.update_secret(v_secret_id,v_token,'admin_ai_learning_dispatch_token','Rotating internal Admin AI dispatcher credential');
  end if;
  update ai.admin_ai_learning_dispatch_state
     set enabled = true,
         dispatcher_auth_hash = extensions.digest(convert_to(v_token,'UTF8'),'sha256'),
         dispatch_token_hash = null, dispatch_lease_expires_at = null,
         suspended_reason = null, updated_at = now() where singleton;
  v_command := $sql$select net.http_post(
    url := (select decrypted_secret from vault.decrypted_secrets where name = 'admin_ai_learning_project_url') || '/functions/v1/admin-ai-learning-dispatcher',
    headers := jsonb_build_object('Content-Type','application/json',
      'apikey',(select decrypted_secret from vault.decrypted_secrets where name = 'admin_ai_learning_publishable_key'),
      'x-admin-ai-dispatch-token',(select decrypted_secret from vault.decrypted_secrets where name = 'admin_ai_learning_dispatch_token')),
    body := '{}'::jsonb, timeout_milliseconds := 5000);$sql$;
  if v_job_id is not null then perform cron.unschedule(v_job_id); end if;
  perform cron.schedule('admin-ai-learning-dispatcher','* * * * *',v_command);
  return jsonb_build_object('enabled',true,'scheduled',true,'schedule','* * * * *');
end;
$fn$;

revoke all on function public.admin_ai_learning_scheduler_set_enabled(boolean,text,text)
  from public,anon;
grant execute on function public.admin_ai_learning_scheduler_set_enabled(boolean,text,text)
  to authenticated;
