extends Node

const RoadGraph = preload("res://scripts/road_graph.gd")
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
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tourhour="):     # --tourhour=21.5 : tungi kadrlar
			main.state.hour = a.get_slice("=", 1).to_float()
		if a.begins_with("--tourwx="):       # --tourwx=Yomg'ir : nam asfalt / yomg'ir kadrlari
			main.weather.set_weather(a.get_slice("=", 1))
			main.weather.wet = 1.0
	main._update_env(true)
	await get_tree().create_timer(2.0).timeout
	DirAccess.make_dir_recursive_absolute("/tmp/tour")
	if "--tourkiosk" in OS.get_cmdline_user_args():
		await _kiosk_shots()
		return
	if "--tourbirds" in OS.get_cmdline_user_args():
		await _bird_shots()
		return
	if "--tourbus" in OS.get_cmdline_user_args():
		await _bus_test()
		return
	if "--tourbumps" in OS.get_cmdline_user_args():
		await _bump_shots()
		return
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
	if "--overlap" in OS.get_cmdline_user_args():     # ustma-ust tushgan yo'l lentalari (z-fighting)
		var fo3 := FileAccess.open("/tmp/tour/overlap.txt", FileAccess.WRITE)
		var cnt := 0
		for e in g.e_len.size():
			if g.e_out(e):
				continue
			var s0b: float = g.e_cut[e].x
			var s1b: float = float(g.e_len[e]) - g.e_cut[e].y
			var d := s0b + 1.0
			var hits := 0
			var tot := 0
			var at := Vector2.ZERO
			var who := -1
			while d < s1b - 1.0:
				var q8: Vector2 = RoadGraph.sample(g.e_pts[e], d)[0]
				tot += 1
				for e2 in g.edges_near(q8, 25.0):
					if e2 == e:
						continue
					var nr8: Dictionary = {}
					var lim8: float = float(g.carriage_width(e2)) / 2.0 - 0.5
					var ln8: PackedVector2Array = g.e_pts[e2]
					for k8 in ln8.size() - 1:
						var ab8: Vector2 = ln8[k8 + 1] - ln8[k8]
						if ab8.length_squared() < 0.0001:
							continue
						var t8 := clampf((q8 - ln8[k8]).dot(ab8) / ab8.length_squared(), 0.0, 1.0)
						if q8.distance_to(ln8[k8] + ab8 * t8) < lim8:
							hits += 1
							at = q8
							who = e2
							break
					if who == e2:
						break
				d += 3.0
			if hits >= 2:
				cnt += 1
				fo3.store_line("%d\t%d/%d\t%.1f,%.1f\tcw=%.1f\tunder=%d cw=%.1f\tL=%.0f\t%s" % [e, hits, tot, at.x, at.y, float(g.carriage_width(e)), who, float(g.carriage_width(who)), float(g.e_len[e]), g.e_name[e]])
		fo3.close()
		print("[overlap] edges=", cnt)
		get_tree().quit()
		return
	if "--dualcheck" in OS.get_cmdline_user_args():     # ikki bir tomonlama chiziqli prospektlar orasidagi tirqish (135)
		var hist := {}
		var fo2 := FileAccess.open("/tmp/tour/dualcheck.txt", FileAccess.WRITE)
		for e in g.e_len.size():
			if g.e_out(e) or int(g.e_bk[e]) != 0 or float(g.e_len[e]) < 40.0 or city.road_cls(e) < 4:
				continue
			var sp7: Array = RoadGraph.sample(g.e_pts[e], float(g.e_len[e]) * 0.5)
			var q7: Vector2 = sp7[0]
			var d7: Vector2 = sp7[1]
			var lf := -Vector2(-d7.y, d7.x)
			var hw7: float = float(g.carriage_width(e)) / 2.0
			var x := hw7 + 0.3
			var hit := -1.0
			while x < hw7 + 45.0:
				if city._tree_on_road(q7 + lf * x, false, e):
					hit = x - hw7
					break
				x += 0.5
			var bucket := "yo'q" if hit < 0.0 else ("<1" if hit < 1.0 else ("1-4" if hit < 4.0 else ("4-10" if hit < 10.0 else "10+")))
			hist[bucket] = int(hist.get(bucket, 0)) + 1
			fo2.store_line("%d\t%.1f\t%.1f,%.1f\tsw=%.1f\t%s" % [e, hit, q7.x, q7.y, float(g.e_sw[e]), g.e_name[e]])
		fo2.store_line("HIST " + str(hist))
		fo2.close()
		print("[dualcheck] ", hist)
		if "--checkonly" in OS.get_cmdline_user_args():
			get_tree().quit()
			return
	if "--roadcheck" in OS.get_cmdline_user_args():     # trotuar boshqa yo'lning qatnov qismida: hamma qirralar bo'yicha
		var cells := _roadcheck(city, g)
		if "--checkonly" in OS.get_cmdline_user_args():     # faqat hisobot, rasm yo'q
			get_tree().quit()
			return
		pts = []
		for c in cells.slice(0, 12):
			pts.append(["trotuar_xato_%d" % int(c[0]), c[1], -1.0, c[2]])
		only = -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tourpts="):     # --tourpts=x,z;x,z : xato joylari (yaqin + yuqoridan)
			pts = []
			var i := 0
			for xz in a.substr(10).split(";"):
				var c := xz.split(",")
				pts.append(["joy_%d" % i, Vector2(float(c[0]), float(c[1])), -1.0, ""])
				i += 1
			only = -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tourplaces="):   # --tourplaces=nom:x,z;nom:x,z : nomli joylar, oddiy 4 kadr
			pts = []
			for it in a.substr(13).split(";"):
				var nv := it.split(":")
				var c := nv[1].split(",")
				pts.append([nv[0], Vector2(float(c[0]), float(c[1]))])
			only = -1
		if a.begins_with("--tourl1="):   # --tourl1=nom:x,z,dx,dz;... : qatlam kadrlari aynan shu nuqtada (yo'lga tortilmaydi)
			pts = []
			for it in a.substr(9).split(";"):
				var nv := it.split(":")
				var c := nv[1].split(",")
				pts.append([nv[0], Vector2(float(c[0]), float(c[1])), -2.0, Vector2(float(c[2]), float(c[3])).normalized()])
			only = -1
	if "--tourdead" in OS.get_cmdline_user_args():     # berk ko'chalar uchi (138): trotuarlisi birinchi
		pts = []
		var cand: Array = []
		for ni in g.node_edges.size():
			if g.node_edges[ni].size() == 1:
				var e4: int = g.node_edges[ni][0]
				var np4: Vector2 = g.node_pos[ni]
				if not g.e_out(e4) and city.play_rect.has_point(np4) and float(g.e_len[e4]) > 30.0:
					cand.append([float(g.e_sw[e4]) * 10.0 + float(g.e_rank[e4]), np4])
		cand.sort_custom(func(a1, b1): return a1[0] > b1[0])
		for ci in mini(4, cand.size()):
			pts.append(["berk_%d" % ci, cand[ci][1], -1.0, ""])
		print("[tour] dead ends ", cand.size())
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
		var r: Dictionary = {}
		if "--touranyrank" in OS.get_cmdline_user_args():     # tor mahalla ko'chalari ham (rank 0)
			r = g.nearest_road(pts[pi][1], 60.0, 0)
		if "--tourold" in OS.get_cmdline_user_args():     # eng yaqin eski asfalt ko'cha (road_cls 2-3, >40 m)
			var bo := INF
			for e3 in g.edges_near(pts[pi][1], 300.0):
				var c3: int = city.road_cls(e3)
				var want := (c3 == 2 or c3 == 3)
				if "--tourslab" in OS.get_cmdline_user_args():     # beton plita trotuarli ko'cha (130)
					want = float(g.e_sw[e3]) > 0.0 and ((c3 == 4 and e3 % 3 == 1) or (c3 == 3 and e3 % 5 == 2))
				if want and float(g.e_len[e3]) > 40.0 and not g.e_out(e3):
					var mp: Vector2 = RoadGraph.sample(g.e_pts[e3], float(g.e_len[e3]) * 0.5)[0]
					if mp.distance_to(pts[pi][1]) < bo:
						bo = mp.distance_to(pts[pi][1])
						r = g.nearest_road(mp, 5.0, 0)
		if r.is_empty():
			r = g.nearest_road(pts[pi][1], 400.0, 2)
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
		if pts[pi].size() > 3 and pts[pi][3] is Vector2:
			p = pts[pi][1]     # qatlam kadrlari: plitkalar aynan shu nuqta atrofida quriladi
		city.set_focus(Vector3(p.x, 0, p.y))
		await get_tree().create_timer(0.5).timeout
		var guard := 0
		while (not city._queue.is_empty() or not city._pending.is_empty()) and guard < 2000:
			await get_tree().process_frame
			guard += 1
		await get_tree().create_timer(1.5).timeout
		var fc_bad: Array = []
		if "--floatcheck" in OS.get_cmdline_user_args():     # 38: havoda turgan / ko'milgan narsalar
			for f9 in 4:
				await get_tree().physics_frame
			fc_bad = _floatcheck(city, p, nm)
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
		if "--tourroad" in OS.get_cmdline_user_args():     # yo'l yuzasi: piyoda ko'zi, past va yuqori (mashinaning oldida)
			views = [
				["yol_piyoda", P + F * 4.0 + Vector3(0, 1.6, 0), P + F * 30.0 + Vector3(0, 0.2, 0)],
				["yol_past", P + F * 3.0 + Vector3(0, 5.5, 0), P + F * 14.0],
				["yol_osmon", P + F * 2.0 - R * 9.0 + Vector3(0, 24.0, 0), P + F * 16.0],
			]
		if "--tourhigh" in OS.get_cmdline_user_args():     # hudud chegarasi: 500 m janubdan, 220 m balanddan shimolga qarab
			var T3 := Vector3(pts[pi][1].x, 0, pts[pi][1].y)
			views = [["chegara", T3 + Vector3(0, 220, -500), T3 + Vector3(0, 0, 200)]]
		if pts[pi].size() > 3 and pts[pi][3] is Vector2:
			# qatlam kadrlari: haydovchi, piyoda, yon, osmon (har qatlamdan keyin bir xil burchak)
			var Q2: Vector2 = pts[pi][1]
			var dq: Vector2 = pts[pi][3]
			var Q3 := Vector3(Q2.x, 0, Q2.y)
			var D3 := Vector3(dq.x, 0, dq.y)
			var N3 := Vector3(-dq.y, 0, dq.x)
			views = [
				["haydovchi", Q3 + N3 * 14.0 - D3 * 10.0 + Vector3(0, 1.3, 0), Q3 + N3 * 6.0 + D3 * 30.0 + Vector3(0, 0.6, 0)],
				["piyoda", Q3 + N3 * 9.0 + Vector3(0, 1.65, 0), Q3 + D3 * 35.0 + Vector3(0, 0.3, 0)],
				["yon", Q3 + N3 * 22.0 + Vector3(0, 4.0, 0), Q3 - N3 * 4.0],
				["osmon", Q3 - D3 * 45.0 + N3 * 30.0 + Vector3(0, 55.0, 0), Q3 + D3 * 20.0],
				["uzoq", Q3 - D3 * 160.0 + N3 * 40.0 + Vector3(0, 7.0, 0), Q3 + D3 * 120.0],
			]
			if "--tourground" in OS.get_cmdline_user_args():     # yer yaqindan: yo'ldan 30 m chetda oyoq ostiga
				views.append(["tuproq", Q3 + N3 * 30.0 + Vector3(0, 1.65, 0), Q3 + N3 * 34.0 + D3 * 3.0])
		elif pts[pi].size() > 3:
			var Q: Vector2 = pts[pi][1]
			var Q3 := Vector3(Q.x, 0, Q.y)
			views = [["yaqin", _clear_cam(Q3, d, 14.0, 3.0), Q3], ["yuqori", Q3 + Vector3(0.1, 38, 10), Q3]]
		elif pts[pi].size() > 2:
			var T: Vector2 = pts[pi][1]
			var T3 := Vector3(T.x, 0, T.y)
			var away := (P - T3).normalized()
			var sz: float = pts[pi][2]
			views = [["lmnear", T3 + away * (sz * 0.6 + 30.0) + Vector3(0, 4, 0), T3 + Vector3(0, 12, 0)],
				["lmfar", T3 + away.rotated(Vector3.UP, 0.7) * (sz * 1.2 + 70.0) + Vector3(0, 40, 0), T3 + Vector3(0, 8, 0)]]
		for a2 in OS.get_cmdline_user_args():     # --tourcam=nom:px,py,pz>tx,ty,tz|... : aniq kamera(lar), shu nuqta uchun
			if a2.begins_with("--tourcam=") and pi == 0:
				views = []
				for cv in a2.substr(10).split("|"):
					var nv2 := cv.split(":")
					var ab := nv2[1].split(">")
					var pa := ab[0].split(","); var ta := ab[1].split(",")
					# "+1.7" balandlik = shu nuqtadagi yer ustidan (relyefda kamera yer ostida qolmasin)
					var py := float(pa[1]) + (Terrain.at(Vector2(float(pa[0]), float(pa[2]))) if pa[1].begins_with("+") else 0.0)
					var ty := float(ta[1]) + (Terrain.at(Vector2(float(ta[0]), float(ta[2]))) if ta[1].begins_with("+") else 0.0)
					views.append([nv2[0], Vector3(float(pa[0]), py, float(pa[2])), Vector3(float(ta[0]), ty, float(ta[2]))])
		if "--tourba" in OS.get_cmdline_user_args():     # oldin/keyin: eng yaqin maydoncha, garaj, axlat joyi, turargoh
			views = []
			var best := {}
			for cell in city._yard_pts:
				for q in city._yard_pts[cell]:
					if q.size() < 4:
						continue
					var kind: String = "maydoncha" if int(q[2]) <= 1 else ("garaj" if int(q[2]) == 2 else "axlat")
					var dd: float = (q[0] as Vector2).distance_to(p)
					if not best.has(kind) or dd < best[kind][0]:
						best[kind] = [dd, q[0], q[3]]
			var cp: Vector2i = Vector2i(floori(p.x / city.parked.CELL), floori(p.y / city.parked.CELL))
			var pbest := []
			for dx in range(-3, 4):
				for dy in range(-3, 4):
					for sl in city.parked._cell_slots(cp + Vector2i(dx, dy)):
						var dd2: float = (sl[0] as Vector2).distance_to(p)
						if pbest.is_empty() or dd2 < pbest[0]:
							pbest = [dd2, sl[0], Vector2(cos(float(sl[1])), sin(float(sl[1])))]
			if not pbest.is_empty():
				best["turargoh"] = pbest
			for kind in best:
				var T2: Vector2 = best[kind][1]
				var a2: Vector2 = best[kind][2]
				var T3b := Vector3(T2.x, 0, T2.y)
				var near_v := _clear_cam(T3b, a2, 14.0, 4.5)
				var far_v := _clear_cam(T3b, a2, 34.0, 22.0)
				views.append([kind, near_v, T3b + Vector3(0, 0.8, 0)])
				views.append([kind + "_uzoq", far_v, T3b])
				print("[tour] ba ", kind, " ", T2, " d=", best[kind][0])
			var gT: Vector3 = P + R * (float(g.carriage_width(e)) * 0.5 + 25.0)
			views.append(["yer", _clear_cam(gT, d, 18.0, 1.7), gT + Vector3(0, 0.3, 0)])
		if "--tourperf" in OS.get_cmdline_user_args():     # kim qancha uchburchak: guruhlarni birma-bir o'chirib o'lchaydi
			cam.global_position = Vector3(p.x, 1.8, p.y)
			cam.look_at(Vector3(p.x + 1.0, 60.0, p.y), Vector3.UP)
			await _perf_round("osmon", main)
			cam.look_at(Vector3(p.x + 50.0, 1.5, p.y + 20.0), Vector3.UP)
			await _perf_round("ko'cha", main)
			views = []
		if "--toursig" in OS.get_cmdline_user_args():     # svetofor: haydovchi ko'zidan 90/45/20 m oldin
			views = []
			var bn := -1
			var bd2 := 1e9
			for ni in g.node_signal.size():
				if g.node_signal[ni] == 1 and g.node_edges[ni].size() >= 3:
					var dd3: float = (g.node_pos[ni] as Vector2).distance_to(p)
					if dd3 < bd2:
						bd2 = dd3
						bn = ni
			print("[tour] sig nearest node ", bn, " d=", bd2)
			if bn >= 0:
				var best_e := -1
				var best_w := -1.0
				for e2 in g.node_edges[bn]:
					var inl: int = g.e_f[e2] if g.e_b[e2] == bn else g.e_bk[e2]
					if inl > 0 and float(g.carriage_width(e2)) + minf(float(g.e_len[e2]), 120.0) * 0.05 > best_w and float(g.e_len[e2]) > 50.0:
						best_w = float(g.carriage_width(e2)) + minf(float(g.e_len[e2]), 120.0) * 0.05
						best_e = e2
				if best_e >= 0:
					var at_b2: bool = g.e_b[best_e] == bn
					var cut2: float = g.e_cut[best_e].y if at_b2 else g.e_cut[best_e].x
					var Lr: float = g.e_len[best_e]
					for dist2 in [90.0, 45.0, 20.0]:
						if dist2 > Lr - 10.0:
							continue
						var dd4: float = (Lr - cut2 - dist2) if at_b2 else (cut2 + dist2)
						var sp2: Array = RoadGraph.sample(g.e_pts[best_e], dd4)
						var dir2: Vector2 = sp2[1] if at_b2 else -sp2[1]
						var rt2 := Vector2(-dir2.y, dir2.x)
						var lane_p: Vector2 = sp2[0] + rt2 * (float(g.e_med[best_e]) * 0.5 + float(g.e_lw[best_e]) * 0.5)
						var eye := Vector3(lane_p.x, 1.25, lane_p.y)
						var fw := Vector3(dir2.x, 0, dir2.y)
						var npos: Vector2 = g.node_pos[bn]
						print("[tour] sig view ", dist2, " eye=", eye, " node=", npos, " d=", npos.distance_to(lane_p), " fw.dot=", (npos - lane_p).normalized().dot(dir2))
						views.append(["svetofor_%dm" % int(dist2), eye, Vector3(npos.x, 2.6, npos.y)])
						if dist2 == 45.0:
							views.append(["hud_svetofor", eye, Vector3(npos.x, 2.6, npos.y), lane_p, dir2])
							# strelkalar (stop-chiziqdan 24-29 m): yuqori-orqadan
							var ad: float = (Lr - cut2 - 27.0) if at_b2 else (cut2 + 27.0)
							var ap: Vector2 = RoadGraph.sample(g.e_pts[best_e], ad)[0] + rt2 * float(g.e_med[best_e]) * 0.5 + rt2 * float(g.carriage_width(best_e)) * 0.25
							views.append(["strelka", Vector3(ap.x, 7.0, ap.y) - fw * 7.0, Vector3(ap.x, 0.0, ap.y) + fw * 2.0])
					print("[tour] sig node ", bn, " edge ", best_e, " ", g.e_name[best_e])
		if look.x != INF and "--tourwho" in OS.get_cmdline_user_args():
			var sp := get_viewport().world_3d.direct_space_state
			for i in 12:
				var dv := Vector3(cos(i * TAU / 12.0), 0, sin(i * TAU / 12.0))
				var o := Vector3(look.x, 3.0, look.y)
				var hh := sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + dv * 80.0))
				if not hh.is_empty():
					print("[who] ", i, " ", hh["position"], " ", (hh["collider"] as Node).get_path(), " ", (hh["collider"] as Node).get_class())
			var stack: Array[Node] = [get_tree().root]
			while not stack.is_empty():
				var nd: Node = stack.pop_back()
				for ch in nd.get_children():
					stack.append(ch)
				if nd is GeometryInstance3D and nd.is_visible_in_tree():
					var gi := nd as GeometryInstance3D
					var ab: AABB = gi.global_transform * gi.get_aabb()
					if ab.position.y < 0.5 and ab.end.y > -0.2 and ab.grow(1).has_point(Vector3(look.x, ab.get_center().y, look.y)):
						var mt: Variant = gi.material_override
						if mt == null and gi is MeshInstance3D and (gi as MeshInstance3D).mesh:
							mt = (gi as MeshInstance3D).mesh.surface_get_material(0)
						print("[whomesh] ", nd.get_path(), " ", nd.get_class(), " ", ab, " ", mt)
		if "--tourariq" in OS.get_cmdline_user_args():     # ariq yaqindan, har fasl uchun (131, 132)
			var be := -1
			var bdd := INF
			for e5 in g.edges_near(p, 250.0):
				var c5: int = city.road_cls(e5)
				if c5 >= 3 and c5 <= 5 and float(g.e_sw[e5]) > 0.0 and float(g.e_len[e5]) > 50.0 and not g.e_out(e5):
					var mp5: Vector2 = RoadGraph.sample(g.e_pts[e5], float(g.e_len[e5]) * 0.5)[0]
					if mp5.distance_to(p) < bdd:
						bdd = mp5.distance_to(p)
						be = e5
			if be >= 0:
				var sp5: Array = RoadGraph.sample(g.e_pts[be], float(g.e_len[be]) * 0.5)
				var d5: Vector2 = sp5[1]
				var r5 := Vector2(-d5.y, d5.x)
				var sd5 := 1.0 if (be % 2) == 0 or city.road_cls(be) > 3 else -1.0
				var a5: Vector2 = sp5[0] + r5 * sd5 * (float(g.carriage_width(be)) / 2.0 + float(g.e_sw[be]) + 0.47)
				var A3 := Vector3(a5.x, 0, a5.y)
				var D3 := Vector3(d5.x, 0, d5.y)
				var R3 := Vector3(r5.x, 0, r5.y) * sd5
				views = []
				for sn in ["Bahor", "Yoz", "Kuz", "Qish"]:
					views.append(["ariq_" + sn, A3 - D3 * 0.9 - R3 * 0.3 + Vector3(0, 1.4, 0), A3 + D3 * 0.9, sn])
				views.append(["ariq_uzoq", A3 - D3 * 6.0 - R3 * 2.5 + Vector3(0, 1.7, 0), A3 + D3 * 10.0, "Yoz"])
				print("[tour] ariq edge ", be, " at ", a5)
		if "--tourslope" in OS.get_cmdline_user_args() and pi == 0:   # relyef: eng tik ko'cha (pastdan, yondan) + Chorsudan sharqqa
			var best := -1; var bs := 0.0
			var pr = city.get("play_rect")
			for e7 in g.e_pts.size():
				var l7: PackedVector2Array = g.e_pts[e7]
				if l7.size() < 2 or (pr is Rect2 and not (pr as Rect2).has_point(l7[0])):
					continue
				var a7 := l7[0]; var b7 := l7[l7.size() - 1]
				var L7 := a7.distance_to(b7)
				if L7 < 90.0 or L7 < 0.85 * g._plen(l7):   # uzun va deyarli to'g'ri
					continue
				var s7 := absf(Terrain.at(b7) - Terrain.at(a7)) / L7
				if s7 > bs:
					bs = s7; best = e7
			if best >= 0:
				var l8: PackedVector2Array = g.e_pts[best]
				var lo := l8[0]; var hi := l8[l8.size() - 1]
				if Terrain.at(lo) > Terrain.at(hi):
					var t8 := lo; lo = hi; hi = t8
				var d8 := (hi - lo).normalized(); var n8 := Vector2(-d8.y, d8.x)
				var mid := (lo + hi) * 0.5
				var Lo3 := Vector3(lo.x, 0, lo.y); var Hi3 := Vector3(hi.x, 0, hi.y); var D8 := Vector3(d8.x, 0, d8.y)
				var N8 := Vector3(n8.x, 0, n8.y); var M3 := Vector3(mid.x, 0, mid.y)
				views = [["tik_pastdan", Lo3 - D8 * 25.0 + Vector3(0, 1.4, 0), Hi3 + Vector3(0, 1.0, 0)],
					["tik_yondan", M3 + N8 * 90.0 + Vector3(0, 1.5, 0), M3 + Vector3(0, 1.0, 0)],
					["chorsu_sharqqa", Vector3(4097, 2.5, 928), Vector3(2400, 0, 1600)]]
				print("[tour] slope edge %d %.1f%% lo %s hi %s dh %.1f" % [best, bs * 100.0, lo, hi, Terrain.at(hi) - Terrain.at(lo)])
		if "--tourjunc" in OS.get_cmdline_user_args():     # eng yaqin 3+ tarmoqli chorraha: yuqoridan va haydovchi ko'zidan (118)
			var bj := Vector2(INF, INF)
			for j6 in city.doc["junctions"]:
				var n6: int = int(j6["n"])
				if n6 < 0 or g.node_edges[n6].size() < 3:
					continue
				var q6: Vector2 = g.node_pos[n6]
				if q6.distance_to(p) < bj.distance_to(p):
					bj = q6
			if bj.x != INF:
				var J3 := Vector3(bj.x, 0, bj.y)
				views = [["chorraha_yuqori", J3 + Vector3(0.1, 22, 6), J3], ["chorraha_yaqin", J3 + Vector3(7, 2.2, 9), J3],
					["chorraha_past", J3 + Vector3(-5, 5, -8), J3]]
				print("[tour] junc ", bj)
		for ta in OS.get_cmdline_user_args():     # --tourtop=S : S metrli to'g'ri tepadan ortografik kadr (yo'l aniqligi)
			if String(ta).begins_with("--tourtop="):
				var P7 := Vector3(p.x, 0, p.y)
				views = [["tepa", P7 + Vector3(0, 45, 0.001), P7, float(String(ta).get_slice("=", 1))]]
		var fc_seen := {}     # har turdan eng yomoni bittadan, 4 tagacha
		for fr in (fc_bad if "--floatviews" in OS.get_cmdline_user_args() else []):
			if fc_seen.size() >= 4 or fc_seen.has(fr[1]) or not (fr[1] as String).contains(OS.get_environment("FCKIND")):
				continue
			fc_seen[fr[1]] = true
			var F3: Vector3 = fr[2]
			F3.y -= Terrain.h(F3.x, F3.z) if Terrain.on else 0.0     # ko'rinishlarga yer balandligi keyin qo'shiladi
			print("[floatcheck] ko'rinish havoda_%d: %s %s" % [fc_seen.size(), fr[1], fr[2]])
			views.append(["havoda_%d" % fc_seen.size(), F3 + Vector3(3.0, 1.4, 2.5), F3 + Vector3(0, 0.4, 0)])
		if look.x != INF:
			var L3 := Vector3(look.x, 0, look.y)
			views.append(["look", L3 + Vector3(9, 4, 7), L3])
			views.append(["lookfar", L3 + Vector3(0.1, 30, 8), L3])
			views.append(["lookup", L3 + Vector3(16, 2.5, 13), L3 + Vector3(0, 5.5, 0)])     # baland narsa (shit, ustun)
		for v in views:
			if v.size() == 4 and v[3] is String:
				city.set_ariq_season(v[3])
			if String(v[0]).begins_with("hud"):
				var lp: Vector2 = v[3]
				var dv2: Vector2 = v[4]
				main.car.reset_to(Vector3(lp.x, 0, lp.y), atan2(dv2.x, dv2.y))
				main.free_cam = false
				main.hud.visible = true
				for f2 in 40:
					await get_tree().process_frame
				await main._shot("/tmp/tour/%02d_%s_%s.png" % [pi, nm, v[0]])
				main.hud.visible = false
				main.free_cam = true
				continue
			# relyef: kamera va nishon balandligi o'sha joydagi yer ustidan
			var cp: Vector3 = v[1]; var tp: Vector3 = v[2]
			cp.y += Terrain.h(cp.x, cp.z); tp.y += Terrain.h(tp.x, tp.z)
			cam.global_position = cp
			cam.look_at(tp, Vector3.UP)
			if v.size() == 4 and (v[3] is float):
				cam.rotation = Vector3(-PI / 2.0, PI, 0.0)   # to'g'ri pastga, shimol (+Z) tepada, sharq (-X) o'ngda
				cam.projection = Camera3D.PROJECTION_ORTHOGONAL
				cam.size = v[3]
				cam.far = 1000.0
			for f in 4:
				await get_tree().process_frame
			if city.has_method("update_lamps"):     # tungi kadr: haqiqiy chiroqlar kamera atrofida (o'yinchi yonida emas)
				city.update_lamps(cp, main.max_lights)
				await get_tree().process_frame
			await main._shot("/tmp/tour/%02d_%s_%s.png" % [pi, nm, v[0]])
			var tri := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
			var dc := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			print("[tour] render %02d %s tri=%d draws=%d" % [pi, v[0], tri, dc])
		if "--tourmap" in OS.get_cmdline_user_args():     # M xarita: shu joyga markazlangan, yaqinlashtirilgan
			main.free_cam = false
			main.hud.visible = true
			main.hud.toggle_bigmap()
			main.hud.bigmap.pan = pts[pi][1]
			main.hud.bigmap.zoom = 3.0
			main.hud.bigmap.queue_redraw()
			for f3 in 40:
				await get_tree().process_frame
			await main._shot("/tmp/tour/%02d_%s_xarita.png" % [pi, nm])
			main.hud.toggle_bigmap()
			main.hud.visible = false
			main.free_cam = true
		idx.store_line("%02d %s p=%s edge=%d %s lanes=%d+%d tiles=%d yo'ldagi_daraxt=%d" % [pi, nm, p, e, g.e_name[e], g.e_f[e], g.e_bk[e], city.tiles.size(), bad])
		idx.flush()
		print("[tour] ", pi, " ", nm)
	idx.close()
	get_tree().quit()


