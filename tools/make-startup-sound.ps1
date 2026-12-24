<#
  Synthesises the WindBlows startup chime (original; no samples) into
  system_files/usr/share/sounds/windblows/windblows-startup.wav.

  About 6 seconds: an airy rising whoosh, a warm pad that swells in, a short
  climb of bell tones, then a wider chord that resolves and rings out through
  a simple reverb. 44.1 kHz, 16-bit stereo.

  Run from Windows PowerShell:  powershell -File tools/make-startup-sound.ps1
#>
param([string]$Out = "")
$ErrorActionPreference = "Stop"
if (-not $Out) { $Out = Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) "..\system_files\usr\share\sounds\windblows\windblows-startup.wav" }
$Out = [IO.Path]::GetFullPath($Out)
New-Item -ItemType Directory -Force (Split-Path $Out) | Out-Null

Add-Type -TypeDefinition @'
using System;
using System.IO;

public static class Chime {
    const int Rate = 44100;
    static double Mtof(double m) { return 440.0 * Math.Pow(2, (m - 69) / 12.0); }

    // Attack-hold-release envelope, smooth (raised cosine) edges.
    static double Env(double t, double start, double attack, double hold, double release) {
        double x = t - start;
        if (x < 0) return 0;
        if (x < attack) return 0.5 - 0.5 * Math.Cos(Math.PI * x / attack);
        x -= attack;
        if (x < hold) return 1;
        x -= hold;
        if (x < release) return 0.5 + 0.5 * Math.Cos(Math.PI * x / release);
        return 0;
    }

