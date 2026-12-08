-- Catalog contract for 20261207091621 with the stronger direct-access
-- lockdown in 20261207114325. Runtime behavior is exercised by the focused
-- branch-manager block in admin_dashboard_metrics_test.sql.
begin;

do $$
declare
  policy_row pg_catalog.pg_policy%rowtype;
  rpc_definition text;
begin
  select p.* into policy_row
    from pg_catalog.pg_policy p
    join pg_catalog.pg_class c on c.oid = p.polrelid
    join pg_catalog.pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'core'
     and c.relname = 'app_settings'
     and p.polname = 'revenue_target_rpc_only';

  if not found or policy_row.polpermissive
     or policy_row.polcmd <> '*'
     or pg_catalog.pg_get_expr(policy_row.polqual, policy_row.polrelid)
          not like '%monthly_revenue_target%'
     or pg_catalog.pg_get_expr(policy_row.polwithcheck, policy_row.polrelid)
          not like '%monthly_revenue_target%' then
    raise exception 'FAIL: revenue_target_rpc_only must be restrictive ALL with row filter/check';
  end if;

  if has_table_privilege('authenticated', 'core.app_settings', 'INSERT')
     or has_table_privilege('authenticated', 'core.app_settings', 'UPDATE')
     or has_table_privilege('authenticated', 'core.app_settings', 'DELETE') then
    raise exception 'FAIL: authenticated direct writes to app_settings must stay revoked';
  end if;
  if not has_table_privilege('authenticated', 'core.app_settings', 'SELECT') then
    raise exception 'FAIL: authenticated lost public-row settings reads';
  end if;

  rpc_definition := pg_catalog.pg_get_functiondef(
    'public.admin_set_revenue_target(numeric)'::regprocedure
  );
  if rpc_definition not like '%identity.manages_all_branches()%'
     or rpc_definition not like '%monthly_revenue_target%' then
    raise exception 'FAIL: the purpose-specific RPC lost its company-wide scope guard';
  end if;

  if not has_function_privilege(
       'authenticated', 'public.admin_set_revenue_target(numeric)', 'EXECUTE'
     ) then
    raise exception 'FAIL: authenticated lost the checked revenue-target RPC';
  end if;
end $$;

rollback;
