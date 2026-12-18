#!/usr/bin/env python3
"""Shayxontohur o't xaritasi: qayerda 3D o't tuplari o'sadi (zichlik) va qanchalik quruq.

assets/city/tashkent.city dan o'qiydi -> assets/city/shx_grass.bin (gzip):
  f32 x0, z0, cell, 0; i32 nx, nz; keyin nx*nz uchlik u8 (zichlik, quruqlik, yer sathi), qator = z.
  Yer sathi: B / 255 * 0.2 - 0.2 m = Terrain.h ga qo'shimcha (osm_city: ochiq yer -TERR_SAG, maydonlar
  -TERR_SAG*0.66 + Y_AREA, turar joy Y_AREA - 0.02), mayda narsalar yer ichida qolmasin/havoda turmasin.
O'tsiz: yo'l + trotuar (+1.5 m zaxira), binolar (+0.8 m), suv, avtoturargoh, sport, maydon, piyoda yo'lkalar, devorlar.

    python3 tools/osm/build_grass_mask.py
"""
import gzip
import struct
import json

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

SRC = "assets/city/tashkent.city"
OUT = "assets/city/shx_grass.bin"
RECT = (900.0 - 300, 500.0 - 300, 900.0 + 3800 + 300, 500.0 + 3200 + 300)  # osm_city.SHX.grow(300)
CELL = 1.0

# (zichlik, quruqlik) area turi / sub-turi bo'yicha; ochiq yer (hech qaysi area emas) = BASE
BASE = (0.55, 0.75)
KIND = {
    ("park", "lawn"): (0.15, 0.15), ("park", "wild"): (1.0, 0.45), ("park", ""): (0.7, 0.3),
    ("residential", ""): (0.3, 0.7), ("campus", ""): (0.45, 0.4), ("cemetery", ""): (0.9, 0.55),
    ("island", ""): (0.8, 0.5), ("site", ""): (0.25, 0.9), ("industrial", ""): (0.3, 0.85),
    ("parking", ""): (0.0, 0.0), ("sport", ""): (0.0, 0.0), ("plaza", ""): (0.0, 0.0), ("water", ""): (0.0, 0.0),
}


def lv(y):
    return int(round((y + 0.2) / 0.2 * 255))


def load():
    b = gzip.open(SRC).read()
    n = struct.unpack("<I", b[:4])[0]
    J = json.loads(b[4:4 + n])
    F = np.frombuffer(b[4 + n:], np.float32)
    return J, F


def pts(F, on):
    o, n = on
    return F[2 * o:2 * o + 2 * n].reshape(-1, 2)


def main():
    J, F = load()
    x0, z0, x1, z1 = RECT
    nx, nz = int((x1 - x0) / CELL), int((z1 - z0) / CELL)

    def px(p):
        return [((x - x0) / CELL, (z - z0) / CELL) for x, z in p]

    dens = Image.new("L", (nx, nz), int(BASE[0] * 255))
    dry = Image.new("L", (nx, nz), int(BASE[1] * 255))
    lev = Image.new("L", (nx, nz), lv(-0.15))
    dd, dr, dl = ImageDraw.Draw(dens), ImageDraw.Draw(dry), ImageDraw.Draw(lev)
    inr = lambda p: (p[:, 0].max() > x0 and p[:, 0].min() < x1 and p[:, 1].max() > z0 and p[:, 1].min() < z1)
    # katta area avval, kichigi ustidan (park ichidagi gazon/sport ustun)
    areas = [a for a in J["areas"] if a["pts"][1] >= 3]
    areas.sort(key=lambda a: -a["pts"][1])
    for a in areas:
        p = pts(F, a["pts"])
        if not inr(p):
            continue
        v = KIND.get((a["k"], a.get("s", "")), KIND.get((a["k"], ""), BASE))
        dd.polygon(px(p), fill=int(v[0] * 255))
        dr.polygon(px(p), fill=int(v[1] * 255))
        dl.polygon(px(p), fill=lv(-0.15 * 0.66 + 0.04 - (0.02 if a["k"] == "residential" else 0.0)))
    block = Image.new("L", (nx, nz), 0)
    bd = ImageDraw.Draw(block)
    for b in J["buildings"]:
        p = pts(F, b[0])
        if len(p) >= 3 and inr(p):
            bd.polygon(px(p), fill=255)
    block = ndimage.binary_dilation(np.asarray(block) > 0, iterations=1)
    road = Image.new("L", (nx, nz), 0)
    rd = ImageDraw.Draw(road)
    for e in J["edges"]:
        p = pts(F, e["pts"])
        if len(p) < 2 or not inr(p):
            continue
        w = (int(e["f"]) + int(e["bk"])) * float(e["lw"]) + float(e["med"]) + 2 * float(e["sw"]) + 3.0
        rd.line(px(p), fill=255, width=max(1, int(round(w / CELL))), joint="curve")
        for q in px(p):
            r = w / CELL / 2
            rd.ellipse((q[0] - r, q[1] - r, q[0] + r, q[1] + r), fill=255)
    for j in J["junctions"]:
        p = pts(F, j["poly"])
        if len(p) >= 3 and inr(p):
            rd.polygon(px(p), fill=255)
    for l in J["lines"]:
        if l["k"] not in ("foot", "water", "priv", "wall", "fence", "mwall", "rail"):
            continue
        p = pts(F, l["pts"])
        if len(p) < 2 or not inr(p):
            continue
        w = {"foot": 2.5, "water": 18.0, "priv": 7.0, "rail": 6.0}.get(l["k"], 1.0) + float(l.get("w", 0.0)) * (l["k"] == "water")
        rd.line(px(p), fill=255, width=max(1, int(round(w / CELL))), joint="curve")
    D = np.asarray(dens).astype(np.float32)
    D[block | (np.asarray(road) > 0)] = 0
    # chetlar yumshoq: tuplar yo'l/bino chetiga yaqinlashganda siyraklashadi
    D = ndimage.gaussian_filter(D, 1.0)
    D[block | (np.asarray(road) > 0)] = 0
    # yo'l chetidagi 0-4 m: chang, tuz, tepilgan joy -> o't quruqroq (31); bino tagidagi soyada emas
    dist = ndimage.distance_transform_edt(np.asarray(road) == 0) * CELL
    R = np.asarray(dry).astype(np.float32)
    R = np.maximum(R, np.minimum(255.0, R + 140.0 * np.clip(1.0 - (dist - 0.5) / 3.5, 0.0, 1.0)))
    out = np.stack([D.astype(np.uint8), R.astype(np.uint8), np.asarray(lev)], -1)
    hdr = struct.pack("<ffffii", x0, z0, CELL, 0.0, nx, nz)
    with gzip.open(OUT, "wb", 6) as f:
        f.write(hdr + out.tobytes())
    Image.fromarray(out[..., 0]).resize((nx // 4, nz // 4)).save("/tmp/shx_grass_preview.png")
    print("ok", OUT, nx, nz, "o't ulushi %.2f" % (D > 20).mean())


if __name__ == "__main__":
    main()
