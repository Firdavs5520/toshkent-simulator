extends Node3D
## Radarlar va jarima kameralari (Radarlar 1-30) haqiqiy xaritada (OSM yo'l grafi).
## Turlari: tezlik kamerasi (ustunda yoki yo'l ustidagi ramkada), svetofor kamerasi (qizilda o'tish),
## o'rtacha tezlik (ikki kamera orasida), yashirin radar (belgisiz). Kamera faqat o'z yo'nalishini ko'radi (9),
## +10 km/soat kechiradi (10), chaqnaydi va "chiq" etadi (11), kechasi infraqizil nuqta (13),
## jarima bir necha daqiqadan keyin SMS bo'lib keladi: tezlik, joy, vaqt va surat bilan (14),
## miqdor bazaviy hisoblash miqdoriga o'xshash (15), tez to'lasangiz 50% chegirma (16), to'lanmasa oshadi (17).
## Modellarni o'zimiz yasaymiz (30): ko'rinadigan 14 ta kamera hovuzi o'yinchi atrofida joylashadi (FPS uchun).

const Lang = preload("res://scripts/lang.gd")
const UI = preload("res://scripts/ui_kit.gd")
const RoadGraph = preload("res://scripts/road_graph.gd")

## O'yin ichidagi "BHM" (bazaviy hisoblash miqdoriga o'xshash), so'm.
const BHM := 375000
const TOLERANCE := 10.0      # km/soat (10)
const POOL := 14
const SHOW_R := 420.0
const WARN_R := 300.0
const DISC_DAYS := 2         # o'yin kunlari: shu muddatda to'lasa 50% chegirma (16)
const CELL := 160.0

var main
var graph
var cams: Array = []          # {id, type, pos, dir, edge, limit, half, name, pair, hidden, gantry}
var _grid := {}
var _pool: Array = []         # [{node, sign, cam_i, flash, ir}]
var _assign_t := 0.0
var _prev_s := {}             # cam id -> oldingi bo'ylama masofa
var _avg_start := {}          # avg juftligi: boshlang'ich kamera id -> vaqt
var pending: Array = []       # kechiktirilgan SMS jarimalar
var photos := {}              # jarima id -> ImageTexture (telefonda ko'rsatish uchun)
var warn_cam := -1            # hozir ogohlantirilayotgan kamera
var warn_dist := 0.0
var _warned := {}
var _chk_t := 0.0
var _now := 0.0
var _shutter: AudioStreamWAV
var _snd: AudioStreamPlayer3D
var _ir_mat: StandardMaterial3D
var _plate_tex: ImageTexture
var flash_rect: ColorRect
var _photo_id := 0

func setup(m) -> void:
	main = m
	if not main.real_map or main.city.get("graph") == null:
		return
	graph = main.city.graph
	_place()
	_build_pool()
	_shutter = _make_shutter()
	_snd = AudioStreamPlayer3D.new()
	_snd.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	_snd.unit_size = 8.0
	_snd.max_distance = 90.0
	add_child(_snd)
	flash_rect = ColorRect.new()
	flash_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash_rect.color = Color(1, 1, 1, 0)
	main.ui_root.add_child(flash_rect)
	print("RADARS placed=", cams.size(), " real=", cams.filter(func(c): return c.get("real", false)).size())

# ---------------- joylashtirish (30) ----------------

static func limit_for(rank: int) -> int:
	return 40 if rank <= 1 else (80 if rank >= 5 else 70)

static func _h(i: int) -> int:
	var x := (i * 2654435761) & 0x7fffffff
	return (x ^ (x >> 13)) & 0x7fffffff

