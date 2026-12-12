extends Control
## Mini-xarita (o'yinchi atrofidagi 400 m) va katta xarita (butun shahar).
## Binolar, bog'lar, suv, metro, xizmat joylari, navigator yo'li ko'rinadi.

const UI = preload("res://scripts/ui_kit.gd")

var city
var main
var big := false            # katta xarita rejimi
var span := 420.0           # kichik xaritada ko'rinadigan masofa (m)
var zoom := 1.0
var pan := Vector2.ZERO
var _drag := false

func _process(_d: float) -> void:
	if is_visible_in_tree():
		queue_redraw()

func _center() -> Vector2:
	if big:
		return pan
	var p: Vector3 = main.player_pos()
	return Vector2(p.x, p.z)

func _scale() -> float:
	if big:
		return minf(size.x, size.y) / 1050.0 * zoom
	return size.x / span

## dunyo -> ekran (shimol tepada, sharq o'ngda: x kamayadi)
func mp(x: float, z: float) -> Vector2:
	var c := _center()
	var k := _scale()
	return size / 2.0 + Vector2((c.x - x) * k, (c.y - z) * k)

func screen_to_world(s: Vector2) -> Vector2:
	var c := _center()
	var k := _scale()
	var d := (s - size / 2.0) / k
	return Vector2(c.x - d.x, c.y - d.y)

func rw(r: Rect2) -> Rect2:
	var a := mp(r.end.x, r.end.y)
	return Rect2(a, r.size * _scale())

func _gui_input(e: InputEvent) -> void:
	if not big:
		return
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom = minf(zoom * 1.2, 6.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom = maxf(zoom / 1.2, 0.8)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_drag = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var w := screen_to_world(mb.position)
			main.set_waypoint(w)
	elif e is InputEventMouseMotion and _drag:
		var mm := e as InputEventMouseMotion
		pan += mm.relative / _scale()

func _draw() -> void:
	var k := _scale()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.36, 0.47, 0.3))
	draw_rect(rw(Rect2(-500, -500, 1000, 1000)), Color(0.55, 0.52, 0.42))
	for bx in [-480.0, -240.0, 0.0, 240.0]:
		for bz in [-480.0, -240.0, 0.0, 240.0]:
			draw_rect(rw(Rect2(bx + 14, bz + 14, 212, 212)), Color(0.5, 0.6, 0.38))
	for pl in city.plazas:
		draw_rect(rw(pl), Color(0.82, 0.78, 0.7))
	for wt in city.waters:
		draw_rect(rw(wt), Color(0.25, 0.5, 0.75))
	var rw_px := maxf(2.0, 20.0 * k)
	for l in city.road_lines:
		draw_line(mp(l[0].x, l[0].y), mp(l[1].x, l[1].y), Color(0.24, 0.25, 0.27), rw_px)
	draw_arc(mp(0, 0), 72.0 * k, 0, TAU, 64, Color(0.24, 0.25, 0.27), rw_px)
	for pk in city.parks:
		draw_circle(mp(pk[0].x, pk[0].y), float(pk[1]) * k, Color(0.36, 0.55, 0.28))
	for r in city.footprints:
		if absf(r.get_center().x) < 500.0 and absf(r.get_center().y) < 500.0:
			draw_rect(rw(r), Color(0.88, 0.85, 0.78))
	draw_circle(mp(360, 360), 32.0 * k, Color(0.12, 0.53, 0.75))
	# navigator yo'li
	var path: PackedVector2Array = main.route
	if path.size() >= 2:
		var pts := PackedVector2Array()
		for p in path:
			pts.append(mp(p.x, p.y))
		draw_polyline(pts, Color(0.15, 0.55, 1.0), maxf(3.0, 7.0 * k), true)
	# xizmat joylari
	var font := ThemeDB.fallback_font
	for pz in city.POIS:
		var p: Vector2 = pz["pos"]
		var s := mp(p.x, p.y)
		draw_circle(s, 6.0 if not big else 8.0, pz["col"])
		draw_arc(s, 6.0 if not big else 8.0, 0, TAU, 16, Color.WHITE, 1.5)
		if big:
			draw_string(font, s + Vector2(10, 5), pz["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	for mt in city.metro:
		var s2 := mp(mt[1].x, mt[1].y)
		draw_rect(Rect2(s2 - Vector2(6, 6), Vector2(12, 12)), Color(0.1, 0.35, 0.85))
		draw_string(font, s2 - Vector2(4, -5), "M", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
		if big and zoom > 1.4:
			draw_string(font, s2 + Vector2(9, 4), mt[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.75, 0.85, 1.0))
	if big:
		for lb in city.labels:
			var s3 := mp(lb[1].x, lb[1].y)
			draw_string(font, s3 - Vector2(60, 0), lb[0], HORIZONTAL_ALIGNMENT_CENTER, 120, 16, Color(1, 1, 1, 0.95))
	# manzil
	var tp = main.target
	if tp != null:
		var pulse := 6.0 + 2.0 * sin(Time.get_ticks_msec() / 160.0)
		var ts := mp(tp.x, tp.y)
		if not big:
			ts = ts.clamp(Vector2(8, 8), size - Vector2(8, 8))
		draw_circle(ts, pulse, main.target_color)
		draw_arc(ts, pulse, 0, TAU, 24, Color.BLACK, 1.5)
	# militsiya
	for p in main.police.pursuers:
		var b: Node3D = p["body"]
		draw_circle(mp(b.position.x, b.position.z), 5.0, Color(1, 0.2, 0.2) if fmod(Time.get_ticks_msec() / 250.0, 2.0) < 1.0 else Color(0.2, 0.4, 1))
	# o'yinchi
	var h: float = main.player_heading()
	var pp: Vector3 = main.player_pos()
	var c := mp(pp.x, pp.z)
	var f := Vector2(-sin(h), -cos(h))
	var r2 := Vector2(-f.y, f.x)
	var pts2 := PackedVector2Array([c + f * 11.0, c - f * 6.0 + r2 * 7.0, c - f * 3.0, c - f * 6.0 - r2 * 7.0])
	draw_colored_polygon(pts2, Color.WHITE)
	pts2.append(pts2[0])
	draw_polyline(pts2, Color.BLACK, 1.5)
	draw_string(font, Vector2(size.x / 2.0 - 8.0, 18.0), "Sh", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.35, 1, 0.45, 0.6), false, 2.0)
	if big:
		draw_string(font, Vector2(16, size.y - 16), "Chap tugma: manzil belgilash · G'ildirak: kattalashtirish · O'ng tugma: surish · M: yopish", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
