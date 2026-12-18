extends Node3D
## Mashhur binolar yorug'ligi va soyasi: o'yindagi AYNAN shu muhit (main.gd _env + _set_daylight + "yuqori" sifat),
## o'yindagi materiallar, shahar yuklanmaydi (bulutda xotira kam).
## Run: LM=juma,hazrati_imom HOURS=10,16 Q=2 godot --path . --rendering-driver vulkan res://tools/qa/lm_light.tscn
## -> /tmp/lml/<key>_<hour>_<view>.png  (ko'rinishlar: lit = quyosh tomoni, shade = soya tomoni, eye, close, air)

const Weather := preload("res://scripts/weather.gd")


func _ready() -> void:
	var M = load("res://scripts/main.gd").new()
	M._env()
	var env: Environment = M.env
	var sun: DirectionalLight3D = M.sun
	for ch in M.get_children():
		M.remove_child(ch)
		add_child(ch)
	var q := int(OS.get_environment("Q")) if OS.get_environment("Q") != "" else 2
	_quality(env, sun, q)
	# tajriba: NB=normal bias, SB=bias, AE=ambient ko'paytiruvchi
	if OS.get_environment("NB") != "": sun.shadow_normal_bias = float(OS.get_environment("NB"))
	if OS.get_environment("SB") != "": sun.shadow_bias = float(OS.get_environment("SB"))
	var w = Weather.new()
	var sea := OS.get_environment("SEASON")     # SEASON=Qish : fasl (quyosh balandligi va rangi o'yindagidek)
	var wth := OS.get_environment("WEATHER")   # WEATHER=Yomg'ir : bulutli/yomg'irli kun (o'yindagi _set_daylight)
	if sea != "" or wth != "":
		M.state = load("res://scripts/game_state.gd").new()
		M.state.day = 1 + 10 * maxi(0, Weather.SEASONS.find(sea if sea != "" else "Yoz"))
		w.main = M
		M.weather = w
		if wth != "":
			w.weather = wth
	var lm = load("res://scripts/osm_landmarks.gd").new()
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(900, 900)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.6, 0.54, 0.44)     # Toshkent changli tuproq/plitka (o'yindagi yer o'rtacha rangi)
	gm.roughness = 0.95
	g.material_override = gm
	add_child(g)
	var cam := Camera3D.new()
	cam.fov = 60.0
	cam.far = 3000.0
	add_child(cam)
	if OS.get_environment("SHAFT") == "1":     # SHAFT=1 : quyosh nurlari (scripts/sun_shafts.gd), o'yindagidek
		if M.weather == null:
			w.main = M
			M.weather = w
		M.gfx_q = q
		cam.add_child(load("res://scripts/sun_shafts.gd").new(M))
	DirAccess.make_dir_recursive_absolute("/tmp/lml")
	var hours := OS.get_environment("HOURS") if OS.get_environment("HOURS") != "" else "11"
	for key in OS.get_environment("LM").split(","):
		var root: Node3D = _kit_root() if key == "kit" else (load("res://assets/bldkit/lm_%s.glb" % key) as PackedScene).instantiate() as Node3D
		add_child(root)
		lm.city = self
		var aabb := AABB(Vector3(-60, 0, -10), Vector3(150, 36, 64)) if key == "kit" else _apply_mats(lm, root, key)
		var R := maxf(aabb.size.x, aabb.size.z)
		var H := aabb.size.y
		var c := aabb.get_center()
		for hs in hours.split(","):
			var hr := float(hs)
			M.dawn = hr < 12.0
			var elev := sin((hr - 6.0) / 12.0 * PI)
			M.golden = clampf(1.0 - absf(elev - 0.12) / 0.22, 0.0, 1.0)
			M._set_daylight(0.0)
			if OS.get_environment("AE") != "": env.ambient_light_energy *= float(OS.get_environment("AE"))
			sun.rotation_degrees = Vector3(w.sun_angle(hr), w.sun_yaw(hr), 0)
			lm.set_night(0.0)
			# quyosh qayerdan keladi (yerda): kamera quyosh tomonida = yoritilgan fasad, qarshisida = soya
			var to_sun := sun.global_transform.basis.z
			var sd := Vector3(to_sun.x, 0, to_sun.z).normalized()
			var ctr := Vector3(c.x, 0, c.z)
			var dist := R * 0.9 + 25.0
			var views := {
				"lit": [ctr + sd.rotated(Vector3.UP, 0.5) * dist + Vector3(0, 1.7, 0), ctr + Vector3(0, H * 0.4, 0)],
				"litnear": [ctr + sd.rotated(Vector3.UP, 0.35) * (R * 0.45 + 14.0) + Vector3(0, 1.7, 0), ctr + Vector3(0, H * 0.45, 0)],
				"far": [ctr + sd.rotated(Vector3.UP, 0.9) * (R * 1.5 + 90.0) + Vector3(0, 6.0, 0), ctr + Vector3(0, H * 0.3, 0)],
				"shade": [ctr - sd.rotated(Vector3.UP, 0.5) * dist + Vector3(0, 1.7, 0), ctr + Vector3(0, H * 0.4, 0)],
				"eye": [ctr + Vector3(0, 1.7, aabb.end.z + R * 0.6 + 8.0), ctr + Vector3(0, H * 0.45, 0)],
				"close": [ctr + Vector3(R * 0.15, 1.7, aabb.end.z + maxf(6.0, R * 0.3)), ctr + Vector3(0, H * 0.5, aabb.end.z * 0.6)],
				"air": [ctr + sd.rotated(Vector3.UP, 2.2) * (R * 1.1 + 20.0) + Vector3(0, H + R * 0.6, 0), ctr + Vector3(0, H * 0.3, 0)],
			}
			if OS.get_environment("GRAZE") != "":     # GRAZE=1 : old fasad quyoshga 35 gradus qiya (soyalar eng yaxshi o'qiladi)
				var ya := atan2(sd.x, sd.z) + deg_to_rad(55.0)
				root.rotation.y = ya
				ctr = Vector3.ZERO
				var fz := Vector3(sin(ya), 0, cos(ya))      # old fasad normali
				var fx := Vector3(cos(ya), 0, -sin(ya))
				var zf := aabb.end.z
				var sx := 1.0 if fx.dot(sd) > 0.0 else -1.0
				views = {
					"graze": [fz * (zf + R * 0.55) + fx * sx * R * 0.45 + Vector3(0, 1.7, 0), fz * zf * 0.5 + Vector3(0, H * 0.35, 0)],
					"graze_near": [fz * (zf + 9.0) + fx * sx * R * 0.3 + Vector3(0, 1.7, 0), fz * zf - fx * sx * R * 0.1 + Vector3(0, H * 0.3, 0)],
					"graze_air": [fz * (zf + R * 0.7) + fx * sx * R * 0.5 + Vector3(0, H * 0.9, 0), Vector3(0, H * 0.2, 0)],
				}
			if OS.get_environment("RING") != "":     # RING=30 : 8 ta kadr bino atrofida, shu masofada, ko'z balandligida
				views = {}
				for i in 8:
					var dv := Vector3(0, 0, 1).rotated(Vector3.UP, TAU * i / 8.0)
					views["ring%d" % i] = [ctr + dv * (R * 0.5 + float(OS.get_environment("RING"))) + Vector3(0, 1.7, 0), ctr + Vector3(0, H * 0.25, 0)]
			if key == "kit":     # LM=kit : oddiy uylar (panel p5/p9/m9, g'isht b4, mahalla hovlilari), quyosh tomondan va soyadan
				var sk := sd.rotated(Vector3.UP, 0.6)
				views = {
					"p9": [Vector3(0, 0, 6) + sk * 26.0 + Vector3(0, 1.7, 0), Vector3(0, 12, 0)],
					"m9": [Vector3(-45, 0, 8) + sk * 30.0 + Vector3(0, 1.7, 0), Vector3(-45, 14, 0)],
					"b4p5": [Vector3(60, 0, 6) + sk * 34.0 + Vector3(0, 1.7, 0), Vector3(60, 6, 0)],
					"mh": [Vector3(10, 0, 40) + sk * 18.0 + Vector3(0, 1.7, 0), Vector3(10, 2.5, 40)],
					"shade": [Vector3(0, 0, 6) - sk * 28.0 + Vector3(0, 1.7, 0), Vector3(0, 12, 0)],
				}
			for v in views:
				cam.look_at_from_position(views[v][0], views[v][1])
				for f in 12:
					await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png("/tmp/lml/%s_%s_%s.png" % [key, hs, v])
				print("[lml] ", key, " ", hs, " ", v)
		root.queue_free()
		await get_tree().process_frame
	get_tree().quit()


