extends Control
## "Tungi shahar" HUD (v0.9.56): Firdavs tanlagan UI prototipi (design/ui-prototype/index.html, 12:25 "o'yinga chiqar").
## Ko'k lavha sozlamada qoladi (hud_look). Bu tugun hud.gd ichida, hud o'zining eski tugunlarini yashiradi, ma'lumotni
## o'zi hisoblaydi; bu yerda faqat ko'rinish. Qoidalar: ekran nusxasi va blur yo'q (oddiy shaffof StyleBox),
## statik qismlar bir marta chiziladi, kompas va spidometr faqat qiymat o'zgarganda qayta chiziladi.

const UI = preload("res://scripts/ui_kit.gd")

const C_GLASS := Color(0.047, 0.063, 0.094, 0.70)
const C_CARD := Color(0.07, 0.094, 0.141, 0.86)
const C_SUB := Color(1, 1, 1, 0.68)
const C_CYAN := Color("00f0ff")
const C_MAG := Color("ff3cac")
const C_GOLD := Color("ffb800")
const C_HP := Color("10b981")
const C_ARMOR := Color("0ea5e9")
const C_STAM := Color("f59e0b")
const C_POLICE := Color("2563eb")
const C_RED := Color("ef4444")
const SHADOW := Color(0, 0, 0, 0.82)
const T_IN := 0.22
const T_OUT := 0.14
const CALM_ALPHA := 0.72
const FREQ := ["", "101.4 FM", "104.2 FM", "90.0 FM", "88.8 FM", "MP3"]

var main
var hud

var radio: Control
var radio_name: Label
var radio_freq: Label
var radio_bars: _Bars
var compass: _Compass
var alert: PanelContainer
var alert_sign: _LimitSign
var alert_t: Label
var alert_s: Label
var cash_l: Label
var cash_unit: Label
var cash_add: Label
var place_l: Label
var wx_icon: _Wx
var stars: _Stars
var stars_l: Label
var mini_vp: SubViewport
var mini_tex: TextureRect
var mini_street: Label
var vit_bars: Array = []
var vit_lbl: Array = []
var mission: RichTextLabel
var gauge: _Gauge
var keys: VBoxContainer
var toasts: VBoxContainer

var _cash_shown := -1.0
var _cash_target := 0
var _add_t := 0.0
var _busy_until := 0.0
var _alpha_target := -1.0
var _alpha_tw: Tween
var _last_station := -1
var _radio_t := 0.0
var _last_mission := ""
var _last_place := ""
var _in_car := false
var _alert_key := ""

func setup(m, h) -> void:
	main = m
	hud = h
	name = "NeoHud"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build()

# ---------------------------------------------------------------- qurish

static func lbl(t: String, size: int, col: Color, font: Font = null) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", font if font != null else UI.body_font(700))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", SHADOW)
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## Raqamlar sakramasin: tabular figures.
static func num_font(base: Font) -> Font:
	var fv := FontVariation.new()
	fv.base_font = base
	fv.opentype_features = {"tnum": 1}
	return fv

static func glass(card := false, r := 18) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = C_CARD if card else C_GLASS
	s.set_corner_radius_all(r)
	s.border_color = Color(1, 1, 1, 0.10)
	s.set_border_width_all(1)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 12
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	s.anti_aliasing = true
	return s

## c ni ekran chetidan siljish bilan joylash (manfiy = o'ng/past chetdan ichkariga).
func _place(c: Control, ax: float, ay: float, off: Vector2, sz: Vector2, parent: Control = null) -> void:
	(parent if parent != null else self).add_child(c)
	var x0 := off.x - (sz.x if ax == 1.0 else (sz.x * 0.5 if ax == 0.5 else 0.0))
	var y0 := off.y - (sz.y if ay == 1.0 else 0.0)
	UI.anchor(c, ax, ay, ax, ay, x0, y0, x0 + sz.x, y0 + sz.y)

