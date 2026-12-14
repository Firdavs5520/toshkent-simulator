"""Tayyor (CC BY) mashina modelini o'yin formatiga keltiradi.

    bv/bin/python tools/carmodel/import_ready.py -- <car> <src.glb> <out.glb>

Natija Kobra glb bilan bir xil tuzilishda: door_fl..rr ilgak bo'shliqlari (eshik paneli + oynasi),
wheel_xx > wheel_xx_spin, steerwheel, Kobra salonidan olingan interior_* qismlar,
kuzov materiali "painttex" (o'yin uni maska orqali bo'yaydi). Oldi -Y, haydovchi +X (Blender).
"""
import bpy, bmesh, sys, os, math
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
KOBRA = os.path.join(HERE, "..", "..", "assets", "cars", "kobra.glb")

# Har mashina: asl obyekt nomlari, eshik chegaralari (y, z) ko'pburchak, ilgak, salon joylashuvi.
CARS = {
    "neksus": {
        "body": "Plane.002_Low_Body_0",
        "glass": ["Plane.054_Glass_0", "Plane.002_Low_Glass_0", "Plane.001_Glass_0"],
        "tyres": {"fl": "Tire_Low.003_Wheel_0", "fr": "Tire_Low.002_Wheel_0",
                  "rl": "Tire_Low.001_Wheel_0", "rr": "Tire_Low.004_Wheel_0"},
        "hubs": {"fl": "Disk_Pered_Low.001_Body_0", "fr": "Disk_Pered_Low_Body_0"},
        "side_x": 0.55,
        "doors": {
            "f": [(-0.52, 0.27), (0.26, 0.27), (0.26, 1.235), (-0.13, 1.235), (-0.145, 1.2), (-0.25, 1.1), (-0.43, 1.0), (-0.50, 0.88)],    # old cheti oyna old chetidan 1.5 sm orqada: A-ustun kuzovda qoladi
            "r": [(0.26, 0.27), (0.93, 0.27), (0.93, 0.86), (0.86, 0.86), (0.86, 1.235), (0.26, 1.235)],
        },
        "hinge_x": 0.90, "hinge_z": 0.62,
        "L": 4.48,               # o'yindagi uzunlik (spec L bilan bir xil)
        "int_scale": 0.924,
        "dash_drop": 0.10, "dash_back": 0.03, "keep": [((0.25, 1.0), (1.85, 2.4), (0.48, 0.8))], "shelf": {"from": 1.29, "y": 1.54, "z": 0.92, "x": 0.62},    # Kobra paneli bu mashinaning past oynasiga sig'sin
        "old_cabin": [((-0.62, 0.62), (-0.72, -0.3), (0.6, 0.98)), ((-0.5, 0.5), (-0.3, 1.38), (0.45, 1.2))],   # asl modelning dag'al saloni (o'rniga Kobra saloni)      # model haqiqiydan kichik (4.14 m): salon ham shuncha kichrayadi
    },
}


def inside(p, poly):
    y, z = p
    c = False
    j = len(poly) - 1
    for i in range(len(poly)):
        yi, zi = poly[i]
        yj, zj = poly[j]
        if (zi > z) != (zj > z) and y < (yj - yi) * (z - zi) / (zj - zi + 1e-12) + yi:
            c = not c
        j = i
    return c


def flatten():
    for o in list(bpy.data.objects):
        if o.type == 'MESH':
            mw = o.matrix_world.copy()
            o.parent = None
            o.data.transform(mw)
            o.matrix_world = Matrix.Identity(4)
    for o in list(bpy.data.objects):
        if o.type != 'MESH':
            bpy.data.objects.remove(o)


