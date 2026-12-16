extends CharacterBody3D
const Sound = preload("res://scripts/sound.gd")
## Piyoda o'yinchi: yurish, yugurish, sakrash.

const Humanoid = preload("res://scripts/humanoid.gd")
const CarFactory = preload("res://scripts/car_factory.gd")
const Hero = preload("res://scripts/hero.gd")

var model: Node3D
var phase := 0.0
var facing := 0.0
var speed := 0.0
var run_mult := 1.0
var lean := Vector2.ZERO   # x: oldinga egilish, y: burilishga yonboshlash (radian)
var air_t := 0.0
var act_t := 0.0     # bir martalik harakat (musht, zarba) davomida yurish animatsiyasi to'xtaydi
## Xarita chegarasi (eski shahar 495 m; real xaritada main kattalashtiradi)
var bound := 495.0
## Oddiy yurish 1.25 m/s (odamning haqiqiy tezligi), yugurish 6.5 m/s. Yurish 2.2 bo'lganda oyoqlar
## yerda sirpanardi (Walk klipi 0.8 m/s, Humanoid.GAIT).
const WALK := 1.25
const RUN := 6.5
const ACCEL := 5.0    # m/s²: yugurishga 1.3 s da chiqadi (keskin emas)
const DECEL := 9.0    # m/s²: yugurishdan 0.7 s da to'xtaydi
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
	model = Humanoid.build(Color(0.1, 0.12, 0.14), Color(0.18, 0.22, 0.35), Color(0.8, 0.6, 0.46), Color(0.06, 0.045, 0.04), {"char": DEFAULT_OUTFIT})
	add_child(model)
	FootIK.attach(model, self)   # oyoqlar zina/qiyalikka moslashadi (animatsiya bo'limi)
	HeadLook.attach(model)       # yaqin odamga qaraydi

## Qahramonni o'rnatadi va modelni qayta quradi (yangi o'yin, Ko'zgu, yuklash).
func set_hero(h: Dictionary) -> void:
	hero = Hero.sanitize(h) if not h.is_empty() else {}
	preload("res://scripts/lang.gd").female = int(hero.get("sex", 0)) == 1
	set_look(_look[0], _look[1], _look[2], _look[3], _look[4], _look[5])

## Tashqi ko'rinish: kiyim ranglari, bosh kiyim ("doppi", "kepka" yoki ""), soch uzunligi 0..1, soqol.
var _look := [Color(0.1, 0.12, 0.14), Color(0.18, 0.22, 0.35), "", 0.5, false, ""]
## Odatiy kiyim to'plami: oddiy gavdali yigit, haqiqiy kiyimda (eski "polvon" model o'rniga).
const DEFAULT_OUTFIT := "ch42"

## Ko'zgu sozlamasidagi qahramon (state.hero). Bo'sh bo'lsa eski saqlash: tayyor kiyim to'plami.
var hero: Dictionary = {}

## Qahramon modeli (yuz, soch, gavda, kiyim Ko'zgu bo'yicha).
func _hero_model() -> Node3D:
	return Humanoid.build(Color.WHITE, Color.WHITE, Hero.skin_col(hero), Hero.hair_col(hero), Hero.opts(hero))

## O'yinchi modeli uchun opts: kiyim to'plami (realistik model) bo'lsa o'sha.
func _opts(hair: float, beard: bool, outfit: String) -> Dictionary:
	if outfit == "":
		outfit = DEFAULT_OUTFIT
	if outfit != "classic" and ResourceLoader.exists("res://assets/people/chars/%s.scn" % outfit):
		return {"char": outfit}
	return {"hair_len": maxf(hair, 0.3), "beard": 0.85 if beard else 0.15, "long_sleeve": true}
## O'yinchining aynan o'zi kabi kiyingan nusxa (mashinaga o'tirish sahnasi, haydovchi).
func clone_model() -> Node3D:
	if not hero.is_empty():
		return _hero_model()
	var o := _opts(float(_look[3]), bool(_look[4]), String(_look[5]))
	o["hat"] = _look[2]
	return Humanoid.build(_look[0], _look[1], Color(0.8, 0.6, 0.46), Color(0.06, 0.045, 0.04), o)

