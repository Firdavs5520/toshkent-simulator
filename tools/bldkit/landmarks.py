"""Tashkent landmarks modelled from scratch in Blender (bpy), no downloaded models or textures.

Each landmark is one glb (assets/bldkit/lm_<id>.glb) in local space: X across the main facade,
Y up, +Z out of the main facade (towards the street), origin at the centre of the footprint on the ground.
scripts/osm_landmarks.gd places it on the real OSM footprint facing the nearest road.

Materials: "lm" = the building-kit atlas with tiled UVs (UV in units of 4 m, unbounded; UV2.x = atlas region),
so big walls and domes tile without stretching (scripts/shaders/bldkit_lm.gdshader); "glass" = window shader.

    bv/bin/python tools/bldkit/landmarks.py -- minor assets/bldkit/lm_minor.glb
"""
import math
import os
import sys

import bpy
import bmesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402  (Mod, REGION, glass kinds, palette)
from kit import Mod, REGION, srgb  # noqa: E402
import houses  # noqa: E402  (hip_roof: tin roof with ridge caps)

GLASS_HALL = 0.65     # big lit hall behind lattice (mosques, theatre)
GLASS_CW = 0.85       # curtain wall: tinted glass, open lit floor behind (malls, offices)

WHITE = (1.0, 1.0, 1.0, 0)
MARBLE = (1.0, 1.0, 1.0, 0)
SKY = srgb(120, 196, 226)           # Minor dome: light sky blue glaze
TURQ = srgb(30, 160, 176)
COBALT = srgb(26, 62, 150)
OCHRE = srgb(214, 160, 60)
CREAM = srgb(244, 236, 214)


# Juma treatment (Firdavs 12-17: deep openings, proud frames, real cornice overhang) for the older landmarks
# built before it: main() sets DEEP for every key in DEEP_KEYS. Juma keeps its own measured numbers.
DEEP = False
DEEP_KEYS = {"muftiyat", "hazrati_imom", "kokaldosh", "tilla_shayx", "barakxon", "muyi_muborak", "islom_markazi",
             "kaffol_shoshiy", "yunusxon", "kaldirgochbiy", "hovendi"}


def deepen(d):
    """Reveal depth under DEEP: thin 0.3-0.6 m reveals read as painted holes in low sun; real brick/stone
    walls of these buildings are 0.8-1.2 m. Deep loggias (> 1.1 m) and hairline faces stay as built."""
    if not DEEP or d < 0.1:
        return d
    return d * 1.7 if d < 0.6 else max(d, min(1.1, d * 1.6))


class L(Mod):
    """Mod with landmark helpers. smooth: indices of faces to shade smooth (domes, columns)."""

    def __init__(self, name):
        super().__init__(name)
        self.smooth = set()
        self.col = []        # collision boxes in local space: (x0, y0, z0, x1, y1, z1)
        self.trees = []      # game trees on the grounds (x, z, TreeKit species): written as 'T x z k' lines in the .col file
        self.lamps = []      # lamp heads as (v0, v1) vertex ranges: their centre is written as 'P x y z' (game lights them at night)

    def poly(self, pts, mat, col=(1, 1, 1, 1), uvs=None):
        """Glass colour carries the pane size in 4 m units (rg) and vertex colours are clamped to 1 on import,
        so a glass quad over 4 m is split into pieces under 3.6 m (else the room behind it shrinks into stripes)."""
        if mat != "glass" or uvs is None or len(pts) != 4 or (col[0] <= 0.9 and col[1] <= 0.9):
            return super().poly(pts, mat, col, uvs)
        nu, nv = max(1, math.ceil(col[0] / 0.9)), max(1, math.ceil(col[1] / 0.9))
        # uvs may be world-scale (arch_wall): snap each corner to 0/1 by which half of the uv range it is in
        us, vs = [a for a, _ in uvs], [b for _, b in uvs]
        um, vm = (min(us) + max(us)) / 2, (min(vs) + max(vs)) / 2
        uvs = [(1.0 if a > um else 0.0, 1.0 if b > vm else 0.0) for a, b in uvs]
        def at(u, v):    # bilinear over the quad by its 0/1 uv corners
            w = [(1 - abs(uu - u)) * (1 - abs(vv - v)) for uu, vv in uvs]
            return tuple(sum(w[k] * pts[k][i] for k in range(4)) for i in range(3))
        for i in range(nu):
            for j in range(nv):
                q = [at((i + uu) / nu, (j + vv) / nv) for uu, vv in uvs]
                super().poly(q, mat, (col[0] / nu, col[1] / nv, (col[2] + i * 0.137 + j * 0.31) % 1.0, col[3]), uvs)

    def spoly(self, pts, mat, col=(1, 1, 1, 0)):
        self.smooth.add(len(self.f))
        self.poly(pts, mat, col)

    # ---- solids
    def prism(self, pts2, y0, y1, mat, col=WHITE, top=True, bottom=False, smooth=False):
        """Vertical prism over a CCW (x, z) polygon (z = +out)."""
        pts2 = ccw(pts2)
        n = len(pts2)
        add = self.spoly if smooth else self.poly
        for i in range(n):
            (x0, z0), (x1, z1) = pts2[i], pts2[(i + 1) % n]
            add([(x1, y0, z1), (x0, y0, z0), (x0, y1, z0), (x1, y1, z1)], mat, col)
        if top:
            self.hpoly(pts2, y1, mat, col, up=True)
        if bottom:
            self.hpoly(pts2, y0, mat, col, up=False)

    def hpoly(self, pts2, y, mat, col=WHITE, up=True):
        """Horizontal polygon at height y facing up (or down), any winding."""
        p = ccw(list(pts2))
        self.poly([(x, y, z) for x, z in (p[::-1] if up else p)], mat, col)

    def lathe(self, cx, cz, prof, seg, mat, col=WHITE, y0=0.0, cap=True):
        """Surface of revolution: prof = [(r, y)] from bottom to top, smooth shaded."""
        ring = lambda r, y: [(cx + r * math.cos(2 * math.pi * i / seg), y0 + y, cz + r * math.sin(2 * math.pi * i / seg)) for i in range(seg)]
        rings = [ring(r, y) for r, y in prof]
        for k in range(len(rings) - 1):
            A, B = rings[k], rings[k + 1]
            for i in range(seg):
                j = (i + 1) % seg
                if prof[k + 1][0] < 1e-4:
                    self.spoly([A[j], A[i], B[i]], mat, col)
                else:
                    self.spoly([A[j], A[i], B[i], B[j]], mat, col)


    def column(self, cx, cz, y0, y1, r, mat="marble", col=WHITE, seg=8, base=True):
        """Octagonal column with a stepped base and a carved (stalactite-like) capital."""
        if base:
            self.prism(sq(cx, cz, r * 1.6), y0, y0 + 0.35, mat, col)
            self.prism(oct_(cx, cz, r * 1.25), y0 + 0.35, y0 + 0.6, mat, col)
            y0 += 0.6
        hc = min(1.0, (y1 - y0) * 0.14)
        self.lathe(cx, cz, [(r, y0), (r * 0.92, y1 - hc)], seg, mat, col)
        # capital: three widening rings, like muqarnas brackets
        self.lathe(cx, cz, [(r * 0.92, y1 - hc), (r * 1.15, y1 - hc * 0.6), (r * 1.15, y1 - hc * 0.45), (r * 1.45, y1 - hc * 0.1), (r * 1.45, y1)], seg, mat, col)
        self.prism(sq(cx, cz, r * 1.6), y1, y1 + 0.25, mat, col)


def sq(cx, cz, h):
    return [(cx - h, cz + h), (cx + h, cz + h), (cx + h, cz - h), (cx - h, cz - h)][::-1]


def oct_(cx, cz, r, n=8, rot=math.pi / 8):
    return [(cx + r * math.cos(rot + 2 * math.pi * i / n), cz + r * math.sin(rot + 2 * math.pi * i / n)) for i in range(n)]


def ccw(pts):
    a = sum(pts[i][0] * pts[(i + 1) % len(pts)][1] - pts[(i + 1) % len(pts)][0] * pts[i][1] for i in range(len(pts)))
    return pts if a > 0 else pts[::-1]


def rect2(x0, z0, x1, z1):
    """CCW in (x, -z) seen from above -> in (x, z) the order that gives outward side faces."""
    return [(x0, z1), (x1, z1), (x1, z0), (x0, z0)][::-1]


# ------------------------------------------------------------------ arches

def arch_curve(cx, w, ys, ah, n=7):
    """Pointed (Central Asian) arch from the left springing to the right one: [(x, y)]."""
    pts = []
    for i in range(n + 1):
        u = i / n
        pts.append((cx - w / 2 * (1 - u), ys + ah * (math.sqrt(max(0.0, 1 - (1 - u) ** 2)) * 0.72 + 0.28 * u)))
    right = [(2 * cx - x, y) for x, y in pts[::-1][1:]]
    return pts + right


