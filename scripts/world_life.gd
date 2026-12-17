extends Node3D
const SpikeLog = preload("res://scripts/spike_log.gd")
## Shahar hayoti: tirbandlik soatlari, fasllar, ko'cha hayvonlari, tasodifiy voqealar, yo'l ta'miri,
## avariyadan keyin YPX va tez yordam, svet o'chishi, bekatlardagi sotuvchilar, guvohlar.
## Ro'yxat: 45, 58, 70, 230, 279, 280, 285, 286, 356, 357.

const CarFactory = preload("res://scripts/car_factory.gd")
const Chilonzor = preload("res://scripts/chilonzor.gd")
const UI = preload("res://scripts/ui_kit.gd")
const Humanoid = preload("res://scripts/humanoid.gd")

var main
var animals: Array = []        # {node, dir, t, dog, legs}
var carts: Array[Vector2] = [] # somsa aravachalari
var works: Array = []          # yo'l ta'miri tugunlari
var event_node: Node3D = null  # tasodifiy voqea
var event_kind := ""
var event_pos := Vector3.ZERO
var _event_t := 90.0
var _scene: Array = []         # avariya joyidagi mashinalar {node, t}
var _outage_t := 0.0
var _witness_t := -1.0
var _season_day := -1
var _works_day := -1
var _rng := RandomNumberGenerator.new()
var _qu_t := 0.0

func setup(m) -> void:
	main = m
	_rng.seed = 4242
	_build_animals()
	_build_carts()

# ---------- tirbandlik (45) ----------

## Transport tezligi koeffitsienti: ertalab va kechqurun tirbandlik, tunda bo'sh.
func rush_k() -> float:
	var h: float = main.state.hour
	if (h > 7.8 and h < 9.6) or (h > 17.5 and h < 19.6):
		return 0.45
	if main.places and main.places.matchday():
		return 0.55
	if h > 23.0 or h < 5.5:
		return 1.25
	return 1.0

# ---------- fasllar (356, 357) ----------

func season() -> String:
	return season_of(int(main.state.day))

## O'yin kuni -> fasl (har fasl 10 kun).
static func season_of(day: int) -> String:
	return ["Bahor", "Yoz", "Kuz", "Qish"][posmod(day - 1, 40) / 10]

func _update_season() -> void:
	var s := season()
	var tint: Color = {"Bahor": Color(1.08, 1.0, 1.02), "Yoz": Color(1, 1, 1), "Kuz": Color(1.55, 0.95, 0.35), "Qish": Color(0.75, 0.72, 0.65)}[s]
	if main.city.has_method("set_season"):     # osm_city da yo'q (eski test shahri uchun)
		main.city.set_season(tint)
	if main.peds != null and main.peds.has_method("reseason") and Humanoid.season != s:
		main.peds.reseason(s)
	if main.city.has_method("set_ariq_season"):
		main.city.set_ariq_season(s)

# ---------- hayvonlar (58) ----------