## Kamera nuqtasi: nishondan 16 yo'nalishdan birini tanlaydi, nur binoga urilmasin.
func _clear_cam(T: Vector3, a: Vector2, dist: float, h: float) -> Vector3:
	var space := get_viewport().world_3d.direct_space_state
	var base := atan2(a.y, a.x) + 0.9
	var best := T + Vector3(0, h + dist, 0)
	for i in 16:
		var ang := base + float(i) * TAU / 16.0
		var c := T + Vector3(cos(ang) * dist, h, sin(ang) * dist)
		var q := PhysicsRayQueryParameters3D.create(T + Vector3(0, 1.2, 0), c)
		var q2 := PhysicsRayQueryParameters3D.create(c, c + Vector3(0, -h - 1.0, 0))
		var hit := space.intersect_ray(q)
		var down := space.intersect_ray(q2)
		if hit.is_empty() and (down.is_empty() or float(down["position"].y) < 0.6):
			return c
	return best


func _tri() -> Vector2i:
	for f in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return Vector2i(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))


func _perf_round(tag: String, main: Node) -> void:
	var base: Vector2i = await _tri()
	print("[perf] ", tag, " jami tri=", base.x, " draws=", base.y)
	var groups := {}
	var stack: Array[Node] = [main]
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		for ch in nd.get_children():
			stack.append(ch)
		if nd is GeometryInstance3D and (nd as GeometryInstance3D).visible:
			var gi := nd as GeometryInstance3D
			var key := ""
			if gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh != null and (gi as MultiMeshInstance3D).multimesh.mesh != null:
				key = "MM:" + str((gi as MultiMeshInstance3D).multimesh.mesh.resource_name) + ":" + str(gi.material_override.resource_name if gi.material_override else "")
				key = "MM " + String(gi.get_parent().name).substr(0, 5) + " " + str((gi as MultiMeshInstance3D).multimesh.mesh.get_class()) + " n=" + str(int((gi as MultiMeshInstance3D).multimesh.instance_count / 100) * 100)
			else:
				key = String(gi.get_parent().name).substr(0, 8) + "/" + gi.get_class()
			if gi.get_parent().name.begins_with("tile_"):
				key = "tile/" + gi.get_class() + ("/shadow" if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF else "")
			if not groups.has(key):
				groups[key] = []
			groups[key].append(gi)
	var res := []
	for k in groups:
		for gi in groups[k]:
			(gi as GeometryInstance3D).visible = false
		var t: Vector2i = await _tri()
		for gi in groups[k]:
			(gi as GeometryInstance3D).visible = true
		res.append([base.x - t.x, base.y - t.y, k, (groups[k] as Array).size()])
	res.sort_custom(func(a, b): return a[0] > b[0])
	for r in res.slice(0, 25):
		print("[perf] ", tag, " -", r[0], " tri  -", r[1], " draws  ", r[2], " x", r[3])


