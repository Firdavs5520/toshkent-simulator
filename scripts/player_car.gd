extends CharacterBody3D
## O'yinchi mashinasi: arkada fizikasi, yoqilg'i, shikastlanish, salon.

const CarFactory = preload("res://scripts/car_factory.gd")
const Humanoid = preload("res://scripts/humanoid.gd")

var spec: Dictionary
var idx := 0
var model: Node3D
var interior: Node3D
var v := 0.0
var steer := 0.0
var heading := 0.0
var bump := 0.0
var last_impact := 0.0     # oxirgi zarba kuchi (m/s)
var shape: CollisionShape3D
var head_light: SpotLight3D
var smoke: GPUParticles3D
var power := 1.0
var flat := false        # shina yorilgan (342)
var grip := 1.0          # yo'l ilashuvi: 1 quruq, 0.5 muz (53, 99)
var nitro_have := false  # tuningda nitro (79)
var nitro := 1.0         # 0..1 zaxira
var nitro_on := false
var driving := false

func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	shape = CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	add_child(shape)
	head_light = SpotLight3D.new()
	head_light.spot_range = 70.0
	head_light.spot_angle = 32.0
	head_light.light_energy = 0.0
	head_light.position = Vector3(0, 1.0, 2.0)
	head_light.rotation.y = PI
	head_light.rotation.x = -0.12
	add_child(head_light)
	smoke = GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 2.0
	pm.gravity = Vector3(0, 0.5, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	smoke.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.8, 0.8)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.25, 0.25, 0.25, 0.5)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = sm
	smoke.draw_pass_1 = q
	smoke.amount = 24
	smoke.lifetime = 2.0
	smoke.emitting = false
	smoke.position = Vector3(0, 1.0, 1.6)
	add_child(smoke)

func set_spec(i: int, tuning: Dictionary, extra := "") -> void:
	idx = i
	spec = CarFactory.SPECS[i]
	if model:
		model.queue_free()
	if interior:
		interior.queue_free()
	model = CarFactory.build(spec, false, extra, tuning)
	add_child(model)
	var body0: Node = model.get_node("Body").get_child(0) if model.get_node("Body").get_child_count() > 0 else null
	cabin = body0.get_meta("cabin", {}) if body0 else {}
	if spec.get("two", false):
		_add_rider()
	elif not cabin.is_empty():
		_add_driver()
	interior = CarFactory.build_real_interior(cabin) if not cabin.is_empty() else CarFactory.build_interior(spec)
	if not cabin.is_empty():
		# salon ichi qorong'i bo'lmasin: yumshoq to'ldiruvchi yorug'lik (faqat salon kamerasida)
		var fill := OmniLight3D.new()
		fill.position = Vector3(0, float(Vector3(cabin["eye"]).y) + 0.1, float(Vector3(cabin["eye"]).z) + 0.2)
		fill.omni_range = 1.9
		fill.light_energy = 0.55
		fill.light_color = Color(1.0, 0.96, 0.9)
		fill.shadow_enabled = false
		interior.add_child(fill)
	interior.visible = false
	add_child(interior)
	power = 1.0 + 0.08 * float(tuning.get("engine", 0))
	head_light.light_color = tuning.get("lamp", Color(1.0, 0.97, 0.9))
	(shape.shape as BoxShape3D).size = Vector3(spec["W"], 1.2, spec["L"])
	shape.position = Vector3(0, 0.9, 0)

func forward() -> Vector3:
	return Vector3(sin(heading), 0, cos(heading))

## Ikki g'ildirakli transportda haydovchi ko'rinadi (o'yinchi kiyimida).
var rider_shirt := Color(0.1, 0.12, 0.14)
var rider_pants := Color(0.18, 0.22, 0.35)
func _add_rider() -> void:
	var h := Humanoid.build(rider_shirt, rider_pants)
	var kind: String = spec["shape"]
	var sit := kind in ["moto", "scooter", "bike"]
	h.position = Vector3(0, 0.0 if not sit else -0.42, -0.25 if sit else -0.05)
	Humanoid.play(h, "Driving" if sit else "Idle")
	if kind in ["moto", "scooter"]:
		var hm := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.3
		hm.mesh = sm
		hm.material_override = CarFactory.paint(Color(0.1, 0.1, 0.12) if kind == "moto" else Color(0.95, 0.95, 0.95))
		hm.position = Vector3(0, 0.1, 0)
		(h.get_meta("head") as Node3D).add_child(hm)
	h.name = "Rider"
	model.get_node("Body").add_child(h)

## Haydovchi (o'yinchi) mashina ichida o'tiradi: oynadan ko'rinadi, qo'llar rulda.
var cabin := {}
var driver: Node3D
func _add_driver() -> void:
	driver = Humanoid.build(rider_shirt, rider_pants, Color(0.8, 0.6, 0.46), Color(0.06, 0.045, 0.04), {"hair_len": 0.5, "beard": 0.2, "long_sleeve": true})
	driver.name = "Driver"
	driver.position = Vector3(cabin["hip"]) - Vector3(0, 0.58, -0.04)
	Humanoid.play(driver, "M_Driving")
	var bm: ShaderMaterial = (driver.get_meta("body_mat") if driver.has_meta("body_mat") else null)
	if bm:
		bm.set_shader_parameter("cut_y", float(Vector3(cabin["hip"]).y) - 0.3)
	driver.visible = false
	model.get_node("Body").add_child(driver)

