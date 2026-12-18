-- Aggregate successful assistant-provider calls without storing prompts, replies,
-- customer identifiers, API credentials, or billing guesses.
create table if not exists ai.assistant_provider_usage_daily (
  usage_date date not null,
  provider text not null,
  model text not null,
  request_count bigint not null default 0,
  reported_usage_count bigint not null default 0,
  prompt_tokens bigint not null default 0,
  completion_tokens bigint not null default 0,
  total_tokens bigint not null default 0,
  primary key (usage_date, provider, model),
  check (request_count >= 0),
  check (reported_usage_count >= 0),
  check (prompt_tokens >= 0),
  check (completion_tokens >= 0),
  check (total_tokens >= 0)
);

alter table ai.assistant_provider_usage_daily enable row level security;
revoke all on ai.assistant_provider_usage_daily from public, anon, authenticated, service_role;

create or replace function public.record_assistant_provider_usage(
  p_provider text,
  p_model text,
  p_prompt_tokens bigint default null,
  p_completion_tokens bigint default null,
  p_total_tokens bigint default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if nullif(btrim(coalesce(p_provider, '')), '') is null or
     nullif(btrim(coalesce(p_model, '')), '') is null then
    raise exception 'provider and model are required' using errcode = '22023';
  end if;
  if coalesce(p_prompt_tokens, 0) < 0 or
     coalesce(p_completion_tokens, 0) < 0 or
     coalesce(p_total_tokens, 0) < 0 then
    raise exception 'token counts cannot be negative' using errcode = '22023';
  end if;

  insert into ai.assistant_provider_usage_daily (
    usage_date, provider, model, request_count, reported_usage_count,
    prompt_tokens, completion_tokens, total_tokens
  ) values (
    (now() at time zone 'UTC')::date,
    left(btrim(p_provider), 80),
    left(btrim(p_model), 160),
    1,
    case when p_prompt_tokens is not null or p_completion_tokens is not null
        or p_total_tokens is not null then 1 else 0 end,
    coalesce(p_prompt_tokens, 0),
    coalesce(p_completion_tokens, 0),
    coalesce(p_total_tokens, 0)
  )
  on conflict (usage_date, provider, model) do update set
    request_count = ai.assistant_provider_usage_daily.request_count + 1,
    reported_usage_count = ai.assistant_provider_usage_daily.reported_usage_count
      + case when p_prompt_tokens is not null or p_completion_tokens is not null
          or p_total_tokens is not null then 1 else 0 end,
    prompt_tokens = ai.assistant_provider_usage_daily.prompt_tokens
      + coalesce(p_prompt_tokens, 0),
    completion_tokens = ai.assistant_provider_usage_daily.completion_tokens
      + coalesce(p_completion_tokens, 0),
    total_tokens = ai.assistant_provider_usage_daily.total_tokens
      + coalesce(p_total_tokens, 0);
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
    'total_tokens', sum(u.total_tokens)
  )
  from ai.assistant_provider_usage_daily u
  where u.usage_date >= (now() at time zone 'UTC')::date - (v_days - 1)
    and u.usage_date <= (now() at time zone 'UTC')::date
  group by u.provider, u.model
  order by sum(u.request_count) desc, u.provider, u.model;
end;
$fn$;

revoke all on function public.record_assistant_provider_usage(text, text, bigint, bigint, bigint)
  from public, anon, authenticated;
grant execute on function public.record_assistant_provider_usage(text, text, bigint, bigint, bigint)
  to service_role;
revoke all on function public.admin_ai_assistant_usage(integer) from public, anon;
grant execute on function public.admin_ai_assistant_usage(integer) to authenticated;

notify pgrst, 'reload schema';
