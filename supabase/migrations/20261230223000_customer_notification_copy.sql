begin;

create or replace function engagement.notify_order_status()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_user uuid := new.user_id;
  headline text;
  message text;
  ref text := 'طلبك رقم ' || new.order_number;
  en_title text;
  en_body text;
  en_ref text := 'Order ' || new.order_number;
  v_dedupe text;
begin
  if tg_op = 'UPDATE' and new.status is not distinct from old.status then
    return new;
  end if;

  -- Walk-in orders have nobody to notify, and the kitchen must still be able
  -- to move them forward.
  if v_user is null then
    return new;
  end if;

  case new.status
    when 'pending' then
      headline := 'وصلنا طلبك ☕';
      message := 'استلمنا ' || ref || ' وهو الآن بانتظار التأكيد.';
      en_title := 'We received your order ☕';
      en_body := en_ref || ' is awaiting confirmation.';
    when 'confirmed' then
      headline := 'أكّدنا طلبك ✓';
      message := 'شكرًا لاختيارك لنا! سنبدأ تحضير ' || ref || ' قريبًا.';
      en_title := 'Order confirmed ✓';
      en_body := 'Thanks for choosing us! We’ll start preparing order ' || new.order_number || ' soon.';
    when 'preparing' then
      headline := 'بدأنا التحضير ☕';
      message := 'نحضّر ' || ref || ' الآن بعناية. سنخبرك عندما يصبح جاهزًا.';
      en_title := 'Preparation has started ☕';
      en_body := 'We’re preparing order ' || new.order_number || ' now. We’ll let you know when it’s ready.';
    when 'ready' then
      if new.fulfillment_type = 'delivery' then
        headline := 'طلبك جاهز للتوصيل';
        message := 'اكتمل تحضير ' || ref || '. سنخبرك عند خروجه للتوصيل.';
        en_title := 'Ready for dispatch';
        en_body := en_ref || ' is ready. We’ll let you know when it’s on the way.';
      elsif new.fulfillment_type = 'pickup' then
        headline := 'طلبك جاهز للاستلام ☕';
        message := 'بانتظارك في الفرع! اذكر رقم الطلب ' || new.order_number || ' عند الاستلام.';
        en_title := 'Ready for pickup ☕';
        en_body := 'Give us your order number ' || new.order_number || ' at the counter.';
      else
        headline := 'طلبك جاهز ☕';
        message := 'اكتمل تحضير ' || ref || '. بالهناء والشفاء!';
        en_title := 'Your order is ready ☕';
        en_body := en_ref || ' is ready. Enjoy!';
      end if;
    when 'out_for_delivery' then
      headline := 'طلبك في الطريق إليك 🛵';
      message := 'غادر ' || ref || ' الفرع. أبقِ هاتفك قريبًا للتواصل مع المندوب.';
      en_title := 'On the way 🛵';
      en_body := en_ref || ' has left the branch. Keep your phone handy for the courier.';
    when 'completed' then
      headline := 'اكتمل طلبك، بالهناء والشفاء!';
      message := 'شكرًا لك! يسعدنا سماع رأيك في ' || ref || '.';
      en_title := 'Order complete. Enjoy!';
      en_body := 'Thanks! We’d love to hear what you thought of order ' || new.order_number || '.';
    when 'cancelled' then
      headline := 'أُلغي طلبك';
      message := 'أُلغي ' || ref || '. إذا لم تتوقع ذلك، تواصل معنا للمساعدة.';
      en_title := 'Order cancelled';
      en_body := en_ref || ' was cancelled. Please contact us if this was unexpected.';
    else
      headline := 'تحديث على طلبك';
      message := 'افتح ' || ref || ' للاطّلاع على آخر المستجدات.';
      en_title := 'Order update';
      en_body := 'Open order ' || new.order_number || ' for details.';
  end case;

  v_dedupe := 'order:' || new.id::text || ':' || new.status;

  begin
    insert into engagement.notifications
      (user_id, type, title_ar, title_en, body_ar, body_en,
       payload, related_entity_type, related_entity_id, dedupe_key)
    values (
      v_user,
      'order_status',
      headline, en_title, message, en_body,
      jsonb_build_object('order_id', new.id, 'order_number', new.order_number,
                         'status', new.status, 'total', new.grand_total,
                         'branch_id', new.branch_id),
      'order',
      new.id,
      v_dedupe
    )
    on conflict (user_id, dedupe_key) where dedupe_key is not null do nothing;
  exception when others then
    raise warning 'Inbox write failed in % (SQLSTATE %)', tg_name, sqlstate;
  end;

  return new;
end;
$fn$;

