begin;

-- `identity.is_admin()` is not defined in this schema. Customer reservation
-- inbox RPCs must use the established active-staff branch scope helper.
create or replace function public.admin_list_customer_reservations(
  p_branch_id uuid default null,
  p_status text default null,
  p_limit integer default 100,
  p_offset integer default 0
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_limit integer := greatest(1, least(coalesce(p_limit, 100), 200));
  v_offset integer := greatest(0, coalesce(p_offset, 0));
  v_status text := nullif(btrim(coalesce(p_status, '')), '');
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('tables.read')
     and not identity.has_permission('tables.manage') then
    raise exception 'missing permission: tables.read' using errcode = '42501';
  end if;

  return coalesce((
    select jsonb_agg(row_to_json(x)::jsonb order by x.reserved_for desc)
    from (
      select
        r.id, r.branch_id, r.table_id, r.user_id, r.source, r.status,
        r.reservation_type,
        r.reserved_for, r.reserved_until, r.duration_minutes, r.party_size,
        r.customer_name, r.customer_phone, r.note, r.customer_note, r.admin_note,
        r.reviewed_at, r.reviewed_by, r.created_at, r.updated_at,
        coalesce(pr.full_name, pr.phone, r.user_id::text) as owner_label,
        b.name_ar as branch_name_ar, b.name_en as branch_name_en,
        t.name as table_name, t.area as table_area
      from floor.reservations r
      left join identity.profiles pr on pr.id = r.user_id
      left join core.branches b on b.id = r.branch_id
      left join floor.tables t on t.id = r.table_id
      where r.source = 'customer'
        and (p_branch_id is null or r.branch_id = p_branch_id)
        and (v_status is null or r.status = v_status)
        and identity.can_manage_branch(r.branch_id)
      order by r.reserved_for desc
      limit v_limit offset v_offset
    ) x
  ), '[]'::jsonb);
end;
$fn$;
revoke all on function public.admin_list_customer_reservations(uuid, text, integer, integer)
  from public, anon;
grant execute on function public.admin_list_customer_reservations(uuid, text, integer, integer)
  to authenticated;

create or replace function public.admin_set_customer_reservation_status(
  p_id uuid,
  p_status text,
  p_admin_note text default null,
  p_table_id uuid default null,
  p_cancellation_reason text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_status text := lower(btrim(coalesce(p_status, '')));
  v_res floor.reservations%rowtype;
  v_staff uuid;
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if v_status not in ('approved', 'rejected', 'cancelled', 'completed', 'no_show', 'confirmed') then
    raise exception 'invalid status';
  end if;

  select * into v_res from floor.reservations where id = p_id for update;
  if not found then return jsonb_build_object('ok', false, 'reason', 'not_found'); end if;
  if not identity.can_manage_branch(v_res.branch_id) then
    raise exception 'branch out of scope' using errcode = '42501';
  end if;
  if not identity.has_permission('tables.manage') then
    raise exception 'missing permission: tables.manage' using errcode = '42501';
  end if;

  if p_table_id is not null then
    if not exists (
      select 1 from floor.tables t
      where t.id = p_table_id and t.branch_id = v_res.branch_id and t.is_active = true
    ) then
      return jsonb_build_object('ok', false, 'reason', 'invalid_table');
    end if;
  end if;

  select s.id into v_staff
    from identity.staff_members s
   where s.user_id = auth.uid()
   limit 1;

  update floor.reservations
     set status = v_status,
         admin_note = coalesce(nullif(btrim(coalesce(p_admin_note, '')), ''), admin_note),
         table_id = coalesce(p_table_id, table_id),
         reviewed_by = coalesce(v_staff, reviewed_by),
         reviewed_at = now(),
         cancelled_at = case when v_status in ('rejected', 'cancelled') then now() else cancelled_at end,
         completed_at = case when v_status = 'completed' then now() else completed_at end,
         updated_at = now()
   where id = p_id;

  return jsonb_build_object('ok', true, 'reason', '');
exception
  when sqlstate '23P01' then
    return jsonb_build_object('ok', false, 'reason', 'overlap');
end;
$fn$;
revoke all on function public.admin_set_customer_reservation_status(uuid, text, text, uuid, text)
  from public, anon;
grant execute on function public.admin_set_customer_reservation_status(uuid, text, text, uuid, text)
  to authenticated;

notify pgrst, 'reload schema';
commit;
