extends Control
const SpikeLog = preload("res://scripts/spike_log.gd")
## O'yin ekrani (tasdiqlangan "Interfeys" yo'nalishi, 136-148):
## chap pastda doira mini-xarita va sog'liq/ochlik/kuch halqalari, o'ng tepada pul, soat, ob-havo va yulduzlar,
## o'ng pastda spidometr, chap tepada vazifa. Shishasimon panellar, 0.2 s animatsiyalar,
## harakatsiz turganda HUD xiralashadi.

const UI = preload("res://scripts/ui_kit.gd")
const MiniMap = preload("res://scripts/minimap.gd")
const Lang = preload("res://scripts/lang.gd")

## Doira atrofidagi halqalar: sog'liq (mashina yoki o'yinchi), ovqat, kuch.
class Rings extends Control:
	var vals := [1.0, 1.0, 1.0]
	const COLS := [Color(0.35, 1.0, 0.45), Color(0.95, 0.65, 0.2), Color(0.35, 0.8, 1.0)]
	const COLS_CB := [Color(1, 1, 1), Color(1.0, 0.85, 0.1), Color(0.2, 0.5, 1.0)]
	var colorblind := false
	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) / 2.0 - 4.0
		draw_circle(c, r + 2.0, Color(0.02, 0.05, 0.09, 0.75))
		for i in 3:
			var a0 := PI * 0.5 + i * TAU / 3.0 + 0.08
			var span := TAU / 3.0 - 0.16
			draw_arc(c, r - 3.0, a0, a0 + span, 32, Color(1, 1, 1, 0.12), 5.0, true)
			var v: float = clampf(vals[i], 0.0, 1.0)
			var cols: Array = COLS_CB if colorblind else COLS
			var col: Color = cols[i] if v > 0.2 else Color(1, 0.35, 0.3)
			if v > 0.0:
				draw_arc(c, r - 3.0, a0, a0 + span * v, 32, col, 5.0, true)

## Spidometr: yoy, raqamlar, strelka, yoqilg'i chizig'i.
class Speedo extends Control:
	var kmh := 0.0
	var maxk := 180.0
	var fuel := 1.0
	var gear := "D"
	func _draw() -> void:
		var c := Vector2(size.x / 2.0, size.y * 0.58)
		var r := minf(size.x, size.y) * 0.45
		draw_circle(c, r + 10.0, Color(0.02, 0.05, 0.09, 0.72))
		var a0 := PI * 0.75
		var a1 := PI * 2.25
		draw_arc(c, r, a0, a1, 64, Color(1, 1, 1, 0.15), 6.0, true)
		var t := clampf(kmh / maxk, 0.0, 1.0)
		var col := Color(0.35, 1.0, 0.45).lerp(Color(1, 0.35, 0.25), clampf((t - 0.6) / 0.4, 0.0, 1.0))
		draw_arc(c, r, a0, a0 + (a1 - a0) * t, 64, col, 6.0, true)
		var f := ThemeDB.fallback_font
		for k in range(0, int(maxk) + 1, 20):
			var a := a0 + (a1 - a0) * k / maxk
			var d := Vector2(cos(a), sin(a))
			draw_line(c + d * (r - 10.0), c + d * (r - 3.0), Color(1, 1, 1, 0.6), 2.0, true)
			if k % 40 == 0:
				var s := str(k)
				draw_string(f, c + d * (r - 28.0) - Vector2(20, -5), s, HORIZONTAL_ALIGNMENT_CENTER, 40, 13, Color(1, 1, 1, 0.75))
		var na := a0 + (a1 - a0) * t
		draw_line(c, c + Vector2(cos(na), sin(na)) * (r - 14.0), Color(1, 0.4, 0.3), 3.0, true)
		draw_circle(c, 6.0, Color(0.9, 0.9, 0.9))
		draw_string(f, c + Vector2(-60, 40), str(int(round(kmh))), HORIZONTAL_ALIGNMENT_CENTER, 120, 34, Color.WHITE)
		draw_string(f, c + Vector2(-60, 60), "km/soat  " + gear, HORIZONTAL_ALIGNMENT_CENTER, 120, 13, Color(0.7, 0.8, 0.9))
		# yoqilg'i
		var fw := r * 1.2
		var fp := Vector2(c.x - fw / 2.0, size.y - 10.0)
		draw_rect(Rect2(fp, Vector2(fw, 5)), Color(1, 1, 1, 0.15))
		draw_rect(Rect2(fp, Vector2(fw * clampf(fuel, 0.0, 1.0), 5)), Color(0.95, 0.75, 0.2) if fuel > 0.15 else Color(1, 0.35, 0.3))

