"""Mahalla (hovli) kit, modelled from scratch: steel yard gates with ornament, gate posts, and a so'ri
(raised wooden day-bed) under a grape trellis (ishkom). Same atlas + conventions as kit.py.

Module frames: x along the wall line, y up, +z = street side for gates/posts. A gate is modelled for a
2.2 m opening and 2.2 m height; the game scales it to the real opening and wall height. COLOR.a = 1 parts take
the instance colour (gate paint / wall colour), see bldkit_atlas.gdshader.

usage: /home/claude/bv/bin/python tools/bldkit/mahalla.py [-- out.glb]
"""
import math
import os
import random
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
from kit import Mod  # noqa: E402

GW, GH = 2.2, 2.2      # nominal opening and height
T = 0.05               # gate sheet thickness (both faces)
PAINT = (1, 1, 1, 1)   # takes the instance colour


def tube(m, x0, y0, x1, y1, z, w=0.05, d=0.06, col=PAINT, mat="enamel"):
    """Rectangular steel tube frame in the xy plane, centred on z."""
    m.box(x0, y0, z - d / 2, x1, y0 + w, z + d / 2, mat, col)
    m.box(x0, y1 - w, z - d / 2, x1, y1, z + d / 2, mat, col)
    m.box(x0, y0 + w, z - d / 2, x0 + w, y1 - w, z + d / 2, mat, col)
    m.box(x1 - w, y0 + w, z - d / 2, x1, y1 - w, z + d / 2, mat, col)


def rhombus(m, cx, cy, r, z, col, depth=0.012):
    """Embossed rhombus medallion on both faces of a sheet at z (front +z, back -z)."""
    for s in (1, -1):
        zf = z + s * (T / 2)
        zt = zf + s * depth
        pts = [(cx, cy - r), (cx + r * 0.75, cy), (cx, cy + r), (cx - r * 0.75, cy)]
        top = [(cx, cy - r * 0.55), (cx + r * 0.4, cy), (cx, cy + r * 0.55), (cx - r * 0.4, cy)]
        order = range(4) if s > 0 else range(3, -1, -1)
        for k in order:
            k2 = (k + 1) % 4 if s > 0 else (k - 1) % 4
            m.quad((*pts[k], zf), (*pts[k2], zf), (*top[k2], zt), (*top[k], zt), "enamel", col)
        tp = [(*p, zt) for p in top]
        m.poly(tp if s > 0 else tp[::-1], "enamel", col)


def sun(m, cx, cy, r, z, col, rays=9):
    """Half-sun with rays (very common on Tashkent gates), raised on both faces."""
    for s in (1, -1):
        zf = z + s * (T / 2 + 0.008)
        for i in range(rays):
            a0 = math.pi * (i + 0.15) / rays
            a1 = math.pi * (i + 0.85) / rays
            p = [(cx + r * 0.3 * math.cos(a0), cy + r * 0.3 * math.sin(a0)), (cx + r * math.cos(a0), cy + r * math.sin(a0)),
                 (cx + r * math.cos(a1), cy + r * math.sin(a1)), (cx + r * 0.3 * math.cos(a1), cy + r * 0.3 * math.sin(a1))]
            pts = [(x, y, zf) for x, y in p]
            m.poly(pts if s > 0 else pts[::-1], "enamel", col)
        seg = 10
        half = [(cx + r * 0.24 * math.cos(math.pi * i / seg), cy + r * 0.24 * math.sin(math.pi * i / seg), zf) for i in range(seg + 1)]
        m.poly(half if s > 0 else half[::-1], "enamel", col)


def leaf(m, x0, x1, variant, rng, wicket=False):
    """One gate leaf from x0 to x1: frame, lower sheet with ornament, top with bars or sheet."""
    y_split = GH * (0.66 if variant != 3 else 1.0)
    tube(m, x0, 0.04, x1, GH, 0.0)
    xm = (x0 + x1) / 2
    w = x1 - x0
    # sheet (both faces), slightly inset into the frame
    m.box(x0 + 0.05, 0.09, -T / 2, x1 - 0.05, y_split - 0.02, T / 2, "enamel", PAINT)
    accent = (0.82, 0.82, 0.82, 1)
    if variant == 3:
        # modern profiled sheet: vertical ribs on the street face
        for i in range(int(w / 0.11)):
            x = x0 + 0.08 + i * 0.11
            m.box(x, 0.1, T / 2, x + 0.035, GH - 0.06, T / 2 + 0.02, "enamel", (0.9, 0.9, 0.9, 1))
        return
    # horizontal stiffener across the leaf
    m.box(x0 + 0.05, y_split - 0.06, -0.035, x1 - 0.05, y_split, 0.035, "enamel", PAINT)
    # ornament on the lower sheet
    if variant == 0:
        rhombus(m, xm, y_split * 0.55, min(0.32, w * 0.3), 0.0, accent)
        for yy in (0.25, y_split - 0.22):
            for xx in (x0 + 0.2, x1 - 0.2):
                rhombus(m, xx, yy, 0.09, 0.0, accent)
    elif variant == 1:
        # raised frame panels (two per leaf)
        for (ya, yb) in ((0.2, y_split * 0.45), (y_split * 0.52, y_split - 0.12)):
            for s in (1, -1):
                z = s * (T / 2 + 0.006)
                m.box(x0 + 0.16, ya, min(z, 0) - 0.006 * (s < 0), x1 - 0.16, ya + 0.035, max(z, 0) + 0.006 * (s > 0), "enamel", accent)
                m.box(x0 + 0.16, yb - 0.035, min(z, 0) - 0.006 * (s < 0), x1 - 0.16, yb, max(z, 0) + 0.006 * (s > 0), "enamel", accent)
                m.box(x0 + 0.16, ya, min(z, 0) - 0.006 * (s < 0), x0 + 0.195, yb, max(z, 0) + 0.006 * (s > 0), "enamel", accent)
                m.box(x1 - 0.195, ya, min(z, 0) - 0.006 * (s < 0), x1 - 0.16, yb, max(z, 0) + 0.006 * (s > 0), "enamel", accent)
            rhombus(m, xm, (ya + yb) / 2, 0.08, 0.0, accent)
    else:
        sun(m, xm, 0.25, min(0.42, w * 0.38), 0.0, accent)
        rhombus(m, xm, y_split * 0.75, 0.12, 0.0, accent)
    # top part: vertical bars with rings, or closed sheet with a slot
    if variant in (0, 2):
        n = max(3, int(w / 0.14))
        for i in range(n):
            x = x0 + 0.05 + (w - 0.1) * (i + 0.5) / n
            m.box(x - 0.012, y_split, -0.012, x + 0.012, GH - 0.05, 0.012, "rail_steel", PAINT)
        # rings between the bars at mid height
        yr = (y_split + GH) / 2
        for i in range(n - 1):
            x = x0 + 0.05 + (w - 0.1) * (i + 1) / n
            seg = 6
            r = 0.05
            for k in range(seg):
                a0 = 2 * math.pi * k / seg
                m.box(x + r * math.cos(a0) - 0.008, yr + r * math.sin(a0) - 0.008, -0.006,
                      x + r * math.cos(a0) + 0.008, yr + r * math.sin(a0) + 0.008, 0.006, "rail_steel", PAINT,
                      skip=("top", "bottom", "left", "right"))
    else:
        m.box(x0 + 0.05, y_split, -T / 2, x1 - 0.05, GH - 0.05, T / 2, "enamel", PAINT)
        m.box(x0 + 0.2, GH - 0.28, T / 2, x1 - 0.2, GH - 0.25, T / 2 + 0.01, "enamel", accent)
    if wicket:
        # kalitka (small door) in this leaf: outline tube, handle, lock
        wx0, wx1 = x0 + 0.12, min(x1 - 0.12, x0 + 0.92)
        for s in (1, -1):
            z = s * (T / 2 + 0.004)
            for (a, b, c, d) in ((wx0, 0.12, wx1, 0.15), (wx0, 1.92, wx1, 1.95), (wx0, 0.12, wx0 + 0.03, 1.95), (wx1 - 0.03, 0.12, wx1, 1.95)):
                m.box(a, b, min(0, z) - 0.004, c, d, max(0, z) + 0.004, "rubber", (0.5, 0.5, 0.5, 0))
        m.box(wx1 - 0.13, 1.0, T / 2, wx1 - 0.07, 1.04, T / 2 + 0.06, "aluminium")
        m.box(wx1 - 0.13, 1.08, T / 2, wx1 - 0.08, 1.16, T / 2 + 0.02, "aluminium", (0.6, 0.55, 0.45, 0))
        m.box(wx1 - 0.13, 1.0, -T / 2 - 0.06, wx1 - 0.07, 1.04, -T / 2, "aluminium")


def m_gate(variant, opened=False):
    """opened: the right leaf swung 80 deg into the yard (-z) on its hinge, so the yard shows through (335)."""
    m = Mod("gate%d%s" % (variant, "_open" if opened else ""))
    rng = random.Random(variant)
    h = GW / 2
    leaf(m, -h, -0.01, variant, rng, wicket=True)
    i0 = len(m.v)
    leaf(m, 0.01, h, variant, rng)
    if opened:
        c, s_ = math.cos(math.radians(-80)), math.sin(math.radians(-80))
        m.v[i0:] = [(h + (x - h) * c + z * s_, y, -(x - h) * s_ + z * c) for (x, y, z) in m.v[i0:]]
    # crest over the opening: arch (variant 0/1) or straight bar with spikes (2) or tin canopy (3)
    if variant in (0, 1):
        seg = 10
        for i in range(seg):
            a0 = math.pi * i / seg
            a1 = math.pi * (i + 1) / seg
            p0 = (-h * math.cos(a0), GH + 0.28 * math.sin(a0))
            p1 = (-h * math.cos(a1), GH + 0.28 * math.sin(a1))
            # arched tube: quad strip (front, back, top)
            for z in (0.03, -0.03):
                pts = [(p0[0], p0[1] - 0.05, z), (p1[0], p1[1] - 0.05, z), (p1[0], p1[1], z), (p0[0], p0[1], z)]
                m.poly(pts if z > 0 else pts[::-1], "enamel", PAINT)
            m.quad((p0[0], p0[1], 0.03), (p1[0], p1[1], 0.03), (p1[0], p1[1], -0.03), (p0[0], p0[1], -0.03), "enamel", PAINT)
            # bars between the arch and the gate top
            xb = -h * math.cos((a0 + a1) / 2)
            yt = GH + 0.28 * math.sin((a0 + a1) / 2) - 0.05
            if yt > GH + 0.03:
                m.box(xb - 0.01, GH, -0.01, xb + 0.01, yt, 0.01, "rail_steel", PAINT)
    elif variant == 2:
        m.box(-h, GH, -0.03, h, GH + 0.05, 0.03, "enamel", PAINT)
        for i in range(12):
            x = -h + 0.1 + (GW - 0.2) * i / 11
            for s in (1, -1):
                m.poly([(x - 0.03, GH + 0.05, 0.0), (x + 0.03, GH + 0.05, 0.0), (x, GH + 0.2, 0.0)][::s], "rail_steel", PAINT)
    else:
        # small tin canopy over the gate, sloping to the street
        m.quad((-h - 0.25, GH + 0.45, -0.25), (h + 0.25, GH + 0.45, -0.25), (h + 0.25, GH + 0.22, 0.5), (-h - 0.25, GH + 0.22, 0.5),
               "corrugated", (0.55, 0.6, 0.62, 0))
        m.quad((-h - 0.25, GH + 0.22, 0.5), (h + 0.25, GH + 0.22, 0.5), (h + 0.25, GH + 0.45, -0.25), (-h - 0.25, GH + 0.45, -0.25),
               "corrugated", (0.45, 0.48, 0.5, 0))
        for s in (-1, 1):
            m.box(s * (h + 0.15) - 0.02, GH, -0.02, s * (h + 0.15) + 0.02, GH + 0.45, 0.02, "rail_steel", PAINT)
    # hinge pins and the drop bolt in the ground
    for s in (-1, 1):
        for yy in (0.35, GH - 0.35):
            m.cyl(s * (h + 0.01), yy - 0.08, yy + 0.08, 0.0, 0.025, "rail_steel", (0.4, 0.4, 0.4, 0), seg=6)
    m.box(0.04, 0.0, 0.03, 0.07, 0.4, 0.06, "rail_steel", (0.4, 0.4, 0.4, 0))
    return m


def m_gate_wood():
    """gate4: old carved wooden darvoza (o'ymakor eshik): two thick plank leaves with a moulded frame, two raised
    panels each with an eight-point star rosette, iron studs, a ring knocker, and a small carved lintel beam with
    a tin top. Natural / oiled wood colour (not the instance gate paint)."""
    m = Mod("gate4")
    WD, WDD, WDL = (0.5, 0.33, 0.2, 0), (0.36, 0.23, 0.14, 0), (0.6, 0.42, 0.26, 0)
    h = GW / 2
    for x0, x1 in ((-h, -0.01), (0.01, h)):
        m.box(x0, 0.03, -0.05, x1, GH, 0.05, "paint_brown", WD)
        for (y0, y1) in ((0.18, 1.0), (1.12, GH - 0.15)):          # raised panels on the street face
            m.box(x0 + 0.1, y0, 0.05, x1 - 0.1, y1, 0.075, "paint_brown", WDD, skip=("back",))
            m.box(x0 + 0.15, y0 + 0.05, 0.075, x1 - 0.15, y1 - 0.05, 0.09, "paint_brown", WDL, skip=("back",))
            kit.star8(m, (x0 + x1) / 2, (y0 + y1) / 2, min(x1 - x0, y1 - y0) * 0.28, 0.09, 0.11, "paint_brown", WDD)
        for yy in (0.12, 1.06, GH - 0.08):                          # iron studs on the rails
            for k in range(4):
                xx = x0 + 0.12 + (x1 - x0 - 0.24) * k / 3
                m.box(xx - 0.018, yy - 0.018, 0.05, xx + 0.018, yy + 0.018, 0.07, "rail_steel", (0.2, 0.2, 0.2, 0), skip=("back",))
        kx = x1 - 0.12 if x0 < 0 else x0 + 0.12
        m.box(kx - 0.04, 1.05, 0.09, kx + 0.04, 1.13, 0.12, "gold", (0.45, 0.36, 0.22, 0))
    # carved lintel beam + tin drip on top
    m.box(-h - 0.3, GH, -0.12, h + 0.3, GH + 0.22, 0.14, "paint_brown", WDD)
    for k in range(9):
        xx = -h - 0.2 + (GW + 0.4) * k / 8
        m.box(xx - 0.05, GH + 0.03, 0.14, xx + 0.05, GH + 0.19, 0.17, "paint_brown", WDL, skip=("back",))
    m.quad((-h - 0.35, GH + 0.22, -0.16), (h + 0.35, GH + 0.22, -0.16), (h + 0.35, GH + 0.3, 0.0), (-h - 0.35, GH + 0.3, 0.0), "corrugated", (0.55, 0.57, 0.56, 0))
    m.quad((-h - 0.35, GH + 0.3, 0.0), (h + 0.35, GH + 0.3, 0.0), (h + 0.35, GH + 0.22, 0.2), (-h - 0.35, GH + 0.22, 0.2), "corrugated", (0.55, 0.57, 0.56, 0))
    m.box(-0.05, 0.0, -0.05, 0.05, 0.03, 0.05, "steps", (0.7, 0.68, 0.64, 0))
    return m


GOLD = (0.95, 0.74, 0.36, 0)    # gilded forged ornament (zarhal kovka)


def _ribbon(m, pts, w, zf, mat, col):
    """Flat strip of width w along the 2D polyline pts, on both faces of a sheet (front +zf, back -zf)."""
    for i in range(len(pts) - 1):
        (x0, y0), (x1, y1) = pts[i], pts[i + 1]
        dx, dy = x1 - x0, y1 - y0
        ln = math.hypot(dx, dy) or 1.0
        nx, ny = -dy / ln * w / 2, dx / ln * w / 2
        q = [(x0 - nx, y0 - ny), (x1 - nx, y1 - ny), (x1 + nx, y1 + ny), (x0 + nx, y0 + ny)]
        for s in (1, -1):
            pp = [(x, y, s * zf) for x, y in q]
            m.poly(pp if s > 0 else pp[::-1], mat, col)


def _scroll(cx, cy, r, a0, turns, sx=1.0, n=18):
    """Points of a C/S scroll: spiral from radius r down to r*0.25 starting at angle a0, mirrored by sx."""
    out = []
    for i in range(n + 1):
        t = i / n
        a = a0 + t * turns * 2 * math.pi
        rr = r * (1 - 0.75 * t)
        out.append((cx + sx * rr * math.cos(a), cy + rr * math.sin(a)))
    return out


def m_gate_forged():
    """gate6: newer solid steel darvoza with gilded forged ornament (kovka): full sheet leaves in the instance
    paint, a gold inset border, a big scroll medallion per leaf, gold spears on top and gold bosses. Very common
    on rebuilt Tashkent hovlis since the 2000s."""
    m = Mod("gate6")
    h = GW / 2
    zf = T / 2 + 0.01
    for x0, x1 in ((-h, -0.01), (0.01, h)):
        tube(m, x0, 0.04, x1, GH, 0.0)
        m.box(x0 + 0.05, 0.09, -T / 2, x1 - 0.05, GH - 0.05, T / 2, "enamel", PAINT)
        xm = (x0 + x1) / 2
        w = x1 - x0
        # inset border (gold line)
        bx0, bx1, by0, by1 = x0 + 0.13, x1 - 0.13, 0.22, GH - 0.18
        _ribbon(m, [(bx0, by0), (bx1, by0), (bx1, by1), (bx0, by1), (bx0, by0)], 0.03, zf, "gold", GOLD)
        # medallion: four mirrored scrolls round a rosette
        cy = GH * 0.55
        r = min(0.4, w * 0.36)
        # stem with leaf scrolls above and below the medallion, corner scrolls in the border
        for ya, yb in ((0.75, cy - r * 1.05), (cy + r * 1.05, by1 - 0.12)):
            if yb - ya > 0.15:
                _ribbon(m, [(xm, ya), (xm, yb)], 0.022, zf, "gold", GOLD)
                k = 0
                yy = ya + 0.1
                while yy < yb - 0.05:
                    sx = 1.0 if k % 2 == 0 else -1.0
                    _ribbon(m, _scroll(xm + sx * 0.09, yy, 0.09, math.pi if sx > 0 else 0.0, 0.75, sx=1.0), 0.016, zf, "gold", GOLD)
                    yy += 0.16
                    k += 1
        for (xx, yy, a0) in ((bx0 + 0.1, by0 + 0.1, math.pi), (bx1 - 0.1, by0 + 0.1, 1.5 * math.pi), (bx1 - 0.1, by1 - 0.1, 0.0), (bx0 + 0.1, by1 - 0.1, 0.5 * math.pi)):
            _ribbon(m, _scroll(xx, yy, 0.09, a0, 0.8), 0.018, zf, "gold", GOLD)
        for sx in (1.0, -1.0):
            for sy, a0 in ((1, 0.0), (-1, math.pi)):
                pts = _scroll(xm + sx * r * 0.55, cy + sy * r * 0.5, r * 0.55, a0 if sx > 0 else math.pi - a0, 0.85, sx=1.0)
                _ribbon(m, pts, 0.022, zf, "gold", GOLD)
        ros = [(xm + 0.1 * math.cos(2 * math.pi * k / 8), cy + 0.1 * math.sin(2 * math.pi * k / 8)) for k in range(9)]
        _ribbon(m, ros, 0.03, zf, "gold", GOLD)
        # lower panel: horizontal S-scroll pair
        for sx in (1.0, -1.0):
            _ribbon(m, _scroll(xm + sx * 0.2, 0.5, 0.18, 0.5 * math.pi, 0.8, sx=sx), 0.022, zf, "gold", GOLD)
        # gold bosses at the border corners
        for xx in (bx0, bx1):
            for yy in (by0, by1):
                m.box(xx - 0.03, yy - 0.03, -zf - 0.01, xx + 0.03, yy + 0.03, zf + 0.01, "gold", GOLD)
        # spears on the top rail
        n = max(3, int(w / 0.22))
        for i in range(n):
            x = x0 + 0.08 + (w - 0.16) * (i + 0.5) / n
            m.box(x - 0.012, GH, -0.012, x + 0.012, GH + 0.16, 0.012, "rail_steel", PAINT)
            for sg in (1, -1):
                m.poly([(x - 0.035, GH + 0.16, 0.0), (x + 0.035, GH + 0.16, 0.0), (x, GH + 0.27, 0.0)][::sg], "gold", GOLD)
    # handle, lock and hinges
    m.box(0.08, 1.0, T / 2, 0.14, 1.06, T / 2 + 0.06, "gold", GOLD)
    m.box(0.08, 1.0, -T / 2 - 0.06, 0.14, 1.06, -T / 2, "gold", GOLD)
    for sg in (-1, 1):
        for yy in (0.35, GH - 0.35):
            m.cyl(sg * (h + 0.01), yy - 0.08, yy + 0.08, 0.0, 0.025, "rail_steel", (0.4, 0.4, 0.4, 0), seg=6)
    return m


def m_gate_planks():
    """gate5: plain old plank darvoza most poor or old hovlis still have: weathered vertical boards with small
    gaps, two iron straps with nail heads on the street face, Z-braces on the yard face, a hasp, and a heavy
    beam on top under a short tin drip. Own grey-brown wood colour, each board a touch different."""
    m = Mod("gate5")
    rng = random.Random(55)
    h = GW / 2
    for x0, x1 in ((-h, -0.01), (0.01, h)):
        n = 6
        bw = (x1 - x0) / n
        for k in range(n):
            g = rng.uniform(0.85, 1.08)
            col = (0.5 * g, 0.42 * g, 0.33 * g, 0)
            top = GH - rng.uniform(0.0, 0.05)
            m.box(x0 + k * bw + 0.008, 0.06, -0.025, x0 + (k + 1) * bw - 0.008, top, 0.025, "wood_boards", col)
        for yy in (0.35, GH - 0.4):                       # iron straps
            m.box(x0 + 0.04, yy - 0.035, 0.025, x1 - 0.04, yy + 0.035, 0.033, "rail_steel", (0.24, 0.2, 0.17, 0), skip=("back",))
            for k in range(5):
                xx = x0 + 0.08 + (x1 - x0 - 0.16) * k / 4
                m.box(xx - 0.012, yy - 0.012, 0.033, xx + 0.012, yy + 0.012, 0.042, "rail_steel", (0.15, 0.14, 0.13, 0), skip=("back",))
        for yy in (0.3, GH - 0.35):                       # yard-side rails + diagonal brace
            m.box(x0 + 0.03, yy - 0.06, -0.06, x1 - 0.03, yy + 0.06, -0.025, "wood_boards", (0.44, 0.36, 0.28, 0), skip=("front",))
        ya, yb = 0.36, GH - 0.41
        xa, xb = (x0 + 0.06, x1 - 0.06) if x0 < 0 else (x1 - 0.06, x0 + 0.06)
        m.poly([(xa, ya, -0.045), (xa + 0.09 * (1 if xb > xa else -1), ya, -0.045), (xb, yb, -0.045), (xb - 0.09 * (1 if xb > xa else -1), yb, -0.045)][::(-1 if xb > xa else 1)],
               "wood_boards", (0.42, 0.34, 0.27, 0))
    m.box(-0.12, 1.1, 0.025, 0.12, 1.16, 0.045, "rail_steel", (0.2, 0.2, 0.2, 0), skip=("back",))   # hasp
    m.box(-h - 0.25, GH, -0.13, h + 0.25, GH + 0.2, 0.13, "wood_boards", (0.4, 0.33, 0.26, 0))
    m.quad((-h - 0.3, GH + 0.2, -0.15), (h + 0.3, GH + 0.2, -0.15), (h + 0.3, GH + 0.27, 0.0), (-h - 0.3, GH + 0.27, 0.0), "corrugated", (0.5, 0.5, 0.48, 0))
    m.quad((-h - 0.3, GH + 0.27, 0.0), (h + 0.3, GH + 0.27, 0.0), (h + 0.3, GH + 0.2, 0.18), (-h - 0.3, GH + 0.2, 0.18), "corrugated", (0.5, 0.5, 0.48, 0))
    return m


