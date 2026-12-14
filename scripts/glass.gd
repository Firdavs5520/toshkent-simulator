## Shisha uslubi (Firdavs 21:50, "butun HUD shu uslubda"): M-xarita maketi asosida.
## Xira dunyo, ramkasiz quyuq shaffof shisha, ingichka oq belgilar, keng harfli yengil sarlavha,
## bitta havorang urg'u (ICE). Pul faqat yashil, xavf faqat qizil. Hamma menyu shu to'plamdan quriladi.
## Uslub kitobi: production/style-bible.md.
const UI = preload("res://scripts/ui_kit.gd")
const LineIcons = preload("res://scripts/line_icons.gd")
const Sound = preload("res://scripts/sound.gd")

const MR := "res://assets/fonts/Manrope.ttf"
const ICE := Color(0.624, 0.89, 1.0)          # #9fe3ff: yo'nalish, vazifa, tanlov
const TXT := Color(1, 1, 1, 0.96)
const SUB := Color(1, 1, 1, 0.62)            # kulrang izoh
const LINE := Color(1, 1, 1, 0.07)           # qatorlar orasidagi ingichka chiziq
const MONEY := Color(0.275, 0.827, 0.541)    # #46d38a
const DANGER := Color(1.0, 0.36, 0.36)
const GLASS := Color(0.047, 0.07, 0.1, 0.46)
## Harakat qoidalari (60-maslahat): paydo bo'lish 0.2 s, yo'qolish 0.12 s, cubic out.
const T_IN := 0.2
const T_OUT := 0.12

## Manrope shrifti: og'irlik va harflar orasidagi masofa bilan.
static func font(weight := 500, spacing := 0) -> Font:
	return UI._font("res://assets/fonts/Manrope.ttf", weight, spacing)

## Oddiy yozuv: yumshoq soya (kontur emas), jadval raqamlari.
static func lbl(text: String, size := 16, weight := 500, col := TXT, spacing := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", UI._font(MR, weight, spacing))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.32))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.add_theme_constant_override("shadow_outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## Keng harfli yengil sarlavha: P A U Z A, CHILONZOR.
static func spaced(text: String, size := 44, weight := 300, k := 0.32) -> Label:
	return lbl(text.to_upper(), size, weight, TXT, int(round(size * k)))

## Kichik bosh harfli izoh: HOZIRGI VAZIFA.
static func cap(text: String, size := 12, col := SUB) -> Label:
	return lbl(text.to_upper(), size, 700, col, int(round(size * 0.14)))

## Ekran bo'ylab joylash yordamchisi.
static func place(c: Control, x: float, y: float, w := 0.0, h := 0.0) -> Control:
	c.position = Vector2(x, y)
	if w > 0.0 or h > 0.0:
		c.size = Vector2(w, h)
	return c

## Yumshoq paydo bo'lish (64-maslahat): xira va biroz kichikdan.
static func appear(n: CanvasItem, delay := 0.0, dy := 8.0) -> void:
	if n == null or not n.is_inside_tree():
		return
	n.modulate.a = 0.0
	var tw := n.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "modulate:a", 1.0, T_IN).set_delay(delay)
	if n is Control and dy != 0.0:
		var c := n as Control
		var y0 := c.position.y
		c.position.y = y0 + dy
		tw.tween_property(c, "position:y", y0, T_IN + 0.06).set_delay(delay)

## Bo'shliq (8 px to'r).
static func gap(h := 8.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

## Gorizontal qator.
static func row(sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return h

static func col(sep := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v

## Tugma belgisi (Esc, Enter): ingichka chiziqli kapsula (40-maslahat).
static func key(text: String) -> Control:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.06)
	sb.border_color = Color(1, 1, 1, 0.55)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 1
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(lbl(text, 13, 700))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

## Pastki yordam qatori: [Esc] Ortga  [Enter] Tanlash.
static func hints(pairs: Array) -> HBoxContainer:
	var h := row(10)
	for i in pairs.size():
		var pr: Array = pairs[i]
		if i > 0:
			h.add_child(gap(0))
			h.get_child(h.get_child_count() - 1).custom_minimum_size.x = 14
		h.add_child(key(String(pr[0])))
		var l := lbl(String(pr[1]), 13, 500, SUB)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(l)
	return h

## Belgi tugun (ingichka chiziqli).
class Ico extends Control:
	var kind := "info"
	var col := Color.WHITE
	var wt := 1.6
	func _init(k := "info", px := 22.0, c := Color.WHITE, w := 1.6) -> void:
		kind = k
		col = c
		wt = w
		custom_minimum_size = Vector2(px, px)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		LineIcons.draw(self, kind, size / 2.0, minf(size.x, size.y), col, wt)

## Ingichka progress chizig'i: xira asos, rangli to'ldirish, oxirida yumaloq uch.
class Bar extends Control:
	var v := 0.0
	var col := ICE
	func _init(val := 0.0, c := ICE, h := 3.0) -> void:
		v = clampf(val, 0.0, 1.0)
		col = c
		custom_minimum_size = Vector2(0, h)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var h := size.y
		var y := h * 0.5
		draw_line(Vector2(h * 0.5, y), Vector2(size.x - h * 0.5, y), Color(1, 1, 1, 0.12), h, true)
		if v > 0.001:
			var x := lerpf(h * 0.5, size.x - h * 0.5, v)
			draw_line(Vector2(h * 0.5, y), Vector2(x, y), col, h, true)

## Bosilganda yumshoq to'lqin (kreativ 18): tugma ustida bosilgan nuqtadan doira kengayib so'nadi.
class _Ripple extends Control:
	var c := Vector2.ZERO
	var t := 0.0
	func _init(at: Vector2) -> void:
		c = at
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		clip_contents = true
	func _process(delta: float) -> void:
		t += delta / 0.45
		if t >= 1.0:
			queue_free()
			return
		queue_redraw()
	func _draw() -> void:
		var r := lerpf(6.0, maxf(size.x, size.y) * 0.9, 1.0 - pow(1.0 - t, 3.0))
		draw_circle(c, r, Color(1, 1, 1, 0.14 * (1.0 - t)))

static func ripple(b: Control) -> void:
	if not b.is_inside_tree():
		return
	b.add_child(_Ripple.new(b.get_local_mouse_position()))

## Butun oynadagi tugmalarga to'lqin ulaydi (bir marta).
static func add_ripples(root: Node) -> void:
	for n in root.find_children("*", "BaseButton", true, false):
		var b := n as BaseButton
		if b.has_meta("rip"):
			continue
		b.set_meta("rip", true)
		b.button_down.connect(func(): ripple(b))

## Mini-o'yin bosqich halqasi (shisha maslahati 85): n/total bo'laklar, o'rtada son.
class Ring extends Control:
	var n := 0
	var total := 5
	var col := ICE
	func _init(px := 64.0) -> void:
		custom_minimum_size = Vector2(px, px)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) * 0.5 - 4.0
		var t := maxi(1, total)
		var gap := 0.12 if t > 1 else 0.0
		for i in t:
			var a0 := -PI / 2.0 + TAU * float(i) / t + gap * 0.5
			var a1 := -PI / 2.0 + TAU * float(i + 1) / t - gap * 0.5
			draw_arc(c, r, a0, a1, 16, col if i < n else Color(1, 1, 1, 0.16), 3.0, true)
		var f := UI._font(MR, 600, 0)
		var txt := "%d/%d" % [n, t]
		var fs := int(r * 0.55)
		var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, c + Vector2(-w / 2.0, fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, TXT)

## Muzli doira ichida to'q belgi (vazifa belgisi).
class IceDot extends Control:
	var kind := "flag"
	func _init(k := "flag", px := 36.0) -> void:
		kind = k
		custom_minimum_size = Vector2(px, px)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) * 0.5
		draw_circle(c, r + 4.0, Color(ICE, 0.16))
		draw_circle(c, r, ICE)
		LineIcons.draw(self, kind, c, r, Color(0.05, 0.13, 0.19), 2.2)

