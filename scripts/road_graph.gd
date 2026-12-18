extends RefCounted
## Haqiqiy Toshkent yo'l grafi (OpenStreetMap, © OpenStreetMap contributors, ODbL).
## Transport, piyodalar, GPS va minimap shu API dan foydalanadi (eski City.GL to'ri o'rniga).
##
## Tugun (node): chorraha yoki yo'l uchi. Qirra (edge): ikki tugun orasidagi yo'l bo'lagi.
## Qirra yo'nalishi a -> b. f = a->b yo'nalishdagi qatorlar, bk = b->a qatorlar (0 = bir tomonlama).
## O'ng tomonlama harakat: a->b qatorlar polilinyaning o'ng tomonida.
## Koordinata: Vector2(x, z) metr, o'yindagidek (shimol = +Z, sharq = -X).

const CELL := 64.0
## Eski shahar mahallalari (o'yin koordinatalari: x g'arbga, z shimolga)
const OLD_CITY := Rect2(500.0, 600.0, 5300.0, 3700.0)

var node_pos := PackedVector2Array()
var pos := PackedVector2Array()      # nav.gd bilan mos: pos[id] (= node_pos)
var node_signal := PackedByteArray()
var node_edges: Array = []          # tugun -> [qirra indekslari]
var e_a := PackedInt32Array()
var e_b := PackedInt32Array()
var e_pts: Array[PackedVector2Array] = []
var e_len := PackedFloat32Array()
var e_f := PackedInt32Array()
var e_bk := PackedInt32Array()
var e_lw := PackedFloat32Array()
var e_med := PackedFloat32Array()
var e_sw := PackedFloat32Array()
var e_spd := PackedFloat32Array()   # m/s
var e_rank := PackedInt32Array()     # 0 xizmat yo'li ... 6 avtomagistral
var e_name: Array[String] = []
var e_ring := PackedByteArray()      # halqa (aylanma) yo'l
var e_sf: Array[String] = []         # OSM surface (asphalt, paving_stones, concrete, unpaved...) yoki ""
var e_sm: Array[String] = []         # OSM smoothness (good, bad, very_bad...) yoki ""
var e_cut := PackedVector2Array()    # chorrahadan kesilgan masofa (boshi, oxiri)
var _grid := {}                      # Vector2i -> [qirra]
var limit := Rect2()                 # o'yin hududi (bo'sh = butun xarita); tashqaridagi qirralar yo'q hisoblanadi
var _out := PackedByteArray()        # qirra -> 1 agar hududdan tashqarida


## O'yin hududini cheklash: ikki uchi ham r dan tashqaridagi qirralar transport, piyoda, GPS va xaritada ishlatilmaydi.
func set_limit(r: Rect2) -> void:
	limit = r
	_out.resize(e_a.size())
	_out.fill(0)
	if r.has_area():
		for e in e_a.size():
			if not r.has_point(node_pos[e_a[e]]) or not r.has_point(node_pos[e_b[e]]):
				_out[e] = 1


func e_out(e: int) -> bool:
	return e < _out.size() and _out[e] == 1


