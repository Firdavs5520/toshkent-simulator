extends RefCounted
## Piyoda va mashina yo'nalish graflari RoadGraph dan (NPC, transport, GPS keyinchalik shu bilan yo'l topadi).
##
## Piyoda grafi (walk_*): har ko'chaning ikki trotuari chorrahadan kesilgan holda tugunlar zanjiri; chorrahada
## qo'shni ko'chalarning trotuarlari burchak orqali ulanadi; ko'chani kesib o'tish faqat zebra / svetoforda
## (katta ko'cha) yoki kichik ko'chada (rank <= 2) istalgan chorraha og'zida. O'rtadagi OSM zebralar ham ulanadi.
##
## Qator grafi (lane_*): har qatnov qatori - bitta chiziq; chorrahada kiruvchi qator oxiridan chiquvchi qator
## boshiga burilish ulanishi (o'ngga eng o'ng qatordan, chapga eng chap qatordan, to'g'riga mos qatorga).

const RoadGraph = preload("res://scripts/road_graph.gd")

const WALK_SIDE := 0      # trotuar bo'ylab
const WALK_CORNER := 1    # chorraha burchagi
const WALK_ZEBRA := 2     # belgilangan o'tish joyi (zebra yoki svetofor)
const WALK_INFORMAL := 3  # kichik ko'chani belgisiz kesib o'tish

var g: RoadGraph
var walk_pos := PackedVector2Array()
var walk_adj: Array = []          # tugun -> [[qo'shni, tur], ...]
var lanes: Array = []             # [{e, fwd, lane, pts}]
var lane_next: Array = []         # qator -> [[keyingi qator, burilish "s"/"l"/"r", ulovchi chiziq]]
var _ends := {}                   # Vector3i(qirra, tomon, uch 0/1) -> tugun
var _lane_in := {}                # Vector2i(tugun, qirra) -> [kiruvchi qatorlar, o'ngdan chapga]
var _lane_out := {}               # Vector2i(tugun, qirra) -> [chiquvchi qatorlar, o'ngdan chapga]


## crossings: build_city "crossings" [[x, z, tur], ...] (tur 1 = zebra), bo'sh bo'lishi mumkin.
func build(graph: RoadGraph, crossings: Array = []) -> void:
	g = graph
	_build_walk(crossings)
	_build_lanes()


func _walkable(e: int) -> bool:
	return not g.e_out(e) and not (g.e_sw[e] <= 0.0 and g.e_rank[e] >= 4)


func _wnode(p: Vector2) -> int:
	walk_pos.append(p)
	walk_adj.append([])
	return walk_pos.size() - 1


func _link(a: int, b: int, kind: int) -> void:
	walk_adj[a].append([b, kind])
	walk_adj[b].append([a, kind])


## Chiziqning [s0, s1] metr oralig'i.
static func _slice(line: PackedVector2Array, s0: float, s1: float) -> PackedVector2Array:
	var out := PackedVector2Array([RoadGraph.sample(line, s0)[0]])
	var acc := 0.0
	for i in line.size() - 1:
		var L := line[i].distance_to(line[i + 1])
		if acc + L > s0 and acc + L < s1:
			out.append(line[i + 1])
		acc += L
	out.append(RoadGraph.sample(line, s1)[0])
	return out


## Qirraning tugundan chiqish yo'nalishi (kesilgan joydan 1 m ichkarida).
func _dir_from(node: int, e: int) -> Vector2:
	var L: float = g.e_len[e]
	var line: PackedVector2Array = g.e_pts[e]
	if g.e_a[e] == node:
		return (RoadGraph.sample(line, minf(g.e_cut[e].x + 1.0, L))[0] - g.node_pos[node]).normalized()
	return (RoadGraph.sample(line, maxf(L - g.e_cut[e].y - 1.0, 0.0))[0] - g.node_pos[node]).normalized()


