-- Confirmation-gated delivery-zone metadata updates. Geometry is preserved and
-- this operation only edits the exact branch-scoped zone returned by search.
create table if not exists _ops.admin_assistant_delivery_zone_previews (
  id uuid primary key default extensions.gen_random_uuid(),
  actor_user_id uuid not null,
  auth_session_id uuid not null,
  branch_id uuid not null references core.branches(id) on delete cascade,
  zone_id uuid not null references core.delivery_zones(id) on delete cascade,
  changes jsonb not null,
  expected_state jsonb not null,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '5 minutes'),
  consumed_at timestamptz,
  result jsonb
);
create index if not exists ix_admin_assistant_delivery_zone_actor_expiry
  on _ops.admin_assistant_delivery_zone_previews (actor_user_id, expires_at);
alter table _ops.admin_assistant_delivery_zone_previews enable row level security;
revoke all on table _ops.admin_assistant_delivery_zone_previews from public, anon, authenticated;

create or replace function public.admin_assistant_prepare_delivery_zone_update(
  p_zone_id uuid,
  p_branch_id uuid,
  p_changes jsonb
) returns jsonb
language plpgsql security definer set search_path = ''
as $$
declare
  v_zone core.delivery_zones%rowtype;
  v_preview_id uuid;
  v_expected jsonb;
  v_allowed constant text[] := array[
    'name_ar','name_en','delivery_fee','min_order_amount','estimated_minutes',
    'fee_method','fee_per_km','max_delivery_fee','free_delivery_over',
    'is_active','priority','description'
  ];
  v_key text;
  v_fee_method text;
  v_fee_per_km numeric;
  v_changes jsonb;
  v_before jsonb;
  v_after jsonb;