## Yo'l xatolari: har qirraning trotuar o'rta chizig'i bo'ylab 3 m da nuqta, boshqa qirraning qatnov
## qismiga tushsa xato. Natija: 30 m kataklar bo'yicha guruhlangan, eng ko'p xatoli joylar avval.
## 38: joy atrofidagi 150 m dagi har MultiMesh nusxasining pastki nuqtasini yer bilan solishtiradi. Yer = nusxa
## yonidan (0.7 m, 4 tomonda) pastga nur, mediana (o'z kollayderiga tegmasin). >0.6 m baland = havoda, >0.25 m
## past = ko'milgan (nur narsaning pastidan 1.2 m yuqoridan: tepadagi tom/shox hisobga kirmaydi). Tashlab ketiladi:
## devor/tomga osilganlar (1.2 m ichida tik yuza), tekis panellar, birlik kub/silindr bo'laklari, ko'prik ostidagi o'zan.
## Hisobot /tmp/tour/floatcheck_<joy>.txt; --floatviews har turdan eng yomonining kadrini oladi.
var fc_facade := RegEx.create_from_string("^[a-z]{1,2}[0-9]_")
func _floatcheck(city, p: Vector2, nm: String) -> Array:
	var space: PhysicsDirectSpaceState3D = city.get_world_3d().direct_space_state
	var out: Array = []
	var per := {}
	var mx := {}
	var n := 0
	var stack: Array = [city]
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		for ch in nd.get_children():
			stack.append(ch)
		if not (nd is MultiMeshInstance3D):
			continue
		var mmi := nd as MultiMeshInstance3D
		if mmi.has_meta("qa_waterline"):
			continue     # qamish suv bo'yida, suv sathida turadi: qirg'oq yeri ostida ko'rinadi, atayin
		var mm := mmi.multimesh
		if mm == null or mm.mesh == null or mm.instance_count == 0:
			continue
		var ab := mm.mesh.get_aabb()
		if ab.size.y < 0.3 or ab.size.x > 12.0 or ab.size.z > 12.0:
			continue     # tekis narsalar (dog', chiziq) va katta bloklar emas
		if minf(ab.size.x, ab.size.z) < 0.06:
			continue     # tekis panel (e'lon qog'ozi, narvon, shit yuzasi): biror narsaga yopishgan
		if mm.mesh.resource_name == "" and is_equal_approx(ab.size.y, 1.0) and ab.size.x <= 1.0 and ab.size.z <= 1.0:
			continue     # birlik kub/silindr: belgi va ustun bo'laklari, joyi o'z skripti bilan
		var kind := mm.mesh.resource_name if mm.mesh.resource_name != "" else String(mm.mesh.resource_path).get_file()
		if kind.begins_with("svetofor"):
			continue     # svetofor boshi ustun/konsolga osilgan (ustun kollayderi yo'q)
		if fc_facade.search(kind) != null:
			continue     # bino fasad bo'laklari (deraza, balkon): devorga osilgan, yerga tegmaydi
		if kind == "":
			kind = "%s/%.1fx%.1fx%.1f" % [String(mmi.get_parent().name), ab.size.x, ab.size.y, ab.size.z]
		for i in mm.instance_count:
			var t: Transform3D = mmi.global_transform * mm.get_instance_transform(i)
			var o := t.origin
			if Vector2(o.x, o.z).distance_to(p) > 150.0 or t.basis.get_scale().y < 0.05:
				continue
			var base := (t * ab).position.y     # dunyodagi pastki chet (aylantirilgan bo'laklar ham)
			if base > o.y + 0.05:
				base = o.y     # kit bo'lagi origin dan yuqorida (shit, traversa): yerga origin tegadi
			var wall := false     # devorga/tomga osilgan narsa (gaz quvuri, hisoblagich, narvon) yerga tegmaydi
			for dv in [Vector3(1.2, 0, 0), Vector3(-1.2, 0, 0), Vector3(0, 0, 1.2), Vector3(0, 0, -1.2)]:
				var wq := PhysicsRayQueryParameters3D.create(Vector3(o.x, base + 0.3, o.z), Vector3(o.x, base + 0.3, o.z) + dv)
				var wh: Dictionary = space.intersect_ray(wq)
				if not wh.is_empty() and absf((wh["normal"] as Vector3).y) < 0.5:
					wall = true
					break
			if wall:
				continue
			var hs: Array = []
			var hc := ""
			for dv in [Vector3(0.7, 0, 0), Vector3(-0.7, 0, 0), Vector3(0, 0, 0.7), Vector3(0, 0, -0.7)]:
				var q := PhysicsRayQueryParameters3D.create(Vector3(o.x, base, o.z) + dv + Vector3(0, 1.2, 0), Vector3(o.x, base, o.z) + dv - Vector3(0, 3.0, 0))
				var h: Dictionary = space.intersect_ray(q)
				if not h.is_empty():
					hs.append((h["position"] as Vector3).y)
					hc = String((h["collider"] as Node).get_path()).get_slice("/", 4) + "/" + String((h["collider"] as Node).name)
			if hs.size() < 2:
				continue
			hs.sort()
			var gy: float = hs[hs.size() / 2]
			n += 1
			var T0: float = Terrain.h(o.x, o.z) if Terrain.on else 0.0
			if gy < T0 - 0.4:
				continue     # ostida ariq/kanal o'zani: ko'prik ustidagi narsa (ko'prik kollayderi yo'q)
			# ko'rinadigan sath: kollayder faqat yer va binolarda; yo'l (Y_ROAD) va trotuar (Y_WALK) koddan
			var T: float = Terrain.h(o.x, o.z) if Terrain.on else 0.0
			var top := maxf(gy, T + city.Y_AREA + 0.03)
			var bot := gy
			if city._tree_on_road(Vector2(o.x, o.z), true):
				top = maxf(gy, T + city.Y_WALK)
				bot = minf(gy, T + city.Y_ROAD - 0.05)
			if Terrain.on:     # qiyalikda quti eng past burchagiga o'tiradi: ko'milganlikni o'sha burchakdagi yerdan o'lchaymiz, markazdan emas
				var wb: AABB = t * ab
				for cx in [wb.position.x, wb.end.x]:
					for cz in [wb.position.z, wb.end.z]:
						bot = minf(bot, Terrain.h(cx, cz))
			var dz := 0.0
			var tag := ""
			if base > top + 0.6:     # 0.6: past to'siqli gulzorlar (kollayderi yo'q) ~0.5 m
				tag = "havoda"; dz = base - top
			elif base < bot - 0.25:
				tag = "komilgan"; dz = bot - base
			if tag != "":
				var key := tag + " " + kind
				per[key] = int(per.get(key, 0)) + 1
				mx[key] = maxf(float(mx.get(key, 0.0)), dz)
				out.append([dz, key, o, hc])
	out.sort_custom(func(a, b): return a[0] > b[0])
	var fo := FileAccess.open("/tmp/tour/floatcheck_%s.txt" % nm, FileAccess.WRITE)
	fo.store_line("tekshirildi %d, xato %d" % [n, out.size()])
	for k in per:
		fo.store_line("%5d  max %.2f m  %s" % [per[k], mx[k], k])
	for r in out.slice(0, 60):
		fo.store_line("%.2f m  %s  %s  %s" % [r[0], r[1], r[2], r[3]])
	fo.close()
	print("[floatcheck] ", nm, " checked=", n, " bad=", out.size(), " ", per)
	return out


