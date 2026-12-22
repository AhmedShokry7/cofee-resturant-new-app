-- Compare the exact collection of price-free lines. Matching every submitted
-- row by EXISTS let two copies of one row stand in for two different rows.
begin;

create or replace function orders.cart_lines_match(p_cart_id uuid, p_lines jsonb)
returns boolean
language plpgsql stable security definer set search_path = ''
as $fn$
begin
  if p_cart_id is null or jsonb_typeof(p_lines) is distinct from 'array' then
    return false;
  end if;
  if jsonb_array_length(p_lines) <> (
    select count(*) from orders.cart_items ci where ci.cart_id = p_cart_id
  ) then
    return false;
  end if;
  -- With equal cardinalities a single EXCEPT ALL suffices. Preserve duplicate
  -- quantities and compare options independently of the client's sort order.
  return not exists (
    select (e.line->>'product_id')::uuid, (e.line->>'quantity')::integer,
           coalesce(e.line->>'note',''), nullif(e.line->>'bundle_id','')::uuid,
           array(select x.value::uuid
                   from jsonb_array_elements_text(e.line->'option_value_ids') x(value)
                  order by x.value::uuid)
      from jsonb_array_elements(p_lines) e(line)
    except all
    select ci.product_id, ci.quantity, ci.note, ci.bundle_id,
           array(select cio.option_value_id
                   from orders.cart_item_options cio
                  where cio.cart_item_id = ci.id order by cio.option_value_id)
      from orders.cart_items ci where ci.cart_id = p_cart_id
  );
exception when data_exception then
  return false;
end;
$fn$;
revoke all on function orders.cart_lines_match(uuid,jsonb) from public,anon,authenticated,service_role;

-- Admin metrics and the active-coupon listing already use an exclusive end.
-- Preserve all installed coupon scoping, rate-limit and capacity rules.
do $migration$
declare
  src text := pg_get_functiondef('marketing.validate_coupon(text,numeric,uuid)'::regprocedure);
begin
  if position('v_c.ends_at < now()' in src) = 0 then
    raise exception 'review marketing.validate_coupon expiry predicate before migration';
  end if;
  execute replace(src, 'v_c.ends_at < now()', 'v_c.ends_at <= now()');
end;
$migration$;

-- Reuse the checkout repricer at coupon application. A no-op UPDATE has a
-- revision trigger, so skip writes when the stored money is already current.
-- A changed amount must force a fresh quote before the customer approves it.
do $migration$
declare
  src text := pg_get_functiondef(
    'orders.reprice_cart_before_moyasar_snapshot(uuid,boolean)'::regprocedure);
  one_line text := 'line_total = round(v_price * v_line.quantity, 2)' ||
    E'\n       where id = v_line.id';
  bundle_line text := 'line_total = round(v_share + v_deltas * v_line.quantity, 2)' ||
    E'\n       where id = v_line.id';
  validation text;
  anchor text := 'select coalesce(round(sum(ci.line_total), 2), 0)';
begin
  src := replace(src,chr(13),'');
  if position(one_line in src)=0 or position(bundle_line in src)=0 then
    raise exception 'review cart repricer before migration';
  end if;
  src := replace(src, one_line, one_line || $body$
         and (unit_price,line_total) is distinct from
             (v_price::numeric(12,4),round(v_price * v_line.quantity,2))$body$);
  src := replace(src,bundle_line,bundle_line || $body$
         and (unit_price,line_total) is distinct from
             ((v_share / v_line.quantity + v_deltas)::numeric(12,4),
              round(v_share + v_deltas * v_line.quantity,2))$body$);
  if position('where id = v_line.id;' in src)>0 then
    raise exception 'unexpected cart repricer update';
  end if;
  execute src;

  validation := pg_get_functiondef(
    'public.validate_coupon_for_cart(uuid,text,jsonb,bigint)'::regprocedure);
  if position(anchor in validation)=0 or position('enforce_customer_rate_limit' in validation)=0 then
    raise exception 'review coupon validation before migration';
  end if;
  execute replace(validation,anchor,$body$if v_cart_id is not null then
    perform orders.reprice_cart(v_cart_id,true);
    if not exists (select 1 from orders.carts c
        where c.id=v_cart_id and c.revision=v_revision) then
      raise exception 'cart_revision_conflict' using errcode='40001',
        detail='catalogue prices changed; refresh checkout';
    end if;
  end if;
  $body$ || anchor);
end;
$migration$;

commit;
