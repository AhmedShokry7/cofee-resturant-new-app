-- Final settlement checklist completion can only come from a reviewed
-- statement. Add the current viewer ID to the in-place case payload so the UI
-- can hide maker self-review controls before the database rejects them.
begin;

alter function hr.offboarding_case_json(uuid)
  rename to offboarding_case_json_legacy_viewer;
revoke all on function hr.offboarding_case_json_legacy_viewer(uuid)
  from public, anon, authenticated;
create or replace function hr.offboarding_case_json(p_case_id uuid)
returns jsonb language sql stable security definer set search_path = '' as $fn$
  select hr.offboarding_case_json_legacy_viewer(p_case_id)
    || jsonb_build_object('viewer_staff_id', hr.require_staff());
$fn$;
revoke all on function hr.offboarding_case_json(uuid)
  from public, anon, authenticated;

alter function public.admin_hr_set_offboarding_step(uuid,text,text,text)
  rename to admin_hr_set_offboarding_step_legacy_settlement;
revoke all on function public.admin_hr_set_offboarding_step_legacy_settlement(uuid,text,text,text)
  from public, anon, authenticated;
create or replace function public.admin_hr_set_offboarding_step(
  p_case_id uuid, p_code text, p_status text, p_note text default null
)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare v_case hr.offboarding_cases%rowtype;
begin
  if p_code = 'final_settlement' then
    perform hr.require_permission('hr.employee.write');
    select * into v_case from hr.offboarding_cases c where c.id = p_case_id;
    if not found then raise exception 'offboarding case not found' using errcode = 'P0002'; end if;
    perform hr.assert_staff_access(v_case.staff_id);
    if p_status <> 'done' or not exists (
      select 1 from hr.employee_settlements s where s.case_id = p_case_id
        and s.status in ('approved','paid')
    ) then
      raise exception 'final settlement must use an independently approved statement'
        using errcode = '23514';
    end if;
  end if;
  return public.admin_hr_set_offboarding_step_legacy_settlement(
    p_case_id, p_code, p_status, p_note);
end;
$fn$;
revoke all on function public.admin_hr_set_offboarding_step(uuid,text,text,text)
  from public, anon;
grant execute on function public.admin_hr_set_offboarding_step(uuid,text,text,text)
  to authenticated;
notify pgrst, 'reload schema';
commit;
