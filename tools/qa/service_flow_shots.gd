extends RefCounted
## Sartarosh, kiyim do'koni, sport zal jarayonlarini o'yin ichida suratga oladi (service_flows.gd).
## Ishga tushirish: godot --path . -- --flowshots  (PREVIEW=1 bo'lsa yuqori sifat). Rasmlar /tmp/flow_*.png.

static func _w(m, t: float) -> void:
	await m.get_tree().create_timer(t).timeout

static func run(m) -> void:
	var Hero = preload("res://scripts/hero.gd")
	m.start_game(2, true)
	if OS.get_environment("PREVIEW") != "":
		m.settings.data["quality"] = 3
		m.settings.apply()
	m.interiors.no_auto_enter = true
	m.state.hero = Hero.default_hero()
	m.foot.set_hero(m.state.hero)
	m.state.money = 3000000
	m.state.energy = 100.0
	m.state.hour = 12.0
	m._update_env(true)
	var it = m.interiors
	var only := OS.get_environment("FLOW_ONLY")
	# --- sartarosh
	if only == "" or only == "sartarosh":
		await _barber(m, it)
	# --- kiyim
	m._place_on_foot(m.city.poi_nodes.get("kiyim", Vector3.ZERO) + Vector3(2, 0.3, 0))
	it.enter("kiyim")
	await _w(m, 1.5)
	m.foot.position = it.origin + Vector3(it.flow.w / 2.0 - 0.8, 0.1, it.flow.d - 3.2)
	m.foot.reset_physics_interpolation()
	m._snap_camera()
	await _w(m, 0.8)
	await m._shot("/tmp/flow_6_kiyinish_xonasi.png")
	it.flow.cabin_enter()
	await _w(m, 1.5)
	m.menus._fit_try["hero"]["top"] = "kurtka"
	m.menus._fit_apply()
	m.menus._refresh()
	await _w(m, 0.8)
	await m._shot("/tmp/flow_7_kiyib_korish.png")
	m.menus._fit_pay = {"hero": (m.menus._fit_try["hero"] as Dictionary).duplicate(true), "cost": m.menus._fit_cost()}
	m.menus._close()
	await _w(m, 1.5)
	m.foot.position = it.origin + Vector3(0, 0.1, float(it.ROOMS["kiyim"]["d"]) - 3.6)
	m.foot.reset_physics_interpolation()
	m._snap_camera()
	it._talk("kiyim")
	await _w(m, 0.8)
	await m._shot("/tmp/flow_8_kiyim_kassa.png")
	await _w(m, 1.2)
	it.leave_now()
	await _w(m, 1.0)
	# --- sport
	m._place_on_foot(m.city.poi_nodes.get("sport", Vector3.ZERO) + Vector3(2, 0.3, 0))
	it.enter("sport")
	await _w(m, 1.5)
	m.foot.position = it.origin + Vector3(0, 0.1, float(it.ROOMS["sport"]["d"]) - 3.6)
	m.foot.reset_physics_interpolation()
	m._snap_camera()
	it._talk("sport")
	await _w(m, 0.8)
	await m._shot("/tmp/flow_9_murabbiyga_tolov.png")
	await _w(m, 1.0)
	m.foot.position = it.origin + Vector3(it.flow.w / 2.0 - 1.3, 0.1, 3.3)
	m.foot.reset_physics_interpolation()
	it.flow.exercise("lift")
	await _w(m, 2.0)
	await m._shot("/tmp/flow_10_gantel.png")
	await _w(m, 3.0)
	m.foot.position = it.origin + Vector3(-it.flow.w / 2.0 + 2.4, 0.1, it.flow.d - 2.0)
	m.foot.reset_physics_interpolation()
	it.flow.exercise("bag")
	await _w(m, 2.0)
	await m._shot("/tmp/flow_11_qop.png")
	await _w(m, 3.0)
	print("FLOWSHOTS DONE stage=", it.flow.svc if it.flow else {})

static func _barber(m, it) -> void:
	m._place_on_foot(m.city.poi_nodes.get("sartarosh", Vector3.ZERO) + Vector3(2, 0.3, 0))
	it.enter("sartarosh")
	await _w(m, 1.5)
	it._talk("sartarosh")
	await _w(m, 0.6)
	await m._shot("/tmp/flow_1_usta_kreslo.png")
	var bs: Dictionary = {}
	for s in it.seats:
		if s["kind"] == "barber":
			bs = s
	it.sit(bs)
	for i in 40:
		if m.menus.barber_order.is_valid():
			break
		await _w(m, 0.25)
	await _w(m, 0.8)
	await m._shot("/tmp/flow_2_turmak_tanlash.png")
	m.menus.barber_order.call("hair", "kirpi", m.econ.price(60000), "Kirpi")
	await _w(m, 1.5)
	await m._shot("/tmp/flow_3_usta_qirqyapti.png")
	await _w(m, 2.4)
	await m._shot("/tmp/flow_4_tayyor.png")
	await _w(m, 3.0)
	var u: Node3D = it.npcs.get("Usta")
	if u:
		m.foot.position = u.global_position + Vector3(0, 0.1, -1.4)
		m.foot.reset_physics_interpolation()
		m._snap_camera()
	it._talk("sartarosh")
	await _w(m, 0.8)
	await m._shot("/tmp/flow_5_kassada_tolov.png")
	await _w(m, 1.2)
	it.leave_now()
	await _w(m, 1.0)
