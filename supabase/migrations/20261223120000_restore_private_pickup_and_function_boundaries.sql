-- The pickup API, capacity trigger and assistant access schedules through
-- owner-executed functions. No client has a direct schedule-table contract.
begin;
set local lock_timeout = '3s';
set local statement_timeout = '30s';

alter table core.branch_pickup_windows enable row level security;
alter table core.branch_pickup_exceptions enable row level security;
revoke all on core.branch_pickup_windows, core.branch_pickup_exceptions
  from public, anon, authenticated;

-- Keep both storefront RPCs available through explicit role grants, including
-- on installations where the default function ACL still implies PUBLIC.
grant execute on function catalog.get_featured(uuid,integer),
  catalog.resolve_effective_price(uuid,uuid,uuid[])
  to anon, authenticated, service_role;
revoke execute on function catalog.get_featured(uuid,integer),
  catalog.resolve_effective_price(uuid,uuid,uuid[])
  from public;

-- The remaining helpers are used by definer RPCs, constraints and triggers.
grant execute on function core.app_design_node_check(jsonb,integer),
  core.app_design_is_valid(jsonb),
  core._zone_orient(numeric,numeric,numeric,numeric,numeric,numeric),
  core.validate_zone_polygon(jsonb),
  subscriptions.customer_product_subscription_next_run(timestamptz,text,integer),
  loyalty.set_account_tier_from_lifetime_points()
  to service_role;
revoke execute on function core.app_design_node_check(jsonb,integer),
  core.app_design_is_valid(jsonb),
  core._zone_orient(numeric,numeric,numeric,numeric,numeric,numeric),
  core.validate_zone_polygon(jsonb),
  subscriptions.customer_product_subscription_next_run(timestamptz,text,integer),
  loyalty.set_account_tier_from_lifetime_points()
  from public;
commit;
