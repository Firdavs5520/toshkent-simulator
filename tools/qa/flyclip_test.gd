extends Node
## Uchish kamerasi devordan o'tmasligi (vauv 12): Hazrati Imom oldidan binoga qarab W bosib turiladi.
## Run: godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility -- --osm --maponly --flyclip
## -> "FLYCLIP ok/FAIL", /tmp/flyclip.png

func run(main) -> void:
	main.start_game(3, true)
	var ob: Array = main.city.landmarks.obbs.get("hazrati_imom", [])
	var C := Vector3(float(ob[0]), 0.0, float(ob[1]))
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 4000:
		await get_tree().process_frame
	var dir := Vector3(-0.955, 0.0, 0.293)                 # maydondan binoga (g'arbga)
	var start := C - dir * 45.0
	start.y = Terrain.h(start.x, start.z) + 7.0
	var q := PhysicsRayQueryParameters3D.create(start, start + dir * 80.0)
	q.hit_back_faces = false
	var hit: Dictionary = get_viewport().get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		print("FLYCLIP FAIL no wall in front")
		return
	start += dir * (start.distance_to(hit["position"]) - 6.0)   # devordan 6 m: sekin bulut GPU da ham yetib boradi
	var wall := 6.0
	main.cam.global_position = start
	main.mapcam.yaw = atan2(-dir.x, -dir.z)
	main.mapcam.pitch = 0.0
	main.mapcam.speed = 12.0
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_W
	ev.pressed = true
	Input.parse_input_event(ev)
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 12000:
		await get_tree().process_frame
	ev = ev.duplicate()
	ev.pressed = false
	Input.parse_input_event(ev)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/flyclip.png")
	var went: float = (main.cam.global_position - start).dot(dir)
	print("FLYCLIP %s wall=%.1f went=%.1f cam=%s" % ["ok" if went > 4.0 and went < wall - 0.2 else "FAIL", wall, went, main.cam.global_position])
