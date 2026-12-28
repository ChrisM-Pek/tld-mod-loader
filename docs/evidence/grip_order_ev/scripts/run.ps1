
param(
  [int]$TimeoutSec = 120
)
$ErrorActionPreference = 'Stop'
$tld = Join-Path $env:APPDATA 'TLD'
$logsDir = Join-Path $tld 'logs'
$outDir = 'E:\godot\work\grip_order_ev\out'
$exe = 'C:\Users\Chris\AppData\Local\Temp\opencode\tld_sandbox\TheLongDrive.exe'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null
if (-not (Test-Path -LiteralPath $exe)) { Write-Output ('ERREUR: executable introuvable: ' + $exe); exit 2 }

$waitFile = Join-Path $logsDir 'grip_order_test.txt'
if (Test-Path -LiteralPath $waitFile) { Remove-Item -Force -LiteralPath $waitFile }
foreach ($old in @(Get-ChildItem -LiteralPath $logsDir -Filter 'grip_order_*.png' -ErrorAction SilentlyContinue)) { Remove-Item -Force -LiteralPath $old.FullName }
foreach ($n in @('stdout.txt','stderr.txt','grip_order_test.txt','mod_loader.log','godot.log')) {
  $p = Join-Path $outDir $n
  if (Test-Path -LiteralPath $p) { Remove-Item -Force -LiteralPath $p }
}

# Ne jamais laisser une instance precedente du jeu vivante (uniquement TheLongDrive, jamais le Manager)
Get-Process -Name TheLongDrive -ErrorAction SilentlyContinue | ForEach-Object { Stop-Process -Id $_.Id -Force; Start-Sleep -Milliseconds 500 }

$so = Join-Path $outDir 'stdout.txt'
$se = Join-Path $outDir 'stderr.txt'
$p = Start-Process -FilePath $exe -ArgumentList '--headless' -PassThru -RedirectStandardOutput $so -RedirectStandardError $se
Write-Output ('started pid=' + $p.Id + ' args=--headless at ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss.fff'))
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$done = $false
while ($sw.Elapsed.TotalSeconds -lt $TimeoutSec) {
  Start-Sleep -Milliseconds 1000
  if (Test-Path -LiteralPath $waitFile) {
    try {
      $fs = [System.IO.FileStream]::new($waitFile, 'Open', 'Read', 'ReadWrite')
      $sr = New-Object System.IO.StreamReader($fs)
      $txt = $sr.ReadToEnd(); $sr.Close(); $fs.Close()
      if ($txt -match '(?m)^DONE\s*$') { $done = $true; break }
    } catch { }
  }
  $p.Refresh()
  if ($p.HasExited) { Write-Output ('process exited early code=' + $p.ExitCode + ' after ' + [math]::Round($sw.Elapsed.TotalSeconds, 1) + 's'); break }
}
Write-Output ('poll done=' + $done + ' elapsed=' + [math]::Round($sw.Elapsed.TotalSeconds, 1) + 's')
$p.Refresh()
if (-not $p.HasExited) {
  if ($done) { Start-Sleep -Seconds 2; $p.Refresh() }
  if (-not $p.HasExited) {
    Write-Output ('process still alive -> arret pid=' + $p.Id)
    try { $null = $p.CloseMainWindow() } catch { }
    Start-Sleep -Seconds 2
    $p.Refresh()
    if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force; Start-Sleep -Seconds 2 }
    Write-Output 'stopped'
  } else { Write-Output ('process exited by itself code=' + $p.ExitCode) }
} else { Write-Output ('process exited by itself code=' + $p.ExitCode) }
Get-Process -Name TheLongDrive -ErrorAction SilentlyContinue | ForEach-Object { Stop-Process -Id $_.Id -Force; Start-Sleep -Milliseconds 500 }
Start-Sleep -Seconds 1

$copies = @(
  @('grip_order_test.txt', 'grip_order_test.txt'),
  @('mod_loader.log', 'mod_loader.log'),
  @('godot.log', 'godot.log')
)
foreach ($c in $copies) {
  $src = Join-Path $logsDir $c[0]
  if (Test-Path -LiteralPath $src) { Copy-Item -Force -LiteralPath $src -Destination (Join-Path $outDir $c[1]); Write-Output ('copied ' + $c[0] + ' -> out\' + $c[1] + ' (' + (Get-Item -LiteralPath $src).Length + ' bytes)') }
  else { Write-Output ('absent: ' + $c[0]) }
}
foreach ($png in @(Get-ChildItem -LiteralPath $logsDir -Filter 'grip_order_*.png' -ErrorAction SilentlyContinue)) {
  Copy-Item -Force -LiteralPath $png.FullName -Destination (Join-Path $outDir $png.Name)
  Write-Output ('copied ' + $png.Name)
}
if (-not $done) { Write-Output 'ATTENTION: ligne DONE absente de grip_order_test.txt (timeout ou sortie anticipee)' }
Write-Output ('finished at ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
