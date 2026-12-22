-- Retain the created attendance session on an approved manual-entry request
-- so the correction history remains navigable and auditable.
begin;

alter function public.admin_hr_review_attendance_correction(uuid,boolean,text)
  rename to admin_hr_review_attendance_correction_legacy_session_link;
revoke all on function public.admin_hr_review_attendance_correction_legacy_session_link(uuid,boolean,text)
  from public, anon, authenticated;
create or replace function public.admin_hr_review_attendance_correction(
  p_correction_id uuid, p_approve boolean, p_note text default null
)
returns jsonb language plpgsql security definer set search_path = '' as $fn$
declare v_result jsonb; v_session_id uuid;
begin
  v_result := public.admin_hr_review_attendance_correction_legacy_session_link(
    p_correction_id, p_approve, p_note);
  if v_result->>'status' = 'approved' and v_result#>>'{session,id}' is not null then
    v_session_id := (v_result#>>'{session,id}')::uuid;
    update hr.attendance_corrections c set session_id = v_session_id
     where c.id = p_correction_id and c.session_id is null;
  end if;
  return v_result;
end;
$fn$;
revoke all on function public.admin_hr_review_attendance_correction(uuid,boolean,text)
  from public, anon;
grant execute on function public.admin_hr_review_attendance_correction(uuid,boolean,text)
  to authenticated;
comment on function public.admin_hr_review_attendance_correction(uuid,boolean,text) is
  'Reviews an attendance change or manual-entry request and links a newly created session back to its request.';
notify pgrst, 'reload schema';
commit;