def split(obj, cfg, sign, poly, name):
    """obj dan (y,z) ko'pburchak ichidagi yon yuzalarni kesib, yangi obyekt qiladi."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    sx = cfg["side_x"]
    for (y0, z0), (y1, z1) in zip(poly, poly[1:] + poly[:1]):
        side = [f for f in bm.faces if f.calc_center_median().x * sign > sx]
        if not side:
            break
        geom = list({e for f in side for e in f.edges}) + side + list({v for f in side for v in f.verts})
        d = Vector((0, y1 - y0, z1 - z0))
        n = Vector((0, -d.z, d.y)).normalized()
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=Vector((0, y0, z0)), plane_no=n)
    sel = []
    for f in bm.faces:
        c = f.calc_center_median()
        if c.x * sign > sx and inside((c.y, c.z), poly):
            sel.append(f)
    nb = bmesh.new()
    vmap = {}
    uvs = bm.loops.layers.uv
    for ln in uvs.keys():
        nb.loops.layers.uv.new(ln)
    for f in sel:
        vs = []
        for v in f.verts:
            if v not in vmap:
                vmap[v] = nb.verts.new(v.co)
            vs.append(vmap[v])
        nf = nb.faces.new(vs)
        nf.material_index = f.material_index
        nf.smooth = f.smooth
        for l0, l1 in zip(f.loops, nf.loops):
            for ln in uvs.keys():
                l1[nb.loops.layers.uv[ln]].uv = l0[uvs[ln]].uv
    bmesh.ops.delete(bm, geom=sel, context='FACES_ONLY')
    bm.to_mesh(obj.data)
    me = bpy.data.meshes.new(name)
    nb.to_mesh(me)
    for m in obj.data.materials:
        me.materials.append(m)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def empty(name, loc, parent=None):
    e = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(e)
    e.location = loc
    bpy.context.view_layer.update()
    if parent:
        e.parent = parent
        e.matrix_parent_inverse = parent.matrix_world.inverted()
    return e


def reparent(o, p):
    bpy.context.view_layer.update()
    mw = o.matrix_world.copy()
    o.parent = p
    o.matrix_parent_inverse = p.matrix_world.inverted()
    o.matrix_world = mw
    bpy.context.view_layer.update()


def bbox(o):
    vs = [o.matrix_world @ v.co for v in o.data.vertices]
    return (Vector([min(v[i] for v in vs) for i in range(3)]), Vector([max(v[i] for v in vs) for i in range(3)]))


def _box(a, r):
    """numpy box blur (integral image)."""
    import numpy as np
    p = np.pad(a, r, mode="edge")
    c = np.pad(p.cumsum(0).cumsum(1), ((1, 0), (1, 0)))
    k = 2 * r + 1
    return (c[k:, k:] - c[:-k, k:] - c[k:, :-k] + c[:-k, :-k]) / (k * k)


def outer_mask(m, w, h, keep=()):
    """Kuzovning tashqi yuzalari (normal tashqariga qaragan, tag emas) UV da: zang/kir shu joyda bo'yoq bilan almashadi."""
    import numpy as np
    from PIL import Image, ImageDraw
    obs = [o for o in bpy.data.objects if o.type == 'MESH' and m.name in [x.name for x in o.data.materials if x]]
    if not obs:
        return None
    pts = [o.matrix_world @ v.co for o in obs for v in o.data.vertices]
    lo = Vector([min(p[i] for p in pts) for i in range(3)])
    hi = Vector([max(p[i] for p in pts) for i in range(3)])
    cen = (lo + hi) / 2
    im = Image.new("L", (w, h), 0)
    dr = ImageDraw.Draw(im)
    for o in obs:
        uv = o.data.uv_layers.active
        if uv is None:
            continue
        mi = [i for i, x in enumerate(o.data.materials) if x and x.name == m.name]
        nm3 = o.matrix_world.to_3x3()
        for f in o.data.polygons:
            if f.material_index not in mi:
                continue
            c = o.matrix_world @ f.center
            n = (nm3 @ f.normal).normalized()
            d = c - cen
            d.z = (c.z - lo.z) - (hi.z - lo.z) * 0.35     # past markaz: g'ildirak ustidagi kuzov ham tashqi
            zmin = min((o.matrix_world @ o.data.vertices[vi].co).z for vi in f.vertices)   # uchburchak juftlari bir xil qaror (tishsiz)
            if any(x0 < abs(c.x) < x1 and y0 < c.y < y1 and z0 < c.z < z1 for (x0, x1), (y0, y1), (z0, z1) in keep):
                continue      # chiroq oynalari: kir deb bo'yalmaydi
            if n.z < -0.3 or zmin < lo.z + 0.18 or n.dot(d.normalized()) < 0.15:
                continue
            dr.polygon([(uv.data[li].uv.x * w, uv.data[li].uv.y * h) for li in f.loop_indices], fill=255)
    return np.asarray(im, dtype=np.float32) / 255


