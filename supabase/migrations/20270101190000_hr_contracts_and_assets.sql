-- Branch-scoped contract lifecycle and employee asset custody.
begin;
insert into identity.permissions(code,name_ar,name_en,description) values
 ('hr.contract.approve','اعتماد عقود الموظفين','Approve employee contracts','Approve or reject contract drafts in authorized branches')
on conflict(code) do nothing;
insert into identity.role_permissions(role_id,permission_id)
select r.id,p.id from identity.roles r cross join identity.permissions p
where r.code in ('manager','owner') and p.code='hr.contract.approve'
on conflict do nothing;

create table if not exists hr.employee_contracts (
 id uuid primary key default extensions.gen_random_uuid(),
 staff_id uuid not null references identity.staff_members(id) on delete restrict,
 branch_id uuid not null references core.branches(id) on delete restrict,
 contract_number text not null,
 contract_type text not null check(contract_type in ('fixed_term','indefinite','part_time','seasonal')),
 starts_on date not null,
 ends_on date,
 probation_ends_on date,
 status text not null default 'draft' check(status in ('draft','pending_approval','active','rejected','superseded','ended','cancelled')),
 document_id uuid references hr.employee_documents(id) on delete restrict,
 terms_summary text not null default '',
 created_at timestamptz not null default now(),
 created_by uuid not null references identity.staff_members(id) on delete restrict,
 decided_at timestamptz,
 decided_by uuid references identity.staff_members(id) on delete restrict,
 decision_note text not null default '',
 unique(branch_id,contract_number),
 check(ends_on is null or ends_on>=starts_on),
 check(probation_ends_on is null or probation_ends_on>=starts_on)
);
create index if not exists employee_contracts_staff_dates_idx on hr.employee_contracts(staff_id,starts_on desc,status);

create table if not exists hr.employee_assets (
 id uuid primary key default extensions.gen_random_uuid(),
 branch_id uuid not null references core.branches(id) on delete restrict,
 asset_tag text not null,
 asset_name text not null,
 asset_category text not null,
 acquired_on date,
 purchase_cost numeric(12,2) not null default 0 check(purchase_cost>=0),
 useful_life_months integer check(useful_life_months is null or useful_life_months between 1 and 600),
 status text not null default 'available' check(status in ('available','assigned','maintenance','retired','lost')),
 created_at timestamptz not null default now(),
 created_by uuid not null references identity.staff_members(id) on delete restrict,
 unique(branch_id,asset_tag),
 check(length(btrim(asset_tag)) between 1 and 80 and length(btrim(asset_name)) between 1 and 160)
);
create table if not exists hr.employee_asset_assignments (
 id uuid primary key default extensions.gen_random_uuid(),
 asset_id uuid not null references hr.employee_assets(id) on delete restrict,
 staff_id uuid not null references identity.staff_members(id) on delete restrict,
 branch_id uuid not null references core.branches(id) on delete restrict,
 starts_on date not null,
 ends_on date,
 status text not null default 'assigned' check(status in ('assigned','returned','lost','written_off')),
 condition_note text not null default '',
 created_at timestamptz not null default now(),
 created_by uuid not null references identity.staff_members(id) on delete restrict,
 check(ends_on is null or ends_on>=starts_on)
);
create index if not exists employee_asset_assignments_staff_idx on hr.employee_asset_assignments(staff_id,starts_on desc);
alter table hr.employee_contracts enable row level security;
alter table hr.employee_assets enable row level security;
alter table hr.employee_asset_assignments enable row level security;
revoke all on hr.employee_contracts,hr.employee_assets,hr.employee_asset_assignments from public,anon,authenticated;

