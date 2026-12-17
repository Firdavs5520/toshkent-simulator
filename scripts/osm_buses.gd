extends Node3D
const SpikeLog = preload("res://scripts/spike_log.gd")
const RoadGraph = preload("res://scripts/road_graph.gd")
## Shayxontohur avtobuslari (master 878-919 asosi): haqiqiy OSM yo'nalishlari bo'ylab o'z avtobus
## modelimiz yuradi, haqiqiy bekatlarda to'xtaydi, eshiklarini ochadi; o'yinchi minadi va tushadi.
## Faqat o'yinchi atrofida (350 m) bir nechta avtobus jonli bo'ladi; qolgani jadval (bus_tablo) orqali.
##
## O'yin threadi bilan kelishilgan API (city.buses):
##   stops_near(p, r) -> [{p, name, refs}]          request_bus(stop_p, ref) -> Node3D
##   board_player(bus) -> bool   ride_to(bus, stop_p)   request_stop(bus)   refuse(bus)
##   route_of(bus) -> {ref, name}   next_stop_name() -> String   riding: Node3D yoki null
##   signallar: arrived(bus, stop_p, name), departed(bus, stop_p), fare(bus, amount),
##              player_alighted(stop_p, name) (ride_to va request_stop oxirida)

signal arrived(bus: Node3D, stop_p: Vector2, stop_name: String)
signal departed(bus: Node3D, stop_p: Vector2)
signal fare(bus: Node3D, amount: int)
signal player_alighted(stop_p: Vector2, stop_name: String)

const MODEL_PATH := "res://assets/vehicles/avtobus.glb"
const MAX_ACTIVE := 6
const NEAR_R := 350.0
const CRUISE := 10.5          # m/s (~38 km/soat)
const DWELL := 9.0
const FARE := 2000
const STEP := 4.0             # yo'l nuqtalari oralig'i (m)

var city
var lines: Array = []        # {ref, name, last, path: PackedVector2Array, cum: PackedFloat32Array, len, stops: [{s, p, name}]}
var active: Array = []       # avtobus holatlari (lug'at)
var riding: Node3D = null
var obstacles: Array = []    # osm_traffic uchun: {p, f, spd}
var stats := {}
var _model: PackedScene
var _spawn_t := 0.0
var _ride := {}              # {bus: dict, target: int (bekat indeksi)}
var _refused := {}


func setup(c) -> void:
	city = c
	if ResourceLoader.exists(MODEL_PATH):
		_model = load(MODEL_PATH)
	for rt in city.bus_routes:
		var ln := _make_line(rt)
		if not ln.is_empty():
			lines.append(ln)
	stats = {"lines": lines.size()}


func _main():
	return get_tree().current_scene if is_inside_tree() else null