def m_post():
    """Gate post 0.45 x 0.45 (brick, plastered, painted in the wall colour), 2.6 m nominal, with a cap."""
    m = Mod("gpost")
    H = 2.6
    m.box(-0.22, 0.0, -0.22, 0.22, H - 0.12, 0.22, "plaster", (1, 1, 1, 1), skip=("bottom",))
    m.box(-0.26, H - 0.12, -0.26, 0.26, H - 0.05, 0.26, "plaster", (0.86, 0.86, 0.86, 1), skip=("bottom",))
    m.box(-0.18, H - 0.05, -0.18, 0.18, H, 0.18, "plaster", (0.8, 0.8, 0.8, 1), skip=("bottom",))
    # plinth band
    m.box(-0.235, 0.0, -0.235, 0.235, 0.35, 0.235, "plinth", (1, 1, 1, 0), skip=("bottom", "top"))
    return m


# ------------------------------------------------------------------ street walls (paxsa / plastered hovli walls)
WL, WH, WT = 3.0, 2.6, 0.17     # nominal segment length, height, half thickness; the game scales to the line
GAS = (0.93, 0.74, 0.1, 0)
GAS_WY = 2.2                    # street gas pipe height on a 2.6 m wall
GRIME = (0.74, 0.71, 0.66, 1)


def _streak(m, x, w, y0, ln, z):
    # counter-clockwise seen from +z (front): the old order faced the wall and the streaks never showed
    m.poly([(x + w * 0.3, y0 - ln, z), (x + w * 0.7, y0 - ln, z), (x + w, y0, z), (x, y0, z)], "plaster", (0.84, 0.82, 0.78, 1))


def _spall(m, cx, cy, rx, ry, z, seed):
    """Patch of fallen plaster on a +z face: ragged outline (no two radii alike), muted grey-brown clay inside,
    a thin dark rim where the broken plaster edge casts its shadow."""
    import math, random
    r = random.Random(seed)
    n = 16
    ks = [0.55 + 0.75 * r.random() for _ in range(n)]
    ks = [(ks[i - 1] + 3 * ks[i] + ks[(i + 1) % n]) / 5 for i in range(n)]      # soften a little: chunks, not spikes
    ring = [(math.cos(2 * math.pi * i / n), math.sin(2 * math.pi * i / n)) for i in range(n)]
    out = [(cx + rx * ks[i] * c, cy + ry * ks[i] * s_) for i, (c, s_) in enumerate(ring)]
    rw = [0.02 + 0.16 * max(0.0, s_) for c, s_ in ring]      # shadow of the broken edge only under its top lip
    inn = [(cx + rx * (ks[i] - rw[i]) * c, cy + ry * (ks[i] - rw[i]) * s_) for i, (c, s_) in enumerate(ring)]
    for i in range(n):          # rim: quads between outline and inner outline, CCW from +z
        j = (i + 1) % n
        m.poly([(inn[i][0], inn[i][1], z), (out[i][0], out[i][1], z), (out[j][0], out[j][1], z), (inn[j][0], inn[j][1], z)],
               "plaster", (0.46, 0.42, 0.36, 0))
    m.poly([(x, y, z + 0.001) for x, y in inn], "plaster", (0.6, 0.55, 0.47, 0))


def m_wall(variant):
    """Street wall segment of an old-city hovli: cement plinth, plastered body in the instance colour, a coping
    (cement / brick course / tin), splash band and rain streaks on the street face (+z), the yellow street gas
    line on brackets. variant 3 = inner wall between yards (no gas line, both faces weathered)."""
    m = Mod("wall%d" % variant)
    h = WL / 2
    yc = WH - (0.14 if variant != 2 else 0.1)
    m.box(-h, 0.0, -WT - 0.02, h, 0.32, WT + 0.02, "plinth", (0.46, 0.44, 0.41, 0), skip=("bottom", "left", "right"))
    m.box(-h, 0.32, -WT, h, yc, WT, "plaster", PAINT, skip=("bottom", "left", "right", "top"))
    if variant == 0:      # cement coping with a drip edge
        m.box(-h, yc, -WT - 0.05, h, WH, WT + 0.05, "plaster", (0.82, 0.81, 0.78, 0), skip=("left", "right"))
    elif variant == 1:    # two brick courses
        m.box(-h, yc, -WT - 0.03, h, WH, WT + 0.03, "brick", (0.95, 0.9, 0.84, 0), skip=("left", "right"))
    else:                 # tin ridge
        for sg in (1, -1):
            a, b = (yc, WT + 0.08), (WH + 0.06, 0.0)
            pts = [(-h, a[0], sg * a[1]), (h, a[0], sg * a[1]), (h, b[0], 0.0), (-h, b[0], 0.0)]
            m.poly(pts if sg > 0 else [pts[1], pts[0], pts[3], pts[2]], "corrugated", (0.6, 0.62, 0.6, 0))
        m.box(-h, yc - 0.02, -WT - 0.08, h, yc, WT + 0.08, "plaster", (0.7, 0.7, 0.68, 0), skip=("left", "right", "top"))
    faces = (1, -1) if variant == 3 else (1,)
    for sg in faces:
        z = sg * (WT + 0.004)
        # splash band with a ragged top
        tops = [0.62, 0.74, 0.66, 0.8, 0.7]
        for i in range(4):
            a, b = -h + WL * i / 4, -h + WL * (i + 1) / 4
            q = [(a, 0.32, z), (b, 0.32, z), (b, tops[i + 1], z), (a, tops[i], z)]
            m.poly(q if sg > 0 else [q[1], q[0], q[3], q[2]], "plaster", GRIME)
            if variant in (0, 3):   # white salt tide line where the damp dries out
                zs = z + sg * 0.002
                q = [(a, tops[i] - 0.02, zs), (b, tops[i + 1] - 0.02, zs), (b, tops[i + 1] + 0.05, zs), (a, tops[i] + 0.06, zs)]
                m.poly(q if sg > 0 else [q[1], q[0], q[3], q[2]], "plaster", (0.97, 0.96, 0.93, 0))
        if sg > 0:
            _streak(m, -0.9 + 0.3 * variant, 0.22, yc, 0.7, z)
            _streak(m, 0.6 - 0.2 * variant, 0.16, yc, 0.45, z)
    if variant == 1:      # plaster fallen off: the paxsa (rammed clay) under it, ragged edge, dark broken rim
        _spall(m, 0.75, 1.22, 0.42, 0.33, WT + 0.003, 7)
        _spall(m, -0.95, 0.9, 0.17, 0.12, WT + 0.003, 3)
    if variant == 2:      # small vent hole
        m.box(-0.12, 1.75, WT - 0.001, 0.12, 1.9, WT + 0.002, "rubber", (0.15, 0.14, 0.13, 0), skip=("back",))
    if variant != 3:
        z = WT + 0.1
        m.hcyl(-h - 0.02, h + 0.02, GAS_WY, z, 0.032, "enamel", GAS, seg=4)
        for x in (-0.75, 0.75):
            m.box(x - 0.02, GAS_WY - 0.06, WT, x + 0.02, GAS_WY - 0.03, z, "rail_steel", (0.4, 0.4, 0.4, 0), skip=("back",))
    return m


PAXSA = (0.62, 0.5, 0.37, 0)      # raw rammed clay with straw
PAXSA_D = (0.5, 0.4, 0.3, 0)      # course joints, damp foot
DADO = {5: (0.6, 0.29, 0.21, 0), 6: (0.36, 0.47, 0.55, 0)}   # oil-paint lower band: brick red / grey-blue


def m_wall_paxsa():
    """wall4: old unplastered paxsa wall (rammed clay laid in ~0.55 m lifts): clay body, slightly overhanging lift
    lines, a darker damp foot eaten back by salt, an eroded rounded top under a row of loose fired bricks, a few
    vertical shrinkage cracks, and the street gas line on brackets. Same frame as m_wall (+z = street)."""
    m = Mod("wall4")
    h = WL / 2
    wt = WT + 0.05                                   # paxsa walls are thick: ~45 cm
    yt = WH - 0.22
    m.box(-h, 0.0, -wt + 0.04, h, 0.42, wt - 0.04, "plaster", PAXSA_D, skip=("bottom", "left", "right", "top"))
    m.box(-h, 0.42, -wt, h, yt, wt, "plaster", PAXSA, skip=("bottom", "left", "right", "top"))
    m.box(-h, 0.4, -wt - 0.005, h, 0.44, wt + 0.005, "plaster", PAXSA_D, skip=("left", "right", "bottom"))  # undercut lip over the foot
    rng = random.Random(44)
    for y in (0.97, 1.52, 2.07):                    # lift joints: faint, a little wavy, broken where the clay slumped
        x = -h
        while x < h - 0.05:
            ln = rng.uniform(0.35, 0.8)
            yy = y + rng.uniform(-0.04, 0.04)
            if rng.random() > 0.2:
                m.box(x, yy - 0.012, -wt - 0.008, min(h, x + ln), yy + 0.012, wt + 0.008, "plaster", (0.56, 0.45, 0.33, 0), skip=("left", "right", "bottom"))
            x += ln
    for _ in range(5):                               # lumps of fresher / weathered clay
        cx, cy = rng.uniform(-h + 0.3, h - 0.3), rng.uniform(0.6, yt - 0.3)
        w_, hh = rng.uniform(0.25, 0.6), rng.uniform(0.15, 0.35)
        g = rng.choice((0.94, 1.05))
        m.poly([(cx - w_ / 2, cy - hh / 2, wt + 0.002), (cx + w_ / 2, cy - hh / 2 + 0.03, wt + 0.002), (cx + w_ * 0.4, cy + hh / 2, wt + 0.002), (cx - w_ * 0.45, cy + hh / 2 - 0.02, wt + 0.002)],
               "plaster", (PAXSA[0] * g, PAXSA[1] * g, PAXSA[2] * g, 0))
    for sg in (1, -1):                               # eroded rounded crown
        pts = [(-h, yt, sg * wt), (h, yt, sg * wt), (h, yt + 0.12, sg * wt * 0.55), (-h, yt + 0.12, sg * wt * 0.55)]
        m.poly(pts if sg > 0 else [pts[1], pts[0], pts[3], pts[2]], "plaster", PAXSA)
    m.box(-h, yt + 0.12, -wt * 0.55, h, yt + 0.13, wt * 0.55, "plaster", PAXSA, skip=("left", "right", "bottom"))
    x = -h
    while x < h - 0.05:                              # loose brick course on top, gaps and skew
        bw = rng.uniform(0.2, 0.27)
        if rng.random() > 0.12:
            y0 = yt + 0.13
            m.box(x, y0, -0.11 + rng.uniform(-0.02, 0.02), min(h, x + bw - 0.015), y0 + 0.065, 0.11 + rng.uniform(-0.02, 0.02),
                  "brick", (0.86, 0.66, 0.52, 0), skip=("bottom",))
        x += bw
    for cx, ln in ((-0.85, 0.9), (0.4, 0.6), (1.1, 1.2)):   # shrinkage cracks from the crown: three jagged pieces, tapering
        y, x = yt - 0.02, cx
        for k in range(3):
            w0, w1 = 0.03 * (1 - k / 3), 0.03 * (1 - (k + 1) / 3) + 0.004
            x2, y2 = x + rng.uniform(-0.09, 0.09), y - ln / 3
            m.poly([(x2, y2, wt + 0.003), (x2 + w1, y2, wt + 0.003), (x + w0, y, wt + 0.003), (x, y, wt + 0.003)], "plaster", (0.4, 0.31, 0.24, 0))
            x, y = x2, y2
    z = wt + 0.1
    m.hcyl(-h - 0.02, h + 0.02, GAS_WY, z, 0.032, "enamel", GAS, seg=4)
    for x in (-0.75, 0.75):
        m.box(x - 0.02, GAS_WY - 0.06, wt, x + 0.02, GAS_WY - 0.03, z, "rail_steel", (0.4, 0.4, 0.4, 0), skip=("back",))
    return m


def m_wall_dado(variant):
    """wall5/6: plastered street wall with the oil-painted lower band most old-city owners give their wall
    (brick red or grey-blue, ~1 m, scuffed top line), plaster above in the instance colour, cement coping,
    rain streaks, gas line. Same frame as m_wall."""
    m = Mod("wall%d" % variant)
    h = WL / 2
    yc = WH - 0.12
    dc = DADO[variant]
    dt = (dc[0] * 0.8, dc[1] * 0.8, dc[2] * 0.8, 0)
    m.box(-h, 0.0, -WT - 0.02, h, 0.18, WT + 0.02, "plinth", (0.46, 0.44, 0.41, 0), skip=("bottom", "left", "right"))
    m.box(-h, 0.18, -WT, h, yc, WT, "plaster", PAINT, skip=("bottom", "left", "right", "top"))
    m.box(-h, yc, -WT - 0.05, h, WH, WT + 0.05, "plaster", (0.82, 0.81, 0.78, 0), skip=("left", "right"))
    tops = [1.02, 1.0, 1.04, 0.99, 1.03]
    z = WT + 0.005
    for i in range(4):                               # painted band, edge a touch uneven (painted by hand)
        a, b = -h + WL * i / 4, -h + WL * (i + 1) / 4
        m.poly([(a, 0.18, z), (b, 0.18, z), (b, tops[i + 1], z), (a, tops[i], z)], "enamel", dc)
        m.poly([(a, tops[i], z + 0.001), (b, tops[i + 1], z + 0.001), (b, tops[i + 1] + 0.035, z + 0.001), (a, tops[i] + 0.035, z + 0.001)], "enamel", dt)
    for cx, w_, y0, y1 in ((-1.1, 0.22, 0.3, 0.44), (0.3, 0.3, 0.22, 0.34), (0.95, 0.12, 0.62, 0.74)):   # chipped paint, plaster shows
        m.poly([(cx, y0, z + 0.002), (cx + w_, y0 + 0.03, z + 0.002), (cx + w_ * 0.8, y1, z + 0.002), (cx + 0.05, y1 - 0.04, z + 0.002)], "plaster", (0.8, 0.77, 0.7, 0))
    _streak(m, -0.4, 0.2, yc, 0.6, WT + 0.004)
    _streak(m, 0.8, 0.14, yc, 0.4, WT + 0.004)
    zz = WT + 0.1
    m.hcyl(-h - 0.02, h + 0.02, GAS_WY, zz, 0.032, "enamel", GAS, seg=4)
    for x in (-0.75, 0.75):
        m.box(x - 0.02, GAS_WY - 0.06, WT, x + 0.02, GAS_WY - 0.03, zz, "rail_steel", (0.4, 0.4, 0.4, 0), skip=("back",))
    return m


YBRICK = (0.98, 0.93, 0.74, 0)    # yellow face brick (sariq g'isht), the usual new street wall


def m_wall_brick():
    """wall7: newer street wall of yellow face brick: piers every 1.5 m standing proud with cement caps, a
    see-through brick lattice course under the top (panjara terish), cement coping, gas line. Raw brick colour."""
    m = Mod("wall7")
    h = WL / 2
    yl, yc = WH - 0.42, WH - 0.08          # lattice from yl to yc, coping above
    m.box(-h, 0.0, -WT - 0.02, h, 0.2, WT + 0.02, "plinth", (0.46, 0.44, 0.41, 0), skip=("bottom", "left", "right"))
    m.box(-h, 0.2, -WT + 0.04, h, yl, WT - 0.04, "brick", YBRICK, skip=("bottom", "left", "right", "top"))
    # lattice: brick blocks with gaps between two solid courses
    m.box(-h, yl, -WT + 0.04, h, yl + 0.07, WT - 0.04, "brick", YBRICK, skip=("left", "right"))
    m.box(-h, yc - 0.07, -WT + 0.04, h, yc, WT - 0.04, "brick", YBRICK, skip=("left", "right"))
    for k in range(12):
        x = -h + 0.06 + k * WL / 12
        m.box(x, yl + 0.07, -WT + 0.04, x + 0.13, yc - 0.07, WT - 0.04, "brick", YBRICK, skip=("top", "bottom"))
    m.box(-h, yc, -WT - 0.0, h, WH, WT + 0.0, "plaster", (0.8, 0.79, 0.76, 0), skip=("left", "right"))
    for x in (-h, 0.0):                    # piers (the one at +h is the next segment's -h)
        m.box(x - 0.19, 0.2, -WT - 0.02, x + 0.19, WH + 0.1, WT + 0.02, "brick", YBRICK, skip=("bottom",))
        m.box(x - 0.23, WH + 0.1, -WT - 0.06, x + 0.23, WH + 0.17, WT + 0.06, "plaster", (0.82, 0.81, 0.78, 0))
    z = WT - 0.035
    tops = [0.5, 0.58, 0.52, 0.6, 0.55]
    for i in range(4):                     # dust splash at the foot
        a, b = -h + WL * i / 4, -h + WL * (i + 1) / 4
        m.poly([(a, 0.2, z), (b, 0.2, z), (b, tops[i + 1], z), (a, tops[i], z)], "brick", (0.78, 0.68, 0.52, 0))
    zz = WT + 0.1
    m.hcyl(-h - 0.02, h + 0.02, GAS_WY, zz, 0.032, "enamel", GAS, seg=4)
    for x in (-0.75, 0.75):
        m.box(x - 0.02, GAS_WY - 0.06, WT, x + 0.02, GAS_WY - 0.03, zz, "rail_steel", (0.4, 0.4, 0.4, 0), skip=("back",))
    return m


PROF = (0.34, 0.16, 0.11, 0)      # profnastil sheet: the common maroon-brown (RAL 8017-like)


def m_wall_prof():
    """wall8: cheap modern fence: plastered plinth 0.6 m, square steel posts every 1.5 m and maroon profiled sheet
    (profnastil) with vertical ribs on the street face, a thin top flashing. Gas line on the posts."""
    m = Mod("wall8")
    h = WL / 2
    yp = 0.6
    m.box(-h, 0.0, -WT, h, yp, WT, "plaster", PAINT, skip=("bottom", "left", "right"))
    m.box(-h, yp, -0.012, h, WH - 0.04, 0.012, "enamel", PROF, skip=("left", "right"))
    for k in range(int(WL / 0.2)):
        x = -h + 0.06 + k * 0.2
        m.box(x, yp, 0.012, x + 0.06, WH - 0.04, 0.035, "enamel", (PROF[0] * 1.15, PROF[1] * 1.15, PROF[2] * 1.15, 0), skip=("back", "top", "bottom"))
    m.box(-h, WH - 0.04, -0.03, h, WH, 0.05, "enamel", (PROF[0] * 0.85, PROF[1] * 0.85, PROF[2] * 0.85, 0))
    for x in (-h, 0.0):
        m.box(x - 0.04, yp, -0.07, x + 0.04, WH + 0.05, -0.012, "rail_steel", (0.3, 0.29, 0.28, 0))
    _streak(m, -0.5, 0.25, yp, 0.25, WT + 0.004)
    zz = 0.1
    m.hcyl(-h - 0.02, h + 0.02, GAS_WY, zz, 0.032, "enamel", GAS, seg=4)
    for x in (-0.75, 0.75):
        m.box(x - 0.02, GAS_WY - 0.06, 0.035, x + 0.02, GAS_WY - 0.03, zz, "rail_steel", (0.4, 0.4, 0.4, 0), skip=("back",))
    return m


def m_wall_green(variant):
    """Garden growing over a street wall from the yard: 0 = grape vine draped over the coping and hanging down
    the street face, 1 = pomegranate crown above the wall with red fruit. Same frame as m_wall."""
    m = Mod("wgreen%d" % variant)
    rng = random.Random(40 + variant)
    h = WL / 2
    if variant == 0:
        for i in range(6):                                  # woody stems over the top
            x = -h + 0.3 + (WL - 0.6) * i / 5 + rng.uniform(-0.1, 0.1)
            m.box(x - 0.02, WH - 0.02, -WT - 0.1, x + 0.02, WH + 0.04, WT + 0.06, "wood_boards", (0.36, 0.26, 0.18, 0))
        for i in range(12):
            x = -h + 0.15 + (WL - 0.3) * i / 11
            leaf_cluster(m, rng, x, WH + 0.1, 0.0, 0.25, 5, 1.35)
            drop = rng.uniform(0.3, 0.9)                     # curtain hanging down the street face
            for k in range(3):
                leaf_cluster(m, rng, x + rng.uniform(-0.12, 0.12), WH - 0.1 - drop * (k + 1) / 3, WT + 0.07, 0.1, 1, 1.25)
    else:
        # multi-stemmed bush: stems lean out of the yard over the wall (sheared boxes)
        for (x0, x1, z1) in ((-0.1, -0.55, 0.0), (0.1, 0.25, 0.1), (0.2, 0.8, -0.05)):
            y0, y1, z0, w = WH - 0.6, WH + 0.9, -WT - 0.35, 0.03
            P = [(x0 - w, y0, z0), (x0 + w, y0, z0), (x1 + w, y1, z1), (x1 - w, y1, z1)]
            Q = [(x0 - w, y0, z0 + 2 * w), (x0 + w, y0, z0 + 2 * w), (x1 + w, y1, z1 + 2 * w), (x1 - w, y1, z1 + 2 * w)]
            m.poly(P[::-1], "wood_boards", (0.34, 0.25, 0.18, 0)); m.poly(Q, "wood_boards", (0.34, 0.25, 0.18, 0))
        for _ in range(55):                                  # small glossy dark leaves, dense crown
            leaf_cluster(m, rng, rng.uniform(-1.0, 1.1), rng.uniform(WH + 0.3, WH + 1.35), rng.uniform(-0.4, 0.3), 0.16, 3, 0.75)
        for _ in range(7):                                   # pomegranates
            x, y, z = rng.uniform(-0.8, 0.9), rng.uniform(WH + 0.4, WH + 1.0), rng.uniform(-0.15, 0.3)
            m.box(x - 0.045, y - 0.045, z - 0.045, x + 0.045, y + 0.045, z + 0.045, "enamel", (0.62, 0.1, 0.08, 0))
    return m


def m_emeter():
    """Electricity meter box on a gate post (street face +z at z = 0): grey steel box, window, seal, cable up."""
    m = Mod("emeter")
    m.box(-0.14, -0.2, 0.0, 0.14, 0.2, 0.13, "rail_steel", (0.55, 0.57, 0.56, 0), skip=("back",))
    m.box(-0.08, 0.02, 0.13, 0.08, 0.12, 0.134, "rubber", (0.25, 0.3, 0.33, 0), skip=("back",))
    m.box(-0.02, -0.12, 0.13, 0.02, -0.08, 0.14, "enamel", (0.7, 0.1, 0.1, 0), skip=("back",))
    m.box(-0.015, 0.2, 0.05, 0.015, 1.1, 0.08, "rubber", (0.1, 0.1, 0.1, 0), skip=("back",))
    return m


def m_tandir():
    """Clay tandir (bread oven) on a brick plinth: a beehive of stacked rings with the mouth on top, soot round
    the mouth, a little tin lid. Size ~1.2 m."""
    m = Mod("tandir")
    BR = (0.95, 0.88, 0.8, 0)
    m.box(-0.6, 0.0, -0.6, 0.6, 0.45, 0.6, "brick", BR, skip=("bottom",))
    prof = [(0.5, 0.45), (0.55, 0.65), (0.54, 0.85), (0.48, 1.02), (0.36, 1.15), (0.24, 1.2)]
    seg = 12
    for k in range(len(prof) - 1):
        (r0, y0), (r1, y1) = prof[k], prof[k + 1]
        for i in range(seg):
            a0, a1 = math.tau * i / seg, math.tau * (i + 1) / seg
            c = (0.78, 0.6, 0.44, 0) if k < 3 else (0.6, 0.48, 0.38, 0)
            m.quad((r0 * math.cos(a0), y0, r0 * math.sin(a0)), (r0 * math.cos(a1), y0, r0 * math.sin(a1)),
                   (r1 * math.cos(a1), y1, r1 * math.sin(a1)), (r1 * math.cos(a0), y1, r1 * math.sin(a0)), "plaster", c)
    m.poly([(0.22 * math.cos(math.tau * i / seg), 1.205, 0.22 * math.sin(math.tau * i / seg)) for i in range(seg)][::-1], "rubber", (0.1, 0.09, 0.08, 0))
    m.cyl(0.42, 0.45, 0.47, 0.35, 0.18, "aluminium", (0.6, 0.6, 0.58, 0), seg=8)     # lid leaning by the oven
    return m


