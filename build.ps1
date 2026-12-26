param([switch]$Pack, [switch]$NoSync)
$ErrorActionPreference = "Stop"
$root = $PSScriptRoot
$psmPath = Join-Path $root "GameEngineChecker.psm1"
$tokens = $null; $errors = $null
[System.Management.Automation.Language.Parser]::ParseFile($psmPath, [ref]$tokens, [ref]$errors) | Out-Null
if ($errors.Count -gt 0) { $errors | ForEach-Object { Write-Error $_.Message }; exit 1 }
Write-Host "Syntax OK: GameEngineChecker.psm1 ($($tokens.Count) tokens)"

if (-not $NoSync) {
    $dest = Join-Path $env:APPDATA "Playnite\Extensions\Game_Engine_Checker_7a21243e-c7cc-4ca7-85bd-f6f96f22e9db"
    New-Item -ItemType Directory -Path $dest -Force | Out-Null
    Copy-Item -LiteralPath $psmPath, (Join-Path $root "extension.yaml"), (Join-Path $root "icon.jpg") -Destination $dest -Force
    Copy-Item -Path (Join-Path $root "Localization") -Destination $dest -Recurse -Force
    Write-Host "Synced to $dest"
}

if ($Pack) {
    $ver = (Select-String -Path (Join-Path $root "extension.yaml") -Pattern '^Version:\s*(.+)$').Matches[0].Groups[1].Value.Trim() -replace '\.', '_'
    $distDir = Join-Path $root "dist"
    New-Item -ItemType Directory -Path $distDir -Force | Out-Null
    $zip = Join-Path $distDir "Game_Engine_Checker_${ver}.zip"
    $pext = Join-Path $distDir "Game_Engine_Checker_${ver}.pext"
    if (Test-Path $zip) { Remove-Item $zip -Force }
    if (Test-Path $pext) { Remove-Item $pext -Force }
    Compress-Archive -Path (Join-Path $root "extension.yaml"), $psmPath, (Join-Path $root "icon.jpg"), (Join-Path $root "Localization") -DestinationPath $zip -Force
    Move-Item -LiteralPath $zip -Destination $pext -Force
    Write-Host "Packed: $pext"
}