## doc: tashkent.city JSON qismi, F: nuqtalar massivi (x, z ketma-ket).
func setup(doc: Dictionary, F: PackedFloat32Array) -> void:
	var nodes: Array = doc["nodes"]
	node_pos.resize(nodes.size())
	node_signal.resize(nodes.size())
	node_edges.resize(nodes.size())
	for i in nodes.size():
		var n: Array = nodes[i]
		node_pos[i] = Vector2(n[0], n[1])
		node_signal[i] = int(n[2])
		node_edges[i] = []
	pos = node_pos
	for e in doc["edges"]:
		var i := e_a.size()
		e_a.append(int(e["a"]))
		e_b.append(int(e["b"]))
		var pl := pts(F, e["pts"])
		var ca := float(e.get("ca", 0.0))
		var cb := float(e.get("cb", 0.0))
		if pl.size() > 2 and SMOOTH_RECT.has_point(pl[0]):
			var cw := (int(e["f"]) + int(e["bk"])) * float(e["lw"]) + float(e["med"])
			pl = fillet(pl, clampf(cw * 1.2, 5.0, 18.0), ca + 1.0, cb + 1.0)
		e_pts.append(pl)
		e_len.append(_plen(pl))
		e_f.append(int(e["f"]))
		e_bk.append(int(e["bk"]))
		e_lw.append(float(e["lw"]))
		e_med.append(float(e["med"]))
		e_sw.append(float(e["sw"]))
		# Eski shahar (Taxtapul, Shayxontohur, Chorsu): mahalla tor ko'chalari 2 x 2.45 m, trotuarsiz,
		# devorgacha tuproq/ariq chekkasi qoladi (OSM living_street = lw 3.0, sw 1.5, rank 0).
		var pa: Array = nodes[int(e["a"])]
		if int(e["rk"]) == 0 and float(e["lw"]) <= 3.0 and float(e["med"]) == 0.0 \
				and OLD_CITY.has_point(Vector2(float(pa[0]), float(pa[1]))):
			e_lw[i] = minf(2.45, float(e["lw"]))   # build_city.fit_corridors binolar orasida toraytirgan bo'lsa o'sha
			e_sw[i] = 0.0
		e_spd.append(float(e["spd"]) / 3.6)
		e_rank.append(int(e["rk"]))
		e_name.append(str(e.get("name", "")))
		e_ring.append(int(e.get("ring", 0)))
		e_sf.append(str(e.get("sf", "")))
		e_sm.append(str(e.get("sm", "")))
		e_cut.append(Vector2(float(e.get("ca", 0.0)), float(e.get("cb", 0.0))))
		(node_edges[e_a[i]] as Array).append(i)
		(node_edges[e_b[i]] as Array).append(i)
		# to'rga qirraning butun uzunligi bo'ylab (faqat uchlari emas: uzun to'g'ri ko'chalar o'rtasida
		# nearest_road hech narsa topmas edi, xarita aylanishida topildi)
		var seen := {}
		var line: PackedVector2Array = e_pts[i]
		for j in line.size():
			var a := line[j]
			var b := line[j + 1] if j + 1 < line.size() else a
			var n := maxi(1, int(ceil(a.distance_to(b) / (CELL * 0.5))))
			for t in n + 1:
				var p := a.lerp(b, float(t) / n)
				var k := Vector2i(floori(p.x / CELL), floori(p.y / CELL))
				if not seen.has(k):
					seen[k] = true
					if not _grid.has(k):
						_grid[k] = []
					(_grid[k] as Array).append(i)
	_fit_twins()


## Ikki bir tomonlama chiziq bilan chizilgan prospekt: OSM chiziqlari orasidagi masofa haqiqiy enini beradi.
## Taxminiy qatorlar soni ikki qatnov qismini bir-biriga kiritib yuborsa (o'lchovda 77 ta), qatorlar/eni
## shu oraliqqa sig'adigan qilib kamaytiriladi (o'rtada kamida 0.5 m bordyur qoladi).
func _fit_twins() -> void:
	for e in e_a.size():
		if e_bk[e] != 0 or e_f[e] < 1 or e_rank[e] < 2 or not SMOOTH_RECT.has_point(e_pts[e][0]):
			continue
		var line := e_pts[e]
		var ds: Array[float] = []
		for t: float in [0.3, 0.5, 0.7]:
			var sp := sample(line, e_len[e] * t)
			var q: Vector2 = sp[0]
			var dir: Vector2 = sp[1]
			var best := INF
			for o in edges_near(q, 30.0):
				if o == e or e_bk[o] != 0:
					continue
				var lo := e_pts[o]
				for j in lo.size() - 1:
					var c := Geometry2D.get_closest_point_to_segment(q, lo[j], lo[j + 1])
					var dd := q.distance_to(c)
					if dd < best and (lo[j + 1] - lo[j]).normalized().dot(dir) < -0.8:
						best = dd
			if best < 30.0:
				ds.append(best)
		if ds.size() < 2:
			continue
		ds.sort()
		var gap: float = ds[ds.size() / 2]
		var room := gap - 0.5      # ikki teng yarim qatnov qismi + bordyur
		if carriage_width(e) <= room:
			continue
		var f := maxi(1, mini(e_f[e], floori(room / 3.0)))
		e_f[e] = f
		e_lw[e] = clampf(room / f, 2.75, e_lw[e])


## Silliq burilishlar shu hududda (Shayxontohur + chekka): OSM siniq chiziqlari o'rniga yoy.
## Yo'l, M xarita, transport va piyodalar bitta shu chiziqni ishlatadi (bitta manba).
const SMOOTH_RECT := Rect2(600.0, 200.0, 4400.0, 3800.0)