func _roadcheck(city, g) -> Array:
	var cells := {}
	var total := 0
	var checked := 0
	# yo'l turi bo'yicha (140): [qirralar, metr, tekshirilgan, xato]; Shayxontohurda tashqaridagi qirralar sanalmaydi
	var by_cls := {}
	var trees_bad := 0
	for e in g.e_len.size():
		if g.e_out(e):
			continue
		var ck0: int = city.road_cls(e)
		if not by_cls.has(ck0):
			by_cls[ck0] = [0, 0.0, 0, 0]
		by_cls[ck0][0] += 1
		by_cls[ck0][1] += float(g.e_len[e])
		var sw: float = g.e_sw[e]
		if sw <= 0.0:
			continue
		var cw: float = g.carriage_width(e)
		var line: PackedVector2Array = g.e_pts[e]
		var s0: float = g.e_cut[e].x
		var s1: float = float(g.e_len[e]) - g.e_cut[e].y
		if s1 - s0 < 1.0:
			continue
		var cl: PackedVector2Array = city._sub(line, s0, s1)
		for side in [1.0, -1.0]:
			var P := RoadGraph.offset_line(cl, side * (cw / 2.0 + sw * 0.5))
			var runs: Array = [Vector2(0, s1 - s0)] if "--rawcheck" in OS.get_cmdline_user_args() else city._walk_runs(cl, side * (cw / 2.0 + sw * 0.5), side * (cw / 2.0 + 0.1), side * (cw / 2.0 + sw), e)
			var d := 1.5
			while d < s1 - s0 - 1.5:
				var inrun := false
				for r in runs:
					if d >= (r as Vector2).x and d <= (r as Vector2).y:
						inrun = true
				if not inrun:
					d += 3.0
					continue
				var q: Vector2 = RoadGraph.sample(P, d)[0]
				checked += 1
				by_cls[ck0][2] += 1
				if city._tree_on_road(q, false, e):
					total += 1
					by_cls[ck0][3] += 1
					var ck := Vector2i(floori(q.x / 30.0), floori(q.y / 30.0))
					if not cells.has(ck):
						cells[ck] = [0, q, String(g.e_name[e])]
					cells[ck][0] += 1
				d += 3.0
	var arr: Array = cells.values()
	arr.sort_custom(func(a, b): return a[0] > b[0])
	var fo := FileAccess.open("/tmp/tour/roadcheck.txt", FileAccess.WRITE)
	fo.store_line("trotuar nuqtalari: %d, qatnov qismida: %d (%.2f%%), joylar: %d" % [checked, total, 100.0 * total / maxf(checked, 1), arr.size()])
	for tp in city.tree_points:
		if city.play_rect.has_point(tp) and city._tree_on_road(tp, false):
			trees_bad += 1
	fo.store_line("daraxtlar qatnov qismida: %d / %d" % [trees_bad, city.tree_points.size()])
	var names := {0: "umumiy", 1: "hovli yo'li", 2: "tor ko'cha", 3: "mahalla", 4: "o'rta ko'cha", 5: "prospekt", 6: "beton plita", 7: "tosh yo'l"}
	fo.store_line("yo'l turi | qirralar | km | trotuar nuqtalari | xato | xato %")
	var ks: Array = by_cls.keys()
	ks.sort()
	for k in ks:
		var b: Array = by_cls[k]
		fo.store_line("%s | %d | %.1f | %d | %d | %.2f%%" % [names.get(k, str(k)), b[0], b[1] / 1000.0, b[2], b[3], 100.0 * b[3] / maxf(b[2], 1)])
	for c in arr.slice(0, 60):
		fo.store_line("%d nuqta  %s  %s" % [c[0], c[1], c[2]])
	fo.close()
	print("[roadcheck] checked=", checked, " bad=", total, " places=", arr.size())
	return arr