## Yo'nalish: bekati eng ko'p bo'lagi, 4 m qadamda, o'ng qatorga surilgan; bekatlar yo'l bo'yicha masofasi bilan.
func _make_line(rt: Dictionary) -> Dictionary:
	var best: PackedVector2Array
	var bn := -1
	for part: PackedVector2Array in rt["parts"]:
		var n := 0
		for st in rt["stops"]:
			if _dist_to_line(part, st[0]) < 35.0:
				n += 1
		if n > bn:
			bn = n
			best = part
	if bn < 2:
		return {}
	var dense := _resample(best, STEP)
	var path := PackedVector2Array()
	path.resize(dense.size())
	var g = city.graph
	for i in dense.size():
		var a := dense[maxi(i - 1, 0)]
		var b := dense[mini(i + 1, dense.size() - 1)]
		var d := (b - a).normalized()
		var off := 1.8
		var nr: Dictionary = g.nearest_road(dense[i], 14.0)
		if not nr.is_empty():
			var e: int = nr["edge"]
			var cw: float = g.carriage_width(e)
			var one_way: bool = g.e_f[e] == 0 or g.e_bk[e] == 0
			off = maxf(1.6, cw / 2.0 - 1.75) if one_way else clampf(cw / 2.0 - 1.75, 1.6, cw / 2.0)
			if not one_way and g.e_med[e] > 0.0:
				off = g.e_med[e] / 2.0 + 1.75
		path[i] = dense[i] + Vector2(-d.y, d.x) * off
	var cum := PackedFloat32Array()
	cum.resize(path.size())
	for i in range(1, path.size()):
		cum[i] = cum[i - 1] + path[i].distance_to(path[i - 1])
	var stops: Array = []
	for st in rt["stops"]:
		var pr := _project(path, cum, st[0])
		if pr[1] < 35.0 and pr[0] > 5.0 and pr[0] < cum[cum.size() - 1] - 5.0:
			var dup := false
			for o in stops:
				if absf(float(o["s"]) - pr[0]) < 40.0:
					dup = true
			if not dup:
				stops.append({"s": pr[0], "p": st[0], "name": st[1] if st[1] != "" else "Bekat"})
	stops.sort_custom(func(x, y): return x["s"] < y["s"])
	if stops.size() < 2:
		return {}
	var last := String(rt["name"]).get_slice("=>", 1).strip_edges() if "=>" in String(rt["name"]) else String(stops[stops.size() - 1]["name"])
	var bb := Rect2(path[0], Vector2.ZERO)
	for q in path:
		bb = bb.expand(q)
	return {"ref": rt["ref"], "name": rt["name"], "last": last, "path": path, "cum": cum, "len": cum[cum.size() - 1], "stops": stops, "bb": bb}


static func _resample(line: PackedVector2Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array([line[0]])
	var carry := 0.0
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var L := a.distance_to(b)
		var t := step - carry
		while t <= L:
			out.append(a.lerp(b, t / L))
			t += step
		carry = L - (t - step)
	if out[out.size() - 1].distance_to(line[line.size() - 1]) > 0.5:
		out.append(line[line.size() - 1])
	return out


static func _dist_to_line(line: PackedVector2Array, p: Vector2) -> float:
	var bd := INF
	for i in line.size() - 1:
		bd = minf(bd, p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])))
	return bd


## [s, masofa]: p ning yo'ldagi proyeksiyasi.
static func _project(path: PackedVector2Array, cum: PackedFloat32Array, p: Vector2) -> Array:
	var bd := INF
	var bs := 0.0
	for i in path.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, path[i], path[i + 1])
		var d := q.distance_to(p)
		if d < bd:
			bd = d
			bs = cum[i] + q.distance_to(path[i])
	return [bs, bd]


static func _at(ln: Dictionary, s: float) -> Vector2:
	var cum: PackedFloat32Array = ln["cum"]
	var path: PackedVector2Array = ln["path"]
	s = clampf(s, 0.0, float(ln["len"]))
	var i := clampi(int(s / STEP), 0, path.size() - 2)
	while i > 0 and cum[i] > s:
		i -= 1
	while i < path.size() - 2 and cum[i + 1] < s:
		i += 1
	var seg := maxf(cum[i + 1] - cum[i], 0.001)
	return path[i].lerp(path[i + 1], clampf((s - cum[i]) / seg, 0.0, 1.0))


# ============================================================ jonli avtobuslar

