\ir admin_assistant_branch.sql

insert into core.delivery_zones(
  brand_id, name_ar, name_en, delivery_fee, min_order_amount, estimated_minutes,
  center_latitude, center_longitude, radius_km, is_active
) values (
  :'assistant_brand_id', 'منطقة اختبار المساعد', 'Assistant fixture zone',
  5, 10, 30, 24.7, 46.7, 4, true
) returning id as assistant_zone_id \gset

insert into core.delivery_zone_branches(zone_id, branch_id)
values (:'assistant_zone_id', :'assistant_branch_id');
