begin;

-- Keep the legacy recurring schedule option shape compatible with checkout:
-- it may be an ID array or an object whose values are IDs or ID arrays.
create or replace function subscriptions.customer_product_subscription_option_ids(
  p_options jsonb
)
returns uuid[]
language sql
immutable
set search_path = ''
as $fn$
  with raw_ids as (
    select value as option_id
      from jsonb_array_elements_text(
        case when jsonb_typeof(p_options) = 'array'
          then p_options else '[]'::jsonb end
      )
    union all
    select e.value #>> '{}'
      from jsonb_each(
        case when jsonb_typeof(p_options) = 'object'
          then p_options else '{}'::jsonb end
      ) e
     where jsonb_typeof(e.value) = 'string'
    union all
    select values_list.option_id
      from jsonb_each(
        case when jsonb_typeof(p_options) = 'object'
          then p_options else '{}'::jsonb end
      ) e
      cross join lateral jsonb_array_elements_text(
        case when jsonb_typeof(e.value) = 'array'
          then e.value else '[]'::jsonb end
      ) as values_list(option_id)
  )
  select coalesce(array_agg(distinct option_id::uuid), '{}'::uuid[])
    from raw_ids
   where option_id is not null;
$fn$;
revoke all on function subscriptions.customer_product_subscription_option_ids(jsonb)
  from public, anon, authenticated;

-- Admin lists and scheduler checks must not fail as a whole when an option
-- selected earlier is now inactive or no longer belongs to the product.
create or replace function subscriptions.customer_product_subscription_resolved_price(
  p_branch_id uuid,
  p_product_id uuid,
  p_options jsonb
)
returns table (
  unit_price numeric,
  currency_code text,
  is_available boolean,
  option_deltas numeric,
  unavailable_reason text,
  regular_price numeric,
  discount_percentage numeric
)
language plpgsql
stable
security definer
set search_path = ''
as $fn$
declare
  v_option_ids uuid[] := subscriptions.customer_product_subscription_option_ids(p_options);
begin
  return query
    select price.unit_price, price.currency_code, price.is_available,
           price.option_deltas, price.unavailable_reason, price.regular_price,
           price.discount_percentage
      from catalog.resolve_effective_price(
        p_branch_id, p_product_id, v_option_ids
      ) price;
exception when sqlstate '23514' then
  return query
    select price.unit_price, price.currency_code, false,
           0::numeric, coalesce(price.unavailable_reason, 'option unavailable'),
           price.regular_price, price.discount_percentage
      from catalog.resolve_product_base_price(p_branch_id, p_product_id) price;
end;
$fn$;
revoke all on function subscriptions.customer_product_subscription_resolved_price(
  uuid, uuid, jsonb
) from public, anon, authenticated;

