"""Basic cabin: dashboard with gauges and centre stack, steering wheel on its own node, seats, console, carpet."""
import bpy, bmesh, math
from mathutils import Vector, Matrix
from common import *
import details as D
import wheels as Wh

HIP = (0.37, 0.53, -0.15)
WHEEL_C = (0.37, 0.905, 0.33)
TILT = math.radians(24)


def loft_x(bm, profile, xs, mat=0, scale_fn=None):
    rows = []
    for x in xs:
        row = []
        for (z, y) in profile:
            if scale_fn:
                z, y = scale_fn(x, z, y)
            row.append(bm.verts.new(g2b((x, y, z))))
        rows.append(row)
    grid_faces(bm, rows, closed_v=True, mat=mat)
    bm.faces.new(rows[0])
    bm.faces.new(rows[-1][::-1])
    return rows


def sub(o, lv=2):
    add_mod(o, 'SUBSURF', levels=lv, render_levels=lv)
    apply_all(o)
    return o


def build(M, root):
    out = []
    # dashboard
    bm = bmesh.new()
    prof = [(1.02, 1.005), (0.82, 1.04), (0.64, 1.035), (0.55, 1.0), (0.515, 0.91), (0.53, 0.79), (0.58, 0.64),
            (0.70, 0.56), (0.92, 0.52), (1.05, 0.72)]

    def bulge(x, z, y):
        # driver binnacle hump
        k = math.exp(-((x - 0.37) / 0.17) ** 2)
        if y > 0.98 and z < 0.75:
            y += 0.045 * k
            z -= 0.03 * k
        return z, y
    loft_x(bm, prof, [-0.70 + 1.4 * i / 28 for i in range(29)], 0, bulge)
    recalc(bm)
    dash = sub(new_obj("interior_dash", bm, [M["plastic"]], root), 1)
    out.append(dash)
    bm = bmesh.new()
    # gauges (tilted toward the driver)
    rot = Matrix.Rotation(math.radians(-12), 3, 'X')
    for gx, r in ((0.31, 0.052), (0.43, 0.052)):
        c = Vector((gx, 0.965, 0.528))
        n = rot @ Vector((0, 0, -1))
        D.disc(bm, c, n, r, 0, 28)
        vs = D.disc(bm, c + n * 0.002, n, r * 0.92, 1, 28)
        D.disc(bm, c + n * 0.003, n, r * 0.84, 0, 28)
        # needle
        box(bm, (gx + 0.018, 0.965 + 0.012, 0.524), (0.04, 0.004, 0.002), 2, rot=Matrix.Rotation(math.radians(35), 3, 'Z'))
    # centre stack face: screen, vents, knobs
    box(bm, (0, 0.905, 0.512), (0.19, 0.075, 0.006), 3)
    for vx in (-0.07, 0.07):
        box(bm, (vx, 0.975, 0.522), (0.11, 0.04, 0.006), 0)
    for vx in (-0.62, 0.62):
        box(bm, (vx, 0.955, 0.535), (0.08, 0.055, 0.008), 0)
    for kx in (-0.07, 0.0, 0.07):
        D.disc(bm, (kx, 0.83, 0.53), (0, 0.1, -1), 0.022, 4, 18)
    out.append(new_obj("interior_gauges", bm, [M["gauge"], M["gauge_lit"], M["red"], M["screen"], M["chrome"]], root))
    # centre console + gear lever + hand brake
    bm = bmesh.new()
    box(bm, (0, 0.62, 0.56), (0.30, 0.42, 0.10), 0)
    box(bm, (0, 0.40, 0.15), (0.22, 0.24, 0.80), 0)
    co = sub(new_obj("interior_console", bm, [M["plastic"]], root), 2)
    out.append(co)
    bm = bmesh.new()
    rows = []
    for (h, r) in ((0.52, 0.007), (0.66, 0.007)):
        rows.append([bm.verts.new(g2b((r * math.cos(a), h, 0.30 + r * math.sin(a) + (h - 0.52) * 0.3)))
                     for a in [2 * math.pi * k / 10 for k in range(10)]])
    grid_faces(bm, rows, closed_v=True)
    D.sphere(bm, (0, 0.675, 0.343), 0.025, 1, 14, 7)
    box(bm, (0, 0.53, 0.30), (0.10, 0.01, 0.12), 0)
    box(bm, (0, 0.55, -0.02), (0.035, 0.03, 0.22), 0, rot=Matrix.Rotation(math.radians(12), 3, 'X'))
    out.append(new_obj("interior_levers", bm, [M["plastic"], M["chrome"]], root))
    # steering wheel on its own node (rotates with steering)
    m = Matrix.Translation(WHEEL_C) @ Matrix.Rotation(TILT, 4, 'X')
    sw = bpy.data.objects.new("steerwheel", None)
    bpy.context.scene.collection.objects.link(sw)
    sw.matrix_world = gmat(m)
    sw.parent = root
    sw.matrix_parent_inverse = root.matrix_world.inverted()
    bm = bmesh.new()
    R, r = 0.186, 0.016
    rows = []
    for i in range(40):
        a = 2 * math.pi * i / 40
        c = Vector((R * math.cos(a), R * math.sin(a), 0))
        ring = []
        for j in range(10):
            b = 2 * math.pi * j / 10
            p = c + Vector((math.cos(a), math.sin(a), 0)) * r * math.cos(b) + Vector((0, 0, r * math.sin(b)))
            ring.append(bm.verts.new(g2b(p)))
        rows.append(ring)
    grid_faces(bm, rows, closed_u=True, closed_v=True)
    for ang in (0, 180, 270):
        rr_ = Matrix.Rotation(math.radians(ang), 3, 'Z')
        c = rr_ @ Vector((0.115, 0, 0.012))
        box(bm, tuple(c), (0.15, 0.045 if ang != 270 else 0.05, 0.016), 0, rot=rr_)
    rows = []
    for (rad, zz) in ((0.068, 0.03), (0.07, 0.0), (0.066, -0.035), (0.05, -0.045), (0.0, -0.046)):
        rows.append([bm.verts.new(g2b((rad * math.cos(2 * math.pi * k / 24), rad * math.sin(2 * math.pi * k / 24), zz)))
                     for k in range(24)])
    grid_faces(bm, rows, closed_v=True)
    rows = []
    for zz in (0.03, 0.30):
        rows.append([bm.verts.new(g2b((0.036 * math.cos(2 * math.pi * k / 16), 0.036 * math.sin(2 * math.pi * k / 16), zz)))
                     for k in range(16)])
    grid_faces(bm, rows, closed_v=True)
    recalc(bm)
    swm = new_obj("interior_steering", bm, [M["plastic"]], None)
    swm.matrix_world = gmat(m)
    swm.parent = sw
    swm.matrix_parent_inverse = sw.matrix_world.inverted()
    out.append(swm)
    # seats
    for (cx, w) in ((0.37, 0.50), (-0.37, 0.50)):
        out.append(seat(M, root, cx, w))
    bm = bmesh.new()
    box(bm, (0, 0.46, -0.98), (1.34, 0.14, 0.50), 0)
    o1 = sub(new_obj("interior_seat_rear", bm, [M["fabric"]], root), 2)
    o1.data.materials.append(M["fabric2"])
    out.append(o1)
    bm = bmesh.new()
    box(bm, (0, 0.0, 0.0), (1.32, 0.60, 0.13), 0)
    o2 = sub(new_obj("interior_seat_rear_back", bm, [M["fabric"]], None), 2)
    o2.matrix_world = gmat(Matrix.Translation((0, 0.82, -1.255)) @ Matrix.Rotation(math.radians(-17), 4, 'X'))
    o2.parent = root
    o2.matrix_parent_inverse = root.matrix_world.inverted()
    out.append(o2)
    for hx in (-0.42, 0.42):
        out.append(D.rounded_box_obj("interior_headrest_r", (hx, 1.17, -1.37), (0.25, 0.14, 0.08), M["fabric"], root,
                                     Matrix.Rotation(math.radians(-17), 3, 'X')))
    # floor, firewall, parcel shelf, pedals, rear-view mirror
    bm = bmesh.new()
    vs = [bm.verts.new(g2b(p)) for p in ((0.74, 0.255, 0.98), (-0.74, 0.255, 0.98), (-0.74, 0.255, -1.45), (0.74, 0.255, -1.45))]
    bm.faces.new(vs)
    vs = [bm.verts.new(g2b(p)) for p in ((0.74, 0.255, 0.98), (0.74, 0.70, 1.0), (-0.74, 0.70, 1.0), (-0.74, 0.255, 0.98))]
    bm.faces.new(vs)
    vs = [bm.verts.new(g2b(p)) for p in ((0.70, 1.07, -1.33), (-0.70, 1.07, -1.33), (-0.70, 1.08, -1.70), (0.70, 1.08, -1.70))]
    bm.faces.new(vs)
    recalc(bm)
    out.append(new_obj("interior_floor", bm, [M["carpet"]], root, smooth=False))
    bm = bmesh.new()
    for px, w in ((0.50, 0.07), (0.37, 0.06), (0.23, 0.08)):
        box(bm, (px, 0.40, 0.78), (w, 0.10, 0.015), 0, rot=Matrix.Rotation(math.radians(-55), 3, 'X'))
    out.append(new_obj("interior_pedals", bm, [M["plastic2"]], root, smooth=False))
    out.append(D.rounded_box_obj("interior_mirror", (0, 1.34, 0.16), (0.23, 0.065, 0.03), M["plastic"], root, None, 1))
    bm = bmesh.new()
    box(bm, (0, 1.34, 0.145), (0.21, 0.052, 0.003), 0)
    box(bm, (0, 1.40, 0.15), (0.02, 0.09, 0.02), 1)
    out.append(new_obj("interior_mirror_glass", bm, [M["mirror"], M["plastic"]], root, smooth=False))
    # dash trim strip, glovebox, door cards with armrests
    bm = bmesh.new()
    box(bm, (0, 0.865, 0.513), (1.25, 0.012, 0.012), 0)
    box(bm, (-0.40, 0.74, 0.545), (0.40, 0.15, 0.012), 1)
    out.append(new_obj("interior_trim", bm, [M["plastic2"], M["plastic"]], root, smooth=False))
    for s, sd in ((1, "l"), (-1, "r")):
        for dk, zc in (("door_f", 0.42), ("door_r", -0.55)):
            d = bpy.data.objects.get(dk + sd)
            if d is None:
                continue
            out.append(D.rounded_box_obj("interior_armrest_" + dk[-1] + sd, (0.705 * s, 0.665, zc - 0.05), (0.07, 0.05, 0.40), M["plastic2"], d, None, 1))
            out.append(D.rounded_box_obj("interior_doorcard_" + dk[-1] + sd, (0.735 * s, 0.80, zc), (0.025, 0.30, 0.62), M["plastic"], d, None, 1))
    return out


