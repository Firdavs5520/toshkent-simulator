extends Node
## Mashinasiz safar testi: uydan DXM ga yo'l rejasi -> GPS bekatga -> №5 keladi -> minish, to'lash,
## "To'xtash" -> rejadagi bekatda tushish -> qolgan yo'l piyoda. `godot --path . -- --transittest`
## (xvfb bilan rasmlar /tmp/transit_N.png). Natija: "TRANSIT RESULT OK|FAIL".

var main

func _p(a) -> void:
	print("TRANSIT ", a)

func run(m) -> void:
	main = m
	main.start_game(3, true)
	main.state.tut = 5
	main.state.hour = 9.0
	main.state.money = 50000
	main._update_env(true)
	if main.mode == "car":
		main._exit_car()
	await get_tree().create_timer(2.0).timeout
	var c = main.city
	var T = main.transport
	var bs = c.buses
	var shots := DisplayServer.get_name() != "headless"
	if shots:
		# shortcut: dasturiy GL da odamlar/mashinalar kadrni 3 s ga cho'zadi; rasm uchun o'chiriladi
		for n in [main.traffic, main.peds]:
			if n is Node:
				n.process_mode = Node.PROCESS_MODE_DISABLED
				if n is Node3D:
					n.visible = false
	var home: Vector2 = c.real_pois["home"]
	var dxm: Vector2 = c.real_pois["dxm"]
	main.foot.global_position = Vector3(home.x, c.Y_WALK + 0.3, home.y)
	main.foot.reset_physics_interpolation()
	main.set_target(dxm, "Davlat xizmatlari markazi", Color(1, 0.8, 0.3))
	var ok := true
	var t := 0.0
	while T.plan.is_empty() and t < 6.0:
		await get_tree().create_timer(0.5).timeout
		t += 0.5
	_p("plan " + (T.TP.summary(T.plan) if not T.plan.is_empty() else "YO'Q") + " secs " + str(T.plan.get("secs")) + " guide " + str(main.transit_guide))
	_p("top " + str(main.hud.top_info()))
	var bl: Dictionary = T.plan_bus_leg()
	if bl.is_empty():
		_p("RESULT FAIL (reja yo'q)")
		get_tree().quit()
		return
	ok = ok and main.transit_guide != null and (main.transit_guide as Vector2).distance_to(bl["from"]) < 1.0
	await get_tree().create_timer(1.5).timeout
	var r_end: Vector2 = main.route[main.route.size() - 1] if main.route.size() > 1 else Vector2.INF
	_p("gps ends %s m from boarding stop" % r_end.distance_to(bl["from"]))
	ok = ok and r_end.distance_to(bl["from"]) < 40.0
	# bekatga yetib keldik
	var sp: Vector2 = bl["from"]
	main.foot.global_position = Vector3(sp.x + 1.5, c.Y_WALK + 0.3, sp.y + 1.5)
	main.foot.reset_physics_interpolation()
	T._plan_t = 0.0
	await get_tree().create_timer(0.5).timeout
	_p("at stop top " + str(main.hud.top_info()) + " req " + str(T._plan_req))
	Engine.time_scale = 4.0
	var bus: Node3D = null
	t = 0.0
	while bus == null and t < 160.0:
		await get_tree().create_timer(1.0).timeout
		t += 1.0
		main.foot.global_position = Vector3(sp.x + 1.5, c.Y_WALK + 0.3, sp.y + 1.5)
		if shots:
			for k in 8:
				bs._sl_process(0.3)
		for b in bs.active:
			if b["state"] == "dwell" and String(b["line"]["ref"]) == String(bl["ref"]) and Vector2(b["node"].global_position.x, b["node"].global_position.z).distance_to(sp) < 30.0:
				bus = b["node"]
	_p("bus №%s at stop=%s after %d s" % [bl["ref"], bus != null, int(t)])
	if bus == null:
		_p("RESULT FAIL (avtobus kelmadi)")
		get_tree().quit()
		return
	var bd: Dictionary = bs._dict(bus)
	var door: Node3D = null
	for d in bd["doors"]:
		if float(d[2]) > 0.0:
			door = d[0]
	main.foot.global_position = door.global_position - bus.global_transform.basis.x.normalized() * 1.4
	main.foot.global_position.y = c.Y_WALK + 0.3
	while float(bd["door"]) < 0.6:
		await get_tree().process_frame
	Engine.time_scale = 1.0
	if shots:
		main.free_cam = true
		var cam: Camera3D = main.cam
		cam.global_position = main.foot.global_position - bus.global_transform.basis.x.normalized() * 6.0 + Vector3(0, 2.0, 0) - bus.global_transform.basis.z * 4.0
		cam.look_at(door.global_position + Vector3(0, 1.0, 0), Vector3.UP)
		await get_tree().create_timer(0.3).timeout
		await main._shot("/tmp/transit_1_bekat.png")
		main.free_cam = false
	_p("door prompt: " + T.prompt(main.foot.global_position))
	var m0 := int(main.state.money)
	_p("board " + str(T.interact()) + " riding " + str(bs.riding != null) + " seq " + T.bseq.kind + " seat " + str(T.bseq.seat))
	var sq: Array = []
	var shot_i := 0
	while T.bseq.busy():
		await get_tree().process_frame
		var a: Node3D = T.bseq.actor
		if a != null and (sq.is_empty() or sq[sq.size() - 1][0] != T.bseq.keys[T.bseq.ki]["anim"]):
			sq.append([T.bseq.keys[T.bseq.ki]["anim"], snapped(a.position, Vector3(0.01, 0.01, 0.01))])
			if shots and shot_i < 4:
				await main._shot("/tmp/transit_2_chiqish_%d.png" % shot_i)
				shot_i += 1
	_p("board seq " + str(sq) + " paid " + str(m0 - int(main.state.money)) + " cam_seat " + str(bus.find_child("cam_seat", false, false) != null) + " bus state " + str(bs._dict(bus).get("state")))
	ok = ok and m0 - int(main.state.money) == 2000 and bus.find_child("cam_seat", false, false) != null
	if shots:
		await get_tree().create_timer(1.0).timeout
		await main._shot("/tmp/transit_2_ichida.png")
	Engine.time_scale = 4.0
	var alighted := [false, ""]
	bs.player_alighted.connect(func(_p2, nm): alighted[0] = true; alighted[1] = nm)
	var pressed := false
	t = 0.0
	while not alighted[0] and t < 500.0:
		await get_tree().create_timer(1.0).timeout
		t += 1.0
		if shots:
			for k in 8:
				bs._sl_process(0.3)
		if not pressed and bs.riding != null and bs._dict(bus).get("state") == "drive" and T._next_is_dest(bs, bl["to"]):
			pressed = true
			_p("stop button: " + T.prompt(main.foot.global_position) + " -> " + str(T.interact()))
	Engine.time_scale = 1.0
	_p("alight seq busy " + str(T.bseq.busy()) + " foot visible " + str(main.foot.visible))
	shot_i = 0
	var sq2: Array = []
	while T.bseq.busy():
		await get_tree().process_frame
		var a: Node3D = T.bseq.actor
		if a != null and (sq2.is_empty() or sq2[sq2.size() - 1][0] != T.bseq.keys[T.bseq.ki]["anim"] + str(T.bseq.keys[T.bseq.ki]["cam"])):
			sq2.append([T.bseq.keys[T.bseq.ki]["anim"] + str(T.bseq.keys[T.bseq.ki]["cam"]), snapped(a.position, Vector3(0.01, 0.01, 0.01))])
			if shots and shot_i < 4:
				await main._shot("/tmp/transit_3_tushish_%d.png" % shot_i)
				shot_i += 1
	_p("alight seq " + str(sq2) + " foot visible " + str(main.foot.visible) + " bus " + str(bs._dict(bus).get("state")))
	ok = ok and main.foot.visible
	var fp := Vector2(main.foot.global_position.x, main.foot.global_position.z)
	_p("alighted=%s at %s (plan %s) d_stop %.1f d_dxm %.1f" % [alighted[0], alighted[1], bl["alight_name"], fp.distance_to(bl["to"]), fp.distance_to(dxm)])
	ok = ok and pressed and alighted[0] and fp.distance_to(bl["to"]) < 25.0
	T._plan_t = 0.0
	await get_tree().create_timer(0.6).timeout
	_p("after: plan " + str(T.plan.get("kind", "piyoda")) + " guide " + str(main.transit_guide) + " top " + str(main.hud.top_info()))
	ok = ok and T.plan.is_empty() and main.transit_guide == null
	if shots:
		main.free_cam = true
		main.cam.global_position = main.foot.global_position + Vector3(4, 2.2, 4)
		main.cam.look_at(main.foot.global_position + Vector3(0, 1.0, 0), Vector3.UP)
		await get_tree().create_timer(0.3).timeout
		await main._shot("/tmp/transit_3_tushdi.png")
	_p("RESULT " + ("OK" if ok else "FAIL"))
	get_tree().quit()
