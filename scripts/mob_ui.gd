extends RefCounted
## Mobil-birinchi UI (12-18, Firdavs: "ios va androidga optimizatsiya qilingan gameplay va hud kerak").
## Hammasi 1080 baland "sahna"da chiziladi: kengligi ekran nisbatiga moslashadi (19.5:9, 20:9, iPad 4:3),
## tugmalar barmoq uchun katta (>=120 px = ~7.5 mm telefonda), matn >=26 px, chekka safe area (notch) dan tashqarida.
## Windows sinov versiyasi xuddi shu UI ni ko'rsatadi; sensorli boshqaruv sichqoncha bilan sinaladi.

const UI = preload("res://scripts/ui_kit.gd")
const LineIcons = preload("res://scripts/line_icons.gd")

const H := 720.0                        # sahna balandligi (dizayn birligi). 1080 da hammasi mayda edi (Firdavs 12-19: "televizorda ham kichik")
const EDGE := 28.0                      # safe area ichidagi qo'shimcha chekka
const BLUE := Color("2f7de1")           # Toshkent koshini ko'ki
const TURQ := Color("38c6d9")           # gumbaz feruzasi
const GOLD := Color("f2b632")
const WHITE := Color(1, 1, 1)
const SUB := Color(1, 1, 1, 0.72)
const ANOR := Color("e2475a")           # anor qizil: sog'liq
const GLASS := Color(0.035, 0.05, 0.09, 0.58)
const GLASS_HI := Color(0.06, 0.09, 0.16, 0.78)
const LINE := Color(1, 1, 1, 0.16)
const SHADOW := Color(0, 0, 0, 0.75)
const T := 0.2                          # animatsiya vaqti

static var forced := -1                 # -1 avto, 0 o'chiq, 1 yoqiq (sozlama / --touch)

## Sensorli boshqaruv ko'rsatilsinmi: telefon/planshet, sensorli ekran, --touch yoki sozlama.
static func touch_on() -> bool:
	if forced >= 0:
		return forced == 1
	if "--touch" in OS.get_cmdline_user_args():
		return true
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")

static func mob_on(main) -> bool:
	return main != null and main.settings != null and bool(main.settings.data.get("ui_mob", true))

static func lbl(t: String, size: int, col := WHITE, font: Font = null) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", font if font != null else UI.body_font(700))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", SHADOW)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func tnum(base: Font) -> Font:
	var fv := FontVariation.new()
	fv.base_font = base
	fv.opentype_features = {"tnum": 1}
	return fv

static func glass(r := 28, col := GLASS) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(r)
	s.border_color = LINE
	s.set_border_width_all(2)
	s.shadow_color = Color(0, 0, 0, 0.28)
	s.shadow_size = 14
	s.content_margin_left = 26
	s.content_margin_right = 26
	s.content_margin_top = 14
	s.content_margin_bottom = 14
	s.anti_aliasing = true
	return s

## Sahna balandligi: "Interfeys kattaligi" (ui_scale) kattalashtirsa sahna pastroq = hammasi kattaroq.
static func stage_h(vp: Viewport) -> float:
	return H / maxf(0.5, vp.get_window().content_scale_factor if vp.get_window() else 1.0)

## Ekran chekkasidan safe area (notch, yumaloq burchak, tizim paneli) chekinishi, sahna birligida.
static func safe_insets(vp: Viewport) -> Rect2:
	var vs := vp.get_visible_rect().size
	var ins := Rect2(EDGE, EDGE * 0.7, EDGE, EDGE * 0.6)   # chap, tepa, o'ng, past
	var fake := OS.get_environment("SAFE_NOTCH")             # sinov: "1" = 19.5:9 telefon chiroqi chapda
	var k := stage_h(vp) / maxf(1.0, vs.y)
	if fake == "1":
		ins.position.x += 96.0
		ins.size.x += 64.0
	elif DisplayServer.get_name() != "headless":
		var scr := DisplayServer.screen_get_size()
		var sa := DisplayServer.get_display_safe_area()
		if scr.x > 0 and sa.size.x > 0 and sa.size != scr:
			var ws := Vector2(DisplayServer.window_get_size())
			var sx := vs.x / maxf(1.0, ws.x)
			ins.position.x += sa.position.x * sx * k
			ins.position.y += sa.position.y * sx * k
			ins.size.x += (scr.x - sa.end.x) * sx * k
			ins.size.y += (scr.y - sa.end.y) * sx * k
	return ins

