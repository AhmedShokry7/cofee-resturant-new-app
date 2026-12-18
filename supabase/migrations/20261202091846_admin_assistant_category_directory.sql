-- Forward-only release for the owner-authorized AI assistant implementation.

-- Bounded category search for users with catalog.category.write, independent
-- of the product catalog permission. Results contain only editable category
-- fields and are used as references, never as authorization.
create or replace function public.admin_assistant_category_directory(
  p_search text default null,
  p_limit integer default 30,
  p_category_id uuid default null
) returns jsonb
language plpgsql security definer set search_path = ''
as $fn$
declare
  v_search text := btrim(coalesce(p_search, ''));
  v_limit integer := greatest(1, least(coalesce(p_limit, 30), 50));
  v_total integer;
  v_rows jsonb;
begin
  if not identity.is_staff()
     or not identity.has_permission('catalog.category.write') then
    raise exception 'missing permission: catalog.category.write' using errcode = '42501';
  end if;
  if p_category_id is null and (length(v_search) < 2 or length(v_search) > 120) then
    raise exception 'category search must be between 2 and 120 characters' using errcode = '22023';
  end if;
  select count(*)::integer into v_total from catalog.categories c
   where (p_category_id is not null and c.id = p_category_id)
      or (p_category_id is null and (c.name_ar ilike '%' || v_search || '%'
      or c.name_en ilike '%' || v_search || '%'));
  select coalesce(jsonb_agg(jsonb_build_object(
      'id', page.id,
      'name_ar', page.name_ar,
      'name_en', page.name_en,
      'description_ar', page.description_ar,
      'description_en', page.description_en,
      'is_active', page.is_active
    ) order by page.name_en, page.id), '[]'::jsonb)
    into v_rows
    from (
      select c.id, c.name_ar, c.name_en, c.description_ar, c.description_en, c.is_active
        from catalog.categories c
       where (p_category_id is not null and c.id = p_category_id)
          or (p_category_id is null and (c.name_ar ilike '%' || v_search || '%'
          or c.name_en ilike '%' || v_search || '%'))
       order by c.name_en, c.id limit v_limit
    ) page;
  return jsonb_build_object('categories', v_rows, 'total', v_total,
    'limit', v_limit, 'truncated', v_total > v_limit);
end;
$fn$;
revoke all on function public.admin_assistant_category_directory(text, integer, uuid) from public, anon;
grant execute on function public.admin_assistant_category_directory(text, integer, uuid) to authenticated;
comment on function public.admin_assistant_category_directory(text, integer, uuid) is
  'Returns a bounded, projected category search for staff with catalog.category.write; does not require product permission.';
notify pgrst, 'reload schema';
