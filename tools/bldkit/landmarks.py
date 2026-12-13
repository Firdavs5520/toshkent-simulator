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

GLASS_HALL = 0.65     # big lit hall behind lattice (mosques, theatre)

WHITE = (1.0, 1.0, 1.0, 0)
MARBLE = (1.0, 1.0, 1.0, 0)
SKY = srgb(120, 196, 226)           # Minor dome: light sky blue glaze
TURQ = srgb(30, 160, 176)
COBALT = srgb(26, 62, 150)
OCHRE = srgb(214, 160, 60)
CREAM = srgb(244, 236, 214)


class L(Mod):
    """Mod with landmark helpers. smooth: indices of faces to shade smooth (domes, columns)."""

    def __init__(self, name):
        super().__init__(name)
        self.smooth = set()
        self.col = []        # collision boxes in local space: (x0, y0, z0, x1, y1, z1)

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
            pass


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
                uv2.data[li].uv = (reg + 0.5, 0.0)
            col.data[li].color = c
    me.validate()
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
    # ---- recentre: footprint centre at origin (platform spans z -34..30)
    zc = (PZ0 + PZ1) / 2
    m.v = [(x, y, z - zc) for (x, y, z) in m.v]
    m.col = [(a, b, c - zc, d, e, f - zc) for (a, b, c, d, e, f) in m.col]
    return [m]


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


BUILD = {"minor": build_minor}


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    name = argv[0] if argv else "minor"
    out = argv[1] if len(argv) > 1 else "assets/bldkit/lm_%s.glb" % name
    mods = BUILD[name]()
    export(mods, out)
    with open(out.replace(".glb", ".col"), "w") as f:
        for m in mods:
            for b in m.col:
                f.write(" ".join("%.2f" % v for v in b) + "\n")


if __name__ == "__main__":
    main()
