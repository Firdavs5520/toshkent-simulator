extends Control
const SpikeLog = preload("res://scripts/spike_log.gd")
## O'yin ekrani (v0.9.13, 2026-12-13). Uchta o'z uslubimiz, sozlamada tanlanadi (hud_style):
##   "tablo"     : metro tablosi. Qora taxta, sariq LED raqamlar, yumaloq burchakli kvadrat xarita.
##   "dasturxon" : dasturxon cheti. Pastda ingichka ikat tasma, Chorsu gumbazi shaklidagi doira xarita.
##   "minimal"   : deyarli ko'rinmas. Tepada kompas tasmasi, hamma narsa faqat kerak bo'lganda chiqadi.
## Tamoyillar (Firdavs 20:11, "biznikini ham shunaqa qil"): ekranning ~90% bo'sh; asosiy ma'lumot
## bitta burchakda xarita atrofida (pul, soat, ehtiyoj, qidiruv); pul faqat o'zgarganda ko'zga
## tashlanadi; qidiruv faqat bo'lganda; yumshoq harakat; matn o'rniga belgi (20:07); juft ovoz.
## Katta xarita (M): stol ustidagi eski qog'oz xarita (bukilgan burchaklar, choynak izi, qalam belgilari).
## Shriftlar: Unbounded (raqam, sarlavha), Manrope (matn), Barlow Condensed kursiv (qalam yozuvi). OFL.

const UI = preload("res://scripts/ui_kit.gd")
const LineIcons = preload("res://scripts/line_icons.gd")
const MiniMap = preload("res://scripts/minimap.gd")
const Lang = preload("res://scripts/lang.gd")
const Sound = preload("res://scripts/sound.gd")
const Glass = preload("res://scripts/glass.gd")

const WHITE := Color(0.97, 0.97, 0.95)
const GOLD := Color(0.96, 0.77, 0.34)
const GOLD_D := Color(0.72, 0.55, 0.2)
const LAPIS := Color(0.07, 0.16, 0.42)
const GLASS := Color(0.025, 0.05, 0.13, 0.64)
const BLUE := Color(0.48, 0.72, 1.0)
const GREEN := Color(0.4, 0.88, 0.55)
const RED := Color(0.95, 0.3, 0.26)
const MUTED := Color(0.75, 0.8, 0.9)
const BRICK := Color(0.66, 0.33, 0.22)
const DOME := Color(0.13, 0.5, 0.78)
const AMBER := Color(1.0, 0.78, 0.16)
const CALM := Color(1.0, 0.84, 0.6)    # xotirjam xato: iliq och sariq, qizil emas
const CREAM := Color(0.98, 0.94, 0.84)
const INKB := Color(0.3, 0.19, 0.1)
const PAPER := Color(0.95, 0.9, 0.78, 0.98)
const MAP_PX := 250.0
const STYLES := ["shisha", "tablo", "dasturxon", "minimal"]
const ICE := Color(0.62, 0.88, 1.0)   # gumbaz koshinidan olingan yengil urg'u (shisha uslubi)

const HudNeo = preload("res://scripts/hud_neo.gd")
var neo: Control = null   # "Tungi shahar" HUD (UI prototipi, v0.9.56); null = Ko'k lavha

## Joriy uslub (sozlamadagi "hud_style").
static var STYLE := "shisha"

## Uslub ranglari: bg fon, edge chegara, acc urg'u, txt matn, muted ikkinchi darajali matn.
static func P(k: String) -> Color:
	if STYLE == "shisha":
		match k:
			"bg": return Color(0, 0, 0, 0)
			"edge": return Color(1, 1, 1, 0)
			"acc": return ICE
			"txt": return WHITE
			"muted": return Color(1, 1, 1, 0.72)
	elif STYLE == "tablo":
		match k:
			"bg": return Color(0.012, 0.012, 0.018, 0.9)
			"edge": return AMBER
			"acc": return AMBER
			"txt": return Color(1.0, 0.88, 0.45)
			"muted": return Color(0.85, 0.7, 0.38)
	elif STYLE == "dasturxon":
		match k:
			"bg": return Color(0.3, 0.07, 0.07, 0.86)
			"edge": return GOLD
			"acc": return GOLD
			"txt": return CREAM
			"muted": return Color(0.93, 0.8, 0.66)
	else:
		match k:
			"bg": return Color(0, 0, 0, 0)
			"edge": return Color(1, 1, 1, 0.55)
			"acc": return GOLD
			"txt": return WHITE
			"muted": return Color(0.88, 0.88, 0.86)
	return WHITE

static func font(k: String) -> Font:
	if STYLE == "shisha":
		# toza va yengil: hammasi Manrope (raqamlar ham)
		return UI.body_font(800 if k in ["title", "bold"] else (700 if k in ["num", "semi"] else 600))
	return UI.hud_font(k)

static var _pencil: Font = null
## Qalam yozuvi shrifti (qog'oz xaritadagi belgilar uchun).
static func pencil_font() -> Font:
	if _pencil == null:
		_pencil = load("res://assets/fonts/BarlowCondensed-700i.ttf")
	return _pencil

## Soyali matn (har qanday fon ustida o'qiladi).
static func lbl(text: String, size: int, k := "body", color := WHITE, outline := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(k))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.38) if STYLE == "shisha" else Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 1 if STYLE == "shisha" else 2)
	if outline > 0:
		l.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.06, 0.9))
		l.add_theme_constant_override("outline_size", outline)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## Qog'oz ustidagi matn (soyasiz, siyoh rangi).
static func plbl(text: String, size: int, k := "semi", color := INKB) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(k))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func rich(size: int, k := "semi", outline := 0, color := WHITE, shadow := true) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.add_theme_font_override("normal_font", font(k))
	r.add_theme_font_override("bold_font", UI.hud_font("bold"))
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_color_override("default_color", color)
	if shadow:
		r.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
		r.add_theme_constant_override("shadow_offset_y", 2)
	if outline > 0:
		r.add_theme_color_override("font_outline_color", Color(0.01, 0.02, 0.06, 0.9))
		r.add_theme_constant_override("outline_size", outline)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

## Panel joriy uslubda: tablo = qora LED taxta (chiziqlar, parchinlar), dasturxon = to'q qizil mato
## va oltin girih, minimal = fon yo'q. col berilsa (alpha >= 0) shu fon ishlatiladi.
static func glass(pad := Vector4(16, 12, 16, 12), col := Color(0, 0, 0, -1), girih := true) -> PanelContainer:
	if STYLE == "shisha":
		return FrostPanel.new(pad, Color(0.047, 0.07, 0.1, 0.4) if col.a < 0.0 else col, 24.0, 14.0)
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = P("bg") if col.a < 0.0 else col
	s.content_margin_left = pad.x
	s.content_margin_top = pad.y
	s.content_margin_right = pad.z
	s.content_margin_bottom = pad.w
	if STYLE == "tablo":
		s.set_corner_radius_all(4)
		s.border_color = Color(AMBER, 0.7)
		s.set_border_width_all(2)
		s.shadow_color = Color(0, 0, 0, 0.35)
		s.shadow_size = 5
	elif STYLE == "dasturxon":
		s.set_corner_radius_all(14)
		s.corner_detail = 6
		s.border_color = Color(GOLD, 0.65)
		s.set_border_width_all(1)
		s.border_width_bottom = 3
		s.shadow_color = Color(0, 0, 0, 0.3)
		s.shadow_size = 6
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if STYLE == "tablo":
		p.draw.connect(func(): _scan(p))
	elif STYLE == "dasturxon" and girih:
		p.draw.connect(func(): UI.girih_star(p, Vector2(11, 11), 5.5, GOLD))
	return p

## LED tablo chiziqlari va burchak parchinlari.
static func _scan(ci: Control) -> void:
	var y := 4.0
	while y < ci.size.y - 3.0:
		ci.draw_line(Vector2(4, y), Vector2(ci.size.x - 4, y), Color(1, 0.8, 0.2, 0.035), 1.0)
		y += 3.0
	for pt in [Vector2(7, 7), Vector2(ci.size.x - 7, 7), Vector2(7, ci.size.y - 7), Vector2(ci.size.x - 7, ci.size.y - 7)]:
		ci.draw_circle(pt, 1.7, Color(AMBER, 0.5))

## Qog'oz karta (katta xarita yon paneli, joy kartasi).
static func paper(pad := Vector4(18, 14, 18, 14)) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = PAPER
	s.set_corner_radius_all(3)
	s.border_color = Color(INKB, 0.3)
	s.set_border_width_all(1)
	s.content_margin_left = pad.x
	s.content_margin_top = pad.y
	s.content_margin_right = pad.z
	s.content_margin_bottom = pad.w
	s.shadow_color = Color(0, 0, 0, 0.4)
	s.shadow_size = 10
	s.shadow_offset = Vector2(4, 6)
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

# ------------------------------------------------------------------ chizilgan qismlar

## Muzli shisha: orqadagi dunyo xiralashadi (ekran nusxasining mip darajalari, bitta nusxa hamma panellarga),
## ustiga yengil to'q rang; ramka yo'q, chetlari silliq so'nadi (yumaloq to'rtburchak yoki doira).
class Frost extends Control:
	static var _sh: Shader = null
	var mat: ShaderMaterial
	func _init(circle := false, radius := 20.0, soft := 12.0, tint := Color(0.05, 0.07, 0.1, 0.32), lod := 3.3) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _sh == null:
			_sh = Shader.new()
			# OpenGL (Compatibility) rejimida ekran nusxasi yo'q: oddiy shaffof shisha
			# v0.9.51: ekran nusxasi har kadr kompyuterni qotirardi: hamma rejimda oddiy shaffof rang
			_sh.code = FROST_SHADER.replace("uniform sampler2D scr : hint_screen_texture, filter_linear_mipmap;", "uniform sampler2D scr : hint_default_black;")
		mat = ShaderMaterial.new()
		mat.shader = _sh
		mat.set_shader_parameter("circle", 1.0 if circle else 0.0)
		mat.set_shader_parameter("radius", radius)
		mat.set_shader_parameter("soft", soft)
		mat.set_shader_parameter("tint", tint)
		mat.set_shader_parameter("lod", lod)
		mat.set_shader_parameter("plain", 1.0)
		material = mat
		resized.connect(func(): mat.set_shader_parameter("size", size))
		show_behind_parent = false
	func _draw() -> void:
		mat.set_shader_parameter("size", size)
		draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)

## Muzli shisha panel: panelning o'z foni shu shader bilan chiziladi (bolalari oddiy), chetlari so'nadi.
class FrostPanel extends PanelContainer:
	## Ko'k lavha uslubi (Firdavs 10:43): hamma panel ko'k emal plastinka bo'lib chiziladi, shadersiz.
	static var lavha := true
	var mat: ShaderMaterial
	var _line: StyleBoxFlat
	func _init(pad := Vector4(16, 12, 16, 12), tint := Color(0.047, 0.07, 0.1, 0.4), radius := 999.0, soft := 14.0) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if lavha:
			add_theme_stylebox_override("panel", Plate.box(pad + Vector4(4, 2, 4, 2)))
			_line = Plate.line_box()
			return
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color.WHITE
		sb.content_margin_left = pad.x
		sb.content_margin_top = pad.y
		sb.content_margin_right = pad.z
		sb.content_margin_bottom = pad.w
		add_theme_stylebox_override("panel", sb)
		var f := Frost.new(false, radius, soft, tint)
		mat = f.mat
		f.free()
		material = mat
		resized.connect(func(): mat.set_shader_parameter("size", size))
	func _draw() -> void:
		if _line != null:
			draw_style_box(_line, Rect2(Vector2.ZERO, size).grow(-4.0))

## Ko'k lavha: Toshkent ko'cha lavhasi kabi ko'k emal plastinka (oq ichki chiziq, burchakda parchinlar).
## Bilinar-bilinmas shaffof (alpha 0.9), blur va shader yo'q: bitta StyleBox + bir nechta doira, faqat o'lcham o'zgarganda chiziladi.
const COB := Color(0.114, 0.31, 0.612)
const COB_D := Color(0.075, 0.22, 0.46)
const ENAMEL := Color(0.957, 0.945, 0.91)
const LRED := Color(0.847, 0.192, 0.169)
const LYEL := Color(1.0, 0.824, 0.247)
class Plate extends PanelContainer:
	static var alpha := 0.92
	static var wx := 0        # 0 quruq, 1 yomg'ir (lavhada tomchilar, 18), 2 qor (tepada qor chizig'i, 19)
	var white := false
	var rivets := 4
	var inner := true
	var _sb: StyleBoxFlat
	var _ln: StyleBoxFlat
	static func box(pad := Vector4(16, 10, 16, 10), w := false, r := 9) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(ENAMEL if w else COB, alpha if not w else minf(1.0, alpha + 0.05))
		sb.set_corner_radius_all(r)
		sb.content_margin_left = pad.x
		sb.content_margin_top = pad.y
		sb.content_margin_right = pad.z
		sb.content_margin_bottom = pad.w
		sb.shadow_color = Color(0, 0, 0, 0.26)
		sb.shadow_size = 8
		sb.shadow_offset = Vector2(0, 4)
		sb.anti_aliasing = true
		return sb
	static func line_box(w := false, r := 6) -> StyleBoxFlat:
		var ln := StyleBoxFlat.new()
		ln.draw_center = false
		ln.set_border_width_all(2)
		ln.border_color = Color(COB, 0.85) if w else Color(ENAMEL, 0.92)
		ln.set_corner_radius_all(r)
		ln.anti_aliasing = true
		return ln
	func _init(pad := Vector4(16, 10, 16, 10), w := false, riv := 4) -> void:
		white = w
		rivets = riv
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sb = box(pad, w)
		_ln = line_box(w)
		add_theme_stylebox_override("panel", _sb)
	var _shine := -1.0
	func _notification(what: int) -> void:
		if what == NOTIFICATION_VISIBILITY_CHANGED and is_visible_in_tree() and size.x > 40.0:
			_shine = 0.0   # 6: paydo bo'lganda emal ustidan bir marta yorug' o'tadi
			set_process(true)
	func _ready() -> void:
		set_process(false)
	func _process(delta: float) -> void:
		_shine += delta / 0.7
		if _shine >= 1.0:
			_shine = -1.0
			set_process(false)
		queue_redraw()
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if _shine >= 0.0:
			var x := lerpf(-60.0, size.x + 60.0, _shine)
			var a := 0.16 * sin(PI * _shine)
			draw_colored_polygon(PackedVector2Array([Vector2(x, 3), Vector2(x + 26, 3), Vector2(x - 4, size.y - 3), Vector2(x - 30, size.y - 3)]), Color(1, 1, 1, a))
		if wx == 1 and size.x > 60.0:
			var hs := absi(hash(int(size.x) * 31 + int(size.y)))
			for i in 3:
				var q := Vector2(18.0 + float((hs >> (i * 5)) % 97) / 97.0 * (size.x - 36.0), 8.0 + float((hs >> (i * 7 + 3)) % 89) / 89.0 * (size.y - 16.0))
				draw_circle(q, 2.4, Color(1, 1, 1, 0.16))
				draw_circle(q + Vector2(-0.7, -0.7), 0.9, Color(1, 1, 1, 0.45))
		elif wx == 2 and size.x > 60.0:
			var sb2 := StyleBoxFlat.new()
			sb2.bg_color = Color(0.97, 0.98, 1.0, 0.92)
			sb2.set_corner_radius_all(3)
			draw_style_box(sb2, Rect2(Vector2(6, -3), Vector2(size.x - 12, 5)))
		# yengil yaltiroq: tepada ingichka och chiziq
		draw_line(Vector2(10, 1.5), Vector2(size.x - 10, 1.5), Color(1, 1, 1, 0.22), 1.0, true)
		if inner:
			draw_style_box(_ln, r.grow(-5.0))
		if rivets > 0 and size.x > 60.0:
			var pts := [Vector2(10, 10), Vector2(size.x - 10, 10), Vector2(10, size.y - 10), Vector2(size.x - 10, size.y - 10)]
			if rivets == 2:
				pts = [Vector2(10, size.y * 0.5), Vector2(size.x - 10, size.y * 0.5)]
			for q in pts:
				draw_circle(q, 2.8, Color(0.36, 0.4, 0.47))
				draw_circle(q - Vector2(0.6, 0.6), 1.8, Color(0.82, 0.85, 0.9))

## Vazifa belgisi: muzli ko'k doira, ichida to'q bayroqcha.
class IceDot extends Control:
	var kind := "flag"
	func _init(k := "flag", px := 28.0) -> void:
		kind = k
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(px, px)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) * 0.5
		var ac := LYEL if FrostPanel.lavha else ICE
		draw_circle(c, r + 4.0, Color(ac, 0.18))
		draw_circle(c, r, ac)
		LineIcons.draw(self, kind, c, r * 1.15, Color(0.05, 0.13, 0.19), 2.2)

## Dumaloq belgili tugma (katta xarita, shisha): nomi faqat sichqoncha ustida (tooltip).
class RoundBtn extends Button:
	var kind := "pin"
	func _init(k := "pin", tip := "", toggle := false) -> void:
		kind = k
		tooltip_text = tip
		toggle_mode = toggle
		flat = true
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(48, 48)
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		toggled.connect(func(_b): queue_redraw())
	func _draw() -> void:
		var c := size / 2.0
		var on := button_pressed or not toggle_mode
		var hv := is_hovered()
		for i in 3:
			draw_circle(c, 24.0 - i * 1.5, Color(0.047, 0.07, 0.1, 0.16))
		if toggle_mode and button_pressed:
			draw_circle(c, 22.0, Color(1, 1, 1, 0.16))
		if hv:
			draw_circle(c, 22.0, Color(1, 1, 1, 0.12))
		LineIcons.draw(self, kind, c, 20.0, Color(1, 1, 1, 1.0 if on else 0.5), 1.7)

## Xabar taymer chizig'i (3 soniya).
class TimerLine extends Control:
	var t := 1.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		draw_line(Vector2(0, size.y * 0.5), Vector2(size.x, size.y * 0.5), Color(1, 1, 1, 0.18), 2.0, true)
		draw_line(Vector2(0, size.y * 0.5), Vector2(size.x * clampf(t, 0.0, 1.0), size.y * 0.5), Color(1, 1, 1, 0.7), 2.0, true)

## Belgi (o'z to'plamimiz, UI.draw_icon).
class Icon extends Control:
	var kind := "info"
	var col := Color.WHITE
	func _init(k := "info", c := Color.WHITE, px := 24.0) -> void:
		kind = k
		col = c
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(px, px)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line = line_default
	static var line_default := false
	var line := false
	func _draw() -> void:
		if line:
			LineIcons.draw(self, kind, size / 2.0, minf(size.x, size.y), col, 1.7)
		else:
			UI.draw_icon(self, kind, size / 2.0, minf(size.x, size.y) * 0.92, col)

## Belgili tugma (katta xarita): nomi faqat sichqoncha ustida (tooltip).
class IconBtn extends Button:
	var kind := "pin"
	var ink := INKB
	var cross := false
	func _init(k := "pin", tip := "", toggle := false) -> void:
		kind = k
		tooltip_text = tip
		toggle_mode = toggle
		flat = true
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(48, 48)
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		toggled.connect(func(_b): queue_redraw())
	func _draw() -> void:
		var c := size / 2.0
		var on := button_pressed if toggle_mode else is_hovered()
		var a := 1.0 if (on or not toggle_mode) else 0.45
		draw_circle(c, 21.0, Color(ink, 0.16 if on else 0.05))
		draw_arc(c, 21.0, 0, TAU, 32, Color(ink, 0.8 if on else 0.35), 1.5, true)
		match kind:
			"metro":
				draw_circle(c, 11.0, Color(0.12, 0.35, 0.8, a))
				var f := UI.hud_font("title")
				var w := f.get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
				draw_string(f, c + Vector2(-w * 0.5, 5), "M", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, CREAM)
			"dist":
				UI.girih_star(self, c, 12.0, Color(ink, a))
			_:
				UI.draw_icon(self, kind, c, 24.0, Color(ink, a))
		if cross:
			draw_line(c + Vector2(-11, -11), c + Vector2(11, 11), RED, 2.5, true)

## Xarita niqobi: tablo uslubida yumaloq burchakli kvadrat, boshqalarida doira.
class MapMask extends Control:
	var shape := "circle"
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	func _draw() -> void:
		if shape == "square":
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color.WHITE
			sb.set_corner_radius_all(24)
			sb.corner_detail = 8
			draw_style_box(sb, Rect2(Vector2.ZERO, size))
		else:
			draw_circle(size / 2.0, minf(size.x, size.y) * 0.5, Color.WHITE)

