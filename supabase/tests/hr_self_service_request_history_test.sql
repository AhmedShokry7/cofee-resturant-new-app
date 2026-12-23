-- Unified request history is limited to the authenticated employee's own
-- leave and attendance-correction rows. All synthetic data rolls back.
begin;

insert into core.branches (
  id, brand_id, code, name_ar, name_en, address, is_active, settings
) values
  ('d5100000-0000-4000-8000-000000000001',
   '00000000-0000-4000-8000-000000000001', 'SELF-HISTORY-A',
   'فرع السجل أ', 'Self History Branch A', 'isolated', true, '{}'::jsonb),
  ('d5100000-0000-4000-8000-000000000002',
   '00000000-0000-4000-8000-000000000001', 'SELF-HISTORY-B',
   'فرع السجل ب', 'Self History Branch B', 'isolated', true, '{}'::jsonb);

insert into auth.users (id, email) values
  ('d5200000-0000-4000-8000-000000000001', 'self-history-a@test.local'),
  ('d5200000-0000-4000-8000-000000000002', 'self-history-b@test.local');

insert into identity.staff_members (id, user_id, status, full_name, email) values
  ('d5300000-0000-4000-8000-000000000001',
   'd5200000-0000-4000-8000-000000000001', 'active', 'Self History A',
   'self-history-a@test.local'),
  ('d5300000-0000-4000-8000-000000000002',
   'd5200000-0000-4000-8000-000000000002', 'active', 'Self History B',
   'self-history-b@test.local');

insert into identity.staff_roles (staff_id, role_id, branch_id)
select staff_id, r.id, branch_id
  from (values
    ('d5300000-0000-4000-8000-000000000001'::uuid,
     'd5100000-0000-4000-8000-000000000001'::uuid),
    ('d5300000-0000-4000-8000-000000000002'::uuid,
     'd5100000-0000-4000-8000-000000000002'::uuid)
  ) test_staff(staff_id, branch_id)
  join identity.roles r on r.code = 'cashier';

insert into hr.leave_types (
  code, name_ar, name_en, is_paid, tracks_balance, is_active
) values ('self_history', 'إجازة سجل تجريبي', 'Self history leave',
          false, false, true)
returning id as self_history_leave_type_id \gset

insert into hr.leave_requests (
  staff_id, leave_type_id, starts_on, ends_on, reason, requested_by,
  reviewed_by, reviewed_at, review_note, status
) values
  ('d5300000-0000-4000-8000-000000000001', :'self_history_leave_type_id',
   date '2026-12-18', date '2026-12-19', 'Own leave request',
   'd5300000-0000-4000-8000-000000000001',
   'd5300000-0000-4000-8000-000000000002',
   timestamptz '2026-12-21 09:15:00+00', 'Reviewed by HR', 'approved'),
  ('d5300000-0000-4000-8000-000000000002', :'self_history_leave_type_id',
   date '2026-12-18', date '2026-12-19', 'Other employee leave request',
   'd5300000-0000-4000-8000-000000000002', null, null, '', 'pending');

insert into hr.attendance_corrections (
  staff_id, branch_id, proposed_clock_in, reason, requested_by, status
) values
  ('d5300000-0000-4000-8000-000000000001',
   'd5100000-0000-4000-8000-000000000001',
   timestamptz '2026-12-20 08:00:00+00', 'Own attendance correction',
   'd5300000-0000-4000-8000-000000000001', 'pending'),
  ('d5300000-0000-4000-8000-000000000002',
   'd5100000-0000-4000-8000-000000000002',
   timestamptz '2026-12-20 08:00:00+00', 'Other employee correction',
   'd5300000-0000-4000-8000-000000000002', 'pending');

do $catalog$
declare
  v_oid oid := to_regprocedure('public.hr_my_requests()');
begin
  if v_oid is null
     or has_function_privilege('anon', v_oid, 'EXECUTE')
     or not has_function_privilege('authenticated', v_oid, 'EXECUTE')
     or not coalesce((
       select p.prosecdef and p.proconfig @> array['search_path=""']
         from pg_proc p where p.oid = v_oid
     ), false) then
    raise exception 'FAIL self-service request history: RPC ACL or hardening differs';
  end if;
end
$catalog$;

set local role authenticated;
select set_config(
  'request.jwt.claims',
  '{"sub":"d5200000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}',
  true
);

do $self_scope$
declare
  v_rows jsonb := public.hr_my_requests();
  v_count integer;
  v_distinct_count integer;
begin
  if jsonb_typeof(v_rows) is distinct from 'array'
     or jsonb_array_length(v_rows) is distinct from 2 then
    raise exception 'FAIL self-service request history: expected exactly two own requests, got %', v_rows;
  end if;
  select count(*), count(distinct (value ->> 'request_type') || ':' || (value ->> 'id'))
    into v_count, v_distinct_count
    from jsonb_array_elements(v_rows);
  if v_count is distinct from 2 or v_distinct_count is distinct from 2 then
    raise exception 'FAIL self-service request history: duplicate or missing rows, count %, distinct %',
      v_count, v_distinct_count;
  end if;
  if not exists (
    select 1
      from jsonb_array_elements(v_rows) item
     where item ->> 'review_note' = 'Reviewed by HR'
       and nullif(item ->> 'reviewed_at_local', '') is not null
  ) then
    raise exception 'FAIL self-service request history: approved request review details are missing: %', v_rows;
  end if;
  if (select count(*) from jsonb_array_elements(v_rows)
       where value ->> 'request_type' in ('leave', 'attendance_correction'))
       is distinct from 2
     or not (v_rows @> '[{"request_type":"leave"}]'::jsonb)
     or not (v_rows @> '[{"request_type":"attendance_correction"}]'::jsonb)
     or v_rows::text like '%Other employee%' then
    raise exception 'FAIL self-service request history: request types or owner scope differ: %', v_rows;
  end if;
  if (v_rows -> 0 ->> 'created_at')::timestamptz
       < (v_rows -> 1 ->> 'created_at')::timestamptz then
    raise exception 'FAIL self-service request history: rows are not newest first: %', v_rows;
  end if;
end
$self_scope$;

select set_config(
  'request.jwt.claims',
  '{"sub":"d5200000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}',
  true
);
do $cross_scope$
declare
  v_rows jsonb := public.hr_my_requests();
begin
  if jsonb_array_length(v_rows) is distinct from 2
     or (select count(*) from jsonb_array_elements(v_rows)) is distinct from 2
     or (v_rows::text like '%Own leave request%')
     or (v_rows::text like '%Own attendance correction%') then
    raise exception 'FAIL self-service request history: cross-employee data leaked: %', v_rows;
  end if;
end
$cross_scope$;

reset role;
set local role anon;
do $anonymous$
begin
  begin
    perform public.hr_my_requests();
    raise exception 'FAIL self-service request history: anon executed the RPC';
  exception when insufficient_privilege then null;
  end;
end
$anonymous$;

rollback;
