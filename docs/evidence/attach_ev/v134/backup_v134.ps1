$ErrorActionPreference = 'Stop'
$tld = Join-Path $env:APPDATA 'TLD'
$bk = 'E:\godot\work\attach_ev\backup_v134'
$logOut = 'E:\godot\work\attach_ev\v134\backup_out.txt'
function Say($s) { Write-Output $s; Add-Content -Path $logOut -Value $s -Encoding UTF8 }
if (Test-Path $logOut) { Remove-Item -Force $logOut }
Say ('BACKUP v1.3.4 - ' + (Get-Date -Format o))
$deadline = (Get-Date).AddSeconds(90)
while ((Get-Date) -lt $deadline) {
  $fp = @(Get-Process TheLongDrive -ErrorAction SilentlyContinue)
  if ($fp.Count -eq 0) { break }
  Say ('waiting foreign TheLongDrive: ' + (($fp | ForEach-Object { $_.Id }) -join ','))
  Start-Sleep -Seconds 5
}
$foreign = @(Get-Process TheLongDrive -ErrorAction SilentlyContinue)
if ($foreign.Count -gt 0) { Say ('ABORT: foreign process after 90s wait: ' + (($foreign | ForEach-Object { $_.Id }) -join ',')); exit 4 }
Say 'TheLongDrive processes before backup: 0'
if (Test-Path $bk) { Say 'NOTE: backup dir already exists (will be reused)' } else { New-Item -ItemType Directory -Force -Path $bk | Out-Null }
foreach ($d in @('saves','logs','installed_before','mod_loader_before')) { New-Item -ItemType Directory -Force -Path (Join-Path $bk $d) | Out-Null }
Copy-Item -Path "$tld\saves\*" -Destination "$bk\saves" -Recurse -Force
Copy-Item -Force "$tld\settings.cfg" "$bk\settings.cfg"
Copy-Item -Force "$tld\settings.cfg" "$bk\settings.cfg.bak"
Copy-Item -Force "$tld\override.cfg" "$bk\override.cfg"
Copy-Item -Force "$tld\mod_loader\mod_loader.gd" "$bk\mod_loader_before\mod_loader.gd"
Copy-Item -Path "$tld\logs\*" -Destination "$bk\logs" -Recurse -Force
Copy-Item -Path "$tld\mods\attach_everything\*" -Destination "$bk\installed_before" -Recurse -Force
$mf = @()
$mf += '# manifest backup_v134 (source -> backup), SHA-256  size  relpath  match'
$mf += '## SAVES (source %APPDATA%\TLD\saves)'
Get-ChildItem "$tld\saves" -Recurse -File -Force | Sort-Object FullName | ForEach-Object {
  $rel = $_.FullName.Substring("$tld\saves\".Length)
  $hSrc = (Get-FileHash $_.FullName -Algorithm SHA256).Hash
  $dst = Join-Path "$bk\saves" $rel
  $hDst = if (Test-Path $dst) { (Get-FileHash $dst -Algorithm SHA256).Hash } else { 'MISSING' }
  $mf += ("{0}  {1}  {2}  match={3}" -f $hSrc, $_.Length, $rel, ($hSrc -eq $hDst))
}
$mf += '## LOGS BEFORE (source %APPDATA%\TLD\logs)'
Get-ChildItem "$tld\logs" -Recurse -File -Force | Sort-Object FullName | ForEach-Object {
  $rel = $_.FullName.Substring("$tld\logs\".Length)
  $hSrc = (Get-FileHash $_.FullName -Algorithm SHA256).Hash
  $dst = Join-Path "$bk\logs" $rel
  $hDst = if (Test-Path $dst) { (Get-FileHash $dst -Algorithm SHA256).Hash } else { 'MISSING' }
  $mf += ("{0}  {1}  {2}  match={3}" -f $hSrc, $_.Length, $rel, ($hSrc -eq $hDst))
}
$mf += '## INSTALLED MOD BEFORE (source %APPDATA%\TLD\mods\attach_everything, v1.3.3)'
Get-ChildItem "$tld\mods\attach_everything" -Recurse -File -Force | Sort-Object FullName | ForEach-Object {
  $rel = $_.FullName.Substring("$tld\mods\attach_everything\".Length)
  $hSrc = (Get-FileHash $_.FullName -Algorithm SHA256).Hash
  $dst = Join-Path "$bk\installed_before" $rel
  $hDst = if (Test-Path $dst) { (Get-FileHash $dst -Algorithm SHA256).Hash } else { 'MISSING' }
  $mf += ("{0}  {1}  {2}  match={3}" -f $hSrc, $_.Length, $rel, ($hSrc -eq $hDst))
}
$mf += '## OTHER BACKED UP FILES'
foreach ($pair in @(@("$tld\settings.cfg","$bk\settings.cfg"), @("$tld\override.cfg","$bk\override.cfg"), @("$tld\mod_loader\mod_loader.gd","$bk\mod_loader_before\mod_loader.gd"))) {
  $hSrc = (Get-FileHash $pair[0] -Algorithm SHA256).Hash
  $hDst = (Get-FileHash $pair[1] -Algorithm SHA256).Hash
  $mf += ("{0}  {1}  {2}  match={3}" -f $hSrc, (Get-Item $pair[0]).Length, $pair[1].Substring($bk.Length+1), ($hSrc -eq $hDst))
}
Set-Content -Path "$bk\manifest_backup_v134_sha256.txt" -Value $mf -Encoding UTF8
$sb = @()
$sb += ('state_before v1.3.4 install - ' + (Get-Date -Format o))
$sb += '--- Processes (TheLongDrive|godot|powershell|pwsh) ---'
$pl = @(Get-Process | Where-Object { $_.ProcessName -match 'TheLongDrive|godot|powershell|pwsh' } | Select-Object Id,ProcessName,StartTime)
$sb += ($pl | Format-Table -AutoSize | Out-String).TrimEnd()
$sb += ('TheLongDrive count: ' + @(Get-Process TheLongDrive -ErrorAction SilentlyContinue).Count)
$sb += '--- %APPDATA%\TLD top level ---'
$sb += (Get-ChildItem $tld -Force | Select-Object Name,Length,LastWriteTime | Format-Table -AutoSize | Out-String).TrimEnd()
$sb += '--- %APPDATA%\TLD\mods ---'
$sb += (Get-ChildItem "$tld\mods" -Recurse -Force | ForEach-Object { "{0} | {1} | {2}" -f $_.FullName, $(if ($_.PSIsContainer) { '<dir>' } else { $_.Length }), $_.LastWriteTime }) -join [Environment]::NewLine
$sb += '--- %APPDATA%\TLD\logs ---'
$sb += (Get-ChildItem "$tld\logs" -Force | ForEach-Object { "{0} | {1} | {2}" -f $_.Name, $_.Length, $_.LastWriteTime }) -join [Environment]::NewLine
$sb += '--- counts ---'
$sb += ('saves files: ' + @(Get-ChildItem "$tld\saves" -Recurse -File -Force).Count)
$sb += ('logs files: ' + @(Get-ChildItem "$tld\logs" -Recurse -File -Force).Count)
$sb += ('mods attach_everything files: ' + @(Get-ChildItem "$tld\mods\attach_everything" -Recurse -File -Force).Count)
$sb += ('settings.cfg: {0} o sha256 {1}' -f (Get-Item "$tld\settings.cfg").Length, (Get-FileHash "$tld\settings.cfg" -Algorithm SHA256).Hash)
$sb += ('override.cfg: {0} o sha256 {1}' -f (Get-Item "$tld\override.cfg").Length, (Get-FileHash "$tld\override.cfg" -Algorithm SHA256).Hash)
$sb += ('mod_loader.gd: {0} o sha256 {1}' -f (Get-Item "$tld\mod_loader\mod_loader.gd").Length, (Get-FileHash "$tld\mod_loader\mod_loader.gd" -Algorithm SHA256).Hash)
$sb += '--- NOTE ---'
$sb += 'settings.cfg observe = 555 o sha256 B8C3FB2D679E58F6A62D6C499A567543A08303971AA675B3A6769A3CA850CC03 : sections [video] [audio] [net] [tld] [input] (menu_p_gone=true, drive_keys_copied=true), aucune section [game], LF, 37 LF, dernier octet 0A. Backup et restauration = copie exacte de cet etat.'
$sb += 'logs avant : godot.log (3430 o) et mod_loader.log (1006 o) = run 19:33:39 avec attach_everything v1.4.0 (etat laisse par la passe precedente) ; archives godot2026-12-28T*.log.'
Set-Content -Path "$bk\state_before.txt" -Value $sb -Encoding UTF8
Say ('BACKUP OK: saves=' + @(Get-ChildItem "$bk\saves" -Recurse -File -Force).Count + ' logs=' + @(Get-ChildItem "$bk\logs" -Recurse -File -Force).Count + ' installed_before=' + @(Get-ChildItem "$bk\installed_before" -Recurse -File -Force).Count)
Get-Content "$bk\manifest_backup_v134_sha256.txt" | Select-String -Pattern 'match=False|MISSING' | ForEach-Object { Say ('MISMATCH: ' + $_.Line) }
Get-Content "$bk\manifest_backup_v134_sha256.txt" | ForEach-Object { Say $_ }