extends Node
const SpikeLog = preload("res://scripts/spike_log.gd")
## Mashinaga o'tirish va tushish sahnasi (Mixamo "Entering/Exiting Car" animatsiyalari o'yin skeletida).
## O'yinchi eshik oldiga yuradi, eshikni ochadi, egilib o'rindiqqa o'tiradi; tushishda teskarisi.
## Kamera eshik yonidan ko'rsatadi. F yoki E bilan tezlatib o'tkazib yuborish mumkin.

const Humanoid = preload("res://scripts/humanoid.gd")

## Animatsiya ichidagi tos nuqtalari (bake_mixamo natijasi, nishon skeletida, metr)
const ENTER_END := Vector3(-0.15, 0.79, 1.69)   # o'tirib bo'lgandagi tos (anim fazosi)
const EXIT_START := Vector3(0.0, 0.79, -0.06)
const EXIT_END := Vector3(1.76, 0.94, 0.15)
const SPEED := 1.55            # animatsiya tezligi (5.5 s -> 3.5 s)

var main
var actor: Node3D
var kind := ""                 # "enter" | "exit" | ""
var t := 0.0
var walk_t := 0.0
var walk_from := Vector3.ZERO
var start_local := Vector3.ZERO
var dy := 0.0
var done_cb: Callable
var _door_played := false

func busy() -> bool:
	return kind != ""

func _make_actor() -> Node3D:
	var a: Node3D = main.foot.clone_model()
	main.car.add_child(a)
	var bm: ShaderMaterial = (a.get_meta("body_mat") if a.has_meta("body_mat") else null)
	if bm:
		bm.set_shader_parameter("cut_y", float(Vector3(main.car.cabin["hip"]).y) - 0.3)
	return a

## O'tirish: foot holatidan boshlanadi.
func enter(done: Callable) -> void:
	var cab: Dictionary = main.car.cabin
	if cab.is_empty():
		done.call()
		return
	kind = "enter"
	done_cb = done
	t = 0.0
	_door_played = false
	actor = _make_actor()
	var hip: Vector3 = cab["hip"]
	# anim fazosi -> mashina fazosi: -90 daraja (yuzi mashina tomon, tugaganda oldinga qaraydi)
	var end_c := ENTER_END.rotated(Vector3.UP, -PI / 2.0)
	start_local = Vector3(hip.x - end_c.x, 0, hip.z - end_c.z)
	dy = hip.y + 0.0 - ENTER_END.y
	# avval eshik oldiga yurib boradi
	walk_from = main.car.to_local(main.foot.global_position)
	walk_from.y = 0.0
	walk_t = clampf(walk_from.distance_to(start_local) / 1.6, 0.0, 2.2)
	actor.position = walk_from
	main.foot.visible = false
	Humanoid.play(actor, "Walk", 1.2)


## Tushish: mashina to'xtagan, haydovchi o'rindiqda.
func exit(done: Callable) -> void:
	var cab: Dictionary = main.car.cabin
	if cab.is_empty():
		done.call()
		return
	kind = "exit"
	done_cb = done
	t = 0.0
	walk_t = 0.0
	_door_played = false
	actor = _make_actor()
	var hip: Vector3 = cab["hip"]
	start_local = Vector3(hip.x - EXIT_START.x, 0, hip.z - EXIT_START.z)
	dy = hip.y - EXIT_START.y
	actor.position = start_local + Vector3(0, dy, 0)
	actor.rotation.y = 0.0
	main.car.show_driver(false)
	main.car.set_interior(false)
	Humanoid.play(actor, "M_ExitCar", SPEED)
	if main.radio.has_method("play_sfx"):
		main.radio.play_sfx("door_open")

func skip() -> void:
	if kind != "":
		_finish()

## Haydovchi eshigi: 0 yopiq, 1 to'liq ochiq (~60 daraja, ilgak oldinda).
func _door(open: float) -> void:
	var dd: Dictionary = main.car.model.get_meta("doors", {})
	if dd.has("door_fl"):
		(dd["door_fl"] as Node3D).rotation.y = -1.05 * open

func _finish() -> void:
	_door(0.0)
	var k := kind
	kind = ""
	var end_world := Vector3.ZERO
	if is_instance_valid(actor):
		if k == "exit":
			var e := start_local + EXIT_END
			end_world = main.car.to_global(Vector3(e.x, 0, e.z))
		actor.queue_free()
	actor = null
	if main.radio.has_method("play_sfx"):
		main.radio.play_sfx("door_close")
	if done_cb.is_valid():
		done_cb.call(end_world)

func _process(delta: float) -> void:
	SpikeLog.begin("car_seq:p")
	_sl_process(delta)
	SpikeLog.end()

func _sl_process(delta: float) -> void:
	if kind == "" or not is_instance_valid(actor):
		return
	if kind == "enter" and walk_t > 0.0:
		# eshik oldiga yurish
		var to := start_local - actor.position
		to.y = 0.0
		var step := 1.6 * delta
		if to.length() <= step or t > walk_t:
			actor.position = start_local
			walk_t = 0.0
			t = 0.0
			actor.rotation.y = -PI / 2.0
			Humanoid.play(actor, "M_EnterCar", SPEED)
			var ap: AnimationPlayer = actor.get_meta("ap")
			ap.seek(0.0, true)
		else:
			actor.position += to.normalized() * step
			actor.rotation.y = lerp_angle(actor.rotation.y, atan2(to.x, to.z), minf(1.0, delta * 10.0))
			t += delta
		_camera(delta)
		return
	t += delta * SPEED
	var ap2: AnimationPlayer = actor.get_meta("ap")
	var L: float = ap2.current_animation_length if ap2.current_animation != "" else 5.5
	# haydovchi eshigi ochilib-yopiladi (eshigi alohida bo'lgan modellarda)
	if kind == "enter":
		_door(smoothstep(0.8, 1.5, t) * (1.0 - smoothstep(L - 1.4, L - 0.5, t)))
	else:
		_door(smoothstep(0.1, 0.7, t) * (1.0 - smoothstep(L - 1.2, L - 0.3, t)))
	if kind == "enter":
		# o'tirish qismida (2.6..4.2 s) tos o'rindiq balandligiga tushadi
		var k := smoothstep(2.6, 4.2, t)
		actor.position = start_local + Vector3(0, dy * k, 0)
		if t > 1.3 and not _door_played:
			_door_played = true
			main.radio.play_sfx("door_open")
		if t >= L - 0.15:
			_finish()
			return
	else:
		var k2 := 1.0 - smoothstep(0.6, 2.9, t)
		actor.position = start_local + Vector3(0, dy * k2, 0)
		if t >= L - 0.1:
			_finish()
			return
	_camera(delta)

## Eshik yonidan, biroz oldinda turgan kamera.
func _camera(delta: float) -> void:
	var cam: Camera3D = main.cam
	var car: Node3D = main.car
	var hip: Vector3 = main.car.cabin["hip"]
	var want: Vector3 = car.to_global(Vector3(hip.x + 3.4, 1.65, hip.z + 2.6))
	var look: Vector3 = car.to_global(Vector3(hip.x + 0.6, 1.0, hip.z - 0.1))
	cam.global_position = cam.global_position.lerp(want, minf(1.0, delta * 3.0))
	cam.look_at(look, Vector3.UP)
	cam.fov = lerpf(cam.fov, 55.0, minf(1.0, delta * 3.0))