func _build() -> void:
	var title := UI.title_font(700)
	var tnum := num_font(UI.title_font(700))
	# --- radio (chap tepa)
	radio = HBoxContainer.new()
	radio.add_theme_constant_override("separation", 12)
	radio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(radio, 0, 0, Vector2(56, 46), Vector2(360, 44))
	radio_bars = _Bars.new()
	radio_bars.custom_minimum_size = Vector2(28, 26)
	radio_bars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	radio.add_child(radio_bars)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", -4)
	radio.add_child(rv)
	radio_name = lbl("TOSHKENT FM", 17, Color.WHITE, UI.body_font(800))
	radio_name.uppercase = true
	rv.add_child(radio_name)
	radio_freq = lbl("101.4 FM", 13, C_SUB, UI.body_font(600))
	rv.add_child(radio_freq)
	radio.modulate.a = 0.0
	radio.visible = false
	# --- kompas (tepa markaz)
	compass = _Compass.new()
	_place(compass, 0.5, 0, Vector2(0, 34), Vector2(620, 52))
	# --- ogohlantirish (kompas ostida)
	alert = PanelContainer.new()
	var ab := glass(true, 14)
	ab.bg_color = Color(0.29, 0.17, 0.08, 0.86)
	ab.border_color = Color(C_STAM, 0.45)
	alert.add_theme_stylebox_override("panel", ab)
	alert.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(alert, 0.5, 0, Vector2(0, 110), Vector2(380, 70))
	var ah := HBoxContainer.new()
	ah.add_theme_constant_override("separation", 14)
	alert.add_child(ah)
	alert_sign = _LimitSign.new()
	alert_sign.custom_minimum_size = Vector2(40, 40)
	alert_sign.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ah.add_child(alert_sign)
	var av := VBoxContainer.new()
	av.add_theme_constant_override("separation", 0)
	ah.add_child(av)
	alert_t = lbl("TEZLIK KAMERASI · 300 M", 16, Color(1.0, 0.86, 0.6), UI.body_font(800))
	av.add_child(alert_t)
	alert_s = lbl("", 13, C_SUB, UI.body_font(600))
	av.add_child(alert_s)
	alert.visible = false
	# --- pul, joy, soat, qidiruv (o'ng tepa)
	var tr := VBoxContainer.new()
	tr.add_theme_constant_override("separation", 2)
	tr.alignment = BoxContainer.ALIGNMENT_BEGIN
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(tr, 1, 0, Vector2(-60, 40), Vector2(640, 200))
	var cr := HBoxContainer.new()
	cr.alignment = BoxContainer.ALIGNMENT_END
	cr.add_theme_constant_override("separation", 14)
	tr.add_child(cr)
	var wal := _Wallet.new()
	wal.custom_minimum_size = Vector2(28, 40)
	wal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cr.add_child(wal)
	cash_l = lbl("0", 40, Color.WHITE, tnum)
	cr.add_child(cash_l)
	cash_unit = lbl("SO'M", 17, Color.WHITE, UI.body_font(800))
	cash_unit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cr.add_child(cash_unit)
	cash_add = lbl("", 16, C_HP, num_font(UI.body_font(800)))
	cash_add.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tr.add_child(cash_add)
	var pr := HBoxContainer.new()
	pr.alignment = BoxContainer.ALIGNMENT_END
	pr.add_theme_constant_override("separation", 10)
	tr.add_child(pr)
	place_l = lbl("", 16, Color.WHITE, num_font(UI.body_font(800)))
	place_l.uppercase = true
	pr.add_child(place_l)
	wx_icon = _Wx.new()
	wx_icon.custom_minimum_size = Vector2(22, 22)
	wx_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pr.add_child(wx_icon)
	stars = _Stars.new()
	stars.custom_minimum_size = Vector2(170, 34)
	stars.size_flags_horizontal = Control.SIZE_SHRINK_END
	tr.add_child(stars)
	stars_l = lbl("", 12, Color(1, 1, 1, 0.8), UI.body_font(800))
	stars_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tr.add_child(stars_l)
	stars.visible = false
	stars_l.visible = false
	# --- qiya minimap (chap past): xarita SubViewport ga chiziladi, perspektiva shaderi bilan ko'rsatiladi
	mini_vp = SubViewport.new()
	mini_vp.size = Vector2i(440, 330)
	mini_vp.transparent_bg = true
	mini_vp.disable_3d = true
	mini_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(mini_vp)
	var bg := Panel.new()
	var bgs := StyleBoxFlat.new()
	bgs.bg_color = Color(0.03, 0.05, 0.12, 0.92)
	bgs.set_corner_radius_all(26)
	bg.add_theme_stylebox_override("panel", bgs)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mini_vp.add_child(bg)
	mini_tex = TextureRect.new()
	mini_tex.texture = mini_vp.get_texture()
	mini_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mini_tex.stretch_mode = TextureRect.STRETCH_SCALE
	mini_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sm := ShaderMaterial.new()
	sm.shader = _tilt_shader()
	mini_tex.material = sm
	_place(mini_tex, 0, 1, Vector2(40, -112), Vector2(420, 290))
	mini_street = lbl("", 15, Color(1, 1, 1, 0.85), UI.body_font(800))
	mini_street.uppercase = true
	mini_street.rotation = -0.2
	_place(mini_street, 0, 1, Vector2(70, -150), Vector2(360, 26))
	# --- hayotiy ko'rsatkichlar (minimap ostida): sog'liq, kuch, to'qlik
	var vit := VBoxContainer.new()
	vit.add_theme_constant_override("separation", 6)
	vit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(vit, 0, 1, Vector2(64, -40), Vector2(384, 76))
	for spec in [["heart", C_HP], ["pillow", C_ARMOR], ["piyola", C_STAM]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		vit.add_child(row)
		var ic := _Ico.new(String(spec[0]), spec[1])
		ic.custom_minimum_size = Vector2(16, 20)
		row.add_child(ic)
		var bar := _Bar.new(spec[1])
		bar.custom_minimum_size = Vector2(230, 20)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(bar)
		var l := lbl("100%", 13, Color.WHITE, num_font(UI.body_font(800)))
		l.custom_minimum_size.x = 46
		row.add_child(l)
		vit_bars.append(bar)
		vit_lbl.append(l)
	# --- vazifa (past markaz)
	mission = RichTextLabel.new()
	mission.bbcode_enabled = true
	mission.fit_content = true
	mission.scroll_active = false
	mission.autowrap_mode = TextServer.AUTOWRAP_OFF
	mission.add_theme_font_override("normal_font", UI.body_font(700))
	mission.add_theme_font_override("bold_font", UI.title_font(700))
	mission.add_theme_font_size_override("normal_font_size", 23)
	mission.add_theme_font_size_override("bold_font_size", 21)
	mission.add_theme_color_override("font_shadow_color", SHADOW)
	mission.add_theme_constant_override("shadow_offset_y", 3)
	mission.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(mission, 0.5, 1, Vector2(0, -56), Vector2(1100, 40))
	# --- spidometr va mashina tugmalari (o'ng past)
	gauge = _Gauge.new()
	gauge.f_big = num_font(UI.title_font(800))
	gauge.f_small = UI.body_font(800)
	_place(gauge, 1, 1, Vector2(-50, -36), Vector2(330, 300))
	gauge.visible = false
	gauge.modulate.a = 0.0
	keys = VBoxContainer.new()
	keys.add_theme_constant_override("separation", 10)
	keys.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(keys, 1, 1, Vector2(-392, -104), Vector2(190, 150))
	for k in [["enter_car", "Tushish"], ["radio", "Radio"], ["hazard", "Avariya chirog'i"], ["cruise", "Kruiz"]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		keys.add_child(row)
		var kp := PanelContainer.new()
		var ks := StyleBoxFlat.new()
		ks.bg_color = Color(0.047, 0.063, 0.094, 0.55)
		ks.border_color = Color(1, 1, 1, 0.55)
		ks.set_border_width_all(1)
		ks.set_corner_radius_all(6)
		ks.content_margin_left = 7
		ks.content_margin_right = 7
		ks.content_margin_top = 1
		ks.content_margin_bottom = 1
		kp.add_theme_stylebox_override("panel", ks)
		kp.custom_minimum_size = Vector2(28, 26)
		var kl := lbl(_key_name(String(k[0])), 13, Color.WHITE, UI.body_font(800))
		kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		kp.add_child(kl)
		row.add_child(kp)
		row.add_child(lbl(String(k[1]), 15, Color(1, 1, 1, 0.92), UI.body_font(700)))
	keys.visible = false
	# --- xabarlar ustuni (spidometr ustida)
	toasts = VBoxContainer.new()
	toasts.add_theme_constant_override("separation", 10)
	toasts.alignment = BoxContainer.ALIGNMENT_END
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(toasts, 1, 1, Vector2(-50, -360), Vector2(400, 420))

static func _key_name(act: String) -> String:
	for e in InputMap.action_get_events(act):
		if e is InputEventKey:
			var kc: int = (e as InputEventKey).physical_keycode if (e as InputEventKey).keycode == 0 else (e as InputEventKey).keycode
			return OS.get_keycode_string(kc)
	return "?"

static func _tilt_shader() -> Shader:
	var s := Shader.new()
	# xarita yerda yotgandek: tepa tor (uzoq), past keng (yaqin); chetlari yumshoq so'nadi
	s.code = """shader_type canvas_item;
uniform float top_w = 0.62;
uniform float bend = 1.45;
void fragment() {
	vec2 uv = UV;
	float w = mix(top_w, 1.0, uv.y);
	float sx = 0.5 + (uv.x - 0.5) / w;
	float sy = pow(uv.y, bend);
	vec4 c = texture(TEXTURE, vec2(sx, sy));
	float inside = step(0.0, sx) * step(sx, 1.0);
	float fade = smoothstep(0.0, 0.07, sx) * smoothstep(1.0, 0.93, sx) * smoothstep(0.0, 0.18, uv.y) * smoothstep(1.0, 0.94, uv.y);
	COLOR = vec4(c.rgb, c.a * inside * fade);
}"""
	return s

## hud.map shu yerga ko'chiriladi (minimap o'zi chizadi, bu faqat ko'rinish).
func adopt_map(map: Control) -> void:
	map.reparent(mini_vp, false)
	map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map.material = null
	map.radius = 300.0
	map.span = 190.0
	if "road_col" in map:
		map.road_col = Color(0.55, 0.68, 1.0, 0.85)
		map.bld_col = Color(0.2, 0.34, 0.7, 0.55)
		map.route_col = C_CYAN

# ---------------------------------------------------------------- yangilash (hud.refresh dan, arzon)

func update(dt: float) -> void:
	var st = main.state
	var in_car: bool = main.mode == "car"
	var inside: bool = main.interiors != null and main.interiors.inside != ""
	var big_open: bool = hud.bigmap != null and hud.bigmap.visible
	# pul: sanab boruvchi raqam
	var money: int = int(st.money)
	if _cash_shown < 0.0:
		_cash_shown = float(money)
		_cash_target = money
	if money != _cash_target:
		var d := money - _cash_target
		cash_add.text = ("+" if d > 0 else "−") + UI.fmt(absi(d)) + " SO'M"
		cash_add.add_theme_color_override("font_color", C_HP if d > 0 else C_RED)
		_add_t = 3.0
		_cash_target = money
		cash_l.add_theme_color_override("font_color", C_HP if d > 0 else Color.WHITE)
		bump()
	if absf(_cash_shown - float(money)) > 0.5:
		_cash_shown = move_toward(_cash_shown, float(money), maxf(absf(float(money) - _cash_shown) * dt * 4.0, 50.0))
	var ct := UI.fmt(int(round(_cash_shown)))
	if cash_l.text != ct:
		cash_l.text = ct
	_add_t -= dt
	cash_add.modulate.a = clampf(_add_t, 0.0, 1.0)
	if _add_t < 1.5:
		cash_l.add_theme_color_override("font_color", Color.WHITE)
	# joy | soat
	var h := int(st.hour)
	var mi := int((float(st.hour) - h) * 60.0)
	var area: String = String(hud.area_l.text) if hud.area_l != null else ""
	var dist := _district()
	var pt := "%s  |  %02d:%02d" % [dist if dist != "" else area, h, mi]
	if pt != _last_place:
		place_l.text = pt
		_last_place = pt
	wx_icon.set_state(String(main.weather.weather), main.weather.night_factor(float(st.hour)) > 0.5)
	# qidiruv
	var w: int = int(main.police.wanted)
	stars.n = w
	stars.visible = w > 0
	stars_l.visible = w > 0
	if w > 0:
		stars_l.text = "QIDIRUV DARAJASI: %d★" % w
		stars.tick(dt)
	# radio
	var rs: int = int(main.radio.station) if main.radio != null else 0
	var show_radio: bool = in_car and rs > 0 and not inside
	if rs != _last_station:
		_last_station = rs
		_radio_t = 3.0
		if rs > 0:
			radio_name.text = String(main.radio.STATIONS[rs])
			radio_freq.text = FREQ[rs] if rs < FREQ.size() else ""
	_radio_t -= dt
	_vis(radio, show_radio, 1.0 if _radio_t > 0.0 else 0.8)
	if radio.visible:
		radio_bars.tick(dt)
	# kompas
	compass.set_heading(fposmod(-rad_to_deg(float(main.cam_yaw)), 360.0))
	var wp := _waypoint()
	compass.set_wp(wp)
	# vazifa
	var raw: String = String(hud.task_l.text) if hud.task_l != null else ""
	var plain := RegEx.create_from_string("\\[[^\\]]*\\]").sub(raw, "", true).strip_edges()
	var km := float(wp.get("km", -1.0))
	var mt := "" if plain == "" else ("[center][color=#ffb800][b]VAZIFA:[/b][/color]  %s%s[/center]" % [plain,
		("" if km < 0.0 else "  [color=#ffffffad](%.1f km)[/color]" % km)])
	if mt != _last_mission:
		mission.text = mt
		_last_mission = mt
	mission.visible = mt != "" and not big_open and not (hud.talk_box != null and hud.talk_box.visible)
	# hayotiy ko'rsatkichlar
	var health := minf(1.0 - 0.3 * float(st.sick), float(st.hp) / 100.0)
	if in_car:
		health = float(main.cur_health()) / 100.0
	var vals := [health, float(st.energy) / 100.0, float(st.hunger) / 100.0]
	for i in 3:
		var v: float = clampf(vals[i], 0.0, 1.0)
		(vit_bars[i] as _Bar).set_value(v, i == 0 and v <= 0.25)
		var tx := "%d%%" % int(round(v * 100.0))
		if (vit_lbl[i] as Label).text != tx:
			(vit_lbl[i] as Label).text = tx
	# ko'cha nomi minimap ustida
	var wn: String = String(hud.where_l.text) if hud.where_l != null else ""
	if mini_street.text != wn:
		mini_street.text = wn
	var map_on: bool = main.settings.data.get("hud_map", true) and not big_open
	mini_tex.visible = map_on
	mini_street.visible = map_on and not inside
	# mashina
	var spd_want: bool = in_car and main.settings.data.get("hud_speedo", true) and not inside and not big_open and int(main.cam_mode) != 2
	if spd_want != _in_car:
		_in_car = spd_want
		_fade(gauge, spd_want)
		_fade(keys, spd_want)
		bump()
	if gauge.visible and in_car:
		var car = main.car
		var eng = main.radio.get("eng") if main.radio != null else null
		var gear := "D"
		if float(car.v) < -0.5:
			gear = "R"
		elif absf(float(car.v)) < 0.4 and not Input.is_action_pressed("gas"):
			gear = "N"
		gauge.set_vals(absf(float(car.v)) * 3.6, float(eng.rpm) if eng != null else 850.0, gear,
			float(main.cur_fuel()) / maxf(1.0, float(car.spec["tank"])), float(hud._limit))
	# ogohlantirish: tezlik kamerasi, benzin
	_alert_update(in_car)
	# xotirjam / band shaffofligi
	var busy: bool = in_car or w > 0 or alert.visible or Time.get_ticks_msec() / 1000.0 < _busy_until
	var target := 1.0 if busy else CALM_ALPHA
	if not is_equal_approx(_alpha_target, target):
		_alpha_target = target
		if _alpha_tw:
			_alpha_tw.kill()
		_alpha_tw = create_tween()
		_alpha_tw.tween_property(self, "modulate:a", target, 0.4)

func _district() -> String:
	var a: String = String(hud.area_l.text) if hud.area_l != null else ""
	if main.has_method("district_at"):
		var p: Vector3 = main.player_pos()
		var d = main.district_at(Vector2(p.x, p.z))
		if d is String and String(d) != "":
			return String(d) + " tumani"
	return a

func _waypoint() -> Dictionary:
	var tp = main.get("target")
	var r: PackedVector2Array = main.route
	if tp == null and r.size() < 2:
		return {}
	var p: Vector3 = main.player_pos()
	var p2 := Vector2(p.x, p.z)
	var tv: Vector2 = tp if tp != null else r[r.size() - 1]
	var to: Vector2 = tv - p2
	var L := 0.0
	if r.size() >= 2:
		for i in range(r.size() - 1):
			L += r[i].distance_to(r[i + 1])
	else:
		L = to.length()
	return {"brg": fposmod(-rad_to_deg(atan2(to.x, to.y)), 360.0), "km": L / 1000.0}

func _alert_update(in_car: bool) -> void:
	var key := ""
	var rd = main.get("radars")
	if in_car and rd != null and int(rd.warn_cam) >= 0:
		var lim := int(hud._limit) if int(hud._limit) > 0 else 60
		var kmh := int(absf(float(main.car.v)) * 3.6)
		key = "cam%d" % int(float(rd.warn_dist) / 50.0)
		if key != _alert_key:
			alert_t.text = "TEZLIK KAMERASI · %d M" % int(round(float(rd.warn_dist) / 10.0) * 10.0)
			alert_sign.limit = lim
			alert_sign.queue_redraw()
		alert_s.text = "Cheklov %d km/h · Sizda %d km/h" % [lim, kmh]
		alert_s.add_theme_color_override("font_color", Color(1.0, 0.6, 0.55) if kmh > lim else C_SUB)
	elif in_car and float(main.cur_fuel()) < float(main.car.spec["tank"]) * 0.12:
		key = "fuel"
		if key != _alert_key:
			alert_t.text = "BENZIN KAM"
			alert_s.text = "Eng yaqin zapravkaga boring (M xarita)"
			alert_sign.limit = 0
			alert_sign.queue_redraw()
	if key != _alert_key:
		var was := _alert_key != ""
		_alert_key = key
		if key != "" and not was:
			_fade(alert, true)
		elif key == "" and was:
			_fade(alert, false)

# ---------------------------------------------------------------- xabarlar

## Qisqa xabar ustunda: kirib keladi, o'zi yo'qoladi, bir-birining ustiga chiqmaydi.
func toast(title: String, body: String, accent := C_CYAN, secs := 4.0) -> void:
	while toasts.get_child_count() >= 3:
		var old := toasts.get_child(0)
		toasts.remove_child(old)
		old.queue_free()
	var p := PanelContainer.new()
	var sb := glass(true, 16)
	sb.content_margin_left = 16
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	p.add_child(hb)
	var stripe := ColorRect.new()
	stripe.color = accent
	stripe.custom_minimum_size = Vector2(3, 0)
	hb.add_child(stripe)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	hb.add_child(v)
	if title != "":
		var t := lbl(title.to_upper(), 14, accent, UI.body_font(800))
		v.add_child(t)
	var b := lbl(body, 16, Color(1, 1, 1, 0.92), UI.body_font(600))
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size.x = 330
	v.add_child(b)
	toasts.add_child(p)
	p.modulate.a = 0.0
	p.position.x = 40.0
	var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(p, "modulate:a", 1.0, T_IN)
	tw.tween_interval(secs)
	tw.tween_property(p, "modulate:a", 0.0, T_OUT)
	tw.tween_callback(p.queue_free)
	bump()

func bump(secs := 2.0) -> void:
	_busy_until = Time.get_ticks_msec() / 1000.0 + secs

func _vis(c: CanvasItem, show: bool, a := 1.0) -> void:
	if show and not c.visible:
		c.visible = true
		c.modulate.a = 0.0
	if c.visible:
		c.modulate.a = move_toward(c.modulate.a, a if show else 0.0, get_process_delta_time() / T_IN)
		if not show and c.modulate.a <= 0.01:
			c.visible = false

func _fade(c: CanvasItem, show: bool) -> void:
	if show:
		c.visible = true
	var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(c, "modulate:a", 1.0 if show else 0.0, T_IN if show else T_OUT)
	if not show:
		tw.tween_callback(c.hide)

# ---------------------------------------------------------------- vidjetlar

## Ingichka chiziq (4 px), past bo'lsa qizil.
class _Bar extends Control:
	var col: Color
	var v := 1.0
	var low := false
	func _init(c: Color) -> void:
		col = c
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func set_value(x: float, l: bool) -> void:
		if absf(x - v) < 0.002 and l == low:
			return
		v = x
		low = l
		queue_redraw()
	func _draw() -> void:
		var y := size.y * 0.5 - 2.0
		draw_rect(Rect2(0, y, size.x, 4), Color(1, 1, 1, 0.16))
		draw_rect(Rect2(0, y, size.x * v, 4), C_RED if low else col)

class _Ico extends Control:
	var kind: String
	var col: Color
	func _init(k: String, c: Color) -> void:
		kind = k
		col = c
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := size * 0.5
		match kind:
			"heart":
				draw_circle(c + Vector2(-3, -2), 3.6, col)
				draw_circle(c + Vector2(3, -2), 3.6, col)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-6.4, -1), c + Vector2(6.4, -1), c + Vector2(0, 6.5)]), col)
			"pillow":   # qalqon shaklida kuch
				draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -6), c + Vector2(6, -6), c + Vector2(6, 0), c + Vector2(0, 7), c + Vector2(-6, 0)]), col)
			_:          # chaqmoq: to'qlik / kuch-quvvat
				draw_colored_polygon(PackedVector2Array([c + Vector2(2, -8), c + Vector2(-5, 1), c + Vector2(0, 1), c + Vector2(-2, 8), c + Vector2(5, -1), c + Vector2(0, -1)]), col)