def m_flowerbed():
    """Gulzor: 3 x 1.2 m bed with a brick rim, roses on short stems and marigolds, frame like the other props."""
    m = Mod("gulzor")
    rng = random.Random(11)
    BR = (0.9, 0.8, 0.72, 0)
    for (x0, z0, x1, z1) in ((-1.5, -0.6, 1.5, -0.5), (-1.5, 0.5, 1.5, 0.6), (-1.5, -0.5, -1.4, 0.5), (1.4, -0.5, 1.5, 0.5)):
        m.box(x0, 0.0, z0, x1, 0.18, z1, "brick", BR, skip=("bottom",))
    m.poly([(-1.4, 0.12, 0.5), (1.4, 0.12, 0.5), (1.4, 0.12, -0.5), (-1.4, 0.12, -0.5)], "bitumen", (0.42, 0.33, 0.25, 0))
    # roses (cup of petals) and marigolds / daisies (flat petal disk with a centre), never boxes
    roses = [(0.72, 0.08, 0.13), (0.88, 0.38, 0.5), (0.93, 0.85, 0.8), (0.85, 0.22, 0.3)]
    disks = [((0.95, 0.72, 0.12), (0.55, 0.3, 0.05)), ((0.95, 0.48, 0.08), (0.5, 0.22, 0.04)),
             ((0.95, 0.93, 0.88), (0.9, 0.7, 0.1)), ((0.78, 0.35, 0.6), (0.85, 0.7, 0.2))]
    G = (0.2, 0.36, 0.14, 0)
    # marigold / daisy bushes: a low leafy clump with several heads just above it
    for i in range(8):
        bx, bz = -1.15 + i * 0.33 + rng.uniform(-0.06, 0.06), rng.uniform(-0.3, 0.3)
        bh = rng.uniform(0.2, 0.3)
        leaf_cluster(m, rng, bx, bh - 0.04, bz, 0.11, 6, 0.55)
        pc, cc = disks[i % len(disks)]
        for _ in range(rng.randint(3, 5)):
            x, z = bx + rng.uniform(-0.1, 0.1), bz + rng.uniform(-0.1, 0.1)
            h = bh + rng.uniform(0.02, 0.09)
            m.cyl(x, 0.12, h, z, 0.005, "plaster", G, seg=3, caps=False)
            _flower_disk(m, x, h, z, rng.uniform(0.045, 0.065), pc, cc, rng)
    # rose bushes behind them: 2-3 tall canes each, leaves along the cane, cup heads
    for i in range(5):
        bx, bz = -1.1 + i * 0.55 + rng.uniform(-0.08, 0.08), rng.choice((-0.33, 0.33)) + rng.uniform(-0.04, 0.04)
        c = roses[i % len(roses)]
        for _ in range(rng.randint(2, 3)):
            x, z = bx + rng.uniform(-0.07, 0.07), bz + rng.uniform(-0.05, 0.05)
            h = rng.uniform(0.45, 0.68)
            m.cyl(x, 0.12, h, z, 0.007, "plaster", G, seg=4, caps=False)
            leaf_cluster(m, rng, x, h * 0.5, z, 0.06, 3, 0.5)
            leaf_cluster(m, rng, x, h * 0.8, z, 0.05, 2, 0.45)
            _flower_rose(m, x, h, z, rng.uniform(0.035, 0.048), c, rng)
    return m


def _ds(m, pts, mat, c_out, c_in):
    """Two-sided fabric: pts CCW seen from the outside get c_out, the reversed face c_in."""
    m.poly(pts, mat, c_out)
    m.poly(pts[::-1], mat, c_in)


def m_shamiyona():
    """To'y shamiyonasi (332): 8 x 5 m wedding tent set up in the yard behind the gate. White steel poles, gabled
    roof of white and red stripes with a cream pleated lining, gold scalloped valance, cream pleated walls on three
    sides, the street side (+z) open with tied-back curtains; inside a red carpet, two long tables with white cloths,
    fruit plates and covered chairs with gold sashes. Ridge 3.7 m so it shows over a 2.6 m wall."""
    m = Mod("shamiyona")
    rng = random.Random(7)
    X, Z, EH, RH = 4.0, 2.5, 2.6, 3.7
    WH = (0.95, 0.94, 0.9, 0)
    RED = (0.7, 0.1, 0.13, 0)
    CREAM = (0.93, 0.86, 0.68, 0)
    GOLD = (0.88, 0.66, 0.2, 0)
    POLE = (0.9, 0.9, 0.88, 0)
    for x in (-X, -X / 3, X / 3, X):
        for z in (-Z, Z):
            m.cyl(x, 0.0, EH, z, 0.035, "aluminium", POLE, seg=6, caps=False)
        m.cyl(x, EH, RH, 0.0, 0.03, "aluminium", POLE, seg=6, caps=False)   # ridge prop
    # roof: 8 stripes per slope along x
    n = 8
    for i in range(n):
        x0, x1 = -X - 0.15 + (2 * X + 0.3) * i / n, -X - 0.15 + (2 * X + 0.3) * (i + 1) / n
        c = WH if i % 2 == 0 else RED
        _ds(m, [(x0, EH, Z + 0.15), (x1, EH, Z + 0.15), (x1, RH, 0.0), (x0, RH, 0.0)], "plaster", c, CREAM)
        _ds(m, [(x1, EH, -Z - 0.15), (x0, EH, -Z - 0.15), (x0, RH, 0.0), (x1, RH, 0.0)], "plaster", c, CREAM)
    for sx in (-1, 1):   # gable triangles
        tri = [(sx * (X + 0.15), EH, -Z - 0.15), (sx * (X + 0.15), EH, Z + 0.15), (sx * (X + 0.15), RH, 0.0)]
        _ds(m, tri if sx > 0 else tri[::-1], "plaster", WH, CREAM)
    # scalloped gold valance hanging under the eaves, all four sides
    def valance(p0, p1, teeth):
        (ax, az), (bx, bz) = p0, p1
        for k in range(teeth):
            t0, t1, tm = k / teeth, (k + 1) / teeth, (k + 0.5) / teeth
            q0 = (ax + (bx - ax) * t0, az + (bz - az) * t0)
            q1 = (ax + (bx - ax) * t1, az + (bz - az) * t1)
            qm = (ax + (bx - ax) * tm, az + (bz - az) * tm)
            pts = [(q0[0], EH, q0[1]), (q0[0], EH - 0.22, q0[1]), (qm[0], EH - 0.36, qm[1]), (q1[0], EH - 0.22, q1[1]), (q1[0], EH, q1[1])]
            _ds(m, pts[::-1], "plaster", GOLD, GOLD)
    E = X + 0.15, Z + 0.15
    valance((-E[0], E[1]), (E[0], E[1]), 16)
    valance((E[0], -E[1]), (-E[0], -E[1]), 16)
    valance((E[0], E[1]), (E[0], -E[1]), 10)
    valance((-E[0], -E[1]), (-E[0], E[1]), 10)
    # pleated walls: back (-z) and both ends, zigzag 0.06 deep
    def pleats(p0, p1, nrm, k):
        (ax, az), (bx, bz) = p0, p1
        for j in range(k):
            t0, t1 = j / k, (j + 1) / k
            o0 = 0.06 if j % 2 else 0.0
            o1 = 0.0 if j % 2 else 0.06
            a = (ax + (bx - ax) * t0 + nrm[0] * o0, az + (bz - az) * t0 + nrm[1] * o0)
            b = (ax + (bx - ax) * t1 + nrm[0] * o1, az + (bz - az) * t1 + nrm[1] * o1)
            _ds(m, [(a[0], 0.02, a[1]), (b[0], 0.02, b[1]), (b[0], EH - 0.2, b[1]), (a[0], EH - 0.2, a[1])], "plaster", CREAM, CREAM)
    pleats((X, -Z), (-X, -Z), (0, -1), 32)
    pleats((-X, -Z), (-X, Z), (-1, 0), 20)
    pleats((X, Z), (X, -Z), (1, 0), 20)
    # tied-back curtain bundles at the open front corners + gold tie
    for x in (-X + 0.25, X - 0.25):
        m.box(x - 0.18, 0.02, Z - 0.12, x + 0.18, EH - 0.2, Z + 0.02, "plaster", CREAM)
        m.box(x - 0.2, 1.1, Z - 0.14, x + 0.2, 1.2, Z + 0.04, "plaster", GOLD)
    # carpet with a border
    m.poly([(-X + 0.1, 0.045, Z - 0.1), (X - 0.1, 0.045, Z - 0.1), (X - 0.1, 0.045, -Z + 0.1), (-X + 0.1, 0.045, -Z + 0.1)], "plaster", (0.62, 0.2, 0.16, 0))
    m.poly([(-X + 0.4, 0.05, Z - 0.4), (X - 0.4, 0.05, Z - 0.4), (X - 0.4, 0.05, -Z + 0.4), (-X + 0.4, 0.05, -Z + 0.4)], "plaster", (0.46, 0.07, 0.1, 0))
    fruit = [(0.85, 0.15, 0.12), (0.95, 0.7, 0.15), (0.45, 0.62, 0.2), (0.5, 0.18, 0.4)]
    for tz in (-0.85, 0.85):
        m.box(-3.0, 0.0, tz - 0.4, 3.0, 0.76, tz + 0.4, "plaster", WH, skip=("bottom",))   # cloth to the floor
        for i in range(6):
            px = -2.5 + i
            m.box(px - 0.17, 0.76, tz - 0.17, px + 0.17, 0.79, tz + 0.17, "plaster", (0.97, 0.97, 0.95, 0))
            for _ in range(3):
                fx, fz = px + rng.uniform(-0.08, 0.08), tz + rng.uniform(-0.08, 0.08)
                r = 0.045
                m.box(fx - r, 0.79, fz - r, fx + r, 0.79 + 2 * r, fz + r, "plaster", (*rng.choice(fruit), 0))
        for side in (-1, 1):
            cz = tz + side * 0.62
            for i in range(10):
                cx = -2.7 + i * 0.6
                m.box(cx - 0.2, 0.05, cz - 0.2, cx + 0.2, 0.47, cz + 0.2, "plaster", WH, skip=("bottom",))   # covered seat
                b0, b1 = (cz + side * 0.14, cz + side * 0.2)
                zo, zi = max(b0, b1), min(b0, b1)
                # tapered covered back, leaning 4 cm outwards at the top
                lean = side * 0.04
                bot = [(cx - 0.2, 0.47), (cx + 0.2, 0.47)]
                top = [(cx - 0.15, 1.0), (cx + 0.15, 1.0)]
                for zz, flip in ((zo, side > 0), (zi, side < 0)):
                    q = [(bot[0][0], 0.47, zz), (bot[1][0], 0.47, zz), (top[1][0], 1.0, zz + lean), (top[0][0], 1.0, zz + lean)]
                    m.poly(q if flip else q[::-1], "plaster", WH)
                m.quad((cx - 0.15, 1.0, zi + lean), (cx - 0.15, 1.0, zo + lean), (cx + 0.15, 1.0, zo + lean), (cx + 0.15, 1.0, zi + lean), "plaster", WH)
                for sx in (-1, 1):
                    q = [(cx + sx * 0.2, 0.47, zi), (cx + sx * 0.2, 0.47, zo), (cx + sx * 0.15, 1.0, zo + lean), (cx + sx * 0.15, 1.0, zi + lean)]
                    m.poly(q if sx < 0 else q[::-1], "plaster", WH)
                # gold sash with a bow on the outer face
                zb = zo + 0.012 if side > 0 else zi - 0.012
                yb, lb = 0.66, side * 0.0145
                band = [(cx - 0.185, yb - 0.04, zb), (cx + 0.185, yb - 0.04, zb), (cx + 0.18, yb + 0.04, zb + lb), (cx - 0.18, yb + 0.04, zb + lb)]
                m.poly(band if side > 0 else band[::-1], "plaster", GOLD)
                for sx in (-1, 1):
                    bow = [(cx, yb, zb + 0.022 * side), (cx + sx * 0.09, yb + 0.06, zb + 0.022 * side), (cx + sx * 0.09, yb - 0.06, zb + 0.022 * side)]
                    m.poly(bow if (sx < 0) == (side > 0) else bow[::-1], "plaster", GOLD)
                    tail = [(cx, yb, zb + 0.022 * side), (cx + sx * 0.05, yb - 0.2, zb + 0.022 * side), (cx + sx * 0.01, yb - 0.2, zb + 0.022 * side)]
                    m.poly(tail if (sx > 0) == (side > 0) else tail[::-1], "plaster", GOLD)
    # string of warm bulbs under the ridge and along both eaves
    for zl, yl in ((0.0, RH - 0.12), (-Z + 0.2, EH - 0.05), (Z - 0.2, EH - 0.05)):
        for i in range(14):
            x = -X + 0.3 + i * (2 * X - 0.6) / 13
            m.box(x - 0.03, yl - 0.07, zl - 0.03, x + 0.03, yl - 0.01, zl + 0.03, "plastic_white", (1.0, 0.85, 0.45, 0))
    return m


def m_gas_bend():
    """U-bend of the street gas line over a gate: frame x -1.5..1.5 (the gate span), y 0 = the pipe height on
    the wall, y 1 = top of the bend (the game scales y to clear the gate), z = the pipe's offset from the wall."""
    m = Mod("gasu")
    z = WT + 0.1
    x = WL / 2 - 0.12
    m.hcyl(-WL / 2 - 0.02, -x, 0.0, z, 0.032, "enamel", GAS, seg=4)
    m.hcyl(x, WL / 2 + 0.02, 0.0, z, 0.032, "enamel", GAS, seg=4)
    for sx in (-x, x):
        m.cyl(sx, -0.03, 1.03, z, 0.032, "enamel", GAS, seg=5, caps=False)
    m.hcyl(-x - 0.03, x + 0.03, 1.0, z, 0.032, "enamel", GAS, seg=4)
    return m


def _flower_rose(m, x, y, z, r, c, rng):
    """Rose head: green sepal cup + open petal cup (lathe) + darker tight bud on top."""
    _lathe(m, x, z, y - 0.012, [(0.004, 0.0), (r * 0.55, 0.012)], "plaster", (0.2, 0.36, 0.14, 0), seg=6)
    _lathe(m, x, z, y, [(r * 0.35, 0.0), (r * 0.9, r * 0.45), (r, r * 0.95), (r * 0.8, r * 1.2)], "plaster", (*c, 0), seg=8)
    dk = (c[0] * 0.75, c[1] * 0.7, c[2] * 0.72, 0)
    _lathe(m, x, z, y + r * 0.5, [(r * 0.7, 0.0), (r * 0.55, r * 0.6), (0.0, r * 0.85)], "plaster", dk, seg=8)


def _flower_disk(m, x, y, z, r, pc, cc, rng):
    """Marigold / daisy head: ring of two-sided petals tilted up a little, round raised centre."""
    n = rng.choice((8, 10, 12))
    a0 = rng.uniform(0, math.tau)
    rc = r * 0.3
    w = math.pi * r / n * 1.1
    up = rng.uniform(0.15, 0.4)
    for k in range(n):
        a = a0 + math.tau * k / n
        ca, sa = math.cos(a), math.sin(a)
        def P(d, s):   # d along the petal, s across it
            return (x + d * ca - s * sa, y + d * up * 0.5, z + d * sa + s * ca)
        pts = [P(rc * 0.8, 0.0), P((rc + r) * 0.5, -w), P(r, 0.0), P((rc + r) * 0.5, w)]
        m.poly(pts, "plaster", (*pc, 0))
        m.poly(pts[::-1], "plaster", (pc[0] * 0.8, pc[1] * 0.8, pc[2] * 0.8, 0))
    _lathe(m, x, z, y - 0.004, [(rc, 0.0), (rc * 0.85, rc * 0.5), (0.0, rc * 0.7)], "plaster", (*cc, 0), seg=6)


def leaf_cluster(m, rng, cx, cy, cz, r, n, size=1.0):
    """Vine leaves: small rotated double-sided cards around a point (grape leaves are big: 12-18 cm)."""
    greens = [(0.22, 0.42, 0.14), (0.3, 0.5, 0.16), (0.18, 0.36, 0.12), (0.36, 0.52, 0.2), (0.26, 0.46, 0.1)]
    for _ in range(n):
        x = cx + rng.uniform(-r, r)
        z = cz + rng.uniform(-r, r)
        y = cy + rng.uniform(-0.12, 0.08)
        s = rng.uniform(0.13, 0.22) * size
        a = rng.uniform(0, math.tau)
        tilt = rng.uniform(-0.6, 0.6)
        ca, sa = math.cos(a), math.sin(a)
        # five-point leaf shape in a tilted plane
        pts = []
        for k in range(5):
            ang = math.tau * k / 5 + 0.3
            rr = s * (1.0 if k % 2 == 0 else 0.75)
            lx, lz = rr * math.cos(ang), rr * math.sin(ang)
            ly = lz * tilt
            pts.append((x + lx * ca - lz * sa, y + ly, z + lx * sa + lz * ca))
        c = rng.choice(greens)
        m.poly(pts, "plaster", (*c, 0))
        m.poly(pts[::-1], "plaster", (c[0] * 0.8, c[1] * 0.85, c[2] * 0.8, 0))


def m_suri():
    """So'ri under an ishkom: wooden platform 2.2 x 2.2 m on legs with a low rail on three sides, carpet,
    kurpacha cushions, a low xontaxta table, and a 2.7 m steel/wood trellis with grape vine on top.
    Front (open side, steps) faces +z."""
    m = Mod("suri")
    rng = random.Random(7)
    S = 1.1
    H = 0.48
    wood = (0.62, 0.42, 0.26, 0)
    # legs and frame
    for x in (-S + 0.06, S - 0.06):
        for z in (-S + 0.06, S - 0.06, 0.0):
            m.box(x - 0.05, 0.0, z - 0.05, x + 0.05, H, z + 0.05, "wood_boards", wood)
    m.box(-S, H - 0.12, -S, S, H, S, "wood_boards", wood)
    # carpet + cushions
    m.box(-S + 0.08, H, -S + 0.08, S - 0.08, H + 0.02, S - 0.08, "plaster", (0.55, 0.12, 0.1, 0), skip=("bottom",))
    m.box(-S + 0.25, H + 0.02, -S + 0.25, S - 0.25, H + 0.024, S - 0.25, "plaster", (0.62, 0.3, 0.14, 0), skip=("bottom",))
    kc = [(0.75, 0.15, 0.2), (0.15, 0.3, 0.65), (0.9, 0.7, 0.2), (0.2, 0.5, 0.35)]
    for i in range(4):   # kurpacha along the three railed sides
        x = -S + 0.18 + i * 0.48
        m.box(x, H + 0.02, -S + 0.12, x + 0.44, H + 0.1, -S + 0.62, "plaster", (*kc[i % 4], 0), skip=("bottom",))
    for s in (-1, 1):
        for i in range(2):
            z = -S + 0.75 + i * 0.5
            x0 = -S + 0.12 if s < 0 else S - 0.62
            m.box(x0, H + 0.02, z, x0 + 0.5, H + 0.1, z + 0.46, "plaster", (*kc[(i + 1 + s) % 4], 0), skip=("bottom",))
    # pillows against the back rail
    for i in range(3):
        x = -0.7 + i * 0.7
        m.box(x - 0.25, H + 0.1, -S + 0.12, x + 0.25, H + 0.42, -S + 0.26, "plaster", (*kc[(i + 2) % 4], 0))
    # xontaxta with a tray of non and a teapot
    m.box(-0.35, H + 0.02, -0.25, 0.35, H + 0.3, 0.25, "wood_boards", (0.45, 0.28, 0.16, 0))
    m.cyl(-0.12, H + 0.3, H + 0.33, 0.0, 0.15, "plaster", (0.85, 0.62, 0.32, 0), seg=10)       # non
    m.cyl(0.18, H + 0.3, H + 0.42, 0.05, 0.06, "plastic_white", (0.25, 0.45, 0.75, 0), seg=8)  # choynak (blue)
    # dasturxon on the table: piyolas, a bowl of fruit, sweets (item 66)
    m.box(-0.33, H + 0.3, -0.23, 0.33, H + 0.305, 0.23, "plaster", (0.92, 0.88, 0.8, 0), skip=("bottom",))
    for i, (px, pz) in enumerate(((0.05, -0.15), (0.12, 0.17), (-0.25, 0.15), (0.28, -0.12))):
        m.cyl(px, H + 0.305, H + 0.35, pz, 0.035, "plastic_white", (0.2, 0.42, 0.78, 0) if i % 2 else (0.95, 0.95, 0.93, 0), seg=8)
    m.cyl(-0.2, H + 0.305, H + 0.34, -0.12, 0.09, "plastic_white", (0.25, 0.45, 0.75, 0), seg=10)
    for k in range(5):
        a = k * 1.25
        m.box(-0.2 + 0.04 * math.cos(a) - 0.025, H + 0.34, -0.12 + 0.04 * math.sin(a) - 0.025, -0.2 + 0.04 * math.cos(a) + 0.025, H + 0.39, -0.12 + 0.04 * math.sin(a) + 0.025,
              "plaster", ((0.85, 0.2, 0.15), (0.95, 0.7, 0.2), (0.4, 0.6, 0.2))[k % 3] + (0,))
    # rail on three sides (back, left, right)
    for (x0, z0, x1, z1) in ((-S, -S, S, -S + 0.05), (-S, -S, -S + 0.05, S), (S - 0.05, -S, S, S)):
        m.box(x0, H + 0.4, z0, x1, H + 0.46, z1, "wood_boards", wood)
    for x in (-S + 0.02, -0.5, 0.0, 0.5, S - 0.02):
        m.box(x - 0.025, H, -S, x + 0.025, H + 0.42, -S + 0.05, "wood_boards", wood)
    for s in (-1, 1):
        for z in (-0.5, 0.0, 0.5, S - 0.03):
            x = s * (S - 0.025)
            m.box(x - 0.025, H, z - 0.025, x + 0.025, H + 0.42, z + 0.025, "wood_boards", wood)
    # step in front
    m.box(-0.5, 0.0, S, 0.5, 0.22, S + 0.35, "wood_boards", wood)
    # trellis (ishkom): four steel posts, frame and a grid of wires/laths at 2.7 m
    TH = 2.7
    P = 1.7
    steel = (0.35, 0.36, 0.36, 0)
    for x in (-P, P):
        for z in (-P, P):
            m.box(x - 0.04, 0.0, z - 0.04, x + 0.04, TH, z + 0.04, "rail_steel", steel)
    for z in (-P, P):
        m.box(-P, TH - 0.06, z - 0.03, P, TH, z + 0.03, "rail_steel", steel)
    for x in (-P, P):
        m.box(x - 0.03, TH - 0.06, -P, x + 0.03, TH, P, "rail_steel", steel)
    for i in range(1, 6):
        z = -P + 2 * P * i / 6
        m.box(-P, TH - 0.02, z - 0.012, P, TH + 0.01, z + 0.012, "wood_boards", (0.5, 0.36, 0.24, 0))
    # vine trunk climbing one post, branches along the top
    m.cyl(-P + 0.1, 0.0, TH, -P + 0.1, 0.045, "wood_boards", (0.36, 0.25, 0.18, 0), seg=6)
    m.box(-P + 0.06, TH + 0.01, -P + 0.06, P, TH + 0.07, -P + 0.14, "wood_boards", (0.36, 0.25, 0.18, 0))
    m.box(-P + 0.06, TH + 0.01, -P + 0.06, -P + 0.14, TH + 0.07, P, "wood_boards", (0.36, 0.25, 0.18, 0))
    # leaves: dense canopy over the trellis (gaps let light through), some hanging down the posts
    for i in range(7):
        for j in range(7):
            cx = -P + 2 * P * (i + 0.5) / 7 + rng.uniform(-0.15, 0.15)
            cz = -P + 2 * P * (j + 0.5) / 7 + rng.uniform(-0.15, 0.15)
            if rng.random() < 0.06:
                continue
            leaf_cluster(m, rng, cx, TH + 0.05, cz, 0.3, 10)
    for k in range(16):
        leaf_cluster(m, rng, -P + 0.1 + rng.uniform(-0.1, 0.1), rng.uniform(0.8, TH - 0.2), -P + 0.1 + rng.uniform(-0.1, 0.1), 0.12, 3)
    # grape bunches hanging under the trellis
    for k in range(9):
        gx = rng.uniform(-P + 0.3, P - 0.3)
        gz = rng.uniform(-P + 0.3, P - 0.3)
        gc = (0.32, 0.12, 0.3, 0) if rng.random() < 0.6 else (0.6, 0.7, 0.25, 0)
        for b in range(4):
            yy = TH - 0.1 - b * 0.07
            rr = 0.07 - b * 0.014
            m.box(gx - rr, yy - 0.07, gz - rr, gx + rr, yy, gz + rr, "plaster", gc)
    return m


