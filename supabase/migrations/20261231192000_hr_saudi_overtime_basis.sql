begin;

create or replace function public.admin_hr_overtime_basis(
 p_staff_id uuid,p_effective_on date
) returns jsonb language plpgsql stable security definer set search_path='' as $fn$
declare v_comp hr.compensations%rowtype;
begin
 perform hr.require_permission('hr.finance.adjust');
 perform hr.assert_staff_access(p_staff_id);
 if p_effective_on is null then raise exception 'effective date required' using errcode='22023'; end if;
 select c.* into v_comp from hr.compensations c
 where c.staff_id=p_staff_id and c.effective_from<=p_effective_on
   and (c.effective_to is null or c.effective_to>=p_effective_on)
 order by c.effective_from desc,c.created_at desc limit 1;
 if not found then raise exception 'no compensation covers overtime date' using errcode='22023'; end if;
 return jsonb_build_object(
  'staff_id',v_comp.staff_id,'effective_from',v_comp.effective_from,
  'currency_code',v_comp.currency_code,'basic_salary',v_comp.basic_salary,
  'housing_allowance',v_comp.housing_allowance,
  'transport_allowance',v_comp.transport_allowance,
  'other_allowance',v_comp.other_allowance,
  'effective_monthly_wage',v_comp.basic_salary+v_comp.housing_allowance+
    v_comp.transport_allowance+v_comp.other_allowance,
  'basic_hourly_rate',round(v_comp.basic_salary/240,6),
  'effective_hourly_rate',round((v_comp.basic_salary+v_comp.housing_allowance+
    v_comp.transport_allowance+v_comp.other_allowance)/240,6),
  'overtime_hourly_rate',round((v_comp.basic_salary+v_comp.housing_allowance+
    v_comp.transport_allowance+v_comp.other_allowance)/240+v_comp.basic_salary/480,6)
 );
end;
$fn$;
revoke all on function public.admin_hr_overtime_basis(uuid,date) from public,anon;
grant execute on function public.admin_hr_overtime_basis(uuid,date) to authenticated;
comment on function public.admin_hr_overtime_basis(uuid,date) is
 'Saudi Article 107 overtime basis: actual hourly wage plus 50 percent of '
 'basic hourly wage, using monthly wage divided by 30 days and 8 hours.';
notify pgrst,'reload schema';
commit;
