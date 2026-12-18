"""Modular facade kit for Tashkent buildings, modelled from scratch in Blender (bpy), no downloaded assets.

A kit is a set of modules. Each module is one facade bay (BW wide) by one storey (FH high), modelled with
real depth: panel seams, window reveals, frames, sashes, sills, balconies, entrance porches and canopies.
The game (scripts/bld_kit.gd) tiles modules along every edge of an OSM footprint.

Module space (game / glTF coords): X along the facade (-BW/2 .. BW/2), Y up (0 .. module height),
+Z out of the building. The wall plane is z = 0. Blender coords are (x, -z, y).

Materials: "atlas" (all opaque parts, UVs box-projected in metres into the region of atlas.py) and "glass"
(UV 0..1 over each pane; COLOR = pane width/4, height/4, random seed, kind) for the window shader.
Vertex COLOR on atlas faces: rgb = colour multiplier, a = 1 where the building tint applies.

    bv/bin/python tools/bldkit/kit.py -- p5 assets/bldkit/p5.glb
"""
import math
import random
import sys

import bpy
import bmesh

REGION = {n: i for i, n in enumerate([
    "panel", "plinth", "paint_white", "paint_brown", "aluminium", "door_steel", "rail_steel", "corrugated",
    "steps", "bitumen", "brick", "plaster", "rubber", "plastic_white", "wood_boards", "enamel",
    "marble", "glazed", "gold", "limestone"])}
ROWS = 5     # atlas is 4 regions wide, 5 high
PAD = 0.03   # metres kept clear at region edges (mip bleed)

SIMPLE = False   # True while building the light "_lo" variants (seen from LO_D = 90 m to 230 m)

GLASS_WIN, GLASS_BALC, GLASS_STAIR, GLASS_LAMP, GLASS_SHOP = 0.0, 0.25, 0.5, 0.75, 1.0
WALLMAT = "panel"   # b4 (g'isht uylar) uchun "brick": devor yuzasi materiali shu o'zgaruvchidan olinadi