def m_firewood():
    """Winter firewood and coal by the yard wall (item 67): split logs stacked 1.8 m long under a scrap of tin,
    with a coal heap in sacks beside it. Along +x, against the wall at z = 0, stack toward +z."""
    m = Mod("firewood")
    rng = random.Random(11)
    L, D = 1.8, 0.5
    for row in range(6):
        y = 0.08 + row * 0.13
        z = 0.04
        while z < D:
            r = rng.uniform(0.05, 0.075)
            c = rng.uniform(0.75, 1.0)
            m.box(0.0, y, z, L + rng.uniform(-0.05, 0.05), y + r * 1.7, z + r * 1.7, "wood_boards", (0.62 * c, 0.45 * c, 0.3 * c, 0))
            # end grain (lighter) facing the yard side x = L
            m.box(L - 0.01, y + 0.01, z + 0.01, L + 0.01, y + r * 1.6, z + r * 1.6, "plaster", (0.86 * c, 0.72 * c, 0.52 * c, 0), skip=("left",))
            z += r * 1.8
    m.box(-0.05, 0.0, 0.0, L + 0.05, 0.08, D + 0.05, "wood_boards", (0.4, 0.3, 0.22, 0))            # pallet
    m.quad((-0.1, 1.05, -0.02), (L + 0.1, 1.05, -0.02), (L + 0.1, 0.95, D + 0.2), (-0.1, 0.95, D + 0.2), "corrugated", (0.6, 0.55, 0.5, 0))
    m.quad((-0.1, 0.95, D + 0.2), (L + 0.1, 0.95, D + 0.2), (L + 0.1, 1.05, -0.02), (-0.1, 1.05, -0.02), "corrugated", (0.5, 0.45, 0.4, 0))
    for k in range(3):     # coal sacks
        x = L + 0.35 + k * 0.42
        m.box(x - 0.18, 0.0, 0.05, x + 0.18, 0.55 - k * 0.06, 0.4, "wood_boards", (0.75, 0.68, 0.5, 0))
        m.box(x - 0.14, 0.55 - k * 0.06, 0.09, x + 0.14, 0.6 - k * 0.06, 0.36, "rubber", (0.6, 0.6, 0.6, 0))
    return m


def m_tap():
    """Yard water tap (item 69): steel pipe on a small concrete pad with a drain, brass tap, bucket under it,
    wet patch around."""
    m = Mod("tap")
    m.box(-0.35, 0.0, -0.35, 0.35, 0.06, 0.35, "panel", (0.75, 0.74, 0.7, 0), skip=("bottom",))
    m.box(-0.5, 0.0, -0.5, 0.5, 0.004, 0.5, "panel", (0.45, 0.43, 0.4, 0), skip=("bottom",))      # wet ground
    m.cyl(0.0, 0.06, 0.95, -0.2, 0.025, "rail_steel", (0.55, 0.55, 0.52, 0), seg=8)
    m.box(-0.025, 0.86, -0.2, 0.025, 0.9, 0.0, "rail_steel", (0.55, 0.55, 0.52, 0))
    m.cyl(0.0, 0.78, 0.88, 0.0, 0.018, "gold", (0.8, 0.65, 0.35, 0), seg=6, caps=False)            # spout
    m.box(-0.06, 0.92, -0.04, 0.06, 0.94, 0.04, "gold", (0.8, 0.65, 0.35, 0))                       # handle
    # bucket (galvanised) with a handle
    seg = 12
    rb, rt, hb = 0.13, 0.16, 0.3
    for i in range(seg):
        a0, a1 = math.tau * i / seg, math.tau * (i + 1) / seg
        p = lambda a, r, y: (r * math.cos(a), y, 0.05 + r * math.sin(a))
        m.quad(p(a0, rb, 0.06), p(a0, rt, 0.06 + hb), p(a1, rt, 0.06 + hb), p(a1, rb, 0.06), "aluminium", (0.8, 0.82, 0.82, 0))
        m.quad(p(a1, rb * 0.98, 0.06), p(a1, rt * 0.98, 0.06 + hb), p(a0, rt * 0.98, 0.06 + hb), p(a0, rb * 0.98, 0.06), "aluminium", (0.6, 0.62, 0.62, 0))
    m.poly([(rt * 0.9 * math.cos(math.tau * i / seg), 0.06 + hb * 0.7, 0.05 + rt * 0.9 * math.sin(math.tau * i / seg)) for i in range(seg)][::-1],
           "rubber", (0.6, 0.85, 1.1, 0))   # water
    m.hcyl(-rt, rt, 0.06 + hb + 0.08, 0.05, 0.006, "rail_steel", (0.5, 0.5, 0.5, 0), seg=4)
    return m


def m_gate_canopy():
    """Little roof over the yard gate (darvoza ayvoni): a tin lean-to on two carved wooden brackets, with a
    scalloped fascia board. Modelled for the 2.2 m opening (x), origin on the wall line at the gate top,
    reaching 0.95 m out to the street (+z) and 0.25 m into the yard."""
    m = Mod("gcanopy")
    W2 = GW / 2 + 0.35
    zb, zf = -0.25, 0.95
    y0, y1 = 0.42, 0.12             # back (high) and front (low) edge heights above the gate top
    tin = (0.55, 0.62, 0.62, 0)
    top = [(-W2, y0, zb), (W2, y0, zb), (W2, y1, zf), (-W2, y1, zf)]
    m.poly(top[::-1], "corrugated", tin)     # faces up
    m.poly(top, "wood_boards", (0.7, 0.55, 0.38, 0))   # boarded underside
    # fascia with scallops (small triangles) along the front
    m.box(-W2, y1 - 0.14, zf - 0.03, W2, y1, zf, "wood_boards", (0.55, 0.38, 0.24, 0), skip=("back",))
    n = 12
    for k in range(n):
        x0 = -W2 + 2 * W2 * k / n
        x1 = -W2 + 2 * W2 * (k + 1) / n
        m.poly([(x0, y1 - 0.14, zf), ((x0 + x1) / 2, y1 - 0.24, zf), (x1, y1 - 0.14, zf)][::-1], "wood_boards", (0.55, 0.38, 0.24, 0))
    # side boards
    for x in (-W2, W2):
        m.box(x - 0.02, y1 - 0.14, zb, x + 0.02, y0, zf, "wood_boards", (0.55, 0.38, 0.24, 0))
    # carved brackets under the front, fixed to the posts
    for x in (-GW / 2 - 0.2, GW / 2 + 0.2):
        m.box(x - 0.05, -0.55, -0.02, x + 0.05, y1 - 0.14, 0.12, "wood_boards", (0.5, 0.34, 0.22, 0))
        for k in range(4):
            zz = 0.12 + k * 0.2
            yy = -0.42 + k * 0.12
            m.box(x - 0.04, yy, zz - 0.12, x + 0.04, y1 - 0.14, zz + 0.08, "wood_boards", (0.5, 0.34, 0.22, 0), skip=("back",))
    # little lamp under it
    m.box(-0.08, -0.05, 0.25, 0.08, y1 - 0.14, 0.35, "rail_steel", (0.3, 0.3, 0.3, 0))
    m.glass(-0.07, -0.25, 0.07, -0.05, 0.36, kit.GLASS_LAMP, 0.5)
    return m


def _flat(m, x0, z0, x1, z1, y, mat, col):
    """Horizontal rectangle facing up."""
    m.poly([(x0, y, z1), (x1, y, z1), (x1, y, z0), (x0, y, z0)], mat, col)


def _ring(m, cx, cz, r, w, y, a0, a1, col, seg=20):
    """Painted arc line on the ground (centre circle, goal areas)."""
    for i in range(seg):
        t0 = a0 + (a1 - a0) * i / seg
        t1 = a0 + (a1 - a0) * (i + 1) / seg
        pi0 = (cx + (r - w) * math.cos(t0), cz + (r - w) * math.sin(t0))
        po0 = (cx + r * math.cos(t0), cz + r * math.sin(t0))
        pi1 = (cx + (r - w) * math.cos(t1), cz + (r - w) * math.sin(t1))
        po1 = (cx + r * math.cos(t1), cz + r * math.sin(t1))
        m.poly([(pi0[0], y, pi0[1]), (pi1[0], y, pi1[1]), (po1[0], y, po1[1]), (po0[0], y, po0[1])], "paint_white", col)


def m_pitch():
    """School sports ground (maktab maydoni), 32 x 18 m: green run-off, red rubber futsal court with white lines,
    two steel goals with a sparse net, ball-stop fence behind the goals, a turnik + parallel bars corner and a
    bench. x = long axis, centred on the origin."""
    m = Mod("pitch")
    LX, LZ, CX, CZ = 16.0, 9.0, 13.5, 7.0
    m.box(-LX - 0.15, 0.0, -LZ - 0.15, LX + 0.15, 0.08, LZ + 0.15, "steps", (0.82, 0.8, 0.76, 0), skip=("bottom",))  # kerb
    _flat(m, -LX, -LZ, LX, LZ, 0.081, "plaster", (0.3, 0.5, 0.36, 0))
    _flat(m, -CX, -CZ, CX, CZ, 0.083, "plaster", (0.7, 0.36, 0.28, 0))
    W = (0.95, 0.95, 0.92, 0)
    y, w = 0.085, 0.08
    for (x0, z0, x1, z1) in ((-CX, -CZ, CX, -CZ + w), (-CX, CZ - w, CX, CZ), (-CX, -CZ, -CX + w, CZ), (CX - w, -CZ, CX, CZ),
                             (-w / 2, -CZ, w / 2, CZ)):
        _flat(m, x0, z0, x1, z1, y, "paint_white", W)
    _ring(m, 0, 0, 3.0, w, y, 0, math.tau, W, seg=28)
    for s in (1, -1):
        _ring(m, s * CX, 0, 6.0, w, y, math.pi / 2 if s > 0 else -math.pi / 2, 3 * math.pi / 2 if s > 0 else math.pi / 2, W, seg=16)
        _flat(m, s * (CX - 6.0) - 0.06, -0.06, s * (CX - 6.0) + 0.06, 0.06, y, "paint_white", W)   # penalty spot
        # goal 3 x 2 m: white posts + crossbar, back frame, net strips
        gx = s * CX
        bx = gx + s * 1.0
        GC = (0.96, 0.96, 0.95, 0)
        for z in (-1.5, 1.5):
            m.box(gx - 0.04, 0.08, z - 0.04, gx + 0.04, 2.0, z + 0.04, "enamel", GC, skip=("bottom",))
            m.box(min(gx, bx) - 0.02, 0.08, z - 0.02, max(gx, bx) + 0.02, 0.12, z + 0.02, "rail_steel", (0.5, 0.5, 0.5, 0))
            m.box(min(gx, bx) - 0.02, 1.96, z - 0.02, max(gx, bx) + 0.02, 2.0, z + 0.02, "rail_steel", (0.5, 0.5, 0.5, 0))
            m.box(bx - 0.02, 0.08, z - 0.02, bx + 0.02, 2.0, z + 0.02, "rail_steel", (0.5, 0.5, 0.5, 0))
        m.box(gx - 0.04, 1.92, -1.54, gx + 0.04, 2.0, 1.54, "enamel", GC)
        NC = (0.85, 0.85, 0.82, 0)
        for i in range(13):        # net: vertical strings on the back
            z = -1.5 + 3.0 * i / 12
            m.quad((bx, 0.1, z - 0.008), (bx, 0.1, z + 0.008), (bx, 1.98, z + 0.008), (bx, 1.98, z - 0.008), "plastic_white", NC)
            m.quad((bx, 1.98, z - 0.008), (bx, 1.98, z + 0.008), (bx, 0.1, z + 0.008), (bx, 0.1, z - 0.008), "plastic_white", NC)
        for j in range(8):
            yy = 0.15 + 1.8 * j / 7
            m.quad((bx, yy, -1.5), (bx, yy, 1.5), (bx, yy + 0.016, 1.5), (bx, yy + 0.016, -1.5), "plastic_white", NC)
            m.quad((bx, yy + 0.016, -1.5), (bx, yy + 0.016, 1.5), (bx, yy, 1.5), (bx, yy, -1.5), "plastic_white", NC)
        # ball-stop fence behind the goal: posts + top/mid rails, 4 m tall
        fx = s * (LX - 0.2)
        for z in (-6.0, -3.0, 0.0, 3.0, 6.0):
            m.box(fx - 0.04, 0.08, z - 0.04, fx + 0.04, 4.0, z + 0.04, "rail_steel", (0.4, 0.42, 0.4, 0), skip=("bottom",))
        for yy in (1.2, 2.6, 3.96):
            m.box(fx - 0.025, yy - 0.04, -6.0, fx + 0.025, yy, 6.0, "rail_steel", (0.4, 0.42, 0.4, 0))
        for i in range(25):        # wire mesh read as thin verticals (both faces)
            z = -6.0 + 12.0 * i / 24
            m.quad((fx, 0.1, z - 0.006), (fx, 0.1, z + 0.006), (fx, 3.95, z + 0.006), (fx, 3.95, z - 0.006), "rail_steel", (0.5, 0.52, 0.5, 0))
            m.quad((fx, 3.95, z - 0.006), (fx, 3.95, z + 0.006), (fx, 0.1, z + 0.006), (fx, 0.1, z - 0.006), "rail_steel", (0.5, 0.52, 0.5, 0))
    # turnik (two heights) + parallel bars in the -z/+x corner of the run-off
    TC = (0.25, 0.42, 0.62, 0)
    for (x, h) in ((10.0, 2.4), (11.6, 1.9)):
        for z in (-8.5, -7.3):
            m.box(x - 0.04, 0.08, z - 0.04, x + 0.04, h, z + 0.04, "enamel", TC, skip=("bottom",))
        m.box(x - 0.018, h - 0.07, -8.5, x + 0.018, h - 0.034, -7.3, "aluminium", (0.75, 0.75, 0.74, 0))
    for x in (13.0, 13.5):         # parallel bars
        for z in (-8.6, -7.0):
            m.box(x - 0.03, 0.08, z - 0.03, x + 0.03, 1.4, z + 0.03, "enamel", TC, skip=("bottom",))
        m.box(x - 0.025, 1.4, -8.7, x + 0.025, 1.45, -6.9, "aluminium", (0.75, 0.75, 0.74, 0))
    # long bench on the +z side
    for x in (-4.0, 0.0, 4.0):
        m.box(x - 0.08, 0.08, 8.0, x + 0.08, 0.42, 8.3, "steps", (0.8, 0.78, 0.74, 0), skip=("bottom",))
    m.box(-5.0, 0.42, 7.95, 5.0, 0.47, 8.35, "wood_boards", (0.75, 0.55, 0.35, 0))
    return m


def m_flag():
    """Flagpole with the flag of Uzbekistan (blue / white / green, thin red lines, crescent and 12 stars), 9 m, on a
    stepped concrete plinth. The flag flies along +x with a soft wave."""
    m = Mod("flag")
    m.box(-0.7, 0.0, -0.7, 0.7, 0.2, 0.7, "steps", (0.85, 0.83, 0.78, 0), skip=("bottom",))
    m.box(-0.45, 0.2, -0.45, 0.45, 0.4, 0.45, "marble", (0.92, 0.9, 0.86, 0), skip=("bottom",))
    m.cyl(0, 0.4, 9.0, 0, 0.05, "aluminium", (0.82, 0.82, 0.8, 0), seg=8)
    m.cyl(0, 9.0, 9.1, 0, 0.08, "gold", (1, 0.9, 0.6, 0), seg=8)
    FW, FH, top = 2.4, 1.2, 8.9
    NX = 6

    def zw(x):
        return 0.12 * math.sin(x / FW * math.pi * 1.6) * (x / FW)

    bands = [(0.0, 1 / 3, (0.0, 0.6, 0.78, 0)), (1 / 3, 1 / 3 + 0.02, (0.85, 0.1, 0.15, 0)), (1 / 3 + 0.02, 2 / 3 - 0.02, (0.97, 0.97, 0.95, 0)),
             (2 / 3 - 0.02, 2 / 3, (0.85, 0.1, 0.15, 0)), (2 / 3, 1.0, (0.12, 0.66, 0.27, 0))]
    for (t0, t1, c) in bands:
        y0, y1 = top - FH * t1, top - FH * t0
        for i in range(NX):
            x0, x1 = 0.06 + FW * i / NX, 0.06 + FW * (i + 1) / NX
            _ds(m, [(x0, y0, zw(x0)), (x1, y0, zw(x1)), (x1, y1, zw(x1)), (x0, y1, zw(x0))], "plastic_white", c, c)
    # crescent + 12 stars on the blue band, both faces (slightly off the cloth)
    Wc = (0.97, 0.97, 0.95, 0)
    cy = top - FH / 6
    for s in (1, -1):
        def P(x, y):
            return (x, y, zw(x) + s * 0.004)
        seg = 10
        outer = [(0.4 + 0.15 * math.cos(math.pi / 2 + math.pi * i / seg), cy + 0.15 * math.sin(math.pi / 2 + math.pi * i / seg)) for i in range(seg + 1)]
        inner = [(0.45 + 0.12 * math.cos(math.pi / 2 + math.pi * i / seg), cy + 0.12 * math.sin(math.pi / 2 + math.pi * i / seg)) for i in range(seg + 1)]
        for i in range(seg):
            q = [P(*outer[i]), P(*outer[i + 1]), P(*inner[i + 1]), P(*inner[i])]
            m.poly(q, "plastic_white", Wc)
            m.poly(q[::-1], "plastic_white", Wc)
        rows = [3, 4, 5]
        for r, cnt in enumerate(rows):
            for k in range(cnt):
                x = 0.62 + 0.11 * (k + (5 - cnt))
                y = cy + 0.12 - r * 0.11
                d = 0.025
                q = [P(x, y - d), P(x + d, y), P(x, y + d), P(x - d, y)]
                m.poly(q if s > 0 else q[::-1], "plastic_white", Wc)
    return m


def m_veranda():
    """Kindergarten veranda (bog'cha ayvoni): 6 x 3 m open shelter, painted walls on three sides (instance colour)
    with a white base stripe and painted flowers, light roof on two front posts, bench along the back wall.
    Open side = +z."""
    m = Mod("veranda")
    X, D, H = 3.0, 1.5, 2.7
    m.box(-X - 0.1, 0.0, -D - 0.1, X + 0.1, 0.2, D + 0.2, "steps", (0.82, 0.8, 0.76, 0), skip=("bottom",))
    _flat(m, -X, -D, X, D + 0.1, 0.201, "paint_brown", (0.85, 0.7, 0.55, 0))
    WT = 0.15
    m.box(-X, 0.2, -D, X, H, -D + WT, "plaster", PAINT, skip=("bottom",))
    for s in (-1, 1):
        x0, x1 = (-X, -X + WT) if s < 0 else (X - WT, X)
        m.box(x0, 0.2, -D + WT, x1, H, D - 0.6, "plaster", PAINT, skip=("bottom",))
        m.box(x0, 0.2, D - 0.6, x1, 1.0, D, "plaster", PAINT, skip=("bottom",))      # low side wall at the front
    WB = (0.96, 0.95, 0.92, 0)
    m.box(-X + WT, 0.2, -D + WT, X - WT, 0.6, -D + WT + 0.01, "plaster", WB)        # inner base stripe
    for (x, c) in ((-1.8, (0.95, 0.75, 0.15, 0)), (-0.6, (0.9, 0.3, 0.35, 0)), (0.6, (0.3, 0.6, 0.9, 0)), (1.8, (0.55, 0.8, 0.3, 0))):
        zf = -D + WT + 0.012
        for k in range(6):          # painted flower: six petals round a dot
            a = math.tau * k / 6
            px, py = x + 0.22 * math.cos(a), 1.55 + 0.22 * math.sin(a)
            m.poly([(px - 0.1, py, zf), (px, py - 0.1, zf), (px + 0.1, py, zf), (px, py + 0.1, zf)], "plaster", c)
        m.poly([(x - 0.08, 1.55, zf + 0.001), (x, 1.47, zf + 0.001), (x + 0.08, 1.55, zf + 0.001), (x, 1.63, zf + 0.001)], "plaster", (0.98, 0.85, 0.3, 0))
        m.box(x - 0.015, 0.6, zf - 0.001, x + 0.015, 1.4, zf, "plaster", (0.3, 0.55, 0.25, 0))
    for x in (-X + 0.1, X - 0.1):    # front posts
        m.box(x - 0.08, 0.2, D - 0.1, x + 0.08, H, D + 0.06, "enamel", (0.95, 0.95, 0.93, 0), skip=("bottom",))
    m.box(-X - 0.25, H, -D - 0.25, X + 0.25, H + 0.12, D + 0.35, "corrugated", (0.35, 0.55, 0.42, 0))   # roof slab
    m.box(-X - 0.25, H - 0.06, D + 0.25, X + 0.25, H, D + 0.35, "paint_white", (0.95, 0.95, 0.93, 0))
    m.box(-X + 0.3, 0.2, -D + WT, X - 0.3, 0.45, -D + WT + 0.4, "wood_boards", (0.9, 0.65, 0.3, 0), skip=("bottom",))  # bench
    return m


