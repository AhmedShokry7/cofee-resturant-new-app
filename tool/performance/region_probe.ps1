param(
  [ValidateRange(1, 20)][int]$Rounds = 20,
  [string]$SeedId = '27V2UnMoIxizFM6i600021l1g',
  [string]$OutputDirectory = '.tmp/performance-20261226/regions'
)
$ErrorActionPreference = 'Stop'
[IO.Directory]::CreateDirectory([IO.Path]::GetFullPath($OutputDirectory)) | Out-Null
$targets = @(
  @{name='Seoul';host='ec2.ap-northeast-2.amazonaws.com'},
  @{name='Mumbai';host='ec2.ap-south-1.amazonaws.com'},
  @{name='Frankfurt';host='ec2.eu-central-1.amazonaws.com'},
  @{name='Zurich';host='ec2.eu-central-2.amazonaws.com'},
  @{name='Singapore';host='ec2.ap-southeast-1.amazonaws.com'}
)
$records = [Collections.Generic.List[object]]::new()
for ($round = 0; $round -lt $Rounds; $round++) {
  # Rotate order to distribute temporal routing/host load across regions.
  for ($offset = 0; $offset -lt $targets.Count; $offset++) {
    $target = $targets[($round + $offset) % $targets.Count]
    $request = @{
      type='http';target=$target.host;locations=$SeedId;limit=2
      measurementOptions=@{protocol='HTTPS';request=@{method='HEAD'}}
    }
    $created = Invoke-RestMethod -Method Post -Uri 'https://api.globalping.io/v1/measurements' -ContentType 'application/json' -Body ($request | ConvertTo-Json -Depth 5) -TimeoutSec 20
    $deadline = [DateTime]::UtcNow.AddSeconds(45)
    do {
      Start-Sleep -Milliseconds 600
      $result = Invoke-RestMethod -Uri ('https://api.globalping.io/v1/measurements/' + $created.id) -TimeoutSec 20
      if ([DateTime]::UtcNow -gt $deadline) { throw 'Measurement deadline exceeded' }
    } while ($result.status -eq 'in-progress')
    $result | ConvertTo-Json -Depth 30 | Set-Content -LiteralPath (Join-Path $OutputDirectory "$($target.name)-$round.json")
    foreach ($entry in $result.results) {
      if ($entry.probe.country -ne 'SA') { throw 'Non-Saudi probe selected' }
      $records.Add([pscustomobject]@{
        region=$target.name;round=$round;id=$created.id;createdAt=$result.createdAt
        target=$target.host;city=$entry.probe.city;network=$entry.probe.network;asn=$entry.probe.asn
        status=$entry.result.status;httpStatus=$entry.result.statusCode
        resolvedAddress=$entry.result.resolvedAddress;timings=$entry.result.timings
      })
    }
    $records | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $OutputDirectory 'samples.json')
  }
  Write-Output "Completed regional round $($round + 1)/$Rounds"
}