class Mod:
    """Collects quads/triangles for one module."""

    def __init__(self, name):
        self.name = name
        self.v = []      # (x, y, z)
        self.f = []      # (indices, mat, uvs or None, color)
        self.smooth = set()   # face indices shaded smooth (domes, round shafts)

    # ---- primitives
    def poly(self, pts, mat, col=(1, 1, 1, 1), uvs=None):
        i0 = len(self.v)
        self.v.extend(pts)
        self.f.append((list(range(i0, i0 + len(pts))), mat, uvs, col))

    def quad(self, a, b, c, d, mat, col=(1, 1, 1, 1)):
        self.poly([a, b, c, d], mat, col)

    def box(self, x0, y0, z0, x1, y1, z1, mat, col=(1, 1, 1, 1), skip=()):
        """Axis-aligned box. skip: faces to leave out: 'back' (-z), 'front', 'bottom', 'top', 'left', 'right'."""
        P = lambda x, y, z: (x, y, z)
        if "front" not in skip:
            self.quad(P(x0, y0, z1), P(x1, y0, z1), P(x1, y1, z1), P(x0, y1, z1), mat, col)
        if "back" not in skip:
            self.quad(P(x1, y0, z0), P(x0, y0, z0), P(x0, y1, z0), P(x1, y1, z0), mat, col)
        if "top" not in skip:
            self.quad(P(x0, y1, z1), P(x1, y1, z1), P(x1, y1, z0), P(x0, y1, z0), mat, col)
        if "bottom" not in skip:
            self.quad(P(x0, y0, z0), P(x1, y0, z0), P(x1, y0, z1), P(x0, y0, z1), mat, col)
        if "left" not in skip:
            self.quad(P(x0, y0, z0), P(x0, y0, z1), P(x0, y1, z1), P(x0, y1, z0), mat, col)
        if "right" not in skip:
            self.quad(P(x1, y0, z1), P(x1, y0, z0), P(x1, y1, z0), P(x1, y1, z1), mat, col)

    def cyl(self, cx, y0, y1, cz, r, mat, col=(1, 1, 1, 1), seg=8, caps=True):
        """Vertical cylinder."""
        pts = [(cx + r * math.cos(2 * math.pi * i / seg), cz + r * math.sin(2 * math.pi * i / seg)) for i in range(seg)]
        for i in range(seg):
            a, b = pts[i], pts[(i + 1) % seg]
            self.quad((a[0], y0, a[1]), (a[0], y1, a[1]), (b[0], y1, b[1]), (b[0], y0, b[1]), mat, col)
        if caps:
            self.poly([(p[0], y1, p[1]) for p in pts], mat, col)
            self.poly([(p[0], y0, p[1]) for p in reversed(pts)], mat, col)

    def hcyl(self, x0, x1, cy, cz, r, mat, col=(1, 1, 1, 1), seg=8):
        """Horizontal cylinder along X (rails, pipes)."""
        pts = [(cy + r * math.cos(2 * math.pi * i / seg), cz + r * math.sin(2 * math.pi * i / seg)) for i in range(seg)]
        for i in range(seg):
            a, b = pts[i], pts[(i + 1) % seg]
            self.quad((x0, a[0], a[1]), (x0, b[0], b[1]), (x1, b[0], b[1]), (x1, a[0], a[1]), mat, col)

    def glass(self, x0, y0, x1, y1, z, kind=GLASS_WIN, seed=None):
        """One glass pane facing +Z. COLOR carries the pane size and a seed for the window shader."""
        s = random.random() if seed is None else seed
        col = ((x1 - x0) / 4.0, (y1 - y0) / 4.0, s, kind)
        self.poly([(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], "glass", col,
                  uvs=[(0, 0), (1, 0), (1, 1), (0, 1)])

    # ---- building parts
    def wall(self, W, H, holes, mat="panel", col=(1, 1, 1, 1), seam=0.025, z=0.0, y0=0.0, seams=True):
        """Wall plane z=const from x=-W/2..W/2, y=y0..y0+H, with rectangular holes [(x0,y0,x1,y1)],
        and V-groove panel joints at the module border (seam)."""
        if mat == "panel" and WALLMAT != "panel":
            mat = WALLMAT
            seams = False
        X0, X1, Y0, Y1 = -W / 2, W / 2, y0, y0 + H
        s = seam if seams else 0.0
        ix0, ix1, iy0, iy1 = X0 + s, X1 - s, Y0 + s, Y1 - s
        # split inner rect around holes: vertical cuts at hole x's, then fill cells not inside a hole
        xs = sorted({ix0, ix1, *[h[0] for h in holes], *[h[2] for h in holes]})
        ys = sorted({iy0, iy1, *[h[1] for h in holes], *[h[3] for h in holes]})
        for i in range(len(xs) - 1):
            for j in range(len(ys) - 1):
                cx, cy = (xs[i] + xs[i + 1]) / 2, (ys[j] + ys[j + 1]) / 2
                if any(h[0] < cx < h[2] and h[1] < cy < h[3] for h in holes):
                    continue
                self.quad((xs[i], ys[j], z), (xs[i + 1], ys[j], z), (xs[i + 1], ys[j + 1], z), (xs[i], ys[j + 1], z), mat, col)
        if s > 0:
            d = z - 0.02
            col = (col[0] * 0.55, col[1] * 0.55, col[2] * 0.52, col[3])   # joints: dark mastic
            self.quad((X0, Y0, d), (ix0, iy0, z), (ix0, iy1, z), (X0, Y1, d), mat, col)       # left
            self.quad((ix1, iy0, z), (X1, Y0, d), (X1, Y1, d), (ix1, iy1, z), mat, col)       # right
            self.quad((X0, Y0, d), (X1, Y0, d), (ix1, iy0, z), (ix0, iy0, z), mat, col)       # bottom
            self.quad((ix0, iy1, z), (ix1, iy1, z), (X1, Y1, d), (X0, Y1, d), mat, col)       # top

    def reveal(self, x0, y0, x1, y1, depth, mat="panel", col=(1, 1, 1, 1), z=0.0, back=True):
        """Jamb faces of a hole, from the wall plane back to z-depth (facing into the hole)."""
        if mat == "panel" and WALLMAT != "panel":
            mat = WALLMAT
        b = z - depth
        self.quad((x0, y1, b), (x0, y1, z), (x0, y0, z), (x0, y0, b), mat, col)      # left jamb faces +x
        self.quad((x1, y1, z), (x1, y1, b), (x1, y0, b), (x1, y0, z), mat, col)      # right jamb faces -x
        self.quad((x0, y1, b), (x1, y1, b), (x1, y1, z), (x0, y1, z), mat, col)      # head faces -y
        self.quad((x0, y0, z), (x1, y0, z), (x1, y0, b), (x0, y0, b), mat, col)      # bottom faces +y
        if back:
            self.quad((x0, y0, b), (x1, y0, b), (x1, y1, b), (x0, y1, b), mat, (0.25, 0.25, 0.25, 0))  # dark back (behind glass)


# ------------------------------------------------------------------ windows

def frame_rect(m, x0, y0, x1, y1, z, w, d, mat, col=(1, 1, 1, 1)):
    """Rectangular frame of bar width w and depth d with its front at z."""
    m.box(x0, y0, z - d, x0 + w, y1, z, mat, col, skip=("back",))
    m.box(x1 - w, y0, z - d, x1, y1, z, mat, col, skip=("back",))
    m.box(x0 + w, y0, z - d, x1 - w, y0 + w, z, mat, col, skip=("back", "left", "right"))
    m.box(x0 + w, y1 - w, z - d, x1 - w, y1, z, mat, col, skip=("back", "left", "right"))


def window(m, x0, y0, x1, y1, style, kind=GLASS_WIN, depth=0.26):
    """Window in a hole: reveal, frame, sashes, glass and an outer sill.
    style: 'wood' (old double frame with fortochka), 'wood_brown', 'pvc' (white plastic), 'alu'."""
    m.reveal(x0, y0, x1, y1, depth)
    fz = -depth + 0.08          # frame front
    if SIMPLE:
        # far variant: outer frame, mullion and transom as flat strips over one pane (same silhouette)
        mat = {"wood": "paint_white", "wood_brown": "paint_brown", "pvc": "plastic_white"}.get(style, "aluminium")
        fw = 0.07
        frame_rect(m, x0, y0, x1, y1, fz, fw, 0.07, mat)
        m.glass(x0 + fw, y0 + fw, x1 - fw, y1 - fw, fz - 0.035, kind)
        xm = (x0 + x1) / 2 if style != "pvc" or (x1 - x0) < 1.2 else x0 + (x1 - x0) * 0.62
        if style != "alu":
            m.quad((xm - 0.04, y0 + fw, fz - 0.02), (xm + 0.04, y0 + fw, fz - 0.02), (xm + 0.04, y1 - fw, fz - 0.02), (xm - 0.04, y1 - fw, fz - 0.02), mat)
        if style in ("wood", "wood_brown"):
            ytr = y1 - 0.48
            m.quad((x0 + fw, ytr - 0.035, fz - 0.02), (x1 - fw, ytr - 0.035, fz - 0.02), (x1 - fw, ytr + 0.035, fz - 0.02), (x0 + fw, ytr + 0.035, fz - 0.02), mat)
        m.quad((x0 - 0.04, y0, -0.06), (x1 + 0.04, y0, -0.06), (x1 + 0.04, y0 - 0.035, 0.06), (x0 - 0.04, y0 - 0.035, 0.06), "aluminium")
        return
    if style in ("wood", "wood_brown"):
        mat = "paint_white" if style == "wood" else "paint_brown"
        fw = 0.065
        frame_rect(m, x0, y0, x1, y1, fz, fw, 0.07, mat)
        xm = (x0 + x1) / 2
        m.box(xm - 0.035, y0 + fw, fz - 0.07, xm + 0.035, y1 - fw, fz, mat, skip=("back",))   # mullion
        ytr = y1 - 0.48
        m.box(x0 + fw, ytr - 0.03, fz - 0.07, x1 - fw, ytr + 0.03, fz, mat, skip=("back",))   # transom
        # sashes (slightly recessed) with fortochka in the upper left
        for (a, b, c, d2) in [(x0 + fw, y0 + fw, xm - 0.035, ytr - 0.03), (xm + 0.035, y0 + fw, x1 - fw, ytr - 0.03),
                              (x0 + fw, ytr + 0.03, xm - 0.035, y1 - fw), (xm + 0.035, ytr + 0.03, x1 - fw, y1 - fw)]:
            frame_rect(m, a, b, c, d2, fz - 0.01, 0.04, 0.04, mat)
            m.glass(a + 0.04, b + 0.04, c - 0.04, d2 - 0.04, fz - 0.035, kind)
    elif style == "pvc":
        fw = 0.075
        frame_rect(m, x0, y0, x1, y1, fz + 0.01, fw, 0.08, "plastic_white")
        xm = x0 + (x1 - x0) * (0.5 if (x1 - x0) < 1.2 else 0.62)
        m.box(xm - 0.04, y0 + fw, fz - 0.07, xm + 0.04, y1 - fw, fz + 0.01, "plastic_white", skip=("back",))
        for (a, b, c, d2) in [(x0 + fw, y0 + fw, xm - 0.04, y1 - fw), (xm + 0.04, y0 + fw, x1 - fw, y1 - fw)]:
            frame_rect(m, a, b, c, d2, fz, 0.055, 0.05, "plastic_white")
            m.glass(a + 0.055, b + 0.055, c - 0.055, d2 - 0.055, fz - 0.03, kind)
        # handle
        m.box(xm - 0.1, (y0 + y1) / 2 - 0.07, fz, xm - 0.08, (y0 + y1) / 2 + 0.05, fz + 0.035, "plastic_white", (0.9, 0.9, 0.9, 0))
    else:   # alu
        fw = 0.05
        frame_rect(m, x0, y0, x1, y1, fz, fw, 0.06, "aluminium")
        m.glass(x0 + fw, y0 + fw, x1 - fw, y1 - fw, fz - 0.03, kind)
    # galvanised drip sill outside, slanting down and out
    m.quad((x0 - 0.04, y0, -0.06), (x1 + 0.04, y0, -0.06), (x1 + 0.04, y0 - 0.035, 0.06), (x0 - 0.04, y0 - 0.035, 0.06), "aluminium")
    m.quad((x0 - 0.04, y0 - 0.035, 0.06), (x1 + 0.04, y0 - 0.035, 0.06), (x1 + 0.04, y0 - 0.06, 0.065), (x0 - 0.04, y0 - 0.06, 0.065), "aluminium")


def bars(m, x0, y0, x1, y1, z=0.05):
    """Ground-floor window grille (very common in Tashkent): a sunburst-free simple steel grid with a frame."""
    col = (1, 1, 1, 0)
    r = 0.012
    if SIMPLE:   # flat front strips only
        n = max(3, int((x1 - x0) / 0.13))
        for i in range(0, n + 1):
            x = x0 + (x1 - x0) * i / n
            m.quad((x - 0.015, y0, z), (x + 0.015, y0, z), (x + 0.015, y1, z), (x - 0.015, y1, z), "rail_steel", col)
        for yy in (y0, y0 + (y1 - y0) * 0.33, y0 + (y1 - y0) * 0.66, y1):
            m.quad((x0, yy - 0.015, z + 0.002), (x1, yy - 0.015, z + 0.002), (x1, yy + 0.015, z + 0.002), (x0, yy + 0.015, z + 0.002), "rail_steel", col)
        return
    m.box(x0 - 0.03, y0 - 0.03, z - 0.02, x1 + 0.03, y0, z + 0.02, "rail_steel", col)
    m.box(x0 - 0.03, y1, z - 0.02, x1 + 0.03, y1 + 0.03, z + 0.02, "rail_steel", col)
    m.box(x0 - 0.03, y0, z - 0.02, x0, y1, z + 0.02, "rail_steel", col)
    m.box(x1, y0, z - 0.02, x1 + 0.03, y1, z + 0.02, "rail_steel", col)
    n = max(3, int((x1 - x0) / 0.13))
    for i in range(1, n):
        x = x0 + (x1 - x0) * i / n
        m.box(x - r, y0, z - r, x + r, y1, z + r, "rail_steel", col, skip=("top", "bottom"))
    for yy in (y0 + (y1 - y0) * 0.33, y0 + (y1 - y0) * 0.66):
        m.box(x0, yy - r, z - r, x1, yy + r, z + r, "rail_steel", col, skip=("left", "right"))
    # an arc at the top: a few short bars forming a fan, typical for 70s grilles
    cx = (x0 + x1) / 2
    for k in range(5):
        a = math.pi * (0.15 + 0.7 * k / 4)
        ex, ey = cx + math.cos(a) * (x1 - x0) * 0.32, y1 - 0.04 - math.sin(a) * 0.0
        m.quad((cx - r, y0 + (y1 - y0) * 0.66, z + r), (cx + r, y0 + (y1 - y0) * 0.66, z + r), (ex + r, y1 - 0.02, z + r), (ex - r, y1 - 0.02, z + r), "rail_steel", col)


# ------------------------------------------------------------------ styles

class Style:
    def __init__(self, name, BW, FH, PL, PAR, win_w, win_h, sill, ENT=16.5):
        self.name, self.BW, self.FH, self.PL, self.PAR, self.ENT = name, BW, FH, PL, PAR, ENT
        self.win_w, self.win_h, self.sill = win_w, win_h, sill


P5 = Style("p5", BW=3.2, FH=2.8, PL=0.9, PAR=0.5, win_w=1.46, win_h=1.48, sill=0.86)
B4 = Style("b4", BW=3.3, FH=3.0, PL=0.6, PAR=0.75, win_w=1.5, win_h=1.62, sill=0.8, ENT=14.0)
P9 = Style("p9", BW=3.0, FH=2.8, PL=1.2, PAR=0.9, win_w=1.5, win_h=1.5, sill=0.82, ENT=22.0)


def m_window(st, style, bars_=False, gf=False, two=False):
    """Typical bay with one window (or a pair: room + narrow kitchen window)."""
    name = "win_%s%s%s%s" % (style, "_two" if two else "", "_gf" if gf else "", "_bars" if bars_ else "")
    m = Mod(name)
    y0 = st.PL if gf else 0.0
    holes = []
    if two:
        holes = [(-1.25, y0 + st.sill, 0.05, y0 + st.sill + st.win_h), (0.45, y0 + st.sill, 1.15, y0 + st.sill + st.win_h)]
    else:
        holes = [(-st.win_w / 2, y0 + st.sill, st.win_w / 2, y0 + st.sill + st.win_h)]
    m.wall(st.BW, st.FH, holes, y0=y0)
    if gf:
        plinth(m, st)
    for h in holes:
        window(m, *h, style)
        if WALLMAT == "brick":
            lintel(m, *h)
        if bars_:
            bars(m, *h)
    return m


def m_win_aband(st, kind, gf=False):
    """Tashlandiq bino derazasi (360): same bay as m_window, but the house stands empty. kind 'broken': grey,
    peeling frame with a missing sash, a few glass shards left in the corners, dark empty room behind;
    'board': hole boarded up with nailed planks. Clean walls, no graffiti. Never lit at night (no glass)."""
    m = Mod("win_aband_%s%s" % (kind, "_gf" if gf else ""))
    y0 = st.PL if gf else 0.0
    x0, y1b, x1, y1 = -st.win_w / 2, y0 + st.sill, st.win_w / 2, y0 + st.sill + st.win_h
    m.wall(st.BW, st.FH, [(x0, y1b, x1, y1)], y0=y0)
    if gf:
        plinth(m, st)
    d = 0.16
    m.reveal(x0, y1b, x1, y1, d)
    if WALLMAT == "brick":
        lintel(m, x0, y1b, x1, y1)
    DK = (0.07, 0.07, 0.07, 0)
    m.quad((x0, y1b, -d - 0.6), (x1, y1b, -d - 0.6), (x1, y1, -d - 0.6), (x0, y1, -d - 0.6), "plaster", DK)   # empty room
    m.quad((x0, y1b, -d), (x1, y1b, -d), (x1, y1b, -d - 0.6), (x0, y1b, -d - 0.6), "plaster", (0.1, 0.1, 0.1, 0))
    if kind == "board":
        for k, yy in enumerate((0.15, 0.38, 0.62, 0.85)):
            y = y1b + (y1 - y1b) * yy
            t = 0.04 * (1.5 - k) * (1 if k % 2 else -1)
            m.poly([(x0 - 0.08, y - 0.08 + t, 0.035), (x1 + 0.08, y - 0.08 - t, 0.035), (x1 + 0.08, y + 0.08 - t, 0.035), (x0 - 0.08, y + 0.08 + t, 0.035)],
                   "wood_boards", (0.52, 0.45, 0.37, 0))
        return m
    FR = (0.62, 0.6, 0.56, 0)       # old paint gone grey
    fz, fw = -d + 0.08, 0.07
    frame_rect(m, x0, y1b, x1, y1, fz, fw, 0.07, "paint_white", FR)
    xm = (x0 + x1) / 2
    m.box(xm - 0.035, y1b + fw, fz - 0.07, xm + 0.035, y1 - fw, fz, "paint_white", FR)           # mullion
    m.box(x0 + fw, y1 - 0.42, fz - 0.07, xm - 0.035, y1 - 0.36, fz, "paint_white", FR)          # left transom
    SH = (0.55, 0.62, 0.64, 0)
    for (a, b, c) in (((x0 + fw, y1 - fw), (x0 + fw + 0.32, y1 - fw), (x0 + fw, y1 - fw - 0.26)),
                      ((xm - 0.035, y1b + fw), (xm - 0.035, y1b + fw + 0.38), (xm - 0.3, y1b + fw)),
                      ((x1 - fw, y1b + fw), (x1 - fw - 0.2, y1b + fw), (x1 - fw, y1b + fw + 0.5))):
        tri = [(a[0], a[1], fz - 0.035), (b[0], b[1], fz - 0.035), (c[0], c[1], fz - 0.035)]
        area = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        m.poly(tri if area > 0 else tri[::-1], "plastic_white", SH)   # glass shards left in the corners
    if not SIMPLE:   # a left sash hanging open on one hinge
        m.poly([(x0 + fw, y1b + 0.1, fz), (x0 + fw - 0.05, y1b + 0.12, fz + 0.5), (x0 + fw - 0.05, y1 - 0.5, fz + 0.5), (x0 + fw, y1 - 0.45, fz)], "paint_white", FR)
        m.poly([(x0 + fw, y1 - 0.45, fz - 0.01), (x0 + fw - 0.05, y1 - 0.5, fz + 0.49), (x0 + fw - 0.05, y1b + 0.12, fz + 0.49), (x0 + fw, y1b + 0.1, fz - 0.01)], "paint_white", FR)
    m.box(x0 - 0.05, y1b - 0.05, -0.02, x1 + 0.05, y1b, 0.1, "rail_steel", (0.45, 0.4, 0.36, 0))   # rusty tin sill
    return m


def lintel(m, x0, y0, x1, y1):
    """G'isht devordagi deraza: tepasida beton peremichka, ikki yonida biroz bo'rtib turgan g'isht hoshiya."""
    m.box(x0 - 0.14, y1, 0.0, x1 + 0.14, y1 + 0.2, 0.035, "plaster", (0.92, 0.9, 0.86, 0), skip=("back",))
    if not SIMPLE:
        for xa, xb in ((x0 - 0.12, x0), (x1, x1 + 0.12)):
            m.box(xa, y0 - 0.06, 0.0, xb, y1, 0.02, "brick", (0.96, 0.93, 0.9, 1), skip=("back",))


def plinth(m, st, vent=True):
    """Basement plinth: darker concrete, slightly proud of the wall, with a small vent opening."""
    W = st.BW
    m.wall(W, st.PL, [(-0.22, 0.18, 0.22, 0.4)] if vent else [], mat="plinth", z=0.03, seam=0.015)
    if vent:
        m.reveal(-0.22, 0.18, 0.22, 0.4, 0.2, mat="plinth", z=0.03)
        for i in range(4):
            x = -0.22 + 0.44 * (i + 0.5) / 4
            m.box(x - 0.008, 0.18, -0.02, x + 0.008, 0.4, 0.0, "rail_steel", (0.6, 0.6, 0.6, 0))
    # plinth top drip (cement wash)
    m.box(-W / 2, st.PL - 0.04, 0.0, W / 2, st.PL, 0.06, "plinth", skip=("back", "left", "right"))


def m_blank(st, gf=False, orn=False):
    m = Mod("blank%s%s" % ("_gf" if gf else "", "_orn" if orn else ""))
    y0 = st.PL if gf else 0.0
    m.wall(st.BW, st.FH, [], y0=y0)
    if orn:
        # raised geometric relief on end walls (Tashkent panel blocks often carried such patterns)
        for i in range(3):
            for j in range(2):
                cx = -st.BW / 2 + st.BW * (i + 0.5) / 3
                cy = y0 + st.FH * (j + 0.5) / 2
                r = 0.38
                pts = [(cx, cy - r, 0.0), (cx + r, cy, 0.0), (cx, cy + r, 0.0), (cx - r, cy, 0.0)]
                top = [(cx, cy - r * 0.6, 0.05), (cx + r * 0.6, cy, 0.05), (cx, cy + r * 0.6, 0.05), (cx - r * 0.6, cy, 0.05)]
                for k in range(4):
                    m.quad(pts[k], pts[(k + 1) % 4], top[(k + 1) % 4], top[k], "panel", (0.93, 0.92, 0.9, 1))
                m.poly(top, "panel", (0.97, 0.96, 0.94, 1))
    if gf:
        plinth(m, st)
    return m


def m_balcony(st, kind, top=False):
    """Bay with a cantilever balcony: door + window behind, concrete slab, and the residents' own front:
    'open' (steel rail + corrugated sheet), 'alu' (aluminium glazing), 'diy' (boards + old frames)."""
    m = Mod("balc_%s%s" % (kind, "_top" if top else ""))
    door = (-1.2, 0.02, -0.42, 2.22)
    win = (-0.3, st.sill, 1.2, st.sill + st.win_h)
    m.wall(st.BW, st.FH, [door, win])
    ws = "wood" if kind in ("open", "diy") else "pvc"
    window(m, *win, ws, kind=GLASS_BALC)
    window(m, *door, ws, kind=GLASS_BALC)
    D = 1.05             # balcony depth
    W2 = st.BW / 2 - 0.12
    # slab (balcony floor), with a little drip edge
    m.box(-W2, -0.16, 0.0, W2, 0.0, D, "panel", (0.92, 0.91, 0.89, 1), skip=("back",))
    if kind == "open":
        # steel frame + corrugated fill
        hh = 1.0
        m.box(-W2, 0.0, D - 0.05, W2, hh, D - 0.03, "corrugated", (0.95, 0.95, 0.93, 1), skip=())
        for s in (-1, 1):
            m.box(s * W2 - 0.02, 0.0, 0.05, s * W2 + 0.02, hh, D - 0.03, "corrugated", (0.95, 0.95, 0.93, 1))
        m.hcyl(-W2, W2, hh + 0.02, D - 0.04, 0.025, "rail_steel")
        for s in (-1, 1):
            m.box(s * W2 - 0.025, 0.0, D - 0.07, s * W2 + 0.025, hh + 0.04, D - 0.01, "rail_steel")
        # washing line between the side walls
        for k in range(0 if SIMPLE else 3):
            m.hcyl(-W2 + 0.05, W2 - 0.05, 2.1, 0.3 + k * 0.25, 0.008, "plastic_white", (0.85, 0.85, 0.82, 0), seg=4)
    else:
        # lower parapet
        # 'pvc' = newer white plastic glazing over a white plastic panel, 'pvct' = the same over a painted teal sheet
        pm = {"alu": "corrugated", "pvc": "plastic_white", "pvct": "plastic_white"}.get(kind, "wood_boards")
        pc = {"alu": (0.95, 0.95, 0.93, 1), "pvc": (0.95, 0.95, 0.93, 0), "pvct": srgb(138, 192, 186)}.get(kind, (1, 1, 1, 0))
        m.box(-W2, 0.0, D - 0.06, W2, 1.0, D, pm, pc)
        for s in (-1, 1):
            m.box(s * W2 - 0.03, 0.0, 0.03, s * W2 + 0.03, 1.0, D, pm, pc)
        # glazing up to the slab above
        ytop = st.FH - 0.16
        fm = {"alu": "aluminium", "pvc": "plastic_white", "pvct": "plastic_white"}.get(kind, "paint_white")
        n = 3 if kind in ("pvc", "pvct") else 4
        m.box(-W2, 1.0, D - 0.07, W2, 1.06, D + 0.02, fm)
        m.box(-W2, ytop - 0.05, D - 0.07, W2, ytop, D + 0.02, fm)
        for i in range(n + 1):
            x = -W2 + 2 * W2 * i / n
            m.box(x - 0.025, 1.06, D - 0.07, x + 0.025, ytop - 0.05, D + 0.01, fm)
        for i in range(n):
            xa = -W2 + 2 * W2 * i / n + 0.025
            xb = -W2 + 2 * W2 * (i + 1) / n - 0.025
            zz = D - 0.035 - (0.02 if i % 2 else 0.0)
            m.glass(xa, 1.06, xb, ytop - 0.05, zz, GLASS_BALC)
        for s in (-1, 1):   # side glazing / boards
            sx = s * W2
            m.box(sx - 0.03, 1.0, 0.03, sx + 0.03, ytop, D, "wood_boards" if kind == "diy" else fm)
        if top:   # residents' roof over the top balcony
            m.quad((-W2 - 0.1, st.FH + 0.05, -0.02), (W2 + 0.1, st.FH + 0.05, -0.02), (W2 + 0.1, ytop + 0.15, D + 0.15),
                   (-W2 - 0.1, ytop + 0.15, D + 0.15), "corrugated", (0.75, 0.78, 0.8, 0))
    return m


def m_entrance(st, canopy="slab"):
    """Podyezd entrance on the ground floor: steel door with intercom, number plate, lamp, concrete canopy
    and three steps. The door sits at the half-landing level, a little above the ground."""
    m = Mod("entrance")
    dy = 0.45
    dw = 1.2
    door = (-dw / 2, dy, dw / 2, dy + 2.15)
    m.wall(st.BW, st.FH + st.PL, [door])
    m.reveal(*door, 0.2)
    # door leaf (two leaves, the wide one with a vision panel), frame
    fz = -0.12
    frame_rect(m, door[0], door[1], door[2], door[3], fz, 0.05, 0.05, "door_steel")
    m.box(door[0] + 0.05, dy + 0.0, fz - 0.06, 0.18, dy + 2.1, fz - 0.02, "door_steel")
    m.box(0.2, dy + 0.0, fz - 0.06, door[2] - 0.05, dy + 2.1, fz - 0.02, "door_steel", (0.92, 0.92, 0.92, 0))
    m.box(0.12, dy + 1.0, fz - 0.02, 0.15, dy + 1.2, fz + 0.02, "aluminium")                    # handle
    m.box(-0.3, dy + 1.45, fz - 0.02, -0.02, dy + 1.85, fz - 0.01, "rubber", (1.3, 1.3, 1.3, 0))  # vision panel
    # horizontal stiffener ribs on the door (pressed steel look)
    for yy in (() if SIMPLE else (dy + 0.35, dy + 0.75, dy + 1.25)):
        m.box(door[0] + 0.1, yy, fz - 0.02, 0.12, yy + 0.04, fz - 0.005, "door_steel", (0.85, 0.85, 0.85, 0))
    # intercom panel right of the door
    ix = dw / 2 + 0.22
    m.box(ix - 0.08, dy + 1.25, 0.0, ix + 0.08, dy + 1.55, 0.03, "aluminium")
    for r in range(0 if SIMPLE else 4):
        for c in range(3):
            m.box(ix - 0.05 + c * 0.04, dy + 1.3 + r * 0.04, 0.03, ix - 0.03 + c * 0.04, dy + 1.32 + r * 0.04, 0.036, "rubber")
    m.box(ix - 0.06, dy + 1.48, 0.03, ix + 0.06, dy + 1.53, 0.035, "rubber", (2.0, 2.4, 2.6, 0))   # display
    # entrance number plate (blue enamel) and flats list above it
    m.box(-0.22, dy + 2.35, 0.0, 0.22, dy + 2.55, 0.02, "enamel", (0.12, 0.3, 0.62, 0))
    m.box(-0.19, dy + 2.38, 0.02, 0.19, dy + 2.52, 0.024, "enamel", (0.95, 0.95, 0.95, 0))
    # canopy
    cy = dy + 2.4
    if canopy == "slab":
        m.box(-1.35, cy + 0.32, 0.0, 1.35, cy + 0.46, 1.55, "panel", (0.9, 0.89, 0.86, 1), skip=("back",))
        m.box(-1.35, cy + 0.46, 1.45, 1.35, cy + 0.52, 1.55, "bitumen")
        for s in (-1, 1):   # steel tie rods to the wall
            x = s * 1.2
            m.quad((x - 0.01, cy + 1.3, 0.0), (x + 0.01, cy + 1.3, 0.0), (x + 0.01, cy + 0.46, 1.45), (x - 0.01, cy + 0.46, 1.45), "rail_steel")
    # lamp under the canopy
    m.box(-0.12, cy + 0.12, 0.0, 0.12, cy + 0.3, 0.12, "plastic_white", (0.85, 0.85, 0.85, 0))
    m.glass(-0.1, cy + 0.14, 0.1, cy + 0.28, 0.121, GLASS_LAMP, 0.5)
    # porch slab and steps
    m.box(-1.25, 0.0, 0.0, 1.25, dy, 1.3, "steps", skip=("back",))
    for k in range(3):
        h = dy - (k + 1) * dy / 3
        m.box(-1.0, 0.0, 1.3 + k * 0.3, 1.0, h, 1.3 + (k + 1) * 0.3, "steps", skip=("back",))
    # side railing on the steps
    for s in (-1, 1):
        x = s * 1.1
        m.box(x - 0.02, dy, 1.25, x + 0.02, dy + 0.9, 1.29, "rail_steel")
        m.box(x - 0.02, 0.0, 2.15, x + 0.02, 0.9, 2.19, "rail_steel")
        m.quad((x, dy + 0.9, 1.27), (x, dy + 0.9 + 0.04, 1.27), (x, 0.94, 2.17), (x, 0.9, 2.17), "rail_steel")
        m.quad((x, 0.9, 2.17), (x, 0.94, 2.17), (x, dy + 0.94, 1.27), (x, dy + 0.9, 1.27), "rail_steel")
    # notice board left of the door: steel frame with taped notices (water off, "sotiladi", meeting)
    bx0, bx1, by0, by1 = -1.3, -0.78, dy + 1.05, dy + 1.7
    m.box(bx0, by0, 0.0, bx1, by1, 0.025, "aluminium", (0.6, 0.62, 0.62, 0))
    m.box(bx0 + 0.03, by0 + 0.03, 0.025, bx1 - 0.03, by1 - 0.03, 0.03, "wood_boards", (0.75, 0.6, 0.45, 0))
    if not SIMPLE:
        rng = random.Random(77)
        notes = [(0.95, 0.95, 0.92), (0.98, 0.94, 0.7), (0.9, 0.93, 0.98), (0.97, 0.97, 0.97), (0.98, 0.85, 0.85)]
        for k in range(6):
            w, h = 0.13 + rng.random() * 0.07, 0.17 + rng.random() * 0.06
            x = bx0 + 0.05 + rng.random() * (bx1 - bx0 - 0.1 - w)
            y = by0 + 0.05 + rng.random() * (by1 - by0 - 0.1 - h)
            m.box(x, y, 0.03 + k * 0.001, x + w, y + h, 0.032 + k * 0.001, "plaster", (*notes[k % len(notes)], 0))
            for r in range(3):   # printed lines
                yy = y + h - 0.04 - r * 0.035
                m.box(x + 0.015, yy, 0.0325 + k * 0.001, x + w * (0.85 - 0.15 * (r % 2)), yy + 0.008, 0.0335 + k * 0.001, "rubber", (1.6, 1.6, 1.6, 0))
    # bench beside the steps: concrete legs, painted slats, facing the steps
    if True:
        x0, x1, z0, z1 = -1.62, -1.28, 1.5, 2.8
        for zz in (z0 + 0.1, z1 - 0.18):
            m.box(x0 + 0.04, 0.0, zz, x1 - 0.04, 0.42, zz + 0.08, "panel", (0.85, 0.84, 0.8, 0))
        slat = (0.25, 0.45, 0.3, 0)
        for k in range(1 if SIMPLE else 3):
            xa = x0 + 0.02 + k * 0.11
            m.box(xa, 0.42, z0, xa + 0.09 if not SIMPLE else x1, 0.46, z1, "wood_boards", slat)
        for k in range(1 if SIMPLE else 2):    # backrest on the wall side
            yy = 0.58 + k * 0.16
            m.box(x0 - 0.02, yy, z0, x0 + 0.02, yy + 0.1, z1, "wood_boards", slat)
        for zz in (z0 + 0.12, z1 - 0.16):
            m.box(x0 - 0.02, 0.42, zz, x0 + 0.02, 0.84, zz + 0.04, "rail_steel")
    # plinth either side of the door is part of the wall here: darker band at the bottom
    m.box(-st.BW / 2, 0.0, 0.0, -1.25, st.PL, 0.03, "plinth", skip=("back",))
    m.box(1.25, 0.0, 0.0, st.BW / 2, st.PL, 0.03, "plinth", skip=("back",))
    return m


def m_stair(st, last=False):
    """Bay above an entrance: stairwell landing window offset by half a storey (so it breaks the window rhythm
    exactly as on the real blocks). Glass kind 'stair' lights it at night."""
    m = Mod("stair")
    win = (-0.75, 1.35, 0.75, 2.45)
    m.wall(st.BW, st.FH, [win])
    window(m, *win, "wood", kind=GLASS_STAIR)
    return m


def m_shop(st, idx):
    """Ground-floor flat turned into a shop (typical on Tashkent main streets): wide glazing down to the porch,
    own steps up to the raised floor, a railing and a polycarbonate canopy, and a sign board."""
    m = Mod("shop%d" % idx)
    H = st.FH + st.PL
    open_ = (-1.4, st.PL, 1.4, st.PL + 2.35)
    m.wall(st.BW, H, [open_])
    m.reveal(*open_, 0.1)
    fz = -0.04
    frame_rect(m, *open_, fz, 0.06, 0.06, "aluminium")
    xd = -1.4 + 0.95
    m.box(xd - 0.03, st.PL, fz - 0.06, xd + 0.03, st.PL + 2.35, fz, "aluminium")
    m.box(xd, st.PL + 2.05, fz - 0.06, 1.34, st.PL + 2.1, fz, "aluminium")
    m.glass(-1.34, st.PL + 0.0, xd - 0.03, st.PL + 2.29, fz - 0.03, GLASS_SHOP)            # door
    m.glass(xd + 0.03, st.PL + 0.06, 1.34, st.PL + 2.05, fz - 0.03, GLASS_SHOP)            # display window
    m.glass(xd + 0.03, st.PL + 2.1, 1.34, st.PL + 2.29, fz - 0.03, GLASS_SHOP)
    m.box(-1.37, st.PL + 0.9, fz - 0.01, -1.34, st.PL + 1.2, fz + 0.03, "aluminium")      # door handle
    # tiled porch with steps down to the pavement
    m.box(-1.55, 0.0, 0.0, 1.55, st.PL, 1.25, "steps", (1.08, 1.05, 1.0, 0), skip=("back",))
    n = 5
    for k in range(n):
        h = st.PL - (k + 1) * st.PL / (n + 1)
        m.box(-1.55, 0.0, 1.25 + k * 0.28, -0.35, h, 1.25 + (k + 1) * 0.28, "steps", (1.08, 1.05, 1.0, 0), skip=("back",))
    for x in (-0.35, 1.55):    # chrome-ish railing
        m.cyl(x, st.PL, st.PL + 0.95, 1.2, 0.022, "aluminium")
    m.hcyl(-0.35, 1.55, st.PL + 0.95, 1.2, 0.025, "aluminium")
    m.cyl(-0.35, 0.0, 0.95, 1.25 + n * 0.28, 0.022, "aluminium")
    # roller-shutter housing (jalyuzi qutisi) over the glazing, guide rails down both sides (MR 345)
    m.box(-1.48, st.PL + 2.36, -0.02, 1.48, st.PL + 2.62, 0.2, "aluminium", (0.78, 0.78, 0.76, 0))
    for x in (-1.46, 1.4):
        m.box(x, st.PL, -0.02, x + 0.06, st.PL + 2.36, 0.07, "aluminium", (0.7, 0.7, 0.68, 0))
    # canopy (polycarbonate on a steel frame)
    cy = st.PL + 2.65
    m.quad((-1.6, cy + 0.35, 0.0), (1.6, cy + 0.35, 0.0), (1.6, cy, 1.35), (-1.6, cy, 1.35), "enamel", (0.55, 0.7, 0.78, 0))
    m.quad((-1.6, cy, 1.35), (1.6, cy, 1.35), (1.6, cy + 0.35, 0.0), (-1.6, cy + 0.35, 0.0), "enamel", (0.45, 0.58, 0.66, 0))
    for s in (-1, 1):
        m.quad((s * 1.55, cy + 0.9, 0.0), (s * 1.55 + 0.02, cy + 0.9, 0.0), (s * 1.55 + 0.02, cy, 1.33), (s * 1.55, cy, 1.33), "rail_steel")
    # sign board (colour from the shop palette, game puts the name on it later)
    pal = [(0.85, 0.2, 0.15), (0.1, 0.45, 0.75), (0.95, 0.7, 0.1), (0.15, 0.55, 0.35), (0.55, 0.2, 0.55)]
    c = pal[idx % len(pal)]
    m.box(-1.5, cy + 0.45, 0.0, 1.5, cy + 0.95, 0.1, "enamel", (*c, 0))
    m.box(-1.4, cy + 0.52, 0.1, 1.4, cy + 0.88, 0.105, "enamel", (0.97, 0.97, 0.95, 0))
    # hand-painted sign face (assets/bldkit/signs.png, row chosen per instance by bldkit_sign.gdshader);
    # u runs with +x = the viewer's left-to-right, so the text is never mirrored
    m.poly([(-1.4, cy + 0.52, 0.107), (1.4, cy + 0.52, 0.107), (1.4, cy + 0.88, 0.107), (-1.4, cy + 0.88, 0.107)], "sign",
           (1, 1, 1, 0), uvs=[(0, 0), (1, 0), (1, 1), (0, 1)])
    return m


def m_shutter(st):
    """Closed roller shutter over a shop front (MR 347): one panel between the guide rails, with a bottom bar and
    a padlock. bld_kit gives it bldkit_shutter.gdshader, which draws it only at night and never on 24/7 shops."""
    m = Mod("shutter")
    y0, y1, z = st.PL, st.PL + 2.36, 0.045
    m.poly([(-1.4, y0, z), (1.4, y0, z), (1.4, y1, z), (-1.4, y1, z)], "aluminium", (0.66, 0.66, 0.64, 0))
    m.box(-1.4, y0, z - 0.01, 1.4, y0 + 0.07, z + 0.03, "aluminium", (0.42, 0.42, 0.4, 0))
    for x in (-0.9, 0.9):
        m.box(x - 0.03, y0 + 0.01, z + 0.03, x + 0.03, y0 + 0.11, z + 0.06, "aluminium", (0.3, 0.29, 0.27, 0))
    return m


def m_parapet(st):
    """Roof parapet strip above the top storey, with galvanised flashing."""
    m = Mod("parapet")
    if WALLMAT == "brick":
        # g'isht karniz: uch qator pog'onali chiqiq (sovet g'isht uylarining belgisi)
        for k, (yb, d) in enumerate(((0.0, 0.05), (0.09, 0.1), (0.18, 0.15))):
            m.box(-st.BW / 2, yb, 0.0, st.BW / 2, yb + 0.09, d, "brick", (0.95, 0.92, 0.88, 1), skip=("back", "left", "right"))
    m.wall(st.BW, st.PAR, [], seam=0.02)
    m.box(-st.BW / 2, st.PAR, -0.25, st.BW / 2, st.PAR + 0.04, 0.05, "aluminium", (0.85, 0.85, 0.85, 0), skip=())
    m.quad((-st.BW / 2, st.PAR - 0.06, 0.05), (st.BW / 2, st.PAR - 0.06, 0.05), (st.BW / 2, st.PAR, 0.05), (-st.BW / 2, st.PAR, 0.05), "aluminium", (0.85, 0.85, 0.85, 0))
    # inner face of the parapet (seen from the roof)
    m.quad((st.BW / 2, 0.0, -0.25), (-st.BW / 2, 0.0, -0.25), (-st.BW / 2, st.PAR, -0.25), (st.BW / 2, st.PAR, -0.25), "panel", (0.8, 0.8, 0.78, 1))
    return m


def m_ac():
    """Split air-conditioner outdoor unit on brackets, with condensate tube (almost every Tashkent window)."""
    m = Mod("ac")
    w, h, d = 0.8, 0.55, 0.3
    m.box(-w / 2, 0.0, 0.1, w / 2, h, 0.1 + d, "plastic_white")
    m.cyl(-0.08, 0.06, h - 0.06, 0.1 + d + 0.0, 0.2, "rubber", seg=14, caps=False)   # fan grille drum (front part)
    m.poly([(-0.08 + 0.2 * math.cos(a), h / 2 + 0.2 * math.sin(a), 0.1 + d + 0.005) for a in [2 * math.pi * i / 14 for i in range(14)]], "rubber")
    for s in (-1, 1):
        m.box(s * 0.3 - 0.015, -0.06, 0.0, s * 0.3 + 0.015, 0.0, 0.45, "rail_steel")
        m.quad((s * 0.3, -0.06, 0.0), (s * 0.3, 0.3, 0.0), (s * 0.3, -0.03, 0.42), (s * 0.3, -0.06, 0.42), "rail_steel")
    m.cyl(w / 2 - 0.08, -1.2, 0.05, 0.25, 0.008, "rubber", seg=5, caps=False)
    # rust/dirt drip stains on the wall: under the brackets and a long wet streak under the condensate tube
    for s in (-1, 1):
        x = s * 0.3
        m.poly([(x - 0.03, -0.06, 0.004), (x - 0.015, -0.55, 0.004), (x + 0.015, -0.55, 0.004), (x + 0.03, -0.06, 0.004)], "panel", (0.7, 0.62, 0.52, 1))
    tx = w / 2 - 0.08
    yy = -1.2
    for k, (dw, dh, f) in enumerate(((0.09, 0.5, 0.6), (0.07, 0.6, 0.7), (0.05, 0.7, 0.8), (0.03, 0.6, 0.88))):
        m.poly([(tx - dw, yy, 0.004), (tx - dw * 0.8, yy - dh, 0.004), (tx + dw * 0.8, yy - dh, 0.004), (tx + dw, yy, 0.004)],
               "panel", (f, f * 0.98, f * 0.95, 1))
        yy -= dh
    return m


GARMENT_COLS = [(0.92, 0.92, 0.9), (0.2, 0.32, 0.62), (0.72, 0.16, 0.18), (0.95, 0.78, 0.3), (0.3, 0.55, 0.4),
                (0.85, 0.55, 0.65), (0.25, 0.25, 0.28), (0.55, 0.7, 0.85), (0.9, 0.5, 0.2), (0.6, 0.35, 0.6)]


def garment(m, x, y, z, kind, col, rng):
    """One piece of laundry hanging from a line at height y (pegged at the top), thin box so both sides show."""
    t = 0.008
    c = (*col, 0)
    if kind == "shirt":
        w, h = 0.42, 0.55
        m.box(x - w / 2, y - h, z - t, x + w / 2, y, z + t, "plaster", c)
        m.box(x - w / 2 - 0.16, y - 0.22, z - t, x - w / 2, y, z + t, "plaster", c)     # sleeves
        m.box(x + w / 2, y - 0.22, z - t, x + w / 2 + 0.16, y, z + t, "plaster", c)
    elif kind == "towel":
        w, h = 0.38 + rng.random() * 0.2, 0.6 + rng.random() * 0.25
        m.box(x - w / 2, y - h, z - t, x + w / 2, y, z + t, "plaster", c)
        m.box(x - w / 2, y - h + 0.04, z - t - 0.002, x + w / 2, y - h + 0.08, z + t + 0.002, "plaster", (col[0] * 0.7, col[1] * 0.7, col[2] * 0.7, 0))
    elif kind == "trousers":
        m.box(x - 0.2, y - 0.12, z - t, x + 0.2, y, z + t, "plaster", c)
        m.box(x - 0.2, y - 0.95, z - t, x - 0.02, y - 0.12, z + t, "plaster", c)
        m.box(x + 0.02, y - 0.95, z - t, x + 0.2, y - 0.12, z + t, "plaster", c)
    elif kind == "sheet":   # bed sheet / atlas cloth folded over the line
        w, h = 1.0 + rng.random() * 0.4, 0.9
        m.box(x - w / 2, y - h, z - t, x + w / 2, y, z + t, "plaster", c)
        # ikat-like band
        m.box(x - w / 2, y - h * 0.55, z - t - 0.002, x + w / 2, y - h * 0.4, z + t + 0.002, "plaster",
              (min(1, col[1] + 0.3), col[2] * 0.6, col[0] * 0.5, 0))
    else:                   # socks / small things
        for i in range(3):
            xx = x - 0.12 + i * 0.12
            m.box(xx - 0.04, y - 0.22, z - t, xx + 0.04, y, z + t, "plaster", c)
    # clothes pegs
    m.box(x - 0.01, y - 0.02, z - 0.015, x + 0.01, y + 0.05, z + 0.015, "plastic_white", (0.9, 0.4, 0.3, 0))


def m_wash_balc(st, idx):
    """Laundry on the lines of an open balcony (lines at y 2.1, z 0.3/0.55/0.8, see m_balcony)."""
    m = Mod("wash%d" % idx)
    rng = random.Random(100 + idx)
    W2 = st.BW / 2 - 0.12
    kinds = ["shirt", "towel", "trousers", "sheet", "small"]
    for k in range(3):
        z = 0.3 + k * 0.25
        x = -W2 + 0.3
        while x < W2 - 0.3:
            if rng.random() < 0.3:
                x += 0.3
                continue
            kd = rng.choice(kinds)
            wd = {"shirt": 0.75, "towel": 0.6, "trousers": 0.45, "sheet": 1.3, "small": 0.4}[kd]
            if x + wd / 2 > W2 - 0.1:
                break
            garment(m, x + wd / 2 - 0.1, 2.1, z, kd, rng.choice(GARMENT_COLS), rng)
            x += wd + 0.05
    return m


def m_wash_win(st, idx):
    """Washing line outside a window on two steel T-brackets (very common on old Tashkent blocks):
    three lines 0.9 m out under the sill, with laundry."""
    m = Mod("winwash%d" % idx)
    rng = random.Random(200 + idx)
    yb = st.sill - 0.12
    hw = st.win_w / 2 + 0.15
    for s in (-1, 1):
        x = s * hw
        m.box(x - 0.015, yb - 0.02, 0.0, x + 0.015, yb + 0.02, 0.92, "rail_steel")                 # arm
        m.box(x - 0.015, yb - 0.02, 0.9, x + 0.015, yb + 0.25, 0.93, "rail_steel")                 # T head
        m.quad((x, yb - 0.45, 0.0), (x, yb - 0.4, 0.0), (x, yb, 0.6), (x, yb - 0.04, 0.6), "rail_steel")   # strut
        m.quad((x, yb - 0.04, 0.6), (x, yb, 0.6), (x, yb - 0.4, 0.0), (x, yb - 0.45, 0.0), "rail_steel")
    lines = (0.3, 0.6, 0.9)
    for z in lines:
        m.hcyl(-hw, hw, yb + 0.03, z, 0.009, "plastic_white", (0.85, 0.85, 0.82, 0), seg=4)
    kinds = ["shirt", "towel", "trousers", "small", "towel"]
    for z in lines:
        if rng.random() < 0.35:
            continue
        x = -hw + 0.2
        while x < hw - 0.25:
            kd = rng.choice(kinds)
            wd = {"shirt": 0.75, "towel": 0.6, "trousers": 0.45, "small": 0.4}[kd]
            if x + wd > hw:
                break
            if rng.random() < 0.75:
                garment(m, x + wd / 2 - 0.1, yb + 0.03, z, kd, rng.choice(GARMENT_COLS), rng)
            x += wd + 0.08
    return m


def m_dish():
    """Satellite dish on a wall bracket."""
    m = Mod("dish")
    seg, r = 16, 0.32
    ctr = (0.0, 0.25, 0.35)
    rim = [(ctr[0] + r * math.cos(2 * math.pi * i / seg), ctr[1] + r * 0.95 * math.sin(2 * math.pi * i / seg), ctr[2] + 0.02) for i in range(seg)]
    mid = [(ctr[0] + r * 0.55 * math.cos(2 * math.pi * i / seg), ctr[1] + r * 0.52 * math.sin(2 * math.pi * i / seg), ctr[2] - 0.06) for i in range(seg)]
    back = (ctr[0], ctr[1], ctr[2] - 0.1)
    for i in range(seg):
        j = (i + 1) % seg
        m.quad(mid[i], mid[j], rim[j], rim[i], "plastic_white", (0.9, 0.9, 0.88, 0))
        m.poly([back, mid[j], mid[i]], "plastic_white", (0.9, 0.9, 0.88, 0))
        # the other side too (a thin pressed-steel bowl is seen from both sides)
        m.quad(rim[i], rim[j], mid[j], mid[i], "plastic_white", (0.82, 0.82, 0.8, 0))
        m.poly([mid[i], mid[j], back], "plastic_white", (0.82, 0.82, 0.8, 0))
    m.box(-0.02, 0.0, 0.0, 0.02, 0.28, 0.26, "rail_steel")
    m.quad((0.0, 0.05, ctr[2]), (0.0, 0.08, ctr[2]), (0.0, 0.35, ctr[2] + 0.45), (0.0, 0.32, ctr[2] + 0.45), "rail_steel")
    m.box(-0.04, 0.3, ctr[2] + 0.42, 0.04, 0.38, ctr[2] + 0.52, "rubber")
    return m


def m_pipe(st):
    """Galvanised downpipe segment, one storey, on wall clips."""
    m = Mod("pipe")
    m.cyl(0.0, 0.0, st.FH, 0.1, 0.055, "aluminium", (0.78, 0.78, 0.76, 0), seg=8, caps=False)
    m.box(-0.07, st.FH * 0.5, 0.0, 0.07, st.FH * 0.5 + 0.04, 0.16, "aluminium", (0.7, 0.7, 0.7, 0))
    return m


def m_roofbox(st):
    """Roof hatch / lift-machine box with vent stacks and an old TV antenna."""
    m = Mod("roofbox")
    m.box(-1.3, 0.0, -1.0, 1.3, 1.8, 1.0, "panel", (0.85, 0.85, 0.83, 1))
    m.box(-1.4, 1.8, -1.1, 1.4, 1.9, 1.1, "bitumen")
    m.box(-0.45, 0.0, 1.0, 0.45, 1.6, 1.02, "door_steel", (0.6, 0.62, 0.6, 0))
    for x in (1.9, 2.4):
        m.cyl(x, 0.0, 0.9, 0.0, 0.16, "plinth", seg=8)
        m.box(x - 0.22, 0.9, -0.22, x + 0.22, 0.96, 0.22, "aluminium")
    m.cyl(-2.0, 0.0, 3.2, 0.4, 0.025, "rail_steel", seg=6)
    for k in range(5):
        y = 2.2 + k * 0.22
        w = 0.6 - k * 0.08
        m.box(-2.0 - w, y, 0.39, -2.0 + w, y + 0.02, 0.41, "aluminium", (0.7, 0.7, 0.7, 0))
    return m


def star8(m, cx, cy, r, z0, z1, mat="panel", col=(1, 1, 1, 1)):
    """Raised eight-pointed star (Uzbek girih motif) on a wall: outer points r, inner 0.62 r, bevelled top."""
    pts = []
    for i in range(16):
        a = math.pi / 8 * i + math.pi / 16
        rr = r if i % 2 == 0 else r * 0.62
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    top = [(cx + (x - cx) * 0.8, cy + (y - cy) * 0.8) for x, y in pts]
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        m.quad((pts[i][0], pts[i][1], z0), (pts[j][0], pts[j][1], z0), (top[j][0], top[j][1], z1), (top[i][0], top[i][1], z1), mat, col)
    m.poly([(x, y, z1) for x, y in top], mat, (col[0] * 1.04, col[1] * 1.04, col[2] * 1.04, col[3]))


def m_blank_girih(st):
    """End-wall panel of a 9-storey block with a raised girih star and frame. Stacked floor by floor the stars
    form a tall ornamental band, as on many Tashkent blocks after 1966."""
    m = Mod("blank_orn")
    m.wall(st.BW, st.FH, [])
    c = (0.96, 0.95, 0.93, 1)
    star8(m, 0.0, st.FH / 2, 1.05, 0.0, 0.06, col=c)
    # thin raised frame around the star square
    for (x0, y0, x1, y1) in [(-1.3, 0.1, 1.3, 0.18), (-1.3, st.FH - 0.18, 1.3, st.FH - 0.1), (-1.3, 0.1, -1.22, st.FH - 0.1), (1.22, 0.1, 1.3, st.FH - 0.1)]:
        m.box(x0, y0, 0.0, x1, y1, 0.04, "panel", c, skip=("back",))
    return m


def screen(m, x0, y0, x1, y1, z, d, cell=0.2, bar=0.06):
    """Perforated concrete sun screen (panjara): a slab with a grid of square openings, the Tashkent answer to
    the summer sun. Bars as boxes so light really falls through."""
    col = (0.97, 0.96, 0.93, 1)
    if SIMPLE:
        cell *= 1.6
    nx = max(2, int(round((x1 - x0) / cell)))
    ny = max(2, int(round((y1 - y0) / cell)))
    for i in range(nx + 1):
        x = x0 + (x1 - x0) * i / nx
        m.box(x - bar / 2, y0, z - d, x + bar / 2, y1, z, "panel", col, skip=("back",))
    for j in range(ny + 1):
        y = y0 + (y1 - y0) * j / ny
        m.box(x0, y - bar / 2, z - d, x1, y + bar / 2, z, "panel", col, skip=("back", "left", "right"))


def m_loggia(st, kind, top=False):
    """9-storey bay with a recessed loggia: back wall with door + window 1.2 m inside, floor and ceiling,
    side piers, and the front: 'open' = perforated concrete screen, 'alu' = residents' aluminium glazing over
    the screen, 'diy' = boards and old frames."""
    m = Mod("balc_%s%s" % (kind, "_top" if top else ""))
    D = 1.2
    pw = 0.18     # side piers
    W2 = st.BW / 2 - pw
    # front: piers and slab edge
    m.wall(st.BW, st.FH, [(-W2, 0.0, W2, st.FH - 0.22)])
    m.reveal(-W2, 0.0, W2, st.FH - 0.22, D)
    # back wall with door and window
    door = (-W2 + 0.15, 0.02, -W2 + 0.9, 2.2)
    win = (-W2 + 1.05, st.sill, W2 - 0.15, st.sill + st.win_h)
    m2 = Mod("tmp")
    m2.wall(2 * W2, st.FH - 0.22, [door, win], seams=False)
    window(m2, *door, "wood" if kind == "open" else "pvc", kind=GLASS_BALC)
    window(m2, *win, "wood" if kind == "open" else "pvc", kind=GLASS_BALC)
    for (idx, mat, uvs, c) in m2.f:
        pts = [m2.v[i] for i in idx]
        m.poly([(x, y, z - D) for (x, y, z) in pts], mat, c, uvs)
    # floor tiles
    m.quad((-W2, 0.01, -D), (W2, 0.01, -D), (W2, 0.01, 0.0), (-W2, 0.01, 0.0), "steps", (0.9, 0.85, 0.8, 0))
    hs = 1.05
    if kind == "open":
        screen(m, -W2, 0.0, W2, hs, 0.0, 0.12)
        m.box(-W2, hs, -0.12, W2, hs + 0.06, 0.02, "panel", (0.95, 0.94, 0.91, 1))
        for k in range(0 if SIMPLE else 3):
            m.hcyl(-W2 + 0.05, W2 - 0.05, 2.15, -0.3 - k * 0.3, 0.004, "rubber", seg=4)
    else:
        if kind == "alu":
            screen(m, -W2, 0.0, W2, hs, 0.0, 0.12)
        else:
            pm = {"pvc": "plastic_white", "pvct": "plastic_white"}.get(kind, "wood_boards")
            pc = {"pvc": (0.95, 0.95, 0.93, 0), "pvct": srgb(138, 192, 186)}.get(kind, (1, 1, 1, 0))
            m.box(-W2, 0.0, -0.06, W2, hs, 0.0, pm, pc, skip=("back",))
        fm = {"alu": "aluminium", "pvc": "plastic_white", "pvct": "plastic_white"}.get(kind, "paint_white")
        ytop = st.FH - 0.24
        m.box(-W2, hs, -0.1, W2, hs + 0.06, 0.0, fm)
        m.box(-W2, ytop - 0.05, -0.1, W2, ytop, 0.0, fm)
        n = 3 if kind in ("pvc", "pvct") else 4
        for i in range(n + 1):
            x = -W2 + 2 * W2 * i / n
            m.box(x - 0.025, hs + 0.06, -0.1, x + 0.025, ytop - 0.05, -0.0, fm)
        for i in range(n):
            xa = -W2 + 2 * W2 * i / n + 0.025
            xb = -W2 + 2 * W2 * (i + 1) / n - 0.025
            m.glass(xa, hs + 0.06, xb, ytop - 0.05, -0.06 - (0.02 if i % 2 else 0.0), GLASS_BALC)
    return m



# ------------------------------------------------------------------ end-wall mosaics (own designs)

def srgb(r, g, b):
    """sRGB 0..255 -> linear vertex colour (a = 0: no building tint)."""
    f = lambda c: (c / 255.0) ** 2.2
    return (f(r), f(g), f(b), 0)


PAL = {"blue": srgb(28, 64, 138), "navy": srgb(18, 36, 86), "turq": srgb(22, 150, 160), "white": srgb(240, 238, 230),
       "gold": srgb(226, 170, 52), "orange": srgb(222, 110, 40), "red": srgb(176, 40, 36), "cream": srgb(236, 222, 186),
       "green": srgb(52, 128, 64), "brown": srgb(96, 58, 34), "terra": srgb(186, 82, 46)}


def reg(cx, cy, r, n, rot=0.0, sy=1.0):
    return [(cx + r * math.cos(rot + 2 * math.pi * i / n), cy + r * sy * math.sin(rot + 2 * math.pi * i / n)) for i in range(n)]


class Mos:
    """Flat coloured shapes on the mosaic (tile texture), each new layer 8 mm in front of the last."""

    def __init__(self, m, z0):
        self.m, self.z = m, z0

    def layer(self):
        self.z += 0.008

    def poly(self, pts, col):
        a = sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1] for i in range(len(pts)))
        if a < 0:
            pts = pts[::-1]
        self.m.poly([(x, y, self.z) for x, y in pts], "steps", PAL[col] if isinstance(col, str) else col)

    def rect(self, x0, y0, x1, y1, col):
        self.poly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], col)

    def star8(self, cx, cy, R, c_pts, c_mid, rot=0.0):
        outer = reg(cx, cy, R, 8, rot)
        inner = reg(cx, cy, R * 0.54, 8, rot + math.pi / 8)
        for i in range(8):
            self.poly([inner[i - 1], outer[i], inner[i]], c_pts)
        self.poly(inner, c_mid)

    def frame(self, x0, y0, x1, y1, w, col):
        self.rect(x0, y0, x1, y0 + w, col); self.rect(x0, y1 - w, x1, y1, col)
        self.rect(x0, y0 + w, x0 + w, y1 - w, col); self.rect(x1 - w, y0 + w, x1, y1 - w, col)