def m_campus_gate():
    """School / kindergarten gate (348): two brick pillars with stepped caps, a 5 m opening with two steel
    bar leaves swung open into the yard (-z) so the yard reads as open, a top beam with a blue name plate
    and a lamp, plus a wicket door beside the left pillar. x along the fence, +z = street. Leaves take the
    instance colour."""
    m = Mod("cgate")
    BR = (0.95, 0.9, 0.84, 0)
    H = 2.6
    for x in (-2.85, 2.85):
        m.box(x - 0.3, 0.0, -0.3, x + 0.3, H, 0.3, "brick", BR, skip=("bottom",))
        m.box(x - 0.36, H, -0.36, x + 0.36, H + 0.12, 0.36, "steps", (0.85, 0.83, 0.78, 0))
        m.box(x - 0.24, H + 0.12, -0.24, x + 0.24, H + 0.32, 0.24, "brick", BR)
        m.box(x - 0.3, H + 0.32, -0.3, x + 0.3, H + 0.4, 0.3, "steps", (0.85, 0.83, 0.78, 0))
    # top beam between the pillars + name plate both faces
    m.box(-2.55, 2.9, -0.06, 2.55, 3.05, 0.06, "enamel", PAINT)
    for z, sgn in ((0.075, 1), (-0.075, -1)):
        pl = [(-1.3, 3.1, z), (1.3, 3.1, z), (1.3, 3.6, z), (-1.3, 3.6, z)]
        m.poly(pl if sgn > 0 else pl[::-1], "enamel", (0.1, 0.35, 0.7, 0))
        bd = [(-1.22, 3.16, z + 0.004 * sgn), (1.22, 3.16, z + 0.004 * sgn), (1.22, 3.54, z + 0.004 * sgn), (-1.22, 3.54, z + 0.004 * sgn)]
        m.poly(bd if sgn > 0 else bd[::-1], "enamel", (0.14, 0.42, 0.8, 0))
        for k in range(7):        # white "lettering" strokes (no real text)
            x0 = -1.0 + k * 0.3
            ln = [(x0, 3.28, z + 0.008 * sgn), (x0 + 0.2, 3.28, z + 0.008 * sgn), (x0 + 0.2, 3.42, z + 0.008 * sgn), (x0, 3.42, z + 0.008 * sgn)]
            m.poly(ln if sgn > 0 else ln[::-1], "plastic_white", (0.96, 0.96, 0.94, 0))
    m.box(-0.06, 3.05, -0.06, 0.06, 3.1, 0.06, "enamel", PAINT)
    for x in (-1.3, 1.3):
        m.box(x - 0.04, 3.05, -0.04, x + 0.04, 3.1, 0.04, "enamel", PAINT)
    m.box(-0.12, 3.62, 0.0, 0.12, 3.72, 0.22, "aluminium", (0.6, 0.6, 0.58, 0))      # lamp
    m.glass(-0.1, 3.6, 0.1, 3.62, 0.22, kind=kit.GLASS_LAMP, seed=0.5)

    def leaf_open(x_h, sign, deg):
        """Leaf hinged at x_h, 2.5 m long towards the centre, rotated deg into the yard."""
        sub = Mod("tmp")
        L = 2.45
        x0, x1 = (0.0, L) if sign > 0 else (-L, 0.0)
        tube(sub, x0, 0.08, x1, 2.0, 0.0, w=0.06, d=0.06)
        sub.box(x0, 0.95, -0.025, x1, 1.0, 0.025, "enamel", PAINT)
        n = 14
        for i in range(1, n):
            xb = x0 + (x1 - x0) * i / n
            sub.box(xb - 0.012, 0.14, -0.012, xb + 0.012, 1.94, 0.012, "rail_steel", PAINT)
            sub.box(xb - 0.025, 1.94, -0.025, xb + 0.025, 2.1, 0.025, "enamel", PAINT)   # spear tips
        c, s_ = math.cos(math.radians(deg * sign)), math.sin(math.radians(deg * sign))
        i0 = len(m.v)
        for (x, y, z) in sub.v:
            m.v.append((x_h + x * c + z * s_, y, -x * s_ + z * c))
        for (idx, mat, uvs, col) in sub.f:
            m.f.append(([i + i0 for i in idx], mat, uvs, col))
    leaf_open(-2.55, 1, 70)
    leaf_open(2.55, -1, 70)
    # wicket (kalitka) beside the left pillar, in the fence line
    tube(m, -4.15, 0.05, -3.15, 2.0, 0.0, w=0.05, d=0.05)
    for i in range(1, 6):
        xb = -4.15 + i / 6
        m.box(xb - 0.01, 0.1, -0.01, xb + 0.01, 1.95, 0.01, "rail_steel", PAINT)
    m.box(-4.25, 0.0, -0.08, -4.15, 2.2, 0.08, "enamel", PAINT)
    return m


def m_clinic():
    """Polyclinic / clinic entrance (350), set against a facade: porch with steps, wheelchair ramp with
    handrails, glass double door in an aluminium frame, flat canopy on two posts with a coloured fascia
    (instance colour: green = state polyclinic, blue = private clinic) with white lettering strokes, and a
    lit cross sign on top. Origin = wall face at ground, x along the wall, +z = outward."""
    m = Mod("clinic")
    ST = (0.82, 0.8, 0.76, 0)
    W = (0.96, 0.96, 0.95, 0)
    m.box(-2.3, 0.0, 0.0, 2.2, 0.3, 1.8, "steps", ST, skip=("bottom", "back"))
    m.box(-1.4, 0.0, 1.8, 1.0, 0.2, 2.15, "steps", ST, skip=("bottom", "back"))
    m.box(-1.4, 0.0, 2.15, 1.0, 0.1, 2.5, "steps", ST, skip=("bottom", "back"))
    # ramp along +x side, going out from the porch edge to the ground
    rz0, rz1, ry = 0.2, 4.2, 0.3
    m.quad((2.2, ry, rz0), (2.2, 0.01, rz1), (3.3, 0.01, rz1), (3.3, ry, rz0), "steps", ST)
    m.quad((3.3, ry, rz0), (3.3, 0.01, rz1), (3.3, 0.0, rz1), (3.3, 0.0, rz0), "steps", ST)
    m.quad((3.3, 0.0, rz0), (3.3, ry, rz0), (2.2, ry, rz0), (2.2, 0.0, rz0), "steps", ST)
    for x in (2.25, 3.25):
        for z in (0.4, 2.2, 4.0):
            y0 = ry * (1 - (z - rz0) / (rz1 - rz0))
            m.box(x - 0.02, y0, z - 0.02, x + 0.02, y0 + 0.9, z + 0.02, "aluminium", (0.8, 0.8, 0.8, 0), skip=("bottom",))
        a, b = (x, ry + 0.9, rz0), (x, 0.9, rz1)
        m.quad((x - 0.025, a[1], a[2]), (x - 0.025, b[1], b[2]), (x + 0.025, b[1] + 0.04, b[2]), (x + 0.025, a[1] + 0.04, a[2]), "aluminium", (0.8, 0.8, 0.8, 0))
        m.quad((x + 0.025, a[1] + 0.04, a[2]), (x + 0.025, b[1] + 0.04, b[2]), (x - 0.025, b[1], b[2]), (x - 0.025, a[1], a[2]), "aluminium", (0.8, 0.8, 0.8, 0))
    # glass double door with frame + transom
    AL = (0.75, 0.76, 0.76, 0)
    m.box(-0.95, 0.3, 0.0, 0.95, 2.75, 0.05, "aluminium", AL, skip=("back",))
    m.glass(-0.85, 0.35, -0.03, 2.3, 0.06, kind=kit.GLASS_SHOP, seed=0.3)
    m.glass(0.03, 0.35, 0.85, 2.3, 0.06, kind=kit.GLASS_SHOP, seed=0.7)
    m.glass(-0.85, 2.38, 0.85, 2.68, 0.06, kind=kit.GLASS_SHOP, seed=0.5)
    for x in (-0.12, 0.12):
        m.box(x - 0.015, 1.0, 0.06, x + 0.015, 1.5, 0.1, "aluminium", (0.9, 0.9, 0.9, 0))
    # canopy
    m.box(-2.6, 2.8, 0.0, 2.6, 2.95, 2.45, "enamel", W, skip=("back",))
    m.box(-2.6, 2.6, 2.45, 2.6, 2.98, 2.5, "enamel", PAINT)
    for k in range(9):
        x0 = -1.6 + k * 0.36
        m.poly([(x0, 2.7, 2.505), (x0 + 0.24, 2.7, 2.505), (x0 + 0.24, 2.88, 2.505), (x0, 2.88, 2.505)], "plastic_white", W)
    for x in (-2.45, 2.45):
        m.cyl(x, 0.3 if abs(x) < 2.3 else 0.0, 2.8, 2.25, 0.07, "enamel", W, seg=8)
    # cross sign on the canopy, both faces lit (lamp glass)
    m.box(-2.35, 2.95, 1.0, -1.65, 3.65, 1.12, "enamel", W)
    for z, sg in ((1.125, 1), (0.995, -1)):
        for (x0, y0, x1, y1) in ((-2.1, 3.06, -1.9, 3.54), (-2.24, 3.2, -1.76, 3.4)):
            q = [(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)]
            m.poly(q if sg > 0 else q[::-1], "enamel", (0.1, 0.65, 0.3, 0))
    return m


def m_mfy():
    """Mahalla fuqarolar yig'ini (mahalla office, 351) front, set against a facade: stepped porch, ayvon on
    two carved octagonal wooden columns with a tile frieze, carved double wooden door, blue name plate with
    a gold frame and emblem above it, a notice board and a bench. Origin = wall face at ground, +z = out."""
    m = Mod("mfy")
    ST = (0.84, 0.82, 0.78, 0)
    WD = (0.62, 0.42, 0.26, 0)
    m.box(-2.6, 0.0, 0.0, 2.6, 0.25, 2.1, "steps", ST, skip=("bottom", "back"))
    m.box(-1.2, 0.0, 2.1, 1.2, 0.12, 2.45, "steps", ST, skip=("bottom", "back"))
    for x in (-2.25, 2.25):
        m.box(x - 0.2, 0.25, 1.75, x + 0.2, 0.45, 2.15, "marble", (0.9, 0.88, 0.84, 0), skip=("bottom",))   # stone base
        m.cyl(x, 0.45, 3.0, 1.95, 0.13, "paint_brown", WD, seg=8)
        for y in (0.9, 1.6, 2.3):     # carved rings
            m.cyl(x, y, y + 0.06, 1.95, 0.155, "paint_brown", (0.5, 0.33, 0.2, 0), seg=8)
        m.box(x - 0.25, 3.0, 1.7, x + 0.25, 3.12, 2.2, "paint_brown", WD)                     # capital
    m.box(-2.8, 3.12, 0.0, 2.8, 3.32, 2.35, "plaster", (0.95, 0.94, 0.9, 0), skip=("back",))     # ayvon roof
    m.box(-2.85, 3.32, -0.02, 2.85, 3.4, 2.4, "steps", ST, skip=("back",))
    TC = [(0.1, 0.45, 0.7, 0), (0.15, 0.65, 0.7, 0)]
    for k in range(18):       # tile frieze on the ayvon front
        x0 = -2.7 + k * 0.3
        c = TC[k % 2]
        q = [(x0 + 0.15, 3.14, 2.356), (x0 + 0.29, 3.22, 2.356), (x0 + 0.15, 3.30, 2.356), (x0 + 0.01, 3.22, 2.356)]
        m.poly(q, "glazed", c)
    # carved double door
    m.box(-0.85, 0.25, 0.0, 0.85, 2.55, 0.06, "paint_brown", (0.45, 0.3, 0.18, 0), skip=("back",))
    for x0 in (-0.78, 0.03):
        for (y0, y1) in ((0.35, 1.25), (1.35, 2.45)):
            m.box(x0 + 0.08, y0, 0.06, x0 + 0.67, y1, 0.09, "paint_brown", WD)
            m.box(x0 + 0.2, y0 + 0.12, 0.09, x0 + 0.55, y1 - 0.12, 0.105, "paint_brown", (0.55, 0.37, 0.22, 0))
    m.box(-0.05, 1.1, 0.09, 0.05, 1.4, 0.13, "gold", (1, 0.85, 0.5, 0))
    # name plate above the door
    m.box(-1.5, 2.62, 0.0, 1.5, 3.08, 0.05, "gold", (1, 0.85, 0.5, 0), skip=("back",))
    m.poly([(-1.44, 2.67, 0.052), (1.44, 2.67, 0.052), (1.44, 3.03, 0.052), (-1.44, 3.03, 0.052)], "enamel", (0.08, 0.3, 0.62, 0))
    m.cyl(-1.18, 2.68, 3.02, 0.053, 0.0, "gold", (1, 0.85, 0.5, 0), seg=10, caps=False)
    seg = 12
    m.poly([(-1.18 + 0.15 * math.cos(math.tau * i / seg), 2.85 + 0.15 * math.sin(math.tau * i / seg), 0.056) for i in range(seg)], "gold", (1, 0.85, 0.5, 0))
    for k in range(7):
        x0 = -0.9 + k * 0.33
        m.poly([(x0, 2.78, 0.056), (x0 + 0.24, 2.78, 0.056), (x0 + 0.24, 2.92, 0.056), (x0, 2.92, 0.056)], "plastic_white", (0.96, 0.96, 0.94, 0))
    # notice board left, bench right
    m.box(-2.3, 1.0, 0.0, -1.3, 1.8, 0.06, "paint_brown", (0.5, 0.35, 0.22, 0), skip=("back",))
    m.box(-2.24, 1.06, 0.06, -1.36, 1.74, 0.07, "plaster", (0.75, 0.62, 0.45, 0))
    for (x0, y0, w, h) in ((-2.18, 1.4, 0.25, 0.3), (-1.88, 1.48, 0.22, 0.22), (-1.6, 1.12, 0.2, 0.28), (-2.1, 1.1, 0.3, 0.22)):
        m.poly([(x0, y0, 0.075), (x0 + w, y0, 0.075), (x0 + w, y0 + h, 0.075), (x0, y0 + h, 0.075)], "plastic_white", (0.95, 0.95, 0.92, 0))
    for x in (1.3, 2.2):
        m.box(x - 0.05, 0.25, 0.3, x + 0.05, 0.68, 0.7, "rail_steel", (0.3, 0.32, 0.3, 0), skip=("bottom",))
    m.box(1.15, 0.68, 0.28, 2.35, 0.73, 0.72, "paint_brown", WD)
    m.box(1.15, 0.73, 0.28, 2.35, 1.15, 0.33, "paint_brown", WD)
    return m


def _lathe(m, cx, cz, y, prof, mat, col, seg=16):
    """Surface of revolution from (radius, height) pairs, bottom to top; outward faces, smooth shaded."""
    rings = [[(cx + r * math.cos(math.tau * i / seg), y + hh, cz + r * math.sin(math.tau * i / seg)) for i in range(seg)] for (r, hh) in prof]
    for k in range(len(rings) - 1):
        A, B = rings[k], rings[k + 1]
        for i in range(seg):
            j = (i + 1) % seg
            m.smooth.add(len(m.f))
            if prof[k + 1][0] < 1e-4:
                m.poly([A[j], A[i], B[i]], mat, col)
            else:
                m.poly([A[j], A[i], B[i], B[j]], mat, col)


def _arch_win(m, x0, x1, y0, y1, z, out):
    """Pointed-arch window on a wall face at z (out = +1 faces +z, -1 faces -z): brick frame + glass."""
    w = x1 - x0
    xm = (x0 + x1) / 2
    gl = kit.GLASS_WIN
    m.glass(x0 + 0.08, y0, x1 - 0.08, y1, z + out * 0.02, kind=gl, seed=(x0 * 7.1) % 1) if out > 0 else None
    pts = [(x0, y1, z + out * 0.04), (xm, y1 + w * 0.7, z + out * 0.04), (x1, y1, z + out * 0.04)]
    m.poly(pts if out > 0 else pts[::-1], "glazed", (0.15, 0.55, 0.65, 0))
    for xx in (x0 - 0.08, x1):
        m.box(xx, y0 - 0.1, z - 0.02 if out > 0 else z - 0.06, xx + 0.08, y1, z + 0.06 if out > 0 else z + 0.02, "brick", (0.9, 0.82, 0.72, 0))
    m.box(x0 - 0.12, y0 - 0.16, z - 0.02 if out > 0 else z - 0.08, x1 + 0.12, y0 - 0.04, z + 0.08 if out > 0 else z + 0.02, "steps", (0.86, 0.84, 0.8, 0))


def m_masjid():
    """Small mahalla mosque (352), modelled from scratch: stone plinth, buff brick prayer hall with
    pointed-arch windows and a carved door, a turquoise dome on a drum with a gold crescent, a front ayvon on
    six carved wooden columns with a tile frieze, a brick minaret with tile bands, a gallery and a lantern
    dome, and a whitewashed tahoratxona (ablution house) with a row of taps. Footprint 16 x 12 m,
    x = long axis, +z = front (street)."""
    m = Mod("masjid")
    BR = (0.95, 0.88, 0.78, 0)
    ST = (0.84, 0.82, 0.78, 0)
    TQ = (0.12, 0.58, 0.64, 0)
    BL = (0.1, 0.32, 0.65, 0)
    GD = (1, 0.85, 0.5, 0)
    WD = (0.62, 0.42, 0.26, 0)
    m.box(-8.0, 0.0, -6.0, 8.0, 0.45, 6.0, "steps", ST, skip=("bottom",))
    m.box(-2.0, 0.0, 6.0, 2.0, 0.25, 6.5, "steps", ST, skip=("bottom",))
    Y = 0.45
    # prayer hall x -5..5, z -5.5..1.5, walls to 6.2 with a brick cornice
    m.box(-5.0, Y, -5.5, 5.0, 6.2, 1.5, "brick", BR, skip=("bottom",))
    m.box(-5.15, 6.2, -5.65, 5.15, 6.45, 1.65, "steps", ST)
    for k in range(34):       # tile band under the cornice, front face
        x0 = -4.95 + k * 0.29
        m.poly([(x0, 5.85, 1.505), (x0 + 0.22, 5.85, 1.505), (x0 + 0.22, 6.1, 1.505), (x0, 6.1, 1.505)], "glazed", TQ if k % 2 else BL)
    for x in (-3.6, -2.0, 2.0, 3.6):
        _arch_win(m, x - 0.45, x + 0.45, 1.6, 3.6, 1.5, 1)
    for z in (-3.8, -1.0):
        for sx in (-1, 1):       # side windows (glass only on front-facing helper; sides get frames + tiles)
            xw = 5.0 * sx
            m.box(xw - 0.04 if sx > 0 else xw - 0.02, 1.6, z - 0.45, xw + 0.02 if sx > 0 else xw + 0.04, 3.6, z + 0.45, "glazed", (0.1, 0.18, 0.25, 0))
    # carved door
    m.box(-0.9, Y, 1.5, 0.9, 3.0, 1.56, "paint_brown", (0.45, 0.3, 0.18, 0), skip=("back",))
    for x0 in (-0.82, 0.04):
        for (y0, y1) in ((0.6, 1.6), (1.75, 2.85)):
            m.box(x0 + 0.08, y0, 1.56, x0 + 0.7, y1, 1.6, "paint_brown", WD)
    m.poly([(-1.1, 3.0, 1.57), (0.0, 3.7, 1.57), (1.1, 3.0, 1.57)], "glazed", TQ)
    # drum + dome + crescent
    _lathe(m, 0.0, -2.0, 6.45, [(3.0, 0), (3.0, 1.15)], "brick", BR, seg=32)
    for i in range(8):       # drum windows
        a = math.tau * (i + 0.5) / 8
        cxw, czw = 3.02 * math.cos(a), -2.0 + 3.02 * math.sin(a)
        tx, tz = -math.sin(a) * 0.25, math.cos(a) * 0.25
        m.poly([(cxw - tx, 6.7, czw - tz), (cxw + tx, 6.7, czw + tz), (cxw + tx, 7.35, czw + tz), (cxw - tx, 7.35, czw - tz)][::-1], "glazed", (0.1, 0.18, 0.25, 0))
    m.cyl(0.0, 7.6, 7.8, -2.0, 3.15, "steps", ST, seg=32)
    _lathe(m, 0.0, -2.0, 7.8, [(3.05, 0), (3.1, 0.7), (2.9, 1.5), (2.45, 2.2), (1.75, 2.75), (0.9, 3.1), (0.0, 3.25)], "glazed", TQ, seg=32)
    m.cyl(0.0, 11.0, 11.8, -2.0, 0.05, "gold", GD, seg=6)
    m.cyl(0.0, 11.2, 11.38, -2.0, 0.14, "gold", GD, seg=8)
    for sg in (1, -1):        # crescent, both faces
        seg = 8
        outer = [(0.32 * math.cos(-math.pi / 2 + math.pi * i / seg) , 12.05 + 0.32 * math.sin(-math.pi / 2 + math.pi * i / seg)) for i in range(seg + 1)]
        inner = [(0.12 + 0.26 * math.cos(-math.pi / 2 + math.pi * i / seg), 12.05 + 0.26 * math.sin(-math.pi / 2 + math.pi * i / seg)) for i in range(seg + 1)]
        for i in range(seg):
            q = [(outer[i][0], outer[i][1], -2.0 + sg * 0.01), (outer[i + 1][0], outer[i + 1][1], -2.0 + sg * 0.01), (inner[i + 1][0], inner[i + 1][1], -2.0 + sg * 0.01), (inner[i][0], inner[i][1], -2.0 + sg * 0.01)]
            m.poly(q if sg > 0 else q[::-1], "gold", GD)
            m.poly(q[::-1] if sg > 0 else q, "gold", GD)
    # front ayvon z 1.5..5.6 on six carved columns
    for x in (-4.6, -2.75, -0.92, 0.92, 2.75, 4.6):
        m.box(x - 0.2, Y, 5.0, x + 0.2, Y + 0.25, 5.4, "marble", (0.9, 0.88, 0.84, 0), skip=("bottom",))
        m.cyl(x, Y + 0.25, 4.6, 5.2, 0.14, "paint_brown", WD, seg=8)
        for y in (1.4, 2.4, 3.4):
            m.cyl(x, y, y + 0.07, 5.2, 0.17, "paint_brown", (0.5, 0.33, 0.2, 0), seg=8)
        m.box(x - 0.28, 4.6, 4.95, x + 0.28, 4.75, 5.45, "paint_brown", WD)
    m.box(-5.1, 4.75, 1.5, 5.1, 5.05, 5.7, "plaster", (0.95, 0.94, 0.9, 0), skip=("back",))
    m.box(-5.15, 5.05, 1.5, 5.15, 5.15, 5.75, "steps", ST, skip=("back",))
    for k in range(34):
        x0 = -5.0 + k * 0.295
        m.poly([(x0 + 0.15, 4.78, 5.705), (x0 + 0.29, 4.9, 5.705), (x0 + 0.15, 5.02, 5.705), (x0 + 0.01, 4.9, 5.705)], "glazed", TQ if k % 2 else BL)
    m.poly([(-5.0, 4.749, 1.5), (5.0, 4.749, 1.5), (5.0, 4.749, 5.6), (-5.0, 4.749, 5.6)][::-1], "wood_boards", (0.7, 0.5, 0.32, 0))   # ceiling
    # minaret at the front right corner
    mx, mz = 6.6, 4.4
    m.box(mx - 1.1, Y, mz - 1.1, mx + 1.1, 3.4, mz + 1.1, "brick", BR, skip=("bottom",))
    m.box(mx - 1.2, 3.4, mz - 1.2, mx + 1.2, 3.6, mz + 1.2, "steps", ST)
    _lathe(m, mx, mz, 3.6, [(0.95, 0), (0.85, 8.4)], "brick", BR, seg=12)
    for yb in (6.0, 9.2):
        _lathe(m, mx, mz, yb, [(0.92, 0), (0.9, 0.5)], "glazed", TQ, seg=12)
    m.cyl(mx, 12.0, 12.35, mz, 1.35, "steps", ST, seg=12)
    for i in range(12):       # gallery railing posts
        a = math.tau * i / 12
        px, pz = mx + 1.28 * math.cos(a), mz + 1.28 * math.sin(a)
        m.box(px - 0.03, 12.35, pz - 0.03, px + 0.03, 13.0, pz + 0.03, "rail_steel", (0.85, 0.85, 0.82, 0))
    _lathe(m, mx, mz, 12.97, [(1.33, 0), (1.33, 0.06)], "rail_steel", (0.85, 0.85, 0.82, 0), seg=12)
    _lathe(m, mx, mz, 12.35, [(0.75, 0), (0.75, 1.7)], "glazed", (0.12, 0.2, 0.28, 0), seg=12)
    m.cyl(mx, 14.05, 14.2, mz, 0.95, "steps", ST, seg=12)
    _lathe(m, mx, mz, 14.2, [(0.85, 0), (0.8, 0.5), (0.55, 0.95), (0.0, 1.2)], "glazed", TQ, seg=12)
    m.cyl(mx, 15.35, 16.1, mz, 0.04, "gold", GD, seg=6)
    m.cyl(mx, 15.6, 15.75, mz, 0.11, "gold", GD, seg=8)
    # tahoratxona at the back left, door + taps on its front
    W = (0.96, 0.95, 0.92, 0)
    m.box(-7.9, Y, -5.9, -5.4, 3.1, -2.0, "plaster", W, skip=("bottom",))
    m.box(-8.0, 3.1, -6.0, -5.3, 3.25, -1.8, "steps", ST)
    m.box(-7.35, Y, -2.0, -6.45, 2.5, -1.96, "door_steel", (0.2, 0.42, 0.36, 0), skip=("back",))
    m.box(-7.9, 0.8, -1.98, -5.45, 0.95, -1.7, "marble", (0.9, 0.88, 0.84, 0))    # basin ledge
    for x in (-7.6, -7.0, -6.4, -5.8):
        m.box(x - 0.02, 1.25, -2.0, x + 0.02, 1.32, -1.82, "aluminium", (0.8, 0.8, 0.8, 0))
        m.box(x - 0.025, 1.18, -1.86, x + 0.025, 1.3, -1.8, "aluminium", (0.8, 0.8, 0.8, 0))
    return m



