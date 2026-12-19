-- Deleting a category keeps its products and clears their category reference.
-- Paste this file into the Supabase SQL Editor and run it once.
begin;

drop function if exists public.admin_delete_category(uuid);

create function public.admin_delete_category(p_category_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;

  if not identity.has_permission('catalog.category.write') then
    raise exception 'missing permission: catalog.category.write'
      using errcode = '42501';
  end if;

  if not exists (
    select 1 from catalog.categories c where c.id = p_category_id
  ) then
    raise exception 'category_not_found' using errcode = 'P0002';
  end if;

  update catalog.products p
     set category_id = null,
         updated_at = now()
   where p.category_id = p_category_id;

  delete from catalog.categories c where c.id = p_category_id;
  return found;
end;
$$;

comment on function public.admin_delete_category(uuid) is
  'Deletes a category after clearing its reference from all linked products.';

revoke all on function public.admin_delete_category(uuid) from public, anon;
grant execute on function public.admin_delete_category(uuid) to authenticated;

notify pgrst, 'reload schema';
commit;
