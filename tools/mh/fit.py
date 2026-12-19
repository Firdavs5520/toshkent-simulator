# MH hero (hero.blend) -> our UAL/Quaternius skeleton (same rest orientations, MH joint positions) -> GLB
import bpy, sys, mathutils
args = sys.argv[sys.argv.index("--")+1:]
bpy.ops.wm.open_mainfile(filepath=args[0])
OUT = args[1]
mh = bpy.data.objects["Human.rig"]
bpy.ops.import_scene.gltf(filepath="/home/claude/toshkent-simulator/assets/people/Regular_Male_FullBody.gltf")
q = [o for o in bpy.context.selected_objects if o.type == 'ARMATURE'][0]
for o in list(q.children_recursive):
    bpy.data.objects.remove(o)
NAME = {"head": "Head", "Root": "root"}
qn = lambda n: NAME.get(n, n)
# 1) MH qo'l/oyoqlarini Q yo'nalishlariga (T-poza) burish
bpy.context.view_layer.update()
def qdir(name):
    b = q.data.bones[name]
    return ((q.matrix_world @ b.tail_local) - (q.matrix_world @ b.head_local)).normalized()
# rotate pose bones top-down so world direction == Q direction
order = sorted(mh.pose.bones, key=lambda p: len(p.parent_recursive))
for pb in order:
    t = qn(pb.name)
    if t not in q.data.bones or t in ("root",):
        continue
    bpy.context.view_layer.update()
    m = mh.matrix_world @ pb.matrix
    cur = (m.to_3x3() @ mathutils.Vector((0, 1, 0))).normalized()
    want = qdir(t)
    if not any(t.startswith(k) for k in ("clavicle", "upperarm", "lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky", "thigh", "calf")):
        continue
    rot = cur.rotation_difference(want)
    newm = mathutils.Matrix.Translation(m.to_translation()) @ rot.to_matrix().to_4x4() @ m.to_3x3().to_4x4()
    pb.matrix = mh.matrix_world.inverted() @ newm
bpy.context.view_layer.update()
# Idle kliplarida bosh pastga qaraydi: bosh/bo'yinni dam holatda biroz yuqoriga qaratamiz
for bn, ang in (("neck_01", -4.0), ("head", -6.0)):
    pb = mh.pose.bones[bn]
    bpy.context.view_layer.update()
    m = mh.matrix_world @ pb.matrix
    r = mathutils.Matrix.Rotation(__import__("math").radians(ang), 4, 'X')
    newm = mathutils.Matrix.Translation(m.to_translation()) @ r @ mathutils.Matrix.Translation(-m.to_translation()) @ m
    pb.matrix = mh.matrix_world.inverted() @ newm
bpy.context.view_layer.update()
# 2) meshlarni shu pozada qotirish
meshes = [o for o in bpy.data.objects if o.type == 'MESH' and o.parent == mh]
HIDE = []
SKD = []
for o in meshes:
    bpy.context.view_layer.objects.active = o
    FSK = {}
    if o.data.shape_keys:
        kb = o.data.shape_keys.key_blocks
        for k in kb:
            if k.name.startswith("fs_"):
                FSK.setdefault(k.name.split("|")[0], []).append(k.name); k.value = 0.0
        if FSK:   # surgich shakllari: har biri uchun nusxa, o'sha shakl 1 da, modifikatorlar bilan qotiriladi
            for grp, names in FSK.items():
                d = o.copy(); d.data = o.data.copy(); bpy.context.collection.objects.link(d)
                for n in names: d.data.shape_keys.key_blocks[n].value = 1.0
                d.name = "SK_" + grp
                SKD.append(d)
        o.shape_key_add(name="mix", from_mix=True)
        for k in list(o.data.shape_keys.key_blocks)[:-1]:
            o.shape_key_remove(k)
        o.shape_key_remove(o.data.shape_keys.key_blocks[0])
    for md in list(o.modifiers):
        md.show_viewport = True
        if md.type == 'MASK' and md.name.startswith("Delete."):
            HIDE.append(md.vertex_group); o.modifiers.remove(md); continue
        if md.type == 'SUBSURF':
            if any(k in o.name for k in ("eyebrow", "eyelash", "short", "hair", "teeth", "tongue")):
                o.modifiers.remove(md); continue
            md.levels = 1
        if md.type == 'ARMATURE':
            bpy.ops.object.modifier_apply(modifier=md.name)
        elif md.type in ('MASK',):
            bpy.ops.object.modifier_apply(modifier=md.name)
        else:
            bpy.ops.object.modifier_apply(modifier=md.name)
for d in SKD:
    bpy.context.view_layer.objects.active = d
    d.shape_key_add(name="mix", from_mix=True)
    for k in list(d.data.shape_keys.key_blocks)[:-1]:
        d.shape_key_remove(k)
    d.shape_key_remove(d.data.shape_keys.key_blocks[0])
    for md in list(d.modifiers):
        md.show_viewport = True
        if md.type == 'MASK' and md.name.startswith("Delete."):
            d.modifiers.remove(md); continue
        if md.type == 'SUBSURF': md.levels = 1
        bpy.ops.object.modifier_apply(modifier=md.name)
