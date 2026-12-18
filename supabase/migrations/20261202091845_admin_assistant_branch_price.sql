-- Forward-only release for the owner-authorized AI assistant implementation.

-- Confirmation-gated branch price overrides. A NULL override restores the
-- product base price; the operation never changes discounts or availability.
create table if not exists _ops.admin_assistant_branch_price_previews (
  id uuid primary key default extensions.gen_random_uuid(),
  actor_user_id uuid not null,
  auth_session_id uuid,
  branch_id uuid not null references core.branches(id) on delete cascade,
  product_id uuid not null references catalog.products(id) on delete cascade,
  price_override numeric(12,2),
  expected_state jsonb not null,
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default (now() + interval '5 minutes'),
  consumed_at timestamptz,
  result jsonb
);
create index if not exists ix_admin_assistant_branch_price_actor_expiry
  on _ops.admin_assistant_branch_price_previews (actor_user_id, expires_at);
alter table _ops.admin_assistant_branch_price_previews enable row level security;
revoke all on table _ops.admin_assistant_branch_price_previews from public, anon, authenticated;

create or replace function public.admin_assistant_prepare_branch_price(
  p_product_id uuid,
  p_branch_id uuid,
  p_price_override numeric,
  p_clear_override boolean
) returns jsonb
language plpgsql security definer set search_path = ''
as $fn$
declare
  v_preview_id uuid;
  v_expected jsonb;
  v_product record;
  v_branch record;
  v_target numeric(12,2);
begin
  if not identity.is_staff()
     or not identity.has_permission('catalog.product.write')
     or not identity.can_manage_branch(p_branch_id) then
    raise exception 'missing product permission or branch scope' using errcode = '42501';
  end if;
  if nullif(auth.jwt()->>'session_id', '') is null then
    raise exception 'an authenticated session is required for confirmation' using errcode = '42501';
  end if;
  if p_product_id is null or p_branch_id is null or p_clear_override is null
     or (p_clear_override and p_price_override is not null)
     or (not p_clear_override and p_price_override is null)
     or (p_price_override is not null and
         (p_price_override < 0 or p_price_override > 1000000
          or p_price_override <> round(p_price_override, 2))) then
    raise exception 'provide a non-negative price or explicitly clear the override' using errcode = '22023';
  end if;
  v_target := case when p_clear_override then null else p_price_override end;
  select p.id, p.name_ar, p.name_en, p.base_price, p.is_active
    into v_product from catalog.products p
   where p.id = p_product_id and p.archived_at is null;
  if not found or not v_product.is_active then
    raise exception 'active product not found' using errcode = '22023';
  end if;
  select b.id, b.name_ar, b.name_en into v_branch from core.branches b
   where b.id = p_branch_id and b.is_active;
  if not found then raise exception 'active branch not found' using errcode = '22023'; end if;
  select to_jsonb(bpp) into v_expected from catalog.branch_product_pricing bpp
   where bpp.branch_id = p_branch_id and bpp.product_id = p_product_id;
  v_expected := jsonb_build_object(
    'product_base_price', v_product.base_price,
    'pricing_row', coalesce(v_expected, jsonb_build_object('exists', false, 'price_override', null))
  );
  insert into _ops.admin_assistant_branch_price_previews
    (actor_user_id, auth_session_id, branch_id, product_id, price_override, expected_state)
  values (auth.uid(), nullif(auth.jwt()->>'session_id', '')::uuid,
          p_branch_id, p_product_id, v_target, v_expected)
  returning id into v_preview_id;
  return jsonb_build_object(
    'preview_id', v_preview_id,
    'expires_at', now() + interval '5 minutes',
    'before', v_expected,
    'product_id', v_product.id,
    'product_name_ar', v_product.name_ar,
    'product_name_en', v_product.name_en,
    'base_price', v_product.base_price,
    'branch_id', v_branch.id,
    'branch_name_ar', v_branch.name_ar,
    'branch_name_en', v_branch.name_en,
    'price_override', v_target,
    'effective_price', coalesce(v_target, v_product.base_price),
    'scope', 'this branch only'
  );
end;
$fn$;

create or replace function public.admin_assistant_execute_branch_price(p_preview_id uuid)
returns jsonb language plpgsql security definer set search_path = ''
as $fn$
declare
  v_preview _ops.admin_assistant_branch_price_previews%rowtype;
  v_current jsonb;
  v_saved catalog.branch_product_pricing%rowtype;
  v_base_price numeric;
  v_result jsonb;