func _animal(dog: bool) -> Node3D:
	var n := Node3D.new()
	var col: Color = [Color(0.55, 0.42, 0.28), Color(0.2, 0.18, 0.16), Color(0.85, 0.82, 0.75), Color(0.65, 0.45, 0.2)][_rng.randi() % 4]
	var m := CarFactory.mat(col, 0.9)
	var L := 0.75 if dog else 0.42
	var H := 0.42 if dog else 0.22
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.15 if dog else 0.09
	cap.height = L
	cap.radial_segments = 8
	cap.rings = 2
	body.mesh = cap
	body.rotation.x = PI / 2.0
	body.position = Vector3(0, H + 0.05, 0)
	body.material_override = m
	n.add_child(body)
	var head := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.12 if dog else 0.075
	sp.height = sp.radius * 2.0
	sp.radial_segments = 8
	sp.rings = 4
	head.mesh = sp
	head.material_override = m
	head.position = Vector3(0, H + 0.2, L * 0.55)
	n.add_child(head)
	var legs := []
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var lp := Node3D.new()
			lp.position = Vector3(sx * (0.08 if dog else 0.05), H, sz * L * 0.3)
			var leg := MeshInstance3D.new()
			var lc := CylinderMesh.new()
			lc.top_radius = 0.03 if dog else 0.02
			lc.bottom_radius = lc.top_radius
			lc.height = H
			lc.radial_segments = 6
			leg.mesh = lc
			leg.material_override = m
			leg.position.y = -H / 2.0
			lp.add_child(leg)
			n.add_child(lp)
			legs.append(lp)
	var tail := MeshInstance3D.new()
	var tc := CylinderMesh.new()
	tc.top_radius = 0.01
	tc.bottom_radius = 0.025
	tc.height = 0.3 if dog else 0.25
	tc.radial_segments = 5
	tail.mesh = tc
	tail.material_override = m
	tail.position = Vector3(0, H + 0.18, -L * 0.55)
	tail.rotation.x = -0.7
	n.add_child(tail)
	n.set_meta("legs", legs)
	return n

func _build_animals() -> void:
	var o: Vector2 = Chilonzor.ORIGIN
	var spots: Array[Vector2] = []
	for i in 7:
		spots.append(o + Vector2(_rng.randf_range(40, 200), _rng.randf_range(40, 200)))
	for pk in main.city.parks:
		for i in 3:
			spots.append(pk[0] + Vector2(_rng.randf_range(-30, 30), _rng.randf_range(-30, 30)))
	for i in spots.size():
		var dog := i % 3 != 2
		var n := _animal(dog)
		add_child(n)
		n.position = Vector3(spots[i].x, 0, spots[i].y)
		animals.append({"node": n, "home": spots[i], "dir": _rng.randf() * TAU, "t": _rng.randf_range(1, 5), "dog": dog, "phase": 0.0, "moving": false})

func _animals(delta: float) -> void:
	var pp: Vector3 = main.player_pos()
	for a in animals:
		var n: Node3D = a["node"]
		var d2: float = n.position.distance_squared_to(pp)
		n.visible = d2 < 140.0 * 140.0
		if not n.visible:
			continue
		a["t"] = float(a["t"]) - delta
		if float(a["t"]) <= 0.0:
			a["t"] = _rng.randf_range(2.0, 6.0)
			a["moving"] = _rng.randf() < 0.6
			a["dir"] = _rng.randf() * TAU
			# uydan uzoqlashsa qaytadi
			var hv: Vector2 = a["home"] - Vector2(n.position.x, n.position.z)
			if hv.length() > 25.0:
				a["dir"] = atan2(hv.x, hv.y)
			# itlar kechasi piyoda o'yinchiga ergashadi va "huradi"
			if a["dog"] and main.mode == "foot" and d2 < 15.0 * 15.0 and (main.state.hour > 21.0 or main.state.hour < 5.0):
				a["dir"] = atan2(pp.x - n.position.x, pp.z - n.position.z)
				a["moving"] = true
				if _rng.randf() < 0.3 and main.snd:
					main.snd.at("dog_bark", n.position + Vector3(0, 0.5, 0), 0.0, 8.0, 120.0)
		var legs: Array = n.get_meta("legs")
		if a["moving"]:
			var sp := 1.2 if a["dog"] else 0.7
			var f := Vector3(sin(a["dir"]), 0, cos(a["dir"]))
			n.position += f * sp * delta
			n.rotation.y = a["dir"]
			a["phase"] = float(a["phase"]) + delta * 9.0
			for i in 4:
				(legs[i] as Node3D).rotation.x = sin(float(a["phase"]) + (PI if i % 3 == 0 else 0.0)) * 0.5
		else:
			for l in legs:
				(l as Node3D).rotation.x = 0.0

# ---------- sotuvchilar (286) ----------

