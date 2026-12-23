-- Branch RPCs must enforce the caller's assigned branch scope inside the definer.
-- The previous definitions checked settings.write but let a branch-assigned
-- manager read or mutate every branch. Keep the verified deployed bodies
-- private as implementation helpers, then expose scoped wrappers.

alter function public.admin_branches()
  rename to admin_branches_unscoped_v1;
alter function public.admin_branch_metrics()
  rename to admin_branch_metrics_unscoped_v1;
alter function public.admin_save_branch(jsonb)
  rename to admin_save_branch_unscoped_v1;
alter function public.admin_set_branch_active(uuid, boolean)
  rename to admin_set_branch_active_unscoped_v1;
alter function public.admin_set_branch_image(uuid, text)
  rename to admin_set_branch_image_unscoped_v1;
alter function public.admin_delete_branch(uuid)
  rename to admin_delete_branch_unscoped_v1;
alter function public.admin_save_branch_delivery_zone(
  uuid, uuid, text, text, numeric, numeric, integer, numeric, numeric,
  numeric, text, numeric, numeric, numeric, boolean, jsonb, integer, text
) rename to admin_save_branch_delivery_zone_unscoped_v1;
alter function public.admin_delete_branch_delivery_zone(uuid, uuid)
  rename to admin_delete_branch_delivery_zone_unscoped_v1;

revoke all on function public.admin_branches_unscoped_v1()
  from public, anon, authenticated;
revoke all on function public.admin_branch_metrics_unscoped_v1()
  from public, anon, authenticated;
revoke all on function public.admin_save_branch_unscoped_v1(jsonb)
  from public, anon, authenticated;
revoke all on function public.admin_set_branch_active_unscoped_v1(uuid, boolean)
  from public, anon, authenticated;
revoke all on function public.admin_set_branch_image_unscoped_v1(uuid, text)
  from public, anon, authenticated;
revoke all on function public.admin_delete_branch_unscoped_v1(uuid)
  from public, anon, authenticated;
revoke all on function public.admin_save_branch_delivery_zone_unscoped_v1(
  uuid, uuid, text, text, numeric, numeric, integer, numeric, numeric,
  numeric, text, numeric, numeric, numeric, boolean, jsonb, integer, text
) from public, anon, authenticated;
revoke all on function public.admin_delete_branch_delivery_zone_unscoped_v1(
  uuid, uuid
) from public, anon, authenticated;

create function public.admin_branches()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;

  return coalesce((
    select jsonb_agg(branch_row.value order by
      (branch_row.value->>'is_active')::boolean desc,
      branch_row.value->>'name_ar'
    )
    from jsonb_array_elements(public.admin_branches_unscoped_v1())
      as branch_row(value)
    where identity.can_manage_branch((branch_row.value->>'id')::uuid)
  ), '[]'::jsonb);
end;
$fn$;

create function public.admin_branch_metrics()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;

  return (
    with managed_branches as materialized (
      select b.id, b.is_active, b.latitude, b.longitude
        from core.branches b
       where identity.can_manage_branch(b.id)
    )
    select jsonb_build_object(
      'total', count(*),
      'active', count(*) filter (where b.is_active),
      'inactive', count(*) filter (where not b.is_active),
      'without_location', count(*) filter (
        where b.latitude is null or b.longitude is null
      ),
      'zones_covered', (
        select count(distinct dzb.zone_id)
          from core.delivery_zone_branches dzb
          join core.delivery_zones dz on dz.id = dzb.zone_id
          join managed_branches managed on managed.id = dzb.branch_id
         where dz.is_active and managed.is_active
      ),
      'orders_30d', (
        select count(*)
          from orders.orders o
          join managed_branches managed on managed.id = o.branch_id
         where o.status <> 'cancelled'
           and o.placed_at >= now() - interval '30 days'
      ),
      'staff_assigned', (
        select count(distinct sr.staff_id)
          from identity.staff_roles sr
          join identity.staff_members sm on sm.id = sr.staff_id
          join managed_branches managed on managed.id = sr.branch_id
         where sm.status = 'active'
      )
    )
    from managed_branches b
  );
end;
$fn$;