def paint_mask(m, out, keep=()):
    """Bo'yoq joylarini och kulrang qiladi va maska PNG yozadi: ko'k bo'yoq + tashqi kuzovdagi zang/kir.
    Chiziq va dog'lar xira panel soyasi bilan almashadi; qora rezina va xrom o'z holicha.
    O'yin maska ostidagi joyni tanlangan rangga ko'paytiradi (car_factory._repaint, painttex)."""
    import numpy as np
    img = None
    for l in m.node_tree.links:
        if l.to_socket.name == "Base Color" and l.from_node.type == 'TEX_IMAGE':
            img = l.from_node.image
    if img is None:
        return
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    r, g, b = px[..., 0], px[..., 1], px[..., 2]
    lum = 0.3 * r + 0.59 * g + 0.11 * b
    sat = np.max(px[..., :3], -1) - np.min(px[..., :3], -1)
    blue = np.clip((b - np.maximum(r, g)) / 0.05, 0, 1)        # ko'k ustunligi = bo'yoq
    outer = outer_mask(m, w, h, keep)
    if outer is not None:
        lamp = (r > 1.7 * g) | ((r > 0.35) & (b < 0.35 * r) & (g > 0.45 * r))   # qizil va sariq chiroq oynalari
        dirt = outer * ((lum > 0.2) & ~((lum > 0.6) & (sat < 0.08)) & ~lamp)   # qora rezina, xrom va chiroqlar emas
        paint = np.clip(_box(np.maximum(blue, dirt), 1) * 1.3, 0, 1)
    else:
        paint = blue
    ref = np.percentile(lum[blue > 0.5], 70) if (blue > 0.5).any() else 0.3
    grey = 0.82 * np.clip(0.92 + 0.08 * _box(lum, 14) / max(ref, 1e-3), 0.75, 1.02)
    for c in range(3):
        px[..., c] = px[..., c] * (1 - paint) + grey * paint
    img.pixels[:] = px.ravel()
    img.pack()
    mk = bpy.data.images.new("mask", w, h)
    mp = np.ones((h, w, 4), dtype=np.float32)
    for c in range(3):
        mp[..., c] = paint
    mk.pixels[:] = mp.ravel()
    mk.filepath_raw = os.path.splitext(out)[0] + "_mask.png"
    mk.file_format = 'PNG'
    mk.save()
    print("MASK", mk.filepath_raw, "paint share %.2f" % float(paint.mean()))