## Shisha panel: o'z foni chetlari so'nadigan yumaloq to'rtburchak; ichidagi matn hamisha
## to'liq qoplangan (1-maslahat): ichki chekka >= so'nish + 8 px.
class Pane extends PanelContainer:
	const SH := """
shader_type canvas_item;
uniform vec2 size = vec2(100.0);
uniform float radius = 24.0;
uniform float soft = 16.0;
uniform vec4 tint : source_color = vec4(0.047, 0.07, 0.1, 0.46);
uniform vec4 top : source_color = vec4(1.0, 1.0, 1.0, 0.08);
uniform vec4 edge : source_color = vec4(0.62, 0.89, 1.0, 1.0);
uniform float mode = 0.0;   // 0 so'nuvchi (ramkasiz), 1 rangli chiziq + nur, 2 yorug'lik qirrasi, 4/5 ipak ip
uniform float glow = 14.0;   // nur uchun panel atrofidagi qo'shimcha joy (expand_margin)
uniform float glint = -1.0;  // kreativ 14: ochilganda iliq yaltirash bir marta qiya o'tadi (0..1.4), -1 o'chiq
varying vec2 lp;
void vertex() { lp = VERTEX + vec2(mode > 0.5 ? glow : 0.0); }
float sd_round(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
void fragment() {
	vec2 h = size * 0.5 - vec2(mode > 0.5 ? glow : 0.0);
	float d = sd_round(lp - size * 0.5, h, min(radius, min(h.x, h.y)));
	float g = 1.0 - clamp((lp.y - (mode > 0.5 ? glow : 0.0)) / max(h.y * 2.0, 1.0), 0.0, 1.0);
	vec3 c = mix(tint.rgb, top.rgb, top.a * g);
	float body = tint.a + top.a * g * 0.5;
	vec4 o;
	if (mode < 0.5) {
		float a = clamp(-d / max(soft, 0.5), 0.0, 1.0);
		a = a * a * (3.0 - 2.0 * a);
		o = vec4(c, body * a);
	} else if (mode > 3.5) {
		// F "Ipak ip" (Firdavs 22:30): 1 px soch chiziq, tepada oq, pastda karta rangi; ichki tepa yaltirog'i;
		// tashqarida faqat yumshoq qora soya (nur yo'q). mode 5 = tanlangan: chiziq yorqinroq.
		float sel = step(4.5, mode);
		float inside = clamp(0.5 - d, 0.0, 1.0);
		float line = clamp(1.0 - abs(d + 0.6) / 0.9, 0.0, 1.0);
		float vy = clamp((lp.y - glow) / max(h.y * 2.0, 1.0), 0.0, 1.0);
		vec3 lc = mix(vec3(1.0), edge.rgb, smoothstep(0.25, 0.95, vy));
		float at = mix(0.55, 0.85, sel);
		float am = mix(0.10, 0.32, sel);
		float ab = mix(0.45, 0.95, sel) * edge.a;
		float la = line * (vy < 0.45 ? mix(at, am, smoothstep(0.0, 0.45, vy)) : mix(am, ab, smoothstep(0.45, 1.0, vy)));
		float hi = clamp(1.0 - abs(d + 2.2) / 1.0, 0.0, 1.0) * pow(1.0 - vy, 6.0) * 0.16;
		vec3 rgb = mix(c, lc, clamp(la, 0.0, 1.0));
		rgb = mix(rgb, vec3(1.0), hi);
		float a = max(body * inside, la);
		float ds = sd_round(lp - size * 0.5 - vec2(0.0, 6.0), h, min(radius, min(h.x, h.y)));
		float shadow = 0.32 * exp(-max(ds, 0.0) / (glow * 0.45)) * (1.0 - inside);
		o = a > 0.001 ? vec4(rgb, a) : vec4(0.0, 0.0, 0.0, shadow);
	} else {
		float inside = clamp(0.5 - d, 0.0, 1.0);
		float line = clamp(1.0 - abs(d + 1.0) / 1.1, 0.0, 1.0);
		vec3 lc;
		float la;
		if (mode < 1.5) {
			lc = edge.rgb;
			la = line * edge.a;
		} else {
			// yorug'lik yuqori chapdan tushadi; pastki o'ng burchak karta rangida
			vec2 uv = (lp - vec2(glow)) / max(h * 2.0, vec2(1.0));
			float k = clamp((uv.x + uv.y) * 0.5, 0.0, 1.0);
			lc = mix(vec3(1.0), edge.rgb, smoothstep(0.45, 1.0, k));
			la = line * mix(0.95, 0.12, smoothstep(0.0, 0.45, k)) + line * smoothstep(0.55, 1.0, k) * edge.a;
		}
		float halo = (mode < 1.5 ? 0.42 : 0.16) * edge.a * exp(-max(d, 0.0) / (glow * 0.4)) * (1.0 - inside);
		vec3 rgb = mix(c, lc, clamp(la, 0.0, 1.0));
		float a = max(body * inside, la);
		o = vec4(mix(edge.rgb, rgb, step(0.001, a + inside)), max(a, halo));
		o.rgb = a > 0.001 ? rgb : edge.rgb;
	}
	if (glint > -0.5 && o.a > 0.01) {
		vec2 uv = lp / max(size, vec2(1.0));
		float k = uv.x * 0.75 + uv.y * 0.25;
		float band = exp(-pow((k - glint) / 0.07, 2.0));
		float ins = clamp(0.5 - d, 0.0, 1.0);
		o.rgb = mix(o.rgb, vec3(1.0, 0.92, 0.78), band * 0.16 * ins);
	}
	COLOR = vec4(o.rgb, o.a * COLOR.a);
}
"""
	static var _sh: Shader
	static var _glint_ms := -100000
	var mat: ShaderMaterial
	var soft := 16.0
	## mode: 0 ramkasiz, 1 rangli chiziq, 2 yorug'lik qirrasi (Firdavs 22:14: chegarali).
	static var default_mode := 4   # 4 = "Ipak ip" (22:30 tanlov); 3 = aralash: tanlangan 1, qolganlari 2
	var mode := 0
	var edge := ICE
	func _init(pad := Vector2(28, 24), tint := GLASS, radius := 24.0, soft_px := 16.0, edge_col := ICE, edge_mode := -1) -> void:
		if bool(Engine.get_meta("ui_neo", false)):
			# Tungi shahar: to'qroq shisha (#0C1018 70%), chiziq oq 10% (rangli chegaralar o'z rangida qoladi)
			if tint == GLASS:
				tint = Color(0.047, 0.063, 0.094, 0.74)
			if edge_col == ICE:
				edge_col = Color(1, 1, 1, 0.22)
			radius = minf(radius, 20.0)
		mode = edge_mode if edge_mode >= 0 else (2 if default_mode == 3 else default_mode)
		if mode == 5:
			mode = 4
		edge = edge_col
		soft = soft_px if mode == 0 else 4.0
		if mode > 0 and mode < 4:
			radius = minf(radius, 22.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		if _sh == null:
			_sh = Shader.new()
			_sh.code = SH
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color.WHITE
		# matn so'nish qismiga tushmasin
		sb.content_margin_left = maxf(pad.x, soft + 8.0)
		sb.content_margin_right = maxf(pad.x, soft + 8.0)
		sb.content_margin_top = maxf(pad.y, soft + 6.0)
		sb.content_margin_bottom = maxf(pad.y, soft + 6.0)
		add_theme_stylebox_override("panel", sb)
		mat = ShaderMaterial.new()
		mat.shader = _sh
		# 70-maslahat va kreativ 13: shisha rangi kun vaqtiga moslashadi (tong/shom iliq, tun moviy)
		var tod: Color = Engine.get_meta("ui_tod", Color(0, 0, 0, 0))
		if tod.a > 0.0:
			tint = Color(lerpf(tint.r, tod.r, tod.a), lerpf(tint.g, tod.g, tod.a), lerpf(tint.b, tod.b, tod.a), tint.a)
		mat.set_shader_parameter("tint", Color(tint.r * 0.6, tint.g * 0.6, tint.b * 0.6, minf(0.92, tint.a + 0.34)) if bool(Engine.get_meta("ui_hc", false)) else tint)
		mat.set_shader_parameter("radius", radius)
		mat.set_shader_parameter("soft", soft)
		mat.set_shader_parameter("mode", float(mode))
		mat.set_shader_parameter("edge", edge)
		material = mat
		if mode > 0:
			# nur chetga chiqadi: fon panel o'lchamidan 14 px kattaroq chiziladi
			sb.set_expand_margin_all(14.0)
	## Shader o'lchami har o'zgarishda va ko'rinish o'zgarganda yangilanadi
	## (yashirin oynada ochilgan panel ham to'g'ri chiziladi).
	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED or what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_ENTER_TREE:
			if mat != null:
				mat.set_shader_parameter("size", size + (Vector2(28, 28) if mode > 0 else Vector2.ZERO))
		if what == NOTIFICATION_ENTER_TREE:
			_glint.call_deferred()
	## Katta oyna ochilganda bir marta iliq yaltirash (qayta chizishda takrorlanmaydi: 1.5 s ichida bittasi).
	func _glint() -> void:
		if not is_inside_tree() or size.x < 300.0 or mat == null:
			return
		var now := Time.get_ticks_msec()
		if now - _glint_ms < 1500:
			return
		_glint_ms = now
		var tw := create_tween()
		tw.tween_method(func(v: float): if mat: mat.set_shader_parameter("glint", v), -0.2, 1.3, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_callback(func(): if mat: mat.set_shader_parameter("glint", -1.0))
	## Tanlangan holat (aralash rejimda rangli chiziqqa o'tadi).
	func set_selected(on: bool) -> void:
		if mode >= 4:
			mode = 5 if on else 4
			mat.set_shader_parameter("mode", float(mode))
		elif default_mode == 3 and mode > 0:
			mode = 1 if on else 2
			mat.set_shader_parameter("mode", float(mode))
	## Matn yorliqlari panelning to'liq shaffof bo'lmagan qismida ekanini tekshiradi (20-maslahat).
	## Aylantiriladigan ro'yxatda ko'rinmay turgan (kesilgan) yozuv tekshirilmaydi.
	func _clipped(l: Control) -> bool:
		var p := l.get_parent()
		while p and p != self:
			if p is ScrollContainer:
				return not (p as Control).get_global_rect().grow(1.0).encloses(l.get_global_rect())
			p = p.get_parent()
		return false
	func text_inside() -> Array:
		var bad := []
		var core := Rect2(global_position + Vector2(soft, soft), size - Vector2(soft, soft) * 2.0)
		for n in find_children("*", "Label", true, false):
			var l := n as Label
			if l.visible and l.text.strip_edges() != "" and not _clipped(l):
				var r := Rect2(l.global_position, l.size)
				var w := l.get_theme_font("font").get_string_size(l.text, l.horizontal_alignment, -1, l.get_theme_font_size("font_size")).x
				if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT:
					r.size.x = minf(r.size.x, w)
				if not core.grow(0.5).encloses(r):
					bad.append(l.text.left(30))
		return bad

## Menyu ortidagi xira dunyo (17-maslahat): ochilgan paytdagi kadrni xiralashtirib qo'yadi.
## Har qanday rejimda (Vulkan, OpenGL) bir xil ishlaydi, GPU sarflamaydi.
class Backdrop extends TextureRect:
	## v0.9.51: ekranni GPU'dan o'qib olish (get_image) menyu ochilganda qotishga sabab edi.
	## Endi faqat yengil quyuq parda: markazi ochroq, chetlari to'qroq (bitta gradient tekstura).
	static var last: Texture2D
	static var _tex: GradientTexture2D = null
	func _init(_vp: Viewport, dim := 0.3, _strength := 4) -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		stretch_mode = TextureRect.STRETCH_SCALE
		if _tex == null:
			var g := Gradient.new()
			g.set_color(0, Color(0.03, 0.045, 0.07, 0.5))
			g.set_color(1, Color(0.02, 0.03, 0.05, 0.86))
			_tex = GradientTexture2D.new()
			_tex.gradient = g
			_tex.width = 128
			_tex.height = 128
			_tex.fill = GradientTexture2D.FILL_RADIAL
			_tex.fill_from = Vector2(0.5, 0.5)
			_tex.fill_to = Vector2(1.1, 1.1)
		texture = _tex
		last = _tex
		modulate = Color(1, 1, 1, clampf(0.75 + dim, 0.0, 1.0))

## Yumshoq soya qatlami: chetdan markazga so'nadigan quyuq gradient (o'ng ustun, pastki qism).
static func shade(dir: Vector2, a0 := 0.0, a1 := 0.7, mid := 0.3) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(0.04, 0.055, 0.08, a0))
	g.set_color(1, Color(0.04, 0.055, 0.08, a1))
	g.add_point(mid, Color(0.04, 0.055, 0.08, lerpf(a0, a1, 0.78)))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 256
	gt.fill_from = Vector2(0.5, 0.5) - dir * 0.5
	gt.fill_to = Vector2(0.5, 0.5) + dir * 0.5
	var t := TextureRect.new()
	t.texture = gt
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

## Shishaga o'yilgan girih (kreativ 9): ingichka 8 qirrali yulduzlar to'ri, juda past shaffoflik,
## markazdan chetga qarab so'nadi. Fon ustida, matn ostida turadi.
class Girih extends Control:
	var cell := 96.0
	var alpha := 0.05
	var col := Color.WHITE
	func _init(cell_px := 96.0, a := 0.05) -> void:
		cell = cell_px
		alpha = a
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _star(c: Vector2, r: float, cc: Color) -> void:
		var pts := PackedVector2Array()
		for i in 17:
			var a := float(i % 16) * PI / 8.0
			var rr := r if i % 2 == 0 else r * 0.62
			pts.append(c + Vector2(cos(a), sin(a)) * rr)
		draw_polyline(pts, cc, 1.0, true)
		# yulduz ichidagi sakkizburchak
		var oc := PackedVector2Array()
		for i in 9:
			var a2 := float(i % 8) * PI / 4.0 + PI / 8.0
			oc.append(c + Vector2(cos(a2), sin(a2)) * r * 0.42)
		draw_polyline(oc, cc, 1.0, true)
	func _draw() -> void:
		var ctr := size / 2.0
		var maxd := ctr.length()
		var nx := int(size.x / cell) + 2
		var ny := int(size.y / cell) + 2
		for iy in ny:
			for ix in nx:
				var c := Vector2(float(ix) * cell, float(iy) * cell)
				var k := clampf(1.0 - c.distance_to(ctr) / maxd, 0.0, 1.0)
				var cc := Color(col, alpha * (0.35 + 0.65 * k))
				_star(c, cell * 0.36, cc)
				# yulduzlarni bog'lovchi kesishgan chiziqlar
				draw_line(c + Vector2(cell * 0.36, 0), c + Vector2(cell * 0.64, 0), cc, 1.0, true)
				draw_line(c + Vector2(0, cell * 0.36), c + Vector2(0, cell * 0.64), cc, 1.0, true)

## Do'kon kartasi (44-maslahat): shisha karta, tepada belgi, nomi, yashil narx va kichik izoh.
## Sichqoncha ustida "ipak ip" qirrasi zangori bo'lib yorishadi.
class ShopCard extends Button:
	var kind := "bag"
	var title_t := ""
	var price_t := ""
	var note := ""
	var can := true
	func _init(k: String, t: String, price: String, nt := "", afford := true) -> void:
		kind = k
		title_t = t
		price_t = price
		note = nt
		can = afford
		flat = true
		text = ""
		custom_minimum_size = Vector2(176, 164)
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		mouse_entered.connect(func():
			grab_focus())
		focus_entered.connect(func():
			queue_redraw()
			Sound.ui("ui_click", -18.0))
		focus_exited.connect(queue_redraw)
		pressed.connect(func(): Sound.ui("cash" if can else "ui_error", -8.0))
	func _draw() -> void:
		var sel := has_focus()
		var r := Rect2(Vector2(2, 2), size - Vector2(4, 4))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.09 if sel else 0.045)
		sb.set_corner_radius_all(18)
		sb.anti_aliasing = true
		sb.shadow_color = Color(0, 0, 0, 0.25)
		sb.shadow_size = 8
		sb.shadow_offset = Vector2(0, 3)
		draw_style_box(sb, r)
		# ipak ip: tepada oq, pastga qarab kartaning rangiga
		var top := Color(1, 1, 1, 0.5 if sel else 0.28)
		var bot := Color(ICE, 0.55) if sel else Color(1, 1, 1, 0.06)
		var rr := 18.0
		draw_arc(r.position + Vector2(rr, rr), rr, PI, PI * 1.5, 10, top, 1.0, true)
		draw_arc(Vector2(r.end.x - rr, r.position.y + rr), rr, PI * 1.5, TAU, 10, top, 1.0, true)
		draw_line(r.position + Vector2(rr, 0.5), Vector2(r.end.x - rr, r.position.y + 0.5), top, 1.0, true)
		for sx in [r.position.x + 0.5, r.end.x - 0.5]:
			draw_polyline_colors(PackedVector2Array([Vector2(sx, r.position.y + rr), Vector2(sx, r.end.y - rr)]), PackedColorArray([top, bot]), 1.0, true)
		draw_line(Vector2(r.position.x + rr, r.end.y - 0.5), Vector2(r.end.x - rr, r.end.y - 0.5), bot, 1.0, true)
		var ic := ICE if sel else Color(1, 1, 1, 0.9 if can else 0.35)
		LineIcons.draw(self, kind, Vector2(size.x / 2.0, 40.0), 30.0, ic, 1.6)
		var f: Font = UI._font(MR, 500, 0)
		var y := 84.0
		for ln in _wrap(f, title_t, 15, size.x - 24.0):
			var w := f.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			draw_string(f, Vector2((size.x - w) / 2.0, y), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, TXT if can else Color(1, 1, 1, 0.45))
			y += 18.0
		var pc := MONEY if can else DANGER
		var pw := f.get_string_size(price_t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(f, Vector2((size.x - pw) / 2.0, size.y - 30.0), price_t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, pc)
		if note != "":
			var nw := f.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string(f, Vector2((size.x - nw) / 2.0, size.y - 13.0), note, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, SUB)
	func _wrap(f: Font, t: String, fs: int, maxw: float) -> Array:
		var out: Array = []
		var cur := ""
		for wd in t.split(" "):
			var nxt := wd if cur == "" else cur + " " + wd
			if f.get_string_size(nxt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > maxw and cur != "":
				out.append(cur)
				cur = wd
			else:
				cur = nxt
		if cur != "":
			out.append(cur)
		return out.slice(0, 2)

## Menyu bandi: belgi + matn (+ o'ngda izoh). Tanlanganda yumshoq oq kapsula va havorang belgi
## (16-maslahat: ramka yo'q).
class Item extends Button:
	var kind := "play"
	var info := ""
	var big := false
	func _init(k: String, t: String, inf := "", large := false) -> void:
		kind = k
		info = inf
		big = large
		text = t
		alignment = HORIZONTAL_ALIGNMENT_LEFT
		flat = true
		custom_minimum_size = Vector2(0, 56 if large else 48)
		add_theme_font_override("font", UI._font(MR, 500, 0))
		add_theme_font_size_override("font_size", 20 if large else 18)
		for st in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			add_theme_color_override(st, TXT)
		add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.3))
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
			var e := StyleBoxEmpty.new()
			e.content_margin_left = 60
			e.content_margin_right = 24
			add_theme_stylebox_override(st, e)
		mouse_entered.connect(func():
			if not disabled:
				grab_focus())
		focus_entered.connect(func():
			queue_redraw()
			Sound.ui("ui_click", -18.0))
		focus_exited.connect(queue_redraw)
		pressed.connect(func(): Sound.ui("ui_open", -10.0))
	func _sel() -> bool:
		return has_focus() and not disabled
	func _draw() -> void:
		var s := _sel()
		if s:
			var r := Rect2(Vector2.ZERO, size)
			if bool(Engine.get_meta("ui_neo", false)):
				# Tungi shahar: to'q karta, chapda sariq chiziq (prototipdagi tanlov)
				var nb := StyleBoxFlat.new()
				nb.bg_color = Color(0.07, 0.094, 0.141, 0.9)
				nb.set_corner_radius_all(14)
				nb.border_color = Color(1, 1, 1, 0.12)
				nb.set_border_width_all(1)
				nb.anti_aliasing = true
				draw_style_box(nb, r)
				draw_rect(Rect2(0, 8, 4, size.y - 16), Color(1.0, 0.72, 0.0))
		if s and not bool(Engine.get_meta("ui_neo", false)):
			var r := Rect2(Vector2.ZERO, size)
			# Ko'k lavha (187): tanlangan band ko'k lavha, sariq hoshiya bilan
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.114, 0.31, 0.612, 0.92)
			sb.set_corner_radius_all(9)
			sb.border_color = Color(1.0, 0.82, 0.25, 0.95)
			sb.set_border_width_all(2)
			sb.shadow_color = Color(0, 0, 0, 0.25)
			sb.shadow_size = 6
			sb.shadow_offset = Vector2(0, 3)
			sb.anti_aliasing = true
			draw_style_box(sb, r)
		var ic := (Color(0.0, 0.94, 1.0) if bool(Engine.get_meta("ui_neo", false)) else ICE) if s else Color(1, 1, 1, 0.3 if disabled else 0.92)
		LineIcons.draw(self, kind, Vector2(32, size.y / 2.0), 22.0, ic, 1.7 if not s else 2.0)
		if info != "":
			var f: Font = UI._font(MR, 500, 0)
			var fs := 13
			var w := f.get_string_size(info, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(f, Vector2(size.x - 24 - w, size.y / 2.0 + fs * 0.36), info, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, SUB)
		if s:
			# tanlangan band matni qalinroq
			add_theme_font_override("font", UI._font(MR, 700, 0))
		else:
			add_theme_font_override("font", UI._font(MR, 500, 0))

## Shisha kapsula almashtirgich (63-maslahat): yoqilganda havorang nur bilan to'ladi.
class Toggle extends Button:
	var _k := 0.0
	func _init(on := false) -> void:
		toggle_mode = true
		button_pressed = on
		_k = 1.0 if on else 0.0
		flat = true
		custom_minimum_size = Vector2(66, 30)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		toggled.connect(func(b: bool):
			Sound.ui("ui_click", -10.0)
			create_tween().tween_method(func(v): _k = v; queue_redraw(), _k, 1.0 if b else 0.0, 0.16))
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
	func _draw() -> void:
		# Ko'k lavha (190): kichik lavha "HA" yoki "YO'Q"
		var r := Rect2(Vector2(2, (size.y - 26) / 2.0), Vector2(62, 26))
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(6)
		sb.bg_color = Color(1, 1, 1, 0.08).lerp(Color(0.114, 0.31, 0.612, 0.95), _k)
		sb.border_color = Color(0.96, 0.95, 0.91, 0.35).lerp(Color(1.0, 0.82, 0.25), _k)
		sb.set_border_width_all(2 if _k > 0.5 else 1)
		sb.anti_aliasing = true
		draw_style_box(sb, r)
		var f: Font = UI._font(MR, 800, 0)
		var t := "HA" if _k > 0.5 else "YO'Q"
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(f, r.get_center() + Vector2(-w * 0.5, 5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.96, 0.95, 0.91, 0.55 + 0.45 * _k))
		if has_focus():
			draw_arc(r.get_center(), 30, 0, TAU, 32, Color(ICE, 0.0))

## Bo'laklangan tanlov: tanlangani oq kapsula, to'q matn.
class Seg extends HBoxContainer:
	signal picked(i: int)
	var sel := 0
	var btns: Array = []
	func _init(items: Array, s := 0) -> void:
		sel = s
		add_theme_constant_override("separation", 4)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for i in items.size():
			var b := Button.new()
			b.text = String(items[i])
			b.focus_mode = Control.FOCUS_ALL
			b.add_theme_font_override("font", UI._font(MR, 600, 0))
			b.add_theme_font_size_override("font_size", 14)
			b.custom_minimum_size = Vector2(0, 32)
			b.pressed.connect(func():
				sel = i
				_style()
				Sound.ui("ui_click", -10.0)
				picked.emit(i))
			add_child(b)
			btns.append(b)
		_style()
	func _style() -> void:
		for i in btns.size():
			var b: Button = btns[i]
			var on := i == sel
			for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
				var sb := StyleBoxFlat.new()
				sb.set_corner_radius_all(16)
				sb.content_margin_left = 16
				sb.content_margin_right = 16
				sb.anti_aliasing = true
				sb.bg_color = Color(1, 1, 1, 0.92) if on else Color(1, 1, 1, 0.08 if st == "normal" else 0.16)
				b.add_theme_stylebox_override(st, sb)
			var fc := Color(0.06, 0.09, 0.12) if on else TXT
			for st in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
				b.add_theme_color_override(st, fc)

## Ingichka oq chiziqli surgich, havorang to'ldirish, dumaloq shisha tutqich (62-maslahat).
static func slider(mn: float, mx: float, step: float, val: float) -> HSlider:
	var s := HSlider.new()
	s.min_value = mn
	s.max_value = mx
	s.step = step
	s.value = val
	s.custom_minimum_size = Vector2(240, 28)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.96, 0.95, 0.91, 0.55)   # Ko'k lavha (189): oq chiziq, ko'k to'ldirish
	track.set_corner_radius_all(2)
	track.content_margin_top = 2
	track.content_margin_bottom = 2
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.2, 0.45, 0.85)
	fill.set_corner_radius_all(2)
	fill.content_margin_top = 2
	fill.content_margin_bottom = 2
	s.add_theme_stylebox_override("slider", track)
	s.add_theme_stylebox_override("grabber_area", fill)
	s.add_theme_stylebox_override("grabber_area_highlight", fill)
	s.add_theme_icon_override("grabber", _knob(false))
	s.add_theme_icon_override("grabber_highlight", _knob(true))
	s.value_changed.connect(func(_v): pass)
	return s

