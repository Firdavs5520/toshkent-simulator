extends Node
## Taksi safari testi: uyda turib TezTaksi chaqiriladi -> taksi yo'ldan keladi -> o'yinchi o'tiradi ->
## yo'l bo'ylab DXM ga boradi -> to'lov -> trotuarga tushadi. `godot --path . -- --taxitest`
## (xvfb bilan rasmlar /tmp/taxi_N.png). Natija: "TAXI RESULT OK|FAIL".

var main

func _p(a) -> void:
	print("TAXI ", a)

func run(m) -> void:
	main = m
	main.start_game(3, true)
	main.state.tut = 5
	main.state.hour = 10.0
	main.state.money = 80000
	main._update_env(true)
	if main.mode == "car":
		main._exit_car()
	await get_tree().create_timer(2.0).timeout
	var c = main.city
	var shots := DisplayServer.get_name() != "headless"
	if shots:
		for n in [main.traffic, main.peds]:
			if n is Node:
				n.process_mode = Node.PROCESS_MODE_DISABLED
				if n is Node3D:
					n.visible = false
	var home: Vector2 = c.real_pois["home"]
	var dxm: Vector2 = c.real_pois["dxm"]
	main.foot.global_position = Vector3(home.x, c.Y_WALK + 0.3, home.y)
	main.foot.reset_physics_interpolation()
	await get_tree().create_timer(1.0).timeout
	var T = main.transport.taxi
	var m0: int = int(main.state.money)
	var ok: bool = T.call_taxi(dxm, 15000, "Ekonom", "Davlat xizmatlari markazi")
	_p("call %s state %s line %.0f m" % [ok, T.state, T.line_len()])
	var seen := {}
	var t := 0.0
	var shot_i := 0
	Engine.time_scale = 1.0 if shots else 4.0
	while t < 400.0 and (T.state != "" and T.state != "leave"):
		await get_tree().process_frame
		t += get_process_delta_time()
		if not seen.has(T.state):
			seen[T.state] = t
			_p("state %s at %.1f s  top: %s" % [T.state, t, main.transport.plan_line()])
			if shots and T.state in ["board", "ride", "drop"]:
				await get_tree().create_timer(0.6 if T.state != "ride" else 3.0).timeout
				await main._shot("/tmp/taxi_%d_%s.png" % [shot_i, T.state])
				shot_i += 1
		if T.state == "ride" and not shots:
			T.fast = true
		if T.state == "come" and shots and t > 3.0 and not seen.has("come_shot"):
			seen["come_shot"] = t
			await main._shot("/tmp/taxi_come.png")
			T.s = maxf(T.s, T.line_len() - 30.0)   # dasturiy GL juda sekin: rasm uchun yo'lni qisqartiramiz
		if T.state == "ride" and shots and seen.has("ride") and not seen.has("ride_skip") and t > float(seen["ride"]) + 4.0:
			seen["ride_skip"] = t
			T.s = maxf(T.s, T.line_len() - 70.0)
		if T.state == "ride" and shots:
			T.fast = true
	Engine.time_scale = 1.0
	await get_tree().create_timer(1.0).timeout
	if shots:
		await main._shot("/tmp/taxi_%d_tushdi.png" % shot_i)
	var fp: Vector3 = main.foot.global_position
	var dd := Vector2(fp.x, fp.z).distance_to(dxm)
	var paid := m0 - int(main.state.money)
	_p("end state '%s' paid %d foot visible %s dist to dxm %.1f m states %s" % [T.state, paid, main.foot.visible, dd, seen.keys()])
	var good: bool = ok and seen.has("board") and seen.has("ride") and seen.has("drop") and paid == 15000 and main.foot.visible and dd < 80.0
	_p("RESULT " + ("OK" if good else "FAIL"))
	get_tree().quit()
