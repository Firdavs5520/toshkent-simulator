extends Node3D
const SpikeLog = preload("res://scripts/spike_log.gd")
## Ko'cha manzaralari (shahar detallari 36-38, 40): o'yinchi atrofida vaqtga qarab paydo bo'ladi.
## - 36: ertalab (6:00-9:30) ayollar darvoza oldini supuradi
## - 37: 7:30-8:40 va 12:30-13:40 maktab formasidagi bolalar trotuarda guruh bo'lib yuradi
## - 38: 10:00-20:30 do'kon oldida kursichalarda o'tirib gaplashayotgan erkaklar
## - 40: 8:00-23:00 kuryerlar skuterda yo'lda tez o'tib ketadi
## Bayram va to'y kunlari (39, 71, 72, 74, 75):
## - 72: Hayit kunlari 8:00-15:00 bolalar uyma-uy yurib "Hayit muborak!" deydi, opalar shirinlik beradi
## - 71: Navro'z kechasi 17:00-23:30 uy oldida sumalak qozoni, qo'shiq, bolalar o'yini
## - 74: futbol kuni (places.matchday) muxlislar bayroq bilan stadionga yuradi, stadion shovqini
## - 75: to'y kuni 14:00-19:00 bezatilgan mashinalar korteji signal chalib o'tadi
## - 39: to'y kuni 17:30-23:30 ko'chada to'y dasturxoni, karnay-surnay
## - 65: 7:00-23:30 bekat yonida taksi va haydovchi: "Qayoqqa, uka?", narxni savdolashib ketish mumkin
## Faqat haqiqiy xaritada. Hammasi o'yinchidan 45-120 m uzoqda paydo bo'ladi, 170 m dan uzoqlashsa yo'qoladi.

const Humanoid = preload("res://scripts/humanoid.gd")
const CarFactory = preload("res://scripts/car_factory.gd")
const UI = preload("res://scripts/ui_kit.gd")
const Interiors = preload("res://scripts/interiors.gd")
const RoadGraph = preload("res://scripts/road_graph.gd")
const Uniforms = preload("res://scripts/uniforms.gd")

var main
## {kind, node, pos, ...}
var scenes: Array = []
var _t := 2.0
var _rng := RandomNumberGenerator.new()
var _mats := {}

const FAR := 170.0
const KID_LINES := ["Bugun nazorat ishi bor ekan!", "Uyga vazifani qildingmi?", "Tanaffusda futbol o'ynaymiz!",
	"Ustoz kechikmasin-da...", "Menga ham chips ber!", "Ertaga kanikul-ku!"]
const STOOL_LINES := ["Narxlar yana oshibdi-ya...", "Kecha Paxtakor yaxshi o'ynadi.", "Bolalar o'qishga kirdimi?",
	"Choy soviyapti, iching.", "To'y qachon bo'larkan?", "Ob-havo isib ketdi."]
const SWEEP_LINES := ["Assalomu alaykum, bolam!", "Ertalabdan chang bosibdi...", "Barglar yana to'kilibdi."]
const HAYIT_LINES := ["Hayit muborak!", "Hayitingiz muborak bo'lsin, xola!", "Keyingi uyga boramiz!", "Menga konfet berishdi!"]
const HAYIT_GIVER := ["Hayit muborak, bolajonlarim! Mana, oling.", "Ilohim katta bo'linglar!", "Shoshmanglar, hammaga yetadi!"]
const FAN_LINES := ["Ole-ole-ole!", "Bugun albatta yutamiz!", "Gol bo'ladi, ko'rasan!", "Hakam, ko'zingni och!", "Oldinga, Toshkent!"]
const TOY_LINES := ["Kuyov-kelinga baxt tilaymiz!", "Karnay-surnay yangrasin!", "O'tiring, osh suzilyapti!", "Qani, o'yinga tushamiz!"]
const NAVRUZ_LINES := ["Sumalakni tong otguncha kavlash kerak.", "Tilak tilab qozonga tosh soling!", "Navro'z muborak, qo'shni!", "Bolalar, ehtiyot bo'linglar, olov!"]
const YPX_LINES := ["Haydovchi, tezlikni kamaytiring!", "Hujjatlaringiz joyidami, uka?", "Xavfsizlik kamarini taqing!", "Piyodalarga yo'l bering, ko'rmayapsizmi?", "Qizil chiroqda to'xtanglar!"]
const PPS_LINES := ["Bugun tinch, xudoga shukur.", "Bozor tomonda bir janjal bo'lgan ekan, hal qilindi.", "Kechqurun maydonda odam ko'p bo'ladi, ehtiyot bo'laylik.", "Fuqaro, hammasi joyidami?", "Ratsiyaga quloq sol, chaqirishyapti."]
const MOTOR_LINES := ["To'y korteji! Baxtli bo'lishsin!", "Kelin-kuyovni olib ketishyapti."]

## Sinov uchun: bo'sh bo'lmasa wanted() shu ro'yxatni qaytaradi.
var force := {}

func setup(m) -> void:
	main = m
	_rng.seed = 7311

func _process(delta: float) -> void:
	SpikeLog.begin("street_scenes:p")
	_sl_process(delta)
	SpikeLog.end()

func _sl_process(delta: float) -> void:
	if main == null or not main.running or not main.real_map or main.city == null:
		return
	if main.interiors != null and main.interiors.inside != "":
		_set_vis(false)
		return
	_set_vis(true)
	for s in scenes:
		match String(s["kind"]):
			"kids", "hayit", "fans":
				_kids_step(s, delta)
			"hayit_door", "navruz", "street_toy", "taxi_stop", "ypx_post", "pps":
				_talk_step(s, delta)
			"motorcade":
				_motor_step(s, delta)
			"courier", "cyclist":
				_courier_step(s, delta)
			"sweep":
				_sweep_step(s, delta)
	_t -= delta
	if _t > 0.0:
		return
	_t = 3.0
	_maintain()

func _set_vis(on: bool) -> void:
	if visible != on:
		visible = on

## Soatga qarab qaysi manzaralar kerak: {kind: soni}
func wanted(h: float) -> Dictionary:
	var w := {}
	if h >= 6.0 and h < 9.5:
		w["sweep"] = 2
	if (h >= 7.5 and h < 8.7) or (h >= 12.5 and h < 13.7):
		w["kids"] = 2
	if h >= 10.0 and h < 20.5:
		w["stool"] = 2
	if h >= 8.0 and h < 23.0:
		w["courier"] = 3
	if h >= 7.0 and h < 20.0 and (main.weather == null or not String(main.weather.weather) in ["Yomg'ir", "Qor"]):
		w["cyclist"] = 2
	if h >= 7.0 and h < 23.5:
		w["taxi_stop"] = 1
	if h >= 7.0 and h < 21.0:
		w["ypx_post"] = 1
	if h >= 9.0 or h < 1.0:
		w["pps"] = 1
	if h >= 8.5 and h < 17.0:
		w["yard"] = 2
	if not force.is_empty():
		return force
	var hol: String = String(main.acts.holiday) if main.acts != null else ""
	if hol in ["Ramazon hayiti", "Qurbon hayiti"]:
		w.erase("kids")   # bayramda maktab yo'q
		if h >= 8.0 and h < 15.0:
			w["hayit"] = 2
			w["hayit_door"] = 1
	if hol == "Navro'z" and h >= 17.0 and h < 23.5:
		w["navruz"] = 1
	if main.places != null and main.places.matchday():
		w["fans"] = 3
		var stp: Vector2 = main.places.STADIUM
		var pp: Vector3 = main.player_pos()
		if Vector2(pp.x, pp.z).distance_to(stp) < 450.0:
			w["roar"] = 1
	if int(main.state.day) % 7 == 3 and hol == "":
		if h >= 14.0 and h < 19.0:
			w["motorcade"] = 1
		if h >= 17.5 and h < 23.5:
			w["street_toy"] = 1
	return w

func _maintain() -> void:
	var pp: Vector3 = main.player_pos()
	var w := wanted(float(main.state.hour))
	var count := {}
	for s in scenes.duplicate():
		var far: bool = (s["node"] as Node3D).global_position.distance_to(pp) > float(s.get("far", FAR))
		if far or not w.has(s["kind"]) or s.get("done", false):
			(s["node"] as Node3D).queue_free()
			scenes.erase(s)
			continue
		count[s["kind"]] = int(count.get(s["kind"], 0)) + 1
	# har tekshiruvda bittadan qo'shiladi (bir kadrda ko'p tugun qurilmasin)
	for k in w:
		if int(count.get(k, 0)) < int(w[k]):
			if _spawning:
				return
			_spawning = true
			var s: Dictionary = await _spawn(String(k), pp)
			_spawning = false
			if not s.is_empty():
				scenes.append(s)
			return

## Bir kadrda bitta odam quriladi (har biri ~20 ms): manzara bir necha kadrga yoyiladi.
var _spawning := false
var _gap_frame := -1
func _gap() -> void:
	var f := Engine.get_process_frames()
	if f == _gap_frame:
		await get_tree().process_frame
	_gap_frame = Engine.get_process_frames()

