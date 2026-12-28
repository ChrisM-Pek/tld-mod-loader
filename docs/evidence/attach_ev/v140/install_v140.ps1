
$ErrorActionPreference = 'Stop'
$tld = Join-Path $env:APPDATA 'TLD'
$src = 'E:\godot\tld-mod-loader\mods\attach_everything'
$dst = "$tld\mods\attach_everything"
$out = 'E:\godot\work\attach_ev\v140\install_out.txt'
$o = @()
$o += ('INSTALL v1.4.0 - ' + (Get-Date -Format o))
$foreign = @(Get-Process TheLongDrive -ErrorAction SilentlyContinue)
if ($foreign.Count -gt 0) { Write-Output ("ABORT: foreign process " + (($foreign | ForEach-Object { $_.Id }) -join ',')); exit 4 }
$o += 'TheLongDrive processes before install: 0'
# full sync: remove installed tree then copy workspace tree
if (Test-Path $dst) { Remove-Item -Recurse -Force $dst }
New-Item -ItemType Directory -Force -Path $dst | Out-Null
Copy-Item -Path "$src\*" -Destination $dst -Recurse -Force
$o += '--- installed tree ---'
$inst = @(Get-ChildItem $dst -Recurse -File -Force | Sort-Object FullName)
$work = @(Get-ChildItem $src -Recurse -File -Force | Sort-Object FullName)
$instRels = $inst | ForEach-Object { $_.FullName.Substring($dst.Length+1).ToLower() } | Sort-Object
$workRels = $work | ForEach-Object { $_.FullName.Substring($src.Length+1).ToLower() } | Sort-Object
$allOk = $true
$o += ('installed file count: ' + $inst.Count + ' ; workspace file count: ' + $work.Count)
$o += ('relative file lists identical: ' + ((($instRels -join '|') -eq ($workRels -join '|'))))
if ((($instRels -join '|') -ne ($workRels -join '|'))) { $allOk = $false }
foreach ($f in $work) {
  $rel = $f.FullName.Substring($src.Length+1)
  $d = Join-Path $dst $rel
  if (-not (Test-Path $d)) { $o += ("MISSING installed: $rel"); $allOk = $false; continue }
  $hs = (Get-FileHash $f.FullName -Algorithm SHA256).Hash
  $hd = (Get-FileHash $d -Algorithm SHA256).Hash
  $ls = (Get-Item $f.FullName).Length
  $ld = (Get-Item $d).Length
  $ok = ($hs -eq $hd) -and ($ls -eq $ld)
  if (-not $ok) { $allOk = $false }
  $o += ("{0}  {1}  {2}  src_sha={3}  inst_sha={4}  match={5}" -f $ok, $ld, $rel, $hs, $hd, ($hs -eq $hd))
}
$o += ('ALL_INSTALLED_MATCH_WORKSPACE=' + $allOk)
$o += '--- extra files in installed not in workspace ---'
$extra = $inst | Where-Object { $workRels -notcontains $_.FullName.Substring($dst.Length+1).ToLower() }
if ($extra.Count -eq 0) { $o += '(none)' } else { $extra | ForEach-Object { $o += $_.FullName } }
$o += '--- key files after install ---'
$o += ('override.cfg: {0} o sha256 {1} (attendu 84b7b48d692f205da8f01cf39a9d0898cf10e3f1a41dbe630b009ccac982ee2a) match={2}' -f (Get-Item "$tld\override.cfg").Length, (Get-FileHash "$tld\override.cfg" -Algorithm SHA256).Hash, ((Get-FileHash "$tld\override.cfg" -Algorithm SHA256).Hash.ToLower() -eq '84b7b48d692f205da8f01cf39a9d0898cf10e3f1a41dbe630b009ccac982ee2a'))
$o += ('mod_loader.gd: {0} o sha256 {1} (attendu cda8a581f80f1e0bb6b9410138b90b181b978f6dfb1280e8955272420877d72a) match={2}' -f (Get-Item "$tld\mod_loader\mod_loader.gd").Length, (Get-FileHash "$tld\mod_loader\mod_loader.gd" -Algorithm SHA256).Hash, ((Get-FileHash "$tld\mod_loader\mod_loader.gd" -Algorithm SHA256).Hash.ToLower() -eq 'cda8a581f80f1e0bb6b9410138b90b181b978f6dfb1280e8955272420877d72a'))
$o += '--- mods dir ---'
$o += ((Get-ChildItem "$tld\mods" -Force | ForEach-Object { $_.Name }) -join ', ')
Set-Content -Path $out -Value $o -Encoding UTF8
Get-Content $out -Raw
