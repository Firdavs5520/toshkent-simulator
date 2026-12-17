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
	DirAccess.make_dir_recursive_absolute("/tmp/lml")
	var hours := OS.get_environment("HOURS") if OS.get_environment("HOURS") != "" else "11"
	for key in OS.get_environment("LM").split(","):
		var root := (load("res://assets/bldkit/lm_%s.glb" % key) as PackedScene).instantiate() as Node3D
		add_child(root)
		lm.city = self
		var aabb := _apply_mats(lm, root, key)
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
			if OS.get_environment("LOOK") != "":
				_look(M, env, sun)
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


## LOOK=1: Toshkent ranglari taklifi (namuna uchun; egasi tasdiqlasa main._set_daylight ga o'tadi).
## Yoz osmoni oqishroq-changli (to'q ko'k emas), quyosh oqroq va kuchliroq, havo iliq. Bulutli kunda soya deyarli yo'q.
func _look(M, env: Environment, sun: DirectionalLight3D) -> void:
	var ov := 0.0
	if M.weather:
		ov = {"Yomg'ir": 0.92, "Momaqaldiroq": 0.97, "Qor": 0.95, "Tuman": 0.75}.get(M.weather.weather, 0.0)
	var se: String = M.weather.season_name() if M.weather else "Yoz"
	var day: float = 1.0 - M.golden
	if ov == 0.0 and se == "Yoz":
		M.sky_mat.sky_top_color = M.sky_mat.sky_top_color.lerp(Color(0.36, 0.52, 0.76), 0.45 * day)
		M.sky_mat.sky_horizon_color = M.sky_mat.sky_horizon_color.lerp(Color(0.86, 0.83, 0.74), 0.3 * day)
		M.sky_mat.ground_horizon_color = M.sky_mat.sky_horizon_color
		sun.light_energy *= 1.08
		sun.light_color = sun.light_color.lerp(Color(1.0, 0.95, 0.86), 0.5 * day)
		env.fog_density += 0.0004
		env.fog_light_color = env.fog_light_color.lerp(Color(0.88, 0.83, 0.72), 0.5)
	env.ambient_light_color = env.ambient_light_color.lerp(Color(0.7, 0.68, 0.62), 0.35)
	# bulut: quyosh diski yo'q -> soya juda yumshoq va xira, tarqoq yorug'lik ko'proq
	sun.shadow_opacity = lerpf(1.0, 0.22, ov)
	sun.light_specular = lerpf(0.5, 0.08, ov)   # bulutda gumbazda quyosh "chaqnashi" yo'q
	sun.light_angular_distance = lerpf(sun.light_angular_distance, 4.0, ov)
	env.ambient_light_energy *= lerpf(1.0, 1.6, ov)
	env.ambient_light_sky_contribution = lerpf(env.ambient_light_sky_contribution, 1.0, ov)
