# teri g'ovaklari uchun takrorlanuvchi normal xarita (o'zimiz yasaymiz)
import numpy as np
from PIL import Image
N = 512; rng = np.random.default_rng(7)
h = np.zeros((N, N), np.float32)
for s, a in [(4, 0.25), (16, 0.5), (64, 1.0), (160, 0.6)]:
    f = np.fft.fft2(rng.standard_normal((N, N)))
    ky, kx = np.meshgrid(np.fft.fftfreq(N), np.fft.fftfreq(N), indexing="ij")
    k = np.sqrt(kx**2 + ky**2) * N
    g = np.exp(-((k - s) ** 2) / (2 * (s * 0.35) ** 2))
    h += a * np.real(np.fft.ifft2(f * g)).astype(np.float32)
pits = np.real(np.fft.ifft2(np.fft.fft2((rng.random((N, N)) > 0.985).astype(np.float32)) * np.exp(-(np.sqrt(kx**2+ky**2)*N/90)**2)))
h = h / h.std() - 2.5 * pits / pits.std()
gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.08; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.08
n = np.stack([-gx, -gy, np.ones_like(h)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8)).save("/home/claude/toshkent-simulator/assets/people/hero_mh/skin_pores_n.png")
r = np.clip(0.5 + h * 0.06, 0, 1)
Image.fromarray((r * 255).astype(np.uint8)).save("/home/claude/toshkent-simulator/assets/people/hero_mh/skin_rough.png")
