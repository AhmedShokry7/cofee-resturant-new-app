-- Forward-only release for the owner-authorized AI assistant implementation.

begin;

create table if not exists _ops.admin_assistant_banner_state_previews (
  id uuid primary key default extensions.gen_random_uuid(),
  actor_user_id uuid not null,
  auth_session_id uuid not null,
  banner_id uuid not null references marketing.banners(id) on delete cascade,
  target_is_published boolean not null,
  expected_state jsonb not null,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '5 minutes'),
  consumed_at timestamptz,
  result jsonb
);
create index if not exists ix_admin_assistant_banner_state_actor_expiry
  on _ops.admin_assistant_banner_state_previews (actor_user_id, expires_at);
alter table _ops.admin_assistant_banner_state_previews enable row level security;
revoke all on table _ops.admin_assistant_banner_state_previews from public, anon, authenticated;

create or replace function public.admin_assistant_prepare_banner_state(
  p_banner_id uuid,
  p_is_published boolean
) returns jsonb
language plpgsql security definer set search_path = ''
as $fn$
declare
  v_banner marketing.banners%rowtype;
  v_preview_id uuid;
begin
  if not identity.is_staff() or not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  if nullif(auth.jwt()->>'session_id', '') is null then
    raise exception 'an authenticated session is required for confirmation' using errcode = '42501';
  end if;
  if p_banner_id is null or p_is_published is null then
    raise exception 'banner and publication state are required' using errcode = '22023';
  end if;
  select * into v_banner from marketing.banners b where b.id = p_banner_id;
  if not found then raise exception 'banner not found' using errcode = '22023'; end if;
  if v_banner.is_published = p_is_published then
    raise exception 'banner is already in the requested publication state' using errcode = '22023';
  end if;
  insert into _ops.admin_assistant_banner_state_previews
    (actor_user_id, auth_session_id, banner_id, target_is_published, expected_state)
  values (auth.uid(), (auth.jwt()->>'session_id')::uuid, p_banner_id,
    p_is_published, to_jsonb(v_banner))
  returning id into v_preview_id;
  return jsonb_build_object(
    'preview_id', v_preview_id,
    'expires_at', now() + interval '5 minutes',
    'banner_id', v_banner.id,
    'title_ar', v_banner.title_ar,
    'title_en', v_banner.title_en,
    'before_is_published', v_banner.is_published,
    'is_published', p_is_published
  );
end;
$fn$;

create or replace function public.admin_assistant_execute_banner_state(p_preview_id uuid)
returns jsonb
language plpgsql security definer set search_path = ''
as $fn$
declare
  v_preview _ops.admin_assistant_banner_state_previews%rowtype;
  v_current marketing.banners%rowtype;
  v_saved marketing.banners%rowtype;
  v_result jsonb;
begin
  select * into v_preview from _ops.admin_assistant_banner_state_previews p
  where p.id = p_preview_id for update;
  if not found or v_preview.actor_user_id <> auth.uid()
     or v_preview.auth_session_id is distinct from nullif(auth.jwt()->>'session_id', '')::uuid then
    raise exception 'banner preview not found for this session' using errcode = '42501';
  end if;
  if not identity.is_staff() or not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  if v_preview.consumed_at is not null then return v_preview.result; end if;
  if v_preview.expires_at <= now() then raise exception 'banner preview expired' using errcode = '40001'; end if;

  select * into v_current from marketing.banners b where b.id = v_preview.banner_id for update;
  if not found or to_jsonb(v_current) is distinct from v_preview.expected_state then
    raise exception 'banner changed since preview' using errcode = '40001';
  end if;
  update marketing.banners b
    set is_published = v_preview.target_is_published
    where b.id = v_preview.banner_id
    returning * into v_saved;
  if v_saved.id is null or v_saved.is_published is distinct from v_preview.target_is_published then
    raise exception 'banner publication state persistence verification failed' using errcode = '40001';
  end if;
  perform identity.audit(
    'marketing.banner.published', 'banner', v_saved.id,
    jsonb_build_object('is_published', v_current.is_published),
    jsonb_build_object('is_published', v_saved.is_published)
  );
  v_result := jsonb_build_object(
    'ok', true,
    'verified', true,
    'banner_id', v_saved.id,
    'title_ar', v_saved.title_ar,
    'title_en', v_saved.title_en,
    'is_published', v_saved.is_published
  );
  update _ops.admin_assistant_banner_state_previews
    set consumed_at = now(), result = v_result where id = v_preview.id;
  return v_result;
end;
$fn$;

create or replace function public.admin_assistant_cancel_banner_state(p_preview_id uuid)
returns boolean
language plpgsql security definer set search_path = ''
as $fn$
declare v_deleted integer;
begin
  if not identity.is_staff() or not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  delete from _ops.admin_assistant_banner_state_previews p
  where p.id = p_preview_id
    and p.actor_user_id = auth.uid()
    and p.auth_session_id = nullif(auth.jwt()->>'session_id', '')::uuid
    and p.consumed_at is null;
  get diagnostics v_deleted = row_count;
  return v_deleted = 1;
end;
$fn$;

revoke all on function public.admin_assistant_prepare_banner_state(uuid, boolean) from public, anon;
revoke all on function public.admin_assistant_execute_banner_state(uuid) from public, anon;
revoke all on function public.admin_assistant_cancel_banner_state(uuid) from public, anon;
grant execute on function public.admin_assistant_prepare_banner_state(uuid, boolean) to authenticated;
grant execute on function public.admin_assistant_execute_banner_state(uuid) to authenticated;
grant execute on function public.admin_assistant_cancel_banner_state(uuid) to authenticated;

notify pgrst, 'reload schema';
commit;