class _Bars extends Control:
	var t := 0.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func tick(dt: float) -> void:
		t += dt
		queue_redraw()
	func _draw() -> void:
		for i in 4:
			var hgt := 6.0 + 14.0 * (0.5 + 0.5 * sin(t * (5.0 + i * 1.7) + i * 1.3))
			draw_rect(Rect2(i * 7.0, size.y - hgt, 4, hgt), C_CYAN)

class _Wallet extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var r := Rect2(2, size.y * 0.5 - 9, 24, 18)
		draw_rect(r, Color.WHITE, false, 2.0)
		draw_line(Vector2(2, r.position.y + 5), Vector2(26, r.position.y + 5), Color.WHITE, 2.0)
		draw_rect(Rect2(17, r.position.y + 8, 6, 5), Color.WHITE, false, 1.6)

class _Wx extends Control:
	var w := ""
	var night := false
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func set_state(wt: String, n: bool) -> void:
		if wt == w and n == night:
			return
		w = wt
		night = n
		queue_redraw()
	func _draw() -> void:
		var c := size * 0.5
		var col := C_GOLD
		if w in ["rain", "snow", "storm", "cloud", "fog"]:
			draw_circle(c + Vector2(-3, 1), 5.0, Color(1, 1, 1, 0.9))
			draw_circle(c + Vector2(3, -1), 6.0, Color(1, 1, 1, 0.9))
			draw_rect(Rect2(c + Vector2(-8, 1), Vector2(16, 5)), Color(1, 1, 1, 0.9))
			if w in ["rain", "storm"]:
				for i in 3:
					draw_line(c + Vector2(-5 + i * 5, 8), c + Vector2(-7 + i * 5, 12), C_CYAN, 1.6)
			return
		if night:
			draw_arc(c, 7.0, -2.2, 2.2, 18, col, 2.0, true)
			return
		# quyosh botishi: yarim quyosh va chiziqlar (prototipdagi kabi)
		draw_arc(c + Vector2(0, 3), 5.5, PI, TAU, 16, col, 2.0, true)
		draw_line(c + Vector2(-10, 4), c + Vector2(10, 4), col, 2.0)
		for i in 3:
			var a := PI + PI * (float(i) + 0.5) / 3.0
			draw_line(c + Vector2(0, 3) + Vector2(cos(a), sin(a)) * 8.0, c + Vector2(0, 3) + Vector2(cos(a), sin(a)) * 11.0, col, 1.6)