create function public.admin_save_branch(p_branch jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_branch_id uuid;
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;

  begin
    v_branch_id := nullif(btrim(coalesce(p_branch->>'id', '')), '')::uuid;
  exception when invalid_text_representation then
    raise exception 'invalid branch id' using errcode = '22023';
  end;

  if v_branch_id is null then
    if not identity.manages_all_branches() then
      raise exception 'all-branch management scope required'
        using errcode = '42501';
    end if;
  elsif not identity.can_manage_branch(v_branch_id) then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  return public.admin_save_branch_unscoped_v1(p_branch);
end;
$fn$;

create function public.admin_set_branch_active(p_branch_id uuid, p_active boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  if p_branch_id is null or not identity.can_manage_branch(p_branch_id) then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  return public.admin_set_branch_active_unscoped_v1(p_branch_id, p_active);
end;
$fn$;

create function public.admin_set_branch_image(p_branch_id uuid, p_image_url text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  if p_branch_id is null or not identity.can_manage_branch(p_branch_id) then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  return public.admin_set_branch_image_unscoped_v1(p_branch_id, p_image_url);
end;
$fn$;

create function public.admin_delete_branch(p_branch_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  if p_branch_id is null or not identity.can_manage_branch(p_branch_id) then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  return public.admin_delete_branch_unscoped_v1(p_branch_id);
end;
$fn$;

create function public.admin_save_branch_delivery_zone(
  p_branch_id uuid,
  p_id uuid,
  p_name_ar text,
  p_name_en text,
  p_delivery_fee numeric,
  p_min_order_amount numeric,
  p_estimated_minutes integer,
  p_center_latitude numeric,
  p_center_longitude numeric,
  p_radius_km numeric,
  p_fee_method text,
  p_fee_per_km numeric,
  p_max_delivery_fee numeric,
  p_free_delivery_over numeric,
  p_is_active boolean,
  p_polygon jsonb default null,
  p_priority integer default 100,
  p_description text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  if p_branch_id is null or not identity.can_manage_branch(p_branch_id) then
    raise exception 'branch not managed by caller' using errcode = '42501';
  end if;
  return public.admin_save_branch_delivery_zone_unscoped_v1(
    p_branch_id, p_id, p_name_ar, p_name_en, p_delivery_fee,
    p_min_order_amount, p_estimated_minutes, p_center_latitude,
    p_center_longitude, p_radius_km, p_fee_method, p_fee_per_km,
    p_max_delivery_fee, p_free_delivery_over, p_is_active, p_polygon,
    p_priority, p_description
  );
end;
$fn$;

create function public.admin_delete_branch_delivery_zone(
  p_branch_id uuid,
  p_id uuid
)
returns text
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  if p_branch_id is null or not identity.can_manage_branch(p_branch_id) then
    raise exception 'branch not managed by caller' using errcode = '42501';
  end if;
  return public.admin_delete_branch_delivery_zone_unscoped_v1(p_branch_id, p_id);
end;
$fn$;

revoke all on function public.admin_branches() from public, anon;
grant execute on function public.admin_branches() to authenticated;
revoke all on function public.admin_branch_metrics() from public, anon;
grant execute on function public.admin_branch_metrics() to authenticated;
revoke all on function public.admin_save_branch(jsonb) from public, anon;
grant execute on function public.admin_save_branch(jsonb) to authenticated;
revoke all on function public.admin_set_branch_active(uuid, boolean) from public, anon;
grant execute on function public.admin_set_branch_active(uuid, boolean) to authenticated;
revoke all on function public.admin_set_branch_image(uuid, text) from public, anon;
grant execute on function public.admin_set_branch_image(uuid, text) to authenticated;
revoke all on function public.admin_delete_branch(uuid) from public, anon;
grant execute on function public.admin_delete_branch(uuid) to authenticated;
revoke all on function public.admin_save_branch_delivery_zone(
  uuid, uuid, text, text, numeric, numeric, integer, numeric, numeric,
  numeric, text, numeric, numeric, numeric, boolean, jsonb, integer, text
) from public, anon;
grant execute on function public.admin_save_branch_delivery_zone(
  uuid, uuid, text, text, numeric, numeric, integer, numeric, numeric,
  numeric, text, numeric, numeric, numeric, boolean, jsonb, integer, text
) to authenticated;
revoke all on function public.admin_delete_branch_delivery_zone(uuid, uuid)
  from public, anon;
grant execute on function public.admin_delete_branch_delivery_zone(uuid, uuid)
  to authenticated;

comment on function public.admin_branches() is
  'Return branch details only for branches managed by the authenticated staff member.';
comment on function public.admin_branch_metrics() is
  'Return branch metrics scoped to branches managed by the authenticated staff member.';

-- Publish only tables used to refresh the catalog and branch admin screens.
-- Realtime payloads are nudges; each client re-runs its permission-checked RPC.
do $publication$
declare
  v_table record;
begin
  for v_table in
    select * from (values
      ('catalog', 'products'),
      ('catalog', 'categories'),
      ('catalog', 'product_images'),
      ('core', 'branches'),
      ('core', 'delivery_zone_branches'),
      ('core', 'delivery_zones')
    ) as requested(schema_name, table_name)
  loop
    if not exists (
      select 1 from pg_publication_tables
       where pubname = 'supabase_realtime'
         and schemaname = v_table.schema_name
         and tablename = v_table.table_name
    ) then
      execute format(
        'alter publication supabase_realtime add table %I.%I',
        v_table.schema_name,
        v_table.table_name
      );
    end if;
  end loop;
end;
$publication$;

notify pgrst, 'reload schema';
