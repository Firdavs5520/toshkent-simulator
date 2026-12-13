extends Control
const SpikeLog = preload("res://scripts/spike_log.gd")
## O'yin ekrani, "Lojuvard" uslubi (2026-12-13, Firdavs: "hud uslubini to'liq almashtir").
## O'zimizning uslub: lojuvard ko'k shisha panellar, ingichka oltin chegara, har panel burchagida
## kichik girih yulduzi, ikat faqat ingichka tasma sifatida. Ranglar ma'nosi: oltin = muhim,
## ko'k = ma'lumot, qizil = xavf, yashil = pul va muvaffaqiyat.
## Chap past: sakkiz burchakli xarita (o'yinchi bilan buriladi, kompas halqasi, oltin "Sh").
## Xarita ustida: ko'cha va tuman nomi. Xarita yonida: ehtiyoj belgilari (faqat kam bo'lganda).
## Chap tepa: yordam va xabarlar (chapdan suzib kiradi, 4 soniya, ustma-ust tushmaydi).
## O'ng tepa: pul (sanab o'zgaradi), soat, kun va ob-havo belgisi, qidiruv qalqonlari, vazifa paneli.
## O'ng past (mashinada): yarim doira spidometr, teleminora shaklidagi belgilar, tezlik cheklovi,
## benzin va uzatma. Sog'liq kamaysa ekran chetlari qizaradi. Kechasi HUD xiraroq, ichkarida kichikroq.
## Shriftlar: Unbounded (sarlavha va raqamlar), Manrope (matn). Ikkalasi ham OFL.

const UI = preload("res://scripts/ui_kit.gd")
const MiniMap = preload("res://scripts/minimap.gd")
const Lang = preload("res://scripts/lang.gd")

const WHITE := Color(0.97, 0.97, 0.95)
const GOLD := Color(0.96, 0.77, 0.34)
const GOLD_D := Color(0.72, 0.55, 0.2)
const LAPIS := Color(0.07, 0.16, 0.42)
const GLASS := Color(0.025, 0.05, 0.13, 0.64)
const BLUE := Color(0.48, 0.72, 1.0)
const GREEN := Color(0.4, 0.88, 0.55)
const RED := Color(0.95, 0.3, 0.26)
const MUTED := Color(0.75, 0.8, 0.9)
const MAP_PX := 250.0

static func font(k: String) -> Font:
	return UI.hud_font(k)

## Soyali oq matn (har qanday fon ustida o'qiladi).
static func lbl(text: String, size: int, k := "body", color := WHITE, outline := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(k))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	if outline > 0:
		l.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.06, 0.9))
		l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func rich(size: int, k := "semi", outline := 0) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.add_theme_font_override("normal_font", font(k))
	r.add_theme_font_override("bold_font", UI.hud_font("bold"))
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_color_override("default_color", WHITE)
	r.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	r.add_theme_constant_override("shadow_offset_y", 2)
	if outline > 0:
		r.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.06, 0.9))
		r.add_theme_constant_override("outline_size", outline)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

## Shisha panel: lojuvard fon, ingichka oltin chegara, chap tepa burchakda girih yulduzi.
static func glass(pad := Vector4(16, 12, 16, 12), col := GLASS, girih := true) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(12)
	s.corner_detail = 6
	s.border_color = Color(GOLD, 0.42)
	s.set_border_width_all(1)
	s.content_margin_left = pad.x
	s.content_margin_top = pad.y
	s.content_margin_right = pad.z
	s.content_margin_bottom = pad.w
	s.shadow_color = Color(0, 0, 0, 0.25)
	s.shadow_size = 6
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if girih:
		p.draw.connect(func(): UI.girih_star(p, Vector2(10, 10), 5.0, GOLD))
	return p

# ------------------------------------------------------------------ chizilgan qismlar

## Sakkiz burchakli xarita niqobi: bolalari (xarita) faqat sakkizburchak ichida ko'rinadi.
class OctMask extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	func _draw() -> void:
		draw_colored_polygon(UI.octagon(size / 2.0, minf(size.x, size.y) * 0.5), Color.WHITE)

