begin;

create or replace function public.admin_hr_obligation_dashboard(
  p_as_of date default null,
  p_branch_id uuid default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_today date;
  v_overdue integer;
  v_due_soon integer;
begin
  perform hr.require_permission('hr.obligation.read');
  v_today := coalesce(
    p_as_of,
    (now() at time zone coalesce(nullif(hr.business_time_zone(), ''), 'Asia/Riyadh'))::date
  );
  if p_branch_id is not null and not identity.can_manage_branch(p_branch_id) then
    raise exception 'branch out of scope' using errcode = '42501';
  end if;

  select
    count(*) filter (where o.due_on < v_today)::integer,
    count(*) filter (where o.due_on between v_today and v_today + 30)::integer
    into v_overdue, v_due_soon
    from hr.employee_obligations o
   where o.status not in ('paid', 'verified', 'cancelled')
     and hr.can_access_staff(o.staff_id)
     and (p_branch_id is null or exists (
       select 1 from identity.staff_roles sr
        where sr.staff_id = o.staff_id and sr.branch_id = p_branch_id
     ));

  return jsonb_build_object(
    'overdue', coalesce(v_overdue, 0),
    'due_soon', coalesce(v_due_soon, 0),
    'as_of', v_today,
    'window_days', 30
  );
end;
$fn$;

revoke all on function public.admin_hr_obligation_dashboard(date,uuid)
  from public, anon;
grant execute on function public.admin_hr_obligation_dashboard(date,uuid)
  to authenticated;
comment on function public.admin_hr_obligation_dashboard(date,uuid) is
  'Returns unpaid employee obligation counts overdue or due within 30 days, limited to the caller permission and selected branch staff.';
notify pgrst, 'reload schema';
commit;