func _build_carts() -> void:
	var c = main.city
	var wood: StandardMaterial3D = c.m(Color(0.55, 0.36, 0.2), 0.8)
	var white: StandardMaterial3D = c.m(Color(0.95, 0.94, 0.9), 0.5)
	var stops: Array = c.bus_stops
	for i in range(0, stops.size(), 5):
		var p: Vector2 = stops[i] + Vector2(4.5, 0)
		carts.append(p)
		var base := Vector3(p.x, 0, p.y)
		c.box(base + Vector3(0, 0.85, 0), Vector3(1.4, 0.7, 0.8), wood, true)
		c.box(base + Vector3(0, 1.3, 0), Vector3(1.3, 0.2, 0.7), white, false)
		for sx in [-0.6, 0.6]:
			c.cyl(base + Vector3(sx, 1.85, 0), 0.02, 0.02, 1.0, wood, null, 6)
		c.box(base + Vector3(0, 2.38, 0), Vector3(1.8, 0.06, 1.2), c.m(Color(0.85, 0.2, 0.15), 0.7), false)
		var lbl := Label3D.new()
		lbl.text = "SOMSA"
		lbl.font_size = 64
		lbl.pixel_size = 0.006
		lbl.modulate = Color(1, 0.95, 0.8)
		lbl.outline_size = 10
		lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		lbl.position = base + Vector3(0, 2.7, 0)
		lbl.visibility_range_end = 80.0
		c.add_child(lbl)
		var seller := Humanoid.random_person(Color(0.95, 0.95, 0.95))
		add_child(seller)
		seller.position = base + Vector3(0, 0, -0.9)

# ---------- somsa navbati (shahar detali 59) ----------
## Aravacha oldida navbat: tushlikda (12-14) uzun, kechasi yo'q. O'yinchi E bosganda oxiriga turadi,
## oldidagilar birin-ketin somsa olib ketadi, keyin do'kon ochiladi.
var _queues := {}        # cart index -> {nodes: Array, hour: int}
var _q_cart := -1        # o'yinchi turgan navbat
var _q_t := 0.0

func _queue_len(h: float) -> int:
	if h >= 12.0 and h < 14.0:
		return 4 + (_rng.randi() % 2)
	if h >= 7.0 and h < 10.0:
		return 2
	if h >= 10.0 and h < 20.0:
		return 1 + (_rng.randi() % 2)
	return 0

func _queue_pos(i: int, k: int) -> Vector3:
	var c: Vector2 = carts[i]
	return Vector3(c.x, 0, c.y) + Vector3(0, 0, 1.4 + k * 0.85)

func _update_queues() -> void:
	var pp: Vector3 = main.player_pos()
	var h: int = int(main.state.hour)
	for i in carts.size():
		var c: Vector2 = carts[i]
		var near := Vector2(pp.x, pp.z).distance_to(c) < 70.0
		var q: Dictionary = _queues.get(i, {})
		if not near:
			if not q.is_empty() and i != _q_cart:
				for n in q["nodes"]:
					(n as Node3D).queue_free()
				_queues.erase(i)
			continue
		if q.is_empty() or (int(q["hour"]) != h and i != _q_cart):
			if not q.is_empty():
				for n in q["nodes"]:
					(n as Node3D).queue_free()
			var nodes: Array = []
			for k in _queue_len(float(main.state.hour)):
				var person := Humanoid.random_person()
				add_child(person)
				person.position = _queue_pos(i, k) + Vector3(_rng.randf_range(-0.15, 0.15), 0, 0)
				person.rotation.y = PI
				Humanoid.play(person, ["M_Idle", "M_Phone", "M_Bored", "M_LookAround"][_rng.randi() % 4])
				nodes.append(person)
			_queues[i] = {"nodes": nodes, "hour": h}

