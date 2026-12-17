extends Node
const SpikeLog = preload("res://scripts/spike_log.gd")
## Avtobusga chiqish va tushish sahnasi (circle+E emas, real hayotdagidek): o'yinchi o'rta eshikka yuradi,
## zinadan ko'tariladi, validatorga kartani tekkizadi, bo'sh o'rindiqqa o'tib o'tiradi; tushishda turadi,
## eshikka boradi, trotuarga tushadi. Kamera avval tashqaridan, keyin ichkaridan ko'rsatadi.
## Sahna davomida avtobus eshigi ochiq turadi (osm_buses dwell vaqti uzaytiriladi). E: tezlatib o'tkazish.
## Avtobus o'lchamlari tools/busmodel/build.py bilan bir xil (eshiklar -X tomonda, oldi +Z).

const Humanoid = preload("res://scripts/humanoid.gd")

const W := 2.55
const FLOOR := 0.36
const DOOR_Z := 0.55          # o'rta eshik (door2)
const VALID_Z := 1.225        # validator_1 (o'rta eshik oldidagi ustun)
const WALK_V := 1.5
const SIT_OFF := Vector3(0, -0.455, -0.05)   # M_Sit: o'rindiq tuguni -> model ildizi (transport._bus_passengers)

var main
var bus: Node3D
var actor: Node3D
var kind := ""                # "board" | "alight" | ""
var keys: Array = []          # [{p, yaw, anim, dur, cam, cb}]
var ki := 0
var kt := 0.0
var from_p := Vector3.ZERO
var from_yaw := 0.0
var seat: Node3D              # o'yinchi o'tirgan o'rindiq tuguni
var done_cb: Callable

func busy() -> bool:
	return kind != ""

## Kamera shu sahnada boshqariladimi (main._camera uchun).
func cam_active() -> bool:
	return kind != "" and is_instance_valid(bus)

## Bo'sh o'rindiq: avtobus o'rtasida, chap (+X) ikki kishilik qatorda, oldinroqdagisi.
static func free_seat(b: Node3D) -> Node3D:
	var best: Node3D = null
	var bz := INF
	for n in b.find_children("seat_*", "Node3D", true, false):
		if not RegEx.create_from_string("^seat_\\d+$").search(n.name):
			continue
		var p: Vector3 = b.to_local((n as Node3D).global_position)
		if n.get_child_count() > 0 or p.x < 0.2 or p.y > FLOOR + 0.6 or p.z > 2.2 or p.z < -1.4:
			continue
		var score := absf(p.z - 0.3) + (0.0 if p.x < 0.7 else 0.25)   # o'tish joyi yonidagi o'rindiq qulay
		if score < bz:
			bz = score
			best = n
	return best

## O'rindiq tuguni avtobus fazosida (glb ichida oraliq tugunlar bo'lishi mumkin).
func _sl(n: Node3D) -> Vector3:
	return bus.to_local(n.global_position)

func _yaw(a: Vector3, b: Vector3) -> float:
	return atan2(b.x - a.x, b.z - a.z)

func _k(p: Vector3, anim: String, dur := -1.0, cam := "in", yaw = null, cb := Callable()) -> void:
	var prev: Vector3 = keys[keys.size() - 1]["p"] if not keys.is_empty() else from_p
	if dur < 0.0:
		dur = maxf(0.25, prev.distance_to(p) / WALK_V)
	keys.append({"p": p, "yaw": float(yaw) if yaw != null else (_yaw(prev, p) if prev.distance_to(p) > 0.05 else NAN),
		"anim": anim, "dur": dur, "cam": cam, "cb": cb})

func _actor_at(p: Vector3, yaw: float) -> void:
	actor = main.foot.clone_model()
	bus.add_child(actor)
	actor.position = p
	actor.rotation.y = yaw
	from_p = p
	from_yaw = yaw

func _ground_y() -> float:
	return float(main.city.Y_WALK) - float(main.city.Y_ROAD)

