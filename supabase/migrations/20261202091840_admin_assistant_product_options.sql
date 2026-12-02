-- Forward-only release for the owner-authorized AI assistant implementation.

-- Read-only, permission-checked product modifier lookup for the admin agent.
-- Uses the same effective option-group resolver as menu pricing and checkout.
create or replace function public.admin_assistant_product_options(
  p_product_id uuid
) returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_product record;
  v_groups jsonb;
  v_group_count integer;
  v_value_count integer;
  v_truncated boolean;
begin
  if not identity.is_staff()
     or not identity.has_permission('catalog.product.write') then
    raise exception 'missing permission: catalog.product.write' using errcode = '42501';
  end if;
  if p_product_id is null then
    raise exception 'product id is required' using errcode = '22023';
  end if;

  select p.id, p.name_ar, p.name_en, p.base_price,
         c.name_ar as category_name_ar, c.name_en as category_name_en
    into v_product
    from catalog.products p
    left join catalog.categories c on c.id = p.category_id
   where p.id = p_product_id and p.archived_at is null;
  if not found then
    raise exception 'product not found' using errcode = '22023';
  end if;

  select count(*)::integer into v_group_count
    from catalog.effective_product_option_groups(p_product_id) e
    join catalog.option_groups g on g.id = e.group_id and g.is_active;
  select count(ov.id)::integer into v_value_count
    from catalog.effective_product_option_groups(p_product_id) e
    join catalog.option_groups g on g.id = e.group_id and g.is_active
    left join catalog.option_values ov on ov.group_id = g.id and ov.is_active;
  select coalesce(v_group_count > 10 or exists (
    select 1
      from catalog.effective_product_option_groups(p_product_id) e
      join catalog.option_groups g on g.id = e.group_id and g.is_active
      join catalog.option_values ov on ov.group_id = g.id and ov.is_active
     group by g.id
    having count(*) > 10
  ), false) into v_truncated;

  select coalesce(jsonb_agg(
    jsonb_build_object(
      'id', g.id,
      'code', g.code,
      'name_ar', g.name_ar,
      'name_en', g.name_en,
      'selection_type', g.selection_type,
      'min_select', g.min_select,
      'max_select', g.max_select,
      'is_required', e.is_required,
      'sort_order', e.sort_order,
      'values', coalesce((
        select jsonb_agg(jsonb_build_object(
          'id', ov.id,
          'name_ar', ov.name_ar,
          'name_en', ov.name_en,
          'short_label', ov.short_label,
          'price_delta', coalesce(pvp.price_delta, ov.price_delta),
          'is_price_override', pvp.product_id is not null,
          'is_default', ov.is_default,
          'sort_order', ov.sort_order
        ) order by ov.sort_order, ov.name_en)
          from (
            select o.* from catalog.option_values o
             where o.group_id = g.id and o.is_active
             order by o.sort_order, o.name_en
             limit 10
          ) ov
          left join catalog.product_option_value_pricing pvp
            on pvp.product_id = p_product_id and pvp.value_id = ov.id
      ), '[]'::jsonb)
    ) order by e.sort_order, g.sort_order, g.name_en
  ), '[]'::jsonb) into v_groups
    from (
      select effective.* from catalog.effective_product_option_groups(p_product_id) effective
       order by effective.sort_order, effective.group_id
       limit 10
    ) e
    join catalog.option_groups g on g.id = e.group_id and g.is_active;

  return jsonb_build_object(
    'product', jsonb_build_object(
      'id', v_product.id,
      'name_ar', v_product.name_ar,
      'name_en', v_product.name_en,
      'base_price', v_product.base_price,
      'category_name_ar', v_product.category_name_ar,
      'category_name_en', v_product.category_name_en
    ),
    'groups', v_groups,
    'group_count', v_group_count,
    'value_count', v_value_count,
    'truncated', v_truncated
  );
end;
$fn$;

revoke all on function public.admin_assistant_product_options(uuid) from public, anon;
grant execute on function public.admin_assistant_product_options(uuid) to authenticated;

comment on function public.admin_assistant_product_options(uuid) is
  'Returns active modifier groups and values effective for one product using catalog.effective_product_option_groups; requires staff catalog write permission.';
