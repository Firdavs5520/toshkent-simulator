"""Lamps, grille, mirrors, handles, trims, liners projected onto the finished shell."""
import bpy, bmesh, math
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from common import *
import body as B
import shell as S

STY = {}   # per-car face (styles.STYLES[variant]); empty = Kobra


def game_bvh(objs):
    verts, polys = [], []
    for o in objs:
        base = len(verts)
        mw = o.matrix_world
        for v in o.data.vertices:
            p = CI @ (mw @ v.co).to_4d()
            verts.append(Vector((p.x, p.y, p.z)))
        for p in o.data.polygons:
            polys.append([base + i for i in p.vertices])
    return BVHTree.FromPolygons(verts, polys), verts, polys


class View:
    def __init__(self, d):
        self.d = Vector(d).normalized()
        up = Vector((0, 1, 0))
        self.e1 = up.cross(self.d).normalized()
        self.e2 = self.d.cross(self.e1).normalized()

    def uv(self, p):
        p = Vector(p)
        return (p.dot(self.e1), p.dot(self.e2))

    def depth(self, p):
        return Vector(p).dot(self.d)

    def ray(self, tree, u, v):
        o = self.e1 * u + self.e2 * v - self.d * 6.0
        hit, nrm, idx, dist = tree.ray_cast(o, self.d, 20.0)
        return hit, nrm


def resample(poly, n):
    """closed polyline -> n points evenly spaced"""
    pts = [Vector(p) for p in poly]
    segs = [(pts[i], pts[(i + 1) % len(pts)]) for i in range(len(pts))]
    L = sum((b - a).length for a, b in segs)
    out = []
    for k in range(n):
        t = L * k / n
        for a, b in segs:
            l = (b - a).length
            if t <= l:
                out.append(a.lerp(b, t / max(l, 1e-9)))
                break
            t -= l
    return out


def patch2d(outline, rings=6, n=48, center=None):
    o = resample(outline, n)
    c = center if center is not None else sum(o, Vector((0, 0))) / len(o)
    grid = []
    for r in range(rings + 1):
        t = 1.0 - r / rings * 0.96
        grid.append([c.lerp(p, t) for p in o])
    return grid   # grid[0] = outline, last = near centre


def shrink_poly(poly2d, d):
    c = sum((Vector(p) for p in poly2d), Vector((0, 0))) / len(poly2d)
    return [tuple(c + (Vector(p) - c) * (1 - d)) for p in poly2d]


def pip(pt, poly):
    return S.pip(pt, poly)


def make_lamp(name, view, tree, outline3d, M, lens_mat, housing_mat, depth=0.055, holes_in=(), mirror=False,
              extras=None, parent=None, lens_off=0.003, cut_depth=0.028):
    outline2d = [view.uv(p) for p in outline3d]
    grid2d = patch2d(outline2d, rings=7, n=56)
    hits = []
    raw = [[view.ray(tree, q.x, q.y) for q in ring] for ring in grid2d]
    ds = [view.depth(h) for ring in raw for (h, n) in ring if h is not None]
    dav = sum(ds) / max(1, len(ds))
    for ring, rawr in zip(grid2d, raw):
        row = []
        for q, (h, nrm) in zip(ring, rawr):
            if h is None:
                h = view.e1 * q.x + view.e2 * q.y + view.d * dav
                nrm = -view.d
            row.append((h, nrm))
        hits.append(row)
    # punch the hole: boolean with a cutter that follows the surface 2.8 cm deep
    cgrid = patch2d(shrink_poly(outline2d, 0.018), rings=7, n=56)
    cbm = bmesh.new()
    crows = []
    for ring in cgrid:
        row = []
        for q in ring:
            h, nrm = view.ray(tree, q.x, q.y)
            if h is None:
                h = view.e1 * q.x + view.e2 * q.y + view.d * dav
            row.append(cbm.verts.new(g2b(h + view.d * cut_depth)))
        crows.append(row)
    grid_faces(cbm, crows, closed_v=True)
    cbm.faces.new(crows[-1])
    front = [cbm.verts.new(g2b(view.e1 * q.x + view.e2 * q.y - view.d * 3.0)) for q in cgrid[0]]
    grid_faces(cbm, [front, crows[0]], closed_v=True)
    cbm.faces.new(front)
    recalc(cbm)
    for o in holes_in:
        cutter = new_obj("lampcut", cbm.copy(), [], smooth=False)
        S.cut(o, cutter, M, "lamp_dark")
    cbm.free()
    bm = bmesh.new()
    lens_rows, house_rows = [], []
    for row in hits:
        lens_rows.append([bm.verts.new(g2b(h - view.d * lens_off + n * 0.0)) for h, n in row])
    for row in hits:
        house_rows.append([bm.verts.new(g2b(h + view.d * depth)) for h, n in row])
    for i, f in enumerate(grid_faces(bm, lens_rows, closed_v=True, mat=0)):
        if i < len(lens_rows[0]) * 1:
            f.material_index = 2
    bm.faces.new(lens_rows[-1])
    for f in grid_faces(bm, house_rows, closed_v=True, mat=1):
        pass
    f = bm.faces.new(house_rows[-1])
    f.material_index = 1
    # side wall
    edge_in = [bm.verts.new(g2b(h + view.d * 0.004)) for h, n in hits[0]]
    grid_faces(bm, [edge_in, house_rows[0]], closed_v=True, mat=2)
    recalc(bm)
    # lens faces must face outwards (towards -d)
    o = new_obj(name, bm, [lens_mat, housing_mat, M["lamp_dark"]], parent=parent)
    if extras:
        extras(o, view, tree, outline2d)
    return o