## Qidiruv yulduzlari: ko'k-qizil, ko'proq yulduz = tezroq.
class _Stars extends Control:
	var n := 0
	var t := 0.0
	var _ph := false
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func tick(dt: float) -> void:
		t += dt / maxf(0.3, 1.3 - 0.16 * float(n))
		var p := fmod(t, 1.0) < 0.5
		if p != _ph:
			_ph = p
			queue_redraw()
	static func star(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 10:
			var a := -PI * 0.5 + PI * float(i) / 5.0
			pts.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * 0.45))
		ci.draw_colored_polygon(pts, col)
	func _draw() -> void:
		for i in 5:
			var c := Vector2(size.x - 15.0 - (4 - i) * 32.0, size.y * 0.5)
			star(self, c + Vector2(0, 2), 14.0, Color(0, 0, 0, 0.4))
			star(self, c, 14.0, (C_POLICE if _ph else C_RED) if i < n else Color(1, 1, 1, 0.22))

## Tezlik cheklovi belgisi (qizil halqa) yoki benzin uchun undov.
class _LimitSign extends Control:
	var limit := 60
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := size * 0.5
		if limit <= 0:
			draw_circle(c, 18.0, C_STAM)
			draw_rect(Rect2(c + Vector2(-2, -10), Vector2(4, 12)), Color.BLACK)
			draw_circle(c + Vector2(0, 8), 2.3, Color.BLACK)
			return
		draw_circle(c, 19.0, Color.WHITE)
		draw_arc(c, 16.5, 0, TAU, 36, C_RED, 4.5, true)
		var f := UI.body_font(800)
		draw_string(f, c + Vector2(-18, 6), str(limit), HORIZONTAL_ALIGNMENT_CENTER, 36, 15, Color.BLACK)

