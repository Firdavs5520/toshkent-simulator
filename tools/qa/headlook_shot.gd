extends Node
## Qahramon diqqatgohga qaraydi (vauv 20): Hazrati Imom oldida, masjid chap-oldinda. Bosh burilishi o'chiq va yoqiq.
## Run: godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility -- --osm --maponly --headlookshot
## -> /tmp/headlook_off.png, /tmp/headlook_on.png, "HEADLOOK poi=N aim=..."

func _wait(ms: int) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		await get_tree().process_frame

func run(main) -> void:
	main.start_game(3, true)
	var ob: Array = main.city.landmarks.obbs.get("hazrati_imom", [])
	var C := Vector3(float(ob[0]), 0.0, float(ob[1]))
	var f := Vector3(0.955, 0.0, -0.293)
	var p := C + f * 42.0
	p.y = Terrain.h(p.x, p.z) + 0.3
	main.mapcam.flying = false
	main._place_on_foot(p)
	main.free_cam = true
	var dir := Vector3(-0.72, 0.0, -0.69).normalized()          # shimoli-g'arb: masjid chapda ~45 gradus
	var m: Node3D = main.foot.model
	var hl: HeadLook = m.find_child("HeadLook", true, false)
	for on in [false, true]:
		hl.enabled = on
		await _wait(3000)
		main.foot.facing = atan2(dir.x, dir.z)
		await _wait(4000)
		var head: Vector3 = main.foot.global_position + Vector3(0, 1.62, 0)
		main.cam.global_position = head + dir * 2.4 + dir.cross(Vector3.UP) * 0.9 + Vector3(0, 0.15, 0)
		main.cam.look_at(head, Vector3.UP)
		main.cam.fov = 45.0
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/headlook_%s.png" % ("on" if on else "off"))
	print("HEADLOOK poi=%d aim=%s w=%.2f" % [HeadLook.poi.size(), hl._aim, hl._w])
