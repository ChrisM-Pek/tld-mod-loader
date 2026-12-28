<#
.SYNOPSIS
    Build a mod PCK for The Long Drive (Godot 4.8, embedded PCK) for TLD Vibe-Loader.
.DESCRIPTION
    Stages a copy of -Src, compiles every *.gd with GDRE Tools into .gdc plus a
    sibling .gd.remap file, then packs the staged tree into -Out with Godot PCKPacker.
    With -NoCompile the staged files are packed as-is (no compilation, no remap).
.EXAMPLE
    .\pack_mod.ps1 -Src ..\examples\demo_override\src -Out ..\examples\demo_override\mod.pck
.EXAMPLE
    .\pack_mod.ps1 -Src .\src -Out .\mod.pck -NoCompile
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$Src,
    [Parameter(Mandatory = $true)][string]$Out,
    [switch]$NoCompile,
    [string]$GodotPath = "",
    [string]$GdrePath = "",
    [string]$Bytecode = "4.8.0"
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = "Stop"

function Invoke-Native {
    param([string]$FilePath, [string[]]$Arguments)
    $prev = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        $lines = @(& $FilePath @Arguments 2>&1 | ForEach-Object { $_.ToString() })
        $code = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $prev
    }
    $text = ($lines -join [Environment]::NewLine)
    return New-Object psobject -Property @{ ExitCode = $code; Output = $text }
}

$exitCode = 0
$stage = $null

