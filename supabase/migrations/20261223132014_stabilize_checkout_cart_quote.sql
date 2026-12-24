-- Quoting an unchanged cart must not replace its lines, advance its revision,
-- or consume the cart mutation quota. Keep first-cart support for old clients;
-- existing carts must match exactly before authoritative repricing.
begin;

do $migration$
declare
  src text := replace(pg_get_functiondef(
    'public.quote_checkout_legacy(uuid,jsonb,text,uuid,text,uuid)'::regprocedure), chr(13), '');
  anchor text := '  v_cart := orders.replace_customer_cart(p_branch_id, p_lines);';
begin
  if (length(src) - length(replace(src, anchor, ''))) / length(anchor) <> 1 then
    raise exception 'Review installed checkout quote cart replacement before migration';
  end if;
  execute replace(src, anchor, $body$
  perform pg_advisory_xact_lock(hashtextextended(v_uid::text || ':cart', 0));
  select c.id into v_cart from orders.carts c
   where c.user_id = v_uid and c.branch_id = p_branch_id
     and c.status = 'active' for update;
  if v_cart is null then
    v_cart := orders.replace_customer_cart(p_branch_id, p_lines);
  elsif not orders.cart_lines_match(v_cart, p_lines) then
    raise exception 'cart_revision_conflict' using errcode = '40001',
      detail = 'refresh the cart before requesting checkout pricing';
  end if;$body$);
end;
$migration$;

commit;