create or replace function public.admin_hr_employee_operations(p_staff_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
begin
 if not (identity.has_permission('hr.operations.read') or identity.has_permission('hr.operations.manage')) then
  raise exception 'missing permission: hr.operations.read' using errcode='42501'; end if;
 perform hr.assert_staff_access(p_staff_id);
 return jsonb_build_object(
  'contracts',coalesce((select jsonb_agg(jsonb_build_object('id',c.id,'branch_id',c.branch_id,'contract_number',c.contract_number,'contract_type',c.contract_type,'starts_on',c.starts_on,'ends_on',c.ends_on,'probation_ends_on',c.probation_ends_on,'status',c.status,'document_id',c.document_id,'terms_summary',c.terms_summary,'decided_at',c.decided_at,'decision_note',c.decision_note) order by c.starts_on desc,c.created_at desc)
   from hr.employee_contracts c where c.staff_id=p_staff_id and hr.can_access_staff(c.staff_id)),'[]'::jsonb),
  'documents',coalesce((select jsonb_agg(jsonb_build_object('id',d.id,'title',d.title,'document_key',d.document_key,'file_name',d.file_name) order by d.uploaded_at desc)
   from hr.employee_documents d where d.staff_id=p_staff_id and d.status<>'archived'),'[]'::jsonb),
  'assets',coalesce((select jsonb_agg(jsonb_build_object('id',a.id,'branch_id',a.branch_id,'asset_tag',a.asset_tag,'asset_name',a.asset_name,'asset_category',a.asset_category,'acquired_on',a.acquired_on,'purchase_cost',a.purchase_cost,'useful_life_months',a.useful_life_months,'status',a.status,'assignment_id',x.id,'assignment_status',x.status,'starts_on',x.starts_on,'ends_on',x.ends_on,'condition_note',x.condition_note) order by a.asset_name)
   from hr.employee_assets a left join lateral (select xa.* from hr.employee_asset_assignments xa where xa.asset_id=a.id and xa.staff_id=p_staff_id order by xa.starts_on desc limit 1) x on true
   where identity.can_manage_branch(a.branch_id) and (x.staff_id=p_staff_id or a.status='available')),'[]'::jsonb)
 );
end;
$fn$;

create or replace function public.admin_hr_create_contract(p_staff_id uuid,p_branch_id uuid,p_contract_number text,p_contract_type text,p_starts_on date,p_ends_on date,p_probation_ends_on date,p_document_id uuid,p_terms_summary text)
returns uuid language plpgsql security definer set search_path = '' as $fn$
declare v_actor uuid; v_id uuid;
begin
 v_actor:=hr.require_permission('hr.operations.manage'); perform hr.assert_staff_access(p_staff_id);
 if not identity.can_manage_branch(p_branch_id) or not exists(select 1 from identity.staff_roles sr join core.branches b on b.id=sr.branch_id where sr.staff_id=p_staff_id and sr.branch_id=p_branch_id and b.is_active) then raise exception 'employee outside branch scope' using errcode='42501'; end if;
 if p_document_id is not null and not exists(select 1 from hr.employee_documents d where d.id=p_document_id and d.staff_id=p_staff_id and d.status<>'archived') then raise exception 'contract document does not belong to employee' using errcode='42501'; end if;
 insert into hr.employee_contracts(staff_id,branch_id,contract_number,contract_type,starts_on,ends_on,probation_ends_on,document_id,terms_summary,created_by)
 values(p_staff_id,p_branch_id,btrim(p_contract_number),p_contract_type,p_starts_on,p_ends_on,p_probation_ends_on,p_document_id,coalesce(btrim(p_terms_summary),''),v_actor) returning id into v_id;
 perform identity.audit('hr.contract.create','hr.employee_contracts',v_id,null,jsonb_build_object('contract_type',p_contract_type,'status','draft'),p_branch_id);
 return v_id;
end;
$fn$;

create or replace function public.admin_hr_decide_contract(p_id uuid,p_decision text,p_note text)
returns void language plpgsql security definer set search_path = '' as $fn$
declare v_actor uuid; v_staff uuid; v_branch uuid; v_old text;
begin
 v_actor:=hr.require_permission('hr.contract.approve');
 select staff_id,branch_id,status into v_staff,v_branch,v_old from hr.employee_contracts where id=p_id for update;
 if v_staff is null or not identity.can_manage_branch(v_branch) then raise exception 'contract outside branch scope' using errcode='42501'; end if;
 if v_old not in ('draft','pending_approval') or p_decision not in ('approved','rejected') then raise exception 'contract cannot be decided' using errcode='23514'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(v_staff::text,0));
 if p_decision='approved' and exists(select 1 from hr.employee_contracts c where c.staff_id=v_staff and c.id<>p_id and c.status='active' and pg_catalog.daterange(c.starts_on,coalesce(c.ends_on,'infinity'::date),'[]') && pg_catalog.daterange((select starts_on from hr.employee_contracts where id=p_id),coalesce((select ends_on from hr.employee_contracts where id=p_id),'infinity'::date),'[]')) then
  raise exception 'active employee contracts overlap' using errcode='23P01'; end if;
 if p_decision='approved' then update hr.employee_contracts set status='superseded',decided_at=now(),decided_by=v_actor where staff_id=v_staff and status='active' and id<>p_id; end if;
 update hr.employee_contracts set status=case when p_decision='approved' then 'active' else 'rejected' end,decided_at=now(),decided_by=v_actor,decision_note=coalesce(btrim(p_note),'') where id=p_id;
 perform identity.audit('hr.contract.decision','hr.employee_contracts',p_id,jsonb_build_object('status',v_old),jsonb_build_object('status',p_decision),v_branch);
end;
$fn$;

