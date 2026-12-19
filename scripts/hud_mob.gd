extends Control
## Mobil-birinchi piyoda HUD (12-18 namunasi). hud.gd ichida hud.neo o'rnida turadi (setup/adopt_map/update/toast
## bir xil), ma'lumotni hud.gd hisoblaydi, bu yerda faqat ko'rinish va barmoq tugmalari.
## Joylashuv (barmoq zonalari): chap past = joystik, o'ng past = harakat tugmalari, tepada kam ishlatiladiganlar
## (xarita, telefon, pauza). Markaz bo'sh: shahar ko'rinadi. Hamma narsa safe area ichida.

const UI = preload("res://scripts/ui_kit.gd")
const MobUI = preload("res://scripts/mob_ui.gd")
const TouchPad = preload("res://scripts/touch_pad.gd")
const LineIcons = preload("res://scripts/line_icons.gd")

const MAP_D := 224.0
const ACT_D := 160.0
const BTN_D := 112.0
const TOP_D := 100.0

var main
var hud
var stage
var pad: Control

var mini_vp: SubViewport
var mini_tex: TextureRect
var rings: _Rings
var street_l: Label
var mission: PanelContainer
var mission_l: Label
var mission_km: Label
var cash_l: Label
var time_l: Label
var place_l: Label
var stars: Label
var act_btn
var act_l: Label
var act_tag: PanelContainer
var act_box: HBoxContainer
var jump_btn
var phone_btn
var pause_btn
var speed_box: PanelContainer
var speed_l: Label
var toasts: VBoxContainer
var topc: VBoxContainer
var hint: PanelContainer
var hint_l: Label

var demo_prompt := ""          # suratlar uchun: o'yin bermasa ham shu ko'rsatiladi
var demo_task := ""
var _act_action := ""
var _last_prompt := "~"
var _last_mission := "~"
var _cash_shown := -1.0

func setup(m, h) -> void:
	main = m
	hud = h
	name = "MobHud"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage = MobUI.Stage.new()
	add_child(stage)
	_build()

func _btn(ic: String, d: float, t := "", acc := Color.WHITE) -> Control:
	var b = MobUI.RoundBtn.new(ic, d, t, acc)
	b.add_to_group("mob_btn")
	return b

func _bind(b, act: String) -> void:
	b.down.connect(func(): TouchPad.send(act, true))
	b.up.connect(func(): TouchPad.send(act, false))

