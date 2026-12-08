-- Collision reconciliation: preserves effect from legacy_20261130160000_admin_assistant_abandoned_cart_metrics.sql for clean installs.
-- Privacy-minimized abandoned cart aggregates for the admin business agent.
create or replace function public.admin_assistant_abandoned_cart_metrics(
  p_min_age_hours integer default 24
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_age integer := coalesce(p_min_age_hours, 24);
begin
  if not identity.is_staff() or not identity.has_permission('orders.read') then
    raise exception 'missing permission: orders.read' using errcode = '42501';
  end if;
  if v_age < 1 or v_age > 720 then
    raise exception 'invalid age threshold' using errcode = '22023';
  end if;

  return (
    with eligible as (
      select c.id, c.branch_id, c.status, c.updated_at
      from orders.carts c
      join orders.cart_items ci on ci.cart_id = c.id
      join catalog.products pr on pr.id = ci.product_id
      where c.status in ('active', 'abandoned')
        and identity.can_manage_branch(c.branch_id)
        and ci.quantity > 0
        and ci.line_total >= 0
      group by c.id
      having round(sum(ci.line_total), 2) > 0
    ),
    by_branch as (
      select e.branch_id,
        count(*)::integer as eligible_carts,
        count(*) filter (
          where e.status = 'abandoned'
             or e.updated_at < now() - make_interval(hours => v_age)
        )::integer as stale_carts
      from eligible e
      group by e.branch_id
    )
    select jsonb_build_object(
      'min_age_hours', v_age,
      'eligible_carts', (select count(*) from eligible),
      'stale_carts', (select count(*) from eligible e
        where e.status = 'abandoned'
           or e.updated_at < now() - make_interval(hours => v_age)),
      'branches', coalesce((
        select jsonb_agg(jsonb_build_object(
          'branch_name_ar', b.name_ar,
          'branch_name_en', b.name_en,
          'eligible_carts', bb.eligible_carts,
          'stale_carts', bb.stale_carts
        ) order by bb.stale_carts desc, b.name_en)
        from (select * from by_branch order by stale_carts desc limit 100) bb
        join core.branches b on b.id = bb.branch_id
      ), '[]'::jsonb)
    )
  );
end;
$$;

revoke all on function public.admin_assistant_abandoned_cart_metrics(integer) from public, anon;
grant execute on function public.admin_assistant_abandoned_cart_metrics(integer) to authenticated;
grant execute on function public.admin_assistant_abandoned_cart_metrics(integer) to service_role;

comment on function public.admin_assistant_abandoned_cart_metrics(integer) is
  'Branch-scoped, customer-identity-free counts of eligible active and abandoned carts.';