func set_look(shirt: Color, pants: Color, hat: String, hair: float, beard: bool, outfit := "") -> void:
	_look = [shirt, pants, hat, hair, beard, outfit]
	var sc := model.scale if model else Vector3.ONE
	var rot := model.rotation.y if model else 0.0
	if model:
		model.queue_free()
	if not hero.is_empty():
		model = _hero_model()
	else:
		model = Humanoid.build(shirt, pants, Color(0.8, 0.6, 0.46), Color(0.06, 0.045, 0.04), _opts(hair, beard, outfit))
	model.scale = sc
	model.rotation.y = rot
	add_child(model)
	FootIK.attach(model, self)
	HeadLook.attach(model)
	var head: Node3D = model.get_meta("head")
	if hat == "doppi":
		# to'rt burchakli do'ppi: qora asos, oq bodom naqshli yon tomonlar
		var d := MeshInstance3D.new()
		var dc := CylinderMesh.new()
		dc.top_radius = 0.088
		dc.bottom_radius = 0.104
		dc.height = 0.075
		dc.radial_segments = 4
		d.mesh = dc
		d.material_override = CarFactory.mat(Color(0.04, 0.04, 0.05), 0.8)
		d.position = Vector3(0, 0.165, -0.01)
		d.rotation.y = PI / 4.0
		head.add_child(d)
		var pat := MeshInstance3D.new()
		var pc := CylinderMesh.new()
		pc.top_radius = 0.1
		pc.bottom_radius = 0.106
		pc.height = 0.03
		pc.radial_segments = 4
		pat.mesh = pc
		pat.material_override = CarFactory.mat(Color(0.95, 0.95, 0.92), 0.8)
		pat.position = Vector3(0, 0.15, -0.01)
		pat.rotation.y = PI / 4.0
		head.add_child(pat)
	elif hat == "kepka":
		var k := MeshInstance3D.new()
		var kc := SphereMesh.new()
		kc.radius = 0.108
		kc.height = 0.12
		kc.is_hemisphere = true
		k.mesh = kc
		k.material_override = CarFactory.mat(shirt.inverted().lerp(Color(0.2, 0.2, 0.25), 0.5), 0.8)
		k.position = Vector3(0, 0.115, -0.01)
		head.add_child(k)
		var v := MeshInstance3D.new()
		v.mesh = CarFactory.box_mesh(Vector3(0.17, 0.012, 0.11))
		v.material_override = k.material_override
		v.position = Vector3(0, 0.12, 0.12)
		v.rotation.x = 0.12
		head.add_child(v)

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
	var f0 := facing
	if dir.length() > 0.01:
		dir = dir.normalized()
		target = RUN * run_mult if inp["run"] else WALK
		var want := atan2(dir.x, dir.z)
		# tez yugurganda keskin burilib bo'lmaydi: burilish tezligi 12 rad/s dan 4 rad/s gacha kamayadi,
		# orqaga qaytishda avval sekinlashadi (joyida aylanib qolmaydi)
		facing = rotate_toward(facing, want, delta * lerpf(12.0, 4.0, clampf(speed / RUN, 0.0, 1.0)))
		if absf(angle_difference(facing, want)) > 2.0 and speed > 2.5:
			target = minf(target, 1.5)
	var sp0 := speed
	speed = move_toward(speed, target, (ACCEL if target > speed else DECEL) * delta)
	# egilish: burilishda markazga (tan = v*w/g), tezlashganda oldinga, to'xtaganda orqaga
	var w := angle_difference(f0, facing) / maxf(delta, 0.0001)
	var want_lean := Vector2(clampf((speed - sp0) / maxf(delta, 0.0001) * 0.012, -0.06, 0.08), clampf(-atan(speed * w / 9.8), -0.22, 0.22))
	lean = lean.lerp(want_lean, minf(1.0, delta * 8.0))
	var hv := Vector3(sin(facing), 0, cos(facing)) * speed
	velocity.x = hv.x
	velocity.z = hv.z
	if is_on_floor():
		velocity.y = JUMP if inp["jump"] else 0.0
	else:
		velocity.y -= GRAV * delta
	move_and_slide()
	position.x = clampf(position.x, -bound, bound)
	position.z = clampf(position.z, -bound, bound)
	model.rotation = Vector3(lean.x, facing, lean.y)
	if is_on_floor() and speed > 0.5 and Sound.inst:
		Sound.inst.foot_dist(speed * delta, speed > WALK + 0.5)
	phase += delta * speed * 3.2
	if act_t > 0.0:
		act_t -= delta
	else:
		# zina/bordyurda bir kadr yerdan uzilish sakrash emas: 0.15 s havoda bo'lsa sakrash klipi
		air_t = 0.0 if is_on_floor() else air_t + delta
		Humanoid.locomote(model, speed, air_t > 0.15 or velocity.y > 0.5)

## Bir martalik animatsiya (musht, zarba olish): t soniya yurish animatsiyasini bosmaydi.
func act(anim: String, t: float) -> void:
	act_t = t
	Humanoid.play(model, anim)
