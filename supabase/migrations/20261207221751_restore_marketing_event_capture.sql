-- Restore server-authored marketing events whose capture routines were absent
-- from the saved existing-project catalog. Keep event payloads minimal and
-- derive them only from trusted profile/order/redemption rows.
begin;

create or replace function marketing.capture_profile_registration()
returns trigger language plpgsql security definer set search_path = '' as $fn$
begin
  insert into marketing.events (
    event_id, user_id, branch_id, event_type, occurred_at, properties, source
  ) values (
    extensions.gen_random_uuid(), new.id, new.branch_id, 'registration_completed',
    coalesce(new.created_at, now()), '{}'::jsonb, 'server'
  ) on conflict do nothing;
  return new;
end;
$fn$;
revoke all on function marketing.capture_profile_registration() from public, anon, authenticated;

drop trigger if exists tr_marketing_profile_registration on identity.profiles;
create trigger tr_marketing_profile_registration
  after insert on identity.profiles
  for each row execute function marketing.capture_profile_registration();

create or replace function marketing.capture_coupon_redemption()
returns trigger language plpgsql security definer set search_path = '' as $fn$
declare v_order orders.orders%rowtype;
begin
  select * into v_order from orders.orders where id = new.order_id;
  if not found then return new; end if;
  insert into marketing.events (
    event_id, user_id, branch_id, event_type, occurred_at, order_id,
    properties, source
  ) values (
    extensions.gen_random_uuid(), new.user_id, v_order.branch_id,
    'coupon_redeemed', coalesce(v_order.placed_at, now()), new.order_id,
    jsonb_build_object('coupon_id', new.coupon_id, 'discount_amount', new.amount),
    'server'
  ) on conflict do nothing;
  return new;
end;
$fn$;
revoke all on function marketing.capture_coupon_redemption() from public, anon, authenticated;

drop trigger if exists tr_marketing_coupon_redemption on marketing.coupon_redemptions;
create trigger tr_marketing_coupon_redemption
  after insert on marketing.coupon_redemptions
  for each row execute function marketing.capture_coupon_redemption();

commit;