-- Customer recurring product orders are a schedule only. This quote reads
-- branch pricing and delivery rules without creating or changing a cart,
-- order, payment, inventory reservation, or financial record.
create or replace function public.quote_customer_product_order(
  p_branch_id uuid,
  p_lines jsonb,
  p_fulfillment_type text default 'pickup',
  p_address_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
  v_line jsonb;
  v_product_id uuid;
  v_quantity integer;
  v_option_value_ids uuid[];
  v_price record;
  v_subtotal numeric := 0;
  v_tax numeric := 0;
  v_fee numeric := 0;
  v_total numeric := 0;
  v_rate numeric := 0;
  v_tax_included boolean := false;
  v_fee_taxable boolean := false;
  v_amounts record;
  v_currency text := 'SAR';
  v_address identity.customer_addresses%rowtype;
  v_zone core.delivery_zones%rowtype;
  v_lines jsonb := '[]'::jsonb;
begin
  if v_uid is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  if p_branch_id is null or not exists (
    select 1 from core.branches b where b.id = p_branch_id and b.is_active
  ) then
    raise exception 'branch unavailable' using errcode = '22023';
  end if;
  if p_fulfillment_type not in ('pickup', 'delivery') then
    raise exception 'invalid fulfillment type' using errcode = '22023';
  end if;
  if jsonb_typeof(coalesce(p_lines, 'null'::jsonb)) <> 'array'
     or jsonb_array_length(coalesce(p_lines, '[]'::jsonb)) = 0 then
    raise exception 'at least one product is required' using errcode = '22023';
  end if;
  if p_fulfillment_type = 'delivery' then
    if p_address_id is null then
      raise exception 'delivery address required' using errcode = '22023';
    end if;
    select a.* into v_address
      from identity.customer_addresses a
     where a.id = p_address_id and a.user_id = v_uid and a.archived_at is null;
    if not found then
      raise exception 'delivery address unavailable' using errcode = '22023';
    end if;
  elsif p_address_id is not null then
    raise exception 'pickup does not accept a delivery address' using errcode = '22023';
  end if;

  for v_line in select value from jsonb_array_elements(p_lines)
  loop
    v_product_id := nullif(v_line->>'product_id', '')::uuid;
    v_quantity := coalesce((v_line->>'quantity')::integer, 0);
    if v_product_id is null or v_quantity < 1 or v_quantity > 99 then
      raise exception 'invalid recurring product line' using errcode = '22023';
    end if;
    v_option_value_ids := subscriptions.customer_product_subscription_option_ids(
      v_line->'selected_options'
    );
    select * into v_price
      from catalog.resolve_effective_price(
        p_branch_id, v_product_id, v_option_value_ids
      );
    if not found or not coalesce(v_price.is_available, false) then
      raise exception 'recurring product unavailable: %', v_product_id
        using errcode = '23514';
    end if;
    v_subtotal := v_subtotal + round(v_price.unit_price * v_quantity, 2);
    v_lines := v_lines || jsonb_build_array(jsonb_build_object(
      'product_id', v_product_id,
      'quantity', v_quantity,
      'option_value_ids', v_option_value_ids,
      'unit_price', v_price.unit_price,
      'line_total', round(v_price.unit_price * v_quantity, 2),
      'currency_code', v_price.currency_code
    ));
  end loop;
  v_subtotal := round(v_subtotal, 2);

  if p_fulfillment_type = 'delivery' then
    select dz.* into v_zone
      from core.delivery_zones dz
      join core.delivery_zone_branches dzb
        on dzb.zone_id = dz.id and dzb.branch_id = p_branch_id
     where dz.is_active
       and core.zone_covers_point(dz.id, v_address.latitude, v_address.longitude)
     order by dz.priority,
       core.geo_distance_km(
         (select b.latitude from core.branches b where b.id = p_branch_id),
         (select b.longitude from core.branches b where b.id = p_branch_id),
         v_address.latitude, v_address.longitude
       ) nulls last,
       dz.name_en
     limit 1;
    if not found then
      raise exception 'delivery unavailable for this address and branch'
        using errcode = '23514';
    end if;
    if v_subtotal < v_zone.min_order_amount then
      raise exception 'order total below delivery minimum' using errcode = '23514';
    end if;
    v_fee := core.delivery_zone_fee(
      v_zone.id, p_branch_id, v_address.latitude, v_address.longitude, v_subtotal
    );
  end if;

  select b.currency_code, b.tax_rate, b.tax_included, b.delivery_fee_taxable
    into v_currency, v_rate, v_tax_included, v_fee_taxable
    from core.brands b order by b.created_at limit 1;
  select * into v_amounts
    from orders.calculate_vat_amounts(
      v_subtotal, 0, v_fee, coalesce(v_rate, 0),
      coalesce(v_tax_included, false), coalesce(v_fee_taxable, false)
    );
  v_tax := coalesce(v_amounts.vat_amount, 0);
  v_total := coalesce(v_amounts.grand_total, round(v_subtotal + v_fee, 2));
  return jsonb_build_object(
    'items', v_lines,
    'subtotal', v_subtotal,
    'tax_total', v_tax,
    'delivery_fee', v_fee,
    'grand_total', v_total,
    'currency_code', coalesce(v_currency, 'SAR'),
    'tax_included', coalesce(v_tax_included, false),
    'is_estimate', true
  );
end;
$fn$;
revoke all on function public.quote_customer_product_order(uuid, jsonb, text, uuid)
  from public, anon;
grant execute on function public.quote_customer_product_order(uuid, jsonb, text, uuid)
  to authenticated;

-- All active products with the price and availability resolved for the chosen
-- branch. Prices are display estimates; checkout still validates them again.
create or replace function public.customer_recurring_product_catalog(p_branch_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $fn$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', p.id,
    'name_ar', p.name_ar,
    'name_en', p.name_en,
    'image_url', p.image_url,
    'unit_price', r.unit_price,
    'regular_price', r.regular_price,
    'discount_percentage', r.discount_percentage,
    'currency_code', r.currency_code,
    'is_available', r.is_available,
    'unavailable_reason', r.unavailable_reason
  ) order by p.sort_order, p.name_en), '[]'::jsonb)
    from catalog.products p
    cross join lateral catalog.resolve_product_base_price(p_branch_id, p.id) r
   where p.is_active and p.archived_at is null
     and exists (
       select 1 from core.branches b where b.id = p_branch_id and b.is_active
     );
$fn$;
revoke all on function public.customer_recurring_product_catalog(uuid)
  from public, anon;
grant execute on function public.customer_recurring_product_catalog(uuid)
  to authenticated;

