# amb_wind/wind.ogg: own synthesized high-altitude wind loop (30 s, seamless), numpy + ffmpeg.
import numpy as np, subprocess, sys
SR = 44100; D = 30.0; n = int(SR * D); rng = np.random.default_rng(7)
def colored(n, alpha):                     # 1/f^alpha noise via FFT, periodic -> loops without a seam
    X = np.fft.rfft(rng.standard_normal(n)); f = np.fft.rfftfreq(n, 1 / SR); f[0] = 1
    X /= f ** (alpha / 2); X[f < 30] = 0; X[f > 5000] *= np.exp(-(f[f > 5000] - 5000) / 1500)
    x = np.fft.irfft(X, n); return x / np.abs(x).max()
def gust(n, seed_off):                     # slow periodic gust envelope (sum of whole-cycle sines)
    t = np.arange(n) / n; g = np.zeros(n)
    for k, a in ((1, .5), (2, .3), (3, .25), (5, .15), (7, .1)):
        g += a * np.sin(2 * np.pi * k * t + rng.random() * 6.28 + seed_off)
    return 0.55 + 0.45 * g / np.abs(g).max()
body = colored(n, 1.6); whistle = colored(n, 0.6)
L = body * gust(n, 0) + 0.25 * whistle * gust(n, 1) ** 3
R = np.roll(body, SR // 3) * gust(n, 2) + 0.25 * np.roll(whistle, SR // 5) * gust(n, 3) ** 3
mix = np.stack([L, R], 1); mix /= np.abs(mix).max() * 1.2
pcm = (mix * 32767).astype('<i2').tobytes()
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 's16le', '-ar', str(SR), '-ac', '2', '-i', '-',
                '-ar', '44100', '-c:a', 'libvorbis', '-q:a', '4', sys.argv[1]], input=pcm, check=True)
print('ok', sys.argv[1])