def ring_strip(bm, view, tree, pts2d, w, off, mat):
    pass


def uvlerp(outline2d, fu, fv):
    us = [p[0] for p in outline2d]
    vs = [p[1] for p in outline2d]
    return (lerp(min(us), max(us), fu), lerp(min(vs), max(vs), fv))


def sphere(bm, c, r, mat=0, seg=16, rings=8, scale=(1, 1, 1)):
    rows = []
    for i in range(1, rings):
        th = math.pi * i / rings
        row = []
        for j in range(seg):
            ph = 2 * math.pi * j / seg
            p = (c[0] + r * scale[0] * math.sin(th) * math.cos(ph), c[1] + r * scale[1] * math.cos(th),
                 c[2] + r * scale[2] * math.sin(th) * math.sin(ph))
            row.append(bm.verts.new(g2b(p)))
        rows.append(row)
    grid_faces(bm, rows, closed_v=True, mat=mat)
    top = bm.verts.new(g2b((c[0], c[1] + r * scale[1], c[2])))
    bot = bm.verts.new(g2b((c[0], c[1] - r * scale[1], c[2])))
    for j in range(seg):
        j2 = (j + 1) % seg
        bm.faces.new((top, rows[0][j2], rows[0][j])).material_index = mat
        bm.faces.new((bot, rows[-1][j], rows[-1][j2])).material_index = mat


def disc(bm, c, normal, r, mat=0, seg=24, ring_r=None):
    n = Vector(normal).normalized()
    a = n.cross(Vector((0, 1, 0)))
    if a.length < 1e-3:
        a = n.cross(Vector((1, 0, 0)))
    a.normalize()
    b = n.cross(a)
    c = Vector(c)
    vs = [bm.verts.new(g2b(c + (a * math.cos(2 * math.pi * k / seg) + b * math.sin(2 * math.pi * k / seg)) * r)) for k in range(seg)]
    f = bm.faces.new(vs)
    f.material_index = mat
    return vs


# ------------------------------------------------------------------ headlights / tail lights
HEAD_L = [(0.385, 0.838, 2.172), (0.52, 0.848, 2.128), (0.63, 0.858, 2.068), (0.705, 0.868, 1.985),
          (0.755, 0.878, 1.895), (0.79, 0.884, 1.835), (0.828, 0.85, 1.85), (0.836, 0.80, 1.91),
          (0.80, 0.745, 2.03), (0.72, 0.712, 2.12), (0.58, 0.695, 2.183), (0.43, 0.70, 2.205),
          (0.385, 0.75, 2.20)]
TAIL_L = [(0.40, 1.04, -2.228), (0.56, 1.065, -2.19), (0.70, 1.065, -2.12), (0.80, 1.05, -2.04),
          (0.848, 1.03, -1.975), (0.856, 0.985, -1.985), (0.85, 0.93, -2.04), (0.82, 0.87, -2.11),
          (0.74, 0.83, -2.18), (0.60, 0.815, -2.222), (0.45, 0.83, -2.238), (0.395, 0.93, -2.236)]


def mirror_pts(pts):
    return [(-x, y, z) for (x, y, z) in pts]


