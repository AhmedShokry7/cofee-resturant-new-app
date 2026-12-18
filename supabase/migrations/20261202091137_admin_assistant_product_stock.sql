-- Forward-only release for the owner-authorized AI assistant implementation.

-- Read branch stock for products resolved by an earlier performance query.
-- Additive only; not applied to a Supabase project in this workspace session.
create or replace function public.admin_assistant_product_stock(
  p_product_ids uuid[],
  p_branch_id uuid
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_ids uuid[];
  v_branch jsonb;
begin
  if not identity.is_staff()
     or not identity.has_permission('inventory.read') then
    raise exception 'missing permission: inventory.read' using errcode = '42501';
  end if;
  if p_branch_id is null or not identity.can_manage_branch(p_branch_id) then
    raise exception 'branch out of scope' using errcode = '42501';
  end if;
  if p_product_ids is null
     or cardinality(p_product_ids) < 1
     or cardinality(p_product_ids) > 30 then
    raise exception 'invalid product list' using errcode = '22023';
  end if;
  select array_agg(distinct id) into v_ids from unnest(p_product_ids) as ids(id);

  select jsonb_build_object('id', b.id, 'name_ar', b.name_ar, 'name_en', b.name_en)
    into v_branch
    from core.branches b
   where b.id = p_branch_id;
  if v_branch is null then
    raise exception 'branch not found' using errcode = '22023';
  end if;

  return jsonb_build_object(
    'branch', v_branch,
    'products', coalesce((
      select jsonb_agg(jsonb_build_object(
        'product_id', p.id,
        'name_ar', p.name_ar,
        'name_en', p.name_en,
        'sku', p.sku,
        'is_active', p.is_active,
        'tracked', stock.variant_rows > 0,
        'stock_basis', 'all_variants_combined',
        'quantity_on_hand', case when stock.variant_rows > 0 then stock.quantity_on_hand else null end,
        'quantity_reserved', case when stock.variant_rows > 0 then stock.quantity_reserved else null end,
        'available_quantity', case when stock.variant_rows > 0 then stock.quantity_on_hand - stock.quantity_reserved else null end,
        'reorder_level', case when stock.variant_rows > 0 then stock.reorder_level else null end,
        'status', case
          when stock.variant_rows is null or stock.variant_rows = 0 then 'untracked'
          when stock.quantity_on_hand <= 0 then 'out'
          when stock.quantity_on_hand - stock.quantity_reserved <= stock.reorder_level then 'low'
          else 'ok'
        end
      ) order by p.name_ar, p.name_en)
        from catalog.products p
        left join lateral (
          select count(*)::int as variant_rows,
                 sum(bs.quantity_on_hand)::bigint as quantity_on_hand,
                 sum(bs.quantity_reserved)::bigint as quantity_reserved,
                 sum(bs.reorder_level)::bigint as reorder_level
            from inventory.branch_stock bs
           where bs.product_id = p.id
             and bs.branch_id = p_branch_id
        ) stock on true
       where p.id = any(v_ids)
    ), '[]'::jsonb)
  );
end;
$fn$;

comment on function public.admin_assistant_product_stock(uuid[], uuid) is
  'Reads sellable product stock for a single caller-authorized branch, summing tracked variants. Products with no stock rows are reported as untracked, matching checkout behavior.';
revoke all on function public.admin_assistant_product_stock(uuid[], uuid) from public, anon;
grant execute on function public.admin_assistant_product_stock(uuid[], uuid) to authenticated;

notify pgrst, 'reload schema';
