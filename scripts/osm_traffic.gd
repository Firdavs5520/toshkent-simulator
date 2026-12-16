extends Node3D
const SpikeLog = preload("res://scripts/spike_log.gd")
## Haqiqiy xaritada shahar transporti (osm_city.gd + road_graph.gd).
## Mashinalar qator bo'ylab yuradi (o'ng tomonlama), chorrahada boshqa ko'chaga buriladi,
## svetoforning qizilida stop-chiziq oldida to'xtaydi, oldidagi mashina va o'yinchidan masofa saqlaydi.
## O'yinchi atrofida (RADIUS) ma'lum sondagi mashina yashaydi: uzoqlashganlari orqaga, ko'rinmaydigan joyga qaytadi.
## traffic.gd bilan bir xil tashqi API: cars, pos_of, fwd_of, police_near, all_nodes.

const CarFactory = preload("res://scripts/car_factory.gd")
const MeshFlatten = preload("res://scripts/mesh_flatten.gd")
const RoadGraph = preload("res://scripts/road_graph.gd")

const RADIUS := 420.0          # shundan uzoqlashgan mashina qayta joylanadi
const SPAWN_MIN := 140.0
const SPAWN_MAX := 380.0
const TURN_SPEED := 7.0        # m/s chorrahada burilish

var city
var main
var graph
var cars: Array = []
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _spawn_edges: Array = []   # [qirra] rank >= 1


var extra_obstacles: Array = []    # {p: Vector2, f: Vector2, spd: float} (osm_buses.gd beradi)

func setup(c, m, density: float) -> void:
	city = c
	main = m
	graph = c.graph
	_rng.seed = 7
	var colors := [Color(0.96, 0.96, 0.94), Color(0.96, 0.96, 0.94), Color(0.94, 0.94, 0.92), Color(0.63, 0.65, 0.67), Color(0.12, 0.13, 0.14), Color(0.47, 0.51, 0.57), Color(0.55, 0.1, 0.12)]
	var count := int(round(70.0 * density))
	for n in range(1, count + 1):
		var extra := ""
		var spec: Dictionary
		if n % 9 == 3:
			extra = "police"
			spec = CarFactory.SPECS[0].duplicate()
			spec["col"] = Color(0.97, 0.97, 0.97)
		elif n % 17 == 8:
			extra = "wedding"
			spec = CarFactory.SPECS[0].duplicate()
			spec["col"] = Color(0.98, 0.98, 0.97)
		elif n % 13 == 5:
			extra = "ambulance"
			spec = CarFactory.SPECS[3].duplicate()
			spec["col"] = Color(0.98, 0.98, 0.96)
		else:
			spec = CarFactory.SPECS[_rng.randi() % CarFactory.CARS].duplicate()
			if _rng.randf() < 0.8:
				spec["col"] = colors[_rng.randi() % colors.size()]
		var taxi: bool = extra == "" and spec["shape"] != "van" and _rng.randf() < 0.2
		var kind := ""
		if extra == "police" or extra == "ambulance":
			kind = extra
		elif n % 23 == 11:
			kind = "bus"
		elif extra == "" and spec["shape"] != "van":
			var r := _rng.randf()
			if taxi and r < 0.5:
				kind = "taxi"
			elif not taxi and r < 0.1:
				kind = "work"
			elif not taxi and r < 0.62:
				kind = "civil"
		_spawn(spec, taxi, extra, kind)


const SELF_MADE_ONLY := true
const OWN_COLS := [Color(0.96, 0.96, 0.94), Color(0.96, 0.96, 0.94), Color(0.94, 0.94, 0.92), Color(0.63, 0.65, 0.67),
	Color(0.12, 0.13, 0.14), Color(0.47, 0.51, 0.57), Color(0.55, 0.1, 0.12), Color(0.16, 0.25, 0.42), Color(0.78, 0.74, 0.66)]

func _own_col(extra: String) -> Color:
	if extra != "":
		return Color(0.97, 0.97, 0.97)
	return OWN_COLS[_rng.randi() % OWN_COLS.size()]


