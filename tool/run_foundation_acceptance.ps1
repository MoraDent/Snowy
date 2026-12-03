param(
    [ValidateSet('Windows', 'WindowsProfile', 'Resize', 'Android')]
    [string]$Mode = 'Windows',
    [string]$KitPath,
    [string]$AdbPath
)

$ErrorActionPreference = 'Stop'
if (!$KitPath) {
    $KitPath = if (Test-Path (Join-Path $PSScriptRoot 'windows-release')) {
        $PSScriptRoot
    } else {
        Join-Path $PSScriptRoot '../build/foundation-acceptance/20d6798'
    }
}
$kit = (Resolve-Path -LiteralPath $KitPath).Path

function Assert-Hash {
    param([string]$Path, [string]$Expected)
    if ((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -ne $Expected) {
        throw "Package hash mismatch for $Path"
    }
}

if ($Mode -eq 'Android') {
    $apk = Join-Path $kit 'android-profile/SnowyFoundationTraining-armv7.apk'
    Assert-Hash $apk 'C6BB93C6DA4891895969A13D12DA2905A54939D1E9D657B7E8A708034D077353'
    if (!$AdbPath) {
        $localAdb = Join-Path $PSScriptRoot '../.tooling/android-sdk/platform-tools/adb.exe'
        $AdbPath = if (Test-Path -LiteralPath $localAdb) { $localAdb } else { 'adb' }
    }
    $devices = @(& $AdbPath devices)
    if ($LASTEXITCODE) { throw 'Could not query Android devices' }
    $authorized = @($devices | Where-Object { $_ -match '^\S+\s+device\s*$' })
    if ($authorized.Count -ne 1) { throw 'Connect and authorize exactly one Android test device' }
    $serial = ($authorized[0] -split '\s+')[0]
    & $AdbPath -s $serial install $apk
    if ($LASTEXITCODE) { throw 'Installation failed. Preserve the installed app and its data.' }
    Write-Output 'Open Snowy Foundation Training and follow the owner checklist.'
    return
}

$folder = switch ($Mode) {
    'Windows' { 'windows-release' }
    'WindowsProfile' { 'windows-profile' }
    'Resize' { 'windows-resize-profile' }
}
$app = Join-Path $kit $folder
$executable = Join-Path $app 'SnowyClinicalTraining.exe'

if ($Mode -ne 'Resize') {
    $expected = if ($Mode -eq 'Windows') {
        'AE7061F0B984DDB3D95176C8D297502DD15A64F5504A21AAFD060C0105B935E1'
    } else {
        '31054D76D39E4E9A5F7ED92CD025962EAE434125DE00BF375DB031E460C819A6'
    }
    Assert-Hash (Join-Path $app 'data/app.so') $expected
    Start-Process -FilePath $executable -WorkingDirectory $app
    return
}

$output = Join-Path $kit ('resize-evidence-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Path $output | Out-Null
$keys = 'SNOWY_WEEKLY_EVIDENCE','SNOWY_BENCH_COUNT','SNOWY_BENCH_RUN','SNOWY_BENCH_SCENE'
$previous = @{}
foreach ($key in $keys) {
    $previous[$key] = [Environment]::GetEnvironmentVariable($key, 'Process')
}
$env:SNOWY_WEEKLY_EVIDENCE = $output
$env:SNOWY_BENCH_COUNT = '32'
try {
    foreach ($run in 1,2) {
        $env:SNOWY_BENCH_RUN = [string]$run
        $scenes = if ($run -eq 1) { @('empty','busy') } else { @('busy','empty') }
        foreach ($scene in $scenes) {
            $env:SNOWY_BENCH_SCENE = $scene
            $process = Start-Process -FilePath $executable -WorkingDirectory $app -WindowStyle Hidden -Wait -PassThru
            if ($process.ExitCode -ne 0) { throw "Resize probe failed for $scene run $run" }
            $result = Get-Content -LiteralPath (Join-Path $output "$scene-$run.json") -Raw | ConvertFrom-Json
            if ($result.steps.Count -ne 32) { throw "Unexpected sample count for $scene run $run" }
        }
    }
} finally {
    foreach ($key in $keys) {
        [Environment]::SetEnvironmentVariable($key, $previous[$key], 'Process')
    }
}
Write-Output "Resize measurement files: $output"
