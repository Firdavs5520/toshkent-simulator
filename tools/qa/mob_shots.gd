extends RefCounted
## Mobil-birinchi UI namunasi suratlari: bosh menyu (eski va yangi) va piyoda HUD, telefon (19.5:9, 20:9) va
## iPad (4:3) nisbatlarida, eng yuqori grafikada. Sensorli tugmalar ko'rinsin: --touch bilan ishga tushiring.
## xvfb-run -s "-screen 0 2400x1536x24" godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility -- --mobshots --osm --touch
## Natija: MOBSHOT_DIR yoki /tmp/mobshots

const SIZES := [["telefon_19.5x9", Vector2i(2340, 1080), "1"], ["telefon_20x9", Vector2i(2400, 1080), "1"], ["ipad_4x3", Vector2i(2048, 1536), ""], ["tv_16x9", Vector2i(1920, 1080), ""]]

static func _wait(m, ms: int) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		await m.get_tree().process_frame

static func _size(m, s: Array) -> void:
	OS.set_environment("SAFE_NOTCH", String(s[2]))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	m.get_window().size = s[1]
	DisplayServer.window_set_size(s[1])
	await _wait(m, 1500)
	for st in m.get_tree().root.find_children("*", "Control", true, false):
		if st.has_method("fit") and st.has_method("pin"):
			st.fit()

static func run(m) -> void:
	var out := OS.get_environment("MOBSHOT_DIR")
	if out == "":
		out = "/tmp/mobshots"
	DirAccess.make_dir_recursive_absolute(out)
	var only := OS.get_environment("MOB_ONLY")   # "menu" / "hud" / bo'sh = hammasi
	await _wait(m, 3000)
	m.force_new_start = true
	m.start_game(3, true)
	m.force_new_start = false
	await _wait(m, 4000)
	if m.cinema != null and m.cinema.active and m.cinema.has_method("stop"):
		m.cinema.stop()
	m.state.hour = m.golden_evening_hour() - 0.4
	m._update_env(true)
	m.state.tut = 5
	var nh = m.hud.neo
	if nh != null and "demo_prompt" in nh and OS.get_environment("MOB_DEMO") == "1":
		nh.demo_prompt = "E: Choyxonaga kirish"
		nh.demo_task = "Choyxonada Botir akani toping"
	m.hud.toast("Onam: Bolam, kelayotganda non olib kel", Color.WHITE)
	await _wait(m, 2500)
	for s in SIZES:
		await _size(m, s)
		var pad = m.hud.neo.pad if m.hud.neo != null and "pad" in m.hud.neo else null
		if pad != null:
			# joystik bosilgan holat: barmoq chapda, biroz oldinga-o'ngga
			pad._stick_id = 7
			pad._stick_c = pad._rest
			pad._stick_p = pad._rest + Vector2(46, -78)
			pad.queue_redraw()
		await _wait(m, 1500)
		await m._shot("%s/hud_keyin_%s.png" % [out, s[0]])
		print("MOBSHOT hud ", s[0])
		if pad != null:
			pad._stick_id = -99
			pad._stick_p = pad._stick_c
			pad.queue_redraw()
	if only != "hud":
		m.to_main_menu()
		await _wait(m, 20000)   # menyu parvozi atrofidagi shahar yuklansin
		for look in ([[false, "oldin"], [true, "keyin"]] if OS.get_environment("MOB_OLD") == "1" else [[true, "keyin"]]):
			m.settings.data["ui_mob"] = look[0]
			m.menus._show("main", false)
			await _wait(m, 4000)
			for s in SIZES:
				await _size(m, s)
				m.menus._show("main", false)   # menyu o'lchamga qarab quriladi (telefon/planshet)
				await _wait(m, 3000)
				# bulutda o'yin vaqti juda sekin: kirish animatsiyasining oxirgi holatini darhol qo'yamiz
				if m.menus.panel_node != null:
					for c in m.menus.panel_node.find_children("*", "Control", true, false):
						if c.modulate.a < 1.0:
							c.modulate.a = 1.0
				await _wait(m, 800)
				await m._shot("%s/menyu_%s_%s.png" % [out, look[1], s[0]])
				print("MOBSHOT menyu ", look[1], " ", s[0])
		m.settings.data["ui_mob"] = true
