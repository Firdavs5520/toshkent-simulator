"""O'z shahar avtobusimiz (master 879-881, 901): 12 m past polli avtobus, brendsiz, ichi bilan.
Hech narsa yuklab olinmaydi: hammasi shu skriptda yasaladi (Blender bpy, Python modul sifatida).

    python3.11 -m venv /tmp/bv && /tmp/bv/bin/pip install bpy
    /tmp/bv/bin/python tools/busmodel/build.py assets/vehicles/avtobus.glb

O'yin koordinatalari: X yon (+X = haydovchi tomoni, chap), Y yuqori, Z oldinga. Eshiklar o'ng tomonda (-X).
Tugunlar (o'yin ishlatadi): door1a/door1b, door2a/door2b, door3a/door3b (eshik tavaqalari, o'z
markazida; ochilishda tashqariga -X va yon tomonga suriladi), wheel_fl/fr/rl/rr, sign_front, sign_side
(LED tablo joyi, o'yin raqamni Label3D bilan yozadi), seat_N (yo'lovchi o'rindiqlari, o'tirish nuqtasi),
validator_N, driver_seat, cam_inside (ichki kamera nuqtasi).
"""
import sys, math
import bpy, bmesh
from mathutils import Vector, Matrix

OUT = sys.argv[-1] if sys.argv[-1].endswith(".glb") else "/tmp/avtobus.glb"
bpy.ops.wm.read_factory_settings(use_empty=True)

L, W, H = 12.0, 2.55, 3.05
FLOOR = 0.36
AX_F, AX_R, WR = 3.35, -2.6, 0.5
DOORS = [(4.85, 1.2), (0.55, 1.25), (-4.25, 1.2)]     # (z markazi, eni) o'ng tomonda


def g2b(p):
    return Vector((p[0], -p[2], p[1]))


MATS = {}


def mat(name, col, rough=0.5, metal=0.0, alpha=1.0, emit=None, k=0.0):
    if name in MATS:
        return MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*col, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if alpha < 1.0:
        b.inputs["Alpha"].default_value = alpha
        m.blend_method = 'BLEND'
    if emit is not None:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = k
    MATS[name] = m
    return m


M = {
    "paint": mat("bus_paint", (0.9, 0.91, 0.9), 0.35, 0.0),
    "livery": mat("bus_livery", (0.05, 0.42, 0.46), 0.4),
    "stripe": mat("bus_stripe", (0.95, 0.66, 0.12), 0.4),
    "black": mat("bus_black", (0.03, 0.03, 0.035), 0.6),
    "trim": mat("bus_trim", (0.12, 0.12, 0.13), 0.5, 0.3),
    "glass": mat("bus_glass", (0.05, 0.08, 0.1), 0.05, 0.0, 0.45),
    "tyre": mat("bus_tyre", (0.035, 0.035, 0.035), 0.85),
    "rim": mat("bus_rim", (0.62, 0.63, 0.64), 0.35, 0.8),
    "head": mat("bus_headlamp", (0.9, 0.9, 0.85), 0.1, 0.0, 1.0, (1.0, 0.97, 0.9), 1.5),
    "tail": mat("bus_taillamp", (0.6, 0.04, 0.03), 0.2, 0.0, 1.0, (0.9, 0.05, 0.03), 1.0),
    "amber": mat("bus_amber", (0.9, 0.5, 0.05), 0.2, 0.0, 1.0, (1.0, 0.55, 0.05), 0.6),
    "led": mat("bus_led", (0.02, 0.02, 0.02), 0.2, 0.0, 1.0, (1.0, 0.45, 0.05), 0.15),
    "floor": mat("bus_floor", (0.22, 0.23, 0.24), 0.9),
    "wall_in": mat("bus_wall_in", (0.78, 0.79, 0.8), 0.6),
    "ceiling": mat("bus_ceiling", (0.88, 0.88, 0.87), 0.7),
    "seat": mat("bus_seat", (0.1, 0.22, 0.42), 0.85),
    "seat_frame": mat("bus_seat_frame", (0.55, 0.56, 0.58), 0.4, 0.7),
    "pole": mat("bus_pole", (0.95, 0.72, 0.08), 0.35, 0.3),
    "validator": mat("bus_validator", (0.95, 0.8, 0.1), 0.4),
    "screen": mat("bus_screen", (0.05, 0.25, 0.15), 0.1, 0.0, 1.0, (0.2, 1.0, 0.5), 0.5),
    "lightstrip": mat("bus_light", (0.95, 0.95, 0.95), 0.3, 0.0, 1.0, (1.0, 0.98, 0.92), 1.2),
    "dash": mat("bus_dash", (0.08, 0.08, 0.09), 0.7),
}

