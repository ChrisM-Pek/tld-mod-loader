
$ErrorActionPreference = 'Stop'
$tld = Join-Path $env:APPDATA 'TLD'
$work = 'E:\godot\work\grip_order_ev'
$repoLoader = 'E:\godot\tld-mod-loader\loader\mod_loader.gd'

# 0. Aucune instance du jeu
Get-Process -Name TheLongDrive -ErrorAction SilentlyContinue | ForEach-Object { Stop-Process -Id $_.Id -Force; Start-Sleep -Milliseconds 500 }

# 1. Loader 0.2.1 (staging)
$dstLoader = Join-Path $tld 'mod_loader\mod_loader.gd'
Copy-Item -Force -LiteralPath $repoLoader -Destination $dstLoader
$hRepo = (Get-FileHash -LiteralPath $repoLoader -Algorithm SHA256).Hash
$hDst = (Get-FileHash -LiteralPath $dstLoader -Algorithm SHA256).Hash
Write-Output ("loader installed: repo=$hRepo dst=$hDst equal=" + ($hRepo -eq $hDst))
if ($hRepo -ne $hDst) { throw 'loader hash mismatch' }
$ver = (Select-String -LiteralPath $dstLoader -Pattern '^const LOADER_VERSION').Line
Write-Output ("loader line: " + $ver)

# 2. Mod de test temporaire
$dstMod = Join-Path $tld 'mods\zz_order_grip_test'
if (Test-Path -LiteralPath $dstMod) { Remove-Item -Recurse -Force -LiteralPath $dstMod }
New-Item -ItemType Directory -Force -Path $dstMod | Out-Null
Copy-Item -Force -LiteralPath (Join-Path $work 'test_mod\mod.json') -Destination (Join-Path $dstMod 'mod.json')
Copy-Item -Force -LiteralPath (Join-Path $work 'test_mod\main.gd') -Destination (Join-Path $dstMod 'main.gd')
foreach ($f in @('mod.json', 'main.gd')) {
  $a = (Get-FileHash -LiteralPath (Join-Path $work ('test_mod\' + $f)) -Algorithm SHA256).Hash
  $b = (Get-FileHash -LiteralPath (Join-Path $dstMod $f) -Algorithm SHA256).Hash
  Write-Output ("test mod $f sha256=$b equal=" + ($a -eq $b))
}

# 3. Mettre de cote rocket_uzi_test (mod de test d'un autre harnais, present dans mods\ au moment du backup)
$aside = Join-Path $work 'aside'
New-Item -ItemType Directory -Force -Path $aside | Out-Null
$ru = Join-Path $tld 'mods\rocket_uzi_test'
if (Test-Path -LiteralPath $ru) {
  $dstAside = Join-Path $aside 'rocket_uzi_test'
  if (Test-Path -LiteralPath $dstAside) { Remove-Item -Recurse -Force -LiteralPath $dstAside }
  Move-Item -LiteralPath $ru -Destination $dstAside
  Write-Output "rocket_uzi_test deplace vers $dstAside"
  Get-ChildItem -LiteralPath $dstAside -Recurse -File | ForEach-Object { Write-Output ("aside " + (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash + "  " + $_.Name) }
} else { Write-Output 'rocket_uzi_test absent de mods' }

# 4. Verifier skip_main_menu=true dans settings.cfg (deja present -> idempotent)
$settingsPath = Join-Path $tld 'settings.cfg'
$txt = [System.IO.File]::ReadAllText($settingsPath)
if ($txt -notmatch '(?m)^skip_main_menu=true[ \t]*\r?$') {
  $nl = [string][char]10
  if ($txt -match '(?m)^skip_main_menu=') { $txt = [regex]::Replace($txt, '(?m)^skip_main_menu=.*$', 'skip_main_menu=true') }
  elseif ($txt -match '(?m)^\[game\]') { $txt = [regex]::Replace($txt, '(?m)^(\[game\]\r?\n)', ('$1skip_main_menu=true' + $nl), 1) }
  else { $txt = $txt + $nl + '[game]' + $nl + 'skip_main_menu=true' + $nl }
  [System.IO.File]::WriteAllText($settingsPath, $txt, (New-Object System.Text.UTF8Encoding($false)))
  Write-Output 'skip_main_menu=true ajoute a settings.cfg'
} else { Write-Output 'skip_main_menu=true deja present dans settings.cfg' }

# 5. Etat avant lancement
Write-Output '--- mods dir ---'
Get-ChildItem -LiteralPath (Join-Path $tld 'mods') | ForEach-Object { Write-Output ("DIR " + $_.Name) }
Write-Output '--- usure_pneus/mod.json load_order ---'
Select-String -LiteralPath (Join-Path $tld 'mods\usure_pneus\mod.json') -Pattern 'load_order|enabled' | ForEach-Object { Write-Output ("  " + $_.Line.Trim()) }
