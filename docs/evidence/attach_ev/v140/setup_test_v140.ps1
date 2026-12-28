$ErrorActionPreference = 'Stop'
$tld = Join-Path $env:APPDATA 'TLD'
$foreign = @(Get-Process TheLongDrive -ErrorAction SilentlyContinue)
if ($foreign.Count -gt 0) { Write-Output ("ABORT: foreign process " + (($foreign | ForEach-Object { $_.Id }) -join ',')); exit 4 }
# a. test mod files
$tm = "$tld\mods\attach_ev_test140"
if (Test-Path $tm) { Remove-Item -Recurse -Force $tm }
New-Item -ItemType Directory -Force -Path $tm | Out-Null
Copy-Item -Force 'E:\godot\work\attach_ev\v140\attach_ev_test140\mod.json' "$tm\mod.json"
Copy-Item -Force 'E:\godot\work\attach_ev\v140\attach_ev_test140\main.gd' "$tm\main.gd"
Get-ChildItem $tm -Force | ForEach-Object { "TESTMOD {0} {1} {2}" -f $_.Name, $_.Length, (Get-FileHash $_.FullName -Algorithm SHA256).Hash }
# b. settings.cfg append
$sf = "$tld\settings.cfg"
$before = [System.IO.File]::ReadAllBytes($sf)
$txt = [System.Text.Encoding]::UTF8.GetString($before)
if ($txt -match '(?m)^\s*\[game\]') { Write-Output 'ABORT: settings.cfg contient deja [game]'; exit 5 }
$LF = [string][char]10
$append = "[game]" + $LF + $LF + "skip_main_menu=true" + $LF
$after = $before + [System.Text.Encoding]::UTF8.GetBytes($append)
[System.IO.File]::WriteAllBytes($sf, $after)
$b2 = [System.IO.File]::ReadAllBytes($sf)
$same = $true
for ($i = 0; $i -lt $before.Length; $i++) { if ($before[$i] -ne $b2[$i]) { $same = $false; break } }
Write-Output ("settings before: {0} bytes sha {1}" -f $before.Length, (Get-FileHash "$sf" -Algorithm SHA256).Hash)
Write-Output ("settings after: {0} bytes ; prefix identical={1} ; CR count={2} ; LF count={3} ; last byte={4}" -f $b2.Length, $same, (($b2 | Where-Object { $_ -eq 13 }).Count), (($b2 | Where-Object { $_ -eq 10 }).Count), $b2[-1])
$tail = [System.Text.Encoding]::UTF8.GetString($b2[($before.Length-6)..($b2.Length-1)])
Write-Output ("tail after append: " + ($tail -replace $LF, '<LF>'))
# appended part verbatim
Write-Output ("appended (" + ($b2.Length - $before.Length) + " bytes): " + (([System.Text.Encoding]::UTF8.GetString($b2[$before.Length..($b2.Length-1)])) -replace $LF, '<LF>'))
# clean old test log if any
$tf = "$tld\logs\attach_ev_test140.txt"
if (Test-Path $tf) { Remove-Item -Force $tf }
Get-ChildItem "$tld\mods" -Force | ForEach-Object { "MODS: " + $_.Name }
