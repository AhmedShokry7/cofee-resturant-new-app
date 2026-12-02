-- Forward-only release for the owner-authorized AI assistant implementation.

-- Confirmation-gated category activation state using the existing category
-- setter while binding the reviewed state to actor, session, expiry, and row.
create table if not exists _ops.admin_assistant_category_state_previews (
  id uuid primary key default extensions.gen_random_uuid(),
  actor_user_id uuid not null,
  auth_session_id uuid,
  category_id uuid not null references catalog.categories(id) on delete cascade,
  target_is_active boolean not null,
  expected_state jsonb not null,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '5 minutes'),
  consumed_at timestamptz,
  result jsonb
);
create index if not exists ix_admin_assistant_category_state_actor_expiry
  on _ops.admin_assistant_category_state_previews (actor_user_id, expires_at);
alter table _ops.admin_assistant_category_state_previews enable row level security;
revoke all on table _ops.admin_assistant_category_state_previews from public, anon, authenticated;

create or replace function public.admin_assistant_prepare_category_state(
  p_category_id uuid,
  p_is_active boolean
) returns jsonb
language plpgsql security definer set search_path = ''
as $fn$
declare
  v_category record;
  v_preview_id uuid;
  v_expected jsonb;
begin
  if not identity.is_staff() or not identity.has_permission('catalog.category.write') then
    raise exception 'missing permission: catalog.category.write' using errcode = '42501';
  end if;
  if nullif(auth.jwt()->>'session_id', '') is null then
    raise exception 'an authenticated session is required for confirmation' using errcode = '42501';
  end if;
  if p_category_id is null or p_is_active is null then
    raise exception 'category and active state are required' using errcode = '22023';
  end if;
  select c.id, c.name_ar, c.name_en, c.is_active, to_jsonb(c) as expected_state into v_category
    from catalog.categories c where c.id = p_category_id;
  if not found then raise exception 'category not found' using errcode = '22023'; end if;
  if v_category.is_active = p_is_active then
    raise exception 'category is already in the requested state' using errcode = '22023';
  end if;
  v_expected := v_category.expected_state;
  insert into _ops.admin_assistant_category_state_previews
    (actor_user_id, auth_session_id, category_id, target_is_active, expected_state)
  values (auth.uid(), nullif(auth.jwt()->>'session_id', '')::uuid,
          p_category_id, p_is_active, v_expected)
  returning id into v_preview_id;
  return jsonb_build_object(
    'preview_id', v_preview_id,
    'expires_at', now() + interval '5 minutes',
    'category_id', v_category.id,
    'name_ar', v_category.name_ar,
    'name_en', v_category.name_en,
    'before_is_active', v_expected->'is_active',
    'is_active', p_is_active
  );
end;
$fn$;

create or replace function public.admin_assistant_execute_category_state(p_preview_id uuid)
returns jsonb language plpgsql security definer set search_path = ''
as $fn$
declare
  v_preview _ops.admin_assistant_category_state_previews%rowtype;
  v_current catalog.categories%rowtype;
  v_saved catalog.categories%rowtype;
  v_result jsonb;
begin
  if not identity.is_staff() or not identity.has_permission('catalog.category.write') then
    raise exception 'missing permission: catalog.category.write' using errcode = '42501';
  end if;
  select * into v_preview from _ops.admin_assistant_category_state_previews p
   where p.id = p_preview_id and p.actor_user_id = auth.uid() for update;
  if not found then raise exception 'category state preview not found' using errcode = '42501'; end if;
  if v_preview.auth_session_id is distinct from nullif(auth.jwt()->>'session_id', '')::uuid then
    raise exception 'category preview belongs to another session' using errcode = '42501';
  end if;
  if v_preview.consumed_at is not null then
    return coalesce(v_preview.result, jsonb_build_object('ok', true, 'replayed', true));
  end if;
  if v_preview.expires_at <= now() then raise exception 'category preview expired' using errcode = '40001'; end if;
  select * into v_current from catalog.categories c
   where c.id = v_preview.category_id for update;
  if not found or to_jsonb(v_current) is distinct from v_preview.expected_state then
    raise exception 'category changed since preview' using errcode = '40001';
  end if;
  perform public.admin_set_category_active(v_preview.category_id, v_preview.target_is_active);
  select * into v_saved from catalog.categories c where c.id = v_preview.category_id;
  if v_saved.id is null or v_saved.is_active is distinct from v_preview.target_is_active then
    raise exception 'category state persistence verification failed' using errcode = '40001';
  end if;
  perform identity.audit(
    'catalog.category.active', 'category', v_saved.id,
    to_jsonb(v_current), to_jsonb(v_saved)
  );
  v_result := jsonb_build_object('ok', true, 'verified', true,
    'category_id', v_saved.id, 'is_active', v_saved.is_active);
  update _ops.admin_assistant_category_state_previews
     set consumed_at = now(), result = v_result where id = v_preview.id;
  return v_result;
end;
$fn$;

create or replace function public.admin_assistant_cancel_category_state(p_preview_id uuid)
returns boolean language plpgsql security definer set search_path = '' as $fn$
declare v_deleted integer;
begin
  if not identity.is_staff() or not identity.has_permission('catalog.category.write') then
    raise exception 'missing permission: catalog.category.write' using errcode = '42501';
  end if;
  delete from _ops.admin_assistant_category_state_previews p
   where p.id = p_preview_id and p.actor_user_id = auth.uid()
     and p.auth_session_id is not distinct from nullif(auth.jwt()->>'session_id', '')::uuid
     and p.consumed_at is null;
  get diagnostics v_deleted = row_count;
  return v_deleted = 1;
end;
$fn$;

revoke all on function public.admin_assistant_prepare_category_state(uuid, boolean) from public, anon;
revoke all on function public.admin_assistant_execute_category_state(uuid) from public, anon;
revoke all on function public.admin_assistant_cancel_category_state(uuid) from public, anon;
grant execute on function public.admin_assistant_prepare_category_state(uuid, boolean) to authenticated;
grant execute on function public.admin_assistant_execute_category_state(uuid) to authenticated;
grant execute on function public.admin_assistant_cancel_category_state(uuid) to authenticated;
comment on function public.admin_assistant_execute_category_state(uuid) is
  'Changes and verifies one category active state after actor/session-bound confirmation.';
notify pgrst, 'reload schema';
