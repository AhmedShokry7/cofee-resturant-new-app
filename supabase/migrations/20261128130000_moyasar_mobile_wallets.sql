-- STC Pay and Samsung Pay are supported by the mobile Moyasar checkout. Make
-- the methods available in the database as well; client platform and merchant
-- configuration still determine whether each method can be used on-device.
insert into payments.payment_methods
  (code, name_ar, name_en, is_active, is_online, sort_order, requires_saved_card)
values
  ('stc_pay', 'STC Pay', 'STC Pay', true, true, 5, false),
  ('samsung_pay', 'Samsung Pay', 'Samsung Pay', true, true, 6, false)
on conflict (code) do update
  set name_ar = excluded.name_ar,
      name_en = excluded.name_en,
      is_active = true,
      is_online = true,
      sort_order = excluded.sort_order,
      requires_saved_card = false,
      updated_at = now();

notify pgrst, 'reload schema';
