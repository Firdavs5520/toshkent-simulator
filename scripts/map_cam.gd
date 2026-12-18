extends Node
## "Faqat xarita" rejimi kamerasi: erkin uchish (WASD, sichqoncha, Space/C yuqori-past, Shift tez,
## g'ildirak tezlik) va F bilan piyoda yurishga o'tish (oddiy piyoda boshqaruvi va kamerasi).
## main.map_only bo'lganda main.gd yaratadi; o'yin tizimlari o'chiq, faqat xarita qatlamlari ko'rinadi.

const UI = preload("res://scripts/ui_kit.gd")
const MobUI = preload("res://scripts/mob_ui.gd")
const TouchPad = preload("res://scripts/touch_pad.gd")

var main
var flying := true
var yaw := 0.0
var pitch := -0.35
var speed := 14.0
var _hint: Label

func setup(m) -> void:
	main = m
	_hint = UI.lbl("", 15, Color(1, 1, 1, 0.75))
	_hint.add_theme_font_override("font", UI.body_font(600))
	UI.anchor(_hint, 0, 1, 1, 1, 0, -44, 0, -16)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main.ui_root.add_child(_hint)
	if MobUI.touch_on():
		_touch_ui()
	_upd_hint()

## Telefon: HUD o'chiq bo'lsa ham joystik, kamera surish, uchish/yurish va pauza tugmalari.
func _touch_ui() -> void:
	var st = MobUI.Stage.new()
	st.name = "MapTouch"
	main.ui_root.add_child(st)
	var pad = TouchPad.new()
	st.add_child(pad)
	pad.setup(main, st)
	for b in [["menu", "menu", Vector2(1, 0), Vector2(-40, 40)], ["user", "enter_car", Vector2(1, 1), Vector2(-70, -260)]]:
		var rb = MobUI.RoundBtn.new(b[0], 124.0)
		rb.add_to_group("mob_btn")
		var act: String = b[1]
		rb.down.connect(func(): TouchPad.send(act, true))
		rb.up.connect(func(): TouchPad.send(act, false))
		st.pin(rb, b[2].x, b[2].y, b[3], Vector2(124, 124))

## Rejimni boshlaydi: kamera o'yinchi turgan joy ustida, uchish holatida.
func begin(at: Vector3) -> void:
	flying = true
	main.free_cam = true
	main.foot.visible = false
	main.foot.process_mode = Node.PROCESS_MODE_DISABLED
	at.y += Terrain.h(at.x, at.z)  # relyef: yer balandligi ustida
	main.foot.position = at
	main.cam.global_position = at + Vector3(0, 18.0, 22.0)
	yaw = 0.0
	pitch = -0.45
	main.cam.fov = float(main.settings.data.get("fov", 60.0))
	_hint.visible = true
	_upd_hint()

## F: uchish <-> piyoda yurish.
func toggle() -> void:
	flying = not flying
	var c: Vector3 = main.cam.global_position
	if flying:
		main.free_cam = true
		main.foot.visible = false
		main.foot.process_mode = Node.PROCESS_MODE_DISABLED
		var f: Vector3 = main.foot.global_position
		main.cam.global_position = f + Vector3(0, 6.0, 0) - Vector3(sin(yaw), 0, cos(yaw)) * -6.0
	else:
		var p := Vector3(c.x, 0.3, c.z)
		if main.safety != null and main.safety.has_method("free_point"):
			var q: Vector2 = main.safety.free_point(Vector2(c.x, c.z))
			p = Vector3(q.x, 0.3, q.y)
		p.y += Terrain.h(p.x, p.z)
		main._place_on_foot(p)
		main.free_cam = false
		main._snap_camera()
	_upd_hint()

