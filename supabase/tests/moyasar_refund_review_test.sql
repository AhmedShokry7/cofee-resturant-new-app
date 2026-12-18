-- Rollback-only branch and remaining-balance contract for the admin partial
-- refund preparation RPC. No provider request or production row is touched.
\set ON_ERROR_STOP on
begin;
insert into auth.users(id,email) values
 ('8f930000-0000-4000-8000-000000000001','partial-customer@test.local'),
 ('8f930000-0000-4000-8000-000000000002','partial-staff@test.local');
insert into identity.staff_members(id,user_id,status,full_name,email) values
 ('8f930000-0000-4000-8000-000000000003',
  '8f930000-0000-4000-8000-000000000002','active','Partial Staff','partial-staff@test.local');
insert into identity.roles(code,name_ar,name_en,is_system) values
 ('moyasar_partial_test','اختبار','Partial Test',false);
insert into core.branches(id,brand_id,code,name_ar,name_en,address,is_active,settings)
 values ('8f930000-0000-4000-8000-000000000004',
 '00000000-0000-4000-8000-000000000001',
 'MOYASAR_PARTIAL_TEST','اختبار','Partial Test','TEST ONLY',true,'{}'::jsonb);
insert into identity.staff_roles(staff_id,role_id,branch_id)
 select '8f930000-0000-4000-8000-000000000003',id,
   '8f930000-0000-4000-8000-000000000004'
 from identity.roles where code='moyasar_partial_test';
insert into identity.role_permissions(role_id,permission_id)
 select r.id,p.id from identity.roles r join identity.permissions p
   on p.code in ('orders.cancel','payments.read')
   where r.code='moyasar_partial_test';
insert into orders.orders(id,order_number,user_id,branch_id,fulfillment_type,
 status,payment_status,subtotal,grand_total,idempotency_key)
 values ('8f930000-0000-4000-8000-000000000005','MOYASAR-PARTIAL-TEST',
 '8f930000-0000-4000-8000-000000000001',
 '8f930000-0000-4000-8000-000000000004','pickup',
 'completed','paid',10,10,'moyasar-partial-test');
insert into payments.payment_transactions(id,order_id,provider,provider_reference,
 amount,currency_code,status,verified_by_server)
 values ('8f930000-0000-4000-8000-000000000006',
 '8f930000-0000-4000-8000-000000000005','moyasar',
 '8f930000-0000-4000-8000-000000000007',10,'SAR','captured',true);
insert into identity.role_permissions(role_id,permission_id)
 select r.id,p.id from identity.roles r cross join identity.permissions p
 where r.code='moyasar_partial_test' and p.code in ('payments.refund.approve','payments.refund.configure');
insert into auth.users(id,email) values('8f930000-0000-4000-8000-000000000008','approval@test.local');
insert into identity.staff_members(id,user_id,status,full_name,email)
 values('8f930000-0000-4000-8000-000000000009','8f930000-0000-4000-8000-000000000008','active','Approval','approval@test.local');
insert into identity.staff_roles(staff_id,role_id,branch_id)
 select '8f930000-0000-4000-8000-000000000009',id,'8f930000-0000-4000-8000-000000000004'
 from identity.roles where code='moyasar_partial_test';
set local "request.jwt.claim.role"='authenticated';
set local "request.jwt.claim.sub"='8f930000-0000-4000-8000-000000000002';
do $test$
declare
 o uuid:='8f930000-0000-4000-8000-000000000005';
 t uuid:='8f930000-0000-4000-8000-000000000006';
 staff uuid:=auth.uid(); review uuid; result jsonb;
begin
 perform public.admin_refund_policy('8f930000-0000-4000-8000-000000000004',
  '{"version":0,"maximum_minor":900,"approval_minor":200,"allow_full":true,"allow_partial":true}');
 begin
  perform public.admin_request_refund_review(o,null,'test');
  raise exception 'limit bypass';
 exception when check_violation then null; end;
 result:=public.admin_request_refund_review(o,300,'fixture');
 review:=(result->>'id')::uuid;
 if result->>'decision'<>'pending' or review is null then raise exception 'approval missing'; end if;
 begin
   perform public.admin_decide_refund(review,true);
   raise exception 'self approval';
 exception when insufficient_privilege then null; end;
 begin
   perform public.claim_payment_refund(t,3,'test','admin-partial-'||review,staff);
   raise exception 'bypassed review';
 exception when insufficient_privilege then null; end;
 perform set_config('request.jwt.claim.sub','8f930000-0000-4000-8000-000000000008',true);
 perform public.admin_decide_refund(review,true);
 perform public.claim_payment_refund(t,3,'test','admin-partial-'||review,staff);
 if not exists(select from payments.refund_reviews where id=review and refund_id is not null)
   or jsonb_array_length(public.admin_refund_reviews())=0 then raise exception 'review link missing'; end if;
end $test$;
rollback;
