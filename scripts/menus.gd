extends Control
const SpikeLog = preload("res://scripts/spike_log.gd")
## Menyular: yuklanish ekrani, bosh menyu, saqlash joylari, pauza, sozlamalar,
## yangilanish, telefon va do'konlar (DXM, SIM, avtomaktab, tuning, zapravka, avtosalon, garaj...).

const UI = preload("res://scripts/ui_kit.gd")
const PhoneIcon = preload("res://scripts/phone_icon.gd")
const Lang = preload("res://scripts/lang.gd")
const CarFactory = preload("res://scripts/car_factory.gd")
const CarInspect = preload("res://scripts/car_inspect.gd")
const Humanoid = preload("res://scripts/humanoid.gd")
const GameState = preload("res://scripts/game_state.gd")
const Glass = preload("res://scripts/glass.gd")
const Sound = preload("res://scripts/sound.gd")
const Neo = preload("res://scripts/ui_neo.gd")
const MobUI = preload("res://scripts/mob_ui.gd")
const Creator = preload("res://scripts/creator.gd")
const Hero = preload("res://scripts/hero.gd")

var main
var cur := ""
var stack: Array = []
var panel_node: Control
var loading: Control
var load_bar: ProgressBar
var load_l: Label
var rebinding := ""
var _quiz: Array = []
var _quiz_i := 0
var _upd_l: Label
var _upd_bar: ProgressBar
var _phone_app := ""
var _guess_n := 0
var _guess_tries := 0

const PRICE_PASSPORT := 200000
const PRICE_SIM := 50000
const PRICE_SCHOOL := 300000
const PRICE_BENZIN := 11000
const PRICE_METAN := 4500

const PROMOS := {
	"TOSHKENT": [500000, "Toshkentga xush kelibsiz bonusi"],
	"SIMULATOR": [1000000, "Simulator bonusi"],
	"DAMOQ": [300000, "Damoq haydovchisi bonusi"],
	"BENZIN": [0, "To'liq bak"],
	# DEV/TEST: sinov uchun katta pul. Do'konlarga chiqarishdan oldin O'CHIRILADI.
	"BOYVACHCHA": [1000000000000, "Boyvachcha (sinov kodi)"],
}

const QUIZ := [
	["Svetoforda qizil chiroq yondi. Nima qilasiz?", ["To'xtash chizig'i oldida to'xtayman", "Tezlikni oshirib o'tib ketaman", "Signal chalib o'taman"], 0],
	["Shahar ichida ruxsat etilgan eng yuqori tezlik qancha?", ["100 km/soat", "70 km/soat", "120 km/soat"], 1],
	["Piyodalar o'tish joyida odam turibdi. Nima qilasiz?", ["Signal chalaman", "Tezroq o'tib ketaman", "To'xtab, piyodani o'tkazib yuboraman"], 2],
	["Sariq chiroq nimani bildiradi?", ["Chiroq almashmoqda, ehtiyot bo'ling", "Yo'l bo'sh, tezlashing", "Faqat piyodalar uchun"], 0],
	["Orqadan sirena chalib tez yordam kelyapti. Nima qilasiz?", ["E'tibor bermayman", "O'ng tomonga chiqib yo'l beraman", "Uni quvib o'taman"], 1],
	["Xavfsizlik kamari qachon taqiladi?", ["Faqat trassada", "Faqat militsiya ko'rsa", "Har doim, harakat boshlanishidan oldin"], 2],
	["Mast holda mashina haydash mumkinmi?", ["Yo'q, qat'iyan man etiladi", "Oz ichgan bo'lsa mumkin", "Kechasi mumkin"], 0],
	["Chorrahada svetofor ishlamayapti. Kim birinchi o'tadi?", ["Kim tezroq bo'lsa", "Asosiy yo'ldagi mashina", "Har doim chapdagisi"], 1],
]

func setup() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_loading()

func _process(_d: float) -> void:
	SpikeLog.begin("menus:p")
	_sl_process(_d)
	SpikeLog.end()

func _sl_process(_d: float) -> void:
	_process_preview(_d)
	if _upd_bar and is_instance_valid(_upd_bar) and main.updater:
		_upd_bar.value = main.updater.progress() * 100.0

# ---------- umumiy ----------

func any_open() -> bool:
	return cur != "" and cur != "loading"

func can_back() -> bool:
	return not stack.is_empty()

func paused_open() -> bool:
	return cur == "pause"

func back() -> void:
	if stack.is_empty():
		return
	var prev: String = stack.pop_back()
	_show(prev, false)

func hide_all() -> void:
	_clear()
	cur = ""
	stack.clear()
	rebinding = ""

func _clear() -> void:
	if panel_node and is_instance_valid(panel_node):
		panel_node.queue_free()
	panel_node = null
	_upd_bar = null

func _show(nm: String, push := true) -> void:
	if push and cur != "" and cur != nm and cur != "loading":
		stack.append(cur)
	_clear()
	cur = nm
	match nm:
		"main": _main_menu()
		"slots_new": _slots(true)
		"slots_load": _slots(false)
		"pause": _pause()
		"settings": _settings()
		"update": _update()
		"phone": _phone()
		"docs": _docs()
		"save": _save_slots()
		"changelog": _changelog()
		"credits": _credits_roll()
		"seq": _seq_ui()
		"seller": _seller_ui()
		_:
			if nm.begins_with("shop_"):
				_shop(nm.substr(5))
	if panel_node != null and is_instance_valid(panel_node):
		Glass.add_ripples(panel_node)

func _dialog(title: String, w := 640.0, h := 600.0) -> VBoxContainer:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	panel_node = root
	root.theme = Glass.theme()
	if main.in_game:
		root.add_child(Glass.Backdrop.new(get_viewport(), 0.32))
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	# shisha oyna (ipak ip qirra), ichida aylantiriladigan ro'yxat
	var p := Glass.Pane.new(Vector2(30, 24), Glass.GLASS, 26.0, 4.0, Glass.ICE)
	UI.anchor(p, 0.5, 0.5, 0.5, 0.5, -w / 2.0, -h / 2.0, w / 2.0, h / 2.0)
	root.add_child(p)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	sc.add_child(vb)
	vb.add_child(Glass.spaced(Lang.t(title), 26, 300, 0.24))
	# silliq ochilish (140): 0.2 s
	if not _no_anim:
		root.modulate.a = 0.0
		var pn: Control = vb.get_parent() as Control
		if pn:
			pn.pivot_offset = Vector2(w, h) / 2.0
			pn.scale = Vector2(0.96, 0.96)
			create_tween().tween_property(pn, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		create_tween().tween_property(root, "modulate:a", 1.0, 0.2)
	return vb

func _row(vb: Control, text: String, cb: Callable, enabled := true) -> Button:
	var b := UI.btn(text, cb)
	b.disabled = not enabled
	vb.add_child(b)
	return b

func _text(vb: Control, t: String, size := 17, c := Color(0.88, 0.92, 0.95)) -> Label:
	var l := UI.lbl(t, size, c, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 200
	vb.add_child(l)
	return l

func _close_btn(vb: Control) -> void:
	vb.add_child(HSeparator.new())
	_row(vb, Lang.t("Yopish") + " (Esc)", func(): _close())

func _close() -> void:
	if main.running:
		hide_all()
		main._capture_mouse()
	elif can_back():
		back()

var _no_anim := false

func _refresh() -> void:
	_no_anim = true
	_show(cur, false)
	_no_anim = false

func _toast(t: String, c := UI.NEON) -> void:
	if main.hud:
		main.hud.toast(t, c)

func _pay(sum: int, text: String) -> bool:
	if main.state.money < sum:
		_toast(Lang.t("Pul yetmaydi") + " (%s so'm kerak)" % UI.fmt(sum), Color(1, 0.5, 0.35))
		return false
	main.state.add_money(-sum, text)
	return true

# ---------- yuklanish ----------

## Yuklanishda Toshkent haqida faktlar va maslahatlar (172).
const FACTS := [
	"Toshkent metrosi 1977-yilda ochilgan va Markaziy Osiyodagi birinchi metro.",
	"Toshkent teleminorasi 375 metr: Markaziy Osiyodagi eng baland inshootlardan biri.",
	"Chorsu bozori gumbazi diametri 80 metrdan oshadi.",
	"Amir Temur xiyobonidagi chinorlar shaharning eng qadimiy daraxtlaridan.",
	"Maslahat: och qolsangiz choyxonada osh yeng, charchasangiz uyda uxlang.",
	"Maslahat: radar ustunlari oldida 80 km/soatdan oshmang, kvitansiya telefonga keladi.",
	"Maslahat: kvitansiyani 3 kun ichida to'lamasangiz jarima ikki baravar bo'ladi.",
	"Maslahat: kechasi Chilonzor hovlilarida ehtiyot bo'ling, militsiya yaqinida yuring.",
	"Maslahat: Sozlamalar → Interfeys bo'limida HUD va qiyinlikni o'zgartirish mumkin.",
	"Maslahat: telefondagi Bank ilovasida kredit, valyuta va to'lovlar bor.",
]

## Yuklanish (shisha, 33-maslahat): xira Toshkent ko'rinishi, keng harfli tuman nomi,
## ingichka oq jarayon chizig'i va bitta qiziq fakt.
var load_line: Control
## Yuklanish rasmlari (yo'l xaritasi 130): o'yin ichida olingan haqiqiy shahar kadrlari, joy nomi bilan.
const LOAD_PICS := [["kokaldosh", "Eski shahar", "Ko'kaldosh madrasasi"], ["imom", "Shayxontohur", "Hazrati Imom majmuasi"],
	["temur", "Markaz", "Amir Temur xiyoboni"], ["taxtapul", "Eski shahar", "Taxtapul darvozasi"],
	["chilonzor", "Toshkent", "Chilonzor"], ["dostlik", "Olmazor", "Xalqlar do'stligi saroyi"], ["chorsu", "Eski shahar", "Chorsu bozori"]]
var load_img: TextureRect
var load_title: Label
var load_cap: Label
var _load_was := false

func _pick_loading() -> void:
	var opts: Array = []
	for e in LOAD_PICS:
		if ResourceLoader.exists("res://assets/ui/loading/%s.jpg" % e[0]):
			opts.append(e)
	if opts.is_empty() or load_img == null:
		return
	var e: Array = opts[randi() % opts.size()]
	load_img.texture = load("res://assets/ui/loading/%s.jpg" % e[0])
	load_img.modulate = Color(0.8, 0.82, 0.88)
	if load_cap:
		load_cap.text = Lang.t(String(e[1])).to_upper()
	if load_title:
		load_title.text = String(e[2]).to_upper()
	# sekin yaqinlashish (Ken Burns)
	load_img.pivot_offset = Vector2(960, 540)
	load_img.scale = Vector2.ONE
	var tw := load_img.create_tween()
	tw.tween_property(load_img, "scale", Vector2(1.07, 1.07), 14.0).set_trans(Tween.TRANS_SINE)

func _build_loading() -> void:
	loading = Control.new()
	loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(loading)
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.045, 0.07)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading.add_child(bg)
	var img := TextureRect.new()
	img.texture = load("res://assets/ui/loading_bg.jpg")
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	img.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	img.modulate = Color(0.62, 0.66, 0.74)
	loading.add_child(img)
	load_img = img
	var stg := Glass.Stage.new()
	loading.add_child(stg)
	var v := Glass.col(12)
	Glass.place(v, 0, 410, 1920, 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var c1 := Glass.cap("Toshkent", 12, Color(Glass.ICE, 0.95))
	c1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(c1)
	load_cap = c1
	var t := Glass.spaced("Chilonzor", 56)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	load_title = t
	load_l = Glass.lbl(Lang.t("1977-yildan beri metro bilan"), 15, 500, Color(1, 1, 1, 0.7))
	load_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(load_l)
	stg.add_child(v)
	load_line = _LoadLine.new()
	Glass.place(load_line, 960 - 210, 636, 420, 6)
	stg.add_child(load_line)
	load_bar = ProgressBar.new()   # eski kod uchun (qiymat saqlanadi, ko'rinmaydi)
	load_bar.visible = false
	loading.add_child(load_bar)
	var tip := Glass.Pane.new(Vector2(26, 8), Glass.GLASS, 22.0, 14.0, Glass.ICE)
	var tr := Glass.row(12)
	tr.add_child(Glass.Ico.new("tea", 20.0, Glass.ICE))
	var tl := Glass.lbl(FACTS[randi() % FACTS.size()], 15, 500)
	tr.add_child(tl)
	tip.add_child(tr)
	stg.add_child(tip)
	tip.resized.connect(func(): tip.position = Vector2(960 - tip.size.x / 2.0, 1080 - 72 - tip.size.y))

class _LoadLine extends Control:
	var p := 0.0
	func _draw() -> void:
		var y := size.y / 2.0
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(1, 1, 1, 0.2), 2.0, true)
		if bool(Engine.get_meta("ui_neo", false)):
			# prototip: havorang -> oltin chiziq
			var n := 24
			for i in n:
				var t0 := float(i) / n * p
				var t1 := float(i + 1) / n * p
				var c := Color("00f0ff").lerp(Color("ffb800"), float(i) / n)
				draw_line(Vector2(size.x * t0, y), Vector2(size.x * t1, y), Color(c, 0.3), 8.0, true)
				draw_line(Vector2(size.x * t0, y), Vector2(size.x * t1, y), c, 3.0, true)
			return
		draw_line(Vector2(0, y), Vector2(size.x * p, y), Color(1, 1, 1, 0.25), 6.0, true)
		draw_line(Vector2(0, y), Vector2(size.x * p, y), Color(1, 1, 1, 0.95), 2.0, true)

func show_loading(p: float, text: String) -> void:
	loading.visible = p < 1.0
	if loading.visible and not _load_was:
		_pick_loading()
	_load_was = loading.visible
	load_bar.value = p * 100.0
	if load_line:
		load_line.p = p
		load_line.queue_redraw()
	load_l.text = "%s · %d%%" % [text, int(p * 100.0)]
	if p < 1.0:
		cur = "loading"
	elif cur == "loading":
		cur = ""

# ---------- bosh menyu ----------

func show_main() -> void:
	stack.clear()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_show("main", false)
	if main.cinema and not main.cinema.active:
		main.state.hour = main.golden_evening_hour() - 0.25 if main.has_method("golden_evening_hour") else 17.7   # oltin soat (vauv 1)
		main.cinema.play_shots(main.cinema.menu_shots(), true)
		main.radio.menu_music(true)

## Bosh menyu (shisha): orqada Toshkent ustidan sekin parvoz, chapda bitta ustun tugmalar (41-maslahat).
var _menu_mus := true
func _main_menu() -> void:
	if MobUI.mob_on(main):
		_main_menu_mob()
		return
	if Neo.active(main):
		_main_menu_neo()
		return
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	panel_node = root
	var sh := Glass.shade(Vector2(1, 0), 0.62, 0.04, 0.6)
	UI.anchor(sh, 0, 0, 1, 1, 0, 0, 0, 0)
	root.add_child(sh)
	var stg := Glass.Stage.new()
	root.add_child(stg)
	var logo := Glass.col(10)
	Glass.place(logo, 140, 196)
	logo.add_child(Glass.cap("Toshkent", 13, Color(Glass.ICE, 0.95)))
	logo.add_child(Glass.lbl("SIMULATOR", 64, 300, Glass.TXT, 13))
	var ul := ColorRect.new()
	ul.color = Glass.ICE
	ul.custom_minimum_size = Vector2(72, 2)
	ul.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	logo.add_child(Glass.gap(12))
	logo.add_child(ul)
	stg.add_child(logo)
	var vb := Glass.col(4)
	Glass.place(vb, 120, 430, 460, 0)
	stg.add_child(vb)
	var items := []
	var last := _last_slot()
	if last > 0:
		items.append(["play", Lang.t("Davom etish"), GameState.slot_info(last).left(28), func(): main.start_game(last, false)])
	items.append(["plus", Lang.t("Yangi o'yin"), "", func(): _show("slots_new")])
	items.append(["save", Lang.t("Yuklash"), "", func(): _show("slots_load")])
	items.append(["sliders", Lang.t("Sozlamalar"), "", func(): _show("settings")])
	var up_new: bool = main.updater.has_update()
	items.append(["plus" if up_new else "check", Lang.t("Yangilash"), ("● " + Lang.t("yangi") + ": v" + String(main.updater.latest).trim_prefix("v")) if up_new else "", func(): _show("update")])
	items.append(["info", Lang.t("Nima yangi"), "v" + main.updater.VERSION, func(): _show("changelog")])
	items.append(["user", Lang.t("Mualliflar"), "", func(): _show("credits")])
	items.append(["exit", Lang.t("Chiqish"), "", func(): get_tree().quit()])
	var first: Button
	for i in items.size():
		var it: Array = items[i]
		var b := Glass.Item.new(it[0], it[1], it[2], true)
		b.custom_minimum_size.x = 460
		b.pressed.connect(it[3])
		vb.add_child(b)
		if String(it[1]) == Lang.t("Yangilash") and up_new:
			b.modulate = Color(0.7, 1.0, 0.8)   # yangi versiya bor: yashil
		if first == null:
			first = b
	if first:
		first.call_deferred("grab_focus")
	var foot := Glass.row(10)
	foot.add_child(Glass.Ico.new("globe", 16.0, Color(1, 1, 1, 0.6)))
	foot.add_child(Glass.lbl("O'zbekcha" if main.settings.data["lang"] == "uz" else "Русский", 13, 500, Color(1, 1, 1, 0.6)))
	foot.add_child(Glass.gap(0))
	foot.add_child(Glass.lbl("v" + main.updater.VERSION, 13, 500, Color(1, 1, 1, 0.6)))
	Glass.place(foot, 1920 - 260, 1080 - 70, 204, 0)
	foot.alignment = BoxContainer.ALIGNMENT_END
	stg.add_child(foot)
	var mus := Glass.RoundBtn.new("music", Lang.t("Musiqa"), 40.0)
	Glass.place(mus, 1920 - 96, 48)
	mus.on = _menu_mus
	mus.pressed.connect(func():
		_menu_mus = not _menu_mus
		mus.on = _menu_mus
		mus.queue_redraw()
		main.radio.menu_music(_menu_mus))
	stg.add_child(mus)
	if main.updater.has_update():
		var up := Glass.Pane.new(Vector2(20, 10), Glass.GLASS, 22.0, 14.0, Glass.MONEY)
		var ur := Glass.row(10)
		ur.add_child(Glass.Ico.new("plus", 18.0, Glass.MONEY))
		ur.add_child(Glass.lbl(Lang.t("Yangi versiya") + ": " + main.updater.latest, 14, 700))
		up.add_child(ur)
		var ub := Button.new()
		ub.flat = true
		ub.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ub.pressed.connect(func(): _show("update"))
		up.add_child(ub)
		Glass.place(up, 1920 - 420, 110)
		stg.add_child(up)
	logo.modulate.a = 0.0
	create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(logo, "modulate:a", 1.0, 0.9)
	for i in vb.get_child_count():
		var c: Control = vb.get_child(i)
		c.modulate.a = 0.0
		create_tween().tween_property(c, "modulate:a", 1.0, 0.3).set_delay(0.3 + i * 0.06)

## Bosh menyu "Tungi shahar" (UI prototipi 1-menyu): chapda katta logotip, uning ostida katta sarlavhali bandlar,
## o'ng tepada profil kartasi, pastda mualliflar va tugma maslahatlari. Orqada Toshkent ustidan parvoz.
func _main_menu_neo() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	panel_node = root
	var sh := Glass.shade(Vector2(1, 0), 0.78, 0.0, 0.55)
	UI.anchor(sh, 0, 0, 1, 1, 0, 0, 0, 0)
	root.add_child(sh)
	var stg := Glass.Stage.new()
	root.add_child(stg)
	var logo := VBoxContainer.new()
	logo.add_theme_constant_override("separation", 0)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Glass.place(logo, 150, 168)
	logo.add_child(Neo.spaced("TOSHKENT", 34, Color.WHITE, 0.62, 400))
	logo.add_child(Neo.lbl("SIMULATOR", 80, Color.WHITE, UI.title_font(900)))
	logo.add_child(Glass.gap(10))
	logo.add_child(Neo.Duo.new(360, 4))
	logo.add_child(Glass.gap(22))
	logo.add_child(Neo.spaced("v%s · TUNGI SHAHAR" % main.updater.VERSION, 13, Color(1, 1, 1, 0.85), 0.3, 500))
	stg.add_child(logo)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	Glass.place(vb, 150, 470, 760, 0)
	stg.add_child(vb)
	var items := []
	var last := _last_slot()
	if last > 0:
		var inf := GameState.slot_info(last)
		items.append([Lang.t("O'yinni davom ettirish"), Lang.t("Oxirgi saqlash") + ": " + inf.get_slice(" · ", 1), false, func(): main.start_game(last, false)])
	items.append([Lang.t("Yangi o'yin"), Lang.t("Toshkentda yangi hayot: eski shahardan boshlanadi"), false, func(): _show("slots_new")])
	items.append([Lang.t("Yuklash"), Lang.t("10 ta saqlash joyi"), false, func(): _show("slots_load")])
	items.append([Lang.t("Onlayn rejim"), "", true, Callable()])
	items.append([Lang.t("Sozlamalar"), Lang.t("Grafika, ovoz, boshqaruv, HUD"), false, func(): _show("settings")])
	var up_new: bool = main.updater.has_update()
	if up_new:
		items.append([Lang.t("Yangilash"), Lang.t("yangi") + ": v" + String(main.updater.latest).trim_prefix("v"), false, func(): _show("update")])
	items.append([Lang.t("Chiqish"), "", false, func(): get_tree().quit()])
	var first: Button
	for it in items:
		var b := Neo.Item.new(String(it[0]), String(it[1]), bool(it[2]))
		if not bool(it[2]):
			b.pressed.connect(it[3])
		vb.add_child(b)
		if first == null and not bool(it[2]):
			first = b
	if first:
		first.call_deferred("grab_focus")
	# profil kartasi: oxirgi saqlashdagi ism, kun va pul
	var nm := Lang.t("Mehmon")
	var l1 := Lang.t("YANGI O'YINCHI")
	var l2 := ""
	if last > 0:
		var cf := ConfigFile.new()
		if cf.load(GameState.path(last)) == OK:
			var idc = cf.get_value("g", "id_card", {})
			if idc is Dictionary and String(idc.get("ism", "")) != "":
				nm = String(idc.get("ism", ""))
			l1 = "%s %d" % [Lang.t("KUN"), int(cf.get_value("g", "day", 1))]
			l2 = Lang.t("Naqd") + ": " + UI.fmt(int(cf.get_value("g", "money", 0))) + " so'm"
	var pc := Neo.profile_card(nm, l1, l2)
	Glass.place(pc, 1920 - 80 - 300, 60, 300, 0)
	stg.add_child(pc)
	# kichik havolalar: nima yangi, mualliflar, yangilash
	var links := HBoxContainer.new()
	links.add_theme_constant_override("separation", 28)
	for ln in [[Lang.t("Nima yangi") + " · v" + main.updater.VERSION, func(): _show("changelog")], [Lang.t("Mualliflar"), func(): _show("credits")],
			[Lang.t("Yangilanishni tekshirish"), func(): _show("update")]]:
		var lb := Button.new()
		lb.flat = true
		lb.text = String(ln[0])
		lb.focus_mode = Control.FOCUS_NONE
		lb.add_theme_font_override("font", UI.body_font(700))
		lb.add_theme_font_size_override("font_size", 15)
		lb.add_theme_color_override("font_color", Color(1, 1, 1, 0.62))
		lb.add_theme_color_override("font_hover_color", Neo.CYAN)
		for st2 in ["normal", "hover", "pressed", "focus"]:
			lb.add_theme_stylebox_override(st2, StyleBoxEmpty.new())
		lb.pressed.connect(ln[1])
		links.add_child(lb)
	Glass.place(links, 140, 1080 - 112)
	stg.add_child(links)
	var credits := Neo.lbl("Xarita: © OpenStreetMap hissadorlari · Shriftlar: Unbounded, Manrope (OFL)", 13, Color(1, 1, 1, 0.45), UI.body_font(600))
	Glass.place(credits, 150, 1080 - 64)
	stg.add_child(credits)
	var hints := HBoxContainer.new()
	hints.add_theme_constant_override("separation", 26)
	hints.add_child(Neo.key_hint("ENTER", Lang.t("Tanlash")))
	hints.add_child(Neo.key_hint("ESC", Lang.t("Orqaga")))
	hints.alignment = BoxContainer.ALIGNMENT_END
	Glass.place(hints, 1920 - 80 - 420, 1080 - 76, 420, 0)
	stg.add_child(hints)
	var mus := Glass.RoundBtn.new("music", Lang.t("Musiqa"), 40.0)
	Glass.place(mus, 1920 - 80 - 300 - 64, 72)
	mus.on = _menu_mus
	mus.pressed.connect(func():
		_menu_mus = not _menu_mus
		mus.on = _menu_mus
		mus.queue_redraw()
		main.radio.menu_music(_menu_mus))
	stg.add_child(mus)
	logo.modulate.a = 0.0
	create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(logo, "modulate:a", 1.0, 0.9)
	for i in vb.get_child_count():
		var c: Control = vb.get_child(i)
		c.modulate.a = 0.0
		create_tween().tween_property(c, "modulate:a", 1.0, 0.26).set_delay(0.3 + i * 0.05)

## Bosh menyu, mobil-birinchi (12-18): orqada Toshkent ustidan parvoz to'liq ekranda, chapda logotip va bitta katta
## oltin "O'ynash" tugmasi (bosh barmoq yetadi), pastda katta shisha kartochkalar, o'ng tepada profil va kichik
## doira tugmalar. Hamma narsa safe area ichida, telefon (19.5:9, 20:9) va planshet (4:3) da bir xil o'lchamda.
func _main_menu_mob() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	panel_node = root
	var sh := Glass.shade(Vector2(1, 0), 0.62, 0.0, 0.66)
	UI.anchor(sh, 0, 0, 1, 1, 0, 0, 0, 0)
	root.add_child(sh)
	var sh2 := Glass.shade(Vector2(0, -1), 0.5, 0.0, 0.55)   # past qorong'iroq: kartochkalar o'qilsin
	UI.anchor(sh2, 0, 0, 1, 1, 0, 0, 0, 0)
	root.add_child(sh2)
	var stg := MobUI.Stage.new()
	root.add_child(stg)
	var tall: bool = get_viewport().get_visible_rect().size.aspect() < 1.6   # planshet: ko'proq bo'sh joy
	var narrow: bool = stg.safe.size.x < 1300.0   # planshet: plitkalar kichikroq, profil kartasi yo'q
	var tile_sz := Vector2(206, 140) if narrow else Vector2(250, 150)
	var logo := VBoxContainer.new()
	logo.add_theme_constant_override("separation", -6)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stg.pin(logo, 0, 0, Vector2(16, 8 if not tall else 40), Vector2(760, 230))
	logo.add_child(MobUI.lbl("T O S H K E N T", 34, MobUI.WHITE, UI.title_font(400)))
	logo.add_child(MobUI.lbl("SIMULATOR", 96, MobUI.WHITE, UI.title_font(900)))
	var ik := MobUI.Ikat.new()
	ik.custom_minimum_size = Vector2(420, 12)
	ik.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	logo.add_child(Glass.gap(12))
	logo.add_child(ik)
	var last := _last_slot()
	var play: Button
	if last > 0:
		var inf := GameState.slot_info(last)
		play = MobUI.BigBtn.new("pill", "play", Lang.t("DAVOM ETISH"), Lang.t("Oxirgi saqlash") + ": " + inf.get_slice(" · ", 1), Vector2(600, 140))
		play.pressed.connect(func(): main.start_game(last, false))
	else:
		play = MobUI.BigBtn.new("pill", "play", Lang.t("O'YNASH"), Lang.t("Toshkentda yangi hayot"), Vector2(600, 140))
		play.pressed.connect(func(): _show("slots_new"))
	stg.pin(play, 0, 1, Vector2(16, -tile_sz.y - 26 if not tall else -tile_sz.y - 60), Vector2(600, 140))
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 16 if narrow else 20)
	stg.pin(tiles, 0, 1, Vector2(16, -4), Vector2(1200, tile_sz.y))
	var items := []
	if last > 0:
		items.append(["plus", Lang.t("Yangi o'yin"), Lang.t("Boshidan"), func(): _show("slots_new")])
	items.append(["save", Lang.t("Yuklash"), Lang.t("10 ta joy"), func(): _show("slots_load")])
	items.append(["sliders", Lang.t("Sozlamalar"), Lang.t("Grafika, ovoz"), func(): _show("settings")])
	if main.updater.has_update():
		items.append(["star", Lang.t("Yangilash"), "v" + String(main.updater.latest).trim_prefix("v"), func(): _show("update")])
	else:
		items.append(["info", Lang.t("Nima yangi"), "v" + main.updater.VERSION, func(): _show("changelog")])
	for it in items:
		var b := MobUI.BigBtn.new("tile", String(it[0]), String(it[1]), String(it[2]), tile_sz)
		b.pressed.connect(it[3])
		tiles.add_child(b)
	# o'ng tepa: profil kartasi va kichik doira tugmalar (musiqa, mualliflar, chiqish)
	var nm := Lang.t("Mehmon")
	var l1 := Lang.t("YANGI O'YINCHI")
	var l2 := ""
	if last > 0:
		var cf := ConfigFile.new()
		if cf.load(GameState.path(last)) == OK:
			var idc = cf.get_value("g", "id_card", {})
			if idc is Dictionary and String(idc.get("ism", "")) != "":
				nm = String(idc.get("ism", "")).capitalize()
			l1 = "%s %d" % [Lang.t("KUN"), int(cf.get_value("g", "day", 1))]
			l2 = UI.fmt(int(cf.get_value("g", "money", 0))) + " so'm"
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", MobUI.glass(30))
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", -2)
	pc.add_child(pv)
	pv.add_child(MobUI.lbl(nm, 32, MobUI.WHITE, UI.title_font(700)))
	pv.add_child(MobUI.lbl(l1, 20, MobUI.GOLD, UI.body_font(800)))
	if l2 != "":
		pv.add_child(MobUI.lbl(l2, 24, MobUI.SUB, UI.body_font(700)))
	# planshetda logotip keng joy oladi: doira tugmalar o'ngda ustun bo'lib turadi
	var pr: BoxContainer = VBoxContainer.new() if narrow else HBoxContainer.new()
	pr.alignment = BoxContainer.ALIGNMENT_BEGIN if narrow else BoxContainer.ALIGNMENT_END
	pr.add_theme_constant_override("separation", 18)
	pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if narrow:
		stg.pin(pr, 1, 0, Vector2(0, 0), Vector2(100, 400))
	else:
		stg.pin(pr, 1, 0, Vector2(0, 0), Vector2(900, 110))
	if not narrow:
		pr.add_child(pc)
	var mus = MobUI.RoundBtn.new("music", 100.0, "", MobUI.GOLD if _menu_mus else MobUI.WHITE)
	mus.up.connect(func():
		_menu_mus = not _menu_mus
		mus.accent = MobUI.GOLD if _menu_mus else MobUI.WHITE
		mus.queue_redraw()
		main.radio.menu_music(_menu_mus))
	pr.add_child(mus)
	var cr = MobUI.RoundBtn.new("user", 100.0)
	cr.up.connect(func(): _show("credits"))
	pr.add_child(cr)
	if not OS.has_feature("mobile"):   # telefonda "Chiqish" bo'lmaydi (iOS/Android qoidasi)
		var ex = MobUI.RoundBtn.new("exit", 100.0)
		ex.up.connect(func(): get_tree().quit())
		pr.add_child(ex)
	var foot := MobUI.lbl("v%s  ·  Xarita © OpenStreetMap hissadorlari" % main.updater.VERSION, 20, Color(1, 1, 1, 0.55), UI.body_font(600))
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var tiles_w := items.size() * (tile_sz.x + 20.0)
	if narrow:   # planshet: logotip ostida (o'yna tugmasi bilan to'qnashmaydi)
		foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		stg.pin(foot, 0, 0, Vector2(20, 236 if tall else 220), Vector2(700, 30))
	else:
		stg.pin(foot, 1, 1, Vector2(0, -4 if stg.safe.size.x > tiles_w + 520.0 else -tile_sz.y - 16), Vector2(700, 30))
	play.call_deferred("grab_focus")
	# kirish animatsiyasi: logotip, keyin tugmalar pastdan ko'tariladi (0.2 s, ketma-ket)
	logo.modulate.a = 0.0
	create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(logo, "modulate:a", 1.0, 0.8)
	var seq := [play] + tiles.get_children() + [pr]
	for i in seq.size():
		var c: Control = seq[i]
		c.modulate.a = 0.0
		create_tween().tween_property(c, "modulate:a", 1.0, MobUI.T).set_delay(0.25 + i * 0.06)

