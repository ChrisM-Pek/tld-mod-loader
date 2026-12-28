param([string]$Scenario = 'a', [string]$OutPrefix = '', [int]$TimeoutSec = 200)
$ErrorActionPreference = 'Stop'
$tld = Join-Path $env:APPDATA 'TLD'
$exe = 'C:\Users\Chris\AppData\Local\Temp\opencode\tld_sandbox\TheLongDrive.exe'
$outdir = 'E:\godot\work\attach_ev\test_out_repro'
New-Item -ItemType Directory -Force -Path $outdir | Out-Null
if ($OutPrefix -eq '') { $OutPrefix = $Scenario }
$testfile = Join-Path $tld 'logs\attach_ev_repro.txt'
if (Test-Path $testfile) { Remove-Item -Force $testfile }
$so = Join-Path $outdir ($OutPrefix + '_stdout.txt')
$se = Join-Path $outdir ($OutPrefix + '_stderr.txt')
foreach ($f in @($so, $se)) { if (Test-Path $f) { Remove-Item -Force $f } }
$foreign = @(Get-Process TheLongDrive -ErrorAction SilentlyContinue)
if ($foreign.Count -gt 0) { Write-Output ("ABORT: processus TheLongDrive present avant lancement: " + (($foreign | ForEach-Object { $_.Id }) -join ',')); exit 4 }
Copy-Item -Force (Join-Path $tld 'attach_ev_repro_scenario.txt') (Join-Path $outdir ($OutPrefix + '_scenario.txt')) -ErrorAction SilentlyContinue
$p = Start-Process -FilePath $exe -ArgumentList '--headless' -PassThru -RedirectStandardOutput $so -RedirectStandardError $se
$startAt = Get-Date
Write-Output ("started pid={0} scenario={1} at {2}" -f $p.Id, $Scenario, $startAt.ToString('o'))
$sw = [System.Diagnostics.Stopwatch]::StartNew()
$done = $false
$foreignSeen = @()
while ($sw.Elapsed.TotalSeconds -lt $TimeoutSec) {
  Start-Sleep -Milliseconds 1000
  if (Test-Path $testfile) {
    try {
      $fs = [System.IO.FileStream]::new($testfile, 'Open', 'Read', 'ReadWrite')
      $sr = New-Object System.IO.StreamReader($fs)
      $txt = $sr.ReadToEnd(); $sr.Close(); $fs.Close()
      if ($txt -match '(?m)^DONE\s*$') { $done = $true; break }
    } catch { }
  }
  $p.Refresh()
  if ($p.HasExited) { Write-Output ("process exited early code={0} after {1}s" -f $p.ExitCode, [math]::Round($sw.Elapsed.TotalSeconds,1)); break }
  $all = @(Get-Process TheLongDrive -ErrorAction SilentlyContinue)
  foreach ($q in $all) { if ($q.Id -ne $p.Id) { $tag = "PID $($q.Id)"; try { $tag = "PID $($q.Id) $($q.StartTime.ToString('o'))" } catch { }; if ($foreignSeen -notcontains $tag) { $foreignSeen += $tag; Write-Output ("FOREIGN_PROCESS_SEEN " + $tag) } } }
}
$elapsed = [math]::Round($sw.Elapsed.TotalSeconds,1)
Write-Output ("poll done={0} elapsed={1}s" -f $done, $elapsed)
if ($done) { Start-Sleep -Milliseconds 800 }
function Copy-Artifacts {
  Copy-Item -Force (Join-Path $tld 'logs\godot.log') (Join-Path $outdir ($OutPrefix + '_godot.log')) -ErrorAction SilentlyContinue
  Copy-Item -Force (Join-Path $tld 'logs\mod_loader.log') (Join-Path $outdir ($OutPrefix + '_mod_loader.log')) -ErrorAction SilentlyContinue
  Copy-Item -Force $testfile (Join-Path $outdir ($OutPrefix + '_attach_ev_repro.txt')) -ErrorAction SilentlyContinue
}
Copy-Artifacts
$p.Refresh()
if (-not $p.HasExited) {
  if ($done) { Start-Sleep -Seconds 2; $p.Refresh() }
  if (-not $p.HasExited) {
    Write-Output ("process still alive after poll -> stopping pid={0}" -f $p.Id)
    Stop-Process -Id $p.Id -Force
    Start-Sleep -Seconds 2
    Write-Output "stopped"
  } else { Write-Output ("process exited by itself code={0}" -f $p.ExitCode) }
} else { Write-Output ("process exited by itself code={0}" -f $p.ExitCode) }
Copy-Artifacts
Write-Output ("end=" + (Get-Date -Format o) + " total=" + [math]::Round(((Get-Date) - $startAt).TotalSeconds,1) + "s")
Write-Output ("FOREIGN_PROCESSES_DURING_RUN=" + $foreignSeen.Count)
Get-Process TheLongDrive -ErrorAction SilentlyContinue | Select-Object Id,StartTime | Format-Table -AutoSize | Out-String
