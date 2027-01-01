begin;

insert into identity.permissions(code,name_ar,name_en,description) values
 ('hr.recruitment.read','عرض التوظيف والمرشحين','View recruitment and candidates','Read candidate data in authorized branches'),
 ('hr.recruitment.manage','إدارة التوظيف والمرشحين','Manage recruitment and candidates','Create requisitions and manage candidates in authorized branches'),
 ('hr.recruitment.approve','اعتماد طلبات التوظيف','Approve job requisitions','Open and approve requisitions in authorized branches'),
 ('hr.onboarding.read','عرض تجهيز الموظفين','View employee onboarding','Read onboarding tasks in authorized branches'),
 ('hr.onboarding.manage','إدارة تجهيز الموظفين','Manage employee onboarding','Create and update onboarding tasks in authorized branches')
on conflict (code) do nothing;

insert into identity.role_permissions(role_id,permission_id)
select r.id,p.id from identity.roles r cross join identity.permissions p
where r.code='manager' and p.code in (
 'hr.recruitment.read','hr.recruitment.manage','hr.recruitment.approve',
 'hr.onboarding.read','hr.onboarding.manage')
on conflict do nothing;

insert into identity.role_permissions(role_id,permission_id)
select r.id,p.id from identity.roles r cross join identity.permissions p
where r.code='branch_manager' and p.code in (
 'hr.recruitment.read','hr.recruitment.manage','hr.onboarding.read','hr.onboarding.manage')
on conflict do nothing;

create table if not exists hr.job_requisitions (
 id uuid primary key default extensions.gen_random_uuid(),
 branch_id uuid not null references core.branches(id) on delete restrict,
 title text not null check (length(btrim(title)) between 2 and 120),
 department text not null default '' check (length(department) <= 120),
 employment_type text not null default 'full_time'
   check (employment_type in ('full_time','part_time','seasonal','contract')),
 openings integer not null default 1 check (openings between 1 and 500),
 status text not null default 'draft'
   check (status in ('draft','open','paused','filled','cancelled')),
 hiring_manager_id uuid references identity.staff_members(id) on delete set null,
 target_start_on date,
 description text not null default '' check (length(description) <= 4000),
 created_by uuid references identity.staff_members(id) on delete set null,
 approved_by uuid references identity.staff_members(id) on delete set null,
 approved_at timestamptz,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 unique(id,branch_id),
 constraint requisition_approval_matches_status check
   (status not in ('open','paused','filled') or (approved_by is not null and approved_at is not null))
);

create table if not exists hr.recruitment_candidates (
 id uuid primary key default extensions.gen_random_uuid(),
 requisition_id uuid not null,
 branch_id uuid not null,
 full_name text not null check (length(btrim(full_name)) between 2 and 160),
 email text not null default '' check (length(email) <= 254),
 phone text not null default '' check (length(phone) <= 40),
 source text not null default '' check (length(source) <= 100),
 stage text not null default 'applied'
   check (stage in ('applied','screening','interview','offer','hired','rejected','withdrawn')),
 applied_on date not null default current_date,
 hired_staff_id uuid references identity.staff_members(id) on delete restrict,
 created_by uuid references identity.staff_members(id) on delete set null,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 unique(id,branch_id),
 foreign key(requisition_id,branch_id)
   references hr.job_requisitions(id,branch_id) on delete restrict,
 constraint hired_candidate_has_employee check (stage <> 'hired' or hired_staff_id is not null)
);

create table if not exists hr.recruitment_candidate_events (
 id uuid primary key default extensions.gen_random_uuid(),
 candidate_id uuid not null references hr.recruitment_candidates(id) on delete restrict,
 branch_id uuid not null references core.branches(id) on delete restrict,
 prior_stage text,
 next_stage text not null,
 note text not null default '' check (length(note) <= 2000),
 actor_id uuid references identity.staff_members(id) on delete set null,
 created_at timestamptz not null default now()
);