-- Notify only employees who can manage subscriptions at this schedule's
-- branch, plus the existing owner role. The notification table's unique
-- (user_id, dedupe_key) index makes retries harmless.
create or replace function subscriptions.notify_customer_product_schedule(
  p_subscription_id uuid,
  p_event text
)
returns void
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_schedule subscriptions.customer_product_subscriptions%rowtype;
  v_event text := lower(btrim(coalesce(p_event, 'changed')));
  v_title_ar text;
  v_title_en text;
  v_body_ar text;
  v_body_en text;
  v_stamp text;
  v_branch_name_ar text;
  v_branch_name_en text;
begin
  select s.* into v_schedule
    from subscriptions.customer_product_subscriptions s
   where s.id = p_subscription_id;
  if not found then return; end if;
  -- Coalesce repeated schedule edits in the same Saudi business day while
  -- keeping distinct lifecycle events (pause, resume, cancel) visible.
  v_stamp := to_char(now() at time zone 'Asia/Riyadh', 'YYYYMMDD');
  select b.name_ar, b.name_en into v_branch_name_ar, v_branch_name_en
    from core.branches b where b.id = v_schedule.branch_id;

  if v_event = 'created' then
    v_title_ar := 'تم حفظ جدول طلباتك المتكررة';
    v_title_en := 'Recurring order schedule saved';
    v_body_ar := 'ستراجع كل طلب وتؤكده بنفسك عند موعده. لن يتم خصم أي مبلغ تلقائيًا.';
    v_body_en := 'You will review and confirm each occurrence. No automatic charge will be made.';
  elsif v_event = 'cancelled' then
    v_title_ar := 'تم إلغاء جدول الطلبات المتكررة';
    v_title_en := 'Recurring order schedule cancelled';
    v_body_ar := 'لن تُنشأ مواعيد طلبات جديدة لهذا الجدول.';
    v_body_en := 'No new occurrences will be created for this schedule.';
  elsif v_event = 'paused' then
    v_title_ar := 'تم إيقاف جدول الطلبات مؤقتًا';
    v_title_en := 'Recurring order schedule paused';
    v_body_ar := 'لن تُنشأ مواعيد جديدة حتى استئناف الجدول.';
    v_body_en := 'No new occurrences will be created until the schedule resumes.';
  elsif v_event = 'resumed' then
    v_title_ar := 'تم استئناف جدول الطلبات';
    v_title_en := 'Recurring order schedule resumed';
    v_body_ar := 'عاد جدول طلباتك المتكررة للعمل.';
    v_body_en := 'Your recurring order schedule is active again.';
  elsif v_event = 'unavailable' then
    v_title_ar := 'منتج غير متاح في طلبك المتكرر';
    v_title_en := 'A recurring order product is unavailable';
    v_body_ar := 'أحد المنتجات لم يعد متاحًا في هذا الفرع. راجع موعد الطلب قبل التأكيد؛ لن يتم إنشاء طلب أو خصم مبلغ تلقائيًا.';
    v_body_en := 'A product is no longer available at this branch. Review the occurrence before confirming. No order or automatic charge will be created.';
  else
    v_title_ar := 'تم تحديث جدول الطلبات المتكررة';
    v_title_en := 'Recurring order schedule updated';
    v_body_ar := 'تم حفظ التعديلات على منتجاتك أو موعد الطلب.';
    v_body_en := 'Your product or schedule changes have been saved.';
  end if;

  insert into engagement.notifications (
    user_id, type, title_ar, title_en, body_ar, body_en, payload,
    related_entity_type, related_entity_id, dedupe_key
  ) values (
    v_schedule.user_id, 'subscription', v_title_ar, v_title_en, v_body_ar, v_body_en,
    jsonb_build_object('destination', 'product_subscriptions',
      'subscription_id', v_schedule.id),
    'customer_product_subscription', v_schedule.id,
    'customer-product-schedule:' || v_schedule.id::text || ':' || v_event || ':' || v_stamp
  ) on conflict (user_id, dedupe_key) where dedupe_key is not null do nothing;

  insert into engagement.notifications (
    user_id, type, title_ar, title_en, body_ar, body_en, payload,
    related_entity_type, related_entity_id, dedupe_key
  )
  select recipients.user_id, 'subscription',
    case when v_event = 'created' then 'جدول طلبات متكررة جديد'
      when v_event = 'cancelled' then 'تم إلغاء جدول طلبات متكررة'
      when v_event = 'paused' then 'تم إيقاف جدول طلبات متكررة'
      when v_event = 'resumed' then 'تم استئناف جدول طلبات متكررة'
      when v_event = 'unavailable' then 'منتج غير متاح في طلب متكرر'
      else 'تم تعديل جدول طلبات متكررة' end,
    case when v_event = 'created' then 'New recurring order schedule'
      when v_event = 'cancelled' then 'Recurring order schedule cancelled'
      when v_event = 'paused' then 'Recurring order schedule paused'
      when v_event = 'resumed' then 'Recurring order schedule resumed'
      when v_event = 'unavailable' then 'Recurring order product unavailable'
      else 'Recurring order schedule changed' end,
    coalesce(nullif(btrim(v_schedule.name), ''), 'جدول طلبات متكررة')
      || ' · ' || coalesce(v_branch_name_ar, ''),
    coalesce(nullif(btrim(v_schedule.name), ''), 'Recurring order schedule')
      || ' · ' || coalesce(v_branch_name_en, ''),
    jsonb_build_object('destination', 'subscriptions',
      'subscription_id', v_schedule.id, 'branch_id', v_schedule.branch_id),
    'customer_product_subscription', v_schedule.id,
    'staff-customer-product-schedule:' || v_schedule.id::text || ':' || v_event || ':' || v_stamp
  from (
    select distinct sm.user_id
      from identity.staff_members sm
      join identity.staff_roles sr on sr.staff_id = sm.id
      join identity.roles r on r.id = sr.role_id
     where sm.status = 'active'
       and sm.user_id is not null
       and (
         r.code = 'owner'
         or (
           (sr.branch_id = v_schedule.branch_id
             or (sr.branch_id is null and r.code <> 'branch_manager'))
           and exists (
             select 1
               from identity.role_permissions rp
               join identity.permissions p on p.id = rp.permission_id
              where rp.role_id = r.id and p.code = 'subscriptions.manage'
           )
         )
       )
  ) recipients
  where recipients.user_id <> v_schedule.user_id
  on conflict (user_id, dedupe_key) where dedupe_key is not null do nothing;
