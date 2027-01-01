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
$user = [guid]::NewGuid().ToString()
$branch = [guid]::NewGuid().ToString()
$category = [guid]::NewGuid().ToString()
$product = [guid]::NewGuid().ToString()
$payment = [guid]::NewGuid().ToString()
$key = "payment-finalize-$tag"
$phoneDigits = '{0:D8}' -f ([Convert]::ToUInt64($tag.Substring(0, 8), 16) % 100000000)
$phone = "+9665$phoneDigits"
$holderApp = "payment-finalize-holder-$tag"
$waiterApp = "payment-finalize-waiter-$tag"
$setup = Join-Path $WorkDir "payment-finalize-$tag-setup.sql"
$holderSql = Join-Path $WorkDir "payment-finalize-$tag-holder.sql"
$waiterSql = Join-Path $WorkDir "payment-finalize-$tag-waiter.sql"
$cleanupSql = Join-Path $WorkDir "payment-finalize-$tag-cleanup.sql"
$holder = $null
$waiter = $null
$cleanupError = $null

function Invoke-Psql([string[]] $ArgsList) {
  $output = & $psql @ArgsList 2>&1
  if ($LASTEXITCODE -ne 0) {
    throw "psql failed ($LASTEXITCODE): $($output -join "`n")"
  }
  return $output
}

function Start-Psql([string] $ApplicationName, [string] $File) {
  $info = [System.Diagnostics.ProcessStartInfo]::new()
  $info.FileName = $psql
  foreach ($argument in @('-A', '-t', '-v', 'ON_ERROR_STOP=1', '-d', 'postgres', '-f', $File)) {
    [void] $info.ArgumentList.Add($argument)
  }
  $info.Environment['PGHOST'] = $env:PGHOST
  $info.Environment['PGPORT'] = $env:PGPORT
  $info.Environment['PGUSER'] = $env:PGUSER
  $info.Environment['PGPASSWORD'] = $env:PGPASSWORD
  $info.Environment['PGAPPNAME'] = $ApplicationName
  $info.UseShellExecute = $false
  $info.CreateNoWindow = $true
  $info.RedirectStandardOutput = $true
  $info.RedirectStandardError = $true
  $process = [System.Diagnostics.Process]::new()
  $process.StartInfo = $info
  if (-not $process.Start()) { throw "Could not start psql for $ApplicationName" }
  return [pscustomobject]@{
    Process = $process
    Out = $process.StandardOutput.ReadToEndAsync()
    Err = $process.StandardError.ReadToEndAsync()
  }
}

try {
  @"
\set ON_ERROR_STOP on
begin;
insert into auth.users (id, email, email_confirmed_at, phone, phone_confirmed_at)
values ('$user', 'payment-finalize-$tag@test.local', now(), '$phone', now());
insert into identity.profiles (id, full_name, email, phone, phone_verified_at, contact_phone)
values ('$user', 'Payment Finalize Test', 'payment-finalize-$tag@test.local', '$phone', now(), '$phone')
on conflict (id) do update
  set phone=excluded.phone,
      phone_verified_at=excluded.phone_verified_at,
      contact_phone=excluded.contact_phone;
insert into core.branches (id, brand_id, code, name_ar, name_en, address, is_active, settings)
values ('$branch', '00000000-0000-4000-8000-000000000001', 'PAYFIN_$tag', 'اختبار الدفع', 'Payment Finalize Test', 'TEST ONLY', true, '{}'::jsonb);
insert into catalog.categories (id, name_ar, name_en, slug)
values ('$category', 'اختبار فقط', 'Test Only', 'payment-finalize-$tag');
insert into catalog.products (id, category_id, sku, slug, name_ar, name_en, base_price, is_active)
values ('$product', '$category', 'PAYFIN-$tag', 'payment-finalize-product-$tag', 'منتج اختبار الدفع', 'Payment Finalize Product', 10.00, true);
insert into inventory.branch_stock (branch_id, product_id, variant_key, quantity_on_hand, allow_negative)
values ('$branch', '$product', '00000000-0000-0000-0000-000000000000', 10, false);
select set_config('request.jwt.claim.sub', '$user', false);
select * from orders.replace_customer_cart('$branch', jsonb_build_array(jsonb_build_object(
  'product_id', '$product', 'quantity', 1, 'note', '', 'option_value_ids', '[]'::jsonb
)));
select set_config('request.jwt.claim.role','service_role',true);
do `$reserve`$
declare
  v_lines jsonb := jsonb_build_array(jsonb_build_object(
    'product_id', '$product', 'quantity', 1, 'note', '', 'option_value_ids', '[]'::jsonb
  ));
  v_quote record;
  v_revision bigint;
begin
  select * into v_quote from public.quote_checkout(
    '$branch',v_lines,'pickup',null,null,null,
    (select revision from orders.carts where user_id='$user' and branch_id='$branch' and status='active')
  );
  select revision into v_revision from orders.carts
   where user_id='$user' and branch_id='$branch' and status='active';
  perform public.reserve_moyasar_checkout_intent(
    '$user','$payment','$key',jsonb_build_object(
      'branch_id','$branch','lines',v_lines,'cart_revision',v_revision,
      'idempotency_key','$key','fulfillment_type','pickup','payment_method_code','card'
    ),v_quote.grand_total,v_quote.currency_code
  );
end;
`$reserve`$;
update public.moyasar_checkout_intents set status='captured' where payment_id='$payment';
reset role;
commit;
"@ | Set-Content -LiteralPath $setup -Encoding utf8
  Invoke-Psql @('-v', 'ON_ERROR_STOP=1', '-d', 'postgres', '-f', $setup) | Out-Null

  @"
\set ON_ERROR_STOP on
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub', '$user', true);
select 'result-A:' || (public.finalize_moyasar_checkout('$payment', null)->>'order_id');
select pg_sleep(4);
commit;
"@ | Set-Content -LiteralPath $holderSql -Encoding utf8

  @"
\set ON_ERROR_STOP on
begin;
set local role authenticated;
select set_config('request.jwt.claim.sub', '$user', true);
select 'result-B:' || (public.finalize_moyasar_checkout('$payment', null)->>'order_id');
commit;
"@ | Set-Content -LiteralPath $waiterSql -Encoding utf8

  $holder = Start-Psql $holderApp $holderSql
  $holderReady = $false
  for ($attempt = 0; $attempt -lt 80; $attempt++) {
    $count = (Invoke-Psql @('-At', '-d', 'postgres', '-c', "select count(*) from pg_stat_activity where application_name='$holderApp' and query ilike '%pg_sleep%';")).Trim()
    if ($count -eq '1') { $holderReady = $true; break }
    if ($holder.Process.HasExited) { break }
    Start-Sleep -Milliseconds 100
  }
  if (-not $holderReady) { throw 'Payment finalizer did not reach the lock-holding sleep.' }

  $waiter = Start-Psql $waiterApp $waiterSql
  $observedWait = $false
  for ($attempt = 0; $attempt -lt 80; $attempt++) {
    $count = (Invoke-Psql @('-At', '-d', 'postgres', '-c', "select count(*) from pg_stat_activity where application_name='$waiterApp' and wait_event_type='Lock';")).Trim()
    if ($count -eq '1') { $observedWait = $true; break }
    if ($waiter.Process.HasExited) { break }
    Start-Sleep -Milliseconds 100
  }
  if (-not $observedWait) { throw 'Concurrent payment finalization did not observably wait on a database lock.' }

  if (-not $holder.Process.WaitForExit(15000)) { throw 'First payment finalizer did not finish.' }
  if ($holder.Process.ExitCode -ne 0) { throw "First payment finalizer failed: $($holder.Err.Result)" }
  if (-not $waiter.Process.WaitForExit(15000)) { throw 'Second payment finalizer did not finish after the lock was released.' }
  if ($waiter.Process.ExitCode -ne 0) { throw "Second payment finalizer failed: $($waiter.Err.Result)" }

  $holderText = "$($holder.Out.Result)`n$($holder.Err.Result)"
  $waiterText = "$($waiter.Out.Result)`n$($waiter.Err.Result)"
  $firstOrder = [regex]::Match($holderText, "(?m)^result-A:([0-9a-f-]{36})\s*$").Groups[1].Value
  $secondOrder = [regex]::Match($waiterText, "(?m)^result-B:([0-9a-f-]{36})\s*$").Groups[1].Value
  if (-not $firstOrder -or $firstOrder -ne $secondOrder) {
    throw "Concurrent finalizers returned different orders: '$firstOrder' / '$secondOrder'"
  }

  $check = @"
select case when
  (select count(*) from orders.orders where user_id='$user' and idempotency_key='$key') = 1
  and (select count(*) from payments.payment_transactions where provider='moyasar' and provider_reference='$payment' and order_id='$firstOrder' and status='captured') = 1
  and (select count(*) from orders.order_items where order_id='$firstOrder') = 1
  and (select count(*) from inventory.stock_movements where reference_type='order' and reference_id='$firstOrder' and reason='sale') = 1
  and exists (select 1 from public.moyasar_checkout_intents where payment_id='$payment' and status='finalized' and order_id='$firstOrder')
  and exists (select 1 from orders.orders where id='$firstOrder' and payment_status='paid')
then 'PASS' else 'FAIL' end;
"@
  $verdict = (Invoke-Psql @('-At', '-d', 'postgres', '-c', $check)).Trim()
  if ($verdict -ne 'PASS') { throw "Payment finalization consistency assertions failed: $verdict" }

  Write-Host 'ok   concurrent payment finalizers serialize to one paid order and one captured transaction'
} finally {
  foreach ($session in @($waiter, $holder)) {
    if ($null -ne $session -and -not $session.Process.HasExited) {
      try { $session.Process.Kill($true); $session.Process.WaitForExit() } catch { }
    }
  }

  if (Test-Path -LiteralPath $setup) {
    @"
begin;
alter table orders.invoices disable trigger tr_invoices_immutable;
alter table orders.invoice_adjustments disable trigger tr_invoice_adjustments_immutable;
delete from orders.invoice_adjustments where invoice_id in (select id from orders.invoices where order_id in (select id from orders.orders where user_id='$user' and idempotency_key='$key'));
delete from orders.invoice_documents where invoice_id in (select id from orders.invoices where order_id in (select id from orders.orders where user_id='$user' and idempotency_key='$key'));
delete from payments.payment_refunds where order_id in (select id from orders.orders where user_id='$user' and idempotency_key='$key');
delete from orders.delivery_handovers where order_id in (select id from orders.orders where user_id='$user' and idempotency_key='$key');
delete from orders.delivery_events where order_id in (select id from orders.orders where user_id='$user' and idempotency_key='$key');
delete from orders.delivery_cash_collections where order_id in (select id from orders.orders where user_id='$user' and idempotency_key='$key');
delete from orders.delivery_assignments where order_id in (select id from orders.orders where user_id='$user' and idempotency_key='$key');
delete from orders.invoices where order_id in (select id from orders.orders where user_id='$user' and idempotency_key='$key');
alter table orders.invoice_adjustments enable trigger tr_invoice_adjustments_immutable;
alter table orders.invoices enable trigger tr_invoices_immutable;
alter table payments.moyasar_order_refund_snapshots disable trigger tr_refund_snapshot_immutable;
delete from payments.moyasar_order_refund_snapshots where order_id in (select id from orders.orders where user_id='$user' and idempotency_key='$key');
alter table payments.moyasar_order_refund_snapshots enable trigger tr_refund_snapshot_immutable;
delete from orders.order_items where order_id in (select id from orders.orders where user_id='$user' and idempotency_key='$key');
delete from orders.customer_issues where order_id in (select id from orders.orders where user_id='$user' and idempotency_key='$key');
delete from inventory.stock_movements where reference_id in (select id from orders.orders where user_id='$user' and idempotency_key='$key');
delete from public.moyasar_checkout_intents where payment_id='$payment';
delete from orders.orders where user_id='$user' and idempotency_key='$key';
delete from orders.cart_items where cart_id in (select id from orders.carts where user_id='$user' and branch_id='$branch');
delete from orders.carts where user_id='$user' and branch_id='$branch';
delete from inventory.branch_stock where branch_id='$branch' and product_id='$product';
delete from catalog.product_tax_assignment_audit where product_id='$product';
alter table catalog.product_tax_assignments disable trigger product_tax_assignment_immutable;
delete from catalog.product_tax_assignments where product_id='$product';
alter table catalog.product_tax_assignments enable trigger product_tax_assignment_immutable;
delete from catalog.products where id='$product';
delete from catalog.categories where id='$category';
delete from core.branches where id='$branch';
delete from identity.profiles where id='$user';
delete from auth.users where id='$user';
commit;
"@ | Set-Content -LiteralPath $cleanupSql -Encoding utf8
    try {
      Invoke-Psql @('-v', 'ON_ERROR_STOP=1', '-d', 'postgres', '-f', $cleanupSql) | Out-Null
      $cleanupCheck = @"
select
  (select count(*) from auth.users where id='$user') || '|' ||
  (select count(*) from orders.orders where user_id='$user' and idempotency_key='$key') || '|' ||
  (select count(*) from public.moyasar_checkout_intents where payment_id='$payment') || '|' ||
  (select count(*) from core.branches where id='$branch') || '|' ||
  (select count(*) from catalog.categories where id='$category') || '|' ||
  (select count(*) from catalog.products where id='$product') || '|' ||
  (select count(*) from inventory.branch_stock where branch_id='$branch' and product_id='$product');
"@
      $cleanupState = ((Invoke-Psql @('-At', '-d', 'postgres', '-c', $cleanupCheck)) -join '').Trim()
      if ($cleanupState -ne '0|0|0|0|0|0|0') {
        throw "Synthetic records remain after cleanup: $cleanupState"
      }
    } catch {
      $cleanupError = $_.Exception.Message
    }
  }

  foreach ($file in @($setup, $holderSql, $waiterSql, $cleanupSql)) {
    if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file -Force }
  }
  if ($cleanupError) { throw "Synthetic payment-finalization cleanup failed: $cleanupError" }
}