## Xarita ustidagi ramka: oltin sakkizburchak, kompas halqasi (Sh oltin), o'yinchi strelkasi va ko'rish konusi.
class OctFrame extends Control:
	var rot := 0.0
	var wanted := 0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) * 0.5
		var ring := UI.octagon(c, r)
		ring.append(ring[0])
		var edge := GOLD
		if wanted > 0:
			edge = RED if fmod(Time.get_ticks_msec() / 300.0, 2.0) < 1.0 else BLUE
		draw_polyline(ring, Color(0, 0, 0, 0.55), 6.0, true)
		draw_polyline(ring, edge, 2.0, true)
		var inner := UI.octagon(c, r - 7.0)
		inner.append(inner[0])
		draw_polyline(inner, Color(GOLD, 0.22), 1.0, true)
		# kompas: 16 ta belgi, shimol oltin "Sh"
		for i in 16:
			var a := rot - PI / 2.0 + float(i) * TAU / 16.0
			var d := Vector2(cos(a), sin(a))
			var l := 7.0 if i % 4 == 0 else 3.5
			draw_line(c + d * (r - 14.0), c + d * (r - 14.0 + l), Color(1, 1, 1, 0.55 if i % 4 == 0 else 0.3), 1.5, true)
		var nd := Vector2(cos(rot - PI / 2.0), sin(rot - PI / 2.0))
		var np := c + nd * (r - 1.0)
		draw_circle(np, 13.0, Color(0.03, 0.06, 0.15, 0.95))
		draw_arc(np, 13.0, 0, TAU, 24, GOLD, 1.5, true)
		var f := UI.hud_font("title")
		var w := f.get_string_size("Sh", HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(f, np + Vector2(-w * 0.5, 4.5), "Sh", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, GOLD)
		# o'yinchi: ko'rish konusi va oltin strelka (doim tepaga)
		var cone := PackedVector2Array([c])
		for i in 9:
			var a := -PI / 2.0 - 0.42 + 0.84 * float(i) / 8.0
			cone.append(c + Vector2(cos(a), sin(a)) * 52.0)
		draw_colored_polygon(cone, Color(GOLD, 0.16))
		var arrow := PackedVector2Array([c + Vector2(0, -11), c + Vector2(8, 8), c + Vector2(0, 4), c + Vector2(-8, 8)])
		draw_colored_polygon(arrow, GOLD)
		arrow.append(arrow[0])
		draw_polyline(arrow, Color(0.02, 0.04, 0.1), 1.6, true)

## Ehtiyoj belgisi: faqat kam bo'lganda chiqadi; atrofida to'lish halqasi, juda kam bo'lsa miltillaydi.
class Need extends Control:
	var kind := "food"
	var v := 1.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(44, 44)
	func _draw() -> void:
		var c := size / 2.0
		var col := GOLD if v > 0.15 else (RED if fmod(Time.get_ticks_msec() / 280.0, 2.0) < 1.0 else GOLD)
		draw_circle(c, 20.0, Color(0.03, 0.06, 0.15, 0.82))
		draw_arc(c, 18.0, -PI / 2.0, -PI / 2.0 + TAU, 40, Color(1, 1, 1, 0.12), 3.0, true)
		draw_arc(c, 18.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(v, 0.0, 1.0), 40, col, 3.0, true)
		match kind:
			"food":   # lagan va bug'
				draw_arc(c + Vector2(0, 1), 9.0, 0.15, PI - 0.15, 12, WHITE, 2.0, true)
				draw_line(c + Vector2(-10, 1), c + Vector2(10, 1), WHITE, 2.0, true)
				for x in [-4.0, 0.0, 4.0]:
					draw_line(c + Vector2(x, -3), c + Vector2(x + 1.5, -9), Color(1, 1, 1, 0.7), 1.4, true)
			"energy":   # chaqmoq
				var b := PackedVector2Array([c + Vector2(2, -11), c + Vector2(-6, 2), c + Vector2(0, 2), c + Vector2(-2, 11), c + Vector2(6, -2), c + Vector2(0, -2)])
				draw_colored_polygon(b, WHITE)
			"health":   # xoch
				draw_rect(Rect2(c + Vector2(-3, -9), Vector2(6, 18)), WHITE)
				draw_rect(Rect2(c + Vector2(-9, -3), Vector2(18, 6)), WHITE)

## Yarim doira spidometr: har 20 km/soatda teleminora shaklidagi uzun belgi (ingichka ustun va "shar").
class Speedo extends Control:
	var kmh := 0.0
	var limit := 70
	var fuel := 1.0
	var gear := 1
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := Vector2(size.x * 0.5, size.y - 26.0)
		var r := 118.0
		var vmax := 200.0
		var bg := PackedVector2Array()
		for i in 33:
			var a := PI + PI * float(i) / 32.0
			bg.append(c + Vector2(cos(a), sin(a)) * (r + 14.0))
		for i in 33:
			var a := TAU - PI * float(i) / 32.0
			bg.append(c + Vector2(cos(a), sin(a)) * (r - 34.0))
		draw_colored_polygon(bg, Color(0.025, 0.05, 0.13, 0.6))
		draw_arc(c, r + 14.0, PI, TAU, 48, Color(GOLD, 0.4), 1.0, true)
		for k in 21:
			var sp := float(k) * 10.0
			var a := PI + PI * sp / vmax
			var d := Vector2(cos(a), sin(a))
			var over := sp > float(limit)
			var tc := Color(RED, 0.8) if over else Color(1, 1, 1, 0.75)
			if k % 2 == 0:
				# teleminora: uzun ingichka ustun, o'rtasida kichik "shar"
				draw_line(c + d * (r - 18.0), c + d * (r + 8.0), tc, 2.0, true)
				draw_circle(c + d * (r - 2.0), 2.6, tc)
				if k % 4 == 0:
					var f := UI.hud_font("body")
					var t := str(int(sp))
					var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
					draw_string(f, c + d * (r - 30.0) + Vector2(-tw * 0.5, 4), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.6))
			else:
				draw_line(c + d * (r - 8.0), c + d * (r + 2.0), Color(tc, 0.5), 1.2, true)
		var v := clampf(kmh / vmax, 0.0, 1.0)
		var lim_a := clampf(float(limit) / vmax, 0.0, 1.0)
		if v > 0.002:
			draw_arc(c, r + 8.0, PI, PI + PI * minf(v, lim_a), 48, GOLD, 4.0, true)
		if v > lim_a:
			draw_arc(c, r + 8.0, PI + PI * lim_a, PI + PI * v, 24, RED, 4.0, true)
		# strelka uchi
		var na := PI + PI * v
		draw_circle(c + Vector2(cos(na), sin(na)) * (r + 8.0), 5.0, WHITE)
		# raqamli tezlik
		var nf := UI.hud_font("num")
		var txt := str(int(round(kmh)))
		var col := RED if kmh > float(limit) + 2.0 else WHITE
		var w := nf.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 50).x
		draw_string(nf, c + Vector2(-w * 0.5, -14), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 50, col)
		var bf := UI.hud_font("semi")
		var u := "km/soat"
		var uw := bf.get_string_size(u, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(bf, c + Vector2(-uw * 0.5, 6), u, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, MUTED)
		# tezlik cheklovi belgisi
		var lc := c + Vector2(r + 26.0, -r + 6.0)
		draw_circle(lc, 19.0, WHITE)
		draw_arc(lc, 17.0, 0, TAU, 32, Color(0.85, 0.1, 0.1), 4.0, true)
		var lt := str(limit)
		var lw := nf.get_string_size(lt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(nf, lc + Vector2(-lw * 0.5, 5.5), lt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.05, 0.05, 0.08))
		# benzin (raqamlar ostida) va uzatma (raqamlar o'ngida)
		var bw := 110.0
		var bx := c.x - bw * 0.5
		var by := c.y + 14.0
		draw_rect(Rect2(bx, by, bw, 4), Color(1, 1, 1, 0.15))
		draw_rect(Rect2(bx, by, bw * clampf(fuel, 0.0, 1.0), 4), RED if fuel < 0.15 else GOLD)
		var gc := c + Vector2(62.0, -34.0)
		draw_circle(gc, 13.0, Color(0.03, 0.06, 0.15, 0.9))
		draw_arc(gc, 13.0, 0, TAU, 24, Color(GOLD, 0.7), 1.2, true)
		var gt := str(gear) if gear > 0 else "R"
		var gw := nf.get_string_size(gt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(nf, gc + Vector2(-gw * 0.5, 5.5), gt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, GOLD)

## Qidiruv darajasi: 5 ta kichik militsiya qalqoni; qidiruv boshlanganda qizil-ko'k miltillaydi.
class Shields extends Control:
	var n := 0
	var flash := 0.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		if n <= 0:
			return
		for i in 5:
			var c := Vector2(size.x - 14.0 - float(4 - i) * 30.0, size.y * 0.5)
			var pts := PackedVector2Array([c + Vector2(-10, -11), c + Vector2(10, -11), c + Vector2(10, 1), c + Vector2(0, 12), c + Vector2(-10, 1)])
			var on := i < n
			var blink := flash > 0.0 and fmod(flash, 0.5) < 0.25
			if on:
				draw_colored_polygon(pts, (BLUE if blink else RED))
				draw_circle(c + Vector2(0, -2), 3.0, WHITE)
			else:
				draw_colored_polygon(pts, Color(0.03, 0.06, 0.15, 0.6))
			pts.append(pts[0])
			draw_polyline(pts, Color(GOLD, 0.8) if on else Color(1, 1, 1, 0.35), 1.4, true)

## Ob-havo belgisi (qo'lda chizilgan): quyosh, oy, bulut, yomg'ir, qor, tuman.
class WeatherIcon extends Control:
	var w := "Ochiq"
	var night := false
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(26, 22)
	func _draw() -> void:
		var c := size / 2.0
		if w == "Ochiq":
			if night:
				draw_circle(c, 7.0, Color(0.95, 0.92, 0.8))
				draw_circle(c + Vector2(3.5, -2.5), 6.0, Color(0.03, 0.06, 0.15))
			else:
				draw_circle(c, 5.5, GOLD)
				for i in 8:
					var a := float(i) * TAU / 8.0
					draw_line(c + Vector2(cos(a), sin(a)) * 8.0, c + Vector2(cos(a), sin(a)) * 10.5, GOLD, 1.6, true)
			return
		draw_circle(c + Vector2(-4, 1), 5.0, WHITE)
		draw_circle(c + Vector2(2, -2), 6.5, WHITE)
		draw_circle(c + Vector2(7, 2), 4.0, WHITE)
		draw_rect(Rect2(c + Vector2(-9, 1), Vector2(19, 5)), WHITE)
		if w == "Yomg'ir":
			for x in [-5.0, 0.0, 5.0]:
				draw_line(c + Vector2(x, 9), c + Vector2(x - 2, 14), BLUE, 1.6, true)
		elif w == "Qor":
			for x in [-5.0, 0.0, 5.0]:
				draw_circle(c + Vector2(x, 11), 1.5, WHITE)
		elif w == "Tuman":
			for y in [9.0, 13.0]:
				draw_line(c + Vector2(-9, y), c + Vector2(9, y), Color(1, 1, 1, 0.6), 1.6, true)

## Vazifa qadami belgisi: bo'sh kvadrat yoki yashil belgi.
class Check extends Control:
	var done := false
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(18, 18)
		size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	func _draw() -> void:
		var r := Rect2(Vector2(1, 4), Vector2(14, 14))
		if done:
			draw_rect(r, GREEN)
			draw_polyline(PackedVector2Array([Vector2(4, 11), Vector2(7, 14.5), Vector2(13, 7)]), Color(0.02, 0.1, 0.05), 2.2, true)
		else:
			draw_rect(r, Color(GOLD, 0.9), false, 1.6)

const EDGE_SHADER := """
shader_type canvas_item;
uniform float amount = 0.0;
uniform vec4 col : source_color = vec4(0.8, 0.05, 0.05, 1.0);
void fragment() {
	vec2 d = abs(UV - 0.5) * 2.0;
	float e = smoothstep(0.55, 1.15, max(d.x * 0.9, d.y) + length(d) * 0.25);
	COLOR = vec4(col.rgb, e * amount);
}
"""

# ------------------------------------------------------------------ holat

var main
var money_l: Label
var money_add: Label
var _add_t := 0.0
var _money_shown := -1.0
var task_l: RichTextLabel
var task_check: Check
var done_row: HBoxContainer
var done_l: RichTextLabel
var _done_t := 0.0
var _last_task := ""
var nav_l: Label
var where_l: Label
var area_l: Label
var hint_l: Label
var help_box: PanelContainer
var help_l: Label
var talk_box: Control
var talk_who: Label
var talk_l: RichTextLabel
var _talk_t := 0.0
var car_l: Label
var spd: Speedo
var spd_box: Control
var sig_icon: SigIcon
var stars: Shields
var clock_l: Label
var wx: WeatherIcon
var toast_l: Label
var feed: VBoxContainer
var prompt_box: HBoxContainer
var prompt_key: Label
var prompt_l: Label
var prison_l: Label
var fps_l: Label
var _fast_t := 0.0
var map: Control
var bigmap: Control
var map_box: Control
var map_frame: OctFrame
var big_back: ColorRect
var needs_box: VBoxContainer
var needs := {}
var task_panel: Control
var edge: ColorRect
var street_box: Control
var right_top: VBoxContainer
var toast_t := 0.0
var _hint_t := 0.0
var _idle_t := 0.0
var _fade := 1.0
var _last_money := -1
var _street_t := 0.0
var _poi_names: Array = []
var _span := 150.0
var _scale_ui := 1.0

func setup(m, city) -> void:
	main = m
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge = ColorRect.new()
	var em := ShaderMaterial.new()
	var es := Shader.new()
	es.code = EDGE_SHADER
	em.shader = es
	edge.material = em
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(edge)
	_build_map(m, city)
	_build_left_top()
	_build_right()
	_build_center()
	big_back = ColorRect.new()
	big_back.color = Color(0.01, 0.025, 0.07, 0.72)
	big_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	big_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	big_back.visible = false
	add_child(big_back)
	bigmap = MiniMap.new()
	bigmap.city = city
	bigmap.main = m
	bigmap.big = true
	bigmap.clip_contents = true
	UI.anchor(bigmap, 0, 0, 1, 1, 60, 40, -60, -40)
	bigmap.visible = false
	add_child(bigmap)

## Chap past: sakkiz burchakli xarita, ustida ko'cha nomi, yonida ehtiyojlar.
func _build_map(m, city) -> void:
	map_box = Control.new()
	map_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.anchor(map_box, 0, 1, 0, 1, 34, -34 - MAP_PX, 34 + MAP_PX, -34)
	map_box.pivot_offset = Vector2(0, MAP_PX)
	add_child(map_box)
	var mask := OctMask.new()
	mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_box.add_child(mask)
	map = MiniMap.new()
	map.city = city
	map.main = m
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.radius = MAP_PX * 0.5 - 8.0
	map.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mask.add_child(map)
	map_frame = OctFrame.new()
	map_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_box.add_child(map_frame)
	# ko'cha va tuman nomi xarita ustida
	street_box = VBoxContainer.new()
	street_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	street_box.add_theme_constant_override("separation", 2)
	street_box.alignment = BoxContainer.ALIGNMENT_END
	UI.anchor(street_box, 0, 1, 0, 1, 36, -34 - MAP_PX - 86, 520, -34 - MAP_PX - 10)
	add_child(street_box)
	area_l = lbl("", 13, "title", GOLD)
	street_box.add_child(area_l)
	where_l = lbl("", 22, "bold", WHITE, 3)
	street_box.add_child(where_l)
	var rib := UI.ikat_strip(4)
	rib.custom_minimum_size = Vector2(120, 4)
	rib.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rib.modulate = Color(1, 1, 1, 0.8)
	street_box.add_child(rib)
	# ehtiyojlar: xaritaning o'ng tomonida, faqat kam bo'lganda
	needs_box = VBoxContainer.new()
	needs_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	needs_box.alignment = BoxContainer.ALIGNMENT_END
	needs_box.add_theme_constant_override("separation", 6)
	UI.anchor(needs_box, 0, 1, 0, 1, 34 + MAP_PX + 6, -34 - 160, 34 + MAP_PX + 56, -40)
	add_child(needs_box)
	for k in ["health", "energy", "food"]:
		var n := Need.new()
		n.kind = k
		n.visible = false
		needs_box.add_child(n)
		needs[k] = n

## Chap tepa: yordam qutisi va xabarlar (bir ustunda, ustma-ust tushmaydi).
func _build_left_top() -> void:
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 8)
	UI.anchor(col, 0, 0, 0, 0, 34, 34, 434, 600)
	add_child(col)
	help_box = glass(Vector4(26, 10, 16, 11))
	col.add_child(help_box)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 3)
	help_box.add_child(hv)
	hint_l = lbl("", 16, "semi", WHITE)
	hint_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_l.custom_minimum_size.x = 330
	hv.add_child(hint_l)
	help_l = lbl("", 14, "body", MUTED)
	help_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help_l.custom_minimum_size.x = 330
	hv.add_child(help_l)
	feed = VBoxContainer.new()
	feed.add_theme_constant_override("separation", 8)
	feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(feed)
	toast_l = Label.new()
	toast_l.visible = false
	add_child(toast_l)

