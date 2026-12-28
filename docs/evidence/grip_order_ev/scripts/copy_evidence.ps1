
$ErrorActionPreference = 'Stop'
$work = 'E:\godot\work\grip_order_ev'
$out = Join-Path $work 'out'
$ev = 'E:\godot\tld-mod-loader\docs\evidence\grip_order_ev'
$tldLogs = Join-Path $env:APPDATA 'TLD\logs'

# Copie du log 0.2.0 (run fenetre du harnais rocket_uzi_ev, 23:10:32) montrant la meme erreur tld_fluids hors 0.2.1
$baseSrc = Join-Path $tldLogs 'godot2026-12-28T23.11.06.log'
if (Test-Path -LiteralPath $baseSrc) { Copy-Item -Force -LiteralPath $baseSrc -Destination (Join-Path $out 'baseline_0.2.0_windowed_rocket_uzi_ev_godot.log') }

if (Test-Path -LiteralPath $ev) { Remove-Item -Recurse -Force -LiteralPath $ev }
New-Item -ItemType Directory -Force -Path $ev | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $ev 'test_mod') | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $ev 'scripts') | Out-Null

foreach ($f in @('grip_order_test.txt','mod_loader.log','godot.log','stdout.txt','stderr.txt','run1_grip_order_test.txt','run1_mod_loader.log','run1_godot.log','run1_stdout.txt','run1_stderr.txt','baseline_0.2.0_windowed_rocket_uzi_ev_godot.log')) {
  $src = Join-Path $out $f
  if (Test-Path -LiteralPath $src) { Copy-Item -Force -LiteralPath $src -Destination (Join-Path $ev $f) } else { Write-Output ("absent dans out: " + $f) }
}
Copy-Item -Force -LiteralPath (Join-Path $work 'state_before.txt') -Destination (Join-Path $ev 'state_before.txt')
Copy-Item -Force -LiteralPath (Join-Path $out 'final_hashes.txt') -Destination (Join-Path $ev 'final_hashes.txt')
Copy-Item -Force -LiteralPath (Join-Path $out 'state_after.txt') -Destination (Join-Path $ev 'state_after.txt')
Copy-Item -Force -LiteralPath (Join-Path $work 'test_mod\mod.json') -Destination (Join-Path $ev 'test_mod\mod.json')
Copy-Item -Force -LiteralPath (Join-Path $work 'test_mod\main.gd') -Destination (Join-Path $ev 'test_mod\main.gd')
foreach ($s in @('backup.ps1','install.ps1','run.ps1','restore.ps1','syntax_check.ps1')) {
  Copy-Item -Force -LiteralPath (Join-Path $work ('scripts\' + $s)) -Destination (Join-Path $ev ('scripts\' + $s))
}
Write-Output '--- evidence files ---'
Get-ChildItem -LiteralPath $ev -Recurse -File | Sort-Object FullName | ForEach-Object { "{0,8}  {1}" -f $_.Length, $_.FullName.Substring($ev.Length + 1) }
