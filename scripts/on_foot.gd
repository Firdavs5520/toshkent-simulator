extends CharacterBody3D
## Piyoda o'yinchi: yurish, yugurish, sakrash.

const Humanoid = preload("res://scripts/humanoid.gd")
const CarFactory = preload("res://scripts/car_factory.gd")

var model: Node3D
var phase := 0.0
var facing := 0.0
var speed := 0.0
var run_mult := 1.0
const WALK := 2.2
const RUN := 6.5
const JUMP := 4.6
const GRAV := 14.0

func _ready() -> void:
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.88
	add_child(cs)
	model = Humanoid.build(Color(0.1, 0.12, 0.14), Color(0.18, 0.22, 0.35))
	add_child(model)

## Tashqi ko'rinish: kiyim ranglari, bosh kiyim ("doppi", "kepka" yoki ""), soch uzunligi 0..1, soqol.
func set_look(shirt: Color, pants: Color, hat: String, hair: float, beard: bool) -> void:
	var sc := model.scale if model else Vector3.ONE
	var rot := model.rotation.y if model else 0.0
	if model:
		model.queue_free()
	model = Humanoid.build(shirt, pants)
	model.scale = sc
	model.rotation.y = rot
	add_child(model)
	if hair > 0.05:
		var hm := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.12 + hair * 0.02
		cm.height = 0.2 + hair * 0.12
		hm.mesh = cm
		hm.material_override = CarFactory.mat(Color(0.08, 0.06, 0.05), 0.9)
		hm.position = Vector3(0, 1.72 - hair * 0.05, -0.03 - hair * 0.02)
		model.add_child(hm)
	if beard:
		var bm := MeshInstance3D.new()
		var bc := CapsuleMesh.new()
		bc.radius = 0.09
		bc.height = 0.18
		bm.mesh = bc
		bm.material_override = CarFactory.mat(Color(0.1, 0.07, 0.05), 0.95)
		bm.position = Vector3(0, 1.58, 0.05)
		model.add_child(bm)
	if hat == "doppi":
		var d := MeshInstance3D.new()
		var dc := CylinderMesh.new()
		dc.top_radius = 0.1
		dc.bottom_radius = 0.118
		dc.height = 0.08
		dc.radial_segments = 4   # to'rt burchakli do'ppi
		d.mesh = dc
		d.material_override = CarFactory.mat(Color(0.05, 0.05, 0.06), 0.8)
		d.position = Vector3(0, 1.79, 0)
		d.rotation.y = PI / 4.0
		model.add_child(d)
		var pat := MeshInstance3D.new()
		var pc := CylinderMesh.new()
		pc.top_radius = 0.119
		pc.bottom_radius = 0.119
		pc.height = 0.02
		pc.radial_segments = 4
		pat.mesh = pc
		pat.material_override = CarFactory.mat(Color(0.95, 0.95, 0.92), 0.8)
		pat.position = Vector3(0, 1.79, 0)
		pat.rotation.y = PI / 4.0
		model.add_child(pat)
	elif hat == "kepka":
		var k := MeshInstance3D.new()
		var kc := SphereMesh.new()
		kc.radius = 0.125
		kc.height = 0.13
		kc.is_hemisphere = true
		k.mesh = kc
		k.material_override = CarFactory.mat(shirt.inverted().lerp(Color(0.2, 0.2, 0.25), 0.5), 0.8)
		k.position = Vector3(0, 1.75, 0)
		model.add_child(k)
		var v := MeshInstance3D.new()
		v.mesh = CarFactory.box_mesh(Vector3(0.18, 0.015, 0.12))
		v.material_override = k.material_override
		v.position = Vector3(0, 1.76, 0.15)
		model.add_child(v)

## cam_yaw: kamera qaragan tomon (radian). inp: up/down/left/right/run/jump
func walk(delta: float, inp: Dictionary, cam_yaw: float) -> void:
	var fwd := Vector3(sin(cam_yaw), 0, cos(cam_yaw))
	var right := Vector3(-fwd.z, 0, fwd.x)   # kameradan qaraganda o'ng tomon
	var dir := Vector3.ZERO
	if inp["up"]:
		dir += fwd
	if inp["down"]:
		dir -= fwd
	if inp["right"]:
		dir += right
	if inp["left"]:
		dir -= right
	var target := 0.0
	if dir.length() > 0.01:
		dir = dir.normalized()
		target = RUN * run_mult if inp["run"] else WALK
		facing = lerp_angle(facing, atan2(dir.x, dir.z), minf(1.0, delta * 10.0))
	speed = move_toward(speed, target, 20.0 * delta)
	var hv := Vector3(sin(facing), 0, cos(facing)) * speed
	velocity.x = hv.x
	velocity.z = hv.z
	if is_on_floor():
		velocity.y = JUMP if inp["jump"] else 0.0
	else:
		velocity.y -= GRAV * delta
	move_and_slide()
	position.x = clampf(position.x, -495.0, 495.0)
	position.z = clampf(position.z, -495.0, 495.0)
	model.rotation.y = facing
	phase += delta * speed * 3.2
	Humanoid.animate(model, phase, clampf(speed / 3.0, 0.0, 0.9))
