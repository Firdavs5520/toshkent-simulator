"""Turns the smooth body into a painted shell with real panel gaps, separate doors/hood/trunk and glass."""
import bpy, bmesh, math
from mathutils import Vector
from common import *
import body as B


def rr(z):
    w, zb, zs, zbelt, zt, wr = B.params(z)
    zbelt = max(zbelt, zs + 0.025)
    zt = max(zt, zbelt + 0.012)
    r = max(0.008, min(0.07, (zt - zbelt) * 0.22))
    return zt, r, zbelt


def rail(z, d):
    zt, r, _ = rr(z)
    return zt - r - d


def belt(z):
    return rr(z)[2]


def frange(a, b, n):
    return [a + (b - a) * i / (n - 1) for i in range(n)]


# ---------------------------------------------------------------- outlines (side view: (Z, Y))
SELF = [False]
FD_FRONT, FD_REAR = 0.935, -0.20        # front door
RD_REAR_BELT = -1.12


def a_pillar_z(y_target, d):
    """z on the A-pillar line where rail(z, d) == y_target (search front part)"""
    best = None
    for i in range(400):
        z = 0.1 + i * 0.0025
        if rail(z, d) <= y_target:
            return z
    return 0.98


def front_door_poly():
    pts = [(FD_FRONT, 0.30), (FD_FRONT + 0.012, 0.66), (0.972, 0.94), (0.975, belt(0.975) + 0.02)]
    for z in frange(0.96, FD_REAR, 26):
        pts.append((z, rail(z, 0.008)))
    pts.append((FD_REAR, 0.30))
    return pts


def rear_door_poly():
    z0 = FD_REAR - 0.0017
    pts = [(z0, 0.30)]
    for z in frange(z0, -0.86, 20):
        pts.append((z, rail(z, 0.008)))
    pts += [(RD_REAR_BELT, belt(RD_REAR_BELT) - 0.004), (-1.105, 0.82), (-1.06, 0.70), (-0.98, 0.615),
            (-0.915, 0.53), (-0.88, 0.43), (-0.865, 0.30)]
    return pts


def front_window_poly():
    d = 0.045
    zs = a_pillar_z(belt(0.7) + 0.02, d)
    zfront = min(zs, 0.72)
    pts = [(zfront, belt(zfront) + 0.019), (zfront, min(rail(zfront, d), belt(zfront) + 0.09))]
    for z in frange(zfront - 0.01, -0.145, 22):
        y = rail(z, d)
        if y > belt(z) + 0.05:
            pts.append((z, y))
    pts.append((-0.145, belt(-0.145) + 0.019))
    for z in frange(-0.10, zfront - 0.02, 8):
        pts.append((z, belt(z) + 0.019))
    return pts


def rear_window_poly():
    d = 0.045
    pts = []
    for z in frange(-0.255, -0.79, 14):
        pts.append((z, rail(z, d)))
    pts.append((-0.79, belt(-0.79) + 0.019))
    for z in frange(-0.74, -0.30, 6):
        pts.append((z, belt(z) + 0.019))
    pts.append((-0.255, belt(-0.255) + 0.019))
    return pts


def quarter_poly():
    d = 0.045
    top = rail(-0.835, d)
    zr = -1.085
    return [(-0.835, belt(-0.835) + 0.019), (-0.835, top), (-0.86, rail(-0.86, d) - 0.004),
            (zr, belt(zr) + 0.024), (-0.95, belt(-0.95) + 0.019)]


def windshield_poly():
    """top view (X, Z)"""
    pts = []
    for z in frange(0.975, 0.135, 18):
        w, zb, zs, zbelt, zt, wr = B.params(z)
        pts.append((wr - 0.05 - 0.02 * (1 - (z - 0.135) / 0.84), z))
    left = [(-x, z) for (x, z) in reversed(pts)]
    return pts + left


def backlight_poly():
    pts = []
    for z in frange(-1.045, -1.69, 14):
        w, zb, zs, zbelt, zt, wr = B.params(z)
        pts.append((wr - 0.06, z))
    left = [(-x, z) for (x, z) in reversed(pts)]
    return pts + left


def hood_poly():
    r = [(0.0, 2.137), (0.33, 2.127), (0.56, 2.09), (0.685, 2.01), (0.738, 1.85), (0.752, 1.5), (0.75, 1.15),
         (0.745, 1.05)]
    return r + [(-x, z) for (x, z) in reversed(r[1:])] + [(0.0, 1.05)][:0]


def pip(pt, poly):
    x, y = pt
    ins = False
    n = len(poly)
    for i in range(n):
        x1, y1 = poly[i]
        x2, y2 = poly[(i + 1) % n]
        if (y1 > y) != (y2 > y):
            if x < x1 + (y - y1) * (x2 - x1) / (y2 - y1):
                ins = not ins
    return ins


# ---------------------------------------------------------------- build
def make_shell(o, M):
    o.data.materials.append(M["inner"])
    o.data.materials.append(M["black"])
    add_mod(o, 'SOLIDIFY', thickness=0.009, offset=-1.0, material_offset=1, material_offset_rim=1, use_even_offset=True)
    apply_all(o)


