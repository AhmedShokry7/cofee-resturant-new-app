-- Forward-only release for the owner-authorized AI assistant implementation.

-- Confirmation-gated, branch-scoped product discount edits for the admin agent.
-- The execution RPC updates only discount columns and preserves branch price,
-- availability, featured state, and all other existing pricing fields.
create table if not exists _ops.admin_assistant_branch_discount_previews (
  id uuid primary key default extensions.gen_random_uuid(),
  actor_user_id uuid not null,
  auth_session_id uuid,
  branch_id uuid not null references core.branches(id) on delete cascade,
  product_id uuid not null references catalog.products(id) on delete cascade,
  payload jsonb not null,
  expected_state jsonb,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '5 minutes'),
  consumed_at timestamptz,
  result jsonb
);

create index if not exists ix_admin_assistant_branch_discount_previews_actor_expiry
  on _ops.admin_assistant_branch_discount_previews (actor_user_id, expires_at);

alter table _ops.admin_assistant_branch_discount_previews enable row level security;
revoke all on table _ops.admin_assistant_branch_discount_previews from public, anon, authenticated;

create or replace function public.admin_assistant_managed_product_branches()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
begin
  if not identity.is_staff()
     or not identity.has_permission('catalog.product.write') then
    raise exception 'missing permission: catalog.product.write' using errcode = '42501';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', b.id, 'code', b.code, 'name_ar', b.name_ar,
      'name_en', b.name_en, 'is_active', b.is_active
    ) order by b.is_active desc, b.code)
      from core.branches b
     where identity.can_manage_branch(b.id)
  ), '[]'::jsonb);
end;
$fn$;

