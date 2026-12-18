extends RefCounted
## Kanal ustidagi ko'priklar: OSM yo'li (graf qirrasi) kanal chizig'ini kesib o'tgan har joyda plitaning suvga
## qaragan yon yuzi va osti, ikki yonida panjara va to'qnashuv. Ilgari yo'l suv ustida yupqa varaq bo'lib turardi.
## Ko'rinishi real Toshkent rasmlariga qarab (faqat ko'rish uchun, hech narsa nusxalanmagan):
##   Anhor bo'yi va katta ko'chalar: beton asos ustida yashil yoki qora quyma temir panjara, palmetta naqshli;
##   eski shahar ariq-kanallari: bo'yalgan quvur panjara (yashil, ko'k, oq, sariq, zanglagan) yoki past beton parapet.
## Hamma narsa kodda chiziladi (naqsh teksturasi ham), internetdan hech narsa olinmagan.

const RoadGraph = preload("res://scripts/road_graph.gd")
const CityT = preload("res://scripts/osm_city.gd")

## Maxsus ko'priklar (o'yin koordinatasi): Urda ko'prigi, Navoiy ko'chasi Anhor ustida (1913 yilgi g'isht ravoq,
## bugun pushti tosh bilan qoplangan, uchlarida to'q qizil granit ustunlar; rasm: mytashkent.uz "Mosty Anhora").
const URDA := Vector2(1040, 976)
const STONE := Color(0.62, 0.48, 0.43)
const GRANITE := Color(0.27, 0.11, 0.09)
## Navro'z bog'idagi vantli piyoda ko'prigi (2019, O'zbekistondagi birinchi): Anhor ustida, oq A-pilon (tepasida ingichka
## shpil, o'rtasida to'sin), yelpig'ich arqonlar, oq plita yumaloq ustunlarda, ikki uchi qirg'oq bo'ylab tushadigan
## burilgan rampalar ("cheksizlik" shakli). Joyi: 41.32484 N, 69.26973 E (pilon g'arbiy qirg'oqda). Rasmlar: alamy
## "Anhor park bridge", cntnm.ru loyiha sahifasi (faqat ko'rish uchun).
const VANT_K := Vector2(826.8, 1523.6)       # kanal o'qidagi nuqta
const VANT_A := Vector2(0.239, -0.971)       # kanal yo'nalishi shu yerda
const WHITE := Color(0.9, 0.9, 0.87)
const PAVE := Color(0.56, 0.55, 0.52)
const STEEL := Color(0.66, 0.68, 0.69)

var stats := {}
var city
var _stone_mat: StandardMaterial3D
var _stone            # Urda toshi (vertex rangli bloklar)
var _plate            # ikki qatnov orasidagi plita ustki yuzi (asfalt)
var _orn_mat: StandardMaterial3D
var _metal_mat: StandardMaterial3D


func build(c) -> void:
	city = c
	if not city.shx_only or city.graph == null:
		return
	var t0 := Time.get_ticks_msec()
	city._canal_corridors()
	city._canal_mats()
	var found := _crossings()
	var deck := CityT._Mesh.new()       # yon yuz va ost: kanal bordyuri bilan bir xil eskirgan beton
	var metal := CityT._Mesh.new()
	var orn := CityT._Mesh.new()
	_stone = CityT._Mesh.new()
	_plate = CityT._Mesh.new()
	var body := StaticBody3D.new()
	body.name = "Bridges"
	city.add_child(body)
	var placed: Array = []    # [markaz, u, yarim uzunlik, yarim en]: ustma-ust tushgan kichik qirralar tashlanadi
	var kinds := {}
	for f in found:
		var P: Vector2 = f["p"]
		var skip := false
		for q in placed:
			var d: Vector2 = P - q[0]
			if absf(d.dot(q[1])) < q[2] and absf(d.dot(Vector2(-q[1].y, q[1].x))) < q[3] + 1.0:
				skip = true
				break
		if skip:
			continue
		var kind := _make(f, deck, metal, orn, body)
		kinds[kind] = kinds.get(kind, 0) + 1
		placed.append([P, f["u"], f["span"], f["hr"]])
	_add(deck.commit(), city.canal_cope_mat, "BridgeDeck")
	_add(metal.commit(), _metal(), "BridgeRails")
	_add(orn.commit(), _orn(), "BridgeOrnament")
	if _stone_mat == null:
		_stone_mat = StandardMaterial3D.new()
		_stone_mat.vertex_color_use_as_albedo = true
		_stone_mat.roughness = 0.82
		_stone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add(_stone.commit(), _stone_mat, "BridgeStone")
	_add(_plate.commit(), city.area_mats.get("parking", city.canal_cope_mat), "BridgePlate")
	_vant()
	stats = {"bridges": placed.size(), "kinds": kinds, "ms": Time.get_ticks_msec() - t0}
	print("ko'priklar: ", stats)


