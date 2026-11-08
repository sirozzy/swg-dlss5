# Helper script for the SWG DLSS5 installer.
# install:   extracts the downloaded files and takes the bundled ones, verifies SHA256,
#            backs up existing files, writes ReShade.ini; an update keeps ReShade and the model
#            already in place (-KeepReShade, -KeepModel: the installer did not download them again)
# uninstall: removes exactly the installed files and restores the backups
param(
    [Parameter(Mandatory)][ValidateSet('install', 'uninstall')][string]$Action,
    [Parameter(Mandatory)][string]$DataDir,
    [string]$Swg,
    [string]$Tmp,
    [string]$ModelSha,
    [string]$ReShadeSha,
    [string]$Version = '',
    [switch]$KeepReShade,
    [switch]$KeepModel,
    [switch]$ResetIni
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem

# SWG edition of the add-on and its licence notice, both bundled in the installer
$AddonSha   = '9254a8e1f51f3e0edac7d3886869e5770addec02bdc89d48f0699cd0faf55759'
$LicenseSha = 'e4dcc99ff2c03a53c504644354185bc9171d724ec6f38228a5f39be7f24c764c'
# Files earlier versions of this installer put there: replaced without a backup
$EarlierOwn = @{ 'renodx-dlss5.addon64' = @('dcd93881e976ad033d83c2bb01f4bc3e4ddc59c15fe0dd4ca165bc5fc7d1ac68', 'a49ea954e0230fa771886925ca1b46c2e9d5c7143d518feba783b27fcb0b6fdc', '063553d4fcb60226788d343c99aa7dc897c82b1f144b177a215ca865e5b71002', 'c15cdc34c4845d28f88130abf6af51065556594799b1a20c3d44b7b590a30bb0', 'df8d1e9582e0c67bb5aae55b278b0a47dff82a0ac656e21d8de75a912300e1d5', '0752551794b9b6956b8b483a5defa0659d8e8e4500ff9947428f9385adcbfe80', 'c70325d54e36b0ea01f1db8fe5c85f75ecbe13fc912a9343fd2a885a5f5f81c7', '8981c70d7bbc3cff7e183ce77d74a4dc18ed67aa6da64be998a62a900c178866', '1a636ebad1e7132fb189215c3b72c017ca8822bf29134310f5180ba9796242e5', 'cb7ee2055ee8f3d804da700aea735824e39fa7dd069f323251f42d195d5f08c7', 'ff71f80760aeed71aa5687ed339eaf31db9c9143d7cbf7268d5fd73004ff04ca', '9322d2fa9b1c1191592fbee5fd2cbae958b03b25f45afd6e02ca6236adf0270c', '27f838185a2cc91d8fedacfbb43f81aa4cc9deffc7bb9b095fdd910d5f8f08bb', '209ba7ba2f819cd0549077608a84b47dfd74649cdedc888740d24cc496069e9e'); 'nvngx_dlssnr.dll' = @('6eb209e764f39872625debd6abaf45e2bb6322f6f270f781f70c059ae30b3927', 'e16bcf15e16e13f527491cdf7845b2fe6521a738d8f7c9c721866a8496e1fc8e') }

New-Item -ItemType Directory -Force -Path $DataDir | Out-Null
$LogFile      = Join-Path $DataDir 'install.log'
$ManifestFile = Join-Path $DataDir 'manifest.json'
$BackupDir    = Join-Path $DataDir 'backup'

function Log([string]$msg) {
    $line = '{0:yyyy-MM-dd HH:mm:ss}  {1}' -f (Get-Date), $msg
    Add-Content -Path $LogFile -Value $line -Encoding UTF8
}

function Get-Sha([string]$path) { (Get-FileHash -Path $path -Algorithm SHA256).Hash.ToLowerInvariant() }

function Expand-Entry([string]$zip, [string]$entry, [string]$dest, [string]$sha) {
    $z = [IO.Compression.ZipFile]::OpenRead($zip)
    try {
        $e = $z.GetEntry($entry)
        if (-not $e) { throw "$entry missing in $zip" }
        [IO.Compression.ZipFileExtensions]::ExtractToFile($e, $dest, $true)
    } finally { $z.Dispose() }
    $got = Get-Sha $dest
    if ($got -ne $sha) { throw "Checksum mismatch for ${entry}: $got" }
}

function Copy-Verified([string]$src, [string]$dest, [string]$sha) {
    Copy-Item $src $dest -Force
    $got = Get-Sha $dest
    if ($got -ne $sha) { throw "Checksum mismatch for $(Split-Path $src -Leaf): $got" }
}

# The ReShade setup is an EXE with an appended ZIP; .NET cannot open that directly,
# so the ZIP part is cut out using the end-of-central-directory record.
function Get-ZipFromSfx([string]$exe, [string]$outZip) {
    $b = [IO.File]::ReadAllBytes($exe)
    $stop = [Math]::Max(0, $b.Length - 65557)
    for ($i = $b.Length - 22; $i -ge $stop; $i--) {
        if ($b[$i] -eq 0x50 -and $b[$i + 1] -eq 0x4b -and $b[$i + 2] -eq 0x05 -and $b[$i + 3] -eq 0x06) {
            $cdSize = [BitConverter]::ToUInt32($b, $i + 12)
            $cdOff  = [BitConverter]::ToUInt32($b, $i + 16)
            $start  = $i - $cdSize - $cdOff
            $fs = [IO.File]::Create($outZip)
            try { $fs.Write($b, $start, $b.Length - $start) } finally { $fs.Close() }
            return
        }
    }
    throw 'No ZIP found inside the ReShade setup'
}

function New-ReShadeIni([string]$dx12) {
    @"
[ADDON]
AddonPath=$dx12

[GENERAL]
EffectSearchPaths=$dx12\reshade-shaders\Shaders\**
TextureSearchPaths=$dx12\reshade-shaders\Textures\**
PresetPath=$dx12\ReShadePreset.ini
NoEffectCache=0
PerformanceMode=0

[INPUT]
KeyOverlay=36,0,0,0
KeyScreenshot=44,0,0,0

[OVERLAY]
ShowFPS=2
TutorialProgress=4

[STYLE]
FontScale=1.500000

[RenoDX.DLSS5]
ConfigVersion=7
EnableHooks=2
NRHookPoint=0
NRResolutionScale=0.67
NRPasses=1
NRCostMeter=1
NRToggleKey=117

[SWG.SimplePanel]
PatchNotesSeen=$Version
"@ -replace "`r?`n", "`r`n"
}

function Install-Dlss5 {
    $dx12 = Join-Path $Swg 'x64\dx12'
    if (-not (Test-Path (Join-Path $dx12 'SwgClient_r.exe')) -and -not (Test-Path (Join-Path $dx12 'SwgClient_TC.exe'))) {
        throw "No DX12 client in $dx12"
    }
    Log "Installing $Version into $dx12"

    $work = Join-Path $Tmp 'extract'
    New-Item -ItemType Directory -Force -Path $work | Out-Null

    $rsZip = Join-Path $work 'reshade.zip'
    if (-not $KeepReShade) { Get-ZipFromSfx (Join-Path $Tmp 'ReShade_Setup_6.8.0_Addon.exe') $rsZip }
    # Zip entries are downloaded, Path entries are the ones already installed (an update keeps
    # them), the rest comes with the installer (Tmp)
    $reshadeSource = if ($KeepReShade) { @{ Path = (Join-Path $dx12 'dxgi.dll'); Sha = $ReShadeSha } } else { @{ Zip = $rsZip; Entry = 'ReShade64.dll'; Sha = $ReShadeSha } }
    $modelSource = if ($KeepModel) { @{ Path = (Join-Path $dx12 'nvngx_dlssnr.dll'); Sha = $ModelSha } } else { @{ Zip = (Join-Path $Tmp 'dlssnr.zip'); Entry = 'nvngx_dlssnr.dll'; Sha = $ModelSha } }
    $staged = [ordered]@{
        'dxgi.dll'              = $reshadeSource
        'renodx-dlss5.addon64'  = @{ Entry = 'renodx-dlss5.addon64'; Sha = $AddonSha }
        'SWG-DLSS5-LICENSE.txt' = @{ Entry = 'SWG-DLSS5-LICENSE.txt'; Sha = $LicenseSha }
        'nvngx_dlssnr.dll'      = $modelSource
    }
    foreach ($name in $staged.Keys) {
        $s = $staged[$name]
        if ($s.Path) {
            Copy-Verified $s.Path (Join-Path $work $name) $s.Sha
        } elseif ($s.Zip) {
            Expand-Entry $s.Zip $s.Entry (Join-Path $work $name) $s.Sha
        } else {
            Copy-Verified (Join-Path $Tmp $s.Entry) (Join-Path $work $name) $s.Sha
        }
        if ($s.Path) { Log "verified: $name (already installed, not downloaded)" } else { Log "verified: $name" }
    }

    # An earlier run (repair after a SWG update) keeps its backups
    $manifest = @{ Swg = $Swg; Version = $Version; Files = @{}; Backups = @(); IniWritten = $false }
    if (Test-Path $ManifestFile) {
        $old = Get-Content $ManifestFile -Raw | ConvertFrom-Json
        if ($old.Backups) { $manifest.Backups = @($old.Backups) }
        if ($old.IniWritten) { $manifest.IniWritten = $true }
    }
    New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null

    foreach ($name in $staged.Keys) {
        $dst = Join-Path $dx12 $name
        $src = Join-Path $work $name
        $existing = if (Test-Path $dst) { Get-Sha $dst } else { $null }
        $ours = ($existing -eq $staged[$name].Sha) -or ($EarlierOwn[$name] -contains $existing)
        if ($existing -and -not $ours -and ($manifest.Backups -notcontains $name)) {
            Copy-Item $dst (Join-Path $BackupDir $name) -Force
            $manifest.Backups += $name
            Log "backed up: $name"
        }
        Copy-Item $src "$dst.dlss5new" -Force
        Move-Item "$dst.dlss5new" $dst -Force
        $manifest.Files[$name] = $staged[$name].Sha
        Log "installed: $name"
    }

    # The built-in looks' tile pictures: placed only where none is yet, so a picture the player took
    # stays; one that is still ours is listed, so uninstalling removes it
    $thumbSource = Join-Path $Tmp 'thumbs'
    if (Test-Path $thumbSource) {
        $thumbs = Join-Path $dx12 'SWG-DLSS5-Thumbs'
        New-Item -ItemType Directory -Force -Path $thumbs | Out-Null
        foreach ($t in Get-ChildItem -LiteralPath $thumbSource -Filter '*.rgba') {
            $dst = Join-Path $thumbs $t.Name
            $sha = Get-Sha $t.FullName
            if (-not (Test-Path -LiteralPath $dst)) {
                Copy-Item -LiteralPath $t.FullName -Destination $dst
                Log "installed: SWG-DLSS5-Thumbs\$($t.Name)"
            }
            if ((Get-Sha $dst) -eq $sha) { $manifest.Files["SWG-DLSS5-Thumbs\$($t.Name)"] = $sha }
        }
    }

    $ini = Join-Path $dx12 'ReShade.ini'
    if (-not (Test-Path $ini) -or $ResetIni) {
        if ((Test-Path $ini) -and ($manifest.Backups -notcontains 'ReShade.ini') -and -not $manifest.IniWritten) {
            Copy-Item $ini (Join-Path $BackupDir 'ReShade.ini') -Force
            $manifest.Backups += 'ReShade.ini'
            Log 'backed up: ReShade.ini'
        } elseif (Test-Path $ini) {
            # Every reset keeps the settings it replaces: the copy above is the one uninstalling
            # restores, so a later reset saves its own beside it
            $dated = Join-Path $BackupDir ('ReShade-{0:yyyyMMdd-HHmmss}.ini' -f (Get-Date))
            Copy-Item $ini $dated -Force
            Log "backed up: $(Split-Path $dated -Leaf)"
        }
        [IO.File]::WriteAllText($ini, (New-ReShadeIni $dx12), (New-Object Text.UTF8Encoding $false))
        $manifest.IniWritten = $true
        Log 'ReShade.ini written'
    } else {
        Log 'ReShade.ini already present, left unchanged'
    }

    $manifest | ConvertTo-Json -Depth 4 | Set-Content -Path $ManifestFile -Encoding UTF8
    Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
    Log 'done'
}

function Uninstall-Dlss5 {
    if (-not (Test-Path $ManifestFile)) { Log 'no manifest, nothing to do'; return }
    $m = Get-Content $ManifestFile -Raw | ConvertFrom-Json
    $dx12 = Join-Path $m.Swg 'x64\dx12'
    Log "Uninstalling from $dx12"
    foreach ($p in $m.Files.PSObject.Properties) {
        $f = Join-Path $dx12 $p.Name
        if ((Test-Path -LiteralPath $f) -and ((Get-Sha $f) -eq $p.Value)) { Remove-Item -LiteralPath $f -Force; Log "removed: $($p.Name)" }
    }
    # The pictures' folder, once nothing of the player's is left in it
    $thumbs = Join-Path $dx12 'SWG-DLSS5-Thumbs'
    if ((Test-Path $thumbs) -and -not (Get-ChildItem $thumbs -Force)) { Remove-Item $thumbs -Force }
    if ($m.IniWritten) {
        Remove-Item (Join-Path $dx12 'ReShade.ini') -Force -ErrorAction SilentlyContinue
        Log 'removed: ReShade.ini'
    }
    foreach ($name in @($m.Backups)) {
        $b = Join-Path $BackupDir $name
        $t = Join-Path $dx12 $name
        if ((Test-Path $b) -and -not (Test-Path $t)) { Copy-Item $b $t; Log "restored: $name" }
    }
    # Remove ReShade/RenoDX runtime files only if there was no ReShade before
    if (@($m.Backups) -notcontains 'dxgi.dll') {
        foreach ($f in 'ReShade.log', 'ReShade.log1', 'ReShadePreset.ini', 'RenoDX-DLSS5-crash.log') {
            Remove-Item (Join-Path $dx12 $f) -Force -ErrorAction SilentlyContinue
        }
        Get-ChildItem $dx12 -Filter 'ReShade.ini.renodx-dlss5-*' -ErrorAction SilentlyContinue | Remove-Item -Force
    }
    Log 'uninstall done'
}

try {
    if ($Action -eq 'install') { Install-Dlss5 } else { Uninstall-Dlss5 }
    exit 0
} catch {
    Log "ERROR: $($_.Exception.Message)"
    exit 1
}