## Materiallar o'yindagidek (osm_landmarks._place_kit bilan bir xil).
func _apply_mats(lm, root: Node3D, key: String) -> AABB:
	if lm.kit_mat == null:
		lm._place_kit_mats()
	var aabb := AABB()
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		lm.apply_kit_mats(m, key)
		if m.name.begins_with("plaza"):
			continue
		aabb = m.get_aabb() if first else aabb.merge(m.get_aabb())
		first = false
	return aabb


## main.apply_quality bilan bir xil (settings/car siz).
func _quality(env: Environment, sun: DirectionalLight3D, q: int) -> void:
	env.ssao_enabled = q >= 1
	env.ssr_enabled = q >= 3
	env.ssil_enabled = q >= 2
	env.volumetric_fog_enabled = q >= 3
	env.sdfgi_enabled = q >= 3
	env.glow_enabled = q >= 1
	sun.shadow_enabled = q >= 1
	var mn = load("res://scripts/main.gd")
	if mn.has_method("shadow_preset"):
		mn.shadow_preset(sun, q)
	else:
		sun.directional_shadow_max_distance = [90.0, 140.0, 200.0, 300.0][q]
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q <= 1 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.light_angular_distance = [0.0, 0.3, 0.5, 0.6][q]
	RenderingServer.directional_shadow_atlas_set_size([2048, 2048, 4096, 8192][q], true)
	RenderingServer.environment_set_ssao_quality([RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, RenderingServer.ENV_SSAO_QUALITY_LOW,
		RenderingServer.ENV_SSAO_QUALITY_MEDIUM, RenderingServer.ENV_SSAO_QUALITY_HIGH][q], true, 0.5, 2, 50, 300)
	RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_LOW if q <= 2 else RenderingServer.ENV_SSIL_QUALITY_MEDIUM, true, 0.5, 4, 50, 300)
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][q])



