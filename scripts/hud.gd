extends Control
const SpikeLog = preload("res://scripts/spike_log.gd")
## O'yin ekrani: katta ochiq dunyo o'yinlaridagi "klassik" joylashuv (Firdavs tanlovi, 2026-12-13).
## Chap past: to'rtburchak radar (qorong'i, faqat yo'l va belgilar rangli), ostida sog'liq / kuch / ovqat
## chiziqlari. Radar ustida telefon xabarlari tasmasi. Chap tepa: yordam qutisi (tugmalar, maslahatlar).
## O'ng tepa: katta pul, o'zgarganda "+50 000", qidiruv yulduzlari, soat va ob-havo.
## Past markaz: vazifa subtitr kabi (joy nomi rangli), ustida tugma. O'ng past: tezlik, mashina, ko'cha va tuman.
## Shriftlar: Oswald (raqamlar), Barlow (matn), Barlow Condensed kursiv (ko'cha nomi). Hammasi OFL.

const UI = preload("res://scripts/ui_kit.gd")
const MiniMap = preload("res://scripts/minimap.gd")
const Lang = preload("res://scripts/lang.gd")

const WHITE := Color(0.96, 0.96, 0.96)
const GREEN := Color(0.31, 0.68, 0.31)
const MONEY_G := Color(0.45, 0.82, 0.43)
const RED := Color(0.86, 0.27, 0.22)
const BLUE := Color(0.35, 0.69, 0.94)
const YELLOW := Color(0.94, 0.78, 0.31)
const BOX := Color(0, 0, 0, 0.72)

static var _fonts := {}
static func font(k: String) -> Font:
	if not _fonts.has(k):
		var path: String = {"num": "res://assets/fonts/Oswald-600.ttf", "body": "res://assets/fonts/Barlow-500.ttf",
			"bold": "res://assets/fonts/Barlow-700.ttf", "semi": "res://assets/fonts/Barlow-600.ttf",
			"cond": "res://assets/fonts/BarlowCondensed-700.ttf", "street": "res://assets/fonts/BarlowCondensed-700i.ttf"}[k]
		var f: FontFile = load(path)
		var fb: Font = load("res://assets/fonts/Manrope.ttf")   # kirill va boshqa yo'q harflar uchun
		if f and fb and f.fallbacks.is_empty():
			f.fallbacks = [fb]
		_fonts[k] = f
	return _fonts[k]

## Qora chegarali oq matn (har qanday fon ustida o'qiladi).
static func lbl(text: String, size: int, k := "body", color := WHITE, outline := 4) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(k))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92))
		l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func rich(size: int, k := "semi", outline := 4) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.add_theme_font_override("normal_font", font(k))
	r.add_theme_font_override("bold_font", font("bold"))
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_color_override("default_color", WHITE)
	if outline > 0:
		r.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92))
		r.add_theme_constant_override("outline_size", outline)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static func box(pad := Vector4(16, 12, 16, 12), col := BOX) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.content_margin_left = pad.x
	s.content_margin_top = pad.y
	s.content_margin_right = pad.z
	s.content_margin_bottom = pad.w
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

## Radar ostidagi uchta chiziq: sog'liq (yashil, keng), kuch (ko'k), ovqat (sariq). Kam bo'lsa qizil miltillaydi.
class Bars extends Control:
	var vals := [1.0, 1.0, 1.0]
	var colorblind := false
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var cols := [GREEN, BLUE, YELLOW] if not colorblind else [Color.WHITE, Color(0.2, 0.5, 1), Color(1, 0.85, 0.1)]
		var ws := [0.5, 0.25, 0.25]
		var x := 0.0
		var g := 4.0
		var blink := fmod(Time.get_ticks_msec() / 260.0, 2.0) < 1.0
		for i in 3:
			var w: float = (size.x - g * 2.0) * ws[i]
			var r := Rect2(Vector2(x, 0), Vector2(w, size.y))
			draw_rect(r.grow(1.0), Color(0, 0, 0, 0.85))
			var c: Color = cols[i]
			draw_rect(r, Color(c.r * 0.28, c.g * 0.28, c.b * 0.28, 0.9))
			var v: float = clampf(vals[i], 0.0, 1.0)
			var fc := c if v > 0.25 or not blink else RED
			draw_rect(Rect2(r.position, Vector2(w * v, size.y)), fc)
			x += w + g

