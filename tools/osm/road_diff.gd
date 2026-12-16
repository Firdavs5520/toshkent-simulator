extends Node

## Yo'l aniqligi tekshiruvi, 1-qadam: 3D yo'llarni tepadan ortografik suratga oladi va
## yo'l grafigi ma'lumotini (M karta chizadigan e_pts va 3D eni) JSON ga yozadi.
## Ishga tushirish (GL, xvfb):  godot --path . -- --maponly --roaddiff [--rdtile=x,z]
##   /tmp/roaddiff/shot_<i>_<j>.png  (2048 px = 512 m, 0.25 m/px, shimol tepada: +z pastga)
##   /tmp/roaddiff/edges.json        (har qirra: id, pts, eni, rank, cut, oneway)
## 2-qadam: python3 tools/osm/road_diff.py /tmp/roaddiff /mnt/project-files/status/road-diff

const SPAN := 512.0
const PX := 2048

var main

func run(m) -> void:
	main = m
	main.start_game(3, true)
	if main.mapcam != null:
		main.mapcam.process_mode = Node.PROCESS_MODE_DISABLED   # u har kadrda fokusni kameraga qaytaradi
	main.state.hour = 12.0
	main._update_env(true)
	var city = main.city
	var g = city.graph
	DirAccess.make_dir_recursive_absolute("/tmp/roaddiff")
	var rect: Rect2 = city.play_rect
	# qirralar
	var edges: Array = []
	for e in g.edge_count():
		var pts: PackedVector2Array = g.e_pts[e]
		if pts.size() < 2:
			continue
		var bb := Rect2(pts[0], Vector2.ZERO)
		for q in pts:
			bb = bb.expand(q)
		if not rect.intersects(bb):
			continue
		var arr: Array = []
		for q in pts:
			arr.append([snappedf(q.x, 0.01), snappedf(q.y, 0.01)])
		edges.append({"id": e, "pts": arr, "w": g.carriage_width(e), "rank": int(g.e_rank[e]),
			"cut": [g.e_cut[e].x, g.e_cut[e].y] if e < g.e_cut.size() else [0, 0],
			"f": int(g.e_f[e]), "bk": int(g.e_bk[e]), "cls": city.road_cls(e) if city.has_method("road_cls") else -1})
	var jf := FileAccess.open("/tmp/roaddiff/edges.json", FileAccess.WRITE)
	jf.store_string(JSON.stringify({"rect": [rect.position.x, rect.position.y, rect.size.x, rect.size.y], "span": SPAN, "px": PX, "edges": edges}))
	jf.close()
	print("ROADDIFF edges=", edges.size())
	# surat uchun alohida viewport (o'yin kamerasiga tegmaydi)
	var vp := SubViewport.new()
	vp.size = Vector2i(PX, PX)
	vp.world_3d = main.get_viewport().world_3d
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	# 3D yo'l sirti (umumiy road_mat: asfalt, hovli tuproq yo'li, chorrahalar) bir xil magenta rangda,
	# tumansiz va tonemapsiz: suratdan yo'l niqobi aniq ajraladi.
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, fog_disabled;\nvoid fragment() { ALBEDO = vec3(1.0, 0.0, 1.0); }\n"
	city.road_mat.shader = sh
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0)
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.3, 0.3)
	var cam := Camera3D.new()
	cam.environment = env
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = SPAN
	cam.near = 1.0
	cam.far = 600.0
	vp.add_child(cam)
	cam.current = true
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rdtile="):
			only = a.trim_prefix("--rdtile=")
	var nx := ceili(rect.size.x / SPAN)
	var nz := ceili(rect.size.y / SPAN)
	for i in nx:
		for j in nz:
			if only != "" and only != "%d,%d" % [i, j]:
				continue
			var c := rect.position + Vector2((i + 0.5) * SPAN, (j + 0.5) * SPAN)
			city.set_focus(Vector3(c.x, 0, c.y))
			city.focus = Vector3(c.x, 0, c.y)
			city._update_tiles(true)
			await get_tree().process_frame
			city._update_tiles(true)
			# tepadan pastga, ekran tepasi = -z (shimol)
			cam.global_transform = Transform3D(Basis(Vector3(1, 0, 0), -PI / 2.0), Vector3(c.x, 300.0, c.y))
			for k in 4:
				await RenderingServer.frame_post_draw
			var img := vp.get_texture().get_image()
			img.save_png("/tmp/roaddiff/shot_%d_%d.png" % [i, j])
			print("ROADDIFF shot %d,%d centre %.0f,%.0f" % [i, j, c.x, c.y])
	print("ROADDIFF DONE")
	get_tree().quit()
