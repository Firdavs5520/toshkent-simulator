extends "res://scripts/pedestrians.gd"
## Haqiqiy xaritada piyodalar: ko'chalarning trotuarlarida yuradi, chorrahada zebradan o'tib
## boshqa ko'chaga buriladi. O'yinchidan uzoqlashganlari yaqinroq trotuarga qaytadi.
## Holatlar (telefon, salomlashish, qo'rqish, yiqilish) pedestrians.gd dan meros.
## "line" = qirra (ko'cha) raqami, "along" = qirra boshidan metr, "side" = ±1 (o'ng/chap trotuar).

const RoadGraph = preload("res://scripts/road_graph.gd")
const KEEP_R := 230.0

var graph
var _resp_frame := -1
var _side_cache := {}     # e*2 + (side>0) -> bool: shu tomonda haqiqiy trotuar bormi


## Qirraning shu tomonida yurish mumkinmi: trotuar bor, yo'lak boshqa qatnov qismiga yoki ikki qatnov qismi
## orasidagi yashil ajratgichga tushmaydi (egizak bir tomonlama prospektlarning ichki tomoni = ajratgich).
func side_ok(e: int, side: float) -> bool:
	var key := e * 2 + (1 if side > 0.0 else 0)
	if _side_cache.has(key):
		return _side_cache[key]
	var ok: bool = graph.e_sw[e] > 0.0
	var cut: Vector2 = graph.e_cut[e]
	var lo: float = cut.x + 1.0
	var hi: float = float(graph.e_len[e]) - cut.y - 1.0
	var off := _walk_off(e)
	for k in 5:
		if not ok or hi <= lo:
			break
		var smp: Array = RoadGraph.sample(graph.e_pts[e], lerpf(lo, hi, (float(k) + 0.5) / 5.0))
		var rt := Vector2(-smp[1].y, smp[1].x) * side
		var q: Vector2 = smp[0] + rt * off
		# yo'lak o'zi yoki 3 m narisi boshqa qatnov qismida bo'lsa: bu tomon ajratgich/orolcha
		if _on_carriage(q, e, 0.3) or _on_carriage(q + rt * 3.0, e, 0.0):
			ok = false
	_side_cache[key] = ok
	return ok


func _on_carriage(q: Vector2, skip: int, pad: float) -> bool:
	for e2 in graph.edges_near(q, 25.0):
		if e2 == skip:
			continue
		var lim: float = graph.carriage_width(e2) / 2.0 + pad
		var ln: PackedVector2Array = graph.e_pts[e2]
		for k in ln.size() - 1:
			var ab: Vector2 = ln[k + 1] - ln[k]
			if ab.length_squared() < 0.0001:
				continue
			var t := clampf((q - ln[k]).dot(ab) / ab.length_squared(), 0.0, 1.0)
			if q.distance_to(ln[k] + ab * t) < lim:
				return true
	return false


## Tasodifiy, lekin yurish mumkin bo'lgan tomon; ikkalasi ham yaroqsiz bo'lsa 0.
func _pick_side(e: int) -> float:
	var s1 := 1.0 if _rng.randf() < 0.5 else -1.0
	if side_ok(e, s1):
		return s1
	return -s1 if side_ok(e, -s1) else 0.0


func setup(c, m, count: int) -> void:
	graph = c.graph
	super.setup(c, m, count)


func _walk_off(e: int) -> float:
	var sw: float = graph.e_sw[e]
	return graph.carriage_width(e) / 2.0 + (sw * 0.55 + 0.1 if sw > 0.0 else 1.3)


func _init_pos(p: Dictionary) -> void:
	var c: Vector2 = city.spawn
	if main != null and main.get("car") != null:
		var pp: Vector3 = main.player_pos()
		c = Vector2(pp.x, pp.z)
	_respawn(p, c, 0.0, 180.0)