static var _knobs := {}
static func _knob(hi: bool) -> Texture2D:
	if _knobs.has(hi):
		return _knobs[hi]
	var n := 24
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - n / 2.0, y + 0.5 - n / 2.0).length()
			var a := clampf(9.5 - d, 0.0, 1.0)
			var glow := clampf((12.0 - d) / 3.0, 0.0, 1.0) * (0.35 if hi else 0.18)
			var c := Color(1, 1, 1, maxf(a * 0.95, glow))
			if a < 0.5 and hi:
				c = Color(ICE.r, ICE.g, ICE.b, glow)
			if d < 2.6:
				c = Color(0.36, 0.4, 0.47)   # parchin
			img.set_pixel(x, y, c)
	var t := ImageTexture.create_from_image(img)
	_knobs[hi] = t
	return t

## Dumaloq shisha belgili tugma (15-maslahat): nomi faqat kursor ustida (tooltip).
class RoundBtn extends Button:
	var kind := "pin"
	var on := false
	var px := 48.0
	func _init(k := "pin", tip := "", size_px := 48.0) -> void:
		kind = k
		px = size_px
		tooltip_text = tip
		flat = true
		custom_minimum_size = Vector2(px, px)
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		pressed.connect(func(): Sound.ui("ui_click", -10.0))
	func _draw() -> void:
		var c := size / 2.0
		var r := px * 0.5
		var hv := is_hovered() or has_focus()
		var base := Color(1, 1, 1, 0.2) if on else Color(0.047, 0.07, 0.1, 0.5)
		for i in 4:
			draw_circle(c, r - i * 1.6, Color(base, base.a * (0.25 + i * 0.25)))
		if hv:
			draw_circle(c, r - 3.0, Color(1, 1, 1, 0.1))
		LineIcons.draw(self, kind, c, px * 0.42, ICE if on else Color.WHITE, 1.7)

