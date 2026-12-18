# Toshkent Simulator main theme "Toshkent oqshomi": own synthesized piece (dutor, nay, doira, strings pad).
# numpy + ffmpeg only. Output: theme_main.ogg (stereo 44.1 kHz). Seeded -> deterministic.
import numpy as np, subprocess, sys
SR = 44100; BPM = 84.0; E = 60.0 / BPM / 2.0          # one eighth in seconds
rng = np.random.default_rng(84)
NOTE = {'C':0,'Db':1,'D':2,'Eb':3,'E':4,'F':5,'F#':6,'G':7,'Ab':8,'A':9,'Bb':10,'B':11}
def midi(n):                                         # "F#4" -> 66
    return 12 * (int(n[-1]) + 1) + NOTE[n[:-1]]
def hz(m): return 440.0 * 2 ** ((m - 69) / 12.0)

BARS = 36
N = int(BARS * 8 * E * SR) + SR * 4
L = np.zeros(N); R = np.zeros(N)
def add(sig, t, pan=0.0, gain=1.0):
    i = int(t * SR); j = min(N, i + len(sig))
    if j <= i: return
    s = sig[:j - i] * gain
    L[i:j] += s * np.sqrt(0.5 * (1 - pan)); R[i:j] += s * np.sqrt(0.5 * (1 + pan))

def dutor(f, dur, vel=1.0):                          # plucked 2-string lute: additive partials, upper ones die faster
    n = int((dur + 1.2) * SR); t = np.arange(n) / SR
    s = np.zeros(n)
    for k in range(1, 12):
        fk = f * k * (1 + 0.0004 * k * k)
        if fk > 9000: break
        a = (1.0 / k) * (0.6 if k % 2 == 0 else 1.0) * np.sin(np.pi * k * 0.18)
        s += a * np.exp(-t * (1.6 + 0.9 * k)) * np.sin(2 * np.pi * fk * t + rng.random() * 6.28)
    s += 0.3 * np.exp(-t * 2.2) * np.sin(2 * np.pi * f * 1.003 * t)   # second string, slightly detuned
    s *= np.minimum(1.0, t / 0.003)
    rel = np.clip((dur + 1.2 - t) / 0.3, 0, 1)
    return s * rel * vel * 0.32

def nay(f0, f1, dur, vel=1.0):                       # breathy end-blown flute, glides f0->f1 in the first 12 %
    n = int((dur + 0.25) * SR); t = np.arange(n) / SR
    g = np.clip(t / max(0.06, dur * 0.12), 0, 1)
    f = f0 * (f1 / f0) ** g
    vib = 1 + 0.006 * np.sin(2 * np.pi * 5.2 * t) * np.clip((t - 0.25) / 0.4, 0, 1)
    ph = 2 * np.pi * np.cumsum(f * vib) / SR
    s = np.sin(ph) + 0.18 * np.sin(2 * ph) + 0.06 * np.sin(3 * ph)
    br = rng.standard_normal(n); br = np.convolve(br, np.ones(24) / 24, 'same')
    s += br * 0.18 * (0.6 + 0.4 * np.sin(ph))
    env = np.clip(t / 0.09, 0, 1) * np.clip((dur + 0.25 - t) / 0.25, 0, 1)
    return s * env * vel * 0.16

def doira(kind, vel=1.0):                            # frame drum: dum (low), tak (rim), jingle (zil)
    n = int(0.7 * SR); t = np.arange(n) / SR
    if kind == 'D':
        f = 62 + 70 * np.exp(-t * 30); ph = 2 * np.pi * np.cumsum(f) / SR
        s = np.sin(ph) * np.exp(-t * 7) + 0.25 * rng.standard_normal(n) * np.exp(-t * 60)
        return s * vel * 0.55
    if kind == 'T':
        s = rng.standard_normal(n); s = s - np.convolve(s, np.ones(4) / 4, 'same')
        s = s * np.exp(-t * 45) + 0.4 * np.sin(2 * np.pi * 410 * t) * np.exp(-t * 30)
        return s * vel * 0.22
    s = rng.standard_normal(n); s = s - np.convolve(s, np.ones(3) / 3, 'same')
    s *= np.exp(-t * 14) * (0.6 + 0.4 * np.sin(2 * np.pi * 31 * t) ** 2)
    return s * vel * 0.035

def pad(fs, dur):                                    # soft string pad: band-limited detuned saws (additive, no aliasing)
    n = int((dur + 1.5) * SR); t = np.arange(n) / SR
    s = np.zeros(n)
    for f in fs:
        for d in (-0.004, 0.0045):
            for k in range(1, 9):
                s += np.sin(2 * np.pi * f * (1 + d) * k * t + rng.random() * 6.28) / k * (1.0 if k < 4 else 0.5)
    env = np.clip(t / 1.2, 0, 1) * np.clip((dur + 1.5 - t) / 1.5, 0, 1)
    return s * env * 0.018

# --- score. Maqom-flavoured D (Hijaz colour: D Eb F# G A Bb C). 1 token = 1 eighth; '-' hold, '.' rest.
def parse(line, bar0):
    out = []; tok = line.split(); i = 0
    while i < len(tok):
        if tok[i] in '.-': i += 1; continue
        j = i + 1
        while j < len(tok) and tok[j] == '-': j += 1
        out.append((bar0 * 8 + i, j - i, midi(tok[i]))); i = j
    return out