var main
var money_l: Label
var task_l: Label
var where_l: Label
var hint_l: Label
var talk_box: PanelContainer
var talk_who: Label
var talk_l: Label
var _talk_t := 0.0
var nav_l: Label
var car_l: Label
var stars_l: Label
var clock_l: Label
var toast_l: Label
var prompt_l: Label
var prison_l: Label
var fps_l: Label
var help_l: Label
var _fast_t := 0.0
var map: Control
var bigmap: Control
var rings: Rings
var speedo: Speedo
var task_panel: PanelContainer
var right_box: VBoxContainer
var map_box: Control
var toast_t := 0.0
var _hint_t := 0.0
var _idle_t := 0.0
var _fade := 1.0
var _last_money := 0
var _money_flash := 0.0

func setup(m, city) -> void:
	main = m
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# chap tepa: vazifa (145)
	task_panel = UI.panel()
	task_panel.position = Vector2(20, 20)
	task_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(task_panel)
	var vb := VBoxContainer.new()
	task_panel.add_child(vb)
	task_l = UI.lbl("", 18)
	task_l.custom_minimum_size.x = 400
	task_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nav_l = UI.lbl("", 20, UI.CYAN)
	where_l = UI.lbl("", 14, Color(0.7, 0.85, 0.95))
	for l in [task_l, nav_l, where_l]:
		vb.add_child(l)
	# o'ng tepa: pul, soat, ob-havo, yulduzlar (142, 143)
	right_box = VBoxContainer.new()
	right_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	right_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.anchor(right_box, 1, 0, 1, 0, -520, 16, -24, 200)
	add_child(right_box)
	money_l = UI.lbl("", 34, UI.GOLD)
	clock_l = UI.lbl("", 17, Color(0.88, 0.92, 0.96))
	stars_l = UI.lbl("", 32, Color(1, 0.85, 0.2))
	for l in [money_l, clock_l, stars_l]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		right_box.add_child(l)
	# chap past: doira mini-xarita va halqalar (141)
	map_box = Control.new()
	map_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.anchor(map_box, 0, 1, 0, 1, 18, -270, 270, -18)
	add_child(map_box)
	rings = Rings.new()
	rings.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rings.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_box.add_child(rings)
	var clip := Panel.new()
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color.WHITE
	cs.set_corner_radius_all(200)
	clip.add_theme_stylebox_override("panel", cs)
	clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip.offset_left = 14
	clip.offset_top = 14
	clip.offset_right = -14
	clip.offset_bottom = -14
	map_box.add_child(clip)
	map = MiniMap.new()
	map.city = city
	map.main = m
	map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(map)
	# o'ng past: spidometr (144)
	speedo = Speedo.new()
	speedo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.anchor(speedo, 1, 1, 1, 1, -250, -250, -20, -14)
	add_child(speedo)
	car_l = UI.lbl("", 15, Color(0.8, 0.85, 0.9))
	car_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UI.anchor(car_l, 1, 1, 1, 1, -560, -62, -262, -16)
	add_child(car_l)
	# markaz: maslahat, tugma, xabar, qamoq
	hint_l = UI.lbl("", 24, Color.WHITE)
	hint_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.anchor(hint_l, 0, 1, 1, 1, 300, -200, -300, -164)
	add_child(hint_l)
	# atrofdagi gaplar: o'yinchi ustida emas, pastki markazdagi alohida yo'lakda
	talk_box = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.05, 0.08, 0.62)
	sb.set_corner_radius_all(14)
	sb.border_width_left = 4
	sb.border_color = UI.GOLD
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	talk_box.add_theme_stylebox_override("panel", sb)
	talk_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	talk_box.modulate.a = 0.0
	UI.anchor(talk_box, 0.5, 1, 0.5, 1, -380, -262, 380, -214)
	talk_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	talk_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(talk_box)
	var thb := HBoxContainer.new()
	thb.add_theme_constant_override("separation", 10)
	thb.alignment = BoxContainer.ALIGNMENT_CENTER
	talk_box.add_child(thb)
	talk_who = UI.lbl("", 17, UI.GOLD, false)
	talk_who.add_theme_font_override("font", UI.body_font(800))
	thb.add_child(talk_who)
	talk_l = UI.lbl("", 19, Color(0.95, 0.95, 0.92), false)
	thb.add_child(talk_l)
	prompt_l = UI.lbl("", 22, UI.NEON)
	prompt_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.anchor(prompt_l, 0, 1, 1, 1, 300, -160, -300, -128)
	add_child(prompt_l)
	toast_l = UI.lbl("", 26, UI.NEON)
	toast_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI.anchor(toast_l, 0, 0, 1, 0, 440, 150, -440, 240)
	add_child(toast_l)
	prison_l = UI.lbl("", 40, Color(1, 0.6, 0.5))
	prison_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.anchor(prison_l, 0, 0.5, 1, 0.5, 100, -160, -100, -100)
	add_child(prison_l)
	fps_l = UI.lbl("", 14, Color(0.6, 1.0, 0.6))
	UI.anchor(fps_l, 0.5, 0, 0.5, 0, -60, 6, 60, 26)
	fps_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(fps_l)
	# tugmalar (200): pastda, kichik, birinchi daqiqalarda ko'rinadi
	help_l = UI.lbl("", 13, Color(0.85, 0.88, 0.9))
	help_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.anchor(help_l, 0, 1, 1, 1, 300, -34, -300, -10)
	add_child(help_l)
	bigmap = MiniMap.new()
	bigmap.city = city
	bigmap.main = m
	bigmap.big = true
	bigmap.clip_contents = true
	UI.anchor(bigmap, 0, 0, 1, 1, 60, 40, -60, -40)
	bigmap.visible = false
	add_child(bigmap)

