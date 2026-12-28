param([switch]$Force)
$ErrorActionPreference = 'Stop'
$tld = Join-Path $env:APPDATA 'TLD'
$bk = 'E:\godot\work\attach_ev\backup_repro'
$out = 'E:\godot\work\attach_ev\test_out_repro\verification_nettoyage.txt'
New-Item -ItemType Directory -Force -Path (Split-Path $out) | Out-Null
$log = New-Object System.Collections.Generic.List[string]
function W($s) { $log.Add([string]$s); Write-Output $s }

W ("=== verification nettoyage repro - " + (Get-Date -Format o) + " ===")

$procs = @(Get-Process TheLongDrive -ErrorAction SilentlyContinue)
if ($procs.Count -gt 0) {
  W ("ATTENTION: processus TheLongDrive presents: " + (($procs | ForEach-Object { "$($_.Id) depuis $($_.StartTime.ToString('o')) titre='$($_.MainWindowTitle)'" }) -join ', '))
  if ($Force) {
    $procs | ForEach-Object { Stop-Process -Id $_.Id -Force }
    Start-Sleep -Seconds 2
    W "processus arretes (-Force)"
  } else {
    W "RESTAURATION ANNULEE: fermer le jeu puis relancer ce script (ou -Force)."
    $log | Set-Content -Encoding UTF8 $out
    exit 3
  }
}

$saves = Join-Path $tld 'saves'
Get-ChildItem -Force $saves | Remove-Item -Recurse -Force
Copy-Item -Recurse -Force (Join-Path $bk 'saves\*') $saves
Copy-Item -Force (Join-Path $bk 'settings.cfg') (Join-Path $tld 'settings.cfg')
Copy-Item -Force (Join-Path $bk 'override.cfg') (Join-Path $tld 'override.cfg')
$testmod = Join-Path $tld 'mods\attach_ev_repro'
if (Test-Path $testmod) { Remove-Item -Recurse -Force $testmod }
$scen = Join-Path $tld 'attach_ev_repro_scenario.txt'
if (Test-Path $scen) { Remove-Item -Force $scen }
# artefacts externes apparus pendant le test (autre loader installe par TLDWorkshop le 28/12 18:23:58 / run deraille 18:24) : absents du backup, deplaces hors de TLD
$ext = Join-Path $bk 'external_tldworkshop_created'
if (-not (Test-Path $ext)) { New-Item -ItemType Directory -Force -Path $ext | Out-Null }
foreach ($nm in @('modloader', 'mod_user_profiles.json', 'mod_loader_cache.json')) {
  $src = Join-Path $tld $nm
  if (Test-Path $src) {
    $dst = Join-Path $ext $nm
    if (Test-Path $dst) { Remove-Item -Recurse -Force $dst }
    Move-Item -Force $src $dst
    W ("deplace hors de TLD: {0} -> {1}" -f $src, $dst)
  }
}
$logsDir = Join-Path $tld 'logs'
if (Test-Path $logsDir) { Get-ChildItem -Force $logsDir | Remove-Item -Recurse -Force } else { New-Item -ItemType Directory -Force -Path $logsDir | Out-Null }
Copy-Item -Force (Join-Path $bk 'logs\*') $logsDir

W ""
W "--- saves: comparaison au backup_repro ---"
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
  if ($expected.ContainsKey($rel) -and $expected[$rel][0] -eq $h -and $expected[$rel][1] -eq $f.Length) { $ok++ } else { $bad += $rel }
}
$missing = @($expected.Keys | Where-Object { -not (Test-Path -LiteralPath (Join-Path $saves $_)) })
W ("saves count={0} attendu={1} identiques_SHA256={2} ecarts={3} manquants={4} {5}" -f $cur.Count, $expected.Count, $ok, $bad.Count, $missing.Count, (($bad + $missing) -join ','))

W ""
W "--- settings.cfg ---"
$hs = (Get-FileHash -Algorithm SHA256 (Join-Path $tld 'settings.cfg')).Hash.ToLower()
$hsb = (Get-FileHash -Algorithm SHA256 (Join-Path $bk 'settings.cfg')).Hash.ToLower()
$scTxt = Get-Content -Raw (Join-Path $tld 'settings.cfg')
W ("settings.cfg sha256={0} backup={1} identique={2} taille={3} contient_[game]={4} contient_skip_main_menu={5}" -f $hs, $hsb, ($hs -eq $hsb), (Get-Item (Join-Path $tld 'settings.cfg')).Length, ($scTxt -match '\[game\]'), ($scTxt -match 'skip_main_menu'))

