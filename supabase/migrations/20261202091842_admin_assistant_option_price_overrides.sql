-- Forward-only release for the owner-authorized AI assistant implementation.

-- Confirmation-gated per-product modifier price overrides. The existing
-- catalog.product_option_value_pricing table makes this change specific to one
-- product, even when its option group is reused elsewhere.
create table if not exists _ops.admin_assistant_option_price_previews (
  id uuid primary key default extensions.gen_random_uuid(),
  actor_user_id uuid not null,
  auth_session_id uuid,
  product_id uuid not null references catalog.products(id) on delete cascade,
  value_id uuid not null references catalog.option_values(id) on delete cascade,
  payload jsonb not null,
  expected_state jsonb not null,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '5 minutes'),
  consumed_at timestamptz,
  result jsonb
);

create index if not exists ix_admin_assistant_option_price_previews_actor_expiry
  on _ops.admin_assistant_option_price_previews (actor_user_id, expires_at);

alter table _ops.admin_assistant_option_price_previews enable row level security;
revoke all on table _ops.admin_assistant_option_price_previews from public, anon, authenticated;

create or replace function public.admin_assistant_prepare_option_price_override(
  p_product_id uuid,
  p_value_id uuid,
  p_price_delta numeric
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_product record;
  v_option record;
  v_override numeric;
  v_has_override boolean;
  v_expected jsonb;
  v_preview_id uuid;
begin
  if not identity.is_staff()
     or not identity.has_permission('catalog.product.write') then
    raise exception 'missing permission: catalog.product.write' using errcode = '42501';
  end if;
  if nullif(auth.jwt()->>'session_id', '') is null then
    raise exception 'an authenticated session is required for confirmation' using errcode = '42501';
  end if;
  if p_product_id is null or p_value_id is null or p_price_delta is null
     or p_price_delta < -1000000 or p_price_delta > 1000000 then
    raise exception 'invalid product option price input' using errcode = '22023';
  end if;

  select p.id, p.name_ar, p.name_en, p.base_price
    into v_product from catalog.products p
   where p.id = p_product_id and p.archived_at is null;
  if not found then raise exception 'product not found' using errcode = '22023'; end if;

  select ov.id, ov.group_id, ov.name_ar, ov.name_en, ov.price_delta as default_delta,
         g.name_ar as group_name_ar, g.name_en as group_name_en
    into v_option
    from catalog.option_values ov
    join catalog.option_groups g on g.id = ov.group_id and g.is_active
   where ov.id = p_value_id and ov.is_active;
  if not found then raise exception 'active option value not found' using errcode = '22023'; end if;
  if not exists (
    select 1 from catalog.effective_product_option_groups(p_product_id) e
     where e.group_id = v_option.group_id
  ) then
    raise exception 'option value is not effective for this product' using errcode = '22023';
  end if;

  select pvp.price_delta into v_override
    from catalog.product_option_value_pricing pvp
   where pvp.product_id = p_product_id and pvp.value_id = p_value_id;
  v_has_override := found;
  v_expected := jsonb_build_object(
    'product_base_price', v_product.base_price,
    'default_delta', v_option.default_delta,
    'override_exists', v_has_override,
    'override_delta', v_override,
    'resolved_delta', coalesce(v_override, v_option.default_delta),
    'group_id', v_option.group_id
  );

  insert into _ops.admin_assistant_option_price_previews
    (actor_user_id, auth_session_id, product_id, value_id, payload, expected_state)
  values (
    auth.uid(), nullif(auth.jwt()->>'session_id', '')::uuid,
    p_product_id, p_value_id, jsonb_build_object('price_delta', p_price_delta), v_expected
  ) returning id into v_preview_id;

  return jsonb_build_object(
    'preview_id', v_preview_id,
    'expires_at', now() + interval '5 minutes',
    'before', v_expected,
    'product_id', v_product.id,
    'product_name_ar', v_product.name_ar,
    'product_name_en', v_product.name_en,
    'value_id', v_option.id,
    'value_name_ar', v_option.name_ar,
    'value_name_en', v_option.name_en,
    'group_id', v_option.group_id,
    'group_name_ar', v_option.group_name_ar,
    'group_name_en', v_option.group_name_en,
    'price_delta', p_price_delta,
    'scope', 'this product only'
  );
end;
$fn$;

create or replace function public.admin_assistant_execute_option_price_override(
  p_preview_id uuid
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_preview _ops.admin_assistant_option_price_previews%rowtype;
  v_product record;
  v_option record;
  v_override numeric;
  v_has_override boolean;
  v_current jsonb;
  v_saved numeric;
  v_result jsonb;
begin
  if not identity.is_staff()
     or not identity.has_permission('catalog.product.write') then
    raise exception 'missing permission: catalog.product.write' using errcode = '42501';
  end if;
  select * into v_preview
    from _ops.admin_assistant_option_price_previews p
   where p.id = p_preview_id and p.actor_user_id = auth.uid()
   for update;
  if not found then raise exception 'option price preview not found' using errcode = '42501'; end if;
  if v_preview.auth_session_id is distinct from nullif(auth.jwt()->>'session_id', '')::uuid then
    raise exception 'option price preview belongs to another session' using errcode = '42501';
  end if;
  if v_preview.consumed_at is not null then
    return coalesce(v_preview.result, jsonb_build_object('ok', true, 'replayed', true));
  end if;
  if v_preview.expires_at <= now() then
    raise exception 'option price preview expired' using errcode = '40001';
  end if;

  perform pg_advisory_xact_lock(hashtextextended(v_preview.product_id::text || ':' || v_preview.value_id::text, 0));
  lock table catalog.products, catalog.option_groups, catalog.option_values,
             catalog.product_option_groups, catalog.option_group_categories,
             catalog.product_option_value_pricing in share row exclusive mode;

  select p.id, p.base_price into v_product
    from catalog.products p
   where p.id = v_preview.product_id and p.archived_at is null
   for update;
  if not found then raise exception 'product changed since preview' using errcode = '40001'; end if;
  select ov.id, ov.group_id, ov.price_delta as default_delta
    into v_option
    from catalog.option_values ov
    join catalog.option_groups g on g.id = ov.group_id and g.is_active
   where ov.id = v_preview.value_id and ov.is_active
   for update of ov, g;
  if not found or not exists (
    select 1 from catalog.effective_product_option_groups(v_preview.product_id) e
     where e.group_id = v_option.group_id
  ) then
    raise exception 'option is no longer effective for this product' using errcode = '40001';
  end if;
  select pvp.price_delta into v_override
    from catalog.product_option_value_pricing pvp
   where pvp.product_id = v_preview.product_id and pvp.value_id = v_preview.value_id
   for update;
  v_has_override := found;
  v_current := jsonb_build_object(
    'product_base_price', v_product.base_price,
    'default_delta', v_option.default_delta,
    'override_exists', v_has_override,
    'override_delta', v_override,
    'resolved_delta', coalesce(v_override, v_option.default_delta),
    'group_id', v_option.group_id
  );
  if v_current is distinct from v_preview.expected_state then
    raise exception 'product option pricing changed since preview' using errcode = '40001';
  end if;

  insert into catalog.product_option_value_pricing (product_id, value_id, price_delta, updated_at)
  values (
    v_preview.product_id, v_preview.value_id,
    (v_preview.payload->>'price_delta')::numeric, now()
  ) on conflict (product_id, value_id) do update set
    price_delta = excluded.price_delta,
    updated_at = excluded.updated_at;
  select pvp.price_delta into v_saved
    from catalog.product_option_value_pricing pvp
   where pvp.product_id = v_preview.product_id and pvp.value_id = v_preview.value_id;
  if v_saved is distinct from (v_preview.payload->>'price_delta')::numeric then
    raise exception 'product option price persistence verification failed' using errcode = '40001';
  end if;

  v_result := jsonb_build_object(
    'ok', true, 'verified', true,
    'product_id', v_preview.product_id,
    'value_id', v_preview.value_id,
    'previous_resolved_delta', v_current->'resolved_delta',
    'price_delta', v_saved,
    'scope', 'this product only'
  );
  update _ops.admin_assistant_option_price_previews
     set consumed_at = now(), result = v_result where id = v_preview.id;
  return v_result;
end;
$fn$;

create or replace function public.admin_assistant_cancel_option_price_override(
  p_preview_id uuid
) returns boolean
language plpgsql
security definer
set search_path = ''
as $fn$
declare v_deleted integer;
begin
  if not identity.is_staff()
     or not identity.has_permission('catalog.product.write') then
    raise exception 'missing permission: catalog.product.write' using errcode = '42501';
  end if;
  delete from _ops.admin_assistant_option_price_previews p
   where p.id = p_preview_id and p.actor_user_id = auth.uid()
     and p.auth_session_id is not distinct from nullif(auth.jwt()->>'session_id', '')::uuid
     and p.consumed_at is null;
  get diagnostics v_deleted = row_count;
  return v_deleted = 1;
end;
$fn$;

revoke all on function public.admin_assistant_prepare_option_price_override(uuid, uuid, numeric) from public, anon;
revoke all on function public.admin_assistant_execute_option_price_override(uuid) from public, anon;
revoke all on function public.admin_assistant_cancel_option_price_override(uuid) from public, anon;
grant execute on function public.admin_assistant_prepare_option_price_override(uuid, uuid, numeric) to authenticated;
grant execute on function public.admin_assistant_execute_option_price_override(uuid) to authenticated;
grant execute on function public.admin_assistant_cancel_option_price_override(uuid) to authenticated;

comment on function public.admin_assistant_prepare_option_price_override(uuid, uuid, numeric) is
  'Previews a single product and option value price delta override. It never changes the group-wide default.';
comment on function public.admin_assistant_execute_option_price_override(uuid) is
  'Applies and verifies a replay-safe per-product option price delta override after session-bound confirmation.';
