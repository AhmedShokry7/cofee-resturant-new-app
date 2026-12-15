$ErrorActionPreference = 'Stop'
$device = 'emulator-5554'
$outDir = 'D:\final app\new_cofee\artifacts\animated_credit_card\runtime'
$manifest = Join-Path $outDir 'adb_capture_manifest.txt'
function CaptureNativePng([string]$name) {
  $pidText = (& adb -s $device shell pidof com.example.new_coffee 2>$null | Out-String).Trim()
  $activityText = (& adb -s $device shell dumpsys activity activities 2>$null | Select-String 'topResumedActivity|mResumedActivity' | Select-Object -First 1 | Out-String).Trim()
  if ([string]::IsNullOrWhiteSpace($pidText) -or $activityText -notmatch 'com\.example\.new_coffee/\.MainActivity') {
    Add-Content -LiteralPath $manifest -Value "SKIP $name; pid='$pidText'; activity='$activityText'"
    return
  }
  $path = Join-Path $outDir "adb_$name.png"
  $p = [System.Diagnostics.Process]::new()
  $p.StartInfo.FileName = 'adb.exe'
  @('-s',$device,'exec-out','screencap','-p') | ForEach-Object { [void]$p.StartInfo.ArgumentList.Add($_) }
  $p.StartInfo.UseShellExecute = $false
  $p.StartInfo.RedirectStandardOutput = $true
  [void]$p.Start()
  $file = [System.IO.File]::Create($path)
  try { $p.StandardOutput.BaseStream.CopyTo($file) } finally { $file.Dispose() }
  $p.WaitForExit()
  $bytes = [System.IO.File]::ReadAllBytes($path)
  $valid = $bytes.Length -gt 24 -and $bytes[0] -eq 137 -and $bytes[1] -eq 80 -and $bytes[2] -eq 78 -and $bytes[3] -eq 71
  Add-Content -LiteralPath $manifest -Value "$(if($valid){'CAPTURE'}else{'CORRUPT'}) $name; pid='$pidText'; activity='$activityText'; bytes=$($bytes.Length); file='$path'"
}
Add-Content -LiteralPath $manifest -Value "WATCH START $(Get-Date -Format o) device=$device"
& adb -s $device logcat -T 1 -v brief -s flutter | ForEach-Object {
  if ($_ -match 'ADB_RUNTIME_SCREENSHOT:([A-Za-z0-9_]+)') { CaptureNativePng $Matches[1] }
}