def m_mosaic(st, idx):
    """Big ceramic mosaic panel on an end wall, 3 bays x 3 storeys, designed here from Uzbek motifs:
    0 girih star medallion, 1 ikat diamonds, 2 cotton boll (paxta), 3 sun with rays.
    Set in a raised concrete frame so it reads as a real inlaid panel."""
    m = Mod("mos%d" % idx)
    W, H = 3 * st.BW - 0.6, 3 * st.FH - 0.5
    x0, x1, y0, y1 = -W / 2, W / 2, 0.0, H
    # raised concrete frame
    fz = 0.07
    for (a, b, c, d) in [(x0 - 0.2, y0 - 0.2, x1 + 0.2, y0), (x0 - 0.2, y1, x1 + 0.2, y1 + 0.2), (x0 - 0.2, y0, x0, y1), (x1, y0, x1 + 0.2, y1)]:
        m.box(a, b, 0.0, c, d, fz, "panel", (0.96, 0.95, 0.93, 1), skip=("back",))
    g = Mos(m, 0.012)
    cx, cy = 0.0, H / 2
    bg = ["blue", "cream", "turq", "navy"][idx]
    g.rect(x0, y0, x1, y1, bg)
    g.layer()
    if idx == 0:
        g.frame(x0, y0, x1, y1, 0.32, "turq"); g.layer()
        g.frame(x0 + 0.32, y0 + 0.32, x1 - 0.32, y1 - 0.32, 0.06, "white")
        for (sx, sy) in [(-1, -1), (1, -1), (1, 1), (-1, 1)]:        # corner fans
            ox, oy = sx * (W / 2 - 0.38), cy + sy * (H / 2 - 0.38)
            for k in range(6):
                a0 = math.atan2(-sy, -sx) - math.pi / 4 + k * math.pi / 12
                a1 = a0 + math.pi / 12
                g.poly([(ox, oy), (ox + 1.4 * math.cos(a0), oy + 1.4 * math.sin(a0)), (ox + 1.4 * math.cos(a1), oy + 1.4 * math.sin(a1))][::(1 if sx * sy > 0 else -1)],
                       "white" if k % 2 == 0 else "turq")
        R = min(W, H) * 0.4
        g.layer(); g.star8(cx, cy, R, "white", "gold")
        g.layer(); g.star8(cx, cy, R * 0.5, "turq", "navy", math.pi / 8)
        g.layer(); g.poly(reg(cx, cy, R * 0.14, 8), "white")
        for k in range(8):                                             # small stars around the medallion
            a = 2 * math.pi * k / 8 + math.pi / 8
            px, py = cx + R * 1.02 * math.cos(a), cy + R * 1.02 * math.sin(a)
            if abs(px) < W / 2 - 0.8 and 0.8 < py < H - 0.8:
                g.poly(reg(px, py, 0.32, 4, math.pi / 4), "gold")
    elif idx == 1:
        g.frame(x0, y0, x1, y1, 0.28, "red"); g.layer()
        cols = ["red", "gold", "blue", "gold", "red"]
        n = 5
        cw = (W - 0.56) / n
        for i in range(n):
            xc = x0 + 0.28 + cw * (i + 0.5)
            c1 = cols[i]
            c2 = "white" if c1 != "gold" else "red"
            hd = 1.6
            k = 0
            y = y0 + 0.28 + hd / 2 + (0.0 if i % 2 == 0 else hd / 2)
            while y + hd / 2 <= y1 - 0.28 + 0.01:
                g.poly([(xc, y - hd / 2), (xc + cw * 0.46, y), (xc, y + hd / 2), (xc - cw * 0.46, y)], c1)
                # ikat "blur" teeth at the side corners
                for sgn in (-1, 1):
                    for t in range(3):
                        yy = y + (t - 1) * 0.16
                        g.poly([(xc + sgn * cw * 0.46, yy - 0.05), (xc + sgn * cw * 0.5, yy), (xc + sgn * cw * 0.46, yy + 0.05)][::sgn], c1)
                k += 1
                y += hd
        g.layer()
        for i in range(n):
            xc = x0 + 0.28 + cw * (i + 0.5)
            c2 = "white" if cols[i] != "gold" else "red"
            hd = 1.6
            y = y0 + 0.28 + hd / 2 + (0.0 if i % 2 == 0 else hd / 2)
            while y + hd / 2 <= y1 - 0.28 + 0.01:
                g.poly([(xc, y - hd * 0.24), (xc + cw * 0.2, y), (xc, y + hd * 0.24), (xc - cw * 0.2, y)], c2)
                y += hd
    elif idx == 2:
        g.frame(x0, y0, x1, y1, 0.3, "white"); g.layer()
        g.frame(x0 + 0.3, y0 + 0.3, x1 - 0.3, y1 - 0.3, 0.1, "gold")
        def boll(bx, by, r):
            g.layer()
            # calyx (dark star behind the lobes) and leaves
            out = reg(bx, by, r * 1.55, 5, math.pi / 2 + math.pi / 5)
            inn = reg(bx, by, r * 0.6, 5, math.pi / 2)
            for i in range(5):
                g.poly([inn[i], out[i], inn[(i + 1) % 5]], "brown")
            g.layer()
            for i in range(5):
                a = math.pi / 2 + 2 * math.pi * i / 5
                g.poly(reg(bx + r * 0.62 * math.cos(a), by + r * 0.62 * math.sin(a), r * 0.55, 10), "white")
            g.poly(reg(bx, by, r * 0.45, 10), "white")
        # stem and leaves
        g.layer()
        g.rect(-0.07, y0 + 0.5, 0.07, cy, "green")
        for (lx, ly, ang) in [(-1.0, cy - 1.6, 2.5), (1.0, cy - 1.2, 0.6), (-0.9, cy - 2.6, 2.7), (0.9, cy - 2.9, 0.4)]:
            L = 1.3
            ca, sa = math.cos(ang), math.sin(ang)
            pts = [(-L / 2, 0), (-L * 0.1, -0.32), (L / 2, 0), (-L * 0.1, 0.32)]
            g.poly([(lx + px * ca - py * sa, ly + px * sa + py * ca) for px, py in pts], "green")
        boll(0.0, cy + 0.6, 1.0)
        boll(-W / 2 + 1.5, cy + 1.4, 0.55)
        boll(W / 2 - 1.5, cy + 1.4, 0.55)
    else:
        g.frame(x0, y0, x1, y1, 0.3, "terra"); g.layer()
        R0, R1 = 1.05, min(W, H) * 0.46
        n = 16
        for k in range(n):
            a0 = 2 * math.pi * k / n
            a1 = a0 + 2 * math.pi / n
            am = (a0 + a1) / 2
            r1 = R1 if k % 2 == 0 else R1 * 0.72
            g.poly([(cx + R0 * math.cos(a0), cy + R0 * math.sin(a0)), (cx + r1 * math.cos(am), cy + r1 * math.sin(am)),
                    (cx + R0 * math.cos(a1), cy + R0 * math.sin(a1))], "gold" if k % 2 == 0 else "orange")
        g.layer(); g.poly(reg(cx, cy, R0 * 1.02, 16), "gold")
        g.layer(); g.poly(reg(cx, cy, R0 * 0.7, 16), "white")
        g.layer(); g.star8(cx, cy, R0 * 0.55, "orange", "gold")
        for (sx, sy) in [(-1, -1), (1, -1), (1, 1), (-1, 1)]:
            g.star8(sx * (W / 2 - 0.9), cy + sy * (H / 2 - 0.9), 0.5, "white", "turq")
    return m