func _spawn(spec: Dictionary, taxi: bool, extra: String, kind: String) -> void:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	var model: Node3D = null
	var cr := _rng.randf_range(0.8, 1.0)
	# Hozircha faqat o'zimiz yasagan Kobra: internetdan olingan modellar (assets/vehicles, neksus/damoq/...)
	# yo'l harakatida ishlatilmaydi. Politsiya/tez yordam roli (extra) saqlanadi, ko'rinish Kobra.
	# o'zimiz yasagan modellar: Kobra, Neksus, Uchqun, Matis (politsiya/taksi/tez yordam Kobra bo'lib qoladi)
	var own := [0, 0, 0, 1, 1, 2, 4]
	var si: int = 0 if (extra != "" or taxi) else own[_rng.randi() % own.size()]
	spec = CarFactory.SPECS[si].duplicate()
	spec["col"] = _own_col(extra)
	if SELF_MADE_ONLY:
		kind = ""
	if kind != "":
		model = CarFactory.build_traffic(kind, _rng, spec["col"], extra)
	if model != null:
		spec = spec.duplicate()
		spec["L"] = float(model.get_meta("L"))
		spec["W"] = float(model.get_meta("W"))
		if kind == "bus":
			spec["shape"] = "van"
			cr *= 0.8
	else:
		# militsiya patruli ko'rinib tursin: yozuv va tomdagi chiroq (police.gd)
		model = CarFactory.build(spec, taxi, extra if extra == "police" else ("" if SELF_MADE_ONLY else extra))
	# ~120 bo'lakni bir nechta mesh ga birlashtiramiz: har kadr transform hisoblash kamayadi
	# militsiya: yassilanmaydi (kesh boshqa mashinaning sirena materialini berib qo'yadi)
	if extra != "police":
		MeshFlatten.flatten(model)
	body.add_child(model)
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(spec["W"], 1.2, spec["L"])
	cs.shape = b
	cs.position.y = 0.9
	body.add_child(cs)
	add_child(body)
	var style := _rng.randi() % 3 if extra == "" else 1
	cr *= [0.85, 1.0, 1.15][style]
	var c := {"node": body, "model": model, "cs": cs, "cruise_k": cr, "spd": 0.0, "style": style, "extra": extra, "wait": 0.0,
		"spec": spec, "van": spec["shape"] == "van", "pursuit": false,
		# traffic.gd bilan moslik (crime.gd): along o'zgartirilsa mashina boshqa joyga ko'chadi
		"axis_x": true, "dir": 1.0, "along": 0.0, "line": 0.0,
		"e": -1, "fw": true, "lane": 0, "s": 0.0, "pts": PackedVector2Array(), "len": 0.0,
		"turn": [], "ts": 0.0, "tlen": 0.0, "next": [], "p": Vector2.ZERO, "f": Vector2.UP}
	cars.append(c)
	_place(c, true)


## Mashinani o'yinchidan SPAWN_MIN..SPAWN_MAX uzoqlikdagi tasodifiy ko'chaga qo'yish.
var _event_t := 0.0
var _motorcade: Array[Vector2] = []
var _match_near := false
var _stadium := Vector2.ZERO
## Shahar voqealari: to'y kortieji mashinalari joyi va futbol kuni stadion yaqinligi (har 0.3 s).
func _update_events(p2: Vector2) -> void:
	_motorcade.clear()
	for n in get_tree().get_nodes_in_group("motorcade"):
		if n is Node3D and (n as Node3D).is_inside_tree():
			var gp: Vector3 = (n as Node3D).global_position
			if Vector2(gp.x, gp.z).distance_to(p2) < RADIUS:
				_motorcade.append(Vector2(gp.x, gp.z))
	_match_near = false
	var pl = main.get("places") if main != null else null
	if pl != null and pl.has_method("matchday") and pl.matchday():
		_stadium = pl.STADIUM
		_match_near = _stadium.distance_to(p2) < 600.0 + RADIUS


