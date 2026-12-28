$tld = Join-Path $env:APPDATA 'TLD'
$sc = Join-Path $tld 'settings.cfg'
$txt = [System.IO.File]::ReadAllText($sc)
if ($txt -notmatch '(?m)^\[game\]') {
  $lf = [string][char]10
  $nl = if ($txt.EndsWith($lf)) { "" } else { $lf }
  [System.IO.File]::AppendAllText($sc, $nl + "[game]" + $lf + $lf + "skip_main_menu=true" + $lf)
}
Write-Output ("settings.cfg: {0} bytes sha256={1}" -f (Get-Item $sc).Length, (Get-FileHash -Algorithm SHA256 $sc).Hash.ToLower())
Get-Content $sc -Tail 6
