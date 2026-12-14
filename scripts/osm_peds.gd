extends "res://scripts/pedestrians.gd"
## Haqiqiy xaritada piyodalar: ko'chalarning trotuarlarida yuradi, chorrahada zebradan o'tib
## boshqa ko'chaga buriladi. O'yinchidan uzoqlashganlari yaqinroq trotuarga qaytadi.
## Holatlar (telefon, salomlashish, qo'rqish, yiqilish) pedestrians.gd dan meros.
## "line" = qirra (ko'cha) raqami, "along" = qirra boshidan metr, "side" = ±1 (o'ng/chap trotuar).

const RoadGraph = preload("res://scripts/road_graph.gd")
const KEEP_R := 230.0

var graph
var _resp_frame := -1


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
	for attempt in 25:
		var ang := _rng.randf() * TAU
		var q := c + Vector2(cos(ang), sin(ang)) * _rng.randf_range(rmin, rmax)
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
		p["line"] = e
		p["along"] = clampf(float(near["dist"]), lo, hi)
		p["side"] = 1.0 if _rng.randf() < 0.5 else -1.0
		p["dir"] = 1.0 if _rng.randf() < 0.5 else -1.0
		p["cross"] = PackedVector2Array()
		p["cs"] = 0.0
		if p.has("node"):
			(p["node"] as Node3D).position = ped_pos(p)
			if p.has("life") and p["st"] != "talk":
				new_life(p)
		return


func ped_pos(p: Dictionary) -> Vector3:
	var cr: PackedVector2Array = p.get("cross", PackedVector2Array())
	if not cr.is_empty():
		var q: Vector2 = RoadGraph.sample(cr, p["cs"])[0]
		return Vector3(q.x, 0.22, q.y)
	var e: int = int(p["line"])
	var smp: Array = RoadGraph.sample(graph.e_pts[e], p["along"])
	var pt: Vector2 = smp[0]
	var d: Vector2 = smp[1]
	var rt := Vector2(-d.y, d.x)
	var off: float = _walk_off(e) + float(p["dodge"]) + float(p.get("pass", 0.0)) * 0.8
	var q2 := pt + rt * off * float(p["side"])
	return Vector3(q2.x, 0.22 if graph.e_sw[e] > 0.0 else 0.0, q2.y)


func _face(p: Dictionary, d: float) -> float:
	var cr: PackedVector2Array = p.get("cross", PackedVector2Array())
	var v: Vector2
	if not cr.is_empty():
		v = RoadGraph.sample(cr, p["cs"])[1]
	else:
		v = RoadGraph.sample(graph.e_pts[int(p["line"])], p["along"])[1] * d
	return atan2(v.x, v.y)


func _advance(p: Dictionary, delta: float, pp: Vector3) -> void:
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
	# chorrahaga yetdi: boshqa ko'chaga o'tadi (zebra orqali) yoki orqaga qaytadi
	var node: int = graph.e_b[e] if p["dir"] > 0.0 else graph.e_a[e]
	var opts: Array = []
	for e2 in graph.node_edges[node]:
		if e2 != e and graph.e_rank[e2] >= 1:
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
	var np := {"line": e2, "along": a2, "dir": 1.0 if at_a else -1.0, "side": 1.0 if _rng.randf() < 0.5 else -1.0,
		"dodge": 0.0, "pass": 0.0, "cross": PackedVector2Array()}
	var tp := ped_pos(np)
	var to := Vector2(tp.x, tp.z)
	p["line"] = e2
	p["along"] = a2
	p["dir"] = np["dir"]
	p["side"] = np["side"]
	if from.distance_to(to) > 0.5:
		# yo'lni chorraha burchagi orqali kesib o'tish (zebra)
		var mid := (from + to) * 0.5
		var corner: Vector2 = graph.node_pos[node]
		var via := mid.lerp(corner, 0.15)
		p["cross"] = PackedVector2Array([from, via, to])
		p["cs"] = 0.0
