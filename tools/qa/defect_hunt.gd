extends Node
## Xarita kamchiliklari ovchisi (skill: .claude/skills/map-defect-hunter).
## `godot --path . -- --osm --maponly --defecthunt [--dharea=x0,z0,x1,z1] [--dhstep=260] [--dhshots=3]`
## Shayxontohur (city.SHX) bo'ylab to'r nuqtalarida plitkalarni quradi va geometrik/ma'lumot tekshiruvlarini
## o'tkazadi, har turdan eng yomonlarini yaqindan suratga oladi, so'ng 6 ta qat'iy joyda 4 ko'rinish
## (haydovchi, piyoda, yon, osmon) oladi. Natija: /tmp/defects/defects.json + *.png (defect_report.py o'qiydi).

const MapTour = preload("res://tools/osm/map_tour.gd")
const OUT := "/tmp/defects"
## Qat'iy tur joylari (map_nightly.sh bilan bir xil): har hisobot bir xil kadrlar bilan solishtiriladi.
const PLACES := [["hazratiimom", 3216, 2932], ["chorsu", 4097, 928], ["taxtapul", 1850, 3000],
	["sebzor", 2140, 2902], ["rivier", 2128, 3150], ["mahalla", 1289, 3160]]
## Tur -> [egasi (thread), og'irlik 3 katta / 2 o'rta / 1 mayda, o'zbekcha nomi]
const CATS := {
	"havoda": ["map", 3, "Havoda turgan narsa"],
	"komilgan": ["map", 2, "Yerga ko'milgan narsa"],
	"qiyshiq_ustun": ["map", 3, "Qiyshiq ustun/chiroq"],
	"ustun_dalada": ["map", 2, "Yo'lsiz joyda (dalada) ustun/chiroq"],
	"ustun_zich": ["map", 2, "Ustunlar juda zich"],
	"yolda_narsa": ["map", 3, "Qatnov qismida turgan narsa"],
	"ot_qoplamada": ["map", 2, "O't asfalt/trotuar ustida"],
	"materialsiz": ["buildings", 3, "Materialsiz (oq/kulrang) quti"],
	"takror": ["map", 2, "Bir joyda ikki marta (z-fighting)"],
	"trotuar_uziladi": ["map", 3, "Trotuar/bordyur to'satdan tugaydi"],
	"trotuar_pogona": ["map", 2, "Trotuar eni keskin o'zgaradi"],
	"bordyur_chorraha": ["map", 2, "Chorrahada bordyur bir tomonda bor, bir tomonda yo'q"],
	"median_chorrahada": ["map", 3, "Ajratuvchi (median) chorrahaga kirib ketgan"],
	"chorraha_rang": ["map", 2, "Chorraha asfalti ko'chadan boshqa rangda"],
	"nomsiz_kocha": ["map", 1, "Katta ko'chaning nomi yo'q"],
	"bino_yolda": ["buildings", 3, "Bino qatnov qismida"],
	"bino_ustma_ust": ["buildings", 3, "Binolar ustma-ust"],
	"bino_qiyalik": ["buildings", 2, "Bino qiya yerda: bir cheti havoda/ko'milgan"],
	"bino_tomsiz": ["buildings", 3, "Bino poligoni buzuq (tomsiz/ichi bo'sh)"],
	"qatlam": ["game", 3, "Xarita qatlami o'chiq"],
}

var main
var city
var g
var mt     # map_tour: _floatcheck va _roadcheck qayta ishlatiladi
var defects: Array = []
var _seen := {}
var inventory := {}      # tur -> [soni, aabb]
var poles: Array[Vector2] = []
var _pole_seen := {}
## Qamrov: har detektor nechta narsani tekshirdi. 0 = TEKSHIRILMAGAN (toza degani emas).
var cov := {}

func _c(k: String, n := 1) -> void:
	cov[k] = int(cov.get(k, 0)) + n

## Real vaqt bo'yicha kutish (bulutda o'yin vaqti sekinlashadi, SceneTreeTimer ishonchsiz).
func _wait_ms(ms: int) -> void:
	var t := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < t:
		await get_tree().process_frame

func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with(k + "="):
			return String(a).get_slice("=", 1)
	return d

## Kamchilik qo'shadi; bir turdagi 4 m ichidagi takrorlar bitta sanaladi (soni oshadi).
func add(cat: String, pos: Vector3, info: String, score: float = 1.0, kind := "") -> void:
	var key := "%s|%d|%d" % [cat, floori(pos.x / 4.0), floori(pos.z / 4.0)]
	if _seen.has(key):
		defects[_seen[key]]["n"] += 1
		return
	_seen[key] = defects.size()
	var c: Array = CATS[cat]
	var owner: String = c[0]
	if cat in ["havoda", "komilgan", "materialsiz", "takror"] and _is_building_kind(kind):
		owner = "buildings"
	defects.append({"cat": cat, "title": c[2], "owner": owner, "sev": c[1], "score": score,
		"pos": [snappedf(pos.x, 0.1), snappedf(pos.y, 0.1), snappedf(pos.z, 0.1)], "info": info, "kind": kind, "n": 1, "shots": []})

func _is_building_kind(k: String) -> bool:
	var s := k.to_lower()
	for w in ["bld", "bino", "roof", "tom", "facade", "fasad", "mosque", "masjid", "landmark", "lm_", "house", "uy", "panel", "wall", "devor"]:
		if w in s:
			return true
	return false


