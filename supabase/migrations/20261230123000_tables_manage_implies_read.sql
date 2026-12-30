-- A staff member who can manage tables must also be able to read the dining
-- overview. The Admin app already allows `tables.manage` users into the
-- tables and event requests pages, while admin_dining_overview checks
-- `tables.read` before returning the data those pages need.
create or replace function identity.has_permission(p_code text)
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
        or exists (
          select 1
          from identity.role_permissions rp
          join identity.permissions p on p.id = rp.permission_id
          where rp.role_id = r.id
            and (
              p.code = p_code
              or (p_code = 'tables.read' and p.code = 'tables.manage')
            )
        )
      )
  );
$fn$;

comment on function identity.has_permission(text) is
  'Checks active staff permissions; tables.manage also grants tables.read.';

notify pgrst, 'reload schema';