func _respawn(p: Dictionary, c: Vector2, rmin: float, rmax: float) -> void:
	var gate := _school_gate(p, c, rmin, rmax)
	for attempt in 25:
		var ang := _rng.randf() * TAU
		var q := c + Vector2(cos(ang), sin(ang)) * _rng.randf_range(rmin, rmax)
		if gate != Vector2.INF and attempt < 12:
			q = gate + Vector2(cos(ang), sin(ang)) * _rng.randf_range(4.0, 35.0)   # maktab darvozasi atrofida
		var near: Dictionary = graph.nearest_road(q, 80.0, 1)
		if near.is_empty():
			continue
		var e: int = near["edge"]
		if graph.e_sw[e] <= 0.0 and attempt < 18:
			continue
		var cut: Vector2 = graph.e_cut[e]
		var lo := cut.x + 1.0
		var hi: float = graph.e_len[e] - cut.y - 1.0
		if hi - lo < 4.0:
			continue
		var sd := _pick_side(e)
		if sd == 0.0 and attempt < 22:
			continue
		p["line"] = e
		p["along"] = clampf(float(near["dist"]), lo, hi)
		p["side"] = sd if sd != 0.0 else 1.0
		p["dir"] = 1.0 if _rng.randf() < 0.5 else -1.0
		p["cross"] = PackedVector2Array()
		p["cs"] = 0.0
		if p.has("node"):
			if p.get("stale", false) and p["st"] == "walk":
				_dress(p)   # fasl almashgan: uzoqda, ko'rinmay turib yangi kiyimda qaytadi
			(p["node"] as Node3D).position = ped_pos(p)
			if p.has("life") and p["st"] != "talk":
				new_life(p)
			_family(p, c)
		return


## Maktab vaqti (7:00-8:30 kirish, 12:30-14:00 chiqish): o'quvchi bolalar ko'pincha yaqin maktab darvozasi
## yonida paydo bo'ladi. Darvozalar osm_city._campus_gates dan (Shayxontohur maktablari). Yo'q bo'lsa INF.
func _school_gate(p: Dictionary, c: Vector2, rmin: float, rmax: float) -> Vector2:
	if not p.get("kid", false) or main == null or main.state == null or _rng.randf() > 0.7:
		return Vector2.INF
	var h := float(main.state.hour)
	if not school_time() or not ((h >= 7.0 and h < 8.5) or (h >= 12.5 and h < 14.0)):
		return Vector2.INF
	var gates: Array = city.get("_campus_gates") if city.get("_campus_gates") != null else []
	var ok: Array = []
	for g in gates:
		var d := c.distance_to(g[0])
		if d >= rmin * 0.8 and d <= rmax + 30.0:
			ok.append(g[0])
	return ok[_rng.randi() % ok.size()] if not ok.is_empty() else Vector2.INF


func ped_pos(p: Dictionary) -> Vector3:
	var cr: PackedVector2Array = p.get("cross", PackedVector2Array())
	if not cr.is_empty():
		var q: Vector2 = RoadGraph.sample(cr, p["cs"])[0]
		var zl: float = p.get("zebra_l", 0.0)
		var y := 0.09 if zl > 0.0 and float(p["cs"]) > 0.9 and float(p["cs"]) < zl - 0.9 else 0.22
		return Vector3(q.x, y + Terrain.h(q.x, q.y), q.y)
	var e: int = int(p["line"])
	var smp: Array = RoadGraph.sample(graph.e_pts[e], p["along"])
	var pt: Vector2 = smp[0]
	var d: Vector2 = smp[1]
	var rt := Vector2(-d.y, d.x)
	var off: float = _walk_off(e) + float(p["dodge"]) + float(p.get("pass", 0.0)) * 0.8
	var q2 := pt + rt * off * float(p["side"])
	return Vector3(q2.x, (0.22 if graph.e_sw[e] > 0.0 else 0.0) + Terrain.h(q2.x, q2.y), q2.y)   # relyef (faqat xarita rejimi)