root = bpy.data.objects.new("avtobus", None)
bpy.context.scene.collection.objects.link(root)


def link(o, parent=None):
    bpy.context.scene.collection.objects.link(o)
    o.parent = parent or root
    return o


def empty(name, p, parent=None):
    e = bpy.data.objects.new(name, None)
    e.location = g2b(p)
    return link(e, parent)


def box(name, c, s, m, bevel=0.0, parent=None, seg=2):
    """game markaz c, o'lcham s (x, y, z)"""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * s[0], v.co.y * s[2], v.co.z * s[1]))
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=seg, affect='EDGES', profile=0.5)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(m)
    o = bpy.data.objects.new(name, me)
    o.location = g2b(c) - (parent.location if parent else Vector())
    return link(o, parent)


def cyl(name, c, r, h, m, axis="y", seg=16, parent=None, r2=None):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=h)
    rot = {"y": Matrix.Identity(4), "x": Matrix.Rotation(math.pi / 2, 4, 'Y'), "z": Matrix.Rotation(math.pi / 2, 4, 'X')}[axis]
    bmesh.ops.transform(bm, matrix=rot, verts=bm.verts)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(m)
    o = bpy.data.objects.new(name, me)
    o.location = g2b(c) - (parent.location if parent else Vector())
    return link(o, parent)


def boolean(target, cutter, op='DIFFERENCE'):
    md = target.modifiers.new("b", 'BOOLEAN')
    md.object = cutter
    md.operation = op
    md.solver = 'EXACT'
    bpy.context.view_layer.objects.active = target
    bpy.ops.object.modifier_apply(modifier=md.name)
    bpy.data.objects.remove(cutter, do_unlink=True)


# ---------------------------------------------------------------- kuzov
def body():
    prof = [(-L / 2, 0.3), (L / 2, 0.3), (L / 2, 0.75), (L / 2 - 0.05, 1.0), (L / 2 - 0.12, 2.85),
            (L / 2 - 0.3, H), (-L / 2 + 0.2, H), (-L / 2, 2.85)]
    me = bpy.data.meshes.new("kuzov")
    bm = bmesh.new()
    ring = []
    for z, y in prof:
        ring.append((bm.verts.new(g2b((-W / 2, y, z))), bm.verts.new(g2b((W / 2, y, z)))))
    n = len(ring)
    for i in range(n):
        a, b = ring[i], ring[(i + 1) % n]
        bm.faces.new((a[0], b[0], b[1], a[1]))
    bm.faces.new([r[1] for r in ring])
    bm.faces.new([r[0] for r in reversed(ring)])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # yon qirralar va tom yumaloq
    edges = [e for e in bm.edges if abs(e.verts[0].co.x - e.verts[1].co.x) > 0.1 or
             (abs(abs(e.verts[0].co.x) - W / 2) < 0.01 and e.verts[0].co.z > 2.0 and e.verts[1].co.z > 2.0)]
    bmesh.ops.bevel(bm, geom=[e for e in bm.edges if abs(e.verts[0].co.x - e.verts[1].co.x) < 0.01 and
                              min(e.verts[0].co.z, e.verts[1].co.z) > 2.0], offset=0.16, segments=4, affect='EDGES')
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("kuzov", me)
    link(o)
    # yon-tom qirrasini yumaloqlash (o'zgartiruvchi bilan, faqat burchak > 30 daraja)
    bv = o.modifiers.new("bv", 'BEVEL')
    bv.width = 0.12
    bv.segments = 4
    bv.limit_method = 'ANGLE'
    bv.angle_limit = math.radians(35)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier="bv")
    # ichini bo'shatish (qobiq 8-10 sm)
    inner = box("ich", (0, (FLOOR + H - 0.12) / 2, 0.0), (W - 0.16, H - 0.12 - FLOOR, L - 0.24), M["paint"])
    boolean(o, inner)
    # deraza qatori (ikki tomonda), old va orqa oyna, eshik o'rinlari, g'ildirak arkalari
    for sx in (-1, 1):
        boolean(o, box("dw", (sx * W / 2, 1.95, -0.45), (0.5, 1.3, L - 2.5), M["paint"]))
    boolean(o, box("ws", (0, 1.9, L / 2), (W - 0.36, 1.85, 0.6), M["paint"]))
    boolean(o, box("rw", (0, 2.2, -L / 2), (W - 0.5, 0.95, 0.5), M["paint"]))
    for z, w in DOORS:
        boolean(o, box("dc", (-W / 2, (FLOOR + 2.62) / 2, z), (0.5, 2.62 - FLOOR + 0.02, w), M["paint"]))
    boolean(o, box("dd", (W / 2, 1.5, 5.2), (0.5, 1.25, 0.7), M["paint"]))     # haydovchi derazasi pastroq
    for z in (AX_F, AX_R):
        boolean(o, cyl("ark", (0, WR, z), WR + 0.1, W + 0.4, M["paint"], "x", 32))
    # bo'yoq: pastki qism yashil-moviy, o'rtada sariq chiziq, qolgani oq
    me = o.data
    me.materials.clear()
    for k in ("paint", "livery", "stripe", "wall_in", "floor"):
        me.materials.append(M[k])
    for f in me.polygons:
        c = f.center
        gx, gy, gz = c.x, c.z, -c.y
        inside = abs(gx) < W / 2 - 0.06 and gy < H - 0.08 and abs(gz) < L / 2 - 0.1
        if inside:
            f.material_index = 4 if f.normal.z > 0.9 and gy < FLOOR + 0.05 else 3
        elif gy < 0.95:
            f.material_index = 1
        elif gy < 1.08:
            f.material_index = 2
        else:
            f.material_index = 0
    for f in me.polygons:
        f.use_smooth = False
    return o


