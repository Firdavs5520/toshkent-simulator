#!/usr/bin/env python3
"""Yer teksturalarini noldan yasaydi (o'zimizniki, CC0): lyoss tuproq, quruq o't + tuproq, o't.

Har biri 1024x1024, chok-siz takrorlanadi (hamma filtr wrap), albedo + normal_gl + roughness.
O'yin shaderi (osm_city._ground_mat) teksturaning o'rtacha rangini oladi va undan faqat yorug'lik tafsilotini,
shuning uchun bu yerda asosiy ish: real o'lchamli shakl (tile 3.5 m = 3.4 mm/piksel) va normal.

    python3 tools/textures/ground_tex.py assets/textures [--seed N] [--size 1024]
"""
import argparse
import os

import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.spatial import cKDTree

OUT = 1024
S = 2048  # 2x da chiziladi, keyin kichraytiriladi (barg chetlari silliq)
MM = 3500.0 / S  # mm bir pikselda (u1 = wp / 3.5 m)


def fbm(rng, octaves, s=S):
    """Chok-siz fraktal shovqin: [(sigma_px, og'irlik), ...] -> 0..1."""
    out = np.zeros((s, s), np.float32)
    for sg, w in octaves:
        n = ndimage.gaussian_filter(rng.standard_normal((s, s)).astype(np.float32), sg, mode="wrap")
        out += w * n / (n.std() + 1e-6)
    out -= out.min()
    return out / (out.max() + 1e-6)


def voronoi_edge(rng, n, s=S, warp=0.0):
    """Chok-siz Voronoi: chegaragacha masofa (piksel); warp > 0 chiziqlarni egri qiladi."""
    p = rng.random((n, 2)) * s
    tiles = np.concatenate([p + np.array([dx, dy]) * s for dx in (-1, 0, 1) for dy in (-1, 0, 1)])
    tree = cKDTree(tiles)
    yy, xx = np.mgrid[0:s, 0:s]
    wx = (fbm(rng, [(40, 1.0), (10, 0.4)], s) - 0.5) * warp
    wy = (fbm(rng, [(40, 1.0), (10, 0.4)], s) - 0.5) * warp
    q = np.stack([(xx + wx).ravel(), (yy + wy).ravel()], 1).astype(np.float32)
    d, _ = tree.query(q, k=2)
    return (d[:, 1] - d[:, 0]).reshape(s, s).astype(np.float32) * 0.5


def stones(rng, h, col, n, rmin_mm, rmax_mm, cmin, cmax, s=S):
    """Yumaloq toshlar: balandlikka gumbaz, rangga o'z rangi (chetida tuproqqa aralashadi)."""
    yy, xx = np.mgrid[0:s, 0:s]
    for _ in range(n):
        r = rng.uniform(rmin_mm, rmax_mm) / MM
        cx, cy = rng.random(2) * s
        ex = rng.uniform(0.6, 1.0)
        a = rng.uniform(0, np.pi)
        R = int(r + 3)
        x0, y0 = int(cx) - R, int(cy) - R
        ix = (np.arange(x0, x0 + 2 * R + 1)) % s
        iy = (np.arange(y0, y0 + 2 * R + 1)) % s
        lx = np.arange(x0, x0 + 2 * R + 1) - cx
        ly = np.arange(y0, y0 + 2 * R + 1) - cy
        LX, LY = np.meshgrid(lx, ly)
        u = (LX * np.cos(a) + LY * np.sin(a)) / r
        v = (-LX * np.sin(a) + LY * np.cos(a)) / (r * ex)
        th = np.arctan2(v, u)
        ph = rng.random(3) * 6.283
        wob = 1.0 + 0.22 * np.sin(3 * th + ph[0]) + 0.12 * np.sin(5 * th + ph[1]) + 0.07 * np.sin(8 * th + ph[2])
        d2 = (u * u + v * v) / (wob * wob)
        m = d2 < 1.0
        if not m.any():
            continue
        dome = np.sqrt(np.clip(1.0 - d2, 0, 1)) * r * 0.55
        sub_h = h[np.ix_(iy, ix)]
        sub_c = col[np.ix_(iy, ix)]
        c = (cmin + (cmax - cmin) * rng.random()).astype(np.float32)
        # yuqori-chapdan yorug'lik: tosh bir tomoni ochroq (yaqindan hajm ko'rinsin)
        tone = 1.0 + 0.10 * (rng.random(dome.shape) - 0.5) + 0.18 * np.clip(-(LX + LY) / (r * 1.4), -1, 1) * np.sqrt(np.clip(1 - d2, 0, 1))
        edge = np.clip((1.0 - d2) * 4.0, 0, 1)[..., None]
        ao = np.clip((d2 - 1.0) / 0.8, 0, 1)
        ring = (d2 >= 1.0) & (d2 < 1.8)
        sub_c[:] = np.where(ring[..., None], sub_c * (0.8 + 0.2 * ao[..., None]), sub_c)
        sub_c[:] = np.where(m[..., None], sub_c * (1 - edge) + (c * tone[..., None]) * edge, sub_c)
        sub_h[:] = np.where(m, np.maximum(sub_h, dome + sub_h.mean()), sub_h)
        h[np.ix_(iy, ix)] = sub_h
        col[np.ix_(iy, ix)] = sub_c