## Chiqish: o'yinchi eshik oldida (tashqarida). pay: validatorda chaqiriladi.
func board(b: Node3D, pay: Callable, done: Callable) -> float:
	bus = b
	seat = free_seat(b)
	kind = "board"
	done_cb = done
	keys.clear()
	var lp := b.to_local(main.foot.global_position)
	lp.y = _ground_y()
	_actor_at(lp, _yaw(lp, Vector3(-W / 2.0, lp.y, DOOR_Z)))
	main.foot.visible = false
	var gy := _ground_y()
	_k(Vector3(-W / 2.0 - 0.45, gy, DOOR_Z), "Walk", -1.0, "out")
	_k(Vector3(-W / 2.0 + 0.4, FLOOR, DOOR_Z), "Walk", 0.6, "out")
	_k(Vector3(-0.32, FLOOR, VALID_Z - 0.2), "Walk", -1.0, "in")
	_k(Vector3(-0.32, FLOOR, VALID_Z - 0.2), "M_Button", 1.3, "in", _yaw(Vector3(-0.32, 0, VALID_Z - 0.2), Vector3(-0.7, 0, VALID_Z - 0.06)), pay)
	if seat != null:
		var sp: Vector3 = _sl(seat)
		_k(Vector3(0.0, FLOOR, VALID_Z - 0.4), "Walk", -1.0, "in")
		_k(Vector3(0.0, FLOOR, sp.z + 0.25), "Walk", -1.0, "in")
		_k(Vector3(sp.x - 0.05, FLOOR, sp.z + 0.3), "Walk", 0.5, "in")
		_k(sp + SIT_OFF, "M_Sit", 0.9, "in", 0.0)
	else:
		# joy yo'q: o'tish joyida tutqichni ushlab turadi
		_k(Vector3(0.05, FLOOR, -0.2), "Walk", -1.0, "in")
		_k(Vector3(0.05, FLOOR, -0.2), "O_Tutqich" if Humanoid.has_anim(actor, "O_Tutqich") else "Idle", 0.6, "in", PI / 2.0)
	return _start()

## Tushish: o'yinchi o'rindiqda (yoki tik turgan), oxiri trotuardagi end (global).
func alight(b: Node3D, end: Vector3, done: Callable) -> float:
	bus = b
	kind = "alight"
	done_cb = done
	keys.clear()
	var sat := is_instance_valid(seat) and b.is_ancestor_of(seat)
	var sp: Vector3 = _sl(seat) + SIT_OFF if sat else Vector3(0.05, FLOOR, -0.2)
	_actor_at(sp, 0.0 if sat else PI / 2.0)
	main.foot.visible = false
	var gy := _ground_y()
	var le := b.to_local(end)
	le.y = gy
	if sat:
		_k(sp, "M_SitToStand" if Humanoid.has_anim(actor, "M_SitToStand") else "Idle", _alen("M_SitToStand", 1.0), "in", 0.0)
		_k(Vector3(0.0, FLOOR, _sl(seat).z + 0.3), "Walk", 0.6, "in")
	_k(Vector3(-0.25, FLOOR, DOOR_Z + 0.15), "Walk", -1.0, "in")
	_k(Vector3(-W / 2.0 + 0.35, FLOOR, DOOR_Z), "Walk", -1.0, "in")
	_k(Vector3(-W / 2.0 - 0.5, gy, DOOR_Z), "Walk", 0.6, "out")
	_k(le, "Walk", -1.0, "out")
	_k(le, "Idle", 0.35, "out")
	seat = null
	return _start()

## Animatsiya to'liq tugashi uchun uzunligi (yarmida kesilsa odam egilib qoladi).
func _alen(anim: String, fallback: float) -> float:
	var ap: AnimationPlayer = actor.get_meta("ap", null) if is_instance_valid(actor) else null
	if ap == null or not ap.has_animation(anim):
		return fallback
	return clampf(ap.get_animation(anim).length * 0.95, 0.6, 2.4)

