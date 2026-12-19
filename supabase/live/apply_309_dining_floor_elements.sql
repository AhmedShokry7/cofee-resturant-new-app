-- Save movable entrance, cashier and preparation-area positions per branch.
-- Paste this file into the Supabase SQL Editor and run it once.
begin;

create or replace function public.admin_list_dining_floor_elements(
  p_branch_id uuid
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_positions jsonb;
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('tables.read')
     and not identity.has_permission('tables.manage') then
    raise exception 'missing permission: tables.read' using errcode = '42501';
  end if;
  if not identity.can_manage_branch(p_branch_id) then
    raise exception 'branch out of scope' using errcode = '42501';
  end if;

  select b.settings->'dining_floor_layout'
    into v_positions
    from core.branches b
   where b.id = p_branch_id;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if coalesce(jsonb_typeof(v_positions), '') <> 'object' then
    v_positions := '{}'::jsonb;
  end if;
  return jsonb_build_object('ok', true, 'positions', v_positions);
end;
$fn$;
revoke all on function public.admin_list_dining_floor_elements(uuid)
  from public, anon;
grant execute on function public.admin_list_dining_floor_elements(uuid)
  to authenticated;

create or replace function public.admin_set_dining_floor_element_position(
  p_branch_id uuid,
  p_element_id text,
  p_x double precision,
  p_y double precision
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_positions jsonb;
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('tables.manage') then
    raise exception 'missing permission: tables.manage' using errcode = '42501';
  end if;
  if not identity.can_manage_branch(p_branch_id) then
    raise exception 'branch out of scope' using errcode = '42501';
  end if;
  if p_element_id is null
     or p_element_id not in ('prep_area', 'cashier', 'entrance') then
    return jsonb_build_object('ok', false, 'reason', 'invalid_element');
  end if;
  if p_x is null or p_y is null
     or p_x not between 0 and 1 or p_y not between 0 and 1 then
    return jsonb_build_object('ok', false, 'reason', 'invalid_position');
  end if;

  select b.settings->'dining_floor_layout'
    into v_positions
    from core.branches b
   where b.id = p_branch_id
   for update;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if coalesce(jsonb_typeof(v_positions), '') <> 'object' then
    v_positions := '{}'::jsonb;
  end if;

  update core.branches b
     set settings = coalesce(b.settings, '{}'::jsonb) || jsonb_build_object(
       'dining_floor_layout',
       v_positions || jsonb_build_object(
         p_element_id,
         jsonb_build_object('x', p_x, 'y', p_y)
       )
     ),
         updated_at = now()
   where b.id = p_branch_id;
  return jsonb_build_object('ok', true, 'reason', '');
end;
$fn$;
revoke all on function public.admin_set_dining_floor_element_position(
  uuid, text, double precision, double precision
) from public, anon;
grant execute on function public.admin_set_dining_floor_element_position(
  uuid, text, double precision, double precision
) to authenticated;

create or replace function public.admin_save_dining_floor_layout(
  p_branch_id uuid,
  p_table_positions jsonb,
  p_element_positions jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_branch_settings jsonb;
  v_element_layout jsonb;
  v_key text;
  v_position jsonb;
  v_table_id uuid;
  v_x double precision;
  v_y double precision;
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('tables.manage') then
    raise exception 'missing permission: tables.manage' using errcode = '42501';
  end if;
  if not identity.can_manage_branch(p_branch_id) then
    raise exception 'branch out of scope' using errcode = '42501';
  end if;
  if coalesce(jsonb_typeof(p_table_positions), '') <> 'object'
     or coalesce(jsonb_typeof(p_element_positions), '') <> 'object' then
    return jsonb_build_object('ok', false, 'reason', 'invalid_payload');
  end if;

  select coalesce(b.settings, '{}'::jsonb)
    into v_branch_settings
    from core.branches b
   where b.id = p_branch_id
   for update;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;

  -- Validate every changed table before writing anything so the save is atomic.
  for v_key, v_position in
    select key, value from jsonb_each(p_table_positions)
  loop
    if v_key !~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
       or coalesce(jsonb_typeof(v_position), '') <> 'object'
       or coalesce(jsonb_typeof(v_position->'x'), '') <> 'number'
       or coalesce(jsonb_typeof(v_position->'y'), '') <> 'number' then
      return jsonb_build_object('ok', false, 'reason', 'invalid_position');
    end if;
    v_table_id := v_key::uuid;
    v_x := (v_position->>'x')::double precision;
    v_y := (v_position->>'y')::double precision;
    if v_x not between 0 and 1 or v_y not between 0 and 1 then
      return jsonb_build_object('ok', false, 'reason', 'invalid_position');
    end if;
    perform 1 from floor.tables t
     where t.id = v_table_id and t.branch_id = p_branch_id
     for update;
    if not found then
      return jsonb_build_object('ok', false, 'reason', 'not_found');
    end if;
  end loop;

  v_element_layout := v_branch_settings->'dining_floor_layout';
  if coalesce(jsonb_typeof(v_element_layout), '') <> 'object' then
    v_element_layout := '{}'::jsonb;
  end if;

  for v_key, v_position in
    select key, value from jsonb_each(p_element_positions)
  loop
    if v_key not in ('prep_area', 'cashier', 'entrance')
       or coalesce(jsonb_typeof(v_position), '') <> 'object'
       or coalesce(jsonb_typeof(v_position->'x'), '') <> 'number'
       or coalesce(jsonb_typeof(v_position->'y'), '') <> 'number' then
      return jsonb_build_object('ok', false, 'reason', 'invalid_position');
    end if;
    v_x := (v_position->>'x')::double precision;
    v_y := (v_position->>'y')::double precision;
    if v_x not between 0 and 1 or v_y not between 0 and 1 then
      return jsonb_build_object('ok', false, 'reason', 'invalid_position');
    end if;
  end loop;

  for v_key, v_position in
    select key, value from jsonb_each(p_table_positions)
  loop
    v_table_id := v_key::uuid;
    update floor.tables t
       set layout_x = (v_position->>'x')::double precision,
           layout_y = (v_position->>'y')::double precision,
           updated_at = now()
     where t.id = v_table_id and t.branch_id = p_branch_id;
  end loop;

  if p_element_positions <> '{}'::jsonb then
    update core.branches b
       set settings = v_branch_settings || jsonb_build_object(
         'dining_floor_layout', v_element_layout || p_element_positions
       ),
           updated_at = now()
     where b.id = p_branch_id;
  end if;

  return jsonb_build_object('ok', true, 'reason', '');
end;
$fn$;
revoke all on function public.admin_save_dining_floor_layout(uuid, jsonb, jsonb)
  from public, anon;
grant execute on function public.admin_save_dining_floor_layout(uuid, jsonb, jsonb)
  to authenticated;

notify pgrst, 'reload schema';
commit;