func _place() -> void:
	var real := _place_real()
	var n: int = graph.edge_count()
	var acc := 0.0
	for e in n:
		var rk: int = graph.e_rank[e]
		var L: float = graph.e_len[e]
		if rk < 3 or L < 140.0 or graph.e_ring[e] or graph.e_out(e):
			continue
		if _near_any(real, RoadGraph.sample(graph.e_pts[e], L * 0.55)[0], 300.0):
			continue   # shu joyda haqiqiy kamera bor
		acc += L
		# taxminan har 1.6 km katta ko'chada bitta kamera
		if acc < 1600.0 and _h(e) % 3 != 0:
			continue
		acc = 0.0
		var two: bool = int(graph.e_f[e]) > 0 and int(graph.e_bk[e]) > 0
		var fw: bool = int(graph.e_f[e]) > 0 and (not two or _h(e + 7) % 2 == 0)
		var line: PackedVector2Array = graph.e_pts[e]
		if not fw:
			line = line.duplicate()
			line.reverse()
		var hidden := _h(e + 3) % 9 == 4
		if L > 1100.0 and _h(e + 11) % 2 == 0:
			# o'rtacha tezlik: boshida va oxirida (4)
			var a := _add(e, line, L * 0.12, "avg_a", rk, false)
			var b := _add(e, line, L * 0.9, "avg_b", rk, false)
			cams[a]["pair"] = b
			cams[b]["pair"] = a
			cams[a]["pair_len"] = L * 0.78
			cams[b]["pair_len"] = L * 0.78
		else:
			_add(e, line, L * 0.55, "speed", rk, hidden)
	# svetofor kameralari (2): signalli chorrahalarning bir qismi, katta ko'chada
	for nd in graph.node_pos.size():
		if graph.node_signal[nd] == 0 or _h(nd + 101) % 4 != 0:
			continue
		for e in graph.node_edges[nd]:
			if graph.e_rank[e] < 3 or graph.e_len[e] < 60.0 or graph.e_out(e):
				continue
			# shu tugunga kirib keladigan yo'nalish
			var into_fw: bool = graph.e_b[e] == nd
			if (into_fw and int(graph.e_f[e]) == 0) or (not into_fw and int(graph.e_bk[e]) == 0):
				continue
			var line2: PackedVector2Array = graph.e_pts[e]
			if not into_fw:
				line2 = line2.duplicate()
				line2.reverse()
			var L2: float = graph.e_len[e]
			var cut: Vector2 = graph.e_cut[e]
			var stop := L2 - (cut.y if into_fw else cut.x) - 2.0
			var i := _add(e, line2, maxf(stop - 28.0, L2 * 0.4), "red", graph.e_rank[e], false)
			cams[i]["node"] = nd
			cams[i]["stop"] = stop
			cams[i]["fw"] = into_fw
			break
	for i in cams.size():
		var k := Vector2i(floori(cams[i]["pos"].x / CELL), floori(cams[i]["pos"].y / CELL))
		if not _grid.has(k):
			_grid[k] = []
		_grid[k].append(i)

## OSM dagi haqiqiy kameralar (build_city.py rsigns tur 4: speed_camera / surveillance) katta ko'chada (1111).
## Bir-biriga 40 m dan yaqinlari bitta hisoblanadi. Qaytaradi: qo'yilgan kameralar joyi.
func _place_real() -> Array:
	var out: Array = []
	var doc = main.city.get("doc") if main.city != null else null
	if doc == null:
		return out
	for q in doc.get("rsigns", []):
		if int(q[2]) != 4:
			continue
		var p := Vector2(float(q[0]), float(q[1]))
		if _near_any(out, p, 40.0):
			continue
		var r: Dictionary = graph.nearest_road(p, 25.0, 2)
		if r.is_empty():
			continue
		var e: int = int(r["edge"])
		var L: float = graph.e_len[e]
		var fw: bool = int(graph.e_f[e]) > 0
		var line: PackedVector2Array = graph.e_pts[e]
		var d: float = float(r["dist"])
		if not fw:
			line = line.duplicate()
			line.reverse()
			d = L - d
		var i := _add(e, line, clampf(d, 2.0, maxf(2.0, L - 2.0)), "speed", graph.e_rank[e], false)
		cams[i]["real"] = true
		out.append(p)
	return out

static func _near_any(pts: Array, p: Vector2, r: float) -> bool:
	for q in pts:
		if p.distance_to(q) < r:
			return true
	return false