## O'ng tepa: pul, soat va ob-havo, qidiruv, vazifa paneli. O'ng past: spidometr.
func _build_right() -> void:
	right_top = VBoxContainer.new()
	right_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_top.add_theme_constant_override("separation", 8)
	UI.anchor(right_top, 1, 0, 1, 0, -454, 30, -34, 600)
	add_child(right_top)
	var mrow := HBoxContainer.new()
	mrow.alignment = BoxContainer.ALIGNMENT_END
	mrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_top.add_child(mrow)
	var mp := glass(Vector4(30, 6, 18, 8))
	mrow.add_child(mp)
	money_l = lbl("", 30, "num", WHITE)
	money_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mp.add_child(money_l)
	money_add = lbl("", 20, "num", GREEN, 3)
	money_add.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	money_add.modulate.a = 0.0
	right_top.add_child(money_add)
	var crow := HBoxContainer.new()
	crow.alignment = BoxContainer.ALIGNMENT_END
	crow.add_theme_constant_override("separation", 8)
	crow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_top.add_child(crow)
	wx = WeatherIcon.new()
	crow.add_child(wx)
	clock_l = lbl("", 17, "semi", WHITE, 2)
	crow.add_child(clock_l)
	stars = Shields.new()
	stars.custom_minimum_size = Vector2(160, 30)
	stars.size_flags_horizontal = Control.SIZE_SHRINK_END
	right_top.add_child(stars)
	# vazifa paneli
	task_panel = glass(Vector4(28, 10, 16, 12))
	task_panel.custom_minimum_size.x = 380
	task_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	right_top.add_child(task_panel)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 6)
	task_panel.add_child(tv)
	tv.add_child(lbl("VAZIFA", 12, "title", GOLD))
	done_row = HBoxContainer.new()
	done_row.add_theme_constant_override("separation", 8)
	done_row.visible = false
	tv.add_child(done_row)
	var dc := Check.new()
	dc.done = true
	done_row.add_child(dc)
	done_l = rich(15, "semi")
	done_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	done_l.add_theme_color_override("default_color", Color(0.75, 0.85, 0.78))
	done_row.add_child(done_l)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 8)
	tv.add_child(trow)
	task_check = Check.new()
	trow.add_child(task_check)
	task_l = rich(17, "semi")
	task_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trow.add_child(task_l)
	nav_l = lbl("", 14, "semi", BLUE)
	nav_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(nav_l)
	# spidometr
	spd_box = Control.new()
	spd_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.anchor(spd_box, 1, 1, 1, 1, -400, -230, -34, -24)
	add_child(spd_box)
	spd = Speedo.new()
	spd.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	spd_box.add_child(spd)
	car_l = lbl("", 14, "semi", GOLD, 2)
	car_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.anchor(car_l, 0, 1, 1, 1, 0, -4, 0, 18)
	spd_box.add_child(car_l)
	sig_icon = SigIcon.new()
	UI.anchor(sig_icon, 1, 1, 1, 1, -470, -230, -402, -50)
	sig_icon.visible = false
	add_child(sig_icon)