create or replace function public.admin_hr_save_employee_asset(p_id uuid,p_branch_id uuid,p_asset_tag text,p_asset_name text,p_asset_category text,p_acquired_on date,p_purchase_cost numeric,p_useful_life_months integer,p_status text)
returns uuid language plpgsql security definer set search_path = '' as $fn$
declare v_actor uuid; v_id uuid;
begin
 v_actor:=hr.require_permission('hr.operations.manage');
 if not identity.can_manage_branch(p_branch_id) then raise exception 'branch outside access scope' using errcode='42501'; end if;
 if p_id is null then
  insert into hr.employee_assets(branch_id,asset_tag,asset_name,asset_category,acquired_on,purchase_cost,useful_life_months,status,created_by) values(p_branch_id,btrim(p_asset_tag),btrim(p_asset_name),btrim(p_asset_category),p_acquired_on,p_purchase_cost,p_useful_life_months,p_status,v_actor) returning id into v_id;
 else
  update hr.employee_assets set asset_tag=btrim(p_asset_tag),asset_name=btrim(p_asset_name),asset_category=btrim(p_asset_category),acquired_on=p_acquired_on,purchase_cost=p_purchase_cost,useful_life_months=p_useful_life_months,status=p_status where id=p_id and branch_id=p_branch_id returning id into v_id;
  if v_id is null then raise exception 'asset outside branch scope' using errcode='42501'; end if;
 end if;
 perform identity.audit(case when p_id is null then 'hr.asset.create' else 'hr.asset.update' end,'hr.employee_assets',v_id,null,jsonb_build_object('status',p_status,'asset_tag',btrim(p_asset_tag)),p_branch_id);
 return v_id;
end;
$fn$;

create or replace function public.admin_hr_assign_employee_asset(p_asset_id uuid,p_staff_id uuid,p_branch_id uuid,p_starts_on date,p_condition_note text)
returns uuid language plpgsql security definer set search_path = '' as $fn$
declare v_actor uuid; v_id uuid;
begin
 v_actor:=hr.require_permission('hr.operations.manage'); perform hr.assert_staff_access(p_staff_id);
 if not identity.can_manage_branch(p_branch_id) or not exists(select 1 from identity.staff_roles sr join core.branches b on b.id=sr.branch_id where sr.staff_id=p_staff_id and sr.branch_id=p_branch_id and b.is_active) then raise exception 'employee outside branch scope' using errcode='42501'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_asset_id::text,0));
 if not exists(select 1 from hr.employee_assets a where a.id=p_asset_id and a.branch_id=p_branch_id and a.status='available') then raise exception 'asset unavailable or outside branch' using errcode='42501'; end if;
 insert into hr.employee_asset_assignments(asset_id,staff_id,branch_id,starts_on,condition_note,created_by) values(p_asset_id,p_staff_id,p_branch_id,p_starts_on,coalesce(btrim(p_condition_note),''),v_actor) returning id into v_id;
 update hr.employee_assets set status='assigned' where id=p_asset_id;
 perform identity.audit('hr.asset.assign','hr.employee_asset_assignments',v_id,null,jsonb_build_object('asset_id',p_asset_id,'staff_id',p_staff_id),p_branch_id);
 return v_id;
end;
$fn$;

create or replace function public.admin_hr_return_employee_asset(p_assignment_id uuid,p_ends_on date,p_condition_note text)
returns void language plpgsql security definer set search_path = '' as $fn$
declare v_actor uuid; v_asset uuid; v_staff uuid; v_branch uuid;
begin
 v_actor:=hr.require_permission('hr.operations.manage');
 select asset_id,staff_id,branch_id into v_asset,v_staff,v_branch from hr.employee_asset_assignments where id=p_assignment_id and status='assigned' for update;
 if v_asset is null or not identity.can_manage_branch(v_branch) then raise exception 'assignment outside branch or already returned' using errcode='42501'; end if;
 update hr.employee_asset_assignments set ends_on=p_ends_on,status='returned',condition_note=coalesce(btrim(p_condition_note),condition_note) where id=p_assignment_id;
 update hr.employee_assets set status='available' where id=v_asset;
 perform identity.audit('hr.asset.return','hr.employee_asset_assignments',p_assignment_id,null,jsonb_build_object('status','returned','ends_on',p_ends_on),v_branch);
end;
$fn$;

revoke all on function public.admin_hr_employee_operations(uuid) from public,anon;
revoke all on function public.admin_hr_create_contract(uuid,uuid,text,text,date,date,date,uuid,text) from public,anon;
revoke all on function public.admin_hr_decide_contract(uuid,text,text) from public,anon;
revoke all on function public.admin_hr_save_employee_asset(uuid,uuid,text,text,text,date,numeric,integer,text) from public,anon;
revoke all on function public.admin_hr_assign_employee_asset(uuid,uuid,uuid,date,text) from public,anon;
revoke all on function public.admin_hr_return_employee_asset(uuid,date,text) from public,anon;
grant execute on function public.admin_hr_employee_operations(uuid) to authenticated;
grant execute on function public.admin_hr_create_contract(uuid,uuid,text,text,date,date,date,uuid,text) to authenticated;
grant execute on function public.admin_hr_decide_contract(uuid,text,text) to authenticated;
grant execute on function public.admin_hr_save_employee_asset(uuid,uuid,text,text,text,date,numeric,integer,text) to authenticated;
grant execute on function public.admin_hr_assign_employee_asset(uuid,uuid,uuid,date,text) to authenticated;
grant execute on function public.admin_hr_return_employee_asset(uuid,date,text) to authenticated;
commit;