func run(m) -> void:
	main = m
	main.start_game(3, true)
	main.state.tut = 5
	main.state.hour = float(_arg("--dhhour", "13"))
	main._update_env(true)
	city = main.city
	g = city.graph
	mt = MapTour.new()
	add_child(mt)
	mt.main = main
	main.hud.visible = false
	main.free_cam = true
	DirAccess.make_dir_recursive_absolute(OUT)
	DirAccess.make_dir_recursive_absolute("/tmp/tour")
	await _wait_ms(2000)
	var area: Rect2 = city.SHX
	var ar := _arg("--dharea", "")
	if ar != "":
		var v := ar.split(",")
		area = Rect2(float(v[0]), float(v[1]), float(v[2]) - float(v[0]), float(v[3]) - float(v[1]))
	var t0 := Time.get_ticks_msec()
	if _arg("--dhpass", "scan") == "shots":
		# 2-o'tish: eng yuqori grafikada faqat kadrlar (1-o'tish natijasini o'qiydi)
		var f := FileAccess.open(OUT + "/defects.json", FileAccess.READ)
		var doc: Dictionary = JSON.parse_string(f.get_as_text())
		f.close()
		defects = doc["defects"]
		cov = doc.get("coverage", {})
		inventory = {}
		for it in doc.get("inventory", []):
			inventory[it[0]] = [it[1], it[2]]
		await _shoot_defects(int(_arg("--dhshots", "3")))
		await _tour()
		_save()
		print("[dh] shots done in %d s" % ((Time.get_ticks_msec() - t0) / 1000))
		get_tree().quit()
		return
	if "--dhplant" in OS.get_cmdline_user_args():
		_plant(area.get_center())
	_layer_check()
	_graph_checks(area)
	_building_checks(area)
	_grass_checks(area)
	print("[dh] data checks %d ms, %d defects" % [Time.get_ticks_msec() - t0, defects.size()])
	var step := float(_arg("--dhstep", "260"))
	var probes: Array[Vector2] = []
	var y := area.position.y + step * 0.5
	while y < area.end.y:
		var x := area.position.x + step * 0.5
		while x < area.end.x:
			probes.append(Vector2(x, y))
			x += step
		y += step
	for pi in probes.size():
		var p: Vector2 = probes[pi]
		if g.nearest_road(p, step * 0.7, 0).is_empty():
			continue     # hech qanday ko'cha yo'q (bo'sh to'r katagi)
		await _load_at(p)
		_c("probe")
		if city.tiles.is_empty():
			_c("probe_bo'sh")
		_scan_nodes(p, step * 0.75)
		var fcb: Array = mt._floatcheck(city, p, "dh_%02d" % pi)
		var fl := FileAccess.open("/tmp/tour/floatcheck_dh_%02d.txt" % pi, FileAccess.READ)
		if fl:
			_c("havoda/komilgan", fl.get_line().get_slice(" ", 1).to_int())
		for fr in fcb:
			var tag: String = String(fr[1]).get_slice(" ", 0)
			add(tag, fr[2], "%.2f m, ostida: %s" % [fr[0], fr[3]], float(fr[0]), String(fr[1]).substr(tag.length() + 1))
		print("[dh] probe %d/%d %s defects=%d" % [pi + 1, probes.size(), p, defects.size()])
	_lamp_checks(area)
	_save()
	print("[dh] done %d defects in %d s" % [defects.size(), (Time.get_ticks_msec() - t0) / 1000])
	get_tree().quit()


## Plitkalarni yuklash: shu vaqt 3D chizilmaydi (bulutdagi dasturiy GPU da ultra kadr ~6 s, yuklash yuzlab kadr).
var _last_load := Vector2(INF, INF)
func _load_at(p: Vector2, keep_3d := false) -> void:
	if p.distance_to(_last_load) < 60.0:
		return
	_last_load = p
	get_viewport().disable_3d = not keep_3d
	city.set_focus(Vector3(p.x, 0, p.y))
	await _wait_ms(400)
	var guard := 0
	while (not city._queue.is_empty() or not city._pending.is_empty()) and guard < 3000:
		await get_tree().process_frame
		guard += 1
	await _wait_ms(1200)
	for f in 4:
		await get_tree().physics_frame
	get_viewport().disable_3d = false


## Detektorlar ishlashini isbotlash (--dhplant): yo'lga qiyshiq, materialsiz ustun va havoda quti qo'yadi.
## Hisobotda shu uchtasi chiqmasa, detektor buzilgan (toza degani emas).
func _plant(c: Vector2) -> void:
	var r: Dictionary = g.nearest_road(c, 400.0, 2)
	var q: Vector2 = r["point"]
	var y0: float = Terrain.at(q) if Terrain.on else 0.0
	var pole := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.1; cm.bottom_radius = 0.1; cm.height = 6.0
	pole.mesh = cm
	city.add_child(pole)
	pole.global_transform = Transform3D(Basis(Vector3(0, 0, 1), deg_to_rad(8.0)), Vector3(q.x, y0 + 3.0, q.y))
	var box := MeshInstance3D.new()
	box.mesh = BoxMesh.new()
	city.add_child(box)
	box.global_position = Vector3(q.x + 3.0, y0 + 4.0, q.y)
	print("[dh] plant at ", q)

# ------------------------------------------------------------------ qatlamlar

