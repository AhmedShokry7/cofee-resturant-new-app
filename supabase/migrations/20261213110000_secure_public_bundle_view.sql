-- Preserve the Admin client's authenticated catalog writes while ensuring
-- public access to the compatibility view obeys catalog.bundles grants and RLS.
--
-- The hosted view was observed without security_invoker=true and with anonymous
-- INSERT/UPDATE/DELETE grants. Because this single-table view is updatable, the
-- default owner-privileged view behavior can bypass catalog.bundles RLS and
-- expose catalog writes to anon.
alter view public.bundles set (security_invoker = true);

-- Reconcile compatibility views that exist in this deployment. Some historical
-- hosted installations expose these through API-schema bridges while the local
-- migration lineage does not create every bridge (notably delivery_zone_branches).
-- A missing optional bridge must not make the security migration un-replayable.
do $$
declare
  v_object regclass;
begin
  foreach v_object in array array[
    to_regclass('public.bundles'),
    to_regclass('public.banner_categories'),
    to_regclass('public.banner_products'),
    to_regclass('public.delivery_zone_branches'),
    to_regclass('public.loyalty_tier_thresholds')
  ] loop
    if v_object is not null then
      if exists (
        select 1 from pg_class c where c.oid = v_object and c.relkind = 'v'
      ) then
        execute format('alter view %s set (security_invoker = true)', v_object);
      end if;
      execute format('revoke all on %s from anon', v_object);
      execute format('grant select on %s to anon', v_object);
    end if;
  end loop;

  foreach v_object in array array[
    to_regclass('public.customer_bundles'),
    to_regclass('public.customer_bundle_items'),
    to_regclass('public.assistant_rate_limit_counters')
  ] loop
    if v_object is not null then
      execute format('revoke all on %s from anon', v_object);
    end if;
  end loop;

  -- The Admin bundles screen uses the public updatable compatibility view.
  -- The invoker option above makes all writes subject to catalog.bundles RLS.
  execute 'grant select, insert, update, delete on public.bundles to authenticated';

  v_object := to_regclass('public.assistant_rate_limit_counters');
  if v_object is not null then
    execute format('revoke all on %s from authenticated', v_object);
  end if;
end
$$;

-- The assistant quota counter is consumed by the service-role Edge Function,
-- not by either client role. Customer bundle access remains unchanged.
notify pgrst, 'reload schema';