## Xarita ramkasi. "tablo": qora ramka, sariq ichki chiziq, chetda "Sh" yorlig'i.
## "dome": Chorsu gumbazi (g'isht halqa, ko'k koshin halqa, oq qovurg'alar, oltin chiziq).
## "ring": ingichka oq halqa. Hammasida o'yinchi strelkasi va ko'rish konusi.
class MapFrame extends Control:
	var rot := 0.0
	var wanted := 0
	var kind := "tablo"
	var acc := GOLD
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) * 0.5
		var flash := wanted > 0 and fmod(Time.get_ticks_msec() / 300.0, 2.0) < 1.0
		var nd := Vector2(cos(rot - PI / 2.0), sin(rot - PI / 2.0))
		var f := UI.hud_font("title")
		if kind == "none":
			# ramkasiz: shimol tomonda kichik "Sh", markazda oq o'q (mashina qayerga qarasa, o'q tepaga)
			var bf := UI.body_font(800)
			var np0 := c + nd * (r * MiniMap.VIS + 4.0)
			var w0 := bf.get_string_size("Sh", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string(bf, np0 + Vector2(-w0 * 0.5, 5), "Sh", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.78))
			if wanted > 0:
				draw_circle(c, 26.0, Color(RED if flash else BLUE, 0.18))
			MiniMap.arrow(self, c, Vector2(0, -1), 1.0)
			return
		elif kind == "tablo":
			var sb := StyleBoxFlat.new()
			sb.draw_center = false
			sb.set_corner_radius_all(24)
			sb.corner_detail = 8
			sb.border_color = Color(0.015, 0.015, 0.02, 0.96)
			sb.set_border_width_all(9)
			draw_style_box(sb, Rect2(Vector2.ZERO, size))
			var sb2 := StyleBoxFlat.new()
			sb2.draw_center = false
			sb2.set_corner_radius_all(16)
			sb2.border_color = (RED if flash else BLUE) if wanted > 0 else AMBER
			sb2.set_border_width_all(2)
			draw_style_box(sb2, Rect2(Vector2(9, 9), size - Vector2(18, 18)))
			# to'rt tomon belgilari kvadrat chetida
			for i in 4:
				var a := rot - PI / 2.0 + float(i) * PI / 2.0
				var d := Vector2(cos(a), sin(a))
				var t := (r - 4.5) / maxf(absf(d.x), absf(d.y))
				var p := c + d * t
				if i == 0:
					draw_rect(Rect2(p - Vector2(15, 11), Vector2(30, 22)), Color(0.015, 0.015, 0.02))
					draw_rect(Rect2(p - Vector2(15, 11), Vector2(30, 22)), AMBER, false, 1.5)
					var w := f.get_string_size("Sh", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
					draw_string(f, p + Vector2(-w * 0.5, 5), "Sh", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, AMBER)
				else:
					draw_circle(p, 2.5, Color(AMBER, 0.7))
		elif kind == "dome":
			draw_arc(c, r - 1.0, 0, TAU, 72, Color(0, 0, 0, 0.5), 3.0, true)
			var bc := ((RED if flash else BLUE) if wanted > 0 else BRICK)
			draw_arc(c, r - 5.5, 0, TAU, 72, bc, 8.0, true)
			for i in 40:   # g'isht choklari
				var a := float(i) * TAU / 40.0 + (0.05 if i % 2 == 0 else 0.0)
				var d := Vector2(cos(a), sin(a))
				draw_line(c + d * (r - 9.5), c + d * (r - 1.5), Color(0.25, 0.1, 0.06, 0.6), 1.0)
			draw_arc(c, r - 16.0, 0, TAU, 72, DOME, 12.0, true)
			for i in 32:   # gumbaz qovurg'alari
				var a := rot + float(i) * TAU / 32.0
				var d := Vector2(cos(a), sin(a))
				draw_line(c + d * (r - 21.5), c + d * (r - 10.5), Color(1, 1, 1, 0.75), 1.4, true)
			draw_arc(c, r - 23.0, 0, TAU, 72, GOLD, 1.5, true)
			var np := c + nd * (r - 15.0)
			draw_circle(np, 14.0, BRICK)
			draw_arc(np, 14.0, 0, TAU, 24, GOLD, 1.6, true)
			var w2 := f.get_string_size("Sh", HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string(f, np + Vector2(-w2 * 0.5, 4.5), "Sh", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, CREAM)
		else:
			draw_arc(c, r - 2.0, 0, TAU, 72, Color(0, 0, 0, 0.35), 4.0, true)
			draw_arc(c, r - 2.0, 0, TAU, 72, (RED if flash else BLUE) if wanted > 0 else Color(1, 1, 1, 0.55), 1.5, true)
			var np2 := c + nd * (r - 12.0)
			var tri := PackedVector2Array([np2 + nd * 7.0, np2 + nd.orthogonal() * 5.0 - nd * 3.0, np2 - nd.orthogonal() * 5.0 - nd * 3.0])
			draw_colored_polygon(tri, WHITE)
		# o'yinchi: ko'rish konusi va strelka (doim tepaga)
		var cone := PackedVector2Array([c])
		for i in 9:
			var a := -PI / 2.0 - 0.42 + 0.84 * float(i) / 8.0
			cone.append(c + Vector2(cos(a), sin(a)) * 52.0)
		draw_colored_polygon(cone, Color(acc, 0.16))
		var arrow := PackedVector2Array([c + Vector2(0, -11), c + Vector2(8, 8), c + Vector2(0, 4), c + Vector2(-8, 8)])
		draw_colored_polygon(arrow, acc)
		arrow.append(arrow[0])
		draw_polyline(arrow, Color(0.02, 0.04, 0.1), 1.6, true)

## Ehtiyoj belgisi (yurak = sog'liq, yostiq = uyqu, piyola = ochlik): faqat kam bo'lganda chiqadi.
class Need extends Control:
	var kind := "heart"
	var v := 1.0
	var bg := Color(0.03, 0.06, 0.15, 0.82)
	var acc := GOLD
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(44, 44)
	var line := false
	func _draw() -> void:
		var c := size / 2.0
		var low := v <= 0.15
		var col := (RED if fmod(Time.get_ticks_msec() / 280.0, 2.0) < 1.0 else acc) if low else acc
		if line:
			# halqasiz: qorong'i yumshoq dog' ustida belgi; piyolada choy darajasi, boshqalarida xiralik
			for i in 5:
				draw_circle(c, 22.0 - i * 3.0, Color(0.04, 0.06, 0.09, 0.09))
			var ic := WHITE if not low else col
			if kind == "piyola":
				LineIcons.piyola(self, c, 30.0, v, ic)
			else:
				LineIcons.draw(self, {"pillow": "moon"}.get(kind, kind), c, 26.0, Color(ic, 0.55 + 0.45 * clampf(v / 0.35, 0.0, 1.0)), 1.8)
			return
		if bg.a > 0.01:
			draw_circle(c, 20.0, bg)
		draw_arc(c, 18.0, -PI / 2.0, -PI / 2.0 + TAU, 40, Color(1, 1, 1, 0.14), 3.0, true)
		draw_arc(c, 18.0, -PI / 2.0, -PI / 2.0 + TAU * clampf(v, 0.0, 1.0), 40, col, 3.0, true)
		UI.draw_icon(self, kind, c, 20.0, WHITE if not low else col)

## Mahalla obro'si: 5 nuqta (shisha maslahati 93). Manfiy obro' = qizil halqalar.
class RepDots extends Control:
	const STEPS := [0, 8, 20, 35, 55]
	var rep := 0
	var pulse := 0.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(60, 22)
	static func level(r: int) -> int:
		var n := 0
		for t in STEPS:
			if r >= t:
				n += 1
		return n
	func _draw() -> void:
		var n := level(rep)
		var y := size.y * 0.5
		for i in 5:
			var c := Vector2(5.0 + i * 12.0, y)
			if rep < 0:
				draw_arc(c, 3.6, 0, TAU, 16, Color(RED, 0.8), 1.2, true)
			elif i < n:
				var r := 3.6 + (2.0 * pulse if i == n - 1 else 0.0)
				draw_circle(c, r, Color(ICE, 0.95))
			else:
				draw_arc(c, 3.6, 0, TAU, 16, Color(1, 1, 1, 0.35), 1.2, true)

## Mashina shikastlanish siluyeti (shisha maslahati 51): yuqoridan ko'rinish, zarba tushgan tomon yonadi.
## Zarbadan keyin 3 s ko'rinadi; sog'lig'i 60% dan past bo'lsa xira holda turadi.
class DamageSil extends Control:
	var hp := 100.0
	var zone := ""          # front / rear / left / right
	var flash := 0.0
	var flat := false
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(70, 120)
	func _col(z: String) -> Color:
		var base := Color(1, 1, 1, 0.75)
		if hp < 60.0:
			base = Color(1.0, 0.72, 0.3, 0.85)
		if hp < 30.0:
			base = Color(1.0, 0.36, 0.36, 0.9)
		if z == zone and flash > 0.0:
			var k := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 90.0)
			return Color(1.0, 0.36, 0.36, 0.6 + 0.4 * k)
		return base
	func _draw() -> void:
		var c := size / 2.0
		for i in 5:
			draw_circle(c, 52.0 - i * 6.0, Color(0.04, 0.06, 0.09, 0.07))
		var w := 30.0
		var h := 64.0
		var r := Rect2(c - Vector2(w, h) / 2.0, Vector2(w, h))
		var lw := 1.6
		# kuzov: old, orqa va yon chiziqlar alohida rangda
		var tl := r.position
		var tr := r.position + Vector2(w, 0)
		var bl := r.position + Vector2(0, h)
		var br := r.position + Vector2(w, h)
		draw_polyline(PackedVector2Array([tl + Vector2(5, 0), tr - Vector2(5, 0)]), _col("front"), lw, true)
		draw_polyline(PackedVector2Array([bl + Vector2(5, 0), br - Vector2(5, 0)]), _col("rear"), lw, true)
		draw_polyline(PackedVector2Array([tl + Vector2(5, 0), tl + Vector2(0, 6), bl - Vector2(0, 6), bl + Vector2(5, 0)]), _col("left"), lw, true)
		draw_polyline(PackedVector2Array([tr - Vector2(5, 0), tr + Vector2(0, 6), br - Vector2(0, 6), br - Vector2(5, 0)]), _col("right"), lw, true)
		# salon va oynalar
		var cab := Rect2(c + Vector2(-w * 0.36, -h * 0.2), Vector2(w * 0.72, h * 0.44))
		draw_rect(cab, Color(1, 1, 1, 0.35), false, 1.0)
		draw_line(cab.position + Vector2(0, 6), cab.position + Vector2(cab.size.x, 6), Color(1, 1, 1, 0.25), 1.0)
		# g'ildiraklar; teshik shina qizil
		for p in [Vector2(-1, -0.3), Vector2(1, -0.3), Vector2(-1, 0.32), Vector2(1, 0.32)]:
			var wc := c + Vector2(p.x * (w / 2.0 + 2.5), p.y * h)
			draw_rect(Rect2(wc - Vector2(2.5, 6), Vector2(5, 12)), Color(1.0, 0.36, 0.36, 0.9) if flat and p.y > 0 and p.x > 0 else Color(1, 1, 1, 0.55), true)
		# sog'liq foizi pastda, ingichka
		var f: Font = UI._font("res://assets/fonts/Manrope.ttf", 500, 0)
		var t := "%d%%" % int(round(hp))
		var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(f, Vector2(c.x - tw / 2.0, size.y - 2.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, _col(""))

## Spidometr. kind "tablo": metro tablosi (40 ta LED ustun, katta sariq raqam, cheklov, uzatma, benzin).
## Boshqalari: yarim doira, har 20 km/soatda teleminora shaklidagi belgi.
class Speedo extends Control:
	var kmh := 0.0
	var limit := 70
	var fuel := 1.0
	var gear := 1
	var dmg := false
	var flat := false
	var kind := "tablo"
	var bg := Color(0.025, 0.05, 0.13, 0.6)
	var acc := GOLD
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _sign(lc: Vector2, rad: float, nf: Font) -> void:
		draw_circle(lc, rad, WHITE)
		draw_arc(lc, rad - 2.0, 0, TAU, 32, Color(0.85, 0.1, 0.1), rad * 0.2, true)
		var lt := str(limit)
		var fs := int(rad * 0.75)
		var lw := nf.get_string_size(lt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(nf, lc + Vector2(-lw * 0.5, fs * 0.38), lt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.05, 0.05, 0.08))
	func _draw() -> void:
		var nf := UI.hud_font("num")
		var vmax := 200.0
		if kind == "shisha":
			# ramkasiz: katta yengil raqam, ostida mayda belgilar (cheklov, uzatma, benzin)
			var lf := UI.body_font(300)
			var bf := UI.body_font(800)
			var sf := UI.body_font(700)
			var rx := size.x - 56.0
			var by := size.y - 56.0
			var txt0 := str(int(round(kmh)))
			var over0 := kmh > float(limit) + 2.0
			var u0 := "km/soat"
			var uw0 := sf.get_string_size(u0, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			var w0 := lf.get_string_size(txt0, HORIZONTAL_ALIGNMENT_LEFT, -1, 108).x
			var base := by - 46.0
			var nx := rx - uw0 - 8.0 - w0
			draw_string(lf, Vector2(nx, base + 2.0), txt0, HORIZONTAL_ALIGNMENT_LEFT, -1, 108, Color(0, 0, 0, 0.16))
			draw_string(lf, Vector2(nx, base), txt0, HORIZONTAL_ALIGNMENT_LEFT, -1, 108, WHITE)
			draw_string(sf, Vector2(rx - uw0, base - 8.0), u0, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.66))
			# pastki qator: o'ngdan chapga: benzin chizig'i, belgi, uzatma, cheklov belgisi
			var ry := by - 14.0
			var fcol := Color(1, 0.5, 0.45) if fuel < 0.15 else WHITE
			if fuel < 0.15:
				# yoqilg'i kam (55-maslahat): belgi sekin miltillaydi
				fcol.a = 0.45 + 0.55 * absf(sin(float(Time.get_ticks_msec()) * 0.004))
			draw_line(Vector2(rx - 52.0, ry), Vector2(rx, ry), Color(1, 1, 1, 0.22), 4.0, true)
			draw_line(Vector2(rx - 52.0, ry), Vector2(rx - 52.0 + 52.0 * clampf(fuel, 0.0, 1.0), ry), fcol, 4.0, true)
			LineIcons.draw(self, "fuel", Vector2(rx - 68.0, ry), 18.0, fcol, 1.7)
			var gt0 := str(gear) if gear > 0 else "R"
			var gw := bf.get_string_size(gt0, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			draw_string(bf, Vector2(rx - 100.0 - gw * 0.5, ry + 6.5), gt0, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, WHITE)
			var lc0 := Vector2(rx - 134.0, ry)
			if over0:
				draw_circle(lc0, 22.0, Color(0.9, 0.28, 0.3, 0.25))
			draw_circle(lc0, 16.0, Color(0.9, 0.28, 0.3) if over0 else Color(1, 1, 1, 0.92))
			var lt0 := str(limit)
			var lw0 := bf.get_string_size(lt0, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string(bf, lc0 + Vector2(-lw0 * 0.5, 4.5), lt0, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, WHITE if over0 else Color(0.07, 0.09, 0.11))
			var ix0 := rx - 170.0
			if dmg:
				LineIcons.draw(self, "wrench", Vector2(ix0, ry), 18.0, Color(1, 0.5, 0.45), 1.8)
				ix0 -= 28.0
			if flat:
				UI.draw_icon(self, "tyre", Vector2(ix0, ry), 18.0, Color(1, 0.5, 0.45))
			return
		if kind == "tablo":
			var b := Rect2(Vector2(size.x - 340.0, size.y - 156.0), Vector2(340, 156))
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.012, 0.012, 0.018, 0.9)
			sb.set_corner_radius_all(4)
			sb.border_color = Color(AMBER, 0.7)
			sb.set_border_width_all(2)
			draw_style_box(sb, b)
			var y := b.position.y + 4.0
			while y < b.end.y - 3.0:
				draw_line(Vector2(b.position.x + 4, y), Vector2(b.end.x - 4, y), Color(1, 0.8, 0.2, 0.035), 1.0)
				y += 3.0
			# LED qatori: har ustun 5 km/soat
			var x0 := b.position.x + 18.0
			var y0 := b.position.y + 16.0
			var lit := int(clampf(kmh / vmax, 0.0, 1.0) * 40.0 + 0.5)
			for i in 40:
				var over := float(i) * 5.0 >= float(limit)
				var on := i < lit
				var col := (RED if over else AMBER) if on else Color(AMBER, 0.09)
				var hh := 20.0 if i % 10 != 0 else 24.0
				draw_rect(Rect2(x0 + float(i) * 7.6, y0 + 24.0 - hh, 5.4, hh), col)
			# katta raqam
			var txt := str(int(round(kmh)))
			var col2 := RED if kmh > float(limit) + 2.0 else AMBER
			var w := nf.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x
			draw_string(nf, Vector2(b.end.x - 22.0 - w, b.position.y + 112.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 64, col2)
			var bf := UI.hud_font("semi")
			var u := "km/soat"
			var uw := bf.get_string_size(u, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string(bf, Vector2(b.end.x - 22.0 - uw, b.position.y + 132.0), u, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(AMBER, 0.6))
			_sign(Vector2(b.position.x + 44.0, b.position.y + 82.0), 24.0, nf)
			# uzatma
			var gr := Rect2(Vector2(b.position.x + 82.0, b.position.y + 60.0), Vector2(38, 44))
			draw_rect(gr, Color(AMBER, 0.08))
			draw_rect(gr, Color(AMBER, 0.6), false, 1.5)
			var gt := str(gear) if gear > 0 else "R"
			var gw := nf.get_string_size(gt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
			draw_string(nf, gr.position + Vector2(19.0 - gw * 0.5, 32.0), gt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, AMBER)
			# benzin: belgi va 10 bo'lak
			var fy := b.end.y - 26.0
			UI.draw_icon(self, "fuel", Vector2(b.position.x + 28.0, fy + 4.0), 18.0, RED if fuel < 0.15 else AMBER)
			for i in 10:
				var on2 := float(i) < fuel * 10.0
				draw_rect(Rect2(b.position.x + 44.0 + float(i) * 13.0, fy, 10, 9), (RED if fuel < 0.15 else AMBER) if on2 else Color(AMBER, 0.1))
			var ix := b.position.x + 186.0
			if dmg:
				UI.draw_icon(self, "wrench", Vector2(ix, fy + 4.0), 20.0, RED)
				ix += 28.0
			if flat:
				UI.draw_icon(self, "tyre", Vector2(ix, fy + 4.0), 20.0, RED)
			return
		var c := Vector2(size.x * 0.5, size.y - 26.0)
		var r := 118.0
		if bg.a > 0.01:
			var bgp := PackedVector2Array()
			for i in 33:
				var a := PI + PI * float(i) / 32.0
				bgp.append(c + Vector2(cos(a), sin(a)) * (r + 14.0))
			for i in 33:
				var a := TAU - PI * float(i) / 32.0
				bgp.append(c + Vector2(cos(a), sin(a)) * (r - 34.0))
			draw_colored_polygon(bgp, bg)
			draw_arc(c, r + 14.0, PI, TAU, 48, Color(acc, 0.5), 1.0, true)
		for k in 21:
			var sp := float(k) * 10.0
			var a := PI + PI * sp / vmax
			var d := Vector2(cos(a), sin(a))
			var tc := Color(RED, 0.8) if sp > float(limit) else Color(1, 1, 1, 0.75)
			if k % 2 == 0:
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
			draw_arc(c, r + 8.0, PI, PI + PI * minf(v, lim_a), 48, acc, 4.0, true)
		if v > lim_a:
			draw_arc(c, r + 8.0, PI + PI * lim_a, PI + PI * v, 24, RED, 4.0, true)
		var na := PI + PI * v
		draw_circle(c + Vector2(cos(na), sin(na)) * (r + 8.0), 5.0, WHITE)
		var txt2 := str(int(round(kmh)))
		var cc := RED if kmh > float(limit) + 2.0 else WHITE
		var w3 := nf.get_string_size(txt2, HORIZONTAL_ALIGNMENT_LEFT, -1, 50).x
		draw_string(nf, c + Vector2(-w3 * 0.5, -14), txt2, HORIZONTAL_ALIGNMENT_LEFT, -1, 50, cc)
		_sign(c + Vector2(r + 26.0, -r + 6.0), 19.0, nf)
		var bw := 110.0
		var bx := c.x - bw * 0.5
		var by := c.y + 14.0
		UI.draw_icon(self, "fuel", Vector2(bx - 14.0, by + 2.0), 14.0, RED if fuel < 0.15 else acc)
		draw_rect(Rect2(bx, by, bw, 4), Color(1, 1, 1, 0.15))
		draw_rect(Rect2(bx, by, bw * clampf(fuel, 0.0, 1.0), 4), RED if fuel < 0.15 else acc)
		var gc := c + Vector2(62.0, -34.0)
		draw_circle(gc, 13.0, Color(0.03, 0.06, 0.15, 0.9))
		draw_arc(gc, 13.0, 0, TAU, 24, Color(acc, 0.7), 1.2, true)
		var gt2 := str(gear) if gear > 0 else "R"
		var gw2 := nf.get_string_size(gt2, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(nf, gc + Vector2(-gw2 * 0.5, 5.5), gt2, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, acc)
		var ix2 := c.x - 70.0
		if dmg:
			UI.draw_icon(self, "wrench", Vector2(ix2, c.y - 40.0), 18.0, RED)
		if flat:
			UI.draw_icon(self, "tyre", Vector2(ix2, c.y - 64.0), 18.0, RED)

## Qidiruv darajasi: 5 ta militsiya furajkasi; boshlanganda qizil-ko'k miltillaydi.
class Caps extends Control:
	var n := 0
	var flash := 0.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		if n <= 0:
			return
		for i in 5:
			var c := Vector2(16.0 + float(i) * 32.0, size.y * 0.5)
			var on := i < n
			var blink := flash > 0.0 and fmod(flash, 0.5) < 0.25
			if on:
				draw_circle(c, 15.0, Color(0, 0, 0, 0.45))
			UI.draw_icon(self, "cap", c, 26.0, ((BLUE if blink else RED) if on else Color(1, 1, 1, 0.3)))

## Ob-havo belgisi (qo'lda chizilgan): quyosh, oy, bulut, yomg'ir, qor, tuman.
class WeatherIcon extends Control:
	var w := "Ochiq"
	var night := false
	var acc := GOLD
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(26, 22)
	var line := false
	func _draw() -> void:
		var c := size / 2.0
		if line and w == "Ochiq":
			LineIcons.draw(self, "moon" if night else "sun", c, 20.0, WHITE, 1.7)
			return
		if w == "Ochiq":
			if night:
				draw_circle(c, 7.0, Color(0.95, 0.92, 0.8))
				draw_circle(c + Vector2(3.5, -2.5), 6.0, Color(0.03, 0.06, 0.15))
			else:
				draw_circle(c, 5.5, acc)
				for i in 8:
					var a := float(i) * TAU / 8.0
					draw_line(c + Vector2(cos(a), sin(a)) * 8.0, c + Vector2(cos(a), sin(a)) * 10.5, acc, 1.6, true)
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
	var acc := GOLD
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
			draw_rect(r, Color(acc, 0.9), false, 1.6)

## "minimal" uslub: tepada kompas tasmasi (shimol = girih yulduzi), manzil bayroqcha va masofa.
class Ribbon extends Control:
	var rot := 0.0
	var tgt := 99.0
	var dist := 0.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var w := size.x
		var cx := w * 0.5
		var ppr := w / 2.5
		for i in 12:
			var x := cx + (float(i) - 5.5) / 5.5 * (w * 0.5 - 10.0)
			draw_line(Vector2(x - 18.0, 20), Vector2(x + 18.0, 20), Color(1, 1, 1, 0.16 * (1.0 - absf(float(i) - 5.5) / 6.0)), 1.0)
		for k in 24:
			var b := float(k) * TAU / 24.0
			var rel := wrapf(rot + b, -PI, PI)
			if absf(rel) > 1.2:
				continue
			var x := cx + rel * ppr
			var al := 1.0 - absf(rel) / 1.25
			if k == 0:
				UI.girih_star(self, Vector2(x, 20), 9.0, Color(GOLD, al))
			elif k % 6 == 0:
				draw_line(Vector2(x, 11), Vector2(x, 29), Color(1, 1, 1, 0.85 * al), 2.0, true)
			else:
				draw_line(Vector2(x, 15), Vector2(x, 25), Color(1, 1, 1, 0.45 * al), 1.4, true)
		draw_colored_polygon(PackedVector2Array([Vector2(cx - 6, 0), Vector2(cx + 6, 0), Vector2(cx, 7)]), WHITE)
		if tgt < 9.0:
			var tx := cx + clampf(tgt, -1.2, 1.2) * ppr
			UI.draw_icon(self, "flag", Vector2(tx, 46), 22.0, GOLD)
			var f := UI.hud_font("num")
			var t := ("%d m" % int(dist)) if dist < 1000.0 else ("%.1f km" % (dist / 1000.0))
			var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			draw_string_outline(f, Vector2(tx - tw * 0.5, 74), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0, 0, 0, 0.6))
			draw_string(f, Vector2(tx - tw * 0.5, 74), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, WHITE)

## "dasturxon" uslub: ekran pastidagi ingichka mato tasma (ikat rombchalar, oltin chiziqlar).
class Strip extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var h := size.y
		draw_rect(Rect2(0, 12, size.x, h - 12), Color(0.3, 0.07, 0.07, 0.82))
		var cols := [GOLD, CREAM, DOME, CREAM]
		var x := 0.0
		var i := 0
		while x < size.x:
			var c := Vector2(x + 9.0, 12.0)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -7), c + Vector2(9, 0), c + Vector2(0, 7), c + Vector2(-9, 0)]), Color(cols[i % 4], 0.9))
			draw_circle(c, 2.0, Color(0.3, 0.07, 0.07))
			x += 18.0
			i += 1
		draw_line(Vector2(0, 21), Vector2(size.x, 21), GOLD, 1.5)
		draw_line(Vector2(0, h - 6), Vector2(size.x, h - 6), Color(GOLD, 0.55), 1.0)
		var y := 28.0
		while y < h - 10.0:
			draw_line(Vector2(0, y), Vector2(size.x, y), Color(1, 0.85, 0.6, 0.03), 1.0)
			y += 4.0

## Qog'oz xarita shakli: ikki burchagi bukilgan (o'ng tepa, chap past). Bolalari shu shakl ichida.
class PaperMask extends Control:
	const C := 54.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	func _draw() -> void:
		var w := size.x
		var h := size.y
		draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w - C, 0), Vector2(w, C), Vector2(w, h), Vector2(C, h), Vector2(0, h - C)]), Color.WHITE)

