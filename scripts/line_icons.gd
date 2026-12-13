const UI = preload("res://scripts/ui_kit.gd")
## Ingichka chiziqli oq belgilar (muzli shisha HUD uchun, 24x24 to'rda chiziladi).
## Firdavs 20:07: iloji boricha belgi, kam matn. Bu to'plamda yo'q belgi UI.draw_icon ga o'tadi.

static func _p(c: Vector2, k: float, pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in pts:
		out.append(c + (Vector2(q[0], q[1]) - Vector2(12, 12)) * k)
	return out

static func _arc_pts(cx: float, cy: float, r: float, a0: float, a1: float, n := 14) -> Array:
	var out := []
	for i in n + 1:
		var a := deg_to_rad(lerpf(a0, a1, float(i) / float(n)))
		out.append([cx + cos(a) * r, cy + sin(a) * r])
	return out

## Belgi chizish: c markaz, s o'lcham (px), col rang, wt chiziq qalinligi (24 to'rda).
static func draw(ci: CanvasItem, kind: String, c: Vector2, s: float, col: Color, wt := 1.6) -> void:
	var k := s / 24.0
	var w := maxf(1.2, wt * k)
	var L := func(pts: Array) -> void:
		ci.draw_polyline(_p(c, k, pts), col, w, true)
	var C := func(cx: float, cy: float, r: float) -> void:
		ci.draw_arc(c + (Vector2(cx, cy) - Vector2(12, 12)) * k, r * k, 0.0, TAU, 28, col, w, true)
	match kind:
		"coin":
			C.call(12, 12, 8)
			L.call([[14.5, 9.2], [10.6, 9.2], [9.6, 10.4], [10.6, 11.8], [13.4, 12.2], [14.4, 13.6], [13.4, 14.8], [9.5, 14.8]])
			L.call([[12, 7.6], [12, 9.2]])
			L.call([[12, 14.8], [12, 16.4]])
		"moon":
			var o := _arc_pts(12, 12, 8, 40, 330, 18)
			var i2 := _arc_pts(16.5, 8.5, 6.6, 120, 15, 12)
			L.call(o + i2 + [o[0]])
		"sun":
			C.call(12, 12, 4)
			for a in 8:
				var an := TAU * a / 8.0
				L.call([[12 + cos(an) * 7, 12 + sin(an) * 7], [12 + cos(an) * 9, 12 + sin(an) * 9]])
		"flag":
			L.call([[6, 21], [6, 4]])
			L.call([[6, 4], [17, 4], [14.5, 7.5], [17, 11], [6, 11]])
		"chat", "sms", "talk":
			L.call(_arc_pts(6.5, 6.5, 2.5, 180, 270, 4) + _arc_pts(17.5, 6.5, 2.5, 270, 360, 4) + _arc_pts(17.5, 13.5, 2.5, 0, 90, 4) + [[10, 16], [6.5, 19.5], [6.5, 16], [6.5, 16]] + _arc_pts(6.5, 13.5, 2.5, 90, 180, 4) + [[4, 6.5]])
		"fuel":
			L.call([[5, 20], [5, 5.5], [6.5, 4], [12.5, 4], [14, 5.5], [14, 20]])
			L.call([[4, 20], [15, 20]])
			L.call([[14, 9], [16.5, 9], [18, 10.5], [18, 16], [19.5, 17.5], [21, 16], [21, 8], [18, 5]])
			L.call([[7.5, 8], [11.5, 8]])
		"clock":
			C.call(12, 12, 8)
			L.call([[12, 8], [12, 12], [14.5, 14]])
		"car":
			L.call([[5, 16], [5, 12], [7, 7], [17, 7], [19, 12], [19, 16], [5, 16]])
			L.call([[5, 12], [19, 12]])
			L.call([[7.5, 16], [7.5, 18.5]])
			L.call([[16.5, 16], [16.5, 18.5]])
		"cap", "school":
			L.call([[3, 9], [12, 5], [21, 9], [12, 13], [3, 9]])
			L.call([[7, 11], [7, 15.5]] + _arc_pts(12, 13.5, 5.4, 158, 22, 8) + [[17, 11]])
			L.call([[21, 9], [21, 14]])
		"health", "heart":
			var hp := []
			for i in 25:
				var t := TAU * float(i) / 24.0
				hp.append([12 + 8.0 * pow(sin(t), 3), 11.0 - 0.5 * (13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t))])
			L.call(hp)
		"food":
			L.call([[7, 3], [7, 21]])
			L.call([[5, 3], [5, 8]] + _arc_pts(7, 8, 2, 180, 0, 6) + [[9, 3]])
			L.call([[16, 21], [16, 3], [13.5, 6.5], [13, 10], [16, 10]])
		"gov":
			L.call([[4, 20], [20, 20]])
			L.call([[5, 10], [19, 10]])
			L.call([[12, 4], [19, 8], [5, 8], [12, 4]])
			for x in [7.0, 12.0, 17.0]:
				L.call([[x, 10], [x, 18]])
		"shirt":
			L.call([[8, 4], [4, 7], [6, 10], [8, 9], [8, 20], [16, 20], [16, 9], [18, 10], [20, 7], [16, 4], [14, 6], [10, 6], [8, 4]])
		"bag":
			L.call([[6, 8], [18, 8], [17, 20], [7, 20], [6, 8]])
			L.call([[9, 8]] + _arc_pts(12, 6.5, 3, 180, 360, 8) + [[15, 8]])
		"pin":
			L.call(_arc_pts(12, 10.5, 6, 150, 390, 16) + [[12, 21], _arc_pts(12, 10.5, 6, 150, 150, 1)[0]])
			C.call(12, 10.5, 2)
		"route":
			C.call(6, 18, 2)
			C.call(18, 6, 2)
			L.call([[8, 18], [15.5, 18]] + _arc_pts(15.5, 15, 3, 90, -90, 8) + [[8.5, 12]] + _arc_pts(8.5, 9, 3, 90, 270, 8) + [[16, 6]])
		"search":
			C.call(11, 11, 6)
			L.call([[15.5, 15.5], [20, 20]])
		"plus":
			L.call([[12, 6], [12, 18]])
			L.call([[6, 12], [18, 12]])
		"minus":
			L.call([[6, 12], [18, 12]])
		"close":
			L.call([[7, 7], [17, 17]])
			L.call([[17, 7], [7, 17]])
		"locate":
			C.call(12, 12, 3)
			C.call(12, 12, 7)
			for d in [[12, 3, 12, 5], [12, 19, 12, 21], [3, 12, 5, 12], [19, 12, 21, 12]]:
				L.call([[d[0], d[1]], [d[2], d[3]]])
		"eye":
			L.call(_arc_pts(12, 20, 11, 215, 325, 10))
			L.call(_arc_pts(12, 4, 11, 35, 145, 10))
			C.call(12, 12, 2.5)
		"compass":
			C.call(12, 12, 8)
			L.call([[14.8, 9.2], [13, 13], [9.2, 14.8], [11, 11], [14.8, 9.2]])
		"layers":
			L.call([[12, 4], [20, 8.5], [12, 13], [4, 8.5], [12, 4]])
			L.call([[4, 13], [12, 17.5], [20, 13]])
		"warn":
			L.call([[12, 4], [21, 19.5], [3, 19.5], [12, 4]])
			L.call([[12, 10], [12, 14]])
			L.call([[12, 16.6], [12, 16.8]])
		"info":
			C.call(12, 12, 8)
			L.call([[12, 11], [12, 16]])
			L.call([[12, 8], [12, 8.2]])
		"metro":
			C.call(12, 12, 8)
			L.call([[8, 16], [8, 8.5], [12, 13], [16, 8.5], [16, 16]])
		"dist":
			L.call([[4, 6], [9, 4], [15, 6], [20, 4], [20, 18], [15, 20], [9, 18], [4, 20], [4, 6]])
			L.call([[9, 4], [9, 18]])
			L.call([[15, 6], [15, 20]])
		"wrench":
			L.call([[14, 6]] + _arc_pts(16.5, 7.5, 3.5, 200, 470, 10) + [[9, 15], [6, 18]])
		_:
			UI.draw_icon(ci, kind, c, s, col)