## Ufq kompasi: harflar 90° da, chiziqlar 15° da, sariq vazifa belgisi masofasi bilan.
class _Compass extends Control:
	var _h := -999.0
	var _wp := {}
	const PPD := 3.4
	const NAMES := {0: "SH", 45: "SHQ", 90: "SHQ", 135: "JSH", 180: "J", 225: "JG'", 270: "G'", 315: "SHG'"}
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
	func set_heading(h: float) -> void:
		if absf(angle_difference(deg_to_rad(h), deg_to_rad(_h))) < deg_to_rad(0.25):
			return
		_h = h
		queue_redraw()
	func set_wp(w: Dictionary) -> void:
		var changed := w.is_empty() != _wp.is_empty()
		if not changed and not w.is_empty():
			changed = absf(float(w["brg"]) - float(_wp["brg"])) > 0.3 or absf(float(w["km"]) - float(_wp["km"])) > 0.05
		if changed:
			_wp = w
			queue_redraw()
	func _x(d: float) -> float:
		return size.x * 0.5 + rad_to_deg(angle_difference(deg_to_rad(_h), deg_to_rad(d))) * PPD
	func _draw() -> void:
		var w := size.x
		var y := size.y - 12.0
		var f := UI.body_font(800)
		var fade := func(x: float) -> float: return clampf(minf(x, w - x) / 90.0, 0.0, 1.0)
		var start := int(floor((_h - 95.0) / 15.0)) * 15
		for d in range(start, start + 195, 15):
			var dd := posmod(d, 360)
			var x := _x(float(dd))
			if x < 0.0 or x > w:
				continue
			var a: float = fade.call(x)
			var big := dd % 90 == 0
			var mid := dd % 45 == 0
			var tl := 12.0 if big else (9.0 if mid else 5.0)
			draw_line(Vector2(x + 1, y + 2), Vector2(x + 1, y + 2 - tl), Color(0, 0, 0, 0.45 * a), 2.0)
			draw_line(Vector2(x, y), Vector2(x, y - tl), Color(1, 1, 1, (0.95 if big else 0.6) * a), 1.6)
			if big:
				var nm: String = ["SH", "SHQ", "J", "G'"][dd / 90]
				draw_string(f, Vector2(x - 30, y - 16), nm, HORIZONTAL_ALIGNMENT_CENTER, 60, 16, Color(0, 0, 0, 0.6 * a))
				draw_string(f, Vector2(x - 30, y - 18), nm, HORIZONTAL_ALIGNMENT_CENTER, 60, 16, Color(C_GOLD if dd == 0 else Color.WHITE, a))
		draw_line(Vector2(w * 0.5, y + 2), Vector2(w * 0.5, y + 8), Color(C_CYAN, 0.9), 2.0)
		if not _wp.is_empty():
			var x := _x(float(_wp["brg"]))
			x = clampf(x, 14.0, w - 14.0)
			draw_colored_polygon(PackedVector2Array([Vector2(x - 7, y - 34), Vector2(x + 7, y - 34), Vector2(x, y - 24)]), C_GOLD)
			draw_string(f, Vector2(x - 40, y - 8), "%.1f km" % float(_wp["km"]), HORIZONTAL_ALIGNMENT_CENTER, 80, 12, C_GOLD)