def head_extras(o, view, tree, outline2d):
    bm = bmesh.new()
    bm.from_mesh(o.data)
    nmat = len(o.data.materials)
    for (fu, fv, rr) in ((0.30, 0.42, 0.034), (0.58, 0.55, 0.028)):
        u, v = uvlerp(outline2d, fu, fv)
        h, _ = view.ray(tree, u, v)
        if h is None:
            continue
        sphere(bm, h + view.d * 0.032, rr * 0.62, 0, 16, 8)
        disc(bm, h + view.d * 0.036, -view.d, rr * 0.8, 6, 24)
        disc(bm, h + view.d * 0.046, -view.d, rr * 1.6, 3, 28)
    u, v = uvlerp(outline2d, 0.82, 0.62)
    h, _ = view.ray(tree, u, v)
    if h is not None:
        sphere(bm, h + view.d * 0.03, 0.02, 5, 12, 6, (1.6, 0.7, 1.0))
    bm.to_mesh(o.data)
    bm.free()
    for m in (MATS["chrome"], MATS["lamp_reflector"], MATS["lamp_amber"], MATS["gloss_black"]):
        o.data.materials.append(m)


def tail_extras(o, view, tree, outline2d):
    bm = bmesh.new()
    bm.from_mesh(o.data)
    # reverse lamp: white reflector band in the lower inner part (painted on housing faces)
    for f in bm.faces:
        if f.material_index != 1:
            continue
        c = CI @ f.calc_center_median().to_4d()
        u, v = view.uv((c.x, c.y, c.z))
        fu = (u - min(p[0] for p in outline2d)) / (max(p[0] for p in outline2d) - min(p[0] for p in outline2d))
        fv = (v - min(p[1] for p in outline2d)) / (max(p[1] for p in outline2d) - min(p[1] for p in outline2d))
        if fv < 0.42 and 0.08 < fu < 0.52:
            f.material_index = 3
        elif fv > 0.45:
            f.material_index = 4
    bm.to_mesh(o.data)
    bm.free()
    o.data.materials.append(MATS["lamp_reflector"])
    o.data.materials.append(MATS["tail_red"])


def lamps(parts, M, root):
    panels = [parts[k] for k in parts if not k.startswith("glass")]
    tree, _, _ = game_bvh(panels)
    out = []
    hole_objs = [parts["body"], parts.get("hood"), parts.get("trunk")]
    hole_objs = [h for h in hole_objs if h is not None]
    for s, nm in ((1, "l"), (-1, "r")):
        v = View((-0.55 * s, -0.06, -1.0))
        hl = STY.get("head", HEAD_L)
        pts = hl if s > 0 else mirror_pts(hl)
        out.append(make_lamp("headlight_" + nm, v, tree, pts, M, M["lens"], M["reflector"], 0.06, hole_objs,
                             extras=head_extras, parent=root))
        tree, _, _ = game_bvh(panels)
    for s, nm in ((1, "l"), (-1, "r")):
        v = View((-0.62 * s, -0.04, 1.0))
        tl = STY.get("tail", TAIL_L)
        pts = tl if s > 0 else mirror_pts(tl)
        out.append(make_lamp("taillight_" + nm, v, tree, pts, M, M["tail_lens"], M["red_dark"], 0.045, hole_objs,
                             extras=tail_extras, parent=root, lens_off=0.002))
        tree, _, _ = game_bvh(panels)
    for s, nm in ((1, "l"), (-1, "r")):
        v = View((-0.25 * s, 0.0, -1.0))
        c = (0.615 * s, 0.415, 2.1)
        pts = [(c[0] + 0.062 * math.cos(2 * math.pi * k / 18), c[1] + 0.042 * math.sin(2 * math.pi * k / 18), c[2]) for k in range(18)]
        out.append(make_lamp("foglamp_" + nm, v, tree, pts, M, M["lens"], M["reflector"], 0.04, [parts["body"]],
                             extras=fog_extras, parent=root, cut_depth=0.03))
        tree, _, _ = game_bvh(panels)
    return out


def fog_extras(o, view, tree, outline2d):
    bm = bmesh.new()
    bm.from_mesh(o.data)
    u, v = uvlerp(outline2d, 0.5, 0.5)
    h, _ = view.ray(tree, u, v)
    if h is not None:
        sphere(bm, h + view.d * 0.03, 0.016, 3, 12, 6)
    bm.to_mesh(o.data)
    bm.free()
    o.data.materials.append(MATS["lamp_bulb"])