kuzov = body()

# pol (ichki)
box("pol", (0, FLOOR - 0.02, -0.1), (W - 0.18, 0.04, L - 0.4), M["floor"])
box("shift", (0, H - 0.14, 0), (W - 0.2, 0.03, L - 0.5), M["ceiling"])
for sx in (-1, 1):
    box("chiroq_%d" % (sx + 1), (sx * 0.62, H - 0.16, -0.3), (0.12, 0.02, L - 1.8), M["lightstrip"])
    # deraza oynasi + ustunlar
    box("oyna_%d" % (sx + 1), (sx * (W / 2 - 0.035), 1.95, -0.45), (0.02, 1.3, L - 2.5), M["glass"])
    z = -L / 2 + 1.3
    while z < L / 2 - 1.6:
        near_door = sx < 0 and any(abs(z - dz) < dw / 2 + 0.1 for dz, dw in DOORS)
        if not near_door:
            box("ustun", (sx * (W / 2 - 0.03), 1.95, z), (0.04, 1.32, 0.09), M["black"])
        z += 1.45
    box("oyna_qora_ost", (sx * (W / 2 - 0.02), 1.31, -0.45), (0.03, 0.06, L - 2.5), M["black"])
    box("oyna_qora_ust", (sx * (W / 2 - 0.02), 2.6, -0.45), (0.03, 0.06, L - 2.5), M["black"])
box("old_oyna", (0, 1.9, L / 2 - 0.1), (W - 0.34, 1.86, 0.02), M["glass"])
box("orqa_oyna", (0, 2.2, -L / 2 + 0.04), (W - 0.48, 0.94, 0.02), M["glass"])
box("haydovchi_oyna", (W / 2 - 0.035, 1.5, 5.2), (0.02, 1.25, 0.7), M["glass"])

# LED tablolar: old tepada va o'ng yonda old eshik yonida
box("sign_front", (0, 2.82, L / 2 - 0.16), (W - 0.6, 0.3, 0.03), M["led"])
box("sign_side", (-W / 2 - 0.005, 2.45, 3.6), (0.02, 0.24, 1.3), M["led"])
box("sign_rear", (0, 2.82, -L / 2 + 0.02), (0.9, 0.25, 0.02), M["led"])

