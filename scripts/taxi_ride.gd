extends Node
const SpikeLog = preload("res://scripts/spike_log.gd")
## Taksi safari (teleport emas): telefondan yoki ko'chadan chaqirilgan taksi yaqin ko'chadan haqiqiy yo'l bo'ylab
## keladi, o'yinchi yonidagi yo'l chetida to'xtaydi; o'yinchi orqa o'ng eshikka yurib o'tiradi; taksi GPS yo'li
## bo'ylab o'ng qatorda manzilga olib boradi (burilishlarda sekinlashadi), u yerda to'lov olinadi va o'yinchi
## trotuarga tushadi. E: tezlatish (safar 4x). Mashina ko'cha harakati uchun to'siq sifatida e'lon qilinadi.

const CarFactory = preload("res://scripts/car_factory.gd")
const RoadGraph = preload("res://scripts/road_graph.gd")
const Humanoid = preload("res://scripts/humanoid.gd")
const UI = preload("res://scripts/ui_kit.gd")
const Sound = preload("res://scripts/sound.gd")

const LANE := 2.6            # yo'l o'qidan o'ng qatorga
const ACC := 2.2
const DEC := 2.8
const WALK_V := 1.45

var main
var state := ""              # "" | "come" | "board" | "ride" | "drop"
var car: Node3D
var spec: Dictionary
var line := PackedVector2Array()
var cum := PackedFloat32Array()
var s := 0.0
var v := 0.0
var vmax := 12.0
var fast := false
var fare := 0
var tier := ""
var dest := Vector2.ZERO
var dest_name := ""
var actor: Node3D
var _walk: Array = []        # [[from, to, dur, anim]]
var _wt := 0.0
var _ob := {}
var _done_cb := Callable()
var _wait := 0.0             # "come": kutish vaqti (HUD uchun)

func busy() -> bool:
	return state != ""

## Kamera va o'yinchi boshqaruvi shu sahnada (kutish paytida o'yinchi erkin yuradi).
func cam_active() -> bool:
	return state in ["board", "ride", "drop"] and is_instance_valid(car)

## Taksi chaqirish. dest: manzil (o'yin koordinatasi). Muvaffaqiyatsiz bo'lsa false (yo'l topilmadi).
func call_taxi(to: Vector2, price: int, tier_name := "Ekonom", nm := "", done := Callable()) -> bool:
	if state != "" or main.city == null or main.city.get("graph") == null:
		return false
	var g = main.city.graph
	var pp: Vector3 = main.player_pos()
	var p2 := Vector2(pp.x, pp.z)
	var pick: Dictionary = g.nearest_road(p2, 120.0)
	if pick.is_empty():
		return false
	# taksi 150-280 m uzoqdagi ko'chadan chiqadi
	var src := Vector2.INF
	var bd := INF
	for e in g.edges_near(p2, 300.0):
		for nd in [g.e_a[e], g.e_b[e]]:
			var d: float = (g.node_pos[nd] as Vector2).distance_to(p2)
			var score := absf(d - 210.0) + randf() * 40.0
			if d > 150.0 and d < 290.0 and score < bd:
				bd = score
				src = g.node_pos[nd]
	if src == Vector2.INF:
		src = p2 + Vector2(180, 0)
	var path: PackedVector2Array = g.route(src, pick["point"])
	if path.size() < 2:
		return false
	_set_line(RoadGraph.offset_line(path, LANE))
	dest = to
	dest_name = nm
	fare = price
	tier = tier_name
	_done_cb = done
	vmax = {"Ekonom": 11.0, "Komfort": 12.5, "Biznes": 13.5}.get(tier_name, 11.0)
	spec = CarFactory.SPECS[0].duplicate()
	spec["col"] = Color(0.98, 0.98, 0.97) if tier_name != "Biznes" else Color(0.08, 0.08, 0.09)
	car = Node3D.new()
	car.name = "taksi"
	car.add_child(CarFactory.build(spec, tier_name != "Biznes"))
	main.add_child(car)
	# bir tomonlama ko'chalar yo'lni uzaytirsa ham taksi ~2 daqiqadan ko'p kutdirmaydi
	s = maxf(0.0, line_len() - 380.0)
	v = 6.0
	fast = false
	_place()
	car.reset_physics_interpolation()
	_ob = {"p": Vector2.ZERO, "f": Vector2.UP, "spd": 0.0}
	var bs = main.city.get("buses")
	if bs != null:
		bs.obstacles.append(_ob)
	state = "come"
	_wait = (line_len() - s) / 8.0
	Sound.ui("ui_click")
	main.hud.toast("%s taksi yo'lda · ~%d daqiqa" % [tier, maxi(1, int(_wait / 60.0 + 0.99))], UI.CYAN)
	return true