def arch_wall(m, x0, x1, y0, y1, z, arches, mat, col, depth=0.5, glass=None, lattice=False, back=True):
    """Wall plane facing +Z with pointed-arch openings. arches: [(cx, w, y_bottom, y_spring, arch_h)].
    Openings get reveals of `depth`; glass kind (or None = open, e.g. a gallery) and optional lattice."""
    depth = deepen(depth)
    cuts = sorted(a for a in arches)
    xs = [x0]
    for a in cuts:
        xs += [a[0] - a[1] / 2, a[0] + a[1] / 2]
    xs.append(x1)
    # piers between openings: full height
    for i in range(0, len(xs), 2):
        if xs[i + 1] - xs[i] > 1e-3:
            m.quad((xs[i], y0, z), (xs[i + 1], y0, z), (xs[i + 1], y1, z), (xs[i], y1, z), mat, col)
    for (cx, w, yb, ys, ah) in cuts:
        a, b = cx - w / 2, cx + w / 2
        if yb > y0 + 1e-3:
            m.quad((a, y0, z), (b, y0, z), (b, yb, z), (a, yb, z), mat, col)
        cur = arch_curve(cx, w, ys, ah)
        top = y1
        for k in range(len(cur) - 1):
            (xa, ya), (xb, yb2) = cur[k], cur[k + 1]
            m.quad((xa, ya, z), (xb, yb2, z), (xb, top, z), (xa, top, z), mat, col)
        # reveals: jambs, soffit along the arch, sill
        d = z - depth
        m.quad((a, ys, d), (a, ys, z), (a, yb, z), (a, yb, d), mat, col)      # left jamb faces +x
        m.quad((b, ys, z), (b, ys, d), (b, yb, d), (b, yb, z), mat, col)      # right jamb faces -x
        for k in range(len(cur) - 1):
            (xa, ya), (xb, yb2) = cur[k], cur[k + 1]
            m.quad((xa, ya, z), (xa, ya, d), (xb, yb2, d), (xb, yb2, z), mat, col)
        m.quad((a, yb, z), (b, yb, z), (b, yb, d), (a, yb, d), mat, col)      # sill faces +y
        if glass is not None:
            gz = d + 0.05
            bh = (cur[len(cur) // 2][1] - yb)
            # rectangle part + arch fan, UVs over the whole opening
            uv = lambda x, y: ((x - a) / w, (y - yb) / bh)
            colg = (w / 4.0, bh / 4.0, (cx * 0.37 + yb * 0.11) % 1.0, glass)
            m.poly([(a, yb, gz), (b, yb, gz), (b, ys, gz), (a, ys, gz)], "glass", colg, uvs=[uv(a, yb), uv(b, yb), uv(b, ys), uv(a, ys)])
            apex = cur[len(cur) // 2]
            for k in range(len(cur) - 1):
                (xa, ya), (xb, yb2) = cur[k], cur[k + 1]
                m.poly([(xa, ya, gz), (cx, ys, gz), (xb, yb2, gz)], "glass", colg, uvs=[uv(xa, ya), uv(cx, ys), uv(xb, yb2)])
            if lattice:
                panjara(m, a, yb, b, ys, d + 0.12, 0.08, cur)
        elif back:
            # niche: back wall with a small wooden door (hujra), so the arch reads as a deep recess
            bz = d
            top_y = cur[len(cur) // 2][1]
            m.quad((a, yb, bz), (b, yb, bz), (b, top_y, bz), (a, top_y, bz), mat, (col[0] * 0.8, col[1] * 0.8, col[2] * 0.8, col[3]))
            if isinstance(back, str):
                dw = min(1.1, w * 0.45)
                m.box(cx - dw / 2, yb, bz, cx + dw / 2, yb + min(2.1, (ys - yb) * 0.8), bz + 0.08, "wood_boards", (0.5, 0.32, 0.2, 0))


def panjara(m, x0, y0, x1, y1, z, bar, cur=None):
    """Carved stone/alabaster lattice in a window: diagonal grid (girih-like rhombs) as thin bars."""
    col = (0.98, 0.97, 0.95, 0)
    w = x1 - x0
    n = max(3, int(round(w / 0.35)))
    step = w / n
    # verticals + horizontals (simple, reads as panjara at street distance) + frame
    for i in range(1, n):
        x = x0 + step * i
        m.box(x - bar / 2, y0, z - 0.06, x + bar / 2, y1, z, "marble", col, skip=("back", "top", "bottom"))
    ny = max(3, int(round((y1 - y0) / 0.35)))
    for j in range(1, ny):
        y = y0 + (y1 - y0) * j / ny
        m.box(x0, y - bar / 2, z - 0.06, x1, y + bar / 2, z, "marble", col, skip=("back", "left", "right"))


# ------------------------------------------------------------------ bpy output (tiled UV)

def to_bpy_tiled(m, mats):
    if kit.AO_ON and not hasattr(m, "ao"):
        kit.bake_ao(m, 2.4, 12, 0.0, 0.6)
    verts = [(x, -z, y) for (x, y, z) in m.v]
    me = bpy.data.meshes.new(m.name)
    me.from_pydata(verts, [], [f[0] for f in m.f])
    me.materials.append(mats["lm"])
    me.materials.append(mats["glass"])
    me.uv_layers.new(name="UVMap")
    me.uv_layers.new(name="UV2")
    me.color_attributes.new("Col", 'FLOAT_COLOR', 'CORNER')
    uvl = me.uv_layers["UVMap"]
    uv2 = me.uv_layers["UV2"]
    col = me.color_attributes["Col"]
    for pi, (idx, mat, uvs, c) in enumerate(m.f):
        poly = me.polygons[pi]
        poly.material_index = 1 if mat == "glass" else 0
        poly.use_smooth = pi in m.smooth
        pts = [m.v[i] for i in idx]
        if mat != "glass":
            ax = [pts[1][k] - pts[0][k] for k in range(3)]
            bx = [pts[2][k] - pts[0][k] for k in range(3)]
            n = (ax[1] * bx[2] - ax[2] * bx[1], ax[2] * bx[0] - ax[0] * bx[2], ax[0] * bx[1] - ax[1] * bx[0])
            a = [abs(t) for t in n]
            reg = REGION[mat]
        for k, li in enumerate(poly.loop_indices):
            if mat == "glass":
                uvl.data[li].uv = uvs[k]
                uv2.data[li].uv = (0.0, 0.0)
            else:
                p = pts[k]
                if a[1] >= a[0] and a[1] >= a[2]:
                    uu, vv = p[0], p[2]
                elif a[0] >= a[2]:
                    uu, vv = p[2], p[1]
                else:
                    uu, vv = p[0], p[1]
                uvl.data[li].uv = (uu / 4.0, vv / 4.0)
                uv2.data[li].uv = (reg + 0.5, 1.0 if mat == "glazed" and len(c) > 3 and c[3] >= 0.5 else 0.0)
            col.data[li].color = c if mat == "glass" else kit.ao_col(m, pi, k, c)   # glass colour = size/seed/kind data, never darkened
    me.validate()
    if m.smooth:
        # each face has its own vertices; weld the ones of smooth faces so domes, columns and the
        # statue shade smooth instead of faceted (corner colours and per-loop UVs are kept)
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


def export(mods, out):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = {}
    for n in ("lm", "glass"):
        mats[n] = bpy.data.materials.new(n)
    tris = 0
    for m in mods:
        to_bpy_tiled(m, mats)
        t = sum(len(f[0]) - 2 for f in m.f)
        tris += t
        print("part %-18s %6d tris" % (m.name, t))
    print("total tris", tris)
    bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_vertex_color='ACTIVE', export_all_vertex_colors=True,
                              export_materials='PLACEHOLDER', export_yup=True, export_apply=True, export_normals=True)


# ------------------------------------------------------------------ Minor mosque (2014)

def minaret(m, cx, cz, H, r=2.0):
    """Minor minaret: square marble base, octagonal fluted shaft with tile bands, muqarnas balcony,
    open arcaded lantern, sky-blue dome and gilded finial."""
    m.prism(sq(cx, cz, r * 1.35), 0.0, 7.0, "marble")
    m.prism(sq(cx, cz, r * 1.45), 7.0, 7.4, "marble")
    hb = H * 0.74                       # balcony level
    # 16-sided shaft, slight taper
    seg = 16
    m.lathe(cx, cz, [(r * 1.08, 7.4), (r, hb - 2.6)], seg, "marble")
    for yb in (H * 0.32, H * 0.5):      # turquoise tile bands with white lines
        m.lathe(cx, cz, [(r * 1.02, yb), (r * 1.02, yb + 0.9)], seg, "glazed", TURQ)
        m.lathe(cx, cz, [(r * 1.03, yb + 0.9), (r * 1.03, yb + 1.05)], seg, "glazed", WHITE)
    # balcony brackets: widening rings (stalactites), floor, railing
    m.lathe(cx, cz, [(r, hb - 2.6), (r * 1.08, hb - 2.0), (r * 1.18, hb - 1.95), (r * 1.3, hb - 1.3), (r * 1.4, hb - 1.25), (r * 1.55, hb - 0.4), (r * 1.6, hb)], seg, "marble")
    m.lathe(cx, cz, [(r * 1.6, hb), (r * 1.6, hb + 0.15)], seg, "marble")
    m.poly([(cx + r * 1.6 * math.cos(2 * math.pi * i / seg), hb + 0.15, cz + r * 1.6 * math.sin(2 * math.pi * i / seg)) for i in range(seg)][::-1], "marble")
    for i in range(seg):
        a = 2 * math.pi * i / seg
        m.box(cx + r * 1.52 * math.cos(a) - 0.06, hb + 0.15, cz + r * 1.52 * math.sin(a) - 0.06,
              cx + r * 1.52 * math.cos(a) + 0.06, hb + 1.1, cz + r * 1.52 * math.sin(a) + 0.06, "marble")
    m.lathe(cx, cz, [(r * 1.55, hb + 1.1), (r * 1.55, hb + 1.22)], seg, "marble")
    m.lathe(cx, cz, [(r * 1.49, hb + 1.22), (r * 1.49, hb + 1.1)], seg, "marble")
    # lantern: 8 slender columns with arches, solid core behind
    rl = r * 0.85
    m.lathe(cx, cz, [(rl * 0.7, hb + 0.15), (rl * 0.7, hb + 4.2)], 8, "glazed", COBALT)
    for i in range(8):
        a = 2 * math.pi * i / 8
        m.column(cx + rl * math.cos(a), cz + rl * math.sin(a), hb + 0.15, hb + 3.4, 0.14, seg=6, base=False)
    m.lathe(cx, cz, [(rl * 1.12, hb + 3.4), (rl * 1.12, hb + 4.3), (rl * 1.2, hb + 4.4), (rl * 1.2, hb + 4.6)], 16, "marble")
    m.poly([(cx + rl * 1.2 * math.cos(2 * math.pi * i / 16), hb + 4.6, cz + rl * 1.2 * math.sin(2 * math.pi * i / 16)) for i in range(16)][::-1], "marble")
    # dome + finial
    rd = rl * 1.05
    y = hb + 4.6
    m.lathe(cx, cz, [(rd, 0), (rd * 1.06, rd * 0.35), (rd * 0.96, rd * 0.75), (rd * 0.62, rd * 1.12), (rd * 0.25, rd * 1.38), (0.0, rd * 1.5)], 16, "glazed", SKY, y0=y)
    finial(m, cx, cz, y + rd * 1.45, 0.9)


def finial(m, cx, cz, y, s=1.0):
    """Gilded alem: stacked spheres on a rod and a crescent."""
    m.lathe(cx, cz, [(0.06 * s, 0), (0.06 * s, 0.5 * s)], 6, "gold", WHITE, y0=y)
    for (yy, rr) in ((0.5, 0.22), (1.05, 0.3), (1.6, 0.18)):
        prof = [(0.0001, -rr)] + [(rr * math.sin(math.pi * k / 6), -rr * math.cos(math.pi * k / 6)) for k in range(1, 6)] + [(0.0, rr)]
        prof = [(max(r_, 0.0), h + rr) for r_, h in prof]
        m.lathe(cx, cz, [(p[0] * s, p[1] * s) for p in prof], 10, "gold", WHITE, y0=y + yy * s - rr * s)
    # crescent: flat extruded moon shape facing +Z/-Z
    yc = y + 2.35 * s
    R1, R2, off = 0.42 * s, 0.34 * s, 0.14 * s
    pts = []
    for k in range(13):
        a = -math.pi * 0.85 + 1.7 * math.pi * k / 12
        pts.append((cx + R1 * math.cos(a + math.pi / 2), yc + R1 * math.sin(a + math.pi / 2)))
    inner = []
    for k in range(13):
        a = -math.pi * 0.8 + 1.6 * math.pi * k / 12
        inner.append((cx + R2 * math.cos(a + math.pi / 2), yc + off + R2 * math.sin(a + math.pi / 2)))
    for k in range(12):
        for zz, flip in ((0.05, False), (-0.05, True)):
            q = [(pts[k][0], pts[k][1], cz + zz), (pts[k + 1][0], pts[k + 1][1], cz + zz), (inner[k + 1][0], inner[k + 1][1], cz + zz), (inner[k][0], inner[k][1], cz + zz)]
            m.poly(q if not flip else q[::-1], "gold")


def build_minor():
    m = L("minor")
    # ---- platform with steps along the front, marble
    PX, PZ0, PZ1 = 36.0, -34.0, 30.0
    m.prism(rect2(-PX, PZ0, PX, PZ1), 0.0, 1.2, "marble")
    for k in range(4):
        z = PZ1 + 0.4 * (k + 1)
        m.prism(rect2(-14.0, PZ1, 14.0, z), 0.0, 1.2 - 0.3 * (k + 1), "marble")
    # ---- main prayer hall
    HX, HZ0, HZ1, HY = 21.0, -27.0, 12.0, 17.5
    y0 = 1.2
    # walls: two storeys of pointed windows with lattice, on all four sides (front hidden by the aivan)
    for side in range(4):
        # local frame per side: start, end along the facade, outward normal
        if side == 0:
            A, B = (-HX, HZ1), (HX, HZ1)
        elif side == 1:
            A, B = (HX, HZ1), (HX, HZ0)
        elif side == 2:
            A, B = (HX, HZ0), (-HX, HZ0)
        else:
            A, B = (-HX, HZ0), (-HX, HZ1)
        W = math.dist(A, B)
        n = int(W // 5.4)
        arches = []
        for i in range(n):
            cx = -W / 2 + W * (i + 0.5) / n
            arches.append((cx, 2.2, y0 + 1.6, y0 + 6.2, 1.5))     # tall lower windows
            arches.append((cx, 1.6, y0 + 9.2, y0 + 11.6, 1.1))    # upper windows
        part = L("tmp")
        # build two horizontal bands: lower (y0..y0+8.4) and upper (y0+8.4..HY)
        arch_wall(part, -W / 2, W / 2, y0, y0 + 8.4, 0.0, [a for a in arches if a[2] < y0 + 5], "marble", MARBLE, 0.6, GLASS_HALL, True)
        arch_wall(part, -W / 2, W / 2, y0 + 8.4, HY - 1.6, 0.0, [a for a in arches if a[2] > y0 + 5], "marble", MARBLE, 0.5, GLASS_HALL, True)
        # frieze: turquoise tile band with white edge and a cornice
        part.quad((-W / 2, HY - 1.6, 0.0), (W / 2, HY - 1.6, 0.0), (W / 2, HY - 0.5, 0.0), (-W / 2, HY - 0.5, 0.0), "glazed", COBALT)
        for i in range(int(W / 1.2)):
            x = -W / 2 + 0.6 + i * 1.2
            part.poly([(x, HY - 1.45, 0.01), (x + 0.4, HY - 1.05, 0.01), (x, HY - 0.65, 0.01), (x - 0.4, HY - 1.05, 0.01)], "glazed", TURQ if i % 2 else WHITE)
        part.box(-W / 2 - 0.3, HY - 0.5, -0.2, W / 2 + 0.3, HY, 0.35, "marble", MARBLE, skip=("back",))
        part.box(-W / 2 - 0.2, HY - 1.75, -0.1, W / 2 + 0.2, HY - 1.6, 0.18, "marble", MARBLE, skip=("back",))
        place(m, part, A, B)
    m.hpoly([(-HX, HZ1), (HX, HZ1), (HX, HZ0), (-HX, HZ0)], HY, "marble")   # roof
    # crenellated parapet (small merlons) along the roof edge
    for (A, B) in [((-HX, HZ1), (HX, HZ1)), ((HX, HZ1), (HX, HZ0)), ((HX, HZ0), (-HX, HZ0)), ((-HX, HZ0), (-HX, HZ1))]:
        W = math.dist(A, B)
        part = L("tmp")
        k = int(W / 1.4)
        for i in range(k):
            x = -W / 2 + (i + 0.5) * W / k
            part.box(x - 0.35, HY, -0.3, x + 0.35, HY + 0.9, 0.15, "marble")
            part.box(x - 0.18, HY + 0.9, -0.2, x + 0.18, HY + 1.15, 0.05, "marble")
        place(m, part, A, B)
    # ---- drum + main dome, centred on the hall
    DZ = (HZ0 + HZ1) / 2
    R = 10.2
    m.prism(oct_(0, DZ, R * 1.2), HY, HY + 1.4, "marble")       # octagonal transition
    seg = 32
    drum_h = 6.0
    yd = HY + 1.4
    # drum: 16 arched windows in a 32-gon wall, built as 16 flat bays (each a small arch wall)
    nb = 16
    for i in range(nb):
        a0 = 2 * math.pi * i / nb
        a1 = 2 * math.pi * (i + 1) / nb
        A = (R * math.cos(a0), DZ + R * math.sin(a0))
        B = (R * math.cos(a1), DZ + R * math.sin(a1))
        # place() maps local +Z to the outward side, so walk clockwise seen from above: B -> A
        W = math.dist(A, B)
        part = L("tmp")
        arch_wall(part, -W / 2, W / 2, yd, yd + drum_h - 1.0, 0.0, [(0.0, 1.5, yd + 1.0, yd + 3.6, 0.9)], "marble", MARBLE, 0.5, GLASS_HALL, True)
        part.quad((-W / 2, yd + drum_h - 1.0, 0.0), (W / 2, yd + drum_h - 1.0, 0.0), (W / 2, yd + drum_h, 0.0), (-W / 2, yd + drum_h, 0.0), "glazed", COBALT)
        for kk in range(3):
            x = -W / 2 + W * (kk + 0.5) / 3
            part.poly([(x, yd + drum_h - 0.9, 0.01), (x + 0.32, yd + drum_h - 0.5, 0.01), (x, yd + drum_h - 0.1, 0.01), (x - 0.32, yd + drum_h - 0.5, 0.01)], "glazed", WHITE)
        place(m, part, B, A)
    yb = yd + drum_h
    m.lathe(0, DZ, [(R + 0.35, yb), (R + 0.35, yb + 0.45)], seg, "marble")
    m.poly([(0 + (R + 0.35) * math.cos(2 * math.pi * i / seg), yb + 0.45, DZ + (R + 0.35) * math.sin(2 * math.pi * i / seg)) for i in range(seg)][::-1], "marble")
    # dome: slightly bulbous Timurid profile, sky-blue glaze, white band at the base
    yb += 0.45
    prof = [(R, 0), (R * 1.035, R * 0.22), (R * 1.03, R * 0.42), (R * 0.97, R * 0.62), (R * 0.84, R * 0.84), (R * 0.66, R * 1.03),
            (R * 0.44, R * 1.18), (R * 0.22, R * 1.29), (R * 0.06, R * 1.34), (0.0, R * 1.35)]
    m.lathe(0, DZ, [(R + 0.02, 0), (R * 1.035 + 0.02, R * 0.12)], seg, "glazed", WHITE, y0=yb)
    m.lathe(0, DZ, [(R * 1.035, R * 0.12)] + prof[1:], 48, "glazed", SKY, y0=yb)
    finial(m, 0, DZ, yb + R * 1.34, 2.2)
    # four small corner domes on the hall roof
    for sx in (-1, 1):
        for sz in (-1, 1):
            cx, cz = sx * (HX - 4.5), DZ + sz * ((HZ1 - HZ0) / 2 - 4.5)
            m.prism(oct_(cx, cz, 2.9), HY, HY + 2.2, "marble")
            m.lathe(cx, cz, [(2.6, 0), (2.7, 0.9), (2.3, 1.9), (1.5, 2.7), (0.6, 3.1), (0.0, 3.2)], 20, "glazed", SKY, y0=HY + 2.2)
            finial(m, cx, cz, HY + 5.3, 0.55)
    # ---- front aivan: arcade of marble columns under a flat roof, full width
    AZ0, AZ1, AY = HZ1, HZ1 + 9.0, 11.5
    ncol = 11
    xs = [-PX + 3.0 + (2 * PX - 6.0) * i / (ncol - 1) for i in range(ncol)]
    for x in xs:
        if abs(x) < 8.5:
            continue
        m.column(x, AZ1 - 0.8, y0, y0 + 7.4, 0.42)
    # arch spandrel beam across the front, openings between columns
    arches = []
    for i in range(ncol - 1):
        cx = (xs[i] + xs[i + 1]) / 2
        if abs(cx) < 8.5:
            continue
        arches.append((cx, xs[i + 1] - xs[i] - 1.1, y0, y0 + 7.4, 2.2))
    part = L("tmp")
    arch_wall(part, -PX + 2.2, -9.0, y0, AY + 1.2, 0.0, [a for a in arches if a[0] < 0], "marble", MARBLE, 1.0, None)
    arch_wall(part, 9.0, PX - 2.2, y0, AY + 1.2, 0.0, [a for a in arches if a[0] > 0], "marble", MARBLE, 1.0, None)
    for (xa, xb) in ((-PX + 2.2, -9.0), (9.0, PX - 2.2)):
        part.quad((xa, AY - 0.6, 0.02), (xb, AY - 0.6, 0.02), (xb, AY + 0.3, 0.02), (xa, AY + 0.3, 0.02), "glazed", TURQ)
        part.box(xa - 0.2, AY + 1.2, -0.2, xb + 0.2, AY + 1.55, 0.4, "marble", MARBLE, skip=("back",))
    m.v += [(x, y, z + AZ1 - 0.3) for (x, y, z) in part.v]
    off = len(m.v) - len(part.v)
    for (idx, mat, uvs, c) in part.f:
        m.f.append(([i + off for i in idx], mat, uvs, c))
    # aivan ceiling (painted wooden coffers seen from below) and roof
    m.box(-PX + 2.2, AY + 1.2, AZ0, PX - 2.2, AY + 1.55, AZ1 - 0.3, "marble", skip=("front", "back"))
    for i in range(int((2 * PX - 4.4) / 2.0)):
        x = -PX + 2.2 + 1.0 + i * 2.0
        m.box(x - 0.9, AY + 1.0, AZ0 + 0.3, x + 0.9, AY + 1.2, AZ1 - 0.6, "wood_boards", (0.75, 0.5, 0.35, 0), skip=("top",))
        m.box(x - 0.6, AY + 0.95, AZ0 + 1.5, x + 0.6, AY + 1.0, AZ1 - 1.8, "glazed", COBALT, skip=("top",))
    # side walls of the aivan
    for sx in (-1, 1):
        x = sx * (PX - 2.2)
        m.box(min(x, x - sx * 1.2), y0, AZ0, max(x, x - sx * 1.2), AY + 1.55, AZ1 - 0.3, "marble")
    # ---- central portal (pishtaq): tall frame, deep pointed niche, tile bands
    PW, PH, PD = 17.0, 24.0, 4.0
    pz = AZ1 + 0.4
    part = L("tmp")
    arch_wall(part, -PW / 2, PW / 2, y0, PH, 0.0, [(0.0, 10.0, y0, y0 + 11.5, 6.5)], "marble", MARBLE, PD, None)
    # tile frame around the niche (band) and a cobalt rectangle frame with white diamonds
    band = 0.9
    for (x0b, y0b, x1b, y1b) in [(-PW / 2 + 0.6, y0 + 0.3, -PW / 2 + 0.6 + band, PH - 0.6), (PW / 2 - 0.6 - band, y0 + 0.3, PW / 2 - 0.6, PH - 0.6),
                                 (-PW / 2 + 0.6, PH - 0.6 - band, PW / 2 - 0.6, PH - 0.6)]:
        part.quad((x0b, y0b, 0.03), (x1b, y0b, 0.03), (x1b, y1b, 0.03), (x0b, y1b, 0.03), "glazed", COBALT)
    for i in range(int((PH - y0) / 1.1)):
        y = y0 + 0.9 + i * 1.1
        for x in (-PW / 2 + 0.6 + band / 2, PW / 2 - 0.6 - band / 2):
            part.poly([(x, y - 0.35, 0.04), (x + 0.3, y, 0.04), (x, y + 0.35, 0.04), (x - 0.3, y, 0.04)], "glazed", WHITE if i % 2 else TURQ)
    for i in range(int((PW - 1.2) / 1.1)):
        x = -PW / 2 + 1.15 + i * 1.1
        part.poly([(x, PH - 0.6 - band / 2 - 0.35, 0.04), (x + 0.3, PH - 0.6 - band / 2, 0.04), (x, PH - 0.6 - band / 2 + 0.35, 0.04), (x - 0.3, PH - 0.6 - band / 2, 0.04)], "glazed", WHITE if i % 2 else TURQ)
    # spandrels above the arch: turquoise with gold rosettes
    for sxp in (-1, 1):                                     # gold rosettes in the spandrels
        rp = kit.reg(sxp * 6.2, y0 + 16.0, 0.9, 8)
        part.poly([(x, y, 0.03) for x, y in rp], "gold")
        rp = kit.reg(sxp * 6.2, y0 + 16.0, 0.5, 8, math.pi / 8)
        part.poly([(x, y, 0.045) for x, y in rp], "glazed", TURQ)
    part.box(-PW / 2 - 0.3, PH, -0.3, PW / 2 + 0.3, PH + 0.5, 0.4, "marble", MARBLE, skip=("back",))
    for i in range(12):                                     # merlons on the portal top
        x = -PW / 2 + (i + 0.5) * PW / 12
        part.box(x - 0.3, PH + 0.5, -0.2, x + 0.3, PH + 1.3, 0.2, "marble")
    # niche back wall: entrance doors (carved wood) and a lattice window above, half dome = stepped rings
    nb_z = -PD
    part.quad((-5.0, y0, nb_z), (5.0, y0, nb_z), (5.0, y0 + 11.5, nb_z), (-5.0, y0 + 11.5, nb_z), "marble", MARBLE)
    part.box(-2.0, y0, nb_z, 2.0, y0 + 5.0, nb_z + 0.15, "wood_boards", (0.55, 0.33, 0.2, 0))
    for (xa, xb) in ((-1.9, -0.05), (0.05, 1.9)):
        for j in range(4):
            yy = y0 + 0.3 + j * 1.15
            part.box(xa + 0.15, yy, nb_z + 0.15, xb - 0.15, yy + 0.95, nb_z + 0.22, "wood_boards", (0.45, 0.27, 0.16, 0))
    part.box(-2.3, y0 + 5.0, nb_z, 2.3, y0 + 5.4, nb_z + 0.3, "marble")
    sub = L("tmp2")
    arch_wall(sub, -4.0, 4.0, y0 + 6.0, y0 + 11.0, 0.0, [(0.0, 3.6, y0 + 6.6, y0 + 9.4, 1.5)], "glazed", TURQ, 0.4, GLASS_HALL, True)
    part.v += [(x, y, z + nb_z + 0.01) for (x, y, z) in sub.v]
    o2 = len(part.v) - len(sub.v)
    for (idx, mat, uvs, c) in sub.f:
        part.f.append(([i + o2 for i in idx], mat, uvs, c))
    # muqarnas-like half vault: concentric receding arch rings closing the niche top
    for k in range(5):
        t = k / 5
        w = 10.0 * (1 - t * 0.85)
        ys = y0 + 11.5
        cur = arch_curve(0.0, w, ys, 6.5 * (1 - t * 0.7))
        zk = -PD * (0.15 + 0.85 * t)
        zk2 = -PD * (0.15 + 0.85 * (k + 1) / 5)
        colk = COBALT if k % 2 == 0 else TURQ
        for j in range(len(cur) - 1):
            (xa, ya), (xb, yb2) = cur[j], cur[j + 1]
            # step face (vertical, facing out) down to the next ring height
            part.quad((xa * 0.88, ya - 0.35, zk), (xb * 0.88, yb2 - 0.35, zk), (xb, yb2, zk), (xa, ya, zk), "glazed", colk)
            part.quad((xa * 0.88, ya - 0.35, zk2), (xb * 0.88, yb2 - 0.35, zk2), (xb * 0.88, yb2 - 0.35, zk), (xa * 0.88, ya - 0.35, zk), "glazed", WHITE)
    m.v += [(x, y, z + pz) for (x, y, z) in part.v]
    off = len(m.v) - len(part.v)
    for (idx, mat, uvs, c) in part.f:
        m.f.append(([i + off for i in idx], mat, uvs, c))
    # portal side returns
    for sx in (-1, 1):
        x = sx * PW / 2
        q = [(x, y0, pz - PD - 0.5), (x, y0, pz), (x, PH, pz), (x, PH, pz - PD - 0.5)]   # faces -x
        m.quad(*(q[::-1] if sx > 0 else q), "marble")
    m.hpoly([(-PW / 2, pz), (PW / 2, pz), (PW / 2, pz - PD - 0.5), (-PW / 2, pz - PD - 0.5)], PH + 0.01, "marble")
    # ---- minarets at the front corners
    for sx in (-1, 1):
        minaret(m, sx * (PX - 2.6), PZ1 - 2.6, 38.0, 1.9)
    # ---- collision (walkable platform and aivan, solid hall, portal piers, minarets)
    m.col += [(-PX, 0.0, PZ0, PX, 1.2, PZ1), (-HX, 1.2, HZ0, HX, HY + 1.0, HZ1),
              (-PW / 2, 1.2, pz - PD - 0.5, -5.0, PH, pz), (5.0, 1.2, pz - PD - 0.5, PW / 2, PH, pz),
              (-PW / 2, y0 + 11.5, pz - PD - 0.5, PW / 2, PH, pz)]
    for sx in (-1, 1):
        x = sx * (PX - 2.6)
        m.col.append((x - 2.6, 1.2, PZ1 - 5.2, x + 2.6, 38.0, PZ1))
        m.col.append((min(sx * (PX - 2.2), sx * (PX - 3.4)), 1.2, AZ0, max(sx * (PX - 2.2), sx * (PX - 3.4)), AY + 1.55, AZ1 - 0.3))
    for x in xs:
        if abs(x) >= 8.5:
            m.col.append((x - 0.5, 1.2, AZ1 - 1.3, x + 0.5, y0 + 7.4, AZ1 - 0.3))
    # ---- white forecourt (the real mosque stands on a wide marble square by the Ankhor)
    pl = plaza("plaza", -52.0, -46.0, 52.0, 50.0, "marble", (0.9, 0.9, 0.88, 0), cut=(-PX, PZ0, PX, PZ1))
    # ---- recentre: footprint centre at origin (platform spans z -34..30)
    zc = (PZ0 + PZ1) / 2
    for mm in (m, pl):
        mm.v = [(x, y, z - zc) for (x, y, z) in mm.v]
    m.col = [(a, b, c - zc, d, e, f - zc) for (a, b, c, d, e, f) in m.col]
    return [m, pl]


def place(m, part, A, B):
    """Append a facade part built in local (x along, y up, +z out) onto the segment A->B (plan x, z),
    whose outward side is to the right of A->B seen from above (+z of the part)."""
    ax = (B[0] - A[0], B[1] - A[1])
    L_ = math.hypot(*ax)
    ux, uz = ax[0] / L_, ax[1] / L_
    nx, nz = -uz, ux          # outward normal: part +z
    mx, mz = (A[0] + B[0]) / 2, (A[1] + B[1]) / 2
    off = len(m.v)
    for (x, y, z) in part.v:
        m.v.append((mx + ux * x + nx * z, y, mz + uz * x + nz * z))
    for fi, (idx, mat, uvs, c) in enumerate(part.f):
        if fi in part.smooth:
            m.smooth.add(len(m.f))
        m.f.append(([i + off for i in idx], mat, uvs, c))




# ------------------------------------------------------------------ shared Central Asian parts

def add_part(m, part, dx=0.0, dy=0.0, dz=0.0):
    off = len(m.v)
    m.v += [(x + dx, y + dy, z + dz) for (x, y, z) in part.v]
    for fi, (idx, mat, uvs, c) in enumerate(part.f):
        if fi in part.smooth:
            m.smooth.add(len(m.f))
        m.f.append(([i + off for i in idx], mat, uvs, c))


def tile_diamonds(part, x0, y0, x1, y1, z, cols, size=0.32, step=1.1, vertical=True):
    """Row of glazed diamonds along a band (girih-like border)."""
    if vertical:
        n = max(1, int((y1 - y0) / step))
        for i in range(n):
            x, y = (x0 + x1) / 2, y0 + (i + 0.5) * (y1 - y0) / n
            part.poly([(x, y - size, z), (x + size * 0.85, y, z), (x, y + size, z), (x - size * 0.85, y, z)], "glazed", cols[i % len(cols)])
    else:
        n = max(1, int((x1 - x0) / step))
        for i in range(n):
            x, y = x0 + (i + 0.5) * (x1 - x0) / n, (y0 + y1) / 2
            part.poly([(x, y - size, z), (x + size * 0.85, y, z), (x, y + size, z), (x - size * 0.85, y, z)], "glazed", cols[i % len(cols)])


def pishtaq(PW, PH, PD, y0, nw, nh, ah, mat, col, frame=COBALT, frame2=TURQ, door=True, merlons=True, back_mat=None, band=None, vault=None, big_door=False, niche_k=1.0, tymp=None):
    """Portal (pishtaq) in local space, front face at z = 0: tall rectangular frame with a deep pointed
    niche, glazed border bands with diamonds, stepped half-vault (muqarnas-like) and a door + window
    at the niche back. Returns an L part."""
    part = L("pishtaq")
    if DEEP:
        PD = max(PD, PD * 1.35)
    arch_wall(part, -PW / 2, PW / 2, y0, PH, 0.0, [(0.0, nw, y0, y0 + nh, ah)], mat, col, PD, None, back=False)
    band = min(1.0, PW * 0.055) if band is None else band
    for (x0b, y0b, x1b, y1b) in [(-PW / 2 + 0.5, y0 + 0.3, -PW / 2 + 0.5 + band, PH - 0.5), (PW / 2 - 0.5 - band, y0 + 0.3, PW / 2 - 0.5, PH - 0.5),
                                 (-PW / 2 + 0.5, PH - 0.5 - band, PW / 2 - 0.5, PH - 0.5)]:
        part.quad((x0b, y0b, 0.03), (x1b, y0b, 0.03), (x1b, y1b, 0.03), (x0b, y1b, 0.03), "glazed", frame)
    tile_diamonds(part, -PW / 2 + 0.5, y0 + 0.5, -PW / 2 + 0.5 + band, PH - 0.6 - band, 0.04, [WHITE, frame2], band * 0.36, band * 1.25)
    tile_diamonds(part, PW / 2 - 0.5 - band, y0 + 0.5, PW / 2 - 0.5, PH - 0.6 - band, 0.04, [WHITE, frame2], band * 0.36, band * 1.25)
    tile_diamonds(part, -PW / 2 + 0.6 + band, PH - 0.5 - band, PW / 2 - 0.6 - band, PH - 0.5, 0.04, [WHITE, frame2], band * 0.36, band * 1.25, vertical=False)
    # arch outline band and spandrel rosettes
    cur = arch_curve(0.0, nw + 0.9, y0 + nh, ah + 0.5)
    cin = arch_curve(0.0, nw, y0 + nh, ah)
    for k in range(len(cur) - 1):
        part.quad((cin[k][0], cin[k][1], 0.03), (cin[k + 1][0], cin[k + 1][1], 0.03), (cur[k + 1][0], cur[k + 1][1], 0.03), (cur[k][0], cur[k][1], 0.03), "glazed", koshin(frame2))
    for sx in (-1, 1):
        rx, ry = sx * (nw / 2 + (PW / 2 - 0.5 - band - nw / 2) * 0.5), y0 + nh + ah * 0.55
        rr = min(0.9, (PW / 2 - band - nw / 2) * 0.4)
        part.poly([(x, y, 0.03) for x, y in kit.reg(rx, ry, rr, 8)], "glazed", frame)
        part.poly([(x, y, 0.045) for x, y in kit.reg(rx, ry, rr * 0.55, 8, math.pi / 8)], "glazed", WHITE)
    if DEEP:   # outer frame stands 0.35 m proud of the portal face (pilaster-like jambs and head band)
        for (fx0, fx1) in ((-PW / 2, -PW / 2 + 0.5), (PW / 2 - 0.5, PW / 2)):
            part.box(fx0, y0, 0.0, fx1, PH, 0.35, mat, col, skip=("back",))
        part.box(-PW / 2 + 0.5, PH - 0.5, 0.0, PW / 2 - 0.5, PH, 0.35, mat, col, skip=("back", "left", "right"))
    co = 0.65 if DEEP else 0.35
    part.box(-PW / 2 - 0.25, PH, -0.3, PW / 2 + 0.25, PH + 0.45, co, mat, col, skip=("back",))
    if merlons:
        k = max(4, int(PW / 1.4))
        for i in range(k):
            x = -PW / 2 + (i + 0.5) * PW / k
            part.box(x - 0.28, PH + 0.45, -0.2, x + 0.28, PH + 1.15, 0.2, mat, col)
    # niche back wall
    bz = -PD
    ncol = (col[0] * niche_k, col[1] * niche_k, col[2] * niche_k, col[3])   # niche_k < 1: baked shade deep in the niche
    part.quad((-nw / 2, y0, bz), (nw / 2, y0, bz), (nw / 2, y0 + nh, bz), (-nw / 2, y0 + nh, bz), back_mat or mat, ncol)
    # tympanum: closes the pointed arch above the niche back (seen through the stepped vault)
    ct = arch_curve(0.0, nw, y0 + nh, ah)
    cb = (0.0, y0 + nh)
    for j in range(len(ct) - 1):
        a, b = ct[j], ct[j + 1]
        tri = [cb, a, b]
        if (a[0] - cb[0]) * (b[1] - cb[1]) - (a[1] - cb[1]) * (b[0] - cb[0]) < 0:
            tri = [cb, b, a]
        part.poly([(x, y, bz + 0.005) for x, y in tri], "glazed", koshin(tymp or frame2))
    if door:
        dw, dh = (nw * 0.46, nh * 0.56) if big_door else (min(3.6, nw * 0.4), min(4.6, nh * 0.42))
        part.box(-dw / 2, y0, bz, dw / 2, y0 + dh, bz + 0.15, "wood_boards", (0.55, 0.33, 0.2, 0))
        for (xa, xb) in ((-dw / 2 + 0.1, -0.04), (0.04, dw / 2 - 0.1)):
            nrow = 4
            for j in range(nrow):
                yy = y0 + 0.25 + j * (dh - 0.4) / nrow
                part.box(xa + 0.12, yy, bz + 0.15, xb - 0.12, yy + (dh - 0.4) / nrow - 0.18, bz + 0.22, "wood_boards", (0.45, 0.27, 0.16, 0))
        part.box(-dw / 2 - 0.3, y0 + dh, bz, dw / 2 + 0.3, y0 + dh + 0.35, bz + 0.3, mat, col)
        sub = L("tmp2")
        ww = min(3.4, nw * 0.36)
        arch_wall(sub, -ww / 2 - 0.4, ww / 2 + 0.4, y0 + dh + 0.8, y0 + nh - 0.2, 0.0,
                  [(0.0, ww, y0 + dh + 1.2, y0 + nh - 1.6 - ww * 0.3, ww * 0.42)], "glazed", frame2, 0.35, GLASS_HALL, True)
        add_part(part, sub, dz=bz + 0.01)
    # stepped half vault closing the niche top
    n = 5
    for k in range(n):
        t, t2 = k / n, (k + 1) / n
        w = nw * (1 - t * 0.85)
        c1 = arch_curve(0.0, w, y0 + nh, ah * (1 - t * 0.7))
        zk, zk2 = -PD * (0.12 + 0.88 * t), -PD * (0.12 + 0.88 * t2)
        colk = (vault or (frame, frame2))[k % 2]
        for j in range(len(c1) - 1):
            (xa, ya), (xb, yb2) = c1[j], c1[j + 1]
            part.quad((xa * 0.88, ya - 0.35, zk), (xb * 0.88, yb2 - 0.35, zk), (xb, yb2, zk), (xa, ya, zk), "glazed", colk)
            part.quad((xa * 0.88, ya - 0.35, zk2), (xb * 0.88, yb2 - 0.35, zk2), (xb * 0.88, yb2 - 0.35, zk), (xa * 0.88, ya - 0.35, zk), "glazed", WHITE)
    # portal returns (side faces) and top
    q = [(-PW / 2, y0, -PD - 0.5), (-PW / 2, y0, 0.0), (-PW / 2, PH, 0.0), (-PW / 2, PH, -PD - 0.5)]
    part.quad(*q, mat, col)
    q = [(PW / 2, y0, -PD - 0.5), (PW / 2, y0, 0.0), (PW / 2, PH, 0.0), (PW / 2, PH, -PD - 0.5)]
    part.quad(*q[::-1], mat, col)
    part.hpoly([(-PW / 2, 0.0), (PW / 2, 0.0), (PW / 2, -PD - 0.5), (-PW / 2, -PD - 0.5)], PH + 0.01, mat, col)
    zb = -PD - 0.5     # back face (seen from the roof and from behind)
    part.quad((PW / 2, y0, zb), (-PW / 2, y0, zb), (-PW / 2, PH, zb), (PW / 2, PH, zb), mat, col)
    return part


def plaza(name, x0, z0, x1, z1, mat, base, cut=None, y=0.05, inner=0.0):
    """inner > 0: also a grid of lamps that far apart across the open paving (big squares are dark at night
    with edge lamps only). Paved forecourt as its own mesh (kept out of the model's fit/scale): 4 m stone slabs in two
    close tones, a darker 1.6 m border band and a low kerb. cut = (x0, z0, x1, z1) left open
    (the building platform)."""
    p = L(name)
    T = 4.0
    tones = [tuple(c * k for c in base[:3]) + (0,) for k in (1.0, 0.92, 0.97)]
    edge = tuple(c * 0.72 for c in base[:3]) + (0,)
    nx, nz = int((x1 - x0) // T), int((z1 - z0) // T)
    for i in range(nx):
        for j in range(nz):
            a, b = x0 + i * T, z0 + j * T
            c, d = a + T, b + T
            if cut and a >= cut[0] - 0.01 and c <= cut[2] + 0.01 and b >= cut[1] - 0.01 and d <= cut[3] + 0.01:
                continue
            border = i == 0 or j == 0 or i == nx - 1 or j == nz - 1
            col = edge if border else tones[(i * 7 + j * 3 + (i // 3) * (j // 2)) % 3]
            p.hpoly([(a, b), (c, b), (c, d), (a, d)], y, mat, col)
    X1, Z1 = x0 + nx * T, z0 + nz * T
    # lawn beds in the corners (kerbed, slightly raised), benches and lamps along the edges
    bw, bd = min(16.0, (X1 - x0) * 0.22), min(12.0, (Z1 - z0) * 0.22)
    for (a, b) in [(x0 + 3.0, z0 + 3.0), (X1 - 3.0 - bw, z0 + 3.0), (x0 + 3.0, Z1 - 3.0 - bd), (X1 - 3.0 - bw, Z1 - 3.0 - bd)]:
        if cut and not (a + bw < cut[0] or a > cut[2] or b + bd < cut[1] or b > cut[3]):
            continue
        p.prism(rect2(a - 0.25, b - 0.25, a + bw + 0.25, b + bd + 0.25), 0.0, y + 0.22, "limestone", edge)
        p.hpoly(rect2(a, b, a + bw, b + bd), y + 0.24, "plaster", srgb(78, 128, 58))
        for k in range(3):        # low clipped shrubs inside the bed
            cx, cz = a + bw * (k + 0.5) / 3, b + bd * 0.5
            p.prism(oct_(cx, cz, 0.9, 8), y + 0.24, y + 1.0, "plaster", srgb(60, 104, 44))
    for xx in [x0 + 6.0 + i * 12.0 for i in range(int((X1 - x0 - 6.0) // 12.0))]:
        for zz in (z0 + 1.6, Z1 - 1.6):
            if cut and cut[0] - 1 <= xx <= cut[2] + 1 and cut[1] - 1 <= zz <= cut[3] + 1:
                continue
            p.column(xx, zz, y, y + 5.5, 0.09, "door_steel", srgb(40, 44, 48), seg=6, base=False)
            p.box(xx - 0.35, y + 5.5, zz - 0.35, xx + 0.35, y + 5.8, zz + 0.35, "door_steel", srgb(40, 44, 48))
            v0 = len(p.v)
            p.box(xx - 0.28, y + 5.38, zz - 0.28, xx + 0.28, y + 5.5, zz + 0.28, "plastic_white", srgb(255, 240, 210))
            p.lamps.append((v0, len(p.v)))
            bx = xx + 6.0
            if bx < X1 - 2.0:
                p.box(bx - 1.0, y + 0.42, zz - 0.25, bx + 1.0, y + 0.5, zz + 0.25, "wood_boards", srgb(150, 96, 56))
                bz0 = zz - 0.25 if zz < (z0 + Z1) / 2 else zz + 0.2      # backrest on the outer side
                p.box(bx - 1.0, y + 0.5, bz0, bx + 1.0, y + 0.95, bz0 + 0.05, "wood_boards", srgb(150, 96, 56))
                for ex in (bx - 0.85, bx + 0.85):
                    p.box(ex - 0.05, y, zz - 0.22, ex + 0.05, y + 0.42, zz + 0.22, "door_steel", srgb(40, 44, 48))
    if inner > 0:
        xs = [x0 + inner / 2 + i * inner for i in range(int((X1 - x0) // inner))]
        zs = [z0 + inner / 2 + j * inner for j in range(int((Z1 - z0) // inner))]
        for xx in xs:
            for zz in zs:
                if abs(xx) < 5.0 or (cut and cut[0] - 4 <= xx <= cut[2] + 4 and cut[1] - 4 <= zz <= cut[3] + 4):
                    continue      # keep the walk to the door and the platform clear
                p.column(xx, zz, y, y + 5.5, 0.09, "door_steel", srgb(40, 44, 48), seg=6, base=False)
                p.box(xx - 0.35, y + 5.5, zz - 0.35, xx + 0.35, y + 5.8, zz + 0.35, "door_steel", srgb(40, 44, 48))
                v0 = len(p.v)
                p.box(xx - 0.28, y + 5.38, zz - 0.28, xx + 0.28, y + 5.5, zz + 0.28, "plastic_white", srgb(255, 240, 210))
                p.lamps.append((v0, len(p.v)))
    for (a, b, c, d) in [(x0 - 0.3, z0 - 0.3, X1 + 0.3, z0), (x0 - 0.3, Z1, X1 + 0.3, Z1 + 0.3), (x0 - 0.3, z0, x0, Z1), (X1, z0, X1 + 0.3, Z1)]:
        p.prism(rect2(a, b, c, d), 0.0, y + 0.12, mat, edge)
    return p


def garden(name, x0, z0, x1, z1, y=0.05, seed=1):
    """Mosque garden (real Hast Imam grounds: paved walks between kerbed lawns under rows of plane trees
    and dark junipers, benches along the walks). A central walk on x = 0, one cross walk, a border walk;
    trees go to p.trees (drawn by the game's tree kit), not into the mesh."""
    import random
    rnd = random.Random(seed)
    p = L(name)
    PAVE, PAVE2, KERB = srgb(206, 202, 194), srgb(192, 188, 180), srgb(160, 156, 148)
    LAWN = [srgb(84, 122, 56), srgb(92, 128, 60), srgb(78, 116, 54)]
    zc = (z0 + z1) / 2
    walks = [rect2(x0, z0, x1, z1)]
    p.hpoly(rect2(x0, z0, x1, z1), y, "marble", PAVE)
    for i in range(int((z1 - z0) // 4)):        # slab rows along the walks (two close tones)
        zz = z0 + i * 4.0
        p.hpoly(rect2(-2.0, zz + 0.1, 2.0, zz + 2.0), y + 0.004, "marble", PAVE2)
    quads = [(x0 + 3.0, z0 + 3.0, -3.0, zc - 2.5), (3.0, z0 + 3.0, x1 - 3.0, zc - 2.5),
             (x0 + 3.0, zc + 2.5, -3.0, z1 - 3.0), (3.0, zc + 2.5, x1 - 3.0, z1 - 3.0)]
    for qi, (a, b, c, d) in enumerate(quads):
        p.prism(rect2(a - 0.2, b - 0.2, c + 0.2, d + 0.2), 0.0, y + 0.16, "marble", KERB)
        p.hpoly(rect2(a, b, c, d), y + 0.18, "plaster", LAWN[qi % 3])
        # trees: a row of plane trees along the central walk, junipers and mulberries inside
        xin = c - 1.6 if a < 0 else a + 1.6
        zz = b + 2.5
        while zz < d - 1.5:
            p.trees.append((xin + rnd.uniform(-0.3, 0.3), zz, 0))
            zz += rnd.uniform(7.0, 8.5)
        for k in range(int((c - a) * (d - b) / 95.0)):
            tx, tz = rnd.uniform(a + 2.0, c - 2.0), rnd.uniform(b + 2.0, d - 2.0)
            if abs(tx - xin) < 3.5:
                continue
            p.trees.append((tx, tz, rnd.choice((4, 4, 1, 6, 5))))
        for k in range(3):        # clipped shrub clumps
            cx, cz = rnd.uniform(a + 1.5, c - 1.5), rnd.uniform(b + 1.0, d - 1.0)
            p.prism(oct_(cx, cz, rnd.uniform(0.6, 1.0), 8), y + 0.18, y + rnd.uniform(0.7, 1.1), "plaster", srgb(58, 100, 44))
    # benches facing the central walk
    for zb in [z0 + 6.0 + i * 9.0 for i in range(int((z1 - z0 - 8.0) // 9.0))]:
        if abs(zb - zc) < 4.0:
            continue
        for sx in (-1, 1):
            bx = sx * 2.55
            p.box(bx - 0.25, y + 0.42, zb - 1.0, bx + 0.25, y + 0.5, zb + 1.0, "wood_boards", srgb(150, 96, 56))
            b0 = bx + 0.2 if sx > 0 else bx - 0.25
            p.box(b0, y + 0.5, zb - 1.0, b0 + 0.05, y + 0.95, zb + 1.0, "wood_boards", srgb(150, 96, 56))
            for ez in (zb - 0.85, zb + 0.85):
                p.box(bx - 0.22, y, ez - 0.05, bx + 0.22, y + 0.42, ez + 0.05, "door_steel", srgb(40, 44, 48))
    for (lx, lz) in [(sx * 2.6, z0 + 10.5 + i * 18.0) for sx in (-1, 1) for i in range(int((z1 - z0 - 10.0) // 18.0) + 1)]:
        p.column(lx, lz, y, y + 4.2, 0.07, "door_steel", srgb(40, 44, 48), seg=6, base=False)
        v0 = len(p.v)
        p.box(lx - 0.22, y + 4.2, lz - 0.22, lx + 0.22, y + 4.6, lz + 0.22, "plastic_white", srgb(255, 240, 210))
        p.lamps.append((v0, len(p.v)))
    return p


def guldasta(m, cx, cz, H, r, mat="brick", col=WHITE, dome_col=TURQ):
    """Corner tower of a madrasa: round brick shaft with glazed bands, small arcaded lantern and dome."""
    seg = 16
    m.lathe(cx, cz, [(r * 1.05, 0.0), (r, H - 2.6)], seg, mat, col)
    for yb in (H * 0.35, H * 0.62):
        m.lathe(cx, cz, [(r * 1.02, yb), (r * 1.02, yb + 0.7)], seg, "glazed", dome_col)
    m.lathe(cx, cz, [(r, H - 2.6), (r * 1.12, H - 2.3), (r * 1.12, H - 2.1)], seg, mat, col)
    rl = r * 0.8
    m.lathe(cx, cz, [(rl * 0.6, H - 2.1), (rl * 0.6, H - 0.2)], 8, "rubber")
    for i in range(6):
        a = 2 * math.pi * i / 6
        m.column(cx + rl * math.cos(a), cz + rl * math.sin(a), H - 2.1, H - 0.5, 0.12, mat, col, seg=6, base=False)
    m.lathe(cx, cz, [(rl * 1.15, H - 0.5), (rl * 1.15, H)], seg, mat, col)
    m.hpoly([(cx + rl * 1.15 * math.cos(2 * math.pi * i / seg), cz + rl * 1.15 * math.sin(2 * math.pi * i / seg)) for i in range(seg)], H, mat, col)
    m.lathe(cx, cz, [(rl, 0), (rl * 1.02, rl * 0.4), (rl * 0.8, rl * 0.85), (rl * 0.4, rl * 1.15), (0.0, rl * 1.3)], seg, "glazed", dome_col, y0=H)


def ribbed_dome(m, cx, cz, y, R, col, ribs=24, mat="glazed", h=1.25, bulb=1.04):
    """Ribbed dome (Timurid style): lathe with ribs as slight radial bulges."""
    prof = [(R, 0), (R * bulb, R * 0.25), (R * bulb * 0.99, R * 0.5), (R * 0.9, R * 0.75), (R * 0.72, R * 0.97), (R * 0.48, R * 1.13), (R * 0.22, R * 1.22), (0.0, R * h)]
    seg = ribs * 2
    # soffit at the dome foot: the bulb overhangs the drum, so seen from below its open bottom showed sky
    m.hpoly([(cx + R * bulb * 1.03 * math.cos(2 * math.pi * i / seg), cz + R * bulb * 1.03 * math.sin(2 * math.pi * i / seg)) for i in range(seg)], y + 0.01, mat, col, up=False)
    rings = []
    for (r, hh) in prof:
        ring = []
        for i in range(seg):
            a = 2 * math.pi * i / seg
            rr = r * (1.0 + (0.03 if i % 2 == 0 else -0.01))
            ring.append((cx + rr * math.cos(a), y + hh, cz + rr * math.sin(a)))
        rings.append(ring)
    for k in range(len(rings) - 1):
        A, B = rings[k], rings[k + 1]
        for i in range(seg):
            j = (i + 1) % seg
            if prof[k + 1][0] < 1e-4:
                m.spoly([A[j], A[i], B[i]], mat, col)
            else:
                m.spoly([A[j], A[i], B[i], B[j]], mat, col)


# ------------------------------------------------------------------ Ko'kaldosh madrasasi (1569-1570)

def build_kokaldosh():
    """Ko'kaldosh madrasa (c. 1570), from real photos: buff yellow brick; a 20 m pishtaq with a deep pointed niche,
    a blue-and-turquoise mosaic tympanum and tiled frame panels; on each side of it two tiers of three big arched
    loggias (hujra fronts) with wooden balcony rails above and blue tile spandrels; two tall tapering corner towers
    (guldasta) clad in a brick-and-tile girih lattice with an arcaded lantern and a pale dome; plain long side walls
    with high windows; an inner courtyard ringed by two tiers of hujra arcades with a small garden."""
    m = L("kokaldosh")
    BX, BZ = 31.0, 35.0          # half sizes
    H = 12.5                     # main walls
    y0 = 0.5
    WOOD = srgb(120, 78, 46)
    KTURQ = srgb(120, 205, 222)         # lighter than TURQ: in game AgX + shade made the portal frame read navy
    m.prism(rect2(-BX - 0.6, -BZ - 0.6, BX + 0.6, BZ + 0.6), 0.0, y0, "steps", (0.75, 0.7, 0.62, 0))
    PW = 18.0

    def loggia_tiers(part, xa, xb, centres, depth=2.0, rails=True):
        """Two tiers of big arched bays between xa..xb at the given centres (local x), front at z = 0."""
        if DEEP:
            depth += 0.3
        bw = 4.2
        low = [(cx, bw, y0 + 0.4, y0 + 3.6, 1.7) for cx in centres]
        up = [(cx, bw, y0 + 6.4, y0 + 9.0, 1.6) for cx in centres]
        arch_wall(part, xa, xb, y0, y0 + 6.0, 0.0, low, "brick", WHITE, depth, None, back="door")
        arch_wall(part, xa, xb, y0 + 6.0, H - 1.3, 0.0, up, "brick", WHITE, depth, None, back="door")
        for (cx, w, yb, ys, ah) in low + up:
            # blue tile spandrel panel over the arch and a thin glazed outline
            top = (y0 + 6.0 if yb < y0 + 6.0 else H - 1.3) - 0.25
            part.quad((cx - w / 2 - 0.3, ys + ah + 0.15, 0.03), (cx + w / 2 + 0.3, ys + ah + 0.15, 0.03), (cx + w / 2 + 0.3, top, 0.03), (cx - w / 2 - 0.3, top, 0.03), "glazed", COBALT)
            tile_diamonds(part, cx - w / 2, ys + ah + 0.15, cx + w / 2, top, 0.05, [TURQ, WHITE], 0.16, 0.55, vertical=False)
            cur = arch_curve(cx, w + 0.5, ys, ah + 0.3)
            cin = arch_curve(cx, w, ys, ah)
            for k in range(len(cur) - 1):
                part.quad((cin[k][0], cin[k][1], 0.03), (cin[k + 1][0], cin[k + 1][1], 0.03), (cur[k + 1][0], cur[k + 1][1], 0.03), (cur[k][0], cur[k][1], 0.03), "glazed", TURQ)
            if rails and yb > y0 + 6.0:       # wooden balcony rail across the upper loggia
                part.box(cx - w / 2, yb + 0.95, -0.35, cx + w / 2, yb + 1.05, -0.25, "wood_boards", WOOD)
                n = int(w / 0.22)
                for i in range(1, n):
                    x = cx - w / 2 + i * w / n
                    part.box(x - 0.025, yb, -0.33, x + 0.025, yb + 0.95, -0.27, "wood_boards", WOOD)
        for cx in centres:       # brick pilasters between the bays
            for sx in (-1, 1):
                x = cx + sx * 2.85
                if xa + 0.3 < x < xb - 0.3:
                    part.box(x - 0.35, y0, -0.05, x + 0.35, H - 1.3, 0.4 if DEEP else 0.3, "brick", WHITE, skip=("back",))

    # outer walls
    sides = [((-BX, BZ), (BX, BZ)), ((BX, BZ), (BX, -BZ)), ((BX, -BZ), (-BX, -BZ)), ((-BX, -BZ), (-BX, BZ))]
    for si, (A, B) in enumerate(sides):
        W = math.dist(A, B)
        part = L("tmp")
        if si == 0:
            for sg in (-1, 1):
                x_in, x_out = sg * (PW / 2 - 0.3), sg * (W / 2)
                span = abs(x_out) - 3.4 - abs(x_in)
                centres = [sg * (abs(x_in) + span * (i + 0.5) / 3) for i in range(3)]
                loggia_tiers(part, min(x_in, x_out), max(x_in, x_out), centres)
        else:
            ar = []
            lim = W / 2 - 3.0
            n = int(W // 6.0)
            for i in range(n):
                cx = -lim + 2 * lim * (i + 0.5) / n
                ar.append((cx, 1.4, y0 + 7.2, y0 + 8.9, 0.8))
            arch_wall(part, -W / 2, W / 2, y0, H - 1.3, 0.0, ar, "brick", WHITE, 0.6, None, back=True)
            for i in range(n + 1):    # shallow brick buttress strips give the long walls their rhythm
                x = -lim + 2 * lim * i / n
                part.box(x - 0.3, y0, -0.05, x + 0.3, H - 1.3, 0.22, "brick", srgb(236, 226, 206), skip=("back",))
        part.quad((-W / 2, H - 1.3, 0.0), (W / 2, H - 1.3, 0.0), (W / 2, H - 0.5, 0.0), (-W / 2, H - 0.5, 0.0), "brick", WHITE)
        tile_diamonds(part, -W / 2 + 0.5, H - 1.3, W / 2 - 0.5, H - 0.5, 0.02, [TURQ, COBALT, WHITE], 0.28, 0.9, vertical=False)
        part.box(-W / 2 - 0.2, H - 0.5, -0.2, W / 2 + 0.2, H, 0.25, "brick", WHITE, skip=("back",))
        place(m, part, A, B)
    # roof ring around the courtyard
    CX, CZ = 17.0, 19.0
    roof = (0.72, 0.66, 0.58, 0)
    m.hpoly([(-BX, BZ), (BX, BZ), (BX, CZ), (-BX, CZ)], H, "steps", roof)
    m.hpoly([(-BX, -CZ), (BX, -CZ), (BX, -BZ), (-BX, -BZ)], H, "steps", roof)
    m.hpoly([(-BX, CZ), (-CX, CZ), (-CX, -CZ), (-BX, -CZ)], H, "steps", roof)
    m.hpoly([(CX, CZ), (BX, CZ), (BX, -CZ), (CX, -CZ)], H, "steps", roof)
    # courtyard: two tiers of hujra arcades with balconies, a small ayvan portal in the middle of each side
    inner = [((CX, CZ), (-CX, CZ)), ((-CX, CZ), (-CX, -CZ)), ((-CX, -CZ), (CX, -CZ)), ((CX, -CZ), (CX, CZ))]
    for (A, B) in inner:
        W = math.dist(A, B)
        part = L("tmp")
        n = int(W // 4.2)
        centres = [-W / 2 + W * (i + 0.5) / n for i in range(n)]
        centres = [c for c in centres if abs(c) > 3.6]
        loggia_tiers(part, -W / 2, W / 2, centres, 1.6)
        place(m, part, A, B)
        mid = ((A[0] + B[0]) / 2, (A[1] + B[1]) / 2)
        pp = pishtaq(6.6, H + 2.5, 2.4, y0, 4.6, 6.6, 2.6, "brick", WHITE, merlons=False)
        place(m, pp, (mid[0] + (B[0] - A[0]) / W * -3.3, mid[1] + (B[1] - A[1]) / W * -3.3), (mid[0] + (B[0] - A[0]) / W * 3.3, mid[1] + (B[1] - A[1]) / W * 3.3))
    # courtyard: brick paving cross paths, four garden beds with clipped shrubs, a small hovuz
    m.hpoly([(-CX, CZ), (CX, CZ), (CX, -CZ), (-CX, -CZ)], y0 + 0.02, "steps", (0.82, 0.74, 0.62, 0))
    for sx in (-1, 1):
        for sz in (-1, 1):
            x0, x1 = sorted((sx * 3.2, sx * (CX - 3.0)))
            z0, z1 = sorted((sz * 3.2, sz * (CZ - 3.0)))
            m.prism(rect2(x0, z0, x1, z1), y0, y0 + 0.18, "limestone", srgb(196, 184, 160))
            m.hpoly(rect2(x0 + 0.2, z0 + 0.2, x1 - 0.2, z1 - 0.2), y0 + 0.2, "plaster", srgb(96, 120, 60))
            for k in range(4):
                bx = x0 + (x1 - x0) * (k + 0.5) / 4
                m.prism(oct_(bx, (z0 + z1) / 2, 0.6, 8), y0 + 0.2, y0 + 1.0, "plaster", srgb(58, 96, 44))
    m.prism(rect2(-2.4, -2.4, 2.4, 2.4), y0, y0 + 0.45, "marble")
    m.hpoly(rect2(-2.0, -2.0, 2.0, 2.0), y0 + 0.36, "glazed", srgb(40, 110, 130))

    # ---- main portal (pishtaq), frame tile panels and the mosaic tympanum
    PH, PD = 21.0, 3.8
    nw, nh, ah = 10.4, 11.4, 6.4          # photo: the niche arch rises to ~85 % of the portal height
    pp = pishtaq(PW, PH, PD, y0, nw, nh, ah, "brick", WHITE, frame=KTURQ, frame2=COBALT, merlons=False)
    fz = 0.06
    band = min(1.0, PW * 0.055)
    apex = y0 + nh + ah
    SPAN = srgb(130, 205, 220)             # turquoise girih field in the spandrels (photo k1c)
    cur = arch_curve(0.0, nw + 0.9, y0 + nh, ah + 0.5)
    for k in range(len(cur) - 1):
        (xa, ya), (xb, yb) = cur[k], cur[k + 1]
        pp.quad((xa, ya, fz), (xb, yb, fz), (xb, apex + 0.5, fz), (xa, apex + 0.5, fz), "glazed", SPAN if k % 3 else COBALT)
    pp.quad((-nw / 2 - 0.45, apex + 0.5, fz), (nw / 2 + 0.45, apex + 0.5, fz), (nw / 2 + 0.45, apex + 0.8, fz), (-nw / 2 - 0.45, apex + 0.8, fz), "glazed", COBALT)
    for sx in (-1, 1):            # piers: buff brick with stacked blind arch niches and small square tile panels between
        x0p, x1p = sorted((sx * (nw / 2 + 0.9), sx * (PW / 2 - band - 0.7)))
        cx, w = (x0p + x1p) / 2, (x1p - x0p) * 0.78
        for (yb, hh) in ((y0 + 1.2, 3.6), (y0 + 7.6, 3.6), (y0 + 14.0, 3.0)):
            bn = arch_curve(cx, w, yb + hh * 0.62, hh * 0.38)
            pts = [(cx - w / 2, yb)] + [(x, y) for x, y in bn] + [(cx + w / 2, yb)]
            pp.poly([(x, y, fz - 0.04) for x, y in pts][::-1], "brick", srgb(206, 192, 166))
            ob = arch_curve(cx, w + 0.24, yb + hh * 0.62, hh * 0.38 + 0.12)
            for k in range(len(bn) - 1):
                pp.quad((bn[k][0], bn[k][1], fz), (bn[k + 1][0], bn[k + 1][1], fz), (ob[k + 1][0], ob[k + 1][1], fz), (ob[k][0], ob[k][1], fz), "glazed", KTURQ)
        for cy in (y0 + 5.9, y0 + 12.3):
            s_ = 0.7
            pp.quad((cx - s_, cy - s_, fz), (cx + s_, cy - s_, fz), (cx + s_, cy + s_, fz), (cx - s_, cy + s_, fz), "glazed", COBALT)
            pp.poly([(x, y, fz + 0.02) for x, y in kit.reg(cx, cy, s_ * 0.75, 8, math.pi / 8)], "glazed", TURQ)
    # small upper windows inside the niche back
    for sx in (-1.6, 1.6):
        pp.box(sx - 0.5, y0 + nh - 1.2, -PD + 0.05, sx + 0.5, y0 + nh + 0.8, -PD + 0.15, "wood_boards", WOOD)
    add_part(m, pp, dz=BZ + 1.4)

    # ---- front corner towers: tapering shaft in a brick + tile girih lattice, arcaded lantern, pale dome
    def tower(cx, cz, TH, r):
        seg, rings = 24, 18
        ys_ = [y0 + (TH - 4.0 - y0) * j / rings for j in range(rings + 1)]
        rr = lambda y: r * (1.08 - 0.2 * (y - y0) / (TH - y0))
        P3 = lambda r_, y, i: (cx + r_ * math.cos(2 * math.pi * i / seg), y, cz + r_ * math.sin(2 * math.pi * i / seg))
        for j in range(rings):
            for i in range(seg):
                ii = (i + 1) % seg
                d = (i + j) % 8 == 0 or (i - j) % 8 == 0       # diagonal strapwork lines
                c = (i % 8 == 4 and j % 4 == 2)                 # small cross motifs in the cells
                tilef = d or c
                col = TURQ if c else COBALT
                m.spoly([P3(rr(ys_[j]), ys_[j], ii), P3(rr(ys_[j]), ys_[j], i), P3(rr(ys_[j + 1]), ys_[j + 1], i), P3(rr(ys_[j + 1]), ys_[j + 1], ii)],
                        "glazed" if tilef else "brick", col if tilef else WHITE)
        yt = ys_[-1]
        rt = rr(yt)
        m.lathe(cx, cz, [(rt, yt), (rt * 1.14, yt + 0.4), (rt * 1.14, yt + 0.7)], seg, "glazed", COBALT)
        rl = rt * 0.95
        for i in range(8):            # lantern: eight piers with pointed openings
            a = 2 * math.pi * (i + 0.5) / 8
            m.column(cx + rl * math.cos(a), cz + rl * math.sin(a), yt + 0.7, yt + 3.0, 0.18, "brick", WHITE, seg=6, base=False)
        m.lathe(cx, cz, [(rl * 0.55, yt + 0.7), (rl * 0.55, yt + 3.0)], 12, "rubber")
        m.lathe(cx, cz, [(rl * 1.12, yt + 3.0), (rl * 1.12, yt + 3.6)], seg, "glazed", TURQ)
        m.hpoly([(cx + rl * 1.12 * math.cos(2 * math.pi * i / seg), cz + rl * 1.12 * math.sin(2 * math.pi * i / seg)) for i in range(seg)], yt + 3.6, "brick", WHITE)
        m.lathe(cx, cz, [(rl * 1.05, 0), (rl * 1.08, rl * 0.45), (rl * 0.85, rl * 0.95), (rl * 0.45, rl * 1.25), (0.0, rl * 1.38)], seg, "plaster", srgb(238, 236, 228), y0=yt + 3.6)
        finial(m, cx, cz, yt + 3.6 + rl * 1.35, 0.45)

    for sx in (-1, 1):
        tower(sx * (BX + 0.6), BZ + 0.6, 23.0, 2.7)
    for sx in (-1, 1):                # back corners: lower plain guldastas
        guldasta(m, sx * (BX + 0.4), -(BZ + 0.4), 14.5, 1.9)
    m.col += [(-BX, 0, -BZ, BX, H, -CZ), (-BX, 0, CZ, BX, H, BZ), (-BX, 0, -CZ, -CX, H, CZ), (CX, 0, -CZ, BX, H, CZ),
              (-PW / 2, 0, BZ, -4.7, PH, BZ + 1.4), (4.7, 0, BZ, PW / 2, PH, BZ + 1.4)]
    # photo k1c: the madrasa stands on a raised brick terrace (retaining wall ~2.5 m) above the street,
    # with a grass bank and a wide stair up to the portal
    TER = 2.4
    out = L("kokaldosh")
    add_part(out, m, dy=TER)
    TX, TZ0, TZ1 = BX + 3.0, -(BZ + 3.0), BZ + 9.0
    out.box(-TX, 0.0, TZ0, TX, TER, TZ1, "brick", srgb(250, 244, 232))
    out.prism(rect2(-TX, TZ0, TX, TZ1), TER, TER + 0.02, "steps", (0.8, 0.74, 0.62, 0))
    for (x0, z0, x1, z1) in [(-TX, TZ1 - 0.4, -7.0, TZ1), (7.0, TZ1 - 0.4, TX, TZ1), (-TX, TZ0, -TX + 0.4, TZ1), (TX - 0.4, TZ0, TX, TZ1)]:
        out.box(x0, TER, z0, x1, TER + 0.9, z1, "brick", srgb(244, 236, 220))          # parapet
        out.box(x0 - 0.05, TER + 0.9, z0 - 0.05, x1 + 0.05, TER + 1.0, z1 + 0.05, "limestone", srgb(214, 204, 184))
    for i in range(int(TX // 4.0)):           # weep holes + buttress strips on the retaining wall
        for sx in (-1, 1):
            x = sx * (8.5 + i * 4.0)
            if x * sx < TX - 1.0:
                out.box(x - 0.3, 0.0, TZ1, x + 0.3, TER, TZ1 + 0.25, "brick", srgb(238, 228, 210))
    NS = 14
    for j in range(NS):                       # stair: 14 steps, 7 m deep, 14 m wide, with brick cheeks
        y = TER * (j + 1) / NS
        z = TZ1 + 7.0 * (NS - 1 - j) / NS
        out.box(-7.0, 0.0, z, 7.0, y, z + 7.0 / NS + 0.02, "steps", (0.78, 0.72, 0.62, 0))
    for sx in (-1, 1):
        out.prism([(sx * 7.0, TZ1), (sx * 7.6, TZ1), (sx * 7.6, TZ1 + 7.0), (sx * 7.0, TZ1 + 7.0)][:: (1 if sx > 0 else -1)], 0.0, 0.5, "brick", srgb(244, 236, 220))
        out.box(min(sx * 7.0, sx * 7.6), 0.5, TZ1, max(sx * 7.0, sx * 7.6), TER + 0.9, TZ1 + 0.6, "brick", srgb(244, 236, 220))
    out.col = [(x0, y0 + TER, z0, x1, y1 + TER, z1) for (x0, y0, z0, x1, y1, z1) in m.col] + [(-TX, 0.0, TZ0, TX, TER, TZ1)]
    for j in range(0, NS, 2):
        y = TER * (j + 1) / NS
        z = TZ1 + 7.0 * (NS - 1 - j) / NS
        out.col.append((-7.0, 0.0, z, 7.0, y, z + 7.0 / NS * 2))
    pl = plaza("plaza", -36.0, TZ1 + 7.2, 36.0, TZ1 + 14.0, "steps", (0.8, 0.74, 0.62, 0))   # brick-tiled square towards Chorsu
    return [out, pl]


# ------------------------------------------------------------------ Hazrati Imom jome masjidi (2007)

def wood_column(m, cx, cz, y0, y1, r=0.28, wd=(0.55, 0.36, 0.22, 0), base="marble"):
    """Carved wooden aivan column (Khiva style): stone base, slim shaft, bulb at the foot, muqarnas capital."""
    m.prism(sq(cx, cz, r * 1.7), y0, y0 + 0.45, base)
    m.lathe(cx, cz, [(r * 0.9, y0 + 0.45), (r * 1.35, y0 + 0.75), (r * 1.2, y0 + 1.1), (r * 0.8, y0 + 1.35), (r * 0.85, y1 - 0.9),
                     (r * 1.2, y1 - 0.55), (r * 1.6, y1 - 0.25), (r * 1.9, y1)], 10, "wood_boards", wd)


HI_WOOD = srgb(150, 80, 52)       # dark red-brown carved columns and eaves (real photos)
HI_DOME = srgb(112, 198, 206)     # pale turquoise-green smooth glazed domes
HI_LATT = srgb(178, 200, 214)     # grey-blue girih net of the portal side panels
HI_BASE = srgb(52, 78, 68)        # dark green stone skirting
HI_BLUE = srgb(44, 86, 170)       # cobalt of calligraphy bands and spandrels (COBALT read black in shade)
HI_PANEL = srgb(222, 212, 188)    # pale buff field of the tall side panels (real photo: light lattice; blue read navy in shade)
HI_NET = srgb(108, 146, 186)      # blue-grey girih lines on them


def hi_minaret(m, cx, cz, H):
    """Hazrati Imom minaret (53 m): square brick plinth, round slightly tapering buff-brick shaft with thin
    cobalt tile bands, corbelled ring, arcaded lantern with dark openings, cornice and a small turquoise dome."""
    seg = 20
    m.prism(sq(cx, cz, 3.0), 0.0, 9.0, "brick")
    m.prism(sq(cx, cz, 3.15), 9.0, 9.5, "brick")
    yl = H - 8.6                         # lantern floor
    m.lathe(cx, cz, [(2.45, 9.5), (2.0, yl - 1.6)], seg, "brick")
    for yb in (16.0, 24.0, 32.0, 39.0):
        r = 2.45 - 0.45 * (yb - 9.5) / (yl - 11.1)
        m.lathe(cx, cz, [(r + 0.03, yb), (r + 0.03, yb + 0.55)], seg, "glazed", COBALT)
        m.lathe(cx, cz, [(r + 0.04, yb + 0.55), (r + 0.04, yb + 0.68)], seg, "glazed", TURQ)
    m.lathe(cx, cz, [(2.0, yl - 1.6), (2.3, yl - 1.0), (2.3, yl - 0.7), (2.5, yl - 0.3), (2.5, yl)], seg, "brick")
    m.lathe(cx, cz, [(2.48, yl - 0.25), (2.48, yl - 0.05)], seg, "glazed", COBALT)
    # lantern: 8 brick piers with pointed openings, dark core behind
    m.lathe(cx, cz, [(1.15, yl), (1.15, yl + 4.4)], 8, "rubber")
    rl = 2.15
    for i in range(8):
        a0, a1 = 2 * math.pi * i / 8, 2 * math.pi * (i + 1) / 8
        A = (cx + rl * math.cos(a0), cz + rl * math.sin(a0))
        B = (cx + rl * math.cos(a1), cz + rl * math.sin(a1))
        W = math.dist(A, B)
        part = L("tmp")
        arch_wall(part, -W / 2, W / 2, yl, yl + 4.4, 0.0, [(0.0, W * 0.56, yl + 0.4, yl + 2.6, W * 0.32)], "brick", WHITE, 0.3, None, back=False)
        place(m, part, B, A)
    m.lathe(cx, cz, [(rl, yl + 4.4), (2.45, yl + 4.8), (2.45, yl + 5.3), (2.0, yl + 5.5)], seg, "brick")
    m.lathe(cx, cz, [(2.47, yl + 4.85), (2.47, yl + 5.2)], seg, "glazed", COBALT)
    m.hpoly([(cx + 2.0 * math.cos(2 * math.pi * i / seg), cz + 2.0 * math.sin(2 * math.pi * i / seg)) for i in range(seg)], yl + 5.5, "brick")
    rd, y = 1.55, yl + 5.5
    m.lathe(cx, cz, [(rd, 0), (rd * 1.04, rd * 0.35), (rd * 0.92, rd * 0.78), (rd * 0.58, rd * 1.12), (rd * 0.22, rd * 1.34), (0.0, rd * 1.45)], 16, "glazed", HI_DOME, y0=y)
    finial(m, cx, cz, y + rd * 1.4, 0.7)


def hi_dome(m, cx, cz, y, R):
    """Smooth, slightly pointed glazed dome on a short brick drum with a cobalt tile band."""
    drum(m, cx, cz, y, R * 0.98, 3.2, 16, "brick", WHITE, win=True)
    yb = y + 3.65
    m.lathe(cx, cz, [(R * 1.0, yb - 0.75), (R * 1.0, yb - 0.05)], 32, "glazed", COBALT)
    m.hpoly([(cx + R * 1.04 * math.cos(2 * math.pi * i / 32), cz + R * 1.04 * math.sin(2 * math.pi * i / 32)) for i in range(32)], yb, "brick", WHITE, up=False)
    m.lathe(cx, cz, [(R * 1.04, 0), (R * 1.04, 0.35), (R, 0.38), (R * 1.03, R * 0.3), (R * 0.97, R * 0.62), (R * 0.8, R * 0.9), (R * 0.54, R * 1.12),
                     (R * 0.26, R * 1.27), (0.0, R * 1.33)], 32, "glazed", HI_DOME, y0=yb)
    finial(m, cx, cz, yb + R * 1.3, 1.1)


def koshin(c):
    """Glazed colour flagged for the shader's koshin pattern (8-point stars, white outlines, ochre crosses):
    alpha 0.5 -> UV2.y = 1 in to_bpy_tiled (glTF flips V: the game sees 0, every other face 1)."""
    return (c[0], c[1], c[2], 0.5)


def callig_band(part, x0, y0, x1, y1, z, seed):
    """Cobalt tile band with white thuluth-like strokes (abstract, not real text)."""
    import random
    rnd = random.Random(seed)
    part.quad((x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z), "glazed", HI_BLUE)
    h = y1 - y0
    x = x0 + 0.25
    while x < x1 - 0.4:
        w = rnd.uniform(0.07, 0.12)
        top = y0 + h * rnd.uniform(0.55, 0.88)
        part.quad((x, y0 + h * 0.16, z + 0.01), (x + w, y0 + h * 0.16, z + 0.01), (x + w, top, z + 0.01), (x, top, z + 0.01), "glazed", WHITE)
        if rnd.random() < 0.45:
            l = rnd.uniform(0.3, 0.8)
            yy = y0 + h * rnd.uniform(0.2, 0.45)
            part.quad((x, yy, z + 0.012), (min(x1 - 0.2, x + l), yy, z + 0.012), (min(x1 - 0.2, x + l), yy + w * 0.8, z + 0.012), (x, yy + w * 0.8, z + 0.012), "glazed", WHITE)
        x += rnd.uniform(0.22, 0.5)
    part.quad((x0, y0 - 0.14, z), (x1, y0 - 0.14, z), (x1, y0, z), (x0, y0, z), "glazed", TURQ)
    part.quad((x0, y1, z), (x1, y1, z), (x1, y1 + 0.14, z), (x0, y1 + 0.14, z), "glazed", TURQ)


def girih_panel(part, x0, y0, x1, y1, z, base=COBALT, net=HI_LATT, step=0.62, dk=0.44, kos=True):
    """Tile panel: coloured field with a net of pale diamonds (reads as the girih lattice from the square);
    kos: the field carries the shader's koshin star pattern (off for window grilles)."""
    part.quad((x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z), "glazed", koshin(base) if kos else base)
    nx, ny = max(1, int((x1 - x0) / step)), max(1, int((y1 - y0) / step))
    sx, sy = (x1 - x0) / nx, (y1 - y0) / ny
    for i in range(nx):
        for j in range(ny):
            cx, cy = x0 + (i + 0.5) * sx, y0 + (j + 0.5) * sy
            a, b = sx * dk, sy * dk
            part.poly([(cx, cy - b, z + 0.01), (cx + a, cy, z + 0.01), (cx, cy + b, z + 0.01), (cx - a, cy, z + 0.01)], "glazed", net)
            if (i + j) % 2 == 0:
                part.poly([(cx, cy - b * 0.4, z + 0.02), (cx + a * 0.4, cy, z + 0.02), (cx, cy + b * 0.4, z + 0.02), (cx - a * 0.4, cy, z + 0.02)], "glazed", base)


HI_TIN = srgb(255, 226, 136)   # weathered golden-ochre tin roofs (corrugated atlas is mid grey: colour near 1)


def build_hazrati_imom():
    """Hazrati Imom Friday mosque (2007), from real photos: buff-brick building on a stone platform facing
    Hast Imam square; a 23 m wide pishtaq with a deep pointed niche, a cobalt calligraphy band on top, girih
    spandrels and tall grey-blue lattice side panels; long raised aivans either side on dark red-brown carved
    wooden columns under heavy wooden eaves; two smooth pale turquoise domes on drums over the corner halls at
    the back; two 53 m round buff-brick minarets with thin tile bands and an arcaded lantern at the front corners;
    the back front: a raised central block with tile panels and dome-hall portals at both ends."""
    m = L("hazrati_imom")
    y0 = 1.2
    X0, X1, Z0, Z1 = -38.0, 38.0, -28.0, 23.0
    m.prism(rect2(X0, Z0, X1, Z1), 0.0, y0, "limestone", srgb(226, 214, 192))
    for k in range(4):               # wide steps up to the portal
        m.prism(rect2(-16.0, Z1, 16.0, Z1 + 0.45 * (k + 1)), 0.0, y0 - 0.3 * (k + 1), "limestone", srgb(226, 214, 192))
    HY = 15.5                        # real: aivan eaves reach ~2/3 of the portal height
    HX, HZ0, HZ1 = 31.0, -26.0, 14.5
    BAND = (HY - 1.6, HY - 0.5)

    def side(W, n, z_glass=True, tiles=True):
        part = L("tmp")
        ar = [(-W / 2 + W * (i + 0.5) / n, min(3.2, W / n * 0.55), y0 + 1.4, y0 + 6.0, 1.9) for i in range(n)]
        arch_wall(part, -W / 2, W / 2, y0, BAND[0], 0.0, ar, "brick", WHITE, 0.7, GLASS_HALL if z_glass else None, z_glass, back="door")
        for (cx, w, yb, ys, ah) in ar:
            if tiles:
                girih_panel(part, cx - w / 2 - 0.35, ys + ah + 0.25, cx + w / 2 + 0.35, BAND[0] - 0.35, 0.03, HI_BLUE, HI_LATT, 0.55)
        part.quad((-W / 2, y0, 0.02), (W / 2, y0, 0.02), (W / 2, y0 + 0.9, 0.02), (-W / 2, y0 + 0.9, 0.02), "glazed", HI_BASE)
        callig_band(part, -W / 2 + 0.3, BAND[0] + 0.15, W / 2 - 0.3, BAND[1] - 0.15, 0.02, int(W * 10))
        part.quad((-W / 2, BAND[0], 0.0), (W / 2, BAND[0], 0.0), (W / 2, HY, 0.0), (-W / 2, HY, 0.0), "brick", WHITE)
        part.box(-W / 2 - 0.15, HY, -0.25, W / 2 + 0.15, HY + 0.45, 0.25, "brick", WHITE, skip=("back",))
        return part

    # main hall: sides and back (the front is behind the aivans)
    for (A, B, n) in [((HX, HZ1), (HX, HZ0), 7), ((HX, HZ0), (-HX, HZ0), 0), ((-HX, HZ0), (-HX, HZ1), 7)]:
        if n:
            place(m, side(math.dist(A, B), n), A, B)
    # back front: corner dome halls carry their own portals; a raised central block between them
    W = 2 * HX
    part = L("tmp")
    for sx in (-1, 1):
        xa, xb = sorted((sx * 14.0, sx * 20.0))
        sub = side(xb - xa, 2)
        add_part(part, sub, dx=(xa + xb) / 2)
    cb = side(28.0, 5)
    add_part(part, cb, dz=0.0)
    for sx in (-1, 1):                # end bays in front of the dome halls: one tall arch portal each
        xa, xb = sorted((sx * 20.0, sx * HX))
        w = xb - xa
        arch_wall(part, xa, xb, y0, HY + 2.0, 0.6, [((xa + xb) / 2, 5.0, y0, y0 + 6.6, 2.8)], "brick", WHITE, 1.6, None, back="door")
        girih_panel(part, xa + 0.6, y0 + 10.2, xb - 0.6, HY + 1.6, 0.63, HI_BLUE, HI_LATT, 0.55)
        for xe in (xa + 0.6, xb - 1.6):
            girih_panel(part, xe, y0 + 1.0, xe + 1.0, y0 + 9.6, 0.63, HI_PANEL, HI_NET, 0.5, 0.3)
        part.quad((xa, y0, 0.62), (xb, y0, 0.62), (xb, y0 + 0.9, 0.62), (xa, y0 + 0.9, 0.62), "glazed", HI_BASE)
        part.box(xa - 0.15, HY + 2.0, 0.2, xb + 0.15, HY + 2.45, 0.85, "brick", WHITE)
        for xx in (xa, xb):
            part.quad((xx, y0, 0.6 if xx == xa else 0.0), (xx, y0, 0.0 if xx == xa else 0.6), (xx, HY + 2.0, 0.0 if xx == xa else 0.6), (xx, HY + 2.0, 0.6 if xx == xa else 0.0), "brick", WHITE)
    place(m, part, (HX, HZ0), (-HX, HZ0))
    # raised central block of the prayer hall (seen above the aivans and from behind)
    RY = HY + 4.0
    m.prism(rect2(-14.0, HZ0, 14.0, HZ1 - 6.0), HY, RY, "brick")
    part = L("tmp")
    callig_band(part, -13.6, RY - 2.2, 13.6, RY - 0.4, 0.02, 99)
    for xx in (-10.5, -3.5, 3.5, 10.5):
        girih_panel(part, xx - 2.4, HY + 0.4, xx + 2.4, RY - 2.6, 0.02, HI_PANEL, HI_NET, 0.5, 0.3)
    place(m, part, (14.0, HZ0), (-14.0, HZ0))
    m.box(-14.2, RY, HZ0 - 0.2, 14.2, RY + 0.45, HZ1 - 5.8, "brick", WHITE, skip=("bottom",))
    # real (aerial photos): low hipped roofs of weathered golden-ochre tin over the hall, the raised block and
    # each aivan; from the opening flight a flat grey slab read as an unfinished box
    houses.hip_roof(m, -HX - 0.3, HX + 0.3, HZ0 - 0.3, HZ1 + 0.3, HY + 0.45, 2.6, HI_TIN)
    houses.hip_roof(m, -14.4, 14.4, HZ0 - 0.4, HZ1 - 5.6, RY + 0.45, 2.2, HI_TIN)
    # corner dome halls at the back
    for sx in (-1, 1):
        cx, cz = sx * 24.5, -18.0
        m.prism(sq(cx, cz, 7.5), HY, HY + 2.0, "brick")
        hi_dome(m, cx, cz, HY + 2.0, 7.2)
    # front wall behind the aivans: tall arched doors and windows
    for sx in (-1, 1):
        xa, xb = sorted((sx * 11.5, sx * HX))
        W = xb - xa
        part = L("tmp")
        n = 5
        ar = [(-W / 2 + W * (i + 0.5) / n, 2.6, y0 + 3.9, y0 + 10.2, 1.6) for i in range(n)]
        arch_wall(part, -W / 2, W / 2, y0 + 3.6, HY, 0.0, ar, "brick", WHITE, 0.5, GLASS_HALL, True)
        add_part(m, part, dx=(xa + xb) / 2, dz=HZ1)
    # aivans: raised floor on a brick podium, dark red-brown carved columns, heavy wooden eaves
    AZ1, AY, AH = 22.6, y0 + 3.6, 9.2
    for sx in (-1, 1):
        xa, xb = sorted((sx * 11.5, sx * (HX + 0.6)))
        m.box(xa, y0, HZ1, xb, AY, AZ1, "brick", WHITE, skip=("bottom",))
        m.box(xa, y0, AZ1, xb, y0 + 0.9, AZ1 + 0.03, "glazed", HI_BASE, skip=("bottom", "back"))
        m.hpoly(rect2(xa, HZ1, xb, AZ1), AY + 0.01, "marble")
        n = 7
        for i in range(n + 1):
            x = xa + 0.6 + (xb - xa - 1.2) * i / n
            wood_column(m, x, AZ1 - 0.7, AY, AY + AH, 0.3, HI_WOOD, "marble")
            wood_column(m, x, (AZ1 + HZ1) / 2, AY, AY + AH, 0.27, HI_WOOD, "marble")
        yt = AY + AH
        m.box(xa - 0.3, yt, HZ1, xb + 0.3, yt + 0.55, AZ1 + 0.9, "wood_boards", HI_WOOD, skip=("back",))
        for i in range(int((xb - xa) / 0.9)):           # bracket ends of the ceiling joists under the eave
            x = xa + 0.45 + i * 0.9
            m.box(x - 0.11, yt - 0.28, AZ1 - 0.2, x + 0.11, yt, AZ1 + 0.85, "wood_boards", HI_WOOD, skip=("back",))
        m.box(xa - 0.4, yt + 0.55, HZ1, xb + 0.4, yt + 1.4, AZ1 + 1.1, "wood_boards", srgb(132, 68, 44), skip=("back",))
        m.box(xa + 0.2, yt - 0.06, HZ1 + 0.1, xb - 0.2, yt, AZ1 - 0.1, "wood_boards", srgb(118, 62, 40), skip=("top",))
        m.box(xa - 0.4, yt + 1.4, HZ1, xb + 0.4, yt + 1.7, AZ1 + 1.1, "steps", (0.66, 0.62, 0.55, 0), skip=("bottom",))
        houses.hip_roof(m, xa - 0.5, xb + 0.5, HZ1 - 0.4, AZ1 + 1.2, yt + 1.7, 1.3, HI_TIN)
        # end wall of the aivan towards the minaret
        xe = xb if sx > 0 else xa
        m.box(xe - 0.6, y0, HZ1, xe + 0.6, HY, AZ1 + 0.2, "brick", WHITE)
    # central pishtaq
    PW, PH, PD = 23.0, 24.5, 4.5
    NW, NH, NA = 11.8, 11.6, 5.4     # real niche: half the portal width, apex at ~3/4 of its height
    pp = pishtaq(PW, PH, PD, y0, NW, NH, NA, "brick", WHITE, frame=HI_BLUE, frame2=srgb(236, 222, 190), door=True, merlons=False, band=0.45,
                 vault=(srgb(214, 186, 140), srgb(236, 222, 190)), big_door=True, niche_k=0.72, tymp=HI_BLUE)   # real: buff stepped vault, tall carved wooden door
    if DEEP:
        PD *= 1.35      # the depth pishtaq() used: else the hall block below closes the niche in front of the door
    callig_band(pp, -PW / 2 + 1.6, PH - 3.0, PW / 2 - 1.6, PH - 1.0, 0.05, 7)
    for sx in (-1, 1):
        xa, xb = sorted((sx * 7.0, sx * (PW / 2 - 1.7)))
        girih_panel(pp, xa, y0 + 1.6, xb, y0 + 10.2, 0.05, HI_PANEL, HI_NET, 0.5, 0.3)
        girih_panel(pp, xa, y0 + 11.0, xb, PH - 3.8, 0.05, HI_PANEL, HI_NET, 0.5, 0.3)
    girih_panel(pp, -NW / 2 - 0.4, y0 + NH + NA + 0.7, NW / 2 + 0.4, PH - 3.8, 0.05, HI_LATT, HI_BLUE, 0.45, 0.36)
    pp.quad((-PW / 2, y0, 0.05), (PW / 2, y0, 0.05), (PW / 2, y0 + 0.9, 0.05), (-PW / 2, y0 + 0.9, 0.05), "glazed", HI_BASE)
    add_part(m, pp, dz=AZ1 + 1.2)
    m.box(-PW / 2, y0, HZ1, PW / 2, PH, AZ1 + 1.2 - PD - 0.5, "brick", WHITE, skip=("bottom",))
    # minarets at the front corners
    for sx in (-1, 1):
        hi_minaret(m, sx * 34.6, 19.4, 53.0)
    m.col += [(X0, 0, Z0, X1, y0, Z1), (-HX, y0, HZ0, HX, HY, HZ1), (-14.0, HY, HZ0, 14.0, RY, HZ1 - 6.0),
              (-PW / 2, y0, AZ1 + 1.2 - PD - 0.5, -NW / 2, PH, AZ1 + 1.2), (NW / 2, y0, AZ1 + 1.2 - PD - 0.5, PW / 2, PH, AZ1 + 1.2),
              # block behind the portal up to the niche back wall + door (was open: walked through the door into the hall)
              (-PW / 2, y0, HZ1, PW / 2, PH, AZ1 + 1.2 - PD),
              (-NW / 2, y0 + NH + NA, AZ1 + 1.2 - PD, NW / 2, PH, AZ1 + 1.2)]   # solid portal above the arch apex
    for sx in (-1, 1):
        xa, xb = sorted((sx * 11.5, sx * (HX + 0.6)))
        m.col.append((xa, y0, HZ1, xb, AY, AZ1))
        m.col.append((sx * 34.6 - 3.0, 0, 16.4, sx * 34.6 + 3.0, 53.0, 22.4))
        m.col.append((sx * 24.5 - 7.5, HY, -25.5, sx * 24.5 + 7.5, HY + 14.0, -10.5))
    pl = plaza("plaza", -52.0, -36.0, 52.0, 76.0, "marble", srgb(206, 202, 194), cut=(X0, Z0, X1, Z1), inner=24.0)   # real square: pale grey granite slabs
    gd = garden("plaza_garden", -52.0, -76.0, 52.0, -36.0, seed=11)   # grounds behind the mosque (OSM: park patches, no buildings)
    zc = (Z0 + Z1 + 1.2) / 2
    for mm in (m, pl, gd):
        mm.v = [(x, y, z - zc) for (x, y, z) in mm.v]
    m.col = [(a, b, c - zc, d, e, f - zc) for (a, b, c, d, e, f) in m.col]
    gd.trees = [(x, z - zc, k) for (x, z, k) in gd.trees]
    return [m, pl, gd]


# ------------------------------------------------------------------ Alisher Navoi theatre (1947)

STONE = srgb(242, 230, 204)       # warm yellow-cream facing (Bukhara-style brick and ganch)
STONE2 = srgb(216, 194, 156)      # darker bands, plinth


def lantern_tower(m, cx, cz, y0, H, r=2.4):
    """Corner tower of the theatre front: square shaft, carved band, open octagonal lantern, small dome."""
    m.prism(sq(cx, cz, r), y0, H, "limestone", STONE)
    m.prism(sq(cx, cz, r + 0.25), H - 2.2, H - 1.4, "limestone", STONE2)
    m.prism(sq(cx, cz, r + 0.35), H - 0.4, H, "limestone", STONE)
    rl = r * 0.78
    for i in range(8):
        a = 2 * math.pi * (i + 0.5) / 8
        m.column(cx + rl * math.cos(a), cz + rl * math.sin(a), H, H + 3.6, 0.18, "limestone", STONE, seg=6, base=False)
    m.prism(oct_(cx, cz, rl * 0.55), H, H + 3.6, "rubber")        # dark core: reads as open lantern
    m.prism(oct_(cx, cz, rl * 1.12), H + 3.6, H + 4.2, "limestone", STONE)
    m.lathe(cx, cz, [(rl * 1.0, 0.0), (rl * 1.02, rl * 0.45), (rl * 0.78, rl * 0.95), (rl * 0.4, rl * 1.25), (0.0, rl * 1.4)], 16,
            "limestone", STONE, y0=H + 4.2)
    finial(m, cx, cz, H + 4.2 + rl * 1.4, 0.7)


def facade(m, A, B, y0, y1, rows, crown=True, depth=0.6):
    """One straight theatre facade from A to B (outward to the right): rows of pointed openings,
    [(n, w, yb, ys, ah, glass, back)], a carved frieze with ochre diamonds and a cornice."""
    W = math.dist(A, B)
    part = L("tmp")
    yb0 = y0
    for (n, w, yb, ys, ah, glass, back, ytop) in rows:
        ar = [(-W / 2 + W * (i + 0.5) / n, w, yb, ys, ah) for i in range(n)]
        arch_wall(part, -W / 2, W / 2, yb0, ytop, 0.0, ar, "limestone", STONE, depth, glass, glass is not None, back)
        part.box(-W / 2, ytop - 0.25, 0.0, W / 2, ytop + 0.05, 0.25, "limestone", STONE2, skip=("back",))
        yb0 = ytop
    if yb0 < y1 - 2.0:
        part.quad((-W / 2, yb0, 0.0), (W / 2, yb0, 0.0), (W / 2, y1 - 2.0, 0.0), (-W / 2, y1 - 2.0, 0.0), "limestone", STONE)
        yb0 = y1 - 2.0
    if crown:
        part.quad((-W / 2, yb0, 0.0), (W / 2, yb0, 0.0), (W / 2, y1, 0.0), (-W / 2, y1, 0.0), "plaster", STONE)
        tile_diamonds(part, -W / 2 + 0.4, yb0 + 0.15, W / 2 - 0.4, y1 - 0.5, 0.03, [STONE2, OCHRE], 0.42, 1.25, vertical=False)
        part.box(-W / 2 - 0.3, y1, -0.3, W / 2 + 0.3, y1 + 0.55, 0.45, "limestone", STONE2, skip=("back",))
        k = max(3, int(W / 1.6))
        for i in range(k):
            x = -W / 2 + (i + 0.5) * W / k
            part.box(x - 0.3, y1 + 0.55, -0.15, x + 0.3, y1 + 1.35, 0.15, "limestone", STONE)
    place(m, part, A, B)


def build_navoi():
    m = L("navoi")
    y0 = 1.5
    X, Z0, Z1 = 23.0, -48.0, 48.0
    # podium and the wide front stair
    m.prism(rect2(-X - 2.0, Z0 - 2.0, X + 2.0, Z1 + 2.0), 0.0, y0, "limestone", STONE2)
    for k in range(5):
        m.prism(rect2(-17.0, Z1 + 2.0, 17.0, Z1 + 2.0 + 0.5 * (k + 1)), 0.0, y0 - 0.3 * (k + 1), "limestone", STONE2)
    # ---- stage tower at the back
    SX, SZ0, SZ1, SH = 19.0, Z0, -14.0, 31.0
    tall = [(4, 3.0, y0 + 13.0, y0 + 25.0, 2.2, None, True, SH - 2.5)]
    for (A, B) in [((SX, SZ1), (SX, SZ0)), ((SX, SZ0), (-SX, SZ0)), ((-SX, SZ0), (-SX, SZ1))]:
        n = 4 if math.dist(A, B) < 36 else 6
        facade(m, A, B, y0, SH, [(n, 3.0, y0 + 2.0, y0 + 4.2, 1.2, GLASS_HALL, True, y0 + 7.0),
                                 (n, 3.2, y0 + 12.0, y0 + 24.0, 2.4, None, True, SH - 2.0)])
    facade(m, (-SX, SZ1), (SX, SZ1), 20.0, SH, [(6, 3.2, 21.0, 26.0, 1.8, None, True, SH - 2.0)])   # above the auditorium roof
    m.hpoly(rect2(-SX, SZ0, SX, SZ1), SH, "steps", (0.7, 0.66, 0.58, 0))
    # ---- auditorium block with arcaded sides
    MZ0, MZ1, MH = SZ1, 36.0, 20.0
    side_rows = [(8, 4.0, y0, y0 + 4.6, 1.9, None, "door", y0 + 7.2),
                 (8, 2.2, y0 + 9.0, y0 + 12.6, 1.2, GLASS_HALL, True, MH - 2.0)]
    facade(m, (X, MZ1), (X, MZ0), y0, MH, side_rows, depth=1.6)
    facade(m, (-X, MZ0), (-X, MZ1), y0, MH, side_rows, depth=1.6)
    for sx in (-1, 1):        # back shoulders beside the stage tower
        A, B = ((sx * X, MZ0), (sx * SX, MZ0)) if sx > 0 else ((-SX, MZ0), (-X, MZ0))
        facade(m, A, B, y0, MH, [(1, 1.6, y0 + 9.0, y0 + 12.6, 1.0, GLASS_HALL, True, MH - 2.0)])
    m.hpoly(rect2(-X, MZ0, X, MZ1), MH, "steps", (0.7, 0.66, 0.58, 0))
    # low drum over the auditorium (shallow ribbed cupola, as on the real roof)
    m.prism(oct_(0.0, 10.0, 11.0, 16), MH, MH + 2.2, "limestone", STONE)
    m.lathe(0.0, 10.0, [(11.0, 0.0), (10.2, 1.4), (7.5, 2.8), (3.5, 3.7), (0.0, 4.0)], 32, "corrugated", srgb(150, 150, 140), y0=MH + 2.2)
    # ---- front pavilion: three tall loggia arches over five entrance doors
    FZ0, FZ1, FH = MZ1, Z1, 24.0
    W = 2 * X
    part = L("tmp")
    doors = [(x, 2.6, y0, y0 + 3.4, 1.1) for x in (-12.0, -6.0, 0.0, 6.0, 12.0)]
    arch_wall(part, -W / 2, W / 2, y0, y0 + 5.2, 0.0, doors, "limestone", STONE, 0.8, None, back="door")
    part.box(-W / 2, y0 + 5.0, 0.0, W / 2, y0 + 5.4, 0.35, "limestone", STONE2, skip=("back",))
    loggia = [(x, 6.4, y0 + 5.4, y0 + 13.5, 3.8) for x in (-8.0, 0.0, 8.0)] + [(sx * 17.0, 2.0, y0 + 8.0, y0 + 12.0, 1.1) for sx in (-1, 1)]
    arch_wall(part, -W / 2, W / 2, y0 + 5.4, FH - 3.0, 0.0, loggia, "limestone", STONE, 3.4, None, back=True)
    for x in (-8.0, 0.0, 8.0):       # balustrade inside each loggia arch + lit doors at the back
        part.box(x - 3.2, y0 + 5.4, -0.6, x + 3.2, y0 + 6.5, -0.3, "limestone", STONE2)
        sub = L("tmp2")
        arch_wall(sub, x - 3.2, x + 3.2, y0 + 5.4, y0 + 13.0, 0.0, [(x, 2.4, y0 + 5.4, y0 + 9.6, 1.2)], "limestone", STONE, 0.2, GLASS_HALL, True)
        add_part(part, sub, dz=-3.39)
    for sx in (-1, 1):       # carved spandrel rosettes between the loggia arches
        for x in (sx * 4.0, sx * 12.0):
            part.poly([(px, py, 0.03) for px, py in kit.reg(x, y0 + 16.2, 0.9, 8)], "plaster", OCHRE)
    part.quad((-W / 2, FH - 3.0, 0.0), (W / 2, FH - 3.0, 0.0), (W / 2, FH, 0.0), (-W / 2, FH, 0.0), "plaster", STONE)
    tile_diamonds(part, -W / 2 + 0.4, FH - 2.8, W / 2 - 0.4, FH - 0.4, 0.03, [STONE2, OCHRE], 0.5, 1.4, vertical=False)
    part.box(-W / 2 - 0.3, FH, -0.3, W / 2 + 0.3, FH + 0.6, 0.5, "limestone", STONE2, skip=("back",))
    for i in range(24):
        x = -W / 2 + (i + 0.5) * W / 24
        part.box(x - 0.32, FH + 0.6, -0.15, x + 0.32, FH + 1.5, 0.15, "limestone", STONE)
    place(m, part, (-X, FZ1), (X, FZ1))
    front_side = [(2, 2.2, y0 + 1.0, y0 + 4.0, 1.0, GLASS_HALL, True, y0 + 6.0),
                  (2, 2.2, y0 + 9.0, y0 + 13.0, 1.2, GLASS_HALL, True, FH - 2.5)]
    facade(m, (X, FZ1), (X, FZ0), y0, FH, front_side)
    facade(m, (-X, FZ0), (-X, FZ1), y0, FH, front_side)
    facade(m, (X, FZ0), (-X, FZ0), MH, FH, [], crown=True)    # pavilion back above the auditorium roof
    m.hpoly(rect2(-X, FZ0, X, FZ1), FH, "steps", (0.7, 0.66, 0.58, 0))
    for sx in (-1, 1):
        lantern_tower(m, sx * (X - 2.4), FZ1 - 2.4, FH, FH + 4.0)
    # ---- theatre square in front (paved, fountain basin)
    pl = plaza("plaza", -40.0, Z1 + 4.0, 40.0, Z1 + 40.0, "limestone", (0.84, 0.8, 0.72, 0))
    pl.prism(oct_(0.0, Z1 + 24.0, 7.0, 16), 0.0, 0.7, "marble", WHITE)
    pl.hpoly(oct_(0.0, Z1 + 24.0, 6.4, 16), 0.45, "glazed", srgb(40, 110, 140))
    m.col += [(-X - 2.0, 0.0, Z0 - 2.0, X + 2.0, y0, Z1 + 2.0), (-SX, y0, SZ0, SX, SH, SZ1), (-X, y0, MZ0, X, MH, MZ1),
              (-X, y0, FZ0, X, FH, FZ1 - 3.4), (-X, y0, FZ1 - 3.4, -11.2, FH, FZ1), (11.2, y0, FZ1 - 3.4, X, FH, FZ1)]
    return [m, pl]


# ------------------------------------------------------------------ Ezgulik arch (Mustaqillik square)

def stork(m, x, y, z, sc=1.0, flap=0.6, yaw=0.0):
    """Flying stork in metal: diamond-section body, long neck and beak, two swept wings, trailing legs."""
    ca, sa = math.cos(yaw), math.sin(yaw)
    P = lambda u, v, w: (x + (u * ca - w * sa) * sc, y + v * sc, z + (u * sa + w * ca) * sc)   # u forward, w left
    MET = srgb(228, 230, 232)
    # body (octahedral spindle)
    nose, tail = P(0.9, 0.05, 0), P(-1.1, 0.0, 0)
    ring = [P(0.0, 0.32, 0), P(0.0, 0.0, 0.3), P(0.0, -0.3, 0), P(0.0, 0.0, -0.3)]
    for i in range(4):
        a, b = ring[i], ring[(i + 1) % 4]
        m.poly([nose, b, a], "aluminium", MET)
        m.poly([tail, a, b], "aluminium", MET)
    # neck + head + beak
    m.poly([P(0.8, 0.12, 0.06), P(1.7, 0.35, 0.04), P(1.7, 0.45, -0.04), P(0.8, 0.22, -0.06)], "aluminium", MET)
    m.poly([P(0.8, 0.22, -0.06), P(1.7, 0.45, -0.04), P(1.7, 0.35, 0.04), P(0.8, 0.12, 0.06)], "aluminium", MET)
    m.poly([P(1.7, 0.33, 0.07), P(2.5, 0.3, 0.0), P(1.7, 0.47, -0.07)], "enamel", srgb(220, 120, 40))
    m.poly([P(1.7, 0.47, -0.07), P(2.5, 0.3, 0.0), P(1.7, 0.33, 0.07)], "enamel", srgb(220, 120, 40))
    # wings: inner and outer panel, raised by flap
    for side in (-1, 1):
        r0, r1 = P(0.35, 0.15, 0.2 * side), P(-0.45, 0.15, 0.2 * side)
        e0 = P(0.15, 0.15 + 0.9 * flap, 1.5 * side)
        e1 = P(-0.75, 0.15 + 0.9 * flap, 1.4 * side)
        t0 = P(-0.2, 0.15 + 1.6 * flap, 3.0 * side)
        t1 = P(-1.1, 0.15 + 1.5 * flap, 2.6 * side)
        for (a, b, c, d) in [(r0, e0, e1, r1), (e0, t0, t1, e1)]:
            m.poly([a, b, c, d], "aluminium", MET)
            m.poly([d, c, b, a], "aluminium", MET)
    # legs trailing
    for side in (-1, 1):
        m.poly([P(-0.9, -0.05, 0.06 * side), P(-2.1, -0.15, 0.08 * side), P(-2.1, -0.08, 0.12 * side), P(-0.9, 0.02, 0.1 * side)], "enamel", srgb(220, 120, 40))
        m.poly([P(-0.9, 0.02, 0.1 * side), P(-2.1, -0.08, 0.12 * side), P(-2.1, -0.15, 0.08 * side), P(-0.9, -0.05, 0.06 * side)], "enamel", srgb(220, 120, 40))


def ezgulik_column(m, cx, cz, y0, y1):
    """White marble pillar: stepped base, fluted square shaft, carved capital block."""
    m.prism(sq(cx, cz, 1.25), y0, y0 + 0.6, "marble", WHITE)
    m.prism(sq(cx, cz, 1.05), y0 + 0.6, y0 + 1.1, "marble", WHITE)
    m.prism(oct_(cx, cz, 0.85, 8), y0 + 1.1, y1 - 1.4, "marble", WHITE, smooth=False)
    for k in range(3):
        m.prism(sq(cx, cz, 0.95 + 0.12 * k), y1 - 1.4 + 0.45 * k, y1 - 0.95 + 0.45 * k, "marble", WHITE)


def build_ezgulik():
    m = L("ezgulik")
    LX, DZ = 72.0, 3.6            # half length, half depth (column rows at z = +-DZ)
    y0, YC, YB = 0.4, 13.0, 15.2   # base top, column top, beam top
    m.prism(rect2(-LX - 2.5, -DZ - 3.0, LX + 2.5, DZ + 3.0), 0.0, y0, "marble", srgb(210, 206, 198))
    xs = []
    n = 8                          # columns per half, a wide central bay under the storks
    for i in range(n):
        x = 11.0 + (LX - 11.0) * i / (n - 1)
        xs += [x, -x]
    for x in xs:
        for z in (-DZ, DZ):
            ezgulik_column(m, x, z, y0, YC)
    # long canopy beam with carved frieze (gold and blue lozenges on white)
    m.prism(rect2(-LX - 1.6, -DZ - 1.6, LX + 1.6, DZ + 1.6), YC, YB, "marble", WHITE, bottom=True)
    for (A, B) in [((-LX - 1.6, DZ + 1.6), (LX + 1.6, DZ + 1.6)), ((LX + 1.6, -DZ - 1.6), (-LX - 1.6, -DZ - 1.6))]:
        part = L("tmp")
        W = math.dist(A, B)
        part.quad((-W / 2, YC + 0.5, 0.02), (W / 2, YC + 0.5, 0.02), (W / 2, YB - 0.4, 0.02), (-W / 2, YB - 0.4, 0.02), "marble", WHITE)
        tile_diamonds(part, -W / 2 + 0.5, YC + 0.6, W / 2 - 0.5, YB - 0.5, 0.04, [srgb(210, 170, 70), COBALT], 0.55, 1.7, vertical=False)
        place(m, part, A, B)
    m.prism(rect2(-LX - 2.0, -DZ - 2.0, LX + 2.0, DZ + 2.0), YB, YB + 0.5, "marble", WHITE, bottom=True)
    # coffers under the beam
    for i in range(int(2 * LX / 4.0)):
        x = -LX + 2.0 + i * 4.0
        m.hpoly(rect2(x - 1.6, -DZ + 0.8, x + 1.6, DZ - 0.8), YC - 0.01, "glazed", srgb(30, 70, 140), up=False)
    # raised centre over the wide bay, with the flock of storks
    m.prism(rect2(-10.0, -DZ - 1.8, 10.0, DZ + 1.8), YB + 0.5, YB + 3.4, "marble", WHITE)
    m.prism(rect2(-10.6, -DZ - 2.3, 10.6, DZ + 2.3), YB + 3.4, YB + 3.9, "marble", WHITE)
    m.prism(oct_(0.0, 0.0, 2.4, 16), YB + 3.9, YB + 4.6, "gold")
    for (sx, sy, sz, sc, fl, yaw) in [(0.0, 7.2, 0.0, 1.5, 0.75, 0.0), (-3.4, 6.0, 1.2, 1.25, 0.45, 0.25), (3.6, 6.3, -1.0, 1.3, 0.6, -0.2),
                                      (-6.6, 5.2, -0.6, 1.1, 0.8, 0.15), (6.8, 5.0, 0.8, 1.05, 0.35, -0.1)]:
        stork(m, sx * 1.15, YB + 3.9 + (sy - 2.2) * 1.6, sz, sc * 2.0, fl, yaw + math.pi / 2)
        m.column(sx * 1.15, sz, YB + 4.6 if abs(sx) < 2.5 else YB + 3.9, YB + 3.9 + (sy - 2.2) * 1.6, 0.08, "aluminium", WHITE, seg=4, base=False)
    for x in xs:
        for z in (-DZ, DZ):
            m.col.append((x - 0.9, y0, z - 0.9, x + 0.9, YC, z + 0.9))
    m.col.append((-LX - 2.5, 0.0, -DZ - 3.0, LX + 2.5, y0, DZ + 3.0))
    m.col.append((-LX - 1.6, YC, -DZ - 1.6, LX + 1.6, YB + 3.9, DZ + 1.6))
    pl = plaza("plaza", -78.0, -18.0, 78.0, 18.0, "marble", (0.9, 0.89, 0.86, 0), cut=(-LX - 2.5, -DZ - 3.0, LX + 2.5, DZ + 3.0))
    return [m, pl]


# ------------------------------------------------------------------ Hilton tower, Tashkent City

def round_rect(hx, hz, r, seg=6):
    pts = []
    for (cx, cz, a0) in [(hx - r, hz - r, 0.0), (-hx + r, hz - r, 0.5 * math.pi), (-hx + r, -hz + r, math.pi), (hx - r, -hz + r, 1.5 * math.pi)]:
        for k in range(seg + 1):
            a = a0 + 0.5 * math.pi * k / seg
            pts.append((cx + r * math.cos(a), cz + r * math.sin(a)))
    return ccw(pts)


def curtain(m, pts2, y0, y1, fh, kind=0.0, spandrel=0.9, frame=srgb(210, 214, 218), seed=0.0):
    """Glass curtain wall over a CCW plan: per floor a glass band and an aluminium spandrel."""
    pts2 = ccw(pts2)
    n = len(pts2)
    nf = max(1, int(round((y1 - y0) / fh)))
    fh = (y1 - y0) / nf
    for i in range(n):
        (x0, z0), (x1, z1) = pts2[i], pts2[(i + 1) % n]
        w = math.hypot(x1 - x0, z1 - z0)
        for f in range(nf):
            ya = y0 + f * fh
            m.poly([(x1, ya, z1), (x0, ya, z0), (x0, ya + spandrel, z0), (x1, ya + spandrel, z1)], "aluminium", frame)
            gb, gt = ya + spandrel, ya + fh
            colg = (w / 4.0, (gt - gb) / 4.0, (seed + i * 0.137 + f * 0.071) % 1.0, kind)
            m.poly([(x1, gb, z1), (x0, gb, z0), (x0, gt, z0), (x1, gt, z1)], "glass", colg, uvs=[(1, 0), (0, 0), (0, 1), (1, 1)])


def build_hilton():
    m = L("hilton")
    # podium: two-storey lobby and restaurants, stone base and tall glass
    PX, PZ = 22.0, 14.5
    m.prism(rect2(-PX - 1.0, -PZ - 1.0, PX + 1.0, PZ + 1.0), 0.0, 0.4, "limestone", srgb(200, 196, 188))
    pod = rect2(-PX, -PZ, PX, PZ)
    curtain(m, pod, 0.4, 9.4, 4.5, kind=1.0, spandrel=0.5, seed=0.3)
    m.prism(rect2(-PX - 0.6, -PZ - 0.6, PX + 0.6, PZ + 0.6), 9.4, 10.6, "paint_white", srgb(236, 236, 232))
    # entrance canopy
    m.prism(rect2(-9.0, PZ, 9.0, PZ + 7.0), 4.6, 5.2, "paint_white", srgb(240, 240, 238), bottom=True)
    for x in (-8.4, 8.4):
        m.column(x, PZ + 6.4, 0.4, 4.6, 0.25, "aluminium", WHITE, seg=8, base=False)
    # tower: rounded slab, blue glass bands, white vertical fins, stepped crown
    TX, TZ, TR, TH = 19.0, 11.0, 4.5, 86.0
    tw0 = round_rect(TX, TZ, TR, 5)
    tw = []
    for i in range(len(tw0)):      # straight sides split into 3 m bays (a fin on every bay line)
        a, b = tw0[i], tw0[(i + 1) % len(tw0)]
        k = max(1, int(math.dist(a, b) / 3.0))
        for j in range(k):
            tw.append((a[0] + (b[0] - a[0]) * j / k, a[1] + (b[1] - a[1]) * j / k))
    curtain(m, tw, 10.6, TH, 3.5, kind=0.0, spandrel=0.85, frame=srgb(70, 110, 150), seed=0.6)
    for i, (x, z) in enumerate(tw):
        if i % 2 == 0 or True:
            pa, pb = tw[i - 1], tw[(i + 1) % len(tw)]
            tx, tz = pb[0] - pa[0], pb[1] - pa[1]
            tl = max(1e-3, math.hypot(tx, tz))
            nx, nz = tz / tl, -tx / tl
            if nx * x + nz * z < 0:
                nx, nz = -nx, -nz
            q = [(x - nz * 0.18, z + nx * 0.18), (x + nz * 0.18, z - nx * 0.18), (x + nz * 0.18 + nx * 0.5, z - nx * 0.18 + nz * 0.5), (x - nz * 0.18 + nx * 0.5, z + nx * 0.18 + nz * 0.5)]
            m.prism(q, 10.6, TH + 1.0, "paint_white", srgb(240, 240, 240))
    m.hpoly(tw, TH, "steps", (0.6, 0.6, 0.6, 0))
    crown = round_rect(TX - 2.5, TZ - 1.5, TR - 1.0, 5)
    curtain(m, crown, TH, TH + 6.0, 3.0, kind=0.75, spandrel=0.6, seed=0.1)
    m.prism(round_rect(TX - 2.0, TZ - 1.0, TR - 0.7, 5), TH + 6.0, TH + 7.2, "paint_white", srgb(240, 240, 240))
    m.prism(round_rect(4.0, 3.0, 1.5, 3), TH + 7.2, TH + 9.0, "aluminium", WHITE)
    m.col += [(-PX - 1.0, 0.0, -PZ - 1.0, PX + 1.0, 10.6, PZ + 1.0), (-TX, 10.6, -TZ, TX, TH + 7.2, TZ)]
    pl = plaza("plaza", -32.0, PZ + 1.0, 32.0, PZ + 25.0, "limestone", (0.82, 0.8, 0.76, 0))
    return [m, pl]


# ------------------------------------------------------------------ Palace of Friendship of Peoples (1981)

def build_dostlik():
    m = L("dostlik")
    WX, WZ = 58.0, 48.0           # roof half sizes
    BX, BZ = 52.0, 42.0           # glazed body inside the colonnade
    y0, YC, YR = 2.6, 24.0, 27.5
    WSTONE = srgb(236, 232, 222)
    # podium with the grand front stair
    m.prism(rect2(-WX - 4.0, -WZ - 4.0, WX + 4.0, WZ + 4.0), 0.0, y0, "limestone", srgb(206, 198, 186))
    for k in range(8):
        m.prism(rect2(-30.0, WZ + 4.0, 30.0, WZ + 4.0 + 0.45 * (k + 1)), 0.0, y0 - 0.32 * (k + 1), "limestone", srgb(206, 198, 186))
    # body: tall glass hall between stone piers
    body = rect2(-BX, -BZ, BX, BZ)
    curtain(m, body, y0, YC, 5.4, kind=GLASS_HALL, spandrel=0.6, frame=srgb(190, 186, 176), seed=0.2)
    # colonnade of slender pylons on all four sides
    for (A, B) in [((-WX + 1.2, WZ - 1.2), (WX - 1.2, WZ - 1.2)), ((WX - 1.2, WZ - 1.2), (WX - 1.2, -WZ + 1.2)),
                   ((WX - 1.2, -WZ + 1.2), (-WX + 1.2, -WZ + 1.2)), ((-WX + 1.2, -WZ + 1.2), (-WX + 1.2, WZ - 1.2))]:
        Lr = math.dist(A, B)
        n = int(Lr / 4.6)
        ux, uz = (B[0] - A[0]) / Lr, (B[1] - A[1]) / Lr
        for i in range(n + 1):
            cx, cz = A[0] + ux * Lr * i / n, A[1] + uz * Lr * i / n
            hw, hd = 0.45, 1.1          # thin across the facade, deep into it
            q = [(cx - ux * hw - uz * hd, cz - uz * hw + ux * hd), (cx + ux * hw - uz * hd, cz + uz * hw + ux * hd),
                 (cx + ux * hw + uz * hd, cz + uz * hw - ux * hd), (cx - ux * hw + uz * hd, cz - uz * hw - ux * hd)]
            m.prism(q, y0, YC, "marble", WSTONE, top=False)
            m.prism([(x * 1.0, z) for x, z in q], y0, y0 + 0.5, "limestone", srgb(206, 198, 186), top=False)
    # heavy roof slab with a carved fascia (blue and gold girih band) and soffit
    m.prism(rect2(-WX, -WZ, WX, WZ), YC, YR, "marble", WSTONE, bottom=True)
    for (A, B) in [((-WX, WZ), (WX, WZ)), ((WX, WZ), (WX, -WZ)), ((WX, -WZ), (-WX, -WZ)), ((-WX, -WZ), (-WX, WZ))]:
        part = L("tmp")
        W = math.dist(A, B)
        part.quad((-W / 2, YC + 0.9, 0.02), (W / 2, YC + 0.9, 0.02), (W / 2, YR - 0.7, 0.02), (-W / 2, YR - 0.7, 0.02), "glazed", srgb(28, 70, 140))
        tile_diamonds(part, -W / 2 + 0.6, YC + 1.0, W / 2 - 0.6, YR - 0.8, 0.04, [srgb(214, 172, 70), WHITE], 0.62, 1.8, vertical=False)
        place(m, part, A, B)
    # attic over the big hall
    m.prism(rect2(-34.0, -30.0, 34.0, 26.0), YR, YR + 5.0, "marble", WSTONE)
    m.prism(rect2(-35.0, -31.0, 35.0, 27.0), YR + 5.0, YR + 5.8, "marble", WSTONE)
    # forecourt
    pl = plaza("plaza", -50.0, WZ + 8.0, 50.0, WZ + 46.0, "limestone", (0.84, 0.82, 0.78, 0))
    for sx in (-1, 1):
        pl.prism(oct_(sx * 26.0, WZ + 26.0, 6.0, 16), 0.0, 0.6, "marble", WHITE)
        pl.hpoly(oct_(sx * 26.0, WZ + 26.0, 5.4, 16), 0.42, "glazed", srgb(40, 110, 140))
    m.col += [(-WX - 4.0, 0.0, -WZ - 4.0, WX + 4.0, y0, WZ + 4.0), (-BX, y0, -BZ, BX, YR + 5.8, BZ)]
    return [m, pl]


# ------------------------------------------------------------------ Bunyodkor (Milliy) stadium (2012)

def ell(a, b, n=64):
    return ccw([(a * math.cos(2 * math.pi * i / n), b * math.sin(2 * math.pi * i / n)) for i in range(n)])


def ring_band(m, A, ya, B, yb, mat, cols, both=False):
    """Band between two equal-count rings A (at ya) and B (at yb); faces up/inward when B is outside A."""
    n = len(A)
    for i in range(n):
        j = (i + 1) % n
        col = cols[(i // 2) % len(cols)]
        q = [(A[i][0], ya, A[i][1]), (A[j][0], ya, A[j][1]), (B[j][0], yb, B[j][1]), (B[i][0], yb, B[i][1])]
        m.poly(q, mat, col)
        if both:
            m.poly(q[::-1], mat, col)


def build_bunyodkor():
    m = L("bunyodkor")
    N = 72
    AO, BO = 102.0, 84.0          # outer facade ellipse
    y0 = 0.6
    m.prism(ell(AO + 6.0, BO + 6.0, N), 0.0, y0, "limestone", srgb(200, 196, 188))
    # pitch with mowing stripes (rectangle inside an apron)
    m.hpoly(ell(62.0, 44.0, N), y0 + 0.01, "plaster", srgb(120, 150, 100))
    for k in range(12):
        x0 = -52.5 + k * 105.0 / 12
        m.hpoly(rect2(x0, -34.0, x0 + 105.0 / 12, 34.0), y0 + 0.03, "plaster", srgb(70, 140, 60) if k % 2 else srgb(84, 156, 70))
    for (a, b, c, d) in [(-52.5, -34.0, 52.5, -33.85), (-52.5, 33.85, 52.5, 34.0), (-52.5, -34.0, -52.35, 34.0), (52.35, -34.0, 52.5, 34.0), (-0.08, -34.0, 0.08, 34.0)]:
        m.hpoly(rect2(a, b, c, d), y0 + 0.05, "paint_white", WHITE)
    # stands: two tiers in blue and white sectors
    seats = [srgb(30, 80, 170), srgb(30, 80, 170), srgb(235, 235, 235)]
    r0, r1, r2, r3 = ell(62.0, 44.0, N), ell(80.0, 62.0, N), ell(84.0, 66.0, N), ell(98.0, 80.0, N)
    ring_band(m, r0, y0 + 1.2, r1, 12.0, "plastic_white", seats)
    m.prism(ell(62.0, 44.0, N), y0, y0 + 1.2, "paint_white", srgb(220, 220, 220), top=False)
    ring_band(m, r1, 12.0, r2, 13.4, "limestone", [srgb(200, 196, 188)])
    ring_band(m, r2, 13.4, r3, 26.0, "plastic_white", seats)
    # outer facade: glass behind white leaning ribs
    curtain(m, ell(AO - 1.5, BO - 1.5, N), y0, 26.0, 6.5, kind=GLASS_HALL, spandrel=0.8, frame=srgb(225, 228, 230), seed=0.4)
    ring_band(m, ell(AO - 1.5, BO - 1.5, N), 26.0, r3, 26.0, "paint_white", [srgb(230, 230, 230)])
    out = ell(AO, BO, N)
    top = ell(AO + 3.0, BO + 3.0, N)
    for i in range(0, N, 1):
        (x, z), (xt, zt) = out[i], top[(i + 2) % N]
        nx, nz = x / AO, z / BO
        l = math.hypot(nx, nz); nx, nz = nx / l, nz / l
        tx, tz = -nz * 0.5, nx * 0.5
        q0 = [(x - tx, y0, z - tz), (x + tx, y0, z + tz), (xt + tx, 30.0, zt + tz), (xt - tx, 30.0, zt - tz)]
        m.poly(q0, "paint_white", WHITE)
        m.poly(q0[::-1], "paint_white", WHITE)
    # roof canopy ring (white membrane), slightly rising to the inner edge
    roof_o, roof_i = ell(AO + 3.5, BO + 3.5, N), ell(76.0, 58.0, N)
    ring_band(m, roof_o, 30.0, roof_i, 33.5, "plastic_white", [srgb(246, 246, 246)])
    ring_band(m, roof_i, 33.0, roof_o, 29.5, "plastic_white", [srgb(210, 214, 218)])
    for (A, ya, yb) in [(roof_o, 29.5, 30.0), (roof_i, 33.0, 33.5)]:
        for i in range(N):
            j = (i + 1) % N
            m.poly([(A[j][0], ya, A[j][1]), (A[i][0], ya, A[i][1]), (A[i][0], yb, A[i][1]), (A[j][0], yb, A[j][1])], "paint_white", WHITE)
            m.poly([(A[i][0], ya, A[i][1]), (A[j][0], ya, A[j][1]), (A[j][0], yb, A[j][1]), (A[i][0], yb, A[i][1])], "paint_white", WHITE)
    for i in range(0, N, 6):       # inner floodlight strip
        x, z = roof_i[i]
        m.box(x - 0.8, 32.2, z - 0.8, x + 0.8, 33.0, z + 0.8, "aluminium", WHITE)
    m.col.append((-AO, 0.0, -BO * 0.7, AO, 26.0, -BO * 0.55))
    m.col.append((-AO, 0.0, BO * 0.55, AO, 26.0, BO * 0.7))
    m.col.append((-AO * 0.92, 0.0, -BO * 0.55, -AO * 0.7, 26.0, BO * 0.55))
    m.col.append((AO * 0.7, 0.0, -BO * 0.55, AO * 0.92, 26.0, BO * 0.55))
    pl = plaza("plaza", -64.0, BO + 6.0, 64.0, BO + 42.0, "limestone", (0.82, 0.8, 0.76, 0))
    return [m, pl]


# ------------------------------------------------------------------ Taxtapul gate (old city wall gate)

BRICK_T = srgb(250, 244, 234)     # baked yellow brick of the old city
BRICK_D = srgb(214, 198, 176)     # carved-brick bands, darker joints


def mirror_z(part):
    """Mirror a part through z = 0 (front facade -> back facade), keeping faces outward."""
    q = L(part.name)
    q.v = [(x, y, -z) for (x, y, z) in part.v]
    for fi, (idx, mat, uvs, c) in enumerate(part.f):
        if fi in part.smooth:
            q.smooth.add(len(q.f))
        q.f.append((idx[::-1], mat, uvs[::-1] if uvs else None, c))
    return q


def merlon_row(m, x0, x1, z, y, n, mat, col, w=0.62, d=0.55, h=0.85):
    """Row of rounded Central Asian merlons (tishli devor) along x at depth z."""
    for i in range(n):
        x = x0 + (i + 0.5) * (x1 - x0) / n
        m.box(x - w / 2, y, z - d / 2, x + w / 2, y + h, z + d / 2, mat, col)
        m.box(x - w * 0.36, y + h, z - d * 0.4, x + w * 0.36, y + h + 0.22, z + d * 0.4, mat, col)


def gate_tower(m, cx, cz, H, r):
    """Battered round tower: limestone plinth, tapering brick shaft with carved bands and arrow
    slits, corbelled parapet ring with merlons."""
    seg = 20
    m.lathe(cx, cz, [(r * 1.08, 0.0), (r * 1.08, 0.7), (r * 1.03, 0.85)], seg, "limestone", srgb(200, 190, 170))
    m.lathe(cx, cz, [(r * 1.03, 0.85), (r * 0.86, H - 1.6)], seg, "brick", BRICK_T)
    for yb in (H * 0.38, H * 0.68):
        rb = r * (1.03 - 0.17 * (yb - 0.85) / (H - 2.4)) + 0.04
        m.lathe(cx, cz, [(rb, yb), (rb, yb + 0.45)], seg, "brick", BRICK_D)
    # corbels: three widening rings, then the parapet drum
    m.lathe(cx, cz, [(r * 0.86, H - 1.6), (r * 0.93, H - 1.3), (r * 0.93, H - 1.15), (r * 1.0, H - 0.85), (r * 1.0, H)], seg, "brick", BRICK_D)
    m.hpoly([(cx + r * 0.94 * math.cos(2 * math.pi * i / seg), cz + r * 0.94 * math.sin(2 * math.pi * i / seg)) for i in range(seg)], H - 0.05, "steps", (0.7, 0.64, 0.56, 0))
    m.lathe(cx, cz, [(r * 0.94, H), (r * 0.94, H - 0.05)], seg, "brick", BRICK_T)
    nm = 10
    for i in range(nm):
        a = 2 * math.pi * (i + 0.5) / nm
        x, z = cx + r * 0.97 * math.cos(a), cz + r * 0.97 * math.sin(a)
        m.prism(oct_(x, z, 0.33, 6), H, H + 0.8, "brick", BRICK_T)
        m.lathe(x, z, [(0.33, 0.0), (0.24, 0.16), (0.0, 0.3)], 6, "brick", BRICK_T, y0=H + 0.8)
    # arrow slits (dark recessed boxes) on three levels, staggered
    for k, ys in enumerate((H * 0.22, H * 0.5, H * 0.8)):
        for j in range(4):
            a = 2 * math.pi * (j / 4 + (0.125 if k % 2 else 0.0)) + 0.2
            t = (ys - 0.85) / (H - 2.4)
            rr = r * (1.03 - 0.17 * t) + 0.02
            x, z = cx + rr * math.cos(a), cz + rr * math.sin(a)
            tx, tz = -math.sin(a), math.cos(a)
            w, hh = 0.14, 0.9
            m.quad((x - tx * w, ys, z - tz * w), (x + tx * w, ys, z + tz * w), (x + tx * w, ys + hh, z + tz * w), (x - tx * w, ys + hh, z - tz * w),
                   "rubber", (0.12, 0.1, 0.09, 0))


def gate_leaf(m, x, z0, z1, y0, y1, side):
    """One open timber gate leaf standing against the passage wall (side = -1 left, +1 right):
    thick boards, iron straps and rows of nail heads, facing into the passage."""
    WD = srgb(112, 74, 46)
    t = 0.16
    xa, xb = (x, x + t) if side < 0 else (x - t, x)
    m.box(xa, y0, z0, xb, y1, z1, "wood_boards", WD)
    xf = xb if side < 0 else xa           # face towards the passage centre
    s = 0.02 if side < 0 else -0.02
    for yy in [y0 + 0.4 + k * (y1 - y0 - 0.8) / 4 for k in range(5)]:
        m.box(min(xf, xf + s), yy, z0 + 0.05, max(xf, xf + s), yy + 0.12, z1 - 0.05, "door_steel", srgb(46, 42, 40))
        for zz in [z0 + 0.2 + i * (z1 - z0 - 0.4) / 7 for i in range(8)]:
            m.box(min(xf, xf + 2.2 * s), yy + 0.02, zz - 0.04, max(xf, xf + 2.2 * s), yy + 0.1, zz + 0.04, "door_steel", srgb(70, 64, 58))
    # big ring handle
    zh = z1 - 0.35
    m.box(min(xf, xf + 3 * s), (y0 + y1) / 2 - 0.25, zh - 0.12, max(xf, xf + 3 * s), (y0 + y1) / 2 + 0.25, zh + 0.12, "door_steel", srgb(70, 64, 58))


def build_taxtapul():
    """Taxtapul darvozasi: one of the twelve gates of the old Tashkent city wall, rebuilt as a baked-brick
    gatehouse with a through pointed-arch passage, two battered round towers, merlons, a carved-brick
    portal frame with a small tiled panel, and the big studded timber leaves standing open.
    Fits the 9 m core the map keeps free (x within +-8.6, z within +-4)."""
    m = L("taxtapul")
    BX, BZ, H = 4.7, 4.0, 10.6           # gatehouse half width, half depth, wall top
    PWh, YS, AH = 2.25, 4.3, 2.7         # passage half width, arch springing, arch rise
    # plinth
    m.prism(rect2(-BX - 0.15, -BZ - 0.15, -PWh, BZ + 0.15), 0.0, 0.55, "limestone", srgb(200, 190, 170))
    m.prism(rect2(PWh, -BZ - 0.15, BX + 0.15, BZ + 0.15), 0.0, 0.55, "limestone", srgb(200, 190, 170))
    # front wall with the passage arch; reveals run through the whole depth (jambs + vault soffit)
    front = L("tmp")
    arch_wall(front, -BX, BX, 0.0, H, 0.0, [(0.0, 2 * PWh, 0.0, YS, AH)], "brick", BRICK_T, 2 * BZ, None, back=False)
    add_part(m, front, dz=BZ)
    back = L("tmp")
    arch_wall(back, -BX, BX, 0.0, H, 0.0, [(0.0, 2 * PWh, 0.0, YS, AH)], "brick", BRICK_T, 0.02, None, back=False)
    add_part(m, mirror_z(back), dz=-BZ)
    # side walls + roof
    m.quad((BX, 0.0, BZ), (BX, 0.0, -BZ), (BX, H, -BZ), (BX, H, BZ), "brick", BRICK_T)
    m.quad((-BX, 0.0, -BZ), (-BX, 0.0, BZ), (-BX, H, BZ), (-BX, H, -BZ), "brick", BRICK_T)
    m.hpoly(rect2(-BX, -BZ, BX, BZ), H - 0.3, "steps", (0.7, 0.64, 0.56, 0))
    # parapet: corbelled cornice band and merlons on all four sides
    m.box(-BX - 0.25, H - 0.75, -BZ - 0.25, BX + 0.25, H - 0.35, BZ + 0.25, "brick", BRICK_D, skip=("bottom",))
    m.box(-BX - 0.12, H - 1.05, -BZ - 0.12, BX + 0.12, H - 0.75, BZ + 0.12, "brick", BRICK_D, skip=("top", "bottom"))
    m.box(-BX - 0.25, H - 0.35, -BZ - 0.25, BX + 0.25, H, BZ + 0.25, "brick", BRICK_T, skip=("bottom",))
    for zz in (BZ - 0.05, -BZ + 0.05):
        merlon_row(m, -BX, BX, zz, H, 7, "brick", BRICK_T)
    for xx in (BX - 0.05, -BX + 0.05):
        for i in range(5):
            z = -BZ + (i + 0.5) * 2 * BZ / 5
            m.box(xx - 0.27, H, z - 0.31, xx + 0.27, H + 0.85, z + 0.31, "brick", BRICK_T)
            m.box(xx - 0.22, H + 0.85, z - 0.22, xx + 0.22, H + 1.07, z + 0.22, "brick", BRICK_T)
    # portal frame on both faces: raised carved-brick frame around the arch, glazed arch band,
    # a row of small blind niches (shooting gallery) and a tiled panel over the keystone
    for face in (1, -1):
        part = L("tmp")
        fz = 0.0
        fr = PWh + 0.75
        part.box(-fr, 0.55, fz, -PWh - 0.05, YS + AH + 1.0, fz + 0.28, "brick", BRICK_D, skip=("back", "bottom"))
        part.box(PWh + 0.05, 0.55, fz, fr, YS + AH + 1.0, fz + 0.28, "brick", BRICK_D, skip=("back", "bottom"))
        part.box(-fr, YS + AH + 1.0, fz, fr, YS + AH + 1.55, fz + 0.28, "brick", BRICK_D, skip=("back",))
        cin = arch_curve(0.0, 2 * PWh, YS, AH)
        cur = arch_curve(0.0, 2 * PWh + 0.7, YS, AH + 0.35)
        for k in range(len(cur) - 1):
            part.quad((cin[k][0], cin[k][1], 0.03), (cin[k + 1][0], cin[k + 1][1], 0.03), (cur[k + 1][0], cur[k + 1][1], 0.03), (cur[k][0], cur[k][1], 0.03),
                      "glazed", TURQ if face > 0 else COBALT)
        # spandrel infill (inside the frame, above the arch band) so the frame reads as one panel
        yt = YS + AH + 1.0
        for k in range(len(cur) - 1):
            (xa, ya), (xb, yb) = cur[k], cur[k + 1]
            part.quad((xa, ya, 0.02), (xb, yb, 0.02), (xb, yt, 0.02), (xa, yt, 0.02), "brick", BRICK_T)
        # tiled panel above the frame: cobalt field, white/turquoise diamonds
        py0, py1 = YS + AH + 1.75, YS + AH + 2.55
        part.quad((-1.9, py0, 0.03), (1.9, py0, 0.03), (1.9, py1, 0.03), (-1.9, py1, 0.03), "glazed", COBALT)
        tile_diamonds(part, -1.8, py0, 1.8, py1, 0.045, [WHITE, TURQ], 0.26, 0.62, vertical=False)
        # shooting gallery: small blind arched niches across the upper wall
        ga = []
        n = 6
        for i in range(n):
            cx = -BX + 0.55 + (i + 0.5) * (2 * BX - 1.1) / n
            if abs(cx) < 2.2:
                continue
            ga.append((cx, 0.55, H - 2.9, H - 2.05, 0.35))
        g = L("tmp2")
        arch_wall(g, -BX + 0.3, -2.3, H - 3.0, H - 1.3, 0.0, [a for a in ga if a[0] < 0], "brick", BRICK_T, 0.35, None, back=True)
        arch_wall(g, 2.3, BX - 0.3, H - 3.0, H - 1.3, 0.0, [a for a in ga if a[0] > 0], "brick", BRICK_T, 0.35, None, back=True)
        add_part(part, g, dz=0.36)
        part.box(-BX + 0.3, H - 3.0, 0.0, -2.3, H - 1.3, 0.36, "brick", BRICK_T, skip=("front", "back", "bottom", "right"))
        part.box(2.3, H - 3.0, 0.0, BX - 0.3, H - 1.3, 0.36, "brick", BRICK_T, skip=("front", "back", "bottom", "left"))
        part.box(-BX + 0.3, H - 3.06, 0.0, -2.3, H - 3.0, 0.36, "brick", BRICK_D, skip=("front", "back"))
        part.box(2.3, H - 3.06, 0.0, BX - 0.3, H - 3.0, 0.36, "brick", BRICK_D, skip=("front", "back"))
        part.box(-BX + 0.3, H - 1.3, 0.0, -2.3, H - 1.24, 0.36, "brick", BRICK_D, skip=("front", "back", "bottom"))
        part.box(2.3, H - 1.3, 0.0, BX - 0.3, H - 1.24, 0.36, "brick", BRICK_D, skip=("front", "back", "bottom"))
        # carved brick zigzag (herringbone) band at mid height
        for i in range(14):
            x = -BX + 0.3 + (i + 0.5) * (2 * BX - 0.6) / 14
            if abs(x) < PWh + 0.8:
                continue
            part.poly([(x - 0.22, 6.0, 0.03), (x, 5.72, 0.03), (x + 0.22, 6.0, 0.03), (x, 6.28, 0.03)], "brick", BRICK_D)
        # wall lanterns either side of the arch
        for sx in (-1, 1):
            lx = sx * (PWh + 1.25)
            part.box(lx - 0.04, 3.1, 0.0, lx + 0.04, 3.2, 0.45, "door_steel", srgb(40, 38, 36))
            part.box(lx - 0.18, 2.6, 0.32, lx + 0.18, 3.1, 0.62, "plastic_white", srgb(255, 226, 170))
            part.box(lx - 0.22, 3.1, 0.28, lx + 0.22, 3.22, 0.66, "door_steel", srgb(40, 38, 36))
        add_part(m, part if face > 0 else mirror_z(part), dz=BZ * face)
    # passage floor: worn stone setts, a raised timber threshold beam
    # passage floor flush with the map's plaza paving (Y_WALK + 0.015 = 0.235 m)
    m.prism(rect2(-PWh, -BZ - 0.25, PWh, BZ + 0.25), 0.0, 0.24, "limestone", srgb(170, 160, 146))
    m.box(-PWh, 0.24, -0.6, PWh, 0.36, -0.35, "wood_boards", srgb(96, 64, 40))
    # open gate leaves, pushed back against the passage walls (each leaf = half the opening)
    for sx in (-1, 1):
        gate_leaf(m, sx * (PWh - 0.0), -0.35 - PWh, -0.35, 0.24, YS + 0.6, sx)
    # round towers either side, slightly forward
    TR, TH = 2.45, 12.4
    for sx in (-1, 1):
        gate_tower(m, sx * 6.05, 1.0, TH, TR)
    # collision: two piers, the vault mass above the passage, towers
    m.col += [(-BX, 0.0, -BZ, -PWh, H, BZ), (PWh, 0.0, -BZ, BX, H, BZ), (-PWh, YS + AH * 0.6, -BZ, PWh, H, BZ)]
    for sx in (-1, 1):
        cx = sx * 6.05
        m.col.append((cx - TR, 0.0, 1.0 - TR, cx + TR, TH, 1.0 + TR))
    return [m]


# ------------------------------------------------------------------ Shayxontohur mausoleums (XIV-XV c.)

SH_BRICK = srgb(244, 238, 228)    # old buff brick, dusty
SH_ROOF = (0.7, 0.64, 0.56, 0)


def drum(m, cx, cz, y, r, hh, nb, mat="brick", col=SH_BRICK, win=True):
    """Octagonal/polygonal drum under a dome: arched windows (lattice) or blind niches, tile band on top."""
    for i in range(nb):
        a0, a1 = 2 * math.pi * i / nb, 2 * math.pi * (i + 1) / nb
        A = (cx + r * math.cos(a0), cz + r * math.sin(a0))
        B = (cx + r * math.cos(a1), cz + r * math.sin(a1))
        W = math.dist(A, B)
        part = L("tmp")
        ww = min(0.9, W * 0.34)
        arch_wall(part, -W / 2, W / 2, y, y + hh, 0.0, [(0.0, ww, y + hh * 0.28, y + hh * 0.62, ww * 0.55)], mat, col, 0.35,
                  GLASS_HALL if win else None, win, back=not win)
        if DEEP:
            part.box(-W / 2 - 0.1, y + hh, -0.2, W / 2 + 0.1, y + hh + 0.45, 0.4, mat, col, skip=("back",))
        else:
            part.quad((-W / 2, y + hh, 0.0), (W / 2, y + hh, 0.0), (W / 2, y + hh + 0.45, 0.0), (-W / 2, y + hh + 0.45, 0.0), mat, col)
        place(m, part, B, A)
    m.hpoly([(cx + r * math.cos(2 * math.pi * i / nb), cz + r * math.sin(2 * math.pi * i / nb)) for i in range(nb)], y + hh + 0.45, "steps", SH_ROOF)


def brick_dome(m, cx, cz, y, R, mat="brick", col=SH_BRICK, seg=28, h=1.18):
    """Slightly pointed single-shell brick dome with a small base ring."""
    m.lathe(cx, cz, [(R * 1.04, -0.02), (R * 1.04, 0.3), (R, 0.32)], seg, mat, col, y0=y)
    # soffit under the overhanging base ring: closes the open bottom seen from the street
    m.hpoly([(cx + R * 1.04 * math.cos(2 * math.pi * i / seg), cz + R * 1.04 * math.sin(2 * math.pi * i / seg)) for i in range(seg)], y - 0.02, mat, col, up=False)
    m.lathe(cx, cz, [(R, 0.32), (R * 0.985, R * 0.3), (R * 0.9, R * 0.6), (R * 0.72, R * 0.86), (R * 0.46, R * 1.04), (R * 0.2, R * 1.13), (0.0, R * h)],
            seg, mat, col, y0=y)


def mz_side(W, y0, H, niches, mat=SH_BRICK, gaps=(), deep=0.6, band=None):
    """Plain brick facade of a mausoleum: blind arched niches (hujra-like), a carved-brick frieze and a
    stepped cornice. gaps: [(x0, x1)] left open for a portal. Local part, front at z = 0."""
    part = L("tmp")
    xs = [(-W / 2, W / 2)]
    for (g0, g1) in gaps:
        nx = []
        for (a, b) in xs:
            if g1 <= a or g0 >= b:
                nx.append((a, b))
                continue
            if g0 > a:
                nx.append((a, g0))
            if g1 < b:
                nx.append((g1, b))
        xs = nx
    for (a, b) in xs:
        ar = [n for n in niches if a + n[1] / 2 + 0.2 < n[0] < b - n[1] / 2 - 0.2]
        arch_wall(part, a, b, y0, H - 1.1, 0.0, ar, "brick", mat, deep, None, back=True)
        part.quad((a, H - 1.1, 0.0), (b, H - 1.1, 0.0), (b, H - 0.45, 0.0), (a, H - 0.45, 0.0), "brick", mat)
        if band:
            tile_diamonds(part, a + 0.4, H - 1.0, b - 0.4, H - 0.55, 0.02, band, 0.2, 0.8, vertical=False)
        else:
            for i in range(int((b - a) / 0.55)):
                x = a + 0.3 + i * 0.55
                part.poly([(x - 0.16, H - 0.78, 0.02), (x, H - 0.98, 0.02), (x + 0.16, H - 0.78, 0.02), (x, H - 0.58, 0.02)], "brick", BRICK_D)
        c1, c2 = (0.35, 0.6) if DEEP else (0.14, 0.24)
        part.box(a - 0.12, H - 0.45, -0.2, b + 0.12, H - 0.2, c1, "brick", mat, skip=("back",))
        part.box(a - 0.22, H - 0.2, -0.2, b + 0.22, H, c2, "brick", mat, skip=("back",))
    return part


def mz_walls(m, hx, hz, y0, H, side_fn):
    """Four facades of a rectangular block, side_fn(si, W) -> part (si 0 = front +z, 1 = +x, 2 = back, 3 = -x)."""
    sides = [((-hx, hz), (hx, hz)), ((hx, hz), (hx, -hz)), ((hx, -hz), (-hx, -hz)), ((-hx, -hz), (-hx, hz))]
    for si, (A, B) in enumerate(sides):
        place(m, side_fn(si, math.dist(A, B)), A, B)
    m.hpoly(rect2(-hx, -hz, hx, hz), H - 0.02, "steps", SH_ROOF)


def niche_row(W, n, w, yb, ys, ah, margin=0.8):
    return [(-W / 2 + margin + (W - 2 * margin) * (i + 0.5) / n, w, yb, ys, ah) for i in range(n)]


def build_hovendi():
    """Sheikh Hovendi at-Tahur (Shayxontohur) mausoleum: long buff-brick block, a portal over the domed
    ziyaratkhana, a second lower dome over the tomb chamber, carved wooden door, plain brick niches."""
    m = L("hovendi")
    hx, hz, y0, H = 7.05, 3.0, 0.45, 7.2
    m.prism(rect2(-hx - 0.3, -hz - 0.3, hx + 0.3, hz + 0.3), 0.0, y0, "limestone", srgb(196, 186, 168))
    PX, PW, PH = -2.6, 6.2, 10.4

    def side(si, W):
        if si == 0:
            return mz_side(W, y0, H, niche_row(W, 6, 1.3, y0 + 0.9, y0 + 3.4, 0.9), gaps=[(PX - PW / 2, PX + PW / 2)])
        if si == 2:
            return mz_side(W, y0, H, niche_row(W, 5, 1.1, y0 + 3.0, y0 + 4.6, 0.7))
        return mz_side(W, y0, H, niche_row(W, 2, 1.2, y0 + 0.9, y0 + 3.4, 0.9))
    mz_walls(m, hx, hz, y0, H, side)
    pp = pishtaq(PW, PH, 1.5, y0, 3.3, 4.4, 1.9, "brick", SH_BRICK, frame=TURQ, frame2=COBALT)
    add_part(m, pp, dx=PX, dz=hz + 0.55)
    m.prism(rect2(PX - PW / 2 - 0.3, hz, PX + PW / 2 + 0.3, hz + 0.9), 0.0, y0, "limestone", srgb(196, 186, 168))
    # main dome over the ziyaratkhana (behind the portal), lower dome over the tomb chamber
    drum(m, PX, -0.2, H, 2.7, 1.8, 12)
    brick_dome(m, PX, -0.2, H + 2.25, 2.65)
    drum(m, 3.9, 0.0, H, 2.2, 0.9, 8, win=False)
    brick_dome(m, 3.9, 0.0, H + 1.35, 2.15, h=1.1)
    finial(m, PX, -0.2, H + 2.25 + 2.65 * 1.18 - 0.1, 0.55)
    m.col += [(-hx - 0.3, 0.0, -hz - 0.3, hx + 0.3, H, hz + 0.3), (PX - PW / 2, y0, hz - 1.4, PX - 1.6, PH, hz + 0.6), (PX + 1.6, y0, hz - 1.4, PX + PW / 2, PH, hz + 0.6)]
    return [m]


def build_kaldirgochbiy():
    """Kaldirgochbiy (Qaldirg'ochbiy) mausoleum, XV c.: a square brick chamber with a modest portal and the
    rare pyramidal tent roof laid in stepped brick courses."""
    m = L("kaldirgochbiy")
    hx, hz, y0, H = 4.85, 3.7, 0.4, 6.6
    m.prism(rect2(-hx - 0.3, -hz - 0.3, hx + 0.3, hz + 0.3), 0.0, y0, "limestone", srgb(196, 186, 168))
    PW, PH = 5.6, 8.6

    def side(si, W):
        if si == 0:
            return mz_side(W, y0, H, [], gaps=[(-PW / 2, PW / 2)])
        return mz_side(W, y0, H, niche_row(W, 3, 1.25, y0 + 1.0, y0 + 3.5, 0.85, 0.9))
    mz_walls(m, hx, hz, y0, H, side)
    pp = pishtaq(PW, PH, 1.2, y0, 2.9, 3.8, 1.6, "brick", SH_BRICK, frame=COBALT, frame2=TURQ, merlons=False)
    add_part(m, pp, dz=hz + 0.45)
    m.prism(rect2(-PW / 2 - 0.3, hz, PW / 2 + 0.3, hz + 1.3), 0.0, y0, "limestone", srgb(196, 186, 168))
    # stepped pyramid: 14 brick courses, each 0.42 m high and set back; dark mortar line under each
    n, rh = 14, 0.42
    a0, b0 = hx - 0.15, hz - 0.15
    for k in range(n):
        t = k / n
        a, b = a0 * (1 - t) + 0.35 * t, b0 * (1 - t) + 0.35 * t
        y = H + k * rh
        m.prism(rect2(-a, -b, a, b), y, y + rh, "brick", SH_BRICK if k % 2 == 0 else srgb(228, 218, 202), top=True)
        m.prism(rect2(-a - 0.03, -b - 0.03, a + 0.03, b + 0.03), y, y + 0.05, "brick", BRICK_D, top=False)
    yt = H + n * rh
    m.lathe(0.0, 0.0, [(0.34, 0.0), (0.3, 0.5), (0.0, 0.9)], 8, "brick", SH_BRICK, y0=yt)
    finial(m, 0.0, 0.0, yt + 0.8, 0.45)
    m.col += [(-hx - 0.3, 0.0, -hz - 0.3, hx + 0.3, H + n * rh * 0.6, hz + 0.3), (-PW / 2, y0, hz - 1.2, -1.45, PH, hz + 0.45), (1.45, y0, hz - 1.2, PW / 2, PH, hz + 0.45)]
    return [m]


def build_yunusxon():
    """Yunus Khan mausoleum (late XV c.): a tall pishtaq with a deep niche, two-tier loggias (open arched
    niches) on the side facades, a cross-domed hall behind with a dome on a drum, corner guldastas."""
    m = L("yunusxon")
    hx, hz, y0, H = 6.3, 6.2, 0.5, 9.4
    m.prism(rect2(-hx - 0.3, -hz - 0.3, hx + 0.3, hz + 0.3), 0.0, y0, "limestone", srgb(196, 186, 168))
    PW, PH = 9.6, 14.2

    def side(si, W):
        if si == 0:
            return mz_side(W, y0, H, [], gaps=[(-PW / 2, PW / 2)], band=[TURQ, WHITE])
        if si == 2:
            return mz_side(W, y0, H, niche_row(W, 3, 2.2, y0 + 1.0, y0 + 5.0, 1.4, 1.2), band=[TURQ, WHITE])
        p1 = mz_side(W, y0, H, niche_row(W, 3, 2.2, y0 + 0.9, y0 + 3.2, 1.2, 1.0) + niche_row(W, 3, 2.2, y0 + 5.0, y0 + 6.6, 1.1, 1.0),
                     deep=1.3, band=[TURQ, WHITE])
        return p1
    mz_walls(m, hx, hz, y0, H, side)
    pp = pishtaq(PW, PH, 2.6, y0, 5.2, 6.6, 2.7, "brick", SH_BRICK, frame=COBALT, frame2=TURQ)
    add_part(m, pp, dz=hz + 0.9)
    m.prism(rect2(-PW / 2 - 0.3, hz, PW / 2 + 0.3, hz + 2.0), 0.0, y0, "limestone", srgb(196, 186, 168))
    for k in range(2):
        m.prism(rect2(-2.4, hz + 2.0, 2.4, hz + 2.0 + 0.35 * (k + 1)), 0.0, y0 - 0.17 * (k + 1), "limestone", srgb(196, 186, 168))
    drum(m, 0.0, -1.0, H, 4.1, 2.4, 16)
    brick_dome(m, 0.0, -1.0, H + 2.85, 4.0, seg=32, h=1.12)
    finial(m, 0.0, -1.0, H + 2.85 + 4.0 * 1.12 - 0.1, 0.7)
    for sx in (-1, 1):
        guldasta(m, sx * (hx - 0.1), -hz + 0.1, H + 2.6, 0.65, "brick", SH_BRICK, TURQ)
    m.col += [(-hx - 0.3, 0.0, -hz - 0.3, hx + 0.3, H, hz + 0.3), (-PW / 2, y0, hz - 2.2, -2.8, PH, hz + 0.9), (2.8, y0, hz - 2.2, PW / 2, PH, hz + 0.9)]
    return [m]


# ------------------------------------------------------------------ Chorsu bazaar (1980s domed market)

CH_WALL = srgb(236, 226, 206)     # cream ganch facing
CH_BLUE = srgb(28, 92, 168)       # dome field
CH_TURQ = srgb(40, 170, 186)
CH_PALE = srgb(170, 214, 230)


def girih_dome(m, cx, cz, y, R, H, ribs=32, rings=10):
    """Shallow ribbed dome with a tile pattern: cobalt field, turquoise/pale diamonds stepping
    between the ribs (girih-like), thin white rib lines standing proud, a gold collar ring."""
    seg = ribs * 2
    prof = []
    for k in range(rings + 1):
        t = k / rings
        a = t * math.pi / 2
        prof.append((R * math.cos(a) ** 0.92 if k < rings else 0.0, H * math.sin(a)))
    pts = lambda r, h, i: (cx + r * math.cos(2 * math.pi * i / seg), y + h, cz + r * math.sin(2 * math.pi * i / seg))
    m.hpoly([(cx + R * 1.01 * math.cos(2 * math.pi * i / seg), cz + R * 1.01 * math.sin(2 * math.pi * i / seg)) for i in range(seg)], y + 0.01, "glazed", CH_BLUE, up=False)
    for k in range(rings):
        (r0, h0), (r1, h1) = prof[k], prof[k + 1]
        for i in range(seg):
            j = (i + 1) % seg
            rib = i // 2
            cell = (rib + k) % 4
            col = CH_BLUE if cell in (0, 2) else (CH_TURQ if cell == 1 else CH_PALE)
            if k == 0:
                col = CH_TURQ
            if r1 < 1e-4:
                m.spoly([pts(r0, h0, j), pts(r0, h0, i), pts(0, h1, i)], "glazed", col)
            else:
                m.spoly([pts(r0, h0, j), pts(r0, h0, i), pts(r1, h1, i), pts(r1, h1, j)], "glazed", col)
    # white rib lines: thin strips just above the surface along each rib
    for rib in range(ribs):
        i = rib * 2
        a = 2 * math.pi * i / seg
        da = 0.012
        for k in range(rings - 1):
            (r0, h0), (r1, h1) = prof[k], prof[k + 1]
            q = []
            for (rr, hh, aa) in ((r0 * 1.006, h0 + 0.03, a - da), (r0 * 1.006, h0 + 0.03, a + da), (r1 * 1.006, h1 + 0.03, a + da), (r1 * 1.006, h1 + 0.03, a - da)):
                q.append((cx + rr * math.cos(aa), y + hh, cz + rr * math.sin(aa)))
            m.poly(q[::-1], "glazed", WHITE)
    return prof


def build_chorsu():
    """Chorsu bazaar (Azimov, Adylov et al., 1980s), from real photos: one great shallow-ish dome, nearly 90 m across,
    clad in pale aqua-green glazed tiles with a cobalt lace crown above every arch, thin white meridian ribs and a
    white oculus ring on top; the dome stands on a ring of sixteen tall pointed arches whose thick white concrete
    ribs bulge out of it like tongues, each arch filled with a mullioned glass wall over a low brick plinth;
    all on a granite podium with wide stairs. Front (+Z) = main stairs."""
    m = L("chorsu")
    N = 16                       # arches
    P = 1.6                      # podium top
    R = 44.0                     # dome / drum radius (90 m span)
    RP = R + 9.0                 # podium
    y0, H = P + 4.6, 29.0        # dome springing (pier tops) and rise
    w, ys, ah = 13.2, P + 3.2, 10.4     # arch opening: width at the glass plane, springing, arch height
    rw = 1.15                    # white rib width
    dg = R + 0.45                # glass plane distance from the centre
    df = dg + 1.5                # rib front plane
    WHITE_C = srgb(238, 234, 226)
    GRANITE = srgb(158, 152, 146)
    BRICK = srgb(176, 104, 78)
    FIELD = srgb(168, 214, 204)
    FIELD2 = srgb(190, 228, 220)
    COB = srgb(38, 78, 168)
    MID = srgb(86, 146, 204)

    def newell(p):
        nx = ny = nz = 0.0
        for i in range(len(p)):
            a, b = p[i], p[(i + 1) % len(p)]
            nx += (a[1] - b[1]) * (a[2] + b[2])
            ny += (a[2] - b[2]) * (a[0] + b[0])
            nz += (a[0] - b[0]) * (a[1] + b[1])
        return (nx, ny, nz)

    def opoly(mm, pts, mat, col, want, smooth=False):
        n = newell(pts)
        if n[0] * want[0] + n[1] * want[1] + n[2] * want[2] < 0:
            pts = pts[::-1]
        (mm.spoly if smooth else mm.poly)(pts, mat, col)

    def put(part, th, d0):
        n = (math.cos(th), math.sin(th))
        u = (math.sin(th), -math.cos(th))
        M = (n[0] * d0, n[1] * d0)
        place(m, part, (M[0] - u[0], M[1] - u[1]), (M[0] + u[0], M[1] + u[1]))

    def world(th, x, y, d):      # local arch frame (x across, d out from the centre) -> world, same as put()
        return (d * math.cos(th) + x * math.sin(th), y, d * math.sin(th) - x * math.cos(th))

    A_RISE = 0.92
    def rd(y):                   # dome radius at height y
        if y <= y0:
            return R
        s = min(1.0, (y - y0) / H)
        return R * max(0.0, math.cos(math.asin(s))) ** A_RISE

    # ---- podium: granite wall, paving, four wide stairs
    seg = 96
    ring = lambda r: [(r * math.cos(2 * math.pi * i / seg), r * math.sin(2 * math.pi * i / seg)) for i in range(seg)]
    m.lathe(0.0, 0.0, [(RP, 0.0), (RP, P)], seg, "limestone", GRANITE)
    m.hpoly(ring(RP), P, "steps", srgb(150, 146, 140))
    m.lathe(0.0, 0.0, [(RP + 0.05, P - 0.02), (RP + 0.05, P + 0.08)], seg, "limestone", srgb(130, 126, 120))
    SW, ns = 18.0, 10
    for k in range(4):
        th = math.pi / 2 + k * math.pi / 2
        part = L("tmp")
        for i in range(ns):
            z0 = -0.6 + i * 0.0
            zz = (ns - i) * 0.4
            part.box(-SW / 2, 0.0, -0.6, SW / 2, P * (i + 1) / ns, zz, "steps", srgb(156, 152, 146), skip=("back", "bottom"))
        for sx in (-1, 1):       # granite cheek walls and steel handrails
            part.prism(rect2(sx * SW / 2 - 0.35 if sx > 0 else -SW / 2 - 0.35, -0.6, sx * SW / 2 + 0.35 if sx > 0 else -SW / 2 + 0.35, ns * 0.4), 0.0, P + 0.1, "limestone", GRANITE)
        for hx in (-SW / 2 + 0.3, -SW / 6, SW / 6, SW / 2 - 0.3):
            for z in (0.4, 2.0, 3.6):
                hy = P * (1 - z / (ns * 0.4)) + 0.0
                part.box(hx - 0.03, hy, z - 0.03, hx + 0.03, hy + 0.95, z + 0.03, "rail_steel", srgb(190, 192, 196))
            part.box(hx - 0.035, P * 0.1 + 0.95, 0.2, hx + 0.035, P + 0.95, 3.9, "rail_steel", srgb(190, 192, 196))
        put(part, th, RP)

    # ---- drum behind the glass (white), piers between the arches
    m.lathe(0.0, 0.0, [(R, P), (R, y0 + 0.6)], N * 8, "plaster", WHITE_C)
    bay = 2 * math.pi / N
    half_pier = df * math.tan(bay / 2) - (w / 2 + rw) + 0.4
    for k in range(N):
        th = math.pi / 2 + (k + 0.5) * bay
        part = L("tmp")
        pw = max(0.8, half_pier)
        part.prism(rect2(-pw, -(df - R + 0.3), pw, 0.0), P, ys + 1.2, "plaster", WHITE_C)
        part.box(-pw - 0.15, P, -(df - R + 0.3), pw + 0.15, P + 0.5, 0.15, "limestone", GRANITE, skip=("back",))
        put(part, th, df)

    # ---- dome: per-face tile colours (lace crowns over the arches, medallion row, meridian ribs)
    sub = 16
    dseg = N * sub
    rings = 30
    a_top = math.asin(1.0 - 0.0)
    r_ocul = 5.6
    prof = []
    for j in range(rings + 1):
        s = (j / rings) * 0.999
        yy = y0 + H * s
        prof.append((rd(yy), yy))
    # stop at the oculus ring
    prof = [p for p in prof if p[0] >= r_ocul] + [(r_ocul, y0 + H * math.sin(math.acos((r_ocul / R) ** (1 / A_RISE))))]
    yt = prof[-1][1]

    def crown(u):                # lace crown top (fraction of rise) at arch-relative u in [-0.5, 0.5]
        return 0.25 + 0.13 * math.cos(math.pi * u) ** 2

    def tile(u, t, i, j):
        c = crown(u)
        if t < c - 0.045:
            return MID if ((i + j) % 3 == 0 and t > 0.05 and t < c - 0.08) else COB
        if t < c:
            return MID
        if t < c + 0.03:
            return WHITE_C
        u2 = (u * 2 + 0.5) % 1.0 - 0.5
        dm = abs(u2) * 6.5 + abs(t - 0.6) * 13
        if dm < 0.55:
            return COB
        if dm < 0.85:
            return MID
        if t > 0.9:
            return FIELD2
        return FIELD2 if (i * 7 + j * 3) % 11 == 0 else FIELD

    pts3 = lambda r, y, i: (r * math.cos(2 * math.pi * i / dseg + math.pi / 2 - bay / 2), y, r * math.sin(2 * math.pi * i / dseg + math.pi / 2 - bay / 2))
    for j in range(len(prof) - 1):
        (r0, h0), (r1, h1) = prof[j], prof[j + 1]
        t = ((h0 + h1) * 0.5 - y0) / H
        for i in range(dseg):
            ii = (i + 1) % dseg
            u = ((i % sub) + 0.5) / sub - 0.5
            m.spoly([pts3(r0, h0, ii), pts3(r0, h0, i), pts3(r1, h1, i), pts3(r1, h1, ii)], "glazed", tile(u, t, i, j))
    # thin white meridian ribs standing proud, from the crown tops to the oculus
    for q in range(N * 2):
        a = 2 * math.pi * q / (N * 2) + math.pi / 2 - bay / 2
        u = 0.5 if q % 2 == 0 else 0.0
        t0 = crown(u) + 0.03
        da = 0.09 / R
        pr = [(r, h) for (r, h) in prof if (h - y0) / H >= t0]
        for j in range(len(pr) - 1):
            (r0, h0), (r1, h1) = pr[j], pr[j + 1]
            q4 = []
            for (rr, hh, aa) in ((r0, h0, a - da * R / max(r0, 1)), (r0, h0, a + da * R / max(r0, 1)), (r1, h1, a + da * R / max(r1, 1)), (r1, h1, a - da * R / max(r1, 1))):
                q4.append(((rr + 0.06) * math.cos(aa), hh + 0.02, (rr + 0.06) * math.sin(aa)))
            opoly(m, q4, "plaster", WHITE_C, (math.cos(a), 0.5, math.sin(a)))

    # ---- oculus ring + skylight on top
    m.lathe(0.0, 0.0, [(r_ocul + 0.3, yt - 0.4), (r_ocul + 0.3, yt + 1.2), (r_ocul - 0.2, yt + 1.4)], 32, "plaster", WHITE_C)
    m.lathe(0.0, 0.0, [(r_ocul - 0.2, yt + 1.4), (r_ocul - 1.2, yt + 1.9), (0.0, yt + 2.3)], 32, "plastic_white", srgb(214, 224, 228), y0=0.0)

    # ---- arches: thick white ribs, glazed hood back into the dome, mullioned glass wall, brick plinth, doors
    nseg = 10
    def outline(ww, hh):
        cur = arch_curve(0.0, ww, ys, hh, nseg)
        return [(-ww / 2, P)] + cur + [(ww / 2, P)]
    inn = outline(w, ah)
    out = outline(w + 2 * rw, ah + rw * 1.35)

    def arch_y(x):               # inner arch curve height at x (for the glass panes)
        cur = arch_curve(0.0, w, ys, ah, nseg)
        for k in range(len(cur) - 1):
            (xa, ya), (xb, yb) = cur[k], cur[k + 1]
            if xa <= x <= xb:
                f = (x - xa) / max(1e-6, xb - xa)
                return ya + (yb - ya) * f
        return ys

    for k in range(N):
        th = math.pi / 2 + k * bay
        door = k % 4 == 0
        part = L("tmp")
        zf = df - dg
        # rib front face (strip between inner and outer outline)
        for i in range(len(inn) - 1):
            part.poly([(inn[i][0], inn[i][1], zf), (inn[i + 1][0], inn[i + 1][1], zf), (out[i + 1][0], out[i + 1][1], zf), (out[i][0], out[i][1], zf)][::-1], "plaster", WHITE_C)
        # soffit (reveal) along the inner outline down to the glass
        for i in range(len(inn) - 1):
            (xa, ya), (xb, yb) = inn[i], inn[i + 1]
            mx, my = (xa + xb) / 2, (ya + yb) / 2
            want = (-mx, (ys - my) if my > ys else 0.0, 0.0)
            if abs(want[0]) + abs(want[1]) < 1e-3:
                want = (0.0, -1.0, 0.0)
            opoly(part, [(xa, ya, zf), (xb, yb, zf), (xb, yb, -0.05), (xa, ya, -0.05)], "plaster", srgb(226, 222, 214), want)
        # outer side of the rib's legs, back to the drum
        for side in (0, len(out) - 2):
            (xa, ya), (xb, yb) = out[side], out[side + 1]
            opoly(part, [(xa, ya, zf), (xb, yb, zf), (xb, yb, -(dg - R) - 0.2), (xa, ya, -(dg - R) - 0.2)], "plaster", WHITE_C, (1.0 if xa > 0 else -1.0, 0.0, 0.0))
        # brick plinth and glass wall in panes <= 3.6 m, with aluminium mullions
        part.quad((-w / 2, P, 0.0), (w / 2, P, 0.0), (w / 2, P + 1.0, 0.0), (-w / 2, P + 1.0, 0.0), "brick", BRICK)
        part.box(-w / 2, P + 1.0, -0.1, w / 2, P + 1.12, 0.12, "aluminium", srgb(200, 202, 206), skip=("back",))
        nc = 8
        cw = w / nc
        gb = P + 1.12
        if door:                 # entrance: four double glass doors under a steel canopy, no plinth there
            part.quad((-cw * 2, P, 0.02), (cw * 2, P, 0.02), (cw * 2, P + 1.12, 0.02), (-cw * 2, P + 1.12, 0.02), "door_steel", srgb(70, 74, 80))
            for c in range(-2, 2):
                part.glass(c * cw + 0.08, P, (c + 1) * cw - 0.08, P + 2.6, 0.06, kit.GLASS_SHOP, 0.2 + c * 0.13)
            part.box(-cw * 2.4, P + 2.9, 0.0, cw * 2.4, P + 3.15, 1.6, "door_steel", srgb(60, 64, 70))
        rows = [gb, gb + 2.4, gb + 4.8, gb + 7.2, gb + 9.6, gb + 12.0]
        for c in range(nc):
            xa, xb = -w / 2 + c * cw, -w / 2 + (c + 1) * cw
            ta, tb = arch_y(xa + 0.001), arch_y(xb - 0.001)
            for r in range(len(rows) - 1):
                ya_, yb_ = rows[r], rows[r + 1]
                if door and -2 <= c - nc // 2 < 2 and ya_ < P + 2.7:
                    ya_ = P + 2.9
                    if ya_ >= yb_:
                        continue
                if ya_ >= max(ta, tb) - 0.05:
                    continue
                y1a, y1b = min(yb_, ta), min(yb_, tb)
                hh = max(y1a, y1b) - ya_
                part.poly([(xa, ya_, 0.0), (xb, ya_, 0.0), (xb, y1b, 0.0), (xa, y1a, 0.0)], "glass",
                          (cw / 4.0, max(0.3, hh) / 4.0, (k * 0.173 + c * 0.071 + r * 0.31) % 1.0, GLASS_HALL),
                          uvs=[(0, 0), (1, 0), (1, (y1b - ya_) / max(0.01, hh)), (0, (y1a - ya_) / max(0.01, hh))])
        for c in range(1, nc):   # mullions
            x = -w / 2 + c * cw
            part.box(x - 0.05, gb, 0.0, x + 0.05, arch_y(x) - 0.02, 0.14, "aluminium", srgb(205, 207, 210), skip=("back", "top", "bottom"))
        for r in rows[1:]:       # transoms
            xs_ = [x for x in [-w / 2 + c * cw for c in range(nc + 1)] if arch_y(x) > r + 0.05]
            if len(xs_) >= 2:
                part.box(xs_[0], r - 0.05, 0.0, xs_[-1], r + 0.05, 0.14, "aluminium", srgb(205, 207, 210), skip=("back", "left", "right"))
        put(part, th, dg)
        # glazed hood: from the rib's outer edge (front plane) up and back into the dome surface
        for i in range(1, len(out) - 2):
            (xa, ya), (xb, yb) = out[i], out[i + 1]
            def back(x, y):
                yh = max(y + 1.4, y0 + 0.4)
                ph = math.atan2(-x, df)          # world angle offset of this point
                rr = rd(yh) - 0.25
                wp = world(th, x, y, df)
                ang = math.atan2(wp[2], wp[0])
                return (rr * math.cos(ang), yh, rr * math.sin(ang))
            A0, B0 = world(th, xa, ya, df), world(th, xb, yb, df)
            A1, B1 = back(xa, ya), back(xb, yb)
            tcol = COB if (ya + yb) / 2 < ys + ah * 0.85 else MID
            opoly(m, [A0, B0, B1, A1], "glazed", tcol, (math.cos(th), 0.9, math.sin(th)))
        # small rib cap where the white rib meets the hood (a lip, reads as the bulging tongue edge)
        for i in range(1, len(out) - 2):
            (xa, ya), (xb, yb) = out[i], out[i + 1]
            A0, B0 = world(th, xa, ya, df), world(th, xb, yb, df)
            A1, B1 = world(th, xa, ya + 0.35, df - 0.6), world(th, xb, yb + 0.35, df - 0.6)
            opoly(m, [A0, B0, B1, A1], "plaster", WHITE_C, (math.cos(th), 1.0, math.sin(th)))

    # collision: podium + dome core
    m.col += [(-RP, 0.0, -RP * 0.42, RP, P, RP * 0.42), (-RP * 0.42, 0.0, -RP, RP * 0.42, P, RP), (-RP * 0.72, 0.0, -RP * 0.72, RP * 0.72, P, RP * 0.72)]
    m.col += [(-R, 0.0, -R * 0.4, R, y0 + 8.0, R * 0.4), (-R * 0.4, 0.0, -R, R * 0.4, y0 + 8.0, R), (-R * 0.72, 0.0, -R * 0.72, R * 0.72, y0 + 8.0, R * 0.72), (-R * 0.6, y0, -R * 0.6, R * 0.6, y0 + H * 0.8, R * 0.6)]
    return [m]


# ------------------------------------------------------------------ Amir Temur statue (Temur on horseback)

BRONZE = srgb(168, 128, 84)   # on the brushed "aluminium" region (metal 0.85, rough ~0.4)
GRANITE = srgb(120, 96, 88)


def loft(m, path, mat, col, seg=12, cap0=True, cap1=True):
    """Smooth tube through cross sections: path = [((x, y, z), rx, ry)]. rx across the side vector
    (horizontal, perpendicular to the path), ry along the 'up' of the section."""
    rings = []
    n = len(path)
    for k in range(n):
        p = path[k][0]
        q0 = path[max(0, k - 1)][0]
        q1 = path[min(n - 1, k + 1)][0]
        t = [q1[i] - q0[i] for i in range(3)]
        tl = math.sqrt(sum(c * c for c in t)) or 1.0
        t = [c / tl for c in t]
        up = (0.0, 1.0, 0.0) if abs(t[1]) < 0.9 else (0.0, 0.0, 1.0)
        sx = [up[1] * t[2] - up[2] * t[1], up[2] * t[0] - up[0] * t[2], up[0] * t[1] - up[1] * t[0]]
        sl = math.sqrt(sum(c * c for c in sx)) or 1.0
        sx = [c / sl for c in sx]
        u = [t[1] * sx[2] - t[2] * sx[1], t[2] * sx[0] - t[0] * sx[2], t[0] * sx[1] - t[1] * sx[0]]
        rx, ry = path[k][1], path[k][2]
        rings.append([tuple(p[i] + sx[i] * rx * math.cos(2 * math.pi * j / seg) + u[i] * ry * math.sin(2 * math.pi * j / seg) for i in range(3)) for j in range(seg)])
    for k in range(n - 1):
        A, B = rings[k], rings[k + 1]
        for j in range(seg):
            jj = (j + 1) % seg
            m.spoly([A[j], A[jj], B[jj], B[j]], mat, col)
    if cap0:
        c = path[0][0]
        for j in range(seg):
            m.spoly([c, rings[0][(j + 1) % seg], rings[0][j]], mat, col)
    if cap1:
        c = path[-1][0]
        for j in range(seg):
            m.spoly([c, rings[-1][j], rings[-1][(j + 1) % seg]], mat, col)


def ellipsoid(m, c, rx, ry, rz, mat, col, seg=12, rings=8):
    pts = []
    for k in range(rings + 1):
        v = math.pi * k / rings - math.pi / 2
        pts.append([(c[0] + rx * math.cos(v) * math.cos(2 * math.pi * j / seg), c[1] + ry * math.sin(v), c[2] + rz * math.cos(v) * math.sin(2 * math.pi * j / seg)) for j in range(seg)])
    for k in range(rings):
        for j in range(seg):
            jj = (j + 1) % seg
            m.spoly([pts[k][j], pts[k + 1][j], pts[k + 1][jj], pts[k][jj]], mat, col)


def build_amir_temur():
    """Amir Temur on horseback on a tiered granite pedestal: the horse steps forward with the right
    foreleg raised, the rider sits upright in a long cloak and crown, right hand stretched forward,
    left hand on the reins, sword at the hip. Modelled as smooth lofted sections (no boxes)."""
    m = L("amir_temur")
    # pedestal: plinth steps, main block with panels, cornice
    m.prism(rect2(-4.4, -6.8, 4.4, 6.8), 0.0, 0.35, "limestone", srgb(176, 168, 156))
    m.prism(rect2(-3.8, -6.2, 3.8, 6.2), 0.35, 0.8, "marble", GRANITE)
    m.prism(rect2(-2.9, -5.2, 2.9, 5.2), 0.8, 4.2, "marble", GRANITE)
    m.prism(rect2(-3.2, -5.5, 3.2, 5.5), 4.2, 4.6, "marble", GRANITE)
    for (x0, z0, x1, z1, face) in ((-2.0, 5.2, 2.0, 5.2, "f"), (-2.0, -5.2, 2.0, -5.2, "b")):
        z = z0 + (0.03 if face == "f" else -0.03)
        q = [(x0, 1.4, z), (x1, 1.4, z), (x1, 3.6, z), (x0, 3.6, z)]
        m.poly(q if face == "f" else q[::-1], "marble", srgb(96, 76, 70))
    m.box(-1.5, 2.2, 5.2, 1.5, 3.0, 5.26, "gold", WHITE)      # inscription plate
    S = 2.6                        # heroic scale of the bronze group (about 2.5x life)
    Y = 4.6
    DZ = -0.28                     # centre the group (hind hooves to raised fore hoof) on the pedestal

    def P(x, y, z):
        return (x * S, Y + y * S, (z + DZ) * S)

    def lp(pts, seg=12, c0=True, c1=True):
        loft(m, [(P(*p), rx * S, ry * S) for (p, rx, ry) in pts], "aluminium", BRONZE, seg, c0, c1)
    # horse body (barrel), chest and rump
    lp([((0, 1.32, -1.0), 0.16, 0.18), ((0, 1.3, -0.88), 0.3, 0.34), ((0, 1.27, -0.55), 0.36, 0.41), ((0, 1.22, -0.1), 0.34, 0.40),
        ((0, 1.25, 0.35), 0.33, 0.41), ((0, 1.3, 0.72), 0.3, 0.38), ((0, 1.36, 0.95), 0.2, 0.28), ((0, 1.4, 1.02), 0.08, 0.1)], 14)
    # neck, arched and raised; head bowed slightly
    lp([((0, 1.42, 0.82), 0.2, 0.3), ((0, 1.72, 1.02), 0.16, 0.26), ((0, 2.02, 1.17), 0.13, 0.2), ((0, 2.22, 1.26), 0.12, 0.16)], 12, False, False)
    lp([((0, 2.3, 1.22), 0.11, 0.13), ((0, 2.2, 1.42), 0.1, 0.12), ((0, 2.03, 1.62), 0.08, 0.1), ((0, 1.92, 1.74), 0.07, 0.08), ((0, 1.88, 1.78), 0.04, 0.05)], 10)
    for sx in (-1, 1):
        lp([((sx * 0.06, 2.36, 1.2), 0.03, 0.025), ((sx * 0.07, 2.5, 1.17), 0.015, 0.012)], 6)       # ears
    # mane: a ridge along the top of the neck
    lp([((0, 1.7, 0.86), 0.03, 0.05), ((0, 2.0, 1.0), 0.035, 0.07), ((0, 2.3, 1.14), 0.03, 0.05)], 6)
    # legs: hind pair planted, left fore planted, right fore raised and bent
    for sx in (-1, 1):
        lp([((sx * 0.19, 1.22, -0.72), 0.16, 0.2), ((sx * 0.2, 0.86, -0.82), 0.1, 0.12), ((sx * 0.2, 0.56, -0.92), 0.06, 0.07), ((sx * 0.2, 0.3, -0.86), 0.045, 0.05), ((sx * 0.2, 0.08, -0.82), 0.05, 0.05), ((sx * 0.2, 0.0, -0.8), 0.07, 0.06)], 10)
    lp([((-0.17, 1.12, 0.74), 0.12, 0.15), ((-0.17, 0.8, 0.78), 0.07, 0.08), ((-0.17, 0.52, 0.8), 0.055, 0.06), ((-0.17, 0.1, 0.82), 0.045, 0.05), ((-0.17, 0.0, 0.84), 0.065, 0.06)], 10)
    lp([((0.17, 1.12, 0.74), 0.12, 0.15), ((0.18, 0.86, 0.92), 0.07, 0.08), ((0.18, 0.78, 1.12), 0.055, 0.06), ((0.18, 0.5, 1.08), 0.045, 0.05), ((0.18, 0.42, 1.04), 0.06, 0.055)], 10)
    # tail
    lp([((0, 1.4, -1.0), 0.07, 0.08), ((0, 1.2, -1.18), 0.09, 0.07), ((0, 0.85, -1.22), 0.08, 0.05), ((0, 0.5, -1.14), 0.04, 0.03)], 8)
    # saddle cloth draped over the barrel
    lp([((0, 1.48, -0.25), 0.39, 0.32), ((0, 1.47, 0.0), 0.4, 0.33), ((0, 1.48, 0.28), 0.39, 0.32)], 14, True, True)
    # rider: hips, torso, shoulders, head with crown
    lp([((0, 1.72, -0.02), 0.2, 0.15), ((0, 1.98, 0.0), 0.19, 0.13), ((0, 2.25, 0.02), 0.22, 0.14), ((0, 2.42, 0.03), 0.24, 0.13), ((0, 2.5, 0.03), 0.12, 0.08)], 12)
    ellipsoid(m, P(0, 2.66, 0.05), 0.105 * S, 0.13 * S, 0.11 * S, "aluminium", BRONZE)
    lp([((0, 2.74, 0.05), 0.115, 0.115), ((0, 2.86, 0.05), 0.1, 0.1), ((0, 2.98, 0.05), 0.03, 0.03)], 10)       # crown, pointed
    ellipsoid(m, P(0, 2.6, 0.12), 0.07 * S, 0.06 * S, 0.06 * S, "aluminium", BRONZE, 8, 6)                       # beard
    # cloak falling from the shoulders over the horse's croup
    lp([((0, 2.42, -0.06), 0.25, 0.06), ((0, 2.1, -0.22), 0.3, 0.06), ((0, 1.75, -0.42), 0.34, 0.05), ((0, 1.55, -0.6), 0.36, 0.04)], 12)
    # legs along the horse's sides, boots in stirrups
    for sx in (-1, 1):
        lp([((sx * 0.18, 1.74, 0.0), 0.09, 0.1), ((sx * 0.33, 1.6, 0.28), 0.075, 0.08), ((sx * 0.38, 1.25, 0.24), 0.06, 0.06), ((sx * 0.39, 1.1, 0.3), 0.05, 0.05), ((sx * 0.39, 1.08, 0.38), 0.04, 0.035)], 10)
    # right arm raised forward, open hand; left arm low holding the reins
    lp([((0.24, 2.4, 0.04), 0.07, 0.07), ((0.32, 2.42, 0.35), 0.055, 0.055), ((0.36, 2.48, 0.66), 0.045, 0.045), ((0.37, 2.5, 0.78), 0.05, 0.02)], 10)
    lp([((-0.24, 2.38, 0.04), 0.07, 0.07), ((-0.3, 2.08, 0.2), 0.055, 0.055), ((-0.16, 1.92, 0.42), 0.045, 0.045), ((-0.1, 1.9, 0.5), 0.045, 0.04)], 10)
    lp([((-0.1, 1.9, 0.5), 0.012, 0.012), ((-0.06, 1.98, 1.1), 0.012, 0.012), ((0.0, 1.95, 1.62), 0.012, 0.012)], 5, False, False)    # reins
    lp([((-0.3, 1.78, 0.18), 0.02, 0.035), ((-0.36, 1.5, -0.35), 0.018, 0.03), ((-0.38, 1.32, -0.72), 0.012, 0.02)], 6)               # sword in scabbard
    m.ao = {}      # no baked AO: per-face-corner AO makes the smooth bronze look faceted
    m.col += [(-4.4, 0.0, -6.8, 4.4, 4.6, 6.8), (-0.5 * S, 4.6, (-1.25 + DZ) * S, 0.5 * S, 4.6 + 3.0 * S, (1.8 + DZ) * S)]
    return [m]



# ------------------------------------------------------------------ Baroqxon madrasasi (XVI asr), Hazrati Imom maydoni

BK_FIELD = srgb(52, 84, 150)      # Barakxon mosaic field (blue)
BK_SPAN = srgb(176, 150, 92)      # ochre floral spandrel
BK_DRUM = srgb(44, 78, 146)       # cobalt mosaic drums


def bk_lozenges(part, x0, y0, x1, y1, z):
    """Tall pier panel: blue field, white frame lines and stacked pink/white/blue lozenge medallions."""
    part.quad((x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z), "glazed", BK_FIELD)
    for xx in (x0 + 0.12, x1 - 0.22):
        part.quad((xx, y0, z + 0.01), (xx + 0.1, y0, z + 0.01), (xx + 0.1, y1, z + 0.01), (xx, y1, z + 0.01), "glazed", WHITE)
    cx, w = (x0 + x1) / 2, (x1 - x0) * 0.42
    n = max(1, int((y1 - y0) / (w * 2.6)))
    hh = (y1 - y0) / n
    for i in range(n):
        cy = y0 + (i + 0.5) * hh
        for (k, col) in ((1.0, WHITE), (0.82, srgb(196, 92, 112)), (0.5, srgb(240, 214, 220)), (0.25, TURQ)):
            part.poly([(cx, cy - hh * 0.46 * k, z + 0.02 + k * 0.0), (cx + w * k, cy, z + 0.02), (cx, cy + hh * 0.46 * k, z + 0.02), (cx - w * k, cy, z + 0.02)], "glazed", col)
            z += 0.004


def build_barakxon():
    """Barak-Khan madrasa: long one-storey buff-brick front of hujra niches with glazed spandrels, a tall
    pishtaq covered in blue-white mosaic facing Hast Imam square, corner guldastas, an inner courtyard
    with a hovuz, the turquoise ribbed dome of the Suyunij-khan khanaka on one front corner and a plain
    brick dome on the other. Fits the real OSM footprint (67 x 43 m, relation r1553869)."""
    m = L("barakxon")
    BX, BZ = 32.4, 20.4
    H = 8.6
    m.prism(rect2(-BX - 0.5, -BZ - 0.5, BX + 0.5, BZ + 0.5), 0.0, 0.45, "steps", (0.75, 0.7, 0.62, 0))
    y0 = 0.45
    sides = [((-BX, BZ), (BX, BZ)), ((BX, BZ), (BX, -BZ)), ((BX, -BZ), (-BX, -BZ)), ((-BX, -BZ), (-BX, BZ))]
    PW = 20.0
    for si, (A, B) in enumerate(sides):
        W = math.dist(A, B)
        part = L("tmp")
        lim = W / 2 - 2.6
        if si == 0:
            ar = []
            n = 5
            for sd in (-1, 1):
                for i in range(n):
                    cx = sd * (PW / 2 + 1.0 + (lim - PW / 2 - 1.0) * (i + 0.5) / n)
                    ar.append((cx, 2.3, y0 + 0.5, y0 + 4.1, 1.3))
            for (xa, xb, sg) in ((-W / 2, -PW / 2 + 0.3, -1), (PW / 2 - 0.3, W / 2, 1)):
                arch_wall(part, xa, xb, y0, H - 1.3, 0.0, [a for a in ar if a[0] * sg > 0], "brick", WHITE, 1.1, None, back="door")
            for (cx, w, yb, ys, ah) in ar:
                girih_panel(part, cx - w / 2 - 0.25, ys + ah + 0.2, cx + w / 2 + 0.25, H - 1.55, 0.02, BK_FIELD, HI_LATT, 0.42)
        else:
            ar = []
            n = int(W // 5.5)
            for i in range(n):
                cx = -lim + 2 * lim * (i + 0.5) / n
                ar.append((cx, 1.3, y0 + 4.4, y0 + 5.8, 0.7))
            arch_wall(part, -W / 2, W / 2, y0, H - 1.3, 0.0, ar, "brick", WHITE, 0.5, None, back=True)
        part.quad((-W / 2, H - 1.3, 0.0), (W / 2, H - 1.3, 0.0), (W / 2, H - 0.5, 0.0), (-W / 2, H - 0.5, 0.0), "brick", WHITE)
        tile_diamonds(part, -W / 2 + 0.5, H - 1.3, W / 2 - 0.5, H - 0.5, 0.02, [TURQ, WHITE, COBALT], 0.28, 0.85, vertical=False)
        part.box(-W / 2 - 0.2, H - 0.5, -0.2, W / 2 + 0.2, H, 0.25, "brick", WHITE, skip=("back",))
        place(m, part, A, B)
    CX, CZ = 17.5, 10.5
    RC = (0.72, 0.66, 0.58, 0)
    m.hpoly([(-BX, BZ), (BX, BZ), (BX, CZ), (-BX, CZ)], H, "steps", RC)
    m.hpoly([(-BX, -CZ), (BX, -CZ), (BX, -BZ), (-BX, -BZ)], H, "steps", RC)
    m.hpoly([(-BX, CZ), (-CX, CZ), (-CX, -CZ), (-BX, -CZ)], H, "steps", RC)
    m.hpoly([(CX, CZ), (BX, CZ), (BX, -CZ), (CX, -CZ)], H, "steps", RC)
    inner = [((CX, CZ), (-CX, CZ)), ((-CX, CZ), (-CX, -CZ)), ((-CX, -CZ), (CX, -CZ)), ((CX, -CZ), (CX, CZ))]
    for (A, B) in inner:
        W = math.dist(A, B)
        part = L("tmp")
        ar = []
        n = int(W // 3.5)
        for i in range(n):
            cx = -W / 2 + W * (i + 0.5) / n
            if abs(cx) < 3.0:
                continue
            ar.append((cx, 2.1, y0, y0 + 3.2, 1.2))
        arch_wall(part, -W / 2, W / 2, y0, H, 0.0, ar, "brick", WHITE, 1.3, None, back="door")
        place(m, part, A, B)
        mid = ((A[0] + B[0]) / 2, (A[1] + B[1]) / 2)
        ux, uz = (B[0] - A[0]) / W, (B[1] - A[1]) / W
        pp = pishtaq(6.0, H + 2.2, 2.2, y0, 4.2, 5.6, 2.4, "brick", WHITE, merlons=False)
        place(m, pp, (mid[0] - ux * 3.0, mid[1] - uz * 3.0), (mid[0] + ux * 3.0, mid[1] + uz * 3.0))
    # courtyard: brick paving, hovuz, two mulberry-shaded beds (trees come from the map)
    m.hpoly([(-CX, CZ), (CX, CZ), (CX, -CZ), (-CX, -CZ)], y0 + 0.02, "steps", (0.82, 0.76, 0.66, 0))
    m.prism(rect2(-2.6, -2.6, 2.6, 2.6), y0, y0 + 0.4, "marble")
    m.hpoly([(-2.2, 2.2), (2.2, 2.2), (2.2, -2.2), (-2.2, -2.2)], y0 + 0.3, "glazed", srgb(40, 110, 130))
    for sx in (-1, 1):
        m.prism(rect2(sx * 9.0 - 2.0, -2.0, sx * 9.0 + 2.0, 2.0), y0, y0 + 0.35, "brick", srgb(200, 186, 166))
        m.hpoly([(sx * 9.0 - 1.7, 1.7), (sx * 9.0 + 1.7, 1.7), (sx * 9.0 + 1.7, -1.7), (sx * 9.0 - 1.7, -1.7)], y0 + 0.33, "bitumen", srgb(150, 120, 90))
    # main portal (real photos): flat top, calligraphy band, polychrome lozenge panels up both piers,
    # a floral spandrel and a lattice window deep in the niche
    PH = 21.5
    pp = pishtaq(PW, PH, 3.6, y0, 9.0, 9.4, 4.8, "brick", WHITE, frame=BK_FIELD, frame2=TURQ, merlons=False)
    callig_band(pp, -PW / 2 + 1.4, PH - 2.9, PW / 2 - 1.4, PH - 1.1, 0.05, 31)
    for sx in (-1, 1):
        xa, xb = sorted((sx * 5.6, sx * (PW / 2 - 1.5)))
        bk_lozenges(pp, xa, y0 + 1.2, xb, PH - 3.6, 0.05)
        xs0, xs1 = sorted((sx * 5.0, sx * 0.9))
        girih_panel(pp, xs0, y0 + 9.4 + 5.0, xs1, PH - 3.6, 0.05, BK_SPAN, srgb(214, 200, 150), 0.5)
    pp.quad((-PW / 2, y0, 0.05), (PW / 2, y0, 0.05), (PW / 2, y0 + 0.7, 0.05), (-PW / 2, y0 + 0.7, 0.05), "brick", srgb(210, 196, 172))
    add_part(m, pp, dz=BZ + 1.2)
    # smooth turquoise domes on tall mosaic drums behind the front: Suyunij-khan khanaka (left), two halls (right)
    for (cx, cz, R) in ((-20.0, BZ - 6.0, 3.6), (13.6, BZ - 6.5, 3.4), (22.0, BZ - 6.0, 3.8)):
        m.prism(sq(cx, cz, R + 1.3), H, H + 1.4, "brick")
        m.lathe(cx, cz, [(R * 1.02, H + 1.4), (R * 1.02, H + 1.7)], 24, "brick", WHITE)
        m.lathe(cx, cz, [(R, H + 1.7), (R, H + 4.4)], 24, "glazed", BK_DRUM)
        for k in range(12):
            a0 = 2 * math.pi * (k + 0.5) / 12
            px, pz = cx + R * 1.01 * math.cos(a0), cz + R * 1.01 * math.sin(a0)
            m.box(px - 0.18, H + 2.3, pz - 0.18, px + 0.18, H + 3.8, pz + 0.18, "glazed", TURQ)
        m.lathe(cx, cz, [(R * 1.03, H + 4.4), (R * 1.03, H + 4.8)], 24, "glazed", WHITE)
        yb = H + 4.8
        m.hpoly([(cx + R * 1.03 * math.cos(2 * math.pi * i / 24), cz + R * 1.03 * math.sin(2 * math.pi * i / 24)) for i in range(24)], yb, "brick", WHITE, up=False)
        m.lathe(cx, cz, [(R * 1.03, 0), (R * 1.07, R * 0.3), (R * 1.0, R * 0.66), (R * 0.82, R * 0.95), (R * 0.54, R * 1.18), (R * 0.25, R * 1.33), (0.0, R * 1.4)],
                28, "glazed", HI_DOME, y0=yb)
        finial(m, cx, cz, yb + R * 1.36, 0.75)
    m.col += [(-BX, 0, -BZ, BX, H, -CZ), (-BX, 0, CZ, BX, H, BZ), (-BX, 0, -CZ, -CX, H, CZ), (CX, 0, -CZ, BX, H, CZ),
              (-PW / 2, 0, BZ, -4.0, 17.5, BZ + 1.2), (4.0, 0, BZ, PW / 2, 17.5, BZ + 1.2)]
    return [m]


# ------------------------------------------------------------------ Hast Imom maydoni: Mo'yi Muborak, Tilla Shayx, Qaffol Shoshiy

def build_muyi_muborak():
    """Mo'yi Muborak madrasa (XVI c., keeps the Osman Quran): small one-storey buff-brick block, a portal with
    a cobalt-turquoise frame facing the square, blind hujra niches, one brick dome over the library hall."""
    m = L("muyi_muborak")
    hx, hz, y0, H = 12.4, 9.6, 0.45, 7.0
    m.prism(rect2(-hx - 0.3, -hz - 0.3, hx + 0.3, hz + 0.3), 0.0, y0, "limestone", srgb(196, 186, 168))
    PW, PH = 7.4, 11.2

    def side(si, W):
        if si == 0:
            return mz_side(W, y0, H, niche_row(W, 6, 1.5, y0 + 0.7, y0 + 3.6, 1.0), gaps=[(-PW / 2, PW / 2)], band=[TURQ, WHITE])
        return mz_side(W, y0, H, niche_row(W, 4 if si % 2 == 0 else 3, 1.2, y0 + 1.0, y0 + 3.4, 0.8))
    mz_walls(m, hx, hz, y0, H, side)
    pp = pishtaq(PW, PH, 1.4, y0, 3.8, 4.8, 2.0, "brick", SH_BRICK, frame=COBALT, frame2=TURQ)
    add_part(m, pp, dz=hz + 0.5)
    m.prism(rect2(-PW / 2 - 0.3, hz, PW / 2 + 0.3, hz + 1.0), 0.0, y0, "limestone", srgb(196, 186, 168))
    for sx in (-1, 1):
        guldasta(m, sx * (hx + 0.25), hz + 0.25, 9.0, 0.9, col=SH_BRICK)
    drum(m, 0.0, -2.2, H, 3.6, 1.6, 12)
    brick_dome(m, 0.0, -2.2, H + 2.05, 3.55)
    finial(m, 0.0, -2.2, H + 2.05 + 3.55 * 1.18 - 0.1, 0.6)
    m.col += [(-hx - 0.3, 0.0, -hz - 0.3, hx + 0.3, H, hz + 0.3), (-PW / 2, y0, hz - 1.0, -1.9, PH, hz + 0.5), (1.9, y0, hz - 1.0, PW / 2, PH, hz + 0.5)]
    return [m]


MF_WOOD = srgb(176, 124, 74)     # Muslim Board galleries: honey-coloured carved wood (not Hazrati Imom's dark red-brown)


def build_muftiyat():
    """Muslim Board of Uzbekistan (O'zbekiston musulmonlari idorasi, Hast Imam, built 2007 by folk masters),
    from real photos: two-storey buff-brick block; the front to the square has a tiled portal in the middle
    and two-storey galleries of carved honey-coloured wooden columns either side, carved wooden lattice
    windows behind; plain sides with two rows of arched windows; flat roof behind a parapet."""
    m = L("muftiyat")
    hx, hz, y0 = 28.0, 13.2, 0.45
    F2, H = 5.6, 11.0
    m.prism(rect2(-hx - 0.4, -hz - 0.4, hx + 0.4, hz + 1.2), 0.0, y0, "limestone", srgb(196, 186, 168))
    GZ = 3.2                       # gallery depth: front wall stands this far behind the column line
    PW, PH = 12.0, 15.6

    def win_rows(W, n, deep, glass, lattice):
        part = L("tmp")
        ar1 = [(-W / 2 + 1.2 + (W - 2.4) * (i + 0.5) / n, 1.6, y0 + 0.9, y0 + 3.3, 0.9) for i in range(n)]
        ar2 = [(a[0], 1.5, F2 + 0.8, F2 + 3.1, 0.85) for a in ar1]
        arch_wall(part, -W / 2, W / 2, y0, F2, 0.0, ar1, "brick", SH_BRICK, deep, glass, lattice)
        arch_wall(part, -W / 2, W / 2, F2, H - 1.2, 0.0, ar2, "brick", SH_BRICK, deep, glass, lattice)
        part.box(-W / 2, F2 - 0.1, -0.2, W / 2, F2 + 0.15, 0.22, "brick", BRICK_D, skip=("back",))     # floor band
        part.quad((-W / 2, H - 1.2, 0.0), (W / 2, H - 1.2, 0.0), (W / 2, H - 0.5, 0.0), (-W / 2, H - 0.5, 0.0), "brick", SH_BRICK)
        tile_diamonds(part, -W / 2 + 0.5, H - 1.15, W / 2 - 0.5, H - 0.55, 0.02, [TURQ, WHITE, COBALT], 0.22, 0.9, vertical=False)
        c1 = 0.5 if DEEP else 0.25
        part.box(-W / 2 - 0.15, H - 0.5, -0.2, W / 2 + 0.15, H, c1, "brick", SH_BRICK, skip=("back",))
        return part

    # sides and back: two rows of glazed arched windows
    for si, (A, B) in enumerate([((hx, hz), (hx, -hz)), ((hx, -hz), (-hx, -hz)), ((-hx, -hz), (-hx, hz))]):
        W = math.dist(A, B)
        place(m, win_rows(W, max(3, int(W // 4.2)), 0.6, GLASS_HALL, True), A, B)
    # front wall behind the galleries (both halves), lattice windows
    zf = hz - GZ
    for sx in (-1, 1):
        xa, xb = sorted((sx * PW / 2, sx * hx))
        part = win_rows(xb - xa, int((xb - xa) // 3.6), 0.4, GLASS_HALL, True)
        place(m, part, (xa, zf), (xb, zf))
        # side return walls of the gallery
        xe = xb if sx > 0 else xa
        m.box(xe - 0.5 if sx > 0 else xe, y0, zf, xe if sx > 0 else xe + 0.5, H, hz + 0.3, "brick", SH_BRICK)
        # gallery floors, columns (two tiers), balustrade, ceilings and eaves
        m.hpoly(rect2(xa, zf, xb, hz), y0 + 0.01, "marble", srgb(206, 202, 194))
        n = int((xb - xa) // 3.0)
        for i in range(n + 1):
            x = xa + 0.5 + (xb - xa - 1.0) * i / n
            wood_column(m, x, hz - 0.35, y0, F2 - 0.3, 0.22, MF_WOOD, "marble")
            wood_column(m, x, hz - 0.35, F2 + 0.3, H - 1.4, 0.2, MF_WOOD, "limestone")
        m.box(xa, F2 - 0.3, zf, xb, F2 + 0.3, hz + 0.05, "wood_boards", MF_WOOD, skip=("back",))          # first-floor slab edge
        m.box(xa, F2 + 0.3, hz - 0.45, xb, F2 + 1.25, hz - 0.3, "wood_boards", srgb(150, 104, 62), skip=("back",))   # balustrade
        for i in range(int((xb - xa) / 0.35)):
            x = xa + 0.2 + i * 0.35
            m.box(x - 0.04, F2 + 0.3, hz - 0.42, x + 0.04, F2 + 1.2, hz - 0.33, "wood_boards", MF_WOOD)
        m.box(xa - 0.2, H - 1.4, zf, xb + 0.2, H - 0.8, hz + 0.6, "wood_boards", MF_WOOD, skip=("back",))   # eave beam
        for i in range(int((xb - xa) / 0.8)):
            x = xa + 0.4 + i * 0.8
            m.box(x - 0.09, H - 1.62, hz - 0.3, x + 0.09, H - 1.4, hz + 0.55, "wood_boards", MF_WOOD, skip=("back",))
        m.box(xa - 0.3, H - 0.8, zf, xb + 0.3, H - 0.35, hz + 0.8, "wood_boards", srgb(150, 100, 60), skip=("back",))
        m.box(xa + 0.1, F2 - 0.36, zf + 0.1, xb - 0.1, F2 - 0.3, hz - 0.1, "wood_boards", srgb(140, 92, 56), skip=("top",))   # painted ceiling
        m.box(xa - 0.3, H - 0.35, zf, xb + 0.3, H, hz + 0.8, "steps", (0.66, 0.62, 0.55, 0), skip=("bottom",))
    # middle portal to the square
    pp = pishtaq(PW, PH, 1.6, y0, 5.4, 7.0, 2.6, "brick", SH_BRICK, frame=HI_BLUE, frame2=TURQ, merlons=False, band=0.4)
    girih_panel(pp, -PW / 2 + 1.4, PH - 3.4, PW / 2 - 1.4, PH - 1.3, 0.05, HI_BLUE, srgb(236, 222, 190), 0.5, 0.36)
    add_part(m, pp, dz=hz - 0.2)
    m.box(-PW / 2, y0, zf, PW / 2, H, hz - 1.6, "brick", SH_BRICK, skip=("bottom",))       # portal block behind the frame
    # flat roof behind a parapet, small corner turrets
    m.hpoly(rect2(-hx, -hz, hx, hz), H - 0.02, "steps", SH_ROOF)
    for (cx, cz) in [(-hx, -hz), (hx, -hz), (-hx, hz), (hx, hz)]:
        guldasta(m, cx, cz, H + 2.2, 0.75, col=SH_BRICK)
    m.col += [(-hx, 0.0, -hz, hx, H, zf), (-PW / 2, 0.0, zf, PW / 2, PH, hz + 0.4)]
    for sx in (-1, 1):
        xe = sx * (hx - 0.25)
        m.col.append((xe - 0.25, 0.0, zf, xe + 0.25, H, hz + 0.3))
    return [m]


TS_WOOD = srgb(128, 70, 46)      # Tilla Shayx door/tracery wood: red-brown (photo)


def ts_bays(W, y0, H, n, seed):
    """Tilla Shayx front: n tall pointed glazed openings, each in a shallow recessed frame, wooden doors and
    radiating wooden tracery in the arch; a blue tile grille panel above each bay; buff brick."""
    part = L("tmp")
    bw = W / n
    ow = min(3.8, bw * 0.56)
    ys0 = y0 + 3.5
    ar = [(-W / 2 + bw * (i + 0.5), ow, y0 + 0.2, ys0, (H - 2.75) - ys0) for i in range(n)]   # tall: apex under the tile panel
    TD = deepen(1.0) if DEEP else 0.45     # Juma: glass ~1 m back, the doors/tracery sit on the glass
    pf = 0.4 if DEEP else 0.18             # recessed frame edges stand this far proud
    arch_wall(part, -W / 2, W / 2, y0, H - 0.6, 0.0, ar, "brick", WHITE, 0.45 if not DEEP else 1.0, GLASS_HALL, False)
    for (cx, w, yb, ys, ah) in ar:
        fw = min(bw - 0.9, w + 1.6)
        # recessed frame edges (pilasters) and the grille panel
        for sx in (-1, 1):
            xa, xb = sorted((cx + sx * fw / 2, cx + sx * (fw / 2 + 0.35)))
            part.box(xa, y0, 0.0, xb, ys + ah + 0.9, pf, "brick", WHITE, skip=("back",))
        part.box(cx - fw / 2 - 0.35, ys + ah + 0.9, 0.0, cx + fw / 2 + 0.35, ys + ah + 1.15, pf, "brick", WHITE, skip=("back",))
        girih_panel(part, cx - fw / 2 + 0.2, H - 2.3, cx + fw / 2 - 0.2, H - 1.05, 0.03, srgb(196, 212, 228), srgb(70, 108, 176), 0.34, 0.34, kos=False)   # photo: pale blue-white grille, blue lines
        # wooden doors (two leaves with glass) and tracery
        gz = -TD + 0.12 if DEEP else -0.3
        part.box(cx - w / 2, yb, gz, cx + w / 2, yb + 0.12, gz + 0.1, "paint_white", TS_WOOD)
        for xx in (cx - w / 2, cx - w / 4 - 0.05, cx - 0.09, cx + w / 4 - 0.05, cx + w / 2 - 0.18):
            part.box(xx, yb, gz, xx + (0.18 if abs(xx - cx) > w / 2 - 0.2 or abs(xx - cx + 0.09) < 0.01 else 0.1), ys, gz + 0.1, "paint_white", TS_WOOD)
        for yy in (yb + 2.4, ys - 0.16):
            part.box(cx - w / 2, yy, gz, cx + w / 2, yy + 0.16, gz + 0.1, "paint_white", TS_WOOD)
        cur = arch_curve(cx, w, ys, ah)
        # inner arch ring of the tracery
        inn = arch_curve(cx, w * 0.56, ys, ah * 0.62)
        for (p, q) in zip(inn, inn[1:]):
            dx, dy = q[0] - p[0], q[1] - p[1]
            L_ = math.hypot(dx, dy) or 1.0
            nx_, ny_ = -dy / L_ * 0.05, dx / L_ * 0.05
            part.poly([(p[0] - nx_, p[1] - ny_, gz + 0.11), (q[0] - nx_, q[1] - ny_, gz + 0.11), (q[0] + nx_, q[1] + ny_, gz + 0.11), (p[0] + nx_, p[1] + ny_, gz + 0.11)], "paint_white", TS_WOOD)
        for k in range(1, len(cur) - 1, 2):
            (px, py) = cur[k]
            dx, dy = px - cx, py - ys
            L_ = math.hypot(dx, dy)
            nx_, ny_ = -dy / L_ * 0.05, dx / L_ * 0.05
            q4 = [(cx - nx_, ys - ny_, gz + 0.11), (cx + nx_, ys + ny_, gz + 0.11), (px + nx_, py + ny_, gz + 0.11), (px - nx_, py - ny_, gz + 0.11)]
            part.poly(q4 if dx < 0 else q4[::-1], "paint_white", TS_WOOD)
    part.quad((-W / 2, y0, 0.01), (W / 2, y0, 0.01), (W / 2, y0 + 0.35, 0.01), (-W / 2, y0 + 0.35, 0.01), "brick", srgb(200, 186, 164))
    part.box(-W / 2 - 0.15, H - 0.6, -0.2, W / 2 + 0.15, H, 0.7 if DEEP else 0.3, "brick", WHITE, skip=("back",))
    return part


def build_tilla_shayx():
    """Tilla Shayx mosque (XIX c., rebuilt), from real photos: plain buff-brick hall on a stone plinth with
    steps; tall pointed glazed openings in shallow frames with wooden doors and radiating tracery, a blue tile
    grille panel over each bay; small turquoise domes on drums at the front corners; one slender brick minaret
    with a lantern at a back corner; a patterned turquoise dome over the hall."""
    m = L("tilla_shayx")
    hx, hz, y0 = 17.6, 9.6, 0.9
    H = 9.4
    m.prism(rect2(-hx - 0.6, -hz - 0.6, hx + 0.6, hz + 0.6), 0.0, y0, "limestone", srgb(214, 204, 186))
    for k in range(3):
        m.prism(rect2(-hx + 2.0, hz + 0.6, hx - 2.0, hz + 0.6 + 0.4 * (k + 1)), 0.0, y0 - 0.3 * (k + 1), "limestone", srgb(214, 204, 186))
    sides = [((-hx, hz), (hx, hz), 5), ((hx, hz), (hx, -hz), 3), ((hx, -hz), (-hx, -hz), 0), ((-hx, -hz), (-hx, hz), 3)]
    for (A, B, n) in sides:
        W = math.dist(A, B)
        if n:
            place(m, ts_bays(W, y0, H, n, int(W)), A, B)
        else:
            place(m, mz_side(W, y0, H, niche_row(W, 6, 1.3, y0 + 2.0, y0 + 4.4, 0.8), mat=WHITE), A, B)
    m.hpoly(rect2(-hx, -hz, hx, hz), H - 0.02, "steps", SH_ROOF)
    # corner domes over the front corners (seen above the parapet in the photos)
    for sx in (-1, 1):
        cx, cz = sx * (hx - 2.2), hz - 2.2
        m.lathe(cx, cz, [(1.55, H), (1.55, H + 1.6)], 16, "brick", WHITE)
        m.lathe(cx, cz, [(1.6, H + 1.2), (1.6, H + 1.6)], 16, "glazed", srgb(58, 98, 170))
        m.lathe(cx, cz, [(1.6, 0), (1.62, 0.5), (1.4, 1.2), (0.95, 1.7), (0.4, 2.0), (0.0, 2.1)], 16, "glazed", HI_DOME, y0=H + 1.6)
        finial(m, cx, cz, H + 3.6, 0.4)
    # hall dome
    m.prism(oct_(0.0, -1.0, 5.2), H, H + 1.6, "brick")
    m.lathe(0.0, -1.0, [(4.9, H + 1.6), (4.9, H + 2.6)], 32, "glazed", srgb(58, 98, 170))
    ribbed_dome(m, 0.0, -1.0, H + 2.6, 4.8, srgb(64, 178, 196), ribs=24, h=1.3, bulb=1.03)
    finial(m, 0.0, -1.0, H + 2.6 + 4.8 * 1.27, 0.8)
    # slender minaret at the back-left corner
    guldasta(m, -hx - 0.4, -hz - 0.4, 26.0, 1.35, col=WHITE, dome_col=HI_DOME)
    m.prism(sq(-hx - 0.4, -hz - 0.4, 1.9), 0.0, H + 0.6, "brick")
    m.col += [(-hx, 0.0, -hz, hx, H, hz), (-hx - 0.6, 0.0, -hz - 0.6, hx + 0.6, y0, hz + 0.6), (-hx - 2.3, 0.0, -hz - 2.3, -hx + 1.5, 26.0, -hz + 1.5)]
    # paved forecourt: in the Hast Imom complex the mosque stands on paving, not in grass
    pl = plaza("plaza", -hx - 6.0, -hz - 5.0, hx + 6.0, hz + 16.0, "limestone", (0.84, 0.8, 0.72, 0), cut=(-hx - 0.6, -hz - 0.6, hx + 0.6, hz + 0.6))
    return [m, pl]


def build_kaffol_shoshiy():
    """Qaffol Shoshiy mausoleum (1541-42): tall portal with glazed frame and inscription band, the main
    chamber under a turquoise ribbed dome on a high drum, a lower brick dome over the ziyaratkhana."""
    m = L("kaffol_shoshiy")
    hx, hz, y0, H = 10.2, 5.6, 0.45, 7.6
    m.prism(rect2(-hx - 0.3, -hz - 0.3, hx + 0.3, hz + 0.3), 0.0, y0, "limestone", srgb(196, 186, 168))
    PW, PH = 7.6, 13.0

    def side(si, W):
        if si == 0:
            return mz_side(W, y0, H, niche_row(W, 4, 1.3, y0 + 0.9, y0 + 3.6, 0.9), gaps=[(-PW / 2, PW / 2)], band=[TURQ, COBALT])
        return mz_side(W, y0, H, niche_row(W, 3 if si % 2 == 0 else 2, 1.1, y0 + 1.2, y0 + 3.4, 0.7))
    mz_walls(m, hx, hz, y0, H, side)
    pp = pishtaq(PW, PH, 1.3, y0, 3.8, 5.6, 2.0, "brick", SH_BRICK, frame=TURQ, frame2=COBALT)
    add_part(m, pp, dz=hz + 0.45)
    drum(m, 4.0, -0.2, H, 3.0, 2.2, 12)
    ribbed_dome(m, 4.0, -0.2, H + 2.2, 2.95, TURQ, ribs=20, h=1.2, bulb=1.04)
    finial(m, 4.0, -0.2, H + 2.2 + 2.95 * 1.2, 0.55)
    drum(m, -4.4, 0.0, H, 2.3, 0.8, 8, win=False)
    brick_dome(m, -4.4, 0.0, H + 1.25, 2.25, h=1.05)
    m.col += [(-hx - 0.3, 0.0, -hz - 0.3, hx + 0.3, H, hz + 0.3), (-PW / 2, y0, hz - 1.2, -1.9, PH, hz + 0.45), (1.9, y0, hz - 1.2, PW / 2, PH, hz + 0.45)]
    return [m]


# ------------------------------------------------------------------ Islom sivilizatsiyasi markazi (2024)

def build_islom_markazi():
    """Centre of Islamic Civilization on Hast Imam square: a vast white-stone block (160 x 119 m OSM
    footprint) with two tiers of tall arched windows, a 36 m pishtaq in the middle of every side, corner
    towers and the 65 m high blue ribbed dome on a windowed drum over the central hall."""
    m = L("islom_markazi")
    BX, BZ, y0, H = 74.0, 50.0, 1.2, 24.0
    STONE_W = srgb(236, 230, 216)
    BLUE = srgb(44, 92, 168)
    DOME = srgb(118, 196, 206)
    GOLD_T = srgb(214, 170, 82)
    m.prism(rect2(-BX - 2.0, -BZ - 2.0, BX + 2.0, BZ + 2.0), 0.0, y0, "marble", (0.86, 0.84, 0.8, 0))
    sides = [((-BX, BZ), (BX, BZ)), ((BX, BZ), (BX, -BZ)), ((BX, -BZ), (-BX, -BZ)), ((-BX, -BZ), (-BX, BZ))]
    for si, (A, B) in enumerate(sides):
        W = math.dist(A, B)
        part = L("tmp")
        n = int(W // 7.0)
        ar1 = [(-W / 2 + W * (i + 0.5) / n, 3.6, y0 + 1.0, y0 + 7.4, 2.0) for i in range(n)]
        ar2 = [(-W / 2 + W * (i + 0.5) / n, 3.2, y0 + 12.0, y0 + 17.6, 1.8) for i in range(n)]
        arch_wall(part, -W / 2, W / 2, y0, y0 + 11.0, 0.0, ar1, "marble", STONE_W, 0.9, GLASS_HALL, True)
        arch_wall(part, -W / 2, W / 2, y0 + 11.0, H - 1.6, 0.0, ar2, "marble", STONE_W, 0.9, GLASS_HALL, True)
        part.quad((-W / 2, H - 1.6, 0.0), (W / 2, H - 1.6, 0.0), (W / 2, H - 0.5, 0.0), (-W / 2, H - 0.5, 0.0), "glazed", BLUE)
        tile_diamonds(part, -W / 2 + 0.5, H - 1.6, W / 2 - 0.5, H - 0.5, 0.02, [WHITE, TURQ], 0.4, 1.2, vertical=False)
        part.box(-W / 2 - 0.3, H - 0.5, -0.3, W / 2 + 0.3, H, 0.4, "marble", STONE_W, skip=("back",))
        place(m, part, A, B)
        # portal in the middle of the side
        PW, PH = (40.0, 36.0) if si % 2 == 0 else (30.0, 32.0)
        ux, uz = (B[0] - A[0]) / W, (B[1] - A[1]) / W
        nx, nz = -uz, ux                      # outward normal of the side
        mx, mz = (A[0] + B[0]) / 2 + nx * 3.0, (A[1] + B[1]) / 2 + nz * 3.0
        pp = pishtaq(PW, PH, 5.0, y0, PW * 0.5, PH * 0.48, PW * 0.24, "marble", STONE_W, frame=BLUE, frame2=TURQ, merlons=False)
        place(m, pp, (mx - ux * PW / 2, mz - uz * PW / 2), (mx + ux * PW / 2, mz + uz * PW / 2))
    m.hpoly(rect2(-BX, -BZ, BX, BZ), H - 0.02, "steps", (0.8, 0.78, 0.74, 0))
    for sx in (-1, 1):
        for sz in (-1, 1):
            guldasta(m, sx * (BX + 0.8), sz * (BZ + 0.8), 34.0, 3.2, mat="marble", col=STONE_W, dome_col=BLUE)
    # central drum with arched windows and the big blue dome
    R = 21.0
    m.prism(oct_(0.0, 0.0, R * 1.2, 16), H, H + 2.0, "marble")
    nb, yd = 24, H + 2.0
    for i in range(nb):
        a0, a1 = 2 * math.pi * i / nb, 2 * math.pi * (i + 1) / nb
        A = (R * math.cos(a0), R * math.sin(a0))
        B = (R * math.cos(a1), R * math.sin(a1))
        W = math.dist(A, B)
        part = L("tmp")
        arch_wall(part, -W / 2, W / 2, yd, yd + 9.0, 0.0, [(0.0, 2.6, yd + 1.4, yd + 6.2, 1.4)], "marble", STONE_W, 0.6, GLASS_HALL, True)
        part.quad((-W / 2, yd + 9.0, 0.0), (W / 2, yd + 9.0, 0.0), (W / 2, yd + 10.4, 0.0), (-W / 2, yd + 10.4, 0.0), "glazed", BLUE)
        place(m, part, B, A)
    # real (photos 2026): the dome is pale turquoise glazed tile with a fine blue pattern and gold bands,
    # not plain cobalt (in the evening flight it read as a black-purple ball)
    ribbed_dome(m, 0.0, 0.0, yd + 10.4, R, DOME, ribs=32, h=1.32, bulb=1.05)
    for (f0, f1, k) in ((0.02, 0.06, 1.065), (0.36, 0.39, 1.09)):       # gold bands around the dome, just outside its ribs
        rr = R * k
        seg = 64
        for i in range(seg):
            a0, a1 = 2 * math.pi * i / seg, 2 * math.pi * (i + 1) / seg
            y_0, y_1 = yd + 10.4 + R * f0, yd + 10.4 + R * f1
            m.quad((rr * math.cos(a1), y_0, rr * math.sin(a1)), (rr * math.cos(a0), y_0, rr * math.sin(a0)),
                   (rr * math.cos(a0), y_1, rr * math.sin(a0)), (rr * math.cos(a1), y_1, rr * math.sin(a1)), "glazed", GOLD_T)
    finial(m, 0.0, 0.0, yd + 10.4 + R * 1.32, 2.6)
    m.col += [(-BX, 0.0, -BZ, BX, H, BZ)]
    return [m]


# ------------------------------------------------------------------ Juma (Xoja Ahror Valiy) jome masjidi (rebuilt 2003)

JM_BRICK = srgb(255, 244, 214)    # cream-sand plaster walls (real photos 2019: green and white mosque)
JM_SILVER = srgb(36, 176, 172)    # teal-green glazed-tile domes (real photos)
JM_DRUM = srgb(252, 250, 242)    # white drums


def silver_dome(m, cx, cz, y, R, seg=32, h=1.42):
    """Sphero-conical (slightly pointed, smooth) metal dome with a base ring and a soffit."""
    m.lathe(cx, cz, [(R * 1.05, -0.02), (R * 1.05, 0.35), (R, 0.38)], seg, "plaster", JM_BRICK, y0=y)
    m.hpoly([(cx + R * 1.05 * math.cos(2 * math.pi * i / seg), cz + R * 1.05 * math.sin(2 * math.pi * i / seg)) for i in range(seg)], y - 0.02, "plaster", JM_BRICK, up=False)
    prof = [(R, 0.38), (R * 0.995, R * 0.32), (R * 0.93, R * 0.62), (R * 0.78, R * 0.9), (R * 0.55, R * 1.12),
            (R * 0.3, R * 1.28), (R * 0.1, R * 1.38), (0.0, R * h)]
    m.lathe(cx, cz, prof, seg, "glazed", JM_SILVER, y0=y)
    # fish-scale tiling (photos): two families of thin darker helices form a diamond lattice over the dome
    pr = [prof[0]] + sorted(prof[1:-1], key=lambda q: q[1]) + [prof[-1]]
    def at(t):
        u = t * (len(pr) - 1)
        i = min(int(u), len(pr) - 2)
        f = u - i
        return pr[i][0] + (pr[i + 1][0] - pr[i][0]) * f, pr[i][1] + (pr[i + 1][1] - pr[i][1]) * f
    dk = tuple(v * 0.4 for v in JM_SILVER[:3]) + (0,)
    nh, ns, tw = 28, 16, 1.6
    for sg in (-1, 1):
        for k in range(nh):
            for j in range(ns):
                t0, t1 = 0.06 + 0.86 * j / ns, 0.06 + 0.86 * (j + 1) / ns
                (r0, y0_), (r1, y1_) = at(t0), at(t1)
                a0 = 2 * math.pi * k / nh + sg * tw * t0
                a1 = 2 * math.pi * k / nh + sg * tw * t1
                w0, w1 = 0.06 * R / 5.0, 0.06 * R / 5.0 * max(0.3, r1 / max(r0, 1e-3))
                P = lambda r, yy, a, d: (cx + (r * 1.006) * math.cos(a) + d * -math.sin(a), y + yy, cz + (r * 1.006) * math.sin(a) + d * math.cos(a))
                q = (P(r0, y0_, a0, -w0), P(r0, y0_, a0, w0), P(r1, y1_, a1, w1), P(r1, y1_, a1, -w1))
                m.quad(*q, "glazed", dk)
                m.quad(*q[::-1], "glazed", dk)


def build_juma():
    """Juma (Friday) mosque of Xoja Ahror Valiy by Chorsu. Rebuilt 2003 on the old site: long cream-plaster
    prayer hall, an arcaded gallery of lancet arches along the front towards the square, a tall lancet
    portal in the middle, and three green tiled domes on low four-window drums along the roof (big one
    in the middle). No minarets, no wooden aivan (keeps it apart from Hazrati Imom). Footprint = OSM
    building 'Ходжа Ахрор Вали' 50 x 29 m; local +Z = front (east, towards Chorsu)."""
    m = L("juma")
    BX = 25.0                     # half length (X)
    Z0, ZH, ZG = -14.7, 3.4, 8.6  # back wall, hall front wall, gallery front
    y0, H = 0.9, 10.0             # podium top, wall top
    m.prism(rect2(-BX - 0.8, Z0 - 0.8, BX + 0.8, ZG + 1.4), 0.0, y0, "limestone", (0.86, 0.8, 0.7, 0))
    for k in range(3):            # steps down to the square along the whole gallery
        m.prism(rect2(-BX + 2.0, ZG + 1.4, BX - 2.0, ZG + 1.4 + 0.45 * (k + 1)), 0.0, y0 - 0.3 * (k + 1), "limestone", (0.84, 0.78, 0.68, 0))
    band = [COBALT, TURQ, WHITE]
    # side and back walls: two rows of blind lancet niches with lattice windows in the upper row
    def side(si, W):
        part = L("tmp")
        n = max(2, int(W // 4.6))
        lo = niche_row(W, n, 2.1, y0 + 0.4, y0 + 3.4, 1.5, 1.4)
        hi = niche_row(W, n, 1.6, y0 + 5.2, y0 + 7.0, 1.1, 1.4)
        arch_wall(part, -W / 2, W / 2, y0, y0 + 4.9, 0.0, lo, "plaster", JM_BRICK, 0.75, None, back=True)
        arch_wall(part, -W / 2, W / 2, y0 + 4.9, H - 1.1, 0.0, hi, "plaster", JM_BRICK, 0.65, GLASS_HALL, True)
        part.quad((-W / 2, H - 1.1, 0.0), (W / 2, H - 1.1, 0.0), (W / 2, H - 0.45, 0.0), (-W / 2, H - 0.45, 0.0), "plaster", JM_BRICK)
        tile_diamonds(part, -W / 2 + 0.4, H - 1.05, W / 2 - 0.4, H - 0.5, 0.02, band, 0.22, 0.85, vertical=False)
        part.box(-W / 2 - 0.15, H - 0.45, -0.2, W / 2 + 0.15, H - 0.2, 0.4, "glazed", JM_SILVER, skip=("back",))   # green cornice (photos)
        part.box(-W / 2 - 0.25, H - 0.2, -0.2, W / 2 + 0.25, H, 0.6, "plaster", JM_BRICK, skip=("back",))
        return part
    for (A, B) in [((BX, ZG), (BX, Z0)), ((BX, Z0), (-BX, Z0)), ((-BX, Z0), (-BX, ZG))]:
        place(m, side(1, math.dist(A, B)), A, B)
    # hall front wall inside the gallery: doors below, lattice windows above
    PW = 15.0
    part = L("tmp")
    W = 2 * BX
    bays = [-BX + 2.3 + i * 4.3 for i in range(12)]
    bays = [x for x in bays if abs(x) > PW / 2 + 0.6]
    arch_wall(part, -W / 2, W / 2, y0, H, 0.0, [(x, 1.5, y0 + 4.2, y0 + 5.6, 1.0) for x in bays], "plaster", CREAM, 0.5, GLASS_HALL, True)
    for x in bays[::2]:
        part.box(x - 0.6, y0, -0.05, x + 0.6, y0 + 2.4, 0.06, "wood_boards", (0.5, 0.31, 0.19, 0))
    place(m, part, (-BX, ZH), (BX, ZH))
    # front (photos): glazed gallery behind a grey marble facade with nine tall pointed arches, green
    # window frames, a blue calligraphy frieze with a green cornice above; no tall portal
    part = L("tmp")
    MARB = srgb(236, 238, 232)
    GRN = srgb(40, 142, 112)
    nb_ = 9
    bay = W / nb_
    aw = bay * 0.64
    ar = [(-W / 2 + (i + 0.5) * bay, aw, y0, y0 + 5.0, 2.1) for i in range(nb_)]
    arch_wall(part, -W / 2, W / 2, y0, y0 + 8.0, 0.0, ar, "marble", MARB, 1.1, GLASS_HALL, False, back=False)
    for (cx, w, yb, ys, ah) in ar:
        for k in (1, 2):         # green mullions and transoms
            xx = cx - w / 2 + w * k / 3
            part.box(xx - 0.05, yb, -1.07, xx + 0.05, ys + ah * 0.8, -0.97, "glazed", GRN, skip=("back",))
        for yy in (yb + 2.4, ys):
            part.box(cx - w / 2, yy - 0.05, -1.07, cx + w / 2, yy + 0.05, -0.97, "glazed", GRN, skip=("back",))
        for sx in (-1, 1):       # thin green frame inside the reveal
            part.box(cx + sx * w / 2 - 0.08 * (sx > 0), yb, -1.1, cx + sx * w / 2 + 0.08 * (sx < 0), ys, -0.85, "glazed", GRN, skip=("back",))
        if abs(cx) < bay:        # entrance doors in the middle three arches
            part.box(cx - 1.0, yb, -1.05, cx + 1.0, yb + 2.6, -0.95, "wood_boards", (0.45, 0.28, 0.16, 0), skip=("back",))
    for i in range(nb_ + 1):     # slim pilasters between arches
        x = -W / 2 + i * bay
        part.box(x - 0.35, y0, 0.0, x + 0.35, y0 + 8.0, 0.4, "marble", srgb(246, 246, 242), skip=("back",))
    # calligraphy frieze: deep blue glazed band, white strokes on a baseline (own pattern, not real text)
    part.box(-W / 2 - 0.1, y0 + 8.0, 0.0, W / 2 + 0.1, y0 + 9.1, 0.12, "glazed", COBALT, skip=("back",))
    part.box(-W / 2, y0 + 8.22, 0.12, W / 2, y0 + 8.27, 0.15, "glazed", WHITE, skip=("back",))
    x = -W / 2 + 0.4
    k = 0
    while x < W / 2 - 0.4:
        hh = 0.22 + 0.5 * ((k * 37) % 11) / 10.0
        ww = 0.05 + 0.1 * ((k * 13) % 3 == 0)
        part.box(x, y0 + 8.25, 0.12, x + ww, y0 + 8.25 + hh, 0.15, "glazed", WHITE, skip=("back",))
        if k % 5 == 2:
            part.box(x - 0.15, y0 + 8.25 + hh * 0.6, 0.12, x + 0.25, y0 + 8.25 + hh * 0.6 + 0.05, 0.15, "glazed", WHITE, skip=("back",))
        x += 0.16 + 0.12 * ((k * 7) % 3)
        k += 1
    part.box(-W / 2 - 0.3, y0 + 9.05, -0.2, W / 2 + 0.3, y0 + 9.5, 0.85, "glazed", GRN, skip=("back",))     # green cornice
    part.box(-W / 2 - 0.2, y0 + 7.92, 0.0, W / 2 + 0.2, y0 + 8.06, 0.45, "glazed", GRN, skip=("back",))     # green line under the frieze
    place(m, part, (-BX, ZG), (BX, ZG))
    GY = y0 + 7.6
    m.hpoly(rect2(-BX, ZH, BX, ZG - 0.45), GY, "glazed", srgb(236, 232, 222), up=False)       # gallery ceiling
    m.hpoly(rect2(-BX, ZH, BX, ZG + 0.3), y0 + 9.5, "steps", SH_ROOF)
    m.hpoly(rect2(-BX, ZH, BX, ZG - 0.45), y0 + 0.02, "marble")
    m.hpoly(rect2(-BX, Z0, BX, ZH), H, "steps", SH_ROOF)
    # three silver domes on low drums with four windows, big one over the middle of the hall
    for (cx, R, hh) in ((0.0, 8.0, 5.6), (-16.5, 5.2, 4.0), (16.5, 5.2, 4.0)):   # tall drums with a ring of arched windows (photos)
        cz = (Z0 + ZH) / 2
        m.prism(oct_(cx, cz, R * 1.12), H, H + 0.6, "plaster", JM_BRICK)
        m.prism(oct_(cx, cz, R * 1.16), H + 0.6, H + 0.9, "glazed", JM_SILVER)      # stepped green band under the drum
        nb = 16
        for i in range(nb):
            a0, a1 = 2 * math.pi * i / nb, 2 * math.pi * (i + 1) / nb
            A = (cx + R * math.cos(a0), cz + R * math.sin(a0))
            B = (cx + R * math.cos(a1), cz + R * math.sin(a1))
            Wd = math.dist(A, B)
            part = L("tmp")
            win = i % 2 == 1
            arch_wall(part, -Wd / 2, Wd / 2, H + 0.9, H + 0.9 + hh, 0.0, [(0.0, min(1.1, Wd * 0.5), H + 0.9 + hh * 0.18, H + 0.9 + hh * 0.55, hh * 0.3)] if win else [],
                      "plaster", JM_DRUM, 0.6, GLASS_HALL if win else None, win, back=False)
            place(m, part, B, A)
        m.hpoly([(cx + R * math.cos(2 * math.pi * i / nb), cz + R * math.sin(2 * math.pi * i / nb)) for i in range(nb)], H + 0.9 + hh - 0.02, "steps", SH_ROOF)
        m.lathe(cx, cz, [(R * 1.03, H + 0.9 + hh - 0.45), (R * 1.03, H + 0.9 + hh - 0.15)], nb * 2, "glazed", JM_SILVER)   # green cornice band (photos)
        silver_dome(m, cx, cz, H + 0.9 + hh, R)
        finial(m, cx, cz, H + 0.9 + hh + R * 1.42, 1.1 if R > 6 else 0.8)
    m.col += [(-BX, 0, Z0, BX, H, ZH), (-BX, 0, ZH, BX, y0, ZG + 1.4), (-BX, y0, ZG - 0.5, BX, y0 + 9.45, ZG + 0.2)]
    for (cx, R) in ((0.0, 8.0), (-16.5, 5.2), (16.5, 5.2)):
        m.col.append((cx - R, H, (Z0 + ZH) / 2 - R, cx + R, H + R * 1.9, (Z0 + ZH) / 2 + R))
    for sx in (-1, 1):     # gallery piers as one strip each side (walkable arches behind are not needed)
        m.col.append((min(sx * (PW / 2 + 0.2), sx * BX), y0, ZG - 0.9, max(sx * (PW / 2 + 0.2), sx * BX), y0 + 0.01, ZG))
    pl = plaza("plaza", -32.0, ZG + 2.8, 32.0, ZG + 22.8, "limestone", (0.95, 0.92, 0.86, 0))   # pale cream, not sand
    return [m, pl]


# ------------------------------------------------------------------ "Rivier" (key "sohil") savdo markazi (real: the big mall at Sebzor x Nurafshon)

# stroke font on a 4 x 6 grid: letters as line segments (x0, y0, x1, y1)
STROKE = {
    "A": [(0, 0, 0, 4), (0, 4, 2, 6), (2, 6, 4, 4), (4, 4, 4, 0), (0, 3, 4, 3)],
    "B": [(0, 0, 0, 6), (0, 6, 3, 6), (3, 6, 4, 5), (4, 5, 3, 3), (0, 3, 3, 3), (3, 3, 4, 2), (4, 2, 4, 1), (4, 1, 3, 0), (3, 0, 0, 0)],
    "D": [(0, 0, 0, 6), (0, 6, 2.5, 6), (2.5, 6, 4, 4.5), (4, 4.5, 4, 1.5), (4, 1.5, 2.5, 0), (2.5, 0, 0, 0)],
    "E": [(4, 6, 0, 6), (0, 6, 0, 0), (0, 0, 4, 0), (0, 3, 3, 3)],
    "G": [(4, 6, 0, 6), (0, 6, 0, 0), (0, 0, 4, 0), (4, 0, 4, 3), (4, 3, 2, 3)],
    "H": [(0, 0, 0, 6), (4, 0, 4, 6), (0, 3, 4, 3)],
    "I": [(1, 0, 1, 6)],
    "J": [(4, 6, 4, 0), (4, 0, 0, 0), (0, 0, 0, 2)],
    "K": [(0, 0, 0, 6), (0, 3, 4, 6), (0, 3, 4, 0)],
    "L": [(0, 6, 0, 0), (0, 0, 4, 0)],
    "M": [(0, 0, 0, 6), (0, 6, 2, 3), (2, 3, 4, 6), (4, 6, 4, 0)],
    "N": [(0, 0, 0, 6), (0, 6, 4, 0), (4, 0, 4, 6)],
    "O": [(0, 0, 4, 0), (4, 0, 4, 6), (4, 6, 0, 6), (0, 6, 0, 0)],
    "Q": [(0, 0, 4, 0), (4, 0, 4, 6), (4, 6, 0, 6), (0, 6, 0, 0), (2.5, 1.5, 4.6, -0.6)],
    "R": [(0, 0, 0, 6), (0, 6, 4, 6), (4, 6, 4, 3), (4, 3, 0, 3), (1.5, 3, 4, 0)],
    "S": [(4, 6, 0, 6), (0, 6, 0, 3), (0, 3, 4, 3), (4, 3, 4, 0), (4, 0, 0, 0)],
    "T": [(0, 6, 4, 6), (2, 6, 2, 0)],
    "U": [(0, 6, 0, 0), (0, 0, 4, 0), (4, 0, 4, 6)],
    "V": [(0, 6, 2, 0), (2, 0, 4, 6)],
    "X": [(0, 0, 4, 6), (0, 6, 4, 0)],
    "Y": [(0, 6, 2, 3), (4, 6, 2, 3), (2, 3, 2, 0)],
    "Z": [(0, 6, 4, 6), (4, 6, 0, 0), (0, 0, 4, 0)],
    "P": [(0, 0, 0, 6), (0, 6, 4, 6), (4, 6, 4, 3), (4, 3, 0, 3)],
    "C": [(4, 6, 0, 6), (0, 6, 0, 0), (0, 0, 4, 0)],
    "'": [(0.5, 6, 0.5, 4.6)],
    " ": [],
}
LW = {"I": 2.0, " ": 2.0, "'": 1.0}


def sign_text(m, text, x0, y0, z, hgt, col=srgb(255, 246, 228), back=srgb(34, 38, 44), center=False):
    """Channel letters (acrylic) at +z, optionally on a dark backing bar (back=None: none). Returns the width."""
    u = hgt / 6.0
    t = u * 0.9
    adv = sum((LW.get(ch, 4.0) + 1.6) * u for ch in text) - 1.6 * u
    if center:
        x0 -= adv / 2
    if back is not None:
        m.box(x0 - u * 1.2, y0 - u * 1.2, z - 0.25, x0 + adv + u * 1.2, y0 + hgt + u * 1.2, z, "door_steel", back, skip=("back",))
    x = x0
    for ch in text:
        w = LW.get(ch, 4.0)
        for (a, b, c, d) in STROKE[ch]:
            pa, pb = (x + a * u, y0 + b * u), (x + c * u, y0 + d * u)
            dx, dy = pb[0] - pa[0], pb[1] - pa[1]
            ln = math.hypot(dx, dy)
            ex, ey = dx / ln * t / 2, dy / ln * t / 2      # extend ends by half a stroke so corners close
            nx, ny = -ey, ex
            q = [(pa[0] - ex - nx, pa[1] - ey - ny), (pb[0] + ex - nx, pb[1] + ey - ny), (pb[0] + ex + nx, pb[1] + ey + ny), (pa[0] - ex + nx, pa[1] - ey + ny)]
            if (q[1][0] - q[0][0]) * (q[2][1] - q[0][1]) - (q[1][1] - q[0][1]) * (q[2][0] - q[0][0]) < 0:
                q = q[::-1]
            for k in range(4):      # letter returns (depth)
                (ax_, ay_), (bx_, by_) = q[k], q[(k + 1) % 4]
                m.quad((ax_, ay_, z + 0.22), (ax_, ay_, z), (bx_, by_, z), (bx_, by_, z + 0.22), "plastic_white", col)
            m.poly([(qx, qy, z + 0.22) for qx, qy in q], "plastic_white", col)
        x += (w + 1.6) * u
    return adv


def clad_wall(m, A, B, y0, y1, seed, win=True, tones=None, pw=1.5, mat="paint_white"):
    """Composite-panel facade on segment A->B (outward to the right): vertical panels in three close greys,
    a dark window slot on every third panel per floor, shadow joint lines."""
    part = L("tmp")
    W = math.dist(A, B)
    n = max(1, int(W / pw))
    pw = W / n
    tones = tones or [srgb(222, 224, 226), srgb(208, 211, 214), srgb(232, 232, 230)]
    fh = 4.5
    nf = max(1, int((y1 - y0) / fh))
    if mat != "paint_white":      # composite panels: one continuous skin (no gaps for tile seams to crack open), slim proud joint strips
        part.quad((-W / 2, y0, 0.0), (W / 2, y0, 0.0), (W / 2, y1, 0.0), (-W / 2, y1, 0.0), mat, tones[0])
        jc = tuple(v * 0.7 for v in tones[0][:3]) + (0,)
        for i in range(1, n):
            x = -W / 2 + i * pw
            part.box(x - 0.025, y0, 0.0, x + 0.025, y1, 0.015, mat, jc, skip=("back",))
        for f in range(1, nf + 1):
            y = y0 + f * fh
            if y < y1 - 0.3:
                part.box(-W / 2, y - 0.025, 0.0, W / 2, y + 0.025, 0.015, mat, jc, skip=("back",))
        place(m, part, A, B)
        return
    for i in range(n):
        xa, xb = -W / 2 + i * pw, -W / 2 + (i + 1) * pw
        c = tones[(i * 7 + int(seed * 10)) % 3]
        slot = win and (i + int(seed * 3)) % 3 == 1
        if not slot:
            part.quad((xa + 0.02, y0, 0.0), (xb - 0.02, y0, 0.0), (xb - 0.02, y1, 0.0), (xa + 0.02, y1, 0.0), mat, c)
            continue
        for f in range(nf):
            ya = y0 + f * fh
            part.quad((xa + 0.02, ya, 0.0), (xb - 0.02, ya, 0.0), (xb - 0.02, ya + 1.4, 0.0), (xa + 0.02, ya + 1.4, 0.0), mat, c)
            part.poly([(xa + 0.02, ya + 1.4, -0.12), (xb - 0.02, ya + 1.4, -0.12), (xb - 0.02, ya + fh - 0.5, -0.12), (xa + 0.02, ya + fh - 0.5, -0.12)], "glass",
                      (pw / 4, 0.8, (seed + i * 0.13 + f * 0.31) % 1.0, kit.GLASS_WIN), uvs=[(0, 0), (1, 0), (1, 1), (0, 1)])
            part.quad((xa + 0.02, ya + fh - 0.5, 0.0), (xb - 0.02, ya + fh - 0.5, 0.0), (xb - 0.02, ya + fh, 0.0), (xa + 0.02, ya + fh, 0.0), mat, c)
        if y0 + nf * fh < y1:
            part.quad((xa + 0.02, y0 + nf * fh, 0.0), (xb - 0.02, y0 + nf * fh, 0.0), (xb - 0.02, y1, 0.0), (xa + 0.02, y1, 0.0), mat, c)
    # dark joint plane behind the 4 cm gaps
    part.quad((-W / 2, y0, -0.05), (W / 2, y0, -0.05), (W / 2, y1, -0.05), (-W / 2, y1, -0.05), "door_steel", srgb(60, 62, 66))
    place(m, part, A, B)


# the real mall is clad in a bright fire orange (owner's words: like the new orange phone)
SOHIL_OR = [srgb(255, 206, 120), srgb(255, 203, 116), srgb(255, 209, 124)]   # light in vertex colour: AgX + atlas albedo turn it a deep orange
FIN_OR = (srgb(255, 196, 112), srgb(252, 178, 90), srgb(244, 164, 78))


def build_sohil():
    """Big shopping and entertainment centre at Sebzor x Nurafshon (2020): 4 floors, light composite cladding
    with vertical fins, a full-height glass rotunda at the junction end with the name on its crown, a glass
    entrance atrium facing Nurafshon, shop units with their own signs, cinema box on the roof, a planted walk.
    Own name "RIVIER" (owner chose it 12-17; close to the real brand: on the pre-release legal check list), invented shop names, no real brand or logo.
    Footprint = OSM building (tashkent.city 15013) in local coords; +Z = front (Nurafshon)."""
    m = L("sohil")
    FP = [(-69.0, 34.3), (-69.0, -34.3), (26.3, -34.3), (53.4, -30.6), (65.1, -12.3), (67.6, -7.5), (69.1, -1.8), (68.9, 4.3), (63.4, 30.5), (62.0, 31.5)]
    y0, GF, H = 0.3, 6.0, 19.0           # plinth top, ground floor top, roof
    FZ = 34.3
    AX0, AX1 = -14.0, 14.0               # entrance atrium (centred: the approach path comes in at x = 0)
    DARK = srgb(56, 60, 66)
    GOLD = srgb(214, 172, 96)
    m.prism([(x * 1.01, z * 1.02) for x, z in FP], 0.0, y0, "marble", srgb(168, 170, 172))

    def plinth(A, B):
        part = L("tmp")
        w = math.dist(A, B)
        part.box(-w / 2, y0, 0.0, w / 2, y0 + 0.9, 0.12, "marble", srgb(92, 90, 88), skip=("back",))
        place(m, part, A, B)

    def fins(A, B, ya, yb, step=1.5, dep=0.55):
        """Vertical aluminium fins over the cladding (shadow rhythm), three tones."""
        part = L("tmp")
        w = math.dist(A, B)
        n = int(w / step)
        for i in range(n + 1):
            x = -w / 2 + i * w / n
            c = FIN_OR[(i * 5) % 3]
            d = dep * (1.0 if i % 4 else 1.6)
            part.box(x - 0.09, ya, 0.0, x + 0.09, yb, d, "aluminium", c, skip=("back",))
        place(m, part, A, B)

    # west end and back: cladding (west end with window slots), dark granite plinth
    clad_wall(m, (-69.0, -34.3), (-69.0, 34.3), y0, H, 0.1, win=False, tones=SOHIL_OR, pw=3.2, mat="plastic_white")
    for za, zb in ((17.0, 32.5), (-21.0, -15.0)):   # tall glazed bays: corner food court and a stair core
        gp = L("tmp")
        w = zb - za
        gp.poly([(-w / 2, y0 + 0.9, 0.08), (w / 2, y0 + 0.9, 0.08), (w / 2, H - 0.4, 0.08), (-w / 2, H - 0.4, 0.08)], "glass",
                (w / 4.0, (H - 1.3 - y0) / 4.0, 0.3 + za * 0.01, GLASS_CW), uvs=[(0, 0), (1, 0), (1, 1), (0, 1)])
        for yy in (GF, GF + 4.33, GF + 8.66):
            gp.box(-w / 2, yy - 0.3, 0.08, w / 2, yy + 0.25, 0.3, "aluminium", srgb(214, 218, 222), skip=("back",))
        for xx in (-w / 2, w / 2):
            gp.box(xx - 0.25, y0, 0.0, xx + 0.25, H, 0.45, "paint_white", srgb(240, 240, 238), skip=("back",))
        place(m, gp, (-69.0, za), (-69.0, zb))
    clad_wall(m, (26.3, -34.3), (-69.0, -34.3), y0, H, 0.4, win=False, tones=SOHIL_OR, pw=3.2, mat="plastic_white")
    fins((26.3, -34.3), (-69.0, -34.3), GF, H - 0.6, 3.0, 0.4)
    plinth((-69.0, -34.3), (-69.0, 34.3))
    plinth((26.3, -34.3), (-69.0, -34.3))
    for k in range(4):        # loading bays with roller shutters and a canopy
        x = -50.0 + k * 9.0
        m.box(x - 2.0, y0, -34.6, x + 2.0, 4.5, -34.35, "corrugated", srgb(150, 154, 160), skip=("back",))
    m.box(-56.0, 4.8, -37.5, -19.0, 5.1, -34.3, "paint_white", DARK)
    # rotunda: smoothed glass curve, spandrels per floor, mullion fins, crown band with the name
    rot = [(26.3, -34.3), (53.4, -30.6), (65.1, -12.3), (67.6, -7.5), (69.1, -1.8), (68.9, 4.3), (63.4, 30.5), (62.0, 31.5)]
    sm = []
    for i in range(len(rot) - 1):
        a_, b_ = rot[i], rot[i + 1]
        k = max(1, int(math.dist(a_, b_) / 3.0))
        for j in range(k):
            sm.append((a_[0] + (b_[0] - a_[0]) * j / k, a_[1] + (b_[1] - a_[1]) * j / k))
    sm.append(rot[-1])
    for it in range(3):
        sm = [sm[0]] + [((sm[i - 1][0] + 2 * sm[i][0] + sm[i + 1][0]) / 4, (sm[i - 1][1] + 2 * sm[i][1] + sm[i + 1][1]) / 4) for i in range(1, len(sm) - 1)] + [sm[-1]]
    fl = [y0, GF, GF + 4.33, GF + 8.66, H]
    for i in range(len(sm) - 1):
        a_, b_ = sm[i], sm[i + 1]
        w = math.dist(a_, b_)
        part = L("tmp")
        for f in range(4):
            ya, yb = fl[f], fl[f + 1]
            sp = 0.25 if f == 0 else 0.8
            part.quad((-w / 2, ya, 0.0), (w / 2, ya, 0.0), (w / 2, ya + sp, 0.0), (-w / 2, ya + sp, 0.0), "aluminium", srgb(196, 202, 208))
            part.poly([(-w / 2, ya + sp, -0.05), (w / 2, ya + sp, -0.05), (w / 2, yb, -0.05), (-w / 2, yb, -0.05)], "glass",
                      (w / 4.0, (yb - ya - sp) / 4.0, (i * 0.137 + f * 0.29) % 1.0, GLASS_CW), uvs=[(0, 0), (1, 0), (1, 1), (0, 1)])
            part.box(-w / 2, ya + sp - 0.08, 0.0, w / 2, ya + sp + 0.04, 0.35, "aluminium", srgb(220, 224, 228), skip=("back",))   # slab edge
        part.box(-0.07, y0, 0.0, 0.07, H, 0.5, "aluminium", srgb(228, 232, 236), skip=("back",))
        part.box(-w / 2 - 0.02, H, -0.2, w / 2 + 0.02, H + 2.8, 0.3, "aluminium", srgb(255, 184, 96), skip=("back",))      # crown band
        place(m, part, b_, a_)
    m.hpoly(sm + [(26.3, 31.5)], H + 2.8, "aluminium", srgb(206, 210, 214))
    # name on the crown at the junction nose
    ni = min(range(len(sm)), key=lambda i: -sm[i][0])
    A, B = sm[min(len(sm) - 1, ni + 3)], sm[max(0, ni - 3)]
    part = L("tmp")
    sign_text(part, "RIVIER", 0.0, H + 0.55, 0.32, 1.8, col=srgb(40, 92, 156), back=None, center=True)
    place(m, part, A, B)
    # front: shop units with their own signs below a canopy, fins above, glass ribbon on the top floor
    SHOPS = [("KIYIM", srgb(160, 40, 48)), ("TEXNO", srgb(30, 70, 140)), ("BOLAJON", srgb(230, 150, 40)), ("OYOQ KIYIM", srgb(40, 40, 44)),
             ("KITOB", srgb(40, 120, 80)), ("GULDON", srgb(196, 60, 110)), ("SAVDO", srgb(26, 120, 150)), ("UY JIHOZ", srgb(120, 80, 50)),
             ("MEVA", srgb(70, 140, 40)), ("SOAT", srgb(30, 30, 34)), ("ZARGAR", srgb(150, 110, 40)), ("TELEFON", srgb(40, 60, 120))]
    si = 0
    for (xa, xb) in ((-69.0, AX0), (AX1, 62.0)):
        za, zb = FZ, (FZ if xb < 60 else 31.5)
        w = xb - xa
        n = max(1, int(w / 11.0))
        part = L("tmp")
        for i in range(n):
            a_, b_ = -w / 2 + i * w / n, -w / 2 + (i + 1) * w / n
            part.box(a_, y0, -0.05, a_ + 0.45, GF, 0.25, "aluminium", DARK, skip=("back",))          # pier between units
            part.poly([(a_ + 0.45, y0, -0.15), (b_, y0, -0.15), (b_, 4.4, -0.15), (a_ + 0.45, 4.4, -0.15)], "glass",
                      ((b_ - a_) / 4, 1.0, (i * 0.37 + xa * 0.01) % 1.0, GLASS_CW), uvs=[(0, 0), (1, 0), (1, 1), (0, 1)])
            for k in range(1, 4):   # glazing bars
                xx = a_ + 0.45 + (b_ - a_ - 0.45) * k / 4
                part.box(xx - 0.04, y0, -0.15, xx + 0.04, 4.4, -0.05, "aluminium", DARK, skip=("back",))
            dc = (a_ + b_) / 2       # doors
            for ex in (dc - 1.1, dc - 0.03, dc + 1.04):      # glass double door: frame bars, head and push bars
                part.box(ex, y0, -0.12, ex + 0.06, 2.6, -0.04, "aluminium", srgb(70, 74, 80), skip=("back",))
            part.box(dc - 1.1, 2.54, -0.12, dc + 1.1, 2.62, -0.04, "aluminium", srgb(70, 74, 80), skip=("back",))
            part.box(dc - 0.9, 1.0, -0.04, dc + 0.9, 1.05, 0.0, "aluminium", srgb(200, 204, 208), skip=("back",))
            nm, colr = SHOPS[si % len(SHOPS)]
            si += 1
            part.box(a_ + 0.45, 4.4, -0.1, b_, GF, 0.1, "paint_white", colr, skip=("back",))
            sign_text(part, nm, dc, 4.75, 0.1, 0.9, col=srgb(250, 248, 240), back=None, center=True)
        part.box(-w / 2, GF, 0.0, w / 2, GF + 0.35, 2.6, "paint_white", srgb(236, 236, 234))                     # canopy
        part.box(-w / 2, GF + 0.35, 0.0, w / 2, GF + 0.5, 0.15, "aluminium", GOLD, skip=("back",))                # gold accent line
        place(m, part, (xa, za), (xb, zb))
        # real mall (photos): flat orange wall to the parapet, dark bronze brand boards on it, an ornament frieze over the canopy
        clad_wall(m, (xa, za + 0.01), (xb, zb + 0.01), GF + 0.5, H + 1.1, 0.7 if xa < 0 else 0.2, win=False, tones=SOHIL_OR, pw=3.2, mat="plastic_white")
        part = L("tmp")
        part.box(-w / 2 - 0.1, H + 1.1, -0.3, w / 2 + 0.1, H + 1.35, 0.25, "aluminium", srgb(236, 160, 70), skip=("back",))   # parapet cap
        # ornament frieze: bronze rails, square cells, a diamond in every cell (own girih-like lattice)
        fy0, fy1 = GF + 0.55, GF + 1.75
        part.box(-w / 2, fy0, 0.0, w / 2, fy1, 0.06, "aluminium", srgb(214, 172, 96), skip=("back",))
        for yy in (fy0, fy1 - 0.1):
            part.box(-w / 2, yy, 0.06, w / 2, yy + 0.1, 0.16, "aluminium", srgb(92, 66, 44), skip=("back",))
        nc = int(w / 1.2)
        cy = (fy0 + fy1) / 2
        for i in range(nc + 1):
            x = -w / 2 + i * w / nc
            part.box(x - 0.04, fy0, 0.06, x + 0.04, fy1, 0.14, "aluminium", srgb(92, 66, 44), skip=("back",))
            if i < nc:
                xc, r = x + w / nc / 2, 0.42
                part.quad((xc, cy - r, 0.1), (xc + r, cy, 0.1), (xc, cy + r, 0.1), (xc - r, cy, 0.1), "aluminium", srgb(110, 78, 50))
                part.quad((xc, cy - r * 0.5, 0.11), (xc + r * 0.5, cy, 0.11), (xc, cy + r * 0.5, 0.11), (xc - r * 0.5, cy, 0.11), "aluminium", srgb(214, 172, 96))
        # brand boards: dark bronze panels with invented shop names, clustered unevenly (not a grid)
        BRANDS = [["NAVRO'Z", "OQ TOSH", "LOLA", "SHAHZODA"], ["ZAMON", "OYDIN", "BARHAT"], ["KAMALAK", "SADO", "IPAK YO'L", "BOG'BON"],
                  ["CHINOR", "MOVIY"], ["SAMO", "YULDUZ", "ANOR"]]
        bx = -w / 2 + 3.0
        bi = 0 if xa < 0 else 2
        while bx < w / 2 - 8.0:
            bw = 11.0 + 4.0 * ((bi * 7) % 3) / 2.0
            bh = 6.2 if bi % 2 == 0 else 5.0
            by = GF + 2.6 + (1.2 if bi % 3 == 1 else 0.0)
            if bx + bw > w / 2 - 2.0:
                break
            part.box(bx, by, 0.0, bx + bw, by + bh, 0.22, "door_steel", srgb(70, 50, 38), skip=("back",))
            part.box(bx - 0.08, by - 0.08, 0.0, bx + bw + 0.08, by + bh + 0.08, 0.12, "aluminium", srgb(150, 120, 80), skip=("back",))
            names = BRANDS[bi % len(BRANDS)]
            cols = 2
            rows = (len(names) + 1) // 2
            for k, nm in enumerate(names):
                cx = bx + bw * (0.27 + 0.46 * (k % cols)) if len(names) > 1 else bx + bw / 2
                cyy = by + bh * (1.0 - (k // cols + 0.62) / rows)
                tc = srgb(248, 244, 232) if k % 3 else srgb(236, 196, 120)
                sign_text(part, nm, cx, cyy - 0.5, 0.24, 1.0 if len(nm) < 7 else 0.78, col=tc, back=None, center=True)
            bx += bw + 4.0 + 4.0 * ((bi * 3) % 2)
            bi += 1
        place(m, part, (xa, za), (xb, zb))
    # entrance atrium: glass box 5 m out, white portal surround, dark name band with big letters, canopy, doors
    AZ = FZ + 5.0
    m.prism(rect2(AX0 - 2.0, FZ, AX1 + 2.0, AZ + 1.0), 0.0, y0, "marble", srgb(176, 178, 180))
    curtain(m, rect2(AX0 + 1.2, FZ - 0.5, AX1 - 1.2, AZ - 0.2), y0, H - 3.0, 4.2, kind=GLASS_CW, spandrel=0.25, frame=srgb(232, 234, 236), seed=0.4)
    for sx in (AX0, AX1 - 1.2):
        m.box(sx, y0, FZ, sx + 1.2, H + 2.0, AZ + 0.4, "paint_white", srgb(246, 246, 244))
    m.box(AX0, H - 3.0, FZ, AX1, H + 2.0, AZ + 0.4, "paint_white", DARK)
    sign_text(m, "RIVIER", 0.0, H - 2.2, AZ + 0.4, 3.4, col=srgb(255, 250, 240), back=None, center=True)
    m.box(AX0 - 0.2, H + 2.0, FZ, AX1 + 0.2, H + 2.4, AZ + 0.6, "paint_white", srgb(246, 246, 244))
    m.box(AX0 - 4.0, 5.2, AZ - 0.2, AX1 + 4.0, 5.55, AZ + 6.5, "paint_white", srgb(244, 244, 242))      # canopy
    for x in (AX0 - 3.2, AX1 + 3.2):
        m.column(x, AZ + 5.8, y0, 5.2, 0.2, "aluminium", WHITE, seg=10, base=False)
    for x in (-7.0, 0.0, 7.0):          # three revolving doors (glass drums with a dark cap)
        for j in range(16):
            a0, a1 = math.pi * j / 16, math.pi * (j + 1) / 16      # front half drum, glass between thin posts
            p0 = (x + 1.6 * math.cos(a0), AZ - 0.2 + 1.6 * math.sin(a0))
            p1 = (x + 1.6 * math.cos(a1), AZ - 0.2 + 1.6 * math.sin(a1))
            m.poly([(p1[0], y0, p1[1]), (p0[0], y0, p0[1]), (p0[0], 2.7, p0[1]), (p1[0], 2.7, p1[1])], "glass",
                   (0.16, 0.6, 0.1 * j, GLASS_CW), uvs=[(0, 0), (1, 0), (1, 1), (0, 1)])
        m.column(x, AZ - 0.2, y0, 2.7, 0.09, "aluminium", srgb(200, 204, 208), seg=8, base=False)
        m.poly([(x - 1.5, y0, AZ - 0.2), (x + 1.5, y0, AZ - 0.2), (x + 1.5, 2.7, AZ - 0.2), (x - 1.5, 2.7, AZ - 0.2)], "glass",
               (0.75, 0.6, 0.5, GLASS_CW), uvs=[(0, 0), (1, 0), (1, 1), (0, 1)])     # door wing
        m.lathe(x, AZ - 0.2, [(1.62, 2.7), (1.62, 3.0), (0.0, 3.05)], 16, "aluminium", DARK)
    # roof: bitumen, parapet, skylights, HVAC units; cinema box at the west end
    m.hpoly(FP, H, "bitumen", srgb(90, 90, 92))
    for i in range(len(FP)):
        a_, b_ = FP[i], FP[(i + 1) % len(FP)]
        if a_[0] > 25 and b_[0] > 25 and not (a_[1] > 31 and b_[1] > 31):
            continue
        dx, dz = b_[0] - a_[0], b_[1] - a_[1]
        ln = math.hypot(dx, dz)
        nx, nz = dz / ln * 0.3, -dx / ln * 0.3
        m.prism([a_, b_, (b_[0] - nx, b_[1] - nz), (a_[0] - nx, a_[1] - nz)], H, H + 1.1, "paint_white", srgb(230, 230, 228))
    for k in range(5):
        x = -24.0 + k * 12.0
        m.box(x - 1.3, H, -4.1, x + 1.3, H + 1.2, 4.1, "aluminium", srgb(190, 196, 202), skip=("top", "bottom"))
        m.poly([(x - 1.3, H + 1.2, 4.1), (x + 1.3, H + 1.2, 4.1), (x + 1.3, H + 1.2, -4.1), (x - 1.3, H + 1.2, -4.1)], "glass", (0.6, 2.0, 0.2 * k, GLASS_CW), uvs=[(0, 0), (1, 0), (1, 1), (0, 1)])
    for (x, z) in ((-10, -24), (-3, -24), (4, -24), (11, -24), (18, -20), (30, -22), (40, -18)):
        m.box(x - 2.0, H, z - 1.4, x + 2.0, H + 1.8, z + 1.4, "corrugated", srgb(176, 180, 184))
    CX0, CX1, CZ0, CZ1, CH = -66.0, -30.0, -31.0, 12.0, H + 8.0
    clad_wall(m, (CX0, CZ1), (CX1, CZ1), H, CH, 0.9, win=False, tones=SOHIL_OR, pw=3.2, mat="plastic_white")
    clad_wall(m, (CX1, CZ1), (CX1, CZ0), H, CH, 0.3, win=False, tones=SOHIL_OR, pw=3.2, mat="plastic_white")
    clad_wall(m, (CX1, CZ0), (CX0, CZ0), H, CH, 0.5, win=False, tones=SOHIL_OR, pw=3.2, mat="plastic_white")
    clad_wall(m, (CX0, CZ0), (CX0, CZ1), H, CH, 0.6, win=False, tones=SOHIL_OR, pw=3.2, mat="plastic_white")
    m.hpoly(rect2(CX0, CZ0, CX1, CZ1), CH, "bitumen", srgb(90, 90, 92))
    m.box(CX0 + 2.0, H + 1.5, CZ1, CX1 - 2.0, CH - 1.0, CZ1 + 0.12, "paint_white", DARK, skip=("back",))
    sign_text(m, "KINO", (CX0 + CX1) / 2, H + 3.0, CZ1 + 0.12, 3.0, col=srgb(236, 190, 90), back=None, center=True)
    m.col += [(-69.0, 0.0, -34.3, 26.3, H, 34.3), (26.3, 0.0, -30.0, 66.0, H, 31.5), (AX0, 0.0, FZ, AX1, H, AZ + 0.4), (CX0, H, CZ0, CX1, CH, CZ1)]
    # planted walk along the front (the parking lot itself is OSM data and the map draws it)
    p = L("plaza")
    p.hpoly(rect2(-69.0, FZ, 62.0, FZ + 9.0), 0.06, "marble", srgb(172, 174, 176))
    for x in range(-63, 60, 9):
        if AX0 - 6.0 < x < AX1 + 6.0:
            continue
        if (x // 9) % 2 == 0:       # planter with clipped shrubs
            p.prism(rect2(x - 2.0, FZ + 5.6, x + 2.0, FZ + 7.4), 0.0, 0.55, "limestone", srgb(170, 166, 160))
            p.hpoly(rect2(x - 1.8, FZ + 5.8, x + 1.8, FZ + 7.2), 0.5, "plaster", srgb(70, 60, 44))
            for k in range(3):
                p.prism(oct_(x - 1.2 + k * 1.2, FZ + 6.5, 0.55, 8), 0.5, 1.2 + 0.15 * (k % 2), "plaster", srgb(58, 98, 44))
        else:                        # bench + lamp
            p.box(x - 1.0, 0.42, FZ + 6.3, x + 1.0, 0.5, FZ + 6.8, "wood_boards", srgb(150, 96, 56))
            for ex in (x - 0.85, x + 0.85):
                p.box(ex - 0.05, 0.06, FZ + 6.3, ex + 0.05, 0.42, FZ + 6.8, "door_steel", srgb(40, 44, 48))
            p.column(float(x), FZ + 8.3, 0.06, 6.0, 0.09, "door_steel", srgb(60, 64, 70), seg=6, base=False)
            p.box(x - 0.6, 6.0, FZ + 8.1, x + 0.6, 6.2, FZ + 8.5, "door_steel", srgb(60, 64, 70))
    for k, x in enumerate((AX1 + 6.0, AX1 + 8.0, AX1 + 10.0)):    # flagpoles
        p.column(x, FZ + 8.0, 0.06, 11.0, 0.07, "aluminium", WHITE, seg=6, base=False)
        p.box(x + 0.05, 9.0, FZ + 7.98, x + 2.4, 10.6, FZ + 8.02, "plastic_white", (srgb(30, 110, 190), srgb(240, 240, 240), srgb(40, 140, 70))[k])
    for k in range(6):                # bicycle hoops
        x = AX0 - 10.0 + k * 0.9
        p.box(x - 0.03, 0.06, FZ + 2.2, x + 0.03, 0.85, FZ + 2.26, "door_steel", srgb(60, 64, 70))
    return [m, p]


# ------------------------------------------------------------------ Nest One (Toshkent Siti, 2024)

def chamfer_rect(hx, hz, c):
    return ccw([(hx, hz - c), (hx - c, hz), (-hx + c, hz), (-hx, hz - c), (-hx, -hz + c), (-hx + c, -hz), (hx - c, -hz), (hx, -hz + c)])


def build_nest():
    """Nest One, the tallest building in Uzbekistan (266.5 m, 51 floors, Toshkent Siti lot 4). From photos
    (Wikimedia Commons, view only): dark blue-grey glass with a light mullion grid, copper vertical bands up
    the cut corners, the top narrows in four setbacks to an open crown frame; glass podium; two lower towers
    beside it (white-grid residential one, blue glass one). Footprint = OSM podium 184 x 61 m; +Z = front."""
    m = L("nest")
    PX, PZ = 90.0, 29.0
    COPPER = srgb(184, 104, 66)
    FRAME = srgb(150, 160, 172)
    m.prism(rect2(-PX - 1.0, -PZ - 1.0, PX + 1.0, PZ + 1.0), 0.0, 0.35, "limestone", srgb(196, 192, 184))
    curtain(m, rect2(-PX, -PZ, PX, PZ), 0.35, 22.0, 5.4, kind=GLASS_CW, spandrel=0.9, frame=srgb(120, 126, 132), seed=0.2)
    m.prism(rect2(-PX - 0.4, -PZ - 0.4, PX + 0.4, PZ + 0.4), 22.0, 23.2, "paint_white", srgb(226, 228, 228))

    def fins(plan, y0, y1, step, col, d=0.35, w=0.16):
        plan = ccw(plan)
        for i in range(len(plan)):
            (x0, z0), (x1, z1) = plan[i], plan[(i + 1) % len(plan)]
            L_ = math.hypot(x1 - x0, z1 - z0)
            if L_ < 5.0:
                continue
            tx, tz = (x1 - x0) / L_, (z1 - z0) / L_
            nx, nz = tz, -tx
            if nx * (x0 + x1) + nz * (z0 + z1) < 0:
                nx, nz = -nx, -nz
            k = max(1, int(L_ / step))
            for j in range(1, k):
                x, z = x0 + tx * L_ * j / k, z0 + tz * L_ * j / k
                q = [(x - tx * w, z - tz * w), (x + tx * w, z + tz * w), (x + tx * w + nx * d, z + tz * w + nz * d), (x - tx * w + nx * d, z - tz * w + nz * d)]
                m.prism(q, y0, y1, "aluminium", col)

    def corners(plan, y0, y1, col, d=0.7):
        """Copper band over each short chamfer side, standing proud of the glass."""
        plan = ccw(plan)
        for i in range(len(plan)):
            (x0, z0), (x1, z1) = plan[i], plan[(i + 1) % len(plan)]
            L_ = math.hypot(x1 - x0, z1 - z0)
            if L_ > 6.0:
                continue
            tx, tz = (x1 - x0) / L_, (z1 - z0) / L_
            nx, nz = tz, -tx
            if nx * (x0 + x1) + nz * (z0 + z1) < 0:
                nx, nz = -nx, -nz
            mx, mz = (x0 + x1) / 2, (z0 + z1) / 2      # a 1.6 m strip down the middle of the cut corner (photos: thin copper line)
            a0, a1 = (mx - tx * 0.8, mz - tz * 0.8), (mx + tx * 0.8, mz + tz * 0.8)
            m.prism([a0, a1, (a1[0] + nx * d, a1[1] + nz * d), (a0[0] + nx * d, a0[1] + nz * d)], y0, y1, "paint_white", col)

    # main tower: four stages, each narrower; copper bands on the cut corners all the way up
    stages = [(23.2, 266.5 - 70.0, 22.0, 18.5, 3.2), (266.5 - 70.0, 266.5 - 44.0, 19.0, 15.5, 4.0),
              (266.5 - 44.0, 266.5 - 22.0, 15.5, 12.0, 4.0), (266.5 - 22.0, 266.5 - 9.0, 11.0, 8.0, 3.0)]
    for k, (y0, y1, hx, hz, c) in enumerate(stages):
        plan = chamfer_rect(hx, hz, c)
        curtain(m, plan, y0, y1, 4.4, kind=GLASS_CW, spandrel=0.75, frame=FRAME, seed=0.31 * k)
        fins(plan, y0, y1, 3.0, srgb(206, 212, 218))
        corners(plan, y0, y1 + 0.8, COPPER)
        m.prism(chamfer_rect(hx + 0.3, hz + 0.3, c), y1, y1 + 0.8, "paint_white", srgb(222, 226, 228))
    # open crown frame on top: four corner posts and two rings
    hx, hz = 9.5, 6.5
    y0, y1 = 266.5 - 8.2, 266.5
    for sx in (-1, 1):
        for sz in (-1, 1):
            m.prism(rect2(sx * hx - 0.9, sz * hz - 0.9, sx * hx + 0.9, sz * hz + 0.9), y0, y1, "paint_white", COPPER)
    for yy in (y0 + 3.5, y1 - 1.0):
        for a, b in [((-hx, -hz), (hx, -hz)), ((hx, -hz), (hx, hz)), ((hx, hz), (-hx, hz)), ((-hx, hz), (-hx, -hz))]:
            dx, dz = b[0] - a[0], b[1] - a[1]
            ln = math.hypot(dx, dz)
            nx, nz = -dz / ln * 0.4, dx / ln * 0.4
            m.prism([(a[0] - nx, a[1] - nz), (b[0] - nx, b[1] - nz), (b[0] + nx, b[1] + nz), (a[0] + nx, a[1] + nz)], yy, yy + 1.0, "aluminium", srgb(214, 218, 222))
    m.prism(rect2(-4.0, -3.0, 4.0, 3.0), y0, y0 + 2.0, "aluminium", srgb(90, 96, 104))   # roof plant box inside the crown
    # white-grid residential tower (east end) and blue glass tower (west end)
    E = rect2(54.0, -12.0, 80.0, 12.0)
    curtain(m, E, 23.2, 104.0, 3.3, kind=GLASS_CW, spandrel=1.1, frame=srgb(236, 238, 238), seed=0.7)
    fins(E, 23.2, 104.0, 2.4, srgb(242, 242, 240), d=0.45, w=0.22)
    m.prism(rect2(53.6, -12.4, 80.4, 12.4), 104.0, 106.0, "paint_white", srgb(240, 240, 238))
    Wt = chamfer_rect(12.0, 11.0, 2.5)
    Wt = [(x - 66.0, z) for x, z in Wt]
    curtain(m, Wt, 23.2, 92.0, 3.6, kind=GLASS_CW, spandrel=0.55, frame=srgb(70, 96, 136), seed=0.9)
    fins(Wt, 23.2, 92.0, 3.0, srgb(110, 140, 176))
    m.prism([(x - 66.0, z) for x, z in chamfer_rect(12.3, 11.3, 2.5)], 92.0, 93.4, "paint_white", srgb(226, 228, 230))
    m.col += [(-PX - 1.0, 0.0, -PZ - 1.0, PX + 1.0, 23.2, PZ + 1.0), (-22.0, 23.2, -18.5, 22.0, 266.5, 18.5),
              (54.0, 23.2, -12.0, 80.0, 106.0, 12.0), (-78.0, 23.2, -11.0, -54.0, 93.4, 11.0)]
    pl = plaza("plaza", -PX - 4.0, PZ + 1.0, PX + 4.0, PZ + 16.0, "limestone", (0.82, 0.8, 0.76, 0))
    return [m, pl]


BUILD = {"minor": build_minor, "kokaldosh": build_kokaldosh, "hazrati_imom": build_hazrati_imom, "navoi": build_navoi, "ezgulik": build_ezgulik, "hilton": build_hilton, "dostlik": build_dostlik, "bunyodkor": build_bunyodkor, "taxtapul": build_taxtapul, "hovendi": build_hovendi, "kaldirgochbiy": build_kaldirgochbiy, "yunusxon": build_yunusxon, "chorsu": build_chorsu, "amir_temur": build_amir_temur, "barakxon": build_barakxon, "muyi_muborak": build_muyi_muborak, "tilla_shayx": build_tilla_shayx, "kaffol_shoshiy": build_kaffol_shoshiy, "islom_markazi": build_islom_markazi, "juma": build_juma, "sohil": build_sohil, "nest": build_nest, "muftiyat": build_muftiyat}


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    name = argv[0] if argv else "minor"
    out = argv[1] if len(argv) > 1 else "assets/bldkit/lm_%s.glb" % name
    global DEEP
    DEEP = name in DEEP_KEYS
    mods = BUILD[name]()
    export(mods, out)
    with open(out.replace(".glb", ".col"), "w") as f:
        for m in mods:
            for b in m.col:
                f.write(" ".join("%.2f" % v for v in b) + "\n")
            for (x, z, k) in m.trees:
                f.write("T %.2f %.2f %d\n" % (x, z, k))
            for (a, b) in m.lamps:     # vertex ranges: any later shift of m.v is already in them
                vs = m.v[a:b]
                cen = [sum(q[i] for q in vs) / len(vs) for i in range(3)]
                ext = [max(q[i] for q in vs) - min(q[i] for q in vs) for i in range(3)]
                f.write("P %.2f %.2f %.2f %.2f %.2f %.2f\n" % tuple(cen + ext))   # centre + size (game draws a lit head over it)


if __name__ == "__main__":
    main()