try {
    $srcFull = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Src)
    if (-not (Test-Path -LiteralPath $srcFull -PathType Container)) {
        throw "Source directory not found: $srcFull"
    }
    $outFull = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Out)
    if (Test-Path -LiteralPath $outFull -PathType Container) {
        throw "Output path is a directory, expected a .pck file path: $outFull"
    }

    $scriptDir = $PSScriptRoot
    $packerGd = Join-Path $scriptDir "pck_packer.gd"
    if (-not (Test-Path -LiteralPath $packerGd -PathType Leaf)) {
        throw "Helper script not found: $packerGd"
    }

    if ([string]::IsNullOrEmpty($GodotPath)) { $GodotPath = [Environment]::GetEnvironmentVariable("TLD_GODOT") }
    if ([string]::IsNullOrEmpty($GodotPath)) { $GodotPath = "E:\godot\godotengine\Godot_v4.8-stable_win64_console.exe" }
    if ([string]::IsNullOrEmpty($GdrePath)) { $GdrePath = [Environment]::GetEnvironmentVariable("TLD_GDRE") }
    if ([string]::IsNullOrEmpty($GdrePath)) { $GdrePath = "E:\godot\tools\gdre\gdre_tools.exe" }

    if (-not (Test-Path -LiteralPath $GodotPath -PathType Leaf)) {
        throw "Godot 4.8 console binary not found: $GodotPath"
    }
    if (-not $NoCompile -and -not (Test-Path -LiteralPath $GdrePath -PathType Leaf)) {
        throw "GDRE Tools not found: $GdrePath"
    }

    $outDir = Split-Path -Parent $outFull
    if ($outDir -and -not (Test-Path -LiteralPath $outDir -PathType Container)) {
        New-Item -ItemType Directory -Force -Path $outDir | Out-Null
    }

    # 1. Stage a copy of the source tree in a private temp directory.
    $stageBase = Join-Path ([System.IO.Path]::GetTempPath()) ("tld_pack_" + [guid]::NewGuid().ToString("N"))
    $stage = Join-Path $stageBase "src"
    New-Item -ItemType Directory -Force -Path $stage | Out-Null
    Get-ChildItem -LiteralPath $srcFull -Force | ForEach-Object {
        Copy-Item -LiteralPath $_.FullName -Destination $stage -Recurse -Force
    }

    # 2. Compile every *.gd to .gdc (same relative path) and write the .gd.remap file.
    $compiled = 0
    if (-not $NoCompile) {
        $gdFiles = @(Get-ChildItem -LiteralPath $stage -Recurse -Force -File | Where-Object { $_.Extension -ieq ".gd" })
        foreach ($gd in $gdFiles) {
            $rel = $gd.FullName.Substring($stage.Length + 1).Replace("\", "/")
            $resGdc = "res://" + $rel.Substring(0, $rel.Length - 3) + ".gdc"
            $gdcPath = [System.IO.Path]::ChangeExtension($gd.FullName, ".gdc")
            $remapPath = $gd.FullName + ".remap"
            if (Test-Path -LiteralPath $gdcPath) { Remove-Item -LiteralPath $gdcPath -Force }
            $startUtc = [DateTime]::UtcNow.AddSeconds(-2)
            $res = Invoke-Native -FilePath $GdrePath -Arguments @("--headless", ("--compile=" + $gd.FullName), ("--bytecode=" + $Bytecode), ("--output=" + $gd.DirectoryName))
            if ($res.ExitCode -ne 0) {
                throw ("GDRE failed to compile " + $rel + " (exit " + $res.ExitCode + "):" + [Environment]::NewLine + $res.Output)
            }
            if (-not (Test-Path -LiteralPath $gdcPath -PathType Leaf)) {
                throw ("GDRE produced no .gdc for " + $rel + ":" + [Environment]::NewLine + $res.Output)
            }
            $gdcItem = Get-Item -LiteralPath $gdcPath
            if ($gdcItem.Length -le 0) {
                throw ("Compiled .gdc is empty for " + $rel + ":" + [Environment]::NewLine + $res.Output)
            }
            if ($gdcItem.LastWriteTimeUtc -lt $startUtc) {
                throw ("Compiled .gdc is stale (older than the compile start) for " + $rel)
            }
            # Never pack the raw .gd source.
            Remove-Item -LiteralPath $gd.FullName -Force
            $remapText = "[remap]`n`npath=`"$resGdc`"`n"
            [System.IO.File]::WriteAllText($remapPath, $remapText, (New-Object System.Text.UTF8Encoding($false)))
            $compiled++
        }
    }

    # 3. Pack the staged tree with Godot PCKPacker.
    if (Test-Path -LiteralPath $outFull) { Remove-Item -LiteralPath $outFull -Force }
    $packRes = Invoke-Native -FilePath $GodotPath -Arguments @("--headless", "--script", $packerGd, "--", "--src", $stage, "--out", $outFull)
    if ($packRes.ExitCode -ne 0) {
        throw ("Godot PCKPacker failed (exit " + $packRes.ExitCode + "):" + [Environment]::NewLine + $packRes.Output)
    }
    if ($packRes.Output -notmatch "PACK_OK") {
        throw ("Godot PCKPacker did not report PACK_OK:" + [Environment]::NewLine + $packRes.Output)
    }
    if (-not (Test-Path -LiteralPath $outFull -PathType Leaf)) {
        throw ("PCK was not written: " + $outFull)
    }

    # 4. Summary.
    $packed = @(Get-ChildItem -LiteralPath $stage -Recurse -Force -File | ForEach-Object { $_.FullName.Substring($stage.Length + 1).Replace("\", "/") } | Sort-Object)
    $pckItem = Get-Item -LiteralPath $outFull
    $modeText = "raw files (NoCompile)"
    if (-not $NoCompile) { $modeText = "compile .gd -> .gdc + .gd.remap (bytecode " + $Bytecode + ")" }
    Write-Host ("[pack_mod] Source  : " + $srcFull)
    Write-Host ("[pack_mod] Output  : " + $outFull)
    Write-Host ("[pack_mod] Mode    : " + $modeText)
    if (-not $NoCompile) { Write-Host ("[pack_mod] Compiled: " + $compiled + " script(s)") }
    Write-Host ("[pack_mod] Files   : " + $packed.Count)
    Write-Host ("[pack_mod] Size    : " + $pckItem.Length + " bytes")
    foreach ($p in $packed) { Write-Host ("  res://" + $p) }
}
catch {
    [Console]::Error.WriteLine("[pack_mod] ERROR: " + $_.Exception.Message)
    $exitCode = 1
}
finally {
    if ($stage) {
        $stageBase = Split-Path -Parent $stage
        if ($stageBase -and (Test-Path -LiteralPath $stageBase)) {
            Remove-Item -LiteralPath $stageBase -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}

exit $exitCode