def main():
    a = sys.argv[sys.argv.index("--") + 1:]
    car, src, out = a[0], a[1], a[2]
    cfg = CARS[car]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=src)
    flatten()
    ob = bpy.data.objects
    root = empty(car, (0, 0, 0))
    body = ob[cfg["body"]]
    body.name = "body"
    # asl saloni olib tashlanadi (bizniki qo'yiladi)
    if "old_cabin" in cfg:
        bm = bmesh.new()
        bm.from_mesh(body.data)
        dead = []
        for f in bm.faces:
            c = f.calc_center_median()
            for (x0, x1), (y0, y1), (z0, z1) in cfg["old_cabin"]:
                if x0 < c.x < x1 and y0 < c.y < y1 and z0 < c.z < z1:
                    dead.append(f)
                    break
        bmesh.ops.delete(bm, geom=dead, context='FACES')
        bm.to_mesh(body.data)
        print("old cabin faces removed:", len(dead))
    # oynalar bitta obyekt
    gl = [ob[n] for n in cfg["glass"]]
    with bpy.context.temp_override(active_object=gl[0], selected_editable_objects=gl):
        bpy.ops.object.join()
    glass = gl[0]
    glass.name = "glass"
    wsn = min((v.co.copy() for v in glass.data.vertices if abs(v.co.x) < 0.3 and v.co.z > 0.8), key=lambda c: c.y)   # old oyna pastki cheti
    # eshiklar: kuzov paneli + oynasi ilgak bo'shlig'iga
    for side, sign in (("l", 1), ("r", -1)):
        for fr, poly in cfg["doors"].items():
            key = "door_" + fr + side
            panel = split(body, cfg, sign, poly, key + "_panel")
            pg = split(glass, cfg, sign, poly, "glass_" + fr + side)
            y0 = min(p[0] for p in poly)
            hinge = empty(key, (sign * cfg["hinge_x"], y0, cfg["hinge_z"]), root)
            # eshik ochilganda ichi bo'sh ko'rinmasin: qalinlik
            mod = panel.modifiers.new("th", 'SOLIDIFY')
            mod.thickness = 0.025
            mod.offset = -1.0
            with bpy.context.temp_override(object=panel, active_object=panel):
                bpy.ops.object.modifier_apply(modifier="th")
            for o in (panel, pg):
                reparent(o, hinge)
    # g'ildiraklar
    for k, tn in cfg["tyres"].items():
        t = ob[tn]
        mn, mx = bbox(t)
        c = (mn + mx) / 2
        piv = empty("wheel_" + k, c, root)
        spin = empty("wheel_" + k + "_spin", c, piv)
        t.name = "wheel_" + k + "_tyre"
        reparent(t, spin)
        hn = cfg.get("hubs", {}).get(k)
        if hn:
            h = ob[hn]
            h.name = "wheel_" + k + "_hub"
            reparent(h, spin)
    for o in (body, glass):
        reparent(o, root)
    # salon: Kobra modelidan interior_* va rul
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=KOBRA)
    new = [o for o in bpy.data.objects if o not in before]
    kb = next(o for o in new if o.name.startswith("body"))
    kws = next(o for o in new if o.name.startswith("glass_ws"))
    kmin = bbox(kb)[0]
    kall = [bbox(o) for o in new if o.type == 'MESH']
    kc = (Vector([min(b[0][i] for b in kall) for i in range(3)]) + Vector([max(b[1][i] for b in kall) for i in range(3)])) / 2
    kz0 = min(b[0].z for b in kall)
    wsv = [kws.matrix_world @ v.co for v in kws.data.vertices]
    kws = min((v for v in wsv if abs(v.x) < 0.3), key=lambda c: c.y)
    s = cfg["int_scale"]
    nmin = bbox(body)[0]
    # salon: bo'yiga old oyna bo'yicha, balandligiga pol bo'yicha; panel alohida pasaytiriladi
    off = Vector((0, wsn.y - kws.y * s, nmin.z - kmin.z * s))
    xf = Matrix.Translation(off) @ Matrix.Scale(s, 4)
    keep = []
    for o in new:
        n = o.name
        if o.type == 'MESH' and n.startswith("interior_"):
            keep.append(o)
    sw = next(o for o in new if o.name.startswith("steerwheel"))
    swm = sw.matrix_world.copy()
    for o in keep:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = xf @ mw
    for o in new:
        if o not in keep:
            bpy.data.objects.remove(o)
    dash = Matrix.Translation((0, cfg.get("dash_back", 0.0), -cfg.get("dash_drop", 0.0)))
    for o in keep:
        if any(w in o.name for w in ("dash", "gauges", "trim", "steering", "levers")):
            o.matrix_world = dash @ o.matrix_world
    # orqa polka (Kobra uzunroq): orqa oyna ostidan chiqmasin
    sh = cfg.get("shelf")
    if sh:
        for o in keep:
            if o.name.startswith("interior_floor"):
                mw, iw = o.matrix_world, o.matrix_world.inverted()
                for v in o.data.vertices:
                    p = mw @ v.co
                    if p.y > sh["from"] and p.z > sh["z"] - 0.1:
                        p.y = min(p.y, sh["y"])
                        p.z = min(p.z, sh["z"])
                        p.x = max(-sh["x"], min(sh["x"], p.x))
                        v.co = iw @ p
    swe = empty("steerwheel", dash @ xf @ swm.translation, root)
    for o in keep:
        c = (bbox(o)[0] + bbox(o)[1]) / 2
        tgt = root
        if o.name.startswith("interior_steering"):
            tgt = swe
        elif "doorcard" in o.name or "armrest" in o.name:
            k = o.name.split("_")[-1].split(".")[0]      # fl/fr/rl/rr
            tgt = ob.get("door_" + k, root)
        reparent(o, tgt)
    # oyna: iflos teksturasiz, toza to'q tonirovka (ichkari ko'rinadi), ikki tomonlama
    for m in glass.data.materials:
        bs = m.node_tree.nodes.get("Principled BSDF")
        if bs:
            for l in list(bs.inputs["Base Color"].links) + list(bs.inputs["Alpha"].links):
                m.node_tree.links.remove(l)
            bs.inputs["Base Color"].default_value = (0.03, 0.045, 0.05, 1)
            bs.inputs["Alpha"].default_value = 0.42
            bs.inputs["Roughness"].default_value = 0.04
            bs.inputs["Metallic"].default_value = 0.0
        m.use_backface_culling = False
        m.blend_method = 'BLEND'
    # kuzov materiali: o'yin bo'yashi uchun nom, shaffof emas
    for m in body.data.materials:
        paint_mask(m, out, cfg.get("keep", ()))
        m.name = "painttex"
        m.blend_method = 'OPAQUE'
        m.use_backface_culling = False     # ustun/tom ichkaridan ham ko'rinsin (yupqa qobiq)
        m.surface_render_method = 'DITHERED'
    # o'yindagi salon nuqtalari (car_factory MODEL_FIX "cabin"): Kobra qiymatlaridan
    bpy.context.view_layer.update()
    al = [bbox(o) for o in bpy.data.objects if o.type == 'MESH']
    mn = Vector([min(b[0][i] for b in al) for i in range(3)])
    mx = Vector([max(b[1][i] for b in al) for i in range(3)])
    k = cfg["L"] / (mx.y - mn.y)
    cy = (mn.y + mx.y) / 2
    KC = {"hip": (0.37, 0.53, -0.15), "eye": (0.37, 1.22, -0.26), "wheel": (0.37, 0.90, 0.323)}
    rep = {}
    for nm, (gx, gy, gz) in KC.items():
        b = Vector((gx, kc.y - gz, gy + kz0))
        b = (dash if nm == "wheel" else Matrix.Identity(4)) @ xf @ b
        rep[nm] = (round(b.x * k, 3), round((b.z - mn.z) * k, 3), round(-(b.y - cy) * k, 3))
    print("CABIN_REPORT", rep, "len", round(mx.y - mn.y, 3), "k", round(k, 3))
    # 3-chi va keyingi UV qatlamlari Godotda CUSTOM0 bo'lib qoladi va MeshFlatten birlashtirishini buzadi
    for o in bpy.data.objects:
        if o.type == 'MESH':
            while len(o.data.uv_layers) > 2:
                o.data.uv_layers.remove(o.data.uv_layers[-1])
    bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_apply=False, export_attributes=False, export_vertex_color='NONE')
    print("EXPORTED", out)


main()
