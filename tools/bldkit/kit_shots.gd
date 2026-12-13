extends Node
## Bino to'plami kadrlari: `godot --path . -- --kitshots [--kitoff] [--tag=x] [--kitn=K]`
## Boshlanish joyiga eng yaqin, to'plam bilan quriladigan panel uyni topadi va undan kadrlar oladi:
## ikki uzun tomondan piyoda ko'zi, yaqindan yuqoriga, burchakdan, tepadan, uzoqdan va kechasi.
## Kadrlar /tmp/kit/<tag>_<n>_<view>.png ga yoziladi.

var main

func run(m) -> void:
	main = m
	main.start_game(3, true)
	main.state.tut = 5
	main.state.hour = 10.5
	main._update_env(true)
	await get_tree().create_timer(1.0).timeout
	var tag := "new"
	var count := 2
	var lv0 := 4
	var lv1 := 5
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tag="):
			tag = a.substr(6)
		if a.begins_with("--kitn="):
			count = int(a.substr(7))
		if a.begins_with("--kitlv="):     # --kitlv=9-12
			var pr := a.substr(8).split("-")
			lv0 = int(pr[0]); lv1 = int(pr[1])
	DirAccess.make_dir_recursive_absolute("/tmp/kit")
	var city = main.city
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lmshots="):
			await _landmarks(a.substr(10).split(","), tag)
			get_tree().quit()
			return
	var blds: Array = city.doc["buildings"]
	var cand: Array = []
	for i in blds.size():
		var b: Array = blds[i]
		if int(b[1]) != city.KIND_PANEL or int(b[3]) < lv0 or int(b[3]) > lv1:
			continue
		var obb: Array = b[6]
		if float(obb[3]) < (40.0 if lv1 <= 6 else 25.0) or float(obb[4]) < 10.0:
			continue
		var c := Vector2(float(obb[0]), float(obb[1]))
		var dd: float = c.distance_to(city.spawn)
		if dd < 2500.0:
			cand.append([dd, i])
	cand.sort_custom(func(x, y): return x[0] < y[0])
	main.hud.visible = false
	main.free_cam = true
	var cam: Camera3D = main.cam
	var done := 0
	for ci in cand.size():
		if done >= count:
			break
		var bi: int = cand[ci][1]
		var b: Array = blds[bi]
		var obb: Array = b[6]
		var c := Vector2(float(obb[0]), float(obb[1]))
		if ci > 0 and done > 0 and c.distance_to(Vector2(float(blds[cand[0][1]][6][0]), float(blds[cand[0][1]][6][1]))) < 300.0:
			continue
		var ang := float(obb[2])
		var L := float(obb[3]); var W := float(obb[4])
		var ax := Vector2(cos(ang), sin(ang))
		var ay := Vector2(-ax.y, ax.x)
		var hgt := int(b[3]) * 2.8 + 2.0
		main.car.reset_to(Vector3(c.x + ay.x * (W + 40), 0, c.y + ay.y * (W + 40)), 0.0)
		city.set_focus(Vector3(c.x, 0, c.y))
		await get_tree().create_timer(0.5).timeout
		var guard := 0
		while (not city._queue.is_empty() or not city._pending.is_empty()) and guard < 3000:
			await get_tree().process_frame
			guard += 1
		await get_tree().create_timer(1.0).timeout
		var C3 := Vector3(c.x, 0, c.y)
		var AX := Vector3(ax.x, 0, ax.y)
		var AY := Vector3(ay.x, 0, ay.y)
		var views := [
			["sideA", C3 + AY * (W / 2 + 16.0) + AX * (L * 0.15) + Vector3(0, 1.7, 0), C3 + AY * (W / 2) - AX * (L * 0.2) + Vector3(0, 5.0, 0)],
			["sideB", C3 - AY * (W / 2 + 16.0) + AX * (L * 0.15) + Vector3(0, 1.7, 0), C3 - AY * (W / 2) - AX * (L * 0.2) + Vector3(0, 5.0, 0)],
			["upA", C3 + AY * (W / 2 + 4.5) + Vector3(0, 1.6, 0), C3 + AY * (W / 2) + AX * 6.0 + Vector3(0, hgt * 0.75, 0)],
			["upB", C3 - AY * (W / 2 + 4.5) + Vector3(0, 1.6, 0), C3 - AY * (W / 2) + AX * 6.0 + Vector3(0, hgt * 0.75, 0)],
			["corner", C3 + AY * (W / 2 + 26.0) + AX * (L / 2 + 22.0) + Vector3(0, 7.0, 0), C3 + Vector3(0, hgt * 0.4, 0)],
			["end", C3 + AX * (L / 2 + 28.0) + AY * 6.0 + Vector3(0, 1.7, 0), C3 + AX * (L / 2) + Vector3(0, hgt * 0.45, 0)],
			["air", C3 + AY * (W / 2 + 45.0) - AX * (L / 2 + 30.0) + Vector3(0, 40.0, 0), C3],
			["far", C3 + AY * (W / 2 + 260.0) + AX * 60.0 + Vector3(0, 30.0, 0), C3 + Vector3(0, 8, 0)],
		]
		var only := OS.get_environment("KITVIEWS")
		for v in views:
			if only != "" and not String(v[0]) in only.split(","):
				continue
			cam.global_position = v[1]
			cam.look_at(v[2], Vector3.UP)
			for f in 6:
				await get_tree().process_frame
			await main._shot("/tmp/kit/%s_%d_%s.png" % [tag, done, v[0]])
			var tri := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
			var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			print("[kit] %s %d %s tri=%d draws=%d" % [tag, done, v[0], tri, dc])
		if done == 0 and (only == "" or "night" in only):
			main.state.hour = 21.5
			main._update_env(true)
			for f in 20:
				await get_tree().process_frame
			cam.global_position = views[4][1]
			cam.look_at(views[4][2], Vector3.UP)
			for f in 6:
				await get_tree().process_frame
			await main._shot("/tmp/kit/%s_%d_night.png" % [tag, done])
			main.state.hour = 10.5
			main._update_env(true)
		print("[kit] building ", bi, " at ", c, " L=", L, " W=", W, " lv=", b[3])
		done += 1
	get_tree().quit()