    public static double Render(string path, double seconds) {
        int n = (int)(seconds * Rate);
        var L = new double[n]; var R = new double[n];
        var rng = new Random(1995 * 7 + 1);

        // 1. Pad: two chords, each voice two slightly detuned saws (soft,
        //    band-limited by summing a few harmonics), panned apart.
        double[][] chords = {
            new double[] { 41, 48, 53, 57, 60, 64 },          // F2 C3 F3 A3 C4 E4  (Fmaj7)
            new double[] { 38, 45, 50, 53, 57, 62, 64 },      // D2 A2 D3 F3 A3 D4 E4  (Dm add9)
        };
        double[] chordStart = { 0.15, 2.35 };
        double[] chordLen = { 2.6, 3.4 };
        for (int c = 0; c < chords.Length; c++) {
            for (int v = 0; v < chords[c].Length; v++) {
                double f = Mtof(chords[c][v]);
                double pan = (v % 2 == 0 ? -0.35 : 0.35) * (0.5 + 0.5 * v / chords[c].Length);
                for (int d = 0; d < 2; d++) {
                    double det = f * (d == 0 ? 0.9985 : 1.0015);
                    double ph0 = rng.NextDouble() * 2 * Math.PI;
                    int s0 = (int)(chordStart[c] * Rate), s1 = Math.Min(n, (int)((chordStart[c] + chordLen[c] + 2.0) * Rate));
                    for (int i = s0; i < s1; i++) {
                        double t = (double)i / Rate;
                        double e = Env(t, chordStart[c], c == 0 ? 1.4 : 0.5, chordLen[c] - (c == 0 ? 1.4 : 0.5), c == 0 ? 0.9 : 2.0);
                        if (e == 0) continue;
                        double ph = 2 * Math.PI * det * t + ph0, sig = 0;
                        for (int h = 1; h <= 6; h++) sig += Math.Sin(h * ph) / (h * h * 0.8 + 0.2);   // mellow
                        sig *= e * 0.020 * (v == 0 ? 1.4 : 1.0);
                        L[i] += sig * (1 - pan); R[i] += sig * (1 + pan);
                    }
                }
            }
        }

        // 2. Whoosh: noise through a resonant low-pass whose cutoff rises.
        {
            double lp1 = 0, lp2 = 0, bp = 0;
            for (int i = 0; i < (int)(2.2 * Rate) && i < n; i++) {
                double t = (double)i / Rate;
                double cutoff = 300 + 5200 * Math.Pow(Math.Min(1, t / 1.6), 2);
                double g = 2 * Math.Sin(Math.PI * cutoff / Rate), q = 0.35;
                double x = rng.NextDouble() * 2 - 1;
                lp1 += g * bp; double hp = x - lp1 - q * bp; bp += g * hp;   // state-variable filter
                lp2 += 0.2 * (lp1 - lp2);
                double e = Env(t, 0.0, 1.3, 0.1, 0.8) * 0.10;
                double sweep = Math.Sin(Math.PI * Math.Min(1, t / 2.2));
                L[i] += bp * e * (0.7 + 0.3 * sweep); R[i] += bp * e * (1.0 - 0.3 * sweep);
            }
        }

        // 3. Bells: FM tones (carrier : modulator 1 : 3.5), climbing, then a
        //    final pair over the resolution.
        double[] bellNote = { 72, 76, 79, 81, 84, 88, 86, 81 };
        double[] bellTime = { 0.55, 0.72, 0.89, 1.06, 1.23, 1.55, 2.40, 2.55 };
        for (int b = 0; b < bellNote.Length; b++) {
            double f = Mtof(bellNote[b]), t0 = bellTime[b];
            double pan = Math.Sin(b * 1.7) * 0.6;
            double amp = b < 6 ? 0.055 + 0.006 * b : 0.07;
            int s0 = (int)(t0 * Rate), s1 = Math.Min(n, s0 + (int)(3.2 * Rate));
            for (int i = s0; i < s1; i++) {
                double t = (double)(i - s0) / Rate;
                double index = 2.2 * Math.Exp(-t * 6.0);
                double env = (1 - Math.Exp(-t * 400)) * Math.Exp(-t * (b < 6 ? 1.6 : 0.9));
                double sig = Math.Sin(2 * Math.PI * f * t + index * Math.Sin(2 * Math.PI * f * 3.5 * t));
                sig += 0.25 * Math.Sin(2 * Math.PI * f * 2.0 * t) * Math.Exp(-t * 3);
                sig *= env * amp;
                L[i + 0] += sig * (1 - pan); R[i] += sig * (1 + pan);
            }
        }

        // 4. Reverb: four combs and two all-passes per side (Schroeder).
        double[] wetL = Reverb(L, new int[] { 1557, 1617, 1491, 1422 }, 0.84);
        double[] wetR = Reverb(R, new int[] { 1580, 1640, 1514, 1445 }, 0.84);
        double peak = 0;
        for (int i = 0; i < n; i++) {
            L[i] = 0.72 * L[i] + 0.38 * wetL[i];
            R[i] = 0.72 * R[i] + 0.38 * wetR[i];
            double fade = Env((double)i / Rate, 0, 0.005, seconds - 0.6, 0.595);   // clean ends
            L[i] *= fade; R[i] *= fade;
            peak = Math.Max(peak, Math.Max(Math.Abs(L[i]), Math.Abs(R[i])));
        }
        double gain = Math.Pow(10, -3.0 / 20) / peak;   // peak at -3 dBFS

        using (var w = new BinaryWriter(File.Create(path))) {
            int bytes = n * 4;
            w.Write("RIFF".ToCharArray()); w.Write(36 + bytes); w.Write("WAVE".ToCharArray());
            w.Write("fmt ".ToCharArray()); w.Write(16); w.Write((short)1); w.Write((short)2);
            w.Write(Rate); w.Write(Rate * 4); w.Write((short)4); w.Write((short)16);
            w.Write("data".ToCharArray()); w.Write(bytes);
            for (int i = 0; i < n; i++) {
                w.Write((short)Math.Round(Math.Max(-1, Math.Min(1, L[i] * gain)) * 32767));
                w.Write((short)Math.Round(Math.Max(-1, Math.Min(1, R[i] * gain)) * 32767));
            }
        }
        return gain;
    }

    static double[] Reverb(double[] x, int[] combs, double fb) {
        int n = x.Length; var y = new double[n];
        foreach (int d in combs) {
            var buf = new double[d]; int k = 0; double damp = 0;
            for (int i = 0; i < n; i++) {
                double o = buf[k];
                damp = o * 0.6 + damp * 0.4;            // high-frequency damping
                buf[k] = x[i] + damp * fb;
                y[i] += o * 0.25;
                k = (k + 1) % d;
            }
        }
        foreach (int d in new int[] { 556, 441 }) {
            var buf = new double[d]; int k = 0;
            for (int i = 0; i < n; i++) {
                double b = buf[k], o = -y[i] + b;
                buf[k] = y[i] + b * 0.5;
                y[i] = o;
                k = (k + 1) % d;
            }
        }
        return y;
    }
}
'@

$gain = [Chime]::Render($Out, 6.2)
"Wrote $Out ({0:N0} bytes, gain {1:N2})" -f (Get-Item $Out).Length, $gain