func _add(am: ArrayMesh, mt: Material, nm: String) -> void:
	if am == null:
		return
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = am
	mi.material_override = mt
	# visibility_range yo'q: bitta mesh butun xaritada, masofa AABB markazidan o'lchanardi (hech ko'rinmasdi)
	city.add_child(mi)


## Kanal kesmalari: har kanal bo'lagini yaqin yo'l qirralari bilan kesishtiradi. Yo'l kanalga juda qiya
## (sin < 0.3) bo'lsa bu qirg'oq bo'ylab yo'l, ko'prik emas.
func _crossings() -> Array:
	var g = city.graph
	var out: Array = []
	var seen := {}
	for l in city.doc["lines"]:
		if not l.has("_canal"):
			continue
		var line: PackedVector2Array = city.P(l["pts"])
		var w := float(l["w"])
		for i in line.size() - 1:
			var a := line[i]
			var b := line[i + 1]
			if a.distance_to(b) < 0.1:
				continue
			var cdir := (b - a).normalized()
			for e in g.edges_near((a + b) * 0.5, a.distance_to(b) * 0.5 + 4.0):
				var pts: PackedVector2Array = g.e_pts[e]
				for k in pts.size() - 1:
					var x = Geometry2D.segment_intersects_segment(a, b, pts[k], pts[k + 1])
					if x == null:
						continue
					var u: Vector2 = (pts[k + 1] - pts[k]).normalized()
					var sn := cdir.cross(u)
					if absf(sn) < 0.3:
						continue
					var key := Vector3i(e, roundi(x.x / 6.0), roundi(x.y / 6.0))
					if seen.has(key):
						continue
					seen[key] = true
					var cw: float = g.carriage_width(e)
					var sw: float = g.e_sw[e]
					var hr := cw * 0.5 + (sw if sw > 0.3 else 0.25)
					var hc := w * 0.5 + 0.45
					out.append({"e": e, "p": x, "u": u, "c": cdir, "w": w, "hr": hr, "hc": hc, "sw": sw,
						"rank": int(g.e_rank[e]), "canal": String(l.get("name", "")),
						"span": hc / absf(sn) + hr * absf(cdir.dot(u)) / absf(sn) + 1.0})
	# ikki yo'nalishli ko'cha (ikki bir tomonlama qirra) bitta keng ko'prik: o'rtada panjara yo'q
	var gone := {}
	for i in out.size():
		if gone.has(i):
			continue
		var fi: Dictionary = out[i]
		for j in range(i + 1, out.size()):
			var fj: Dictionary = out[j]
			if gone.has(j) or fj["canal"] != fi["canal"] or absf(fi["u"].dot(fj["u"])) < 0.85:
				continue
			var ui: Vector2 = fi["u"]
			var vi := Vector2(-ui.y, ui.x)
			var dd: Vector2 = fj["p"] - fi["p"]
			var sj := dd.dot(vi)
			if absf(dd.dot(ui)) > 8.0 or absf(sj) > fi["hr"] + fj["hr"] + 4.0:
				continue
			var lo := minf(-fi["hr"], sj - fj["hr"])
			var hi := maxf(fi["hr"], sj + fj["hr"])
			fi["p"] = fi["p"] + vi * (lo + hi) * 0.5 + ui * dd.dot(ui) * 0.5
			fi["hr"] = (hi - lo) * 0.5
			fi["sw"] = maxf(fi["sw"], fj["sw"])
			fi["rank"] = maxi(fi["rank"], fj["rank"])
			fi["merged"] = true
			gone[j] = true
	var res: Array = []
	for i in out.size():
		if not gone.has(i):
			res.append(out[i])
	res.sort_custom(func(p, q): return p["hr"] > q["hr"])
	return res


