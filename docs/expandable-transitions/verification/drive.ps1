# ADB driving helpers for expandable-transition verification (emulator-5554).
# Semantics-driven: finds a node by content-desc/text pattern, taps its center.
param([string]$Device = 'emulator-5554')

function DumpTree {
    adb -s $Device shell uiautomator dump /sdcard/win.xml | Out-Null
    $tmp = Join-Path $env:TEMP 'win_dump.xml'
    adb -s $Device exec-out cat /sdcard/win.xml > $tmp
    return [xml](Get-Content $tmp -Raw)
}

function Find-Center([xml]$Tree, [string]$Pattern) {
    $node = $Tree.SelectSingleNode("//node[contains(@content-desc,'$Pattern') or contains(@text,'$Pattern')]")
    if (-not $node) { return $null }
    $nums = [regex]::Matches([string]$node.bounds, '\d+') | ForEach-Object { [int]$_.Value }
    if ($nums.Count -ne 4) { Write-Host "bad bounds: $($node.bounds)"; return $null }
    $cx = [int](($nums[0] + $nums[2]) / 2)
    $cy = [int](($nums[1] + $nums[3]) / 2)
    return @($cx, $cy)
}

function Tap-Pattern([string]$Pattern, [int]$WaitMs = 800) {
    $tree = DumpTree
    $c = Find-Center $tree $Pattern
    if (-not $c) { Write-Host "NOT FOUND: $Pattern"; return $false }
    Write-Host "tap '$Pattern' at $($c[0]),$($c[1])"
    adb -s $Device shell input tap $c[0] $c[1]
    Start-Sleep -Milliseconds $WaitMs
    return $true
}

function Shot([string]$Name) {
    $path = Join-Path $PSScriptRoot $Name
    adb -s $Device shell screencap -p /sdcard/exp_shot.png
    adb -s $Device pull /sdcard/exp_shot.png $path | Out-Null
    Write-Host "shot $path"
}

function Show-Descs([int]$Max = 45) {
    $tree = DumpTree
    $tree.SelectNodes("//node[@content-desc!='' or @text!='']") |
        ForEach-Object { if ($_.'content-desc') { $_.'content-desc' } else { $_.text } } |
        Select-Object -First $Max
}

function Start-Record([string]$RemotePath = '/sdcard/exp_rec.mp4') {
    Start-Process adb -ArgumentList "-s $Device shell screenrecord --time-limit 180 $RemotePath" -NoNewWindow | Out-Null
    Start-Sleep -Milliseconds 700
}

function Stop-Record([string]$LocalName) {
    Start-Sleep -Milliseconds 400
    adb -s $Device shell pkill -INT screenrecord
    Start-Sleep -Milliseconds 1200
    $local = Join-Path $PSScriptRoot $LocalName
    adb -s $Device pull /sdcard/exp_rec.mp4 $local | Out-Null
    Write-Host "video $local"
}
