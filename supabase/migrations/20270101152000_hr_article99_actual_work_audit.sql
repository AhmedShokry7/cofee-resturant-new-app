begin;

do $patch_actual_work_audit$
declare
  v_definition text;
  v_daily_limit text := $limit$
    coalesce((
      select policy.daily_work_limit_minutes
        from hr.article99_employee_work_hour_policies policy
       where policy.staff_id = p.staff_id
         and policy.status = 'active'
         and policy.establishment_activity_verified
         and policy.employee_job_verified
         and policy.effective_from <= p.period_start
         and (policy.effective_to is null or policy.effective_to >= p.period_start)
         and exists (
           select 1 from hr.employment_records e
            where e.staff_id = policy.staff_id
              and e.employment_status in ('active','probation','on_leave')
              and btrim(e.job_title) = policy.job_title_at_review
         )
    ), 480)
  $limit$;
  v_patched text;
begin
  v_definition := pg_catalog.pg_get_functiondef(
    'public.admin_hr_actual_work_hours_audit(date,date,uuid)'::regprocedure
  );
  v_patched := replace(v_definition,
    'case when v_policy.standard_work_hour_basis = ''daily'' then 480 else 2880 end',
    'case when v_policy.standard_work_hour_basis = ''daily'' then ' || v_daily_limit || ' else 2880 end'
  );
  v_patched := replace(v_patched,
    'then 480 else 2880 end',
    'then ' || v_daily_limit || ' else 2880 end'
  );
  if v_patched = v_definition then
    if position('policy.daily_work_limit_minutes' in v_definition) = 0 then
      raise exception 'expected Article 98 actual-work audit limit expressions were not found';
    end if;
  else
    execute v_patched;
  end if;
end;
$patch_actual_work_audit$;

comment on function public.admin_hr_actual_work_hours_audit(date,date,uuid) is
  'Read-only review of completed attendance records grouped per employee by local day or week, subtracting recorded break intervals. Daily reports use a dated verified employee-specific Article 99 limit where recorded; otherwise they use the establishment Article 98 daily limit. Weekly reports retain the Article 98 48-hour limit. This does not certify compliance, establish overtime eligibility or calculate wages.';

notify pgrst, 'reload schema';
commit;