## Qog'oz soyasi (stol ustida yotgandek).
class PaperShadow extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var cc := PaperMask.C
		for i in 6:
			var o := Vector2(6.0 + float(i) * 2.0, 9.0 + float(i) * 2.0)
			draw_colored_polygon(PackedVector2Array([o + Vector2(0, 0), o + Vector2(w - cc, 0), o + Vector2(w, cc), o + Vector2(w, h), o + Vector2(cc, h), o + Vector2(0, h - cc)]), Color(0, 0, 0, 0.09))

## Qog'oz ustidagi izlar: bukilish chiziqlari, bukilgan burchaklar, sarg'aygan chetlar,
## choynak izi va qalam belgilari ("osh 13:00?").
class PaperFolds extends Control:
	var night := 0.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var w := size.x
		var h := size.y
		var cc := PaperMask.C
		for i in 18:
			var t := float(i) / 18.0
			draw_rect(Rect2(float(i), float(i), w - 2.0 * float(i), h - 2.0 * float(i)), Color(0.55, 0.38, 0.12, 0.07 * (1.0 - t)), false, 1.0)
		for fx in [w / 3.0, w * 2.0 / 3.0]:
			draw_line(Vector2(fx, 0), Vector2(fx, h), Color(0.3, 0.2, 0.1, 0.14), 2.0)
			draw_line(Vector2(fx + 2.0, 0), Vector2(fx + 2.0, h), Color(1, 1, 1, 0.13), 1.0)
		draw_line(Vector2(0, h * 0.5), Vector2(w, h * 0.5), Color(0.3, 0.2, 0.1, 0.14), 2.0)
		draw_line(Vector2(0, h * 0.5 + 2.0), Vector2(w, h * 0.5 + 2.0), Color(1, 1, 1, 0.13), 1.0)
		# bukilgan burchaklar (qog'ozning orqa tomoni)
		var back := Color(0.86, 0.79, 0.64)
		draw_colored_polygon(PackedVector2Array([Vector2(w - cc, 0), Vector2(w - cc, cc), Vector2(w, cc)]), back)
		draw_line(Vector2(w - cc, 0), Vector2(w, cc), Color(0.3, 0.2, 0.1, 0.35), 1.5, true)
		draw_colored_polygon(PackedVector2Array([Vector2(0, h - cc), Vector2(cc, h - cc), Vector2(cc, h)]), back)
		draw_line(Vector2(0, h - cc), Vector2(cc, h), Color(0.3, 0.2, 0.1, 0.35), 1.5, true)
		# choynak izi (piyola tagi halqasi)
		var tc := Vector2(w * 0.83, h * 0.74)
		draw_arc(tc, 48.0, 0.3, 2.6, 40, Color(0.45, 0.24, 0.08, 0.22), 5.0, true)
		draw_arc(tc, 48.0, 2.9, 5.6, 40, Color(0.45, 0.24, 0.08, 0.16), 4.0, true)
		draw_arc(tc + Vector2(3, 2), 43.0, 0.0, 4.4, 40, Color(0.45, 0.24, 0.08, 0.1), 2.0, true)
		# qalam belgilari
		var pc := Color(0.22, 0.22, 0.26, 0.6)
		var pf := HUD_PENCIL.font()
		var pp := Vector2(w * 0.62, h * 0.2)
		var ring := PackedVector2Array()
		for i in 26:
			var a := float(i) / 24.0 * TAU
			var rr := 30.0 + sin(a * 3.0) * 2.5
			ring.append(pp + Vector2(cos(a) * rr * 1.5, sin(a) * rr))
		draw_polyline(ring, pc, 1.6, true)
		draw_string(pf, pp + Vector2(52, -26), "osh 13:00?", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, pc)
		draw_line(pp + Vector2(50, -20), pp + Vector2(36, -10), pc, 1.6, true)
		var xp := Vector2(w * 0.18, h * 0.82)
		draw_line(xp + Vector2(-8, -8), xp + Vector2(8, 8), pc, 2.0, true)
		draw_line(xp + Vector2(-8, 8), xp + Vector2(8, -8), pc, 2.0, true)
		draw_string(pf, xp + Vector2(14, 6), "Botir aka", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, pc)
		if night > 0.01:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.08, 0.2, 0.25 * night))

## Ichki klasslar tashqi static funksiyani chaqira olmaydi: qalam shrifti shu kichik yordamchi orqali.
class HUD_PENCIL:
	static var _f: Font = null
	static func font() -> Font:
		if _f == null:
			_f = load("res://assets/fonts/BarlowCondensed-700i.ttf")
		return _f

const FROST_SHADER := """
shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_linear_mipmap;
uniform vec2 size = vec2(100.0);
uniform float radius = 20.0;
uniform float soft = 12.0;
uniform float circle = 0.0;
uniform vec4 tint : source_color = vec4(0.05, 0.07, 0.1, 0.32);
uniform float lod = 3.3;
uniform float plain = 0.0;   // Compatibility (OpenGL) rejimida ekran nusxasi yo'q: faqat shaffof rang
varying vec2 lp;
void vertex() { lp = VERTEX; }
float sd_round(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
void fragment() {
	vec2 h = size * 0.5;
	float d = circle > 0.5 ? length(lp - h) - min(h.x, h.y) : sd_round(lp - h, h, min(radius, min(h.x, h.y)));
	float a = clamp(-d / max(soft, 0.5), 0.0, 1.0);
	a = a * a * (3.0 - 2.0 * a);
	vec3 b = tint.rgb;
	float oa = min(0.85, tint.a + 0.3);
	if (plain < 0.5) {
	vec2 px = SCREEN_PIXEL_SIZE * exp2(lod) * 0.75;
	b = textureLod(scr, SCREEN_UV, lod).rgb * 0.36;
	b += textureLod(scr, SCREEN_UV + vec2(px.x, px.y), lod).rgb * 0.16;
	b += textureLod(scr, SCREEN_UV + vec2(-px.x, px.y), lod).rgb * 0.16;
	b += textureLod(scr, SCREEN_UV + vec2(px.x, -px.y), lod).rgb * 0.16;
	b += textureLod(scr, SCREEN_UV + vec2(-px.x, -px.y), lod).rgb * 0.16;
	float g = dot(b, vec3(0.3, 0.59, 0.11));
	b = mix(b, vec3(g), 0.2);
	b = mix(b, tint.rgb, tint.a);
	b += vec3(0.035, 0.04, 0.05);
	oa = 1.0;
	}
	COLOR = vec4(b, oa * a * COLOR.a);
}
"""

## Mini-xarita va katta xarita chiziqlarini chetga qarab so'ndirish (ramkasiz): doira yoki yumaloq to'rtburchak.
const FEATHER_SHADER := """
shader_type canvas_item;
uniform vec2 vp = vec2(1920.0, 1080.0);
uniform vec2 c = vec2(0.0);
uniform vec2 hb = vec2(100.0);
uniform float circle = 1.0;
uniform float soft = 30.0;
float sd_round(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
void fragment() {
	vec2 p = SCREEN_UV * vp - c;
	float d = circle > 0.5 ? length(p) - hb.x : sd_round(p, hb, 40.0);
	COLOR.a *= clamp(-d / soft, 0.0, 1.0);
}
"""

static func feather_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = FEATHER_SHADER
	m.shader = sh
	return m

const EDGE_SHADER := """
shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_linear_mipmap;
uniform float hurt = 0.0;    // sog'liq kam: ranglar oqaradi, chetlar qizaradi, yurak urishi
uniform float tired = 0.0;   // charchoq yoki ochlik: chetlar qorayadi
uniform float beat = 0.0;
void fragment() {
	vec3 s = texture(scr, SCREEN_UV).rgb;
	float g = dot(s, vec3(0.3, 0.59, 0.11));
	vec3 c = mix(s, vec3(g) * vec3(1.02, 0.98, 0.96), clamp(hurt * 0.8, 0.0, 0.8));
	vec2 d = abs(UV - 0.5) * 2.0;
	float e = smoothstep(0.5, 1.2, max(d.x * 0.9, d.y) + length(d) * 0.25);
	c = mix(c, vec3(0.55, 0.02, 0.02), e * hurt * (0.5 + 0.35 * beat));
	c = mix(c, vec3(0.0), e * tired * 0.75);
	COLOR = vec4(c, 1.0);
}
"""

## OpenGL rejimi uchun: ekran nusxasisiz, faqat chetlar (qizil/qora).
const EDGE_SHADER_GL := """
shader_type canvas_item;
uniform float hurt = 0.0;
uniform float tired = 0.0;
uniform float beat = 0.0;
void fragment() {
	vec2 d = abs(UV - 0.5) * 2.0;
	float e = smoothstep(0.5, 1.2, max(d.x * 0.9, d.y) + length(d) * 0.25);
	float r = e * hurt * (0.5 + 0.35 * beat);
	float k = e * tired * 0.75;
	COLOR = vec4(vec3(0.55, 0.02, 0.02) * r / max(r + k, 0.001), clamp(r + k, 0.0, 1.0));
}
"""

## Katta xarita ostidagi yog'och stol.
const TABLE_SHADER := """
shader_type canvas_item;
uniform float night = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	float pl = floor(UV.y * 6.0);
	vec2 q = vec2(UV.x * 2.0 + pl * 3.7, UV.y * 6.0);
	float n = noise(q * vec2(3.0, 1.0)) * 0.6 + noise(q * vec2(9.0, 3.0)) * 0.3;
	float grain = sin((UV.y * 6.0 + n * 0.8) * 70.0) * 0.5 + 0.5;
	vec3 a = vec3(0.4, 0.23, 0.12);
	vec3 b = vec3(0.24, 0.13, 0.07);
	vec3 col = mix(a, b, grain * 0.45 + n * 0.45);
	col *= 0.85 + 0.15 * hash(vec2(pl, 3.0));
	float seam = 1.0 - smoothstep(0.0, 0.006, abs(fract(UV.y * 6.0) - 0.5) - 0.494);
	col *= 1.0 - seam * 0.5;
	vec2 d = UV - 0.5;
	col *= 1.0 - dot(d, d) * 1.4;
	col = mix(col, col * vec3(0.5, 0.58, 0.85), night * 0.6);
	COLOR = vec4(col, 1.0);
}
"""

# ------------------------------------------------------------------ holat

var main
var _city
var money_l: Label
var money_add: Label
var money_row: HBoxContainer
var coin_icon: Icon
var _add_t := 0.0
var _money_shown := -1.0
var task_l: RichTextLabel
var task_check: Check
var done_row: HBoxContainer
var done_l: RichTextLabel
var _done_t := 0.0
var _last_task := ""
var _task_t := 0.0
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
var stars: Caps
var clock_l: Label
var day_l: Label
var clock_row: HBoxContainer
var wx: WeatherIcon
var toast_l: Label
var feed: VBoxContainer
var prompt_box: HBoxContainer
var prompt_key: Label
var prompt_icon: Icon
var prompt_l: Label
var prison_l: Label
var fps_l: Label
var _fast_t := 0.0
var map: Control
var map_tex: Control
var bigmap: Control
var map_box: Control
var map_frame: MapFrame
var cluster: VBoxContainer
var ribbon: Ribbon
var strip: Strip
var big_back: Control
var big_shadow: Control
var big_mask: Control
var big_tex: Control
var big_folds: Control
var big_ui: Control
var big_search: LineEdit
var big_results: VBoxContainer
var big_task: RichTextLabel
var big_zoom_l: Label
var big_card: PanelContainer
var big_card_t: Label
var big_card_s: Label
var needs_box: HBoxContainer
var needs := {}
var task_panel: Control
var edge: ColorRect
var street_box: Control
var right_top: VBoxContainer
var toast_t := 0.0
var _hint_t := 0.0
var _idle_t := 0.0
var _still_t := 0.0
var _fade := 1.0
var _dlg_fade := 1.0
var _beat_t := 0.0
var rep_row: HBoxContainer
var rep_dots: RepDots
var _rep_t := 0.0
var _last_rep := -99999
var _last_sick := -1
var _low_warned := false
var _beat_ph := 0.0
var _snd_t := 0.0
var _last_money := -1
var _street_t := 0.0
var _street_show := 0.0
var _poi_names: Array = []
var _span := 150.0
var _scale_ui := 1.0

func setup(m, city) -> void:
	main = m
	_city = city
	# Firdavs 20:47: faqat muzli shisha uslubi (eski uslublar faqat sinov uchun, sozlamada yo'q)
	STYLE = OS.get_environment("HUD_STYLE") if OS.get_environment("HUD_STYLE") != "" else "shisha"
	Icon.line_default = STYLE == "shisha"
	_build_all()

## Uslubni almashtirish: HUD qaytadan quriladi (sozlamadan yoki rasm olish sinovidan).
func set_style(st: String) -> void:
	if not st in STYLES:
		st = "shisha"
	if st == STYLE and map_box != null:
		return
	STYLE = st
	for c in get_children():
		remove_child(c)
		c.queue_free()
	needs = {}
	_last_money = -1
	_money_shown = -1.0
	_last_task = ""
	_build_all()

## Ekran chetidan xavfsiz masofa (76-maslahat): televizor va noutbuk ramkalari uchun 0-64 px.
func apply_safe(px: float) -> void:
	offset_left = px
	offset_top = px
	offset_right = -px
	offset_bottom = -px

func _build_all() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if main != null and main.settings != null:
		apply_safe(float(main.settings.data.get("safe_area", 0.0)))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge = ColorRect.new()
	var em := ShaderMaterial.new()
	var es := Shader.new()
	es.code = EDGE_SHADER_GL   # ekran nusxasisiz (yengil)
	em.shader = es
	edge.material = em
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	edge.visible = false
	add_child(edge)
	strip = null
	if STYLE == "dasturxon":
		strip = Strip.new()
		UI.anchor(strip, 0, 1, 1, 1, 0, -64, 0, 0)
		add_child(strip)
	if STYLE == "shisha":
		_build_shisha(main, _city)
	else:
		_build_map(main, _city)
		_build_cluster()
		_build_left_top()
		_build_right()
	_build_center()
	ribbon = null
	if STYLE == "minimal":
		ribbon = Ribbon.new()
		UI.anchor(ribbon, 0.5, 0, 0.5, 0, -260, 16, 260, 96)
		add_child(ribbon)
	_build_big(main, _city)
	_build_bigui()

## Muzli shisha HUD (maket 21:31, ma'qullangan): hammasi chap pastda xarita atrofida, ramkasiz.
## 8 px to'r, chetlardan 48 px. Xarita 256 px doira; ustida pul va soat; undan yuqorida vazifa va bitta xabar.
const SM := 48.0
const MINI := 256.0
func _build_shisha(m, city) -> void:
	map_box = Control.new()
	map_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.anchor(map_box, 0, 1, 0, 1, SM, -SM - MINI, SM + MINI, -SM)
	map_box.pivot_offset = Vector2(0, MINI)
	add_child(map_box)
	var fr := Frost.new(true, 0.0, MINI * 0.13, Color(0.047, 0.07, 0.1, 0.42), 3.6)
	fr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_box.add_child(fr)
	map_tex = null
	map = MiniMap.new()
	map.city = city
	map.main = m
	map.vector = city.get("graph") != null
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.radius = MINI * 0.5 * MiniMap.VIS
	map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map.material = feather_material()
	map_box.add_child(map)
	map_frame = MapFrame.new()
	map_frame.kind = "none"
	map_frame.acc = WHITE
	map_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_box.add_child(map_frame)
	# ehtiyojlar: faqat kam bo'lganda, xaritaning o'ng-yuqori chetida
	needs_box = HBoxContainer.new()
	needs_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	needs_box.add_theme_constant_override("separation", 4)
	UI.anchor(needs_box, 0, 1, 0, 1, SM + MINI - 48, -SM - MINI + 28, SM + MINI + 140, -SM - MINI + 72)
	add_child(needs_box)
	for k in ["heart", "pillow", "piyola"]:
		var n := Need.new()
		n.kind = k
		n.line = true
		n.acc = WHITE
		n.bg = Color(0, 0, 0, 0)
		n.visible = false
		needs_box.add_child(n)
		needs[k] = n
	# ko'cha nomi: xaritaning o'ng yonida, pastda
	street_box = VBoxContainer.new()
	street_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	street_box.add_theme_constant_override("separation", 2)
	street_box.alignment = BoxContainer.ALIGNMENT_END
	UI.anchor(street_box, 0, 1, 0, 1, SM + MINI + 8, -SM - 16 - 80, SM + MINI + 8 + 620, -SM - 16)
	add_child(street_box)
	where_l = lbl("", 20, "bold", WHITE)
	street_box.add_child(where_l)
	var dl_hold := Control.new()
	dl_hold.custom_minimum_size = Vector2(0, 2)
	dl_hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	street_box.add_child(dl_hold)
	dist_line = ColorRect.new()
	dist_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dist_line.color = Color(_dist_col, 0.75)
	dist_line.size = Vector2(28, 2)
	dl_hold.add_child(dist_line)
	area_l = lbl("", 14, "body", Color(1, 1, 1, 0.72))
	area_l.add_theme_font_override("font", UI.body_font(400))
	street_box.add_child(area_l)
	# ustun: qidiruv, bitta xabar, vazifa, pastda pul + soat
	cluster = VBoxContainer.new()
	cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cluster.alignment = BoxContainer.ALIGNMENT_END
	cluster.add_theme_constant_override("separation", 8)
	UI.anchor(cluster, 0, 1, 0, 1, SM - 8, -900, SM + 760, -SM - MINI + 8)
	add_child(cluster)
	stars = Caps.new()
	stars.custom_minimum_size = Vector2(170, 34)
	stars.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cluster.add_child(stars)
	feed = VBoxContainer.new()
	feed.add_theme_constant_override("separation", 8)
	feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cluster.add_child(feed)
	right_top = VBoxContainer.new()
	right_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_top.add_theme_constant_override("separation", 6)
	cluster.add_child(right_top)
	done_row = HBoxContainer.new()
	done_row.add_theme_constant_override("separation", 8)
	done_row.visible = false
	right_top.add_child(done_row)
	var dsp := Control.new()
	dsp.custom_minimum_size.x = 14
	done_row.add_child(dsp)
	var dc := Check.new()
	dc.done = true
	done_row.add_child(dc)
	done_l = rich(15, "semi", 0)
	done_l.autowrap_mode = TextServer.AUTOWRAP_OFF
	done_l.custom_minimum_size.x = 420
	done_l.add_theme_color_override("default_color", Color(1, 1, 1, 0.7))
	done_row.add_child(done_l)
	task_panel = FrostPanel.new(Vector4(14, 10, 26, 10))
	task_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	right_top.add_child(task_panel)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 10)
	task_panel.add_child(trow)
	trow.add_child(IceDot.new("flag", 28.0))
	task_check = Check.new()
	task_check.visible = false
	trow.add_child(task_check)
	task_l = rich(16, "bold", 0, WHITE)
	task_l.autowrap_mode = TextServer.AUTOWRAP_OFF
	task_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trow.add_child(task_l)
	nav_l = lbl("", 15, "body", Color(1, 1, 1, 0.72))
	nav_l.add_theme_font_override("font", UI.body_font(400))
	trow.add_child(nav_l)
	var gap := Control.new()
	gap.custom_minimum_size.y = 8
	cluster.add_child(gap)
	var info := HBoxContainer.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_theme_constant_override("separation", 24)
	var im := MarginContainer.new()
	im.mouse_filter = Control.MOUSE_FILTER_IGNORE
	im.add_theme_constant_override("margin_left", 24)
	im.add_child(info)
	cluster.add_child(im)
	money_row = HBoxContainer.new()
	money_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	money_row.add_theme_constant_override("separation", 6)
	info.add_child(money_row)
	coin_icon = Icon.new("coin", WHITE, 20.0)
	money_row.add_child(coin_icon)
	money_l = lbl("", 17, "bold", WHITE)
	money_row.add_child(money_l)
	var som := lbl("so'm", 14, "body", Color(1, 1, 1, 0.72))
	som.add_theme_font_override("font", UI.body_font(400))
	money_row.add_child(som)
	money_add = lbl("", 15, "bold", GREEN)
	money_add.modulate.a = 0.0
	money_row.add_child(money_add)
	clock_row = HBoxContainer.new()
	clock_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_row.add_theme_constant_override("separation", 6)
	info.add_child(clock_row)
	wx = WeatherIcon.new()
	wx.line = true
	wx.custom_minimum_size = Vector2(22, 22)
	clock_row.add_child(wx)
	clock_l = lbl("", 17, "semi", WHITE)
	clock_row.add_child(clock_l)
	day_l = lbl("", 14, "body", Color(1, 1, 1, 0.6))
	day_l.visible = false
	clock_row.add_child(day_l)
	rep_row = HBoxContainer.new()
	rep_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rep_row.add_theme_constant_override("separation", 6)
	rep_row.visible = false
	info.add_child(rep_row)
	rep_row.add_child(Icon.new("home", WHITE, 20.0))
	rep_dots = RepDots.new()
	rep_dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rep_row.add_child(rep_dots)
	# chap tepa: faqat o'rgatish maslahati (kontekstli)
	help_box = FrostPanel.new(Vector4(22, 12, 22, 12), Color(0.047, 0.07, 0.1, 0.4), 22.0)
	UI.anchor(help_box, 0, 0, 0, 0, SM - 8, SM - 8, SM + 400, SM + 120)
	add_child(help_box)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 3)
	help_box.add_child(hv)
	hint_l = lbl("", 16, "semi", WHITE)
	hint_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_l.custom_minimum_size.x = 330
	hv.add_child(hint_l)
	help_l = lbl("", 14, "body", Color(1, 1, 1, 0.72))
	help_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help_l.custom_minimum_size.x = 330
	hv.add_child(help_l)
	toast_l = Label.new()
	toast_l.visible = false
	add_child(toast_l)
	# spidometr: o'ng past, ramkasiz; orqasida juda yumshoq soya
	spd_box = Control.new()
	spd_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.anchor(spd_box, 1, 1, 1, 1, -420, -240, 0, 0)
	add_child(spd_box)
	# tepa markazda bitta shisha qator: taksi hisoblagichi, keyingi bekat (shisha maslahatlari 82, 83)
	top_line = Glass.Pane.new(Vector2(22, 12), Glass.GLASS, 20.0, 12.0)
	var tlr := Glass.row(10)
	tlr.alignment = BoxContainer.ALIGNMENT_CENTER
	top_ico = Glass.Ico.new("taxi", 22.0, Glass.ICE)
	tlr.add_child(top_ico)
	top_txt = Glass.lbl("", 16, 500)
	tlr.add_child(top_txt)
	top_line.add_child(tlr)
	top_line.visible = false
	UI.anchor(top_line, 0.5, 0, 0.5, 0, -260, 104, 260, 156)   # kompas ostida
	add_child(top_line)
	dmg_sil = DamageSil.new()
	UI.anchor(dmg_sil, 1, 1, 1, 1, -600, -190, -520, -60)
	dmg_sil.visible = false
	add_child(dmg_sil)
	var sh := TextureRect.new()
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.set_color(0, Color(0.04, 0.055, 0.08, 0.34))
	gr.set_color(1, Color(0.04, 0.055, 0.08, 0.0))
	gt.gradient = gr
	gt.width = 128
	gt.height = 72
	sh.texture = gt
	sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sh.stretch_mode = TextureRect.STRETCH_SCALE
	sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.anchor(sh, 1, 1, 1, 1, -404, -200, -16, -8)
	spd_box.add_child(sh)
	spd = Speedo.new()
	spd.kind = "shisha"
	spd.acc = ICE
	spd.bg = Color(0, 0, 0, 0)
	spd.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	spd_box.add_child(spd)
	car_l = lbl("", 14, "semi", ICE)
	car_l.visible = false
	spd_box.add_child(car_l)
	sig_icon = SigIcon.new()
	sig_icon.frameless = true
	UI.anchor(sig_icon, 1, 1, 1, 1, -500, -230, -432, -50)
	sig_icon.visible = false
	add_child(sig_icon)
	if FrostPanel.lavha:
		_lavha_restyle()
	if bool(main.settings.data.get("ui_mob", true)):
		# mobil-birinchi HUD (12-18): hud.neo bilan bir xil interfeys
		neo = load("res://scripts/hud_mob.gd").new()
		add_child(neo)
		neo.setup(main, self)
		neo.adopt_map(map)
		_neo_hide()
	elif String(main.settings.data.get("hud_look", "neo")) == "neo":
		neo = HudNeo.new()
		add_child(neo)
		neo.setup(main, self)
		neo.adopt_map(map)
		_neo_hide()