def _suri_plat(m, cx, cz, kc0):
    """Choyxona so'risi (no trellis): 2.4 x 2.0 platform, rails on three sides, carpet, kurpachas, xontaxta."""
    WD = (0.62, 0.42, 0.26, 0)
    H = 0.5
    x0, x1, z0, z1 = cx - 1.2, cx + 1.2, cz - 1.0, cz + 1.0
    for x in (x0 + 0.06, x1 - 0.06):
        for z in (z0 + 0.06, z1 - 0.06):
            m.box(x - 0.05, 0.35, z - 0.05, x + 0.05, 0.35 + H, z + 0.05, "paint_brown", WD)
    Y = 0.35 + H
    m.box(x0, Y - 0.12, z0, x1, Y, z1, "paint_brown", WD)
    m.box(x0 + 0.06, Y, z0 + 0.06, x1 - 0.06, Y + 0.02, z1 - 0.06, "plaster", (0.55, 0.12, 0.1, 0), skip=("bottom",))
    m.box(x0 + 0.3, Y + 0.02, z0 + 0.3, x1 - 0.3, Y + 0.024, z1 - 0.3, "plaster", (0.62, 0.3, 0.14, 0), skip=("bottom",))
    for (a0, b0, a1, b1) in ((x0, z0, x1, z0 + 0.06), (x0, z0, x0 + 0.06, z1), (x1 - 0.06, z0, x1, z1)):   # rails back + sides
        m.box(a0, Y, b0, a1, Y + 0.38, b1, "paint_brown", (0.5, 0.33, 0.2, 0))
    kc = [(0.75, 0.15, 0.2), (0.15, 0.3, 0.65), (0.9, 0.7, 0.2), (0.2, 0.5, 0.35)]
    for i in range(4):
        x = x0 + 0.16 + i * 0.53
        m.box(x, Y + 0.02, z0 + 0.1, x + 0.48, Y + 0.1, z0 + 0.6, "plaster", (*kc[(i + kc0) % 4], 0), skip=("bottom",))
        m.box(x + 0.04, Y + 0.1, z0 + 0.08, x + 0.44, Y + 0.4, z0 + 0.22, "plaster", (*kc[(i + kc0 + 1) % 4], 0))
    m.box(cx - 0.4, Y + 0.02, cz - 0.15, cx + 0.4, Y + 0.3, cz + 0.4, "paint_brown", (0.45, 0.28, 0.16, 0))
    m.box(cx - 0.38, Y + 0.3, cz - 0.13, cx + 0.38, Y + 0.305, cz + 0.38, "plaster", (0.92, 0.88, 0.8, 0), skip=("bottom",))
    m.cyl(cx - 0.15, Y + 0.305, Y + 0.335, cz + 0.12, 0.15, "plaster", (0.85, 0.62, 0.32, 0), seg=10)          # non
    m.cyl(cx + 0.2, Y + 0.305, Y + 0.42, cz + 0.05, 0.06, "plastic_white", (0.25, 0.45, 0.75, 0), seg=8)       # choynak
    for (px, pz) in ((0.05, 0.3), (0.25, 0.28), (-0.3, -0.05)):
        m.cyl(cx + px, Y + 0.305, Y + 0.35, cz + pz, 0.035, "plastic_white", (0.2, 0.42, 0.78, 0), seg=8)   # piyola


def m_choyxona():
    """Mahalla choyxonasi (353), modelled from scratch: stone floor, a deep ayvon (14 x 10 m) on carved
    wooden columns with a painted ceiling and a tile frieze, a brick kitchen with a stove, a black qozon and
    a stovepipe, a counter with a brass samovar and teapots, four so'ri platforms with carpets, kurpachas and
    a dasturxon. +z = front (street)."""
    m = Mod("choyxona")
    ST = (0.84, 0.82, 0.78, 0)
    BR = (0.95, 0.88, 0.78, 0)
    WD = (0.62, 0.42, 0.26, 0)
    BRASS = (0.92, 0.72, 0.45, 0)
    Y = 0.35
    m.box(-7.0, 0.0, -5.0, 7.0, Y, 5.0, "steps", ST, skip=("bottom",))
    m.box(-1.5, 0.0, 5.0, 1.5, 0.18, 5.45, "steps", ST, skip=("bottom",))
    # kitchen block (left back) + back wall
    m.box(-7.0, Y, -5.0, -2.0, 3.3, -1.6, "brick", BR, skip=("bottom",))
    m.box(-2.0, Y, -5.0, 7.0, 3.3, -4.75, "brick", BR, skip=("bottom",))
    m.box(-7.1, 3.3, -5.1, -1.9, 3.45, -1.5, "steps", ST)
    m.glass(-5.9, 1.3, -4.3, 2.4, -1.58, kind=kit.GLASS_WIN, seed=0.3)                    # serving window
    m.box(-6.0, 1.18, -1.6, -4.2, 1.3, -1.3, "steps", ST)
    m.box(-3.6, Y, -1.6, -2.5, 2.5, -1.56, "paint_brown", (0.45, 0.3, 0.18, 0), skip=("back",))   # kitchen door
    for k in range(4):            # back wall arch niches with tile panels
        x = -0.8 + k * 2.0
        m.poly([(x, 0.9, -4.745), (x + 1.2, 0.9, -4.745), (x + 1.2, 2.4, -4.745), (x + 0.6, 2.85, -4.745), (x, 2.4, -4.745)], "glazed", (0.12, 0.5, 0.62, 0) if k % 2 else (0.1, 0.32, 0.65, 0))
        m.poly([(x + 0.12, 1.02, -4.74), (x + 1.08, 1.02, -4.74), (x + 1.08, 2.32, -4.74), (x + 0.6, 2.68, -4.74), (x + 0.12, 2.32, -4.74)], "plaster", (0.96, 0.94, 0.88, 0))
    # stove + qozon + stovepipe (right of kitchen, against the back wall)
    m.box(-1.8, Y, -4.75, -0.3, 1.0, -3.6, "brick", (0.8, 0.6, 0.5, 0), skip=("bottom",))
    _lathe(m, -1.05, -4.17, 1.0, [(0.55, 0.0), (0.6, 0.08), (0.5, 0.32), (0.3, 0.42), (0.0, 0.43)], "rail_steel", (0.12, 0.12, 0.12, 0), seg=14)
    m.cyl(-0.55, 1.0, 4.6, -4.55, 0.12, "rail_steel", (0.25, 0.25, 0.25, 0), seg=8)
    m.cyl(-0.55, 4.6, 4.75, -4.55, 0.2, "rail_steel", (0.2, 0.2, 0.2, 0), seg=8)
    # counter with samovar and teapots
    m.box(0.3, Y, -4.75, 4.2, 1.25, -4.05, "paint_brown", WD, skip=("bottom",))
    m.box(0.25, 1.25, -4.8, 4.25, 1.3, -4.0, "marble", (0.9, 0.88, 0.84, 0))
    _lathe(m, 1.2, -4.4, 1.3, [(0.16, 0.0), (0.1, 0.1), (0.24, 0.18), (0.26, 0.5), (0.2, 0.62), (0.08, 0.66), (0.06, 0.8), (0.0, 0.82)], "aluminium", BRASS, seg=14)
    m.box(1.38, 1.62, -4.42, 1.55, 1.66, -4.38, "aluminium", BRASS)                       # tap
    for i in range(5):
        m.cyl(2.0 + i * 0.4, 1.3, 1.48, -4.4, 0.08, "plastic_white", (0.2, 0.42, 0.78, 0) if i % 2 else (0.95, 0.95, 0.93, 0), seg=8)
    for i in range(4):            # shelf with piyolas on the back wall
        m.box(0.4 + i * 0.95, 2.0, -4.75, 1.2 + i * 0.95, 2.04, -4.55, "paint_brown", WD)
    # columns: front row z 4.5, middle row z 0.5
    for z in (4.5, 0.5):
        for x in (-6.6, -2.2, 2.2, 6.6):
            if z == 0.5 and x < -2.0:
                continue
            m.box(x - 0.2, Y, z - 0.2, x + 0.2, Y + 0.25, z + 0.2, "marble", (0.9, 0.88, 0.84, 0), skip=("bottom",))
            m.cyl(x, Y + 0.25, 3.5, z, 0.14, "paint_brown", WD, seg=8)
            for yy in (1.0, 1.8, 2.6):
                m.cyl(x, yy, yy + 0.06, z, 0.165, "paint_brown", (0.5, 0.33, 0.2, 0), seg=8)
            m.box(x - 0.3, 3.5, z - 0.22, x + 0.3, 3.62, z + 0.22, "paint_brown", WD)
    # beams + painted ceiling + roof
    for x in (-6.6, -2.2, 2.2, 6.6):
        m.box(x - 0.12, 3.62, -5.0, x + 0.12, 3.8, 5.0, "paint_brown", (0.5, 0.33, 0.2, 0))
    m.box(-7.0, 3.62, 4.3, 7.0, 3.8, 4.7, "paint_brown", (0.5, 0.33, 0.2, 0))
    PC = [(0.12, 0.5, 0.62, 0), (0.75, 0.2, 0.15, 0), (0.1, 0.32, 0.65, 0)]
    for k in range(7):            # painted ceiling panels (underside)
        x0 = -7.0 + k * 2.0
        m.poly([(x0 + 0.1, 3.79, -4.9), (x0 + 1.9, 3.79, -4.9), (x0 + 1.9, 3.79, 4.9), (x0 + 0.1, 3.79, 4.9)], "glazed", PC[k % 3])
    m.box(-7.3, 3.8, -5.2, 7.3, 4.05, 5.3, "plaster", (0.95, 0.94, 0.9, 0))   # bottom kept: eave soffit, sky must not show
    m.box(-7.35, 4.05, -5.25, 7.35, 4.15, 5.35, "steps", ST)
    TC = [(0.1, 0.45, 0.7, 0), (0.15, 0.65, 0.7, 0)]
    for k in range(48):           # tile frieze along the front eave
        x0 = -7.2 + k * 0.3
        m.poly([(x0 + 0.15, 3.83, 5.306), (x0 + 0.29, 3.92, 5.306), (x0 + 0.15, 4.01, 5.306), (x0 + 0.01, 3.92, 5.306)], "glazed", TC[k % 2])
    # four so'ri
    for i, (cx, cz) in enumerate(((-4.4, 2.6), (0.0, 2.6), (4.4, 2.6), (4.4, -2.4))):
        _suri_plat(m, cx, cz, i)
    return m



def m_hammom():
    """Old-city hammom (354), modelled from scratch: low whitewashed brick block (16 x 12 m) on a stone
    plinth, a big central dome with glass light-bumps (chirog'lar) and four small domes over the side
    rooms, an arched peshtoq entrance with a carved door and a tile panel, a tall brick chimney (mo'ri)
    with a black soot top at the back and a firewood stack. +z = front (street)."""
    m = Mod("hammom")
    ST = (0.84, 0.82, 0.78, 0)
    WH = (0.94, 0.92, 0.86, 0)
    BR = (0.95, 0.88, 0.78, 0)
    CL = (0.86, 0.76, 0.62, 0)
    m.box(-8.0, 0.0, -6.0, 8.0, 0.3, 6.0, "steps", ST, skip=("bottom",))
    m.box(-7.6, 0.3, -5.6, 7.6, 4.0, 5.6, "plaster", WH, skip=("bottom",))
    m.box(-7.75, 4.0, -5.75, 7.75, 4.25, 5.75, "steps", ST)
    m.box(-7.6, 0.3, 5.6, 7.6, 0.9, 5.65, "plaster", (0.7, 0.66, 0.6, 0), skip=("back",))   # damp grime band
    # central dome over the hot room (issiqxona)
    m.cyl(0.0, 4.25, 5.0, 0.0, 3.4, "brick", BR, seg=16, caps=False)
    _lathe(m, 0.0, 0.0, 5.0, [(3.4, 0), (3.3, 0.8), (2.9, 1.6), (2.2, 2.3), (1.2, 2.8), (0.0, 3.0)], "plaster", CL, seg=32)
    for ring, n, rr in ((1.2, 6, 0.16), (2.1, 10, 0.14)):
        for i in range(n):        # glass light-bumps
            a = math.tau * (i + 0.5 * (n == 6)) / n
            px, pz = 1.0 * ring * math.cos(a), ring * math.sin(a)
            y = 5.0 + (2.7 if ring < 1.5 else 2.15)
            _lathe(m, px, pz, y, [(rr, 0), (rr * 0.9, 0.12), (0.0, 0.2)], "glazed", (0.55, 0.75, 0.7, 0), seg=6)
    # four small domes over the corner rooms
    for (cx, cz) in ((-5.2, -3.4), (5.2, -3.4), (-5.2, 3.0), (5.2, 3.0)):
        m.cyl(cx, 4.25, 4.6, cz, 1.6, "brick", BR, seg=12, caps=False)
        _lathe(m, cx, cz, 4.6, [(1.6, 0), (1.45, 0.6), (0.9, 1.15), (0.0, 1.4)], "plaster", CL, seg=24)
        _lathe(m, cx, cz, 5.95, [(0.14, 0), (0.12, 0.1), (0.0, 0.16)], "glazed", (0.55, 0.75, 0.7, 0), seg=6)
    # peshtoq: raised arched portal on the front
    m.box(-2.6, 0.3, 5.6, 2.6, 6.2, 6.3, "brick", BR, skip=("bottom", "back"))
    m.box(-2.7, 6.2, 5.55, 2.7, 6.4, 6.4, "steps", ST)
    m.box(-1.6, 0.3, 6.3, 1.6, 3.6, 6.31, "plaster", (0.35, 0.25, 0.18, 0))      # niche shadow
    m.poly([(-1.6, 3.6, 6.312), (1.6, 3.6, 6.312), (0.0, 5.1, 6.312)], "glazed", (0.12, 0.5, 0.62, 0))
    for k in range(14):           # tile frame around the niche
        x0 = -2.45 + k * 0.35
        m.poly([(x0, 5.6, 6.305), (x0 + 0.3, 5.6, 6.305), (x0 + 0.3, 5.95, 6.305), (x0, 5.95, 6.305)], "glazed", (0.1, 0.32, 0.65, 0) if k % 2 else (0.15, 0.62, 0.68, 0))
    m.box(-0.8, 0.3, 6.31, 0.8, 2.6, 6.36, "paint_brown", (0.45, 0.3, 0.18, 0), skip=("back",))   # carved door
    for x0 in (-0.74, 0.04):
        for (y0, y1) in ((0.4, 1.3), (1.4, 2.5)):
            m.box(x0 + 0.06, y0, 6.36, x0 + 0.64, y1, 6.39, "paint_brown", (0.62, 0.42, 0.26, 0))
    m.box(-1.3, 0.0, 6.3, 1.3, 0.15, 7.0, "steps", ST, skip=("bottom",))
    m.box(-1.0, 2.75, 6.31, 1.0, 3.25, 6.36, "enamel", (0.08, 0.3, 0.62, 0))      # name plate
    # small high windows on the front + sides
    for x in (-5.5, -4.2, 4.2, 5.5):
        m.glass(x - 0.35, 2.6, x + 0.35, 3.3, 5.61, kind=kit.GLASS_WIN, seed=0.2 + x * 0.01)
    # chimney (mo'ri) at the back right, with soot top
    m.box(5.0, 0.3, -6.6, 6.2, 9.5, -5.4, "brick", BR, skip=("bottom",))
    m.box(4.9, 9.5, -6.7, 6.3, 9.8, -5.3, "brick", (0.3, 0.27, 0.25, 0))
    m.box(5.0, 7.8, -6.61, 6.2, 9.5, -6.6, "plaster", (0.3, 0.27, 0.25, 0))       # soot streak
    m.box(5.25, 9.8, -6.35, 5.95, 9.82, -5.65, "rail_steel", (0.06, 0.06, 0.06, 0))
    # stoke-hole + firewood stack at the back
    m.box(-1.0, 0.3, -5.65, 1.0, 1.4, -5.6, "rail_steel", (0.08, 0.07, 0.07, 0), skip=("front",))
    for r in range(4):
        for k in range(5 - r):
            for x0 in (-6.9, -5.8):
                m.hcyl(x0, x0 + 1.0, 0.42 + r * 0.19, -6.65 + k * 0.22 + r * 0.11, 0.11, "paint_brown", (0.55 - 0.04 * ((k + r) % 3), 0.38, 0.22, 0), seg=6)
    return m