## Choy piyolasi: ichidagi choy darajasi = to'qlik (halqa yoki chiziq yo'q).
static func piyola(ci: CanvasItem, c: Vector2, s: float, level: float, col := Color.WHITE, tea := Color(0.95, 0.7, 0.35, 0.92)) -> void:
	var k := s / 24.0
	var cup := PackedVector2Array()
	cup.append(c + (Vector2(4, 9) - Vector2(12, 12)) * k)
	cup.append(c + (Vector2(20, 9) - Vector2(12, 12)) * k)
	for q in _arc_pts(12, 13.5, 6.6, 15, 165, 10):
		cup.append(c + (Vector2(q[0], q[1]) - Vector2(12, 12)) * k)
	# choy: kosaning pastki qismi, darajaga qarab
	var top := lerpf(19.8, 9.6, clampf(level, 0.0, 1.0))
	if level > 0.02:
		ci.draw_colored_polygon(_clip_cup(cup, top, c, k), tea)
	var outline := cup.duplicate()
	outline.append(cup[0])
	ci.draw_polyline(outline, col, maxf(1.2, 1.6 * k), true)
	ci.draw_polyline(_p(c, k, [[9, 6.5], [9.6, 5.5], [9, 4.5]]), Color(col, 0.7), maxf(1.0, 1.3 * k), true)
	ci.draw_polyline(_p(c, k, [[13, 6.5], [13.6, 5.5], [13, 4.5]]), Color(col, 0.7), maxf(1.0, 1.3 * k), true)

static func _clip_cup(cup: PackedVector2Array, top: float, c: Vector2, k: float) -> PackedVector2Array:
	# kosa ko'pburchagini "top" chizig'idan pastini qoldirib kesish
	var ty := c.y + (top - 12.0) * k
	var rect := PackedVector2Array([Vector2(c.x - 20 * k, ty), Vector2(c.x + 20 * k, ty), Vector2(c.x + 20 * k, c.y + 20 * k), Vector2(c.x - 20 * k, c.y + 20 * k)])
	var r := Geometry2D.intersect_polygons(cup, rect)
	return r[0] if r.size() > 0 else PackedVector2Array()