func toggle_bigmap() -> bool:
	bigmap.visible = not bigmap.visible
	if bigmap.visible:
		var p: Vector3 = main.player_pos()
		bigmap.pan = Vector2(p.x, p.z)
		bigmap.zoom = 1.0
		bigmap.modulate.a = 0.0
		create_tween().tween_property(bigmap, "modulate:a", 1.0, 0.2)
	return bigmap.visible

func toast(t: String, color := UI.NEON) -> void:
	toast_l.text = t
	toast_l.add_theme_color_override("font_color", color)
	toast_t = 3.5
	_idle_t = 0.0

func set_hint(t: String) -> void:
	hint_l.text = t
	_hint_t = 0.5

## Yaqindagi odamning gapi: pastki "gap yo'lagi"da, kim gapirgani bilan. Bir vaqtda bitta.
func overhear(who: String, text: String, dur := 3.6) -> bool:
	if _talk_t > dur - 1.4:   # oldingi gap endi boshlangan bo'lsa, ustiga yozmaymiz
		return false
	talk_who.text = who.to_upper()
	talk_l.text = "«" + text + "»"
	_talk_t = dur
	return true

func set_prompt(t: String) -> void:
	prompt_l.text = t

func _key(a: String) -> String:
	return main.settings.key_name(a)

