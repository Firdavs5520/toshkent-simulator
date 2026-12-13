"""Lofted sedan body (game coords, metres). Real dims: L 4.479, W 1.735, H 1.514, wheelbase 2.62."""
import bmesh, math
from mathutils import Vector
from common import *

ZF, ZR = 2.2395, -2.2395          # bumper ends
AXF, AXR = 1.36, -1.26            # axles (front overhang 0.88, rear 0.98)
WR = 0.317                         # 185/75 R14
W0 = 0.8675                        # half width

K_W = [(-2.2395, 0.775), (-2.215, 0.805), (-2.18, 0.832), (-2.10, 0.852), (-1.95, 0.862), (-1.6, 0.8675),
       (1.3, 0.8675), (1.7, 0.86), (1.95, 0.85), (2.10, 0.835), (2.18, 0.815), (2.22, 0.795), (2.2395, 0.78)]
K_ZB = [(-2.2395, 0.355), (-2.20, 0.325), (-2.12, 0.29), (-1.95, 0.25), (-1.70, 0.215), (-1.5, 0.20),
        (1.62, 0.20), (1.85, 0.225), (2.05, 0.27), (2.17, 0.30), (2.2395, 0.33)]
K_ZS = [(-2.2395, 0.89), (-2.1, 0.935), (-1.8, 0.945), (-1.0, 0.925), (0.0, 0.905), (1.0, 0.89), (1.6, 0.875),
        (1.95, 0.85), (2.12, 0.80), (2.2395, 0.70)]
K_BELT = [(-2.2395, 0.975), (-2.18, 1.02), (-2.05, 1.05), (-1.75, 1.066), (-1.35, 1.07), (-1.0, 1.058),
          (-0.5, 1.035), (0.2, 1.01), (0.95, 0.995), (1.3, 0.972), (1.7, 0.945), (1.95, 0.91), (2.10, 0.86),
          (2.19, 0.80), (2.2395, 0.765)]
K_TOP = [(-2.2395, 0.985), (-2.215, 1.03), (-2.18, 1.07), (-2.12, 1.094), (-2.0, 1.098), (-1.78, 1.10),
         (-1.70, 1.115), (-1.60, 1.18), (-1.45, 1.285), (-1.25, 1.385), (-1.05, 1.448), (-0.75, 1.494),
         (-0.40, 1.514), (-0.05, 1.507), (0.12, 1.485), (0.30, 1.405), (0.55, 1.27), (0.80, 1.125),
         (0.98, 1.035), (1.08, 1.012), (1.40, 0.985), (1.75, 0.95), (2.0, 0.905), (2.12, 0.865),
         (2.19, 0.82), (2.2395, 0.785)]
K_WR = [(-2.2395, 0.60), (-2.0, 0.665), (-1.72, 0.675), (-1.55, 0.645), (-1.2, 0.625), (-0.4, 0.628),
        (0.15, 0.632), (0.5, 0.665), (0.85, 0.715), (1.05, 0.735), (1.6, 0.73), (2.0, 0.70), (2.2395, 0.62)]

NP = 18       # points per half section (index 0 = bottom centre, NP-1 = top centre)
ROW_SHOULDER = 8
ROW_BELT = 10
ROW_GLASS0 = 11
ROW_ROOFEDGE = 14


def params(z):
    w = pchip(K_W, z) + 0.007 * (math.exp(-((z - AXF) / 0.42) ** 2) + math.exp(-((z - AXR) / 0.42) ** 2))
    zb = pchip(K_ZB, z)
    zs = pchip(K_ZS, z)
    zbelt = pchip(K_BELT, z)
    zt = pchip(K_TOP, z)
    wr = pchip(K_WR, z)
    return w, zb, zs, zbelt, zt, wr


