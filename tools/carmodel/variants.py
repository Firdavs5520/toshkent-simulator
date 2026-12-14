"""Own-name cars made from the Kobra build by a smooth space warp (game coords, metres).

Each variant maps Kobra's length stations to new ones (pchip, slope = wheel scale around the axles so the
wheel arches stay round), scales width, lifts the roof/greenhouse and, for hatchbacks, raises the rear deck
so the roof runs back to a near-vertical tailgate. Wheels are moved, not warped, and scaled uniformly.
Usage: build.py -- variant <name> export assets/cars/<name>.glb
"""
import bpy, math
from mathutils import Matrix, Vector
from common import pchip, smooth, g2b, C, CI
import body as B

AF, AR = B.AXF, B.AXR


def _zmap(front_axle, wb, f_over, r_over, s, rear_keys=None):
    """control points Kobra z -> new z. Slope s on +-0.42 m around each axle."""
    fa, ra = front_axle, front_axle - wb
    keys = [(B.ZR, ra - r_over)]
    keys += rear_keys(ra) if rear_keys else []
    keys += [(AR - 0.42, ra - 0.42 * s), (AR, ra), (AR + 0.42, ra + 0.42 * s),
             (AF - 0.42, fa - 0.42 * s), (AF, fa), (AF + 0.42, fa + 0.42 * s), (B.ZF, fa + f_over)]
    return keys


VARIANTS = {
    # compact sedan: shorter wheelbase, slightly taller glasshouse, longer trunk
    "neksus": dict(s=0.97, ws=0.975, zmap=_zmap(1.26, 2.50, 0.84, 1.00, 0.97), roof=0.035,
                   lift=[(-0.9, 0.0), (-1.4, 0.0)], tail=0.0),
    # small hatchback: short nose, long roof, tall tailgate
    "uchqun": dict(s=0.94, ws=0.915, zmap=_zmap(1.14, 2.38, 0.70, 0.56, 0.94), roof=0.07,
                   lift=[(-0.85, 0.0), (-1.1, 0.02), (-1.4, 0.06), (-1.69, 0.13), (-2.24, 0.15)],
                   tail=1.0, taper=0.09),
    # tiny city car: tall and narrow, very short overhangs
    "matis": dict(s=0.87, ws=0.86, zmap=_zmap(1.06, 2.34, 0.62, 0.50, 0.87), roof=0.11,
                  lift=[(-0.85, 0.0), (-1.1, 0.03), (-1.4, 0.08), (-1.69, 0.16), (-2.24, 0.18)],
                  tail=1.0, taper=0.12),
}


def warp(p, V):
    x, y, z = p
    s = V["s"]
    z2 = pchip(V["zmap"], z)
    # greenhouse lift above the belt, rear deck lift for hatches
    w_up = smooth(0.98, 1.14, y)
    lift = pchip(sorted(V["lift"]), z)
    y2 = y + V["roof"] * smooth(0.95, 1.30, y) * smooth(-2.0, -1.2, z) * smooth(2.0, 1.1, z) + lift * w_up
    # cabin roof extra only between the pillars (keeps the hood/deck height)
    y2 *= s
    # hatch tail: upper rear corners pulled in (tumblehome), so the tailgate is not a box
    tp = V.get("taper", 0.0) * smooth(-1.35, -2.24, z) * smooth(0.85, 1.35, y)
    x2 = x * V["ws"] * (1.0 - tp)
    return (x2, y2, z2)


def _game(v_world):
    p = CI @ v_world.to_4d()
    return (p.x, p.y, p.z)


def _blend(p):
    return g2b(p)


def _in_wheel(ob):
    o = ob
    while o is not None:
        if o.name.startswith("wheel_") and o.type == 'EMPTY':
            return True
        o = o.parent
    return False


def apply(name, root):
    V = VARIANTS[name]
    objs = list(bpy.context.scene.objects)
    parents = {}
    # 1) meshes outside the wheels: bake the world matrix into the data, then warp every vertex
    for ob in objs:
        if ob.type != 'MESH' or _in_wheel(ob):
            continue
        if ob.data.users > 1:
            ob.data = ob.data.copy()
        mw = ob.matrix_world.copy()
        parents[ob] = ob.parent
        ob.parent = None
        ob.matrix_world = mw
        ob.data.transform(mw)
        ob.matrix_world = Matrix.Identity(4)
        for v in ob.data.vertices:
            v.co = _blend(warp(_game(v.co), V))
        ob.data.update()
    # 2) empties top-down (doors, steerwheel...); wheel pivots move to the new axle and scale uniformly
    def depth(o):
        d = 0
        while o.parent is not None:
            o = o.parent
            d += 1
        return d
    empties = sorted([o for o in objs if o.type == 'EMPTY' and o is not root], key=depth)
    for e in empties:
        if e.name.startswith("wheel_") and not e.name.endswith("_spin"):
            g = _game(e.matrix_world.translation)
            z2 = pchip(V["zmap"], g[2])
            newp = _blend((g[0] * V["ws"], B.WR * V["s"], z2))
            e.matrix_world = Matrix.Translation(newp) @ Matrix.Scale(V["s"], 4)
        elif not _in_wheel(e):
            g = _game(e.matrix_world.translation)
            m = e.matrix_world.copy()
            m.translation = _blend(warp(g, V))
            e.matrix_world = m
    # 3) put the meshes back under their parents (door panels follow the hinge empties again)
    for ob, par in parents.items():
        if par is not None:
            ob.parent = par
            ob.matrix_parent_inverse = par.matrix_world.inverted()
    root.name = name
    return V


def report(V):
    """numbers for car_factory MODEL_FIX: cabin points, badge/plate heights, size"""
    pts = {"hip": (0.37, 0.53, -0.15), "eye": (0.37, 1.22, -0.26), "wheel": (0.37, 0.90, 0.323)}
    out = {k: tuple(round(c, 3) for c in warp(p, V)) for k, p in pts.items()}
    out["badges"] = [round(warp((0, 0.735, B.ZF), V)[1], 3), round(warp((0, 0.95, B.ZR), V)[1], 3)]
    out["plates"] = [round(warp((0, 0.44, B.ZF), V)[1], 3), round(warp((0, 0.565, B.ZR), V)[1], 3)]
    out["L"] = round(pchip(V["zmap"], B.ZF) - pchip(V["zmap"], B.ZR), 3)
    out["W"] = round(2 * B.W0 * V["ws"], 3)
    out["H"] = round(warp((0, 1.514, -0.4), V)[1], 3)
    return out