func _place(c: Dictionary, first: bool) -> void:
	var pp: Vector3 = main.player_pos() if main.has_method("player_pos") and main.get("car") != null else Vector3(city.spawn.x, 0, city.spawn.y)
	var p2 := Vector2(pp.x, pp.z)
	var lo := 0.0 if first else SPAWN_MIN
	for attempt in 30:
		var ang := _rng.randf() * TAU
		var r := _rng.randf_range(lo + 20.0, SPAWN_MAX)
		var q := p2 + Vector2(cos(ang), sin(ang)) * r
		# futbol kuni: stadion atrofidagi 600 m ichida mashinalar zich (muxlislar keladi)
		if _match_near and attempt < 20 and _rng.randf() < 0.65:
			var sq: Vector2 = _stadium + Vector2(cos(ang), sin(ang)) * _rng.randf_range(60.0, 600.0)
			var sd := sq.distance_to(p2)
			if sd > lo + 20.0 and sd < RADIUS - 20.0:
				q = sq
		var near: Dictionary = graph.nearest_road(q, 60.0, 1)
		if near.is_empty():
			continue
		var e: int = near["edge"]
		var fw := true
		if graph.e_f[e] == 0:
			fw = false
		elif graph.e_bk[e] > 0 and _rng.randf() < 0.5:
			fw = false
		var lanes: int = graph.e_f[e] if fw else graph.e_bk[e]
		if lanes == 0:
			continue
		_enter_edge(c, e, fw, _rng.randi() % lanes)
		var s0 := float(near["dist"]) if fw else float(graph.e_len[e]) - float(near["dist"])
		c["s"] = clampf(s0, _cut_in(c), maxf(_cut_in(c), float(c["len"]) - _cut_out(c) - 1.0))
		var cp: Vector2 = RoadGraph.sample(c["pts"], c["s"])[0]
		var clash := false
		for o in cars:
			if o != c and o["e"] >= 0 and (o["p"] as Vector2).distance_to(cp) < 12.0:
				clash = true
				break
		if clash:
			continue
		c["spd"] = _cruise(c) * 0.7
		_update_pose(c)
		(c["node"] as Node3D).reset_physics_interpolation()
		return


func _enter_edge(c: Dictionary, e: int, fw: bool, lane: int) -> void:
	c["e"] = e
	c["fw"] = fw
	c["lane"] = lane
	c["pts"] = graph.lane_line(e, fw, lane)
	var L := 0.0
	var pts: PackedVector2Array = c["pts"]
	for i in pts.size() - 1:
		L += pts[i].distance_to(pts[i + 1])
	c["len"] = L
	c["turn"] = []
	c["next"] = []


## Chorraha kesimi (kirish/chiqish tomonda), qator chizig'i bo'yicha.
func _cut_in(c: Dictionary) -> float:
	var cut: Vector2 = graph.e_cut[c["e"]]
	return cut.x if c["fw"] else cut.y


func _cut_out(c: Dictionary) -> float:
	var cut: Vector2 = graph.e_cut[c["e"]]
	return cut.y if c["fw"] else cut.x


func _end_node(c: Dictionary) -> int:
	return graph.e_b[c["e"]] if c["fw"] else graph.e_a[c["e"]]


func _cruise(c: Dictionary) -> float:
	var v: float = graph.e_spd[c["e"]] * float(c["cruise_k"])
	return clampf(v, 6.0, 22.0)


## Keyingi qirrani tanlash: orqaga burilmaslik, xizmat yo'llaridan qochish, katta ko'chalar afzal.
func _choose_next(c: Dictionary) -> void:
	var node := _end_node(c)
	var ex: Array = graph.exits(node, c["e"])
	var best: Array = []
	var wsum := 0.0
	var opts: Array = []
	for x in ex:
		var e: int = x[0]
		if e == c["e"]:
			continue
		var w: float = 0.25 if graph.e_rank[e] == 0 else 1.0 + 0.3 * graph.e_rank[e]
		opts.append([x, w])
		wsum += w
	if opts.is_empty():
		# boshi berk ko'cha: ortga qaytish
		for x in ex:
			best = x
		if best.is_empty():
			var e0: int = c["e"]
			var back: bool = not c["fw"]
			if (graph.e_f[e0] if back else graph.e_bk[e0]) > 0:
				best = [e0, back]
	else:
		var r := _rng.randf() * wsum
		for o in opts:
			r -= o[1]
			if r <= 0.0:
				best = o[0]
				break
		if best.is_empty():
			best = opts[-1][0]
	if best.is_empty():
		c["next"] = []
		return
	var e2: int = best[0]
	var fw2: bool = best[1]
	var lanes: int = graph.e_f[e2] if fw2 else graph.e_bk[e2]
	var lane: int = mini(int(c["lane"]), maxi(lanes - 1, 0))
	c["next"] = [e2, fw2, lane]


