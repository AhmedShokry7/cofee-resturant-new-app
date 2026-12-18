$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$manifestPath = Join-Path $root '.tmp/phase3-order-uat-manifest.json'
if (Test-Path $manifestPath) { throw 'A Phase 3 order manifest already exists; refusing a second order run.' }

$config = @{}
foreach ($file in @((Join-Path $root '.env'), (Join-Path $root '.env.phase2.local'))) {
  foreach ($line in [System.IO.File]::ReadAllLines($file)) {
    if ($line -match '^([A-Z][A-Z0-9_]*)=(.*)$') {
      $value = $Matches[2].Trim().Trim('"').Trim("'")
      $config[$Matches[1]] = $value
    }
  }
}
$base = $config['SUPABASE_URL'].TrimEnd('/')
if (([Uri]$base).Host -ne 'webzzasosevzymftgszn.supabase.co') { throw 'TEST project guard failed.' }
$key = $config['SUPABASE_PUBLISHABLE_KEY']
if ($key -ne $config['E2E_SUPABASE_KEY']) { throw 'Public key mismatch.' }
$slug = 'phase3-order-uat-' + [Guid]::NewGuid().ToString('N').Substring(0,12)
$manifest = [ordered]@{ project='webzzasosevzymftgszn'; slug=$slug; idempotency_key=[Guid]::NewGuid().ToString(); stage='prepared'; product_id=$null; order_id=$null; order_number=$null; status=$null }
function Save-Manifest { [System.IO.File]::WriteAllText($manifestPath,($manifest | ConvertTo-Json -Depth 8),[System.Text.UTF8Encoding]::new($false)) }
function Call-Api($method,$path,$token,$body=$null) {
  $headers = @{ apikey=$key; Authorization="Bearer $token" }
  $params = @{ Method=$method; Uri="$base$path"; Headers=$headers; ErrorAction='Stop' }
  if ($null -ne $body) { $params['ContentType']='application/json'; $params['Body']=($body | ConvertTo-Json -Depth 12 -Compress) }
  return Invoke-RestMethod @params
}
function Sign-In($email,$password) {
  $response = Call-Api 'POST' '/auth/v1/token?grant_type=password' $key @{email=$email;password=$password}
  if (!$response.access_token) { throw 'TEST sign-in failed.' }
  return $response.access_token
}
function Get-ArrayLength($path,$token) {
  $response = Invoke-WebRequest -UseBasicParsing -Method Get -Uri "$base$path" -Headers @{apikey=$key;Authorization="Bearer $token"} -ErrorAction Stop
  $document = [System.Text.Json.JsonDocument]::Parse($response.Content)
  try { return $document.RootElement.GetArrayLength() } finally { $document.Dispose() }
}
Save-Manifest
$ownerToken = $null
try {
  $ownerToken = Sign-In $config['E2E_ADMIN_EMAIL'] $config['E2E_ADMIN_PASSWORD']
  $customerToken = Sign-In $config['TEST_USER_EMAIL'] $config['TEST_USER_PASSWORD']
  $customerBToken = Sign-In $config['TEST_USER_B_EMAIL'] $config['TEST_USER_B_PASSWORD']
  $branchId='9e438aaf-ddde-4b7c-8331-d5a0627ab50c'
  $categoryId='02ee6bbc-8568-4971-952c-779a7f98503a'
  $branch = @(Call-Api 'GET' "/rest/v1/branches?id=eq.$branchId&select=id,is_active" $customerToken)
  if ($branch.Count -ne 1 -or $branch[0].is_active -ne $true) { throw 'Expected active TEST branch was not found.' }
  $payload = @{
    p_product_id=$null; p_name_ar="منتج اختبار $slug"; p_name_en="Phase 3 UAT $slug"
    p_description_ar='اختبار فقط - لا تحضّر الطلب'; p_description_en='TEST ONLY - DO NOT FULFIL'
    p_sku=$null; p_slug=$slug; p_base_price=1.0; p_compare_at_price=$null
    p_category_id=$categoryId; p_image_url=$null; p_is_featured=$false; p_is_active=$true
    p_prep_minutes=5; p_discount_percentage=$null; p_discount_starts_at=$null
    p_discount_ends_at=$null; p_calories=$null; p_allergens=@(); p_stock_quantity=10; p_branch_id=$branchId
  }
  $product = Call-Api 'POST' '/rest/v1/rpc/admin_save_product' $ownerToken $payload
  if (!$product.id -or $product.slug -ne $slug) { throw 'Created product did not match unique marker.' }
  $manifest.product_id=$product.id; $manifest.stage='product_created'; Save-Manifest
  $publicProduct = @(Call-Api 'GET' "/rest/v1/products?id=eq.$($product.id)&select=id,slug,is_active,base_price" $customerToken)
  if ($publicProduct.Count -ne 1 -or $publicProduct[0].slug -ne $slug) { throw 'Product not visible in customer catalogue.' }
  $lines=@(@{product_id=$product.id;quantity=1;note='PHASE3 TEST';option_value_ids=@()})
  $quote = @(Call-Api 'POST' '/rest/v1/rpc/quote_checkout' $customerToken @{p_branch_id=$branchId;p_lines=$lines;p_fulfillment_type='pickup'})
  if ($quote.Count -ne 1 -or [decimal]$quote[0].grand_total -le 0 -or [decimal]$quote[0].grand_total -gt 5) { throw 'Unexpected checkout quote; order not placed.' }
  $manifest.stage='quote_verified'; Save-Manifest
  $order = @(Call-Api 'POST' '/rest/v1/rpc/place_order_with_quote' $customerToken @{
    p_branch_id=$branchId; p_lines=$lines; p_idempotency_key=$manifest.idempotency_key
    p_fulfillment_type='pickup'; p_expected_total=[decimal]$quote[0].grand_total
    p_note='PHASE3 TEST - DO NOT FULFIL'
  })
  if ($order.Count -ne 1 -or !$order[0].order_id) { throw 'Order RPC returned no order ID; inspect saved idempotency key before any retry.' }
  $manifest.order_id=$order[0].order_id; $manifest.order_number=$order[0].order_number; $manifest.stage='order_created'; Save-Manifest
  $orderPath = "/rest/v1/orders?id=eq.$($manifest.order_id)&select=id,user_id,status,grand_total"
  $ownCount = Get-ArrayLength $orderPath $customerToken
  $otherCount = Get-ArrayLength $orderPath $customerBToken
  if ($ownCount -ne 1 -or $otherCount -ne 0) { throw 'Order ownership RLS check failed.' }
  $own = @(Call-Api 'GET' $orderPath $customerToken)
  $matrix = Call-Api 'POST' '/rest/v1/rpc/admin_order_status_matrix' $ownerToken @{}
  $current = [string]$own[0].status
  if (@($matrix.matrix.$current) -contains 'cancelled') {
    $null = Call-Api 'POST' '/rest/v1/rpc/admin_update_order_status' $ownerToken @{p_order_id=$manifest.order_id;p_status='cancelled'}
    $manifest.stage='order_cancelled'; $manifest.status='cancelled'; Save-Manifest
  } else {
    $manifest.stage='order_created_no_cancel_edge'; $manifest.status=$current; Save-Manifest
  }
  $after = @(Call-Api 'GET' "/rest/v1/orders?id=eq.$($manifest.order_id)&select=id,status" $customerToken)
  if ($after.Count -ne 1) { throw 'Customer could not read own order after status check.' }
  $manifest.status=$after[0].status; $manifest.stage='verified'; Save-Manifest
  Write-Output "order_uat=pass product_visible=true own_order=1 other_order=0 order_id=$($manifest.order_id) status=$($manifest.status)"
} catch {
  $status = if ($_.Exception.Response) { [string][int]$_.Exception.Response.StatusCode } else { 'n/a' }
  Write-Output "order_uat=failed stage=$($manifest.stage) http_status=$status; inspect ignored manifest before any retry"
  exit 1
} finally {
  if ($ownerToken -and $manifest.product_id -and $manifest.stage -ne 'prepared') {
    try {
      $null = Call-Api 'POST' '/rest/v1/rpc/admin_delete_product' $ownerToken @{p_product_id=$manifest.product_id}
      $manifest['product_deactivated']=$true; Save-Manifest
    } catch {
      $manifest['product_deactivated']=$false; Save-Manifest
    }
  }
}
