-- Local, branch-scoped organization model. Kept distinct from the hosted-only
-- organization tables until their dependency and data mapping are reviewed.
begin;
insert into identity.permissions(code,name_ar,name_en,description) values
 ('hr.organization.read','عرض الهيكل التنظيمي','View organization structure','Read authorized branch units, positions and assignments'),
 ('hr.organization.manage','إدارة الهيكل التنظيمي','Manage organization structure','Maintain units, positions and effective-dated assignments in authorized branches')
on conflict(code) do nothing;
insert into identity.role_permissions(role_id,permission_id)
select r.id,p.id from identity.roles r cross join identity.permissions p
where r.code in ('manager','branch_manager') and p.code in ('hr.organization.read','hr.organization.manage')
on conflict do nothing;
create table if not exists hr.org_units (
 id uuid primary key default gen_random_uuid(),
 branch_id uuid not null references core.branches(id) on delete restrict,
 parent_unit_id uuid,
 code text not null,
 name_ar text not null,
 name_en text not null,
 status text not null default 'active' check (status in ('active','inactive')),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 created_by uuid not null references identity.staff_members(id) on delete restrict,
 unique(id,branch_id), unique(branch_id,code),
 foreign key(parent_unit_id,branch_id) references hr.org_units(id,branch_id) on delete restrict,
 check(parent_unit_id is null or parent_unit_id<>id),
 check(btrim(code)<>'' and btrim(name_ar)<>'' and btrim(name_en)<>'')
);
create table if not exists hr.org_positions (
 id uuid primary key default gen_random_uuid(),
 branch_id uuid not null references core.branches(id) on delete restrict,
 unit_id uuid not null,
 title_ar text not null,
 title_en text not null,
 planned_headcount integer not null default 1 check(planned_headcount between 1 and 5000),
 status text not null default 'open' check(status in ('open','frozen','closed')),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 created_by uuid not null references identity.staff_members(id) on delete restrict,
 unique(id,branch_id),
 foreign key(unit_id,branch_id) references hr.org_units(id,branch_id) on delete restrict,
 check(btrim(title_ar)<>'' and btrim(title_en)<>'')
);
create table if not exists hr.org_assignments (
 id uuid primary key default gen_random_uuid(),
 branch_id uuid not null references core.branches(id) on delete restrict,
 staff_id uuid not null references identity.staff_members(id) on delete restrict,
 position_id uuid not null,
 starts_on date not null,
 ends_on date,
 status text not null default 'planned' check(status in ('planned','active','ended','cancelled')),
 note text not null default '',
 created_at timestamptz not null default now(),
 created_by uuid not null references identity.staff_members(id) on delete restrict,
 unique(id,branch_id),
 foreign key(position_id,branch_id) references hr.org_positions(id,branch_id) on delete restrict,
 check(ends_on is null or ends_on>=starts_on)
);
create index if not exists org_units_branch_parent_idx on hr.org_units(branch_id,parent_unit_id,status);
create index if not exists org_positions_branch_unit_idx on hr.org_positions(branch_id,unit_id,status);
create index if not exists org_assignments_staff_dates_idx on hr.org_assignments(staff_id,starts_on,ends_on);
alter table hr.org_units enable row level security;
alter table hr.org_positions enable row level security;
alter table hr.org_assignments enable row level security;
revoke all on hr.org_units,hr.org_positions,hr.org_assignments from public,anon,authenticated;

