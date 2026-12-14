extends Control
## Tezkor g'ildirak (shisha maslahati 43): Tab ni ushlab turing, sichqoncha bilan yo'nalish tanlang, qo'yib yuboring.
## Ochiq paytda dunyo sekinlashadi (0.25x), orqa fon xira shisha. Qisqa bosish avvalgidek telefonni ochadi.
const Glass = preload("res://scripts/glass.gd")
const LineIcons = preload("res://scripts/line_icons.gd")
const Sound = preload("res://scripts/sound.gd")

## [id, ikonka, nom]
const ITEMS := [["phone", "phone", "Telefon"], ["map", "map", "Xarita"], ["docs", "id", "Hujjatlar"],
	["wallet", "wallet", "Hamyon"], ["photo", "camera", "Foto"], ["radio", "music", "Radio"]]
const R_IN := 92.0
const R_OUT := 190.0

var main
var sel := -1
var _dir := Vector2.ZERO
var _a := 0.0
var _back: Control
var _name: Label
var _sub: Label
var _ring: Control

func setup(m) -> void:
	main = m
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_ring = Control.new()
	_ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.draw.connect(_draw_ring)
	add_child(_ring)
	_name = Glass.spaced("", 22, 300, 0.24)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_name.size = Vector2(240, 34)
	add_child(_name)
	_sub = Glass.cap("", 12)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_sub.size = Vector2(240, 20)
	add_child(_sub)

func open() -> void:
	if visible:
		return
	sel = -1
	_dir = Vector2.ZERO
	_back = Glass.Backdrop.new(get_viewport(), 0.28, 3)
	add_child(_back)
	move_child(_back, 0)
	visible = true
	_a = 0.0
	Engine.time_scale = 0.25
	Sound.ui("open")
	_label()
	_ring.queue_redraw()

func close() -> void:
	if not visible:
		return
	visible = false
	Engine.time_scale = 1.0
	if is_instance_valid(_back):
		_back.queue_free()

## Tanlanganini bajaradi va yopadi. Tanlanmagan bo'lsa shunchaki yopiladi.
func choose() -> String:
	var id: String = String(ITEMS[sel][0]) if sel >= 0 else ""
	close()
	if id != "":
		Sound.ui("click")
		main.radial_action(id)
	return id

func _input(e: InputEvent) -> void:
	if not visible:
		return
	if e is InputEventKey and e.pressed and (e as InputEventKey).keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseMotion:
		_dir += (e as InputEventMouseMotion).relative
		if _dir.length() > 140.0:
			_dir = _dir.normalized() * 140.0
		_pick()
	elif e is InputEventJoypadMotion:
		var v := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
		if v.length() > 0.5:
			_dir = v * 140.0
			_pick()

func _pick() -> void:
	if _dir.length() < 36.0:
		return
	var n := ITEMS.size()
	# 0-element tepada, soat yo'nalishida
	var ang := fposmod(atan2(_dir.x, -_dir.y), TAU)
	var i := int(round(ang / (TAU / n))) % n
	if i != sel:
		sel = i
		Sound.ui("click", -14.0)
		_label()
		_ring.queue_redraw()

func _label() -> void:
	var c := size / 2.0
	_name.text = String(ITEMS[sel][2]).to_upper() if sel >= 0 else "TANLANG"
	_name.position = c - Vector2(120, 24)
	_sub.text = "qo'yib yuboring" if sel >= 0 else "sichqonchani suring"
	_sub.position = c + Vector2(-120, 12)

func _process(delta: float) -> void:
	if visible and _a < 1.0:
		_a = minf(1.0, _a + delta / maxf(0.05, Engine.time_scale) / Glass.T_IN)
		modulate.a = 1.0 - pow(1.0 - _a, 3.0)
		_ring.queue_redraw()

func _draw_ring() -> void:
	var c := _ring.size / 2.0
	var n := ITEMS.size()
	var step := TAU / n
	var k := 0.9 + 0.1 * (1.0 - pow(1.0 - _a, 3.0))
	var ro := R_OUT * k
	var ri := R_IN * k
	# shisha halqa: segmentlar orasida ingichka bo'shliq
	for i in n:
		var a0 := -PI / 2.0 + (i - 0.5) * step + 0.025
		var a1 := a0 + step - 0.05
		var pts := PackedVector2Array()
		for s in 13:
			var t := a0 + (a1 - a0) * s / 12.0
			pts.append(c + Vector2(cos(t), sin(t)) * ro)
		for s in 13:
			var t := a1 - (a1 - a0) * s / 12.0
			pts.append(c + Vector2(cos(t), sin(t)) * ri)
		var on := i == sel
		_ring.draw_colored_polygon(pts, Color(0.62, 0.89, 1.0, 0.2) if on else Color(0.047, 0.07, 0.1, 0.55))
		# "ipak ip" chizig'i: tashqi qirrada yupqa oq, tanlanganda havorang
		var arc := PackedVector2Array()
		for s in 13:
			var t := a0 + (a1 - a0) * s / 12.0
			arc.append(c + Vector2(cos(t), sin(t)) * (ro - 0.5))
		_ring.draw_polyline(arc, Glass.ICE if on else Color(1, 1, 1, 0.22), 1.6 if on else 1.0, true)
		var mid := -PI / 2.0 + i * step
		var ic := c + Vector2(cos(mid), sin(mid)) * (ri + ro) * 0.5
		LineIcons.draw(_ring, String(ITEMS[i][1]), ic, 30.0 if on else 26.0, Glass.ICE if on else Color(1, 1, 1, 0.9), 1.6)
	# markaz: kichik shisha doira va yo'nalish nuqtasi
	_ring.draw_circle(c, ri - 10.0, Color(0.047, 0.07, 0.1, 0.42))
	_ring.draw_arc(c, ri - 10.0, 0.0, TAU, 48, Color(1, 1, 1, 0.12), 1.0, true)
	if _dir.length() > 8.0:
		_ring.draw_circle(c + _dir.normalized() * (ri - 18.0), 3.5, Glass.ICE)