# ------------------------------------------------------------------ grille & bumper openings (front view X,Y)
def rounded_rect(x0, x1, y0, y1, r, seg=4, top_w=None):
    """trapezoid-ish rounded rectangle; top_w scales top width"""
    tw = top_w if top_w is not None else (x1 - x0)
    cx = (x0 + x1) / 2
    pts = []
    corners = [((cx + tw / 2 - r, y1 - r), 0), ((cx - tw / 2 + r, y1 - r), 90), ((x0 + r, y0 + r), 180), ((x1 - r, y0 + r), 270)]
    for (c, a0) in corners:
        for k in range(seg + 1):
            a = math.radians(a0 + 90 * k / seg)
            pts.append((c[0] + r * math.cos(a), c[1] + r * math.sin(a)))
    return pts


UPPER_GRILLE = rounded_rect(-0.345, 0.345, 0.772, 0.826, 0.012, top_w=0.63)
LOWER_GRILLE = rounded_rect(-0.40, 0.40, 0.505, 0.69, 0.03, top_w=0.90)
LOWER_INTAKE = rounded_rect(-0.33, 0.33, 0.315, 0.375, 0.02, top_w=0.70)


def fog_poly(s):
    c = (0.615 * s, 0.415)
    return [(c[0] + 0.07 * math.cos(2 * math.pi * k / 20) * (1.0 if math.cos(2 * math.pi * k / 20) * s < 0 else 0.9),
             c[1] + 0.048 * math.sin(2 * math.pi * k / 20)) for k in range(20)]


def _grilles():
    return STY.get("upper", UPPER_GRILLE), STY.get("lower", LOWER_GRILLE), STY.get("intake", LOWER_INTAKE)


def _yc(poly):
    return (min(p[1] for p in poly) + max(p[1] for p in poly)) / 2


def _w(poly):
    return max(p[0] for p in poly) - min(p[0] for p in poly)


def grille_cuts(parts, M):
    o = parts["body"]
    for poly in _grilles():
        c = prism_from_poly("grille_cut", poly, None, 2.05, 2.7, plane="xy")
        S.cut(o, c, M, "black")


def grille_inserts(parts, M, root):
    tree, _, _ = game_bvh([parts["body"]])
    out = []
    # surface depth at the grille centre
    def face_z(x, y):
        best = None
        for yy in (y + 0.12, y - 0.12, y + 0.2):
            hit, n, i, d = tree.ray_cast(Vector((x, yy, 4.0)), Vector((0, 0, -1)), 2.5)
            if hit is not None and hit.z > 1.9:
                best = hit.z if best is None else min(best, hit.z)
        return best if best is not None else 2.2
    UPPER_G, LOWER_G, INTAKE_G = _grilles()
    bm = bmesh.new()
    # lower grille: diamond lattice
    yl = _yc(LOWER_G)
    zl = face_z(0, yl) - 0.035
    for ang in (35, -35):
        r = Matrix.Rotation(math.radians(ang), 3, 'Z')
        for k in range(-22, 23):
            off = r @ Vector((0, k * 0.032, 0))
            box(bm, (0 + off.x, yl + off.y, zl), (1.6, 0.007, 0.018), 0, rot=r)
    lat = new_obj("grille_lattice", bm, [M["gloss"]], parent=root, smooth=False)
    clip = prism_from_poly("clip", shrink_poly(LOWER_G, -0.02), None, zl - 0.05, zl + 0.05, plane="xy")
    m = lat.modifiers.new("b", 'BOOLEAN'); m.operation = 'INTERSECT'; m.object = clip; m.solver = 'EXACT'; m.use_self = True
    apply_all(lat)
    bpy.data.objects.remove(clip, do_unlink=True)
    out.append(lat)
    # upper grille: two slats
    bm = bmesh.new()
    yu0, yu1 = min(p[1] for p in UPPER_G), max(p[1] for p in UPPER_G)
    zu = face_z(0, (yu0 + yu1) / 2) - 0.02
    n = STY.get("slats", 2)
    for i in range(n):
        box(bm, (0, yu0 + (yu1 - yu0) * (i + 1) / (n + 1), zu), (_w(UPPER_G) + 0.02, 0.008, 0.02), 0)
    yi = _yc(INTAKE_G)
    zi = face_z(0, yi) - 0.025
    box(bm, (0, yi, zi), (_w(INTAKE_G) + 0.02, 0.006, 0.02), 0)
    out.append(new_obj("grille_slats", bm, [M["gloss"]], parent=root, smooth=False))
    # dark back plates behind every opening
    bm = bmesh.new()
    for poly, zz in ((UPPER_G, zu - 0.03), (LOWER_G, zl - 0.05), (INTAKE_G, zi - 0.03)):
        vs = [bm.verts.new(g2b((x, y, zz))) for (x, y) in shrink_poly(poly, -0.06)]
        bm.faces.new(vs)
    out.append(new_obj("grille_back", bm, [M["black"]], parent=root, smooth=False))
    return out