func _spawn(kind: String, pp: Vector3) -> Dictionary:
	match kind:
		"sweep":
			return await _spawn_sweep(pp)
		"kids":
			return await _spawn_kids(pp)
		"stool":
			return await _spawn_stool(pp)
		"courier":
			return await _spawn_courier(pp)
		"cyclist":
			return await _spawn_cyclist(pp)
		"hayit":
			return await _spawn_kids(pp, "hayit")
		"fans":
			return await _spawn_kids(pp, "fans")
		"hayit_door":
			return await _spawn_hayit_door(pp)
		"navruz":
			return await _spawn_navruz(pp)
		"street_toy":
			return await _spawn_street_toy(pp)
		"motorcade":
			return await _spawn_motorcade(pp)
		"roar":
			return await _spawn_roar()
		"taxi_stop":
			return await _spawn_taxi_stop(pp)
		"ypx_post":
			return await _spawn_ypx(pp)
		"pps":
			return await _spawn_pps(pp)
		"yard":
			return await _spawn_yard(pp)
	return {}

# ---------- 18: YPX inspektori chorrahada, PPS patruli bekatda ----------

func _officer(kind: String) -> Node3D:
	await _gap()
	var lk: Array = Uniforms.look(kind, _rng, kind == "pps" and _rng.randf() < 0.3)
	return Humanoid.build(lk[0], lk[1], lk[2], lk[3], lk[4])

## Katta chorraha (3+ yo'l, kamida bittasi katta) yonidagi trotuar chetida YPX inspektori (tayoqcha bilan qo'l siltaydi).
func _spawn_ypx(pp: Vector3) -> Dictionary:
	var g = main.city.graph
	if g == null:
		return {}
	var p2 := Vector2(pp.x, pp.z)
	var best := -1
	var be := -1
	var bd := INF
	for e in g.edges_near(p2, 200.0):
		for nd in [g.e_a[e], g.e_b[e]]:
			var ne: Array = g.node_edges[nd]
			if ne.size() < 3 or g.e_rank[e] < 3:
				continue
			var d: float = g.node_pos[nd].distance_to(p2)
			if d < 45.0 or d > 190.0 or d >= bd:
				continue
			bd = d
			best = nd
			be = e
	if best < 0:
		return {}
	var line: PackedVector2Array = g.e_pts[be]
	var at_a: bool = g.e_a[be] == best
	var dist := 14.0 if at_a else float(g.e_len[be]) - 14.0
	if g.e_len[be] < 30.0:
		return {}
	var sm: Array = RoadGraph.sample(line, dist)
	var q: Vector2 = sm[0]
	var dir: Vector2 = sm[1]
	var right := Vector2(-dir.y, dir.x)
	var half: float = float(g.carriage_width(be)) * 0.5
	var curb_y: float = 0.22 if g.e_sw[be] > 0.0 else 0.0
	var side := 1.0
	var spot := q + right * side * (half + 0.75)
	var root := Node3D.new()
	add_child(root)
	root.global_position = Vector3(spot.x, curb_y, spot.y)
	var off := Vector3(-right.x, 0, -right.y) * side
	var m := await _officer("ypx")
	root.add_child(m)
	m.rotation.y = atan2(off.x, off.z)
	_anim(m, ["M_Idle"])
	return {"kind": "ypx_post", "node": root, "officer": m, "said": 0.0, "far": 230.0, "pairs": [["YPX inspektori", YPX_LINES]], "wave_t": 4.0}

## Ikki PPS xodimi bekat yonida turib gaplashadi.
func _spawn_pps(pp: Vector3) -> Dictionary:
	if main.tablo == null or not ("doc" in main.city):
		return {}
	var p2 := Vector2(pp.x, pp.z)
	var cands := []
	for st in main.city.doc["stations"]:
		if st["kind"] != "bus":
			continue
		var p := Vector2(st["p"][0], st["p"][1])
		var d := p.distance_to(p2)
		if d > 40.0 and d < 150.0:
			cands.append(p)
	if cands.is_empty():
		return {}
	var p: Vector2 = cands[_rng.randi() % cands.size()]
	var xf: Transform3D = main.tablo._place(p)
	if xf.origin == Vector3.INF:
		return {}
	var root := Node3D.new()
	add_child(root)
	root.global_transform = xf
	var a := await _officer("pps")
	var b := await _officer("pps")
	root.add_child(a)
	root.add_child(b)
	a.position = Vector3(-6.0, 0, 0.6)
	b.position = Vector3(-6.0, 0, -0.4)
	a.rotation.y = PI
	b.rotation.y = 0.0
	_anim(a, ["M_Talk1", "M_IdleShift"])
	_anim(b, ["M_Idle"])
	return {"kind": "pps", "node": root, "said": 0.0, "far": 200.0, "pairs": [["PPS xodimi", PPS_LINES]]}

## Stadion ichidan kelayotgan muxlislar shovqini (74).
func _spawn_roar() -> Dictionary:
	if main.snd == null:
		return {}
	var root := Node3D.new()
	add_child(root)
	var stp: Vector2 = main.places.STADIUM
	root.global_position = Vector3(stp.x, 8.0, stp.y)
	main.snd.loop_at("amb_fans", root, 2.0, 40.0, 520.0)
	return {"kind": "roar", "node": root, "far": 600.0}

## O'yinchidan 45-120 m uzoqdagi tasodifiy nuqta (kamera ko'rmayotgan tomon afzal).
func _far_point(pp: Vector3) -> Vector2:
	var cam: Camera3D = main.cam
	var fwd := Vector2(0, -1)
	if cam:
		var f := -cam.global_transform.basis.z
		fwd = Vector2(f.x, f.z).normalized()
	var a := _rng.randf() * TAU
	var dir := Vector2(cos(a), sin(a))
	if dir.dot(fwd) > 0.3 and _rng.randf() < 0.6:
		dir = -dir
	return Vector2(pp.x, pp.z) + dir * _rng.randf_range(45.0, 120.0)

func _facade(pp: Vector3) -> Dictionary:
	var obbs: Array = main.city.footprint_obb if "footprint_obb" in main.city else []
	if obbs.is_empty():
		return {}
	for i in 4:
		var q := _far_point(pp)
		var r: Dictionary = main.city.graph.nearest_road(q, 60.0, 1) if main.city.graph else {}
		if not r.is_empty():
			q = r["point"]
		var e := Interiors._find_facade(q, obbs)
		if e.is_empty() or Vector2(e["door"].x, e["door"].z).distance_to(Vector2(pp.x, pp.z)) < 35.0:
			continue
		if _near_entrance(e["door"]) or not _wall_behind(e["door"], e["n"]):
			continue
		return e
	return {}

## Kiriladigan bino eshigi yonida emas (u yerda o'z kirish to'plami bor).
func _near_entrance(p: Vector3) -> bool:
	if main.interiors == null:
		return false
	for id in main.interiors.entrances:
		var en: Dictionary = main.interiors.entrances[id]
		if (en["door"] as Vector3).distance_to(p) < 14.0:
			return true
	return false

