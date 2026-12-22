-- Restricted-role contract for reviewed manager-entered attendance records.
begin;

insert into core.branches (id,brand_id,code,name_ar,name_en,address,is_active,settings) values
  ('4e910000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000001','MA-B1','فرع إدخال الحضور','Manual Attendance A','addr',true,'{}'),
  ('4e910000-0000-4000-8000-000000000002','00000000-0000-4000-8000-000000000001','MA-B2','فرع خارج النطاق','Manual Attendance B','addr',true,'{}');
insert into auth.users (id,email) values
  ('5e910000-0000-4000-8000-000000000001','attendance-maker@test.local'),
  ('5e910000-0000-4000-8000-000000000002','attendance-checker@test.local'),
  ('5e910000-0000-4000-8000-000000000003','attendance-employee@test.local'),
  ('5e910000-0000-4000-8000-000000000004','attendance-foreign@test.local');
insert into identity.staff_members (id,user_id,status,full_name,email) values
  ('6e910000-0000-4000-8000-000000000001','5e910000-0000-4000-8000-000000000001','active','Attendance Maker','attendance-maker@test.local'),
  ('6e910000-0000-4000-8000-000000000002','5e910000-0000-4000-8000-000000000002','active','Attendance Checker','attendance-checker@test.local'),
  ('6e910000-0000-4000-8000-000000000003','5e910000-0000-4000-8000-000000000003','active','Attendance Employee','attendance-employee@test.local'),
  ('6e910000-0000-4000-8000-000000000004','5e910000-0000-4000-8000-000000000004','active','Foreign Employee','attendance-foreign@test.local');
insert into identity.staff_roles (staff_id,role_id,branch_id)
select x.staff_id,r.id,x.branch_id from (values
  ('6e910000-0000-4000-8000-000000000001'::uuid,'4e910000-0000-4000-8000-000000000001'::uuid),
  ('6e910000-0000-4000-8000-000000000002'::uuid,'4e910000-0000-4000-8000-000000000001'::uuid)
) x(staff_id,branch_id) cross join identity.roles r where r.code='branch_manager';
insert into identity.staff_roles (staff_id,role_id,branch_id)
select x.staff_id,r.id,x.branch_id from (values
  ('6e910000-0000-4000-8000-000000000003'::uuid,'4e910000-0000-4000-8000-000000000001'::uuid),
  ('6e910000-0000-4000-8000-000000000004'::uuid,'4e910000-0000-4000-8000-000000000002'::uuid)
) x(staff_id,branch_id) cross join identity.roles r where r.code='cashier';

do $$
declare v jsonb; v_id uuid; v_session uuid; v_expected timestamptz;
  v_session_count integer; v_audit_count integer;
begin
  if has_table_privilege('authenticated','hr.attendance_corrections','select')
     or has_function_privilege('anon',
       'public.admin_hr_request_attendance_record(uuid,uuid,date,time without time zone,time without time zone,text)','execute') then
    raise exception 'FAIL attendance: direct table or anon request access is granted';
  end if;
  perform set_config('request.jwt.claims','{"sub":"5e910000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}',true);
  v := public.admin_hr_attendance_staff();
  if jsonb_array_length(v->'employees') is distinct from 2
     or not exists (select 1 from jsonb_array_elements(v->'employees') e
                     where e->>'staff_id'='6e910000-0000-4000-8000-000000000003')
     or exists (select 1 from jsonb_array_elements(v->'employees') e,
                       jsonb_array_elements(e->'branches') b
                 where b->>'id' is distinct from '4e910000-0000-4000-8000-000000000001') then
    raise exception 'FAIL attendance: manual entry picker escaped branch scope: %',v; end if;
  begin
    perform public.admin_hr_request_attendance_record(
      '6e910000-0000-4000-8000-000000000004','4e910000-0000-4000-8000-000000000002',
      current_date-1,time '09:00',time '17:00','Out of branch attempt');
    raise exception 'FAIL attendance: cross-branch manual request succeeded';
  exception when insufficient_privilege then null; end;
  begin
    perform public.admin_hr_request_attendance_record(
      '6e910000-0000-4000-8000-000000000001','4e910000-0000-4000-8000-000000000001',
      current_date-1,time '09:00',time '17:00','Self entry attempt');
    raise exception 'FAIL attendance: manager requested their own record';
  exception when insufficient_privilege then null; end;
  begin
    perform public.admin_hr_request_attendance_record(
      '6e910000-0000-4000-8000-000000000003','4e910000-0000-4000-8000-000000000001',
      current_date+1,time '09:00',time '17:00','Future attendance');
    raise exception 'FAIL attendance: future manual entry was accepted';
  exception when invalid_parameter_value then null; end;

  v := public.admin_hr_request_attendance_record(
    '6e910000-0000-4000-8000-000000000003','4e910000-0000-4000-8000-000000000001',
    current_date-1,time '09:00',time '17:00','Approved manual record fixture');
  v_id := (v->>'id')::uuid;
  v_expected := make_timestamptz(extract(year from current_date-1)::int,
    extract(month from current_date-1)::int,extract(day from current_date-1)::int,
    9,0,0,'Asia/Riyadh');
  if v->>'status' is distinct from 'pending'
     or (select proposed_clock_in from hr.attendance_corrections where id=v_id)
          is distinct from v_expected
     or (select count(*) from hr.attendance_corrections where id=v_id) is distinct from 1 then
    raise exception 'FAIL attendance: request was not stored once in business time'; end if;
  begin
    perform public.admin_hr_request_attendance_record(
      '6e910000-0000-4000-8000-000000000003','4e910000-0000-4000-8000-000000000001',
      current_date-1,time '09:00',time '17:00','Duplicate pending record');
    raise exception 'FAIL attendance: overlapping pending request succeeded';
  exception when unique_violation then null; end;
  begin
    perform public.admin_hr_review_attendance_correction(v_id,true,'Maker self approval');
    raise exception 'FAIL attendance: request maker approved their own entry';
  exception when insufficient_privilege then null; end;

  perform set_config('request.jwt.claims','{"sub":"5e910000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}',true);
  v := public.admin_hr_review_attendance_correction(v_id,true,'Independent attendance review');
  select session_id into v_session from hr.attendance_corrections where id=v_id;
  select count(*) into v_session_count from hr.attendance_sessions where id=v_session;
  select count(*) into v_audit_count from identity.audit_log where entity_id=v_id
    and action in ('hr.attendance.record.request','hr.attendance.correction.approve');
  if v->>'status' is distinct from 'approved' or v_session is null
     or v_session_count is distinct from 1 or v_audit_count is distinct from 2 then
    raise exception 'FAIL attendance: independent approval/session/audit differs: % / % / %',
      v,v_session_count,v_audit_count; end if;
  begin
    perform public.admin_hr_review_attendance_correction(v_id,true,'Duplicate review');
    raise exception 'FAIL attendance: reviewed record was applied twice';
  exception when check_violation then null; end;
end $$;

select 'reached the end: no assertion failed' as verdict;
rollback;