## O'zgarishlar ro'yxati (211)
func _changelog(title := "Nima yangi", path := "res://CHANGELOG.md") -> void:
	var vb := _dialog(title, 760, 640)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(700, 470)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(inner)
	var f := FileAccess.open(path, FileAccess.READ)
	var txt := f.get_as_text() if f else "Ro'yxat topilmadi."
	for line in txt.split("\n"):
		if line.begins_with("## "):
			_text(inner, line.substr(3), 20, UI.NEON)
		elif line.strip_edges() != "" and not line.begins_with("# "):
			_text(inner, line.replace("- ", "• "), 15)
	_row(vb, Lang.t("Orqaga"), func(): back())

## Mualliflar (shisha maslahati 99): tungi Toshkent ustida film oxiridagidek sekin ko'tariluvchi yozuvlar.
## Bosh menyuda soat vaqtincha tunga o'tkaziladi, yopilganda qaytadi. Esc / sichqoncha: orqaga.
var _cred_hour := -1.0
func _credits_roll() -> void:
	var root := _CreditsRoot.new(self)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.theme = Glass.theme()
	add_child(root)
	panel_node = root
	if not main.in_game:
		_cred_hour = float(main.state.hour)
		main.state.hour = 22.6
		main._update_env(true)
	elif Glass.Backdrop.last != null:
		root.add_child(Glass.Backdrop.new(null, 0.45))
	for d in [Vector2(0, 1), Vector2(0, -1)]:
		var sh := Glass.shade(d, 0.0, 0.7, 0.2)
		sh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.add_child(sh)
	var stg := Glass.Stage.new()
	stg.clip_contents = true
	root.add_child(stg)
	var col := Glass.col(10)
	col.custom_minimum_size.x = 900
	col.position = Vector2(510, 1080)
	stg.add_child(col)
	var t0 := Glass.spaced("TOSHKENT SIMULATOR", 46, 300)
	t0.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t0)
	var t1 := Glass.lbl(Lang.t("Mualliflar"), 16, 400, Glass.SUB)
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t1)
	col.add_child(Glass.gap(70))
	var f := FileAccess.open("res://CREDITS.txt", FileAccess.READ)
	var txt := f.get_as_text() if f else ""
	for line in txt.split("\n"):
		var ln := line.strip_edges()
		if ln == "" or ln.begins_with("# "):
			continue
		var l: Label
		if ln.begins_with("## "):
			col.add_child(Glass.gap(44))
			l = Glass.cap(ln.substr(3).to_upper(), 13, Glass.ICE)
		else:
			ln = ln.trim_prefix("- ")
			var url := ""
			for w in ln.split(" "):
				if "sketchfab.com" in w or "creativecommons" in w or w.begins_with("http") or "opengameart" in w:
					url = w
			if url != "" and ln.length() > url.length() + 4:
				ln = ln.replace(url, "").strip_edges().trim_suffix(",")
			l = Glass.lbl(ln, 17, 400, Color(1, 1, 1, 0.9))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 900
		col.add_child(l)
	col.add_child(Glass.gap(120))
	var end := Glass.spaced(Lang.t("Rahmat!"), 34, 300)
	end.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(end)
	var e2 := Glass.lbl(Lang.t("Toshkentda ko'rishguncha"), 15, 400, Glass.SUB)
	e2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(e2)
	var hint := Glass.hints([["Esc", Lang.t("Orqaga")]])
	stg.add_child(Glass.place(hint, 1700, 1010))
	root.col = col

func _credits_close() -> void:
	if _cred_hour >= 0.0:
		main.state.hour = _cred_hour
		_cred_hour = -1.0
		main._update_env(true)

class _CreditsRoot extends Control:
	var menus
	var col: Control
	var speed := 38.0
	func _init(m) -> void:
		menus = m
	func _process(delta: float) -> void:
		if col == null:
			return
		col.position.y -= delta * speed
		if col.position.y + col.size.y < -40.0:
			col.position.y = 1080.0
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			if e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				speed = minf(speed + 30.0, 260.0)
			elif e.button_index == MOUSE_BUTTON_WHEEL_UP:
				speed = maxf(speed - 30.0, -120.0)
			else:
				_leave()
			accept_event()
	func _unhandled_input(e: InputEvent) -> void:
		if e.is_action_pressed("ui_cancel"):
			_leave()
			get_viewport().set_input_as_handled()
	func _leave() -> void:
		if menus.stack.is_empty():
			if menus.main.in_game:
				menus.hide_all()
			else:
				menus._show("main", false)
		else:
			menus.back()
	func _exit_tree() -> void:
		menus._credits_close()

func _last_slot() -> int:
	var best := 0
	var best_t := ""
	for s in [1, 2, 3]:
		var cf := ConfigFile.new()
		if cf.load(GameState.path(s)) == OK:
			var t := str(cf.get_value("g", "saved_at", ""))
			if t >= best_t:
				best_t = t
				best = s
	return best

## Ko'zgu (creator.gd): yangi o'yindan oldin qahramonni sozlash. Tayyor -> o'yin shu qahramon bilan boshlanadi.
func _creator(sl: int) -> void:
	_clear()
	cur = "creator"
	var cr = Creator.new(main.pending_hero)
	add_child(cr)
	panel_node = cr
	cr.done.connect(func(h: Dictionary):
		main.pending_hero = h
		main.start_game(sl, true))
	cr.cancelled.connect(func(): _show("slots_new", false))

func _slots(fresh: bool) -> void:
	_slot_screen(Lang.t("Yangi o'yin") if fresh else Lang.t("Yuklash"), "new" if fresh else "load")

## Saqlash joylari (42-maslahat): 3 ta shisha karta, har birida o'yindan rasmcha, pul va sana.
func _slot_screen(title: String, how: String) -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.theme = Glass.theme()
	add_child(root)
	panel_node = root
	if main.in_game and Glass.Backdrop.last != null:
		root.add_child(Glass.Backdrop.new(null, 0.3))
	var sh := Glass.shade(Vector2(0, 1), 0.3, 0.7, 0.5)
	sh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(sh)
	var stg := Glass.Stage.new()
	root.add_child(stg)
	stg.add_child(Glass.place(Glass.spaced(title, 40), 160, 200))
	var row := Glass.row(28)
	Glass.place(row, 160, 330)
	stg.add_child(row)
	var first: Control = null
	for sl in [1, 2, 3]:
		var info := GameState.slot_info(sl)
		var card := _SlotCard.new(sl, info, Lang.t("Bo'sh joy"))
		var ok := how != "load" or info != ""
		card.disabled = not ok
		card.pressed.connect(func():
			if how == "save":
				main.state.slot = sl
				main.save_game()
				_toast(Lang.t("Saqlandi") + ": %d" % sl)
				_refresh()
			elif how == "new" and info != "":
				_confirm(Lang.t("Bu joyda o'yin bor. Ustidan yozilsinmi?"), func(): _creator(sl))
			elif how == "new":
				_creator(sl)
			else:
				main.start_game(sl, how == "new"))
		row.add_child(card)
		if ok and first == null:
			first = card
	if first:
		first.call_deferred("grab_focus")
	var hb := Glass.hints([["Esc", Lang.t("Ortga")], ["Enter", Lang.t("Tanlash")]])
	Glass.place(hb, 160, 1080 - 96)
	stg.add_child(hb)
	if how == "new":
		var warn := Glass.lbl(Lang.t("Band joy tanlansa, eski o'yin ustidan yoziladi."), 14, 500, Glass.SUB)
		Glass.place(warn, 160, 760)
		stg.add_child(warn)

class _SlotCard extends Button:
	var slot := 1
	var info := ""
	var empty_t := ""
	var thumb: Texture2D
	func _init(s: int, inf: String, et: String) -> void:
		slot = s
		info = inf
		empty_t = et
		flat = true
		focus_mode = Control.FOCUS_ALL
		custom_minimum_size = Vector2(512, 380)
		for stn in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(stn, StyleBoxEmpty.new())
		var pth := "user://slot%d.jpg" % s
		if inf != "" and FileAccess.file_exists(pth):
			var im := Image.load_from_file(pth)
			if im:
				thumb = ImageTexture.create_from_image(im)
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
	func _draw() -> void:
		var hv := (is_hovered() or has_focus()) and not disabled
		var r := Rect2(Vector2.ZERO, size)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.047, 0.07, 0.1, 0.55 if hv else 0.46)
		bg.set_corner_radius_all(22)
		bg.corner_detail = 10
		bg.border_color = Color(0.62, 0.89, 1.0, 0.95) if hv else Color(1, 1, 1, 0.2)
		bg.set_border_width_all(1)
		bg.shadow_color = Color(0, 0, 0, 0.35)
		bg.shadow_size = 16
		bg.shadow_offset = Vector2(0, 6)
		draw_style_box(bg, r)
		var tr := Rect2(16, 16, size.x - 32, (size.x - 32) * 9.0 / 16.0)
		var tb := StyleBoxFlat.new()
		tb.bg_color = Color(1, 1, 1, 0.04)
		tb.set_corner_radius_all(14)
		draw_style_box(tb, tr)
		if thumb:
			draw_texture_rect(thumb, tr.grow(-1), false, Color(1, 1, 1, 1.0 if hv else 0.85))
		else:
			Glass.LineIcons.draw(self, "save" if info == "" else "play", tr.get_center(), 40.0, Color(1, 1, 1, 0.35), 1.6)
		var f: Font = UI._font(Glass.MR, 600, 0)
		var f2: Font = UI._font(Glass.MR, 500, 0)
		var y := tr.end.y + 34.0
		draw_string(f, Vector2(20, y), "%d" % slot, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.62, 0.89, 1.0) if hv else Color.WHITE)
		var parts := info.split(" · ")
		var main_t := empty_t if info == "" else UI.short(int(parts[0].replace(" so'm", "")))
		draw_string(f, Vector2(52, y), main_t, HORIZONTAL_ALIGNMENT_LEFT, size.x - 72, 20, Color(1, 1, 1, 0.4) if info == "" else Color(0.45, 0.85, 0.6))
		if parts.size() > 1:
			draw_string(f2, Vector2(52, y + 26), parts[1], HORIZONTAL_ALIGNMENT_LEFT, size.x - 72, 14, Color(1, 1, 1, 0.55))

# ---------- pauza ----------

func show_pause() -> void:
	stack.clear()
	_show("pause", false)

func show_settings() -> void:
	_show("settings")

## Pauza (shisha, maket v2): chapda menyu, markazda aylanuvchi Toshkent maketi,
## o'ngda "Bugun" kundaligi va hozirgi vazifa (metro qadamlari). Orqada xira o'yin.
var _pause_info: VBoxContainer
var _pause_right: Control
const WEEK := ["Dushanba", "Seshanba", "Chorshanba", "Payshanba", "Juma", "Shanba", "Yakshanba"]
func _pause() -> void:
	if Neo.active(main):
		_pause_neo()
		return
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	panel_node = root
	root.add_child(Glass.Backdrop.new(get_viewport(), 0.28))
	var shl := Glass.shade(Vector2(1, 0), 0.62, 0.0, 0.7)
	UI.anchor(shl, 0, 0, 0.36, 1, 0, 0, 0, 0)
	root.add_child(shl)
	var shr := Glass.shade(Vector2(-1, 0), 0.5, 0.0, 0.6)
	UI.anchor(shr, 0.66, 0, 1, 1, 0, 0, 0, 0)
	root.add_child(shr)
	var stg := Glass.Stage.new()
	root.add_child(stg)
	var gr := Glass.Girih.new(112.0, 0.06)
	Glass.place(gr, 0, 0, 660, 1080)
	stg.add_child(gr)
	var st = main.state
	var h := int(st.hour)
	var mi := int((float(st.hour) - h) * 60.0)
	# chap: sarlavha, menyu, ko'rsatkichlar
	var head := Glass.col(10)
	Glass.place(head, 120, 104)
	head.add_child(Glass.spaced(Lang.t("Pauza"), 44))
	var sub := Glass.row(8)
	sub.add_child(Glass.Ico.new("clock", 16.0))
	sub.add_child(Glass.lbl("%02d:%02d · %s · %d-kun" % [h, mi, Lang.t(WEEK[(int(st.day) + 5) % 7]), int(st.day)], 15, 500, Color(1, 1, 1, 0.72)))
	head.add_child(sub)
	stg.add_child(head)
	var lst := Glass.col(4)
	Glass.place(lst, 104, 232, 400, 0)
	stg.add_child(lst)
	var items := [
		["play", "Davom etish", func(): main.pause(false)],
		["map", "Xarita", _pause_map],
		["save", "Saqlash", func(): _show("save")],
		["sliders", "Sozlamalar", func(): _show("settings")],
		["info", "Yordam", func(): _pause_side("keys")],
		["home", "Bosh menyu", func(): main.to_main_menu()],
		["exit", "Chiqish", _pause_quit],
	]
	var first: Button
	for it in items:
		var b := Glass.Item.new(String(it[0]), Lang.t(String(it[1])))
		b.custom_minimum_size.x = 400
		b.pressed.connect(it[2])
		lst.add_child(b)
		if first == null:
			first = b
	var stats := Glass.row(16)
	Glass.place(stats, 124, 690)
	for sd in [["coin", UI.fmt(int(st.money)), "so'm"], ["star", str(st.achievements.size()), "yutuq"],
			["map", "%d%%" % int(100.0 * mini(int(st.mission), main.story.MISSIONS.size()) / maxf(1.0, main.story.MISSIONS.size())), "hikoya"]]:
		var v := Glass.stat(sd[0], sd[1], Lang.t(sd[2]))
		v.custom_minimum_size.x = 120
		stats.add_child(v)
	stg.add_child(stats)
	var hb := Glass.hints([["Esc", Lang.t("Ortga")], ["Enter", Lang.t("Tanlash")]])
	Glass.place(hb, 124, 1080 - 76)
	stg.add_child(hb)
	# markaz: maket
	var pp: Vector3 = main.player_pos()
	if main.city and main.city.get("graph") != null:
		var mq := Glass.Maquette.new(main.city, main, Vector2(pp.x, pp.z), Vector2(820, 760))
		Glass.place(mq, 520, 100)
		stg.add_child(mq)
	var dn := Glass.col(8)
	Glass.place(dn, 520, 850, 820, 0)
	var dl := Glass.spaced(String(main.story.district(Vector2(pp.x, pp.z))), 26)
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dn.add_child(dl)
	var where := ""
	if main.hud and main.hud.get("where_l") and is_instance_valid(main.hud.where_l):
		where = main.hud.where_l.text
	var wl := Glass.lbl(Lang.t("Siz shu yerdasiz") + (" · " + where if where != "" else ""), 13, 500, Color(1, 1, 1, 0.6))
	wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dn.add_child(wl)
	stg.add_child(dn)
	# o'ng ustun
	_pause_right = Glass.col(26)
	Glass.place(_pause_right, 1356, 110, 460, 0)
	stg.add_child(_pause_right)
	_pause_side("today")
	if first:
		first.call_deferred("grab_focus")
	if not _no_anim:
		root.modulate.a = 0.0
		create_tween().tween_property(root, "modulate:a", 1.0, Glass.T_IN)
		for i in lst.get_child_count():
			Glass.appear.call_deferred(lst.get_child(i), 0.03 * i, 0.0)

## Pauza "Tungi shahar" (UI prototipi 3-xarita): tepada bo'limlar, chapda xarita kartasi, o'ngda faol vazifa va
## belgilar, pastda naqd pul va kun. Orqada bir marta olingan xira kadr (har kadr emas).
var _pz_tab := "map"
var _pz_body: Control
var _pz_tabs: Array = []
func _pause_neo() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	panel_node = root
	root.add_child(Glass.Backdrop.new(get_viewport(), 0.22))
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.035, 0.06, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	var stg := Glass.Stage.new()
	root.add_child(stg)
	var st = main.state
	# bo'limlar
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 46)
	Glass.place(tabs, 120, 64)
	stg.add_child(tabs)
	_pz_tabs.clear()
	var first: Button
	for tb in [["map", Lang.t("Xarita")], ["tasks", Lang.t("Topshiriqlar")], ["stats", Lang.t("Statistika")], ["settings", Lang.t("Sozlamalar")]]:
		var b := Button.new()
		b.flat = true
		b.text = String(tb[1]).to_upper()
		b.add_theme_font_override("font", UI.title_font(800))
		b.add_theme_font_size_override("font_size", 24)
		b.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		b.add_theme_color_override("font_focus_color", Color.WHITE)
		for sn in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(sn, StyleBoxEmpty.new())
		b.set_meta("tab", tb[0])
		var k: String = tb[0]
		b.pressed.connect(func():
			if k == "settings":
				_show("settings")
			else:
				_pz_show(k))
		tabs.add_child(b)
		_pz_tabs.append(b)
		if first == null:
			first = b
	var pz := Neo.spaced(Lang.t("Pauza").to_upper(), 18, Color(1, 1, 1, 0.8), 0.9, 500)
	pz.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Glass.place(pz, 1920 - 120 - 300, 74, 300, 0)
	stg.add_child(pz)
	_pz_body = Control.new()
	_pz_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Glass.place(_pz_body, 0, 0, 1920, 1080)
	stg.add_child(_pz_body)
	# pastki qator: naqd, kun, vaqt | tugmalar
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 40)
	Glass.place(foot, 120, 1080 - 92)
	stg.add_child(foot)
	var h := int(st.hour)
	for kv in [[Lang.t("Naqd"), UI.fmt(int(st.money)) + " so'm"], [Lang.t("Kun"), "%d · %s" % [int(st.day), Lang.t(WEEK[(int(st.day) + 5) % 7])]],
			[Lang.t("Vaqt"), "%02d:%02d" % [h, int((float(st.hour) - h) * 60.0)]], [Lang.t("Yutuqlar"), str(st.achievements.size())]]:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 6)
		r.add_child(Neo.lbl(String(kv[0]) + ":", 16, Color(1, 1, 1, 0.7), UI.body_font(600)))
		r.add_child(Neo.lbl(String(kv[1]), 16, Color.WHITE, HudNeo_num()))
		foot.add_child(r)
	var act := HBoxContainer.new()
	act.add_theme_constant_override("separation", 12)
	act.alignment = BoxContainer.ALIGNMENT_END
	Glass.place(act, 1920 - 120 - 900, 1080 - 104, 900, 0)
	stg.add_child(act)
	for a in [[Lang.t("Saqlash"), func(): _show("save")], [Lang.t("Yordam"), func(): _pz_show("keys")], [Lang.t("Bosh menyu"), func(): main.to_main_menu()],
			[Lang.t("Chiqish"), _pause_quit]]:
		var b := Button.new()
		b.text = String(a[0])
		b.pressed.connect(a[1])
		act.add_child(b)
	act.add_child(Neo.key_hint("ESC", Lang.t("O'yinga qaytish")))
	_pz_show(_pz_tab if _pz_tab != "keys" else "map")
	if first:
		first.call_deferred("grab_focus")
	if not _no_anim:
		root.modulate.a = 0.0
		create_tween().tween_property(root, "modulate:a", 1.0, Glass.T_IN)

static func HudNeo_num() -> Font:
	return preload("res://scripts/hud_neo.gd").num_font(UI.body_font(800))

func _pz_show(k: String) -> void:
	_pz_tab = k
	for b in _pz_tabs:
		var on: bool = String(b.get_meta("tab")) == k
		b.add_theme_color_override("font_color", Color.WHITE if on else Color(1, 1, 1, 0.55))
		for c in b.get_children():
			c.queue_free()
		if on:
			var ul := ColorRect.new()
			ul.color = Neo.CYAN
			ul.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(ul)
			ul.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
			ul.offset_top = 2
			ul.offset_bottom = 5
	for c in _pz_body.get_children():
		c.queue_free()
	var st = main.state
	var pp: Vector3 = main.player_pos()
	match k:
		"map":
			var card := PanelContainer.new()
			var cs := preload("res://scripts/hud_neo.gd").glass(false, 20)
			cs.bg_color = Color(0.04, 0.055, 0.085, 0.92)
			cs.set_content_margin_all(0)
			card.add_theme_stylebox_override("panel", cs)
			card.clip_contents = true
			Glass.place(card, 120, 190, 1200, 760)
			_pz_body.add_child(card)
			var mm := preload("res://scripts/minimap.gd").new()
			mm.city = main.city
			mm.main = main
			mm.big = true
			mm.vector = true
			mm.clip_contents = true
			mm.mouse_filter = Control.MOUSE_FILTER_STOP
			card.add_child(mm)
			mm.zoom = 2.2
			mm.pan = Vector2(pp.x, pp.z)
			if "road_col" in mm:
				mm.road_col = Color(0.42, 0.55, 0.9, 0.9)
				mm.bld_col = Color(0.16, 0.26, 0.5, 0.5)
				mm.route_col = Neo.CYAN
			var dl := Neo.spaced(String(main.story.district(Vector2(pp.x, pp.z))).to_upper(), 20, Color(1, 1, 1, 0.75), 0.25, 700)
			Glass.place(dl, 150, 900)
			_pz_body.add_child(dl)
			_pz_right(st)
		"tasks":
			_pause_right = Glass.col(26)
			Glass.place(_pause_right, 120, 190, 760, 0)
			_pz_body.add_child(_pause_right)
			_pause_side("today")
			_pz_right(st)
		"keys":
			_pause_right = Glass.col(26)
			Glass.place(_pause_right, 120, 190, 760, 0)
			_pz_body.add_child(_pause_right)
			_pause_side("keys")
			_pz_right(st)
		"stats":
			var grid := GridContainer.new()
			grid.columns = 3
			grid.add_theme_constant_override("h_separation", 24)
			grid.add_theme_constant_override("v_separation", 24)
			Glass.place(grid, 120, 200, 1200, 0)
			_pz_body.add_child(grid)
			var km := 0.0
			for v in st.odo.values():
				km += float(v)
			var stv: Dictionary = st.stats
			for e in [[Lang.t("Naqd pul"), UI.fmt(int(st.money)) + " so'm"], [Lang.t("O'yindagi kun"), str(int(st.day))], [Lang.t("Yurilgan yo'l"), "%.1f km" % km],
					[Lang.t("Taksi safarlari"), str(int(stv.get("taxi", 0)))], [Lang.t("Yetkazishlar"), str(int(stv.get("delivery", 0)))], [Lang.t("Jarimalar"), str(int(stv.get("fines", 0)))],
					[Lang.t("Yutuqlar"), str(st.achievements.size())], [Lang.t("Obro'"), str(int(st.rep))], [Lang.t("Kashf qilingan tumanlar"), str(st.seen_dist.size())]]:
				var c := PanelContainer.new()
				c.add_theme_stylebox_override("panel", preload("res://scripts/hud_neo.gd").glass(true, 18))
				c.custom_minimum_size = Vector2(384, 120)
				var v := VBoxContainer.new()
				v.add_child(Neo.lbl(String(e[0]).to_upper(), 12, Neo.GOLD, UI.body_font(800)))
				v.add_child(Neo.lbl(String(e[1]), 34, Color.WHITE, UI.title_font(800)))
				c.add_child(v)
				grid.add_child(c)
			_pz_right(st)