## Dumaloq spidometr: tashqi halqada aylanish (x1000), ichida katta tezlik, pastda P R N D va benzin chizig'i.
## Orqa (halqa, chiziqlar, raqamlar) faqat bir marta: _back ichida; har kadr faqat qiymat o'zgarsa.
class _Gauge extends Control:
	var f_big: Font
	var f_small: Font
	var kmh := 0.0
	var rpm := 850.0
	var gear := "D"
	var fuel := 1.0
	var limit := 0.0
	var _key := ""
	const A0 := 135.0
	const A1 := 405.0
	const RMAX := 8000.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func set_vals(k: float, r: float, g: String, fu: float, lim: float) -> void:
		kmh = k
		rpm = r
		gear = g
		fuel = fu
		limit = lim
		var key := "%d|%d|%s|%d|%d" % [int(k), int(r / 60.0), g, int(fu * 40.0), int(lim)]
		if key != _key:
			_key = key
			queue_redraw()
	func _draw() -> void:
		var c := Vector2(size.x * 0.5, 145.0)
		var r := 118.0
		draw_circle(c, r + 14.0, Color(0.047, 0.063, 0.094, 0.42))
		var a0 := deg_to_rad(A0)
		var a1 := deg_to_rad(A1)
		draw_arc(c, r, a0, a1, 72, Color(1, 1, 1, 0.12), 5.0, true)
		# aylanish yoyi: qizil (prototipdagi kabi), qizil zonada yorqinroq
		var fr := clampf(rpm / RMAX, 0.0, 1.0)
		var ae := lerpf(a0, a1, fr)
		draw_arc(c, r, a0, ae, 64, Color(C_RED, 0.95), 5.0, true)
		draw_circle(c + Vector2(cos(ae), sin(ae)) * r, 5.5, Color(1.0, 0.62, 0.2))
		for i in 9:
			var a := lerpf(a0, a1, float(i) / 8.0)
			var dv := Vector2(cos(a), sin(a))
			draw_line(c + dv * (r - 10.0), c + dv * (r - 22.0), Color(1, 1, 1, 0.9), 2.0, true)
			draw_string(f_small, c + dv * (r - 38.0) + Vector2(-12, 6), str(i), HORIZONTAL_ALIGNMENT_CENTER, 24, 13, Color(1, 1, 1, 0.85))
			if i < 8:
				for j in 3:
					var b := lerpf(a0, a1, (float(i) + float(j + 1) * 0.25) / 8.0)
					var bv := Vector2(cos(b), sin(b))
					draw_line(c + bv * (r - 10.0), c + bv * (r - 15.0), Color(1, 1, 1, 0.4), 1.0, true)
		var over := limit > 0.0 and kmh > limit + 5.0
		draw_string(f_big, c + Vector2(-110, 30), str(int(kmh)), HORIZONTAL_ALIGNMENT_CENTER, 220, 78, Color(C_RED, 1.0) if over else Color.WHITE)
		draw_string(f_small, c + Vector2(-60, 58), "KM/H", HORIZONTAL_ALIGNMENT_CENTER, 120, 15, Color.WHITE)
		draw_string(f_small, c + Vector2(-60, 74), "×1000 RPM", HORIZONTAL_ALIGNMENT_CENTER, 120, 10, C_SUB)
		var gs := ["P", "R", "N", "D"]
		for i in 4:
			var on: bool = gs[i] == gear or (gs[i] == "D" and gear not in ["P", "R", "N"])
			draw_string(f_small, c + Vector2(-58 + i * 30, 108), gs[i], HORIZONTAL_ALIGNMENT_CENTER, 24, 18, C_GOLD if on else Color(1, 1, 1, 0.42))
		# benzin: E ... F chiziq
		var y := size.y - 8.0
		draw_string(f_small, Vector2(16, y + 4), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, C_SUB)
		draw_string(f_small, Vector2(size.x - 24, y + 4), "F", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, C_SUB)
		draw_rect(Rect2(32, y - 2, size.x - 64, 3), Color(1, 1, 1, 0.18))
		draw_rect(Rect2(32, y - 2, (size.x - 64) * clampf(fuel, 0.0, 1.0), 3), C_RED if fuel < 0.12 else C_STAM)