func _queue_interact() -> bool:
	if main.mode != "foot" or _q_cart >= 0:
		return false
	var pp: Vector3 = main.player_pos()
	for i in carts.size():
		if Vector2(pp.x, pp.z).distance_to(carts[i]) < 3.2 and _queues.has(i):
			var nodes: Array = _queues[i]["nodes"]
			if nodes.is_empty():
				return false
			_q_cart = i
			_q_t = 3.5
			main.hud.toast("Navbatga turdingiz: oldingizda %d kishi" % nodes.size(), UI.NEON)
			main.hud.overhear("Navbatdagi", ["Oxirgi kim? Men sizdan keyin.", "Somsa issiq ekan, kutsa arziydi!", "Tushlikda doim shunaqa navbat."][_rng.randi() % 3])
			return true
	return false

func _queue_step(delta: float) -> void:
	if _q_cart < 0:
		return
	var pp: Vector3 = main.player_pos()
	var nodes: Array = _queues.get(_q_cart, {}).get("nodes", [])
	if Vector2(pp.x, pp.z).distance_to(carts[_q_cart]) > 4.0 + nodes.size() * 0.9:
		main.hud.toast("Navbatdan chiqdingiz", Color(0.85, 0.85, 0.85))
		_q_cart = -1
		return
	_q_t -= delta
	if _q_t > 0.0:
		return
	if nodes.is_empty():
		_q_cart = -1
		main.menus.open_shop("somsa")
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	_q_t = 3.5
	# oldingi xaridor somsa olib ketadi, qolganlar bir qadam oldinga
	var first: Node3D = nodes.pop_front()
	Humanoid.play(first, "M_Thanks" if Humanoid.has_anim(first, "M_Thanks") else "Walk")
	var tw := first.create_tween()
	tw.tween_interval(0.8)
	tw.tween_property(first, "position", first.position + Vector3(6, 0, 4), 4.0)
	tw.tween_callback(first.queue_free)
	for k in nodes.size():
		(nodes[k] as Node3D).position = _queue_pos(_q_cart, k)
	if nodes.size() > 0:
		main.hud.toast("Navbat: oldingizda %d kishi" % nodes.size(), Color(0.85, 0.85, 0.85))

## Navbat bo'lsa somsa uchun avval navbatga turiladi.
func cart_queue_busy(p: Vector3) -> bool:
	for i in carts.size():
		if Vector2(p.x, p.z).distance_to(carts[i]) < 3.2 and _queues.has(i):
			return not (_queues[i]["nodes"] as Array).is_empty()
	return false

## Yaqinda aravacha bo'lsa: somsa do'koni ochiladi.
func near_cart(p: Vector3) -> bool:
	for c in carts:
		if Vector2(p.x, p.z).distance_to(c) < 3.2:
			return true
	return false

# ---------- yo'l ta'miri (279) ----------

func _road_works() -> void:
	for w in works:
		(w as Node).queue_free()
	works.clear()
	var c = main.city
	var cone_m: StandardMaterial3D = c.m(Color(1, 0.45, 0.08), 0.6)
	var bar_m: StandardMaterial3D = c.m(Color(0.95, 0.9, 0.85), 0.6)
	var r := RandomNumberGenerator.new()
	r.seed = int(main.state.day) * 31
	for i in 3:
		var g: float = [-240.0, 240.0, -480.0, 480.0][r.randi() % 4]
		var a := r.randf_range(-400, 400)
		if absf(fmod(absf(a), 240.0)) < 30.0:
			a += 60.0
		var along_x := r.randf() < 0.5
		var root := Node3D.new()
		c.add_child(root)
		works.append(root)
		# yo'lning chetki qismi (tashqi bo'lak)
		var base := Vector3(a, 0, g + 8.5) if along_x else Vector3(g - 8.5, 0, a)
		root.position = base
		root.rotation.y = PI / 2.0 if along_x else 0.0
		if main.real_map:
			var sp: Array = main.random_road_spot(r, 1500.0, "lane")
			root.position = Vector3(sp[0].x, 0, sp[0].y)
			root.rotation.y = atan2(sp[1].x, sp[1].y)
		for k in 7:
			c.cyl(Vector3(0, 0.35, -9.0 + k * 3.0), 0.04, 0.2, 0.7, cone_m, root, 10)
		c.box(Vector3(0, 0.6, -10.5), Vector3(2.6, 1.0, 0.15), bar_m, false, root)
		c.box(Vector3(0.6, 0.4, 0), Vector3(1.6, 0.8, 4.0), c.m(Color(0.3, 0.3, 0.32), 0.9), false, root)
		var lb := Label3D.new()
		lb.text = "TA'MIR ISHLARI"
		lb.font_size = 56
		lb.pixel_size = 0.006
		lb.modulate = Color(1, 0.8, 0.2)
		lb.outline_size = 10
		lb.position = Vector3(0, 1.5, -10.6)
		lb.rotation.y = PI
		lb.visibility_range_end = 120.0
		root.add_child(lb)

