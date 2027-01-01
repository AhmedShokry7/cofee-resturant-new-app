begin;

insert into identity.permissions(code,name_ar,name_en,description) values
 ('hr.housing.read','عرض سكن الموظفين','Read employee housing','View housing, rent and occupants within branch scope'),
 ('hr.housing.manage','إدارة سكن الموظفين','Manage employee housing','Manage housing and occupancy within branch scope')
on conflict (code) do nothing;
insert into identity.role_permissions(role_id,permission_id)
select r.id,p.id from identity.roles r
join identity.permissions p on p.code in ('hr.housing.read','hr.housing.manage')
where r.code='manager' on conflict do nothing;

create table if not exists hr.housing_sites (
 id uuid primary key default extensions.gen_random_uuid(),
 branch_id uuid not null references core.branches(id) on delete restrict,
 name text not null check (length(btrim(name)) between 1 and 120),
 address text not null default '',
 monthly_rent numeric(14,2) not null check (monthly_rent >= 0),
 rent_due_day integer not null check (rent_due_day between 1 and 28),
 lease_starts_on date not null,
 lease_ends_on date,
 capacity integer not null check (capacity > 0),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint housing_lease_dates check (lease_ends_on is null or lease_ends_on >= lease_starts_on)
);
create index if not exists housing_sites_branch_idx on hr.housing_sites(branch_id);

create table if not exists hr.housing_occupancies (
 id uuid primary key default extensions.gen_random_uuid(),
 site_id uuid not null references hr.housing_sites(id) on delete restrict,
 staff_id uuid not null references identity.staff_members(id) on delete restrict,
 starts_on date not null,
 ends_on date,
 created_at timestamptz not null default now(),
 created_by uuid references identity.staff_members(id),
 constraint housing_occupancy_dates check (ends_on is null or ends_on >= starts_on),
 unique (site_id,staff_id,starts_on)
);
create index if not exists housing_occupancies_staff_idx on hr.housing_occupancies(staff_id,starts_on);
revoke all on hr.housing_sites,hr.housing_occupancies from public,anon,authenticated;

create or replace function public.admin_hr_housing_staff()
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 perform hr.require_permission('hr.housing.manage');
 return coalesce((select jsonb_agg(jsonb_build_object(
   'staff_id',sm.id,'full_name',sm.full_name,'branch_id',sr.branch_id
 ) order by sm.full_name)
 from identity.staff_members sm
 join identity.staff_roles sr on sr.staff_id=sm.id
 join core.branches b on b.id=sr.branch_id
 where sm.status='active' and b.is_active
   and hr.can_access_staff(sm.id)
   and identity.can_manage_branch(b.id)), '[]'::jsonb);
end;
$fn$;

create or replace function public.admin_hr_housing_branches()
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 perform hr.require_permission('hr.housing.manage');
 return coalesce((select jsonb_agg(jsonb_build_object(
   'branch_id',b.id,'name_ar',b.name_ar,'name_en',b.name_en
 ) order by b.name_ar)
 from core.branches b where b.is_active and identity.can_manage_branch(b.id)), '[]'::jsonb);
end;
$fn$;

create or replace function public.admin_hr_housing_overview(p_as_of date default current_date)
returns jsonb language plpgsql stable security definer set search_path='' as $fn$
begin
 perform hr.require_permission('hr.housing.read');
 if p_as_of is null then raise exception 'date required' using errcode='22023'; end if;
 return coalesce((select jsonb_agg(jsonb_build_object(
   'id',s.id,'branch_id',s.branch_id,'name',s.name,'address',s.address,
   'monthly_rent',s.monthly_rent,'rent_due_day',s.rent_due_day,
   'lease_starts_on',s.lease_starts_on,'lease_ends_on',s.lease_ends_on,
   'capacity',s.capacity,'occupants',coalesce((select jsonb_agg(jsonb_build_object(
     'id',o.id,'staff_id',o.staff_id,'full_name',sm.full_name,
     'starts_on',o.starts_on,'ends_on',o.ends_on) order by sm.full_name)
     from hr.housing_occupancies o
     join identity.staff_members sm on sm.id=o.staff_id
     where o.site_id=s.id and o.starts_on<=p_as_of
       and (o.ends_on is null or o.ends_on>=p_as_of)
       and hr.can_access_staff(o.staff_id)), '[]'::jsonb)
 ) order by s.name)
 from hr.housing_sites s
 where identity.can_manage_branch(s.branch_id)
   and s.lease_starts_on<=p_as_of
   and (s.lease_ends_on is null or s.lease_ends_on>=p_as_of)), '[]'::jsonb);
