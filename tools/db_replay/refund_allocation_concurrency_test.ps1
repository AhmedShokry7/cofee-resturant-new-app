param(
  [Parameter(Mandatory = $true)][string] $PgBin,
  [Parameter(Mandatory = $true)][string] $WorkDir,
  [Parameter(Mandatory = $true)][int] $Port
)

$ErrorActionPreference = 'Stop'
$psql = Join-Path $PgBin 'psql.exe'
$env:PGHOST = '127.0.0.1'
$env:PGPORT = "$Port"
$env:PGUSER = 'postgres'
$env:PGPASSWORD = ''

$tag = [guid]::NewGuid().ToString('N').Substring(0, 12).ToUpperInvariant()
$lowerTag = $tag.ToLowerInvariant()
$customer = [guid]::NewGuid().ToString()
$staffUser = [guid]::NewGuid().ToString()
$staffId = [guid]::NewGuid().ToString()
$branch = [guid]::NewGuid().ToString()
$category = [guid]::NewGuid().ToString()
$product = [guid]::NewGuid().ToString()
$payment = [guid]::NewGuid().ToString()
$requestTwo = [guid]::NewGuid().ToString()
$requestWaiter = [guid]::NewGuid().ToString()
$key = "refund-allocation-$tag"
$phoneDigits = '{0:D8}' -f ([Convert]::ToUInt64($tag.Substring(0, 8), 16) % 100000000)
$phone = "+9665$phoneDigits"
$holderApp = "refund-allocation-holder-$tag"
$waiterApp = "refund-allocation-waiter-$tag"
$setup = Join-Path $WorkDir "refund-allocation-$tag-setup.sql"
$holderSql = Join-Path $WorkDir "refund-allocation-$tag-holder.sql"
$waiterSql = Join-Path $WorkDir "refund-allocation-$tag-waiter.sql"
$cleanupSql = Join-Path $WorkDir "refund-allocation-$tag-cleanup.sql"
$holder = $null
$waiter = $null
$orderId = $null

