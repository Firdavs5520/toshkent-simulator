import bpy
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath="/home/claude/toshkent-simulator/assets/people/Regular_Male_FullBody.gltf")
a = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
print("ARM", a.name, a.matrix_world.to_scale(), a.rotation_euler)
for b in a.data.bones:
    if b.name in ("pelvis","spine_01","Head","upperarm_l","lowerarm_l","hand_l","thigh_l","calf_l","foot_l","ball_l","clavicle_l","neck_01"):
        h = a.matrix_world @ b.head_local; t = a.matrix_world @ b.tail_local
        print(b.name, [round(x,3) for x in h], [round(x,3) for x in (t-h).normalized()], round((t-h).length,3), round(b.matrix_local.to_euler().z,3))