create table if not exists hr.onboarding_tasks (
 id uuid primary key default extensions.gen_random_uuid(),
 staff_id uuid not null references identity.staff_members(id) on delete restrict,
 branch_id uuid not null references core.branches(id) on delete restrict,
 title text not null check (length(btrim(title)) between 2 and 160),
 category text not null default 'general'
   check (category in ('general','documents','access','training','equipment','policy')),
 due_on date,
 status text not null default 'pending'
   check (status in ('pending','in_progress','completed','blocked','cancelled')),
 assigned_to uuid references identity.staff_members(id) on delete set null,
 note text not null default '' check (length(note) <= 2000),
 created_by uuid references identity.staff_members(id) on delete set null,
 completed_by uuid references identity.staff_members(id) on delete set null,
 completed_at timestamptz,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint onboarding_completion_consistency check
   ((status = 'completed') = (completed_at is not null and completed_by is not null))
);

create index if not exists hr_requisitions_branch_status_idx
 on hr.job_requisitions(branch_id,status,updated_at desc);
create index if not exists hr_candidates_branch_stage_idx
 on hr.recruitment_candidates(branch_id,stage,applied_on desc);
create index if not exists hr_candidates_requisition_idx
 on hr.recruitment_candidates(requisition_id,applied_on desc);
create index if not exists hr_onboarding_branch_due_idx
 on hr.onboarding_tasks(branch_id,status,due_on,staff_id);

alter table hr.job_requisitions enable row level security;
alter table hr.recruitment_candidates enable row level security;
alter table hr.recruitment_candidate_events enable row level security;
alter table hr.onboarding_tasks enable row level security;
revoke all on hr.job_requisitions,hr.recruitment_candidates,
 hr.recruitment_candidate_events,hr.onboarding_tasks from public,anon,authenticated;

create or replace function public.admin_hr_people_workspace(p_branch_id uuid default null)
returns jsonb language plpgsql stable security definer set search_path = '' as $fn$
declare v_staff uuid;
begin
 v_staff := hr.require_staff();
 if not (
   identity.has_permission('hr.recruitment.read') or
   identity.has_permission('hr.onboarding.read') or
   identity.has_permission('hr.organization.read') or
   identity.has_permission('hr.organization.manage')
 ) then raise exception 'HR people workspace permission required' using errcode='42501'; end if;
 if p_branch_id is not null and not identity.can_manage_branch(p_branch_id) then
   raise exception 'branch outside access scope' using errcode='42501';
 end if;
 return jsonb_build_object(
  'branches',coalesce((select jsonb_agg(jsonb_build_object('id',b.id,'name_ar',b.name_ar,'name_en',b.name_en) order by b.name_ar)
    from core.branches b where b.is_active and identity.can_manage_branch(b.id)),'[]'::jsonb),
  'requisitions',case when identity.has_permission('hr.recruitment.read') then coalesce((
    select jsonb_agg(jsonb_build_object('id',r.id,'branch_id',r.branch_id,'branch_name_ar',b.name_ar,'branch_name_en',b.name_en,
      'title',r.title,'department',r.department,'employment_type',r.employment_type,'openings',r.openings,'status',r.status,
      'hiring_manager_id',r.hiring_manager_id,'target_start_on',r.target_start_on,'description',r.description,
      'candidate_count',(select count(*) from hr.recruitment_candidates c where c.requisition_id=r.id)) order by r.updated_at desc)
    from hr.job_requisitions r join core.branches b on b.id=r.branch_id
    where identity.can_manage_branch(r.branch_id) and (p_branch_id is null or r.branch_id=p_branch_id)
  ),'[]'::jsonb) else '[]'::jsonb end,
  'candidates',case when identity.has_permission('hr.recruitment.read') then coalesce((
    select jsonb_agg(jsonb_build_object('id',c.id,'requisition_id',c.requisition_id,'branch_id',c.branch_id,
      'requisition_title',r.title,'full_name',c.full_name,'email',c.email,'phone',c.phone,'source',c.source,
      'stage',c.stage,'applied_on',c.applied_on,'hired_staff_id',c.hired_staff_id) order by c.applied_on desc,c.created_at desc)
    from hr.recruitment_candidates c join hr.job_requisitions r on r.id=c.requisition_id
    where identity.can_manage_branch(c.branch_id) and (p_branch_id is null or c.branch_id=p_branch_id)
  ),'[]'::jsonb) else '[]'::jsonb end,
  'onboarding_tasks',case when identity.has_permission('hr.onboarding.read') then coalesce((
    select jsonb_agg(jsonb_build_object('id',t.id,'staff_id',t.staff_id,'staff_name',s.full_name,
      'branch_id',t.branch_id,'title',t.title,'category',t.category,'due_on',t.due_on,'status',t.status,
      'assigned_to',t.assigned_to,'note',t.note,'completed_at',t.completed_at) order by t.due_on nulls last,t.created_at desc)
    from hr.onboarding_tasks t join identity.staff_members s on s.id=t.staff_id
    where hr.can_access_staff(t.staff_id) and (p_branch_id is null or t.branch_id=p_branch_id)
  ),'[]'::jsonb) else '[]'::jsonb end,
  'employees',case when identity.has_permission('hr.onboarding.read') then coalesce((
    select jsonb_agg(jsonb_build_object('id',s.id,'branch_id',sr.branch_id,'full_name',s.full_name) order by s.full_name)
    from identity.staff_members s join identity.staff_roles sr on sr.staff_id=s.id
    join core.branches b on b.id=sr.branch_id
    where s.status='active' and b.is_active and identity.can_manage_branch(sr.branch_id)
      and hr.can_access_staff(s.id) and (p_branch_id is null or sr.branch_id=p_branch_id)
  ),'[]'::jsonb) else '[]'::jsonb end,
  'can_manage_recruitment',identity.has_permission('hr.recruitment.manage'),
  'can_approve_recruitment',identity.has_permission('hr.recruitment.approve'),
  'can_manage_onboarding',identity.has_permission('hr.onboarding.manage'),
  'can_manage_organization',identity.has_permission('hr.organization.manage'),
  'my_staff_id',v_staff
 );