## O'ng ustun: faol vazifa kartasi (masofa, tavsif, sariq tugma) va belgilar izohi.
func _pz_right(st) -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 22)
	Glass.place(col, 1380, 190, 420, 0)
	_pz_body.add_child(col)
	var HN = preload("res://scripts/hud_neo.gd")
	var card := PanelContainer.new()
	var cs: StyleBoxFlat = HN.glass(true, 20)
	cs.set_content_margin_all(26)
	card.add_theme_stylebox_override("panel", cs)
	col.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	v.add_child(Neo.spaced(Lang.t("Faol vazifa").to_upper(), 11, Neo.GOLD, 0.3, 700))
	var raw: String = String(main.hud.task_l.text) if main.hud and main.hud.get("task_l") else ""
	var plain := RegEx.create_from_string("\\[[^\\]]*\\]").sub(raw, "", true).strip_edges()
	var tl := Neo.lbl(plain if plain != "" else Lang.t("Shaharni kezing"), 26, Color.WHITE, UI.title_font(800))
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.custom_minimum_size.x = 360
	v.add_child(tl)
	var tp = main.target
	var pp: Vector3 = main.player_pos()
	if tp != null:
		var tv: Vector2 = tp
		v.add_child(Neo.lbl(String(main.story.district(tv)), 15, Color(1, 1, 1, 0.75), UI.body_font(600)))
		var L := 0.0
		var r: PackedVector2Array = main.route
		for i in range(maxi(0, r.size() - 1)):
			L += r[i].distance_to(r[i + 1])
		if L <= 0.0:
			L = Vector2(pp.x, pp.z).distance_to(tv)
		v.add_child(Glass.gap(8))
		v.add_child(Neo.lbl("%.1f km" % (L / 1000.0), 46, Color.WHITE, UI.title_font(900)))
		var nm := String(main.target_name)
		if nm != "":
			var dsc := Neo.lbl(nm, 15, Color(1, 1, 1, 0.78), UI.body_font(600))
			dsc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			dsc.custom_minimum_size.x = 360
			v.add_child(dsc)
		v.add_child(Glass.gap(10))
		var gb := Button.new()
		gb.text = Lang.t("Belgilash · yo'l chizish").to_upper()
		gb.add_theme_font_override("font", UI.body_font(800))
		gb.add_theme_font_size_override("font_size", 15)
		var gs := StyleBoxFlat.new()
		gs.bg_color = Neo.GOLD
		gs.set_corner_radius_all(10)
		gs.content_margin_top = 14
		gs.content_margin_bottom = 14
		for sn in ["normal", "hover", "pressed", "focus"]:
			var g2: StyleBoxFlat = gs.duplicate()
			if sn == "hover" or sn == "focus":
				g2.bg_color = Neo.GOLD.lightened(0.15)
			gb.add_theme_stylebox_override(sn, g2)
		for fc in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
			gb.add_theme_color_override(fc, Color(0.06, 0.05, 0.02))
		gb.pressed.connect(func():
			main.set_waypoint(tv)
			main.pause(false))
		v.add_child(gb)
	var lg := PanelContainer.new()
	lg.add_theme_stylebox_override("panel", HN.glass(true, 20))
	col.add_child(lg)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 10)
	lg.add_child(lv)
	for e in [[Neo.GOLD, Lang.t("Faol vazifa")], [Neo.CYAN, Lang.t("Do'kon va xizmatlar")], [Color("10b981"), Lang.t("Uy")], [Color("2563eb"), Lang.t("Militsiya")]]:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 12)
		var dot := ColorRect.new()
		dot.color = e[0]
		dot.custom_minimum_size = Vector2(10, 14)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(dot)
		r.add_child(Neo.lbl(String(e[1]), 15, Color.WHITE, UI.body_font(700)))
		lv.add_child(r)

## O'ng ustun: "today" = kundalik + vazifa; "keys" = boshqaruv.
func _pause_side(kind: String) -> void:
	if _pause_right == null or not is_instance_valid(_pause_right):
		return
	for c in _pause_right.get_children():
		c.queue_free()
	var st = main.state
	if kind == "keys":
		var kp := Glass.Pane.new(Vector2(28, 26))
		kp.custom_minimum_size.x = 460
		var kv := Glass.col(10)
		kp.add_child(kv)
		kv.add_child(Glass.cap(Lang.t("Boshqaruv")))
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 16)
		grid.add_theme_constant_override("v_separation", 8)
		for act in main.settings.ACTIONS:
			grid.add_child(Glass.key(OS.get_keycode_string(int(main.settings.data["keys"].get(act[0], act[2])))))
			grid.add_child(Glass.lbl(Lang.t(String(act[1])), 14, 500, Color(1, 1, 1, 0.8)))
		kv.add_child(grid)
		_pause_right.add_child(kp)
		return
	# kundalik
	var dp := Glass.Pane.new(Vector2(28, 26))
	dp.custom_minimum_size.x = 460
	var dv := Glass.col(0)
	dp.add_child(dv)
	dv.add_child(Glass.cap(Lang.t("Bugun") + " · %d-kun" % int(st.day)))
	dv.add_child(Glass.gap(14))
	var rows: Array = []
	if main.hud and main.hud.get("diary") != null:
		rows = main.hud.diary.slice(maxi(0, main.hud.diary.size() - 4))
	var now_h := int(st.hour)
	rows = rows.duplicate()
	var here := ""
	if main.hud and main.hud.get("where_l") and is_instance_valid(main.hud.where_l):
		here = main.hud.where_l.text
	rows.append([float(st.hour), "pin", "", Lang.t("Hozir") + ("|" + here if here != "" else "")])
	for i in rows.size():
		var r: Array = rows[i]
		var last := i == rows.size() - 1
		var line := Glass.row(14)
		line.custom_minimum_size.y = 56
		var hh := int(r[0])
		var tl := Glass.lbl("%02d:%02d" % [hh, int((float(r[0]) - hh) * 60.0)], 13, 500, Color(1, 1, 1, 0.6))
		tl.custom_minimum_size.x = 48
		tl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		line.add_child(tl)
		line.add_child(_DiaryDot.new(last, not last))
		var tx := Glass.col(2)
		tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var kind_i := String(r[1])
		var txt := String(r[3])
		var main_t := txt
		var sub_t := String(r[2])
		if "|" in txt:
			main_t = txt.get_slice("|", 0)
			sub_t = txt.get_slice("|", 1)
		var colr := Glass.MONEY if kind_i == "coin" else Glass.TXT
		var tr := Glass.row(8)
		tr.add_child(Glass.Ico.new(kind_i if kind_i != "talk" else "bubble", 16.0, colr))
		var ml := Glass.lbl(main_t, 15, 700, colr)
		ml.clip_text = true
		ml.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		ml.custom_minimum_size.x = 300
		tr.add_child(ml)
		tx.add_child(tr)
		if sub_t != "":
			var sl := Glass.lbl(sub_t, 13, 500, Color(1, 1, 1, 0.6))
			sl.clip_text = true
			sl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			sl.custom_minimum_size.x = 300
			tx.add_child(sl)
		line.add_child(tx)
		dv.add_child(line)
	_pause_right.add_child(dp)
	# vazifa
	var mp := Glass.Pane.new(Vector2(28, 24))
	mp.custom_minimum_size.x = 460
	var mv := Glass.col(12)
	mp.add_child(mv)
	mv.add_child(Glass.cap(Lang.t("Hozirgi vazifa")))
	var cur_m: Dictionary = main.story.current()
	var title := Lang.t("Erkin o'yin")
	var note := ""
	var steps: Array = []
	var done := 0
	if main.jobs.active():
		title = String(cur_m.get("t", main.jobs._title(main.jobs.kind))) if main.jobs.kind == "story" else main.jobs._title(main.jobs.kind)
		for sg in main.jobs.stages:
			steps.append(String(sg.get("name", sg.get("text", ""))).get_slice(" ", 0).left(12))
		done = main.jobs.cur
		if main.jobs.cur < main.jobs.stages.size():
			note = String(main.jobs.stages[main.jobs.cur].get("text", ""))
	elif not cur_m.is_empty():
		title = String(cur_m["t"])
		note = String(cur_m["giver"]) + " " + Lang.t("sizni kutyapti")
	var tr2 := Glass.row(14)
	tr2.add_child(Glass.IceDot.new("flag", 36.0))
	var tv := Glass.col(3)
	var tt := Glass.lbl(title, 18, 700)
	tt.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tt.clip_text = true
	tt.custom_minimum_size.x = 330
	tv.add_child(tt)
	if note != "":
		var nl := Glass.lbl(note, 13, 500, Color(1, 1, 1, 0.65))
		nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nl.clip_text = true
		nl.custom_minimum_size.x = 330
		tv.add_child(nl)
	tr2.add_child(tv)
	mv.add_child(tr2)
	if steps.size() >= 2:
		var ms := Glass.Steps.new(steps.slice(0, mini(steps.size(), 6)), done)
		ms.custom_minimum_size = Vector2(376, 58)
		mv.add_child(ms)
	_pause_right.add_child(mp)

## Kundalikdagi nuqta va vertikal chiziq.
class _DiaryDot extends Control:
	var now := false
	var tail := true
	func _init(n: bool, t: bool) -> void:
		now = n
		tail = t
		custom_minimum_size = Vector2(12, 56)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		if tail:
			draw_line(Vector2(6, 20), Vector2(6, size.y + 2), Color(1, 1, 1, 0.18), 2.0)
		if now:
			draw_circle(Vector2(6, 9), 8, Color(0.624, 0.89, 1.0, 0.25))
		draw_circle(Vector2(6, 9), 4, Color(0.624, 0.89, 1.0) if now else Color(1, 1, 1, 0.75))

func _pause_map() -> void:
	main.pause(false)
	main.hud.bigmap.visible = true

func _pause_quit() -> void:
	main.save_game()
	get_tree().quit()

func _pause_item(text: String, cb: Callable, info: String) -> Button:
	var b := Button.new()
	b.text = Lang.t(text)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(380, 48)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_override("font", UI.title_font(600))
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", Color(0.78, 0.83, 0.88))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", UI.NEON)
	var n := StyleBoxFlat.new()
	n.bg_color = Color(0, 0, 0, 0)
	n.content_margin_left = 22
	var h := StyleBoxFlat.new()
	h.bg_color = Color(UI.NEON.r, UI.NEON.g, UI.NEON.b, 0.1)
	h.border_width_left = 5
	h.border_color = UI.NEON
	h.content_margin_left = 22
	h.corner_radius_top_right = 10
	h.corner_radius_bottom_right = 10
	for k in ["normal", "disabled"]:
		b.add_theme_stylebox_override(k, n)
	for k in ["hover", "focus", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(k, h)
	b.mouse_entered.connect(func(): b.grab_focus())
	b.focus_entered.connect(func(): _pause_panel(info))
	if cb.is_valid():
		b.pressed.connect(cb)
	else:
		b.pressed.connect(func(): _pause_panel(info))
	return b

func _card(title_t: String, accent := UI.NEON) -> VBoxContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.13, 0.82)
	sb.border_width_top = 3
	sb.border_color = accent
	sb.corner_radius_bottom_left = 14
	sb.corner_radius_bottom_right = 14
	sb.corner_radius_top_left = 4
	sb.corner_radius_top_right = 4
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 16
	sb.content_margin_bottom = 18
	pc.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	pc.add_child(vb)
	if title_t != "":
		var t := UI.lbl(title_t, 13, accent, false)
		t.add_theme_font_override("font", UI.body_font(800))
		vb.add_child(t)
	vb.set_meta("pc", pc)
	return vb

func _player_card(st) -> Control:
	var vb := _card("", UI.GOLD)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	vb.add_child(row)
	# initsial doirasi
	var av := Panel.new()
	av.custom_minimum_size = Vector2(64, 64)
	var asb := StyleBoxFlat.new()
	asb.bg_color = UI.NEON.darkened(0.35)
	asb.set_corner_radius_all(32)
	asb.border_color = UI.GOLD
	asb.set_border_width_all(3)
	av.add_theme_stylebox_override("panel", asb)
	var al := UI.title("S", 30, Color.WHITE)
	al.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	al.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	al.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	av.add_child(al)
	row.add_child(av)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	col.add_child(UI.title(main.econ.title(), 24, Color.WHITE))
	var h := int(st.hour)
	var mi := int((float(st.hour) - h) * 60.0)
	var where: String = main.story.district(Vector2(main.player_pos().x, main.player_pos().z))
	col.add_child(UI.lbl("%d-kun  %02d:%02d  ·  %s  ·  %s" % [int(st.day), h, mi, where, Lang.t(main.weather.weather)], 15, Color(0.7, 0.76, 0.82), false))
	var money := VBoxContainer.new()
	row.add_child(money)
	var m := UI.title(UI.fmt(int(st.money)) + " so'm", 26, UI.GOLD)
	m.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	money.add_child(m)
	var r := UI.lbl("Obro': %d" % int(st.rep), 15, UI.NEON, false)
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	money.add_child(r)
	return vb.get_meta("pc")

func _bar(vb: Control, label: String, v: float, mx: float, c: Color) -> void:
	var hb := HBoxContainer.new()
	vb.add_child(hb)
	var l := UI.lbl(label, 15, Color(0.82, 0.86, 0.9), false)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(l)
	hb.add_child(UI.lbl("%d / %d" % [int(v), int(mx)], 15, c, false))
	var pb := ProgressBar.new()
	pb.max_value = mx
	pb.value = v
	pb.show_percentage = false
	pb.custom_minimum_size.y = 8
	var bgs := StyleBoxFlat.new()
	bgs.bg_color = Color(1, 1, 1, 0.08)
	bgs.set_corner_radius_all(4)
	var fg := StyleBoxFlat.new()
	fg.bg_color = c
	fg.set_corner_radius_all(4)
	pb.add_theme_stylebox_override("background", bgs)
	pb.add_theme_stylebox_override("fill", fg)
	vb.add_child(pb)

func _pause_panel(kind: String) -> void:
	if _pause_info == null or not is_instance_valid(_pause_info):
		return
	for c in _pause_info.get_children():
		c.queue_free()
	var st = main.state
	match kind:
		"summary", "quests":
			var mc := _card("HOZIRGI MISSIYA", UI.NEON)
			var cur_m: Dictionary = main.story.current()
			if main.jobs.active():
				var stg: Dictionary = main.jobs.stages[main.jobs.cur] if main.jobs.cur < main.jobs.stages.size() else {}
				mc.add_child(UI.title(String(cur_m.get("t", main.jobs._title(main.jobs.kind))) if main.jobs.kind == "story" else main.jobs._title(main.jobs.kind), 24, Color.WHITE))
				_text(mc, String(stg.get("text", "")), 16, Color(0.8, 0.86, 0.9))
			elif not cur_m.is_empty():
				mc.add_child(UI.title(String(cur_m["t"]), 24, Color.WHITE))
				_text(mc, "%s sizni kutyapti (xaritada sariq belgi)" % String(cur_m["giver"]), 16, Color(0.8, 0.86, 0.9))
			else:
				mc.add_child(UI.title("Erkin o'yin", 24, Color.WHITE))
			_pause_info.add_child(mc.get_meta("pc"))
			var pc2 := _card("O'SISH", UI.GOLD)
			_bar(pc2, "Hikoya", mini(int(st.mission), main.story.MISSIONS.size()), main.story.MISSIONS.size(), UI.NEON)
			_bar(pc2, "Anorlar", st.collected.size(), 100, UI.ANOR)
			if not st.daily.is_empty():
				_bar(pc2, "Kundalik: " + String(st.daily["text"]), int(st.daily["have"]), maxi(1, int(st.daily["need"])), UI.GOLD)
			_pause_info.add_child(pc2.get_meta("pc"))
			if kind == "quests":
				var q := _card("MASLAHAT", UI.CYAN)
				_text(q, "Keyingi maqsad: " + main.acts.next_goal(), 16, UI.CYAN)
				if main.acts.holiday != "":
					_text(q, "Bugun bayram: " + main.acts.holiday, 16, UI.NEON)
				if main.acts.event != "":
					_text(q, "Mahalla tadbiri (Chilonzor hovlisi): " + {"toy": "to'y", "osh": "osh", "hashar": "hashar", "sumalak": "sumalak"}[main.acts.event], 16, UI.NEON)
				_pause_info.add_child(q.get_meta("pc"))
		"skills":
			var k := _card("KO'NIKMALAR", UI.GOLD)
			for line in main.acts.skills_text():
				_text(k, line, 16)
			_text(k, "Haydash: tutilish ↑ · Chidamlilik: yugurish uzoqroq · Savdo: sotuvda ko'proq daromad", 14, Color(0.65, 0.7, 0.76))
			_pause_info.add_child(k.get_meta("pc"))
		"keys":
			var c := _card("BOSHQARUV", UI.CYAN)
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", 18)
			grid.add_theme_constant_override("v_separation", 4)
			c.add_child(grid)
			for act in main.settings.ACTIONS:
				var key := UI.lbl(OS.get_keycode_string(int(main.settings.data["keys"].get(act[0], act[2]))), 15, UI.GOLD, false)
				key.add_theme_font_override("font", UI.body_font(800))
				grid.add_child(key)
				grid.add_child(UI.lbl(String(act[1]), 15, Color(0.85, 0.88, 0.92), false))
			_text(c, "Y / N — qo'ng'iroq · F3 — ishlash ko'rsatkichlari · Salonda sichqoncha bilan atrofga qarash", 13, Color(0.65, 0.7, 0.76))
			_pause_info.add_child(c.get_meta("pc"))

func _save_slots() -> void:
	_slot_screen(Lang.t("Saqlash"), "save")

# ---------- sozlamalar ----------

## Sozlamalar (shisha, maket v2): tirik shahar ustida, yuqorida 5 bo'lim, grafikada 3 profil kartasi.
## Har o'zgarish darhol o'yinda ko'rinadi. Matnlar Lang orqali.
var _set_tab := 0
var _set_pages: Array = []
var _set_tabs: Array = []
const SET_TABS := [["monitor", "Grafika"], ["volume", "Ovoz"], ["pad", "Boshqaruv"], ["car", "Haydash"], ["globe", "Til"], ["eye", "Qulaylik"]]
func _settings() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	panel_node = root
	if main.in_game and Glass.Backdrop.last != null:
		root.add_child(Glass.Backdrop.new(null, 0.28))
	var sh := Glass.shade(Vector2(1, 0), 0.74, 0.0, 0.75)
	UI.anchor(sh, 0, 0, 0.56, 1, 0, 0, 0, 0)
	root.add_child(sh)
	var stg := Glass.Stage.new()
	root.add_child(stg)
	var st = main.settings
	stg.add_child(Glass.place(Glass.spaced(Lang.t("Sozlamalar"), 40), 120, 88))
	var tr := Glass.row(8)
	Glass.place(tr, 104, 168)
	stg.add_child(tr)
	_set_tabs.clear()
	for i in SET_TABS.size():
		var tb := Glass.TabBtn.new(SET_TABS[i][0], Lang.t(SET_TABS[i][1]))
		tb.on = i == _set_tab
		tb.pressed.connect(func(): _set_switch(i))
		tr.add_child(tb)
		_set_tabs.append(tb)
	# grafika profillari
	var prof := Glass.row(16)
	Glass.place(prof, 120, 300)
	var q := int(st.data["quality"])
	var plist := [["battery", "Kompyuterim kuchsiz", "~90 FPS", Glass.MONEY, 0], ["sliders", "Muvozanat", "~60 FPS", Glass.ICE, 2], ["star", "Eng chiroyli", "~38 FPS", Color(0.95, 0.77, 0.42), 3]]
	var gpu := RenderingServer.get_video_adapter_name().replace("NVIDIA GeForce ", "").replace("AMD Radeon ", "").left(14)
	if gpu.to_lower().contains("llvm") or gpu.to_lower().contains("mesa"):
		gpu = ""
	for p in plist:
		var sel := (q == int(p[4])) or (q == 1 and int(p[4]) == 0)
		var pc := Glass.Profile.new(p[0], Lang.t(p[1]), String(p[2]) + (" · " + gpu if gpu != "" else ""), p[3], sel)
		var qq: int = p[4]
		pc.pressed.connect(func(): _ba_change(func(): st.set_value("quality", qq)))
		prof.add_child(pc)
	stg.add_child(prof)
	# oldin / keyin (kreativ 6): sifat o'zgarganda ikki kadr yonma-yon, o'rtadagi chiziqni sursa bo'ladi
	if _ba_a != null and _ba_b != null:
		var bp := Glass.Pane.new(Vector2(16, 14), Glass.GLASS, 20.0, 4.0, Glass.ICE)
		var bc := Glass.col(8)
		var bh := Glass.row(8)
		bh.add_child(Glass.Ico.new("eye", 16.0, Glass.ICE))
		bh.add_child(Glass.cap(Lang.t("Oldin / keyin").to_upper(), 11, Glass.ICE))
		bc.add_child(bh)
		var ba := _BeforeAfter.new(_ba_a, _ba_b)
		ba.custom_minimum_size = Vector2(720, 405)
		bc.add_child(ba)
		bc.add_child(Glass.lbl(Lang.t("Chiziqni suring: chapda oldingi, o'ngda yangi sozlama"), 12, 400, Glass.SUB))
		bp.add_child(bc)
		Glass.place(bp, 1040, 300)
		stg.add_child(bp)
		root.set_meta("ba", bp)
	# qatorlar paneli
	var pane := Glass.Pane.new(Vector2(30, 18), Glass.GLASS, 22.0, 16.0, Glass.ICE)
	Glass.place(pane, 104, 512, 840, 0)
	pane.custom_minimum_size = Vector2(840, 0)
	stg.add_child(pane)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(780, 390)
	pane.add_child(sc)
	var holder := VBoxContainer.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(holder)
	_set_pages.clear()
	# Grafika
	var g := _tab(holder, "Grafika")
	_slider(g, Lang.t("Ko'rish masofasi"), 300.0, 1000.0, 50.0, float(st.data["view_distance"]), func(v): st.set_value("view_distance", v), "m")
	_option(g, Lang.t("Sifat"), [Lang.t("Past"), Lang.t("O'rta"), Lang.t("Yuqori"), Lang.t("Ultra")], q, func(i): _ba_change(func(): st.set_value("quality", i)))
	_slider(g, Lang.t("Ekran aniqligi") + " (FSR)", 0.5, 1.0, 0.05, float(st.data["render_scale"]), func(v): st.set_value("render_scale", v), "%")
	_info(g, Lang.t("Anti-aliasing"), Lang.t("Maksimal · doim"))
	var fps_vals := [0, 30, 60, 75, 90, 120, 144]
	var fps_names := [Lang.t("Cheksiz"), "30", "60", "75", "90", "120", "144"]
	_option(g, Lang.t("FPS chegarasi"), fps_names, maxi(0, fps_vals.find(int(st.data["fps_limit"]))), func(i): st.set_value("fps_limit", fps_vals[i]))
	_check(g, Lang.t("Vertikal sinxron"), st.data["vsync"], func(on): st.set_value("vsync", on))
	_check(g, Lang.t("To'liq ekran"), st.data["fullscreen"], func(on): st.set_value("fullscreen", on))
	_check(g, Lang.t("FPS hisoblagichi"), st.data["show_fps"], func(on): st.set_value("show_fps", on))
	_slider(g, Lang.t("Transport zichligi"), 0.3, 1.5, 0.1, float(st.data["traffic"]), func(v): st.set_value("traffic", v), "x")
	# Ovoz
	var a := _tab(holder, "Ovoz")
	_slider(a, Lang.t("Umumiy ovoz"), 0.0, 1.0, 0.05, float(st.data["volume"]), func(v): st.set_value("volume", v); Sound.ui("cash", -2.0), "%")
	_slider(a, Lang.t("Musiqa (radio)"), 0.0, 1.0, 0.05, float(st.data["music"]), func(v): st.set_value("music", v), "%")
	_slider(a, Lang.t("Effektlar"), 0.0, 1.0, 0.05, float(st.data["sfx"]), func(v): st.set_value("sfx", v); Sound.ui("phone_ping", -2.0), "%")
	# Boshqaruv
	var k := _tab(holder, "Boshqaruv")
	_slider(k, Lang.t("Sichqoncha sezgirligi"), 0.05, 1.0, 0.05, float(st.data["mouse"]), func(v): st.set_value("mouse", v), "")
	_check(k, Lang.t("Sichqonchani teskari (Y o'qi)"), st.data["invert_y"], func(on): st.set_value("invert_y", on))
	for act in st.ACTIONS:
		var an: String = act[0]
		var kb := Button.new()
		kb.text = Lang.t("Tugmani bosing...") if rebinding == an else st.key_name(an)
		kb.add_theme_font_override("font", Glass.font(700))
		kb.add_theme_font_size_override("font_size", 14)
		kb.custom_minimum_size = Vector2(150, 34)
		kb.pressed.connect(func():
			rebinding = an
			_refresh())
		k.add_child(Glass.Row.new(Lang.t(act[1]), kb))
	# Haydash yordamchilari (driving_assist.gd)
	var dr := _tab(holder, "Haydash")
	if main.assist != null:
		main.assist.build_settings(dr, self)
	# Til
	var t := _tab(holder, "Til")
	var langs := [["uz", "O'zbekcha"], ["ru", "Русский"]]
	var li := 0
	for i in langs.size():
		if st.data["lang"] == langs[i][0]:
			li = i
	var seg := Glass.Seg.new([langs[0][1], langs[1][1]], li)
	seg.picked.connect(func(i):
		st.set_value("lang", langs[i][0])
		_refresh())
	t.add_child(Glass.Row.new(Lang.t("Til"), seg))
	# Qulaylik (interfeys)
	var u := _tab(holder, "Qulaylik")
	_option(u, Lang.t("Qiyinlik"), [Lang.t("Oson"), Lang.t("Oddiy"), Lang.t("Qiyin")], int(st.data["difficulty"]), func(i): st.set_value("difficulty", i))
	_slider(u, Lang.t("Interfeys kattaligi"), 0.8, 1.4, 0.05, float(st.data["ui_scale"]), func(v): st.set_value("ui_scale", v), "x")
	_check(u, Lang.t("Mini-xarita"), st.data["hud_map"], func(on): st.set_value("hud_map", on))
	_check(u, Lang.t("Spidometr"), st.data["hud_speedo"], func(on): st.set_value("hud_speedo", on))
	_option(u, Lang.t("Interfeys"), [Lang.t("Mobil (yangi)"), Lang.t("Eski (kompyuter)")], 0 if bool(st.data.get("ui_mob", true)) else 1,
		func(i): st.set_value("ui_mob", i == 0); main.hud.toast(Lang.t("Interfeys o'yin qayta ochilganda almashadi"), Color.WHITE))
	_option(u, Lang.t("Sensorli boshqaruv"), [Lang.t("Avto"), Lang.t("Doim (sichqoncha barmoq)"), Lang.t("O'chiq")], int(st.data.get("touch_ui", 0)),
		func(i): st.set_value("touch_ui", i); main.hud.toast(Lang.t("Boshqaruv o'yin qayta ochilganda almashadi"), Color.WHITE))
	_option(u, Lang.t("HUD ko'rinishi"), [Lang.t("Tungi shahar"), Lang.t("Ko'k lavha")], 0 if String(st.data.get("hud_look", "neo")) == "neo" else 1,
		func(i): st.set_value("hud_look", "neo" if i == 0 else "lavha"); main.hud.toast(Lang.t("HUD ko'rinishi o'yin qayta ochilganda almashadi"), Color.WHITE))
	_option(u, Lang.t("Asboblar paneli"), [Lang.t("To'liq"), Lang.t("Faqat tezlik")], int(st.data.get("hud_gauge", 0)), func(i): st.set_value("hud_gauge", i))
	_slider(u, Lang.t("HUD shaffofligi"), 0.0, 20.0, 1.0, float(st.data.get("hud_alpha", 8.0)), func(v): st.set_value("hud_alpha", v), " %")
	_check(u, Lang.t("Svetofor belgisi"), st.data.get("hud_signal", true), func(on): st.set_value("hud_signal", on))
	_check(u, Lang.t("Xarita burilib boradi"), st.data.get("map_rotate", true), func(on): st.set_value("map_rotate", on))
	_check(u, Lang.t("Yo'lda yorug' GPS chizig'i"), st.data.get("route_line", true), func(on): st.set_value("route_line", on))
	_check(u, Lang.t("Tugmalar yordami"), st.data["hud_help"], func(on): st.set_value("hud_help", on))
	_check(u, Lang.t("Harakatsiz turganda HUD xiralashishi"), st.data["hud_fade"], func(on): st.set_value("hud_fade", on))
	_slider(u, Lang.t("Ekran chetidan masofa"), 0.0, 64.0, 4.0, float(st.data.get("safe_area", 0.0)), func(v): st.set_value("safe_area", v), "px")
	_check(u, Lang.t("Rang ko'rmaydiganlar rejimi"), st.data["colorblind"], func(on): st.set_value("colorblind", on))
	_check(u, Lang.t("Yuqori kontrast"), st.data.get("high_contrast", false), func(on):
		st.set_value("high_contrast", on)
		_refresh())
	_check(u, Lang.t("Xato hisobotlari (anonim)"), st.data["crash_reports"], func(on): st.set_value("crash_reports", on))
	prof.visible = _set_tab == 0
	_set_switch(_set_tab, false)
	var hb := Glass.hints([["Esc", Lang.t("Ortga")], ["Tab", Lang.t("Bo'lim")]])
	Glass.place(hb, 124, 1080 - 72)
	stg.add_child(hb)
	root.set_meta("prof", prof)
	root.set_meta("pane", pane)
	if not _no_anim:
		root.modulate.a = 0.0
		create_tween().tween_property(root, "modulate:a", 1.0, Glass.T_IN)