A = [  # dutor melody, 8 bars
 "D5 - C5 Bb4 A4 - G4 A4", "Bb4 A4 G4 F#4 G4 - - .",
 "A4 Bb4 C5 Bb4 A4 G4 F#4 G4", "A4 - - - . . G4 A4",
 "D5 - Eb5 D5 C5 Bb4 A4 Bb4", "C5 Bb4 A4 G4 A4 - F#4 G4",
 "Eb4 F#4 G4 A4 Bb4 A4 G4 F#4", "G4 - - - D4 - - .",
]
B = [  # nay melody, 8 bars (longer notes)
 "A5 - - - - - G5 -", "F#5 - G5 - A5 - - -",
 "Bb5 - - A5 G5 - F#5 -", "G5 - - - - - . .",
 "D6 - - - C6 - Bb5 -", "A5 - Bb5 - A5 - G5 -",
 "F#5 - - - Eb5 - D5 -", "D5 - - - - - - .",
]
INTRO_NAY = ["A4 - - - - - - -", "Bb4 - A4 - G4 - - -", "F#4 - - - G4 - A4 -", "D4 - - - - - - -"]
CHORD = {0: ['D3', 'A3', 'D4'], 1: ['G2', 'D3', 'G3'], 2: ['C3', 'G3', 'Eb4'], 3: ['D3', 'A3', 'F#4']}
PROG = [0, 0, 1, 1, 2, 2, 3, 3]

def place(lines, bar0, inst, pan, gain, octave=0):
    notes = []
    for b, ln in enumerate(lines): notes += parse(ln, bar0 + b)
    for k, (st, du, m) in enumerate(notes):
        m += 12 * octave; t = st * E
        if inst == 'dutor':
            add(dutor(hz(m), du * E, 0.85 + 0.3 * rng.random()), t, pan, gain)
        else:
            prev = notes[k - 1][2] + 12 * octave if k else m
            add(nay(hz(prev if abs(prev - m) <= 2 else m), hz(m), du * E), t, pan, gain)

def drone(bar0, bars, gain=1.0):                     # dutor open-string strums on every beat, accented on 1
    for b in range(bars):
        for q in range(4):
            t = ((bar0 + b) * 8 + q * 2) * E
            add(dutor(hz(midi('D3')), E * 1.6, 0.9 if q == 0 else 0.5), t, -0.25, gain * 0.7)
            add(dutor(hz(midi('A3')), E * 1.6, 0.6 if q == 0 else 0.35), t + 0.012, -0.25, gain * 0.6)

DOIRA = "D . T T D T . T"                            # usul (8 eighths)
def drums(bar0, bars, full=True):
    for b in range(bars):
        for i, k in enumerate(DOIRA.split()):
            t = ((bar0 + b) * 8 + i) * E + rng.normal(0, 0.004)
            if k == 'D': add(doira('D'), t, 0.15)
            elif k == 'T' and full: add(doira('T', 0.7 + 0.4 * rng.random()), t, 0.25)
            if full and i % 2 == 1: add(doira('J', 0.6), t, 0.35)

def pads(bar0, bars, gain=1.0):
    for b in range(0, bars, 2):
        c = CHORD[PROG[(b // 1) % 8]]
        add(pad([hz(midi(x)) for x in c], 2 * 8 * E), (bar0 + b) * 8 * E, 0.0, gain)

# form: intro 4 | A 8 | B 8 | A' 8 | tail 4 + 4 (loop seam)
pads(0, 4, 0.8); place(INTRO_NAY, 0, 'nay', 0.2, 0.9)
drone(4, 8); drums(4, 8, full=False); place(A, 4, 'dutor', 0.1, 1.0); pads(4, 8, 0.6)
drone(12, 8); drums(12, 8); place(B, 12, 'nay', 0.2, 1.0); place(A[1::2] * 2, 12, 'dutor', -0.1, 0.45); pads(12, 8, 1.0)
drone(20, 8); drums(20, 8); place(A, 20, 'dutor', 0.1, 1.0); place(B, 20, 'nay', 0.25, 0.55, octave=-1); pads(20, 8, 1.0)
drone(28, 4, 0.8); drums(28, 4, full=False); pads(28, 8, 0.8); place(INTRO_NAY, 28, 'nay', 0.2, 0.8)

# reverb: convolve with a short stereo room tail (decaying noise), FFT
def reverb(x, seed):
    r = np.random.default_rng(seed); n = int(2.4 * SR); t = np.arange(n) / SR
    ir = r.standard_normal(n) * np.exp(-t * 2.6); ir = np.convolve(ir, np.ones(8) / 8, 'same'); ir[0] = 0
    m = 1 << int(np.ceil(np.log2(len(x) + n)))
    y = np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m)[:len(x)]
    return y / np.abs(ir).sum() * 18
L2 = L + 0.28 * reverb(L, 1); R2 = R + 0.28 * reverb(R, 2)
end = int(BARS * 8 * E * SR)
mix = np.stack([L2[:end], R2[:end]], 1)
mix[:int(0.02 * SR)] *= np.linspace(0, 1, int(0.02 * SR))[:, None]
mix[-int(1.5 * SR):] *= np.linspace(1, 0, int(1.5 * SR))[:, None]
mix /= np.max(np.abs(mix)) * 1.12
pcm = (mix * 32767).astype('<i2').tobytes()
out = sys.argv[1]
subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 's16le', '-ar', str(SR), '-ac', '2', '-i', '-',
                '-af', 'loudnorm=I=-18:TP=-1.5', '-ar', '44100', '-c:a', 'libvorbis', '-q:a', '5', out], input=pcm, check=True)
print('ok', out, round(end / SR, 1), 's')