create or replace function engagement.notify_order_paid()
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
    values (new.user_id, 'order_status', 'تم الدفع بنجاح ✓', 'Payment received',
      'شكرًا لك! استلمنا دفعتك للطلب رقم ' || new.order_number || '.',
      'Thank you! We received your payment for order ' || new.order_number,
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

create or replace function engagement.notify_loyalty()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_dedupe text;
begin
  v_dedupe := 'loyalty:' || new.user_id::text || ':' || new.id::text;

  begin
    insert into engagement.notifications
      (user_id, type, title_ar, title_en, body_ar, body_en,
       payload, related_entity_type, related_entity_id, dedupe_key)
    values (
      new.user_id,
      'loyalty',
      case when new.points > 0 then 'نقاط جديدة في رصيدك ⭐' else 'تحديث رصيد النقاط' end,
      case when new.points > 0 then 'New points in your account ⭐' else 'Points balance updated' end,
      case when new.points > 0
        then 'أضفنا إلى رصيدك ' || new.points || ' نقطة. رصيدك الآن ' || new.balance_after
        else 'خُصم من رصيدك ' || abs(new.points) || ' نقطة. رصيدك الآن ' || new.balance_after end,
      case when new.points > 0
        then 'We added ' || new.points || ' points. Your balance is now ' || new.balance_after
        else 'We deducted ' || abs(new.points) || ' points. Your balance is now ' || new.balance_after end,
      jsonb_build_object('points', new.points, 'balance_after', new.balance_after, 'reason', new.reason),
      'loyalty', new.id, v_dedupe
    )
    on conflict (user_id, dedupe_key) where dedupe_key is not null do nothing;
  exception when others then
    raise warning 'Inbox write failed in % (SQLSTATE %)', tg_name, sqlstate;
  end;

  return new;
end;
$fn$;

create or replace function engagement.notify_subscription_status()
returns trigger
language plpgsql
security definer
set search_path = ''
as $fn$
declare
  v_title_ar text;
  v_title_en text;
  v_body_ar text;
  v_body_en text;
  v_key text;
begin
  if tg_op = 'UPDATE' and old.status is not distinct from new.status then
    return new;
  end if;
  if new.status not in ('active','expired','cancelled') then
    return new;
  end if;

  if new.status = 'active' then
    v_title_ar := 'اشتراكك جاهز ☕';
    v_title_en := 'Your subscription is ready ☕';
    v_body_ar := 'اختر مشروبك المفضّل واستمتع بأكواب اشتراكك حتى نهاية مدته.';
    v_body_en := 'Choose your favorite drink and enjoy your cups before your plan ends.';
  elsif new.status = 'expired' then
    v_title_ar := 'انتهى اشتراكك';
    v_title_en := 'Your subscription has expired';
    v_body_ar := 'هل ترغب في التجديد؟ تصفّح الباقات واختر ما يناسبك.';
    v_body_en := 'Ready for another cup? Browse plans to renew.';
  else
    v_title_ar := 'تم إلغاء اشتراكك';
    v_title_en := 'Your subscription was cancelled';
    v_body_ar := 'شكرًا لتجربتك معنا. يمكنك العودة متى شئت باختيار باقة جديدة.';
    v_body_en := 'Thanks for joining us. You can choose a new plan whenever you are ready.';
  end if;
  v_key := 'subscription:' || new.id::text || ':' || new.status || ':' || new.ends_at::date::text;

  begin
    insert into engagement.notifications
      (user_id, type, title_ar, title_en, body_ar, body_en,
       related_entity_type, related_entity_id, dedupe_key)
    values
      (new.user_id, 'subscription', v_title_ar, v_title_en, v_body_ar, v_body_en,
       'subscription', new.id, v_key)
    on conflict (user_id, dedupe_key) where dedupe_key is not null do nothing;
  exception when others then
    raise warning 'Inbox write failed in % (SQLSTATE %)', tg_name, sqlstate;
  end;
  return new;
end;
$fn$;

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
      body_ar := 'استلم الفرع طلب الاشتراك رقم ' || new.request_number || ' وهو بانتظار التحضير.';
      body_en := 'Subscription pickup ' || new.request_number || ' was received by the branch and is waiting to be prepared.';
    when 'preparing' then
      body_ar := 'بدأنا تحضير طلب الاشتراك رقم ' || new.request_number || ' بعناية.';
      body_en := 'The branch started preparing subscription pickup ' || new.request_number || '.';
    when 'ready' then
      body_ar := 'بانتظارك في الفرع! طلب الاشتراك رقم ' || new.request_number || ' جاهز للاستلام.';
      body_en := 'Subscription pickup ' || new.request_number || ' is ready for pickup.';
    when 'completed' then
      body_ar := 'استلمت طلب الاشتراك رقم ' || new.request_number || ' وخصمنا المنتجات من رصيدك. بالهناء والشفاء!';
      body_en := 'Subscription pickup ' || new.request_number || ' was collected and the items were deducted from your credits.';
    when 'cancelled' then
      body_ar := 'أُلغي طلب الاشتراك رقم ' || new.request_number || ' وأعدنا الرصيد المحجوز إلى اشتراكك.';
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
      new.user_id, 'system', case new.status
        when 'pending' then 'وصل طلب اشتراكك إلى الفرع'
        when 'preparing' then 'نحضّر طلب اشتراكك ☕'
        when 'ready' then 'طلب اشتراكك جاهز للاستلام ☕'
        when 'completed' then 'استلمت طلب اشتراكك'
        when 'cancelled' then 'أُلغي طلب اشتراكك'
        else 'تحديث طلب الاشتراك'
      end, case new.status
        when 'pending' then 'Pickup request received'
        when 'preparing' then 'Preparing your subscription pickup ☕'
        when 'ready' then 'Ready for pickup ☕'
        when 'completed' then 'Subscription pickup collected'
        when 'cancelled' then 'Subscription pickup cancelled'
        else 'Subscription pickup update'
      end,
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