## Raqamli ko'rsatkich bloki: belgi, katta yengil raqam, kulrang izoh (pauza statistikasi).
static func stat(kind: String, value: String, note: String) -> VBoxContainer:
	var v := col(4)
	v.add_child(Ico.new(kind, 20.0))
	v.add_child(lbl(value, 24, 300))
	v.add_child(lbl(note, 12, 500, SUB))
	return v

## 1920x1080 "sahna": maketdagi o'lchamlar bilan quriladi, ekranga moslab kattalashadi va
## keng monitorda markaziy 16:9 ichida qoladi (76-77-maslahat).
class Stage extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size = Vector2(1920, 1080)
	func _ready() -> void:
		_fit()
		get_viewport().size_changed.connect(_fit)
	func _fit() -> void:
		var vs := get_viewport_rect().size
		var k := minf(vs.x / 1920.0, vs.y / 1080.0)
		scale = Vector2(k, k)
		position = (vs - Vector2(1920, 1080) * k) / 2.0

## Pauza maketi (15-maslahat): shaharning vektor xaritasi qiya tekislikda sekin aylanadi,
## o'yinchi turgan joydan havorang nur chiqadi.
class Maquette extends SubViewportContainer:
	const SH := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
uniform sampler2D tex : filter_linear_mipmap;
void fragment() {
	vec4 c = texture(tex, UV);
	float d = length(UV - 0.5) * 2.0;
	float f = 1.0 - smoothstep(0.5, 0.97, d);
	ALBEDO = c.rgb;
	ALPHA = c.a * f;
}
"""
	const BEAM := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec4 col : source_color = vec4(0.62, 0.89, 1.0, 1.0);
void fragment() {
	ALBEDO = col.rgb;
	ALPHA = (1.0 - UV.y) * 0.0 + UV.y * 0.9;
}
"""
	const GLOW := """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never;
uniform vec4 col : source_color = vec4(0.62, 0.89, 1.0, 1.0);
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = col.rgb;
	ALPHA = pow(max(0.0, 1.0 - d), 2.2) * 0.9;
}
"""
	var cam: Camera3D
	var ang := -0.42
	const EDGE := """
shader_type canvas_item;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 e = smoothstep(vec2(0.0), vec2(0.16), UV) * smoothstep(vec2(0.0), vec2(0.16), 1.0 - UV);
	c.a *= e.x * e.y;
	COLOR = c;
}
"""
	func _init(city, main, center: Vector2, px := Vector2(820, 820)) -> void:
		stretch = true
		var em := ShaderMaterial.new()
		em.shader = Shader.new()
		em.shader.code = EDGE
		material = em   # ramkasiz: maket chetlari dunyoga so'nib ketadi
		size = px
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var MiniMap = load("res://scripts/minimap.gd")
		var flat := SubViewport.new()
		flat.size = Vector2i(1024, 1024)
		flat.transparent_bg = true
		flat.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(flat)
		var mm = MiniMap.new()
		mm.city = city
		mm.main = main
		mm.big = true
		mm.vector = city.get("graph") != null
		mm.pan = center
		mm.zoom = 2.4
		mm.show_districts = false
		mm.size = Vector2(1024, 1024)
		flat.add_child(mm)
		var vp := SubViewport.new()
		vp.size = Vector2i(int(px.x), int(px.y))
		vp.transparent_bg = true
		vp.own_world_3d = true
		vp.msaa_3d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(vp)
		var plane := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(2, 2)
		plane.mesh = pm
		var m := ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = SH
		m.shader = sh
		m.set_shader_parameter("tex", flat.get_texture())
		plane.material_override = m
		vp.add_child(plane)
		var beam := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.006
		cy.bottom_radius = 0.006
		cy.height = 0.42
		beam.mesh = cy
		beam.position.y = 0.21
		var bm := ShaderMaterial.new()
		var bs := Shader.new()
		bs.code = BEAM
		bm.shader = bs
		beam.material_override = bm
		vp.add_child(beam)
		var glow := MeshInstance3D.new()
		var q := PlaneMesh.new()
		q.size = Vector2(0.34, 0.34)
		glow.mesh = q
		glow.position.y = 0.004
		var gm := ShaderMaterial.new()
		var gs := Shader.new()
		gs.code = GLOW
		gm.shader = gs
		glow.material_override = gm
		vp.add_child(glow)
		cam = Camera3D.new()
		cam.fov = 38.0
		vp.add_child(cam)
		_place()
	func _place() -> void:
		cam.position = Vector3(sin(ang) * 1.9, 1.55, cos(ang) * 1.9)
		cam.look_at(Vector3(0, -0.12, 0), Vector3.UP)
	func _process(d: float) -> void:
		ang += d * 0.06
		_place()

