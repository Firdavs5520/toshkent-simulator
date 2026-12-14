extends Node3D
## Mashhur bino modelini yolg'iz ko'rish (o'yindagi materiallar bilan): shahar yuklanmaydi, xotira kam.
## Run: LM=chorsu,amir_temur godot --path . res://tools/bldkit/lm_preview.tscn  -> /tmp/kit/lmp_<id>_<view>.png

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.22, 0.42, 0.72); sm.sky_horizon_color = Color(0.68, 0.76, 0.84)
	sky.sky_material = sm; e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.ssao_enabled = true
	env.environment = e; add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-38, 35, 0); sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 250.0
	add_child(sun)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(600, 600); g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.62, 0.58, 0.5); gm.roughness = 0.95; g.material_override = gm
	add_child(g)
	var kit_mat := ShaderMaterial.new()
	kit_mat.shader = load("res://scripts/shaders/bldkit_lm.gdshader")
	kit_mat.set_shader_parameter("albedo_tex", load("res://assets/bldkit/atlas_albedo.png"))
	kit_mat.set_shader_parameter("normal_tex", load("res://assets/bldkit/atlas_normal.png"))
	kit_mat.set_shader_parameter("orm_tex", load("res://assets/bldkit/atlas_orm.png"))
	kit_mat.set_shader_parameter("bounce", 0.09)
	var kit_glass := ShaderMaterial.new()
	kit_glass.shader = load("res://scripts/shaders/bldkit_glass.gdshader")
	var cam := Camera3D.new(); cam.fov = 60.0; add_child(cam)
	DirAccess.make_dir_recursive_absolute("/tmp/kit")
	for key in OS.get_environment("LM").split(","):
		var root: Node3D
		if key.begins_with("mh:"):
			root = _kit_module(key.substr(3))
		else:
			root = (load("res://assets/bldkit/lm_%s.glb" % key) as PackedScene).instantiate() as Node3D
		add_child(root)
		var aabb := AABB()
		var first := true
		for mmi in root.find_children("*", "MultiMeshInstance3D", true, false):
			aabb = (mmi as MultiMeshInstance3D).multimesh.mesh.get_aabb()
			first = false
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			for si in m.mesh.get_surface_count():
				var smt := m.mesh.surface_get_material(si)
				var nm := smt.resource_name if smt else ""
				m.set_surface_override_material(si, kit_glass if (nm.begins_with("glass") or (nm == "" and si == 1)) else kit_mat)
			aabb = m.get_aabb() if first else aabb.merge(m.get_aabb())
			first = false
		var R := maxf(aabb.size.x, aabb.size.z)
		var H := aabb.size.y
		var c := aabb.get_center()
		var views := {
			"front": [Vector3(0, 1.7, aabb.end.z + R * 0.9 + 6.0), Vector3(0, H * 0.45, 0)],
			"quarter": [Vector3(R * 0.75 + 4.0, H * 0.35 + 2.0, aabb.end.z + R * 0.75 + 4.0), Vector3(0, H * 0.4, 0)],
			"close": [Vector3(R * 0.18, 1.7, aabb.end.z + maxf(4.0, R * 0.35)), Vector3(0, H * 0.55, aabb.end.z * 0.5)],
			"air": [Vector3(-R * 0.8, H + R * 0.9, aabb.end.z + R * 0.9), Vector3(0, H * 0.3, 0)],
			"back": [Vector3(-R * 0.5, 2.0, aabb.position.z - R * 0.9 - 6.0), Vector3(0, H * 0.45, 0)],
		}
		for v in views:
			cam.look_at_from_position(views[v][0] + Vector3(c.x, 0, 0), views[v][1] + Vector3(c.x, 0, 0))
			for f in 10:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png("/tmp/kit/lmp_%s_%s.png" % [key.replace(":", "_"), v])
			print("[lmp] ", key, " ", v)
		root.queue_free()
		await get_tree().process_frame
	get_tree().quit()


## Mahalla to'plami moduli (mh.glb dagi nomi bo'yicha) o'yindagidek: MultiMesh, devor rangi INSTANCE_CUSTOM da.
func _kit_module(name: String) -> Node3D:
	var kit = load("res://scripts/bld_kit.gd").new()
	kit.load_kits()
	var root := Node3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = kit.meshes[name if name.contains("/") else "mh/" + name]
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D.IDENTITY)
	mm.set_instance_custom_data(0, Color(0.96, 0.9, 0.78, 0.4))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	if OS.get_environment("NOSH") != "":
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)
	return root
