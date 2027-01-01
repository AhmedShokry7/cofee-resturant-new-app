-- HR reference lists must follow the caller's staff/branch visibility. The
-- previous implementation filtered the branch names but returned department
-- values gathered across every employment record in the establishment.
create or replace function public.admin_hr_reference()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_staff uuid;
  v_show_policy boolean;
begin
  v_staff := hr.require_staff();
  v_show_policy := identity.has_permission('hr.payroll.read')
    or identity.has_permission('hr.compensation.manage')
    or identity.has_permission('hr.finance.adjust');

  return jsonb_build_object(
    'branches', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', b.id,
        'name_ar', b.name_ar,
        'name_en', b.name_en
      ) order by b.name_ar)
      from core.branches b
      where b.is_active
        and identity.can_manage_branch(b.id)
    ), '[]'::jsonb),
    'leave_types', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', t.id,
        'code', t.code,
        'name_ar', t.name_ar,
        'name_en', t.name_en,
        'requires_document', t.requires_document,
        'is_paid', t.is_paid,
        'tracks_balance', t.tracks_balance
      ) order by t.name_ar)
      from hr.leave_types t
      where t.is_active
    ), '[]'::jsonb),
    'departments', coalesce((
      select jsonb_agg(department order by department)
      from (
        select distinct btrim(e.department) as department
          from hr.employment_records e
         where btrim(e.department) <> ''
           and hr.can_access_staff(e.staff_id)
      ) d
    ), '[]'::jsonb),
    'settings', jsonb_build_object(
      'business_time_zone', hr.business_time_zone(),
      'late_grace_minutes', coalesce(s.late_grace_minutes, 0),
      'cashier_deduction_allowed', coalesce(s.cashier_deduction_allowed, false),
      'max_salary_deduction_percent', coalesce(s.max_salary_deduction_percent, 0),
      'late_minute_rate', case when v_show_policy then s.late_minute_rate else null end,
      'early_minute_rate', case when v_show_policy then s.early_minute_rate else null end,
      'absence_day_rate', case when v_show_policy then s.absence_day_rate else null end,
      'unpaid_leave_day_rate', case when v_show_policy then s.unpaid_leave_day_rate else null end
    ),
    'my_staff_id', v_staff
  )
  from (select * from hr.settings where id = 1) s;
end;
$fn$;

comment on function public.admin_hr_reference() is
  'Branches in scope, active leave types, caller-visible departments and HR policy values.';
revoke all on function public.admin_hr_reference() from public, anon;
grant execute on function public.admin_hr_reference() to authenticated;
notify pgrst, 'reload schema';
