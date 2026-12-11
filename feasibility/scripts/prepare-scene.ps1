param()
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$sceneDir = Join-Path $root 'scenes'
New-Item -ItemType Directory -Force -Path $sceneDir | Out-Null
$source = Join-Path $sceneDir 'apartment.sog'
$output = Join-Path $sceneDir 'benchmark.spz'
$url = 'https://raw.githubusercontent.com/playcanvas/engine/e2d82c0751909b9375cda7313711958cadd1a854/examples/assets/splats/apartment.sog'
$expectedSource = '961aad67c47e6ee236bd3789978745da6b2ae6afe7f1a0863e05617ef03881d5'
if (-not (Test-Path -LiteralPath $source)) { Invoke-WebRequest $url -OutFile $source }
if ((Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash.ToLowerInvariant() -ne $expectedSource) {
    throw 'Source scene hash differs from the pinned PlayCanvas asset.'
}
if (-not (Test-Path -LiteralPath $output)) {
    & npm.cmd exec --yes --package=@playcanvas/splat-transform@3.13.1 -- splat-transform $source --rotate 180,0,0 --spz-version 3 $output
    if ($LASTEXITCODE -ne 0) { throw 'Scene conversion failed.' }
}
$case = Get-Content -Raw -LiteralPath (Join-Path $root 'android_common/src/main/assets/case.json') | ConvertFrom-Json
$actual = (Get-FileHash -LiteralPath $output -Algorithm SHA256).Hash.ToLowerInvariant()
if ($actual -ne $case.scene_sha256) { throw "Converted scene hash mismatch: $actual" }
Write-Output "Prepared $output ($actual)"
