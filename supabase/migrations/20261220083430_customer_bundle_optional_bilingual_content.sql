-- Personal bundles may carry Arabic and English copy independently. The
-- legacy name/description columns remain populated for older app versions,
-- but their display content is no longer required.

begin;

alter table public.customer_bundles
  add column if not exists name_ar text,
  add column if not exists name_en text,
  add column if not exists description_ar text,
  add column if not exists description_en text;

alter table public.customer_bundles
  drop constraint if exists ck_customer_bundles_name;
alter table public.customer_bundles
  add constraint ck_customer_bundles_name
  check (char_length(btrim(name)) between 0 and 80);

do $$
begin
  if not exists (
    select 1 from pg_catalog.pg_constraint
     where conname = 'ck_customer_bundles_name_ar'
       and conrelid = 'public.customer_bundles'::regclass
  ) then
    alter table public.customer_bundles
      add constraint ck_customer_bundles_name_ar
      check (name_ar is null or char_length(name_ar) <= 80);
  end if;
  if not exists (
    select 1 from pg_catalog.pg_constraint
     where conname = 'ck_customer_bundles_name_en'
       and conrelid = 'public.customer_bundles'::regclass
  ) then
    alter table public.customer_bundles
      add constraint ck_customer_bundles_name_en
      check (name_en is null or char_length(name_en) <= 80);
  end if;
  if not exists (
    select 1 from pg_catalog.pg_constraint
     where conname = 'ck_customer_bundles_description_ar'
       and conrelid = 'public.customer_bundles'::regclass
  ) then
    alter table public.customer_bundles
      add constraint ck_customer_bundles_description_ar
      check (description_ar is null or char_length(description_ar) <= 500);
  end if;
  if not exists (
    select 1 from pg_catalog.pg_constraint
     where conname = 'ck_customer_bundles_description_en'
       and conrelid = 'public.customer_bundles'::regclass
  ) then
    alter table public.customer_bundles
      add constraint ck_customer_bundles_description_en
      check (description_en is null or char_length(description_en) <= 500);
  end if;
end;
$$;

-- Older installed clients still write the legacy single-language columns.
-- Mirror those writes into both language columns only when they did not also
-- supply a localized value. New localized writes remain untouched.
create or replace function public.sync_customer_bundle_legacy_copy()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    if new.name_ar is null and new.name_en is null then
      new.name_ar := nullif(pg_catalog.btrim(coalesce(new.name, '')), '');
      new.name_en := nullif(pg_catalog.btrim(coalesce(new.name, '')), '');
    end if;
    if new.description_ar is null and new.description_en is null then
      new.description_ar := nullif(pg_catalog.btrim(coalesce(new.description, '')), '');
      new.description_en := nullif(pg_catalog.btrim(coalesce(new.description, '')), '');
    end if;
  else
    if new.name is distinct from old.name
       and new.name_ar is not distinct from old.name_ar
       and new.name_en is not distinct from old.name_en then
      new.name_ar := nullif(pg_catalog.btrim(coalesce(new.name, '')), '');
      new.name_en := nullif(pg_catalog.btrim(coalesce(new.name, '')), '');
    end if;
    if new.description is distinct from old.description
       and new.description_ar is not distinct from old.description_ar
       and new.description_en is not distinct from old.description_en then
      new.description_ar := nullif(pg_catalog.btrim(coalesce(new.description, '')), '');
      new.description_en := nullif(pg_catalog.btrim(coalesce(new.description, '')), '');
    end if;
  end if;
  return new;
end;
$$;

revoke all on function public.sync_customer_bundle_legacy_copy() from public, anon, authenticated;
drop trigger if exists trg_sync_customer_bundle_legacy_copy on public.customer_bundles;
create trigger trg_sync_customer_bundle_legacy_copy
before insert or update on public.customer_bundles
for each row execute function public.sync_customer_bundle_legacy_copy();

