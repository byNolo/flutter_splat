param(
    [Parameter(Mandatory)][ValidateSet('Native', 'Flutter')][string]$Mode,
    [string]$Serial,
    [ValidateRange(1, 3600)][int]$DurationSeconds = 600,
    [switch]$SkipBuild,
    [switch]$Hcpp,
    [switch]$FlutterUiFirst,
    [switch]$Overlay,
    [switch]$Texture,
    [ValidateRange(160, 960)][int]$ViewportWidth = 960,
    [ValidateRange(160, 1280)][int]$ViewportHeight = 640
)
$ErrorActionPreference = 'Stop'
if (($Hcpp -or $FlutterUiFirst -or $Overlay -or $Texture) -and $Mode -ne 'Flutter') { throw 'Flutter composition options apply only to the Flutter host.' }
if ($Texture -and $Hcpp) { throw 'Texture and HCPP are separate comparison paths.' }
$root = Split-Path -Parent $PSScriptRoot
if (-not $Serial) {
    $devices = @(& adb devices | Select-String '^\S+\s+device$' | ForEach-Object { ($_.Line -split '\s+')[0] })
    if ($devices.Count -ne 1) { throw 'Connect exactly one authorized phone or specify -Serial.' }
    $Serial = $devices[0]
}
function Invoke-Adb {
    & adb -s $Serial @args
    if ($LASTEXITCODE -ne 0) { throw "adb failed: $args" }
}
& (Join-Path $PSScriptRoot 'prepare-scene.ps1')
if ($Mode -eq 'Native') {
    $project = Join-Path $root 'android_native'
    $package = 'dev.bynolo.splat_native'
    $apk = Join-Path $project 'app/build/outputs/apk/release/app-release.apk'
    if (-not $SkipBuild) {
        Push-Location $project
        try { & .\gradlew.bat :app:assembleRelease --console=plain; if ($LASTEXITCODE -ne 0) { throw 'Native build failed.' } }
        finally { Pop-Location }
    }
} else {
    $project = Join-Path $root 'flutter_host'
    $package = 'dev.bynolo.splat_flutter_host'
    $apk = Join-Path $project 'build/app/outputs/flutter-apk/app-release.apk'
    if (-not $SkipBuild) {
        Push-Location $project
        try { & flutter build apk --release --target-platform android-arm64; if ($LASTEXITCODE -ne 0) { throw 'Flutter build failed.' } }
        finally { Pop-Location }
    }
}
if (-not (Test-Path -LiteralPath $apk)) { throw "APK missing: $apk" }
Invoke-Adb install -r $apk
Invoke-Adb shell input keyevent KEYCODE_WAKEUP
$windowPolicy = Invoke-Adb shell dumpsys window policy
if ($windowPolicy -match '^\s+showing=true\s*$') {
    throw 'The phone is locked. Unlock it and keep the benchmark app foreground before running.'
}
Invoke-Adb shell am force-stop dev.bynolo.splat_native
Invoke-Adb shell am force-stop dev.bynolo.splat_flutter_host
$activity = "$package/.MainActivity"
# First launch creates app-scoped external storage. Timed runs always use a fresh process.
Invoke-Adb shell am start -S -n $activity
Start-Sleep -Seconds 3
Invoke-Adb shell am force-stop $package
$scenePath = "/sdcard/Android/data/$package/files/scenes/benchmark.spz"
Invoke-Adb shell mkdir -p "/sdcard/Android/data/$package/files/scenes"
Invoke-Adb push (Join-Path $root 'scenes/benchmark.spz') $scenePath
$runId = [Guid]::NewGuid().ToString('N')
$launchArgs = @('shell', 'am', 'start', '-S', '-n', $activity, '--ez', 'autorun', 'true', '--ei', 'duration_seconds', $DurationSeconds, '--es', 'run_id', $runId)
if ($Hcpp) { $launchArgs += @('--ez', 'enable-hcpp-and-surface-control', 'true') }
if ($FlutterUiFirst) { $launchArgs += @('--ez', 'flutter_first', 'true') }
if ($Overlay) { $launchArgs += @('--ez', 'overlay', 'true') }
if ($Texture) { $launchArgs += @('--ez', 'texture', 'true') }
$launchArgs += @('--ei', 'viewport_width', $ViewportWidth, '--ei', 'viewport_height', $ViewportHeight)
Invoke-Adb @launchArgs
Write-Output "$Mode run $runId started on $Serial for $DurationSeconds seconds. Leave the app foreground."
$remoteReport = "/sdcard/Android/data/$package/files/results/result.json"
$deadline = (Get-Date).AddSeconds($DurationSeconds + 120)
while ((Get-Date) -lt $deadline) {
    Start-Sleep -Seconds 2
    $raw = & adb -s $Serial shell cat $remoteReport 2>$null
    if ($LASTEXITCODE -ne 0) { continue }
    try { $report = ($raw -join "`n") | ConvertFrom-Json } catch { continue }
    if ($report.run_id -ne $runId) { continue }
    $resultsDir = Join-Path $root 'results'
    New-Item -ItemType Directory -Force -Path $resultsDir | Out-Null
    $destination = Join-Path $resultsDir ("$($Mode.ToLowerInvariant())-$runId.json")
    Invoke-Adb pull $remoteReport $destination
    Write-Output "Report: $destination"
    if ($report.status -ne 'complete') { throw "Run $($report.status): $($report.error)" }
    if ($Hcpp -and -not $report.host.StartsWith('flutter-release-hcpp')) {
        throw 'HCPP was requested but unavailable; the saved report identifies the actual fallback host.'
    }
    if ($Texture -and -not $report.host.StartsWith('flutter-release-texture')) {
        throw 'Texture was requested but the saved report does not identify a texture output.'
    }
    return
}
throw 'No completed report received. Check adb logcat -s SPLAT_BENCH SplatKit AndroidRuntime.'