## Qidiruv yulduzlari: to'la oq yoki bo'sh (chiziqli). Qidiruv boshlanganda miltillaydi.
class Stars extends Control:
	var n := 0
	var flash := 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		if n <= 0:
			return
		for i in 5:
			var c := Vector2(size.x - 16.0 - (4 - i) * 32.0, size.y * 0.5)
			var pts := PackedVector2Array()
			for k in 10:
				var a := -PI * 0.5 + k * PI / 5.0
				var r := 14.0 if k % 2 == 0 else 6.0
				pts.append(c + Vector2(cos(a), sin(a)) * r)
			var on := i < n
			var e := pts.duplicate()
			e.append(pts[0])
			draw_polyline(e, Color(0, 0, 0, 0.9), 4.0, true)
			if on:
				var col := Color.WHITE if fmod(flash, 0.5) < 0.25 or flash <= 0.0 else Color(0.35, 0.6, 1.0)
				draw_colored_polygon(pts, col)
			else:
				draw_colored_polygon(pts, Color(0, 0, 0, 0.45))
				draw_polyline(e, Color(1, 1, 1, 0.85), 1.4, true)

var main
var money_l: Label
var money_add: Label
var _add_t := 0.0
var task_l: RichTextLabel     # past markazdagi vazifa (subtitr)
var nav_l: Label
var where_l: Label            # o'ng pastda ko'cha nomi
var area_l: Label             # tuman
var hint_l: Label             # yordam qutisida
var help_box: PanelContainer
var help_l: Label
var talk_box: Control
var talk_who: Label
var talk_l: RichTextLabel
var _talk_t := 0.0
var car_l: Label
var spd_l: Label
var sig_icon: SigIcon
var spd_u: Label
var stars: Stars
var clock_l: Label
var toast_l: Label            # oxirgi xabar matni (boshqa skriptlar uchun)
var feed: VBoxContainer
var prompt_box: HBoxContainer
var prompt_key: Label
var prompt_l: Label
var prison_l: Label
var fps_l: Label
var _fast_t := 0.0
var map: Control
var bigmap: Control
var rings: Bars
var map_box: Control
var task_panel: Control
var toast_t := 0.0
var _hint_t := 0.0
var _idle_t := 0.0
var _fade := 1.0
var _last_money := -1
var _street_t := 0.0
var _poi_names: Array = []

func setup(m, city) -> void:
	main = m
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_radar(m, city)
	_build_right()
	_build_center()
	bigmap = MiniMap.new()
	bigmap.city = city
	bigmap.main = m
	bigmap.big = true
	bigmap.clip_contents = true
	UI.anchor(bigmap, 0, 0, 1, 1, 60, 40, -60, -40)
	bigmap.visible = false
	add_child(bigmap)