## Ko'k lavha (Firdavs tanlovi 10:43): shisha HUD tugunlari qoladi, faqat ko'rinishi Toshkent ko'cha lavhalariga
## almashadi: xarita to'rtburchak ko'k plastinkada, ko'cha nomi alohida lavhada, pul oq emal lavhada (o'ng tepa),
## vazifa uning ostida, to'liq asboblar paneli (tezlik, RPM, uzatma, benzin, harorat, chiroqlar) o'ng pastda.
const LMW := 320.0
const LMH := 232.0
var lav_gauge: Control
func _lavha_restyle() -> void:
	UI.anchor(map_box, 0, 1, 0, 1, SM, -SM - LMH, SM + LMW, -SM)
	map_box.pivot_offset = Vector2(0, LMH)
	for c in map_box.get_children():
		if c is Frost:
			c.visible = false
	var pl := Plate.new(Vector4.ZERO)
	pl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_box.add_child(pl)
	map_box.move_child(pl, 0)
	var clip := Control.new()
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.anchor(clip, 0, 0, 1, 1, 8, 8, -8, -8)
	map_box.add_child(clip)
	map_box.move_child(clip, 1)
	map.reparent(clip, false)
	map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map.material = null
	map.radius = LMH * 0.5 - 18.0
	_lav_mapcols(map)
	lav_wedge = _WantedEdge.new()
	lav_wedge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lav_wedge.visible = false
	map_box.add_child(lav_wedge)
	# ehtiyojlar: xarita lavhasining o'ng tepasida
	UI.anchor(needs_box, 0, 1, 0, 1, SM + LMW + 12, -SM - LMH, SM + LMW + 200, -SM - LMH + 44)
	# ko'cha lavhasi: xaritaning o'ng yonida, pastda
	UI.anchor(street_box, 0, 1, 0, 1, SM + LMW + 16, -SM - 120, SM + LMW + 16 + 700, -SM)
	var sp := Plate.new(Vector4(20, 12, 24, 12), false, 2)
	lav_street_plate = sp
	sp.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var shb := HBoxContainer.new()
	shb.add_theme_constant_override("separation", 14)
	sp.add_child(shb)
	var nb := Plate.new(Vector4(9, 4, 9, 4), true, 0)
	nb.inner = false
	nb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lav_num = Label.new()
	lav_num.add_theme_font_override("font", UI.hud_font("num"))
	lav_num.add_theme_font_size_override("font_size", 20)
	lav_num.add_theme_color_override("font_color", COB_D)
	lav_num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lav_num.custom_minimum_size = Vector2(30, 0)
	nb.add_child(lav_num)
	shb.add_child(nb)
	lav_num_box = nb
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 0)
	shb.add_child(sv)
	for c in street_box.get_children():
		c.reparent(sv, false)
	street_box.add_child(sp)
	where_l.uppercase = true
	where_l.add_theme_font_override("font", UI.hud_font("title"))
	where_l.add_theme_font_size_override("font_size", 19)
	where_l.add_theme_color_override("font_color", ENAMEL)
	where_l.add_theme_constant_override("shadow_offset_y", 0)
	area_l.add_theme_color_override("font_color", Color(ENAMEL, 0.78))
	area_l.add_theme_constant_override("shadow_offset_y", 0)
	# pul + soat + vazifa: o'ng tepada (lavhalar)
	cluster.alignment = BoxContainer.ALIGNMENT_BEGIN
	UI.anchor(cluster, 1, 0, 1, 0, -SM - 760, SM - 8, -SM, 640)
	var info_m: Node = money_row.get_parent().get_parent()
	cluster.move_child(info_m, 0)
	if info_m is MarginContainer:
		info_m.add_theme_constant_override("margin_left", 0)
	info_m.size_flags_horizontal = Control.SIZE_SHRINK_END
	var info: HBoxContainer = money_row.get_parent()
	info.add_theme_constant_override("separation", 12)
	var mp := Plate.new(Vector4(16, 10, 18, 10), true, 0)
	money_row.reparent(mp, false)
	info.add_child(mp)
	info.move_child(mp, 0)
	coin_icon.col = COB_D
	money_l.add_theme_font_override("font", UI.hud_font("num"))
	money_l.add_theme_font_size_override("font_size", 20)
	money_l.add_theme_color_override("font_color", COB_D)
	money_l.add_theme_constant_override("shadow_offset_y", 0)
	for c in money_row.get_children():
		if c is Label and c != money_l and c != money_add:
			c.add_theme_color_override("font_color", Color(COB_D, 0.7))
			c.add_theme_constant_override("shadow_offset_y", 0)
	money_add.add_theme_color_override("font_color", Color(0.1, 0.55, 0.25))
	var cp := Plate.new(Vector4(14, 10, 16, 10), false, 0)
	clock_row.reparent(cp, false)
	info.add_child(cp)
	info.move_child(cp, 1)
	clock_l.add_theme_font_override("font", UI.hud_font("num"))
	clock_l.add_theme_font_size_override("font_size", 19)
	clock_l.add_theme_color_override("font_color", ENAMEL)
	lav_hol = _HolMark.new()
	lav_hol.visible = false
	clock_row.add_child(lav_hol)
	for c in cluster.get_children():
		if c is Control:
			c.size_flags_horizontal = Control.SIZE_SHRINK_END
	task_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	# 82-83: keyingi burilish (vazifa ostida)
	lav_turn = Plate.new(Vector4(12, 6, 16, 6), false, 0)
	lav_turn.size_flags_horizontal = Control.SIZE_SHRINK_END
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 10)
	lav_turn.add_child(th)
	lav_turn_a = _TurnArrow.new()
	th.add_child(lav_turn_a)
	lav_turn_l = Label.new()
	lav_turn_l.add_theme_font_override("font", UI.hud_font("num"))
	lav_turn_l.add_theme_font_size_override("font_size", 17)
	lav_turn_l.add_theme_color_override("font_color", ENAMEL)
	lav_turn_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	th.add_child(lav_turn_l)
	cluster.add_child(lav_turn)
	cluster.move_child(lav_turn, task_panel.get_index() + 1)
	lav_turn.visible = false
	feed.alignment = BoxContainer.ALIGNMENT_BEGIN
	stars.size_flags_horizontal = Control.SIZE_SHRINK_END
	# yordam maslahati: chap tepada ko'k lavha (FrostPanel o'zi lavha)
	# to'liq asboblar paneli
	for c in spd_box.get_children():
		if c != car_l:
			c.visible = false
	UI.anchor(spd_box, 1, 1, 1, 1, -SM - 600, -SM - 250, -SM, -SM)
	lav_gauge = LavhaGauge.new()
	lav_gauge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	spd_box.add_child(lav_gauge)
	UI.anchor(dmg_sil, 1, 1, 1, 1, -SM - 690, -SM - 150, -SM - 610, -SM - 20)
	UI.anchor(sig_icon, 1, 1, 1, 1, -SM - 690, -SM - 250, -SM - 620, -SM - 160)

## Tungi shahar rejimi: eski HUD tugunlari ko'rinmaydi (ma'lumotni hisoblashda davom etadi).
func _neo_hide() -> void:
	for n in [map_box, needs_box, street_box, cluster, spd_box, dmg_sil, sig_icon, toast_l]:
		if n != null and n.visible:
			n.visible = false

var lav_hol: Control        # 67: bayram belgisi
var lav_street_plate: Plate
var _lav_near_t := 0.0
var _lav_heritage := ""
var _lav_metro := false
const HERITAGE := ["hazrati_imom", "kokaldosh", "taxtapul", "hovendi", "kaldirgochbiy", "yunusxon", "minor", "barakxon", "muyi_muborak", "tilla_shayx", "kaffol_shoshiy"]
var lav_num: Label          # 48: mavze raqami (oq kvadratda)
var lav_num_box: Control
var lav_wedge: Control      # 33: qidiruvda xarita chetidagi qizil-ko'k chiziq
var lav_turn: Control       # 82: keyingi burilish lavhasi
var lav_turn_l: Label
var lav_turn_a: Control
var _lav_last_street := ""
var _lav_belt := 0.0
var _lav_hazard := false
var _lav_trip := 0.0
var _spd_tw: Tween
## Spidometr chiqishi/so'nishi (134-135-maslahat): tushganda 0,3 s da so'nadi.
func _spd_show(want: bool) -> void:
	if want:
		if _spd_tw: _spd_tw.kill(); _spd_tw = null
		spd_box.visible = true
		spd_box.modulate.a = 1.0
	elif spd_box.visible and _spd_tw == null:
		_spd_tw = create_tween()
		_spd_tw.tween_property(spd_box, "modulate:a", 0.0, 0.3)
		_spd_tw.tween_callback(func(): spd_box.visible = false; _spd_tw = null)

func _unhandled_input(e: InputEvent) -> void:
	if lav_gauge != null and main != null and main.mode == "car" and InputMap.has_action("hazard") and e.is_action_pressed("hazard"):
		_lav_hazard = not _lav_hazard
		Sound.ui("ui_click", -14.0)
var _lav_temp := 0.25
var _lav_blink := 0
var _lav_blink_t := 0.0
var _lav_phase := false
## Asboblar paneliga mashina holatini beradi (har kadr, arzon: faqat sonlar).
func _lav_feed(dt: float) -> void:
	var g = lav_gauge
	var car = main.car
	var st = main.state
	g.kmh = spd.kmh
	g.limit = spd.limit
	g.fuel = spd.fuel
	var eng = main.radio.get("eng") if main.radio != null else null
	g.rpm = float(eng.rpm) if eng != null else 850.0
	if car.v < -0.5:
		g.gear = "R"
	elif absf(car.v) < 0.4 and not Input.is_action_pressed("gas"):
		g.gear = "N"
	else:
		g.gear = str(maxi(1, spd.gear))
	var hp: float = main.cur_health()
	_lav_temp = move_toward(_lav_temp, 0.92 if hp < 35.0 else 0.5, dt * 0.012)
	g.temp = _lav_temp
	var c: int = int(st.car)
	g.odo = float(18000 + (c * 7331) % 90000) + float(st.odo.get(c, 0.0))
	var L := {}
	if _lav_belt == 0.0:
		_lav_trip = 0.0
	_lav_belt += dt
	_lav_trip += absf(float(car.v)) * dt
	g.trip = _lav_trip / 1000.0
	g.sweep = _lav_belt   # 134: o'tirganda asboblar uyg'onadi (strelkalar to'liq borib qaytadi)
	if _lav_belt < 1.0:
		for k in ["low", "hand", "belt", "engine", "batt", "oil", "door", "abs", "esp"]:
			L[k] = LRED if k in ["hand", "belt", "batt", "oil", "door"] else LYEL
	elif _lav_belt < 1.8:
		L["door"] = LRED   # 119: eshik hali yopilmoqda
	if _lav_belt >= 1.0 and _lav_belt < 4.0 and fmod(_lav_belt, 0.6) < 0.36:
		L["belt"] = LRED
	# 125: radar yaqin
	var rd = main.get("radars")
	g.radar = int(rd.warn_dist) if rd != null and int(rd.warn_cam) >= 0 else -1
	# 126: kechasi asboblar iliq yoritiladi
	g.night = clampf(float(main.nt), 0.0, 1.0)
	if car.get("head_light") != null and car.head_light.visible:
		L["low"] = Color(0.35, 0.9, 0.45)
	if Input.is_action_pressed("handbrake"):
		L["hand"] = LRED
	if hp < 40.0:
		L["engine"] = LYEL
	if hp < 20.0:
		L["batt"] = LRED
	if float(st.oil.get(c, 0.0)) > 60.0:
		L["oil"] = LRED
	if car.dyn.abs_on:
		L["abs"] = LYEL
	if car.dyn.esp_on or car.dyn.tcs_on:
		L["esp"] = LYEL
	var asst = main.get("assist")
	if asst != null and asst.cruise:
		L["cruise"] = Color(0.35, 0.9, 0.45)
	# avtomatik burilish chirog'i: sekin yurib rulni burganda (chorrahada), 0,8 s davom etadi
	var stv: float = float(car.steer)
	if absf(stv) > 0.35 and g.kmh > 2.0 and g.kmh < 45.0:
		_lav_blink = 1 if stv > 0.0 else 2
		_lav_blink_t = 0.8
	_lav_blink_t -= dt
	if _lav_blink_t <= 0.0:
		_lav_blink = 0
	var ph := fmod(Time.get_ticks_msec() / 400.0, 2.0) < 1.0
	if _lav_hazard:
		if ph:
			L["left"] = Color(0.35, 0.95, 0.45)
			L["right"] = Color(0.35, 0.95, 0.45)
		if ph != _lav_phase:
			Sound.ui("ui_click", -22.0)
	elif _lav_blink != 0:
		if ph:
			L["left" if _lav_blink == 1 else "right"] = Color(0.35, 0.95, 0.45)
		if ph != _lav_phase:
			Sound.ui("ui_click", -22.0)
	_lav_phase = ph
	g.lamps = L
	g.tick(dt)

## 52: tuman gerbi uslubidagi belgi (oq doirada tuman rangidagi girih yulduz).
class _Emblem extends Control:
	var col := Color(0.9, 0.7, 0.3)
	func _init() -> void:
		custom_minimum_size = Vector2(58, 58)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c, 28.0, ENAMEL)
		draw_arc(c, 24.0, 0, TAU, 40, COB, 2.0, true)
		UI.girih_star(self, c, 17.0, col.darkened(0.15))

## 67: bayram belgisi: Navro'z = lola, Yangi yil = archa, hayitlar = oy-yulduz, Mustaqillik = bayroq ranglari.
class _HolMark extends Control:
	var kind := ""
	func _init() -> void:
		custom_minimum_size = Vector2(22, 22)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := size * 0.5
		match kind:
			"Yangi yil":
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -9), c + Vector2(7, 5), c + Vector2(-7, 5)]), Color(0.3, 0.8, 0.45))
				draw_rect(Rect2(c + Vector2(-1.5, 5), Vector2(3, 4)), Color(0.6, 0.4, 0.2))
				draw_circle(c + Vector2(0, -9), 1.8, LYEL)
			"Navro'z":
				draw_line(c + Vector2(0, 9), c + Vector2(0, -1), Color(0.35, 0.8, 0.4), 1.8)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -8), c + Vector2(0, -3), c + Vector2(5, -8), c + Vector2(4, 0), c + Vector2(-4, 0)]), LRED)
			"Mustaqillik kuni":
				draw_rect(Rect2(c + Vector2(-8, -6), Vector2(16, 4)), Color(0.2, 0.55, 0.9))
				draw_rect(Rect2(c + Vector2(-8, -2), Vector2(16, 4)), Color.WHITE)
				draw_rect(Rect2(c + Vector2(-8, 2), Vector2(16, 4)), Color(0.25, 0.7, 0.35))
			_:
				draw_arc(c + Vector2(-1, 0), 7.0, PI * 0.35, PI * 1.65, 18, LYEL, 2.4, true)
				draw_circle(c + Vector2(5, -2), 1.8, LYEL)

## 33: qidiruvda xarita lavhasi chetida qizil-ko'k yo'l-yo'l chiziq (sekundiga 2,5 marta almashadi).
class _WantedEdge extends Control:
	var _ph := false
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(_d: float) -> void:
		var ph := fmod(Time.get_ticks_msec() / 400.0, 2.0) < 1.0
		if ph != _ph:
			_ph = ph
			queue_redraw()
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size).grow(-2.0)
		var a := Color(0.9, 0.15, 0.15) if _ph else Color(0.2, 0.45, 1.0)
		var b := Color(0.2, 0.45, 1.0) if _ph else Color(0.9, 0.15, 0.15)
		draw_line(r.position, Vector2(r.end.x, r.position.y), a, 4.0)
		draw_line(Vector2(r.position.x, r.end.y), r.end, a, 4.0)
		draw_line(r.position, Vector2(r.position.x, r.end.y), b, 4.0)
		draw_line(Vector2(r.end.x, r.position.y), r.end, b, 4.0)

## 82-83: burilish o'qi (chap/o'ng/to'g'ri); yaqinlashganda kattalashadi.
class _TurnArrow extends Control:
	var dir := 0       # -1 chap, 1 o'ng, 0 to'g'ri
	var k := 1.0
	func _init() -> void:
		custom_minimum_size = Vector2(30, 30)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := size * 0.5
		var s := 11.0 * k
		var col := LYEL
		if dir == 0:
			draw_line(c + Vector2(0, s), c + Vector2(0, -s * 0.6), col, 3.4, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -s), c + Vector2(6 * k, -s * 0.35), c + Vector2(-6 * k, -s * 0.35)]), col)
		else:
			var d := float(dir)
			draw_polyline(PackedVector2Array([c + Vector2(-d * 4 * k, s), c + Vector2(-d * 4 * k, -2 * k), c + Vector2(d * s * 0.55, -2 * k)]), col, 3.4, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(d * s, -2 * k), c + Vector2(d * s * 0.45, -8 * k), c + Vector2(d * s * 0.45, 4 * k)]), col)

## Marshrut bo'yicha keyingi burilish: [yo'nalish -1/0/1, masofa m]. Bo'sh = marshrut yo'q.
func _next_turn() -> Array:
	var r: PackedVector2Array = main.route
	if r.size() < 3:
		return []
	var p3: Vector3 = main.player_pos()
	var p := Vector2(p3.x, p3.z)
	var best := 0
	var bd := INF
	for i in mini(r.size(), 60):
		var d := p.distance_squared_to(r[i])
		if d < bd:
			bd = d
			best = i
	var acc := p.distance_to(r[mini(best + 1, r.size() - 1)])
	for i in range(best + 1, r.size() - 1):
		var a := (r[i] - r[i - 1])
		var b := (r[i + 1] - r[i])
		if a.length() > 0.5 and b.length() > 0.5:
			var ang := a.angle_to(b)
			if absf(ang) > deg_to_rad(35.0):
				return [1 if ang > 0.0 else -1, acc]
		acc += b.length()
		if acc > 2500.0:
			break
	return [0, acc]

## Ko'k lavha holatlari (refresh ichidan, arzon).
func _lav_refresh() -> void:
	var st = main.state
	# 63: pul kam qolsa tanga sariq
	coin_icon.col = LYEL.darkened(0.25) if int(st.money) < 50000 else COB_D
	# 48: mavze/uy raqami
	var digits := ""
	var rx := RegEx.create_from_string("(\\d+)")
	var m := rx.search(area_l.text)
	if m != null:
		digits = m.get_string(1)
	# 53 / 55: tarixiy joy yonida jigarrang lavha, metro yonida qizil "M"
	_lav_near_t -= 0.25
	if _lav_near_t <= 0.0 and main.real_map:
		_lav_near_t = 1.0
		var p3: Vector3 = main.player_pos()
		var pp := Vector2(p3.x, p3.z)
		_lav_heritage = ""
		var lm = main.city.get("landmarks")
		if lm != null:
			for it in lm.LIST:
				if String(it[0]) in HERITAGE and lm.obbs.has(it[0]):
					var o: Array = lm.obbs[it[0]]
					if pp.distance_to(Vector2(float(o[0]), float(o[1]))) < 110.0:
						_lav_heritage = String(it[3])
						break
		_lav_metro = false
		for m2 in main.city.get("metro") if main.city.get("metro") != null else []:
			if pp.distance_to(m2[1]) < 70.0:
				_lav_metro = true
				break
		var brown := Color(0.42, 0.26, 0.14, Plate.alpha)
		var want: Color = brown if _lav_heritage != "" else Color(COB, Plate.alpha)
		if not lav_street_plate._sb.bg_color.is_equal_approx(want):
			lav_street_plate._sb.bg_color = want
			lav_street_plate.queue_redraw()
	if _lav_heritage != "":
		area_l.text = _lav_heritage
	if _lav_metro:
		digits = "M"
	lav_num.text = digits
	lav_num_box.visible = digits != ""
	var nbs: StyleBoxFlat = (lav_num_box as Plate)._sb
	var nbc := Color(LRED, 1.0) if _lav_metro else Color(ENAMEL, minf(1.0, Plate.alpha + 0.05))
	if not nbs.bg_color.is_equal_approx(nbc):
		nbs.bg_color = nbc
		lav_num.add_theme_color_override("font_color", Color.WHITE if _lav_metro else COB_D)
	# 56: uzun nom kesilmaydi, harflar biroz zichlashadi
	var ln_: int = where_l.text.length()
	where_l.add_theme_font_size_override("font_size", 19 if ln_ <= 22 else (16 if ln_ <= 30 else 14))
	# 49: yangi ko'cha: lavha 0,2 s da almashadi
	if where_l.text != _lav_last_street:
		_lav_last_street = where_l.text
		street_box.modulate.a = 0.0
		street_box.position.x = street_box.get_meta("x0", street_box.position.x) - 18.0
		if not street_box.has_meta("x0"):
			street_box.set_meta("x0", street_box.position.x + 18.0)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(street_box, "modulate:a", 1.0, 0.2)
		tw.tween_property(street_box, "position:x", float(street_box.get_meta("x0")), 0.2).set_ease(Tween.EASE_OUT)
	# 129 / 204: sozlamalar
	var hs: Dictionary = main.settings.data
	var cp: bool = int(hs.get("hud_gauge", 0)) == 1
	if lav_gauge.compact != cp:
		lav_gauge.compact = cp
		lav_gauge._back.queue_redraw()
	var al := 1.0 - clampf(float(hs.get("hud_alpha", 8.0)), 0.0, 20.0) / 100.0
	if bool(hs.get("high_contrast", false)):
		al = 1.0
	var w0 := 0
	var wn := String(main.weather.weather)
	if wn in ["Yomg'ir", "Momaqaldiroq"]:
		w0 = 1
	elif wn == "Qor":
		w0 = 2
	if absf(al - Plate.alpha) > 0.001 or w0 != Plate.wx:
		Plate.alpha = al
		Plate.wx = w0
		for n in find_children("*", "PanelContainer", true, false):
			if n is Plate:
				var pl := n as Plate
				pl._sb.bg_color.a = al if not pl.white else minf(1.0, al + 0.05)
				pl.queue_redraw()
		lav_gauge._back.queue_redraw()
	# 67: bayram belgisi soat lavhasida
	if lav_hol != null:
		var hol: String = String(main.acts.holiday) if main.get("acts") != null else ""
		lav_hol.visible = hol != ""
		if hol != "" and lav_hol.kind != hol:
			lav_hol.kind = hol
			lav_hol.queue_redraw()
	# 17: kechasi emal biroz to'qlashadi
	var nm := Color(1, 1, 1).lerp(Color(0.8, 0.84, 0.95), clampf(float(main.nt), 0.0, 1.0))
	for n in [map_box, street_box, cluster]:
		n.modulate = Color(nm, n.modulate.a)
	# 33
	var wv: bool = int(main.police.wanted) > 0 and map_box.visible
	if lav_wedge.visible != wv:
		lav_wedge.visible = wv
		lav_wedge.set_process(wv)
	# 82-83
	var nt := _next_turn() if task_panel.visible else []
	lav_turn.visible = not nt.is_empty() and float(nt[1]) > 15.0
	if lav_turn.visible:
		var d: float = nt[1]
		var dt := "%d m" % (int(d / 10.0) * 10) if d < 1000.0 else "%.1f km" % (d / 1000.0)
		lav_turn_l.text = (["Chapga", "To'g'ri", "O'ngga"][int(nt[0]) + 1]) + " · " + dt
		lav_turn_a.dir = int(nt[0])
		lav_turn_a.k = 1.35 if d < 120.0 else 1.0
		lav_turn_a.queue_redraw()