func _face(p: Dictionary, d: float) -> float:
	var cr: PackedVector2Array = p.get("cross", PackedVector2Array())
	var v: Vector2
	if not cr.is_empty():
		v = RoadGraph.sample(cr, p["cs"])[1]
	else:
		v = RoadGraph.sample(graph.e_pts[int(p["line"])], p["along"])[1] * d
	return atan2(v.x, v.y)


func _advance(p: Dictionary, delta: float, pp: Vector3) -> void:
	if p.has("follow") and _follow(p):
		return
	var here := ped_pos(p)
	if Vector2(here.x, here.z).distance_to(Vector2(pp.x, pp.z)) > KEEP_R:
		# bir fizika kadrida ko'pi bilan bitta piyoda qayta joylanadi
		var fr := Engine.get_physics_frames()
		if fr != _resp_frame:
			_resp_frame = fr
			_respawn(p, Vector2(pp.x, pp.z), 70.0, 190.0)
			return
	var step: float = p["spd"] * delta
	var cr: PackedVector2Array = p.get("cross", PackedVector2Array())
	if not cr.is_empty():
		p["cs"] = float(p["cs"]) + step
		var L := 0.0
		for i in cr.size() - 1:
			L += cr[i].distance_to(cr[i + 1])
		if p["cs"] >= L:
			p["cross"] = PackedVector2Array()
		return
	var e: int = int(p["line"])
	var cut: Vector2 = graph.e_cut[e]
	var lo := cut.x + 0.5
	var hi: float = graph.e_len[e] - cut.y - 0.5
	var nxt: float = float(p["along"]) + float(p["dir"]) * step
	if nxt >= lo and nxt <= hi:
		p["along"] = nxt
		return
	# chorrahaga yetdi: o'z ko'chasini zebradan to'g'ri kesib o'tadi, burchakdan boshqa ko'chaga buriladi yoki qaytadi.
	# Qatnov qismini faqat zebrada, ko'chaga tik kesib o'tadi (chorraha o'rtasidan qiyshiq emas).
	var node: int = graph.e_b[e] if p["dir"] > 0.0 else graph.e_a[e]
	p.erase("zebra_l")
	var crossed: bool = p.get("crossed", false)
	p["crossed"] = false
	if not crossed and graph.e_rank[e] >= 1 and side_ok(e, -float(p["side"])) and _rng.randf() < 0.4:
		var from0 := Vector2(here.x, here.z)
		var np0 := {"line": e, "along": p["along"], "side": -float(p["side"]), "dodge": 0.0, "pass": 0.0, "cross": PackedVector2Array()}
		var tp0 := ped_pos(np0)
		p["side"] = np0["side"]
		p["cross"] = PackedVector2Array([from0, Vector2(tp0.x, tp0.z)])
		p["cs"] = 0.0
		p["zebra_l"] = from0.distance_to(Vector2(tp0.x, tp0.z))
		p["crossed"] = true
		return
	var opts: Array = []
	for e2 in graph.node_edges[node]:
		if e2 != e and graph.e_rank[e2] >= 1 and (side_ok(e2, 1.0) or side_ok(e2, -1.0)):
			opts.append(e2)
	if opts.is_empty() or _rng.randf() < 0.08:
		p["dir"] = -float(p["dir"])
		return
	var e2: int = opts[_rng.randi() % opts.size()]
	var at_a: bool = graph.e_a[e2] == node
	var cut2: Vector2 = graph.e_cut[e2]
	var a2: float = cut2.x + 0.6 if at_a else graph.e_len[e2] - cut2.y - 0.6
	if graph.e_len[e2] - cut2.x - cut2.y < 3.0:
		p["dir"] = -float(p["dir"])
		return
	var from := Vector2(here.x, here.z)
	var np := {"line": e2, "along": a2, "dir": 1.0 if at_a else -1.0, "side": 1.0,
		"dodge": 0.0, "pass": 0.0, "cross": PackedVector2Array()}
	# yangi ko'chaning shu burchakka yaqin (yo'l kesmaydigan) trotuari
	var to := Vector2.INF
	for sd in [1.0, -1.0]:
		if side_ok(e2, sd):
			np["side"] = sd
			var tq := ped_pos(np)
			if to == Vector2.INF or from.distance_to(Vector2(tq.x, tq.z)) < from.distance_to(to):
				to = Vector2(tq.x, tq.z)
				p["side"] = sd
	np["side"] = p["side"]
	if from.distance_to(to) > 0.5 and _on_carriage((from + to) * 0.5, -1, -0.5):
		# eng yaqin trotuar ham yo'l ortida (burchak emas): bu yerdan o'tmaydi, orqaga qaytadi
		p["dir"] = -float(p["dir"])
		return
	p["line"] = e2
	p["along"] = a2
	p["dir"] = np["dir"]
	if from.distance_to(to) > 0.5:
		# burchakni trotuar bo'ylab aylanib o'tadi: oraliq nuqta chorraha markazidan tashqariga (yo'lga emas)
		var mid := (from + to) * 0.5
		var corner: Vector2 = graph.node_pos[node]
		var rad := maxf(from.distance_to(corner), to.distance_to(corner))
		var via := corner + (mid - corner).normalized() * rad if mid.distance_to(corner) > 0.1 else mid
		p["cross"] = PackedVector2Array([from, via, to])
		p["cs"] = 0.0


