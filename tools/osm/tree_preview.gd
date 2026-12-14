extends Node3D
## Preview of procedural trees (scripts/tree_kit.gd): one row per species, 3 variants, near + far LOD.
## Run: godot --path . res://tools/osm/tree_preview.tscn  (shots to /tmp/treetest)
const TK = preload("res://scripts/tree_kit.gd")

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new(); sky.sky_material = ProceduralSkyMaterial.new(); e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = e; add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 30, 0); sun.shadow_enabled = true
	add_child(sun)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(200, 200); g.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.42, 0.45, 0.28); g.material_override = gm; add_child(g)
	var tris := 0
	for si in TK.SPECIES.size():
		for v in TK.VARIANTS:
			for lod in 3:
				var t0 := Time.get_ticks_msec()
				var m: ArrayMesh = TK.mesh(TK.SPECIES[si], v, lod)
				var n := 0
				for s in m.get_surface_count():
					var a := m.surface_get_arrays(s)
					n += (a[Mesh.ARRAY_INDEX].size() if a[Mesh.ARRAY_INDEX] else a[Mesh.ARRAY_VERTEX].size()) / 3
				print("TREE ", TK.SPECIES[si], " v", v, " lod", lod, " tris=", n, " ms=", Time.get_ticks_msec() - t0)
				if lod == 0: tris += n
				var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_custom_data = true; mm.mesh = m; mm.instance_count = 1
				mm.set_instance_transform(0, Transform3D(Basis(), Vector3(v * 12.0 + lod * 40.0, 0, si * 14.0)))
				mm.set_instance_custom_data(0, Color(1.0 if v == 0 else 0.0, (v - 1) * 0.6, 1.0, 1.0))
				var mi := MultiMeshInstance3D.new(); mi.multimesh = mm
				add_child(mi)
	print("TREE total near tris ", tris)
	var cam := Camera3D.new(); add_child(cam)
	DirAccess.make_dir_recursive_absolute("/tmp/treetest")
	var views := [[Vector3(12, 6, -22), Vector3(12, 6, 30)], [Vector3(12, 3, -8), Vector3(12, 5, 0)], [Vector3(-14, 10, 35), Vector3(40, 4, 35)]]
	for i in views.size():
		cam.look_at_from_position(views[i][0], views[i][1])
		for f in 8: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("/tmp/treetest/v%d.png" % i)
	get_tree().quit()