func _build() -> void:
	var title := UI.title_font(700)
	# --- sensorli joystik va kamera (eng pastda: tugmalar ustida turadi)
	if MobUI.touch_on():
		pad = TouchPad.new()
		stage.add_child(pad)
		pad.setup(main, stage)
		stage.move_child(pad, 0)
	# --- dumaloq xarita (chap tepa) + sog'liq/kuch/to'qlik halqalari
	mini_vp = SubViewport.new()
	mini_vp.size = Vector2i(360, 360)
	mini_vp.transparent_bg = true
	mini_vp.disable_3d = true
	mini_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(mini_vp)
	var bg := Panel.new()
	var bgs := StyleBoxFlat.new()
	bgs.bg_color = Color(0.03, 0.05, 0.1, 0.9)
	bg.add_theme_stylebox_override("panel", bgs)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mini_vp.add_child(bg)
	var mapw := Control.new()
	mapw.mouse_filter = Control.MOUSE_FILTER_STOP
	mapw.add_to_group("mob_btn")
	stage.pin(mapw, 0, 0, Vector2(0, 0), Vector2(MAP_D + 40, MAP_D + 40))
	mini_tex = TextureRect.new()
	mini_tex.texture = mini_vp.get_texture()
	mini_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mini_tex.stretch_mode = TextureRect.STRETCH_SCALE
	mini_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = _circle_shader()
	mini_tex.material = sm
	mini_tex.position = Vector2(20, 20)
	mini_tex.size = Vector2(MAP_D, MAP_D)
	mapw.add_child(mini_tex)
	rings = _Rings.new()
	rings.position = Vector2.ZERO
	rings.size = Vector2(MAP_D + 40, MAP_D + 40)
	mapw.add_child(rings)
	mapw.gui_input.connect(func(e: InputEvent):
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
			TouchPad.send("map", true)
			TouchPad.send("map", false)
			mapw.accept_event())
	street_l = MobUI.lbl("", 26, MobUI.WHITE, UI.body_font(800))
	street_l.uppercase = true
	street_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	street_l.clip_text = true
	stage.pin(street_l, 0, 0, Vector2(-20, MAP_D + 42), Vector2(MAP_D + 80, 36))
	# --- vazifa (tepa markaz): ikat chiziqli shisha tasma
	mission = PanelContainer.new()
	var ms := MobUI.glass(30)
	ms.content_margin_left = 0
	ms.content_margin_top = 12
	ms.content_margin_bottom = 12
	mission.add_theme_stylebox_override("panel", ms)
	mission.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mh := HBoxContainer.new()
	mh.add_theme_constant_override("separation", 18)
	mission.add_child(mh)
	var ik := MobUI.Ikat.new(true)
	ik.custom_minimum_size = Vector2(8, 0)
	mh.add_child(ik)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", -2)
	mh.add_child(mv)
	mv.add_child(MobUI.lbl("VAZIFA", 18, MobUI.GOLD, UI.title_font(600)))
	mission_l = MobUI.lbl("", 30, MobUI.WHITE, UI.body_font(700))
	mission_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mission_l.max_lines_visible = 2
	mission_l.custom_minimum_size.x = 560
	mv.add_child(mission_l)
	mission_km = MobUI.lbl("", 26, MobUI.SUB, MobUI.tnum(UI.body_font(800)))
	mission_km.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mh.add_child(mission_km)
	var pad_r := Control.new()
	pad_r.custom_minimum_size = Vector2(10, 0)
	mh.add_child(pad_r)
	mission.visible = false
	# vazifa va xabarlar bitta ustunda: xabar hech qachon vazifa ustiga chiqmaydi
	topc = VBoxContainer.new()
	topc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	topc.add_theme_constant_override("separation", 12)
	stage.pin(topc, 0.5, 0, Vector2(0, 6), Vector2(900, 460))
	stage.safe.resized.connect(_relayout)
	mission.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	topc.add_child(mission)
	# --- pul, soat, joy (o'ng tepa), ostida pauza va telefon
	var tr := VBoxContainer.new()
	tr.add_theme_constant_override("separation", -4)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.pin(tr, 1, 0, Vector2(-TOP_D - 24, 4), Vector2(520, 140))
	cash_l = MobUI.lbl("0", 46, MobUI.WHITE, MobUI.tnum(title))
	cash_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tr.add_child(cash_l)
	time_l = MobUI.lbl("", 28, MobUI.WHITE, MobUI.tnum(UI.body_font(800)))
	time_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tr.add_child(time_l)
	place_l = MobUI.lbl("", 22, MobUI.SUB, UI.body_font(700))
	place_l.uppercase = true
	place_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tr.add_child(place_l)
	stars = MobUI.lbl("", 30, MobUI.GOLD, UI.body_font(800))
	stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tr.add_child(stars)
	pause_btn = _btn("menu", TOP_D)
	stage.pin(pause_btn, 1, 0, Vector2(0, 4), Vector2(TOP_D, TOP_D))
	_bind(pause_btn, "menu")
	phone_btn = _btn("phone", TOP_D)
	stage.pin(phone_btn, 1, 0, Vector2(0, TOP_D + 24), Vector2(TOP_D, TOP_D))
	_bind(phone_btn, "phone")
	# --- harakat tugmalari (o'ng past): vaziyatga qarab katta tugma + sakrash
	act_btn = _btn("hand", ACT_D, "", MobUI.GOLD)
	act_btn.ring = Color(MobUI.GOLD, 0.85)
	act_btn.fill = Color(0.07, 0.06, 0.03, 0.62)
	stage.pin(act_btn, 1, 1, Vector2(-BTN_D - 40, -64), Vector2(ACT_D, ACT_D))
	act_btn.down.connect(func():
		if _act_action != "":
			TouchPad.send(_act_action, true))
	act_btn.up.connect(func():
		if _act_action != "":
			TouchPad.send(_act_action, false))
	act_btn.visible = false
	# harakat nomi: tugmaning chap tomonida shisha yorliq (uzun nom 2 qatorga o'raladi, ekrandan chiqmaydi)
	act_tag = PanelContainer.new()
	var ats := MobUI.glass(22, MobUI.GLASS_HI)
	ats.content_margin_top = 10
	ats.content_margin_bottom = 10
	ats.border_color = Color(MobUI.GOLD, 0.55)
	act_tag.add_theme_stylebox_override("panel", ats)
	act_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	act_l = MobUI.lbl("", 27, MobUI.WHITE, UI.body_font(800))
	act_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	act_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	act_l.max_lines_visible = 2
	act_tag.add_child(act_l)
	var atb := HBoxContainer.new()
	act_box = atb
	atb.alignment = BoxContainer.ALIGNMENT_END
	atb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.pin(atb, 1, 1, Vector2(-BTN_D - 40, -64 - ACT_D - 14), Vector2(520, 110))   # harakat tugmasi ustida, o'ngga tekis
	act_tag.size_flags_vertical = Control.SIZE_SHRINK_END
	atb.add_child(act_tag)
	act_tag.visible = false
	jump_btn = _btn("jump", BTN_D)
	stage.pin(jump_btn, 1, 1, Vector2(0, -24), Vector2(BTN_D, BTN_D))
	_bind(jump_btn, "handbrake")
	jump_btn.visible = MobUI.touch_on()
	# --- mashinada: tezlik (vaqtincha; mashina HUD keyingi bosqich)
	speed_box = PanelContainer.new()
	speed_box.add_theme_stylebox_override("panel", MobUI.glass(30))
	speed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_l = MobUI.lbl("0", 56, MobUI.WHITE, MobUI.tnum(title))
	speed_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	speed_box.add_child(speed_l)
	stage.pin(speed_box, 0.5, 1, Vector2(0, -10), Vector2(220, 100))
	speed_box.visible = false
	# --- o'rgatish/maslahat (past markaz: ikki bosh barmoq orasidagi bo'sh joy)
	hint = PanelContainer.new()
	hint.add_theme_stylebox_override("panel", MobUI.glass(26, MobUI.GLASS_HI))
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_l = MobUI.lbl("", 26, MobUI.WHITE, UI.body_font(700))
	hint_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_l.custom_minimum_size.x = 560
	hint.add_child(hint_l)
	var hbox := CenterContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.pin(hbox, 0.5, 1, Vector2(0, -16), Vector2(640, 150))
	hbox.add_child(hint)
	hint.visible = false
	# --- xabarlar (vazifa ostida, markazda)
	toasts = VBoxContainer.new()
	toasts.add_theme_constant_override("separation", 10)
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toasts.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	topc.add_child(toasts)
	_relayout()

