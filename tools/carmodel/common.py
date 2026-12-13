"""Shared helpers for the procedural 'Kobra' sedan (Cobalt-like). Game coords: X lateral (+X = driver/left),
Y up, Z forward. Blender coords: (X, -Z, Y). glTF export maps Blender back to game coords."""
import bpy, bmesh, math
from mathutils import Vector, Matrix


def g2b(p):
    return Vector((p[0], -p[2], p[1]))


C = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # game -> blender
CI = C.inverted()


def gmat(m):
    """game-space 4x4 transform -> blender matrix_world"""
    return C @ m @ CI


def pchip(keys, x):
    """monotone cubic interpolation through sorted (x, y) keys"""
    xs = [k[0] for k in keys]
    ys = [k[1] for k in keys]
    n = len(xs)
    if x <= xs[0]:
        return ys[0]
    if x >= xs[-1]:
        return ys[-1]
    h = [xs[i + 1] - xs[i] for i in range(n - 1)]
    d = [(ys[i + 1] - ys[i]) / h[i] for i in range(n - 1)]
    m = [0.0] * n
    m[0] = d[0]
    m[-1] = d[-1]
    for i in range(1, n - 1):
        if d[i - 1] * d[i] <= 0:
            m[i] = 0.0
        else:
            w1 = 2 * h[i] + h[i - 1]
            w2 = h[i] + 2 * h[i - 1]
            m[i] = (w1 + w2) / (w1 / d[i - 1] + w2 / d[i])
    i = 0
    while xs[i + 1] < x:
        i += 1
    t = (x - xs[i]) / h[i]
    t2, t3 = t * t, t * t * t
    return ((2 * t3 - 3 * t2 + 1) * ys[i] + (t3 - 2 * t2 + t) * h[i] * m[i]
            + (-2 * t3 + 3 * t2) * ys[i + 1] + (t3 - t2) * h[i] * m[i + 1])