func _spawn(ln: Dictionary, s: float) -> Dictionary:
	if _model == null:
		return {}
	var n: Node3D = _model.instantiate()
	n.name = "avtobus_" + String(ln["ref"])
	n.set_meta("ref", ln["ref"])
	add_child(n)
	for sg in ["sign_front", "sign_side", "sign_rear"]:
		var at := n.find_child(sg, true, false) as Node3D
		if at == null:
			continue
		var lb := Label3D.new()
		lb.text = "%s  %s" % [ln["ref"], ln["last"]] if sg != "sign_rear" else String(ln["ref"])
		lb.font_size = 44 if sg != "sign_rear" else 64
		lb.pixel_size = 0.0032 if sg == "sign_side" else 0.004
		lb.modulate = Color(1.0, 0.62, 0.12)
		lb.outline_size = 0
		lb.shaded = false
		lb.double_sided = false
		lb.visibility_range_end = 90.0
		n.add_child(lb)
		lb.position = at.position
		if sg == "sign_front":
			lb.position += Vector3(0, 0, 0.03)
		elif sg == "sign_rear":
			lb.position += Vector3(0, 0, -0.03)
			lb.rotation.y = PI
		else:
			lb.position += Vector3(-0.02, 0, 0)
			lb.rotation.y = -PI / 2.0
	var next_i := 0
	var stops: Array = ln["stops"]
	while next_i < stops.size() and float(stops[next_i]["s"]) < s + 1.0:
		next_i += 1
	var b := {"node": n, "line": ln, "s": s, "v": CRUISE * 0.7, "state": "drive", "t": 0.0, "next": next_i,
		"door": 0.0, "doors": [], "wheels": [], "ob": [{"p": Vector2.ZERO, "f": Vector2.RIGHT, "spd": 0.0}, {"p": Vector2.ZERO, "f": Vector2.RIGHT, "spd": 0.0}]}
	for i in 3:
		for sd in ["a", "b"]:
			var d := n.find_child("door%d%s" % [i + 1, sd], true, false) as Node3D
			if d:
				b["doors"].append([d, d.position, 1.0 if sd == "a" else -1.0])
	for w in ["wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"]:
		var wn := n.find_child(w, true, false) as Node3D
		if wn:
			b["wheels"].append(wn)
	active.append(b)
	obstacles.append_array(b["ob"])
	_pose(b)
	return b


func _despawn(b: Dictionary) -> void:
	if riding == b["node"]:
		return
	for o in b["ob"]:
		obstacles.erase(o)
	(b["node"] as Node).queue_free()
	active.erase(b)


func _pose(b: Dictionary) -> void:
	var ln: Dictionary = b["line"]
	var s: float = b["s"]
	var front := _at(ln, s + 2.5)
	var rear := _at(ln, s - 5.0)
	var c := (front + rear) * 0.5
	var f := (front - rear).normalized()
	if f == Vector2.ZERO:
		f = Vector2.RIGHT
	var n: Node3D = b["node"]
	var fz := Vector3(f.x, 0, f.y)
	n.global_transform = Transform3D(Basis(Vector3.UP.cross(fz), Vector3.UP, fz), Vector3(c.x, city.Y_ROAD, c.y))
	b["ob"][0]["p"] = c
	b["ob"][0]["f"] = f
	b["ob"][0]["spd"] = b["v"]
	b["ob"][1]["p"] = rear
	b["ob"][1]["f"] = f
	b["ob"][1]["spd"] = b["v"]


func _process(delta: float) -> void:
	SpikeLog.begin("osm_buses:p")
	_sl_process(delta)
	SpikeLog.end()


func _physics_process(_d: float) -> void:
	if riding != null:
		_ride_follow(_main())


func _sl_process(delta: float) -> void:
	var m = _main()
	if m == null or not ("running" in m) or not m.running or lines.is_empty():
		return
	var pp: Vector3 = m.player_pos() if m.has_method("player_pos") else Vector3.ZERO
	var p2 := Vector2(pp.x, pp.z)
	delta = minf(delta, 0.3)       # sekin kadrda avtobus bekatni sakrab o'tmasin
	if m.get("traffic") != null and "extra_obstacles" in m.traffic and m.traffic.extra_obstacles != obstacles:
		m.traffic.extra_obstacles = obstacles
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = 2.0
		_maintain(p2)
	for b in active.duplicate():
		_drive(b, delta, p2, m)
	if riding != null:
		_ride_follow(m)