TILE = [srgb(138, 192, 186), srgb(236, 228, 216)]      # glazed tile wall: 0 teal-turquoise, 1 off-white
GROUT_RED = srgb(168, 58, 46)


def m_blank_tile(st, idx, gf=False):
    """End-wall panel clad in small glazed tiles (many 1970s-80s Tashkent blocks): 0 teal, 1 off-white with red
    tile bands along the panel joints. Stacked floor by floor it covers the whole end wall."""
    m = Mod("blank_tile%d%s" % (idx, "_gf" if gf else ""))
    y0 = st.PL if gf else 0.0
    m.wall(st.BW, st.FH, [], mat="steps", col=TILE[idx], seam=0.03, y0=y0)
    if idx == 1 and not SIMPLE:
        z = 0.004
        for (a, b, c, d) in [(-st.BW / 2, y0, st.BW / 2, y0 + 0.07), (-st.BW / 2, y0, -st.BW / 2 + 0.07, y0 + st.FH),
                             (st.BW / 2 - 0.07, y0, st.BW / 2, y0 + st.FH)]:
            m.poly([(a, b, z), (c, b, z), (c, d, z), (a, d, z)], "steps", GROUT_RED)
    if gf:
        plinth(m, st)
    return m


def m_mos_strip(st, idx):
    """One storey of a tall mosaic band running up the middle of an end wall (stacked on every upper floor):
    0 gold-orange medallion with red outline on white tile, 1 white-blue rosette on teal tile."""
    m = Mod("mstrip%d" % idx)
    W = 3.6
    x0, x1, y0, y1 = -W / 2, W / 2, 0.0, st.FH
    g = Mos(m, 0.01)
    bg, line = (("white", "red") if idx == 0 else ("turq", "white"))
    g.rect(x0, y0, x1, y1, bg)
    g.layer()
    g.rect(x0, y0, x0 + 0.09, y1, line); g.rect(x1 - 0.09, y0, x1, y1, line)
    cx, cy = 0.0, st.FH / 2
    R = st.FH * 0.46
    if idx == 0:
        # lobed medallion (8 petals) gold over orange, red outline, joined to the next storey by a stem
        g.rect(-0.12, y0, 0.12, y1, "red")
        g.layer(); g.poly(reg(cx, cy, R * 1.04, 16, 0.0, 0.92), "red")
        g.layer(); g.poly(reg(cx, cy, R * 0.97, 16, 0.0, 0.92), "orange")
        for k in range(8):
            a = 2 * math.pi * k / 8
            g.poly(reg(cx + R * 0.62 * math.cos(a), cy + R * 0.62 * 0.92 * math.sin(a), R * 0.3, 8), "gold")
        g.layer(); g.poly(reg(cx, cy, R * 0.5, 8, math.pi / 8), "red")
        g.layer(); g.star8(cx, cy, R * 0.44, "gold", "white")
        for sx in (-1, 1):
            g.poly([(sx * (W / 2 - 0.3), cy), (sx * (W / 2 - 0.55), cy + 0.3), (sx * (W / 2 - 0.8), cy), (sx * (W / 2 - 0.55), cy - 0.3)], "gold")
    else:
        g.rect(x0 + 0.3, y0, x0 + 0.36, y1, "white"); g.rect(x1 - 0.36, y0, x1 - 0.3, y1, "white")
        g.layer(); g.poly(reg(cx, cy, R, 4, math.pi / 4, 1.0), "white")
        g.layer(); g.poly(reg(cx, cy, R * 0.86, 4, math.pi / 4, 1.0), "navy")
        g.layer(); g.star8(cx, cy, R * 0.62, "white", "blue")
        g.layer(); g.poly(reg(cx, cy, R * 0.16, 8), "gold")
        for sy in (-1, 1):
            g.poly(reg(cx, cy + sy * st.FH / 2, R * 0.28, 4, math.pi / 4), "gold")
    return m


