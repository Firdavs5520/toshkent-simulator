extends Node
const SpikeLog = preload("res://scripts/spike_log.gd")
## Dunyo xavfsizligi va "tirik" to'siqlar (182-185, 188):
## - daraxt va chiroq ustunlari endi to'siq: sekin urilsa to'xtatadi, tez urilsa sinib yiqiladi
##   (kommunal xizmat bir necha daqiqadan keyin, o'yinchi uzoqda bo'lganda tiklaydi);
## - mashina yoki o'yinchi bino ichida qolib ketsa, eng yaqin yo'lga chiqariladi;
## - yer ostiga tushib ketish yoki osmonga uchib ketish bo'lsa, xavfsiz joyga qaytariladi.

const CELL := 16.0
const BREAK_SPEED := 13.0      # m/s (~47 km/soat) dan tez urilsa sinadi
const REPAIR_TIME := 240.0     # soniya

var main
var _grid := {}                # Vector2i -> Array of obstacle index
var _obs: Array = []           # {p: Vector2, r, kind: "tree"/"poplar"/"pine"/"lamp", i: indeks, broken: bool, t}
var _orig := {}                # [mm_key, inst] -> Transform3D
var _prev_car := Vector3.ZERO
var _inside_t := 0.0
var _foot_inside_t := 0.0
var broken_count := 0

func setup(m) -> void:
	main = m
	var c = m.city
	var nt: int = c.tree_points.size()
	var np: int = c.poplar_points.size()
	for i in nt:
		_add(c.tree_points[i], 0.45, "tree", i)
	for j in np:
		_add(c.poplar_points[j], 0.35, "poplar", j)
	for k in c.pine_points.size():
		_add(c.pine_points[k], 0.3, "pine", k)
	for i in c._lamp_pts.size():
		var q: Vector3 = c._lamp_pts[i]
		_add(Vector2(q.x, q.z), 0.16, "lamp", i)

func _add(p: Vector2, r: float, kind: String, i: int) -> void:
	_obs.append({"p": p, "r": r, "kind": kind, "i": i, "broken": false, "t": 0.0})
	var key := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
	if not _grid.has(key):
		_grid[key] = []
	_grid[key].append(_obs.size() - 1)

## Atrofdagi to'siqlar (sinmaganlari).
func near(p: Vector2, rad: float) -> Array:
	var out := []
	var a := Vector2i(floori((p.x - rad) / CELL), floori((p.y - rad) / CELL))
	var b := Vector2i(floori((p.x + rad) / CELL), floori((p.y + rad) / CELL))
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for oi in _grid.get(Vector2i(x, y), []):
				var o: Dictionary = _obs[oi]
				if not o["broken"] and (o["p"] as Vector2).distance_to(p) < rad + float(o["r"]):
					out.append(o)
	return out

func _physics_process(delta: float) -> void:
	SpikeLog.begin("safety:ph")
	_sl_physics_process(delta)
	SpikeLog.end()

func _sl_physics_process(delta: float) -> void:
	if main == null or not main.running:
		return
	if main.mode == "car":
		_car_obstacles()
		_car_inside(delta)
	else:
		_foot_obstacles()
		_foot_inside(delta)
	_rescue()
	_prev_car = main.car.position
	_repair(delta)

# ---------- mashina va to'siqlar (182) ----------

func _car_obstacles() -> void:
	var car = main.car
	var hl: float = float(car.spec["L"]) * 0.5
	var hw: float = float(car.spec["W"]) * 0.5
	var cp: Vector3 = car.position
	var inv: Transform3D = car.global_transform.affine_inverse()
	for o in near(Vector2(cp.x, cp.z), hl + 1.0):
		var pp: Vector2 = o["p"]
		var loc: Vector3 = inv * Vector3(pp.x, 0.5, pp.y)
		var r: float = o["r"]
		if absf(loc.x) > hw + r or absf(loc.z) > hl + r:
			continue
		var sp: float = absf(float(car.v))
		if sp > BREAK_SPEED or (o["kind"] == "lamp" and sp > BREAK_SPEED * 0.75) or (car.is_two() and o["kind"] != "tree" and sp > BREAK_SPEED):
			_break(o, car.forward() * signf(float(car.v)))
			car.v = float(car.v) * 0.6
			main.apply_impact(sp * 0.45)
		else:
			# qattiq to'siq: orqaga qaytarish (teleportdan keyingi eski joyga emas)
			if _prev_car.distance_to(car.position) < 10.0:
				car.position = _prev_car
			if sp > 3.0:
				main.apply_impact(sp * 0.8)
			car.v = -float(car.v) * 0.2
		return

func _foot_obstacles() -> void:
	var f: CharacterBody3D = main.foot
	var p2 := Vector2(f.position.x, f.position.z)
	for o in near(p2, 0.4):
		var op: Vector2 = o["p"]
		var d: Vector2 = p2 - op
		var need: float = float(o["r"]) + 0.35
		if d.length() < need and d.length() > 0.001:
			var np: Vector2 = op + d.normalized() * need
			f.position.x = np.x
			f.position.z = np.y