func _start() -> float:
	ki = 0
	kt = 0.0
	var total := 0.0
	for k in keys:
		total += float(k["dur"])
	_apply_anim()
	return total

func _apply_anim() -> void:
	if ki < keys.size() and is_instance_valid(actor):
		var a := String(keys[ki]["anim"])
		Humanoid.play(actor, a if Humanoid.has_anim(actor, a) or a in ["Walk", "Idle"] else "Idle", 1.1 if a == "Walk" else 1.0)

func skip() -> void:
	while kind != "" and ki < keys.size():
		_step_done()

func _step_done() -> void:
	var k: Dictionary = keys[ki]
	from_p = k["p"]
	if not is_nan(float(k["yaw"])):
		from_yaw = float(k["yaw"])
	if is_instance_valid(actor):
		actor.position = from_p
		actor.rotation.y = from_yaw
	var cb: Callable = k["cb"]
	if cb.is_valid():
		cb.call()
	ki += 1
	kt = 0.0
	if ki >= keys.size():
		_finish()
	else:
		_apply_anim()

func _finish() -> void:
	var k := kind
	kind = ""
	if is_instance_valid(actor):
		if k == "board":
			actor.visible = false     # birinchi shaxs: o'rindiqdagi ko'z kamerasi (o'z tanasi ko'rinmaydi)
			if is_instance_valid(seat):
				var eye := Node3D.new()
				eye.name = "cam_seat"
				bus.add_child(eye)
				eye.position = _sl(seat) + Vector3(0, 0.8, 0.0)
				eye.rotation.y = PI       # cam_inside kabi orqaga qaragan (main._camera PI ga buradi)
		actor.queue_free()
	actor = null
	if k == "alight":
		main.foot.visible = true
		var ce := bus.find_child("cam_seat", false, false) if is_instance_valid(bus) else null
		if ce:
			ce.queue_free()
	if done_cb.is_valid():
		done_cb.call()

func _process(delta: float) -> void:
	SpikeLog.begin("bus_seq:p")
	_sl_process(delta)
	SpikeLog.end()

func _sl_process(delta: float) -> void:
	if kind == "":
		return
	if not is_instance_valid(bus) or not is_instance_valid(actor):
		kind = ""
		main.foot.visible = true
		return
	var k: Dictionary = keys[ki]
	kt += delta
	var u := clampf(kt / maxf(0.01, float(k["dur"])), 0.0, 1.0)
	actor.position = from_p.lerp(k["p"], u)
	if not is_nan(float(k["yaw"])):
		actor.rotation.y = lerp_angle(actor.rotation.y, float(k["yaw"]), minf(1.0, delta * 9.0))
	_camera(String(k["cam"]), delta)
	if u >= 1.0:
		_step_done()

func _camera(mode: String, delta: float) -> void:
	var cam: Camera3D = main.cam
	var want: Vector3
	var look: Vector3
	var ap: Vector3 = actor.position
	if mode == "out":
		# trotuardan, eshik oldidan biroz orqada va chetda
		want = bus.to_global(Vector3(-W / 2.0 - 3.6, 1.75, DOOR_Z + 3.8))
		look = bus.to_global(Vector3(ap.x * 0.5 - W / 4.0, 1.1, DOOR_Z))
	else:
		# ichkaridan: old qismdan orqaga, yo'lak bo'ylab
		want = bus.to_global(Vector3(0.55, 2.2, 3.6))
		look = bus.to_global(Vector3(ap.x * 0.5, 1.05, ap.z))
	var snap: bool = cam.global_position.distance_to(want) > 6.0
	cam.global_position = want if snap else cam.global_position.lerp(want, minf(1.0, delta * 4.0))
	cam.look_at(look, Vector3.UP)
	cam.fov = lerpf(cam.fov, 62.0, minf(1.0, delta * 3.0))