end;
$fn$;
revoke all on function subscriptions.notify_customer_product_schedule(uuid, text)
  from public, anon, authenticated;

create or replace function subscriptions.customer_product_schedule_notification_trigger()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare v_event text;
begin
  if tg_op = 'INSERT' then
    v_event := 'created';
  elsif new.status is distinct from old.status then
    v_event := case new.status
      when 'paused' then 'paused'
      when 'active' then 'resumed'
      when 'cancelled' then 'cancelled'
      else 'changed' end;
  else
    v_event := 'changed';
  end if;
  perform subscriptions.notify_customer_product_schedule(new.id, v_event);
  return new;
end;
$fn$;
revoke all on function subscriptions.customer_product_schedule_notification_trigger()
  from public, anon, authenticated;
drop trigger if exists tr_customer_product_schedule_notifications
  on subscriptions.customer_product_subscriptions;
create trigger tr_customer_product_schedule_notifications
  after insert or update of status, name, recurrence_type, interval_value,
    start_date, branch_id, fulfillment_type, delivery_address_id, notes
  on subscriptions.customer_product_subscriptions
  for each row execute function subscriptions.customer_product_schedule_notification_trigger();

-- Atomic edit. A pending occurrence is immutable because checkout and the
-- scheduler own its exact product set. The customer can skip it, then edit.
create or replace function public.update_my_customer_product_subscription(p_payload jsonb)
returns boolean
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_uid uuid := auth.uid();
  v_id uuid := nullif(p_payload->>'id', '')::uuid;
  v_schedule subscriptions.customer_product_subscriptions%rowtype;
  v_item jsonb;
  v_product_id uuid;
  v_quantity integer;
  v_option_value_ids uuid[];
  v_is_available boolean;
  v_recurrence text := lower(btrim(coalesce(p_payload->>'recurrence_type', 'weekly')));
  v_interval integer := coalesce((p_payload->>'interval_value')::integer, 1);
  v_branch uuid := nullif(p_payload->>'branch_id', '')::uuid;
  v_first_run timestamptz := nullif(p_payload->>'first_run_at', '')::timestamptz;
  v_fulfillment text := lower(btrim(coalesce(p_payload->>'fulfillment_type', 'pickup')));
  v_delivery uuid := nullif(p_payload->>'delivery_address_id', '')::uuid;