## --tourbirds: boshlanish joyi atrofidagi qush to'dalari (kaptar, chumchuq) yaqindan, so'ng o'yinchi
## yaqinlashganda uchib ketishi.
## --tourbus: avtobus API sinovi: bekatga avtobus chaqirish, kelishi, minish, 2 bekatdan keyin tushish + rasmlar.
func _bus_test() -> void:
	var cam: Camera3D = main.get_viewport().get_camera_3d()
	var bs = main.city.buses
	print("[bus] lines ", bs.stats if bs else "YO'Q")
	if bs == null:
		get_tree().quit()
		return
	var near: Array = bs.stops_near(Vector2(4097, 928), 600.0)
	print("[bus] stops near Chorsu ", near.size(), " first ", near[0] if not near.is_empty() else {})
	var st: Dictionary = near[0]
	var sp: Vector2 = st["p"]
	if main.mode == "car":
		main._exit_car()
	await get_tree().process_frame
	main.foot.global_position = Vector3(sp.x + 1.0, 0.4, sp.y + 1.0)
	for fr in 30:
		await get_tree().process_frame
	var res := {"arr": false, "alight": false}
	var bus: Node3D = bs.request_bus(sp, String(st["refs"][0]))
	print("[bus] requested ", bus, " ref ", st["refs"][0])
	bs.arrived.connect(func(b, p, nm):
		print("[bus] arrived ", b.name, " at ", nm, " ", p)
		if b == bus and p.distance_to(sp) < 40.0:
			res["arr"] = true)
	bs.player_alighted.connect(func(p, nm):
		print("[bus] alighted at ", nm, " ", p)
		res["alight"] = true)
	bs.fare.connect(func(b, amt): print("[bus] fare ", amt))
	Engine.time_scale = 3.0
	var t := 0.0
	while not res["arr"] and t < 120.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	Engine.time_scale = 1.0
	print("[bus] arrived=", res["arr"], " after ", t, " s real, bus at ", bus.global_position)
	main.free_cam = true
	main.hud.visible = false
	var bp := bus.global_position
	var fz := bus.global_transform.basis.z
	var rx := -bus.global_transform.basis.x
	cam.global_position = bp + fz * 9.0 + rx * 6.0 + Vector3(0, 1.7, 0)
	cam.look_at(bp + Vector3(0, 1.4, 0), Vector3.UP)
	for fr in 10:
		await get_tree().process_frame
	await main._shot("/tmp/tour/bus_bekatda.png")
	var ok: bool = bs.board_player(bus)
	print("[bus] board ", ok, " riding ", bs.riding)
	var stops: Array = bs._dict(bus)["line"]["stops"]
	var ni: int = bs._dict(bus)["next"]
	var tgt: Dictionary = stops[mini(ni + 1, stops.size() - 1)]
	bs.ride_to(bus, tgt["p"])
	print("[bus] ride to ", tgt["name"], " next stop name ", bs.next_stop_name())
	for fr in 20:
		await get_tree().process_frame
	var ci := bus.find_child("cam_inside", true, false) as Node3D
	cam.global_position = ci.global_position
	cam.look_at(ci.global_position + bus.global_transform.basis.z * 5.0 - Vector3(0, 0.2, 0), Vector3.UP)
	await main._shot("/tmp/tour/bus_ichida.png")
	cam.global_position = bus.global_position + bus.global_transform.basis.z * -16.0 + Vector3(0, 4.0, 0) + rx * 4.0
	cam.look_at(bus.global_position + Vector3(0, 1.5, 0), Vector3.UP)
	await main._shot("/tmp/tour/bus_yolda.png")
	var bd: Dictionary = bs._dict(bus)
	bd["s"] = maxf(float(bd["s"]), float(tgt["s"]) - 80.0)    # bulut sekin: oxirgi 80 m ni haydab o'tamiz
	Engine.time_scale = 3.0
	t = 0.0
	var fr_n := 0
	while not res["alight"] and fr_n < 450:   # bulutda kadr ~2 s, delta 0.3 bilan cheklangan
		await get_tree().process_frame
		t += get_process_delta_time()
		fr_n += 1
	Engine.time_scale = 1.0
	print("[bus] alight=", res["alight"], " t=", t, " foot ", main.foot.global_position, " riding ", bs.riding, " active ", bs.active.size())
	get_tree().quit()


