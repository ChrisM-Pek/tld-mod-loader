$ErrorActionPreference = 'Stop'
$tld = Join-Path $env:APPDATA 'TLD'
$bk = 'E:\godot\work\attach_ev\backup_v12'
$out = 'E:\godot\work\attach_ev\test_out_v12\verification_nettoyage.txt'
$log = New-Object System.Collections.Generic.List[string]
function W($s) { $log.Add([string]$s); Write-Output $s }

W ("=== verification nettoyage v1.2.0 - " + (Get-Date -Format o) + " ===")

# 0. processes
$procs = @(Get-Process TheLongDrive -ErrorAction SilentlyContinue)
if ($procs.Count -gt 0) {
  W ("ATTENTION: processus TheLongDrive presents: " + (($procs | ForEach-Object { $_.Id }) -join ','))
  $procs | ForEach-Object { Stop-Process -Id $_.Id -Force }
  Start-Sleep -Seconds 2
}

# 1. restore saves
$saves = Join-Path $tld 'saves'
Get-ChildItem -Force $saves | Remove-Item -Recurse -Force
Copy-Item -Recurse -Force (Join-Path $bk 'saves\*') $saves
# 2. restore settings.cfg + override.cfg
Copy-Item -Force (Join-Path $bk 'settings.cfg') (Join-Path $tld 'settings.cfg')
Copy-Item -Force (Join-Path $bk 'override.cfg') (Join-Path $tld 'override.cfg')
# 3. remove test mod
$testmod = Join-Path $tld 'mods\attach_ev_test'
if (Test-Path $testmod) { Remove-Item -Recurse -Force $testmod }
# 4. remove test log files (logs dir was empty at backup time; all files there now come from the test runs 17:21-17:26)
$logsDir = Join-Path $tld 'logs'
foreach ($n in @('attach_ev_test.txt','attach_ev_inventory_v12.txt','godot.log','mod_loader.log')) {
  $f = Join-Path $logsDir $n
  if (Test-Path $f) { Remove-Item -Force $f }
}
Get-ChildItem -Force $logsDir -Filter 'godot2026-12-28T17.*.log' -ErrorAction SilentlyContinue | Remove-Item -Force
Get-ChildItem -Force $logsDir -Filter 'godot2026-12-28T16.*.log' -ErrorAction SilentlyContinue | Remove-Item -Force