## Asboblar paneli (Ko'k lavha): chapda taxometr (RPM), o'ngda spidometr, orasida uzatma; chetlarda benzin va
## harorat, pastda nazorat chiroqlari; chapda haqiqiy yo'l belgisi (tezlik chegarasi).
## Shkala, raqamlar va lavha bir marta (o'lcham o'zgarganda) orqa qatlamda chiziladi; har kadr faqat strelkalar va yongan chiroqlar.
class LavhaGauge extends Control:
	var kmh := 0.0
	var rpm := 850.0
	var gear := "1"
	var fuel := 1.0
	var temp := 0.2
	var odo := 0.0
	var limit := 70
	var lamps := {}         # nom -> rang (yonganlari)
	var sweep := 9.0        # o'tirgandan beri soniya (uyg'onish animatsiyasi)
	var trip := 0.0         # shu safar, km
	var radar := -1         # yaqin radar masofasi, m (-1 = yo'q)
	var night := 0.0
	var compact := false    # 129: "faqat tezlik" (taxometr yo'q)
	var _back: Control
	var _s_kmh := 0.0
	var _s_rpm := 850.0
	const SW := 470.0       # lavha eni (o'ng tomonda)
	const SC := Vector2(0, 0)
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_back = _Back.new()
		_back.g = self
		_back.show_behind_parent = true
		_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_back)
	func plate_rect() -> Rect2:
		return Rect2(size.x - SW, 0, SW, size.y)
	func spd_c() -> Vector2:
		var r := plate_rect()
		return r.position + Vector2(SW - 128.0, 118.0)
	func rpm_c() -> Vector2:
		var r := plate_rect()
		return r.position + Vector2(132.0, 124.0)
	static func ang(v: float, vmax: float) -> float:
		return deg_to_rad(135.0 + 270.0 * clampf(v / vmax, 0.0, 1.04))
	func tick(delta: float) -> void:
		if sweep < 1.0:
			var w := sin(PI * clampf(sweep, 0.0, 1.0))
			_s_kmh = 200.0 * w
			_s_rpm = 7000.0 * w
		else:
			_s_kmh = lerpf(_s_kmh, kmh, minf(1.0, delta * 9.0))
			_s_rpm = lerpf(_s_rpm, rpm, minf(1.0, delta * 12.0))
		var nm := Color(1, 1, 1).lerp(Color(1.0, 0.93, 0.78), night * 0.7)
		if _back.modulate != nm:
			_back.modulate = nm
		queue_redraw()
	func _needle(c: Vector2, a: float, ln: float, w: float) -> void:
		var d := Vector2(cos(a), sin(a))
		var n := Vector2(-d.y, d.x)
		draw_colored_polygon(PackedVector2Array([c - d * 14.0 + n * w, c + d * ln, c - d * 14.0 - n * w]), ENAMEL)
		draw_line(c + d * (ln - 16.0), c + d * ln, LRED, 3.0, true)
		draw_circle(c, 7.0, Color(0.36, 0.4, 0.47))
		draw_circle(c, 4.0, ENAMEL)
	func _draw() -> void:
		var bf := UI.hud_font("num")
		var nf := UI.body_font(700)
		var sc := spd_c()
		var rc := rpm_c()
		_needle(sc, ang(_s_kmh, 200.0), 92.0, 3.4)
		if not compact:
			_needle(rc, ang(_s_rpm / 1000.0, 7.0), 74.0, 3.0)
		# raqamli tezlik va uzatma
		var over := kmh > float(limit) + 2.0
		var t := str(int(round(kmh)))
		var tw := bf.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		var blink := fmod(Time.get_ticks_msec() / 500.0, 2.0) < 1.0
		var way := kmh > float(limit) + 20.0
		var tcol := (LRED if blink else LRED.lerp(ENAMEL, 0.4)) if way else (LYEL if over else ENAMEL)
		draw_string(bf, sc + Vector2(-tw * 0.5, 52.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, tcol)
		var gw := bf.get_string_size(gear, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		if compact:
			rc = sc + Vector2(-150.0, 0.0)
		draw_string(bf, rc + Vector2(-gw * 0.5, 54.0), gear, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, LRED if gear == "R" else ENAMEL)
		# 99: qizil zonaga yaqin: uzatmani oshirish belgisi
		if sweep >= 1.0 and rpm > 5600.0 and gear.is_valid_int() and int(gear) < 6 and blink:
			var ap := rc + Vector2(gw * 0.5 + 14.0, 40.0)
			draw_colored_polygon(PackedVector2Array([ap + Vector2(0, -9), ap + Vector2(8, 2), ap + Vector2(-8, 2)]), LYEL)
		# 109: shu safar (trip)
		var tr := "TRIP %.1f" % trip
		var trw := nf.get_string_size(tr, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(nf, rc + Vector2(-trw * 0.5, 72.0), tr, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(ENAMEL, 0.6))
		var od := "%06d km" % int(odo)
		var ow := nf.get_string_size(od, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(nf, sc + Vector2(-ow * 0.5, 72.0), od, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(ENAMEL, 0.7))
		# benzin (chap chet) va harorat (o'ng chet): tik chiziqlar
		var pr := plate_rect()
		_bar(Vector2(pr.position.x + 22.0, 46.0), fuel, LRED if fuel < 0.1 else (LYEL if fuel < 0.25 else ENAMEL), "fuel")
		_bar(Vector2(pr.end.x - 22.0, 46.0), temp, LRED if temp > 0.85 else ENAMEL, "temp")
		# nazorat chiroqlari
		var names := ["left", "low", "high", "hand", "belt", "engine", "batt", "oil", "door", "abs", "esp", "cruise", "right"]
		var x0 := pr.position.x + 40.0
		var step := (SW - 80.0) / float(names.size() - 1)
		for i in names.size():
			var k: String = names[i]
			var on: bool = lamps.has(k)
			var col: Color = lamps.get(k, Color(ENAMEL, 0.16))
			_lamp(k, Vector2(x0 + step * i, size.y - 26.0), col if on else Color(ENAMEL, 0.16), nf)
		# tezlik chegarasi: haqiqiy yo'l belgisi
		var lc := Vector2(pr.position.x - 58.0, size.y - 60.0)
		var big := 1.12 if over else 1.0
		draw_circle(lc + Vector2(0, 3), 44.0 * big, Color(0, 0, 0, 0.22))
		draw_circle(lc, 44.0 * big, Color.WHITE)
		draw_arc(lc, 44.0 * big - 5.5, 0, TAU, 40, LRED, 11.0 * big, true)
		var lt := str(limit)
		var lw := bf.get_string_size(lt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
		draw_string(bf, lc + Vector2(-lw * 0.5, 10.0), lt, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.07, 0.07, 0.09))
		# 125: radar kamera yaqin: belgi tepasida kamera va masofa
		if radar >= 0:
			var cp := lc + Vector2(0, -44.0 * big - 26.0)
			draw_rect(Rect2(cp + Vector2(-34, -13), Vector2(68, 26)), Color(COB_D, 0.92))
			draw_rect(Rect2(cp + Vector2(-26, -6), Vector2(16, 11)), ENAMEL, false, 1.6)
			draw_colored_polygon(PackedVector2Array([cp + Vector2(-10, -3), cp + Vector2(-5, -6), cp + Vector2(-5, 6), cp + Vector2(-10, 3)]), ENAMEL)
			var rt := "%d m" % radar
			draw_string(nf, cp + Vector2(-1, 5), rt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ENAMEL)
	func _bar(p: Vector2, v: float, col: Color, kind: String) -> void:
		var h := 120.0
		draw_rect(Rect2(p + Vector2(-3, 0), Vector2(6, h)), Color(ENAMEL, 0.16))
		var f := clampf(v, 0.0, 1.0) * h
		draw_rect(Rect2(p + Vector2(-3, h - f), Vector2(6, f)), col)
		LineIcons.draw(self, "fuel" if kind == "fuel" else "sun", p + Vector2(0, h + 16.0), 15.0, Color(ENAMEL, 0.8), 1.6)
	func _lamp(k: String, c: Vector2, col: Color, f: Font) -> void:
		match k:
			"left", "right":
				var s := -1.0 if k == "left" else 1.0
				draw_colored_polygon(PackedVector2Array([c + Vector2(9 * s, 0), c + Vector2(0, -8), c + Vector2(0, -3.5), c + Vector2(-8 * s, -3.5), c + Vector2(-8 * s, 3.5), c + Vector2(0, 3.5), c + Vector2(0, 8)]), col)
			"low", "high":
				draw_arc(c + Vector2(-3, 0), 7.0, PI * 0.5, PI * 1.5, 12, col, 2.0, true)
				draw_line(c + Vector2(-3, -7), c + Vector2(-3, 7), col, 2.0, true)
				for i in 3:
					var y := -5.0 + i * 5.0
					draw_line(c + Vector2(1, y), c + Vector2(9, y + (0.0 if k == "high" else 2.5)), col, 1.8, true)
			"hand":
				draw_arc(c, 8.0, 0, TAU, 20, col, 1.8, true)
				_txt(f, "P", c, 11, col)
			"belt":
				draw_circle(c + Vector2(0, -6), 2.6, col)
				draw_line(c + Vector2(-5, 8), c + Vector2(-3, -2), col, 2.0, true)
				draw_line(c + Vector2(5, 8), c + Vector2(3, -2), col, 2.0, true)
				draw_line(c + Vector2(-4, -2), c + Vector2(5, 7), col, 2.4, true)
			"engine":
				draw_polyline(PackedVector2Array([c + Vector2(-9, -2), c + Vector2(-6, -2), c + Vector2(-6, -5), c + Vector2(3, -5), c + Vector2(6, -1), c + Vector2(9, -1), c + Vector2(9, 5), c + Vector2(-6, 5), c + Vector2(-6, 2), c + Vector2(-9, 2), c + Vector2(-9, -2)]), col, 1.8, true)
			"batt":
				draw_rect(Rect2(c + Vector2(-9, -5), Vector2(18, 11)), col, false, 1.8)
				draw_line(c + Vector2(-5, 0), c + Vector2(-1, 0), col, 1.6)
				draw_line(c + Vector2(2, 0), c + Vector2(6, 0), col, 1.6)
				draw_line(c + Vector2(4, -2), c + Vector2(4, 2), col, 1.6)
			"oil":
				draw_polyline(PackedVector2Array([c + Vector2(-9, 2), c + Vector2(-2, 2), c + Vector2(6, -3), c + Vector2(9, -1), c + Vector2(4, 5), c + Vector2(-9, 5), c + Vector2(-9, 2)]), col, 1.8, true)
				draw_circle(c + Vector2(9, 5), 1.6, col)
			"door":
				draw_polyline(PackedVector2Array([c + Vector2(-6, 8), c + Vector2(-6, -8), c + Vector2(6, -4), c + Vector2(6, 8), c + Vector2(-6, 8)]), col, 1.8, true)
			"abs":
				draw_arc(c, 9.0, 0, TAU, 20, col, 1.6, true)
				_txt(f, "ABS", c, 7, col)
			"esp":
				_txt(f, "ESP", c, 10, col)
			"cruise":
				draw_arc(c, 8.0, PI * 0.8, PI * 2.2, 16, col, 1.8, true)
				draw_line(c, c + Vector2(5, -5), col, 1.8, true)
	func _txt(f: Font, t: String, c: Vector2, fs: int, col: Color) -> void:
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, c + Vector2(-w * 0.5, fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

## Orqa (statik) qatlam: lavha, shkalalar, raqamlar, qizil zona. Faqat o'lcham o'zgarganda chiziladi.
class _Back extends Control:
	var g
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)
	func _draw() -> void:
		var pr: Rect2 = g.plate_rect()
		draw_style_box(Plate.box(Vector4.ZERO), pr)
		draw_line(pr.position + Vector2(12, 1.5), Vector2(pr.end.x - 12, pr.position.y + 1.5), Color(1, 1, 1, 0.22), 1.0, true)
		draw_style_box(Plate.line_box(), pr.grow(-5.0))
		for q in [Vector2(10, 10), Vector2(pr.size.x - 10, 10), Vector2(10, pr.size.y - 10), Vector2(pr.size.x - 10, pr.size.y - 10)]:
			draw_circle(pr.position + q, 2.8, Color(0.36, 0.4, 0.47))
			draw_circle(pr.position + q - Vector2(0.6, 0.6), 1.8, Color(0.82, 0.85, 0.9))
		var f := UI.body_font(700)
		_dial(g.spd_c(), 100.0, 200.0, 10.0, 20.0, -1.0, f, "km/soat")
		if not g.compact:
			_dial(g.rpm_c(), 82.0, 7.0, 0.5, 1.0, 5.5, f, "×1000")
		# chiroqlar qatori ustida ingichka ajratuvchi
		draw_line(Vector2(pr.position.x + 24, pr.end.y - 46), Vector2(pr.end.x - 24, pr.end.y - 46), Color(ENAMEL, 0.18), 1.0)
	func _dial(c: Vector2, r: float, vmax: float, minor: float, major: float, red: float, f: Font, unit: String) -> void:
		draw_arc(c, r, LavhaGauge.ang(0, vmax), LavhaGauge.ang(vmax, vmax), 48, Color(ENAMEL, 0.35), 1.5, true)
		if red > 0.0:
			draw_arc(c, r - 4.0, LavhaGauge.ang(red, vmax), LavhaGauge.ang(vmax, vmax), 16, LRED, 6.0, true)
		var v := 0.0
		while v <= vmax + 0.001:
			var a := LavhaGauge.ang(v, vmax)
			var d := Vector2(cos(a), sin(a))
			var is_major := absf(fmod(v + 0.0001, major)) < 0.01
			draw_line(c + d * (r - (12.0 if is_major else 6.0)), c + d * r, Color(ENAMEL, 0.95 if is_major else 0.5), 2.0 if is_major else 1.2, true)
			if is_major:
				var t := str(int(v))
				var fs := 13 if vmax > 50 else 14
				var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				draw_string(f, c + d * (r - 26.0) + Vector2(-tw * 0.5, fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(ENAMEL, 0.9))
			v += minor
		var uw := f.get_string_size(unit, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(f, c + Vector2(-uw * 0.5, -30.0), unit, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(ENAMEL, 0.6))

## Marshrutning qolgan uzunligi: "0,6 km" / "350 m".
func _route_left() -> String:
	var r: PackedVector2Array = main.route
	if main.target == null or r.size() < 2:
		return ""
	var t := 0.0
	for i in r.size() - 1:
		t += r[i].distance_to(r[i + 1])
	return ("%d m" % int(round(t / 10.0) * 10.0)) if t < 1000.0 else ("%.1f km" % (t / 1000.0)).replace(".", ",")

## Chap past: xarita (tablo: kvadrat, dasturxon: Chorsu gumbazi, minimal: ingichka halqa), ustida ko'cha nomi.
func _build_map(m, city) -> void:
	map_box = Control.new()
	map_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lift := 30.0 if STYLE == "dasturxon" else 0.0
	UI.anchor(map_box, 0, 1, 0, 1, 34, -34 - MAP_PX - lift, 34 + MAP_PX, -34 - lift)
	map_box.pivot_offset = Vector2(0, MAP_PX)
	add_child(map_box)
	var mask: Control
	if STYLE == "shisha":
		# ramkasiz muzli doira: orqadagi dunyo xira, chetlari silliq so'nadi
		var fr := Frost.new(true, 0.0, 34.0, Color(0.04, 0.06, 0.09, 0.36), 3.6)
		fr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		map_box.add_child(fr)
		mask = Control.new()
		mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		map_box.add_child(mask)
	else:
		mask = MapMask.new()
		mask.shape = "square" if STYLE == "tablo" else "circle"
		mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		map_box.add_child(mask)
		var ground := ColorRect.new()
		ground.color = Color(0.27, 0.19, 0.14)
		ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mask.add_child(ground)
	map_tex = null
	if city.get("map_tex") != null:
		map_tex = MiniMap.TexLayer.new()
		map_tex.material = MiniMap.recolor_material(2 if STYLE == "shisha" else 0)
		map_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mask.add_child(map_tex)
	map = MiniMap.new()
	map.city = city
	map.main = m
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.radius = MAP_PX * 0.5 - 8.0
	map.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	map.external_tex = map_tex != null
	map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if STYLE == "shisha":
		map.material = feather_material()
	mask.add_child(map)
	if map_tex != null:
		map_tex.mm = map
	map_frame = MapFrame.new()
	map_frame.kind = {"tablo": "tablo", "dasturxon": "dome", "shisha": "none"}.get(STYLE, "ring")
	map_frame.acc = WHITE if STYLE == "shisha" else P("acc")
	map_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_box.add_child(map_frame)
	# ko'cha va tuman nomi xarita ustida
	street_box = VBoxContainer.new()
	street_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	street_box.add_theme_constant_override("separation", 2)
	street_box.alignment = BoxContainer.ALIGNMENT_END
	UI.anchor(street_box, 0, 1, 0, 1, 36, -34 - lift - MAP_PX - 96, 560, -34 - lift - MAP_PX - 10)
	add_child(street_box)
	var holder: Control = street_box
	if STYLE == "tablo":
		var sp := glass(Vector4(14, 6, 14, 8))
		sp.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		street_box.add_child(sp)
		var sv := VBoxContainer.new()
		sv.add_theme_constant_override("separation", 0)
		sp.add_child(sv)
		holder = sv
	area_l = lbl("", 12, "title", P("acc"))
	holder.add_child(area_l)
	where_l = lbl("", 21 if STYLE == "tablo" else 22, "bold", P("txt"), 0 if STYLE == "tablo" else 3)
	holder.add_child(where_l)
	if STYLE == "dasturxon":
		var rib := UI.ikat_strip(4)
		rib.custom_minimum_size = Vector2(120, 4)
		rib.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		street_box.add_child(rib)

## Xarita yonidagi guruh (GTA tamoyili: asosiy ma'lumot bitta burchakda): qidiruv furajkalari,
## ehtiyojlar, pul (+/- suzib chiqadi), soat, kun va ob-havo.
func _build_cluster() -> void:
	var lift := 30.0 if STYLE == "dasturxon" else 0.0
	cluster = VBoxContainer.new()
	cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cluster.alignment = BoxContainer.ALIGNMENT_END
	cluster.add_theme_constant_override("separation", 6)
	var bot := -9.0 if STYLE == "dasturxon" else -34.0
	UI.anchor(cluster, 0, 1, 0, 1, 34 + MAP_PX + 16, -34 - lift - MAP_PX - 40, 34 + MAP_PX + 16 + 380, bot)
	add_child(cluster)
	stars = Caps.new()
	stars.custom_minimum_size = Vector2(170, 34)
	stars.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cluster.add_child(stars)
	needs_box = HBoxContainer.new()
	needs_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	needs_box.add_theme_constant_override("separation", 6)
	cluster.add_child(needs_box)
	for k in ["heart", "pillow", "piyola"]:
		var n := Need.new()
		n.kind = k
		n.acc = P("acc")
		n.bg = Color(0.03, 0.06, 0.15, 0.82) if STYLE != "tablo" else Color(0.012, 0.012, 0.018, 0.9)
		if STYLE == "dasturxon":
			n.bg = Color(0.3, 0.07, 0.07, 0.9)
		elif STYLE == "shisha":
			n.bg = Color(0.04, 0.06, 0.09, 0.45)
		n.visible = false
		needs_box.add_child(n)
		needs[k] = n
	money_add = lbl("", 20, "num", GREEN, 3)
	money_add.modulate.a = 0.0
	cluster.add_child(money_add)
	var box: Control = cluster
	if STYLE == "tablo":
		var bp := glass(Vector4(14, 8, 16, 8))
		bp.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		cluster.add_child(bp)
		var bv := VBoxContainer.new()
		bv.add_theme_constant_override("separation", 4)
		bp.add_child(bv)
		box = bv
	if STYLE == "dasturxon":
		var one := HBoxContainer.new()
		one.add_theme_constant_override("separation", 22)
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cluster.add_child(one)
		box = one
	money_row = HBoxContainer.new()
	money_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	money_row.add_theme_constant_override("separation", 10)
	box.add_child(money_row)
	if STYLE == "shisha":
		var mp0 := glass(Vector4(16, 8, 20, 8))
		mp0.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		box.remove_child(money_row)
		box.add_child(mp0)
		mp0.add_child(money_row)
	coin_icon = Icon.new("coin", WHITE if STYLE == "shisha" else (P("acc") if STYLE != "minimal" else GOLD), 26.0)
	money_row.add_child(coin_icon)
	money_l = lbl("", 28, "num", P("txt"), 0 if STYLE in ["tablo", "shisha"] else 3)
	money_row.add_child(money_l)
	clock_row = HBoxContainer.new()
	clock_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_row.add_theme_constant_override("separation", 7)
	box.add_child(clock_row)
	var oc := 0 if STYLE == "tablo" else 2
	clock_row.add_child(Icon.new("clock", P("muted"), 18.0))
	clock_l = lbl("", 17, "num", P("txt"), oc)
	clock_row.add_child(clock_l)
	var gap := Control.new()
	gap.custom_minimum_size.x = 6
	clock_row.add_child(gap)
	clock_row.add_child(Icon.new("calendar", P("muted"), 18.0))
	day_l = lbl("", 17, "num", P("txt"), oc)
	clock_row.add_child(day_l)
	wx = WeatherIcon.new()
	wx.acc = P("acc")
	clock_row.add_child(wx)

## Chap tepa: yordam qutisi va xabarlar (bir ustunda, ustma-ust tushmaydi).
func _build_left_top() -> void:
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 8)
	var top := 110.0 if STYLE == "minimal" else 34.0
	UI.anchor(col, 0, 0, 0, 0, 34, top, 434, 640)
	add_child(col)
	help_box = glass(Vector4(26, 10, 16, 11))
	col.add_child(help_box)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 3)
	help_box.add_child(hv)
	var oc := 2 if STYLE == "minimal" else 0
	hint_l = lbl("", 16, "semi", P("txt"), oc)
	hint_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_l.custom_minimum_size.x = 330
	hv.add_child(hint_l)
	help_l = lbl("", 14, "body", P("muted"), oc)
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

## O'ng tepa: vazifa paneli (bayroqcha belgisi). O'ng past: spidometr va svetofor belgisi.
func _build_right() -> void:
	right_top = VBoxContainer.new()
	right_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_top.add_theme_constant_override("separation", 8)
	UI.anchor(right_top, 1, 0, 1, 0, -454, 30, -34, 600)
	add_child(right_top)
	task_panel = glass(Vector4(22, 10, 16, 12))
	task_panel.custom_minimum_size.x = 380
	task_panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	right_top.add_child(task_panel)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 6)
	task_panel.add_child(tv)
	var oc := 3 if STYLE == "minimal" else 0
	done_row = HBoxContainer.new()
	done_row.add_theme_constant_override("separation", 8)
	done_row.visible = false
	tv.add_child(done_row)
	var dc := Check.new()
	dc.done = true
	done_row.add_child(dc)
	done_l = rich(15, "semi", oc)
	done_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	done_l.add_theme_color_override("default_color", Color(0.75, 0.85, 0.78))
	done_row.add_child(done_l)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 10)
	tv.add_child(trow)
	trow.add_child(Icon.new("flag", P("acc"), 22.0))
	task_check = Check.new()
	task_check.acc = P("acc")
	task_check.visible = false
	trow.add_child(task_check)
	task_l = rich(17, "semi", oc, P("txt"))
	task_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trow.add_child(task_l)
	nav_l = lbl("", 14, "semi", (ICE if STYLE == "shisha" else BLUE) if STYLE != "tablo" else Color(AMBER, 0.8), oc)
	nav_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(nav_l)
	# spidometr
	spd_box = Control.new()
	spd_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lift := 30.0 if STYLE == "dasturxon" else 0.0
	UI.anchor(spd_box, 1, 1, 1, 1, -400, -230 - lift, -34, -24 - lift)
	add_child(spd_box)
	if STYLE == "shisha":
		var pill := Frost.new(false, 40.0, 14.0, Color(0.04, 0.06, 0.09, 0.36))
		UI.anchor(pill, 1, 1, 1, 1, -262, -112, 0, 0)
		spd_box.add_child(pill)
	spd = Speedo.new()
	spd.kind = STYLE
	spd.acc = P("acc")
	spd.bg = Color(0.3, 0.07, 0.07, 0.75) if STYLE == "dasturxon" else Color(0, 0, 0, 0)
	if STYLE == "shisha":
		UI.anchor(spd_box, 1, 1, 1, 1, -330, -170, -34, -34)
	spd.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	spd_box.add_child(spd)
	car_l = lbl("", 14, "semi", P("acc"), 2)
	car_l.visible = false
	spd_box.add_child(car_l)
	sig_icon = SigIcon.new()
	UI.anchor(sig_icon, 1, 1, 1, 1, -480, -230 - lift, -412, -50 - lift)
	sig_icon.visible = false
	add_child(sig_icon)

## Past markaz: tugma (kalit + harakat belgisi + qisqa yozuv), atrofdagi gaplar (subtitr). Markaz: qamoq.
func _build_center() -> void:
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_END
	vb.add_theme_constant_override("separation", 10)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lift := 34.0 if STYLE == "dasturxon" else (110.0 if FrostPanel.lavha else 0.0)
	UI.anchor(vb, 0.5, 1, 0.5, 1, -460, -300 - lift, 460, -60 - lift)
	add_child(vb)
	prompt_box = HBoxContainer.new()
	prompt_box.alignment = BoxContainer.ALIGNMENT_CENTER
	prompt_box.add_theme_constant_override("separation", 10)
	prompt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(prompt_box)
	var kp := PanelContainer.new()
	var ks := StyleBoxFlat.new()
	ks.bg_color = Color(1, 1, 1, 0.9) if STYLE == "shisha" else P("acc")
	ks.set_corner_radius_all(4 if STYLE == "tablo" else 8)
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
	prompt_icon = Icon.new("hand", WHITE, 30.0)
	prompt_box.add_child(prompt_icon)
	prompt_l = lbl("", 18, "bold", WHITE, 3)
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

## Katta xarita: yog'och stol, uning ustida bukilgan qog'oz xarita (OSM rasmi qog'oz ranglariga bo'yalgan).
func _build_big(m, city) -> void:
	if STYLE == "shisha":
		_build_big_frost(m, city)
		return
	big_back = ColorRect.new()
	var tm := ShaderMaterial.new()
	var ts := Shader.new()
	ts.code = TABLE_SHADER
	tm.shader = ts
	big_back.material = tm
	big_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	big_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	big_back.visible = false
	add_child(big_back)
	big_shadow = PaperShadow.new()
	UI.anchor(big_shadow, 0, 0, 1, 1, 60, 40, -60, -40)
	big_shadow.visible = false
	add_child(big_shadow)
	big_mask = PaperMask.new()
	UI.anchor(big_mask, 0, 0, 1, 1, 60, 40, -60, -40)
	big_mask.visible = false
	add_child(big_mask)
	var base := ColorRect.new()
	base.color = Color(0.93, 0.87, 0.74)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	big_mask.add_child(base)
	big_tex = null
	if city.get("map_tex") != null:
		big_tex = MiniMap.TexLayer.new()
		big_tex.material = MiniMap.recolor_material(1)
		big_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		big_mask.add_child(big_tex)
	bigmap = MiniMap.new()
	bigmap.city = city
	bigmap.main = m
	bigmap.big = true
	bigmap.clip_contents = true
	bigmap.external_tex = big_tex != null
	bigmap.visible = false
	bigmap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	big_mask.add_child(bigmap)
	if big_tex != null:
		big_tex.mm = bigmap
	big_folds = PaperFolds.new()
	UI.anchor(big_folds, 0, 0, 1, 1, 60, 40, -60, -40)
	big_folds.visible = false
	add_child(big_folds)

## Shisha uslubi: butun ekran muzli shisha (o'yin xira va to'q), ustida och, yarim shaffof xarita;
## chetlari silliq so'nadi, ramka yo'q.
## Ko'k lavha xarita ranglari: oq emal yo'llar, och ko'k binolar, sariq marshrut (bir marta o'rnatiladi).
func _lav_mapcols(mm) -> void:
	if not ("road_col" in mm): return
	mm.road_col = Color(ENAMEL, 0.95)
	mm.bld_col = Color(0.3, 0.52, 0.82, 0.55)
	mm.route_col = LYEL

func _build_big_frost(m, city) -> void:
	if FrostPanel.lavha:
		# Ko'k lavha: bekat yonidagi shahar xaritasi taxtasi kabi to'liq ko'k fon (shaffof emas: dunyo ko'rinmaydi, yengil)
		var bb := ColorRect.new()
		bb.color = Color(0.1, 0.28, 0.55)
		big_back = bb
	else:
		big_back = Frost.new(false, 0.0, 0.5, Color(0.04, 0.055, 0.08, 0.5), 5.2)
	big_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	big_back.visible = false
	add_child(big_back)
	big_shadow = Control.new()
	big_shadow.visible = false
	add_child(big_shadow)
	big_mask = Control.new()
	big_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.anchor(big_mask, 0, 0, 1, 1, 40, 30, -40, -30)
	big_mask.visible = false
	add_child(big_mask)
	big_tex = null
	bigmap = MiniMap.new()
	bigmap.city = city
	bigmap.main = m
	bigmap.big = true
	bigmap.vector = city.get("graph") != null
	bigmap.external_tex = false
	bigmap.material = null if FrostPanel.lavha else feather_material()
	if FrostPanel.lavha: _lav_mapcols(bigmap)
	bigmap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	big_mask.add_child(bigmap)
	bigmap.visible = false
	if big_tex != null:
		big_tex.mm = bigmap
	big_folds = _BoardFrame.new() if FrostPanel.lavha else Control.new()
	big_folds.mouse_filter = Control.MOUSE_FILTER_IGNORE
	big_folds.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	big_folds.visible = false
	add_child(big_folds)

## Xarita taxtasi ramkasi (Ko'k lavha M xarita): ichki oq chiziq va burchak parchinlari.
class _BoardFrame extends Control:
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size).grow(-16.0)
		draw_style_box(Plate.line_box(false, 10), r)
		for q in [r.position + Vector2(14, 14), Vector2(r.end.x - 14, r.position.y + 14), Vector2(r.position.x + 14, r.end.y - 14), r.end - Vector2(14, 14)]:
			draw_circle(q, 4.0, Color(0.36, 0.4, 0.47))
			draw_circle(q - Vector2(1, 1), 2.6, Color(0.82, 0.85, 0.9))

## Katta xarita chetlarini so'ndirish (to'rtburchak, 60 px).
func _big_feather() -> void:
	var r: Rect2 = big_mask.get_global_rect()
	var vp := get_viewport_rect().size
	for mt in [bigmap.material, big_tex.material if big_tex != null else null]:
		if mt is ShaderMaterial:
			var sm := mt as ShaderMaterial
			sm.set_shader_parameter("vp", vp)
			sm.set_shader_parameter("c", r.get_center())
			sm.set_shader_parameter("hb", r.size * 0.5)
			sm.set_shader_parameter("circle", 0.0)
			sm.set_shader_parameter("soft", 70.0)
			sm.set_shader_parameter("fc", r.get_center())
			sm.set_shader_parameter("fhb", r.size * 0.5)
			sm.set_shader_parameter("fcircle", 0.0)
			sm.set_shader_parameter("fsoft", 70.0)

## Mini-xarita chetlarini so'ndirish (doira).
func _mini_feather() -> void:
	var r: Rect2 = map_box.get_global_rect()
	var vp := get_viewport_rect().size
	var rad := r.size.x * 0.5 - 6.0
	for mt in [map.material, map_tex.material if map_tex != null else null]:
		if mt is ShaderMaterial:
			var sm := mt as ShaderMaterial
			sm.set_shader_parameter("vp", vp)
			sm.set_shader_parameter("c", r.get_center())
			sm.set_shader_parameter("hb", Vector2(rad, rad))
			sm.set_shader_parameter("circle", 1.0)
			sm.set_shader_parameter("soft", 42.0)
			sm.set_shader_parameter("fc", r.get_center())
			sm.set_shader_parameter("fhb", Vector2(rad, rad))
			sm.set_shader_parameter("fcircle", 1.0)
			sm.set_shader_parameter("fsoft", 42.0)

## Katta xarita yon kartasi (qog'oz): qidiruv, qatlam belgilari, faol vazifa, markazga qaytish.
func _build_bigui() -> void:
	if STYLE == "shisha":
		_build_bigui_shisha()
		return
	var ink := WHITE if STYLE == "shisha" else INKB
	big_ui = Control.new()
	big_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	big_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	big_ui.visible = false
	add_child(big_ui)
	var p := glass(Vector4(22, 16, 20, 16), Color(0.04, 0.06, 0.09, 0.4)) if STYLE == "shisha" else paper(Vector4(22, 16, 20, 16))
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	if STYLE != "shisha":
		p.rotation = -0.012
	UI.anchor(p, 0, 0, 0, 0, 96, 78, 420, 78)
	big_ui.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 10)
	v.add_child(th)
	th.add_child(plbl("TOSHKENT", 19, "title", ink))
	big_zoom_l = plbl("", 13, "semi", Color(ink, 0.6))
	big_zoom_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	big_zoom_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	th.add_child(big_zoom_l)
	var sr := HBoxContainer.new()
	sr.add_theme_constant_override("separation", 8)
	v.add_child(sr)
	sr.add_child(Icon.new("search", ink, 22.0))
	big_search = LineEdit.new()
	big_search.placeholder_text = Lang.t("Joy qidirish...")
	big_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	big_search.add_theme_font_override("font", UI.hud_font("semi"))
	big_search.add_theme_font_size_override("font_size", 16)
	big_search.add_theme_color_override("font_color", ink)
	big_search.add_theme_color_override("font_placeholder_color", Color(ink, 0.45))
	big_search.add_theme_color_override("caret_color", ink)
	var ls := StyleBoxFlat.new()
	ls.bg_color = Color(1, 1, 1, 0.35)
	ls.border_color = Color(ink, 0.5)
	ls.border_width_bottom = 2
	ls.content_margin_left = 8
	ls.content_margin_top = 5
	ls.content_margin_bottom = 5
	big_search.add_theme_stylebox_override("normal", ls)
	big_search.add_theme_stylebox_override("focus", ls)
	big_search.text_changed.connect(func(_t): _big_search_update())
	big_search.text_submitted.connect(func(_t):
		if big_results.get_child_count() > 0:
			(big_results.get_child(0) as Button).pressed.emit())
	sr.add_child(big_search)
	big_results = VBoxContainer.new()
	big_results.add_theme_constant_override("separation", 2)
	v.add_child(big_results)
	var lr := HBoxContainer.new()
	lr.add_theme_constant_override("separation", 6)
	v.add_child(lr)
	for it in [["pin", "Joylar", "show_poi"], ["metro", "Metro", "show_metro"], ["dist", "Tumanlar", "show_districts"]]:
		var b := IconBtn.new(it[0], Lang.t(it[1]), true)
		b.ink = ink
		b.button_pressed = bool(bigmap.get(it[2]))
		var key: String = it[2]
		b.toggled.connect(func(on): bigmap.set(key, on); bigmap.queue_redraw())
		lr.add_child(b)
	var sep := Control.new()
	sep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lr.add_child(sep)
	var me := IconBtn.new("pin", Lang.t("Men qayerdaman"))
	me.ink = ink
	me.pressed.connect(func():
		var pp: Vector3 = main.player_pos()
		bigmap.pan = Vector2(pp.x, pp.z))
	lr.add_child(me)
	var clr := IconBtn.new("flag", Lang.t("Belgini o'chirish"))
	clr.ink = ink
	clr.cross = true
	clr.pressed.connect(func():
		if main.waypoint != null:
			main.set_waypoint(main.waypoint))
	lr.add_child(clr)
	var line := ColorRect.new()
	line.color = Color(ink, 0.25)
	line.custom_minimum_size = Vector2(0, 1)
	v.add_child(line)
	var tr := HBoxContainer.new()
	tr.add_theme_constant_override("separation", 10)
	v.add_child(tr)
	tr.add_child(Icon.new("flag", ICE if STYLE == "shisha" else Color(0.72, 0.2, 0.12), 22.0))
	big_task = rich(15, "semi", 0, ink, false)
	big_task.custom_minimum_size.x = 250
	big_task.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tr.add_child(big_task)
	var osm := plbl("© OpenStreetMap", 12, "semi", Color(ink, 0.7))
	UI.anchor(osm, 1, 1, 1, 1, -330, -70, -80, -50)
	osm.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	big_ui.add_child(osm)
	# joy kartasi (sichqoncha ostida): nomi + ochiq/yopiq va ish vaqti
	big_card = glass(Vector4(14, 8, 14, 9), Color(0.04, 0.06, 0.09, 0.45)) if STYLE == "shisha" else paper(Vector4(14, 8, 14, 9))
	big_card.visible = false
	big_ui.add_child(big_card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 1)
	big_card.add_child(cv)
	big_card_t = plbl("", 16, "bold", ink)
	cv.add_child(big_card_t)
	big_card_s = plbl("", 13, "semi", GREEN)
	cv.add_child(big_card_s)