begin
  if v_uid is null then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  select s.* into v_schedule
    from subscriptions.customer_product_subscriptions s
   where s.id = v_id and s.user_id = v_uid
   for update;
  if not found then return false; end if;
  if exists (
    select 1 from subscriptions.customer_product_subscription_runs r
     where r.subscription_id = v_id and r.user_id = v_uid and r.status = 'pending'
  ) then
    raise exception 'skip or confirm the current occurrence before editing'
      using errcode = '40001';
  end if;
  if v_schedule.status not in ('active', 'paused') then
    raise exception 'only active or paused schedules can be edited' using errcode = '22023';
  end if;
  if v_recurrence not in ('daily', 'weekly', 'monthly') or v_interval < 1 or v_interval > 12 then
    raise exception 'invalid recurrence' using errcode = '22023';
  end if;
  if v_branch is null or not exists (
    select 1 from core.branches b where b.id = v_branch and b.is_active
  ) then
    raise exception 'branch unavailable' using errcode = '22023';
  end if;
  if v_first_run is null or v_first_run <= now() then
    raise exception 'next occurrence must be in the future' using errcode = '22023';
  end if;
  if v_fulfillment not in ('pickup', 'delivery') then
    raise exception 'invalid fulfillment type' using errcode = '22023';
  end if;
  if v_fulfillment = 'delivery' then
    if v_delivery is null or not exists (
      select 1 from identity.customer_addresses a
       where a.id = v_delivery and a.user_id = v_uid and a.archived_at is null
    ) then
      raise exception 'valid delivery address required' using errcode = '22023';
    end if;
  elsif v_delivery is not null then
    raise exception 'pickup cannot include a delivery address' using errcode = '22023';
  end if;
  if jsonb_typeof(coalesce(p_payload->'items', '[]'::jsonb)) <> 'array'
     or jsonb_array_length(coalesce(p_payload->'items', '[]'::jsonb)) = 0 then
    raise exception 'at least one product is required' using errcode = '22023';
  end if;

  update subscriptions.customer_product_subscriptions
     set name = nullif(btrim(coalesce(p_payload->>'name', '')), ''),
         recurrence_type = v_recurrence,
         interval_value = v_interval,
         start_date = (v_first_run at time zone 'Asia/Riyadh')::date,
         next_run_at = v_first_run,
         branch_id = v_branch,
         fulfillment_type = v_fulfillment,
         delivery_address_id = v_delivery,
         notes = nullif(btrim(coalesce(p_payload->>'notes', '')), '')
   where id = v_id and user_id = v_uid;

  delete from subscriptions.customer_product_subscription_items
   where subscription_id = v_id;
  for v_item in select value from jsonb_array_elements(p_payload->'items')
  loop
    v_product_id := nullif(v_item->>'product_id', '')::uuid;
    v_quantity := coalesce((v_item->>'quantity')::integer, 0);
    v_option_value_ids := subscriptions.customer_product_subscription_option_ids(
      v_item->'selected_options'
    );
    if v_product_id is null or v_quantity < 1 or v_quantity > 99
       or not exists (
         select 1 from catalog.products p
          where p.id = v_product_id and p.is_active and p.archived_at is null
       ) then
      raise exception 'invalid recurring product' using errcode = '22023';
    end if;
    select r.is_available into v_is_available
      from catalog.resolve_effective_price(
        v_branch, v_product_id, v_option_value_ids
      ) r;
    if not coalesce(v_is_available, false) then
      raise exception 'recurring product unavailable: %', v_product_id
        using errcode = '23514';
    end if;
    insert into subscriptions.customer_product_subscription_items (
      subscription_id, product_id, quantity, selected_options, note
    ) values (
      v_id, v_product_id, v_quantity, coalesce(v_item->'selected_options', '{}'::jsonb),
      nullif(btrim(coalesce(v_item->>'note', '')), '')
    );
  end loop;
  return true;
end;
$fn$;
revoke all on function public.update_my_customer_product_subscription(jsonb)
  from public, anon;
grant execute on function public.update_my_customer_product_subscription(jsonb)
  to authenticated;

-- Each pending occurrence expires after 24 hours without creating an order or
-- reserving stock. The next occurrence is advanced past missed periods.
create or replace function subscriptions.enqueue_due_customer_product_subscription_runs()
returns integer
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_subscription record;
  v_run subscriptions.customer_product_subscription_runs%rowtype;
  v_run_id uuid;
  v_count integer := 0;
  v_key text;
  v_next timestamptz;