W ""
W "--- saves: comparaison au backup_v12 ---"
$expected = @{}
foreach ($line in Get-Content (Join-Path $bk 'manifest_saves.sha256')) {
  if ($line -match '^([0-9a-f]{64})\s+(\d+)\s+(.+)$') { $expected[$Matches[3]] = @($Matches[1], [int]$Matches[2]) }
}
$cur = @(Get-ChildItem -Force -Recurse -File $saves | Sort-Object FullName)
$savesRoot = (Resolve-Path -LiteralPath $saves).Path.TrimEnd('\')
$ok = 0; $bad = @()
foreach ($f in $cur) {
  $rel = $f.FullName.Substring($savesRoot.Length + 1)
  $h = (Get-FileHash -Algorithm SHA256 $f.FullName).Hash.ToLower()
  if ($expected.ContainsKey($rel) -and $expected[$rel][0] -eq $h -and $expected[$rel][1] -eq $f.Length) { $ok++ }
  else { $bad += $rel }
}
W ("saves count={0} attendu={1} identiques_SHA256={2} ecarts={3} {4}" -f $cur.Count, $expected.Count, $ok, $bad.Count, ($bad -join ','))
foreach ($f in $cur) {
  $rel = $f.FullName.Substring($savesRoot.Length + 1)
  W ("{0}  {1}  {2}" -f (Get-FileHash -Algorithm SHA256 $f.FullName).Hash.ToLower(), $f.Length, $rel)
}

W ""
W "--- settings.cfg ---"
$hs = (Get-FileHash -Algorithm SHA256 (Join-Path $tld 'settings.cfg')).Hash.ToLower()
$hsb = (Get-FileHash -Algorithm SHA256 (Join-Path $bk 'settings.cfg')).Hash.ToLower()
$scTxt = Get-Content -Raw (Join-Path $tld 'settings.cfg')
W ("settings.cfg sha256={0} backup={1} identique={2} taille={3} contient_[game]={4} contient_skip_main_menu={5} contient_world_seed_318120={6} contient_last_start_cars={7}" -f $hs, $hsb, ($hs -eq $hsb), (Get-Item (Join-Path $tld 'settings.cfg')).Length, ($scTxt -match '\[game\]'), ($scTxt -match 'skip_main_menu'), ($scTxt -match 'world_seed=318120'), ($scTxt -match 'last_start_cars=\["bus02_full", "car03_full"\]'))
W "contenu settings.cfg restaure:"
W $scTxt

W ""
W "--- override.cfg ---"
$ho = (Get-FileHash -Algorithm SHA256 (Join-Path $tld 'override.cfg')).Hash.ToLower()
$hob = (Get-FileHash -Algorithm SHA256 (Join-Path $bk 'override.cfg')).Hash.ToLower()
W ("override.cfg sha256={0} backup={1} identique={2} taille={3}" -f $ho, $hob, ($ho -eq $hob), (Get-Item (Join-Path $tld 'override.cfg')).Length)

W ""
W "--- mods ---"
$mods = Join-Path $tld 'mods'
W ("sous-dossiers mods: " + ((Get-ChildItem -Force $mods -Directory | ForEach-Object { $_.Name }) -join ', '))
W ("attach_ev_test present: " + (Test-Path (Join-Path $mods 'attach_ev_test')))
Get-ChildItem -Force -Recurse $mods | ForEach-Object { W ("{0} {1} {2}" -f $_.Mode, $_.Length, $_.FullName) }
W "hashes (vs manifest_mod_attach_everything.sha256):"
$expH = @{}
foreach ($line in Get-Content (Join-Path $bk 'manifest_mod_attach_everything.sha256')) {
  if ($line -match '^([0-9a-f]{64})\s+(\d+)\s+(.+)$') { $expH[$Matches[3]] = @($Matches[1], [int]$Matches[2]) }
}
$hashOk = $true
$attRoot = (Resolve-Path -LiteralPath (Join-Path $mods 'attach_everything')).Path.TrimEnd('\')
foreach ($f in Get-ChildItem -Force -Recurse -File $mods | Sort-Object FullName) {
  $h = (Get-FileHash -Algorithm SHA256 $f.FullName).Hash.ToLower()
  $rel = $f.FullName.Substring($attRoot.Length + 1)
  $e = $expH[$rel]
  $same = ($e -ne $null -and $e[0] -eq $h -and $e[1] -eq $f.Length)
  if (-not $same) { $hashOk = $false }
  W ("{0}  {1}  attendu={2} identique={3}" -f $h, $rel, $(if ($e) { $e[0] } else { $null }), $same)
}
W ("mods/attach_everything: tous les hashes inchanges={0} (fichiers presents={1}, attendus={2})" -f $hashOk, (@(Get-ChildItem -Force -Recurse -File (Join-Path $mods 'attach_everything')).Count), $expH.Count)

W ""
W "--- logs ---"
$lin = @(Get-ChildItem -Force $logsDir)
W ("fichiers dans logs: {0}" -f (($lin | ForEach-Object { $_.Name }) -join ', '))

W ""
W "--- processus ---"
$p2 = @(Get-Process TheLongDrive -ErrorAction SilentlyContinue)
W ("processus TheLongDrive restants: {0}" -f $p2.Count)

W ""
W "--- racine TLD ---"
Get-ChildItem -Force $tld | ForEach-Object { W ("{0} {1} {2} {3:o}" -f $_.Mode, $_.Length, $_.Name, $_.LastWriteTime) }

$log | Set-Content -Encoding UTF8 $out