## Kechqurun oila (qoida 15): bola ko'rinmas joyda qayta paydo bo'lsa, uzoqdagi kattaning yonida yuradi.
func _family(p: Dictionary, c: Vector2) -> void:
	if p.has("follow"):
		(peds[int(p["follow"])] as Dictionary).erase("led")
		p.erase("follow")
	var h: float = float(main.state.hour) if main != null and main.state != null else 12.0
	if not p.get("kid", false):
		return
	# bog'cha yoshidagilar doim kattalar bilan (7-21); maktab yoshidagilar kechqurun oila bilan
	var small := int(p.get("life", {}).get("years", 10)) < 7
	if (small and (h < 7.0 or h > 21.0 or _rng.randf() > 0.95)) or (not small and (h < 16.5 or h > 21.0 or _rng.randf() > 0.75)):
		return
	for k in 12:
		var i := _rng.randi() % peds.size()
		var q: Dictionary = peds[i]
		if q == p or q.has("follow") or q.has("led") or q.get("kid", false) or int(q.get("age", 1)) == 0 or q["st"] != "walk":
			continue
		var qp := ped_pos(q)
		var d := Vector2(qp.x, qp.z).distance_to(c)
		if d < 120.0 or d > 220.0:   # ikkalasi ham ko'rinmas joyda birlashadi
			continue
		p["follow"] = i
		q["led"] = true
		p["spd"] = q["spd"]
		p["follow_new"] = true
		_follow(p)
		if p.has("node"):
			(p["node"] as Node3D).position = ped_pos(p)
		return


## Ergashuvchi bola kattaning yo'lidan 0.9 m orqada, yonida yuradi. false = ajraldi (o'zi yuradi).
func _follow(p: Dictionary) -> bool:
	var q: Dictionary = peds[int(p["follow"])]
	var fresh: bool = p.get("follow_new", false)   # birinchi kadr: bola endi kattaning yoniga ko'chiriladi
	p.erase("follow_new")
	if not q.has("led") or (not fresh and ped_pos(q).distance_to(ped_pos(p)) > 4.0):
		p.erase("follow")
		q.erase("led")
		return false
	if q["st"] != "walk":
		_go(p, "act", "M_IdleShift", maxf(float(q["t"]), 0.5))   # katta to'xtasa, bola ham kutadi
		return true
	p["t"] = 30.0   # o'zicha to'xtab telefon o'ynamaydi
	for k in ["line", "dir", "side", "cs"]:
		p[k] = q[k]
	p["cross"] = q.get("cross", PackedVector2Array())
	p["along"] = float(q["along"]) - float(q["dir"]) * 0.9
	if not (p["cross"] as PackedVector2Array).is_empty():
		p["cs"] = maxf(float(q["cs"]) - 0.9, 0.0)
	p["pass"] = 0.7
	return true
