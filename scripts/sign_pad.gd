extends Control
## Imzo paneli: sichqoncha yoki barmoq bilan chiziladi. readonly = true bo'lsa faqat ko'rsatadi
## (ID kartadagi imzo). Chiziqlar SRC o'lchamida saqlanadi va chizishda masshtablanadi.

signal changed

const SRC := Vector2(460, 170)
const INK := Color(0.07, 0.12, 0.38)

var strokes: Array = []                       # Array[PackedVector2Array], SRC koordinatalarida
var readonly := false
var paper := true                             # oq qog'oz fon
var _cur := PackedVector2Array()
var _down := false

func _ready() -> void:
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = SRC
	mouse_filter = Control.MOUSE_FILTER_IGNORE if readonly else Control.MOUSE_FILTER_STOP

## Chizilgan nuqtalar soni (imzo yetarlimi).
func points() -> int:
	var n := _cur.size()
	for s in strokes:
		n += (s as PackedVector2Array).size()
	return n

func clear_pad() -> void:
	strokes.clear()
	_cur = PackedVector2Array()
	queue_redraw()
	changed.emit()

## Sinov uchun: avtomatik imzo (to'lqinsimon chiziq va tagiga chiziq).
func auto_sign() -> void:
	var a := PackedVector2Array()
	for i in 40:
		var t := float(i) / 39.0
		a.append(Vector2(60.0 + t * 300.0, 95.0 - sin(t * 11.0) * 28.0 * (1.0 - t * 0.5)))
	strokes.append(a)
	strokes.append(PackedVector2Array([Vector2(80, 128), Vector2(390, 118)]))
	queue_redraw()
	changed.emit()

func _to_src(p: Vector2) -> Vector2:
	return p * SRC / size if size.x > 0.0 else p

func _gui_input(e: InputEvent) -> void:
	if readonly:
		return
	var press := false
	var release := false
	var move := false
	var pos := Vector2.ZERO
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		press = e.pressed
		release = not e.pressed
		pos = e.position
	elif e is InputEventScreenTouch:
		press = e.pressed
		release = not e.pressed
		pos = e.position
	elif (e is InputEventMouseMotion or e is InputEventScreenDrag) and _down:
		move = true
		pos = e.position
	if press:
		_down = true
		_cur = PackedVector2Array([_to_src(pos)])
	elif move:
		var q := _to_src(pos)
		if _cur.is_empty() or _cur[_cur.size() - 1].distance_to(q) > 1.5:
			_cur.append(q)
	elif release and _down:
		_down = false
		if _cur.size() > 1:
			strokes.append(_cur)
		_cur = PackedVector2Array()
		changed.emit()
	else:
		return
	accept_event()
	queue_redraw()

func _line(a: PackedVector2Array, k: Vector2, w: float) -> void:
	if a.size() < 2:
		return
	var b := PackedVector2Array()
	for p in a:
		b.append(p * k)
	draw_polyline(b, INK, w, true)

func _draw() -> void:
	var k := size / SRC
	if paper:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.97, 0.96, 0.92))
		draw_line(Vector2(size.x * 0.08, size.y * 0.78), Vector2(size.x * 0.92, size.y * 0.78), Color(0.6, 0.62, 0.68), 1.0)
		draw_string(get_theme_default_font(), Vector2(size.x * 0.08, size.y * 0.74), "×", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.55, 0.57, 0.62))
	var w := maxf(1.2, 2.6 * k.y)
	for s in strokes:
		_line(s, k, w)
	_line(_cur, k, w)
