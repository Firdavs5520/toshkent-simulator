"""Hand-painted shop signs for the building kit (our own art, drawn with PIL; fonts are the game's OFL fonts).
Output assets/bldkit/signs.png: 24 rows of 1024x128, one sign each (board ratio 8:1). The kit's shop modules
pick a row per instance in scripts/shaders/bldkit_sign.gdshader. Text is drawn left-to-right in image space,
which the shop board maps to the viewer's left-to-right (checked in-game: never mirrored).

usage: python tools/bldkit/signs.py
"""
import math

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, RH, ROWS = 1024, 128, 24
FONTS = "assets/fonts/"

# (text, small line, background, paint, border, font)
SIGNS = [   # invented shop names (no real brands): name, what they sell
    ("BARAKA", "oziq-ovqat  ·  har kuni 7:00 - 23:00", (196, 40, 32), (250, 240, 214), (250, 206, 70), "Oswald-600.ttf"),
    ("NON", "issiq tandir non", (236, 188, 74), (110, 46, 20), (110, 46, 20), "Unbounded.ttf"),
    ("SOMSAXONA", "tandir somsa  ·  choy", (28, 92, 150), (250, 246, 232), (246, 196, 60), "Barlow-700.ttf"),
    ("SHIFO", "dorixona  ·  24 soat", (238, 242, 236), (22, 128, 70), (22, 128, 70), "Barlow-700.ttf"),
    ("BOG'BON", "meva-sabzavot  ·  yangi hosil", (36, 120, 58), (255, 236, 120), (250, 250, 240), "BarlowCondensed-700.ttf"),
    ("USTA RUSTAM", "sartaroshxona  ·  erkaklar, bolalar", (30, 30, 36), (236, 236, 230), (190, 40, 40), "Oswald-600.ttf"),
    ("QASSOB", "go'sht  ·  mol  ·  qo'y  ·  tovuq", (150, 30, 34), (248, 236, 220), (248, 236, 220), "Unbounded.ttf"),
    ("UY-RO'ZG'OR", "xo'jalik mollari  ·  hammasi bor", (64, 70, 140), (250, 220, 90), (250, 250, 246), "BarlowCondensed-700.ttf"),
    ("MOBIL USTA", "telefon tuzatish  ·  aksessuarlar", (20, 40, 70), (90, 220, 230), (90, 220, 230), "BarlowCondensed-700.ttf"),
    ("LAZZAT", "kafe  ·  milliy taomlar", (120, 40, 24), (250, 210, 120), (250, 210, 120), "Unbounded.ttf"),
    ("GULCHEHRA", "go'zallik saloni", (236, 196, 210), (140, 30, 80), (140, 30, 80), "Oswald-600.ttf"),
    ("KUMUSH", "zargarlik  ·  tuzatish", (40, 40, 46), (230, 200, 120), (230, 200, 120), "Unbounded.ttf"),
    ("TEZ FOTO", "hujjatga rasm  ·  nusxa  ·  print", (250, 214, 40), (30, 30, 30), (30, 30, 30), "Barlow-700.ttf"),
    ("BOLAJON", "o'yinchoqlar  ·  bolalar kiyimi", (60, 150, 210), (255, 240, 90), (240, 80, 80), "Unbounded.ttf"),
    ("ATLAS", "mato  ·  ikat  ·  adras", (110, 30, 110), (250, 220, 90), (60, 180, 200), "Oswald-600.ttf"),
    ("OYDIN MARKET", "24/7  ·  oziq-ovqat", (14, 110, 120), (250, 250, 240), (250, 200, 60), "BarlowCondensed-700.ttf"),
    ("KABOBXONA", "shashlik  ·  lag'mon  ·  osh", (60, 34, 20), (250, 160, 60), (250, 160, 60), "Oswald-600.ttf"),
    ("QANDOLAT", "tort  ·  pishiriq  ·  shirinliklar", (250, 236, 220), (170, 60, 90), (170, 60, 90), "Unbounded.ttf"),
    ("KITOBLAR", "darsliklar  ·  kanselyariya", (30, 80, 50), (240, 236, 220), (220, 180, 80), "Barlow-700.ttf"),
    ("ELEKTRO UY", "maishiy texnika  ·  kafolat bilan", (24, 60, 150), (250, 250, 250), (250, 120, 30), "BarlowCondensed-700.ttf"),
    ("POYABZAL", "oyoq kiyim  ·  tuzatish", (90, 60, 40), (240, 226, 200), (240, 226, 200), "Oswald-600.ttf"),
    ("GULLAR", "guldasta  ·  to'yga bezak", (250, 250, 246), (200, 40, 90), (60, 150, 60), "Unbounded.ttf"),
    ("DILSHOD AKA", "mini market  ·  non, sut, tuxum", (200, 90, 30), (255, 246, 220), (255, 246, 220), "Oswald-600.ttf"),
    ("KOMPYUTER", "internet  ·  print  ·  o'yinlar", (36, 36, 48), (120, 230, 120), (120, 230, 120), "Barlow-700.ttf"),
]