def seat(M, root, cx, w):
    bm = bmesh.new()
    box(bm, (0, 0, 0), (w, 0.13, 0.52), 0)
    cush = new_obj("interior_seat_c", bm, [M["fabric"]], None)
    cush = sub(cush, 2)
    # side bolsters: lift outer verts
    for v in cush.data.vertices:
        p = CI @ v.co.to_4d()
        k = abs(p.x) / (w / 2)
        if k > 0.7 and p.y > 0:
            p.y += 0.04 * (k - 0.7) / 0.3
        v.co = g2b((p.x, p.y, p.z))
    cush.matrix_world = gmat(Matrix.Translation((cx, 0.455, -0.06)) @ Matrix.Rotation(math.radians(6), 4, 'X'))
    cush.parent = root
    cush.matrix_parent_inverse = root.matrix_world.inverted()
    bm = bmesh.new()
    box(bm, (0, 0, 0), (w * 0.96, 0.64, 0.13), 0)
    back = sub(new_obj("interior_seat_b", bm, [M["fabric"]], None), 2)
    for v in back.data.vertices:
        p = CI @ v.co.to_4d()
        k = abs(p.x) / (w * 0.48)
        if k > 0.68 and p.z > 0:
            p.z += 0.05 * (k - 0.68) / 0.32
        v.co = g2b((p.x, p.y, p.z))
    back.matrix_world = gmat(Matrix.Translation((cx, 0.83, -0.385)) @ Matrix.Rotation(math.radians(-14), 4, 'X'))
    back.parent = root
    back.matrix_parent_inverse = root.matrix_world.inverted()
    D.rounded_box_obj("interior_headrest", (cx, 1.24, -0.48), (0.26, 0.17, 0.09), M["fabric"], root,
                      Matrix.Rotation(math.radians(-10), 3, 'X'))
    return cush
