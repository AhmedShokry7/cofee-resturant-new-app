-- Loyalty rewards must accept automatically priced bundles. A NULL
-- catalog.bundles.bundle_price means the component prices are the bundle price.
begin;

do $migration$
declare
  v_function record;
  v_definition text;
  v_matches integer;
  v_bundle_price_check constant text :=
    'and b\.bundle_price is not null[[:space:]]+and b\.bundle_price > 0';
  v_effective_price_check constant text := $replacement$
         and coalesce(
           b.bundle_price,
           (
             select sum(p.base_price * bi.quantity)
               from catalog.bundle_items bi
               join catalog.products p on p.id = bi.product_id
              where bi.bundle_id = b.id
           ),
           0
         ) > 0$replacement$;
begin
  for v_function in
    select signature, expected_matches
      from (values
        ('public.admin_loyalty_rewards()'::regprocedure, 1),
        ('public.admin_loyalty_reward_targets()'::regprocedure, 2),
        ('public.admin_save_loyalty_reward(jsonb)'::regprocedure, 1),
        ('public.admin_set_loyalty_reward_active(uuid,boolean)'::regprocedure, 1),
        ('loyalty.redeem_loyalty_reward(uuid,uuid)'::regprocedure, 1)
      ) as functions(signature, expected_matches)
  loop
    v_definition := pg_get_functiondef(v_function.signature);
    v_matches := regexp_count(v_definition, v_bundle_price_check);

    if v_matches <> v_function.expected_matches then
      raise exception
        'Unexpected automatic bundle price checks in %: expected %, found %',
        v_function.signature, v_function.expected_matches, v_matches;
    end if;

    v_definition := regexp_replace(
      v_definition,
      v_bundle_price_check,
      v_effective_price_check,
      'g'
    );

    if v_function.signature =
       'public.admin_loyalty_rewards()'::regprocedure then
      if position(
        '''target_price'', coalesce(p.base_price, b.bundle_price, pl.price, 0),'
        in v_definition
      ) = 0 then
        raise exception 'Could not find the loyalty reward target price field';
      end if;

      v_definition := replace(
        v_definition,
        '''target_price'', coalesce(p.base_price, b.bundle_price, pl.price, 0),',
        $target_price$
      'target_price', coalesce(
        p.base_price,
        b.bundle_price,
        (
          select sum(p2.base_price * bi.quantity)
            from catalog.bundle_items bi
            join catalog.products p2 on p2.id = bi.product_id
           where bi.bundle_id = b.id
        ),
        pl.price,
        0
      ),$target_price$
      );
    elsif v_function.signature =
          'public.admin_loyalty_reward_targets()'::regprocedure then
      if regexp_count(v_definition, '''price'', b.bundle_price,') <> 1 then
        raise exception 'Could not find the bundle target price field';
      end if;

      v_definition := replace(
        v_definition,
        '''price'', b.bundle_price,',
        $target_price$
            'price', coalesce(
              b.bundle_price,
              (
                select sum(p.base_price * bi.quantity)
                  from catalog.bundle_items bi
                  join catalog.products p on p.id = bi.product_id
                 where bi.bundle_id = b.id
              ),
              0
            ),$target_price$
      );
    end if;

    execute v_definition;
  end loop;
end
$migration$;

commit;
