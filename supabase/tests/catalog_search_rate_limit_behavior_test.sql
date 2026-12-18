-- Behavioral coverage for the service-only catalog-search quota.
-- Run against a disposable database after applying local migrations.
-- The synthetic counter is always rolled back.
\set ON_ERROR_STOP on

begin;
set local role service_role;

do $test$
declare
  v_allowed boolean;
  v_remaining bigint;
  v_reset_at timestamptz;
  v_count bigint;
begin
  select allowed, remaining, reset_at
    into v_allowed, v_remaining, v_reset_at
    from public.increment_catalog_search_rate_limit(
      'test:catalog-search:quota-behavior', 2, 60
    );
  if not v_allowed or v_remaining <> 1 or v_reset_at <= now() then
    raise exception 'first quota call must allow the request and reserve one slot';
  end if;

  select allowed, remaining, reset_at
    into v_allowed, v_remaining, v_reset_at
    from public.increment_catalog_search_rate_limit(
      'test:catalog-search:quota-behavior', 2, 60
    );
  if not v_allowed or v_remaining <> 0 then
    raise exception 'request at the quota boundary must be allowed';
  end if;

  select allowed, remaining, reset_at
    into v_allowed, v_remaining, v_reset_at
    from public.increment_catalog_search_rate_limit(
      'test:catalog-search:quota-behavior', 2, 60
    );
  if v_allowed or v_remaining <> 0 then
    raise exception 'request over the quota must be denied without negative remaining';
  end if;

  select count into v_count
    from public.catalog_search_rate_limit_counters
   where bucket_key = 'test:catalog-search:quota-behavior';
  if v_count <> 3 then
    raise exception 'denied requests must still increment the atomic counter';
  end if;

  update public.catalog_search_rate_limit_counters
     set expires_at = now() - interval '1 second'
   where bucket_key = 'test:catalog-search:quota-behavior';

  select allowed, remaining, reset_at
    into v_allowed, v_remaining, v_reset_at
    from public.increment_catalog_search_rate_limit(
      'test:catalog-search:quota-behavior', 2, 60
    );
  if not v_allowed or v_remaining <> 1 or v_reset_at <= now() then
    raise exception 'expired quota window must reset the counter and expiry';
  end if;

  select count into v_count
    from public.catalog_search_rate_limit_counters
   where bucket_key = 'test:catalog-search:quota-behavior';
  if v_count <> 1 then
    raise exception 'expired quota window must restart at one';
  end if;
end;
$test$;

rollback;