def blades(rng, h, col, n, len_mm, w_px, palette, lean, z0=0.0, s=S):
    """O't barglari: egilgan chiziqlar, balandlik uchiga qarab o'sadi, oxirgisi ustida."""
    L = rng.uniform(*len_mm, n) / MM
    ang = rng.uniform(0, 2 * np.pi, n) if lean is None else rng.normal(lean, 0.9, n)
    bend = rng.normal(0, 0.6, n)
    x = rng.random(n) * s
    y = rng.random(n) * s
    ci = rng.integers(0, len(palette), n)
    shade = rng.uniform(0.75, 1.15, n)
    zb = z0 + rng.random(n) * 2.0
    k = 14
    t = np.linspace(0, 1, k, dtype=np.float32)
    for wo in range(-(w_px // 2), w_px - w_px // 2):
        a = ang[:, None] + bend[:, None] * t[None, :]
        px = x[:, None] + np.cumsum(np.cos(a) * (L[:, None] / k), 1)
        py = y[:, None] + np.cumsum(np.sin(a) * (L[:, None] / k), 1)
        px = px + wo * -np.sin(ang)[:, None]
        py = py + wo * np.cos(ang)[:, None]
        taper = np.broadcast_to(t[None, :] < (1.0 - abs(wo) / max(w_px, 1) * 0.8), (n, k))
        hz = zb[:, None] + t[None, :] * L[:, None] * 0.35
        ix = (px.astype(np.int32) % s)[taper]
        iy = (py.astype(np.int32) % s)[taper]
        hv = hz[taper]
        cb = (palette[ci] * shade[:, None])[:, None, :] * (0.7 + 0.45 * t)[None, :, None]
        cv = np.broadcast_to(cb, (n, k, 3))[taper]
        order = np.argsort(hv)  # baland nuqta oxirida yoziladi = ustida
        ix, iy, hv, cv = ix[order], iy[order], hv[order], cv[order]
        cur = h[iy, ix]
        up = hv > cur
        h[iy[up], ix[up]] = hv[up]
        col[iy[up], ix[up]] = cv[up]


def normal_gl(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * strength
    n = np.stack([-dx, dy, np.ones_like(h)], -1)  # OpenGL: +Y yuqoriga (rasm qatori pastga oshadi)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return (n * 0.5 + 0.5)


def down(a):
    """2x2 o'rtacha (S -> OUT)."""
    f = a.shape[0] // OUT
    return a.reshape(OUT, f, OUT, f, *a.shape[2:]).mean((1, 3))


# Shader (osm_city._ground_mat) ranglari shu o'rtacha (chiziqli) rangga sozlangan: yangi tekstura ham shu o'rtachada,
# o'zgaradigan narsa faqat tafsilot. contrast = yorug'lik farqini o'rtachadan kuchaytirish.
MEAN = {"ground_packed_dirt": (0.166, 0.107, 0.055), "ground_dry_grass_dirt": (0.175, 0.119, 0.052),
        "ground_grass": (0.023, 0.062, 0.004)}


def save(out, name, col, h, rough, strength, contrast=1.0):
    col, h, rough = down(col), down(h), down(np.broadcast_to(rough, h.shape).astype(np.float32))
    m = col.reshape(-1, 3).mean(0)
    lum = col.mean(2, keepdims=True) / m.mean()
    col = (col / np.maximum(lum, 1e-4)) * (1.0 + (lum - 1.0) * contrast)
    col = col / col.reshape(-1, 3).mean(0) * np.array(MEAN[name], np.float32)
    d = os.path.join(out, name)
    os.makedirs(d, exist_ok=True)
    Image.fromarray((np.clip(col, 0, 1) ** (1 / 2.2) * 255 + 0.5).astype(np.uint8)).save(f"{d}/{name}_albedo.png")
    Image.fromarray((normal_gl(h, strength) * 255 + 0.5).astype(np.uint8)).save(f"{d}/{name}_normal_gl.png")
    Image.fromarray((np.clip(rough, 0, 1) * 255 + 0.5).astype(np.uint8)).save(f"{d}/{name}_roughness.png")


def soil(rng, base, dark):
    """Lyoss tuproq: ko'p o'lchamli shovqin, mayda donalar, sayoz yoriqlar (chiziqli rang = sRGB^2.2)."""
    f = fbm(rng, [(120, 1.0), (36, 0.6), (10, 0.35), (2.4, 0.25)])
    grain = fbm(rng, [(1.0, 1.0)])
    e = voronoi_edge(rng, 30, warp=90.0)
    crack = np.clip(1.0 - e / 2.5, 0, 1) * np.clip((fbm(rng, [(50, 1.0)]) - 0.5) * 6.0, 0, 1)
    h = f * 6.0 + grain * 1.2 - crack * 3.0
    t = np.clip(f * 1.1 - 0.05 + (grain - 0.5) * 0.25, 0, 1)[..., None]
    col = base * (1 - t) + dark * t
    col = col * (1.0 - 0.25 * crack[..., None])
    return h.astype(np.float32), col.astype(np.float32), crack


def lin(c):
    return (np.array(c, np.float32) / 255.0) ** 2.2


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("out")
    ap.add_argument("--seed", type=int, default=17)
    a = ap.parse_args()
    rng = np.random.default_rng(a.seed)

    # 1. Qattiq lyoss tuproq (hovli, yo'l chetlari): mayda shag'al, siyrak yirik tosh, sayoz yoriq
    h, col, crack = soil(rng, lin((176, 160, 136)), lin((132, 116, 96)))
    stones(rng, h, col, 9000, 1.5, 5.0, lin((140, 128, 110)), lin((196, 184, 164)))
    stones(rng, h, col, 260, 6.0, 18.0, lin((118, 108, 94)), lin((182, 170, 150)))
    save(a.out, "ground_packed_dirt", col, h, 0.93 - 0.08 * (h > 6.5) + 0.04 * crack, 0.9, 1.8)

    # 2. Quruq o't + tuproq (qarovsiz yer): tuproq ustida siyrak somon tuplar
    h, col, crack = soil(rng, lin((168, 150, 124)), lin((126, 108, 86)))
    stones(rng, h, col, 3000, 1.5, 4.5, lin((140, 128, 110)), lin((190, 178, 158)))
    tuft = fbm(rng, [(60, 1.0), (16, 0.4)])
    straw = np.array([lin((196, 176, 120)), lin((170, 150, 98)), lin((150, 140, 96)), lin((128, 122, 84))])
    hb = np.full_like(h, -1e9)
    cb = col.copy()
    blades(rng, hb, cb, 60000, (20, 70), 3, straw, None, z0=8.0)
    m = (hb > 0) & (tuft > 0.48)
    h = np.where(m, hb, h)
    col = np.where(m[..., None], cb, col)
    save(a.out, "ground_dry_grass_dirt", col, h, np.where(m, 0.86, 0.94), 0.8)

    # 3. O't (park, gazon): zich barglar, orasida tuproq, bir oz sarg'aygan barg
    h, col, _ = soil(rng, lin((110, 96, 72)), lin((80, 68, 50)))
    h *= 0.3
    green = np.array([lin((78, 112, 46)), lin((60, 96, 38)), lin((96, 126, 56)), lin((52, 84, 34)),
                      lin((118, 132, 64)), lin((150, 140, 80))])
    blades(rng, h, col, 260000, (25, 80), 4, green, None, z0=2.0)
    patch = fbm(rng, [(80, 1.0), (20, 0.5)])[..., None]
    col = col * (0.88 + 0.24 * patch)
    save(a.out, "ground_grass", col, h, 0.82 + 0.1 * (h < 3), 0.7)
    print("ok", a.out)


if __name__ == "__main__":
    main()
