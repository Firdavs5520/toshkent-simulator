extends Node
## Kirish sahnasini (main._map_only_opening) Esc bilan o'tkazib yuborish sinovi: o'yin qotib qolmasligi kerak.
## Run: <exe yoki godot --path .> -- --maponly --openingskip=SEC   (SEC<0: Esc bosilmaydi, sahna o'zi tugaydi)
## SEC=0.5 -> qora pre-roll ichida, SEC=5 -> parvoz paytida. "OPENSKIP ok/FAIL", FAIL da chiqish kodi 1.

func run(main, sec: float) -> void:
	main.start_game(3, true)
	main._map_only_opening()
	if not main.opening_active:
		print("OPENSKIP FAIL opening did not start")
		get_tree().quit(1)
		return
	var t0 := Time.get_ticks_msec()
	if sec >= 0.0:
		await get_tree().create_timer(sec).timeout
		var e := InputEventKey.new()
		e.keycode = KEY_ESCAPE
		e.pressed = true
		Input.parse_input_event(e)
	while main.opening_active and Time.get_ticks_msec() - t0 < 120000:
		await get_tree().process_frame
	await get_tree().create_timer(3.0).timeout       # fade + letterbox tweenlari tugashi uchun
	var c = main.cinema
	var fade_a: float = c.fade.color.a
	var bar: float = c.bars[0].offset_bottom
	var ok: bool = not main.opening_active and not c.active and main.mapcam.flying and fade_a < 0.05 and bar < 1.0
	print("OPENSKIP %s sec=%.1f active=%s cinema=%s flying=%s fade=%.2f bar=%.0f real=%.1f s" % ["ok" if ok else "FAIL",
		sec, main.opening_active, c.active, main.mapcam.flying, fade_a, bar, (Time.get_ticks_msec() - t0) / 1000.0])
	get_tree().quit(0 if ok else 1)