## Radar: qorong'i kulrang, rangli narsalar (yo'l, belgilar, suv) o'z rangida qoladi.
const RADAR_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float mx = max(c.r, max(c.g, c.b));
	float mn = min(c.r, min(c.g, c.b));
	float sat = (mx - mn) / max(mx, 0.001);
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	vec3 grey = vec3(0.13 + l * 0.42) * vec3(0.94, 0.98, 1.04);
	float keep = smoothstep(0.42, 0.62, sat) * step(0.25, mx);
	COLOR = vec4(mix(grey, c, keep), 1.0);
}
"""

func _build_radar(m, city) -> void:
	map_box = Control.new()
	map_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.anchor(map_box, 0, 1, 0, 1, 36, -246, 336, -50)
	add_child(map_box)
	var frame := ColorRect.new()
	frame.color = Color(0, 0, 0, 0.75)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = -2
	frame.offset_top = -2
	frame.offset_right = 2
	frame.offset_bottom = 2
	map_box.add_child(frame)
	var clip := Control.new()
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_box.add_child(clip)
	map = MiniMap.new()
	map.city = city
	map.main = m
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# radar kengroq: kvadrat xarita markazi o'yinchida qoladi, ust-pasti kesiladi
	UI.anchor(map, 0, 0.5, 1, 0.5, 0, -150, 0, 150)
	clip.add_child(map)
	var grade := ColorRect.new()
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = RADAR_SHADER
	sm.shader = sh
	grade.material = sm
	grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip.add_child(grade)
	# o'yinchi strelkasi va shimol belgisi (xarita ustida, rang filtridan keyin)
	var top := Control.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	top.draw.connect(func():
		var c := top.size * 0.5
		top.draw_circle(Vector2(c.x, 13), 10.0, Color(0, 0, 0, 0.7))
		var f := font("bold")
		var w := f.get_string_size("Sh", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		top.draw_string(f, Vector2(c.x - w * 0.5, 17.5), "Sh", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE))
	map_box.add_child(top)
	rings = Bars.new()
	UI.anchor(rings, 0, 1, 0, 1, 36, -40, 336, -32)
	add_child(rings)
	# telefon xabarlari: radar ustida, pastdan yuqoriga
	feed = VBoxContainer.new()
	feed.alignment = BoxContainer.ALIGNMENT_END
	feed.add_theme_constant_override("separation", 6)
	feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.anchor(feed, 0, 1, 0, 1, 36, -560, 356, -262)
	add_child(feed)
	toast_l = Label.new()
	toast_l.visible = false
	add_child(toast_l)
	# chap tepa: yordam qutisi
	help_box = box(Vector4(16, 11, 16, 12))
	help_box.position = Vector2(36, 36)
	help_box.custom_minimum_size.x = 0
	add_child(help_box)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 4)
	help_box.add_child(hv)
	hint_l = lbl("", 16, "body", WHITE, 0)
	hint_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_l.custom_minimum_size.x = 340
	hv.add_child(hint_l)
	help_l = lbl("", 15, "body", Color(0.85, 0.85, 0.85), 0)
	help_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help_l.custom_minimum_size.x = 340
	hv.add_child(help_l)
	task_panel = help_box

## O'ng tepa: pul, qo'shilgan pul, yulduzlar, soat. O'ng past: tezlik, mashina, ko'cha, tuman.
func _build_right() -> void:
	money_l = lbl("", 46, "num", WHITE, 8)
	money_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UI.anchor(money_l, 1, 0, 1, 0, -700, 22, -42, 86)
	add_child(money_l)
	money_add = lbl("", 30, "num", MONEY_G, 7)
	money_add.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UI.anchor(money_add, 1, 0, 1, 0, -700, 80, -42, 122)
	money_add.modulate.a = 0.0
	add_child(money_add)
	stars = Stars.new()
	UI.anchor(stars, 1, 0, 1, 0, -230, 128, -38, 162)
	add_child(stars)
	clock_l = lbl("", 19, "cond", Color(0.92, 0.92, 0.92), 4)
	clock_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UI.anchor(clock_l, 1, 0, 1, 0, -500, 168, -44, 194)
	add_child(clock_l)
	var rb := VBoxContainer.new()
	rb.alignment = BoxContainer.ALIGNMENT_END
	rb.add_theme_constant_override("separation", -4)
	rb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.anchor(rb, 1, 1, 1, 1, -620, -320, -42, -36)
	add_child(rb)
	spd_l = lbl("", 46, "num", WHITE, 6)
	spd_u = lbl("KM/SOAT", 15, "cond", Color(0.82, 0.82, 0.82), 4)
	car_l = lbl("", 19, "cond", YELLOW, 4)
	where_l = lbl("", 28, "street", WHITE, 6)
	area_l = lbl("", 20, "street", Color(0.85, 0.85, 0.85), 5)
	for l in [spd_l, spd_u, car_l, where_l, area_l]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		rb.add_child(l)
	var sp := Control.new()       # tezlik va mashina nomi orasida bo'shliq
	sp.custom_minimum_size.y = 10
	rb.add_child(sp)
	rb.move_child(sp, 2)
	sig_icon = SigIcon.new()
	UI.anchor(sig_icon, 1, 1, 1, 1, -330, -330, -262, -150)
	sig_icon.visible = false
	add_child(sig_icon)

## Past markaz: atrofdagi gaplar (subtitr), vazifa, tugma. Markaz: qamoq.
func _build_center() -> void:
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_END
	vb.add_theme_constant_override("separation", 8)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.anchor(vb, 0.5, 1, 0.5, 1, -520, -330, 520, -96)
	add_child(vb)
	prompt_box = HBoxContainer.new()
	prompt_box.alignment = BoxContainer.ALIGNMENT_CENTER
	prompt_box.add_theme_constant_override("separation", 10)
	prompt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(prompt_box)
	var kp := box(Vector4(8, 1, 8, 2), Color(0.94, 0.94, 0.94))
	kp.custom_minimum_size = Vector2(32, 32)
	prompt_box.add_child(kp)
	prompt_key = lbl("E", 18, "bold", Color(0.07, 0.07, 0.07), 0)
	prompt_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	kp.add_child(prompt_key)
	prompt_l = lbl("", 20, "semi", WHITE, 4)
	prompt_box.add_child(prompt_l)
	var gap := Control.new()
	gap.custom_minimum_size.y = 14
	vb.add_child(gap)
	talk_box = VBoxContainer.new()
	talk_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(talk_box)
	talk_who = Label.new()   # nom subtitr ichida rangli
	talk_l = rich(21, "semi", 4)
	talk_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	talk_box.add_child(talk_l)
	task_l = rich(23, "semi", 4)
	task_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(task_l)
	nav_l = lbl("", 16, "semi", Color(0.86, 0.86, 0.86), 4)
	nav_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(nav_l)
	prison_l = lbl("", 44, "num", WHITE, 8)
	prison_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.anchor(prison_l, 0, 0.5, 1, 0.5, 100, -170, -100, -100)
	add_child(prison_l)
	fps_l = lbl("", 14, "cond", Color(0.6, 1.0, 0.6), 3)
	UI.anchor(fps_l, 0.5, 0, 0.5, 0, -60, 6, 60, 26)
	fps_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(fps_l)

func toggle_bigmap() -> bool:
	bigmap.visible = not bigmap.visible
	if bigmap.visible:
		var p: Vector3 = main.player_pos()
		bigmap.pan = Vector2(p.x, p.z)
		bigmap.zoom = 1.0
		bigmap.modulate.a = 0.0
		create_tween().tween_property(bigmap, "modulate:a", 1.0, 0.2)
	return bigmap.visible

## Xabar: radar ustidagi tasmaga qo'shiladi (eng ko'pi 3 ta, 5 soniyada yo'qoladi).
## Rang turini bildiradi: yashil/firuza oddiy, sariq eslatma, qizil diqqat, ko'k ma'lumot.
func toast(t: String, color := UI.NEON) -> void:
	toast_l.text = t
	toast_t = 3.5
	_idle_t = 0.0
	var head := "XABAR"
	var ic := Color(0.18, 0.49, 0.31)
	var letter := "!"
	if color.r > 0.9 and color.g < 0.6:
		head = "DIQQAT"
		ic = Color(0.72, 0.2, 0.16)
	elif color.r > 0.9 and color.g < 0.85:
		head = "ESLATMA"
		ic = Color(0.78, 0.56, 0.12)
	elif color.b > 0.9 and color.g < 0.9:
		head = "MA'LUMOT"
		ic = Color(0.17, 0.4, 0.78)
		letter = "i"
	if "so'm" in t and ("+" in t or "sovg'a" in t.to_lower()):
		head = "BANK"
		ic = Color(0.18, 0.49, 0.31)
		letter = "$"
	elif t.begins_with("\""):
		head = "KIMDIR"
		letter = "…"
	# bir xil xabar ketma-ket kelsa, qayta qo'shmaymiz
	for c in feed.get_children():
		if c.get_meta("text", "") == t:
			c.set_meta("t", 5.0)
			return
	var item := box(Vector4(9, 9, 14, 9), Color(0, 0, 0, 0.78))
	item.set_meta("text", t)
	item.set_meta("t", 5.0)
	item.custom_minimum_size.x = 320
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	item.add_child(hb)
	var av := box(Vector4(0, 0, 0, 0), ic)
	av.custom_minimum_size = Vector2(44, 44)
	av.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hb.add_child(av)
	var al := lbl(letter, 22, "num", Color.WHITE, 0)
	al.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	al.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	av.add_child(al)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(tv)
	tv.add_child(lbl(head, 12, "cond", Color(0.68, 0.68, 0.68), 0))
	var tl := lbl(t, 15, "semi", WHITE, 0)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.custom_minimum_size.x = 240
	tv.add_child(tl)
	item.modulate.a = 0.0
	feed.add_child(item)
	create_tween().tween_property(item, "modulate:a", 1.0, 0.2)
	while feed.get_child_count() > 3:
		var old := feed.get_child(0)
		feed.remove_child(old)
		old.queue_free()

func set_hint(t: String) -> void:
	hint_l.text = t
	_hint_t = 0.5

## Yaqindagi odamning gapi: past markazda subtitr, kim gapirgani sariq. Bir vaqtda bitta.
func overhear(who: String, text: String, dur := 3.6) -> bool:
	if _talk_t > dur - 1.4:   # oldingi gap endi boshlangan bo'lsa, ustiga yozmaymiz
		return false
	talk_who.text = who
	talk_l.text = "[color=#f0c850]%s:[/color] %s" % [who, _esc(text)]
	_talk_t = dur
	return true

static func _esc(s: String) -> String:
	return s.replace("[", "(").replace("]", ")")

## "E: Uy va garaj" -> kalit E, yozuv "Uy va garaj".
func set_prompt(t: String) -> void:
	var k := ""
	var s := t
	var i := t.find(": ")
	if i > 0 and i <= 6:
		k = t.substr(0, i)
		s = t.substr(i + 2)
	prompt_key.text = k
	prompt_key.get_parent().visible = k != ""
	prompt_l.text = s
	prompt_box.visible = t != ""

func _key(a: String) -> String:
	return main.settings.key_name(a)

## Vazifa matni: "Vazifa:" olib tashlanadi, qavsdagi izoh yordam qutisiga ketadi, joy nomi ko'k bo'ladi.
func _task_bb(t: String) -> Array:
	var s := t
	for pre in ["Vazifa: ", "Задание: "]:
		if s.begins_with(pre):
			s = s.substr(pre.length())
	var note := ""
	var i := s.find(" (")
	if i > 0 and s.ends_with(")"):
		note = s.substr(i + 2, s.length() - i - 3)
		s = s.substr(0, i)
	s = _esc(s)
	if _poi_names.is_empty():
		for pz in main.poi_list():
			var n: String = Lang.t(pz["name"])
			if n.length() >= 4:
				_poi_names.append(n)
		_poi_names.sort_custom(func(a, b): return a.length() > b.length())
	var low := s.to_lower()
	for n in _poi_names:
		# "Davlat xizmatlari markazi" -> "Davlat xizmatlari markazidan" ham topiladi
		var stem: String = n.to_lower().trim_suffix("i") if n.length() > 6 else n.to_lower()
		var j := low.find(stem)
		if j >= 0:
			var e := j + stem.length()
			while e < s.length() and s[e] != " " and s[e] != "," and s[e] != ".":
				e += 1
			s = s.substr(0, j) + "[color=#5ab0f0]" + s.substr(j, e - j) + "[/color]" + s.substr(e)
			break
	return [s, note]

func refresh() -> void:
	var st = main.state
	var hs: Dictionary = main.settings.data
	if st.money != _last_money:
		if _last_money >= 0:
			var d: int = st.money - _last_money
			money_add.text = ("+" if d > 0 else "-") + UI.fmt(absi(d))
			money_add.add_theme_color_override("font_color", MONEY_G if d > 0 else RED)
			_add_t = 3.0
		_last_money = st.money
	money_l.text = UI.fmt(st.money) + " " + Lang.t("so'm")
	var jt: String = main.jobs.task_text()
	var tb := _task_bb(jt if jt != "" else main.free_task_text())
	task_l.text = tb[0]
	nav_l.text = main.nav_text()
	var w: int = main.police.wanted
	if w > stars.n:
		stars.flash = 2.0
	stars.n = w
	stars.queue_redraw()
	var h := int(st.hour)
	var mi := int((st.hour - h) * 60.0)
	clock_l.text = "%02d:%02d  ·  %d-KUN  ·  %s" % [h, mi, st.day, Lang.t(main.weather.weather).to_upper()]
	var in_car: bool = main.mode == "car"
	var show_spd: bool = in_car and hs.get("hud_speedo", true)
	spd_l.visible = show_spd
	spd_u.visible = show_spd
	_update_sig(in_car and hs.get("hud_signal", true))
	if in_car:
		spd_l.text = str(int(round(absf(main.car.v) * 3.6)))
		var hp := int(main.cur_health())
		var fuel: float = main.cur_fuel() / float(main.car.spec["tank"])
		car_l.text = "%s%s%s%s" % [main.car.spec["name"], "  ·  SHINA!" if st.flat else "",
			("  ·  shikast %d%%" % hp) if hp < 60 else "", "  ·  BENZIN KAM" if fuel < 0.15 else ""]
		car_l.add_theme_color_override("font_color", YELLOW if hp >= 60 and fuel >= 0.15 and not st.flat else Color(1, 0.5, 0.4))
		rings.vals[0] = main.cur_health() / 100.0
	else:
		car_l.text = "Kasal" if int(st.sick) > 0 else ""
		rings.vals[0] = 1.0 - 0.3 * float(st.sick)
	rings.vals[1] = float(st.energy) / 100.0
	rings.vals[2] = float(st.hunger) / 100.0
	rings.colorblind = hs.get("colorblind", false)
	rings.queue_redraw()
	map_box.visible = hs.get("hud_map", true)
	rings.visible = map_box.visible
	prison_l.text = "%s\n%d s" % [Lang.t("Qamoqxonada").to_upper(), int(main.in_prison)] if main.in_prison > 0.0 else ""
	fps_l.text = ("%d FPS" % Engine.get_frames_per_second()) if hs.get("show_fps", false) else ""
	var tut: bool = hs.get("hud_help", true) and int(main.state.tut) < 5
	help_l.text = "%s telefon   %s xarita   %s mashina   %s harakat   %s kamera   %s radio   %s menyu" % [
		_key("phone"), _key("map"), _key("enter_car"), _key("interact"), _key("camera"), _key("radio"), _key("menu")] if tut else ""
	if tb[1] != "" and hint_l.text == "":
		help_l.text = String(tb[1]).substr(0, 1).to_upper() + String(tb[1]).substr(1) + ("\n" + help_l.text if help_l.text != "" else "")
	help_box.visible = hint_l.text != "" or help_l.text != ""
	help_l.visible = help_l.text != ""
	hint_l.visible = hint_l.text != ""

## Ko'cha va tuman nomi (yarim soniyada bir marta: yo'l grafidan eng yaqin ko'cha).
func _street() -> void:
	var p: Vector3 = main.player_pos()
	var p2 := Vector2(p.x, p.z)
	var s := ""
	if main.real_map and main.city.get("graph") != null:
		var r: Dictionary = main.city.graph.nearest_road(p2, 40.0, 0)
		if not r.is_empty():
			s = String(main.city.graph.e_name[int(r["edge"])])
	if s == "":
		s = main.where_text()
	where_l.text = s
	var a := ""
	if main.story != null:
		a = main.story.district(p2)
	area_l.text = a if a != s else ""

func _process(delta: float) -> void:
	SpikeLog.begin("hud:p")
	_sl_process(delta)
	SpikeLog.end()

func _sl_process(delta: float) -> void:
	if toast_t > 0.0:
		toast_t -= delta
	for c in feed.get_children():
		var t: float = float(c.get_meta("t", 0.0)) - delta
		c.set_meta("t", t)
		if t < 0.4:
			c.modulate.a = clampf(t / 0.4, 0.0, 1.0)
		if t <= 0.0:
			feed.remove_child(c)
			c.queue_free()
	if _talk_t > 0.0:
		_talk_t -= delta
	var dlg := false
	if main and main.menus:
		dlg = main.menus.any_open() or not main.running or (main.story != null and main.story.dialog_open)
	var ta := 0.0 if dlg else clampf(minf(_talk_t / 0.4, (3.6 - _talk_t) / 0.2), 0.0, 1.0)
	talk_box.modulate.a = ta
	talk_box.visible = ta > 0.01
	if _hint_t > 0.0:
		_hint_t -= delta
		if _hint_t <= 0.0:
			hint_l.text = ""
	prison_l.visible = not dlg
	feed.visible = not dlg
	if dlg:
		prompt_box.visible = false
	_add_t = maxf(0.0, _add_t - delta)
	money_add.modulate.a = clampf(_add_t / 0.5, 0.0, 1.0)
	if stars.flash > 0.0:
		stars.flash = maxf(0.0, stars.flash - delta)
	if main and main.running:
		refresh()
		_street_t -= delta
		if _street_t <= 0.0:
			_street_t = 0.5
			_street()
		# harakatsiz yoki tez haydaganda yordam qutisi va vazifa xiralashadi
		var moving: bool = absf(main.player_speed()) > 0.5
		_idle_t = 0.0 if not moving or main.police.wanted > 0 else _idle_t + delta
		_fast_t = _fast_t + delta if absf(main.player_speed()) > 9.0 else 0.0
		var want := 0.45 if (_idle_t > 12.0 or _fast_t > 4.0) and main.settings.data.get("hud_fade", true) else 1.0
		_fade = move_toward(_fade, want, delta * 2.0)
		help_box.modulate.a = _fade
		task_l.modulate.a = 0.55 + 0.45 * _fade
		nav_l.modulate.a = _fade


## Spidometr yonidagi svetofor belgisi: o'yinchi polosasidagi chorrahaning chirog'i (100 m ichida).
func _update_sig(on: bool) -> void:
	var d := {}
	if on and main.real_map and main.city.has_method("light_state_for"):
		var p: Vector3 = main.car.global_position
		var f: Vector3 = main.car.forward()
		d = main.city.light_state_for(Vector2(p.x, p.z), Vector2(f.x, f.z), 100.0)
	sig_icon.visible = not d.is_empty()
	if not d.is_empty():
		sig_icon.state = String(d["state"])
		sig_icon.secs = float(d["secs"])
		sig_icon.dist = float(d["dist"])
		sig_icon.blink = bool(d["blink"])
		sig_icon.queue_redraw()


class SigIcon extends Control:
	var state := "red"
	var secs := 0.0
	var dist := 0.0
	var blink := false
	const COLS := {"red": Color(1, 0.16, 0.1), "yellow": Color(1, 0.72, 0.1), "green": Color(0.2, 1, 0.5)}

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var body := Rect2(Vector2(w * 0.5 - 20, 0), Vector2(40, 112))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.03, 0.035, 0.04, 0.88)
		sb.set_corner_radius_all(10)
		sb.border_color = Color(1, 1, 1, 0.18)
		sb.set_border_width_all(1)
		draw_style_box(sb, body)
		var lit_on := not blink or fmod(Time.get_ticks_msec() / 1000.0, 1.0) < 0.5
		var i := 0
		for c in ["red", "yellow", "green"]:
			var cen := Vector2(w * 0.5, 19 + i * 37)
			var col: Color = COLS[c]
			if c == state and lit_on:
				draw_circle(cen, 17.0, Color(col, 0.25))
				draw_circle(cen, 13.0, col)
			else:
				draw_circle(cen, 13.0, col.darkened(0.8))
			i += 1
		var font := get_theme_default_font()
		var t := "%d" % int(ceil(secs))
		draw_string(font, Vector2(0, 140), t, HORIZONTAL_ALIGNMENT_CENTER, w, 24, COLS[state])
		draw_string(font, Vector2(0, 162), "%d m" % int(dist), HORIZONTAL_ALIGNMENT_CENTER, w, 15, Color(0.85, 0.85, 0.85))
