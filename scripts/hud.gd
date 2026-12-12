extends Control
## O'yin davomidagi ekran: pul, vazifa, navigator, tezlik, yoqilg'i, yulduzlar, vaqt, xabarlar.

const UI = preload("res://scripts/ui_kit.gd")
const MiniMap = preload("res://scripts/minimap.gd")
const Lang = preload("res://scripts/lang.gd")

var main
var money_l: Label
var task_l: Label
var where_l: Label
var hint_l: Label
var nav_l: Label
var speed_l: Label
var car_l: Label
var gauges_l: Label
var stars_l: Label
var clock_l: Label
var toast_l: Label
var prompt_l: Label
var prison_l: Label
var needs_l: Label
var hunger_bar: ProgressBar
var energy_bar: ProgressBar
var fps_l: Label
var map: Control
var bigmap: Control
var toast_t := 0.0
var _hint_t := 0.0

func setup(m, city) -> void:
	main = m
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var info := UI.panel()
	info.position = Vector2(20, 20)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(info)
	var vb := VBoxContainer.new()
	info.add_child(vb)
	money_l = UI.lbl("", 32, UI.GOLD)
	task_l = UI.lbl("", 19)
	task_l.custom_minimum_size.x = 420
	task_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nav_l = UI.lbl("", 22, UI.CYAN)
	where_l = UI.lbl("", 15, Color(0.7, 0.85, 0.95))
	needs_l = UI.lbl("", 15, Color(0.85, 0.9, 0.95))
	var nb := HBoxContainer.new()
	nb.add_theme_constant_override("separation", 10)
	hunger_bar = _need_bar(Color(0.95, 0.65, 0.2))
	energy_bar = _need_bar(Color(0.35, 0.8, 1.0))
	nb.add_child(hunger_bar)
	nb.add_child(energy_bar)
	for l in [money_l, needs_l, nb, task_l, nav_l, where_l]:
		vb.add_child(l)
	fps_l = UI.lbl("", 14, Color(0.6, 1.0, 0.6))
	UI.anchor(fps_l, 0.5, 0, 0.5, 0, -60, 6, 60, 26)
	fps_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(fps_l)
	map = MiniMap.new()
	map.city = city
	map.main = m
	map.clip_contents = true
	UI.anchor(map, 1, 0, 1, 0, -290, 20, -20, 290)
	add_child(map)
	clock_l = UI.lbl("", 18)
	clock_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UI.anchor(clock_l, 1, 0, 1, 0, -420, 296, -20, 350)
	add_child(clock_l)
	stars_l = UI.lbl("", 34, Color(1, 0.85, 0.2))
	stars_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UI.anchor(stars_l, 1, 0, 1, 0, -300, 350, -20, 400)
	add_child(stars_l)
	var sp := VBoxContainer.new()
	UI.anchor(sp, 0.5, 1, 0.5, 1, -220, -150, 220, -16)
	sp.alignment = BoxContainer.ALIGNMENT_END
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sp)
	speed_l = UI.lbl("", 54)
	car_l = UI.lbl("", 17, Color(0.8, 0.85, 0.9))
	gauges_l = UI.lbl("", 16, Color(0.85, 0.9, 0.95))
	for l in [speed_l, car_l, gauges_l]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sp.add_child(l)
	hint_l = UI.lbl("", 26, Color.WHITE)
	hint_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.anchor(hint_l, 0, 1, 1, 1, 100, -230, -100, -190)
	add_child(hint_l)
	prompt_l = UI.lbl("", 22, UI.NEON)
	prompt_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.anchor(prompt_l, 0, 1, 1, 1, 100, -190, -100, -158)
	add_child(prompt_l)
	toast_l = UI.lbl("", 28, UI.NEON)
	toast_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI.anchor(toast_l, 0, 0, 1, 0, 420, 200, -320, 290)
	add_child(toast_l)
	prison_l = UI.lbl("", 40, Color(1, 0.6, 0.5))
	prison_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.anchor(prison_l, 0, 0.5, 1, 0.5, 100, -160, -100, -100)
	add_child(prison_l)
	var help := UI.lbl("TAB: telefon   M: xarita   F: mashinaga o'tirish/tushish   E: harakat   V: kamera   Q: radio   Esc: menyu", 14, Color(0.85, 0.88, 0.9))
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI.anchor(help, 0, 1, 0, 1, 20, -96, 420, -14)
	help.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	add_child(help)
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
	return bigmap.visible