## LM=kit: o'yindagi bld_kit bilan bir nechta oddiy uy (yo'lga 10 m, sahna markazi atrofida).
func _kit_root() -> Node3D:
	var kit = load("res://scripts/bld_kit.gd").new()
	kit.load_kits()
	var b = kit.new_batch()
	var rd := func(_p: Vector2, _o: Vector2) -> float: return 10.0
	var rect := func(cx: float, cz: float, L: float, W: float) -> PackedVector2Array:
		return PackedVector2Array([Vector2(cx - L / 2, cz - W / 2), Vector2(cx + L / 2, cz - W / 2), Vector2(cx + L / 2, cz + W / 2), Vector2(cx - L / 2, cz + W / 2)])
	for e in [["p9", 0.0, 9, Color(0.86, 0.84, 0.8), 30.0], ["m9", -45.0, 12, Color(0.9, 0.86, 0.78), 22.0], ["p5", 45.0, 5, Color(0.82, 0.8, 0.76), 30.0], ["b4", 80.0, 4, Color(0.72, 0.5, 0.38), 20.0]]:
		if not kit.dims.has(e[0]):
			continue
		var poly: PackedVector2Array = rect.call(e[1], 0.0, e[4], 12.0)
		b.begin(poly)
		var hh: Vector2 = kit.add_panel(b, e[0], poly, e[2], 1234 + int(e[1]), e[3], rd)
		kit.add_roof(b, e[0], [e[1], 0.0, 0.0, e[4], 12.0], hh.y, 77)
		b.end()
	for i in 4:
		kit.put_house(b, [-5.0 + 12.0 * i, 40.0, 0.0, 10.0, 8.0], Vector2(0, 1), i == 2, 500 + i * 17)
	var n := Node3D.new()
	kit.emit(b, n, 2000.0)
	return n
