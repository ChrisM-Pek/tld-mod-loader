<#
.SYNOPSIS
    Empaquette TLD Vibe-Loader pour une release (archive zip, executable autonome, SHA-256).

.DESCRIPTION
    Cree dans -Out :
      - TLD-Vibe-Loader-v<version>\             copie du depot (sans .git, .github, .gitignore,
                                                .gitattributes, dist, manager\target, .godot)
                                                avec dist\TLD-Vibe-Loader-Manager.exe
      - TLD-Vibe-Loader-v<version>.zip          archive zip de ce dossier
      - TLD-Vibe-Loader-Manager.exe             executable du gestionnaire (asset autonome)
      - SHA256SUMS.txt                          empreintes SHA-256 du zip et de l'exe
                                                (UTF-8 sans BOM, fins de ligne LF)

    -Version est obligatoire (formats acceptes : 0.1.0 ou v0.1.0).
    Le script fonctionne avec Windows PowerShell 5.1 (source 100 % ASCII) et peut etre
    lance depuis la racine du depot ou depuis n'importe quel dossier.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\package_release.ps1 -Version 0.1.0

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\package_release.ps1 -Version v0.1.0 -Out dist\release
#>
[CmdletBinding()]
param(
    [string]$Version = "",
    [string]$Out = "",
    [string]$ManagerExe = ""
)

$ErrorActionPreference = 'Stop'

$script:RepoRoot = Split-Path -Parent $PSScriptRoot
$script:Utf8NoBom = New-Object System.Text.UTF8Encoding($false)

function Resolve-FullPath([string]$InputPath) {
    $unresolved = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($InputPath)
    return [System.IO.Path]::GetFullPath($unresolved)
}

