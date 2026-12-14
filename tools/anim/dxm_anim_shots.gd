extends RefCounted
## Pasport (DXM) bosqichlarida o'yinchi animatsiyalari: har bosqichdan 3 kadr (yon kamera).
## xvfb-run godot --path . -- --animshots   (natija: ANIMSHOT_DIR yoki /tmp/animshots)

static func run(m) -> void:
	var out := OS.get_environment("ANIMSHOT_DIR")
	if out == "":
		out = "/tmp/animshots"
	DirAccess.make_dir_recursive_absolute(out)
	var it = m.interiors
	m.force_new_start = true
	m.start_game(2, true)
	m.force_new_start = false
	it.no_auto_enter = true
	it.place_entrances(true)
	m.state.hour = 11.0
	m.state.money = 3000000
	m._update_env(true)
	m._place_on_foot(m.city.poi_nodes.get("dxm", Vector3.ZERO) + Vector3(2, 0.3, 0))
	it.enter("dxm")
	await m.get_tree().create_timer(1.0).timeout
	var f = m.foot
	var d: float = it.ROOMS["dxm"]["d"]
	var x3: float = it._win_x(2)
	var frames := []
	it._layer.visible = false   # panellar kadrni to'smasin
	if "visible" in m.hud:
		m.hud.visible = false
	var shoot := func(tag: String, times: Array, side := true) -> void:
		for k in times.size():
			await m.get_tree().create_timer(float(times[k])).timeout
			m.free_cam = true
			var p: Vector3 = f.global_position
			var fw := Vector3(sin(f.facing), 0, cos(f.facing))
			var rt := fw.cross(Vector3.UP)
			m.cam.global_position = p + (rt * 1.9 + fw * 0.6 if side else fw * 1.6 + rt * 0.5) + Vector3(0, 1.45, 0)
			m.cam.look_at(p + Vector3(0, 1.1, 0) + fw * 0.25, Vector3.UP)
			m.cam.reset_physics_interpolation()
			await m.get_tree().process_frame
			await m.get_tree().process_frame
			var fn := "%s/%s_%d.png" % [out, tag, k]
			await m._shot(fn)
			frames.append(fn)
			print("ANIMSHOT ", fn, " anim=", (f.model.get_meta("ap") as AnimationPlayer).current_animation)
	# 1) terminal: tugma, chipta
	m._place_on_foot(it.origin + Vector3(3.7, 0.3, 3.5))
	f.facing = atan2(0.8, -0.3)
	f.model.rotation.y = f.facing
	it.take_ticket()
	await shoot.call("1_chipta", [0.5, 1.0, 1.4])
	# 2) kutish (tabloga qarash)
	await shoot.call("2_kutish", [0.5, 2.5, 2.0])
	for i in 10:
		if it.dx["stage"] != "wait":
			break
		it._next_call()
	# 3) salom
	it._win_cb()
	await shoot.call("3_salom", [0.5, 0.6, 0.7])
	m._flush_dialog()
	# 4) anketa (yozish) va topshirish
	it.open_form()
	await shoot.call("4_anketa", [0.6, 0.8])
	it._close_panel()
	it.submit_form({"fam": "Karimov", "ism": "Sardor", "ota": "Akmal o'g'li", "day": 14, "mon": 3, "year": 2001, "sex": 0, "place": 0})
	await shoot.call("5_hujjat", [0.5, 0.5, 0.6])
	m._flush_dialog()
	# 6) karta bilan to'lov
	m._press_inter("Bank")
	await shoot.call("6_karta", [0.4, 0.4, 0.5])
	m._flush_dialog()
	# 7) surat pozasi (old tomondan)
	it.dx["tries"] = 1
	it.take_photo()
	await m.get_tree().create_timer(1.2).timeout
	await m._shot("%s/7_surat.png" % out)
	await m.get_tree().create_timer(3.5).timeout
	# 8) barmoq izi
	it._at_counter(x3 + 0.2)
	it._pact("O_Finger", 5.0)
	await shoot.call("8_barmoq", [0.4, 0.5, 0.8])
	it.finger_done()
	m._flush_dialog()
	# 9) imzo
	await shoot.call("9_imzo", [0.6, 0.8])
	m._press_inter("Imzolash")
	await m.get_tree().create_timer(0.4).timeout
	# 10) kartani olish
	it.dx["stage"] = "take"
	it._id_panel()
	m._press_inter("Kartani olish")
	m._flush_dialog()
	await shoot.call("10_kartani_olish", [0.5, 0.6, 0.8, 1.4, 1.0])
	m.free_cam = false
	print("ANIMSHOT DONE ", frames.size(), " passport=", m.state.passport)