## Sifat o'zgarishidan oldin va keyin dunyoning kadrini oladi (menyu bir lahzaga yashiriladi).
var _ba_a: Texture2D
var _ba_b: Texture2D
var _ba_busy := false
func _ba_change(apply: Callable) -> void:
	if _ba_busy:
		return
	if panel_node == null or not is_instance_valid(panel_node) or DisplayServer.get_name() == "headless":
		apply.call()
		_refresh()
		return
	_ba_busy = true
	var pn: Control = panel_node
	pn.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var a := get_viewport().get_texture().get_image()
	apply.call()
	for i in 4:
		await RenderingServer.frame_post_draw
	var b := get_viewport().get_texture().get_image()
	if is_instance_valid(pn):
		pn.visible = true
	for im in [a, b]:
		im.resize(960, 540, Image.INTERPOLATE_BILINEAR)
	_ba_a = ImageTexture.create_from_image(a)
	_ba_b = ImageTexture.create_from_image(b)
	_ba_busy = false
	_refresh()

class _BeforeAfter extends Control:
	var a: Texture2D
	var b: Texture2D
	var split := 0.5
	var _drag := false
	func _init(ta: Texture2D, tb: Texture2D) -> void:
		a = ta
		b = tb
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_HSIZE
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			_drag = e.pressed
		if (e is InputEventMouseMotion and _drag) or (e is InputEventMouseButton and e.pressed):
			split = clampf(get_local_mouse_position().x / maxf(size.x, 1.0), 0.0, 1.0)
			queue_redraw()
			accept_event()
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_texture_rect(a, r, false)
		var x := size.x * split
		var ts := Vector2(b.get_width(), b.get_height())
		draw_texture_rect_region(b, Rect2(x, 0, size.x - x, size.y), Rect2(ts.x * split, 0, ts.x * (1.0 - split), ts.y))
		draw_line(Vector2(x, 0), Vector2(x, size.y), Color(1, 1, 1, 0.9), 1.5, true)
		draw_circle(Vector2(x, size.y * 0.5), 14.0, Color(0.05, 0.07, 0.1, 0.7))
		draw_arc(Vector2(x, size.y * 0.5), 14.0, 0, TAU, 32, Color(1, 1, 1, 0.8), 1.2, true)
		var f := UI._font(Glass.MR, 600, 2)
		draw_string(f, Vector2(12, 22), Lang.t("OLDIN"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.85))
		var kw := f.get_string_size(Lang.t("KEYIN"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(f, Vector2(size.x - kw - 12, 22), Lang.t("KEYIN"), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(Glass.ICE, 0.95))

func _set_switch(i: int, anim := true) -> void:
	_set_tab = i
	for j in _set_tabs.size():
		_set_tabs[j].on = j == i
		_set_tabs[j].queue_redraw()
	for j in _set_pages.size():
		_set_pages[j].visible = j == i
	if panel_node and panel_node.has_meta("prof"):
		var prof: Control = panel_node.get_meta("prof")
		var pane: Control = panel_node.get_meta("pane")
		prof.visible = i == 0
		pane.position.y = 512 if i == 0 else 300
		if panel_node.has_meta("ba"):
			(panel_node.get_meta("ba") as Control).visible = i == 0
		if anim and not _no_anim:
			Glass.appear(pane, 0.0, 6.0)

func _input(e: InputEvent) -> void:
	if cur == "settings" and rebinding == "" and e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode == KEY_TAB:
		_set_switch(posmod(_set_tab + (-1 if e.shift_pressed else 1), SET_TABS.size()))
		get_viewport().set_input_as_handled()
		return
	if rebinding == "" or not (e is InputEventKey) or not e.pressed:
		return
	var ke := e as InputEventKey
	if ke.physical_keycode != KEY_ESCAPE or rebinding == "menu":
		main.settings.rebind(rebinding, ke.physical_keycode)
	rebinding = ""
	get_viewport().set_input_as_handled()
	_refresh()

func _tab(holder: Control, title: String) -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.name = title
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 0)
	holder.add_child(vb)
	_set_pages.append(vb)
	return vb

func _info(vb: Control, label: String, value: String) -> void:
	var r := Glass.row(8)
	r.add_child(Glass.Ico.new("check", 18.0, Glass.ICE, 2.0))
	r.add_child(Glass.lbl(value, 14, 500, Color(1, 1, 1, 0.85)))
	vb.add_child(Glass.Row.new(label, r))

func _option(vb: Control, label: String, items: Array, sel: int, cb: Callable) -> void:
	if items.size() <= 4:
		var sg := Glass.Seg.new(items, sel)
		sg.picked.connect(cb)
		vb.add_child(Glass.Row.new(label, sg))
		return
	# ko'p variant: ‹ qiymat › aylantirgich
	var r := Glass.row(6)
	var cur_i := [sel]
	var val := Glass.lbl(String(items[sel]), 14, 700)
	val.custom_minimum_size.x = 90
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for dir in [-1, 1]:
		var b := Glass.RoundBtn.new("minus" if dir < 0 else "plus", "", 32.0)
		b.pressed.connect(func():
			cur_i[0] = posmod(cur_i[0] + dir, items.size())
			val.text = String(items[cur_i[0]])
			cb.call(cur_i[0]))
		if dir < 0:
			r.add_child(b)
			r.add_child(val)
		else:
			r.add_child(b)
	vb.add_child(Glass.Row.new(label, r))

func _check(vb: Control, label: String, on: bool, cb: Callable) -> void:
	var tg := Glass.Toggle.new(on)
	tg.toggled.connect(cb)
	vb.add_child(Glass.Row.new(label, tg))

func _slider(vb: Control, label: String, mn: float, mx: float, step: float, val: float, cb: Callable, unit: String) -> void:
	var r := Glass.row(16)
	var s := Glass.slider(mn, mx, step, val)
	var vl := Glass.lbl("", 14, 500, Color(1, 1, 1, 0.8))
	vl.custom_minimum_size.x = 56
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var upd := func(v: float):
		vl.text = ("%d%%" % int(v * 100)) if unit == "%" else ("%d px" % int(v) if unit == "px" else ("%.1f%s" % [v, unit] if unit != "m" else "%d m" % int(v)))
	upd.call(val)
	s.value_changed.connect(upd)
	s.drag_ended.connect(func(_c): cb.call(s.value))
	r.add_child(s)
	r.add_child(vl)
	vb.add_child(Glass.Row.new(label, r))

# ---------- yangilanish ----------

var _upd_shown := false
func _update() -> void:
	var vb := _dialog("Yangilash", 600, 420)
	var u = main.updater
	_text(vb, "Hozirgi versiya: v" + u.VERSION)
	if u.REPO == "":
		_text(vb, "Yangilanish serveri hali ulanmagan (GitHub sahifasi sozlanmoqda). Keyingi versiyada bu tugma o'zi yangilaydi.", 16, Color(1, 0.8, 0.4))
	_upd_l = _text(vb, u.status if u.status != "" else "Tekshirish uchun tugmani bosing.", 17, UI.CYAN)
	if not u.changed.is_connected(_on_upd):
		u.changed.connect(_on_upd)
	_upd_bar = ProgressBar.new()
	_upd_bar.custom_minimum_size.y = 18
	vb.add_child(_upd_bar)
	_row(vb, Lang.t("Yangilanishni tekshirish"), func(): u.check(), u.REPO != "")
	_row(vb, "Yuklab olish va o'rnatish", func(): u.install(), u.has_update())
	_row(vb, Lang.t("Orqaga"), func():
		if can_back():
			back()
		else:
			_close())

func _on_upd(t: String) -> void:
	if _upd_l and is_instance_valid(_upd_l):
		_upd_l.text = t
	# bosh menyu ochiq bo'lsa, yangi versiya topilganda yashil belgi darhol chiqadi
	if cur == "main" and main.updater.has_update() and not _upd_shown:
		_upd_shown = true
		_refresh()
	if cur == "update" and main.updater.has_update():
		_refresh()

# ---------- telefon ----------

func toggle_phone() -> bool:
	if cur == "phone":
		hide_all()
		return false
	_phone_app = ""
	stack.clear()
	_show("phone", false)
	if panel_node:
		var ph_body: Control = panel_node.get_child(1)
		ph_body.modulate.a = 0.0
		var y0 := ph_body.offset_top
		ph_body.offset_top = y0 + 80.0
		ph_body.offset_bottom += 80.0
		var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(ph_body, "modulate:a", 1.0, 0.18)
		tw.tween_property(ph_body, "offset_top", y0, 0.32)
		tw.tween_property(ph_body, "offset_bottom", ph_body.offset_bottom - 80.0, 0.32)
	return true

const APPS := [["map", "Xarita", "X", Color(0.15, 0.6, 0.35)], ["jobs", "Ishlar", "I", Color(0.85, 0.55, 0.1)], ["bank", "Bank", "$", Color(0.1, 0.45, 0.85)],
	["msg", "Xabarlar", "@", Color(0.2, 0.75, 0.3)], ["contacts", "Qo'ng'iroq", "T", Color(0.25, 0.8, 0.45)], ["taxi", "TezTaksi", "Tx", Color(0.95, 0.8, 0.1)],
	["gallery", "Galereya", "G", Color(0.75, 0.3, 0.65)], ["docs", "Hujjatlar", "H", Color(0.45, 0.45, 0.5)], ["radio", "Radio", "R", Color(0.85, 0.25, 0.25)],
	["weather", "Ob-havo", "O", Color(0.3, 0.6, 0.95)], ["tow", "Evakuator", "E", Color(0.9, 0.4, 0.15)], ["stats", "Statistika", "S", Color(0.35, 0.35, 0.75)],
	["achv", "Yutuqlar", "Y", Color(0.85, 0.65, 0.2)], ["promo", "Promokod", "%", Color(0.6, 0.2, 0.8)], ["mulk", "Mulk va biznes", "M", Color(0.2, 0.55, 0.45)],
	["blog", "InstaToshkent", "B", Color(0.9, 0.35, 0.5)], ["food", "Yetkazish", "Y", Color(0.95, 0.45, 0.2)], ["games", "O'yinlar", "?", Color(0.3, 0.3, 0.9)],
	["ypx", "YPX", "!", Color(0.85, 0.25, 0.25)], ["sozlama", "Sozlamalar", "*", Color(0.4, 0.42, 0.46)]]

## Telefon bosh ekrani: joriy missiya chizig'i + bugungi 3 vazifa kartasi (shisha maslahatlari 65, 94).
func _phone_today(body: VBoxContainer) -> void:
	var st = main.state
	body.add_child(Glass.gap(10))
	var m: Dictionary = main.story.current() if main.story != null else {}
	if not m.is_empty():
		var mp := Glass.Pane.new(Vector2(14, 10), Color(1, 1, 1, 0.06), 16.0, 4.0, Glass.ICE)
		var mr := Glass.row(10)
		mr.add_child(Glass.Ico.new("flag", 18.0, Glass.ICE))
		var mc := Glass.col(2)
		mc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mc.add_child(Glass.cap(Lang.t("Missiya").to_upper(), 10, Glass.ICE))
		var ml := Glass.lbl(Lang.t(String(m.get("t", ""))), 14, 600)
		ml.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		ml.clip_text = true
		mc.add_child(ml)
		mr.add_child(mc)
		mp.add_child(mr)
		body.add_child(mp)
	var dr := Glass.row(8)
	for d in main.econ.ensure_dailies():
		var have := int(d["have"])
		var need := maxi(1, int(d["need"]))
		var done := have >= need
		var dp := Glass.Pane.new(Vector2(10, 10), Color(1, 1, 1, 0.05 if not done else 0.08), 14.0, 4.0, Glass.MONEY if done else Glass.ICE)
		dp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dp.tooltip_text = "%s · %s so'm" % [Lang.t(String(d["text"])), UI.fmt(main.econ.price(int(d["reward"])))]
		var dc := Glass.col(6)
		var top := Glass.row(6)
		top.add_child(Glass.Ico.new("check" if done else String(main.econ.DAILY_ICON.get(String(d["kind"]), "star")), 18.0, Glass.MONEY if done else Color.WHITE))
		var pl := Glass.lbl("%d/%d" % [mini(have, need), need], 12, 600, Glass.MONEY if done else Glass.SUB)
		pl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		top.add_child(pl)
		dc.add_child(top)
		var tl := Glass.lbl(Lang.t(String(d["text"])), 11, 500, Color(1, 1, 1, 0.78))
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tl.max_lines_visible = 2
		tl.custom_minimum_size = Vector2(60, 30)
		dc.add_child(tl)
		dc.add_child(Glass.Bar.new(float(have) / float(need), Glass.MONEY if done else Glass.ICE))
		dp.add_child(dc)
		dr.add_child(dp)
	body.add_child(dr)

func _squircle(c: Color, r := 16) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(r)
	sb.corner_detail = 10
	return sb

func _phone() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	panel_node = root
	var st = main.state
	var ph = main.phone
	var case_c: Color = ph.CASES[clampi(int(st.phone_case), 0, ph.CASES.size() - 1)][1]
	var wall: Array = ph.WALLS[clampi(int(st.phone_wall), 0, ph.WALLS.size() - 1)]
	# shisha telefon (maket 07): ramkasiz qora shisha, ipak ip qirra, orqada dunyo ko'rinadi
	var shr := Glass.shade(Vector2(-1, 0), 0.55, 0.0, 0.55)
	UI.anchor(shr, 0.55, 0, 1, 1, 0, 0, 0, 0)
	root.add_child(shr)
	# Ko'k lavha (176): telefon korpusi ko'k emal, qirrasi oq-ingichka (g'ilof rangi bilan aralash)
	var neo := Neo.active(main)
	var body_p := Glass.Pane.new(Vector2(10, 10), Color(0.055, 0.065, 0.1, 0.96) if neo else Color(0.085, 0.24, 0.5, 0.95), 44.0, 4.0,
		Color(1, 1, 1, 0.18) if neo else Color(case_c, 1.0).lerp(Color(0.96, 0.95, 0.91), 0.6))
	UI.anchor(body_p, 1, 0.5, 1, 0.5, -440, -400, -60, 400)
	if neo:
		# Tungi shahar telefoni: qora ramka (g'ilof rangida ingichka qirra) va tepada "orolcha"
		var bez := Panel.new()
		var bzs := StyleBoxFlat.new()
		bzs.bg_color = Color(0.02, 0.02, 0.03, 1.0)
		bzs.set_corner_radius_all(56)
		bzs.border_color = Color(case_c, 0.55).lerp(Color(0.25, 0.27, 0.32, 1.0), 0.5)
		bzs.set_border_width_all(3)
		bzs.shadow_color = Color(0, 0, 0, 0.5)
		bzs.shadow_size = 24
		bzs.anti_aliasing = true
		bez.add_theme_stylebox_override("panel", bzs)
		bez.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UI.anchor(bez, 1, 0.5, 1, 0.5, -452, -412, -48, 412)
		root.add_child(bez)
		root.call_deferred("add_child", _pill())
	body_p.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(body_p)
	var screen := Control.new()
	screen.clip_contents = true
	body_p.add_child(screen)
	var bg := TextureRect.new()
	bg.texture = ph.wallpaper(clampi(int(st.phone_wall), 0, ph.WALLS.size() - 1))
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.modulate = Color(1, 1, 1, 0.10)   # o'z fon rasmi faqat sezilar-sezilmas tus beradi
	screen.add_child(bg)
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 16
	vb.offset_right = -16
	vb.offset_top = 6
	vb.offset_bottom = -8
	vb.add_theme_constant_override("separation", 10)
	screen.add_child(vb)
	# holat qatori: vaqt | aloqa, operator, batareya (faqat telefonda, 47-maslahat)
	var bar := Glass.row(6)
	vb.add_child(bar)
	var h := int(st.hour)
	bar.add_child(Glass.lbl("%02d:%02d" % [h, int((st.hour - h) * 60)], 13, 600))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(sp)
	var bat: int = ph.battery()
	if st.sim:
		bar.add_child(Glass.Ico.new("signal", 14.0, Color(1, 1, 1, 0.8)))
	bar.add_child(Glass.lbl(("LOLA 5G · %d%%" % bat if neo else "UZ-Mobile") if st.sim else Lang.t("SIM yo'q"), 12, 700, Color(1, 1, 1, 0.85)))
	bar.add_child(Glass.Ico.new("battery", 16.0, Glass.DANGER if bat <= 15 else Color(1, 1, 1, 0.8)))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	sc.add_child(body)
	if _phone_app == "":
		var gap0 := Control.new()
		gap0.custom_minimum_size.y = 26
		body.add_child(gap0)
		# 177: tepada oq emal lavha: soat, kun, sana, ob-havo
		var cpl := PanelContainer.new()
		var csb := StyleBoxFlat.new()
		csb.bg_color = Color(0, 0, 0, 0) if neo else Color(0.96, 0.95, 0.91, 0.97)
		csb.set_corner_radius_all(12)
		csb.border_color = Color(0.114, 0.31, 0.612, 0.85)
		csb.set_border_width_all(0 if neo else 2)
		csb.content_margin_top = 8
		csb.content_margin_bottom = 10
		cpl.add_theme_stylebox_override("panel", csb)
		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 0)
		cpl.add_child(cvb)
		body.add_child(cpl)
		var clock := Glass.lbl("%02d:%02d" % [h, int((st.hour - h) * 60)], 58, 300, Color.WHITE if neo else Color(0.075, 0.22, 0.46))
		if neo:
			clock.add_theme_font_override("font", UI.title_font(700))
			clock.add_theme_font_size_override("font_size", 64)
		clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cvb.add_child(clock)
		var dl := Glass.lbl("%s · %d-kun · %d°" % [Lang.t(WEEK[(int(st.day) + 5) % 7]).to_upper(), int(st.day), _temp()], 13, 700, Color(1, 1, 1, 0.75) if neo else Color(0.075, 0.22, 0.46, 0.8))
		dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cvb.add_child(dl)
		_phone_today(body)
		# oxirgi xabar: bitta shisha karta
		var last: Array = []
		if main.hud.get("diary") != null:
			for e in main.hud.diary:
				if String(e[1]) in ["msg", "call", "info"] or String(e[2]) != "":
					last = e
		if not last.is_empty():
			var np := Glass.Pane.new(Vector2(16, 12), Color(1, 1, 1, 0.06), 18.0, 4.0, Glass.ICE)
			var nc := Glass.col(4)
			var nr := Glass.row(8)
			nr.add_child(Glass.Ico.new("bubble", 16.0, Glass.ICE))
			var who := String(last[2]) if String(last[2]) != "" else Lang.t("Xabar")
			var wl := Glass.lbl(who, 13, 700)
			wl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nr.add_child(wl)
			nr.add_child(Glass.lbl("%02d:%02d" % [int(last[0]), int(fmod(float(last[0]), 1.0) * 60)], 11, 500, Glass.SUB))
			nc.add_child(nr)
			var tl := Glass.lbl(String(last[3]), 13, 400, Color(1, 1, 1, 0.82))
			tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tl.max_lines_visible = 2
			nc.add_child(tl)
			np.add_child(nc)
			body.add_child(np)
		var gap := Control.new()
		gap.custom_minimum_size.y = 8
		body.add_child(gap)
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 14)
		body.add_child(grid)
		for app in APPS:
			grid.add_child(_app_icon(app, int(ph.unread) if app[0] == "msg" else (main.state.unpaid.size() if app[0] == "ypx" else 0)))
	else:
		var head := HBoxContainer.new()
		body.add_child(head)
		var bk := UI.btn("<", func():
			_phone_app = ""
			_refresh(), 18)
		bk.custom_minimum_size = Vector2(44, 40)
		head.add_child(bk)
		for app in APPS:
			if app[0] == _phone_app:
				head.add_child(Glass.Ico.new(String(APP_ICO.get(String(app[0]), "info")), 22.0, Glass.ICE))
				var tl := UI.title(Lang.t(String(app[1])), 20, Color.WHITE)
				tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				head.add_child(tl)
		_phone_body(body)
		_phone_glassify(body)
		_phone_fit(body, true)
	# pastki "uy" chizig'i
	var home := Button.new()
	home.flat = true
	home.custom_minimum_size = Vector2(0, 22)
	home.tooltip_text = Lang.t("Yopish") + " (TAB)"
	for stn in ["normal", "hover", "pressed", "focus"]:
		home.add_theme_stylebox_override(stn, StyleBoxEmpty.new())
	var hbar := ColorRect.new()
	hbar.color = Color(1, 1, 1, 0.55)
	hbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.anchor(hbar, 0.5, 0.5, 0.5, 0.5, -60, -2, 60, 2)
	home.add_child(hbar)
	home.pressed.connect(func():
		if _phone_app != "":
			_phone_app = ""
			_refresh()
		else:
			_close())
	vb.add_child(home)

const DOCK := ["contacts", "msg", "map", "bank"]

## Telefon ekraniga sig'dirish: uzun tugmalar qatorlarga bo'linadi, ilova nomi takrorlanmaydi.
func _phone_fit(n: Node, first := false) -> void:
	var dropped := not first
	for c in n.get_children():
		if first and c.get_index() == 0:
			continue
		if not dropped and c is Label and c.get_index() <= 1:
			c.visible = false
			dropped = true
		if c is Button:
			(c as Button).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			(c as Button).custom_minimum_size.x = 0
			(c as Button).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			(c as Button).add_theme_font_size_override("font_size", 15)
		elif c is Label and (c as Label).autowrap_mode == TextServer.AUTOWRAP_OFF and not c.has_meta("nowrap"):
			(c as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if c is Container:
			_phone_fit(c)

## Taxminiy havo harorati: fasl, kun vaqti va ob-havoga qarab.
func _temp() -> int:
	var st = main.state
	var base: float = {"Qish": 3.0, "Bahor": 18.0, "Yoz": 34.0, "Kuz": 17.0}.get(String(main.world.season()), 22.0)
	var day_k := sin((float(st.hour) - 9.0) / 24.0 * TAU)
	var w: String = main.weather.weather
	var adj := -5.0 if w in ["Yomg'ir", "Qor", "Bulutli"] else 0.0
	return int(round(base + day_k * 6.0 + adj))

const APP_ICO := {"map": "map", "jobs": "hand", "bank": "wallet", "msg": "bubble", "contacts": "phone", "taxi": "taxi",
	"gallery": "camera", "docs": "id", "radio": "music", "weather": "globe", "tow": "car", "stats": "sliders", "achv": "star",
	"promo": "key", "mulk": "home", "blog": "user", "food": "bread", "games": "pad", "ypx": "police", "sozlama": "gear"}

## Shisha ilova belgisi: yupqa halqali yumaloq shisha, ichida oq chiziqli belgi, qizil son-nishon.
func _app_icon(app: Array, badge: int, label := true) -> Control:
	var id: String = app[0]
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var ic := _GlassApp.new(String(APP_ICO.get(id, "info")), badge)
	ic.custom_minimum_size = Vector2(56, 56)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ic.tooltip_text = Lang.t(String(app[1]))
	ic.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			# 178: lavha bir marta ichkariga botib chiqadi, keyin ilova ochiladi
			ic.pivot_offset = ic.size * 0.5
			var tw := ic.create_tween()
			tw.tween_property(ic, "scale", Vector2(0.88, 0.88), 0.06)
			tw.tween_property(ic, "scale", Vector2.ONE, 0.08)
			tw.tween_callback(func(): _open_app(id)))
	box.add_child(ic)
	if label:
		var l := Glass.lbl(Lang.t(String(app[1])), 11, 500, Color(1, 1, 1, 0.78))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.custom_minimum_size.x = 70
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		box.add_child(l)
	return box

