extends Node
## Faqat xarita rejimida ko'cha hayoti (vauv 13-16) Hazrati Imom atrofida: odamlar, mashinalar.
## Run: godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility -- --osm --maponly --lifeshots
## -> /tmp/life/NN_<nom>.png, "LIFE peds=N near=N float=N cars=N"

var CAMS := [["maydon", Vector3(3290, 1.7, 2908), Vector3(3218, 6, 2928)],
	["katta_maydon", Vector3(3430, 1.7, 2895), Vector3(3330, 1.5, 2935)],
	["kocha", Vector3(3330, 4.0, 2960), Vector3(3290, 1.5, 2900)],
	["havo", Vector3(3360, 30, 2990), Vector3(3260, 0, 2920)]]

func _wait(ms: int) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		await get_tree().process_frame

func run(main) -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/life")
	main.start_game(3, true)
	main.state.hour = 17.6
	var pl = main.plaza_life
	if pl != null:
		for n in pl.get_children():
			if (n as Node3D).has_meta("ap") and pl.people.all(func(q): return q["node"] != n):   # o'tirgan keksa
				var sp: Vector3 = (n as Node3D).position
				var f := Vector3(sin(n.rotation.y), 0, cos(n.rotation.y))
				CAMS.insert(2, ["keksa", sp + f * 3.2 + Vector3(0.8, 1.4 - Terrain.h(sp.x, sp.z) - 0.0, 0) , sp + Vector3(0, 0.9 - Terrain.h(sp.x, sp.z), 0)])
				break
		print("PLAZA people=%d children=%d" % [pl.people.size(), pl.get_child_count()])
	for i in CAMS.size():
		var c: Array = CAMS[i]
		var p: Vector3 = c[1]
		p.y += Terrain.h(p.x, p.z)
		var l: Vector3 = c[2]
		l.y += Terrain.h(l.x, l.z)
		main.mapcam.flying = false
		main.cam.global_position = p
		main.foot.position = Vector3(p.x, Terrain.h(p.x, p.z) + 0.3, p.z)
		main.city.set_focus(p)
		await _wait(20000 if i == 0 else 8000)
		main.cam.global_position = p
		main.cam.look_at(l, Vector3.UP)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/life/%02d_%s.png" % [i, c[0]])
	if pl != null:
		for q in pl.people:
			if q["st"] == "walk":
				var n: Node3D = q["node"]
				var f := Vector3(sin(n.rotation.y), 0, cos(n.rotation.y))
				var side := f.cross(Vector3.UP)
				for k in 2:
					main.cam.global_position = n.global_position + side * 3.5 + f * 1.5 + Vector3(0, 1.3, 0)
					main.cam.look_at(n.global_position + Vector3(0, 0.9, 0), Vector3.UP)
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png("/tmp/life/9%d_yuruvchi.png" % k)
					await _wait(400)
				break
	# tandir tutuni (vauv 16) va yaqin yo'ldagi mashina (vauv 15)
	var extra: Array = []
	var kit = main.city.kit
	var bt := Vector2.INF
	for q: Vector2 in kit.tandirs:
		if (int(q.x * 7.0 + q.y * 13.0) & 1) == 0 and q.distance_to(Vector2(3220, 2926)) < bt.distance_to(Vector2(3220, 2926)):
			bt = q
	if bt != Vector2.INF:
		extra.append(["tandir", Vector3(bt.x + 16, 20.0, bt.y + 16), Vector3(bt.x, 3.0, bt.y)])
	var bc: Node3D = null
	for c in main.traffic.cars:
		var cn: Node3D = c["node"] if c is Dictionary else c
		if cn != null and (bc == null or cn.global_position.distance_to(Vector3(3220, 33, 2926)) < bc.global_position.distance_to(Vector3(3220, 33, 2926))):
			bc = cn
	if bc != null:
		var cf := -bc.global_basis.z
		var sd := cf.cross(Vector3.UP)
		var cp: Vector3 = bc.global_position + sd * 9.0 + cf * 9.0
		cp.y = Terrain.h(cp.x, cp.z) + 1.7
		extra.append(["mashina", cp, bc.global_position + Vector3(0, 0.8, 0)])
		print("LIFE car near HI at ", bc.global_position, " name=", bc.name)
	for i in extra.size():
		var c: Array = extra[i]
		var p: Vector3 = c[1]
		p.y += Terrain.h(p.x, p.z) if c[0] == "tandir" else 0.0
		var l: Vector3 = c[2]
		l.y += Terrain.h(l.x, l.z) if c[0] == "tandir" else 0.0
		main.cam.global_position = p
		main.city.set_focus(p)
		await _wait(6000)
		main.cam.global_position = p
		main.cam.look_at(l, Vector3.UP)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/life/%02d_%s.png" % [10 + i, c[0]])
	# yomg'ir (vauv 21): soyabonlar
	main.weather.set_weather("Yomg'ir")
	var rc: Array = CAMS[0]
	var rp: Vector3 = rc[1] + Vector3(0, Terrain.h(rc[1].x, rc[1].z), 0)
	main.cam.global_position = rp
	await _wait(8000)
	main.cam.global_position = rp
	main.cam.look_at(rc[2] + Vector3(0, Terrain.h(rc[2].x, rc[2].z), 0), Vector3.UP)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/life/%02d_yomgir.png" % CAMS.size())
	main.weather.set_weather("Ochiq")
	var near := 0
	var flo := 0
	for pd in main.peds.peds:
		var n: Node3D = pd["node"]
		if not n.visible:
			continue
		var q := n.global_position
		if q.distance_to(main.cam.global_position) < 120.0:
			near += 1
		if absf(q.y - Terrain.h(q.x, q.z)) > 0.6:
			flo += 1
	var cars: int = main.traffic.cars.size() if "cars" in main.traffic else -1
	print("LIFE peds=%d near=%d float=%d cars=%d" % [main.peds.peds.size(), near, flo, cars])