begin
  if not identity.is_staff() or not identity.has_permission('catalog.product.write') then
    raise exception 'missing permission: catalog.product.write' using errcode = '42501';
  end if;
  select * into v_preview from _ops.admin_assistant_branch_price_previews p
   where p.id = p_preview_id and p.actor_user_id = auth.uid() for update;
  if not found then raise exception 'branch price preview not found' using errcode = '42501'; end if;
  if v_preview.auth_session_id is distinct from nullif(auth.jwt()->>'session_id', '')::uuid then
    raise exception 'branch price preview belongs to another session' using errcode = '42501';
  end if;
  if v_preview.consumed_at is not null then
    return coalesce(v_preview.result, jsonb_build_object('ok', true, 'replayed', true));
  end if;
  if v_preview.expires_at <= now() then raise exception 'branch price preview expired' using errcode = '40001'; end if;
  if not identity.can_manage_branch(v_preview.branch_id) then
    raise exception 'branch is outside the current permission scope' using errcode = '42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(v_preview.branch_id::text || ':' || v_preview.product_id::text, 0));
  lock table catalog.branch_product_pricing in share row exclusive mode;
  select p.base_price into v_base_price from catalog.products p
   where p.id = v_preview.product_id and p.archived_at is null and p.is_active for update;
  if not found then raise exception 'product is no longer active' using errcode = '40001'; end if;
  perform 1 from core.branches b where b.id = v_preview.branch_id and b.is_active for update;
  if not found then raise exception 'branch is no longer active' using errcode = '40001'; end if;
  select to_jsonb(bpp) into v_current from catalog.branch_product_pricing bpp
   where bpp.branch_id = v_preview.branch_id and bpp.product_id = v_preview.product_id for update;
  v_current := jsonb_build_object(
    'product_base_price', v_base_price,
    'pricing_row', coalesce(v_current, jsonb_build_object('exists', false, 'price_override', null))
  );
  if v_current is distinct from v_preview.expected_state then
    raise exception 'branch price changed since preview' using errcode = '40001';
  end if;
  insert into catalog.branch_product_pricing (branch_id, product_id, price_override, updated_at)
  values (v_preview.branch_id, v_preview.product_id, v_preview.price_override, now())
  on conflict (branch_id, product_id) do update set
    price_override = excluded.price_override, updated_at = excluded.updated_at;
  select * into v_saved from catalog.branch_product_pricing bpp
   where bpp.branch_id = v_preview.branch_id and bpp.product_id = v_preview.product_id;
  if v_saved.product_id is null or v_saved.price_override is distinct from v_preview.price_override then
    raise exception 'branch price persistence verification failed' using errcode = '40001';
  end if;
  v_result := jsonb_build_object('ok', true, 'verified', true,
    'product_id', v_preview.product_id, 'branch_id', v_preview.branch_id,
    'price_override', v_saved.price_override,
    'effective_price', coalesce(v_saved.price_override, v_base_price),
    'scope', 'this branch only');
  update _ops.admin_assistant_branch_price_previews
     set consumed_at = now(), result = v_result where id = v_preview.id;
  return v_result;
end;
$fn$;

create or replace function public.admin_assistant_cancel_branch_price(p_preview_id uuid)
returns boolean language plpgsql security definer set search_path = '' as $fn$
declare v_deleted integer;
begin
  if not identity.is_staff() or not identity.has_permission('catalog.product.write') then
    raise exception 'missing permission: catalog.product.write' using errcode = '42501';
  end if;
  delete from _ops.admin_assistant_branch_price_previews p
   where p.id = p_preview_id and p.actor_user_id = auth.uid()
     and p.auth_session_id is not distinct from nullif(auth.jwt()->>'session_id', '')::uuid
     and p.consumed_at is null;
  get diagnostics v_deleted = row_count;
  return v_deleted = 1;
end;
$fn$;

revoke all on function public.admin_assistant_prepare_branch_price(uuid, uuid, numeric, boolean) from public, anon;
revoke all on function public.admin_assistant_execute_branch_price(uuid) from public, anon;
revoke all on function public.admin_assistant_cancel_branch_price(uuid) from public, anon;
grant execute on function public.admin_assistant_prepare_branch_price(uuid, uuid, numeric, boolean) to authenticated;
grant execute on function public.admin_assistant_execute_branch_price(uuid) to authenticated;
grant execute on function public.admin_assistant_cancel_branch_price(uuid) to authenticated;
comment on function public.admin_assistant_execute_branch_price(uuid) is
  'Applies and verifies one managed-branch product price override after session-bound confirmation; NULL restores base price.';
notify pgrst, 'reload schema';