static func _plen(l: PackedVector2Array) -> float:
	var s := 0.0
	for i in l.size() - 1:
		s += l[i].distance_to(l[i + 1])
	return s


## Ichki burchaklarni R radiusli yoy bilan almashtiradi (uchlari va chorraha kesimi skip_a/skip_b ichida tegmaydi).
## Yoy uzunligi qo'shni bo'laklarning yarmidan oshmaydi, 6 gradusdan kichik burilishlar o'zgarmaydi.
static func fillet(l: PackedVector2Array, R: float, skip_a: float, skip_b: float) -> PackedVector2Array:
	var out := PackedVector2Array([l[0]])
	var total := _plen(l)
	var along := 0.0
	for i in range(1, l.size() - 1):
		var a := l[i - 1]
		var b := l[i]
		var c := l[i + 1]
		along += a.distance_to(b)
		var d0 := (b - a).normalized()
		var d1 := (c - b).normalized()
		var th := absf(d0.angle_to(d1))
		if th < deg_to_rad(6.0) or th > deg_to_rad(150.0) or along < skip_a or total - along < skip_b:
			out.append(b)
			continue
		var t := minf(R * tan(th * 0.5), minf(a.distance_to(b), b.distance_to(c)) * 0.5)
		var p0 := b - d0 * t
		var p1 := b + d1 * t
		var r := t / tan(th * 0.5)
		var nrm := Vector2(-d0.y, d0.x) * signf(d0.cross(d1))
		var ctr := p0 + nrm * r
		var a0 := (p0 - ctr).angle()
		var sweep := (p0 - ctr).angle_to(p1 - ctr)
		var n := maxi(2, ceili(absf(sweep) / deg_to_rad(10.0)))
		for k in n + 1:
			out.append(ctr + Vector2.from_angle(a0 + sweep * float(k) / n) * r)
	out.append(l[l.size() - 1])
	return out


static func pts(F: PackedFloat32Array, rng: Array) -> PackedVector2Array:
	var s := int(rng[0])
	var n := int(rng[1])
	var out := PackedVector2Array()
	out.resize(n)
	for k in n:
		out[k] = Vector2(F[(s + k) * 2], F[(s + k) * 2 + 1])
	return out


func edge_count() -> int:
	return e_a.size()


## Qirraning umumiy eni (trotuarsiz), metr.
func carriage_width(e: int) -> float:
	return (e_f[e] + e_bk[e]) * e_lw[e] + e_med[e]


## Yaqin atrofdagi qirralar.
func edges_near(p: Vector2, r: float) -> Array:
	var out := {}
	var k0 := Vector2i(floori((p.x - r) / CELL), floori((p.y - r) / CELL))
	var k1 := Vector2i(floori((p.x + r) / CELL), floori((p.y + r) / CELL))
	for x in range(k0.x, k1.x + 1):
		for y in range(k0.y, k1.y + 1):
			var k := Vector2i(x, y)
			if _grid.has(k):
				for e in _grid[k]:
					out[e] = true
	return out.keys()


## nav.gd bilan mos: eng yaqin tugun (chorraha) id si. Kamida 2-darajali ko'chalar afzal.
func nearest(p: Vector2) -> int:
	var r := nearest_road(p, 250.0, 2)
	if r.is_empty():
		r = nearest_road(p, 2000.0)
	if r.is_empty():
		return 0
	var e: int = r["edge"]
	return e_a[e] if r["dist"] < e_len[e] * 0.5 else e_b[e]


## Eng yaqin yo'l nuqtasi: {edge, dist (boshidan, m), point, off (markazdan, o'ngga +), d2}
func nearest_road(p: Vector2, r := 200.0, min_rank := 0) -> Dictionary:
	var best := {}
	var bd := INF
	for e in edges_near(p, r):
		if e_rank[e] < min_rank or e_out(e):
			continue
		var line := e_pts[e]
		var acc := 0.0
		for i in line.size() - 1:
			var a := line[i]
			var b := line[i + 1]
			var ab := b - a
			var L := ab.length()
			if L < 0.01:
				continue
			var t := clampf((p - a).dot(ab) / (L * L), 0.0, 1.0)
			var q := a + ab * t
			var d2 := p.distance_squared_to(q)
			if d2 < bd:
				bd = d2
				var dir := ab / L
				var right := Vector2(-dir.y, dir.x)
				best = {"edge": e, "dist": acc + L * t, "point": q, "off": (p - q).dot(right), "d2": d2, "dir": dir}
			acc += L
	return best


