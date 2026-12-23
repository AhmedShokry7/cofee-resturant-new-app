-- Schedule template security and workflow contract. All rows roll back.
begin;

insert into core.branches (
  id, brand_id, code, name_ar, name_en, address, is_active
) values
  ('d4100000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000001',
   'HR-TEMPLATE-A', 'فرع قوالب أ', 'Template Test Branch A', 'isolated', true),
  ('d4100000-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000001',
   'HR-TEMPLATE-B', 'فرع قوالب ب', 'Template Test Branch B', 'isolated', true);

insert into auth.users (id, email)
values ('d4200000-0000-4000-8000-000000000001', 'hr-schedule-template-manager@test.local');

insert into identity.staff_members (id, user_id, status, full_name, email)
values ('d4300000-0000-4000-8000-000000000001',
        'd4200000-0000-4000-8000-000000000001', 'active',
        'Synthetic Schedule Manager', 'hr-schedule-template-manager@test.local');

insert into identity.staff_roles (staff_id, role_id, branch_id)
select 'd4300000-0000-4000-8000-000000000001', r.id,
       'd4100000-0000-4000-8000-000000000001'
  from identity.roles r
 where r.code = 'manager';

do $catalog$
declare
  v_signature text;
  v_oid oid;
begin
  if not (select relrowsecurity from pg_class where oid='hr.shift_templates'::regclass) then
    raise exception 'FAIL: shift_templates RLS is disabled';
  end if;
  if has_table_privilege('authenticated', 'hr.shift_templates', 'SELECT')
     or has_table_privilege('anon', 'hr.shift_templates', 'SELECT') then
    raise exception 'FAIL: API roles can read shift templates directly';
  end if;

  foreach v_signature in array array[
    'public.admin_hr_shift_templates(uuid,boolean)',
    'public.admin_hr_save_schedule_template(uuid,text,uuid,smallint[],integer,integer,integer)',
    'public.admin_hr_assign_shift_template(uuid,uuid[],uuid,date,date,text,text)'
  ] loop
    v_oid := to_regprocedure(v_signature);
    if v_oid is null then
      raise exception 'FAIL: schedule-template RPC is missing: %', v_signature;
    end if;
    if has_function_privilege('anon', v_oid, 'EXECUTE') then
      raise exception 'FAIL: anon can execute schedule-template RPC: %', v_signature;
    end if;
    if not has_function_privilege('authenticated', v_oid, 'EXECUTE') then
      raise exception 'FAIL: authenticated cannot execute schedule-template RPC: %', v_signature;
    end if;
    if not coalesce((
      select p.prosecdef and p.proconfig @> array['search_path=""']
        from pg_proc p where p.oid = v_oid
    ), false) then
      raise exception 'FAIL: schedule-template RPC is not hardened: %', v_signature;
    end if;
  end loop;
end
$catalog$;

set local role anon;
do $anonymous$
begin
  begin
    perform public.admin_hr_shift_templates(null, false);
    raise exception 'FAIL: anonymous role executed shift template RPC';
  exception
    when insufficient_privilege then null;
  end;
end
$anonymous$;
reset role;

set local role authenticated;
select set_config(
  'request.jwt.claims',
  '{"sub":"d4200000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}',
  true
);

do $test$
declare
  v_result jsonb;
  v_list jsonb;
  v_template_id uuid;
  v_from date := date_trunc('week', current_date)::date + 7;
  v_created integer;
begin
  v_result := public.admin_hr_save_schedule_template(
    null, 'Synthetic Monday Day Shift',
    'd4100000-0000-4000-8000-000000000001'::uuid,
    array[1]::smallint[], 540, 1020, 30
  );
  v_template_id := (v_result->>'id')::uuid;
  if v_template_id is null then
    raise exception 'FAIL: template save returned no identifier';
  end if;

  v_list := public.admin_hr_shift_templates(
    'd4100000-0000-4000-8000-000000000001'::uuid, false
  );
  if jsonb_typeof(v_list) <> 'array'
     or not (v_list @> jsonb_build_array(jsonb_build_object('id', v_template_id))) then
    raise exception 'FAIL: saved template is missing from its scoped directory';
  end if;

  begin
    perform public.admin_hr_save_schedule_template(
      null, 'Out of scope template',
      'd4100000-0000-4000-8000-000000000002'::uuid,
      array[1]::smallint[], 540, 1020, 30
    );
    raise exception 'FAIL: manager created a template in another branch';
  exception
    when insufficient_privilege then null;
  end;

  v_result := public.admin_hr_assign_shift_template(
    v_template_id,
    array['d4300000-0000-4000-8000-000000000001'::uuid],
    'd4100000-0000-4000-8000-000000000001'::uuid,
    v_from, v_from, 'draft', 'synthetic schedule template test'
  );
  v_created := (v_result->>'created_count')::integer;
  if v_created <> 1 then
    raise exception 'FAIL: expected one generated shift, received %', v_created;
  end if;
  perform set_config('test.schedule_template_id', v_template_id::text, true);
end
$test$;

reset role;

do $persisted$
declare
  v_template_id uuid := current_setting('test.schedule_template_id')::uuid;
  v_from date := date_trunc('week', current_date)::date + 7;
begin
  if not exists (
    select 1 from hr.work_schedules
     where staff_id = 'd4300000-0000-4000-8000-000000000001'::uuid
       and branch_id = 'd4100000-0000-4000-8000-000000000001'::uuid
       and shift_template_id = v_template_id
       and status = 'draft'
       and scheduled_start::date = v_from
       and scheduled_end::date = v_from
  ) then
    raise exception 'FAIL: generated shift does not match the selected template and date';
  end if;
end
$persisted$;

rollback;