func _layer_check() -> void:
	# map-only o'yinda Start xaritaning faqat shu qatlamlarini quradi: hammasi tayyor qatlam ko'rinishi shart
	var want := int(_arg("--dhwantlayers", "9"))
	if int(main.MAP_LAYERS) < want:
		add("qatlam", Vector3.ZERO, "main.MAP_LAYERS=%d, kerak >= %d (faqat %d-qatlamgacha ko'rinadi)" % [main.MAP_LAYERS, want, main.MAP_LAYERS], 10.0)
	if int(city.layers) < want:
		add("qatlam", Vector3(1, 0, 0), "bu ishga tushishda city.layers=%d" % city.layers, 9.0)


# ------------------------------------------------------------------ yo'l grafi: trotuar, median, chorraha

func _graph_checks(area: Rect2) -> void:
	for n in g.node_edges.size():
		var np: Vector2 = g.node_pos[n]
		if not area.has_point(np):
			continue
		var es: Array = g.node_edges[n]
		var live: Array = []
		for e in es:
			if not g.e_out(e):
				live.append(e)
		if live.is_empty():
			continue
		var P3 := Vector3(np.x, Terrain.at(np) if Terrain.on else 0.0, np.y)
		_c("tugun")
		if live.size() >= 3:
			_c("chorraha")
		if live.size() == 2:
			var a: int = live[0]; var b: int = live[1]
			var sa: float = g.e_sw[a]; var sb: float = g.e_sw[b]
			if (sa > 0.0) != (sb > 0.0) and g.e_rank[a] >= 1 and g.e_rank[b] >= 1:
				add("trotuar_uziladi", P3, "davomida trotuar %s m -> %s m (%s)" % [sa, sb, g.e_name[a]], maxf(sa, sb))
			elif sa > 0.0 and sb > 0.0 and absf(sa - sb) > 1.2:
				add("trotuar_pogona", P3, "trotuar eni %.1f -> %.1f m (%s)" % [sa, sb, g.e_name[a]], absf(sa - sb))
		elif live.size() == 1:
			var e1: int = live[0]
			if g.e_sw[e1] > 0.0 and g.e_rank[e1] >= 2 and float(g.e_len[e1]) > 20.0:
				add("trotuar_uziladi", P3, "berk ko'cha uchida trotuar to'satdan tugaydi (%s)" % g.e_name[e1], 1.0)
		if live.size() >= 3:
			var with_sw := 0
			var best := -1
			var cls := {}
			for e in live:
				if g.e_sw[e] > 0.0:
					with_sw += 1
				cls[city.road_cls(e)] = true
				best = maxi(best, g.e_rank[e])
			if with_sw > 0 and with_sw < live.size():
				var minor_ok := true     # hovli/xizmat yo'li qo'shilsa trotuar yo'qligi tabiiy
				for e in live:
					if g.e_sw[e] <= 0.0 and g.e_rank[e] >= 2 and not _is_link(e):     # OSM *_link burilish yo'li: trotuarsiz, atayin
						minor_ok = false
				if not minor_ok:
					add("bordyur_chorraha", P3, "%d/%d tarmoqda trotuar bor" % [with_sw, live.size()], float(live.size() - with_sw))
			if cls.size() > 1:
				var jc: int = city._junction_cls(n)
				var other: Array = []
				for e in live:
					if city.road_cls(e) != jc and g.e_rank[e] >= 2:
						other.append("%s(%d)" % [g.e_name[e], city.road_cls(e)])
				if not other.is_empty():
					add("chorraha_rang", P3, "chorraha turi %d, tarmoqlar: %s" % [jc, ", ".join(other)], float(other.size()))
			# median chorrahaga kirib ketishi: median uchi kesishgan ko'chaning qatnov qismi ichida
			for e in live:
				if float(g.e_med[e]) < 0.5:
					continue
				var cut: float = g.e_cut[e].x if int(g.e_a[e]) == n else g.e_cut[e].y
				var reach := 0.0
				for o in live:
					if o != e:
						reach = maxf(reach, float(g.carriage_width(o)) / 2.0)
				if cut < reach - 0.5:
					add("median_chorrahada", P3, "%s: median uchi chorraha markazidan %.1f m, kesishgan qatnov %.1f m" % [g.e_name[e], cut, reach], reach - cut)
	for e in g.e_len.size():
		if g.e_out(e) or g.e_rank[e] < 3 or float(g.e_len[e]) < 60.0 or g.e_name[e] != "":
			continue
		var mp: Vector2 = MapTour.RoadGraph.sample(g.e_pts[e], float(g.e_len[e]) * 0.5)[0]
		if area.has_point(mp):
			add("nomsiz_kocha", Vector3(mp.x, 0, mp.y), "rank %d, %.0f m" % [g.e_rank[e], g.e_len[e]], 0.5)


# ------------------------------------------------------------------ binolar (ma'lumot)

