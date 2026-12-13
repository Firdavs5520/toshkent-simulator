"""185/75 R14 tyres on a 5 double-spoke alloy. Pivot empties: wheel_fl (steer) > wheel_fl_spin (roll) > meshes."""
import bpy, bmesh, math
from mathutils import Vector, Matrix
from common import *
import body as B

TRACK = 0.74


def empty(name, pos, parent=None):
    e = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(e)
    e.empty_display_size = 0.1
    e.matrix_world = gmat(Matrix.Translation(pos))
    if parent is not None:
        e.parent = parent
        e.matrix_parent_inverse = parent.matrix_world.inverted()
    return e


def tyre_profile(s):
    half = [(0.180, 0.080), (0.205, 0.090), (0.245, 0.0965), (0.282, 0.095), (0.302, 0.088), (0.312, 0.078),
            (0.3165, 0.064), (0.317, 0.050), (0.311, 0.046), (0.311, 0.038), (0.317, 0.034), (0.317, 0.018),
            (0.311, 0.014), (0.311, 0.006), (0.317, 0.002)]
    prof = [(r, -x) for (r, x) in half] + [(r, x) for (r, x) in reversed(half)]
    prof = [(r, x * s) for (r, x) in prof]
    return prof


def build_wheel_meshes(M, s):
    """s = +1 for +X side (face points +X)"""
    bm = bmesh.new()
    lathe(bm, tyre_profile(s), 56, 0)
    # inner closure behind the rim
    lathe(bm, [(0.18, -0.08 * s), (0.17, -0.06 * s), (0.17, 0.02 * s)], 56, 0)
    recalc(bm)
    tyre = bm
    rim = bmesh.new()
    # barrel + outer lip
    lathe(rim, [(0.168, -0.076 * s), (0.172, -0.070 * s), (0.172, 0.055 * s), (0.180, 0.064 * s), (0.182, 0.072 * s),
                (0.172, 0.078 * s), (0.158, 0.074 * s), (0.150, 0.066 * s)], 56, 0)
    # hub + centre cap
    lathe(rim, [(0.068, 0.052 * s), (0.068, 0.064 * s), (0.055, 0.070 * s), (0.032, 0.076 * s), (0.0, 0.079 * s)], 28, 0)
    # spokes (5 pairs), slightly dished: hub further inboard
    for k in range(5):
        for off in (-7.5, 7.5):
            a = math.radians(k * 72 + off + 90)
            ca, sa = math.cos(a), math.sin(a)
            na, nb = -sa, ca
            pts = []
            for (r, w, x) in ((0.062, 0.0125, 0.064), (0.11, 0.0105, 0.068), (0.155, 0.0095, 0.071)):
                for side in (-1, 1):
                    for depth in (0.0, -0.022):
                        y = r * ca + side * w * na
                        z = r * sa + side * w * nb
                        pts.append((x + depth, y, z))
            # pts layout per station: (-w,front),(-w,back),(+w,front),(+w,back)
            vs = [rim.verts.new(g2b((p[0] * s, p[1], p[2]))) for p in pts]
            st = [vs[i * 4:(i + 1) * 4] for i in range(3)]
            for i in range(2):
                a0, a1 = st[i], st[i + 1]
                for (p, q) in ((0, 2), (2, 3), (3, 1), (1, 0)):
                    rim.faces.new((a0[p], a0[q], a1[q], a1[p]))
            rim.faces.new((st[0][0], st[0][1], st[0][3], st[0][2]))
            rim.faces.new((st[2][0], st[2][2], st[2][3], st[2][1]))
    # lug nuts
    for k in range(4):
        a = math.radians(45 + 90 * k)
        lathe_rows = []
        c = Vector((0.0, 0.05 * math.cos(a), 0.05 * math.sin(a)))
        ring1, ring2 = [], []
        for j in range(8):
            b = 2 * math.pi * j / 8
            p = c + Vector((0, 0.009 * math.cos(b), 0.009 * math.sin(b)))
            ring1.append(rim.verts.new(g2b((0.07 * s, p.y, p.z))))
            ring2.append(rim.verts.new(g2b((0.082 * s, p.y, p.z))))
        grid_faces(rim, [ring1, ring2], closed_v=True)
        rim.faces.new(ring2)
    recalc(rim)
    disc_bm = bmesh.new()
    lathe(disc_bm, [(0.05, 0.02 * s), (0.125, 0.02 * s), (0.125, 0.0), (0.05, 0.0)], 32, 0)
    recalc(disc_bm)
    return tyre, rim, disc_bm


def wheels(M, root):
    out = {}
    for (nm, z, front) in (("f", B.AXF, True), ("r", B.AXR, False)):
        for (s, sd) in ((1, "l"), (-1, "r")):
            piv = empty("wheel_" + nm + sd, (TRACK * s, B.WR, z), root)
            spin = empty("wheel_" + nm + sd + "_spin", (TRACK * s, B.WR, z), piv)
            tyre, rim, disc = build_wheel_meshes(M, s)
            for (bmx, mname, mat) in ((tyre, "tyre", M["rubber"]), (rim, "rim", M["alloy"]), (disc, "brake", M["disc"])):
                o = new_obj("wheel_" + nm + sd + "_" + mname, bmx, [mat])
                o.matrix_world = gmat(Matrix.Translation((TRACK * s, B.WR, z)))
                o.parent = spin if mname != "brake" else piv
                o.matrix_parent_inverse = o.parent.matrix_world.inverted()
            out[nm + sd] = piv
    return out
