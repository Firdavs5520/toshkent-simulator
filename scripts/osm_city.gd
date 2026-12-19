extends "res://scripts/city.gd"
## Haqiqiy Toshkent: OpenStreetMap ma'lumotidan qurilgan shahar.
## Map data © OpenStreetMap contributors, ODbL 1.0 (CREDITS.txt).
##
## Ma'lumot: res://assets/city/tashkent.city (tools/osm/build_city.py yasaydi).
## Shahar 256 m li bo'laklarga (tile) bo'lingan: o'yinchi atrofidagi bo'laklar to'liq
## (yo'l chiziqlari, trotuarlar, binolar derazalari, daraxtlar, svetoforlar) quriladi,
## uzoqdagilari esa arzon "silueti" (baland binolar + katta ko'chalar) bilan ko'rinadi.
## city.gd ning API si (road_lines, intersections, labels, metro, bus_stops, poi_nodes...)
## haqiqiy xaritadan to'ldiriladi; yo'l grafi `graph` (road_graph.gd) da.

const RoadGraph = preload("res://scripts/road_graph.gd")
const StreetKit = preload("res://scripts/street_kit.gd")
const TreeKit = preload("res://scripts/tree_kit.gd")
const SeasonGLSL = preload("res://scripts/season_glsl.gd")
const DATA_PATH := "res://assets/city/tashkent.city"
const TILE := 256.0
const LOAD_R := 620.0          # to'liq bo'laklar radiusi
const UNLOAD_R := 820.0
const FAR_R := 3400.0          # silueti ko'rinadigan masofa
const PIECE := 120.0           # uzun yo'llar shu uzunlikdagi bo'laklarda quriladi
const Y_AREA := 0.04
const Y_WATER := 0.03
const Y_ROAD := 0.09
const Y_WALK := 0.22
const KIND_PANEL := 0
const KIND_MAHALLA := 1
const KIND_LOW := 2
const KIND_COMMERCIAL := 3
const KIND_PUBLIC := 4
const KIND_RELIGIOUS := 5
const KIND_INDUSTRIAL := 6
const KIND_TOWER := 7
# Joylarning haqiqiy koordinatalari (lat, lon) -> o'yin markerlari shu yerga ko'chiriladi.
const LANDMARKS := {
	"hotel": [41.31250, 69.28100], "mustaqillik": [41.31350, 69.27150],
	"chorsu": [41.32650, 69.23430], "tv": [41.34560, 69.28520], "siti": [41.31400, 69.25000],
}

var doc: Dictionary = {}
## build() davomida true: qurilish kadrlarga bo'lingan, oraliqda _process ishlamasin.
var building := false
## Xarita qatlamlari ("faqat xarita" rejimi, main.MAP_LAYERS): 1 yer/suv/ariqlar, 2 yo'llar va o'tish joylari,
## 3 binolar/obidalar/devorlar, 6 daraxt va ko'kalamzor, 7 ko'cha jihozlari/bekatlar/belgilar,
## 10 jonli qatlam (turgan mashinalar, qushlar, avtobuslar). 99 = hammasi.
var layers := 99
var F := PackedFloat32Array()
var graph
var focus := Vector3.ZERO      # main.gd har kadr o'yinchi joyini beradi
## Faqat Shayxontohur (Firdavs 2026-12-14 13:12): xaritaning qolgani o'chirilgan, ma'lumot va quvur saqlanadi.
## `-- --fullmap` butun xaritani qaytaradi. play_rect: o'yin hududi (game thread GPS, M xarita, start nuqtalari uchun o'qiydi).
var shx_only := not "--fullmap" in OS.get_cmdline_user_args()
var play_rect := Rect2()
var focus_set := false
var tiles := {}                # "x,z" -> Node3D (to'liq)
var far_tiles := {}            # "x,z" -> MeshInstance3D (silueti)
var _queue: Array[String] = []
var _hidden_b := {}            # bino indeksi -> true (qo'lda qurilgan joy o'rnida)
var _junction_of_node := {}    # tugun -> chorraha yozuvi
var _hand := {}       # qo'lda yig'ilgan chorraha (assets/city/hand_roads.json): tugun -> klaster lug'ati
var _hand_int := {}   # shu klasterlar ichidagi ulagich qirralar (yo'l bo'lib chizilmaydi)
var road_mat: ShaderMaterial
var walk_old_mat: ShaderMaterial
var walk_mat: StandardMaterial3D
const APRON_W := 1.6
## Yer maydonlari (park, maysa, mahalla, qurilish) chetidan tashqariga notekis o'tish kengligi, m
const AREA_FRINGE := 3.0
var apron_mat: ShaderMaterial
var walk_var_mat: ShaderMaterial    # odatiy trotuar: har xil eskirgan, yamoqli
var walk_slab_mat: ShaderMaterial   # eski beton plita trotuar: singan, yo'q, cho'kkan plitalar (master 130)
var curb_mat: ShaderMaterial
var median_mat: ShaderMaterial
var bank_mat: StandardMaterial3D
var canal_cope_mat: ShaderMaterial
var water_mat: StandardMaterial3D
var ariq_water_mat: ShaderMaterial   # ariq suvi: fasl bo'yicha sathi (master 131)
var ariq_bed_mat: ShaderMaterial     # ariq tubi: barg, axlat, suv o'ti (master 132)
var rail_mat: StandardMaterial3D
var gravel_mat: StandardMaterial3D
var area_mats := {}
var bmats: Array = []          # tur -> [material variantlari]
var roof_flat: StandardMaterial3D
var roof_tin: StandardMaterial3D
var dome_mat: StandardMaterial3D
var far_mat: StandardMaterial3D
var far_road_mat: StandardMaterial3D
var pole_mat: StandardMaterial3D
var sig_mats := {}
var sig_body_mat: StandardMaterial3D
var sig_head_mesh: Mesh
var sig_lens_mesh: Mesh
var sig_pole_mesh: Mesh             # "g0_red" ...
var trunk_mesh: Mesh
var crown_meshes: Array = []
var crown_far: Array = []
const TREE_NEAR := 65.0     # to'liq daraxt (soyali)
const TREE_MID := 170.0     # soddalashgan
const TREE_CELL := [32.0, 64.0, 128.0]     # uzoq LOD katagi 256 edi: yarim diagonali 181 m > TREE_MID, burchakdagi daraxt kamera yonida ham shar bo'lib chiqardi (xato ovchisi d04)
const TREE_FAR := 600.0
var leaf_mat: ShaderMaterial
var trunk_mat: StandardMaterial3D
var pole_mesh: Mesh
var head_mesh: Mesh
var _phase := 0.0
var spawn := Vector2.ZERO      # o'yin boshlanadigan joy (Chilonzor)
var real_pois := {}            # id -> Vector2 (haqiqiy xaritadagi joy)
var stats := {}
var landmarks       # osm_landmarks.gd: Minor, Hazrati Imom, Ko'kaldosh, teatr, Ezgulik ...

## Boshqa skriptlar uchun bo'sh _Mesh (ichki sinf tashqaridan ko'rinmaydi).
func new_mesh() -> _Mesh:
	return _Mesh.new()


# ============================================================ qurish

## Shahar qurilishi kadrlarga bo'lingan: oraliqda o'yin oynasi javob beradi (Windows "javob bermayapti" demaydi).
func build() -> void:
	for a in OS.get_cmdline_user_args():   # sinov: --maplayers=3 (qatlamni oldindan ko'rish, MAP_LAYERS o'zgarmaydi)
		if a.begins_with("--maplayers="):
			layers = int(a.get_slice("=", 1))
	building = true
	rng.seed = 20261213
	static_body = StaticBody3D.new()
	add_child(static_body)
	plaster_normal = noise_normal(0.08, 1.2)
	asphalt_normal = noise_normal(0.35, 2.5, 256)
	roof_mat = m(Color(0.47, 0.46, 0.44))
	var t0 := Time.get_ticks_msec()
	_load()
	# shortcut: relyef hozircha faqat xarita rejimida (qatlamlar < 99); mashina/odamlar hali y=0 da, ular ham
	# Terrain.h ga o'tganda shartni olib tashlash kerak. `--terrain` bilan to'liq o'yinda ham yoqiladi.
	if layers < 99 or "--terrain" in OS.get_cmdline_user_args():
		Terrain.load_once()
	stats["terrain"] = Terrain.on
	await _yield()
	graph = RoadGraph.new()
	graph.setup(doc, F)
	var ext: Array = doc["meta"]["extent"]
	play_rect = SHX if shx_only else Rect2(ext[0], ext[1], ext[2] - ext[0], ext[3] - ext[1])
	if shx_only:
		graph.set_limit(SHX)
		_prune_outside(SHX.grow(300.0))
	for j in doc["junctions"]:
		if int(j["n"]) >= 0:
			_junction_of_node[int(j["n"])] = j
	_load_hand_roads()
	_separate_twins()
	stats["load_ms"] = Time.get_ticks_msec() - t0
	await _yield()
	for rs in _reserved:
		_hide_buildings_near(rs[0], rs[1])
	_materials()
	_osm_ground()
	await _yield()
	if layers >= 3:
		_place_landmarks()
	if layers >= 3:   # faqat bino qatlamlari uchun (darvoza, klinika, qurilish joylari)
		_campus_plan()
		_clinic_plan()
		_qurilish_plan()
	landmarks = preload("res://scripts/osm_landmarks.gd").new()
	if layers >= 3:
		landmarks.build(self)
	stats["landmarks"] = landmarks.stats
	await _yield()
	if layers >= 7:
		_build_plazas()
	_map_data_osm()
	_build_cross_grid()
	_build_sign_grid()
	_near_stop(Vector2.ZERO, 0.0)     # bekat to'rini asosiy oqimda quramiz (fon oqimlar faqat o'qiydi)
	_areas_global()
	_water_global()
	# kanal ustidagi ko'priklar: plita yon yuzi, panjara, to'qnashuv (osm_bridges.gd, binolar oqimi)
	var br := preload("res://scripts/osm_bridges.gd").new()
	br.build(self)
	stats["bridges"] = br.stats
	# 3D o't tuplari (yer qatlami): faqat Shayxontohur rejimida, --nograss o'chiradi
	if shx_only and not "--nograss" in OS.get_cmdline_user_args():
		var gr := preload("res://scripts/osm_grass.gd").new()
		gr.name = "Grass"
		if gr.setup():
			add_child(gr)
		else:
			gr.free()
	await _yield()
	_lamps_init()
	_load_models()
	await _yield()
	if layers >= 3 and not "--kitoff" in OS.get_cmdline_user_args():
		kit.load_kits()
		await _yield()
	build_map_texture()
	await _yield()
	t0 = Time.get_ticks_msec()
	if layers >= 3:
		_far_lod()
	stats["far_ms"] = Time.get_ticks_msec() - t0
	await _yield()
	focus = Vector3(spawn.x, 0, spawn.y)
	t0 = Time.get_ticks_msec()
	_update_tiles(true)
	stats["near_ms"] = Time.get_ticks_msec() - t0
	await _yield()
	# kaptarlar (vauv 3): masjid va maydon oldida, "faqat xarita" (qatlam 1-9) da ham; ikki MultiMesh, arzon
	birds = preload("res://scripts/osm_birds.gd").new()
	birds.name = "Birds"
	add_child(birds)
	birds.setup(self)
	if layers < 10:
		building = false
		print("[osm] qatlamlar=%d " % layers, stats)
		return
	t0 = Time.get_ticks_msec()
	parked = preload("res://scripts/osm_parked.gd").new()
	parked.name = "Parked"
	add_child(parked)
	parked.setup(self)
	parked.update(focus)
	stats["parked_ms"] = Time.get_ticks_msec() - t0
	stats["parked"] = parked.stats
	await _yield()
	# avtobuslar: haqiqiy OSM yo'nalishlari bo'ylab (osm_buses.gd, o'yin threadi API si)
	if not bus_routes.is_empty():
		buses = preload("res://scripts/osm_buses.gd").new()
		buses.name = "Buses"
		add_child(buses)
		buses.setup(self)
		stats["bus_lines"] = buses.stats.get("lines", 0)
	building = false
	print("[osm] ", stats)


func _load() -> void:
	var raw := FileAccess.get_file_as_bytes(DATA_PATH)
	if raw.is_empty():
		push_error("[osm] ma'lumot topilmadi: " + DATA_PATH)
		return
	var bytes := raw.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var jl := bytes.decode_u32(0)
	var js := bytes.slice(4, 4 + jl).get_string_from_utf8()
	doc = JSON.parse_string(js)
	F = bytes.slice(4 + jl).to_float32_array()


## Qirraning tugunga kelish uchida (at_b: b uchi) chapga / o'ngga burilish uchun ruxsat etilgan chiqish bormi:
## 1 = chap, 2 = o'ng (yig'indisi). Burchak 30 gradusdan katta bo'lsa burilish hisoblanadi.
func _turn_flags(e: int, at_b: bool) -> int:
	var node: int = graph.e_b[e] if at_b else graph.e_a[e]
	var line: PackedVector2Array = graph.e_pts[e]
	var din: Vector2 = (line[line.size() - 1] - line[line.size() - 2]).normalized() if at_b else (line[0] - line[1]).normalized()
	var out := 0
	for o in graph.node_edges[node]:
		if o == e:
			continue
		var lo: PackedVector2Array = graph.e_pts[o]
		var from_a: bool = graph.e_a[o] == node
		if (from_a and graph.e_f[o] == 0) or (not from_a and graph.e_bk[o] == 0):
			continue   # bir tomonlama, bu tomonga kirib bo'lmaydi
		var dout: Vector2 = (lo[1] - lo[0]).normalized() if from_a else (lo[lo.size() - 2] - lo[lo.size() - 1]).normalized()
		var ang := din.angle_to(dout)
		if absf(ang) < deg_to_rad(30.0) or absf(ang) > deg_to_rad(160.0):
			continue
		# o'yin tekisligi (x g'arb, z shimol): cross < 0 = chapga
		out |= 1 if din.cross(dout) < 0.0 else 2
	return out


## Ko'pburchakni step metrli katak to'riga bo'ladi (relyefga yopishishi uchun mayda bo'laklar).
func _grid_pieces(poly: PackedVector2Array, step: float) -> Array:
	return Terrain.pieces(poly, step)


static func _rect_poly(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


## Chorraha asfalti hozirgi yo'l grafidan: har tarmoq tugundan kesim nuqtasigacha o'z enida, ular orasidagi
## ichki burchaklar haqiqiy bordyur radiusi bilan yoy (katta ko'chada 7 m, o'rtachada 5 m, torida 3 m).
## Grafdagi silliqlangan chiziqlarga aynan mos keladi (eski quvur ko'pburchagi faqat zaxira).
func _junction_poly(n: int, fallback: PackedVector2Array) -> PackedVector2Array:
	if n < 0 or n >= graph.node_edges.size():
		return fallback
	if _hand.has(n):
		var hc: Dictionary = _hand[n]
		return _hand_poly(hc, fallback) if n == int(hc["lead"]) else PackedVector2Array()
	var c: Vector2 = graph.node_pos[n]
	var acc: Array = []
	var rk := 0
	for e in graph.node_edges[n]:
		var line: PackedVector2Array = graph.e_pts[e]
		var L: float = graph.e_len[e]
		var at_a: bool = graph.e_a[e] == n
		var cut: float = clampf(graph.e_cut[e].x if at_a else graph.e_cut[e].y, 0.0, L)
		if cut < 0.5:
			return fallback
		var stub := _sub(line, 0.0, cut) if at_a else _sub(line, L - cut, L)
		if stub.size() < 2:
			return fallback
		rk = maxi(rk, graph.e_rank[e])
		for pg in Geometry2D.offset_polyline(stub, graph.carriage_width(e) / 2.0 + 0.05, Geometry2D.JOIN_MITER, Geometry2D.END_BUTT):
			acc.append(pg)
	acc.append(_circle(c, 1.0, 8))
	var u: PackedVector2Array = acc[0]
	for i in range(1, acc.size()):
		var m := Geometry2D.merge_polygons(u, acc[i])
		if m.is_empty():
			return fallback
		u = _largest(m)
	var R := 7.0 if rk >= 4 else (5.0 if rk >= 2 else 3.0)
	var grown := Geometry2D.offset_polygon(u, R, Geometry2D.JOIN_ROUND)
	if grown.is_empty():
		return fallback
	var shr := Geometry2D.offset_polygon(_largest(grown), -R, Geometry2D.JOIN_ROUND)
	if shr.is_empty():
		return fallback
	var out := _largest(shr)
	if out.size() < 3:
		return fallback
	if fallback.size() >= 3 and Geometry2D.is_polygon_clockwise(out) != Geometry2D.is_polygon_clockwise(fallback):
		out.reverse()   # tris() yuzi yuqoriga qarasin (eski ko'pburchak bilan bir xil aylanish)
	return out


## Qo'lda yig'ilgan chorrahalarni o'qiydi: a'zo tugunlar koordinatadan topiladi, ichki ulagichlar belgilanadi.
func _load_hand_roads() -> void:
	var f := FileAccess.open("res://assets/city/hand_roads.json", FileAccess.READ)
	if f == null:
		return
	var d: Variant = JSON.parse_string(f.get_as_text())
	if not (d is Dictionary):
		return
	for hj: Dictionary in d.get("junctions", []):
		var mem: Array = []
		for q: Array in hj["nodes"]:
			var p := Vector2(q[0], q[1])
			for e in graph.edges_near(p, 3.0):
				for nd: int in [graph.e_a[e], graph.e_b[e]]:
					if not nd in mem and graph.node_pos[nd].distance_to(p) < 1.5:
						mem.append(nd)
		if mem.size() < 2:
			push_warning("hand_roads: %s tugunlari topilmadi" % hj.get("name", "?"))
			continue
		var lead := -1
		for nd: int in mem:
			if _junction_of_node.has(nd):
				lead = nd
				break
		if lead < 0:
			continue
		var c := {"lead": lead, "nodes": mem, "set": {}, "int": {}, "R": float(hj.get("R", 7.0)), "zebra": bool(hj.get("zebra", false)), "name": hj.get("name", "")}
		for nd: int in mem:
			c["set"][nd] = true
		for nd: int in mem:
			for e in graph.node_edges[nd]:
				if c["set"].has(graph.e_a[e]) and c["set"].has(graph.e_b[e]):
					c["int"][e] = true
					_hand_int[e] = true
		for nd: int in mem:
			_hand[nd] = c


## Qo'lda yig'ilgan chorrahada har yondashuvda zebra (fayldagi "zebra": true).
func _hand_zebra(n: int) -> bool:
	return _hand.has(n) and bool(_hand[n]["zebra"])


## Klasterning tashqi (yondashuv) qirralari.
func _hand_edges(c: Dictionary) -> Array:
	var out: Array = []
	for nd: int in c["nodes"]:
		for e in graph.node_edges[nd]:
			if not c["int"].has(e) and not e in out:
				out.append(e)
	return out


## Klasterning bitta asfalt ko'pburchagi: yondashuv bo'laklari kesimgacha + ichki ulagichlar butunicha,
## birlashtirilib R radiusli bordyur burchaklari bilan yopiladi (orada tirqish/orolcha qolmaydi).
func _hand_poly(c: Dictionary, fallback: PackedVector2Array) -> PackedVector2Array:
	if c.has("poly"):
		return c["poly"]
	var acc: Array = []
	for e: int in c["int"]:
		for pg in Geometry2D.offset_polyline(graph.e_pts[e], graph.carriage_width(e) / 2.0 + 0.05, Geometry2D.JOIN_MITER, Geometry2D.END_SQUARE):
			acc.append(pg)
	for e: int in _hand_edges(c):
		var line: PackedVector2Array = graph.e_pts[e]
		var L: float = graph.e_len[e]
		var at_a: bool = c["set"].has(graph.e_a[e])
		var cut: float = clampf(graph.e_cut[e].x if at_a else graph.e_cut[e].y, 0.5, L)
		var stub := _sub(line, 0.0, cut) if at_a else _sub(line, L - cut, L)
		if stub.size() < 2:
			continue
		for pg in Geometry2D.offset_polyline(stub, graph.carriage_width(e) / 2.0 + 0.05, Geometry2D.JOIN_MITER, Geometry2D.END_BUTT):
			acc.append(pg)
	var out := fallback
	if not acc.is_empty():
		var u: PackedVector2Array = acc[0]
		for i in range(1, acc.size()):
			var m := Geometry2D.merge_polygons(u, acc[i])
			if not m.is_empty():
				u = _largest(m)
		var R: float = c["R"]
		var grown := Geometry2D.offset_polygon(u, R, Geometry2D.JOIN_ROUND)
		if not grown.is_empty():
			var shr := Geometry2D.offset_polygon(_largest(grown), -R, Geometry2D.JOIN_ROUND)
			if not shr.is_empty() and _largest(shr).size() >= 3:
				out = _largest(shr)
	if fallback.size() >= 3 and Geometry2D.is_polygon_clockwise(out) != Geometry2D.is_polygon_clockwise(fallback):
		out.reverse()
	c["poly"] = out
	return out


static func _largest(polys: Array) -> PackedVector2Array:
	var best := PackedVector2Array()
	var ba := -1.0
	for pg: PackedVector2Array in polys:
		if Geometry2D.is_polygon_clockwise(pg) and polys.size() > 1:
			continue   # teshik
		var a := 0.0
		for i in pg.size():
			a += pg[i].cross(pg[(i + 1) % pg.size()])
		if absf(a) > ba:
			ba = absf(a)
			best = pg
	return best


static func _circle(c: Vector2, r: float, n: int) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in n:
		o.append(c + Vector2.from_angle(TAU * i / n) * r)
	return o


## Chorraha burchaklari: yondashuv trotuarlarining tashqi uchlari qavariq qobig'i (burchaklar yalang yer bo'lib qolmasin).
func _junction_corners(n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var any_walk := false
	var es: Array = graph.node_edges[n]
	if _hand.has(n):
		if n != int(_hand[n]["lead"]):
			return pts
		es = _hand_edges(_hand[n])
	for e in es:
		var at_a: bool = graph.e_a[e] == n
		if _hand.has(n):
			at_a = _hand[n]["set"].has(graph.e_a[e])
		var line: PackedVector2Array = graph.e_pts[e]
		var L: float = graph.e_len[e]
		var cut: Vector2 = graph.e_cut[e]
		var d := cut.x if at_a else L - cut.y
		d = clampf(d, 0.0, L)
		var sp: Array = RoadGraph.sample(line, d)
		var q: Vector2 = sp[0]
		var dir: Vector2 = sp[1]
		var rt := Vector2(-dir.y, dir.x)
		var sw: float = graph.e_sw[e]
		if sw > 0.0:
			any_walk = true
		var cw2: float = graph.carriage_width(e) / 2.0
		var half: float = cw2 + sw
		pts.append(q + rt * half)
		# ikki chiziqli prospektning ichki tomoni: trotuar yo'q, u yer ajratgich. Burchak qobig'i tirqishga
		# kirmasin (aks holda ikki qo'shni chorraha qobig'i ajratgich o'rnida och plita bo'lib qolardi)
		var inner := false
		if graph.e_bk[e] == 0 and graph.e_f[e] > 0 and graph.e_rank[e] >= 3:
			for o: float in [3.0, 6.0, 9.0]:
				if _tree_on_road(q - rt * (cw2 + o), false, e):
					inner = true
		pts.append(q - rt * (cw2 + 0.1 if inner else half))
	if not any_walk or pts.size() < 6:
		return PackedVector2Array()
	var hull := Geometry2D.convex_hull(pts)
	if hull.size() > 1 and hull[0] == hull[hull.size() - 1]:
		hull.remove_at(hull.size() - 1)
	return hull


## Ikki chiziqli prospektning chorraha kesimidagi ajratgich tirqishi (qatnov qismlari orasi): har ichki tomoni
## qo'shni qatnov qismiga tegib turgan yondashuvdan tasma. Burchak trotuari bu yerga kirmaydi, tirqish ochiq
## yer bo'lib qolmasin: ajratgich o'ti bilan yopiladi.
func _junction_gaps(n: int) -> Array:
	var out: Array = []
	var es: Array = graph.node_edges[n]
	if _hand.has(n):
		if n != int(_hand[n]["lead"]):
			return out
		es = _hand_edges(_hand[n])
	for e in es:
		if not (graph.e_bk[e] == 0 and graph.e_f[e] > 0 and graph.e_rank[e] >= 3 and graph.e_sw[e] > 0.0):
			continue
		var at_a: bool = (_hand[n]["set"].has(graph.e_a[e])) if _hand.has(n) else graph.e_a[e] == n
		var line: PackedVector2Array = graph.e_pts[e]
		var L: float = graph.e_len[e]
		var cut: Vector2 = graph.e_cut[e]
		var d := clampf(cut.x if at_a else L - cut.y, 0.0, L)
		var sp: Array = RoadGraph.sample(line, d)
		var q: Vector2 = sp[0]
		var dir: Vector2 = sp[1]
		var rt := Vector2(-dir.y, dir.x)
		var cw2: float = graph.carriage_width(e) / 2.0
		var hit := 0.0
		for i in range(1, 9):
			if _tree_on_road(q - rt * (cw2 + 1.5 * i), false, e):
				hit = 1.5 * i
				break
		if hit == 0.0:
			continue
		var stub := _sub(line, 0.0, minf(L, d + 0.5)) if at_a else _sub(line, maxf(0.0, d - 0.5), L)
		if stub.size() < 2:
			continue
		var near := RoadGraph.offset_line(stub, -(cw2 + 0.05))
		var far := RoadGraph.offset_line(stub, -(cw2 + hit + 0.5))
		far.reverse()
		out.append(near + far)
	return out


## Faqat Shayxontohur rejimida tuman tashqarisidagi OSM yozuvlarini bitta umumiy "bo'sh" yozuv bilan
## almashtiradi (indekslar o'zgarmaydi): ~390 MB hujjatdan ~200 MB+ RAM bo'shaydi (master 1-band).
## Qirralar lug'ati graph.setup dan keyin kerak emas: faqat "hw" qoladi (osm_parked o'qiydi).
func _prune_outside(r: Rect2) -> void:
	var m0 := OS.get_static_memory_usage()
	var hw_dict := {}
	var edges: Array = doc["edges"]
	for i in edges.size():
		var hw := String(edges[i].get("hw", ""))
		if not hw_dict.has(hw):
			hw_dict[hw] = {"hw": hw}
		edges[i] = hw_dict[hw]
	var dead_b := [[0, 0], 0, 0.0, 0, "", 0, [1e9, 1e9, 0.0, 0.0, 0.0]]
	var blds: Array = doc["buildings"]
	for i in blds.size():
		var o: Array = blds[i][6]
		if not r.has_point(Vector2(o[0], o[1])):
			blds[i] = dead_b
	var dead_j := {"n": -1, "p": [1e9, 1e9], "poly": [0, 0], "sig": false, "r": 0.0}
	var juncs: Array = doc["junctions"]
	for i in juncs.size():
		var jp: Array = juncs[i]["p"]
		if not r.has_point(Vector2(jp[0], jp[1])):
			juncs[i] = dead_j
	var dead_l := {"k": "", "pts": [0, 0], "w": 0.0, "name": ""}
	var lines: Array = doc["lines"]
	for i in lines.size():
		var lp := P(lines[i]["pts"])
		var keep := false
		for q in lp:
			if r.has_point(q):
				keep = true
				break
		if not keep:
			lines[i] = dead_l
	stats["prune_mb"] = int((m0 - OS.get_static_memory_usage()) / 1048576)


## Haqiqiy avtobus yo'nalishlari (OSM route=bus, Shayxontohur ichidagi bo'laklari, master 878):
## {ref, name, kind, parts: [PackedVector2Array yo'nalish bo'yicha], stops: [[Vector2, nom]]}.
var bus_routes: Array = []

## p dan r ichida bekati bor yo'nalishlar raqamlari (takrorsiz, raqam bo'yicha saralangan). Bekat tablosi
## va avtobus API shu orqali haqiqiy raqamlarni ko'rsatadi (master 913-914).
func routes_at(p: Vector2, r := 45.0) -> Array:
	var out: Array = []
	for rt in bus_routes:
		if rt["ref"] == "" or rt["ref"] in out:
			continue
		for st in rt["stops"]:
			if (st[0] as Vector2).distance_to(p) < r:
				out.append(rt["ref"])
				break
	out.sort_custom(func(a, b): return a.to_int() < b.to_int())
	return out


func P(rng_: Array) -> PackedVector2Array:
	return RoadGraph.pts(F, rng_)


static func tile_key(p: Vector2) -> String:
	return "%d,%d" % [floori(p.x / TILE), floori(p.y / TILE)]


static func tile_center(k: String) -> Vector2:
	var s := k.split(",")
	return Vector2((int(s[0]) + 0.5) * TILE, (int(s[1]) + 0.5) * TILE)


# ============================================================ materiallar

func _materials() -> void:
	road_mat = ShaderMaterial.new()
	road_mat.shader = _road_shader()
	road_mat.set_shader_parameter("noise", noise_color(0.05, Color(0.24, 0.24, 0.25), Color(0.31, 0.31, 0.32), 512))
	road_mat.set_shader_parameter("nrm", asphalt_normal)
	road_mat.set_shader_parameter("agg", _asphalt_tex())
	# eski asfalt trotuar (mahalla, ba'zi o'rta ko'chalar): och kulrang, donador, yamoqli (16, 81)
	walk_old_mat = _season_tri(_asphalt_tex(), 0.35, Color(1.5, 1.47, 1.4), 0.95, 0.0,
		noise_color(0.04, Color(0.72, 0.7, 0.66), Color(1.0, 1.0, 1.0), 256))
	walk_slab_mat = ShaderMaterial.new()
	var ssh := Shader.new()
	ssh.code = """
shader_type spatial;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hk(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hk(i), hk(i + vec2(1, 0)), f.x), mix(hk(i + vec2(0, 1)), hk(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 g = wp.xz / 0.5;
	vec2 id = floor(g);
	vec2 f = fract(g);
	float h = hk(id + 3.7);
	vec3 con = vec3(0.5, 0.49, 0.46) * (0.82 + 0.25 * h) * (0.9 + 0.2 * vn(wp.xz * 7.0));
	con *= 0.85 + 0.15 * vn(wp.xz / 3.0);                       // yillar dog'i
	float j = 1.0 - step(0.03, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)));
	vec3 dirt = vec3(0.42, 0.34, 0.25) * (0.8 + 0.3 * vn(wp.xz * 5.0));
	vec3 col = con;
	float rough = 0.9;
	if (h < 0.05) {                                               // plita yo'q: tuproq va mayda tosh
		col = dirt * (0.75 + 0.25 * smoothstep(0.0, 0.15, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y))));
		rough = 1.0;
	} else {
		if (h > 0.9) col *= 0.78;                                 // cho'kkan, namli plita
		if (h > 0.78 && h < 0.9) {                                // yorilgan plita
			float k = hk(id + 9.1);
			float cr = abs(f.y - (0.15 + 0.7 * k) - (0.5 - k) * f.x + 0.03 * sin(f.x * 31.0 + k * 9.0));
			col *= 1.0 - 0.65 * (1.0 - smoothstep(0.0, 0.012, cr));
		}
		if (h > 0.6 && h < 0.66) col *= 1.0 - 0.3 * smoothstep(0.55, 0.0, min(f.x, f.y));   // singan burchak
		col = mix(col, vec3(0.16, 0.14, 0.11), j);
		col = mix(col, vec3(0.22, 0.29, 0.11) * (0.7 + 0.4 * vn(wp.xz * 11.0)), j * step(0.62, vn(wp.xz * 0.9 + 4.0)) * 0.8);   // choklarda o't
	}
	// qor tepaga qaragan yuzada, yomg'irda plitka qorayadi va yaltiraydi
	float snw = snow_amt((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y, wp.xz) * 0.92;
	col = mix(col * (1.0 - 0.35 * wetness), snow_col(col, wp.xz), snw);
	rough = mix(mix(rough, 0.35, wetness), 0.62, snw);
	ALBEDO = col;
	ROUGHNESS = rough;
	NORMAL_MAP = vec3(0.5 + 0.25 * (step(f.x, 0.04) - step(0.96, f.x)), 0.5 + 0.25 * (step(f.y, 0.04) - step(0.96, f.y)), 1.0);
}
"""
	ssh.code = SeasonGLSL.inject(ssh.code)
	walk_slab_mat.shader = ssh
	walk_var_mat = ShaderMaterial.new()
	var vsh := Shader.new()
	vsh.code = """
shader_type spatial;
// G'isht-plitka trotuar, lekin hamma joyi ideal emas: ko'cha bo'laklari har xil eskirgan va changli,
// ba'zi joyda plitka o'rniga asfalt yamoq, yo'q/cho'kkan plitkalar, choklarda o't va tuproq.
uniform sampler2D pav : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hk(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hk(i), hk(i + vec2(1, 0)), f.x), mix(hk(i + vec2(0, 1)), hk(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 q = wp.xz;
	vec3 col = texture(pav, q * 0.5).rgb * vec3(0.8, 0.79, 0.77);
	// g'isht katagi (0.25 x 0.125 m, yarim siljigan qatorlar)
	float row = floor(q.y / 0.125);
	vec2 id = vec2(floor((q.x + 0.125 * mod(row, 2.0)) / 0.25), row);
	float h = hk(id + 1.3);
	// eskirgan/changli bo'laklar (30-60 m) va mayda dog'lar
	float age = vn(q / 41.0 + 3.1) * 0.65 + vn(q / 13.0 + 7.7) * 0.35;
	vec3 dust = vec3(0.47, 0.43, 0.36);
	col = mix(col, dust * (0.85 + 0.3 * vn(q * 3.0)), smoothstep(0.45, 0.85, age) * 0.55);
	col *= 0.86 + 0.2 * vn(q / 2.3 + 5.0);
	col *= 1.0 - 0.25 * smoothstep(0.7, 0.9, vn(q / 1.1 + 9.0)) * smoothstep(0.5, 0.8, age);  // moy/suv dog'i
	float zone = vn(q / 37.0 + 11.0);
	float rough = 0.92;
	if (zone > 0.8) {
		// plitka o'rniga eski asfalt yamoq, qirrasi notekis
		float edge = smoothstep(0.8, 0.83, zone + 0.03 * vn(q * 2.0));
		vec3 asf = vec3(0.33, 0.33, 0.32) * (0.82 + 0.18 * vn(q * 23.0) + 0.12 * vn(q * 61.0)) * (0.9 + 0.2 * vn(q / 3.0));
		col = mix(col, asf, edge);
		rough = mix(0.92, 0.85, edge);
	} else {
		float jn = 1.0 - step(0.012, min(fract(q.y / 0.125) * 0.125, (1.0 - fract(q.y / 0.125)) * 0.125));
		if (h < 0.012 + 0.03 * smoothstep(0.5, 0.9, age)) {
			col = vec3(0.4, 0.33, 0.25) * (0.75 + 0.35 * vn(q * 9.0));       // plitka yo'q: tuproq
			rough = 1.0;
		} else if (h > 0.965) {
			col *= 0.72;                                                       // cho'kkan, nam plitka
		}
		float weed = step(0.6, vn(q * 0.7 + 2.0)) * smoothstep(0.4, 0.8, age);
		col = mix(col, vec3(0.24, 0.3, 0.12) * (0.7 + 0.5 * vn(q * 13.0)), jn * weed * 0.7);
	}
	// qor tepaga qaragan yuzada, yomg'irda plitka qorayadi va yaltiraydi
	float snw = snow_amt((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y, wp.xz) * 0.92;
	col = mix(col * (1.0 - 0.35 * wetness), snow_col(col, wp.xz), snw);
	rough = mix(mix(rough, 0.35, wetness), 0.62, snw);
	ALBEDO = col;
	ROUGHNESS = rough;
}
"""
	vsh.code = SeasonGLSL.inject(vsh.code)
	walk_var_mat.shader = vsh
	walk_var_mat.set_shader_parameter("pav", _brick_paver_tex())
	walk_mat = StandardMaterial3D.new()
	walk_mat.albedo_texture = _brick_paver_tex()
	walk_mat.uv1_triplanar = true
	walk_mat.uv1_world_triplanar = true
	walk_mat.uv1_scale = Vector3(0.5, 0.5, 0.5)
	walk_mat.roughness = 0.95
	walk_mat.albedo_color = Color(0.8, 0.79, 0.77)
	walk_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	walk_mat.normal_enabled = true
	walk_mat.normal_texture = noise_normal(0.1, 1.5, 256)
	walk_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	curb_mat = _curb_var_mat()
	# ajratuvchi o'tloq: o't teksturasi + katta quruq/sarg'aygan dog'lar (bir tekis och-yashil "plastik" emas)
	median_mat = _season_tri(load("res://assets/textures/ground_grass/ground_grass_albedo.png"), 0.33, Color(0.95, 0.76, 0.55), 1.0, 1.0,
		noise_color(0.008, Color(0.78, 0.66, 0.44), Color(1.0, 1.0, 1.0), 256))
	bank_mat = StandardMaterial3D.new()
	bank_mat.albedo_texture = noise_color(0.06, Color(0.55, 0.54, 0.5), Color(0.7, 0.69, 0.65), 256)
	bank_mat.uv1_triplanar = true
	bank_mat.uv1_world_triplanar = true
	bank_mat.uv1_scale = Vector3(0.2, 0.2, 0.2)
	bank_mat.roughness = 0.95
	bank_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	water_mat = StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.16, 0.3, 0.32)
	water_mat.roughness = 0.08
	water_mat.metallic = 0.3
	water_mat.normal_enabled = true
	water_mat.normal_texture = noise_normal(0.12, 1.0, 256)
	water_mat.uv1_triplanar = true
	water_mat.uv1_world_triplanar = true
	water_mat.uv1_scale = Vector3(0.12, 0.12, 0.12)
	_ariq_mats()
	rail_mat = m(Color(0.45, 0.43, 0.42), 0.35, 0.9)
	gravel_mat = StandardMaterial3D.new()
	gravel_mat.albedo_texture = noise_color(0.4, Color(0.36, 0.33, 0.3), Color(0.52, 0.49, 0.45), 256)
	gravel_mat.uv1_triplanar = true
	gravel_mat.uv1_world_triplanar = true
	gravel_mat.uv1_scale = Vector3(0.3, 0.3, 0.3)
	gravel_mat.roughness = 1.0
	var grass := StandardMaterial3D.new()
	grass.albedo_texture = noise_color(0.04, Color(0.3, 0.42, 0.2), Color(0.45, 0.52, 0.27), 512)
	grass.uv1_triplanar = true
	grass.uv1_world_triplanar = true
	grass.uv1_scale = Vector3(0.05, 0.05, 0.05)
	grass.roughness = 1.0
	grass.normal_enabled = true
	grass.normal_texture = noise_normal(0.2, 1.4, 256)
	# maydon plitkasi: yomg'irda ho'l, qishda qor (StandardMaterial fasl bilmaydi)
	var plaza := _season_tri(walk_mat.albedo_texture, 0.5, Color(0.84, 0.81, 0.75).srgb_to_linear(), 0.95, 0.0)   # eski StandardMaterial rangi (sRGB) chiziqliga
	var parking := m(Color(0.27, 0.27, 0.28), 0.85)
	var dry := grass.duplicate() as StandardMaterial3D
	dry.albedo_color = Color(1.1, 1.0, 0.75)
	var sport := m(Color(0.25, 0.47, 0.26), 0.9)
	var yard := StandardMaterial3D.new()
	yard.albedo_texture = noise_color(0.03, Color(0.37, 0.38, 0.27), Color(0.33, 0.46, 0.24), 512)
	yard.uv1_triplanar = true
	yard.uv1_world_triplanar = true
	yard.uv1_scale = Vector3(0.03, 0.03, 0.03)
	yard.roughness = 1.0
	yard.normal_enabled = true
	yard.normal_texture = grass.normal_texture
	area_mats = {"residential": yard, "park": grass, "plaza": plaza, "parking": parking, "cemetery": dry, "sport": sport,
		"campus": dry, "industrial": gravel_mat, "water": water_mat, "island": grass}
	# haqiqiy plitkali yer teksturalari (o't, quruq o't + tuproq, tuproq): yaqindan aniq, uzoqdan rang o'zgarishi
	if ResourceLoader.exists(TEX + "ground_grass/ground_grass_albedo.png"):
		area_mats["park"] = _ground_mat(0.15, 0.05, Color(1.0, 1.0, 1.0))
		area_mats["residential"] = _ground_mat(0.55, 0.22, Color(0.86, 0.85, 0.78), {"paths": 1.0})
		area_mats["cemetery"] = _ground_mat(0.85, 0.3, Color(1.05, 1.0, 0.9))
		area_mats["campus"] = _ground_mat(0.7, 0.25, Color(1.02, 1.0, 0.92))
		area_mats["island"] = area_mats["park"]
		# OSM yer turi bo'yicha: o'rilgan maysa, yovvoyi o't/butazor, qurilish joyi (xom tuproq + g'ildirak izi)
		area_mats["park:lawn"] = _ground_mat(0.08, 0.0, Color(0.95, 1.02, 0.9), {"mown": 1.0})
		area_mats["park:wild"] = _ground_mat(0.35, 0.1, Color(0.72, 0.8, 0.62))
		area_mats["site"] = _ground_mat(0.9, 0.95, Color(0.84, 0.78, 0.68), {"ruts": 1.0})
		area_mats["sport"] = _ground_mat(0.0, 0.0, Color(0.95, 1.05, 0.95))
		# parkovka / hovli asfalti: yoriqli tekstura hamma joyda bir xil "qurigan ko'l" bo'lib ko'rinardi (23):
		# endi 20-40 m dog'larda yoriq, orasida silliqroq eski asfalt va qora yamoqlar
		var asf := ShaderMaterial.new()
		var ash := Shader.new()
		ash.code = """shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rgh : hint_roughness_r, filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; }
void fragment() {
	// ko'prik plitasi yon yuzalari ham cho'zilmasin
	vec2 uv = (abs(wn.y) > 0.5 ? wp.xz : (abs(wn.x) > abs(wn.z) ? wp.zy : wp.xy)) * 0.25;
	vec3 c = texture(tex, uv).rgb;
	vec3 cs = textureLod(tex, uv, 6.0).rgb;
	float gr = dot(texture(tex, uv * 3.7 + 0.31).rgb, vec3(0.333)) / max(dot(cs, vec3(0.333)), 0.01);
	float k = smoothstep(0.42, 0.62, _sn(wp.xz / 27.0 + 4.0) * 0.8 + _sn(wp.xz / 6.0) * 0.2);
	vec3 sm = cs * mix(0.9, 1.1, gr * 0.5) * (0.92 + 0.16 * _sn(wp.xz / 3.0 + 1.0));
	c = mix(sm, c, k);
	float pt = step(0.72, _sn(wp.xz / 5.5 + 9.0)) * step(0.5, _sn(wp.xz / 31.0 + 2.0));
	c = mix(c, cs * 0.62, pt);
	c *= vec3(0.39) * mix(1.0, 0.6, wetness);
	ALBEDO = c;
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), texture(nrm, uv).rgb, k * (1.0 - pt));
	ROUGHNESS = mix(mix(0.88, texture(rgh, uv).r, k), 0.32, wetness);
}
"""
		ash.code = SeasonGLSL.inject(ash.code)
		asf.shader = ash
		asf.set_shader_parameter("tex", load(TEX + "ground_cracked_asphalt/ground_cracked_asphalt_albedo.png"))
		asf.set_shader_parameter("nrm", load(TEX + "ground_cracked_asphalt/ground_cracked_asphalt_normal_gl.png"))
		asf.set_shader_parameter("rgh", load(TEX + "ground_cracked_asphalt/ground_cracked_asphalt_roughness.png"))
		asf.next_pass = SeasonGLSL.snow_overlay()
		area_mats["parking"] = asf
		ground_mat = _ground_mat(0.5, 0.14, Color(0.86, 0.86, 0.78), {"paths": 0.6})
	# binolar
	bmats.resize(8)
	bmats[KIND_PANEL] = [_wall_mat(Color8(214, 205, 186), 3.6, 2.8, 0), _wall_mat(Color8(196, 192, 182), 3.6, 2.8, 0),
		_wall_mat(Color8(226, 214, 190), 3.6, 2.8, 0), _wall_mat(Color8(205, 208, 210), 3.6, 2.8, 0)]
	bmats[KIND_MAHALLA] = [_wall_mat(Color8(232, 222, 200), 4.0, 2.9, 1), _wall_mat(Color8(196, 140, 104), 4.0, 2.9, 1),
		_wall_mat(Color8(240, 236, 228), 4.0, 2.9, 1)]
	bmats[KIND_LOW] = [_wall_mat(Color8(224, 216, 198), 4.5, 3.3, 2), _wall_mat(Color8(212, 200, 176), 4.5, 3.3, 2)]
	bmats[KIND_COMMERCIAL] = [_wall_mat(Color8(150, 170, 186), 3.0, 3.5, 3), _wall_mat(Color8(220, 214, 204), 4.0, 3.5, 2)]
	bmats[KIND_PUBLIC] = [_wall_mat(Color8(236, 230, 214), 4.8, 3.6, 2), _wall_mat(Color8(226, 206, 170), 4.8, 3.6, 2)]
	bmats[KIND_RELIGIOUS] = [_wall_mat(Color8(214, 186, 140), 4.0, 4.0, 4)]
	bmats[KIND_INDUSTRIAL] = [_wall_mat(Color8(170, 172, 170), 6.0, 4.5, 5), _wall_mat(Color8(200, 196, 186), 6.0, 4.5, 5)]
	bmats[KIND_TOWER] = [_wall_mat(Color8(120, 150, 175), 3.0, 3.6, 3)]
	roof_flat = StandardMaterial3D.new()
	roof_flat.albedo_texture = noise_color(0.15, Color(0.24, 0.24, 0.25), Color(0.36, 0.35, 0.34), 256)
	roof_flat.uv1_triplanar = true
	roof_flat.uv1_world_triplanar = true
	roof_flat.uv1_scale = Vector3(0.1, 0.1, 0.1)
	roof_flat.roughness = 0.95
	roof_flat.vertex_color_use_as_albedo = true
	roof_tin = StandardMaterial3D.new()
	roof_tin.albedo_texture = _tin_tex()
	roof_tin.vertex_color_use_as_albedo = true
	roof_tin.metallic = 0.55
	roof_tin.roughness = 0.45
	roof_tin.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	roof_flat.next_pass = SeasonGLSL.snow_overlay()     # tomlarda qor
	roof_tin.next_pass = SeasonGLSL.snow_overlay()
	dome_mat = StandardMaterial3D.new()
	dome_mat.albedo_color = Color8(40, 150, 170)
	dome_mat.metallic = 0.2
	dome_mat.roughness = 0.3
	dome_mat.normal_enabled = true
	dome_mat.normal_texture = noise_normal(0.6, 1.0, 256)
	far_mat = StandardMaterial3D.new()
	far_mat.vertex_color_use_as_albedo = true
	far_mat.roughness = 0.95
	far_mat.albedo_texture = _far_tex()
	# yaqinda batafsil bino bor: kit uylari OSM balandligidan past bo'lsa siluet qutisining derazali tomi
	# ustidan chiqib qolardi -> quti faqat yaqin bo'laklar tugaydigan masofadan boshlab ko'rinadi (piksel bo'yicha)
	far_mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
	far_mat.distance_fade_min_distance = FAR_NEAR - 60.0
	far_mat.distance_fade_max_distance = FAR_NEAR
	# no night glow: emission from the whole pale texture lit far silhouette boxes as cream slabs on the night horizon
	far_road_mat = StandardMaterial3D.new()
	far_road_mat.vertex_color_use_as_albedo = true
	far_road_mat.roughness = 0.9
	pole_mat = m(Color(0.25, 0.27, 0.3), 0.4, 0.7)
	for g in 2:
		for c in ["red", "yellow", "green"]:
			var col: Color = {"red": Color(1, 0.04, 0.02), "yellow": Color(1, 0.5, 0.0), "green": Color(0.0, 1, 0.42)}[c]
			var sm := StandardMaterial3D.new()
			sm.albedo_color = col.darkened(0.82)       # o'chgan chiroq: to'q, rangi zo'rg'a bilinadi
			sm.roughness = 0.15
			sm.metallic_specular = 0.9
			sm.emission_enabled = true
			sm.emission = col
			sm.emission_energy_multiplier = 0.0
			sm.set_meta("col", col)
			sig_mats["g%d_%s" % [g, c]] = sm
	sig_body_mat = m(Color(0.035, 0.04, 0.045), 0.55, 0.0)
	sig_head_mesh = _sig_head_mesh()
	sig_head_mesh.resource_name = "svetofor_bosh"     # defect_hunt / floatcheck: ustunga osilgan, yerga tegmaydi
	sig_lens_mesh = CylinderMesh.new()
	(sig_lens_mesh as CylinderMesh).top_radius = 0.125
	(sig_lens_mesh as CylinderMesh).bottom_radius = 0.135
	(sig_lens_mesh as CylinderMesh).height = 0.04
	(sig_lens_mesh as CylinderMesh).radial_segments = 16
	sig_pole_mesh = CylinderMesh.new()
	(sig_pole_mesh as CylinderMesh).top_radius = 0.075
	(sig_pole_mesh as CylinderMesh).bottom_radius = 0.1
	(sig_pole_mesh as CylinderMesh).height = 1.0
	(sig_pole_mesh as CylinderMesh).radial_segments = 8
	# o'zimiz yasagan daraxtlar (tree_kit.gd): yuklanishda bir marta quriladi, katakchalar tayyor meshni oladi
	for sp in TreeKit.SPECIES:
		for v in TreeKit.VARIANTS:
			for lod in 3:
				TreeKit.mesh(sp, v, lod)
	# butalar (city.gd dagi barg kartalari)
	leaf_mat = _card_leaf_mat()
	crown_meshes = [_crown_mesh(11, 52, Vector3(2.9, 2.3, 2.9), false), _crown_mesh(14, 46, Vector3(3.4, 2.7, 3.4), false),
		_crown_mesh(12, 40, Vector3(1.4, 4.8, 1.4), false)]
	# uzoq LOD: kamroq barg kartalari (RTX 3050 uchun uchburchaklar 4 barobar kam)
	crown_far = [_crown_mesh(11, 12, Vector3(2.9, 2.3, 2.9), false), _crown_mesh(14, 12, Vector3(3.4, 2.7, 3.4), false),
		_crown_mesh(12, 10, Vector3(1.4, 4.8, 1.4), false)]
	var tm := CylinderMesh.new()
	tm.top_radius = 0.13
	tm.bottom_radius = 0.24
	tm.height = 4.0
	tm.radial_segments = 6
	trunk_mesh = tm
	stop_mat = StandardMaterial3D.new()
	stop_mat.vertex_color_use_as_albedo = true
	stop_mat.roughness = 0.6
	stop_glass = StandardMaterial3D.new()
	stop_glass.vertex_color_use_as_albedo = true
	stop_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stop_glass.albedo_color = Color(1, 1, 1, 0.35)
	stop_glass.roughness = 0.1
	stop_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	# devor: vertex rangi x suvoq dog'i; soyadagi tomoni ham och ko'rinsin (Toshkent oftobi, oq suvoq)
	wall_mat = ShaderMaterial.new()
	var wsh := Shader.new()
	wsh.code = """
shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
void fragment() {
	vec3 c = COLOR.rgb * texture(tex, UV * 0.5).rgb;
	// pastki 40 sm: chang va namlik izi
	float low = 1.0 - smoothstep(0.0, 0.45, -UV.y * 4.0);
	c *= mix(1.0, 0.78, low);
	ALBEDO = c;
	ROUGHNESS = 0.93;
	EMISSION = c * 0.22;
}
"""
	wall_mat.shader = wsh
	wall_mat.set_shader_parameter("tex", _wall_noise_tex())
	fence_mat = StandardMaterial3D.new()
	fence_mat.albedo_texture = _fence_tex()
	fence_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	fence_mat.alpha_scissor_threshold = 0.5
	fence_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	fence_mat.vertex_color_use_as_albedo = true
	fence_mat.metallic = 0.3
	fence_mat.roughness = 0.55
	trunk_mat = m(Color(0.5, 0.4, 0.3), 0.95)
	# soyali tomoni qop-qora ko'rinmasin (xarita aylanishi: tanalar qora ustunga o'xshardi)
	trunk_mat.emission_enabled = true
	trunk_mat.emission = Color(0.5, 0.4, 0.3)
	trunk_mat.emission_energy_multiplier = 0.22
	var pm := CylinderMesh.new()
	pm.top_radius = 0.08
	pm.bottom_radius = 0.13
	pm.height = 8.5
	pm.radial_segments = 6
	pole_mesh = pm
	# o'zimiz yasagan ko'cha chirog'i (street_kit.gd): ustun + egilgan qo'l + korpus, linza alohida
	var lamp: Array = StreetKit.street_lamp()
	pole_mesh = lamp[0]
	var hm := BoxMesh.new()
	hm.size = Vector3(0.45, 0.18, 1.1)
	head_mesh = hm
	head_mesh = lamp[1]


static var _tri_sh: Shader
## Dunyo triplanar tekstura (StandardMaterial3D uv1_world_triplanar o'rniga) + fasl/qor/namlik.
## leafy 1 = o'simlik (kuz/qishda rangi o'zgaradi), 0 = tosh/asfalt. det = ko'paytiriladigan ikkinchi tekstura.
func _season_tri(tex: Texture2D, scale: float, mul: Color, rough: float, leafy: float, det: Texture2D = null) -> ShaderMaterial:
	if _tri_sh == null:
		_tri_sh = Shader.new()
		_tri_sh.code = SeasonGLSL.inject("""
shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D det : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float scale = 1.0;
uniform vec3 mul = vec3(1.0);
uniform float rough = 1.0;
uniform float leaf_k = 0.0;
varying vec3 wp;
varying vec3 wnv;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wnv = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; }
vec3 tri(sampler2D t, vec3 an) {
	return (texture(t, wp.zy * scale).rgb * an.x + texture(t, wp.xz * scale).rgb * an.y + texture(t, wp.xy * scale).rgb * an.z) / (an.x + an.y + an.z);
}
void fragment() {
	vec3 n = normalize(wnv);
	vec3 an = abs(n);
	vec3 c = tri(tex, an) * tri(det, an) * mul;
	c = season_tint(c, leaf_k);
	float sn = snow_amt(n.y, wp.xz);
	// ho'l tosh/qum quruqdan ~45% to'q va yaltiroq (och rangli maydonlar yomg'irda quruq ko'rinardi)
	float wk = wetness * (1.0 - 0.5 * leaf_k) * clamp(n.y, 0.0, 1.0);
	ALBEDO = mix(c * (1.0 - wk * mix(0.3, 0.55, smoothstep(0.15, 0.5, dot(c, vec3(0.33))))), snow_col(c, wp.xz), sn);
	ROUGHNESS = mix(mix(rough, 0.22, wk * (1.0 - leaf_k)), 0.65, sn);
	SPECULAR = mix(0.5, 0.65, wk * (1.0 - leaf_k));
}
""")
	var m := ShaderMaterial.new()
	m.shader = _tri_sh
	m.set_shader_parameter("tex", tex)
	if det:
		m.set_shader_parameter("det", det)
	m.set_shader_parameter("scale", scale)
	m.set_shader_parameter("mul", Vector3(mul.r, mul.g, mul.b))
	m.set_shader_parameter("rough", rough)
	m.set_shader_parameter("leaf_k", leafy)
	return m


func _road_shader() -> Shader:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled;
// UV.x = chap chetdan qatorlar soni bo'yicha (0..n), UV.y = boshidan metr.
// UV2.x = qatorlar soni n (0 = chorraha, chiziqsiz), UV2.y = teskari yo'nalishli qatorlar c (+100 = chiziqli).
// CUSTOM0 = (uzunlik, boshi: 1 zebra 2 stop, oxiri: 1 zebra 2 stop, qator eni)
// UV2.y ning mingliklari = yo'l turi (Shayxontohur): 0 eski umumiy, 1 hovli yo'li (tuproq/shag'al), 2 tor ko'cha
// eski asfalt, 3 mahalla ko'chasi, 4 o'rta ko'cha (o'chgan chiziq), 5 katta prospekt (yangi), 6 beton plita, 7 tosh yo'l.
uniform sampler2D noise : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D agg : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wet = 0.0;
uniform float pud_wet = 0.0;   // ko'lmaklar yo'ldan sekinroq quriydi (master 126, 591)
uniform float night = 0.0;   // 0 kun .. 1 tun: chiziqlar fara nurini qaytaradi (master 123)
// "STOP" 5x7 harflari, qatorlar yuqoridan (S, T, O, P), bitlar chapdan o'ngga (master 121)
const int STOPG[28] = {15, 16, 16, 14, 1, 1, 30, 31, 4, 4, 4, 4, 4, 4, 14, 17, 17, 17, 17, 17, 14, 30, 17, 17, 30, 16, 16, 16};
// lyuk qopqog'i aylanasidagi bo'rtma yozuv "TOSHKENT" (master 316, o'z dizaynimiz)
const int MHG[56] = {31, 4, 4, 4, 4, 4, 4, 14, 17, 17, 17, 17, 17, 14, 15, 16, 16, 14, 1, 1, 30, 17, 17, 17, 31, 17, 17, 17, 17, 18, 20, 24, 20, 18, 17, 31, 16, 16, 30, 16, 16, 31, 17, 25, 21, 19, 17, 17, 17, 31, 4, 4, 4, 4, 4, 4};
varying vec3 wp;
varying vec4 c0;
varying vec2 u2;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	c0 = CUSTOM0;
	u2 = UV2;
}
float band(float x, float c, float w) { return step(abs(x - c), w * 0.5); }
float nz(vec2 p) { return clamp((pow(texture(noise, p).r, 1.0 / 2.2) - 0.24) / 0.07, 0.0, 1.0); }
float h21(vec2 p) { p = mod(p, 289.0); return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
// sin siz xesh (Hoskins): CPU dagi road_bump_at bilan bir xil natija beradi (chuqur/lyuk joyi)
float hk(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
// silliq qiymat shovqini, p metr / o'lcham (tekstura emas: o'lcham aniq boshqariladi)
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y); }
void fragment() {
	// asfalt: tosh donachalari (aggregate) 2 masshtabda + katta dog'lar
	vec3 ag = texture(agg, wp.xz * 0.35).rgb * 0.6 + texture(agg, wp.xz * 0.083 + 0.37).rgb * 0.4;
	// haqiqiy suratda (Parkent ko'chasi) donachalar 2 m dan ko'rinmaydi: kontrast yarmi, quyoshda iliq-neytral kulrang
	ag = mix(vec3(0.225), ag, 0.5) * vec3(1.05, 1.0, 0.93);
	float macro = texture(noise, wp.xz * 0.012).r;
	vec3 base = ag * (0.86 + macro * 0.55);
	float xcode = floor((u2.x + 0.5) / 16.0);
	float n = floor(u2.x - 16.0 * xcode + 0.5);
	float vxc = xcode > 0.5 ? xcode - 1.0 : -99.0;   // o'rtadagi zebra joyi (m, qirra boshidan, 1 m aniqlik: katta son interpolyatsiyada aniqligini yo'qotmasin)
	float cls = floor(u2.y / 1000.0 + 0.001);
	float u2y = u2.y - cls * 1000.0;
	float xm = wp.x;
	float v = wp.z;
	float W = 0.0;
	float edge = 99.0;
	float lane = 0.5;
	float mh_out = 0.0;
	float oil_out = 0.0;
	float pot_out = 0.0;     // chuqur (o'yiq) ichi
	float pud_out = 0.0;     // ko'lmak bo'ladigan past joy
	float marks = 0.0;
	float yellow = 0.0;
	float endf = 1.0;     // 0 chorraha chegarasida .. 1 ko'cha ichida (118)
	// chorraha yamog'i ko'cha uchidagi asfaltdan och va iliqroq chiqardi (tepadan o'lchandi: chorraha 92, ko'cha uchi 66-72,
	// ko'k ulushi ko'proq): o'lchov bo'yicha moslangan, chegarada to'q/och to'rtburchak ko'rinmasin
	// (prospektda ko'cha yangiroq va ochroq: 0.72, qolganlarida 0.62)
	// chorraha va ko'cha uchi bir xil formula (pastda): ko'chaning o'ziga xos qatlamlari (yosh, yamoq, moy, izlar)
	// uchlarida 3-18 m davomida shu asosga silliq o'tadi, chorraha chegarasida va ko'cha-ko'cha ulanishida chok yo'q
	vec3 base0 = base;
	if (n > 0.5) {
		bool lined = u2y >= 99.5;
		float c = lined ? u2y - 100.0 : u2y;
		float lw = c0.w;
		float L = c0.x;
		xm = UV.x * lw;
		W = n * lw;
		v = UV.y;
		lane = fract(UV.x);
		// qayta asfaltlangan bo'laklar: 40-120 m uzunlikda, ko'ndalang choki bilan (yangisi to'qroq, eskisi och kulrang)
		float sec_id = floor(v / 55.0);
		float sec_r = fract(sin(sec_id * 17.31 + floor(wp.x / 300.0) * 3.7 + floor(wp.z / 300.0) * 1.3) * 4375.85);
		float age = sec_r;                       // 0 yangi .. 1 eski
		if (cls > 4.5 && cls < 5.5) age = 0.3 + sec_r * 0.45;    // prospekt: suratdagidek och kulrang, bir oz yangiroq
		else if (cls > 3.5 && cls < 4.5) age = 0.35 + 0.65 * sec_r;
		else if (cls > 1.5) age = 0.65 + 0.35 * sec_r;            // mahalla, tor ko'cha: eski
		// chorraha chegarasida chok ko'rinmasin (118): uchlarda yosh chorrahaniki bilan bir xil (0.55) ga o'tadi
		endf = smoothstep(3.0, 18.0, min(v, L - v));
		age = mix(0.55, age, endf);
		base *= mix(0.78, 1.12, age);
		base = mix(base, base * vec3(1.0, 0.98, 0.94), age * 0.4);
		float sf = fract(v / 55.0);
		float seam = (1.0 - smoothstep(0.03, 0.08, min(sf, 1.0 - sf) * 55.0)) * step(10.0, v) * step(v, L - 10.0);
		base = mix(base, vec3(0.08), seam * 0.7);
		// g'ildirak izlari: tosh ochilgan, och va silliq yo'laklar
		float trk = smoothstep(0.11, 0.03, abs(lane - 0.27)) + smoothstep(0.11, 0.03, abs(lane - 0.73));
		base = mix(base, base * 1.1 + 0.015, trk * (0.35 + 0.4 * age) * endf);
		// yamoqlar: notekis chetli ta'mirlangan joylar (yangi qora asfalt), chetida bitum
		float pn = nz(wp.xz * 0.21 + 5.0) * 0.7 + nz(wp.xz * 0.9 + 2.0) * 0.3;
		float pz = step(cls > 1.5 && cls < 3.5 ? 0.5 : 0.62, nz(wp.xz * 0.017 + 9.0));   // eski ko'chada yamoq ko'proq
		float inpatch = smoothstep(0.66, 0.68, pn) * pz;
		base = mix(base, ag * 0.72, inpatch);
		// to'rtburchak yamoqlar (125): kesib qayta asfaltlangan, chetida qora bitum chizig'i
		if (cls > 1.5 && cls < 4.5) {
			float rc = floor(v / 23.0);
			float rh = hk(vec2(rc, floor(UV.x)) + floor(wp.xz / 197.0) * 5.0);
			if (rh < 0.3 + 0.25 * age) {
				vec2 rcen = vec2((floor(UV.x) + 0.25 + 0.5 * hk(vec2(rc, 4.2))) * lw, (rc + 0.3 + 0.4 * rh / 0.55) * 23.0);
				vec2 rhs = vec2(0.4 + 0.6 * hk(vec2(rc, 8.1)), 0.6 + 1.0 * hk(vec2(rc, 2.6)));
				vec2 rq = abs(vec2(xm, v) - rcen) - rhs;
				float rin = step(max(rq.x, rq.y), 0.0);
				base = mix(base, ag * mix(0.62, 0.85, hk(vec2(rc, 6.6))), rin);
				base = mix(base, vec3(0.05, 0.05, 0.055), (1.0 - smoothstep(0.0, 0.04, abs(max(rq.x, rq.y)))) * 0.85);
			}
		}
		float pedge = (smoothstep(0.645, 0.665, pn) - smoothstep(0.675, 0.7, pn)) * pz;
		// yoriqlarni to'ldirgan qora bitum chiziqlari (eski bo'laklarda ko'p)
		float seal = (1.0 - smoothstep(0.0, 0.01, abs(nz(wp.xz * 0.05 + 3.3) - 0.5))) * step(0.5, nz(wp.xz * 0.013 + 1.7)) * step(0.45, age);
		seal = max(seal, pedge);
		base = mix(base, vec3(0.06, 0.06, 0.065), seal * 0.8);
		// moy dog'lari: qator o'rtasida, svetofor oldida (to'xtab turadigan joy) ko'proq
		float stopz = max(1.0 - smoothstep(6.0, 20.0, v), 1.0 - smoothstep(6.0, 20.0, L - v));
		float oil = smoothstep(0.62 - 0.12 * stopz, 0.86, nz(wp.xz * 0.32 + 11.0)) * (1.0 - smoothstep(0.12, 0.3, abs(lane - 0.5)));
		base *= 1.0 - 0.32 * oil;
		// quduq lyuklari (cho'yan, aylana naqshli, atrofida beton halqa): har 38 m katakda ehtimol bilan
		vec2 mc = vec2(floor(UV.x), floor(v / 38.0));
		float mr = hk(mc + floor(wp.xz / 211.0) * 13.0 + 0.5);
		float mh = 0.0;
		float mhr = 0.0;
		if (mr > 0.55 && n > 0.5 && (cls < 0.5 || (cls > 1.5 && cls < 5.5))) {
			vec2 mcen = vec2((mc.x + 0.3 + 0.4 * fract(mr * 7.0)) * lw, (mc.y + 0.5) * 38.0);
			float d = length(vec2(xm, v) - mcen);
			mh = 1.0 - step(0.34, d);
			mhr = step(0.34, d) * (1.0 - step(0.46, d));
			float groove = step(0.5, fract(d * 18.0)) * step(0.06, d) * step(d, 0.3);
			vec2 q = vec2(xm, v) - mcen;
			float grid = step(0.82, fract(q.x * 12.0)) + step(0.82, fract(q.y * 12.0));
			vec3 iron = vec3(0.13, 0.125, 0.12) * (1.0 + 0.35 * groove + 0.15 * clamp(grid, 0.0, 1.0) * step(d, 0.22));
			if (d > 0.235 && d < 0.29) {
				float ang = atan(q.y, q.x) / 6.2831853 + 0.5 + fract(mr * 3.0);
				float slot = fract(ang) * 10.0;
				int li = int(floor(slot));
				int col = int(floor(fract(slot) * 6.0));
				int row = int(floor((0.29 - d) / 0.055 * 7.0));
				if (li < 8 && col < 5 && row >= 0 && row < 7 && ((MHG[li * 7 + row] >> (4 - col)) & 1) == 1)
					iron = vec3(0.3, 0.29, 0.27);     // shina yeyib yaltiratgan bo'rtma harf
			}
			// lyuk atrofi: kvadrat qilib qayta asfaltlangan, cho'kkan (13): qora yamoq, chetida chok, halqa ichi soyada
			float msq = max(abs(q.x), abs(q.y));
			float mpat = step(0.46, d) * (1.0 - step(0.78, msq)) * step(0.5, fract(mr * 13.0));
			base = mix(base, ag * 0.62, mpat * 0.85);
			base = mix(base, vec3(0.05), (1.0 - smoothstep(0.0, 0.03, abs(msq - 0.78))) * step(0.5, fract(mr * 13.0)) * 0.7);
			base = mix(base, iron, mh);
			base = mix(base, vec3(0.36, 0.35, 0.33), mhr);
			base *= 1.0 - 0.35 * mhr * smoothstep(0.34, 0.4, d) * (1.0 - smoothstep(0.4, 0.46, d));
			pud_out = max(pud_out, mpat * 0.5);
		}
		// chuqurlar (12, 46): 9 m katakda, eski ko'chalarda ko'proq; notekis cheti, ichida shag'al, devori soyada
		if (cls > 1.5 && cls < 4.5) {
			vec2 pc = vec2(floor(xm / 3.0), floor(v / 9.0));
			float pr = hk(pc + floor(wp.xz / 173.0) * 7.0);
			float pchance = cls < 3.5 ? 0.32 : 0.14;
			if (pr < pchance) {
				vec2 pcen = vec2((pc.x + 0.2 + 0.6 * hk(pc + 3.1)) * 3.0, (pc.y + 0.2 + 0.6 * hk(pc + 7.7)) * 9.0);
				vec2 dq = vec2(xm, v) - pcen;
				float prad = 0.22 + 0.4 * hk(pc + 1.9);
				float pd = length(dq * vec2(1.0, 0.75)) / prad + 0.45 * (vn(wp.xz / 0.25 + pr * 40.0) - 0.5);
				float inside = 1.0 - smoothstep(0.92, 1.0, pd);
				// ichi: to'q shag'al, yuqori devori soyada (chuqurlik hissi), tubi yorug'roq
				vec3 grav = vec3(0.19, 0.185, 0.18) * (0.55 + 0.9 * texture(agg, wp.xz * 2.2).r);
				float wall = smoothstep(0.45, 0.95, pd) * smoothstep(-0.2, 0.6, dq.y / prad);
				grav *= 1.0 - 0.6 * wall;
				base = mix(base, grav, inside);
				float lip = smoothstep(0.9, 1.0, pd) * (1.0 - smoothstep(1.0, 1.25, pd));
				base = mix(base, base * 1.25 + 0.03, lip * 0.6);      // sinib ochilgan och chet
				pot_out = inside;
			}
		}
		mh_out = mh;
		oil_out = oil;
		// bordyur yonidagi chang va qum
		edge = min(xm, W - xm);
		float gut = 1.0 - smoothstep(0.0, 0.7, edge);
		base = mix(base, vec3(0.4, 0.37, 0.32) * (0.8 + 0.4 * nz(wp.xz * 0.5)), gut * 0.55);
		base *= 1.0 - 0.25 * gut * step(0.72, nz(wp.xz * 1.7 + 4.0));
		// bordyur yonidagi past joylar: yomg'irda ko'lmak, quruqda loyqa dog' (47, 48)
		if (cls > 1.5 && cls < 5.5) {
			float lowz = smoothstep(0.62, 0.7, vn(vec2(xm * 0.5, v / 6.0) + 31.0)) * (1.0 - smoothstep(0.4, 1.5, edge));
			pud_out = max(pud_out, lowz);
		}
		// ko'lmaklar yo'l bo'ylab (21): eski/hovli yo'lda ko'p, katta prospektda kam; yo'l bo'ylab cho'zinchoq
		// (g'ildirak izi), chetlari notekis; quriganda kichrayadi
		float pag = cls < 2.5 ? 1.0 : (cls < 3.5 ? 0.75 : (cls < 4.5 ? 0.5 : 0.3));
		float pb = vn(vec2(xm * 0.55, v * 0.16) + 17.0) * 0.6 + vn(wp.xz * 0.21 + 5.0) * 0.25 + vn(wp.xz * 1.3) * 0.15;
		pud_out = max(pud_out, smoothstep(0.7 - 0.12 * pag, 0.76 - 0.12 * pag, pb) * (0.85 + 0.15 * vn(wp.xz * 0.6 + 9.0)));
		vec3 bj = base0 * 0.84;
		bj = mix(bj, bj * vec3(1.0, 0.98, 0.94), 0.22);
		base = mix(bj, base, endf);
		pud_out *= endf;
		pot_out *= endf;
		// yomg'ir suvi panjaralari (49): chorrahaga 7 m qolganda, ikki bordyur yonida, 0.4 x 0.8 m
		if (cls > 3.5 && cls < 5.5) {
			float gz = min(abs(v - 7.0), abs(L - 7.0 - v));
			float gx = min(abs(xm - 0.3), abs(W - 0.3 - xm));
			// panjara atrofi: suv oqib kelgan qorong'i nam dog', loyqa (120)
			base *= 1.0 - 0.35 * (1.0 - smoothstep(0.0, 1.0, max(gz / 0.9, gx / 0.5)));
			pud_out = max(pud_out, (1.0 - smoothstep(0.3, 1.0, max(gz / 0.9, gx / 0.5))) * 0.7);
			if (gz < 0.4 && gx < 0.2) {
				float slot = step(0.45, fract(v * 12.0)) * step(0.025, 0.2 - gx);
				base = mix(vec3(0.11, 0.105, 0.1), vec3(0.02), slot);
				mh_out = 1.0;
			}
		}
		// butun songa yaxlitlanadi: interpolyatsiyada 2.0 -> 1.99999 bo'lib, mod(sb, 2) zebra shartini
		// piksel sayin yoqib-o'chirardi (svetoforli, zebrasiz uchlarda nuqtali zebra)
		float za = floor(c0.y + 0.5);
		float zb = floor(c0.z + 0.5);
		float sa = mod(za, 4.0);
		float sb = mod(zb, 4.0);
		float tfa = floor(za / 4.0 + 0.001);   // 1 chapga chiqish bor, 2 o'ngga (haqiqiy chorraha)
		float tfb = floor(zb / 4.0 + 0.001);
		// zebra ustida qator va o'rta chiziqlar to'xtaydi (zebra oldidan 0.5 m)
		float zgap = 1.0 - max(max(step(0.5, mod(sa, 2.0)) * step(v, 4.9), step(0.5, mod(sb, 2.0)) * step(L - 4.9, v)), step(abs(v - vxc), 2.2));
		if (lined) {
			marks += band(xm, 0.3, 0.14) + band(xm, W - 0.3, 0.14);
			float near_end = step(v, 22.0) + step(L - 22.0, v);
			for (int k = 1; k < 8; k++) {
				if (float(k) >= n) break;
				if (abs(float(k) - c) < 0.1) continue;
				float dash = max(step(fract(v / 12.0), 0.28), near_end);
				marks += band(xm, float(k) * lw, 0.13) * dash * zgap;
			}
			if (c > 0.1 && c < n - 0.1) {
				if (n >= 4.0) {
					marks += (band(xm, c * lw - 0.13, 0.12) + band(xm, c * lw + 0.13, 0.12)) * zgap;
				} else {
					marks += band(xm, c * lw, 0.13) * zgap;
				}
			}
		}
		// zebra (piyoda o'tish joyi) va stop-chiziq
		if (mod(sa, 2.0) > 0.5 && v > 0.8 && v < 4.4) marks += step(fract(xm / 1.1), 0.5) * step(0.4, xm) * step(xm, W - 0.4);
		if (mod(sb, 2.0) > 0.5 && v < L - 0.8 && v > L - 4.4) marks += step(fract(xm / 1.1), 0.5) * step(0.4, xm) * step(xm, W - 0.4);
		// yo'nalish strelkalari: svetofor oldidan 24-30 m da, har qatorda (ko'p qatorli ko'chalarda)
		// juda qisqa bo'lakda (< 34 m) strelka zebra/chorrahaga yoki qarama-qarshi uchdagisiga tushadi (139)
		if ((n - c >= 2.0 || c >= 2.0) && L >= 34.0) {
			float lx = (fract(UV.x) - 0.5) * lw;
			float ae = L - v - 24.0;            // oxiriga boruvchilar (xm > c*lw)
			float as_ = v - 24.0;               // boshiga boruvchilar (xm < c*lw)
			float aa = 0.0;
			if (sb > 1.5 && xm > c * lw && n - c >= 2.0 && ae > 0.0 && ae < 5.0) aa = ae;
			if (sa > 1.5 && xm < c * lw && c >= 2.0 && as_ > 0.0 && as_ < 5.0) aa = as_;
			if (aa > 0.0) {
				// haydovchi tomonidan: chap qatorda chapga, o'ng qatorda to'g'ri+o'ngga, o'rtada to'g'ri (122)
				bool fwd_l = xm > c * lw;
				float dx = lx * (fwd_l ? 1.0 : -1.0);
				float nl = fwd_l ? n - c : c;
				float li = fwd_l ? floor(UV.x) - c : c - 1.0 - floor(UV.x);
				float shaft = step(abs(lx), 0.09) * step(1.3, aa);
				float head = step(aa, 1.3) * step(abs(lx), 0.45 * aa / 1.3);
				float arr = max(shaft, head);
				float tf = fwd_l ? tfb : tfa;
				bool can_l = mod(tf, 2.0) > 0.5;
				bool can_r = tf > 1.5;
				if (li < 0.5 && can_l) {
					float t = (-dx - 0.33) / 0.42;
					arr = shaft * step(1.36, aa) + step(abs(aa - 1.45), 0.09) * step(-0.33, dx) * step(dx, 0.09)
						+ step(0.0, t) * step(t, 1.0) * step(abs(aa - 1.45), 0.42 * (1.0 - t));
				} else if (li > nl - 1.5 && can_r) {
					float t = (dx - 0.3) / 0.36;
					arr = max(arr, step(abs(aa - 2.9), 0.08) * step(0.0, dx) * step(dx, 0.3)
						+ step(0.0, t) * step(t, 1.0) * step(abs(aa - 2.9), 0.34 * (1.0 - t)));
				}
				marks += clamp(arr, 0.0, 1.0);
			}
		}
		if (sa > 1.5 && v > 5.0 && v < 5.45 && xm < c * lw) marks += 1.0;
		if (sb > 1.5 && v < L - 5.0 && v > L - 5.45 && xm > c * lw) marks += 1.0;
		// stop-chiziq oldida har qatorda "STOP" yozuvi: cho'zilgan harflar (haydovchiga to'g'ri o'qiladi)
		if (L > 30.0 && lw > 2.6) {
			float lx2 = (fract(UV.x) - 0.5) * lw;
			float dd = -1.0;
			float sx = 1.0;
			if (sb > 1.5 && xm > c * lw) dd = (L - 5.45) - v;
			if (sa > 1.5 && xm < c * lw) { dd = v - 5.45; sx = -1.0; }
			float ty = (dd - 0.7) / 3.2;
			float tx = (sx * lx2 + 0.42 * lw) / (0.84 * lw);
			if (ty > 0.0 && ty < 1.0 && tx > 0.0 && tx < 1.0) {
				int li = int(floor(tx * 4.0));
				int col = int(floor(fract(tx * 4.0) * 6.0));
				int row = int(floor(ty * 7.0));
				if (col < 5) {
					int bits = STOPG[li * 7 + row];
					marks += float((bits >> (4 - col)) & 1);
				}
			}
		}
	}
	if (n < 0.5 && (cls < 0.5 || (cls > 1.5 && cls < 5.5))) {
		// chorraha: yo'l uchlari bilan bir xil yosh (0.55) va tus, aks holda chegarasida rang choki chiqadi (118)
		base *= 0.84;     // ko'cha uchidagi bj bilan aynan bir xil (yuqorida)
		base = mix(base, base * vec3(1.0, 0.98, 0.94), 0.22);
	}
	// yoriqlar (faqat eski joylarda; mahalla va tor ko'chalarda hamma joyda)
	float old_a = smoothstep(0.5, 0.7, nz(wp.xz * 0.011 + 7.0));
	// eski ko'chada ham bir tekis emas: 30-60 m bo'laklarda kam/ko'p yoriq (butun ko'cha "qurigan ko'l" bo'lmasin)
	if (cls > 1.5 && cls < 3.5) old_a = max(old_a, endf * mix(0.15, 0.9, smoothstep(0.3, 0.7, vn(wp.xz / 38.0 + 3.0))));
	if (cls > 4.5 && cls < 5.5) old_a *= 0.3;
	float cr = 1.0 - smoothstep(0.0, 0.018, abs(nz(wp.xz * 0.09) - 0.5));
	base *= 1.0 - 0.3 * cr * old_a;
	// timsoh terisi yoriqlari (127): eski ko'chada dog'-dog' bo'lib mayda katakli to'r (Voronoi)
	float az = smoothstep(0.62, 0.72, vn(wp.xz / 7.0 + 13.0)) * old_a * (cls > 4.5 && cls < 5.5 ? 0.0 : 1.0) * endf;
	if (az > 0.01 && n > 0.5) {
		vec2 g = wp.xz / 0.32;
		vec2 gi = floor(g);
		float f1 = 9.0;
		float f2 = 9.0;
		for (int yy = -1; yy <= 1; yy++) {
			for (int xx = -1; xx <= 1; xx++) {
				vec2 o = vec2(float(xx), float(yy));
				vec2 pt = o + vec2(hk(gi + o), hk(gi + o + 17.0)) - fract(g);
				float dd2 = dot(pt, pt);
				if (dd2 < f1) { f2 = f1; f1 = dd2; } else if (dd2 < f2) { f2 = dd2; }
			}
		}
		float alg = 1.0 - smoothstep(0.0, 0.05, sqrt(f2) - sqrt(f1));
		base *= 1.0 - 0.3 * alg * az;
	}
	float rough = 0.9;
	vec3 dirt = vec3(0.45, 0.41, 0.34) * (0.8 + 0.3 * vn(wp.xz / 6.0)) * (0.9 + 0.2 * texture(agg, wp.xz * 0.7).r * 2.0);
	// --- yo'l turlari (Shayxontohur) ---
	if (cls > 1.5 && cls < 3.5) {
		// yoriqlarda o't (36), ustma-ust yotqizilgan qatlamlar: chekkada pastki eski qatlam ko'rinadi (37)
		float gr = cr * old_a * step(0.55, vn(wp.xz / 1.5 + 8.0));
		base = mix(base, vec3(0.2, 0.27, 0.1) * (0.8 + 0.4 * vn(wp.xz / 0.3)), gr * 0.75);
		// chekka uvalanib tuproqqa o'tadi (3): notekis chiziq, ichkarisida qora sinish chizig'i, ust qatlam pog'onasi
		float jag = 0.04 + 1.1 * vn(wp.xz / 2.5 + 2.7) * vn(wp.xz / 7.0 + 0.4) + 0.14 * vn(wp.xz / 0.35);
		float lay = jag + 0.12 + 0.5 * vn(wp.xz / 4.0 + 6.1);
		base = mix(base, base * 1.18 + 0.03, (1.0 - step(lay, edge)) * step(jag, edge) * 0.6);
		float rim = smoothstep(jag - 0.06, jag, edge) * (1.0 - smoothstep(jag, jag + 0.05, edge));
		base = mix(base, vec3(0.07), rim * 0.55);
		float out_ = 1.0 - step(jag, edge);
		base = mix(base, dirt * mix(1.0, 0.86, step(0.6, texture(agg, wp.xz * 0.6).r * 2.0)), out_);
		rough = mix(rough, 1.0, out_);
		marks *= 1.0 - out_;
	} else if (cls > 5.5 && cls < 6.5) {
		// beton plitalar (4): 1.5 x 3 m (eniga 2 qator), choklari tuproq/o't, har plita o'z rangi, ba'zisi yorilgan, cho'kkan
		vec2 sc = vec2(xm / max(W * 0.5, 1.0), v / 3.0);
		if (n < 0.5) sc = wp.xz / vec2(1.5, 3.0);
		vec2 id = floor(sc);
		vec2 f = fract(sc);
		float hr = fract(sin(dot(id + floor(wp.xz / 500.0), vec2(27.1, 61.7))) * 43758.5);
		vec3 con = vec3(0.5, 0.49, 0.46) * (0.78 + 0.3 * hr) * (0.85 + 0.3 * texture(agg, wp.xz * 0.5).r * 2.0);
		con = mix(con, con * vec3(0.78, 0.76, 0.72), smoothstep(0.2, 0.6, vn(wp.xz / 3.0) * vn(wp.xz / 9.0 + 2.0)));
		float jw = 0.025 + 0.02 * hr;
		float joint = 1.0 - step(jw, f.x) * step(f.x, 1.0 - jw) * step(jw * 0.5, f.y) * step(f.y, 1.0 - jw * 0.5);
		float crk = step(0.84, hr) * (1.0 - smoothstep(0.0, 0.006, abs(f.y - 0.3 - 0.4 * f.x - 0.04 * sin(f.x * 23.0 + hr * 20.0))));
		con *= 1.0 - 0.18 * step(0.88, hr);                      // cho'kkan, namli plita
		base = mix(con, vec3(0.16, 0.14, 0.11), max(joint, crk * 0.8));
		base = mix(base, vec3(0.22, 0.3, 0.12), joint * step(0.5, vn(wp.xz / 1.2)) * 0.7);
		float out_ = 1.0 - step(0.06 + 0.45 * vn(wp.xz / 2.0), edge);
		base = mix(base, dirt, out_);
		rough = 0.86;
		marks = 0.0;
	} else if (cls > 6.5) {
		// tosh yo'l (45): to'rtburchak toshlar qator-qator, choklarda tuproq, toshlar yeyilgan silliq
		vec2 sc = vec2(xm / 0.18, v / 0.13);
		if (n < 0.5) sc = wp.xz / vec2(0.18, 0.13);
		sc.x += step(0.5, fract(floor(sc.y) * 0.5)) * 0.5;
		vec2 id = floor(sc);
		vec2 f = fract(sc);
		float hr = fract(sin(dot(id, vec2(12.9898, 78.233))) * 43758.5453);
		vec2 dd = min(f, 1.0 - f);
		float stone = smoothstep(0.04, 0.14, min(dd.x, dd.y * 0.75));
		vec3 sc_ = mix(vec3(0.42, 0.4, 0.37), vec3(0.56, 0.51, 0.44), hr) * (0.8 + 0.25 * vn(wp.xz / 4.0));
		base = mix(vec3(0.2, 0.17, 0.13), sc_ * (0.85 + 0.15 * (1.0 - length(f - 0.5))), stone);
		float out_ = 1.0 - step(0.06 + 0.5 * vn(wp.xz / 2.0 + 5.0), edge);
		base = mix(base, dirt, out_);
		rough = mix(0.95, 0.7, stone);
		marks = 0.0;
	} else if (cls > 0.5 && cls < 1.5) {
		// hovli yo'li (5): shibalgan tuproq + shag'al, ikki g'ildirak izi, o'rtasida va chetida o'tlar
		float gv = texture(agg, wp.xz * 0.6).r * 2.0;
		vec3 g = mix(dirt, vec3(0.56, 0.53, 0.48) * (0.8 + 0.4 * gv), smoothstep(0.35, 0.75, vn(wp.xz / 5.0 + 4.0)) * 0.6);
		g = mix(g, g * 0.7, step(0.62, gv) * 0.5);                  // yirik tosh
		float lr = n > 0.5 ? UV.x / n : 0.5;
		float rut = smoothstep(0.07, 0.02, abs(abs(lr - 0.5) - 0.15));
		g = mix(g, g * 0.82 + vec3(0.02, 0.015, 0.0), rut * 0.6);
		float hump = 1.0 - smoothstep(0.03, 0.08, abs(lr - 0.5));
		float wz = vn(wp.xz / 2.5 + 3.0) * (0.5 + vn(wp.xz / 0.6 + 1.0));
		float weeds = max(hump * smoothstep(0.45, 0.65, wz), (1.0 - smoothstep(0.1, 0.8, edge)) * smoothstep(0.4, 0.6, wz));
		if (n < 0.5) weeds = smoothstep(0.7, 0.9, wz);
		g = mix(g, vec3(0.22, 0.27, 0.11) * (0.7 + 0.5 * texture(agg, wp.xz * 1.7).r * 2.0), weeds * 0.75);
		float pud = smoothstep(0.78, 0.82, vn(wp.xz / 4.0 + 5.5)) * (1.0 - hump);   // o'ra (chuqurcha), nam
		g *= 1.0 - 0.25 * pud;
		base = g;
		rough = mix(1.0, 0.5, pud * wet);
		marks = 0.0;
	}
	// ko'lmak: quruqda loyqa och dog' (chekkasi qoraroq halqa), yomg'irda qorong'i oyna
	float silt = pud_out * (1.0 - wet);
	base = mix(base, base * 0.85 + vec3(0.05, 0.047, 0.042), silt * 0.3);
	pud_out = max(pud_out, pot_out * 0.8);
	marks = clamp(marks, 0.0, 1.0);
	marks *= 1.0 - 0.5 * old_a * smoothstep(0.4, 0.8, nz(wp.xz * 0.7));
	float wear = smoothstep(0.35, 0.75, texture(noise, wp.xz * 0.9 + 3.1).g * 1.6);
	if (cls > 4.5 && cls < 5.5) wear = 0.8 + 0.2 * wear;     // prospekt: yangi, yorqin bo'yoq (20, 51)
	else if (cls > 3.5 && cls < 4.5) wear *= 0.45;             // o'rta ko'cha: o'chgan chiziqlar (2, 52)
	// bo'yoq donador: tosh uchlari orasidan asfalt ko'rinadi
	float grain = smoothstep(0.25, 0.55, texture(agg, wp.xz * 1.3).r * 2.2);
	vec3 paint = mix(vec3(0.84, 0.84, 0.8), vec3(0.9, 0.72, 0.18), yellow);
	float pa = marks * (0.45 + 0.4 * wear) * (0.55 + 0.45 * grain);
	// g'ildirak izida bo'yoq yeyilgan (zebra, to'xtash chizig'i): izlar notekis, prospektda kamroq
	float wtk = smoothstep(0.13, 0.04, abs(lane - 0.27)) + smoothstep(0.13, 0.04, abs(lane - 0.73));
	pa *= 1.0 - clamp(wtk, 0.0, 1.0) * (cls > 4.5 && cls < 5.5 ? 0.3 : 0.6) * (0.5 + 0.5 * vn(vec2(lane * 9.0, v * 0.7)));
	if (cls > 3.5 && cls < 4.5) pa *= 0.55 + 0.45 * smoothstep(0.3, 0.7, nz(wp.xz * 0.04 + 2.0));
	ALBEDO = mix(base, paint, pa);
	ALBEDO *= mix(1.0, 0.62, wet);
	// tunda bo'yoqdagi shisha sharchalar fara nurini qaytaradi: yaqin (15-70 m) chiziqlar yaltiraydi
	float cam_d = length(wp - CAMERA_POSITION_WORLD);
	EMISSION = paint * pa * night * 0.55 * (1.0 - smoothstep(15.0, 70.0, cam_d)) * (1.0 - 0.5 * wet);
	ROUGHNESS = mix(mix(rough, 0.62, pa), 0.3, wet * (cls > 0.5 && cls < 1.5 ? 0.3 : 1.0));   // nam asfalt xira yaltiraydi, ko'lmak - oyna
	// lyuk temiri va moy dog'i silliqroq yaltiraydi
	if (n > 0.5) { ROUGHNESS = mix(ROUGHNESS, 0.45, max(mh_out, oil_out * 0.6)); }
	// chuqur ichi xira (shag'al), yomg'irda suv to'ladi
	ROUGHNESS = mix(ROUGHNESS, 0.95, pot_out * (1.0 - wet));
	float pw = max(wet, pud_wet);
	float water = smoothstep(0.8 - 0.35 * pw, 0.86 - 0.3 * pw, pud_out) * min(1.0, pw * 2.0);   // quriganda sayozi avval yo'qoladi
	// tuproq yo'lda ko'lmak loyqa, asfaltda qora oyna
	ALBEDO = mix(ALBEDO, ALBEDO * (cls > 0.5 && cls < 1.5 ? vec3(0.5, 0.42, 0.32) : vec3(0.25)), water);
	ROUGHNESS = mix(ROUGHNESS, 0.02, water);
	SPECULAR = mix(mix(0.3, 0.55, wet), 0.65, water);
	// yomg'ir tomchilari ko'lmakda halqa to'lqin chizadi (2 qatlam katak, har katakda o'z fazasi)
	vec2 rn = vec2(0.0);
	float rfade = smoothstep(0.5, 0.8, water) * wet * (1.0 - smoothstep(6.0, 22.0, cam_d));   // uzoqda halqa = shovqin
	if (rfade > 0.01) {
		for (int k = 0; k < 2; k++) {
			vec2 rg = wp.xz * (2.6 + float(k) * 1.7) + float(k) * 3.3;
			vec2 ci = floor(rg);
			vec2 d = fract(rg) - 0.5 - (vec2(hk(ci + 1.7), hk(ci + 3.1)) - 0.5) * 0.5;
			float ph = fract(TIME * (0.9 + 0.5 * hk(ci)) + hk(ci + 7.0));
			float r = length(d);
			float ring = exp(-pow((r - ph * 0.42) * 22.0, 2.0)) * (1.0 - ph);
			rn += d / max(r, 0.001) * ring * cos((r - ph * 0.42) * 70.0);
		}
		rn *= rfade;
	}
	// ko'lmak osmonni aks ettiradi (Fresnel, EMISSION da: GL rejimida radiance aksi kuchsiz) - pastdan
	// qaraganda yo'ldan och, tepadan qoramtir oyna
	float pf = water * (0.08 + 0.75 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0));
	ALBEDO *= 1.0 - pf;
	EMISSION += vec3(0.42, 0.45, 0.49) * pf * (1.0 - 0.85 * night);
	// normal dunyo koordinatasida: ustma-ust tushgan lentalar (chorraha, kesishgan ko'chalar) bir xil
	// yoritiladi, shuning uchun z-fighting oq chiziqli bant bo'lib ko'rinmaydi (tangent mesh ga bog'liq emas)
	vec2 nt = texture(nrm, wp.xz * 0.25).rg * 2.0 - 1.0;
	float ns = 0.35 * (1.0 - wet * 0.7) * (1.0 - water);
	// qor: qatnov qismida g'ildirak izlari qorasiz (nam, qoramtir), chekka va hovli yo'llari oq;
	// trotuar/hovlida ko'proq qoladi
	float sv = snow_amt(1.0, wp.xz);
	float ln = fract(UV.x) + (vn(vec2(UV.y * 0.05, floor(UV.x) * 7.1)) - 0.5) * 0.14;   // izlar to'g'ri chiziq emas
	float trk = n > 0.5 ? 1.0 - smoothstep(0.05, 0.16, min(abs(ln - 0.27), abs(ln - 0.73))) : 0.0;
	float snr = sv * (n > 0.5 && !(cls > 0.5 && cls < 1.5) ? mix(0.7, 0.08, trk) * smoothstep(0.0, 0.8, snow_cover) : 0.85);
	ALBEDO *= 1.0 - 0.3 * snow_cover * (1.0 - snr);
	ALBEDO = mix(ALBEDO, mix(vec3(0.6, 0.61, 0.63), snow_col(ALBEDO * 1.25, wp.xz), sv), snr);
	ROUGHNESS = mix(mix(ROUGHNESS, 0.25, snow_cover * trk), 0.6, snr);
	EMISSION *= 1.0 - snr;
	ns *= 1.0 - snr;
	vec3 wn = normalize(vec3(nt.x * ns + rn.x * 0.12, 1.0, nt.y * ns + rn.y * 0.12));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
}
"""
	sh.code = SeasonGLSL.inject(sh.code)
	return sh


## Fasad: 4 x 4 katak (eni cw, balandligi fh) li tekstura. style: 0 panel, 1 mahalla uyi, 2 suvoq, 3 shisha, 4 g'isht ravoqli, 5 tunuka.
func _wall_mat(tint: Color, cw: float, fh: float, style_: int) -> StandardMaterial3D:
	var day := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	var lit := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	lit.fill(Color.BLACK)
	var curtains := [Color8(196, 170, 120), Color8(150, 60, 55), Color8(220, 215, 200), Color8(90, 120, 150), Color8(170, 140, 90), Color8(120, 150, 110)]
	day.fill(tint)
	for i in 4:
		for j in 4:
			var x0 := i * 128
			var y0 := j * 128
			var pv := rng.randf_range(-0.03, 0.03)
			var pc := Color(tint.r + pv, tint.g + pv, tint.b + pv * 1.2)
			if style_ == 5:
				for x in 128:
					var s := 0.08 * sin(x * 0.8)
					day.fill_rect(Rect2i(x0 + x, y0, 1, 128), Color(pc.r + s, pc.g + s, pc.b + s))
				continue
			day.fill_rect(Rect2i(x0, y0, 128, 128), pc)
			for k in 220:
				var d := rng.randf_range(-0.045, 0.045)
				day.set_pixel(x0 + rng.randi_range(0, 127), y0 + rng.randi_range(0, 127), Color(pc.r + d, pc.g + d, pc.b + d))
			if style_ == 0:
				day.fill_rect(Rect2i(x0, y0, 128, 2), pc.darkened(0.35))
				day.fill_rect(Rect2i(x0, y0, 2, 128), pc.darkened(0.35))
			var wx := x0 + 30
			var wy := y0 + 28
			var ww := 68
			var wh := 60
			if style_ == 1:
				wx = x0 + 36; ww = 56; wy = y0 + 34; wh = 50
				if rng.randf() < 0.35:
					continue  # mahalla uylarida ko'p devor yopiq
			elif style_ == 3:
				wx = x0 + 3; ww = 122; wy = y0 + 6; wh = 112
			elif style_ == 4:
				wx = x0 + 34; ww = 60; wy = y0 + 22; wh = 80
			var frame := Color8(236, 234, 228) if rng.randf() < 0.7 else Color8(110, 78, 50)
			if style_ == 3:
				frame = Color8(70, 76, 82)
			day.fill_rect(Rect2i(wx - 4, wy - 4, ww + 8, wh + 8), frame)
			var glass := Color8(52, 66, 80) if style_ != 3 else Color8(64, 96, 120)
			for gy in wh:
				var t := float(gy) / wh
				day.fill_rect(Rect2i(wx, wy + gy, ww, 1), glass.lerp(Color8(130, 150, 170), (1.0 - t) * 0.45))
			if style_ == 4:   # ravoq tepasi
				for ax in ww:
					var hh := int(14.0 * sqrt(maxf(0.0, 1.0 - pow((ax - ww / 2.0) / (ww / 2.0), 2.0))))
					day.fill_rect(Rect2i(wx + ax, wy - hh, 1, hh), glass.darkened(0.2))
			if style_ != 3:
				var cc: Color = curtains[rng.randi() % curtains.size()]
				if rng.randf() < 0.7:
					var cwp := rng.randi_range(10, 26)
					day.fill_rect(Rect2i(wx, wy, cwp, wh), cc.darkened(0.25))
					day.fill_rect(Rect2i(wx + ww - cwp, wy, cwp, wh), cc.darkened(0.25))
				day.fill_rect(Rect2i(wx + ww / 2 - 2, wy, 4, wh), frame)
				day.fill_rect(Rect2i(wx - 6, wy + wh + 4, ww + 12, 5), pc.darkened(0.2))
			else:
				day.fill_rect(Rect2i(x0, y0 + 118, 128, 10), Color8(60, 66, 72))
			if rng.randf() < 0.4:
				var lc := Color(1.0, 0.82, 0.52) if rng.randf() < 0.75 else Color(0.78, 0.88, 1.0)
				lit.fill_rect(Rect2i(wx, wy, ww, wh), lc)
	day.generate_mipmaps()
	lit.generate_mipmaps()
	var s := StandardMaterial3D.new()
	s.albedo_texture = ImageTexture.create_from_image(day)
	s.vertex_color_use_as_albedo = true
	s.emission_enabled = true
	s.emission_texture = ImageTexture.create_from_image(lit)
	s.emission = Color.WHITE
	s.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	s.emission_energy_multiplier = 0.0
	s.roughness = 0.85 if style_ != 3 else 0.2
	s.metallic = 0.05 if style_ != 3 else 0.5
	s.normal_enabled = true
	s.normal_texture = plaster_normal
	s.normal_scale = 0.3
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	s.set_meta("cell", Vector2(cw, fh))
	window_mats.append(s)
	return s


func _tin_tex() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for x in 64:
		var s := 0.82 + 0.18 * sin(x * TAU / 8.0)
		img.fill_rect(Rect2i(x, 0, 1, 64), Color(s, s, s))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _far_tex() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.86, 0.84, 0.8))
	for j in 4:
		for i in 4:
			var c := Color(0.32, 0.36, 0.42) if rng.randf() < 0.65 else Color(0.95, 0.8, 0.5)
			img.fill_rect(Rect2i(i * 16 + 4, j * 16 + 4, 8, 8), c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# ============================================================ umumiy qatlam

const TEX := "res://assets/textures/"
var ground_mat: Material
## Trotuar/bordyur tashqi chetidan yerga o'tish lentasi: chetda nam-qoramtir tuproq va chang, tashqariga
## notekis chegara bilan so'nadi (yer va trotuar orasidagi chizg'ich bilan chizilgandek qattiq chiziq yo'qoladi).
## COLOR.r = 1: UV.x trotuardan boshlanadi; 0: teskari.
const BANK_W := 1.0
## Qor uyumi chizig'i: uchlari 5 m kesiladi (chorraha/piyoda o'tish joyiga uyum chiqmasin), 2.5 m qadam.
func _bank_line(line: PackedVector2Array) -> PackedVector2Array:
	var L := 0.0
	for i in line.size() - 1:
		L += line[i].distance_to(line[i + 1])
	if L < 14.0:
		return PackedVector2Array()
	return _Mesh._dens(_sub(line, 5.0, L - 5.0), 2.5)
var _bank_m: ShaderMaterial
## Qor uyumi: lenta UV.x = metr (chap chetdan), COLOR.r = 1 bo'lsa bordyur o'ng chetda, COLOR.g = 1 tepa (bordyurga yaqin) bo'lak.
## Balandlik snow_cover bilan o'sadi, joyida notekis; yo'l tomoni kir-kulrang (g'ildirak loyi). Qorsiz yo'l ostida qoladi.
func _snowbank_mat() -> ShaderMaterial:
	if _bank_m:
		return _bank_m
	var sh := Shader.new()
	sh.code = SeasonGLSL.inject("""
shader_type spatial;
varying vec3 wp;
varying float kerb;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// yo'l tomonidagi chetdan masofa, m (0 .. BANK_W = 1)
	float dist = COLOR.r > 0.5 ? (COLOR.g > 0.5 ? 0.68 + UV.x : UV.x) : (COLOR.g > 0.5 ? 1.0 - UV.x : 0.68 - UV.x);
	kerb = clamp(dist, 0.0, 1.0);
	// kurak bilan uyilgan: 3-10 m li do'ngliklar, orasida kurab o'tilgan bo'shliqlar
	float lump = smoothstep(0.25, 0.55, _sn(wp.xz * 0.13 + 3.7)) * (0.45 + 0.55 * _sn(wp.xz * 0.27) + 0.4 * _sn(wp.xz * 1.1));
	float prof = smoothstep(0.0, 0.68, dist) * mix(1.0, 0.85, smoothstep(0.68, 1.0, dist));
	VERTEX.y += smoothstep(0.3, 0.95, snow_cover) * prof * lump * 0.55;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;   // ko'tarilgandan keyin: fragmentdagi normal uyum qiyaligini ko'rsin
}
void fragment() {
	vec3 n = normalize(cross(dFdx(wp), dFdy(wp)));
	if (n.y < 0.0) { n = -n; }
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float dirt = (1.0 - kerb) * 0.8 + 0.45 * _sn(wp.xz * 1.3) - 0.2;
	vec3 c = mix(SNOW_COL, vec3(0.36, 0.34, 0.31), clamp(dirt, 0.0, 0.8));   // yo'l tomoni g'ildirak loyidan kir
	ALBEDO = c * (0.92 + 0.08 * _sn(wp.xz * 9.0));
	ROUGHNESS = mix(0.6, 0.35, wetness);
}
""")
	_bank_m = ShaderMaterial.new()
	_bank_m.shader = sh
	return _bank_m


func _apron_mat() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix;
uniform sampler2D macro : filter_linear, repeat_enable;
uniform float w = 1.6;
uniform float rs = 1.0;     // reach ko'paytmasi (kanal bo'yi nam tuprog'i uchun keng)
uniform vec3 c0 : source_color = vec3(0.43, 0.4, 0.34);
uniform vec3 c1 : source_color = vec3(0.52, 0.48, 0.41);
uniform float amax = 0.7;
varying vec3 wp;
varying float flip;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; flip = COLOR.r; }
void fragment() {
	float d = flip > 0.5 ? UV.x : w - UV.x;
	float n1 = texture(macro, wp.xz / 7.3).r;
	float n2 = texture(macro, wp.xz / 1.1 + 0.37).r;
	float n3 = texture(macro, wp.xz / 0.21 + 0.71).r;
	float reach = (0.25 + 0.75 * n1 + 0.3 * (n2 - 0.5)) * rs;
	float a = 1.0 - smoothstep(reach * 0.25, reach + 0.25 * rs * (n3 - 0.5), d);
	vec3 dust = mix(c0, c1, n2);
	// bordyur tagida 15 sm qoramtir tuproq (soya, nam, axlat)
	dust *= mix(0.72, 1.0, smoothstep(0.03, 0.2, d)) * (0.88 + 0.24 * n3);
	ALBEDO = mix(dust * (1.0 - 0.3 * wetness), snow_col(dust * 0.6, wp.xz), snow_amt(1.0, wp.xz));
	ALPHA = clamp(a, 0.0, 1.0) * amax;
	ROUGHNESS = 1.0;
	SPECULAR = 0.2;
}
"""
	sh.code = SeasonGLSL.inject(sh.code)
	var mt := ShaderMaterial.new()
	mt.shader = sh
	var nt := NoiseTexture2D.new()
	nt.seamless = true
	nt.width = 256
	nt.height = 256
	var fn := FastNoiseLite.new()
	fn.frequency = 0.02
	fn.fractal_octaves = 3
	nt.noise = fn
	mt.set_shader_parameter("macro", nt)
	mt.set_shader_parameter("w", APRON_W)
	return mt


var _ground_shader_res: Shader

## Yer: o't / quruq o't + tuproq / tuproq teksturalari dunyo koordinatasida (3.5 m va 13 m qadamda ikki marta,
## takrorlanish ko'rinmasin), katta dog'lar bilan aralashtiriladi. dryness 0..1, dirt 0..1.
func _ground_mat(dryness: float, dirt: float, tint: Color, extra := {}) -> ShaderMaterial:
	if _ground_shader_res == null:
		_ground_shader_res = Shader.new()
		_ground_shader_res.code = """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D g_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D g_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D d_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D d_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro : filter_linear, repeat_enable;
uniform float dryness = 0.4;
uniform float dirt = 0.2;
uniform vec3 tint : source_color = vec3(1.0);
uniform float mown = 0.0;
uniform float ruts = 0.0;
uniform float paths = 0.0;
uniform float fw = 3.0;
varying vec3 wp;
varying vec3 wn;
#ifdef FRINGE
varying float fd;
#endif
vec2 h2(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }
// Voronoy: x = eng yaqin nuqtagacha, y = ikkinchisigacha, z = katak tasodifiy soni
vec3 vor(vec2 x) {
	vec2 n = floor(x); vec2 f = fract(x);
	float d1 = 8.0; float d2 = 8.0; vec2 id = n;
	for (int j = -1; j <= 1; j++) { for (int i = -1; i <= 1; i++) {
		vec2 g = vec2(float(i), float(j));
		vec2 r = g + h2(n + g) - f;
		float d = dot(r, r);
		if (d < d1) { d2 = d1; d1 = d; id = n + g; } else if (d < d2) { d2 = d; }
	} }
	return vec3(sqrt(d1), sqrt(d2), h2(id + 7.3).x);
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
#ifdef FRINGE
	fd = COLOR.r > 0.5 ? UV.x : fw - UV.x;
#endif
}
void fragment() {
	vec2 u1 = wp.xz / 3.5;
	vec2 u2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * wp.xz / 13.0;
	// makro shovqin: har xil burilish va karrali bo'lmagan davrlar (27 m li bir xil dog'lar to'ri ko'rinardi)
	float m1 = texture(macro, mat2(vec2(0.96, 0.28), vec2(-0.28, 0.96)) * wp.xz / 173.0).r;
	float m2 = texture(macro, mat2(vec2(0.6, -0.8), vec2(0.8, 0.6)) * wp.xz / 61.3 + vec2(0.37, 0.11)).r;
	// mayda shovqin ikki xil burilish/davrdan: bitta 9.7 m li namuna tepadan to'r bo'lib takrorlanardi
	float m3 = 0.5 + (texture(macro, mat2(vec2(0.82, -0.57), vec2(0.57, 0.82)) * wp.xz / 11.3 + vec2(0.71, 0.53)).r
		+ texture(macro, mat2(vec2(0.34, 0.94), vec2(-0.94, 0.34)) * wp.xz / 7.9 + vec2(0.23, 0.87)).r - 1.0) * 0.8;
	// plitka naqshi tepadan to'r bo'lib ko'rinmasin: mayda tafsilot kontrasti o'rtacha rangga (yuqori mip) yaqinlashtiriladi
	// uzoqdan/tepadan (piksel > ~8 sm) mayda tafsilot o'rtacha rangga o'tadi; yaqinda to'liq tekstura
	float px = length(fwidth(wp.xz));
	float k = mix(0.6, 0.05, smoothstep(0.04, 0.3, px));
	// yaqinda (piksel < ~1-5 sm): teksturaning o'z rangi va to'liq tafsiloti
	float near = 1.0 - smoothstep(0.008, 0.05, px);
	k = max(k, near);
	// rang faqat o'rtacha (yuqori mip) dan; tekstura faqat yorug'lik tafsiloti beradi, shunda rangli plitka naqshi ko'rinmaydi
	vec3 ga = textureLod(g_alb, vec2(0.5), 12.0).rgb;
	vec3 da = textureLod(d_alb, vec2(0.5), 12.0).rgb;
	vec3 ta = textureLod(t_alb, vec2(0.5), 12.0).rgb;
	vec3 W = vec3(0.333);
	float lg = dot(mix(texture(g_alb, u1).rgb, texture(g_alb, u2).rgb, 0.5), W) / max(dot(ga, W), 0.01);
	float ld = dot(mix(texture(d_alb, u1).rgb, texture(d_alb, u2).rgb, 0.5), W) / max(dot(da, W), 0.01);
	float lt = dot(mix(texture(t_alb, u1 * 1.3).rgb, texture(t_alb, u2 * 2.1).rgb, 0.5), W) / max(dot(ta, W), 0.01);
	vec3 g = ga * mix(1.0, lg, k);
	vec3 d = da * mix(1.0, ld, k);
	vec3 t = ta * mix(1.0, lt, k);
	g = mix(g, texture(g_alb, u1).rgb, near * 0.7);
	d = mix(d, texture(d_alb, u1).rgb, near * 0.7);
	t = mix(t, texture(t_alb, u1 * 1.3).rgb, near * 0.7);
	// quruq o't: somon-kulrang (teksturaning o'zi to'q sariq)
	d = mix(d, vec3(dot(d, vec3(0.33))) * vec3(0.98, 1.04, 0.78), 0.45);
	// Toshkent lyossi: och kulrang-jigarrang tuproq (bog'/park emas joylarda asosiy rang)
	t = mix(t, vec3(dot(t, vec3(0.33))) * vec3(1.08, 1.02, 0.92), 0.6) * 0.98;
	float fm = m1 * 0.65 + m2 * 0.35;
	// quruq o't: keng, yumshoq o'tishli
	float wd = smoothstep(0.15, 0.85, fm + (dryness - 0.5) * 0.9 + (m3 - 0.5) * 0.18);
	// ochiq tuproq: hovli va yo'lak bo'yi (dirt katta bo'lsa asosiy qoplama), qirrasi m3 bilan notekis
	float wt = smoothstep(0.22, 0.8, (1.0 - fm) * 0.6 + dirt * 0.7 + (m3 - 0.5) * 0.22);
	g = mix(g * vec3(0.9, 1.0, 0.88), g * vec3(1.08, 1.03, 0.8), smoothstep(0.3, 0.7, m2));
	vec3 c = mix(g, d * vec3(1.05, 1.0, 0.9), wd);
	c = mix(c, t, wt);
	// katta dog'lar (50-200 m): quyoshda oqargan, nam/zichlangan to'q, quruq joyda kuygan qora. Yumshoq makro
	// shovqin o'zi 0.5 atrofida, shuning uchun tor chegarali smoothstep: tepadan bir xil gilam bo'lib ko'rinmasin
	float pA = texture(macro, mat2(vec2(0.77, 0.64), vec2(-0.64, 0.77)) * wp.xz / 131.0 + vec2(0.19, 0.73)).r;
	float pB = texture(macro, mat2(vec2(0.28, -0.96), vec2(0.96, 0.28)) * wp.xz / 89.0 + vec2(0.61, 0.05)).r;
	float ed = (m3 - 0.5) * 0.12;
	float bleach = smoothstep(0.55, 0.65, pA + ed);
	float darkp = smoothstep(0.55, 0.65, 1.0 - pA + ed);
	float burnt = smoothstep(0.73, 0.79, pB + ed * 1.5) * (1.0 - mown) * smoothstep(0.3, 0.6, dryness);
	vec3 lum = vec3(dot(c, vec3(0.333)));
	c = mix(c, mix(lum, c, 0.6) * 1.13, bleach * 0.8);
	c = mix(c, c * vec3(0.84, 0.82, 0.76), darkp * 0.8);
	c = mix(c, lum * vec3(0.66, 0.6, 0.52), burnt * 0.45);
	c *= mix(0.95, 1.04, m3) * tint;
	float rough_add = 0.0;
	// o'rilgan maysa: 3 m li och/to'q yo'llar (o'roq mashinasi izi), chetlari yumshoq
	if (mown > 0.0) {
		float sv = dot(wp.xz, vec2(0.87, 0.5)) / 4.5;
		c *= 1.0 + mown * 0.08 * sin(sv * 3.14159) * smoothstep(0.2, 0.6, 1.0 - wt);
		// haqiqiy maysa bir tekis emas: sug'orilmagan sarg'ish joylar (5-25 m), oyoq bosgan siyrak dog'lar (1-3 m)
		float lq = texture(macro, mat2(vec2(0.6, 0.8), vec2(-0.8, 0.6)) * wp.xz / 19.0 + vec2(0.37, 0.11)).r * 0.7
			+ texture(macro, wp.xz / 5.3 + vec2(0.05, 0.83)).r * 0.3;
		float dry_l = smoothstep(0.52, 0.74, lq) * mown;
		c = mix(c, mix(lum, d, 0.6) * vec3(1.05, 1.0, 0.86) * tint, dry_l * 0.5);
		float worn = smoothstep(0.7, 0.9, texture(macro, mat2(vec2(0.31, -0.95), vec2(0.95, 0.31)) * wp.xz / 2.9 + vec2(0.7, 0.2)).r * 0.75
			+ texture(macro, wp.xz / 0.9 + vec2(0.2, 0.5)).r * 0.25) * mown;
		c = mix(c, mix(c, t * tint, 0.7), worn * 0.6);
		c = mix(vec3(dot(c, vec3(0.333))), c, 1.0 - 0.15 * mown);
	}
	// g'ildirak izlari (qurilish joyi) va piyoda so'qmoqlari (hovli/bo'sh yer): egri, siyrak chiziqlar
	if (ruts + paths > 0.0) {
		vec2 ax = vec2(0.6, 0.8);
		float warp = (texture(macro, wp.xz / 97.0).r - 0.5) * 18.0;
		float v = dot(wp.xz, ax) + warp;
		float seg = smoothstep(0.45, 0.6, texture(macro, vec2(dot(wp.xz, vec2(-ax.y, ax.x)) / 160.0, floor(v / 17.0) * 0.137)).r);
		float f = fract(v / 17.0) * 17.0;
		float r1 = 1.0 - smoothstep(0.12, 0.3, abs(f - 7.0));
		float r2 = 1.0 - smoothstep(0.12, 0.3, abs(f - 8.8));
		float rut = max(r1, r2) * seg * ruts;
		c = mix(c, t * 0.72, rut * 0.75);
		rough_add -= rut * 0.1;
		float pth = (1.0 - smoothstep(0.25, 0.6, abs(f - 3.0))) * seg * paths * step(0.5, fract(floor(v / 17.0) * 0.618));
		c = mix(c, t * 1.04, pth * 0.7);
		wt = max(wt, max(rut, pth));
	}
	if (near > 0.001) {
		// ochiq tuproqda shag'al: 4-12 sm toshlar, quruq o't orasida kamroq
		float bare = clamp(wt + wd * 0.35, 0.0, 1.0);
		// toshlar bir xil yumaloq chuqurchaga o'xshamasin: chetlari shovqin bilan buralgan (notekis shakl), o'lchami
		// 1-5 sm gacha farqli, zichligi 5 m li dog'larda to'p-to'p; yorug' tomonida chet yaltiraydi (bo'rtiq ko'rinadi)
		vec2 pw = (vec2(texture(macro, wp.xz / 0.37).r, texture(macro, wp.xz / 0.37 + vec2(0.5, 0.21)).r) - 0.5) * 0.3;
		vec2 pq = wp.xz / 0.11 + pw;
		float pden = (0.03 + 0.14 * bare) * (0.35 + 1.3 * texture(macro, wp.xz / 5.3 + vec2(0.7, 0.3)).r);
		vec3 pv = vor(pq);
		float prad = mix(0.1, 0.42, fract(pv.z * 13.7));
		float peb = step(pv.z, pden) * (1.0 - smoothstep(prad - 0.06, prad, pv.x));
		vec3 pc = mix(c, mix(vec3(0.42, 0.39, 0.34), vec3(0.55, 0.51, 0.45), fract(pv.z * 31.1)) * tint, 0.45);
		// tosh soyasi: siljitilgan nuqtada tosh bor-u bu yerda yo'q bo'lsa, quyoshga teskari tomonda soya
		vec3 pv2 = vor(pq - vec2(0.014, 0.01) / 0.11);
		float prad2 = mix(0.1, 0.42, fract(pv2.z * 13.7));
		float peb2 = step(pv2.z, pden) * (1.0 - smoothstep(prad2 - 0.06, prad2, pv2.x));
		vec3 pv3 = vor(pq + vec2(0.014, 0.01) / 0.11);
		float prad3 = mix(0.1, 0.42, fract(pv3.z * 13.7));
		float peb3 = step(pv3.z, pden) * (1.0 - smoothstep(prad3 - 0.06, prad3, pv3.x));
		c *= 1.0 - max(peb2 - peb, 0.0) * 0.3 * near * bare;
		float lit = 1.0 + max(peb - peb3, 0.0) * 0.28;
		c = mix(c, pc * (0.9 + 0.15 * (1.0 - pv.x / max(prad, 0.01))) * lit, peb * near * bare);
		// quruq o't tuplari: o't bor joyda 30-50 sm li to'p-to'p o'simlik, tuproq ustida siyrak
		vec3 tv = vor(wp.xz / 0.32 + vec2(3.1, 1.7));
		float tden = (0.18 * wd + 0.12 * (1.0 - wd) * (1.0 - wt)) * (1.0 - mown);
		float tx = tv.x + (texture(macro, wp.xz / 0.25).r - 0.5) * 0.25;
		float tuft = step(tv.z, tden) * (1.0 - smoothstep(0.12, 0.4, tx));
		float tl = dot(texture(d_alb, wp.xz / 0.45).rgb, vec3(0.333)) / max(dot(da, vec3(0.333)), 0.01);
		vec3 tc = mix(vec3(0.3, 0.32, 0.18), vec3(0.5, 0.46, 0.3), fract(tv.z * 17.3)) * tl * tint;
		c = mix(c, tc, tuft * near * 0.75);
		c *= 1.0 - (1.0 - smoothstep(0.3, 0.55, tx)) * step(tv.z, tden) * 0.12 * near;
		// quruq zichlangan tuproq yoriqlari (40-70 sm li bo'laklar)
		vec3 cv = vor(wp.xz / 0.55 + vec2(m3 * 0.6));
		float crack = (1.0 - smoothstep(0.008, 0.03, cv.y - cv.x)) * smoothstep(0.65, 0.95, wt) * smoothstep(0.6, 0.9, dryness + m2 * 0.3)
			* smoothstep(0.42, 0.62, texture(macro, wp.xz / 1.7).r);
		c *= 1.0 - crack * 0.28 * near;
		rough_add = peb * near * -0.15;
	}
	// relyef soyasi (kartadagi kabi): quyosh tomonga (main.gd sun -48/35) qaragan qiyalik ochroq, teskarisi to'qroq.
	// Peshin quyoshi tik turganda yorug'lik o'zi qiyalikni deyarli ko'rsatmaydi.
	c *= 1.0 + clamp(dot(wn.xz, vec2(0.57, 0.82)) * 1.6, -0.18, 0.18);
	// haqiqiy notekislik: 0.5-6 m li do'ng/chuqurchalar (bo'rtiq ~4-12 sm) normal + chuqurda biroz to'qroq.
	// Uzoqda so'nadi (tepadan to'r ko'rinmasin); o'rilgan gazonda tekisroq, qarovsiz yer va qurilishda kuchliroq.
	float ba = (1.0 - smoothstep(0.04, 0.25, px)) * mix(1.0, 0.35, mown) * (1.0 + 0.6 * ruts);
	if (ba > 0.001) {
		mat2 r1 = mat2(vec2(0.86, 0.51), vec2(-0.51, 0.86));
		mat2 r2 = mat2(vec2(0.42, -0.91), vec2(0.91, 0.42));
		vec2 pa = r1 * wp.xz / 23.0 + vec2(0.13, 0.71);
		vec2 pb = r2 * wp.xz / 7.1 + vec2(0.47, 0.29);
		float e = 0.004;
		float ha = texture(macro, pa).r, hb = texture(macro, pb).r;
		// macro tekstura: 256 px, chastota 0.012 -> do'ng ~2 m (pa) va ~0.6 m (pb)
		vec2 ga = vec2(texture(macro, pa + vec2(e, 0.0)).r - ha, texture(macro, pa + vec2(0.0, e)).r - ha) / e;
		vec2 gb = vec2(texture(macro, pb + vec2(e, 0.0)).r - hb, texture(macro, pb + vec2(0.0, e)).r - hb) / e;
		// gradient dunyo koordinatasiga (r^T / masshtab), balandlik amplitudasi metrda
		vec2 g = transpose(r1) * ga / 23.0 * 1.2 + transpose(r2) * gb / 7.1 * 0.32;
		vec3 bn = normalize(normalize(wn) + vec3(-g.x * ba, 0.0, -g.y * ba));
		NORMAL = normalize((VIEW_MATRIX * vec4(bn, 0.0)).xyz);
		c *= 1.0 + ((ha - 0.5) * 0.1 + (hb - 0.5) * 0.06) * ba;
	}
	// fasl, qor, namlik (weather.gd global uniformlari)
	c = season_tint(c, 1.0);
	float sn = snow_amt(normalize(wn).y, wp.xz);
	c = mix(c * (1.0 - 0.35 * wetness), snow_col(c, wp.xz), sn);
	ALBEDO = c;
	vec3 n = mix(mix(texture(g_nrm, u1).rgb, texture(g_nrm, u2).rgb, 0.5), mix(texture(d_nrm, u1).rgb, texture(d_nrm, u2).rgb, 0.5), max(wd, wt));
	NORMAL_MAP = n;
	// normal ham uzoqda so'nadi: tepadan ko'rinadigan uchburchak naqsh shu edi
	NORMAL_MAP_DEPTH = 1.2 * k;
	ROUGHNESS = mix(mix(0.97 + rough_add, 0.45, wetness), 0.7, sn);
#ifdef FRINGE
	// maydon cheti: to'g'ri chiziq o'rniga zig-zag chegara; ~7 m li dog'larda chet 0.25..fw-0.85 m tashqariga chiqadi.
	// lenta tashqi qirrasigacha yetmaydi (u to'g'ri chiziq bo'lardi)
	float f1 = texture(macro, mat2(vec2(0.88, 0.47), vec2(-0.47, 0.88)) * wp.xz / 23.0 + vec2(0.13, 0.41)).r;
	float f2 = texture(macro, wp.xz / 1.3 + vec2(0.61, 0.27)).r;
	float reach = (fw - 0.9) * smoothstep(0.3, 0.72, f1) + 0.3 + 0.3 * (f2 - 0.5);
	ALPHA = 1.0 - smoothstep(reach - 0.4, reach + 0.4, fd);
#endif
}
"""
		_ground_shader_res.code = SeasonGLSL.inject(_ground_shader_res.code)
	var mt := ShaderMaterial.new()
	mt.shader = _ground_shader_res
	mt.set_shader_parameter("g_alb", load(TEX + "ground_grass/ground_grass_albedo.png"))
	mt.set_shader_parameter("g_nrm", load(TEX + "ground_grass/ground_grass_normal_gl.png"))
	mt.set_shader_parameter("d_alb", load(TEX + "ground_dry_grass_dirt/ground_dry_grass_dirt_albedo.png"))
	mt.set_shader_parameter("d_nrm", load(TEX + "ground_dry_grass_dirt/ground_dry_grass_dirt_normal_gl.png"))
	mt.set_shader_parameter("t_alb", load(TEX + "ground_packed_dirt/ground_packed_dirt_albedo.png"))
	var nt := NoiseTexture2D.new()
	nt.width = 256; nt.height = 256
	nt.seamless = true
	var fn := FastNoiseLite.new()
	fn.frequency = 0.012
	fn.fractal_octaves = 3
	nt.noise = fn
	mt.set_shader_parameter("macro", nt)
	mt.set_shader_parameter("dryness", dryness)
	mt.set_shader_parameter("dirt", dirt)
	mt.set_shader_parameter("tint", tint)
	for k in extra:
		mt.set_shader_parameter(k, extra[k])
	return mt


var _fringe_shader: Shader
var _fringe_mats := {}

## Maydon materialining chet nusxasi: shu rang/naqsh, lekin tashqariga qarab notekis so'nadi (FRINGE).
func _fringe_mat(mt: ShaderMaterial) -> ShaderMaterial:
	if _fringe_mats.has(mt):
		return _fringe_mats[mt]
	if _fringe_shader == null:
		_fringe_shader = Shader.new()
		_fringe_shader.code = _ground_shader_res.code.replace("render_mode cull_disabled;",
			"render_mode cull_disabled, depth_draw_never, blend_mix;\n#define FRINGE")
	var f: ShaderMaterial = mt.duplicate()
	f.shader = _fringe_shader
	f.set_shader_parameter("fw", AREA_FRINGE)
	_fringe_mats[mt] = f
	return f


func _osm_ground() -> void:
	var ext: Array = doc["meta"]["extent"]
	var c := Vector2((ext[0] + ext[2]) * 0.5, (ext[1] + ext[3]) * 0.5)
	var sz := Vector2(ext[2] - ext[0], ext[3] - ext[1]) + Vector2(3000, 3000)
	var g := StandardMaterial3D.new()
	g.albedo_texture = noise_color(0.02, Color(0.31, 0.35, 0.22), Color(0.43, 0.42, 0.31))
	g.uv1_triplanar = true
	g.uv1_world_triplanar = true
	g.uv1_scale = Vector3(0.02, 0.02, 0.02)
	g.normal_enabled = true
	g.normal_texture = noise_normal(0.05, 2.0)
	g.roughness = 1.0
	var gm: Material = ground_mat if ground_mat else g
	if shx_only and not _canal_corridors().is_empty():
		_ground_with_canals(c, sz, gm)
	else:
		plane(Vector3(c.x, 0, c.y), sz, gm)
	if shx_only:
		_district_edge(SHX)
	# butun xarita ostida tekis yer (plitka hali qurilmagan joyda ham yiqilib ketmaslik uchun)
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	cs.position.y = -0.6     # yo'ldan pastroq: mashinani yuqoriga itarmaydi, faqat yiqilishni to'xtatadi
	static_body.add_child(cs)


## Hamma maydonlar (park, maydon, suv, qabriston...) 512 m li guruhlarda, bir marta.
func _areas_global() -> void:
	var groups := {}
	var fringes := {}
	var tris := 0
	# faqat Shayxontohur rejimida: hudud chegarasidan 300 m tashqaridagi maydonlar ko'rinmaydi (devor + tuman)
	var keep := play_rect.grow(300.0)
	for a in doc["areas"]:
		var mk: String = a["k"] + ":" + a.get("s", "")
		if not area_mats.has(mk):
			mk = a["k"]
		var mt = area_mats.get(mk)
		if mt == null:
			continue
		var poly0 := P(a["pts"])
		if poly0.size() < 3:
			continue
		if shx_only and not keep.intersects(_bbox(poly0)):
			continue
		var pieces: Array = [poly0] if a["k"] == "water" else _cut_canals(poly0)
		var c := poly0[0]
		var gk := "%s|%d,%d" % [mk, floori(c.x / 512.0), floori(c.y / 512.0)]
		if not groups.has(gk):
			groups[gk] = [PackedVector3Array(), mt]
		var y := Y_AREA if a["k"] != "water" else Y_WATER
		if a["k"] == "residential":
			y = Y_AREA - 0.02
		if a["k"] == "plaza" or a["k"] == "parking":
			y += 0.015
		if a["k"] == "island":
			y = Y_ROAD + 0.04
		var arr: PackedVector3Array = groups[gk][0]
		for poly0b: PackedVector2Array in pieces:
			# 12 m: relyefda bir-birining ustidagi maydonlar (hovli ustida maysa) 2 sm farq bilan turadi; 24 m li
			# uchburchaklarda pastdagisi tepadagidan chiqib, to'g'ri qirrali tuproq dog'lari berardi
			for poly: PackedVector2Array in _grid_pieces(poly0b, 12.0):
				if shx_only and not keep.has_point(poly[0]):
					continue
				var idx := Geometry2D.triangulate_polygon(poly)
				for i in idx:
					arr.append(Vector3(poly[i].x, y + (Terrain.at(poly[i]) - TERR_SAG * 0.66 if Terrain.on else 0.0), poly[i].y))
				tris += idx.size() / 3
		groups[gk][0] = arr
		if mt is ShaderMaterial and mt.shader == _ground_shader_res and a["k"] != "island":
			if not fringes.has(gk):
				var fm := _Mesh.new()
				fringes[gk] = [fm, _fringe_mat(mt)]
			# hamma chet lentalari bitta balandlikda, barcha maydonlardan yuqorida: bir xil balandlikdagi ikki maydon
			# (maysa ustidagi kampus, quruq hovli) chegarasi ham ikki tomondan aralashadi. +3.5 sm: relyefda maydon 24 m li
			# uchburchaklarda, lenta 8 m da egiladi; kichikroq farqda lenta joy-joyida maydon ostida qolib, chet to'g'ri chiqardi
			_area_fringe(fringes[gk][0], poly0, Y_AREA + 0.012 - (TERR_SAG * 0.66 if Terrain.on else 0.0))
	for gk in fringes:
		_add_mesh(self, fringes[gk][0].commit(), fringes[gk][1], false)
	for gk in groups:
		var verts: PackedVector3Array = groups[gk][0]
		if verts.is_empty():
			continue     # guruhning hamma maydonlari o'yin chegarasidan tashqarida: bo'sh surface xato beradi
		var nr := PackedVector3Array()
		nr.resize(verts.size())
		nr.fill(Vector3.UP)
		if Terrain.on:
			for i in verts.size():
				nr[i] = Terrain.normal(verts[i].x, verts[i].z)
		var arrs := []
		arrs.resize(Mesh.ARRAY_MAX)
		arrs[Mesh.ARRAY_VERTEX] = verts
		arrs[Mesh.ARRAY_NORMAL] = nr
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.material_override = groups[gk][1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	stats["area_tris"] = tris


## Maydon chegarasi bo'ylab tashqariga AREA_FRINGE lenta; kanal yo'lagiga tushadigan qirralar o'tkazib yuboriladi.
func _area_fringe(m: _Mesh, poly: PackedVector2Array, y: float) -> void:
	var n := poly.size()
	# offset_line ning + tomoni tashqarigami: eng uzun qirra o'rtasidan 5 sm siljitib tekshiriladi
	var li := 0
	for i in n:
		if poly[i].distance_squared_to(poly[(i + 1) % n]) > poly[li].distance_squared_to(poly[(li + 1) % n]):
			li = i
	var e := PackedVector2Array([poly[li], poly[(li + 1) % n]])
	var out := not Geometry2D.is_point_in_polygon((RoadGraph.offset_line(e, 0.05)[0] + RoadGraph.offset_line(e, 0.05)[1]) * 0.5, poly)
	var run := PackedVector2Array()
	for i in n + 1:
		var a := poly[i % n]
		var ok := i < n
		if ok:
			var b := poly[(i + 1) % n]
			var mid := (a + b) * 0.5
			var nr := (b - a).orthogonal().normalized() * 1.5
			for cc in _canal_corr:
				if cc[1].grow(3.0).has_point(mid) and (Geometry2D.is_point_in_polygon(mid + nr, cc[0]) or Geometry2D.is_point_in_polygon(mid - nr, cc[0])):
					ok = false
					break
		if run.is_empty() and ok:
			run.append(a)
		if ok:
			run.append(poly[(i + 1) % n])
		elif run.size() >= 2:
			if out:
				m.ribbon(run, 0.0, AREA_FRINGE, y, Color(1, 1, 1))
			else:
				m.ribbon(run, -AREA_FRINGE, 0.0, y, Color(0, 0, 0))
			run = PackedVector2Array()
		else:
			run = PackedVector2Array()
	if run.size() >= 2:
		if out:
			m.ribbon(run, 0.0, AREA_FRINGE, y, Color(1, 1, 1))
		else:
			m.ribbon(run, -AREA_FRINGE, 0.0, y, Color(0, 0, 0))


## Kanallar (Anhor, Bo'zsuv, Salor), ariqlar va temir yo'llar: butun shahar bo'yicha, bir marta.
## Parkovka poligonlari (OSM amenity=parking) va ularning bbox lari: joy chiziqlari faqat shular ichida chiziladi.
func _parking_lots() -> Array:
	var out := []
	var keep := play_rect.grow(300.0)
	for a in doc["areas"]:
		if a["k"] != "parking":
			continue
		var poly := P(a["pts"])
		if poly.size() >= 3 and (not shx_only or keep.intersects(_bbox(poly))):
			out.append([_bbox(poly).grow(1.0), poly])
	_stall_grid.clear()
	for l in doc["lines"]:
		if l["k"] == "priv":     # yo'lak o'qlari: boshqa yo'lak ustiga joy chizig'i tushmasin
			var ln := P(l["pts"])
			for i in ln.size() - 1:
				_stall_add(ln[i], ln[i + 1])
	return out


static func _in_lots(q: Vector2, lots: Array) -> bool:
	for lt in lots:
		if lt[0].has_point(q) and Geometry2D.is_point_in_polygon(q, lt[1]):
			return true
	return false


## Parkovka yo'lagi (priv lot chizig'i) ikki yonida 2.5 m qadamda 5 m uzun oq joy chiziqlari (yo'lakka tik), haqiqiy
## Toshkent savdo markazi parkovkalaridagi kabi. Har lot va har chiziq o'z eskirishi bilan: biri yangi, biri o'chgan,
## ba'zisi umuman yo'q (bir xil emas). Chiziq uchi parkovka poligonidan chiqsa yoki yo'lak uchiga 4 m yaqin bo'lsa
## chizilmaydi (kesishgan yo'lak ustiga tushmasin).
func _stall_lines(m: _Mesh, line: PackedVector2Array, w: float, lots: Array) -> void:
	if lots.is_empty():
		return
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector2i(roundi(line[0].x), roundi(line[0].y)))
	var lot_fade := r.randf_range(0.45, 1.0)
	var step := r.randf_range(2.45, 2.7)
	var depth := r.randf_range(4.6, 5.2)
	var total := 0.0
	for i in line.size() - 1:
		total += line[i].distance_to(line[i + 1])
	var s := 4.0
	var seg := 0
	var acc := 0.0
	var y := Y_AREA + 0.036
	var runs := [[], []]
	while s < total - 4.0:
		while seg < line.size() - 2 and acc + line[seg].distance_to(line[seg + 1]) < s:
			acc += line[seg].distance_to(line[seg + 1])
			seg += 1
		var a := line[seg]
		var b := line[seg + 1]
		var d := (b - a).normalized()
		var c := a + d * (s - acc)
		var nrm := Vector2(-d.y, d.x)
		for si in 2:
			var side := -1.0 if si == 0 else 1.0
			var p0: Vector2 = c + nrm * side * (w / 2.0 + 0.1)
			var p1: Vector2 = c + nrm * side * (w / 2.0 + depth * r.randf_range(0.9, 1.0))
			if not (_in_lots(p0, lots) and _in_lots(p1, lots)) or _stall_hits(p0, p1):
				_stall_flush(m, runs[si], y)
				runs[si] = []
				continue
			if r.randf() < 0.08:
				continue     # o'chib ketgan chiziq (qator uzilmaydi)
			var t := d * r.randf_range(0.05, 0.065)
			if (p1 - p0).cross(t) < 0.0:
				t = -t     # bir xil aylanish: teskari uchburchak GL da qora chiqadi
			runs[si].append([p0, p1, t, Color(lot_fade * r.randf_range(0.7, 1.0), 0, 0)])
		s += step
	_stall_flush(m, runs[0], y)
	_stall_flush(m, runs[1], y)


## Qatorda 3 tadan kam chiziq bo'lsa (yo'lak burilishi, burchak) chizilmaydi: yolg'iz qiyshiq chiziqlar qolmasin.
func _stall_flush(m: _Mesh, run: Array, y: float) -> void:
	if run.size() < 3:
		return
	var ok := []
	for st in run:     # bitta qator ichida ham (U-burilishli yo'lak) chiziqlar kesishmasin
		if not _stall_hits(st[0], st[1]):
			_stall_add(st[0], st[1])
			ok.append(st)
	for st in ok:
		for q in [st[0] - st[2], st[1] + st[2], st[0] + st[2], st[0] - st[2], st[1] - st[2], st[1] + st[2]]:
			m._push(Vector3(q.x, y, q.y), Vector3.UP, q, st[3])


## Chizilgan joy chiziqlari va yo'lak o'qlari (8 m katak): burilishda va kesishmada chiziqlar ustma-ust tushmasin.
var _stall_grid := {}
func _stall_add(a: Vector2, b: Vector2) -> void:
	var n := maxi(1, ceili(a.distance_to(b) / 4.0))
	var seen := {}
	for i in n + 1:
		var q := a.lerp(b, float(i) / n)
		var k := Vector2i(floori(q.x / 8.0), floori(q.y / 8.0))
		if not seen.has(k):
			seen[k] = true
			if not _stall_grid.has(k):
				_stall_grid[k] = []
			_stall_grid[k].append([a, b])


func _stall_hits(a: Vector2, b: Vector2) -> bool:
	var k0 := Vector2i(floori(minf(a.x, b.x) / 8.0) - 1, floori(minf(a.y, b.y) / 8.0) - 1)
	var k1 := Vector2i(floori(maxf(a.x, b.x) / 8.0) + 1, floori(maxf(a.y, b.y) / 8.0) + 1)
	for x in range(k0.x, k1.x + 1):
		for z in range(k0.y, k1.y + 1):
			for sg in _stall_grid.get(Vector2i(x, z), []):
				if Geometry2D.segment_intersects_segment(a, b, sg[0], sg[1]) != null:
					return true
				if Geometry2D.get_closest_point_to_segment(b, sg[0], sg[1]).distance_to(b) < 0.8:
					return true     # chiziq uchi boshqa chiziqqa tegib turibdi
	return false


## Parkovka kirishlarida "P" belgisi: ko'cha grafidagi yo'l (kirish) parkovka poligoni chetini kesib o'tgan joyda,
## kiruvchi haydovchining o'ng tomonida, unga qaragan. Bitta lotga ko'pi bilan 2 ta.
func _lot_signs(lots: Array) -> void:
	var xf := []
	for lt in lots:
		var poly: PackedVector2Array = lt[1]
		var box: Rect2 = lt[0]
		var n := 0
		for e in graph.edges_near(box.get_center(), box.size.length() / 2.0 + 10.0):
			if graph.e_rank[e] > 0:
				continue     # faqat kirish yo'li (xizmat yo'li); parkovka burchagini kesgan katta ko'cha emas
			var line: PackedVector2Array = graph.e_pts[e]
			for i in line.size() - 1:
				if n >= 2:
					break
				for j in poly.size():
					var hit: Variant = Geometry2D.segment_intersects_segment(line[i], line[i + 1], poly[j], poly[(j + 1) % poly.size()])
					if hit == null:
						continue
					var d := (line[i + 1] - line[i]).normalized()
					if not _in_lots(hit + d * 2.0, lots):
						d = -d     # kirish yo'nalishi: parkovka ichiga
					var c: Vector2 = hit - d * 1.5 + Vector2(-d.y, d.x) * (graph.carriage_width(e) / 2.0 + 0.6)
					if _tree_on_road(c, false, e):
						continue
					var fz := -d
					xf.append(Transform3D(Basis(Vector3(fz.y, 0, -fz.x), Vector3.UP, Vector3(fz.x, 0, fz.y)), Vector3(c.x, Y_AREA + 0.03, c.y)))     # _mm yer balandligini o'zi qo'shadi
					n += 1
					break
	if xf.is_empty():
		return
	var root := Node3D.new()
	root.name = "LotSigns"
	# visibility_range yo'q: butun xarita bitta MultiMesh, masofa AABB markazidan o'lchanadi (aks holda hech ko'rinmaydi)
	for sf in StreetKit.road_sign("parking"):
		_mm(root, xf, sf[0], sf[1], true)
	add_child(root)


## Parkovka chetidagi past qora temir panjara (0.8-0.95 m) faqat ko'chaga qaragan qirralarda (trotuar yonida),
## Riviera oldidagi kabi. Kirish joylarida (parkovka yo'lagi yoki ko'cha qirrani kesib o'tsa) bo'sh qoladi.
## shortcut: to'qnashuv yuzasi yo'q (piyoda o'tib ketadi), map-only rejimdan chiqqanda qo'shish kerak.
func _lot_rails(lots: Array) -> _Mesh:
	var m := _Mesh.new()
	for lt in lots:
		var poly: PackedVector2Array = lt[1]
		var r := RandomNumberGenerator.new()
		r.seed = hash(Vector2i(roundi(poly[0].x), roundi(poly[0].y)))
		var hh := r.randf_range(0.8, 0.95)
		for i in poly.size():
			var a := poly[i]
			var b := poly[(i + 1) % poly.size()]
			var n := maxi(1, ceili(a.distance_to(b) / 2.5))
			for k in n:
				var p0 := a.lerp(b, float(k) / n)
				var p1 := a.lerp(b, float(k + 1) / n)
				var nr: Dictionary = graph.nearest_road((p0 + p1) / 2.0, 20.0)
				if nr.is_empty():
					continue
				var e: int = nr["edge"]
				var gap: float = sqrt(nr["d2"]) - graph.carriage_width(e) / 2.0 - graph.e_sw[e]
				if gap > 14.0 or gap < 0.3 or _stall_hits(p0, p1):
					continue     # ko'chadan uzoq, ko'cha kesib o'tadi (kirish) yoki parkovka yo'lagi kirishi
				m.fence_panel(p0, p1, Y_AREA + 0.03, Y_AREA + 0.03 + hh)
	return m


var _stall_m: ShaderMaterial
func _stall_mat() -> ShaderMaterial:
	if _stall_m:
		return _stall_m
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
float vh(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(vh(i), vh(i + vec2(1, 0)), f.x), mix(vh(i + vec2(0, 1)), vh(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	// UV = dunyo XZ metr; COLOR.r = chiziq yangiligi (0 o'chgan .. 1 yangi)
	float wear = vn(UV * 3.1) * 0.6 + vn(UV * 11.0) * 0.4;
	// o'chgan joylar teshik (discard), qolgan bo'yoq eski chiziqda kulrangroq: qora chiziq bo'lib ko'rinmasin
	if (wear + 0.35 * COLOR.r < 0.42) { discard; }
	vec3 paint = vec3(0.8, 0.79, 0.74) * (0.85 + 0.15 * vn(UV * 23.0));
	ALBEDO = mix(vec3(0.52, 0.52, 0.5), paint, 0.35 + 0.65 * COLOR.r);
	ROUGHNESS = 0.85;
}
"""
	_stall_m = ShaderMaterial.new()
	_stall_m.shader = sh
	return _stall_m


func _water_global() -> void:
	var water := _Mesh.new()
	var bank := _Mesh.new()
	var grav := _Mesh.new()
	var rails := _Mesh.new()
	var priv := _Mesh.new()
	var cwater := _Mesh.new()
	var cbank := _Mesh.new()
	var ccope := _Mesh.new()
	var cfaces := PackedVector3Array()
	var damp := _Mesh.new()
	var stalls := _Mesh.new()
	var lots := _parking_lots()
	var reeds := []
	var RD := preload("res://scripts/osm_reeds.gd")
	_canal_corridors()
	# kanal uchlari: boshqa kanal bo'lagi davom etmaydigan uch = quvur (culvert) og'zi yoki shalola: u yerda ko'pik
	var ends := {}
	for l in doc["lines"]:
		if l["k"] == "water" and _is_canal(l):
			var ln := P(l["pts"])
			if ln.size() >= 2:
				for q in [ln[0], ln[ln.size() - 1]]:
					var key := Vector2i(roundi(q.x / 3.0), roundi(q.y / 3.0))
					ends[key] = ends.get(key, 0) + 1
	for l in doc["lines"]:
		var line := P(l["pts"])
		if line.size() < 2:
			continue
		var k: String = l["k"]
		var w := float(l["w"])
		if k == "water" and _is_canal(l):
			if l.has("_merged"):
				continue
			line = l.get("_chain", line)
			var ka := Vector2i(roundi(line[0].x / 3.0), roundi(line[0].y / 3.0))
			var kb := Vector2i(roundi(line[line.size() - 1].x / 3.0), roundi(line[line.size() - 1].y / 3.0))
			_canal_trench(line, w, cwater, cbank, ccope, cfaces, ends.get(ka, 0) == 1, ends.get(kb, 0) == 1)
			if shx_only:
				# qamish suv chizig'ida: qiya qirg'oq suv sathini kesib o'tgan joy (_canal_trench geometriyasi)
				var hf := w * 0.5
				var yw := _canal_water_y(w)
				var ws := maxf(hf - (0.0 - yw) * 0.6, hf * 0.45)
				var wl := ws + 0.3 + 0.25 / (0.14 - yw + 0.25) * (hf - ws - 0.3)
				reeds.append_array(RD.spots(line, wl, yw - 0.05, reeds.size(), func(q: Vector2) -> bool: return _tree_on_road(q, true)))
			# kanal bo'yida 5 m gacha nam, qoramtir tuproq (suv sizib chiqadi)
			for run: PackedVector2Array in _off_road_runs(line, w / 2.0 + 1.0):
				damp.ribbon(run, w / 2.0 + 0.45, w / 2.0 + 0.45 + 5.0, Y_AREA + 0.025, Color(1, 1, 1))
			for run: PackedVector2Array in _off_road_runs(line, -w / 2.0 - 1.0):
				damp.ribbon(run, -w / 2.0 - 0.45 - 5.0, -w / 2.0 - 0.45, Y_AREA + 0.025, Color(0, 0, 0))
		elif k == "water":
			var bw := 1.2 if w > 3.0 else 0.35
			water.ribbon(line, -w / 2.0, w / 2.0, Y_WATER - 0.6 if w > 3.0 else Y_WATER, Color(w / 64.0, 0, 0))
			bank.ribbon(line, -w / 2.0 - bw, -w / 2.0, 0.12)
			bank.ribbon(line, w / 2.0, w / 2.0 + bw, 0.12)
			if w > 3.0:
				bank.wall(line, -w / 2.0, Y_WATER - 0.6, 0.12, false)
				bank.wall(line, w / 2.0, Y_WATER - 0.6, 0.12, true)
		elif k == "priv":     # yopiq hovli yo'li (OSM access=private): faqat asfalt, grafda yo'q
			priv.ribbon(line, -w / 2.0, w / 2.0, Y_AREA + 0.03)
			_stall_lines(stalls, line, w, lots)
		elif k in ["tram", "rail", "light_rail"]:
			grav.ribbon(line, -1.7, 1.7, 0.06)
			rails.ribbon(line, -0.8, -0.7, 0.16)
			rails.ribbon(line, 0.7, 0.8, 0.16)
	# kichik ariq/zovurlar ham kanal kabi loyqa suv va eskirgan beton (ko'k oyna suv, oppoq lab emas)
	_canal_mats()
	_add_mesh(self, water.commit(), canal_water_mat, false)
	_add_mesh(self, bank.commit(), canal_cope_mat, false)
	_add_mesh(self, grav.commit(), gravel_mat, false)
	_add_mesh(self, rails.commit(), rail_mat, false)
	_add_mesh(self, priv.commit(), area_mats["parking"], false)
	if not stalls.v.is_empty():
		_add_mesh(self, stalls.commit(), _stall_mat(), false)
	if layers >= 7:     # yo'l belgilari 7-qatlam (ko'cha jihozlari)
		_lot_signs(lots)
	var lrail := _lot_rails(lots)
	if not lrail.v.is_empty():
		_add_mesh(self, lrail.commit(), fence_mat, false)
	_add_mesh(self, cwater.commit(), canal_water_mat, false)
	_add_mesh(self, cbank.commit(), canal_bank_mat, false)
	_add_mesh(self, ccope.commit(), canal_cope_mat, false)
	var dm := _apron_mat()
	dm.set_shader_parameter("w", 5.0)
	dm.set_shader_parameter("rs", 3.6)
	# nam tuproq + suv bo'yidagi qalinroq, to'qroq o't
	dm.set_shader_parameter("c0", Color(0.2, 0.22, 0.13))
	dm.set_shader_parameter("c1", Color(0.27, 0.29, 0.17))
	dm.set_shader_parameter("amax", 0.72)
	_add_mesh(self, damp.commit(), dm, false)
	RD.build(self, reeds)
	if not cfaces.is_empty():
		var cs := CollisionShape3D.new()
		var sh := ConcavePolygonShape3D.new()
		sh.backface_collision = true
		_lift_faces(cfaces)
		sh.set_faces(cfaces)
		cs.shape = sh
		static_body.add_child(cs)
	stats["canals"] = _canal_corr.size()


# ---------- Qatlam 1: kanallar (Kaykovus, Anhor, Kechkuruk, Bo'zsuv) ----------
# Ilgari kanal suvi yer tekisligi ostida qolib, umuman ko'rinmasdi. Endi Shayxontohurda yer va maydonlardan
# kanal yo'lagi kesib olinadi, ichida qiya beton qirg'oqli o'zan, pastda oqayotgan loyqa suv.

var _canal_corr: Array = []      # [ko'pburchak, Rect2]
var _canal_done := false
var canal_water_mat: ShaderMaterial
var canal_bank_mat: ShaderMaterial


## Bir kanalning ketma-ket OSM bo'laklarini (bir xil en, uchida faqat ikkalasi tutashgan) bitta chiziqqa
## ulaydi: alohida chizilganda burchakli tutashuvda tekis uchlar orasida pona qolardi (yer va suvda tirqish,
## Sag'bon ko'prigi yonida). Birinchi bo'lakda l["_chain"], qolganlarida l["_merged"].
func _chain_canals() -> void:
	var ls: Array = []
	var at := {}   # uch kaliti -> [[line indeksi, 0 bosh / 1 oxir], ...]
	for l in doc["lines"]:
		if l["k"] != "water" or float(l["w"]) <= 3.0:
			continue
		var ln := P(l["pts"])
		if ln.size() < 2:
			continue
		var i := ls.size()
		ls.append([l, ln])
		for s in 2:
			var q: Vector2 = ln[0] if s == 0 else ln[ln.size() - 1]
			var key := Vector2i((q * 2.0).round())
			if not at.has(key):
				at[key] = []
			at[key].append([i, s])
	# i chizig'ining s uchidagi yagona qo'shnisi (bir xil en), yo'q bo'lsa []
	var nb := func(i: int, s: int) -> Array:
		var ln: PackedVector2Array = ls[i][1]
		var q: Vector2 = ln[0] if s == 0 else ln[ln.size() - 1]
		var lst: Array = at[Vector2i((q * 2.0).round())]
		if lst.size() != 2:
			return []
		var o: Array = lst[0] if lst[1][0] == i else lst[1]
		if o[0] == i or float(ls[o[0]][0]["w"]) != float(ls[i][0]["w"]):
			return []
		return o
	var used := {}
	for i in ls.size():
		if used.has(i):
			continue
		# zanjir boshini topish: bosh uchidan orqaga yuramiz
		var cur := i
		var cs := 0
		var seen := {i: true}
		while true:
			var o: Array = nb.call(cur, cs)
			if o.is_empty() or seen.has(o[0]):
				break
			cur = o[0]
			cs = 1 - int(o[1])
			seen[cur] = true
		# cur ning cs uchidan boshlab oldinga yig'amiz
		var chain := PackedVector2Array()
		var members: Array = []
		var s0 := cs
		while true:
			used[cur] = true
			members.append(cur)
			var ln: PackedVector2Array = ls[cur][1]
			if s0 == 1:
				ln = ln.duplicate()
				ln.reverse()
			if chain.is_empty():
				chain = ln
			else:
				chain.append_array(ln.slice(1))
			var o: Array = nb.call(cur, 1 - s0)
			if o.is_empty() or used.has(o[0]):
				break
			cur = o[0]
			s0 = int(o[1])
		if members.size() > 1:
			ls[members[0]][0]["_chain"] = chain
			for m in members.slice(1):
				ls[m][0]["_merged"] = true


func _is_canal(l: Dictionary) -> bool:
	return shx_only and l["k"] == "water" and float(l["w"]) > 3.0 and l.has("_canal")


## O'zan chuqurligi kengligiga qarab: 6 m li ariq-kanal ~1.3 m, 14 m li Anhor ~2.8 m.
func _canal_depth(w: float) -> float:
	return clampf(w * 0.2, 1.2, 2.8)


## Suv sathi: Anhor/Bo'zsuvda suv bordyurdan atigi 0.5-0.8 m pastda oqadi (chuqur o'zan suv ostida).
func _canal_water_y(w: float) -> float:
	return -clampf(_canal_depth(w) * 0.3, 0.5, 0.8)


func _canal_corridors() -> Array:
	if _canal_done:
		return _canal_corr
	_canal_done = true
	if not shx_only:
		return _canal_corr
	_chain_canals()
	var lim := SHX.grow(700.0)
	for l in doc["lines"]:
		if l["k"] != "water" or float(l["w"]) <= 3.0:
			continue
		var line: PackedVector2Array = l.get("_chain", P(l["pts"]))
		if line.size() < 2:
			continue
		var bb := Rect2(line[0], Vector2.ZERO)
		for q in line:
			bb = bb.expand(q)
		if not bb.intersects(lim):
			continue
		l["_canal"] = true
		if l.has("_merged"):
			continue   # zanjir boshi butun chiziqni kesadi
		var half := float(l["w"]) * 0.5 + 0.45     # tepasidagi beton bordyur ham kesiladi
		for poly in Geometry2D.offset_polyline(line, half, Geometry2D.JOIN_MITER, Geometry2D.END_BUTT):
			_canal_corr.append([poly, bb.grow(half + 1.0)])
	return _canal_corr


func _poly_rect(poly: PackedVector2Array) -> Rect2:
	var bb := Rect2(poly[0], Vector2.ZERO)
	for q in poly:
		bb = bb.expand(q)
	return bb


## Ko'pburchakdan kanal yo'laklarini kesib tashlaydi. Kesish teshik hosil qilsa (kanal butunlay ichida),
## o'sha kanal bu bo'lakdan kesilmaydi (bunday holat 64 m katakda deyarli bo'lmaydi).
func _cut_canals(poly: PackedVector2Array) -> Array:
	var res: Array = [poly]
	if _canal_corr.is_empty():
		return res
	var bb := _poly_rect(poly)
	for cc in _canal_corr:
		if not bb.intersects(cc[1]):
			continue
		var nxt: Array = []
		for piece: PackedVector2Array in res:
			var cl: Array = Geometry2D.clip_polygons(piece, cc[0])
			var cw_n := 0
			for q in cl:
				if Geometry2D.is_polygon_clockwise(q):
					cw_n += 1
			if cl.size() > 1 and cw_n > 0 and cw_n < cl.size():
				nxt.append(piece)      # teshik: kesmaymiz
			else:
				nxt.append_array(cl)
		res = nxt
	return res


## Shayxontohur atrofida yer 64 m li kataklardan, kanal yo'laklari kesilgan holda; tashqarisi 4 ta katta tekislik.
## Relyefda yer (16 m) va maydon (24 m) uchburchaklari egri yerni to'g'ri chiziq bilan kesadi: 24 m da ~0.14 m
## gacha ko'tarilib yo'lni (8 m nuqtali, +0.09) yopib qo'yardi. Shuning uchun yer va maydonlar shuncha pastroq.
const TERR_SAG := 0.15


func _ground_with_canals(c: Vector2, sz: Vector2, gm: Material) -> void:
	var R := SHX.grow(700.0)
	R.position = (R.position / 64.0).floor() * 64.0
	R.end = (R.end / 64.0).ceil() * 64.0
	var full := Rect2(c - sz * 0.5, sz)
	var outer := _Mesh.new()   # tuman tashqarisi: 128 m katakli, relyefga ergashadi (tekis tekislik zinapoya qilardi)
	for rr in [Rect2(full.position, Vector2(full.size.x, R.position.y - full.position.y)),
			Rect2(Vector2(full.position.x, R.end.y), Vector2(full.size.x, full.end.y - R.end.y)),
			Rect2(Vector2(full.position.x, R.position.y), Vector2(R.position.x - full.position.x, R.size.y)),
			Rect2(Vector2(R.end.x, R.position.y), Vector2(full.end.x - R.end.x, R.size.y))]:
		if rr.size.x > 0.0 and rr.size.y > 0.0:
			if Terrain.on:
				for sq: PackedVector2Array in _grid_pieces(_rect_poly(rr), 128.0):
					outer.tris(sq, Geometry2D.triangulate_polygon(sq), -TERR_SAG)
			else:
				plane(Vector3(rr.get_center().x, 0, rr.get_center().y), rr.size, gm)
	if not outer.v.is_empty():
		_add_mesh(self, outer.commit(), gm, false)
	var gmesh := _Mesh.new()
	var step := 16.0 if Terrain.on else 64.0
	var faces := PackedVector3Array()
	var x := R.position.x
	while x < R.end.x - 1.0:
		var z := R.position.y
		while z < R.end.y - 1.0:
			var sq := PackedVector2Array([Vector2(x, z), Vector2(x + step, z), Vector2(x + step, z + step), Vector2(x, z + step)])
			for piece: PackedVector2Array in _cut_canals(sq):
				var idx := Geometry2D.triangulate_polygon(piece)
				if not idx.is_empty():
					gmesh.tris(piece, idx, -TERR_SAG if Terrain.on else 0.0)
					if Terrain.on:
						for i in idx:
							faces.append(Vector3(piece[i].x, Terrain.at(piece[i]) - TERR_SAG, piece[i].y))
			z += step
		x += step
	_add_mesh(self, gmesh.commit(), gm, false)
	if not faces.is_empty():
		# relyefli yer to'qnashuvi (piyoda yurganda yerga tushadi; WorldBoundary -0.6 eng past joydan pastda)
		var gs := ConcavePolygonShape3D.new()
		gs.set_faces(faces)
		gs.backface_collision = true
		var gc := CollisionShape3D.new()
		gc.shape = gs
		static_body.add_child(gc)


## Kanal o'zani: tepada 45 sm beton bordyur, ichkariga qiya beton qirg'oq, pastda suv. Bordyur bo'ylab ko'rinmas
## to'siq (o'yinchi kanalga tushmaydi); yo'l yoki trotuar kesib o'tgan joyda (ko'prik) to'siq yo'q.
func _canal_trench(line: PackedVector2Array, w: float, water: _Mesh, bank: _Mesh, cope: _Mesh, faces: PackedVector3Array, foam_a := false, foam_b := false) -> void:
	var half := w * 0.5
	var yw := _canal_water_y(w)               # suv sathi
	var ws := maxf(half - (0.0 - yw) * 0.6, half * 0.45)
	# rang: r = suv eni / 64 (shader chetni biladi), g = quvur og'ziga yaqinlik (ko'pik, 0..1, 10 m da so'nadi)
	water.ribbon(line, -ws - 0.3, ws + 0.3, yw, Color((2.0 * ws + 0.6) / 64.0, 0, 0), 10.0 if foam_a else 0.0, 10.0 if foam_b else 0.0)
	# bordyur ko'prik ostida (yo'l + trotuar ustida) chizilmaydi: aks holda asfalt ustidan 14 sm to'siq o'tardi
	for run: PackedVector2Array in _off_road_runs(line, -half - 0.22):
		cope.ribbon(run, -half - 0.45, -half, 0.14)                 # bordyur tepasi
		cope.wall(run, -half - 0.45, 0.0, 0.14, true)              # bordyurning tashqi yon yuzi
	for run: PackedVector2Array in _off_road_runs(line, half + 0.22):
		cope.ribbon(run, half, half + 0.45, 0.14)
		cope.wall(run, half + 0.45, 0.0, 0.14, false)
	# qiya qirg'oq (suv ostiga kirib turadi); ikkalasida ham UV.x = 0 suv tomonda
	# qiyalik tepasi (0.14) yo'l sathidan baland: ko'prik ostida asfaltdan ingichka chiziq bo'lib chiqardi
	for run: PackedVector2Array in _off_road_runs(line, -half):
		bank.slope(run, -ws - 0.3, yw - 0.25, -half, 0.14)
	for run: PackedVector2Array in _off_road_runs(line, half):
		bank.slope(run, ws + 0.3, yw - 0.25, half, 0.14)
	for sd in [-1.0, 1.0]:
		var P2 := RoadGraph.offset_line(line, sd * (half + 0.2))
		for i in P2.size() - 1:
			var a := P2[i]
			var b := P2[i + 1]
			var n := maxi(1, ceili(a.distance_to(b) / 4.0))
			for k in n:
				var p0 := a.lerp(b, float(k) / n)
				var p1 := a.lerp(b, float(k + 1) / n)
				if _tree_on_road((p0 + p1) * 0.5, true):
					continue
				var A := Vector3(p0.x, 0.0, p0.y); var B := Vector3(p1.x, 0.0, p1.y)
				var up := Vector3(0, 1.3, 0)
				faces.append_array([A, B, B + up, A, B + up, A + up])


## Chiziqni 1 m qadam bilan bo'laklarga ajratadi: off yon masofadagi nuqta yo'l/trotuar ustida bo'lmagan qismlari.
func _off_road_runs(line: PackedVector2Array, off: float) -> Array:
	var runs: Array = []
	var cur := PackedVector2Array()
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var n := maxi(1, ceili(a.distance_to(b)))
		var nrm := (b - a).normalized().orthogonal()
		for k in n + 1:
			if k == 0 and i > 0:
				continue
			var q := a.lerp(b, float(k) / n)
			if _tree_on_road(q - nrm * off, true):
				if cur.size() >= 2:
					runs.append(cur)
				cur = PackedVector2Array()
			else:
				cur.append(q)
	if cur.size() >= 2:
		runs.append(cur)
	return runs


func _canal_mats() -> void:
	if canal_water_mat != null:
		return
	var ws := Shader.new()
	ws.code = """
shader_type spatial;
render_mode cull_disabled;
// Kanal suvi: loyqa yashil-jigarrang (Toshkent kanallari tog' suvi, loy aralash), oqim bo'ylab siljiydigan
// to'lqinlar, qirg'oq yonida ko'pik izlari. UV.x = chap chetdan metr, UV.y = oqim bo'ylab metr.
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying float width;
varying float churn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; width = COLOR.r * 64.0; churn = COLOR.g; }
// oqim bo'ylab siljigan shovqin; o'rtada tez, qirg'oqda sekin. Tezlik eniga qarab farq qilgani uchun naqsh vaqt
// o'tishi bilan cho'zilib ketmasin deb ikki fazali (flow map) usul: har 3 s da qayta boshlanadi, aralashtiriladi.
float flow_n(sampler2D tx, vec2 uv, vec2 sc, float sp, float t) {
	float ph0 = fract(t / 3.0);
	float ph1 = fract(t / 3.0 + 0.5);
	float a = texture(tx, vec2(uv.x * sc.x, uv.y * sc.y - sp * ph0 * 3.0 * sc.y) + vec2(0.0, 0.37 * floor(t / 3.0))).r;
	float b = texture(tx, vec2(uv.x * sc.x + 0.5, uv.y * sc.y - sp * ph1 * 3.0 * sc.y) + vec2(0.0, 0.37 * floor(t / 3.0 + 0.5))).r;
	float wgt = abs(ph0 - 0.5) * 2.0;
	return mix(a, b, wgt);
}
void fragment() {
	float t = TIME;
	float edge = min(UV.x, max(width - UV.x, 0.0));
	// tezlik m/s: o'rtada ~1.1, qirg'oqqa yaqin 0.3 (ishqalanish)
	float sp = 0.3 + 0.8 * smoothstep(0.0, max(width * 0.45, 0.5), edge);
	float n1 = flow_n(noise, UV, vec2(0.21, 0.07), sp, t);
	float n2 = flow_n(noise, UV, vec2(0.47, 0.16), sp * 1.1, t + 1.3);
	// oqim bo'ylab cho'zilgan izlar (girdob chiziqlari)
	float st = flow_n(noise, UV, vec2(0.9, 0.035), sp, t + 0.7);
	float big = texture(noise, wp.xz * 0.004).r;
	// Anhor/Bo'zsuv suvi loyqa (tog' loyqasi): qora emas, sutli jigarrang-zangori-yashil, shaffof emas
	vec3 deep = mix(vec3(0.15, 0.21, 0.16), vec3(0.19, 0.24, 0.17), big);
	vec3 shal = vec3(0.25, 0.26, 0.19);
	vec3 col = mix(shal, deep, smoothstep(0.0, 2.2, edge));
	col *= 0.95 + 0.1 * smoothstep(0.55, 0.75, st);
	// tor ariqda (1-3 m) to'lqin past, ko'pik yo'q: aks holda butun suv oq yaltiroq dog'lar bo'lardi
	float nw = smoothstep(1.0, 6.0, width);
	float foam = (1.0 - smoothstep(0.1, 0.9, edge)) * smoothstep(0.5, 0.75, n2) * nw;
	// quvur og'zi / shalola yonida ko'pik va qaynagan suv
	float ch = churn * churn;
	float cf = flow_n(noise, UV, vec2(0.9, 0.5), 1.6, t * 1.4);
	foam = max(foam, ch * smoothstep(0.35 - 0.3 * ch, 0.62, cf));
	col = mix(col, vec3(0.6, 0.58, 0.52), foam * 0.65);
	col *= 0.96 + 0.08 * n1;
	ALBEDO = col;
	// loyqa suv osmonni kam aks ettiradi: past burchakdan ko'kimtir-oqish ko'rinardi
	float amp = (1.0 + 2.5 * ch) * mix(0.3, 1.0, nw);
	vec3 nm = normalize(vec3(((n1 - 0.5) * 0.16 + (n2 - 0.5) * 0.12 + (st - 0.5) * 0.08) * amp, 1.0, (n2 - 0.5) * 0.16 * amp));
	NORMAL = normalize((VIEW_MATRIX * vec4(nm, 0.0)).xyz);
	// osmon aksi (Fresnel): tepadan ozgina, past burchakdan kuchli; loyqa suvda ko'k emas, kulrang-ko'kimtir.
	// Aks EMISSION da: yorug'likka bog'liq emas, tepadan ham "suv" bo'lib o'qiladi (to'lqin bo'ylab yaltiraydi)
	vec3 rv = reflect(-VIEW, NORMAL);
	float ry = (INV_VIEW_MATRIX * vec4(rv, 0.0)).y;
	float fr = 0.04 + 0.4 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	vec3 sky = mix(vec3(0.42, 0.44, 0.38), vec3(0.3, 0.33, 0.3), smoothstep(0.0, 0.7, ry));
	fr *= 1.0 - foam;
	ALBEDO = col * (1.0 - fr);
	EMISSION = sky * fr * 0.85;
	ROUGHNESS = 0.3 + 0.3 * (1.0 - nw) + 0.55 * foam;
	METALLIC = 0.0;
	// ko'k osmonning to'g'ri aksi suvni basseynga o'xshatardi: loyqa kanalda kuchsizroq
	SPECULAR = 0.18;
}
"""
	canal_water_mat = ShaderMaterial.new()
	canal_water_mat.shader = ws
	var nt := NoiseTexture2D.new()
	nt.seamless = true
	nt.width = 256
	nt.height = 256
	var fn := FastNoiseLite.new()
	fn.frequency = 0.03
	fn.fractal_octaves = 3
	nt.noise = fn
	canal_water_mat.set_shader_parameter("noise", nt)
	var bs := Shader.new()
	bs.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
// Kanal qirg'og'i: 3 m li beton plitalar, choklari qora, suv chizig'i yonida nam qoramtir bant va yashil suv o'ti,
// yuqorida quruq oqish beton, ba'zi plitalar yorilgan/dog'li. UV.x = qiyalik bo'ylab, UV.y = kanal bo'ylab metr.
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 cell = vec2(floor(UV.y / 3.0), floor(UV.x / 2.2));
	vec2 f = vec2(fract(UV.y / 3.0), fract(UV.x / 2.2));
	float hr = h21(cell + floor(wp.xz / 400.0));
	// plitalar bir xil oppoq emas: har biri o'z tusi, bo'laklari eskiroq/kirroq (100 m li shovqin)
	float age = texture(noise, wp.xz / 131.0 + vec2(0.23, 0.71)).r;
	vec3 con = mix(vec3(0.64, 0.62, 0.56), vec3(0.45, 0.43, 0.38), smoothstep(0.3, 0.7, age)) * (0.76 + 0.34 * hr);
	con *= mix(vec3(1.0), vec3(1.03, 1.0, 0.94), h21(cell * 1.7 + 3.1));
	// shovqin qiya yuzaning o'z koordinatasida (UV.y kanal bo'ylab, UV.x qiyalik bo'ylab, metr): dunyo xz da tik
	// qiyalikda naqsh pastga cho'zilib ketardi
	vec2 su = vec2(UV.y, UV.x);
	float n = texture(noise, su * 0.35).r;
	float n2 = texture(noise, su * 0.05 + 0.31).r;
	float n3 = texture(noise, su * 1.9 + 0.57).r;
	con *= (0.85 + 0.3 * n) * (0.94 + 0.12 * n3);
	float jw = 0.012;
	float joint = 1.0 - step(jw, f.x) * step(f.x, 1.0 - jw) * step(jw * 2.0, f.y) * step(f.y, 1.0 - jw * 2.0);
	con = mix(con, vec3(0.2, 0.19, 0.17), joint * 0.8);
	// suv chizig'idan balandlik (wp.y): pastda nam, o't; yuqorida quruq
	float wet = 1.0 - smoothstep(0.35, 1.1, UV.x + 0.25 * n2);
	float lvl = UV.x;
	con = mix(con, con * vec3(0.62, 0.63, 0.56), wet * 0.75);
	float alg = smoothstep(0.45, 0.7, n2 + 0.3 * n) * wet;
	con = mix(con, vec3(0.2, 0.26, 0.12), alg * 0.75);
	// suv chizig'i (UV.x ~0.26): loyqa cho'kindi bandi, ustki cheti notekis; uning ustida suv sathi tushganda qolgan iz
	float mtop = 0.48 + 0.2 * n2 + 0.08 * n3;
	float mud = 1.0 - smoothstep(mtop - 0.07, mtop, lvl);
	vec3 mc = mix(vec3(0.21, 0.18, 0.12), vec3(0.33, 0.28, 0.19), smoothstep(0.22, 0.45, lvl)) * (0.88 + 0.24 * n3);
	con = mix(con, mc, mud * 0.85);
	float tide = 1.0 - smoothstep(0.0, 0.035, abs(lvl - mtop - 0.16 - 0.06 * n));
	con = mix(con, con * vec3(0.78, 0.74, 0.66), tide * 0.6);
	// tepadan oqib tushgan zang/kir izlari
	// izlar ingichka (~0.4 m) va uzuq (1-2 m): butun balandlik bo'ylab bir xil chiziq bo'lib ko'rinmasin
	float streak = smoothstep(0.66, 0.82, texture(noise, vec2(UV.y * 1.3, UV.x * 0.12)).r)
		* smoothstep(0.45, 0.7, texture(noise, vec2(UV.y * 0.4 + 0.2, UV.x * 0.45)).r) * smoothstep(0.6, 1.4, lvl);
	con *= 1.0 - 0.18 * streak;
	ALBEDO = con;
	ROUGHNESS = mix(0.9, 0.55, wet);
}
"""
	canal_bank_mat = ShaderMaterial.new()
	canal_bank_mat.shader = bs
	canal_bank_mat.set_shader_parameter("noise", nt)
	var cs := Shader.new()
	cs.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
// Kanal bordyuri: 2 m li bloklar, har biri o'z tusida; kir dog'lar, uchgan qirralar, quyi chetida tuproq izi.
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 q = wp.xz + vec2(wp.y * 3.0);
	float blk = h21(floor(q / 2.0));
	float age = texture(noise, wp.xz / 131.0 + vec2(0.23, 0.71)).r;
	vec3 c = mix(vec3(0.56, 0.54, 0.49), vec3(0.4, 0.38, 0.34), smoothstep(0.3, 0.7, age));
	c *= (0.72 + 0.36 * blk) * mix(vec3(1.0), vec3(1.04, 1.0, 0.93), h21(floor(q / 2.0) + 7.3));
	float d1 = texture(noise, q / 9.0 + vec2(0.4, 0.1)).r;
	float d2 = texture(noise, q / 1.7 + vec2(0.8, 0.6)).r;
	c *= 1.0 - 0.42 * smoothstep(0.45, 0.8, d1 * 0.7 + d2 * 0.3);
	// uchgan joylar: mayda qoramtir dog'lar (shag'al ko'rinib qolgan)
	float chip = smoothstep(0.78, 0.84, texture(noise, q / 0.35 + vec2(0.13, 0.9)).r);
	c = mix(c, vec3(0.33, 0.31, 0.28), chip * 0.7);
	float sn = snow_amt((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y, wp.xz);
	ALBEDO = mix(c * (1.0 - 0.35 * wetness), snow_col(c, wp.xz), sn);
	ROUGHNESS = mix(mix(0.92, 0.5, wetness), 0.65, sn);
}
"""
	cs.code = SeasonGLSL.inject(cs.code)
	canal_cope_mat = ShaderMaterial.new()
	canal_cope_mat.shader = cs
	canal_cope_mat.set_shader_parameter("noise", nt)


func _add_mesh(parent: Node, am: ArrayMesh, mt: Material, shadows := true, vis_end := 0.0) -> MeshInstance3D:
	if am == null or am.get_surface_count() == 0:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = mt
	# yassi yer qatlamlari (yo'l, maydon, suv, plitka) soya tashlamaydi: ular bir-birining ustida
	# yotgani uchun soya xaritasida chiziqli "acne" bantlar berardi
	if not shadows or am.get_aabb().size.y < 0.6:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis_end > 0.0:
		mi.visibility_range_end = vis_end
		mi.visibility_range_end_margin = 40.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	parent.add_child(mi)
	return mi


# ============================================================ uzoq LOD (silueti)

## Uzoq LOD: 1 km li katta bo'laklarda baland binolar (h >= 9 m) va katta ko'chalar, soyasiz.
## Doim ko'rinadi; yaqin bo'lak yuklanganda uning batafsil binolari biroz kattaroq bo'lgani uchun
## silueti ichida qoladi (devorlar 0.4 m ichkariga, tom 0.4 m pastga), z-fighting bo'lmaydi.
const FAR_CELL := 1024.0
const FAR_NEAR := LOAD_R - 140.0   # siluet qutilari faqat yaqin bo'laklar tugaydigan joydan boshlab
## main.clear_area binoni keyin yashirsa: uzoq siluet qayta quriladi (aks holda yaqin bino o'rnida
## derazali "sharpa" quti qolardi, tomi ham deraza teksturali, qorsiz)
func refresh_far() -> void:
	for k in far_tiles:
		(far_tiles[k] as Node).queue_free()
	far_tiles.clear()
	_far_lod()


func _far_lod() -> void:
	var per := {}
	var blds: Array = doc["buildings"]
	for i in blds.size():
		var b: Array = blds[i]
		var h := float(b[2])
		if h < 9.0 or _hidden_b.has(i):
			continue
		var poly := P(b[0])
		var o: Array = b[6]
		var c := Vector2(float(o[0]), float(o[1]))
		if shx_only and not play_rect.grow(40.0).has_point(c):
			continue
		var k := "%d,%d" % [floori(c.x / FAR_CELL), floori(c.y / FAR_CELL)]
		if not per.has(k):
			per[k] = [_Mesh.new(), _Mesh.new()]
		var sh := PackedVector2Array()
		sh.resize(poly.size())
		for q in poly.size():
			var d := poly[q] - c
			sh[q] = c + d - d.normalized() * minf(0.4, d.length() * 0.2)
		var col := _tint(int(b[1]), int(b[5])) * Color(0.92, 0.92, 0.92) if layers >= 5 else (_flat_col(int(b[1]), int(b[5])) if layers == 4 else Color.WHITE)
		(per[k][0] as _Mesh).prism(sh, 0.0, h - 0.4, col, 12.0, 12.0)
	for e in graph.edge_count():
		if graph.e_rank[e] < 3 or graph.e_out(e):
			continue
		var line: PackedVector2Array = graph.e_pts[e]
		var mid: Vector2 = RoadGraph.sample(line, graph.e_len[e] * 0.5)[0]
		var k := "%d,%d" % [floori(mid.x / FAR_CELL), floori(mid.y / FAR_CELL)]
		if not per.has(k):
			per[k] = [_Mesh.new(), _Mesh.new()]
		var hw: float = graph.carriage_width(e) / 2.0
		(per[k][1] as _Mesh).ribbon(line, -hw, hw, Y_ROAD - 0.03, Color(0.3, 0.3, 0.31))
	for k in per:
		var holder := Node3D.new()
		holder.name = "far_" + k
		add_child(holder)
		_add_mesh(holder, per[k][0].commit(), far_mat if layers >= 5 else _stage_mat(), false, FAR_R)
		_add_mesh(holder, per[k][1].commit(), far_road_mat, false, FAR_R)
		far_tiles[k] = holder
	stats["far_tiles"] = far_tiles.size()


# ============================================================ bo'laklarni yuklash

func _process(delta: float) -> void:
	SpikeLog.begin("osm_city:p")
	_sl_process(delta)
	SpikeLog.end()

var _y_us := 0
func _yield() -> void:
	if _y_us > 0:
		var ms := float(Time.get_ticks_usec() - _y_us) / 1000.0
		if ms > 500.0 or OS.has_environment("TS_MEMTRACE"):
			print("BOOT shahar bo'lagi %.0f ms mem=%.0fMB %s" % [ms, OS.get_static_memory_usage() / 1048576.0, str(get_stack()[1]["line"]) if OS.has_environment("TS_MEMTRACE") else ""])
	await get_tree().process_frame
	_y_us = Time.get_ticks_usec()

func _sl_process(delta: float) -> void:
	if building:
		return
	_t += delta
	_phase += delta
	_check_night_flash(delta)
	_update_signals()
	if beacon_mat:
		beacon_mat.emission_energy_multiplier = 4.0 if fmod(_t, 1.4) < 0.5 else 0.2
	if not focus_set:
		var cam := get_viewport().get_camera_3d()
		if cam:
			focus = cam.global_position
	_update_tiles(false)
	if parked:
		parked.update(focus)
	if birds:
		birds.update(focus, delta)


var parked: Node3D
var birds: Node3D
var buses: Node3D = null

func set_focus(p: Vector3) -> void:
	focus = p
	focus_set = true


func _update_tiles(all_now: bool) -> void:
	var f := Vector2(focus.x, focus.z)
	var r := int(ceil(LOAD_R / TILE)) + 1
	var cx := floori(f.x / TILE)
	var cz := floori(f.y / TILE)
	var want: Array = []
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var k := "%d,%d" % [cx + dx, cz + dz]
			var d := tile_center(k).distance_to(f)
			if shx_only and not play_rect.intersects(Rect2(float(cx + dx) * TILE, float(cz + dz) * TILE, TILE, TILE)):
				continue
			if d < LOAD_R and not tiles.has(k):
				want.append([d, k])
	want.sort_custom(func(a, b): return a[0] < b[0])
	for w in want:
		if not w[1] in _queue:
			_queue.append(w[1])
	# uzoqlashganlarini o'chirish
	for k in tiles.keys():
		if tile_center(k).distance_to(f) > UNLOAD_R:
			tiles[k].queue_free()
			tiles.erase(k)
	_collect_done()
	if all_now:
		while not _queue.is_empty():
			var k: String = _queue.pop_front()
			if tiles.has(k) or _pending.has(k):
				continue
			var node := Node3D.new()
			node.name = "tile_" + k
			_fill_tile(node, k)
			_merge_tile(node)
			add_child(node)
			tiles[k] = node
		return
	# headless (dummy render) xotirasi oqimlar uchun xavfsiz emas: RID buzilib jurnal 25 GB gacha to'ladi.
	# Testlarda plitkani asosiy oqimda, kadrga bittadan quramiz.
	if DisplayServer.get_name() == "headless":
		while not _queue.is_empty():
			var k: String = _queue.pop_front()
			if tiles.has(k) or _pending.has(k) or tile_center(k).distance_to(f) > LOAD_R + 60.0:
				continue
			var node := Node3D.new()
			node.name = "tile_" + k
			_fill_tile(node, k)
			_merge_tile(node)
			add_child(node)
			tiles[k] = node
			break
		return
	# fon oqimlarida qurish: ko'pi bilan 2 ta plitka bir vaqtda, sahnaga faqat asosiy oqimda qo'shiladi
	while not _queue.is_empty() and _pending.size() < MAX_PENDING:
		var k: String = _queue.pop_front()
		if tiles.has(k) or _pending.has(k) or tile_center(k).distance_to(f) > LOAD_R + 60.0:
			continue
		var node := Node3D.new()
		node.name = "tile_" + k
		_pending[k] = [WorkerThreadPool.add_task(_tile_job.bind(node, k), false, "osm_tile"), node]


## fon iplari soni yadrolar soniga qarab (master 15): yarmi asosiy oqim va render uchun bo'sh qoladi
var MAX_PENDING := clampi(OS.get_processor_count() / 2, 2, 4)
var _pending := {}            # k -> [task id, Node3D]
var _done: Array = []         # tayyor plitkalar kalitlari
var _done_mx := Mutex.new()


func _tile_job(node: Node3D, k: String) -> void:
	_fill_tile(node, k)
	_done_mx.lock()
	_done.append(k)
	_done_mx.unlock()


## Tayyor plitkalarni sahnaga qo'shish: bir kadrda bittadan (add_child arzon, lekin GPU yuklash bo'linadi).
func _collect_done() -> void:
	# oldingi kadrda qo'shilgan plitkaning to'qnashuv jismi shu kadrda (BVH qurish alohida kadrga)
	if not _col_queue.is_empty():
		var cn: Node3D = _col_queue.pop_front()
		if is_instance_valid(cn) and cn.has_meta("faces"):
			_attach_faces(cn)
		return
	_done_mx.lock()
	var ready: Array = []
	if not _done.is_empty():
		ready.append(_done.pop_front())   # bir kadrda faqat bitta plitka (54 ms spike edi)
	_done_mx.unlock()
	var f := Vector2(focus.x, focus.z)
	for k in ready:
		var pd: Array = _pending[k]
		WorkerThreadPool.wait_for_task_completion(pd[0])
		_pending.erase(k)
		var node: Node3D = pd[1]
		if tiles.has(k) or tile_center(k).distance_to(f) > UNLOAD_R:
			node.free()
			continue
		var t0 := Time.get_ticks_usec()
		_merge_tile(node, true)
		add_child(node)
		tiles[k] = node
		if node.has_meta("faces"):
			_col_queue.append(node)
		stats["main_tile_us_max"] = maxi(int(stats.get("main_tile_us_max", 0)), Time.get_ticks_usec() - t0)


## Plitkaning chiroq va daraxt nuqtalarini umumiy ro'yxatlarga qo'shish (faqat asosiy oqimda).
func _merge_tile(node: Node3D, defer_col := false) -> void:
	_lamp_pts.append_array(node.get_meta("lamps", []))
	_lamp_glow(node, node.get_meta("lamps", []))
	tree_points.append_array(node.get_meta("trees", []))
	for tp: Vector2 in node.get_meta("trees", []):
		var tk := Vector2i(floori(tp.x / 16.0), floori(tp.y / 16.0))
		if not _tree_grid.has(tk):
			_tree_grid[tk] = []
		(_tree_grid[tk] as Array).append(tp)
	for m in ["trees", "lamps"]:
		if node.has_meta(m):
			node.remove_meta(m)
	if not defer_col:
		_attach_faces(node)


var _col_queue: Array = []
var _tree_grid := {}     # 16 m katak -> daraxt tanalari (yuklangan plitkalar)

## p dan r ichida daraxt tanasi bormi (to'xtagan mashinalar daraxt ichida turmasin).
func tree_near(p: Vector2, r: float) -> bool:
	for cx in range(floori((p.x - r) / 16.0), floori((p.x + r) / 16.0) + 1):
		for cy in range(floori((p.y - r) / 16.0), floori((p.y + r) / 16.0) + 1):
			for tp: Vector2 in _tree_grid.get(Vector2i(cx, cy), []):
				if tp.distance_squared_to(p) < r * r:
					return true
	return false

## To'qnashuv uchburchaklari ham relyefga (har nuqta o'z joyidagi yer balandligiga) ko'tariladi.
static func _lift_faces(faces: PackedVector3Array) -> void:
	if not Terrain.on:
		return
	for i in faces.size():
		var q := faces[i]
		faces[i] = Vector3(q.x, q.y + Terrain.h(q.x, q.z), q.z)


## Relyef balandligi (o'yin koordinatasi x, z): boshqa tizimlar (kamera, o'yinchi, mashina) shu yerga qo'yadi.
func height_at(p: Vector2) -> float:
	return Terrain.at(p)


func _attach_faces(node: Node3D) -> void:
	var faces: PackedVector3Array = node.get_meta("faces", PackedVector3Array())
	if not faces.is_empty():
		_lift_faces(faces)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := ConcavePolygonShape3D.new()
		sh.backface_collision = true
		sh.set_faces(faces)
		cs.shape = sh
		body.add_child(cs)
		node.add_child(body)
	if node.has_meta("faces"):
		node.remove_meta("faces")


func _exit_tree() -> void:
	for k in _pending:
		WorkerThreadPool.wait_for_task_completion(_pending[k][0])
		(_pending[k][1] as Node).free()
	_pending.clear()


## Plitka tarkibini (sahnadan tashqarida) qurish: fon oqimida ham ishlaydi.
func _fill_tile(node: Node3D, k: String) -> void:
	var td: Dictionary = doc["tiles"].get(k, {})
	if td.is_empty():
		return
	if shx_only:
		td = _clip_tile(td)
	if layers >= 2:
		_tile_roads(node, k, td.get("e", []), td.get("j", []))
		_tile_crossings(node, k)
		_tile_old_lanes(node, k, td)
	if layers >= 3:
		_tile_buildings(node, td.get("b", []))
		_tile_walls(node, k, td.get("l", []))
		_tile_campus(node, k)
		_tile_yards(node, k, td)
	if layers >= 6:
		_tile_trees(node, k, td)
		_tile_ground_life(node, k, td)
	if layers >= 7:
		_tile_stops(node, k)
		_tile_signs(node, k, td)
		_tile_street_names(node, k, td)
		_tile_gas_pipes(node, k, td.get("l", []))
		_tile_street_items(node, k)
		_tile_furniture(node, k, td)
		_tile_power_lines(node, k, td)
	_tile_street_ariqs(node, k, td)


## Yo'llar: har qirra qatnov qismlari (o'rtada bo'lak bo'lsa ikkita), trotuarlar, bordyurlar,
var _ad_meshes: Array = []
## Ustunlarga yopishtirilgan qog'oz e'lonlar (5): "Ijaraga", "Ustalar", telefon raqamli yirtiladigan
## varaqlar. Koddan chizilgan 4 xil varaq; har ustunning ~40% ida 1-3 ta, piyoda tomonda 1.4-1.9 m da.
func _pole_ads(node: Node3D, k: String, poles: Array[Transform3D]) -> void:
	if _ad_meshes.is_empty():
		for v in 4:
			var img := Image.create(64, 96, false, Image.FORMAT_RGBA8)
			var rng := RandomNumberGenerator.new()
			rng.seed = 900 + v
			var paper: Color = [Color(0.95, 0.94, 0.9), Color(0.98, 0.93, 0.62), Color(0.86, 0.92, 0.98), Color(0.97, 0.86, 0.86)][v]
			img.fill(paper)
			# sarlavha (qalin), matn qatorlari, pastda yirtiladigan raqamli tasmalar
			img.fill_rect(Rect2i(6, 6, 52, 10), Color(0.08, 0.08, 0.1) if v != 3 else Color(0.7, 0.08, 0.08))
			for ln in 5:
				var w := rng.randi_range(30, 52)
				img.fill_rect(Rect2i(6, 22 + ln * 7, w, 3), Color(0.25, 0.25, 0.28))
			for t in 7:
				var x := 3 + t * 8
				img.fill_rect(Rect2i(x + 3, 64, 2, 26), Color(0.2, 0.2, 0.25))
				if rng.randf() < 0.35:
					img.fill_rect(Rect2i(x, 62, 8, 34), Color(0, 0, 0, 0))   # yirtib olingan
				else:
					img.fill_rect(Rect2i(x, 62, 1, 34), Color(0.7, 0.7, 0.68))
			# chetlari eskirgan, buklangan
			for q in 40:
				img.set_pixel(rng.randi_range(0, 63), rng.randi_range(0, 95), paper.darkened(rng.randf_range(0.1, 0.3)))
			img.generate_mipmaps()
			var mt := StandardMaterial3D.new()
			mt.albedo_texture = ImageTexture.create_from_image(img)
			mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			mt.alpha_scissor_threshold = 0.5
			mt.roughness = 0.9
			mt.cull_mode = BaseMaterial3D.CULL_DISABLED
			var qm := QuadMesh.new()
			qm.size = Vector2(0.2, 0.3)
			_ad_meshes.append([qm, mt])
	var r := RandomNumberGenerator.new()
	r.seed = hash(k) + 313
	var per: Array = [[], [], [], []]
	for px in poles:
		if r.randf() > 0.4:
			continue
		for i in r.randi_range(1, 3):
			var y := r.randf_range(1.4, 1.9) - 4.25
			var ang := r.randf_range(-0.9, 0.9)
			var off := Vector3(sin(ang) * 0.1, y, -cos(ang) * 0.1)
			var bs := px.basis * Basis(Vector3.UP, PI + ang) * Basis(Vector3.FORWARD, r.randf_range(-0.08, 0.08))
			per[r.randi() % 4].append(Transform3D(bs, px * off))
	for v in 4:
		_mm(node, per[v], _ad_meshes[v][0], _ad_meshes[v][1])
		if not per[v].is_empty():
			(node.get_child(node.get_child_count() - 1) as GeometryInstance3D).visibility_range_end = 70.0

var _cbw: ShaderMaterial
## Oq-qora navbatlashgan bordyur bo'yog'i: tepa yuzada UV.y (ko'cha bo'ylab metr), yon devorda UV.x.
## Bordyur (24): har ko'chada boshqacha (oqlangan / kulrang / eski qoramtir), 1 m bloklar choki bilan,
## blok sayin tus farqi, ba'zisi siniq (qirrasi uvalangan, qoramtir), ba'zisi qayta oqlangan; pastda kir.
func _curb_var_mat() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 wn;
varying vec3 wp;
void vertex() { wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h(float x) { return fract(sin(x * 91.7) * 43758.5); }
void fragment() {
	bool top = abs(wn.y) > 0.5;
	float u = top ? UV.y : dot(wp.xz, normalize(vec2(-wn.z, wn.x) + 1e-5));   // yon yuzada devor bo'ylab metr
	float blk = floor(u);
	// ko'cha bo'lagi (~70 m): 0 oqlangan, 1 kulrang beton, 2 eski qoramtir
	float st = _sn(wp.xz / 70.0 + 5.0);
	float hb = h(blk + floor(wp.x / 97.0) * 13.0 + floor(wp.z / 97.0) * 7.0);
	vec3 grey = texture(tex, wp.xz * 0.5 + wp.y).rgb * 0.86 * (0.88 + 0.2 * hb);
	vec3 lime = vec3(0.86, 0.86, 0.82) * (0.92 + 0.08 * hb);
	vec3 old = grey * vec3(0.72, 0.71, 0.68);
	vec3 c = st < 0.38 ? lime : (st < 0.68 ? grey : old);
	// oqlangan ko'chada ham ohak ba'zi bloklarda ko'chgan, kulrangda ba'zan bitta oqlangan blok
	if (st < 0.38 && hb > 0.8) c = mix(lime, grey, 0.7);
	if (st >= 0.38 && hb > 0.93) c = lime * 0.95;
	// siniq blok: qoramtir, chetida uvalangan dog'
	float broken = step(0.9, h(blk * 1.7 + 3.0 + floor(wp.x / 53.0)));
	c = mix(c, old * 0.7, broken * (0.6 + 0.4 * _sn(wp.xz * 6.0)));
	// choklar va yon yuzaning pastki qismida kir
	float j = 1.0 - smoothstep(0.0, 0.02, min(fract(u), 1.0 - fract(u)));
	c *= 1.0 - 0.5 * j;
	if (!top) c *= 0.85;   // yon yuza kirroq, soyada
	c *= mix(1.0, 0.65, wetness);
	c = mix(c, SNOW_COL, top ? snow_amt(1.0, wp.xz) : 0.0);
	ALBEDO = c;
	ROUGHNESS = mix(0.88, 0.45, wetness);
}
"""
	sh.code = SeasonGLSL.inject(sh.code)
	var mt := ShaderMaterial.new()
	mt.shader = sh
	mt.set_shader_parameter("tex", _curb_tex())
	return mt

func _curb_bw_mat() -> ShaderMaterial:
	if _cbw == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode cull_disabled;
varying vec3 wn;
varying vec3 wp;
void vertex() { wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h(float x) { return fract(sin(x * 91.7) * 43758.5); }
void fragment() {
	float u = abs(wn.y) > 0.5 ? UV.y : UV.x;
	float seg = floor(u / 1.0);
	float blk = step(0.5, fract(u / 2.0));
	vec3 white = vec3(0.86, 0.86, 0.83) * (0.9 + 0.1 * h(seg));
	vec3 black = vec3(0.08, 0.08, 0.085);
	// bo'yoq eskirgan: ba'zi joylarda kulrang beton ko'rinadi
	float worn = step(0.82, h(seg * 3.1 + floor(UV.x * 4.0)));
	vec3 c = mix(white, black, blk);
	// ko'cha bo'lagi sayin (~90 m): yangi bo'yalgan .. o'chib ketgan; bo'yoq dog'-dog' ko'chgan, siniq bloklar
	float fade = smoothstep(0.35, 0.85, _sn(wp.xz / 90.0 + 2.0));
	float chip = smoothstep(0.55, 0.75, _sn(wp.xz * 3.0 + seg)) * (0.4 + fade);
	vec3 conc = vec3(0.55, 0.54, 0.51) * (0.85 + 0.2 * h(seg * 5.3));
	c = mix(c, conc, clamp(max(worn * 0.7, max(fade * 0.55, chip)), 0.0, 1.0));
	c = mix(c, conc * 0.6, step(0.94, h(seg * 2.3 + 7.0)) * 0.8);
	c *= mix(1.0, 0.68, wetness);
	c = mix(c, SNOW_COL, abs(wn.y) > 0.5 ? snow_amt(1.0, wp.xz) : 0.0);
	ALBEDO = c;
	ROUGHNESS = mix(0.8, 0.45, wetness);
}
"""
		sh.code = SeasonGLSL.inject(sh.code)
		_cbw = ShaderMaterial.new()
		_cbw.shader = sh
	return _cbw

## chorrahalar, svetoforlar, chiroqlar.
func _tile_roads(node: Node3D, k: String, edges: Array, juncs: Array) -> void:
	var road := _Mesh.new()
	road.custom = true
	var walk := _Mesh.new()
	var walk_old := _Mesh.new()   # eski asfalt trotuar (Shayxontohur mahalla ko'chalari)
	var apron := _Mesh.new()      # trotuar tashqi chetidan yerga o'tish: chang, tuproq, notekis chet
	var bank := _Mesh.new()       # qishda bordyur bo'yida kurab qo'yilgan qor uyumi (yozda yo'l ostida yashirin)
	var walk_slab := _Mesh.new()  # eski beton plita trotuar (130)
	var curb := _Mesh.new()
	var curb_bw := _Mesh.new()     # katta ko'chalarda oq-qora bo'yalgan bordyur (4)
	var med := _Mesh.new()
	var jfill := _Mesh.new()     # ajratgich uchidagi oraliq asfalti (chorraha yamog'i shaderi)
	jfill.custom = true
	var poles: Array[Transform3D] = []
	var heads: Array[Transform3D] = []
	var lamps_out: Array[Vector3] = []
	var sig_x := {}               # material kaliti -> [Transform3D]
	var mfence := _Mesh.new()     # prospekt o'rtasidagi yashil-oq temir panjara (1)
	var ffaces := PackedVector3Array()
	for ei in edges:
		var e: int = ei
		var full: PackedVector2Array = graph.e_pts[e]
		var L: float = graph.e_len[e]
		var cut: Vector2 = graph.e_cut[e]
		var s0 := cut.x
		var s1 := L - cut.y
		if s1 - s0 < 1.0 or _hand_int.has(e):
			continue
		var f: int = graph.e_f[e]
		var bk: int = graph.e_bk[e]
		var lw: float = graph.e_lw[e]
		var md: float = graph.e_med[e]
		var sw: float = graph.e_sw[e]
		var rank: int = graph.e_rank[e]
		var cls := road_cls(e)
		var lined := (rank >= 2 or (f + bk) >= 3) and (cls == 0 or cls == 4 or cls == 5)
		var a_sig: bool = graph.node_signal[graph.e_a[e]] == 1
		var b_sig: bool = graph.node_signal[graph.e_b[e]] == 1
		var a_j := _junction_of_node.has(graph.e_a[e])
		var b_j := _junction_of_node.has(graph.e_b[e])
		var zebra := rank >= 2 and sw > 0.0 and not (a_j and b_j and s1 - s0 < 8.0)   # ko'p tugunli chorraha ichidagi ulagichda zebra yo'q
		var cw: float = graph.carriage_width(e)
		var npieces := maxi(1, ceili((s1 - s0) / PIECE))
		var plen := (s1 - s0) / npieces
		for pi in npieces:
			var p0 := s0 + pi * plen
			var p1 := p0 + plen
			var mid: Vector2 = RoadGraph.sample(full, (p0 + p1) * 0.5)[0]
			if tile_key(mid) != k:
				continue
			var line := _sub(full, p0, p1)
			var plen_real := p1 - p0
			var fa := 0.0
			var fb := 0.0
			if pi == 0 and a_j:
				fa = (1.0 if zebra and (_hand_zebra(graph.e_a[e]) or _zebra_ok(full, s0 + 1.5, e) and _zebra_real(full, s0 + 2.5, cls)) else 0.0) + (2.0 if a_sig else 0.0)
			if pi == npieces - 1 and b_j:
				fb = (1.0 if zebra and (_hand_zebra(graph.e_b[e]) or _zebra_ok(full, s1 - 1.5, e) and _zebra_real(full, s1 - 2.5, cls)) else 0.0) + (2.0 if b_sig else 0.0)
			# strelkalar chorrahadagi haqiqiy chiqishlarga qarab: +4 chapga yo'l bor, +8 o'ngga yo'l bor
			if fa >= 2.0:
				fa += 4.0 * _turn_flags(e, false)
			if fb >= 2.0:
				fb += 4.0 * _turn_flags(e, true)
			# boshqa kengroq ko'chaning qatnov qismi ustiga tushgan qisqa OSM bo'lagi (chorraha og'zidagi ulagich):
			# ikki lenta bir balandlikda z-fighting bilan chiziqlarni mayda bo'laklarga to'zitardi. Bunday bo'lak
			# chiziqsiz va 1 sm pastda chiziladi, ustidagi asosiy ko'cha ko'rinadi.
			# ustma-ust tushgan lentalarda kengrog'i ustida turadi (z-fighting chiziqlarni to'zitardi): 0..6 mm past
			var yr := Y_ROAD - 0.006 * (1.0 - clampf(cw / 18.0, 0.0, 1.0)) - 0.0004 * float(e % 3)
			var lined_p := lined
			var xc := -1.0   # shortcut: bo'lakda faqat bitta o'rtadagi zebra uchun chiziq to'xtaydi
			for dc in _cross_on_edge.get(e, PackedFloat32Array()):
				if dc >= p0 and dc <= p1:
					xc = dc - s0
			if _under_road(mid, e, cw):
				yr = Y_ROAD - 0.01
				lined_p = false
				fa = 0.0
				fb = 0.0
			if md > 0.0 and f > 0 and bk > 0:
				# chap qatnov qismi (b -> a), o'ng (a -> b)
				road.road_ribbon(line, -cw / 2.0, -md / 2.0, yr, bk, bk, lw, lined_p, s1 - s0, fa if fa < 2.0 else fa, fb, cls, xc, p0 - s0)
				road.road_ribbon(line, md / 2.0, cw / 2.0, yr, f, 0, lw, lined_p, s1 - s0, fa, fb, cls, xc, p0 - s0)
				if md >= 3.0:
					med.ribbon(line, -md / 2.0 + 0.25, md / 2.0 - 0.25, 0.26)
				curb.ribbon(line, -md / 2.0, -md / 2.0 + 0.25, 0.27)
				curb.ribbon(line, md / 2.0 - 0.25, md / 2.0, 0.27)
				var dl := _bank_line(line)
				bank.ribbon(dl, -md / 2.0 - BANK_W, -md / 2.0 - 0.32, Y_ROAD - 0.03, Color(1, 0, 0))
				bank.ribbon(dl, -md / 2.0 - 0.32, -md / 2.0, Y_ROAD - 0.03, Color(1, 1, 0))
				bank.ribbon(dl, md / 2.0, md / 2.0 + 0.32, Y_ROAD - 0.03, Color(0, 1, 0))
				bank.ribbon(dl, md / 2.0 + 0.32, md / 2.0 + BANK_W, Y_ROAD - 0.03, Color(0, 0, 0))
				if md < 3.0:
					curb.ribbon(line, -md / 2.0 + 0.25, md / 2.0 - 0.25, 0.27)
			else:
				road.road_ribbon(line, -cw / 2.0, cw / 2.0, yr, f + bk, bk, lw, lined_p, s1 - s0, fa, fb, cls, xc, p0 - s0)
				if cls == 5 and f >= 2 and bk >= 2 and md == 0.0:
					# o'rtadagi qo'sh chiziq ustida past panjara; chorraha oldidan 6 m ochiq qoladi
					var off := (float(bk) - float(f)) * lw * 0.5
					var q0 := 6.0 if pi == 0 else 0.0
					var q1 := plen_real - (6.0 if pi == npieces - 1 else 0.0)
					if q1 - q0 > 4.0:
						var fl := RoadGraph.offset_line(_sub(line, q0, q1), off)
						for i in fl.size() - 1:
							mfence.fence_panel(fl[i], fl[i + 1], Y_ROAD, Y_ROAD + 0.95)
							var A := Vector3(fl[i].x, 0.0, fl[i].y); var B := Vector3(fl[i + 1].x, 0.0, fl[i + 1].y)
							var U := Vector3(0, 1.1, 0)
							ffaces.append_array([A, B, B + U, A, B + U, A + U])
			var inner_med := false
			if sw > 0.0:
				# trotuar faqat boshqa ko'chaning qatnov qismiga tushmagan bo'laklarda (ikki qismli ko'chalar,
				# yaqin parallel yo'llar): ilgari to'g'ri yo'l ustida baland trotuar paydo bo'lardi
				# bir tomonlama prospekt (ikki OSM chizig'i): chap tomonda qarama-qarshi qatnov qismi yaqin bo'lsa
				# trotuar o'rniga bordyurli ajratgich, har chiziq tirqishning yarmini yopadi (135)
				inner_med = cls >= 4 and bk == 0 and f > 0 and _inner_median(line, cw, e, curb_bw, med, bank, jfill, cls)
				for side: float in ([1.0] if inner_med else [1.0, -1.0]):
					for run in _walk_runs(line, side * (cw / 2.0 + sw * 0.5), side * (cw / 2.0 + 0.1), side * (cw / 2.0 + sw), e):
						var sl := _sub(line, run.x, run.y)
						var cm: _Mesh = curb_bw if rank <= 2 else curb
						var wk: _Mesh = walk
						if cls != 0:
							# Shayxontohur: oq-qora bordyur faqat o'rta va katta ko'chada (15); mahallada eski asfalt trotuar
							cm = curb_bw if cls >= 4 else curb
							# singan plita trotuar (130) tepadan qum dog'li yirtiq chiziq bo'lib ko'rinardi: endi tekis eski asfalt
							if cls == 3 or (cls == 4 and (e % 3) != 2):
								wk = walk_old
						if cls == 5 and run.y - run.x >= 24.0:
							# prospektda trotuar chetida past yashil-oq panjara (1): chorraha va bekat oldida ochiq;
							# qisqa trotuar bo'lagida (burchak qoldig'i) panjara yolg'iz bo'lak bo'lib qolardi
							var fl := RoadGraph.offset_line(sl, side * (cw / 2.0 + 0.4))
							var ja: Vector2 = graph.node_pos[graph.e_a[e]]
							var jb: Vector2 = graph.node_pos[graph.e_b[e]]
							for i in fl.size() - 1:
								var sa_: Vector2 = fl[i]
								var sb_: Vector2 = fl[i + 1]
								var mid_ := (sa_ + sb_) * 0.5
								if mid_.distance_to(ja) < cut.x + 9.0 or mid_.distance_to(jb) < cut.y + 9.0 or _near_stop(mid_, 22.0):
									continue
								mfence.fence_panel(sa_, sb_, Y_WALK, Y_WALK + 0.9)
								var A := Vector3(sa_.x, 0.0, sa_.y); var B := Vector3(sb_.x, 0.0, sb_.y)
								var U := Vector3(0, 1.2, 0)
								ffaces.append_array([A, B, B + U, A, B + U, A + U])
						if side > 0.0:
							apron.ribbon(sl, cw / 2.0 + sw, cw / 2.0 + sw + APRON_W, Y_AREA + 0.02, Color(1, 1, 1))
							wk.ribbon(sl, cw / 2.0 + 0.2, cw / 2.0 + sw, Y_WALK)
							cm.ribbon(sl, cw / 2.0, cw / 2.0 + 0.2, Y_WALK + 0.01)
							cm.wall(sl, cw / 2.0, Y_ROAD, Y_WALK + 0.01, true)
							bank.ribbon(_bank_line(sl), cw / 2.0 - BANK_W, cw / 2.0 - 0.32, Y_ROAD - 0.03, Color(1, 0, 0))
							bank.ribbon(_bank_line(sl), cw / 2.0 - 0.32, cw / 2.0, Y_ROAD - 0.03, Color(1, 1, 0))
						else:
							apron.ribbon(sl, -cw / 2.0 - sw - APRON_W, -cw / 2.0 - sw, Y_AREA + 0.02, Color(0, 0, 0))
							wk.ribbon(sl, -cw / 2.0 - sw, -cw / 2.0 - 0.2, Y_WALK)
							cm.ribbon(sl, -cw / 2.0 - 0.2, -cw / 2.0, Y_WALK + 0.01)
							cm.wall(sl, -cw / 2.0, Y_ROAD, Y_WALK + 0.01, false)
							bank.ribbon(_bank_line(sl), -cw / 2.0, -cw / 2.0 + 0.32, Y_ROAD - 0.03, Color(0, 1, 0))
							bank.ribbon(_bank_line(sl), -cw / 2.0 + 0.32, -cw / 2.0 + BANK_W, Y_ROAD - 0.03, Color(0, 0, 0))
			# berk ko'cha (138): yo'l yarim doira bo'lib tugaydi, bordyur va trotuar aylanib o'tadi
			for endi in 2:
				var nd: int = graph.e_a[e] if endi == 0 else graph.e_b[e]
				if (endi == 0 and pi != 0) or (endi == 1 and pi != npieces - 1) or graph.node_edges[nd].size() != 1 or md > 0.0 or f == 0 or bk == 0:
					continue      # bir tomonlama yo'l uchi odatda OSM uzilishi (ikkinchi qatnov qismi yonida): yumaloqlamaymiz
				var tip: Vector2 = full[full.size() - 1] if endi == 1 else full[0]
				var ow: Vector2 = (tip - (full[full.size() - 2] if endi == 1 else full[1])).normalized()
				var near_o: Dictionary = graph.nearest_road(tip + ow * (cw / 2.0 + sw + 0.5), cw / 2.0 + sw + 1.0)
				if not near_o.is_empty() and int(near_o["edge"]) != e:
					continue      # uchida boshqa yo'l bor: halqa uning ustiga tushmasin
				_dead_end_cap(line, endi == 1, cw, sw, cls, road, walk_old if cls == 3 else walk, curb_bw if cls >= 4 or (cls == 0 and rank <= 2) else curb)
			# ko'cha chiroqlari: katta ko'chalarda har 32 m
			if rank >= 2:
				var d := 14.0
				while d < plen_real - 6.0:
					var sp: Array = RoadGraph.sample(line, d)
					var q: Vector2 = sp[0]
					var dir: Vector2 = sp[1]
					var rt := Vector2(-dir.y, dir.x)
					var spots: Array = []
					if md >= 3.0:
						spots.append([q, rt])
					else:
						spots.append([q + rt * (cw / 2.0 + 0.6), -rt])
						# ajratgichli juft prospektda o'rtadagi chiroqni faqat bitta yo'nalish qo'yadi (ikki qo'lli)
						var dbl_med := inner_med and (dir.x > 0.0 if absf(dir.x) > 0.2 else dir.y > 0.0)
						if rank >= 3 and (not inner_med or dbl_med):
							spots.append([q - rt * (cw / 2.0 + 0.6), rt])
					for s in spots:
						var at: Vector2 = s[0]
						var face: Vector2 = s[1]
						if _tree_on_road(at, false, e):
							continue    # ikki qismli ko'chaning qo'shni qatnov qismiga tushdi
						var hb := Basis(Vector3.UP, atan2(face.x, face.y))
						poles.append(Transform3D(hb, Vector3(at.x, 4.25, at.y)))
						heads.append(Transform3D(hb, Vector3(at.x, 4.25, at.y)))
						if md >= 3.0 or (inner_med and face == rt):     # o'rta bo'lakdagi chiroq Toshkentdagidek ikki qo'lli: ikkala qatnov qismiga
							var hb2 := hb.rotated(Vector3.UP, PI)
							poles.append(Transform3D(hb2, Vector3(at.x, 4.25, at.y)))
							heads.append(Transform3D(hb2, Vector3(at.x, 4.25, at.y)))
							lamps_out.append(Vector3(at.x, Terrain.at(at), at.y))
						else:
							var hp := at + face * 1.45     # chiroq boshi qo'l uchida, yo'l ustida
							lamps_out.append(Vector3(hp.x, Terrain.at(hp), hp.y))
					d += 32.0
	# chorrahalar
	var jm := _Mesh.new()
	jm.custom = true
	var pave := _Mesh.new()
	for ji in juncs:
		var j: Dictionary = doc["junctions"][ji]
		var poly := _junction_poly(int(j["n"]), P(j["poly"]))
		if poly.is_empty() and _hand.has(int(j["n"])):
			if j["sig"]:
				_signals_for(j, poles, sig_x)   # qo'lda yig'ilgan chorrahaning boshqa a'zosi: asfalt yetakchida
			continue
		var idx := Geometry2D.triangulate_polygon(poly)
		if idx.is_empty():
			continue
		jm.tris(poly, idx, Y_ROAD - 0.007, _junction_cls(int(j["n"])))
		# ko'p tugunli chorraha: qisqa ulagich bilan qo'shni chorraha orasidagi tirqishlar (asfaltsiz och ponalar,
		# Samarqand darvoza) ikki chorraha qobig'i bilan pastdan yopiladi
		var jn := int(j["n"])
		for e in graph.node_edges[jn]:
			var on: int = graph.e_b[e] if graph.e_a[e] == jn else graph.e_a[e]
			if on <= jn or not _junction_of_node.has(on) or _hand.has(jn):
				continue
			if float(graph.e_len[e]) - graph.e_cut[e].x - graph.e_cut[e].y > 8.0:
				continue
			var oj: Dictionary = _junction_of_node[on]
			var hull := Geometry2D.convex_hull(poly + _junction_poly(on, P(oj["poly"])))
			var hi := Geometry2D.triangulate_polygon(hull)
			if not hi.is_empty():
				jm.tris(hull, hi, Y_ROAD - 0.009, _junction_cls(jn))
		var corner := _junction_corners(int(j["n"]))
		var pieces: Array = []   # [ko'pburchak, ajratgichmi]
		if corner.size() >= 3:
			# burchak plitkasi = qobiq minus barcha qatnov qismlari (yo'l ustida plitka qolmasin, z-fighting bo'lmasin)
			for cp in _corner_pave(corner, poly):
				pieces.append([cp, false])
		for g: PackedVector2Array in _junction_gaps(int(j["n"])):
			for cp in _corner_pave(g, poly):
				pieces.append([cp, true])
		if true:
			for pc: Array in pieces:
				var cp: PackedVector2Array = pc[0]
				var is_med: bool = pc[1]
				var ci := Geometry2D.triangulate_polygon(cp)
				if ci.is_empty():
					continue
				var segs: Array = []
				var per := 0.0
				var road_len := 0.0
				for i in cp.size():
					var a: Vector2 = cp[i]
					var b: Vector2 = cp[(i + 1) % cp.size()]
					if a.distance_to(b) < 0.05:
						continue
					per += a.distance_to(b)
					var mid := (a + b) * 0.5
					var nn := (b - a).normalized().orthogonal() * 0.3
					var road_side := false
					for q: Vector2 in [mid + nn, mid - nn]:
						if Geometry2D.is_point_in_polygon(q, poly) or _tree_on_road(q, false):
							road_side = true
					if road_side:
						segs.append(PackedVector2Array([a, b]))
						road_len += a.distance_to(b)
				# atrofi deyarli butunlay yo'l: bu burchak emas, ko'p tugunli chorraha o'rtasidagi tirqish (Samarqand
				# darvoza): u yer trotuar orolcha emas, asfalt
				if road_len > 0.8 * per and not is_med:
					jm.tris(cp, ci, Y_ROAD - 0.008, _junction_cls(int(j["n"])))
					continue
				# burchak trotuar balandligida, yo'l tomonida bordyur: ilgari yo'l sathida edi va trotuar
				# chorraha burchagida 13 sm pastga keskin tushib, bordyur to'satdan uzilardi
				if is_med:
					med.tris(cp, ci, Y_WALK)
				else:
					pave.tris(cp, ci, Y_WALK - 0.006)
				for seg: PackedVector2Array in segs:
					curb.wall(seg, 0.0, Y_ROAD - 0.01, Y_WALK, false)
					curb.wall(seg, 0.0, Y_ROAD - 0.01, Y_WALK, true)
		if j["sig"]:
			_signals_for(j, poles, sig_x)
	if apron_mat == null:
		apron_mat = _apron_mat()
	var parts := [[apron, apron_mat, true], [road, road_mat, true], [jm, road_mat, true], [jfill, road_mat, true], [walk, walk_var_mat, true], [walk_old, walk_old_mat, true], [walk_slab, walk_slab_mat, true], [pave, walk_var_mat, true], [curb, curb_mat, true], [curb_bw, _curb_bw_mat(), true], [med, median_mat, true], [bank, _snowbank_mat(), false]]
	for p in parts:
		var mi := _add_mesh(node, (p[0] as _Mesh).commit(), p[1], false)
		if mi:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if p[0] == bank:
				mi.visibility_range_end = 180.0   # faqat yaqinda (qor uyumi uzoqdan ko'rinmaydi, uchburchaklar tejaladi)
	node.set_meta("lamps", lamps_out)
	if not mfence.v.is_empty():
		var fmi := _add_mesh(node, mfence.commit(), _median_fence_mat(), false)
		if fmi:
			fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var fc: PackedVector3Array = node.get_meta("faces", PackedVector3Array())
		fc.append_array(ffaces)
		node.set_meta("faces", fc)
	_mm(node, poles, pole_mesh, pole_mat)
	_pole_ads(node, k, poles)
	_mm(node, heads, head_mesh, lamp_mat)
	for key in sig_x:
		if key == "head":
			_mm(node, sig_x[key], sig_head_mesh, sig_body_mat, true)
		elif key == "pole":
			_mm(node, sig_x[key], sig_pole_mesh, sig_body_mat, true)
		else:
			_mm(node, sig_x[key], sig_lens_mesh, sig_mats[key])


## Svetofor (Toshkentcha): har kiruvchi yo'nalishga o'z svetofori. O'ng bordyurda ustun va qora korpusli
## uch chiroqli bosh (soyabonlari bilan), keng ko'chada esa polosalar ustiga osilgan konsol svetofor.
## Chiroq yuzi faqat o'z yo'nalishiga qaraydi, orqasi qop-qora: qaysi chiroq sizniki ekani aniq bo'ladi.
func _signals_for(j: Dictionary, _poles: Array[Transform3D], sig_x: Dictionary) -> void:
	var node: int = int(j["n"])
	for e in graph.node_edges[node]:
		var incoming_lanes: int = graph.e_f[e] if graph.e_b[e] == node else graph.e_bk[e]
		if incoming_lanes == 0 or _hand_int.has(e):
			continue
		var line: PackedVector2Array = graph.e_pts[e]
		var at_b: bool = graph.e_b[e] == node
		var cutd: float = graph.e_cut[e].y if at_b else graph.e_cut[e].x
		var d: float = (graph.e_len[e] - cutd - 1.0) if at_b else (cutd + 1.0)
		var sp: Array = RoadGraph.sample(line, d)
		var q: Vector2 = sp[0]
		var dir: Vector2 = sp[1] if at_b else -sp[1]   # harakat yo'nalishi (tugun tomon)
		var rt := Vector2(-dir.y, dir.x)
		var cw: float = graph.carriage_width(e)
		var group := _sig_group(node, e)
		var face := -dir
		var b := Basis(Vector3.UP, atan2(face.x, face.y))
		var at := q + rt * (cw / 2.0 + 0.8)
		# chorraha og'zida ustun qo'shni ko'chaning qatnov qismiga tushsa, orqaga (tugundan uzoqqa) suramiz
		var back := 0
		while back < 6 and (_tree_on_road(at, false, e) or _in_junction(at)):
			back += 1
			d = (d - 2.0) if at_b else (d + 2.0)
			if d < 0.5 or d > graph.e_len[e] - 0.5:
				break
			sp = RoadGraph.sample(line, d)
			q = sp[0]
			at = q + rt * (cw / 2.0 + 0.8)
		if _tree_on_road(at, false, e) or _in_junction(at):
			continue     # 12 m orqada ham asfalt (qisqa ulagichlar orasi): ustunni asfalt o'rtasiga qo'ymaymiz
		# ustun (bordyur yonida) va pastki bosh
		var ph := 3.4
		_sig_pole(sig_x, at, 0.0, ph + 0.7)
		_sig_head(sig_x, b, Vector3(at.x, ph, at.y), face, group)
		# keng yo'l (2+ polosa): konsol ustidan osilgan bosh, kiruvchi polosalar o'rtasi ustida
		var in_w: float = float(incoming_lanes) * float(graph.e_lw[e])
		if incoming_lanes >= 2 or in_w > 6.5:
			var out_l: int = graph.e_bk[e] if graph.e_b[e] == node else graph.e_f[e]
			var lane_c := 0.0 if out_l == 0 else (float(graph.e_med[e]) * 0.5 + in_w * 0.5)   # bir tomonlama yo'lda polosalar o'rtada
			var reach := cw / 2.0 + 0.8 - lane_c
			var top := 6.6
			_sig_pole(sig_x, at, ph + 0.7, top + 0.15)
			var arm_c := at - rt * (reach * 0.5 + 0.3)
			if not sig_x.has("pole"):
				sig_x["pole"] = []
			# gorizontal konsol: ustun meshini yotqizamiz
			var lay := Basis(Vector3(-rt.y, 0, rt.x).normalized(), PI / 2.0)
			(sig_x["pole"] as Array).append(Transform3D(lay * Basis.from_scale(Vector3(0.7, reach + 0.6, 0.7)), Vector3(arm_c.x, top, arm_c.y)))
			var hang := at - rt * reach
			_sig_head(sig_x, b, Vector3(hang.x, top - 0.75, hang.y), face, group)


## Nuqta yaqin atrofdagi biror chorraha asfaltida turibdimi (ko'p tugunli chorrahada qo'shni tugunniki ham).
func _in_junction(p: Vector2) -> bool:
	var seen := {}
	for e in graph.edges_near(p, 30.0):
		for nd: int in [graph.e_a[e], graph.e_b[e]]:
			if seen.has(nd) or not _junction_of_node.has(nd):
				continue
			seen[nd] = true
			var poly := _junction_poly(nd, P((_junction_of_node[nd] as Dictionary)["poly"]))
			if poly.size() >= 3 and Geometry2D.is_point_in_polygon(p, poly):
				return true
			if _hand.has(nd):
				continue
			# qisqa ulagich bilan qo'shni chorraha: orasi ikki qobiqning qavariq qobig'i bilan asfaltlangan (yuqoriga qarang)
			for e2 in graph.node_edges[nd]:
				var on: int = graph.e_b[e2] if graph.e_a[e2] == nd else graph.e_a[e2]
				if not _junction_of_node.has(on) or float(graph.e_len[e2]) - graph.e_cut[e2].x - graph.e_cut[e2].y > 8.0:
					continue
				var hull := Geometry2D.convex_hull(poly + _junction_poly(on, P((_junction_of_node[on] as Dictionary)["poly"])))
				if Geometry2D.is_point_in_polygon(p, hull):
					return true
	return false


func _sig_pole(sig_x: Dictionary, at: Vector2, y0: float, y1: float) -> void:
	if not sig_x.has("pole"):
		sig_x["pole"] = []
	(sig_x["pole"] as Array).append(Transform3D(Basis().scaled(Vector3(1, y1 - y0, 1)), Vector3(at.x, (y0 + y1) * 0.5, at.y)))


func _sig_head(sig_x: Dictionary, b: Basis, c: Vector3, face: Vector2, group: int) -> void:
	if not sig_x.has("head"):
		sig_x["head"] = []
	(sig_x["head"] as Array).append(Transform3D(b, c))
	var lens_b := b * Basis(Vector3.RIGHT, PI / 2.0)
	var cols := ["red", "yellow", "green"]
	for ci in 3:
		var key := "g%d_%s" % [group, cols[ci]]
		if not sig_x.has(key):
			sig_x[key] = []
		(sig_x[key] as Array).append(Transform3D(lens_b, c + Vector3(0, 0.36 - ci * 0.36, 0) + Vector3(face.x, 0, face.y) * 0.155))


## Svetofor boshi: qora korpus, har chiroq ustida soyabon (kunduzi quyosh chiroqni "o'chirmasin").
func _sig_head_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bx := BoxMesh.new()
	bx.size = Vector3(0.4, 1.14, 0.28)
	st.append_from(bx, 0, Transform3D())
	var back := BoxMesh.new()
	back.size = Vector3(0.62, 1.34, 0.02)            # orqa qalqon: kontrast uchun
	st.append_from(back, 0, Transform3D(Basis(), Vector3(0, 0, -0.15)))
	for ci in 3:
		var y := 0.36 - ci * 0.36
		# soyabon: yarim silindr qobig'i (ustki yarmi), oldinga 0.2 m chiqib turadi
		var segs := 8
		for k in segs:
			var a0 := PI * float(k) / segs
			var a1 := PI * float(k + 1) / segs
			var r := 0.16
			var p0 := Vector3(cos(a0) * r, y + sin(a0) * r, 0.14)
			var p1 := Vector3(cos(a1) * r, y + sin(a1) * r, 0.14)
			var p2 := Vector3(cos(a1) * r, y + sin(a1) * r * 0.85, 0.36)
			var p3 := Vector3(cos(a0) * r, y + sin(a0) * r * 0.85, 0.36)
			var n := Vector3(cos(a0), sin(a0), 0)
			for v in [p0, p1, p2, p0, p2, p3, p0, p2, p1, p0, p3, p2]:
				st.set_normal(n)
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## Ikki faza guruhi: tugunning birinchi yo'liga parallel yo'nalishlar 0, kesib o'tuvchilar 1.
func _sig_group(node: int, edge: int) -> int:
	var ref_h: float = graph._heading_at(node, graph.node_edges[node][0])
	return 0 if absf(sin(graph._heading_at(node, edge) - ref_h)) < 0.7071 else 1


const SIG_CYCLE := 30.0
const SIG_GREEN := 9.0      # doimiy yashil
const SIG_BLINK := 3.0      # yashil 3 marta miltillaydi
const SIG_AMBER := 3.0

## Guruh holati: [rang, qolgan soniya, miltillash payti yonganmi].
## Tunda (23:30-05:30) svetoforlar sariq miltillaydi: hamma yo'nalish ehtiyotkorlik bilan o'tadi.
var night_flash := false
var _nf_t := 0.0
func _check_night_flash(delta: float) -> void:
	_nf_t -= delta
	if _nf_t > 0.0:
		return
	_nf_t = 1.0
	var sc := get_tree().current_scene
	if sc == null or not ("state" in sc) or sc.state == null or not ("hour" in sc.state):
		return
	var h: float = fposmod(float(sc.state.hour), 24.0)
	night_flash = h >= 23.5 or h < 5.5
	if road_mat:
		var nf := clampf(maxf((h - 18.5) / 1.5, (6.5 - h) / 1.5), 0.0, 1.0)
		road_mat.set_shader_parameter("night", nf)


func sig_phase(group: int) -> Array:
	if night_flash:
		return ["yellow", 0.0, fmod(_phase, 1.0) < 0.5]
	var t := fmod(_phase, SIG_CYCLE)
	var half := SIG_CYCLE / 2.0
	var active := group == (0 if t < half else 1)
	var tt := fmod(t, half)
	if not active:
		var left := (SIG_CYCLE - t) if group == 0 else (half - t)
		return ["red", maxf(left, 0.0), true]
	if tt < SIG_GREEN:
		return ["green", SIG_GREEN + SIG_BLINK - tt, true]
	if tt < SIG_GREEN + SIG_BLINK:
		return ["green", SIG_GREEN + SIG_BLINK - tt, fmod(tt - SIG_GREEN, 1.0) < 0.5]
	return ["yellow", half - tt, true]


func _update_signals() -> void:
	if sig_mats.is_empty():
		return
	for g in 2:
		var ph := sig_phase(g)
		for c in ["red", "yellow", "green"]:
			var on: bool = c == ph[0] and bool(ph[2])
			var sm := sig_mats["g%d_%s" % [g, c]] as StandardMaterial3D
			sm.emission_energy_multiplier = 1.1 if on else 0.0     # AgX da kuchli yorug'lik oq bo'lib ketadi: rang saqlansin
			sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if on else BaseMaterial3D.SHADING_MODE_PER_PIXEL
			sm.albedo_color = (sm.get_meta("col") as Color) if on else (sm.get_meta("col") as Color).darkened(0.9)


## Transport uchun: shu qirradan tugunga kirishda svetofor rangi (vizual bilan bir xil).
func signal_state(node: int, edge: int) -> String:
	if graph.node_signal[node] == 0:
		return "green"
	return String(sig_phase(_sig_group(node, edge))[0])


## O'yinchi HUD uchun: p nuqtadan f yo'nalishda oldinda (max_d m ichida) svetoforli chorraha bo'lsa
## {state, secs, dist, blink}; bo'lmasa bo'sh lug'at. Faqat o'z polosangizga tegishli chiroq.
func light_state_for(p: Vector2, f: Vector2, max_d := 100.0) -> Dictionary:
	var fn := f.normalized()
	var best := -1
	var bd := max_d
	var be := -1
	for e in graph.edges_near(p, 25.0):
		var Ld: float = graph.e_len[e]
		var pts: PackedVector2Array = graph.e_pts[e]
		# qaysi uchiga qarab ketyapmiz: yo'l yo'nalishi bilan solishtiramiz
		var near_dir: Vector2 = RoadGraph.sample(pts, clampf(_proj_on(pts, p), 0.0, Ld))[1]
		var fwd := near_dir.dot(fn) > 0.0
		var nd: int = graph.e_b[e] if fwd else graph.e_a[e]
		if absf(near_dir.dot(fn)) < 0.6 or graph.node_signal[nd] == 0:
			continue
		var dd: float = (graph.node_pos[nd] as Vector2).distance_to(p)
		if (graph.node_pos[nd] - p).dot(fn) < 0.0:
			continue
		if dd < bd:
			bd = dd
			best = nd
			be = e
	if best < 0:
		return {}
	var ph := sig_phase(_sig_group(best, be))
	return {"state": ph[0], "secs": ph[1], "dist": bd, "night": night_flash, "blink": night_flash or not bool(ph[2]) or (ph[0] == "green" and float(ph[1]) <= SIG_BLINK)}


func _proj_on(pts: PackedVector2Array, p: Vector2) -> float:
	var acc := 0.0
	var bd := INF
	var bs := 0.0
	for i in pts.size() - 1:
		var a := pts[i]
		var ab := pts[i + 1] - a
		var L2 := maxf(ab.length_squared(), 0.0001)
		var t := clampf((p - a).dot(ab) / L2, 0.0, 1.0)
		var d := (a + ab * t).distance_to(p)
		if d < bd:
			bd = d
			bs = acc + sqrt(L2) * t
		acc += sqrt(L2)
	return bs


## O'yinchi uchun: p nuqtadagi chorrahaga f yo'nalishda kirayotganda svetofor rangi.
func light_state_at(p: Vector2, f: Vector2) -> String:
	var best := -1
	var bd := 30.0
	for e in graph.edges_near(p, 30.0):
		for nd in [graph.e_a[e], graph.e_b[e]]:
			if graph.node_signal[nd] == 1:
				var d: float = graph.node_pos[nd].distance_to(p)
				if d < bd:
					bd = d
					best = nd
	if best < 0:
		return "green"
	var be: int = graph.node_edges[best][0]
	var bs := -INF
	for e in graph.node_edges[best]:
		var h: float = graph._heading_at(best, e)
		var score := -Vector2(cos(h), sin(h)).dot(f.normalized())
		if score > bs:
			bs = score
			be = e
	return signal_state(best, be)


func _sub(line: PackedVector2Array, a: float, b: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.append(RoadGraph.sample(line, a)[0])
	var acc := 0.0
	for i in line.size() - 1:
		var L := line[i].distance_to(line[i + 1])
		if acc + L > a and acc + L < b:
			out.append(line[i + 1])
		acc += L
	out.append(RoadGraph.sample(line, b)[0])
	return out


## Nusxa o'rnini yer balandligiga ko'taradi (relyef o'chiq bo'lsa o'zgarmaydi).
static func _th(t: Transform3D) -> Transform3D:
	t.origin.y += Terrain.h(t.origin.x, t.origin.z)
	return t


func _mm(parent: Node, xf: Array, mesh: Mesh, mt: Material, shadows := false) -> MultiMeshInstance3D:
	if xf.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		var t: Transform3D = xf[i]
		if Terrain.on:
			t.origin.y += Terrain.h(t.origin.x, t.origin.z)   # ustun, chiroq, belgi: yer balandligida
		mm.set_instance_transform(i, t)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mt
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


# ============================================================ binolar

const PANEL_PAINT := [Color(1.0, 1.0, 1.0), Color(1.0, 0.95, 0.8), Color(1.0, 0.88, 0.84), Color(0.86, 0.93, 1.0),
	Color(0.9, 0.98, 0.88), Color(0.98, 0.92, 0.82), Color(1.0, 1.0, 1.0), Color(0.95, 0.95, 0.93)]

## 4-qatlam: teksturasiz asosiy rang (Shayxontohur): mahalla uylari loy suvoq / oqlangan / g'isht, panel uylar
## mikrorayon bo'yog'i, savdo binolari kulrang, masjid va madrasalar pishgan g'isht.
const FLAT_MAHALLA := [Color(0.86, 0.79, 0.65), Color(0.93, 0.92, 0.88), Color(0.74, 0.53, 0.4), Color(0.9, 0.85, 0.74), Color(0.82, 0.74, 0.6)]
func _flat_col(kind: int, seed_v: int, cell := Vector2i(-99999, -99999)) -> Color:
	var r := (seed_v % 997) / 997.0
	match kind:
		KIND_MAHALLA, KIND_LOW:
			return (FLAT_MAHALLA[seed_v % FLAT_MAHALLA.size()] as Color).darkened(r * 0.06)
		KIND_PANEL, KIND_TOWER:
			return _tint(KIND_PANEL, seed_v, cell)
		KIND_COMMERCIAL:
			return Color(0.78, 0.8, 0.82).darkened(r * 0.12)
		KIND_PUBLIC:
			return Color(0.9, 0.86, 0.76).darkened(r * 0.08)
		KIND_RELIGIOUS:
			return Color(0.78, 0.62, 0.45)
		KIND_INDUSTRIAL:
			return Color(0.7, 0.7, 0.68).darkened(r * 0.15)
	return Color(0.85, 0.84, 0.8)


func _tint(kind: int, seed_v: int, cell := Vector2i(-99999, -99999)) -> Color:
	var r := (seed_v % 997) / 997.0
	var r2 := ((seed_v / 7) % 991) / 991.0
	match kind:
		KIND_MAHALLA:
			return Color(1, 1, 1).lerp(Color(0.93, 0.9, 0.84), r)
		KIND_PANEL:
			# Toshkent panel uylari: oq, sariq, pushti, och ko'k, och yashil, qum rang (188).
			# Bir mikrorayon (350 m) uylari ko'pincha bir xil bo'yalgan.
			var pi := seed_v % PANEL_PAINT.size()
			if cell != Vector2i(-99999, -99999) and r2 < 0.65:
				pi = absi(hash(cell)) % PANEL_PAINT.size()
			return (PANEL_PAINT[pi] as Color).darkened(r * 0.08)
		KIND_INDUSTRIAL:
			return Color(1, 1, 1).darkened(r * 0.25)
		_:
			return Color(1, 1, 1).darkened(r * 0.1)



# ============================================================ haqiqiy 3D bino modellari (CC BY, CREDITS.txt)

## [yo'l, turi, qavatlar min..max, eni/uzunligi shakli]: "slab" = uzun panel uy (bo'limlab qatorga qo'yiladi),
## "tower" = kvadratga yaqin baland uy, "mosque" = masjid.
const MODEL_DEFS := [
	["res://assets/buildings/bld_5storey.glb", "slab", 2, 6],
	["res://assets/buildings/bld_9floor.glb", "slab", 7, 16],
	["res://assets/buildings/bld_121_60_25.glb", "tower", 9, 14],
	["res://assets/buildings/bld_vagharshyan_246_tower_tiny_yerevan.glb", "tower", 15, 40],
	["res://assets/buildings/bld_stylized_mosque.glb", "mosque", 0, 99],
]
var kit = preload("res://scripts/bld_kit.gd").new()   # o'zimiz yasagan modulli fasadlar (tools/bldkit)
var models: Array = []        # {mesh, size: Vector3 (X uzunlik, Y balandlik, Z en), kind, lv0, lv1}


func _load_models() -> void:
	for d in MODEL_DEFS:
		if not ResourceLoader.exists(d[0]):
			continue
		var ps := load(d[0]) as PackedScene
		if ps == null:
			continue
		var root: Node3D = ps.instantiate()
		var am := ArrayMesh.new()
		var aabb := AABB()
		var first := true
		var parts: Array = []
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			var m: MeshInstance3D = mi
			if m.mesh == null:
				continue
			var t: Transform3D = Transform3D.IDENTITY
			var nd: Node = m
			while nd != null and nd != root:
				if nd is Node3D:
					t = (nd as Node3D).transform * t
				nd = nd.get_parent()
			parts.append([m.mesh, t])
			var bb: AABB = t * m.mesh.get_aabb()
			aabb = bb if first else aabb.merge(bb)
			first = false
		if first:
			root.free()
			continue
		# uzun tomoni X o'qiga, markazi (0,0), pastki qismi y=0
		var rot := Basis() if aabb.size.x >= aabb.size.z else Basis(Vector3.UP, PI / 2.0)
		var c := aabb.get_center()
		var fix := Transform3D(rot, Vector3.ZERO) * Transform3D(Basis(), -Vector3(c.x, aabb.position.y, c.z))
		for pr in parts:
			var mesh: Mesh = pr[0]
			var t: Transform3D = fix * (pr[1] as Transform3D)
			var nb := t.basis.inverse().transposed()
			for si in mesh.get_surface_count():
				var arr: Array = mesh.surface_get_arrays(si)
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				for i in vs.size():
					vs[i] = t * vs[i]
				arr[Mesh.ARRAY_VERTEX] = vs
				if arr[Mesh.ARRAY_NORMAL] != null:
					var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
					for i in ns.size():
						ns[i] = (nb * ns[i]).normalized()
					arr[Mesh.ARRAY_NORMAL] = ns
				arr[Mesh.ARRAY_TANGENT] = null
				for k in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
					arr[k] = null
				if vs.is_empty():
					continue
				var before := am.get_surface_count()
				am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				if am.get_surface_count() > before:
					am.surface_set_material(am.get_surface_count() - 1, mesh.surface_get_material(si))
		var sz := aabb.size if aabb.size.x >= aabb.size.z else Vector3(aabb.size.z, aabb.size.y, aabb.size.x)
		models.append({"mesh": am, "size": sz, "kind": d[1], "lv0": d[2], "lv1": d[3]})
		root.free()
	stats["models"] = models.size()


## OSM binosi uchun model joylari: [[model indeksi, Transform3D], ...] yoki bo'sh (oddiy prizma qoladi).
func _model_fit(kind: int, levels: int, h: float, poly: PackedVector2Array, obb: Array, seed_v: int) -> Array:
	if models.is_empty():
		return []
	var L := float(obb[3]); var W := float(obb[4])
	if L < 6.0 or W < 5.0:
		return []
	# to'rtburchakka yaqinmi? (izi yuzasi / OBB yuzasi)
	var area := 0.0
	var n := poly.size()
	for i in n:
		area += poly[i].x * poly[(i + 1) % n].y - poly[(i + 1) % n].x * poly[i].y
	if absf(area) * 0.5 < L * W * 0.82:
		return []
	var want := ""
	if kind == KIND_RELIGIOUS:
		want = "mosque"
	elif kind == KIND_PANEL or kind == KIND_TOWER:
		want = "tower" if L / W < 1.5 and levels >= 9 else "slab"
	else:
		return []
	var cand: Array = []
	for mi in models.size():
		var md: Dictionary = models[mi]
		if md["kind"] == want and (want == "mosque" or (levels >= int(md["lv0"]) and levels <= int(md["lv1"]))):
			cand.append(mi)
	if cand.is_empty():
		return []
	var mi: int = cand[seed_v % cand.size()]
	var sz: Vector3 = models[mi]["size"]
	var ang := float(obb[2])
	var ax := Vector2(cos(ang), sin(ang))
	var ctr := Vector2(float(obb[0]), float(obb[1]))
	var out: Array = []
	if want == "slab":
		var sw := W / sz.z
		if sw < 0.55 or sw > 1.6:
			return []
		var cnt := maxi(1, roundi(L / sz.x))
		var sx := L / cnt / sz.x
		if sx < 0.7 or sx > 1.45:
			return []
		var sy := clampf(h / sz.y, 0.75, 1.6)
		for k in cnt:
			var off := (-L / 2.0 + (k + 0.5) * L / cnt)
			var p := ctr + ax * off
			out.append([mi, Transform3D(Basis(Vector3.UP, -ang) * Basis.from_scale(Vector3(sx, sy, sw)), Vector3(p.x, 0, p.y))])
	else:
		var sx := L / sz.x
		var sw := W / sz.z
		if want != "mosque" and (sx < 0.6 or sx > 1.6 or sw < 0.6 or sw > 1.6):
			return []
		var sy := clampf(h / sz.y, 0.7, 1.4) if want != "mosque" else (sx + sw) * 0.5
		out.append([mi, Transform3D(Basis(Vector3.UP, -ang) * Basis.from_scale(Vector3(sx, sy, sw)), Vector3(ctr.x, 0, ctr.y))])
	return out


## Panel uylar bo'yog'i (to'plam uchun): Chilonzorning iliq ranglari: krem, qum, oq, och pushti, och sariq,
## kulrang-yashil, kamdan-kam och havorang. Bir mikrorayon (350 m) uylari ko'pincha bir xil.
const KIT_PAINT := [Color(1.0, 0.95, 0.84), Color(0.97, 0.9, 0.78), Color(1.0, 0.99, 0.96), Color(1.0, 0.9, 0.86),
	Color(1.0, 0.96, 0.78), Color(0.93, 0.95, 0.87), Color(0.98, 0.93, 0.86), Color(0.9, 0.94, 0.98)]

## g'isht rangi: atlas g'ishti sarg'ish, shuning uchun oqqa yaqin tuslar (to'q tus to'q sariq bo'lib ketadi)
const BRICK_TINT := [Color8(250, 244, 234), Color8(255, 250, 244), Color8(240, 232, 222), Color8(248, 238, 230), Color8(236, 236, 232)]

func _kit_paint(seed_v: int, cell: Vector2i) -> Color:
	var pi := seed_v % KIT_PAINT.size()
	if ((seed_v / 7) % 991) / 991.0 < 0.65:
		pi = absi(hash(cell)) % KIT_PAINT.size()
	return (KIT_PAINT[pi] as Color).darkened(((seed_v % 997) / 997.0) * 0.06)


## O'zimiz yasagan modulli fasad (bld_kit.gd) bilan qurish mumkin bo'lsa quradi va true qaytaradi.
## Panel uylar: 2-6 qavat = p5 (Chilonzor "xrushchyovka"lari), 7-16 qavat = p9 (lojiyali, beton panjarali).
func _kit_building(kb, roofs: _Mesh, faces: PackedVector3Array, kind: int, lv: int,
		poly: PackedVector2Array, obb: Array, seed_v: int) -> bool:
	if kb == null:
		return false
	var shx := HOUSE_KIT_AREA.has_point(Vector2(float(obb[0]), float(obb[1])))
	var kname := ""
	if _is_new_complex(kind, lv, shx):
		kname = "m9"   # yangi turar joy majmualari (MR 361, tools/bldkit/kit.py build_m9)
	elif kind == KIND_PANEL and lv >= 2 and lv <= 16:
		kname = "p5" if lv <= 6 else "p9"
	elif shx and lv >= 1 and lv <= 16 and (kind == KIND_LOW or kind == KIND_COMMERCIAL or kind == KIND_PUBLIC or (kind == KIND_PANEL and lv < 2)):
		kname = "b4" if lv <= 6 else "p9"   # Shayxontohur: g'isht uylar, do'kon, maktab, idora (tools/bldkit/kit.py build_b4)
	if kname == "" or not kit.dims.has(kname):
		return false
	# Shayxontohurda L va egri izli binolar ham modul bilan (qirra bo'yicha quriladi), boshqa joyda faqat to'rtburchak
	if float(obb[3]) < 9.0 or float(obb[4]) < 6.0 or _rectness(poly, obb) < (0.25 if shx else 0.8):
		return false
	var col := _kit_paint(seed_v, Vector2i(floori(float(obb[0]) / 350.0), floori(float(obb[1]) / 350.0)))
	if kname == "b4":
		col = (BRICK_TINT[seed_v % BRICK_TINT.size()] as Color)
	elif kname == "m9":
		col = (NEW_TINT[seed_v % NEW_TINT.size()] as Color)
	var g = graph
	var rd := func(p: Vector2, _o: Vector2) -> float:
		var r: Dictionary = g.nearest_road(p, 60.0, 1)
		return sqrt(float(r["d2"])) if not r.is_empty() else 999.0
	kb.begin(poly)
	var hh: Vector2 = kit.add_panel(kb, kname, poly, lv, seed_v, col, rd, kname == "b4" and kind == KIND_LOW and kit.hf(seed_v, 31) < 0.03)
	kit.add_roof(kb, kname, obb, hh.y, seed_v, poly)
	var rp := poly
	if Geometry2D.triangulate_polygon(rp).is_empty():   # buzuq iz (o'zini kesadi): tomni OBB to'rtburchagi bilan yopamiz
		var ax := Vector2(cos(float(obb[2])), sin(float(obb[2])))
		var ay := Vector2(-ax.y, ax.x)
		var oc := Vector2(float(obb[0]), float(obb[1]))
		var hl := float(obb[3]) / 2.0; var hw := float(obb[4]) / 2.0
		rp = PackedVector2Array([oc - ax * hl - ay * hw, oc + ax * hl - ay * hw, oc + ax * hl + ay * hw, oc - ax * hl + ay * hw])
	kb.roof_cap(rp, hh.y, seed_v)
	kb.end()
	var n := poly.size()
	for i in n:
		var a := poly[i]
		var c := poly[(i + 1) % n]
		var A := Vector3(a.x, 0, a.y)
		var B := Vector3(c.x, 0, c.y)
		var Ah := Vector3(a.x, minf(hh.x, 12.0), a.y)
		var Bh := Vector3(c.x, minf(hh.x, 12.0), c.y)
		faces.append_array([A, B, Bh, A, Bh, Ah])
	return true


## Yangi (2010-yillardan keyingi) turar joy majmuasi: sovet seriyalarida yo'q qavatlar soni (7, 8, 10, 11, 13-15)
## yoki 16 dan baland panel/minora. Faqat Shayxontohurda (Firdavs: avval shu tuman).
## shortcut: OSM da qurilgan yil yo'q, qavat soni bo'yicha taxmin; build_city start_date ni saqlasa o'shanga o'tamiz.
const SOVIET_LV := [4, 5, 9, 12, 16]
const NEW_TINT := [Color(1, 1, 1), Color(0.95, 0.9, 0.82), Color(0.9, 0.84, 0.74), Color(0.86, 0.87, 0.88), Color(0.98, 0.95, 0.9)]

static func _is_new_complex(kind: int, lv: int, shx: bool) -> bool:
	if not shx or (kind != KIND_PANEL and kind != KIND_TOWER) or lv < 7 or lv > 45:
		return false
	return kind == KIND_TOWER or lv > 16 or not (lv in SOVIET_LV)


## Eski shahar hovli uylari o'zimiz yasagan 3D modellar bilan (bld_kit.put_house, tools/bldkit/houses.py).
## Hozircha faqat Shayxontohur tumanida (Firdavs: avval shu tuman to'liq); qolgan joyda eski prizma.
const HOUSE_KIT_AREA := Rect2(900.0, 500.0, 3600.0, 3200.0)
var _no_house_kit := "--nohousekit" in OS.get_cmdline_user_args()   # solishtirish uchun (oldin/keyin suratlar)

func _kit_house(kb, faces: PackedVector3Array, kind: int, lv: int, h: float,
		poly: PackedVector2Array, obb: Array, seed_v: int) -> bool:
	if kb == null or kind != KIND_MAHALLA or lv > 2 or h > 8.0 or _no_house_kit:
		return false
	var c := Vector2(float(obb[0]), float(obb[1]))
	if not HOUSE_KIT_AREA.has_point(c) or _rectness(poly, obb) < 0.75:
		return false
	var street := Vector2.ZERO
	var r: Dictionary = graph.nearest_road(c, 45.0, 0)
	if not r.is_empty():
		street = (r["point"] as Vector2) - c
	if not kit.put_house(kb, obb, street, lv >= 2 or h > 5.5, seed_v):
		return false
	var n := poly.size()
	for i in n:
		var a := poly[i]
		var e := poly[(i + 1) % n]
		var A := Vector3(a.x, 0, a.y)
		var B := Vector3(e.x, 0, e.y)
		var Ah := Vector3(a.x, minf(h, 7.0), a.y)
		var Bh := Vector3(e.x, minf(h, 7.0), e.y)
		faces.append_array([A, B, Bh, A, Bh, Ah])
	return true


## Mahalla masjidi (MR 352): o'zimiz yasagan mh/masjid (tools/bldkit/mahalla.py m_masjid, 16 x 12 m, +z = old)
## Shayxontohurdagi o'rtacha diniy binolar o'rniga, old tomoni eng yaqin ko'chaga qaraydi.
## Juda katta (jome') yoki juda kichik izlar eski yo'l bilan qoladi.
func _kit_mosque(kb, faces: PackedVector3Array, kind: int, obb: Array) -> bool:
	if kb == null or kind != KIND_RELIGIOUS or not kit.meshes.has("mh/masjid"):
		return false
	var c := Vector2(float(obb[0]), float(obb[1]))
	var L := float(obb[3]); var W := float(obb[4])
	if not HOUSE_KIT_AREA.has_point(c) or L < 11.0 or W < 8.0 or L > 60.0 or W > 50.0:
		return false
	# katta jome masjid (40 x 32 m) keng izlarga, qolganiga mahalla masjidi (16 x 12 m)
	var jome: bool = L >= 30.0 and W >= 22.0 and kit.meshes.has("mh/jome")
	if not jome and W > 28.0:
		return false
	var key := "mh/jome" if jome else "mh/masjid"
	var s := clampf(minf(L / (40.0 if jome else 16.0), W / (32.0 if jome else 12.0)), 0.75, 1.3)
	var x2 := Vector2(cos(float(obb[2])), sin(float(obb[2])))
	var z2 := Vector2(-x2.y, x2.x)
	var r: Dictionary = graph.nearest_road(c, 60.0, 0)
	if not r.is_empty() and ((r["point"] as Vector2) - c).dot(z2) < 0.0:
		x2 = -x2; z2 = -z2
	var x3 := Vector3(x2.x, 0, x2.y)
	kb.set_cell(c)
	kb.put(key, Transform3D(Basis(x3 * s, Vector3.UP * s, x3.cross(Vector3.UP) * s), Vector3(c.x, 0, c.y)), Color(1, 1, 1, 0))
	var ang := atan2(x2.y, x2.x)
	if jome:
		faces.append_array(_box_faces(c + z2 * (-5.0 * s), ang, 28.0 * s, 18.0 * s, 9.0 * s))   # namozxona
		faces.append_array(_box_faces(c + z2 * (5.25 * s), ang, 10.0 * s, 2.5 * s, 15.0 * s))   # peshtoq
		for sx: float in [-17.6, 17.6]:
			faces.append_array(_box_faces(c + (x2 * sx + z2 * 12.6) * s, ang, 2.8 * s, 2.8 * s, 30.0 * s))
		faces.append_array(_box_faces(c + z2 * (13.3 * s), ang, 6.0 * s, 2.6 * s, 0.95 * s))   # hovuz
		return true
	faces.append_array(_box_faces(c + z2 * (-2.0 * s), ang, 10.0 * s, 7.0 * s, 6.5 * s))      # namozxona
	faces.append_array(_box_faces(c + (x2 * 6.6 + z2 * 4.4) * s, ang, 2.0 * s, 2.0 * s, 16.0 * s))   # minora
	faces.append_array(_box_faces(c + (x2 * -6.65 + z2 * -3.95) * s, ang, 2.5 * s, 3.9 * s, 3.0 * s))  # tahoratxona
	return true


## Bino o'rniga butun o'z modelimiz (hammom 354): _clinic_plan bino indeksini kalit bilan belgilaydi.
## Model 16 x 12 m, +z = old (eng yaqin ko'cha tomoni), izga sig'adigan qilib masshtablanadi.
var _kit_swap := {}

func _kit_swapped(kb, faces: PackedVector3Array, bi: int, obb: Array) -> bool:
	if kb == null or not _kit_swap.has(bi) or not kit.meshes.has(_kit_swap[bi]):
		return false
	var c := Vector2(float(obb[0]), float(obb[1]))
	var s := clampf(minf(float(obb[3]) / 16.0, float(obb[4]) / 12.0), 0.7, 1.4)
	var x2 := Vector2(cos(float(obb[2])), sin(float(obb[2])))
	var z2 := Vector2(-x2.y, x2.x)
	var r: Dictionary = graph.nearest_road(c, 60.0, 0)
	if not r.is_empty() and ((r["point"] as Vector2) - c).dot(z2) < 0.0:
		x2 = -x2; z2 = -z2
	var x3 := Vector3(x2.x, 0, x2.y)
	kb.set_cell(c)
	kb.put(_kit_swap[bi], Transform3D(Basis(x3 * s, Vector3.UP * s, x3.cross(Vector3.UP) * s), Vector3(c.x, 0, c.y)), Color(1, 1, 1, 0))
	var ang := atan2(x2.y, x2.x)
	faces.append_array(_box_faces(c, ang, 15.2 * s, 11.2 * s, 4.0 * s))
	faces.append_array(_box_faces(c + (x2 * 5.6 - z2 * 6.0) * s, ang, 1.2 * s, 1.2 * s, 9.5 * s))   # mo'ri
	return true


## Bino qatlamlari (layers, xarita 10 qatlamda quriladi, faqat tayyor qatlamlar ko'rinadi):
## 3 = hajm: har bir OSM izi haqiqiy joyi va balandligida oddiy kulrang prizma (to'plam modullari, deraza, yozuv yo'q);
## 4 = tekis rang (bino turi bo'yicha, teksturasiz); 5 = materiallar (devor teksturalari); 6+ = to'liq (bino to'plami, detallar).
var _mass_mat: StandardMaterial3D

const SLOPE_BURY := 1.0   # qiya yerda bino tepa tomoni ko'pi bilan shuncha (m) ko'miladi
var _plinth_m: StandardMaterial3D
func _plinth_mat() -> StandardMaterial3D:
	if _plinth_m == null:
		_plinth_m = StandardMaterial3D.new()
		_plinth_m.vertex_color_use_as_albedo = true
		_plinth_m.roughness = 0.95
	return _plinth_m

func _stage_mat() -> StandardMaterial3D:
	if _mass_mat == null:
		_mass_mat = StandardMaterial3D.new()
		_mass_mat.albedo_color = Color(0.74, 0.74, 0.73)
		_mass_mat.roughness = 0.9
		_mass_mat.vertex_color_use_as_albedo = layers == 4
	return _mass_mat

## Devori umumiy (kamida 2 ta burchagi ustma-ust) bir xil turdagi qo'shni OSM binolari bitta urug' oladi:
## bir rang, bir material, bir uy turi. Avval bitta uy ikki xil rangli, ikki xil tomli yarimlardan iborat
## bo'lib "xato" kabi ko'rinardi. Qaytaradi: bino indeksi -> guruh urug'i (faqat guruhdagilar).
func _joined_seeds(list: Array, blds: Array) -> Dictionary:
	var at := {}      # burchak kaliti (10 sm) -> [bino]
	var par := {}
	for bi in list:
		var b: Array = blds[bi]
		var k := int(b[1])
		if k != KIND_MAHALLA and k != KIND_LOW:
			continue
		var poly := P(b[0])
		for q in poly:
			var key := Vector2i(roundi(q.x * 10.0), roundi(q.y * 10.0))
			if not at.has(key):
				at[key] = []
			at[key].append(int(bi))
	var shared := {}  # juftlik -> nechta umumiy burchak
	for key in at:
		var ids: Array = at[key]
		for i in ids.size():
			for j in range(i + 1, ids.size()):
				if ids[i] == ids[j] or int(blds[ids[i]][1]) != int(blds[ids[j]][1]):
					continue
				var pk := Vector2i(mini(ids[i], ids[j]), maxi(ids[i], ids[j]))
				shared[pk] = int(shared.get(pk, 0)) + 1
	var root := func(x: int) -> int:
		while par.has(x) and int(par[x]) != x:
			x = int(par[x])
		return x
	for pk in shared:
		if int(shared[pk]) < 2:
			continue
		var a: int = root.call(pk.x)
		var c: int = root.call(pk.y)
		if a != c:
			par[maxi(a, c)] = mini(a, c)
			par[mini(a, c)] = mini(a, c)
	var out := {}
	for x in par:
		out[int(x)] = int(blds[root.call(int(x))][5])
	return out


func _tile_buildings(node: Node3D, list: Array) -> void:
	var walls := {}       # material -> _Mesh
	var roofs := _Mesh.new()
	var tins := _Mesh.new()
	var domes := _Mesh.new()
	var balc := _Mesh.new()
	var faces := PackedVector3Array()
	var kb = kit.new_batch() if kit.ok else null
	var mx := {}          # model indeksi -> [Transform3D]
	var occ_v := PackedVector3Array()
	var occ_i := PackedInt32Array()
	var blds: Array = doc["buildings"]
	var joined := _joined_seeds(list, blds)
	for bi in list:
		if _hidden_b.has(int(bi)):
			continue
		var b: Array = blds[bi]
		var poly := P(b[0])
		if poly.size() < 3:
			continue
		var kind := int(b[1])
		var h := float(b[2])
		var seed_v := int(joined.get(int(bi), int(b[5])))
		var obb: Array = b[6]
		if h >= 4.0 and minf(float(obb[3]), float(obb[4])) >= 5.0 and _rectness(poly, obb) > 0.85:
			_occ_box(occ_v, occ_i, obb, h * 0.92)
		var bh := _Mesh._base(poly) if Terrain.on else NAN
		for mm_ in [roofs, tins, domes, balc]:
			mm_.bld_h = bh
		if Terrain.on and layers >= 3:   # qiya yerdagi bino: past tomonda havoda qolmasin, beton sokol yerga tushadi
			var g0 := _Mesh._low(poly)
			if bh - g0 > 0.05:
				var pm := _plinth_mat()
				if not walls.has(pm):
					walls[pm] = _Mesh.new()
				var pw: _Mesh = walls[pm]
				pw.bld_h = g0
				pw.prism(poly, 0.0, bh - g0, Color(0.62, 0.61, 0.58), 4.0, 4.0, false)
		var full := layers >= 6
		if full and (_kit_mosque(kb, faces, kind, obb) or _kit_swapped(kb, faces, int(bi), obb)):
			continue
		if full and _kit_house(kb, faces, kind, int(b[3]), h, poly, obb, seed_v):
			continue
		if full and _kit_building(kb, roofs, faces, kind, int(b[3]), poly, obb, seed_v):
			continue
		var fit := _model_fit(kind, int(b[3]), h, poly, obb, seed_v) if full else []
		if not fit.is_empty():
			for f in fit:
				if not mx.has(f[0]):
					mx[f[0]] = []
				mx[f[0]].append(f[1])
			var nn := poly.size()
			for i in nn:
				var a := poly[i]
				var c := poly[(i + 1) % nn]
				var A := Vector3(a.x, 0, a.y)
				var B := Vector3(c.x, 0, c.y)
				var Ah := Vector3(a.x, minf(h, 12.0), a.y)
				var Bh := Vector3(c.x, minf(h, 12.0), c.y)
				faces.append_array([A, B, Bh, A, Bh, Ah])
			continue
		var variants: Array = bmats[kind]
		var mt: StandardMaterial3D = variants[seed_v % variants.size()] if layers >= 5 else _stage_mat()
		if not walls.has(mt):
			walls[mt] = _Mesh.new()
		var cell: Vector2 = mt.get_meta("cell", Vector2(1, 1))
		var cell_k := Vector2i(floori(float(obb[0]) / 350.0), floori(float(obb[1]) / 350.0))
		var col := _tint(kind, seed_v, cell_k) if layers >= 5 else (_flat_col(kind, seed_v, cell_k) if layers == 4 else Color.WHITE)
		var wm: _Mesh = walls[mt]
		wm.bld_h = bh
		wm.prism(poly, 0.0, h, col, cell.x * 4.0, cell.y * 4.0, false)
		# to'qnashuv: devorlar
		var n := poly.size()
		for i in n:
			var a := poly[i]
			var c := poly[(i + 1) % n]
			var A := Vector3(a.x, 0, a.y)
			var B := Vector3(c.x, 0, c.y)
			var Ah := Vector3(a.x, minf(h, 12.0), a.y)
			var Bh := Vector3(c.x, minf(h, 12.0), c.y)
			faces.append_array([A, B, Bh, A, Bh, Ah])
		var roof := String(b[4])
		if full and kind == KIND_PANEL and int(b[3]) >= 4 and _rectness(poly, obb) > 0.86:
			_panel_details(balc, obb, int(b[3]), cell, seed_v)
		if kind == KIND_MAHALLA and roof != "flat" and _rectness(poly, obb) > 0.86:
			var rc: Color = [Color8(152, 156, 158), Color8(104, 126, 106), Color8(128, 76, 62), Color8(112, 120, 128), Color8(172, 172, 168)][seed_v % 5]
			tins.hip_roof(obb, h, rc)
			roofs.cap(poly, h, Color(0.6, 0.6, 0.6))
		else:
			var rcol := Color(0.9, 0.9, 0.9).darkened(((seed_v / 3) % 10) * 0.03)
			if layers == 4:   # tekis tom: bitum / beton
				rcol = Color(0.42, 0.42, 0.43) if kind in [KIND_PANEL, KIND_TOWER, KIND_COMMERCIAL, KIND_INDUSTRIAL] else Color(0.6, 0.6, 0.58)
			roofs.cap(poly, h, rcol)
			if kind == KIND_PANEL and h > 20.0:
				# lift mashinaxonasi
				var cx := float(obb[0]); var cz := float(obb[1]); var ang := float(obb[2])
				var ax := Vector2(cos(ang), sin(ang))
				for s in [-0.25, 0.25]:
					var cpos: Vector2 = Vector2(cx, cz) + ax * float(obb[3]) * s
					if Geometry2D.is_point_in_polygon(cpos, poly):   # L shaklli izda havoda osilib qolmasin
						roofs.box_prism(cpos, ang, 4.0, 3.0, h, h + 2.6, Color(0.85, 0.85, 0.83))
			elif kind == KIND_RELIGIOUS or roof == "dome":
				var dr := clampf(float(obb[4]) * 0.32, 2.5, 14.0)
				domes.dome(Vector2(float(obb[0]), float(obb[1])), h, dr)
	for mk in mx:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = models[mk]["mesh"]
		var xs: Array = mx[mk]
		mm.instance_count = xs.size()
		for i in xs.size():
			mm.set_instance_transform(i, _th(xs[i]))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.visibility_range_end = LOAD_R + 300.0
		node.add_child(mmi)
	for mt in walls:
		var mi := _add_mesh(node, (walls[mt] as _Mesh).commit(), mt, true)
		if mi:
			mi.visibility_range_end = LOAD_R + 300.0
	if kb:
		kit.emit(kb, node, LOAD_R + 300.0)
	var plain := layers < 5
	_add_mesh(node, roofs.commit(), _stage_mat() if plain else roof_flat, true)
	_add_mesh(node, tins.commit(), _stage_mat() if plain else roof_tin, true)
	_add_mesh(node, domes.commit(), _stage_mat() if plain else dome_mat, true)
	var bmi := _add_mesh(node, balc.commit(), stop_mat, true)
	if bmi:
		bmi.visibility_range_end = 320.0
	if not occ_i.is_empty():
		var occ := ArrayOccluder3D.new()
		occ.set_arrays(occ_v, occ_i)
		var oi := OccluderInstance3D.new()
		oi.occluder = occ
		node.add_child(oi)
	# to'qnashuv jismi asosiy oqimda yaratiladi (_merge_tile)
	node.set_meta("faces", faces)


## Occlusion culling (master 18): bino izi ichidagi quti (har tomondan 0.6 m ichkarida, aniq ko'rinadigan
## narsani yashirmasin). Bitta plitkaning barcha qutilari bitta ArrayOccluder3D da.
func _occ_box(v: PackedVector3Array, ix: PackedInt32Array, obb: Array, h: float) -> void:
	var c := Vector2(float(obb[0]), float(obb[1]))
	var ax := Vector2(cos(float(obb[2])), sin(float(obb[2])))
	var ay := Vector2(-ax.y, ax.x)
	var hx := float(obb[3]) * 0.5 - 0.6
	var hy := float(obb[4]) * 0.5 - 0.6
	var b0 := v.size()
	for y in [0.0, h]:
		for q in [c - ax * hx - ay * hy, c + ax * hx - ay * hy, c + ax * hx + ay * hy, c - ax * hx + ay * hy]:
			v.append(Vector3(q.x, y, q.y))
	for t in [0, 2, 1, 0, 3, 2, 4, 5, 6, 4, 6, 7, 0, 1, 5, 0, 5, 4, 1, 2, 6, 1, 6, 5, 2, 3, 7, 2, 7, 6, 3, 0, 4, 3, 4, 7]:
		ix.append(b0 + t)


## Panel uy tafsilotlari: uzun tomonlarida balkonlar (ochiq panjarali yoki oynalangan, har xonadon o'zicha),
## birinchi qavatda podyezd eshiklari va beton soyabonlar. Toshkent panel uylarining asosiy belgisi.
const BALC_COLS := [Color(0.88, 0.87, 0.83), Color(0.8, 0.78, 0.72), Color(0.7, 0.74, 0.76), Color(0.9, 0.86, 0.74), Color(0.62, 0.6, 0.56)]
const GLAZE_COLS := [Color(0.55, 0.64, 0.7), Color(0.62, 0.7, 0.74), Color(0.48, 0.55, 0.6), Color(0.72, 0.74, 0.7)]

func _panel_details(mesh: _Mesh, obb: Array, levels: int, cell: Vector2, seed_v: int) -> void:
	var c := Vector2(float(obb[0]), float(obb[1]))
	var ang := float(obb[2])
	var L := float(obb[3]); var W := float(obb[4])
	if L < 12.0:
		return
	var ax := Vector2(cos(ang), sin(ang))
	var ay := Vector2(-ax.y, ax.x)
	var fh := cell.y
	var cw := cell.x
	var ncol := int(floor(L / cw))
	var u0 := -float(ncol) * cw / 2.0
	var r := RandomNumberGenerator.new()
	r.seed = seed_v * 7919 + 17
	var stride := 2 + (seed_v % 2)          # har 2 yoki 3 ustunda balkon
	var phase := seed_v % stride
	for side in [-1.0, 1.0]:
		var sd: float = side
		var face: Vector2 = c + ay * sd * (W / 2.0)
		var out: Vector2 = ay * sd
		var bang := ang
		# balkonlar: orqa tomonda (side > 0) zichroq
		if side > 0.0 or (seed_v % 3) != 0:
			for ci in ncol:
				if (ci + phase) % stride != 0:
					continue
				var u := u0 + (float(ci) + 0.5) * cw
				for f in range(1, levels):
					var y0 := float(f) * fh
					var bc: Vector2 = face + ax * u + out * 0.55
					var glazed := r.randf() < 0.55
					var col: Color = BALC_COLS[r.randi() % BALC_COLS.size()]
					# beton plita
					mesh.box_prism(face + ax * u + out * 0.6, bang, cw * 0.82, 1.2, y0 - 0.12, y0 + 0.02, Color(0.7, 0.69, 0.66))
					if glazed:
						var gc: Color = GLAZE_COLS[r.randi() % GLAZE_COLS.size()]
						mesh.box_prism(bc, bang, cw * 0.8, 1.0, y0 + 0.02, y0 + 1.0, col)
						mesh.box_prism(bc + out * 0.02, bang, cw * 0.78, 0.96, y0 + 1.0, y0 + fh - 0.25, gc)
						mesh.box_prism(bc, bang, cw * 0.8, 1.0, y0 + fh - 0.25, y0 + fh - 0.12, col.darkened(0.1))
					else:
						# ochiq: past devorcha (parapet)
						mesh.box_prism(bc + out * 0.45, bang, cw * 0.8, 0.08, y0 + 0.02, y0 + 1.05, col)
						mesh.box_prism(bc + ax * (cw * 0.39), bang, 0.08, 1.0, y0 + 0.02, y0 + 1.05, col)
						mesh.box_prism(bc - ax * (cw * 0.39), bang, 0.08, 1.0, y0 + 0.02, y0 + 1.05, col)
		# podyezdlar: old tomonda (side < 0), har ~18 m
		if side < 0.0:
			var nent := maxi(1, roundi(L / 18.0))
			for ei in nent:
				var u := -L / 2.0 + (float(ei) + 0.5) * L / float(nent)
				var dc: Vector2 = face + ax * u
				mesh.box_prism(dc + out * 0.02, bang, 1.3, 0.06, 0.0, 2.15, Color(0.28, 0.2, 0.14))      # eshik
				mesh.box_prism(dc + out * 0.75, bang, 2.4, 1.5, 2.45, 2.62, Color(0.74, 0.73, 0.7))      # soyabon
				mesh.box_prism(dc + out * 0.75, bang, 2.6, 1.9, 0.0, 0.16, Color(0.6, 0.59, 0.57))       # zinapoya
				mesh.box_prism(dc + out * 0.06 + ax * 0.9, bang, 0.3, 0.05, 1.8, 2.0, Color(0.15, 0.3, 0.6)) # raqam lavhasi


## Panel uylar hovlisi: bolalar maydonchasi (arg'imchoq, tepalik, qumdon, o'rindiq), temir garajlar qatori,
## axlat konteynerlari maydonchasi. Har panel uyning orqa tomonida, bo'sh joy bo'lsa.
const GARAJ_COLS := [Color(0.3, 0.46, 0.3), Color(0.24, 0.4, 0.62), Color(0.5, 0.66, 0.76), Color(0.5, 0.34, 0.22),
	Color(0.62, 0.26, 0.2), Color(0.58, 0.59, 0.56), Color(0.78, 0.65, 0.32), Color(0.84, 0.84, 0.8)]
const PLAY_COLS := [Color(0.85, 0.2, 0.15), Color(0.95, 0.75, 0.1), Color(0.15, 0.45, 0.8), Color(0.2, 0.62, 0.3)]

func _tile_yards(node: Node3D, k: String, td: Dictionary) -> void:
	if stop_mat == null:
		return
	var mesh := _Mesh.new()
	var rub := _Mesh.new()      # qizil rezina qoplama (teksturali)
	var rubg := _Mesh.new()     # yashil rezina qoplama
	var placed := {}            # jihoz nomi -> Array[Transform3D]
	if props == null:
		props = Props.new()
	var props_ok: bool = props.has("pg_swing_double")
	var gb = kit.new_batch() if kit.ok else null
	# shu plitkaning eski nuqtalari (qayta yuklanganda) o'chiriladi
	for yc in _yard_tile_cells.get(k, []):
		var arr: Array = _yard_pts.get(yc, [])
		for i in range(arr.size() - 1, -1, -1):
			if arr[i][1] == k:
				arr.remove_at(i)
	_yard_tile_cells.erase(k)
	var rects: Array = []
	for bi in td.get("b", []):
		rects.append(doc["buildings"][bi][6])
	var busy: Array = []      # turargoh, maydon, sport: hovli jihozlari qo'yilmaydi
	for ai in td.get("a", []):
		var a: Dictionary = doc["areas"][ai]
		if a["k"] in ["parking", "plaza", "sport", "water", "cemetery"]:
			busy.append(P(a["pts"]))
	var faces: PackedVector3Array = node.get_meta("faces", PackedVector3Array())
	for bi in td.get("b", []):
		if _hidden_b.has(int(bi)):
			continue
		var b: Array = doc["buildings"][bi]
		if int(b[1]) != KIND_PANEL or int(b[3]) < 4:
			continue
		var o: Array = b[6]
		var L := float(o[3]); var W := float(o[4])
		if L < 20.0:
			continue
		var seed_v := int(b[5])
		var c := Vector2(float(o[0]), float(o[1]))
		var ang := float(o[2])
		var ax := Vector2(cos(ang), sin(ang))
		var ay := Vector2(-ax.y, ax.x)
		var what := seed_v % 5     # 0,1: o'yin maydonchasi, 2: garajlar, 3: axlat, 4: hech narsa
		if what == 4:
			continue
		for tries in 3:
			var off := 14.0 + tries * 6.0
			var p := c + ay * (W / 2.0 + off) + ax * (float((seed_v / 5) % 5) - 2.0) * L * 0.12
			if tile_key(p) != k:
				break
			var need := 9.0 if what <= 1 else (7.0 if what == 2 else 3.0)
			if _tree_on_road(p) or _in_obbs(p, rects, need) or _tree_blocked(p):
				continue
			var hit_road := false
			for cq in [ax * need, -ax * need, ay * need * 0.7, -ay * need * 0.7]:
				if _tree_on_road(p + cq):
					hit_road = true
			if hit_road:
				continue
			var in_busy := false
			for bp in busy:
				if Geometry2D.is_point_in_polygon(p, bp):
					in_busy = true
			if in_busy:
				continue
			if _yard_near(p, need + 9.0):
				continue
			var yc := Vector2i(floori(p.x / 32.0), floori(p.y / 32.0))
			if not _yard_pts.has(yc):
				_yard_pts[yc] = []
			_yard_pts[yc].append([p, k, what, ax])
			if not _yard_tile_cells.has(k):
				_yard_tile_cells[k] = []
			_yard_tile_cells[k].append(yc)
			if what <= 1:
				if props_ok:
					_playground_props(placed, rubg if seed_v % 3 == 0 else rub, p, ax, seed_v)
				else:
					_playground(mesh, p, ang, seed_v)
			elif what == 2 and kit.ok and kit.meshes.has("mh/garaj0"):
				# o'z garajlar qatori (358): yonma-yon 3.2 m kataklar, eshiklar uy tomonga, har biri o'z rangida
				var n := 4 + seed_v % 5
				var fd := -ay      # eshiklar yo'l tomonga (mashina kiradigan tomon)
				var gr: Dictionary = graph.nearest_road(p, 60.0, 0)
				if not gr.is_empty() and (Vector2(gr["point"]) - p).dot(ay) > 0.0:
					fd = ay
				var x3 := Vector3(fd.y, 0.0, -fd.x)
				for gi in n:
					var gp := p + ax * (float(gi) - float(n - 1) / 2.0) * 3.2
					var hv: float = kit.hf(seed_v, gi, 358)
					var var_i := 2 if hv < 0.12 else (1 if hv < 0.4 else 0)
					var sy: float = 0.97 + 0.06 * kit.hf(seed_v, gi, 359)
					var df := gp + fd * 2.8
					gb.set_cell(df)
					gb.put("mh/garaj%d" % var_i, Transform3D(Basis(x3, Vector3.UP * sy, x3.cross(Vector3.UP)), Vector3(df.x, 0.0, df.y)),
						GARAJ_COLS[int(kit.hf(seed_v, gi, 360) * GARAJ_COLS.size()) % GARAJ_COLS.size()])
					faces.append_array(_box_faces(gp, ang, 3.2, 5.6, 2.45))
			elif what == 2:
				var n := 4 + seed_v % 5
				for gi in n:
					var gp := p + ax * (float(gi) - float(n - 1) / 2.0) * 3.3
					var gsel := (seed_v + gi * 7) % 7
					if props_ok:
						var gm := "garage_rakushka" if gsel == 6 else ("garage_box_rusty" if gsel % 3 == 0 else "garage_box")
						_put(placed, gm, Props.xf(gp, ax))
					else:
						var gc := Color(0.42, 0.44, 0.42).lerp(Color(0.5, 0.3, 0.2), float(gsel % 4) / 6.0)
						mesh.box_prism(gp, ang, 3.0, 5.5, 0.0, 2.3, gc)
					faces.append_array(_box_faces(gp, ang, 3.0, 5.6, 2.4))
			else:
				if props_ok:
					if seed_v % 2 == 0:
						_put(placed, "trash_enclosure_3", Props.xf(p, ax))
					else:
						mesh.box_prism(p, ang, 6.4, 2.8, 0.0, 0.12, Color(0.62, 0.61, 0.58))
						for ci in 3:
							_put(placed, "trash_eurobin_1100" if ci != 1 else "trash_container_075", Props.xf(p + ax * (float(ci) - 1.0) * 1.9, ax, 0.12))
					faces.append_array(_box_faces(p, ang, 6.0, 2.6, 1.4))
				else:
					mesh.box_prism(p, ang, 6.0, 2.6, 0.0, 0.12, Color(0.6, 0.59, 0.56))
					faces.append_array(_box_faces(p, ang, 6.0, 2.6, 1.35))
			break
	if gb != null and not gb.xf.is_empty():
		kit.emit(gb, node, 320.0)
	node.set_meta("faces", faces)
	if yard_mat == null:
		yard_mat = stop_mat.duplicate()
		yard_mat.cull_mode = BaseMaterial3D.CULL_DISABLED     # yupqa qutilar har tomondan ko'rinsin
	var mi := _add_mesh(node, mesh.commit(), yard_mat, true)
	if mi:
		mi.visibility_range_end = 260.0
	if rubber_mat == null:
		rubber_mat = _rubber("ground_rubber_playground")
		rubber_g_mat = _rubber("ground_rubber_playground_green")
	var ri := _add_mesh(node, rub.commit(), rubber_mat, false)
	if ri:
		ri.visibility_range_end = 260.0
	var rg := _add_mesh(node, rubg.commit(), rubber_g_mat, false)
	if rg:
		rg.visibility_range_end = 260.0
	props.emit(node, placed, 240.0)


func _rubber(nm: String) -> StandardMaterial3D:
	var rm := StandardMaterial3D.new()
	rm.vertex_color_use_as_albedo = true
	rm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rt := TEX + nm + "/" + nm + "_albedo.png"
	if ResourceLoader.exists(rt):
		rm.albedo_texture = load(rt)
		rm.normal_enabled = true
		rm.normal_texture = load(TEX + nm + "/" + nm + "_normal_gl.png")
	rm.uv1_triplanar = true
	rm.uv1_world_triplanar = true
	rm.uv1_scale = Vector3.ONE * 0.3
	rm.roughness = 0.95
	return rm


## Qo'shni plitkalardagi hovli jihozlari ham hisobga olinadi (plitka chegarasida ustma-ust tushmasin).
var _yard_pts := {}
var yard_mat: StandardMaterial3D
var rubber_mat: StandardMaterial3D
var rubber_g_mat: StandardMaterial3D
const Props = preload("res://scripts/osm_props.gd")
var props


func _put(placed: Dictionary, name: String, t: Transform3D) -> void:
	if not placed.has(name):
		placed[name] = []
	placed[name].append(t)


## Bolalar maydonchasi haqiqiy modellardan: rezina qoplama, arg'imchoq, tepalik, qumdon, karusel yoki
## o'rmalovchi ramka, skameykalar va urna. Joylashuv seed bo'yicha o'zgaradi.
func _playground_props(placed: Dictionary, rub: _Mesh, p: Vector2, ax: Vector2, seed_v: int) -> void:
	var ay := Vector2(-ax.y, ax.x)
	var ang := atan2(ax.y, ax.x)
	rub.box_prism(p, ang, 15.0, 11.0, 0.0, 0.06, Color(1, 1, 1))
	var L := func(u: float, v: float) -> Vector2: return p + ax * u + ay * v
	var flip := 1.0 if seed_v % 2 == 0 else -1.0
	_put(placed, "pg_swing_double" if seed_v % 4 != 1 else "pg_swing_cradle", Props.xf(L.call(-4.3 * flip, -2.6), ax, 0.06))
	_put(placed, "pg_slide", Props.xf(L.call(4.2 * flip, -2.4), ax * flip, 0.06))
	_put(placed, "pg_sandbox_mushroom", Props.xf(L.call(-4.0 * flip, 2.8), ax, 0.06))
	var mid: String = ["pg_carousel", "pg_climbing_frame", "pg_arch_ladder", "pg_seesaw", "pg_play_house"][(seed_v / 3) % 5]
	_put(placed, mid, Props.xf(L.call(1.8 * flip, 2.6), ax, 0.06))
	if seed_v % 5 < 2:
		_put(placed, "pg_bars_wall", Props.xf(L.call(0.0, -3.6), ax, 0.06))
	# chetdagi skameykalar maydonchaga qaragan, yonida urna
	for s: float in [-1.0, 1.0]:
		var bp: Vector2 = L.call(6.6 * s, 4.4)
		_put(placed, "bench_soviet_concrete" if seed_v % 2 == 0 else "bench_park_armrest", Props.xf(bp, ax))
		_put(placed, "trash_urn_concrete", Props.xf(bp + ax * 1.4 * s, ax))
	if seed_v % 3 == 1:
		_put(placed, "drying_poles_t", Props.xf(L.call(0.0, -8.5), ax))
	elif seed_v % 3 == 2:
		_put(placed, "pg_carpet_beater", Props.xf(L.call(-2.0, -8.5), ax))
var _yard_tile_cells := {}

func _yard_near(p: Vector2, r: float) -> bool:
	var c := Vector2i(floori(p.x / 32.0), floori(p.y / 32.0))
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			for q in _yard_pts.get(c + Vector2i(dx, dy), []):
				if (q[0] as Vector2).distance_to(p) < r:
					return true
	return false


func _box_faces(c: Vector2, ang: float, L: float, W: float, h: float) -> PackedVector3Array:
	var ax := Vector2(cos(ang), sin(ang)) * L / 2.0
	var ay := Vector2(-sin(ang), cos(ang)) * W / 2.0
	var q := [c - ax - ay, c + ax - ay, c + ax + ay, c - ax + ay]
	var out := PackedVector3Array()
	for i in 4:
		var a: Vector2 = q[i]
		var b: Vector2 = q[(i + 1) % 4]
		var A := Vector3(a.x, 0, a.y); var B := Vector3(b.x, 0, b.y)
		var U := Vector3(0, h, 0)
		out.append_array([A, B, B + U, A, B + U, A + U])
	return out


func _playground(mesh: _Mesh, p: Vector2, ang: float, seed_v: int) -> void:
	var ax := Vector2(cos(ang), sin(ang))
	var ay := Vector2(-ax.y, ax.x)
	var c1: Color = PLAY_COLS[seed_v % 4]
	var c2: Color = PLAY_COLS[(seed_v / 4 + 1) % 4]
	var metal := Color(0.3, 0.32, 0.33)
	# rezina qoplama
	mesh.box_prism(p, ang, 14.0, 10.0, 0.0, 0.2, Color(0.55, 0.3, 0.25) if seed_v % 2 == 0 else Color(0.3, 0.45, 0.35))
	# arg'imchoq: ikki A-ustun, to'sin, ikki o'rindiq
	var s0 := p - ax * 4.0 - ay * 2.0
	for sx in [-1.6, 1.6]:
		for sy in [-0.55, 0.55]:
			mesh.box_prism(s0 + ax * sx + ay * sy, ang, 0.09, 0.09, 0.0, 2.4, c1)
	mesh.box_prism(s0, ang, 3.4, 0.1, 2.35, 2.48, c1)
	for sx in [-0.7, 0.7]:
		mesh.box_prism(s0 + ax * sx, ang, 0.03, 0.03, 0.55, 2.35, metal)
		mesh.box_prism(s0 + ax * sx, ang, 0.5, 0.22, 0.5, 0.56, Color(0.35, 0.22, 0.12))
	# tepalik (slide): zina minorasi + nishab
	var t0 := p + ax * 3.5 - ay * 1.5
	mesh.box_prism(t0, ang, 1.2, 1.2, 0.0, 1.5, c2)
	mesh.box_prism(t0, ang, 1.4, 1.4, 1.5, 1.6, c1)
	for si in 6:
		var f := float(si) / 6.0
		mesh.box_prism(t0 + ay * (0.9 + f * 2.4), ang, 0.6, 0.45, 0.0, 1.45 * (1.0 - f) + 0.05, c2.lightened(0.15))
	# qumdon
	var q0 := p + ay * 2.8
	mesh.box_prism(q0, ang, 3.0, 3.0, 0.0, 0.45, Color(0.55, 0.42, 0.28))
	mesh.box_prism(q0, ang, 2.6, 2.6, 0.0, 0.4, Color(0.86, 0.78, 0.58))
	# o'rindiqlar
	for bx in [-5.0, 5.0]:
		mesh.box_prism(p + ax * bx + ay * 4.0, ang, 1.8, 0.45, 0.42, 0.48, Color(0.5, 0.36, 0.22))
		mesh.box_prism(p + ax * bx + ay * 4.0, ang, 1.6, 0.35, 0.0, 0.42, metal)


# ============================================================ daraxtlar

var _ao_mesh: PlaneMesh
var _ao_mat: StandardMaterial3D

## Yumshoq AO dog'i: markazi to'q, chetiga silliq o'tadi; ko'paytirish (MUL) bilan ostidagi yerni qoraytiradi.
func ao_blob_mesh() -> PlaneMesh:
	if _ao_mesh == null:
		_ao_mesh = PlaneMesh.new()
		_ao_mesh.size = Vector2(2, 2)
	return _ao_mesh

func ao_blob_mat() -> StandardMaterial3D:
	if _ao_mat == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var d := Vector2(x - 31.5, y - 31.5).length() / 31.5
				# markazda 45% qoralik, chetga silliq yo'qoladi (MUL aralashuvi GL Compatibility da qora kvadrat beradi)
				var v := 0.45 * (1.0 - smoothstep(0.0, 1.0, clampf(d, 0.0, 1.0)))
				img.set_pixel(x, y, Color(0.02, 0.025, 0.02, v))
		img.generate_mipmaps()
		_ao_mat = StandardMaterial3D.new()
		_ao_mat.albedo_texture = ImageTexture.create_from_image(img)
		_ao_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ao_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ao_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_ao_mat.render_priority = -1
	return _ao_mat


func _tile_trees(node: Node3D, k: String, td: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash(k)
	var pts: Array[Vector2] = []
	var kinds: Array[int] = []     # TreeKit.SPECIES indeksi: 0 chinor, 1 tut, 2 terak, 3 akatsiya, 4 archa, 5 o'rik, 6 qayrag'och, 7 yong'oq
	var washed: Array[bool] = []   # ko'cha daraxti: tanasi pastdan oqlangan
	var ages: Dictionary = {}      # pts indeksi -> o'lcham ko'paytmasi (yosh daraxt / qari daraxt)
	var bushes: Array[Vector2] = []
	# OSM dagi daraxtlar
	var tr := P(doc["trees"])
	var c := tile_center(k)
	for p in tr:
		if absf(p.x - c.x) <= TILE / 2.0 and absf(p.y - c.y) <= TILE / 2.0:
			pts.append(p); kinds.append([0, 1, 3, 6, 6, 7][r.randi() % 6]); washed.append(false)
			ages[pts.size() - 1] = r.randf_range(0.6, 1.35)
	# ko'cha bo'yidagi chinorlar va teraklar (Toshkent ko'chalari soyali)
	# devor bor kataklar (4 m): butalar devor ichidan chiqmasin
	var wall_cells := {}
	for li in td.get("l", []):
		var wl: Dictionary = doc["lines"][li]
		if wl["k"] != "mwall" and wl["k"] != "wall" and wl["k"] != "fence":
			continue
		var wr := P(wl["pts"])
		for wi in wr.size() - 1:
			var wn := maxi(1, ceili(wr[wi].distance_to(wr[wi + 1]) / 2.0))
			for t in wn + 1:
				var wp := wr[wi].lerp(wr[wi + 1], float(t) / wn)
				wall_cells[Vector2i(floori(wp.x / 4.0), floori(wp.y / 4.0))] = true
	for ei in td.get("e", []):
		var e: int = ei
		var rank: int = graph.e_rank[e]
		if _is_old_lane(e):
			# eski shahar: ariq bo'yida tut va o'rik (tanasi oqlangan), devor tomonda
			var ol: float = graph.e_len[e]
			var ocut: Vector2 = graph.e_cut[e]
			var osd := 1.0 if (e % 2) == 0 else -1.0
			var od := ocut.x + r.randf_range(2.0, 6.0)
			while od < ol - ocut.y - 2.0:
				var osp: Array = RoadGraph.sample(graph.e_pts[e], od)
				var oq: Vector2 = osp[0]
				if tile_key(oq) == k and r.randf() < 0.75:
					var odir: Vector2 = osp[1]
					pts.append(oq + Vector2(-odir.y, odir.x) * osd * (graph.carriage_width(e) / 2.0 + 1.75))
					var ok := r.randf()
					kinds.append(1 if ok < 0.55 else (5 if ok < 0.8 else 6)); washed.append(true)
					ages[pts.size() - 1] = r.randf_range(0.65, 1.3)
				od += r.randf_range(7.0, 11.0)
			continue
		if rank < 1 or rank > 5:
			continue
		# ariq bo'yidagi qator (27): ariq tashqi labidan 0.7 m da, ko'chada bitta tur (mahallada tut, katta
		# ko'chada chinor), tut zichroq ekiladi; ba'zan bo'sh joy yoki o'rniga ekilgan yosh ko'chat, ba'zan qari daraxt.
		var acls := road_cls(e)
		var ariq_sides: Array = []
		if acls >= 3 and acls <= 5 and graph.e_sw[e] > 0.0 and SHX.has_point(graph.e_pts[e][0]):
			ariq_sides = [1.0 if (e % 2) == 0 else -1.0] if acls == 3 else [1.0, -1.0]
			var hr := absi(hash(e * 31 + 7)) % 100
			var a_sp: int
			if acls == 3:
				a_sp = 1 if hr < 45 else (6 if hr < 65 else (0 if hr < 85 else 5))
			elif acls == 4:
				a_sp = 0 if hr < 40 else (6 if hr < 60 else (1 if hr < 85 else 3))
			else:
				a_sp = 0 if hr < 85 else 1
			var a_step := 6.0 if a_sp == 1 else (5.0 if a_sp == 5 else 9.0)
			var a_off: float = graph.carriage_width(e) / 2.0 + graph.e_sw[e] + 0.15 + 0.5 + 0.7
			var aL: float = graph.e_len[e]
			var acut: Vector2 = graph.e_cut[e]
			for sd: float in ariq_sides:
				var ad := acut.x + 4.0 + r.randf() * a_step
				while ad < aL - acut.y - 4.0:
					var asp: Array = RoadGraph.sample(graph.e_pts[e], ad)
					var aq: Vector2 = asp[0]
					var adir: Vector2 = asp[1]
					var gap := r.randf()
					if tile_key(aq) == k and gap > 0.08:
						pts.append(aq + Vector2(-adir.y, adir.x) * sd * (a_off + r.randf_range(-0.15, 0.35)) + adir * r.randf_range(-0.6, 0.6))
						var odd := r.randf() < 0.12
						kinds.append(([0, 1, 3, 5, 6][r.randi() % 5]) if odd else a_sp); washed.append(true)
						if gap < 0.2:
							ages[pts.size() - 1] = r.randf_range(0.45, 0.65)   # o'rniga ekilgan yosh ko'chat
						elif gap > 0.93:
							ages[pts.size() - 1] = r.randf_range(1.2, 1.4)     # qari daraxt
					ad += a_step * r.randf_range(0.8, 1.25)
		var line: PackedVector2Array = graph.e_pts[e]
		var L: float = graph.e_len[e]
		var cut: Vector2 = graph.e_cut[e]
		var cw: float = graph.carriage_width(e)
		var sw: float = graph.e_sw[e]
		var md: float = graph.e_med[e]
		var step := 7.5 if rank <= 3 else 10.0
		var d := cut.x + 6.0 + r.randf() * 4.0
		var poplar := (e % 5) == 0 and rank >= 3
		# bir ko'chada bir xil tur qatori (Toshkentda ko'cha bo'ylab bir tur ekilgan): katta ko'chada chinor
		var row_sp: int = 2 if poplar else (0 if rank <= 2 else [0, 3, 0, 6, 6][e % 5])   # tut toji past: ko'chaga emas, hovliga
		while d < L - cut.y - 6.0:
			var sp: Array = RoadGraph.sample(line, d)
			var q: Vector2 = sp[0]
			if tile_key(q) == k:
				var dir: Vector2 = sp[1]
				var rt := Vector2(-dir.y, dir.x)
				var off := cw / 2.0 + maxf(sw, 2.0) + 1.2
				for side in [-1.0, 1.0]:
					if r.randf() < 0.92 and not ariq_sides.has(side):
						pts.append(q + rt * off * side + dir * r.randf_range(-1.0, 1.0))
						kinds.append(row_sp); washed.append(true)
					# katta ko'chalarda ikkinchi qator chinorlar (Toshkent ko'chalari soyali xiyobon)
					if rank <= 2 and r.randf() < 0.7:
						pts.append(q + rt * (off + 5.5) * side + dir * (step * 0.5 + r.randf_range(-1.0, 1.0)))
						kinds.append(0 if r.randf() < 0.7 else 3); washed.append(true)
					# trotuar bo'yidagi butalar (qirqilgan to'siq)
					if rank <= 4:
						for bq in 3:
							if r.randf() < 0.8:
								var bp: Vector2 = q + rt * (cw / 2.0 + sw + 0.9) * side + dir * (bq * step / 3.0 + r.randf_range(-0.5, 0.5))
								var bc := Vector2i(floori(bp.x / 4.0), floori(bp.y / 4.0))
								var near_wall := false
								for ox in [-1, 0, 1]:
									for oz in [-1, 0, 1]:
										if wall_cells.has(bc + Vector2i(ox, oz)):
											near_wall = true
								if not near_wall:
									bushes.append(bp)
				if md >= 3.0 and r.randf() < 0.7:
					pts.append(q); kinds.append(2 if rank >= 4 and (e % 3 == 0) else 0); washed.append(true)
			d += step + r.randf_range(-2.0, 3.0)
	# parklar: zichroq
	for ai in td.get("a", []):
		var a: Dictionary = doc["areas"][ai]
		if a["k"] != "park" and a["k"] != "cemetery" and a["k"] != "campus" and a["k"] != "island":
			continue
		var poly := P(a["pts"])
		var dens := 1.0 / (90.0 if a["k"] == "park" else (70.0 if a["k"] == "island" else 220.0))
		var n := int(TILE * TILE * dens)
		for i in n:
			var p := c + Vector2(r.randf_range(-TILE / 2.0, TILE / 2.0), r.randf_range(-TILE / 2.0, TILE / 2.0))
			if Geometry2D.is_point_in_polygon(p, poly):
				var pk := r.randf()
				pts.append(p); kinds.append(0 if pk < 0.3 else (3 if pk < 0.45 else (4 if pk < 0.6 else (6 if pk < 0.75 else (1 if pk < 0.88 else (7 if pk < 0.93 else 2)))))); washed.append(false)
				ages[pts.size() - 1] = r.randf_range(0.55, 1.4)   # parkda yosh ko'chatdan qari daraxtgacha
	# hovlilar: turar-joy dahalari ichida binolar va ko'chalar orasida daraxtlar (Chilonzor hovlilari)
	var rects: Array = []
	for bi in td.get("b", []):
		rects.append(doc["buildings"][bi][6])
	for ai in td.get("a", []):
		var a: Dictionary = doc["areas"][ai]
		if a["k"] != "residential":
			continue
		var poly := P(a["pts"])
		var n := int(TILE * TILE / 260.0)
		for i in n:
			var p := c + Vector2(r.randf_range(-TILE / 2.0, TILE / 2.0), r.randf_range(-TILE / 2.0, TILE / 2.0))
			if not Geometry2D.is_point_in_polygon(p, poly):
				continue
			if _in_obbs(p, rects, 3.0):
				continue
			var nr: Dictionary = graph.nearest_road(p, 14.0)
			if not nr.is_empty() and absf(float(nr["off"])) < graph.carriage_width(nr["edge"]) / 2.0 + graph.e_sw[nr["edge"]] + 2.5:
				continue
			var yk := r.randf()
			pts.append(p); kinds.append(5 if yk < 0.3 else (1 if yk < 0.5 else (7 if yk < 0.62 else (3 if yk < 0.76 else (6 if yk < 0.86 else (0 if yk < 0.94 else 2)))))); washed.append(yk < 0.5)
			ages[pts.size() - 1] = r.randf_range(0.6, 1.3)
	_tile_bushes(node, bushes, rects, r)
	var forced := pts.size()     # pts from here on: landmark garden trees, kept even inside clear zones
	for te in tree_extra:
		var tp: Vector2 = te[0]
		if absf(tp.x - c.x) <= TILE / 2.0 and absf(tp.y - c.y) <= TILE / 2.0:
			pts.append(tp); kinds.append(int(te[1])); washed.append(false)
			ages[pts.size() - 1] = r.randf_range(0.75, 1.2)
	if pts.is_empty():
		return
	# binolar ichidagi daraxtlarni olib tashlash (OSM daraxtlari bundan mustasno emas)
	# Har tur uchun shu katakda bitta variant (draw call kam), xilma-xillik: o'lcham, burilish, og'ish, rang.
	var ao_x: Array = []
	var trees_out: Array[Vector2] = []
	var groups := {}   # tur -> [[Transform3D], [Color custom]]
	for i in pts.size():
		var p := pts[i]
		var s := r.randf_range(0.82, 1.22) * float(ages.get(i, 1.0))
		var kd := kinds[i]
		if i < forced and (_tree_blocked(p) or _tree_on_road(p) or _in_obbs(p, rects, 1.5)):
			continue
		var tilt := Vector3(r.randf_range(-1, 1), 0, r.randf_range(-1, 1)).normalized()
		var bs := Basis(Vector3.UP, r.randf() * TAU)
		if tilt.length() > 0.1:
			bs = Basis(tilt.cross(Vector3.UP).normalized(), r.randf_range(0.0, 0.05)) * bs
		var xf := Transform3D(bs * Basis.from_scale(Vector3(s, s * r.randf_range(0.92, 1.1), s)), Vector3(p.x, Y_ROAD - 0.05, p.y))
		if not groups.has(kd):
			groups[kd] = [[], [], []]
		groups[kd][0].append(xf)
		groups[kd][2].append(p)
		groups[kd][1].append(Color(1.0 if washed[i] else 0.0, r.randf_range(-1.0, 1.0), r.randf_range(0.86, 1.12), 1.0))
		trees_out.append(p)
		# daraxt ostida yumshoq AO dog'i (past sifatda ham, SSAO bo'lmasa ham daraxt yerga "o'tiradi")
		var gy := Y_WALK + 0.012 if _tree_on_road(p, true) else Y_ROAD + 0.004
		var ar := 3.4 * s * (0.55 if kd == 2 else 1.0)
		ao_x.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(ar, 1.0, ar)), Vector3(p.x, gy, p.y)))
	node.set_meta("trees", trees_out)
	_mm(node, ao_x, ao_blob_mesh(), ao_blob_mat())
	# LOD lar katakchalarda: yaqin (to'liq, soyali) 32 m, o'rta 64 m, uzoq butun katak. Ko'rinish masofasi
	# MultiMesh markazidan o'lchanadi, shuning uchun yaqin daraxtlar kichik guruhlarda bo'lishi kerak.
	for kd in groups:
		var sp: String = TreeKit.SPECIES[kd]
		var variant := absi(hash(k + sp)) % TreeKit.VARIANTS
		var g: Array = groups[kd]
		for lod in 3:
			var cs: float = TREE_CELL[lod]
			var cells := {}
			for i in g[0].size():
				var q: Vector2 = g[2][i]
				var ck := Vector2i(floori(q.x / cs), floori(q.y / cs))
				if not cells.has(ck):
					cells[ck] = []
				cells[ck].append(i)
			for ck in cells:
				var ids: Array = cells[ck]
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_custom_data = true
				mm.use_colors = true     # GL compat: rangsiz MultiMesh da COLOR = 0 bo'lardi (barg AO va fasl tasodifi yo'qolardi)
				mm.mesh = TreeKit.mesh(sp, variant, lod)
				mm.instance_count = ids.size()
				for j in ids.size():
					mm.set_instance_color(j, Color.WHITE)
					mm.set_instance_transform(j, _th(g[0][ids[j]]))
					mm.set_instance_custom_data(j, g[1][ids[j]])
				var mi := MultiMeshInstance3D.new()
				mi.multimesh = mm
				var r0: float = [0.0, TREE_NEAR, TREE_MID][lod]
				var r1: float = [TREE_NEAR, TREE_MID, TREE_FAR][lod]
				if lod > 0:
					mi.visibility_range_begin = r0
					mi.visibility_range_begin_margin = 10.0
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visibility_range_end = r1
				mi.visibility_range_end_margin = 10.0 if lod < 2 else 40.0
				mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
				node.add_child(mi)


var stop_mat: StandardMaterial3D
var stop_glass: StandardMaterial3D
## Avtobus bekati soyabonlari va metro kirish pavilyonlari (OSM bus_stop / subway_entrance nuqtalari) (8, 9).
func _tile_stops(node: Node3D, k: String) -> void:
	if stop_mat == null:
		return
	var frame := _Mesh.new()
	var glass := _Mesh.new()
	for st in doc["stations"]:
		var kind: String = st["kind"]
		if kind != "bus" and kind != "metro_entrance":
			continue
		var p := Vector2(st["p"][0], st["p"][1])
		if tile_key(p) != k:
			continue
		var nr: Dictionary = graph.nearest_road(p, 30.0, 1)
		if nr.is_empty():
			continue
		var e: int = nr["edge"]
		var d: Vector2 = nr["dir"]
		var side := 1.0 if float(nr["off"]) >= 0.0 else -1.0
		var rt := Vector2(-d.y, d.x) * side
		var cw: float = graph.carriage_width(e)
		var sw: float = graph.e_sw[e]
		var ang := atan2(d.y, d.x)
		if kind == "bus":
			var c: Vector2 = nr["point"] + rt * (cw / 2.0 + maxf(sw, 2.5) * 0.65 + 0.4)
			if _tree_on_road(c, false, e):
				continue
			# o'zimiz yasagan bekat (street_kit): old tomoni yo'lga; yo'nalish raqamlari joyga bog'liq
			var rs := absi(hash(st["name"]) + int(p.x) * 7)
			var routes := "%d  %d\n%d" % [3 + rs % 140, 3 + (rs / 140) % 140, 3 + (rs / 19600) % 140]
			var bk := StreetKit.bus_stop(String(st.get("name", "")), routes)
			var fz := -rt
			bk.transform = Transform3D(Basis(Vector3(fz.y, 0, -fz.x), Vector3.UP, Vector3(fz.x, 0, fz.y)), Vector3(c.x, Y_WALK, c.y) + Vector3(rt.x, 0, rt.y) * 0.3)
			node.add_child(bk)
			continue
			var back := c + rt * 0.75
			var steel := Color(0.32, 0.36, 0.4)
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					frame.box_prism(c + d * sx * 2.6 + rt * sy * 0.7, ang, 0.1, 0.1, 0.0, 2.5, steel)
			frame.box_prism(c, ang, 5.6, 1.9, 2.5, 2.62, Color(0.16, 0.36, 0.62))      # tom
			frame.box_prism(c + rt * 0.2, ang, 3.6, 0.42, 0.45, 0.52, Color(0.55, 0.42, 0.3))   # o'rindiq
			frame.box_prism(c + d * 3.3 + rt * 0.9, ang, 0.08, 0.08, 0.0, 2.9, steel)        # belgi ustuni
			frame.box_prism(c + d * 3.3 + rt * 0.9 + Vector2(0, 0), ang, 0.06, 0.6, 2.3, 2.9, Color(0.1, 0.45, 0.85))
			glass.box_prism(back, ang, 5.2, 0.04, 0.3, 2.4, Color(0.75, 0.85, 0.9))
			glass.box_prism(c + d * 2.6, ang, 0.04, 1.3, 0.3, 2.4, Color(0.75, 0.85, 0.9))
		else:
			var c: Vector2 = nr["point"] + rt * (cw / 2.0 + maxf(sw, 3.0) + 3.5)
			frame.box_prism(c, ang, 5.0, 4.0, 0.0, 3.0, Color(0.82, 0.8, 0.76))
			frame.box_prism(c, ang, 5.6, 4.6, 3.0, 3.35, Color(0.18, 0.3, 0.55))
			glass.box_prism(c - rt * 2.02, ang, 2.6, 0.06, 0.1, 2.5, Color(0.5, 0.6, 0.7))
			var lb := Label3D.new()
			lb.text = "M"
			lb.font_size = 160
			lb.pixel_size = 0.01
			lb.modulate = Color(0.1, 0.5, 0.95)
			lb.outline_size = 0
			lb.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
			lb.position = Vector3(c.x, 4.3, c.y)
			lb.visibility_range_end = 250.0
			node.add_child(lb)
	var mi := _add_mesh(node, frame.commit(), stop_mat, true)
	if mi:
		mi.visibility_range_end = 400.0
	var gi := _add_mesh(node, glass.commit(), stop_glass, false)
	if gi:
		gi.visibility_range_end = 250.0


var wall_mat: ShaderMaterial
var fence_mat: StandardMaterial3D
const WALL_COLS := [Color(0.9, 0.87, 0.8), Color(0.86, 0.8, 0.68), Color(0.72, 0.5, 0.38), Color(0.78, 0.82, 0.84),
	Color(0.88, 0.78, 0.56), Color(0.8, 0.8, 0.76), Color(0.62, 0.6, 0.56)]
const GATE_COLS := [Color(0.16, 0.36, 0.3), Color(0.2, 0.3, 0.5), Color(0.42, 0.42, 0.44), Color(0.45, 0.22, 0.16), Color(0.55, 0.5, 0.3)]

## Devor yuzasi uchun yengil dog'li tekstura (suvoq).
func _wall_noise_tex() -> ImageTexture:
	var img := Image.create(64, 64, true, Image.FORMAT_RGB8)
	var nz := FastNoiseLite.new()
	nz.frequency = 0.09
	for y in 64:
		for x in 64:
			var v := 0.86 + nz.get_noise_2d(x, y) * 0.12 + (0.06 if y > 52 else 0.0) * -1.0
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


var _mfence_mat: StandardMaterial3D

var _stop_grid := {}

## Bekat yaqinmi (64 m katakli to'r, birinchi chaqiruvda quriladi).
func _near_stop(p: Vector2, r: float) -> bool:
	if _stop_grid.is_empty():
		_stop_grid[Vector2i(1 << 30, 0)] = []
		for q in bus_stops:
			var q2: Vector2 = q
			var kk := Vector2i(floori(q2.x / 64.0), floori(q2.y / 64.0))
			if not _stop_grid.has(kk):
				_stop_grid[kk] = []
			(_stop_grid[kk] as Array).append(q2)
	var c := Vector2i(floori(p.x / 64.0), floori(p.y / 64.0))
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			for q in _stop_grid.get(c + Vector2i(dx, dy), []):
				if (q as Vector2).distance_to(p) < r:
					return true
	return false

## Prospekt o'rtasidagi past panjara (Toshkentdagidek): yashil chiviqlar, har 2 m da oq ustun, tepasi oq quvur.
func _median_fence_mat() -> StandardMaterial3D:
	if _mfence_mat:
		return _mfence_mat
	var img := Image.create(128, 64, true, Image.FORMAT_RGBA8)
	var green := Color(0.16, 0.42, 0.24)
	var white := Color(0.88, 0.88, 0.84)
	for y in 64:
		for x in 128:
			var c := Color(0, 0, 0, 0)
			if (x % 9) < 2 and y > 4 and y < 58:
				c = green
			if (y > 24 and y < 28) or (y > 52 and y < 56):
				c = green.darkened(0.1)
			if y <= 4:
				c = white
			if x < 5 or y >= 58:
				c = white
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var s := StandardMaterial3D.new()
	s.albedo_texture = ImageTexture.create_from_image(img)
	s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	s.alpha_scissor_threshold = 0.5
	s.cull_mode = BaseMaterial3D.CULL_DISABLED
	s.uv1_scale = Vector3(0.5, 1.0, 1.0)
	s.metallic = 0.3
	s.roughness = 0.5
	_mfence_mat = s
	return s


## Panjara: vertikal temir chiviqlar (alfa), 1 m = 1 UV.
func _fence_tex() -> ImageTexture:
	var img := Image.create(64, 64, true, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var bar := (x % 8) < 2
			var rail := y < 3 or y > 60 or (y > 29 and y < 33)
			img.set_pixel(x, y, Color(0.22, 0.24, 0.23, 1.0) if bar or rail else Color(0, 0, 0, 0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Hovli devorlari, darvozalar va panjaralar (build_city.py: mwall/wall/fence chiziqlari).
var verge_mat: ShaderMaterial
var plank_mesh: BoxMesh
## Eski shahar tor ko'chalari (road_graph OLD_CITY, trotuarsiz): qatnov qismidan devorgacha shibbalangan
## Shayxontohur tumani (Taxtapul, Hazrati Imom, Chorsu, maqbaralar): yo'l turlari shu yerda alohida ko'rinadi.
const SHX := Rect2(900.0, 500.0, 3800.0, 3200.0)
var _cls_cache := PackedInt32Array()

## Yo'l turi (shader UV2.y mingliklari): 0 umumiy (tumandan tashqari), 1 hovli yo'li, 2 tor ko'cha eski asfalt,
## 3 mahalla ko'chasi, 4 o'rta ko'cha, 5 katta prospekt, 6 beton plitali tor ko'cha, 7 tosh yo'l.
func road_cls(e: int) -> int:
	if _cls_cache.size() != graph.edge_count():
		_cls_cache.resize(graph.edge_count())
		_cls_cache.fill(-1)
	if _cls_cache[e] >= 0:
		return _cls_cache[e]
	var c := 0
	var p: Vector2 = graph.e_pts[e][0]
	var sf: String = graph.e_sf[e] if e < graph.e_sf.size() else ""
	if SHX.has_point(p) and sf != "":
		# OSM da qoplama yozilgan bo'lsa o'shani olamiz (haqiqiy ko'cha qanday bo'lsa shunday)
		if sf in ["unpaved", "dirt", "ground", "gravel", "compacted", "fine_gravel", "earth", "mud", "sand", "pebblestone", "grass"]:
			c = 1
		elif sf in ["paving_stones", "sett", "cobblestone", "unhewn_cobblestone", "bricks", "stone", "paving_stones:30"]:
			c = 7
		elif sf.begins_with("concrete"):
			c = 6
		elif sf == "asphalt":
			c = 2 if graph.e_rank[e] <= 0 else 0   # o'rta/katta ko'cha turi pastda darajasidan olinadi
	if c != 0:
		_cls_cache[e] = c
		return c
	if SHX.has_point(p):
		var rank: int = graph.e_rank[e]
		var h := (e * 2654435761) % 100
		if rank >= 4:
			c = 5
		elif rank >= 2:
			c = 4
		elif rank == 1:
			c = 3
		elif _is_old_lane(e) or graph.e_sw[e] == 0.0:
			# nomsiz = hovli/xizmat yo'li: yarmi tuproq-shag'al (5); nomli tor ko'cha: eski asfalt, beton plita yoki tosh (4, 45)
			if graph.e_name[e] == "":
				# tuproq faqat mahalla tor ko'chasida; ko'p qavatli uylar hovlisidagi xizmat yo'llari asfalt (Chorsu)
				c = 2   # tuproq faqat OSM surface=unpaved/dirt bo'lsa (yuqorida): Yandexda Sebzor torlari ham asfalt
			else:
				c = 2   # plita/tosh faqat OSM surface yozilgan bo'lsa (yuqorida); tasodifiy qoplama Yandexdagi asfaltga mos emas
	_cls_cache[e] = c
	return c


## Chorraha asfalti: ko'p tarmog'i qaysi turda bo'lsa o'sha (teng bo'lsa eng katta ko'chaniki). Faqat eng kattasini
## olganda 3 ta o'rta ko'cha + 1 prospekt chorrahasi prospekt rangida chiqib, ko'cha uchlaridan och yamoq bo'lardi.
func _junction_cls(n: int) -> int:
	var cnt := {}
	var top := {}
	for e in graph.node_edges[n]:
		var r: int = graph.e_rank[e]
		var c := road_cls(e)
		cnt[c] = int(cnt.get(c, 0)) + (1 if r >= 2 else 0) * 10 + 1   # hovli/xizmat yo'llari faqat teng holatda hisob
		top[c] = maxi(int(top.get(c, -1)), r)
	var bc := 0
	var bk := -1
	for c in cnt:
		var k: int = int(cnt[c]) * 100 + int(top[c])
		if k > bk:
			bk = k
			bc = c
	return bc


## Ariq suvi va tubi (master 131, 132). Suv sathi fasl bo'yicha: bahor to'la, yoz o'rtacha, kuz quruq,
## qish sayoz va muzlagan. Tubda loyqa, xazon barglar (kuzda ko'p), plastik idish/qog'oz parchalari,
## oqim bo'ylab cho'zilgan suv o'ti. UV.x ko'ndalang (0..eni), UV.y oqim bo'ylab metr.
const ARIQ_SEASON := {
	"Bahor": {"fill": 1.0, "ice": 0.0, "leaves": 0.18, "algae": 0.65},
	"Yoz": {"fill": 0.55, "ice": 0.0, "leaves": 0.22, "algae": 1.0},
	"Kuz": {"fill": 0.0, "ice": 0.0, "leaves": 1.0, "algae": 0.25},
	"Qish": {"fill": 0.3, "ice": 1.0, "leaves": 0.5, "algae": 0.1},
}
const ARIQ_COMMON := """
float ah(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float an(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(ah(i), ah(i + vec2(1, 0)), f.x), mix(ah(i + vec2(0, 1)), ah(i + vec2(1, 1)), f.x), f.y); }
"""

func _ariq_mats() -> void:
	if ariq_water_mat != null:
		return
	var ws := Shader.new()
	ws.code = """shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_opaque;
uniform float fill = 0.6;
uniform float ice = 0.0;
varying vec3 wp;
""" + ARIQ_COMMON + """
void vertex() {
	VERTEX.y += mix(-0.018, 0.09, fill);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	if (fill < 0.02) { discard; }
	float t = TIME * (0.5 + 0.9 * fill) * (1.0 - ice);
	// dunyo koordinatasida: burilishda lenta UV si cho'zilib, och pona dog'lar = surtilgan bo'yoq (xato ovchisi d02/d03)
	vec2 q = wp.xz * 2.4 + vec2(0.0, -t * 1.6);
	float e = 0.06;
	float h0 = an(q) + 0.5 * an(q * 2.3 + vec2(7.0, -t));
	float hx = an(q + vec2(e, 0)) + 0.5 * an((q + vec2(e, 0)) * 2.3 + vec2(7.0, -t));
	float hy = an(q + vec2(0, e)) + 0.5 * an((q + vec2(0, e)) * 2.3 + vec2(7.0, -t));
	float amp = mix(0.12, 0.04, ice);
	vec3 wn = normalize(vec3(-(hx - h0) / e * amp, 1.0, -(hy - h0) / e * amp));
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	// loyqa: kanal suvi kabi sutli yashil, osmonni oyna kabi aks ettirmaydi
	vec3 murk = mix(vec3(0.17, 0.19, 0.14), vec3(0.23, 0.23, 0.17), an(wp.xz * 0.4));
	// ko'pik: oqim chetlarida va mayda uyurmalarda
	float edge = smoothstep(0.08, 0.0, min(UV.x, abs(UV.x - 0.36)));
	// chetdagi uzluksiz ko'pik chizig'i surtilgan oq bo'yoqdek ko'rinardi (xato ovchisi d02): faqat siyrak dog'lar
	float foam = smoothstep(0.82, 0.96, an(wp.xz * 13.0 + vec2(0.0, -t * 2.5)) + edge * 0.08) * 0.45 * (1.0 - ice) * fill;
	vec3 icec = mix(vec3(0.5, 0.56, 0.58), vec3(0.72, 0.76, 0.78), an(wp.xz * 3.0));
	ALBEDO = mix(mix(murk, vec3(0.75, 0.74, 0.68), foam), icec, ice);
	ROUGHNESS = mix(0.34, 0.4, ice);
	SPECULAR = 0.07;     // past burchakda osmon aksi butun ariqni och yashil-kulrang qilardi
	ALPHA = mix(mix(0.62, 0.88, fill), 0.78, ice);
}
"""
	ariq_water_mat = ShaderMaterial.new()
	ariq_water_mat.shader = ws
	var bs := Shader.new()
	bs.code = """shader_type spatial;
render_mode cull_disabled;
uniform float fill = 0.6;
uniform float leaves = 0.2;
uniform float algae = 0.6;
varying vec3 wp;
""" + ARIQ_COMMON + """
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 u = vec2(UV.x, UV.y);
	float sk = an(wp.xz * 1.7) * 0.6 + an(wp.xz * 7.0) * 0.4;
	vec3 c = mix(vec3(0.42, 0.39, 0.34), vec3(0.54, 0.5, 0.43), sk);     // loyqa + beton
	// suv bor joyda loy qorayadi, quruq ariqda yorilgan och loyqa
	float dry = 1.0 - smoothstep(0.0, 0.15, fill);
	float crack = smoothstep(0.03, 0.0, abs(an(wp.xz * 9.0) - 0.5)) * dry;
	c = mix(c * 0.62, mix(c * 1.12, vec3(0.5, 0.46, 0.38), 0.3), dry);
	c *= 1.0 - crack * 0.22;
	float rough = mix(0.5, 1.0, dry);
	// suv o'ti: oqim bo'ylab cho'zilgan yashil iplar (o'rtada ko'p)
	float ctr = 1.0 - smoothstep(0.05, 0.18, abs(UV.x - 0.18));
	float al = an(vec2(UV.x * 26.0, UV.y * 5.0)) * an(wp.xz * 0.35 + 3.1);     // 1.3 = metrlab cho'zilgan yashil tasma
	float am = smoothstep(0.32, 0.5, al) * algae * (0.4 + 0.6 * ctr);
	vec3 alc = mix(vec3(0.13, 0.25, 0.08), vec3(0.3, 0.33, 0.12), an(wp.xz * 5.0));
	alc = mix(alc, vec3(0.35, 0.3, 0.2), dry);   // qurigan suv o'ti jigarrang
	c = mix(c, alc, am);
	// xazon barglar: 0.12 m katakchalarda tasodifiy aylangan bargcha
	vec2 g = vec2(UV.x * 8.0, UV.y * 8.0);
	vec2 gi = floor(g);
	float lh = ah(gi + floor(wp.xz * 0.05) * 17.0);
	if (lh < leaves * 0.55) {
		vec2 f = fract(g) - 0.5;
		float a = ah(gi * 1.7) * 6.283;
		vec2 r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * f;
		float leaf = 1.0 - smoothstep(0.85, 1.0, (r.x * r.x) / 0.09 + (r.y * r.y) / 0.025);
		float vein = smoothstep(0.02, 0.0, abs(r.y)) * step(abs(r.x), 0.25);
		float k = ah(gi + 5.0);
		vec3 lc = k < 0.4 ? vec3(0.62, 0.38, 0.1) : (k < 0.7 ? vec3(0.55, 0.47, 0.15) : vec3(0.36, 0.22, 0.1));
		lc = mix(lc, lc * 0.55, 1.0 - dry);   // ho'l barg to'qroq
		c = mix(c, lc * (1.0 - vein * 0.3), leaf);
		rough = mix(rough, 0.7, leaf);
	}
	// axlat: siyrak plastik idish, qog'oz, qopqoq (0.4 m katak)
	vec2 tg = vec2(UV.x * 2.5, UV.y * 2.5);
	vec2 ti = floor(tg);
	float th = ah(ti * 3.1 + floor(wp.xz * 0.03) * 11.0);
	if (th > 0.965) {
		vec2 f = fract(tg) - 0.5;
		float a = ah(ti) * 6.283;
		vec2 r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * f;
		float k = ah(ti + 9.0);
		float m = k < 0.45 ? step(abs(r.x), 0.2) * step(abs(r.y), 0.07)       // butilka
			: (k < 0.8 ? step(abs(r.x), 0.12) * step(abs(r.y), 0.1)          // qog'oz
			: 1.0 - step(0.05, length(r)));                                     // qopqoq
		vec3 tc = k < 0.45 ? vec3(0.55, 0.72, 0.78) : (k < 0.8 ? vec3(0.8, 0.78, 0.72) : vec3(0.75, 0.2, 0.12));
		c = mix(c, tc, m);
		rough = mix(rough, 0.3, m);
	}
	ALBEDO = c;
	ROUGHNESS = rough;
}
"""
	ariq_bed_mat = ShaderMaterial.new()
	ariq_bed_mat.shader = bs
	set_ariq_season("Yoz")


## Fasl almashganda (world_life._update_season) chaqiriladi.
func set_ariq_season(s: String) -> void:
	var a: Dictionary = ARIQ_SEASON.get(s, ARIQ_SEASON["Yoz"])
	if ariq_water_mat == null:
		return
	ariq_water_mat.set_shader_parameter("fill", a["fill"])
	ariq_water_mat.set_shader_parameter("ice", a["ice"])
	ariq_bed_mat.set_shader_parameter("fill", a["fill"])
	ariq_bed_mat.set_shader_parameter("leaves", a["leaves"])
	ariq_bed_mat.set_shader_parameter("algae", a["algae"])


## tuproq chekka, bir tomonda beton labli ariq (suvi oqadi), ariq ustida taxta ko'prikchalar (33, 31).
func _is_old_lane(e: int) -> bool:
	return graph.e_rank[e] == 0 and graph.e_sw[e] == 0.0 and absf(graph.e_lw[e] - 2.45) < 0.01

func _tile_old_lanes(node: Node3D, k: String, td: Dictionary) -> void:
	if verge_mat == null:
		verge_mat = _ground_mat(0.92, 0.9, Color(1.03, 0.97, 0.88))
		plank_mesh = BoxMesh.new()
		plank_mesh.size = Vector3(1.0, 0.07, 1.5)
	var apron := _Mesh.new()
	var verge := _Mesh.new()
	var lip := _Mesh.new()
	var water := _Mesh.new()
	var bed := _Mesh.new()
	var planks: Array = []
	var r := RandomNumberGenerator.new()
	r.seed = hash(k) + 77
	for ei in td.get("e", []):
		var e: int = ei
		if not _is_old_lane(e):
			continue
		var L: float = graph.e_len[e]
		var cut: Vector2 = graph.e_cut[e]
		var a0: float = cut.x + 0.5
		var a1: float = L - cut.y - 0.5
		if a1 - a0 < 4.0:
			continue
		# qirraning katakka tegishli qismi: 3 m qadam bilan kesilgan chiziq
		var line := PackedVector2Array()
		var n := maxi(2, ceili((a1 - a0) / 3.0) + 1)
		for i in n:
			line.append(RoadGraph.sample(graph.e_pts[e], lerpf(a0, a1, float(i) / (n - 1)))[0])
		if tile_key(line[n / 2]) != k:
			continue
		var hw: float = graph.carriage_width(e) / 2.0
		# ariq: chap yoki o'ng tomonda (qirra bo'yicha bir xil); tuproq chekka ariq atrofida bo'linadi
		var sd := 1.0 if (e % 2) == 0 else -1.0
		var i0 := hw + 0.55
		var i1 := hw + 1.05
		var lo := minf(i0 * sd, i1 * sd)
		var hi := maxf(i0 * sd, i1 * sd)
		if sd > 0.0:
			verge.ribbon(line, -hw - 1.3, -hw, Y_ROAD - 0.02)
			verge.ribbon(line, hw, lo - 0.14, Y_ROAD - 0.02)
			verge.ribbon(line, hi + 0.14, hw + 1.3, Y_ROAD - 0.02)
		else:
			verge.ribbon(line, hw, hw + 1.3, Y_ROAD - 0.02)
			verge.ribbon(line, -hw - 1.3, lo - 0.14, Y_ROAD - 0.02)
			verge.ribbon(line, hi + 0.14, -hw, Y_ROAD - 0.02)
		apron.ribbon(line, hw + 1.3, hw + 1.3 + APRON_W, Y_AREA + 0.02, Color(1, 1, 1))
		apron.ribbon(line, -hw - 1.3 - APRON_W, -hw - 1.3, Y_AREA + 0.02, Color(0, 0, 0))
		# tub maydon qatlamlaridan (Y_AREA..0.055) yuqorida, aks holda yer ostida qoladi
		water.ribbon(line, lo, hi, Y_ROAD)
		bed.ribbon(line, lo, hi, Y_ROAD - 0.025)
		# lablar har ko'chada boshqacha: biri past, biri baland, biri ingichka, biri keng
		var lh := r.randf_range(0.06, 0.17)
		var lw := r.randf_range(0.1, 0.2)
		lip.ribbon(line, lo - lw, lo, Y_ROAD + lh)
		lip.ribbon(line, hi, hi + lw, Y_ROAD + lh)
		lip.wall(line, lo, Y_ROAD - 0.025, Y_ROAD + lh, true)
		lip.wall(line, hi, Y_ROAD - 0.025, Y_ROAD + lh, false)
		# taxta ko'prikchalar (darvozalar ro'parasida): har 9-16 m
		var d := a0 + r.randf_range(3.0, 8.0)
		while d < a1 - 2.0:
			var sp: Array = RoadGraph.sample(graph.e_pts[e], d)
			var dir: Vector2 = sp[1]
			var rt := Vector2(-dir.y, dir.x)
			var c: Vector2 = (sp[0] as Vector2) + rt * sd * (hw + 0.8)
			var bs := Basis(Vector3.UP, atan2(dir.x, dir.y) + r.randf_range(-0.08, 0.08))
			planks.append(Transform3D(bs, Vector3(c.x, Y_ROAD + lh + 0.035, c.y)))
			d += r.randf_range(9.0, 16.0)
	if apron_mat == null:
		apron_mat = _apron_mat()
	_add_mesh(node, apron.commit(), apron_mat, false)
	_add_mesh(node, verge.commit(), walk_old_mat, false)   # kulrang eski asfalt chekka (Yandex: qum yo'q)
	_add_mesh(node, water.commit(), ariq_water_mat, false)
	_add_mesh(node, bed.commit(), ariq_bed_mat, false)
	_add_mesh(node, lip.commit(), canal_cope_mat if canal_cope_mat else bank_mat, false)
	_mm(node, planks, plank_mesh, StreetKit.mats()["wood"], true)


## Shayxontohur ko'chalari bo'yidagi beton ariqlar (17, 91): trotuar tashqi chetida, daraxt qatori yonida
## (Toshkentda daraxtlar ariqdan sug'oriladi). Mahalla ko'chasida bir tomonda, o'rta va katta ko'chada ikki
## tomonda; mahallada darvozalar ro'parasida taxta ko'prikcha (93). Boshqa yo'l ustiga tushgan joyi kesiladi.
func _tile_street_ariqs(node: Node3D, k: String, td: Dictionary) -> void:
	if verge_mat == null:
		return
	var lip := _Mesh.new()
	var water := _Mesh.new()
	var bed := _Mesh.new()
	var planks: Array = []
	var r := RandomNumberGenerator.new()
	r.seed = hash(k) + 913
	for ei in td.get("e", []):
		var e: int = ei
		var cls := road_cls(e)
		if cls < 3 or cls > 5 or graph.e_sw[e] <= 0.0:
			continue
		var L: float = graph.e_len[e]
		var cut: Vector2 = graph.e_cut[e]
		var a0: float = cut.x + 3.0
		var a1: float = L - cut.y - 3.0
		if a1 - a0 < 8.0:
			continue
		var n := maxi(2, ceili((a1 - a0) / 3.0) + 1)
		var base := PackedVector2Array()
		for i in n:
			base.append(RoadGraph.sample(graph.e_pts[e], lerpf(a0, a1, float(i) / (n - 1)))[0])
		if tile_key(base[n / 2]) != k:
			continue
		var o0: float = graph.carriage_width(e) / 2.0 + graph.e_sw[e] + 0.15
		var sides: Array = [1.0 if (e % 2) == 0 else -1.0] if cls == 3 else [1.0, -1.0]
		for sd: float in sides:
			var mid := RoadGraph.offset_line(base, sd * (o0 + 0.32))
			# boshqa ko'chaning qatnov qismi/trotuariga tushgan nuqtalarda bo'laklarga ajratamiz
			var run := PackedVector2Array()
			var runs: Array = []
			for i in n:
				if _tree_on_road(mid[i], true, e):
					if run.size() >= 2:
						runs.append(run)
					run = PackedVector2Array()
				else:
					run.append(base[i])
			if run.size() >= 2:
				runs.append(run)
			for rl: PackedVector2Array in runs:
				var lo := minf(sd * (o0 + 0.14), sd * (o0 + 0.5))
				var hi := maxf(sd * (o0 + 0.14), sd * (o0 + 0.5))
				# tub maydon qatlamlaridan (Y_AREA..0.055) yuqorida, aks holda yer ostida qoladi
				water.ribbon(rl, lo, hi, Y_ROAD)
				bed.ribbon(rl, lo, hi, Y_ROAD - 0.025)
				var lh := r.randf_range(0.06, 0.17)
				var lw := r.randf_range(0.1, 0.2)
				lip.ribbon(rl, lo - lw, lo, Y_ROAD + lh)
				lip.ribbon(rl, hi, hi + lw, Y_ROAD + lh)
				lip.wall(rl, lo, Y_ROAD - 0.025, Y_ROAD + lh, true)
				lip.wall(rl, hi, Y_ROAD - 0.025, Y_ROAD + lh, false)
				if cls == 3 and rl.size() >= 4:
					var i := r.randi_range(1, 4)
					while i < rl.size() - 1:
						var dir := (rl[i + 1] - rl[i]).normalized()
						var rt := Vector2(-dir.y, dir.x)
						var c: Vector2 = rl[i] + rt * sd * (o0 + 0.32)
						planks.append(Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.y) + r.randf_range(-0.08, 0.08)), Vector3(c.x, Y_ROAD + lh + 0.035, c.y)))
						i += r.randi_range(3, 6)
	if not water.v.is_empty():
		_add_mesh(node, water.commit(), ariq_water_mat, false)
		_add_mesh(node, bed.commit(), ariq_bed_mat, false)
		_add_mesh(node, lip.commit(), canal_cope_mat if canal_cope_mat else bank_mat, false)
		_mm(node, planks, plank_mesh, StreetKit.mats()["wood"], true)


## Yer qatlamidagi tirik mayda narsalar (25, 27): bo'lak ko'chalar o'rtasidagi gulzorlar (atirgul, barqutgul),
## devor tagida va trotuar chetida o'tlar, mayda toshlar; eski shahar tuproq chekkalarida ko'proq.
func _tile_ground_life(node: Node3D, k: String, td: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash(k) + 4242
	var xs := {"ot": [], "gul_q": [], "gul_s": [], "tosh": []}
	var put := func(kind: String, q: Vector2, y: float, sc: float) -> void:
		if kind == "ot" or kind == "tosh":
			# boshqa (qo'shni, parallel) ko'chaning qatnov qismiga tushgan o't/tosh qo'yilmaydi
			var nr: Dictionary = graph.nearest_road(q, 14.0)
			if not nr.is_empty() and sqrt(float(nr["d2"])) < graph.carriage_width(int(nr["edge"])) * 0.5 + 0.3:
				return
		(xs[kind] as Array).append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(sc, sc * r.randf_range(0.8, 1.2), sc)), Vector3(q.x, y, q.y)))
	for ei in td.get("e", []):
		var e: int = ei
		var L: float = graph.e_len[e]
		var cut: Vector2 = graph.e_cut[e]
		var md: float = graph.e_med[e]
		var cw: float = graph.carriage_width(e)
		var sw: float = graph.e_sw[e]
		var rank: int = graph.e_rank[e]
		var old := _is_old_lane(e)
		var d := cut.x + 3.0
		var fk := "gul_q" if e % 2 == 0 else "gul_s"
		while d < L - cut.y - 3.0:
			var sp: Array = RoadGraph.sample(graph.e_pts[e], d)
			var q: Vector2 = sp[0]
			var dir: Vector2 = sp[1]
			var rt := Vector2(-dir.y, dir.x)
			var step := 1.4
			if tile_key(q) == k:
				if md >= 3.0:
					for sd in [-1.0, 1.0]:
						put.call(fk, q + rt * sd * (md / 2.0 - 0.7) + dir * r.randf_range(-0.2, 0.2), Y_WALK + 0.06, r.randf_range(0.8, 1.15))
					if md >= 5.0 and r.randf() < 0.5:
						put.call("gul_s" if fk == "gul_q" else "gul_q", q + rt * r.randf_range(-0.6, 0.6), Y_WALK + 0.06, 1.0)
				elif old:
					step = 1.8
					for sd in [-1.0, 1.0]:
						if r.randf() < 0.55:
							put.call("ot", q + rt * sd * (cw / 2.0 + r.randf_range(0.1, 2.3)), Y_ROAD - 0.02, r.randf_range(0.7, 1.3))
						if r.randf() < 0.12:
							put.call("tosh", q + rt * sd * (cw / 2.0 + r.randf_range(0.2, 2.2)), Y_ROAD - 0.02, r.randf_range(0.8, 1.6))
				elif sw > 0.0 and rank >= 3:
					step = r.randf_range(2.5, 6.0)
					var sd := -1.0 if r.randf() < 0.5 else 1.0
					if r.randf() < 0.45:
						put.call("ot", q + rt * sd * (cw / 2.0 + sw + 0.12), Y_ROAD, r.randf_range(0.6, 1.0))
			else:
				step = 4.0
			d += step
	# devor tagidagi o'tlar va toshlar (mahalla devorlari, ko'cha tomonda ham ichkarida ham)
	for li in td.get("l", []):
		var l: Dictionary = doc["lines"][li]
		if l["k"] != "mwall" and l["k"] != "wall":
			continue
		var raw := P(l["pts"])
		for i in raw.size() - 1:
			var a := raw[i]
			var b := raw[i + 1]
			var Lw := a.distance_to(b)
			# _tile_walls kabi: 80 m dan uzun mahalla devori bo'lagi = generatsiya sakrashi (devor chizilmaydi, o't ham yo'lga tushardi)
			if Lw < 1.0 or (l["k"] == "mwall" and Lw > 80.0) or tile_key((a + b) * 0.5) != k:
				continue
			var nrm := Vector2(-(b - a).y, (b - a).x) / Lw
			var t := r.randf_range(0.0, 1.5)
			while t < Lw:
				var q := a.lerp(b, t / Lw)
				var sd := -1.0 if r.randf() < 0.5 else 1.0
				if r.randf() < 0.5:
					put.call("ot", q + nrm * sd * r.randf_range(0.15, 0.35), Y_ROAD - 0.02, r.randf_range(0.6, 1.2))
				elif r.randf() < 0.15:
					put.call("tosh", q + nrm * sd * r.randf_range(0.2, 0.5), Y_ROAD - 0.02, r.randf_range(0.8, 1.5))
				t += r.randf_range(1.0, 2.4)
	for kind in xs:
		if (xs[kind] as Array).is_empty():
			continue
		var tf: Array = StreetKit.tuft(kind)
		_mm(node, xs[kind], tf[0], tf[1])
		var gi := node.get_child(node.get_child_count() - 1) as GeometryInstance3D
		gi.visibility_range_end = 90.0 if kind == "ot" or kind == "tosh" else 160.0
		gi.visibility_range_end_margin = 10.0
		gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


## Bankomat, to'lov terminali, pochta qutisi, dorixona xochi (23, 30): OSM nuqtalari yonidagi trotuar
## tashqi chetiga, yo'lga qaratib. Do'konlarning bir qismi yonida to'lov terminali.
func _tile_street_items(node: Node3D, k: String) -> void:
	if not doc.has("_poi_tiles"):
		var idx := {}
		for pz in doc["pois"]:
			var pk := tile_key(Vector2(pz["p"][0], pz["p"][1]))
			if not idx.has(pk):
				idx[pk] = []
			idx[pk].append(pz)
		doc["_poi_tiles"] = idx
	# belgi mesh/teksturalari StreetKit keshiga asosiy oqimda (fon oqimlar bir vaqtda keshga yozmasin)
	var t0 := Time.get_ticks_msec()
	for kind in StreetKit.SIGN_KINDS:
		StreetKit.road_sign(kind)
	StreetKit.road_camera()
	StreetKit.bump_modules()
	for v in 3:
		StreetKit.bin(v)
	StreetKit.billboard()
	StreetKit.bench()
	StreetKit.util_pole(0)
	StreetKit.util_pole(1)
	print("road signs prewarm %d ms" % (Time.get_ticks_msec() - t0))
	var map := {"bank": "atm", "atm": "atm", "post_office": "pochta", "pharmacy": "dorixona", "convenience": "terminal", "supermarket": "terminal"}
	var used := {}
	for pz in doc["_poi_tiles"].get(k, []):
		var kind: String = map.get(pz["kind"], "")
		if kind == "":
			continue
		var p := Vector2(pz["p"][0], pz["p"][1])
		if kind == "terminal" and absi(hash(pz["name"]) + int(p.x)) % 3 != 0:
			continue
		var nr: Dictionary = graph.nearest_road(p, 45.0, 1)
		if nr.is_empty():
			continue
		var e: int = nr["edge"]
		var sw: float = graph.e_sw[e]
		if sw < 1.5:
			continue
		var d: Vector2 = nr["dir"]
		var side := 1.0 if (p - (nr["point"] as Vector2)).dot(Vector2(-d.y, d.x)) >= 0.0 else -1.0
		var rt := Vector2(-d.y, d.x) * side
		var c: Vector2 = (nr["point"] as Vector2) + rt * (graph.carriage_width(e) / 2.0 + sw - 0.45)
		var ck := Vector2i(floori(c.x / 3.0), floori(c.y / 3.0))
		if used.has(ck) or _tree_on_road(c, false, e):
			continue
		used[ck] = true
		var it := StreetKit.street_item(kind)
		var fz := -rt
		it.transform = Transform3D(Basis(Vector3(fz.y, 0, -fz.x), Vector3.UP, Vector3(fz.x, 0, fz.y)), Vector3(c.x, Y_WALK, c.y))
		node.add_child(it)


## O'zimizning (o'ylab topilgan) reklama nomlari: hech qaysi haqiqiy brend emas.
const ADS := [["RIVIER", "savdo markazi", Color(0.95, 0.45, 0.08)], ["LAZZAT NON", "har kuni issiq", Color(0.75, 0.2, 0.12)],
	["TOSHMOBIL", "4G hamma joyda", Color(0.12, 0.35, 0.75)], ["OQ BULUT", "toza ichimlik suvi", Color(0.2, 0.6, 0.85)],
	["KOBRA", "yangi model", Color(0.12, 0.12, 0.14)], ["BOG'BON", "mevali sharbat", Color(0.25, 0.55, 0.2)],
	["SHARQ CHOY", "ko'k choy", Color(0.1, 0.4, 0.35)], ["TEZKOR BANK", "kredit 0%", Color(0.45, 0.15, 0.55)]]
var _ad_face_mats := {}
## Ko'cha jihozlari (25): trotuar chetida axlat qutilari (3 xil, ko'cha sayin turi har xil, 35-75 m),
## ba'zisi yonida skameyka; katta ko'chalarda ~300 m da o'z nomli reklama shiti. Bir tomonlama
## (egizak) qirrada faqat o'ng (tashqi) tomonda.
func _tile_furniture(node: Node3D, k: String, td: Dictionary) -> void:
	var tk := k.split(",")
	if not SHX.intersects(Rect2(float(tk[0]) * TILE, float(tk[1]) * TILE, TILE, TILE)):
		return
	var bins: Array = [[], [], []]
	var benches: Array = []
	var boards: Array = []
	for ei in td.get("e", []):
		var e: int = ei
		var rk: int = graph.e_rank[e]
		var sw: float = graph.e_sw[e]
		if rk < 2 or sw < 2.0:
			continue
		var L: float = graph.e_len[e]
		var cut: Vector2 = graph.e_cut[e]
		var cw: float = graph.carriage_width(e)
		var hv := absi(hash(e * 7919))
		var bv := hv % 3     # bir ko'chada bir xil quti turi
		var sides := [1.0] if graph.e_bk[e] == 0 else [1.0, -1.0]
		for sd in sides:
			var s := cut.x + 12.0 + float(hv % 23)
			while s < L - cut.y - 8.0:
				var sp: Array = RoadGraph.sample(graph.e_pts[e], s)
				var d: Vector2 = sp[1]
				var rt: Vector2 = Vector2(-d.y, d.x) * float(sd)
				var c: Vector2 = (sp[0] as Vector2) + rt * (cw / 2.0 + sw - 0.4)
				var hs := absi(hash(Vector2i(int(c.x * 3.0), int(c.y * 3.0))))
				if tile_key(c) == k and SHX.has_point(c) and not _tree_on_road(c, false, e):
					var fz: Vector2 = -rt
					var xf := Transform3D(Basis(Vector3(fz.y, 0, -fz.x), Vector3.UP, Vector3(fz.x, 0, fz.y)).rotated(Vector3.UP, (hs % 30 - 15) * 0.01), Vector3(c.x, Y_WALK, c.y))
					(bins[bv] as Array).append(xf)
					if hs % 10 < 3 and rk >= 3:
						benches.append(Transform3D(xf.basis, Vector3(c.x, Y_WALK, c.y) + Vector3(d.x, 0, d.y) * 1.6))
				s += 35.0 + float(hs % 40)
			if rk >= 4 and L > 120.0 and (hv / 3) % 2 == (0 if sd > 0.0 else 1):
				# daraxt tojiga kirib ketmasin: 7 m ichida daraxt bo'lmagan joyni qidiradi
				var trs: Array = node.get_meta("trees", [])
				var sb := cut.x + 40.0 + float(hv % 60)
				while sb < L - cut.y - 20.0:
					var sp2: Array = RoadGraph.sample(graph.e_pts[e], sb)
					var d2: Vector2 = sp2[1]
					var rt2: Vector2 = Vector2(-d2.y, d2.x) * float(sd)
					var c2: Vector2 = (sp2[0] as Vector2) + rt2 * (cw / 2.0 + sw + 2.2)
					var free := tile_key(c2) == k and SHX.has_point(c2) and not _tree_on_road(c2, false, e)
					for tp in trs:
						if free and (tp as Vector2).distance_squared_to(c2) < 49.0:
							free = false
					if free:
						boards.append([c2, d2, hv % ADS.size()])
						break
					sb += 9.0
	for v in 3:
		for s in StreetKit.bin(v):
			_mm(node, bins[v], s[0], s[1], true)
	for s in StreetKit.bench():
		_mm(node, benches, s[0], s[1], true)
	var bxf: Array = []
	for b in boards:
		var c: Vector2 = b[0]
		var d: Vector2 = b[1]
		# shit yo'lga ko'ndalang emas, 70 gradusga burilgan: ikkala yo'nalishdan ko'rinadi
		var bs := Basis(Vector3.UP, atan2(d.x, d.y) + 1.22)
		bxf.append(Transform3D(bs, Vector3(c.x, Y_WALK, c.y)))
		var ad: Array = ADS[b[2]]
		var gy := Y_WALK + (Terrain.h(c.x, c.y) if Terrain.on else 0.0)
		for fs in [1.0, -1.0]:
			var face := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(6.0, 3.0)
			face.mesh = qm
			if not _ad_face_mats.has(b[2]):
				var fm := StandardMaterial3D.new()
				fm.albedo_color = ad[2]
				fm.roughness = 0.6
				_ad_face_mats[b[2]] = fm
			face.material_override = _ad_face_mats[b[2]]
			face.transform = Transform3D(bs.rotated(Vector3.UP, 0.0 if fs > 0.0 else PI), Vector3(c.x, gy + 7.3, c.y) + bs.z * 0.18 * fs)
			face.visibility_range_end = 400.0
			node.add_child(face)
			for li in 2:
				var lb := Label3D.new()
				lb.text = ad[0] if li == 0 else ad[1]
				lb.font_size = 160 if li == 0 else 72
				lb.pixel_size = 0.01
				lb.outline_size = 0
				lb.modulate = Color(0.98, 0.97, 0.94)
				lb.double_sided = false
				lb.width = 560.0
				lb.autowrap_mode = TextServer.AUTOWRAP_OFF
				lb.visibility_range_end = 250.0
				lb.transform = face.transform.translated_local(Vector3(0, 0.45 if li == 0 else -0.85, 0.01))
				node.add_child(lb)
	for s in StreetKit.billboard():
		_mm(node, bxf, s[0], s[1], true)


var wire_mat: StandardMaterial3D
## Elektr ustunlari va osilgan simlar (28): mahalla va eski ko'chalarda ariqning qarama-qarshi tomonida, 28-40 m
## oralig'ida. Ustun o'rinlari butun qirra bo'yicha hashdan (katak chegarasida sim uzilmasin), sim birinchi ustun
## turgan katakda quriladi. Ko'chada bir tur (beton yoki eski yog'och), simlar ostga osilgan (salqilik 0.35-0.8 m).
func _tile_power_lines(node: Node3D, k: String, td: Dictionary) -> void:
	var tk := k.split(",")
	if not SHX.intersects(Rect2(float(tk[0]) * TILE, float(tk[1]) * TILE, TILE, TILE)):
		return
	if wire_mat == null:
		wire_mat = StandardMaterial3D.new()
		wire_mat.albedo_color = Color(0.07, 0.07, 0.075)
		wire_mat.roughness = 0.5
		wire_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var poles: Array = [[], []]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nw := 0
	var gh := func(p: Vector2) -> float: return Terrain.h(p.x, p.y) if Terrain.on else 0.0
	for ei in td.get("e", []):
		var e: int = ei
		var old := _is_old_lane(e)
		var cls := road_cls(e)
		if not old and (cls < 2 or cls > 4):
			continue
		var L: float = graph.e_len[e]
		var cut: Vector2 = graph.e_cut[e]
		if L - cut.x - cut.y < 30.0:
			continue
		var hv := absi(hash(e * 104729 + 3))
		var v := 1 if (old and hv % 3 != 0) or (not old and hv % 4 == 0) else 0
		var sd := -(1.0 if (e % 2) == 0 else -1.0)   # ariqqa qarama-qarshi tomon
		var hw: float = graph.carriage_width(e) / 2.0
		# eski ko'cha: 1.3 m yo'lka (verge) tashqarisida, odamlar yuradigan joyning o'rtasida emas
		var off: float = hw + 1.55 if old or graph.e_sw[e] <= 0.0 else hw + graph.e_sw[e] - 0.35
		var ps: Array = []   # [Vector2, Basis, ok]
		var s := cut.x + 3.0 + float(hv % 9)
		var j := 0
		while s < L - cut.y - 3.0:
			var sp: Array = RoadGraph.sample(graph.e_pts[e], s)
			var d: Vector2 = sp[1]
			var rt := Vector2(-d.y, d.x) * sd
			var c: Vector2 = (sp[0] as Vector2) + rt * off
			var lean := (float(absi(hash(Vector2i(e, j))) % 100) - 50.0) * 0.0006 * (2.0 if v == 1 else 1.0)
			var bx := Vector3(rt.x, 0, rt.y)
			var bs := Basis(bx, Vector3.UP, bx.cross(Vector3.UP)).rotated(Vector3(d.x, 0, d.y), lean)
			ps.append([c, bs, SHX.has_point(c) and not _tree_on_road(c, false, e)])
			s += 28.0 + float(absi(hash(Vector2i(j, e))) % 13)
			j += 1
		var wp: Array = StreetKit.wire_pts(v)
		var py := Y_ROAD - 0.02 if old or graph.e_sw[e] <= 0.0 else Y_WALK   # eski ko'cha chekkasi trotuarsiz
		for i in ps.size():
			var c: Vector2 = ps[i][0]
			if tile_key(c) != k or not ps[i][2]:
				continue
			(poles[v] as Array).append(Transform3D(ps[i][1], Vector3(c.x, py, c.y)))
			if i + 1 >= ps.size() or not ps[i + 1][2]:
				continue
			var c2: Vector2 = ps[i + 1][0]
			var o1 := Vector3(c.x, py + gh.call(c), c.y)
			var o2 := Vector3(c2.x, py + gh.call(c2), c2.y)
			var sag := 0.35 + float(absi(hash(Vector2i(e, i * 7))) % 45) * 0.01
			for w in wp.size():
				var a: Vector3 = o1 + (ps[i][1] as Basis) * (wp[w] as Vector3)
				var b: Vector3 = o2 + (ps[i + 1][1] as Basis) * (wp[w] as Vector3)
				var sw := sag * (0.85 + 0.15 * w)
				var prev := a
				for t in range(1, 11):
					var f := float(t) / 10.0
					var q := a.lerp(b, f) - Vector3(0, sw * 4.0 * f * (1.0 - f), 0)
					# ikki kesishgan tasma (har tomondan ko'rinadi), 4 sm: ingichkasi uzoqdan piksel ostida yo'qoladi
					for side: Vector3 in [Vector3(0, 0.02, 0), ((q - prev).cross(Vector3.UP)).normalized() * 0.02]:
						st.add_vertex(prev - side); st.add_vertex(prev + side); st.add_vertex(q + side)
						st.add_vertex(prev - side); st.add_vertex(q + side); st.add_vertex(q - side)
					prev = q
				nw += 1
	for v in 2:
		for m in StreetKit.util_pole(v):
			_mm(node, poles[v], m[0], m[1], true)
	if nw > 0:
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = wire_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 260.0
		node.add_child(mi)


var pipe_mesh: CylinderMesh
var pipe_mat: StandardMaterial3D
## Sariq gaz quvurlari (Toshkent mahallalari, 7): mahalla devorlari bo'ylab ko'cha tomonda 1.9 m balandda
## qisqa kronshteynlarda; har 4-6 m da tayanch, uchida yerga tushadigan tik quvur. Devorlarning ~60% ida.
func _tile_gas_pipes(node: Node3D, k: String, lines: Array) -> void:
	if pipe_mesh == null:
		pipe_mesh = CylinderMesh.new()
		pipe_mesh.top_radius = 0.045
		pipe_mesh.bottom_radius = 0.045
		pipe_mesh.height = 1.0
		pipe_mesh.radial_segments = 6
		pipe_mesh.rings = 1
		pipe_mesh.cap_top = false
		pipe_mesh.cap_bottom = false
		pipe_mat = StandardMaterial3D.new()
		pipe_mat.albedo_color = Color(0.86, 0.68, 0.12)
		pipe_mat.roughness = 0.55
		pipe_mat.metallic_specular = 0.6
	var xs: Array = []
	var Y := 1.9
	for li in lines:
		var l: Dictionary = doc["lines"][li]
		if l["k"] != "mwall":
			continue
		var hs := absi(int(li) * 2654435761)
		if hs % 10 >= 6:
			continue
		var src := P(l["pts"])
		if src.size() < 2:
			continue
		# <= 6 m bo'laklar: har bo'lak alohida tekshiriladi (uzun devor qismi tor ko'cha ustiga chiqib qolsa, faqat o'sha bo'lak tushadi)
		var raw := PackedVector2Array([src[0]])
		for ri in src.size() - 1:
			var sl := src[ri].distance_to(src[ri + 1])
			if sl > 80.0:     # mwall dagi sakrash (devor ham chizilmaydi, _tile_walls)
				raw.append(Vector2.INF)
				raw.append(src[ri + 1])
				continue
			var ns := maxi(1, ceili(sl / 6.0))
			for si in ns:
				raw.append(src[ri].lerp(src[ri + 1], float(si + 1) / ns))
		var started := false
		for i in raw.size() - 1:
			var a := raw[i]
			var b := raw[i + 1]
			if a == Vector2.INF or b == Vector2.INF:
				started = false
				continue
			var L := a.distance_to(b)
			if L < 1.0 or tile_key((a + b) * 0.5) != k:
				continue
			# qatnov qismi ustida 1.9 m da quvur osilmasin: devor tor ko'chaning chetida bo'lsa joiz (koridor devorgacha
			# moslangan), lekin bo'lak asfaltning ichkarisiga chiqsa - tashlanadi
			if _over_asphalt(a) or _over_asphalt(b) or _over_asphalt((a + b) * 0.5):
				started = false
				continue
			var d := (b - a) / L
			var nrm := Vector2(-d.y, d.x)
			# ko'cha tomoni: eng yaqin yo'l qaysi tomonda bo'lsa
			var nr: Dictionary = graph.nearest_road((a + b) * 0.5, 40.0, 0)
			if not nr.is_empty() and (nr["point"] - (a + b) * 0.5).dot(nrm) < 0.0:
				nrm = -nrm
			var off := nrm * 0.2
			var A := a + off
			var B := b + off
			var mid := (A + B) * 0.5
			# gorizontal quvur: Y o'qi bo'ylab silindr -> devor yo'nalishiga yotqizilgan
			var dir3 := Vector3(d.x, 0, d.y)
			var b3 := Basis(dir3.cross(Vector3.UP).normalized(), dir3, Vector3.UP).orthonormalized()
			xs.append(Transform3D(b3.scaled_local(Vector3(1, L + 0.04, 1)), Vector3(mid.x, Y, mid.y)))
			# kronshteynlar (qisqa ko'ndalang quvurcha devorga)
			var nb := maxi(1, int(L / 4.5))
			for t in nb + 1:
				var q := a.lerp(b, float(t) / nb) + nrm * 0.1
				var n3 := Vector3(nrm.x, 0, nrm.y)
				var bb := Basis(n3.cross(Vector3.UP).normalized(), n3, Vector3.UP).orthonormalized()
				if bb.determinant() > 0:
					xs.append(Transform3D(bb.scaled_local(Vector3(0.7, 0.22, 0.7)), Vector3(q.x, Y, q.y)))
			# boshida yerga tushadigan tik quvur (uyga kirish)
			if not started:
				started = true
				xs.append(Transform3D(Basis().scaled(Vector3(1, Y, 1)), Vector3(A.x, Y * 0.5, A.y)))
	_mm(node, xs, pipe_mesh, pipe_mat, false)


func _over_asphalt(p: Vector2) -> bool:
	var nr: Dictionary = graph.nearest_road(p, 20.0)
	return not nr.is_empty() and sqrt(float(nr["d2"])) < graph.carriage_width(int(nr["edge"])) * 0.5 - 0.25


func _tile_walls(node: Node3D, k: String, lines: Array) -> void:
	if wall_mat == null or lines.is_empty():
		return
	var wm := _Mesh.new()
	wm.colored = true
	var fm := _Mesh.new()
	var faces: PackedVector3Array = node.get_meta("faces", PackedVector3Array())
	var gb = kit.new_batch() if kit.ok else null   # o'zimiz yasagan darvozalar (bld_kit.put_gate, mh.glb)
	for li in lines:
		var l: Dictionary = doc["lines"][li]
		var kind: String = l["k"]
		if kind != "mwall" and kind != "wall" and kind != "fence":
			continue
		var raw := P(l["pts"])
		# build_city.py chiziqlarni soddalashtiradi: to'g'ri devor 2 nuqta bo'lib qoladi -> 3 m bo'laklarga
		var line := PackedVector2Array()
		var line_ri := PackedInt32Array()   # har bo'lak qaysi asl chiziq qismidan (ko'cha tomoni shu qism uchun bir marta)
		for ri in raw.size() - 1:
			var sl := raw[ri].distance_to(raw[ri + 1])
			# yaratilgan mahalla devorlarida ba'zan km lik sakrash bor (build_city chiziq yig'ish xatosi): bo'lmaymiz,
			# pastda L > 20 bo'lagi tashlanadi (yo'lni kesib o'tgan kulrang devor shundan edi)
			var ns := 1 if kind == "mwall" and sl > 80.0 else maxi(1, roundi(sl / 3.0))
			for si in ns:
				line.append(raw[ri].lerp(raw[ri + 1], float(si) / ns))
				line_ri.append(ri)
		if raw.size() > 0:
			line.append(raw[raw.size() - 1])
		var street_dir := {}
		var ht := float(l["w"])
		var hs := int(li) * 2654435761
		var col: Color = WALL_COLS[abs(hs) % WALL_COLS.size()] if kind == "mwall" else Color(0.78, 0.76, 0.72)
		var gate_col: Color = GATE_COLS[abs(hs / 7) % GATE_COLS.size()]
		var acc := 0.0
		var lot_seed: int = absi(hs / 11)   # hovli urug'i: har darvozadan keyin yangi hovli
		var next_gate := 6.0 + float(abs(hs / 13) % 9)
		for i in line.size() - 1:
			var a := line[i]
			var b := line[i + 1]
			var L := a.distance_to(b)
			var mid := (a + b) * 0.5
			acc += L
			if L < 0.2 or L > 20.0 or tile_key(mid) != k:
				continue
			var ang := atan2(b.y - a.y, b.x - a.x)
			var A := Vector3(a.x, 0, a.y); var B := Vector3(b.x, 0, b.y)
			if kind == "fence":
				if _at_campus_gate(mid):
					continue
				fm.fence_panel(a, b, 0.25, ht)
				wm.box_prism(mid, ang, L + 0.05, 0.22, 0.0, 0.3, Color(0.7, 0.69, 0.66))
				wm.box_prism(a, ang, 0.1, 0.1, 0.0, ht + 0.1, Color(0.2, 0.22, 0.21))
				faces.append_array([A, B, B + Vector3(0, ht, 0), A, B + Vector3(0, ht, 0), A + Vector3(0, ht, 0)])
				continue
			if kind == "mwall" and acc > next_gate and L > 2.5:
				next_gate = acc + 14.0 + float(abs(hs / (int(acc) + 3)) % 14)
				# har hovli o'z devori: yangi rang va balandlik
				var lot: int = absi(hs / (int(acc) + 7))
				lot_seed = lot
				col = WALL_COLS[lot % WALL_COLS.size()]
				gate_col = GATE_COLS[(lot / 7) % GATE_COLS.size()]
				ht = float(l["w"]) + float(lot % 5) * 0.12 - 0.25
				# darvoza: ustunlar + metall tavaqa, biroz ichkarida
				var d := (b - a) / L
				var inn := Vector2(-d.y, d.x) * 0.06
				# hovli ichi: ko'cha (eng yaqin yo'l) qarama-qarshi tomoni
				var gin := inn
				var nrg: Dictionary = graph.nearest_road(mid, 40.0, 0)
				if not nrg.is_empty() and (Vector2(nrg["point"]) - mid).dot(gin) > 0.0:
					gin = -gin
				# so'ri joyi yo'lga tushmasin
				var sc := mid + gin.normalized() * 4.2
				var nrs: Dictionary = graph.nearest_road(sc, 30.0, 0)
				var suri_ok: bool = nrs.is_empty() or absf(float(nrs["off"])) > graph.carriage_width(nrs["edge"]) / 2.0 + graph.e_sw[nrs["edge"]] + 3.0
				if gb and kit.put_gate(gb, a, b, ht, col.darkened(0.1), gate_col, lot, gin, footprint_obb if suri_ok else [], func(q: Vector2) -> bool:
						var nq: Dictionary = graph.nearest_road(q, 30.0, 0)
						return nq.is_empty() or absf(float(nq["off"])) > graph.carriage_width(nq["edge"]) / 2.0 + graph.e_sw[nq["edge"]] + 0.5,
						func(q: Vector2) -> bool:
							var nq: Dictionary = graph.nearest_road(q, 12.0, 0)
							return not nq.is_empty() and absf(float(nq["off"])) < graph.carriage_width(nq["edge"]) / 2.0):
					faces.append_array([A, B, B + Vector3(0, ht, 0), A, B + Vector3(0, ht, 0), A + Vector3(0, ht, 0)])
					continue
				wm.box_prism(a + d * 0.2, ang, 0.4, 0.4, 0.0, ht + 0.35, col.darkened(0.1))
				wm.box_prism(b - d * 0.2, ang, 0.4, 0.4, 0.0, ht + 0.35, col.darkened(0.1))
				wm.box_prism(mid + inn, ang, L - 0.8, 0.08, 0.05, ht + 0.15, gate_col)
				wm.box_prism(mid + inn, ang, L - 0.8, 0.1, ht + 0.15, ht + 0.3, gate_col.darkened(0.25))
			else:
				var kit_ok := false
				if gb and kind == "mwall":
					# ko'cha tomoni: shu asl chiziq qismi o'rtasidan eng yaqin yo'l (40 m ichida bo'lmasa ichki devor)
					var ri: int = line_ri[i]
					if not street_dir.has(ri):
						var rm := (raw[ri] + raw[ri + 1]) * 0.5
						var nr: Dictionary = graph.nearest_road(rm, 40.0, 0)
						street_dir[ri] = Vector2.ZERO if nr.is_empty() else (Vector2(nr["point"]) - rm).normalized()
					kit_ok = kit.put_wall(gb, a, b, ht, col, absi(hs / (i + 3)), street_dir[ri], lot_seed)
				if not kit_ok:
					wm.box_prism(mid, ang, L + 0.12, 0.24, 0.0, ht, col)
					wm.box_prism(mid, ang, L + 0.14, 0.34, ht, ht + 0.07, col.darkened(0.18))
			faces.append_array([A, B, B + Vector3(0, ht, 0), A, B + Vector3(0, ht, 0), A + Vector3(0, ht, 0)])
	node.set_meta("faces", faces)
	if gb and not gb.xf.is_empty():
		kit.emit(gb, node, 450.0)
	var mi := _add_mesh(node, wm.commit(), wall_mat, true)
	if mi:
		mi.visibility_range_end = 450.0
	var fi := _add_mesh(node, fm.commit(), fence_mat, false)
	if fi:
		fi.visibility_range_end = 250.0


## Maktab va bog'cha hududlari (Shayxontohur): maktabga sport maydoni + bayroq, bog'chaga ayvon + qumdon/arg'imchoq.
## Joylar yuklanishda bir marta hisoblanadi (daraxtlar ular ustida o'smasin), plitka qurilganda chiziladi.
var _campus_gates: Array = []   # [nuqta, panjara bo'ylab o'q] - _tile_walls panjarani shu yerda kesadi
var _campus_spots := {}   # tile key -> [[nom, Transform3D, Color]]  (nom "mh/..." = bld_kit, boshqasi = Props)
const KG_PAINT := [Color(0.98, 0.85, 0.45), Color(0.7, 0.88, 0.6), Color(0.98, 0.72, 0.7), Color(0.65, 0.82, 0.95), Color(0.99, 0.78, 0.6)]

static func campus_kind(nm: String) -> String:
	nm = nm.to_lower()
	if nm.contains("больниц") or nm.contains("shifoxona") or nm.contains("kasalxona"):
		return ""
	for w in ["bog'cha", "bog`cha", "bogʻcha", "детск", "детсад", "maktabgacha"]:
		if nm.contains(w):
			return "kg"
	for w in ["maktab", "мактаб", "школ", "litsey", "лицей", "gimnaz", "гимназ", "school"]:
		if nm.contains(w):
			return "school"
	return ""


static func _long_axis(poly: PackedVector2Array) -> Vector2:
	var best := Vector2.RIGHT; var bl := 0.0
	for i in poly.size():
		var e := poly[(i + 1) % poly.size()] - poly[i]
		if e.length() > bl:
			bl = e.length(); best = e / bl
	return best


func _rect_free(poly: PackedVector2Array, obbs: Array, c: Vector2, ax: Vector2, L: float, W: float) -> bool:
	var ay := Vector2(-ax.y, ax.x)
	var nx := ceili(L / 3.0); var nz := ceili(W / 3.0)
	for i in nx + 1:
		for j in nz + 1:
			var q := c + ax * (L * (float(i) / nx - 0.5)) + ay * (W * (float(j) / nz - 0.5))
			if not Geometry2D.is_point_in_polygon(q, poly) or _in_obbs(q, obbs, 0.8):
				return false
	return true


## pref atrofidan tashqariga qarab bo'sh joy izlaydi; [markaz, o'q] yoki [].
func _free_spot(poly: PackedVector2Array, obbs: Array, pref: Vector2, ax: Vector2, L: float, W: float) -> Array:
	var r := 0.0
	while r < 64.0:
		var n := maxi(1, int(TAU * r / 4.0))
		for i in n:
			var c := pref + Vector2.from_angle(TAU * i / n) * r
			for a: Vector2 in [ax, Vector2(-ax.y, ax.x)]:
				if _rect_free(poly, obbs, c, a, L, W):
					return [c, a]
		r += 4.0
	return []


func _campus_plan() -> void:
	var areas: Array = doc["areas"]
	var sports: Array = []
	for a in areas:
		if a["k"] == "sport":
			sports.append(P(a["pts"]))
	for ai in areas.size():
		var a: Dictionary = areas[ai]
		if a["k"] != "campus":
			continue
		var kind := campus_kind(str(a.get("name", "")))
		if kind == "":
			continue
		var poly := P(a["pts"])
		var bb := Rect2(poly[0], Vector2.ZERO)
		for q in poly:
			bb = bb.expand(q)
		var c := bb.get_center()
		if not HOUSE_KIT_AREA.has_point(c) or not play_rect.has_point(c):
			continue
		var obbs: Array = []
		var main_b: Array = []
		for tx in range(floori(bb.position.x / TILE), floori(bb.end.x / TILE) + 1):
			for tz in range(floori(bb.position.y / TILE), floori(bb.end.y / TILE) + 1):
				for bi in doc["tiles"].get("%d,%d" % [tx, tz], {}).get("b", []):
					var o: Array = doc["buildings"][bi][6]
					if bb.grow(30.0).has_point(Vector2(o[0], o[1])) and not obbs.has(o):
						obbs.append(o)
						if Geometry2D.is_point_in_polygon(Vector2(o[0], o[1]), poly) and (main_b.is_empty() or float(o[3]) * float(o[4]) > float(main_b[3]) * float(main_b[4])):
							main_b = o
		var ax := _long_axis(poly)
		var hs := ai * 2654435761
		var bc: Vector2 = c if main_b.is_empty() else Vector2(main_b[0], main_b[1])
		var face := func(spot: Array) -> Vector2:   # +z (ochiq tomoni) asosiy binoga qarasin
			var a2: Vector2 = spot[1]
			var z2 := Vector2(-a2.y, a2.x)
			return a2 if z2.dot(bc - spot[0]) >= 0.0 else -a2
		# darvoza: chegara bo'yidagi, ko'chaga 30 m ichida va binolardan bo'sh joy; asosiy binoga eng yaqini.
		# panjara shu joyda ochiladi (_tile_walls -> _at_campus_gate)
		var cands: Array = []
		for ei in poly.size():
			var e0 := poly[ei]; var e1 := poly[(ei + 1) % poly.size()]
			if e0.distance_to(e1) < 9.0:
				continue
			for f: float in [0.25, 0.5, 0.75]:
				cands.append([e0.lerp(e1, f), (e1 - e0).normalized()])
		cands.sort_custom(func(x, y): return bc.distance_squared_to(x[0]) < bc.distance_squared_to(y[0]))
		for cd in cands.slice(0, 24):
			var g: Vector2 = cd[0]
			var nrg: Dictionary = graph.nearest_road(g, 30.0, 0)
			if nrg.is_empty():
				continue
			var d: Vector2 = cd[1]
			var n := Vector2(-d.y, d.x)
			if n.dot(Vector2(nrg["point"]) - g) < 0.0:
				n = -n
			var gax := Vector2(n.y, -n.x)
			var clear := true
			for u: float in [-4.6, -2.3, 0.0, 2.3, 3.6]:
				for v: float in [-3.0, 0.0, 3.0]:
					if clear and _in_obbs(g + gax * u + n * v, obbs, 0.4):
						clear = false
			if not clear:
				continue
			_campus_add("mh/cgate", g, gax, 1.0, GATE_COLS[absi(hs / 11) % GATE_COLS.size()] if kind == "kg" else Color(0.92, 0.92, 0.9))
			_campus_gates.append([g, gax])
			obbs.append([g.x - n.x * 4.0, g.y - n.y * 4.0, gax.angle(), 10.0, 8.0])   # darvoza oldi bo'sh qolsin
			break
		var near := c
		if kind == "school":
			var pref := c; var pax := ax
			for sp: PackedVector2Array in sports:
				var sc := Vector2.ZERO
				for q in sp:
					sc += q
				sc /= sp.size()
				if Geometry2D.is_point_in_polygon(sc, poly):
					pref = sc; pax = _long_axis(sp)
					break
			for s: float in [1.0, 0.85, 0.7]:
				var spot := _free_spot(poly, obbs, pref, pax, 33.0 * s, 19.0 * s)
				if not spot.is_empty():
					_campus_add("mh/pitch", spot[0], spot[1], s, Color(1, 1, 1, 0.5))
					obbs.append([spot[0].x, spot[0].y, spot[1].angle(), 33.0 * s, 19.0 * s])
					near = spot[0]
					break
		else:
			for i in 2:
				var spot := _free_spot(poly, obbs, c, ax, 7.2, 4.2)
				if spot.is_empty():
					break
				_campus_add("mh/veranda", spot[0], face.call(spot), 1.0, KG_PAINT[absi(hs / (i + 3)) % KG_PAINT.size()])
				obbs.append([spot[0].x, spot[0].y, spot[1].angle(), 7.2, 4.2])
			var pg := _free_spot(poly, obbs, c, ax, 10.0, 5.0)
			if not pg.is_empty():
				var a2: Vector2 = pg[1]
				_campus_add("pg_sandbox_mushroom", pg[0] - a2 * 2.6, a2, 1.0, Color.WHITE)
				_campus_add("pg_swing_double", pg[0] + a2 * 2.4, a2, 1.0, Color.WHITE)
				obbs.append([pg[0].x, pg[0].y, a2.angle(), 10.0, 5.0])
		# bayroq: asosiy bino oldida, maydon/hudud markazi tomonda
		if not main_b.is_empty() and (kind == "school" or hs % 2 == 0):
			var dir := (near - bc).normalized() if near.distance_to(bc) > 1.0 else ax
			var q := bc
			for st in 80:
				q += dir
				if not _in_obbs(q, obbs, 1.5):
					break
			q += dir * 3.0
			if Geometry2D.is_point_in_polygon(q, poly) and not _in_obbs(q, obbs, 1.0):
				_campus_add("mh/flag", q, Vector2.from_angle(float(hs % 628) / 100.0), 1.0, Color(1, 1, 1, 0.5))


func _at_campus_gate(p: Vector2) -> bool:
	for g in _campus_gates:
		var q: Vector2 = p - g[0]
		var u: float = q.dot(g[1])
		if u > -4.4 and u < 3.3 and absf(q.cross(g[1])) < 1.5:
			return true
	return false


## POI ga yaqin binoning ko'cha tomondagi fasadi: [markaz, fasad bo'ylab o'q, tashqi normal, atrofdagi obblar] yoki [].
## POI ga eng yaqin mos bino: [bi, obb, atrofdagi obblar] yoki [].
func _near_bldg(pp: Vector2, rad: float, hmin: float, hmax: float, lmin: float, lmax: float, used: Dictionary) -> Array:
	var best: Array = []
	var bd := rad
	var obbs: Array = []
	for tx in range(floori((pp.x - rad) / TILE), floori((pp.x + rad) / TILE) + 1):
		for tz in range(floori((pp.y - rad) / TILE), floori((pp.y + rad) / TILE) + 1):
			for bi in doc["tiles"].get("%d,%d" % [tx, tz], {}).get("b", []):
				var b: Array = doc["buildings"][bi]
				var o: Array = b[6]
				obbs.append(o)
				var dd := 0.0 if _in_obbs(pp, [o], 0.0) else pp.distance_to(Vector2(o[0], o[1]))
				var L := maxf(float(o[3]), float(o[4])); var W := minf(float(o[3]), float(o[4]))
				if dd < bd and float(b[2]) >= hmin and float(b[2]) <= hmax and L >= lmin and L <= lmax and W >= 7.0 and not used.has(bi) and not _hidden_b.has(int(bi)):
					bd = dd; best = [bi, o]
	if best.is_empty():
		return []
	return [best[0], best[1], obbs]


func _facade_spot(pp: Vector2, rad: float, hmin: float, hmax: float, lmin: float, lmax: float, used: Dictionary) -> Array:
	var nb := _near_bldg(pp, rad, hmin, hmax, lmin, lmax, used)
	if nb.is_empty():
		return []
	var best: Array = [nb[0], nb[1]]
	var obbs: Array = nb[2]
	var o: Array = best[1]
	var c := Vector2(o[0], o[1])
	var nr: Dictionary = graph.nearest_road(c, 80.0, 0)
	if nr.is_empty():
		return []
	var to_r := Vector2(nr["point"]) - c
	var a := float(o[2])
	var ax := Vector2(cos(a), sin(a)); var ay := Vector2(-ax.y, ax.x)
	var sides := [[ax, float(o[3]) * 0.5, float(o[4])], [-ax, float(o[3]) * 0.5, float(o[4])], [ay, float(o[4]) * 0.5, float(o[3])], [-ay, float(o[4]) * 0.5, float(o[3])]]
	var pick: Array = []
	for sd in sides:
		if sd[2] >= 7.0 and (pick.is_empty() or (sd[0] as Vector2).dot(to_r) > (pick[0] as Vector2).dot(to_r)):
			pick = sd
	if pick.is_empty():
		return []
	var n: Vector2 = pick[0]
	used[best[0]] = true
	return [c + n * (float(pick[1]) + 0.02), Vector2(n.y, -n.x), n, obbs]


## Qurilish maydonlari (359): OSM landuse=construction (Overture SHX ko'chirmasidan, o'yin koordinatalarida;
## tashkent.city da yo'q). Har biriga bo'sh joyda to'siqli maydon: beton karkas, minorali kran, vagon, qum.
const QURILISH := [
	[2213.5, 2470.2, 2323.9, 2321.9, 2019.8, 2093.7, 2025.5, 2230.4, 1948.5, 2224.4, 1944.3, 2301.2, 1939.4, 2311.9, 1979.8, 2320.4, 2117.9, 2323.2, 2173.4, 2319.4, 2160.1, 2432.7, 2196.6, 2442.6, 2195.1, 2465.9],
	[3217.7, 2049.5, 3286.1, 1989.1, 3285.1, 1930.8, 3206.9, 1711.8, 3178.3, 1660.8, 3090.1, 1695.5, 3068.9, 1709.8, 3047.7, 1731.3, 2965.4, 1779.7, 2895.9, 1850.2, 2962.5, 1960.3, 3007.7, 2046.8],
	[2925.1, 2009.8, 2915.1, 1915.1, 2794.0, 1942.4, 2804.2, 1971.8, 2884.0, 2039.9, 2900.9, 2010.3],
	[3840.0, 1249.3, 3834.7, 1209.5, 3825.3, 1188.5, 3804.2, 1164.5, 3765.8, 1136.0, 3677.3, 1234.9, 3682.3, 1271.1, 3805.8, 1358.9, 3830.7, 1322.0],
	[1061.1, 1467.5, 1054.5, 1456.3, 901.7, 1425.4, 882.7, 1517.8, 981.0, 1537.5, 989.9, 1521.8, 1005.5, 1506.1, 1031.2, 1495.7, 1054.8, 1494.5]
]
const QFENCE_COLS := [Color(0.24, 0.42, 0.66), Color(0.28, 0.48, 0.32), Color(0.86, 0.86, 0.82)]

func _qurilish_plan() -> void:
	for si in QURILISH.size():
		var poly := PackedVector2Array()
		for i in range(0, QURILISH[si].size(), 2):
			poly.append(Vector2(QURILISH[si][i], QURILISH[si][i + 1]))
		var bb := Rect2(poly[0], Vector2.ZERO)
		for q in poly:
			bb = bb.expand(q)
		var c0 := bb.get_center()
		if not play_rect.has_point(c0):
			continue
		var obbs: Array = []
		for tx in range(floori(bb.position.x / TILE) - 1, floori(bb.end.x / TILE) + 2):
			for tz in range(floori(bb.position.y / TILE) - 1, floori(bb.end.y / TILE) + 2):
				for bi in doc["tiles"].get("%d,%d" % [tx, tz], {}).get("b", []):
					if _hidden_b.has(int(bi)):
						continue
					var o: Array = doc["buildings"][bi][6]
					if bb.grow(30.0).has_point(Vector2(o[0], o[1])) and not obbs.has(o):
						obbs.append(o)
		for sz: Vector2 in [Vector2(40, 30), Vector2(30, 22)]:
			var spot := _free_spot(poly, obbs, c0, _long_axis(poly), sz.x, sz.y)
			if spot.is_empty():
				continue
			var c: Vector2 = spot[0]
			var ax: Vector2 = spot[1]
			var ay := Vector2(-ax.y, ax.x)
			var ok := true
			for i: float in [-0.5, 0.0, 0.5]:
				for j: float in [-0.5, 0.0, 0.5]:
					ok = ok and _off_road(c + ax * sz.x * i + ay * sz.y * j, 0.5)
			if not ok:
				continue
			var nr: Dictionary = graph.nearest_road(c, 120.0, 0)
			if not nr.is_empty() and (Vector2(nr["point"]) - c).dot(ay) < 0.0:
				ax = -ax; ay = -ay      # +z (darvoza) yo'l tomonga
			var k := sz.x / 40.0
			var lp := func(x: float, z: float) -> Vector2: return c + ax * x * k + ay * z * sz.y / 30.0
			_campus_add("mh/karkas", lp.call(-4.0, -2.0), ax, 1.0, Color(1, 1, 1, 0))
			_campus_add("mh/kran", lp.call(14.0, -8.0), -ax, 1.0, Color(1, 1, 1, 0))
			_campus_add("mh/bytovka", lp.call(12.0, 10.0), ax, 1.0, Color(0.85, 0.85, 0.82, 0))
			_campus_add("mh/qum", lp.call(-14.0, 10.0), ax, 1.0, Color(1, 1, 1, 0))
			var fc: Color = QFENCE_COLS[si % QFENCE_COLS.size()]
			var hl := sz.x / 2.0; var hw := sz.y / 2.0
			for side in 4:   # to'siq: har tomon 3 m panellar, old tomonda 6 m darvoza
				var sd: Vector2 = [ay, -ay, ax, -ax][side]
				var along: Vector2 = Vector2(sd.y, -sd.x)
				var half: float = hl if side < 2 else hw
				var dist: float = hw if side < 2 else hl
				var n := int(round(half * 2.0 / 3.0))
				for pi in n:
					var u := -half + (float(pi) + 0.5) * half * 2.0 / float(n)
					if side == 0 and absf(u) < 3.0:
						continue
					_campus_add("mh/qfence", c + sd * dist + along * u, along, half * 2.0 / float(n) / 3.0, fc)
			_tree_clear.append([c, sz.length() * 0.5 + 2.0])
			break


## Poliklinika / klinika (350): POI ga eng yaqin bino fasadiga, ko'cha tomoniga kirish (ayvon, pandus, eshik, xoch).
## Mahalla idorasi (351): mahalla POI atrofidagi past binoga ayvonli kirish, nom taxtasi, oldida bayroq.
func _clinic_plan() -> void:
	var used := {}
	var choys: Array = []   # bir guzarda bitta choyxona
	var ustas: Array = []
	for poi in doc["pois"]:
		var pp := Vector2(poi["p"][0], poi["p"][1])
		if not HOUSE_KIT_AREA.has_point(pp) or not play_rect.has_point(pp):
			continue
		var nm := str(poi.get("name", "")).to_lower()
		if poi["kind"] in ["clinic", "doctors", "hospital"]:
			var f := _facade_spot(pp, 25.0, 3.5, 999.0, 8.0, 999.0, used)
			if f.is_empty():
				continue
			var state := nm.contains("поликлиник") or nm.contains("poliklinika") or nm.contains("oilaviy") or nm.contains("семейн") or nm.contains("рмо")
			_campus_add("mh/clinic", f[0], f[1], 1.0, Color(0.15, 0.55, 0.32) if state else Color(0.16, 0.4, 0.75))
		elif poi["kind"] == "bakery" and not nm.contains("kiosk") and not nm.contains("ряды"):
			var f := _facade_spot(pp, 30.0, 2.5, 999.0, 6.0, 999.0, used)
			if not f.is_empty() and _off_road(f[0] + f[2] * 2.5, 0.0):
				_campus_add("mh/novvoy", f[0], f[1], 1.0, Color(1, 1, 1, 0))
		elif poi["kind"] == "butcher" or nm.contains("qassob") or nm.contains("мясн"):
			var f := _facade_spot(pp, 30.0, 2.5, 999.0, 6.0, 999.0, used)
			if not f.is_empty() and _off_road(f[0] + f[2] * 2.5, 0.0):   # peshtaxta trotuarga chiqmasin
				_campus_add("mh/qassob", f[0], f[1], 1.0, Color(1, 1, 1, 0))
		elif poi["kind"] in ["car_repair", "tyres"]:
			var f := _facade_spot(pp, 30.0, 2.5, 12.0, 8.0, 999.0, used)
			var near := f.is_empty() or not _off_road(f[0] + f[2] * 4.5, 0.0)
			for q: Vector2 in ustas:
				near = near or q.distance_to(f[0]) < 12.0   # bir devor ikki binoniki bo'lsa, ikkinchisi ustiga tushmasin
			if not near:
				_campus_add("mh/ustaxona", f[0], f[1], 1.0, Color(1, 1, 1, 0))
				ustas.append(f[0])
		elif poi["kind"] == "sauna" or nm.contains("hammom") or nm.contains("баня"):
			var nb := _near_bldg(pp, 40.0, 2.5, 9.0, 9.0, 30.0, used)
			if not nb.is_empty():
				used[nb[0]] = true
				_kit_swap[int(nb[0])] = "mh/hammom"
		elif (poi["kind"] == "neighbourhood" and nm.contains("mahalla")) or (poi["kind"] == "community_centre" and nm.contains("махал")):
			var f := _facade_spot(pp, 110.0, 2.5, 9.0, 9.0, 35.0, used)
			if f.is_empty():
				continue
			_campus_add("mh/mfy", f[0], f[1], 1.0, Color.WHITE)
			var n: Vector2 = f[2]
			for side: float in [3.8, -3.8]:
				var q: Vector2 = f[0] + n * 4.5 + f[1] * side
				var nq: Dictionary = graph.nearest_road(q, 30.0, 0)
				var off_road: bool = nq.is_empty() or absf(float(nq["off"])) > graph.carriage_width(nq["edge"]) / 2.0 + graph.e_sw[nq["edge"]] + 1.0
				if off_road and not _in_obbs(q, f[3], 1.0):
					_campus_add("mh/flag", q, f[1], 1.0, Color(1, 1, 1, 0.5))
					break
			var near := false
			for q: Vector2 in choys:
				near = near or q.distance_to(f[0]) < 150.0
			var cs := [] if near else _choy_spot(f[0], f[3])
			if not cs.is_empty():
				_campus_add("mh/choyxona", cs[0], cs[1], 1.0, Color(1, 1, 1, 0))
				choys.append(f[0])


func _off_road(q: Vector2, pad: float) -> bool:
	var nq: Dictionary = graph.nearest_road(q, 30.0, 0)
	return nq.is_empty() or absf(float(nq["off"])) > graph.carriage_width(nq["edge"]) / 2.0 + graph.e_sw[nq["edge"]] + pad


## Guzar choyxonasi (353): mahalla idorasi yonida ko'chaga qaragan 15 x 11 m bo'sh joy (binolar, devorlar,
## yo'l, boshqa qo'yilgan narsalardan xoli); [markaz, x o'qi] yoki [].
func _choy_spot(c0: Vector2, obbs: Array) -> Array:
	var segs: Array = []
	for tx in range(floori((c0.x - 80.0) / TILE), floori((c0.x + 80.0) / TILE) + 1):
		for tz in range(floori((c0.y - 80.0) / TILE), floori((c0.y + 80.0) / TILE) + 1):
			for li in doc["tiles"].get("%d,%d" % [tx, tz], {}).get("l", []):
				var l: Dictionary = doc["lines"][li]
				if l["k"] in ["mwall", "wall", "fence"]:
					var pts := P(l["pts"])
					for i in pts.size() - 1:
						if pts[i].distance_to(pts[i + 1]) < 80.0 and pts[i].distance_to(c0) < 120.0:
							segs.append([pts[i], pts[i + 1]])
	for r: float in [12.0, 18.0, 24.0, 30.0, 38.0, 46.0, 55.0]:
		var n_a := int(TAU * r / 6.0)
		for i in n_a:
			var c: Vector2 = c0 + Vector2.from_angle(TAU * i / n_a) * r
			var nr: Dictionary = graph.nearest_road(c, 25.0, 0)
			if nr.is_empty():
				continue
			var fz: Vector2 = ((nr["point"] as Vector2) - c).normalized()
			var ax := Vector2(fz.y, -fz.x)
			var ok := true
			for gx in 6:
				for gz in 5:
					var q: Vector2 = c + ax * (-7.5 + gx * 3.0) + fz * (-5.5 + gz * 2.75)
					if not _off_road(q, 1.5) or _in_obbs(q, obbs, 1.0):
						ok = false; break
					for sg in segs:
						if Geometry2D.get_closest_point_to_segment(q, sg[0], sg[1]).distance_to(q) < 1.2:
							ok = false; break
					for tc in _tree_clear:
						if float(tc[1]) >= 1.5 and (tc[0] as Vector2).distance_to(q) < float(tc[1]) + 1.0:
							ok = false; break
					if not ok:
						break
				if not ok:
					break
			if ok:
				return [c, ax]
	return []


func _campus_add(key: String, c: Vector2, ax: Vector2, s: float, col: Color) -> void:
	var tk := tile_key(c)
	if not _campus_spots.has(tk):
		_campus_spots[tk] = []
	var t := Transform3D(Basis(Vector3(ax.x, 0, ax.y) * s, Vector3.UP, Vector3(-ax.y, 0, ax.x) * s), Vector3(c.x, 0, c.y))
	_campus_spots[tk].append([key, t, col])
	var r: float = {"mh/pitch": 18.0, "mh/veranda": 4.5, "mh/flag": 1.5, "mh/cgate": 5.0, "mh/clinic": 4.0, "mh/mfy": 4.0, "mh/choyxona": 8.5, "mh/novvoy": 3.0, "mh/qassob": 3.0, "mh/ustaxona": 4.5, "mh/karkas": 11.0, "mh/kran": 2.5, "mh/bytovka": 3.5, "mh/qum": 3.0, "mh/qfence": 1.0}.get(key, 3.0) * s
	_tree_clear.append([c, r])


func _tile_campus(node: Node3D, k: String) -> void:
	var items: Array = _campus_spots.get(k, []) if layers >= 6 else []
	if items.is_empty() or not kit.ok or not kit.meshes.has("mh/pitch"):
		return
	var gb = kit.new_batch()
	var placed := {}
	var faces: PackedVector3Array = node.get_meta("faces", PackedVector3Array())
	for it in items:
		var t: Transform3D = it[1]
		var c := Vector2(t.origin.x, t.origin.z)
		var ang := atan2(t.basis.x.z, t.basis.x.x)
		if str(it[0]).begins_with("mh/"):
			gb.set_cell(c)
			gb.put(it[0], t, it[2])
			if it[0] == "mh/veranda":   # orqa va yon devorlar to'sadi
				var z2 := Vector2(t.basis.z.x, t.basis.z.z)
				var x2 := Vector2(t.basis.x.x, t.basis.x.z)
				faces.append_array(_box_faces(c - z2 * 1.43, ang, 6.0, 0.15, 2.7))
				for sx: float in [-1.0, 1.0]:
					faces.append_array(_box_faces(c + x2 * 2.93 * sx, ang, 0.15, 3.0, 2.7))
			elif it[0] == "mh/cgate":
				var x2 := Vector2(t.basis.x.x, t.basis.x.z)
				for sx: float in [-2.85, 2.85]:
					faces.append_array(_box_faces(c + x2 * sx, ang, 0.6, 0.6, 2.6))
			elif it[0] == "mh/flag":
				faces.append_array(_box_faces(c, ang, 1.4, 1.4, 0.4))
			elif it[0] == "mh/qassob" or it[0] == "mh/ustaxona":   # peshtaxta / ko'targich ustunlari
				var x2 := Vector2(t.basis.x.x, t.basis.x.z)
				var z2 := Vector2(t.basis.z.x, t.basis.z.z)
				if it[0] == "mh/qassob":
					faces.append_array(_box_faces(c + x2 * -0.45 + z2 * 0.48, ang, 2.9, 0.95, 1.3))
				else:
					for sx: float in [-1.5, 1.5]:
						faces.append_array(_box_faces(c + x2 * sx + z2 * 0.55, ang, 0.3, 0.3, 3.2))
					faces.append_array(_box_faces(c + x2 * -1.6 + z2 * 2.9, ang, 1.3, 0.7, 0.95))
			elif it[0] in ["mh/karkas", "mh/kran", "mh/bytovka", "mh/qfence"]:   # qurilish maydoni
				var x2 := Vector2(t.basis.x.x, t.basis.x.z)
				var z2 := Vector2(t.basis.z.x, t.basis.z.z)
				if it[0] == "mh/karkas":
					for cx: float in [-9.0, -3.0, 3.0, 9.0]:
						for cz: float in [-6.0, 0.0, 6.0]:
							faces.append_array(_box_faces(c + x2 * cx + z2 * cz, ang, 0.4, 0.4, 13.6))
					faces.append_array(_box_faces(c + x2 * -1.1 + z2 * -4.85, ang, 3.0, 2.9, 15.6))
					faces.append_array(_box_faces(c + x2 * -9.0, ang, 0.3, 11.6, 2.2))
				elif it[0] == "mh/kran":
					faces.append_array(_box_faces(c, ang, 4.0, 4.0, 3.0))
				elif it[0] == "mh/bytovka":
					faces.append_array(_box_faces(c, ang, 6.0, 2.4, 2.9))
				else:
					faces.append_array(_box_faces(c, ang, 3.0 * x2.length(), 0.12, 2.3))
			elif it[0] == "mh/novvoy":   # tandir + peshtaxta
				var x2 := Vector2(t.basis.x.x, t.basis.x.z)
				var z2 := Vector2(t.basis.z.x, t.basis.z.z)
				faces.append_array(_box_faces(c + x2 * -0.25 + z2 * 0.75, ang, 4.4, 1.5, 1.2))
			elif it[0] == "mh/choyxona":   # oshxona, orqa devor, so'rilar
				var x2 := Vector2(t.basis.x.x, t.basis.x.z)
				var z2 := Vector2(t.basis.z.x, t.basis.z.z)
				for bx: Array in [[-4.5, -3.3, 5.0, 3.4, 3.3], [2.5, -4.88, 9.0, 0.3, 3.3], [-4.4, 2.6, 2.4, 2.0, 0.85],
						[0.0, 2.6, 2.4, 2.0, 0.85], [4.4, 2.6, 2.4, 2.0, 0.85], [4.4, -2.4, 2.4, 2.0, 0.85], [2.05, -4.4, 3.9, 0.7, 1.3]]:
					faces.append_array(_box_faces(c + x2 * float(bx[0]) + z2 * float(bx[1]), ang, bx[2], bx[3], bx[4]))
		else:
			if props == null:
				props = Props.new()
			_put(placed, it[0], t)
	node.set_meta("faces", faces)
	if not gb.xf.is_empty():
		kit.emit(gb, node, 450.0)
	if not placed.is_empty():
		props.emit(node, placed, 240.0)


## Trotuar bo'yidagi past butalar: barg kartalari, kichik masshtab, soyasiz, 220 m gacha.
func _tile_bushes(node: Node3D, bushes: Array[Vector2], rects: Array, r: RandomNumberGenerator) -> void:
	var xs: Array = []
	var cols: Array = []
	for p in bushes:
		if _tree_blocked(p) or _tree_on_road(p) or _in_obbs(p, rects, 1.0):
			continue
		var s := r.randf_range(0.3, 0.4)
		xs.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3(s, s * 0.8, s)), Vector3(p.x, 0.95, p.y)))
		cols.append(Color(0.2, 0.36, 0.15).lerp(Color(0.3, 0.44, 0.18), r.randf()))
	if xs.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = crown_far[1]
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, _th(xs[i]))
		mm.set_instance_color(i, cols[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = leaf_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 220.0
	mi.visibility_range_end_margin = 20.0
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	node.add_child(mi)


## Maydonlar (Amir Temur haykali atrofi) va qo'lda quriladigan joylarda daraxt o'smaydi.
var _tree_clear: Array = []
var tree_extra: Array = []     # [Vector2, TreeKit species] planted by landmark grounds (osm_landmarks .col 'T' lines); not cleared
func _tree_blocked(p: Vector2) -> bool:
	# Amir Temur xiyobonlari: haykaldan 8 ta radial yo'lak (daraxtsiz, 7 m eni)
	var dl := p.length()
	if dl < 175.0:
		var a := fposmod(p.angle() + PI / 8.0, PI / 4.0) - PI / 8.0
		if absf(sin(a)) * dl < 3.5:
			return true
	for c in _tree_clear:
		if p.distance_to(c[0]) < c[1]:
			return true
	return false


## To'g'ri to'rtburchakka yaqinlik: maydon / OBB maydoni.
func _rectness(poly: PackedVector2Array, obb: Array) -> float:
	var a := 0.0
	for i in poly.size():
		var p0 := poly[i]
		var p1 := poly[(i + 1) % poly.size()]
		a += p0.x * p1.y - p1.x * p0.y
	return absf(a) * 0.5 / maxf(float(obb[3]) * float(obb[4]), 1.0)


## Daraxt qatnov qismi yoki trotuar ustida emasmi (ikki qismli ko'chalarda qo'shni qism ham tekshiriladi).
## Ikki bir tomonlama OSM chizig'i bilan chizilgan ko'chalar: OSM chiziqlari bizning qatnov kengligimizdan
## yaqinroq bo'lsa ikki lenta ustma-ust tushib z-fighting chiqaradi (chiziqlar mayda bo'laklarga to'ziydi).
## Har chiziq o'ngga (tashqariga) ustma-ustlikning yarmicha suriladi (ko'pi bilan 2 m): ikkalasi o'rtada tegadi.
## Qirra nuqtalari o'zi suriladi, shuning uchun transport, piyoda, GPS ham shu chiziq bo'ylab yuradi.
func _separate_twins() -> void:
	var shifts := {}
	for e in graph.e_len.size():
		if graph.e_out(e) or int(graph.e_bk[e]) != 0 or int(graph.e_f[e]) == 0 or float(graph.e_len[e]) < 15.0:
			continue
		var cw: float = graph.carriage_width(e)
		var best := 0.0
		for fr in [0.25, 0.5, 0.75]:
			var sp: Array = RoadGraph.sample(graph.e_pts[e], float(graph.e_len[e]) * fr)
			var q: Vector2 = sp[0]
			var dir: Vector2 = sp[1]
			for e2 in graph.edges_near(q, cw + 14.0):
				if e2 == e or int(graph.e_bk[e2]) != 0 or int(graph.e_f[e2]) == 0:
					continue
				var ln: PackedVector2Array = graph.e_pts[e2]
				for k in ln.size() - 1:
					var ab := ln[k + 1] - ln[k]
					var l2 := ab.length_squared()
					if l2 < 0.0001:
						continue
					var t := clampf((q - ln[k]).dot(ab) / l2, 0.0, 1.0)
					var c := ln[k] + ab * t
					var D := q.distance_to(c)
					if D < 2.0 or ab.normalized().dot(dir) > -0.6 or dir.cross(c - q) > 0.0:
						continue      # bir xil yo'nalish, deyarli bir chiziq yoki o'ng tomonda: egizak emas
					var ov: float = (cw + graph.carriage_width(e2)) / 2.0 - D
					best = maxf(best, ov)
		if best > 0.2:
			shifts[e] = minf(best / 2.0 + 0.05, 2.0)
	for e in shifts:
		graph.e_pts[e] = RoadGraph.offset_line(graph.e_pts[e], float(shifts[e]))
	stats["twin_shift"] = shifts.size()


## p boshqa, eni cw dan kam bo'lmagan ko'chaning qatnov qismi ichidami (skip qirrasidan tashqari).
func _under_road(p: Vector2, skip: int, cw: float) -> bool:
	for e in graph.edges_near(p, 25.0):
		if e == skip or graph.carriage_width(e) < cw or (graph.carriage_width(e) == cw and e > skip):
			continue     # teng enda faqat bittasi (katta raqamlisi) pastga tushadi
		var lim: float = graph.carriage_width(e) / 2.0
		var line: PackedVector2Array = graph.e_pts[e]
		for k in line.size() - 1:
			var a := line[k]
			var ab := line[k + 1] - a
			var L2 := ab.length_squared()
			if L2 < 0.0001:
				continue
			var t := clampf((p - a).dot(ab) / L2, 0.0, 1.0)
			if p.distance_to(a + ab * t) < lim:
				return true
	return false


func _tree_on_road(p: Vector2, walk := true, skip := -1) -> bool:
	for e in graph.edges_near(p, 25.0):
		if e == skip:
			continue
		var lim: float = graph.carriage_width(e) / 2.0 + (graph.e_sw[e] + 0.4 if walk else 0.3)
		var med: float = graph.e_med[e]
		var line: PackedVector2Array = graph.e_pts[e]
		for k in line.size() - 1:
			var a := line[k]
			var ab := line[k + 1] - a
			var L2 := ab.length_squared()
			if L2 < 0.0001:
				continue
			var t := clampf((p - a).dot(ab) / L2, 0.0, 1.0)
			var d := p.distance_to(a + ab * t)
			if d < lim and not (med >= 3.0 and d < med / 2.0 - 0.6):
				return true
	return false


## Chorraha burchak plitkasi: qavariq qobiqdan yaqin atrofdagi har bir ko'chaning qatnov qismi
## va chorraha asfalti kesib tashlanadi. Teshik chiqadigan kesish (kesuvchi butunlay ichida) o'tkazib yuboriladi.
func _corner_pave(hull: PackedVector2Array, jpoly: PackedVector2Array) -> Array:
	var c := Vector2.ZERO
	for q in hull:
		c += q
	c /= float(hull.size())
	var R := 0.0
	for q in hull:
		R = maxf(R, q.distance_to(c))
	var cutters: Array = []
	var seen := {}
	for e in graph.edges_near(c, R + 10.0):
		# ko'p tugunli chorrahada qo'shni chorrahaning asfalti ham kesiladi: aks holda burchak plitkasi
		# chorraha o'rtasida orolcha bo'lib qolardi (defekt median_chorrahada, Samarqand darvoza)
		for nd: int in [graph.e_a[e], graph.e_b[e]]:
			if _junction_of_node.has(nd) and not seen.has(nd):
				seen[nd] = true
				var oj: Dictionary = _junction_of_node[nd]
				var jp := _junction_poly(nd, P(oj["poly"]))
				if jp.size() >= 3:
					cutters.append(jp)
		var line: PackedVector2Array = graph.e_pts[e]
		var L: float = graph.e_len[e]
		var s := _proj_on(line, c)
		var sub := _sub(line, maxf(0.0, s - R - 25.0), minf(L, s + R + 25.0))
		if sub.size() < 2:
			continue
		var hw: float = graph.carriage_width(e) / 2.0 + 0.05
		var lft := RoadGraph.offset_line(sub, hw)
		var rgt := RoadGraph.offset_line(sub, -hw)
		rgt.reverse()
		var cp := lft + rgt
		if cp.size() >= 3:
			cutters.append(cp)
	cutters.append(jpoly)
	var polys: Array = [hull]
	for cut in cutters:
		var nxt: Array = []
		for pg in polys:
			var res := Geometry2D.clip_polygons(pg, cut)
			var hole := false
			if res.size() >= 2:
				for a in res.size():
					for b in res.size():
						if a != b and Geometry2D.is_point_in_polygon((res[a] as PackedVector2Array)[0], res[b]):
							hole = true
			if hole:
				nxt.append(pg)
			else:
				for r in res:
					if (r as PackedVector2Array).size() >= 3 and absf(_area(r)) > 0.5:
						nxt.append(r)
		polys = nxt
	return polys


static func _area(pg: PackedVector2Array) -> float:
	var a := 0.0
	for i in pg.size():
		var p0 := pg[i]
		var p1 := pg[(i + 1) % pg.size()]
		a += p0.x * p1.y - p1.x * p0.y
	return a * 0.5



## Zebra faqat o'z qatnov qismida: chorraha murakkab bo'lib, zebra joyi boshqa ko'chaning ustiga tushsa chizilmaydi.
## Shayxontohurda zebra faqat OSM dagi haqiqiy piyoda o'tish joyi bor joyda (12 m ichida, belgili yoki svetoforli).
func _zebra_real(line: PackedVector2Array, d: float, cls: int) -> bool:
	if cls == 0:
		return true
	var q: Vector2 = RoadGraph.sample(line, d)[0]
	for c in _crossings_near(q, 12.0):
		if int(c[2]) >= 1:
			return true
	return false


var _cross_grid := {}
var _cross_on_edge := {}   # edge -> PackedFloat32Array: o'rtadagi zebralarning chiziq bo'yicha masofasi

## OSM crossings (build_city.py "crossings": [x, z, tur]) 64 m katakli to'rda; asosiy oqimda quriladi.
func _crossings_near(p: Vector2, r: float) -> Array:
	var out := []
	var c := Vector2i(floori(p.x / 64.0), floori(p.y / 64.0))
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			for q in _cross_grid.get(c + Vector2i(dx, dy), []):
				if Vector2(q[0], q[1]).distance_to(p) < r:
					out.append(q)
	return out


func _build_cross_grid() -> void:
	for q in doc.get("crossings", []):
		var kk := Vector2i(floori(float(q[0]) / 64.0), floori(float(q[1]) / 64.0))
		if not _cross_grid.has(kk):
			_cross_grid[kk] = []
		(_cross_grid[kk] as Array).append(q)
	for cell in _cross_grid.values():
		for q in cell:
			var r := _mid_cross(q)
			if not r.is_empty():
				var e: int = r["edge"]
				if not _cross_on_edge.has(e):
					_cross_on_edge[e] = PackedFloat32Array()
				_cross_on_edge[e].append(r["dist"])


## yo'l o'rtasidagi (chorrahadan uzoq) haqiqiy zebra: nearest_road natijasi yoki {} (chizilmaydi / shader o'zi chizadi)
func _mid_cross(q: Array) -> Dictionary:
	var p := Vector2(q[0], q[1])
	if int(q[2]) < 1 or not SHX.has_point(p):
		return {}
	var r: Dictionary = graph.nearest_road(p, 8.0, 1)
	if r.is_empty():
		return {}
	var e: int = r["edge"]
	if road_cls(e) < 3 or graph.e_sw[e] <= 0.0:
		return {}
	var pt: Vector2 = r["point"]
	var cut: Vector2 = graph.e_cut[e]
	if pt.distance_to(graph.node_pos[graph.e_a[e]]) < cut.x + 6.0 or pt.distance_to(graph.node_pos[graph.e_b[e]]) < cut.y + 6.0:
		return {}
	return r


var _zebra_mat: StandardMaterial3D

## Chorrahadan uzoqdagi haqiqiy zebralar (ko'cha o'rtasida, maktab, bozor, masjid oldida): yo'l ustiga oq yo'llar.
func _tile_crossings(node: Node3D, k: String) -> void:
	if _cross_grid.is_empty():
		return
	var zm := _Mesh.new()
	var tk := k.split(",")
	var c0 := Vector2(float(tk[0]) * TILE, float(tk[1]) * TILE)
	var seen := {}
	for cx in range(floori(c0.x / 64.0), floori((c0.x + TILE) / 64.0) + 1):
		for cy in range(floori(c0.y / 64.0), floori((c0.y + TILE) / 64.0) + 1):
			for q in _cross_grid.get(Vector2i(cx, cy), []):
				var p := Vector2(q[0], q[1])
				if tile_key(p) != k or seen.has(p):
					continue
				seen[p] = true
				var r := _mid_cross(q)
				if r.is_empty():
					continue
				var e: int = r["edge"]
				var pt: Vector2 = r["point"]
				var d: Vector2 = r["dir"]
				var rt := Vector2(-d.y, d.x)
				var hw: float = graph.carriage_width(e) * 0.5 - 0.4
				var x := -hw
				while x < hw - 0.3:
					var a := pt + rt * x - d * 1.7
					var b := pt + rt * (x + 0.5) - d * 1.7
					var poly := PackedVector2Array([a, b, b + d * 3.4, a + d * 3.4])
					zm.tris(poly, PackedInt32Array([0, 1, 2, 0, 2, 3]), Y_ROAD + 0.006)
					x += 1.1
	if zm.v.is_empty():
		return
	if _zebra_mat == null:
		_zebra_mat = StandardMaterial3D.new()
		_zebra_mat.albedo_texture = noise_color(0.09, Color(0.62, 0.62, 0.6), Color(0.86, 0.86, 0.82), 128)
		_zebra_mat.uv1_triplanar = true
		_zebra_mat.uv1_world_triplanar = true
		_zebra_mat.uv1_scale = Vector3(0.4, 0.4, 0.4)
		_zebra_mat.roughness = 0.7
	var mi := _add_mesh(node, zm.commit(), _zebra_mat, false)
	if mi:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _zebra_ok(line: PackedVector2Array, d: float, e: int) -> bool:
	var sp: Array = RoadGraph.sample(line, d)
	var q: Vector2 = sp[0]
	var rt := Vector2(-(sp[1] as Vector2).y, (sp[1] as Vector2).x)
	var hw: float = graph.carriage_width(e) * 0.5
	for o: float in [0.0, hw * 0.8, -hw * 0.8]:
		if _tree_on_road(q + rt * o, false, e):
			return false
	return true


## Ikki chiziqli prospektning ichki (chap) tomoni: har ~3 m da qarama-qarshi qatnov qismigacha bo'lgan tirqish
## o'lchanadi (12 m gacha). Nuqtalarning yarmidan ko'pida topilsa: bordyur + tirqishning yarmigacha ajratgich
## (o't), qolgan nuqtalarga qo'shni qiymat. true = ajratgich chizildi (trotuar kerak emas).
func _inner_median(line: PackedVector2Array, cw: float, e: int, curb_m: _Mesh, med_m: _Mesh, bank_m: _Mesh = null, fill_m: _Mesh = null, cls := 0) -> bool:
	var L := 0.0
	for i in line.size() - 1:
		L += line[i].distance_to(line[i + 1])
	if L < 4.0:
		return false
	var n := maxi(2, ceili(L / 3.0) + 1)
	var pts := PackedVector2Array()
	var gaps := PackedFloat32Array()
	var found := 0
	var hw := cw / 2.0
	for i in n:
		var sp: Array = RoadGraph.sample(line, L * float(i) / (n - 1))
		var q: Vector2 = sp[0]
		var lf := Vector2((sp[1] as Vector2).y, -(sp[1] as Vector2).x)
		pts.append(q)
		var g := -1.0
		var x := 0.25
		while x <= 12.0:
			if _tree_on_road(q + lf * (hw + x), false, e):
				g = x
				break
			x += 0.25
		gaps.append(g)
		if g >= 0.0:
			found += 1
	if found * 2 < n:
		return false
	var last := -1.0
	for i in n:
		if gaps[i] >= 0.0:
			last = gaps[i]
		elif last >= 0.0:
			gaps[i] = last
	for i in range(n - 1, -1, -1):
		if gaps[i] >= 0.0:
			last = gaps[i]
		else:
			gaps[i] = last
	# ikki qatnov qismi yaqinlashgan uchlarda (oraliq < NOSE) ajratgich o'tkir pona bo'lib chorrahaga kirardi: u yerda
	# oraliq asfalt bilan to'ldiriladi, ajratgich esa to'mtoq uch bilan (bordyur yopiq) tugaydi
	const NOSE := 1.2
	var N := RoadGraph.offset_line(pts, 1.0)
	var runs: Array = []
	var cur := PackedInt32Array()
	for i in n:
		if gaps[i] >= NOSE:
			cur.append(i)
		else:
			if cur.size() >= 2:
				runs.append(cur)
			cur = PackedInt32Array()
	if cur.size() >= 2:
		runs.append(cur)
	if fill_m:
		for i in n - 1:
			if gaps[i] >= NOSE and gaps[i + 1] >= NOSE:
				continue
			var n0 := N[i] - pts[i]; var n1 := N[i + 1] - pts[i + 1]
			var h0 := gaps[i] * 0.5 + 0.15; var h1 := gaps[i + 1] * 0.5 + 0.15
			var q := PackedVector2Array([pts[i] + n0 * -hw, pts[i + 1] + n1 * -hw, pts[i + 1] + n1 * (-hw - h1), pts[i] + n0 * (-hw - h0)])
			fill_m.tris(q, PackedInt32Array([0, 1, 2, 0, 2, 3]), Y_ROAD - 0.007, cls)
	for run: PackedInt32Array in runs:
		var rp := PackedVector2Array()
		var kl := PackedFloat32Array(); var kr := PackedFloat32Array()
		var ml := PackedFloat32Array(); var mr := PackedFloat32Array()
		for i in run:
			var half := gaps[i] * 0.5
			rp.append(pts[i])
			kl.append(-hw - 0.2); kr.append(-hw)
			ml.append(-hw - half - 0.15); mr.append(-hw - 0.2)   # 0.15 m ustma-ust: ikki yarim o'rtasida qora chiziq qolmasin
		curb_m.vribbon(rp, kl, kr, Y_WALK + 0.01)
		curb_m.wall(rp, -hw, Y_ROAD, Y_WALK + 0.01, false)
		med_m.vribbon(rp, ml, mr, Y_WALK)
		for ei: int in [run[0], run[run.size() - 1]]:     # to'mtoq uchning ko'ndalang bordyur devori
			var nn := N[ei] - pts[ei]
			var cap := PackedVector2Array([pts[ei] + nn * -hw, pts[ei] + nn * (-hw - gaps[ei] * 0.5 - 0.15)])
			curb_m.wall(cap, 0.0, Y_ROAD, Y_WALK + 0.01, false)
			curb_m.wall(cap, 0.0, Y_ROAD, Y_WALK + 0.01, true)
	if bank_m:   # qishda ajratgich bordyuri bo'yida qor uyumi (yo'l tomonida)
		var dp := _bank_line(pts)
		bank_m.ribbon(dp, -hw, -hw + 0.32, Y_ROAD - 0.03, Color(0, 1, 0))
		bank_m.ribbon(dp, -hw + 0.32, -hw + BANK_W, Y_ROAD - 0.03, Color(0, 0, 0))
	return true


## Trotuar bo'laklari: chiziq bo'ylab 2 m qadam, trotuarning ichki/o'rta/tashqi nuqtasi boshqa qirraning
## qatnov qismiga tushsa o'sha joy kesiladi. Natija: [boshi, oxiri] juftlari (chiziq uzunligi bo'yicha).
func _walk_runs(line: PackedVector2Array, off_mid: float, off_in: float, off_out: float, e: int) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var L := 0.0
	for i in line.size() - 1:
		L += line[i].distance_to(line[i + 1])
	if L < 0.5:
		return out
	var n := maxi(1, ceili(L / 2.0))
	var step := L / n
	var ok := PackedByteArray()
	ok.resize(n + 1)
	for i in n + 1:
		var sp: Array = RoadGraph.sample(line, minf(i * step, L))
		var q: Vector2 = sp[0]
		var rt := Vector2(-(sp[1] as Vector2).y, (sp[1] as Vector2).x)
		var bad := false
		for o: float in [off_in, off_mid, off_out]:
			if _tree_on_road(q + rt * o, false, e):
				bad = true
				break
		ok[i] = 0 if bad else 1
	var start := -1.0
	for i in n + 1:
		# chegaradagi yarim qadam boshqa yo'l ustiga chiqib qolardi (140 hisobotidagi 32 nuqta): 0.3 m bilan to'xtaymiz
		if ok[i] == 1 and start < 0.0:
			start = maxf(0.0, i * step - 0.3) if i > 0 else 0.0
		elif ok[i] == 0 and start >= 0.0:
			var en := (i - 1) * step + 0.3
			if en - start > 1.2:
				out.append(Vector2(start, en))
			start = -1.0
	if start >= 0.0 and L - start > 1.2:
		out.append(Vector2(start, L))
	return out


func _in_obbs(p: Vector2, rects: Array, pad: float) -> bool:
	for o in rects:
		var d := p - Vector2(float(o[0]), float(o[1]))
		var ang := float(o[2])
		var ax := Vector2(cos(ang), sin(ang))
		if absf(d.dot(ax)) < float(o[3]) / 2.0 + pad and absf(d.cross(ax)) < float(o[4]) / 2.0 + pad:
			return true
	return false


# ============================================================ chiroqlar

var _glow_mesh: QuadMesh
var _glow_mat: ShaderMaterial

## Uzoqdagi chiroqlar (haqiqiy yorug'lik faqat eng yaqin 24 tasida): har chiroq ostida yerga yotgan iliq yorug'lik
## dog'i (12-18 ro'yxat 18). Tunda yonadi, yaqinda (haqiqiy SpotLight bor joyda) so'nadi, ikki marta yorishmasin.
var _plaza_glow_mesh: QuadMesh
var _plaza_glow_mat: ShaderMaterial
## plaza = true: piyoda maydon chiroqlari (Hast Imom va b.). Dog' yaqinda ham qoladi: 24 ta SpotLight
## asosan ko'cha chiroqlariga ketadi, maydon esa yaqindan ham yoritilgan ko'rinishi kerak.
func _lamp_glow(node: Node3D, pts: Array, plaza := false) -> void:
	if pts.is_empty():
		return
	if _glow_mesh == null:
		_glow_mesh = QuadMesh.new()
		_glow_mesh.size = Vector2(15.0, 15.0)
		_glow_mesh.orientation = PlaneMesh.FACE_Y
		_glow_mat = ShaderMaterial.new()
		_glow_mat.shader = preload("res://scripts/shaders/lamp_glow.gdshader")
		_glow_mesh.material = _glow_mat
	if plaza and _plaza_glow_mesh == null:
		_plaza_glow_mesh = QuadMesh.new()
		_plaza_glow_mesh.size = Vector2(17.0, 17.0)
		_plaza_glow_mesh.orientation = PlaneMesh.FACE_Y
		_plaza_glow_mat = ShaderMaterial.new()
		_plaza_glow_mat.shader = _glow_mat.shader
		_plaza_glow_mat.set_shader_parameter("near_min", 0.7)
		_plaza_glow_mat.set_shader_parameter("gain", 0.55)
		_plaza_glow_mesh.material = _plaza_glow_mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _plaza_glow_mesh if plaza else _glow_mesh
	mm.instance_count = pts.size()
	for i in pts.size():
		var q: Vector3 = pts[i]
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.rotated(Vector3.UP, float(i) * 1.7), q + Vector3(0, Y_WALK + 0.04, 0)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 900.0
	node.add_child(mi)


func _lamps_init() -> void:
	lamp_mat = StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(1.0, 0.85, 0.6)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.8, 0.5)
	lamp_mat.emission_energy_multiplier = 0.0
	for i in 32:
		# pastga qaragan konus (LED ko'cha chirog'i): yerda aniq yorug'lik dog'i, devorlarni ortiqcha yoritmaydi
		var l := SpotLight3D.new()
		l.rotation_degrees = Vector3(-90, 0, 0)
		l.spot_range = 22.0
		l.spot_angle = 66.0
		l.spot_angle_attenuation = 0.7
		l.spot_attenuation = 0.8
		l.light_color = Color(1.0, 0.84, 0.62)
		l.light_energy = 0.0
		l.set_meta("e", 12.0)   # tools/qa/lamp_test.gd (Forward+) bilan tanlangan
		l.visible = false
		add_child(l)
		lamps.append(l)
	lamp_h = 8.35


var _pud_w := 0.0
var _pud_t := 0


## Berk ko'cha uchi: qatnov qismi yarim doira (radius = yarim kenglik), bordyur halqasi va trotuar halqasi.
func _dead_end_cap(line: PackedVector2Array, at_end: bool, cw: float, sw: float, cls: int, road: _Mesh, walk: _Mesh, curb: _Mesh) -> void:
	var n := line.size()
	var P: Vector2 = line[n - 1] if at_end else line[0]
	var o: Vector2 = (line[n - 1] - line[n - 2]).normalized() if at_end else (line[0] - line[1]).normalized()
	var rt := Vector2(-o.y, o.x)
	var R := cw / 2.0
	var half := PackedVector2Array()
	var arc := PackedVector2Array()
	for i in 13:
		var a := PI * float(i) / 12.0
		var dir := rt * cos(a) + o * sin(a)
		half.append(P + dir * R)
		arc.append(P + dir * (R + 0.1))
	half.append(P)
	var idx := Geometry2D.triangulate_polygon(half)
	if idx.size() >= 3:
		road.tris(half, idx, Y_ROAD, cls)
	# halqa yo'nalishi: offset musbat tashqariga qarab ketsin
	if (RoadGraph.offset_line(arc, 1.0)[6] - P).length() < R + 0.1:
		arc.reverse()           # musbat offset tashqariga qarasin
	if sw > 0.0:           # trotuarsiz mahalla ko'chasi: faqat yumaloq yo'l
		curb.ribbon(arc, -0.1, 0.1, Y_WALK + 0.01)
		curb.wall(arc, -0.1, Y_ROAD, Y_WALK + 0.01, true)
		walk.ribbon(arc, 0.1, sw - 0.1, Y_WALK)


func set_wet(w: float) -> void:
	var now := Time.get_ticks_msec()
	var dt := clampf((now - _pud_t) / 1000.0, 0.0, 1.0) if _pud_t > 0 else 0.0
	_pud_t = now
	_pud_w = maxf(w, _pud_w - dt / 360.0)     # yomg'irdan keyin ko'lmak ~6 daqiqada asta quriydi
	if road_mat:
		road_mat.set_shader_parameter("wet", w)
		road_mat.set_shader_parameter("pud_wet", _pud_w)


## Yo'l shaderidagi hk() ning nusxasi (float32/float64 farqi faqat chegarada).
static func _hk(p: Vector2) -> float:
	var p3 := Vector3(p.x, p.y, p.x) * 0.1031
	p3 = p3 - p3.floor()
	var dd := p3.dot(Vector3(p3.y, p3.z, p3.x) + Vector3(33.33, 33.33, 33.33))
	p3 += Vector3(dd, dd, dd)
	var r := (p3.x + p3.y) * p3.z
	return r - floorf(r)


## Shu nuqtada yo'l shaderi chizgan chuqur (1) yoki lyuk (2) bormi, aks holda 0 (master 124, 318).
## Shader mantig'ining nusxasi: lenta (bo'lak) koordinatalari xm, v va bir xil xesh.
func road_bump_at(p: Vector2) -> int:
	if graph == null:
		return 0
	var nr: Dictionary = graph.nearest_road(p, 14.0)
	if nr.is_empty():
		return 0
	var e: int = nr["edge"]
	var L: float = graph.e_len[e]
	var cut: Vector2 = graph.e_cut[e]
	var s0 := cut.x
	var s1 := L - cut.y
	var d: float = nr["dist"]
	if s1 - s0 < 1.0 or d < s0 or d > s1:
		return 0                      # chorraha ichi: lyuk/chuqur chizilmaydi
	var v := d - s0     # shader bilan bir xil: UV.y butun qirra bo'ylab uzluksiz
	if minf(v, s1 - s0 - v) < 9.0:
		return 0                      # uchlarida chuqur/lyuk chorraha asfaltiga silliq o'tib yo'qoladi (shader endf)
	var f: int = graph.e_f[e]
	var bk: int = graph.e_bk[e]
	var md: float = graph.e_med[e]
	var cw: float = graph.carriage_width(e)
	var off: float = nr["off"]
	var l := -cw / 2.0
	var r := cw / 2.0
	var lanes := f + bk
	if md > 0.0 and f > 0 and bk > 0:
		if off < -md / 2.0:
			r = -md / 2.0
			lanes = bk
		elif off > md / 2.0:
			l = md / 2.0
			lanes = f
		else:
			return 0
	var xm := off - l
	if xm < 0.0 or xm > r - l or lanes <= 0:
		return 0
	var lw := (r - l) / float(lanes)
	var cls := road_cls(e)
	var cell := Vector2(floorf(p.x / 211.0), floorf(p.y / 211.0))
	var mc := Vector2(floorf(xm / lw), floorf(v / 38.0))
	var mr := _hk(mc + cell * 13.0 + Vector2(0.5, 0.5))
	if mr > 0.55 and (cls == 0 or (cls >= 2 and cls <= 5)):
		var fr := mr * 7.0
		var mcen := Vector2((mc.x + 0.3 + 0.4 * (fr - floorf(fr))) * lw, (mc.y + 0.5) * 38.0)
		if Vector2(xm, v).distance_to(mcen) < 0.34:
			return 2
	if cls >= 2 and cls <= 4:
		var pc := Vector2(floorf(xm / 3.0), floorf(v / 9.0))
		var pr := _hk(pc + Vector2(floorf(p.x / 173.0), floorf(p.y / 173.0)) * 7.0)
		if pr < (0.32 if cls <= 3 else 0.14):
			var pcen := Vector2((pc.x + 0.2 + 0.6 * _hk(pc + Vector2(3.1, 3.1))) * 3.0, (pc.y + 0.2 + 0.6 * _hk(pc + Vector2(7.7, 7.7))) * 9.0)
			var prad := 0.22 + 0.4 * _hk(pc + Vector2(1.9, 1.9))
			var dq := Vector2(xm, v) - pcen
			if Vector2(dq.x, dq.y * 0.75).length() / prad < 0.85:
				return 1
	return 0


# ============================================================ joylar va xarita

func _ll(lat: float, lon: float) -> Vector2:
	var o: Array = doc["meta"]["origin_latlon"]
	var k: Array = doc["meta"].get("k", [111320.0 * cos(deg_to_rad(float(o[0]))), 110540.0])
	return Vector2(-(lon - float(o[1])) * float(k[0]), (lat - float(o[0])) * float(k[1]))


## Qo'lda yasalgan mashhur joylar (city.gd) haqiqiy joyiga ko'chiriladi; u yerdagi OSM binolari olib tashlanadi.
func _place_landmarks() -> void:
	var old := {"hotel": Vector2(-140, -120), "mustaqillik": Vector2(140, -150), "chorsu": Vector2(360, 360),
		"tv": Vector2(120, 380), "siti": Vector2(360, 110)}
	var rad := {"hotel": 40.0, "mustaqillik": 0.0, "chorsu": 70.0, "tv": 45.0, "siti": 0.0, "amir": 70.0}
	var fns := {"hotel": _hotel, "chorsu": _chorsu, "tv": _tv_tower}
	_hide_buildings_near(Vector2.ZERO, rad["amir"])
	_tree_clear.append([Vector2.ZERO, 38.0])
	for rs in _reserved:
		_tree_clear.append([rs[0], rs[1]])
	for pl in PLAZAS:
		_tree_clear.append([pl["c"], pl["r"]])
	_amir_temur_osm()
	for key in fns:
		var to := _ll(LANDMARKS[key][0], LANDMARKS[key][1])
		_hide_buildings_near(to, rad[key])
		# binolar oqimining o'z modeli bor (osm_landmarks: lm_chorsu.glb) -> eski oddiy gumbaz chizilmaydi
		if key == "chorsu" and ResourceLoader.exists("res://assets/bldkit/lm_chorsu.glb"):
			continue
		_shifted(fns[key], to - old[key])


func _amir_temur_osm() -> void:
	# city.gd dagi haykal va bog' (0,0) da: haqiqiy xiyobon ham shu yerda.
	var c0 := get_child_count()
	statue_kit = ResourceLoader.exists("res://assets/bldkit/lm_amir_temur.glb")   # haykal: osm_landmarks qo'yadi
	_amir_temur()
	labels.append(["Amir Temur xiyoboni", Vector2.ZERO])
	parks.append([Vector2.ZERO, 58.0])
	# 8 ta radial xiyobon (tosh yotqizilgan yo'lak)
	var al := _Mesh.new()
	for i in 8:
		var d := Vector2.from_angle(i * PI / 4.0)
		al.ribbon(PackedVector2Array([d * 30.0, d * 172.0]), -3.0, 3.0, Y_AREA + 0.035)
	_add_mesh(self, al.commit(), walk_mat, false)


func _shifted(fn: Callable, off: Vector2) -> void:
	var n0 := get_child_count()
	var s0 := static_body.get_child_count()
	var l0 := labels.size()
	fn.call()
	for i in range(l0, labels.size()):
		labels[i] = [labels[i][0], labels[i][1] + off]
	for i in range(n0, get_child_count()):
		var ch := get_child(i)
		if ch is Node3D and ch != static_body:
			(ch as Node3D).position += Vector3(off.x, 0, off.y)
	for i in range(s0, static_body.get_child_count()):
		var ch := static_body.get_child(i)
		if ch is Node3D:
			(ch as Node3D).position += Vector3(off.x, 0, off.y)


func _hide_buildings_near(p: Vector2, r: float) -> void:
	if r <= 0.0:
		return
	var blds: Array = doc["buildings"]
	for i in blds.size():
		var o: Array = blds[i][6]
		# bino izi (OBB) doiraga tegsa yashiriladi (markazi emas, izi bo'yicha)
		var d := p - Vector2(o[0], o[1])
		if d.length() > r + (o[3] as float) * 0.5 + 1.0:
			continue
		var ax := Vector2(cos(o[2]), sin(o[2]))
		var ay := Vector2(-ax.y, ax.x)
		var lx := clampf(d.dot(ax), -(o[3] as float) * 0.5, (o[3] as float) * 0.5)
		var ly := clampf(d.dot(ay), -(o[4] as float) * 0.5, (o[4] as float) * 0.5)
		if (d - ax * lx - ay * ly).length() < r:
			_hidden_b[i] = true


## Qo'lda quriladigan joy uchun bo'sh joy: build() dan OLDIN chaqiring.
## Izi shu doiraga tegadigan OSM binolari na yaqin plitkalarda, na uzoq LOD'da, na xaritada chiziladi.
var _reserved: Array = []
func reserve(p: Vector2, r: float) -> void:
	_reserved.append([p, r])
	if not doc.is_empty():
		_hide_buildings_near(p, r)


## city.gd API ni haqiqiy xaritadan to'ldirish (minimap, transport, joylar shu ma'lumotni o'qiydi).
func _map_data_osm() -> void:
	for sgm in graph.segments(2):
		road_lines.append([sgm[0], sgm[1]])
	for j in doc["junctions"]:
		if j["sig"]:
			intersections.append(Vector2(j["p"][0], j["p"][1]))
	var seen_metro := {}
	for s in doc["stations"]:
		var p := Vector2(s["p"][0], s["p"][1])
		if shx_only and not play_rect.has_point(p):
			continue   # faqat Shayxontohur: tashqaridagi bekatlar o'yinda yo'q
		if s["kind"] == "metro" and s["name"] != "" and not seen_metro.has(s["name"]):
			seen_metro[s["name"]] = true
			metro.append([s["name"], p])
		elif s["kind"] == "bus":
			bus_stops.append(p)
	for r in doc.get("routes", []):
		var parts: Array = []
		for pr in r["parts"]:
			parts.append(P(pr))
		var stops: Array = []
		for st in r["stops"]:
			stops.append([Vector2(st[0], st[1]), String(st[2])])
		bus_routes.append({"ref": String(r["ref"]), "name": String(r["name"]), "kind": String(r["kind"]),
			"parts": parts, "stops": stops})
	for pz in doc["pois"]:
		var k: String = pz["kind"]
		if k in ["suburb", "neighbourhood", "quarter"]:
			labels.append([pz["name"], Vector2(pz["p"][0], pz["p"][1])])
	for a in doc["areas"]:
		if a["k"] == "park" and a["name"] != "":
			var poly := P(a["pts"])
			var c := Vector2.ZERO
			for p in poly:
				c += p
			c /= poly.size()
			var rr := 0.0
			for p in poly:
				rr = maxf(rr, p.distance_to(c))
			parks.append([c, minf(rr, 300.0)])
	var blds: Array = doc["buildings"]
	for bi in blds.size():
		if _hidden_b.has(bi):
			continue
		var o: Array = blds[bi][6]
		if float(o[0]) > 1e8:
			continue      # _prune_outside olib tashlagan
		footprints.append(_inner_rect(o))
		footprint_obb.append([float(o[0]), float(o[1]), float(o[2]), float(o[3]) / 2.0, float(o[4]) / 2.0])
	_spawn_and_pois()


## Burilgan bino (OBB) ichiga to'liq sig'adigan o'qlarga parallel to'rtburchak. Ilgari burchak hisobga
## olinmay L x W to'rtburchak olinardi: qiya binolar "izi" ko'chaga chiqib, safety mashinani boshqa joyga
## ko'chirardi (xarita aylanishida takrorlandi).
static func _inner_rect(o: Array) -> Rect2:
	var hl := float(o[3]) * 0.5
	var hw := float(o[4]) * 0.5
	var ca := absf(cos(float(o[2])))
	var sa := absf(sin(float(o[2])))
	var X := hl * ca + hw * sa
	var Z := hl * sa + hw * ca
	var s := minf(hl / maxf(X * ca + Z * sa, 0.001), hw / maxf(X * sa + Z * ca, 0.001))
	s = minf(s, 1.0)
	return Rect2(float(o[0]) - X * s, float(o[1]) - Z * s, 2.0 * X * s, 2.0 * Z * s)


## O'yin boshlanadigan joy: Chilonzor metro bekati yonidagi ko'cha; xizmat joylari eng yaqin haqiqiy joylarga.
func _spawn_and_pois() -> void:
	var chil_p := _ll(41.2754, 69.2048)      # Chilonzor
	for ms in metro:
		if "Chilonzor" in String(ms[0]) or "Чиланзар" in String(ms[0]):
			chil_p = ms[1]
	if shx_only:
		# Faqat Shayxontohur (Firdavs, 14-dek): uy = tog'aning Taxtapul yonidagi hovlisi
		chil_p = _ll(41.3366, 69.2552)
	# metro yonidagi eng yaqin UZUN ko'cha (chorraha ichidagi qisqa bog'lovchilar emas)
	spawn = chil_p
	var bsp := INF
	for e in graph.edges_near(chil_p, 400.0):
		if graph.e_rank[e] < 2 or graph.e_len[e] < 80.0 or graph.e_ring[e]:
			continue
		var mid: Vector2 = RoadGraph.sample(graph.e_pts[e], graph.e_len[e] * 0.5)[0]
		var dd := mid.distance_to(chil_p)
		if dd < bsp:
			bsp = dd
			spawn = mid
	var want := {"hospital": ["hospital", "clinic"], "police": ["police"], "fuel": ["fuel"], "post": ["post_office"],
		"school": ["driving_school", "school"], "choyxona": ["cafe"], "somsa": ["fast_food", "bakery"],
		"osh": ["restaurant"], "kabob": ["restaurant"], "fastfud": ["fast_food"], "kino": ["cinema"],
		"sartarosh": ["hairdresser"], "kiyim": ["clothes"], "sim": ["mobile_phone"], "dxm": ["townhall", "public_building"],
		"sport": ["fitness_centre", "sports_centre"], "moyka": ["car_wash"], "tuning": ["car_repair"], "dealer": ["car"],
		"gas": ["fuel"]}
	var used := {}
	for id in want:
		var best := Vector2.ZERO
		var bd := INF
		for pz in doc["pois"]:
			if not pz["kind"] in want[id]:
				continue
			var p := Vector2(pz["p"][0], pz["p"][1])
			var key := "%d,%d" % [int(p.x), int(p.y)]
			if used.has(key):
				continue
			if shx_only and not play_rect.grow(-60.0).has_point(p):
				continue
			var d := p.distance_to(spawn)
			if d < bd:
				bd = d
				best = p
		if bd < INF:
			used["%d,%d" % [int(best.x), int(best.y)]] = true
			var rp: Dictionary = graph.nearest_road(best, 200.0, 1)
			real_pois[id] = rp.get("point", best)
		elif shx_only:
			# Shayxontohurda bunday joy yo'q: tuman ichida spawn atrofida aylana bo'ylab bir joy (id bo'yicha barqaror)
			var ang := float(hash(id) % 360) * PI / 180.0
			var q := spawn + Vector2.from_angle(ang) * (500.0 + float(hash(id + "r") % 700))
			q = q.clamp(play_rect.position + Vector2(150, 150), play_rect.end - Vector2(150, 150))
			var rq: Dictionary = graph.nearest_road(q, 400.0, 1)
			real_pois[id] = rq.get("point", q)
	_place_prison()
	real_pois["home"] = spawn
	poi_nodes["home"] = Vector3(spawn.x, 0, spawn.y)
	for id in real_pois:
		poi_nodes[id] = Vector3(real_pois[id].x, 0, real_pois[id].y)


var _prison_at := Vector2.ZERO

## Qamoqxona: markazga eng yaqin katta sanoat maydonida (u yerdagi OSM binolari olinadi).
func prison_pos() -> Vector2:
	return _prison_at


func _place_prison() -> void:
	var best := Vector2(1500, -1500)
	if shx_only:
		best = play_rect.position + Vector2(380.0, play_rect.size.y - 380.0)
	var bd := INF
	for a in doc["areas"]:
		if a["k"] != "industrial":
			continue
		var poly := P(a["pts"])
		var c := Vector2.ZERO
		for p in poly:
			c += p
		c /= poly.size()
		if not Geometry2D.is_point_in_polygon(c, poly):
			continue
		var ok := true
		for q in [Vector2(45, 0), Vector2(-45, 0), Vector2(0, 45), Vector2(0, -45)]:
			if not Geometry2D.is_point_in_polygon(c + q, poly):
				ok = false
		var d := c.length()
		if shx_only:
			if not play_rect.grow(-80.0).has_point(c):
				continue
			d = c.distance_to(play_rect.get_center()) + 900.0
		if ok and d > 800.0 and d < bd:
			bd = d
			best = c
	_prison_at = best + Vector2(0, -48)
	_hide_buildings_near(best, 60.0)
	_shifted(_prison, _prison_at - PRISON)
	real_pois["prison"] = best


## POIS ro'yxati haqiqiy joylar bilan (minimap/missiyalar uchun).
func poi_list() -> Array:
	var out := []
	for pz in POIS:
		var d: Dictionary = pz.duplicate()
		if real_pois.has(pz["id"]):
			d["pos"] = real_pois[pz["id"]]
		out.append(d)
	return out


# ============================================================ xarita teksturasi (minimap)

const MAP_RES := 3.0               # metr / piksel
var map_tex: Texture2D             # minimap shu rasmni chizadi
var map_rect := Rect2()            # dunyo: x0 = eng katta x (g'arb), y0 = eng katta z (shimol)
var _map_vp: SubViewport

## Butun shahar xaritasi bir marta GPU da chiziladi (binolar, yo'llar, parklar, suv).
func build_map_texture() -> void:
	var ext: Array = doc["meta"]["extent"]
	var x0 := float(ext[0]) - 200.0
	var z0 := float(ext[1]) - 200.0
	var x1 := float(ext[2]) + 200.0
	var z1 := float(ext[3]) + 200.0
	map_rect = Rect2(x1, z1, x1 - x0, z1 - z0)
	_map_vp = SubViewport.new()
	_map_vp.size = Vector2i(int((x1 - x0) / MAP_RES), int((z1 - z0) / MAP_RES))
	_map_vp.transparent_bg = false
	_map_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_map_vp.disable_3d = true
	var drawer := _MapDrawer.new()
	drawer.city = self
	_map_vp.add_child(drawer)
	add_child(_map_vp)
	map_tex = _map_vp.get_texture()


class _MapDrawer extends Node2D:
	var city

	func mp(p: Vector2) -> Vector2:
		return Vector2((city.map_rect.position.x - p.x) / city.MAP_RES, (city.map_rect.position.y - p.y) / city.MAP_RES)

	func _draw() -> void:
		var R: float = city.MAP_RES
		draw_rect(Rect2(Vector2.ZERO, Vector2(city._map_vp.size)), Color(0.53, 0.51, 0.43))
		var cols := {"island": Color(0.36, 0.55, 0.28), "park": Color(0.36, 0.55, 0.28), "cemetery": Color(0.45, 0.52, 0.36), "sport": Color(0.33, 0.58, 0.33),
			"water": Color(0.25, 0.5, 0.75), "plaza": Color(0.78, 0.74, 0.66), "parking": Color(0.42, 0.42, 0.44),
			"campus": Color(0.55, 0.56, 0.44), "industrial": Color(0.5, 0.47, 0.45)}
		for a in city.doc["areas"]:
			if not cols.has(a["k"]):
				continue
			var poly: PackedVector2Array = city.P(a["pts"])
			var sp := PackedVector2Array()
			for q in poly:
				sp.append(mp(q))
			if Geometry2D.triangulate_polygon(sp).size() > 0:
				draw_colored_polygon(sp, cols[a["k"]])
		for l in city.doc["lines"]:
			if l["k"] != "water":
				continue
			var line: PackedVector2Array = city.P(l["pts"])
			var sp := PackedVector2Array()
			for q in line:
				sp.append(mp(q))
			draw_polyline(sp, Color(0.25, 0.5, 0.75), maxf(1.0, float(l["w"]) / R))
		var blds: Array = city.doc["buildings"]
		for bi in blds.size():
			if city._hidden_b.has(bi):
				continue
			var b: Array = blds[bi]
			var poly: PackedVector2Array = city.P(b[0])
			var sp := PackedVector2Array()
			for q in poly:
				sp.append(mp(q))
			if Geometry2D.triangulate_polygon(sp).size() > 0:
				draw_colored_polygon(sp, Color(0.86, 0.83, 0.76) if int(b[1]) != 1 else Color(0.8, 0.74, 0.64))
		var g = city.graph
		for pass_ in 2:
			for e in g.edge_count():
				var sp := PackedVector2Array()
				for q in g.e_pts[e]:
					sp.append(mp(q))
				var w: float = g.carriage_width(e) / R
				if pass_ == 0:
					draw_polyline(sp, Color(0.2, 0.2, 0.22), w + 2.0)
				else:
					var c := Color(0.36, 0.37, 0.4) if g.e_rank[e] < 3 else Color(0.48, 0.48, 0.5)
					if g.e_rank[e] >= 4:
						c = Color(0.62, 0.56, 0.38)
					draw_polyline(sp, c, maxf(1.0, w))


# ============================================================ mesh yig'uvchi

class _Mesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var cu := PackedFloat32Array()
	var col := PackedColorArray()
	var custom := false
	var colored := false

	## Hovli jihozlari (stop_mat) uchun qopqoqlar teskari aylanadi: tekshirilgan, aks holda ustki yuzalar ko'rinmaydi.
	var flip_caps := false

	## Relyef: har nuqta yer balandligiga ko'tariladi (lift). fixed_h NAN emas bo'lsa butun shakl bitta
	## balandlikda (bino, quti: tomi qiyshaymasin).
	var lift := true
	var fixed_h := NAN
	## Joriy bino poydevori (eng past burchak): devor, tom, gumbaz, quti bir xil balandlikda (NAN = o'zi hisoblaydi).
	var bld_h := NAN

	func _push(p: Vector3, nr: Vector3, t: Vector2, c := Color.WHITE, t2 := Vector2.ZERO, c0 := Vector4.ZERO) -> void:
		if lift and Terrain.on:
			p.y += fixed_h if not is_nan(fixed_h) else Terrain.h(p.x, p.z)
			if nr == Vector3.UP and is_nan(fixed_h):
				nr = Terrain.normal(p.x, p.z)
		v.append(p); n.append(nr); uv.append(t); col.append(c)
		if custom:
			uv2.append(t2)
			cu.append_array([c0.x, c0.y, c0.z, c0.w])

	## fa/fb > 0: boshi/oxiri yaqinida COLOR.g = 1 dan 0 gacha (fa/fb metrda) so'nadi; uchlar yonida 2 m qadam qo'shiladi.
	func ribbon(line: PackedVector2Array, l: float, r: float, y: float, c := Color.WHITE, fa := 0.0, fb := 0.0) -> void:
		line = _dens(line)
		var total := 0.0
		if fa > 0.0 or fb > 0.0:
			line = _dens_ends(line, maxf(fa, fb) + 2.0)
			for i in line.size() - 1:
				total += line[i].distance_to(line[i + 1])
		var L := RoadGraph.offset_line(line, l)
		var R := RoadGraph.offset_line(line, r)
		var acc := 0.0
		for i in line.size() - 1:
			var seg := line[i].distance_to(line[i + 1])
			var a0 := Vector3(L[i].x, y, L[i].y); var b0 := Vector3(R[i].x, y, R[i].y)
			var a1 := Vector3(L[i + 1].x, y, L[i + 1].y); var b1 := Vector3(R[i + 1].x, y, R[i + 1].y)
			var t0 := Vector2(0, acc); var t1 := Vector2(r - l, acc); var t2 := Vector2(0, acc + seg); var t3 := Vector2(r - l, acc + seg)
			var c0 := c
			var c1 := c
			if fa > 0.0 or fb > 0.0:
				c0.g = _endg(acc, total, fa, fb)
				c1.g = _endg(acc + seg, total, fa, fb)
			for q in [[a0, t0, c0], [b1, t3, c1], [b0, t1, c0], [a0, t0, c0], [a1, t2, c1], [b1, t3, c1]]:
				_push(q[0], Vector3.UP, q[1], q[2])
			acc += seg

	## Qiya lenta: chap chet (l, yl), o'ng chet (r, yr) balandligi har xil (kanal qirg'og'i). UV.x = qiyalik bo'ylab metr
	## (l chetidan), UV.y = chiziq bo'ylab metr. Normal yuqoriga qaragan tomonga.
	func slope(line: PackedVector2Array, l: float, yl: float, r: float, yr: float) -> void:
		line = _dens(line)
		var L := RoadGraph.offset_line(line, l)
		var R := RoadGraph.offset_line(line, r)
		var w := Vector2(r - l, yr - yl).length()
		var acc := 0.0
		for i in line.size() - 1:
			var seg := line[i].distance_to(line[i + 1])
			var a0 := Vector3(L[i].x, yl, L[i].y); var b0 := Vector3(R[i].x, yr, R[i].y)
			var a1 := Vector3(L[i + 1].x, yl, L[i + 1].y); var b1 := Vector3(R[i + 1].x, yr, R[i + 1].y)
			var nr := (b0 - a0).cross(a1 - a0).normalized()
			if nr.y < 0.0:
				nr = -nr
			var t0 := Vector2(0, acc); var t1 := Vector2(w, acc); var t2 := Vector2(0, acc + seg); var t3 := Vector2(w, acc + seg)
			for q in [[a0, t0], [b1, t3], [b0, t1], [a0, t0], [a1, t2], [b1, t3]]:
				_push(q[0], nr, q[1])
			acc += seg

	## v0: bo'lak boshining qirra boshidan masofasi, total: butun qirraning chizilgan uzunligi (UV.y bo'laklar orasida
	## uzluksiz: ilgari har 120 m bo'lakda qayta 0 dan boshlanib, yo'l o'rtasida rang/yamoq choki chiqardi)
	func road_ribbon(line: PackedVector2Array, l: float, r: float, y: float, lanes: int, back: int, lw: float, lined: bool, total: float, za: float, zb: float, cls := 0, xc := -1.0, v0 := 0.0) -> void:
		line = _dens(line)
		var L := RoadGraph.offset_line(line, l)
		var R := RoadGraph.offset_line(line, r)
		var acc := v0
		var u1 := float(lanes)
		# UV2.x: qatorlar + 16 * (o'rtadagi zebra joyi dm + 1); shader ostidan qator chiziqlarini to'xtatadi
		var t2 := Vector2(float(lanes) + (16.0 * (roundf(xc) + 1.0) if xc >= 0.0 else 0.0), float(back) + (100.0 if lined else 0.0) + 1000.0 * cls)
		var c0 := Vector4(total, za, zb, (r - l) / maxf(1.0, float(lanes)))
		for i in line.size() - 1:
			var seg := line[i].distance_to(line[i + 1])
			var a0 := Vector3(L[i].x, y, L[i].y); var b0 := Vector3(R[i].x, y, R[i].y)
			var a1 := Vector3(L[i + 1].x, y, L[i + 1].y); var b1 := Vector3(R[i + 1].x, y, R[i + 1].y)
			var q := [[a0, Vector2(0, acc)], [b1, Vector2(u1, acc + seg)], [b0, Vector2(u1, acc)],
				[a0, Vector2(0, acc)], [a1, Vector2(0, acc + seg)], [b1, Vector2(u1, acc + seg)]]
			for e in q:
				_push(e[0], Vector3.UP, e[1], Color.WHITE, t2, c0)
			acc += seg

	func tris(poly: PackedVector2Array, idx: PackedInt32Array, y: float, cls := 0) -> void:
		var t2 := Vector2(0.0, 1000.0 * cls)
		# har bir uchburchak yuqoriga qaratiladi (cap bilan bir xil qoida): teskari uchburchak
		# cull_disabled materialda pastga qaragan normal bilan oqarib, chorrahalarda chiziqli bant berardi
		for t in range(0, idx.size() - 2, 3):
			var p0 := poly[idx[t]]; var p1 := poly[idx[t + 1]]; var p2 := poly[idx[t + 2]]
			var order := [p0, p1, p2] if (p1 - p0).cross(p2 - p0) >= 0.0 else [p0, p2, p1]
			for q: Vector2 in order:
				_push(Vector3(q.x, y, q.y), Vector3.UP, Vector2.ZERO, Color.WHITE, t2, Vector4.ZERO)

	## O'zgaruvchan enli lenta: har nuqtada o'z chap/o'ng siljishi (ikki chiziqli prospekt ajratgichi, 135).
	func vribbon(line: PackedVector2Array, l: PackedFloat32Array, r: PackedFloat32Array, y: float) -> void:
		var N := RoadGraph.offset_line(line, 1.0)
		var acc := 0.0
		for i in line.size() - 1:
			var seg := line[i].distance_to(line[i + 1])
			var n0 := N[i] - line[i]
			var n1 := N[i + 1] - line[i + 1]
			var a0v := line[i] + n0 * l[i]; var b0v := line[i] + n0 * r[i]
			var a1v := line[i + 1] + n1 * l[i + 1]; var b1v := line[i + 1] + n1 * r[i + 1]
			var a0 := Vector3(a0v.x, y, a0v.y); var b0 := Vector3(b0v.x, y, b0v.y)
			var a1 := Vector3(a1v.x, y, a1v.y); var b1 := Vector3(b1v.x, y, b1v.y)
			var t0 := Vector2(0, acc); var t1 := Vector2(r[i] - l[i], acc); var t2 := Vector2(0, acc + seg); var t3 := Vector2(r[i + 1] - l[i + 1], acc + seg)
			for q in [[a0, t0], [b1, t3], [b0, t1], [a0, t0], [a1, t2], [b1, t3]]:
				_push(q[0], Vector3.UP, q[1])
			acc += seg

	## Vertikal devor chiziq bo'ylab (bordyur, kanal qirg'og'i). face_right: normal o'ngga.
	func wall(line: PackedVector2Array, off: float, y0: float, y1: float, face_right: bool) -> void:
		line = _dens(line)
		var P := RoadGraph.offset_line(line, off)
		for i in P.size() - 1:
			var d := (P[i + 1] - P[i]).normalized()
			var nr := Vector2(-d.y, d.x) * (-1.0 if face_right else 1.0)
			var N := Vector3(nr.x, 0, nr.y)
			var a := Vector3(P[i].x, y0, P[i].y); var b := Vector3(P[i + 1].x, y0, P[i + 1].y)
			var at := Vector3(P[i].x, y1, P[i].y); var bt := Vector3(P[i + 1].x, y1, P[i + 1].y)
			for p in [a, b, bt, a, bt, at]:
				_push(p, N, Vector2(p.x + p.z, p.y))

	## Bino devorlari: tashqi tomonga qaragan, UV = (perimetr / ux, balandlik / vy).
	func prism(poly: PackedVector2Array, y0: float, y1: float, c: Color, ux: float, vy: float, top := true) -> void:
		var was := fixed_h
		if is_nan(fixed_h) and Terrain.on and lift:
			if _ground_level(poly, y1):
				# bordyur, trotuar, past to'siq: har nuqta o'z yeri ustida (uzun shakl qiyalikka egiladi)
				var dp := _dens(poly + PackedVector2Array([poly[0]]))
				dp.remove_at(dp.size() - 1)
				_prism_(dp, y0, y1, c, ux, vy, false)
				if top:
					cap(poly, y1, c)
				return
			# bino: eng past burchak ustida (markaz balandligida qiyalikda bir tomoni osilib qolardi)
			fixed_h = _low(poly) if is_nan(bld_h) else bld_h
		_prism_(poly, y0, y1, c, ux, vy, top)
		fixed_h = was

	func _prism_(poly: PackedVector2Array, y0: float, y1: float, c: Color, ux: float, vy: float, top := true) -> void:
		var cnt := poly.size()
		var area := 0.0
		for i in cnt:
			area += poly[i].x * poly[(i + 1) % cnt].y - poly[(i + 1) % cnt].x * poly[i].y
		var sgn := 1.0 if area > 0.0 else -1.0
		var acc := 0.0
		for i in cnt:
			var a := poly[i]
			var b := poly[(i + 1) % cnt]
			var L := a.distance_to(b)
			if L < 0.05:
				continue
			var d := (b - a) / L
			var nr := Vector2(d.y, -d.x) * sgn
			var N := Vector3(nr.x, 0, nr.y)
			var A0 := Vector3(a.x, y0, a.y); var B0 := Vector3(b.x, y0, b.y)
			var A1 := Vector3(a.x, y1, a.y); var B1 := Vector3(b.x, y1, b.y)
			var u0 := acc / ux; var u1 := (acc + L) / ux
			var v0 := -y0 / vy; var v1 := -y1 / vy
			# Godot: old yuz soat strelkasi bo'yicha. Avval teskari edi: tashqaridan qaraganda yaqin devor
			# kesilib, bino ichi bo'm-bo'sh, tomi esa havoda osilgan plita bo'lib ko'rinardi.
			var q := [[A0, Vector2(u0, v0)], [B0, Vector2(u1, v0)], [B1, Vector2(u1, v1)], [A0, Vector2(u0, v0)], [B1, Vector2(u1, v1)], [A1, Vector2(u0, v1)]]
			if sgn < 0.0:
				q = [[A0, Vector2(u0, v0)], [B1, Vector2(u1, v1)], [B0, Vector2(u1, v0)], [A0, Vector2(u0, v0)], [A1, Vector2(u0, v1)], [B1, Vector2(u1, v1)]]
			for e in q:
				_push(e[0], N, e[1], c)
			acc += L
		if top:
			cap(poly, y1, c)

	func cap(poly: PackedVector2Array, y: float, c: Color) -> void:
		var was := fixed_h
		if is_nan(fixed_h) and Terrain.on and lift:
			if _ground_level(poly, y):
				# yo'l, trotuar, maydon yuzasi: 8 m kataklarga bo'linib yerga egiladi
				for pc in Terrain.pieces(poly, 8.0):
					_cap_(pc, y, c)
				return
			fixed_h = Terrain.at(_cen(poly)) if is_nan(bld_h) else bld_h
		_cap_(poly, y, c)
		fixed_h = was

	static func _low(poly: PackedVector2Array) -> float:
		var m := Terrain.at(_cen(poly))
		for q in poly:
			m = minf(m, Terrain.at(q))
		return m - 0.25
	## Bino poydevori: qiyalikda eng past burchakka qo'yilsa tepa tomoni 5 m gacha ko'milardi; endi tepa tomon
	## ko'pi SLOPE_BURY m ko'miladi, past tomondagi bo'shliqni _tile_buildings sokoli yopadi. bld_kit.Batch.base_h bilan bir xil.
	static func _base(poly: PackedVector2Array) -> float:
		var m := Terrain.at(_cen(poly))
		var hi := m
		for q in poly:
			m = minf(m, Terrain.at(q))
			hi = maxf(hi, Terrain.at(q))
		return maxf(m, hi - SLOPE_BURY) - 0.25

	## Yer sathidagi (y < 1 m) va 6 m dan katta shakl: qattiq jism emas, relyefga egiladi.
	static func _ground_level(poly: PackedVector2Array, y: float) -> bool:
		if y >= 1.0 or poly.size() < 3:
			return false
		var bb := Rect2(poly[0], Vector2.ZERO)
		for q in poly:
			bb = bb.expand(q)
		return maxf(bb.size.x, bb.size.y) > 6.0

	func _cap_(poly: PackedVector2Array, y: float, c: Color) -> void:
		var idx := Geometry2D.triangulate_polygon(poly)
		if idx.is_empty():
			# OSM shakli ba'zan takroriy/bir chiziqdagi nuqtali yoki o'zini kesadi: tozalab qayta urinamiz,
			# bo'lmasa qavariq bo'laklarga ajratib yopamiz (tomsiz "ichi bo'sh" bino qolmasin)
			var cl := PackedVector2Array()
			for p in poly:
				if cl.is_empty() or cl[cl.size() - 1].distance_to(p) > 0.05:
					cl.append(p)
			if cl.size() > 2 and cl[0].distance_to(cl[cl.size() - 1]) < 0.05:
				cl.remove_at(cl.size() - 1)
			var cl2 := PackedVector2Array()
			for i in cl.size():
				var a := cl[(i - 1 + cl.size()) % cl.size()]; var b := cl[i]; var d := cl[(i + 1) % cl.size()]
				if absf((b - a).cross(d - b)) > 0.01:
					cl2.append(b)
			poly = cl2
			idx = Geometry2D.triangulate_polygon(poly)
		for i in range(0, idx.size(), 3):
			var p0 := poly[idx[i]]; var p1 := poly[idx[i + 1]]; var p2 := poly[idx[i + 2]]
			var cr := (p1 - p0).cross(p2 - p0)
			var order := [p0, p1, p2] if cr < 0.0 else [p0, p2, p1]
			if not flip_caps:     # Godot: old tomoni soat strelkasi bo'yicha; avvalgi tartib tomni pastga qaratib qo'yardi
				order = [order[0], order[2], order[1]]
			for p in order:
				_push(Vector3(p.x, y, p.y), Vector3.UP, p * 0.25, c)

	## Panjara paneli: ikki tomonlama to'rtburchak, UV metrda.
	func fence_panel(a: Vector2, b: Vector2, y0: float, y1: float) -> void:
		var L := a.distance_to(b)
		var d := (b - a) / maxf(L, 0.01)
		var N := Vector3(-d.y, 0, d.x)
		var A0 := Vector3(a.x, y0, a.y); var B0 := Vector3(b.x, y0, b.y)
		var A1 := Vector3(a.x, y1, a.y); var B1 := Vector3(b.x, y1, b.y)
		var h := y1 - y0
		for q in [[A0, Vector2(0, h)], [B1, Vector2(L, 0)], [B0, Vector2(L, h)], [A0, Vector2(0, h)], [A1, Vector2(0, 0)], [B1, Vector2(L, 0)]]:
			_push(q[0], N, Vector2(q[1].x, q[1].y / maxf(h, 0.1)))

	func box_prism(c: Vector2, ang: float, L: float, W: float, y0: float, y1: float, col_: Color) -> void:
		var was := fixed_h
		if is_nan(fixed_h) and Terrain.on and lift:
			fixed_h = Terrain.at(c) if is_nan(bld_h) else bld_h
		_box_prism_(c, ang, L, W, y0, y1, col_)
		fixed_h = was

	func _box_prism_(c: Vector2, ang: float, L: float, W: float, y0: float, y1: float, col_: Color) -> void:
		var ax := Vector2(cos(ang), sin(ang))
		var ay := Vector2(-ax.y, ax.x)
		var poly := PackedVector2Array([c - ax * L / 2 - ay * W / 2, c + ax * L / 2 - ay * W / 2, c + ax * L / 2 + ay * W / 2, c - ax * L / 2 + ay * W / 2])
		prism(poly, y0, y1, col_, 4.0, 4.0, true)

	## Mahalla uyi tomi: OBB ustida to'rt nishabli tunuka tom.
	func hip_roof(obb: Array, h: float, c: Color) -> void:
		var was := fixed_h
		if is_nan(fixed_h) and Terrain.on and lift:
			fixed_h = Terrain.at(Vector2(obb[0], obb[1])) if is_nan(bld_h) else bld_h
		_hip_roof_(obb, h, c)
		fixed_h = was

	func _hip_roof_(obb: Array, h: float, c: Color) -> void:
		var cx := float(obb[0]); var cz := float(obb[1]); var ang := float(obb[2])
		var L := float(obb[3]) + 0.8; var W := float(obb[4]) + 0.8
		var ax := Vector2(cos(ang), sin(ang)); var ay := Vector2(-ax.y, ax.x)
		var c2 := Vector2(cx, cz)
		var rh := clampf(W * 0.28, 0.8, 3.0)
		var p := [c2 - ax * L / 2 - ay * W / 2, c2 + ax * L / 2 - ay * W / 2, c2 + ax * L / 2 + ay * W / 2, c2 - ax * L / 2 + ay * W / 2]
		var rl := maxf(0.0, L / 2 - W / 2)
		var r0: Vector2 = c2 - ax * rl
		var r1: Vector2 = c2 + ax * rl
		var P0 := Vector3(p[0].x, h, p[0].y); var P1 := Vector3(p[1].x, h, p[1].y)
		var P2 := Vector3(p[2].x, h, p[2].y); var P3 := Vector3(p[3].x, h, p[3].y)
		var R0 := Vector3(r0.x, h + rh, r0.y); var R1 := Vector3(r1.x, h + rh, r1.y)
		for t in [[P0, P1, R1], [P0, R1, R0], [P2, P3, R0], [P2, R0, R1], [P1, P2, R1], [P3, P0, R0]]:
			var nr: Vector3 = (t[1] - t[0]).cross(t[2] - t[0]).normalized()
			if nr.y < 0.0:
				t = [t[0], t[2], t[1]]
				nr = -nr
			# Godot: old yuz yuqoridan qaraganda soat strelkasi bo'yicha (CW)
			for q in [t[0], t[2], t[1]]:
				_push(q, nr, Vector2(q.x + q.z, q.y * 3.0) * 0.5, c)

	## Gumbaz (masjid, madrasa): baraban ustida yarim shar.
	func dome(c: Vector2, h: float, r: float) -> void:
		var was := fixed_h
		if is_nan(fixed_h) and Terrain.on and lift:
			fixed_h = Terrain.at(c) if is_nan(bld_h) else bld_h
		_dome_(c, h, r)
		fixed_h = was

	func _dome_(c: Vector2, h: float, r: float) -> void:
		var seg := 16
		var rings := 6
		var drum := r * 0.35
		for i in seg:
			var a0 := TAU * i / seg; var a1 := TAU * (i + 1) / seg
			var d0 := Vector3(cos(a0), 0, sin(a0)); var d1 := Vector3(cos(a1), 0, sin(a1))
			var b := Vector3(c.x, h, c.y)
			for q in [b + d0 * r, b + d1 * r + Vector3.UP * drum, b + d1 * r, b + d0 * r, b + d0 * r + Vector3.UP * drum, b + d1 * r + Vector3.UP * drum]:
				_push(q, ((q - b) * Vector3(1, 0, 1)).normalized(), Vector2.ZERO)
			for k in rings:
				var e0 := PI / 2.0 * k / rings; var e1 := PI / 2.0 * (k + 1) / rings
				var top := b + Vector3.UP * drum
				var q00 := top + (d0 * cos(e0) + Vector3.UP * sin(e0) * 1.15) * r
				var q10 := top + (d1 * cos(e0) + Vector3.UP * sin(e0) * 1.15) * r
				var q01 := top + (d0 * cos(e1) + Vector3.UP * sin(e1) * 1.15) * r
				var q11 := top + (d1 * cos(e1) + Vector3.UP * sin(e1) * 1.15) * r
				for q in [q00, q11, q10, q00, q01, q11]:
					_push(q, (q - top).normalized(), Vector2.ZERO)

	## Relyefga yopishishi uchun uzun to'g'ri bo'laklar <= 8 m ga bo'linadi (uchlari o'zgarmaydi).
	static func _endg(d: float, total: float, fa: float, fb: float) -> float:
		var g := 0.0
		if fa > 0.0:
			g = maxf(g, 1.0 - d / fa)
		if fb > 0.0:
			g = maxf(g, 1.0 - (total - d) / fb)
		return clampf(g, 0.0, 1.0)

	## Uchlardan `reach` m ichida 2 m qadamli nuqtalar (rang uchlarda silliq so'nishi uchun).
	static func _dens_ends(line: PackedVector2Array, reach: float) -> PackedVector2Array:
		var total := 0.0
		for i in line.size() - 1:
			total += line[i].distance_to(line[i + 1])
		var o := PackedVector2Array([line[0]])
		var acc := 0.0
		for i in line.size() - 1:
			var a := line[i]
			var b := line[i + 1]
			var L := a.distance_to(b)
			var k := 1
			if acc < reach or acc + L > total - reach:
				k = maxi(1, ceili(L / 2.0))
			for t in range(1, k + 1):
				o.append(a.lerp(b, float(t) / k))
			acc += L
		return o

	static func _dens(line: PackedVector2Array, step := 8.0) -> PackedVector2Array:
		if not Terrain.on or line.size() < 2:
			return line
		var o := PackedVector2Array([line[0]])
		for i in line.size() - 1:
			var a := line[i]
			var b := line[i + 1]
			var k := ceili(a.distance_to(b) / step)
			for t in range(1, k + 1):
				o.append(a.lerp(b, float(t) / k))
		return o

	static func _cen(poly: PackedVector2Array) -> Vector2:
		var c := Vector2.ZERO
		for q in poly:
			c += q
		return c / maxf(1.0, poly.size())

	func commit() -> ArrayMesh:
		if v.is_empty():
			return null
		var arrs := []
		arrs.resize(Mesh.ARRAY_MAX)
		arrs[Mesh.ARRAY_VERTEX] = v
		arrs[Mesh.ARRAY_NORMAL] = n
		arrs[Mesh.ARRAY_TEX_UV] = uv
		arrs[Mesh.ARRAY_COLOR] = col
		var flags := 0
		if custom:
			arrs[Mesh.ARRAY_TEX_UV2] = uv2
			arrs[Mesh.ARRAY_CUSTOM0] = cu
			flags = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs, [], {}, flags)
		return am


# ============================================================ tarixiy maydonlar (guzar)

## Tarixiy joylar oldidagi maydonlar (Taxtapul darvozasi, Shayxontohur majmuasi). "core" ichi bo'sh qoladi:
## u yerga binolar oqimi o'z modelini qo'yadi (osm_landmarks: lm_taxtapul, lm_shayxontohur). Maydonda
## naqshli plitka, g'isht hoshiya, o'rindiqlar, chiroqlar, gulzor; daraxt va to'xtab turgan mashina yo'q.
const PLAZAS := [
	{"id": "taxtapul", "c": Vector2(1852.5, 3013.9), "core": 9.0, "r": 18.0},
	{"id": "shayxontohur", "c": Vector2(1738.1, 1327.2), "core": 22.0, "r": 30.0},
	{"id": "yunusxon", "c": Vector2(1868.1, 1332.0), "core": 14.0, "r": 19.0},
]
## To'g'ri burchakli maydonlar: Hast Imom maydoni (masjid oldi, Muyi Muborak, Tilla Shayx, Barakxon orasida).
## Ichidagi kichik OSM park bo'laklari maysa orolchalari bo'lib qoladi.
var plaza_bench_xf: Array = []
var plaza_lawns: Array = []   # plaza_life.gd: maydondagi o't orolchalari (odamlar ustidan yurmasin)
const PLAZA_RECTS := [{"id": "hast_imom", "r": Rect2(3244.7, 2883.5, 230.3, 130.6)}]
## Shayxontohur majmuasi ichidagi piyoda yo'lak (maqbaralar orasida).
const PLAZA_WALKS := [[Vector2(1738.1, 1327.2), Vector2(1868.1, 1332.0), 4.5]]

## Binolar oqimi uchun: p nuqta tarixiy maydon yadrosida bo'lsa o'sha yadro radiusi, aks holda 0.
func plaza_core(p: Vector2) -> float:
	for pl in PLAZAS:
		if p.distance_to(pl["c"]) < float(pl["core"]):
			return float(pl["core"])
	return 0.0


var plaza_mat: ShaderMaterial
func _build_plazas() -> void:
	var root := Node3D.new()
	root.name = "Plazas"
	add_child(root)
	plaza_mat = _season_tri(_plaza_tex(), 0.18, Color.WHITE, 0.88, 0.0)
	var brick := StandardMaterial3D.new()
	brick.cull_mode = BaseMaterial3D.CULL_DISABLED
	brick.albedo_color = Color(0.62, 0.36, 0.26)
	brick.roughness = 0.9
	var bench_xf: Array = []
	var lamp_xf: Array = []
	var flowers := {"gul_q": [], "gul_s": []}
	var y := Y_WALK + 0.015
	for pl in PLAZAS:
		var c: Vector2 = pl["c"]
		var r: float = pl["r"]
		# yo'l maydonni kesib o'tsa, radius qisqaradi (asfaltni yopmasin)
		for e in graph.edges_near(c, r + 30.0):
			var line: PackedVector2Array = graph.e_pts[e]
			var dmin := INF
			for i in line.size() - 1:
				dmin = minf(dmin, c.distance_to(Geometry2D.get_closest_point_to_segment(c, line[i], line[i + 1])))
			var dd: float = dmin - graph.carriage_width(e) / 2.0 - float(graph.e_sw[e]) - 0.3
			r = clampf(dd, float(pl["core"]) + 3.0, r)
		_hide_buildings_along(c, c, r * 0.85)
		root.add_child(_disc(c, r, y, plaza_mat, 56))
		root.add_child(_ring(c, r - 0.55, r, y + 0.004, brick))
		root.add_child(_ring(c, float(pl["core"]) - 0.3, float(pl["core"]) + 0.3, y + 0.004, brick))
		# o'rindiqlar markazga qarab, chiroqlar hoshiya yonida, gullar yadro chetida
		var mid := (float(pl["core"]) + r) * 0.5 + 0.6
		var n := maxi(6, int(TAU * mid / 9.0))
		for i in n:
			var a := TAU * (float(i) + 0.5) / float(n)
			var dir := Vector2(cos(a), sin(a))
			var q := c + dir * mid
			var fz := -dir
			if i % 3 != 2:
				bench_xf.append(Transform3D(Basis(Vector3(fz.y, 0, -fz.x), Vector3.UP, Vector3(fz.x, 0, fz.y)), Vector3(q.x, y, q.y)))
			if i % 2 == 0:
				var lq := c + dir * (r - 1.2)
				lamp_xf.append(Transform3D(Basis(Vector3(fz.y, 0, -fz.x), Vector3.UP, Vector3(fz.x, 0, fz.y)), Vector3(lq.x, y + 4.25, lq.y)))
		var fr := float(pl["core"]) + 1.0
		var nf := int(TAU * fr / 0.9)
		for i in nf:
			var a := TAU * float(i) / float(nf)
			var q := c + Vector2(cos(a), sin(a)) * (fr + (0.35 if i % 2 == 0 else -0.1))
			(flowers["gul_q" if (i / 4) % 2 == 0 else "gul_s"] as Array).append(Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * (0.9 + 0.2 * float(i % 3))), Vector3(q.x, y + 0.01, q.y)))
	for w in PLAZA_WALKS:
		var a: Vector2 = w[0]
		var b: Vector2 = w[1]
		var mi := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(float(w[2]), 0.05, a.distance_to(b))
		mi.mesh = bx
		mi.material_override = plaza_mat
		var dvec := (b - a).normalized()
		mi.transform = Transform3D(Basis(Vector3.UP, atan2(dvec.x, dvec.y)), Vector3((a.x + b.x) * 0.5, y - 0.015, (a.y + b.y) * 0.5))
		root.add_child(mi)
		_hide_buildings_along(a, b, float(w[2]) * 0.5)
	var GR := preload("res://scripts/osm_grass.gd")
	for pr in PLAZA_RECTS:
		_plaza_rect(root, pr["r"], bench_xf, lamp_xf)
		var R: Rect2 = pr["r"]
		GR.clears.append(PackedVector2Array([R.position, Vector2(R.end.x, R.position.y), R.end, Vector2(R.position.x, R.end.y)]))   # tosh maydonda o't tuplari o'smaydi
	for pl in PLAZAS:
		var disc := PackedVector2Array()
		for i in 16:
			disc.append(pl["c"] + Vector2.from_angle(TAU * i / 16.0) * float(pl["r"]))
		GR.clears.append(disc)
	plaza_bench_xf = bench_xf   # plaza_life.gd: o'rindiqdagi keksalar
	for s in StreetKit.bench():
		_mm(root, bench_xf, s[0], s[1], true)
	var lamp: Array = StreetKit.street_lamp()
	_mm(root, lamp_xf, lamp[0], pole_mat if pole_mat else StreetKit.mats()["m"], true)
	var lens := StandardMaterial3D.new()
	lens.albedo_color = Color(1.0, 0.95, 0.82)
	lens.emission_enabled = true
	lens.emission = Color(1.0, 0.9, 0.7)
	lens.emission_energy_multiplier = 0.0
	window_mats.append(lens)   # kunduz o'chiq, tunda set_night yoqadi
	_mm(root, lamp_xf, lamp[1], lens)
	# tunda haqiqiy yorug'lik: ko'cha chiroqlari ro'yxatiga (eng yaqinlariga SpotLight) va uzoqdan yerdagi iliq dog'
	var lpts: Array[Vector3] = []
	for t: Transform3D in lamp_xf:
		lpts.append(Vector3(t.origin.x, Terrain.at(Vector2(t.origin.x, t.origin.z)), t.origin.z))
	_lamp_pts.append_array(lpts)
	_lamp_glow(root, lpts, true)
	for kind in flowers:
		var tf: Array = StreetKit.tuft(kind)
		_mm(root, flowers[kind], tf[0], tf[1])
	stats["plazas"] = PLAZAS.size()


## Piyoda yo'lak ustidagi kichik binolarni (yaratilgan mahalla uylari) yashiradi, haqiqiy maqbaralar qoladi.
func _hide_buildings_along(a: Vector2, b: Vector2, hw: float) -> void:
	var blds: Array = doc["buildings"]
	for i in blds.size():
		var o: Array = blds[i][6]
		var p := Vector2(o[0], o[1])
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) < hw + minf(float(o[3]), float(o[4])) * 0.3:
			var nm := String(blds[i][7]) if (blds[i] as Array).size() > 7 else ""
			if nm == "" or nm == "null":
				_hidden_b[i] = true


func _disc(c: Vector2, r: float, y: float, mt: Material, seg: int) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lo := Y_ROAD - 0.06
	for i in seg:
		var a0 := TAU * float(i) / float(seg)
		var a1 := TAU * float(i + 1) / float(seg)
		var p0 := Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := Vector3(cos(a1) * r, 0, sin(a1) * r)
		st.set_normal(Vector3.UP)
		for v in [Vector3.ZERO, p0, p1]:
			st.add_vertex(Vector3(v.x + c.x, y, v.z + c.y))
		# chetdagi past bordyur yuzasi
		var n := Vector3(cos((a0 + a1) * 0.5), 0, sin((a0 + a1) * 0.5))
		st.set_normal(n)
		for v in [[p0, y], [p1, y], [p1, lo], [p0, y], [p1, lo], [p0, lo]]:
			var pv: Vector3 = v[0]
			st.add_vertex(Vector3(pv.x + c.x, v[1], pv.z + c.y))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mt
	mi.position.y = Terrain.at(c)
	return mi


func _ring(c: Vector2, r0: float, r1: float, y: float, mt: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var seg := 64
	for i in seg:
		var a0 := TAU * float(i) / float(seg)
		var a1 := TAU * float(i + 1) / float(seg)
		var d0 := Vector2(cos(a0), sin(a0))
		var d1 := Vector2(cos(a1), sin(a1))
		var q := [c + d0 * r0, c + d1 * r0, c + d1 * r1, c + d0 * r1]
		for j in [0, 2, 1, 0, 3, 2]:
			var v: Vector2 = q[j]
			st.add_vertex(Vector3(v.x, y + Terrain.at(v), v.y))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mt
	return mi


## Maydon plitkasi: och qum rang toshlar, har 4-qatorda terrakota naqsh chizig'i (eski shahar guzarlari).
func _plaza_tex() -> ImageTexture:
	var sz := 256
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var cell := 32
	for by in sz / cell:
		for bx in sz / cell:
			# och kulrang granit (haqiqiy Hast Imom maydoni kabi), har 4-qatorda biroz to'qroq kulrang chiziq
			var base := Color(0.84, 0.83, 0.8).darkened(r.randf_range(0.0, 0.07))
			if by % 4 == 0 and bx % 2 == 0:
				base = Color(0.66, 0.65, 0.63).darkened(r.randf_range(0.0, 0.05))
			for yy in cell:
				for xx in cell:
					var c := base
					if xx < 1 or yy < 1:
						c = Color(0.66, 0.62, 0.56)
					else:
						c = c.darkened(r.randf_range(0.0, 0.05))
					img.set_pixel(bx * cell + xx, by * cell + yy, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)



## Asfalt teksturasi (o'zimiz chizamiz): qora bitum ichida turli rangli tosh donachalari, 2 m katak.
var _asphalt: ImageTexture   # bir marta yasaladi (yo'l va eski trotuar bir xil teksturani ishlatadi)
func _asphalt_tex() -> ImageTexture:
	if _asphalt != null:
		return _asphalt
	var sz := 512
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var r := RandomNumberGenerator.new()
	r.seed = 4040
	img.fill(Color(0.2, 0.2, 0.205))
	for y in sz:
		for x in sz:
			var v := 0.17 + r.randf() * 0.07
			img.set_pixel(x, y, Color(v, v, v * 1.02))
	for i in 26000:
		var x := r.randi() % sz
		var y := r.randi() % sz
		var g := r.randf_range(0.3, 0.52)
		var tint := r.randf_range(-0.03, 0.03)
		var c := Color(g + tint, g, g - tint * 0.5)
		var rad := 1 if r.randf() < 0.8 else 2
		for dy in range(-rad + 1, rad):
			for dx in range(-rad + 1, rad):
				img.set_pixel((x + dx + sz) % sz, (y + dy + sz) % sz, c.darkened(0.15 * float(absi(dx) + absi(dy))))
	img.generate_mipmaps()
	_asphalt = ImageTexture.create_from_image(img)
	return _asphalt


## Bordyur toshi: 1 m bloklar, orasida choklar, ozgina sinilgan qirralar va kir (dunyo triplanar, 1 m = 1 tekstura).
func _curb_tex() -> ImageTexture:
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var r := RandomNumberGenerator.new()
	r.seed = 909
	for y in sz:
		for x in sz:
			var v := 0.66 + r.randf_range(-0.05, 0.05)
			if y > sz - 22:
				v -= 0.12 * float(y - (sz - 22)) / 22.0     # pastki qismi kirroq
			img.set_pixel(x, y, Color(v, v * 0.99, v * 0.96))
	for y in sz:
		for x in 3:
			img.set_pixel(x, y, Color(0.3, 0.3, 0.29))
	for i in 18:
		var cx := r.randi() % sz
		var cy := r.randi() % sz
		for k in 6:
			img.set_pixel((cx + k) % sz, cy, Color(0.45, 0.44, 0.42))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)



## Trotuar: Toshkentdagi kichik beton "kirpich" plitkalar (20 x 10 sm), yarim surilgan qatorlar,
## kulrang tuslar orasida ba'zan qizg'ish va to'q plitka, choklarda qum va kir. 512 px = 2 m.
func _brick_paver_tex() -> ImageTexture:
	var sz := 512
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var r := RandomNumberGenerator.new()
	r.seed = 3131
	img.fill(Color(0.36, 0.34, 0.31))
	var bw := 51.2
	var bh := 25.6
	for row in 20:
		var off := 0.0 if row % 2 == 0 else bw * 0.5
		for col in 11:
			var x0 := int(col * bw + off)
			var y0 := int(row * bh)
			var v := r.randf_range(0.58, 0.72)
			var c := Color(v, v * 0.985, v * 0.955)
			var pick := r.randf()
			if pick < 0.05:
				c = Color(v * 0.9, v * 0.76, v * 0.68)
			elif pick < 0.16:
				c = c.darkened(0.18)
			for yy in range(2, int(bh) - 1):
				for xx in range(2, int(bw) - 1):
					var e := r.randf_range(-0.025, 0.025)
					var edge := 0.0
					if xx < 4 or yy < 4 or xx > int(bw) - 4 or yy > int(bh) - 4:
						edge = -0.04
					img.set_pixel(posmod(x0 + xx, sz), y0 + yy, Color(c.r + e + edge, c.g + e + edge, c.b + e + edge))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# ============================================================ yo'l belgilari (Shayxontohur, 53-75)

var _sign_grid := {}

## OSM yo'l belgilari (build_city.py "rsigns": [x, z, tur] 1 give_way, 2 stop, 3 notekislik, 4 kamera) 64 m to'rda.
func _build_sign_grid() -> void:
	# POI lar plitka bo'yicha (fon oqimlar faqat o'qiydi, shuning uchun shu yerda, asosiy oqimda)
	var idx := {}
	for pz in doc.get("pois", []):
		var pk := tile_key(Vector2(pz["p"][0], pz["p"][1]))
		if not idx.has(pk):
			idx[pk] = []
		idx[pk].append(pz)
	doc["_poi_tiles"] = idx
	for q in doc.get("rsigns", []):
		var kk := Vector2i(floori(float(q[0]) / 64.0), floori(float(q[1]) / 64.0))
		if not _sign_grid.has(kk):
			_sign_grid[kk] = []
		(_sign_grid[kk] as Array).append(q)
	# ko'cha nomi lavhalari uchun umumiy mesh/material (fon oqimlar faqat o'qiydi)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.035
	pole.bottom_radius = 0.04
	pole.height = 2.9
	pole.radial_segments = 8
	_sn_pole = pole
	var plate := BoxMesh.new()
	plate.size = Vector3(1.0, 1.0, 1.0)
	_sn_plate = plate
	_sn_pole_mat = m(Color(0.42, 0.43, 0.44), 0.5)
	_sn_pole_mat.metallic = 0.6
	_sn_plate_mat = m(Color(0.07, 0.24, 0.55), 0.4)

var _sn_pole: Mesh
var _sn_plate: Mesh
var _sn_pole_mat: StandardMaterial3D
var _sn_plate_mat: StandardMaterial3D

## Ko'cha nomi lavhalari (master 143): chorrahada har nomli ko'cha uchun burchakdagi ustunda ko'k lavha,
## oq yozuv (haqiqiy OSM nomi), ko'chaga parallel, ikki tomondan o'qiladi. Yaqinda ko'rinadi (55 m).
func _tile_street_names(node: Node3D, k: String, td: Dictionary) -> void:
	var tk := k.split(",")
	if not SHX.intersects(Rect2(float(tk[0]) * TILE, float(tk[1]) * TILE, TILE, TILE)) or _sn_pole == null:
		return
	var poles: Array = []
	var plates: Array = []
	var seen := {}
	for ei in td.get("e", []):
		var e: int = ei
		var nm: String = graph.e_name[e]
		if nm == "" or graph.e_rank[e] < 1 or graph.e_len[e] < 30.0:
			continue
		for end in [0, 1]:
			var nd: int = graph.e_a[e] if end == 0 else graph.e_b[e]
			var nes: Array = graph.node_edges[nd]
			if nes.size() < 3:
				continue
			var other := false
			for o in nes:
				if graph.e_name[o] != nm:
					other = true
			var key := "%d|%s" % [nd, nm]
			if not other or seen.has(key):
				continue
			seen[key] = true
			var cut: Vector2 = graph.e_cut[e]
			var L: float = graph.e_len[e]
			var s := cut.x + 1.5 if end == 0 else L - cut.y - 1.5
			var sp: Array = RoadGraph.sample(graph.e_pts[e], clampf(s, 0.0, L))
			var d: Vector2 = sp[1]
			var rt := Vector2(-d.y, d.x) * (1.0 if end == 0 else -1.0)
			var sw: float = graph.e_sw[e]
			var c: Vector2 = sp[0] + rt * (graph.carriage_width(e) / 2.0 + clampf(sw * 0.75, 0.6, 2.2))
			if tile_key(c) != k or not SHX.has_point(c) or _tree_on_road(c, false, e):
				continue
			var y0 := Y_WALK if sw > 0.0 else Y_ROAD
			poles.append(Transform3D(Basis.IDENTITY, Vector3(c.x, y0 + 1.45, c.y)))
			var w := clampf(0.075 * nm.length() + 0.25, 0.8, 2.4)
			var dx := Vector3(d.x, 0, d.y)
			var bx := Basis(dx * w, Vector3(0, 0.3, 0), dx.cross(Vector3.UP) * 0.025)
			var pc := Vector3(c.x, y0 + 2.6, c.y) + Vector3(d.x, 0, d.y) * (w * 0.5 - 0.05)
			plates.append(Transform3D(bx, pc))
			for side in [1.0, -1.0]:
				var lb := Label3D.new()
				lb.text = nm
				lb.font_size = 40
				lb.outline_size = 0
				lb.pixel_size = 0.0042
				lb.modulate = Color(0.97, 0.97, 0.97)
				lb.double_sided = false
				lb.shaded = true
				lb.visibility_range_end = 55.0
				var fwd: Vector3 = Vector3(-rt.x, 0, -rt.y) * float(side)
				lb.transform = Transform3D(Basis(Vector3.UP.cross(fwd), Vector3.UP, fwd), pc + fwd * 0.016)
				node.add_child(lb)
	_mm(node, poles, _sn_pole, _sn_pole_mat, true)
	var pm := _mm(node, plates, _sn_plate, _sn_plate_mat, false)
	if pm:
		pm.visibility_range_end = 120.0


## r ichidagi eng yaqin OSM belgisi (tur kinds ichida) yoki [].
func _rsign_near(p: Vector2, r: float, kinds: Array) -> Array:
	var best: Array = []
	var bd := r
	for cx in range(floori((p.x - r) / 64.0), floori((p.x + r) / 64.0) + 1):
		for cy in range(floori((p.y - r) / 64.0), floori((p.y + r) / 64.0) + 1):
			for q in _sign_grid.get(Vector2i(cx, cy), []):
				var d := p.distance_to(Vector2(q[0], q[1]))
				if d < bd and int(q[2]) in kinds:
					bd = d
					best = q
	return best


## Ko'cha belgilari, kameralar va sun'iy notekisliklar. Haqiqiy OSM belgisi bo'lsa o'sha, bo'lmasa qoida bo'yicha:
## chorrahada kichik ko'cha "yo'l ber", katta ko'cha "asosiy yo'l"; bir tomonlama ko'cha boshida "bir tomonlama",
## oxirida "kirish taqiqlangan"; haqiqiy zebra oldida "piyoda o'tish joyi"; maktab oldida "bolalar" + notekislik.
## Belgi o'ng tomonda (o'ng qo'l harakati), bordyur ortida, kelayotgan haydovchiga qaragan.
func _tile_signs(node: Node3D, k: String, td: Dictionary) -> void:
	var tk := k.split(",")
	if not SHX.intersects(Rect2(float(tk[0]) * TILE, float(tk[1]) * TILE, TILE, TILE)):
		return
	var xf := {}
	for kind in StreetKit.SIGN_KINDS:
		xf[kind] = []
	var cams: Array = []
	var bumps: Array = [[], []]
	var used := {}
	var put := func(kind: String, e: int, q: Vector2, d: Vector2) -> void:
		var rt := Vector2(-d.y, d.x)
		var c: Vector2 = q + rt * (graph.carriage_width(e) / 2.0 + 0.5)
		if tile_key(c) != k or not SHX.has_point(c):
			return
		var ck := Vector3i(floori(c.x / 2.5), floori(c.y / 2.5), StreetKit.SIGN_KINDS.find(kind))
		if used.has(ck) or _tree_on_road(c, false, e):
			return
		used[ck] = true
		var fz := -d
		(xf[kind] as Array).append(Transform3D(Basis(Vector3(fz.y, 0, -fz.x), Vector3.UP, Vector3(fz.x, 0, fz.y)), Vector3(c.x, Y_WALK, c.y)))
	# s masofadagi nuqta va yo'nalish (a->b)
	var at := func(e: int, s: float) -> Array:
		return RoadGraph.sample(graph.e_pts[e], clampf(s, 0.0, graph.e_len[e]))
	for ei in td.get("e", []):
		var e: int = ei
		var cls := road_cls(e)
		if cls == 0:
			continue
		var L: float = graph.e_len[e]
		var cut: Vector2 = graph.e_cut[e]
		if L - cut.x - cut.y < 9.0:
			continue
		var fw: int = graph.e_f[e]
		var bw: int = graph.e_bk[e]
		# chorrahaga yaqinlashish: forward -> b uchi, backward -> a uchi
		for end in [1, 0]:
			if (end == 1 and fw == 0) or (end == 0 and bw == 0):
				continue
			var nd: int = graph.e_b[e] if end == 1 else graph.e_a[e]
			var nes: Array = graph.node_edges[nd]
			if nes.size() < 3 or graph.node_signal[nd] == 1:
				continue
			var s := L - cut.y - 4.0 if end == 1 else cut.x + 4.0
			var sp: Array = at.call(e, s)
			var d: Vector2 = sp[1] if end == 1 else -(sp[1] as Vector2)
			var real := _rsign_near(sp[0], 25.0, [1, 2])
			var kind := ""
			if not real.is_empty():
				kind = "stop" if int(real[2]) == 2 else "give_way"
			elif cls >= 3:
				var r0: int = graph.e_rank[e]
				var rmax := -1
				var rmin := 99
				for o in nes:
					if o != e:
						rmax = maxi(rmax, graph.e_rank[o])
						rmin = mini(rmin, graph.e_rank[o])
				if r0 < rmax:
					kind = "give_way"
				elif r0 >= 2 and rmin < r0:
					kind = "main_road"
			if kind != "":
				put.call(kind, e, sp[0], d)
		# tezlik cheklovi (OSM maxspeed): belgi keyingi chorrahagacha amal qiladi, shuning uchun har chorrahadan keyin
		var kmh := roundi(graph.e_spd[e] * 3.6)
		if cls >= 3 and kmh in [30, 40, 50, 70]:
			for st in [0, 1]:
				if (st == 0 and fw == 0) or (st == 1 and bw == 0):
					continue
				var nd0: int = graph.e_a[e] if st == 0 else graph.e_b[e]
				var fresh: bool = (graph.node_edges[nd0] as Array).size() >= 3
				for o in graph.node_edges[nd0]:
					if o != e and roundi(graph.e_spd[o] * 3.6) != kmh:
						fresh = true
				if fresh:
					var sp_s: Array = at.call(e, cut.x + 10.0 if st == 0 else L - cut.y - 10.0)
					put.call("speed%d" % kmh, e, sp_s[0], sp_s[1] if st == 0 else -(sp_s[1] as Vector2))
		# bir tomonlama ko'cha (2..5 turdagi ko'chalar)
		if cls >= 2 and cls <= 5 and (fw == 0) != (bw == 0):
			var fwd := fw > 0
			var s_in := cut.x + 6.0 if fwd else L - cut.y - 6.0
			var sp_in: Array = at.call(e, s_in)
			var d_in: Vector2 = sp_in[1] if fwd else -(sp_in[1] as Vector2)
			put.call("one_way", e, sp_in[0], d_in)
			var s_out := L - cut.y - 2.0 if fwd else cut.x + 2.0
			var nd_out: int = graph.e_b[e] if fwd else graph.e_a[e]
			if (graph.node_edges[nd_out] as Array).size() >= 2:
				var sp_out: Array = at.call(e, s_out)
				put.call("no_entry", e, sp_out[0], -(sp_out[1] as Vector2) if fwd else sp_out[1])
	# haqiqiy zebralar oldida "piyoda o'tish joyi" (svetoforlilari tashqari)
	var tx := float(tk[0]) * TILE
	var tz := float(tk[1]) * TILE
	for cx in range(floori(tx / 64.0), floori((tx + TILE) / 64.0) + 1):
		for cy in range(floori(tz / 64.0), floori((tz + TILE) / 64.0) + 1):
			for q in _cross_grid.get(Vector2i(cx, cy), []):
				if int(q[2]) != 1:
					continue
				var r: Dictionary = graph.nearest_road(Vector2(q[0], q[1]), 8.0, 1)
				if r.is_empty() or road_cls(r["edge"]) < 3 or graph.e_sw[r["edge"]] <= 0.0:
					continue
				var e: int = r["edge"]
				var d: Vector2 = r["dir"]
				if graph.e_f[e] > 0:
					put.call("crossing", e, r["point"] - d * 1.0, d)
				if graph.e_bk[e] > 0:
					put.call("crossing", e, r["point"] + d * 1.0, -d)
	# maktab / bog'cha: "bolalar" belgisi ikki yo'nalishda 25 m oldin + notekislik
	var bump_at: Array = []
	for pz in doc.get("_poi_tiles", {}).get(k, []):
		if pz["kind"] != "school" and pz["kind"] != "kindergarten":
			continue
		var r: Dictionary = graph.nearest_road(Vector2(pz["p"][0], pz["p"][1]), 60.0, 1)
		if r.is_empty() or road_cls(r["edge"]) < 3:
			continue
		bump_at.append([r["edge"], float(r["dist"])])
		var e: int = r["edge"]
		var sd: float = r["dist"]
		if graph.e_f[e] > 0:
			var sp: Array = at.call(e, sd - 25.0)
			put.call("children", e, sp[0], sp[1])
		if graph.e_bk[e] > 0:
			var sp: Array = at.call(e, sd + 25.0)
			put.call("children", e, sp[0], -(sp[1] as Vector2))
	# haqiqiy notekisliklar va kameralar
	for cx in range(floori(tx / 64.0), floori((tx + TILE) / 64.0) + 1):
		for cy in range(floori(tz / 64.0), floori((tz + TILE) / 64.0) + 1):
			for q in _sign_grid.get(Vector2i(cx, cy), []):
				var p := Vector2(q[0], q[1])
				if tile_key(p) != k or not SHX.has_point(p):
					continue
				if int(q[2]) == 3:
					var r: Dictionary = graph.nearest_road(p, 10.0, 0)
					if r.is_empty():
						continue
					var e: int = r["edge"]
					bump_at.append([e, float(r["dist"])])
					if graph.e_f[e] > 0:
						var sp: Array = at.call(e, float(r["dist"]) - 15.0)
						put.call("bump", e, sp[0], sp[1])
					if graph.e_bk[e] > 0:
						var sp: Array = at.call(e, float(r["dist"]) + 15.0)
						put.call("bump", e, sp[0], -(sp[1] as Vector2))
				elif int(q[2]) == 4:
					var r: Dictionary = graph.nearest_road(p, 30.0, 2)
					if r.is_empty():
						continue
					var e: int = r["edge"]
					var d: Vector2 = r["dir"]
					var rt := Vector2(-d.y, d.x) * (1.0 if float(r["off"]) >= 0.0 else -1.0)
					var c: Vector2 = (r["point"] as Vector2) + rt * (graph.carriage_width(e) / 2.0 + maxf(graph.e_sw[e], 1.0) - 0.4)
					if _tree_on_road(c, false, e):
						continue
					var fz: Vector2 = -rt
					cams.append(Transform3D(Basis(Vector3(fz.y, 0, -fz.x), Vector3.UP, Vector3(fz.x, 0, fz.y)), Vector3(c.x, Y_WALK, c.y)))
	# notekislik: qatnov qismi bo'ylab 0.5 m li sariq-qora rezina modullar
	for b in bump_at:
		var e: int = b[0]
		var sp: Array = at.call(e, b[1])
		var q: Vector2 = sp[0]
		if tile_key(q) != k:
			continue
		var d: Vector2 = sp[1]
		var rt := Vector2(-d.y, d.x)
		var w: float = graph.carriage_width(e) - 0.4
		var nmod := maxi(2, floori(w / 0.5))
		var bs := Basis(Vector3(rt.x, 0, rt.y), Vector3.UP, Vector3(-d.x, 0, -d.y))
		for i in nmod:
			var c := q + rt * ((i + 0.5) * 0.5 - nmod * 0.25)
			(bumps[i % 2] as Array).append(Transform3D(bs, Vector3(c.x, Y_ROAD, c.y)))
	var root := Node3D.new()
	root.name = "Signs"
	for kind in xf:
		for sf in StreetKit.road_sign(kind):
			var mi := _mm(root, xf[kind], sf[0], sf[1], true)
			if mi:
				mi.visibility_range_end = 160.0
	for sf in StreetKit.road_camera():
		var mi := _mm(root, cams, sf[0], sf[1], true)
		if mi:
			mi.visibility_range_end = 200.0
	var bm: Array = StreetKit.bump_modules()
	for i in 2:
		var mi := _mm(root, bumps[i], bm[i][0], bm[i][1])
		if mi:
			mi.visibility_range_end = 150.0
	if root.get_child_count() > 0:
		node.add_child(root)
	else:
		root.free()


var haze_mat: ShaderMaterial   # district edge curtain (set_night darkens it)
## Hudud chegarasi: 40 m tashqarida ko'rinmas devor (mashina/piyoda chiqib ketmaydi) va 80 m baland tuman pardasi
## (pastda quyuq, tepaga qarab shaffof): ufqda bo'shliq emas, uzoqdagi shahar tumanda ko'ringandek.
func _district_edge(r: Rect2) -> void:
	var g := r.grow(40.0)
	var c := [g.position, Vector2(g.end.x, g.position.y), g.end, Vector2(g.position.x, g.end.y)]
	var haze := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 col : source_color = vec4(0.78, 0.82, 0.86, 1.0);
uniform float night = 0.0;   // city.set_night: the unshaded pale curtain must not glow over the dark city
void fragment() {
	float h = UV.y;   // 0 tepada, 1 pastda
	ALBEDO = mix(col.rgb, vec3(0.025, 0.03, 0.05), night);
	// yaqinda shaffof: chegaraga 5 m kelgan kamera oq devorni emas, narigi yerni ko'radi (xato ovchisi d06)
	ALPHA = clamp(pow(h, 1.6) * 0.96, 0.0, 1.0) * smoothstep(6.0, 45.0, length(VERTEX));
}
"""
	haze.shader = sh
	haze_mat = haze
	for i in 4:
		var a: Vector2 = c[i]
		var b: Vector2 = c[(i + 1) % 4]
		var mid := (a + b) * 0.5
		var L := a.distance_to(b)
		var d := (b - a).normalized()
		var bs := Basis(Vector3(d.x, 0, d.y), Vector3.UP, Vector3(-d.y, 0, d.x))
		var wall := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		var gy := Terrain.at(mid)  # relyef: devor va tuman yer balandligidan
		bx.size = Vector3(L + 2.0, 160.0, 2.0)
		wall.shape = bx
		wall.transform = Transform3D(bs, Vector3(mid.x, gy + 40.0, mid.y))
		static_body.add_child(wall)
		var qm := QuadMesh.new()
		qm.size = Vector2(L + 160.0, 140.0)
		var mi := MeshInstance3D.new()
		mi.mesh = qm
		mi.material_override = haze
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.transform = Transform3D(bs, Vector3(mid.x, gy + 45.0, mid.y))
		mi.name = "DistrictHaze%d" % i
		add_child(mi)


## Ko'pburchak yuzasi (y balandlikda, tepaga qaragan).
func _flat_poly(poly: PackedVector2Array, y: float, mt: Material) -> MeshInstance3D:
	# relyef: katta maydon 16 m bo'laklarga bo'linadi, har uchi yer balandligida
	var pieces: Array = _grid_pieces(poly, 16.0) if Terrain.on else [poly]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for pc in pieces:
		var pp: PackedVector2Array = pc
		var idx := Geometry2D.triangulate_polygon(pp)
		for t in range(0, idx.size(), 3):
			var a := pp[idx[t]]; var b := pp[idx[t + 1]]; var c := pp[idx[t + 2]]
			if (b - a).cross(c - a) < 0.0:
				var tmp := b; b = c; c = tmp
			for q in [a, b, c]:
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(q.x, y + Terrain.at(q), q.y))
			any = true
	if not any:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mt
	return mi


## Hast Imom maydoni: hamma OSM maydonlari ustidan tosh plita, ichidagi kichik park bo'laklari maysa orolcha
## (g'isht hoshiyali), har orolcha atrofida o'rindiqlar, maydon cheti bo'ylab 24 m da chiroqlar.
func _plaza_rect(root: Node3D, R: Rect2, bench_xf: Array, lamp_xf: Array) -> void:
	var y := Y_AREA + 0.035
	var rp := PackedVector2Array([R.position, Vector2(R.end.x, R.position.y), R.end, Vector2(R.position.x, R.end.y)])
	var pv := _flat_poly(rp, y, plaza_mat)
	if pv:
		root.add_child(pv)
	var lawn: Material = area_mats.get("park", plaza_mat)
	var brick := StandardMaterial3D.new()
	brick.albedo_color = Color(0.62, 0.36, 0.26)
	brick.roughness = 0.9
	for a in doc["areas"]:
		if a["k"] != "park":
			continue
		var poly := P(a["pts"])
		if poly.size() < 3:
			continue
		var bb := Rect2(poly[0], Vector2.ZERO)
		for q in poly:
			bb = bb.expand(q)
		if R.grow(80.0).intersects(bb):
			plaza_lawns.append(poly)
		if not R.encloses(bb) or bb.get_area() > 4000.0:
			continue
		var isl := Geometry2D.offset_polygon(poly, -0.4)
		if isl.is_empty():
			continue
		var gi := _flat_poly(isl[0], y + 0.03, lawn)
		if gi:
			root.add_child(gi)
		var rim := _flat_poly(poly, y + 0.02, brick)
		if rim:
			root.add_child(rim)
		# o'rindiqlar orolcha chetida, orolchadan tashqariga qaragan
		var c := bb.get_center()
		for side in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			var q: Vector2 = c + side * (Vector2(bb.size.x, bb.size.y) * 0.5 + Vector2(1.2, 1.2))
			if not R.has_point(q) or Geometry2D.is_point_in_polygon(q, poly):
				continue
			var fz: Vector2 = side
			bench_xf.append(Transform3D(Basis(Vector3(fz.y, 0, -fz.x), Vector3.UP, Vector3(fz.x, 0, fz.y)), Vector3(q.x, y, q.y)))
	var per := R.size.x * 2.0 + R.size.y * 2.0
	var nl := int(per / 24.0)
	for i in nl:
		var t := (float(i) + 0.5) / float(nl) * per
		var q: Vector2
		var fz: Vector2
		if t < R.size.x:
			q = R.position + Vector2(t, 1.5); fz = Vector2(0, 1)
		elif t < R.size.x + R.size.y:
			q = Vector2(R.end.x - 1.5, R.position.y + t - R.size.x); fz = Vector2(-1, 0)
		elif t < R.size.x * 2.0 + R.size.y:
			q = Vector2(R.end.x - (t - R.size.x - R.size.y), R.end.y - 1.5); fz = Vector2(0, -1)
		else:
			q = Vector2(R.position.x + 1.5, R.end.y - (t - R.size.x * 2.0 - R.size.y)); fz = Vector2(1, 0)
		if _on_landmark_square(q):
			continue      # landmark plaza has its own lamps (the square's west edge runs through the mosque portal)
		lamp_xf.append(Transform3D(Basis(Vector3(fz.y, 0, -fz.x), Vector3.UP, Vector3(fz.x, 0, fz.y)), Vector3(q.x, y + 4.25, q.y)))


func _on_landmark_square(q: Vector2) -> bool:
	for poly: PackedVector2Array in preload("res://scripts/osm_grass.gd").clears:
		if Geometry2D.is_point_in_polygon(q, poly):
			return true
	return false


## Faqat Shayxontohur rejimida chegaradagi plitka: hududdan (40 m zaxira bilan) tashqaridagi binolar va ikki uchi
## ham tashqaridagi ko'chalar chizilmaydi, shunda tuman chegarasi toza ko'rinadi.
func _clip_tile(td: Dictionary) -> Dictionary:
	var g := play_rect.grow(40.0)
	var blds: Array = doc["buildings"]
	var out := td.duplicate()
	var b2: Array = []
	for bi in td.get("b", []):
		var o: Array = blds[bi][6]
		if g.has_point(Vector2(o[0], o[1])):
			b2.append(bi)
	out["b"] = b2
	var e2: Array = []
	for ei in td.get("e", []):
		if g.has_point(graph.node_pos[graph.e_a[ei]]) or g.has_point(graph.node_pos[graph.e_b[ei]]):
			e2.append(ei)
	out["e"] = e2
	return out


static func _bbox(poly: PackedVector2Array) -> Rect2:
	var bb := Rect2(poly[0], Vector2.ZERO)
	for q in poly:
		bb = bb.expand(q)
	return bb
