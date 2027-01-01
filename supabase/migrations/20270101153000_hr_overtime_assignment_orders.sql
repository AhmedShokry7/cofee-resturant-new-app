-- Article 29 requires a written/electronic overtime assignment directed to
-- the worker, stating the assigned overtime hours and days. Keep this order
-- distinct from Article 22 annual-cap consent and from payroll calculation.
begin;

create table hr.overtime_assignment_orders (
  id uuid primary key default gen_random_uuid(),
  staff_id uuid not null references identity.staff_members(id) on delete restrict,
  branch_id uuid not null references core.branches(id) on delete restrict,
  work_date date not null,
  planned_hours numeric(5,2) not null check (planned_hours > 0 and planned_hours <= 24),
  reason text not null check (length(btrim(reason)) between 1 and 500),
  issued_by uuid not null references identity.staff_members(id) on delete restrict,
  issued_at timestamptz not null default now()
);

create index ix_hr_overtime_assignment_worker_date
  on hr.overtime_assignment_orders(staff_id, work_date desc, issued_at desc);

create table hr.overtime_assignment_receipts (
  id uuid primary key default gen_random_uuid(),
  assignment_id uuid not null references hr.overtime_assignment_orders(id) on delete restrict,
  staff_id uuid not null references identity.staff_members(id) on delete restrict,
  received_at timestamptz not null default now(),
  unique (assignment_id, staff_id)
);

alter table hr.overtime_assignment_orders enable row level security;
alter table hr.overtime_assignment_receipts enable row level security;
revoke all on table hr.overtime_assignment_orders, hr.overtime_assignment_receipts
  from public, anon, authenticated, service_role;

create or replace function public.admin_hr_issue_overtime_assignment(
  p_staff_id uuid,
  p_branch_id uuid,
  p_work_date date,
  p_planned_hours numeric,
  p_reason text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_id uuid;
begin
  v_me := hr.require_permission('hr.schedule.manage');
  if p_staff_id is null or p_branch_id is null or p_work_date is null
     or p_planned_hours is null or p_planned_hours <= 0
     or p_planned_hours > 24
     or nullif(btrim(coalesce(p_reason, '')), '') is null
     or length(btrim(coalesce(p_reason, ''))) > 500 then
    raise exception 'worker, branch, date, hours and a short assignment reason are required'
      using errcode = '22023';
  end if;
  if not identity.can_manage_branch(p_branch_id)
     or not exists (
       select 1 from core.branches b
        where b.id = p_branch_id and b.is_active
     ) then
    raise exception 'branch out of scope or inactive' using errcode = '42501';
  end if;
  perform hr.assert_staff_access(p_staff_id);
  if not exists (
    select 1
      from identity.staff_members sm
      left join hr.employment_records er on er.staff_id = sm.id
     where sm.id = p_staff_id
       and sm.status = 'active'
       and coalesce(er.employment_status, 'active') <> 'terminated'
  ) then
    raise exception 'employee not found or inactive' using errcode = 'P0002';
  end if;

  insert into hr.overtime_assignment_orders (
    staff_id, branch_id, work_date, planned_hours, reason, issued_by
  ) values (
    p_staff_id, p_branch_id, p_work_date, round(p_planned_hours, 2),
    left(btrim(p_reason), 500), v_me
  ) returning id into v_id;

  perform identity.audit(
    'hr.overtime_assignment.issue', 'overtime_assignment', v_id, null,
    jsonb_build_object(
      'staff_id', p_staff_id, 'branch_id', p_branch_id,
      'work_date', p_work_date, 'planned_hours', round(p_planned_hours, 2),
      'reason', left(btrim(p_reason), 500)
    ), null
  );
  return jsonb_build_object(
    'id', v_id, 'staff_id', p_staff_id, 'branch_id', p_branch_id,
    'work_date', p_work_date, 'planned_hours', round(p_planned_hours, 2),
    'reason', left(btrim(p_reason), 500), 'issued_at', now()
  );
end;
$fn$;
revoke all on function public.admin_hr_issue_overtime_assignment(
  uuid, uuid, date, numeric, text) from public, anon;
grant execute on function public.admin_hr_issue_overtime_assignment(
  uuid, uuid, date, numeric, text) to authenticated;

create or replace function public.hr_my_overtime_assignments(
  p_from date default null,
  p_to date default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
begin
  v_me := hr.require_staff();
  if p_from is not null and p_to is not null and p_to < p_from then
    raise exception 'invalid assignment date range' using errcode = '22023';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', a.id, 'work_date', a.work_date, 'planned_hours', a.planned_hours,
      'reason', a.reason, 'branch_id', a.branch_id,
      'issued_at', a.issued_at, 'received_at', r.received_at,
      'received', r.id is not null
    ) order by a.work_date desc, a.issued_at desc, a.id)
      from hr.overtime_assignment_orders a
      left join hr.overtime_assignment_receipts r
        on r.assignment_id = a.id and r.staff_id = v_me
     where a.staff_id = v_me
       and (p_from is null or a.work_date >= p_from)
       and (p_to is null or a.work_date <= p_to)
  ), '[]'::jsonb);
end;
$fn$;
revoke all on function public.hr_my_overtime_assignments(date, date)
  from public, anon;
grant execute on function public.hr_my_overtime_assignments(date, date)
  to authenticated;

create or replace function public.hr_acknowledge_overtime_assignment(
  p_assignment_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_received_at timestamptz;
begin
  v_me := hr.require_staff();
  if p_assignment_id is null then
    raise exception 'assignment is required' using errcode = '22023';
  end if;
  if not exists (
    select 1 from hr.overtime_assignment_orders a
     where a.id = p_assignment_id and a.staff_id = v_me
  ) then
    raise exception 'assignment not found' using errcode = '42501';
  end if;
  insert into hr.overtime_assignment_receipts(assignment_id, staff_id)
    values (p_assignment_id, v_me)
    on conflict (assignment_id, staff_id) do nothing;
  select r.received_at into v_received_at
    from hr.overtime_assignment_receipts r
   where r.assignment_id = p_assignment_id and r.staff_id = v_me;
  perform identity.audit(
    'hr.overtime_assignment.receive', 'overtime_assignment', p_assignment_id,
    null, jsonb_build_object('staff_id', v_me, 'received_at', v_received_at,
      'meaning', 'receipt_only_not_worker_consent'), null
  );
  return jsonb_build_object(
    'assignment_id', p_assignment_id, 'received_at', v_received_at,
    'worker_consent', false
  );
end;
$fn$;
revoke all on function public.hr_acknowledge_overtime_assignment(uuid)
  from public, anon;
grant execute on function public.hr_acknowledge_overtime_assignment(uuid)
  to authenticated;

commit;
