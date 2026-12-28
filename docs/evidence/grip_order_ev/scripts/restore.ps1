
$ErrorActionPreference = 'Stop'
$tld = Join-Path $env:APPDATA 'TLD'
$work = 'E:\godot\work\grip_order_ev'
$bak = Join-Path $work 'backup'
$out = Join-Path $work 'out'
$repoLoader = 'E:\godot\tld-mod-loader\loader\mod_loader.gd'

Get-Process -Name TheLongDrive -ErrorAction SilentlyContinue | ForEach-Object { Stop-Process -Id $_.Id -Force; Start-Sleep -Milliseconds 500 }

# 1. Supprimer le mod de test temporaire
$tm = Join-Path $tld 'mods\zz_order_grip_test'
if (Test-Path -LiteralPath $tm) { Remove-Item -Recurse -Force -LiteralPath $tm; Write-Output 'supprime: mods\zz_order_grip_test' }

# 2. Restaurer mods\ et saves\ a l'identique du backup (copie + suppression des extras)
foreach ($root in @('mods', 'saves')) {
  $liveRoot = Join-Path $tld $root
  $bakRoot = Join-Path $bak $root
  New-Item -ItemType Directory -Force -Path $liveRoot | Out-Null
  foreach ($b in (Get-ChildItem -LiteralPath $bakRoot -Recurse -Force -File)) {
    $rel = $b.FullName.Substring($bakRoot.Length + 1)
    $dst = Join-Path $liveRoot $rel
    $dir = Split-Path -Parent $dst
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    Copy-Item -Force -LiteralPath $b.FullName -Destination $dst
  }
  foreach ($l in (Get-ChildItem -LiteralPath $liveRoot -Recurse -Force -File)) {
    $rel = $l.FullName.Substring($liveRoot.Length + 1)
    if (-not (Test-Path -LiteralPath (Join-Path $bakRoot $rel))) { Remove-Item -Force -LiteralPath $l.FullName; Write-Output ("extra supprime: $root\$rel") }
  }
  # dossiers vides en trop
  foreach ($d in (Get-ChildItem -LiteralPath $liveRoot -Recurse -Force -Directory | Sort-Object FullName -Descending)) {
    if (@(Get-ChildItem -LiteralPath $d.FullName -Force).Count -eq 0) {
      $rel = $d.FullName.Substring($liveRoot.Length + 1)
      if (-not (Test-Path -LiteralPath (Join-Path $bakRoot $rel))) { Remove-Item -Force -LiteralPath $d.FullName; Write-Output ("dossier vide supprime: $root\$rel") }
    }
  }
  Write-Output "restaure: $root\"
}

# 3. Restaurer settings.cfg et override.cfg
Copy-Item -Force -LiteralPath (Join-Path $bak 'settings.cfg') -Destination (Join-Path $tld 'settings.cfg')
Copy-Item -Force -LiteralPath (Join-Path $bak 'override.cfg') -Destination (Join-Path $tld 'override.cfg')
Write-Output 'restaure: settings.cfg, override.cfg'

