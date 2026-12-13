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
	var k := "%s%d" % [path, weight]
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
