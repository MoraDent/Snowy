$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$stage = Join-Path $root ('.tooling/ct-' + [guid]::NewGuid().ToString('N').Substring(0,8))
New-Item -ItemType Directory -Path $stage | Out-Null
foreach ($item in 'lib','training','pubspec.yaml','pubspec.lock') {
    Copy-Item -LiteralPath (Join-Path $root $item) -Destination $stage -Recurse
}
foreach ($file in (git -C $root ls-files -- windows)) {
    $destination = Join-Path $stage $file
    New-Item -ItemType Directory -Force (Split-Path $destination -Parent) | Out-Null
    Copy-Item -LiteralPath (Join-Path $root $file) -Destination $destination
}
function Edit-TrainingFile($relative, $before, $after) {
    $file = Join-Path $stage $relative
    $source = [IO.File]::ReadAllText($file)
    if (!$source.Contains($before)) { throw "Unexpected native source: $relative" }
    [IO.File]::WriteAllText($file, $source.Replace($before, $after))
}
Edit-TrainingFile 'windows/CMakeLists.txt' 'set(BINARY_NAME "snowy_clinic")' 'set(BINARY_NAME "SnowyClinicalTraining")'
Edit-TrainingFile 'windows/runner/Runner.rc' 'snowy_clinic' 'SnowyClinicalTraining'
Edit-TrainingFile 'windows/runner/main.cpp' 'window.Create(L"Snowy"' 'window.Create(L"Snowy Clinical Training"'
Edit-TrainingFile 'windows/runner/main.cpp' '#include <windows.h>' "#include <windows.h>`n#include <shobjidl.h>"
Edit-TrainingFile 'windows/runner/main.cpp' 'flutter::DartProject project' 'SetCurrentProcessExplicitAppUserModelID(L"Snowy.ClinicalTraining"); flutter::DartProject project'
Push-Location $stage
try {
    $flutter = Join-Path $root '.tooling/flutter-sdk/bin/flutter.bat'
    & $flutter pub get --offline
    if ($LASTEXITCODE) { throw 'Offline dependency resolution failed' }
    if ((Get-FileHash pubspec.lock).Hash -ne (Get-FileHash (Join-Path $root pubspec.lock)).Hash) { throw 'Dependency lock drift' }
    & $flutter build windows --release --no-pub -t training/main.dart
    if ($LASTEXITCODE) { throw 'Training build failed' }
    $bundle = Join-Path $root ('build/clinical-training/' + (Split-Path $stage -Leaf))
    New-Item -ItemType Directory -Path $bundle -Force | Out-Null
    Copy-Item -Path 'build/windows/x64/runner/Release/*' -Destination $bundle -Recurse
    Write-Output (Join-Path $bundle 'SnowyClinicalTraining.exe')
} finally { Pop-Location }
