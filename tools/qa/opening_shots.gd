extends Node
## "Vauv" kirish sahnasi (main._map_only_opening) kadrlari: osmondan Hazrati Imom maydoniga tushish.
## Run: godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility -- --osm --maponly --openingshots
## -> /tmp/opening/NN_<kadr>_<ulush>.png, oxirida erkin uchish holati tekshiriladi ("OPENING ok/FAIL").
## Bulutdagi sekin GPU da o'yin vaqti sekinlashadi, shuning uchun kadrlar soat bo'yicha emas, sahna ulushi bo'yicha olinadi.

const MARKS := [[0, 0.04], [0, 0.5], [0, 0.97], [1, 0.3], [1, 0.65], [1, 0.98]]

func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/opening/%s.png" % n)

func run(main) -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/opening")
	main.start_game(3, true)
	main._map_only_opening()
	var t0 := Time.get_ticks_msec()
	var mi := 0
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
	for i in 3:
		await get_tree().process_frame
	await _shot("%02d_erkin" % MARKS.size())
	var ok: bool = not main.opening_active and main.mapcam.flying and not main.cinema.active
	print("OPENING %s flying=%s cinema=%s cam=%s" % ["ok" if ok else "FAIL", main.mapcam.flying, main.cinema.active, main.cam.global_position])
	get_tree().quit()