## Bitta ko'prik. Qaytaradi: panjara turi.
func _make(f: Dictionary, deck, metal, orn, body: StaticBody3D) -> String:
	var P: Vector2 = f["p"]
	var u: Vector2 = f["u"]
	var c: Vector2 = f["c"]
	var v := Vector2(-u.y, u.x)
	var hr: float = f["hr"]
	var hc: float = f["hc"]
	var w: float = f["w"]
	var top := CityT.Y_WALK if f["sw"] > 0.3 else CityT.Y_ROAD + 0.06
	var bot := maxf(city._canal_water_y(w) + 0.25, -0.6)
	var h := _hash(P)
	var kind := "quvur"
	if f["canal"].findn("anhor") >= 0 or f["rank"] >= 3:
		kind = "quyma"
	elif f["rank"] == 0 and h < 0.4:
		kind = "parapet"
	var col := _colour(kind, f["canal"], h)
	var urda: bool = P.distance_to(URDA) < 30.0
	if urda:
		col = Color(0.3, 0.36, 0.4)       # Urda: kulrang-ko'k quyma panjara
		bot = maxf(bot, top - 0.48)       # plita osti ravoq cho'qqisidan yuqorida (bo'shliqdan ko'rinmasin)
	var cu := c.cross(u)
	var cv := c.cross(v)
	var ends: Array = []
	for sd in [-1.0, 1.0]:
		var off: float = sd * (hr + 0.14)
		# panjara chizig'i ikkala bordyur chizig'ini qayerda kesadi (kanal mahalliy to'g'ri deb olinadi)
		var ta := (-hc - off * cv) / cu
		var tb := (hc - off * cv) / cu
		var t0 := minf(ta, tb)
		var t1 := maxf(ta, tb)
		var A := P + v * off + u * t0
		var B := P + v * off + u * t1
		ends.append([A, B])
		# plitaning yon yuzi (suvga qaragan) va ustidagi beton asos
		var out_n: Vector2 = v * sd
		var Ae := A - u * 1.1
		var Be := B + u * 1.1
		var curb_h := 0.6 if kind == "parapet" else (0.28 if kind == "quyma" else 0.12)
		if urda:
			_urda_face(P + v * off, u, t0, t1, city._canal_water_y(w), top, out_n)
			_stone_box(Ae, Be, 0.42, top, top + 0.34, STONE, 0.6)
			curb_h = 0.34
			for pp: Vector2 in [Ae - u * 0.2, Be + u * 0.2]:
				_stone_box(pp - u * 0.5, pp + u * 0.5, 1.0, top, top + 1.35, GRANITE, 0.5)     # uchidagi granit ustun
				_stone_box(pp - u * 0.58, pp + u * 0.58, 1.16, top + 1.35, top + 1.5, GRANITE * 1.25, 0.0)
		else:
			_quad_v(deck, A, B, bot, top, out_n)
			_box(deck, Ae, Be, 0.3 if kind != "quvur" else 0.2, top, top + curb_h)
		var rail_y0 := top + curb_h
		match kind:
			"quyma":
				# yo'g'on ustunlar uchlarda, orasida naqshli panellar
				var L := Ae.distance_to(Be)
				var n := maxi(1, roundi(L / 1.4))
				for k in n:
					var p0 := Ae.lerp(Be, float(k) / n)
					var p1 := Ae.lerp(Be, float(k + 1) / n)
					_panel(orn, p0, p1, rail_y0, rail_y0 + 0.82, col)
				for k in n + 1:
					var pp := Ae.lerp(Be, float(k) / n)
					_post(metal, pp, u, 0.07, rail_y0, rail_y0 + 0.86, col)
				_box_c(metal, Ae, Be, 0.09, rail_y0 + 0.82, rail_y0 + 0.88, col)
				if not urda:
					for pp in [Ae, Be]:
						_box(deck, pp - u * 0.25, pp + u * 0.25, 0.5, top, top + 1.25)   # uchidagi beton ustun
			"quvur":
				var L := Ae.distance_to(Be)
				var n := maxi(1, roundi(L / 1.6))
				for k in n + 1:
					_post(metal, Ae.lerp(Be, float(k) / n), u, 0.035, rail_y0, rail_y0 + 0.95, col)
				for y in [0.45, 0.93]:
					_box_c(metal, Ae, Be, 0.05, rail_y0 + y - 0.025, rail_y0 + y + 0.025, col)
			"parapet":
				pass
		# to'qnashuv: panjara bo'ylab yupqa quti (piyoda/mashina kanalga tushmaydi)
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		var mid := (Ae + Be) * 0.5
		bx.size = Vector3(Ae.distance_to(Be), 1.2, 0.3)
		cs.shape = bx
		var yb: float = (city.height_at(mid) if Terrain.on else 0.0) + top + 0.6
		cs.transform = Transform3D(Basis(Vector3.UP, -atan2(u.y, u.x)), Vector3(mid.x, yb, mid.y))
		body.add_child(cs)
	# plita osti (pastga qaragan) ikki yon orasida
	var a0: Vector2 = ends[0][0]; var b0: Vector2 = ends[0][1]
	var a1: Vector2 = ends[1][0]; var b1: Vector2 = ends[1][1]
	if f.get("merged", false):
		# ikki qatnov orasidagi o'rta qism ham plita (aks holda o'rtadan suv ko'rinadi); yo'l lentasi ustida yotadi
		for q in [[a0, b0, b1], [a0, b1, a1]]:
			if (q[1] - q[0]).cross(q[2] - q[0]) < 0.0:
				q = [q[0], q[2], q[1]]
			for p: Vector2 in q:
				_plate._push(Vector3(p.x, CityT.Y_ROAD - 0.03, p.y), Vector3.UP, Vector2(p.x, p.y))
	for q in [[a0, b1, b0], [a0, a1, b1]]:
		if (q[1] - q[0]).cross(q[2] - q[0]) > 0.0:     # pastga qaragan: tepadagi qoidaning teskarisi
			q = [q[0], q[2], q[1]]
		for p: Vector2 in q:
			deck._push(Vector3(p.x, bot, p.y), Vector3.DOWN, Vector2(p.x, p.y))
	return "urda" if urda else kind


