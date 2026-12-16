extends SceneTree
## Kuzov shikasti testi: har mashinada zarba botiq qiladi (verteks siljiydi), old zarba oynani yoradi,
## ta'mir (bo'sh parts) asl meshni qaytaradi. --shot bilan /tmp/dmg_<car>.png surat.
const CF = preload("res://scripts/car_factory.gd")
const CD = preload("res://scripts/car_damage.gd")
var fails := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _sum(model: Node3D) -> float:
	var s := 0.0
	for mi in CD._meshes(model, false):
		var m: Mesh = mi.mesh
		for si in m.get_surface_count():
			for v in m.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
				s += v.z
	return s

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var shot := "--shot" in OS.get_cmdline_user_args()
	var root := Node3D.new()
	get_root().add_child(root)
	for i in [0, 1]:
		var spec: Dictionary = CF.SPECS[i]
		var model: Node3D = CF.build(spec, false, "", {})
		root.add_child(model)
		var g := CD._meshes(model, true)
		print("car ", spec.get("name", i), " body meshes=", CD._meshes(model, false).size(), " glass=", g.size())
		ok(g.size() > 0, "glass found car %d" % i)
		var pd := {}
		var z0 := _sum(model)
		ok(CD.add_hit(model, "front", 16.0, pd), "front hit recorded")
		CD.add_hit(model, "left", 10.0, pd)
		ok(pd.has("crack"), "strong front hit cracks glass")
		print("dents=", pd["dents"], " crack=", pd.get("crack"), " glass bb=", CD.body_aabb(model, true), " body bb=", CD.body_aabb(model, false))
		CD.apply(model, pd)
		var z1 := z0
		for k in 600:   # fon ishi sekin mashinada (CI) ko'proq kadr olishi mumkin
			await process_frame
			z1 = _sum(model)
			if z1 < z0 - 0.01:
				break
		ok(z1 < z0 - 0.01, "front dent pushes vertices back (%.3f -> %.3f)" % [z0, z1])
		ok(g.is_empty() or g[0].get_node_or_null("Crack") != null, "crack overlay added")
		if shot:
			await _shot(root, model, "/tmp/dmg_%d.png" % i)
		CD.apply(model, {})
		await process_frame
		ok(absf(_sum(model) - z0) < 0.0001, "repair restores mesh")
		model.queue_free()
		await process_frame
	print("RESULT fails=", fails)
	quit(1 if fails > 0 else 0)

func _shot(root: Node3D, model: Node3D, path: String) -> void:
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(1.7, 1.25, 3.3)
	cam.look_at(Vector3(0, 0.7, 1.2))
	cam.current = true
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	root.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.65, 0.75)
	env.environment.ambient_light_color = Color(0.8, 0.8, 0.85)
	env.environment.ambient_light_energy = 0.6
	root.add_child(env)
	for k in 10:
		await process_frame
	get_root().get_texture().get_image().save_png(path)
	cam.queue_free()
	sun.queue_free()
	env.queue_free()