## Atrofdagi yo'nalishlarda avtobuslar soni: uzoqlashganini olib tashlash, yangisini ko'rinmas joyda qo'yish.
func _maintain(p2: Vector2) -> void:
	for b in active.duplicate():
		var bp: Vector2 = b["ob"][0]["p"]
		if (bp.distance_to(p2) > NEAR_R + 120.0 or float(b["s"]) >= float(b["line"]["len"]) - 3.0) and riding != b["node"]:
			_despawn(b)
	if active.size() >= MAX_ACTIVE:
		return
	var cand: Array = []
	for ln in lines:
		if not (ln["bb"] as Rect2).grow(NEAR_R * 0.7).has_point(p2):
			continue
		var pr := _project(ln["path"], ln["cum"], p2)
		if pr[1] < NEAR_R * 0.7:
			cand.append([ln, pr[0]])
	if cand.is_empty():
		return
	var pick: Array = cand[randi() % cand.size()]
	var ln: Dictionary = pick[0]
	for b in active:
		if b["line"] == ln:
			return          # shu yo'nalishda allaqachon bitta bor (oraliq 8-12 daqiqa, master 884)
	var s := maxf(0.0, float(pick[1]) - 260.0)
	if _at(ln, s).distance_to(p2) < 140.0:
		return              # ko'z oldida paydo bo'lmasin
	_spawn(ln, s)


func _drive(b: Dictionary, delta: float, p2: Vector2, m) -> void:
	var ln: Dictionary = b["line"]
	var stops: Array = ln["stops"]
	var s: float = b["s"]
	var n: Node3D = b["node"]
	if b["state"] == "dwell":
		b["t"] = float(b["t"]) - delta
		b["door"] = minf(1.0, float(b["door"]) + delta * 0.8)
		if float(b["t"]) <= 1.6:
			b["door"] = maxf(0.0, float(b["door"]) - delta * 2.4)
		if float(b["t"]) <= 0.0:
			b["door"] = 0.0
			b["state"] = "drive"
			var st: Dictionary = stops[int(b["next"]) - 1]
			departed.emit(n, st["p"])
		_doors(b)
		return
	var target := CRUISE
	var why := ""
	var f: Vector2 = b["ob"][0]["f"]
	var front := _at(ln, s + 2.5)
	# bekat
	var ni: int = b["next"]
	if ni < stops.size():
		var ds: float = float(stops[ni]["s"]) - s
		if ds < 45.0:
			target = minf(target, maxf(0.6, ds * 0.32))
		if ds < 0.8 and b["v"] < 2.0 or ds <= 0.01:
			b["state"] = "dwell"
			b["v"] = 0.0
			b["t"] = DWELL
			b["next"] = ni + 1
			var st: Dictionary = stops[ni]
			arrived.emit(n, st["p"], st["name"])
			if not _ride.is_empty() and _ride["bus"] == b and int(_ride["target"]) == ni:
				_alight(b, st, m)
			return
	# svetofor (har 0.25 s da tekshiriladi)
	b["lt"] = float(b.get("lt", 0.0)) - delta
	if float(b["lt"]) <= 0.0:
		b["lt"] = 0.25
		b["ls"] = city.light_state_for(front, f, 45.0)
	var ls: Dictionary = b.get("ls", {})
	if not ls.is_empty() and not bool(ls.get("night", false)):
		var stop_at := float(ls["dist"]) - 11.0
		if (ls["state"] == "red" or (ls["state"] == "yellow" and stop_at > 6.0)) and stop_at > -1.0:
			target = minf(target, maxf(0.0, stop_at * 0.45))
			why = "light"
	# oldidagi mashinalar va o'yinchi
	# qulf buzgich: yashil chiroqda mashina oldida 8 s qotib qolsa, 4 s davomida mashinalarga qaramaydi
	# (trafik mashinasi avtobus nuqtasini ko'rib to'xtab qolishi bilan o'zaro kutish bo'lardi)
	b["ghost"] = maxf(0.0, float(b.get("ghost", 0.0)) - delta)
	if m.get("traffic") != null and "cars" in m.traffic and float(b["ghost"]) <= 0.0:
		for c in m.traffic.cars:
			var d: Vector2 = (c["p"] as Vector2) - front
			var ah := d.dot(f)
			if ah > 0.0 and ah < 20.0 and absf(d.cross(f)) < 2.0:
				target = minf(target, maxf(0.0, (ah - 5.0) * 0.5))
				why = "car"
	var dp := p2 - front
	var ap := dp.dot(f)
	if ap > 0.0 and ap < 14.0 and absf(dp.cross(f)) < 2.4 and riding != n:
		target = 0.0
		why = "player"
	b["why"] = why
	if why == "car" and float(b["v"]) < 0.5:
		b["jam"] = float(b.get("jam", 0.0)) + delta
		if float(b["jam"]) > 8.0:
			b["jam"] = 0.0
			b["ghost"] = 4.0
	elif why != "light":
		b["jam"] = 0.0
	var v: float = b["v"]
	v = move_toward(v, target, (1.3 if target > v else 3.2) * delta)
	b["v"] = v
	var ns := s + v * delta
	if ni < stops.size():
		ns = minf(ns, float(stops[ni]["s"]))    # bekatni o'tkazib yubormaydi
	b["s"] = ns
	_pose(b)
	for w in b["wheels"]:
		(w as Node3D).rotate_object_local(Vector3.RIGHT, v * delta / 0.5)


