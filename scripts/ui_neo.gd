extends RefCounted
## "Tungi shahar" ekranlari (UI prototipi, design/ui-prototype/index.html): bosh menyu va umumiy bo'laklar.
## Ranglar va o'lchamlar prototip CSS o'zgaruvchilaridan. Blur yo'q: oddiy shaffof StyleBox.

const UI = preload("res://scripts/ui_kit.gd")
const HudNeo = preload("res://scripts/hud_neo.gd")

const CYAN := Color("00f0ff")
const GOLD := Color("ffb800")
const SUB := Color(1, 1, 1, 0.68)
const SHADOW := Color(0, 0, 0, 0.82)

static func active(main) -> bool:
	return main != null and main.settings != null and String(main.settings.data.get("hud_look", "neo")) == "neo"

static func lbl(t: String, size: int, col: Color, font: Font) -> Label:
	return HudNeo.lbl(t, size, col, font)

## Harflar orasi keng sarlavha ("T O S H K E N T").
static func spaced(t: String, size: int, col := Color.WHITE, k := 0.55, weight := 500) -> Label:
	var l := lbl(t, size, col, UI._font("res://assets/fonts/Unbounded.ttf", weight, int(size * k)))
	return l

## Ko'p rangli chiziq: chapdan moviy, o'ngga sariq.
class Duo extends Control:
	var a := CYAN
	var b := GOLD
	func _init(w := 330.0, h := 4.0) -> void:
		custom_minimum_size = Vector2(w, h)
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var n := 24
		for i in n:
			var x0 := size.x * float(i) / n
			draw_rect(Rect2(x0, 0, size.x / n + 1.0, size.y), a.lerp(b, float(i) / (n - 1)))

## Bosh menyu bandi: katta Unbounded yozuv; tanlanganda chapda sariq chiziq va izoh ochiladi.
class Item extends Button:
	var sub := ""
	var soon := false
	var _t: Label
	var _s: Label
	var _bar: ColorRect
	var _chip: PanelContainer
	func _init(title: String, subtitle := "", coming := false) -> void:
		sub = subtitle
		soon = coming
		flat = true
		focus_mode = Control.FOCUS_ALL if not coming else Control.FOCUS_NONE
		disabled = coming
		custom_minimum_size = Vector2(640, 58)
		var e := StyleBoxEmpty.new()
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, e)
		_bar = ColorRect.new()
		_bar.color = GOLD
		_bar.position = Vector2(0, 8)
		_bar.size = Vector2(4, 42)
		_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bar.visible = false
		add_child(_bar)
		_t = HudNeo.lbl(title.to_upper(), 34, Color(1, 1, 1, 0.78), UI.title_font(800))
		_t.position = Vector2(26, 0)
		add_child(_t)
		_s = HudNeo.lbl(sub, 15, SUB, UI.body_font(600))
		_s.position = Vector2(28, 52)
		_s.visible = false
		add_child(_s)
		if coming:
			_t.add_theme_color_override("font_color", Color(1, 1, 1, 0.3))
			_chip = PanelContainer.new()
			var cs := StyleBoxFlat.new()
			cs.bg_color = Color(1, 1, 1, 0.08)
			cs.set_corner_radius_all(4)
			cs.content_margin_left = 8
			cs.content_margin_right = 8
			_chip.add_theme_stylebox_override("panel", cs)
			_chip.add_child(HudNeo.lbl("TEZ ORADA", 11, Color(1, 1, 1, 0.45), UI.body_font(800)))
			_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(_chip)
		focus_entered.connect(_on)
		mouse_entered.connect(func(): if not disabled: grab_focus())
		focus_exited.connect(_off)
	func _ready() -> void:
		if _chip != null:
			_chip.position = Vector2(_t.get_minimum_size().x + 40.0, 14)
	func _on() -> void:
		_bar.visible = true
		_t.add_theme_color_override("font_color", Color.WHITE)
		_t.add_theme_font_size_override("font_size", 36)
		_s.visible = sub != ""
		custom_minimum_size.y = 84 if sub != "" else 58
		var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_t.position.x = 16
		tw.tween_property(_t, "position:x", 26.0, 0.2)
	func _off() -> void:
		_bar.visible = false
		_t.add_theme_color_override("font_color", Color(1, 1, 1, 0.3) if soon else Color(1, 1, 1, 0.78))
		_t.add_theme_font_size_override("font_size", 34)
		_s.visible = false
		custom_minimum_size.y = 58

## Klaviatura tugmasi belgisi + yozuv ("ENTER Tanlash").
static func key_hint(k: String, t: String) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.047, 0.063, 0.094, 0.5)
	sb.border_color = Color(1, 1, 1, 0.7)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(HudNeo.lbl(k, 13, Color.WHITE, UI.body_font(800)))
	hb.add_child(p)
	hb.add_child(HudNeo.lbl(t, 16, Color.WHITE, UI.body_font(700)))
	return hb

## Profil kartasi (o'ng tepa): yumaloq gradient avatar, ism, kun, pul.
class Avatar extends Control:
	var ch := "S"
	func _init(c: String) -> void:
		ch = c
		custom_minimum_size = Vector2(52, 52)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := size * 0.5
		for i in 20:
			var k := float(i) / 19.0
			draw_circle(c + Vector2(-4, 4) * k, 26.0 * (1.0 - k * 0.85), Color("10b981").lerp(CYAN, k).lerp(GOLD, k * k))
		var f := UI.title_font(800)
		draw_string(f, c + Vector2(-20, 9), ch, HORIZONTAL_ALIGNMENT_CENTER, 40, 24, Color(0.05, 0.06, 0.1))

static func profile_card(name: String, line1: String, line2: String) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := HudNeo.glass(true, 16)
	sb.content_margin_left = 14
	sb.content_margin_right = 20
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	p.add_child(hb)
	var av := Avatar.new(name.left(1).to_upper() if name != "" else "M")
	av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(av)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	hb.add_child(v)
	v.add_child(HudNeo.lbl(name, 19, Color.WHITE, UI.body_font(800)))
	v.add_child(HudNeo.lbl(line1, 12, CYAN, UI.body_font(800)))
	v.add_child(HudNeo.lbl(line2, 14, Color(1, 1, 1, 0.85), UI.body_font(600)))
	return p

## Asosiy amal tugmasi (prototip: oltin fon, qora yozuv): To'lash, Sotib olish, Belgilash.
static func gold(b: Button) -> Button:
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = GOLD if st != "hover" else GOLD.lightened(0.12)
		if st == "disabled":
			sb.bg_color = Color(GOLD, 0.25)
		if st == "focus":
			sb.bg_color = Color(0, 0, 0, 0)
			sb.border_color = Color.WHITE
			sb.set_border_width_all(2)
		sb.set_corner_radius_all(10)
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		b.add_theme_stylebox_override(st, sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color(0.06, 0.05, 0.02))
	b.add_theme_color_override("font_disabled_color", Color(0.06, 0.05, 0.02, 0.5))
	return b