def shadow_proxies(st, names, p9):
    """Shadow-only stand-ins (a few boxes) for the parts that stick out of the wall. The real modules cast
    no shadows; the wall itself is shadowed by the LOD prism. Keeps the shadow pass ~50x cheaper."""
    out = []
    W2 = st.BW / 2 - 0.12
    for n in names:
        m = Mod(n + "_sh")
        if n.startswith("balc_") and not p9:
            hh = 1.0 if n == "balc_open" else st.FH - 0.16
            m.box(-W2, -0.16, 0.0, W2, hh, 1.05, "panel", skip=("back",))
            if n.endswith("_top"):
                m.box(-W2 - 0.1, st.FH - 0.3, 0.0, W2 + 0.1, st.FH + 0.05, 1.2, "panel", skip=("back",))
        elif n == "entrance":
            cy = 0.45 + 2.4
            m.box(-1.35, cy + 0.32, 0.0, 1.35, cy + 0.52, 1.55, "panel", skip=("back",))
            m.box(-1.25, 0.0, 0.0, 1.25, 0.45, 2.2, "panel", skip=("back",))
        elif n.startswith("shop"):
            cy = st.PL + 2.65
            m.box(-1.6, cy, 0.0, 1.6, cy + 0.95, 1.35, "panel", skip=("back",))
            m.box(-1.55, 0.0, 0.0, 1.55, st.PL, 1.25, "panel", skip=("back",))
        elif n == "roofbox":
            m.box(-1.4, 0.0, -1.1, 1.4, 1.9, 1.1, "panel")
        else:
            continue
        out.append(m)
    return out