# bamperlar, chiroqlar
box("bamper_old", (0, 0.45, L / 2 + 0.04), (W - 0.04, 0.32, 0.12), M["black"], 0.03)
box("bamper_orqa", (0, 0.45, -L / 2 - 0.04), (W - 0.04, 0.32, 0.12), M["black"], 0.03)
for sx in (-1, 1):
    box("fara", (sx * 0.95, 0.82, L / 2 + 0.005), (0.42, 0.16, 0.04), M["head"], 0.02)
    box("burilish_old", (sx * 1.18, 0.82, L / 2 + 0.005), (0.1, 0.12, 0.04), M["amber"])
    box("stop_chiroq", (sx * 1.1, 1.1, -L / 2 - 0.005), (0.18, 0.5, 0.04), M["tail"], 0.02)
    box("burilish_orqa", (sx * 1.1, 0.75, -L / 2 - 0.005), (0.18, 0.14, 0.04), M["amber"])
    # oynalar (ko'zgu): old burchakdan oldinga chiqqan tirsak
    arm = box("kozgu_tirsak", (sx * (W / 2 + 0.12), 2.55, L / 2 - 0.05), (0.26, 0.04, 0.04), M["black"])
    box("kozgu", (sx * (W / 2 + 0.24), 2.25, L / 2 + 0.08), (0.08, 0.42, 0.2), M["black"], 0.02)
box("konditsioner", (0, H + 0.12, -1.2), (1.6, 0.24, 2.6), M["paint"], 0.06)
box("tom_qopqoq", (0, H + 0.04, 2.8), (0.8, 0.08, 0.9), M["trim"], 0.02)
box("raqam_old", (0, 0.45, L / 2 + 0.105), (0.52, 0.11, 0.01), M["paint"])
box("raqam_orqa", (0, 0.45, -L / 2 - 0.105), (0.52, 0.11, 0.01), M["paint"])

# eshiklar: har biri ikki tavaqa (shisha + qora rom), o'z tuguni ostida
for i, (z, w) in enumerate(DOORS):
    for j, s in enumerate((1, -1)):
        nm = "door%d%s" % (i + 1, "ab"[j])
        e = empty(nm, (-W / 2 + 0.03, 0, z + s * w / 4))
        cz, hw, yc, hh = z + s * w / 4, w / 4 - 0.01, (FLOOR + 2.6) / 2, (2.6 - FLOOR) / 2
        # rom: to'rt tomoni + o'rtadagi ko'ndalang tutqich, ichida shisha
        for (dz, dy, sz, sy) in ((hw - 0.04, 0, 0.08, 2 * hh), (-hw + 0.04, 0, 0.08, 2 * hh),
                                 (0, hh - 0.05, 2 * hw, 0.1), (0, -hh + 0.12, 2 * hw, 0.24), (0, -0.15, 2 * hw, 0.06)):
            box(nm + "_rom", (-W / 2 + 0.03, yc + dy, cz + dz), (0.05, sy, sz), M["trim"], 0.008, e)
        box(nm + "_shisha", (-W / 2 + 0.03, yc + 0.02, cz), (0.015, 2 * hh - 0.3, 2 * hw - 0.12), M["glass"], 0.0, e)

# g'ildiraklar: shina + disk, old ikkisi rulga buriladi
for nm, z in (("f", AX_F), ("r", AX_R)):
    for sd, sx in (("l", 1), ("r", -1)):
        e = empty("wheel_%s%s" % (nm, sd), (sx * (W / 2 - 0.2), WR, z))
        t = cyl("shina_%s%s" % (nm, sd), (sx * (W / 2 - 0.2), WR, z), WR, 0.3, M["tyre"], "x", 28, e)
        d = cyl("disk_%s%s" % (nm, sd), (sx * (W / 2 - 0.05), WR, z), WR * 0.58, 0.02, M["rim"], "x", 20, e)
        h = cyl("gupchak_%s%s" % (nm, sd), (sx * (W / 2 - 0.035), WR, z), 0.12, 0.04, M["trim"], "x", 10, e)

# ---------------------------------------------------------------- ichi
def seat(nm, x, z, face=1.0, podium=0.0):
    """face = +1 oldinga qaragan. Qaytaradi: o'tirish nuqtasi (bo'sh tugun)."""
    y0 = FLOOR + podium
    box(nm + "_oyoq", (x, y0 + 0.2, z), (0.06, 0.4, 0.06), M["seat_frame"])
    box(nm + "_o", (x, y0 + 0.45, z), (0.44, 0.09, 0.44), M["seat"], 0.03)
    box(nm + "_s", (x, y0 + 0.82, z - face * 0.21), (0.44, 0.62, 0.08), M["seat"], 0.03)
    box(nm + "_t", (x, y0 + 1.15, z - face * 0.23), (0.4, 0.04, 0.05), M["seat_frame"])
    return empty(nm, (x, y0 + 0.5, z))


