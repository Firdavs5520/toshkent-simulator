extends Node3D
const SpikeLog = preload("res://scripts/spike_log.gd")
## Avtobus bekatlari: kelish tablosi va yo'nalishlar jadvali (shahar detali 64).
## Haqiqiy xaritadagi har bekat (osm_city: StreetKit.bus_stop) o'yinchidan 110 m ichida bo'lsa,
## soyabon tagiga LED tablo ("67 · 3 daq") va orqa oynaga jadval taxtasi qo'yiladi.
## Vaqtlar o'yin soatidan hisoblanadi: har yo'nalishning o'z oralig'i va siljishi bor, 23:30-5:30 reys yo'q.

var main
var _t := 0.0
var _u := 0.0
## kalit -> {node, rows: Label3D, routes: [int], p: Vector2}
var boards := {}
var _pts := PackedVector2Array()
var _names: Array = []

const NEAR := 110.0
const FAR := 160.0

func setup(m) -> void:
	main = m

## Bekat nomi va o'rnidan yo'nalish raqamlari (osm_city._tile_stops bilan bir xil).
static func routes_for(name: String, p: Vector2) -> Array:
	var rs := absi(hash(name) + int(p.x) * 7)
	return [3 + rs % 140, 3 + (rs / 140) % 140, 3 + (rs / 19600) % 140]

## Yo'nalish oralig'i (daqiqa) va siljishi.
static func interval(r: int) -> int:
	return 7 + (r * 7) % 12

## Keyingi avtobusgacha daqiqa; -1 = bugun reys yo'q.
static func eta(r: int, hour: float) -> int:
	if hour >= 23.5 or hour < 5.5:
		return -1
	var iv := interval(r)
	var mins := hour * 60.0 + float((r * 13) % iv)
	return int(ceil(float(iv) - fmod(mins, float(iv))))

func _process(delta: float) -> void:
	SpikeLog.begin("bus_tablo:p")
	_sl_process(delta)
	SpikeLog.end()

func _sl_process(delta: float) -> void:
	if main == null or not main.running or not main.real_map or main.city == null or not ("doc" in main.city):
		return
	var inside: bool = main.interiors != null and main.interiors.inside != ""
	if visible == inside:
		visible = not inside
	_t -= delta
	if _t <= 0.0:
		_t = 1.5
		_scan()
	_u -= delta
	if _u <= 0.0:
		_u = 1.0
		for k in boards:
			_refresh(boards[k])

func _scan() -> void:
	var pp: Vector3 = main.player_pos()
	var p2 := Vector2(pp.x, pp.z)
	for k in boards.keys():
		if (boards[k]["p"] as Vector2).distance_to(p2) > FAR:
			(boards[k]["node"] as Node).queue_free()
			boards.erase(k)
	if _pts.is_empty():
		for st in main.city.doc["stations"]:
			if st["kind"] == "bus":
				_pts.append(Vector2(st["p"][0], st["p"][1]))
				_names.append(String(st.get("name", "")))
	var built := 0
	for i in _pts.size():
		var p: Vector2 = _pts[i]
		if absf(p.x - p2.x) > NEAR or absf(p.y - p2.y) > NEAR or p.distance_to(p2) > NEAR:
			continue
		var key := "%d_%d" % [int(p.x * 10.0), int(p.y * 10.0)]
		if boards.has(key):
			continue
		var b := _build(String(_names[i]), p)
		if not b.is_empty():
			boards[key] = b
			_refresh(b)
			built += 1
			if built >= 2:
				return

## Soyabon bilan bir xil joylashuv (osm_city._tile_stops).
func _place(p: Vector2) -> Transform3D:
	var g = main.city.graph
	var nr: Dictionary = g.nearest_road(p, 30.0, 1)
	if nr.is_empty():
		return Transform3D(Basis(), Vector3.INF)
	var e: int = nr["edge"]
	var d: Vector2 = nr["dir"]
	var side := 1.0 if float(nr["off"]) >= 0.0 else -1.0
	var rt := Vector2(-d.y, d.x) * side
	var cw: float = g.carriage_width(e)
	var sw: float = g.e_sw[e]
	var c: Vector2 = nr["point"] + rt * (cw / 2.0 + maxf(sw, 2.5) * 0.65 + 0.4)
	var fz := -rt
	return Transform3D(Basis(Vector3(fz.y, 0, -fz.x), Vector3.UP, Vector3(fz.x, 0, fz.y)), Vector3(c.x, main.city.Y_WALK, c.y) + Vector3(rt.x, 0, rt.y) * 0.3)

