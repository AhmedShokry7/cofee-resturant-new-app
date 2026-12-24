-- Scoped definition-only recovery; no business rows changed.
begin;
do $guard$
begin
  if md5(pg_get_functiondef('orders.upsert_cart_item(uuid,uuid,integer,text,uuid[],uuid)'::regprocedure)) <> '66103eda288e227eff28ae5647c0768b' then raise exception 'Review changed cart bundle function before rollback'; end if;
  if md5(pg_get_functiondef('orders.reprice_cart_before_moyasar_snapshot(uuid,boolean)'::regprocedure)) <> '3c86747b6aca051b339535aaa8a7da14' then raise exception 'Review changed cart bundle function before rollback'; end if;
end;
$guard$;
CREATE OR REPLACE FUNCTION orders.upsert_cart_item(p_branch_id uuid, p_product_id uuid, p_quantity integer DEFAULT 1, p_note text DEFAULT ''::text, p_option_value_ids uuid[] DEFAULT '{}'::uuid[], p_bundle_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(cart_item_id uuid, unit_price numeric, line_total numeric, item_count integer)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_uid          uuid := auth.uid();
  v_cart         uuid;
  v_price        numeric;
  v_avail        boolean;
  v_reason       text;
  v_item         uuid;
  v_line         numeric;
  v_count        integer;
  v_options_key  text;
  v_bundle_price numeric;
  v_total_weight numeric;
  v_weight       numeric;
  v_per_bundle   integer;
  v_allow_opts   boolean;
begin
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  if p_branch_id is null then
    raise exception 'branch required' using errcode = '23514';
  end if;
  if p_quantity is null or p_quantity < 1 then
    raise exception 'quantity must be at least 1' using errcode = '23514';
  end if;

  perform catalog.validate_product_option_selection(p_product_id, p_option_value_ids);

  v_options_key := coalesce(
    (
      select string_agg(d.value_id::text, ',' order by d.value_id::text)
        from unnest(coalesce(p_option_value_ids, '{}'::uuid[])) as d(value_id)
    ),
    ''
  );

  if p_bundle_id is not null then
    select b.bundle_price into v_bundle_price
      from catalog.bundles b
     where b.id = p_bundle_id
       and b.is_active
       and (b.starts_at is null or now() >= b.starts_at)
       and (b.ends_at   is null or now() <  b.ends_at);

    if not found then
      raise exception 'bundle % not found or not available', p_bundle_id
        using errcode = 'P0002';
    end if;

    if v_bundle_price is null or v_bundle_price <= 0 then
      raise exception 'bundle % has no price', p_bundle_id using errcode = '23514';
    end if;

    select bi.quantity, bi.allow_options
      into v_per_bundle, v_allow_opts
      from catalog.bundle_items bi
     where bi.bundle_id = p_bundle_id
       and bi.product_id = p_product_id;

    if not found then
      raise exception 'product % is not a component of bundle %',
        p_product_id, p_bundle_id using errcode = '23514';
    end if;

    if not v_allow_opts and v_options_key <> '' then
      raise exception 'bundle % component % does not allow options',
        p_bundle_id, p_product_id using errcode = '23514';
    end if;

    select coalesce(sum(p.base_price * bi.quantity), 0) into v_total_weight
      from catalog.bundle_items bi
      join catalog.products p on p.id = bi.product_id
     where bi.bundle_id = p_bundle_id;

    if v_total_weight <= 0 then
      raise exception 'bundle % has no priced components', p_bundle_id
        using errcode = '23514';
    end if;

    select p.base_price * bi.quantity into v_weight
      from catalog.bundle_items bi
      join catalog.products p on p.id = bi.product_id
     where bi.bundle_id = p_bundle_id
       and bi.product_id = p_product_id;

    v_price := round(v_bundle_price * v_weight / v_total_weight, 2)
               / v_per_bundle;
    v_price := round(v_price, 4);
    v_avail := true;

    if not exists (
      select 1
        from catalog.resolve_effective_price(
               p_branch_id, p_product_id, p_option_value_ids) r
       where r.is_available
    ) then
      raise exception 'product % is not available at this branch', p_product_id
        using errcode = '23514';
    end if;
  else
    select r.unit_price, r.is_available, r.unavailable_reason
      into v_price, v_avail, v_reason
      from catalog.resolve_effective_price(
             p_branch_id, p_product_id, p_option_value_ids) r;

    if not v_avail then
      raise exception 'product % is not available at this branch: %',
        p_product_id, coalesce(v_reason, 'unavailable') using errcode = '23514';
    end if;
  end if;

  v_cart := orders.get_or_create_cart(p_branch_id);

  insert into orders.cart_items
    (cart_id, product_id, quantity, note, options_key, unit_price, line_total, bundle_id)
  values
    (
      v_cart,
      p_product_id,
      least(p_quantity, 99),
      coalesce(p_note, ''),
      v_options_key,
      v_price,
      round(v_price * least(p_quantity, 99), 2),
      p_bundle_id
    )
  on conflict (cart_id, product_id, note, options_key, bundle_key) do update
    set quantity = least(orders.cart_items.quantity + excluded.quantity, 99),
        unit_price = excluded.unit_price,
        line_total = round(
          excluded.unit_price *
          least(orders.cart_items.quantity + excluded.quantity, 99),
          2
        )
  returning orders.cart_items.id into v_item;

  delete from orders.cart_item_options
   where orders.cart_item_options.cart_item_id = v_item;

  insert into orders.cart_item_options
    (cart_item_id, option_value_id, option_name_ar, option_name_en, price_delta)
  select v_item, ov.id, ov.name_ar, ov.name_en, ov.price_delta
    from catalog.option_values ov
   where ov.id = any(p_option_value_ids)
     and ov.is_active;

  perform orders.reprice_cart(v_cart, false);

  select ci.unit_price, ci.line_total into v_price, v_line
    from orders.cart_items ci
   where ci.id = v_item;

  select coalesce(sum(ci.quantity), 0)::integer into v_count
    from orders.cart_items ci
   where ci.cart_id = v_cart;

  return query select v_item, v_price, v_line, v_count;
end;
$function$

;
CREATE OR REPLACE FUNCTION orders.reprice_cart_before_moyasar_snapshot(p_cart_id uuid, p_strict boolean DEFAULT true)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_branch    uuid;
  v_group     uuid;
  v_bp        numeric;
  v_total     numeric;
  v_instances integer;
  v_catalog   integer;
  v_present   integer;
  v_cum       numeric;
  v_prev      numeric;
  v_share     numeric;
  v_deltas    numeric;
  v_line      record;
begin
  select c.branch_id into v_branch
    from orders.carts c
   where c.id = p_cart_id
     and c.user_id = auth.uid()
     and c.status = 'active';

  if not found then
    raise exception 'cart not found or not active' using errcode = 'P0002';
  end if;

  -- Standalone lines: catalogue price, availability enforced.
  for v_line in
    select ci.id, ci.product_id, ci.quantity
      from orders.cart_items ci
     where ci.cart_id = p_cart_id
       and ci.bundle_id is null
  loop
    declare
      v_ids    uuid[];
      v_price  numeric;
      v_avail  boolean;
      v_reason text;
    begin
      select coalesce(array_agg(cio.option_value_id), '{}'::uuid[])
        into v_ids
        from orders.cart_item_options cio
       where cio.cart_item_id = v_line.id;

      select r.unit_price, r.is_available, r.unavailable_reason
        into v_price, v_avail, v_reason
        from catalog.resolve_effective_price(
               v_branch, v_line.product_id, v_ids) r;

      if not coalesce(v_avail, false) then
        raise exception 'product % is not available at this branch: %',
          v_line.product_id, coalesce(v_reason, 'unavailable')
          using errcode = '23514';
      end if;

      update orders.cart_items
         set unit_price = v_price,
             line_total = round(v_price * v_line.quantity, 2)
       where id = v_line.id
         and (unit_price,line_total) is distinct from
             (v_price::numeric(12,4),round(v_price * v_line.quantity,2));
    end;
  end loop;

  -- Bundle groups: one bundle price per instance, allocated exactly.
  for v_group in
    select distinct ci.bundle_id
      from orders.cart_items ci
     where ci.cart_id = p_cart_id
       and ci.bundle_id is not null
  loop
    select b.bundle_price into v_bp
      from catalog.bundles b
     where b.id = v_group
       and b.is_active
       and (b.starts_at is null or now() >= b.starts_at)
       and (b.ends_at   is null or now() <  b.ends_at);

    if not found then
      raise exception 'bundle % is not available', v_group using errcode = '23514';
    end if;

    if v_bp is null or v_bp <= 0 then
      raise exception 'bundle % has no price', v_group using errcode = '23514';
    end if;

    select count(*) into v_catalog
      from catalog.bundle_items bi
     where bi.bundle_id = v_group;

    if v_catalog = 0 then
      raise exception 'bundle % has no components', v_group using errcode = '23514';
    end if;

    if exists (
      select 1
        from orders.cart_items ci
       where ci.cart_id = p_cart_id
         and ci.bundle_id = v_group
         and not exists (
           select 1 from catalog.bundle_items bi
            where bi.bundle_id = v_group and bi.product_id = ci.product_id
         )
    ) then
      raise exception 'cart line is not a component of bundle %', v_group
        using errcode = '23514';
    end if;

    select count(*)::integer, min(ci.quantity / bi.quantity)::integer
      into v_present, v_instances
      from orders.cart_items ci
      join catalog.bundle_items bi
        on bi.bundle_id = v_group and bi.product_id = ci.product_id
     where ci.cart_id = p_cart_id
       and ci.bundle_id = v_group;

    if v_present <> v_catalog
       or v_instances is null
       or v_instances < 1
       or exists (
         select 1
           from orders.cart_items ci
           join catalog.bundle_items bi
             on bi.bundle_id = v_group and bi.product_id = ci.product_id
          where ci.cart_id = p_cart_id
            and ci.bundle_id = v_group
            and ci.quantity <> bi.quantity * v_instances
       ) then
      if p_strict then
        raise exception 'bundle % is incomplete or has inconsistent quantities',
          v_group using errcode = '23514';
      else
        continue;
      end if;
    end if;

    if exists (
      select 1
        from orders.cart_items ci
        join catalog.bundle_items bi
          on bi.bundle_id = v_group and bi.product_id = ci.product_id
       where ci.cart_id = p_cart_id
         and ci.bundle_id = v_group
         and bi.allow_options = false
         and ci.options_key <> ''
    ) then
      raise exception 'bundle % component options are not allowed', v_group
        using errcode = '23514';
    end if;

    select sum(p.base_price * bi.quantity) into v_total
      from catalog.bundle_items bi
      join catalog.products p on p.id = bi.product_id
     where bi.bundle_id = v_group;

    if v_total is null or v_total <= 0 then
      raise exception 'bundle % has no priced components', v_group
        using errcode = '23514';
    end if;

    v_cum := 0;
    v_prev := 0;

    for v_line in
      select ci.id, ci.quantity, ci.product_id, p.base_price * bi.quantity as weight
        from orders.cart_items ci
        join catalog.bundle_items bi
          on bi.bundle_id = v_group and bi.product_id = ci.product_id
        join catalog.products p on p.id = ci.product_id
       where ci.cart_id = p_cart_id
         and ci.bundle_id = v_group
       order by bi.sort_order, bi.product_id
    loop
      v_cum := v_cum + v_line.weight;
      v_share := round(v_bp * v_instances * v_cum / v_total, 2) - v_prev;
      v_prev := v_prev + v_share;

      select coalesce(sum(catalog.option_value_delta(v_line.product_id, ov.id)), 0)
        into v_deltas
        from orders.cart_item_options cio
        join catalog.option_values ov on ov.id = cio.option_value_id
       where cio.cart_item_id = v_line.id;

      update orders.cart_items
         set unit_price = v_share / v_line.quantity + v_deltas,
             line_total = round(v_share + v_deltas * v_line.quantity, 2)
       where id = v_line.id
         and (unit_price,line_total) is distinct from
             ((v_share / v_line.quantity + v_deltas)::numeric(12,4),
              round(v_share + v_deltas * v_line.quantity,2));
    end loop;

    if v_prev <> round(v_bp * v_instances, 2) then
      raise exception 'bundle % allocation drift: % vs %',
        v_group, v_prev, round(v_bp * v_instances, 2)
        using errcode = '23514';
    end if;
  end loop;
end;
$function$

;
commit;
