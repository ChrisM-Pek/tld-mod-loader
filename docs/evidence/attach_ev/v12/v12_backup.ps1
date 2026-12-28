$ErrorActionPreference = 'Stop'
$tld = Join-Path $env:APPDATA 'TLD'
$bk = 'E:\godot\work\attach_ev\backup_v12'
if (Test-Path $bk) { Remove-Item -Recurse -Force $bk }
New-Item -ItemType Directory -Force -Path $bk | Out-Null
Copy-Item -Recurse -Force (Join-Path $tld 'saves') (Join-Path $bk 'saves')
Copy-Item -Force (Join-Path $tld 'settings.cfg') (Join-Path $bk 'settings.cfg')
Copy-Item -Force (Join-Path $tld 'override.cfg') (Join-Path $bk 'override.cfg')

function RelList($root) {
  $rootFull = (Resolve-Path -LiteralPath $root).Path.TrimEnd('\')
  Get-ChildItem -Force -Recurse -File $root | Sort-Object FullName | ForEach-Object {
    $rel = $_.FullName.Substring($rootFull.Length + 1)
    "{0}  {1}  {2}" -f (Get-FileHash -Algorithm SHA256 $_.FullName).Hash.ToLower(), $_.Length, $rel
  }
}

# manifest saves (SHA-256, size, relative path)
$savesLines = @(RelList (Join-Path $bk 'saves'))
$savesLines | Set-Content -Encoding ASCII (Join-Path $bk 'manifest_saves.sha256')
# manifest mods/attach_everything (SHA-256, size, path relative to attach_everything)
$modLines = @(RelList (Join-Path $tld 'mods\attach_everything'))
$modLines | Set-Content -Encoding ASCII (Join-Path $bk 'manifest_mod_attach_everything.sha256')

$state = @()
$state += "== date =="; $state += (Get-Date -Format o)
$state += "== saves (count=$((Get-ChildItem -Force -Recurse -File (Join-Path $bk 'saves')).Count)) =="
$state += $savesLines
$state += "== settings.cfg sha256 =="
$state += ("{0}  {1} bytes" -f (Get-FileHash -Algorithm SHA256 (Join-Path $bk 'settings.cfg')).Hash.ToLower(), (Get-Item (Join-Path $bk 'settings.cfg')).Length)
$state += "== override.cfg sha256 =="
$state += ("{0}  {1} bytes" -f (Get-FileHash -Algorithm SHA256 (Join-Path $bk 'override.cfg')).Hash.ToLower(), (Get-Item (Join-Path $bk 'override.cfg')).Length)
$state += "== mods dir =="
$state += @(Get-ChildItem -Force (Join-Path $tld 'mods') | ForEach-Object { $_.Name })
$state += "== mods/attach_everything files sha256 (rel to attach_everything) =="
$state += $modLines
$state += "== attach_ev_test present =="
$state += (Test-Path (Join-Path $tld 'mods\attach_ev_test'))
$state += "== logs dir =="
$state += @(Get-ChildItem -Force (Join-Path $tld 'logs') | ForEach-Object { "{0} {1} {2:o}" -f $_.Length, $_.Name, $_.LastWriteTime })
$state += "== processes TheLongDrive =="
$state += @(Get-Process TheLongDrive -ErrorAction SilentlyContinue | ForEach-Object { "PID {0} {1:o}" -f $_.Id, $_.StartTime })
$state | Set-Content -Encoding UTF8 (Join-Path $bk 'state_before.txt')
Write-Output ("backup ok: saves={0} settings={1} override={2}" -f (Get-ChildItem -Force -Recurse -File (Join-Path $bk 'saves')).Count, (Test-Path (Join-Path $bk 'settings.cfg')), (Test-Path (Join-Path $bk 'override.cfg')))
Get-Content (Join-Path $bk 'state_before.txt')