## Telefon tepasidagi qora "orolcha" (Tungi shahar).
func _pill() -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.0, 0.0, 0.0, 1.0)
	sb.set_corner_radius_all(16)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.anchor(p, 1, 0.5, 1, 0.5, -250 - 60, -392, -250 + 60, -362)
	return p

class _GlassApp extends Control:
	var kind := "info"
	var badge := 0
	var hv := false
	func _init(k: String, b: int) -> void:
		kind = k
		badge = b
		mouse_entered.connect(func(): hv = true; queue_redraw())
		mouse_exited.connect(func(): hv = false; queue_redraw())
	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) * 0.5 - 1.0
		# 176: ilova belgisi ko'k lavha kvadratchada (oq ichki chiziq, 2 ta parchin)
		var rr := Rect2(Vector2(1, 1), size - Vector2(2, 2))
		var neo := bool(Engine.get_meta("ui_neo", false))
		var sb := StyleBoxFlat.new()
		sb.bg_color = (Color(0.07, 0.094, 0.141, 0.95).lightened(0.08 if hv else 0.0)) if neo else Color(0.114, 0.31, 0.612).lightened(0.1 if hv else 0.0)
		sb.set_corner_radius_all(14 if neo else 11)
		if neo:
			sb.border_color = Color(0.0, 0.94, 1.0, 0.7) if hv else Color(1, 1, 1, 0.12)
			sb.set_border_width_all(1)
		sb.shadow_color = Color(0, 0, 0, 0.25)
		sb.shadow_size = 4
		sb.shadow_offset = Vector2(0, 2)
		draw_style_box(sb, rr)
		var ln := StyleBoxFlat.new()
		ln.draw_center = false
		ln.set_border_width_all(1)
		ln.border_color = Color(0.96, 0.95, 0.91, 0.9 if hv else 0.6)
		ln.set_corner_radius_all(8)
		if not neo:
			draw_style_box(ln, rr.grow(-4.0))
		var icol := (Color(1.0, 0.72, 0.0) if hv else Color(0.0, 0.94, 1.0)) if neo else (Color(1.0, 0.85, 0.3) if hv else Color(0.96, 0.95, 0.91))
		Glass.LineIcons.draw(self, kind, c, r * 0.78, icol, 1.6)
		if badge > 0:
			var bc := c + Vector2(r * 0.72, -r * 0.72)
			draw_circle(bc, 9.0, Color(1.0, 0.36, 0.36))
			var f := get_theme_default_font()
			var t := str(mini(badge, 9))
			draw_string(f, bc + Vector2(-3.5, 4.5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)

func _widget(title: String, value: String, accent: Color) -> Control:
	var p := PanelContainer.new()
	var sb := _squircle(Color(0.02, 0.03, 0.06, 0.45), 22)
	sb.set_content_margin_all(12)
	sb.border_width_left = 3
	sb.border_color = accent
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var vb := VBoxContainer.new()
	p.add_child(vb)
	var t := UI.lbl(title.to_upper(), 11, Color(0.8, 0.85, 0.95), false)
	t.add_theme_font_override("font", UI.body_font(800))
	vb.add_child(t)
	var v := UI.title(value, 17, Color.WHITE)
	v.clip_text = true
	vb.add_child(v)
	return p

func _open_app(id: String) -> void:
	if id == "docs":
		_clear()   # telefon xira fonga tushmasin
		await RenderingServer.frame_post_draw
		_show("docs", false)
		return
	if id == "map":
		hide_all()
		main.hud.toggle_bigmap()
		return
	_phone_app = id
	if id == "msg":
		main.phone.clear_unread()
	_refresh()

func _need_sim(body: Control) -> bool:
	if main.state.sim:
		return true
	_text(body, "Bu ilova uchun SIM karta kerak. Mobil aloqa do'koniga boring (pasport bilan).", 16, Color(1, 0.6, 0.4))
	return false

## Telefon ilovalari bitta shisha uslubida (65-68-maslahat): sarlavha takrori olib tashlanadi,
## eski neon/oltin ranglar muzli zangori va pul yashiliga, tugmalar shisha qatorlarga o'tadi.
func _phone_glassify(body: Control) -> void:
	var first := true
	for c in body.get_children():
		if c == body.get_child(0):
			continue   # orqaga tugmasi va sarlavha qatori
		if first and c is Label and (c as Label).get_theme_font_size("font_size") >= 22:
			c.queue_free()
			first = false
			continue
		first = false
	for n in body.find_children("*", "Label", true, false):
		var l := n as Label
		var fs := l.get_theme_font_size("font_size")
		var col := l.get_theme_color("font_color")
		l.add_theme_font_override("font", Glass.font(300 if fs >= 26 else 500))
		if col.is_equal_approx(UI.NEON) or col.is_equal_approx(UI.CYAN):
			l.add_theme_color_override("font_color", Glass.ICE)
		elif col.is_equal_approx(UI.GOLD):
			l.add_theme_color_override("font_color", Glass.MONEY if "so'm" in l.text else Color(1.0, 0.82, 0.4))
		elif col.g > 0.9 and col.r < 0.6:
			l.add_theme_color_override("font_color", Glass.MONEY)
		elif col.r > 0.95 and col.g < 0.7:
			l.add_theme_color_override("font_color", Glass.DANGER.lightened(0.2))
	var th := Glass.theme()
	for n in body.find_children("*", "Button", true, false):
		var b := n as Button
		if b is Glass.RoundBtn or b.flat or b.get_class() != "Button" or b.get_script() != null:
			continue
		for stn in ["normal", "hover", "pressed", "focus", "disabled"]:
			var sb := (th.get_stylebox(stn, "Button") as StyleBoxFlat).duplicate() as StyleBoxFlat
			sb.content_margin_left = 14
			sb.content_margin_right = 14
			sb.content_margin_top = 8
			sb.content_margin_bottom = 8
			b.add_theme_stylebox_override(stn, sb)
		b.add_theme_font_override("font", Glass.font(500))
		b.add_theme_font_size_override("font_size", mini(b.get_theme_font_size("font_size"), 15))
		b.add_theme_color_override("font_color", Glass.TXT)
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = maxf(38.0, b.custom_minimum_size.y * 0.85)

## Hamyon grafigi (68-maslahat): oxirgi 30 amaldan keyingi qoldiq ingichka chiziq bilan,
## ostida yashil yoki qizil yumshoq to'ldirish.
class _WalletGraph extends Control:
	var pts: Array = []
	func _init(money: int, log_a: Array) -> void:
		custom_minimum_size = Vector2(0, 90)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bal := float(money)
		pts = [bal]
		for e in log_a:
			bal -= float(e["sum"])
			pts.push_front(bal)
	func _draw() -> void:
		if pts.size() < 2:
			return
		var mn: float = pts.min()
		var mx: float = pts.max()
		if mx - mn < 1.0:
			mx = mn + 1.0
		var w := size.x
		var h := size.y - 8.0
		var up: bool = float(pts[-1]) >= float(pts[0])
		var col := Glass.MONEY if up else Glass.DANGER
		var line := PackedVector2Array()
		for i in pts.size():
			line.append(Vector2(w * float(i) / float(pts.size() - 1), 4.0 + h * (1.0 - (float(pts[i]) - mn) / (mx - mn))))
		var poly := line.duplicate()
		poly.append(Vector2(w, size.y))
		poly.append(Vector2(0, size.y))
		var cols := PackedColorArray()
		for i in poly.size():
			cols.append(Color(col, 0.16 if i < line.size() else 0.0))
		draw_polygon(poly, cols)
		draw_polyline(line, Color(col, 0.95), 1.6, true)
		draw_circle(line[-1], 3.5, col)
		draw_line(Vector2(0, size.y - 0.5), Vector2(w, size.y - 0.5), Glass.LINE, 1.0)

## Kontakt avatari (67-maslahat): ism bosh harfli dumaloq, rang ismdan, yonida munosabat nuqtasi.
class _Avatar extends Control:
	var t := ""
	var c := Color.WHITE
	var rel := -1.0
	func _init(name_t: String, relation := -1.0, px := 40.0) -> void:
		t = name_t.left(1).to_upper()
		c = Color.from_hsv(float(absi(hash(name_t)) % 360) / 360.0, 0.45, 0.6)
		rel = relation
		custom_minimum_size = Vector2(px, px)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var r := size.y / 2.0
		var o := Vector2(r, r)
		draw_circle(o, r, Color(c, 0.85))
		draw_arc(o, r, 0.0, TAU, 40, Color(1, 1, 1, 0.35), 1.0, true)
		var f := Glass.font(500)
		var fs := int(r * 0.95)
		var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, o + Vector2(-tw / 2.0, fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		if rel >= 0.0:
			var dc := Glass.MONEY if rel > 0.66 else (Color(1.0, 0.8, 0.3) if rel > 0.33 else Glass.DANGER)
			draw_circle(o + Vector2(r * 0.72, r * 0.72), 5.0, Color(0.05, 0.07, 0.1))
			draw_circle(o + Vector2(r * 0.72, r * 0.72), 3.6, dc)

## Ish jadvali (86): smena tanlash; smenada bajarilgan ish +20%, boshlanganda SMS keladi.
const SHIFT_JOBS := ["taxi", "delivery", "damoq", "truck", "ambulance", "patrol"]
func _shift_block(body: Control) -> void:
	var st = main.state
	body.add_child(Glass.cap(Lang.t("Ish jadvali").to_upper(), 11))
	var sh: Dictionary = st.shift
	if sh.is_empty():
		_text(body, "Smena tanlanmagan. Doimiy smenada ishlasangiz har kuni +20% va SMS eslatma.", 14, Color(0.7, 0.8, 0.9))
	else:
		var nm := String(main.jobs.SHIFTS[int(sh.get("si", 0))][0])
		_text(body, "%s · %s %02d:00–%02d:00 · %d kun ketma-ket%s" % [main.jobs._title(String(sh["job"])), Lang.t(nm), int(sh["h0"]), int(sh["h1"]) % 24,
			int(sh.get("days", 0)), ("  · " + Lang.t("bugun bajarildi")) if int(sh.get("done_day", -1)) == int(st.day) else ""], 15, UI.GOLD)
	var cur_j := String(sh.get("job", ""))
	var ji := SHIFT_JOBS.find(cur_j)
	_row(body, "%s: %s" % [Lang.t("Ish"), main.jobs._title(SHIFT_JOBS[(ji + 1) % SHIFT_JOBS.size()]) if sh.is_empty() else main.jobs._title(cur_j)] + "  ↻", func():
		var nj: String = SHIFT_JOBS[(ji + 1) % SHIFT_JOBS.size()]
		main.jobs.set_shift(nj, int(sh.get("si", 0)))
		Sound.ui("ui_click")
		_refresh())
	if not sh.is_empty():
		_row(body, "%s: %s  ↻" % [Lang.t("Smena"), Lang.t(String(main.jobs.SHIFTS[int(sh.get("si", 0))][0]))], func():
			main.jobs.set_shift(cur_j, (int(sh.get("si", 0)) + 1) % main.jobs.SHIFTS.size())
			Sound.ui("ui_click")
			_refresh())
		_row(body, Lang.t("Jadvalni bekor qilish"), func():
			main.jobs.set_shift("", 0)
			_refresh())

func _phone_body(body: Control) -> void:
	var st = main.state
	match _phone_app:
		"jobs":
			body.add_child(UI.lbl(Lang.t("Ishlar"), 24, UI.NEON))
			if not _need_sim(body):
				return
			if main.jobs.active():
				_text(body, "Hozirgi ish: " + main.jobs.task_text(), 16, UI.GOLD)
				_row(body, Lang.t("Ishni tugatish"), func():
					main.jobs.stop(true)
					_refresh())
			if main.jobs.last_kind != "" and not main.jobs.active():
				var lk: String = main.jobs.last_kind
				_row(body, "↻ Qayta urinish: " + main.jobs._title(lk), func():
					main.jobs.start(lk)
					if main.jobs.active():
						_close())
			for j in [["race", "Ko'cha poygasi (95 s)", "350 000 so'm"], ["drift", "Drift musobaqasi (60 s)", "ochko × 100 so'm"],
					["fire", "O't o'chiruvchi", "250 000 so'm"], ["truck", "Yuk tashish (Chorsu → ombor)", "220 000 so'm"],
					["patrol", "Militsiya patruli (guvohnoma kerak)", "180 000 so'm"], ["journalist", "Jurnalist: surat", "90 000 so'm"],
					["taxi", "Taksi (o'z mashinangizda)", "12 000+ so'm"], ["delivery", "Yetkazib berish (Pochtadan)", "20 000+ so'm, vaqtga"],
					["damoq", "Damoq yo'nalishi (4 bekat)", "60 000 so'm"], ["ambulance", "Tez yordam", "150 000 so'm + bonus"], ["wedding", "To'y korteji", "400 000 so'm, ehtiyot bo'ling"]]:
				var k: String = j[0]
				var opn: bool = main.jobs.open_now(k)
				var mark := "" if String(st.shift.get("job", "")) != k else "  · " + Lang.t("smenam")
				_row(body, "%s%s\n%s · %s%s" % [j[1], mark, j[2], main.jobs.hours_text(k), "" if opn else " · " + Lang.t("yopiq")], func():
					main.jobs.start(k)
					if main.jobs.active():
						_close())
			_shift_block(body)
			_text(body, "Ish olish uchun mashinada bo'ling. Guvohnomasiz haydash: militsiya ko'rsa quvadi.", 14, Color(0.6, 0.7, 0.8))
		"bank":
			body.add_child(UI.lbl(Lang.t("Bank"), 24, UI.NEON))
			body.add_child(UI.lbl(UI.fmt(st.money) + " so'm", 28, UI.GOLD))
			body.add_child(_WalletGraph.new(int(st.money), st.bank_log))
			_text(body, "Karta: 8600 %s · $%d" % [str(st.phone_number).right(9) if st.sim else "**** ****", int(st.usd)], 14, Color(0.7, 0.8, 0.9))
			var econ = main.econ
			var due: int = econ.fines_total()
			if due > 0:
				_row(body, "Jarimalar (%d): %s so'm" % [st.unpaid.size(), UI.fmt(due)], func():
					econ.pay_all_fines()
					_refresh())
			var bsum := 0
			for b in st.bills:
				bsum += int(b["sum"])
			if bsum > 0:
				_row(body, "Kommunal: %s so'm" % UI.fmt(bsum), func():
					econ.pay_bills()
					_refresh())
			if int(st.tax_due) > 0:
				_row(body, "Soliq: %s so'm" % UI.fmt(int(st.tax_due)), func():
					econ.pay_tax()
					_refresh())
			if st.loan.is_empty():
				for i in econ.LOAN_SIZES.size():
					var li: int = i
					_row(body, "Kredit: %s so'm (%d%%, %d kun)" % [UI.fmt(econ.LOAN_SIZES[i]), int(econ.LOAN_RATE * 100), econ.LOAN_DAYS], func():
						econ.take_loan(li)
						_refresh())
			else:
				_row(body, "Kreditni to'lash: %s so'm (%d-kungacha)" % [UI.fmt(int(st.loan["left"])), int(st.loan["due"])], func():
					econ.repay_loan()
					_refresh())
			_text(body, "Pul o'tkazish", 15, UI.CYAN)
			var tr := HFlowContainer.new()
			for to in ["Ona", "Sardor"]:
				var tname: String = to
				tr.add_child(UI.btn("%s: 200 000" % tname, func():
					_toast(main.style.transfer(tname, 200000))
					_refresh(), 14))
			body.add_child(tr)
			_text(body, "Dollar kursi: %s so'm" % UI.fmt(int(econ.usd_rate())), 15, UI.CYAN)
			var ex := HBoxContainer.new()
			ex.add_child(UI.btn("$100 olish", func():
				econ.exchange(true, 100)
				_refresh(), 14))
			ex.add_child(UI.btn("$100 sotish", func():
				econ.exchange(false, 100)
				_refresh(), 14))
			body.add_child(ex)
			for e in st.bank_log.slice(0, 14):
				var s: int = e["sum"]
				_text(body, "%s%s  ·  %s" % ["+" if s >= 0 else "", UI.fmt(s), e["text"]], 15, Color(0.5, 1, 0.6) if s >= 0 else Color(1, 0.6, 0.5))
		"msg":
			body.add_child(UI.lbl(Lang.t("Xabarlar"), 24, UI.NEON))
			for m in st.messages.slice(0, 15):
				var mr := Glass.row(10)
				var av := _Avatar.new(String(m["from"]), -1.0, 34.0)
				av.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
				mr.add_child(av)
				var bp := Glass.Pane.new(Vector2(12, 8), Color(1, 1, 1, 0.06), 14.0, 4.0, Glass.ICE)
				bp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var bc := Glass.col(2)
				bc.add_child(Glass.lbl(String(m["from"]), 12, 700, Glass.ICE))
				var tl := Glass.lbl(String(m["text"]), 14, 400, Color(1, 1, 1, 0.88))
				tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				tl.custom_minimum_size.x = 180
				bc.add_child(tl)
				bp.add_child(bc)
				mr.add_child(bp)
				body.add_child(mr)
		"docs":
			body.add_child(UI.lbl(Lang.t("Hujjatlar"), 24, UI.NEON))
			_text(body, "%s: %s" % [Lang.t("Pasport"), Lang.t("bor") if st.passport else Lang.t("yo'q")], 17, Color(0.5, 1, 0.6) if st.passport else Color(1, 0.6, 0.5))
			if not st.id_card.is_empty():
				var idc: Dictionary = st.id_card
				var cardp := PanelContainer.new()
				cardp.custom_minimum_size.x = 260
				var csb := StyleBoxFlat.new()
				csb.bg_color = Color(0.83, 0.91, 0.93)
				csb.set_corner_radius_all(12)
				csb.content_margin_left = 12
				csb.content_margin_right = 12
				csb.content_margin_top = 8
				csb.content_margin_bottom = 8
				cardp.add_theme_stylebox_override("panel", csb)
				var chb := HBoxContainer.new()
				cardp.add_child(chb)
				if FileAccess.file_exists("user://id_photo.png"):
					var pimg := Image.load_from_file("user://id_photo.png")
					if pimg:
						var tr := TextureRect.new()
						tr.texture = ImageTexture.create_from_image(pimg)
						tr.custom_minimum_size = Vector2(62, 80)
						tr.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
						tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
						tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
						chb.add_child(tr)
				var cvb := VBoxContainer.new()
				cvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				chb.add_child(cvb)
				cvb.add_child(UI.lbl("ID KARTA · %s" % idc.get("no", ""), 13, Color(0.1, 0.3, 0.38), false))
				cvb.add_child(UI.lbl("%s %s" % [idc.get("fam", ""), idc.get("ism", "")], 16, Color(0.05, 0.08, 0.12), false))
				cvb.add_child(UI.lbl("%s · %s" % [idc.get("ota", ""), idc.get("birth", "")], 12, Color(0.2, 0.25, 0.3), false))
				cvb.add_child(UI.lbl("JShShIR %s · %s gacha" % [idc.get("pinfl", ""), idc.get("until", "")], 12, Color(0.2, 0.25, 0.3), false))
				for cl in cvb.get_children():
					(cl as Label).autowrap_mode = TextServer.AUTOWRAP_OFF
					(cl as Label).custom_minimum_size.x = 180
				body.add_child(cardp)
			_text(body, "%s: %s" % [Lang.t("SIM karta"), st.phone_number if st.sim else Lang.t("yo'q")], 17, Color(0.5, 1, 0.6) if st.sim else Color(1, 0.6, 0.5))
			_text(body, "%s: %s" % [Lang.t("Haydovchilik guvohnomasi"), Lang.t("bor") if st.licence else Lang.t("yo'q")], 17, Color(0.5, 1, 0.6) if st.licence else Color(1, 0.6, 0.5))
			_text(body, "Mashinalar: " + ", ".join(st.owned.map(func(i): return String(CarFactory.SPECS[i]["name"]))), 16)
			_text(body, "Jarimalar: %d marta · Qamoq: %d marta" % [int(st.stats.get("fines", 0)), int(st.stats.get("prison", 0))], 16)
			_text(body, "Bajarilgan ishlar: taksi %d, yetkazish %d, Damoq %d, tez yordam %d, to'y %d" % [int(st.stats.get("taxi", 0)), int(st.stats.get("delivery", 0)), int(st.stats.get("damoq", 0)), int(st.stats.get("ambulance", 0)), int(st.stats.get("wedding", 0))], 15)
		"ypx":
			# YPX jarimalari (51-maslahat): har biri shisha karta, kamera surati bo'lsa ko'rinadi
			body.add_child(UI.lbl("YPX", 24, UI.NEON))
			if st.unpaid.is_empty():
				body.add_child(Glass.Ico.new("check", 40.0, Glass.MONEY, 1.6))
				_text(body, "To'lanmagan jarima yo'q. Yo'lingiz ochiq bo'lsin!", 15, Color(0.5, 1, 0.6))
			var tot := 0
			for i in st.unpaid.size():
				var f: Dictionary = st.unpaid[i]
				var fp := Glass.Pane.new(Vector2(12, 10), Color(1, 1, 1, 0.05), 16.0, 4.0, Glass.DANGER)
				var fc := Glass.col(6)
				var ph_path := String(f.get("photo", ""))
				if ph_path != "" and FileAccess.file_exists(ph_path):
					var im := Image.load_from_file(ph_path)
					if im:
						var tr := TextureRect.new()
						tr.texture = ImageTexture.create_from_image(im)
						tr.custom_minimum_size = Vector2(0, 110)
						tr.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
						tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
						tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
						fc.add_child(tr)
				var fr := Glass.row(10)
				fr.add_child(Glass.Ico.new("camera", 18.0, Glass.DANGER, 1.6))
				var ft := Glass.lbl(String(f["text"]), 14, 500)
				ft.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				ft.custom_minimum_size.x = 150
				ft.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				fr.add_child(ft)
				fc.add_child(fr)
				var fr2 := Glass.row(10)
				var disc := int(st.day) <= int(f.get("disc_until", -1))
				var fsum := int(f["sum"]) / 2 if disc else int(f["sum"])
				var sl := Glass.lbl("%s so'm" % UI.fmt(fsum), 16, 500, Glass.DANGER.lightened(0.2))
				sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				fr2.add_child(sl)
				var dl2 := Glass.lbl("-50%% · %d-%s" % [int(f["disc_until"]), Lang.t("kungacha")], 12, 500, Glass.MONEY) if disc else Glass.lbl("%d-%s" % [int(f.get("due", 0)), Lang.t("kungacha")], 12, 500, Glass.SUB)
				dl2.set_meta("nowrap", true)
				sl.set_meta("nowrap", true)
				fr2.add_child(dl2)
				fc.add_child(fr2)
				var fi: int = i
				var pb := _row(fc, Lang.t("To'lash"), func():
					main.econ.pay_fine(fi)
					_refresh(), int(st.money) >= fsum)
				if Neo.active(main):
					Neo.gold(pb)
				fp.add_child(fc)
				body.add_child(fp)
			tot = main.econ.fines_total()
			if st.unpaid.size() > 1:
				var ab := _row(body, "%s: %s so'm" % [Lang.t("Hammasini to'lash"), UI.fmt(tot)], func():
					main.econ.pay_all_fines()
					_refresh(), int(st.money) >= tot)
				if Neo.active(main):
					Neo.gold(ab)
		"stats":
			body.add_child(UI.lbl("Statistika", 24, UI.NEON))
			_text(body, "Unvon: %s" % main.econ.title(), 18, UI.GOLD)
			_text(body, "Obro': %d" % int(st.rep), 16)
			_text(body, "Kayfiyat: %s (%d) · vazn %.1f kg" % [main.style.mood_name(), int(st.mood), float(st.weight)], 15, UI.NEON)
			for line in main.acts.skills_text():
				_text(body, line, 14, UI.CYAN)
			_text(body, "%d-kun · narxlar indeksi %.1f%%" % [st.day, float(st.price_k) * 100.0], 15)
			for k in ["taxi", "delivery", "damoq", "ambulance", "wedding", "fines", "prison", "osh"]:
				_text(body, "%s: %d" % [{"taxi": "Taksi", "delivery": "Yetkazish", "damoq": "Damoq", "ambulance": "Tez yordam", "wedding": "To'y korteji", "fines": "Jarimalar", "prison": "Qamoq", "osh": "Palov"}[k], int(st.stats.get(k, 0))], 15)
			if not st.daily.is_empty():
				_text(body, "Kundalik vazifa: %s (%d/%d)" % [st.daily["text"], int(st.daily["have"]), int(st.daily["need"])], 15, UI.CYAN)
		"achv":
			body.add_child(UI.lbl("Yutuqlar %d/%d" % [st.achievements.size(), main.econ.ACHIEVEMENTS.size()], 24, UI.NEON))
			body.add_child(Glass.cap("%d / %d" % [st.achievements.size(), main.econ.ACHIEVEMENTS.size()], 12, Color(1.0, 0.82, 0.4)))
			for a in main.econ.ACHIEVEMENTS:
				var got: bool = a[0] in st.achievements
				var ar := Glass.row(12)
				ar.add_child(Glass.Ico.new("star", 22.0, Color(1.0, 0.82, 0.4) if got else Color(1, 1, 1, 0.22), 1.6))
				var ac := Glass.col(0)
				ac.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				ac.add_child(Glass.lbl(String(a[1]), 15, 500, Glass.TXT if got else Color(1, 1, 1, 0.5)))
				var dl := Glass.lbl(String(a[2]), 12, 400, Glass.SUB)
				dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				dl.custom_minimum_size.x = 180
				ac.add_child(dl)
				ar.add_child(ac)
				body.add_child(ar)
		"radio":
			body.add_child(UI.lbl(Lang.t("Radio"), 24, UI.NEON))
			for i in main.radio.STATIONS.size():
				var idx: int = i
				_row(body, main.radio.STATIONS[i] + (" ✓" if main.radio.station == i else ""), func():
					main.radio.station = (idx - 1 + main.radio.STATIONS.size()) % main.radio.STATIONS.size()
					main.radio.next_station()
					_refresh())
		"weather":
			body.add_child(UI.lbl(Lang.t("Ob-havo"), 24, UI.NEON))
			var w: String = main.weather.weather
			var temp: String = {"Ochiq": "+24°", "Yomg'ir": "+14°", "Qor": "-3°", "Tuman": "+8°"}.get(w, "+20°")
			body.add_child(UI.lbl("Toshkent  %s  %s" % [temp, Lang.t(w)], 24, Color.WHITE))
			_text(body, "%d-kun, soat %02d:%02d" % [st.day, int(st.hour), int((st.hour - int(st.hour)) * 60)])
			_text(body, "1 o'yin soati = 1 real daqiqa. Yomg'irda yo'l sirpanchiq, tumanda ko'rinish past.", 14, Color(0.6, 0.7, 0.8))
		"taxi":
			body.add_child(UI.lbl("TezTaksi", 24, Color(0.95, 0.8, 0.1)))
			if not _need_sim(body):
				return
			if main.mode != "foot":
				_text(body, "Taksi piyoda bo'lganingizda chaqiriladi.")
				return
			if main.waypoint == null:
				_text(body, "Avval xaritada (M) manzilni belgilang, keyin taksi chaqiring.")
				return
			var pp: Vector3 = main.player_pos()
			var wp: Vector2 = main.waypoint
			var km: float = Vector2(pp.x, pp.z).distance_to(wp) / 1000.0 * 6.0
			_text(body, "Masofa: %.1f km" % km, 15, UI.CYAN)
			for tier in [["Ekonom", 1.0, 6], ["Komfort", 1.5, 4], ["Biznes", 2.6, 3]]:
				var k: float = tier[1]
				var price := int(main.econ.price(int((9000 + km * 2600) * k)))
				var tn: String = tier[0]
				_row(body, "%s · %s so'm · %d daqiqada keladi" % [tn, UI.fmt(price), tier[2]], func():
					if main.state.money < price:
						_toast(Lang.t("Pul yetmaydi") + " (%s so'm kerak)" % UI.fmt(price), Color(1, 0.5, 0.35))
					elif main.transport.taxi.call_taxi(wp, price, tn, "belgilangan joy"):
						# taksi haqiqatan keladi, o'yinchi o'tiradi, yo'l bo'ylab boradi; to'lov manzilda
						_close()
					elif _pay(price, "TezTaksi: " + tn):
						main.foot.position = Vector3(wp.x + 11.0, 0.3, wp.y + 11.0)
						main.state.hour = fmod(float(main.state.hour) + km / 30.0, 24.0)
						main.waypoint = null
						main._refresh_target()
						main.state.stats["taxi_rides"] = int(main.state.stats.get("taxi_rides", 0)) + 1
						_toast("%s taksi sizni manzilga olib keldi" % tn)
						_close())
			_text(body, "Narx masofa va inflyatsiyaga bog'liq. Yo'lda vaqt o'tadi.", 13, Color(0.7, 0.75, 0.8))
		"mulk":
			body.add_child(UI.lbl("Mulk va biznes", 24, UI.NEON))
			var sy = main.style
			var res := _text(body, "Balans: " + UI.short(int(st.money)), 15, UI.GOLD)
			_text(body, "Kvartiralar (kunlik ijara)", 16, UI.CYAN)
			for i in sy.FLATS.size():
				var fi: int = i
				var f: Array = sy.FLATS[i]
				var own: bool = f[0] in st.properties
				_row(body, "%s\n%s\nijara %s/kun%s" % [f[1], UI.short(main.econ.price(int(f[2]))), UI.short(main.econ.wage(int(f[3]))), "  ✓" if own else ""], func():
					res.text = sy.buy_flat(fi)
					_refresh(), not own)
			_text(body, "Biznes (kunlik foyda, kengaytirsa ko'payadi)", 16, UI.CYAN)
			for i in sy.BIZ.size():
				var bi: int = i
				var b: Array = sy.BIZ[i]
				var lv: int = int(st.business.get(b[0], 0))
				_row(body, "%s\n%s%s" % [b[1], (UI.short(main.econ.price(int(b[2]))) if lv == 0 else "%d-daraja · kengaytirish\nfoyda %s/kun" % [lv, UI.short(sy.biz_income(String(b[0])))]), ""], func():
					res.text = sy.buy_biz(bi)
					_refresh())
			_text(body, "Halol yo'l: biznes va mulk orqali boyish. Kayfiyat yaxshi bo'lsa foyda ko'proq.", 13, Color(0.7, 0.75, 0.8))
		"blog":
			body.add_child(UI.lbl("InstaToshkent", 24, Color(0.95, 0.45, 0.6)))
			if not _need_sim(body):
				return
			_text(body, "Obunachilar: %s · postlar: %d" % [UI.fmt(int(st.followers)), int(st.stats.get("posts", 0))], 16, UI.GOLD)
			var r2 := _text(body, "", 15, UI.CYAN)
			_row(body, "Oxirgi suratni joylash", func():
				r2.text = main.style.post_photo())
			var inc: int = main.style.blog_income()
			_text(body, ("Reklama daromadi: %s so'm/kun" % UI.fmt(inc)) if inc > 0 else "1000 obunachidan keyin reklama daromadi boshlanadi.", 14)
			_text(body, "Lenta:", 16, UI.CYAN)
			for n in main.style.news().slice(0, 4):
				_text(body, "· " + n, 14)
		"food":
			body.add_child(UI.lbl("Yetkazib berish", 24, Color(0.95, 0.55, 0.25)))
			if not _need_sim(body):
				return
			var r3 := _text(body, "Yetkazish: +15 000 so'm", 15, UI.CYAN)
			var fm: Array = main.style.food_menu()
			for i in fm.size():
				var oi: int = i
				_row(body, "%s · %s so'm" % [fm[i][0], UI.fmt(main.econ.price(int(fm[i][1]) + 15000))], func(): r3.text = main.style.order_food(oi))
		"games":
			body.add_child(UI.lbl("Sonni top", 24, UI.NEON))
			if _guess_n == 0:
				_guess_n = randi_range(1, 100)
				_guess_tries = 0
			var r4 := _text(body, "1 dan 100 gacha son o'yladim. Topa olasizmi?", 15, UI.CYAN)
			var le := LineEdit.new()
			le.placeholder_text = "Son kiriting"
			le.custom_minimum_size.y = 44
			body.add_child(le)
			_row(body, "Tekshirish", func():
				if not le.text.is_valid_int():
					r4.text = "Butun son kiriting."
					return
				var g := int(le.text)
				_guess_tries += 1
				if g == _guess_n:
					r4.text = "Topdingiz! %d urinishda. Yana o'ynash uchun qayta oching." % _guess_tries
					main.style.bump(3.0)
					st.stats["guess_best"] = mini(int(st.stats.get("guess_best", 99)), _guess_tries)
					_guess_n = 0
				else:
					r4.text = ("Kattaroq" if g < _guess_n else "Kichikroq") + " · urinish %d" % _guess_tries
				le.text = "")
			_text(body, "Eng yaxshi natija: %s urinish" % str(st.stats.get("guess_best", "-")), 13, Color(0.7, 0.75, 0.8))
		"contacts":
			body.add_child(UI.lbl("Qo'ng'iroq", 24, UI.NEON))
			if not _need_sim(body):
				return
			var res := _text(body, "", 15, UI.CYAN)
			for c in main.phone.CONTACTS:
				var cid: String = c[0]
				var cr := Glass.row(12)
				var rel := -1.0 if cid.is_valid_int() else clampf(0.5 + float(st.rep) / 200.0 + (0.3 if cid == "Ona" else 0.0), 0.0, 1.0)
				cr.add_child(_Avatar.new(String(c[1]) if cid.is_valid_int() else cid, rel))
				var cb2 := _row(cr, "%s  ·  %s" % [c[1], cid if cid.is_valid_int() else "+998 9%d" % (abs(hash(cid)) % 10)], func(): res.text = main.phone.dial(cid))
				cb2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				body.add_child(cr)
			_text(body, "Kiruvchi qo'ng'iroq: Y qabul qilish, N rad etish.", 13, Color(0.7, 0.75, 0.8))
		"gallery":
			body.add_child(UI.lbl("Galereya", 24, UI.NEON))
			var ph: Array = main.phone.photos()
			_text(body, "%d ta surat. Fotorejim: P tugmasi." % ph.size(), 15)
			var gg := GridContainer.new()
			gg.columns = 2
			body.add_child(gg)
			for f in ph.slice(0, 8):
				var img := Image.load_from_file(main.phone.PHOTO_DIR + "/" + String(f))
				if img == null:
					continue
				img.resize(150, 84)
				var tr := TextureRect.new()
				tr.texture = ImageTexture.create_from_image(img)
				gg.add_child(tr)
			if not ph.is_empty():
				_text(body, "Papka: " + ProjectSettings.globalize_path(main.phone.PHOTO_DIR), 12, Color(0.7, 0.75, 0.8))
		"sozlama":
			body.add_child(UI.lbl("Sozlamalar", 24, UI.NEON))
			_text(body, "Fon rasmi", 16, UI.CYAN)
			for i in main.phone.WALLS.size():
				var wi: int = i
				_row(body, String(main.phone.WALLS[i][0]) + (" ✓" if int(st.phone_wall) == i else ""), func():
					st.phone_wall = wi
					_refresh())
			_text(body, "G'ilof (har biri 40 000 so'm)", 16, UI.CYAN)
			for i in main.phone.CASES.size():
				var ci: int = i
				_row(body, String(main.phone.CASES[i][0]) + (" ✓" if int(st.phone_case) == i else ""), func():
					if int(st.phone_case) == ci or _pay(40000, "Telefon g'ilofi"):
						st.phone_case = ci
						_refresh())
			_text(body, "Batareya: %d%%. Uyda uxlaganda to'liq zaryadlanadi." % main.phone.battery(), 14)
		"tow":
			body.add_child(UI.lbl("Evakuator", 24, UI.NEON))
			if not _need_sim(body):
				return
			_text(body, "Evakuator mashinangizni yoningizga olib keladi va 5 litr yoqilg'i quyadi.")
			_row(body, "Chaqirish: 150 000 so'm", func():
				if main.temp_vehicle:
					_toast("Ish mashinasi uchun evakuator kerak emas", Color(1, 0.6, 0.4))
					return
				if _pay(150000, "Evakuator"):
					var pp2: Vector3 = main.player_pos()
					var id: int = main.nav.nearest(Vector2(pp2.x, pp2.z))
					var np: Vector2 = main.nav.pos[id]
					main.car.reset_to(Vector3(np.x + 5.0, 0, np.y + 5.0), main.car.heading)
					st.fuel[st.car] = maxf(float(st.fuel.get(st.car, 0.0)), 5.0)
					st.health[st.car] = maxf(float(st.health.get(st.car, 100.0)), 10.0)
					if main.mode == "foot":
						main.foot.position = main.car.position + Vector3(2.5, 0.3, 0)
					main._snap_camera()
					_toast("Evakuator mashinani olib keldi")
					_close())
		"promo":
			body.add_child(UI.lbl("Promokod", 24, UI.NEON))
			var le := LineEdit.new()
			le.placeholder_text = "Kodni kiriting"
			le.custom_minimum_size.y = 44
			body.add_child(le)
			var res := _text(body, "", 16, UI.CYAN)
			_row(body, "Faollashtirish", func(): res.text = redeem(le.text))
			_text(body, "Promokodlar o'yin sahifasi va ijtimoiy tarmoqlarda e'lon qilinadi.", 14, Color(0.6, 0.7, 0.8))

func redeem(code: String) -> String:
	var c := code.strip_edges().to_upper()
	var st = main.state
	if not PROMOS.has(c):
		return "Bunday promokod yo'q"
	if c in st.promos:
		return "Bu promokod allaqachon ishlatilgan"
	st.promos.append(c)
	var p: Array = PROMOS[c]
	if c == "BENZIN":
		st.fuel[st.car] = float(CarFactory.SPECS[st.car]["tank"])
	else:
		st.add_money(int(p[0]), "Promokod: " + c)
	main.save_game()
	return "✓ %s%s" % [p[1], (": +%s so'm" % UI.fmt(int(p[0]))) if int(p[0]) > 0 else ""]

# ---------- do'konlar ----------

func open_shop(id: String) -> void:
	stack.clear()
	_show("shop_" + id, false)

func _shop(id: String) -> void:
	var st = main.state
	match id:
		"dxm":
			var vb := _dialog("Davlat xizmatlari markazi", 620, 460)
			if st.passport:
				_text(vb, "✓ Pasportingiz bor.", 18, Color(0.5, 1, 0.6))
			else:
				_text(vb, "Pasport olish uchun davlat boji: %s so'm. Pasport SIM karta va avtomaktab uchun kerak." % UI.fmt(PRICE_PASSPORT))
				_row(vb, "Pasport olish (%s so'm)" % UI.fmt(PRICE_PASSPORT), func():
					buy_passport()
					_refresh())
			_text(vb, "Haydovchilik guvohnomasi: Avtomaktabda nazariy va amaliy imtihondan keyin beriladi.", 15, Color(0.6, 0.75, 0.85))
			_close_btn(vb)
		"sim":
			var vb := _dialog("Mobil aloqa do'koni", 620, 480)
			if st.sim:
				_text(vb, "✓ Raqamingiz: " + st.phone_number, 18, Color(0.5, 1, 0.6))
			elif not st.passport:
				_text(vb, "SIM karta faqat pasport bilan sotiladi. Avval Davlat xizmatlari markaziga boring.", 17, Color(1, 0.6, 0.4))
			else:
				_row(vb, "SIM karta olish (%s so'm)" % UI.fmt(PRICE_SIM), func():
					buy_sim()
					_refresh())
			_text(vb, "Telefon batareyasi: %d%%" % main.phone.battery(), 16)
			_row(vb, "Powerbank bilan zaryadlash +50%% (%s so'm)" % UI.fmt(main.econ.price(25000)), func():
				if _pay(main.econ.price(25000), "Powerbank"):
					main.phone.charge(false)
					_refresh())
			_close_btn(vb)
		"school":
			_school()
		"tuning":
			_tuning()
		"fuel", "gas":
			var vb := _dialog("Zapravka (benzin)" if id == "fuel" else "Zapravka (metan)", 600, 420)
			var tank: float = CarFactory.SPECS[st.car]["tank"]
			var have: float = float(st.fuel.get(st.car, 0.0))
			var price: int = main.econ.price(PRICE_BENZIN if id == "fuel" else PRICE_METAN)
			_text(vb, "%s: %d / %d L. Narx: %s so'm/L" % [CarFactory.SPECS[st.car]["name"], int(have), int(tank), UI.fmt(price)])
			_row(vb, "To'liq quyish: %s so'm" % UI.fmt(int((tank - have) * price)), func():
				refuel(id)
				_refresh(), have < tank - 0.5 and not main.temp_vehicle)
			_close_btn(vb)
		"hospital":
			var vb := _dialog("Kasalxona", 600, 460)
			_text(vb, "Tez yordam haydovchisi kerak! Bemorni vaqtida olib kelsangiz bonus olasiz.")
			var dp: int = main.econ.price(40000)
			if int(st.sick) > 0:
				_text(vb, "Siz shamollagansiz (%d-daraja)." % int(st.sick), 16, Color(1, 0.7, 0.4))
			_row(vb, "Dorixona: dori %s so'm" % UI.fmt(dp), func():
				if _pay(dp, "Dorixona"):
					st.sick = 0
					st.energy = minf(100.0, float(st.energy) + 10.0)
					_toast("Sog'aydingiz!")
					_refresh(), int(st.sick) > 0)
			var hp_now := float(st.hp)
			var hc: int = main.econ.price(main.melee.HEAL_PRICE)
			if hp_now < 99.0:
				_text(vb, "Jarohat: sog'liq %d%%" % int(hp_now), 16, Color(1, 0.7, 0.4))
			_row(vb, "Jarohatni davolash: %s so'm" % UI.fmt(hc), func():
				if _pay(hc, "Kasalxona: davolash"):
					main.melee.heal_full()
					_toast("Shifokor jarohatlarni bog'ladi. Sog'aydingiz!")
					_refresh(), hp_now < 99.0)
			_row(vb, "Tez yordam ishini boshlash", func():
				hide_all()
				main._capture_mouse()
				main.jobs.start("ambulance"))
			_close_btn(vb)
		"police":
			var vb := _dialog("Militsiya bo'limi", 620, 480)
			var w: int = main.police.wanted
			if w > 0:
				var sum := 1000000 * w
				_row(vb, "Aybni bo'yinga olib jarima to'lash: %s so'm" % UI.fmt(sum), func():
					if _pay(sum, "Militsiya: jarima"):
						main.police.clear()
						_toast("Qidiruv bekor qilindi")
						_refresh())
			else:
				_text(vb, "Siz qidiruvda emassiz.", 18, Color(0.5, 1, 0.6))
			if st.impounded and not bool(st.impound_permit):
				var ip: int = main.econ.price(200000)
				_row(vb, "Jarima maydonchasi ruxsatnomasi: %s so'm" % UI.fmt(ip), func():
					if _pay(ip, "Jarima maydonchasi"):
						st.impound_permit = true
						_toast("Ruxsatnoma olindi: maydonchada qorovulga ko'rsating")
						_refresh())
			if not st.unpaid.is_empty():
				_row(vb, "Kamera jarimalarini to'lash (%d ta)" % st.unpaid.size(), func():
					main.econ.pay_all_fines()
					_refresh())
			if int(st.licence_back) > 0:
				_text(vb, "Guvohnoma %d-kuni qaytariladi." % int(st.licence_back), 16, Color(1, 0.7, 0.4))
			if not st.agent:
				_row(vb, "Maxfiy agent bo'lish (to'dalarga qarshi)", func():
					_toast(main.crime.become_agent(), Color(0.5, 0.9, 1))
					_refresh())
			else:
				_text(vb, "Siz maxfiy agentsiz. Ma'lumot: %d / 3" % int(st.agent_info), 16, Color(0.5, 0.9, 1))
			_text(vb, "Oxirgi jarimalar:", 16, UI.CYAN)
			for f in st.fines.slice(0, 8):
				_text(vb, "-%s so'm · %s" % [UI.fmt(int(f["sum"])), f["text"]], 15, Color(1, 0.7, 0.6))
			_close_btn(vb)
		"home":
			var vb := _dialog("Uy va garaj", 640, 560)
			_row(vb, "Saqlash", func():
				main.save_game()
				_toast("Saqlandi"))
			_row(vb, "Uxlash (ertalab 8:00 gacha)", func():
				_close()
				main.cinema.sleep_card(float(st.hour), 8.0, func():
					if st.hour > 8.0:
						st.day += 1
					st.hour = 8.0
					main.life.slept()
					main._update_env(true)
					main.save_game()))
			var sy = main.style
			_text(vb, "Kayfiyat: %s (%d) · uy tozaligi %d%% · kiyim %s · vazn %.1f kg" % [sy.mood_name(), int(st.mood), int(float(st.home_clean) * 100.0), "toza" if float(st.clothes_dirt) < 0.4 else "iflos", float(st.weight)], 15, UI.GOLD)
			var hh := HFlowContainer.new()
			hh.add_child(UI.btn("Qozon osish (masalliq %s)" % UI.fmt(sy.cook_cost()), func():
				if _pay(sy.cook_cost(), "Bozor: osh masallig'i"):
					_seq_game("Uyda osh damlash", ["O'choqni yoqish", "Qozonni qizdirish", "Go'shtni qovurish", "Piyoz va sabzi", "Zirvak", "Guruch", "Damlash"], 0, func(): sy.cooked()), 15))
			hh.add_child(UI.btn("Uyni tozalash (1,5 soat)", func():
				_toast(sy.clean_home(false))
				_refresh(), 15))
			hh.add_child(UI.btn("Farrosh chaqirish: %s" % UI.fmt(main.econ.price(80000)), func():
				_toast(sy.clean_home(true))
				_refresh(), 15))
			if "Kir yuvish mashinasi" in st.furniture:
				hh.add_child(UI.btn("Kir yuvish (1 soat)", func():
					_toast(sy.laundry(false))
					_refresh(), 15))
			else:
				hh.add_child(UI.btn("Kir yuvish xizmati: %s" % UI.fmt(main.econ.price(25000)), func():
					_toast(sy.laundry(true))
					_refresh(), 15))
			hh.add_child(UI.btn("Mehmon chaqirish (dasturxon)", func():
				_toast(sy.invite_guests())
				_refresh(), 15))
			if "Televizor" in st.furniture:
				hh.add_child(UI.btn("Televizor: yangiliklar", func():
					_clear()
					var nv := _dialog("Toshkent 24: yangiliklar", 640, 480)
					for n in sy.news():
						_text(nv, "· " + n, 16)
					_close_btn(nv), 15))
			if "Kompyuter" in st.furniture:
				hh.add_child(UI.btn("Kompyuter: blog yozish", func():
					_toast(sy.post_photo()), 15))
			vb.add_child(hh)
			_text(vb, "Uy jihozlari (uyqu yaxshiroq, kommunal biroz oshadi)", 18, UI.CYAN)
			var fl := HFlowContainer.new()
			for f in [["Divan", 1500000], ["Televizor", 2500000], ["Kir yuvish mashinasi", 3000000], ["Konditsioner", 4000000], ["Kompyuter", 6000000]]:
				var fn: String = f[0]
				var fp: int = main.econ.price(int(f[1]))
				var has: bool = fn in st.furniture
				fl.add_child(UI.btn(fn + (" ✓" if has else ": " + UI.fmt(fp)), func():
					if not has and _pay(fp, "Uy jihozi: " + fn):
						st.furniture.append(fn)
						_refresh(), 15))
			vb.add_child(fl)
			if st.pet == "":
				var pl := HFlowContainer.new()
				for pt in [["Mushuk", 300000], ["It", 600000]]:
					var pn: String = pt[0]
					var pp: int = main.econ.price(int(pt[1]))
					pl.add_child(UI.btn("Uy hayvoni: %s %s" % [pn, UI.fmt(pp)], func():
						if _pay(pp, "Uy hayvoni"):
							st.pet = pn
							st.message("Uy", "%s endi sizni uyda kutib oladi. Har uyg'onganda kayfiyat yaxshi!" % pn)
							_refresh(), 15))
				vb.add_child(pl)
			else:
				_text(vb, "Uy hayvoningiz: %s" % st.pet, 15, Color(0.6, 1, 0.7))
			_text(vb, "Garaj: mashinani tanlang", 18, UI.CYAN)
			for i in st.owned:
				var idx: int = i
				var sp: Dictionary = CarFactory.SPECS[i]
				_row(vb, "%s · %s%s" % [sp["name"], sp["kind"], "  ✓" if i == st.car else ""], func():
					main.switch_car(idx)
					_close(), not main.temp_vehicle)
			_close_btn(vb)
		"choyxona", "somsa", "osh", "kabob", "fastfud":
			_food(id)
		"kino":
			var vb := _dialog("Kinoteatr \"Navro'z\"", 620, 460)
			var films := [["\"Toshkent tunlari\" (drama)", 45000], ["\"Kulgi ustasi\" (komediya)", 40000], ["\"Tezlik\" (jangari)", 50000]]
			for f in films:
				var fn: String = f[0]
				var fp: int = main.econ.price(int(f[1]))
				_row(vb, "%s · %s so'm · chipta" % [fn, UI.fmt(fp)], func():
					if _pay(fp, "Kino chiptasi: " + fn):
						_close()
						if main.interiors != null and main.interiors.inside == "kino":
							main.interiors.buy_ticket(fn, fp)
						else:
							st.hour = fmod(float(st.hour) + 1.5, 24.0)
							main.style.bump(12.0, "yaxshi film"))
			if main.interiors != null and main.interiors.inside == "kino":
				_row(vb, "Popkorn va kola · %s so'm" % UI.fmt(main.econ.price(15000)), func():
					if main.life.eat(15000, 12.0, 4.0, "Popkorn va kola"):
						main.hud.toast("Popkorn qo'lingizda · zalga o'ting", UI.GOLD))
			if main.acts.holiday != "":
				_row(vb, "Bayram konserti (%s) · %s so'm" % [main.acts.holiday, UI.fmt(main.econ.price(120000))], func():
					if _pay(main.econ.price(120000), "Konsert"):
						st.hour = fmod(float(st.hour) + 2.0, 24.0)
						main.style.bump(20.0, "konsert")
						_close())
			_close_btn(vb)
		"stadion":
			var vb := _dialog("Markaziy stadion", 600, 420)
			var res := _text(vb, "Penalti: 5 ta zarba. Qaysi tomonga tepasiz?", 17, UI.GOLD)
			var hb := HBoxContainer.new()
			for d in [[0, "Chapga"], [1, "O'rtaga"], [2, "O'ngga"]]:
				var di: int = d[0]
				hb.add_child(UI.btn(d[1], func(): res.text = main.places.penalty(di), 18))
			vb.add_child(hb)
			if main.places.matchday():
				_row(vb, "O'yinga chipta (%s so'm, 2 soat)" % UI.fmt(main.econ.price(60000)), func():
					if _pay(main.econ.price(60000), "Futbol chiptasi"):
						st.hour = fmod(float(st.hour) + 2.0, 24.0)
						main.style.bump(15.0, "futbol")
						_close())
			else:
				_text(vb, "O'yinlar har 7 kunda (6-kun) kechqurun bo'ladi.", 14, Color(0.7, 0.75, 0.8))
			_close_btn(vb)
		"vokzal":
			var vb := _dialog("Shimoliy vokzal kassasi", 620, 420)
			_text(vb, "Tezyurar poyezd \"Burgut\"" + (" hozir platformada." if main.places.train_at_platform() else " har ~2,5 daqiqada keladi."), 16, UI.CYAN)
			for t in ["Samarqand", "Buxoro", "Chimyon (avtobus bilan)"]:
				_row(vb, t + ": tez orada", func(): _toast("Viloyatlarga safar keyingi yangilanishda qo'shiladi"), true)
			_text(vb, "Viloyatlarga safar keyingi katta yangilanishda ochiladi.", 14, Color(0.7, 0.75, 0.8))
			_close_btn(vb)
		"ijara":
			var vb := _dialog("Velosiped va samokat ijarasi", 600, 400)
			for idx in [CarFactory.BIKE, CarFactory.SAMOKAT]:
				var ri: int = idx
				var r: Array = main.transport.RENT[ri]
				_row(vb, "%s: boshlash %s, har daqiqa %s so'm" % [CarFactory.SPECS[ri]["name"], UI.fmt(main.econ.price(int(r[0]))), UI.fmt(main.econ.price(int(r[1])))], func():
					var msg: String = main.transport.rent(ri)
					_close()
					_toast(msg))
			_text(vb, "Istalgan joyda F bilan tushsangiz ijara tugaydi. Mashinangiz turgan joyida qoladi.", 14, Color(0.7, 0.75, 0.8))
			_close_btn(vb)
		"metro":
			var vb := _dialog("Toshkent metropoliteni", 620, 560)
			_text(vb, "Yo'l kira: %s so'm. Qaysi bekatga?" % UI.fmt(main.transport.METRO_FARE), 17, UI.GOLD)
			var here: String = main.transport.near_metro(main.player_pos())
			for i in main.city.metro.size():
				var mi: int = i
				var nm: String = main.city.metro[i][0]
				_row(vb, nm + ("  (shu yer)" if nm == here else ""), func():
					_close()
					main.transport.metro_to(mi), nm != here)
			_close_btn(vb)
		"sport":
			var vb := _dialog("Sport zal \"Polvon\"", 620, 420)
			var res := _text(vb, "Vazn: %.1f kg · Chidamlilik %d-daraja · Kuch: %d%%" % [float(st.weight), main.acts.level("stamina"), int(st.energy)], 17, UI.GOLD)
			_row(vb, "Mashg'ulot, 1 soat (%s so'm)" % UI.fmt(main.econ.price(60000)), func():
				res.text = main.style.train())
			_text(vb, "Sport vaznni kamaytiradi, yugurishni tezlashtiradi va kayfiyatni ko'taradi. Ko'p yesangiz vazn ortadi.", 14, Color(0.7, 0.75, 0.8))
			_close_btn(vb)
		"sartarosh":
			var vb := _dialog("Sartaroshxona", 620, 420 if st.hero.is_empty() else 760)
			_text(vb, "Soch: %d kun · soqol: %d kun" % [int(st.hair_days), int(st.beard_days)], 17, UI.GOLD)
			var bo := barber_order
			_row(vb, "Soch oldirish (%s so'm)" % UI.fmt(main.econ.price(30000)), func():
				if bo.is_valid():
					bo.call("cut", "", main.econ.price(30000), "Soch oldirish")
					return
				_toast(main.style.haircut(false))
				_refresh())
			_row(vb, "Soch va soqol (%s so'm)" % UI.fmt(main.econ.price(45000)), func():
				if bo.is_valid():
					bo.call("shave", "", main.econ.price(45000), "Soch va soqol")
					return
				_toast(main.style.haircut(true))
				_refresh())
			_row(vb, "Soqol qo'yib yurish" + (" ✓" if not bool(st.look.get("shaved", false)) else ""), func():
				st.look["shaved"] = not bool(st.look.get("shaved", false))
				main.style.apply_look()
				_refresh())
			if not st.hero.is_empty():
				_barber_styles(vb)
			_close_btn(vb)
		"kiyim":
			_fitting()
		"moyka":
			var vb := _dialog("Avtomoyka \"Toza\"", 620, 440)
			if main.mode != "car" or main.temp_vehicle:
				_text(vb, "Moykaga o'z mashinangizda keling.", 17, Color(1, 0.6, 0.4))
			else:
				_text(vb, "Mashina iflosligi: %d%%" % int(main.acts.dirt() * 100.0), 18, UI.CYAN)
				_row(vb, "Yuvish (%s so'm)" % UI.fmt(main.econ.price(main.acts.WASH_PRICE)), func():
					if main.acts.wash(false):
						_toast("Mashina yarqirab ketdi!")
						_refresh())
				_row(vb, "Yuvish + polirovka, doimiy yaltiroq (%s so'm)" % UI.fmt(main.econ.price(main.acts.WAX_PRICE)), func():
					if main.acts.wash(true):
						_toast("Yuvildi va polirovka qilindi!")
						_refresh())
				_text(vb, "Yomg'ir, qor va kuzda mashina tezroq ifloslanadi.", 14, Color(0.7, 0.75, 0.8))
			_close_btn(vb)
		"post":
			var vb := _dialog("Pochta", 600, 360)
			_text(vb, "Posilkani vaqtida yetkazsangiz, qolgan har soniya uchun 500 so'm bonus.")
			_row(vb, "Yetkazib berishni boshlash", func():
				hide_all()
				main._capture_mouse()
				main.jobs.start("delivery"))
			_close_btn(vb)
		"dealer":
			_dealer()

# ---------- mini-o'yinlar (237, 263, 265, 267) ----------

## Bosqichlarni to'g'ri tartibda bosish. Xato bo'lsa qaytadan.
var _seq: Array = []
var _seq_i := 0
var _seq_title := ""
var _seq_reward := 0
var _seq_done := Callable()
func _seq_game(title: String, steps: Array, reward: int, on_done := Callable()) -> void:
	_seq_done = on_done
	_seq = steps
	_seq_i = 0
	_seq_title = title
	_seq_reward = reward
	_show("seq", false)

func _seq_ui() -> void:
	var vb := _dialog(_seq_title, 640, 470)
	var hr := Glass.row(16)
	var ring := Glass.Ring.new(68.0)
	ring.n = _seq_i
	ring.total = _seq.size()
	hr.add_child(ring)
	var hc := Glass.col(2)
	hc.add_child(Glass.lbl(Lang.t("To'g'ri tartibda bosing"), 17, 600))
	var nxt := Lang.t("Keyingi bosqichni toping") if _seq_i < _seq.size() else ""
	hc.add_child(Glass.lbl(nxt, 13, 400, Glass.SUB))
	hr.add_child(hc)
	vb.add_child(hr)
	var shuffled := _seq.duplicate()
	var r := RandomNumberGenerator.new()
	r.seed = _seq.size() * 7 + 3
	for i in range(shuffled.size() - 1, 0, -1):
		var j := r.randi() % (i + 1)
		var tmp = shuffled[i]
		shuffled[i] = shuffled[j]
		shuffled[j] = tmp
	var grid := GridContainer.new()
	grid.columns = 2
	vb.add_child(grid)
	for s in shuffled:
		var step: String = s
		var done: bool = _seq.find(step) < _seq_i
		var b := UI.btn(("✓ " if done else "") + step, func():
			if _seq[_seq_i] == step:
				_seq_i += 1
				if _seq_i >= _seq.size():
					if _seq_done.is_valid():
						_seq_done.call()
						_toast("%s tayyor!" % _seq_title)
						_close()
						return
					var rw: int = main.econ.wage(_seq_reward)
					main.state.add_money(rw, _seq_title)
					main.econ.event("job")
					_toast("%s tayyor! +%s so'm" % [_seq_title, UI.fmt(rw)])
					_close()
					return
			else:
				_seq_i = 0
				_toast("Tartib xato, qaytadan boshlang", Color(1, 0.6, 0.4))
			_refresh(), 16)
		b.custom_minimum_size = Vector2(290, 54)
		b.disabled = done
		grid.add_child(b)
	_close_btn(vb)

## Kiyib ko'rish xonasi (shisha maslahati 86): kamera o'yinchining old tomonida, o'ngda shisha karta.
## Kiyim tanlansa darhol kiyib ko'riladi (pulsiz); "Sotib olish" bosilmasa chiqqanda eski kiyim qaytadi.
var _fit_orig := {}
var _fit_try := {}
var fit_cabin := false            # kiyinish xonasida (service_flows.gd): to'lov kassada
var _fit_pay := {}
var barber_order := Callable()    # sartarosh kreslosida: tanlov ustaga buyurtma (to'lov qirqishdan keyin kassada)
func _fitting() -> void:
	if not main.foot.hero.is_empty():
		_fitting_hero()
		return
	var st = main.state
	if _fit_orig.is_empty():
		_fit_orig = {"outfit": String(st.look.get("outfit", "")), "hat": String(st.look.get("hat", ""))}
		_fit_try = _fit_orig.duplicate()
	var root := _FitRoot.new(self)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Glass.theme()
	add_child(root)
	panel_node = root
	_fit_cam()
	var p := Glass.Pane.new(Vector2(26, 22), Glass.GLASS, 24.0, 4.0, Glass.ICE)
	UI.anchor(p, 1, 0.5, 1, 0.5, -500, -380, -60, 380)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(p)
	var vb := Glass.col(10)
	p.add_child(vb)
	vb.add_child(Glass.spaced(Lang.t("Kiyib ko'rish"), 24, 300, 0.24))
	vb.add_child(Glass.lbl(Lang.t("Tanlang: darhol kiyib ko'rasiz. Yoqsa sotib oling."), 13, 400, Glass.SUB))
	var cur_o := String(_fit_try["outfit"])
	if cur_o == "":
		cur_o = main.foot.DEFAULT_OUTFIT
	var own_o: String = String(_fit_orig["outfit"]) if String(_fit_orig["outfit"]) != "" else main.foot.DEFAULT_OUTFIT
	vb.add_child(Glass.cap(Lang.t("Kiyim to'plami").to_upper(), 11))
	for o in Humanoid.PLAYER_OUTFITS:
		var on: String = o[1]
		var it := Glass.Item.new("shirt", Lang.t(String(o[0])), Lang.t("sizda") if on == own_o else UI.fmt(main.econ.price(250000)))
		if on == cur_o:
			it.add_theme_color_override("font_color", Glass.ICE)
		it.pressed.connect(func():
			_fit_try["outfit"] = on
			if main.snd != null:
				main.snd.play("cloth", -6.0)
			_fit_apply()
			_refresh())
		vb.add_child(it)
	vb.add_child(Glass.cap(Lang.t("Bosh kiyim").to_upper(), 11))
	var hats := [["Yo'q", ""], ["Do'ppi", "doppi"], ["Kepka", "kepka"]]
	var hsel := 0
	for i in hats.size():
		if String(hats[i][1]) == String(_fit_try["hat"]):
			hsel = i
	var seg := Glass.Seg.new(hats.map(func(h): return Lang.t(String(h[0]))), hsel)
	seg.picked.connect(func(i: int):
		_fit_try["hat"] = String(hats[i][1])
		if main.snd != null:
			main.snd.play("cloth", -9.0)
		_fit_apply()
		_refresh())
	vb.add_child(seg)
	vb.add_child(Glass.gap(6))
	var cost := _fit_cost()
	var tl := Glass.row(8)
	tl.add_child(Glass.Ico.new("coin", 18.0, Glass.MONEY))
	tl.add_child(Glass.lbl(UI.fmt(cost) + " so'm" if cost > 0 else Lang.t("O'zgarish yo'q"), 18, 600, Glass.MONEY if cost > 0 else Glass.SUB))
	vb.add_child(tl)
	var br := Glass.row(10)
	var buy := UI.btn(Lang.t("Sotib olish"), func():
		var c := _fit_cost()
		if c <= 0:
			return
		if int(st.money) < c:
			_toast("Pul yetmaydi: %s so'm kerak" % UI.fmt(c), Color(1, 0.6, 0.4))
			return
		st.add_money(-c, "Kiyim do'koni")
		st.clothes_dirt = 0.0
		main.style.bump(5.0, "yangi kiyim")
		_fit_orig = _fit_try.duplicate()
		_toast("Yangi kiyim sizga yarashdi!")
		_refresh(), 16)
	buy.disabled = cost <= 0
	br.add_child(buy)
	br.add_child(UI.btn(Lang.t("Qaytarish"), func():
		_fit_try = _fit_orig.duplicate()
		_fit_apply()
		_refresh(), 16))
	br.add_child(UI.btn(Lang.t("Chiqish"), func(): _close(), 16))
	vb.add_child(br)
	vb.add_child(Glass.lbl(Lang.t("Kiyim iflosligi: %d%%. Yangi kiyim toza bo'ladi.") % int(float(st.clothes_dirt) * 100.0), 12, 400, Glass.SUB))

func _fit_cost() -> int:
	var c := 0
	if _fit_try.has("hero"):
		var a: Dictionary = _fit_orig["hero"]
		var b: Dictionary = _fit_try["hero"]
		for k in HERO_PRICES:
			if a[k] != b[k] or a[k + "_col"] != b[k + "_col"]:
				c += main.econ.price(HERO_PRICES[k])
		return c
	if String(_fit_try["outfit"]) != String(_fit_orig["outfit"]):
		c += main.econ.price(250000)
	if String(_fit_try["hat"]) != String(_fit_orig["hat"]) and String(_fit_try["hat"]) != "":
		c += main.econ.price(60000)
	return c

func _fit_apply() -> void:
	if _fit_try.has("hero"):
		main.foot.set_hero(_fit_try["hero"])
		return
	main.state.look["outfit"] = String(_fit_try["outfit"])
	main.state.look["hat"] = String(_fit_try["hat"])
	main.style.apply_look()

## Kamera o'yinchining oldida, ko'krak balandligida, biroz chapdan (karta o'ngda turadi).
func _fit_cam() -> void:
	if main.foot == null or main.cam == null:
		return
	main.free_cam = true
	# model burilishi foot.facing da (tananing o'zi burilmaydi)
	var f := Vector3(sin(main.foot.facing), 0, cos(main.foot.facing))
	var side := f.cross(Vector3.UP).normalized()
	var p: Vector3 = main.foot.global_position
	if fit_cabin:
		# kabina ichida: kamera parda o'rnidan, kabina devorlari kadrga tushmasin
		main.cam.global_position = p + f * 1.75 - side * 0.3 + Vector3(0, 1.45, 0)
		main.cam.look_at(p + Vector3(0, 1.05, 0), Vector3.UP)
		return
	main.cam.global_position = p + f * 2.1 + side * 0.6 + Vector3(0, 1.4, 0)
	main.cam.look_at(p + side * 0.55 + Vector3(0, 1.05, 0), Vector3.UP)

## Sartarosh: Ko'zgu qahramonining turmagi va soqolini o'zgartirish (pullik, darhol ko'rinadi).
func _barber_styles(vb: Control) -> void:
	var st = main.state
	var hs: Array = Hero.hairs(st.hero)
	preload("res://scripts/hero_mesh.gd").warm_hair(hs.map(func(a): return a[0]), int(st.hero.get("sex", 0)) == 1)
	var parts := [["hair", hs, "Yangi turmak", 60000]]
	if int(st.hero.get("sex", 0)) == 0:
		parts.append(["beard", Hero.BEARDS, "Soqol shakli", 40000])
	for part in parts:
		var k: String = part[0]
		var items: Array = part[1]
		var price: int = main.econ.price(part[3])
		vb.add_child(Glass.cap((Lang.t(part[2]) + " · " + UI.fmt(price) + " so'm").to_upper(), 11))
		var sel := 0
		for i in items.size():
			if items[i][0] == st.hero[k]:
				sel = i
		for r0 in range(0, items.size(), 4):
			var sg := Glass.Seg.new(items.slice(r0, r0 + 4).map(func(a): return Lang.t(String(a[1]))), sel - r0 if sel >= r0 and sel < r0 + 4 else -1)
			var off := r0
			sg.picked.connect(func(j: int):
				var v: String = items[off + j][0]
				if v == st.hero[k]:
					return
				if barber_order.is_valid():
					barber_order.call(k, v, price, String(items[off + j][1]))
					return
				if int(st.money) < price:
					_toast("Pul yetmaydi: %s so'm kerak" % UI.fmt(price), Color(1, 0.6, 0.4))
					_refresh()
					return
				st.add_money(-price, "Sartaroshxona")
				st.hero[k] = v
				st.hair_days = 0
				main.foot.set_hero(st.hero)
				main.style.bump(8.0, "yangi soch turmagi")
				_toast("Sartarosh ishini qoyil qildi!")
				_refresh())
			vb.add_child(sg)

## Ko'zgu qahramoni uchun kiyib ko'rish: ustki kiyim, shim, poyabzal va ranglari (Hero ro'yxatlari).
const HERO_PRICES := {"top": 180000, "bot": 150000, "shoe": 220000}
func _fitting_hero() -> void:
	var st = main.state
	if _fit_orig.is_empty():
		_fit_orig = {"hero": st.hero.duplicate(true)}
		_fit_try = {"hero": st.hero.duplicate(true)}
	var h: Dictionary = _fit_try["hero"]
	var root := _FitRoot.new(self)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Glass.theme()
	add_child(root)
	panel_node = root
	_fit_cam()
	var p := Glass.Pane.new(Vector2(26, 22), Glass.GLASS, 24.0, 4.0, Glass.ICE)
	UI.anchor(p, 1, 0.5, 1, 0.5, -520, -420, -60, 420)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(p)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(sc)
	var vb := Glass.col(8)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(vb)
	vb.add_child(Glass.spaced(Lang.t("Kiyib ko'rish"), 24, 300, 0.24))
	vb.add_child(Glass.lbl(Lang.t("Tanlang: darhol kiyib ko'rasiz. Yoqsa sotib oling."), 13, 400, Glass.SUB))
	var cols: Array = Hero.CLOTH_COLS.map(func(a): return a[1])
	for part in [["top", Hero.TOPS, "Ustki kiyim"], ["bot", Hero.BOTTOMS, "Shim"], ["shoe", Hero.SHOES, "Poyabzal"]]:
		var k: String = part[0]
		var items: Array = part[1]
		vb.add_child(Glass.cap((Lang.t(part[2]) + " · " + UI.fmt(main.econ.price(HERO_PRICES[k])) + " so'm").to_upper(), 11))
		var sel := 0
		for i in items.size():
			if items[i][0] == h[k]:
				sel = i
		for r0 in range(0, items.size(), 3):
			var sg := Glass.Seg.new(items.slice(r0, r0 + 3).map(func(a): return Lang.t(String(a[1]))), sel - r0 if sel >= r0 and sel < r0 + 3 else -1)
			var off := r0
			sg.picked.connect(func(j: int):
				h[k] = items[off + j][0]
				if main.snd != null:
					main.snd.play("cloth", -6.0)
				_fit_apply()
				_refresh())
			vb.add_child(sg)
		var fl := HFlowContainer.new()
		fl.add_theme_constant_override("h_separation", 6)
		for i in cols.size():
			var sw = Creator.Swatch.new(cols[i], i == int(h[k + "_col"]))
			sw.custom_minimum_size = Vector2(36, 36)
			sw.pressed.connect(func():
				h[k + "_col"] = i
				_fit_apply()
				_refresh())
			fl.add_child(sw)
		vb.add_child(fl)
	vb.add_child(Glass.gap(6))
	var cost := _fit_cost()
	var tl := Glass.row(8)
	tl.add_child(Glass.Ico.new("coin", 18.0, Glass.MONEY))
	tl.add_child(Glass.lbl(UI.fmt(cost) + " so'm" if cost > 0 else Lang.t("O'zgarish yo'q"), 18, 600, Glass.MONEY if cost > 0 else Glass.SUB))
	vb.add_child(tl)
	var br := Glass.row(10)
	var buy := UI.btn(Lang.t("Kassada to'lash" if fit_cabin else "Sotib olish"), func():
		var c := _fit_cost()
		if c <= 0:
			return
		if fit_cabin:
			_fit_pay = {"hero": (_fit_try["hero"] as Dictionary).duplicate(true), "cost": c}
			_close()
			return
		if int(st.money) < c:
			_toast("Pul yetmaydi: %s so'm kerak" % UI.fmt(c), Color(1, 0.6, 0.4))
			return
		st.add_money(-c, "Kiyim do'koni")
		st.clothes_dirt = 0.0
		main.style.bump(5.0, "yangi kiyim")
		st.hero = Hero.sanitize(_fit_try["hero"])
		_fit_orig = {"hero": st.hero.duplicate(true)}
		_toast("Yangi kiyim sizga yarashdi!")
		_refresh(), 16)
	buy.disabled = cost <= 0
	br.add_child(buy)
	br.add_child(UI.btn(Lang.t("Qaytarish"), func():
		_fit_try = {"hero": (_fit_orig["hero"] as Dictionary).duplicate(true)}
		_fit_apply()
		_refresh(), 16))
	br.add_child(UI.btn(Lang.t("Chiqish"), func(): _close(), 16))
	vb.add_child(br)

func _fit_close() -> void:
	if not _fit_orig.is_empty():
		_fit_try = _fit_orig.duplicate(true)
		_fit_apply()
		_fit_orig = {}
		_fit_try = {}
		main.free_cam = false
	if fit_cabin and main.interiors.flow:
		var fp := _fit_pay
		_fit_pay = {}
		main.interiors.flow.cabin_exit(fp.get("hero", {}), int(fp.get("cost", 0)))

class _FitRoot extends Control:
	var menus
	func _init(m) -> void:
		menus = m
	func _exit_tree() -> void:
		# _refresh() ham shu tugunni almashtiradi: faqat oyna haqiqatan yopilganda qaytaramiz
		if menus.cur != "shop_kiyim" or not menus.is_inside_tree():
			menus._fit_close()

## Sotuvchi (267): mijoz so'raganini bering, 5 ta mijoz.
var _cust := 0
var _cust_want := ""
var _cust_ok := 0
var _cust_res: Array = []
func _seller_game() -> void:
	_cust = 0
	_cust_ok = 0
	_show("seller", false)

func _seller_ui() -> void:
	var items := ["Somsa", "Non", "Ayron", "Choy", "Kofe", "Kompot"]
	if _cust >= 5:
		var rw: int = int(main.econ.wage(15000 * _cust_ok) * main.acts.trade_k())
		main.acts.add_xp("trade", float(_cust_ok))
		main.state.add_money(rw, "Sotuvchi ishi")
		_toast("Ish tugadi: %d/5 mijoz rozi · +%s so'm" % [_cust_ok, UI.fmt(rw)])
		_close()
		return
	_cust_want = items[randi() % items.size()]
	if _cust == 0:
		_cust_res = []
	var vb := _dialog("Sotuvchi: %d-mijoz" % (_cust + 1), 680, 390)
	# buyurtma kartalari navbati (shisha maslahati 84): o'tganlar belgisi bilan, hozirgisi yorug'
	var q := Glass.row(8)
	for i in 5:
		var cur := i == _cust
		var pc := Glass.Pane.new(Vector2(10, 8), Color(1, 1, 1, 0.08 if cur else 0.035), 14.0, 4.0, Glass.ICE)
		pc.custom_minimum_size = Vector2(112 if cur else 92, 0)
		var cc := Glass.col(4)
		var ic := "user"
		var icol := Color(1, 1, 1, 0.4)
		var lt := Lang.t("Navbatda")
		if i < _cust_res.size():
			ic = "check" if _cust_res[i] else "close"
			icol = Glass.MONEY if _cust_res[i] else Glass.DANGER
			lt = Lang.t("Rozi") if _cust_res[i] else Lang.t("Xafa")
		elif cur:
			ic = "tea" if _cust_want in ["Ayron", "Choy", "Kofe", "Kompot"] else "bread"
			icol = Glass.ICE
			lt = Lang.t(_cust_want)
		cc.add_child(Glass.Ico.new(ic, 20.0 if cur else 16.0, icol))
		var ll := Glass.lbl(lt, 13 if cur else 11, 600 if cur else 500, Glass.TXT if cur else Glass.SUB)
		cc.add_child(ll)
		pc.add_child(cc)
		if cur:
			pc.set_selected(true)
		q.add_child(pc)
	vb.add_child(q)
	_text(vb, "Mijoz: \"%s bering, iltimos\"" % _cust_want, 22, Color.WHITE)
	var g := GridContainer.new()
	g.columns = 3
	vb.add_child(g)
	for it in items:
		var x: String = it
		g.add_child(UI.btn(x, func():
			if x == _cust_want:
				_cust_ok += 1
			_cust_res.append(x == _cust_want)
			_cust += 1
			_refresh(), 16))
	_close_btn(vb)

## Nard (237): pul tikilmaydi (218), faqat kayfiyat va obro'.
func _nard() -> void:
	var a := randi_range(1, 6) + randi_range(1, 6)
	var b := randi_range(1, 6) + randi_range(1, 6)
	if a > b:
		main.state.energy = minf(100.0, float(main.state.energy) + 5.0)
		main.state.rep = int(main.state.rep) + 1
		_toast("Nard: siz %d, raqib %d. G'alaba! Kayfiyat yaxshi" % [a, b])
	elif a < b:
		_toast("Nard: siz %d, raqib %d. Keyingi safar omad!" % [a, b], UI.CYAN)
	else:
		_toast("Nard: durrang (%d)" % a, UI.CYAN)

## Ovqat menyusi (6, 87): ochlik va kuchni tiklaydi.
const FOOD_TITLES := {"choyxona": "Choyxona \"Chinor\"", "somsa": "Tandir somsa", "osh": "Osh markazi", "kabob": "Kabobxona \"Olov\"", "fastfud": "Fast-fud \"Tez\""}
const FOOD := {
	"osh": [["Palov, to'y oshi", 40000, 65.0, 10.0], ["Palov, qazi bilan", 60000, 75.0, 12.0], ["Achchiq-chuchuk salat", 8000, 8.0, 3.0], ["Ko'k choy", 3000, 0.0, 15.0]],
	"kabob": [["Shashlik, qo'y go'shti (3 six)", 50000, 55.0, 5.0], ["Jigar kabob", 35000, 40.0, 5.0], ["Lula kabob", 38000, 45.0, 5.0], ["Sho'rva", 25000, 40.0, 8.0]],
	"fastfud": [["Lavash", 28000, 40.0, 0.0], ["Burger va kartoshka", 45000, 55.0, 0.0], ["Hot-dog", 18000, 30.0, 0.0], ["Kola", 9000, 3.0, 20.0]],
	"choyxona": [["Palov (osh), choy bilan", 35000, 60.0, 10.0], ["Lag'mon", 30000, 50.0, 5.0], ["Shashlik (3 six)", 45000, 55.0, 5.0],
		["Ko'k choy, non", 9000, 12.0, 25.0], ["Qora choy, novvot", 7000, 5.0, 30.0]],
	"somsa": [["Tandir somsa", 8000, 20.0, 0.0], ["Somsa x3 va ayron", 25000, 55.0, 5.0], ["Issiq non", 4000, 12.0, 0.0], ["Kofe", 12000, 0.0, 35.0]],
}

func _food(id: String) -> void:
	var st = main.state
	var vb := _dialog(FOOD_TITLES.get(id, "Ovqat"), 640, 520)
	_text(vb, "Ovqat: %d%%   ·   Kuch: %d%%   ·   Balans: %s so'm" % [int(st.hunger), int(st.energy), UI.fmt(st.money)], 17, UI.GOLD)
	if id == "choyxona":
		var mg := HBoxContainer.new()
		mg.add_child(UI.btn("Oshpaz bo'lib ishlash", func(): _seq_game("Osh damlash", ["Yog'ni qizdirish", "Piyoz qovurish", "Go'sht solish", "Sabzi to'g'rash", "Zirvak qaynatish", "Guruch solish", "Damlash"], 60000), 15))
		mg.add_child(UI.btn("Nard o'ynash", func(): _nard(), 15))
		vb.add_child(mg)
	elif id == "osh" and main.state.hour >= 12.0 and main.state.hour < 14.0:
		_text(vb, "Tushlik vaqti: navbat uzun, osh yangi damlangan!", 15, UI.CYAN)
	elif id == "somsa":
		vb.add_child(UI.btn("Sotuvchi bo'lib ishlash", func(): _seller_game(), 15))
	# taomlar shisha kartalarda (44-maslahat): belgi, nomi, narxi, ovqat/kuch
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	vb.add_child(grid)
	for f in FOOD[id]:
		var it: Array = f
		var extra := ""
		if float(it[2]) > 0.0:
			extra += "ovqat +%d" % int(it[2])
		if float(it[3]) > 0.0:
			extra += ("  ·  " if extra != "" else "") + "kuch +%d" % int(it[3])
		var pr: int = main.econ.price(int(it[1]))
		var nm := String(it[0]).to_lower()
		var ik := "food"
		if nm.begins_with("ko'k choy") or nm.begins_with("qora choy") or "kofe" in nm or "ichimlik" in nm or "kola" in nm or "sharbat" in nm or "ayron" in nm:
			ik = "tea"
		elif "somsa" in nm or "lavash" in nm or "burger" in nm or nm.begins_with("non"):
			ik = "bread"
		var card := Glass.ShopCard.new(ik, String(it[0]), "%s so'm" % UI.fmt(pr), extra, int(st.money) >= pr)
		card.pressed.connect(func():
			if main.life.eat(int(it[1]), float(it[2]), float(it[3]), String(it[0])):
				_refresh())
		grid.add_child(card)
	_close_btn(vb)

## Avtosalon (164-166): aylanadigan 3D ko'rinish, xususiyat chiziqlari, sinab ko'rish.
var _dealer_sel := 1
var _preview_pivot: Node3D

func _dealer() -> void:
	var st = main.state
	var vb := _dialog("Avtosalon", 980, 640)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	vb.add_child(hb)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 300
	hb.add_child(left)
	_text(left, "Balans: %s so'm" % UI.fmt(st.money), 18, UI.GOLD)
	for i in CarFactory.SPECS.size():
		if i == 0 or int(CarFactory.SPECS[i]["price"]) < 0:
			continue
		if CarFactory.SPECS[i].get("show", false) and not (main.crime and main.crime.show_day()) and not (i in st.owned):
			continue
		var idx: int = i
		var sp: Dictionary = CarFactory.SPECS[i]
		var b := _row(left, ("▶ " if i == _dealer_sel else "") + String(sp["name"]) + ("  (sizda bor)" if i in st.owned else ""), func():
			_dealer_sel = idx
			_refresh())
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(right)
	var sel: Dictionary = CarFactory.SPECS[_dealer_sel]
	# 3D ko'rinish
	var svc := SubViewportContainer.new()
	svc.custom_minimum_size = Vector2(600, 300)
	svc.stretch = true
	right.add_child(svc)
	var sv := SubViewport.new()
	sv.own_world_3d = true
	sv.transparent_bg = true
	sv.msaa_3d = Viewport.MSAA_4X
	svc.add_child(sv)
	var wenv := WorldEnvironment.new()
	var en := Environment.new()
	en.background_mode = Environment.BG_COLOR
	en.background_color = Color(0, 0, 0, 0)
	en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	en.ambient_light_color = Color(0.55, 0.6, 0.7)
	en.ambient_light_energy = 0.9
	en.tonemap_mode = Environment.TONE_MAPPER_AGX
	wenv.environment = en
	sv.add_child(wenv)
	var lt := DirectionalLight3D.new()
	lt.rotation = Vector3(-0.8, 0.6, 0)
	lt.light_energy = 1.6
	sv.add_child(lt)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.8, -6.4)
	cam.fov = 40.0
	sv.add_child(cam)
	cam.look_at(Vector3(0, 0.6, 0), Vector3.UP)
	_preview_pivot = Node3D.new()
	sv.add_child(_preview_pivot)
	_preview_pivot.add_child(CarFactory.build(sel))
	var floor_m := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 3.4
	cyl.bottom_radius = 3.4
	cyl.height = 0.05
	floor_m.mesh = cyl
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.12, 0.14, 0.17)
	fm.metallic = 0.6
	fm.roughness = 0.25
	floor_m.material_override = fm
	floor_m.position.y = -0.03
	sv.add_child(floor_m)
	_text(right, "%s · %s · %s so'm" % [sel["name"], sel["kind"], UI.fmt(int(sel["price"]))], 20, Color.WHITE)
	# xususiyat chiziqlari (166)
	for row in [["Tezlik", float(sel["max"]) / 36.0, "%d km/soat" % int(float(sel["max"]) * 3.6)], ["Tezlanish", float(sel["acc"]) / 10.0, ""],
			["Bak", float(sel["tank"]) / 50.0, "%d L" % int(sel["tank"])], ["Hajmi", float(sel["L"]) / 4.6, "%.1f m" % float(sel["L"])]]:
		var rh := HBoxContainer.new()
		var nl := UI.lbl(row[0], 15, Color(0.8, 0.85, 0.9), false)
		nl.custom_minimum_size.x = 100
		rh.add_child(nl)
		var pb := ProgressBar.new()
		pb.show_percentage = false
		pb.max_value = 1.0
		pb.value = clampf(row[1], 0.05, 1.0)
		pb.custom_minimum_size = Vector2(360, 10)
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var f1 := StyleBoxFlat.new()
		f1.bg_color = UI.NEON
		f1.set_corner_radius_all(4)
		var b1 := StyleBoxFlat.new()
		b1.bg_color = Color(1, 1, 1, 0.1)
		b1.set_corner_radius_all(4)
		pb.add_theme_stylebox_override("fill", f1)
		pb.add_theme_stylebox_override("background", b1)
		rh.add_child(pb)
		rh.add_child(UI.lbl("  " + row[2], 14, Color(0.7, 0.8, 0.9), false))
		right.add_child(rh)
	var bh := HBoxContainer.new()
	right.add_child(bh)
	var owned: bool = _dealer_sel in st.owned
	var idx2 := _dealer_sel
	var bb := UI.btn("Sotib olish" if not owned else "Sizda bor", func():
		buy_car(idx2)
		_refresh())
	bb.disabled = owned
	bh.add_child(bb)
	bh.add_child(UI.btn("Sinab ko'rish (60 s)", func():
		hide_all()
		main._capture_mouse()
		main.start_test_drive(idx2)))
	_close_btn(vb)

