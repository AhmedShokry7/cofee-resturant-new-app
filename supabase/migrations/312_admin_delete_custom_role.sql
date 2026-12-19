-- Allow authorized staff to delete unused custom roles.
-- System roles are immutable, and assigned roles must be reassigned first.
begin;

create or replace function public.admin_delete_role(p_role_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_role identity.roles%rowtype;
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('admin.role.write') then
    raise exception 'missing permission: admin.role.write' using errcode = '42501';
  end if;

  select * into v_role
    from identity.roles
   where id = p_role_id
   for update;
  if not found then
    raise exception 'role not found' using errcode = 'P0002';
  end if;
  if v_role.is_system or v_role.code = 'owner' then
    raise exception 'system role cannot be deleted' using errcode = '42501';
  end if;
  if exists (
    select 1 from identity.staff_roles sr where sr.role_id = p_role_id
  ) then
    raise exception 'role is assigned to staff members' using errcode = '23503';
  end if;

  perform identity.audit(
    'role.delete', 'role', p_role_id, to_jsonb(v_role), null
  );

  delete from identity.roles where id = p_role_id;
end;
$fn$;

revoke all on function public.admin_delete_role(uuid) from public, anon;
grant execute on function public.admin_delete_role(uuid) to authenticated;

notify pgrst, 'reload schema';
commit;