func _bird_shots() -> void:
	var cam: Camera3D = main.get_viewport().get_camera_3d()
	main.free_cam = true
	main.hud.visible = false
	var sp: Vector2 = main.city.spawn
	main.car.reset_to(Vector3(sp.x, 0.5, sp.y), 0.0)
	for fr in 40:
		await get_tree().process_frame
	var b = main.city.birds
	print("[tour] birds ", b.stats)
	var fl: Array = (b._flocks as Array).duplicate()
	fl.sort_custom(func(a, c): return (a["c"] as Vector2).distance_to(sp) < (c["c"] as Vector2).distance_to(sp))
	var idx := FileAccess.open("/tmp/tour/index.txt", FileAccess.WRITE)
	var n := 0
	var seen := {}
	for f in fl:
		if n >= 4 or int(seen.get(f["kind"], 0)) >= 2 or int(f["state"]) != 0:
			continue
		seen[f["kind"]] = int(seen.get(f["kind"], 0)) + 1
		var c: Vector2 = f["c"]
		var away := (c - sp).normalized() if c.distance_to(sp) > 1.0 else Vector2(1, 0)
		main.car.reset_to(Vector3(c.x + away.x * 25.0, 0.5, c.y + away.y * 25.0), 0.0)
		for fr in 10:
			await get_tree().process_frame
		var k := 1.0 if f["kind"] == "kaptar" else 0.55
		var c3 := Vector3(c.x, 0.3, c.y)
		# kamera uzoqda (qushlar cho'chimasin), tor ko'rish burchagi bilan yaqinlashtiriladi
		var fov0 := cam.fov
		cam.fov = 14.0 * k + 4.0
		cam.global_position = c3 + Vector3(9.0, 2.2, 6.0)
		cam.look_at(c3 + Vector3(0, -0.15, 0), Vector3.UP)
		for fr in 8:
			await get_tree().process_frame
		var b0: Dictionary = f["birds"][0]
		print("[tour] flock ", f["id"], " state=", f["state"], " b0=", b0["p"], " cam=", cam.global_position, " focus=", main.city.focus, " vis=", (b._mm[f["kind"]] as MultiMesh).visible_instance_count)
		var fn := "/tmp/tour/b%02d_%s_yerda.png" % [n, f["kind"]]
		await main._shot(fn)
		idx.store_line("%s at %s crumbs=%d" % [fn, c, (f["crumbs"] as Array).size()])
		cam.global_position = c3 + Vector3(1.5, 1.6, 1.0)
		for fr in 3:
			await get_tree().process_frame
		cam.fov = 40.0
		cam.global_position = c3 + Vector3(7.0, 1.8, 5.0)
		cam.look_at(c3 + Vector3(0, 1.0, 0), Vector3.UP)
		for fr in 2:
			await get_tree().process_frame
		fn = "/tmp/tour/b%02d_%s_uchdi.png" % [n, f["kind"]]
		await main._shot(fn)
		idx.store_line(fn)
		cam.fov = fov0
		n += 1
	idx.close()
	print("[tour] bird shots ", n)
	get_tree().quit()


