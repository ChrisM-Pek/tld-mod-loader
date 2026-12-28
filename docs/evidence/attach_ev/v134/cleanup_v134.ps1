$ErrorActionPreference = 'Stop'
$tld = Join-Path $env:APPDATA 'TLD'
$bk = 'E:\godot\work\attach_ev\backup_v134'
$out = 'E:\godot\work\attach_ev\v134\verification_nettoyage.txt'
$o = New-Object System.Collections.Generic.List[string]
function Add-Line($s) { $script:o.Add($s); Write-Output $s }
Add-Line ('VERIFICATION NETTOYAGE v1.3.4 - ' + (Get-Date -Format o))
Add-Line '--- avant restauration ---'
$preProc = @(Get-Process TheLongDrive -ErrorAction SilentlyContinue)
Add-Line ('TheLongDrive processes before cleanup: ' + $preProc.Count + ' ' + (($preProc | ForEach-Object { $_.Id }) -join ','))
if ($preProc.Count -gt 0) {
  $dl = (Get-Date).AddSeconds(90)
  while ((Get-Date) -lt $dl) {
    Start-Sleep -Seconds 5
    $preProc = @(Get-Process TheLongDrive -ErrorAction SilentlyContinue)
    if ($preProc.Count -eq 0) { break }
  }
  Add-Line ('after waiting up to 90s: TheLongDrive processes = ' + $preProc.Count + ' ' + (($preProc | ForEach-Object { $_.Id }) -join ',') + ' (never killed by this script)')
}
Add-Line ('settings.cfg (re-ecrit par le jeu pendant le run): {0} o sha {1}' -f (Get-Item "$tld\settings.cfg").Length, (Get-FileHash "$tld\settings.cfg" -Algorithm SHA256).Hash)
Add-Line ('override.cfg (apres run): {0} o sha {1}' -f (Get-Item "$tld\override.cfg").Length, (Get-FileHash "$tld\override.cfg" -Algorithm SHA256).Hash)
$tm = "$tld\mods\attach_ev_test134"
if (Test-Path $tm) { Remove-Item -Recurse -Force $tm }
Add-Line ('test mod attach_ev_test134 supprime: ' + (-not (Test-Path $tm)))
if (Test-Path "$tld\saves") { Remove-Item -Recurse -Force "$tld\saves" }
New-Item -ItemType Directory -Force -Path "$tld\saves" | Out-Null
Copy-Item -Path "$bk\saves\*" -Destination "$tld\saves" -Recurse -Force
Copy-Item -Force "$bk\settings.cfg" "$tld\settings.cfg"
Copy-Item -Force "$bk\override.cfg" "$tld\override.cfg"
if (Test-Path "$tld\logs") { Remove-Item -Recurse -Force "$tld\logs" }
New-Item -ItemType Directory -Force -Path "$tld\logs" | Out-Null
Copy-Item -Path "$bk\logs\*" -Destination "$tld\logs" -Recurse -Force
Add-Line ''
Add-Line '--- apres restauration ---'
$hs = (Get-FileHash "$tld\settings.cfg" -Algorithm SHA256).Hash
$hsEv = (Get-FileHash "$bk\settings.cfg" -Algorithm SHA256).Hash
Add-Line ('settings.cfg: {0} o sha {1} | backup sha {2} | identique backup: {3} | == B8C3FB2D679E58F6A62D6C499A567543A08303971AA675B3A6769A3CA850CC03: {4}' -f (Get-Item "$tld\settings.cfg").Length, $hs, $hsEv, ($hs -eq $hsEv), ($hs -eq 'B8C3FB2D679E58F6A62D6C499A567543A08303971AA675B3A6769A3CA850CC03'))
$sTxt = [System.IO.File]::ReadAllText("$tld\settings.cfg")
Add-Line ('  settings.cfg contient [game]: ' + ($sTxt -match '(?m)^\[game\]') + ' ; contient menu_p_gone/drive_keys_copied: ' + (($sTxt -match 'menu_p_gone=true') -and ($sTxt -match 'drive_keys_copied=true')))
$ho = (Get-FileHash "$tld\override.cfg" -Algorithm SHA256).Hash
Add-Line ('override.cfg: {0} o sha {1} | attendu 84b7b48d692f205da8f01cf39a9d0898cf10e3f1a41dbe630b009ccac982ee2a: {2}' -f (Get-Item "$tld\override.cfg").Length, $ho, ($ho.ToLower() -eq '84b7b48d692f205da8f01cf39a9d0898cf10e3f1a41dbe630b009ccac982ee2a'))
$hm = (Get-FileHash "$tld\mod_loader\mod_loader.gd" -Algorithm SHA256).Hash
Add-Line ('mod_loader.gd: {0} o sha {1} | attendu cda8a581f80f1e0bb6b9410138b90b181b978f6dfb1280e8955272420877d72a: {2}' -f (Get-Item "$tld\mod_loader\mod_loader.gd").Length, $hm, ($hm.ToLower() -eq 'cda8a581f80f1e0bb6b9410138b90b181b978f6dfb1280e8955272420877d72a'))
$man = Get-Content "$bk\manifest_backup_v134_sha256.txt" -Encoding UTF8
$sec = ''
$saveOk = 0; $saveBad = 0
$logOk = 0; $logBad = 0
foreach ($l in $man) {
  if ($l -match '^## SAVES') { $sec = 'saves'; continue }
  if ($l -match '^## LOGS BEFORE') { $sec = 'logs'; continue }
  if ($l -match '^## ') { $sec = 'other'; continue }
  if ($l -match '^([0-9A-F]{64})\s+(\d+)\s+(.+?)\s+match=True$') {
    $h = $Matches[1]; $sz = $Matches[2]; $rel = $Matches[3]
    if ($sec -eq 'saves') {
      $p = Join-Path "$tld\saves" $rel
      if ((Test-Path $p) -and ((Get-FileHash $p -Algorithm SHA256).Hash -eq $h) -and ((Get-Item $p).Length -eq [int]$sz)) { $saveOk++ } else { $saveBad++; Add-Line ("SAVE MISMATCH: $rel") }
    } elseif ($sec -eq 'logs') {
      $p = Join-Path "$tld\logs" $rel
      if ((Test-Path $p) -and ((Get-FileHash $p -Algorithm SHA256).Hash -eq $h) -and ((Get-Item $p).Length -eq [int]$sz)) { $logOk++ } else { $logBad++; Add-Line ("LOG MISMATCH: $rel") }
    }
  }
}
$curSaves = @(Get-ChildItem "$tld\saves" -Recurse -File -Force)
Add-Line ('saves: {0} attendus (manifest), {1} correspondent taille+SHA-256, {2} ecarts ; fichiers presents: {3}' -f ($saveOk + $saveBad), $saveOk, $saveBad, $curSaves.Count)
Add-Line ('saves == backup_v134\saves: ' + (($saveBad -eq 0) -and ($curSaves.Count -eq ($saveOk + $saveBad))))
$curLogs = @(Get-ChildItem "$tld\logs" -Recurse -File -Force)
Add-Line ('logs: {0} attendus (manifest), {1} correspondent taille+SHA-256, {2} ecarts ; fichiers presents: {3} ; test log attach_ev_test134.txt present: {4}' -f ($logOk + $logBad), $logOk, $logBad, $curLogs.Count, (Test-Path "$tld\logs\attach_ev_test134.txt"))
Add-Line ('logs files: ' + (($curLogs | Sort-Object Name | ForEach-Object { $_.Name + ' (' + $_.Length + ')' }) -join ', '))
Add-Line ('logs == backup_v134\logs: ' + (($logBad -eq 0) -and ($curLogs.Count -eq ($logOk + $logBad))))
$modsEntries = @(Get-ChildItem "$tld\mods" -Force)
Add-Line ('mods\ contient: ' + (($modsEntries | ForEach-Object { $_.Name }) -join ', '))
Add-Line ('mods\ contient seulement attach_everything: ' + (($modsEntries.Count -eq 1) -and ($modsEntries[0].Name -eq 'attach_everything')))
Add-Line ('attach_ev_test134 present: ' + (Test-Path "$tld\mods\attach_ev_test134"))
$src = 'E:\godot\tld-mod-loader\mods\attach_everything'
$dst = "$tld\mods\attach_everything"
$work = @(Get-ChildItem $src -Recurse -File -Force | Sort-Object FullName)
$inst = @(Get-ChildItem $dst -Recurse -File -Force | Sort-Object FullName)
$allOk = $true
Add-Line '--- mod installe apres nettoyage ---'
Add-Line ('installed file count: ' + $inst.Count + ' ; workspace file count: ' + $work.Count)
foreach ($f in $work) {
  $rel = $f.FullName.Substring($src.Length+1)
  $d = Join-Path $dst $rel
  $hs = (Get-FileHash $f.FullName -Algorithm SHA256).Hash
  $hd = if (Test-Path $d) { (Get-FileHash $d -Algorithm SHA256).Hash } else { 'MISSING' }
  $ok = ($hs -eq $hd)
  if (-not $ok) { $allOk = $false }
  $ld = if (Test-Path $d) { (Get-Item $d).Length } else { 0 }
  Add-Line ("{0}  {1}  {2}  sha={3}  ws_sha={4}" -f $ok, $ld, $rel, $hd, $hs)
}
$workRels = @($work | ForEach-Object { $_.FullName.Substring($src.Length+1).ToLower() })
$extra = @($inst | Where-Object { $workRels -notcontains $_.FullName.Substring($dst.Length+1).ToLower() })
Add-Line ('extra files installed: ' + $extra.Count)
if ($extra.Count -gt 0) { $allOk = $false }
Add-Line ('installed file count is 6: ' + ($inst.Count -eq 6))
if ($inst.Count -ne 6) { $allOk = $false }
Add-Line ('alapok_character dir present in installed src: ' + (Test-Path "$dst\src\addons\alapok_character"))
Add-Line ('MOD_V134_CONFORME=' + $allOk)
Add-Line ('mod.json version: ' + ((Get-Content "$dst\mod.json" -Raw) | ConvertFrom-Json).version)
Add-Line ('mod.pck size: ' + (Get-Item "$dst\mod.pck").Length)
Add-Line '--- backup_mod_v133 intact ---'
$bm = 'E:\godot\work\attach_ev\backup_mod_v133'
$bmLines = Get-Content "$bm\manifest_sha256.txt" -Encoding UTF8
$bmOk = 0; $bmBad = 0
foreach ($l in $bmLines) {
  if ($l -match '^(.+?)\|(\d+)\|([0-9a-f]{64})$') {
    $rel = $Matches[1]; $sz = [int]$Matches[2]; $h = $Matches[3]
    $p = Join-Path $bm $rel
    if ((Test-Path $p) -and ((Get-Item $p).Length -eq $sz) -and ((Get-FileHash $p -Algorithm SHA256).Hash.ToLower() -eq $h)) { $bmOk++ } else { $bmBad++; Add-Line ("V133 MISMATCH: $rel") }
  }
}
$hNote = (Get-FileHash "$bm\NOTE.txt" -Algorithm SHA256).Hash.ToLower()
$hMan = (Get-FileHash "$bm\manifest_sha256.txt" -Algorithm SHA256).Hash.ToLower()
$bmFiles = @(Get-ChildItem $bm -Recurse -File -Force)
Add-Line ('backup_mod_v133: {0} fichiers presents ; manifeste: {1} conformes / {2} ecarts (attendu 6/0)' -f $bmFiles.Count, $bmOk, $bmBad)
Add-Line ('backup_mod_v133 NOTE.txt sha {0} == 29fb22fd452419211dbb83e6c4cd7d0afaa97781b1d12cd0d0d8e05e0476ce54: {1}' -f $hNote, ($hNote -eq '29fb22fd452419211dbb83e6c4cd7d0afaa97781b1d12cd0d0d8e05e0476ce54'))
Add-Line ('backup_mod_v133 manifest_sha256.txt sha {0} == 3ad05369b33171a1b5283f387cf1ea6ec42333e8c84e7d24498a55c57aa46886: {1}' -f $hMan, ($hMan -eq '3ad05369b33171a1b5283f387cf1ea6ec42333e8c84e7d24498a55c57aa46886'))
Add-Line '--- processus ---'
$p1 = @(Get-Process TheLongDrive -ErrorAction SilentlyContinue)
Add-Line ('TheLongDrive: ' + $p1.Count)
$gd = @(Get-Process godot,Godot_v4* -ErrorAction SilentlyContinue)
Add-Line ('godot processes: ' + $gd.Count)
$allPs = @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe' OR Name='pwsh.exe'" -ErrorAction SilentlyContinue)
$runners = @($allPs | Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -and ($_.CommandLine -match 'run_test_v134|install_v134|setup_test_v134|backup_v134') })
Add-Line ('powershell/pwsh runner processes restants (run_test_v134/install/setup/backup): ' + $runners.Count + ' ' + (($runners | ForEach-Object { $_.ProcessId }) -join ','))
$otherPs = @($allPs | Where-Object { $_.ProcessId -ne $PID -and $_.Name -match 'powershell|pwsh' })
Add-Line ('autres processus powershell/pwsh (hors ce script): ' + (($otherPs | ForEach-Object { $_.ProcessId.ToString() + ':' + $_.Name }) -join ', '))
Add-Line '--- fichiers %APPDATA%\TLD racine reecrits par le run headless et NON restaures (hors perimetre de restauration) ---'
foreach ($n in @('loading_log.txt','perf_log.txt','jerk_log.txt','shaders_baked.txt')) {
  $p = Join-Path $tld $n
  if (Test-Path $p) { Add-Line ('{0}: {1} o mtime {2} sha {3}' -f $n, (Get-Item $p).Length, (Get-Item $p).LastWriteTime.ToString('o'), (Get-FileHash $p -Algorithm SHA256).Hash) }
}
[System.IO.File]::WriteAllLines($out, [string[]]$o, (New-Object System.Text.UTF8Encoding($false)))