func _add(e: int, line: PackedVector2Array, d: float, type: String, rk: int, hidden: bool) -> int:
	var smp: Array = RoadGraph.sample(line, d)
	var p: Vector2 = smp[0]
	var dir: Vector2 = smp[1]
	var nm: String = graph.e_name[e] if e < graph.e_name.size() else ""
	cams.append({"id": cams.size(), "type": type, "pos": p, "dir": dir, "edge": e, "limit": limit_for(rk),
		"half": graph.carriage_width(e) * 0.5, "name": nm, "pair": -1, "hidden": hidden, "gantry": rk >= 4 and graph.carriage_width(e) > 13.0,
		"line": line, "d": d})
	return cams.size() - 1

func near(p: Vector2, r: float) -> Array:
	var out := []
	var k0 := Vector2i(floori((p.x - r) / CELL), floori((p.y - r) / CELL))
	var k1 := Vector2i(floori((p.x + r) / CELL), floori((p.y + r) / CELL))
	for x in range(k0.x, k1.x + 1):
		for y in range(k0.y, k1.y + 1):
			for i in _grid.get(Vector2i(x, y), []):
				if (cams[i]["pos"] as Vector2).distance_to(p) < r:
					out.append(i)
	return out

## Minimap / GPS (20, 24): ko'rinadigan kameralar (yashirinlari yo'q).
func map_points(c: Vector2, r: float) -> Array:
	var out := []
	for i in near(c, r):
		if not cams[i]["hidden"]:
			out.append([cams[i]["pos"], cams[i]["dir"], cams[i]["type"]])
	return out

## Traffic AI uchun (12): shu nuqta oldida kamera bo'lsa uning chegarasi (m/s), aks holda -1.
func slow_limit(p: Vector2, f: Vector2, ahead := 70.0) -> float:
	for i in near(p, ahead):
		var c: Dictionary = cams[i]
		if c["hidden"] or (c["dir"] as Vector2).dot(f) < 0.7:
			continue
		var s := (p - (c["pos"] as Vector2)).dot(c["dir"])
		if s < 0.0 and s > -ahead:
			return float(c["limit"]) / 3.6
	return -1.0

## main._check_laws: shu chorraha yaqinida svetofor kamerasi bormi (2).
func red_cam_near(p: Vector2, f: Vector2) -> bool:
	for i in near(p, 45.0):
		var c: Dictionary = cams[i]
		if c["type"] == "red" and (c["dir"] as Vector2).dot(f) > 0.6:
			return true
	return false

# ---------------- modellar (o'zimiz yasaymiz) ----------------