# ------------------------------------------------------------------ trims by face classification
def trims(parts, M):
    belt_pairs = []
    for name, o in parts.items():
        if name.startswith("glass"):
            continue
        bm = bmesh.new()
        bm.from_mesh(o.data)
        ib = mat_index(o, M["gloss"])
        it = mat_index(o, M["black"])
        ip = 0
        for f in bm.faces:
            if f.material_index != ip:
                continue
            c = CI @ f.calc_center_median().to_4d()
            n = (CI @ f.normal.to_4d())
            x, y, z = c.x, c.y, c.z
            bt = S.belt(z)
            if name.startswith("door") or name == "body":
                # B pillar + quarter divider blackout
                if abs(x) > 0.5 and abs(n.x) > 0.5 and y > bt + 0.012 and (-0.262 < z < -0.105 or -0.842 < z < -0.785):
                    f.material_index = ib
                # belt rubber strip
                elif abs(x) > 0.6 and bt - 0.004 < y < bt + 0.017 and -1.1 < z < 0.75:
                    f.material_index = it
                # rocker underside / underbody
                elif y < 0.235 and n.y < -0.3:
                    f.material_index = it
        bm.to_mesh(o.data)
        bm.free()


def glass_finish(parts, M):
    for name, o in parts.items():
        if not name.startswith("glass"):
            continue
        bm = bmesh.new()
        bm.from_mesh(o.data)
        kill = [f for f in bm.faces if f.material_index != 0]
        bmesh.ops.delete(bm, geom=kill, context='FACES')
        # recess 4 mm inward
        for v in bm.verts:
            v.co -= v.normal * 0.004
        bm.to_mesh(o.data)
        bm.free()
        o.data.materials.clear()
        o.data.materials.append(M["gloss"] if name.startswith("glass_q") else M["glass"])


# ------------------------------------------------------------------ small parts
def rounded_box_obj(name, center, size, mat, parent=None, rot=None, levels=2):
    bm = bmesh.new()
    box(bm, (0, 0, 0), size, 0)
    recalc(bm)
    o = new_obj(name, bm, [mat], parent=None)
    add_mod(o, 'SUBSURF', levels=levels, render_levels=levels)
    apply_all(o)
    m = Matrix.Translation(center)
    if rot is not None:
        m = m @ rot.to_4x4()
    o.matrix_world = gmat(m)
    if parent is not None:
        o.parent = parent
        o.matrix_parent_inverse = parent.matrix_world.inverted()
    return o


def mirrors_handles(parts, M, doors):
    out = []
    for s, sd in ((1, "l"), (-1, "r")):
        door = doors["door_f" + sd]
        # mirror: base on the door sail + housing
        base = rounded_box_obj("mirror_base_" + sd, (0.86 * s, 1.03, 0.70), (0.07, 0.07, 0.15), M["black"], door,
                               Matrix.Rotation(math.radians(-8 * s), 3, 'Y'))
        hous = rounded_box_obj("mirror_" + sd, (0.955 * s, 1.07, 0.665), (0.19, 0.115, 0.085), M["paint"], door,
                               Matrix.Rotation(math.radians(-12 * s), 3, 'Y'))
        bm = bmesh.new()
        box(bm, (0.955 * s, 1.07, 0.618), (0.165, 0.092, 0.004), 0, rot=Matrix.Rotation(math.radians(-12 * s), 3, 'Y'))
        g = new_obj("mirror_glass_" + sd, bm, [M["mirror"]], smooth=False)
        g.parent = door
        g.matrix_parent_inverse = door.matrix_world.inverted()
        out += [base, hous, g]
        for dk, zc in (("door_f", 0.205), ("door_r", -0.62)):
            d = doors[dk + sd]
            yb = S.belt(zc) - 0.085
            xs = B.params(zc)[0] * 0.995
            h = rounded_box_obj("handle_" + dk[-1] + sd, (xs * s + 0.012 * s, yb, zc), (0.025, 0.03, 0.13), M["paint"], d)
            bm = bmesh.new()
            box(bm, (xs * s - 0.002 * s, yb, zc), (0.006, 0.05, 0.15), 0)
            r = new_obj("handle_recess_" + dk[-1] + sd, bm, [M["black"]], smooth=False)
            r.parent = d
            r.matrix_parent_inverse = d.matrix_world.inverted()
            out += [h, r]
    return out


