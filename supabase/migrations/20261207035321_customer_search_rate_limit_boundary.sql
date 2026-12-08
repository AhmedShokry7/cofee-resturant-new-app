-- Server-side catalog search quota and RPC boundary.
--
-- Search data is public, but its RPC is an expensive database entry point.
-- Customer apps must use the catalog-search Edge Function, which verifies a
-- signed-in user or derives a hashed guest bucket from the trusted proxy
-- address. Keep the counter private and atomic; never store the raw IP.

create table if not exists public.catalog_search_rate_limit_counters (
  bucket_key text primary key,
  count bigint not null default 1 check (count > 0),
  window_start timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '1 hour')
);

create index if not exists ix_catalog_search_rate_limit_expires
  on public.catalog_search_rate_limit_counters (expires_at);

alter table public.catalog_search_rate_limit_counters enable row level security;
revoke all on table public.catalog_search_rate_limit_counters
  from public, anon, authenticated;
grant select, insert, update, delete
  on table public.catalog_search_rate_limit_counters to service_role;

create or replace function public.increment_catalog_search_rate_limit(
  p_bucket_key text,
  p_limit bigint default 120,
  p_window_seconds bigint default 3600
)
returns table (allowed boolean, remaining bigint, reset_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_now timestamptz := now();
  v_count bigint;
  v_reset_at timestamptz;
begin
  if p_bucket_key is null or btrim(p_bucket_key) = '' then
    raise exception 'bucket key is required' using errcode = '22023';
  end if;
  if p_limit is null or p_limit < 1 or p_limit > 10000 then
    raise exception 'limit is outside the supported range' using errcode = '22023';
  end if;
  if p_window_seconds is null or p_window_seconds < 1 or p_window_seconds > 86400 then
    raise exception 'window is outside the supported range' using errcode = '22023';
  end if;

  insert into public.catalog_search_rate_limit_counters
    (bucket_key, count, window_start, expires_at)
  values
    (p_bucket_key, 1, v_now, v_now + p_window_seconds * interval '1 second')
  on conflict (bucket_key)
  do update set
    count = case
      when public.catalog_search_rate_limit_counters.expires_at <= v_now then 1
      else public.catalog_search_rate_limit_counters.count + 1
    end,
    window_start = case
      when public.catalog_search_rate_limit_counters.expires_at <= v_now then v_now
      else public.catalog_search_rate_limit_counters.window_start
    end,
    expires_at = case
      when public.catalog_search_rate_limit_counters.expires_at <= v_now
        then v_now + p_window_seconds * interval '1 second'
      else public.catalog_search_rate_limit_counters.expires_at
    end
  returning count, expires_at into v_count, v_reset_at;

  return query select v_count <= p_limit,
    greatest(0, p_limit - v_count), v_reset_at;
end;
$function$;

revoke all on function public.increment_catalog_search_rate_limit(text, bigint, bigint)
  from public, anon, authenticated;
grant execute on function public.increment_catalog_search_rate_limit(text, bigint, bigint)
  to service_role;

create or replace function public.cleanup_catalog_search_rate_limits()
returns integer
language sql
security definer
set search_path = ''
as $function$
  with deleted as (
    delete from public.catalog_search_rate_limit_counters
    where expires_at <= now()
    returning 1
  )
  select count(*)::integer from deleted;
$function$;

revoke all on function public.cleanup_catalog_search_rate_limits()
  from public, anon, authenticated;
grant execute on function public.cleanup_catalog_search_rate_limits()
  to service_role;

do $schedule$
begin
  perform cron.unschedule('cleanup-catalog-search-rate-limits');
exception when others then
  null;
end
$schedule$;

select cron.schedule(
  'cleanup-catalog-search-rate-limits',
  '37 * * * *',
  $$select public.cleanup_catalog_search_rate_limits();$$
);

-- Remove the direct public RPC route so clients cannot skip the Edge quota.
revoke all on function public.search_products(
  text, uuid, uuid, numeric, numeric, text, integer, integer
) from public, anon, authenticated;
grant execute on function public.search_products(
  text, uuid, uuid, numeric, numeric, text, integer, integer
) to service_role;

notify pgrst, 'reload schema';