create or replace function public.admin_assistant_prepare_branch_discount(
  p_product_id uuid,
  p_branch_id uuid,
  p_discount_percentage numeric,
  p_discount_starts_at timestamptz,
  p_discount_ends_at timestamptz,
  p_use_general_discount boolean,
  p_clear_discount_starts_at boolean,
  p_clear_discount_ends_at boolean
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_preview_id uuid;
  v_expected jsonb;
  v_payload jsonb;
  v_base_price numeric;
begin
  if not identity.is_staff()
     or not identity.has_permission('catalog.product.write')
     or not identity.can_manage_branch(p_branch_id) then
    raise exception 'missing product permission or branch scope' using errcode = '42501';
  end if;
  if nullif(auth.jwt()->>'session_id', '') is null then
    raise exception 'an authenticated session is required for confirmation' using errcode = '42501';
  end if;
  if p_product_id is null or p_branch_id is null
     or not exists (select 1 from catalog.products p where p.id = p_product_id and p.archived_at is null)
     or not exists (select 1 from core.branches b where b.id = p_branch_id) then
    raise exception 'product or branch not found' using errcode = '22023';
  end if;
  if p_discount_percentage is not null
     and (p_discount_percentage < 0 or p_discount_percentage > 100) then
    raise exception 'discount percentage must be between 0 and 100' using errcode = '22023';
  end if;
  if (p_clear_discount_starts_at and p_discount_starts_at is not null)
     or (p_clear_discount_ends_at and p_discount_ends_at is not null) then
    raise exception 'a discount date cannot be set and cleared at the same time' using errcode = '22023';
  end if;
  if p_use_general_discount is null then
    raise exception 'discount inheritance choice is required' using errcode = '22023';
  end if;

  select p.base_price into v_base_price
    from catalog.products p where p.id = p_product_id;
  select jsonb_build_object(
    'exists', true,
    'discount_percentage', bpp.discount_percentage,
    'discount_starts_at', bpp.discount_starts_at,
    'discount_ends_at', bpp.discount_ends_at,
    'use_general_discount', bpp.use_general_discount,
    'base_price', v_base_price,
    'price_override', bpp.price_override,
    'is_available', bpp.is_available
  ) into v_expected
    from catalog.branch_product_pricing bpp
   where bpp.branch_id = p_branch_id and bpp.product_id = p_product_id;
  v_expected := coalesce(v_expected, jsonb_build_object(
    'exists', false,
    'base_price', v_base_price,
    'price_override', null,
    'is_available', true
  ));
  v_payload := jsonb_build_object(
    'discount_percentage', p_discount_percentage,
    'set_discount_starts_at', p_discount_starts_at is not null or p_clear_discount_starts_at,
    'discount_starts_at', case
      when p_clear_discount_starts_at then null
      when p_discount_starts_at is not null then p_discount_starts_at
      else nullif(v_expected->>'discount_starts_at', '')::timestamptz
    end,
    'set_discount_ends_at', p_discount_ends_at is not null or p_clear_discount_ends_at,
    'discount_ends_at', case
      when p_clear_discount_ends_at then null
      when p_discount_ends_at is not null then p_discount_ends_at
      else nullif(v_expected->>'discount_ends_at', '')::timestamptz
    end,
    'use_general_discount', p_use_general_discount
  );
  if v_payload->>'discount_starts_at' is not null
     and v_payload->>'discount_ends_at' is not null
     and (v_payload->>'discount_ends_at')::timestamptz <= (v_payload->>'discount_starts_at')::timestamptz then
    raise exception 'discount end must be later than start' using errcode = '22023';
  end if;

  insert into _ops.admin_assistant_branch_discount_previews
    (actor_user_id, auth_session_id, branch_id, product_id, payload, expected_state)
  values (
    auth.uid(), nullif(auth.jwt()->>'session_id', '')::uuid,
    p_branch_id, p_product_id, v_payload, v_expected
  ) returning id into v_preview_id;

  return jsonb_build_object(
    'preview_id', v_preview_id,
    'expires_at', now() + interval '5 minutes',
    'before', v_expected,
    'proposal', v_payload
  );
end;
$fn$;

create or replace function public.admin_assistant_execute_branch_discount(
  p_preview_id uuid
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_preview _ops.admin_assistant_branch_discount_previews%rowtype;
  v_current jsonb;
  v_saved catalog.branch_product_pricing%rowtype;
  v_result jsonb;
  v_base_price numeric;
begin
  if not identity.is_staff()
     or not identity.has_permission('catalog.product.write') then
    raise exception 'missing permission: catalog.product.write' using errcode = '42501';
  end if;
  select * into v_preview
    from _ops.admin_assistant_branch_discount_previews p
   where p.id = p_preview_id and p.actor_user_id = auth.uid()
   for update;
  if not found then raise exception 'discount preview not found' using errcode = '42501'; end if;
  if v_preview.auth_session_id is distinct from nullif(auth.jwt()->>'session_id', '')::uuid then
    raise exception 'discount preview belongs to another session' using errcode = '42501';
  end if;
  if v_preview.consumed_at is not null then
    return coalesce(v_preview.result, jsonb_build_object('ok', true, 'replayed', true));
  end if;
  if v_preview.expires_at <= now() then
    raise exception 'discount preview expired' using errcode = '40001';
  end if;
  if not identity.can_manage_branch(v_preview.branch_id) then
    raise exception 'branch is outside the current permission scope' using errcode = '42501';
  end if;

  perform pg_advisory_xact_lock(hashtextextended(v_preview.branch_id::text || ':' || v_preview.product_id::text, 0));
  -- Direct app saves do not participate in the advisory lock; serialize table
  -- writes briefly so an uncoordinated discount save cannot race confirmation.
  lock table catalog.branch_product_pricing in share row exclusive mode;
  select p.base_price into v_base_price
    from catalog.products p where p.id = v_preview.product_id and p.archived_at is null
   for update;
  if v_base_price is null then
    raise exception 'product is no longer available' using errcode = '40001';
  end if;
  select jsonb_build_object(
    'exists', true,
    'discount_percentage', bpp.discount_percentage,
    'discount_starts_at', bpp.discount_starts_at,
    'discount_ends_at', bpp.discount_ends_at,
    'use_general_discount', bpp.use_general_discount,
    'base_price', v_base_price,
    'price_override', bpp.price_override,
    'is_available', bpp.is_available
  ) into v_current
    from catalog.branch_product_pricing bpp
   where bpp.branch_id = v_preview.branch_id and bpp.product_id = v_preview.product_id
   for update;
  v_current := coalesce(v_current, jsonb_build_object(
    'exists', false,
    'base_price', v_base_price,
    'price_override', null,
    'is_available', true
  ));
  if v_current is distinct from v_preview.expected_state then
    raise exception 'branch discount changed since preview' using errcode = '40001';
  end if;
  insert into catalog.branch_product_pricing (
    branch_id, product_id, discount_percentage, discount_starts_at,
    discount_ends_at, use_general_discount, updated_at
  ) values (
    v_preview.branch_id, v_preview.product_id,
    nullif(v_preview.payload->>'discount_percentage', '')::numeric,
    nullif(v_preview.payload->>'discount_starts_at', '')::timestamptz,
    nullif(v_preview.payload->>'discount_ends_at', '')::timestamptz,
    (v_preview.payload->>'use_general_discount')::boolean, now()
  ) on conflict (branch_id, product_id) do update set
    discount_percentage = excluded.discount_percentage,
    discount_starts_at = excluded.discount_starts_at,
    discount_ends_at = excluded.discount_ends_at,
    use_general_discount = excluded.use_general_discount,
    updated_at = excluded.updated_at;

  select * into v_saved from catalog.branch_product_pricing bpp
   where bpp.branch_id = v_preview.branch_id and bpp.product_id = v_preview.product_id;
  if v_saved.branch_id is null
     or v_saved.discount_percentage is distinct from nullif(v_preview.payload->>'discount_percentage', '')::numeric
     or v_saved.discount_starts_at is distinct from nullif(v_preview.payload->>'discount_starts_at', '')::timestamptz
     or v_saved.discount_ends_at is distinct from nullif(v_preview.payload->>'discount_ends_at', '')::timestamptz
     or v_saved.use_general_discount is distinct from (v_preview.payload->>'use_general_discount')::boolean
     or v_saved.price_override is distinct from nullif(v_preview.expected_state->>'price_override', '')::numeric
     or v_saved.is_available is distinct from coalesce((v_preview.expected_state->>'is_available')::boolean, true) then
    raise exception 'branch discount persistence verification failed' using errcode = '40001';
  end if;
  v_result := jsonb_build_object(
    'ok', true, 'verified', true,
    'product_id', v_saved.product_id, 'branch_id', v_saved.branch_id,
    'discount_percentage', v_saved.discount_percentage,
    'discount_starts_at', v_saved.discount_starts_at,
    'discount_ends_at', v_saved.discount_ends_at,
    'use_general_discount', v_saved.use_general_discount
  );
  update _ops.admin_assistant_branch_discount_previews
     set consumed_at = now(), result = v_result where id = v_preview.id;
  return v_result;
end;
$fn$;

create or replace function public.admin_assistant_cancel_branch_discount(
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
  delete from _ops.admin_assistant_branch_discount_previews p
   where p.id = p_preview_id and p.actor_user_id = auth.uid()
     and p.auth_session_id is not distinct from nullif(auth.jwt()->>'session_id', '')::uuid
     and p.consumed_at is null;
  get diagnostics v_deleted = row_count;
  return v_deleted = 1;
end;
$fn$;

revoke all on function public.admin_assistant_prepare_branch_discount(uuid, uuid, numeric, timestamptz, timestamptz, boolean, boolean, boolean) from public, anon;
revoke all on function public.admin_assistant_managed_product_branches() from public, anon;
revoke all on function public.admin_assistant_execute_branch_discount(uuid) from public, anon;
revoke all on function public.admin_assistant_cancel_branch_discount(uuid) from public, anon;
grant execute on function public.admin_assistant_prepare_branch_discount(uuid, uuid, numeric, timestamptz, timestamptz, boolean, boolean, boolean) to authenticated;
grant execute on function public.admin_assistant_managed_product_branches() to authenticated;
grant execute on function public.admin_assistant_execute_branch_discount(uuid) to authenticated;
grant execute on function public.admin_assistant_cancel_branch_discount(uuid) to authenticated;

comment on function public.admin_assistant_prepare_branch_discount(uuid, uuid, numeric, timestamptz, timestamptz, boolean, boolean, boolean) is
  'Previews a scoped product discount change for one managed branch without changing pricing.';
comment on function public.admin_assistant_execute_branch_discount(uuid) is
  'Applies and verifies only a branch product discount after user/session-bound, unexpired confirmation.';
