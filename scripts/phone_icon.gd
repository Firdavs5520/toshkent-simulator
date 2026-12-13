extends Control
## Telefon ilovasi belgisi: gradientli "squircle" fon va kod bilan chizilgan oq piktogramma.
## Harflar o'rniga haqiqiy belgi (xarita nuqtasi, portfel, karta, chat, trubka va h.k.).

var id := ""
var col := Color(0.3, 0.5, 0.8)
var badge := 0
var hover := false

func _init(app_id := "", c := Color(0.3, 0.5, 0.8), b := 0) -> void:
	id = app_id
	col = c
	badge = b
	custom_minimum_size = Vector2(60, 60)
	mouse_entered.connect(func():
		hover = true
		queue_redraw())
	mouse_exited.connect(func():
		hover = false
		queue_redraw())

func _draw() -> void:
	var s := size
	var r := minf(s.x, s.y)
	var top := col.lightened(0.28)
	var bot := col.darkened(0.12)
	if hover:
		top = top.lightened(0.12)
		bot = bot.lightened(0.12)
	# vertikal gradient: bir nechta qatlam bilan
	var sb := StyleBoxFlat.new()
	sb.set_corner_radius_all(int(r * 0.27))
	sb.corner_detail = 10
	sb.bg_color = bot
	draw_style_box(sb, Rect2(Vector2.ZERO, s))
	var hi := StyleBoxFlat.new()
	hi.set_corner_radius_all(int(r * 0.27))
	hi.corner_detail = 10
	hi.bg_color = Color(top.r, top.g, top.b, 0.55)
	hi.corner_radius_bottom_left = int(r * 0.6)
	hi.corner_radius_bottom_right = int(r * 0.6)
	draw_style_box(hi, Rect2(Vector2.ZERO, Vector2(s.x, s.y * 0.62)))
	_glyph(s / 2.0, r * 0.5)
	if badge > 0:
		var bc := Vector2(s.x - 4, 4)
		draw_circle(bc, 10.0, Color(0.92, 0.16, 0.2))
		var f := ThemeDB.fallback_font
		var t := str(mini(badge, 99))
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(f, bc + Vector2(-w / 2.0, 4.5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)

func _glyph(c: Vector2, k: float) -> void:
	var w := Color(1, 1, 1, 0.97)
	var lw := maxf(2.0, k * 0.13)
	match id:
		"map":
			draw_circle(c + Vector2(0, -k * 0.2), k * 0.42, w)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-k * 0.36, -k * 0.02), c + Vector2(k * 0.36, -k * 0.02), c + Vector2(0, k * 0.62)]), w)
			draw_circle(c + Vector2(0, -k * 0.2), k * 0.17, col)
		"jobs":
			draw_rect(Rect2(c + Vector2(-k * 0.62, -k * 0.3), Vector2(k * 1.24, k * 0.86)), w)
			draw_rect(Rect2(c + Vector2(-k * 0.24, -k * 0.52), Vector2(k * 0.48, k * 0.26)), w, false, lw)
			draw_line(c + Vector2(-k * 0.62, k * 0.02), c + Vector2(k * 0.62, k * 0.02), col, lw)
		"bank":
			draw_rect(Rect2(c + Vector2(-k * 0.66, -k * 0.42), Vector2(k * 1.32, k * 0.84)), w)
			draw_rect(Rect2(c + Vector2(-k * 0.66, -k * 0.24), Vector2(k * 1.32, k * 0.18)), col)
			draw_rect(Rect2(c + Vector2(-k * 0.5, k * 0.12), Vector2(k * 0.4, k * 0.12)), col)
		"msg":
			draw_circle(c + Vector2(0, -k * 0.08), k * 0.56, w)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-k * 0.38, k * 0.2), c + Vector2(-k * 0.08, k * 0.38), c + Vector2(-k * 0.5, k * 0.62)]), w)
			for i in 3:
				draw_circle(c + Vector2((i - 1) * k * 0.28, -k * 0.08), k * 0.08, col)
		"contacts":
			var pts := PackedVector2Array()
			for i in 13:
				var a := lerpf(0.15, 1.85, i / 12.0) * PI / 2.0 + PI / 2.0
				pts.append(c + Vector2(k * 0.1, -k * 0.1) + Vector2(cos(a), sin(a)) * k * 0.6)
			draw_polyline(pts, w, k * 0.28)
			draw_circle(pts[0], k * 0.18, w)
			draw_circle(pts[pts.size() - 1], k * 0.18, w)
		"taxi":
			draw_rect(Rect2(c + Vector2(-k * 0.66, -k * 0.08), Vector2(k * 1.32, k * 0.42)), w)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-k * 0.42, -k * 0.08), c + Vector2(-k * 0.26, -k * 0.42), c + Vector2(k * 0.26, -k * 0.42), c + Vector2(k * 0.42, -k * 0.08)]), w)
			draw_rect(Rect2(c + Vector2(-k * 0.14, -k * 0.62), Vector2(k * 0.28, k * 0.14)), w)
			draw_circle(c + Vector2(-k * 0.38, k * 0.36), k * 0.16, col.darkened(0.4))
			draw_circle(c + Vector2(k * 0.38, k * 0.36), k * 0.16, col.darkened(0.4))
		"gallery", "blog":
			draw_rect(Rect2(c + Vector2(-k * 0.6, -k * 0.5), Vector2(k * 1.2, k * 1.0)), w, false, lw)
			draw_circle(c + Vector2(k * 0.25, -k * 0.2), k * 0.13, w)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-k * 0.55, k * 0.45), c + Vector2(-k * 0.15, -k * 0.05), c + Vector2(k * 0.15, k * 0.25), c + Vector2(k * 0.3, k * 0.1), c + Vector2(k * 0.55, k * 0.45)]), w)
			if id == "blog":
				draw_circle(c, k * 0.0, w)
		"docs":
			draw_rect(Rect2(c + Vector2(-k * 0.66, -k * 0.44), Vector2(k * 1.32, k * 0.88)), w)
			draw_circle(c + Vector2(-k * 0.3, -k * 0.04), k * 0.2, col)
			for i in 3:
				draw_line(c + Vector2(k * 0.02, -k * 0.2 + i * k * 0.2), c + Vector2(k * 0.5, -k * 0.2 + i * k * 0.2), col, lw * 0.8)
		"radio":
			draw_circle(c + Vector2(0, k * 0.18), k * 0.16, w)
			for i in 2:
				draw_arc(c + Vector2(0, k * 0.18), k * (0.38 + i * 0.24), -PI * 0.8, -PI * 0.2, 16, w, lw)
			draw_line(c + Vector2(0, k * 0.3), c + Vector2(0, k * 0.66), w, lw)
		"weather":
			draw_circle(c + Vector2(-k * 0.18, -k * 0.16), k * 0.36, Color(1, 0.86, 0.3))
			draw_circle(c + Vector2(k * 0.12, k * 0.2), k * 0.3, w)
			draw_circle(c + Vector2(-k * 0.28, k * 0.28), k * 0.22, w)
			draw_circle(c + Vector2(k * 0.44, k * 0.3), k * 0.2, w)
			draw_rect(Rect2(c + Vector2(-k * 0.28, k * 0.3), Vector2(k * 0.72, k * 0.2)), w)
		"tow":
			draw_line(c + Vector2(-k * 0.5, k * 0.5), c + Vector2(k * 0.4, -k * 0.5), w, lw * 1.4)
			draw_arc(c + Vector2(k * 0.2, k * 0.25), k * 0.25, 0, PI, 12, w, lw)
			draw_line(c + Vector2(k * 0.4, -k * 0.5), c + Vector2(k * 0.45, k * 0.25), w, lw * 0.7)
		"stats":
			for i in 4:
				var hh := k * (0.35 + 0.25 * i)
				draw_rect(Rect2(c + Vector2(-k * 0.6 + i * k * 0.33, k * 0.55 - hh), Vector2(k * 0.22, hh)), w)
		"achv":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-k * 0.42, -k * 0.55), c + Vector2(k * 0.42, -k * 0.55), c + Vector2(k * 0.3, -k * 0.05), c + Vector2(0, k * 0.12), c + Vector2(-k * 0.3, -k * 0.05)]), w)
			draw_arc(c + Vector2(-k * 0.42, -k * 0.32), k * 0.2, PI * 0.5, PI * 1.5, 10, w, lw * 0.8)
			draw_arc(c + Vector2(k * 0.42, -k * 0.32), k * 0.2, -PI * 0.5, PI * 0.5, 10, w, lw * 0.8)
			draw_rect(Rect2(c + Vector2(-k * 0.08, k * 0.1), Vector2(k * 0.16, k * 0.3)), w)
			draw_rect(Rect2(c + Vector2(-k * 0.32, k * 0.4), Vector2(k * 0.64, k * 0.16)), w)
		"promo":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-k * 0.6, -k * 0.1), c + Vector2(-k * 0.1, -k * 0.6), c + Vector2(k * 0.6, -k * 0.6), c + Vector2(k * 0.6, k * 0.1), c + Vector2(k * 0.1, k * 0.6)]), w)
			draw_circle(c + Vector2(k * 0.3, -k * 0.3), k * 0.12, col)
		"mulk":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-k * 0.66, -k * 0.02), c + Vector2(0, -k * 0.62), c + Vector2(k * 0.66, -k * 0.02)]), w)
			draw_rect(Rect2(c + Vector2(-k * 0.46, -k * 0.04), Vector2(k * 0.92, k * 0.6)), w)
			draw_rect(Rect2(c + Vector2(-k * 0.12, k * 0.18), Vector2(k * 0.24, k * 0.38)), col)
		"food":
			draw_rect(Rect2(c + Vector2(-k * 0.5, -k * 0.3), Vector2(k * 1.0, k * 0.86)), w)
			draw_arc(c + Vector2(0, -k * 0.3), k * 0.26, PI, TAU, 12, w, lw)
		"games":
			draw_rect(Rect2(c + Vector2(-k * 0.66, -k * 0.3), Vector2(k * 1.32, k * 0.66)), w)
			draw_line(c + Vector2(-k * 0.5, k * 0.03), c + Vector2(-k * 0.2, k * 0.03), col, lw)
			draw_line(c + Vector2(-k * 0.35, -k * 0.12), c + Vector2(-k * 0.35, k * 0.18), col, lw)
			draw_circle(c + Vector2(k * 0.3, -k * 0.06), k * 0.08, col)
			draw_circle(c + Vector2(k * 0.46, k * 0.12), k * 0.08, col)
		"sozlama":
			for i in 8:
				var a := i * TAU / 8.0
				draw_line(c + Vector2(cos(a), sin(a)) * k * 0.3, c + Vector2(cos(a), sin(a)) * k * 0.62, w, lw * 1.6)
			draw_circle(c, k * 0.42, w)
			draw_circle(c, k * 0.17, col)
		_:
			draw_circle(c, k * 0.45, w)