## Planshet (4:3) da o'rtada joy kam: vazifa pul bloki ostiga tushadi, ustma-ust chiqmaydi.
func _relayout() -> void:
	var w: float = stage.safe.size.x
	var narrow := w < 1750.0
	var tablet := w < 1250.0   # 4:3: xarita ostiga, chap tomondan
	if tablet:
		stage.pin(topc, 0, 0, Vector2(MAP_D + 70, 170), Vector2(w - MAP_D - 70, 400))
	else:
		stage.pin(topc, 0.5, 0, Vector2(0, 150 if narrow else 6), Vector2(720 if narrow else 900, 400))
	mission_l.custom_minimum_size.x = clampf((w - MAP_D - 260) if tablet else (520.0 if narrow else 600.0), 360.0, 600.0)
	topc.alignment = BoxContainer.ALIGNMENT_BEGIN
	# planshetda xabarlar pastroq tushadi: harakat nomi tugmaning chap yonida turadi
	if act_box == null:
		return
	if tablet:
		stage.pin(act_box, 1, 1, Vector2(-BTN_D - 40 - ACT_D - 16, -64 - ACT_D / 2.0 + 55), Vector2(400, 110))
	else:
		stage.pin(act_box, 1, 1, Vector2(-BTN_D - 40, -64 - ACT_D - 14), Vector2(520, 110))

