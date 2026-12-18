$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$manifestPath=Join-Path $root '.tmp/phase3-order-uat-manifest.json'
if (!(Test-Path $manifestPath)) { throw 'No existing order manifest; refusing to create any order.' }
$m=Get-Content $manifestPath -Raw | ConvertFrom-Json
if ($m.project -ne 'webzzasosevzymftgszn' -or !$m.order_id -or !$m.product_id) { throw 'Order manifest guard failed.' }
$cfg=@{}
foreach($file in @((Join-Path $root '.env'),(Join-Path $root '.env.phase2.local'))){
  foreach($line in [System.IO.File]::ReadAllLines($file)){
    if($line -match '^([A-Z][A-Z0-9_]*)=(.*)$'){$cfg[$Matches[1]]=$Matches[2].Trim().Trim('"').Trim("'")}
  }
}
$base=$cfg['SUPABASE_URL'].TrimEnd('/')
if(([Uri]$base).Host -ne 'webzzasosevzymftgszn.supabase.co'){throw 'TEST host guard failed.'}
$key=$cfg['SUPABASE_PUBLISHABLE_KEY']
function Post($path,$token,$body){
  return Invoke-RestMethod -Method Post -Uri "$base$path" -Headers @{apikey=$key;Authorization="Bearer $token"} -ContentType 'application/json' -Body ($body|ConvertTo-Json -Depth 10 -Compress) -ErrorAction Stop
}
function SignIn($email,$password){
  $v=Post '/auth/v1/token?grant_type=password' $key @{email=$email;password=$password}
  if(!$v.access_token){throw 'TEST sign-in failed.'}
  return $v.access_token
}
function GetArray($path,$token){
  $r=Invoke-WebRequest -UseBasicParsing -Method Get -Uri "$base$path" -Headers @{apikey=$key;Authorization="Bearer $token"} -ErrorAction Stop
  $doc=[System.Text.Json.JsonDocument]::Parse($r.Content)
  try { return $doc.RootElement.GetArrayLength() } finally { $doc.Dispose() }
}
try {
  $owner=SignIn $cfg['E2E_ADMIN_EMAIL'] $cfg['E2E_ADMIN_PASSWORD']
  $a=SignIn $cfg['TEST_USER_EMAIL'] $cfg['TEST_USER_PASSWORD']
  $b=SignIn $cfg['TEST_USER_B_EMAIL'] $cfg['TEST_USER_B_PASSWORD']
  $path="/rest/v1/orders?id=eq.$($m.order_id)&select=id"
  $own=GetArray $path $a
  $other=GetArray $path $b
  if($own -ne 1 -or $other -ne 0){throw 'Order RLS isolation failed.'}
  $matrix=Post '/rest/v1/rpc/admin_order_status_matrix' $owner @{}
  $order=Invoke-RestMethod -Method Get -Uri "$base/rest/v1/orders?id=eq.$($m.order_id)&select=id,status" -Headers @{apikey=$key;Authorization="Bearer $a"}
  $current=[string]@($order)[0].status
  if(!$current){throw 'Order status unavailable.'}
  if($current -eq 'pending' -and @($matrix.matrix.pending) -contains 'cancelled'){
    $null=Post '/rest/v1/rpc/admin_update_order_status' $owner @{p_order_id=$m.order_id;p_status='cancelled'}
    $m.stage='order_cancelled'; $m.status='cancelled'
    [System.IO.File]::WriteAllText($manifestPath,($m|ConvertTo-Json -Depth 8),[System.Text.UTF8Encoding]::new($false))
  }
  $after=Invoke-RestMethod -Method Get -Uri "$base/rest/v1/orders?id=eq.$($m.order_id)&select=id,status" -Headers @{apikey=$key;Authorization="Bearer $a"}
  $m.status=[string]@($after)[0].status
  $m.stage='verified'
  [System.IO.File]::WriteAllText($manifestPath,($m|ConvertTo-Json -Depth 8),[System.Text.UTF8Encoding]::new($false))
  Write-Output "own_order=$own other_order=$other status=$($m.status) product_deactivated=$($m.product_deactivated)"
} catch {
  $status=if($_.Exception.Response){[string][int]$_.Exception.Response.StatusCode}else{'n/a'}
  Write-Output "verify_failed stage=$($m.stage) http_status=$status"
  exit 1
}