## Metro sxemasi kabi qadamlar (5-maslahat): o'tilgani havorang, hozirgisi yorug' nuqta.
class Steps extends Control:
	var names: Array = []
	var done := 0
	func _init(n: Array, d: int) -> void:
		names = n
		done = d
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var n := names.size()
		if n < 2:
			return
		var x0 := 10.0
		var x1 := size.x - 10.0
		var y := 10.0
		var xd := lerpf(x0, x1, clampf(float(done) / (n - 1), 0.0, 1.0))
		draw_line(Vector2(x0, y), Vector2(x1, y), Color(1, 1, 1, 0.22), 2.0, true)
		draw_line(Vector2(x0, y), Vector2(xd, y), Color(ICE, 0.35), 6.0, true)
		draw_line(Vector2(x0, y), Vector2(xd, y), ICE, 2.0, true)
		var f: Font = UI._font(MR, 500, 0)
		var fb: Font = UI._font(MR, 700, 0)
		for i in n:
			var x := lerpf(x0, x1, float(i) / (n - 1))
			if i < done:
				draw_circle(Vector2(x, y), 6, ICE)
			elif i == done:
				draw_circle(Vector2(x, y), 11, Color(ICE, 0.3))
				draw_circle(Vector2(x, y), 6, Color.WHITE)
			else:
				draw_circle(Vector2(x, y), 6, Color(0.05, 0.07, 0.1, 0.85))
				draw_arc(Vector2(x, y), 5.5, 0, TAU, 20, Color(1, 1, 1, 0.55), 2.0, true)
			var t := String(names[i])
			var ff: Font = fb if i == done else f
			var w := ff.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			draw_string(ff, Vector2(clampf(x - w / 2.0, 0, size.x - w), y + 34), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 1.0 if i <= done else 0.6))