## Burilish egri chizig'i (kvadratik Bezier): joriy qator oxiridan keyingi qator boshiga.
func _start_turn(c: Dictionary) -> void:
	var nx: Array = c["next"]
	var e2: int = nx[0]
	var fw2: bool = nx[1]
	var p2: PackedVector2Array = graph.lane_line(e2, fw2, nx[2])
	var L2 := 0.0
	for i in p2.size() - 1:
		L2 += p2[i].distance_to(p2[i + 1])
	var cut2: Vector2 = graph.e_cut[e2]
	var s2 := cut2.x if fw2 else cut2.y
	var a: Vector2 = c["p"]
	var da: Vector2 = c["f"]
	var smp: Array = RoadGraph.sample(p2, minf(s2, L2 * 0.45))
	var b: Vector2 = smp[0]
	var db: Vector2 = smp[1]
	# boshqaruv nuqtasi: ikki yo'nalish chiziqlarining kesishuvi (bo'lmasa o'rtasi)
	var ctrl := (a + b) * 0.5
	var den := da.cross(db)
	if absf(den) > 0.15:
		var t := (b - a).cross(db) / den
		if t > 0.0 and t < 60.0:
			ctrl = a + da * t
	var curve := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		curve.append(a.lerp(ctrl, t).lerp(ctrl.lerp(b, t), t))
	var cl := 0.0
	for i in curve.size() - 1:
		cl += curve[i].distance_to(curve[i + 1])
	c["turn"] = curve
	c["tlen"] = cl
	c["ts"] = 0.0
	c["after"] = [e2, fw2, nx[2], minf(s2, L2 * 0.45)]


func pos_of(c: Dictionary) -> Vector3:
	var p: Vector2 = c["p"]
	return Vector3(p.x, 0, p.y)


func fwd_of(c: Dictionary) -> Vector3:
	var f: Vector2 = c["f"]
	return Vector3(f.x, 0, f.y)


func heading_of(c: Dictionary) -> float:
	var f: Vector2 = c["f"]
	return atan2(f.x, f.y)


func _update_pose(c: Dictionary) -> void:
	var smp: Array
	if not (c["turn"] as PackedVector2Array).is_empty():
		smp = RoadGraph.sample(c["turn"], c["ts"])
	else:
		smp = RoadGraph.sample(c["pts"], c["s"])
	c["p"] = smp[0]
	var d: Vector2 = smp[1]
	# yo'nalish silliq o'zgaradi (burchakdagi siniqlarda sakramaydi)
	c["f"] = (c["f"] as Vector2).lerp(d, 0.35).normalized() if (c["f"] as Vector2).dot(d) > 0.0 else d
	var node: AnimatableBody3D = c["node"]
	node.position = pos_of(c)
	node.rotation.y = atan2((c["f"] as Vector2).x, (c["f"] as Vector2).y)


func _physics_process(delta: float) -> void:
	SpikeLog.begin("osm_traffic:ph")
	_sl_physics_process(delta)
	SpikeLog.end()