func _build_walk(crossings: Array) -> void:
	# o'rtadagi zebralar: qirra -> [s, ...] (chorrahadan 12 m dan uzoqdagilari; yaqinlari og'izdagi o'tish)
	var mid := {}
	var near_x := {}   # Vector2i(tugun, qirra) -> true: og'zida zebra bor
	for q in crossings:
		if int(q[2]) != 1:
			continue
		var p := Vector2(float(q[0]), float(q[1]))
		var r: Dictionary = g.nearest_road(p, 8.0)
		if r.is_empty():
			continue
		var e: int = r["edge"]
		var s := _project_s(g.e_pts[e], r["point"])
		if s < g.e_cut[e].x + 12.0:
			near_x[Vector2i(g.e_a[e], e)] = true
		elif s > g.e_len[e] - g.e_cut[e].y - 12.0:
			near_x[Vector2i(g.e_b[e], e)] = true
		else:
			if not mid.has(e):
				mid[e] = []
			mid[e].append(s)
	for e in g.edge_count():
		if not _walkable(e):
			continue
		var L: float = g.e_len[e]
		var s0: float = g.e_cut[e].x
		var s1: float = L - g.e_cut[e].y
		if s1 - s0 < 0.5:
			s0 = L * 0.5 - 0.25
			s1 = L * 0.5 + 0.25
		var stops: Array = mid.get(e, [])
		stops.sort()
		var at_s := {}   # tomon -> {s: tugun}
		for side in [-1, 1]:
			var line := _slice(g.sidewalk_line(e, side), s0, s1)
			var prev := -1
			var acc := s0
			var marks := {}
			var si := 0
			for i in line.size():
				if i > 0:
					var a := line[i - 1]
					var b := line[i]
					var L2 := a.distance_to(b)
					while si < stops.size() and float(stops[si]) < acc + L2 and float(stops[si]) > s0:
						var n := _wnode(a.lerp(b, (float(stops[si]) - acc) / maxf(L2, 0.001)))
						_link(prev, n, WALK_SIDE)
						prev = n
						marks[si] = n
						si += 1
					acc += L2
				var n2 := _wnode(line[i])
				if prev >= 0:
					_link(prev, n2, WALK_SIDE)
				elif i == 0:
					_ends[Vector3i(e, side, 0)] = n2
				prev = n2
			_ends[Vector3i(e, side, 1)] = prev
			at_s[side] = marks
		for k in (at_s[-1] as Dictionary):
			if (at_s[1] as Dictionary).has(k):
				_link(at_s[-1][k], at_s[1][k], WALK_ZEBRA)
	# chorrahalar: burchaklar va og'izdagi o'tishlar
	for node in g.node_pos.size():
		var es: Array = []
		var any_walk := false
		for e in g.node_edges[node]:
			if not g.e_out(e) and not es.has(e):
				es.append(e)
				any_walk = any_walk or _walkable(e)
		if not any_walk:
			continue
		es.sort_custom(func(x: int, y: int) -> bool: return _dir_from(node, x).angle() < _dir_from(node, y).angle())
		for i in es.size():
			var e: int = es[i]
			var o: int = es[(i + 1) % es.size()]
			if not _walkable(e):
				continue   # trotuarsiz katta yo'l: burchak uning ustidan o'tmaydi, o'tish ham yo'q
			# e ning soat-teskari tomoni bilan keyingi (soat-teskari) ko'chaning soat-yo'nalishi tomoni
			var ce := _end(node, e, true)
			var co := _end(node, o, false)
			if ce >= 0 and co >= 0 and ce != co:
				_link(ce, co, WALK_CORNER)
			if es.size() >= 3 or g.node_edges[node].size() >= 3:
				var kind := -1
				if g.node_signal[node] == 1 or near_x.has(Vector2i(node, e)):
					kind = WALK_ZEBRA
				elif g.e_rank[e] <= 2:
					kind = WALK_INFORMAL
				var l := _end(node, e, false)
				# o'tish ko'cha eniga yaqin bo'lishi kerak: juda qisqa qirralarda uchlar uzoqlashib ketadi
				if kind >= 0 and ce >= 0 and l >= 0 and walk_pos[ce].distance_to(walk_pos[l]) < g.carriage_width(e) + 2.0 * g.e_sw[e] + 4.0:
					_link(ce, l, kind)


## node dagi e uchidagi trotuar tugunining raqami; ccw = chiqish yo'nalishidan soat-teskari tomon.
func _end(node: int, e: int, ccw: bool) -> int:
	var at_a: bool = g.e_a[e] == node
	# offset_line musbat tomoni a->b ga nisbatan soat-teskari (x,z tekisligida)
	var side := (1 if ccw else -1) * (1 if at_a else -1)
	return _ends.get(Vector3i(e, side, 0 if at_a else 1), -1)


static func _project_s(line: PackedVector2Array, p: Vector2) -> float:
	var best := INF
	var bs := 0.0
	var acc := 0.0
	for i in line.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
		var d := q.distance_squared_to(p)
		if d < best:
			best = d
			bs = acc + line[i].distance_to(q)
		acc += line[i].distance_to(line[i + 1])
	return bs


