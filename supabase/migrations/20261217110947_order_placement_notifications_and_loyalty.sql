-- Restore the project's shipped loyalty baseline when the rules table is
-- empty, and emit the existing order-status notification when an order is
-- first placed. The notification function already handles INSERT safely.
begin;

insert into loyalty.loyalty_rules
  (code, name_ar, name_en, points_per_currency_unit, point_value, is_active)
select
  'default_earn', 'نقاط الطلب الافتراضية', 'Default earn rate', 1.0, 0.05, true
where not exists (select 1 from loyalty.loyalty_rules)
on conflict (code) do nothing;

drop trigger if exists tr_orders_notify on orders.orders;
create trigger tr_orders_notify
  after insert or update of status on orders.orders
  for each row execute function engagement.notify_order_status();

notify pgrst, 'reload schema';
commit;
