# Wechselt in SWG (x64\dx12) zwischen dem Original-Add-on 8.5.0-rc10 und dem selbstgebauten.
#   .\Addon-Tauschen.ps1 -Use eigen      selbstgebautes Add-on (build.vs\Release) einsetzen
#   .\Addon-Tauschen.ps1 -Use original   Original zuruecklegen
#   .\Addon-Tauschen.ps1                 nur anzeigen, was gerade drin ist
param([ValidateSet('eigen', 'original', '')][string]$Use = '')
$ErrorActionPreference = 'Stop'

$target   = 'C:\SWG Restoration\x64\dx12\renodx-dlss5.addon64'
$original = Join-Path $PSScriptRoot '.tools\original\renodx-dlss5.addon64'
$own      = Join-Path $PSScriptRoot 'build.vs\Release\renodx-dlss5.addon64'
$origSha  = 'DCD93881E976AD033D83C2BB01F4BC3E4DDC59C15FE0DD4CA165BC5FC7D1AC68'

# Original einmalig sichern (nur wenn es wirklich das bekannte Original ist)
if (-not (Test-Path $original)) {
    if ((Get-FileHash $target -Algorithm SHA256).Hash -ne $origSha) { throw 'Im SWG-Ordner liegt nicht das bekannte Original - breche ab, ohne etwas zu aendern.' }
    New-Item -ItemType Directory -Force -Path (Split-Path $original) | Out-Null
    Copy-Item $target $original
}

if ($Use) {
    if (Get-Process -Name SwgClient_r, SwgClient_TC -ErrorAction SilentlyContinue) { throw 'SWG laeuft noch - bitte erst beenden.' }
    $src = if ($Use -eq 'eigen') { $own } else { $original }
    Copy-Item $src $target -Force
}

$sha = (Get-FileHash $target -Algorithm SHA256).Hash
$which = if ($sha -eq $origSha) { 'ORIGINAL 8.5.0-rc10' } elseif ((Test-Path $own) -and $sha -eq (Get-FileHash $own -Algorithm SHA256).Hash) { 'SELBSTGEBAUT' } else { 'unbekannt' }
"Im SWG-Ordner: $which  ($($sha.Substring(0, 16))...)"
