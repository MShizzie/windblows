<#
  Builds the WindBlows icon theme: Oxygen with Windows 7 style manila folders.

  Oxygen (LGPL-3.0-or-later, KDE) ships a blue folder and a yellow one drawn
  on the same shape. Its special folders (Documents, Downloads, Music, ...)
  are blue folders with a picture on top, some on that shape and some on an
  older one. This script turns their folder parts yellow:

   1. From the blue/yellow pair it learns a colour table: which yellow each
      folder blue becomes.
   2. Where an icon's pixel equals the blue folder's pixel at the same place,
      it takes the yellow folder's pixel (exact, for the same shape).
   3. Elsewhere, pixels close to a folder blue get their yellow from the
      table; the rest (the pictures) keep their colours.

  Run from Windows PowerShell (needs System.Drawing):
    git clone --filter=blob:none --depth 1 https://invent.kde.org/frameworks/oxygen-icons.git
    powershell -File tools/make-folder-icons.ps1 -Oxygen path\to\oxygen-icons

  Writes system_files/usr/share/icons/WindBlows. The PNGs are committed, so
  the image build does not need to run this.
#>
param(
    [Parameter(Mandatory = $true)][string]$Oxygen,
    [string]$Out = ""
)
$ErrorActionPreference = "Stop"
if (-not $Out) { $Out = Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) "..\system_files\usr\share\icons\WindBlows" }
$Out = [IO.Path]::GetFullPath($Out)
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class FolderSwap {
    const int Bins = 32;                       // 8 levels per bin and channel
    static double[] yel = new double[Bins * Bins * Bins * 3];
    static double[] blu = new double[Bins * Bins * Bins * 3];
    static int[] cnt = new int[Bins * Bins * Bins];

    static byte[] Read(Bitmap b) {
        var d = b.LockBits(new Rectangle(0, 0, b.Width, b.Height), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
        var a = new byte[d.Stride * b.Height];
        Marshal.Copy(d.Scan0, a, 0, a.Length);
        b.UnlockBits(d);
        return a;
    }
    static Bitmap Load(string p) {
        using (var i = Image.FromFile(p)) {
            var b = new Bitmap(i.Width, i.Height, PixelFormat.Format32bppArgb);
            using (var g = Graphics.FromImage(b)) g.DrawImage(i, 0, 0, i.Width, i.Height);
            return b;
        }
    }
    static int Bin(int r, int g, int b) { return ((r >> 3) * Bins + (g >> 3)) * Bins + (b >> 3); }

    // Pixels of BGRA order: [i] = B, [i+1] = G, [i+2] = R, [i+3] = A.
    public static void Learn(string bluePath, string yellowPath) {
        using (var B = Load(bluePath)) using (var Y = Load(yellowPath)) {
            byte[] b = Read(B), y = Read(Y);
            for (int i = 0; i < b.Length; i += 4) {
                if (b[i + 3] < 230 || y[i + 3] < 230) continue;
                int k = Bin(b[i + 2], b[i + 1], b[i]);
                for (int c = 0; c < 3; c++) { yel[k * 3 + c] += y[i + c]; blu[k * 3 + c] += b[i + c]; }
                cnt[k]++;
            }
        }
    }

    // Yellow for a folder-blue colour, and how sure (0..1) that it is one.
    static double Map(byte[] p, int i, double[] outc, out double raw) {
        raw = 0;
        int r = p[i + 2] >> 3, g = p[i + 1] >> 3, bl = p[i] >> 3;
        for (int rad = 0; rad <= 1; rad++) {
            double best = double.MaxValue; int bk = -1;
            for (int dr = -rad; dr <= rad; dr++) for (int dg = -rad; dg <= rad; dg++) for (int db = -rad; db <= rad; db++) {
                int R = r + dr, G = g + dg, Bb = bl + db;
                if (R < 0 || G < 0 || Bb < 0 || R >= Bins || G >= Bins || Bb >= Bins) continue;
                int k = (R * Bins + G) * Bins + Bb;
                if (cnt[k] < 3) continue;
                double dist = dr * dr + dg * dg + db * db;
                if (dist < best) { best = dist; bk = k; }
            }
            if (bk >= 0) {
                for (int c = 0; c < 3; c++) {
                    double ya = yel[bk * 3 + c] / cnt[bk], ba = blu[bk * 3 + c] / cnt[bk];
                    outc[c] = Math.Min(255, Math.Max(0, ya + (p[i + c] - ba)));   // keep fine texture
                }
                // Folder blue has saturation 0.30-0.63 (measured on the 256 px
                // folder). Deep blues (globes, S ~0.73) and pale ones (the web
                // page's globe, S < 0.2) belong to pictures: leave them.
                int mx = Math.Max(p[i + 2], Math.Max(p[i + 1], p[i])), mn = Math.Min(p[i + 2], Math.Min(p[i + 1], p[i]));
                double sat = mx == 0 ? 0 : (mx - mn) / (double)mx;
                double guard = Math.Min(1, Math.Max(0, (sat - 0.15) / 0.10)) * Math.Min(1, Math.Max(0, (0.72 - sat) / 0.07));
                raw = rad == 0 ? 1.0 : 0.75;
                return raw * guard;
            }
        }
        return 0;
    }

    // Returns the share of visible pixels that became folder yellow.
    public static double Swap(string iconPath, string bluePath, string yellowPath, string outPath) {
        using (var S = Load(iconPath)) using (var B = Load(bluePath)) using (var Y = Load(yellowPath)) {
            if (S.Width != B.Width || S.Width != Y.Width) throw new Exception("size mismatch: " + iconPath);
            byte[] s = Read(S), b = Read(B), y = Read(Y);
            var o = new byte[s.Length];
            int n = s.Length / 4, W = S.Width, H = S.Height;
            var wPos = new double[n]; var wCol = new double[n]; var wRaw = new double[n];
            var pos = new double[n * 4]; var col = new double[n * 3];
            var mapped = new double[3];
            for (int p = 0, i = 0; p < n; p++, i += 4) {
                // 2. same place, same pixel -> the yellow folder's pixel (premultiplied)
                double sa = s[i + 3] / 255.0, ba = b[i + 3] / 255.0, ya = y[i + 3] / 255.0;
                double d = Math.Abs(s[i + 3] - b[i + 3]);
                for (int c = 0; c < 3; c++) d = Math.Max(d, Math.Abs(s[i + c] * sa - b[i + c] * ba));
                double t = Math.Min(1, Math.Max(0, (d - 10) / 40.0));
                wPos[p] = 1 - t * t * (3 - 2 * t);
                for (int c = 0; c < 3; c++) pos[p * 4 + c] = y[i + c] * ya + (s[i + c] * sa - b[i + c] * ba);
                pos[p * 4 + 3] = y[i + 3] + (s[i + 3] - b[i + 3]);
                // 3. colour table, on straight colour
                double raw = 0;
                wCol[p] = s[i + 3] > 8 ? Map(s, i, mapped, out raw) : 0;
                wRaw[p] = raw;
                for (int c = 0; c < 3; c++) col[p * 3 + c] = mapped[c];
            }

            // Inside a picture: pixels that cannot reach the icon's outside without
            // crossing a non-folder colour (a globe's rim encloses its sea and land).
            int r = Math.Max(1, W / 128);
            var wall = new bool[n];
            for (int p = 0; p < n; p++) {
                if (s[p * 4 + 3] <= 8 || wRaw[p] >= 0.5) continue;
                int px = p % W, py = p / W;
                for (int dy = -r; dy <= r; dy++) for (int dx = -r; dx <= r; dx++) {
                    int qx = px + dx, qy = py + dy;
                    if (qx >= 0 && qy >= 0 && qx < W && qy < H) wall[qy * W + qx] = true;
                }
            }
            var outside = new bool[n]; var q2 = new int[n]; int h2 = 0, t2 = 0;
            for (int p = 0; p < n; p++) {
                int px = p % W, py = p / W;
                if ((px == 0 || py == 0 || px == W - 1 || py == H - 1) && !wall[p]) { outside[p] = true; q2[t2++] = p; }
            }
            while (h2 < t2) {
                int p = q2[h2++]; int px = p % W, py = p / W;
                int[] nb2 = { px > 0 ? p - 1 : -1, px < W - 1 ? p + 1 : -1, py > 0 ? p - W : -1, py < H - 1 ? p + W : -1 };
                foreach (int q in nb2) if (q >= 0 && !outside[q] && !wall[q]) { outside[q] = true; q2[t2++] = q; }
            }
            // An enclosed area that is nearly all folder colour is folder seen through
            // a gap in the picture (inside a padlock's shackle, between note stems).
            var hole = new int[n]; for (int p = 0; p < n; p++) hole[p] = -1;
            var holeIsFolder = new System.Collections.Generic.List<bool>();
            for (int p0 = 0; p0 < n; p0++) {
                if (outside[p0] || wall[p0] || hole[p0] >= 0) continue;
                int id = holeIsFolder.Count, h3 = 0, t3 = 0, total = 0, folderish = 0;
                hole[p0] = id; q2[t3++] = p0;
                while (h3 < t3) {
                    int p = q2[h3++]; int px = p % W, py = p / W;
                    total++; if (wCol[p] >= 0.5) folderish++;
                    int[] nb3 = { px > 0 ? p - 1 : -1, px < W - 1 ? p + 1 : -1, py > 0 ? p - W : -1, py < H - 1 ? p + W : -1 };
                    foreach (int q in nb3) if (q >= 0 && hole[q] < 0 && !outside[q] && !wall[q]) { hole[q] = id; q2[t3++] = q; }
                }
                holeIsFolder.Add(folderish >= 0.75 * total);
            }
            var inPicture = new bool[n];
            for (int p = 0; p < n; p++) {
                if (outside[p] || wall[p] || holeIsFolder[hole[p]]) continue;
                int px = p % W, py = p / W;
                for (int dy = -r; dy <= r; dy++) for (int dx = -r; dx <= r; dx++) {
                    int qx = px + dx, qy = py + dy;
                    if (qx >= 0 && qy >= 0 && qx < W && qy < H) inPicture[qy * W + qx] = true;
                }
            }
            for (int p = 0; p < n; p++) if (inPicture[p]) { wCol[p] = 0; wRaw[p] = 0; wPos[p] = 0; }

            // Only folder-blue that joins the folder body counts: blue patches
            // inside a picture (a globe, a ball) form their own small regions.
            var comp = new int[n]; for (int p = 0; p < n; p++) comp[p] = -1;
            var sizes = new System.Collections.Generic.List<int>();
            var queue = new int[n];
            for (int p0 = 0; p0 < n; p0++) {
                if (comp[p0] >= 0 || wCol[p0] < 0.5) continue;
                int id = sizes.Count, head = 0, tail = 0, count = 0;
                comp[p0] = id; queue[tail++] = p0;
                while (head < tail) {
                    int p = queue[head++]; count++;
                    int px = p % W, py = p / W;
                    int[] nb = { px > 0 ? p - 1 : -1, px < W - 1 ? p + 1 : -1, py > 0 ? p - W : -1, py < H - 1 ? p + W : -1 };
                    foreach (int q in nb) if (q >= 0 && comp[q] < 0 && wCol[q] >= 0.5) { comp[q] = id; queue[tail++] = q; }
                }
                sizes.Add(count);
            }
            int largest = 0; foreach (int c in sizes) largest = Math.Max(largest, c);
            var keep = new bool[n];
            for (int p = 0; p < n; p++) if (comp[p] >= 0 && sizes[comp[p]] >= Math.Max(4, largest / 10)) keep[p] = true;
            // A table colour the saturation window refused still counts when it lies
            // between kept folder pixels above and below: the dark line along the
            // folder stripe. A globe's blue has globe, not folder, above or below.
            int reach = Math.Max(2, W / 32);
            var sandwiched = new bool[n];
            for (int p = 0; p < n; p++) {
                if (keep[p] || inPicture[p] || wRaw[p] < 0.5) continue;
                int px = p % W, py = p / W; bool up = false, down = false;
                for (int k = 1; k <= reach; k++) {
                    if (py - k >= 0 && keep[p - k * W]) up = true;
                    if (py + k < H && keep[p + k * W]) down = true;
                }
                if (up && down) { sandwiched[p] = true; wCol[p] = wRaw[p]; }
            }
            for (int p = 0; p < n; p++) if (sandwiched[p]) keep[p] = true;
            // Blue specks of the folder's grain left inside recoloured areas: give
            // them the colour shift of the recoloured pixels around them.
            var speck = new bool[n]; var shift = new double[n * 3];
            for (int p = 0, i = 0; p < n; p++, i += 4) {
                if (keep[p] || inPicture[p] || s[i + 3] <= 8) continue;
                int mx = Math.Max(s[i + 2], Math.Max(s[i + 1], s[i])), mn = Math.Min(s[i + 2], Math.Min(s[i + 1], s[i]));
                if (mx == mn) continue;
                double hue;
                if (mx == s[i]) hue = 240 + 60.0 * (s[i + 2] - s[i + 1]) / (mx - mn);
                else if (mx == s[i + 1]) hue = 120 + 60.0 * (s[i] - s[i + 2]) / (mx - mn);
                else hue = (360 + 60.0 * (s[i + 1] - s[i]) / (mx - mn)) % 360;
                if (hue < 190 || hue > 240 || (mx - mn) / (double)mx < 0.15) continue;
                int px = p % W, py = p / W, total = 0, kept = 0; double[] sum = new double[3];
                for (int dy = -2; dy <= 2; dy++) for (int dx = -2; dx <= 2; dx++) {
                    int qx = px + dx, qy = py + dy;
                    if (qx < 0 || qy < 0 || qx >= W || qy >= H || (dx == 0 && dy == 0)) continue;
                    int q = qy * W + qx; if (s[q * 4 + 3] <= 8) continue;
                    total++;
                    if (!keep[q] || wCol[q] < 0.5) continue;
                    kept++;
                    for (int c = 0; c < 3; c++) sum[c] += col[q * 3 + c] - s[q * 4 + c];
                }
                if (total > 0 && kept >= 0.6 * total) {
                    speck[p] = true;
                    for (int c = 0; c < 3; c++) shift[p * 3 + c] = sum[c] / kept;
                }
            }
            for (int p = 0; p < n; p++) if (speck[p]) {
                keep[p] = true; wCol[p] = 1;
                for (int c = 0; c < 3; c++) col[p * 3 + c] = Math.Min(255, Math.Max(0, s[p * 4 + c] + shift[p * 3 + c]));
            }
            // The older folder drawing is horizontal bands: a row has one folder
            // colour all the way across. Small leftover pieces of a row that match
            // its recoloured colour (the stripe's ends beside a picture) follow it.
            for (int py = 0; py < H; py++) {
                var rs = new System.Collections.Generic.List<int>[3];
                for (int c = 0; c < 3; c++) rs[c] = new System.Collections.Generic.List<int>();
                double[] rshift = new double[3]; int rk = 0;
                for (int px = 0; px < W; px++) {
                    int p = py * W + px;
                    if (!keep[p] || wCol[p] < 0.5 || s[p * 4 + 3] < 230) continue;
                    rk++;
                    for (int c = 0; c < 3; c++) { rs[c].Add(s[p * 4 + c]); rshift[c] += col[p * 3 + c] - s[p * 4 + c]; }
                }
                if (rk < Math.Max(3, W / 8)) continue;
                int[] med = new int[3];
                for (int c = 0; c < 3; c++) { rs[c].Sort(); med[c] = rs[c][rs[c].Count / 2]; rshift[c] /= rk; }
                for (int px = 0; px < W; px++) {
                    int p = py * W + px;
                    if (keep[p] || inPicture[p] || s[p * 4 + 3] <= 8) continue;
                    int dmax = 0;
                    for (int c = 0; c < 3; c++) dmax = Math.Max(dmax, Math.Abs(s[p * 4 + c] - med[c]));
                    if (dmax > 14) continue;
                    keep[p] = true; wCol[p] = 1;
                    for (int c = 0; c < 3; c++) col[p * 3 + c] = Math.Min(255, Math.Max(0, s[p * 4 + c] + rshift[c]));
                }
            }
            var near = new bool[n];   // let anti-aliased edge pixels next to kept ones follow
            for (int p = 0; p < n; p++) {
                if (!keep[p]) continue;
                int px = p % W, py = p / W;
                for (int dy = -1; dy <= 1; dy++) for (int dx = -1; dx <= 1; dx++) {
                    int qx = px + dx, qy = py + dy;
                    if (qx >= 0 && qy >= 0 && qx < W && qy < H) near[qy * W + qx] = true;
                }
            }

            int seen = 0, changed = 0;
            for (int p = 0, i = 0; p < n; p++, i += 4) {
                double sa = s[i + 3] / 255.0;
                double wc = (keep[p] || (near[p] && comp[p] < 0)) ? wCol[p] : 0;
                double[] op = new double[4];
                for (int c = 0; c < 3; c++) {
                    double colour = ((1 - wc) * s[i + c] + wc * col[p * 3 + c]) * sa;
                    op[c] = wPos[p] * pos[p * 4 + c] + (1 - wPos[p]) * colour;
                }
                op[3] = wPos[p] * pos[p * 4 + 3] + (1 - wPos[p]) * s[i + 3];
                for (int c = 0; c < 4; c++) op[c] = Math.Min(255, Math.Max(0, op[c]));
                double oa = op[3] / 255.0;
                for (int c = 0; c < 3; c++) o[i + c] = (byte)(oa > 0 ? Math.Min(255, Math.Round(op[c] / oa)) : 0);
                o[i + 3] = (byte)Math.Round(op[3]);
                if (s[i + 3] > 8) { seen++; if (Math.Max(wPos[p], wc) > 0.5) changed++; }
            }
            using (var R = new Bitmap(S.Width, S.Height, PixelFormat.Format32bppArgb)) {
                var d2 = R.LockBits(new Rectangle(0, 0, R.Width, R.Height), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
                Marshal.Copy(o, 0, d2.Scan0, o.Length);
                R.UnlockBits(d2);
                R.Save(outPath, ImageFormat.Png);
            }
            return seen == 0 ? 0 : (double)changed / seen;
        }
    }
}
'@
$sizes = 16, 22, 32, 48, 64, 128, 256
# Real Oxygen drawings to convert, as context/name.
$icons = @(
    'mimetypes/inode-directory', 'places/user-home', 'places/folder-activities', 'places/folder-bookmark',
    'places/folder-development', 'places/folder-documents', 'places/folder-downloads', 'places/folder-favorites',
    'places/folder-games', 'places/folder-html', 'places/folder-image',
    'places/folder-important', 'places/folder-locked', 'places/folder-network', 'places/folder-print',
    'places/folder-remote', 'places/folder-sound', 'places/folder-tar', 'places/folder-temp', 'places/folder-txt',
    'places/folder-video'
)
# Other names that Oxygen links to those drawings. Each needs its own file
# here, or the lookup would find Oxygen's blue one first.
$aliases = [ordered]@{
    'places/folder'             = 'mimetypes/inode-directory'
    'places/folder-cloud'       = 'places/folder-network'
    'places/folder-dropbox'     = 'places/folder-network'
    'places/folder-gdrive'      = 'places/folder-network'
    'places/folder-onedrive'    = 'places/folder-network'
    'places/folder-owncloud'    = 'places/folder-network'
    'places/folder-download'    = 'places/folder-downloads'
    'places/folder-images'      = 'places/folder-image'
    'places/folder-picture'     = 'places/folder-image'
    'places/folder-pictures'    = 'places/folder-image'
    'places/folder-music'       = 'places/folder-sound'
    'places/folder-public'      = 'places/folder-remote'
    'places/folder-publicshare' = 'places/folder-remote'
    'places/folder-script'      = 'places/folder-development'
    'places/folder-text'        = 'places/folder-txt'
    'places/folder-videos'      = 'places/folder-video'
    'places/folder_html'        = 'places/folder-html'
}

function Resolve-OxygenPng([string]$path) {
    # git on Windows checks symlinks out as small text files holding the target
    for ($n = 0; $n -lt 5; $n++) {
        $bytes = [IO.File]::ReadAllBytes($path)
        if ($bytes.Length -ge 4 -and $bytes[1] -eq 0x50 -and $bytes[2] -eq 0x4E -and $bytes[3] -eq 0x47) { return $path }
        $path = [IO.Path]::GetFullPath((Join-Path (Split-Path $path) ([Text.Encoding]::UTF8.GetString($bytes).Trim())))
    }
    throw "link loop: $path"
}

if (Test-Path $Out) { Remove-Item -Recurse -Force $Out }
foreach ($s in $sizes) {
    $dir = "${s}x${s}"
    [FolderSwap]::Learn((Resolve-OxygenPng (Join-Path $Oxygen "$dir/mimetypes/inode-directory.png")), (Resolve-OxygenPng (Join-Path $Oxygen "$dir/places/folder-yellow.png")))
}
$report = @()
foreach ($s in $sizes) {
    $dir = "${s}x${s}"
    $blue = Resolve-OxygenPng (Join-Path $Oxygen "$dir/mimetypes/inode-directory.png")
    $yellow = Resolve-OxygenPng (Join-Path $Oxygen "$dir/places/folder-yellow.png")
    foreach ($icon in $icons) {
        $src = Join-Path $Oxygen "$dir/$icon.png"
        if (-not (Test-Path $src)) { continue }
        $dst = Join-Path $Out "$dir/$icon.png"
        New-Item -ItemType Directory -Force (Split-Path $dst) | Out-Null
        $m = [FolderSwap]::Swap((Resolve-OxygenPng $src), $blue, $yellow, [IO.Path]::GetFullPath($dst))
        $report += [pscustomobject]@{ Size = $s; Icon = $icon; Changed = [math]::Round($m, 2) }
    }
    foreach ($a in $aliases.Keys) {
        $from = Join-Path $Out "$dir/$($aliases[$a]).png"
        if (Test-Path $from) { Copy-Item $from (Join-Path $Out "$dir/$a.png") }
    }
}

# index.theme
# apps/ holds icons added by hand (the Firefox logo); this script keeps them.
$dirs = foreach ($s in $sizes) { foreach ($c in 'apps', 'places', 'mimetypes') { if (Test-Path (Join-Path $Out "${s}x${s}/$c")) { "${s}x${s}/$c" } } }
$sb = New-Object Text.StringBuilder
[void]$sb.AppendLine('[Icon Theme]')
[void]$sb.AppendLine('Name=WindBlows')
[void]$sb.AppendLine('Comment=Oxygen with Windows 7 style yellow folders')
[void]$sb.AppendLine('Inherits=oxygen,breeze,hicolor')
[void]$sb.AppendLine('Example=folder')
[void]$sb.AppendLine('DisplayDepth=32')
# Lets KDE recolour the monochrome Breeze icons this theme inherits (tray,
# toolbars) to the text colour of whatever they sit on: white on the taskbar.
[void]$sb.AppendLine('FollowsColorScheme=true')
[void]$sb.AppendLine('Directories=' + ($dirs -join ','))
# Each folder covers every size from just above the next smaller one up to its
# own, so any size asked for is an exact match here (and only ever scaled
# down). With Type=Fixed, KDE takes an exact match from an inherited theme
# first, so at sizes like 80 or 96 px Breeze's scalable blue folder won.
$owned = @($sizes | Where-Object { Test-Path (Join-Path $Out "${_}x${_}") })
foreach ($d in $dirs) {
    $size = [int]($d -split 'x')[0]
    $ctx = if ($d -like '*/places') { 'Places' } elseif ($d -like '*/apps') { 'Applications' } else { 'MimeTypes' }
    $i = [array]::IndexOf($owned, $size)
    $min = if ($i -le 0) { 1 } else { $owned[$i - 1] + 1 }
    $max = if ($i -eq $owned.Count - 1) { 1024 } else { $size }
    [void]$sb.AppendLine('')
    [void]$sb.AppendLine("[$d]")
    [void]$sb.AppendLine("Size=$size")
    [void]$sb.AppendLine("Context=$ctx")
    [void]$sb.AppendLine('Type=Scalable')
    [void]$sb.AppendLine("MinSize=$min")
    [void]$sb.AppendLine("MaxSize=$max")
}
[IO.File]::WriteAllText((Join-Path $Out 'index.theme'), $sb.ToString().Replace("`r`n", "`n"), (New-Object Text.UTF8Encoding $false))
Copy-Item (Join-Path $Oxygen 'LICENSES/LGPL-3.0-or-later.txt') (Join-Path $Out 'LICENSE-LGPL-3.0-or-later.txt')
[IO.File]::WriteAllText((Join-Path $Out 'README'), ("WindBlows icon theme: recoloured folder icons from the Oxygen icon theme`n" +
    "(KDE, https://invent.kde.org/frameworks/oxygen-icons), LGPL-3.0-or-later.`n" +
    "Made by tools/make-folder-icons.ps1 from Oxygen's own yellow folder.`n" +
    "Everything else comes from Oxygen, which this theme inherits.`n`n" +
    "apps/firefox.png and apps/org.mozilla.firefox.png are the Firefox logo`n" +
    "(the 2009 design), a trademark of the Mozilla Foundation, used only to`n" +
    "mark Firefox itself. They are not covered by the LGPL. Source: art/firefox.png.`n"), (New-Object Text.UTF8Encoding $false))

$report | Sort-Object Changed | Select-Object -First 25 | Format-Table -AutoSize | Out-String -Width 120