## Past markaz: tugma, atrofdagi gaplar (subtitr). Markaz: qamoq.
func _build_center() -> void:
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_END
	vb.add_theme_constant_override("separation", 10)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.anchor(vb, 0.5, 1, 0.5, 1, -460, -300, 460, -60)
	add_child(vb)
	prompt_box = HBoxContainer.new()
	prompt_box.alignment = BoxContainer.ALIGNMENT_CENTER
	prompt_box.add_theme_constant_override("separation", 10)
	prompt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(prompt_box)
	var kp := PanelContainer.new()
	var ks := StyleBoxFlat.new()
	ks.bg_color = GOLD
	ks.set_corner_radius_all(8)
	ks.content_margin_left = 9
	ks.content_margin_right = 9
	ks.content_margin_top = 1
	ks.content_margin_bottom = 2
	kp.add_theme_stylebox_override("panel", ks)
	kp.custom_minimum_size = Vector2(32, 32)
	kp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_box.add_child(kp)
	prompt_key = lbl("E", 16, "title", Color(0.05, 0.07, 0.15))
	prompt_key.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	prompt_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	kp.add_child(prompt_key)
	prompt_l = lbl("", 19, "bold", WHITE, 3)
	prompt_box.add_child(prompt_l)
	talk_box = VBoxContainer.new()
	talk_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(talk_box)
	talk_who = Label.new()
	talk_l = rich(20, "semi", 3)
	talk_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	talk_box.add_child(talk_l)
	prison_l = lbl("", 40, "num", WHITE, 6)
	prison_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.anchor(prison_l, 0, 0.5, 1, 0.5, 100, -170, -100, -100)
	add_child(prison_l)
	fps_l = lbl("", 13, "semi", GREEN, 2)
	UI.anchor(fps_l, 0.5, 0, 0.5, 0, -60, 6, 60, 26)
	fps_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(fps_l)