func _building_checks(area: Rect2) -> void:
	var blds: Array = city.doc["buildings"]
	var grid := {}
	for bi in blds.size():
		var b: Array = blds[bi]
		var o: Array = b[6]
		var c := Vector2(float(o[0]), float(o[1]))
		if not area.has_point(c) or (city._hidden_b.has(bi) if "_hidden_b" in city else false):
			continue
		var poly: PackedVector2Array = city.P(b[0])
		if poly.size() < 3:
			continue
		var C3 := Vector3(c.x, Terrain.at(c) if Terrain.on else 0.0, c.y)
		_c("bino")
		if Geometry2D.triangulate_polygon(poly).is_empty():
			add("bino_tomsiz", C3, "bino %d: %d nuqtali poligon uchburchaklarga bo'linmaydi" % [bi, poly.size()], 1.0, "bld")
		if Terrain.on:
			var lo := INF; var hi := -INF
			for q in poly:
				var hq: float = Terrain.at(q)
				lo = minf(lo, hq); hi = maxf(hi, hq)
			if hi - lo > 1.2:
				add("bino_qiyalik", C3, "bino %d: tagida yer %.1f m farq qiladi" % [bi, hi - lo], hi - lo, "bld")
		var inroad := 0
		for q in [c, (poly[0] + c) * 0.5, (poly[poly.size() / 2] + c) * 0.5]:
			if city._tree_on_road(q, false):
				inroad += 1
		if inroad >= 2:
			add("bino_yolda", C3, "bino %d markazi qatnov qismida" % bi, float(inroad), "bld")
		var ck := Vector2i(floori(c.x / 40.0), floori(c.y / 40.0))
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				for bj in grid.get(ck + Vector2i(dx, dz), []):
					var pj: PackedVector2Array = city.P(blds[bj][0])
					var inter := Geometry2D.intersect_polygons(poly, pj)
					var ar := 0.0
					for ip in inter:
						ar += absf(_area(ip))
					if ar > 4.0:
						add("bino_ustma_ust", C3, "bino %d va %d %.0f m2 ustma-ust" % [bi, bj, ar], ar, "bld")
		if not grid.has(ck):
			grid[ck] = []
		grid[ck].append(bi)

static func _area(p: PackedVector2Array) -> float:
	var s := 0.0
	for i in p.size():
		s += p[i].cross(p[(i + 1) % p.size()])
	return s * 0.5


# ------------------------------------------------------------------ sahna tugunlari (qurilgan plitkalar)

var _cur: Node = null
func _scan_nodes(p: Vector2, rad: float) -> void:
	var dup := {}
	var stack: Array = [city]
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		for ch in nd.get_children():
			stack.append(ch)
		if nd is MultiMeshInstance3D:
			var mmi := nd as MultiMeshInstance3D
			var mm := mmi.multimesh
			if mm == null or mm.mesh == null or not mmi.is_visible_in_tree():
				continue
			var kind := _kind(mm.mesh, mmi)
			var ab := mm.mesh.get_aabb()
			_inv(kind, mm.instance_count, ab, mmi)
			var nomat := mmi.material_override == null and _mesh_nomat(mm.mesh)
			var grass := false     # o't shaderda kamera atrofiga o'raladi: nusxa joyi haqiqiy emas (_grass_checks niqobdan)
			if _is_grass(kind) or String(mmi.get_parent().name) in ["Grass", "Birds"]:
				continue
			var pole := not _kit_part(kind) and ab.size.y >= 2.5 and maxf(ab.size.x, ab.size.z) <= 0.8 and ab.size.y > 4.0 * maxf(ab.size.x, ab.size.z)
			var solid := ab.size.y >= 0.3 and minf(ab.size.x, ab.size.z) >= 0.06 and maxf(ab.size.x, ab.size.z) <= 12.0
			for i in mm.instance_count:
				var t: Transform3D = mmi.global_transform * mm.get_instance_transform(i)
				var o := t.origin
				var o2 := Vector2(o.x, o.z)
				if o2.distance_to(p) > rad or t.basis.get_scale().y < 0.05:
					continue
				_cur = mmi
				_node_checks(kind, t, ab, nomat, grass, pole, solid, dup)
		elif nd is MeshInstance3D:
			var mi := nd as MeshInstance3D
			if mi.mesh == null or not mi.is_visible_in_tree():
				continue
			var t2 := mi.global_transform
			if Vector2(t2.origin.x, t2.origin.z).distance_to(p) > rad:
				continue
			var kind2 := _kind(mi.mesh, mi)
			var ab2 := mi.mesh.get_aabb()
			_inv(kind2, 1, ab2, mi)
			var nomat2 := mi.material_override == null and _mesh_nomat(mi.mesh, mi)
			var pole2 := not _kit_part(kind2) and ab2.size.y >= 2.5 and maxf(ab2.size.x, ab2.size.z) <= 0.8 and ab2.size.y > 4.0 * maxf(ab2.size.x, ab2.size.z)
			var solid2 := ab2.size.y >= 0.3 and minf(ab2.size.x, ab2.size.z) >= 0.06 and maxf(ab2.size.x, ab2.size.z) <= 12.0
			_node_checks(kind2, t2, ab2, nomat2, false, pole2, solid2, dup)
			if solid2 and not _kit_part(kind2) and not _road_furniture(kind2):
				_float_single(mi, kind2, ab2)

