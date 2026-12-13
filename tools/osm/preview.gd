extends Node3D
## Haqiqiy xarita shahrini alohida ko'rish va skrinshot olish (sinov uchun).
## godot --path . res://tools/osm/preview.tscn -- --out=/tmp/osm
const OsmCity = preload("res://scripts/osm_city.gd")

var city
var cam: Camera3D
var shots := []
var out_dir := "/tmp/osm"

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.32, 0.5, 0.78)
	sm.sky_horizon_color = Color(0.62, 0.7, 0.78)
	sm.ground_horizon_color = Color(0.75, 0.8, 0.85)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_white = 6.0
	env.ambient_light_sky_contribution = 0.85
	env.fog_enabled = true
	env.fog_density = 0.0006
	env.fog_aerial_perspective = 0.55
	env.fog_light_color = Color(0.78, 0.82, 0.86)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 35, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 300.0
	add_child(sun)
	cam = Camera3D.new()
	cam.far = 5000.0
	cam.fov = 62.0
	add_child(cam)
	var t0 := Time.get_ticks_msec()
	city = OsmCity.new()
	add_child(city)
	city.build()
	print("[preview] build ms ", Time.get_ticks_msec() - t0)
	var s: Vector2 = city.spawn
	# [nomi, kamera joyi, qarash nuqtasi]
	shots = [
		["chilonzor_street", Vector3(s.x + 6, 2.2, s.y + 6), Vector3(s.x - 60, 1.5, s.y - 40)],
		["chilonzor_yard", Vector3(s.x + 60, 14, s.y + 90), Vector3(s.x - 40, 0, s.y - 60)],
		["chilonzor_air", Vector3(s.x + 160, 120, s.y + 160), Vector3(s.x, 0, s.y)],
		["center_air", Vector3(260, 260, -320), Vector3(0, 0, 0)],
		["amir_temur", Vector3(0, 2.5, -120), Vector3(0, 7, 0)],
		["mahalla_fill", Vector3(10250 + 90, 50, -3750 + 90), Vector3(10250, 0, -3750)],
		["gen_close", Vector3(-460 + 25, 12, 4135 + 25), Vector3(-460, 0, 4135)],
		["roundabout", Vector3(1307 + 70, 45, -1032 + 70), Vector3(1307, 0, -1032)],
	]
	var only := OS.get_cmdline_user_args()
	if not only.is_empty():
		shots = shots.filter(func(x): return x[0] in only)
	_run()

func _run() -> void:
	for sh in shots:
		cam.position = sh[1]
		cam.look_at(sh[2])
		city.set_focus(Vector3(sh[1].x, 0, sh[1].z))
		var tw := Time.get_ticks_msec()
		var worst := 0
		var last := Time.get_ticks_usec()
		for i in 40:
			await get_tree().process_frame
		while not city._queue.is_empty() or not city._pending.is_empty():
			await get_tree().process_frame
			var now := Time.get_ticks_usec()
			worst = maxi(worst, now - last)
			last = now
		for i in 5:
			await get_tree().process_frame
		print("[preview] stream ms ", Time.get_ticks_msec() - tw, " main-thread max per tile us ", city.stats.get("main_tile_us_max", 0))
		var img := get_viewport().get_texture().get_image()
		img.save_png(out_dir + "/" + sh[0] + ".png")
		print("[preview] saved ", sh[0], " tiles=", city.tiles.size(), " draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " objs=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), " prims=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
