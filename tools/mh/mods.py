import bpy
bpy.ops.wm.open_mainfile(filepath="/home/claude/mh/out/hero.blend")
for o in bpy.data.objects:
    if o.type=='MESH': print(o.name, [(m.name, m.type, m.show_viewport, getattr(m,'levels',None)) for m in o.modifiers])