def brush_noise(rng, w, h, base, amount):
    """Painted-board look: horizontal brush strokes + low-frequency fade."""
    a = np.zeros((h, w, 3), np.float32) + np.array(base, np.float32)
    rows = rng.normal(0, 1, (h, 1)).astype(np.float32)
    rows = np.convolve(rows[:, 0], np.ones(5) / 5, mode="same")[:, None]
    streak = rng.normal(0, 1, (h, w // 16)).astype(np.float32)
    streak = np.repeat(streak, 16, axis=1)[:, :w]
    lowx = np.interp(np.arange(w), np.linspace(0, w, 7), rng.normal(0, 1, 7))[None, :]
    a += (rows * 6 + streak * 3 + lowx * 7)[..., None] * amount
    return a


def wobbly_text(img, text, font_path, size, color, box, rng, spacing=0.0):
    """Hand-lettered: each glyph gets a little rotation, baseline jitter and scale jitter."""
    font = ImageFont.truetype(FONTS + font_path, size)
    x0, y0, x1, y1 = box
    widths = [font.getbbox(ch)[2] - font.getbbox(ch)[0] if ch != " " else size * 0.3 for ch in text]
    total = sum(widths) + spacing * size * (len(text) - 1)
    scale = min(1.0, (x1 - x0) / max(1.0, total))
    if scale < 1.0:
        font = ImageFont.truetype(FONTS + font_path, int(size * scale))
        size = int(size * scale)
        widths = [font.getbbox(ch)[2] - font.getbbox(ch)[0] if ch != " " else size * 0.3 for ch in text]
        total = sum(widths) + spacing * size * (len(text) - 1)
    x = x0 + ((x1 - x0) - total) / 2
    asc = font.getbbox("H")
    cy = (y0 + y1) / 2
    for ch, wch in zip(text, widths):
        if ch != " ":
            g = Image.new("L", (int(size * 1.6), int(size * 1.6)), 0)
            gd = ImageDraw.Draw(g)
            bb = font.getbbox(ch)
            gd.text((size * 0.3 - bb[0], size * 0.3 - asc[1]), ch, font=font, fill=255)
            g = g.rotate(rng.uniform(-3.0, 3.0), resample=Image.BICUBIC, center=(size * 0.3 + wch / 2, size * 0.3 + (asc[3] - asc[1]) / 2))
            # slightly uneven paint coverage
            arr = np.asarray(g).astype(np.float32) / 255.0
            arr *= np.clip(0.88 + rng.normal(0, 0.06, arr.shape), 0, 1)
            g = Image.fromarray((arr * 255).astype(np.uint8))
            yy = cy - (asc[3] - asc[1]) / 2 + rng.uniform(-2.0, 2.0)
            img.paste(Image.new("RGB", g.size, color), (int(x - size * 0.3), int(yy - size * 0.3)), g)
        x += wch + spacing * size


def make_sign(k, rng):
    text, sub, bg, paint, border, font = SIGNS[k]
    a = brush_noise(rng, W, RH, bg, 1.0)
    img = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(img)
    # painted border, a little uneven
    for i in range(2):
        o = 7 + i * 2
        d.rounded_rectangle((o, o, W - 1 - o, RH - 1 - o), radius=10, outline=border, width=3 - i)
    # small ornament dots each side (hand-painted)
    for s in (0, 1):
        cx = 46 if s == 0 else W - 46
        for j in range(6):
            ang = j * math.pi / 3
            d.ellipse((cx + 14 * math.cos(ang) - 4, RH / 2 + 14 * math.sin(ang) - 4, cx + 14 * math.cos(ang) + 4, RH / 2 + 14 * math.sin(ang) + 4), fill=border)
        d.ellipse((cx - 6, RH / 2 - 6, cx + 6, RH / 2 + 6), fill=paint)
    wobbly_text(img, text, font, 74, paint, (96, 6, W - 96, 88), rng, spacing=0.06)
    wobbly_text(img, sub, "Barlow-600.ttf", 24, paint, (200, 86, W - 200, 112), rng, spacing=0.02)
    # weathering: sun fade toward the top, dust at the bottom, a few chips of paint
    arr = np.asarray(img).astype(np.float32)
    yy = np.linspace(0, 1, RH)[:, None, None]
    arr = arr * (0.94 + 0.06 * yy) + (1 - yy) * 10
    arr = arr * (1 - 0.18 * np.clip((yy - 0.75) / 0.25, 0, 1)) + np.array([60, 50, 38]) * 0.18 * np.clip((yy - 0.75) / 0.25, 0, 1)
    for _ in range(18):
        x, y, r = rng.integers(0, W), rng.integers(0, RH), rng.integers(1, 4)
        yy0, xx0 = np.ogrid[:RH, :W]
        m = ((xx0 - x) ** 2 + ((yy0 - y) * 1.6) ** 2) < r * r
        arr[m] = arr[m] * 0.65 + 60
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8))


def main():
    rng = np.random.default_rng(31)
    out = Image.new("RGB", (W, RH * ROWS))
    for k in range(ROWS):
        sg = make_sign(k, rng)
        out.paste(sg, (0, k * RH))
    out = out.filter(ImageFilter.UnsharpMask(1, 40, 2))
    out.save("assets/bldkit/signs.png")
    print("signs.png", out.size)


if __name__ == "__main__":
    main()
