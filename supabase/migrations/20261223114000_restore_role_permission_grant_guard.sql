-- The marketing ACL update replaced 267's single-permission guard. Keep
-- installed owner-only and self-role checks, adding only the missing check.
do $migration$
declare
  v_function regprocedure := 'public.admin_set_role_permission(uuid,text,boolean)'::regprocedure;
  v_body text := replace(pg_get_functiondef(v_function), chr(13), '');
  v_anchor constant text := $anchor$  if p_granted then
    insert into identity.role_permissions (role_id, permission_id)$anchor$;
  v_guard constant text := $guard$  if p_granted and not v_caller_is_owner
     and identity.has_permission(p_permission_code) is not true then
    raise exception 'cannot grant a permission you do not hold: %', p_permission_code
      using errcode = '42501';
  end if;

$guard$;
begin
  if position('owner-only permission:' in v_body) = 0
     or position('cannot modify a role you hold' in v_body) = 0
     or position('identity.has_permission(''admin.role.write'')' in v_body) = 0
     or position('marketing.consent.write' in v_body) = 0 then
    raise exception 'Role permission authorization contract differs from the reviewed definition';
  end if;

  if position('cannot grant a permission you do not hold:' in v_body) = 0 then
    if array_length(string_to_array(v_body, v_anchor), 1) is distinct from 2 then
      raise exception 'Role permission write path differs from the reviewed definition';
    end if;
    execute replace(v_body, v_anchor, v_guard || v_anchor);
  end if;
end;
$migration$;

revoke all on function public.admin_set_role_permission(uuid, text, boolean) from public, anon;
grant execute on function public.admin_set_role_permission(uuid, text, boolean) to authenticated;
