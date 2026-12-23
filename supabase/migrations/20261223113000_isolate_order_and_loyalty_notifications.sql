-- A failed inbox write must not undo a payment, kitchen change or points entry.
-- Keep installed message templates, status checks, function ACLs and dedupe keys.
do $migration$
declare
  signature text;
  body text;
  stmt text;
  first_token constant text := 'insert into engagement.notifications';
  last_token constant text := 'on conflict (user_id, dedupe_key) where dedupe_key is not null do nothing;';
begin
  foreach signature in array array[
    'engagement.notify_order_status()', 'engagement.notify_loyalty()',
    'engagement.notify_subscription_status()'
  ] loop
    body := pg_get_functiondef(signature::regprocedure);
    if array_length(string_to_array(body, first_token), 1) <> 2
       or array_length(string_to_array(body, last_token), 1) <> 2
       or strpos(body, last_token) <= strpos(body, first_token)
       or body ilike '%exception when%' then
      raise exception 'Unexpected notification definition for %', signature;
    end if;
    stmt := substr(body, strpos(body, first_token),
                   strpos(body, last_token) + length(last_token) - strpos(body, first_token));
    execute replace(body, stmt, 'begin' || chr(10) || stmt || $handler$
  exception when others then
    raise warning 'Inbox write failed in % (SQLSTATE %)', tg_name, sqlstate;
  end;$handler$);
  end loop;
end
$migration$;

create function engagement.notify_order_paid()
returns trigger language plpgsql security definer set search_path = ''
as $fn$
begin
  if new.user_id is null or new.payment_status is distinct from 'paid' then
    return new;
  end if;
  begin
    insert into engagement.notifications
      (user_id, type, title_ar, title_en, body_ar, body_en,
       payload, related_entity_type, related_entity_id, dedupe_key)
    values (new.user_id, 'order_status', 'تم الدفع بنجاح', 'Payment received',
      'تم استلام دفعتك للطلب ' || new.order_number,
      'Payment received for order ' || new.order_number,
      jsonb_build_object('event', 'payment', 'order_id', new.id,
        'order_number', new.order_number, 'payment_status', new.payment_status,
        'total', new.grand_total, 'currency', new.currency_code, 'branch_id', new.branch_id),
      'order', new.id, 'payment:' || new.id::text || ':paid')
    on conflict (user_id, dedupe_key) where dedupe_key is not null do nothing;
  exception when others then
    raise warning 'Payment inbox write failed (SQLSTATE %)', sqlstate;
  end;
  return new;
end
$fn$;
revoke all on function engagement.notify_order_paid() from public, anon, authenticated;
grant execute on function engagement.notify_order_paid() to service_role;
create trigger tr_order_paid_notification
  after update of payment_status on orders.orders
  for each row when (new.payment_status = 'paid'
                     and old.payment_status is distinct from new.payment_status)
  execute function engagement.notify_order_paid();
