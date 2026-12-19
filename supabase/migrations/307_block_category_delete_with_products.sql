-- A category must remain while any product, including an archived one,
-- references it. Detaching archived products left them without a category.
drop function if exists public.admin_delete_category(uuid);

create function public.admin_delete_category(p_category_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_product_count bigint;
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

  select count(*)
    into v_product_count
    from catalog.products p
   where p.category_id = p_category_id;

  if v_product_count > 0 then
    raise exception 'category_in_use'
      using errcode = 'P0001',
            detail = format('%s products still use this category', v_product_count);
  end if;

  delete from catalog.categories c where c.id = p_category_id;
  return found;
end;
$$;

comment on function public.admin_delete_category(uuid) is
  'Deletes an empty category and refuses while any product references it.';

revoke all on function public.admin_delete_category(uuid) from public, anon;
grant execute on function public.admin_delete_category(uuid) to authenticated;

notify pgrst, 'reload schema';