end;
$fn$;

create or replace function public.admin_hr_save_housing_site(
 p_id uuid,p_branch_id uuid,p_name text,p_address text,p_monthly_rent numeric,
 p_rent_due_day integer,p_lease_starts_on date,p_lease_ends_on date,p_capacity integer
) returns uuid language plpgsql security definer set search_path='' as $fn$
declare v_actor uuid;v_id uuid;v_old_branch uuid;
begin
 v_actor:=hr.require_permission('hr.housing.manage');
 if not identity.can_manage_branch(p_branch_id) or not exists
   (select 1 from core.branches b where b.id=p_branch_id and b.is_active)
 then raise exception 'branch outside scope' using errcode='42501'; end if;
 if p_id is not null then
   select branch_id into v_old_branch from hr.housing_sites where id=p_id for update;
   if not found then raise exception 'housing site not found' using errcode='P0002'; end if;
   if not identity.can_manage_branch(v_old_branch) then
     raise exception 'housing site outside scope' using errcode='42501';
   end if;
   if v_old_branch <> p_branch_id and exists
     (select 1 from hr.housing_occupancies where site_id=p_id) then
     raise exception 'occupied housing cannot change branch' using errcode='23514';
   end if;
 end if;
 insert into hr.housing_sites(id,branch_id,name,address,monthly_rent,rent_due_day,
   lease_starts_on,lease_ends_on,capacity)
 values(coalesce(p_id,extensions.gen_random_uuid()),p_branch_id,btrim(p_name),
   btrim(coalesce(p_address,'')),p_monthly_rent,p_rent_due_day,p_lease_starts_on,
   p_lease_ends_on,p_capacity)
 on conflict(id) do update set branch_id=excluded.branch_id,name=excluded.name,
   address=excluded.address,monthly_rent=excluded.monthly_rent,
   rent_due_day=excluded.rent_due_day,lease_starts_on=excluded.lease_starts_on,
   lease_ends_on=excluded.lease_ends_on,capacity=excluded.capacity,updated_at=now()
 returning id into v_id;
 perform identity.audit('hr.housing.site.save','housing_site',v_id,null,
   jsonb_build_object('branch_id',p_branch_id,'monthly_rent',p_monthly_rent),p_branch_id);
 return v_id;
end;
$fn$;

create or replace function public.admin_hr_assign_housing(
 p_site_id uuid,p_staff_id uuid,p_starts_on date,p_ends_on date default null
) returns uuid language plpgsql security definer set search_path='' as $fn$
declare v_actor uuid;v_branch uuid;v_id uuid;v_capacity integer;v_count integer;
  v_lease_start date;v_lease_end date;
