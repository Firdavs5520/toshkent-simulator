extends Node3D
const SpikeLog = preload("res://scripts/spike_log.gd")
## Ko'cha manzaralari (shahar detallari 36-38, 40): o'yinchi atrofida vaqtga qarab paydo bo'ladi.
## - 36: ertalab (6:00-9:30) ayollar darvoza oldini supuradi
## - 37: 7:30-8:40 va 12:30-13:40 maktab formasidagi bolalar trotuarda guruh bo'lib yuradi
## - 38: 10:00-20:30 do'kon oldida kursichalarda o'tirib gaplashayotgan erkaklar
## - 40: 8:00-23:00 kuryerlar skuterda yo'lda tez o'tib ketadi
## Faqat haqiqiy xaritada. Hammasi o'yinchidan 45-120 m uzoqda paydo bo'ladi, 170 m dan uzoqlashsa yo'qoladi.

const Humanoid = preload("res://scripts/humanoid.gd")
const CarFactory = preload("res://scripts/car_factory.gd")
const Interiors = preload("res://scripts/interiors.gd")
const RoadGraph = preload("res://scripts/road_graph.gd")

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
			"kids":
				_kids_step(s, delta)
			"courier":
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
	return w

func _maintain() -> void:
	var pp: Vector3 = main.player_pos()
	var w := wanted(float(main.state.hour))
	var count := {}
	for s in scenes.duplicate():
		var far: bool = (s["node"] as Node3D).global_position.distance_to(pp) > FAR
		if far or not w.has(s["kind"]) or s.get("done", false):
			(s["node"] as Node3D).queue_free()
			scenes.erase(s)
			continue
		count[s["kind"]] = int(count.get(s["kind"], 0)) + 1
	# har tekshiruvda bittadan qo'shiladi (bir kadrda ko'p tugun qurilmasin)
	for k in w:
		if int(count.get(k, 0)) < int(w[k]):
			var s := _spawn(String(k), pp)
			if not s.is_empty():
				scenes.append(s)
			return

func _spawn(kind: String, pp: Vector3) -> Dictionary:
	match kind:
		"sweep":
			return _spawn_sweep(pp)
		"kids":
			return _spawn_kids(pp)
		"stool":
			return _spawn_stool(pp)
		"courier":
			return _spawn_courier(pp)
	return {}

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
	var woman := Humanoid.build(lk[0], lk[0].darkened(0.3), lk[2], lk[3], o)
	root.add_child(woman)
	woman.position = Vector3(0.2, 0, 0.3)
	woman.rotation.y = PI * 0.15
	_broom(woman)
	Humanoid.play(woman, "M_Dig" if Humanoid.has_anim(woman, "M_Dig") else "M_IdleShift", 0.8)
	return {"kind": "sweep", "node": root, "who": woman, "said": false}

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

func _spawn_kids(pp: Vector3) -> Dictionary:
	var g = main.city.graph
	if g == null:
		return {}
	var q := _far_point(pp)
	var r: Dictionary = g.nearest_road(q, 80.0, 1)
	if r.is_empty():
		return {}
	var e: int = r["edge"]
	var side := 1 if _rng.randf() < 0.5 else -1
	var line: PackedVector2Array = g.sidewalk_line(e, side)
	if line.size() < 2 or g.e_len[e] < 30.0:
		return {}
	if _rng.randf() < 0.5:
		line = line.duplicate()
		line.reverse()
	var root := Node3D.new()
	add_child(root)
	var kids: Array = []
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
		var kid := Humanoid.build(shirt, pants, lk[2], lk[3], o)
		root.add_child(kid)
		_backpack(kid, [Color(0.15, 0.35, 0.75), Color(0.8, 0.2, 0.25), Color(0.95, 0.65, 0.15), Color(0.2, 0.55, 0.35)][i % 4])
		Humanoid.play(kid, "Walk", 1.15)
		kids.append({"node": kid, "lat": (float(i % 2) - 0.5) * 0.9, "back": float(i / 2) * 1.1})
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
			main.hud.overhear("O'quvchi", KID_LINES[_rng.randi() % KID_LINES.size()])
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