def m_novvoy():
    """Novvoyxona front (355), set against a facade: brick counter with a clay tandir whose mouth faces the
    street, soot on the wall above, a rack and trays of round non with stamped centres, a tin awning on two
    posts with a painted sign board. Origin = wall face at ground, x along the wall, +z = out."""
    m = Mod("novvoy")
    BR = (0.9, 0.78, 0.66, 0)
    CLAY = (0.8, 0.64, 0.48, 0)
    NON = (0.88, 0.6, 0.3, 0)
    WD = (0.62, 0.42, 0.26, 0)
    m.box(-2.4, 0.0, 0.0, 2.4, 0.15, 2.0, "steps", (0.84, 0.82, 0.78, 0), skip=("bottom", "back"))
    # tandir on a brick plinth, mouth on its street side
    m.box(-2.2, 0.15, 0.0, -0.4, 0.75, 1.5, "brick", BR, skip=("bottom", "back"))
    _lathe(m, -1.3, 0.75, 0.75, [(0.75, 0), (0.72, 0.4), (0.6, 0.75), (0.38, 1.0), (0.3, 1.05)], "plaster", CLAY, seg=14)
    m.cyl(-1.3, 1.78, 1.8, 0.75, 0.3, "rail_steel", (0.08, 0.06, 0.05, 0), seg=12)     # top opening
    seg = 12
    ring = [(-1.3 + 0.28 * math.cos(math.tau * i / seg), 1.12 + 0.26 * math.sin(math.tau * i / seg), 1.5) for i in range(seg)]
    m.poly(ring, "rail_steel", (0.06, 0.03, 0.02, 0))                                  # mouth (dark)
    m.poly([(-1.3 + 0.2 * math.cos(math.tau * i / seg), 1.12 + 0.18 * math.sin(math.tau * i / seg), 1.505) for i in range(seg)], "glazed", (0.9, 0.35, 0.08, 0))   # glow
    m.poly([(-2.3, 1.9, 0.01), (-0.3, 1.9, 0.01), (-0.6, 3.0, 0.01), (-2.0, 3.0, 0.01)], "plaster", (0.25, 0.22, 0.2, 0))   # soot
    # counter + trays of non
    m.box(-0.2, 0.15, 0.0, 2.2, 0.95, 1.1, "paint_brown", WD, skip=("bottom", "back"))
    m.box(-0.25, 0.95, -0.02, 2.25, 1.0, 1.15, "marble", (0.9, 0.88, 0.84, 0))
    for i in range(6):
        x = 0.15 + (i % 3) * 0.7
        z = 0.3 + (i // 3) * 0.5
        m.cyl(x, 1.0, 1.06, z, 0.22, "plaster", NON, seg=10)
        m.cyl(x, 1.06, 1.065, z, 0.11, "plaster", (0.95, 0.85, 0.65, 0), seg=10)   # stamped centre
    for k in range(3):            # rack on the wall with standing loaves
        y = 1.4 + k * 0.42
        m.box(-0.1, y, 0.0, 2.1, y + 0.03, 0.3, "paint_brown", WD)
        for j in range(5):
            x = 0.1 + j * 0.42
            cy = y + 0.2
            for (rr, zz, cc) in ((0.17, 0.16, NON), (0.08, 0.165, (0.95, 0.85, 0.65, 0))):   # round non on edge, stamped centre
                m.poly([(x + rr * math.cos(math.tau * i / 10), cy + rr * math.sin(math.tau * i / 10), zz) for i in range(10)], "plaster", cc)
            m.box(x - 0.15, y + 0.03, 0.1, x + 0.15, y + 0.06, 0.16, "plaster", NON)
    # awning + sign
    for x in (-2.3, 2.3):
        m.cyl(x, 0.15, 2.85, 1.9, 0.05, "rail_steel", (0.35, 0.37, 0.36, 0), seg=6)
    m.quad((-2.5, 3.2, 0.0), (-2.5, 2.85, 2.1), (2.5, 2.85, 2.1), (2.5, 3.2, 0.0), "enamel", (0.2, 0.5, 0.35, 0))
    m.quad((2.5, 3.18, 0.0), (2.5, 2.83, 2.1), (-2.5, 2.83, 2.1), (-2.5, 3.18, 0.0), "enamel", (0.75, 0.75, 0.72, 0))
    m.box(-1.6, 3.25, 0.0, 1.6, 3.85, 0.06, "enamel", (0.95, 0.85, 0.5, 0), skip=("back",))
    m.cyl(0.0, 3.3, 3.8, 0.065, 0.0, "plaster", NON, seg=10, caps=False)
    m.poly([(0.25 * math.cos(math.tau * i / 12), 3.55 + 0.25 * math.sin(math.tau * i / 12), 0.07) for i in range(12)], "plaster", NON)
    for i in range(6):
        a = math.tau * i / 6
        m.poly([(0.1 * math.cos(a) - 0.02, 3.55 + 0.1 * math.sin(a) - 0.02, 0.072), (0.1 * math.cos(a) + 0.02, 3.55 + 0.1 * math.sin(a) - 0.02, 0.072),
                (0.1 * math.cos(a) + 0.02, 3.55 + 0.1 * math.sin(a) + 0.02, 0.072), (0.1 * math.cos(a) - 0.02, 3.55 + 0.1 * math.sin(a) + 0.02, 0.072)], "plaster", (0.6, 0.35, 0.15, 0))
    return m



def _minaret(m, mx, mz, y0, h, r, BR, ST, TQ, GD):
    """Round brick minaret from y0, shaft height h, radius r: square base, tile bands, gallery with rail,
    glazed lantern and a turquoise cap with a gold finial."""
    m.box(mx - r * 1.2, y0, mz - r * 1.2, mx + r * 1.2, y0 + h * 0.2, mz + r * 1.2, "brick", BR, skip=("bottom",))
    m.box(mx - r * 1.3, y0 + h * 0.2, mz - r * 1.3, mx + r * 1.3, y0 + h * 0.2 + 0.25, mz + r * 1.3, "steps", ST)
    yb = y0 + h * 0.2 + 0.25
    _lathe(m, mx, mz, yb, [(r, 0), (r * 0.88, h * 0.8)], "brick", BR, seg=14)
    for f in (0.3, 0.55, 0.78):
        _lathe(m, mx, mz, yb + h * 0.8 * f, [(r * (1 - 0.12 * f) + 0.03, 0), (r * (1 - 0.12 * f) + 0.02, 0.6)], "glazed", TQ, seg=14)
    yg = yb + h * 0.8
    m.cyl(mx, yg, yg + 0.4, mz, r * 1.45, "steps", ST, seg=14)
    for i in range(14):
        a = math.tau * i / 14
        px, pz = mx + r * 1.38 * math.cos(a), mz + r * 1.38 * math.sin(a)
        m.box(px - 0.04, yg + 0.4, pz - 0.04, px + 0.04, yg + 1.15, pz + 0.04, "rail_steel", (0.85, 0.85, 0.82, 0))
    _lathe(m, mx, mz, yg + 1.12, [(r * 1.42, 0), (r * 1.42, 0.07)], "rail_steel", (0.85, 0.85, 0.82, 0), seg=14)
    _lathe(m, mx, mz, yg + 0.4, [(r * 0.8, 0), (r * 0.8, 2.0)], "glazed", (0.12, 0.2, 0.28, 0), seg=14)
    m.cyl(mx, yg + 2.4, yg + 2.6, mz, r * 1.0, "steps", ST, seg=14)
    _lathe(m, mx, mz, yg + 2.6, [(r * 0.92, 0), (r * 0.86, 0.6), (r * 0.6, 1.1), (0.0, 1.45)], "glazed", TQ, seg=14)
    m.cyl(mx, yg + 4.0, yg + 4.9, mz, 0.05, "gold", GD, seg=6)
    m.cyl(mx, yg + 4.3, yg + 4.5, mz, 0.13, "gold", GD, seg=8)


def _pointed(m, x0, x1, y0, y1, z, mat, col, n=6):
    """Pointed-arch panel facing +z: rectangle x0..x1, y0..y1 with a two-centred arch on top."""
    w = x1 - x0
    xm = (x0 + x1) / 2
    pts = [(x0, y0, z), (x1, y0, z), (x1, y1, z)]
    for i in range(1, n):
        t = i / n
        pts.append((x1 - w / 2 * t, y1 + w * 0.62 * math.sin(math.pi / 2 * t), z))
    pts.append((xm, y1 + w * 0.62, z))
    for i in range(n - 1, 0, -1):
        t = i / n
        pts.append((x0 + w / 2 * t, y1 + w * 0.62 * math.sin(math.pi / 2 * t), z))
    pts.append((x0, y1, z))
    m.poly(pts, mat, col)


def m_jome():
    """Jome masjid (big Friday mosque, 352), modelled from scratch: 40 x 32 m stone platform, a brick prayer
    hall with pointed-arch windows and a tile band, a big turquoise dome on a windowed drum, a tall front
    peshtoq with a tiled pointed niche and carved door, ayvon galleries on carved columns on both sides,
    two minarets at the front corners and a small hovuz in the courtyard. x = long axis, +z = front."""
    m = Mod("jome")
    BR = (0.95, 0.88, 0.78, 0)
    ST = (0.84, 0.82, 0.78, 0)
    TQ = (0.12, 0.58, 0.64, 0)
    BL = (0.1, 0.32, 0.65, 0)
    GD = (1, 0.85, 0.5, 0)
    WD = (0.62, 0.42, 0.26, 0)
    Y = 0.5
    m.box(-20.0, 0.0, -16.0, 20.0, Y, 16.0, "steps", ST, skip=("bottom",))
    m.box(-4.0, 0.0, 16.0, 4.0, 0.25, 16.8, "steps", ST, skip=("bottom",))
    # prayer hall x -14..14, z -14..4, walls to 9
    m.box(-14.0, Y, -14.0, 14.0, 9.0, 4.0, "brick", BR, skip=("bottom",))
    m.box(-14.2, 9.0, -14.2, 14.2, 9.35, 4.2, "steps", ST)
    for k in range(56):
        x0 = -13.9 + k * 0.496
        m.poly([(x0, 8.4, 4.005), (x0 + 0.4, 8.4, 4.005), (x0 + 0.4, 8.8, 4.005), (x0, 8.8, 4.005)], "glazed", TQ if k % 2 else BL)
    for z in (-11.0, -6.0, -1.0):      # side windows (tile arches on both side walls)
        for (xw, sg) in ((14.0, 1), (-14.0, -1)):
            q = [(xw + sg * 0.01, 2.0, z - 0.6), (xw + sg * 0.01, 2.0, z + 0.6), (xw + sg * 0.01, 5.2, z + 0.6), (xw + sg * 0.01, 6.0, z), (xw + sg * 0.01, 5.2, z - 0.6)]
            m.poly(q if sg > 0 else q[::-1], "glazed", (0.12, 0.25, 0.32, 0))
    # drum + big dome at (0, -5)
    _lathe(m, 0.0, -5.0, 9.35, [(6.6, 0), (6.6, 2.85)], "brick", BR, seg=40)
    for i in range(12):
        a = math.tau * (i + 0.5) / 12
        cx, cz = 6.62 * math.cos(a), -5.0 + 6.62 * math.sin(a)
        tx, tz = -math.sin(a) * 0.5, math.cos(a) * 0.5
        m.poly([(cx - tx, 10.0, cz - tz), (cx + tx, 10.0, cz + tz), (cx + tx, 11.5, cz + tz), (cx - tx, 11.5, cz - tz)][::-1], "glazed", (0.1, 0.18, 0.25, 0))
    m.cyl(0.0, 12.2, 12.5, -5.0, 6.85, "steps", ST, seg=40)
    _lathe(m, 0.0, -5.0, 12.5, [(6.7, 0), (6.8, 1.5), (6.3, 3.2), (5.2, 4.8), (3.6, 6.0), (1.8, 6.8), (0.0, 7.1)], "glazed", TQ, seg=40)
    m.cyl(0.0, 19.5, 21.0, -5.0, 0.07, "gold", GD, seg=6)
    m.cyl(0.0, 19.9, 20.2, -5.0, 0.22, "gold", GD, seg=8)
    for sg in (1, -1):
        seg = 8
        outer = [(0.55 * math.cos(-math.pi / 2 + math.pi * i / seg), 21.4 + 0.55 * math.sin(-math.pi / 2 + math.pi * i / seg)) for i in range(seg + 1)]
        inner = [(0.2 + 0.45 * math.cos(-math.pi / 2 + math.pi * i / seg), 21.4 + 0.45 * math.sin(-math.pi / 2 + math.pi * i / seg)) for i in range(seg + 1)]
        for i in range(seg):
            q = [(outer[i][0], outer[i][1], -5.0 + sg * 0.01), (outer[i + 1][0], outer[i + 1][1], -5.0 + sg * 0.01), (inner[i + 1][0], inner[i + 1][1], -5.0 + sg * 0.01), (inner[i][0], inner[i][1], -5.0 + sg * 0.01)]
            m.poly(q if sg > 0 else q[::-1], "gold", GD)
            m.poly(q[::-1] if sg > 0 else q, "gold", GD)
    # peshtoq x -5..5, z 4..6.5, to 15 m
    m.box(-5.0, Y, 4.0, 5.0, 15.0, 6.5, "brick", BR, skip=("bottom", "back"))
    m.box(-5.15, 15.0, 3.9, 5.15, 15.4, 6.65, "steps", ST)
    for k in range(20):
        x0 = -4.85 + k * 0.485
        m.poly([(x0, 14.2, 6.505), (x0 + 0.4, 14.2, 6.505), (x0 + 0.4, 14.75, 6.505), (x0, 14.75, 6.505)], "glazed", TQ if k % 2 else BL)
    _pointed(m, -3.4, 3.4, Y, 8.6, 6.505, "glazed", BL)                    # tile frame
    _pointed(m, -2.9, 2.9, Y, 8.4, 6.51, "plaster", (0.32, 0.24, 0.18, 0))   # niche shadow
    _pointed(m, -2.2, 2.2, 6.4, 7.6, 6.515, "glazed", TQ)                  # tympanum tiles
    m.box(-1.3, Y, 6.51, 1.3, 4.3, 6.56, "paint_brown", (0.45, 0.3, 0.18, 0), skip=("back",))
    for x0 in (-1.22, 0.04):
        for (y0, y1) in ((0.7, 2.2), (2.35, 4.15)):
            m.box(x0 + 0.08, y0, 6.56, x0 + 1.1, y1, 6.6, "paint_brown", WD)
            m.box(x0 + 0.25, y0 + 0.2, 6.6, x0 + 0.93, y1 - 0.2, 6.62, "paint_brown", (0.55, 0.37, 0.22, 0))
    # ayvon galleries both sides of the portal: z 4..11
    for sx in (-1, 1):
        xa, xb = (5.0, 14.0) if sx > 0 else (-14.0, -5.0)
        for i in range(4):
            x = xa + 1.1 + i * (xb - xa - 2.2) / 3
            for z in (10.5, 7.2):
                m.box(x - 0.25, Y, z - 0.25, x + 0.25, Y + 0.3, z + 0.25, "marble", (0.9, 0.88, 0.84, 0), skip=("bottom",))
                m.cyl(x, Y + 0.3, 6.4, z, 0.2, "paint_brown", WD, seg=8)
                for yy in (2.0, 3.6, 5.2):
                    m.cyl(x, yy, yy + 0.09, z, 0.24, "paint_brown", (0.5, 0.33, 0.2, 0), seg=8)
                m.box(x - 0.35, 6.4, z - 0.3, x + 0.35, 6.6, z + 0.3, "paint_brown", WD)
        m.box(xa, 6.6, 4.0, xb, 7.1, 11.0, "plaster", (0.95, 0.94, 0.9, 0), skip=("back",))
        m.box(xa - 0.05, 7.1, 4.0, xb + 0.05, 7.25, 11.1, "steps", ST, skip=("back",))
        m.poly([(xa, 6.599, 4.0), (xb, 6.599, 4.0), (xb, 6.599, 11.0), (xa, 6.599, 11.0)], "glazed", (0.12, 0.42, 0.55, 0))   # painted ceiling
        for k in range(int((xb - xa) / 0.5)):
            x0 = xa + 0.05 + k * 0.5
            m.poly([(x0 + 0.25, 6.65, 11.006), (x0 + 0.47, 6.85, 11.006), (x0 + 0.25, 7.05, 11.006), (x0 + 0.03, 6.85, 11.006)], "glazed", TQ if k % 2 else BL)
        for x in ((xa + 1.5, xa + 4.0) if sx > 0 else (xb - 4.0, xb - 1.5)):     # windows on the hall wall under the ayvon
            _arch_win(m, x - 0.6, x + 0.6, 1.8, 4.2, 4.0, 1)
    # minarets at the front corners
    for sx in (-1, 1):
        _minaret(m, sx * 17.6, 12.6, Y, 26.0, 1.15, BR, ST, TQ, GD)
    # hovuz in the courtyard
    m.box(-3.0, Y, 12.0, 3.0, Y + 0.45, 14.6, "marble", (0.9, 0.88, 0.84, 0), skip=("bottom",))
    m.box(-2.75, Y + 0.3, 12.25, 2.75, Y + 0.31, 14.35, "glazed", (0.15, 0.45, 0.55, 0))
    return m



def _tyre(m, cx, cy, cz, r=0.32, w=0.2, axis="z", seg=12):
    """Car tyre: black ring (outer tread + two side walls with a hole); axis = 'z' (standing, facing +z) or 'y' (lying)."""
    BK = (0.07, 0.07, 0.07, 0)
    n0 = len(m.f)
    ri = r * 0.55
    for i in range(seg):
        a0, a1 = math.tau * i / seg, math.tau * (i + 1) / seg
        c0, s0, c1, s1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1)
        if axis == "z":
            P = lambda rr, c, s, d: (cx + rr * c, cy + rr * s, cz + d)
        else:
            P = lambda rr, c, s, d: (cx + rr * c, cy + d, cz + rr * s)
        h = w / 2
        m.poly([P(r, c0, s0, -h), P(r, c1, s1, -h), P(r, c1, s1, h), P(r, c0, s0, h)] if axis == "z" else [P(r, c0, s0, h), P(r, c1, s1, h), P(r, c1, s1, -h), P(r, c0, s0, -h)], "rail_steel", BK)
        for d, sg in ((h, 1), (-h, -1)):
            q = [P(ri, c0, s0, d), P(ri, c1, s1, d), P(r, c1, s1, d), P(r, c0, s0, d)]
            m.poly(q if (sg > 0) == (axis == "z") else q[::-1], "rail_steel", BK)
    for idx, mat, uvs, col in m.f[n0:]:     # two-sided: lying and standing tyres are seen from every side
        m.poly([m.v[i] for i in reversed(idx)], mat, col)
    # rim
    if axis == "z":
        m.poly([(cx + ri * math.cos(math.tau * i / seg), cy + ri * math.sin(math.tau * i / seg), cz + 0.02) for i in range(seg)], "aluminium", (0.7, 0.7, 0.7, 0))


def m_qassob():
    """Qassobxona / go'sht do'koni front (356), set against a facade: tiled sill, a glass display counter with
    cuts of red meat, fat and qazi, a rail with hooks and hanging lamb quarters, a chopping block (stump)
    with a cleaver, a scale, a red-white awning and a sign. Origin = wall face, x along the wall, +z = out."""
    m = Mod("qassob")
    RED = (0.6, 0.12, 0.1, 0)
    MEAT = (0.62, 0.16, 0.14, 0)
    FAT = (0.95, 0.9, 0.82, 0)
    m.box(-2.4, 0.0, 0.0, 2.4, 0.12, 1.9, "steps", (0.84, 0.82, 0.78, 0), skip=("bottom", "back"))
    # display counter
    m.box(-1.9, 0.12, 0.0, 1.0, 0.8, 0.95, "enamel", (0.92, 0.92, 0.9, 0), skip=("bottom", "back"))
    m.box(-1.9, 0.8, 0.0, 1.0, 0.82, 0.95, "marble", (0.9, 0.88, 0.84, 0))
    m.glass(-1.85, 0.82, 0.95, 1.25, 0.96, kind=kit.GLASS_SHOP, seed=0.4)
    m.box(-1.9, 1.25, 0.0, 1.0, 1.28, 0.97, "aluminium", (0.75, 0.75, 0.75, 0))
    for i in range(8):
        x = -1.7 + i * 0.34
        c = MEAT if i % 3 else FAT
        m.box(x, 0.82, 0.25, x + 0.28, 0.9 + 0.03 * (i % 2), 0.75, "plaster", c)
        if i % 3 == 0:
            m.box(x + 0.04, 0.9, 0.4, x + 0.24, 0.92, 0.6, "plaster", MEAT)
    # hook rail + hanging quarters under the awning
    m.box(-2.2, 2.35, 1.15, 2.2, 2.4, 1.2, "rail_steel", (0.7, 0.7, 0.7, 0))
    for k, x in enumerate((-1.6, -0.9, 1.3, 1.9)):
        m.box(x - 0.01, 2.0, 1.165, x + 0.01, 2.35, 1.185, "rail_steel", (0.7, 0.7, 0.7, 0))
        _lathe(m, x, 1.175, 1.35, [(0.0, 0), (0.12, 0.08), (0.17, 0.3), (0.13, 0.55), (0.06, 0.65), (0.0, 0.68)], "plaster", MEAT if k % 2 else (0.7, 0.22, 0.18, 0), seg=8)
        m.box(x - 0.1, 1.55, 1.175 + 0.12, x + 0.08, 1.75, 1.175 + 0.14, "plaster", FAT)
    # chopping block + cleaver, scale
    m.cyl(1.6, 0.12, 0.85, 0.6, 0.32, "paint_brown", (0.55, 0.38, 0.24, 0), seg=10)
    m.cyl(1.6, 0.85, 0.86, 0.6, 0.3, "paint_brown", (0.72, 0.55, 0.38, 0), seg=10)
    m.box(1.5, 0.86, 0.5, 1.8, 0.88, 0.62, "aluminium", (0.82, 0.82, 0.82, 0))
    m.box(1.45, 0.86, 0.56, 1.52, 0.9, 0.82, "paint_brown", (0.3, 0.2, 0.12, 0))
    m.box(0.3, 1.28, 0.3, 0.75, 1.35, 0.65, "enamel", (0.92, 0.92, 0.9, 0))
    m.box(0.45, 1.35, 0.4, 0.62, 1.55, 0.45, "enamel", (0.2, 0.2, 0.22, 0))
    # awning (red / white stripes) + posts + sign
    for x in (-2.3, 2.3):
        m.cyl(x, 0.12, 2.75, 1.85, 0.05, "rail_steel", (0.35, 0.37, 0.36, 0), seg=6)
    for k in range(10):
        x0 = -2.5 + k * 0.5
        c = RED if k % 2 else (0.95, 0.95, 0.93, 0)
        m.quad((x0, 3.1, 0.0), (x0, 2.75, 2.05), (x0 + 0.5, 2.75, 2.05), (x0 + 0.5, 3.1, 0.0), "enamel", c)
        m.quad((x0 + 0.5, 3.08, 0.0), (x0 + 0.5, 2.73, 2.05), (x0, 2.73, 2.05), (x0, 3.08, 0.0), "enamel", (0.8, 0.78, 0.76, 0))
        m.quad((x0, 2.55, 2.05), (x0 + 0.5, 2.55, 2.05), (x0 + 0.5, 2.75, 2.05), (x0, 2.75, 2.05), "enamel", c)
    m.box(-1.5, 3.15, 0.0, 1.5, 3.75, 0.06, "enamel", RED, skip=("back",))
    for k in range(5):        # white lettering strokes
        x0 = -1.2 + k * 0.5
        m.poly([(x0, 3.3, 0.062), (x0 + 0.32, 3.3, 0.062), (x0 + 0.32, 3.6, 0.062), (x0, 3.6, 0.062)], "plastic_white", (0.96, 0.96, 0.94, 0))
    return m


def m_ustaxona():
    """Avto ustaxona / vulkanizatsiya front (357), set against a facade: wide service opening with the
    roller shutter rolled up, an oily concrete apron, a two-post lift with arms, stacks of tyres, a tyre on a
    post as the sign, a workbench with a vice, oil drums, a trolley jack and a compressor. Origin = wall face,
    x along the wall, +z = out."""
    m = Mod("ustaxona")
    GR = (0.55, 0.55, 0.53, 0)
    BL = (0.12, 0.3, 0.62, 0)
    m.box(-3.4, 0.0, 0.0, 3.4, 0.06, 4.0, "plaster", GR, skip=("bottom", "back"))   # concrete apron
    for (x, z, r) in ((-0.8, 1.6, 0.7), (0.9, 2.4, 0.5), (0.2, 0.9, 0.45)):    # oil stains
        m.poly([(x + r * math.cos(math.tau * i / 10), 0.062, z + r * 0.7 * math.sin(math.tau * i / 10)) for i in range(10)][::-1], "plaster", (0.18, 0.17, 0.16, 0))
    # opening (dark interior) + rolled shutter box + side posts
    m.poly([(-2.2, 0.06, 0.01), (2.2, 0.06, 0.01), (2.2, 3.0, 0.01), (-2.2, 3.0, 0.01)], "plaster", (0.08, 0.08, 0.08, 0))
    m.box(-2.4, 3.0, 0.0, 2.4, 3.4, 0.35, "enamel", (0.7, 0.72, 0.72, 0), skip=("back",))
    for x in (-2.35, 2.35):
        m.box(x - 0.08, 0.06, 0.0, x + 0.08, 3.0, 0.1, "rail_steel", (0.5, 0.52, 0.52, 0), skip=("back",))
    # two-post lift just inside/outside the opening
    for x in (-1.5, 1.5):
        m.box(x - 0.15, 0.06, 0.4, x + 0.15, 3.2, 0.7, "enamel", BL, skip=("bottom",))
        m.box(x - 0.1, 0.9, 0.7, x + 0.1, 1.0, 2.1, "enamel", BL)              # arms
        m.box(x - 0.12, 0.06, 2.0, x + 0.12, 0.9, 2.2, "rail_steel", (0.2, 0.2, 0.2, 0))
    m.box(-1.6, 3.2, 0.4, 1.6, 3.3, 0.7, "enamel", BL)
    # tyre stacks
    for (x, z, n) in ((-2.95, 0.6, 5), (-2.95, 1.35, 3), (2.95, 0.7, 4)):
        for k in range(n):
            _tyre(m, x, 0.16 + k * 0.21, z, r=0.32, w=0.2, axis="y")
    # tyre sign on a post by the road
    m.cyl(3.1, 0.06, 2.4, 3.6, 0.05, "rail_steel", (0.35, 0.37, 0.36, 0), seg=6)
    _tyre(m, 3.1, 2.75, 3.6, r=0.42, w=0.22, axis="z")
    m.box(2.65, 2.0, 3.53, 3.55, 2.3, 3.56, "enamel", (0.95, 0.8, 0.15, 0))
    # workbench + vice, drums, jack, compressor
    m.box(-2.2, 0.06, 2.6, -1.0, 0.9, 3.2, "rail_steel", (0.35, 0.36, 0.38, 0), skip=("bottom",))
    m.box(-2.25, 0.9, 2.55, -0.95, 0.95, 3.25, "paint_brown", (0.5, 0.35, 0.22, 0))
    m.box(-1.4, 0.95, 2.75, -1.2, 1.1, 2.95, "enamel", BL)
    for (x, z, c) in ((2.6, 2.0, (0.15, 0.35, 0.6, 0)), (2.6, 2.65, (0.6, 0.15, 0.12, 0))):
        m.cyl(x, 0.06, 0.95, z, 0.29, "enamel", c, seg=10)
    m.box(0.2, 0.06, 3.0, 0.5, 0.22, 3.9, "enamel", (0.75, 0.1, 0.1, 0))
    m.box(0.25, 0.22, 3.75, 0.45, 0.45, 3.85, "enamel", (0.75, 0.1, 0.1, 0))
    m.hcyl(-0.6, 0.0, 0.4, 3.5, 0.25, "enamel", (0.85, 0.2, 0.12, 0), seg=10)
    m.box(-0.55, 0.06, 3.3, -0.05, 0.15, 3.7, "rail_steel", (0.2, 0.2, 0.2, 0))
    return m


