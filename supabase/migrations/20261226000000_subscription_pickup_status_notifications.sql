begin;

-- Keep the status in the notification copy so the customer knows what changed.
-- The client also localizes older notification rows from their saved payload.
create or replace function subscriptions.notify_pickup_request()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  body_ar text;
  body_en text;
begin
  case new.status
    when 'pending' then
      body_ar := 'وصل طلب الاشتراك رقم ' || new.request_number || ' للفرع وبانتظار بدء التحضير.';
      body_en := 'Subscription pickup ' || new.request_number || ' was received by the branch and is waiting to be prepared.';
    when 'preparing' then
      body_ar := 'بدأ الفرع تجهيز طلب الاشتراك رقم ' || new.request_number || '.';
      body_en := 'The branch started preparing subscription pickup ' || new.request_number || '.';
    when 'ready' then
      body_ar := 'طلب الاشتراك رقم ' || new.request_number || ' جاهز للاستلام.';
      body_en := 'Subscription pickup ' || new.request_number || ' is ready for pickup.';
    when 'completed' then
      body_ar := 'تم استلام طلب الاشتراك رقم ' || new.request_number || ' وخصم المنتجات من رصيدك.';
      body_en := 'Subscription pickup ' || new.request_number || ' was collected and the items were deducted from your credits.';
    when 'cancelled' then
      body_ar := 'تم إلغاء طلب الاشتراك رقم ' || new.request_number || ' وإعادة الرصيد المحجوز.';
      body_en := 'Subscription pickup ' || new.request_number || ' was cancelled and the reserved credits were released.';
    else
      body_ar := 'تم تحديث حالة طلب الاشتراك رقم ' || new.request_number || '.';
      body_en := 'The status of subscription pickup ' || new.request_number || ' was updated.';
  end case;

  begin
    insert into engagement.notifications(
      user_id, type, title_ar, title_en, body_ar, body_en, payload,
      related_entity_type, related_entity_id, dedupe_key
    )
    values(
      new.user_id, 'system', 'طلب من الاشتراك', 'Subscription pickup',
      body_ar, body_en,
      jsonb_build_object(
        'request_id', new.id,
        'request_number', new.request_number,
        'subscription_id', new.subscription_id,
        'status', new.status,
        'branch_id', new.branch_id
      ),
      'subscription', new.subscription_id,
      'subscription-pickup:' || new.id::text || ':' || new.status
    )
    on conflict do nothing;
  exception when others then
    raise log 'Subscription pickup notification unavailable: %', sqlstate;
  end;
  return new;
end;
$$;

commit;
