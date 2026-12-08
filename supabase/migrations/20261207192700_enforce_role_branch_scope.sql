-- Only owners and global managers may carry an all-branch assignment.
-- Branch-scoped authorization helpers are shared across RLS and RPCs, so
-- treating an unscoped cashier/staff/custom role as global bypasses branch
-- isolation throughout the Admin surface.

create or replace function identity.can_manage_branch(p_branch_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select exists (
    select 1
      from identity.staff_members sm
      join identity.staff_roles sr on sr.staff_id = sm.id
      join identity.roles r on r.id = sr.role_id
     where sm.user_id = auth.uid()
       and sm.status = 'active'
       and (
         r.code = 'owner'
         or sr.branch_id = p_branch_id
         or (r.code = 'manager' and sr.branch_id is null)
       )
  );
$fn$;

create or replace function identity.manages_all_branches()
returns boolean
language sql
stable
security definer
set search_path = ''
as $fn$
  select exists (
    select 1
      from identity.staff_members sm
      join identity.staff_roles sr on sr.staff_id = sm.id
      join identity.roles r on r.id = sr.role_id
     where sm.user_id = auth.uid()
       and sm.status = 'active'
       and (r.code = 'owner' or (r.code = 'manager' and sr.branch_id is null))
  );
$fn$;

create or replace function identity.require_branch_for_non_global_role()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_role_code text;
begin
  select r.code into v_role_code
    from identity.roles r
   where r.id = new.role_id;

  if new.branch_id is null and v_role_code not in ('owner', 'manager') then
    raise exception 'only owners and global managers may have an all-branch assignment'
      using errcode = '23514';
  end if;

  return new;
end;
$fn$;

revoke all on function identity.require_branch_for_non_global_role()
  from public, anon, authenticated;

drop trigger if exists tr_branch_manager_requires_branch on identity.staff_roles;
drop trigger if exists tr_non_global_role_requires_branch on identity.staff_roles;
create trigger tr_non_global_role_requires_branch
  before insert or update of role_id, branch_id on identity.staff_roles
  for each row execute function identity.require_branch_for_non_global_role();

revoke all on function identity.can_manage_branch(uuid) from public, anon;
grant execute on function identity.can_manage_branch(uuid) to authenticated;
revoke all on function identity.manages_all_branches() from public, anon;
grant execute on function identity.manages_all_branches() to authenticated;
