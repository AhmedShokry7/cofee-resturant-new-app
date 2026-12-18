-- Durable, actor-attributed provider policy acknowledgments and content-free
-- provider request history for the existing admin AI control center.
create table if not exists ai.assistant_provider_policy_acknowledgements (
  id uuid primary key default gen_random_uuid(),
  provider text not null check (provider in ('gemini', 'openrouter')),
  model text not null check (length(model) between 1 and 160),
  policy_version text not null check (length(policy_version) between 1 and 80),
  terms_url text not null check (length(terms_url) between 1 and 500),
  data_classification text not null check (
    data_classification in ('synthetic_only', 'aggregated_nonconfidential')
  ),
  acknowledged boolean not null,
  actor_user_id uuid not null default auth.uid(),
  recorded_at timestamptz not null default now()
);

create index if not exists assistant_provider_policy_latest_idx
  on ai.assistant_provider_policy_acknowledgements
  (provider, model, policy_version, recorded_at desc, id desc);
alter table ai.assistant_provider_policy_acknowledgements enable row level security;
revoke all on ai.assistant_provider_policy_acknowledgements
  from public, anon, authenticated, service_role;

create table if not exists ai.assistant_provider_request_history (
  id bigint generated always as identity primary key,
  correlation_id uuid,
  provider text not null check (length(provider) between 1 and 80),
  model text not null check (length(model) between 1 and 160),
  outcome text not null check (
    outcome in ('succeeded', 'failed', 'rate_limited', 'unavailable')
  ),
  latency_ms integer check (latency_ms between 0 and 120000),
  prompt_tokens bigint check (prompt_tokens >= 0),
  completion_tokens bigint check (completion_tokens >= 0),
  reported_cost_usd numeric(12, 8) check (reported_cost_usd >= 0),
  runtime_version text check (runtime_version is null or length(runtime_version) <= 80),
  recorded_at timestamptz not null default now()
);

create index if not exists assistant_provider_request_history_latest_idx
  on ai.assistant_provider_request_history (recorded_at desc);
alter table ai.assistant_provider_request_history enable row level security;
revoke all on ai.assistant_provider_request_history
  from public, anon, authenticated, service_role;

create or replace function public.admin_ai_record_provider_policy_acknowledgment(
  p_provider text,
  p_model text,
  p_policy_version text,
  p_terms_url text,
  p_data_classification text,
  p_acknowledged boolean
) returns jsonb
language plpgsql security definer set search_path = ''
as $fn$
declare
  v_provider text := lower(btrim(coalesce(p_provider, '')));
  v_terms_url text := btrim(coalesce(p_terms_url, ''));
begin
  if auth.uid() is null or not identity.has_permission('settings.write') then
    raise exception 'permission denied' using errcode = '42501';
  end if;
  if v_provider not in ('gemini', 'openrouter') or
     nullif(btrim(coalesce(p_model, '')), '') is null or
     nullif(btrim(coalesce(p_policy_version, '')), '') is null or
     coalesce(p_data_classification, '') not in ('synthetic_only', 'aggregated_nonconfidential') or
     (v_provider = 'gemini' and v_terms_url <> 'https://aistudio.google.com/docs/terms') or
     (v_provider = 'openrouter' and v_terms_url <> 'https://openrouter.ai/Providers') then
    raise exception 'invalid provider policy acknowledgment' using errcode = '22023';
  end if;

  insert into ai.assistant_provider_policy_acknowledgements (
    provider, model, policy_version, terms_url, data_classification,
    acknowledged, actor_user_id
  ) values (
    v_provider, left(btrim(p_model), 160), left(btrim(p_policy_version), 80),
    v_terms_url, p_data_classification, p_acknowledged, auth.uid()
  );

  return jsonb_build_object('recorded', true, 'provider', v_provider,
    'model', left(btrim(p_model), 160), 'acknowledged', p_acknowledged);
end;
$fn$;

