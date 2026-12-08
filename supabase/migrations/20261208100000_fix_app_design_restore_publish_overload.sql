-- Restore must call the current named publish overload explicitly. Since 253,
-- the legacy two-argument RPC and the three-argument RPC with a default note
-- make the old positional two-argument call ambiguous.
begin;

create or replace function public.admin_restore_app_design_version(
  p_version_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_document jsonb;
  v_number integer;
  v_name text;
  v_note text;
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  if not identity.has_permission('design.publish') then
    raise exception 'missing permission: design.publish' using errcode = '42501';
  end if;
  if p_version_id is null then
    raise exception 'version id required' using errcode = '22023';
  end if;

  select v.document, v.version_number
    into v_document, v_number
    from core.app_design_versions v
   where v.id = p_version_id;
  if v_document is null then
    raise exception 'design version not found' using errcode = 'P0002';
  end if;

  if core.app_design_is_valid(v_document) is not null then
    raise exception 'stored version is no longer publishable' using errcode = '22023';
  end if;

  v_name := 'Restored version ' || v_number::text;
  v_note := 'restored from version ' || v_number::text;
  return public.admin_publish_app_design(v_document, v_name, v_note);
end;
$fn$;

comment on function public.admin_restore_app_design_version(uuid) is
  'Republish a stored app design through the named publish overload, appending a new version without rewriting history.';

notify pgrst, 'reload schema';
commit;
