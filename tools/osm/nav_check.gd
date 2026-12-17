extends SceneTree
## Haqiqiy xaritada piyoda/qator graflarini quradi, statistikani chiqaradi va JSON yozadi (ustma-ust rasm uchun).
## godot --headless --path . -s tools/osm/nav_check.gd -- /tmp/nav.json
const RoadGraph = preload("res://scripts/road_graph.gd")
const NavGraphs = preload("res://scripts/nav_graphs.gd")
const SHX := Rect2(900.0, 500.0, 3800.0, 3200.0)

func _init() -> void:
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp/nav.json"
	var bytes := FileAccess.get_file_as_bytes("res://assets/city/tashkent.city").decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var jl := bytes.decode_u32(0)
	var doc: Dictionary = JSON.parse_string(bytes.slice(4, 4 + jl).get_string_from_utf8())
	var F := bytes.slice(4 + jl).to_float32_array()
	var g := RoadGraph.new()
	g.setup(doc, F)
	g.set_limit(SHX)
	var t0 := Time.get_ticks_msec()
	var nv := NavGraphs.new()
	nv.build(g, doc.get("crossings", []))
	var ms := Time.get_ticks_msec() - t0
	var comp := nv.walk_components()
	var cnt := {}
	for c in comp:
		cnt[c] = cnt.get(c, 0) + 1
	var big := 0
	for c in cnt:
		big = maxi(big, cnt[c])
	var kinds := [0, 0, 0, 0]
	var links: Array = []
	for a in nv.walk_adj.size():
		for nb in nv.walk_adj[a]:
			if a < int(nb[0]):
				kinds[int(nb[1])] += 1
				links.append([nv.walk_pos[a].x, nv.walk_pos[a].y, nv.walk_pos[nb[0]].x, nv.walk_pos[nb[0]].y, nb[1]])
	var dead := 0
	var lanes_out: Array = []
	for i in nv.lanes.size():
		var p: PackedVector2Array = nv.lanes[i]["pts"]
		lanes_out.append([Array(p).map(func(q): return [q.x, q.y]), (nv.lane_next[i] as Array).map(func(x): return [Array(x[2]).map(func(q): return [q.x, q.y]), x[1]])])
		var node: int = g.e_b[nv.lanes[i]["e"]] if nv.lanes[i]["fwd"] else g.e_a[nv.lanes[i]["e"]]
		if (nv.lane_next[i] as Array).is_empty() and g.node_edges[node].size() > 1:
			dead += 1
	print("NAV walk nodes=%d links side/corner/zebra/informal=%s components=%d biggest=%.1f%% | lanes=%d dead_ends(not cul-de-sac)=%d | %d ms" % [
		nv.walk_pos.size(), str(kinds), cnt.size(), 100.0 * big / maxf(1, nv.walk_pos.size()), nv.lanes.size(), dead, ms])
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify({"walk": links, "lanes": lanes_out}))
	f.close()
	quit()