create or replace function public.admin_hr_organization_workspace(p_branch_id uuid default null)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
begin
 if not (identity.has_permission('hr.organization.read') or identity.has_permission('hr.organization.manage')) then
  raise exception 'organization permission required' using errcode='42501';
 end if;
 if p_branch_id is not null and not identity.can_manage_branch(p_branch_id) then
  raise exception 'branch outside access scope' using errcode='42501';
 end if;
 return jsonb_build_object(
  'branches',coalesce((select jsonb_agg(jsonb_build_object('id',b.id,'name_ar',b.name_ar,'name_en',b.name_en) order by b.name_ar)
   from core.branches b where b.is_active and identity.can_manage_branch(b.id) and (p_branch_id is null or b.id=p_branch_id)),'[]'::jsonb),
  'units',coalesce((select jsonb_agg(jsonb_build_object('id',u.id,'branch_id',u.branch_id,'parent_unit_id',u.parent_unit_id,'code',u.code,'name_ar',u.name_ar,'name_en',u.name_en,'status',u.status) order by u.name_ar)
   from hr.org_units u where identity.can_manage_branch(u.branch_id) and (p_branch_id is null or u.branch_id=p_branch_id)),'[]'::jsonb),
  'positions',coalesce((select jsonb_agg(jsonb_build_object('id',p.id,'branch_id',p.branch_id,'unit_id',p.unit_id,'unit_name_ar',u.name_ar,'unit_name_en',u.name_en,'title_ar',p.title_ar,'title_en',p.title_en,'planned_headcount',p.planned_headcount,'status',p.status,
    'assigned_count',(select count(*) from hr.org_assignments a where a.position_id=p.id and a.status in ('planned','active') and (a.ends_on is null or a.ends_on>=current_date))) order by p.title_ar)
   from hr.org_positions p join hr.org_units u on u.id=p.unit_id and u.branch_id=p.branch_id
   where identity.can_manage_branch(p.branch_id) and (p_branch_id is null or p.branch_id=p_branch_id)),'[]'::jsonb),
  'assignments',coalesce((select jsonb_agg(jsonb_build_object('id',a.id,'branch_id',a.branch_id,'staff_id',a.staff_id,'staff_name',s.full_name,'position_id',a.position_id,'position_ar',p.title_ar,'position_en',p.title_en,'starts_on',a.starts_on,'ends_on',a.ends_on,'status',a.status,'note',a.note) order by a.starts_on desc)
   from hr.org_assignments a join identity.staff_members s on s.id=a.staff_id join hr.org_positions p on p.id=a.position_id and p.branch_id=a.branch_id
   where hr.can_access_staff(a.staff_id) and identity.can_manage_branch(a.branch_id) and (p_branch_id is null or a.branch_id=p_branch_id)),'[]'::jsonb),
  'employees',case when identity.has_permission('hr.organization.manage') or identity.has_permission('hr.employee.read') then coalesce((select jsonb_agg(jsonb_build_object('id',s.id,'branch_id',sr.branch_id,'full_name',s.full_name) order by s.full_name)
   from identity.staff_members s join identity.staff_roles sr on sr.staff_id=s.id join core.branches b on b.id=sr.branch_id
   where s.status='active' and b.is_active and hr.can_access_staff(s.id) and identity.can_manage_branch(sr.branch_id)
    and (p_branch_id is null or sr.branch_id=p_branch_id)),'[]'::jsonb) else '[]'::jsonb end
 );
end;
$fn$;

create or replace function public.admin_hr_save_org_unit(p_id uuid,p_branch_id uuid,p_parent_unit_id uuid,p_code text,p_name_ar text,p_name_en text,p_status text)
returns uuid language plpgsql security definer set search_path = '' as $fn$
declare v_actor uuid; v_id uuid;
begin
 v_actor:=hr.require_permission('hr.organization.manage');
 if not identity.can_manage_branch(p_branch_id) then raise exception 'branch outside access scope' using errcode='42501'; end if;
 if p_parent_unit_id is not null and not exists(select 1 from hr.org_units u where u.id=p_parent_unit_id and u.branch_id=p_branch_id and u.status='active') then
  raise exception 'parent unit outside branch or inactive' using errcode='42501'; end if;
 if p_id is not null and p_parent_unit_id is not null and exists(
  with recursive descendants(id) as (
   select u.id from hr.org_units u where u.parent_unit_id=p_id and u.branch_id=p_branch_id
   union
   select u.id from hr.org_units u join descendants d on u.parent_unit_id=d.id where u.branch_id=p_branch_id
  ) select 1 from descendants where id=p_parent_unit_id
 ) then raise exception 'organization parent would create a cycle' using errcode='23514'; end if;
 if p_id is null then
  insert into hr.org_units(branch_id,parent_unit_id,code,name_ar,name_en,status,created_by) values(p_branch_id,p_parent_unit_id,upper(btrim(p_code)),btrim(p_name_ar),btrim(p_name_en),p_status,v_actor) returning id into v_id;
 else
  update hr.org_units set parent_unit_id=p_parent_unit_id,code=upper(btrim(p_code)),name_ar=btrim(p_name_ar),name_en=btrim(p_name_en),status=p_status,updated_at=now()
  where id=p_id and branch_id=p_branch_id returning id into v_id;
  if v_id is null then raise exception 'unit not found in branch' using errcode='42501'; end if;
 end if;
 perform identity.audit(case when p_id is null then 'hr.org_unit.create' else 'hr.org_unit.update' end,'hr.org_units',v_id,null,jsonb_build_object('code',upper(btrim(p_code)),'status',p_status),p_branch_id);
 return v_id;
end;
$fn$;

