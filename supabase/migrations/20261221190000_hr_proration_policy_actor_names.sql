-- Return readable maker/checker names to authorized HR settings users while
-- retaining actor IDs for identity-safe maker/checker comparisons.
create or replace function public.admin_hr_payroll_proration_policies()
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_me uuid;
  v_policies jsonb;
begin
  v_me := hr.require_permission('hr.settings.manage');
  if not identity.manages_all_branches() then
    raise exception 'payroll policy history needs all-branch scope'
      using errcode = '42501';
  end if;
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', p.id,
    'version', p.version,
    'effective_from', p.effective_from,
    'effective_to', p.effective_to,
    'proration_method', p.proration_method,
    'source_reference', p.source_reference,
    'note', p.note,
    'status', p.status,
    'prepared_by', p.prepared_by,
    'prepared_by_name', prepared.full_name,
    'prepared_at', p.prepared_at,
    'approved_by', p.approved_by,
    'approved_by_name', approved.full_name,
    'approved_at', p.approved_at
  ) order by p.version desc), '[]'::jsonb)
    into v_policies
    from hr.payroll_proration_policy_versions p
    join identity.staff_members prepared on prepared.id = p.prepared_by
    left join identity.staff_members approved on approved.id = p.approved_by;
  return jsonb_build_object('policies', v_policies, 'requested_by', v_me);
end;
$fn$;

revoke all on function public.admin_hr_payroll_proration_policies()
  from public, anon;
grant execute on function public.admin_hr_payroll_proration_policies()
  to authenticated;

comment on function public.admin_hr_payroll_proration_policies() is
  'Returns sourced payroll policy versions and readable maker/checker names '
  'to all-branch HR settings managers.';