func _process_preview(delta: float) -> void:
	if _preview_pivot and is_instance_valid(_preview_pivot) and _preview_pivot.is_inside_tree():
		_preview_pivot.rotation.y += delta * 0.6

func buy_passport() -> void:
	var st = main.state
	if st.passport:
		return
	if _pay(PRICE_PASSPORT, "Pasport boji"):
		st.passport = true
		st.message("DXM", "Pasportingiz tayyor. Endi SIM karta olishingiz mumkin.")
		_toast("Pasport olindi!")
		main.save_game()

func buy_sim() -> void:
	var st = main.state
	if st.sim or not st.passport:
		return
	if _pay(PRICE_SIM, "SIM karta"):
		st.sim = true
		st.phone_number = "+998 9%d %03d %02d %02d" % [randi() % 10, randi() % 1000, randi() % 100, randi() % 100]
		st.message("Mobil aloqa", "Raqamingiz faollashtirildi: " + st.phone_number + ". Ish buyurtmalari endi telefonga keladi.")
		_toast("SIM karta olindi: " + st.phone_number)
		main.save_game()

func buy_car(idx: int) -> void:
	var st = main.state
	if idx in st.owned:
		return
	if _pay(int(CarFactory.SPECS[idx]["price"]), "Avtosalon: " + String(CarFactory.SPECS[idx]["name"])):
		st.owned.append(idx)
		st.fuel[idx] = float(CarFactory.SPECS[idx]["tank"])
		st.message("Avtosalon", "%s sizniki! Garajdan (Uy) tanlashingiz mumkin." % CarFactory.SPECS[idx]["name"])
		_toast("Yangi mashina: " + String(CarFactory.SPECS[idx]["name"]))
		main.save_game()

