extends SceneTree
## NavGraphs: + shaklidagi chorraha (o'yin tekisligi: x g'arb, z shimol). Sharq-g'arb ko'cha katta (rank 4,
## zebrasiz kesib o'tib bo'lmaydi), shimol-janub kichik (rank 1, istalgan joyda o'tsa bo'ladi).
## Ishga tushirish: godot --headless --path . -s tests/unit/core/test_nav_graphs.gd

const NavGraphs = preload("res://scripts/nav_graphs.gd")
const RoadGraph = preload("res://scripts/road_graph.gd")

var fails := 0

func check(cond: bool, msg: String) -> void:
	print(("PASS " if cond else "FAIL ") + msg)
	if not cond:
		fails += 1

## Markaz 0, uchlar: 1 g'arb (+x), 2 sharq (-x), 3 shimol (+z), 4 janub (-z).
func make_graph(sig := 0) -> RoadGraph:
	var ends := [Vector2(50, 0), Vector2(-50, 0), Vector2(0, 50), Vector2(0, -50)]
	var nodes: Array = [[0.0, 0.0, sig]]
	var F := PackedFloat32Array()
	var edges: Array = []
	for i in 4:
		nodes.append([ends[i].x, ends[i].y, 0])
		F.append_array([0.0, 0.0, ends[i].x, ends[i].y])
		edges.append({"a": 0, "b": i + 1, "pts": [i * 2, 2], "f": 1, "bk": 1, "lw": 3.5, "med": 0.0, "sw": 3.0,
			"spd": 50, "rk": 4 if i < 2 else 1, "ca": 9.0, "cb": 0.0})
	var g := RoadGraph.new()
	g.setup({"nodes": nodes, "edges": edges}, F)
	return g

func near(nv: NavGraphs, p: Vector2) -> int:
	var best := -1
	for i in nv.walk_pos.size():
		if best < 0 or nv.walk_pos[i].distance_to(p) < nv.walk_pos[best].distance_to(p):
			best = i
	return best

func route_len(nv: NavGraphs, r: PackedInt32Array) -> float:
	var s := 0.0
	for i in r.size() - 1:
		s += nv.walk_pos[r[i]].distance_to(nv.walk_pos[r[i + 1]])
	return s

func _init() -> void:
	var nv := NavGraphs.new()
	nv.build(make_graph())
	var comp := nv.walk_components()
	var one := true
	for c in comp:
		one = one and c == comp[0]
	check(nv.walk_pos.size() >= 16 and one, "piyoda grafi bitta bog'langan qism (%d tugun)" % nv.walk_pos.size())
	# sharqdagi katta ko'chaning shimoli-sharqiy va janubi-sharqiy burchaklari: zebrasiz uzoq aylanib o'tadi
	var ne := near(nv, Vector2(-9, 7))
	var se := near(nv, Vector2(-9, -7))
	var r := nv.walk_route(ne, se)
	check(r.size() > 1 and route_len(nv, r) > 70.0, "zebrasiz katta ko'chani kesib o'tmaydi (%.0f m)" % route_len(nv, r))
	# shimoldagi kichik ko'cha: og'zida bevosita o'tadi
	var nw := near(nv, Vector2(7, 9))
	var ne2 := near(nv, Vector2(-7, 9))
	check(route_len(nv, nv.walk_route(nw, ne2)) < 25.0, "kichik ko'chani og'zida kesib o'tadi")
	# OSM zebra sharqiy og'izda: endi qisqa
	var nz := NavGraphs.new()
	nz.build(make_graph(), [[-11.0, 0.0, 1]])
	var r2 := nz.walk_route(near(nz, Vector2(-9, 7)), near(nz, Vector2(-9, -7)))
	check(route_len(nz, r2) < 25.0, "zebra bilan qisqa o'tadi (%.0f m)" % route_len(nz, r2))
	# qatorlar: g'arbdan kelgan (sharqqa ketayotgan, -x) mashina uchun janub (-z) o'ngda
	var into := -1
	for i in nv.lanes.size():
		var ln: Dictionary = nv.lanes[i]
		if ln["e"] == 0 and ln["fwd"] == false:
			into = i
	check(into >= 0, "g'arbiy ko'chada markazga kiruvchi qator bor")
	var turns := {}
	for nx in nv.lane_next[into]:
		turns[nv.lanes[nx[0]]["e"]] = nx[1]
	check(turns.get(1, "") == "s" and turns.get(3, "") == "r" and turns.get(2, "") == "l" and not turns.has(0),
		"burilishlar to'g'ri, U-burilish yo'q %s" % str(turns))
	var dead := 0
	for i in nv.lanes.size():
		var ln: Dictionary = nv.lanes[i]
		var to_centre: bool = (ln["fwd"] == false)
		if to_centre and (nv.lane_next[i] as Array).is_empty():
			dead += 1
	check(dead == 0, "markazga kirgan har qatordan chiqish bor")
	print("RESULT fails=%d" % fails)
	quit()
