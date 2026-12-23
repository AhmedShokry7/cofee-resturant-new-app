-- Read-only metadata assertions for public.bundles. Apply migrations only in
-- an isolated Supabase-compatible database before running this test.
\set ON_ERROR_STOP on

do $$
declare
  v_options text[];
  v_rls boolean;
  v_policy text;
  v_relation record;
begin
  select c.reloptions
    into v_options
    from pg_class c
   where c.oid = 'public.bundles'::regclass;

  if not coalesce(v_options @> array['security_invoker=true']::text[], false) then
    raise exception 'FAIL: public.bundles must use security_invoker=true';
  end if;

  if not has_table_privilege('anon', 'public.bundles', 'SELECT')
     or has_table_privilege('anon', 'public.bundles', 'INSERT')
     or has_table_privilege('anon', 'public.bundles', 'UPDATE')
     or has_table_privilege('anon', 'public.bundles', 'DELETE')
     or has_table_privilege('anon', 'public.bundles', 'TRUNCATE')
     or has_table_privilege('anon', 'public.bundles', 'REFERENCES')
     or has_table_privilege('anon', 'public.bundles', 'TRIGGER') then
    raise exception 'FAIL: anon must have SELECT only on public.bundles';
  end if;

  for v_relation in
    select to_regclass(object_name) as object_oid
    from unnest(array[
      'public.banner_categories',
      'public.banner_products',
      'public.delivery_zone_branches',
      'public.loyalty_tier_thresholds'
    ]) as objects(object_name)
    where to_regclass(object_name) is not null
  loop
    if not coalesce((
         select c.reloptions @> array['security_invoker=true']::text[]
         from pg_class c where c.oid = v_relation.object_oid
       ), false)
       or not has_table_privilege('anon', v_relation.object_oid, 'SELECT')
       or not has_table_privilege('authenticated', v_relation.object_oid, 'SELECT')
       or has_table_privilege('anon', v_relation.object_oid, 'INSERT')
       or has_table_privilege('anon', v_relation.object_oid, 'UPDATE')
       or has_table_privilege('anon', v_relation.object_oid, 'DELETE') then
      raise exception 'FAIL: existing public relationship views must be invoker-secure and SELECT-only for anon';
    end if;
  end loop;

  if not has_table_privilege('authenticated', 'public.bundles', 'SELECT')
     or not has_table_privilege('authenticated', 'public.bundles', 'INSERT')
     or not has_table_privilege('authenticated', 'public.bundles', 'UPDATE')
     or not has_table_privilege('authenticated', 'public.bundles', 'DELETE') then
    raise exception 'FAIL: authenticated Admin catalog writes must remain available';
  end if;

  select c.relrowsecurity
    into v_rls
    from pg_class c
   where c.oid = 'catalog.bundles'::regclass;

  if not coalesce(v_rls, false) then
    raise exception 'FAIL: catalog.bundles must retain row level security';
  end if;

  select p.with_check
    into v_policy
    from pg_policies p
   where p.schemaname = 'catalog'
     and p.tablename = 'bundles'
     and p.cmd = 'ALL'
     and 'authenticated' = any(p.roles);

  if coalesce(v_policy, '') not ilike '%catalog.product.write%' then
    raise exception 'FAIL: catalog bundle writes must require catalog.product.write';
  end if;

  if has_table_privilege('anon', 'public.customer_bundles', 'SELECT')
     or has_table_privilege('anon', 'public.customer_bundles', 'INSERT')
     or has_table_privilege('anon', 'public.customer_bundles', 'UPDATE')
     or has_table_privilege('anon', 'public.customer_bundles', 'DELETE')
     or has_table_privilege('anon', 'public.customer_bundle_items', 'SELECT')
     or has_table_privilege('anon', 'public.customer_bundle_items', 'INSERT')
     or has_table_privilege('anon', 'public.customer_bundle_items', 'UPDATE')
     or has_table_privilege('anon', 'public.customer_bundle_items', 'DELETE')
     or has_table_privilege('anon', 'public.assistant_rate_limit_counters', 'SELECT')
     or has_table_privilege('anon', 'public.assistant_rate_limit_counters', 'INSERT')
     or has_table_privilege('anon', 'public.assistant_rate_limit_counters', 'UPDATE')
     or has_table_privilege('anon', 'public.assistant_rate_limit_counters', 'DELETE') then
    raise exception 'FAIL: anon must have no direct access to private bundle or rate-limit tables';
  end if;

  if not has_table_privilege('authenticated', 'public.customer_bundles', 'SELECT')
     or not has_table_privilege('authenticated', 'public.customer_bundles', 'INSERT')
     or not has_table_privilege('authenticated', 'public.customer_bundles', 'UPDATE')
     or not has_table_privilege('authenticated', 'public.customer_bundles', 'DELETE')
     or not has_table_privilege('authenticated', 'public.customer_bundle_items', 'SELECT')
     or not has_table_privilege('authenticated', 'public.customer_bundle_items', 'INSERT')
     or not has_table_privilege('authenticated', 'public.customer_bundle_items', 'UPDATE')
     or not has_table_privilege('authenticated', 'public.customer_bundle_items', 'DELETE') then
    raise exception 'FAIL: authenticated customer bundle access must remain available';
  end if;

  if has_table_privilege('authenticated', 'public.assistant_rate_limit_counters', 'SELECT')
     or has_table_privilege('authenticated', 'public.assistant_rate_limit_counters', 'INSERT')
     or has_table_privilege('authenticated', 'public.assistant_rate_limit_counters', 'UPDATE')
     or has_table_privilege('authenticated', 'public.assistant_rate_limit_counters', 'DELETE')
     or has_table_privilege('authenticated', 'public.assistant_rate_limit_counters', 'TRUNCATE')
     or has_table_privilege('authenticated', 'public.assistant_rate_limit_counters', 'REFERENCES')
     or has_table_privilege('authenticated', 'public.assistant_rate_limit_counters', 'TRIGGER') then
    raise exception 'FAIL: authenticated must not access the service-role-only rate-limit table';
  end if;
  if exists (
    select 1
    from unnest(array[
      'public.bundles',
      'public.banner_categories',
      'public.banner_products',
      'public.delivery_zone_branches',
      'public.loyalty_tier_thresholds',
      'public.customer_bundles',
      'public.customer_bundle_items',
      'public.assistant_rate_limit_counters'
    ]) as objects(object_name)
    cross join unnest(array['TRUNCATE', 'REFERENCES', 'TRIGGER']) as privileges(privilege)
    where has_table_privilege('anon', to_regclass(objects.object_name), privileges.privilege)
  ) then
    raise exception 'FAIL: anon must not hold extra table/view privileges';
  end if;

  if not coalesce((select c.relrowsecurity from pg_class c where c.oid = 'public.customer_bundles'::regclass), false)
     or not coalesce((select c.relrowsecurity from pg_class c where c.oid = 'public.customer_bundle_items'::regclass), false) then
    raise exception 'FAIL: customer bundle tables must retain row level security';
  end if;

  if exists (
    select 1
    from (values
      ('customer_bundles', 'SELECT', 'qual', 'user_id'),
      ('customer_bundles', 'INSERT', 'with_check', 'user_id'),
      ('customer_bundles', 'UPDATE', 'qual', 'user_id'),
      ('customer_bundles', 'UPDATE', 'with_check', 'user_id'),
      ('customer_bundles', 'DELETE', 'qual', 'user_id'),
      ('customer_bundle_items', 'SELECT', 'qual', 'customer_bundles'),
      ('customer_bundle_items', 'INSERT', 'with_check', 'customer_bundles'),
      ('customer_bundle_items', 'UPDATE', 'qual', 'customer_bundles'),
      ('customer_bundle_items', 'UPDATE', 'with_check', 'customer_bundles'),
      ('customer_bundle_items', 'DELETE', 'qual', 'customer_bundles')
    ) as expected(table_name, command_name, predicate_field, ownership_reference)
    where not exists (
      select 1 from pg_policies p
      where p.schemaname = 'public'
        and p.tablename = expected.table_name
        and p.cmd = expected.command_name
        and 'authenticated' = any(p.roles)
        and coalesce(case expected.predicate_field
          when 'qual' then p.qual else p.with_check end, '') ilike '%auth.uid%'
        and coalesce(case expected.predicate_field
          when 'qual' then p.qual else p.with_check end, '') ilike '%' || expected.ownership_reference || '%'
    )
  ) then
    raise exception 'FAIL: customer bundle RLS must scope authenticated access to the owner';
  end if;

end
$$;

select 'PASS: bundle view is invoker-secure; anon grants are least-privilege; Admin writes remain RLS-gated'
  as public_bundle_view_security;