func refuel(id: String) -> void:
	var st = main.state
	if main.temp_vehicle:
		return
	var tank: float = CarFactory.SPECS[st.car]["tank"]
	var have: float = float(st.fuel.get(st.car, 0.0))
	var cost := int((tank - have) * main.econ.price(PRICE_BENZIN if id == "fuel" else PRICE_METAN))
	if cost <= 0:
		return
	if _pay(cost, "Zapravka"):
		st.fuel[st.car] = tank
		main.econ.event("fuel")
		_toast("Bak to'ldi")

# ---------- tuning ----------

const COLORS := [["Oq", Color(0.95, 0.95, 0.94)], ["Qora", Color(0.05, 0.05, 0.06)], ["Kumush", Color(0.62, 0.64, 0.67)], ["Qizil", Color(0.7, 0.05, 0.06)],
	["Ko'k", Color(0.08, 0.2, 0.6)], ["Yashil", Color(0.1, 0.45, 0.2)], ["Sariq", Color(0.95, 0.75, 0.1)], ["Binafsha", Color(0.4, 0.12, 0.5)]]
const RIMS := [["Kumush", Color(0.75, 0.76, 0.78)], ["Qora", Color(0.06, 0.06, 0.07)], ["Oltin", Color(0.85, 0.65, 0.2)], ["Xrom", Color(0.95, 0.95, 0.98)]]
const LAMPS := [["Iliq oq", Color(1.0, 0.92, 0.75)], ["Ksenon", Color(0.85, 0.92, 1.0)], ["Sariq", Color(1.0, 0.8, 0.3)], ["Ko'kish", Color(0.6, 0.75, 1.0)]]
const NEONS := [["Yashil", Color(0.2, 1, 0.4)], ["Ko'k", Color(0.2, 0.5, 1)], ["Pushti", Color(1, 0.2, 0.8)]]

