extends RefCounted
const Sound = preload("res://scripts/sound.gd")
## Interfeys uchun umumiy uslub va yordamchi funksiyalar.

# Toshkent palitrasi: firuza (Shohi Zinda gumbazlari), za'faron oltin, ko'k tun, anor qizili.
const NEON := Color(0.2, 0.88, 0.78)
const CYAN := Color(0.52, 0.86, 1.0)
const GOLD := Color(1.0, 0.75, 0.28)
const ANOR := Color(0.86, 0.2, 0.3)
const INK := Color(0.035, 0.045, 0.1)
const BG := Color(0.035, 0.045, 0.1, 0.86)

static var _fonts := {}

## Matn shrifti (Manrope, OFL): o'zbek lotin va kirill harflari bilan.
static func body_font(weight := 600) -> Font:
	return _font("res://assets/fonts/Manrope.ttf", weight, 0)

## Sarlavha shrifti (Unbounded, OFL): keng, xarakterli.
static func title_font(weight := 700) -> Font:
	return _font("res://assets/fonts/Unbounded.ttf", weight, 1)

static func _font(path: String, weight: int, spacing: int) -> Font:
	var k := "%s%d_%d" % [path, weight, spacing]
	if not _fonts.has(k):
		var fv := FontVariation.new()
		fv.base_font = load(path)
		fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
		fv.spacing_glyph = spacing
		_fonts[k] = fv
	return _fonts[k]

## Katta sarlavha yorlig'i.
static func title(text: String, size := 40, color := Color.WHITE) -> Label:
	var l := lbl(text, size, color)
	l.add_theme_font_override("font", title_font(800))
	return l

static var _ikat: ImageTexture
## Ikat naqshli tasma (panel tepasi, missiya kartasi uchun): rombsimon, chetlari "oqqan".
static func ikat_tex() -> ImageTexture:
	if _ikat == null:
		var w := 64
		var h := 16
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var cols := [NEON, GOLD, ANOR, Color(0.2, 0.3, 0.85)]
		for x in w:
			for y in h:
				var cx := float(x % 16) - 7.5
				var cy := float(y) - 7.5
				var dd := absf(cx) + absf(cy)
				# ikatning "oqib turgan" chetlari: har qatorda biroz siljish
				dd += sin(float(y) * 1.9 + float(x / 16) * 2.0) * 0.9
				var band := int(dd / 2.2)
				var c: Color = cols[(band + x / 16) % cols.size()] if dd < 8.2 else INK
				img.set_pixel(x, y, c)
		_ikat = ImageTexture.create_from_image(img)
	return _ikat

static func ikat_strip(height := 8.0) -> TextureRect:
	var t := TextureRect.new()
	t.texture = ikat_tex()
	t.stretch_mode = TextureRect.STRETCH_TILE
	t.custom_minimum_size = Vector2(0, height)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = body_font(600)
	t.default_font_size = 18
	var n := StyleBoxFlat.new()
	n.bg_color = Color(0.07, 0.085, 0.16, 0.92)
	n.set_corner_radius_all(12)
	n.set_content_margin_all(12)
	n.content_margin_left = 18
	n.content_margin_right = 18
	n.border_color = Color(NEON.r, NEON.g, NEON.b, 0.28)
	n.set_border_width_all(1)
	n.shadow_color = Color(0, 0, 0, 0.35)
	n.shadow_size = 6
	var h := n.duplicate() as StyleBoxFlat
	h.bg_color = Color(0.1, 0.14, 0.24, 0.98)
	h.border_color = GOLD
	h.border_width_left = 4
	var p := n.duplicate() as StyleBoxFlat
	p.bg_color = Color(NEON.r * 0.55, NEON.g * 0.55, NEON.b * 0.55, 1.0)
	var f := n.duplicate() as StyleBoxFlat
	f.border_color = GOLD
	f.set_border_width_all(2)
	var d := n.duplicate() as StyleBoxFlat
	d.bg_color = Color(0.06, 0.07, 0.1, 0.7)
	d.border_color = Color(1, 1, 1, 0.08)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		t.set_stylebox(st, "Button", {"normal": n, "hover": h, "pressed": p, "focus": f, "disabled": d}[st])
	t.set_font("font", "Button", body_font(700))
	t.set_color("font_color", "Button", Color(0.93, 0.95, 0.97))
	t.set_color("font_hover_color", "Button", GOLD.lightened(0.3))
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.53, 0.6))
	t.set_stylebox("normal", "OptionButton", n)
	t.set_stylebox("hover", "OptionButton", h)
	t.set_stylebox("pressed", "OptionButton", p)
	t.set_stylebox("focus", "OptionButton", f)
	var panel := StyleBoxFlat.new()
	panel.bg_color = BG
	panel.set_corner_radius_all(18)
	panel.set_content_margin_all(22)
	panel.border_color = Color(NEON.r, NEON.g, NEON.b, 0.35)
	panel.set_border_width_all(1)
	panel.border_width_top = 3
	panel.shadow_color = Color(0, 0, 0, 0.45)
	panel.shadow_size = 18
	t.set_stylebox("panel", "PanelContainer", panel)
	var tab := n.duplicate() as StyleBoxFlat
	tab.bg_color = Color(0.06, 0.07, 0.13, 0.9)
	var tabs := tab.duplicate() as StyleBoxFlat
	tabs.bg_color = Color(0.12, 0.17, 0.28, 1.0)
	tabs.border_color = GOLD
	tabs.border_width_bottom = 3
	t.set_stylebox("tab_unselected", "TabContainer", tab)
	t.set_stylebox("tab_hovered", "TabContainer", h)
	t.set_stylebox("tab_selected", "TabContainer", tabs)
	t.set_font("font", "TabContainer", body_font(700))
	var grab := StyleBoxFlat.new()
	grab.bg_color = NEON
	grab.set_corner_radius_all(6)
	t.set_stylebox("grabber_area", "HSlider", grab)
	t.set_stylebox("grabber_area_highlight", "HSlider", grab)
	var sl := StyleBoxFlat.new()
	sl.bg_color = Color(0.16, 0.19, 0.27)
	sl.set_content_margin_all(3)
	sl.set_corner_radius_all(6)
	t.set_stylebox("slider", "HSlider", sl)
	return t

