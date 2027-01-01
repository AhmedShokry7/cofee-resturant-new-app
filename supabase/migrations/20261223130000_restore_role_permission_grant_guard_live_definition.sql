-- Repair the observed legacy Production body of the single-permission RPC.
-- A clean local replay may already have applied the immediately preceding
-- guard migration, so accept either the inspected legacy form or its complete
-- guarded form before installing the canonical definition below.
do $preflight$
declare
  v_source text := pg_get_functiondef(
    'public.admin_set_role_permission(uuid,text,boolean)'::regprocedure
  );
  v_guard_present boolean := position(
    'cannot grant a permission you do not hold:' in v_source
  ) > 0;
  v_guard_complete boolean :=
    position('owner-only permission:' in v_source) > 0
    and position('cannot modify a role you hold' in v_source) > 0
    and position('identity.has_permission(''admin.role.write'')' in v_source) > 0
    and position('identity.has_permission(p_permission_code)' in v_source) > 0;
begin
  if position('missing permission: admin.role.write' in v_source) = 0
     or position('owner role permissions are implicit and cannot be changed' in v_source) = 0
     or position('insert into identity.role_permissions' in v_source) = 0
     or (v_guard_present and not v_guard_complete) then
    raise exception 'admin_set_role_permission no longer matches the inspected legacy definition';
  end if;
end;
$preflight$;

create or replace function public.admin_set_role_permission(
  p_role_id uuid,
  p_permission_code text,
  p_granted boolean
)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_role_code text;
  v_perm_id uuid;
  v_caller_is_owner boolean := false;
  v_caller_holds_target boolean := false;
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('admin.role.write') then
    raise exception 'missing permission: admin.role.write' using errcode = '42501';
  end if;

  select code into v_role_code from identity.roles where id = p_role_id;
  if v_role_code is null then
    raise exception 'role not found' using errcode = 'P0002';
  end if;
  if v_role_code = 'owner' then
    raise exception 'owner role permissions are implicit and cannot be changed'
      using errcode = '42501';
  end if;
  if p_granted is null then
    raise exception 'granted flag is required' using errcode = '22023';
  end if;

  select id into v_perm_id from identity.permissions where code = p_permission_code;
  if v_perm_id is null then
    raise exception 'unknown permission %', p_permission_code using errcode = '22023';
  end if;

  select exists (
    select 1
      from identity.staff_members sm
      join identity.staff_roles sr on sr.staff_id = sm.id
      join identity.roles r on r.id = sr.role_id
     where sm.user_id = auth.uid()
       and sm.status = 'active'
       and r.code = 'owner'
  ) into v_caller_is_owner;

  select exists (
    select 1
      from identity.staff_members sm
      join identity.staff_roles sr on sr.staff_id = sm.id
     where sm.user_id = auth.uid()
       and sm.status = 'active'
       and sr.role_id = p_role_id
  ) into v_caller_holds_target;

  if p_permission_code in ('marketing.consent.write', 'admin.role.write')
     and not v_caller_is_owner then
    raise exception 'owner-only permission: %', p_permission_code using errcode = '42501';
  end if;

  if v_caller_holds_target and not v_caller_is_owner then
    raise exception 'cannot modify a role you hold' using errcode = '42501';
  end if;

  if p_granted and not v_caller_is_owner
     and not identity.has_permission(p_permission_code) then
    raise exception 'cannot grant a permission you do not hold: %', p_permission_code
      using errcode = '42501';
  end if;

  if p_granted then
    insert into identity.role_permissions (role_id, permission_id)
    values (p_role_id, v_perm_id)
    on conflict do nothing;
  else
    delete from identity.role_permissions
     where role_id = p_role_id and permission_id = v_perm_id;
  end if;
end;
$fn$;

revoke all on function public.admin_set_role_permission(uuid, text, boolean)
  from public, anon;
grant execute on function public.admin_set_role_permission(uuid, text, boolean)
  to authenticated;