## Polilinyada masofa bo'yicha nuqta va yo'nalish: [Vector2 nuqta, Vector2 yo'nalish]
static func sample(line: PackedVector2Array, d: float) -> Array:
	var acc := 0.0
	for i in line.size() - 1:
		var a := line[i]
		var b := line[i + 1]
		var L := a.distance_to(b)
		if acc + L >= d or i == line.size() - 2:
			var t := clampf((d - acc) / maxf(L, 0.001), 0.0, 1.0)
			return [a.lerp(b, t), (b - a) / maxf(L, 0.001)]
		acc += L
	return [line[0], Vector2.RIGHT]


## Polilinyani o'ngga off metrga suradi (burchaklarda miter).
static func offset_line(line: PackedVector2Array, off: float) -> PackedVector2Array:
	var n := line.size()
	var out := PackedVector2Array()
	out.resize(n)
	for i in n:
		var d0 := (line[i] - line[maxi(i - 1, 0)]).normalized() if i > 0 else Vector2.ZERO
		var d1 := (line[mini(i + 1, n - 1)] - line[i]).normalized() if i < n - 1 else Vector2.ZERO
		var d := (d0 + d1).normalized()
		if d == Vector2.ZERO:
			d = d0 if d0 != Vector2.ZERO else d1
		var r := Vector2(-d.y, d.x)
		var k := 1.0
		if d0 != Vector2.ZERO and d1 != Vector2.ZERO:
			k = 1.0 / maxf(0.35, r.dot(Vector2(-d0.y, d0.x)))
		out[i] = line[i] + r * off * k
	return out


## Qator markazining polilinyasi. forward = a->b yo'nalishda, lane 0 = o'ng chetdagi emas, o'rtaga yaqin qator.
## Natija harakat yo'nalishida tartiblangan.
func lane_line(e: int, forward: bool, lane: int) -> PackedVector2Array:
	var n := e_f[e] if forward else e_bk[e]
	lane = clampi(lane, 0, maxi(n - 1, 0))
	var base := 0.0
	if e_bk[e] == 0 or e_f[e] == 0:
		base = -(n * e_lw[e]) / 2.0     # bir tomonlama: qatorlar markaz atrofida
	else:
		base = e_med[e] / 2.0
	var off := base + (lane + 0.5) * e_lw[e]
	var line := e_pts[e]
	if not forward:
		line = line.duplicate()
		line.reverse()
	return offset_line(line, off)


## Trotuar chizig'i (piyodalar uchun). side = +1 o'ng, -1 chap (a->b ga nisbatan).
func sidewalk_line(e: int, side: int) -> PackedVector2Array:
	var half := carriage_width(e) / 2.0 + e_sw[e] * 0.5
	if e_sw[e] <= 0.0:
		half = carriage_width(e) / 2.0 + 1.0
	return offset_line(e_pts[e], half * side)


## Tugundan chiqib ketish mumkin bo'lgan qirralar: [[qirra, forward]]
func exits(node: int, from_edge := -1) -> Array:
	var out := []
	for e in node_edges[node]:
		if (e == from_edge and node_edges[node].size() > 1) or e_out(e):
			continue
		if e_a[e] == node and e_f[e] > 0:
			out.append([e, true])
		elif e_b[e] == node and e_bk[e] > 0:
			out.append([e, false])
	return out


## Svetofor holati: tugundagi qirralar yo'nalish bo'yicha ikki guruhga bo'linadi.
## phase: o'yin vaqti (soniya). Natija "green" / "yellow" / "red".
func light_state(node: int, edge: int, phase: float, cycle := 30.0) -> String:
	if node_signal[node] == 0:
		return "green"
	var ref := _heading_at(node, node_edges[node][0])
	var h := _heading_at(node, edge)
	var group := 0 if absf(sin(h - ref)) < 0.7071 else 1
	var t := fmod(phase + float(node % 7) * 3.0, cycle)
	var half := cycle / 2.0
	var mine := group == (0 if t < half else 1)
	var tt := fmod(t, half)
	if mine:
		return "yellow" if tt > half - 3.0 else "green"
	return "red"