## --tourkiosk: o'yin boshlanadigan joyga eng yaqin kiosklar (har turdan bittadan), ko'cha darajasida
## old, yon va orqa tomondan. Eski versiyada ham ishlaydi (Label3D farzandi bor decor tugunlari).
func _kiosk_shots() -> void:
	var cam: Camera3D = main.get_viewport().get_camera_3d()
	main.free_cam = true
	main.hud.visible = false
	var sp: Vector2 = main.city.spawn
	var ks: Array = []
	for n in main.decor.get_children():
		for c in n.get_children():
			if c is Label3D:
				ks.append(n)
				break
	ks.sort_custom(func(a, b): return Vector2(a.global_position.x, a.global_position.z).distance_to(sp) < Vector2(b.global_position.x, b.global_position.z).distance_to(sp))
	var seen := {}
	var idx := FileAccess.open("/tmp/tour/index.txt", FileAccess.WRITE)
	var shot := 0
	for k in ks:
		var kn: Node3D = k
		var kind := String(kn.get_meta("kiosk_kind", "eski_%d" % shot))
		if seen.has(kind) or shot >= 6:
			continue
		seen[kind] = true
		var f: Vector3 = kn.global_transform.basis.z
		var r: Vector3 = kn.global_transform.basis.x
		var c: Vector3 = kn.global_position + Vector3(0, 1.3, 0)
		var views := [["old", c + f * 5.5 + Vector3(0, 0.4, 0)], ["yon", c + f * 4.2 + r * 3.6 + Vector3(0, 0.3, 0)], ["orqa", c - f * 5.0 + r * 1.5 + Vector3(0, 0.4, 0)]]
		main.car.reset_to(kn.global_position + f * 30.0, 0.0)
		for fr in 30:
			await get_tree().process_frame
		for v in views:
			cam.global_position = v[1]
			cam.look_at(c, Vector3.UP)
			for fr in 6:
				await get_tree().process_frame
			var fn := "/tmp/tour/k%02d_%s_%s.png" % [shot, kind, v[0]]
			await main._shot(fn)
			idx.store_line("%s at %s" % [fn, kn.global_position])
		shot += 1
	idx.close()
	print("[tour] kiosk shots ", shot)
	get_tree().quit()


