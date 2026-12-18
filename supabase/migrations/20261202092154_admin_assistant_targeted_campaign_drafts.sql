-- Forward-only release for the owner-authorized AI assistant implementation.

begin;

create table if not exists _ops.admin_assistant_targeted_campaign_draft_previews (
  id uuid primary key default extensions.gen_random_uuid(),
  actor_user_id uuid not null,
  auth_session_id uuid not null,
  payload jsonb not null,
  segment_id uuid not null references marketing.campaign_segments(id) on delete restrict,
  expected_segment_state jsonb not null,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '5 minutes'),
  consumed_at timestamptz,
  result jsonb
);
create index if not exists ix_admin_assistant_targeted_campaign_actor_expiry
  on _ops.admin_assistant_targeted_campaign_draft_previews (actor_user_id, expires_at);
alter table _ops.admin_assistant_targeted_campaign_draft_previews enable row level security;
revoke all on table _ops.admin_assistant_targeted_campaign_draft_previews from public, anon, authenticated;

create or replace function public.admin_assistant_prepare_targeted_campaign_draft(
  p_campaign jsonb,
  p_segment_id uuid
) returns jsonb
language plpgsql security definer set search_path = ''
as $fn$
declare
  v_id uuid;
  v_payload jsonb;
  v_segment marketing.campaign_segments%rowtype;
  v_channel text;
  v_purpose text;
begin
  if not identity.is_staff()
     or not identity.has_permission('marketing.create')
     or not identity.has_permission('marketing.audience.read') then
    raise exception 'missing campaign or audience permission' using errcode = '42501';
  end if;
  if nullif(auth.jwt()->>'session_id', '') is null then
    raise exception 'an authenticated session is required for confirmation' using errcode = '42501';
  end if;
  if p_campaign is null or jsonb_typeof(p_campaign) <> 'object'
     or exists (
       select 1 from jsonb_object_keys(p_campaign) as keys(key)
       where key not in ('name','channel','purpose','title_ar','title_en','body_ar','body_en')
     ) then
    raise exception 'invalid targeted campaign draft payload' using errcode = '22023';
  end if;
  if p_segment_id is null then
    raise exception 'an exact audience segment is required' using errcode = '22023';
  end if;

  v_channel := lower(btrim(coalesce(p_campaign->>'channel', '')));
  v_purpose := lower(btrim(coalesce(p_campaign->>'purpose', '')));
  if char_length(btrim(coalesce(p_campaign->>'name', ''))) not between 1 and 120
     or v_channel not in ('push','email','sms','whatsapp')
     or v_purpose not in ('promotions','offers','loyalty_marketing')
     or char_length(btrim(coalesce(p_campaign->>'title_ar', ''))) not between 1 and 120
     or char_length(btrim(coalesce(p_campaign->>'title_en', ''))) not between 1 and 120
     or char_length(btrim(coalesce(p_campaign->>'body_ar', ''))) not between 1 and 2000
     or char_length(btrim(coalesce(p_campaign->>'body_en', ''))) not between 1 and 2000 then
    raise exception 'targeted campaign draft fields are invalid or incomplete' using errcode = '22023';
  end if;

  select * into v_segment from marketing.campaign_segments s
   where s.id = p_segment_id and s.archived_at is null for key share;
  if not found then raise exception 'active audience segment not found' using errcode = '22023'; end if;

  v_payload := jsonb_build_object(
    'name', btrim(p_campaign->>'name'),
    'channel', v_channel,
    'purpose', v_purpose,
    'title_ar', btrim(p_campaign->>'title_ar'),
    'title_en', btrim(p_campaign->>'title_en'),
    'body_ar', btrim(p_campaign->>'body_ar'),
    'body_en', btrim(p_campaign->>'body_en')
  );
  insert into _ops.admin_assistant_targeted_campaign_draft_previews
    (actor_user_id, auth_session_id, payload, segment_id, expected_segment_state)
  values (auth.uid(), (auth.jwt()->>'session_id')::uuid, v_payload,
    p_segment_id, to_jsonb(v_segment))
  returning id into v_id;
  return jsonb_build_object(
    'preview_id', v_id,
    'expires_at', now() + interval '5 minutes',
    'segment_id', v_segment.id,
    'segment_name', v_segment.name
  );
end;
$fn$;

create or replace function public.admin_assistant_execute_targeted_campaign_draft(
  p_preview_id uuid
) returns jsonb
language plpgsql security definer set search_path = ''
as $fn$
declare
  v_preview _ops.admin_assistant_targeted_campaign_draft_previews%rowtype;
  v_segment marketing.campaign_segments%rowtype;
  v_campaign_id uuid;
  v_version_id uuid;
  v_campaign marketing.campaigns%rowtype;
  v_version marketing.campaign_versions%rowtype;
  v_result jsonb;