end;
$fn$;

create or replace function public.admin_hr_save_requisition(
 p_id uuid,p_branch_id uuid,p_title text,p_department text,p_employment_type text,
 p_openings integer,p_target_start_on date,p_description text
) returns uuid language plpgsql security definer set search_path = '' as $fn$
declare v_actor uuid; v_id uuid;
begin
 v_actor:=hr.require_permission('hr.recruitment.manage');
 if not identity.can_manage_branch(p_branch_id) then raise exception 'branch outside access scope' using errcode='42501'; end if;
 if p_id is null then
  insert into hr.job_requisitions(branch_id,title,department,employment_type,openings,target_start_on,description,created_by)
  values(p_branch_id,btrim(p_title),coalesce(btrim(p_department),''),p_employment_type,p_openings,p_target_start_on,coalesce(p_description,''),v_actor)
  returning id into v_id;
  perform identity.audit('hr.requisition.create','hr.job_requisitions',v_id,null,jsonb_build_object('title',btrim(p_title),'status','draft'),p_branch_id);
  return v_id;
 end if;
 select r.id into v_id from hr.job_requisitions r where r.id=p_id and r.branch_id=p_branch_id for update;
 if v_id is null then raise exception 'requisition not found in branch' using errcode='42501'; end if;
 update hr.job_requisitions set title=btrim(p_title),department=coalesce(btrim(p_department),''),employment_type=p_employment_type,
   openings=p_openings,target_start_on=p_target_start_on,description=coalesce(p_description,''),updated_at=now()
 where id=v_id and status in ('draft','paused');
 if not found then raise exception 'only draft or paused requisitions can be edited' using errcode='23514'; end if;
 perform identity.audit('hr.requisition.update','hr.job_requisitions',v_id,null,jsonb_build_object('title',btrim(p_title)),p_branch_id);
 return v_id;
end;
$fn$;

create or replace function public.admin_hr_set_requisition_status(p_id uuid,p_status text)
returns void language plpgsql security definer set search_path = '' as $fn$
declare v_actor uuid; v_branch uuid; v_old text;
begin
 v_actor:=hr.require_permission('hr.recruitment.approve');
 if p_status not in ('open','paused','filled','cancelled') then raise exception 'invalid requisition status' using errcode='22023'; end if;
 select branch_id,status into v_branch,v_old from hr.job_requisitions where id=p_id for update;
 if v_branch is null or not identity.can_manage_branch(v_branch) then raise exception 'requisition outside branch scope' using errcode='42501'; end if;
 if v_old='draft' and p_status<>'open' then raise exception 'draft requisitions must be opened first' using errcode='23514'; end if;
 if v_old in ('filled','cancelled') then raise exception 'closed requisitions cannot change status' using errcode='23514'; end if;
 update hr.job_requisitions set status=p_status,approved_by=coalesce(approved_by,v_actor),approved_at=coalesce(approved_at,now()),updated_at=now() where id=p_id;
 perform identity.audit('hr.requisition.status','hr.job_requisitions',p_id,jsonb_build_object('status',v_old),jsonb_build_object('status',p_status),v_branch);