func _tuning() -> void:
	var st = main.state
	var vb := _dialog("Tuning va ta'mirlash", 760, 720)
	if main.temp_vehicle:
		_text(vb, "Ish mashinasini tuning qilib bo'lmaydi.", 17, Color(1, 0.6, 0.4))
		_close_btn(vb)
		return
	var hp: float = float(st.health.get(st.car, 100.0))
	_text(vb, "%s · holati %d%% · balans %s so'm" % [CarFactory.SPECS[st.car]["name"], int(hp), UI.fmt(st.money)], 18, UI.GOLD)
	var pd: Dictionary = st.parts.get(st.car, {})
	var rep: int = int((100.0 - hp) * 6000) + (int(pd.get("hl", 0)) + int(pd.get("tl", 0))) * main.econ.price(180000)
	rep += pd.get("dents", []).size() * main.econ.price(120000) + (main.econ.price(650000) if pd.has("crack") else 0)
	var own: int = CarInspect.player_share(st, rep, false)
	_row(vb, "Ta'mirlash: %s so'm%s" % [UI.fmt(own), " (KASKO)" if own < rep else ""], func():
		if int(st.money) >= own and _pay(CarInspect.player_share(st, rep), "Ta'mirlash"):
			st.health[st.car] = 100.0
			st.parts.erase(st.car)
			if main.car != null:
				main.car.refresh_damage()
			_toast("Mashina ta'mirlandi")
			_refresh(), hp < 99.5 or not pd.is_empty())
	var hbs := HFlowContainer.new()
	var oil: float = float(st.oil.get(st.car, 0.0))
	var oil_p: int = main.econ.price(250000)
	hbs.add_child(UI.btn("Moy almashtirish (%d/%d km): %s" % [int(oil), int(main.econ.OIL_KM), UI.fmt(oil_p)], func():
		if _pay(oil_p, "Servis: moy"):
			st.oil[st.car] = 0.0
			_toast("Moy almashtirildi")
			_refresh(), 15))
	var tire_p: int = main.econ.price(350000)
	hbs.add_child(UI.btn("Shina almashtirish: %s" % UI.fmt(tire_p), func():
		if _pay(tire_p, "Servis: shina"):
			st.flat = false
			main.car.flat = false
			_toast("Yangi shina qo'yildi")
			_refresh(), 15))
	var t: Dictionary = st.tune(st.car)
	hbs.add_child(UI.btn("Usta bo'lib ishlash", func(): _seq_game("Mashina ta'miri", ["Kapotni ochish", "Akkumulyatorni uzish", "Shamni almashtirish", "Filtrni tozalash", "Moy quyish", "Akkumulyatorni ulash", "O't oldirib sinash"], 70000), 15))
	if not t.get("nitro", false):
		hbs.add_child(UI.btn("Nitro (Shift): 1 500 000", func():
			buy_tuning("nitro", true, 1500000)
			_refresh(), 15))
	if not t.get("antiradar", false):
		hbs.add_child(UI.btn("Antiradar: 450 000", func():
			buy_tuning("antiradar", true, 450000)
			_refresh(), 15))
	vb.add_child(hbs)
	_tune_row(vb, "Rang (300 000)", COLORS, "color", 300000)
	_tune_row(vb, "Disklar (400 000)", RIMS, "rim", 400000)
	_tune_row(vb, "Neon chiroq (800 000)", NEONS, "neon", 800000)
	var hb := HBoxContainer.new()
	hb.add_child(UI.lbl("Oyna tonirovkasi (200 000):", 16, Color.WHITE, false))
	for lv in [[0.0, "Yo'q"], [0.5, "O'rta"], [0.85, "Qora"]]:
		var v: float = lv[0]
		var b := UI.btn(lv[1] + (" ✓" if absf(float(t.get("tint", 0.0)) - v) < 0.01 else ""), func():
			buy_tuning("tint", v, 200000)
			_refresh(), 15)
		hb.add_child(b)
	vb.add_child(hb)
	_text(vb, "Diqqat: 50% dan qora tonirovka qonunga zid, militsiya jarima solishi mumkin.", 13, Color(1, 0.75, 0.4))
	var hb2 := HBoxContainer.new()
	hb2.add_child(UI.lbl("Pastlatish (500 000):", 16, Color.WHITE, false))
	for lv in [[0.0, "Standart"], [0.06, "Biroz"], [0.12, "Past"]]:
		var v2: float = lv[0]
		hb2.add_child(UI.btn(lv[1] + (" ✓" if absf(float(t.get("low", 0.0)) - v2) < 0.01 else ""), func():
			buy_tuning("low", v2, 500000)
			_refresh(), 15))
	vb.add_child(hb2)
	var hb3 := HBoxContainer.new()
	var eng := int(t.get("engine", 0))
	hb3.add_child(UI.lbl("Dvigatel: %d/3 bosqich (+8%% kuch)" % eng, 16, Color.WHITE, false))
	hb3.add_child(UI.btn("Kuchaytirish: 1 000 000", func():
		buy_tuning("engine", eng + 1, 1000000)
		_refresh(), 15))
	vb.add_child(hb3)
	var hb4 := HFlowContainer.new()
	hb4.add_child(UI.lbl("Glushitel (600 000):", 16, Color.WHITE, false))
	for lv in [[0, "Standart"], [1, "Sport"], [2, "To'g'ri oqim"]]:
		var ex: int = lv[0]
		hb4.add_child(UI.btn(lv[1] + (" ✓" if int(t.get("exhaust", 0)) == ex else ""), func():
			buy_tuning("exhaust", ex, 600000)
			_refresh(), 15))
	vb.add_child(hb4)
	_tune_row(vb, "Fara rangi (250 000)", LAMPS, "lamp", 250000)
	var hb5 := HFlowContainer.new()
	if bool(st.key_lost):
		hb5.add_child(UI.btn("Zaxira kalit: %s" % UI.fmt(main.econ.price(150000)), func():
			_toast(main.style.spare_key())
			_refresh(), 15))
	hb5.add_child(UI.btn("Signalizatsiya" + (" ✓" if bool(st.alarm) else ": %s" % UI.fmt(main.econ.price(400000))), func():
		_toast(main.style.buy_alarm())
		_refresh(), 15))
	vb.add_child(hb5)
	_close_btn(vb)

func _tune_row(vb: Control, label: String, opts: Array, key: String, price: int) -> void:
	var t: Dictionary = main.state.tune(main.state.car)
	var hb := HFlowContainer.new()
	hb.add_child(UI.lbl(label + ":", 16, Color.WHITE, false))
	for o in opts:
		var c: Color = o[1]
		var b := UI.btn(o[0], func():
			buy_tuning(key, c, price)
			_refresh(), 15)
		b.add_theme_color_override("font_color", c.lightened(0.3))
		if t.get(key) is Color and (t.get(key) as Color).is_equal_approx(c):
			b.text += " ✓"
		hb.add_child(b)
	vb.add_child(hb)

func buy_tuning(key: String, value, price: int) -> void:
	var st = main.state
	if key == "engine" and int(value) > 3:
		_toast("Dvigatel eng yuqori bosqichda", Color(1, 0.6, 0.4))
		return
	if not _pay(price, "Tuning: " + key):
		return
	var t: Dictionary = st.tune(st.car).duplicate()
	t[key] = value
	st.tuning[st.car] = t
	main._apply_car()
	_toast("Tuning tayyor!")
	main.save_game()

# ---------- avtomaktab ----------

## Avtomaktab sinfida kompyuterda: to'lov qabulxonada qilingan, test darhol boshlanadi.
func start_quiz() -> void:
	var q := QUIZ.duplicate()
	q.shuffle()
	_quiz = q.slice(0, 3)
	_quiz_i = 0
	open_shop("school")

func _school() -> void:
	var st = main.state
	var vb := _dialog("Avtomaktab", 680, 560)
	if st.licence:
		_text(vb, "✓ Sizda haydovchilik guvohnomasi bor.", 18, Color(0.5, 1, 0.6))
		_close_btn(vb)
		return
	if not st.passport:
		_text(vb, "Imtihonga yozilish uchun pasport kerak.", 17, Color(1, 0.6, 0.4))
		_close_btn(vb)
		return
	if _quiz.is_empty():
		_text(vb, "Imtihon ikki qismdan iborat:\n1) Nazariya: yo'l harakati qoidalari bo'yicha 3 ta savol.\n2) Amaliyot: 6 ta nazorat nuqtasidan urilmasdan va qizil chiroqdan o'tmasdan yurish.\nImtihon to'lovi: %s so'm." % UI.fmt(PRICE_SCHOOL))
		_row(vb, "Imtihonni boshlash (%s so'm)" % UI.fmt(PRICE_SCHOOL), func():
			if _pay(PRICE_SCHOOL, "Avtomaktab imtihoni"):
				var q := QUIZ.duplicate()
				q.shuffle()
				_quiz = q.slice(0, 3)
				_quiz_i = 0
				_refresh())
		_close_btn(vb)
		return
	var q: Array = _quiz[_quiz_i]
	_text(vb, "Savol %d/3" % (_quiz_i + 1), 16, UI.CYAN)
	_text(vb, q[0], 21, Color.WHITE)
	for i in q[1].size():
		var ans: int = i
		_row(vb, q[1][i], func():
			if ans == int(q[2]):
				_quiz_i += 1
				if _quiz_i >= 3:
					_quiz.clear()
					_toast("Nazariya topshirildi! Endi amaliy imtihon")
					hide_all()
					main._capture_mouse()
					main.start_school_car()
					main.jobs.start("school")
					return
				_refresh()
			else:
				_quiz.clear()
				_toast("Noto'g'ri javob. Imtihon topshirilmadi", Color(1, 0.45, 0.35))
				if main.interiors and main.interiors.inside == "school":
					hide_all()
					main._capture_mouse()
					main.interiors.quiz_failed()
					return
				_refresh())

# ---------- hujjatlar va buyumlar (maket 08) ----------

var _doc_sel := "id"
## Shisha "Hujjatlar" ekrani: chapda buyumlar katakchalari, o'ngda tanlangan hujjat kartasi
## (ID karta foto, F.I.Sh., tug'ilgan sana, JShShIR), pastda hujjat almashtirgichlari.
func _docs() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	panel_node = root
	root.add_child(Glass.Backdrop.new(get_viewport(), 0.3))
	var shl := Glass.shade(Vector2(1, 0), 0.5, 0.0, 0.7)
	UI.anchor(shl, 0, 0, 0.5, 1, 0, 0, 0, 0)
	root.add_child(shl)
	var stg := Glass.Stage.new()
	root.add_child(stg)
	var st = main.state
	var items := []
	items.append(["cash", Lang.t("Naqd"), UI.fmt(int(st.money)), true])
	if st.sim:
		items.append(["phone", Lang.t("Telefon"), String(st.phone_number), true])
	if not st.owned.is_empty():
		items.append(["key", Lang.t("Kalit"), String(CarFactory.SPECS[int(st.owned[0])]["name"]), true])
	if not st.id_card.is_empty():
		items.append(["id", Lang.t("ID karta"), "", true])
	if st.licence:
		items.append(["car", Lang.t("Guvohnoma"), "", true])
	for dk in [["tex", "Texko'rik"], ["osago", "OSAGO polisi"], ["kasko", "KASKO polisi"]]:
		if not st.owned.is_empty() and CarInspect.valid(st, dk[0]):
			items.append(["id", Lang.t(dk[1]), "%d kun" % CarInspect.days_left(st, dk[0]), true])
	var docs_n := int(not st.id_card.is_empty()) + int(st.licence) + int(st.sim)
	stg.add_child(Glass.place(Glass.spaced(Lang.t("Hujjatlar"), 40), 160, 150))
	var sub := Glass.row(8)
	sub.add_child(Glass.Ico.new("id", 16.0, Glass.SUB))
	sub.add_child(Glass.lbl("%d ta hujjat · %d ta buyum" % [docs_n, items.size()], 14, 500, Glass.SUB))
	Glass.place(sub, 160, 216)
	stg.add_child(sub)
	# chap belgilar ustuni
	var rail := Glass.col(16)
	Glass.place(rail, 50, 300)
	for k in ["cart", "id", "car", "home"]:
		var rb := Glass.RoundBtn.new(k, "", 40.0)
		rb.on = k == "id"
		rail.add_child(rb)
	stg.add_child(rail)
	# buyum katakchalari 5x2
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	Glass.place(grid, 160, 300)
	stg.add_child(grid)
	for i in 10:
		var tile := _DocTile.new()
		if i < items.size():
			var it: Array = items[i]
			tile.kind = it[0]
			tile.title = it[1]
			tile.note = it[2]
			tile.sel = (it[0] == "id" and _doc_sel == "id") or (it[0] == "car" and _doc_sel == "lic")
			var kk: String = it[0]
			tile.pressed.connect(func():
				if kk == "id" or kk == "car":
					_doc_sel = "id" if kk == "id" else "lic"
					_refresh())
		grid.add_child(tile)
	# o'ng: hujjat kartasi
	var card := Glass.Pane.new(Vector2(28, 24), Glass.GLASS, 26.0, 4.0, Glass.ICE)
	Glass.place(card, 1100, 300)
	card.custom_minimum_size = Vector2(520, 0)
	stg.add_child(card)
	var cv := Glass.col(10)
	card.add_child(cv)
	cv.add_child(Glass.cap("O'zbekiston Respublikasi", 11))
	var idc: Dictionary = st.id_card
	if _doc_sel == "lic":
		cv.add_child(Glass.lbl(Lang.t("Haydovchilik guvohnomasi") + " · B", 19, 700))
	else:
		cv.add_child(Glass.lbl(Lang.t("Shaxsiy guvohnoma") + " · ID karta", 19, 700))
	var hb := Glass.row(24)
	cv.add_child(hb)
	var ph := _IdPhoto.new()
	ph.custom_minimum_size = Vector2(130, 168)
	if FileAccess.file_exists("user://id_photo.png"):
		var pimg := Image.load_from_file("user://id_photo.png")
		if pimg:
			ph.tex = ImageTexture.create_from_image(pimg)
	hb.add_child(ph)
	var fv := Glass.col(6)
	hb.add_child(fv)
	var fam := String(idc.get("fam", "—")).to_upper()
	var ism := ("%s %s" % [idc.get("ism", ""), idc.get("ota", "")]).strip_edges().to_upper()
	for f in [["Familiya", fam], ["Ismi, otasining ismi", ism if ism != "" else "—"]]:
		fv.add_child(Glass.cap(Lang.t(f[0]), 10))
		fv.add_child(Glass.lbl(f[1], 17, 700))
	var r2 := Glass.row(28)
	for f in [["Tug'ilgan", String(idc.get("birth", "—"))], ["Karta raqami", String(idc.get("no", "—"))]]:
		var c2 := Glass.col(2)
		c2.add_child(Glass.cap(Lang.t(f[0]), 10))
		c2.add_child(Glass.lbl(f[1], 14, 600))
		r2.add_child(c2)
	fv.add_child(r2)
	if _doc_sel == "lic":
		fv.add_child(Glass.lbl(Lang.t("Toifa: B · Avtomaktab imtihoni topshirilgan"), 13, 500, Glass.SUB))
	var pin := String(idc.get("pinfl", ""))
	if pin != "":
		var pl := Glass.lbl("JShShIR  " + pin, 14, 500, Color(1, 1, 1, 0.75), 3)
		cv.add_child(pl)
	if idc.is_empty():
		cv.add_child(Glass.lbl(Lang.t("Hali ID karta yo'q: Davlat xizmatlari markaziga boring."), 14, 500, Glass.SUB))
	# hujjat almashtirgichlar
	var chips := Glass.row(12)
	Glass.place(chips, 1100, 690)
	stg.add_child(chips)
	var chip_list := [["id", "id", "ID karta", true], ["car", "lic", "Haydovchilik guvohnomasi", st.licence]]
	for ch in chip_list:
		var b := Glass.Item.new(String(ch[0]), Lang.t(String(ch[2])))
		b.disabled = not bool(ch[3])
		if _doc_sel == ch[1]:
			b.call_deferred("grab_focus")
		var sk: String = ch[1]
		b.pressed.connect(func():
			_doc_sel = sk
			_refresh())
		chips.add_child(b)
	var hn := Glass.hints([["Esc", Lang.t("Ortga")]])
	Glass.place(hn, 160, 1080 - 76)
	stg.add_child(hn)

class _DocTile extends Button:
	var kind := ""
	var title := ""
	var note := ""
	var sel := false
	func _init() -> void:
		flat = true
		custom_minimum_size = Vector2(120, 120)
		for stn in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(stn, StyleBoxEmpty.new())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var empty := kind == ""
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(1, 1, 1, 0.03 if empty else (0.10 if is_hovered() else 0.06))
		bg.set_corner_radius_all(18)
		bg.corner_detail = 10
		bg.border_color = Color(0.62, 0.89, 1.0, 0.9) if sel else Color(1, 1, 1, 0.08 if empty else 0.2)
		bg.set_border_width_all(1)
		if sel:
			bg.shadow_color = Color(0.62, 0.89, 1.0, 0.18)
			bg.shadow_size = 10
		draw_style_box(bg, r)
		if empty:
			return
		Glass.LineIcons.draw(self, kind, Vector2(size.x / 2.0, 40), 26.0, Color.WHITE, 1.6)
		var f: Font = UI._font(Glass.MR, 600, 0)
		var w := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(f, Vector2((size.x - w) / 2.0, 80), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
		if note != "":
			var f2: Font = UI._font(Glass.MR, 500, 0)
			var n := note.left(14)
			var w2 := f2.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string(f2, Vector2((size.x - w2) / 2.0, 100), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.5))

class _IdPhoto extends Control:
	var tex: Texture2D
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(1, 1, 1, 0.07)
		bg.set_corner_radius_all(12)
		bg.border_color = Color(1, 1, 1, 0.18)
		bg.set_border_width_all(1)
		draw_style_box(bg, r)
		if tex:
			draw_texture_rect(tex, r.grow(-4), false)
		else:
			Glass.LineIcons.draw(self, "user", size / 2.0, 54.0, Color(1, 1, 1, 0.8), 1.6)

## Tasdiq (65-maslahat): xira fon ustida bitta shisha, savol va ikkita yumaloq belgi (ha / yo'q).
func _confirm(text: String, on_yes: Callable) -> void:
	if panel_node == null:
		return
	var ov := Control.new()
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.mouse_filter = Control.MOUSE_FILTER_STOP
	panel_node.add_child(ov)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.add_child(dim)
	var stg := Glass.Stage.new()
	ov.add_child(stg)
	var p := Glass.Pane.new(Vector2(40, 28), Glass.GLASS, 26.0, 4.0, Glass.ICE)
	var v := Glass.col(22)
	var l := Glass.lbl(text, 20, 500)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 440
	v.add_child(l)
	var r := Glass.row(56)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	for it in [["check", Lang.t("Ha"), true], ["close", Lang.t("Yo'q"), false]]:
		var c := Glass.col(8)
		var b := Glass.RoundBtn.new(it[0], it[1], 56.0)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var yes: bool = it[2]
		b.pressed.connect(func():
			ov.queue_free()
			if yes:
				on_yes.call())
		c.add_child(b)
		var bl := Glass.lbl(it[1], 13, 500, Glass.SUB)
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.add_child(bl)
		r.add_child(c)
		if not yes:
			b.call_deferred("grab_focus")
	v.add_child(r)
	p.add_child(v)
	stg.add_child(p)
	p.modulate.a = 0.0
	var centre := func():
		p.position = Vector2(960, 540) - p.size / 2.0
		p.create_tween().tween_property(p, "modulate:a", 1.0, Glass.T_IN)
	centre.call_deferred()
	p.resized.connect(func(): p.position = Vector2(960, 540) - p.size / 2.0)

