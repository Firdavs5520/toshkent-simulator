import bpy, sys, math, os
from mathutils import Vector
from common import g2b


def setup(samples=24, res=(800, 450)):
    s = bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.device = 'CPU'
    s.cycles.samples = samples
    s.cycles.use_denoising = True
    s.render.resolution_x, s.render.resolution_y = res
    w = bpy.data.worlds.new("w")
    s.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes["Background"]
    sky = w.node_tree.nodes.new("ShaderNodeTexSky")
    try:
        sky.sky_type = 'HOSEK_WILKIE'
    except Exception:
        pass
    w.node_tree.links.new(sky.outputs[0], bg.inputs[0])
    bg.inputs[1].default_value = 0.6
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", 'SUN'))
    sun.data.energy = 3.5
    sun.rotation_euler = (math.radians(50), 0, math.radians(35))
    s.collection.objects.link(sun)
    bpy.ops.mesh.primitive_plane_add(size=40)
    g = bpy.context.active_object
    gm = bpy.data.materials.new("ground")
    gm.use_nodes = True
    gm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.25, 0.25, 0.26, 1)
    gm.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.8
    g.data.materials.append(gm)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    s.collection.objects.link(cam)
    s.camera = cam
    return cam


VIEWS = {
    "fl": ((3.6, 1.35, 4.6), (0, 0.65, 0.2), 40),
    "side": ((7.5, 0.9, 0.0), (0, 0.75, 0.0), 37),
    "rl": ((3.4, 1.5, -4.8), (0, 0.7, -0.3), 40),
    "front": ((0.0, 0.85, 7.0), (0, 0.7, 0), 30),
    "rear": ((0.0, 0.95, -7.0), (0, 0.75, 0), 30),
    "top": ((0.01, 9.0, 0.0), (0, 0, 0), 38),
    "fclose": ((1.6, 0.95, 3.6), (0.55, 0.7, 2.0), 40),
    "cabin": ((0.37, 1.18, -0.12), (0.30, 0.9, 1.0), 75),
    "interior_side": ((1.25, 1.25, 0.2), (-0.2, 0.75, 0.0), 70),
    "wheel": ((1.7, 0.4, 1.36), (0.75, 0.32, 1.36), 40),
}


def shoot(cam, names, outdir, prefix=""):
    for n in names:
        p, t, fov = VIEWS[n]
        cam.location = g2b(p)
        d = (g2b(t) - g2b(p))
        cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
        cam.data.angle = math.radians(fov)
        bpy.context.scene.render.filepath = os.path.join(outdir, prefix + n + ".png")
        bpy.ops.render.render(write_still=True)