begin
  if not identity.is_staff() or not identity.has_permission('settings.write')
     or p_branch_id is null or not identity.can_manage_branch(p_branch_id) then
    raise exception 'missing settings permission or branch scope' using errcode = '42501';
  end if;
  if nullif(auth.jwt()->>'session_id', '') is null then
    raise exception 'an authenticated session is required for confirmation' using errcode = '42501';
  end if;
  if p_zone_id is null or p_changes is null or jsonb_typeof(p_changes) <> 'object'
     or p_changes = '{}'::jsonb then
    raise exception 'a delivery zone and at least one field change are required' using errcode = '22023';
  end if;
  v_changes := p_changes;
  if v_changes ? 'name_ar' and jsonb_typeof(v_changes->'name_ar') = 'string' then
    v_changes := jsonb_set(v_changes, '{name_ar}', to_jsonb(btrim(v_changes->>'name_ar')));
  end if;
  if v_changes ? 'name_en' and jsonb_typeof(v_changes->'name_en') = 'string' then
    v_changes := jsonb_set(v_changes, '{name_en}', to_jsonb(btrim(v_changes->>'name_en')));
  end if;
  if v_changes ? 'description' and jsonb_typeof(v_changes->'description') = 'string'
     and btrim(v_changes->>'description') = '' then
    v_changes := jsonb_set(v_changes, '{description}', 'null'::jsonb);
  end if;
  for v_key in select jsonb_object_keys(v_changes) loop
    if not v_key = any(v_allowed) then
      raise exception 'unsupported delivery zone field: %', v_key using errcode = '22023';
    end if;
  end loop;
  if v_changes ? 'name_ar' and (jsonb_typeof(v_changes->'name_ar') <> 'string'
     or length(v_changes->>'name_ar') not between 1 and 120) then
    raise exception 'Arabic name must contain 1 to 120 characters' using errcode = '22023';
  end if;
  if v_changes ? 'name_en' and (jsonb_typeof(v_changes->'name_en') <> 'string'
     or length(v_changes->>'name_en') not between 1 and 120) then
    raise exception 'English name must contain 1 to 120 characters' using errcode = '22023';
  end if;
  if v_changes ? 'description' and jsonb_typeof(v_changes->'description') not in ('string','null') then
    raise exception 'description must be text or null' using errcode = '22023';
  end if;
  if v_changes ? 'description' and v_changes->'description' <> 'null'::jsonb
     and length(v_changes->>'description') > 500 then
    raise exception 'description is limited to 500 characters' using errcode = '22023';
  end if;
  if v_changes ? 'fee_method' and (jsonb_typeof(v_changes->'fee_method') <> 'string'
     or v_changes->>'fee_method' not in ('fixed','per_km','free')) then
    raise exception 'fee method must be fixed, per_km, or free' using errcode = '22023';
  end if;
  if v_changes ? 'is_active' and jsonb_typeof(v_changes->'is_active') <> 'boolean' then
    raise exception 'is_active must be boolean' using errcode = '22023';
  end if;
  if v_changes ? 'estimated_minutes' and v_changes->'estimated_minutes' <> 'null'::jsonb
     and jsonb_typeof(v_changes->'estimated_minutes') <> 'number' then
    raise exception 'estimated_minutes must be a positive whole number or null' using errcode = '22023';
  end if;
  if v_changes ? 'estimated_minutes' and v_changes->'estimated_minutes' <> 'null'::jsonb
     and ((v_changes->>'estimated_minutes')::numeric <= 0
       or (v_changes->>'estimated_minutes')::numeric <> trunc((v_changes->>'estimated_minutes')::numeric)) then
    raise exception 'estimated_minutes must be a positive whole number or null' using errcode = '22023';
  end if;
  if v_changes ? 'priority' and jsonb_typeof(v_changes->'priority') <> 'number' then
    raise exception 'priority must be a whole number from 0 to 1000' using errcode = '22023';
  end if;
  if v_changes ? 'priority' and ((v_changes->>'priority')::numeric not between 0 and 1000
     or (v_changes->>'priority')::numeric <> trunc((v_changes->>'priority')::numeric)) then
    raise exception 'priority must be a whole number from 0 to 1000' using errcode = '22023';
  end if;
  for v_key in select unnest(array[
    'delivery_fee','min_order_amount','fee_per_km','max_delivery_fee','free_delivery_over'
  ]) loop
    if v_changes ? v_key and v_changes->v_key <> 'null'::jsonb
       and jsonb_typeof(v_changes->v_key) <> 'number' then
      raise exception '% must be a non-negative amount within the supported range', v_key using errcode = '22023';
    end if;
    if v_changes ? v_key and v_changes->v_key <> 'null'::jsonb
       and ((v_changes->>v_key)::numeric < 0
         or (v_changes->>v_key)::numeric > 1000000
         or (v_changes->>v_key)::numeric <> round((v_changes->>v_key)::numeric, 2)) then
      raise exception '% must be a non-negative amount within the supported range', v_key using errcode = '22023';
    end if;
  end loop;
  if (v_changes ? 'delivery_fee' and v_changes->'delivery_fee' = 'null'::jsonb)
     or (v_changes ? 'min_order_amount' and v_changes->'min_order_amount' = 'null'::jsonb) then
    raise exception 'delivery_fee and min_order_amount cannot be null' using errcode = '22023';
  end if;

  select dz.* into v_zone from core.delivery_zones dz
   join core.delivery_zone_branches dzb on dzb.zone_id = dz.id
   join core.branches b on b.id = dzb.branch_id and b.brand_id = dz.brand_id
   where dz.id = p_zone_id and dzb.branch_id = p_branch_id
   for update of dz;
  if not found then raise exception 'delivery zone is not assigned to this branch' using errcode = '42501'; end if;
  if v_zone.polygon is null and v_zone.radius_km is null then
    raise exception 'legacy delivery zones need geometry configured in the delivery-zone editor before agent updates' using errcode = '22023';
  end if;

  v_fee_method := coalesce(v_changes->>'fee_method', v_zone.fee_method);
  v_fee_per_km := case when v_changes ? 'fee_per_km'
    then case when v_changes->'fee_per_km' = 'null'::jsonb then null
      else (v_changes->>'fee_per_km')::numeric end
    else v_zone.fee_per_km end;
  if v_fee_method = 'per_km' and coalesce(v_fee_per_km, 0) <= 0 then
    raise exception 'per_km pricing requires a positive fee_per_km' using errcode = '22023';
  end if;

  select jsonb_build_object('zone', to_jsonb(dz), 'branch_ids',
      coalesce(jsonb_agg(dzb.branch_id order by dzb.branch_id), '[]'::jsonb))
    into v_expected from core.delivery_zones dz
    join core.delivery_zone_branches dzb on dzb.zone_id = dz.id
   where dz.id = p_zone_id group by dz.id;
  v_before := jsonb_build_object(
    'name_ar', v_zone.name_ar, 'name_en', v_zone.name_en,
    'delivery_fee', v_zone.delivery_fee, 'min_order_amount', v_zone.min_order_amount,
    'estimated_minutes', v_zone.estimated_minutes, 'fee_method', v_zone.fee_method,
    'fee_per_km', v_zone.fee_per_km, 'max_delivery_fee', v_zone.max_delivery_fee,
    'free_delivery_over', v_zone.free_delivery_over, 'is_active', v_zone.is_active,
    'priority', v_zone.priority, 'description', v_zone.description
  );
  v_after := v_before || v_changes;
  insert into _ops.admin_assistant_delivery_zone_previews
    (actor_user_id, auth_session_id, branch_id, zone_id, changes, expected_state)
  values (auth.uid(), (auth.jwt()->>'session_id')::uuid, p_branch_id,
    p_zone_id, v_changes, v_expected) returning id into v_preview_id;
  return jsonb_build_object(
    'preview_id', v_preview_id, 'expires_at', now() + interval '5 minutes',
    'before', v_before, 'after', v_after,
    'proposal', jsonb_build_object('operation', 'prepare_delivery_zone_update',
      'zone_id', p_zone_id, 'branch_id', p_branch_id, 'changes', v_changes,
      'name_ar', v_zone.name_ar, 'name_en', v_zone.name_en,
      'branch_name_ar', (select b.name_ar from core.branches b where b.id = p_branch_id),
      'branch_name_en', (select b.name_en from core.branches b where b.id = p_branch_id))
  );