end;
$fn$;

create or replace function public.admin_hr_add_candidate(
 p_requisition_id uuid,p_full_name text,p_email text,p_phone text,p_source text
) returns uuid language plpgsql security definer set search_path = '' as $fn$
declare v_actor uuid; v_branch uuid; v_id uuid;
begin
 v_actor:=hr.require_permission('hr.recruitment.manage');
 select branch_id into v_branch from hr.job_requisitions where id=p_requisition_id and status='open';
 if v_branch is null or not identity.can_manage_branch(v_branch) then raise exception 'open requisition outside branch scope' using errcode='42501'; end if;
 insert into hr.recruitment_candidates(requisition_id,branch_id,full_name,email,phone,source,created_by)
 values(p_requisition_id,v_branch,btrim(p_full_name),coalesce(btrim(p_email),''),coalesce(btrim(p_phone),''),coalesce(btrim(p_source),''),v_actor)
 returning id into v_id;
 insert into hr.recruitment_candidate_events(candidate_id,branch_id,prior_stage,next_stage,note,actor_id)
 values(v_id,v_branch,null,'applied','Candidate added',v_actor);
 perform identity.audit('hr.candidate.create','hr.recruitment_candidates',v_id,null,jsonb_build_object('stage','applied'),v_branch);
 return v_id;
end;
$fn$;

create or replace function public.admin_hr_move_candidate(
 p_id uuid,p_expected_stage text,p_next_stage text,p_note text,p_hired_staff_id uuid default null
) returns void language plpgsql security definer set search_path = '' as $fn$
declare v_actor uuid; v_branch uuid; v_requisition uuid; v_old text;
begin
 v_actor:=hr.require_permission('hr.recruitment.manage');
 select branch_id,requisition_id,stage into v_branch,v_requisition,v_old from hr.recruitment_candidates where id=p_id for update;
 if v_branch is null or not identity.can_manage_branch(v_branch) then raise exception 'candidate outside branch scope' using errcode='42501'; end if;
 if v_old is distinct from p_expected_stage then raise exception 'candidate stage changed; reload before retry' using errcode='40001'; end if;
 if p_next_stage not in ('screening','interview','offer','hired','rejected','withdrawn') then raise exception 'invalid candidate stage' using errcode='22023'; end if;
 if v_old in ('hired','rejected','withdrawn') then raise exception 'closed candidate cannot move' using errcode='23514'; end if;
 if not (
   (v_old='applied' and p_next_stage in ('screening','rejected','withdrawn')) or
   (v_old='screening' and p_next_stage in ('interview','rejected','withdrawn')) or
   (v_old='interview' and p_next_stage in ('offer','rejected','withdrawn')) or
   (v_old='offer' and p_next_stage in ('hired','rejected','withdrawn'))
 ) then raise exception 'candidate stage transition is not allowed' using errcode='23514'; end if;
 if p_next_stage='hired' then
  perform hr.assert_staff_access(p_hired_staff_id);
  if not exists(select 1 from identity.staff_roles sr join core.branches b on b.id=sr.branch_id
   where sr.staff_id=p_hired_staff_id and b.id=v_branch and b.is_active and identity.can_manage_branch(b.id)) then
   raise exception 'employee is not assigned to candidate branch' using errcode='42501';
  end if;
 end if;
 update hr.recruitment_candidates set stage=p_next_stage,hired_staff_id=case when p_next_stage='hired' then p_hired_staff_id else hired_staff_id end,updated_at=now()
 where id=p_id;
 insert into hr.recruitment_candidate_events(candidate_id,branch_id,prior_stage,next_stage,note,actor_id)
 values(p_id,v_branch,v_old,p_next_stage,coalesce(btrim(p_note),''),v_actor);
 perform identity.audit('hr.candidate.stage','hr.recruitment_candidates',p_id,jsonb_build_object('stage',v_old),jsonb_build_object('stage',p_next_stage),v_branch);
end;
$fn$;

