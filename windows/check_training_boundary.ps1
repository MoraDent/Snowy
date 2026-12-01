param([Parameter(Mandatory)][string]$Root,[Parameter(Mandatory)][string]$Entry)
$ErrorActionPreference = 'Stop'
$rootPath = (Resolve-Path -LiteralPath $Root).Path
$forbidden = (Join-Path $rootPath 'training') + [IO.Path]::DirectorySeparatorChar
$seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
function Check-Source([string]$sourcePath) {
    $file = [IO.Path]::GetFullPath($sourcePath)
    if ($file.StartsWith($forbidden,[StringComparison]::OrdinalIgnoreCase)) { throw 'Clinical training source in normal runner' }
    if (!$seen.Add($file)) { return }
    $source = [IO.File]::ReadAllText($file)
    foreach ($directive in [regex]::Matches($source, '(?m)^\s*(?:import|export|part)\s+(?!of\b)[^;]+;')) {
        foreach ($literal in [regex]::Matches($directive.Value, '[''"]([^''"]+)[''"]')) {
            $uri = $literal.Groups[1].Value
            if ($uri.StartsWith('package:snowy_clinic/')) { Check-Source (Join-Path (Join-Path $rootPath lib) $uri.Substring('package:snowy_clinic/'.Length)) }
            elseif ($uri -notmatch '^(dart|package):') { Check-Source (Join-Path (Split-Path $file -Parent) $uri) }
        }
    }
}
if ([IO.Path]::IsPathRooted($Entry)) { Check-Source $Entry } else { Check-Source (Join-Path $rootPath $Entry) }
