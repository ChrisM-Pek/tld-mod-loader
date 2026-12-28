$ErrorActionPreference = 'Stop'
$tld = Join-Path $env:APPDATA 'TLD'
$src = 'E:\godot\tld-mod-loader\mods\attach_everything'
$dst = "$tld\mods\attach_everything"
$out = 'E:\godot\work\attach_ev\v134\install_out.txt'
$o = @()
$o += ('INSTALL v1.3.4 - ' + (Get-Date -Format o))
$deadline = (Get-Date).AddSeconds(90)
while ((Get-Date) -lt $deadline) {
  $fp = @(Get-Process TheLongDrive -ErrorAction SilentlyContinue)
  if ($fp.Count -eq 0) { break }
  $o += ('waiting foreign TheLongDrive: ' + (($fp | ForEach-Object { $_.Id }) -join ','))
  Start-Sleep -Seconds 5
}
$foreign = @(Get-Process TheLongDrive -ErrorAction SilentlyContinue)
if ($foreign.Count -gt 0) {
  $o += ('ABORT: foreign process after 90s wait: ' + (($foreign | ForEach-Object { $_.Id }) -join ','))
  Set-Content -Path $out -Value $o -Encoding UTF8
  Write-Output ($o -join [Environment]::NewLine)
  exit 4
}
$o += 'TheLongDrive processes before install: 0'
if (Test-Path $dst) { Remove-Item -Recurse -Force $dst }
New-Item -ItemType Directory -Force -Path $dst | Out-Null
Copy-Item -Path "$src\*" -Destination $dst -Recurse -Force
$o += '--- workspace source ---'
$work = @(Get-ChildItem $src -Recurse -File -Force | Sort-Object FullName)
foreach ($f in $work) {
  $rel = $f.FullName.Substring($src.Length+1)
  $o += ("WS  {0}  {1}  sha={2}" -f $f.Length, $rel, (Get-FileHash $f.FullName -Algorithm SHA256).Hash)
}
$o += '--- installed tree ---'
$inst = @(Get-ChildItem $dst -Recurse -File -Force | Sort-Object FullName)
$instRels = @($inst | ForEach-Object { $_.FullName.Substring($dst.Length+1).ToLower() } | Sort-Object)
$workRels = @($work | ForEach-Object { $_.FullName.Substring($src.Length+1).ToLower() } | Sort-Object)
$allOk = $true
$o += ('installed file count: ' + $inst.Count + ' ; workspace file count: ' + $work.Count)
$listsEqual = (($instRels -join '|') -eq ($workRels -join '|'))
$o += ('relative file lists identical: ' + $listsEqual)
if (-not $listsEqual) { $allOk = $false }
$matchCount = 0
foreach ($f in $work) {
  $rel = $f.FullName.Substring($src.Length+1)
  $d = Join-Path $dst $rel
  if (-not (Test-Path $d)) { $o += ("MISSING installed: $rel"); $allOk = $false; continue }
  $hs = (Get-FileHash $f.FullName -Algorithm SHA256).Hash
  $hd = (Get-FileHash $d -Algorithm SHA256).Hash
  $ls = (Get-Item $f.FullName).Length
  $ld = (Get-Item $d).Length
  $ok = ($hs -eq $hd) -and ($ls -eq $ld)
  if ($ok) { $matchCount++ } else { $allOk = $false }
  $o += ("{0}  {1}  {2}  src_sha={3}  inst_sha={4}  match={5}" -f $ok, $ld, $rel, $hs, $hd, ($hs -eq $hd))
}
$o += ('MATCH_COUNT=' + $matchCount + '/' + $work.Count)
$o += ('ALL_INSTALLED_MATCH_WORKSPACE=' + $allOk)
$o += '--- extra files in installed not in workspace ---'
$extra = @($inst | Where-Object { $instRels -notcontains $_.FullName.Substring($dst.Length+1).ToLower() })
if ($extra.Count -eq 0) { $o += '(none)' } else { $extra | ForEach-Object { $o += $_.FullName; $allOk = $false } }
$o += ('alapok_character dir present in installed src: ' + (Test-Path "$dst\src\addons\alapok_character"))
$o += ('alapok_character dir present in workspace src: ' + (Test-Path "$src\src\addons\alapok_character"))
$o += '--- key files after install ---'
$ho = (Get-FileHash "$tld\override.cfg" -Algorithm SHA256).Hash
$o += ('override.cfg: {0} o sha256 {1} (attendu 84b7b48d692f205da8f01cf39a9d0898cf10e3f1a41dbe630b009ccac982ee2a) match={2}' -f (Get-Item "$tld\override.cfg").Length, $ho, ($ho.ToLower() -eq '84b7b48d692f205da8f01cf39a9d0898cf10e3f1a41dbe630b009ccac982ee2a'))
$hm = (Get-FileHash "$tld\mod_loader\mod_loader.gd" -Algorithm SHA256).Hash
$o += ('mod_loader.gd: {0} o sha256 {1} (attendu cda8a581f80f1e0bb6b9410138b90b181b978f6dfb1280e8955272420877d72a) match={2}' -f (Get-Item "$tld\mod_loader\mod_loader.gd").Length, $hm, ($hm.ToLower() -eq 'cda8a581f80f1e0bb6b9410138b90b181b978f6dfb1280e8955272420877d72a'))
$hs = (Get-FileHash "$tld\settings.cfg" -Algorithm SHA256).Hash
$o += ('settings.cfg: {0} o sha256 {1}' -f (Get-Item "$tld\settings.cfg").Length, $hs)
$o += ('mod.json version: ' + ((Get-Content "$dst\mod.json" -Raw) | ConvertFrom-Json).version)
$o += '--- mods dir ---'
$o += ((Get-ChildItem "$tld\mods" -Force | ForEach-Object { $_.Name }) -join ', ')
Set-Content -Path $out -Value $o -Encoding UTF8
Write-Output ($o -join [Environment]::NewLine)