end;
$$;

create or replace function public.admin_assistant_execute_delivery_zone_update(p_preview_id uuid)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
  v_preview _ops.admin_assistant_delivery_zone_previews%rowtype;
  v_zone core.delivery_zones%rowtype;
  v_state jsonb;
  v_changes jsonb;
  v_saved_id uuid;
  v_saved core.delivery_zones%rowtype;
  v_result jsonb;
begin
  select * into v_preview from _ops.admin_assistant_delivery_zone_previews
   where id = p_preview_id for update;
  if not found or v_preview.actor_user_id <> auth.uid()
     or v_preview.auth_session_id is distinct from nullif(auth.jwt()->>'session_id','')::uuid then
    raise exception 'delivery zone preview not found for this session' using errcode = '42501';
  end if;
  if v_preview.consumed_at is not null then return v_preview.result; end if;
  if v_preview.expires_at <= now() then raise exception 'delivery zone preview expired' using errcode = '40001'; end if;
  if not identity.is_staff() or not identity.has_permission('settings.write')
     or not identity.can_manage_branch(v_preview.branch_id) then
    raise exception 'missing settings permission or branch scope' using errcode = '42501';
  end if;

  select * into v_zone from core.delivery_zones dz where dz.id = v_preview.zone_id for update;
  if not found or not exists (select 1 from core.delivery_zone_branches dzb
    where dzb.zone_id = v_preview.zone_id and dzb.branch_id = v_preview.branch_id) then
    raise exception 'delivery zone assignment changed after preview' using errcode = '40001';
  end if;
  select jsonb_build_object('zone', to_jsonb(dz), 'branch_ids',
      coalesce(jsonb_agg(dzb.branch_id order by dzb.branch_id), '[]'::jsonb))
    into v_state from core.delivery_zones dz
    join core.delivery_zone_branches dzb on dzb.zone_id = dz.id
   where dz.id = v_preview.zone_id group by dz.id;
  if v_state is distinct from v_preview.expected_state then
    raise exception 'delivery zone changed after preview' using errcode = '40001';
  end if;

  v_changes := v_preview.changes;
  select public.admin_save_branch_delivery_zone(
    p_branch_id => v_preview.branch_id,
    p_id => v_zone.id,
    p_name_ar => coalesce(nullif(btrim(v_changes->>'name_ar'), ''), v_zone.name_ar),
    p_name_en => coalesce(nullif(btrim(v_changes->>'name_en'), ''), v_zone.name_en),
    p_delivery_fee => case when v_changes ? 'delivery_fee' then (v_changes->>'delivery_fee')::numeric else v_zone.delivery_fee end,
    p_min_order_amount => case when v_changes ? 'min_order_amount' then (v_changes->>'min_order_amount')::numeric else v_zone.min_order_amount end,
    p_estimated_minutes => case when v_changes ? 'estimated_minutes'
      then case when v_changes->'estimated_minutes' = 'null'::jsonb then null else (v_changes->>'estimated_minutes')::integer end
      else v_zone.estimated_minutes end,
    p_center_latitude => v_zone.center_latitude,
    p_center_longitude => v_zone.center_longitude,
    p_radius_km => v_zone.radius_km,
    p_fee_method => coalesce(v_changes->>'fee_method', v_zone.fee_method),
    p_fee_per_km => case when v_changes ? 'fee_per_km'
      then case when v_changes->'fee_per_km' = 'null'::jsonb then null else (v_changes->>'fee_per_km')::numeric end
      else v_zone.fee_per_km end,
    p_max_delivery_fee => case when v_changes ? 'max_delivery_fee'
      then case when v_changes->'max_delivery_fee' = 'null'::jsonb then null else (v_changes->>'max_delivery_fee')::numeric end
      else v_zone.max_delivery_fee end,
    p_free_delivery_over => case when v_changes ? 'free_delivery_over'
      then case when v_changes->'free_delivery_over' = 'null'::jsonb then null else (v_changes->>'free_delivery_over')::numeric end
      else v_zone.free_delivery_over end,
    p_is_active => case when v_changes ? 'is_active' then (v_changes->>'is_active')::boolean else v_zone.is_active end,
    p_polygon => v_zone.polygon,
    p_priority => case when v_changes ? 'priority' then (v_changes->>'priority')::integer else v_zone.priority end,
    p_description => case when v_changes ? 'description'
      then case when v_changes->'description' = 'null'::jsonb then null else v_changes->>'description' end
      else v_zone.description end
  ) into v_saved_id;
  select * into v_saved from core.delivery_zones dz where dz.id = v_saved_id;
  if v_saved.id is null or not exists (select 1 from core.delivery_zone_branches dzb
      where dzb.zone_id = v_saved.id and dzb.branch_id = v_preview.branch_id) then
    raise exception 'delivery zone update did not persist for the selected branch' using errcode = '40001';
  end if;
  if (v_changes ? 'name_ar' and v_saved.name_ar is distinct from btrim(v_changes->>'name_ar'))
     or (v_changes ? 'name_en' and v_saved.name_en is distinct from btrim(v_changes->>'name_en'))
     or (v_changes ? 'delivery_fee' and v_saved.delivery_fee is distinct from (v_changes->>'delivery_fee')::numeric)
     or (v_changes ? 'min_order_amount' and v_saved.min_order_amount is distinct from (v_changes->>'min_order_amount')::numeric)
     or (v_changes ? 'estimated_minutes' and v_saved.estimated_minutes is distinct from
       case when v_changes->'estimated_minutes' = 'null'::jsonb then null else (v_changes->>'estimated_minutes')::integer end)
     or (v_changes ? 'fee_method' and v_saved.fee_method is distinct from v_changes->>'fee_method')
     or (v_changes ? 'fee_per_km' and v_saved.fee_per_km is distinct from
       case when v_changes->'fee_per_km' = 'null'::jsonb then null else (v_changes->>'fee_per_km')::numeric end)
     or (v_changes ? 'max_delivery_fee' and v_saved.max_delivery_fee is distinct from
       case when v_changes->'max_delivery_fee' = 'null'::jsonb then null else (v_changes->>'max_delivery_fee')::numeric end)
     or (v_changes ? 'free_delivery_over' and v_saved.free_delivery_over is distinct from
       case when v_changes->'free_delivery_over' = 'null'::jsonb then null else (v_changes->>'free_delivery_over')::numeric end)
     or (v_changes ? 'is_active' and v_saved.is_active is distinct from (v_changes->>'is_active')::boolean)
     or (v_changes ? 'priority' and v_saved.priority is distinct from (v_changes->>'priority')::integer)
     or (v_changes ? 'description' and v_saved.description is distinct from
       case when v_changes->'description' = 'null'::jsonb then null else v_changes->>'description' end) then
    raise exception 'delivery zone fields failed persisted-state verification' using errcode = '40001';
  end if;

  perform identity.audit('settings.delivery_zone.update', 'delivery_zone', v_saved.id,
    jsonb_build_object('zone_id', v_zone.id, 'branch_id', v_preview.branch_id),
    jsonb_build_object('zone_id', v_saved.id, 'branch_id', v_preview.branch_id, 'changes', v_changes));
  v_result := jsonb_build_object('ok', true, 'verified', true,
    'source_zone_id', v_zone.id, 'zone_id', v_saved.id,
    'branch_id', v_preview.branch_id, 'scope', 'this branch only',
    'changes', v_changes,
    'saved', jsonb_build_object('name_ar', v_saved.name_ar, 'name_en', v_saved.name_en,
      'delivery_fee', v_saved.delivery_fee, 'min_order_amount', v_saved.min_order_amount,
      'estimated_minutes', v_saved.estimated_minutes, 'fee_method', v_saved.fee_method,
      'fee_per_km', v_saved.fee_per_km, 'max_delivery_fee', v_saved.max_delivery_fee,
      'free_delivery_over', v_saved.free_delivery_over, 'is_active', v_saved.is_active,
      'priority', v_saved.priority, 'description', v_saved.description));
  update _ops.admin_assistant_delivery_zone_previews
     set consumed_at = now(), result = v_result where id = v_preview.id;
  return v_result;
end;
$$;

create or replace function public.admin_assistant_cancel_delivery_zone_update(p_preview_id uuid)
returns void language plpgsql security definer set search_path = ''
as $$
begin
  delete from _ops.admin_assistant_delivery_zone_previews
   where id = p_preview_id and actor_user_id = auth.uid()
     and auth_session_id = nullif(auth.jwt()->>'session_id','')::uuid
     and consumed_at is null;
end;
$$;

revoke all on function public.admin_assistant_prepare_delivery_zone_update(uuid, uuid, jsonb) from public, anon;
revoke all on function public.admin_assistant_execute_delivery_zone_update(uuid) from public, anon;
revoke all on function public.admin_assistant_cancel_delivery_zone_update(uuid) from public, anon;
grant execute on function public.admin_assistant_prepare_delivery_zone_update(uuid, uuid, jsonb) to authenticated;
grant execute on function public.admin_assistant_execute_delivery_zone_update(uuid) to authenticated;
grant execute on function public.admin_assistant_cancel_delivery_zone_update(uuid) to authenticated;
notify pgrst, 'reload schema';