## Sahna: balandligi doim 1080, kengligi ekran nisbatidan; ichidagi "safe" tugun safe area bilan cheklangan.
class Stage extends Control:
	var safe: Control
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		safe = Control.new()
		safe.name = "Safe"
		safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(safe)
	func _ready() -> void:
		fit()
		get_viewport().size_changed.connect(fit)
	func fit() -> void:
		var vs := get_viewport_rect().size
		var M = load("res://scripts/mob_ui.gd")
		var hs: float = M.stage_h(get_viewport())
		var k := vs.y / hs
		scale = Vector2(k, k)
		position = Vector2.ZERO
		size = Vector2(vs.x / k, hs)
		var ins: Rect2 = M.safe_insets(get_viewport())
		safe.position = ins.position
		safe.size = size - ins.position - ins.size
	## Burchakka mahkamlash: ax/ay 0 chap/tepa, 0.5 o'rta, 1 o'ng/past; off ichkariga siljish.
	func pin(c: Control, ax: float, ay: float, off: Vector2, sz: Vector2) -> void:
		if c.get_parent() == null:
			safe.add_child(c)
		var x0 := off.x - sz.x * ax
		var y0 := off.y - sz.y * ay
		c.anchor_left = ax
		c.anchor_right = ax
		c.anchor_top = ay
		c.anchor_bottom = ay
		c.offset_left = x0
		c.offset_top = y0
		c.offset_right = x0 + sz.x
		c.offset_bottom = y0 + sz.y

## Dumaloq shisha tugma: chiziqli belgi, ostida ixtiyoriy yozuv. Bosilganda 0.92 ga kichrayadi.
class RoundBtn extends Control:
	signal down
	signal up
	var icon := "info"
	var text := ""
	var accent := Color.WHITE
	var ring := Color(1, 1, 1, 0.22)
	var fill := Color(0.035, 0.05, 0.09, 0.52)
	var held := false
	var _s := 1.0
	var _font: Font
	func _init(ic := "info", d := 120.0, t := "", acc := Color.WHITE) -> void:
		icon = ic
		text = t
		accent = acc
		custom_minimum_size = Vector2(d, d)
		size = Vector2(d, d)
		mouse_filter = Control.MOUSE_FILTER_STOP
		pivot_offset = Vector2(d, d) / 2.0
		_font = UI.body_font(800)
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_set_held((e as InputEventMouseButton).pressed)
			accept_event()
		elif e is InputEventScreenTouch:
			_set_held((e as InputEventScreenTouch).pressed)
			accept_event()
	func _set_held(v: bool) -> void:
		if v == held:
			return
		held = v
		var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "scale", Vector2.ONE * (0.92 if v else 1.0), 0.12)
		if v:
			down.emit()
		else:
			up.emit()
		queue_redraw()
	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) / 2.0
		draw_circle(c + Vector2(0, 5), r, Color(0, 0, 0, 0.22))
		draw_circle(c, r, Color(accent, 0.30) if held else fill)
		draw_arc(c, r - 1.5, 0, TAU, 64, ring if not held else accent, 3.0, true)
		var isz := r * (0.78 if text == "" else 0.62)
		var ic := c - Vector2(0, 0 if text == "" else r * 0.16)
		if icon == "menu":
			for i in 3:
				var y := ic.y + (i - 1) * isz * 0.24
				draw_line(Vector2(ic.x - isz * 0.3, y), Vector2(ic.x + isz * 0.3, y), accent, 4.0, true)
		elif icon == "jump":
			for i in 2:
				var y := ic.y + (i - 0.3) * isz * 0.26
				draw_polyline(PackedVector2Array([Vector2(ic.x - isz * 0.28, y + isz * 0.14), Vector2(ic.x, y - isz * 0.12), Vector2(ic.x + isz * 0.28, y + isz * 0.14)]), accent, 4.5, true)
		else:
			LineIcons.draw(self, icon, ic, isz, accent, 2.0)
		if text != "":
			var fs := int(clampf(r * 0.26, 18, 30))
			var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs).x
			draw_string(_font, Vector2(c.x - w / 2.0, c.y + r * 0.58), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, accent)