## Daraxt yoki ustunni yiqitish: asosidan aylantiriladi.
func _break(o: Dictionary, dir: Vector3) -> void:
	o["broken"] = true
	o["t"] = REPAIR_TIME
	broken_count += 1
	var p: Vector2 = o["p"]
	var base := Vector3(p.x, 0, p.y)
	var axis := dir.cross(Vector3.UP).normalized()
	if axis.length() < 0.5:
		axis = Vector3.RIGHT
	var fall := Transform3D(Basis(axis, -1.35), base) * Transform3D(Basis(), -base)
	for pair in _insts(o):
		var mm = pair[0]
		var idx: int = pair[1]
		var key := [mm.get_instance_id(), idx]
		if not _orig.has(key):
			_orig[key] = mm.get_instance_transform(idx)
		mm.set_instance_transform(idx, fall * (_orig[key] as Transform3D))
	if o["kind"] == "lamp":
		main.hud.toast("Chiroq ustuni sindi: shahar xo'jaligi jarima yozdi", Color(1, 0.6, 0.35))
		main.state.add_money(-main.econ.price(150000), "Jarima: chiroq ustuni")
	else:
		main.hud.toast("Daraxt sindi: obodonlashtirish jarimasi", Color(1, 0.6, 0.35))
		main.state.add_money(-main.econ.price(100000), "Jarima: daraxt")

## To'siqqa tegishli MultiMesh nusxalari: [[mm, indeks], ...]
func _insts(o: Dictionary) -> Array:
	var c = main.city
	var mmd: Dictionary = c.tree_mm
	var i: int = o["i"]
	var nt: int = c.tree_points.size()
	var np: int = c.poplar_points.size()
	var out := []
	match String(o["kind"]):
		"tree":
			out.append([mmd.get("trunk"), i])
			for k in 3:
				out.append([mmd.get("crown"), i * 3 + k])
		"poplar":
			out.append([mmd.get("trunk"), nt + i])
			out.append([mmd.get("poplar"), i])
		"pine":
			out.append([mmd.get("trunk"), nt + np + i])
			for k in 2:
				out.append([mmd.get("pine"), i * 2 + k])
		"lamp":
			if c.lamp_mm.size() >= 2:   # real xaritada chiroqlar boshqacha quriladi
				out.append([c.lamp_mm[0], i])
				out.append([c.lamp_mm[1], i])
	return out.filter(func(e): return e[0] != null)

func _repair(delta: float) -> void:
	if broken_count == 0:
		return
	var pp: Vector3 = main.player_pos()
	for o in _obs:
		if not o["broken"]:
			continue
		o["t"] = float(o["t"]) - delta
		var p: Vector2 = o["p"]
		if float(o["t"]) <= 0.0 and Vector2(pp.x, pp.z).distance_to(p) > 120.0:
			o["broken"] = false
			broken_count -= 1
			for pair in _insts(o):
				var mm = pair[0]
				var key := [mm.get_instance_id(), pair[1]]
				if _orig.has(key):
					mm.set_instance_transform(int(pair[1]), _orig[key])
					_orig.erase(key)

# ---------- bino ichida qolib ketish (183, 185) ----------

## Binolar izi bo'yicha 64 m katakli indeks: har tekshiruvda o'n minglab izni aylanib chiqmaymiz (21 ms qotish edi).
const FP_CELL := 64.0
var _fp_grid := {}
var _fp_count := -1

func _fp_index() -> void:
	var fps: Array = main.city.footprints
	if fps.size() == _fp_count:
		return
	var from := _fp_count
	if fps.size() < _fp_count or _fp_count < 0:
		_fp_grid.clear()
		from = 0
	_fp_count = fps.size()
	var obbs: Array = main.city.footprint_obb
	for i in range(from, fps.size()):   # yangi qo'shilganlarnigina (plitkalar asta-sekin keladi)
		var rr: Rect2 = fps[i]
		if i < obbs.size():
			if float(obbs[i][3]) <= 3.0 or float(obbs[i][4]) <= 3.0:
				continue
		elif rr.size.x <= 6.0 or rr.size.y <= 6.0:
			continue
		var item
		var g: Rect2
		if i < obbs.size():
			# burilgan bino: tekshiruv o'z o'qlarida (avval to'g'ri to'rtburchak ko'chani ham "bino" deb hisoblardi)
			var o: Array = obbs[i]
			var hl: float = float(o[3]) - 1.0
			var hw: float = float(o[4]) - 1.0
			var c := cos(float(o[2]))
			var sn := sin(float(o[2]))
			var ex := absf(c) * hl + absf(sn) * hw
			var ez := absf(sn) * hl + absf(c) * hw
			g = Rect2(float(o[0]) - ex, float(o[1]) - ez, ex * 2.0, ez * 2.0)
			item = PackedFloat32Array([float(o[0]), float(o[1]), c, sn, hl, hw])
		else:
			g = rr.grow(-1.0)
			item = g
		for cx in range(int(floor(g.position.x / FP_CELL)), int(floor(g.end.x / FP_CELL)) + 1):
			for cz in range(int(floor(g.position.y / FP_CELL)), int(floor(g.end.y / FP_CELL)) + 1):
				var k := Vector2i(cx, cz)
				if not _fp_grid.has(k):
					_fp_grid[k] = []
				(_fp_grid[k] as Array).append(item)