begin
  if not identity.is_staff()
     or not identity.has_permission('marketing.create')
     or not identity.has_permission('marketing.audience.read') then
    raise exception 'missing campaign or audience permission' using errcode = '42501';
  end if;
  select * into v_preview from _ops.admin_assistant_targeted_campaign_draft_previews p
   where p.id = p_preview_id and p.actor_user_id = auth.uid() for update;
  if not found then raise exception 'targeted campaign preview not found' using errcode = '42501'; end if;
  if v_preview.auth_session_id is distinct from nullif(auth.jwt()->>'session_id', '')::uuid then
    raise exception 'targeted campaign preview belongs to a different session' using errcode = '42501';
  end if;
  if v_preview.consumed_at is not null then return coalesce(v_preview.result, jsonb_build_object('ok', true, 'replayed', true)); end if;
  if v_preview.expires_at <= now() then raise exception 'targeted campaign preview expired' using errcode = '40001'; end if;

  select * into v_segment from marketing.campaign_segments s
   where s.id = v_preview.segment_id and s.archived_at is null for update;
  if not found or to_jsonb(v_segment) is distinct from v_preview.expected_segment_state then
    raise exception 'audience segment changed since campaign preview' using errcode = '40001';
  end if;

  v_campaign_id := marketing.create_campaign(
    v_preview.payload->>'name', v_preview.payload->>'channel',
    v_preview.payload->>'purpose', v_preview.segment_id
  );
  v_version_id := marketing.create_campaign_version(
    v_campaign_id, v_preview.payload->>'title_ar', v_preview.payload->>'title_en',
    v_preview.payload->>'body_ar', v_preview.payload->>'body_en', '{}'::jsonb, null, null
  );
  select * into v_campaign from marketing.campaigns c where c.id = v_campaign_id;
  select * into v_version from marketing.campaign_versions v where v.id = v_version_id;
  if v_campaign.id is null or v_version.id is null
     or v_campaign.created_by is distinct from auth.uid()
     or v_campaign.segment_id is distinct from v_preview.segment_id
     or v_campaign.current_version_id is distinct from v_version_id
     or v_campaign.status <> 'draft' or v_campaign.scheduled_for is not null
     or v_version.campaign_id is distinct from v_campaign_id
     or v_version.version_status <> 'draft'
     or v_campaign.name is distinct from (v_preview.payload->>'name')
     or v_campaign.channel is distinct from (v_preview.payload->>'channel')
     or v_campaign.purpose is distinct from (v_preview.payload->>'purpose')
     or v_version.title_ar is distinct from (v_preview.payload->>'title_ar')
     or v_version.title_en is distinct from (v_preview.payload->>'title_en')
     or v_version.body_ar is distinct from (v_preview.payload->>'body_ar')
     or v_version.body_en is distinct from (v_preview.payload->>'body_en') then
    raise exception 'targeted campaign draft persistence verification failed' using errcode = '40001';
  end if;

  v_result := jsonb_build_object(
    'ok', true, 'verified', true,
    'campaign_id', v_campaign.id, 'version_id', v_version.id,
    'name', v_campaign.name, 'channel', v_campaign.channel,
    'purpose', v_campaign.purpose, 'segment_id', v_campaign.segment_id,
    'segment_name', v_segment.name, 'status', v_campaign.status,
    'scheduled_for', v_campaign.scheduled_for,
    'title_ar', v_version.title_ar, 'title_en', v_version.title_en,
    'body_ar', v_version.body_ar, 'body_en', v_version.body_en,
    'version_status', v_version.version_status
  );
  update _ops.admin_assistant_targeted_campaign_draft_previews
     set consumed_at = now(), result = v_result where id = v_preview.id;
  return v_result;
end;
$fn$;

create or replace function public.admin_assistant_cancel_targeted_campaign_draft(
  p_preview_id uuid
) returns boolean
language plpgsql security definer set search_path = ''
as $fn$
declare v_deleted integer;
begin
  if not identity.is_staff()
     or not identity.has_permission('marketing.create')
     or not identity.has_permission('marketing.audience.read') then
    raise exception 'missing campaign or audience permission' using errcode = '42501';
  end if;
  delete from _ops.admin_assistant_targeted_campaign_draft_previews p
   where p.id = p_preview_id and p.actor_user_id = auth.uid()
     and p.auth_session_id = nullif(auth.jwt()->>'session_id', '')::uuid
     and p.consumed_at is null;
  get diagnostics v_deleted = row_count;
  return v_deleted = 1;
end;
$fn$;

revoke all on function public.admin_assistant_prepare_targeted_campaign_draft(jsonb, uuid) from public, anon;
revoke all on function public.admin_assistant_execute_targeted_campaign_draft(uuid) from public, anon;
revoke all on function public.admin_assistant_cancel_targeted_campaign_draft(uuid) from public, anon;
grant execute on function public.admin_assistant_prepare_targeted_campaign_draft(jsonb, uuid) to authenticated;
grant execute on function public.admin_assistant_execute_targeted_campaign_draft(uuid) to authenticated;
grant execute on function public.admin_assistant_cancel_targeted_campaign_draft(uuid) to authenticated;

notify pgrst, 'reload schema';
commit;