function Invoke-Psql([string[]] $ArgsList) {
  $output = & $psql @ArgsList 2>&1
  if ($LASTEXITCODE -ne 0) { throw "psql failed ($LASTEXITCODE): $($output -join "`n")" }
  return $output
}

function Start-Psql([string] $ApplicationName, [string] $File) {
  $info = [System.Diagnostics.ProcessStartInfo]::new()
  $info.FileName = $psql
  foreach ($argument in @('-A','-t','-v','ON_ERROR_STOP=1','-d','postgres','-f',$File)) {
    [void]$info.ArgumentList.Add($argument)
  }
  $info.Environment['PGHOST']=$env:PGHOST
  $info.Environment['PGPORT']=$env:PGPORT
  $info.Environment['PGUSER']=$env:PGUSER
  $info.Environment['PGPASSWORD']=$env:PGPASSWORD
  $info.Environment['PGAPPNAME']=$ApplicationName
  $info.UseShellExecute=$false
  $info.CreateNoWindow=$true
  $info.RedirectStandardOutput=$true
  $info.RedirectStandardError=$true
  $process=[System.Diagnostics.Process]::new()
  $process.StartInfo=$info
  if (-not $process.Start()) { throw "Could not start psql for $ApplicationName" }
  return [pscustomobject]@{
    Process=$process
    Out=$process.StandardOutput.ReadToEndAsync()
    Err=$process.StandardError.ReadToEndAsync()
  }
}

try {
  @"
\set ON_ERROR_STOP on
begin;
insert into auth.users(id,email,email_confirmed_at,phone,phone_confirmed_at) values
 ('$customer','refund-allocation-customer-$lowerTag@test.local',now(),'$phone',now()),
 ('$staffUser','refund-allocation-staff-$lowerTag@test.local',null,null,null);
insert into identity.profiles(id,full_name,email,phone,phone_verified_at,contact_phone) values
 ('$customer','Refund Allocation Customer','refund-allocation-customer-$lowerTag@test.local','$phone',now(),'$phone'),
 ('$staffUser','Refund Allocation Staff','refund-allocation-staff-$lowerTag@test.local',null,null,null)
on conflict(id) do update
  set phone=excluded.phone,
      phone_verified_at=excluded.phone_verified_at,
      contact_phone=excluded.contact_phone;
insert into identity.staff_members(id,user_id,status,full_name,email)
 values('$staffId','$staffUser','active','Refund Allocation Staff','refund-allocation-staff-$lowerTag@test.local');
insert into core.branches(id,brand_id,code,name_ar,name_en,address,is_active,settings)
 values('$branch','00000000-0000-4000-8000-000000000001','REFUND_$tag','اختبار الاسترداد','Refund Allocation Test','TEST ONLY',true,'{}'::jsonb);
insert into catalog.categories(id,name_ar,name_en,slug)
 values('$category','اختبار فقط','Test Only','refund-allocation-$tag');
insert into catalog.products(id,category_id,sku,slug,name_ar,name_en,base_price,is_active)
 values('$product','$category','REFUND-$tag','refund-allocation-product-$tag','منتج اختبار','Refund Allocation Product',10.00,true);
insert into inventory.branch_stock(branch_id,product_id,variant_key,quantity_on_hand,allow_negative)
 values('$branch','$product','00000000-0000-0000-0000-000000000000',10,false);
insert into identity.roles(code,name_ar,name_en,is_system)
 values('refund_allocation_concurrency','اختبار الاسترداد','Refund Allocation Test',false);
insert into identity.staff_roles(staff_id,role_id,branch_id)
 select '$staffId',id,'$branch' from identity.roles where code='refund_allocation_concurrency';
insert into identity.role_permissions(role_id,permission_id)
 select r.id,p.id from identity.roles r cross join identity.permissions p
 where r.code='refund_allocation_concurrency'
   and p.code in ('orders.cancel','payments.read','payments.refund.approve','payments.refund.configure');

select set_config('request.jwt.claim.sub','$customer',false);
select * from orders.replace_customer_cart('$branch',jsonb_build_array(jsonb_build_object(
 'product_id','$product','quantity',1,'note','','option_value_ids','[]'::jsonb)));
select set_config('request.jwt.claim.role','service_role',true);
do `$reserve`$
declare lines jsonb:=jsonb_build_array(jsonb_build_object(
 'product_id','$product','quantity',1,'note','','option_value_ids','[]'::jsonb)); q record; rev bigint;
begin
 select * into q from public.quote_checkout('$branch',lines,'pickup',null,null,null,
   (select revision from orders.carts where user_id='$customer' and branch_id='$branch' and status='active'));
 select revision into rev from orders.carts where user_id='$customer' and branch_id='$branch' and status='active';
 perform public.reserve_moyasar_checkout_intent('$customer','$payment','$key',jsonb_build_object(
   'branch_id','$branch','lines',lines,'cart_revision',rev,'idempotency_key','$key',
   'fulfillment_type','pickup','payment_method_code','card'),q.grand_total,q.currency_code);
end `$reserve`$;
update public.moyasar_checkout_intents set status='captured' where payment_id='$payment';
reset role;
set local role authenticated;
select set_config('request.jwt.claim.role','authenticated',true);
select set_config('request.jwt.claim.sub','$customer',true);
select public.finalize_moyasar_checkout('$payment',null);
reset role;
select set_config('test.refund_order_id',
  (select order_id::text from payments.payment_transactions
   where provider='moyasar' and provider_reference='$payment'),true);
select set_config('test.refund_item_id',
  (select id::text from orders.order_items where order_id=(
    select order_id from payments.payment_transactions
    where provider='moyasar' and provider_reference='$payment')),true);
set local role authenticated;
select set_config('request.jwt.claim.sub','$staffUser',true);
select public.admin_refund_policy('$branch','{"version":0,"allow_full":true,"allow_partial":true,"maximum_minor":100000,"approval_minor":1}'::jsonb);
select public.admin_refund_allocation_policy('$branch','{"version":0,"enabled":true,"allow_full":true,"allow_partial":true,"allow_product_level":true,"allow_quantity":true,"bundle_mode":"whole_bundle","discount_treatment":"refund_actual_paid","coupon_treatment":"refund_as_paid","delivery_refundable":false,"vat_treatment":"snapshot_exact","loyalty_earned_treatment":"retain","loyalty_redeemed_treatment":"retain","inventory_restoration":"no_restock","approval_minor":1,"required_reason":true}'::jsonb);
reset role;
commit;
"@ | Set-Content -LiteralPath $setup -Encoding utf8
  Invoke-Psql @('-v','ON_ERROR_STOP=1','-d','postgres','-f',$setup) | Out-Null

  $orderId=((Invoke-Psql @('-At','-d','postgres','-c',"select order_id from payments.payment_transactions where provider='moyasar' and provider_reference='$payment'"))-join'').Trim()
  if(-not $orderId){throw 'Committed checkout fixture has no captured payment order.'}
  $orderQuery="'$orderId'::uuid"
  $itemLookup=((Invoke-Psql @('-At','-d','postgres','-c',"select count(*)::text||'|'||coalesce(min(id::text),'') from orders.order_items where order_id=($orderQuery) and quantity=1"))-join'').Trim()
  $itemParts=$itemLookup.Split('|')
  if($itemParts.Count -ne 2 -or $itemParts[0] -ne '1' -or -not $itemParts[1]){
    throw "Expected exactly one one-unit order line for allocation contention; observed $itemLookup"
  }
  $itemQuery="'$($itemParts[1])'::uuid"
  @"
\set ON_ERROR_STOP on
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','$staffUser',true);
select 'holder:' || (public.admin_request_moyasar_refund_allocation(
  ($orderQuery),jsonb_build_array(jsonb_build_object('order_item_id',($itemQuery),'quantity',1,'return_confirmed',false)),
  false,'concurrent final allocation','$requestTwo',1)->>'review_id');
select pg_sleep(4);
commit;
"@ | Set-Content -LiteralPath $holderSql -Encoding utf8
  @"
\set ON_ERROR_STOP on
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub','$staffUser',true);
select public.admin_request_moyasar_refund_allocation(
  ($orderQuery),jsonb_build_array(jsonb_build_object('order_item_id',($itemQuery),'quantity',1,'return_confirmed',false)),
  false,'competing final unit allocation','$requestWaiter',1);
commit;
"@ | Set-Content -LiteralPath $waiterSql -Encoding utf8

  $holder=Start-Psql $holderApp $holderSql
  $holderReady=$false
  for($attempt=0;$attempt -lt 100;$attempt++){
    $count=(Invoke-Psql @('-At','-d','postgres','-c',"select count(*) from pg_stat_activity where application_name='$holderApp' and query ilike '%pg_sleep%';")).Trim()
    if($count -eq '1'){$holderReady=$true;break}
    if($holder.Process.HasExited){break}
    Start-Sleep -Milliseconds 100
  }
  if(-not $holderReady){
    $holderError="$($holder.Err.Result)`n$($holder.Out.Result)"
    throw "First allocation request did not reach its lock-holding sleep: $holderError"
  }
  $waiter=Start-Psql $waiterApp $waiterSql
  $observedWait=$false
  for($attempt=0;$attempt -lt 100;$attempt++){
    $count=(Invoke-Psql @('-At','-d','postgres','-c',"select count(*) from pg_stat_activity where application_name='$waiterApp' and wait_event_type='Lock';")).Trim()
    if($count -eq '1'){$observedWait=$true;break}
    if($waiter.Process.HasExited){break}
    Start-Sleep -Milliseconds 100
  }
  if(-not $observedWait){throw 'Competing allocation did not observably wait on a database lock.'}
  if(-not $holder.Process.WaitForExit(15000)){throw 'First allocation request did not finish.'}
  if($holder.Process.ExitCode -ne 0){throw "First allocation request failed: $($holder.Err.Result)"}
  if(-not $waiter.Process.WaitForExit(15000)){throw 'Competing allocation did not finish after lock release.'}
  if($waiter.Process.ExitCode -eq 0){throw 'Both concurrent requests reserved the same remaining allocation.'}
  $waiterError="$($waiter.Err.Result)`n$($waiter.Out.Result)"
  if($waiterError -notmatch 'an earlier refund is unresolved or awaiting execution'){
    throw "Competing allocation failed for an unexpected reason: $waiterError"
  }

  $state=@"
select
 (select count(*) from payments.refund_allocation_units u join orders.orders o on o.id=u.order_id
   where o.id='$orderId' and u.state='reserved')||'|'||
 (select count(distinct u.unit_index) from payments.refund_allocation_units u join orders.orders o on o.id=u.order_id
   where o.id='$orderId' and u.state='reserved')||'|'||
 (select count(*) from payments.refund_allocation_plans p join orders.orders o on o.id=p.order_id
   where o.id='$orderId')||'|'||
 (select count(*) from payments.refund_reviews r join orders.orders o on o.id=r.order_id
   where o.id='$orderId' and r.decision='pending');
"@
  $observed=((Invoke-Psql @('-At','-d','postgres','-c',$state))-join'').Trim()
  if($observed -ne '1|1|1|1'){
    throw "Expected exactly one active final-unit reservation and one committed request; observed $observed"
  }
  Write-Output 'PASS: concurrent same-line refund allocations serialized; one request reserved the final unit and the waiter failed closed.'
}
finally {
  foreach($entry in @($holder,$waiter)){
    if($entry -and -not $entry.Process.HasExited){try{$entry.Process.Kill()}catch{}}
  }
  $cleanup=@"
\set ON_ERROR_STOP on
begin;
alter table payments.refund_allocation_audit disable trigger tr_refund_allocation_audit_append_only;
delete from payments.refund_allocation_audit where review_id in (select id from payments.refund_reviews where order_id='$orderId');
delete from payments.refund_allocation_inventory_effects where order_id='$orderId';
delete from payments.refund_allocation_loyalty_effects where order_id='$orderId';
delete from payments.refund_allocation_effects where order_id='$orderId';
delete from payments.refund_financial_adjustments where order_id='$orderId';
delete from payments.refund_allocation_units where order_id='$orderId';
delete from payments.refund_allocation_plans where order_id='$orderId';
delete from payments.refund_reviews where order_id='$orderId';
alter table payments.refund_allocation_audit enable trigger tr_refund_allocation_audit_append_only;
delete from payments.refund_allocation_policies where branch_id='$branch';
delete from payments.refund_policy where branch_id='$branch';
alter table orders.invoices disable trigger tr_invoices_immutable;
alter table orders.invoice_adjustments disable trigger tr_invoice_adjustments_immutable;
delete from orders.invoice_adjustments where invoice_id in (select id from orders.invoices where order_id='$orderId');
delete from orders.invoice_documents where invoice_id in (select id from orders.invoices where order_id='$orderId');
delete from orders.invoices where order_id='$orderId';
alter table orders.invoice_adjustments enable trigger tr_invoice_adjustments_immutable;
alter table orders.invoices enable trigger tr_invoices_immutable;
alter table payments.moyasar_order_refund_snapshots disable trigger tr_refund_snapshot_immutable;
delete from payments.moyasar_order_refund_snapshots where order_id='$orderId';
alter table payments.moyasar_order_refund_snapshots enable trigger tr_refund_snapshot_immutable;
delete from payments.payment_transactions where order_id='$orderId';
delete from public.moyasar_checkout_intents where payment_id='$payment';
delete from orders.order_items where order_id='$orderId';
delete from inventory.stock_movements where reference_id='$orderId';
delete from orders.orders where id='$orderId';
delete from orders.cart_items where cart_id in (select id from orders.carts where user_id='$customer' and branch_id='$branch');
delete from orders.carts where user_id='$customer' and branch_id='$branch';
delete from inventory.branch_stock where branch_id='$branch' and product_id='$product';
delete from catalog.product_tax_assignment_audit where product_id='$product';
alter table catalog.product_tax_assignments disable trigger product_tax_assignment_immutable;
delete from catalog.product_tax_assignments where product_id='$product';
alter table catalog.product_tax_assignments enable trigger product_tax_assignment_immutable;
delete from identity.staff_roles where staff_id='$staffId';
delete from hr.employment_records where staff_id='$staffId';
delete from identity.staff_members where id='$staffId';
delete from identity.role_permissions where role_id in (select id from identity.roles where code='refund_allocation_concurrency');
delete from identity.roles where code='refund_allocation_concurrency';
delete from catalog.products where id='$product';
delete from catalog.categories where id='$category';
delete from core.branches where id='$branch';
delete from identity.profiles where id in ('$customer','$staffUser');
delete from auth.users where id in ('$customer','$staffUser');
commit;
"@
  if ($orderId) {
    $cleanup | Set-Content -LiteralPath $cleanupSql -Encoding utf8
    try {
      Invoke-Psql @('-v','ON_ERROR_STOP=1','-d','postgres','-f',$cleanupSql) | Out-Null
    } catch {
      Write-Error "Synthetic refund-allocation cleanup failed: $($_.Exception.Message)"
    }
  }
  foreach($file in @($setup,$holderSql,$waiterSql,$cleanupSql)){
    if(Test-Path -LiteralPath $file){Remove-Item -LiteralPath $file -Force}
  }
}