## Haydovchini o'yinchining joriy kiyimidagi nusxa bilan almashtiradi.
func set_driver_model(m: Node3D) -> void:
	if cabin.is_empty() or is_two():
		m.free()
		return
	if driver:
		driver.queue_free()
	driver = m
	driver.name = "Driver"
	driver.position = Vector3(cabin["hip"]) - Vector3(0, 0.58, -0.04)
	Humanoid.play(driver, "M_Driving")
	var bm: ShaderMaterial = (driver.get_meta("body_mat") if driver.has_meta("body_mat") else null)
	if bm:
		bm.set_shader_parameter("cut_y", float(Vector3(cabin["hip"]).y) - 0.3)
	model.get_node("Body").add_child(driver)
	driver.visible = driving and not interior.visible

func show_driver(on: bool) -> void:
	if driver:
		driver.visible = on

func set_rider(shirt: Color, pants: Color) -> void:
	rider_shirt = shirt
	rider_pants = pants

func is_two() -> bool:
	return bool(spec.get("two", false))

func set_interior(on: bool) -> void:
	if is_two():
		on = false
	interior.visible = on
	if driver:
		driver.visible = driving and not on
	# kuzov ko'rinib turadi: ichkaridan kapot va oynalar ko'rinadi

## Qaytaradi: sarflangan yoqilg'i (litr)
func drive(delta: float, inp: Dictionary, fuel: float, health: float) -> float:
	var mx: float = float(spec["max"]) * power
	var acc: float = float(spec["acc"]) * power
	if health <= 0.0:
		mx = 3.0
	elif health < 30.0:
		mx *= 0.7
	if flat:
		mx *= 0.5
	# nitro: Shift bosilganda 4 soniyagacha
	nitro_on = nitro_have and inp.get("run", false) and inp["up"] and nitro > 0.0 and v > 3.0
	if nitro_on:
		nitro = maxf(0.0, nitro - delta / 4.0)
		mx *= 1.3
		acc *= 1.8
	else:
		nitro = minf(1.0, nitro + delta / 20.0)
	var can_go := fuel > 0.0
	var used := 0.0
	if inp["up"] and can_go:
		v += (acc * 2.2 if v < 0.0 else acc * (1.0 - 0.6 * v / mx)) * delta
		used = delta * 0.012 * (1.0 + absf(v) / 15.0)
	elif inp["down"]:
		if v > 0.0:
			v -= 16.0 * grip * delta
		elif can_go:
			v -= 5.0 * delta
			used = delta * 0.006
	else:
		v -= v * 0.6 * delta
		if absf(v) < 0.2:
			v = 0.0
	if inp["hb"]:
		v -= v * 2.5 * delta
	v = clampf(v, -9.0, mx)
	used += delta * 0.0008  # salt ishlashi
	if spec.get("rent", false):
		used = 0.0
	elif is_two():
		used *= 0.35
	var st := (1.0 if inp["left"] else 0.0) - (1.0 if inp["right"] else 0.0)
	if flat:
		st += 0.18 * minf(1.0, absf(v) / 8.0)   # yorilgan shina tortadi
	steer = lerpf(steer, st, minf(1.0, delta * 8.0 * lerpf(0.45, 1.0, grip)))
	var sp := absf(v)
	var turn := steer * 1.9 * minf(1.0, sp / 6.0) * (1.0 - 0.45 * minf(1.0, sp / mx)) * (1.5 if inp["hb"] else 1.0)
	heading += turn * delta * signf(v)
	rotation.y = heading
	var fwd := forward()
	var pre := v
	velocity = fwd * v
	move_and_slide()
	last_impact = 0.0
	if get_slide_collision_count() > 0:
		var n := get_slide_collision(0).get_normal()
		var head_on := -fwd.dot(n) * signf(pre)
		if head_on > 0.55 and absf(pre) > 4.0:
			v = -pre * 0.25
			bump = 0.5
			last_impact = absf(pre) * head_on
		else:
			v = get_real_velocity().dot(fwd)
	position.y = 0.0
	position.x = clampf(position.x, -bound, bound)
	position.z = clampf(position.z, -bound, bound)
	var lean := 0.42 if is_two() else 0.06
	model.rotation.z = lerpf(model.rotation.z, -steer * minf(1.0, sp / mx) * lean, minf(1.0, delta * 6.0))
	var pitch := 0.03 if inp["down"] and v > 1.0 else (-0.02 if inp["up"] else 0.0)
	model.rotation.x = lerpf(model.rotation.x, pitch, minf(1.0, delta * 5.0))
	for w in model.get_meta("wheels"):
		(w[1] as Node3D).rotation.x += v * delta / 0.34
		if w[2]:
			(w[0] as Node3D).rotation.y = steer * 0.5
	if model.has_meta("steer_node"):
		(model.get_meta("steer_node") as Node3D).rotation.z = -steer * 1.4
	if interior.visible:
		var sw := interior.get_node("Steer") as Node3D
		sw.rotation.z = -steer * 1.4
		(interior.get_node("Speedo") as Label3D).text = "%d km/soat\n%.0f L" % [int(sp * 3.6), fuel]
	smoke.emitting = health < 30.0
	return used

func idle(delta: float) -> void:
	v = move_toward(v, 0.0, 10.0 * delta)
	smoke.emitting = false

## Xarita chegarasi (eski shahar 492 m; haqiqiy xaritada main.gd kattalashtiradi).
var bound := 492.0

func reset_to(p: Vector3, h: float) -> void:
	position = p
	heading = h
	rotation.y = h
	v = 0.0
