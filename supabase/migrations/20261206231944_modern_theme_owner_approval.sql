-- Modern remains draft/preview-only until an active owner records explicit
-- approval. This is a publish-time guard: draft validation and preview stay
-- available to ordinary design editors.

create or replace function core.enforce_modern_theme_owner_approval()
returns trigger
language plpgsql
security invoker
set search_path = ''
as $fn$
declare
  v_approval jsonb;
begin
  if new.document #>> '{theme,preset}' is distinct from 'modern' then
    return new;
  end if;

  -- The published setting may not exist on first publish, so a row lock alone
  -- cannot serialize the first Modern publish against approval revocation.
  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('core.app_design_modern_approval', 0)
  );

  select s.value
    into v_approval
    from core.app_settings s
   where s.key = 'app_design_modern_approval'
   for share;

  if not found
     or (v_approval -> 'approved') is distinct from 'true'::jsonb
     or nullif(btrim(v_approval ->> 'approved_by'), '') is null
     or nullif(btrim(v_approval ->> 'approval_note'), '') is null then
    raise exception 'modern_theme_owner_approval_required'
      using errcode = '42501';
  end if;

  return new;
end;
$fn$;

revoke all on function core.enforce_modern_theme_owner_approval()
  from public, anon, authenticated;

-- app_settings has a broad settings.write policy for ordinary configuration.
-- Publication and its approval record must only be changed through the
-- audited definer RPCs; otherwise a staff client could bypass the version
-- trigger by writing app_design_published directly.
drop policy if exists app_design_protected_insert on core.app_settings;
create policy app_design_protected_insert on core.app_settings
  as restrictive for insert to authenticated
  with check (key not in (
    'app_design_published',
    'app_design_modern_approval'
  ));

drop policy if exists app_design_protected_update on core.app_settings;
create policy app_design_protected_update on core.app_settings
  as restrictive for update to authenticated
  using (key not in (
    'app_design_published',
    'app_design_modern_approval'
  ))
  with check (key not in (
    'app_design_published',
    'app_design_modern_approval'
  ));

drop policy if exists app_design_protected_delete on core.app_settings;
create policy app_design_protected_delete on core.app_settings
  as restrictive for delete to authenticated
  using (key not in (
    'app_design_published',
    'app_design_modern_approval'
  ));

drop trigger if exists trg_app_design_modern_owner_approval
  on core.app_design_versions;
create trigger trg_app_design_modern_owner_approval
  before insert or update of document on core.app_design_versions
  for each row
  execute function core.enforce_modern_theme_owner_approval();

create or replace function public.admin_set_modern_theme_approval(
  p_approved boolean,
  p_approval_note text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_is_owner boolean := false;
  v_note text := nullif(btrim(coalesce(p_approval_note, '')), '');
  v_before jsonb;
  v_after jsonb;
  v_published jsonb;
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;

  select exists (
    select 1
      from identity.staff_members sm
      join identity.staff_roles sr on sr.staff_id = sm.id
      join identity.roles r on r.id = sr.role_id
     where sm.user_id = auth.uid()
       and sm.status = 'active'
       and r.code = 'owner'
  ) into v_is_owner;

  if not v_is_owner then
    raise exception 'owner role required for Modern theme approval'
      using errcode = '42501';
  end if;
  if p_approved is null then
    raise exception 'approval state is required' using errcode = '22023';
  end if;
  if v_note is null then
    raise exception 'explicit owner approval note is required'
      using errcode = '22023';
  end if;
  if char_length(v_note) > 500 then
    raise exception 'approval note exceeds 500 characters'
      using errcode = '22023';
  end if;

  -- Match admin_publish_app_design_pages lock order: publication first,
  -- approval second. This avoids deadlocks and makes revocation observe an
  -- in-flight publish before it changes the approval state.
  select s.value
    into v_published
    from core.app_settings s
   where s.key = 'app_design_published'
   for update;

  perform pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended('core.app_design_modern_approval', 0)
  );

  -- Re-read after serialization. This catches the case where the setting row
  -- was absent during the initial SELECT and created by the concurrent first
  -- publish while this RPC waited for the advisory lock.
  select s.value
    into v_published
    from core.app_settings s
   where s.key = 'app_design_published'
   for update;

  if not p_approved
     and v_published #>> '{theme,preset}' = 'modern' then
    raise exception 'modern_theme_must_be_rolled_back_before_revoking_approval'
      using errcode = '55000';
  end if;

  select s.value
    into v_before
    from core.app_settings s
   where s.key = 'app_design_modern_approval'
   for update;

  v_after := jsonb_build_object(
    'approved', p_approved,
    'approved_by', auth.uid(),
    'approved_at', now(),
    'approval_note', v_note
  );

  insert into core.app_settings (
    key, value, value_type, is_public, description, updated_at, updated_by
  )
  values (
    'app_design_modern_approval',
    v_after,
    'json',
    false,
    'Owner approval gate for publishing the Modern customer theme.',
    now(),
    auth.uid()
  )
  on conflict (key) do update
    set value = excluded.value,
        value_type = excluded.value_type,
        is_public = false,
        description = excluded.description,
        updated_at = excluded.updated_at,
        updated_by = excluded.updated_by;

  perform identity.audit(
    'core.app_design.modern_approval',
    'app_design_theme_approval',
    null,
    v_before,
    v_after,
    null
  );

  return jsonb_build_object(
    'approved', p_approved,
    'approved_by', auth.uid(),
    'approved_at', v_after -> 'approved_at'
  );
end;
$fn$;

revoke all on function public.admin_set_modern_theme_approval(boolean, text)
  from public, anon;
grant execute on function public.admin_set_modern_theme_approval(boolean, text)
  to authenticated;

comment on function public.admin_set_modern_theme_approval(boolean, text) is
  'Record or revoke explicit Modern customer theme approval; only an active owner may call it. Approval note is required and audited.';

notify pgrst, 'reload schema';
