extends Control
## Sensorli boshqaruv (mobil-birinchi, 12-18): chap yarimda "suzuvchi" joystik (barmoq qo'yilgan joyda paydo bo'ladi),
## o'ng yarimda surish = kamera, o'ng pastda vaziyatga qarab chiqadigan harakat tugmasi (doira + E yo'q: tugma
## faqat yonida haqiqiy narsa bo'lganda chiqadi va uning nomini aytadi), sakrash. Windows sinovida sichqoncha
## barmoq o'rnida ishlaydi (--touch yoki sozlama). Tugmalar InputEventAction yuboradi: o'yin klaviaturadagidek ishlaydi.

const MobUI = preload("res://scripts/mob_ui.gd")
const UI = preload("res://scripts/ui_kit.gd")

const STICK_R := 118.0          # joystik radiusi (sahna px)
const DEAD := 0.14
const RUN_AT := 0.93            # oxirigacha surilsa: yugurish
const CAM_K := 0.0052           # kamera sezgirligi (rad / sahna px)

var main
var stage                       # MobUI.Stage
static var stick := Vector2.ZERO   # o'ng = +x, oldinga = +y (on_foot.walk o'qiydi)
static var running := false

var _stick_id := -99
var _stick_c := Vector2.ZERO    # joystik markazi (sahna koordinatasi)
var _stick_p := Vector2.ZERO
var _cam_id := -99
var _cam_last := Vector2.ZERO
var _rest := Vector2.ZERO       # barmoq yo'q paytdagi xira joystik joyi
var _pressed := {}
var _alpha := 0.0

func setup(m, st) -> void:
	main = m
	stage = st
	name = "TouchPad"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not OS.has_feature("mobile"):
		# PC sinovi: chap tugma barmoq; musht/himoya sichqoncha tugmalaridan olinadi (tugmalar bilan to'qnashmasin)
		for act in ["punch", "block"]:
			for ev in InputMap.action_get_events(act):
				if ev is InputEventMouseButton:
					InputMap.action_erase_event(act, ev)

func _blocked() -> bool:
	return main == null or not main.running or main.ui_open() or not is_visible_in_tree()

## Sahna koordinatasi (ekran px -> 1080 sahna).
func _to_stage(p: Vector2) -> Vector2:
	return (p - stage.position) / stage.scale.x

func _input(e: InputEvent) -> void:
	if _blocked():
		if _stick_id != -99 or _cam_id != -99:
			_release_all()
		return
	var idx := -99
	var pos := Vector2.ZERO
	var pressed := false
	var drag := false
	if e is InputEventScreenTouch:
		idx = (e as InputEventScreenTouch).index
		pos = (e as InputEventScreenTouch).position
		pressed = (e as InputEventScreenTouch).pressed
	elif e is InputEventScreenDrag:
		idx = (e as InputEventScreenDrag).index
		pos = (e as InputEventScreenDrag).position
		drag = true
	elif e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not OS.has_feature("mobile"):
		idx = -1
		pos = (e as InputEventMouseButton).position
		pressed = (e as InputEventMouseButton).pressed
	elif e is InputEventMouseMotion and not OS.has_feature("mobile") and (_stick_id == -1 or _cam_id == -1):
		idx = -1
		pos = (e as InputEventMouseMotion).position
		drag = true
	else:
		return
	var sp := _to_stage(pos)
	if drag:
		if idx == _stick_id:
			_stick_move(sp)
			get_viewport().set_input_as_handled()
		elif idx == _cam_id:
			var d := sp - _cam_last
			_cam_last = sp
			var iy := -1.0 if main.settings.data.get("invert_y", false) else 1.0
			var k := CAM_K * float(main.settings.data.get("mouse", 100)) * 0.01 * 1.6
			main.cam_yaw -= d.x * k
			main.cam_pitch = clampf(main.cam_pitch - d.y * k * iy, -1.2, 0.5)
			get_viewport().set_input_as_handled()
		return
	if pressed:
		if _hits_button(pos):
			return   # tugma o'zi ushlaydi
		if sp.x < stage.size.x * 0.42 and sp.y > stage.size.y * 0.28 and _stick_id == -99:
			_stick_id = idx
			_stick_c = sp
			_stick_p = sp
			_update_stick()
			get_viewport().set_input_as_handled()
		elif sp.x >= stage.size.x * 0.42 and _cam_id == -99:
			_cam_id = idx
			_cam_last = sp
			get_viewport().set_input_as_handled()
	else:
		if idx == _stick_id:
			_stick_id = -99
			_stick_p = _stick_c
			_update_stick()
		elif idx == _cam_id:
			_cam_id = -99

