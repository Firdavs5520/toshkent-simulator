extends CharacterBody3D
## Piyoda o'yinchi: yurish, yugurish, sakrash.

const Humanoid = preload("res://scripts/humanoid.gd")

var model: Node3D
var phase := 0.0
var facing := 0.0
var speed := 0.0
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
		target = RUN if inp["run"] else WALK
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
