-- Forward-only release for the owner-authorized AI assistant implementation.

-- Bounded delivery-zone reads for the administration agent. Geometry is kept
-- private; only operational fee and coverage metadata for managed branches is
-- returned.
create or replace function public.admin_assistant_delivery_zone_directory(
  p_search text default null,
  p_branch_id uuid default null,
  p_limit integer default 30
) returns jsonb
language plpgsql security definer set search_path = ''
as $fn$
declare
  v_search text := btrim(coalesce(p_search, ''));
  v_limit integer := greatest(1, least(coalesce(p_limit, 30), 50));
  v_total integer;
  v_rows jsonb;
begin
  if not identity.is_staff()
     or not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  if p_branch_id is not null and not identity.can_manage_branch(p_branch_id) then
    raise exception 'branch not managed by the caller' using errcode = '42501';
  end if;
  if length(v_search) not between 2 and 120 then
    raise exception 'delivery zone search must be between 2 and 120 characters' using errcode = '22023';
  end if;

  with accessible as (
    select dz.id, dz.name_ar, dz.name_en, dz.delivery_fee,
      dz.min_order_amount, dz.estimated_minutes, dz.fee_method,
      dz.fee_per_km, dz.max_delivery_fee, dz.free_delivery_over,
      dz.is_active, dz.radius_km, dz.polygon,
      coalesce(array_agg(distinct b.id::text) filter (where b.id is not null), '{}'::text[]) as branch_ids,
      coalesce(array_agg(distinct coalesce(nullif(b.name_en, ''), b.name_ar)) filter (where b.id is not null), '{}'::text[]) as branch_names
    from core.delivery_zones dz
    join core.delivery_zone_branches dzb on dzb.zone_id = dz.id
    join core.branches b on b.id = dzb.branch_id
      and identity.can_manage_branch(b.id)
      and (p_branch_id is null or b.id = p_branch_id)
    where dz.name_ar ilike '%' || v_search || '%'
       or dz.name_en ilike '%' || v_search || '%'
    group by dz.id
  )
  select count(*)::integer into v_total from accessible;

  with accessible as (
    select dz.id, dz.name_ar, dz.name_en, dz.delivery_fee,
      dz.min_order_amount, dz.estimated_minutes, dz.fee_method,
      dz.fee_per_km, dz.max_delivery_fee, dz.free_delivery_over,
      dz.is_active, dz.radius_km, dz.polygon,
      coalesce(array_agg(distinct b.id::text) filter (where b.id is not null), '{}'::text[]) as branch_ids,
      coalesce(array_agg(distinct coalesce(nullif(b.name_en, ''), b.name_ar)) filter (where b.id is not null), '{}'::text[]) as branch_names
    from core.delivery_zones dz
    join core.delivery_zone_branches dzb on dzb.zone_id = dz.id
    join core.branches b on b.id = dzb.branch_id
      and identity.can_manage_branch(b.id)
      and (p_branch_id is null or b.id = p_branch_id)
    where dz.name_ar ilike '%' || v_search || '%'
       or dz.name_en ilike '%' || v_search || '%'
    group by dz.id
  ), page as (
    select * from accessible order by name_en, id limit v_limit
  )
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', p.id,
    'name_ar', p.name_ar,
    'name_en', p.name_en,
    'delivery_fee', p.delivery_fee,
    'min_order_amount', p.min_order_amount,
    'estimated_minutes', p.estimated_minutes,
    'fee_method', p.fee_method,
    'fee_per_km', p.fee_per_km,
    'max_delivery_fee', p.max_delivery_fee,
    'free_delivery_over', p.free_delivery_over,
    'is_active', p.is_active,
    'coverage_type', case when p.polygon is not null then 'polygon'
      when p.radius_km is not null then 'radius' else 'legacy_unbounded' end,
    'radius_km', p.radius_km,
    'branch_ids', p.branch_ids,
    'branch_names', p.branch_names
  ) order by p.name_en, p.id), '[]'::jsonb) into v_rows from page p;

  return jsonb_build_object('zones', v_rows, 'total', v_total,
    'limit', v_limit, 'truncated', v_total > v_limit,
    'branch_id', p_branch_id);
end;
$fn$;
revoke all on function public.admin_assistant_delivery_zone_directory(text, uuid, integer) from public, anon;
grant execute on function public.admin_assistant_delivery_zone_directory(text, uuid, integer) to authenticated;
comment on function public.admin_assistant_delivery_zone_directory(text, uuid, integer) is
  'Bounded delivery zone directory for staff with settings.write; rows are limited to branches the caller manages and polygon geometry is never returned.';
notify pgrst, 'reload schema';