if SKD:
    body0 = bpy.data.objects["Human"]
    bpy.ops.object.select_all(action='DESELECT')
    for d in SKD: d.select_set(True)
    body0.select_set(True); bpy.context.view_layer.objects.active = body0
    bpy.ops.object.join_shapes()
    for d in SKD:
        assert len(d.data.vertices) == len(body0.data.vertices), d.name
        body0.data.shape_keys.key_blocks[d.name].name = d.name[3:]
        bpy.data.objects.remove(d)
    print("SHAPES", len(body0.data.shape_keys.key_blocks))
# 3) MH bo'g'in joylari (world) T-pozada
J = {}
for pb in mh.pose.bones:
    m = mh.matrix_world @ pb.matrix
    J[qn(pb.name)] = (m.to_translation(), pb.length)
# 4) Q suyaklarini MH bo'g'inlariga ko'chirish, yo'nalish va roll o'zgarmaydi
bpy.context.view_layer.objects.active = q
bpy.ops.object.mode_set(mode='EDIT')
eb = q.data.edit_bones
inv = q.matrix_world.inverted()
old = {b.name: (b.head.copy(), b.tail.copy(), b.roll) for b in eb}
moved = {}
for b in sorted(eb, key=lambda b: len(b.parent_recursive)):
    h, t, r = old[b.name]
    d = (t - h)
    if b.name in J and b.name != "root":
        nh = inv @ J[b.name][0]
        L = d.length
    elif b.parent is not None and b.parent.name in moved:
        ph, pnh = old[b.parent.name][0], moved[b.parent.name]
        nh = pnh + (h - ph) * moved_scale.get(b.parent.name, 1.0)
        L = d.length * moved_scale.get(b.parent.name, 1.0)
    else:
        nh = h; L = d.length
    b.head = nh; b.tail = nh + d.normalized() * L; b.roll = r
    moved[b.name] = nh
    if 'moved_scale' not in globals():
        moved_scale = {}
    if b.parent is not None and b.name in J and b.parent.name in J:
        po = (old[b.name][0] - old[b.parent.name][0]).length
        moved_scale[b.parent.name] = ((nh - moved[b.parent.name]).length / po) if po > 1e-5 else 1.0
bpy.ops.object.mode_set(mode='OBJECT')
# 5) meshlarni Q ga bog'lash
for o in meshes:
    for vg in o.vertex_groups:
        if vg.name in NAME:
            vg.name = NAME[vg.name]
    o.parent = q
    o.matrix_parent_inverse = q.matrix_world.inverted()
    md = o.modifiers.new("Armature", 'ARMATURE'); md.object = q
bpy.data.objects.remove(mh)
# kiyim ostidagi teri: har kiyim bitta bit (R = 0-7, G = 8-15); shader o'sha kiyim kiyilganda tashlab yuboradi
import json, os
body = bpy.data.objects["Human"]
ca = body.data.color_attributes.new("hide", 'FLOAT_COLOR', 'POINT')
bits = [0] * len(body.data.vertices)
names = [g.split("Delete.")[-1] for g in HIDE]
for bi, g in enumerate(HIDE):
    vg = body.vertex_groups.get(g)
    if vg is None: continue
    for v in body.data.vertices:
        for ge in v.groups:
            if ge.group == vg.index and ge.weight > 0.5:
                bits[v.index] |= 1 << bi
for i, b in enumerate(bits):
    ca.data[i].color = ((b & 255) / 255.0, ((b >> 8) & 255) / 255.0, 0.0, 1.0)
body.data.color_attributes.active_color = ca
bpy.ops.wm.save_as_mainfile(filepath=OUT + ".blend")
os.makedirs(OUT, exist_ok=True)
for im in bpy.data.images:   # o'yin hajmi: teri 2048, qolgani 1024
    if im.size[0] > 1024 and "skinned" not in im.name and "lightskinned" not in im.name:
        im.scale(1024, 1024)
def export(objs, name):
    bpy.ops.object.select_all(action='DESELECT')
    q.select_set(True)
    for o in objs: o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=OUT + "/" + name + ".glb", export_format='GLB', export_animations=False, export_yup=True, use_selection=True, export_image_format='JPEG', export_jpeg_quality=88, export_vertex_color='ACTIVE' if body in objs else 'NONE')
core = [o for o in meshes if any(k in o.name for k in ("eyebrow", "eyelash", "high-poly", "low-poly", "teeth", "tongue")) or o == body]
export(core, "body")
parts = []
for o in meshes:
    if o in core: continue
    nm = o.name.split(".", 1)[-1]
    export([o], nm); parts.append(nm)
json.dump({"hide": names, "parts": parts}, open(OUT + "/parts.json", "w"), indent=1)
print("FIT done", [o.name for o in meshes], "pelvis", J["pelvis"][0])
