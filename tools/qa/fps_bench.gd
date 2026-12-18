extends Node
## FPS o'lchovi (12-18 ro'yxat 40): `ToshkentSimulator.exe -- --fpsbench --weather=Ochiq --season=Yoz`
## Har sozlamada kamera bir joyda turadi, 3 s kutadi, 8 s davomida o'rtacha FPS, eng sekin kadr (ms) va GPU ms
## o'lchanadi. Natija exe yonidagi fps_bench.txt ga, har sozlamaning kadri fpsb_<nom>.png ga yoziladi.

var main
var out_dir := ""

const HAZE = preload("res://scripts/heat_haze.gd")
const KOCHA := [Vector3(3730, 2, 1760), Vector3(3796, 6, 1702)]
const UZOQ := [Vector3(3950, 25, 1600), Vector3(3796, 4, 1702)]

func run(m) -> void:
	main = m
	out_dir = OS.get_executable_path().get_base_dir()
	if OS.has_feature("editor") or not DirAccess.dir_exists_absolute(out_dir):
		out_dir = OS.get_user_data_dir()
	main.start_game(3, true)
	main.state.tut = 5
	main._pg_step = 6     # FPS himoyasi o'lchovni buzmasin
	main.free_cam = true
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	var vd := float(main.settings.data.get("view_distance", 700.0))
	var lines: Array[String] = ["FPS bench v%s  GPU=%s  %dx%d" % [ProjectSettings.get_setting("application/config/version"),
		RenderingServer.get_video_adapter_name(), get_viewport().get_visible_rect().size.x, get_viewport().get_visible_rect().size.y]]
	lines.append("nom | o'rtacha FPS | eng sekin kadr ms | 1% past FPS | GPU ms")
	# [nom, sifat, soat, kamera, haze, chiroqlar]
	var cfgs := [
		["q1_kun_kocha", 1, 14.0, KOCHA, true, true],
		["q2_kun_kocha", 2, 14.0, KOCHA, true, true],
		["q1_kun_uzoq", 1, 14.0, UZOQ, true, true],
		["q2_kun_uzoq", 2, 14.0, UZOQ, true, true],
		["q1_kun_kocha_hazeoff", 1, 14.0, KOCHA, false, true],
		["q1_tun_kocha", 1, 20.5, KOCHA, true, true],
		["q1_tun_kocha_chiroqoff", 1, 20.5, KOCHA, true, false],
		["q2_tun_kocha", 2, 20.5, KOCHA, true, true],
		["q3_kun_kocha", 3, 14.0, KOCHA, true, true],
	]
	for c in cfgs:
		main.apply_quality(int(c[1]), vd)
		main.gfx_q = int(c[1])
		main.state.hour = float(c[2])
		main._update_env(true)
		var cam: Camera3D = main.cam
		cam.global_position = c[3][0]
		cam.look_at(c[3][1], Vector3.UP)
		main.city.set_focus(Vector3(c[3][0].x, 0, c[3][0].z))
		var guard := 0
		while (not main.city._queue.is_empty() or not main.city._pending.is_empty()) and guard < 3000:
			await get_tree().process_frame
			guard += 1
		for ch in cam.get_children():
			if ch.get_script() == HAZE:
				ch.set_process(bool(c[4]))
				if not c[4]:
					ch.visible = false
		if not c[5]:
			main.max_lights = 0
			main.city.update_lamps(cam.global_position, 0)
		await get_tree().create_timer(3.0).timeout
		var r := await _measure(8.0, cam, c[3])
		lines.append("%s | %.1f | %.1f | %.1f | %.2f" % [c[0], r[0], r[1], r[2], r[3]])
		print("FPSBENCH ", lines[-1])
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(out_dir.path_join("fpsb_%s.png" % c[0]))
		for ch in cam.get_children():
			if ch.get_script() == HAZE:
				ch.set_process(true)
	var f := FileAccess.open(out_dir.path_join("fps_bench.txt"), FileAccess.WRITE)
	if f:
		f.store_string("\n".join(lines) + "\n")
		f.close()
	print("FPSBENCH DONE ", out_dir)
	get_tree().quit()

## [o'rtacha FPS, eng sekin kadr ms, eng sekin 1% kadrlar FPS, o'rtacha GPU ms]; kamera joyida (o'yin soati yursa ham)
func _measure(secs: float, cam: Camera3D, v: Array) -> Array:
	var dts: Array[float] = []
	var gpu := 0.0
	var t := 0.0
	var vp := get_viewport().get_viewport_rid()
	while t < secs:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		cam.global_position = v[0]
		cam.look_at(v[1], Vector3.UP)
		dts.append(dt)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		t += dt
	dts.sort()
	var n := dts.size()
	var k := maxi(1, n / 100)
	var worst := 0.0
	for i in k:
		worst += dts[n - 1 - i]
	return [float(n) / t, dts[n - 1] * 1000.0, float(k) / worst, gpu / n]
