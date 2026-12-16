class_name FootIK
extends SkeletonModifier3D
## O'yinchi oyoqlarini yerga moslash (zina, qiyalik, bordyur): har oyoq ostiga nur,
## past oyoq tomoniga tos tushadi, oyoq ikki suyakli IK bilan pog'onaga qo'yiladi,
## kaft (oyoq tagi) yer qiyaligiga buriladi. Animatsiya tizza yo'nalishi saqlanadi.
## Faqat o'yinchida (2 ta nur/kadr). Ulash: FootIK.attach(model, body).

const MAX_UP := 0.42       # oyoq ko'tarilishi chegarasi (pog'ona ~0.17 m)
const MAX_DROP := 0.38     # tos pastga tushishi chegarasi
const TILT_MAX := 0.5      # oyoq tagi qiyaligi (radian, ~29 gradus)
const SMOOTH := 14.0       # silliqlash tezligi (1/s)
## Oyoqni yerga qadash: tayanch oyoq yerda turgan joyida qoladi (animatsiya tezligi tana tezligidan
## biroz farq qilsa ham, burilishda ham sirpanmaydi).
const PLANT_Y := 0.16      # to'piq skelet fazosida shundan past (yurishda 0.08-0.13, yugurishda 0.12-0.15)
const SWING_V := 0.4       # ...va oldinga shundan sekin yursa (m/s, skelet fazosi) oyoq yerda: oldinga uchayotgan oyoq qadalmaydi
const PLANT_MAX := 0.22    # qadalgan joy animatsiyadagi oyoqdan shuncha uzoqlashsa qo'yib yuboriladi (m)
const PLANT_IN := 30.0     # qadash/bo'shatish tezligi (1/s)
const RELEASE := 12.0      # bo'shatilgandan keyin oyoq animatsiyaga qaytish tezligi (1/s)

var body: CollisionObject3D
var enabled := true
var _bones := {}
var _off := {"l": 0.0, "r": 0.0}
var _nrm := {"l": Vector3.UP, "r": Vector3.UP}
var _pel := 0.0
var _lock := {"l": Vector3.INF, "r": Vector3.INF}   # qadalgan joy (dunyo)
var _pw := {"l": 0.0, "r": 0.0}                       # qadash og'irligi 0..1
var _rel := {"l": Vector3.ZERO, "r": Vector3.ZERO}    # bo'shatilgandan keyingi so'nuvchi siljish (skelet fazosi)
var _prev := {"l": Vector3.INF, "r": Vector3.INF}     # oldingi kadrdagi animatsiya oyog'i (skelet fazosi)
var _fv := {"l": Vector3.ZERO, "r": Vector3.ZERO}     # uning tezligi

## Modelning skeletiga FootIK qo'shadi (bor bo'lsa qaytaradi). body: nur o'yinchining o'ziga tegmasin.
static func attach(model: Node3D, b: CollisionObject3D) -> FootIK:
	var sk: Skeleton3D = model.find_child("Skeleton3D", true, false)
	if sk == null or sk.find_bone("foot_l") < 0:
		return null
	for c in sk.get_children():
		if c is FootIK:
			return c
	var f := FootIK.new()
	f.name = "FootIK"
	f.body = b
	sk.add_child(f)
	return f

func _bone(n: String) -> int:
	if not _bones.has(n):
		_bones[n] = (get_parent() as Skeleton3D).find_bone(n)
	return _bones[n]