function Get-Sha256Lower([string]$Path) {
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

try {
    # --- Version -----------------------------------------------------------------------

    if ([string]::IsNullOrWhiteSpace($Version)) {
        throw "Le parametre -Version est obligatoire (exemple : -Version 0.1.0 ou -Version v0.1.0)."
    }
    $ver = $Version.Trim()
    if ($ver.StartsWith('v') -or $ver.StartsWith('V')) { $ver = $ver.Substring(1) }
    if ($ver -notmatch '^[0-9]+\.[0-9]+\.[0-9]+([-.][0-9A-Za-z.-]+)?$') {
        throw "Version invalide : '$Version' (format attendu : 0.1.0 ou v0.1.0)."
    }
    $stageName = 'TLD-Vibe-Loader-v' + $ver

    # --- Chemins -----------------------------------------------------------------------

    $repo = $script:RepoRoot
    if ([string]::IsNullOrWhiteSpace($Out)) {
        $outDir = Join-Path (Join-Path $repo 'dist') 'release'
    } else {
        $outDir = Resolve-FullPath $Out
    }
    if ([string]::IsNullOrWhiteSpace($ManagerExe)) {
        $managerExePath = Join-Path (Join-Path $repo 'dist') 'TLD-Vibe-Loader-Manager.exe'
    } else {
        $managerExePath = Resolve-FullPath $ManagerExe
    }

    Write-Host ('[i]  Depot        : ' + $repo)
    Write-Host ('[i]  Version      : ' + $ver)
    Write-Host ('[i]  Sortie       : ' + $outDir)
    Write-Host ('[i]  Gestionnaire : ' + $managerExePath)

    # --- Verification des sources ------------------------------------------------------

    $missing = New-Object System.Collections.Generic.List[string]
    foreach ($name in @('installer', 'loader', 'mods', 'examples', 'tools', 'docs', 'manager')) {
        $p = Join-Path $repo $name
        if (-not (Test-Path -LiteralPath $p -PathType Container)) { [void]$missing.Add($p + ' (dossier)') }
    }
    foreach ($name in @('README.md', 'CREDITS.md', 'LICENSE')) {
        $p = Join-Path $repo $name
        if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { [void]$missing.Add($p + ' (fichier)') }
    }
    if (-not (Test-Path -LiteralPath $managerExePath -PathType Leaf)) {
        [void]$missing.Add($managerExePath + ' (executable du gestionnaire)')
    }
    if ($missing.Count -gt 0) {
        throw ("Fichiers ou dossiers requis manquants :`n  - " + ($missing -join "`n  - "))
    }

    # --- Outils externes ---------------------------------------------------------------

    $robocopy = Join-Path $env:SystemRoot 'System32\robocopy.exe'
    if (-not (Test-Path -LiteralPath $robocopy -PathType Leaf)) {
        $rc = Get-Command 'robocopy.exe' -ErrorAction SilentlyContinue
        if ($null -eq $rc) { throw "robocopy.exe introuvable : impossible de copier le depot." }
        $robocopy = $rc.Source
    }
    $tar = Join-Path $env:SystemRoot 'System32\tar.exe'
    if (-not (Test-Path -LiteralPath $tar -PathType Leaf)) {
        $tc = Get-Command 'tar.exe' -ErrorAction SilentlyContinue
        if ($null -eq $tc) { throw "tar.exe introuvable (Windows 10 1803 ou plus requis) : impossible de creer l'archive zip." }
        $tar = $tc.Source
    }

    # --- Dossier de sortie et staging propre -------------------------------------------

    if (-not (Test-Path -LiteralPath $outDir -PathType Container)) {
        New-Item -ItemType Directory -Path $outDir -Force | Out-Null
    }
    $stageDir = Join-Path $outDir $stageName
    if (Test-Path -LiteralPath $stageDir) {
        Remove-Item -LiteralPath $stageDir -Recurse -Force
    }
    $zipPath = Join-Path $outDir ($stageName + '.zip')
    if (Test-Path -LiteralPath $zipPath) {
        Remove-Item -LiteralPath $zipPath -Force
    }

    # --- Copie du depot (sans .git, .github, dist, manager\target, .godot) -------------

    $roboArgs = @(
        $repo, $stageDir, '/E', '/NFL', '/NDL', '/NJH', '/NJS', '/NP', '/R:2', '/W:1',
        '/XD', (Join-Path $repo '.git'), (Join-Path $repo '.github'), (Join-Path $repo '.godot'),
        (Join-Path $repo 'dist'), (Join-Path $repo 'manager\target'),
        '/XF', (Join-Path $repo '.gitignore'), (Join-Path $repo '.gitattributes')
    )
    & $robocopy @roboArgs | Out-Null
    $roboExit = $LASTEXITCODE
    if ($roboExit -ge 8) {
        throw ('robocopy a echoue (code ' + $roboExit + ') lors de la copie du depot vers ' + $stageDir)
    }
    if (-not (Test-Path -LiteralPath (Join-Path $stageDir 'installer\install.ps1') -PathType Leaf)) {
        throw ('Copie incomplete : installer\install.ps1 absent de ' + $stageDir)
    }

    # Gestionnaire dans le staging
    $stageDist = Join-Path $stageDir 'dist'
    if (-not (Test-Path -LiteralPath $stageDist -PathType Container)) {
        New-Item -ItemType Directory -Path $stageDist -Force | Out-Null
    }
    $stageExe = Join-Path $stageDist 'TLD-Vibe-Loader-Manager.exe'
    Copy-Item -LiteralPath $managerExePath -Destination $stageExe -Force

    # --- Archive zip -------------------------------------------------------------------

    & $tar -a -c -f $zipPath -C $outDir $stageName
    $tarCreateExit = $LASTEXITCODE
    if ($tarCreateExit -ne 0) {
        throw ('tar.exe a echoue (code ' + $tarCreateExit + ') lors de la creation de ' + $zipPath)
    }
    if (-not (Test-Path -LiteralPath $zipPath -PathType Leaf)) {
        throw ('Archive non creee : ' + $zipPath)
    }

    # Verification du contenu de l'archive
    $listing = @(& $tar -tf $zipPath)
    $tarListExit = $LASTEXITCODE
    if ($tarListExit -ne 0) {
        throw ('tar.exe a echoue (code ' + $tarListExit + ') lors de la lecture de ' + $zipPath)
    }
    $entries = @{}
    foreach ($line in $listing) {
        $norm = ([string]$line).Trim().Replace('\', '/')
        while ($norm.StartsWith('./')) { $norm = $norm.Substring(2) }
        if ($norm.Length -gt 0) { $entries[$norm.ToLowerInvariant()] = $true }
    }
    $expected = @(
        ($stageName + '/installer/install.ps1'),
        ($stageName + '/loader/mod_loader.gd'),
        ($stageName + '/dist/TLD-Vibe-Loader-Manager.exe'),
        ($stageName + '/README.md'),
        ($stageName + '/CREDITS.md'),
        ($stageName + '/LICENSE')
    )
    $missingInZip = @()
    foreach ($e in $expected) {
        if (-not $entries.ContainsKey($e.ToLowerInvariant())) { $missingInZip += $e }
    }
    if ($missingInZip.Count -gt 0) {
        throw ("L'archive zip ne contient pas les fichiers attendus :`n  - " + ($missingInZip -join "`n  - "))
    }
    $forbiddenPrefixes = @(
        ($stageName + '/.git/').ToLowerInvariant(),
        ($stageName + '/.github/').ToLowerInvariant(),
        ($stageName + '/manager/target/').ToLowerInvariant(),
        ($stageName + '/dist/release/').ToLowerInvariant()
    )
    $forbiddenExact = @(
        ($stageName + '/.gitignore').ToLowerInvariant(),
        ($stageName + '/.gitattributes').ToLowerInvariant()
    )
    $foundForbidden = New-Object System.Collections.Generic.List[string]
    foreach ($k in $entries.Keys) {
        foreach ($f in $forbiddenPrefixes) {
            if ($k.StartsWith($f)) { [void]$foundForbidden.Add($k) }
        }
        foreach ($f in $forbiddenExact) {
            if ($k -eq $f) { [void]$foundForbidden.Add($k) }
        }
    }
    if ($foundForbidden.Count -gt 0) {
        throw ("L'archive zip contient des elements exclus :`n  - " + (($foundForbidden | Select-Object -Unique) -join "`n  - "))
    }

    # --- Executable autonome + empreintes ----------------------------------------------

    $standaloneExe = Join-Path $outDir 'TLD-Vibe-Loader-Manager.exe'
    if ($standaloneExe.ToLowerInvariant() -ne $managerExePath.ToLowerInvariant()) {
        Copy-Item -LiteralPath $managerExePath -Destination $standaloneExe -Force
    }
    $sumsPath = Join-Path $outDir 'SHA256SUMS.txt'
    $hashZip = Get-Sha256Lower $zipPath
    $hashExe = Get-Sha256Lower $standaloneExe
    $sumsText = $hashZip + '  ' + $stageName + '.zip' + "`n" + $hashExe + '  TLD-Vibe-Loader-Manager.exe' + "`n"
    [System.IO.File]::WriteAllText($sumsPath, $sumsText, $script:Utf8NoBom)

    # --- Resume ------------------------------------------------------------------------

    $zipInfo = Get-Item -LiteralPath $zipPath
    $exeInfo = Get-Item -LiteralPath $standaloneExe
    $sumsInfo = Get-Item -LiteralPath $sumsPath
    Write-Host ''
    Write-Host ('[OK] Archive zip  : ' + $zipInfo.FullName + ' (' + $zipInfo.Length + ' octets)')
    Write-Host ('[OK] Gestionnaire : ' + $exeInfo.FullName + ' (' + $exeInfo.Length + ' octets)')
    Write-Host ('[OK] Empreintes   : ' + $sumsInfo.FullName + ' (' + $sumsInfo.Length + ' octets)')
    Write-Host ('     ' + $hashZip + '  ' + $stageName + '.zip')
    Write-Host ('     ' + $hashExe + '  TLD-Vibe-Loader-Manager.exe')
    Write-Host ('[OK] Staging      : ' + $stageDir + ' (conserve pour inspection)')
    exit 0
} catch {
    Write-Host ('[ERREUR] ' + $_.Exception.Message)
    exit 1
}