def build_p9():
    st = P9
    random.seed(9)
    mods = []
    for s in ("wood", "wood_brown", "pvc"):
        mods.append(m_window(st, s))
        mods.append(m_window(st, s, gf=True))
        mods.append(m_window(st, s, gf=True, bars_=True))
    mods.append(m_window(st, "wood", two=True))
    mods.append(m_window(st, "pvc", two=True))
    mods.append(m_window(st, "wood", two=True, gf=True, bars_=True))
    for k in ("open", "alu", "diy"):
        mods.append(m_loggia(st, k))
    mods.append(m_loggia(st, "alu", top=True))
    mods.append(m_loggia(st, "diy", top=True))
    for k in ("pvc", "pvct"):
        mods.append(m_loggia(st, k))
        mods.append(m_loggia(st, k, top=True))
    mods.append(m_blank(st))
    mods.append(m_blank(st, gf=True))
    mods.append(m_blank_girih(st))
    mods.append(m_entrance(st))
    mods.append(m_stair(st))
    for i in range(3):
        mods.append(m_shop(st, i))
    mods.append(m_shutter(st))
    mods.append(m_parapet(st))
    mods.extend([m_ac(), m_dish(), m_pipe(st), m_roofbox(st)])
    mods.extend(m_wash_balc(st, i) for i in range(3))
    mods.extend(m_wash_win(st, i) for i in range(3))
    mods.extend(m_mosaic(st, i) for i in range(4))
    mods.extend(m_blank_tile(st, i, gf) for i in range(2) for gf in (False, True))
    mods.extend(m_mos_strip(st, i) for i in range(2))
    return st, mods


def build_p5():
    st = P5
    random.seed(5)
    mods = []
    for s in ("wood", "wood_brown", "pvc"):
        mods.append(m_window(st, s))
        mods.append(m_window(st, s, gf=True))
        mods.append(m_window(st, s, gf=True, bars_=True))
    mods.append(m_window(st, "wood", two=True))
    mods.append(m_window(st, "pvc", two=True))
    mods.append(m_window(st, "wood", two=True, gf=True, bars_=True))
    for k in ("open", "alu", "diy"):
        mods.append(m_balcony(st, k))
    mods.append(m_balcony(st, "alu", top=True))
    mods.append(m_balcony(st, "diy", top=True))
    for k in ("pvc", "pvct"):
        mods.append(m_balcony(st, k))
        mods.append(m_balcony(st, k, top=True))
    mods.append(m_blank(st))
    mods.append(m_blank(st, gf=True))
    mods.append(m_blank(st, orn=True))
    mods.append(m_entrance(st))
    mods.append(m_stair(st))
    for i in range(3):
        mods.append(m_shop(st, i))
    mods.append(m_shutter(st))
    mods.append(m_parapet(st))
    mods.extend([m_ac(), m_dish(), m_pipe(st), m_roofbox(st)])
    mods.extend(m_wash_balc(st, i) for i in range(3))
    mods.extend(m_wash_win(st, i) for i in range(3))
    mods.extend(m_mosaic(st, i) for i in range(4))
    mods.extend(m_blank_tile(st, i, gf) for i in range(2) for gf in (False, True))
    mods.extend(m_mos_strip(st, i) for i in range(2))
    return st, mods


def build_b4():
    """Sovet davri 2-5 qavatli g'isht uylar, maktab, idora va do'konlar (Shayxontohur, eski shahar chekkasi)."""
    global WALLMAT
    WALLMAT = "brick"
    st = B4
    random.seed(4)
    mods = []
    for s in ("wood", "wood_brown", "pvc"):
        mods.append(m_window(st, s))
        mods.append(m_window(st, s, gf=True))
        mods.append(m_window(st, s, gf=True, bars_=True))
    mods.append(m_window(st, "wood", two=True))
    mods.append(m_window(st, "pvc", two=True))
    mods.append(m_window(st, "wood", two=True, gf=True, bars_=True))
    for k in ("open", "alu", "diy"):
        mods.append(m_balcony(st, k))
    mods.append(m_balcony(st, "alu", top=True))
    mods.append(m_balcony(st, "diy", top=True))
    mods.append(m_blank(st))
    mods.append(m_blank(st, gf=True))
    mods.append(m_blank(st, orn=True))
    mods.append(m_entrance(st))
    mods.append(m_stair(st))
    for i in range(3):
        mods.append(m_shop(st, i))
    mods.append(m_shutter(st))
    mods.append(m_parapet(st))
    mods.extend([m_ac(), m_dish(), m_pipe(st), m_roofbox(st)])
    mods.extend(m_wash_balc(st, i) for i in range(3))
    mods.extend(m_wash_win(st, i) for i in range(3))
    mods.extend(m_mosaic(st, i) for i in range(4))
    mods.extend(m_win_aband(st, k, gf) for k in ("broken", "board") for gf in (False, True))
    WALLMAT = "panel"
    return st, mods


# ------------------------------------------------------------------ m9: new residential complexes (MR 361)
# Yangi turar joy majmualari (2015+): ochiq rang tosh/keramogranit qoplama (instance tint), grafit alyumin romlar,
# polgacha derazalar, shisha lodjiya, yog'och rangli vertikal chiziqlar, birinchi qavat to'liq vitrina (tijorat).

M9 = Style("m9", BW=3.2, FH=3.1, PL=1.4, PAR=1.0, win_w=1.7, win_h=2.2, sill=0.45, ENT=24.0)
CL = (1, 1, 1, 1)                  # cladding: takes the building tint
GR = (0.3, 0.31, 0.33, 0)          # graphite powder-coated aluminium
WD = (1.0, 0.9, 0.82, 0)           # wood-look accent panels (paint_brown region)


def m9_wall(m, H, holes, y0=0.0):
    """Ventilated facade: big stone panels (marble region) with a shadow joint at every storey."""
    m.wall(M9.BW, H, holes, mat="marble", col=CL, seam=0.012, y0=y0)


def m9_win(m, x0, y0, x1, y1, depth=0.3, kind=GLASS_WIN, transom=True):
    """Deep reveal, slim graphite frame, one fixed pane + one tilt-turn sash, metal sill flashing."""
    m.reveal(x0, y0, x1, y1, depth, mat="marble", col=CL)
    fz = -depth + 0.07
    fw = 0.055
    frame_rect(m, x0, y0, x1, y1, fz, fw, 0.07, "aluminium", GR)
    w = x1 - x0
    panes = []
    if w > 1.15 and not SIMPLE:
        xm = x0 + w * 0.58
        m.box(xm - 0.03, y0 + fw, fz - 0.07, xm + 0.03, y1 - fw, fz, "aluminium", GR, skip=("back",))
        panes = [(x0 + fw, xm - 0.03), (xm + 0.03, x1 - fw)]
    else:
        panes = [(x0 + fw, x1 - fw)]
    yt = y1 - 0.55 if transom and (y1 - y0) > 1.9 else None
    for (a, b) in panes:
        if yt is not None and not SIMPLE:
            m.box(a, yt - 0.025, fz - 0.07, b, yt + 0.025, fz, "aluminium", GR, skip=("back",))
            m.glass(a, y0 + fw, b, yt - 0.025, fz - 0.035, kind)
            m.glass(a, yt + 0.025, b, y1 - fw, fz - 0.035, kind)
        else:
            m.glass(a, y0 + fw, b, y1 - fw, fz - 0.035, kind)
    # powder-coated sill flashing, slight slope out
    m.quad((x0 - 0.02, y0, -depth + 0.07), (x1 + 0.02, y0, -depth + 0.07), (x1 + 0.02, y0 - 0.02, 0.04), (x0 - 0.02, y0 - 0.02, 0.04), "aluminium", GR)


def m9_rail(m, x0, x1, y0, y1, z, n=None):
    """Graphite steel railing: flat top rail and vertical balusters (a French balcony or balcony front)."""
    n = n or (4 if SIMPLE else max(6, int((x1 - x0) / 0.13)))
    m.box(x0, y1 - 0.05, z - 0.03, x1, y1, z + 0.03, "aluminium", GR)
    m.box(x0, y0, z - 0.02, x1, y0 + 0.04, z + 0.02, "aluminium", GR)
    for i in range(n + 1):
        x = x0 + (x1 - x0) * i / n
        m.box(x - 0.012, y0 + 0.04, z - 0.012, x + 0.012, y1 - 0.05, z + 0.012, "aluminium", GR, skip=("top", "bottom"))


def m9_window(name, style, two=False):
    st = M9
    m = Mod(name)
    if style == "wood_brown":           # window + wood-look vertical stripe on the right (stacks into a band)
        holes = [(-1.1, 0.45, 0.55, 2.65)]
    elif style == "pvc":                 # floor-to-ceiling French window
        holes = [(-1.25, 0.6, -0.15, 2.65), (0.25, 0.6, 1.35, 2.65)] if two else [(-0.8, 0.06, 0.8, 2.75)]
    else:
        holes = [(-1.35, 0.45, -0.15, 2.65), (0.25, 0.45, 1.35, 2.65)] if two else [(-0.85, 0.45, 0.85, 2.65)]
    m9_wall(m, st.FH, holes)
    for h in holes:
        m9_win(m, *h)
    if style == "pvc" and not two:
        m9_rail(m, -0.85, 0.85, 0.06, 1.05, 0.06)
    if style == "wood_brown":
        m.box(0.8, 0.0, 0.0, st.BW / 2, st.FH, 0.07, "paint_brown", WD, skip=("back",))
        if not SIMPLE:   # slatted look: shallow vertical grooves
            for k in range(3):
                x = 0.92 + k * 0.2
                m.box(x, 0.0, 0.07, x + 0.03, st.FH, 0.075, "paint_brown", (0.55, 0.48, 0.42, 0))
    # thin storey band (slab edge) in a slightly darker stone
    m.box(-st.BW / 2, -0.06, 0.0, st.BW / 2, 0.06, 0.03, "marble", (0.86, 0.86, 0.85, 1), skip=("back",))
    return m


def m9_gf(name, style):
    """Ground floor: full-height commercial glazing (Tashkent new complexes rent every ground floor out)."""
    st = M9
    m = Mod(name)
    H = st.FH + st.PL
    op = (-1.45, 0.18, 1.45, 3.7)
    m9_wall(m, H, [op])
    m.reveal(*op, 0.18, mat="marble", col=CL)
    fz = -0.1
    frame_rect(m, *op, fz, 0.07, 0.08, "aluminium", GR)
    n = 3 if style == "pvc" else 2
    xs = [op[0] + (op[2] - op[0]) * i / n for i in range(n + 1)]
    for x in xs[1:-1]:
        m.box(x - 0.035, op[1], fz - 0.08, x + 0.035, op[3], fz, "aluminium", GR, skip=("back",))
    yt = 2.95
    m.box(op[0], yt - 0.035, fz - 0.08, op[2], yt + 0.035, fz, "aluminium", GR, skip=("back",))
    for i in range(n):
        a, b = xs[i] + 0.035, xs[i + 1] - 0.035
        m.glass(a, op[1] + 0.07, b, yt - 0.035, fz - 0.04, GLASS_SHOP)
        m.glass(a, yt + 0.035, b, op[3] - 0.07, fz - 0.04, GLASS_SHOP)
    # granite base strip and a fascia band over the glazing
    m.box(-st.BW / 2, 0.0, 0.0, st.BW / 2, op[1], 0.04, "plinth", (0.5, 0.5, 0.52, 0), skip=("back",))
    fc = WD if style == "wood_brown" else (0.92, 0.92, 0.91, 1)
    m.box(-st.BW / 2, op[3] + 0.08, 0.0, st.BW / 2, H - 0.12, 0.05, "paint_brown" if style == "wood_brown" else "marble", fc, skip=("back",))
    m.box(-st.BW / 2, H - 0.06, 0.0, st.BW / 2, H + 0.06, 0.06, "marble", (0.86, 0.86, 0.85, 1), skip=("back",))
    return m


def m9_balcony(kind, top=False):
    st = M9
    m = Mod("balc_%s%s" % (kind, "_top" if top else ""))
    W2 = st.BW / 2 - 0.1
    if kind == "diy":   # recessed loggia, wood-look soffit and back wall, railing at the front
        D = 1.3
        m9_wall(m, st.FH, [(-W2, 0.0, W2, st.FH - 0.25)])
        m.reveal(-W2, 0.0, W2, st.FH - 0.25, D, mat="marble", col=CL, back=False)
        m.quad((-W2, st.FH - 0.25 - 0.002, 0.0), (W2, st.FH - 0.25 - 0.002, 0.0), (W2, st.FH - 0.25 - 0.002, -D), (-W2, st.FH - 0.25 - 0.002, -D), "paint_brown", WD)
        m2 = Mod("tmp")
        door = (-W2 + 0.1, 0.03, 0.3, st.FH - 0.35)
        win = (0.45, 0.6, W2 - 0.1, st.FH - 0.35)
        m2.wall(2 * W2, st.FH - 0.25, [door, win], mat="paint_brown", col=WD, seams=False)
        m9_win(m2, *door, depth=0.12, kind=GLASS_BALC, transom=False)
        m9_win(m2, *win, depth=0.12, kind=GLASS_BALC, transom=False)
        for (idx, mat, uvs, c) in m2.f:
            m.poly([(x, y, z - D) for (x, y, z) in [m2.v[i] for i in idx]], mat, c, uvs)
        m.quad((-W2, 0.01, -D), (W2, 0.01, -D), (W2, 0.01, 0.0), (-W2, 0.01, 0.0), "steps", (0.8, 0.78, 0.75, 0))
        m9_rail(m, -W2, W2, 0.0, 1.1, -0.06)
        return m
    # projecting slab balcony (open) or glazed winter garden (alu)
    D = 1.35 if kind == "open" else 1.0
    door = (-1.35, 0.03, 0.15, 2.75)
    win = (0.35, 0.6, 1.35, 2.65)
    m9_wall(m, st.FH, [door, win])
    m9_win(m, *door, depth=0.16, kind=GLASS_BALC, transom=False)
    m9_win(m, *win, depth=0.16, kind=GLASS_BALC)
    # slab: white edge, a little thicker than the old blocks
    m.box(-W2, -0.2, 0.0, W2, 0.0, D, "marble", (0.97, 0.97, 0.96, 1), skip=("back",))
    if kind == "open":
        m9_rail(m, -W2 + 0.03, W2 - 0.03, 0.0, 1.1, D - 0.05)
        for s in (-1, 1):
            m.box(s * (W2 - 0.03) - 0.02, 0.0, 0.05, s * (W2 - 0.03) + 0.02, 1.1, D - 0.05, "aluminium", GR)
    else:
        ytop = st.FH - 0.2
        n = 3
        m.box(-W2, 0.0, D - 0.08, W2, 0.12, D, "aluminium", GR)
        m.box(-W2, ytop - 0.08, D - 0.08, W2, ytop, D, "aluminium", GR)
        m.box(-W2, 1.0, D - 0.07, W2, 1.05, D - 0.01, "aluminium", GR)
        for i in range(n + 1):
            x = -W2 + 2 * W2 * i / n
            m.box(x - 0.03, 0.12, D - 0.08, x + 0.03, ytop - 0.08, D, "aluminium", GR)
        for i in range(n):
            xa, xb = -W2 + 2 * W2 * i / n + 0.03, -W2 + 2 * W2 * (i + 1) / n - 0.03
            m.glass(xa, 0.12, xb, 1.0, D - 0.04, GLASS_BALC)
            m.glass(xa, 1.05, xb, ytop - 0.08, D - 0.04 - (0.015 if i % 2 else 0.0), GLASS_BALC)
        for s in (-1, 1):   # side glazing: frame only + one pane
            x = s * W2
            m.box(x - 0.03, 0.0, 0.0, x + 0.03, ytop, D, "aluminium", GR, skip=("top", "bottom"))
        m.box(-W2, ytop, 0.0, W2, st.FH, D, "marble", (0.97, 0.97, 0.96, 1), skip=("back",))
    return m