func _node_checks(kind: String, t: Transform3D, ab: AABB, nomat: bool, grass: bool, pole: bool, solid: bool, dup: Dictionary) -> void:
	var o := t.origin
	var o2 := Vector2(o.x, o.z)
	_c("narsa")
	if pole:
		_c("ustun")
	if grass:
		_c("o't")
	if nomat:
		var wab := t * ab
		add("materialsiz", wab.get_center(), "%s %.1fx%.1fx%.1f m material yo'q" % [kind, wab.size.x, wab.size.y, wab.size.z], wab.size.length(), kind)
	if pole:
		var pk := Vector2i(roundi(o2.x * 2.0), roundi(o2.y * 2.0))
		if not _pole_seen.has(pk):
			_pole_seen[pk] = true
			poles.append(o2)
		var tilt := rad_to_deg(t.basis.y.normalized().angle_to(Vector3.UP))
		if tilt > 3.0:
			add("qiyshiq_ustun", o, "%s %.1f° qiyshaygan" % [kind, tilt], tilt, kind)
	if grass and city._tree_on_road(o2, true):
		add("ot_qoplamada", o, "%s yo'l/trotuar ustida" % kind, 1.0, kind)
	if solid and not grass and not _road_furniture(kind) and city._tree_on_road(o2, false) and not _median_post(o2, t * ab):
		if _kit_part(kind):     # bino devori bo'lagi qatnov qismida: bino yo'lga chiqib turibdi
			add("bino_yolda", o, "fasad bo'lagi %s qatnov qismida" % kind, 2.0, "bld " + kind)
		else:
			var wb := t * ab
			var hy: float = wb.position.y - (Terrain.h(o.x, o.z) if Terrain.on else 0.0)
			if wb.size.y < 0.2 and maxf(wb.size.x, wb.size.z) > 2.0 and hy > 1.0:
				# gorizontal ingichka (gaz quvuri, sim) ko'cha ustidan o'tadi: past bo'lsa mashina tegadi
				if hy < 4.5 and _inside_lane(o2, 0.25):     # devordagi quvur asfalt chetidan 0.25 m gacha: atayin (tor ko'cha devordan devorgacha)
					add("yolda_narsa", o, "%s qatnov qismi ustida yoki chetida, %.1f m balandda (ustidan o'tsa ~5 m kerak)" % [kind, hy], 4.5 - hy, kind + " osma")
			else:
				add("yolda_narsa", o, "%s qatnov qismida" % kind, ab.size.y, kind)
			if OS.has_environment("DH_DEBUG"):
				print("[dh] yn_dbg ", o2, " ", _cur.get_path() if _cur else "", " scale=", t.basis.get_scale(), " wab=", (t * ab).size, " bot=%.2f T=%.2f" % [(t * ab).position.y, Terrain.h(o.x, o.z) if Terrain.on else 0.0])
	# bir xil mesh, bir xil joy va burilish: ikki marta chizilgan (titraydi)
	var dk := "%s|%d|%d|%d|%d" % [kind, roundi(o.x * 20.0), roundi(o.y * 20.0), roundi(o.z * 20.0), roundi(t.basis.get_euler().y * 50.0)]
	if dup.has(dk):
		add("takror", o, "%s ikki marta bir joyda" % kind, 1.0, kind)
	dup[dk] = true

## Alohida MeshInstance3D (MultiMesh emas) havoda/ko'milganmi: _floatcheck faqat MultiMesh ni ko'radi.
func _float_single(mi: MeshInstance3D, kind: String, ab: AABB) -> void:
	var w := mi.global_transform * ab
	var c := w.get_center()
	var base := w.position.y
	var sp: PhysicsDirectSpaceState3D = city.get_world_3d().direct_space_state
	for dv in [Vector3(1.2, 0, 0), Vector3(-1.2, 0, 0), Vector3(0, 0, 1.2), Vector3(0, 0, -1.2)]:
		var wh: Dictionary = sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(c.x, base + 0.3, c.z), Vector3(c.x, base + 0.3, c.z) + dv))
		if not wh.is_empty() and absf((wh["normal"] as Vector3).y) < 0.5:
			return     # devorga osilgan
	var h: Dictionary = sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(c.x, base + 1.0, c.z), Vector3(c.x, base - 30.0, c.z)))
	var T: float = Terrain.h(c.x, c.z) if Terrain.on else 0.0
	var gy: float = (h["position"] as Vector3).y if not h.is_empty() else T
	var top := maxf(gy, T + city.Y_AREA + 0.03)
	if city._tree_on_road(Vector2(c.x, c.z), true):
		top = maxf(gy, T + city.Y_WALK)
	_c("havoda/komilgan")
	var Tlo := T     # eng past burchakdagi yer: qiyalikda markaz bo'yicha o'lchash yolg'on "ko'milgan" beradi
	if Terrain.on:
		for cx in [w.position.x, w.end.x]:
			for cz in [w.position.z, w.end.z]:
				Tlo = minf(Tlo, Terrain.h(cx, cz))
	if base > top + 0.6:
		add("havoda", Vector3(c.x, base, c.z), "%.2f m havoda (alohida mesh)" % (base - top), base - top, kind)
	elif w.end.y < Tlo - 0.3 and gy > T - 0.4:     # butunlay yer ostida (ostida kanal/ariq o'zani emas)
		add("komilgan", Vector3(c.x, T, c.z), "butunlay yer ostida: tepasi eng past yerdan %.1f m pastda (balandlik relyefga qo'shilmagan?)" % (Tlo - w.end.y), Tlo - w.end.y, kind)

func _kind(mesh: Mesh, gi: Node) -> String:
	if mesh.resource_name != "":
		return mesh.resource_name
	if mesh.resource_path != "":
		return mesh.resource_path.get_file()
	# nomsiz mesh: ota tugun turi (plitka raqamisiz) + o'lcham + material nomi, turlar bo'yicha guruhlansin
	var ab := mesh.get_aabb()
	var par := String(gi.get_parent().name)
	if par.begins_with("tile_"):
		par = "tile"
	var mh := ""
	var mat: Material = (gi as GeometryInstance3D).material_override
	if mat == null and mesh.get_surface_count() > 0:
		mat = mesh.surface_get_material(0)
	if mat != null:
		mh = mat.resource_name if mat.resource_name != "" else (String((mat as ShaderMaterial).shader.resource_path).get_file() if mat is ShaderMaterial and (mat as ShaderMaterial).shader else mat.get_class())
	return "%s/%.1fx%.1fx%.1f %s" % [par, ab.size.x, ab.size.y, ab.size.z, mh]

