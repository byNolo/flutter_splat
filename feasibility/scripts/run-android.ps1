param(
    [Parameter(Mandatory)][ValidateSet('Native', 'Flutter')][string]$Mode,
    [string]$Serial,
    [ValidateRange(1, 3600)][int]$DurationSeconds = 600,
    [switch]$SkipBuild,
    [switch]$Hcpp,
    [switch]$FlutterUiFirst,
    [switch]$Overlay,
    [switch]$Texture,
    [ValidateSet('ImageReader', 'SurfaceTexture')][string]$TextureBackend = 'ImageReader',
    [double[]]$InspectionPose,
    [ValidateSet('Apartment', 'Residence')][string]$Case = 'Apartment',
    [switch]$LayoutChecks,
    [ValidateRange(160, 960)][int]$ViewportWidth = 960,
    [ValidateRange(160, 1280)][int]$ViewportHeight = 640
)
$ErrorActionPreference = 'Stop'
if (($Hcpp -or $FlutterUiFirst -or $Overlay -or $Texture) -and $Mode -ne 'Flutter') { throw 'Flutter composition options apply only to the Flutter host.' }
if ($Texture -and $Hcpp) { throw 'Texture and HCPP are separate comparison paths.' }
if ($TextureBackend -eq 'SurfaceTexture' -and ($Mode -ne 'Flutter' -or -not $Texture)) {
    throw 'SurfaceTexture requires Mode Flutter and Texture; backend selection is explicit.'
}
if ($LayoutChecks -and ($Mode -ne 'Flutter' -or $Case -ne 'Residence' -or -not $Texture -or -not $Overlay -or $null -ne $InspectionPose)) {
    throw 'LayoutChecks requires Flutter, Case Residence, Texture and Overlay, without InspectionPose.'
}
if ($null -ne $InspectionPose) {
    if ($Mode -ne 'Native') { throw 'Static scene inspection currently uses the native host.' }
    if ($InspectionPose.Count -ne 5 -or @($InspectionPose | Where-Object { -not [double]::IsFinite($_) }).Count -gt 0 -or [Math]::Abs($InspectionPose[4]) -gt [Math]::PI / 2) {
        throw 'InspectionPose requires five finite values: x,y,z,yaw,pitch (radians; pitch within +/- pi/2).'
    }
}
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
$caseFile = if ($Case -eq 'Residence') { 'residence-route.json' } else { 'case.json' }
$settings = Get-Content -Raw -LiteralPath (Join-Path $root "android_common/src/main/assets/$caseFile") | ConvertFrom-Json
if ($Case -eq 'Apartment') { & (Join-Path $PSScriptRoot 'prepare-scene.ps1') }
$localScene = Join-Path $root "scenes/$($settings.scene_file)"
if (-not (Test-Path -LiteralPath $localScene)) { throw 'Prepared scene missing; see feasibility/evidence/residence-preparation/README.md.' }
if ((Get-FileHash -LiteralPath $localScene).Hash.ToLowerInvariant() -ne $settings.scene_sha256) { throw 'Prepared scene differs from the selected case.' }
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
$scenePath = "/sdcard/Android/data/$package/files/scenes/$($settings.scene_file)"
Invoke-Adb shell mkdir -p "/sdcard/Android/data/$package/files/scenes"
Invoke-Adb push $localScene $scenePath
$runId = [Guid]::NewGuid().ToString('N')
$launchArgs = @('shell', 'am', 'start', '-S', '-n', $activity, '--ez', 'autorun', 'true', '--ei', 'duration_seconds', $DurationSeconds, '--es', 'run_id', $runId)
$launchArgs += @('--es', 'benchmark_case', $Case.ToLowerInvariant())
if ($Hcpp) { $launchArgs += @('--ez', 'enable-hcpp-and-surface-control', 'true') }
if ($FlutterUiFirst) { $launchArgs += @('--ez', 'flutter_first', 'true') }
if ($Overlay) { $launchArgs += @('--ez', 'overlay', 'true') }
if ($Texture) {
    $backend = if ($TextureBackend -eq 'SurfaceTexture') { 'surface-texture' } else { 'image-reader' }
    $launchArgs += @('--ez', 'texture', 'true', '--es', 'texture_backend', $backend)
}
if ($LayoutChecks) { $launchArgs += @('--ez', 'layout_checks', 'true') }
if ($null -ne $InspectionPose) { $launchArgs += @('--es', 'inspection_pose', (($InspectionPose | ForEach-Object { $_.ToString('R', [Globalization.CultureInfo]::InvariantCulture) }) -join ',')) }
$launchArgs += @('--ei', 'viewport_width', $ViewportWidth, '--ei', 'viewport_height', $ViewportHeight)
Invoke-Adb @launchArgs
if ($LayoutChecks) {
    Write-Output 'Residence functional layout screen launched. Use Snapshot to retain events; this mode does not produce a timed benchmark report.'
    return
}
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
    $expectedId = $settings.id
    if ($null -ne $InspectionPose) { $expectedId += '-inspection' }
    if ($report.case.id -ne $expectedId -or $report.scene_sha256_actual -ne $settings.scene_sha256) { throw 'Report does not match the selected case; rebuild the APK.' }
    if ($report.viewport_width_px_actual -ne $ViewportWidth -or $report.viewport_height_px_actual -ne $ViewportHeight) {
        throw 'Actual render-buffer dimensions do not match the requested viewport; this run is not accepted.'
    }
    if ($Hcpp -and -not $report.host.StartsWith('flutter-release-hcpp')) {
        throw 'HCPP was requested but unavailable; the saved report identifies the actual fallback host.'
    }
    if ($Texture -and -not $report.host.StartsWith('flutter-release-texture')) {
        throw 'Texture was requested but the saved report does not identify a texture output.'
    }
    if ($Texture) {
        $expectedOutput = if ($TextureBackend -eq 'SurfaceTexture') { 'flutter-surface-texture' } else { 'flutter-surface-producer' }
        if ($report.output_diagnostics.kind -ne $expectedOutput) { throw 'Actual texture backend differs from the requested backend.' }
    }
    return
}
throw 'No completed report received. Check adb logcat -s SPLAT_BENCH SplatKit AndroidRuntime.'
