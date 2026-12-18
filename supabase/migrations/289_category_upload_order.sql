-- Keep category order consistent with the sequence in the admin workbook.
-- The customer uses sort_order, with created_at as the legacy fallback.

create or replace function public.admin_reorder_categories(p_category_ids uuid[])
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_category_count integer;
  v_requested_count integer;
begin
  if not identity.is_staff() then
    raise exception 'not authenticated' using errcode = '42501';
  end if;

  if not identity.has_permission('catalog.category.write') then
    raise exception 'missing permission: catalog.category.write'
      using errcode = '42501';
  end if;

  if p_category_ids is null then
    raise exception 'category order is required' using errcode = '22023';
  end if;

  v_requested_count := cardinality(p_category_ids);
  select count(*) into v_category_count from catalog.categories;
  if v_requested_count <> v_category_count then
    raise exception 'category order must include every category'
      using errcode = '22023';
  end if;

  if (select count(distinct requested.id)
        from unnest(p_category_ids) as requested(id)) <> v_requested_count then
    raise exception 'category order contains duplicates'
      using errcode = '22023';
  end if;

  if exists (
    select 1
      from unnest(p_category_ids) as requested(id)
      left join catalog.categories c on c.id = requested.id
     where requested.id is null or c.id is null
  ) then
    raise exception 'category order contains an unknown category'
      using errcode = '22023';
  end if;

  update catalog.categories c
     set sort_order = requested.ordinality::integer - 1
    from unnest(p_category_ids) with ordinality as requested(id, ordinality)
   where c.id = requested.id;
end;
$$;

comment on function public.admin_reorder_categories(uuid[]) is
  'Persists the category sequence supplied by the admin category workbook.';

revoke all on function public.admin_reorder_categories(uuid[])
  from public, anon;
grant execute on function public.admin_reorder_categories(uuid[])
  to authenticated, service_role;

notify pgrst, 'reload schema';
