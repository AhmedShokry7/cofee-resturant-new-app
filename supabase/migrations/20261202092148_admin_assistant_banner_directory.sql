-- Forward-only release for the owner-authorized AI assistant implementation.

begin;

create or replace function public.admin_assistant_banner_directory(
  p_search text default null,
  p_limit integer default 20,
  p_is_published boolean default null
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_search text := nullif(btrim(p_search), '');
  v_limit integer := greatest(1, least(coalesce(p_limit, 20), 50));
  v_rows jsonb;
  v_total integer;
begin
  if not identity.is_staff() or not identity.has_permission('settings.write') then
    raise exception 'missing permission: settings.write' using errcode = '42501';
  end if;
  if p_search is not null and length(p_search) > 100 then
    raise exception 'search text is too long' using errcode = '22023';
  end if;

  select count(*)::integer into v_total
  from marketing.banners b
  where (p_is_published is null or b.is_published = p_is_published)
    and (v_search is null
      or b.title_ar ilike '%' || v_search || '%'
      or b.title_en ilike '%' || v_search || '%'
      or b.display_location ilike '%' || v_search || '%');

  select coalesce(jsonb_agg(to_jsonb(page) order by page.sort_order, page.title_en), '[]'::jsonb)
  into v_rows
  from (
    select b.id, b.title_ar, b.title_en, b.subtitle_ar, b.subtitle_en,
      b.display_location, b.target_type, b.is_published, b.starts_at, b.ends_at,
      b.sort_order, b.updated_at,
      (select count(*)::integer from marketing.banner_products bp where bp.banner_id = b.id) as linked_product_count,
      (select count(*)::integer from marketing.banner_categories bc where bc.banner_id = b.id) as linked_category_count
    from marketing.banners b
    where (p_is_published is null or b.is_published = p_is_published)
      and (v_search is null
        or b.title_ar ilike '%' || v_search || '%'
        or b.title_en ilike '%' || v_search || '%'
        or b.display_location ilike '%' || v_search || '%')
    order by b.sort_order, b.title_en
    limit v_limit + 1
  ) page;

  return jsonb_build_object(
    'total', v_total,
    'truncated', v_total > v_limit,
    'banners', case
      when jsonb_array_length(v_rows) > v_limit then (
        select coalesce(jsonb_agg(item order by ordinal), '[]'::jsonb)
        from jsonb_array_elements(v_rows) with ordinality as expanded(item, ordinal)
        where expanded.ordinal <= v_limit
      )
      else v_rows
    end
  );
end;
$fn$;

revoke all on function public.admin_assistant_banner_directory(text, integer, boolean) from public, anon;
grant execute on function public.admin_assistant_banner_directory(text, integer, boolean) to authenticated;

notify pgrst, 'reload schema';
commit;