begin
  for v_run in
    select r.*
      from subscriptions.customer_product_subscription_runs r
     where r.status = 'pending' and r.scheduled_for <= now() - interval '24 hours'
     order by r.scheduled_for
     for update skip locked
  loop
    update subscriptions.customer_product_subscription_runs
       set status = 'skipped', executed_at = now(),
           error = 'Customer confirmation window expired'
     where id = v_run.id and status = 'pending';
    if not found then continue; end if;
    select s.* into v_subscription
      from subscriptions.customer_product_subscriptions s
     where s.id = v_run.subscription_id
     for update;
    if found and v_subscription.status = 'active'
       and v_subscription.next_run_at <= v_run.scheduled_for then
      v_next := subscriptions.customer_product_subscription_next_run(
        v_run.scheduled_for, v_subscription.recurrence_type,
        v_subscription.interval_value
      );
      while v_next <= now() loop
        v_next := subscriptions.customer_product_subscription_next_run(
          v_next, v_subscription.recurrence_type, v_subscription.interval_value
        );
      end loop;
      update subscriptions.customer_product_subscriptions
         set next_run_at = v_next, updated_at = now()
       where id = v_subscription.id and status = 'active';
    end if;
    insert into engagement.notifications (
      user_id, type, title_ar, title_en, body_ar, body_en, payload,
      related_entity_type, related_entity_id, dedupe_key
    ) values (
      v_run.user_id, 'subscription',
      'انتهت مهلة تأكيد الطلب المتكرر', 'Recurring order confirmation expired',
      'لم يتم تأكيد الطلب خلال 24 ساعة؛ تم تخطي هذه المرة دون إنشاء طلب أو خصم مبلغ.',
      'The 24-hour confirmation window ended. This occurrence was skipped without creating an order or charging you.',
      jsonb_build_object('destination', 'product_subscriptions',
        'subscription_run_id', v_run.id),
      'product_subscription_run', v_run.id,
      'customer-product-subscription-expired-run:' || v_run.id::text
    ) on conflict (user_id, dedupe_key) where dedupe_key is not null do nothing;
  end loop;

  for v_subscription in
    select s.id, s.user_id, s.name, s.next_run_at, s.branch_id
      from subscriptions.customer_product_subscriptions s
     where s.status = 'active' and s.next_run_at is not null
       and s.next_run_at <= now()
       and not exists (
         select 1 from subscriptions.customer_product_subscription_runs r
          where r.subscription_id = s.id and r.status = 'pending'
       )
     order by s.next_run_at
     for update of s skip locked
  loop
    v_key := 'cps-run:' || v_subscription.id::text || ':' ||
      to_char(v_subscription.next_run_at at time zone 'UTC', 'YYYYMMDDHH24MISSMS');
    insert into subscriptions.customer_product_subscription_runs (
      subscription_id, user_id, scheduled_for, status, idempotency_key
    ) values (
      v_subscription.id, v_subscription.user_id, v_subscription.next_run_at,
      'pending', v_key
    ) on conflict (idempotency_key) do nothing returning id into v_run_id;
    if v_run_id is null then continue; end if;
    if exists (
      select 1
        from subscriptions.customer_product_subscription_items i
        cross join lateral subscriptions.customer_product_subscription_resolved_price(
          v_subscription.branch_id, i.product_id, i.selected_options
        ) price
       where i.subscription_id = v_subscription.id
         and not coalesce(price.is_available, false)
    ) then
      perform subscriptions.notify_customer_product_schedule(
        v_subscription.id, 'unavailable'
      );
      v_count := v_count + 1;
      v_run_id := null;
      continue;
    end if;
    insert into engagement.notifications (
      user_id, type, title_ar, title_en, body_ar, body_en, payload,
      related_entity_type, related_entity_id, dedupe_key
    ) values (
      v_subscription.user_id, 'subscription',
      'موعد طلبك المتكرر', 'Your recurring order is due',
      case when nullif(btrim(v_subscription.name), '') is null
        then 'راجع المنتجات وأكّد الطلب خلال 24 ساعة. لن يتم الخصم تلقائيًا.'
        else 'حان موعد ' || v_subscription.name || '. راجع المنتجات وأكّد الطلب خلال 24 ساعة؛ لن يتم الخصم تلقائيًا.' end,
      case when nullif(btrim(v_subscription.name), '') is null
        then 'Review the products and confirm within 24 hours. No automatic charge will be made.'
        else 'It is time for ' || v_subscription.name || '. Review the products and confirm within 24 hours. No automatic charge will be made.' end,
      jsonb_build_object('destination', 'product_subscriptions',
        'subscription_run_id', v_run_id),
      'product_subscription_run', v_run_id,
      'customer-product-subscription-run:' || v_run_id::text
    ) on conflict (user_id, dedupe_key) where dedupe_key is not null do nothing;
    v_count := v_count + 1;
    v_run_id := null;
  end loop;
  return v_count;
end;
$fn$;
revoke all on function subscriptions.enqueue_due_customer_product_subscription_runs()
  from public, anon, authenticated;