func toast(t: String, color := UI.NEON) -> void:
	toast_l.text = t
	toast_l.add_theme_color_override("font_color", color)
	toast_t = 3.5

func set_hint(t: String) -> void:
	hint_l.text = t
	_hint_t = 0.5

func set_prompt(t: String) -> void:
	prompt_l.text = t

func refresh() -> void:
	var st = main.state
	money_l.text = UI.fmt(st.money) + " " + Lang.t("so'm")
	var jt: String = main.jobs.task_text()
	task_l.text = jt if jt != "" else main.free_task_text()
	where_l.text = main.where_text()
	stars_l.text = "★".repeat(main.police.wanted) + "☆".repeat(5 - main.police.wanted) if main.police.wanted > 0 else ""
	var h := int(st.hour)
	var mi := int((st.hour - h) * 60.0)
	clock_l.text = "%d-kun  %02d:%02d  ·  %s  ·  Radio: %s" % [st.day, h, mi, Lang.t(main.weather.weather), main.radio.STATIONS[main.radio.station]]
	if main.mode == "car":
		var kmh: float = absf(main.car.v) * 3.6
		speed_l.text = "%d %s" % [int(round(kmh)), Lang.t("km/soat")]
		car_l.text = String(main.car.spec["name"]) + " · " + String(main.car.spec["kind"])
		var fu: float = main.cur_fuel()
		var tank: float = main.car.spec["tank"]
		gauges_l.text = "%s: %d/%d L   ·   %s: %d%%" % [Lang.t("Yoqilg'i"), int(fu), int(tank), Lang.t("Holati"), int(main.cur_health())]
		gauges_l.add_theme_color_override("font_color", Color(1, 0.45, 0.35) if fu < tank * 0.15 or main.cur_health() < 30.0 else Color(0.85, 0.9, 0.95))
	else:
		speed_l.text = ""
		car_l.text = "Piyoda"
		gauges_l.text = ""
	nav_l.text = main.nav_text()
	var hu: float = float(st.hunger)
	var en: float = float(st.energy)
	needs_l.text = "%s %d%%          %s %d%%" % [Lang.t("Ovqat"), int(hu), Lang.t("Kuch"), int(en)]
	hunger_bar.value = hu
	energy_bar.value = en
	needs_l.add_theme_color_override("font_color", Color(1, 0.55, 0.35) if minf(hu, en) < 20.0 else Color(0.85, 0.9, 0.95))
	fps_l.text = ("%d FPS" % Engine.get_frames_per_second()) if main.settings.data.get("show_fps", false) else ""
	if main.in_prison > 0.0:
		prison_l.text = "%s: %d s" % [Lang.t("Qamoqxonada"), int(main.in_prison)]
	else:
		prison_l.text = ""

func _need_bar(c: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(150, 8)
	b.show_percentage = false
	b.max_value = 100.0
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.12)
	bg.set_corner_radius_all(4)
	var fg := StyleBoxFlat.new()
	fg.bg_color = c
	fg.set_corner_radius_all(4)
	b.add_theme_stylebox_override("background", bg)
	b.add_theme_stylebox_override("fill", fg)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

func _process(delta: float) -> void:
	if toast_t > 0.0:
		toast_t -= delta
		toast_l.modulate.a = clampf(toast_t, 0.0, 1.0)
	if _hint_t > 0.0:
		_hint_t -= delta
		if _hint_t <= 0.0:
			hint_l.text = ""
	if main and main.menus:
		var dlg: bool = main.menus.any_open() or not main.running
		prison_l.visible = not dlg
		toast_l.visible = not dlg
		prompt_l.visible = not dlg
	if main and main.running:
		refresh()