## Sozlamalar qatori: chapda nom, o'ngda boshqaruv, pastida ingichka chiziq.
class Row extends HBoxContainer:
	func _init(name_t: String, ctl: Control = null) -> void:
		custom_minimum_size = Vector2(0, 60)
		add_theme_constant_override("separation", 16)
		var l := Label.new()
		l.text = name_t
		l.add_theme_font_override("font", UI._font(MR, 500, 0))
		l.add_theme_font_size_override("font_size", 16)
		l.add_theme_color_override("font_color", TXT)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.clip_text = true
		add_child(l)
		if ctl:
			ctl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			add_child(ctl)
	func _draw() -> void:
		draw_line(Vector2(0, size.y - 0.5), Vector2(size.x, size.y - 0.5), LINE, 1.0)

## Bo'lim tugmasi: katta ingichka belgi + bitta so'z, tanlanganda havorang chiziq (8-maslahat).
class TabBtn extends Button:
	var kind := "monitor"
	var on := false
	func _init(k: String, t: String) -> void:
		kind = k
		text = ""
		tooltip_text = ""
		set_meta("t", t)
		flat = true
		custom_minimum_size = Vector2(112, 92)
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		pressed.connect(func(): Sound.ui("ui_click", -10.0))
	func _draw() -> void:
		var hv := is_hovered() or has_focus()
		var c := ICE if on else Color(1, 1, 1, 0.95 if hv else 0.78)
		LineIcons.draw(self, kind, Vector2(size.x / 2.0, 22), 34.0, c, 1.3)
		var t := String(get_meta("t"))
		var f: Font = UI._font(MR, 700 if on else 500, 0)
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string(f, Vector2((size.x - w) / 2.0, 66), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 1.0 if on else 0.7))
		if on:
			draw_line(Vector2(size.x / 2.0 - 14, 82), Vector2(size.x / 2.0 + 14, 82), Color(ICE, 0.35), 6.0)
			draw_line(Vector2(size.x / 2.0 - 14, 82), Vector2(size.x / 2.0 + 14, 82), ICE, 2.0)