W ""
W "--- override.cfg ---"
$ho = (Get-FileHash -Algorithm SHA256 (Join-Path $tld 'override.cfg')).Hash.ToLower()
$hob = (Get-FileHash -Algorithm SHA256 (Join-Path $bk 'override.cfg')).Hash.ToLower()
W ("override.cfg sha256={0} backup={1} identique={2} taille={3}" -f $ho, $hob, ($ho -eq $hob), (Get-Item (Join-Path $tld 'override.cfg')).Length)

W ""
W "--- mods ---"
$mods = Join-Path $tld 'mods'
W ("entrees dans mods: " + ((Get-ChildItem -Force $mods | ForEach-Object { $_.Name }) -join ', '))
W ("attach_ev_repro present: " + (Test-Path (Join-Path $mods 'attach_ev_repro')))
W ("attach_ev_repro_scenario.txt present dans TLD: " + (Test-Path (Join-Path $tld 'attach_ev_repro_scenario.txt')))
$expH = @{}
foreach ($line in Get-Content (Join-Path $bk 'manifest_mods.sha256')) {
  if ($line -match '^([0-9a-f]{64})\s+(\d+)\s+(.+)$') { $expH[$Matches[3]] = @($Matches[1], [int]$Matches[2]) }
}
$hashOk = $true
$modsRoot = (Resolve-Path -LiteralPath $mods).Path.TrimEnd('\')
$modFiles = @(Get-ChildItem -Force -Recurse -File $mods | Sort-Object FullName)
foreach ($f in $modFiles) {
  $h = (Get-FileHash -Algorithm SHA256 $f.FullName).Hash.ToLower()
  $rel = $f.FullName.Substring($modsRoot.Length + 1)
  $e = $expH[$rel]
  $same = ($e -ne $null -and $e[0] -eq $h -and $e[1] -eq $f.Length)
  if (-not $same) { $hashOk = $false }
  W ("{0}  {1}  attendu={2} identique={3}" -f $h, $rel, $(if ($e) { $e[0] } else { $null }), $same)
}
$missingMods = @($expH.Keys | Where-Object { -not (Test-Path -LiteralPath (Join-Path $mods $_)) })
W ("mods: hashes inchanges={0} fichiers_presents={1} attendus={2} manquants={3}" -f ($hashOk -and $missingMods.Count -eq 0), $modFiles.Count, $expH.Count, $missingMods.Count)

W ""
W "--- logs restaures depuis backup_repro\logs ---"
$lin = @(Get-ChildItem -Force $logsDir | Sort-Object Name)
$expL = @{}
foreach ($line in Get-Content (Join-Path $bk 'manifest_logs.sha256')) {
  if ($line -match '^([0-9a-f]{64})\s+(\d+)\s+(.+)$') { $expL[$Matches[3]] = @($Matches[1], [int]$Matches[2]) }
}
$logsOk = 0
foreach ($f in $lin) {
  $h = (Get-FileHash -Algorithm SHA256 $f.FullName).Hash.ToLower()
  $e = $expL[$f.Name]
  $same = ($e -ne $null -and $e[0] -eq $h -and $e[1] -eq $f.Length)
  if ($same) { $logsOk++ }
  W ("{0}  {1}  {2}  identique_backup={3}" -f $h, $f.Length, $f.Name, $same)
}
W ("logs: fichiers={0} identiques_au_backup={1} attendus={2}" -f $lin.Count, $logsOk, $expL.Count)

W ""
W "--- fichiers repro residuels a la racine TLD ---"
W ("fichiers TLD correspondant a attach_ev_repro* : " + ((Get-ChildItem -Force $tld -Filter 'attach_ev_repro*' -ErrorAction SilentlyContinue | ForEach-Object Name) -join ','))

W ""
W "--- processus ---"
$p2 = @(Get-Process TheLongDrive -ErrorAction SilentlyContinue)
W ("processus TheLongDrive restants: {0} {1}" -f $p2.Count, (($p2 | ForEach-Object { $_.Id }) -join ','))

$log | Set-Content -Encoding UTF8 $out