func _doors(b: Dictionary) -> void:
	var k: float = b["door"]
	for d in b["doors"]:
		(d[0] as Node3D).position = (d[1] as Vector3) + Vector3(-0.1 * minf(k * 3.0, 1.0), 0, float(d[2]) * 0.55 * k)


# ============================================================ API (o'yin threadi)

## p atrofidagi bekatlar (bir joydagi turli yo'nalishlar birlashtirilgan).
func stops_near(p: Vector2, r := 60.0) -> Array:
	var out: Array = []
	for ln in lines:
		for st in ln["stops"]:
			var sp: Vector2 = st["p"]
			if sp.distance_to(p) > r:
				continue
			var hit := false
			for o in out:
				if (o["p"] as Vector2).distance_to(sp) < 30.0:
					if not ln["ref"] in o["refs"]:
						(o["refs"] as Array).append(ln["ref"])
					hit = true
					break
			if not hit:
				out.append({"p": sp, "name": st["name"], "refs": [ln["ref"]]})
	out.sort_custom(func(a, b): return (a["p"] as Vector2).distance_to(p) < (b["p"] as Vector2).distance_to(p))
	return out


## Shu bekatga ~30 s ichida avtobus keladi (yo'q bo'lsa yo'l bo'yicha 170 m oldinda paydo bo'ladi).
func request_bus(stop_p: Vector2, ref := "") -> Node3D:
	var best_ln := {}
	var best_si := -1
	for ln in lines:
		if ref != "" and String(ln["ref"]) != ref:
			continue
		var stops: Array = ln["stops"]
		for i in stops.size():
			if (stops[i]["p"] as Vector2).distance_to(stop_p) < 40.0:
				best_ln = ln
				best_si = i
				break
		if best_si >= 0:
			break
	if best_si < 0:
		return null
	var st_s: float = best_ln["stops"][best_si]["s"]
	for b in active:
		if b["line"] == best_ln and float(b["s"]) <= st_s and st_s - float(b["s"]) < 220.0:
			return b["node"]
	var b := _spawn(best_ln, maxf(0.0, st_s - 170.0))   # ~30 s ichida yetib keladi
	return b.get("node")


