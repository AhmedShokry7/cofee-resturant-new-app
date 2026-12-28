param([ValidateRange(1,20)][int]$Rounds=20)
$ErrorActionPreference='Stop'
$settings=Get-Content .env.flutter.json -Raw | ConvertFrom-Json
if($settings.SUPABASE_URL -cne 'https://webzzasosevzymftgszn.supabase.co' -or $settings.SUPABASE_PUBLISHABLE_KEY -cnotmatch '^sb_publishable_[A-Za-z0-9_-]+$') {throw 'Expected authorized project and public client key'}
# This is the safe-to-ship publishable key, never a session, PAT or service key.
# Globalping results are public; request headers are not copied into artifacts.
$records=[Collections.Generic.List[object]]::new()
for($round=0;$round -lt $Rounds;$round++) {
  $request=@{type='http';target='webzzasosevzymftgszn.supabase.co';locations='27V2UnMoIxizFM6i600021l1g';limit=2;measurementOptions=@{protocol='HTTPS';request=@{method='GET';path='/rest/v1/products';query='select=id,name_ar,name_en,base_price,image_url&is_active=eq.true&limit=20';headers=@{apikey=$settings.SUPABASE_PUBLISHABLE_KEY}}}}
  $created=Invoke-RestMethod -Method Post -Uri 'https://api.globalping.io/v1/measurements' -ContentType 'application/json' -Body ($request | ConvertTo-Json -Depth 6) -TimeoutSec 20
  $deadline=[DateTime]::UtcNow.AddSeconds(45)
  do {
    Start-Sleep -Milliseconds 600
    $result=Invoke-RestMethod -Uri ('https://api.globalping.io/v1/measurements/'+$created.id) -TimeoutSec 20
    if([DateTime]::UtcNow -gt $deadline) {throw 'Measurement deadline exceeded'}
  } while($result.status -eq 'in-progress')
  foreach($entry in $result.results) {
    if($entry.probe.country -ne 'SA') {throw 'Non-Saudi probe selected'}
    $records.Add([pscustomobject]@{round=$round;id=$created.id;createdAt=$result.createdAt;city=$entry.probe.city;network=$entry.probe.network;asn=$entry.probe.asn;status=$entry.result.status;httpStatus=$entry.result.statusCode;timings=$entry.result.timings;contentLength=$entry.result.headers.'content-length'})
  }
  $records | ConvertTo-Json -Depth 8 | Set-Content .tmp/performance-20261226/saudi-catalog.json
  if(@($result.results | Where-Object {$_.result.statusCode -ne 200}).Count -gt 0) {throw 'Unexpected catalogue status; stopped without printing response'}
  Write-Output "Completed Saudi catalogue round $($round+1)/$Rounds"
}