# 4. Supprimer les logs de test
foreach ($f in @('grip_order_test.txt')) {
  $p = Join-Path $tld ('logs\' + $f)
  if (Test-Path -LiteralPath $p) { Remove-Item -Force -LiteralPath $p; Write-Output ("log de test supprime: " + $f) }
}
foreach ($p in @(Get-ChildItem -LiteralPath (Join-Path $tld 'logs') -Filter 'grip_order_*.png' -ErrorAction SilentlyContinue)) { Remove-Item -Force -LiteralPath $p.FullName; Write-Output ("png de test supprime: " + $p.Name) }

# 5. NE PAS toucher mod_loader\mod_loader.gd : il doit rester le loader 0.2.1
$liveLoader = Join-Path $tld 'mod_loader\mod_loader.gd'
$hLoader = (Get-FileHash -LiteralPath $liveLoader -Algorithm SHA256).Hash
$hRepo = (Get-FileHash -LiteralPath $repoLoader -Algorithm SHA256).Hash
$verLine = (Select-String -LiteralPath $liveLoader -Pattern '^const LOADER_VERSION').Line

# 6. Verifications
$issues = New-Object System.Collections.Generic.List[string]
foreach ($b in (Get-ChildItem -LiteralPath (Join-Path $bak 'mods'),(Join-Path $bak 'saves') -Recurse -Force -File)) {
  $rel = $b.FullName.Substring($bak.Length + 1)
  $live = Join-Path $tld $rel
  if (-not (Test-Path -LiteralPath $live)) { $issues.Add("MISSING $rel") }
  else {
    $h1 = (Get-FileHash -LiteralPath $b.FullName -Algorithm SHA256).Hash
    $h2 = (Get-FileHash -LiteralPath $live -Algorithm SHA256).Hash
    if ($h1 -ne $h2) { $issues.Add("HASH-DIFF $rel") }
  }
}
foreach ($root in @('mods', 'saves')) {
  $liveRoot = Join-Path $tld $root
  foreach ($l in (Get-ChildItem -LiteralPath $liveRoot -Recurse -Force -File)) {
    $rel = $l.FullName.Substring($tld.Length + 1)
    if (-not (Test-Path -LiteralPath (Join-Path $bak $rel))) { $issues.Add("EXTRA $rel") }
  }
}
foreach ($f in @('settings.cfg', 'override.cfg')) {
  $h1 = (Get-FileHash -LiteralPath (Join-Path $bak $f) -Algorithm SHA256).Hash
  $h2 = (Get-FileHash -LiteralPath (Join-Path $tld $f) -Algorithm SHA256).Hash
  if ($h1 -ne $h2) { $issues.Add("HASH-DIFF $f") }
}
if ($hLoader -ne $hRepo) { $issues.Add('LOADER-HASH-DIFF vs repo') }
if ($verLine -notmatch '0\.2\.1') { $issues.Add('LOADER VERSION pas 0.2.1') }

# 7. final_hashes.txt
$fh = New-Object System.Collections.Generic.List[string]
$fh.Add("# final_hashes - " + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
$fh.Add("# Etat final de %APPDATA%\TLD apres restauration ; loader 0.2.1 conserve.")
$fh.Add("")
$fh.Add("## Loader installe (conserve, PAS restaure)")
$fh.Add(("{0}  {1}  mod_loader/mod_loader.gd  [{2}]  repo={3}" -f $hLoader, (Get-Item -LiteralPath $liveLoader).Length, $verLine.Trim(), $(if ($hLoader -eq $hRepo) { 'IDENTIQUE-REPO' } else { 'DIFF-REPO' })))
$fh.Add("")
$fh.Add("## Fichiers restaures : comparaison SHA256 backup vs live")
$mismatch = 0
foreach ($b in (Get-ChildItem -LiteralPath (Join-Path $bak 'mods'),(Join-Path $bak 'saves') -Recurse -Force -File)) {
  $rel = $b.FullName.Substring($bak.Length + 1)
  $live = Join-Path $tld $rel
  $h1 = (Get-FileHash -LiteralPath $b.FullName -Algorithm SHA256).Hash
  $h2 = if (Test-Path -LiteralPath $live) { (Get-FileHash -LiteralPath $live -Algorithm SHA256).Hash } else { 'ABSENT' }
  $st = if ($h1 -eq $h2) { 'MATCH' } else { $mismatch++; 'DIFF' }
  $fh.Add(("{0}  {1}  {2}" -f $st, $h2, $rel))
}
foreach ($f in @('settings.cfg', 'override.cfg')) {
  $h1 = (Get-FileHash -LiteralPath (Join-Path $bak $f) -Algorithm SHA256).Hash
  $h2 = (Get-FileHash -LiteralPath (Join-Path $tld $f) -Algorithm SHA256).Hash
  $st = if ($h1 -eq $h2) { 'MATCH' } else { $mismatch++; 'DIFF' }
  $fh.Add(("{0}  {1}  {2}" -f $st, $h2, $f))
}
$fh.Add("")
$fh.Add("## Fichiers live en trop par rapport au backup (mods, saves, settings, override)")
$extras = 0
foreach ($root in @('mods', 'saves')) {
  foreach ($l in (Get-ChildItem -LiteralPath (Join-Path $tld $root) -Recurse -Force -File)) {
    $rel = $l.FullName.Substring($tld.Length + 1)
    if (-not (Test-Path -LiteralPath (Join-Path $bak $rel))) { $extras++; $fh.Add("EXTRA " + $rel) }
  }
}
foreach ($f in @('settings.cfg', 'override.cfg')) {
  if (-not (Test-Path -LiteralPath (Join-Path $bak $f))) { $extras++; $fh.Add("EXTRA " + $f) }
}
if ($extras -eq 0) { $fh.Add("(aucun)") }
$fh.Add("")
$fh.Add("## Resultat")
$fh.Add(("mods/saves/settings/override identiques au backup : " + $(if ($issues.Count -eq 0) { 'OUI' } else { 'NON' })))
$fh.Add(("loader 0.2.1 installe, identique au repo : " + $(if ($hLoader -eq $hRepo -and $verLine -match '0\.2\.1') { 'OUI' } else { 'NON' })))
if ($issues.Count -gt 0) { foreach ($i in $issues) { $fh.Add("ISSUE " + $i) } }
[System.IO.File]::WriteAllLines((Join-Path $out 'final_hashes.txt'), $fh, (New-Object System.Text.UTF8Encoding($false)))

# 8. state_after.txt
$sa = New-Object System.Collections.Generic.List[string]
$sa.Add("# state_after - " + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
$sa.Add("# TLD dir: $tld")
$sa.Add("")
$sa.Add("## Processes (TheLongDrive|Manager) apres restauration:")
$procs = @(Get-Process | Where-Object { $_.ProcessName -match 'TheLongDrive|Manager' })
if ($procs.Count -eq 0) { $sa.Add("(aucun processus TheLongDrive / Manager)") } else { foreach ($p in $procs) { $sa.Add(("PROC {0} pid={1} start={2}" -f $p.ProcessName, $p.Id, $p.StartTime.ToString('yyyy-MM-dd HH:mm:ss'))) } }
$sa.Add("")
$sa.Add("## Fichiers (SHA256  size  mtime  path-relatif-a-TLD)")
foreach ($r in @('mods', 'mod_loader', 'saves')) {
  $p = Join-Path $tld $r
  if (Test-Path -LiteralPath $p) {
    Get-ChildItem -LiteralPath $p -Recurse -Force -File | Sort-Object FullName | ForEach-Object {
      $h = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash
      $rel = $_.FullName.Substring($tld.Length + 1) -replace '\\','/'
      $sa.Add(("{0}  {1}  {2}  {3}" -f $h, $_.Length, $_.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss'), $rel))
    }
  }
}
foreach ($f in @('settings.cfg', 'override.cfg')) {
  $p = Join-Path $tld $f
  if (Test-Path -LiteralPath $p) {
    $i = Get-Item -LiteralPath $p
    $h = (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash
    $sa.Add(("{0}  {1}  {2}  {3}" -f $h, $i.Length, $i.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss'), $f))
  }
}
$sa.Add("")
$sa.Add("## Entrees top-level de %APPDATA%\TLD")
Get-ChildItem -LiteralPath $tld -Force | Sort-Object Name | ForEach-Object { $sa.Add(("DIR  {0}" -f $_.Name)) }
$sa.Add("")
$sa.Add("## logs")
Get-ChildItem -LiteralPath (Join-Path $tld 'logs') -Force | Sort-Object Name | ForEach-Object { $sa.Add(("LOG  {0}  {1}" -f $_.Length, $_.Name)) }
[System.IO.File]::WriteAllLines((Join-Path $out 'state_after.txt'), $sa, (New-Object System.Text.UTF8Encoding($false)))

Write-Output '=== RESUME RESTAURATION ==='
Write-Output ("loader: " + $hLoader + "  " + $verLine.Trim() + "  equalRepo=" + ($hLoader -eq $hRepo))
Write-Output ("issues=" + $issues.Count + " modifierCount=" + $mismatch + " extras=" + $extras)
foreach ($i in $issues) { Write-Output ("ISSUE " + $i) }
Write-Output '--- final_hashes.txt ---'
Get-Content -LiteralPath (Join-Path $out 'final_hashes.txt') -Encoding UTF8 | Select-Object -Last 12
Write-Output '--- state_after.txt (head) ---'
Get-Content -LiteralPath (Join-Path $out 'state_after.txt') -Encoding UTF8 | Select-Object -First 20