func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or not enabled or not sk.is_inside_tree():
		return
	var on_floor := body is CharacterBody3D and (body as CharacterBody3D).is_on_floor()
	var gx := sk.global_transform
	var up := gx.basis.y.normalized()
	var k := clampf(delta * SMOOTH, 0.0, 1.0)
	var space := sk.get_world_3d().direct_space_state
	var root_y := gx.origin.y
	for s in ["l", "r"]:
		var want := 0.0
		var nrm := Vector3.UP
		if on_floor:
			var hit := _ray(space, gx * sk.get_bone_global_pose(_bone("foot_" + s)).origin)
			if not hit.is_empty():
				var dy: float = hit["position"].y - root_y
				if dy > -MAX_DROP and dy < MAX_UP:
					want = dy
					nrm = hit["normal"]
		_off[s] = lerpf(_off[s], want, k)
		_nrm[s] = (_nrm[s] as Vector3).slerp(nrm, k).normalized()
	# tos pastroq oyoq tomonga tushadi (aks holda u oyoq yetmaydi)
	_pel = lerpf(_pel, clampf(minf(_off["l"], _off["r"]), -MAX_DROP, 0.0), k)
	var sc := gx.basis.get_scale().y
	var lup := Vector3.UP   # skelet fazosida tepa
	var feet := {}
	var plant := {}
	var gi := gx.affine_inverse()
	var kp := clampf(delta * PLANT_IN, 0.0, 1.0)
	for s in ["l", "r"]:
		feet[s] = sk.get_bone_global_pose(_bone("foot_" + s))
		var fo: Vector3 = (feet[s] as Transform3D).origin
		var fw := gx * fo
		# bir kadrda ikki marta chaqirilishi mumkin (delta 0): tezlik faqat vaqt o'tganda yangilanadi
		if delta > 0.0005:
			_fv[s] = (fo - (_prev[s] as Vector3)) / delta if _prev[s] != Vector3.INF else Vector3.ZERO
			_prev[s] = fo
		var fv: Vector3 = _fv[s]
		var down := on_floor and fo.y < PLANT_Y and fv.z < SWING_V and fv.y < 0.6
		if down and _lock[s] == Vector3.INF:
			_lock[s] = fw
		var d := Vector3.ZERO
		if _lock[s] != Vector3.INF:
			d = gi * (_lock[s] as Vector3) - fo
			d.y = 0.0
			if not down or d.length() > PLANT_MAX:
				_rel[s] = d * float(_pw[s]) + (_rel[s] as Vector3)
				_lock[s] = Vector3.INF
				_pw[s] = 0.0
				d = Vector3.ZERO
			else:
				_pw[s] = lerpf(_pw[s], 1.0, kp)
		_rel[s] = (_rel[s] as Vector3).lerp(Vector3.ZERO, clampf(delta * RELEASE, 0.0, 1.0))
		plant[s] = d * float(_pw[s]) + (_rel[s] as Vector3)
	if absf(_pel) < 0.002 and absf(_off["l"]) < 0.002 and absf(_off["r"]) < 0.002 and (plant["l"] as Vector3).length() < 0.002 and (plant["r"] as Vector3).length() < 0.002:
		return
	var pi := _bone("pelvis")
	var pg := sk.get_bone_global_pose(pi)
	pg.origin += lup * (_pel / sc)
	sk.set_bone_global_pose(pi, pg)
	for s in ["l", "r"]:
		var ft: Transform3D = feet[s]
		var target: Vector3 = ft.origin + plant[s] + lup * (_off[s] / sc)
		_leg(sk, s, target)
		# oyoq tagi: animatsiyadagi burilish + yer qiyaligi
		var ln: Vector3 = (gx.basis.inverse() * (_nrm[s] as Vector3)).normalized()
		var ang := minf(lup.angle_to(ln), TILT_MAX)
		var tilt := Basis.IDENTITY
		if ang > 0.01:
			tilt = Basis(lup.cross(ln).normalized(), ang)
		var fi := _bone("foot_" + s)
		var now := sk.get_bone_global_pose(fi)
		sk.set_bone_global_pose(fi, Transform3D(tilt * ft.basis, now.origin))

## Ikki suyakli IK (skelet fazosida): tizza animatsiyadagi tekislikda qoladi.
func _leg(sk: Skeleton3D, s: String, target: Vector3) -> void:
	var ti := _bone("thigh_" + s)
	var ci := _bone("calf_" + s)
	var fi := _bone("foot_" + s)
	var a := sk.get_bone_global_pose(ti).origin
	var b := sk.get_bone_global_pose(ci).origin
	var c := sk.get_bone_global_pose(fi).origin
	var la := a.distance_to(b)
	var lb := b.distance_to(c)
	var d := clampf(a.distance_to(target), 0.05, (la + lb) * 0.999)
	var dir := (target - a).normalized()
	var pv := (b - a) - dir * (b - a).dot(dir)
	if pv.length() < 0.001:
		pv = Vector3(0, 0, 1) - dir * dir.z
	pv = pv.normalized()
	var ca := clampf((la * la + d * d - lb * lb) / (2.0 * la * d), -1.0, 1.0)
	var knee := a + dir * (la * ca) + pv * (la * sqrt(1.0 - ca * ca))
	_swing(sk, ti, b - a, knee - a)
	var b2 := sk.get_bone_global_pose(ci).origin
	var c2 := sk.get_bone_global_pose(fi).origin
	_swing(sk, ci, c2 - b2, (a + dir * d) - b2)

func _swing(sk: Skeleton3D, bi: int, from: Vector3, to: Vector3) -> void:
	if from.length() < 1e-5 or to.length() < 1e-5:
		return
	var f := from.normalized()
	var t := to.normalized()
	if f.dot(t) > 0.99999:
		return
	var g := sk.get_bone_global_pose(bi)
	g.basis = Basis(Quaternion(f, t)) * g.basis
	sk.set_bone_global_pose(bi, g)
	sk.force_update_bone_child_transform(bi)

func _ray(space: PhysicsDirectSpaceState3D, foot: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(foot + Vector3.UP * (MAX_UP + 0.1), foot + Vector3.DOWN * (MAX_DROP + 0.25))
	if body:
		q.exclude = [body.get_rid()]
	return space.intersect_ray(q)