def smooth(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def lerp(a, b, t):
    return a + (b - a) * t


# ---------------------------------------------------------------- materials
MATS = {}


def material(name, color, rough=0.5, metal=0.0, alpha=1.0, emit=None, emit_k=0.0, coat=0.0, double=False):
    if name in MATS:
        return MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if alpha < 1.0:
        b.inputs["Alpha"].default_value = alpha
        try:
            m.surface_render_method = 'BLENDED'
        except Exception:
            pass
        m.blend_method = 'BLEND'
    if emit is not None:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = emit_k
    if coat > 0:
        b.inputs["Coat Weight"].default_value = coat
        b.inputs["Coat Roughness"].default_value = 0.04
    m.use_backface_culling = not double
    m.diffuse_color = (*color, alpha)
    MATS[name] = m
    return m


def mats():
    return {
        "paint": material("paint", (0.86, 0.87, 0.86), 0.32, 0.05, coat=1.0),
        "inner": material("inner_dark", (0.045, 0.045, 0.05), 0.8),
        "black": material("trim_black", (0.025, 0.025, 0.027), 0.55),
        "gloss": material("gloss_black", (0.01, 0.01, 0.012), 0.12),
        "chrome": material("chrome", (0.92, 0.93, 0.95), 0.08, 1.0),
        "glass": material("glass", (0.02, 0.028, 0.032), 0.03, 0.15, alpha=0.72, double=True),
        "lens": material("lens_clear", (0.9, 0.92, 0.95), 0.02, 0.0, alpha=0.16, double=True),
        "reflector": material("lamp_reflector", (0.85, 0.86, 0.88), 0.18, 1.0),
        "lamp_dark": material("lamp_housing", (0.05, 0.05, 0.055), 0.4),
        "bulb": material("lamp_bulb", (1.0, 0.97, 0.9), 0.3, emit=(1.0, 0.96, 0.85), emit_k=1.5),
        "amber": material("lamp_amber", (0.9, 0.45, 0.05), 0.15, emit=(1.0, 0.45, 0.05), emit_k=0.2),
        "red": material("tail_red", (0.55, 0.02, 0.02), 0.08, emit=(0.6, 0.0, 0.0), emit_k=0.35),
        "tail_lens": material("tail_lens", (0.55, 0.03, 0.03), 0.04, 0.0, alpha=0.62, double=True),
        "red_dark": material("tail_red_dark", (0.25, 0.01, 0.015), 0.08),
        "rubber": material("tyre", (0.035, 0.035, 0.037), 0.85),
        "alloy": material("rim_alloy", (0.72, 0.73, 0.75), 0.28, 0.9),
        "disc": material("brake_disc", (0.32, 0.31, 0.3), 0.45, 0.8),
        "mirror": material("mirror_glass", (0.85, 0.87, 0.9), 0.02, 1.0),
        "plastic": material("int_plastic", (0.09, 0.09, 0.095), 0.65),
        "plastic2": material("int_plastic_light", (0.2, 0.2, 0.21), 0.6),
        "fabric": material("int_fabric", (0.12, 0.12, 0.13), 0.95),
        "fabric2": material("int_fabric_insert", (0.22, 0.22, 0.24), 0.95),
        "headliner": material("int_headliner", (0.55, 0.54, 0.52), 0.95),
        "carpet": material("int_carpet", (0.06, 0.06, 0.065), 1.0),
        "gauge": material("int_gauge", (0.02, 0.02, 0.025), 0.3),
        "gauge_lit": material("int_gauge_lit", (0.8, 0.9, 1.0), 0.4, emit=(0.6, 0.8, 1.0), emit_k=1.2),
        "screen": material("int_screen", (0.02, 0.03, 0.05), 0.1, emit=(0.1, 0.25, 0.5), emit_k=0.6),
    }


def mat_index(obj, mat):
    for i, s in enumerate(obj.data.materials):
        if s == mat:
            return i
    obj.data.materials.append(mat)
    return len(obj.data.materials) - 1


# ---------------------------------------------------------------- mesh helpers
def new_obj(name, bm, mat_list, parent=None, smooth=True):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    for m in mat_list:
        me.materials.append(m)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
    if parent is not None:
        o.parent = parent
    return o


def add_mod(o, kind, **kw):
    m = o.modifiers.new(kind.lower(), kind)
    for k, v in kw.items():
        setattr(m, k, v)
    return m


def apply_all(o):
    bpy.context.view_layer.objects.active = o
    for m in list(o.modifiers):
        with bpy.context.temp_override(object=o, active_object=o):
            bpy.ops.object.modifier_apply(modifier=m.name)


def grid_faces(bm, rows, closed_u=False, closed_v=False, mat=0):
    """rows: list of lists of BMVert. Quads between rows i,i+1 and cols j,j+1."""
    fs = []
    nr = len(rows)
    nc = len(rows[0])
    for i in range(nr - 1 + (1 if closed_u else 0)):
        a = rows[i]
        b = rows[(i + 1) % nr]
        for j in range(nc - 1 + (1 if closed_v else 0)):
            j2 = (j + 1) % nc
            f = bm.faces.new((a[j], a[j2], b[j2], b[j]))
            f.material_index = mat
            fs.append(f)
    return fs


def lathe(bm, prof, segs, mat=0, axis_x=True, cap=False):
    """revolve profile [(r, x)] around game X axis (wheel axis). returns rows."""
    rows = []
    for (r, x) in prof:
        row = []
        for s in range(segs):
            a = 2 * math.pi * s / segs
            row.append(bm.verts.new(g2b((x, r * math.cos(a), r * math.sin(a)))))
        rows.append(row)
    grid_faces(bm, rows, closed_v=True, mat=mat)
    return rows


def box(bm, center, size, mat=0, rot=None):
    """axis box in game coords (optionally rotated by Matrix3 rot around center)"""
    cx, cy, cz = center
    sx, sy, sz = size[0] / 2, size[1] / 2, size[2] / 2
    vs = []
    for dx in (-sx, sx):
        for dy in (-sy, sy):
            for dz in (-sz, sz):
                p = Vector((dx, dy, dz))
                if rot is not None:
                    p = rot @ p
                vs.append(bm.verts.new(g2b((cx + p.x, cy + p.y, cz + p.z))))
    idx = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    for f in idx:
        try:
            face = bm.faces.new([vs[i] for i in f])
            face.material_index = mat
        except ValueError:
            pass
    return vs


def recalc(bm):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])


