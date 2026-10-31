# Erzeugt die Installer-Grafiken aus einem SWG-Screenshot (System.Drawing, kein Zusatz noetig).
#   art\wizard-*.png  Hochformat fuer Willkommens-/Fertig-Seite (164:314)
#   art\back-*.png    Hintergrund aller Seiten (497:360), stark abgedunkelt
#   art\small-*.png   Emblem oben rechts (quadratisch)
param(
    [string]$Screenshot = 'C:\SWG Restoration\x64\DLSS5 Screenshots\NR_CAPTURE_1788644739613_1.png',
    [int[]]$PanelRect = @(1500, 0, 502, 960),   # x, y, w, h im Screenshot
    [int[]]$BackRect  = @(820, 0, 1370, 993),
    [string]$Credit = 'by Prock · a fan'
)

Add-Type -AssemblyName System.Drawing
$ErrorActionPreference = 'Stop'
$art = Join-Path $PSScriptRoot 'art'
New-Item -ItemType Directory -Force -Path $art | Out-Null

$gold  = [Drawing.Color]::FromArgb(255, 255, 232, 31)
$pale  = [Drawing.Color]::FromArgb(235, 220, 228, 240)
$fontFamily = if ((New-Object Drawing.Text.InstalledFontCollection).Families.Name -contains 'Bahnschrift') { 'Bahnschrift' } else { 'Segoe UI' }

function New-Canvas([int]$w, [int]$h) {
    $b = New-Object Drawing.Bitmap $w, $h
    $g = [Drawing.Graphics]::FromImage($b)
    $g.InterpolationMode = 'HighQualityBicubic'
    $g.SmoothingMode = 'AntiAlias'
    $g.TextRenderingHint = 'AntiAliasGridFit'
    return $b, $g
}

function Draw-Crop($g, $src, [int[]]$r, [int]$w, [int]$h, [float]$brightness) {
    $m = New-Object Drawing.Imaging.ColorMatrix
    $m.Matrix00 = $brightness; $m.Matrix11 = $brightness; $m.Matrix22 = $brightness
    $ia = New-Object Drawing.Imaging.ImageAttributes
    $ia.SetColorMatrix($m)
    $g.DrawImage($src, (New-Object Drawing.Rectangle 0, 0, $w, $h), $r[0], $r[1], $r[2], $r[3], [Drawing.GraphicsUnit]::Pixel, $ia)
}

function Fill-Fade($g, [int]$w, [int]$h, [float]$from, [float]$to, [int]$alphaFrom, [int]$alphaTo) {
    $y0 = [int]($h * $from); $y1 = [int]($h * $to)
    $rect = New-Object Drawing.Rectangle 0, $y0, $w, ([Math]::Max(1, $y1 - $y0))
    $br = New-Object Drawing.Drawing2D.LinearGradientBrush $rect, ([Drawing.Color]::FromArgb($alphaFrom, 0, 0, 0)), ([Drawing.Color]::FromArgb($alphaTo, 0, 0, 0)), 90
    $g.FillRectangle($br, $rect)
    $br.Dispose()
}

function Draw-Text($g, [string]$text, [float]$size, [Drawing.FontStyle]$style, $color, [float]$x, [float]$y, [float]$w, [string]$align = 'Center') {
    $f = New-Object Drawing.Font $fontFamily, $size, $style, ([Drawing.GraphicsUnit]::Pixel)
    $sf = New-Object Drawing.StringFormat
    $sf.Alignment = $align
    # leichter Schatten fuer Lesbarkeit auf dem Bild
    $shadow = New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(170, 0, 0, 0))
    $g.DrawString($text, $f, $shadow, (New-Object Drawing.RectangleF ($x + $size * 0.05), ($y + $size * 0.05), $w, ($size * 2)), $sf)
    $br = New-Object Drawing.SolidBrush $color
    $g.DrawString($text, $f, $br, (New-Object Drawing.RectangleF $x, $y, $w, ($size * 2)), $sf)
    $f.Dispose(); $br.Dispose(); $shadow.Dispose()
}

$src = [Drawing.Image]::FromFile($Screenshot)
try {
    # Hochformat-Bild: Schiffsrumpf, oben und unten abgedunkelt, Titel darueber
    foreach ($w in 202, 336, 430) {
        $h = [int][Math]::Round($w * 314 / 164)
        $b, $g = New-Canvas $w $h
        Draw-Crop $g $src $PanelRect $w $h 0.95
        Fill-Fade $g $w $h 0.00 0.38 225 0
        Fill-Fade $g $w $h 0.62 1.00 0 235
        $s = $w / 202.0
        Draw-Text $g 'DLSS 5' (46 * $s) ([Drawing.FontStyle]::Bold) $gold 0 (22 * $s) $w
        Draw-Text $g 'NEURAL RENDERING' (13 * $s) ([Drawing.FontStyle]::Regular) $pale 0 (76 * $s) $w
        $pen = New-Object Drawing.Pen $gold, ([float](1.5 * $s))
        $g.DrawLine($pen, [float]($w * 0.3), [float](100 * $s), [float]($w * 0.7), [float](100 * $s))
        $pen.Dispose()
        Draw-Text $g 'for' (12 * $s) ([Drawing.FontStyle]::Regular) $pale 0 ($h - 66 * $s) $w
        Draw-Text $g 'SWG Restoration' (18 * $s) ([Drawing.FontStyle]::Bold) $gold 0 ($h - 50 * $s) $w
        Draw-Text $g $Credit (11 * $s) ([Drawing.FontStyle]::Italic) $pale 0 ($h - 26 * $s) $w
        $b.Save((Join-Path $art "wizard-$w.png"), [Drawing.Imaging.ImageFormat]::Png)
        $g.Dispose(); $b.Dispose()
    }

    # Hintergrund: Szene stark abgedunkelt, nach unten in Schwarz auslaufend (UI-Reste verschwinden)
    foreach ($w in 596, 994, 1272) {
        $h = [int][Math]::Round($w * 360 / 497)
        $b, $g = New-Canvas $w $h
        Draw-Crop $g $src $BackRect $w $h 0.42
        Fill-Fade $g $w $h 0.00 0.25 120 0
        Fill-Fade $g $w $h 0.40 0.66 0 255
        $g.FillRectangle((New-Object Drawing.SolidBrush ([Drawing.Color]::FromArgb(255, 0, 0, 0))), 0, [int]($h * 0.66), $w, $h)
        $b.Save((Join-Path $art "back-$w.png"), [Drawing.Imaging.ImageFormat]::Png)
        $g.Dispose(); $b.Dispose()
    }
} finally { $src.Dispose() }