func refresh() -> void:
	var st = main.state
	var hs: Dictionary = main.settings.data
	if st.money != _last_money:
		_money_flash = 1.0
		_last_money = st.money
	money_l.text = UI.fmt(st.money) + " " + Lang.t("so'm")
	var jt: String = main.jobs.task_text()
	task_l.text = jt if jt != "" else main.free_task_text()
	where_l.text = main.where_text()
	var w: int = main.police.wanted
	stars_l.text = "★".repeat(w) + "☆".repeat(5 - w) if w > 0 else ""
	var h := int(st.hour)
	var mi := int((st.hour - h) * 60.0)
	clock_l.text = "%d-kun  %02d:%02d  ·  %s" % [st.day, h, mi, Lang.t(main.weather.weather)]
	var in_car: bool = main.mode == "car"
	speedo.visible = in_car and hs.get("hud_speedo", true)
	if in_car:
		var kmh: float = absf(main.car.v) * 3.6
		speedo.kmh = kmh
		speedo.maxk = maxf(160.0, ceilf(float(main.car.spec["max"]) * 3.6 / 20.0) * 20.0)
		speedo.fuel = main.cur_fuel() / float(main.car.spec["tank"])
		speedo.gear = "R" if main.car.v < -0.5 else ("N" if absf(main.car.v) < 0.5 else "D")
		speedo.queue_redraw()
		car_l.text = "%s · %s%s\n%s %d%%   ·   Radio: %s" % [main.car.spec["name"], main.car.spec["kind"], "  ·  SHINA!" if st.flat else "",
			Lang.t("Holati"), int(main.cur_health()), main.radio.STATIONS[main.radio.station]]
		rings.vals[0] = main.cur_health() / 100.0
	else:
		car_l.text = Lang.t("Piyoda") + ("  ·  kasal" if int(st.sick) > 0 else "")
		rings.vals[0] = 1.0 - 0.3 * float(st.sick)
	rings.vals[1] = float(st.hunger) / 100.0
	rings.vals[2] = float(st.energy) / 100.0
	rings.colorblind = hs.get("colorblind", false)
	rings.queue_redraw()
	map_box.visible = hs.get("hud_map", true)
	nav_l.text = main.nav_text()
	prison_l.text = "%s: %d s" % [Lang.t("Qamoqxonada"), int(main.in_prison)] if main.in_prison > 0.0 else ""
	fps_l.text = ("%d FPS" % Engine.get_frames_per_second()) if hs.get("show_fps", false) else ""
	help_l.text = "%s telefon   %s xarita   %s mashina   %s harakat   %s kamera   %s radio   %s menyu" % [
		_key("phone"), _key("map"), _key("enter_car"), _key("interact"), _key("camera"), _key("radio"), _key("menu")] if hs.get("hud_help", true) and int(main.state.tut) < 5 else ""

func _process(delta: float) -> void:
	SpikeLog.begin("hud:p")
	_sl_process(delta)
	SpikeLog.end()

func _sl_process(delta: float) -> void:
	if toast_t > 0.0:
		toast_t -= delta
		toast_l.modulate.a = clampf(toast_t, 0.0, 1.0)
	if _talk_t > 0.0:
		_talk_t -= delta
	var talk_dlg := false
	if main and main.menus:
		talk_dlg = main.menus.any_open() or not main.running or (main.story != null and main.story.dialog_open)
	var ta := 0.0 if talk_dlg else clampf(minf(_talk_t / 0.4, (3.6 - _talk_t) / 0.2), 0.0, 1.0)
	talk_box.modulate.a = ta
	talk_box.visible = ta > 0.01
	if _hint_t > 0.0:
		_hint_t -= delta
		if _hint_t <= 0.0:
			hint_l.text = ""
	if main and main.menus:
		var dlg: bool = main.menus.any_open() or not main.running or (main.story != null and main.story.dialog_open)
		prison_l.visible = not dlg
		toast_l.visible = not dlg
		prompt_l.visible = not dlg
	if main and main.running:
		refresh()
		# HUD xiralashishi (147): uzoq harakatsiz yurganda vazifa paneli xiralashadi
		var moving: bool = absf(main.player_speed()) > 0.5
		_idle_t = 0.0 if not moving or main.police.wanted > 0 else _idle_t + delta
		# minimal HUD: tez haydaganda ham vazifa paneli 4 soniyadan keyin xiralashadi
		_fast_t = _fast_t + delta if absf(main.player_speed()) > 9.0 else 0.0
		var want := 0.45 if (_idle_t > 12.0 or _fast_t > 4.0) and main.settings.data.get("hud_fade", true) else 1.0
		_fade = move_toward(_fade, want, delta * 2.0)
		task_panel.modulate.a = _fade
		help_l.modulate.a = _fade * 0.8
		_money_flash = maxf(0.0, _money_flash - delta * 2.0)
		money_l.scale = Vector2.ONE * (1.0 + 0.08 * _money_flash)
		money_l.pivot_offset = money_l.size
