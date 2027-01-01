-- Include assigned asset depreciation in branch-scoped monthly planning totals.
begin;
create or replace function public.admin_hr_employee_cost_planning(
 p_as_of date default current_date
) returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 perform hr.require_permission('hr.cost.read');
 if p_as_of is null then raise exception 'date required' using errcode='22023'; end if;
 return coalesce((
   select jsonb_agg(jsonb_build_object(
     'staff_id',sm.id,'staff_name',sm.full_name,
     'currency_code',c.currency_code,
     'basic_salary',c.basic_salary,
     'allowances',case when c.id is null then null else
       c.housing_allowance+c.transport_allowance+c.other_allowance end,
     'housing_allowance',c.housing_allowance,
     'housing_rent_share',round(coalesce(h.rent_share,0),2),
     'asset_monthly_depreciation',round(coalesce(a.monthly_depreciation,0),2),
     'assigned_asset_count',coalesce(a.asset_count,0),
     'upcoming_renewals_monthly_reserve',round(coalesce(o.reserve,0),2),
     'monthly_planning_total',case when c.id is null or c.currency_code<>'SAR'
       then null else round(c.basic_salary+c.housing_allowance+
         c.transport_allowance+c.other_allowance+
         coalesce(h.rent_share,0)+coalesce(a.monthly_depreciation,0)+
         coalesce(o.reserve,0),2) end,
     'complete',c.id is not null and c.currency_code='SAR',
     'housing_site_name',h.site_name
   ) order by sm.full_name)
   from identity.staff_members sm
   left join lateral (
     select c.* from hr.compensations c
     where c.staff_id=sm.id and c.effective_from<=p_as_of
       and (c.effective_to is null or c.effective_to>=p_as_of)
     order by c.effective_from desc,c.created_at desc limit 1
   ) c on true
   left join lateral (
     select sum(s.monthly_rent/nullif((
       select count(*) from hr.housing_occupancies all_occ
       where all_occ.site_id=s.id and all_occ.starts_on<=p_as_of
         and (all_occ.ends_on is null or all_occ.ends_on>=p_as_of)
     ),0)) as rent_share,
     string_agg(s.name,', ' order by s.name) as site_name
     from hr.housing_occupancies occ
     join hr.housing_sites s on s.id=occ.site_id
     where occ.staff_id=sm.id and occ.starts_on<=p_as_of
       and (occ.ends_on is null or occ.ends_on>=p_as_of)
       and s.lease_starts_on<=p_as_of
       and (s.lease_ends_on is null or s.lease_ends_on>=p_as_of)
   ) h on true
   left join lateral (
     select sum(e.purchase_cost/e.useful_life_months) as monthly_depreciation,
       count(*)::integer as asset_count
     from hr.employee_asset_assignments aa
     join hr.employee_assets e on e.id=aa.asset_id
     where aa.staff_id=sm.id and aa.status='assigned'
       and aa.starts_on<=p_as_of and aa.ends_on is null
       and e.status='assigned' and e.acquired_on is not null
       and e.useful_life_months is not null and e.acquired_on<=p_as_of
       and (p_as_of < (e.acquired_on +
         make_interval(months=>e.useful_life_months))::date)
       and identity.can_manage_branch(aa.branch_id)
   ) a on true
   left join lateral (
     select sum(coalesce(ob.confirmed_amount,ob.expected_amount)
       /ob.coverage_months) as reserve
     from hr.employee_obligations ob
     where ob.staff_id=sm.id
       and ob.status not in ('paid','verified','cancelled')
       and ob.due_on>=p_as_of
       and ob.due_on<(p_as_of+interval '12 months')::date
   ) o on true
   where sm.status='active' and hr.can_access_staff(sm.id)
 ), '[]'::jsonb);
end;
$fn$;
comment on function public.admin_hr_employee_cost_planning(date) is
 'Planning estimate in SAR. Includes salary, shared housing, assigned asset '
 'straight-line monthly depreciation while within useful life, and unpaid '
 'renewal reserve. It is not a payroll statement or accounting entry.';
revoke all on function public.admin_hr_employee_cost_planning(date) from public,anon;
grant execute on function public.admin_hr_employee_cost_planning(date) to authenticated;
notify pgrst,'reload schema';
commit;
