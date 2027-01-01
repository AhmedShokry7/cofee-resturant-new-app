-- Isolated PostgreSQL behavior test for recruitment and organization RPCs.
-- All synthetic identity, branch, HR records and audit rows are rolled back.
begin;
insert into core.branches(id,brand_id,code,name_ar,name_en,address,is_active,settings)
values ('4f700000-0000-4000-8000-000000000001','00000000-0000-4000-8000-000000000001','TAL-B1','فرع التوظيف','Talent Branch','test',true,'{}'::jsonb);
insert into auth.users(id,email) values
 ('5f700000-0000-4000-8000-000000000001','talent-owner@test.local'),
 ('5f700000-0000-4000-8000-000000000002','talent-manager@test.local'),
 ('5f700000-0000-4000-8000-000000000003','talent-worker@test.local');
insert into identity.staff_members(id,user_id,status,full_name,email) values
 ('6f700000-0000-4000-8000-000000000001','5f700000-0000-4000-8000-000000000001','active','Talent Owner','talent-owner@test.local'),
 ('6f700000-0000-4000-8000-000000000002','5f700000-0000-4000-8000-000000000002','active','Talent Manager','talent-manager@test.local'),
 ('6f700000-0000-4000-8000-000000000003','5f700000-0000-4000-8000-000000000003','active','Talent Worker','talent-worker@test.local');
insert into identity.staff_roles(staff_id,role_id,branch_id)
select '6f700000-0000-4000-8000-000000000001',id,null from identity.roles where code='owner';
insert into identity.staff_roles(staff_id,role_id,branch_id)
select '6f700000-0000-4000-8000-000000000002',id,'4f700000-0000-4000-8000-000000000001' from identity.roles where code='branch_manager';
insert into identity.staff_roles(staff_id,role_id,branch_id)
select '6f700000-0000-4000-8000-000000000003',id,'4f700000-0000-4000-8000-000000000001' from identity.roles where code='cashier';

select set_config('request.jwt.claims','{"sub":"5f700000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}',true);
create temporary table talent_ids(requisition_id uuid,candidate_id uuid,unit_id uuid,position_id uuid,assignment_id uuid,contract_id uuid,asset_id uuid,asset_assignment_id uuid) on commit drop;
insert into talent_ids(requisition_id) select public.admin_hr_save_requisition(null,'4f700000-0000-4000-8000-000000000001','Barista','Cafe','full_time',1,null,'') returning requisition_id;
do $$ begin
  begin perform public.admin_hr_set_requisition_status((select requisition_id from talent_ids),'open');
    raise exception 'FAIL: branch manager approved a requisition without approval permission';
  exception when insufficient_privilege then null; end;
end $$;
select set_config('request.jwt.claims','{"sub":"5f700000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}',true);
select public.admin_hr_set_requisition_status((select requisition_id from talent_ids),'open');
select set_config('request.jwt.claims','{"sub":"5f700000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}',true);
update talent_ids set candidate_id=public.admin_hr_add_candidate(requisition_id,'Synthetic Candidate','candidate@test.local','0500000000','test');
select public.admin_hr_move_candidate((select candidate_id from talent_ids),'applied','screening','reviewed',null);

update talent_ids set unit_id=public.admin_hr_save_org_unit(null,'4f700000-0000-4000-8000-000000000001',null,'OPS','العمليات','Operations','active');
update talent_ids set position_id=public.admin_hr_save_org_position(null,'4f700000-0000-4000-8000-000000000001',(select unit_id from talent_ids),'مدير فرع','Branch manager',1,'open');
update talent_ids set assignment_id=public.admin_hr_assign_org_position(null,'6f700000-0000-4000-8000-000000000003','4f700000-0000-4000-8000-000000000001',(select position_id from talent_ids),current_date,null,'active','test');
do $$ begin
  begin perform public.admin_hr_assign_org_position(null,'6f700000-0000-4000-8000-000000000003','4f700000-0000-4000-8000-000000000001',(select position_id from talent_ids),current_date+1,null,'planned','overlap');
    raise exception 'FAIL: overlapping effective organization assignment was accepted';
  exception when sqlstate '23P01' then null; end;
