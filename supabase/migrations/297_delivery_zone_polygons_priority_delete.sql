-- Delivery zone management: polygon zones from the admin, a deterministic
-- zone priority, and a delete path that refuses zones with order history.
-- Geometry stays on plpgsql helpers from 068 because PostGIS is not installed.

alter table core.delivery_zones
  add column if not exists description text,
  add column if not exists priority integer not null default 100;

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'ck_zones_priority_range') then
    alter table core.delivery_zones
      add constraint ck_zones_priority_range check (priority between 0 and 1000);
  end if;
  if not exists (select 1 from pg_constraint where conname = 'ck_zones_description_length') then
    alter table core.delivery_zones
      add constraint ck_zones_description_length
      check (description is null or char_length(description) <= 500);
  end if;
end;
$$;

comment on column core.delivery_zones.priority is
  'Lower value wins when several active zones of one branch cover an address. Ties fall back to fee, then name.';

create or replace function core._zone_orient(
  p_ax numeric, p_ay numeric,
  p_bx numeric, p_by numeric,
  p_cx numeric, p_cy numeric
)
returns numeric
language sql
immutable
set search_path = ''
as $fn$
  select (p_bx - p_ax) * (p_cy - p_ay) - (p_by - p_ay) * (p_cx - p_ax);
$fn$;

-- Accepts one GeoJSON Polygon outer ring of [lng, lat] corners that is closed,
-- has 3 to 200 distinct corners, a non-zero area and no crossing edges.
create or replace function core.validate_zone_polygon(p_polygon jsonb)
returns void
language plpgsql
immutable
set search_path = ''
as $fn$
declare
  v_ring jsonb;
  v_pos jsonb;
  v_n int;
  v_m int;
  v_xs numeric[] := '{}';
  v_ys numeric[] := '{}';
  v_area numeric := 0;
  i int;
  j int;
  o1 numeric;
  o2 numeric;
  o3 numeric;
  o4 numeric;
begin
  if p_polygon is null
     or jsonb_typeof(p_polygon) <> 'object'
     or p_polygon ->> 'type' is distinct from 'Polygon'
     or jsonb_typeof(p_polygon -> 'coordinates') is distinct from 'array'
     or jsonb_array_length(p_polygon -> 'coordinates') <> 1
     or jsonb_typeof(p_polygon -> 'coordinates' -> 0) is distinct from 'array' then
    raise exception 'zone shape must be one GeoJSON Polygon outer ring'
      using errcode = '22023';
  end if;

  v_ring := p_polygon -> 'coordinates' -> 0;
  v_n := jsonb_array_length(v_ring);
  if v_n < 4 or v_n > 201 then
    raise exception 'zone polygon needs between 3 and 200 corners'
      using errcode = '22023';
  end if;

  for i in 0..v_n - 1 loop
    v_pos := v_ring -> i;
    if jsonb_typeof(v_pos) <> 'array' or jsonb_array_length(v_pos) <> 2
       or jsonb_typeof(v_pos -> 0) <> 'number'
       or jsonb_typeof(v_pos -> 1) <> 'number' then
      raise exception 'each polygon corner must be [longitude, latitude] numbers'
        using errcode = '22023';
    end if;
    if (v_pos ->> 0)::numeric not between -180 and 180
       or (v_pos ->> 1)::numeric not between -90 and 90 then
      raise exception 'polygon corner is outside the valid coordinate range'
        using errcode = '22023';
    end if;
    v_xs := v_xs || (v_pos ->> 0)::numeric;
    v_ys := v_ys || (v_pos ->> 1)::numeric;
  end loop;

  if v_xs[1] <> v_xs[v_n] or v_ys[1] <> v_ys[v_n] then
    raise exception 'zone polygon ring must be closed' using errcode = '22023';
  end if;

  -- Points 1..v_m are the distinct corners; edge k runs from point k to k + 1.
  v_m := v_n - 1;
  for i in 1..v_m loop
    if v_xs[i] = v_xs[i + 1] and v_ys[i] = v_ys[i + 1] then
      raise exception 'zone polygon has a repeated corner' using errcode = '22023';
    end if;
    v_area := v_area + (v_xs[i] * v_ys[i + 1] - v_xs[i + 1] * v_ys[i]);
  end loop;
  if v_area = 0 then
    raise exception 'zone polygon has no area' using errcode = '22023';
  end if;

  for i in 1..v_m loop
    for j in i + 2..v_m loop
      if i = 1 and j = v_m then
        continue; -- first and last edges meet at the closing corner
      end if;
      o1 := core._zone_orient(v_xs[i], v_ys[i], v_xs[i + 1], v_ys[i + 1], v_xs[j], v_ys[j]);
      o2 := core._zone_orient(v_xs[i], v_ys[i], v_xs[i + 1], v_ys[i + 1], v_xs[j + 1], v_ys[j + 1]);
      o3 := core._zone_orient(v_xs[j], v_ys[j], v_xs[j + 1], v_ys[j + 1], v_xs[i], v_ys[i]);
      o4 := core._zone_orient(v_xs[j], v_ys[j], v_xs[j + 1], v_ys[j + 1], v_xs[i + 1], v_ys[i + 1]);
      if o1 = 0 and o2 = 0 then
        if greatest(least(v_xs[i], v_xs[i + 1]), least(v_xs[j], v_xs[j + 1]))
             <= least(greatest(v_xs[i], v_xs[i + 1]), greatest(v_xs[j], v_xs[j + 1]))
           and greatest(least(v_ys[i], v_ys[i + 1]), least(v_ys[j], v_ys[j + 1]))
             <= least(greatest(v_ys[i], v_ys[i + 1]), greatest(v_ys[j], v_ys[j + 1])) then
          raise exception 'zone polygon edges must not overlap'
            using errcode = '22023';
        end if;
      elsif sign(o1) * sign(o2) <= 0 and sign(o3) * sign(o4) <= 0 then
        raise exception 'zone polygon edges must not cross or touch'
          using errcode = '22023';
      end if;
    end loop;
  end loop;