## Profil kartasi (11-maslahat): belgi, nom, FPS taxmini rangli nuqta bilan; bosiladi.
class Profile extends Button:
	var pane: Pane
	func _init(k: String, t: String, fps: String, dot: Color, sel: bool) -> void:
		flat = true
		custom_minimum_size = Vector2(256, 168)
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		pane = Pane.new(Vector2(24, 22), GLASS, 22.0, 16.0, dot)
		pane.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pane.set_selected(sel)
		add_child(pane)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 10)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pane.add_child(v)
		v.add_child(Ico.new(k, 26.0, ICE if sel else Color.WHITE, 1.5))
		var l := Label.new()
		l.text = t
		l.add_theme_font_override("font", UI._font(MR, 700, 0))
		l.add_theme_font_size_override("font_size", 16)
		v.add_child(l)
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 8)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var d := ColorRect.new()
		d.color = dot
		d.custom_minimum_size = Vector2(8, 8)
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(d)
		var fl := Label.new()
		fl.text = fps
		fl.add_theme_font_override("font", UI._font(MR, 500, 0))
		fl.add_theme_font_size_override("font_size", 13)
		fl.add_theme_color_override("font_color", SUB)
		r.add_child(fl)
		v.add_child(r)
		pressed.connect(func(): Sound.ui("ui_click", -10.0))

## Dialog tanlovi (27-maslahat): shisha doira, belgi va 2-3 so'z; raqam bilan ham tanlanadi.
class Bubble extends Button:
	var kind := "check"
	var label := ""
	var num := 1
	var main_opt := false
	func _init(k: String, t: String, n: int, primary := false) -> void:
		kind = k
		label = t
		num = n
		main_opt = primary
		flat = true
		custom_minimum_size = Vector2(170, 138)
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		mouse_entered.connect(func(): grab_focus())
		focus_entered.connect(func():
			queue_redraw()
			Sound.ui("ui_click", -18.0))
		focus_exited.connect(queue_redraw)
		pressed.connect(func(): Sound.ui("ui_open", -10.0))
	func _draw() -> void:
		var sel := has_focus()
		var c := Vector2(size.x / 2.0, 44)
		var base := Color(ICE, 0.3) if sel else Color(0.047, 0.07, 0.1, 0.5)
		for i in 5:
			draw_circle(c, 42.0 - i * 1.4, Color(base, base.a * (0.22 + i * 0.2)))
		if sel:
			draw_arc(c, 42.0, 0, TAU, 48, Color(ICE, 0.9), 1.5, true)
			draw_arc(c, 45.0, 0, TAU, 48, Color(ICE, 0.25), 4.0, true)
		else:
			draw_arc(c, 42.0, PI * 1.05, PI * 1.6, 20, Color(1, 1, 1, 0.55), 1.4, true)
		LineIcons.draw(self, kind, c, 30.0, Color.WHITE, 1.6)
		var f: Font = UI._font(MR, 700 if sel else 500, 0)
		var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_string(f, Vector2((size.x - w) / 2.0 + 1, 114 + 1), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0, 0, 0, 0.35))
		draw_string(f, Vector2((size.x - w) / 2.0, 114), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 1.0 if sel else 0.85))
		draw_string(UI._font(MR, 800, 0), Vector2(c.x + 34, 12), str(num), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.45))

