-- Personal bundle photos live in a private Storage bucket. The owning
-- customer's bundle row stores only the Storage path.

begin;

alter table public.customer_bundles
  add column if not exists image_path text;

do $$
begin
  if not exists (
    select 1
      from pg_catalog.pg_constraint
     where conname = 'ck_customer_bundles_image_path_owner_folder'
       and conrelid = 'public.customer_bundles'::regclass
  ) then
    alter table public.customer_bundles
      add constraint ck_customer_bundles_image_path_owner_folder
      check (
        image_path is null
        or image_path like (user_id::text || '/bundles/%')
      );
  end if;
end;
$$;

insert into storage.buckets (
  id,
  name,
  public,
  file_size_limit,
  allowed_mime_types
)
values (
  'customer-bundle-images',
  'customer-bundle-images',
  false,
  5242880,
  array['image/jpeg', 'image/png', 'image/webp']
)
on conflict (id) do update
  set public = false,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists customer_bundle_images_select_own on storage.objects;
create policy customer_bundle_images_select_own
  on storage.objects for select to authenticated
  using (
    bucket_id = 'customer-bundle-images'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
    and (storage.foldername(name))[2] = 'bundles'
  );

drop policy if exists customer_bundle_images_insert_own on storage.objects;
create policy customer_bundle_images_insert_own
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'customer-bundle-images'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
    and (storage.foldername(name))[2] = 'bundles'
  );

drop policy if exists customer_bundle_images_update_own on storage.objects;
create policy customer_bundle_images_update_own
  on storage.objects for update to authenticated
  using (
    bucket_id = 'customer-bundle-images'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
    and (storage.foldername(name))[2] = 'bundles'
  )
  with check (
    bucket_id = 'customer-bundle-images'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
    and (storage.foldername(name))[2] = 'bundles'
  );

drop policy if exists customer_bundle_images_delete_own on storage.objects;
create policy customer_bundle_images_delete_own
  on storage.objects for delete to authenticated
  using (
    bucket_id = 'customer-bundle-images'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
    and (storage.foldername(name))[2] = 'bundles'
  );

-- Keep the existing seven-argument RPC available for older installed app
-- versions. The new endpoint adds an explicit image update switch so edits
-- that only change the name, description, favourite state, or items preserve
-- the current image.
create or replace function public.save_my_customer_bundle_with_image(
  p_bundle_id uuid,
  p_name text,
  p_description text,
  p_is_favorite boolean,
  p_is_active boolean,
  p_replace_items boolean,
  p_items jsonb,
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
begin
  if v_user_id is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  if p_image_path is not null and (
    pg_catalog.split_part(p_image_path, '/', 1) <> v_user_id::text
    or pg_catalog.split_part(p_image_path, '/', 2) <> 'bundles'
    or pg_catalog.split_part(p_image_path, '/', 3) = ''
  ) then
    raise exception 'invalid customer bundle image path' using errcode = '23514';
  end if;

  v_bundle_id := public.save_my_customer_bundle(
    p_bundle_id,
    p_name,
    p_description,
    p_is_favorite,
    p_is_active,
    p_replace_items,
    p_items
  );

  if p_bundle_id is null then
    update public.customer_bundles
       set image_path = p_image_path
     where id = v_bundle_id and user_id = v_user_id;
  elsif coalesce(p_set_image, false) then
    update public.customer_bundles
       set image_path = p_image_path
     where id = v_bundle_id and user_id = v_user_id;
  end if;

  return v_bundle_id;
end;
$$;

revoke all on function public.save_my_customer_bundle_with_image(
  uuid, text, text, boolean, boolean, boolean, jsonb, boolean, text
) from public, anon;
grant execute on function public.save_my_customer_bundle_with_image(
  uuid, text, text, boolean, boolean, boolean, jsonb, boolean, text
) to authenticated;

commit;
