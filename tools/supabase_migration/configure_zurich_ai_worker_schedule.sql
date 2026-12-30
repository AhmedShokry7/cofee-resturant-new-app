\getenv worker_dispatch_secret ADMIN_AI_AGENT_DISPATCH_SECRET
select vault.create_secret(
  :'worker_dispatch_secret',
  'admin_ai_agent_dispatch_secret',
  'Internal authorization for the durable Admin AI task worker'
)
where not exists (
  select 1 from vault.secrets where name = 'admin_ai_agent_dispatch_secret'
);
\unset worker_dispatch_secret

select cron.unschedule(jobid)
  from cron.job
 where jobname = 'admin-ai-agent-worker';

select cron.schedule(
  'admin-ai-agent-worker',
  '* * * * *',
  $worker$
    select net.http_post(
      url := 'https://rvmrcmxktkfjaknohopv.supabase.co/functions/v1/admin-ai-agent-worker',
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'x-admin-ai-agent-dispatch-secret',
        (select decrypted_secret from vault.decrypted_secrets
          where name = 'admin_ai_agent_dispatch_secret')
      ),
      body := '{}'::jsonb,
      timeout_milliseconds := 10000
    );
  $worker$
);