func _sl_physics_process(delta: float) -> void:
	if main == null or not main.running:
		return
	_t += delta
	var pp: Vector3 = main.player_pos()
	var p2 := Vector2(pp.x, pp.z)
	_event_t -= delta
	if _event_t <= 0.0:
		_event_t = 0.3
		_update_events(p2)
	var rush: float = main.world.rush_k() if main.get("world") != null else 1.0
	# qo'shni mashinalar uchun to'r (O(n²) o'rniga), 32 m katak
	var grid := {}
	for o in cars:
		var op: Vector2 = o["p"]
		var gk := Vector2i(floori(op.x / 32.0), floori(op.y / 32.0))
		if not grid.has(gk):
			grid[gk] = []
		grid[gk].append(o)
	# avtobuslar (osm_buses.gd) to'siq sifatida: ularning orqasida to'xtaydi
	for o in extra_obstacles:
		var op2: Vector2 = o["p"]
		var gk2 := Vector2i(floori(op2.x / 32.0), floori(op2.y / 32.0))
		if not grid.has(gk2):
			grid[gk2] = []
		grid[gk2].append(o)
	var place_left := 1      # bir kadrda ko'pi bilan bitta mashina qayta joylanadi (kadr sakrashlarisiz)
	var base_d := delta
	var fr := Engine.get_physics_frames()
	var ci := -1
	for c in cars:
		ci += 1
		if c["pursuit"]:
			if bool(c.get("col_off", false)) and is_instance_valid(c["cs"]):
				c["col_off"] = false
				(c["cs"] as CollisionShape3D).set_deferred("disabled", false)
			continue
		# 2026-12-14: 90 m dan narida har 2-, 200 m dan narida har 4-kadrda
		delta = base_d + float(c.get("acc", 0.0))
		var cd2 := (c["p"] as Vector2).distance_squared_to(p2)
		var every := 4 if cd2 > 200.0 * 200.0 else (2 if cd2 > 90.0 * 90.0 else 1)
		if every > 1 and (ci + fr) % every != 0:
			c["acc"] = delta
			continue
		# uzoqdagi mashina to'qnashuv shaklini o'chiradi (fizika dvigateli yengillashadi)
		var far_col := cd2 > 120.0 * 120.0
		if bool(c.get("col_off", false)) != far_col:
			c["col_off"] = far_col
			var csn = c.get("cs")
			if csn != null and is_instance_valid(csn):
				(csn as CollisionShape3D).set_deferred("disabled", far_col)
		c["acc"] = 0.0
		# crime.gd (mashina o'g'irlash) along ni o'zgartiradi: mashina uzoqqa ko'chadi
		if float(c["along"]) != 0.0:
			c["along"] = 0.0
			_place(c, false)
			continue
		if (c["p"] as Vector2).distance_to(p2) > RADIUS and place_left > 0:
			place_left -= 1
			_place(c, false)
			continue
		var in_turn := not (c["turn"] as PackedVector2Array).is_empty()
		var target: float = TURN_SPEED if in_turn else _cruise(c) * rush
		var f: Vector2 = c["f"]
		var mp: Vector2 = c["p"]
		# radar oldida sekinlashadi (radars.gd): ehtiyotkorlar 90 m dan, shoshqaloqlar 35 m dan keskin tormoz bilan
		c["rad_t"] = float(c.get("rad_t", randf() * 0.5)) - delta
		if c["rad_t"] <= 0.0:
			c["rad_t"] = 0.5
			c["rad_v"] = -1.0
			var rd = main.get("radars") if main != null else null
			if rd != null and rd.has_method("slow_limit"):
				c["rad_v"] = float(rd.slow_limit(mp, f, 35.0 if c["style"] == 2 else 90.0))
		if float(c.get("rad_v", -1.0)) > 0.0:
			target = minf(target, float(c["rad_v"]) * (0.92 if c["style"] == 0 else 0.98))
		# oldidagi mashina (yo'nalish konusida)
		var gap_need := 9.0 if c["style"] == 2 else 12.0
		var gc := Vector2i(floori(mp.x / 32.0), floori(mp.y / 32.0))
		var near_cars: Array = []
		for gx in range(-1, 2):
			for gz in range(-1, 2):
				var cell = grid.get(gc + Vector2i(gx, gz))
				if cell != null:
					near_cars.append_array(cell)
		for o in near_cars:
			if o == c:
				continue
			var d: Vector2 = (o["p"] as Vector2) - mp
			var ahead := d.dot(f)
			if ahead <= 0.5 or ahead > 32.0:
				continue
			var lat := absf(d.cross(f))
			if lat > 2.2:
				continue
			if (o["f"] as Vector2).dot(f) < -0.3:
				continue   # qarama-qarshi tomondagi mashina
			if ahead < gap_need:
				target = 0.0
			else:
				target = minf(target, float(o["spd"]) + (ahead - gap_need) * 0.4)
		# to'y kortieji (street_scenes.gd, "motorcade" guruhi): svetoforga bo'ysunmaydi, to'siq sifatida
		for mc in _motorcade:
			var dm: Vector2 = mc - mp
			var am := dm.dot(f)
			if am > 0.0 and am < 22.0 and absf(dm.cross(f)) < 2.6:
				target = minf(target, maxf(0.0, (am - 8.0) * 0.5))
		# o'yinchi
		var dp := p2 - mp
		var ap := dp.dot(f)
		if ap > 0.0 and ap < 16.0 and absf(dp.cross(f)) < 3.0:
			target = 0.0
		if not in_turn:
			var L: float = c["len"]
			var s: float = c["s"]
			var end_s := L - _cut_out(c)
			# chorrahaga yaqinlashganda sekinlashish va svetofor
			var to_end := end_s - s
			var node := _end_node(c)
			if to_end < 40.0:
				if (c["next"] as Array).is_empty():
					_choose_next(c)
				target = minf(target, TURN_SPEED + maxf(0.0, to_end - 6.0) * 0.45)
				if graph.node_signal[node] == 1:
					var st: String = city.signal_state(node, c["e"])
					var stop_at := to_end - 5.6
					if city.night_flash:
						# sariq miltillaydi: to'xtamasdan, sekinlab chorrahaga kiriladi
						target = minf(target, 6.5 + maxf(0.0, stop_at) * 0.35)
					elif (st == "red" or (st == "yellow" and stop_at > 6.0)) and stop_at > -0.5:
						target = minf(target, maxf(0.0, (stop_at - 0.5) * 0.7))
			# Damoq va avtobus bekatda to'xtaydi
			if c["van"] and c["extra"] == "":
				if c["wait"] > 0.0:
					c["wait"] -= delta
					target = 0.0
				elif to_end > 20.0:
					for bi in city.bus_stops.size():
						if bi != c.get("last_stop", -1) and mp.distance_to(city.bus_stops[bi]) < 9.0:
							c["wait"] = 4.0
							c["last_stop"] = bi
		# avariya sahnasi (crash_scene.gd): urilgan mashina YPX kelguncha joyida turadi
		if float(c.get("hold", 0.0)) > 0.0:
			c["hold"] = float(c["hold"]) - delta
			target = 0.0
		c["spd"] = move_toward(c["spd"], target, (12.0 if target < c["spd"] else 4.0) * delta)
		var step: float = c["spd"] * delta
		if in_turn:
			c["ts"] = float(c["ts"]) + step
			if c["ts"] >= c["tlen"]:
				var af: Array = c["after"]
				_enter_edge(c, af[0], af[1], af[2])
				c["s"] = af[3] + (float(c["ts"]) - float(c["tlen"]))
		else:
			c["s"] = float(c["s"]) + step
			if c["s"] >= float(c["len"]) - _cut_out(c):
				if (c["next"] as Array).is_empty():
					_choose_next(c)
				if (c["next"] as Array).is_empty():
					_place(c, false)
					continue
				_start_turn(c)
		_update_pose(c)
		var node3: AnimatableBody3D = c["node"]
		var dist2 := node3.position.distance_squared_to(pp)
		node3.visible = dist2 < main.view_distance * main.view_distance
		# 40 m dan narida soya chizilmaydi (soya xaritasi yengillashadi); asl sozlama "cs0" da saqlanadi
		var shad := dist2 < 40.0 * 40.0
		if bool(c.get("shad", true)) != shad:
			c["shad"] = shad
			for gi in (c["model"] as Node).find_children("*", "GeometryInstance3D", true, false):
				if not gi.has_meta("cs0"):
					gi.set_meta("cs0", gi.cast_shadow)
				gi.cast_shadow = gi.get_meta("cs0") if shad else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if dist2 < 70.0 * 70.0 and c["model"].has_meta("wheels"):
			for w in c["model"].get_meta("wheels"):
				(w[1] as Node3D).rotation.x += c["spd"] * delta / 0.34


func _process(_d: float) -> void:
	SpikeLog.begin("osm_traffic:p")
	_sl_process(_d)
	SpikeLog.end()

func _sl_process(_d: float) -> void:
	var on := fmod(Time.get_ticks_msec() / 1000.0, 0.5) < 0.25
	for c in cars:
		# patrul chirog'i faqat quvish/to'xtatishda yonadi (police.gd siren_on qo'yadi)
		if c["extra"] != "" and bool(c.get("siren_on", false)) and c["model"].has_meta("siren"):
			var mats: Array = c["model"].get_meta("siren")
			(mats[0] as StandardMaterial3D).emission_energy_multiplier = 6.0 if on else 0.0
			(mats[1] as StandardMaterial3D).emission_energy_multiplier = 0.0 if on else 6.0


func police_near(p: Vector3, r: float) -> Array:
	var out := []
	for c in cars:
		if c["extra"] == "police" and (c["node"] as Node3D).position.distance_to(p) < r:
			out.append(c)
	return out


func all_nodes() -> Array:
	var out := []
	for c in cars:
		out.append(c["node"])
	return out
