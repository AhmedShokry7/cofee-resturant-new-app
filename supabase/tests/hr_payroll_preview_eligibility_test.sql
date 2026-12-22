-- Preview diagnostics for unregistered active employees and restricted branch scope.
begin;

insert into core.branches (id,brand_id,code,name_ar,name_en,address,is_active,settings) values
  ('4f910000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000001','PV-B1','فرع المعاينة','Preview A','addr',true,'{}'),
  ('4f910000-0000-4000-8000-000000000002','00000000-0000-4000-8000-000000000001','PV-B2','فرع خارجي','Preview B','addr',true,'{}');
insert into auth.users (id,email) values
  ('5f910000-0000-4000-8000-000000000001','preview-manager@test.local'),
  ('5f910000-0000-4000-8000-000000000002','preview-unregistered@test.local'),
  ('5f910000-0000-4000-8000-000000000003','preview-foreign@test.local'),
  ('5f910000-0000-4000-8000-000000000004','preview-terminated@test.local'),
  ('5f910000-0000-4000-8000-000000000005','preview-branch-manager@test.local');
insert into identity.staff_members (id,user_id,status,full_name,email) values
  ('6f910000-0000-4000-8000-000000000001','5f910000-0000-4000-8000-000000000001','active','Preview Manager','preview-manager@test.local'),
  ('6f910000-0000-4000-8000-000000000002','5f910000-0000-4000-8000-000000000002','active','No Employment Record','preview-unregistered@test.local'),
  ('6f910000-0000-4000-8000-000000000003','5f910000-0000-4000-8000-000000000003','active','Foreign No Record','preview-foreign@test.local'),
  ('6f910000-0000-4000-8000-000000000004','5f910000-0000-4000-8000-000000000004','active','Terminated Worker','preview-terminated@test.local'),
  ('6f910000-0000-4000-8000-000000000005','5f910000-0000-4000-8000-000000000005','active','Branch Manager','preview-branch-manager@test.local');
insert into identity.staff_roles (staff_id,role_id,branch_id)
select '6f910000-0000-4000-8000-000000000001',r.id,null
from identity.roles r where r.code='manager';
insert into identity.staff_roles (staff_id,role_id,branch_id)
select '6f910000-0000-4000-8000-000000000005',r.id,'4f910000-0000-4000-8000-000000000001'
from identity.roles r where r.code='branch_manager';
insert into identity.staff_roles (staff_id,role_id,branch_id)
select x.staff_id,r.id,x.branch_id from (values
  ('6f910000-0000-4000-8000-000000000002'::uuid,'4f910000-0000-4000-8000-000000000001'::uuid),
  ('6f910000-0000-4000-8000-000000000003'::uuid,'4f910000-0000-4000-8000-000000000002'::uuid),
  ('6f910000-0000-4000-8000-000000000004'::uuid,'4f910000-0000-4000-8000-000000000001'::uuid)
) x(staff_id,branch_id) cross join identity.roles r where r.code='cashier';
update hr.employment_records set employment_status='terminated', hired_on=current_date-100,
  terminated_on=date_trunc('month',current_date)::date-1
where staff_id='6f910000-0000-4000-8000-000000000004';
delete from hr.employment_records where staff_id in (
  '6f910000-0000-4000-8000-000000000002','6f910000-0000-4000-8000-000000000003');
insert into identity.role_permissions(role_id,permission_id)
select r.id,p.id from identity.roles r cross join identity.permissions p
where r.code='branch_manager' and p.code='hr.payroll.read'
on conflict do nothing;
insert into identity.role_permissions(role_id,permission_id)
select r.id,p.id from identity.roles r cross join identity.permissions p
where r.code='branch_manager' and p.code='hr.payroll.manage'
on conflict do nothing;
insert into identity.role_permissions(role_id,permission_id)
select r.id,p.id from identity.roles r cross join identity.permissions p
where r.code='manager' and p.code='hr.payroll.manage'
on conflict do nothing;

do $$
declare v jsonb; v_count integer; v_branch_denied boolean := false;
begin
  if has_function_privilege('anon','public.admin_hr_preview_payroll(integer,integer)','execute') then
    raise exception 'FAIL preview: anon can execute payroll preview'; end if;
  perform set_config('request.jwt.claims','{"sub":"5f910000-0000-4000-8000-000000000005","role":"authenticated","aud":"authenticated"}',true);
  begin
    perform public.admin_hr_preview_payroll(extract(year from current_date)::integer,
                                             extract(month from current_date)::integer);
  exception when insufficient_privilege then v_branch_denied := true;
  end;
  if not v_branch_denied then
    raise exception 'FAIL preview: a branch restricted payroll manager received an all-branch preview';
  end if;
  perform set_config('request.jwt.claims','{"sub":"5f910000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}',true);
  v := public.admin_hr_preview_payroll(extract(year from current_date)::integer,
                                       extract(month from current_date)::integer);
  select count(*) into v_count from jsonb_array_elements(v->'missing_data') m
   where m->>'staff_id'='6f910000-0000-4000-8000-000000000002'
     and m->>'reason'='no employment record';
  if v_count is distinct from 1
     or (select count(*) from jsonb_array_elements(v->'missing_data') m
          where m->>'staff_id'='6f910000-0000-4000-8000-000000000003'
            and m->>'reason'='no employment record') is distinct from 1
     or exists(select 1 from jsonb_array_elements(v->'missing_data') m
                where m->>'staff_id'='6f910000-0000-4000-8000-000000000004')
     or exists(select 1 from jsonb_array_elements(v->'employees') e
                where e->>'staff_id' in ('6f910000-0000-4000-8000-000000000002',
                                          '6f910000-0000-4000-8000-000000000004')) then
    raise exception 'FAIL preview: missing employment or branch eligibility differs: %',v; end if;

  insert into hr.employment_records(staff_id,employment_status,hired_on)
  values ('6f910000-0000-4000-8000-000000000002','active',current_date-100);
  v := public.admin_hr_preview_payroll(extract(year from current_date)::integer,
                                       extract(month from current_date)::integer);
  if exists(select 1 from jsonb_array_elements(v->'missing_data') m
             where m->>'staff_id'='6f910000-0000-4000-8000-000000000002'
               and m->>'reason'='no employment record')
     or not exists(select 1 from jsonb_array_elements(v->'missing_data') m
                    where m->>'staff_id'='6f910000-0000-4000-8000-000000000002'
                      and m->>'reason'='missing_compensation') then
    raise exception 'FAIL preview: post-registration missing compensation is not distinguished: %',v; end if;
end $$;

select 'reached the end: no assertion failed' as verdict;
rollback;