var big_title: Label

## Shisha katta xarita: chap tepada qidiruv, tepada tuman nomi, chapda qatlam belgilari,
## o'ng tepada vazifa, o'ng pastda masshtab; joy kartasi sichqoncha ostida. Matn kam, belgilar ko'p.
func _build_bigui_shisha() -> void:
	big_ui = Control.new()
	big_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	big_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	big_ui.visible = false
	add_child(big_ui)
	var sp := FrostPanel.new(Vector4(22, 8, 22, 8))
	sp.mouse_filter = Control.MOUSE_FILTER_STOP
	UI.anchor(sp, 0, 0, 0, 0, SM - 8, SM - 8, SM + 352, SM + 44)
	big_ui.add_child(sp)
	var sr := HBoxContainer.new()
	sr.add_theme_constant_override("separation", 10)
	sp.add_child(sr)
	sr.add_child(Icon.new("search", WHITE, 20.0))
	big_search = LineEdit.new()
	big_search.placeholder_text = Lang.t("Qidirish")
	big_search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	big_search.add_theme_font_override("font", UI.body_font(500))
	big_search.add_theme_font_size_override("font_size", 16)
	big_search.add_theme_color_override("font_color", WHITE)
	big_search.add_theme_color_override("font_placeholder_color", Color(1, 1, 1, 0.55))
	big_search.add_theme_color_override("caret_color", ICE)
	for st in ["normal", "focus"]:
		big_search.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	big_search.text_changed.connect(func(_t): _big_search_update())
	big_search.text_submitted.connect(func(_t):
		if big_results.get_child_count() > 0:
			(big_results.get_child(0) as Button).pressed.emit())
	sr.add_child(big_search)
	big_results = VBoxContainer.new()
	big_results.add_theme_constant_override("separation", 2)
	UI.anchor(big_results, 0, 0, 0, 0, SM + 8, SM + 56, SM + 352, SM + 360)
	big_ui.add_child(big_results)
	# tuman nomi (xarita markazidagi) va masshtab darajasi
	var tt := VBoxContainer.new()
	tt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tt.add_theme_constant_override("separation", 4)
	UI.anchor(tt, 0.5, 0, 0.5, 0, -400, SM - 4, 400, SM + 80)
	big_ui.add_child(tt)
	big_title = lbl("", 30, "body", WHITE)
	big_title.add_theme_font_override("font", UI.body_font(300))
	big_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tt.add_child(big_title)
	big_zoom_l = lbl("", 14, "body", Color(1, 1, 1, 0.7))
	big_zoom_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tt.add_child(big_zoom_l)
	# chapda: qatlamlar (belgi; nomi sichqoncha ustida)
	var lc := VBoxContainer.new()
	lc.add_theme_constant_override("separation", 12)
	UI.anchor(lc, 0, 0.5, 0, 0.5, SM, -110, SM + 48, 110)
	big_ui.add_child(lc)
	for it in [["pin", "Joylar", "show_poi"], ["metro", "Metro", "show_metro"], ["dist", "Tumanlar", "show_districts"]]:
		var b := RoundBtn.new(it[0], Lang.t(it[1]), true)
		b.button_pressed = bool(bigmap.get(it[2]))
		var key: String = it[2]
		b.toggled.connect(func(on): bigmap.set(key, on); bigmap.queue_redraw())
		lc.add_child(b)
	# o'ng pastda: yaqinlashtirish, uzoqlashtirish, men qayerdaman, belgini o'chirish
	var rc := VBoxContainer.new()
	rc.add_theme_constant_override("separation", 12)
	UI.anchor(rc, 1, 1, 1, 1, -SM - 48, -SM - 48 * 4 - 36, -SM, -SM)
	big_ui.add_child(rc)
	var zi := RoundBtn.new("plus", Lang.t("Yaqinlashtirish"))
	zi.pressed.connect(func(): bigmap.zoom = minf(bigmap.zoom * 1.3, 6.0); bigmap.queue_redraw())
	rc.add_child(zi)
	var zo := RoundBtn.new("minus", Lang.t("Uzoqlashtirish"))
	zo.pressed.connect(func(): bigmap.zoom = maxf(bigmap.zoom / 1.3, 0.3); bigmap.queue_redraw())
	rc.add_child(zo)
	var me := RoundBtn.new("locate", Lang.t("Men qayerdaman"))
	me.pressed.connect(func():
		var pp: Vector3 = main.player_pos()
		bigmap.pan = Vector2(pp.x, pp.z))
	rc.add_child(me)
	var clr := RoundBtn.new("close", Lang.t("Belgini o'chirish"))
	clr.pressed.connect(func():
		if main.waypoint != null:
			main.set_waypoint(main.waypoint))
	rc.add_child(clr)
	# o'ng tepa: faol vazifa
	var tp := FrostPanel.new(Vector4(14, 10, 24, 10))
	UI.anchor(tp, 1, 0, 1, 0, -SM - 560, SM - 8, -SM + 8, SM + 44)
	tp.size_flags_horizontal = Control.SIZE_SHRINK_END
	big_ui.add_child(tp)
	var tr := HBoxContainer.new()
	tr.add_theme_constant_override("separation", 10)
	tr.alignment = BoxContainer.ALIGNMENT_END
	tp.add_child(tr)
	tr.add_child(IceDot.new("flag", 28.0))
	big_task = rich(15, "bold", 0, WHITE, true)
	big_task.autowrap_mode = TextServer.AUTOWRAP_OFF
	big_task.custom_minimum_size.x = 440
	big_task.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tr.add_child(big_task)
	# pastda: M = yopish
	var kh := HBoxContainer.new()
	kh.add_theme_constant_override("separation", 10)
	kh.alignment = BoxContainer.ALIGNMENT_CENTER
	kh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.anchor(kh, 0.5, 1, 0.5, 1, -80, -SM - 26, 80, -SM + 2)
	big_ui.add_child(kh)
	var kp := PanelContainer.new()
	var ks := StyleBoxFlat.new()
	ks.bg_color = Color(1, 1, 1, 0.0)
	ks.border_color = Color(1, 1, 1, 0.5)
	ks.set_border_width_all(1)
	ks.set_corner_radius_all(6)
	ks.content_margin_left = 7
	ks.content_margin_right = 7
	kp.add_theme_stylebox_override("panel", ks)
	kp.add_child(lbl(_key("map"), 13, "bold", Color(1, 1, 1, 0.75)))
	kh.add_child(kp)
	kh.add_child(Icon.new("close", Color(1, 1, 1, 0.7), 16.0))
	var osm := plbl("© OpenStreetMap", 11, "semi", Color(1, 1, 1, 0.45))
	UI.anchor(osm, 0, 1, 0, 1, SM, -SM - 14, SM + 240, -SM + 2)
	big_ui.add_child(osm)
	if FrostPanel.lavha:
		_big_board_extras()
	# joy kartasi (sichqoncha ostida): nomi, ish vaqti, masofa
	big_card = FrostPanel.new(Vector4(18, 14, 22, 16), Color(0.047, 0.07, 0.1, 0.46), 20.0)
	big_card.visible = false
	big_ui.add_child(big_card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	big_card.add_child(cv)
	big_card_t = lbl("", 18, "bold", WHITE)
	cv.add_child(big_card_t)
	big_card_s = lbl("", 14, "semi", GREEN)
	cv.add_child(big_card_s)

var big_city_l: Label
var big_found_l: Label
var big_here: Control
## M xarita taxtasi qo'shimchalari (157, 161, 163): chap pastda oq ustun (shahar, tuman, kashf foizi),
## o'yinchi yonida "SIZ SHU YERDASIZ" qizil yorliq, o'ng tepada shimol kompasi.
func _big_board_extras() -> void:
	var col := Plate.new(Vector4(20, 14, 24, 14), true, 4)
	UI.anchor(col, 0, 1, 0, 1, SM - 8, -SM - 150, SM + 300, -SM - 26)
	big_ui.add_child(col)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	col.add_child(v)
	var t := Label.new()
	t.text = "TOSHKENT SHAHRI"
	t.add_theme_font_override("font", UI.hud_font("title"))
	t.add_theme_font_size_override("font_size", 18)
	t.add_theme_color_override("font_color", COB_D)
	v.add_child(t)
	big_city_l = Label.new()
	big_city_l.add_theme_font_override("font", UI.body_font(600))
	big_city_l.add_theme_font_size_override("font_size", 15)
	big_city_l.add_theme_color_override("font_color", Color(COB_D, 0.85))
	v.add_child(big_city_l)
	big_found_l = Label.new()
	big_found_l.add_theme_font_override("font", UI.hud_font("num"))
	big_found_l.add_theme_font_size_override("font_size", 14)
	big_found_l.add_theme_color_override("font_color", Color(COB_D, 0.75))
	v.add_child(big_found_l)
	big_here = _HereTag.new()
	big_ui.add_child(big_here)
	var nc := _NorthDisc.new()
	UI.anchor(nc, 1, 0, 1, 0, -SM - 64, SM + 64, -SM - 8, SM + 120)
	big_ui.add_child(nc)

class _HereTag extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(190, 34)
	func _draw() -> void:
		var f := UI.hud_font("title")
		draw_rect(Rect2(Vector2(14, 0), Vector2(176, 30)), LRED)
		draw_colored_polygon(PackedVector2Array([Vector2(0, 15), Vector2(15, 7), Vector2(15, 23)]), LRED)
		draw_string(f, Vector2(24, 21), "SIZ SHU YERDASIZ", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)

class _NorthDisc extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := size * 0.5
		draw_circle(c + Vector2(0, 3), 26.0, Color(0, 0, 0, 0.25))
		draw_circle(c, 26.0, ENAMEL)
		draw_arc(c, 21.0, 0, TAU, 32, COB, 2.0, true)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -19), c + Vector2(6, -6), c + Vector2(-6, -6)]), LRED)
		var f := UI.hud_font("title")
		var w := f.get_string_size("N", HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_string(f, c + Vector2(-w * 0.5, 12), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, COB_D)

func _big_btn(t: String, cb: Callable) -> Button:
	var ink := WHITE if STYLE == "shisha" else INKB
	var b := Button.new()
	b.text = Lang.t(t)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", UI.hud_font("semi"))
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", ink)
	b.add_theme_color_override("font_hover_color", ICE if STYLE == "shisha" else Color(0.6, 0.18, 0.08))
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(ink, 0.06)
	bs.set_corner_radius_all(3)
	bs.content_margin_left = 10
	bs.content_margin_right = 10
	bs.content_margin_top = 4
	bs.content_margin_bottom = 4
	b.add_theme_stylebox_override("normal", bs)
	var bh := bs.duplicate() as StyleBoxFlat
	bh.bg_color = Color(ink, 0.15)
	b.add_theme_stylebox_override("hover", bh)
	b.add_theme_stylebox_override("pressed", bh)
	b.pressed.connect(cb)
	return b

func _big_search_update() -> void:
	for c in big_results.get_children():
		big_results.remove_child(c)
		c.queue_free()
	var q := big_search.text.strip_edges().to_lower()
	if q.length() < 2:
		return
	var n := 0
	for pz in main.poi_list():
		var nm: String = Lang.t(pz["name"])
		if q in nm.to_lower():
			var pos: Vector2 = pz["pos"]
			big_results.add_child(_big_btn("•  " + nm, func():
				bigmap.pan = pos
				bigmap.zoom = maxf(bigmap.zoom, 2.0)
				main.set_waypoint(pos)
				big_search.release_focus()))
			n += 1
			if n >= 6:
				break

func _big_update() -> void:
	if big_here != null:
		var pp: Vector3 = main.player_pos()
		var sp: Vector2 = bigmap.mp(pp.x, pp.z) + bigmap.global_position - big_ui.global_position
		big_here.position = sp + Vector2(16, -15)
		var st = main.state
		big_city_l.text = _last_dist if _last_dist != "" else ""
		var tot: int = maxi(1, main.city.labels.size()) if main.real_map else 12
		big_found_l.text = "Kashf qilingan: %d%%" % clampi(int(round(100.0 * float(st.seen_dist.size()) / float(tot))), 0, 100)
	var z: float = bigmap.zoom
	big_zoom_l.text = Lang.t("Shahar") if z < 1.6 else (Lang.t("Tuman") if z < 3.5 else Lang.t("Mahalla"))
	if STYLE == "shisha":
		var bt: String = String(_task_bb(_last_task, "#9fdcff")[0]) if _last_task != "" else Lang.t("Hozircha vazifa yo'q")
		big_task.text = "%s   [color=#ffffffb0]%s[/color]" % [bt, _route_left()]
		bigmap.night_k = main.weather.night_factor(main.state.hour)
		if main.story != null:
			var dn := String(main.story.district(bigmap.pan)).to_upper()
			# uzun nom o'ng tepadagi vazifa qatoriga tegmasin: kichikroq va zichroq
			big_title.text = ("  " if dn.length() <= 14 else " ").join(dn.split(""))
			big_title.add_theme_font_size_override("font_size", 30 if dn.length() <= 14 else 22)
		big_zoom_l.text = Lang.t("Shahar") if z < 1.6 else (Lang.t("Tuman") if z < 3.5 else Lang.t("Mahalla"))
	else:
		big_task.text = ("%s\n[color=#9fdcff]%s[/color]" if STYLE == "shisha" else "%s\n[color=#8a3a1a]%s[/color]") % [_task_bb(_last_task, "#9fdcff" if STYLE == "shisha" else "#1d4f8a")[0] if _last_task != "" else Lang.t("Hozircha vazifa yo'q"), main.nav_text()]
	var night: float = main.weather.night_factor(main.state.hour)
	if big_tex != null:
		(big_tex.material as ShaderMaterial).set_shader_parameter("night", night)
	if STYLE != "shisha":
		(big_back.material as ShaderMaterial).set_shader_parameter("night", night)
		(big_folds as PaperFolds).night = night
	else:
		_big_feather()
	var cl := {}
	if main.interiors != null:
		for pz in main.poi_list():
			var id: String = pz.get("id", "")
			if main.interiors.has_room(id) and not main.interiors.is_open(id):
				cl[id] = true
	bigmap.closed = cl
	var h: Dictionary = bigmap.hover
	big_card.visible = not h.is_empty()
	if not h.is_empty():
		var id: String = h.get("id", "")
		if STYLE == "shisha":
			big_card_t.add_theme_color_override("font_color", WHITE)
		big_card_t.text = Lang.t(h["name"])
		if main.interiors != null and main.interiors.has_room(id):
			var hr: Array = main.interiors.ROOMS[id]["h"]
			var op: bool = main.interiors.is_open(id)
			big_card_s.text = "%s  %02d:00–%02d:00" % ["●" if op else "○", int(hr[0]), int(hr[1]) % 24]
			big_card_s.add_theme_color_override("font_color", (GREEN if op else RED) if STYLE == "shisha" else (Color(0.15, 0.5, 0.22) if op else Color(0.7, 0.15, 0.1)))
		else:
			big_card_s.text = "→ " + Lang.t("yo'l")
			big_card_s.add_theme_color_override("font_color", Color(0.12, 0.3, 0.55) if STYLE != "shisha" else ICE)
		if STYLE == "shisha":
			var pp: Vector3 = main.player_pos()
			var dd: float = Vector2(pp.x, pp.z).distance_to(h["pos"])
			big_card_s.text += "   ·   " + (("%d m" % int(dd)) if dd < 1000.0 else ("%.1f km" % (dd / 1000.0)).replace(".", ","))
		big_card.position = bigmap.global_position - big_ui.global_position + bigmap.hover_pos + Vector2(18, 12)

func toggle_bigmap() -> bool:
	var on: bool = not big_mask.visible
	for n in [big_back, big_shadow, big_mask, big_folds, big_ui]:
		(n as CanvasItem).visible = on
	bigmap.visible = on
	if not on:
		big_search.release_focus()
	for n in [map_box, street_box, cluster, right_top, spd_box, sig_icon, help_box, feed, needs_box]:
		(n as CanvasItem).visible = not on
	if strip != null:
		strip.visible = not on
	if ribbon != null:
		ribbon.visible = not on
	if on:
		var p: Vector3 = main.player_pos()
		bigmap.pan = Vector2(p.x, p.z)
		bigmap.zoom = 1.0
		for n in [big_mask, big_folds, big_shadow, big_ui]:
			(n as CanvasItem).modulate.a = 0.0
			create_tween().tween_property(n, "modulate:a", 1.0, 0.22)
		if FrostPanel.lavha:
			# 175: taxta tepadan tushib keladi
			for n in [big_ui, big_folds]:
				var c := n as Control
				c.position.y = -26.0
				create_tween().tween_property(c, "position:y", 0.0, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		Sound.ui("ui_open", -8.0)
	return on

## Xabar: chap tepada chapdan suzib kiradi (eng ko'pi 3 ta, 4 soniyada yo'qoladi).
## Sarlavha so'z emas, turi belgisi: tanga (pul), SMS (yuboruvchi ismi), ogohlantirish, bayroq (vazifa), ma'lumot.
## Bugungi kundalik (pauza "Bugun" kartasi): kunning muhim xabarlari, o'yin vaqti bilan.
var diary: Array = []
var _diary_day := -1
func _diary_add(kind: String, who: String, t: String) -> void:
	if main == null or main.state == null:
		return
	var st = main.state
	if int(st.day) != _diary_day:
		diary.clear()
		_diary_day = int(st.day)
	if not diary.is_empty() and String(diary[-1][3]) == t:
		return
	diary.append([float(st.hour), kind, who, t])
	if diary.size() > 12:
		diary.pop_front()

## Obro' o'zgarsa 4 s nuqtalar ko'rinadi, yangi nuqta bir zum kattalashadi.
func _rep_update() -> void:
	if rep_dots == null:
		return
	var r := int(main.state.rep)
	var dt := get_process_delta_time()
	_rep_t = maxf(0.0, _rep_t - dt)
	if r != _last_rep:
		if _last_rep != -99999:
			_rep_t = 4.0
			if RepDots.level(r) > RepDots.level(_last_rep):
				rep_dots.pulse = 1.0
		_last_rep = r
		rep_dots.rep = r
	if rep_dots.pulse > 0.0:
		rep_dots.pulse = maxf(0.0, rep_dots.pulse - dt * 2.0)
	if rep_row.visible:
		rep_dots.queue_redraw()

## Kasallik va kam sog'liq uchun xotirjam tibbiy eslatmalar (bir marta).
func _health_alerts(health: float, in_car: bool) -> void:
	var sk := int(main.state.sick)
	if _last_sick < 0:
		_last_sick = sk
	elif sk > _last_sick:
		toast(Lang.t("Shamolladingiz: dorixona yoki poliklinikaga boring. Telefon → Shifo."), Color(0.62, 0.88, 1.0))
	_last_sick = sk
	var low: bool = (float(main.cur_health()) / 100.0 if in_car else health) < 0.25
	if low and not _low_warned and not in_car:
		toast(Lang.t("Sog'lig'ingiz past. 103 ga qo'ng'iroq qiling yoki kasalxonaga boring."), Color(0.62, 0.88, 1.0))
	_low_warned = low

## Jarohat og'ir bo'lsa yurak urishi eshitiladi (urish paytiga mos).
func _heart_sound(hurt: float) -> void:
	var ph := fmod(_beat_t * 1.25, 1.0)
	if hurt > 0.45 and ph < _beat_ph and not bigmap.visible:
		Sound.ui("heartbeat", lerpf(-16.0, -7.0, clampf((hurt - 0.45) / 0.55, 0.0, 1.0)))
	_beat_ph = ph

## Xato xabarimi (pul yetmaydi, yopiq...): xavf emas, shuning uchun xotirjam ko'rsatiladi (shisha maslahati 98).
static func calm_error(t: String) -> bool:
	var lo := t.to_lower()
	for w in ["politsiya", "qidiruv", "jarima", "yong'in", "xavf", "radar"]:
		if w in lo:
			return false
	for w in ["yetmaydi", "yetarli emas", "kerak", "mumkin emas", "yopiq", "ochiq emas", "topilmadi", "bo'lmaydi", "yo'q", "avval "]:
		if w in lo:
			return true
	return false

func toast(t: String, color := UI.NEON) -> void:
	t = Lang.g(t)
	toast_l.text = t
	toast_t = 3.5
	_still_t = 4.0
	var kind := "info"
	var ic := P("acc")
	var who := ""
	if color.r > 0.9 and color.g < 0.6:
		kind = "warn"
		ic = RED
		if calm_error(t):
			kind = "calm"
			ic = CALM
	elif color.b > 0.9 and color.g < 0.9:
		ic = BLUE
	if "so'm" in t and ("+" in t or "sovg'a" in t.to_lower()):
		kind = "coin"
		ic = GREEN
	elif t.begins_with("\""):
		kind = "talk"
		ic = MUTED
	elif t.begins_with("Vazifa") or t.begins_with("Missiya"):
		kind = "flag"
	elif t.find(": ") > 0 and t.find(": ") < 22 and kind != "calm":
		kind = "sms"
		who = t.substr(0, t.find(": "))
		t = t.substr(t.find(": ") + 2)
		ic = BLUE
	_diary_add(kind, who, t)
	for c in feed.get_children():
		if c.get_meta("text", "") == t:
			c.set_meta("t", 4.0)
			return
	if _snd_t <= 0.0:
		if kind == "sms":
			Sound.ui("phone_ping", -9.0)
			_snd_t = 0.8
		elif kind == "warn":
			Sound.ui("ui_error", -12.0)
			_snd_t = 0.8
		elif kind == "calm":
			Sound.ui("ui_back", -14.0)
			_snd_t = 0.8
	if neo != null:
		neo.toast(who, t, HudNeo.C_HP if kind == "coin" else (HudNeo.C_RED if kind == "warn" else (HudNeo.C_GOLD if kind == "flag" else HudNeo.C_CYAN)))
		return
	if STYLE == "shisha":
		_toast_shisha(kind, who, t)
		return
	var wrap := MarginContainer.new()
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.set_meta("text", t)
	wrap.set_meta("t", 4.0)
	var item := glass(Vector4(14, 9, 14, 10), Color(0, 0, 0, 0.42) if STYLE == "minimal" else Color(0, 0, 0, -1), false)
	item.custom_minimum_size.x = 360
	wrap.add_child(item)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	item.add_child(hb)
	var ib := Icon.new(kind, ic, 28.0)
	ib.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hb.add_child(ib)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 1)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(tv)
	if who != "":
		tv.add_child(lbl(who, 13, "bold", ic))
	var tl := lbl(t, 15, "semi", P("txt") if STYLE != "minimal" else WHITE)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tl.custom_minimum_size.x = 290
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

## Shisha: bir vaqtda faqat bitta xabar, belgi + juda qisqa matn, 3 soniyada yo'qoladi.
func _toast_shisha(kind: String, who: String, t: String) -> void:
	for c in feed.get_children():
		feed.remove_child(c)
		c.queue_free()
	var short := t if t.length() <= 46 else t.substr(0, 44).strip_edges() + "…"
	var item := FrostPanel.new(Vector4(20, 12, 26, 14))
	item.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	item.set_meta("text", t)
	item.set_meta("t", 3.0)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	item.add_child(hb)
	var ic: String = {"sms": "chat", "talk": "chat", "coin": "coin", "warn": "warn", "flag": "flag", "calm": "info"}.get(kind, "info")
	var col := RED if kind == "warn" else (GREEN if kind == "coin" else (CALM if kind == "calm" else WHITE))
	hb.add_child(Icon.new(ic, col, 20.0))
	if who != "":
		hb.add_child(lbl(who, 15, "bold", WHITE))
	var tl := lbl(short, 15, "body", Color(1, 1, 1, 0.88))
	tl.add_theme_font_override("font", UI.body_font(500))
	hb.add_child(tl)
	var tln := TimerLine.new()
	tln.name = "TL"
	tln.custom_minimum_size = Vector2(0, 2)
	tln.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	item.modulate.a = 0.0
	feed.add_child(item)
	# taymer chizig'i panel ichida pastda (konteyner joylashuvidan tashqarida)
	var hold := Control.new()
	hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hold.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	item.add_child(hold)
	hold.add_child(tln)
	UI.anchor(tln, 0, 1, 1, 1, 4, -1, -4, 1)
	var tw := item.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(item, "modulate:a", 1.0, 0.2)

func set_hint(t: String) -> void:
	hint_l.text = t
	_hint_t = 0.5

## Yaqindagi odamning gapi: past markazda subtitr, kim gapirgani oltin. Bir vaqtda bitta.
func overhear(who: String, text: String, dur := 3.6) -> bool:
	if _talk_t > dur - 1.4:
		return false
	talk_who.text = who
	talk_l.text = "[color=#f5c457]%s:[/color] %s" % [who, _esc(Lang.g(text))]
	_talk_t = dur
	return true

static func _esc(s: String) -> String:
	return s.replace("[", "(").replace("]", ")")

## "E: Uy va garaj" -> kalit E, harakat belgisi (eshik, o'rindiq, mashina, gap, pul, qo'l), qisqa yozuv.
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
	var low := s.to_lower()
	var ik := "hand"
	if "o'tir" in low or "joy" in low and "yot" in low:
		ik = "seat"
	elif "mashina" in low or "haydash" in low or "rul" in low:
		ik = "car"
	elif "kirish" in low or "eshik" in low or "chiqish" in low or "kir" == low.substr(0, 3):
		ik = "door"
	elif "gapla" in low or "salom" in low or "so'ra" in low:
		ik = "talk"
	elif "sotib" in low or "to'la" in low or "pul" in low or "narx" in low:
		ik = "coin"
	prompt_icon.kind = ik
	prompt_icon.col = P("acc") if STYLE != "minimal" else WHITE
	prompt_icon.queue_redraw()
	prompt_box.visible = t != ""

func _key(a: String) -> String:
	return main.settings.key_name(a)

## Vazifa matni: "Vazifa:" olib tashlanadi, qavsdagi izoh yordam qutisiga ketadi, joy nomi ajralib turadi.
func _task_bb(t: String, place_col := "") -> Array:
	if place_col == "":
		place_col = ("#7ab8ff" if STYLE != "shisha" else "#9fe3ff") if STYLE != "tablo" else "#ffffff"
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
			s = s.substr(0, j) + "[color=" + place_col + "]" + s.substr(j, e - j) + "[/color]" + s.substr(e)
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

## Hamyon "qimirlashi": pul o'zgarganda tanga belgisi silkinadi.
func _wiggle() -> void:
	if coin_icon == null:
		return
	coin_icon.pivot_offset = coin_icon.size / 2.0
	var tw := coin_icon.create_tween()
	tw.tween_property(coin_icon, "rotation", 0.35, 0.07)
	tw.tween_property(coin_icon, "rotation", -0.28, 0.1)
	tw.tween_property(coin_icon, "rotation", 0.12, 0.08)
	tw.tween_property(coin_icon, "rotation", 0.0, 0.08)

var dmg_sil: DamageSil
var top_line: PanelContainer
var top_ico
var top_txt: Label
var _last_hp := 100.0
var _dmg_t := 0.0

## Tepadagi bitta qator: [ikonka, matn] yoki bo'sh.
func top_info() -> Array:
	if main.get("crash") != null and main.crash.info() != "":
		return ["route", main.crash.info()]
	var j = main.jobs
	if j != null and String(j.kind) == "taxi" and int(j.cur) == 1 and j.stages.size() > 1:
		var pp: Vector3 = main.player_pos()
		var b: Vector2 = j.stages[1]["pos"]
		var a: Vector2 = j.stages[0]["pos"]
		var total := maxf(1.0, a.distance_to(b))
		var left := Vector2(pp.x, pp.z).distance_to(b)
		var k := clampf(1.0 - left / total, 0.0, 1.0)
		var fare := int((12000 + (int(j.pay) - 12000) * k) / 100.0) * 100
		return ["taxi", "%s so'm  ·  %.1f km qoldi" % [UI.fmt(fare), left / 1000.0]]
	if j != null and String(j.kind) == "damoq" and int(j.cur) < j.stages.size():
		return ["route", "Keyingi bekat  ·  %d / %d" % [int(j.cur) + 1, j.stages.size()]]
	var bs = main.city.get("buses") if main.city != null else null
	if bs != null and bs.riding != null:
		var rt: Dictionary = bs.route_of(bs.riding)
		return ["route", "№%s  ·  Keyingi bekat: %s" % [String(rt.get("ref", "")), bs.next_stop_name()]]
	if main.transport != null and main.mode == "foot":
		var pl: Array = main.transport.plan_line()
		if not pl.is_empty():
			return pl
	var I = main.interiors
	if I != null and I.inside == "metro" and I.metro != null and String(I.metro.stage) == "ride":
		return ["metro", "Keyingi bekat  ·  " + String(I.metro.name_of(int(I.metro.dest)))]
	return []

func _top_line_update() -> void:
	if top_line == null:
		return
	var info := top_info()
	var on := not info.is_empty() and not bigmap.visible
	if on:
		if top_ico.kind != String(info[0]):
			top_ico.kind = String(info[0])
			top_ico.queue_redraw()
		top_txt.text = String(info[1])
		if not top_line.visible:
			top_line.visible = true
			Glass.appear(top_line, 0.0, -8.0)
	elif top_line.visible:
		top_line.visible = false

func refresh() -> void:
	var st = main.state
	var hs: Dictionary = main.settings.data
	if st.money != _last_money:
		if _last_money >= 0:
			var d: int = st.money - _last_money
			money_add.text = ("+" if d > 0 else "−") + UI.fmt(absi(d))
			money_add.add_theme_color_override("font_color", GREEN if d > 0 else RED)
			_add_t = 3.0
			_wiggle()
		else:
			_money_shown = float(st.money)
		_last_money = st.money
	money_l.text = UI.fmt(int(round(_money_shown)))
	var jt: String = main.jobs.task_text()
	var raw: String = jt if jt != "" else main.free_task_text()
	var tb := _task_bb(raw)
	if raw != _last_task:
		if _last_task != "" and raw != "":
			done_l.text = "[s]" + String(_task_bb(_last_task)[0]) + "[/s]"
			_done_t = 3.5
		_last_task = raw
		_task_t = 6.0
	task_l.text = tb[0]
	nav_l.text = main.nav_text() if STYLE != "shisha" else _route_left()
	if STYLE == "shisha":
		var plain := RegEx.create_from_string("\\[[^\\]]*\\]").sub(String(tb[0]), "", true)
		task_l.custom_minimum_size.x = minf(UI.body_font(800).get_string_size(plain, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 4.0, 460.0)
		map.night_k = main.weather.night_factor(st.hour)
	var w: int = main.police.wanted
	if w > stars.n:
		stars.flash = 2.0
	stars.n = w
	stars.visible = w > 0
	stars.queue_redraw()
	map_frame.wanted = w
	var h := int(st.hour)
	var mi := int((st.hour - h) * 60.0)
	clock_l.text = "%02d:%02d" % [h, mi]
	day_l.text = str(st.day)
	if STYLE == "shisha" and main.menus:
		# ob-havo + soat + harorat bitta qatorda (50-maslahat)
		day_l.text = "%d°" % main.menus._temp()
		day_l.visible = true
	wx.w = String(main.weather.weather)
	wx.night = main.weather.night_factor(st.hour) > 0.5
	wx.queue_redraw()
	var in_car: bool = main.mode == "car"
	var inside: bool = main.interiors != null and main.interiors.inside != ""
	var cockpit: bool = in_car and int(main.cam_mode) == 2
	var spd_want: bool = in_car and hs.get("hud_speedo", true) and not inside and not bigmap.visible and not cockpit
	if lav_gauge != null:
		_spd_show(spd_want)
	else:
		spd_box.visible = spd_want
	_update_sig(in_car and hs.get("hud_signal", true))
	var health := 1.0
	if in_car:
		spd.kmh = absf(main.car.v) * 3.6
		spd.limit = _limit
		spd.fuel = main.cur_fuel() / float(main.car.spec["tank"])
		spd.gear = int(main.radio.eng.gear) if main.radio != null and main.radio.get("eng") != null else 1
		if main.car.v < -0.5:
			spd.gear = 0
		spd.dmg = int(main.cur_health()) < 60
		spd.flat = bool(st.flat)
		spd.queue_redraw()
		if lav_gauge != null and spd_box.visible:
			_lav_feed(get_process_delta_time())
		elif lav_gauge != null:
			_lav_belt = 0.0
		if dmg_sil:
			var hp: float = main.cur_health()
			if hp < _last_hp - 0.5:
				_dmg_t = 3.0
				dmg_sil.zone = main.car_hit_zone()
			_last_hp = hp
			_dmg_t -= get_process_delta_time()
			dmg_sil.hp = hp
			dmg_sil.flat = bool(st.flat)
			dmg_sil.flash = _dmg_t
			dmg_sil.visible = spd_box.visible and (_dmg_t > 0.0 or hp < 60.0 or bool(st.flat))
			dmg_sil.modulate.a = 1.0 if _dmg_t > 0.0 else 0.55
			if dmg_sil.visible:
				dmg_sil.queue_redraw()
		health = main.cur_health() / 100.0
	else:
		health = minf(1.0 - 0.3 * float(st.sick), float(st.hp) / 100.0)
		if dmg_sil:
			dmg_sil.visible = false
	_top_line_update()
	var energy := float(st.energy) / 100.0
	var food := float(st.hunger) / 100.0
	var vals := {"heart": health, "pillow": energy, "piyola": food}
	var beat := pow(maxf(0.0, sin(_beat_t * TAU * 1.25)), 6.0)
	for k in needs:
		var n: Need = needs[k]
		n.v = vals[k]
		n.visible = vals[k] < 0.35 or (k == "heart" and int(st.sick) > 0)
		if k == "heart":
			# kasallik/jarohat: yurak belgisi urib turadi (shisha maslahati 90)
			var pul := beat * (0.16 if (health < 0.45 or int(st.sick) > 0) else 0.0)
			n.pivot_offset = n.size * 0.5
			n.scale = Vector2.ONE * (1.0 + pul)
		n.queue_redraw()
	_health_alerts(health, in_car)
	_rep_update()
	# sog'liq kam: ranglar oqaradi, yurak urishi; charchoq/ochlik: chetlar qorayadi
	var hurt := clampf((0.45 - health) / 0.45, 0.0, 1.0) if not in_car else 0.0
	var tired := maxf(clampf((0.25 - energy) / 0.25, 0.0, 1.0), clampf((0.18 - food) / 0.18, 0.0, 1.0) * 0.6)
	var em := edge.material as ShaderMaterial
	em.set_shader_parameter("hurt", hurt)
	em.set_shader_parameter("tired", tired)
	em.set_shader_parameter("beat", beat)
	_heart_sound(hurt)
	edge.visible = (hurt > 0.01 or tired > 0.01) and not bigmap.visible
	var night: float = main.weather.night_factor(st.hour)
	if map_tex != null:
		(map_tex.material as ShaderMaterial).set_shader_parameter("night", night)
	var still := _still_t > 3.0
	if not bigmap.visible:
		var show_map: bool = hs.get("hud_map", true)
		if STYLE == "minimal":
			show_map = show_map and (in_car or main.target != null or still)
		map_box.visible = show_map
		var ctx := STYLE in ["minimal", "shisha"]
		street_box.visible = hs.get("hud_map", true) and (not ctx or still or _street_show > 0.0)
		if ctx:
			money_row.visible = _add_t > 0.0 or still
			if rep_row:
				rep_row.visible = _rep_t > 0.0 or still
			clock_row.visible = still
			task_panel.visible = raw != "" and (_task_t > 0.0 or still or (STYLE == "shisha" and main.target != null))
			if lav_gauge != null:
				(money_row.get_parent() as CanvasItem).visible = money_row.visible
				(clock_row.get_parent() as CanvasItem).visible = clock_row.visible
		else:
			money_row.visible = true
			clock_row.visible = true
			task_panel.visible = raw != ""
	map.rotate_map = hs.get("map_rotate", true)
	prison_l.text = "%s\n%d s" % [Lang.t("Qamoqxonada").to_upper(), int(main.in_prison)] if main.in_prison > 0.0 else ""
	if hs.get("show_fps", false):
		# tezlik ko'rsatkichi (master 27): FPS, kadr vaqti, RAM
		fps_l.text = "%d FPS · %.1f ms · %d MB" % [Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, int(OS.get_static_memory_usage() / 1048576)]
	else:
		fps_l.text = ""
	var tut: bool = hs.get("hud_help", true) and int(main.state.tut) < 5
	help_l.text = "%s telefon · %s xarita · %s mashina · %s harakat · %s kamera · %s radio · %s menyu" % [
		_key("phone"), _key("map"), _key("enter_car"), _key("interact"), _key("camera"), _key("radio"), _key("menu")] if tut else ""
	if tb[1] != "" and hint_l.text == "":
		help_l.text = String(tb[1]).substr(0, 1).to_upper() + String(tb[1]).substr(1) + ("\n" + help_l.text if help_l.text != "" else "")
	help_box.visible = (hint_l.text != "" or help_l.text != "") and not bigmap.visible
	help_l.visible = help_l.text != ""
	hint_l.visible = hint_l.text != ""
	# kechasi xiraroq; dialog, menyu va sahnalarda HUD butunlay yashirinadi; ichkarida xarita kichikroq
	modulate = Color(1, 1, 1, (1.0 - 0.12 * night) * _dlg_fade)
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
	if s != where_l.text:
		_street_show = 4.0
	where_l.text = s
	var a := ""
	if main.story != null:
		a = main.story.district(p2)
	area_l.text = (a.to_upper() if STYLE != "shisha" else a) if a != s else ""
	if a != "":
		_dist_col = district_accent(a)
		area_l.add_theme_color_override("font_color", Color(WHITE.lerp(_dist_col, 0.55), 0.85))
		if dist_line != null:
			dist_line.color = Color(_dist_col, 0.75)
	if a != "" and a != _last_dist:
		if _last_dist != "":
			district_reveal(a)
		_last_dist = a
	if a != "" and not (a in main.state.seen_dist):
		main.state.seen_dist.append(a)

## Tuman urg'u rangi (shisha maslahati 53): har tumanning o'z mayin rangi, faqat tuman nomi,
## tuman kartasi chizig'i va ko'cha nomi ostidagi chiziqda. Yo'l va vazifa rangi doim havorang qoladi.
const DIST_ACCENT := [["chilonzor", Color(0.42, 0.86, 0.82)], ["yunusobod", Color(0.55, 0.9, 0.55)],
	["mirzo ulug", Color(0.55, 0.7, 1.0)], ["shayxontohur", Color(0.98, 0.78, 0.45)], ["eski shahar", Color(0.98, 0.78, 0.45)],
	["chorsu", Color(0.98, 0.72, 0.42)], ["olmazor", Color(0.75, 0.9, 0.5)], ["yakkasaroy", Color(1.0, 0.66, 0.7)],
	["mirobod", Color(1.0, 0.82, 0.5)], ["sergeli", Color(0.85, 0.75, 1.0)], ["yashnobod", Color(0.6, 0.85, 1.0)],
	["bektemir", Color(0.8, 0.85, 0.65)], ["uchtepa", Color(0.5, 0.88, 0.9)], ["yangihayot", Color(0.7, 1.0, 0.8)],
	["olmazor", Color(0.75, 0.9, 0.5)]]
static func district_accent(name_t: String) -> Color:
	var lo := name_t.to_lower()
	for d in DIST_ACCENT:
		if String(d[0]) in lo:
			return d[1]
	# nomdan barqaror mayin rang (qaytadan kirganda o'zgarmaydi)
	var h := float(abs(name_t.hash()) % 360) / 360.0
	return Color.from_hsv(h, 0.32, 1.0)

var _dist_col := Color(0.62, 0.88, 1.0)
var dist_line: ColorRect

## Yoqilg'i kam bo'lsa bir marta eng yaqin zapravkagacha masofa aytiladi (55-maslahat).
var _fuel_warned := false
func _fuel_warn() -> void:
	var f: float = main.cur_fuel() / maxf(1.0, float(main.car.spec["tank"]))
	if f > 0.2:
		_fuel_warned = false
		return
	if f > 0.12 or _fuel_warned:
		return
	_fuel_warned = true
	var pp: Vector3 = main.player_pos()
	var best := INF
	for k in ["fuel", "gas"]:
		if main.city.poi_nodes.has(k):
			var q: Vector3 = main.city.poi_nodes[k]
			best = minf(best, pp.distance_to(q))
	var t := Lang.t("Yoqilg'i kam")
	if best < INF:
		t += " · " + Lang.t("zapravka") + " " + (("%d m" % int(best)) if best < 1000.0 else ("%.1f km" % (best / 1000.0)))
	toast(t, Color(1.0, 0.5, 0.3))

## Shisha rangi kun vaqtidan: tong (5-8) va shom (17-20) iliq qahrabo, tun moviy, kunduz neytral.
func _tod_tint() -> void:
	var h := float(main.state.hour)
	var warm := Color(0.16, 0.09, 0.05)
	var night := Color(0.03, 0.06, 0.13)
	var c := Color(0, 0, 0, 0)
	var dawn := clampf(1.0 - absf(h - 6.5) / 1.5, 0.0, 1.0)
	var dusk := clampf(1.0 - absf(h - 18.5) / 1.5, 0.0, 1.0)
	var nt := clampf(float(main.nt), 0.0, 1.0)
	if maxf(dawn, dusk) > 0.05:
		c = Color(warm, 0.35 * maxf(dawn, dusk))
	elif nt > 0.5:
		c = Color(night, 0.3 * nt)
	Engine.set_meta("ui_tod", c)

## Ob-havo ogohlantirishi (89-maslahat): xavfli ob-havo boshlanganda tepada ingichka sariq
## chiziq va bir qator izoh 5 s ko'rinadi.
const WX_WARN := {"Momaqaldiroq": "Momaqaldiroq: yo'llar sirpanchiq, tezlikni kamaytiring",
	"Qor": "Qor yog'moqda: tormoz yo'li uzayadi", "Tuman": "Tuman: ko'rinish yomon, faralarni yoqing",
	"Yomg'ir": "Yomg'ir: yo'l ho'l"}
var _wx_last := ""
func _weather_check() -> void:
	if main.weather == null:
		return
	var w := String(main.weather.weather)
	if w == _wx_last:
		return
	var first := _wx_last == ""
	_wx_last = w
	if first or not WX_WARN.has(w) or main.menus.any_open():
		return
	var amber := Color(1.0, 0.8, 0.3)
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	var stg := Glass.Stage.new()
	c.add_child(stg)
	var ln := ColorRect.new()
	ln.color = Color(amber, 0.85)
	ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Glass.place(ln, 660, 96, 600, 2)
	stg.add_child(ln)
	var r := Glass.row(10)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_child(Glass.Ico.new("warn", 18.0, amber, 1.6))
	r.add_child(Glass.lbl(Lang.t(String(WX_WARN[w])), 15, 500, Color(1, 1, 1, 0.9)))
	Glass.place(r, 0, 106, 1920, 26)
	stg.add_child(r)
	c.modulate.a = 0.0
	var tw := c.create_tween()
	tw.tween_property(c, "modulate:a", 1.0, 0.4)
	tw.tween_interval(5.0)
	tw.tween_property(c, "modulate:a", 0.0, 0.8)
	tw.tween_callback(c.queue_free)

## Tuman kirishi (47-maslahat): yangi tumanga kirilganda tepada 3 s keng harfli nom,
## ostida ingichka zangori chiziq kengayadi. Menyu/suhbat/sahna paytida ko'rsatilmaydi.
var _last_dist := ""
var _dist_card: Control
func district_reveal(name_t: String) -> void:
	if not visible or main.menus.any_open() or main.cinema.busy():
		return
	if _dist_card != null and is_instance_valid(_dist_card):
		_dist_card.queue_free()
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	_dist_card = c
	if FrostPanel.lavha:
		# 51-52: katta ko'k tuman lavhasi, chapda gerb uslubidagi girih yulduz
		var pl := Plate.new(Vector4(28, 16, 36, 16), false, 4)
		UI.anchor(pl, 0.5, 0, 0.5, 0, -360, 130, 360, 230)
		c.add_child(pl)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 20)
		hb.alignment = BoxContainer.ALIGNMENT_CENTER
		pl.add_child(hb)
		var em := _Emblem.new()
		em.col = district_accent(name_t)
		hb.add_child(em)
		var vt := VBoxContainer.new()
		vt.add_theme_constant_override("separation", 0)
		hb.add_child(vt)
		var t1 := Label.new()
		t1.text = name_t.to_upper()
		t1.add_theme_font_override("font", UI.hud_font("title"))
		t1.add_theme_font_size_override("font_size", 34 if name_t.length() <= 14 else 26)
		t1.add_theme_color_override("font_color", ENAMEL)
		vt.add_child(t1)
		var t2 := Label.new()
		t2.text = Lang.t("TUMANI")
		t2.add_theme_font_override("font", UI.body_font(700))
		t2.add_theme_font_size_override("font_size", 14)
		t2.add_theme_color_override("font_color", Color(ENAMEL, 0.75))
		vt.add_child(t2)
		c.modulate.a = 0.0
		pl.position.y -= 20.0
		var tw0 := c.create_tween()
		tw0.tween_property(c, "modulate:a", 1.0, 0.35)
		tw0.parallel().tween_property(pl, "position:y", pl.position.y + 20.0, 0.35).set_ease(Tween.EASE_OUT)
		tw0.tween_interval(2.4)
		tw0.tween_property(c, "modulate:a", 0.0, 0.5)
		tw0.tween_callback(c.queue_free)
		return
	var stg := Glass.Stage.new()
	c.add_child(stg)
	var acc := district_accent(name_t)
	var cap := Glass.cap(Lang.t("TUMAN"), 12, acc)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Glass.place(cap, 0, 150, 1920, 18)
	stg.add_child(cap)
	var big := Glass.spaced(name_t.to_upper(), 40 if name_t.length() <= 16 else 30, 200, 0.3)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Glass.place(big, 0, 172, 1920, 60)
	stg.add_child(big)
	var ln := ColorRect.new()
	ln.color = Color(acc, 0.8)
	ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Glass.place(ln, 960, 240, 0, 1)
	stg.add_child(ln)
	c.modulate.a = 0.0
	var tw := c.create_tween()
	tw.tween_property(c, "modulate:a", 1.0, 0.5)
	tw.parallel().tween_property(ln, "position:x", 860.0, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ln, "size:x", 200.0, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.2)
	tw.tween_property(c, "modulate:a", 0.0, 0.7)
	tw.tween_callback(c.queue_free)

## Yutuq (49-maslahat): tepadan shisha karta tushadi (oltin yulduz, nom, izoh), 3.5 s turib
## yana tepaga ko'tariladi. Bir vaqtda bittasi; qolganlari navbatda.
var _ach_q: Array = []
var _ach_busy := false
func achievement_drop(title_t: String, note: String) -> void:
	_ach_q.append([title_t, note])
	if not _ach_busy:
		_ach_next()

func _ach_next() -> void:
	if _ach_q.is_empty():
		_ach_busy = false
		return
	_ach_busy = true
	var it: Array = _ach_q.pop_front()
	var gold := Color(1.0, 0.82, 0.4)
	var pane := Glass.Pane.new(Vector2(22, 14), Glass.GLASS, 22.0, 14.0, gold)
	var r := Glass.row(14)
	r.add_child(Glass.Ico.new("star", 30.0, gold, 1.8))
	var v := Glass.col(2)
	v.add_child(Glass.cap(Lang.t("YANGI YUTUQ"), 11, gold))
	v.add_child(Glass.lbl(String(it[0]), 20, 500))
	if String(it[1]) != "":
		v.add_child(Glass.lbl(String(it[1]), 13, 400, Glass.SUB))
	r.add_child(v)
	pane.add_child(r)
	pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pane)
	pane.modulate.a = 0.0
	await get_tree().process_frame
	if not is_instance_valid(pane):
		_ach_busy = false
		return
	var w := pane.size.x
	var vw := get_viewport_rect().size.x
	pane.position = Vector2((vw - w) / 2.0, -pane.size.y)
	Sound.ui("mission_done", -6.0)
	var tw := pane.create_tween()
	var top := 26.0
	if main.phone != null and main.phone.call_box != null and main.phone.call_box.visible:
		top = 112.0
	tw.tween_property(pane, "position:y", top, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(pane, "modulate:a", 1.0, 0.25)
	tw.tween_interval(3.5)
	tw.tween_property(pane, "position:y", -pane.size.y - 10.0, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(pane, "modulate:a", 0.0, 0.4)
	tw.tween_callback(pane.queue_free)
	tw.tween_callback(_ach_next)

func _process(delta: float) -> void:
	SpikeLog.begin("hud:p")
	_sl_process(delta)
	SpikeLog.end()

## Saqlanmoqda belgisi (98-maslahat): o'ng tepada kichik muzli nuqta 1.4 s yonib-o'chadi.
var _save_dot: Control
func saving_dot() -> void:
	if _save_dot == null:
		_save_dot = Glass.row(8)
		_save_dot.add_child(Glass.IceDot.new("save", 22.0))
		_save_dot.add_child(Glass.lbl(Lang.t("Saqlandi"), 13, 500, Glass.SUB))
		UI.anchor(_save_dot, 1, 0, 1, 0, -150, 28, -28, 52)
		add_child(_save_dot)
	_save_dot.modulate.a = 0.0
	var tw := _save_dot.create_tween()
	tw.tween_property(_save_dot, "modulate:a", 1.0, 0.2)
	tw.tween_property(_save_dot, "modulate:a", 0.45, 0.35)
	tw.tween_property(_save_dot, "modulate:a", 1.0, 0.35)
	tw.tween_property(_save_dot, "modulate:a", 0.0, 0.5)

## Yangi kun (96-maslahat): markazda 2 s keng harfli kun va hafta kuni, yumshoq so'nadi.
var _seen_day := -1
const WEEKD := ["Dushanba", "Seshanba", "Chorshanba", "Payshanba", "Juma", "Shanba", "Yakshanba"]
func _check_new_day() -> void:
	var d := int(main.state.day)
	if _seen_day < 0:
		_seen_day = d
		return
	if d == _seen_day or bool(main.cinema.get("sleeping")):
		return
	_seen_day = d
	if not visible or main.menus.any_open():
		return
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	var stg := Glass.Stage.new()
	c.add_child(stg)
	var cap := Glass.cap(Lang.t(WEEKD[(d + 5) % 7]), 13, Glass.ICE)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Glass.place(cap, 0, 430, 1920, 20)
	stg.add_child(cap)
	var big := Glass.spaced("%d-%s" % [d, Lang.t("kun")], 56, 200, 0.24)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Glass.place(big, 0, 456, 1920, 80)
	stg.add_child(big)
	c.modulate.a = 0.0
	var tw := c.create_tween()
	tw.tween_property(c, "modulate:a", 1.0, 0.4)
	tw.tween_interval(2.0)
	tw.tween_property(c, "modulate:a", 0.0, 0.6)
	tw.tween_callback(c.queue_free)

func _sl_process(delta: float) -> void:
	if map_box == null:
		return
	if main.state:
		_check_new_day()
	if toast_t > 0.0:
		toast_t -= delta
	_snd_t = maxf(0.0, _snd_t - delta)
	_beat_t += delta
	_task_t = maxf(0.0, _task_t - delta)
	_street_show = maxf(0.0, _street_show - delta)
	if STYLE == "shisha":
		_mini_feather()
	for c in feed.get_children():
		var t: float = float(c.get_meta("t", 0.0)) - delta
		c.set_meta("t", t)
		var tln = c.find_child("TL", true, false)
		if tln != null:
			tln.t = t / 3.0
			tln.queue_redraw()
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
	_dlg_fade = move_toward(_dlg_fade, 0.0 if dlg and not bigmap.visible else 1.0, delta * 5.0)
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
	if bigmap.visible and main:
		_big_update()
	if main and main.running:
		# xarita: piyoda yaqin (150 m), mashinada tezlikka qarab uzoqlashadi (420 m gacha)
		var sp := absf(main.player_speed())
		var want_span := 150.0 if main.mode != "car" else lerpf(200.0, 420.0, clampf(sp / 25.0, 0.0, 1.0))
		_span = lerpf(_span, want_span, clampf(delta * 1.5, 0.0, 1.0))
		map.span = _span
		map.update_rot()
		map_frame.rot = map.rot
		map_frame.queue_redraw()
		if ribbon != null:
			ribbon.rot = map.rot
			ribbon.tgt = 99.0
			var tp = main.target
			if tp != null:
				var tv: Vector2 = tp
				var s2: Vector2 = map.mp(tv.x, tv.y) - map.size / 2.0
				ribbon.tgt = wrapf(s2.angle() + PI / 2.0, -PI, PI)
				var pp: Vector3 = main.player_pos()
				ribbon.dist = Vector2(pp.x, pp.z).distance_to(tv)
			ribbon.queue_redraw()
		refresh()
		if lav_num != null:
			_lav_refresh()
		if neo != null:
			neo.update(delta)
			_neo_hide()
		# manzil ustidagi masofa (nom emas: belgilar qoidasi)
		if main.marker != null and main.marker.visible and main.marker_label != null:
			var mp3: Vector3 = main.player_pos()
			var dd: float = Vector2(mp3.x, mp3.z).distance_to(Vector2(main.marker.position.x, main.marker.position.z))
			main.marker_label.text = ("%d m" % int(dd)) if dd < 1000.0 else ("%.1f km" % (dd / 1000.0))
		_street_t -= delta
		if _street_t <= 0.0:
			_street_t = 0.5
			_street()
		_limit_t -= delta
		if _limit_t <= 0.0:
			_limit_t = 1.0
			if main.mode == "car":
				_limit = _limit_here()
				_fuel_warn()
			_weather_check()
			_tod_tint()
		var moving: bool = sp > 0.5
		_still_t = 0.0 if moving else _still_t + delta
		_idle_t = 0.0 if not moving or main.police.wanted > 0 else _idle_t + delta
		_fast_t = _fast_t + delta if sp > 9.0 else 0.0
		# 5 soniya bir xil harakatdan keyin yordam va vazifa xiralashadi (GTA tamoyili: ekran bo'sh)
		var fade_on: bool = main.settings.data.get("hud_fade", true)
		var want := 0.45 if (_idle_t > 5.0 or _fast_t > 4.0) and fade_on else 1.0
		# 72-maslahat: 100 km/soatdan tez yurganda HUD ixchamlashadi (faqat xarita va tezlik qoladi)
		var very_fast: bool = main.mode == "car" and sp > 27.8
		if very_fast and fade_on:
			want = 0.15
		_fade = move_toward(_fade, want, delta * 2.0)
		help_box.modulate.a = _fade
		task_panel.modulate.a = (0.6 + 0.4 * _fade) if not very_fast else _fade
		if strip != null:
			strip.modulate.a = 0.75 + 0.25 * _fade
		# 74-maslahat: piyoda 8 s qimirlamay tursa xarita ham yarim xiralashadi
		var map_want := 0.55 if (main.mode != "car" and _still_t > 8.0 and fade_on and main.target == null) else 1.0
		map_box.modulate.a = move_toward(map_box.modulate.a, map_want, delta * 1.5)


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
		sig_icon.night = bool(d.get("night", false))
		sig_icon.queue_redraw()


class SigIcon extends Control:
	var frameless := false
	var state := "red"
	var secs := 0.0
	var dist := 0.0
	var blink := false
	var night := false   # tunda sariq miltillaydi: soniyalar ko'rsatilmaydi
	const COLS := {"red": Color(1, 0.16, 0.1), "yellow": Color(1, 0.72, 0.1), "green": Color(0.2, 1, 0.5)}

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var body := Rect2(Vector2(w * 0.5 - 20, 0), Vector2(40, 112))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.03, 0.035, 0.04, 0.55 if frameless else 0.88)
		sb.set_corner_radius_all(20 if frameless else 10)
		sb.border_color = Color(1, 1, 1, 0.0 if frameless else 0.18)
		sb.set_border_width_all(0 if frameless else 1)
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
		var font := UI.hud_font("num")
		var t := "%d" % int(ceil(secs))
		if night or secs <= 0.0:
			t = "!"
		draw_string(font, Vector2(0, 140), t, HORIZONTAL_ALIGNMENT_CENTER, w, 22, COLS[state])
		draw_string(UI.hud_font("semi"), Vector2(0, 162), "%d m" % int(dist), HORIZONTAL_ALIGNMENT_CENTER, w, 15, Color(0.85, 0.85, 0.85))
