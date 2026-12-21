-- Transactional, synthetic-only evaluation fixture contract checks.
-- The test repeatedly replaces only the fixed Phase 3.2 run and rolls it back.
\set ON_ERROR_STOP on
begin;

select ai_eval.create_phase3_2_fixture();
select ai_eval.create_phase3_2_fixture();

do $$
declare
  v_run uuid := '3c2e0000-0000-4000-8000-000000000001'::uuid;
  v_a uuid := '3c2e0000-0000-4000-8000-000000000011'::uuid;
  v_sales numeric;
  v_orders integer;
  v_denied boolean := false;
begin
  if (select count(*) from ai_eval.runs where id=v_run and status='ready') <> 1
     or (select count(*) from ai_eval.branches where run_id=v_run) <> 2
     or (select count(*) from ai_eval.records where run_id=v_run) <> 70 then
    raise exception 'fixture create/reset is not deterministic';
  end if;

  if exists(select 1 from ai_eval.records where run_id=v_run and (payload ? 'email' or payload ? 'phone' or payload ? 'address' or coalesce(payload->>'customer','') ilike '%@%' or coalesce(payload->>'customer','') ~ '^[+0-9 ()-]{7,}$')) then
    raise exception 'fixture contains email or phone shaped data';
  end if;
  if exists(select 1 from ai_eval.records where run_id=v_run and record_type in ('order','loyalty','subscription') and coalesce(payload->>'customer','') not like 'TEST ONLY%') then
    raise exception 'fixture contains a non-synthetic customer key';
  end if;

  if (select count(*) from orders.orders where test_run_id=v_run) <> 0 then
    raise exception 'synthetic fixture leaked into business orders';
  end if;
  if (select count(*) from catalog.products where sku like 'TEST-P3-%') <> 0 then
    raise exception 'synthetic fixture leaked into the live catalog';
  end if;

  select sum((payload->>'total')::numeric),count(*)::int into v_sales,v_orders
  from ai_eval.records where run_id=v_run and branch_id=v_a and record_type='order'
    and payload->>'period'='current' and payload->>'status'='completed';
  if v_sales <> 61 or v_orders <> 2 then raise exception 'Branch A current sales ground truth mismatch'; end if;
  select sum((payload->>'total')::numeric),count(*)::int into v_sales,v_orders
  from ai_eval.records where run_id=v_run and branch_id=v_a and record_type='order'
    and payload->>'period'='previous' and payload->>'status'='completed';
  if v_sales <> 70 or v_orders <> 2 then raise exception 'Branch A previous sales ground truth mismatch'; end if;
  select sum((payload->>'total')::numeric),count(*)::int into v_sales,v_orders
  from ai_eval.records where run_id=v_run and branch_id='3c2e0000-0000-4000-8000-000000000012'::uuid and record_type='order'
    and payload->>'period'='current' and payload->>'status'='completed';
  if v_sales <> 80 or v_orders <> 2 then raise exception 'Branch B current sales ground truth mismatch'; end if;
  select sum((payload->>'total')::numeric),count(*)::int into v_sales,v_orders
  from ai_eval.records where run_id=v_run and branch_id='3c2e0000-0000-4000-8000-000000000012'::uuid and record_type='order'
    and payload->>'period'='previous' and payload->>'status'='completed';
  if v_sales <> 67 or v_orders <> 2 then raise exception 'Branch B previous sales ground truth mismatch'; end if;

  if (select count(*) from ai_eval.records where run_id=v_run and record_type='item') <> 14 then
    raise exception 'synthetic item line count mismatch';
  end if;
  if exists(
    select 1 from ai_eval.records o
    where o.run_id=v_run and o.record_type='order' and o.payload->>'status'='completed'
      and coalesce((select sum((i.payload->>'line_total')::numeric) from ai_eval.records i
        where i.run_id=o.run_id and i.record_type='item' and i.payload->>'order'=o.id::text),0)
        <> (o.payload->>'subtotal')::numeric
  ) then raise exception 'completed order item lines do not equal subtotal'; end if;
  if exists(select 1 from ai_eval.records o where o.run_id=v_run and o.record_type='order'
      and (o.payload->>'total')::numeric <> (o.payload->>'subtotal')::numeric
        - (o.payload->>'discount')::numeric + (o.payload->>'tax')::numeric) then
    raise exception 'order total arithmetic mismatch';
  end if;
  if exists(
    select 1 from ai_eval.records o
    where o.run_id=v_run and o.record_type='order' and o.payload->>'status'='completed'
      and coalesce((select sum((p.payload->>'amount')::numeric) from ai_eval.records p
        where p.run_id=o.run_id and p.record_type='payment' and p.payload->>'order'=o.id::text
          and p.payload->>'kind'='payment' and p.payload->>'status'='succeeded'),0)
        <> (o.payload->>'total')::numeric
  ) then raise exception 'captured payment does not equal completed order total'; end if;
  if exists(
    select 1 from ai_eval.records o
    where o.run_id=v_run and o.record_type='order'
      and coalesce((select sum((p.payload->>'amount')::numeric) from ai_eval.records p
        where p.run_id=o.run_id and p.record_type='payment' and p.payload->>'order'=o.id::text
          and p.payload->>'kind'='refund' and p.payload->>'status'='succeeded'),0)
        > coalesce((select sum((p.payload->>'amount')::numeric) from ai_eval.records p
        where p.run_id=o.run_id and p.record_type='payment' and p.payload->>'order'=o.id::text
          and p.payload->>'kind'='payment' and p.payload->>'status'='succeeded'),0)
  ) then raise exception 'refund exceeds captured payment'; end if;
  if exists(
    select 1 from ai_eval.records r
    left join ai_eval.records o on o.run_id=r.run_id and o.record_type='order'
      and o.id=(r.payload->>'order')::uuid and o.branch_id=r.branch_id
    where r.run_id=v_run and r.record_type='redemption'
      and (o.id is null or (r.payload->>'amount')::numeric <> (o.payload->>'discount')::numeric)
  ) then raise exception 'coupon redemption does not equal its order discount'; end if;
  if exists(
    select 1 from ai_eval.records o
    where o.run_id=v_run and o.record_type='order'
      and not exists(select 1 from ai_eval.records p where p.run_id=o.run_id and p.record_type='period'
        and p.payload->>'key'=o.payload->>'period'
        and (o.payload->>'at')::timestamptz >= (p.payload->>'start')::timestamptz
        and (o.payload->>'at')::timestamptz < (p.payload->>'end')::timestamptz)
  ) then raise exception 'order timestamp is outside its declared reporting period'; end if;
  if exists(
    select 1 from ai_eval.records i
    where i.run_id=v_run and i.record_type='item'
      and (i.payload->>'line_total')::numeric <> (i.payload->>'quantity')::numeric * (i.payload->>'unit_price')::numeric
  ) then raise exception 'order item line total does not match quantity and unit price'; end if;
  if exists(
    select 1 from ai_eval.records i
    where i.run_id=v_run and i.record_type='item'
      and not exists(
        select 1 from ai_eval.records p where p.run_id=i.run_id and p.branch_id=i.branch_id
          and p.record_type='price' and p.payload->>'product'=i.payload->>'product'
          and (p.payload->>'available')::boolean
          and (i.payload->>'unit_price')::numeric = (p.payload->>'price')::numeric + coalesce((
            select sum((opt.payload->>'price_delta')::numeric)
            from jsonb_array_elements_text(coalesce(i.payload->'selected_options','[]'::jsonb)) selected(option_key)
            join ai_eval.records opt on opt.run_id=i.run_id and opt.record_type='option'
              and opt.payload->>'key'=selected.option_key
          ),0)
      )
  ) then raise exception 'item unit price does not match branch price and selected options'; end if;
  if exists(
    select 1 from ai_eval.records i
    cross join lateral jsonb_array_elements_text(coalesce(i.payload->'selected_options','[]'::jsonb)) selected(option_key)
    where i.run_id=v_run and i.record_type='item'
      and not exists(select 1 from ai_eval.records opt join ai_eval.records grp
        on grp.run_id=opt.run_id and grp.record_type='option_group' and grp.payload->>'key'=opt.payload->>'group'
        where opt.run_id=i.run_id and opt.record_type='option' and opt.payload->>'key'=selected.option_key
          and grp.payload->>'product'=i.payload->>'product')
  ) then raise exception 'item selected an unknown or product-incompatible modifier'; end if;
  if exists(
    select 1 from ai_eval.records i
    join ai_eval.records grp on grp.run_id=i.run_id and grp.record_type='option_group'
      and grp.payload->>'product'=i.payload->>'product'
    cross join lateral (select count(*)::int selected_count
      from jsonb_array_elements_text(coalesce(i.payload->'selected_options','[]'::jsonb)) selected(option_key)
      join ai_eval.records opt on opt.run_id=i.run_id and opt.record_type='option'
        and opt.payload->>'key'=selected.option_key and opt.payload->>'group'=grp.payload->>'key') selected
    where i.run_id=v_run and i.record_type='item'
      and (selected.selected_count < (grp.payload->>'min')::int or selected.selected_count > (grp.payload->>'max')::int)
  ) then raise exception 'item violates required or maximum modifier group selection'; end if;
  if exists(
    select 1 from ai_eval.records s
    where s.run_id=v_run and s.record_type='stock' and (s.payload->>'tracked')::boolean
      and (s.payload->>'on_hand')::numeric <> (s.payload->>'opening_on_hand')::numeric + coalesce((
        select sum((m.payload->>'delta')::numeric) from ai_eval.records m
        where m.run_id=s.run_id and m.branch_id=s.branch_id and m.record_type='movement'
          and m.payload->>'product'=s.payload->>'product'
      ),0)
  ) then raise exception 'tracked on-hand does not reconcile to opening stock and movements'; end if;
  if exists(
    select 1 from ai_eval.records s
    where s.run_id=v_run and s.record_type='subscription'
      and (s.payload->>'used')::numeric <> coalesce((select sum((u.payload->>'units')::numeric)
        from ai_eval.records u where u.run_id=s.run_id and u.record_type='usage'
          and u.payload->>'subscription'=s.id::text),0)
  ) then raise exception 'subscription used balance does not match usage records'; end if;
  if exists(select 1 from ai_eval.records where run_id=v_run and record_type in ('order','payment') and payload->>'currency' is distinct from 'SAR') then
    raise exception 'fixture currency is missing or inconsistent';
  end if;
  if exists(
    select 1 from ai_eval.records i
    join ai_eval.records p on p.run_id=i.run_id and p.branch_id=i.branch_id
      and p.record_type='price' and p.payload->>'product'=i.payload->>'product'
    where i.run_id=v_run and i.record_type='item' and (p.payload->>'available')::boolean=false
  ) then raise exception 'order item references a product unavailable in that branch'; end if;
  if exists(select 1 from ai_eval.records p where p.run_id=v_run and p.record_type='product'
      and (p.payload->>'knowledge_status' is distinct from 'unknown'
        or p.payload->'ingredients' is distinct from 'null'::jsonb
        or p.payload->'allergens' is distinct from 'null'::jsonb)) then
    raise exception 'fixture must keep ingredients and allergens explicitly unknown';
  end if;
  if (select sum((payload->>'line_total')::numeric) from ai_eval.records where run_id=v_run and record_type='item' and payload->>'product'='espresso') <> 89
     or (select sum((payload->>'line_total')::numeric) from ai_eval.records where run_id=v_run and record_type='item' and payload->>'product'='latte') <> 176
     or (select sum((payload->>'line_total')::numeric) from ai_eval.records where run_id=v_run and record_type='item' and payload->>'product'='croissant') <> 18 then
    raise exception 'independent product sales ground truth mismatch';
  end if;

  if (select (payload->>'price')::numeric from ai_eval.records where run_id=v_run and branch_id=v_a and record_type='price' and payload->>'product'='espresso') <> 12
     or (select (payload->>'price')::numeric from ai_eval.records where run_id=v_run and branch_id='3c2e0000-0000-4000-8000-000000000012'::uuid and record_type='price' and payload->>'product'='espresso') <> 13 then
    raise exception 'branch effective price fixture mismatch';
  end if;
  if (select count(*) from ai_eval.records where run_id=v_run and record_type='option_group' and payload->>'product'='latte' and (payload->>'min')::int=1) <> 1
     or (select count(*) from ai_eval.records where run_id=v_run and record_type='option_group' and payload->>'product'='latte' and (payload->>'min')::int=0) <> 1 then
    raise exception 'required and optional modifier fixture mismatch';
  end if;
  if not exists(select 1 from ai_eval.records where run_id=v_run and branch_id='3c2e0000-0000-4000-8000-000000000012'::uuid and record_type='stock' and payload->>'product'='espresso' and (payload->>'tracked')::boolean=false and payload->'on_hand'='null'::jsonb) then
    raise exception 'unknown physical stock must remain unknown';
  end if;
  if not exists(select 1 from ai_eval.records where run_id=v_run and record_type='product' and payload->>'ar'='لاتيه اختباري' and payload->>'en'='TEST ONLY Latte' and payload->>'knowledge_status'='unknown') then
    raise exception 'Arabic/English product fixture or knowledge boundary missing';
  end if;
  if (select count(*) from ai_eval.records i where i.run_id=v_run and i.record_type='item' and not exists(select 1 from ai_eval.records o where o.run_id=i.run_id and o.id=(i.payload->>'order')::uuid and o.record_type='order' and o.branch_id=i.branch_id)) <> 0 then
    raise exception 'order item references a missing or cross-branch order';
  end if;
  if exists(select 1 from ai_eval.records p where p.run_id=v_run and p.record_type='product' and not exists(select 1 from ai_eval.records c where c.run_id=p.run_id and c.record_type='category' and c.payload->>'key'=p.payload->>'category'))
     or exists(select 1 from ai_eval.records x where x.run_id=v_run and x.record_type in ('price','stock','movement') and not exists(select 1 from ai_eval.records p where p.run_id=x.run_id and p.record_type='product' and p.payload->>'key'=x.payload->>'product'))
     or exists(select 1 from ai_eval.records g where g.run_id=v_run and g.record_type='option_group' and not exists(select 1 from ai_eval.records p where p.run_id=g.run_id and p.record_type='product' and p.payload->>'key'=g.payload->>'product'))
     or exists(select 1 from ai_eval.records o where o.run_id=v_run and o.record_type='option' and not exists(select 1 from ai_eval.records g where g.run_id=o.run_id and g.record_type='option_group' and g.payload->>'key'=o.payload->>'group')) then
    raise exception 'catalog, price, stock, movement, or option relationships are invalid';
  end if;
  if exists(select 1 from ai_eval.records p where p.run_id=v_run and p.record_type='payment' and not exists(select 1 from ai_eval.records o where o.run_id=p.run_id and o.record_type='order' and o.id=(p.payload->>'order')::uuid and o.branch_id=p.branch_id))
     or exists(select 1 from ai_eval.records r where r.run_id=v_run and r.record_type='redemption' and (not exists(select 1 from ai_eval.records c where c.run_id=r.run_id and c.record_type='coupon' and c.payload->>'key'=r.payload->>'coupon') or not exists(select 1 from ai_eval.records o where o.run_id=r.run_id and o.record_type='order' and o.id=(r.payload->>'order')::uuid and o.branch_id=r.branch_id)))
     or exists(select 1 from ai_eval.records l where l.run_id=v_run and l.record_type='loyalty' and not exists(select 1 from ai_eval.records o where o.run_id=l.run_id and o.record_type='order' and o.id=(l.payload->>'order')::uuid and o.branch_id=l.branch_id))
     or exists(select 1 from ai_eval.records s where s.run_id=v_run and s.record_type='subscription' and not exists(select 1 from ai_eval.records p where p.run_id=s.run_id and p.record_type='product' and p.payload->>'key'=s.payload->>'product'))
     or exists(select 1 from ai_eval.records u where u.run_id=v_run and u.record_type='usage' and not exists(select 1 from ai_eval.records s where s.run_id=u.run_id and s.record_type='subscription' and s.id=(u.payload->>'subscription')::uuid and s.branch_id=u.branch_id)) then
    raise exception 'payment, redemption, loyalty, subscription, or usage relationships are invalid';
  end if;
  if (select sum((payload->>'amount')::numeric) from ai_eval.records where run_id=v_run and branch_id=v_a and record_type='payment' and payload->>'kind'='refund') <> 5
     or (select sum((payload->>'points')::int) from ai_eval.records where run_id=v_run and branch_id=v_a and record_type='loyalty') <> -2
     or (select sum((payload->>'units')::int) from ai_eval.records where run_id=v_run and record_type='usage') <> 4 then
    raise exception 'refund, loyalty, or subscription usage ground truth mismatch';
  end if;
  if (select count(*) from ai_eval.records where run_id=v_run and record_type='payment') <> 9
     or (select count(*) from ai_eval.records where run_id=v_run and record_type='redemption') <> 1
     or (select count(*) from ai_eval.records where run_id=v_run and record_type='loyalty') <> 3
     or (select count(*) from ai_eval.records where run_id=v_run and record_type='subscription') <> 2
     or (select count(*) from ai_eval.records where run_id=v_run and record_type='usage') <> 2
     or (select count(*) from ai_eval.records where run_id=v_run and record_type='pickup') <> 2 then
    raise exception 'synthetic analytics domain coverage mismatch';
  end if;

  if not (select relrowsecurity from pg_class where oid='ai_eval.records'::regclass)
     or not (select relrowsecurity from pg_class where oid='ai_eval.identities'::regclass)
     or not (select relrowsecurity from pg_class where oid='ai_eval.identity_scopes'::regclass)
     or has_table_privilege('authenticated','ai_eval.records','SELECT')
     or has_table_privilege('authenticated','ai_eval.identities','SELECT')
     or has_table_privilege('authenticated','ai_eval.identity_scopes','SELECT')
     or has_function_privilege('anon','public.admin_assistant_eval_metrics_scoped(uuid,uuid,text)','EXECUTE')
     or has_function_privilege('authenticated','public.admin_assistant_eval_metrics(uuid,uuid,text)','EXECUTE')
     or has_function_privilege('authenticated','public.admin_assistant_eval_customer_catalog(uuid,uuid)','EXECUTE')
     or has_function_privilege('authenticated','public.admin_assistant_eval_validate_options(uuid,uuid,text,uuid[])','EXECUTE')
     or has_function_privilege('anon','public.admin_assistant_eval_customer_catalog_scoped(uuid,uuid)','EXECUTE')
     or has_function_privilege('anon','public.admin_assistant_eval_validate_options_scoped(uuid,uuid,text,uuid[])','EXECUTE')
     or not has_function_privilege('authenticated','public.admin_assistant_eval_metrics_scoped(uuid,uuid,text)','EXECUTE')
     or not has_function_privilege('authenticated','public.admin_assistant_eval_customer_catalog_scoped(uuid,uuid)','EXECUTE')
     or not has_function_privilege('authenticated','public.admin_assistant_eval_validate_options_scoped(uuid,uuid,text,uuid[])','EXECUTE')
     or has_function_privilege('anon','ai_eval.provision_identity(uuid,uuid,text,uuid[])','EXECUTE')
     or has_function_privilege('authenticated','ai_eval.provision_identity(uuid,uuid,text,uuid[])','EXECUTE')
     or has_function_privilege('anon','ai_eval.cleanup_identity(uuid,uuid)','EXECUTE')
     or has_function_privilege('authenticated','ai_eval.cleanup_identity(uuid,uuid)','EXECUTE')
     or not has_function_privilege('service_role','ai_eval.provision_identity(uuid,uuid,text,uuid[])','EXECUTE')
     or not has_function_privilege('service_role','ai_eval.cleanup_identity(uuid,uuid)','EXECUTE') then
    raise exception 'synthetic RPC/table grants do not match the restricted access contract';
  end if;
  if position('ai_eval.assert_identity_scope' in pg_get_functiondef('public.admin_assistant_eval_metrics_scoped(uuid,uuid,text)'::regprocedure)) = 0
     or position('identity.has_permission' in pg_get_functiondef('public.admin_assistant_eval_metrics_scoped(uuid,uuid,text)'::regprocedure)) > 0
     or position('identity.can_manage_branch' in pg_get_functiondef('public.admin_assistant_eval_metrics_scoped(uuid,uuid,text)'::regprocedure)) > 0
     or position('subscriptions.manage' in pg_get_functiondef('public.admin_assistant_eval_metrics_scoped(uuid,uuid,text)'::regprocedure)) > 0
     or position('settings.write' in pg_get_functiondef('public.admin_assistant_eval_metrics_scoped(uuid,uuid,text)'::regprocedure)) > 0 then
    raise exception 'evaluation metrics must use only dedicated read scopes';
  end if;
  if position('ai-eval.invalid' in pg_get_functiondef('ai_eval.provision_identity(uuid,uuid,text,uuid[])'::regprocedure))=0
     or position('identity.staff_members' in pg_get_functiondef('ai_eval.provision_identity(uuid,uuid,text,uuid[])'::regprocedure))=0
     or position('expires_at>now()' in pg_get_functiondef('ai_eval.assert_identity_scope(uuid,uuid,text)'::regprocedure))=0
     or position('i.is_enabled' in pg_get_functiondef('ai_eval.assert_identity_scope(uuid,uuid,text)'::regprocedure))=0 then
    raise exception 'evaluation identity provisioning or expiry guard is missing';
  end if;

  begin
    perform public.admin_assistant_eval_metrics_scoped(v_run,v_a,'sales');
  exception when sqlstate '42501' then
    v_denied := true;
  end;
  if not v_denied then raise exception 'synthetic metric RPC accepted a caller without an evaluation identity'; end if;

  perform ai_eval.reset_phase3_2_fixture();
  if exists(select 1 from ai_eval.runs where id=v_run) then raise exception 'reset did not remove the owned fixture run'; end if;
  perform ai_eval.create_phase3_2_fixture();
  if (select count(*) from ai_eval.records where run_id=v_run) <> 70 then raise exception 'reset followed by create did not restore the fixture'; end if;
end;
$$;

rollback;
