# Prepares raw device screenshots for the Play Store listing.
#
# Play requires (support.google.com/googleplay/android-developer/answer/9866151):
#   - JPEG or 24-bit PNG with NO alpha channel
#   - each side 320..3840 px
#   - max dimension <= 2 x min dimension
#
# A raw 1080x2400 grab fails the last rule (2400 > 2160), so we crop off the
# system status bar and navigation bar - neither is part of the app - which
# brings it to 1080x2040 (ratio 1.89) and looks intentional rather than raw.

Add-Type -AssemblyName System.Drawing

$src = 'C:\RRB\store_assets\raw'
$dst = 'C:\RRB\store_assets\play'
$cropTop    = 120   # status bar (clock, battery, notification icons)
$cropBottom = 300   # system gesture/nav bar + app bottom nav (no half-cut icons)

if (-not (Test-Path $dst)) { New-Item -ItemType Directory -Path $dst | Out-Null }

# Only files named shot_* ship; _reject_* / _verify_* stay out of the listing.
Get-ChildItem $src -Filter 'shot_*.png' | ForEach-Object {
    $img = [System.Drawing.Image]::FromFile($_.FullName)
    try {
        $w = $img.Width
        $h = $img.Height - $cropTop - $cropBottom

        $bmp = New-Object System.Drawing.Bitmap($w, $h, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        try {
            $g.DrawImage($img,
                (New-Object System.Drawing.Rectangle(0, 0, $w, $h)),
                (New-Object System.Drawing.Rectangle(0, $cropTop, $w, $h)),
                [System.Drawing.GraphicsUnit]::Pixel)
        } finally { $g.Dispose() }

        $out = Join-Path $dst $_.Name
        $bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
        $bmp.Dispose()

        $ratio = [math]::Round([math]::Max($w,$h) / [math]::Min($w,$h), 3)
        $ok = if ($ratio -le 2.0) { 'PASS' } else { 'FAIL' }
        "{0,-32} {1}x{2}  ratio {3}  {4}" -f $_.Name, $w, $h, $ratio, $ok
    } finally { $img.Dispose() }
}