## Tanlov matnidan belgi: 2-3 so'zli qisqa variantga belgi tanlaydi.
static func choice_icon(t: String, i: int) -> String:
	var l := t.to_lower()
	if "militsiya" in l or "politsiya" in l:
		return "police"
	if l.begins_with("yo'q") or "rad" in l:
		return "close"
	if "so'm" in l or "pul" in l or "olaman" in l:
		return "coin"
	if "keyin" in l:
		return "clock"
	if "qayer" in l or "?" in l:
		return "bubble"
	if "gaplash" in l or "yarash" in l:
		return "talk"
	return "check" if i == 0 else "bubble"

## Shisha oilasi uchun umumiy mavzu (do'kon, saqlash, yangilanish, mualliflar oynalari):
## tugmalar shaffof, ipak ip qirrali, ustiga kelganda yorishadi; bitta shrift, matn oq.
static var _theme: Theme
## Tungi shahar (UI prototipi): tugmalar to'q karta (#121824), 1 px oq 10% chiziq, kursorda moviy, tanlovda sariq.
static var neo := false
static func theme() -> Theme:
	if _theme:
		return _theme
	if neo:
		_theme = _theme_neo()
		return _theme
	var t := Theme.new()
	t.default_font = UI._font(MR, 500, 0)
	t.default_font_size = 16
	var mk := func(bg: Color, bd: Color) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = bd
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(14)
		sb.corner_detail = 8
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		sb.content_margin_top = 10
		sb.content_margin_bottom = 10
		return sb
	# Ko'k lavha: tugmalar ko'k emal plastinka, oq ingichka chiziq; tanlangan = sariq chiziq
	var cob := Color(0.114, 0.31, 0.612)
	t.set_stylebox("normal", "Button", mk.call(Color(cob, 0.9), Color(0.96, 0.95, 0.91, 0.45)))
	t.set_stylebox("hover", "Button", mk.call(Color(cob.lightened(0.12), 0.95), Color(0.96, 0.95, 0.91, 0.9)))
	t.set_stylebox("pressed", "Button", mk.call(Color(cob.darkened(0.15), 0.95), Color(1.0, 0.82, 0.25, 0.95)))
	t.set_stylebox("focus", "Button", mk.call(Color(1, 1, 1, 0.0), Color(1.0, 0.82, 0.25, 0.9)))
	t.set_stylebox("disabled", "Button", mk.call(Color(cob, 0.35), Color(1, 1, 1, 0.12)))
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		(t.get_stylebox(st, "Button") as StyleBoxFlat).set_corner_radius_all(9)
	t.set_color("font_color", "Button", TXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", ICE)
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.3))
	t.set_color("font_color", "Label", TXT)
	t.set_stylebox("panel", "PanelContainer", StyleBoxEmpty.new())
	var sep := StyleBoxLine.new()
	sep.color = Color(1, 1, 1, 0.1)
	t.set_stylebox("separator", "HSeparator", sep)
	var ln := StyleBoxFlat.new()
	ln.bg_color = Color(1, 1, 1, 0.05)
	ln.border_color = Color(1, 1, 1, 0.16)
	ln.set_border_width_all(1)
	ln.set_corner_radius_all(12)
	ln.content_margin_left = 12
	ln.content_margin_right = 12
	t.set_stylebox("normal", "LineEdit", ln)
	t.set_stylebox("focus", "LineEdit", ln)
	_theme = t
	return t

static func _theme_neo() -> Theme:
	var t := Theme.new()
	t.default_font = UI._font(MR, 600, 0)
	t.default_font_size = 16
	var mk := func(bg: Color, bd: Color, bw := 1) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		sb.border_color = bd
		sb.set_border_width_all(bw)
		sb.set_corner_radius_all(14)
		sb.corner_detail = 8
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		sb.content_margin_top = 10
		sb.content_margin_bottom = 10
		sb.anti_aliasing = true
		return sb
	var card := Color(0.07, 0.094, 0.141, 0.86)
	t.set_stylebox("normal", "Button", mk.call(card, Color(1, 1, 1, 0.10)))
	t.set_stylebox("hover", "Button", mk.call(card.lightened(0.06), Color(0.0, 0.94, 1.0, 0.7)))
	t.set_stylebox("pressed", "Button", mk.call(Color(1.0, 0.72, 0.0, 0.92), Color(1.0, 0.72, 0.0, 1.0)))
	t.set_stylebox("focus", "Button", mk.call(Color(1, 1, 1, 0.0), Color(1.0, 0.72, 0.0, 0.95), 2))
	t.set_stylebox("disabled", "Button", mk.call(Color(card, 0.4), Color(1, 1, 1, 0.06)))
	t.set_color("font_color", "Button", TXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color(0.05, 0.06, 0.1))
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.3))
	t.set_color("font_color", "Label", TXT)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.6))
	t.set_stylebox("panel", "PanelContainer", StyleBoxEmpty.new())
	var sep := StyleBoxLine.new()
	sep.color = Color(1, 1, 1, 0.1)
	t.set_stylebox("separator", "HSeparator", sep)
	var ln := StyleBoxFlat.new()
	ln.bg_color = Color(0.047, 0.063, 0.094, 0.7)
	ln.border_color = Color(1, 1, 1, 0.14)
	ln.set_border_width_all(1)
	ln.set_corner_radius_all(12)
	ln.content_margin_left = 12
	ln.content_margin_right = 12
	t.set_stylebox("normal", "LineEdit", ln)
	var lf: StyleBoxFlat = ln.duplicate()
	lf.border_color = Color(0.0, 0.94, 1.0, 0.8)
	t.set_stylebox("focus", "LineEdit", lf)
	return t

## Yuqori kontrast rejimi: barcha shisha panellar to'qroq va matn to'liq oq bo'ladi.
static var high_contrast := false

## Kursor (61-maslahat): oddiy holatda kichik oq nuqta, bosiladigan narsa ustida muzli halqa.
static var _cursor_done := false
static func setup_cursor() -> void:
	if _cursor_done or DisplayServer.get_name() == "headless":
		return
	_cursor_done = true
	var dot := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	var ring := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 24:
		for x in 24:
			var d := Vector2(x + 0.5 - 12, y + 0.5 - 12).length()
			var a := clampf(4.6 - d, 0.0, 1.0)
			var sh := clampf(6.5 - d, 0.0, 1.0) * 0.35
			dot.set_pixel(x, y, Color(1, 1, 1, a) if a > 0.0 else Color(0, 0, 0, sh))
	for y in 32:
		for x in 32:
			var d := Vector2(x + 0.5 - 16, y + 0.5 - 16).length()
			var a := clampf(1.0 - absf(d - 11.0) / 1.2, 0.0, 1.0)
			var c := clampf(2.6 - d, 0.0, 1.0)
			ring.set_pixel(x, y, Color(ICE, maxf(a, c)))
	Input.set_custom_mouse_cursor(ImageTexture.create_from_image(dot), Input.CURSOR_ARROW, Vector2(12, 12))
	Input.set_custom_mouse_cursor(ImageTexture.create_from_image(ring), Input.CURSOR_POINTING_HAND, Vector2(16, 16))

