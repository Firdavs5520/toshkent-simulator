extends Node
## Xarita sayohati: `godot --path . -- --maptour [--tourn=N | --tourat=x,z]`
## Har nuqtada mashinani yo'lga qo'yadi, plitkalar qurilishini kutadi va 4 xil kadr oladi:
## mashina orqasidan, piyoda ko'zi balandligidan, binolarga yon tomondan, 45 m balanddan.
## Kadrlar /tmp/tour/ ga, ro'yxat /tmp/tour/index.txt ga yoziladi.

var main

func run(m) -> void:
	main = m
	main.start_game(3, true)
	main.state.tut = 5
	main.state.hour = 11.0
	main._update_env(true)
	await get_tree().create_timer(2.0).timeout
	DirAccess.make_dir_recursive_absolute("/tmp/tour")
	var city = main.city
	var g = city.graph
	var pts: Array = []
	pts.append(["spawn_chilonzor", city.spawn])
	pts.append(["amir_temur", Vector2(0, -60)])
	for k in ["hotel", "mustaqillik", "chorsu", "tv", "siti"]:
		pts.append([k, city._ll(city.LANDMARKS[k][0], city.LANDMARKS[k][1])])
	for k in main.REAL_PLACES:
		pts.append([k, city._ll(main.REAL_PLACES[k][1], main.REAL_PLACES[k][2])])
	# tasodifiy emas: bbox bo'ylab to'r, har tugunda eng yaqin katta ko'cha
	var ext: Array = city.doc["meta"]["extent"]
	var n := 5
	for i in n:
		for j in n:
			var q := Vector2(lerpf(ext[0] + 800, ext[2] - 800, (i + 0.5) / n), lerpf(ext[1] + 800, ext[3] - 800, (j + 0.5) / n))
			pts.append(["grid_%d_%d" % [i, j], q])
	var only := -1
	var only_set := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tourn="):     # --tourn=3 yoki --tourn=3,11,19
			for t in a.substr(8).split(","):
				only_set[int(t)] = true
			only = 0
		if a.begins_with("--tourat="):     # --tourat=x,z : bitta ixtiyoriy nuqta
			var xz := a.substr(9).split(",")
			pts = [["at", Vector2(float(xz[0]), float(xz[1]))]]
			only = 0
	if "--tourlm" in OS.get_cmdline_user_args():     # mashhur binolar: har biriga yaqin va uzoq kadr
		pts = []
		for it in city.landmarks.LIST:
			var ob: Array = city.landmarks.obbs.get(String(it[0]), [])
			if not ob.is_empty():
				pts.append([String(it[0]), Vector2(float(ob[0]), float(ob[1])), float(ob[3])])
		only = -1
	var look := Vector2(INF, INF)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tourlook="):    # --tourlook=x,z : qo'shimcha kadr shu nuqtaga qaratilgan
			var lz := a.substr(11).split(",")
			look = Vector2(float(lz[0]), float(lz[1]))
	var idx := FileAccess.open("/tmp/tour/index.txt", FileAccess.WRITE)
	main.hud.visible = false
	for pi in pts.size():
		if only >= 0 and (pi not in only_set if not only_set.is_empty() else pi != only):
			continue
		var nm: String = pts[pi][0]
		var r: Dictionary = g.nearest_road(pts[pi][1], 400.0, 2)
		if r.is_empty():
			r = g.nearest_road(pts[pi][1], 800.0, 1)
		if r.is_empty():
			idx.store_line("%02d %s: yo'l topilmadi" % [pi, nm])
			continue
		var e: int = r["edge"]
		var d: Vector2 = r["dir"]
		if int(g.e_f[e]) == 0:
			d = -d
		var rt := Vector2(-d.y, d.x)
		var p: Vector2 = r["point"] + rt * (float(g.e_med[e]) * 0.5 + float(g.e_lw[e]) * 0.5)
		main.car.reset_to(Vector3(p.x, 0, p.y), atan2(d.x, d.y))
		main.free_cam = true
		city.set_focus(Vector3(p.x, 0, p.y))
		await get_tree().create_timer(0.5).timeout
		var guard := 0
		while (not city._queue.is_empty() or not city._pending.is_empty()) and guard < 2000:
			await get_tree().process_frame
			guard += 1
		await get_tree().create_timer(1.5).timeout
		var bad := 0
		for tp in city.tree_points:
			if (tp as Vector2).distance_to(p) < 120.0 and city._tree_on_road(tp, false):
				bad += 1
				if bad <= 5:
					var nr: Dictionary = g.nearest_road(tp, 30.0)
					print("[tour] daraxt yo'lda: ", tp, " edge=", nr.get("edge"), " off=", nr.get("off"))
		var P := Vector3(p.x, 0, p.y)
		var F := Vector3(d.x, 0, d.y)
		var R := Vector3(rt.x, 0, rt.y)
		var cam: Camera3D = main.cam
		var views := [
			["car", P - F * 9.0 + Vector3(0, 3.2, 0), P + F * 30.0 + Vector3(0, 1.0, 0)],
			["eye", P + R * (float(g.carriage_width(e)) * 0.5 + 1.5) + Vector3(0, 1.7, 0), P + R * (float(g.carriage_width(e)) * 0.5 + 1.5) + F * 40.0 + Vector3(0, 1.7, 0)],
			["side", P + Vector3(0, 2.0, 0), P + R * 40.0 + F * 10.0 + Vector3(0, 6.0, 0)],
			["air", P - F * 50.0 + R * 30.0 + Vector3(0, 45.0, 0), P + F * 30.0],
		]
		if pts[pi].size() > 2:
			var T: Vector2 = pts[pi][1]
			var T3 := Vector3(T.x, 0, T.y)
			var away := (P - T3).normalized()
			var sz: float = pts[pi][2]
			views = [["lmnear", T3 + away * (sz * 0.6 + 30.0) + Vector3(0, 4, 0), T3 + Vector3(0, 12, 0)],
				["lmfar", T3 + away.rotated(Vector3.UP, 0.7) * (sz * 1.2 + 70.0) + Vector3(0, 40, 0), T3 + Vector3(0, 8, 0)]]
		if look.x != INF:
			var L3 := Vector3(look.x, 0, look.y)
			views.append(["look", L3 + Vector3(9, 4, 7), L3])
			views.append(["lookfar", L3 + Vector3(0.1, 30, 8), L3])
		for v in views:
			cam.global_position = v[1]
			cam.look_at(v[2], Vector3.UP)
			for f in 4:
				await get_tree().process_frame
			await main._shot("/tmp/tour/%02d_%s_%s.png" % [pi, nm, v[0]])
			var tri := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
			var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			print("[tour] render %02d %s tri=%d draws=%d" % [pi, v[0], tri, dc])
		idx.store_line("%02d %s p=%s edge=%d %s lanes=%d+%d tiles=%d yo'ldagi_daraxt=%d" % [pi, nm, p, e, g.e_name[e], g.e_f[e], g.e_bk[e], city.tiles.size(), bad])
		idx.flush()
		print("[tour] ", pi, " ", nm)
	idx.close()
	get_tree().quit()