func toggle_bigmap() -> bool:
	bigmap.visible = not bigmap.visible
	big_back.visible = bigmap.visible
	for n in [map_box, street_box, needs_box, right_top, spd_box, sig_icon, help_box, feed]:
		(n as CanvasItem).visible = not bigmap.visible
	if bigmap.visible:
		var p: Vector3 = main.player_pos()
		bigmap.pan = Vector2(p.x, p.z)
		bigmap.zoom = 1.0
		bigmap.modulate.a = 0.0
		create_tween().tween_property(bigmap, "modulate:a", 1.0, 0.2)
	return bigmap.visible

## Xabar: chap tepada chapdan suzib kiradi (eng ko'pi 3 ta, 4 soniyada yo'qoladi).
## Rang turini bildiradi: oltin muhim, ko'k ma'lumot, qizil xavf, yashil pul.
func toast(t: String, color := UI.NEON) -> void:
	toast_l.text = t
	toast_t = 3.5
	_idle_t = 0.0
	var head := "XABAR"
	var ic := GOLD
	if color.r > 0.9 and color.g < 0.6:
		head = "DIQQAT"
		ic = RED
	elif color.r > 0.9 and color.g < 0.85:
		head = "ESLATMA"
		ic = GOLD
	elif color.b > 0.9 and color.g < 0.9:
		head = "MA'LUMOT"
		ic = BLUE
	if "so'm" in t and ("+" in t or "sovg'a" in t.to_lower()):
		head = "BANK"
		ic = GREEN
	elif t.begins_with("\""):
		head = "KIMDIR"
		ic = MUTED
	elif t.find(": ") > 0 and t.find(": ") < 22 and not t.begins_with("Vazifa"):
		head = "SMS · " + t.substr(0, t.find(": ")).to_upper()
		t = t.substr(t.find(": ") + 2)
		ic = BLUE
	for c in feed.get_children():
		if c.get_meta("text", "") == t:
			c.set_meta("t", 4.0)
			return
	var wrap := MarginContainer.new()
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.set_meta("text", t)
	wrap.set_meta("t", 4.0)
	var item := glass(Vector4(16, 9, 14, 10), GLASS, false)
	item.custom_minimum_size.x = 360
	wrap.add_child(item)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	item.add_child(hb)
	var bar := ColorRect.new()
	bar.color = ic
	bar.custom_minimum_size = Vector2(3, 0)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(bar)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 1)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(tv)
	tv.add_child(lbl(head, 11, "title", ic))
	var tl := lbl(t, 15, "semi", WHITE)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.custom_minimum_size.x = 300
	tv.add_child(tl)
	wrap.modulate.a = 0.0
	wrap.add_theme_constant_override("margin_left", -60)
	feed.add_child(wrap)
	var tw := wrap.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(wrap, "modulate:a", 1.0, 0.2)
	tw.tween_method(func(v: float): if is_instance_valid(wrap): wrap.add_theme_constant_override("margin_left", int(v)), -60.0, 0.0, 0.22)
	while feed.get_child_count() > 3:
		var old := feed.get_child(0)
		feed.remove_child(old)
		old.queue_free()

