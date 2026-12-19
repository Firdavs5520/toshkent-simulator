import bpy, sys, mathutils
bpy.ops.wm.open_mainfile(filepath=sys.argv[sys.argv.index("--")+1])
out = sys.argv[sys.argv.index("--")+2]
sc = bpy.context.scene
sc.render.engine = 'CYCLES'; sc.cycles.samples = 24; sc.cycles.device = 'CPU'
sc.render.resolution_x, sc.render.resolution_y = 640, 800
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.55, 0.5, 0.45, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.6
def light(loc, e, s=2.0):
    l = bpy.data.lights.new("l", 'AREA'); l.energy = e; l.size = s
    o = bpy.data.objects.new("l", l); sc.collection.objects.link(o); o.location = loc
    o.rotation_euler = (mathutils.Vector((0, 0, 1.4)) - mathutils.Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
light((1.5, -2.0, 2.2), 300); light((-2.0, -1.0, 1.6), 90); light((0.0, 2.0, 2.0), 150)
cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); sc.collection.objects.link(cam); sc.camera = cam
for name, loc, tgt, lens in [("yuz", (0.25, -0.75, 1.68), (0, 0, 1.63), 70), ("toliq", (0.8, -3.6, 1.1), (0, 0, 0.92), 50)]:
    cam.location = loc; cam.data.lens = lens
    cam.rotation_euler = (mathutils.Vector(tgt) - mathutils.Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = out + "_" + name + ".png"; bpy.ops.render.render(write_still=True)
