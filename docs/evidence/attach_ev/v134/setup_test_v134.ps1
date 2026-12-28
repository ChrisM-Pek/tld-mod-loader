$ErrorActionPreference = 'Stop'
$out = 'E:\godot\work\attach_ev\v134\setup_out.txt'
$o = @()
function Say($s) { $script:o += $s; Write-Output $s }
Say ('SETUP TEST v1.3.4 - ' + (Get-Date -Format o))
$tld = Join-Path $env:APPDATA 'TLD'
$deadline = (Get-Date).AddSeconds(90)
while ((Get-Date) -lt $deadline) {
  $fp = @(Get-Process TheLongDrive -ErrorAction SilentlyContinue)
  if ($fp.Count -eq 0) { break }
  Say ('waiting foreign TheLongDrive: ' + (($fp | ForEach-Object { $_.Id }) -join ','))
  Start-Sleep -Seconds 5
}
$foreign = @(Get-Process TheLongDrive -ErrorAction SilentlyContinue)
if ($foreign.Count -gt 0) { Say ('ABORT: foreign process after 90s wait: ' + (($foreign | ForEach-Object { $_.Id }) -join ',')); [System.IO.File]::WriteAllLines($out, [string[]]$o, (New-Object System.Text.UTF8Encoding($false))); exit 4 }
Say 'TheLongDrive processes before setup: 0'
$tm = "$tld\mods\attach_ev_test134"
if (Test-Path $tm) { Remove-Item -Recurse -Force $tm }
New-Item -ItemType Directory -Force -Path $tm | Out-Null
Copy-Item -Force 'E:\godot\work\attach_ev\v134\attach_ev_test134\mod.json' "$tm\mod.json"
Copy-Item -Force 'E:\godot\work\attach_ev\v134\attach_ev_test134\main.gd' "$tm\main.gd"
Get-ChildItem $tm -Force | ForEach-Object { Say ("TESTMOD {0} {1} {2}" -f $_.Name, $_.Length, (Get-FileHash $_.FullName -Algorithm SHA256).Hash) }
$sf = "$tld\settings.cfg"
$before = [System.IO.File]::ReadAllBytes($sf)
$hsBefore = (Get-FileHash $sf -Algorithm SHA256).Hash
$txt = [System.Text.Encoding]::UTF8.GetString($before)
if ($txt -match '(?m)^\s*\[game\]') { Say 'ABORT: settings.cfg contient deja [game]'; [System.IO.File]::WriteAllLines($out, [string[]]$o, (New-Object System.Text.UTF8Encoding($false))); exit 5 }
$LF = [string][char]10
$append = "[game]" + $LF + $LF + "skip_main_menu=true" + $LF
$after = $before + [System.Text.Encoding]::UTF8.GetBytes($append)
[System.IO.File]::WriteAllBytes($sf, $after)
$b2 = [System.IO.File]::ReadAllBytes($sf)
$same = $true
for ($i = 0; $i -lt $before.Length; $i++) { if ($before[$i] -ne $b2[$i]) { $same = $false; break } }
Say ("settings before: {0} bytes sha {1}" -f $before.Length, $hsBefore)
Say ("settings after: {0} bytes sha {1} ; prefix identical={2} ; CR count={3} ; LF count={4} ; last byte={5}" -f $b2.Length, (Get-FileHash $sf -Algorithm SHA256).Hash, $same, (@($b2 | Where-Object { $_ -eq 13 }).Count), (@($b2 | Where-Object { $_ -eq 10 }).Count), $b2[-1])
$appendedText = [System.Text.Encoding]::UTF8.GetString($b2[$before.Length..($b2.Length-1)])
Say ("appended (" + ($b2.Length - $before.Length) + " bytes): " + ($appendedText -replace $LF, '<LF>'))
$tail = [System.Text.Encoding]::UTF8.GetString($b2[($before.Length-6)..($b2.Length-1)])
Say ("tail after append: " + ($tail -replace $LF, '<LF>'))
$tf = "$tld\logs\attach_ev_test134.txt"
if (Test-Path $tf) { Remove-Item -Force $tf; Say 'old test log removed' } else { Say 'no pre-existing test log' }
Get-ChildItem "$tld\mods" -Force | ForEach-Object { Say ("MODS: " + $_.Name) }
[System.IO.File]::WriteAllLines($out, [string[]]$o, (New-Object System.Text.UTF8Encoding($false)))