def liners(M, root):
    bm = bmesh.new()
    for zc in (B.AXF, B.AXR):
        for s in (1, -1):
            rows = []
            for x in (0.47 * s, 0.88 * s):
                row = []
                for k in range(25):
                    a = math.radians(-15 + 210 * k / 24)
                    row.append(bm.verts.new(g2b((x, 0.335 + 0.383 * math.sin(a), zc + 0.383 * math.cos(a)))))
                rows.append(row)
            grid_faces(bm, rows, mat=0)
            # inner wall
            vs = [rows[0][k] for k in range(25)]
            cvs = [bm.verts.new(g2b((0.47 * s, 0.335, zc)))]
            for k in range(24):
                bm.faces.new((cvs[0], vs[k], vs[k + 1]))
    recalc(bm)
    o = new_obj("arch_liners", bm, [M["black"]], parent=root)
    m = o.data.materials[0]
    for p in o.data.polygons:
        pass
    return o


def wipers_etc(M, root):
    bm = bmesh.new()
    for x0, ang in ((0.05, 6), (-0.60, 3)):
        r = Matrix.Rotation(math.radians(ang), 3, 'Y') @ Matrix.Rotation(math.radians(-29), 3, 'X')
        box(bm, (x0 + 0.27, 1.045, 0.92), (0.56, 0.012, 0.018), 0, rot=r)
    o = new_obj("wipers_exhaust", bm, [M["gloss"], M["chrome"]], parent=root)
    return o


def rear_bits(parts, M, root):
    panels = [parts[k] for k in parts if not k.startswith("glass")]
    tree, _, _ = game_bvh(panels)
    out = []
    # lower black diffuser strip and corner reflectors (projected from behind)
    v = View((0, 0.0, 1.0))
    pts = [(0.58, 0.40, -2.3), (-0.58, 0.40, -2.3), (-0.62, 0.36, -2.3), (-0.6, 0.325, -2.3), (0.6, 0.325, -2.3), (0.62, 0.36, -2.3)]
    out.append(make_lamp("rear_diffuser", v, tree, pts, M, M["black"], M["black"], 0.01, [], parent=root, lens_off=0.003))
    for s in (1, -1):
        vv = View((-0.45 * s, 0.0, 1.0))
        c = (0.72 * s, 0.49, -2.2)
        pts = [(c[0] + 0.045 * math.cos(2 * math.pi * k / 12), c[1] + 0.014 * math.sin(2 * math.pi * k / 12), c[2]) for k in range(12)]
        out.append(make_lamp("reflector_" + ("l" if s > 0 else "r"), vv, tree, pts, M, M["red_dark"], M["red_dark"], 0.005, [],
                             parent=root, lens_off=0.002))
    # exhaust pipe (right side, under the bumper)
    bm = bmesh.new()
    rows = []
    for (r, z) in ((0.026, -2.02), (0.026, -2.235), (0.022, -2.235), (0.022, -2.15)):
        rows.append([bm.verts.new(g2b((-0.48 + r * math.cos(2 * math.pi * k / 16), 0.27 + r * math.sin(2 * math.pi * k / 16), z)))
                     for k in range(16)])
    grid_faces(bm, rows, closed_v=True)
    out.append(new_obj("exhaust", bm, [M["chrome"]], root))
    # roof antenna
    bm = bmesh.new()
    box(bm, (0, 1.525, -0.95), (0.03, 0.02, 0.07), 0)
    box(bm, (0, 1.64, -1.02), (0.005, 0.24, 0.005), 0, rot=Matrix.Rotation(math.radians(-35), 3, 'X'))
    out.append(new_obj("antenna", bm, [M["black"]], root, smooth=False))
    return out


def headliner(parts, M):
    for name, o in parts.items():
        if name.startswith("glass"):
            continue
        ih = mat_index(o, M["headliner"])
        ii = mat_index(o, M["inner"])
        for p in o.data.polygons:
            if p.material_index == ii:
                c = CI @ (o.matrix_world @ p.center).to_4d()
                if c.y > 1.33 and -1.15 < c.z < 0.3:
                    p.material_index = ih
