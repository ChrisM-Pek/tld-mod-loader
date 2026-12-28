param([switch]$Force)
$ErrorActionPreference = 'Stop'
$tld = Join-Path $env:APPDATA 'TLD'
$bk = 'E:\godot\work\attach_ev\backup_v13'
$out = 'E:\godot\work\attach_ev\test_out_v13\verification_nettoyage.txt'
$log = New-Object System.Collections.Generic.List[string]
function W($s) { $log.Add([string]$s); Write-Output $s }

W ("=== verification nettoyage v1.3.0 - " + (Get-Date -Format o) + " ===")

# 0. processes : ne jamais tuer le jeu de l'utilisateur ; on attend qu'il soit ferme (sauf -Force)
$procs = @(Get-Process TheLongDrive -ErrorAction SilentlyContinue)
if ($procs.Count -gt 0) {
  W ("ATTENTION: processus TheLongDrive presents: " + (($procs | ForEach-Object { "$($_.Id) depuis $($_.StartTime.ToString('o'))" }) -join ', '))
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
# 4. restore logs dir exactly as backed up (removes all test logs/archives, restores the 4 pre-test files)
$logsDir = Join-Path $tld 'logs'
if (Test-Path $logsDir) {
  Get-ChildItem -Force $logsDir | Remove-Item -Recurse -Force
} else {
  New-Item -ItemType Directory -Force -Path $logsDir | Out-Null
}
Copy-Item -Force (Join-Path $bk 'logs\*') $logsDir

W ""
W "--- saves: comparaison au backup_v13 ---"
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
$missing = @($expected.Keys | Where-Object { -not (Test-Path -LiteralPath (Join-Path $saves $_)) })
W ("saves count={0} attendu={1} identiques_SHA256={2} ecarts={3} manquants={4} {5}" -f $cur.Count, $expected.Count, $ok, $bad.Count, $missing.Count, (($bad + $missing) -join ','))
foreach ($f in $cur) {
  $rel = $f.FullName.Substring($savesRoot.Length + 1)
  W ("{0}  {1}  {2}" -f (Get-FileHash -Algorithm SHA256 $f.FullName).Hash.ToLower(), $f.Length, $rel)
}

W ""
W "--- settings.cfg ---"
$hs = (Get-FileHash -Algorithm SHA256 (Join-Path $tld 'settings.cfg')).Hash.ToLower()
$hsb = (Get-FileHash -Algorithm SHA256 (Join-Path $bk 'settings.cfg')).Hash.ToLower()
$scTxt = Get-Content -Raw (Join-Path $tld 'settings.cfg')
W ("settings.cfg sha256={0} backup={1} identique={2} taille={3} contient_[game]={4} contient_skip_main_menu={5} contient_world_seed_436125={6}" -f $hs, $hsb, ($hs -eq $hsb), (Get-Item (Join-Path $tld 'settings.cfg')).Length, ($scTxt -match '\[game\]'), ($scTxt -match 'skip_main_menu'), ($scTxt -match 'world_seed=436125'))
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
W ("entrees dans mods: " + ((Get-ChildItem -Force $mods | ForEach-Object { $_.Name }) -join ', '))
W ("attach_ev_test present: " + (Test-Path (Join-Path $mods 'attach_ev_test')))
Get-ChildItem -Force -Recurse $mods | ForEach-Object { W ("{0} {1} {2}" -f $_.Mode, $_.Length, $_.FullName) }
W "hashes (vs manifest_mods.sha256, chemins relatifs a mods):"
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
$attExpected = @($expH.Keys | Where-Object { $_ -like 'attach_everything\*' })
$attMissing = @($missingMods | Where-Object { $_ -like 'attach_everything\*' })
W ("mods/attach_everything: hashes inchanges={0} (fichiers presents={1}, attendus={2}, manquants={3})" -f ($hashOk -and $attMissing.Count -eq 0), (@($modFiles | Where-Object { $_.FullName.Substring($modsRoot.Length + 1) -like 'attach_everything\*' })).Count, $attExpected.Count, $attMissing.Count)
$otherMissing = @($missingMods | Where-Object { $_ -notlike 'attach_everything\*' })
W ("mods: autres entrees du backup absentes apres test: {0} [hors test : attach_everything.zip (65804 o, 14b27662...) etait present au backup 18:01:01 ; supprime par l'utilisateur a 18:02 (corbeille, origine C:\Users\Chris\AppData\Roaming\TLD\mods) ; aucune commande du test n'y a touche]" -f ($otherMissing -join ', '))

W ""
W "--- logs (restaures depuis backup_v13\logs) ---"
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
W "--- processus ---"
$p2 = @(Get-Process TheLongDrive -ErrorAction SilentlyContinue)
W ("processus TheLongDrive restants: {0} {1}" -f $p2.Count, (($p2 | ForEach-Object { $_.Id }) -join ','))

W ""
W "--- racine TLD ---"
Get-ChildItem -Force $tld | ForEach-Object { W ("{0} {1} {2} {3:o}" -f $_.Mode, $_.Length, $_.Name, $_.LastWriteTime) }

$log | Set-Content -Encoding UTF8 $out
