-- Keep the schedule-template RPC surface authenticated-only. The read RPC
-- previously retained PostgreSQL's default PUBLIC EXECUTE privilege.

revoke all on function public.admin_hr_shift_templates(uuid, boolean)
  from public, anon;
grant execute on function public.admin_hr_shift_templates(uuid, boolean)
  to authenticated;

revoke all on function public.admin_hr_save_schedule_template(
  uuid, text, uuid, smallint[], integer, integer, integer
) from public, anon;
grant execute on function public.admin_hr_save_schedule_template(
  uuid, text, uuid, smallint[], integer, integer, integer
) to authenticated;

revoke all on function public.admin_hr_assign_shift_template(
  uuid, uuid[], uuid, date, date, text, text
) from public, anon;
grant execute on function public.admin_hr_assign_shift_template(
  uuid, uuid[], uuid, date, date, text, text
) to authenticated;