## Devor haqiqatan bormi (yashirilgan yoki modeli boshqa joyda bo'lgan binolarni tashlab ketamiz).
func _wall_behind(door: Vector3, n: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var from := door + n * 0.9 + Vector3(0, 1.2, 0)
	var q := PhysicsRayQueryParameters3D.create(from, door - n * 0.8 + Vector3(0, 1.2, 0))
	var hit := space.intersect_ray(q)
	return not hit.is_empty()

func _mat(c: Color, rough := 0.8) -> StandardMaterial3D:
	var k := str(c) + str(rough)
	if not _mats.has(k):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		_mats[k] = m
	return _mats[k]

func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

func _box(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = sz
	return b

func _cyl(r0: float, r1: float, h: float, seg := 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r0
	c.bottom_radius = r1
	c.height = h
	c.radial_segments = seg
	return c

# ---------- 36: supurayotgan ayol ----------

func _spawn_sweep(pp: Vector3) -> Dictionary:
	var e := _facade(pp)
	if e.is_empty():
		return {}
	var n: Vector3 = e["n"]
	var root := Node3D.new()
	add_child(root)
	root.global_position = e["door"] + n * 1.2
	root.rotation.y = atan2(n.x, n.z)
	# yig'ilgan barg va chang uyumchasi
	var leaf := _mat(Color(0.36, 0.26, 0.12), 1.0)
	for i in 5:
		var d := _mesh(root, _cyl(0.0, _rng.randf_range(0.08, 0.16), 0.05, 8), Vector3(_rng.randf_range(-0.5, 0.6), 0.025, _rng.randf_range(0.7, 1.2)), leaf)
		d.scale = Vector3(1, _rng.randf_range(0.6, 1.2), 1)
	var lk: Array = Humanoid.random_look(_rng)
	var o: Dictionary = lk[4]
	o["female"] = true
	o.erase("char")
	o["hat"] = "romol"
	o["hat_col"] = [Color(0.75, 0.2, 0.3), Color(0.9, 0.88, 0.82), Color(0.2, 0.3, 0.6)][_rng.randi() % 3]
	o["long_sleeve"] = true
	await _gap()
	var woman := Humanoid.build(lk[0], lk[0].darkened(0.3), lk[2], lk[3], o)
	root.add_child(woman)
	woman.position = Vector3(0.2, 0, 0.3)
	woman.rotation.y = PI * 0.15
	if Humanoid.has_anim(woman, "O_Supur"):
		Humanoid.prop(woman, "broom", true)
		Humanoid.play(woman, "O_Supur")
	else:
		_broom(woman)
		Humanoid.play(woman, "M_Dig" if Humanoid.has_anim(woman, "M_Dig") else "M_IdleShift", 0.8)
	return {"kind": "sweep", "node": root, "who": woman, "said": false}

# ---------- hovli oldi: kir yoyish yoki gilam qoqish (ANI O_KirYoy / O_GilamQoq) ----------

## Uy devori oldida ikki ustun orasida arqon (1.75 m): kir yoyayotgan ayol yoki gilam qoqayotgan kishi.
func _spawn_yard(pp: Vector3) -> Dictionary:
	var e := _facade(pp)
	if e.is_empty():
		return {}
	var n: Vector3 = e["n"]
	var root := Node3D.new()
	add_child(root)
	root.global_position = e["door"] + n * 1.0 + n.cross(Vector3.UP).normalized() * 3.0
	root.rotation.y = atan2(n.x, n.z)
	var pole := _mat(Color(0.35, 0.36, 0.38), 0.6)
	for sx in [-1.3, 1.3]:
		_mesh(root, _cyl(0.025, 0.025, 1.9, 6), Vector3(sx, 0.95, 0.6), pole)
	_mesh(root, _cyl(0.006, 0.006, 2.6, 4), Vector3(0, 1.75, 0.6), _mat(Color(0.85, 0.85, 0.8)), Vector3(0, 0, PI / 2.0))
	var carpet := _rng.randf() < 0.4
	var who: Node3D
	if carpet:
		# gilam arqonga osilgan, qizil-to'q naqsh (ikki qatlam: asos + o'rtadagi medalyon)
		var gc: Color = [Color(0.55, 0.1, 0.1), Color(0.15, 0.2, 0.45), Color(0.45, 0.25, 0.1)][_rng.randi() % 3]
		_mesh(root, _box(Vector3(1.8, 1.3, 0.02)), Vector3(0, 1.1, 0.6), _mat(gc, 1.0))
		_mesh(root, _box(Vector3(0.9, 0.7, 0.025)), Vector3(0, 1.1, 0.6), _mat(gc.lightened(0.35), 1.0))
		who = await _person(_rng.randf() < 0.5, 1)
		root.add_child(who)
		who.position = Vector3(0.1, 0, 1.45)
		who.rotation.y = PI
		if Humanoid.has_anim(who, "O_GilamQoq"):
			Humanoid.prop(who, "beater", true)
			Humanoid.play(who, "O_GilamQoq")
		else:
			_anim(who, ["M_Work", "M_IdleShift"])
		var dust := CPUParticles3D.new()
		dust.amount = 14
		dust.lifetime = 1.6
		dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		dust.emission_box_extents = Vector3(0.8, 0.5, 0.05)
		dust.direction = Vector3(0, 0.3, 1)
		dust.initial_velocity_min = 0.2
		dust.initial_velocity_max = 0.5
		dust.gravity = Vector3(0, 0.05, 0)
		dust.scale_amount_min = 0.6
		dust.scale_amount_max = 1.4
		var qm := QuadMesh.new()
		qm.size = Vector2(0.25, 0.25)
		var dm := _mat(Color(0.75, 0.68, 0.55, 0.25))
		dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		qm.material = dm
		dust.mesh = qm
		dust.position = Vector3(0, 1.1, 0.7)
		root.add_child(dust)
	else:
		# kirlar: ko'ylak, sochiq, choyshab arqonda osilgan
		for k in 5:
			var cc: Color = [Color(0.95, 0.95, 0.92), Color(0.3, 0.5, 0.8), Color(0.85, 0.3, 0.35), Color(0.9, 0.8, 0.4), Color(0.4, 0.6, 0.4)][(k + _rng.randi()) % 5]
			var hh := _rng.randf_range(0.4, 0.8)
			_mesh(root, _box(Vector3(_rng.randf_range(0.3, 0.45), hh, 0.015)), Vector3(-1.0 + 0.5 * float(k), 1.75 - hh / 2.0, 0.6), _mat(cc, 1.0))
		who = await _person(true, 1)
		root.add_child(who)
		who.position = Vector3(0.6, 0, 1.15)
		who.rotation.y = PI
		_anim(who, ["O_KirYoy", "M_IdleShift"])
	return {"kind": "yard", "node": root, "who": who}

## Qo'lga uzun supurgi (dasta + bog'langan xas).
func _broom(model: Node3D) -> void:
	var sk: Skeleton3D = model.get_node_or_null("Armature/Skeleton3D")
	if sk == null:
		return
	var att := BoneAttachment3D.new()
	att.bone_name = "hand_r"
	sk.add_child(att)
	var stick := _mesh(att, _cyl(0.014, 0.016, 1.15, 6), Vector3(0, 0.35, 0.05), _mat(Color(0.58, 0.42, 0.24), 0.8))
	stick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh(att, _cyl(0.11, 0.03, 0.38, 8), Vector3(0, 1.08, 0.05), _mat(Color(0.78, 0.66, 0.35), 1.0))

func _sweep_step(s: Dictionary, _d: float) -> void:
	if s["said"]:
		return
	var w: Node3D = s["who"]
	if w.global_position.distance_to(main.player_pos()) < 6.0:
		s["said"] = main.hud.overhear("Qo'shni opa", SWEEP_LINES[_rng.randi() % SWEEP_LINES.size()])

# ---------- 37: maktab o'quvchilari ----------

func _spawn_kids(pp: Vector3, mode := "school") -> Dictionary:
	var g = main.city.graph
	if g == null:
		return {}
	var q := _far_point(pp)
	var r: Dictionary = g.nearest_road(q, 80.0, 1)
	if r.is_empty():
		return {}
	var e: int = r["edge"]
	var side := 1 if _rng.randf() < 0.5 else -1
	# yashil ajratgich / boshqa qatnov qismi tomonidagi "trotuar"ga qo'ymaslik (osm_peds.side_ok)
	if main.peds != null and main.peds.has_method("side_ok") and not main.peds.side_ok(e, side):
		side = -side
		if not main.peds.side_ok(e, side):
			return {}
	var line: PackedVector2Array = g.sidewalk_line(e, side)
	if line.size() < 2 or g.e_len[e] < 30.0:
		return {}
	if _rng.randf() < 0.5:
		line = line.duplicate()
		line.reverse()
	var root := Node3D.new()
	add_child(root)
	var kids: Array = []
	if mode == "fans":
		return await _fans(root, line, kids)
	var n := 2 + _rng.randi() % 3
	for i in n:
		var lk: Array = Humanoid.random_look(_rng)
		var o: Dictionary = lk[4]
		var fem := _rng.randf() < 0.5
		o["female"] = fem
		o.erase("char")
		o.erase("hat")
		o.erase("glasses")
		o["beard"] = 0.0
		o["girth"] = 0.0
		o["age"] = 0
		o["height"] = _rng.randf_range(0.6, 0.74)
		o["hair_len"] = _rng.randf_range(0.6, 1.0) if fem else 0.1
		o["long_sleeve"] = true
		o["pattern"] = 0
		o["walk"] = "M_HappyWalk" if _rng.randf() < 0.5 else "Walk"
		var shirt := Color(0.95, 0.95, 0.96)
		var pants := Color(0.08, 0.1, 0.16) if not fem else Color(0.06, 0.07, 0.1)
		if mode == "hayit":
			# bayram kiyimi: yorqin ko'ylak, qizlarda atlas rangi, o'g'il bolalarda do'ppi
			shirt = [Color(0.85, 0.2, 0.45), Color(0.2, 0.55, 0.85), Color(0.95, 0.75, 0.2), Color(0.35, 0.7, 0.4)][_rng.randi() % 4]
			pants = Color(0.15, 0.12, 0.3) if fem else Color(0.12, 0.12, 0.14)
			o["pattern"] = 1 if fem else 0
			if not fem:
				o["hat"] = "doppi"
		await _gap()
		var kid := Humanoid.build(shirt, pants, lk[2], lk[3], o)
		root.add_child(kid)
		if mode == "hayit":
			_hand_bag(kid, [Color(0.95, 0.9, 0.85), Color(0.9, 0.3, 0.35), Color(0.3, 0.6, 0.9)][i % 3])
		else:
			_backpack(kid, [Color(0.15, 0.35, 0.75), Color(0.8, 0.2, 0.25), Color(0.95, 0.65, 0.15), Color(0.2, 0.55, 0.35)][i % 4])
		Humanoid.play(kid, "Walk", 1.15)
		kids.append({"node": kid, "lat": (float(i % 2) - 0.5) * 0.9, "back": float(i / 2) * 1.1})
	if mode == "hayit":
		return {"kind": "hayit", "node": root, "line": line, "along": 0.0, "len": _line_len(line), "kids": kids, "spd": 1.2, "said": 0.0,
			"lines": HAYIT_LINES, "who": "Bola", "gift": true}
	return {"kind": "kids", "node": root, "line": line, "along": 0.0, "len": _line_len(line), "kids": kids, "spd": 1.25, "said": 0.0}

func _backpack(model: Node3D, c: Color) -> void:
	var sk: Skeleton3D = model.get_node_or_null("Armature/Skeleton3D")
	if sk == null:
		return
	var att := BoneAttachment3D.new()
	att.bone_name = "spine_03"
	sk.add_child(att)
	var bp := _mesh(att, _box(Vector3(0.3, 0.36, 0.16)), Vector3(0, 0.0, -0.2), _mat(c, 0.7))
	bp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _line_len(line: PackedVector2Array) -> float:
	var L := 0.0
	for i in line.size() - 1:
		L += line[i].distance_to(line[i + 1])
	return L

func _kids_step(s: Dictionary, d: float) -> void:
	s["along"] = float(s["along"]) + float(s["spd"]) * d
	if float(s["along"]) > float(s["len"]) + 3.0:
		s["done"] = true
		return
	var pp: Vector3 = main.player_pos()
	for k in s["kids"]:
		var a := clampf(float(s["along"]) - float(k["back"]), 0.0, float(s["len"]))
		var sm: Array = RoadGraph.sample(s["line"], a)
		var p: Vector2 = sm[0]
		var dir: Vector2 = sm[1]
		var right := Vector2(-dir.y, dir.x)
		p += right * float(k["lat"])
		var n: Node3D = k["node"]
		n.position = Vector3(p.x, 0, p.y)
		n.rotation.y = atan2(dir.x, dir.y)
	s["said"] = float(s["said"]) - d
	if float(s["said"]) <= 0.0:
		var first: Node3D = s["kids"][0]["node"]
		if first.global_position.distance_to(pp) < 9.0:
			var ls: Array = s.get("lines", KID_LINES)
			main.hud.overhear(String(s.get("who", "O'quvchi")), ls[_rng.randi() % ls.size()])
			s["said"] = 7.0

# ---------- 38: do'kon oldida kursida ----------

func _spawn_stool(pp: Vector3) -> Dictionary:
	var e := _facade(pp)
	if e.is_empty():
		return {}
	var n: Vector3 = e["n"]
	var root := Node3D.new()
	add_child(root)
	root.global_position = e["door"] + n * 1.4
	root.rotation.y = atan2(n.x, n.z)
	var crate := _mat(Color(0.55, 0.4, 0.25), 0.9)
	_mesh(root, _box(Vector3(0.6, 0.4, 0.4)), Vector3(1.45, 0.2, -1.1), crate)
	_mesh(root, _box(Vector3(0.6, 0.4, 0.4)), Vector3(1.45, 0.6, -1.1), crate)
	# past stol va choynak
	var wood := _mat(Color(0.45, 0.3, 0.18), 0.8)
	_mesh(root, _cyl(0.35, 0.35, 0.04, 14), Vector3(0, 0.5, 0.3), wood)
	_mesh(root, _cyl(0.04, 0.04, 0.48, 6), Vector3(0, 0.24, 0.3), wood)
	var pot := _mat(Color(0.12, 0.3, 0.62), 0.3)
	_mesh(root, SphereMesh.new(), Vector3(0, 0.6, 0.3), pot).scale = Vector3(0.14, 0.11, 0.14)
	for k in 2:
		_mesh(root, _cyl(0.035, 0.025, 0.05, 8), Vector3(-0.15 + k * 0.3, 0.545, 0.42), _mat(Color(0.95, 0.95, 0.92), 0.3))
	var cnt := 2 + _rng.randi() % 2
	for k in cnt:
		var a := -1.2 + k * (2.4 / float(maxi(cnt - 1, 1)))
		var sp := Vector3(sin(a) * 0.9, 0, 0.3 + cos(a) * 0.9)
		_mesh(root, _cyl(0.19, 0.19, 0.04, 12), sp + Vector3(0, 0.45, 0), _mat(Color(0.2, 0.2, 0.22), 0.6))
		for l in 3:
			var la := TAU * l / 3.0
			_mesh(root, _cyl(0.012, 0.012, 0.45, 5), sp + Vector3(cos(la) * 0.14, 0.22, sin(la) * 0.14), _mat(Color(0.5, 0.5, 0.52), 0.4))
		var lk: Array = Humanoid.random_look(_rng)
		var o: Dictionary = lk[4]
		o["female"] = false
		o.erase("char")
		o["age"] = 2 if _rng.randf() < 0.6 else 1
		if o["age"] == 2:
			o["hat"] = "doppi"
			o["beard"] = _rng.randf_range(0.5, 0.9)
		await _gap()
		var man := Humanoid.build(lk[0], lk[1], lk[2], lk[3], o)
		root.add_child(man)
		man.position = sp + Vector3(0, -0.02, 0)
		man.rotation.y = atan2(-sp.x, 0.3 - sp.z)
		var an: String = ["M_SitTalk", "M_SitLaugh", "M_Sit"][_rng.randi() % 3]
		Humanoid.play(man, an)
	return {"kind": "stool", "node": root, "said": 0.0}

# ---------- 40: kuryer skuterda ----------

func _spawn_courier(pp: Vector3) -> Dictionary:
	var g = main.city.graph
	if g == null:
		return {}
	var q := _far_point(pp)
	var r: Dictionary = g.nearest_road(q, 80.0, 2)
	if r.is_empty():
		return {}
	var e: int = r["edge"]
	var fwd := _rng.randf() < 0.5
	if (g.e_f[e] if fwd else g.e_bk[e]) == 0:
		fwd = not fwd
	var lanes: int = g.e_f[e] if fwd else g.e_bk[e]
	if lanes == 0:
		return {}
	var line: PackedVector2Array = g.lane_line(e, fwd, lanes - 1)
	var root := Node3D.new()
	add_child(root)
	var col: Color = [Color(0.95, 0.75, 0.1), Color(0.1, 0.6, 0.35), Color(0.9, 0.3, 0.15)][_rng.randi() % 3]
	_scooter(root, col)
	var lk: Array = Humanoid.random_look(_rng)
	var o: Dictionary = lk[4]
	o["female"] = false
	o.erase("char")
	o["age"] = 0
	o.erase("hat")
	await _gap()
	var rider := Humanoid.build(col, Color(0.1, 0.1, 0.12), lk[2], lk[3], o)
	root.add_child(rider)
	rider.position = Vector3(0, 0.18, -0.12)
	Humanoid.play(rider, "M_Driving" if Humanoid.has_anim(rider, "M_Driving") else "M_Sit")
	# dubulg'a
	var sk: Skeleton3D = rider.get_node_or_null("Armature/Skeleton3D")
	if sk:
		var att := BoneAttachment3D.new()
		att.bone_name = "Head"
		sk.add_child(att)
		var hm := _mesh(att, SphereMesh.new(), Vector3(0, 0.1, 0), _mat(Color(0.95, 0.95, 0.95), 0.3))
		hm.scale = Vector3(0.27, 0.24, 0.29)
	return {"kind": "courier", "node": root, "edge": e, "fwd": fwd, "line": line, "along": 0.0, "len": _line_len(line),
		"spd": _rng.randf_range(8.0, 11.0), "wheels": root.get_meta("wheels")}

## Velosipedchi: o'ng chekka bo'lakda 3.5-5.5 m/s, pedal tezligi yurishga mos (ANI O_Velosiped + "velosiped" prop).
func _spawn_cyclist(pp: Vector3) -> Dictionary:
	var g = main.city.graph
	if g == null:
		return {}
	var q := _far_point(pp)
	var r: Dictionary = g.nearest_road(q, 80.0, 1)
	if r.is_empty():
		return {}
	var e: int = r["edge"]
	var fwd := _rng.randf() < 0.5
	if (g.e_f[e] if fwd else g.e_bk[e]) == 0:
		fwd = not fwd
	var lanes: int = g.e_f[e] if fwd else g.e_bk[e]
	if lanes == 0:
		return {}
	var line: PackedVector2Array = g.lane_line(e, fwd, lanes - 1)
	var root := Node3D.new()
	add_child(root)
	var lk: Array = Humanoid.random_look(_rng)
	var o: Dictionary = lk[4]
	o.erase("char")
	o.erase("hat")
	await _gap()
	var rider := Humanoid.build(lk[0], lk[1], lk[2], lk[3], o)
	root.add_child(rider)
	if not Humanoid.has_anim(rider, "O_Velosiped"):
		root.queue_free()
		return {}
	Humanoid.prop(rider, "velosiped", true)
	var spd := _rng.randf_range(3.5, 5.5)
	Humanoid.play(rider, "O_Velosiped", spd / 4.5)
	return {"kind": "cyclist", "node": root, "edge": e, "fwd": fwd, "line": line, "along": 0.0, "len": _line_len(line),
		"spd": spd, "wheels": []}

func _scooter(root: Node3D, col: Color) -> void:
	var body := _mat(col, 0.35)
	var dark := _mat(Color(0.06, 0.06, 0.07), 0.6)
	var wheels: Array = []
	for z in [0.62, -0.58]:
		var w := Node3D.new()
		w.position = Vector3(0, 0.24, z)
		root.add_child(w)
		var t := TorusMesh.new()
		t.inner_radius = 0.13
		t.outer_radius = 0.24
		t.rings = 16
		t.ring_segments = 8
		_mesh(w, t, Vector3.ZERO, dark, Vector3(0, 0, PI / 2.0))
		wheels.append(w)
	_mesh(root, _box(Vector3(0.36, 0.12, 1.0)), Vector3(0, 0.36, -0.05), body)              # pol
	_mesh(root, _box(Vector3(0.4, 0.34, 0.7)), Vector3(0, 0.56, -0.35), body)              # orqa korpus
	_mesh(root, _box(Vector3(0.32, 0.08, 0.6)), Vector3(0, 0.76, -0.3), dark)              # o'rindiq
	_mesh(root, _box(Vector3(0.42, 0.7, 0.12)), Vector3(0, 0.72, 0.5), body, Vector3(-0.25, 0, 0))   # old qalqon
	_mesh(root, _cyl(0.02, 0.02, 0.6, 6), Vector3(0, 1.12, 0.6), dark, Vector3(0, 0, PI / 2.0))       # rul
	_mesh(root, _cyl(0.025, 0.025, 0.62, 6), Vector3(0, 0.82, 0.62), dark, Vector3(-0.2, 0, 0))       # rul ustuni
	var lamp := _mesh(root, SphereMesh.new(), Vector3(0, 1.02, 0.68), CarFactory.glow(Color(1, 0.95, 0.8), 2.0))
	lamp.scale = Vector3(0.1, 0.08, 0.06)
	# yetkazish qutisi: o'z belgimiz (oq piyola doirasi)
	_mesh(root, _box(Vector3(0.46, 0.44, 0.44)), Vector3(0, 1.08, -0.72), body)
	_mesh(root, _cyl(0.1, 0.1, 0.01, 16), Vector3(0, 1.1, -0.945), _mat(Color(1, 1, 1), 0.4), Vector3(PI / 2.0, 0, 0))
	root.set_meta("wheels", wheels)

func _courier_step(s: Dictionary, d: float) -> void:
	var g = main.city.graph
	s["along"] = float(s["along"]) + float(s["spd"]) * d
	if float(s["along"]) >= float(s["len"]):
		# keyingi ko'chaga burilish
		var e: int = s["edge"]
		var node: int = g.e_b[e] if s["fwd"] else g.e_a[e]
		var ex: Array = g.exits(node, e)
		if ex.is_empty():
			s["done"] = true
			return
		var nx: Array = ex[_rng.randi() % ex.size()]
		var ne: int = nx[0]
		var nf: bool = nx[1]
		var lanes: int = g.e_f[ne] if nf else g.e_bk[ne]
		if lanes == 0:
			s["done"] = true
			return
		s["edge"] = ne
		s["fwd"] = nf
		s["line"] = g.lane_line(ne, nf, lanes - 1)
		s["len"] = _line_len(s["line"])
		s["along"] = 0.0
	var sm: Array = RoadGraph.sample(s["line"], float(s["along"]))
	var p: Vector2 = sm[0]
	var dir: Vector2 = sm[1]
	var n: Node3D = s["node"]
	n.position = Vector3(p.x, 0, p.y)
	var yaw := atan2(dir.x, dir.y)
	n.rotation.y = lerp_angle(n.rotation.y, yaw, minf(1.0, d * 6.0))
	for w in s["wheels"]:
		(w as Node3D).rotation.x += float(s["spd"]) * d / 0.24

# ---------- umumiy yordamchilar ----------

func _bone(model: Node3D, bone: String) -> BoneAttachment3D:
	var sk: Skeleton3D = model.get_node_or_null("Armature/Skeleton3D")
	if sk == null:
		return null
	var att := BoneAttachment3D.new()
	att.bone_name = bone
	sk.add_child(att)
	return att

## Qo'lda kichik shirinlik xaltachasi.
func _hand_bag(model: Node3D, c: Color) -> void:
	var att := _bone(model, "hand_r")
	if att == null:
		return
	var b := _mesh(att, _box(Vector3(0.14, 0.16, 0.08)), Vector3(0, -0.12, 0.03), _mat(c, 0.6))
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _person(fem: bool, age: int, shirt := Color(0, 0, 0, 0)) -> Node3D:
	await _gap()
	var lk: Array = Humanoid.random_look(_rng)
	var o: Dictionary = lk[4]
	o["female"] = fem
	o.erase("char")
	o["age"] = age
	if fem:
		o["hat"] = "romol"
		o["hat_col"] = [Color(0.75, 0.2, 0.3), Color(0.9, 0.88, 0.82), Color(0.2, 0.3, 0.6), Color(0.85, 0.6, 0.15)][_rng.randi() % 4]
		o["long_sleeve"] = true
	elif age == 2:
		o["hat"] = "doppi"
		o["beard"] = _rng.randf_range(0.4, 0.9)
	var sc: Color = lk[0] if shirt.a == 0.0 else shirt
	return Humanoid.build(sc, lk[1], lk[2], lk[3], o)

func _kid(shirt: Color) -> Node3D:
	await _gap()
	var lk: Array = Humanoid.random_look(_rng)
	var o: Dictionary = lk[4]
	var fem := _rng.randf() < 0.5
	o["female"] = fem
	o.erase("char")
	o.erase("hat")
	o.erase("glasses")
	o["beard"] = 0.0
	o["girth"] = 0.0
	o["age"] = 0
	o["height"] = _rng.randf_range(0.6, 0.72)
	o["hair_len"] = _rng.randf_range(0.6, 1.0) if fem else 0.1
	return Humanoid.build(shirt, Color(0.12, 0.12, 0.2), lk[2], lk[3], o)

func _anim(model: Node3D, names: Array, spd := 1.0) -> void:
	for n in names:
		if Humanoid.has_anim(model, String(n)):
			Humanoid.play(model, String(n), spd)
			return

## Ikki ustun orasida rangli chiroqchalar shodasi.
func _lights(parent: Node3D, a: Vector3, b: Vector3, n := 12) -> void:
	var cols := [Color(1, 0.3, 0.3), Color(1, 0.85, 0.3), Color(0.3, 0.9, 0.5), Color(0.4, 0.6, 1)]
	var sm := SphereMesh.new()
	sm.radius = 0.06
	sm.height = 0.12
	sm.radial_segments = 8
	sm.rings = 4
	for i in n:
		var k := float(i) / float(n - 1)
		var p := a.lerp(b, k) - Vector3(0, sin(k * PI) * 0.35, 0)
		var mi := _mesh(parent, sm, p, CarFactory.glow(cols[i % cols.size()], 3.0))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _warm(parent: Node3D, pos: Vector3, e := 1.4, r := 9.0) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.82, 0.55)
	l.light_energy = e
	l.omni_range = r
	l.position = pos
	parent.add_child(l)

## Navbat bilan gaplashuv: o'yinchi yaqin bo'lsa har 5 soniyada bir qator.
func _talk_step(s: Dictionary, d: float) -> void:
	if s.has("officer"):
		s["wave_t"] = float(s["wave_t"]) - d
		if float(s["wave_t"]) <= 0.0:
			var om: Node3D = s["officer"]
			var waving: bool = s.get("waving", false)
			_anim(om, ["M_Idle"] if waving else ["M_Wave", "M_Point"])
			s["waving"] = not waving
			s["wave_t"] = _rng.randf_range(6.0, 11.0) if waving else 2.4
	if s.has("ring"):
		var ring: Node3D = s["ring"]
		ring.rotation.y += d * 0.9
	s["said"] = float(s["said"]) - d
	if float(s["said"]) > 0.0:
		return
	var n: Node3D = s["node"]
	if n.global_position.distance_to(main.player_pos()) > 11.0:
		return
	var pairs: Array = s["pairs"]
	var i: int = int(s.get("idx", 0))
	var pr: Array = pairs[i % pairs.size()]
	var ls: Array = pr[1]
	if main.hud.overhear(String(pr[0]), String(ls[_rng.randi() % ls.size()])):
		s["idx"] = i + 1
		s["said"] = 5.0

# ---------- 72: Hayit, uyma-uy ----------

func _spawn_hayit_door(pp: Vector3) -> Dictionary:
	var e := _facade(pp)
	if e.is_empty():
		return {}
	var n: Vector3 = e["n"]
	var root := Node3D.new()
	add_child(root)
	root.global_position = e["door"] + n * 0.5
	root.rotation.y = atan2(n.x, n.z)
	var opa := await _person(true, 1 + _rng.randi() % 2)
	root.add_child(opa)
	_anim(opa, ["M_IdleShift"])
	# laganda shirinliklar: eshik oldidagi kichik stolchada
	var wood := _mat(Color(0.45, 0.3, 0.18), 0.8)
	_mesh(root, _box(Vector3(0.5, 0.04, 0.4)), Vector3(0.6, 0.8, 0.5), wood)
	_mesh(root, _box(Vector3(0.05, 0.78, 0.05)), Vector3(0.6, 0.39, 0.5), wood)
	var tray := _mesh(root, _cyl(0.22, 0.2, 0.03, 16), Vector3(0.6, 0.835, 0.5), _mat(Color(0.85, 0.75, 0.35), 0.3))
	var sw := SphereMesh.new()
	sw.radius = 0.03
	sw.height = 0.05
	for k in 9:
		var a := TAU * k / 9.0
		_mesh(tray, sw, Vector3(cos(a) * 0.12, 0.03, sin(a) * 0.12), _mat([Color(0.9, 0.2, 0.3), Color(1, 0.8, 0.2), Color(0.3, 0.7, 0.9)][k % 3], 0.3))
	var cols := [Color(0.85, 0.2, 0.45), Color(0.2, 0.55, 0.85), Color(0.95, 0.75, 0.2)]
	for k in 3:
		var kid := await _kid(cols[k])
		root.add_child(kid)
		kid.position = Vector3(-0.7 + k * 0.7, 0, 1.4 + (k % 2) * 0.3)
		kid.rotation.y = PI + (k - 1) * 0.25
		_hand_bag(kid, Color(0.95, 0.9, 0.85))
		_anim(kid, ["M_Wave", "M_IdleShift"] if k == 1 else ["M_IdleShift"])
	return {"kind": "hayit_door", "node": root, "said": 0.0, "pairs": [["Bola", HAYIT_LINES], ["Qo'shni opa", HAYIT_GIVER]]}

# ---------- 74: muxlislar ----------

func _fans(root: Node3D, line: PackedVector2Array, kids: Array) -> Dictionary:
	# stadion tomonga yurishsin
	var st: Vector2 = main.places.STADIUM if main.places != null else Vector2.ZERO
	if line[0].distance_to(st) < line[line.size() - 1].distance_to(st):
		line = line.duplicate()
		line.reverse()
	var n := 3 + _rng.randi() % 3
	var team := [Color(0.12, 0.35, 0.8), Color(0.95, 0.95, 0.97)]
	for i in n:
		var man := await _person(_rng.randf() < 0.15, _rng.randi() % 2, team[i % 2])
		root.add_child(man)
		# sharf
		var nk := _bone(man, "neck_01")
		if nk:
			var sc := _mesh(nk, _box(Vector3(0.26, 0.07, 0.2)), Vector3(0, 0.02, 0.02), _mat(team[(i + 1) % 2], 0.8))
			sc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i == 0:
			var hr := _bone(man, "hand_r")
			if hr:
				_mesh(hr, _cyl(0.015, 0.015, 1.6, 6), Vector3(0, 0.6, 0.03), _mat(Color(0.5, 0.5, 0.52), 0.4))
				var fl := _mesh(hr, _box(Vector3(0.01, 0.5, 0.8)), Vector3(0, 1.15, -0.4), _mat(team[0], 0.9))
				_mesh(fl, _box(Vector3(0.012, 0.16, 0.8)), Vector3(0, 0, 0), _mat(team[1], 0.9))
				fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		Humanoid.play(man, "M_HappyWalk" if Humanoid.has_anim(man, "M_HappyWalk") and i % 2 == 1 else "Walk", 1.1)
		kids.append({"node": man, "lat": (float(i % 2) - 0.5) * 1.0, "back": float(i / 2) * 1.3})
	return {"kind": "fans", "node": root, "line": line, "along": 0.0, "len": _line_len(line), "kids": kids, "spd": 1.35, "said": 0.0,
		"lines": FAN_LINES, "who": "Muxlis"}

# ---------- 71: Navro'z sumalagi ----------

func _spawn_navruz(pp: Vector3) -> Dictionary:
	var e := _facade(pp)
	if e.is_empty():
		return {}
	var n: Vector3 = e["n"]
	var root := Node3D.new()
	add_child(root)
	root.global_position = e["door"] + n * 2.6
	root.rotation.y = atan2(n.x, n.z)
	# g'isht o'choq va katta qozon
	var brick := _mat(Color(0.62, 0.36, 0.26), 0.95)
	_mesh(root, _cyl(0.95, 1.05, 0.7, 16), Vector3(0, 0.35, 0), brick)
	_mesh(root, _cyl(0.98, 0.6, 0.6, 20), Vector3(0, 0.95, 0), _mat(Color(0.1, 0.1, 0.11), 0.35))
	_mesh(root, _cyl(0.9, 0.9, 0.02, 20), Vector3(0, 1.22, 0), _mat(Color(0.32, 0.18, 0.08), 0.5))   # sumalak yuzasi
	var fire := _mesh(root, _box(Vector3(0.5, 0.25, 0.1)), Vector3(0, 0.2, 1.0), CarFactory.glow(Color(1, 0.5, 0.15), 4.0))
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fl := OmniLight3D.new()
	fl.light_color = Color(1, 0.55, 0.2)
	fl.light_energy = 1.8
	fl.omni_range = 7.0
	fl.position = Vector3(0, 0.6, 1.3)
	root.add_child(fl)
	# kavlayotgan ayol uzun kapgir bilan
	var w := await _person(true, 1)
	root.add_child(w)
	w.position = Vector3(-1.4, 0, 0.3)
	w.rotation.y = PI / 2.0
	var h := _bone(w, "hand_r")
	if h:
		_mesh(h, _cyl(0.02, 0.022, 1.9, 6), Vector3(0, 0.55, 0.05), _mat(Color(0.6, 0.45, 0.25), 0.8))
	_anim(w, ["M_Dig", "M_IdleShift"], 0.6)
	# skameykada suhbatlashayotgan ayollar
	var wood := _mat(Color(0.45, 0.3, 0.18), 0.8)
	_mesh(root, _box(Vector3(2.0, 0.08, 0.4)), Vector3(2.2, 0.45, -0.6), wood)
	for k in 2:
		var s := await _person(true, 1 + k)
		root.add_child(s)
		s.position = Vector3(1.7 + k * 0.9, -0.02, -0.6)
		s.rotation.y = -0.4
		_anim(s, ["M_SitTalk", "M_Sit"] if k == 0 else ["M_SitLaugh", "M_Sit"])
	# bolalar davra o'yini
	var ring := Node3D.new()
	ring.position = Vector3(-2.6, 0, 3.2)
	root.add_child(ring)
	for k in 4:
		var kid := await _kid([Color(0.9, 0.3, 0.4), Color(0.3, 0.6, 0.9), Color(0.95, 0.8, 0.3), Color(0.4, 0.75, 0.45)][k])
		ring.add_child(kid)
		var a := TAU * k / 4.0
		kid.position = Vector3(cos(a), 0, sin(a)) * 1.3
		kid.rotation.y = -a   # aylana bo'ylab yuzlanadi
		Humanoid.play(kid, "Walk", 1.0)
	# chiroqlar
	var pole := _mat(Color(0.3, 0.3, 0.32), 0.5)
	_mesh(root, _cyl(0.04, 0.04, 2.8, 6), Vector3(-3.0, 1.4, -0.8), pole)
	_mesh(root, _cyl(0.04, 0.04, 2.8, 6), Vector3(3.2, 1.4, -0.8), pole)
	_lights(root, Vector3(-3.0, 2.75, -0.8), Vector3(3.2, 2.75, -0.8), 14)
	_warm(root, Vector3(1.5, 2.4, 0.5), 1.2, 9.0)
	_warm(root, Vector3(-2.6, 2.4, 2.8), 1.0, 7.0)
	if main.snd:
		main.snd.loop_at("amb_navruz", root, -2.0, 8.0, 120.0)
	return {"kind": "navruz", "node": root, "said": 0.0, "ring": ring, "far": 190.0,
		"pairs": [["Qo'shni opa", NAVRUZ_LINES], ["Bola", ["Navro'z muborak!", "Yana bir aylanamiz!", "Sumalak qachon pishadi?"]]]}

# ---------- 39: ko'chadagi to'y dasturxoni ----------

func _spawn_street_toy(pp: Vector3) -> Dictionary:
	var e := _facade(pp)
	if e.is_empty():
		return {}
	var n: Vector3 = e["n"]
	var root := Node3D.new()
	add_child(root)
	root.global_position = e["door"] + n * 0.4
	root.rotation.y = atan2(n.x, n.z)
	var wood := _mat(Color(0.45, 0.3, 0.18), 0.8)
	var cloth := _mat(Color(0.97, 0.96, 0.93), 0.9)
	var L := 7.0
	var tz := 2.6
	# shiypon: oq mato tom, ustunlar
	for x in [-L / 2.0 - 0.4, L / 2.0 + 0.4]:
		for z in [tz - 1.5, tz + 1.5]:
			_mesh(root, _cyl(0.04, 0.04, 2.7, 6), Vector3(x, 1.35, z), _mat(Color(0.85, 0.85, 0.86), 0.4))
	var roof := _mesh(root, _box(Vector3(L + 1.0, 0.04, 3.2)), Vector3(0, 2.7, tz), _mat(Color(0.98, 0.97, 0.95), 0.95))
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_lights(root, Vector3(-L / 2.0 - 0.4, 2.65, tz - 1.55), Vector3(L / 2.0 + 0.4, 2.65, tz - 1.55), 16)
	_lights(root, Vector3(-L / 2.0 - 0.4, 2.65, tz + 1.55), Vector3(L / 2.0 + 0.4, 2.65, tz + 1.55), 16)
	for x in [-2.5, 2.5]:
		_warm(root, Vector3(x, 2.4, tz), 1.6, 8.0)
	_warm(root, Vector3(L / 2.0 + 1.6, 2.4, tz), 1.0, 6.0)
	# uzun stol va dasturxon
	_mesh(root, _box(Vector3(L, 0.05, 1.0)), Vector3(0, 0.76, tz), cloth)
	for x in [-L / 2.0 + 0.3, 0.0, L / 2.0 - 0.3]:
		_mesh(root, _box(Vector3(0.06, 0.74, 0.8)), Vector3(x, 0.37, tz), wood)
	var osh := _mat(Color(0.92, 0.62, 0.22), 0.7)
	var lagan := _mat(Color(0.2, 0.35, 0.7), 0.3)
	var non := _mat(Color(0.72, 0.45, 0.2), 0.85)
	var pot := _mat(Color(0.12, 0.3, 0.62), 0.3)
	for k in 3:
		var x := -2.3 + k * 2.3
		_mesh(root, _cyl(0.3, 0.26, 0.03, 18), Vector3(x, 0.8, tz), lagan)
		_mesh(root, _cyl(0.05, 0.25, 0.09, 14), Vector3(x, 0.855, tz), osh)
		_mesh(root, _cyl(0.14, 0.14, 0.03, 14), Vector3(x + 0.8, 0.8, tz - 0.25), non)
		_mesh(root, _cyl(0.14, 0.14, 0.03, 14), Vector3(x - 0.8, 0.8, tz + 0.25), non)
		_mesh(root, SphereMesh.new(), Vector3(x + 0.6, 0.86, tz + 0.28), pot).scale = Vector3(0.12, 0.1, 0.12)
		for q in 2:
			_mesh(root, _cyl(0.035, 0.025, 0.05, 8), Vector3(x - 0.4 + q * 0.2, 0.81, tz - 0.32), _mat(Color(0.95, 0.95, 0.92), 0.3))
	# skameykalar va mehmonlar
	for side in [-1.0, 1.0]:
		_mesh(root, _box(Vector3(L, 0.06, 0.35)), Vector3(0, 0.45, tz + side * 0.85), wood)
		for k in 4:
			if _rng.randf() < 0.2:
				continue
			var g := await _person(_rng.randf() < 0.3, _rng.randi() % 3)
			root.add_child(g)
			g.position = Vector3(-2.7 + k * 1.8 + _rng.randf_range(-0.2, 0.2), -0.02, tz + side * 0.85)
			g.rotation.y = 0.0 if side < 0 else PI
			_anim(g, [["M_SitTalk", "M_SitLaugh", "M_Sit"][_rng.randi() % 3], "M_Sit"])
	# karnay-surnaychilar va doirachi
	var brass := _mat(Color(0.85, 0.65, 0.25), 0.25)
	brass.metallic = 0.8
	for k in 3:
		var mu := await _person(false, 1 + (k % 2), Color(0.1, 0.1, 0.12) if k < 2 else Color(0.75, 0.2, 0.2))
		root.add_child(mu)
		mu.position = Vector3(L / 2.0 + 1.6, 0, tz - 1.0 + k * 1.0)
		mu.rotation.y = -PI / 2.0
		if k < 2:
			var hd := _bone(mu, "Head")
			if hd:
				var kn := _mesh(hd, _cyl(0.085, 0.015, 2.1, 12), Vector3(0, 0.45, 0.95), brass, Vector3(PI / 2.0 - 0.45, 0, 0))
				kn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_anim(mu, ["M_IdleShift"])
		else:
			var hr := _bone(mu, "hand_l")
			if hr:
				_mesh(hr, _cyl(0.24, 0.24, 0.05, 18), Vector3(0, 0.05, 0.1), _mat(Color(0.9, 0.82, 0.62), 0.6), Vector3(PI / 2.0, 0, 0))
			_anim(mu, ["M_Clap", "M_IdleShift"])
	# o'yinga tushayotganlar
	for k in 2:
		var dn := await _person(k == 1, 0)
		root.add_child(dn)
		dn.position = Vector3(-L / 2.0 - 1.4, 0, tz - 0.6 + k * 1.2)
		dn.rotation.y = PI / 2.0
		_anim(dn, ["Dance", "M_Dance3", "M_Cheer"])
	if main.snd:
		main.snd.loop_at("amb_karnay", root, 0.0, 14.0, 240.0)
	return {"kind": "street_toy", "node": root, "said": 0.0, "far": 230.0,
		"pairs": [["Mehmon", TOY_LINES], ["To'y egasi", ["Xush kelibsiz, o'tiring!", "Bugun o'g'limning to'yi, duo qiling!", "Osh tayyor, marhamat!"]]]}

# ---------- 75: to'y korteji ----------

func _spawn_motorcade(pp: Vector3) -> Dictionary:
	var g = main.city.graph
	if g == null:
		return {}
	var q := _far_point(pp)
	var r: Dictionary = g.nearest_road(q, 80.0, 2)
	if r.is_empty():
		return {}
	var e: int = r["edge"]
	var fwd := _rng.randf() < 0.5
	if (g.e_f[e] if fwd else g.e_bk[e]) == 0:
		fwd = not fwd
	var lanes: int = g.e_f[e] if fwd else g.e_bk[e]
	if lanes == 0:
		return {}
	var line: PackedVector2Array = g.lane_line(e, fwd, lanes - 1)
	var L := _line_len(line)
	if L < 45.0:
		return {}
	var root := Node3D.new()
	add_child(root)
	var cars: Array = []
	var cnt := 4 + _rng.randi() % 2
	var own := [0, 0, 1, 2, 4]
	for i in cnt:
		var spec: Dictionary = CarFactory.SPECS[0 if i == 0 else own[_rng.randi() % own.size()]].duplicate()
		spec["col"] = Color(0.97, 0.97, 0.96) if i == 0 else [Color(0.97, 0.97, 0.96), Color(0.08, 0.08, 0.09), Color(0.7, 0.72, 0.74)][_rng.randi() % 3]
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		body.add_to_group("motorcade")
		var m: Node3D = CarFactory.build(spec)
		body.add_child(m)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(float(spec["W"]), 1.2, float(spec["L"]))
		cs.shape = bs
		cs.position.y = 0.9
		body.add_child(cs)
		root.add_child(body)
		_ribbons(body, float(spec["L"]), float(spec["W"]), CarFactory.roof_height(spec), i == 0)
		cars.append({"node": body, "gap": float(i) * 8.5})
	# boshlovchi orqadagilar uchun joy qoldiradi: iz oldindan to'ldiriladi
	var start: float = float(cnt - 1) * 8.5 + 2.0
	var trail: Array = []
	var a := 0.0
	while a <= start:
		var sm: Array = RoadGraph.sample(line, a)
		trail.append([sm[0], sm[1], a])
		a += 0.5
	return {"kind": "motorcade", "node": root, "edge": e, "fwd": fwd, "line": line, "along": start, "len": L, "cars": cars,
		"trail": trail, "dist": start, "spd": 7.0, "horn": 1.0, "said": false}

## To'y mashinasi bezaklari: kapot ustida xoch lentalar, sharlar, old oynada gul.
func _ribbons(car: Node3D, L: float, W: float, roof: float, lead: bool) -> void:
	var pink := _mat(Color(0.98, 0.55, 0.7), 0.6)
	var white := _mat(Color(1, 1, 1), 0.6)
	var hood_y := 0.98
	if lead:
		for sgn in [-1.0, 1.0]:
			var rb := _mesh(car, _box(Vector3(0.08, 0.015, L * 0.36)), Vector3(0, hood_y + 0.02, L * 0.3), pink if sgn < 0 else white)
			rb.rotation.y = sgn * 0.45
		var fl := _mesh(car, SphereMesh.new(), Vector3(0, hood_y + 0.1, L * 0.32), _mat(Color(0.95, 0.3, 0.45), 0.5))
		fl.scale = Vector3(0.28, 0.16, 0.22)
		_mesh(car, _box(Vector3(W * 0.9, 0.02, 0.1)), Vector3(0, roof + 0.02, 0.2), pink)
	else:
		_mesh(car, _box(Vector3(0.06, 0.015, L * 0.5)), Vector3(0, hood_y + 0.02, L * 0.25), pink)
	var bal := SphereMesh.new()
	bal.radius = 0.16
	bal.height = 0.38
	bal.radial_segments = 10
	bal.rings = 6
	var cols := [Color(1, 0.4, 0.55), Color(1, 1, 1), Color(1, 0.8, 0.3), Color(0.5, 0.7, 1)]
	for sx in [-1.0, 1.0]:
		var base := Vector3(sx * (W / 2.0 + 0.05), roof - 0.35, L * 0.12)
		_mesh(car, _cyl(0.004, 0.004, 0.6, 3), base + Vector3(0, 0.3, 0), white)
		for k in 2:
			var b := _mesh(car, bal, base + Vector3(sx * 0.08 * k, 0.75 + k * 0.12, -0.08 * k), _mat(cols[(k + int(sx + 1.0)) % cols.size()], 0.25))
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _motor_step(s: Dictionary, d: float) -> void:
	var g = main.city.graph
	var spd: float = s["spd"]
	s["along"] = float(s["along"]) + spd * d
	s["dist"] = float(s["dist"]) + spd * d
	if float(s["along"]) >= float(s["len"]):
		var e: int = s["edge"]
		var node: int = g.e_b[e] if s["fwd"] else g.e_a[e]
		var ex: Array = g.exits(node, e)
		var ok := false
		for tries in 3:
			if ex.is_empty():
				break
			var nx: Array = ex[_rng.randi() % ex.size()]
			var lanes: int = g.e_f[nx[0]] if nx[1] else g.e_bk[nx[0]]
			if lanes > 0:
				s["edge"] = nx[0]
				s["fwd"] = nx[1]
				s["line"] = g.lane_line(nx[0], nx[1], lanes - 1)
				s["len"] = _line_len(s["line"])
				s["along"] = 0.0
				ok = true
				break
		if not ok:
			s["done"] = true
			return
	var sm: Array = RoadGraph.sample(s["line"], float(s["along"]))
	var trail: Array = s["trail"]
	trail.append([sm[0], sm[1], float(s["dist"])])
	while trail.size() > 200:
		trail.pop_front()
	# har mashina izdan o'z masofasida
	var head: float = float(s["dist"])
	for c in s["cars"]:
		var want: float = head - float(c["gap"])
		var pick: Array = trail[0]
		for i in range(trail.size() - 1, -1, -1):
			if float(trail[i][2]) <= want:
				pick = trail[i]
				break
		var p: Vector2 = pick[0]
		var dir: Vector2 = pick[1]
		var n: Node3D = c["node"]
		n.position = Vector3(p.x, 0, p.y)
		n.rotation.y = lerp_angle(n.rotation.y, atan2(dir.x, dir.y), minf(1.0, d * 5.0))
	s["horn"] = float(s["horn"]) - d
	if float(s["horn"]) <= 0.0:
		s["horn"] = _rng.randf_range(1.2, 3.5)
		var cars: Array = s["cars"]
		var who: Node3D = cars[_rng.randi() % cars.size()]["node"]
		if main.snd:
			main.snd.at("car_horn", who.global_position, -2.0, 9.0, 160.0, 0.12)
	if not s["said"]:
		var lead: Node3D = s["cars"][0]["node"]
		if lead.global_position.distance_to(main.player_pos()) < 25.0:
			s["said"] = main.hud.overhear("Yo'lovchi", MOTOR_LINES[_rng.randi() % MOTOR_LINES.size()])

# ---------- o'yinchi bilan: Hayit bolalariga hayitlik ----------

func _gift_group(pp: Vector3) -> Dictionary:
	for s in scenes:
		if String(s["kind"]) == "hayit" and s.get("gift", false):
			var first: Node3D = s["kids"][0]["node"]
			if first.global_position.distance_to(pp) < 3.5:
				return s
	return {}

func prompt(pp: Vector3) -> String:
	if not visible or main.mode != "foot":
		return ""
	if not _gift_group(pp).is_empty():
		return "E: bolalarga hayitlik berish (5 000 so'm)"
	if not _taxi_near(pp).is_empty():
		return "E: taksichi bilan gaplashish"
	return ""

func interact() -> bool:
	if not visible or main.mode != "foot":
		return false
	var tx := _taxi_near(main.player_pos())
	if not tx.is_empty():
		_taxi_talk(tx)
		return true
	var s := _gift_group(main.player_pos())
	if s.is_empty():
		return false
	var st = main.state
	if int(st.money) < 5000:
		main.hud.toast("Hayitlik uchun 5 000 so'm kerak", Color(1, 0.5, 0.4))
		return true
	st.add_money(-5000, "Hayitlik: bolalarga")
	st.rep = int(st.rep) + 2
	s["gift"] = false
	main.hud.overhear("Bolalar", "Rahmat, aka! Hayit muborak!")
	main.hud.toast("Obro' +2", Color(0.3, 1.0, 0.75))
	return true

# ---------- 65: bekatdagi taksichilar ----------

const TAXI_CALLS := ["Qayoqqa, uka?", "Taksi kerakmi, aka? Arzon qilib beraman!", "Chilonzorga, Yunusobodga, ketdik!", "Qani, o'tiring, tez yetkazaman!"]

func _spawn_taxi_stop(pp: Vector3) -> Dictionary:
	if main.tablo == null or not ("doc" in main.city):
		return {}
	var p2 := Vector2(pp.x, pp.z)
	var cands := []
	for st in main.city.doc["stations"]:
		if st["kind"] != "bus":
			continue
		var p := Vector2(st["p"][0], st["p"][1])
		var d := p.distance_to(p2)
		if d > 35.0 and d < 130.0:
			cands.append(p)
	if cands.is_empty():
		return {}
	var p: Vector2 = cands[_rng.randi() % cands.size()]
	var xf: Transform3D = main.tablo._place(p)
	if xf.origin == Vector3.INF:
		return {}
	var root := Node3D.new()
	add_child(root)
	root.global_transform = xf
	var g = main.city.graph
	var nr: Dictionary = g.nearest_road(p, 30.0, 1)
	var sw: float = g.e_sw[int(nr["edge"])]
	var edge := maxf(sw, 2.5) * 0.65 + 0.7
	# taksi bekatdan biroz oldinda, yo'l chetida
	var spec: Dictionary = CarFactory.SPECS[0].duplicate()
	spec["col"] = Color(0.98, 0.98, 0.97)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.add_child(CarFactory.build(spec, true))
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(float(spec["W"]), 1.2, float(spec["L"]))
	cs.shape = bs
	cs.position.y = 0.9
	body.add_child(cs)
	root.add_child(body)
	body.position = Vector3(7.5, -main.city.Y_WALK, edge + 1.1)
	body.rotation.y = -PI / 2.0
	var drv := await _person(false, 1 + _rng.randi() % 2, [Color(0.25, 0.3, 0.4), Color(0.85, 0.85, 0.8), Color(0.3, 0.25, 0.2)][_rng.randi() % 3])
	root.add_child(drv)
	drv.position = Vector3(5.3, 0, edge - 0.5)
	drv.rotation.y = 0.0
	_anim(drv, ["M_IdleShift"])
	# tomidagi "TAKSI" belgisi (shashka)
	var sign := _mesh(body, _box(Vector3(0.62, 0.2, 0.26)), Vector3(0, CarFactory.roof_height(spec) + 0.2, -0.2), CarFactory.glow(Color(1.0, 0.82, 0.15), 0.8))
	for sx in [-1.0, 1.0]:
		var tl := Label3D.new()
		tl.text = "TAKSI"
		tl.font_size = 48
		tl.pixel_size = 0.004
		tl.modulate = Color(0.08, 0.08, 0.08)
		tl.outline_size = 0
		tl.position = Vector3(0, 0, sx * 0.135)
		tl.rotation.y = 0.0 if sx > 0 else PI
		sign.add_child(tl)
	return {"kind": "taxi_stop", "node": root, "driver": drv, "said": 0.0, "far": 180.0, "pairs": [["Taksichi", TAXI_CALLS]], "busy": false}

func _taxi_near(pp: Vector3) -> Dictionary:
	if main.mode != "foot":
		return {}
	for s in scenes:
		if String(s["kind"]) == "taxi_stop" and not s.get("busy", false):
			if (s["driver"] as Node3D).global_position.distance_to(pp) < 3.0:
				return s
	return {}

## Manzil: belgilangan nuqta bo'lsa unga yaqin bekat, bo'lmasa 1.5-4 km uzoqdagi tuman.
func _taxi_dest() -> Array:
	var pp: Vector3 = main.player_pos()
	var p2 := Vector2(pp.x, pp.z)
	var stops: Array = main.city.bus_stops
	if stops.is_empty():
		return []
	var aim := Vector2.INF
	var nm := ""
	if main.waypoint != null:
		aim = main.waypoint
		nm = "belgilangan joy"
	else:
		var far := []
		for lb in main.city.labels:
			var d: float = (lb[1] as Vector2).distance_to(p2)
			if d > 1500.0 and d < 4000.0:
				far.append(lb)
		if far.is_empty():
			return []
		var pick: Array = far[_rng.randi() % far.size()]
		aim = pick[1]
		nm = String(pick[0])
	var best: Vector2 = stops[0]
	var bd := INF
	for b in stops:
		var d: float = (b as Vector2).distance_to(aim)
		if d < bd:
			bd = d
			best = b
	return [best, nm]

func _taxi_talk(s: Dictionary) -> void:
	var dst := _taxi_dest()
	if dst.is_empty():
		main.hud.overhear("Taksichi", "Bugun uzoqqa bormayman, uka.")
		return
	var pp: Vector3 = main.player_pos()
	var km: float = (dst[0] as Vector2).distance_to(Vector2(pp.x, pp.z)) / 1000.0 * 1.3
	var price := int(main.econ.price(8000.0 + km * 3500.0) / 1000.0) * 1000
	s["busy"] = true
	var q := [["Taksichi", "Qayoqqa, uka?"], ["Siz", "%s tomonga." % String(dst[1]).capitalize()], ["Taksichi", "%s so'm bo'ladi. Ketdikmi?" % UI.fmt(price)]]
	main.story.ask(q, "Arzonroq bo'lmaydimi?", "Ketdik", func(i: int):
		if i == 1:
			_taxi_go(s, dst, price, km)
			return
		if _rng.randf() < 0.65:
			var np := int(price * _rng.randf_range(0.8, 0.88) / 1000.0) * 1000
			main.story.ask([["Taksichi", "Mayli, siz uchun %s. Faqat yo'lda gaplashib boramiz!" % UI.fmt(np)]], "Kerak emas", "Ketdik", func(j: int):
				if j == 1:
					_taxi_go(s, dst, np, km)
				else:
					s["busy"] = false)
		else:
			main.story.ask([["Taksichi", "Arzon bo'lmaydi, uka, benzin qimmat! %s, oxirgi narx." % UI.fmt(price)]], "Kerak emas", "Ketdik", func(j: int):
				if j == 1:
					_taxi_go(s, dst, price, km)
				else:
					s["busy"] = false))

func _taxi_go(s: Dictionary, dst: Array, price: int, km: float) -> void:
	var st = main.state
	if int(st.money) < price:
		main.hud.overhear("Taksichi", "Pulingiz yetmaydi-ku, uka...")
		s["busy"] = false
		return
	st.stats["taxi"] = int(st.stats.get("taxi", 0)) + 1
	var to: Vector2 = dst[0]
	# haqiqiy safar: shu taksiga o'tirib, yo'l bo'ylab boriladi (to'lov manzilda)
	var body: Node3D = null
	for c in (s["node"] as Node3D).get_children():
		if c is AnimatableBody3D:
			body = c
	if body != null and main.transport.taxi.ride_from(body, CarFactory.SPECS[0], to, price, String(dst[1])):
		(s["driver"] as Node3D).visible = false
	else:
		st.add_money(-price, "Taksi (bekatdan)")
		main.transport._travel(Vector3(to.x, 0.3, to.y), km / 28.0 + 0.05, "Taksi manzilga yetkazdi")
	s["done"] = true
