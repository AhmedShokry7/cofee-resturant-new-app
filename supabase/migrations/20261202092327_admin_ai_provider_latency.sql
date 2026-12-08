-- Forward-only release for the owner-authorized AI assistant implementation.
-- Supersedes the preserved duplicate base DDL in legacy_20261201060000_admin_ai_provider_latency.sql.

-- Add bounded, aggregate provider-call latency. No prompts, user IDs, or
-- individual request timestamps are stored. The existing usage recorder stays
-- intact so older Edge Function deployments continue to work.
alter table ai.assistant_provider_usage_daily
  add column if not exists latency_sample_count bigint not null default 0,
  add column if not exists latency_total_ms bigint not null default 0;

alter table ai.assistant_provider_usage_daily
  add constraint assistant_provider_latency_nonnegative
  check (latency_sample_count >= 0 and latency_total_ms >= 0);

create or replace function public.record_assistant_provider_latency(
  p_provider text, p_model text, p_latency_ms bigint
) returns void
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if nullif(btrim(coalesce(p_provider, '')), '') is null
     or nullif(btrim(coalesce(p_model, '')), '') is null
     or p_latency_ms is null or p_latency_ms < 0 or p_latency_ms > 120000 then
    raise exception 'invalid provider latency' using errcode = '22023';
  end if;

  update ai.assistant_provider_usage_daily u
     set latency_sample_count = u.latency_sample_count + 1,
         latency_total_ms = u.latency_total_ms + p_latency_ms
   where u.usage_date = (now() at time zone 'UTC')::date
     and u.provider = left(btrim(p_provider), 80)
     and u.model = left(btrim(p_model), 160);
end;
$fn$;

create or replace function public.admin_ai_assistant_usage(p_days integer default 30)
returns setof jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_days integer := greatest(1, least(coalesce(p_days, 30), 90));
begin
  if not identity.has_permission('settings.write') then
    raise exception 'permission denied' using errcode = '42501';
  end if;

  return query
  select jsonb_build_object(
    'provider', u.provider,
    'model', u.model,
    'request_count', sum(u.request_count),
    'reported_usage_count', sum(u.reported_usage_count),
    'prompt_tokens', sum(u.prompt_tokens),
    'completion_tokens', sum(u.completion_tokens),
    'total_tokens', sum(u.total_tokens),
    'latency_sample_count', sum(u.latency_sample_count),
    'latency_total_ms', sum(u.latency_total_ms)
  )
  from ai.assistant_provider_usage_daily u
  where u.usage_date >= (now() at time zone 'UTC')::date - (v_days - 1)
    and u.usage_date <= (now() at time zone 'UTC')::date
  group by u.provider, u.model
  order by sum(u.request_count) desc, u.provider, u.model;
end;
$fn$;

revoke all on function public.record_assistant_provider_latency(text, text, bigint)
  from public, anon, authenticated;
grant execute on function public.record_assistant_provider_latency(text, text, bigint)
  to service_role;

notify pgrst, 'reload schema';

revoke all on function public.admin_ai_assistant_usage(integer) from public, anon;
grant execute on function public.admin_ai_assistant_usage(integer) to authenticated;