def m9_blank(name, gf=False, orn=False):
    st = M9
    m = Mod(name)
    H = st.FH + (st.PL if gf else 0.0)
    m9_wall(m, H, [])
    if gf:
        m.box(-st.BW / 2, 0.0, 0.0, st.BW / 2, 0.18, 0.04, "plinth", (0.5, 0.5, 0.52, 0), skip=("back",))
    if orn:   # end walls: two-tone vertical fins (wood-look) that run the whole height
        for x in (-0.9, 0.0, 0.9):
            m.box(x - 0.08, 0.0, 0.0, x + 0.08, st.FH, 0.28, "paint_brown", WD, skip=("back", "top", "bottom"))
    m.box(-st.BW / 2, H - 0.06, 0.0, st.BW / 2, H + 0.06, 0.03, "marble", (0.86, 0.86, 0.85, 1), skip=("back",))
    return m


def m9_entrance():
    """Lobby entrance: glazed double door with side lights, slim cantilever canopy with downlights, house
    number lightbox, step-free threshold and intercom."""
    st = M9
    m = Mod("entrance")
    H = st.FH + st.PL
    op = (-1.3, 0.12, 1.3, 3.2)
    m9_wall(m, H, [op])
    m.reveal(*op, 0.25, mat="marble", col=CL)
    fz = -0.15
    frame_rect(m, *op, fz, 0.07, 0.08, "aluminium", GR)
    for x in (-0.65, 0.65):
        m.box(x - 0.04, op[1], fz - 0.08, x + 0.04, op[3], fz, "aluminium", GR, skip=("back",))
    m.box(-0.65, 2.45, fz - 0.08, 0.65, 2.52, fz, "aluminium", GR, skip=("back",))
    m.glass(-0.61, op[1] + 0.07, -0.02, 2.45, fz - 0.04, GLASS_SHOP)
    m.glass(0.02, op[1] + 0.07, 0.61, 2.45, fz - 0.04, GLASS_SHOP)
    m.box(-0.02, op[1], fz - 0.08, 0.02, 2.45, fz, "aluminium", GR)
    for (a, b) in ((-1.23, -0.69), (0.69, 1.23)):
        m.glass(a, op[1] + 0.07, b, op[3] - 0.07, fz - 0.04, GLASS_SHOP)
    m.glass(-0.61, 2.52, 0.61, op[3] - 0.07, fz - 0.04, GLASS_SHOP)
    for x in (-0.12, 0.12):    # long bar handles
        m.box(x - 0.015, 0.95, fz + 0.0, x + 0.015, 1.75, fz + 0.05, "aluminium", (0.8, 0.8, 0.8, 0))
    # canopy: thin white slab with wood-look soffit and two downlights
    cy = 3.45
    m.box(-1.55, cy, 0.0, 1.55, cy + 0.16, 1.9, "marble", (0.97, 0.97, 0.96, 1), skip=("back",))
    m.quad((-1.5, cy - 0.003, 1.85), (1.5, cy - 0.003, 1.85), (1.5, cy - 0.003, 0.05), (-1.5, cy - 0.003, 0.05), "paint_brown", WD)
    for x in (-0.8, 0.8):
        m.poly([(x - 0.08, cy - 0.006, 1.08), (x + 0.08, cy - 0.006, 1.08), (x + 0.08, cy - 0.006, 0.92), (x - 0.08, cy - 0.006, 0.92)],
               "glass", (0.04, 0.04, 0.5, GLASS_LAMP), uvs=[(0, 0), (1, 0), (1, 1), (0, 1)])
    # house number lightbox right of the door, intercom left
    m.box(1.38, 2.3, 0.0, 1.58, 2.7, 0.05, "aluminium", GR)
    m.glass(1.4, 2.33, 1.56, 2.67, 0.051, GLASS_LAMP, 0.7)
    m.box(-1.55, 1.25, 0.0, -1.38, 1.6, 0.03, "aluminium", (0.55, 0.56, 0.58, 0))
    m.box(-1.52, 1.5, 0.03, -1.41, 1.56, 0.035, "rubber", (2.0, 2.4, 2.6, 0))
    # step-free porch: one shallow granite step
    m.box(-1.5, 0.0, 0.0, 1.5, 0.12, 1.6, "plinth", (0.55, 0.55, 0.57, 0), skip=("back",))
    m.box(-st.BW / 2, 0.0, 0.0, -1.3, 0.18, 0.04, "plinth", (0.5, 0.5, 0.52, 0), skip=("back",))
    m.box(1.3, 0.0, 0.0, st.BW / 2, 0.18, 0.04, "plinth", (0.5, 0.5, 0.52, 0), skip=("back",))
    m.box(-st.BW / 2, H - 0.06, 0.0, st.BW / 2, H + 0.06, 0.03, "marble", (0.86, 0.86, 0.85, 1), skip=("back",))
    return m


def m9_stair():
    """Stair core: a continuous vertical glazed strip, graphite spandrel at each landing (lit at night)."""
    st = M9
    m = Mod("stair")
    op = (-0.55, 0.0, 0.55, st.FH)
    m9_wall(m, st.FH, [op])
    m.reveal(*op, 0.2, mat="marble", col=CL)
    fz = -0.12
    m.box(op[0], 0.0, fz - 0.06, op[2], 0.45, fz, "aluminium", GR)
    m.box(op[0], 0.45, fz - 0.06, op[0] + 0.05, op[3], fz, "aluminium", GR)
    m.box(op[2] - 0.05, 0.45, fz - 0.06, op[2], op[3], fz, "aluminium", GR)
    m.glass(op[0] + 0.05, 0.45, op[2] - 0.05, op[3], fz - 0.03, GLASS_STAIR)
    return m


def m9_shop(idx):
    """Commercial unit on the street side: storefront glazing, glass door, slim steel canopy, lit sign band."""
    st = M9
    m = Mod("shop%d" % idx)
    H = st.FH + st.PL
    op = (-1.45, 0.12, 1.45, 3.25)
    m9_wall(m, H, [op])
    m.reveal(*op, 0.18, mat="marble", col=CL)
    fz = -0.1
    frame_rect(m, *op, fz, 0.07, 0.08, "aluminium", GR)
    xd = -0.4
    m.box(xd - 0.035, op[1], fz - 0.08, xd + 0.035, op[3], fz, "aluminium", GR, skip=("back",))
    m.box(op[0], 2.55, fz - 0.08, xd, 2.62, fz, "aluminium", GR, skip=("back",))
    m.glass(op[0] + 0.07, op[1] + 0.02, xd - 0.035, 2.55, fz - 0.04, GLASS_SHOP)     # door
    m.glass(op[0] + 0.07, 2.62, xd - 0.035, op[3] - 0.07, fz - 0.04, GLASS_SHOP)
    m.glass(xd + 0.035, op[1] + 0.07, op[2] - 0.07, op[3] - 0.07, fz - 0.04, GLASS_SHOP)   # display
    m.box(op[0] + 0.12, 1.0, fz, op[0] + 0.15, 1.6, fz + 0.04, "aluminium", (0.8, 0.8, 0.8, 0))
    # slim steel canopy on two tie rods
    cy = 3.32
    m.box(-1.55, cy, 0.0, 1.55, cy + 0.08, 1.1, "aluminium", GR, skip=("back",))
    for s in (-1, 1):
        x = s * 1.3
        m.quad((x - 0.01, cy + 0.9, 0.0), (x + 0.01, cy + 0.9, 0.0), (x + 0.01, cy + 0.08, 1.05), (x - 0.01, cy + 0.08, 1.05), "rail_steel")
    # sign band: own sign face (bldkit_sign, row per instance), dark backing
    pal = [(0.12, 0.12, 0.13), (0.1, 0.3, 0.55), (0.55, 0.12, 0.12)]
    m.box(-1.5, 3.55, 0.0, 1.5, 4.15, 0.08, "enamel", (*pal[idx % 3], 0))
    m.poly([(-1.4, 3.62, 0.085), (1.4, 3.62, 0.085), (1.4, 4.08, 0.085), (-1.4, 4.08, 0.085)], "sign",
           (1, 1, 1, 0), uvs=[(0, 0), (1, 0), (1, 1), (0, 1)])
    m.box(-st.BW / 2, 0.0, 0.0, -1.45, 0.18, 0.04, "plinth", (0.5, 0.5, 0.52, 0), skip=("back",))
    m.box(1.45, 0.0, 0.0, st.BW / 2, 0.18, 0.04, "plinth", (0.5, 0.5, 0.52, 0), skip=("back",))
    m.box(-st.BW / 2, H - 0.06, 0.0, st.BW / 2, H + 0.06, 0.03, "marble", (0.86, 0.86, 0.85, 1), skip=("back",))
    return m


def m9_parapet():
    st = M9
    m = Mod("parapet")
    m.box(-st.BW / 2, 0.0, -0.02, st.BW / 2, 0.08, 0.0, "rubber", (0.6, 0.6, 0.6, 0), skip=("back",))   # shadow gap
    m.wall(st.BW, st.PAR - 0.08, [], mat="marble", col=CL, seam=0.01, y0=0.08)
    m.box(-st.BW / 2, st.PAR, -0.28, st.BW / 2, st.PAR + 0.05, 0.04, "aluminium", GR)
    m.quad((st.BW / 2, 0.0, -0.25), (-st.BW / 2, 0.0, -0.25), (-st.BW / 2, st.PAR, -0.25), (st.BW / 2, st.PAR, -0.25), "plaster", (0.75, 0.75, 0.74, 0))
    return m


def m9_ac():
    """AC outdoor unit hidden in a graphite louvred basket (new complexes require it)."""
    m = Mod("ac")
    w, h, d = 0.95, 0.7, 0.45
    m.box(-w / 2, -0.05, 0.0, w / 2, 0.0, d, "aluminium", GR)
    m.box(-w / 2, h, 0.0, w / 2, h + 0.04, d, "aluminium", GR)
    for s in (-1, 1):
        m.box(s * w / 2 - 0.02, 0.0, 0.0, s * w / 2 + 0.02, h, d, "aluminium", GR, skip=("top", "bottom"))
    for k in range(3 if SIMPLE else 9):
        y = 0.04 + k * (h - 0.06) / (3 if SIMPLE else 9)
        m.quad((-w / 2, y, d), (w / 2, y, d), (w / 2, y + 0.06, d - 0.04), (-w / 2, y + 0.06, d - 0.04), "aluminium", GR)
    m.box(-w / 2 + 0.05, 0.02, 0.02, w / 2 - 0.05, h - 0.03, d - 0.08, "rubber", (0.6, 0.6, 0.6, 0), skip=("back",))
    return m


def m9_roofbox():
    """Lift machine room / roof exit, clad like the facade, with louvres and a railing."""
    m = Mod("roofbox")
    m.box(-2.0, 0.0, -1.6, 2.0, 2.6, 1.6, "marble", (0.9, 0.9, 0.89, 1))
    m.box(-2.05, 2.6, -1.65, 2.05, 2.7, 1.65, "aluminium", GR)
    m.box(-0.5, 0.0, 1.6, 0.5, 2.1, 1.62, "door_steel", (0.35, 0.36, 0.38, 0))
    for k in range(6):
        y = 0.9 + k * 0.18
        m.quad((-2.0 - 0.001, y, 0.6), (-2.0 - 0.001, y, -0.6), (-2.08, y + 0.1, -0.6), (-2.08, y + 0.1, 0.6), "aluminium", GR)
    return m


def build_m9():
    st = M9
    random.seed(361)
    mods = []
    for s in ("wood", "wood_brown", "pvc"):
        mods.append(m9_window("win_%s" % s, s))
        mods.append(m9_gf("win_%s_gf" % s, s))
        mods.append(m9_gf("win_%s_gf_bars" % s, s))   # no bars on new buildings: same storefront
    mods.append(m9_window("win_wood_two", "wood", two=True))
    mods.append(m9_window("win_pvc_two", "pvc", two=True))
    mods.append(m9_gf("win_wood_two_gf_bars", "pvc"))
    for k in ("open", "alu", "diy"):
        mods.append(m9_balcony(k))
    mods.append(m9_balcony("alu", top=True))
    mods.append(m9_balcony("diy", top=True))
    mods.append(m9_blank("blank"))
    mods.append(m9_blank("blank_gf", gf=True))
    mods.append(m9_blank("blank_orn", orn=True))
    mods.append(m9_entrance())
    mods.append(m9_stair())
    for i in range(3):
        mods.append(m9_shop(i))
    mods.append(m9_parapet())
    mods.extend([m9_ac(), m_dish(), m9_roofbox()])
    return st, mods


# ------------------------------------------------------------------ bpy output

def region_uv(mat, u, v):
    """metres within a module -> atlas UV of the material's region (4 m square)"""
    r = REGION[mat]
    gx, gy = r % 4, r // 4
    u = min(max(u, PAD), 4.0 - PAD)
    v = min(max(v, PAD), 4.0 - PAD)
    return ((gx + u / 4.0) / 4.0, 1.0 - (gy + 1) / ROWS + (v / 4.0) / ROWS)


# ------------------------------------------------------------------ baked ambient occlusion
AO_ON = "--noao" not in sys.argv


