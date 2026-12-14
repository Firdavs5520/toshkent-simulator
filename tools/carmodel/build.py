import sys, os, time
sys.path.insert(0, os.path.dirname(__file__))
import bpy, math
from mathutils import Matrix
bpy.ops.wm.read_factory_settings(use_empty=True)
import common, body, shell, details, wheels
from common import *

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
M = mats()
VAR = args[args.index("variant") + 1] if "variant" in args else ""
if VAR:
    import styles
    details.STY = styles.STYLES.get(VAR, {})
t0 = time.time()
root = wheels.empty("kobra", (0, 0, 0))
o = body.build_body(M)
shell.make_shell(o, M)
shell.cut_all(o, M)
details.grille_cuts({"body": o}, M)
print("cuts", time.time() - t0)
parts = shell.classify(o, M)
for k in list(parts):
    p = parts[k]
    if k[-1].isdigit() or k.startswith("sliver"):
        bpy.data.objects.remove(p, do_unlink=True)
        del parts[k]
details.trims(parts, M)
details.headliner(parts, M)
details.glass_finish(parts, M)
for p in parts.values():
    p.parent = root
lamps = details.lamps(parts, M, root)
grl = details.grille_inserts(parts, M, root)
details.rear_bits(parts, M, root)
print("lamps", time.time() - t0)
# doors on hinge empties
for k in list(parts):
    if k.startswith("door"):
        parts[k].name = k + "_panel"
doors = {}
for s, sd in ((1, "l"), (-1, "r")):
    for dk, hz in (("door_f", 0.93), ("door_r", -0.205)):
        e = wheels.empty(dk + sd, (0.86 * s, 0.62, hz), root)
        doors[dk + sd] = e
        for pk in (dk + sd, "glass_" + dk[-1] + sd) + (("glass_q" + sd,) if dk == "door_r" else ()):
            if pk in parts:
                p = parts[pk]
                if not pk.startswith("door"):
                    p.name = pk
                p.parent = e
                p.matrix_parent_inverse = e.matrix_world.inverted()
for k in ("hood", "trunk"):
    if k in parts:
        parts[k].name = k + "_panel"
details.mirrors_handles(parts, M, doors)
details.liners(M, root)
details.wipers_etc(M, root)
wh = wheels.wheels(M, root)
if "interior" in args or "export" in args:
    import interior
    interior.build(M, root)
# shading: sharp edges from angle on every mesh
for ob in bpy.context.scene.objects:
    if ob.type == 'MESH':
        try:
            ob.data.set_sharp_from_angle(angle=math.radians(38))
        except Exception as e:
            pass
if VAR:
    import variants
    V = variants.apply(VAR, root)
    print("VARIANT", VAR, variants.report(V))
tris = sum(sum(len(p.vertices) - 2 for p in ob.data.polygons) for ob in bpy.context.scene.objects if ob.type == 'MESH')
print("TOTAL tris", tris, "time", time.time() - t0)
os.makedirs("/tmp/cv", exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath="/tmp/cv/%s.blend" % (VAR or "kobra"))
if "export" in args:
    out = args[args.index("export") + 1]
    for ob in bpy.context.scene.objects:
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_yup=True, export_apply=True,
                              export_materials='EXPORT', export_extras=False)
    print("EXPORTED", out, os.path.getsize(out))
views = [a for a in args if a in __import__("preview").VIEWS]
if views:
    import preview
    cam = preview.setup(20, (800, 450))
    preview.shoot(cam, views, "/tmp/cv", (VAR or "kobra") + "_")
