-- Forward-only release for the owner-authorized AI assistant implementation.

-- Bounded branch settings and pickup schedule reads for the administration agent.
create or replace function public.admin_assistant_managed_settings_branches()
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare v_total integer;
begin
  if not identity.is_staff() or not identity.has_permission('settings.write') then
    raise exception 'settings permission required' using errcode = '42501';
  end if;
  select count(*) into v_total from core.branches b
   where identity.can_manage_branch(b.id);
  return jsonb_build_object(
    'total', v_total, 'complete', v_total <= 50,
    'branches', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', id, 'code', code, 'name_ar', name_ar,
        'name_en', name_en, 'is_active', is_active) order by code)
      from (select b.id, b.code, b.name_ar, b.name_en, b.is_active
              from core.branches b where identity.can_manage_branch(b.id)
             order by b.code limit 50) scoped
    ), '[]'::jsonb)
  );
end;
$$;

create or replace function public.admin_assistant_pickup_schedule(p_branch_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare v_branch core.branches%rowtype; v_windows integer;
begin
  if not identity.is_staff() or not identity.has_permission('settings.write')
     or not identity.can_manage_branch(p_branch_id) then
    raise exception 'settings permission or branch scope required' using errcode = '42501';
  end if;
  select * into v_branch from core.branches where id = p_branch_id;
  if not found then raise exception 'branch not found' using errcode = '22023'; end if;
  select count(*) into v_windows from core.branch_pickup_windows
   where branch_id = p_branch_id;
  return jsonb_build_object(
    'branch_id', v_branch.id, 'branch_name_ar', v_branch.name_ar,
    'branch_name_en', v_branch.name_en, 'time_zone', v_branch.time_zone,
    'windows_total', v_windows, 'windows_complete', v_windows <= 50,
    'windows', coalesce((
      select jsonb_agg(jsonb_build_object(
        'weekday', weekday, 'opens_at', opens_at, 'closes_at', closes_at,
        'slot_minutes', slot_minutes, 'capacity', capacity,
        'prep_minutes', prep_minutes, 'enabled', enabled)
        order by weekday, opens_at)
      from (select weekday, opens_at, closes_at, slot_minutes, capacity,
                   prep_minutes, enabled from core.branch_pickup_windows
             where branch_id = p_branch_id
             order by weekday, opens_at limit 50) bounded
    ), '[]'::jsonb),
    'exceptions', coalesce((
      select jsonb_agg(jsonb_build_object(
        'date', exception_date, 'closed', closed, 'opens_at', opens_at,
        'closes_at', closes_at, 'slot_minutes', slot_minutes,
        'capacity', capacity) order by exception_date)
      from core.branch_pickup_exceptions
      where branch_id = p_branch_id and exception_date >= current_date
        and exception_date <= current_date + 31
    ), '[]'::jsonb)
  );
end;
$$;

revoke all on function public.admin_assistant_managed_settings_branches() from public, anon;
revoke all on function public.admin_assistant_pickup_schedule(uuid) from public, anon;
grant execute on function public.admin_assistant_managed_settings_branches() to authenticated;
grant execute on function public.admin_assistant_pickup_schedule(uuid) to authenticated;