func _upd_hint() -> void:
	if _hint == null:
		return
	if MobUI.touch_on():
		_hint.text = ("Chap barmoq: uchish (qarab turgan tomonga), o'ng barmoq: qarash, pastki tugma: yurish" if flying
			else "Chap barmoq: yurish, o'ng barmoq: qarash, pastki tugma: uchish")
		return
	_hint.text = ("Faqat xarita · qatlam 1-%d   ·   WASD uchish, Space/C yuqori-past, Shift tez, F yurish" if flying
		else "Faqat xarita · qatlam 1-%d   ·   piyoda, F uchish") % int(main.MAP_LAYERS)

func _unhandled_input(e: InputEvent) -> void:
	if not flying or not main.running:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := e as InputEventMouseMotion
		yaw -= mm.relative.x * 0.0028
		pitch = clampf(pitch - mm.relative.y * 0.0028, -1.5, 1.4)
	elif e is InputEventMouseButton and e.pressed:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			speed = minf(speed * 1.25, 160.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			speed = maxf(speed / 1.25, 2.0)

func _process(delta: float) -> void:
	if not flying or not main.running or main.cam == null:
		return
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var v := Vector3.ZERO
	if Input.is_physical_key_pressed(KEY_W): v += fwd
	if Input.is_physical_key_pressed(KEY_S): v -= fwd
	if Input.is_physical_key_pressed(KEY_D): v += right
	if Input.is_physical_key_pressed(KEY_A): v -= right
	if Input.is_physical_key_pressed(KEY_SPACE): v.y += 1.0
	if Input.is_physical_key_pressed(KEY_C): v.y -= 1.0
	var stk: Vector2 = TouchPad.stick if TouchPad.stick != Vector2.ZERO else TouchPad.pad_move()
	if stk != Vector2.ZERO:
		# sensor/geympad: qarab turgan tomonga uchadi (pastga qarasa pasayadi), kuch = tezlik
		var look: Vector3 = -main.cam.global_transform.basis.z
		v += look * stk.y + right * stk.x
	var fast := Input.is_physical_key_pressed(KEY_SHIFT) or TouchPad.running or Input.is_action_pressed("run")
	var sp := speed * (4.0 if fast else 1.0)
	var cur: Vector3 = main.cam.global_position
	var mv: Vector3 = v.limit_length(1.0) * sp * delta if stk != Vector2.ZERO else v.normalized() * sp * delta
	var p: Vector3 = cur + mv
	# devor va tomlardan o'tib ketmaslik (vauv 12): urilsa devor bo'ylab sirpanadi. Orqa yuza urilmaydi: ichkarida qolgan kamera chiqa oladi
	if mv.length_squared() > 1e-8:
		var q := PhysicsRayQueryParameters3D.create(cur, p + mv.normalized() * 0.6)
		q.hit_back_faces = false
		q.exclude = [main.foot.get_rid()]
		var hit: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			var n: Vector3 = hit["normal"]
			p = cur + (mv - n * mv.dot(n))
	p.y = clampf(p.y, Terrain.h(p.x, p.z) + 1.2, 600.0)
	# tumandan chiqib ketmaslik: o'yin maydoni (Shayxontohur) chegarasi
	var r = main.city.get("play_rect")
	if r is Rect2:
		var rr: Rect2 = (r as Rect2).grow(60.0)
		p.x = clampf(p.x, rr.position.x, rr.end.x)
		p.z = clampf(p.z, rr.position.y, rr.end.y)
	main.cam.global_position = p
	main.cam.rotation = Vector3(pitch, yaw, 0)
	# plitkalar va LOD kamera atrofida yuklanadi (o'yinchi o'rni ham kamera ostida)
	main.foot.position = Vector3(p.x, 0.3 + Terrain.h(p.x, p.z), p.z)
	main.foot.visible = false   # boshqa tizim yoqib qo'ysa ham qahramon kamera ostida ko'rinmasin (defekt ovchisi 12-18)
	if main.city.has_method("set_focus"):
		main.city.set_focus(Vector3(p.x, 0, p.z))