create or replace function public.admin_ai_record_provider_request(
  p_correlation_id uuid,
  p_provider text,
  p_model text,
  p_outcome text,
  p_latency_ms integer default null,
  p_prompt_tokens bigint default null,
  p_completion_tokens bigint default null,
  p_reported_cost_usd numeric default null,
  p_runtime_version text default null
) returns void
language plpgsql security definer set search_path = ''
as $fn$
begin
  if nullif(btrim(coalesce(p_provider, '')), '') is null or
     nullif(btrim(coalesce(p_model, '')), '') is null or
     coalesce(p_outcome, '') not in ('succeeded', 'failed', 'rate_limited', 'unavailable') then
    raise exception 'invalid provider request status' using errcode = '22023';
  end if;
  insert into ai.assistant_provider_request_history (
    correlation_id, provider, model, outcome, latency_ms, prompt_tokens,
    completion_tokens, reported_cost_usd, runtime_version
  ) values (
    p_correlation_id, left(btrim(p_provider), 80), left(btrim(p_model), 160),
    p_outcome, p_latency_ms, p_prompt_tokens, p_completion_tokens,
    p_reported_cost_usd, nullif(left(btrim(coalesce(p_runtime_version, '')), 80), '')
  );
end;
$fn$;

create or replace function public.admin_ai_provider_control_status()
returns jsonb language plpgsql stable security definer set search_path = ''
as $fn$
begin
  if not identity.has_permission('settings.write') then
    raise exception 'permission denied' using errcode = '42501';
  end if;
  return jsonb_build_object(
    'acknowledgments', coalesce((
      select jsonb_agg(to_jsonb(a) order by a.provider, a.recorded_at desc)
      from (
        select distinct on (provider, model, policy_version)
          provider, model, policy_version, terms_url, data_classification,
          acknowledged, actor_user_id, recorded_at
        from ai.assistant_provider_policy_acknowledgements
        order by provider, model, policy_version, recorded_at desc, id desc
      ) a
    ), '[]'::jsonb),
    'requests', coalesce((
      select jsonb_agg(to_jsonb(r) order by r.recorded_at desc)
      from (
        select correlation_id, provider, model, outcome, latency_ms,
          prompt_tokens, completion_tokens, reported_cost_usd,
          runtime_version, recorded_at
        from ai.assistant_provider_request_history
        order by recorded_at desc limit 50
      ) r
    ), '[]'::jsonb)
  );
end;
$fn$;

create or replace function public.admin_ai_provider_business_route_approved(
  p_provider text, p_model text, p_policy_version text
) returns boolean language plpgsql stable security definer set search_path = ''
as $fn$
declare
  v_latest record;
begin
  select acknowledged, data_classification into v_latest
  from ai.assistant_provider_policy_acknowledgements
  where provider = lower(btrim(coalesce(p_provider, '')))
    and model = left(btrim(coalesce(p_model, '')), 160)
    and policy_version = left(btrim(coalesce(p_policy_version, '')), 80)
  order by recorded_at desc, id desc limit 1;
  return coalesce(v_latest.acknowledged, false)
    and v_latest.data_classification = 'aggregated_nonconfidential';
end;
$fn$;

create or replace function public.admin_ai_provider_synthetic_route_approved(
  p_provider text, p_model text, p_policy_version text
) returns boolean language plpgsql stable security definer set search_path = ''
as $fn$
declare
  v_latest record;
begin
  select acknowledged, data_classification into v_latest
  from ai.assistant_provider_policy_acknowledgements
  where provider = lower(btrim(coalesce(p_provider, '')))
    and model = left(btrim(coalesce(p_model, '')), 160)
    and policy_version = left(btrim(coalesce(p_policy_version, '')), 80)
  order by recorded_at desc, id desc limit 1;
  return coalesce(v_latest.acknowledged, false)
    and v_latest.data_classification = 'synthetic_only';
end;
$fn$;

revoke all on function public.admin_ai_record_provider_policy_acknowledgment(text, text, text, text, text, boolean)
  from public, anon;
grant execute on function public.admin_ai_record_provider_policy_acknowledgment(text, text, text, text, text, boolean)
  to authenticated;
revoke all on function public.admin_ai_record_provider_request(uuid, text, text, text, integer, bigint, bigint, numeric, text)
  from public, anon, authenticated;
grant execute on function public.admin_ai_record_provider_request(uuid, text, text, text, integer, bigint, bigint, numeric, text)
  to service_role;
revoke all on function public.admin_ai_provider_control_status() from public, anon;
grant execute on function public.admin_ai_provider_control_status() to authenticated;
revoke all on function public.admin_ai_provider_business_route_approved(text, text, text)
  from public, anon, authenticated;
grant execute on function public.admin_ai_provider_business_route_approved(text, text, text)
  to service_role;
revoke all on function public.admin_ai_provider_synthetic_route_approved(text, text, text)
  from public, anon, authenticated;
grant execute on function public.admin_ai_provider_synthetic_route_approved(text, text, text)
  to service_role;

notify pgrst, 'reload schema';