def cut(o, cutter, M, mat="inner"):
    cutter.data.materials.append(M[mat])
    m = o.modifiers.new("bool", 'BOOLEAN')
    m.operation = 'DIFFERENCE'
    m.object = cutter
    m.solver = 'EXACT'
    m.material_mode = 'TRANSFER'
    m.use_self = SELF[0]
    with bpy.context.temp_override(object=o, active_object=o):
        bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.data.objects.remove(cutter, do_unlink=True)


def cylinder_x(name, zc, yc, r, x0, x1, segs=48):
    poly = [(zc + r * math.cos(2 * math.pi * i / segs), yc + r * math.sin(2 * math.pi * i / segs)) for i in range(segs)]
    return prism_from_poly(name, poly, None, x0, x1, plane="zy")


def cut_all(o, M):
    for zc in (B.AXF, B.AXR):
        for s in (1, -1):
            cut(o, cylinder_x("arch", zc, 0.335, 0.385, 0.60 * s, 1.3 * s), M)
    for s in (1, -1):
        lo, hi = (0.42, 1.3) if s > 0 else (-1.3, -0.42)
        cut(o, band_obj("seam_fd", front_door_poly(), lo, hi, "zy", 0.0028), M)
        cut(o, band_obj("seam_rd", rear_door_poly(), lo, hi, "zy", 0.0028), M)
        lo2, hi2 = (0.36, 1.3) if s > 0 else (-1.3, -0.36)
        cut(o, band_obj("win_f", front_window_poly(), lo2, hi2, "zy", 0.0025), M, "black")
        cut(o, band_obj("win_r", rear_window_poly(), lo2, hi2, "zy", 0.0025), M, "black")
        cut(o, band_obj("win_q", quarter_poly(), lo2, hi2, "zy", 0.0025), M, "black")
    cut(o, band_obj("seam_hood", hood_poly(), 0.70, 1.32, "xz", 0.0028), M)
    cut(o, band_obj("seam_trunk1", [(0.665, -2.6), (0.665, -1.715), (0.42, -1.705), (-0.42, -1.705), (-0.665, -1.715), (-0.665, -2.6)],
                    0.99, 1.32, "xz", 0.0028, closed=False), M)
    cut(o, band_obj("seam_trunk2", [(0.6635, 1.32), (0.6635, 0.745), (0.5, 0.728), (-0.5, 0.728), (-0.6635, 0.745), (-0.6635, 1.32)],
                    -2.7, -2.07, "xy", 0.0028, closed=False), M)
    cut(o, band_obj("win_ws", windshield_poly(), 0.95, 1.75, "xz", 0.0025), M, "black")
    cut(o, band_obj("win_bl", backlight_poly(), 0.95, 1.75, "xz", 0.0025), M, "black")


def classify(o, M):
    """split loose parts; returns dict name -> object"""
    bpy.context.view_layer.objects.active = o
    for ob in bpy.context.view_layer.objects:
        ob.select_set(False)
    o.select_set(True)
    with bpy.context.temp_override(active_object=o, selected_editable_objects=[o], object=o):
        bpy.ops.object.mode_set(mode='EDIT')
        bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.mesh.separate(type='LOOSE')
        bpy.ops.object.mode_set(mode='OBJECT')
    parts = [ob for ob in bpy.context.scene.objects if ob.name.startswith("body")]
    out = {}
    sides = {}
    parts.sort(key=lambda p: -len(p.data.vertices))
    for pi, p in enumerate(parts):
        vs = [CI @ v.co.to_4d() for v in p.data.vertices]  # back to game coords
        n = len(vs)
        cx = sum(v.x for v in vs) / n
        cy = sum(v.y for v in vs) / n
        cz = sum(v.z for v in vs) / n
        ext = max(max(v.z for v in vs) - min(v.z for v in vs), max(v.y for v in vs) - min(v.y for v in vs))
        side = "l" if cx > 0 else "r"   # +X = driver = left
        name = None
        if pi == 0:
            name = "body"
        elif abs(cx) > 0.4 and ext > 0.5 and cy < 1.0 and -0.25 < cz < 1.0 and n > 800:
            name = "door_f" + side
        elif abs(cx) > 0.4 and ext > 0.5 and cy < 1.0 and -1.2 < cz <= -0.15 and n > 800:
            name = "door_r" + side
        elif cy > 0.85 and cz > 1.1 and n > 800:
            name = "hood"
        elif cz < -1.75 and cy > 0.7 and n > 800:
            name = "trunk"
        elif abs(cx) > 0.4 and cy > 1.0:
            if cz > -0.2:
                name = "glass_f" + side
            elif cz > -0.81:
                name = "glass_r" + side
            else:
                name = "glass_q" + side
        elif abs(cx) < 0.3 and cy > 1.1 and cz > 0.0:
            name = "glass_ws"
        elif abs(cx) < 0.3 and cy > 1.0 and cz < -0.9:
            name = "glass_bl"
        if name is None or name in out:
            print("SLIVER", p.name, n, round(cx, 2), round(cy, 2), round(cz, 2), ext)
            name = (name or "sliver") + "_" + str(len(out))
        p.name = name
        out[name] = p
        print("PART", name, n, round(cx, 2), round(cy, 2), round(cz, 2))
    return out