## Urda yon yuzi: past segmentli ravoq. O'yindagi suv yo'ldan atigi 0.8 m pastda (haqiqiy Urdada ~2 m),
## shuning uchun ravoq tovonlari suv ostida qoladi: suvdan faqat ravoq halqasi (pushti-qizil tosh) va
## uning ostidagi qorong'i bo'shliq chiqib turadi, xuddi suvi baland kanallardagi eski ko'priklar kabi.
func _urda_face(P0: Vector2, u: Vector2, ta: float, tb: float, yw: float, top: float, nr: Vector2) -> void:
	var n := maxi(2, ceili((tb - ta) / 0.8))
	var y_spring := yw - 0.25                 # ravoq tovoni suv ostida
	var y_crown := top - 0.5                 # ichki chiziq cho'qqisi (ustida halqa + terish)
	var ring := 0.2
	var mid := (ta + tb) * 0.5
	var hs := (tb - ta) * 0.5 + 0.4
	for i in n:
		var t0 := ta + (tb - ta) * i / n
		var t1 := ta + (tb - ta) * (i + 1) / n
		var pa := P0 + u * t0
		var pb := P0 + u * t1
		var ia := _arch_y(t0, mid, hs, y_spring, y_crown)
		var ib := _arch_y(t1, mid, hs, y_spring, y_crown)
		var ra := ia + ring
		var rb := ib + ring
		# bo'shliq: ichkariga 1.2 m chuqurlikdagi qorong'i devor + halqa osti (soffit)
		if ia > yw or ib > yw:
			var back := -nr * 1.2
			_stone_quad(pa + back, pb + back, yw - 0.3, yw - 0.3, ia, ib, nr, STONE * 0.18)
			_stone_soffit(pa, pb, back, ia, ib)
		_stone_quad(pa, pb, ia, ib, ra, rb, nr, (STONE * 0.92).lerp(GRANITE, 0.12) * (0.92 + 0.16 * _hash(pa * 1.7)))
		_stone_cells(pa, pb, ra, rb, top - 0.24, nr, i)
		_stone_quad(pa, pb, top - 0.24, top - 0.24, top, top, nr, GRANITE * (0.95 + 0.15 * _hash(pa)))


## Segmentli ravoq ichki chizig'i balandligi (t - ko'prik bo'ylab koordinata).
func _arch_y(t: float, mid: float, hs: float, y0: float, y1: float) -> float:
	var x := clampf((t - mid) / hs, -1.0, 1.0)
	return y0 + (y1 - y0) * sqrt(1.0 - x * x)


## Ravoq ostki yuzasi: old yuzdan bo'shliq devorigacha, pastga qaragan.
func _stone_soffit(pa: Vector2, pb: Vector2, back: Vector2, ya: float, yb: float) -> void:
	var A := Vector3(pa.x, ya, pa.y); var B := Vector3(pb.x, yb, pb.y)
	var A2 := Vector3(pa.x + back.x, ya, pa.y + back.y); var B2 := Vector3(pb.x + back.x, yb, pb.y + back.y)
	var tri := [A, B, B2, A, B2, A2]
	if (B - A).cross(B2 - A).y > 0.0:
		tri = [A, B2, B, A, A2, B2]
	for q in tri:
		_stone._push(q, Vector3.DOWN, Vector2.ZERO, STONE * 0.3)


func _stone_cells(pa: Vector2, pb: Vector2, y0a: float, y0b: float, top: float, nr: Vector2, ci: int) -> void:
	var y := floorf(minf(y0a, y0b) / 0.4) * 0.4 + 0.4
	var lo_a := y0a
	var lo_b := y0b
	var row := 0
	while true:
		var ya := minf(maxf(y, lo_a), top)
		var yb := minf(maxf(y, lo_b), top)
		if ya > lo_a + 0.005 or yb > lo_b + 0.005:
			var hh := _hash(Vector2(float(ci + (row % 2) * 0.5), y * 7.0))
			_stone_quad(pa, pb, lo_a, lo_b, ya, yb, nr, STONE * (0.86 + 0.24 * hh))
		lo_a = maxf(lo_a, ya)
		lo_b = maxf(lo_b, yb)
		if y >= top:
			break
		y += 0.4
		row += 1