# ---------- tasodifiy voqealar (70) ----------

func _spawn_event() -> void:
	var pp: Vector3 = main.player_pos()
	var id: int = main.nav.nearest(Vector2(pp.x, pp.z) + Vector2(_rng.randf_range(-120, 120), _rng.randf_range(-120, 120)))
	var np: Vector2 = main.nav.pos[id]
	event_pos = Vector3(np.x + 11.0, 0, np.y + 11.0)
	event_node = Node3D.new()
	add_child(event_node)
	event_node.position = event_pos
	if _rng.randf() < 0.5:
		event_kind = "wallet"
		var w := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.22, 0.04, 0.12)
		w.mesh = b
		var m := CarFactory.glow(Color(0.9, 0.7, 0.2), 1.5)
		w.material_override = m
		w.position.y = 0.05
		event_node.add_child(w)
		main.hud.toast("Yo'lda nimadir yaltirayapti...", Color(0.95, 0.8, 0.4))
	else:
		event_kind = "breakdown"
		var sp: Dictionary = CarFactory.SPECS[_rng.randi() % CarFactory.CARS].duplicate()
		var car := CarFactory.build(sp)
		car.rotation.y = 0.3
		event_node.add_child(car)
		var drv := Humanoid.random_person()
		drv.position = Vector3(1.6, 0, 1.4)
		event_node.add_child(drv)
		main.hud.toast("Yaqinda mashina buzilib qolgan: haydovchi yordam so'rayapti", UI.CYAN)
	main.set_waypoint(Vector2(event_pos.x, event_pos.z))

func _clear_event() -> void:
	if event_node:
		event_node.queue_free()
	event_node = null
	event_kind = ""

## E bosilganda: voqea yaqinida bo'lsa bajariladi.
func interact() -> bool:
	if _queue_interact():
		return true
	if event_kind == "" or main.player_pos().distance_to(event_pos) > 4.0:
		return false
	var st = main.state
	if event_kind == "wallet":
		var sum := int(main.econ.price(_rng.randi_range(80, 400) * 1000))
		st.add_money(sum, "Sovg'a: topilgan hamyon")
		if _rng.randf() < 0.5:
			st.rep = int(st.rep) - 1
			main.hud.toast("Hamyonda %s so'm bor edi. Egasi topilmadi..." % UI.fmt(sum), Color(0.95, 0.8, 0.4))
		else:
			st.rep = int(st.rep) + 2
			st.message("Noma'lum raqam", "Hamyonimni topganingiz uchun rahmat! Pulni sizga sovg'a qilaman.")
			main.hud.toast("Hamyon egasi minnatdor: +%s so'm" % UI.fmt(sum), UI.NEON)
	else:
		var r := int(main.econ.price(120000))
		st.add_money(r, "Yordam uchun rahmat")
		st.rep = int(st.rep) + 3
		main.hud.toast("Mashinani o't oldirdingiz! Rahmat: +%s so'm, obro' +3" % UI.fmt(r), UI.NEON)
	_clear_event()
	main.waypoint = null
	main._refresh_target()
	return true

func prompt(p: Vector3) -> String:
	if event_kind != "" and p.distance_to(event_pos) < 4.0:
		return "E: " + ("hamyonni olish" if event_kind == "wallet" else "yordam berish")
	return ""