-- Include closed occurrences in the customer's history while preserving owner
-- scope. Never join payment or revenue tables into this schedule view.
create or replace function public.list_my_customer_product_subscriptions()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'not authenticated' using errcode = '42501';
  end if;
  return coalesce((
    select jsonb_agg(row_to_json(x)::jsonb order by x.created_at desc)
      from (
        select s.*, b.name_ar as branch_name_ar, b.name_en as branch_name_en,
          (select coalesce(jsonb_agg(jsonb_build_object(
            'id', i.id, 'product_id', i.product_id, 'quantity', i.quantity,
            'selected_options', i.selected_options, 'note', i.note,
            'product_name_ar', p.name_ar, 'product_name_en', p.name_en
          ) order by i.created_at), '[]'::jsonb)
             from subscriptions.customer_product_subscription_items i
             left join catalog.products p on p.id = i.product_id
            where i.subscription_id = s.id) as items,
          (select coalesce(jsonb_agg(jsonb_build_object(
            'id', r.id, 'scheduled_for', r.scheduled_for, 'status', r.status,
            'order_id', r.order_id, 'error', r.error
          ) order by r.scheduled_for desc), '[]'::jsonb)
             from (
               select r.*
                 from subscriptions.customer_product_subscription_runs r
                where r.subscription_id = s.id and r.user_id = v_uid
                order by r.scheduled_for desc limit 20
             ) r) as runs,
          (select coalesce(jsonb_agg(jsonb_build_object(
            'id', r.id, 'scheduled_for', r.scheduled_for, 'status', r.status
          ) order by r.scheduled_for), '[]'::jsonb)
             from subscriptions.customer_product_subscription_runs r
            where r.subscription_id = s.id and r.user_id = v_uid
              and r.status = 'pending') as pending_runs
          from subscriptions.customer_product_subscriptions s
          left join core.branches b on b.id = s.branch_id
         where s.user_id = v_uid
      ) x
  ), '[]'::jsonb);
end;
$fn$;
revoke all on function public.list_my_customer_product_subscriptions()
  from public, anon;
grant execute on function public.list_my_customer_product_subscriptions()
  to authenticated;

create or replace function public.admin_customer_product_subscription_branches()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $fn$
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', b.id, 'name_ar', b.name_ar, 'name_en', b.name_en
  ) order by b.name_en), '[]'::jsonb)
    from core.branches b
   where b.is_active
     and identity.can_manage_customer_product_subscription_branch(b.id);
$fn$;
revoke all on function public.admin_customer_product_subscription_branches()
  from public, anon;
grant execute on function public.admin_customer_product_subscription_branches()
  to authenticated;

