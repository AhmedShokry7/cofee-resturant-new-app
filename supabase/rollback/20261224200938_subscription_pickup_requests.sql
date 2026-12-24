begin;
-- Recovery is intentionally non-destructive once customers have used the
-- feature. In that case disable only new submissions and roll forward instead.
do $$ begin
 if exists(select 1 from public.subscription_pickup_requests) then
  raise exception 'Pickup requests exist: preserve records; disable new submissions and roll forward';
 end if;
end $$;
drop trigger subscription_pickup_notification on public.subscription_pickup_requests;
drop function subscriptions.notify_pickup_request();
drop function public.update_subscription_pickup_request(uuid,text,text);
drop function public.staff_subscription_pickup_requests(uuid,text,integer);
drop function public.place_subscription_pickup_request(uuid,uuid,jsonb,text,date,text);
drop function public.my_subscription_pickup_request(text);
drop function public.my_subscription_pickup_requests(uuid,integer);
drop function public.subscription_pickup_products(uuid,uuid);
drop function public.subscription_pickup_branches(uuid);
drop function subscriptions.pickup_request_json(uuid);
drop table public.subscription_pickup_request_lines;
drop table subscriptions.pickup_request_secrets;
drop table public.subscription_pickup_requests;
drop sequence subscriptions.pickup_request_numbers;
notify pgrst,'reload schema';
commit;
