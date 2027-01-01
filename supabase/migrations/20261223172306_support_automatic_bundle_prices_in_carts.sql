-- NULL bundle_price already means automatic component pricing in the catalog
-- and loyalty contracts. Cart save/reprice must honor that same contract.
-- Explicit zero/negative prices remain invalid. No business rows are updated.
begin;

do $migration$
declare
  target record;
  definition text;
  anchor text;
  replacement text;
  weight_expression text;
begin
  for target in
    select * from (values
      ('orders.upsert_cart_item(uuid,uuid,integer,text,uuid[],uuid)',
       array['843acaa1f2f649cfff31862690e2ba2b', 'c0f347700f623659729b94de75072573'],
       'v_bundle_price', 'p_branch_id', 'p_bundle_id'),
      ('orders.reprice_cart_before_moyasar_snapshot(uuid,boolean)',
       array['060a0e4355972867a50bbf7b63ef64d8'],
       'v_bp', 'v_branch', 'v_group')
    ) as targets(signature, expected_hashes, variable_name, branch_expression, bundle_expression)
  loop
    definition := pg_get_functiondef(target.signature::regprocedure);
    if md5(definition) <> all(target.expected_hashes) then
      raise exception 'Review current automatic bundle price function before migration: %',
        target.signature;
    end if;
    anchor := format('select b.bundle_price into %s', target.variable_name);
    if (length(definition) - length(replace(definition, anchor, '')))
         / length(anchor) <> 1 then
      raise exception 'Unexpected bundle price lookup in %', target.signature;
    end if;
    replacement := format($price$
select coalesce(
      b.bundle_price,
      (select case when bool_and(coalesce(component_price.is_available, false)
                                 and component_price.unit_price is not null
                                 and component_price.unit_price >= 0)
                   then sum(component_price.unit_price * bi.quantity) end
         from catalog.bundle_items bi
         left join lateral catalog.resolve_product_base_price(%s, bi.product_id)
           component_price on true
        where bi.bundle_id = b.id)
    ) into %s$price$, target.branch_expression, target.variable_name);
    definition := replace(definition, anchor, replacement);

    -- Automatic bundles retain each component's current branch price, including
    -- branch overrides/discounts. Keep the existing explicit-price allocation.
    if regexp_count(definition, 'p\.base_price \* bi\.quantity') <> 2 then
      raise exception 'Unexpected bundle allocation weights in %', target.signature;
    end if;
    weight_expression := format($weight$(case when exists (
      select 1 from catalog.bundles automatic_bundle
       where automatic_bundle.id = %s and automatic_bundle.bundle_price is null
    ) then component_base.unit_price else p.base_price end) * bi.quantity$weight$,
      target.bundle_expression);
    definition := replace(definition, 'p.base_price * bi.quantity', weight_expression);
    definition := replace(definition,
      'join catalog.products p on p.id = bi.product_id',
      format('join catalog.products p on p.id = bi.product_id
      left join lateral catalog.resolve_product_base_price(%s, p.id) component_base on true',
        target.branch_expression));
    definition := replace(definition,
      'join catalog.products p on p.id = ci.product_id',
      format('join catalog.products p on p.id = ci.product_id
        left join lateral catalog.resolve_product_base_price(%s, p.id) component_base on true',
        target.branch_expression));
    execute definition;
  end loop;
end;
$migration$;

commit;
