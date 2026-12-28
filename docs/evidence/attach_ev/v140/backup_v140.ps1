
$ErrorActionPreference = 'Stop'
$tld = Join-Path $env:APPDATA 'TLD'
$bk = 'E:\godot\work\attach_ev\backup_v140'
$NL = [Environment]::NewLine
$foreign = @(Get-Process TheLongDrive -ErrorAction SilentlyContinue)
if ($foreign.Count -gt 0) { Write-Output ("ABORT: foreign process " + (($foreign | ForEach-Object { $_.Id }) -join ',')); exit 4 }
New-Item -ItemType Directory -Force -Path $bk | Out-Null
foreach ($d in @('saves','logs\before','installed_before','mod_loader_before')) { New-Item -ItemType Directory -Force -Path (Join-Path $bk $d) | Out-Null }
Copy-Item -Path "$tld\saves\*" -Destination "$bk\saves" -Recurse -Force
Copy-Item -Force "$tld\settings.cfg" "$bk\settings.cfg"
Copy-Item -Force "$tld\override.cfg" "$bk\override.cfg"
Copy-Item -Force "$tld\mod_loader\mod_loader.gd" "$bk\mod_loader_before\mod_loader.gd"
Copy-Item -Path "$tld\logs\*" -Destination "$bk\logs\before" -Recurse -Force
Copy-Item -Path "$tld\mods\attach_everything\*" -Destination "$bk\installed_before" -Recurse -Force
$mf = @()
$mf += '# manifest backup_v140 (source -> backup), SHA-256  size  relpath  source'
$mf += '## SAVES (source %APPDATA%\TLD\saves)'
Get-ChildItem "$tld\saves" -Recurse -File -Force | Sort-Object FullName | ForEach-Object {
  $rel = $_.FullName.Substring("$tld\saves\".Length)
  $hSrc = (Get-FileHash $_.FullName -Algorithm SHA256).Hash
  $dst = Join-Path "$bk\saves" $rel
  $hDst = if (Test-Path $dst) { (Get-FileHash $dst -Algorithm SHA256).Hash } else { 'MISSING' }
  $mf += ("{0}  {1}  {2}  match={3}" -f $hSrc, $_.Length, $rel, ($hSrc -eq $hDst))
}
$mf += '## INSTALLED MOD BEFORE (source %APPDATA%\TLD\mods\attach_everything, v1.3.3 expected)'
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
$mf += '## LOGS BEFORE (%APPDATA%\TLD\logs)'
Get-ChildItem "$tld\logs" -Recurse -File -Force | Sort-Object FullName | ForEach-Object {
  $rel = $_.FullName.Substring("$tld\logs\".Length)
  $hSrc = (Get-FileHash $_.FullName -Algorithm SHA256).Hash
  $dst = Join-Path "$bk\logs\before" $rel
  $hDst = if (Test-Path $dst) { (Get-FileHash $dst -Algorithm SHA256).Hash } else { 'MISSING' }
  $mf += ("{0}  {1}  {2}  match={3}" -f $hSrc, $_.Length, $rel, ($hSrc -eq $hDst))
}
Set-Content -Path "$bk\manifest_backup_v140_sha256.txt" -Value $mf -Encoding UTF8
$sb = @()
$sb += ('state_before v1.4.0 install - ' + (Get-Date -Format o))
$sb += '--- Processes (TheLongDrive|godot|powershell|pwsh) ---'
$pl = @(Get-Process | Where-Object { $_.ProcessName -match 'TheLongDrive|godot|powershell|pwsh' } | Select-Object Id,ProcessName,StartTime)
$sb += ($pl | Format-Table -AutoSize | Out-String).TrimEnd()
$sb += ('TheLongDrive count: ' + @(Get-Process TheLongDrive -ErrorAction SilentlyContinue).Count)
$sb += '--- %APPDATA%\TLD top level ---'
$sb += (Get-ChildItem $tld -Force | Select-Object Name,Length,LastWriteTime | Format-Table -AutoSize | Out-String).TrimEnd()
$sb += '--- %APPDATA%\TLD\mods ---'
$sb += (Get-ChildItem "$tld\mods" -Recurse -Force | ForEach-Object { "{0} | {1} | {2}" -f $_.FullName, $(if ($_.PSIsContainer) { '<dir>' } else { $_.Length }), $_.LastWriteTime }) -join $NL
$sb += '--- %APPDATA%\TLD\logs ---'
$sb += (Get-ChildItem "$tld\logs" -Force | ForEach-Object { "{0} | {1} | {2}" -f $_.Name, $_.Length, $_.LastWriteTime }) -join $NL
$sb += '--- counts ---'
$sb += ('saves files: ' + @(Get-ChildItem "$tld\saves" -Recurse -File -Force).Count)
$sb += ('saves dirs: ' + @(Get-ChildItem "$tld\saves" -Recurse -Directory -Force).Count)
$sb += ('logs files: ' + @(Get-ChildItem "$tld\logs" -Recurse -File -Force).Count)
$sb += ('mods attach_everything files: ' + @(Get-ChildItem "$tld\mods\attach_everything" -Recurse -File -Force).Count)
$sb += ('settings.cfg: {0} o sha256 {1}' -f (Get-Item "$tld\settings.cfg").Length, (Get-FileHash "$tld\settings.cfg" -Algorithm SHA256).Hash)
$sb += ('override.cfg: {0} o sha256 {1}' -f (Get-Item "$tld\override.cfg").Length, (Get-FileHash "$tld\override.cfg" -Algorithm SHA256).Hash)
$sb += ('mod_loader.gd: {0} o sha256 {1}' -f (Get-Item "$tld\mod_loader\mod_loader.gd").Length, (Get-FileHash "$tld\mod_loader\mod_loader.gd" -Algorithm SHA256).Hash)
$sb += '--- NOTE ---'
$sb += 'settings.cfg observe = 555 o sha256 B8C3FB2D679E58F6A62D6C499A567543A08303971AA675B3A6769A3CA850CC03 (section [input] supplementaire vs etat decrit 514 o 874fd330...) ; aucune section [game]. Backup et restauration = copie exacte de cet etat.'
Set-Content -Path "$bk\state_before.txt" -Value $sb -Encoding UTF8
Write-Output ('BACKUP OK: saves=' + @(Get-ChildItem "$bk\saves" -Recurse -File -Force).Count + ' logs_before=' + @(Get-ChildItem "$bk\logs\before" -Recurse -File -Force).Count + ' installed_before=' + @(Get-ChildItem "$bk\installed_before" -Recurse -File -Force).Count)
Get-Content "$bk\manifest_backup_v140_sha256.txt" | Select-String -Pattern 'match=False|MISSING' | ForEach-Object { 'MISMATCH: ' + $_.Line }
Get-Content "$bk\manifest_backup_v140_sha256.txt" -Raw