func _mat(c: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func _mesh(mesh: Mesh, mat: Material, pos: Vector3, parent: Node3D, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

func _box(sz: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = sz
	return b

func _cyl(r0: float, r1: float, h: float, seg := 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r0
	c.bottom_radius = r1
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c

## Kamera korpusi: oq-kulrang quti, qora old oyna, soyabon, infraqizil panel, yon chiroq (1).
func _cam_head(parent: Node3D, steel: Material, body: Material) -> Dictionary:
	var glass := _mat(Color(0.03, 0.035, 0.045), 0.08, 0.6)
	var dark := _mat(Color(0.12, 0.13, 0.14), 0.5, 0.3)
	var head := Node3D.new()
	parent.add_child(head)
	_mesh(_box(Vector3(0.46, 0.4, 0.78)), body, Vector3(0, 0, 0), head)
	_mesh(_box(Vector3(0.5, 0.04, 0.9)), body, Vector3(0, 0.22, 0.06), head)      # soyabon
	_mesh(_box(Vector3(0.36, 0.26, 0.02)), glass, Vector3(0, 0.0, 0.4), head)     # obyektiv oynasi
	var lens := _mesh(_cyl(0.07, 0.07, 0.03, 16), glass, Vector3(-0.07, 0.02, 0.41), head, Vector3(PI / 2, 0, 0))
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ir := _mesh(_box(Vector3(0.12, 0.16, 0.02)), _ir_mat, Vector3(0.11, 0.0, 0.405), head)
	ir.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh(_box(Vector3(0.3, 0.12, 0.3)), dark, Vector3(0, -0.26, -0.1), head)     # kronshteyn
	_mesh(_box(Vector3(0.08, 0.05, 0.05)), steel, Vector3(0, -0.36, -0.1), head)
	var fl := OmniLight3D.new()
	fl.position = Vector3(0, 0, 0.6)
	fl.omni_range = 22.0
	fl.light_energy = 0.0
	fl.light_color = Color(1.0, 0.97, 0.92)
	fl.shadow_enabled = false
	head.add_child(fl)
	return {"head": head, "flash": fl}

func _build_pool() -> void:
	_ir_mat = _mat(Color(0.25, 0.02, 0.02), 0.3)
	_ir_mat.emission_enabled = true
	_ir_mat.emission = Color(1.0, 0.05, 0.03)
	_ir_mat.emission_energy_multiplier = 0.0
	var steel := _mat(Color(0.6, 0.62, 0.64), 0.42, 0.65)
	var body := _mat(Color(0.86, 0.87, 0.86), 0.48, 0.05)
	_plate_tex = _make_plate()
	for i in POOL:
		var root := Node3D.new()
		root.visible = false
		add_child(root)
		# ustun: 6.5 m, pastga qarab kengayadi, taglik
		var pole := Node3D.new()
		pole.name = "Pole"
		root.add_child(pole)
		_mesh(_cyl(0.075, 0.11, 6.4), steel, Vector3(0, 3.2, 0), pole)
		_mesh(_cyl(0.2, 0.22, 0.12, 8), _mat(Color(0.5, 0.5, 0.5), 0.8), Vector3(0, 0.06, 0), pole)
		_mesh(_box(Vector3(0.26, 0.42, 0.16)), body, Vector3(0, 1.4, 0.13), pole)    # elektr qutisi
		var hd := _cam_head(pole, steel, body)
		(hd["head"] as Node3D).position = Vector3(0, 6.75, 0.05)
		(hd["head"] as Node3D).rotation.x = deg_to_rad(9.0)
		# yo'l ustidagi ramka (keng ko'chalar uchun): gorizontal truba va ikkinchi kamera
		var gan := Node3D.new()
		gan.name = "Gantry"
		root.add_child(gan)
		var arm := _mesh(_cyl(0.07, 0.07, 1.0), steel, Vector3(0, 6.3, 0), gan, Vector3(0, 0, PI / 2))
		arm.name = "Arm"
		var hd2 := _cam_head(gan, steel, body)
		(hd2["head"] as Node3D).name = "Head2"
		# belgi: tezlik chegarasi + "Foto-video qayd etish" plitasi (25)
		var sign := Node3D.new()
		sign.visible = false
		add_child(sign)
		_mesh(_cyl(0.04, 0.04, 2.9, 8), steel, Vector3(0, 1.45, 0), sign)
		var disc := Node3D.new()
		disc.position = Vector3(0, 2.55, 0)
		sign.add_child(disc)
		_mesh(_cyl(0.36, 0.36, 0.025, 28), _mat(Color(0.82, 0.08, 0.08), 0.5), Vector3.ZERO, disc, Vector3(PI / 2, 0, 0))
		_mesh(_cyl(0.285, 0.285, 0.03, 28), _mat(Color(0.96, 0.96, 0.95), 0.55), Vector3.ZERO, disc, Vector3(PI / 2, 0, 0))
		var num := Label3D.new()
		num.name = "Num"
		num.text = "70"
		num.font_size = 120
		num.pixel_size = 0.0028
		num.outline_size = 0
		num.modulate = Color(0.04, 0.04, 0.04)
		num.position = Vector3(0, 0, 0.022)
		num.double_sided = false
		disc.add_child(num)
		var pl := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.62, 0.31)
		pl.mesh = qm
		var pm := StandardMaterial3D.new()
		pm.albedo_texture = _plate_tex
		pm.roughness = 0.6
		pl.material_override = pm
		pl.position = Vector3(0, 2.0, 0.02)
		sign.add_child(pl)
		var back := _mesh(_box(Vector3(0.64, 1.1, 0.015)), steel, Vector3(0, 2.3, -0.01), sign)
		back.scale = Vector3(1, 1, 1)
		_pool.append({"node": root, "sign": sign, "cam_i": -1, "flash": hd["flash"], "flash2": hd2["flash"], "head2": hd2["head"]})

## 8.23 belgisi: oq plita, qora fotoapparat belgisi va qora hoshiya.
func _make_plate() -> ImageTexture:
	var w := 256
	var h := 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.96, 0.96, 0.95))
	var blk := Color(0.05, 0.05, 0.06)
	for b in 6:
		img.fill_rect(Rect2i(b, b, w - b * 2, 1), blk)
		img.fill_rect(Rect2i(b, h - 1 - b, w - b * 2, 1), blk)
		img.fill_rect(Rect2i(b, b, 1, h - b * 2), blk)
		img.fill_rect(Rect2i(w - 1 - b, b, 1, h - b * 2), blk)
	# fotoapparat
	img.fill_rect(Rect2i(70, 40, 116, 62), blk)
	img.fill_rect(Rect2i(100, 28, 40, 14), blk)
	var cx := 128
	var cy := 71
	for y in range(cy - 26, cy + 27):
		for x in range(cx - 26, cx + 27):
			var d := Vector2(x - cx, y - cy).length()
			if d < 22.0 and d > 13.0:
				img.set_pixel(x, y, Color(0.96, 0.96, 0.95))
			elif d <= 9.0:
				img.set_pixel(x, y, Color(0.96, 0.96, 0.95))
	img.fill_rect(Rect2i(164, 48, 12, 8), Color(0.96, 0.96, 0.95))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _place_pool(pp: Vector2) -> void:
	var list := near(pp, SHOW_R)
	list = list.filter(func(i): return not cams[i]["hidden"])
	list.sort_custom(func(a, b): return (cams[a]["pos"] as Vector2).distance_squared_to(pp) < (cams[b]["pos"] as Vector2).distance_squared_to(pp))
	list = list.slice(0, POOL)
	var keep := {}
	for slot in _pool:
		if int(slot["cam_i"]) in list:
			keep[int(slot["cam_i"])] = true
		else:
			slot["cam_i"] = -1
			(slot["node"] as Node3D).visible = false
			(slot["sign"] as Node3D).visible = false
	for i in list:
		if keep.has(i):
			continue
		for slot in _pool:
			if int(slot["cam_i"]) < 0:
				_put(slot, i)
				break

func _put(slot: Dictionary, i: int) -> void:
	slot["cam_i"] = i
	var c: Dictionary = cams[i]
	var dir: Vector2 = c["dir"]
	var right := Vector2(-dir.y, dir.x)
	var root: Node3D = slot["node"]
	var gantry: bool = c["gantry"]
	var side: Vector2 = _free_spot((c["pos"] as Vector2) + right * (float(c["half"]) + 1.3), dir)
	root.position = Vector3(side.x, 0, side.y)
	# kamera kelayotgan mashinalarga qaraydi: lokal +Z = -dir
	root.rotation.y = atan2(-dir.x, -dir.y)
	root.get_node("Gantry").visible = gantry
	if gantry:
		var reach: float = float(c["half"]) * 0.9 + 1.3
		var arm: Node3D = root.get_node("Gantry/Arm")
		arm.scale = Vector3(1, reach, 1)
		# lokal X: root aylantirilgan, yo'l markazi tomoni = -right => lokal +X
		arm.position = Vector3(-reach * 0.5, 6.3, 0)
		var h2: Node3D = slot["head2"]
		h2.position = Vector3(-(reach - 0.4), 5.95, 0.05)
		h2.rotation.x = deg_to_rad(12.0)
	(slot["node"] as Node3D).visible = true
	# belgi ~120 m oldin (25), yo'l o'ng chetida
	var sg: Node3D = slot["sign"]
	var smp: Array = RoadGraph.sample(c["line"], maxf(0.0, float(c["d"]) - 120.0))
	var sp: Vector2 = smp[0]
	var sd: Vector2 = smp[1]
	var sr := Vector2(-sd.y, sd.x)
	var spos := _free_spot(sp + sr * (float(c["half"]) + 1.1), sd)
	sg.position = Vector3(spos.x, 0, spos.y)
	sg.rotation.y = atan2(-sd.x, -sd.y)
	for ch in sg.get_children():
		if ch is Node3D and ch.has_node("Num"):
			(ch.get_node("Num") as Label3D).text = str(int(c["limit"]))
	sg.visible = c["type"] != "red"

## Ustun ko'cha chirog'i yoki daraxt bilan ustma-ust tushmasin: bo'sh joyga yo'l bo'ylab suriladi.
func _free_spot(p: Vector2, dir: Vector2) -> Vector2:
	var lamps: Array = main.city.get("_lamp_pts") if main.city.get("_lamp_pts") != null else []
	var trees: Array = main.city.get("tree_points") if main.city.get("tree_points") != null else []
	for step in [0.0, 6.0, -6.0, 11.0, -11.0, 16.0]:
		var q: Vector2 = p + dir * float(step)
		var ok := true
		for l in lamps:
			var lp := Vector2(l.x, l.z) if l is Vector3 else l as Vector2
			if absf(lp.x - q.x) < 3.0 and absf(lp.y - q.y) < 3.0:
				ok = false
				break
		if ok:
			for t in trees:
				var tp: Vector2 = t if t is Vector2 else Vector2(t.x, t.z)
				if absf(tp.x - q.x) < 2.2 and absf(tp.y - q.y) < 2.2:
					ok = false
					break
		if ok:
			return q
	return p

# ---------------- har kadr ----------------

func _physics_process(delta: float) -> void:
	if graph == null or main == null or not main.booted:
		return
	_now += delta
	var pp3: Vector3 = main.player_pos()
	var pp := Vector2(pp3.x, pp3.z)
	_assign_t -= delta
	if _assign_t <= 0.0:
		_assign_t = 0.5
		_place_pool(pp)
		var night: float = main.weather.night_factor(main.state.hour) if main.weather else 0.0
		_ir_mat.emission_energy_multiplier = 2.2 * night     # kechasi qizil nuqta (13)
	for slot in _pool:
		for k in ["flash", "flash2"]:
			var fl: OmniLight3D = slot[k]
			if fl.light_energy > 0.0:
				fl.light_energy = maxf(0.0, fl.light_energy - delta * 60.0)
	if flash_rect and flash_rect.color.a > 0.0:
		flash_rect.color.a = maxf(0.0, flash_rect.color.a - delta * 3.0)
	_deliver(delta)
	warn_cam = -1
	if main.mode != "car" or not main.running:
		_prev_s.clear()
		return
	var car = main.car
	var f := Vector2(sin(car.heading), cos(car.heading))
	var vel := Vector2(car.velocity.x, car.velocity.z)
	var kmh: float = absf(car.v) * 3.6
	var best := WARN_R + 1.0
	for i in near(pp, WARN_R):
		var c: Dictionary = cams[i]
		var dir: Vector2 = c["dir"]
		var rel: Vector2 = pp - (c["pos"] as Vector2)
		var s := rel.dot(dir)
		var lat := absf(rel.dot(Vector2(-dir.y, dir.x)))
		var same := vel.dot(dir) > 0.5 and f.dot(dir) > 0.5
		# ogohlantirish (21, 22): kamera oldinda, o'z yo'nalishimizda
		if same and s < 0.0 and -s < best and lat < float(c["half"]) + 6.0 and not c["hidden"] and c["type"] != "avg_b":
			best = -s
			warn_cam = i
		# kesib o'tish (9): faqat o'z qatori va yo'nalishi
		var id: int = c["id"]
		if _prev_s.has(id):
			var ps: float = _prev_s[id]
			if ps < 0.0 and s >= 0.0 and lat < float(c["half"]) + 1.5 and same:
				_passed(i, kmh)
		_prev_s[id] = s
	warn_dist = best
	if warn_cam >= 0 and not _warned.has(warn_cam):
		_warned[warn_cam] = true
		if main.get("assist") != null and main.assist.is_on("radar_warn"):
			main.assist.say(Lang.t("Oldinda kamera bor") + " · %d" % int(cams[warn_cam]["limit"]))
	if warn_cam < 0 and _warned.size() > 30:
		_warned.clear()
	# kamera ogohlantirishi sozlamada o'chirilgan bo'lsa HUD ko'rsatmaydi (23)
	if main.get("assist") != null and not main.assist.is_on("radar_warn"):
		warn_cam = -1
	_chk_t -= delta
	if _chk_t <= 0.0:
		_chk_t = 5.0
		_overdue()

func _passed(i: int, kmh: float) -> void:
	var c: Dictionary = cams[i]
	var lim := float(c["limit"])
	match String(c["type"]):
		"speed":
			if kmh > lim + TOLERANCE:
				_violate(i, "speed", kmh)
		"avg_a":
			_avg_start[int(c["id"])] = _now
		"avg_b":
			var a: int = c["pair"]
			if _avg_start.has(a):
				var dt: float = _now - float(_avg_start[a])
				_avg_start.erase(a)
				var avg: float = float(c.get("pair_len", 900.0)) / maxf(dt, 0.1) * 3.6
				if avg > lim + TOLERANCE:
					_violate(i, "avg", avg)
		"red":
			pass   # svetofor kamerasi main._check_laws da chorraha ichida tekshiriladi (red_cam_near)
	# ta'qib paytida kamera o'yinchini ko'rdi (26)
	if main.police != null and not main.police.pursuers.is_empty() and main.police.has_method("seen_at"):
		main.police.seen_at(main.player_pos())

## Svetofor kamerasi (main.gd chaqiradi): qizilda o'tish.
func red_violation(p: Vector2) -> void:
	var bi := -1
	var bd := 60.0
	for i in near(p, 60.0):
		if cams[i]["type"] == "red" and (cams[i]["pos"] as Vector2).distance_to(p) < bd:
			bd = (cams[i]["pos"] as Vector2).distance_to(p)
			bi = i
	if bi >= 0:
		_violate(bi, "red", absf(main.car.v) * 3.6)

## Qoidabuzarlik: chaqnash + ovoz, surat, SMS bir necha daqiqadan keyin (11, 14).
func _violate(i: int, kind: String, kmh: float) -> void:
	var c: Dictionary = cams[i]
	for slot in _pool:
		if int(slot["cam_i"]) == i:
			(slot["flash"] as OmniLight3D).light_energy = 9.0
			(slot["flash2"] as OmniLight3D).light_energy = 9.0
			_snd.global_position = (slot["node"] as Node3D).global_position + Vector3.UP * 6.0
	if c["hidden"]:
		_snd.global_position = main.car.global_position
	_snd.stream = _shutter
	_snd.volume_db = linear_to_db(maxf(0.05, float(main.settings.data.get("sfx", 0.8))))
	_snd.play()
	if flash_rect:
		flash_rect.color.a = 0.16
	var over := kmh - float(c["limit"])
	var mult := 0.5
	if kind == "red":
		mult = 1.0
	elif over > 40.0:
		mult = 3.0
	elif over > 20.0:
		mult = 1.5
	var sum := int(BHM * mult)
	var text := ""
	match kind:
		"speed":
			text = Lang.t("Tezlik %d km/soat (chegara %d)") % [int(kmh), int(c["limit"])]
		"avg":
			text = Lang.t("O'rtacha tezlik %d km/soat (chegara %d)") % [int(kmh), int(c["limit"])]
		"red":
			text = Lang.t("Qizil chiroqdan o'tish")
	_photo_id += 1
	var pid := "f%d_%d" % [int(main.state.day), _photo_id]
	_snap(pid)
	var hh := int(main.state.hour)
	var mm := int((float(main.state.hour) - hh) * 60.0)
	pending.append({"t": randf_range(45.0, 110.0), "sum": sum, "text": text, "place": String(c["name"]),
		"time": "%02d:%02d" % [hh, mm], "plate": String(main.state.plate), "car": String(main.car.spec["name"]), "photo": pid, "big": over > 40.0 or kind == "red"})
	main.state.stats["fines"] = int(main.state.stats.get("fines", 0)) + 1
	main.state.stats["clean_since"] = int(main.state.day)
	if main.jobs != null and main.jobs.has_method("on_fine"):
		main.jobs.on_fine()

## Kamera surati: kichik nusxa (320x180), telefon jarimalar bo'limida ko'rsatiladi.
func _snap(pid: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return
	img.resize(320, 180, Image.INTERPOLATE_BILINEAR)
	photos[pid] = ImageTexture.create_from_image(img)
	if photos.size() > 24:
		photos.erase(photos.keys()[0])
	# diskka ham: telefondagi YPX ilovasi rasmni yo'ldan o'qiydi
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://fines"))
	img.save_jpg(photo_path(pid), 0.82)

## Jarima suratining fayl yo'li (YPX ilovasi uchun absolyut yo'l).
func photo_path(pid: String) -> String:
	return ProjectSettings.globalize_path("user://fines/%s.jpg" % pid)

func _deliver(delta: float) -> void:
	if pending.is_empty():
		return
	for f in pending.duplicate():
		f["t"] = float(f["t"]) - delta
		if float(f["t"]) > 0.0:
			continue
		pending.erase(f)
		var st = main.state
		var sum := int(int(f["sum"]) * main.diff())
		st.unpaid.append({"text": f["text"], "sum": sum, "due": int(st.day) + 10, "disc_until": int(st.day) + DISC_DAYS, "photo": photo_path(String(f["photo"])) if FileAccess.file_exists(photo_path(String(f["photo"]))) else "", "place": f["place"], "time": f["time"]})
		st.fine_day = st.day
		st.fines.push_front({"text": f["text"], "sum": sum})
		var where: String = f["place"] if String(f["place"]) != "" else Lang.t("katta yo'l")
		st.message("YPX kamera", "📷 %s · %s · %s · %s %s. %s: %s so'm. %s" % [f["text"], where, f["time"], f["car"], f["plate"],
			Lang.t("Jarima"), UI.fmt(sum), Lang.t("%d kun ichida to'lasangiz 50%% chegirma (Telefon → Bank).") % DISC_DAYS])
		if bool(f["big"]) and main.econ != null and main.econ.has_method("strike"):
			main.econ.strike("kamera")
		if main.hud:
			main.hud.toast("📷 " + Lang.t("Kamera jarimasi keldi") + ": " + UI.fmt(sum) + " so'm", Color(1, 0.55, 0.35))

## To'lanmagan muddati o'tgan jarimalar oshadi, YPX to'xtatadi (17).
func _overdue() -> void:
	var st = main.state
	var late := 0
	for f in st.unpaid:
		if int(st.day) > int(f.get("due", 99999)) and not bool(f.get("late", false)):
			f["late"] = true
			f["sum"] = int(f["sum"]) * 2
			st.message("YPX", Lang.t("Jarima muddati o'tdi, miqdor ikki barobar oshdi: %s so'm.") % UI.fmt(int(f["sum"])))
		if bool(f.get("late", false)):
			late += 1
	if late >= 3 and main.mode == "car" and main.has_method("_police_sees") and main._police_sees(50.0) and main.police.cool("unpaid_stop", 120.0):
		main.police.violation(Lang.t("To'lanmagan jarimalar"), 1, 0, true)

## Kamera ovozi: qisqa "chiq" (zatvor) - shovqin portlashi va mexanik chertish.
static func _make_shutter() -> AudioStreamWAV:
	var rate := 22050
	var n := int(0.16 * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var lp := 0.0
	for i in n:
		var t := float(i) / rate
		var s := 0.0
		for c in [0.0, 0.07]:
			var tt: float = t - c
			if tt >= 0.0:
				s += rng.randf_range(-1.0, 1.0) * exp(-tt * 140.0) + sin(TAU * 3100.0 * tt) * exp(-tt * 220.0) * 0.6
		lp += (s - lp) * 0.55
		data.encode_s16(i * 2, int(clampf(lp * 0.55, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w