func _lbl(parent: Node3D, txt: String, pos: Vector3, size: int, col: Color, px := 0.004) -> Label3D:
	var l := Label3D.new()
	l.text = txt
	l.font_size = size
	l.pixel_size = px
	l.modulate = col
	l.outline_size = 0
	l.position = pos
	l.visibility_range_end = 60.0
	parent.add_child(l)
	return l

func _build(name: String, p: Vector2) -> Dictionary:
	var xf := _place(p)
	if xf.origin == Vector3.INF:
		return {}
	var root := Node3D.new()
	add_child(root)
	root.global_transform = xf
	var routes := routes_for(name, p)
	# haqiqiy OSM yo'nalishlari bor bo'lsa, shular (ko'pi bilan 4 ta)
	if main.city.has_method("routes_at"):
		var real: Array = []
		for ref in main.city.routes_at(p):
			if String(ref).is_valid_int():
				real.append(String(ref).to_int())
		if not real.is_empty():
			routes = real.slice(0, 4)
	# LED tablo: soyabon old chetida, nom paneli ostida (ikki tomondan o'qiladi)
	var case_m := StandardMaterial3D.new()
	case_m.albedo_color = Color(0.05, 0.05, 0.06)
	case_m.roughness = 0.5
	var bx := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.7, 0.42, 0.08)
	bx.mesh = bm
	bx.material_override = case_m
	bx.position = Vector3(-1.2, 2.12, 0.9)
	root.add_child(bx)
	for k in 2:
		var rod := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.03, 0.22, 0.03)
		rod.mesh = rm
		rod.material_override = case_m
		rod.position = Vector3(-1.85 + k * 1.3, 2.42, 0.9)
		root.add_child(rod)
	var amber := Color(1.0, 0.62, 0.12)
	var rows := _lbl(root, "", Vector3(-1.2, 2.12, 0.945), 30, amber, 0.0036)
	rows.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var back := _lbl(root, "", Vector3(-1.2, 2.12, 0.855), 30, amber, 0.0036)
	back.rotation.y = PI
	# jadval taxtasi: orqa oynada, yo'lovchilarga qaragan
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.96, 0.96, 0.93)
	paper.roughness = 0.9
	var tb := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.8, 0.95, 0.02)
	tb.mesh = tm
	tb.material_override = paper
	tb.position = Vector3(1.55, 1.45, -0.74)
	root.add_child(tb)
	var head := _lbl(root, "JADVAL", Vector3(1.55, 1.83, -0.725), 34, Color(0.1, 0.22, 0.42), 0.003)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var lines := []
	for r in routes:
		lines.append("%3d   har %d daq" % [r, interval(r)])
	lines.append("")
	lines.append("05:30 - 23:30")
	var tl := _lbl(root, "\n".join(lines), Vector3(1.55, 1.4, -0.725), 26, Color(0.12, 0.12, 0.14), 0.003)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tl.width = 220.0
	tl.autowrap_mode = TextServer.AUTOWRAP_OFF
	return {"node": root, "rows": rows, "back": back, "routes": routes, "p": p}

## Eng yaqin ikki avtobus: "67  3 daq".
func soonest(b: Dictionary, hour: float) -> Array:
	var list := []
	for r in b["routes"]:
		var m := eta(int(r), hour)
		if m >= 0:
			list.append([m, int(r)])
	list.sort()
	return list

func _refresh(b: Dictionary) -> void:
	var h: float = main.state.hour
	var list := soonest(b, h)
	var txt := ""
	if list.is_empty():
		txt = "REYS YO'Q\nERTALAB 05:30"
	else:
		var rows := []
		for i in mini(2, list.size()):
			var m: int = list[i][0]
			rows.append("%3d  %s" % [list[i][1], "KELYAPTI" if m <= 1 else "%d DAQ" % m])
		txt = "\n".join(rows)
	(b["rows"] as Label3D).text = txt
	(b["back"] as Label3D).text = txt

## Transport: o'yinchi kutayotgan bekatdagi eng yaqin yo'nalish (avtobus raqami uchun).
func next_route(p: Vector2) -> int:
	var best := -1
	var bd := 30.0
	for k in boards:
		var b: Dictionary = boards[k]
		var d: float = (b["p"] as Vector2).distance_to(p)
		if d < bd:
			var l := soonest(b, float(main.state.hour))
			if not l.is_empty():
				best = int(l[0][1])
				bd = d
	return best
