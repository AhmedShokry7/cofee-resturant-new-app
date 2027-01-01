param([string]$PgBin, [string]$WorkDir, [int]$Port)
$ErrorActionPreference = 'Stop'
$psql = Join-Path $PgBin 'psql.exe'
$env:PGHOST = '127.0.0.1'; $env:PGPORT = "$Port"; $env:PGUSER = 'postgres'; $env:PGPASSWORD = ''
$user = [guid]::NewGuid().ToString()
$branch = [guid]::NewGuid().ToString()
$category = [guid]::NewGuid().ToString()
$product = [guid]::NewGuid().ToString()
$first = [guid]::NewGuid().ToString()
$second = [guid]::NewGuid().ToString()
$tag = [guid]::NewGuid().ToString('N').Substring(0,12).ToUpperInvariant()
$oneFile = Join-Path $WorkDir "moyasar-reserve-$tag-one.sql"
$twoFile = Join-Path $WorkDir "moyasar-reserve-$tag-two.sql"
$sessions = @()
function Invoke-Psql([string]$Sql) {
  $out = & $psql -At -v ON_ERROR_STOP=1 -d postgres -c $Sql 2>&1
  if ($LASTEXITCODE -ne 0) { throw "psql failed: $($out -join "`n")" }
  return ($out -join "`n").Trim()
}
function Start-Psql([string]$App,[string]$File) {
  $info = [Diagnostics.ProcessStartInfo]::new()
  $info.FileName = $psql
  foreach ($arg in @('-At','-q','-v','ON_ERROR_STOP=1','-d','postgres','-f',$File)) { [void]$info.ArgumentList.Add($arg) }
  foreach ($key in @('PGHOST','PGPORT','PGUSER','PGPASSWORD')) { $info.Environment[$key] = [Environment]::GetEnvironmentVariable($key) }
  $info.Environment['PGAPPNAME'] = $App
  $info.UseShellExecute = $false; $info.CreateNoWindow = $true
  $info.RedirectStandardOutput = $true; $info.RedirectStandardError = $true
  $process = [Diagnostics.Process]::new(); $process.StartInfo = $info
  if (-not $process.Start()) { throw "Could not start $App" }
  $session = [pscustomobject]@{ Process=$process; Out=$process.StandardOutput.ReadToEndAsync(); Err=$process.StandardError.ReadToEndAsync() }
  $script:sessions += $session
  return $session
}
try {
  Invoke-Psql "insert into auth.users(id,email,email_confirmed_at,phone,phone_confirmed_at) values ('$user','reservation-$tag@test.local',now(),'+96655555555',now())" | Out-Null
  Invoke-Psql "insert into identity.profiles(id,full_name,email,phone,phone_verified_at,contact_phone) values ('$user','Reservation Test','reservation-$tag@test.local','+96655555555',now(),'+96655555555') on conflict(id) do update set phone_verified_at=excluded.phone_verified_at, contact_phone=excluded.contact_phone" | Out-Null
  Invoke-Psql "insert into core.branches(id,brand_id,code,name_ar,name_en,address,is_active,settings) values ('$branch','00000000-0000-4000-8000-000000000001','MRS_$tag','Test','Reservation Test','TEST ONLY',true,'{}'::jsonb)" | Out-Null
  Invoke-Psql "insert into catalog.categories(id,name_ar,name_en,slug) values ('$category','Test','Reservation Test','reservation-$tag')" | Out-Null
  Invoke-Psql "insert into catalog.products(id,category_id,sku,slug,name_ar,name_en,base_price,is_active) values ('$product','$category','MRS-$tag','reservation-product-$tag','Test Product','Reservation Product',10,true)" | Out-Null
  Invoke-Psql "insert into inventory.branch_stock(branch_id,product_id,variant_key,quantity_on_hand,allow_negative) values ('$branch','$product','00000000-0000-0000-0000-000000000000',10,false)" | Out-Null
  Invoke-Psql "select set_config('request.jwt.claim.sub','$user',false); select orders.replace_customer_cart('$branch',jsonb_build_array(jsonb_build_object('product_id','$product','quantity',1,'note','','option_value_ids','[]'::jsonb)))" | Out-Null
  $revision = Invoke-Psql "select revision from orders.carts where user_id='$user' and branch_id='$branch' and status='active'"
  $lines = @(@{ product_id=$product; quantity=1; note=''; option_value_ids=@() })
  $amount = '10'
  $payloadOne = @{ branch_id=$branch; lines=$lines; cart_revision=[int]$revision; idempotency_key="device-one-$tag"; fulfillment_type='pickup'; payment_method_code='card' } | ConvertTo-Json -Depth 5 -Compress
  $payloadTwo = @{ branch_id=$branch; lines=$lines; cart_revision=[int]$revision; idempotency_key="device-two-$tag"; fulfillment_type='pickup'; payment_method_code='card' } | ConvertTo-Json -Depth 5 -Compress
  @"
begin;
set local role service_role;
set local "request.jwt.claim.role" = 'service_role';
select public.reserve_moyasar_checkout_intent('$user','$first','device-one-$tag','$payloadOne'::jsonb,$amount,'SAR');
select pg_sleep(10);
commit;
"@ | Set-Content -LiteralPath $oneFile -Encoding utf8
  @"
begin;
set local role service_role;
set local "request.jwt.claim.role" = 'service_role';
select public.reserve_moyasar_checkout_intent('$user','$second','device-two-$tag','$payloadTwo'::jsonb,$amount,'SAR');
commit;
"@ | Set-Content -LiteralPath $twoFile -Encoding utf8
  $holderApp = "moyasar-reserve-holder-$tag"
  $waiterApp = "moyasar-reserve-waiter-$tag"
  $holder = Start-Psql $holderApp $oneFile
  $held = $false
  for ($i=0; $i -lt 150; $i++) {
    if ((Invoke-Psql "select count(*) from pg_stat_activity where application_name='$holderApp' and query ilike '%pg_sleep%'") -eq '1') { $held = $true; break }
    if ($holder.Process.HasExited) { break }; Start-Sleep -Milliseconds 100
  }
  if (-not $held) { throw "First reservation did not hold its transaction lock. holder_exit=$($holder.Process.HasExited); stdout=$($holder.Out.Result); stderr=$($holder.Err.Result)" }
  $waiter = Start-Psql $waiterApp $twoFile
  $blocked = $false
  for ($i=0; $i -lt 50; $i++) {
    if ((Invoke-Psql "select count(*) from pg_stat_activity where application_name='$waiterApp' and wait_event_type='Lock'") -eq '1') { $blocked = $true; break }
    if ($waiter.Process.HasExited) { break }; Start-Sleep -Milliseconds 100
  }
  if (-not $blocked) { throw 'Second device did not wait for the first reservation' }
  foreach ($session in @($holder,$waiter)) {
    if (-not $session.Process.WaitForExit(12000)) { throw 'Reservation session timed out' }
    if ($session.Process.ExitCode -ne 0) { throw "Reservation failed: $($session.Err.Result)" }
  }
  $rows = Invoke-Psql "select count(*) || ':' || (array_agg(payment_id))[1]::text from public.moyasar_checkout_intents where user_id='$user' and checkout_payload->>'cart_revision'='$revision'"
  if ($rows -ne "1:$first") { throw "Two devices allocated different attempts: $rows" }
  if (-not $waiter.Out.Result.Contains($first)) { throw 'Second device did not receive the original payment ID' }
  if (-not $waiter.Out.Result.Contains('"same_checkout": false')) { throw 'Different checkout key was not flagged for recovery' }
  Write-Host 'ok   two devices serialize on cart revision and share the original provider UUID'
} finally {
  foreach ($session in $script:sessions) {
    if ($null -ne $session -and -not $session.Process.HasExited) { try { $session.Process.Kill($true); $session.Process.WaitForExit() } catch {} }
  }
  try {
    Invoke-Psql "delete from public.moyasar_checkout_intents where user_id='$user'; delete from orders.cart_items where cart_id in (select id from orders.carts where user_id='$user' and branch_id='$branch'); delete from orders.carts where user_id='$user' and branch_id='$branch'; delete from inventory.branch_stock where branch_id='$branch' and product_id='$product'; delete from catalog.product_tax_assignment_audit where product_id='$product'; alter table catalog.product_tax_assignments disable trigger product_tax_assignment_immutable; delete from catalog.product_tax_assignments where product_id='$product'; alter table catalog.product_tax_assignments enable trigger product_tax_assignment_immutable; delete from catalog.products where id='$product'; delete from catalog.categories where id='$category'; delete from core.branches where id='$branch'; delete from identity.profiles where id='$user'; delete from auth.users where id='$user'" | Out-Null
  } catch { Write-Error "Fixture cleanup failed: $_" }
  foreach ($file in @($oneFile,$twoFile)) { if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file -Force } }
}
