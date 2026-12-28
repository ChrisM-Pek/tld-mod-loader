<#
.SYNOPSIS
    Installe ou desinstalle TLD Vibe-Loader, le mod loader de The Long Drive (Godot 4.8),
    dans le dossier utilisateur du jeu.

.DESCRIPTION
    Mode installation (par defaut) :
      - copie le contenu de ..\loader\ vers <Root>\mod_loader\
      - cree <Root>\mods et <Root>\logs si besoin
      - ajoute l'autoload "ModLoader" dans <Root>\override.cfg, section [autoload_prepend]
        (le reste du fichier est preserve ; une sauvegarde override.cfg.bak est creee avant modification)
      - avec -WithExamples : copie aussi les mods d'exemple hello_world, hello_menu et demo_override

    Mode desinstallation (-Uninstall) :
      - retire la ligne ModLoader de <Root>\override.cfg et supprime <Root>\mod_loader\
      - avec -Purge : supprime aussi <Root>\mods et <Root>\logs\mod_loader.log

    Aucun fichier du jeu (dossier Steam) n'est modifie. Le dossier <Root> par defaut est %APPDATA%\TLD.
    Le script fonctionne avec Windows PowerShell 5.1 (source 100 % ASCII).

.PARAMETER Root
    Dossier utilisateur du jeu (user://). Par defaut : %APPDATA%\TLD.

.PARAMETER Uninstall
    Desinstalle le loader au lieu de l'installer.

.PARAMETER Purge
    Utilise avec -Uninstall : supprime aussi les mods et le journal du loader.

.PARAMETER WithExamples
    A l'installation : copie aussi les mods d'exemple dans <Root>\mods.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File .\installer\install.ps1 -WithExamples

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File .\installer\install.ps1 -Uninstall -Purge
#>
[CmdletBinding()]
param(
    [string]$Root = (Join-Path $env:APPDATA 'TLD'),
    [switch]$Uninstall,
    [switch]$Purge,
    [switch]$WithExamples
)

$ErrorActionPreference = 'Stop'

# --- Constantes -------------------------------------------------------------------------

$script:ModLoaderLine     = 'ModLoader="*user://mod_loader/mod_loader.gd"'
$script:ModLoaderPattern  = '^\s*ModLoader\s*=\s*"\*user://mod_loader/mod_loader\.gd"\s*$'
$script:SectionName       = 'autoload_prepend'
$script:AnySectionPattern = '^\s*\[[^\[\]]+\]\s*(?:;.*)?$'
$script:Utf8NoBom         = New-Object System.Text.UTF8Encoding($false)
$script:PackageRoot       = Split-Path -Parent $PSScriptRoot
$script:RootDir           = $null

# --- Affichage --------------------------------------------------------------------------

function Write-Title([string]$Text) {
    Write-Host ''
    Write-Host $Text -ForegroundColor Cyan
    Write-Host ''
}

function Write-Ok([string]$Text) {
    Write-Host ('  [OK] ' + $Text) -ForegroundColor Green
}

function Write-Info([string]$Text) {
    Write-Host ('  [i]  ' + $Text)
}

function Write-WarnMsg([string]$Text) {
    Write-Host ('  [!]  ' + $Text) -ForegroundColor Yellow
}

# --- Chemins ----------------------------------------------------------------------------

function Resolve-RootPath([string]$InputPath) {
    if ([string]::IsNullOrWhiteSpace($InputPath)) {
        throw "Le parametre -Root est vide."
    }
    $unresolved = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($InputPath)
    $full = [System.IO.Path]::GetFullPath($unresolved)
    $driveRoot = [System.IO.Path]::GetPathRoot($full)
    if ($full -ne $driveRoot) {
        $full = $full.TrimEnd([char[]]@('\', '/'))
    }
    if ($full -eq [System.IO.Path]::GetPathRoot($full)) {
        throw "Refus d'utiliser la racine d'un lecteur comme dossier -Root : $full"
    }
    return $full
}

# --- Manipulation de override.cfg (texte) -----------------------------------------------

function Get-NewlineStyle([string]$Text) {
    if ([string]::IsNullOrEmpty($Text)) { return "`r`n" }
    if ($Text.Contains("`n")) {
        if ($Text.Contains("`r`n")) { return "`r`n" }
        return "`n"
    }
    return "`r`n"
}

function Get-LineList([string]$Text) {
    # Decoupe le texte en lignes (sans les fins de ligne). Retourne une List[string].
    $result = New-Object System.Collections.Generic.List[string]
    if ([string]::IsNullOrEmpty($Text)) { return ,$result }
    $norm = $Text.Replace("`r`n", "`n").Replace("`r", "`n")
    if ($norm.EndsWith("`n")) { $norm = $norm.Substring(0, $norm.Length - 1) }
    foreach ($line in $norm.Split([char]10)) { [void]$result.Add($line) }
    return ,$result
}

function Join-RawLines($Lines, [string]$Eol) {
    # Reconstruit le texte : lignes jointes par $Eol, avec un saut de ligne final si non vide.
    if ($Lines.Count -eq 0) { return '' }
    return ([string]::Join($Eol, $Lines.ToArray())) + $Eol
}

function Get-SectionRange($Lines, [string]$Name) {
    # Retourne @{ Start = indexEntete; End = indexFinExclu } de la premiere section [Name], ou $null.
    $headerPattern = '^\s*\[' + [regex]::Escape($Name) + '\]\s*(?:;.*)?$'
    $start = -1
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        if ([regex]::IsMatch($Lines[$i], $headerPattern)) { $start = $i; break }
    }
    if ($start -lt 0) { return $null }
    $end = $Lines.Count
    for ($j = $start + 1; $j -lt $Lines.Count; $j++) {
        if ([regex]::IsMatch($Lines[$j], $script:AnySectionPattern)) { $end = $j; break }
    }
    return @{ Start = $start; End = $end }
}

function Add-ModLoaderToOverrideText([string]$Text) {
    # Ajoute la ligne ModLoader dans [autoload_prepend] (cree la section au besoin).
    # Ne duplique pas la ligne si elle existe deja. Retourne @{ Text = ...; Changed = $bool }.
    $eol = Get-NewlineStyle $Text
    $lines = Get-LineList $Text
    $range = Get-SectionRange $lines $script:SectionName
    $changed = $false

    if ($null -ne $range) {
        $start = $range.Start
        $end = $range.End
        $hits = New-Object System.Collections.Generic.List[int]
        for ($i = $start + 1; $i -lt $end; $i++) {
            if ([regex]::IsMatch($lines[$i], $script:ModLoaderPattern)) { [void]$hits.Add($i) }
        }
        if ($hits.Count -eq 0) {
            # Inserer apres la derniere ligne non vide de la section (ou juste apres l'entete).
            $insertAfter = $start
            for ($i = $end - 1; $i -gt $start; $i--) {
                if (-not [string]::IsNullOrWhiteSpace($lines[$i])) { $insertAfter = $i; break }
            }
            $lines.Insert($insertAfter + 1, $script:ModLoaderLine)
            $changed = $true
        } elseif ($hits.Count -gt 1) {
            # Nettoyer d'eventuels doublons de notre propre ligne (garder la premiere).
            for ($k = $hits.Count - 1; $k -ge 1; $k--) {
                $lines.RemoveAt($hits[$k])
            }
            $changed = $true
        }
    } else {
        # Pas de section [autoload_prepend] : l'ajouter a la fin du fichier.
        if ($lines.Count -gt 0) {
            if (-not [string]::IsNullOrWhiteSpace($lines[$lines.Count - 1])) { $lines.Add('') }
        }
        $lines.Add('[' + $script:SectionName + ']')
        $lines.Add($script:ModLoaderLine)
        $changed = $true
    }

    return @{ Text = (Join-RawLines $lines $eol); Changed = $changed }
}

function Remove-ModLoaderFromOverrideText([string]$Text) {
    # Retire la ligne ModLoader de [autoload_prepend]. Si la section devient vide (lignes blanches
    # uniquement), retire aussi son entete. Retourne @{ Text = ...; Changed = $bool; SectionRemoved = $bool }.
    $eol = Get-NewlineStyle $Text
    $lines = Get-LineList $Text
    $originalCount = $lines.Count
    $range = Get-SectionRange $lines $script:SectionName
    $changed = $false
    $sectionRemoved = $false

    if ($null -ne $range) {
        $start = $range.Start
        $end = $range.End
        $removed = 0
        for ($i = $end - 1; $i -gt $start; $i--) {
            if ([regex]::IsMatch($lines[$i], $script:ModLoaderPattern)) {
                $lines.RemoveAt($i)
                $removed++
            }
        }
        if ($removed -gt 0) {
            $changed = $true
            $endAfter = $end - $removed
            $hasContent = $false
            for ($i = $start + 1; $i -lt $endAfter; $i++) {
                if (-not [string]::IsNullOrWhiteSpace($lines[$i])) { $hasContent = $true; break }
            }
            if (-not $hasContent) {
                $lines.RemoveRange($start, $endAfter - $start)
                $sectionRemoved = $true
                # Si la section etait en fin de fichier, retirer les lignes blanches finales orphelines.
                if ($end -eq $originalCount) {
                    while ($lines.Count -gt 0 -and [string]::IsNullOrWhiteSpace($lines[$lines.Count - 1])) {
                        $lines.RemoveAt($lines.Count - 1)
                    }
                }
            }
        }
    }

    return @{ Text = (Join-RawLines $lines $eol); Changed = $changed; SectionRemoved = $sectionRemoved }
}

# --- Dossier des mods -------------------------------------------------------------------

function Get-ModIds([string]$ModsDir) {
    # Emet l'identifiant (nom de dossier) de chaque sous-dossier de ModsDir contenant mod.json.
    if (Test-Path -LiteralPath $ModsDir -PathType Container) {
        $dirs = @(Get-ChildItem -LiteralPath $ModsDir -Directory -Force | Sort-Object Name)
        foreach ($d in $dirs) {
            if (Test-Path -LiteralPath (Join-Path $d.FullName 'mod.json') -PathType Leaf) {
                Write-Output $d.Name
            }
        }
    }
}

# --- Installation -----------------------------------------------------------------------

function Invoke-Install {
    Write-Title '=== TLD Vibe-Loader - installation (The Long Drive) ==='

    # 1. Copier le loader depuis ..\loader
    $source = Join-Path $script:PackageRoot 'loader'
    if (-not (Test-Path -LiteralPath $source -PathType Container)) {
        throw "Dossier source du loader introuvable : $source"
    }

    if (-not (Test-Path -LiteralPath $script:RootDir -PathType Container)) {
        New-Item -ItemType Directory -Path $script:RootDir -Force | Out-Null
        Write-Ok ('Dossier utilisateur cree : ' + $script:RootDir)
    }

    $modLoaderDir = Join-Path $script:RootDir 'mod_loader'
    if (-not (Test-Path -LiteralPath $modLoaderDir -PathType Container)) {
        New-Item -ItemType Directory -Path $modLoaderDir -Force | Out-Null
    }
    $copied = 0
    $sourceItems = @(Get-ChildItem -LiteralPath $source -Force)
    foreach ($item in $sourceItems) {
        Copy-Item -LiteralPath $item.FullName -Destination $modLoaderDir -Recurse -Force
        if ($item.PSIsContainer) {
            $copied += @(Get-ChildItem -LiteralPath $item.FullName -Recurse -File -Force).Count
        } else {
            $copied++
        }
    }
    if ($copied -eq 0) {
        Write-WarnMsg ('Le dossier source du loader est vide : ' + $source)
    }
    if (-not (Test-Path -LiteralPath (Join-Path $modLoaderDir 'mod_loader.gd') -PathType Leaf)) {
        Write-WarnMsg ('mod_loader.gd est absent de ' + $modLoaderDir + ' : Godot ne pourra pas charger le loader.')
    }
    Write-Ok ('Loader copie : ' + $source + ' -> ' + $modLoaderDir + ' (' + $copied + ' fichier(s))')

    # 2. Dossiers mods et logs
    $modsDir = Join-Path $script:RootDir 'mods'
    $logsDir = Join-Path $script:RootDir 'logs'
    foreach ($dir in @($modsDir, $logsDir)) {
        if (-not (Test-Path -LiteralPath $dir -PathType Container)) {
            New-Item -ItemType Directory -Path $dir -Force | Out-Null
            Write-Ok ('Dossier cree : ' + $dir)
        } else {
            Write-Info ('Dossier deja present : ' + $dir)
        }
    }

    # 3. override.cfg
    $overridePath = Join-Path $script:RootDir 'override.cfg'
    $backupPath = $overridePath + '.bak'
    if (Test-Path -LiteralPath $overridePath -PathType Leaf) {
        $text = [System.IO.File]::ReadAllText($overridePath, [System.Text.Encoding]::UTF8)
        $result = Add-ModLoaderToOverrideText $text
        if ($result.Changed) {
            Copy-Item -LiteralPath $overridePath -Destination $backupPath -Force
            Write-Ok ('Sauvegarde de l''ancien override.cfg : ' + $backupPath)
            [System.IO.File]::WriteAllText($overridePath, $result.Text, $script:Utf8NoBom)
            Write-Ok ('Ligne ModLoader ajoutee dans ' + $overridePath + ' (section [autoload_prepend])')
        } else {
            Write-Info ('override.cfg contient deja la ligne ModLoader : aucune modification (' + $overridePath + ')')
        }
    } elseif (Test-Path -LiteralPath $overridePath) {
        throw ('Impossible de modifier ' + $overridePath + ' : ce chemin existe mais n''est pas un fichier.')
    } else {
        $result = Add-ModLoaderToOverrideText ''
        [System.IO.File]::WriteAllText($overridePath, $result.Text, $script:Utf8NoBom)
        Write-Ok ('override.cfg cree : ' + $overridePath + ' (section [autoload_prepend])')
    }

    # 4. Mods d'exemple (-WithExamples)
    $examplesInstalled = New-Object System.Collections.Generic.List[string]
    if ($WithExamples) {
        $pairs = @(
            @{ Name = 'hello_world';   Optional = $false; Source = (Join-Path (Join-Path $script:PackageRoot 'mods') 'hello_world') },
            @{ Name = 'hello_menu';    Optional = $true;  Source = (Join-Path (Join-Path $script:PackageRoot 'mods') 'hello_menu') },
            @{ Name = 'demo_override'; Optional = $true;  Source = (Join-Path (Join-Path $script:PackageRoot 'examples') 'demo_override') }
        )
        foreach ($p in $pairs) {
            if (Test-Path -LiteralPath $p.Source -PathType Container) {
                $dest = Join-Path $modsDir $p.Name
                if (Test-Path -LiteralPath $dest) { Remove-Item -LiteralPath $dest -Recurse -Force }
                Copy-Item -LiteralPath $p.Source -Destination $dest -Recurse -Force
                [void]$examplesInstalled.Add($p.Name)
                Write-Ok ('Exemple installe : ' + $p.Name + ' -> ' + $dest)
            } elseif ($p.Optional) {
                Write-Info ('Exemple optionnel absent du paquet, ignore : ' + $p.Name + ' (' + $p.Source + ')')
            } else {
                Write-WarnMsg ('Exemple introuvable dans le paquet, ignore : ' + $p.Name + ' (' + $p.Source + ')')
            }
        }
    }

    # 5. Resume
    $mods = @(Get-ModIds $modsDir)
    Write-Host ''
    Write-Host 'Resume de l''installation' -ForegroundColor Cyan
    Write-Host ('  Dossier utilisateur (user://) : ' + $script:RootDir)
    Write-Host ('  Loader                        : ' + $modLoaderDir)
    Write-Host ('  Mods                          : ' + $modsDir)
    Write-Host ('  Journaux                      : ' + $logsDir)
    Write-Host ('  Configuration                 : ' + $overridePath)
    if ($WithExamples) {
        if ($examplesInstalled.Count -gt 0) {
            Write-Host ('  Exemples copies               : ' + ($examplesInstalled -join ', '))
        } else {
            Write-Host '  Exemples copies               : aucun'
        }
    }
    Write-Host ('  Mods detectes                 : ' + $mods.Count)
    foreach ($id in $mods) {
        Write-Host ('    - ' + $id)
    }
    Write-Host ''
    Write-Host 'Prochaines etapes :' -ForegroundColor Cyan
    Write-Host '  1. Lancez le jeu normalement depuis Steam : TLD Vibe-Loader demarre avant les autoloads du jeu.'
    Write-Host '     Aucun fichier du jeu (dossier Steam) n''est modifie.'
    Write-Host ('  2. Consultez les journaux : ' + (Join-Path $logsDir 'mod_loader.log') + ' et ' + (Join-Path $logsDir 'godot.log'))
    Write-Host ('  3. Desinstallation : powershell -NoProfile -ExecutionPolicy Bypass -File "' + $PSCommandPath + '" -Uninstall')
    Write-Host '     (ajoutez -Purge pour supprimer aussi mods\ et logs\mod_loader.log)'
    Write-Host ''
}

# --- Desinstallation --------------------------------------------------------------------

function Invoke-Uninstall {
    Write-Title '=== TLD Vibe-Loader - desinstallation (The Long Drive) ==='

    if (-not (Test-Path -LiteralPath $script:RootDir -PathType Container)) {
        Write-Info ('Le dossier ' + $script:RootDir + ' n''existe pas : rien a desinstaller.')
        return
    }

    # 1. override.cfg : retirer la ligne ModLoader
    $overridePath = Join-Path $script:RootDir 'override.cfg'
    $backupPath = $overridePath + '.bak'
    if (Test-Path -LiteralPath $overridePath -PathType Leaf) {
        $text = [System.IO.File]::ReadAllText($overridePath, [System.Text.Encoding]::UTF8)
        $res = Remove-ModLoaderFromOverrideText $text
        if (-not $res.Changed) {
            Write-Info ('Aucune ligne ModLoader dans ' + $overridePath + ' : rien a retirer.')
        } elseif ([string]::IsNullOrWhiteSpace($res.Text)) {
            Remove-Item -LiteralPath $overridePath -Force
            Write-Ok ('Ligne ModLoader retiree et override.cfg supprime (plus aucun contenu) : ' + $overridePath)
        } else {
            [System.IO.File]::WriteAllText($overridePath, $res.Text, $script:Utf8NoBom)
            if ($res.SectionRemoved) {
                Write-Ok ('Ligne ModLoader retiree de ' + $overridePath + ' (section [autoload_prepend] vide supprimee)')
            } else {
                Write-Ok ('Ligne ModLoader retiree de ' + $overridePath)
            }
        }
        if (Test-Path -LiteralPath $backupPath -PathType Leaf) {
            Write-Info ('Sauvegarde conservee : ' + $backupPath)
        }
    } elseif (Test-Path -LiteralPath $overridePath) {
        Write-WarnMsg ('' + $overridePath + ' existe mais n''est pas un fichier : ignore.')
    } else {
        Write-Info ('override.cfg absent : rien a retirer (' + $overridePath + ')')
    }

    # 2. Dossier mod_loader
    $modLoaderDir = Join-Path $script:RootDir 'mod_loader'
    if (Test-Path -LiteralPath $modLoaderDir) {
        Remove-Item -LiteralPath $modLoaderDir -Recurse -Force
        Write-Ok ('Dossier du loader supprime : ' + $modLoaderDir)
    } else {
        Write-Info ('Dossier du loader deja absent : ' + $modLoaderDir)
    }

    # 3. -Purge : mods et journal du loader
    $modsDir = Join-Path $script:RootDir 'mods'
    $loaderLog = Join-Path (Join-Path $script:RootDir 'logs') 'mod_loader.log'
    if ($Purge) {
        if (Test-Path -LiteralPath $modsDir) {
            Remove-Item -LiteralPath $modsDir -Recurse -Force
            Write-Ok ('Dossier des mods supprime (-Purge) : ' + $modsDir)
        } else {
            Write-Info ('Dossier des mods deja absent : ' + $modsDir)
        }
        if (Test-Path -LiteralPath $loaderLog -PathType Leaf) {
            Remove-Item -LiteralPath $loaderLog -Force
            Write-Ok ('Journal du loader supprime (-Purge) : ' + $loaderLog)
        } else {
            Write-Info ('Journal du loader deja absent : ' + $loaderLog)
        }
        Write-Info 'Les autres journaux du jeu (logs\godot.log, etc.) ne sont pas touches.'
    }

    # 4. Resume
    Write-Host ''
    Write-Host 'Resume de la desinstallation' -ForegroundColor Cyan
    Write-Host ('  Dossier utilisateur : ' + $script:RootDir)
    Write-Host ('  Loader              : ' + $modLoaderDir + ' (supprime)')
    Write-Host ('  override.cfg        : ' + $overridePath)
    if ($Purge) {
        Write-Host '  -Purge              : mods\ et logs\mod_loader.log supprimes'
    } else {
        Write-Host ('  Conserves           : ' + $modsDir + ' et ' + (Join-Path $script:RootDir 'logs'))
        Write-Host '  (relancez avec -Uninstall -Purge pour les supprimer aussi)'
    }
    Write-Host ''
}

# --- Point d'entree ---------------------------------------------------------------------

try {
    if ($Purge -and -not $Uninstall) {
        throw "-Purge s'utilise uniquement avec -Uninstall."
    }

    $script:RootDir = Resolve-RootPath -InputPath $Root

    if ($Uninstall) {
        Invoke-Uninstall
    } else {
        Invoke-Install
    }
    exit 0
} catch {
    Write-Host ''
    Write-Host ('ERREUR : ' + $_.Exception.Message) -ForegroundColor Red
    Write-Host ''
    exit 1
}