si = 0
# chap tomon (+X): ikki kishilik qatorlar; o'ng tomon (-X): eshiklardan bo'sh joylarda bir kishilik
z = 3.6
while z > -5.3:
    pod = 0.28 if z < -1.6 else 0.0          # orqa o'qi ustida ko'tarilgan qator
    if not (AX_F - 0.7 < z < AX_F + 0.7):
        for x in (W / 2 - 0.36, W / 2 - 0.82):
            seat("seat_%d" % si, x, z, 1.0, pod)
            si += 1
    if not any(abs(z - dz) < dw / 2 + 0.35 for dz, dw in DOORS) and not (AX_F - 0.7 < z < AX_F + 0.7) and z < 2.6:
        seat("seat_%d" % si, -W / 2 + 0.36, z, 1.0, pod)
        si += 1
    z -= 0.82
for z in (AX_F, AX_R):
    for sx in (-1, 1):
        box("arka_ichi", (sx * (W / 2 - 0.33), FLOOR + 0.36, z), (0.5, 0.72, 1.35), M["floor"], 0.08)
box("old_panjara", (0, 0.66, L / 2 + 0.01), (W - 0.5, 0.12, 0.03), M["black"])
if True:
    box("orqa_podium", (0, FLOOR + 0.14, -3.9), (W - 0.2, 0.28, 3.4), M["floor"])
    box("orqa_zina", (0, FLOOR + 0.07, -2.1), (1.1, 0.14, 0.3), M["floor"])

# tutqichlar: vertikal sariq ustunlar va shiftdagi uzun quvurlar
pz = 4.2
while pz > -5.4:
    for x in (0.2, -0.62):
        cyl("tutqich", (x, (FLOOR + H - 0.14) / 2, pz), 0.02, H - 0.14 - FLOOR, M["pole"], "y", 8)
    pz -= 1.6
for x in (0.55, -0.55):
    cyl("shift_quvur", (x, 2.3, -0.4), 0.018, L - 1.8, M["pole"], "z", 8)
# validatorlar: har eshik yonida ustunda
for i, (z, w) in enumerate(DOORS):
    vz = z + w / 2 + 0.2
    cyl("validator_ustun_%d" % i, (-0.7, (FLOOR + 2.3) / 2, vz), 0.02, 2.3 - FLOOR, M["pole"], "y", 8)
    box("validator_%d" % i, (-0.7, 1.25, vz - 0.06), (0.16, 0.24, 0.09), M["validator"], 0.015)
    box("validator_ekran_%d" % i, (-0.7, 1.29, vz - 0.11), (0.1, 0.08, 0.005), M["screen"])
    empty("validator_%d_p" % i, (-0.7, 1.25, vz - 0.15))

# haydovchi kabinasi: chap old burchak
box("kabina_devor", (W / 2 - 0.85, (FLOOR + 2.1) / 2, 4.6), (0.04, 2.1 - FLOOR, 1.3), M["trim"])
box("kabina_orqa", (W / 2 - 0.45, (FLOOR + 1.4) / 2, 4.0), (0.8, 1.4 - FLOOR, 0.04), M["trim"])
box("panel", (0.1, 1.05, L / 2 - 0.4), (W - 0.3, 0.3, 0.5), M["dash"], 0.04)
seat("driver_seat", W / 2 - 0.5, 4.75, 1.0, 0.15)
rul = bpy.data.objects.new("steerwheel", bpy.data.meshes.new("steerwheel"))
bm = bmesh.new()
bmesh.ops.create_circle(bm, cap_ends=False, segments=24, radius=0.24)
bmesh.ops.transform(bm, matrix=Matrix.Rotation(math.radians(35), 4, 'X'), verts=bm.verts)
bm.to_mesh(rul.data)
bm.free()
mod = rul.modifiers.new("sk", 'SKIN')
link(rul)
rul.location = g2b((W / 2 - 0.5, 1.25, 5.35))
bpy.context.view_layer.objects.active = rul
for v in rul.data.skin_vertices[0].data:
    v.radius = (0.022, 0.022)
bpy.ops.object.modifier_apply(modifier="sk")
rul.data.materials.append(M["dash"])
empty("cam_inside", (-0.2, 1.65, -1.0))

# ---------------------------------------------------------------- eksport
bpy.ops.object.select_all(action='DESELECT')
tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects if o.type == 'MESH')
print("avtobus: o'rindiq", si, "uchburchak", tris)
bpy.ops.export_scene.gltf(filepath=OUT, export_format='GLB', export_apply=True, export_yup=True)
print("saved", OUT)