func _stone_quad(pa: Vector2, pb: Vector2, ya0: float, yb0: float, ya1: float, yb1: float, nr: Vector2, col: Color) -> void:
	var N := Vector3(nr.x, 0, nr.y)
	var A0 := Vector3(pa.x, ya0, pa.y); var B0 := Vector3(pb.x, yb0, pb.y)
	var A1 := Vector3(pa.x, ya1, pa.y); var B1 := Vector3(pb.x, yb1, pb.y)
	var tri := [A0, B0, B1, A0, B1, A1]
	if Vector3(pb.x - pa.x, 0, pb.y - pa.y).cross(Vector3.UP).dot(N) > 0.0:
		tri = [A0, B1, B0, A0, A1, B1]
	for q in tri:
		_stone._push(q, N, Vector2.ZERO, col)


## Tosh quti (bloklar bilan, bw > 0 bo'lsa bw m li bo'laklarga bo'linadi).
func _stone_box(a: Vector2, b: Vector2, wd: float, y0: float, y1: float, col: Color, bw: float) -> void:
	var L := a.distance_to(b)
	var n := maxi(1, roundi(L / bw)) if bw > 0.0 else 1
	for i in n:
		var pa := a.lerp(b, float(i) / n)
		var pb := a.lerp(b, float(i + 1) / n)
		_box_c(_stone, pa, pb, wd, y0, y1, col * (0.9 + 0.18 * _hash(pa)))


## Vertikal to'rtburchak a->b, normal nr tomonga.
func _quad_v(m, a: Vector2, b: Vector2, y0: float, y1: float, nr: Vector2) -> void:
	var N := Vector3(nr.x, 0, nr.y)
	var A0 := Vector3(a.x, y0, a.y); var B0 := Vector3(b.x, y0, b.y)
	var A1 := Vector3(a.x, y1, a.y); var B1 := Vector3(b.x, y1, b.y)
	var d := Vector3(b.x - a.x, 0, b.y - a.y)
	var tri := [A0, B0, B1, A0, B1, A1]
	if d.cross(Vector3.UP).dot(N) > 0.0:     # yuz normal tomonga qarasin (cull uchun)
		tri = [A0, B1, B0, A0, A1, B1]
	for p in tri:
		m._push(p, N, Vector2(p.x + p.z, p.y))


## a->b bo'ylab to'g'ri burchakli quti (eni wd), beton.
func _box(m, a: Vector2, b: Vector2, wd: float, y0: float, y1: float) -> void:
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x) * wd * 0.5
	var poly := [a - n, b - n, b + n, a + n]
	for i in 4:
		var p: Vector2 = poly[i]
		var q: Vector2 = poly[(i + 1) % 4]
		var e := (q - p).normalized()
		_quad_v(m, p, q, y0, y1, Vector2(e.y, -e.x))
	for t in [[0, 1, 2], [0, 2, 3]]:
		var tri := [poly[t[0]], poly[t[1]], poly[t[2]]]
		if (tri[1] - tri[0]).cross(tri[2] - tri[0]) < 0.0:     # osm_city._Mesh.tris bilan bir xil qoida
			tri = [tri[0], tri[2], tri[1]]
		for p: Vector2 in tri:
			m._push(Vector3(p.x, y1, p.y), Vector3.UP, Vector2(p.x, p.y))


## Rangli metall quti (vertex rangi).
func _box_c(m, a: Vector2, b: Vector2, wd: float, y0: float, y1: float, col: Color) -> void:
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x) * wd * 0.5
	var poly := [a - n, b - n, b + n, a + n]
	for i in 4:
		var p: Vector2 = poly[i]
		var q: Vector2 = poly[(i + 1) % 4]
		var e := (q - p).normalized()
		var N := Vector3(e.y, 0, -e.x)
		var tri := [Vector3(p.x, y0, p.y), Vector3(q.x, y0, q.y), Vector3(q.x, y1, q.y), Vector3(p.x, y0, p.y), Vector3(q.x, y1, q.y), Vector3(p.x, y1, p.y)]
		if Vector3(q.x - p.x, 0, q.y - p.y).cross(Vector3.UP).dot(N) > 0.0:
			tri = [tri[0], tri[2], tri[1], tri[3], tri[5], tri[4]]
		for v3 in tri:
			m._push(v3, N, Vector2.ZERO, col)
	for t in [[0, 1, 2], [0, 2, 3]]:
		var tri := [poly[t[0]], poly[t[1]], poly[t[2]]]
		if (tri[1] - tri[0]).cross(tri[2] - tri[0]) < 0.0:     # osm_city._Mesh.tris bilan bir xil qoida
			tri = [tri[0], tri[2], tri[1]]
		for p: Vector2 in tri:
			m._push(Vector3(p.x, y1, p.y), Vector3.UP, Vector2.ZERO, col)


