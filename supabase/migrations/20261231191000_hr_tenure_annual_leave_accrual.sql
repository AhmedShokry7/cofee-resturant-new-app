create or replace function public.admin_hr_apply_leave_accrual(
  p_leave_type_id uuid,
  p_year integer
)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare
  v_me uuid;
  v_year_start date;
  v_year_end date;
  v_year_days integer;
  v_policy hr.leave_policy_versions%rowtype;
  v_staff record;
  v_service_start date;
  v_service_end date;
  v_service_days integer;
  v_earned numeric(6,2);
  v_carried numeric(6,2);
  v_anniversary date;
  v_pre_days integer;
  v_post_days integer;
  v_is_annual boolean;
  v_added integer := 0;
  v_skipped integer := 0;
  v_inserted uuid;
begin
  v_me := hr.require_permission('hr.settings.manage');
  if not identity.manages_all_branches() then
    raise exception 'leave accrual needs all-branch scope' using errcode = '42501';
  end if;
  if p_year is null or p_year < 2000 or p_year > extract(year from current_date)::integer then
    raise exception 'leave accrual year must be current or historical' using errcode = '22023';
  end if;
  v_year_start := make_date(p_year, 1, 1);
  v_year_end := make_date(p_year, 12, 31);
  v_year_days := v_year_end - v_year_start + 1;
  perform pg_advisory_xact_lock(hashtextextended(
    'hr.leave.accrual:' || p_leave_type_id::text || ':' || p_year::text, 0));
  select * into v_policy from hr.leave_policy_versions p
   where p.leave_type_id = p_leave_type_id and p.status = 'approved'
     and p.effective_from <= v_year_start
     and (p.effective_to is null or p.effective_to >= v_year_end)
   order by p.effective_from desc, p.version desc limit 1;
  if not found then raise exception 'no approved leave policy covers the complete year' using errcode = '22023'; end if;
  if v_policy.accrual_method = 'manual' then raise exception 'the approved leave policy requires manual balance entry' using errcode = '22023'; end if;
  select t.code='annual' into v_is_annual from hr.leave_types t where t.id=p_leave_type_id and t.tracks_balance;
  if not found then raise exception 'leave accrual requires a balance-tracked leave type' using errcode = '22023'; end if;

  for v_staff in
    select e.staff_id,e.hired_on,e.terminated_on from hr.employment_records e
    where e.hired_on is not null and e.hired_on<=v_year_end
      and (e.terminated_on is null or e.terminated_on>=v_year_start)
    order by e.staff_id
  loop
    if exists(select 1 from hr.leave_balances b where b.staff_id=v_staff.staff_id and b.leave_type_id=p_leave_type_id and b.year=p_year) then
      v_skipped:=v_skipped+1; continue;
    end if;
    v_service_start:=greatest(v_year_start,v_staff.hired_on);
    v_service_end:=least(v_year_end,coalesce(v_staff.terminated_on,v_year_end));
    v_service_days:=v_service_end-v_service_start+1;
    if v_is_annual then
      if v_policy.annual_entitlement_days<21 then
        raise exception 'annual leave policy is below statutory minimum' using errcode='23514';
      end if;
      v_anniversary:=(v_staff.hired_on + interval '5 years')::date;
      if v_policy.accrual_method='annual_upfront' then
        v_earned:=greatest(v_policy.annual_entitlement_days,
          case when v_anniversary<=v_year_end then 30 else 21 end);
      else
        v_pre_days:=greatest(least(v_service_end, v_anniversary-1)-v_service_start+1,0);
        v_post_days:=greatest(v_service_end-greatest(v_service_start,v_anniversary)+1,0);
        v_earned:=round((greatest(v_policy.annual_entitlement_days,21)*v_pre_days
          +greatest(v_policy.annual_entitlement_days,30)*v_post_days)/v_year_days,2);
      end if;
    else
      v_earned:=case v_policy.accrual_method
        when 'annual_upfront' then v_policy.annual_entitlement_days
        when 'service_day_prorated' then round(v_policy.annual_entitlement_days*v_service_days/v_year_days,2)
        else 0 end;
    end if;
    select least(v_policy.carryover_cap_days,greatest(coalesce(b.entitled_days-b.used_days,0),0))
      into v_carried from (select 1) seed left join hr.leave_balances b
        on b.staff_id=v_staff.staff_id and b.leave_type_id=p_leave_type_id and b.year=p_year-1;
    v_carried:=coalesce(v_carried,0);
    insert into hr.leave_balances(staff_id,leave_type_id,year,entitled_days)
      values(v_staff.staff_id,p_leave_type_id,p_year,round(v_earned+v_carried,2))
      on conflict(staff_id,leave_type_id,year) do nothing returning staff_id into v_inserted;
    if v_inserted is null then v_skipped:=v_skipped+1;continue;end if;
    insert into hr.leave_accrual_runs(staff_id,leave_type_id,year,policy_version_id,earned_days,carried_days,created_by)
      values(v_staff.staff_id,p_leave_type_id,p_year,v_policy.id,v_earned,v_carried,v_me);
    v_inserted:=null;v_added:=v_added+1;
  end loop;
  perform identity.audit('hr.leave.accrual.apply','leave_policy',v_policy.id,null,
    jsonb_build_object('leave_type_id',p_leave_type_id,'year',p_year,'policy_version',v_policy.version,
      'applied_count',v_added,'skipped_existing_balance_count',v_skipped),null);
  return jsonb_build_object('leave_type_id',p_leave_type_id,'year',p_year,'policy_version',v_policy.version,
    'applied_count',v_added,'skipped_existing_balance_count',v_skipped);
end;
$fn$;
