param([ValidateRange(1,100)][int]$Rounds=100)
$ErrorActionPreference='Stop'
$regions=@(
  @{name='Seoul';code='ap-northeast-2'},
  @{name='Mumbai';code='ap-south-1'},
  @{name='Frankfurt';code='eu-central-1'},
  @{name='Zurich';code='eu-central-2'},
  @{name='Singapore';code='ap-southeast-1'}
)
$format='{"dns":%{time_namelookup},"connect":%{time_connect},"tls":%{time_appconnect},"ttfb":%{time_starttransfer},"total":%{time_total},"status":%{http_code},"bytes":%{size_download}}'
$samples=[Collections.Generic.List[object]]::new()
for($round=0;$round -lt $Rounds;$round++) {
  for($offset=0;$offset -lt 5;$offset++) {
    $region=$regions[($round+$offset)%5]
    $url="https://ec2.$($region.code).amazonaws.com/"
    $raw=& curl.exe --silent --head --output NUL --max-time 15 --write-out $format $url
    $code=$LASTEXITCODE
    $result=$raw | ConvertFrom-Json
    $samples.Add([pscustomobject]@{region=$region.name;round=$round;utc=[DateTime]::UtcNow.ToString('o');curlExit=$code;cumulativeSeconds=$result})
  }
  $samples | ConvertTo-Json -Depth 6 | Set-Content .tmp/performance-20261226/jazan-regions.json
  if(($round+1)%10 -eq 0) {Write-Output "Completed Jazan round $($round+1)/$Rounds"}
}