func set_hint(t: String) -> void:
	hint_l.text = t
	_hint_t = 0.5

## Yaqindagi odamning gapi: past markazda subtitr, kim gapirgani oltin. Bir vaqtda bitta.
func overhear(who: String, text: String, dur := 3.6) -> bool:
	if _talk_t > dur - 1.4:
		return false
	talk_who.text = who
	talk_l.text = "[color=#f5c457]%s:[/color] %s" % [who, _esc(text)]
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
		var stem: String = n.to_lower().trim_suffix("i") if n.length() > 6 else n.to_lower()
		var j := low.find(stem)
		if j >= 0:
			var e := j + stem.length()
			while e < s.length() and s[e] != " " and s[e] != "," and s[e] != ".":
				e += 1
			s = s.substr(0, j) + "[color=#7ab8ff]" + s.substr(j, e - j) + "[/color]" + s.substr(e)
			break
	return [s, note]

## Ko'cha turiga qarab tezlik cheklovi (km/soat): hovli yo'llari 40, shahar 70, katta yo'l 80.
func _limit_here() -> int:
	if main.real_map and main.city.get("graph") != null:
		var p: Vector3 = main.player_pos()
		var r: Dictionary = main.city.graph.nearest_road(Vector2(p.x, p.z), 30.0, 0)
		if not r.is_empty():
			var rk: int = main.city.graph.e_rank[int(r["edge"])]
			return 40 if rk <= 1 else (80 if rk >= 5 else 70)
	return 70

