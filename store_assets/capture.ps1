# Capture a device screenshot, but ONLY if the Vettri app is in the foreground.
# Guards against accidentally capturing the user's personal apps.
param([Parameter(Mandatory=$true)][string]$Name)

$pkg = 'com.vettriforever.rrbapp'
$esc = [regex]::Escape($pkg)

# Two independent signals. mCurrentFocus can be transiently null during a
# dialog or animation, so it alone is not enough to decide.
$focus   = (adb shell dumpsys window displays | Select-String -Pattern 'mCurrentFocus') -join ''
$resumed = (adb shell dumpsys activity activities | Select-String -Pattern 'topResumedActivity') -join ''

# The app on screen must be ours...
if ($resumed -notmatch $esc) {
    Write-Output "REFUSED - resumed activity is not the Vettri app. Nothing captured."
    Write-Output "  resumed: $resumed"
    exit 1
}
# ...and focus must not belong to some OTHER package (null/empty is OK).
if ($focus -match 'mCurrentFocus=Window' -and $focus -notmatch $esc) {
    Write-Output "REFUSED - another app holds window focus. Nothing captured."
    Write-Output "  focus: $focus"
    exit 1
}

$dir = 'C:\RRB\store_assets\raw'
if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
$out = Join-Path $dir "$Name.png"

# Capture on-device then pull. Piping `adb exec-out` through PowerShell's `>`
# corrupts binary (it re-encodes as UTF-16), so never redirect it here.
$tmp = '/sdcard/_vettri_shot.png'
adb shell screencap -p $tmp
adb pull $tmp $out | Out-Null
adb shell rm -f $tmp

if (-not (Test-Path $out)) { Write-Output "FAILED - no file pulled."; exit 1 }

$len = (Get-Item $out).Length
$sig = [System.IO.File]::ReadAllBytes($out)[0..3] -join ','
if ($sig -ne '137,80,78,71') {
    Remove-Item $out -Force
    Write-Output "FAILED - not a valid PNG (sig: $sig), discarded."
    exit 1
}
Write-Output "OK - saved $out ($([math]::Round($len/1KB)) KB)"
