$ErrorActionPreference = 'Stop'
$doc = 'E:\godot\tld-mod-loader\docs\attach-everything-test.md'
$secPath = 'E:\godot\work\attach_ev\v134\doc_section_passe7.md'
$sec = [System.IO.File]::ReadAllBytes($secPath)
# ensure section ends with CR-free LF LF
$LF = [byte]10
if ($sec.Length -lt 2 -or $sec[$sec.Length-1] -ne $LF) { $sec = $sec + [byte[]]@($LF,$LF) }
$orig = [System.IO.File]::ReadAllBytes($doc)
$origLen = $orig.Length
$origHash = (Get-FileHash $doc -Algorithm SHA256).Hash
Write-Output ("ORIG len=$origLen sha=$origHash")
if ($origHash -ne 'CA1B81E59C2A6EDDF4260CA066FBA36D526D7E41F4F979207A30E1D91547E048') { Write-Output 'ABORT: doc hash inattendue'; exit 4 }
if ($orig[$origLen-1] -ne $LF) { Write-Output 'ABORT: doc ne finit pas par LF'; exit 5 }
$out = New-Object byte[] ($origLen + $sec.Length)
[Array]::Copy($orig, 0, $out, 0, $origLen)
[Array]::Copy($sec, 0, $out, $origLen, $sec.Length)
[System.IO.File]::WriteAllBytes($doc, $out)
$chk = [System.IO.File]::ReadAllBytes($doc)
$prefix = New-Object byte[] $origLen
[Array]::Copy($chk, 0, $prefix, 0, $origLen)
$sha = [System.Security.Cryptography.SHA256]::Create()
$prefixHash = ([BitConverter]::ToString($sha.ComputeHash($prefix)) -replace '-', '')
$fullHash = (Get-FileHash $doc -Algorithm SHA256).Hash
$secLen = $sec.Length
Write-Output ("NEW len=$($chk.Length) adds=$secLen prefix_sha=$prefixHash prefix_unchanged=$($prefixHash -eq $origHash) full_sha=$fullHash")
Write-Output ("TAIL: " + [System.Text.Encoding]::UTF8.GetString($chk[($chk.Length-40)..($chk.Length-1)]).Replace([string][char]10, '<LF>'))