begin;
insert into identity.permissions(code,name_ar,name_en,description)
values ('hr.payroll.export','تصدير مسير الرواتب','Export payroll','Export statements within the permitted payroll scope')
on conflict (code) do nothing;

-- Preserve export for existing payroll managers while allowing a separate
-- export grant to be removed without removing payroll read access.
insert into identity.role_permissions (role_id, permission_id)
select r.id, p.id
  from identity.roles r
  join identity.permissions p on p.code = 'hr.payroll.export'
 where r.code = 'manager'
on conflict do nothing;

create or replace function public.admin_hr_payroll_export(p_run_id uuid)
returns jsonb language plpgsql stable security invoker set search_path = ''
as $$
begin
  if identity.has_permission('hr.payroll.export') is not true then
    raise exception 'Payroll export denied' using errcode='42501';
  end if;
  return public.admin_hr_payroll_run(p_run_id);
end;
$$;
revoke all on function public.admin_hr_payroll_export(uuid) from public, anon;
grant execute on function public.admin_hr_payroll_export(uuid) to authenticated;
notify pgrst, 'reload schema';
commit;
