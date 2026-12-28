param(
  [ValidateRange(1, 100)][int]$Samples = 30,
  [string]$OutputFile = '.tmp/performance-20261226/public-read.json',
  [switch]$Catalog
)
$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$settings = Get-Content -LiteralPath (Join-Path $root '.env.flutter.json') -Raw | ConvertFrom-Json
if ($settings.SUPABASE_URL -cne 'https://webzzasosevzymftgszn.supabase.co') {
  throw 'Unexpected project; refusing probe.'
}
if ($settings.SUPABASE_PUBLISHABLE_KEY -cnotmatch '^sb_publishable_[A-Za-z0-9_-]+$') {
  throw 'Expected a publishable client key.'
}
# One small anonymous SELECT at a time. No Auth session, business writes, RPCs,
# load concurrency, provider calls, or response bodies are captured.
$format = '{"dns":%{time_namelookup},"connect":%{time_connect},"tls":%{time_appconnect},"ttfb":%{time_starttransfer},"total":%{time_total},"status":%{http_code},"bytes":%{size_download}}'
$escapedFormat = $format.Replace('"', '\"')
$path = if ($Catalog) { '/rest/v1/products?select=id,name_ar,name_en,base_price,image_url&is_active=eq.true&limit=20' } else { '/rest/v1/categories?select=id&is_active=eq.true&limit=1' }
$config = @(
  'silent',
  'max-time = 15',
  'output = "NUL"',
  ('url = "' + $settings.SUPABASE_URL + $path + '"'),
  ('header = "apikey: ' + $settings.SUPABASE_PUBLISHABLE_KEY + '"'),
  ('write-out = "' + $escapedFormat + '"')
) -join "`n"
$rows = @()
for ($i = 0; $i -lt $Samples; $i++) {
  $raw = $config | & curl.exe --config -
  if ($LASTEXITCODE -ne 0) { throw "Transport failed on sample $i; response omitted." }
  $row = $raw | ConvertFrom-Json
  $rows += $row
  if ($row.status -ne 200) { throw "Unexpected HTTP $($row.status); stopping probe." }
}
$summary = @{}
foreach ($metric in @('dns', 'connect', 'tls', 'ttfb', 'total', 'bytes')) {
  $values = @($rows | ForEach-Object { [double]$_.$metric } | Sort-Object)
  $summary[$metric] = @{
    p50 = $values[[Math]::Ceiling($Samples * 0.50) - 1]
    p95 = $values[[Math]::Ceiling($Samples * 0.95) - 1]
    p99 = $values[[Math]::Ceiling($Samples * 0.99) - 1]
  }
}
$report = @{
  utc = [DateTime]::UtcNow.ToString('o')
  samples = $Samples
  method = 'Sequential host curl processes, fresh connections; cumulative seconds from request start, nearest-rank percentiles; not in-app latency or load testing'
  project = 'webzzasosevzymftgszn'
  endpoint = if ($Catalog) { 'anonymous public products limit 20' } else { 'anonymous categories id-only limit 1' }
  summary = $summary
  raw = $rows
}
$destination = [IO.Path]::GetFullPath((Join-Path $root $OutputFile))
[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($destination)) | Out-Null
[IO.File]::WriteAllText($destination, ($report | ConvertTo-Json -Depth 6))
$summary | ConvertTo-Json -Depth 3