create or replace function public.admin_hr_save_org_position(p_id uuid,p_branch_id uuid,p_unit_id uuid,p_title_ar text,p_title_en text,p_planned_headcount integer,p_status text)
returns uuid language plpgsql security definer set search_path = '' as $fn$
declare v_actor uuid; v_id uuid;
begin
 v_actor:=hr.require_permission('hr.organization.manage');
 if not identity.can_manage_branch(p_branch_id) or not exists(select 1 from hr.org_units u where u.id=p_unit_id and u.branch_id=p_branch_id and u.status='active') then raise exception 'unit outside branch or inactive' using errcode='42501'; end if;
 if p_id is null then
  insert into hr.org_positions(branch_id,unit_id,title_ar,title_en,planned_headcount,status,created_by) values(p_branch_id,p_unit_id,btrim(p_title_ar),btrim(p_title_en),p_planned_headcount,p_status,v_actor) returning id into v_id;
 else
  update hr.org_positions set unit_id=p_unit_id,title_ar=btrim(p_title_ar),title_en=btrim(p_title_en),planned_headcount=p_planned_headcount,status=p_status,updated_at=now()
   where id=p_id and branch_id=p_branch_id returning id into v_id;
  if v_id is null then raise exception 'position not found in branch' using errcode='42501'; end if;
 end if;
 perform identity.audit(case when p_id is null then 'hr.org_position.create' else 'hr.org_position.update' end,'hr.org_positions',v_id,null,jsonb_build_object('status',p_status,'planned_headcount',p_planned_headcount),p_branch_id);
 return v_id;
end;
$fn$;

create or replace function public.admin_hr_assign_org_position(p_id uuid,p_staff_id uuid,p_branch_id uuid,p_position_id uuid,p_starts_on date,p_ends_on date,p_status text,p_note text)
returns uuid language plpgsql security definer set search_path = '' as $fn$
declare v_actor uuid; v_id uuid;
begin
 v_actor:=hr.require_permission('hr.organization.manage');
 perform hr.assert_staff_access(p_staff_id);
 if not identity.can_manage_branch(p_branch_id) or not exists(select 1 from identity.staff_roles sr join core.branches b on b.id=sr.branch_id where sr.staff_id=p_staff_id and sr.branch_id=p_branch_id and b.is_active) then raise exception 'employee outside branch scope' using errcode='42501'; end if;
 if not exists(select 1 from hr.org_positions p where p.id=p_position_id and p.branch_id=p_branch_id and p.status='open') then raise exception 'position outside branch or not open' using errcode='42501'; end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_staff_id::text,0));
 if exists(select 1 from hr.org_assignments a where a.staff_id=p_staff_id and a.id is distinct from p_id and a.status in ('planned','active')
   and pg_catalog.daterange(a.starts_on,coalesce(a.ends_on,'infinity'::date),'[]') && pg_catalog.daterange(p_starts_on,coalesce(p_ends_on,'infinity'::date),'[]')) then
  raise exception 'employee already has an overlapping organization assignment' using errcode='23P01';
 end if;
 if p_id is null and (select count(*) from hr.org_assignments a where a.position_id=p_position_id and a.status in ('planned','active') and (a.ends_on is null or a.ends_on>=current_date)) >=
    (select p.planned_headcount from hr.org_positions p where p.id=p_position_id) then
  raise exception 'position planned headcount is full' using errcode='23514';
 end if;
 if p_id is null then
  insert into hr.org_assignments(branch_id,staff_id,position_id,starts_on,ends_on,status,note,created_by) values(p_branch_id,p_staff_id,p_position_id,p_starts_on,p_ends_on,p_status,coalesce(btrim(p_note),''),v_actor) returning id into v_id;
 else
  update hr.org_assignments set position_id=p_position_id,starts_on=p_starts_on,ends_on=p_ends_on,status=p_status,note=coalesce(btrim(p_note),'') where id=p_id and staff_id=p_staff_id and branch_id=p_branch_id returning id into v_id;
  if v_id is null then raise exception 'assignment not found in branch' using errcode='42501'; end if;
 end if;
 perform identity.audit(case when p_id is null then 'hr.org_assignment.create' else 'hr.org_assignment.update' end,'hr.org_assignments',v_id,null,jsonb_build_object('status',p_status,'position_id',p_position_id),p_branch_id);
 return v_id;
end;
$fn$;

revoke all on function public.admin_hr_organization_workspace(uuid) from public,anon;
revoke all on function public.admin_hr_save_org_unit(uuid,uuid,uuid,text,text,text,text) from public,anon;
revoke all on function public.admin_hr_save_org_position(uuid,uuid,uuid,text,text,integer,text) from public,anon;
revoke all on function public.admin_hr_assign_org_position(uuid,uuid,uuid,uuid,date,date,text,text) from public,anon;
grant execute on function public.admin_hr_organization_workspace(uuid) to authenticated;
grant execute on function public.admin_hr_save_org_unit(uuid,uuid,uuid,text,text,text,text) to authenticated;
grant execute on function public.admin_hr_save_org_position(uuid,uuid,uuid,text,text,integer,text) to authenticated;
grant execute on function public.admin_hr_assign_org_position(uuid,uuid,uuid,uuid,date,date,text,text) to authenticated;
commit;