## Yuzalardan birortasida material bo'lmasa (ochiq oq/kulrang standart material ko'rinadi).
func _mesh_nomat(mesh: Mesh, mi: MeshInstance3D = null) -> bool:
	for s in mesh.get_surface_count():
		if mesh.surface_get_material(s) == null and (mi == null or mi.get_surface_override_material(s) == null):
			return true
	return false

## Bino fasad/mahalla kit bo'laklari (quvur, konditsioner, darvoza ustuni): ustun emas.
func _kit_part(kind: String) -> bool:
	return mt.fc_facade.search(kind) != null or kind.begins_with("mh_") or kind.begins_with("kit_")

func _is_grass(kind: String) -> bool:
	var s := kind.to_lower()
	return "grass" in s or "maysa" in s or "chim" in s or "o't" in s or "weed" in s

## Yo'lda bo'lishi kerak bo'lgan narsalar (konus, lyuk, belgi ustuni yo'l chetida, svetofor).
## OSM highway=*_link (burilish yo'li). Qirralar lug'ati _prune_outside dan keyin ham "hw" ni saqlaydi.
func _is_link(e: int) -> bool:
	var edges: Array = city.doc.get("edges", [])
	return e < edges.size() and String((edges[e] as Dictionary).get("hw", "")).ends_with("_link")

## Ingichka ustun (panjara, belgi ustuni) faqat qatnov qismining ichida tursa xato: ko'cha o'rtasidagi
## yashil-oq panjara ustuni (median chizig'ida) va bordyur yonidagi ustun (chetdan 0.3 m gacha) atayin.
func _median_post(o2: Vector2, wab: AABB) -> bool:
	if maxf(wab.size.x, wab.size.z) > 0.35:
		return false
	for e in g.edges_near(o2, 25.0):
		var half: float = g.carriage_width(e) * 0.5
		var med: float = g.e_med[e]
		var line: PackedVector2Array = g.e_pts[e]
		for k in line.size() - 1:
			var d := o2.distance_to(Geometry2D.get_closest_point_to_segment(o2, line[k], line[k + 1]))
			if d > med * 0.5 + 0.35 and d < half - 0.1:
				if OS.has_environment("DH_DEBUG"):
					print("[dh] post_dbg ", o2, " e=%d d=%.2f half=%.2f med=%.2f rk=%d hw=%s sz=%s" % [e, d, half, med, g.e_rank[e], String((city.doc["edges"][e] as Dictionary).get("hw", "")), wab.size])
				return false     # bo'lak ichida: haqiqiy xato
	return true

## Nuqta qatnov qismining ichida, chetidan kamida `margin` m (median chizig'i hisobga olinmaydi).
func _inside_lane(o2: Vector2, margin: float) -> bool:
	for e in g.edges_near(o2, 25.0):
		var half: float = g.carriage_width(e) * 0.5
		var med: float = g.e_med[e]
		var line: PackedVector2Array = g.e_pts[e]
		for k in line.size() - 1:
			var d := o2.distance_to(Geometry2D.get_closest_point_to_segment(o2, line[k], line[k + 1]))
			if d > med * 0.5 + margin and d < half - margin:
				return true
	return false

func _road_furniture(kind: String) -> bool:
	var s := kind.to_lower()
	for w in ["cone", "konus", "manhole", "lyuk", "marking", "zebra", "signal", "svetofor", "sign", "belgi", "bump", "car", "bus", "mashina", "decal", "stripe", "line"]:
		if w in s:
			return true
	return false

var _inv_seen := {}
func _inv(kind: String, n: int, ab: AABB, nd: Object = null) -> void:
	if nd != null:
		if _inv_seen.has(nd.get_instance_id()):
			return
		_inv_seen[nd.get_instance_id()] = true
	if not inventory.has(kind):
		inventory[kind] = [0, "%.2fx%.2fx%.2f" % [ab.size.x, ab.size.y, ab.size.z]]
	inventory[kind][0] += n


# ------------------------------------------------------------------ chiroqlar (yo'l bo'yida bo'lishi kerak)

func _lamp_checks(area: Rect2) -> void:
	var pts: Array = []
	if "_lamp_pts" in city:
		for lp in city._lamp_pts:
			pts.append(Vector2((lp as Vector3).x, (lp as Vector3).z))
	pts.append_array(poles)
	var cells := {}
	var seen := {}     # _lamp_pts ga plitka har qayta qurilganda yana qo'shiladi: bir joy bir marta sanalsin
	for q: Vector2 in pts:
		if not area.has_point(q):
			continue
		var sk := Vector2i(roundi(q.x * 2.0), roundi(q.y * 2.0))
		if seen.has(sk):
			continue
		seen[sk] = true
		_c("chiroq")
		var near: Dictionary = g.nearest_road(q, 14.0, 0)
		if near.is_empty() and not _in_plaza(q) and not _near_landmark(q, 60.0):
			add("ustun_dalada", Vector3(q.x, Terrain.at(q) if Terrain.on else 0.0, q.y), "eng yaqin ko'cha 14 m dan uzoq", 1.0, "lamp")
		var ck := Vector2i(floori(q.x / 30.0), floori(q.y / 30.0))
		cells[ck] = int(cells.get(ck, 0)) + 1
	for ck in cells:
		if int(cells[ck]) > 10:
			var c := Vector2((ck.x + 0.5) * 30.0, (ck.y + 0.5) * 30.0)
			add("ustun_zich", Vector3(c.x, Terrain.at(c) if Terrain.on else 0.0, c.y), "30x30 m katakda %d ta ustun/chiroq" % cells[ck], float(cells[ck]), "lamp")

