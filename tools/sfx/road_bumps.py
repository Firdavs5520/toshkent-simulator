"""O'z ovozlarimiz: chuqurga tushgan g'ildirak (road_bump) va lyuk qopqog'i "taq" (manhole_clank). numpy sintez."""
import numpy as np, wave, sys, os
SR = 22050
def save(path, x):
    x = np.clip(x / (np.abs(x).max() + 1e-9) * 0.9, -1, 1)
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())
def env(t, a, d): return np.minimum(t / a, 1.0) * np.exp(-t / d)
root = sys.argv[1]
for i, seed in enumerate((3, 7, 11)):
    r = np.random.default_rng(seed); t = np.arange(int(SR * 0.45)) / SR
    f0 = 55 + 15 * r.random()
    thud = np.sin(2 * np.pi * f0 * t * (1 + 0.6 * np.exp(-t / 0.03))) * env(t, 0.002, 0.07)
    noise = r.standard_normal(t.size); noise = np.convolve(noise, np.ones(12) / 12, "same") * env(t, 0.001, 0.025)
    rattle = r.standard_normal(t.size) * env(t - 0.06, 0.003, 0.05) * (t > 0.06) * 0.25   # osma/kuzov tiqillashi
    save(os.path.join(root, "road_bump", "b%03d.wav" % i), thud + 0.5 * noise + rattle)
    t = np.arange(int(SR * 0.7)) / SR
    parts = [(620, 0.18), (1540, 0.12), (2730, 0.07), (3900, 0.04)]
    clank = sum(np.sin(2 * np.pi * f * (1 + 0.02 * r.random()) * t) * np.exp(-t / d) * (1 / (k + 1)) for k, (f, d) in enumerate(parts))
    lift = sum(np.sin(2 * np.pi * f * 1.01 * (t - 0.09)) * np.exp(-(t - 0.09) / d) * (t > 0.09) * 0.5 / (k + 1) for k, (f, d) in enumerate(parts))  # orqa g'ildirak
    thud = np.sin(2 * np.pi * 70 * t) * env(t, 0.002, 0.04)
    save(os.path.join(root, "manhole_clank", "m%03d.wav" % i), 0.6 * clank + 0.4 * lift + thud)
