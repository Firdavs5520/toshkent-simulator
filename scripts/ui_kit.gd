extends RefCounted
## Interfeys uchun umumiy uslub va yordamchi funksiyalar.

const NEON := Color(0.35, 1.0, 0.45)
const CYAN := Color(0.3, 0.9, 1.0)
const GOLD := Color(0.95, 0.75, 0.2)
const BG := Color(0.03, 0.07, 0.12, 0.88)

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 18
	var n := StyleBoxFlat.new()
	n.bg_color = Color(0.08, 0.14, 0.2, 0.95)
	n.set_corner_radius_all(8)
	n.set_content_margin_all(10)
	n.border_color = Color(0.3, 0.9, 0.6, 0.35)
	n.set_border_width_all(1)
	var h := n.duplicate() as StyleBoxFlat
	h.bg_color = Color(0.12, 0.3, 0.25, 0.98)
	h.border_color = NEON
	var p := n.duplicate() as StyleBoxFlat
	p.bg_color = Color(0.2, 0.55, 0.35, 1.0)
	var f := n.duplicate() as StyleBoxFlat
	f.border_color = CYAN
	f.set_border_width_all(2)
	for s in ["normal", "hover", "pressed", "focus", "disabled"]:
		t.set_stylebox(s, "Button", {"normal": n, "hover": h, "pressed": p, "focus": f, "disabled": n}[s])
	t.set_color("font_color", "Button", Color(0.92, 0.95, 0.97))
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.55, 0.6))
	t.set_stylebox("normal", "OptionButton", n)
	t.set_stylebox("hover", "OptionButton", h)
	t.set_stylebox("pressed", "OptionButton", p)
	t.set_stylebox("focus", "OptionButton", f)
	var panel := StyleBoxFlat.new()
	panel.bg_color = BG
	panel.set_corner_radius_all(14)
	panel.set_content_margin_all(18)
	panel.border_color = Color(0.3, 0.9, 0.6, 0.45)
	panel.set_border_width_all(1)
	t.set_stylebox("panel", "PanelContainer", panel)
	var grab := StyleBoxFlat.new()
	grab.bg_color = NEON
	grab.set_corner_radius_all(6)
	t.set_stylebox("grabber_area", "HSlider", grab)
	t.set_stylebox("grabber_area_highlight", "HSlider", grab)
	var sl := StyleBoxFlat.new()
	sl.bg_color = Color(0.2, 0.25, 0.3)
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
