-- Keep a customer bundle and its component rows consistent when an app
-- request is interrupted. Each aggregate write is committed in one RPC.
-- Direct RLS-scoped table grants remain for older installed client versions;
-- the current client uses these transactional entry points.

create or replace function public.save_my_customer_bundle(
  p_bundle_id uuid,
  p_name text,
  p_description text,
  p_is_favorite boolean,
  p_is_active boolean,
  p_replace_items boolean,
  p_items jsonb
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_bundle_id uuid;
  v_name text := pg_catalog.btrim(coalesce(p_name, ''));
  v_description text := nullif(pg_catalog.btrim(coalesce(p_description, '')), '');
  v_item jsonb;
  v_product_id uuid;
  v_quantity integer;
  v_sort_order integer := 0;
  v_options jsonb;
begin
  if v_user_id is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  if pg_catalog.char_length(v_name) not between 1 and 80 then
    raise exception 'invalid customer bundle name' using errcode = '23514';
  end if;
  if v_description is not null and pg_catalog.char_length(v_description) > 500 then
    raise exception 'invalid customer bundle description' using errcode = '23514';
  end if;
  if coalesce(p_replace_items, false) and
     (p_items is null or pg_catalog.jsonb_typeof(p_items) <> 'array') then
    raise exception 'customer bundle items must be an array' using errcode = '22023';
  end if;

  if p_bundle_id is null then
    insert into public.customer_bundles (
      user_id, name, description, is_favorite, is_active
    ) values (
      v_user_id, v_name, v_description,
      coalesce(p_is_favorite, false), coalesce(p_is_active, true)
    ) returning id into v_bundle_id;
  else
    update public.customer_bundles
       set name = v_name,
           description = v_description,
           is_favorite = coalesce(p_is_favorite, is_favorite),
           is_active = coalesce(p_is_active, is_active),
           updated_at = pg_catalog.now()
     where id = p_bundle_id
       and user_id = v_user_id
    returning id into v_bundle_id;
    if v_bundle_id is null then
      raise exception 'customer bundle not found' using errcode = 'P0002';
    end if;
  end if;

  if coalesce(p_replace_items, false) then
    delete from public.customer_bundle_items where bundle_id = v_bundle_id;

    for v_item in
      select value
        from pg_catalog.jsonb_array_elements(p_items)
    loop
      if pg_catalog.jsonb_typeof(v_item) <> 'object' then
        raise exception 'invalid customer bundle item' using errcode = '22023';
      end if;
      v_product_id := nullif(v_item ->> 'product_id', '')::uuid;
      v_quantity := coalesce(nullif(v_item ->> 'quantity', '')::integer, 1);
      v_options := coalesce(v_item -> 'selected_options', '{}'::jsonb);
      if v_product_id is null or v_quantity not between 1 and 99 or
         pg_catalog.jsonb_typeof(v_options) <> 'object' then
        raise exception 'invalid customer bundle item' using errcode = '23514';
      end if;

      insert into public.customer_bundle_items (
        bundle_id, product_id, quantity, sort_order, selected_options, note
      ) values (
        v_bundle_id, v_product_id, v_quantity, v_sort_order, v_options,
        v_item ->> 'note'
      );
      v_sort_order := v_sort_order + 1;
    end loop;
  end if;

  return v_bundle_id;
end;
$$;

create or replace function public.delete_my_customer_bundle(p_bundle_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_deleted integer;
begin
  if auth.uid() is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  delete from public.customer_bundles
   where id = p_bundle_id and user_id = auth.uid();
  get diagnostics v_deleted = row_count;
  return v_deleted = 1;
end;
$$;

create or replace function public.mark_my_customer_bundle_used(p_bundle_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_updated integer;
begin
  if auth.uid() is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  update public.customer_bundles
     set last_used_at = pg_catalog.now(), updated_at = pg_catalog.now()
   where id = p_bundle_id and user_id = auth.uid();
  get diagnostics v_updated = row_count;
  return v_updated = 1;
end;
$$;

revoke all on function public.save_my_customer_bundle(uuid, text, text, boolean, boolean, boolean, jsonb)
  from public, anon;
revoke all on function public.delete_my_customer_bundle(uuid) from public, anon;
revoke all on function public.mark_my_customer_bundle_used(uuid) from public, anon;
grant execute on function public.save_my_customer_bundle(uuid, text, text, boolean, boolean, boolean, jsonb)
  to authenticated;
grant execute on function public.delete_my_customer_bundle(uuid) to authenticated;
grant execute on function public.mark_my_customer_bundle_used(uuid) to authenticated;

comment on function public.save_my_customer_bundle(uuid, text, text, boolean, boolean, boolean, jsonb)
  is 'Atomically creates or updates an authenticated customer-owned bundle and optionally replaces its item rows.';
comment on function public.delete_my_customer_bundle(uuid)
  is 'Deletes an authenticated customer-owned bundle; item rows cascade in the same transaction.';
comment on function public.mark_my_customer_bundle_used(uuid)
  is 'Marks an authenticated customer-owned bundle as recently used.';