## Bekatda turgan taksiga o'tirish: mashina o'sha, haydovchi rulga o'tadi (ko'cha sahnasidan).
func ride_from(node: Node3D, car_spec: Dictionary, to: Vector2, price: int, nm := "") -> bool:
	if state != "" or not is_instance_valid(node):
		return false
	var xf := node.global_transform
	node.get_parent().remove_child(node)
	main.add_child(node)
	node.global_transform = xf
	node.position.y = 0.0
	car = node
	spec = car_spec
	dest = to
	dest_name = nm
	fare = price
	tier = "Bekat taksisi"
	vmax = 11.5
	fast = false
	_done_cb = Callable()
	_ob = {"p": Vector2(xf.origin.x, xf.origin.z), "f": Vector2.UP, "spd": 0.0}
	var bs = main.city.get("buses")
	if bs != null:
		bs.obstacles.append(_ob)
	_set_line(PackedVector2Array([Vector2(xf.origin.x, xf.origin.z), Vector2(xf.origin.x, xf.origin.z) + Vector2(xf.basis.z.x, xf.basis.z.z)]))
	_begin_board()
	return true

func line_len() -> float:
	return cum[cum.size() - 1] if cum.size() > 0 else 0.0

func _set_line(l: PackedVector2Array) -> void:
	line = l
	cum = PackedFloat32Array([0.0])
	for i in range(1, l.size()):
		cum.append(cum[i - 1] + l[i].distance_to(l[i - 1]))
	s = 0.0

func _at(d: float) -> Array:
	return RoadGraph.sample(line, clampf(d, 0.0, line_len()))

func _place() -> void:
	var sm := _at(s)
	var p: Vector2 = sm[0]
	var f: Vector2 = (sm[1] as Vector2).normalized()
	var want := atan2(f.x, f.y)
	car.position = Vector3(p.x, 0.0, p.y)
	car.rotation.y = want if state == "" else lerp_angle(car.rotation.y, want, 0.35)

## Burilish oldida sekinlashish: 14 m oldinda yo'nalish qancha o'zgaradi.
func _corner_v() -> float:
	var a: Vector2 = _at(s)[1]
	var b: Vector2 = _at(s + 14.0)[1]
	var ang := absf(a.angle_to(b))
	return lerpf(vmax, 4.0, clampf(ang / 1.1, 0.0, 1.0))

func _drive(delta: float) -> bool:
	var rem := line_len() - s
	var tv := minf(_corner_v(), sqrt(2.0 * DEC * maxf(rem - 0.5, 0.0)))
	v = move_toward(v, tv, (ACC if tv > v else DEC) * delta)
	s = minf(s + v * delta, line_len())
	_place()
	var f := Vector2(sin(car.rotation.y), cos(car.rotation.y))
	_ob["p"] = Vector2(car.position.x, car.position.z)
	_ob["f"] = f
	_ob["spd"] = v
	return rem < 0.4

## Eshik: orqa o'ng (oldi +Z, o'ng tomon -X).
func _door_world(out := 0.75) -> Vector3:
	return car.to_global(Vector3(-float(spec["W"]) / 2.0 - out, 0.0, -0.45))