func _post(m, p: Vector2, u: Vector2, r: float, y0: float, y1: float, col: Color) -> void:
	_box_c(m, p - u * r, p + u * r, r * 2.0, y0, y1, col)


## Naqshli panel: ikki tomonlama (cull o'chiq), UV.x 0..1 bir panel, UV.y 0 tepa .. 1 past.
func _panel(m, a: Vector2, b: Vector2, y0: float, y1: float, col: Color) -> void:
	var d := (b - a).normalized()
	var N := Vector3(-d.y, 0, d.x)
	var A0 := Vector3(a.x, y0, a.y); var B0 := Vector3(b.x, y0, b.y)
	var A1 := Vector3(a.x, y1, a.y); var B1 := Vector3(b.x, y1, b.y)
	for q in [[A0, Vector2(0, 1)], [B0, Vector2(1, 1)], [B1, Vector2(1, 0)], [A0, Vector2(0, 1)], [B1, Vector2(1, 0)], [A1, Vector2(0, 0)]]:
		m._push(q[0], N, q[1], col)


func _hash(p: Vector2) -> float:
	return fposmod(sin(p.x * 12.9898 + p.y * 78.233) * 43758.5453, 1.0)


func _colour(kind: String, canal: String, h: float) -> Color:
	if kind == "quyma":
		if canal.findn("anhor") >= 0:
			return Color(0.11, 0.33, 0.19)          # Anhor bo'yi panjarasi: to'q yashil
		return [Color(0.12, 0.13, 0.13), Color(0.11, 0.3, 0.18), Color(0.2, 0.27, 0.33)][int(h * 3.0) % 3]
	var pal := [Color(0.16, 0.42, 0.24), Color(0.17, 0.33, 0.55), Color(0.78, 0.78, 0.74),
		Color(0.72, 0.58, 0.18), Color(0.38, 0.22, 0.13), Color(0.28, 0.3, 0.3)]
	return pal[int(h * 977.0) % pal.size()]


func _metal() -> StandardMaterial3D:
	if _metal_mat == null:
		_metal_mat = StandardMaterial3D.new()
		_metal_mat.vertex_color_use_as_albedo = true
		_metal_mat.roughness = 0.55
		_metal_mat.metallic = 0.2
		_metal_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _metal_mat


## Quyma panjara naqshi (128x96, alfa): ust/past to'sin, tik chiviqlar, o'rtada palmetta (tuxumsimon halqa,
## ichida romb va o'q chiziq). Kodda chiziladi.
func _orn() -> StandardMaterial3D:
	if _orn_mat != null:
		return _orn_mat
	var W := 128
	var H := 96
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var on := Color(1, 1, 1, 1)
	for x in W:
		for y in H:
			var hit := false
			if y < 7 or (y >= H - 9 and y < H - 3) or (y >= 14 and y < 17):
				hit = true                                           # to'sinlar
			elif x < 4 or x >= W - 4:
				hit = true                                           # panel cheti
			elif y >= 17 and (x % 16) < 3 and absf(x - W * 0.5) > 30.0:
				hit = true                                           # chiviqlar (palmetta atrofida yo'q)
			else:
				var dx := (x - W * 0.5) / 26.0
				var dy := (y - H * 0.55) / 34.0
				var r := sqrt(dx * dx + dy * dy)
				if r > 0.86 and r < 1.0:
					hit = true                                       # tuxumsimon halqa
				elif absf(dx) + absf(dy) < 0.55 and absf(dx) + absf(dy) > 0.38:
					hit = true                                       # ichki romb
				elif absf(dx) < 0.07 and absf(dy) < 0.9:
					hit = true                                       # o'q chiziq
				elif y < 14 and y >= 7 and (x % 8) < 3:
					hit = true                                       # tepada mayda tishchalar
			if hit:
				img.set_pixel(x, y, on)
	img.generate_mipmaps()
	_orn_mat = StandardMaterial3D.new()
	_orn_mat.albedo_texture = ImageTexture.create_from_image(img)
	_orn_mat.vertex_color_use_as_albedo = true
	_orn_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_orn_mat.alpha_scissor_threshold = 0.5
	_orn_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_orn_mat.roughness = 0.55
	_orn_mat.metallic = 0.2
	return _orn_mat


# ------------------------------------------------------------------ vantli piyoda ko'prigi