static func _circle_shader() -> Shader:
	var s := Shader.new()
	s.code = """shader_type canvas_item;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float d = length(UV - 0.5) * 2.0;
	float m = 1.0 - smoothstep(0.97, 1.0, d);
	float vig = mix(1.0, 0.72, smoothstep(0.55, 1.0, d));
	COLOR = vec4(c.rgb * vig, c.a * m);
}"""
	return s

## hud.map dumaloq xaritaga ko'chiriladi (chizishni minimap.gd o'zi qiladi).
func adopt_map(map: Control) -> void:
	map.reparent(mini_vp, false)
	map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map.material = null
	map.radius = 180.0
	map.span = 220.0
	if "road_col" in map:
		map.road_col = Color(0.62, 0.74, 1.0, 0.9)
		map.bld_col = Color(0.22, 0.36, 0.72, 0.6)
		map.route_col = MobUI.GOLD

# ---------------------------------------------------------------- yangilash

const ICON_MAP := {"door": "door", "seat": "home", "car": "car", "talk": "chat", "coin": "cash", "hand": "hand"}

func update(dt: float) -> void:
	var st = main.state
	var in_car: bool = main.mode == "car"
	var big_open: bool = hud.bigmap != null and hud.bigmap.visible
	# pul
	var money := float(st.money)
	if _cash_shown < 0.0:
		_cash_shown = money
	_cash_shown = move_toward(_cash_shown, money, maxf(absf(money - _cash_shown) * dt * 4.0, 50.0))
	var ct := UI.fmt(int(round(_cash_shown))) + " so'm"
	if cash_l.text != ct:
		cash_l.text = ct
	var h := int(st.hour)
	var tt := "%02d:%02d" % [h, int((float(st.hour) - h) * 60.0)]
	if time_l.text != tt:
		time_l.text = tt
	var area: String = String(hud.area_l.text) if hud.area_l != null else ""
	if place_l.text != area:
		place_l.text = area
	var w: int = int(main.police.wanted) if main.police != null else 0
	stars.text = "★".repeat(w)
	# xarita halqalari
	var health := minf(1.0 - 0.3 * float(st.sick), float(st.hp) / 100.0)
	if in_car:
		health = float(main.cur_health()) / 100.0
	rings.set_vals(clampf(health, 0, 1), clampf(float(st.energy) / 100.0, 0, 1), clampf(float(st.hunger) / 100.0, 0, 1))
	var wn: String = String(hud.where_l.text) if hud.where_l != null else ""
	if street_l.text != wn:
		street_l.text = wn
	var map_on: bool = main.settings.data.get("hud_map", true) and not big_open
	mini_tex.get_parent().visible = map_on
	street_l.visible = map_on and wn != ""
	# vazifa
	var raw: String = demo_task if demo_task != "" else (String(hud.task_l.text) if hud.task_l != null else "")
	var plain := RegEx.create_from_string("\\[[^\\]]*\\]").sub(raw, "", true).strip_edges()
	if plain != _last_mission:
		_last_mission = plain
		mission_l.text = plain
	var km := _route_km()
	mission_km.text = "" if km < 0.0 else ("%d m" % int(km * 1000.0) if km < 1.0 else "%.1f km" % km)
	mission.visible = plain != "" and not big_open and not (hud.talk_box != null and hud.talk_box.visible)
	# vaziyatga qarab harakat tugmasi: o'yin yonida haqiqiy narsa bo'lgandagina "E: ..." beradi
	var pt := ""
	var pk := ""
	if hud.prompt_l != null and hud.prompt_box != null:
		pt = String(hud.prompt_l.text)
		pk = String(hud.prompt_key.text)
		hud.prompt_box.visible = false
	if demo_prompt != "":
		pk = demo_prompt.get_slice(": ", 0)
		pt = demo_prompt.get_slice(": ", 1)
	var ptxt := pk + "|" + pt
	if ptxt != _last_prompt:
		_last_prompt = ptxt
		_act_action = _action_for_key(pk) if pt != "" else ""
		var show: bool = pt != "" and _act_action != ""
		var short := pt.get_slice(" (", 0)   # qavs ichidagi izoh tugmada emas
		act_l.text = short
		act_l.custom_minimum_size.x = minf(380.0, UI.body_font(800).get_string_size(short, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x + 4.0)
		var kind: String = String(hud.prompt_icon.kind) if hud.prompt_icon != null else "hand"
		if demo_prompt != "":
			kind = "door" if "kir" in pt.to_lower() else "hand"
		act_btn.icon = String(ICON_MAP.get(kind, "hand"))
		act_btn.text = "" if MobUI.touch_on() else pk
		act_btn.queue_redraw()
		_pop(act_btn, show)
		act_tag.visible = show
	# eski HUD qismlari: maslahat oynasi bizning tasmaga, "Saqlandi" belgisi past markazga
	var ht := ""
	if hud.hint_l != null:
		ht = String(hud.hint_l.text)
		if hud.help_box != null:
			hud.help_box.visible = false
	if MobUI.touch_on():
		ht = _touch_hint(ht, in_car)
	if hint_l.text != ht:
		hint_l.text = ht
	hint.visible = ht != "" and not big_open and not in_car
	var sd = hud.get("_save_dot")
	if sd != null and sd.anchor_top != 1.0:
		UI.anchor(sd, 0.5, 1, 0.5, 1, -60, -44, 60, -20)
	if sd != null and hint.visible:
		sd.visible = false   # maslahat tasmasi bilan ustma-ust chiqmasin
	# mashinada tezlik
	speed_box.visible = in_car and not big_open
	if in_car:
		var s := "%d" % int(absf(float(main.car.v)) * 3.6)
		if speed_l.text != s:
			speed_l.text = s
	if jump_btn.visible == in_car and MobUI.touch_on():
		jump_btn.visible = not in_car

## O'rgatish matnlari klaviatura tugmalarini aytadi; sensorli rejimda ekrandagi tugmalar bilan aytiladi.
static func _touch_hint(t: String, in_car: bool) -> String:
	if not t.begins_with("O'rgatish "):
		return t
	var n := t.substr(10, 3)
	match n:
		"1/5":
			return "O'rgatish 1/5: chap tomonda barmoqni suring, oxirigacha sursangiz yugurasiz" if not in_car else "O'rgatish 1/5: chap barmoq bilan haydang"
		"2/5":
			return "O'rgatish 2/5: chap tepadagi xaritaga bosing, manzilni belgilang"
		"3/5":
			return "O'rgatish 3/5: o'ng tepadagi telefon tugmasini bosing (ish, bank, xabarlar)"
		"4/5":
			return "O'rgatish 4/5: tushish tugmasini bosing"
		"5/5":
			return "O'rgatish 5/5: " + t.get_slice(": ", 1).get_slice(" va ", 0) + " va o'ngdagi oltin tugmani bosing: pasport oling"
	return t

func _pop(c: Control, show: bool) -> void:
	if show == c.visible:
		return
	if show:
		c.visible = true
		c.scale = Vector2.ONE * 0.6
		c.modulate.a = 0.0
		var tw := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(c, "scale", Vector2.ONE, MobUI.T)
		tw.tween_property(c, "modulate:a", 1.0, MobUI.T)
	else:
		var tw2 := create_tween()
		tw2.tween_property(c, "modulate:a", 0.0, 0.14)
		tw2.tween_callback(c.hide)

## "E" -> "interact", "F" -> "enter_car" (o'yinchi tugmani o'zgartirgan bo'lsa ham to'g'ri).
func _action_for_key(k: String) -> String:
	if k == "":
		return "interact"
	for a in ["interact", "enter_car", "phone", "map", "handbrake", "radio", "horn"]:
		if main.settings.key_name(a) == k:
			return a
	return "interact"

func _route_km() -> float:
	var r: PackedVector2Array = main.route
	if r.size() < 2:
		return -1.0
	var L := 0.0
	for i in range(r.size() - 1):
		L += r[i].distance_to(r[i + 1])
	return L / 1000.0

# ---------------------------------------------------------------- xabarlar

func toast(title: String, body: String, accent := MobUI.TURQ, secs := 4.0) -> void:
	while toasts.get_child_count() >= 1:   # bitta xabar: katta HUD da ikkinchisi tugmalarga yetib borardi
		var old := toasts.get_child(0)
		toasts.remove_child(old)
		old.queue_free()
	var p := PanelContainer.new()
	var sb := MobUI.glass(24, MobUI.GLASS_HI)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	if title != "":
		v.add_child(MobUI.lbl(title.to_upper(), 20, accent, UI.body_font(800)))
	var b := MobUI.lbl(body, 27, Color(1, 1, 1, 0.95), UI.body_font(600))
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size.x = 520
	v.add_child(b)
	toasts.add_child(p)
	p.modulate.a = 0.0
	var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(p, "modulate:a", 1.0, MobUI.T)
	tw.tween_interval(secs)
	tw.tween_property(p, "modulate:a", 0.0, 0.14)
	tw.tween_callback(p.queue_free)

func bump(_secs := 2.0) -> void:
	pass

# ---------------------------------------------------------------- vidjetlar

## Xarita atrofidagi uch halqa: tashqi sog'liq (anor), o'rta kuch (feruza), ichki to'qlik (oltin).
## To'la halqa ko'rinmaydi deyarli; kamaysa yorqinlashadi (HUD tinch turadi).
class _Rings extends Control:
	var v := [1.0, 1.0, 1.0]
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func set_vals(a: float, b: float, c: float) -> void:
		var n := [a, b, c]
		for i in 3:
			if absf(float(n[i]) - float(v[i])) > 0.004:
				v = n
				queue_redraw()
				return
	func _draw() -> void:
		var c := size / 2.0
		var r0 := minf(size.x, size.y) / 2.0 - 20.0
		draw_arc(c, r0 + 2.0, 0, TAU, 96, Color(1, 1, 1, 0.28), 3.0, true)
		var cols := [MobUI.ANOR, MobUI.TURQ, MobUI.GOLD]
		for i in 3:
			var r := r0 + 9.0 + i * 0.0
			# uch yoy: har biri 110 daraja, oralari ochiq (soat 7 dan boshlab)
			var a0 := deg_to_rad(130.0 + i * 120.0)
			var span := deg_to_rad(108.0)
			var val: float = v[i]
			var col: Color = cols[i]
			draw_arc(c, r, a0, a0 + span, 40, Color(col, 0.22), 7.0, true)
			var low := val < 0.25
			draw_arc(c, r, a0, a0 + span * maxf(0.01, val), 40, Color(col, 1.0 if low else 0.85), 7.0, true)
