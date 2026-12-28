$ErrorActionPreference = 'Stop'
$tld = Join-Path $env:APPDATA 'TLD'
$bk = 'E:\godot\work\attach_ev\backup_v13'
if (Test-Path $bk) { Remove-Item -Recurse -Force $bk }
New-Item -ItemType Directory -Force -Path $bk | Out-Null
Copy-Item -Recurse -Force (Join-Path $tld 'saves') (Join-Path $bk 'saves')
Copy-Item -Force (Join-Path $tld 'settings.cfg') (Join-Path $bk 'settings.cfg')
Copy-Item -Force (Join-Path $tld 'override.cfg') (Join-Path $bk 'override.cfg')
if (Test-Path (Join-Path $tld 'logs')) { Copy-Item -Recurse -Force (Join-Path $tld 'logs') (Join-Path $bk 'logs') }

function RelList($root) {
  $rootFull = (Resolve-Path -LiteralPath $root).Path.TrimEnd('\')
  Get-ChildItem -Force -Recurse -File $root | Sort-Object FullName | ForEach-Object {
    $rel = $_.FullName.Substring($rootFull.Length + 1)
    "{0}  {1}  {2}" -f (Get-FileHash -Algorithm SHA256 $_.FullName).Hash.ToLower(), $_.Length, $rel
  }
}

$savesLines = @(RelList (Join-Path $bk 'saves'))
$savesLines | Set-Content -Encoding ASCII (Join-Path $bk 'manifest_saves.sha256')
$modLines = @(RelList (Join-Path $tld 'mods'))
$modLines | Set-Content -Encoding ASCII (Join-Path $bk 'manifest_mods.sha256')
$logsLines = @(RelList (Join-Path $bk 'logs'))
$logsLines | Set-Content -Encoding ASCII (Join-Path $bk 'manifest_logs.sha256')

$state = @()
$state += "== date =="; $state += (Get-Date -Format o)
$state += "== saves (count=$((Get-ChildItem -Force -Recurse -File (Join-Path $bk 'saves')).Count)) =="
$state += $savesLines
$state += "== settings.cfg sha256 =="
$state += ("{0}  {1} bytes" -f (Get-FileHash -Algorithm SHA256 (Join-Path $bk 'settings.cfg')).Hash.ToLower(), (Get-Item (Join-Path $bk 'settings.cfg')).Length)
$state += "== override.cfg sha256 =="
$state += ("{0}  {1} bytes" -f (Get-FileHash -Algorithm SHA256 (Join-Path $bk 'override.cfg')).Hash.ToLower(), (Get-Item (Join-Path $bk 'override.cfg')).Length)
$state += "== mods dir (all files, rel to mods) =="
$state += $modLines
$state += "== logs dir (count=$((Get-ChildItem -Force -Recurse -File (Join-Path $bk 'logs')).Count)) =="
$state += $logsLines
$state += "== processes TheLongDrive =="
$state += @(Get-Process TheLongDrive -ErrorAction SilentlyContinue | ForEach-Object { "PID {0} {1:o}" -f $_.Id, $_.StartTime })
$state | Set-Content -Encoding UTF8 (Join-Path $bk 'state_before.txt')
Write-Output ("backup ok: saves={0} mods_files={1} logs_files={2} settings={3} override={4}" -f (Get-ChildItem -Force -Recurse -File (Join-Path $bk 'saves')).Count, $modLines.Count, $logsLines.Count, (Test-Path (Join-Path $bk 'settings.cfg')), (Test-Path (Join-Path $bk 'override.cfg')))
Get-Content (Join-Path $bk 'state_before.txt')