def section(z):
    """half section points (x, y) from bottom centre to top centre"""
    w, zb, zs, zbelt, zt, wr = params(z)
    zm = (zb + zs) * 0.5 + 0.02
    zbelt = max(zbelt, zs + 0.025)
    zt = max(zt, zbelt + 0.012)
    r = max(0.008, min(0.07, (zt - zbelt) * 0.22))
    xg0 = 0.935 * w
    wr = min(wr, xg0 - 0.01)
    pts = [(0.0, zb), (0.45 * w, zb), (0.80 * w, zb + 0.004), (0.93 * w, zb + 0.028),
           (0.978 * w, zb + 0.16 * (zm - zb)), (0.995 * w, zb + 0.5 * (zm - zb)), (1.0 * w, zm),
           (0.997 * w, zs - 0.55 * (zs - zm) * 0.5), (0.99 * w, zs), (0.968 * w, (zs + zbelt) * 0.5),
           (0.946 * w, zbelt)]
    a = Vector((xg0, zbelt + 0.012))
    b = Vector((wr, zt - r))
    bow = 0.018 * (b - a).length
    for t in (0.0, 0.33, 0.66, 1.0):
        p = a.lerp(b, t)
        p.x += bow * math.sin(math.pi * t)
        pts.append((p.x, p.y))
    pts.append((wr - r * 0.55, zt - r * 0.18))
    pts.append((wr * 0.52, zt - 0.006 - 0.012 * (wr / 0.63)))
    pts.append((0.0, zt))
    return pts


def nose_dz(x, z):
    """plan-view rounding of the ends: corners pulled back"""
    f = smooth(1.70, 2.24, z)
    r = smooth(-1.80, -2.24, z)
    q = (x / W0) ** 2
    return -0.13 * q * f + 0.075 * q * r


def stations():
    zs = []
    z = ZR
    for d in [0.0, 0.011, 0.026, 0.046, 0.072, 0.105]:
        zs.append(ZR + d)
    z = ZR + 0.14
    while z < ZF - 0.14:
        zs.append(z)
        z += 0.05
    for d in [0.105, 0.072, 0.046, 0.026, 0.011, 0.0]:
        zs.append(ZF - d)
    return zs


def surface_point(x, y, z):
    return (x, y, z + nose_dz(x, z))


def build_body(M):
    bm = bmesh.new()
    rows = []
    zs = stations()
    for z in zs:
        half = section(z)
        ring = []
        # right side (+X) from bottom to top, then left side (-X) from top back to bottom
        for (x, y) in half:
            ring.append(surface_point(x, y, z))
        for (x, y) in reversed(half[1:-1]):
            ring.append(surface_point(-x, y, z))
        rows.append([bm.verts.new(g2b(p)) for p in ring])
    nring = len(rows[0])
    grid_faces(bm, rows, closed_v=True, mat=0)
    # end caps: concentric shrinking rings, then a small n-gon
    for (rowi, sign) in ((0, -1), (len(rows) - 1, 1)):
        row = rows[rowi]
        z = zs[rowi]
        w, zb, zsh, zbelt, zt, wr = params(z)
        cy = (zb + zt) * 0.5
        prev = row
        for k, sc in enumerate((0.72, 0.42, 0.16)):
            ring = []
            for v in row:
                p = CI @ v.co.to_4d()
                x = p.x * sc
                y = cy + (p.y - cy) * sc
                zz = z + nose_dz(x, z) + sign * 0.004 * (k + 1)
                ring.append(bm.verts.new(g2b((x, y, zz))))
            n = len(ring)
            for j in range(n):
                j2 = (j + 1) % n
                bm.faces.new((prev[j], prev[j2], ring[j2], ring[j]))
            prev = ring
        bm.faces.new(prev)
    recalc(bm)
    # creases on the shoulder line
    cl = bm.edges.layers.float.new("crease_edge")
    for i in range(len(rows) - 1):
        for j in (ROW_SHOULDER, nring - ROW_SHOULDER):
            e = bm.edges.get((rows[i][j], rows[i + 1][j]))
            if e:
                e[cl] = 0.55
    o = new_obj("body", bm, [M["paint"]])
    add_mod(o, 'SUBSURF', levels=1, render_levels=1)
    apply_all(o)
    return o
