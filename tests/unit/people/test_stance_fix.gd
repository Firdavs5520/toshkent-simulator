extends SceneTree
## Turish kliplarida odam cho'kib turmasin (master 1228): tayanch oyoq deyarli to'g'ri,
## oyoq tagi joyidan siljimaydi, tos faqat yuqoriga ko'tariladi.
## Ishga tushirish: godot --headless --path . -s tests/unit/people/test_stance_fix.gd

const Humanoid = preload("res://scripts/humanoid.gd")
const SF = preload("res://scripts/stance_fix.gd")

var fails := 0

func check(cond: bool, msg: String) -> void:
	print(("PASS " if cond else "FAIL ") + msg)
	if not cond:
		fails += 1

func _initialize() -> void:
	_run.call_deferred()

func _maps(a: Animation) -> Array:
	var rot := {}
	var pos := {}
	for t in a.get_track_count():
		var bn := String(a.track_get_path(t).get_subname(0))
		if a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			rot[bn] = t
		elif a.track_get_type(t) == Animation.TYPE_POSITION_3D:
			pos[bn] = t
	return [rot, pos]

func _g(sk: Skeleton3D, a: Animation, m: Array, bn: String, t: float, c: Dictionary) -> Vector3:
	return SF._glob(sk, a, m[0], m[1], sk.find_bone(bn), t, c).origin

## Ikki oyoqdan to'g'rirog'ining tizza burchagi (gradus)
func _min_bend(sk: Skeleton3D, a: Animation, m: Array, t: float) -> float:
	var c := {}
	var best := 180.0
	for s in ["l", "r"]:
		var h := _g(sk, a, m, "thigh_" + s, t, c)
		var k := _g(sk, a, m, "calf_" + s, t, c)
		var f := _g(sk, a, m, "foot_" + s, t, c)
		best = minf(best, rad_to_deg((k - h).angle_to(f - k)))
	return best

func _run() -> void:
	var tmp: Node = (load(Humanoid.ANIMS) as PackedScene).instantiate()
	var sk: Skeleton3D = tmp.find_child("Skeleton3D", true, false)
	var ap: AnimationPlayer = tmp.find_child("AnimationPlayer", true, false)
	var lib: AnimationLibrary = ap.get_animation_library(&"")
	var mx: AnimationLibrary = load(Humanoid.MIXAMO) if ResourceLoader.exists(Humanoid.MIXAMO) else null
	for n in ["Idle", "M_Idle", "M_Bored", "M_LookAround", "M_OldIdle"]:
		var a: Animation = lib.get_animation(n) if lib.has_animation(n) else (mx.get_animation(n) if mx and mx.has_animation(n) else null)
		if a == null:
			continue
		var b: Animation = SF.apply(a, sk, "Armature/Skeleton3D")
		var ma := _maps(a)
		var mb := _maps(b)
		var slide := 0.0
		var worst := 0.0
		var drop := 0.0
		var i := 0.0
		while i <= a.length:
			var ca := {}
			var cb := {}
			for bn in ["foot_l", "foot_r"]:
				slide = maxf(slide, _g(sk, a, ma, bn, i, ca).distance_to(_g(sk, b, mb, bn, i, cb)))
			drop = minf(drop, _g(sk, b, mb, "pelvis", i, cb).y - _g(sk, a, ma, "pelvis", i, ca).y)
			worst = maxf(worst, _min_bend(sk, b, mb, i))
			i += 0.25
		check(slide < 0.003, "%s: oyoq tagi joyida (%.4f m)" % [n, slide])
		check(drop > -0.001, "%s: tos pastga tushmaydi (%.4f m)" % [n, drop])
		check(worst < 10.0, "%s: tayanch oyoq to'g'ri (eng katta bukilish %.1f gradus)" % [n, worst])
	# barmoqlar bo'shatiladi: musht tinch holatga yaqinlashadi, qo'l va oyoq o'zgarmaydi
	var wa: Animation = lib.get_animation("Walk") if lib.has_animation("Walk") else null
	if wa != null:
		var wb: Animation = SF.relax_hands(wa, sk)
		var ma := _maps(wa)
		var mb := _maps(wb)
		var fb := sk.find_bone("index_02_r")
		if ma[0].has("index_02_r") and fb >= 0:
			var rq := sk.get_bone_rest(fb).basis.get_rotation_quaternion()
			var qa: Quaternion = wa.rotation_track_interpolate(ma[0]["index_02_r"], 0.3)
			var qb: Quaternion = wb.rotation_track_interpolate(mb[0]["index_02_r"], 0.3)
			check(qb.angle_to(rq) < qa.angle_to(rq) - 0.05, "Walk: barmoq bo'shashgan (%.2f -> %.2f rad)" % [qa.angle_to(rq), qb.angle_to(rq)])
		check(_g(sk, wa, ma, "foot_l", 0.3, {}).distance_to(_g(sk, wb, mb, "foot_l", 0.3, {})) < 0.001, "Walk: oyoq o'zgarmaydi")
	tmp.free()
	print("RESULT fails=%d" % fails)
	quit(1 if fails > 0 else 0)