func _near_landmark(q: Vector2, pad: float) -> bool:
	if city.landmarks == null:
		return false
	for k in city.landmarks.obbs:
		var o: Array = city.landmarks.obbs[k]
		if q.distance_to(Vector2(float(o[0]), float(o[1]))) < maxf(float(o[3]), float(o[4])) * 0.5 + pad:
			return true
	return false

## O't niqobi (assets/city/shx_grass.bin, R = o't zichligi): o't chiqadigan katak qatnov qismida yoki
## trotuar ichida bo'lsa (Firdavs 12-1x: "asfalt/plita ustida o't").
func _grass_checks(area: Rect2) -> void:
	var MASK := "res://assets/city/shx_grass.bin"
	if not FileAccess.file_exists(MASK):
		return
	var raw := FileAccess.get_file_as_bytes(MASK).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var x0 := raw.decode_float(0); var z0 := raw.decode_float(4); var cell := raw.decode_float(8)
	var nx := raw.decode_s32(16); var nz := raw.decode_s32(20)
	var stride := maxi(1, ceili(2.0 / cell))     # ~2 m qadam
	var clears: Array = preload("res://scripts/osm_grass.gd").clears
	for j in range(0, nz, stride):
		var z := z0 + (j + 0.5) * cell
		if z < area.position.y or z > area.end.y:
			continue
		for i in range(0, nx, stride):
			var x := x0 + (i + 0.5) * cell
			if x < area.position.x or x > area.end.x:
				continue
			if raw[24 + (j * nx + i) * 3] < 90:     # R < 0.35: o't kam/yo'q
				continue
			_c("o't")
			var q := Vector2(x, z)
			var cleared := false
			for cp in clears:
				if Geometry2D.is_point_in_polygon(q, cp):
					cleared = true
					break
			if cleared:
				continue
			var on_car: bool = city._tree_on_road(q, false)
			var deep: bool = on_car
			if not on_car and city._tree_on_road(q, true):
				deep = true
				for dv in [Vector2(0.8, 0), Vector2(-0.8, 0), Vector2(0, 0.8), Vector2(0, -0.8)]:
					if not city._tree_on_road(q + dv, true):
						deep = false
						break
			if deep:
				add("ot_qoplamada", Vector3(x, Terrain.at(q) if Terrain.on else 0.0, z), "o't niqobi %d%% %s ustida" % [raw[24 + (j * nx + i) * 3] * 100 / 255, "qatnov qismi" if on_car else "trotuar"], float(raw[24 + (j * nx + i) * 3]) / 255.0, "grass")

func _in_plaza(q: Vector2) -> bool:
	for a in city.doc.get("areas", []):
		if not (a is Dictionary) or not (a["k"] in ["plaza", "park", "parking", "sport"]):
			continue
		var poly: PackedVector2Array = city.P(a["pts"])
		if poly.size() >= 3 and Geometry2D.is_point_in_polygon(q, poly):
			return true
	return false


# ------------------------------------------------------------------ kadrlar

func _shoot_defects(per_cat: int) -> void:
	var by_cat := {}
	var order := range(defects.size())
	order.sort_custom(func(a, b): return float(defects[a]["score"]) * defects[a]["n"] > float(defects[b]["score"]) * defects[b]["n"])
	var cam: Camera3D = main.cam
	var k := 0
	for di in order:
		var d: Dictionary = defects[di]
		if d["cat"] == "qatlam" or int(by_cat.get(d["cat"], 0)) >= per_cat:
			continue
		by_cat[d["cat"]] = int(by_cat.get(d["cat"], 0)) + 1
		var P := Vector3(d["pos"][0], d["pos"][1], d["pos"][2])
		await _load_at(Vector2(P.x, P.z))
		if Terrain.on and P.y == 0.0:
			P.y = Terrain.h(P.x, P.z)
		var road_like: bool = d["cat"] in ["trotuar_uziladi", "trotuar_pogona", "bordyur_chorraha", "median_chorrahada", "chorraha_rang", "ot_qoplamada", "nomsiz_kocha"]
		var big: bool = String(d["cat"]).begins_with("bino") or d["cat"] in ["ustun_zich", "ustun_dalada"]
		var views := [["yaqin", P + Vector3(6, 2.2, 6), P + Vector3(0, 0.5, 0)]]
		if road_like:
			views = [["tepa", P + Vector3(0.1, 26, 7), P], ["piyoda", P + Vector3(9, 1.7, 9), P]]
		elif big:
			views = [["yon", P + Vector3(28, 9, 28), P + Vector3(0, 3, 0)], ["tepa", P + Vector3(0.1, 60, 20), P]]
		for v in views:
			cam.global_position = _clear(v[1], v[2])
			cam.look_at(v[2], Vector3.UP)
			if city.has_method("update_lamps"):
				city.update_lamps(cam.global_position, main.max_lights)
			await _wait_ms(300)
			for f in 3:
				await get_tree().process_frame
			_hide_hero()
			_near_cam(cam.global_position)
			var fn := "d%02d_%s_%s.png" % [k, d["cat"], v[0]]
			await main._shot(OUT + "/" + fn)
			d["shots"].append(fn)
		k += 1
		print("[dh] shot ", k, " ", d["cat"], " ", P)