static func lbl(text: String, size := 18, color := Color.WHITE, outline := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		l.add_theme_constant_override("outline_size", 6)
	return l

static func panel() -> PanelContainer:
	return PanelContainer.new()

static func btn(text: String, cb: Callable, size := 18) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size = Vector2(0, 44)
	b.pressed.connect(cb)
	b.pressed.connect(func(): Sound.ui("ui_click", -8.0))
	return b

static func anchor(c: Control, al: float, at: float, ar: float, ab: float, ol: float, ot: float, orr: float, ob: float) -> void:
	c.anchor_left = al
	c.anchor_top = at
	c.anchor_right = ar
	c.anchor_bottom = ab
	c.offset_left = ol
	c.offset_top = ot
	c.offset_right = orr
	c.offset_bottom = ob

static func center_panel(parent: Control, w: float, h: float) -> VBoxContainer:
	var p := panel()
	anchor(p, 0.5, 0.5, 0.5, 0.5, -w / 2.0, -h / 2.0, w / 2.0, h / 2.0)
	parent.add_child(p)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	sc.add_child(vb)
	return vb

## Katta summalar: 1 250 000 -> "1,25 mln so'm", 2 000 000 000 -> "2 mlrd so'm" (199).
static func short(n: int) -> String:
	var a := absi(n)
	var sg := "-" if n < 0 else ""
	if a >= 1000000000000:
		return sg + ("%.2f" % (a / 1e12)).rstrip("0").rstrip(".").replace(".", ",") + " trln so'm"
	if a >= 1000000000:
		return sg + ("%.2f" % (a / 1e9)).rstrip("0").rstrip(".").replace(".", ",") + " mlrd so'm"
	if a >= 1000000:
		return sg + ("%.2f" % (a / 1e6)).rstrip("0").rstrip(".").replace(".", ",") + " mln so'm"
	return fmt(n) + " so'm"

static func fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = " " + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out

## HUD shriftlari: "num"/"title" Unbounded, qolgani Manrope.
static func hud_font(k: String) -> Font:
	match k:
		"num":
			return title_font(600)
		"title":
			return title_font(700)
		"bold":
			return body_font(800)
		"semi":
			return body_font(700)
		_:
			return body_font(600)

## Muntazam sakkizburchak nuqtalari.
static func octagon(c: Vector2, r: float, rot := PI / 8.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 8:
		var a := rot + float(i) * TAU / 8.0
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	return pts

## Sakkiz uchli girih yulduzi (ikki kvadrat 45° burilgan).
static func girih_star(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var a := float(i) * PI / 8.0 - PI / 2.0
		var rr := r if i % 2 == 0 else r * 0.58
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	ci.draw_colored_polygon(pts, col)
	ci.draw_circle(c, r * 0.28, Color(0.03, 0.06, 0.15))

## O'z belgilar to'plamimiz (bitta uslub: yumaloq uchlar, bir xil chiziq qalinligi, Toshkent motivlari).
## c markaz, s o'lcham (px, taxminan 24), col asosiy rang. Har belgi shakli bilan ham farq qiladi (rang ko'rmaydiganlar uchun).
static func draw_icon(ci: CanvasItem, kind: String, c: Vector2, s: float, col: Color) -> void:
	var k := s / 24.0
	var w := maxf(1.5, 2.0 * k)
	var dark := Color(0.03, 0.06, 0.15)
	match kind:
		"coin":
			ci.draw_circle(c, 10.0 * k, col)
			ci.draw_arc(c, 7.0 * k, 0, TAU, 24, dark, w * 0.8, true)
			girih_star(ci, c, 4.5 * k, dark)
		"clock":
			ci.draw_arc(c, 9.5 * k, 0, TAU, 28, col, w, true)
			ci.draw_line(c, c + Vector2(0, -6) * k, col, w, true)
			ci.draw_line(c, c + Vector2(4.5, 2) * k, col, w, true)
		"calendar":
			ci.draw_rect(Rect2(c + Vector2(-9, -7) * k, Vector2(18, 16) * k), col, false, w)
			ci.draw_rect(Rect2(c + Vector2(-9, -7) * k, Vector2(18, 5) * k), col)
			ci.draw_line(c + Vector2(-5, -10) * k, c + Vector2(-5, -6) * k, col, w, true)
			ci.draw_line(c + Vector2(5, -10) * k, c + Vector2(5, -6) * k, col, w, true)
		"piyola":   # choy piyolasi: ochlik
			var bowl := PackedVector2Array()
			for i in 13:
				var a := PI * float(i) / 12.0
				bowl.append(c + Vector2(cos(a) * 10.0, sin(a) * 8.0 - 2.0) * k)
			ci.draw_colored_polygon(bowl, col)
			ci.draw_line(c + Vector2(-11, -2) * k, c + Vector2(11, -2) * k, col, w, true)
			ci.draw_line(c + Vector2(-4, 7) * k, c + Vector2(4, 7) * k, col, w, true)
			for x in [-3.0, 2.0]:
				ci.draw_arc(c + Vector2(x, -7) * k, 2.5 * k, PI * 0.5, PI * 1.5, 6, Color(col, 0.7), w * 0.7, true)
		"pillow":   # yostiq: uyqu
			var pts := PackedVector2Array([c + Vector2(-11, -5) * k, c + Vector2(0, -7) * k, c + Vector2(11, -5) * k,
				c + Vector2(10, 5) * k, c + Vector2(0, 7) * k, c + Vector2(-10, 5) * k])
			ci.draw_colored_polygon(pts, col)
			ci.draw_line(c + Vector2(-5, 0) * k, c + Vector2(5, 0) * k, dark, w * 0.7, true)
			ci.draw_string(hud_font("title"), c + Vector2(6, -8) * k, "z", HORIZONTAL_ALIGNMENT_LEFT, -1, int(9 * k), col)
		"heart":
			ci.draw_circle(c + Vector2(-4.5, -3) * k, 5.5 * k, col)
			ci.draw_circle(c + Vector2(4.5, -3) * k, 5.5 * k, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-10, -1) * k, c + Vector2(10, -1) * k, c + Vector2(0, 10) * k]), col)
		"cap":   # militsiya furajkasi: qidiruv darajasi
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-11, -2) * k, c + Vector2(-7, -9) * k, c + Vector2(7, -9) * k, c + Vector2(11, -2) * k]), col)
			ci.draw_rect(Rect2(c + Vector2(-8, -2) * k, Vector2(16, 5) * k), col.darkened(0.35))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-8, 3) * k, c + Vector2(8, 3) * k, c + Vector2(4, 8) * k, c + Vector2(-4, 8) * k]), Color(0.05, 0.05, 0.08))
			girih_star(ci, c + Vector2(0, -5) * k, 2.8 * k, Color(1.0, 0.8, 0.3))
		"fuel":
			ci.draw_rect(Rect2(c + Vector2(-8, -9) * k, Vector2(11, 18) * k), col, false, w)
			ci.draw_rect(Rect2(c + Vector2(-6, -7) * k, Vector2(7, 5) * k), col)
			ci.draw_polyline(PackedVector2Array([c + Vector2(3, -4) * k, c + Vector2(8, -1) * k, c + Vector2(8, 6) * k]), col, w, true)
		"wrench":
			ci.draw_line(c + Vector2(-7, 7) * k, c + Vector2(4, -4) * k, col, w * 1.6, true)
			ci.draw_arc(c + Vector2(6, -6) * k, 4.5 * k, PI * 0.2, PI * 1.6, 10, col, w * 1.2, true)
		"tyre":
			ci.draw_arc(c, 9.5 * k, 0, TAU, 28, col, w * 1.8, true)
			ci.draw_circle(c, 3.0 * k, col)
		"hand":
			ci.draw_rect(Rect2(c + Vector2(-6, -1) * k, Vector2(12, 10) * k), col)
			for i in 4:
				ci.draw_line(c + Vector2(-5 + i * 3.4, 0) * k, c + Vector2(-5 + i * 3.4, -9 + absf(i - 1.5) * 1.5) * k, col, w * 1.3, true)
			ci.draw_line(c + Vector2(-6, 4) * k, c + Vector2(-10, -1) * k, col, w * 1.3, true)
		"door":
			ci.draw_rect(Rect2(c + Vector2(-7, -10) * k, Vector2(14, 20) * k), col, false, w)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-7, -10) * k, c + Vector2(3, -7) * k, c + Vector2(3, 10) * k, c + Vector2(-7, 10) * k]), col)
			ci.draw_circle(c + Vector2(0, 1) * k, 1.4 * k, dark)
		"seat":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-6, -10) * k, c + Vector2(-6, 3) * k, c + Vector2(8, 3) * k]), col, w * 1.5, true)
			ci.draw_line(c + Vector2(-6, 3) * k, c + Vector2(-6, 10) * k, col, w, true)
			ci.draw_line(c + Vector2(7, 3) * k, c + Vector2(7, 10) * k, col, w, true)
		"car":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-11, 3) * k, c + Vector2(-9, -2) * k, c + Vector2(-5, -7) * k, c + Vector2(5, -7) * k, c + Vector2(9, -2) * k, c + Vector2(11, 3) * k, c + Vector2(11, 6) * k, c + Vector2(-11, 6) * k]), col)
			ci.draw_circle(c + Vector2(-6, 6) * k, 2.8 * k, dark)
			ci.draw_circle(c + Vector2(6, 6) * k, 2.8 * k, dark)
		"talk":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-10, -8) * k, c + Vector2(10, -8) * k, c + Vector2(10, 4) * k, c + Vector2(-2, 4) * k, c + Vector2(-7, 9) * k, c + Vector2(-6, 4) * k, c + Vector2(-10, 4) * k]), col)
			for x in [-5.0, 0.0, 5.0]:
				ci.draw_circle(c + Vector2(x, -2) * k, 1.3 * k, dark)
		"sms":
			ci.draw_rect(Rect2(c + Vector2(-10, -7) * k, Vector2(20, 14) * k), col, false, w)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-10, -7) * k, c + Vector2(0, 1) * k, c + Vector2(10, -7) * k]), col, w, true)
		"flag":
			ci.draw_line(c + Vector2(-7, -10) * k, c + Vector2(-7, 10) * k, col, w, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -10) * k, c + Vector2(9, -6) * k, c + Vector2(-6, -1) * k]), col)
		"warn":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -10) * k, c + Vector2(11, 9) * k, c + Vector2(-11, 9) * k]), col)
			ci.draw_line(c + Vector2(0, -3) * k, c + Vector2(0, 3) * k, dark, w * 1.2, true)
			ci.draw_circle(c + Vector2(0, 6) * k, 1.4 * k, dark)
		"info":
			ci.draw_circle(c, 10.0 * k, col)
			ci.draw_line(c + Vector2(0, -1) * k, c + Vector2(0, 6) * k, dark, w * 1.3, true)
			ci.draw_circle(c + Vector2(0, -5) * k, 1.5 * k, dark)
		"pin":
			ci.draw_circle(c + Vector2(0, -3) * k, 7.0 * k, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-6, 0) * k, c + Vector2(6, 0) * k, c + Vector2(0, 10) * k]), col)
			ci.draw_circle(c + Vector2(0, -3) * k, 2.6 * k, dark)
		"search":
			ci.draw_arc(c + Vector2(-2, -2) * k, 7.0 * k, 0, TAU, 24, col, w, true)
			ci.draw_line(c + Vector2(3, 3) * k, c + Vector2(9, 9) * k, col, w * 1.4, true)
		"ok":
			ci.draw_circle(c, 10.0 * k, col)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-5, 0) * k, c + Vector2(-1, 4) * k, c + Vector2(6, -4) * k]), dark, w * 1.2, true)
		"doc":
			ci.draw_rect(Rect2(c + Vector2(-8, -10) * k, Vector2(16, 20) * k), col, false, w)
			for y in [-4.0, 0.0, 4.0]:
				ci.draw_line(c + Vector2(-4, y) * k, c + Vector2(4, y) * k, col, w * 0.8, true)
		_:
			ci.draw_circle(c, 8.0 * k, col)
