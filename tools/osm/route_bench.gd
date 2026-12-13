extends SceneTree
## Benchmark: godot --headless --path . -s res://tools/osm/route_bench.gd
const RoadGraph = preload("res://scripts/road_graph.gd")
func _init():
	var raw := FileAccess.get_file_as_bytes("res://assets/city/tashkent.city")
	var bytes := raw.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var jl := bytes.decode_u32(0)
	var doc: Dictionary = JSON.parse_string(bytes.slice(4, 4 + jl).get_string_from_utf8())
	var F := bytes.slice(4 + jl).to_float32_array()
	var g := RoadGraph.new()
	g.setup(doc, F)
	var pairs := [[Vector2(4500, -3500), Vector2(0, 0)], [Vector2(0, 0), Vector2(200, 300)], [Vector2(-3000, 5000), Vector2(9000, -5000)], [Vector2(4500, -3500), Vector2(4300, -3200)]]
	for pr in pairs:
		var t := Time.get_ticks_usec()
		var path := g.route(pr[0], pr[1])
		var L := 0.0
		for i in path.size() - 1:
			L += path[i].distance_to(path[i + 1])
		print("route %s -> %s: %d pts, %.0f m, %.1f ms" % [pr[0], pr[1], path.size(), L, (Time.get_ticks_usec() - t) / 1000.0])
	quit()
