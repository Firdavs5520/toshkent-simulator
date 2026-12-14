extends RefCounted
## Haydash, yordamchilar va radarlar uchun rasm testi: `-- --driveshots --osm` (xvfb + GL bilan).
## Rasmlar /tmp/drive_*.png ga yoziladi. Har bir ko'rinish: haydovchi kamerasi, piyoda ko'zi, yon va tepadan.

const RoadGraph = preload("res://scripts/road_graph.gd")

static func run(m) -> void:
	m.start_game(3, true)
	m.state.tut = 5
	m.state.licence = true
	m.state.money = 5000000
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	m.state.hour = 12.0
	m._update_env(true)
	var tree: SceneTree = m.get_tree()
	await tree.create_timer(1.0).timeout
	var R = m.radars
	# o'yinchiga yaqin, yo'l ustidagi ramkali va oddiy ustunli kamerani tanlaymiz
	var pp: Vector3 = m.player_pos()
	var best := -1
	var best_g := -1
	var bd := INF
	var bdg := INF
	for i in R.cams.size():
		var c: Dictionary = R.cams[i]
		if c["hidden"] or c["type"] != "speed":
			continue
		var d := (c["pos"] as Vector2).distance_to(Vector2(pp.x, pp.z))
		if c["gantry"] and d < bdg:
			bdg = d
			best_g = i
		elif not c["gantry"] and d < bd:
			bd = d
			best = i
	print("DRIVESHOTS cams=", R.cams.size(), " pole=", best, " d=", bd, " gantry=", best_g, " d=", bdg)
	var pairs := [["pole", best], ["gantry", best_g]]
	if "--hudonly" in OS.get_cmdline_user_args():
		pairs = []
		var c0: Dictionary = R.cams[best]
		var d0: Vector2 = c0["dir"]
		var p0: Vector2 = (c0["pos"] as Vector2) - d0 * 140.0 + Vector2(-d0.y, d0.x) * (float(c0["half"]) * 0.45)
		m.car.reset_to(Vector3(p0.x, 0, p0.y), atan2(d0.x, d0.y))
		m.car.v = 22.0
	for pair in pairs:
		var ci: int = pair[1]
		if ci < 0:
			continue
		var c: Dictionary = R.cams[ci]
		var dir: Vector2 = c["dir"]
		var start: Vector2 = (c["pos"] as Vector2) - dir * 200.0
		var lane := (c["pos"] as Vector2) + Vector2(-dir.y, dir.x) * (float(c["half"]) * 0.45)
		start = lane - dir * 200.0
		m.car.reset_to(Vector3(start.x, 0, start.y), atan2(dir.x, dir.y))
		m.mode = "car"
		m.cam_mode = 0
		m._snap_camera()
		await tree.create_timer(0.6).timeout
		# kameraga yaqinlashib boramiz: 300 m ogohlantirish ko'rinsin, tezlik oshib ketgan
		for k in 40:
			var p: Vector2 = start + dir * (k * 3.2)
			m.car.reset_to(Vector3(p.x, 0, p.y), atan2(dir.x, dir.y))
			m.car.v = 26.0
			await tree.physics_frame
		R._place_pool(Vector2(m.car.position.x, m.car.position.z))
		await tree.create_timer(0.5).timeout
		await m._shot("/tmp/drive_%s_1_haydovchi.png" % pair[0])
		# piyoda ko'zi: trotuardan kameraga qarab
		m.free_cam = true
		var side: Vector2 = (c["pos"] as Vector2) + Vector2(-dir.y, dir.x) * (float(c["half"]) + 3.5) - dir * 14.0
		m.cam.global_position = Vector3(side.x, 1.65, side.y)
		var cp: Vector2 = (c["pos"] as Vector2) + Vector2(-dir.y, dir.x) * (float(c["half"]) + 1.3)
		m.cam.look_at(Vector3(cp.x, 5.0, cp.y), Vector3.UP)
		m.cam.fov = 60.0
		await tree.create_timer(0.4).timeout
		await m._shot("/tmp/drive_%s_2_piyoda.png" % pair[0])
		# yon tomondan
		var sv: Vector2 = cp + dir * 9.0 + Vector2(-dir.y, dir.x) * 7.0
		m.cam.global_position = Vector3(sv.x, 4.0, sv.y)
		m.cam.look_at(Vector3(cp.x, 5.2, cp.y), Vector3.UP)
		await tree.create_timer(0.3).timeout
		await m._shot("/tmp/drive_%s_3_yon.png" % pair[0])
		# tepadan
		m.cam.global_position = Vector3(cp.x - dir.x * 30.0, 34.0, cp.y - dir.y * 30.0)
		m.cam.look_at(Vector3(cp.x, 0.0, cp.y), Vector3.UP)
		await tree.create_timer(0.3).timeout
		await m._shot("/tmp/drive_%s_4_tepa.png" % pair[0])
		# belgi yaqindan
		var smp: Array = RoadGraph.sample(c["line"], maxf(0.0, float(c["d"]) - 120.0))
		var sp: Vector2 = smp[0] + Vector2(-(smp[1] as Vector2).y, (smp[1] as Vector2).x) * (float(c["half"]) + 1.1)
		var eye: Vector2 = sp - (smp[1] as Vector2) * 9.0 - Vector2(-(smp[1] as Vector2).y, (smp[1] as Vector2).x) * 2.5
		m.cam.global_position = Vector3(eye.x, 1.9, eye.y)
		m.cam.look_at(Vector3(sp.x, 2.2, sp.y), Vector3.UP)
		await tree.create_timer(0.3).timeout
		await m._shot("/tmp/drive_%s_5_belgi.png" % pair[0])
		m.free_cam = false
	# kechasi: infraqizil qizil nuqtalar
	m.state.hour = 22.5
	m._update_env(true)
	R._assign_t = 0.0
	await tree.create_timer(0.8).timeout
	m.free_cam = true
	await tree.create_timer(0.2).timeout
	await m._shot("/tmp/drive_tun.png")
	m.free_cam = false
	m.state.hour = 12.0
	m._update_env(true)
	# HUD: kruiz, ABS, Yo'ldosh, maslahat, ko'r nuqta, safar kartasi
	m.assist.cruise = true
	m.assist.cruise_v = 16.7
	m.drive_hud._abs_t = 0.6
	m.drive_hud._esp_t = 0.6
	m.assist.blind_l = true
	m.drive_hud.yoldosh("Oldinda kamera bor · 70")
	m.drive_hud.tip("C · Kruiz-kontrol: tezlikni ushlab turadi")
	m.drive_hud.trip_card(4, 6.3, 38.0, 0, 1)
	m._snap_camera()
	await tree.create_timer(0.5).timeout
	m.assist.blind_l = true
	m.drive_hud._abs_t = 0.6
	await m._shot("/tmp/drive_hud_1.png")
	# parkovka datchigi: orqaga yurish, orqada devor
	m.assist.cruise = false
	m.assist.test_rear = 0.7
	Input.action_press("brake")
	await tree.create_timer(0.3).timeout
	await m._shot("/tmp/drive_hud_2_parkovka.png")
	Input.action_release("brake")
	m.assist.test_rear = -1.0
	m.car.v = 0.0
	# avto-tormoz ogohlantirishi
	m.assist.aeb_on = true
	m.car.v = 12.0
	await tree.process_frame
	m.assist.aeb_on = true
	await m._shot("/tmp/drive_hud_3_tormoz.png")
	m.car.v = 0.0
	# sozlamalar: Haydash bo'limi
	m.pause(true)
	await tree.create_timer(0.3).timeout
	m.menus._set_tab = 3
	m.menus.show_settings()
	await tree.create_timer(0.6).timeout
	await m._shot("/tmp/drive_sozlamalar.png")
	print("DRIVESHOTS done")
	tree.quit()