## --tourbumps: road_bump_at (CPU) shader chizgan chuqur/lyuk ustiga tushadimi: qizil/ko'k nuqta + yuqoridan kadr.
func _bump_shots() -> void:
	var cam: Camera3D = main.get_viewport().get_camera_3d()
	var city = main.city
	main.free_cam = true
	main.hud.visible = false
	var found: Array = []
	for c: Vector2 in [Vector2(1289, 3160), Vector2(3216, 2932), Vector2(1850, 3000), Vector2(2600, 2400)]:
		var x := c.x - 60.0
		while x < c.x + 60.0 and found.size() < 400:
			var z := c.y - 60.0
			while z < c.y + 60.0:
				var k: int = city.road_bump_at(Vector2(x, z))
				if k > 0:
					found.append([Vector2(x, z), k])
				z += 0.3
			x += 0.3
	print("[bumps] found ", found.size())
	var mr := StandardMaterial3D.new(); mr.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mr.albedo_color = Color(1, 0, 0)
	var mb := StandardMaterial3D.new(); mb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; mb.albedo_color = Color(0, 0.5, 1)
	var sm := SphereMesh.new(); sm.radius = 0.035; sm.height = 0.07
	for f in (found if not "--bumpclean" in OS.get_cmdline_user_args() else []):
		var mi := MeshInstance3D.new(); mi.mesh = sm
		mi.material_override = mr if f[1] == 1 else mb
		main.add_child(mi)
		mi.global_position = Vector3(f[0].x, 0.12, f[0].y)
	# har turdan bir nechta: kadr markazi
	var picks: Array = []
	for want in [1, 2]:
		var last := Vector2(INF, INF)
		for f in found:
			if f[1] == want and (f[0] as Vector2).distance_to(last) > 20.0 and picks.size() < (3 if want == 1 else 6):
				picks.append(f); last = f[0]
	var i := 0
	for f in picks:
		var p: Vector2 = f[0]
		main.car.reset_to(Vector3(p.x + 40, 0.5, p.y + 40), 0.0)
		cam.global_position = Vector3(p.x, 4.5, p.y + 0.01)
		cam.look_at(Vector3(p.x, 0.0, p.y), Vector3(0, 0, -1))
		for fr in 12:
			await get_tree().process_frame
		await main._shot("/tmp/tour/bump_%d_%s.png" % [i, "chuqur" if f[1] == 1 else "lyuk"])
		i += 1
		if f[1] == 2 and i == picks.size() - 1:      # oxirgi lyuk: yaqindan, yozuv ko'rinsin
			cam.global_position = Vector3(p.x + 0.9, 1.1, p.y + 0.9)
			cam.look_at(Vector3(p.x, 0.0, p.y), Vector3.UP)
			for fr in 8:
				await get_tree().process_frame
			await main._shot("/tmp/tour/bump_lyuk_yaqin.png")
	get_tree().quit()