-- A single RPC saves the optional bilingual copy, items, and image pointer in
-- one transaction. Existing single-language RPCs remain available to older
-- clients.
create or replace function public.save_my_customer_bundle_localized(
  p_bundle_id uuid,
  p_name_ar text,
  p_name_en text,
  p_description_ar text,
  p_description_en text,
  p_legacy_name text,
  p_legacy_description text,
  p_is_favorite boolean,
  p_is_active boolean,
  p_replace_items boolean,
  p_items jsonb,
  p_set_content boolean,
  p_set_image boolean,
  p_image_path text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_bundle_id uuid;
  v_name_ar text := nullif(pg_catalog.btrim(coalesce(p_name_ar, '')), '');
  v_name_en text := nullif(pg_catalog.btrim(coalesce(p_name_en, '')), '');
  v_description_ar text := nullif(pg_catalog.btrim(coalesce(p_description_ar, '')), '');
  v_description_en text := nullif(pg_catalog.btrim(coalesce(p_description_en, '')), '');
  v_legacy_name text := coalesce(
    nullif(pg_catalog.btrim(coalesce(p_name_ar, '')), ''),
    nullif(pg_catalog.btrim(coalesce(p_name_en, '')), ''),
    nullif(pg_catalog.btrim(coalesce(p_legacy_name, '')), ''),
    ''
  );
  v_legacy_description text := coalesce(
    v_description_ar,
    v_description_en,
    nullif(pg_catalog.btrim(coalesce(p_legacy_description, '')), '')
  );
  v_item jsonb;
  v_product_id uuid;
  v_quantity integer;
  v_sort_order integer := 0;
  v_options jsonb;
begin
  if v_user_id is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  if pg_catalog.char_length(v_name_ar) > 80
     or pg_catalog.char_length(v_name_en) > 80
     or pg_catalog.char_length(v_legacy_name) > 80 then
    raise exception 'invalid customer bundle name' using errcode = '23514';
  end if;
  if pg_catalog.char_length(v_description_ar) > 500
     or pg_catalog.char_length(v_description_en) > 500
     or pg_catalog.char_length(v_legacy_description) > 500 then
    raise exception 'invalid customer bundle description' using errcode = '23514';
  end if;
  if coalesce(p_replace_items, false) and
     (p_items is null or pg_catalog.jsonb_typeof(p_items) <> 'array') then
    raise exception 'customer bundle items must be an array' using errcode = '22023';
  end if;
  if coalesce(p_set_image, false) and p_image_path is not null and (
    pg_catalog.split_part(p_image_path, '/', 1) <> v_user_id::text
    or pg_catalog.split_part(p_image_path, '/', 2) <> 'bundles'
    or pg_catalog.split_part(p_image_path, '/', 3) = ''
  ) then
    raise exception 'invalid customer bundle image path' using errcode = '23514';
  end if;

  if p_bundle_id is null then
    insert into public.customer_bundles (
      user_id,
      name,
      description,
      name_ar,
      name_en,
      description_ar,
      description_en,
      is_favorite,
      is_active,
      image_path
    ) values (
      v_user_id,
      v_legacy_name,
      v_legacy_description,
      v_name_ar,
      v_name_en,
      v_description_ar,
      v_description_en,
      coalesce(p_is_favorite, false),
      coalesce(p_is_active, true),
      case when coalesce(p_set_image, false) then p_image_path else null end
    ) returning id into v_bundle_id;
  else
    update public.customer_bundles
       set name = case when coalesce(p_set_content, false) then v_legacy_name else name end,
           description = case when coalesce(p_set_content, false) then v_legacy_description else description end,
           name_ar = case when coalesce(p_set_content, false) then v_name_ar else name_ar end,
           name_en = case when coalesce(p_set_content, false) then v_name_en else name_en end,
           description_ar = case when coalesce(p_set_content, false) then v_description_ar else description_ar end,
           description_en = case when coalesce(p_set_content, false) then v_description_en else description_en end,
           is_favorite = coalesce(p_is_favorite, is_favorite),
           is_active = coalesce(p_is_active, is_active),
           image_path = case when coalesce(p_set_image, false) then p_image_path else image_path end,
           updated_at = pg_catalog.now()
     where id = p_bundle_id and user_id = v_user_id
    returning id into v_bundle_id;
    if v_bundle_id is null then
      raise exception 'customer bundle not found' using errcode = 'P0002';
    end if;
  end if;

  if coalesce(p_replace_items, false) then
    delete from public.customer_bundle_items where bundle_id = v_bundle_id;
    for v_item in select value from pg_catalog.jsonb_array_elements(p_items)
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
        v_bundle_id,
        v_product_id,
        v_quantity,
        v_sort_order,
        v_options,
        v_item ->> 'note'
      );
      v_sort_order := v_sort_order + 1;
    end loop;
  end if;

  return v_bundle_id;
end;
$$;

revoke all on function public.save_my_customer_bundle_localized(
  uuid, text, text, text, text, text, text, boolean, boolean, boolean,
  jsonb, boolean, boolean, text
) from public, anon;
grant execute on function public.save_my_customer_bundle_localized(
  uuid, text, text, text, text, text, text, boolean, boolean, boolean,
  jsonb, boolean, boolean, text
) to authenticated;

commit;