func _vant() -> void:
	var a := VANT_A.normalized()
	var n := Vector2(a.y, -a.x)
	if n.x < 0.0:
		n = -n                                       # +x (g'arb, SHX tomoni)
	var s := (n * cos(deg_to_rad(25.0)) + a * sin(deg_to_rad(25.0))).normalized()
	var K := VANT_K
	var HD := 5.6                                    # plita balandligi (yer sathidan)
	var conc := CityT._Mesh.new()
	var steel := CityT._Mesh.new()
	var base := Terrain.h(K.x, K.y) if Terrain.on else 0.0
	conc.fixed_h = base
	steel.fixed_h = base
	# yo'l chizig'i: sharqiy rampa -> burilish -> asosiy oraliq -> burilish -> g'arbiy rampa
	var west := _vant_branch(K + s * 18.0, s, -a, HD)
	var east := _vant_branch(K - s * 18.0, -s, a, HD)
	var line: Array = []
	for i in range(east.size() - 1, -1, -1):
		line.append(east[i])
	var st := 12
	for i in range(1, st):
		var t := float(i) / st
		line.append([K - s * 18.0 + s * 36.0 * t, HD + 0.35 * sin(PI * t)])
	line.append_array(west)
	# plita, panjara, ustunlar: har nuqtada o'rtacha yo'nalish bo'yicha chetlar (burilishda tishlar bo'lmasin)
	var W: Array = []
	for i in line.size():
		var pa: Vector2 = line[maxi(i - 1, 0)][0]
		var pb: Vector2 = line[mini(i + 1, line.size() - 1)][0]
		var d := (pb - pa).normalized()
		W.append(Vector2(-d.y, d.x))
	var piers := 0.0
	for i in line.size() - 1:
		var p0: Vector2 = line[i][0]
		var p1: Vector2 = line[i + 1][0]
		var y0: float = line[i][1]
		var y1: float = line[i + 1][1]
		var w0: Vector2 = W[i]
		var w1: Vector2 = W[i + 1]
		_slab(conc, p0, p1, w0, w1, y0, y1, 2.1, 0.45)
		for sd in [-1.0, 1.0]:
			var q0: Vector2 = p0 + w0 * sd * 1.98
			var q1: Vector2 = p1 + w1 * sd * 1.98
			for h in [0.32, 0.58, 0.84]:
				_beam(steel, Vector3(q0.x, y0 + h, q0.y), Vector3(q1.x, y1 + h, q1.y), 0.025, STEEL)
			_beam(steel, Vector3(q0.x, y0 + 1.1, q0.y), Vector3(q1.x, y1 + 1.1, q1.y), 0.05, WHITE)
			_beam(steel, Vector3(q0.x, y0, q0.y), Vector3(q0.x, y0 + 1.1, q0.y), 0.035, STEEL)
		piers += p0.distance_to(p1)
		if piers > 9.0 and y0 > 1.4 and absf((p0 - K).dot(n)) > 10.0:
			piers = 0.0
			_column(conc, p0, 0.38, -0.6, y0 - 0.45)
	# A-pilon g'arbiy qirg'oqda, plita oyoqlari orasidan o'tadi
	var P := K + s * 11.0
	var w := Vector2(-s.y, s.x)
	var top := Vector3(P.x, 29.0, P.y)
	var feet := [Vector3(P.x + w.x * 5.2, -0.4, P.y + w.y * 5.2), Vector3(P.x - w.x * 5.2, -0.4, P.y - w.y * 5.2)]
	for f: Vector3 in feet:
		_beam(conc, f, top, 0.55, WHITE, s)
		_box_c(conc, Vector2(f.x, f.z) - s * 1.2, Vector2(f.x, f.z) + s * 1.2, 2.2, -0.4, 0.35, Color(0.7, 0.7, 0.68))
	var cb := 18.5 / 29.4
	_beam(conc, feet[0].lerp(top, cb), feet[1].lerp(top, cb), 0.45, WHITE, s)
	_beam(conc, top - Vector3(0, 1.2, 0), top + Vector3(0, 1.4, 0), 0.7, WHITE, s)
	_beam(steel, top, top + Vector3(0, 7.5, 0), 0.09, WHITE)
	# yelpig'ich arqonlar: pilon tepasidan plitaning ikki chetiga
	var cables := 0
	var acc := 0.0
	for i in line.size() - 1:
		var p0: Vector2 = line[i][0]
		var p1: Vector2 = line[i + 1][0]
		acc += p0.distance_to(p1)
		var r := p0.distance_to(P)
		if acc < 2.6 or r < 4.5 or r > 33.0:
			continue
		acc = 0.0
		var d := (p1 - p0).normalized()
		var dw := Vector2(-d.y, d.x)
		var k := clampf(r / 33.0, 0.0, 1.0)
		for j in 2:
			var e: Vector2 = p0 + dw * (1.9 if dw.dot(w) * (1.0 if j == 0 else -1.0) > 0.0 else -1.9)
			var hy := lerpf(26.0, 21.0, 1.0 - k) / 29.4
			var at: Vector3 = Vector3(feet[j].x, feet[j].y, feet[j].z).lerp(top, hy)
			_beam(steel, at, Vector3(e.x, float(line[i][1]) + 0.1, e.y), 0.03, STEEL.lightened(0.15))
			cables += 1
	_add(conc.commit(), _stone_m(), "VantConcrete")
	_add(steel.commit(), _metal(), "VantSteel")
	stats["vant"] = {"cables": cables, "len": line.size()}


