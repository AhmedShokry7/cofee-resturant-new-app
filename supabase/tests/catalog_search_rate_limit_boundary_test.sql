-- Run with psql against an isolated database after applying
-- 20261207035321_customer_search_rate_limit_boundary.sql.
-- These catalog checks do not execute a live search or change application data.
\set ON_ERROR_STOP on

select case
  when has_function_privilege(
         'service_role',
         'public.search_products(text,uuid,uuid,numeric,numeric,text,integer,integer)',
         'EXECUTE'
       )
   and not has_function_privilege(
         'anon',
         'public.search_products(text,uuid,uuid,numeric,numeric,text,integer,integer)',
         'EXECUTE'
       )
   and not has_function_privilege(
         'authenticated',
         'public.search_products(text,uuid,uuid,numeric,numeric,text,integer,integer)',
         'EXECUTE'
       )
  then 'PASS'
  else 'FAIL: search RPC can bypass the Edge quota'
end as search_rpc_grants;

select case
  when coalesce((select relrowsecurity
                   from pg_class
                  where oid = 'public.catalog_search_rate_limit_counters'::regclass), false)
   and not has_table_privilege('anon', 'public.catalog_search_rate_limit_counters', 'SELECT')
   and not has_table_privilege('authenticated', 'public.catalog_search_rate_limit_counters', 'SELECT')
   and has_table_privilege('service_role', 'public.catalog_search_rate_limit_counters', 'INSERT')
   and has_table_privilege(
         'service_role',
         'public.catalog_search_rate_limit_counters',
         'UPDATE'
       )
  then 'PASS'
  else 'FAIL: search counter is not private to the Edge service role'
end as counter_table_privileges;

select case
  when (select prosecdef
          from pg_proc
         where oid = 'public.increment_catalog_search_rate_limit(text,bigint,bigint)'::regprocedure)
   and has_function_privilege(
         'service_role',
         'public.increment_catalog_search_rate_limit(text,bigint,bigint)',
         'EXECUTE'
       )
   and not has_function_privilege(
         'anon',
         'public.increment_catalog_search_rate_limit(text,bigint,bigint)',
         'EXECUTE'
       )
   and not has_function_privilege(
         'authenticated',
         'public.increment_catalog_search_rate_limit(text,bigint,bigint)',
         'EXECUTE'
       )
   and pg_get_functiondef(
         'public.increment_catalog_search_rate_limit(text,bigint,bigint)'::regprocedure
       ) ilike '%on conflict (bucket_key)%'
  then 'PASS'
  else 'FAIL: quota RPC lacks the atomic service-only counter boundary'
end as counter_rpc_privileges;

select case
  when exists (
    select 1 from cron.job
    where jobname = 'cleanup-catalog-search-rate-limits'
  )
  then 'PASS'
  else 'FAIL: expired guest identities are not periodically removed'
end as counter_cleanup_schedule;