## O'yinchi avtobusga chiqadi (eshiklar ochiq bo'lishi kerak). fare signali to'lovni o'yin tomoniga beradi;
## pul yetmasa o'yin refuse(bus) chaqiradi va bu funksiya false qaytaradi.
func board_player(bus: Node3D) -> bool:
	var b := _dict(bus)
	if b.is_empty() or b["state"] != "dwell":
		return false
	_refused.erase(bus)
	fare.emit(bus, FARE)
	if _refused.has(bus):
		_refused.erase(bus)
		return false
	riding = bus
	b["t"] = maxf(float(b["t"]), 3.0)
	var m = _main()
	if m != null and m.get("foot") != null:
		m.foot.visible = false     # fizikasi ishlaydi (main uni yuritadi), joyini har kadr o'rindiqqa qo'yamiz
	return true


func refuse(bus: Node3D) -> void:
	_refused[bus] = true


## Shu bekatda avtomatik tushish (player_alighted signali).
func ride_to(bus: Node3D, stop_p: Vector2) -> void:
	var b := _dict(bus)
	if b.is_empty():
		return
	var stops: Array = b["line"]["stops"]
	var bi := -1
	var bd := INF
	for i in range(int(b["next"]), stops.size()):
		var d := (stops[i]["p"] as Vector2).distance_to(stop_p)
		if d < bd:
			bd = d
			bi = i
	if bi < 0:
		bi = stops.size() - 1
	_ride = {"bus": b, "target": bi}


## "To'xtash" tugmasi: keyingi bekatda tushadi.
func request_stop(bus: Node3D) -> void:
	var b := _dict(bus)
	if b.is_empty():
		return
	var stops: Array = b["line"]["stops"]
	_ride = {"bus": b, "target": mini(int(b["next"]), stops.size() - 1)}
	if b["state"] == "dwell":
		_alight(b, stops[int(b["next"]) - 1], _main())


func route_of(bus: Node3D) -> Dictionary:
	var b := _dict(bus)
	return {} if b.is_empty() else {"ref": b["line"]["ref"], "name": b["line"]["name"]}


func next_stop_name() -> String:
	if riding == null:
		return ""
	var b := _dict(riding)
	if b.is_empty():
		return ""
	var stops: Array = b["line"]["stops"]
	var i := int(b["next"])
	return String(stops[i]["name"]) if i < stops.size() else ""


func _dict(bus: Node3D) -> Dictionary:
	for b in active:
		if b["node"] == bus:
			return b
	return {}


## Minib ketayotganda o'yinchi o'rindiqda (kamera o'yinchini kuzatadi).
func _ride_follow(m) -> void:
	if m == null or m.get("foot") == null or not is_instance_valid(riding):
		riding = null
		return
	var seat := riding.find_child("cam_inside", true, false) as Node3D
	m.foot.global_position = seat.global_position - Vector3(0, 1.6, 0) if seat else riding.global_position
	if "velocity" in m.foot:
		m.foot.velocity = Vector3.ZERO
	var b := _dict(riding)
	if b.is_empty() or (float(b["s"]) >= float(b["line"]["len"]) - 4.0):
		var stops: Array = b["line"]["stops"] if not b.is_empty() else []
		_alight(b, stops[stops.size() - 1] if not stops.is_empty() else {"p": Vector2(riding.global_position.x, riding.global_position.z), "name": ""}, m)


func _alight(b: Dictionary, st: Dictionary, m) -> void:
	if riding == null:
		_ride = {}
		return
	var sp: Vector2 = st["p"]
	if m != null and m.get("foot") != null:
		m.foot.visible = true
		var out := Vector3(sp.x, city.Y_WALK + 0.1, sp.y)
		var dr := riding.find_child("door2a", true, false) as Node3D
		if dr != null:         # o'rta eshikdan tashqariga, trotuar tomonga (eshiklar -X tomonda)
			out = dr.global_position - riding.global_transform.basis.x.normalized() * 1.6
			out.y = city.Y_WALK + 0.1
		m.foot.global_position = out
		if "velocity" in m.foot:
			m.foot.velocity = Vector3.ZERO
	riding = null
	_ride = {}
	if not b.is_empty():
		b["t"] = maxf(float(b["t"]), 4.0)
	player_alighted.emit(sp, String(st.get("name", "")))