func _inside(p: Vector3) -> bool:
	if p.y > 2.0:
		return false
	_fp_index()
	var q := Vector2(p.x, p.z)
	var cell: Array = _fp_grid.get(Vector2i(int(floor(q.x / FP_CELL)), int(floor(q.y / FP_CELL))), [])
	for r in cell:
		if r is Rect2:
			if (r as Rect2).has_point(q):
				return true
		else:
			var o: PackedFloat32Array = r
			var dx := q.x - o[0]
			var dz := q.y - o[1]
			if absf(dx * o[2] + dz * o[3]) < o[4] and absf(-dx * o[3] + dz * o[2]) < o[5]:
				return true
	return false

## Bino ichida bo'lmagan eng yaqin nuqta (missiya va do'kon belgilari ko'chada tursin).
func free_point(p: Vector2) -> Vector2:
	if not _inside(Vector3(p.x, 0, p.y)):
		return p
	for r in [3.0, 6.0, 9.0, 12.0, 16.0, 20.0, 25.0, 30.0]:
		for k in 16:
			var a := TAU * k / 16.0
			var q: Vector2 = p + Vector2(cos(a), sin(a)) * float(r)
			if not _inside(Vector3(q.x, 0, q.y)):
				return q
	return p

func _car_inside(delta: float) -> void:
	if Engine.get_physics_frames() % 10 != 0:
		return
	if _inside(main.car.position):
		_inside_t += delta * 10.0
		if _inside_t > 0.5:
			_inside_t = 0.0
			_to_road(main.car)
			main.hud.toast("Mashina yo'lga qaytarildi", Color(0.6, 0.9, 1))
	else:
		_inside_t = 0.0

func _foot_inside(delta: float) -> void:
	if Engine.get_physics_frames() % 10 != 0 or main.in_prison > 0.0:
		return
	if _inside(main.foot.position):
		_foot_inside_t += delta * 10.0
		if _foot_inside_t > 0.5:
			_foot_inside_t = 0.0
			_to_road(main.foot)
	else:
		_foot_inside_t = 0.0

func _to_road(n: Node3D) -> void:
	var p := Vector2(n.position.x, n.position.z)
	if n == main.foot:
		# piyoda: eng yaqin bino tashqarisidagi nuqtaga (uzoq chorrahaga emas)
		var fp := free_point(p)
		if fp != p:
			n.position = Vector3(fp.x, 0.3, fp.y)
			n.reset_physics_interpolation()
			return
	# haqiqiy xaritada: eng yaqin ko'cha nuqtasiga, o'ng bo'lakka (chorrahaga emas: u yuzlab metr narida bo'lishi mumkin)
	if main.real_map:
		var nr: Dictionary = main.city.graph.nearest_road(p, 300.0, 1)
		if not nr.is_empty():
			var g = main.city.graph
			var e: int = nr["edge"]
			var d: Vector2 = nr["dir"]
			if int(g.e_f[e]) == 0:
				d = -d
			var rt := Vector2(-d.y, d.x)
			var q: Vector2 = nr["point"]
			if n == main.foot:
				q += rt * (g.carriage_width(e) * 0.5 + g.e_sw[e] * 0.5)
				n.position = Vector3(q.x, 0.3, q.y)
			else:
				q += rt * (float(g.e_med[e]) * 0.5 + float(g.e_lw[e]) * 0.5)
				n.position = Vector3(q.x, 0.0, q.y)
				main.car.heading = atan2(d.x, d.y)
				main.car.v = 0.0
			n.reset_physics_interpolation()
			return
	var id: int = main.nav.nearest(p)
	var q: Vector2 = main.nav.pos[id]
	n.position = Vector3(q.x + 6.0, 0.3 if n == main.foot else 0.0, q.y + 6.0)
	if n == main.car:
		main.car.v = 0.0
	n.reset_physics_interpolation()

# ---------- yerga tushib ketish yoki uchib ketish (184) ----------

func _rescue() -> void:
	var f: CharacterBody3D = main.foot
	if main.mode == "foot" and (f.position.y < -1.5 or f.position.y > 80.0):
		f.velocity = Vector3.ZERO
		_to_road(f)
		main.hud.toast("Siz xavfsiz joyga qaytarildingiz", Color(0.6, 0.9, 1))
	var c: Node3D = main.car
	if absf(c.position.y) > 0.5 or not c.position.is_finite():
		c.position = _prev_car if _prev_car.is_finite() else Vector3.ZERO
		c.position.y = 0.0