def prism_from_poly(name, poly2d, axis, lo, hi, plane="zy"):
    """closed polygon (list of (a,b)) extruded along game axis between lo..hi.
    plane 'zy': a=Z, b=Y, extrude along X. 'xz': a=X,b=Z extrude along Y. 'xy': a=X,b=Y extrude Z."""
    bm = bmesh.new()

    def P(a, b, t):
        if plane == "zy":
            return g2b((t, b, a))
        if plane == "xz":
            return g2b((a, t, b))
        return g2b((a, b, t))
    bot = [bm.verts.new(P(a, b, lo)) for (a, b) in poly2d]
    top = [bm.verts.new(P(a, b, hi)) for (a, b) in poly2d]
    n = len(poly2d)
    bm.faces.new(bot)
    bm.faces.new(top[::-1])
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bot[i], bot[j], top[j], top[i]))
    recalc(bm)
    return new_obj(name, bm, [], smooth=False)


def offset_poly(poly, d):
    """offset closed 2D polygon by d (positive = outward for CCW)"""
    n = len(poly)
    area = sum(poly[i][0] * poly[(i + 1) % n][1] - poly[(i + 1) % n][0] * poly[i][1] for i in range(n))
    sgn = 1.0 if area > 0 else -1.0
    out = []
    for i in range(n):
        p0 = Vector(poly[i - 1]); p1 = Vector(poly[i]); p2 = Vector(poly[(i + 1) % n])
        e1 = (p1 - p0).normalized(); e2 = (p2 - p1).normalized()
        n1 = Vector((e1.y, -e1.x)) * sgn; n2 = Vector((e2.y, -e2.x)) * sgn
        nm = (n1 + n2)
        if nm.length < 1e-6:
            nm = n1
        nm.normalize()
        k = d / max(0.3, nm.dot(n1))
        q = p1 + nm * k
        out.append((q.x, q.y))
    return out


def band_obj(name, poly2d, lo, hi, plane, half=0.003, closed=True):
    """thin ring/strip prism along a polyline (gap cutter)."""
    bm = bmesh.new()

    def P(a, b, t):
        if plane == "zy":
            return g2b((t, b, a))
        if plane == "xz":
            return g2b((a, t, b))
        return g2b((a, b, t))
    if closed:
        rings = [offset_poly(poly2d, half), offset_poly(poly2d, -half)]
        o, i_ = rings
        n = len(poly2d)
        ob = [bm.verts.new(P(a, b, lo)) for a, b in o]
        ot = [bm.verts.new(P(a, b, hi)) for a, b in o]
        ib = [bm.verts.new(P(a, b, lo)) for a, b in i_]
        it = [bm.verts.new(P(a, b, hi)) for a, b in i_]
        for k in range(n):
            j = (k + 1) % n
            bm.faces.new((ob[k], ob[j], ot[j], ot[k]))
            bm.faces.new((ib[j], ib[k], it[k], it[j]))
            bm.faces.new((ot[k], ot[j], it[j], it[k]))
            bm.faces.new((ob[j], ob[k], ib[k], ib[j]))
    else:
        # open polyline: offset both sides, cap the ends
        pts = [Vector(p) for p in poly2d]
        L, R = [], []
        for k in range(len(pts)):
            if k == 0:
                e = (pts[1] - pts[0]).normalized()
            elif k == len(pts) - 1:
                e = (pts[-1] - pts[-2]).normalized()
            else:
                e = ((pts[k + 1] - pts[k]).normalized() + (pts[k] - pts[k - 1]).normalized()).normalized()
            nrm = Vector((-e.y, e.x))
            ext = Vector((0, 0))
            if k == 0:
                ext = -e * 0.02
            if k == len(pts) - 1:
                ext = e * 0.02
            L.append(pts[k] + nrm * half + ext)
            R.append(pts[k] - nrm * half + ext)
        poly = L + R[::-1]
        n = len(poly)
        b = [bm.verts.new(P(p.x, p.y, lo)) for p in poly]
        t = [bm.verts.new(P(p.x, p.y, hi)) for p in poly]
        bm.faces.new(b)
        bm.faces.new(t[::-1])
        for k in range(n):
            j = (k + 1) % n
            bm.faces.new((b[k], b[j], t[j], t[k]))
    recalc(bm)
    return new_obj(name, bm, [], smooth=False)


def boolean(target, cutter, op='DIFFERENCE', delete=True):
    m = target.modifiers.new("bool", 'BOOLEAN')
    m.operation = op
    m.object = cutter
    m.solver = 'EXACT'
    with bpy.context.temp_override(object=target, active_object=target):
        bpy.ops.object.modifier_apply(modifier=m.name)
    if delete:
        bpy.data.objects.remove(cutter, do_unlink=True)


def bake_mesh(o):
    """apply modifiers + transforms into mesh data in place"""
    apply_all(o)