## Mashhur bino kadrlari: `-- --kitshots --lmshots=minor,kokaldosh --tag=x` -> /tmp/kit/<tag>_lm_<id>_<view>.png
func _landmarks(keys: PackedStringArray, tag: String) -> void:
	var city = main.city
	var lm = city.landmarks
	main.hud.visible = false
	main.free_cam = true
	var cam: Camera3D = main.cam
	for key in keys:
		if not lm.obbs.has(key):
			print("[kit] no landmark ", key)
			continue
		var o: Array = lm.obbs[key]
		var c := Vector2(float(o[0]), float(o[1]))
		var fr: Array = lm._front(o)
		var f: Vector2 = fr[0]
		var F := Vector3(f.x, 0, f.y)
		var S := Vector3(f.y, 0, -f.x)
		var C3 := Vector3(c.x, 0, c.y)
		var R := maxf(float(o[3]), float(o[4]))
		main.car.reset_to(C3 + F * (R * 0.5 + 30.0), 0.0)
		city.set_focus(C3)
		await get_tree().create_timer(0.5).timeout
		var guard := 0
		while (not city._queue.is_empty() or not city._pending.is_empty()) and guard < 3000:
			await get_tree().process_frame
			guard += 1
		await get_tree().create_timer(1.0).timeout
		var views := [
			["front", C3 + F * (R * 0.5 + 45.0) + Vector3(0, 1.7, 0), C3 + Vector3(0, 14.0, 0)],
			["close", C3 + F * (R * 0.5 + 12.0) + S * 6.0 + Vector3(0, 1.7, 0), C3 + F * (R * 0.4) + Vector3(0, 9.0, 0)],
			["quarter", C3 + F * (R * 0.45 + 30.0) + S * (R * 0.45 + 30.0) + Vector3(0, 7.0, 0), C3 + Vector3(0, 11.0, 0)],
			["air", C3 + F * (R + 50.0) - S * (R * 0.6) + Vector3(0, 55.0, 0), C3],
			["far", C3 + F * (R + 240.0) + S * 70.0 + Vector3(0, 75.0, 0), C3 + Vector3(0, 10.0, 0)],
			["back", C3 - F * (R * 0.5 + 40.0) - S * 20.0 + Vector3(0, 3.0, 0), C3 + Vector3(0, 12.0, 0)],
		]
		var only := OS.get_environment("KITVIEWS")
		for v in views:
			if only != "" and not String(v[0]) in only.split(","):
				continue
			cam.global_position = v[1]
			cam.look_at(v[2], Vector3.UP)
			for k in 6:
				await get_tree().process_frame
			print("[kit] cam ", cam.global_position, " cur=", get_viewport().get_camera_3d() == cam, " tiles=", city.tiles.size(), " kit=", city.get_node_or_null("LandmarkKit_" + key) != null)
			await main._shot("/tmp/kit/%s_lm_%s_%s.png" % [tag, key, v[0]])
			print("[kit] lm %s %s tri=%d" % [key, v[0], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		if only == "" or "night" in only:
			main.state.hour = 21.5
			main._update_env(true)
			for k in 20:
				await get_tree().process_frame
			cam.global_position = views[2][1]
			cam.look_at(views[2][2], Vector3.UP)
			for k in 6:
				await get_tree().process_frame
			await main._shot("/tmp/kit/%s_lm_%s_night.png" % [tag, key])
			main.state.hour = 10.5
			main._update_env(true)