begin
 v_actor:=hr.require_permission('hr.housing.manage');
 perform hr.assert_staff_access(p_staff_id);
 select branch_id,capacity,lease_starts_on,lease_ends_on
   into v_branch,v_capacity,v_lease_start,v_lease_end
   from hr.housing_sites where id=p_site_id for update;
 if not found then raise exception 'housing site not found' using errcode='P0002'; end if;
 if not identity.can_manage_branch(v_branch) or not exists (
   select 1 from identity.staff_roles sr where sr.staff_id=p_staff_id and sr.branch_id=v_branch
 ) then raise exception 'employee or site outside branch scope' using errcode='42501'; end if;
 if p_ends_on is not null and p_ends_on<p_starts_on then
   raise exception 'invalid occupancy dates' using errcode='22023'; end if;
 if p_starts_on<v_lease_start or (v_lease_end is not null and
   (p_ends_on is null or p_ends_on>v_lease_end)) then
   raise exception 'occupancy outside lease dates' using errcode='23514'; end if;
 if exists (select 1 from hr.housing_occupancies o where o.staff_id=p_staff_id
   and daterange(o.starts_on,coalesce(o.ends_on,'infinity'::date),'[]')
       && daterange(p_starts_on,coalesce(p_ends_on,'infinity'::date),'[]'))
 then raise exception 'employee housing dates overlap' using errcode='23505'; end if;
 select count(*) into v_count from hr.housing_occupancies o where o.site_id=p_site_id
   and daterange(o.starts_on,coalesce(o.ends_on,'infinity'::date),'[]')
       && daterange(p_starts_on,coalesce(p_ends_on,'infinity'::date),'[]');
 if v_count>=v_capacity then raise exception 'housing site is at capacity' using errcode='23514'; end if;
 insert into hr.housing_occupancies(site_id,staff_id,starts_on,ends_on,created_by)
 values(p_site_id,p_staff_id,p_starts_on,p_ends_on,v_actor) returning id into v_id;
 perform identity.audit('hr.housing.assign','housing_occupancy',v_id,null,
   jsonb_build_object('staff_id',p_staff_id,'site_id',p_site_id),v_branch);
 return v_id;
end;
$fn$;

create or replace function public.admin_hr_end_housing_occupancy(
 p_id uuid,p_ends_on date
) returns void language plpgsql security definer set search_path='' as $fn$
declare v_site uuid;v_branch uuid;v_start date;
begin
 perform hr.require_permission('hr.housing.manage');
 select o.site_id,s.branch_id,o.starts_on into v_site,v_branch,v_start
 from hr.housing_occupancies o join hr.housing_sites s on s.id=o.site_id
 where o.id=p_id for update of o;
 if not found then raise exception 'occupancy not found' using errcode='P0002'; end if;
 if not identity.can_manage_branch(v_branch) then
   raise exception 'housing outside branch scope' using errcode='42501'; end if;
 if p_ends_on<v_start then raise exception 'end precedes start' using errcode='22023'; end if;
 update hr.housing_occupancies set ends_on=p_ends_on where id=p_id;
 perform identity.audit('hr.housing.end','housing_occupancy',p_id,null,
   jsonb_build_object('ends_on',p_ends_on),v_branch);
end;
$fn$;

revoke all on function public.admin_hr_housing_overview(date) from public,anon;
grant execute on function public.admin_hr_housing_overview(date) to authenticated;
revoke all on function public.admin_hr_housing_staff() from public,anon;
grant execute on function public.admin_hr_housing_staff() to authenticated;
revoke all on function public.admin_hr_housing_branches() from public,anon;
grant execute on function public.admin_hr_housing_branches() to authenticated;
revoke all on function public.admin_hr_save_housing_site(uuid,uuid,text,text,numeric,integer,date,date,integer) from public,anon;
grant execute on function public.admin_hr_save_housing_site(uuid,uuid,text,text,numeric,integer,date,date,integer) to authenticated;
revoke all on function public.admin_hr_assign_housing(uuid,uuid,date,date) from public,anon;
grant execute on function public.admin_hr_assign_housing(uuid,uuid,date,date) to authenticated;
revoke all on function public.admin_hr_end_housing_occupancy(uuid,date) from public,anon;
grant execute on function public.admin_hr_end_housing_occupancy(uuid,date) to authenticated;
notify pgrst,'reload schema';
commit;