create or replace function public.admin_hr_save_onboarding_task(
 p_id uuid,p_staff_id uuid,p_branch_id uuid,p_title text,p_category text,p_due_on date,p_status text,p_assigned_to uuid,p_note text
) returns uuid language plpgsql security definer set search_path = '' as $fn$
declare v_actor uuid; v_branch uuid; v_id uuid; v_old text;
begin
 v_actor:=hr.require_permission('hr.onboarding.manage');
 perform hr.assert_staff_access(p_staff_id);
 if not identity.can_manage_branch(p_branch_id) or not exists(
  select 1 from identity.staff_roles sr join core.branches b on b.id=sr.branch_id
  where sr.staff_id=p_staff_id and sr.branch_id=p_branch_id and b.is_active
 ) then raise exception 'employee outside branch scope' using errcode='42501'; end if;
 v_branch:=p_branch_id;
 if p_assigned_to is not null then
  perform hr.assert_staff_access(p_assigned_to);
  if not exists(select 1 from identity.staff_roles sr join core.branches b on b.id=sr.branch_id
    where sr.staff_id=p_assigned_to and sr.branch_id=v_branch and b.is_active) then
   raise exception 'task assignee is outside branch scope' using errcode='42501';
  end if;
 end if;
 if p_id is null then
  insert into hr.onboarding_tasks(staff_id,branch_id,title,category,due_on,status,assigned_to,note,created_by,
    completed_by,completed_at)
  values(p_staff_id,v_branch,btrim(p_title),p_category,p_due_on,p_status,p_assigned_to,coalesce(p_note,''),v_actor,
    case when p_status='completed' then v_actor end,case when p_status='completed' then now() end)
  returning id into v_id;
  perform identity.audit('hr.onboarding.create','hr.onboarding_tasks',v_id,null,jsonb_build_object('status',p_status),v_branch);
  return v_id;
 end if;
 select status into v_old from hr.onboarding_tasks where id=p_id and staff_id=p_staff_id and branch_id=v_branch for update;
 if v_old is null then raise exception 'onboarding task outside branch scope' using errcode='42501'; end if;
 update hr.onboarding_tasks set title=btrim(p_title),category=p_category,due_on=p_due_on,status=p_status,assigned_to=p_assigned_to,note=coalesce(p_note,''),
  completed_by=case when p_status='completed' then coalesce(completed_by,v_actor) else null end,
  completed_at=case when p_status='completed' then coalesce(completed_at,now()) else null end,updated_at=now()
 where id=p_id;
 perform identity.audit('hr.onboarding.update','hr.onboarding_tasks',p_id,jsonb_build_object('status',v_old),jsonb_build_object('status',p_status),v_branch);
 return p_id;
end;
$fn$;

revoke all on function public.admin_hr_people_workspace(uuid) from public,anon;
revoke all on function public.admin_hr_save_requisition(uuid,uuid,text,text,text,integer,date,text) from public,anon;
revoke all on function public.admin_hr_set_requisition_status(uuid,text) from public,anon;
revoke all on function public.admin_hr_add_candidate(uuid,text,text,text,text) from public,anon;
revoke all on function public.admin_hr_move_candidate(uuid,text,text,text,uuid) from public,anon;
revoke all on function public.admin_hr_save_onboarding_task(uuid,uuid,uuid,text,text,date,text,uuid,text) from public,anon;
grant execute on function public.admin_hr_people_workspace(uuid) to authenticated;
grant execute on function public.admin_hr_save_requisition(uuid,uuid,text,text,text,integer,date,text) to authenticated;
grant execute on function public.admin_hr_set_requisition_status(uuid,text) to authenticated;
grant execute on function public.admin_hr_add_candidate(uuid,text,text,text,text) to authenticated;
grant execute on function public.admin_hr_move_candidate(uuid,text,text,text,uuid) to authenticated;
grant execute on function public.admin_hr_save_onboarding_task(uuid,uuid,uuid,text,text,date,text,uuid,text) to authenticated;

comment on table hr.recruitment_candidates is
 'Private candidate contact records; access only through permission and branch-scoped HR recruitment RPCs. Retention/legal basis must be configured before production use.';
comment on table hr.recruitment_candidate_events is
 'Append-only candidate stage history with branch-scoped actor audit.';
comment on table hr.onboarding_tasks is
 'Branch-scoped employee setup checklist with explicit owner, due date and completion actor.';

notify pgrst,'reload schema';
commit;