def m_garaj(v):
    """Garajlar qatori bay (358): one 3.2 m bay of a row behind panel blocks, so bays put side by side make a
    continuous row. v0 = painted steel box, v1 = brick box with a rusty door, v2 = steel box with the right leaf
    swung open (dark inside, shelves, tyres). Door leaves (and the steel body) take the instance paint
    (COLOR.a = 1). Shed roof of bitumen sloping back with a drip edge. Origin = door face centre at ground,
    x along the row, +z = out (door side), body to -z."""
    m = Mod("garaj%d" % v)
    W, D, HF, HB = 1.6, 5.6, 2.45, 2.2
    PAINT = (1.0, 1.0, 1.0, 1)
    BODY = (0.86, 0.86, 0.86, 1) if v != 1 else (0.95, 0.9, 0.84, 0)
    bmat = "paint_white" if v != 1 else "brick"
    # body: side walls (shared look between bays), back wall, front frame above/around the door
    m.poly([(W, 0.0, 0.0), (W, 0.0, -D), (W, HB, -D), (W, HF, 0.0)], bmat, BODY)
    m.poly([(-W, 0.0, -D), (-W, 0.0, 0.0), (-W, HF, 0.0), (-W, HB, -D)], bmat, BODY)
    m.poly([(W, 0.0, -D), (-W, 0.0, -D), (-W, HB, -D), (W, HB, -D)], bmat, BODY)
    m.poly([(-W, 2.12, 0.0), (W, 2.12, 0.0), (W, HF, 0.0), (-W, HF, 0.0)], bmat, BODY)
    for x0, x1 in ((-W, -1.38), (1.38, W)):
        m.poly([(x0, 0.0, 0.0), (x1, 0.0, 0.0), (x1, 2.12, 0.0), (x0, 2.12, 0.0)], bmat, BODY)
    # roof: bitumen slab with front overhang + drip edge, a patch and a stone holding the sheet down
    RF = (0.6, 0.6, 0.6, 0)
    m.poly([(-W - 0.04, HF + 0.06, 0.3), (W + 0.04, HF + 0.06, 0.3), (W + 0.04, HB + 0.06, -D - 0.1), (-W - 0.04, HB + 0.06, -D - 0.1)], "bitumen", RF)
    m.poly([(-W - 0.04, HF, 0.3), (-W - 0.04, HB, -D - 0.1), (W + 0.04, HB, -D - 0.1), (W + 0.04, HF, 0.3)], "rail_steel", (0.35, 0.35, 0.35, 0))
    m.box(-W - 0.04, HF - 0.08, 0.26, W + 0.04, HF + 0.07, 0.32, "rail_steel", (0.4, 0.4, 0.4, 0), skip=("bottom",))
    if v != 2:
        m.poly([(-0.9, HF + 0.065, -1.2), (0.3, HF + 0.065 - 0.06, -1.9), (0.1, HF + 0.065 - 0.12, -2.9), (-1.1, HF + 0.065 - 0.06, -2.2)], "bitumen", (0.42, 0.42, 0.42, 0))
        m.box(0.7, HF + 0.02, -3.0, 0.95, HF + 0.12, -2.75, "plaster", (0.7, 0.68, 0.64, 0), skip=("bottom",))
    # door frame (angle steel) and threshold
    FR = (0.3, 0.3, 0.3, 0)
    m.box(-1.42, 0.0, 0.0, 1.42, 0.08, 0.06, "rail_steel", FR, skip=("bottom", "back"))
    m.box(-1.42, 2.06, 0.0, 1.42, 2.14, 0.05, "rail_steel", FR, skip=("back",))
    for x in (-1.42, 1.34):
        m.box(x, 0.0, 0.0, x + 0.08, 2.14, 0.05, "rail_steel", FR, skip=("back", "bottom"))
    m.box(-1.5, 0.0, 0.0, 1.5, 0.12, 0.45, "plaster", (0.62, 0.61, 0.58, 0), skip=("bottom", "back"))   # concrete sill
    # leaves: left closed always; right closed or swung 95 deg out
    def leaf(x0, x1, z, wicket):
        m.poly([(x0, 0.1, z), (x1, 0.1, z), (x1, 2.04, z), (x0, 2.04, z)], "paint_white", PAINT)
        for y in (0.55, 1.45):   # stiffener ribs
            m.box(x0 + 0.05, y, z, x1 - 0.05, y + 0.05, z + 0.025, "paint_white", PAINT, skip=("back",))
        for y in (0.3, 1.8):     # hinges
            hx = x0 - 0.02 if x0 < 0 else x1 + 0.02
            m.box(hx - 0.03, y, z, hx + 0.03, y + 0.12, z + 0.05, "rail_steel", FR, skip=("back",))
        if wicket:
            m.poly([(x0 + 0.25, 0.25, z + 0.027), (x0 + 0.95, 0.25, z + 0.027), (x0 + 0.95, 1.9, z + 0.027), (x0 + 0.25, 1.9, z + 0.027)], "paint_white", (0.88, 0.88, 0.88, 1))
    leaf(-1.34, 0.0, 0.02, True)
    if v == 2:
        # open leaf standing out at the hinge side, both faces painted
        x = 1.34
        m.poly([(x, 0.1, 0.03), (x, 0.1, 1.37), (x, 2.04, 1.37), (x, 2.04, 0.03)], "paint_white", PAINT)
        m.poly([(x + 0.02, 0.1, 1.37), (x + 0.02, 0.1, 0.03), (x + 0.02, 2.04, 0.03), (x + 0.02, 2.04, 1.37)], "paint_white", PAINT)
        # dark interior: floor, back, inner walls visible through the opening, shelf, tyres, a canister
        DK = (0.1, 0.1, 0.1, 0)
        m.poly([(-W + 0.06, 0.02, -0.01), (W - 0.06, 0.02, -0.01), (W - 0.06, 0.02, -D + 0.1), (-W + 0.06, 0.02, -D + 0.1)], "plaster", (0.22, 0.21, 0.2, 0))
        m.poly([(-W + 0.06, 0.0, -D + 0.1), (W - 0.06, 0.0, -D + 0.1), (W - 0.06, HB - 0.05, -D + 0.1), (-W + 0.06, HB - 0.05, -D + 0.1)], "plaster", DK)
        m.poly([(W - 0.06, 0.0, -D + 0.1), (W - 0.06, 0.0, -0.01), (W - 0.06, 2.1, -0.01), (W - 0.06, HB - 0.05, -D + 0.1)], "plaster", (0.14, 0.14, 0.14, 0))
        X0 = -W + 0.06
        m.poly([(X0, 0.0, -0.01), (X0, 0.0, -D + 0.1), (X0, 2.1, -D + 0.1), (X0, 2.1, -0.01)], "plaster", (0.12, 0.12, 0.12, 0))
        m.poly([(0.0, 0.1, 0.0), (-1.34, 0.1, 0.0), (-1.34, 2.04, 0.0), (0.0, 2.04, 0.0)], "paint_white", (0.5, 0.5, 0.5, 1))   # inside of the closed leaf
        m.poly([(-W + 0.06, 2.1, -D + 0.1), (W - 0.06, 2.1, -D + 0.1), (W - 0.06, 2.1, -0.01), (-W + 0.06, 2.1, -0.01)], "plaster", (0.08, 0.08, 0.08, 0))
        for y in (0.9, 1.5):
            m.box(1.0, y, -4.8, 1.5, y + 0.04, -2.0, "wood_boards", (0.45, 0.32, 0.2, 0))
        for k in range(3):
            _tyre(m, 0.7, 0.13 + k * 0.21, -4.6, r=0.3, w=0.2, axis="y")
        m.box(1.05, 0.02, -1.2, 1.35, 0.45, -0.95, "enamel", (0.2, 0.45, 0.2, 0))
    else:
        leaf(0.0, 1.34, 0.02, False)
        m.box(-0.05, 0.1, 0.02, 0.05, 2.04, 0.05, "rail_steel", FR, skip=("back",))   # overlap strip
        m.box(-0.12, 1.0, 0.05, 0.12, 1.06, 0.07, "rail_steel", FR)                  # hasp
        m.box(-0.05, 0.86, 0.07, 0.05, 1.0, 0.11, "aluminium", (0.55, 0.5, 0.35, 0))  # padlock
    # painted bay number + rust streaks under the hinges and along the bottom
    m.poly([(-1.0, 1.62, 0.05), (-0.62, 1.62, 0.05), (-0.62, 1.84, 0.05), (-1.0, 1.84, 0.05)], "paint_white", (0.95, 0.95, 0.92, 0))
    RU = (0.4, 0.27, 0.18, 0)
    rh = 0.28 if v == 1 else 0.14     # rust creeping up from the wet bottom edge of the leaves
    xe = 1.3 if v != 2 else 0.0
    m.poly([(-1.3, 0.1, 0.048), (xe, 0.1, 0.048), (xe, 0.1 + rh * 0.7, 0.048), (-1.3, 0.1 + rh, 0.048)], "paint_brown", RU)
    if v != 2:
        m.poly([(-0.03, 0.75, 0.115), (0.03, 0.75, 0.115), (0.02, 0.86, 0.115), (-0.02, 0.86, 0.115)], "paint_brown", RU)   # under the padlock
    return m


def _strut(m, p0, p1, w, mat, col):
    """Square bar of width w from p0 to p1 in any direction (crane lattice, rebar); four sides, no caps."""
    d = [p1[i] - p0[i] for i in range(3)]
    L = math.sqrt(sum(c * c for c in d)) or 1.0
    d = [c / L for c in d]
    a = (0.0, 1.0, 0.0) if abs(d[1]) < 0.9 else (1.0, 0.0, 0.0)
    u = (a[1] * d[2] - a[2] * d[1], a[2] * d[0] - a[0] * d[2], a[0] * d[1] - a[1] * d[0])
    n = math.sqrt(sum(c * c for c in u))
    u = tuple(c / n for c in u)
    v = (d[1] * u[2] - d[2] * u[1], d[2] * u[0] - d[0] * u[2], d[0] * u[1] - d[1] * u[0])
    h = w / 2
    ring = [tuple(h * (cu * u[i] + sv * v[i]) for i in range(3)) for cu, sv in ((1, 1), (-1, 1), (-1, -1), (1, -1))]
    for k in range(4):
        r0, r1 = ring[k], ring[(k + 1) % 4]
        m.poly([tuple(p0[i] + r0[i] for i in range(3)), tuple(p0[i] + r1[i] for i in range(3)),
                tuple(p1[i] + r1[i] for i in range(3)), tuple(p1[i] + r0[i] for i in range(3))], mat, col)


def m_karkas():
    """Qurilish maydoni (359): monolithic concrete frame of a new 5-storey block going up, 18 x 12 m. Columns on
    a 6 m grid, four finished slabs, the top storey only columns with rebar sticking out and formwork boards,
    a concrete stair core, brick infill started on the ground floor. Centred on the origin, +z = street side."""
    m = Mod("karkas")
    C = (0.7, 0.69, 0.66, 0)
    FH, NF = 3.0, 5
    xs, zs = (-9.0, -3.0, 3.0, 9.0), (-6.0, 0.0, 6.0)
    for f in range(NF):
        y0 = f * FH + (0.22 if f else 0.0)
        top = (f + 1) * FH if f < NF - 1 else f * FH + 1.6
        for x in xs:
            for z in zs:
                m.box(x - 0.2, y0, z - 0.2, x + 0.2, top, z + 0.2, "plaster", C, skip=("bottom",) if f == 0 else ("bottom", "top") if f < NF - 1 else ("bottom",))
                if f == NF - 1:
                    for (dx, dz) in ((-0.12, -0.12), (0.12, 0.12), (-0.12, 0.12)):
                        m.box(x + dx - 0.015, top, z + dz - 0.015, x + dx + 0.015, top + 0.9, z + dz + 0.015, "rail_steel", (0.35, 0.22, 0.15, 0), skip=("bottom",))
        if f < NF - 1:   # slab with a slightly darker edge band
            sy = (f + 1) * FH
            m.box(-9.4, sy, -6.4, 9.4, sy + 0.22, 6.4, "plaster", (0.74, 0.73, 0.7, 0))
    # stair core (lift shaft) one storey higher, with a formwork crate on top
    m.box(-2.6, 0.0, -6.3, 0.4, NF * FH + 0.6, -3.4, "plaster", (0.66, 0.65, 0.62, 0), skip=("bottom",))
    m.box(-2.7, NF * FH + 0.6, -6.4, 0.5, NF * FH + 1.6, -3.3, "wood_boards", (0.75, 0.6, 0.42, 0), skip=("bottom",))
    # formwork boards + props on the top slab
    m.box(3.2, (NF - 1) * FH + 0.22, -5.8, 8.8, (NF - 1) * FH + 0.3, -0.4, "wood_boards", (0.72, 0.58, 0.4, 0))
    for (x, z) in ((3.6, -5.2), (8.4, -5.2), (3.6, -1.0), (8.4, -1.0)):
        m.cyl(x, (NF - 1) * FH + 0.3, (NF - 1) * FH + 1.5, z, 0.04, "rail_steel", (0.55, 0.3, 0.12, 0), seg=5, caps=False)
    # brick infill started on the ground floor, back and one side
    m.box(-8.8, 0.0, -6.15, 2.8, 1.6, -5.85, "brick", (0.95, 0.85, 0.75, 0), skip=("bottom",))
    m.box(-9.15, 0.0, -5.8, -8.85, 2.2, 5.8, "brick", (0.95, 0.85, 0.75, 0), skip=("bottom",))
    # safety netting strips hanging on the street face of storeys 3-4
    for f in (2, 3):
        y = f * FH + 0.22
        m.quad((-9.4, y, 6.42), (9.4, y, 6.42), (9.4, y + 1.1, 6.42), (-9.4, y + 1.1, 6.42), "plastic_white", (0.25, 0.55, 0.3, 0))
        m.quad((9.4, y, 6.41), (-9.4, y, 6.41), (-9.4, y + 1.1, 6.41), (9.4, y + 1.1, 6.41), "plastic_white", (0.2, 0.45, 0.25, 0))
    return m


def m_kran():
    """Tower crane (359): lattice mast 1.6 m square, 34 m to the slewing ring, operator cab, 38 m jib with a
    trolley and hook, 11 m counter-jib with concrete counterweights, apex with tie bars. Yellow paint. Origin =
    mast foot (concrete pad), jib along +x."""
    m = Mod("kran")
    Y = (0.95, 0.74, 0.12, 0)
    H, S, B = 34.0, 0.8, 2.4
    m.box(-2.0, 0.0, -2.0, 2.0, 0.6, 2.0, "plaster", (0.62, 0.61, 0.58, 0), skip=("bottom",))
    for sx, sz in ((-S, -S), (S, -S), (S, S), (-S, S)):
        m.box(sx - 0.07, 0.6, sz - 0.07, sx + 0.07, H, sz + 0.07, "enamel", Y, skip=("bottom",))
    n = int((H - 0.6) / B)
    faces = (((-S, -S), (S, -S)), ((S, -S), (S, S)), ((S, S), (-S, S)), ((-S, S), (-S, -S)))
    for k in range(n):
        y0, y1 = 0.6 + k * B, 0.6 + (k + 1) * B
        for (a, b) in faces:
            _strut(m, (a[0], y1, a[1]), (b[0], y1, b[1]), 0.06, "enamel", Y)
            _strut(m, (a[0], y0, a[1]) if k % 2 else (b[0], y0, b[1]), (b[0], y1, b[1]) if k % 2 else (a[0], y1, a[1]), 0.05, "enamel", Y)   # zigzag diagonal
    # slewing unit + cab on the jib side
    m.box(-1.1, H, -1.1, 1.1, H + 1.0, 1.1, "enamel", Y)
    m.box(0.9, H - 0.4, -1.9, 2.5, H + 1.6, -0.6, "enamel", (0.92, 0.92, 0.9, 0))
    m.quad((2.51, H + 0.5, -1.8), (2.51, H + 0.5, -0.7), (2.51, H + 1.5, -0.7), (2.51, H + 1.5, -1.8), "plaster", (0.15, 0.2, 0.25, 0))
    # jib: triangular lattice, two bottom chords + one top chord
    J, JB = 38.0, 2.5
    yb, yt, zw = H + 1.0, H + 2.4, 0.6
    for z in (-zw, zw):
        m.box(1.1, yb, z - 0.06, J, yb + 0.12, z + 0.06, "enamel", Y)
    m.box(1.1, yt - 0.06, -0.06, J - 1.0, yt + 0.06, 0.06, "enamel", Y)
    x = 1.1
    k = 0
    while x + JB <= J:
        x1 = x + JB
        for z in (-zw, zw):
            _strut(m, (x, yb + 0.06, z), (x1 - JB / 2, yt, 0.0), 0.05, "enamel", Y)
            _strut(m, (x1 - JB / 2, yt, 0.0), (x1, yb + 0.06, z), 0.05, "enamel", Y)
        _strut(m, (x1, yb + 0.06, -zw), (x1, yb + 0.06, zw), 0.05, "enamel", Y)
        x = x1
        k += 1
    # counter-jib with walkway + counterweights
    CJ = 11.0
    for z in (-zw, zw):
        m.box(-CJ, yb, z - 0.07, -1.1, yb + 0.16, z + 0.07, "enamel", Y)
    m.box(-CJ, yb + 0.16, -zw, -1.1, yb + 0.2, zw, "rail_steel", (0.4, 0.4, 0.4, 0))
    m.box(-CJ + 0.2, yb - 2.2, -1.0, -CJ + 3.4, yb + 0.1, 1.0, "plaster", (0.68, 0.67, 0.64, 0))
    # apex + tie bars to the jib and counter-jib
    m.box(-0.5, H + 1.0, -0.5, 0.5, H + 7.0, 0.5, "enamel", Y)
    _strut(m, (0.0, H + 7.0, 0.0), (J * 0.62, yt, 0.0), 0.05, "rail_steel", (0.3, 0.3, 0.3, 0))
    _strut(m, (0.0, H + 7.0, 0.0), (-CJ + 1.0, yb + 0.16, 0.0), 0.05, "rail_steel", (0.3, 0.3, 0.3, 0))
    # trolley + cable + hook block
    TX = 22.0
    m.box(TX - 0.7, yb - 0.4, -0.8, TX + 0.7, yb, 0.8, "enamel", (0.3, 0.3, 0.3, 0))
    m.box(TX - 0.03, 14.0, -0.03, TX + 0.03, yb - 0.4, 0.03, "rail_steel", (0.2, 0.2, 0.2, 0), skip=("bottom", "top"))
    m.box(TX - 0.35, 13.2, -0.25, TX + 0.35, 14.0, 0.25, "enamel", (0.9, 0.25, 0.12, 0))
    m.box(TX - 0.05, 12.7, -0.05, TX + 0.05, 13.2, 0.05, "rail_steel", (0.25, 0.25, 0.25, 0))
    # name board on the counter-jib side (own company: "Shahar Qurilish")
    m.box(-7.5, yb + 0.25, zw + 0.08, -2.0, yb + 1.25, zw + 0.12, "enamel", (0.15, 0.35, 0.65, 0))
    return m


def m_qfence():
    """Construction fence panel (359), 3 m: profiled steel sheet 2.2 m high on square posts with a top rail;
    sheet takes the instance paint. Origin = panel centre at ground, x along the fence, +z = street side."""
    m = Mod("qfence")
    P = (1.0, 1.0, 1.0, 1)
    for sgn in (1, -1):
        q = [(-1.5, 0.05, 0.0), (1.5, 0.05, 0.0), (1.5, 2.2, 0.0), (-1.5, 2.2, 0.0)]
        m.poly(q if sgn > 0 else [(x, y, -0.005) for (x, y, z) in q[::-1]], "corrugated", P)
    m.box(-1.5, 2.2, -0.04, 1.5, 2.26, 0.03, "rail_steel", (0.4, 0.4, 0.4, 0))
    m.box(-1.55, 0.0, -0.12, -1.45, 2.3, -0.02, "rail_steel", (0.35, 0.35, 0.35, 0), skip=("bottom",))
    m.quad((-1.5, 0.0, 0.005), (1.5, 0.0, 0.005), (1.5, 0.18, 0.005), (-1.5, 0.18, 0.005), "plaster", (0.45, 0.38, 0.3, 0))   # mud splash
    return m


def m_bytovka():
    """Site cabin (bytovka) for the workers (359): steel container 6 x 2.4 x 2.6 m on blocks, door, window
    with bars, step, gas bottle, a kettle on the step. Origin = centre at ground, door on +z."""
    m = Mod("bytovka")
    W = (0.86, 0.86, 0.84, 1)
    m.box(-3.0, 0.25, -1.2, 3.0, 2.85, 1.2, "corrugated", W)
    m.box(-3.05, 2.85, -1.25, 3.05, 2.92, 1.25, "rail_steel", (0.4, 0.4, 0.4, 0))
    for x in (-2.6, 2.6):
        m.box(x - 0.2, 0.0, -1.0, x + 0.2, 0.25, 1.0, "plaster", (0.6, 0.59, 0.56, 0), skip=("bottom",))
    m.box(-2.2, 0.35, 1.2, -1.3, 2.3, 1.23, "door_steel", (0.6, 0.6, 0.6, 0))
    m.box(-2.3, 0.0, 1.23, -1.2, 0.3, 1.8, "wood_boards", (0.6, 0.48, 0.34, 0), skip=("bottom",))
    kit.frame_rect(m, 0.0, 1.2, 1.4, 2.2, 1.2, 0.06, 0.06, "enamel", (0.9, 0.9, 0.9, 0))
    m.quad((0.06, 1.26, 1.205), (1.34, 1.26, 1.205), (1.34, 2.14, 1.205), (0.06, 2.14, 1.205), "plaster", (0.12, 0.15, 0.18, 0))
    for x in (0.35, 0.7, 1.05):
        m.box(x - 0.012, 1.26, 1.21, x + 0.012, 2.14, 1.235, "rail_steel", (0.3, 0.3, 0.3, 0))
    m.cyl(2.5, 0.0, 1.3, 1.55, 0.16, "enamel", (0.85, 0.2, 0.12, 0), seg=10)
    return m


def m_qum():
    """Site materials (359): a sand heap, a pallet of bricks wrapped in film, a bundle of rebar on timber
    sleepers and a wheelbarrow. Origin = centre at ground."""
    m = Mod("qum")
    SA = (0.85, 0.72, 0.52, 0)
    n, r, h = 12, 2.0, 1.1
    for i in range(n):
        a0, a1 = math.tau * i / n, math.tau * (i + 1) / n
        j0 = 1.0 + 0.12 * math.sin(i * 2.3)
        j1 = 1.0 + 0.12 * math.sin((i + 1) * 2.3)
        m.poly([(-1.2 + r * j1 * math.cos(a1), 0.0, r * j1 * math.sin(a1)), (-1.2 + r * j0 * math.cos(a0), 0.0, r * j0 * math.sin(a0)), (-1.2, h, 0.0)], "plaster", SA)
    m.box(1.0, 0.0, -1.6, 2.0, 0.14, -0.6, "wood_boards", (0.6, 0.48, 0.34, 0), skip=("bottom",))
    m.box(1.05, 0.14, -1.55, 1.95, 1.0, -0.65, "brick", (0.95, 0.82, 0.7, 0))
    for z in (0.7, 1.9):
        m.box(0.6, 0.0, z - 0.06, 3.0, 0.1, z + 0.06, "wood_boards", (0.5, 0.4, 0.3, 0), skip=("bottom",))
    for k in range(9):
        y = 0.12 + (k % 3) * 0.035
        zz = 0.9 + (k // 3) * 0.035 + (k % 3) * 0.012
        m.hcyl(0.4, 3.4, y, zz, 0.014, "rail_steel", (0.38, 0.24, 0.16, 0), seg=4)
    # wheelbarrow
    m.box(-0.2, 0.35, 1.6, 0.5, 0.62, 2.3, "enamel", (0.2, 0.45, 0.25, 0))
    m.hcyl(0.1, 0.2, 0.17, 2.5, 0.17, "rubber", (0.1, 0.1, 0.1, 0), seg=10)
    for x in (-0.15, 0.45):
        _strut(m, (0.15, 0.17, 2.5), (x, 0.45, 1.4), 0.03, "rail_steel", (0.3, 0.3, 0.3, 0))
        _strut(m, (x, 0.45, 1.4), (x, 0.55, 0.9), 0.035, "rail_steel", (0.3, 0.3, 0.3, 0))
    return m


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = argv[0] if argv else "assets/bldkit/mh.glb"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    import houses
    mods = [m_gate(v) for v in range(4)] + [m_gate(v, True) for v in range(4)] + [m_gate_wood(), m_gate_planks(), m_gate_forged(), m_post(), m_suri(), m_firewood(), m_tap(), m_gate_canopy()] + [m_wall(v) for v in range(4)] + [m_wall_paxsa(), m_wall_dado(5), m_wall_dado(6), m_wall_brick(), m_wall_prof()] + [m_gas_bend(), m_wall_green(0), m_wall_green(1), m_emeter(), m_tandir(), m_flowerbed(), m_shamiyona(), m_pitch(), m_flag(), m_veranda(), m_campus_gate(), m_clinic(), m_mfy(), m_masjid(), m_choyxona(), m_hammom(), m_novvoy(), m_jome(), m_qassob(), m_ustaxona()] + [m_garaj(v) for v in range(3)] + [m_karkas(), m_kran(), m_qfence(), m_bytovka(), m_qum()] + houses.house_mods()
    mats = kit.make_mats()
    tris = 0
    for m in mods:
        if m.name in ("masjid", "choyxona", "hammom", "jome", "karkas", "bytovka"):   # big walls: tile the 4 m atlas regions instead of streaking
            houses.tile_uv(m)
    for i, m in enumerate(mods):
        o = kit.to_bpy(m, mats)
        o.location = (i * 14.0, 0, 0)
        t = sum(len(f[0]) - 2 for f in m.f)
        tris += t
        print("module %-12s %6d tris" % (m.name, t))
    print("mahalla modules", len(mods), "tris", tris)
    bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_vertex_color='ACTIVE', export_all_vertex_colors=True,
                              export_materials='PLACEHOLDER', export_yup=True, export_apply=True, export_normals=True)


if __name__ == "__main__":
    main()
