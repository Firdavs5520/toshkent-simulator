"""Quick Cycles preview of a landmark glb (vertex colours + atlas region tint), 3 views side by side.

    bv/bin/python tools/bldkit/lm_preview.py -- assets/bldkit/lm_kokaldosh.glb /tmp/prev.png
"""
import math
import sys

import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:]
src, out = argv[0], argv[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
objs = [o for o in bpy.context.scene.objects if o.type == 'MESH']
mn = Vector((1e9, 1e9, 1e9)); mx = Vector((-1e9, -1e9, -1e9))
for o in objs:
    for c in o.bound_box:
        w = o.matrix_world @ Vector(c)
        mn = Vector(map(min, mn, w)); mx = Vector(map(max, mx, w))
ctr = (mn + mx) / 2
size = (mx - mn).length
mat = bpy.data.materials.new("vc")
mat.use_nodes = True
nt = mat.node_tree
bs = nt.nodes["Principled BSDF"]
at = nt.nodes.new("ShaderNodeVertexColor")
at.layer_name = ""
nt.links.new(at.outputs["Color"], bs.inputs["Base Color"])
bs.inputs["Roughness"].default_value = 0.6
for o in objs:
    for i in range(len(o.data.materials)):
        o.data.materials[i] = mat
sc = bpy.context.scene
sc.render.engine = 'CYCLES'
sc.cycles.samples = 12
sc.cycles.device = 'CPU'
sc.render.resolution_x, sc.render.resolution_y = 800, 600
w = bpy.data.worlds.new("w"); sc.world = w
w.use_nodes = True
w.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.7, 0.9, 1)
w.node_tree.nodes["Background"].inputs["Strength"].default_value = 1.0
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", 'SUN'))
sun.data.energy = 5.0
sun.rotation_euler = (math.radians(50), 0, math.radians(35))
sc.collection.objects.link(sun)
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam)
sc.camera = cam
cam.data.lens = 35
from PIL import Image
tiles = []
# glTF +Z (front) -> Blender -Y
for i, (az, el, dist) in enumerate([(-90, 8, 1.0), (-45, 25, 1.1), (110, 35, 1.2)]):
    a, e = math.radians(az), math.radians(el)
    d = size * dist
    cam.location = ctr + Vector((d * math.cos(e) * math.cos(a), d * math.cos(e) * math.sin(a), d * math.sin(e) + size * 0.05))
    dirv = ctr + Vector((0, 0, size * 0.08)) - cam.location
    cam.rotation_euler = dirv.to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = "/tmp/_lmprev_%d.png" % i
    bpy.ops.render.render(write_still=True)
    tiles.append(Image.open(sc.render.filepath))
im = Image.new("RGB", (2400, 600))
for i, t in enumerate(tiles):
    im.paste(t.convert("RGB"), (i * 800, 0))
im.save(out)