func _hits_button(screen_pos: Vector2) -> bool:
	for b in get_tree().get_nodes_in_group("mob_btn"):
		var c := b as Control
		if c.is_visible_in_tree() and c.get_global_rect().has_point(screen_pos):
			return true
	return false

func _stick_move(sp: Vector2) -> void:
	_stick_p = sp
	var d := _stick_p - _stick_c
	if d.length() > STICK_R * 1.6:
		# barmoq juda uzoqqa ketsa joystik orqasidan ergashadi
		_stick_c = _stick_p - d.normalized() * STICK_R * 1.6
	_update_stick()

func _update_stick() -> void:
	var d := (_stick_p - _stick_c) / STICK_R
	if d.length() > 1.0:
		d = d.normalized()
	var v := Vector2(d.x, -d.y)
	if v.length() < DEAD:
		v = Vector2.ZERO
	stick = v
	running = v.length() >= RUN_AT
	_axis("gas", maxf(0.0, v.y))
	_axis("brake", maxf(0.0, -v.y))
	_axis("right", maxf(0.0, v.x))
	_axis("left", maxf(0.0, -v.x))
	_axis("run", 1.0 if running else 0.0)
	queue_redraw()

func _axis(act: String, s: float) -> void:
	if s > 0.3:
		Input.action_press(act, s)
		_pressed[act] = true
	elif _pressed.get(act, false):
		Input.action_release(act)
		_pressed[act] = false

func _release_all() -> void:
	_stick_id = -99
	_cam_id = -99
	_stick_p = _stick_c
	_update_stick()

## Tugma: o'yinga klaviatura bosilgandek InputEventAction yuboriladi.
## Geympad tayoqchasi: doiraviy o'lik zona, keyin 0..1 ga qayta cho'ziladi (kichik surish ham silliq).
static func pad_vec(raw: Vector2, dead := 0.2) -> Vector2:
	var l := raw.length()
	if l <= dead:
		return Vector2.ZERO
	return raw / l * minf((l - dead) / (1.0 - dead), 1.0)

## Chap tayoqcha: o'ng = +x, oldinga = +y (joystik bilan bir xil).
static func pad_move(dev := 0) -> Vector2:
	var v := pad_vec(Vector2(Input.get_joy_axis(dev, JOY_AXIS_LEFT_X), Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y)))
	return Vector2(v.x, -v.y)

static func send(act: String, down: bool) -> void:
	var ev := InputEventAction.new()
	ev.action = act
	ev.pressed = down
	ev.strength = 1.0 if down else 0.0
	Input.parse_input_event(ev)

func _process(dt: float) -> void:
	var want := 0.0 if _blocked() else 1.0
	if absf(_alpha - want) > 0.01:
		_alpha = move_toward(_alpha, want, dt / MobUI.T)
		modulate.a = _alpha
		queue_redraw()
	var r := Vector2(stage.safe.position.x + 250.0, stage.size.y - 250.0)
	if r != _rest:
		_rest = r
		if _stick_id == -99:
			_stick_c = r
			_stick_p = r
		queue_redraw()

func _draw() -> void:
	# chizish sahna koordinatasida: bu tugun sahna ichida
	var active := _stick_id != -99
	var c := _stick_c
	var a := 1.0 if active else 0.55
	draw_circle(c, STICK_R + 14.0, Color(0.035, 0.05, 0.09, 0.30 * a))
	draw_arc(c, STICK_R + 14.0, 0, TAU, 72, Color(1, 1, 1, 0.22 * a), 3.0, true)
	# to'rt tomonda kichik ikat chiziqchalari
	for i in 4:
		var ang := i * PI / 2.0
		var p := c + Vector2(cos(ang), sin(ang)) * (STICK_R - 6.0)
		draw_line(p - Vector2(cos(ang), sin(ang)) * 14.0, p, Color(MobUI.GOLD, 0.5 * a), 4.0, true)
	var k := c + (_stick_p - c).limit_length(STICK_R)
	draw_circle(k + Vector2(0, 4), 52.0, Color(0, 0, 0, 0.25 * a))
	draw_circle(k, 52.0, Color(1, 1, 1, 0.20 + 0.25 * a))
	draw_arc(k, 52.0, 0, TAU, 48, Color(MobUI.GOLD, 0.9) if running else Color(1, 1, 1, 0.7 * a), 3.0, true)
	if running:
		var f := UI.body_font(800)
		var t := "YUGURISH"
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_string(f, c + Vector2(-w / 2.0, -STICK_R - 34.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, MobUI.GOLD)
