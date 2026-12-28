# Construit TLD Vibe-Loader Manager en release et copie l'executable dans ..\dist
# Usage : powershell -NoProfile -ExecutionPolicy Bypass -File .\build.ps1
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
Push-Location $here
try {
    & cargo build --release
    if ($LASTEXITCODE -ne 0) { throw "cargo build --release a echoue (code $LASTEXITCODE)" }
    $src = Join-Path $here 'target\release\tld-vibe-loader-manager.exe'
    if (-not (Test-Path -LiteralPath $src -PathType Leaf)) { throw "Executable introuvable : $src" }
    $dist = Join-Path (Split-Path -Parent $here) 'dist'
    if (-not (Test-Path -LiteralPath $dist -PathType Container)) { New-Item -ItemType Directory -Path $dist -Force | Out-Null }
    $dest = Join-Path $dist 'TLD-Vibe-Loader-Manager.exe'
    Copy-Item -LiteralPath $src -Destination $dest -Force
    $info = Get-Item -LiteralPath $dest
    Write-Host ("[OK] " + $info.FullName + " (" + $info.Length + " octets)")
    exit 0
} catch {
    Write-Host ("[ERREUR] " + $_.Exception.Message)
    exit 1
} finally {
    Pop-Location
}