func _build_lanes() -> void:
	for e in g.edge_count():
		if g.e_out(e):
			continue
		var L: float = g.e_len[e]
		var s0: float = g.e_cut[e].x
		var s1: float = L - g.e_cut[e].y
		if s1 - s0 < 0.5:
			s0 = L * 0.5 - 0.25
			s1 = L * 0.5 + 0.25
		for fwd in [true, false]:
			var n: int = g.e_f[e] if fwd else g.e_bk[e]
			var ins: Array = []
			var outs: Array = []
			# o'ngdan chapga: lane_line da lane n-1 eng o'ng (bordyur) tomonda
			for k in range(n - 1, -1, -1):
				var full := g.lane_line(e, fwd, k)
				var a := s0 if fwd else L - s1
				var line := _slice(full, a, a + (s1 - s0))
				var li := lanes.size()
				lanes.append({"e": e, "fwd": fwd, "lane": k, "pts": line})
				lane_next.append([])
				ins.append(li)
				outs.append(li)
			if n > 0:
				var end_node: int = g.e_b[e] if fwd else g.e_a[e]
				var start_node: int = g.e_a[e] if fwd else g.e_b[e]
				_lane_in[Vector2i(end_node, e)] = ins
				_lane_out[Vector2i(start_node, e)] = outs
	for key in _lane_in:
		var node: int = key.x
		var e: int = key.y
		var ins: Array = _lane_in[key]
		var din := -_dir_from(node, e)
		for ex in g.exits(node, e):
			var o: int = ex[0]
			if o == e or not _lane_out.has(Vector2i(node, o)):
				continue
			var outs: Array = _lane_out[Vector2i(node, o)]
			var ang := din.angle_to(_dir_from(node, o))
			if absf(ang) > deg_to_rad(160.0):
				continue   # orqaga qaytish (U-burilish) yo'q
			var turn := "s"
			if absf(ang) >= deg_to_rad(30.0):
				# x,z tekisligida angle_to musbat = soat-teskari; o'yin x g'arb, z shimol => cross < 0 = chap
				turn = "l" if din.cross(_dir_from(node, o)) < 0.0 else "r"
			var pairs: Array = []
			if turn == "r":
				pairs = [[ins[0], outs[0]]]
			elif turn == "l":
				pairs = [[ins[ins.size() - 1], outs[outs.size() - 1]]]
			else:
				for i in ins.size():
					pairs.append([ins[i], outs[mini(i, outs.size() - 1)]])
			for pr in pairs:
				var la: PackedVector2Array = lanes[pr[0]]["pts"]
				var lb: PackedVector2Array = lanes[pr[1]]["pts"]
				lane_next[pr[0]].append([pr[1], turn, _bezier(la[la.size() - 1], g.node_pos[node], lb[0])])


static func _bezier(a: Vector2, c: Vector2, b: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 9:
		var t := i / 8.0
		out.append(a.lerp(c, t).lerp(c.lerp(b, t), t))
	return out


## Piyoda grafida eng qisqa yo'l (Dijkstra, belgisiz o'tish +25 m jarima). Tugunlar ro'yxati, topilmasa bo'sh.
func walk_route(from: int, to: int) -> PackedInt32Array:
	var dist := {from: 0.0}
	var prev := {}
	var hk := PackedFloat32Array([0.0])
	var hv := PackedInt32Array([from])
	while hk.size() > 0:
		var u := RoadGraph._hpop(hk, hv)
		if u == to:
			break
		for nb in walk_adj[u]:
			var v: int = nb[0]
			var c: float = dist[u] + walk_pos[u].distance_to(walk_pos[v]) + (25.0 if int(nb[1]) == WALK_INFORMAL else 0.0)
			if c < dist.get(v, INF):
				dist[v] = c
				prev[v] = u
				RoadGraph._hpush(hk, hv, c, v)
	var out := PackedInt32Array()
	if not dist.has(to):
		return out
	var cur := to
	while cur != from:
		out.append(cur)
		cur = prev[cur]
	out.append(from)
	out.reverse()
	return out


## Bog'langan qismlar: har tugun uchun qism raqami (eng katta qism = 0 emas, tartib bo'yicha).
func walk_components() -> PackedInt32Array:
	var comp := PackedInt32Array()
	comp.resize(walk_pos.size())
	comp.fill(-1)
	var c := 0
	for s in walk_pos.size():
		if comp[s] >= 0:
			continue
		var st := [s]
		comp[s] = c
		while not st.is_empty():
			var u: int = st.pop_back()
			for nb in walk_adj[u]:
				if comp[nb[0]] < 0:
					comp[nb[0]] = c
					st.append(nb[0])
		c += 1
	return comp