# Emblem: goldener Ring auf Dunkelblau. Text wird ueber seine Umrisse (GraphicsPath) exakt zentriert;
# Winding-Fuellung, weil Bahnschrift ueberlappende Konturen hat (sonst Luecken im "D").
$navy = [Drawing.Color]::FromArgb(255, 12, 16, 28)

function Fill-Centered($g, [string]$t, [float]$cx, [float]$cy, [float]$maxW, [float]$maxH) {
    $p = New-Object Drawing.Drawing2D.GraphicsPath ([Drawing.Drawing2D.FillMode]::Winding)
    $p.AddString($t, (New-Object Drawing.FontFamily $fontFamily), [int][Drawing.FontStyle]::Bold, 100, (New-Object Drawing.PointF 0, 0), [Drawing.StringFormat]::GenericTypographic)
    $bb = $p.GetBounds()
    $k = [Math]::Min($maxW / $bb.Width, $maxH / $bb.Height)
    $m = New-Object Drawing.Drawing2D.Matrix
    $m.Translate($cx, $cy); $m.Scale($k, $k); $m.Translate(-($bb.X + $bb.Width / 2), -($bb.Y + $bb.Height / 2))
    $p.Transform($m)
    $g.FillPath((New-Object Drawing.SolidBrush $gold), $p)
    $p.Dispose()
}

function Draw-Emblem($g, [float]$w, [bool]$withDlss) {
    $thick = [Math]::Max(1.5, $w * 0.065)
    $pad = $thick / 2 + $w * 0.03
    $g.FillEllipse((New-Object Drawing.SolidBrush $navy), $pad, $pad, $w - 2 * $pad, $w - 2 * $pad)
    $g.DrawEllipse((New-Object Drawing.Pen $gold, $thick), $pad, $pad, $w - 2 * $pad, $w - 2 * $pad)
    if ($withDlss) {
        Fill-Centered $g 'DLSS' ($w / 2) ($w * 0.33) ($w * 0.46) ($w * 0.13)
        Fill-Centered $g '5' ($w / 2) ($w * 0.60) ($w * 0.30) ($w * 0.34)
    } else {
        Fill-Centered $g '5' ($w / 2) ($w / 2) ($w * 0.40) ($w * 0.48)
    }
}

# Oben rechts im Installer: Variante B ("DLSS" ueber "5")
foreach ($w in 58, 97, 159) {
    $b, $g = New-Canvas $w $w
    $g.Clear([Drawing.Color]::FromArgb(0, 0, 0, 0))
    Draw-Emblem $g $w $true
    $b.Save((Join-Path $art "small-$w.png"), [Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $b.Dispose()
}

# Programmsymbol: ICO mit PNG-Eintraegen; bis 32 px nur die "5" (DLSS waere unlesbar), ab 48 px Variante B
$sizes = 16, 24, 32, 48, 64, 256
$pngs = foreach ($w in $sizes) {
    $b, $g = New-Canvas $w $w
    $g.Clear([Drawing.Color]::FromArgb(0, 0, 0, 0))
    Draw-Emblem $g $w ($w -ge 48)
    $ms = New-Object IO.MemoryStream
    $b.Save($ms, [Drawing.Imaging.ImageFormat]::Png)
    $g.Dispose(); $b.Dispose()
    , $ms.ToArray()
}
$fs = [IO.File]::Create((Join-Path $art 'setup.ico'))
$bw = New-Object IO.BinaryWriter $fs
$bw.Write([UInt16]0); $bw.Write([UInt16]1); $bw.Write([UInt16]$sizes.Count)
$offset = 6 + 16 * $sizes.Count
for ($i = 0; $i -lt $sizes.Count; $i++) {
    $d = if ($sizes[$i] -ge 256) { 0 } else { $sizes[$i] }
    $bw.Write([byte]$d); $bw.Write([byte]$d); $bw.Write([byte]0); $bw.Write([byte]0)
    $bw.Write([UInt16]1); $bw.Write([UInt16]32)
    $bw.Write([UInt32]$pngs[$i].Length); $bw.Write([UInt32]$offset)
    $offset += $pngs[$i].Length
}
foreach ($p in $pngs) { $bw.Write($p) }
$bw.Close()

Get-ChildItem $art | Select-Object Name, Length