func _start_walk(keys: Array) -> void:
	_walk = keys
	_wt = 0.0
	_play(String(_walk[0][3]))

func _play(a: String) -> void:
	if is_instance_valid(actor):
		Humanoid.play(actor, a if Humanoid.has_anim(actor, a) or a in ["Walk", "Idle"] else "Idle", 1.1 if a == "Walk" else 1.0)

## true: yurish tugadi.
func _walk_step(delta: float) -> bool:
	if _walk.is_empty() or not is_instance_valid(actor):
		return true
	_wt += delta
	var k: Array = _walk[0]
	var u := clampf(_wt / maxf(0.05, float(k[2])), 0.0, 1.0)
	var a: Vector3 = k[0]
	var b: Vector3 = k[1]
	actor.global_position = a.lerp(b, u)
	if a.distance_to(b) > 0.05:
		actor.rotation.y = lerp_angle(actor.rotation.y, atan2(b.x - a.x, b.z - a.z), minf(1.0, delta * 9.0))
	if u >= 1.0:
		_walk.pop_front()
		_wt = 0.0
		if _walk.is_empty():
			return true
		_play(String(_walk[0][3]))
	return false

func _make_actor(at: Vector3) -> void:
	actor = main.foot.clone_model()
	main.add_child(actor)
	actor.global_position = at
	actor.rotation.y = main.foot.facing
	main.foot.visible = false

func _begin_board() -> void:
	state = "board"
	v = 0.0
	var fp: Vector3 = main.foot.global_position
	fp.y = float(main.city.Y_WALK)
	_make_actor(fp)
	var door := _door_world()
	door.y = fp.y
	var seat := car.to_global(Vector3(-0.35, float(main.city.Y_WALK), -0.45))
	_start_walk([[fp, door, maxf(0.3, fp.distance_to(door) / WALK_V), "Walk"],
		[door, door, 0.5, "Idle"],
		[door, seat, 0.9, "M_Sit"]])

func _begin_ride() -> void:
	if is_instance_valid(actor):
		actor.queue_free()
	actor = null
	var g = main.city.graph
	var here := Vector2(car.position.x, car.position.z)
	var tgt: Dictionary = g.nearest_road(dest, 200.0)
	var path: PackedVector2Array = g.route(here, tgt["point"] if not tgt.is_empty() else dest)
	if path.size() < 2:
		path = PackedVector2Array([here, dest])
	_set_line(RoadGraph.offset_line(path, LANE))
	state = "ride"
	main.hud.toast("Haydovchi: Qani, ketdik! %s tomonga." % (dest_name if dest_name != "" else "manzil"), UI.CYAN)

func _begin_drop() -> void:
	state = "drop"
	v = 0.0
	var st = main.state
	st.add_money(-fare, "Taksi (%s)" % tier)
	st.stats["taxi_rides"] = int(st.stats.get("taxi_rides", 0)) + 1
	Sound.ui("ui_click")
	main.hud.toast("Taksi: %s so'm to'landi · chek telefonda" % UI.fmt(fare), UI.CYAN)
	var seat := car.to_global(Vector3(-0.35, float(main.city.Y_WALK), -0.45))
	_make_actor(seat)
	var door := _door_world()
	door.y = seat.y
	var kerb := car.to_global(Vector3(-float(spec["W"]) / 2.0 - 2.6, 0.0, -1.4))
	kerb.y = seat.y
	_start_walk([[seat, seat, 0.8, "M_SitToStand"], [seat, door, 0.7, "Walk"], [door, kerb, 1.3, "Walk"], [kerb, kerb, 0.3, "Idle"]])

