
$ErrorActionPreference = 'Stop'
$tld = Join-Path $env:APPDATA 'TLD'
$work = 'E:\godot\work\grip_order_ev'
$bak = Join-Path $work 'backup'
New-Item -ItemType Directory -Force -Path $bak | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $work 'out') | Out-Null
New-Item -ItemType Directory -Force -Path (Join-Path $work 'scripts') | Out-Null

# 1. Stop any game process (never the Manager)
Get-Process -Name TheLongDrive -ErrorAction SilentlyContinue | ForEach-Object { Stop-Process -Id $_.Id -Force }
Start-Sleep -Milliseconds 800

# 2. Copy
Copy-Item -Recurse -Force -LiteralPath (Join-Path $tld 'mods') -Destination (Join-Path $bak 'mods')
New-Item -ItemType Directory -Force -Path (Join-Path $bak 'mod_loader') | Out-Null
Copy-Item -Force -LiteralPath (Join-Path $tld 'mod_loader\mod_loader.gd') -Destination (Join-Path $bak 'mod_loader\mod_loader.gd')
Copy-Item -Force -LiteralPath (Join-Path $tld 'settings.cfg') -Destination (Join-Path $bak 'settings.cfg')
Copy-Item -Force -LiteralPath (Join-Path $tld 'override.cfg') -Destination (Join-Path $bak 'override.cfg')
if (Test-Path -LiteralPath (Join-Path $tld 'saves')) { Copy-Item -Recurse -Force -LiteralPath (Join-Path $tld 'saves') -Destination (Join-Path $bak 'saves') }

# 3. state_before.txt : sha256 of every file + timestamp + processes
$sb = Join-Path $work 'state_before.txt'
$lines = New-Object System.Collections.Generic.List[string]
$lines.Add("# state_before - " + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
$lines.Add("# TLD dir: $tld")
$lines.Add("")
$lines.Add("## Processes (TheLongDrive|Manager) at backup time (after stopping TheLongDrive):")
Get-Process | Where-Object { $_.ProcessName -match 'TheLongDrive|Manager' } | Sort-Object ProcessName | ForEach-Object { $lines.Add(("PROC {0} pid={1} start={2} path={3}" -f $_.ProcessName, $_.Id, $_.StartTime.ToString('yyyy-MM-dd HH:mm:ss'), $_.Path)) }
$lines.Add("")
$lines.Add("## Files (SHA256  size  mtime  path-relative-to-TLD)")
$roots = @('mods', 'mod_loader', 'saves')
foreach ($r in $roots) {
  $p = Join-Path $tld $r
  if (Test-Path -LiteralPath $p) {
    Get-ChildItem -LiteralPath $p -Recurse -Force -File | Sort-Object FullName | ForEach-Object {
      $h = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash
      $rel = $_.FullName.Substring($tld.Length + 1) -replace '\\','/'
      $lines.Add(("{0}  {1}  {2}  {3}" -f $h, $_.Length, $_.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss'), $rel))
    }
  }
}
foreach ($f in @('settings.cfg', 'override.cfg')) {
  $p = Join-Path $tld $f
  if (Test-Path -LiteralPath $p) {
    $i = Get-Item -LiteralPath $p
    $h = (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash
    $lines.Add(("{0}  {1}  {2}  {3}" -f $h, $i.Length, $i.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss'), $f))
  }
}
$lines.Add("")
$lines.Add("## Top-level TLD entries")
Get-ChildItem -LiteralPath $tld -Force | Sort-Object Name | ForEach-Object { $lines.Add(("DIR  {0}" -f $_.Name)) }
[System.IO.File]::WriteAllLines($sb, $lines, (New-Object System.Text.UTF8Encoding($false)))
Write-Output ("backup files: " + (Get-ChildItem -LiteralPath $bak -Recurse -Force -File).Count)
Get-Content -LiteralPath $sb -Encoding UTF8 | Select-Object -First 70
