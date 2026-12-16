extends SceneTree
## Yer materiali tezkor sinovi (to'liq tur 10+ daqiqa, bu ~30 s): har variant 160x160 m tekislikda,
## tepadan (ortografik 120 m) va past burchakdan. godot --path . -s tools/osm/ground_test.gd -- out.png "dry,dirt,r,g,b;..."
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "/tmp/gt/ground.png"
	var sets := (args[1] if args.size() > 1 else "0.45,0.25,1,0.97,0.9").split(";")
	var C = load("res://scripts/osm_city.gd").new()
	var root := Node3D.new()
	get_root().add_child(root)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sun.shadow_enabled = OS.get_environment("GT_SHADOW") != "0"
	root.add_child(sun)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.7, 0.9)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.7)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	we.environment = env
	root.add_child(we)
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	root.add_child(mi)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.current = true
	var tiles: Array[Image] = []
	for s in sets:
		var v := s.split(",")
		var ex := {}
		if v.size() > 5:
			ex[v[5]] = 1.0
		mi.material_override = C._ground_mat(float(v[0]), float(v[1]), Color(float(v[2]), float(v[3]), float(v[4])), ex)
		for view in 3:
			if view == 0:
				cam.projection = Camera3D.PROJECTION_ORTHOGONAL
				cam.size = 120.0
				cam.position = Vector3(0, 60, 0)
				cam.rotation = Vector3(-PI / 2.0, 0, 0)
			elif view == 1:
				cam.projection = Camera3D.PROJECTION_PERSPECTIVE
				cam.position = Vector3(0, 1.7, 60)
				cam.rotation = Vector3(-0.12, 0, 0)
			else:
				# piyoda oyog'i ostiga qaraydi: shag'al/yoriq tafsiloti
				cam.position = Vector3(3, 1.7, 30)
				cam.rotation = Vector3(-0.75, 0, 0)
			for f in 6:
				await process_frame
			await RenderingServer.frame_post_draw
			var im := get_root().get_texture().get_image()
			im.resize(480, 480 if view == 0 else 270)
			tiles.append(im)
	var W := 480 * sets.size()
	var sheet := Image.create(W, 1020, false, Image.FORMAT_RGBA8)
	for i in tiles.size():
		sheet.blit_rect(tiles[i], Rect2i(Vector2i.ZERO, tiles[i].get_size()), Vector2i((i / 3) * 480, [0, 480, 750][i % 3]))
	sheet.save_png(out)
	print("GT DONE ", out)
	quit()
