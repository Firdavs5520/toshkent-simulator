extends SceneTree
## Avtobus modelini 5 burchakdan suratga oladi: godot --path . -s tools/busmodel/preview.gd -- /tmp/bus
func _init() -> void:
	var out := "/tmp/bus"
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	DirAccess.make_dir_recursive_absolute(out)
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.65, 0.78)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.62, 0.66)
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 35, 0)
	sun.shadow_enabled = true
	w.add_child(sun)
	var gr := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	gr.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.35, 0.35, 0.36)
	gr.material_override = gm
	w.add_child(gr)
	var bus: Node3D = (load("res://assets/vehicles/avtobus.glb") as PackedScene).instantiate()
	w.add_child(bus)
	var opened := a.has("open")
	if opened:
		for i in 3:
			for s in ["a", "b"]:
				var d := bus.find_child("door%d%s" % [i + 1, s], true, false) as Node3D
				if d:
					d.position += Vector3(-0.12, 0, (0.55 if s == "a" else -0.55))
	var cam := Camera3D.new()
	cam.fov = 55
	w.add_child(cam)
	var views := {"old_ong": [Vector3(-9, 2.4, 11), Vector3(0, 1.4, 1)], "ong_yon": [Vector3(-13, 2.0, 0), Vector3(0, 1.4, 0)],
		"chap_orqa": [Vector3(8, 3, -11), Vector3(0, 1.4, -1)], "ichi": [Vector3(-0.2, 1.65, -4.8), Vector3(0, 1.3, 3)],
		"ichi_old": [Vector3(0.3, 1.7, 1.5), Vector3(0.4, 1.2, 6)], "eshik": [Vector3(-4.5, 1.6, 2.5), Vector3(-1.2, 1.3, 0.55)]}
	for k in views:
		cam.look_at_from_position(views[k][0], views[k][1])
		for i in 4:
			await process_frame
		root.get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, k])
	print("BUS PREVIEW DONE")
	quit()