## Plita uchidan: radius 9 m burilish (start yo'nalishidan maqsad yo'nalishgacha), keyin 52 m qiya rampa yerga.
func _vant_branch(p: Vector2, h0: Vector2, h1: Vector2, HD: float) -> Array:
	var out: Array = [[p, HD]]
	var R := 9.0
	var sg := signf(h0.cross(h1))
	var ang := 0.0
	var tot := absf(h0.angle_to(h1))
	var hd := h0
	while ang < tot:
		var da := minf(1.5 / R, tot - ang)
		hd = hd.rotated(da * sg)
		p += hd * R * da
		ang += da
		out.append([p, HD])
	for i in range(1, 14):
		var t := float(i) / 13.0
		out.append([p + h1 * 52.0 * t, lerpf(HD, 0.12, t)])
	return out


## Qiya plita p0->p1 (yarim eni hw, qalinligi th): ust yuzi tosh-plitka rangida, yon va osti oq beton.
func _slab(m, p0: Vector2, p1: Vector2, w0: Vector2, w1: Vector2, y0: float, y1: float, hw: float, th: float) -> void:
	var w := (w0 + w1).normalized()
	var A := [p0 + w0 * hw, p1 + w1 * hw, p1 - w1 * hw, p0 - w0 * hw]
	var top := [Vector3(A[0].x, y0, A[0].y), Vector3(A[1].x, y1, A[1].y), Vector3(A[2].x, y1, A[2].y), Vector3(A[3].x, y0, A[3].y)]
	var bot := []
	for v: Vector3 in top:
		bot.append(v - Vector3(0, th, 0))
	_q3(m, top[0], top[1], top[2], top[3], Vector3.UP, PAVE)
	_q3(m, bot[0], bot[3], bot[2], bot[1], Vector3.DOWN, WHITE * 0.8)
	_q3(m, bot[0], bot[1], top[1], top[0], Vector3(w.x, 0, w.y).normalized(), WHITE)
	_q3(m, bot[3], top[3], top[2], bot[2], -Vector3(w.x, 0, w.y).normalized(), WHITE)


func _q3(m, a: Vector3, b: Vector3, c: Vector3, d: Vector3, nr: Vector3, col: Color) -> void:
	for v in [a, b, c, a, c, d]:
		m._push(v, nr, Vector2(v.x + v.z, v.y), col)


## A dan B gacha to'rt qirrali to'sin (yarim qalinlik r); side berilsa kesim shu yo'nalishda 2x keng (yassi pilon).
func _beam(m, A: Vector3, B: Vector3, r: float, col: Color, side := Vector2.ZERO) -> void:
	var ax := (B - A).normalized()
	var u := Vector3(side.x, 0, side.y).normalized() if side != Vector2.ZERO else ax.cross(Vector3.UP if absf(ax.y) < 0.95 else Vector3.RIGHT).normalized()
	u = (u - ax * u.dot(ax)).normalized()
	var v := ax.cross(u).normalized()
	var ru := r * (2.0 if side != Vector2.ZERO else 1.0)
	var c := [u * ru + v * r, -u * ru + v * r, -u * ru - v * r, u * ru - v * r]
	for i in 4:
		var c0: Vector3 = c[i]
		var c1: Vector3 = c[(i + 1) % 4]
		var nr := (c0 + c1).normalized()
		_q3(m, A + c0, B + c0, B + c1, A + c1, nr, col)


## Oq yumaloq ustun (12 qirra).
func _column(m, p: Vector2, r: float, y0: float, y1: float) -> void:
	for i in 12:
		var a0 := TAU * i / 12.0
		var a1 := TAU * (i + 1) / 12.0
		var e0 := Vector3(cos(a0), 0, sin(a0))
		var e1 := Vector3(cos(a1), 0, sin(a1))
		var b := Vector3(p.x, 0, p.y)
		_q3(m, b + e0 * r + Vector3(0, y0, 0), b + e1 * r + Vector3(0, y0, 0), b + e1 * r + Vector3(0, y1, 0), b + e0 * r + Vector3(0, y1, 0), (e0 + e1).normalized(), WHITE)


func _stone_m() -> StandardMaterial3D:
	if _stone_mat == null:
		_stone_mat = StandardMaterial3D.new()
		_stone_mat.vertex_color_use_as_albedo = true
		_stone_mat.roughness = 0.82
		_stone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _stone_mat