## Kamera nuqtasidan nishongacha bino bo'lsa, kamerani nishonga yaqinlashtiradi.
func _clear(from: Vector3, to: Vector3) -> Vector3:
	var sp: PhysicsDirectSpaceState3D = city.get_world_3d().direct_space_state
	var h: Dictionary = sp.intersect_ray(PhysicsRayQueryParameters3D.create(to + Vector3(0, 0.3, 0), from))
	if h.is_empty():
		return from
	return (h["position"] as Vector3).lerp(to, 0.08)

func _tour() -> void:
	var cam: Camera3D = main.cam
	var only := _arg("--dhtour", "")
	for pl in PLACES:
		if only != "" and not (String(pl[0]) in only.split(",")):
			continue
		var q := Vector2(float(pl[1]), float(pl[2]))
		var r: Dictionary = g.nearest_road(q, 300.0, 1)
		if r.is_empty():
			continue
		var e: int = r["edge"]
		var d: Vector2 = r["dir"]
		var rt := Vector2(-d.y, d.x)
		var p: Vector2 = r["point"] + rt * (float(g.e_med[e]) * 0.5 + float(g.e_lw[e]) * 0.5)
		await _load_at(p)
		var P := Vector3(p.x, 0, p.y)
		var F := Vector3(d.x, 0, d.y)
		var R := Vector3(rt.x, 0, rt.y)
		var walk := R * (float(g.carriage_width(e)) * 0.5 + 1.5)
		var views := [
			["haydovchi", P - F * 9.0 + Vector3(0, 3.2, 0), P + F * 30.0 + Vector3(0, 1.0, 0)],
			["piyoda", P + walk + Vector3(0, 1.7, 0), P + walk + F * 40.0 + Vector3(0, 1.7, 0)],
			["yon", P + Vector3(0, 2.0, 0), P + R * 40.0 + F * 10.0 + Vector3(0, 6.0, 0)],
			["osmon", P - F * 50.0 + R * 30.0 + Vector3(0, 45.0, 0), P + F * 30.0],
		]
		for v in views:
			var cp: Vector3 = v[1]; var tp: Vector3 = v[2]
			if Terrain.on:
				cp.y += Terrain.h(cp.x, cp.z); tp.y += Terrain.h(tp.x, tp.z)
			cam.global_position = cp
			cam.look_at(tp, Vector3.UP)
			if city.has_method("update_lamps"):
				city.update_lamps(cp, main.max_lights)
			await _wait_ms(300)
			for f in 3:
				await get_tree().process_frame
			_hide_hero()
			_near_cam(cp)
			await main._shot("%s/tur_%s_%s.png" % [OUT, pl[0], v[0]])
		print("[dh] tour ", pl[0])


## O'yinchi modeli kameraga yopishib kadrga tushmasin (bu xarita nuqsoni emas: 12-18 dagi "ko'k lenta" shu edi).
## Faqat visible=false yetmadi (nimadir uni qayta ko'rsatadi): meshlarini 20-qatlamga o'tkazib, kameradan olib tashlaymiz.
func _hide_hero() -> void:
	if main.get("foot") == null:
		return
	main.foot.visible = false
	var st: Array = [main.foot]
	while not st.is_empty():
		var n: Node = st.pop_back()
		st.append_array(n.get_children())
		if n is VisualInstance3D:
			(n as VisualInstance3D).layers = 1 << 19
	main.cam.cull_mask &= ~(1 << 19)


## Kameraga 3 m dan yaqin ko'rinadigan narsalarni logga yozadi: kadr chetidagi "begona" narsani aniqlash uchun.
func _near_cam(cp: Vector3) -> void:
	var st: Array = [get_tree().root]
	while not st.is_empty():
		var n: Node = st.pop_back()
		st.append_array(n.get_children())
		if (n is MultiMeshInstance3D or n is GPUParticles3D or n is CPUParticles3D) and (n as Node3D).is_visible_in_tree():
			var dd: float = (n as Node3D).global_position.distance_to(cp)
			if dd < 40.0:
				print("[dh] near_cam_fx ", n.get_path(), " d=%.1f" % dd, " script=", n.get_script().resource_path if n.get_script() else (n.get_parent().get_script().resource_path if n.get_parent() and n.get_parent().get_script() else ""))
			continue
		if n is GeometryInstance3D and (n as GeometryInstance3D).is_visible_in_tree():
			var gi := n as GeometryInstance3D
			var bb: AABB = gi.global_transform * gi.get_aabb()
			if bb.size.length() < 200.0 and bb.grow(3.0).has_point(cp):
				print("[dh] near_cam ", gi.get_path(), " ", bb)


func _save() -> void:
	var inv: Array = []
	for k in inventory:
		inv.append([k, inventory[k][0], inventory[k][1]])
	inv.sort_custom(func(a, b): return a[1] > b[1])
	var f := FileAccess.open(OUT + "/defects.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": main.updater.VERSION if main.updater else "",
		"layers": city.layers, "map_layers": main.MAP_LAYERS, "coverage": cov, "defects": defects, "inventory": inv.slice(0, 150)}, " "))
	f.close()
