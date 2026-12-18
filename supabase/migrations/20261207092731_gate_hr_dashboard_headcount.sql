create or replace function public.admin_hr_dashboard(p_branch_id uuid default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_tz text;
  v_today date;
  v_can_hr boolean;
  v_can_hr_read boolean;
  v_can_attendance boolean;
  v_can_schedule boolean;
  v_can_leave boolean;
  v_can_finance boolean;
  v_can_payroll boolean;
  v_can_compensation boolean;
  v_grace integer;
begin
  v_me := hr.require_staff();
  v_tz := hr.business_time_zone();
  v_today := (now() at time zone v_tz)::date;

  if p_branch_id is not null and not identity.can_manage_branch(p_branch_id) then
    raise exception 'branch out of scope' using errcode = '42501';
  end if;

  v_can_hr := identity.has_permission('hr.employee.read')
    or identity.has_permission('hr.employee.write');
  v_can_hr_read := identity.has_permission('hr.employee.read');
  v_can_attendance := identity.has_permission('hr.attendance.read')
    or identity.has_permission('hr.attendance.manage');
  v_can_schedule := identity.has_permission('hr.schedule.read')
    or identity.has_permission('hr.schedule.manage');
  v_can_leave := identity.has_permission('hr.leave.review');
  v_can_finance := identity.has_permission('hr.finance.adjust');
  v_can_payroll := identity.has_permission('hr.payroll.read');
  v_can_compensation := identity.has_permission('hr.compensation.manage');
  v_grace := coalesce((select s.late_grace_minutes from hr.settings s where s.id = 1), 0);

  return jsonb_build_object(
    'today', to_char(v_today, 'YYYY-MM-DD'),
    'time_zone', v_tz,
    'permissions', jsonb_build_object(
      'hr', v_can_hr,
      'attendance', v_can_attendance,
      'schedule', v_can_schedule,
      'leave_review', v_can_leave,
      'finance', v_can_finance,
      'payroll', v_can_payroll,
      'compensation', v_can_compensation
    ),
    'headcount', case when not v_can_hr_read then null else jsonb_build_object(
      'total', (
        select count(*) from hr.scoped_staff(p_branch_id) s
      ),
      'active', (
        select count(*)
          from hr.scoped_staff(p_branch_id) s
          join hr.employment_records e on e.staff_id = s.staff_id
         where coalesce(e.employment_status, 'active') = 'active'
      ),
      'probation', (
        select count(*)
          from hr.scoped_staff(p_branch_id) s
          join hr.employment_records e on e.staff_id = s.staff_id
         where e.employment_status = 'probation'
      ),
      'on_leave', (
        select count(*)
          from hr.scoped_staff(p_branch_id) s
          join hr.employment_records e on e.staff_id = s.staff_id
         where e.employment_status = 'on_leave'
      ),
      'terminated', (
        select count(*)
          from hr.scoped_staff(p_branch_id) s
          join hr.employment_records e on e.staff_id = s.staff_id
         where e.employment_status = 'terminated'
      )
    ) end,
    'today_attendance', case when not v_can_attendance then null
      else jsonb_build_object(
        'scheduled', (
          select count(*)
            from hr.work_schedules ws
           where ws.status = 'published'
             and ws.staff_id in (select staff_id from hr.scoped_staff(p_branch_id))
             and (ws.scheduled_start at time zone v_tz)::date = v_today
        ),
        'present', (
          select count(distinct a.staff_id)
            from hr.attendance_sessions a
           where a.staff_id in (select staff_id from hr.scoped_staff(p_branch_id))
             and (a.clock_in at time zone v_tz)::date = v_today
        ),
        'open', (
          select count(*)
            from hr.attendance_sessions a
           where a.clock_out is null
             and a.staff_id in (select staff_id from hr.scoped_staff(p_branch_id))
        ),
        'late', (
          select count(distinct a.staff_id)
            from hr.attendance_sessions a
            join hr.work_schedules ws
              on ws.staff_id = a.staff_id
             and ws.status = 'published'
             and (ws.scheduled_start at time zone v_tz)::date = v_today
           where a.staff_id in (select staff_id from hr.scoped_staff(p_branch_id))
             and (a.clock_in at time zone v_tz)::date = v_today
             and a.clock_in > ws.scheduled_start + make_interval(mins => v_grace)
        ),
        'on_leave', (
          select count(distinct l.staff_id)
            from hr.leave_requests l
           where l.status = 'approved'
             and v_today between l.starts_on and l.ends_on
             and l.staff_id in (select staff_id from hr.scoped_staff(p_branch_id))
        )
      )
    end,
    'pending', jsonb_build_object(
      'leave_requests', case when v_can_leave then (
        select count(*) from hr.leave_requests l
         where l.status = 'pending'
           and l.staff_id in (select staff_id from hr.scoped_staff(p_branch_id))
      ) else null end,
      'attendance_corrections', case when v_can_attendance then (
        select count(*) from hr.attendance_corrections c
         where c.status = 'pending'
           and c.staff_id in (select staff_id from hr.scoped_staff(p_branch_id))
      ) else null end,
      'advances', case when v_can_finance then (
        select count(*) from hr.salary_advances a
         where a.status = 'pending'
           and a.staff_id in (select staff_id from hr.scoped_staff(p_branch_id))
      ) else null end,
      'adjustments', case when v_can_finance then (
        select count(*) from hr.adjustments a
         where a.status = 'pending'
           and a.staff_id in (select staff_id from hr.scoped_staff(p_branch_id))
      ) else null end,
      'discrepancies', case when v_can_finance then (
        select count(*) from hr.cashier_discrepancies d
         where d.status = 'pending_review'
           and identity.can_manage_branch(d.branch_id)
      ) else null end
    ),
    'finance', case when not (v_can_finance or v_can_payroll) then null
      else jsonb_build_object(
        'open_discrepancies', case when v_can_finance then (
          select count(*) from hr.cashier_discrepancies d
           where d.status not in ('closed','rejected')
             and identity.can_manage_branch(d.branch_id)
        ) else null end,
        'open_discrepancy_amount', case when v_can_finance then (
          select coalesce(sum(d.amount), 0) from hr.cashier_discrepancies d
           where d.status not in ('closed','rejected')
             and identity.can_manage_branch(d.branch_id)
        ) else null end,
        'advances_outstanding', case when v_can_finance then (
          select coalesce(sum(a.amount - a.settled_amount), 0)
            from hr.salary_advances a
           where a.status = 'disbursed'
             and a.staff_id in (select staff_id from hr.scoped_staff(p_branch_id))
        ) else null end
      )
    end,
    'payroll', case when not v_can_payroll then null
      else jsonb_build_object(
        'period_year', extract(year from current_date)::integer,
        'period_month', extract(month from current_date)::integer,
        'run', (
          select jsonb_build_object(
            'run_id', r.id,
            'status', r.status,
            'total_net', r.total_net,
            'statement_count', r.statement_count
          )
          from hr.payroll_runs r
          where r.period_year = extract(year from current_date)::integer
            and r.period_month = extract(month from current_date)::integer
        )
      )
    end,
    'me', jsonb_build_object(
      'staff_id', v_me,
      'open_session', (
        select jsonb_build_object(
          'id', a.id,
          'branch_id', a.branch_id,
          'clock_in', a.clock_in,
          'clock_in_local', hr.fmt_ts(a.clock_in),
          'on_break', a.break_started_at is not null and a.break_ended_at is null
        )
        from hr.attendance_sessions a
        where a.staff_id = v_me
          and a.clock_out is null
        order by a.clock_in desc
        limit 1
      ),
      'worked_minutes_today', coalesce((
        select sum(
          greatest(
            0,
            floor(extract(epoch from (coalesce(a.clock_out, now()) - a.clock_in)) / 60)::integer
            - coalesce(
                floor(extract(epoch from (a.break_ended_at - a.break_started_at)) / 60)::integer,
                0
              )
          )
        )
        from hr.attendance_sessions a
        where a.staff_id = v_me
          and (a.clock_in at time zone v_tz)::date = v_today
      ), 0),
      'pending_leave', (
        select count(*) from hr.leave_requests l
         where l.staff_id = v_me and l.status = 'pending'
      ),
      'open_advance', (
        select count(*) from hr.salary_advances a
         where a.staff_id = v_me and a.status in ('pending','approved')
      ),
      'latest_payslip', (
        select jsonb_build_object(
          'statement_id', st.id,
          'period_year', r.period_year,
          'period_month', r.period_month,
          'net', st.net,
          'currency_code', st.currency_code
        )
        from hr.payroll_statements st
        join hr.payroll_runs r on r.id = st.run_id
        where st.staff_id = v_me
          and r.status in ('approved','paid')
        order by r.period_year desc, r.period_month desc
        limit 1
      )
    )
  );
end;
$fn$;
comment on function public.admin_hr_dashboard(uuid) is
  'Counts and today figures for the branches the caller may access. Employee '
  'headcounts require hr.employee.read; other sections retain their individual '
  'permission gates. Money fields are null without finance or payroll permission.';

revoke all on function public.admin_hr_dashboard(uuid) from public, anon;
grant execute on function public.admin_hr_dashboard(uuid) to authenticated;