end;
$fn$;

comment on function core.validate_zone_polygon(jsonb) is
  'Rejects zone polygons that are not one simple, closed GeoJSON outer ring.';

-- Replaces the 15-argument version. The new trailing arguments have defaults,
-- so builds that still send the original 15 named arguments keep working.
drop function if exists public.admin_save_branch_delivery_zone(
  uuid,uuid,text,text,numeric,numeric,integer,numeric,numeric,numeric,text,numeric,numeric,numeric,boolean
);

create or replace function public.admin_save_branch_delivery_zone(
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
declare
  v_id uuid;
  v_brand_id uuid;
  v_shared boolean := false;
  v_lat numeric := p_center_latitude;
  v_lng numeric := p_center_longitude;
  v_radius numeric := p_radius_km;
  v_description text := nullif(btrim(coalesce(p_description, '')), '');
begin
  if not identity.is_staff()
     or not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  if p_branch_id is null then
    raise exception 'branch is required' using errcode = '22023';
  end if;
  select b.brand_id into v_brand_id
    from core.branches b where b.id = p_branch_id;
  if v_brand_id is null then
    raise exception 'branch not found' using errcode = 'P0002';
  end if;
  if nullif(btrim(coalesce(p_name_ar, '')), '') is null then
    raise exception 'the delivery zone needs an Arabic name' using errcode = '22023';
  end if;

  if p_polygon is not null then
    perform core.validate_zone_polygon(p_polygon);
    -- A polygon replaces the radius shape, so centre and radius are cleared.
    v_lat := null;
    v_lng := null;
    v_radius := null;
  elsif v_lat is null or v_lng is null
     or v_lat not between -90 and 90
     or v_lng not between -180 and 180
     or v_radius is null or v_radius <= 0 then
    raise exception 'a valid center and positive radius are required' using errcode = '22023';
  end if;

  if p_fee_method is null or p_fee_method not in ('fixed', 'per_km', 'free')
     or (p_fee_method = 'per_km' and coalesce(p_fee_per_km, 0) <= 0) then
    raise exception 'invalid delivery fee rule' using errcode = '22023';
  end if;
  if coalesce(p_delivery_fee, 0) < 0
     or coalesce(p_min_order_amount, 0) < 0
     or (p_estimated_minutes is not null and p_estimated_minutes <= 0)
     or (p_max_delivery_fee is not null and p_max_delivery_fee < 0)
     or (p_free_delivery_over is not null and p_free_delivery_over < 0) then
    raise exception 'delivery fees and limits cannot be negative' using errcode = '22023';
  end if;
  if p_priority is null or p_priority not between 0 and 1000 then
    raise exception 'zone priority must be between 0 and 1000' using errcode = '22023';
  end if;
  if char_length(coalesce(v_description, '')) > 500 then
    raise exception 'zone description is limited to 500 characters' using errcode = '22023';
  end if;

  if p_id is not null then
    if not exists (
      select 1 from core.delivery_zone_branches dzb
       where dzb.zone_id = p_id and dzb.branch_id = p_branch_id
    ) then
      raise exception 'delivery zone is not assigned to this branch' using errcode = '42501';
    end if;
    if not exists (
      select 1 from core.delivery_zones dz
       where dz.id = p_id and dz.brand_id = v_brand_id
    ) then
      raise exception 'delivery zone not found' using errcode = 'P0002';
    end if;
    select count(*) > 1 into v_shared
      from core.delivery_zone_branches dzb where dzb.zone_id = p_id;
  end if;

  if p_id is null or v_shared then
    insert into core.delivery_zones (
      brand_id, name_ar, name_en, delivery_fee, min_order_amount,
      estimated_minutes, center_latitude, center_longitude, radius_km,
      polygon, fee_method, fee_per_km, max_delivery_fee, free_delivery_over,
      is_active, priority, description
    ) values (
      v_brand_id, btrim(p_name_ar),
      coalesce(nullif(btrim(p_name_en), ''), btrim(p_name_ar)),
      coalesce(p_delivery_fee, 0), coalesce(p_min_order_amount, 0),
      p_estimated_minutes, v_lat, v_lng, v_radius,
      p_polygon, p_fee_method, p_fee_per_km, p_max_delivery_fee, p_free_delivery_over,
      coalesce(p_is_active, true), p_priority, v_description
    ) returning id into v_id;

    if v_shared then
      delete from core.delivery_zone_branches dzb
       where dzb.zone_id = p_id and dzb.branch_id = p_branch_id;
    end if;
    insert into core.delivery_zone_branches (zone_id, branch_id)
    values (v_id, p_branch_id);
    return v_id;
  end if;

  update core.delivery_zones dz
     set name_ar = btrim(p_name_ar),
         name_en = coalesce(nullif(btrim(p_name_en), ''), btrim(p_name_ar)),
         delivery_fee = coalesce(p_delivery_fee, 0),
         min_order_amount = coalesce(p_min_order_amount, 0),
         estimated_minutes = p_estimated_minutes,
         center_latitude = v_lat,
         center_longitude = v_lng,
         radius_km = v_radius,
         polygon = p_polygon,
         fee_method = p_fee_method,
         fee_per_km = p_fee_per_km,
         max_delivery_fee = p_max_delivery_fee,
         free_delivery_over = p_free_delivery_over,
         is_active = coalesce(p_is_active, true),
         priority = p_priority,
         description = v_description
   where dz.id = p_id;
  return p_id;
end;
$fn$;

revoke all on function public.admin_save_branch_delivery_zone(
  uuid,uuid,text,text,numeric,numeric,integer,numeric,numeric,numeric,text,numeric,numeric,numeric,boolean,jsonb,integer,text
) from public, anon;
grant execute on function public.admin_save_branch_delivery_zone(
  uuid,uuid,text,text,numeric,numeric,integer,numeric,numeric,numeric,text,numeric,numeric,numeric,boolean,jsonb,integer,text
) to authenticated, service_role;

-- Removes a zone from one branch. The zone row is deleted only when no branch
-- uses it anymore and no order references it. Zones with order history must be
-- disabled instead, because orders.delivery_zone_id is ON DELETE RESTRICT.
create or replace function public.admin_delete_branch_delivery_zone(
  p_branch_id uuid,
  p_id uuid
)
returns text
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_brand_id uuid;
begin
  if not identity.is_staff()
     or not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  select b.brand_id into v_brand_id
    from core.branches b where b.id = p_branch_id;
  if v_brand_id is null then
    raise exception 'branch not found' using errcode = 'P0002';
  end if;
  if not exists (
    select 1
      from core.delivery_zone_branches dzb
      join core.delivery_zones dz on dz.id = dzb.zone_id
     where dzb.zone_id = p_id
       and dzb.branch_id = p_branch_id
       and dz.brand_id = v_brand_id
  ) then
    raise exception 'delivery zone is not assigned to this branch' using errcode = '42501';
  end if;

  delete from core.delivery_zone_branches
   where zone_id = p_id and branch_id = p_branch_id;

  if exists (select 1 from core.delivery_zone_branches where zone_id = p_id) then
    return 'unlinked';
  end if;

  if exists (select 1 from orders.orders o where o.delivery_zone_id = p_id) then
    raise exception 'delivery zone has order history; disable it instead of deleting'
      using errcode = '23503';
  end if;

  delete from core.delivery_zones where id = p_id;
  return 'deleted';
end;
$fn$;

revoke all on function public.admin_delete_branch_delivery_zone(uuid, uuid) from public, anon;
grant execute on function public.admin_delete_branch_delivery_zone(uuid, uuid)
  to authenticated, service_role;

-- Same resolution as 068, with the zone priority deciding first.
create or replace function public.resolve_delivery_zone(
  p_branch_id uuid,
  p_lat numeric,
  p_lng numeric
)
returns table (
  id uuid,
  name_ar text,
  name_en text,
  distance_km numeric,
  delivery_fee numeric,
  min_order_amount numeric,
  estimated_minutes integer
)
language sql
stable
set search_path = ''
as $fn$
  select dz.id, dz.name_ar, dz.name_en,
         core.geo_distance_km(b.latitude, b.longitude, p_lat, p_lng),
         core.delivery_zone_fee(dz.id, p_branch_id, p_lat, p_lng, 0),
         dz.min_order_amount, dz.estimated_minutes
    from core.delivery_zones dz
    join core.delivery_zone_branches dzb
      on dzb.zone_id = dz.id and dzb.branch_id = p_branch_id
    join core.branches b on b.id = p_branch_id
   where dz.is_active
     and core.zone_covers_point(dz.id, p_lat, p_lng)
   order by dz.priority, 4 nulls last, 5, dz.name_en;
$fn$;

notify pgrst, 'reload schema';