func _end() -> void:
	if is_instance_valid(actor):
		main.foot.global_position = actor.global_position + Vector3(0, 0.15, 0)
		main.foot.facing = actor.rotation.y
		main.foot.model.rotation.y = main.foot.facing
		actor.queue_free()
	actor = null
	main.foot.visible = true
	main.foot.reset_physics_interpolation()
	main.cam_yaw = main.foot.facing
	var bs = main.city.get("buses")
	if bs != null:
		bs.obstacles.erase(_ob)
	state = "leave"
	v = 2.0
	# taksi ketadi: yo'l bo'ylab yana 120 m, keyin yo'qoladi
	var sm := _at(line_len())
	var f: Vector2 = sm[1]
	_set_line(PackedVector2Array([sm[0], (sm[0] as Vector2) + f.normalized() * 120.0]))
	if _done_cb.is_valid():
		_done_cb.call()

## E: safarni tezlatish yoki chaqiruvni bekor qilish emas (yo'l kira to'lanmaydi: haydovchi kutadi).
func skip() -> void:
	if state == "ride":
		fast = not fast
		main.hud.toast("Safar tezlashtirildi" if fast else "Oddiy tezlik", UI.CYAN)
	elif state == "come":
		s = maxf(s, line_len() - 25.0)

func prompt() -> String:
	match state:
		"come":
			return "Taksi kelmoqda (%s) · E: tezlatish" % tier
		"ride":
			return "Taksida · %s · E: %s" % [UI.fmt(fare) + " so'm", "oddiy tezlik" if fast else "tezlatish"]
	return ""

## HUD yuqori qatori: taksi holati.
func top_line() -> String:
	match state:
		"come":
			var d := Vector2(car.position.x, car.position.z).distance_to(Vector2(main.foot.position.x, main.foot.position.z))
			return "%s taksi: %d m qoldi · yo'l chetida kuting" % [tier, int(d)]
		"ride":
			return "Taksi · %s · %.1f km qoldi · %s so'm" % [dest_name if dest_name != "" else "manzil", (line_len() - s) / 1000.0, UI.fmt(fare)]
	return ""

func _process(delta: float) -> void:
	SpikeLog.begin("taxi_ride:p")
	_sl_process(delta)
	SpikeLog.end()

func _sl_process(delta: float) -> void:
	if state == "":
		return
	if not is_instance_valid(car):
		state = ""
		main.foot.visible = true
		return
	match state:
		"come":
			if _drive(delta):
				if main.snd != null:
					main.snd.at("car_horn", car.global_position, -6.0, 9.0, 160.0, 0.1)
				_begin_board()
		"board":
			if _walk_step(delta):
				_begin_ride()
		"ride":
			for i in (4 if fast else 1):
				if _drive(delta):
					_begin_drop()
					break
		"drop":
			if _walk_step(delta):
				_end()
		"leave":
			v = move_toward(v, 9.0, ACC * delta)
			s = minf(s + v * delta, line_len())
			_place()
			if s >= line_len() - 0.5:
				car.queue_free()
				car = null
				state = ""
	if state in ["board", "ride", "drop"]:
		_camera(delta)

func _physics_process(_d: float) -> void:
	if state == "ride" and is_instance_valid(car):
		main.foot.global_position = car.global_position + Vector3(0, 0.3, 0)
		if "velocity" in main.foot:
			main.foot.velocity = Vector3.ZERO

func _camera(delta: float) -> void:
	var cam: Camera3D = main.cam
	var want: Vector3
	var look: Vector3
	if state == "ride":
		# orqa o'rindiqdan emas, mashina orqasidan biroz yuqoridan (shahar ko'rinadi)
		want = car.to_global(Vector3(0.0, 3.4, -8.5))
		look = car.to_global(Vector3(0.0, 1.2, 6.0))
	else:
		want = car.to_global(Vector3(-float(spec["W"]) / 2.0 - 4.2, 1.8, 3.8))
		look = car.to_global(Vector3(-float(spec["W"]) / 2.0 - 0.4, 0.9, -0.6))
	var snap: bool = cam.global_position.distance_to(want) > 12.0
	cam.global_position = want if snap else cam.global_position.lerp(want, minf(1.0, delta * 3.5))
	cam.look_at(look, Vector3.UP)
	cam.fov = lerpf(cam.fov, 66.0, minf(1.0, delta * 3.0))