def bake_ao(m, dist=1.6, n=14, ground=None, strength=0.6):
    """Per-corner ambient occlusion by ray casting inside the module (and an optional ground plane at
    y = ground). Multiplies the corner colour rgb (an albedo multiplier in our shaders), so wall/ground
    joins, balcony undersides, window reveals and inner corners stay darker on every quality level."""
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    if not m.f:
        return
    verts = list(m.v)
    polys = [list(f[0]) for f in m.f]
    if ground is not None:
        b = len(verts)
        xs = [v[0] for v in m.v]; zs = [v[2] for v in m.v]
        e = dist * 4
        verts += [(min(xs) - e, ground, min(zs) - e), (max(xs) + e, ground, min(zs) - e), (max(xs) + e, ground, max(zs) + e), (min(xs) - e, ground, max(zs) + e)]
        polys.append([b, b + 1, b + 2, b + 3])
    tree = BVHTree.FromPolygons([Vector(v) for v in verts], polys, all_triangles=False, epsilon=0.0)
    # fixed hemisphere directions (cosine weighted, Fibonacci spiral)
    hemi = []
    for i in range(n):
        u = (i + 0.5) / n
        r = math.sqrt(u)
        a = i * 2.399963
        hemi.append((r * math.cos(a), r * math.sin(a), math.sqrt(max(0.0, 1 - u))))
    m.ao = {}
    for fi, (idx, mat, uvs, c) in enumerate(m.f):
        if mat in ("glass", "sign") or len(idx) < 3:
            continue
        pts = [Vector(m.v[i]) for i in idx]
        nrm = Vector((0, 0, 0))
        for k in range(len(pts)):
            a, b2 = pts[k], pts[(k + 1) % len(pts)]
            nrm.x += (a.y - b2.y) * (a.z + b2.z)
            nrm.y += (a.z - b2.z) * (a.x + b2.x)
            nrm.z += (a.x - b2.x) * (a.y + b2.y)
        if nrm.length < 1e-9:
            continue
        nrm.normalize()
        t1 = nrm.cross(Vector((0, 1, 0)) if abs(nrm.y) < 0.9 else Vector((1, 0, 0))).normalized()
        t2 = nrm.cross(t1)
        cen = sum(pts, Vector((0, 0, 0))) / len(pts)
        vals = []
        for p in pts:
            q = p + (cen - p) * min(1.0, 0.06 / max(1e-4, (cen - p).length)) + nrm * 0.015
            occ = 0.0
            for (hx, hy, hz) in hemi:
                d = t1 * hx + t2 * hy + nrm * hz
                hit = tree.ray_cast(q, d, dist)
                if hit[0] is not None:
                    occ += 1.0 - hit[3] / dist
            ao = 1.0 - strength * occ / n
            vals.append(max(0.25, ao))
        # big wall faces: corner values would smear dark streaks across the whole strip, so keep them
        # flat at the lightest corner (reveals, sills and undersides keep their gradients)
        edge = max((pts[k] - pts[(k + 1) % len(pts)]).length for k in range(len(pts)))
        if abs(nrm.y) < 0.4 and edge > 0.7:
            v = max(vals)
            vals = [v] * len(vals)
        elif edge > 6.0:
            # landmark-size roofs and floors: every corner touches a hip cap or a wall, and the interpolated
            # corner value would shade the whole 20 m face; use the occlusion seen from its middle instead
            q = cen + nrm * 0.015
            occ = sum(1.0 - h[3] / dist for h in (tree.ray_cast(q, t1 * hx + t2 * hy + nrm * hz, dist) for (hx, hy, hz) in hemi) if h[0] is not None)
            vals = [max(0.25, 1.0 - strength * occ / n)] * len(vals)
        m.ao[fi] = vals


def ao_col(m, fi, k, c):
    a = getattr(m, "ao", {}).get(fi)
    if not a:
        return c
    f = a[k]
    return (c[0] * f, c[1] * f, c[2] * f, c[3])


def to_bpy(m, mats):
    if AO_ON and not hasattr(m, "ao"):
        bake_ao(m, 1.2, 12, None, 0.55)
    verts = [(x, -z, y) for (x, y, z) in m.v]
    faces = [f[0] for f in m.f]
    me = bpy.data.meshes.new(m.name)
    me.from_pydata(verts, [], faces)
    me.materials.append(mats["atlas"])
    me.materials.append(mats["glass"])
    has_sign = any(f[1] == "sign" for f in m.f)
    if has_sign:
        me.materials.append(mats["sign"])
    me.uv_layers.new(name="UVMap")
    me.color_attributes.new("Col", 'FLOAT_COLOR', 'CORNER')
    # fetch after both are created: adding an attribute reallocates the others
    uvl = me.uv_layers["UVMap"]
    col = me.color_attributes["Col"]
    for pi, (idx, mat, uvs, c) in enumerate(m.f):
        poly = me.polygons[pi]
        poly.material_index = 1 if mat == "glass" else (2 if mat == "sign" else 0)
        poly.use_smooth = pi in m.smooth
        pts = [m.v[i] for i in idx]
        if mat not in ("glass", "sign"):
            # face normal in module coords -> projection axis
            ax = [pts[1][k] - pts[0][k] for k in range(3)]
            bx = [pts[2][k] - pts[0][k] for k in range(3)]
            n = (ax[1] * bx[2] - ax[2] * bx[1], ax[2] * bx[0] - ax[0] * bx[2], ax[0] * bx[1] - ax[1] * bx[0])
            a = [abs(t) for t in n]
        for k, li in enumerate(poly.loop_indices):
            if mat in ("glass", "sign"):
                uvl.data[li].uv = uvs[k]
            else:
                p = pts[k]
                if uvs is not None:                      # pre-tiled faces (houses.tile_uv): metres in the region
                    uu, vv = uvs[k]
                elif a[1] >= a[0] and a[1] >= a[2]:     # horizontal face: x, z
                    uu, vv = p[0] + 2.0, p[2] + 2.0
                elif a[0] >= a[2]:                       # faces along x: z, y
                    uu, vv = p[2] + 2.0, p[1]
                else:                                    # facade faces: x, y
                    uu, vv = p[0] + 2.0, p[1]
                uvl.data[li].uv = region_uv(mat, uu, vv)
            col.data[li].color = ao_col(m, pi, k, c)
    me.validate()
    if m.smooth:
        # weld the vertices of smooth faces so domes and round shafts shade smooth (loop UVs/colours kept)
        bm = bmesh.new()
        bm.from_mesh(me)
        sv = list({v for f in bm.faces if f.smooth for v in f.verts})
        bmesh.ops.remove_doubles(bm, verts=sv, dist=1e-4)
        bm.to_mesh(me)
        bm.free()
    me.update()
    o = bpy.data.objects.new(m.name, me)
    bpy.context.collection.objects.link(o)
    return o


def make_mats():
    mats = {}
    for n, rgb in (("atlas", (0.8, 0.8, 0.8)), ("glass", (0.2, 0.25, 0.3)), ("sign", (0.9, 0.3, 0.2))):
        mt = bpy.data.materials.new(n)
        mt.use_nodes = True
        mt.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*rgb, 1)
        mats[n] = mt
    return mats


# ------------------------------------------------------------------ LOD facade bake

PXM = 40.0     # px per metre in the LOD atlas (BW 3.2 m -> 128 px)
LOD_ROWS = [   # (row name, modules left to right); row height = module height
    ("U", ["win_wood", "win_wood_brown", "win_pvc", "win_wood_two", "win_pvc_two", "balc_alu", "balc_diy", "balc_open"]),
    ("S", ["stair", "blank", "blank_orn", "balc_alu_top", "balc_diy_top"]),
    ("G", ["win_wood_gf", "win_wood_brown_gf", "win_pvc_gf", "win_wood_gf_bars", "win_pvc_gf_bars", "entrance", "blank_gf", "shop0"]),
    ("P", ["parapet"]),
]


def bake_lod(st, objs, out_prefix):
    """Render the kit's modules head-on (orthographic, Cycles, emission only) into a facade atlas for the mid LOD:
    <prefix>_lod.png albedo (with baked AO), <prefix>_lodd.png data (R tint mask, G glass mask, B AO),
    <prefix>_lodn.png tangent-space normal map. Layout = LOD_ROWS, rows stacked from the top."""
    import os
    scene = bpy.context.scene
    W, H = 1024, 512
    heights = {"U": st.FH, "S": st.FH, "G": st.FH + st.PL, "P": st.PAR + 0.04}
    y0 = 0.0
    layout = []
    for rn, names in LOD_ROWS:
        hpx = heights[rn] * PXM
        for k, nm in enumerate(names):
            o = objs[nm]
            o.location = (k * st.BW + st.BW / 2, 0.0, -(y0 + hpx) / PXM)
        layout.append((rn, y0, hpx))
        y0 += hpx
    for o in objs.values():
        if all(o.name not in names for _, names in LOD_ROWS):
            o.hide_render = True
    img = bpy.data.images.load(os.path.abspath(os.path.join(os.path.dirname(out_prefix), "atlas_albedo.png")))
    cam_d = bpy.data.cameras.new("cam")
    cam_d.type = 'ORTHO'
    cam_d.ortho_scale = W / PXM
    cam = bpy.data.objects.new("cam", cam_d)
    scene.collection.objects.link(cam)
    cam.location = (W / PXM / 2, -20.0, -H / PXM / 2)
    cam.rotation_euler = (math.pi / 2, 0, 0)
    scene.camera = cam
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 24
    scene.cycles.use_denoising = False
    scene.render.resolution_x, scene.render.resolution_y = W, H
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.view_settings.view_transform = 'Standard'
    scene.render.image_settings.file_format = 'PNG'
    scene.render.image_settings.color_mode = 'RGBA'
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.0
    scene.world = world

    def setup(mt, mode, glass):
        nt = mt.node_tree
        nt.nodes.clear()
        outn = nt.nodes.new("ShaderNodeOutputMaterial")
        em = nt.nodes.new("ShaderNodeEmission")
        nt.links.new(em.outputs[0], outn.inputs[0])
        ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
        ao.inputs["Distance"].default_value = 0.6
        ao.samples = 8
        vc = nt.nodes.new("ShaderNodeVertexColor")
        vc.layer_name = "Col"
        if mode == "alb":
            if glass:
                rgb = nt.nodes.new("ShaderNodeRGB")
                rgb.outputs[0].default_value = (0.03, 0.035, 0.04, 1)
                col = rgb.outputs[0]
            else:
                tx = nt.nodes.new("ShaderNodeTexImage")
                tx.image = img
                tx.interpolation = 'Linear'
                mul = nt.nodes.new("ShaderNodeMix")
                mul.data_type = 'RGBA'
                mul.blend_type = 'MULTIPLY'
                mul.inputs[0].default_value = 1.0
                nt.links.new(tx.outputs[0], mul.inputs[6])
                nt.links.new(vc.outputs[0], mul.inputs[7])
                col = mul.outputs[2]
            m2 = nt.nodes.new("ShaderNodeMix")
            m2.data_type = 'RGBA'
            m2.blend_type = 'MULTIPLY'
            # AO darkens recesses (window reveals, under balconies): factor 0.55
            m2.inputs[0].default_value = 0.55
            nt.links.new(col, m2.inputs[6])
            nt.links.new(ao.outputs[0], m2.inputs[7])
            nt.links.new(m2.outputs[2], em.inputs[0])
        elif mode == "data":
            cmb = nt.nodes.new("ShaderNodeCombineColor")
            if glass:
                cmb.inputs[0].default_value = 0.0
                cmb.inputs[1].default_value = 1.0
            else:
                sep = nt.nodes.new("ShaderNodeSeparateColor")
                nt.links.new(vc.outputs[0], sep.inputs[0])
                nt.links.new(vc.outputs[1], cmb.inputs[0])      # vertex alpha = tint mask
                cmb.inputs[1].default_value = 0.0
            nt.links.new(ao.outputs[1], cmb.inputs[2])
            nt.links.new(cmb.outputs[0], em.inputs[0])
        else:   # nrm: world normal -> module tangent space (x, up, out) = (bx, bz, -by)
            geo = nt.nodes.new("ShaderNodeNewGeometry")
            sep = nt.nodes.new("ShaderNodeSeparateXYZ")
            nt.links.new(geo.outputs["Normal"], sep.inputs[0])
            cmb = nt.nodes.new("ShaderNodeCombineColor")
            for i, (src, sign) in enumerate([(0, 1), (2, 1), (1, -1)]):
                mth = nt.nodes.new("ShaderNodeMath")
                mth.operation = 'MULTIPLY_ADD'
                mth.inputs[1].default_value = 0.5 * sign
                mth.inputs[2].default_value = 0.5
                nt.links.new(sep.outputs[src], mth.inputs[0])
                nt.links.new(mth.outputs[0], cmb.inputs[i])
            nt.links.new(cmb.outputs[0], em.inputs[0])

    for mode, suffix in (("alb", "_lod"), ("data", "_lodd"), ("nrm", "_lodn")):
        for mt in bpy.data.materials:
            if mt.name in ("atlas", "glass"):
                setup(mt, mode, mt.name == "glass")
        scene.view_settings.view_transform = 'Standard'
        if mode != "alb":
            scene.display_settings.display_device = 'sRGB'
            scene.view_settings.view_transform = 'Raw'
        scene.render.filepath = os.path.abspath(out_prefix + suffix + ".png")
        bpy.ops.render.render(write_still=True)
        print("baked", scene.render.filepath)
    with open(out_prefix + "_lod.txt", "w") as f:
        for (rn, yy, hpx), (_, names) in zip(layout, LOD_ROWS):
            f.write("%s %.1f %.1f %s\n" % (rn, yy, hpx, " ".join(names)))


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    kit = argv[0] if argv else "p5"
    out = argv[1] if len(argv) > 1 else "assets/bldkit/%s.glb" % kit
    bpy.ops.wm.read_factory_settings(use_empty=True)
    global SIMPLE
    build = {"p5": build_p5, "p9": build_p9, "b4": build_b4, "m9": build_m9}[kit]
    st, mods = build()
    SIMPLE = True
    _, lo = build()
    SIMPLE = False
    mods.extend(shadow_proxies(st, [m.name for m in mods], kit == "p9"))
    LO = ("win_", "balc_", "entrance", "stair")
    for m in lo:
        if m.name.startswith(LO):
            m.name += "_lo"
            mods.append(m)
    mats = make_mats()
    tris = 0
    objs = {}
    for i, m in enumerate(mods):
        o = to_bpy(m, mats)
        objs[m.name] = o
        o.location = (i * 5.0, 0, 0)   # spread out for inspection; the game uses each mesh at its origin
        t = sum(len(f[0]) - 2 for f in m.f)
        tris += t
        print("module %-22s %5d tris" % (m.name, t))
    print("modules", len(mods), "tris", tris)
    bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_vertex_color='ACTIVE', export_all_vertex_colors=True,
                              export_materials='PLACEHOLDER', export_yup=True, export_apply=True)
    with open(out.replace(".glb", ".txt"), "w") as f:
        f.write("BW %.3f FH %.3f PL %.3f PAR %.3f ENT %.2f\n" % (st.BW, st.FH, st.PL, st.PAR, st.ENT))
    if "bake" in argv:
        bake_lod(st, objs, out.replace(".glb", ""))


if __name__ == "__main__":
    main()