end $$;
do $$ declare v jsonb; begin
  v:=public.admin_hr_organization_workspace('4f700000-0000-4000-8000-000000000001');
  if jsonb_array_length(v->'units')<>1 or jsonb_array_length(v->'positions')<>1 or jsonb_array_length(v->'assignments')<>1 then
    raise exception 'FAIL: branch organization workspace returned incomplete data'; end if;
  if has_table_privilege('authenticated','hr.recruitment_candidates','select') or has_table_privilege('authenticated','hr.org_assignments','select') then
    raise exception 'FAIL: direct client table read was granted'; end if;
  if has_function_privilege('anon','public.admin_hr_organization_workspace(uuid)','execute') then
    raise exception 'FAIL: anon can execute organization workspace'; end if;
end $$;

update talent_ids set contract_id=public.admin_hr_create_contract('6f700000-0000-4000-8000-000000000003','4f700000-0000-4000-8000-000000000001','C-2027-01','fixed_term',current_date,current_date+365,current_date+90,null,'Synthetic contract');
do $$ begin
  begin perform public.admin_hr_decide_contract((select contract_id from talent_ids),'approved','Unauthorized');
    raise exception 'FAIL: branch manager approved a contract without approval permission';
  exception when insufficient_privilege then null; end;
end $$;
select set_config('request.jwt.claims','{"sub":"5f700000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}',true);
select public.admin_hr_decide_contract((select contract_id from talent_ids),'approved','Reviewed');
select set_config('request.jwt.claims','{"sub":"5f700000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}',true);
update talent_ids set contract_id=public.admin_hr_create_contract('6f700000-0000-4000-8000-000000000003','4f700000-0000-4000-8000-000000000001','C-2027-02','fixed_term',current_date+30,current_date+400,null,null,'Overlapping contract');
select set_config('request.jwt.claims','{"sub":"5f700000-0000-4000-8000-000000000001","role":"authenticated","aud":"authenticated"}',true);
do $$ begin
  begin perform public.admin_hr_decide_contract((select contract_id from talent_ids),'approved','Overlapping dates');
    raise exception 'FAIL: overlapping employee contracts were approved';
  exception when sqlstate '23P01' then null; end;
end $$;
select set_config('request.jwt.claims','{"sub":"5f700000-0000-4000-8000-000000000002","role":"authenticated","aud":"authenticated"}',true);
update talent_ids set asset_id=public.admin_hr_save_employee_asset(null,'4f700000-0000-4000-8000-000000000001','LAP-01','Laptop','computer',current_date,4200,36,'available');
update talent_ids set asset_assignment_id=public.admin_hr_assign_employee_asset((select asset_id from talent_ids),'6f700000-0000-4000-8000-000000000003','4f700000-0000-4000-8000-000000000001',current_date,'Good condition');
do $$ begin
  begin perform public.admin_hr_assign_employee_asset((select asset_id from talent_ids),'6f700000-0000-4000-8000-000000000003','4f700000-0000-4000-8000-000000000001',current_date+1,'Duplicate');
    raise exception 'FAIL: assigned asset was issued twice';
  exception when insufficient_privilege then null; end;
end $$;
insert into hr.compensations(staff_id,basic_salary,effective_from,created_by)
values ('6f700000-0000-4000-8000-000000000003',1000,current_date,'6f700000-0000-4000-8000-000000000002');
do $$ declare v jsonb; v_worker jsonb; begin
  v:=public.admin_hr_employee_cost_planning(current_date);
  select value into v_worker from jsonb_array_elements(v) where value->>'staff_id'='6f700000-0000-4000-8000-000000000003';
  if (v_worker->>'asset_monthly_depreciation')::numeric<>116.67
    or (v_worker->>'monthly_planning_total')::numeric<>1116.67 then
    raise exception 'FAIL: assigned asset depreciation missing from employee planning cost: %',v_worker; end if;
end $$;
select public.admin_hr_return_employee_asset((select asset_assignment_id from talent_ids),current_date,'Returned in good condition');
do $$ declare v jsonb; begin
  v:=public.admin_hr_employee_operations('6f700000-0000-4000-8000-000000000003');
  if jsonb_array_length(v->'contracts')<>2 or jsonb_array_length(v->'assets')<>1 then
    raise exception 'FAIL: employee 360 operations did not return contract and asset history'; end if;
  if has_table_privilege('authenticated','hr.employee_contracts','select') or has_table_privilege('authenticated','hr.employee_assets','select') then
    raise exception 'FAIL: direct employee operations table read was granted'; end if;
end $$;
rollback;
