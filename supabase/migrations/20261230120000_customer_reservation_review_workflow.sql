begin;

-- Review a customer request in one transaction. Confirmation must assign a
-- compatible active space before the existing reservation overlap trigger is
-- allowed to make the booking hold that space.
create or replace function public.admin_review_customer_reservation(
  p_id uuid,
  p_accept boolean,
  p_table_id uuid default null,
  p_admin_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_res floor.reservations%rowtype;
  v_space floor.tables%rowtype;
  v_space_id uuid;
  v_staff uuid;
  v_status text;
begin
  if not identity.is_staff()
     or not identity.has_permission('tables.manage') then
    raise exception 'missing permission: tables.manage'
      using errcode = '42501';
  end if;

  select * into v_res
    from floor.reservations r
   where r.id = p_id
     and r.source = 'customer'
   for update;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if not identity.can_manage_branch(v_res.branch_id) then
    raise exception 'branch out of scope' using errcode = '42501';
  end if;
  if v_res.status <> 'pending' then
    return jsonb_build_object('ok', false, 'reason', 'not_pending');
  end if;

  if p_accept then
    v_space_id := coalesce(p_table_id, v_res.table_id);
    if v_space_id is null then
      return jsonb_build_object('ok', false, 'reason', 'space_required');
    end if;

    select * into v_space
      from floor.tables t
     where t.id = v_space_id
       and t.branch_id = v_res.branch_id
       and t.is_active
   for share;
    if not found then
      return jsonb_build_object('ok', false, 'reason', 'invalid_space');
    end if;
    if (v_res.reservation_type = 'room' and v_space.area <> 'private_room')
       or (v_res.reservation_type = 'table'
           and v_space.area = 'private_room') then
      return jsonb_build_object('ok', false, 'reason', 'invalid_space');
    end if;
    if v_space.capacity < v_res.party_size then
      return jsonb_build_object('ok', false, 'reason', 'party_too_large');
    end if;
    if v_res.reserved_for <= now() + interval '30 minutes'
       and exists (
         select 1
           from orders.orders o
          where o.floor_table_id = v_space_id
            and o.status not in ('completed', 'cancelled')
       ) then
      return jsonb_build_object('ok', false, 'reason', 'table_busy');
    end if;
    v_status := 'confirmed';
  else
    v_space_id := v_res.table_id;
    v_status := 'rejected';
  end if;

  select s.id into v_staff
    from identity.staff_members s
   where s.user_id = auth.uid()
   limit 1;

  update floor.reservations
     set status = v_status,
         table_id = v_space_id,
         reviewed_by = coalesce(v_staff, reviewed_by),
         reviewed_at = now(),
         approved_at = case when p_accept then now() else approved_at end,
         rejected_at = case when p_accept then rejected_at else now() end,
         admin_note = coalesce(
           nullif(btrim(coalesce(p_admin_note, '')), ''),
           admin_note
         ),
         updated_at = now()
   where id = p_id;

  perform identity.audit(
    'floor.reservation.customer_review',
    'floor_reservation',
    p_id,
    jsonb_build_object('status', v_res.status, 'table_id', v_res.table_id),
    jsonb_build_object('status', v_status, 'table_id', v_space_id),
    v_res.branch_id
  );

  return jsonb_build_object('ok', true, 'reason', '');
exception
  when sqlstate '23P01' then
    return jsonb_build_object('ok', false, 'reason', 'overlap');
end;
$fn$;

comment on function public.admin_review_customer_reservation(uuid, boolean, uuid, text) is
  'Accept or reject a pending customer table/room request. Acceptance assigns '
  'a compatible space and confirms atomically.';

revoke all on function public.admin_review_customer_reservation(uuid, boolean, uuid, text)
  from public, anon;
grant execute on function public.admin_review_customer_reservation(uuid, boolean, uuid, text)
  to authenticated;

commit;
