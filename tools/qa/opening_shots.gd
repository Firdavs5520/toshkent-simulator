extends Node
## "Vauv" kirish sahnasi (main._map_only_opening) kadrlari: osmondan Hazrati Imom maydoniga tushish.
## Run: godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility -- --osm --maponly --openingshots
## -> /tmp/opening/NN_<kadr>_<ulush>.png, oxirida erkin uchish holati tekshiriladi ("OPENING ok/FAIL").
## OPENING_SKIP=pre|mid: kirish boshida (0.3 s) yoki 1-kadr o'rtasida Esc bosiladi (o'tkazib yuborish sinovi).
## Bulutdagi sekin GPU da o'yin vaqti sekinlashadi, shuning uchun kadrlar soat bo'yicha emas, sahna ulushi bo'yicha olinadi.

var MARKS := [[0, 0.02], [0, 0.6], [1, 0.3], [1, 0.7], [2, 0.3], [2, 0.65], [2, 0.98]]

func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/opening/%s.png" % n)

func run(main) -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/opening")
	# haqiqiy Start kabi: menyu parvozi biroz o'ynaydi, kirish o'sha kamera, soat va FOV dan boshlanadi
	if not main.cinema.active:   # sinov rejimida bosh menyu parvozi o'zi boshlanmaydi
		main.state.hour = main.golden_evening_hour() - 0.25
		main.cinema.play_shots(main.cinema.menu_shots(), true)
	var m0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - m0 < 6000:
		await get_tree().process_frame
	await _shot("menu")
	var xf: Transform3D = main.cam.global_transform
	var fov: float = main.cam.fov
	var hr: float = main.state.hour
	main.start_game(3, true)
	main.state.hour = hr
	main.cam.global_transform = xf
	main.cam.fov = fov
	main._map_only_opening()
	var t0 := Time.get_ticks_msec()
	var mi := 0
	var skip := OS.get_environment("OPENING_SKIP")
	var worst := 0.0
	var last := Time.get_ticks_usec()
	if skip == "pre":
		await get_tree().create_timer(0.3).timeout
		_esc()
	if skip != "":
		MARKS.clear()
	while mi < MARKS.size() and Time.get_ticks_msec() - t0 < 900000:
		await get_tree().process_frame
		var c = main.cinema
		if not c.active or c._shots.is_empty():
			continue
		var k: float = float(c._t) / float(c._shots[c._i][4])
		if int(c._i) > int(MARKS[mi][0]) or (int(c._i) == int(MARKS[mi][0]) and k >= float(MARKS[mi][1])):
			await _shot("%02d_kadr%d_%02d" % [mi, int(MARKS[mi][0]) + 1, int(float(MARKS[mi][1]) * 100)])
			print("[opening] mark %d cam=%s real=%.0f s" % [mi, main.cam.global_position, (Time.get_ticks_msec() - t0) / 1000.0])
			mi += 1
	while main.opening_active and Time.get_ticks_msec() - t0 < 960000:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
		if skip == "mid" and main.cinema.active and main.cinema._i == 0 and main.cinema._t > 2.0:
			_esc()
			skip = "done"
	var w0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - w0 < 30000 and main.cinema.fade.color.a > 0.02:   # fade/letterbox tugasin (sekin GPU)
		await get_tree().process_frame
	for i in 3:
		await get_tree().process_frame
	await _shot("%02d_erkin" % MARKS.size())
	var ok: bool = not main.opening_active and main.mapcam.flying and not main.cinema.active
	var ws := Time.get_ticks_msec()
	while Time.get_ticks_msec() - ws < 3000:                # ovoz tizimi 0.5 s da bir yangilanadi
		await get_tree().process_frame
	if main.snd != null:
		print("[opening] sound district=%s want=%s" % [main.snd.district_kind, main.snd._amb_want])
	ok = ok and main.cinema.fade.color.a < 0.05
	print("OPENING %s skip=%s flying=%s cinema=%s fade=%.2f worst_frame=%.0f ms real=%.0f s cam=%s" % ["ok" if ok else "FAIL", OS.get_environment("OPENING_SKIP"),
		main.mapcam.flying, main.cinema.active, main.cinema.fade.color.a, worst, (Time.get_ticks_msec() - t0) / 1000.0, main.cam.global_position])
	get_tree().quit()


func _esc() -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_ESCAPE
	e.pressed = true
	Input.parse_input_event(e)
	print("[opening] Esc")