# ---------- avariya joyi (280) va guvohlar (230) ----------

func on_crash(strength: float) -> void:
	if strength < 10.0 or not _scene.is_empty() or (main.crash != null and main.crash.active()):
		return   # boshqa mashina bilan avariyada crash_scene.gd o'z YPX sahnasini o'ynaydi
	var pp: Vector3 = main.car.position
	var side: Vector3 = main.car.global_transform.basis.x
	for k in 2:
		var extra := "police" if k == 0 else "ambulance"
		var sp: Dictionary = CarFactory.SPECS[0 if k == 0 else 3].duplicate()
		sp["col"] = Color(0.97, 0.97, 0.97)
		var n := CarFactory.build(sp, false, extra)
		add_child(n)
		n.position = pp + side * (5.0 + k * 0.5) + main.car.forward() * (k * 7.0 - 3.5)
		n.rotation.y = main.car.heading
		_scene.append({"node": n, "t": 50.0})
	main.hud.toast("Avariya joyiga YPX va tez yordam keldi", UI.CYAN)

func witness() -> void:
	# piyodani urgan, militsiya ko'rmagan bo'lsa: 6 soniyadan keyin guvohlar qo'ng'iroq qiladi
	if main.police.wanted == 0:
		_witness_t = 6.0

func _process(delta: float) -> void:
	SpikeLog.begin("world_life:p")
	_sl_process(delta)
	SpikeLog.end()

func _sl_process(delta: float) -> void:
	if main == null or not main.running:
		return
	var st = main.state
	if _season_day != st.day:
		_season_day = st.day
		_update_season()
	if _works_day != st.day:
		_works_day = st.day
		_road_works()
	_animals(delta)
	_queue_step(delta)
	_qu_t -= delta
	if _qu_t <= 0.0:
		_qu_t = 2.0
		_update_queues()
	# voqealar
	_event_t -= delta
	if _event_t <= 0.0:
		_event_t = _rng.randf_range(150.0, 260.0)
		if event_kind == "" and not main.jobs.active() and main.police.wanted == 0:
			_spawn_event()
	elif event_kind != "" and main.player_pos().distance_to(event_pos) > 400.0:
		_clear_event()
	# avariya joyi
	var on := fmod(Time.get_ticks_msec() / 1000.0, 0.5) < 0.25
	for s in _scene.duplicate():
		s["t"] = float(s["t"]) - delta
		var n: Node3D = s["node"]
		if n.has_meta("siren"):
			var mats: Array = n.get_meta("siren")
			(mats[0] as StandardMaterial3D).emission_energy_multiplier = 6.0 if on else 0.0
			(mats[1] as StandardMaterial3D).emission_energy_multiplier = 0.0 if on else 6.0
		if float(s["t"]) <= 0.0:
			n.queue_free()
			_scene.erase(s)
	# guvohlar
	if _witness_t > 0.0:
		_witness_t -= delta
		if _witness_t <= 0.0:
			main.police.violation("Guvohlar 102 ga qo'ng'iroq qildi", 1, 0, true)
	# svet o'chishi (285): kechasi ba'zan Chilonzorda 2 daqiqa
	if main.city.get("chil") == null:
		pass   # Shayxontohur rejimida Chilonzor bloki yo'q
	elif _outage_t > 0.0:
		_outage_t -= delta
		if _outage_t <= 0.0:
			main.city.chil.outage = false
			main.city.chil.set_night(main.nt)
			main.hud.toast("Chilonzorda svet qaytdi", UI.NEON)
	elif main.nt > 0.6 and _rng.randf() < delta / 900.0:
		_outage_t = 120.0
		main.city.chil.outage = true
		main.city.chil.set_night(main.nt)
		main.hud.toast("Chilonzorda svet o'chdi!", Color(1, 0.75, 0.3))
		st.message("Hududiy elektr tarmoqlari", "Chilonzor tumanida avariya: elektr 2 soat ichida tiklanadi.")
