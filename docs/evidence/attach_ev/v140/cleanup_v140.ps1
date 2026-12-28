$ErrorActionPreference = 'Stop'
$tld = Join-Path $env:APPDATA 'TLD'
$bk = 'E:\godot\work\attach_ev\backup_v140'
$out = 'E:\godot\work\attach_ev\v140\verification_nettoyage.txt'
$o = @()
$o += ('VERIFICATION NETTOYAGE v1.4.0 - ' + (Get-Date -Format o))
$o += '--- avant restauration ---'
$o += ('TheLongDrive processes: ' + @(Get-Process TheLongDrive -ErrorAction SilentlyContinue).Count)
$o += ('settings.cfg (re-ecrit par le jeu pendant le run): {0} o sha {1}' -f (Get-Item "$tld\settings.cfg").Length, (Get-FileHash "$tld\settings.cfg" -Algorithm SHA256).Hash)
$o += ('override.cfg (apres run): {0} o sha {1}' -f (Get-Item "$tld\override.cfg").Length, (Get-FileHash "$tld\override.cfg" -Algorithm SHA256).Hash)
# 1. remove test mod
$tm = "$tld\mods\attach_ev_test140"
if (Test-Path $tm) { Remove-Item -Recurse -Force $tm }
$o += ('test mod attach_ev_test140 supprime: ' + (-not (Test-Path $tm)))
# 2. restore saves
if (Test-Path "$tld\saves") { Remove-Item -Recurse -Force "$tld\saves" }
New-Item -ItemType Directory -Force -Path "$tld\saves" | Out-Null
Copy-Item -Path "$bk\saves\*" -Destination "$tld\saves" -Recurse -Force
# 3. restore settings.cfg, override.cfg
Copy-Item -Force "$bk\settings.cfg" "$tld\settings.cfg"
Copy-Item -Force "$bk\override.cfg" "$tld\override.cfg"
# 4. restore logs
if (Test-Path "$tld\logs") { Remove-Item -Recurse -Force "$tld\logs" }
New-Item -ItemType Directory -Force -Path "$tld\logs" | Out-Null
Copy-Item -Path "$bk\logs\before\*" -Destination "$tld\logs" -Recurse -Force
$o += ''
$o += '--- apres restauration ---'
$hs = (Get-FileHash "$tld\settings.cfg" -Algorithm SHA256).Hash
$o += ('settings.cfg: {0} o sha {1} | restaure == backup B8C3FB2D679E58F6A62D6C499A567543A08303971AA675B3A6769A3CA850CC03: {2}' -f (Get-Item "$tld\settings.cfg").Length, $hs, ($hs -eq 'B8C3FB2D679E58F6A62D6C499A567543A08303971AA675B3A6769A3CA850CC03'))
$o += ('  NOTE: etat initial observe different de l''etat decrit dans la consigne (514 o sha 874fd330...). Aucune section [game]. Restauration = copie exacte de l''etat capture dans backup_v140 (555 o, section [input] presente).')
$ho = (Get-FileHash "$tld\override.cfg" -Algorithm SHA256).Hash
$o += ('override.cfg: {0} o sha {1} | attendu 84b7b48d692f205da8f01cf39a9d0898cf10e3f1a41dbe630b009ccac982ee2a: {2}' -f (Get-Item "$tld\override.cfg").Length, $ho, ($ho.ToLower() -eq '84b7b48d692f205da8f01cf39a9d0898cf10e3f1a41dbe630b009ccac982ee2a'))
$hm = (Get-FileHash "$tld\mod_loader\mod_loader.gd" -Algorithm SHA256).Hash
$o += ('mod_loader.gd: {0} o sha {1} | attendu cda8a581...: {2}' -f (Get-Item "$tld\mod_loader\mod_loader.gd").Length, $hm, ($hm.ToLower() -eq 'cda8a581f80f1e0bb6b9410138b90b181b978f6dfb1280e8955272420877d72a'))
# saves manifest comparison
$saveLines = Get-Content "$bk\manifest_backup_v140_sha256.txt"
$inSaves = $false
$saveOk = 0; $saveBad = 0
$curSaves = @(Get-ChildItem "$tld\saves" -Recurse -File -Force)
foreach ($l in $saveLines) {
  if ($l -match '^## SAVES') { $inSaves = $true; continue }
  if ($l -match '^## ') { $inSaves = $false; continue }
  if ($inSaves -and $l -match '^([0-9A-F]{64})\s+(\d+)\s+(.+?)\s+match=True$') {
    $h = $Matches[1]; $rel = $Matches[3]
    $p = Join-Path "$tld\saves" $rel
    if ((Test-Path $p) -and ((Get-FileHash $p -Algorithm SHA256).Hash -eq $h)) { $saveOk++ } else { $saveBad++; $o += ("SAVE MISMATCH: $rel") }
  }
}
$o += ('saves: {0} fichiers attendus (manifest), {1} correspondent SHA-256, {2} ecarts ; fichiers presents: {3}' -f ($saveOk + $saveBad), $saveOk, $saveBad, $curSaves.Count)
$o += ('saves == backup_v140\saves (contenu): ' + ($saveBad -eq 0))
# logs comparison
$logLines = Get-Content "$bk\manifest_backup_v140_sha256.txt"
$inLogs = $false
$logOk = 0; $logBad = 0
foreach ($l in $logLines) {
  if ($l -match '^## LOGS BEFORE') { $inLogs = $true; continue }
  if ($inLogs -and $l -match '^([0-9A-F]{64})\s+(\d+)\s+(.+?)\s+match=True$') {
    $h = $Matches[1]; $rel = $Matches[3]
    $p = Join-Path "$tld\logs" $rel
    if ((Test-Path $p) -and ((Get-FileHash $p -Algorithm SHA256).Hash -eq $h)) { $logOk++ } else { $logBad++; $o += ("LOG MISMATCH: $rel") }
  }
}
$curLogs = @(Get-ChildItem "$tld\logs" -Recurse -File -Force)
$o += ('logs: {0} attendus, {1} correspondent SHA-256, {2} ecarts ; fichiers presents: {3} ; test log attach_ev_test140.txt present: {4}' -f ($logOk + $logBad), $logOk, $logBad, $curLogs.Count, (Test-Path "$tld\logs\attach_ev_test140.txt"))
$o += ('logs files: ' + (($curLogs | Sort-Object Name | ForEach-Object { $_.Name + ' (' + $_.Length + ')' }) -join ', '))
# mods dir
$modsEntries = @(Get-ChildItem "$tld\mods" -Force)
$o += ('mods\ contient: ' + (($modsEntries | ForEach-Object { $_.Name }) -join ', '))
$o += ('attach_ev_test140 present: ' + (Test-Path "$tld\mods\attach_ev_test140"))
# installed mod verification
$src = 'E:\godot\tld-mod-loader\mods\attach_everything'
$dst = "$tld\mods\attach_everything"
$work = @(Get-ChildItem $src -Recurse -File -Force | Sort-Object FullName)
$inst = @(Get-ChildItem $dst -Recurse -File -Force | Sort-Object FullName)
$allOk = $true
$o += '--- mod installe apres nettoyage ---'
$o += ('installed file count: ' + $inst.Count + ' ; workspace file count: ' + $work.Count)
foreach ($f in $work) {
  $rel = $f.FullName.Substring($src.Length+1)
  $d = Join-Path $dst $rel
  $hs = (Get-FileHash $f.FullName -Algorithm SHA256).Hash
  $hd = if (Test-Path $d) { (Get-FileHash $d -Algorithm SHA256).Hash } else { 'MISSING' }
  $ok = ($hs -eq $hd)
  if (-not $ok) { $allOk = $false }
  $o += ("{0}  {1}  {2}  sha={3}  ws_sha={4}" -f $ok, $(if (Test-Path $d) { (Get-Item $d).Length } else { 0 }), $rel, $hd, $hs)
}
$extra = $inst | Where-Object { $_.FullName.Substring($dst.Length+1).ToLower() -notin ($work | ForEach-Object { $_.FullName.Substring($src.Length+1).ToLower() }) }
$o += ('extra files installed: ' + $extra.Count)
if ($extra.Count -gt 0) { $allOk = $false }
$o += ('MOD_V140_CONFORME=' + $allOk)
$o += ('mod.json version: ' + ((Get-Content "$dst\mod.json" -Raw) | ConvertFrom-Json).version)
# processes
$o += '--- processus ---'
$p1 = @(Get-Process TheLongDrive -ErrorAction SilentlyContinue)
$o += ('TheLongDrive: ' + $p1.Count)
$ps = @(Get-Process powershell,pwsh -ErrorAction SilentlyContinue | Where-Object { $_.Id -ne $PID })
$o += ('powershell/pwsh autres que ce script: ' + (($ps | ForEach-Object { $_.Id.ToString() + ':' + $_.ProcessName }) -join ', '))
$gd = @(Get-Process godot,Godot_v4* -ErrorAction SilentlyContinue)
$o += ('godot processes: ' + $gd.Count)
$o += '--- fichiers %APPDATA%\TLD modifies par le run et NON restaures (hors perimetre de restauration) ---'
$o += 'loading_log.txt: 181137 o (etait 173937 o avant) - log du jeu reecrit par le run headless'
$o += 'shaders_baked.txt: 26 o (etait 49 o avant) - reecrit par Godot au lancement'
$o += 'shader_cache\, vulkan\ : non modifies (mtimes 26/12)'
Set-Content -Path $out -Value $o -Encoding UTF8
Get-Content $out -Raw