var _limit := 70
var _limit_t := 0.0

func refresh() -> void:
	var st = main.state
	var hs: Dictionary = main.settings.data
	if st.money != _last_money:
		if _last_money >= 0:
			var d: int = st.money - _last_money
			money_add.text = ("+" if d > 0 else "−") + UI.fmt(absi(d)) + " so'm"
			money_add.add_theme_color_override("font_color", GREEN if d > 0 else RED)
			_add_t = 3.0
		else:
			_money_shown = float(st.money)
		_last_money = st.money
	money_l.text = UI.fmt(int(round(_money_shown))) + " " + Lang.t("so'm")
	var jt: String = main.jobs.task_text()
	var raw: String = jt if jt != "" else main.free_task_text()
	var tb := _task_bb(raw)
	if raw != _last_task:
		if _last_task != "" and raw != "":
			done_l.text = "[s]" + String(_task_bb(_last_task)[0]) + "[/s]"
			_done_t = 3.5
		_last_task = raw
	task_l.text = tb[0]
	nav_l.text = main.nav_text()
	task_panel.visible = raw != ""
	var w: int = main.police.wanted
	if w > stars.n:
		stars.flash = 2.0
	stars.n = w
	stars.visible = w > 0
	stars.queue_redraw()
	map_frame.wanted = w
	var h := int(st.hour)
	var mi := int((st.hour - h) * 60.0)
	clock_l.text = "%02d:%02d  ·  %d-kun" % [h, mi, st.day]
	wx.w = String(main.weather.weather)
	wx.night = main.weather.night_factor(st.hour) > 0.5
	wx.queue_redraw()
	var in_car: bool = main.mode == "car"
	var inside: bool = main.interiors != null and main.interiors.inside != ""
	spd_box.visible = in_car and hs.get("hud_speedo", true) and not inside and not bigmap.visible
	_update_sig(in_car and hs.get("hud_signal", true))
	var health := 1.0
	if in_car:
		spd.kmh = absf(main.car.v) * 3.6
		spd.limit = _limit
		spd.fuel = main.cur_fuel() / float(main.car.spec["tank"])
		spd.gear = int(main.radio.eng.gear) if main.radio != null and main.radio.get("eng") != null else 1
		if main.car.v < -0.5:
			spd.gear = 0
		spd.queue_redraw()
		var hp := int(main.cur_health())
		car_l.text = "%s%s%s" % [main.car.spec["name"], "  ·  SHINA TESHILDI" if st.flat else "", ("  ·  shikast %d%%" % hp) if hp < 60 else ""]
		car_l.add_theme_color_override("font_color", GOLD if hp >= 60 and not st.flat else RED)
		health = main.cur_health() / 100.0
	else:
		health = 1.0 - 0.3 * float(st.sick)
	var vals := {"health": health, "energy": float(st.energy) / 100.0, "food": float(st.hunger) / 100.0}
	for k in needs:
		var n: Need = needs[k]
		n.v = vals[k]
		n.visible = vals[k] < 0.35
		n.queue_redraw()
	(edge.material as ShaderMaterial).set_shader_parameter("amount", clampf((0.45 - health) / 0.45, 0.0, 1.0) * 0.8)
	if not bigmap.visible:
		map_box.visible = hs.get("hud_map", true)
		street_box.visible = map_box.visible
	map.rotate_map = hs.get("map_rotate", true)
	prison_l.text = "%s\n%d s" % [Lang.t("Qamoqxonada").to_upper(), int(main.in_prison)] if main.in_prison > 0.0 else ""
	fps_l.text = ("%d FPS" % Engine.get_frames_per_second()) if hs.get("show_fps", false) else ""
	var tut: bool = hs.get("hud_help", true) and int(main.state.tut) < 5
	help_l.text = "%s telefon · %s xarita · %s mashina · %s harakat · %s kamera · %s radio · %s menyu" % [
		_key("phone"), _key("map"), _key("enter_car"), _key("interact"), _key("camera"), _key("radio"), _key("menu")] if tut else ""
	if tb[1] != "" and hint_l.text == "":
		help_l.text = String(tb[1]).substr(0, 1).to_upper() + String(tb[1]).substr(1) + ("\n" + help_l.text if help_l.text != "" else "")
	help_box.visible = (hint_l.text != "" or help_l.text != "") and not bigmap.visible
	help_l.visible = help_l.text != ""
	hint_l.visible = hint_l.text != ""
	# kechasi xiraroq, ichkarida xarita kichikroq
	var night: float = main.weather.night_factor(st.hour)
	modulate = Color(1, 1, 1, 1.0 - 0.12 * night)
	var want_scale := 0.8 if inside else 1.0
	_scale_ui = move_toward(_scale_ui, want_scale, 0.05)
	map_box.scale = Vector2.ONE * _scale_ui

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
	area_l.text = a.to_upper() if a != s else ""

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
		if t < 0.3:
			c.modulate.a = clampf(t / 0.3, 0.0, 1.0)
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
	feed.visible = not dlg and not bigmap.visible
	if dlg:
		prompt_box.visible = false
	_add_t = maxf(0.0, _add_t - delta)
	money_add.modulate.a = clampf(_add_t / 0.5, 0.0, 1.0)
	if _last_money >= 0:
		# pul sanab o'zgaradi (0.6 soniyada)
		var tgt := float(_last_money)
		var step := maxf(absf(tgt - _money_shown) * delta * 6.0, 1.0)
		_money_shown = move_toward(_money_shown, tgt, step)
	_done_t = maxf(0.0, _done_t - delta)
	done_row.visible = _done_t > 0.0
	done_row.modulate.a = clampf(_done_t / 0.4, 0.0, 1.0)
	if stars.flash > 0.0:
		stars.flash = maxf(0.0, stars.flash - delta)
	if main and main.running:
		# xarita: piyoda yaqin (150 m), mashinada tezlikka qarab uzoqlashadi (420 m gacha)
		var sp := absf(main.player_speed())
		var want_span := 150.0 if main.mode != "car" else lerpf(200.0, 420.0, clampf(sp / 25.0, 0.0, 1.0))
		_span = lerpf(_span, want_span, clampf(delta * 1.5, 0.0, 1.0))
		map.span = _span
		map.update_rot()
		map_frame.rot = map.rot
		map_frame.queue_redraw()
		refresh()
		_street_t -= delta
		if _street_t <= 0.0:
			_street_t = 0.5
			_street()
		_limit_t -= delta
		if _limit_t <= 0.0:
			_limit_t = 1.0
			if main.mode == "car":
				_limit = _limit_here()
		var moving: bool = sp > 0.5
		_idle_t = 0.0 if not moving or main.police.wanted > 0 else _idle_t + delta
		_fast_t = _fast_t + delta if sp > 9.0 else 0.0
		var want := 0.45 if (_idle_t > 12.0 or _fast_t > 4.0) and main.settings.data.get("hud_fade", true) else 1.0
		_fade = move_toward(_fade, want, delta * 2.0)
		help_box.modulate.a = _fade
		task_panel.modulate.a = 0.6 + 0.4 * _fade


## Spidometr yonidagi svetofor belgisi: o'yinchi polosasidagi chorrahaning chirog'i (100 m ichida).
func _update_sig(on: bool) -> void:
	var d := {}
	if on and main.real_map and main.city.has_method("light_state_for"):
		var p: Vector3 = main.car.global_position
		var f: Vector3 = main.car.forward()
		d = main.city.light_state_for(Vector2(p.x, p.z), Vector2(f.x, f.z), 100.0)
	sig_icon.visible = not d.is_empty() and not bigmap.visible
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
