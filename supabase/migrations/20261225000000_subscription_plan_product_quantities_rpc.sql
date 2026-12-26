-- Expose per-product package quantities and per-product remaining balances
-- for customer subscription details and subscription pickup ordering.
begin;

drop function if exists public.subscription_plan_products(uuid);
drop function if exists subscriptions.plan_products_list(uuid);

create function subscriptions.plan_products_list(p_plan_id uuid)
returns table (
  product_id uuid,
  name_ar text,
  name_en text,
  image_url text,
  base_price numeric,
  quantity integer
)
language sql
stable
security definer
set search_path = ''
as $fn$
  select pr.id,
         pr.name_ar,
         pr.name_en,
         pr.image_url,
         pr.base_price,
         pp.quantity
    from subscriptions.plan_products pp
    join catalog.products pr on pr.id = pp.product_id
   where pp.plan_id = p_plan_id
     and pr.is_active
   order by pr.name_en;
$fn$;

create function public.subscription_plan_products(p_plan_id uuid)
returns table (
  product_id uuid,
  name_ar text,
  name_en text,
  image_url text,
  base_price numeric,
  quantity integer
)
language sql
stable
security definer
set search_path = ''
as $fn$
  select * from subscriptions.plan_products_list(p_plan_id);
$fn$;

revoke all on function subscriptions.plan_products_list(uuid) from public, anon;
grant execute on function subscriptions.plan_products_list(uuid) to anon, authenticated;
grant execute on function public.subscription_plan_products(uuid) to anon, authenticated;

drop function if exists public.subscription_pickup_products(uuid, uuid);

create function public.subscription_pickup_products(
  p_subscription_id uuid,
  p_branch_id uuid
)
returns table (
  product_id uuid,
  name_ar text,
  name_en text,
  image_url text,
  allowed_quantity integer,
  used_quantity integer,
  reserved_quantity integer,
  remaining_quantity integer
)
language sql
stable
security definer
set search_path = ''
as $fn$
  select pr.id,
         pr.name_ar,
         pr.name_en,
         pr.image_url,
         case
           when p.product_scope = 'selected' then coalesce(pp.quantity, 1)
           else greatest(0, s.cups_entitled + s.cups_carried_over)
         end as allowed_quantity,
         coalesce(used_stats.qty, 0)::integer as used_quantity,
         coalesce(reserved_stats.qty, 0)::integer as reserved_quantity,
         case
           when p.product_scope = 'selected' then greatest(
             0,
             least(
               coalesce(pp.quantity, 1)
                 - coalesce(used_stats.qty, 0)::integer
                 - coalesce(reserved_stats.qty, 0)::integer,
               greatest(0, s.cups_entitled + s.cups_carried_over - s.cups_used - s.cups_reserved)
             )
           )
           else greatest(0, s.cups_entitled + s.cups_carried_over - s.cups_used - s.cups_reserved)
         end as remaining_quantity
    from subscriptions.subscriptions s
    join subscriptions.plans p on p.id = s.plan_id
    join catalog.products pr on pr.is_active and pr.archived_at is null
    left join subscriptions.plan_products pp
      on pp.plan_id = p.id and pp.product_id = pr.id
    cross join lateral catalog.resolve_effective_price(p_branch_id, pr.id, '{}'::uuid[]) ep
    left join lateral (
      select coalesce(sum(su.quantity), 0)::integer as qty
        from subscriptions.subscription_usage su
       where su.subscription_id = s.id
         and su.product_id = pr.id
    ) used_stats on true
    left join lateral (
      select coalesce(sum(l.quantity), 0)::integer as qty
        from public.subscription_pickup_requests r
        join public.subscription_pickup_request_lines l on l.request_id = r.id
       where r.subscription_id = s.id
         and r.status in ('pending', 'preparing', 'ready')
         and l.product_id = pr.id
    ) reserved_stats on true
   where s.id = p_subscription_id
     and s.user_id = auth.uid()
     and s.status = 'active'
     and s.starts_at <= now()
     and s.ends_at > now()
     and s.admin_removed_at is null
     and exists (
       select 1
         from public.subscription_pickup_branches(p_subscription_id) b
        where b.branch_id = p_branch_id
     )
     and (
       p.product_scope = 'all'
       or pp.product_id is not null
     )
     and ep.is_available
   order by pr.sort_order, pr.id;
$fn$;

revoke all on function public.subscription_pickup_products(uuid, uuid) from public, anon, authenticated;
grant execute on function public.subscription_pickup_products(uuid, uuid) to authenticated;

notify pgrst, 'reload schema';
commit;