func _heading_at(node: int, e: int) -> float:
	var line := e_pts[e]
	var d: Vector2
	if e_a[e] == node:
		d = line[mini(1, line.size() - 1)] - line[0]
	else:
		d = line[line.size() - 2] - line[line.size() - 1]
	return d.angle()


## GPS: A* tugunlar bo'yicha (bir tomonlama yo'llar hisobga olinadi). Natija nuqtalar.
func route(from: Vector2, to: Vector2) -> PackedVector2Array:
	var s := nearest_road(from, 300.0)
	var g := nearest_road(to, 300.0)
	if s.is_empty() or g.is_empty():
		return PackedVector2Array([from, to])
	var start_nodes := [e_b[s["edge"]], e_a[s["edge"]]]
	var goal_edge: int = g["edge"]
	var goal := {e_a[goal_edge]: true, e_b[goal_edge]: true}
	var gs := {}
	var came := {}
	var closed := {}
	# ikkilik uyum (binary heap): [f, node] juftlari
	var hk := PackedFloat32Array()
	var hv := PackedInt32Array()
	for n in start_nodes:
		gs[n] = node_pos[n].distance_to(from)
		came[n] = -1
		_hpush(hk, hv, gs[n] + node_pos[n].distance_to(to), n)
	var reached := -1
	var guard := 0
	while hv.size() > 0 and guard < 80000:
		guard += 1
		var cur := _hpop(hk, hv)
		if closed.has(cur):
			continue
		closed[cur] = true
		if goal.has(cur):
			reached = cur
			break
		for ex in exits(cur):
			var e: int = ex[0]
			var nb: int = e_b[e] if ex[1] else e_a[e]
			if closed.has(nb):
				continue
			# katta ko'chalar biroz afzal (haqiqiy haydovchidek)
			var w := e_len[e] * (1.0 + 0.12 * (4 - mini(e_rank[e], 4)))
			var ng: float = gs[cur] + w
			if not gs.has(nb) or ng < gs[nb]:
				gs[nb] = ng
				came[nb] = [cur, e]
				_hpush(hk, hv, ng + node_pos[nb].distance_to(to), nb)
	var out := PackedVector2Array()
	if reached < 0:
		return PackedVector2Array([from, to])
	var chain := []
	var c = reached
	while came.has(c) and came[c] is Array:
		chain.push_front(came[c])
		c = came[c][0]
	out.append(s["point"])
	for st in chain:
		var e: int = st[1]
		var line := e_pts[e]
		if e_a[e] != st[0]:
			line = line.duplicate()
			line.reverse()
		out.append_array(line)
	out.append(g["point"])
	out.append(to)
	return out


static func _hpush(hk: PackedFloat32Array, hv: PackedInt32Array, k: float, v: int) -> void:
	hk.append(k)
	hv.append(v)
	var i := hk.size() - 1
	while i > 0:
		var pi := (i - 1) >> 1
		if hk[pi] <= hk[i]:
			break
		var tk := hk[pi]; hk[pi] = hk[i]; hk[i] = tk
		var tv := hv[pi]; hv[pi] = hv[i]; hv[i] = tv
		i = pi


static func _hpop(hk: PackedFloat32Array, hv: PackedInt32Array) -> int:
	var top := hv[0]
	var last := hk.size() - 1
	hk[0] = hk[last]
	hv[0] = hv[last]
	hk.resize(last)
	hv.resize(last)
	var i := 0
	var n := last
	while true:
		var l := i * 2 + 1
		var r := l + 1
		var m := i
		if l < n and hk[l] < hk[m]:
			m = l
		if r < n and hk[r] < hk[m]:
			m = r
		if m == i:
			break
		var tk := hk[m]; hk[m] = hk[i]; hk[i] = tk
		var tv := hv[m]; hv[m] = hv[i]; hv[i] = tv
		i = m
	return top


## Minimap uchun: [[a, b, en]] segmentlar.
func segments(min_rank := 0) -> Array:
	var out := []
	for e in e_a.size():
		if e_rank[e] < min_rank or e_out(e):
			continue
		var line := e_pts[e]
		for i in line.size() - 1:
			out.append([line[i], line[i + 1], carriage_width(e)])
	return out
