-- Collision reconciliation: preserves effect from legacy_20261130170000_admin_assistant_subscription_metrics.sql for clean installs.
-- Aggregate-only subscription health metrics for the admin business agent.
create or replace function public.admin_assistant_subscription_metrics()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not identity.is_staff()
     or not identity.has_permission('subscriptions.manage') then
    raise exception 'missing permission: subscriptions.manage' using errcode = '42501';
  end if;

  return (
    with visible as (
      select s.*
      from subscriptions.subscriptions s
      where s.admin_removed_at is null
    )
    select jsonb_build_object(
      'total', (select count(*) from visible),
      'active', (select count(*) from visible
        where status = 'active' and ends_at > now()),
      'expiring_30_days', (select count(*) from visible
        where status = 'active'
          and ends_at > now()
          and ends_at <= now() + interval '30 days'),
      'expired', (select count(*) from visible
        where status = 'expired' or (status = 'active' and ends_at <= now())),
      'cancelled', (select count(*) from visible where status = 'cancelled'),
      'pending_payment', (select count(*) from visible where status = 'pending_payment'),
      'auto_renew_active', (select count(*) from visible
        where status = 'active' and ends_at > now() and auto_renew),
      'created_30_days', (select count(*) from visible
        where created_at >= now() - interval '30 days'),
      'unused_cups_active', (select coalesce(sum(greatest(
        cups_entitled + cups_carried_over - cups_used - cups_reserved, 0
      )), 0) from visible where status = 'active' and ends_at > now())
    )
  );
end;
$$;

revoke all on function public.admin_assistant_subscription_metrics() from public, anon;
grant execute on function public.admin_assistant_subscription_metrics() to authenticated;
grant execute on function public.admin_assistant_subscription_metrics() to service_role;

comment on function public.admin_assistant_subscription_metrics() is
  'Privacy-minimized aggregate status and entitlement metrics for active subscriptions.';