## Ikat chizig'i: qisqa rangli bo'laklar (ko'k-feruza-oltin), sarlavha va kartalar chetida.
class Ikat extends Control:
	var vertical := false
	func _init(v := false) -> void:
		vertical = v
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var cols := [BLUE, TURQ, GOLD, Color.WHITE, GOLD, TURQ]
		var n := 18
		var L := size.y if vertical else size.x
		var t := size.x if vertical else size.y
		for i in n:
			var a := L * float(i) / n
			var b := L * float(i + 1) / n - 2.0
			# ikatning "titroq" cheti: bo'lak uchlari biroz qiyshiq
			var j := 3.0 * sin(i * 2.3)
			var col: Color = cols[i % cols.size()]
			var pts := PackedVector2Array()
			if vertical:
				pts = [Vector2(0, a + j), Vector2(t, a), Vector2(t, b), Vector2(0, b + j)]
			else:
				pts = [Vector2(a + j, 0), Vector2(b, 0), Vector2(b + j, t), Vector2(a, t)]
			draw_colored_polygon(pts, col)

## Katta tugma (bosh menyu): "pill" (asosiy, oltin) yoki "tile" (shisha kartochka: belgi + yozuv).
## Barmoq, sichqoncha va klaviatura/geympad (fokus) bilan ishlaydi; bosilganda yumshoq kichrayadi.
class BigBtn extends Button:
	var kind := "tile"
	var icon_k := "info"
	var title := ""
	var sub := ""
	var _ft: Font
	var _fs: Font
	var _hover := false
	func _init(k: String, ic: String, t: String, s := "", sz := Vector2(260, 156)) -> void:
		kind = k
		icon_k = ic
		title = t
		sub = s
		custom_minimum_size = sz
		flat = true
		focus_mode = Control.FOCUS_ALL
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		_ft = UI.title_font(800 if k == "pill" else 600)
		_fs = UI.body_font(700)
		mouse_entered.connect(func(): _hover = true; queue_redraw())
		mouse_exited.connect(func(): _hover = false; queue_redraw())
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		button_down.connect(func(): _press(true))
		button_up.connect(func(): _press(false))
	func _ready() -> void:
		pivot_offset = size / 2.0
		resized.connect(func(): pivot_offset = size / 2.0)
	func _press(v: bool) -> void:
		create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(self, "scale", Vector2.ONE * (0.95 if v else 1.0), 0.12)
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var lit := _hover or has_focus()
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(int(size.y / 2.0) if kind == "pill" else 30)
		sb.anti_aliasing = true
		sb.shadow_color = Color(0, 0, 0, 0.3)
		sb.shadow_size = 16
		sb.shadow_offset = Vector2(0, 6)
		if kind == "pill":
			sb.bg_color = GOLD.lightened(0.08) if lit else GOLD
		else:
			sb.bg_color = GLASS_HI if lit else GLASS
			sb.border_color = Color(GOLD, 0.9) if lit else LINE
			sb.set_border_width_all(3 if lit else 2)
		draw_style_box(sb, r)
		if kind == "pill":
			var ink := Color(0.06, 0.05, 0.02)
			var x := 64.0
			# sarlavha tugmaga sig'sin (o'ngdagi ikat tishlarigacha)
			var fs := 44
			while fs > 26 and _ft.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > size.x - x - 62.0 - 96.0:
				fs -= 2
			# o'yna belgisi (uchburchak) chapda
			var c := Vector2(x + 18, size.y / 2.0 - (12 if sub != "" else 0))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-14, -20), c + Vector2(22, 0), c + Vector2(-14, 20)]), ink)
			x += 62.0
			draw_string(_ft, Vector2(x, size.y / 2.0 + (4 if sub != "" else 16)), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
			if sub != "":
				draw_string(_fs, Vector2(x, size.y / 2.0 + 44), sub, HORIZONTAL_ALIGNMENT_LEFT, size.x - x - 40, 24, Color(ink, 0.72))
			# ikat tishlari o'ng chetda
			for i in 5:
				var px := size.x - 70 + i * 9.0
				draw_line(Vector2(px, size.y * 0.32), Vector2(px - 5, size.y * 0.68), Color(ink, 0.25 + 0.1 * (i % 2)), 4.0, true)
		else:
			var ic := Vector2(30 + 20, 38)
			LineIcons.draw(self, icon_k, ic, 40.0, GOLD if lit else WHITE, 1.8)
			# sarlavha kartochkaga sig'guncha kichrayadi (kesilmaydi)
			var tf := 28
			while tf > 18 and _ft.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, tf).x > size.x - 48.0:
				tf -= 1
			draw_string(_ft, Vector2(26, size.y - 46), title, HORIZONTAL_ALIGNMENT_LEFT, -1, tf, WHITE)
			if sub != "":
				draw_string(_fs, Vector2(26, size.y - 16), sub, HORIZONTAL_ALIGNMENT_LEFT, size.x - 40, 21, SUB)