-- Paginated admin workspace. Row visibility and an optional branch filter are
-- both checked on the server; value fields are estimates only.
create or replace function public.admin_list_customer_product_subscription_workspace(
  p_search text default null,
  p_branch_id uuid default null,
  p_status text default null,
  p_from timestamptz default null,
  p_to timestamptz default null,
  p_limit integer default 25,
  p_offset integer default 0
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_search text := nullif(btrim(coalesce(p_search, '')), '');
  v_status text := nullif(lower(btrim(coalesce(p_status, ''))), '');
  v_limit integer := greatest(1, least(coalesce(p_limit, 25), 100));
  v_offset integer := greatest(0, coalesce(p_offset, 0));
  v_result jsonb;
begin
  if auth.uid() is null or not identity.has_permission('subscriptions.manage') then
    raise exception 'permission denied' using errcode = '42501';
  end if;
  if p_branch_id is not null
     and not identity.can_manage_customer_product_subscription_branch(p_branch_id) then
    raise exception 'branch access denied' using errcode = '42501';
  end if;
  if v_status is not null and v_status not in (
    'active', 'paused', 'cancelled', 'expired', 'new', 'upcoming',
    'awaiting_confirmation', 'confirmed', 'skipped'
  ) then
    raise exception 'invalid status filter' using errcode = '22023';
  end if;
  if p_from is not null and p_to is not null and p_to <= p_from then
    raise exception 'invalid date range' using errcode = '22023';
  end if;

  with scoped as (
    select s.*, pr.full_name as customer_name, pr.phone as customer_phone,
           b.name_ar as branch_name_ar, b.name_en as branch_name_en
      from subscriptions.customer_product_subscriptions s
      left join identity.profiles pr on pr.id = s.user_id
      join core.branches b on b.id = s.branch_id
     where identity.can_manage_customer_product_subscription_branch(s.branch_id)
       and (p_branch_id is null or s.branch_id = p_branch_id)
       and (p_from is null or s.created_at >= p_from)
       and (p_to is null or s.created_at < p_to)
       and (
         v_search is null
         or coalesce(s.name, '') ilike '%' || v_search || '%'
         or coalesce(pr.full_name, '') ilike '%' || v_search || '%'
         or coalesce(pr.phone, '') ilike '%' || v_search || '%'
         or coalesce(b.name_ar, '') ilike '%' || v_search || '%'
         or coalesce(b.name_en, '') ilike '%' || v_search || '%'
         or exists (
           select 1
             from subscriptions.customer_product_subscription_items i
             join catalog.products p on p.id = i.product_id
            where i.subscription_id = s.id
              and (coalesce(p.name_ar, '') ilike '%' || v_search || '%'
                or coalesce(p.name_en, '') ilike '%' || v_search || '%')
         )
       )
       and (v_status is null
         or (v_status in ('active', 'paused', 'cancelled', 'expired') and s.status = v_status)
         or (v_status = 'new' and s.created_at >= now() - interval '7 days')
         or (v_status = 'upcoming' and s.status = 'active' and s.next_run_at > now()
             and not exists (select 1 from subscriptions.customer_product_subscription_runs r
               where r.subscription_id = s.id and r.status = 'pending'))
         or (v_status = 'awaiting_confirmation' and exists (
               select 1 from subscriptions.customer_product_subscription_runs r
                where r.subscription_id = s.id and r.status = 'pending'))
         or (v_status = 'confirmed' and exists (
               select 1 from subscriptions.customer_product_subscription_runs r
                where r.subscription_id = s.id and r.status = 'completed'))
         or (v_status = 'skipped' and exists (
               select 1 from subscriptions.customer_product_subscription_runs r
                where r.subscription_id = s.id and r.status = 'skipped'))
       )
  ), page as (
    select s.* from scoped s order by s.created_at desc, s.id
     limit v_limit offset v_offset
  )
  select jsonb_build_object(
    'items', coalesce((
      select jsonb_agg(row_to_json(x)::jsonb order by x.created_at desc, x.id)
        from (
          select p.*,
            (select coalesce(jsonb_agg(jsonb_build_object(
              'id', i.id, 'product_id', i.product_id, 'quantity', i.quantity,
              'product_name_ar', pr.name_ar, 'product_name_en', pr.name_en,
              'unit_price', price.unit_price,
              'line_estimate', round(price.unit_price * i.quantity, 2),
              'is_available', price.is_available
            ) order by i.created_at), '[]'::jsonb)
               from subscriptions.customer_product_subscription_items i
               join catalog.products pr on pr.id = i.product_id
               cross join lateral subscriptions.customer_product_subscription_resolved_price(
                 p.branch_id, i.product_id, i.selected_options
               ) price
              where i.subscription_id = p.id) as items,
            (select coalesce(jsonb_agg(jsonb_build_object(
              'id', r.id, 'scheduled_for', r.scheduled_for, 'status', r.status,
              'order_id', r.order_id, 'order_number', o.order_number
            ) order by r.scheduled_for desc), '[]'::jsonb)
               from (
                 select r.* from subscriptions.customer_product_subscription_runs r
                  where r.subscription_id = p.id
                  order by r.scheduled_for desc limit 12
               ) r
               left join orders.orders o on o.id = r.order_id) as runs,
            estimate.subtotal as estimated_subtotal,
            amounts.vat_amount as estimated_tax,
            coalesce(fee.amount, 0) as estimated_delivery_fee,
            amounts.grand_total as estimated_total,
            (select count(*)::integer from subscriptions.customer_product_subscription_runs r
              where r.subscription_id = p.id and r.status = 'pending') as pending_count
          from page p
          cross join lateral (
            select round(coalesce(sum(price.unit_price * i.quantity), 0), 2) as subtotal
              from subscriptions.customer_product_subscription_items i
              cross join lateral subscriptions.customer_product_subscription_resolved_price(
                p.branch_id, i.product_id, i.selected_options
              ) price
             where i.subscription_id = p.id
          ) estimate
          left join lateral (
            select core.delivery_zone_fee(
              zone.id, p.branch_id, a.latitude, a.longitude, estimate.subtotal
            ) as amount
              from identity.customer_addresses a
              cross join lateral (
                select dz.id
                  from core.delivery_zones dz
                  join core.delivery_zone_branches dzb
                    on dzb.zone_id = dz.id and dzb.branch_id = p.branch_id
                 where dz.is_active
                   and core.zone_covers_point(dz.id, a.latitude, a.longitude)
                 order by dz.priority, dz.name_en
                 limit 1
              ) zone
             where p.fulfillment_type = 'delivery'
               and a.id = p.delivery_address_id and a.user_id = p.user_id
               and a.archived_at is null
             limit 1
          ) fee on true
          cross join lateral (
            select br.tax_rate, br.tax_included, br.delivery_fee_taxable
              from core.brands br order by br.created_at limit 1
          ) tax
          cross join lateral orders.calculate_vat_amounts(
            estimate.subtotal, 0, coalesce(fee.amount, 0),
            coalesce(tax.tax_rate, 0), coalesce(tax.tax_included, false),
            coalesce(tax.delivery_fee_taxable, false)
          ) amounts
        ) x
    ), '[]'::jsonb),
    'total', (select count(*) from scoped),
    'limit', v_limit,
    'offset', v_offset
  ) into v_result;
  return v_result;
end;
$fn$;
revoke all on function public.admin_list_customer_product_subscription_workspace(
  text, uuid, text, timestamptz, timestamptz, integer, integer
) from public, anon;
grant execute on function public.admin_list_customer_product_subscription_workspace(
  text, uuid, text, timestamptz, timestamptz, integer, integer
) to authenticated;

notify pgrst, 'reload schema';
commit;
