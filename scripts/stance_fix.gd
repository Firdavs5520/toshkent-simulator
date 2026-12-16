extends RefCounted
## Turgan (idle) kliplarda tizza bukilib, odam cho'kib turgandek ko'rinadi (Mixamo retarget + UAL tayyor turish).
## Kutubxona yuklanganda bir marta: tos ko'tariladi (to'g'riroq oyoq ~TARGET_BEND gacha yoziladi),
## ikki suyakli IK bilan oyoq tagi joyida qoladi, oyoq kafti dunyo burchagi saqlanadi.

const TARGET_BEND := 7.0     # to'g'riroq oyoqning tizza burchagi (gradus)
const MAX_RAISE := 0.08      # tos ko'tarilishi chegarasi (m)
const FPS := 30.0
const RELAX := 0.45          # barmoqlar: 0 = klipdagidek, 1 = to'liq tekis (tinch holat)
const LEGS := [["thigh_l", "calf_l", "foot_l"], ["thigh_r", "calf_r", "foot_r"]]

## a: tahrirlanadigan klip; sk: tinch holatli skelet (UAL bazasi); prefix: trek yo'li ("Armature/Skeleton3D").
## Qaytaradi: yangi (siqilmagan) klip; a o'zgarmaydi. Oyoq treklari bo'lmasa a ning o'zi qaytadi.
## Yangi klipning meta "raise" = o'rtacha tos ko'tarilishi (m), test uchun.
static func apply(a: Animation, sk: Skeleton3D, prefix: String) -> Animation:
	var rot := {}
	var pos := {}
	for t in a.get_track_count():
		var bn := String(a.track_get_path(t).get_subname(0))
		if a.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			rot[bn] = t
		elif a.track_get_type(t) == Animation.TYPE_POSITION_3D:
			pos[bn] = t
	for l in LEGS:
		for bn in l:
			if not rot.has(bn) or sk.find_bone(bn) < 0:
				return a
	var n := int(ceil(a.length * FPS)) + 1
	var times := []
	for i in n:
		times.append(minf(i / FPS, a.length))
	# avval hamma kadrlarni hisoblaymiz, keyin treklarni qayta yozamiz (interpolatsiya eski qiymatlardan)
	var out := []   # har kadr: {bone: Quaternion, "pelvis_pos": Vector3}
	var total := 0.0
	for time in times:
		var cache := {}
		var res := {}
		var pel := sk.find_bone("pelvis")
		var gp: Transform3D = _glob(sk, a, rot, pos, pel, time, cache)
		var lp: Vector3 = _local(sk, a, rot, pos, pel, time).origin
		# har oyoq uchun tosni qancha ko'tarish mumkin
		var h := MAX_RAISE
		var legs := []
		for l in LEGS:
			var gt := _glob(sk, a, rot, pos, sk.find_bone(l[0]), time, cache)
			var gc := _glob(sk, a, rot, pos, sk.find_bone(l[1]), time, cache)
			var gf := _glob(sk, a, rot, pos, sk.find_bone(l[2]), time, cache)
			var la := gt.origin.distance_to(gc.origin)
			var lb := gc.origin.distance_to(gf.origin)
			var d := gf.origin - gt.origin
			var reach := sqrt(la * la + lb * lb + 2.0 * la * lb * cos(deg_to_rad(TARGET_BEND)))
			var dxz := Vector2(d.x, d.z).length()
			h = minf(h, sqrt(maxf(reach * reach - dxz * dxz, 0.0)) + d.y)
			legs.append([gt, gc, gf, la, lb])
		h = maxf(h, 0.0)
		total += h
		var par := sk.get_bone_parent(pel)
		var pb: Basis = _glob(sk, a, rot, pos, par, time, cache).basis if par >= 0 else Basis.IDENTITY
		res["pelvis_pos"] = lp + pb.inverse() * Vector3(0, h, 0)
		for i in 2:
			var l: Array = LEGS[i]
			var gt: Transform3D = legs[i][0]
			var gc: Transform3D = legs[i][1]
			var gf: Transform3D = legs[i][2]
			var la: float = legs[i][3]
			var lb: float = legs[i][4]
			var hip := gt.origin + Vector3(0, h, 0)
			var dv := gf.origin - hip
			var dist := clampf(dv.length(), absf(la - lb) + 0.001, la + lb - 0.0005)
			var ca := clampf((la * la + dist * dist - lb * lb) / (2.0 * la * dist), -1.0, 1.0)
			var nrm := dv.cross(gc.origin - gt.origin)
			if nrm.length() < 1e-5:
				nrm = gp.basis.x
			var tdir := dv.normalized().rotated(nrm.normalized(), acos(ca))
			var knee := hip + tdir * la
			var qt := Quaternion((gc.origin - gt.origin).normalized(), tdir)
			var gt_q := qt * gt.basis.get_rotation_quaternion()
			var cdir0 := qt * (gf.origin - gc.origin).normalized()
			var gc_q := Quaternion(cdir0, (gf.origin - knee).normalized()) * qt * gc.basis.get_rotation_quaternion()
			res[l[0]] = (gp.basis.get_rotation_quaternion().inverse() * gt_q).normalized()
			res[l[1]] = (gt_q.inverse() * gc_q).normalized()
			res[l[2]] = (gc_q.inverse() * gf.basis.get_rotation_quaternion()).normalized()
		out.append(res)
	# yangi klip: oyoq va tos treklari hisoblangan, qolganlari 30 fps da namunalanadi
	# (siqilgan klipdan kalitlarni o'chirib bo'lmaydi, shuning uchun nusxa)
	var mine := {}
	for l in LEGS:
		for bn in l:
			mine[bn] = true
	var b := _copy(a, times, mine, sk)
	for l in LEGS:
		for bn in l:
			var k := b.add_track(Animation.TYPE_ROTATION_3D)
			b.track_set_path(k, NodePath(prefix + ":" + bn))
			for i in times.size():
				b.rotation_track_insert_key(k, times[i], out[i][bn])
	var pt := b.add_track(Animation.TYPE_POSITION_3D)
	b.track_set_path(pt, NodePath(prefix + ":pelvis"))
	for i in times.size():
		b.position_track_insert_key(pt, times[i], out[i]["pelvis_pos"])
	b.set_meta("raise", total / maxf(times.size(), 1.0))
	return b

## Mushtdek siqilgan barmoqlarni bo'sh kaftga yaqinlashtiradi (yurish kliplari uchun; oyoqqa tegmaydi).
static func relax_hands(a: Animation, sk: Skeleton3D) -> Animation:
	var n := int(ceil(a.length * FPS)) + 1
	var times := []
	for i in n:
		times.append(minf(i / FPS, a.length))
	return _copy(a, times, {}, sk)


## Siqilgan klipning siqilmagan nusxasi (skip = qayta yoziladigan aylanish treklari, pelvis pozitsiyasi bilan).
## Barmoq aylanishlari tinch holatga RELAX ulushda tortiladi: odam qo'lini musht qilib turmaydi.
static func _copy(a: Animation, times: Array, skip: Dictionary, sk: Skeleton3D) -> Animation:
	var b := Animation.new()
	b.length = a.length
	b.loop_mode = a.loop_mode
	for t in a.get_track_count():
		var ty := a.track_get_type(t)
		var bn := String(a.track_get_path(t).get_subname(0))
		if (ty == Animation.TYPE_ROTATION_3D and skip.has(bn)) or (ty == Animation.TYPE_POSITION_3D and bn == "pelvis" and not skip.is_empty()):
			continue
		var k := b.add_track(ty)
		b.track_set_path(k, a.track_get_path(t))
		if ty == Animation.TYPE_ROTATION_3D:
			var fb := sk.find_bone(bn) if _finger(bn) else -1
			var rq := sk.get_bone_rest(fb).basis.get_rotation_quaternion() if fb >= 0 else Quaternion.IDENTITY
			for tm in times:
				var q := a.rotation_track_interpolate(t, tm)
				b.rotation_track_insert_key(k, tm, q.slerp(rq, RELAX) if fb >= 0 else q)
		elif ty == Animation.TYPE_POSITION_3D:
			for tm in times:
				b.position_track_insert_key(k, tm, a.position_track_interpolate(t, tm))
		elif ty == Animation.TYPE_SCALE_3D:
			for tm in times:
				b.scale_track_insert_key(k, tm, a.scale_track_interpolate(t, tm))
		else:
			for i in a.track_get_key_count(t):
				b.track_insert_key(k, a.track_get_key_time(t, i), a.track_get_key_value(t, i))
	return b


static func _finger(bn: String) -> bool:
	return bn.begins_with("index_") or bn.begins_with("middle_") or bn.begins_with("ring_") or bn.begins_with("pinky_") or bn.begins_with("thumb_02") or bn.begins_with("thumb_03")


static func _local(sk: Skeleton3D, a: Animation, rot: Dictionary, pos: Dictionary, b: int, time: float) -> Transform3D:
	var rest := sk.get_bone_rest(b)
	var bn := sk.get_bone_name(b)
	var q := rest.basis.get_rotation_quaternion()
	var o := rest.origin
	if rot.has(bn):
		q = a.rotation_track_interpolate(rot[bn], time)
	if pos.has(bn) and a.track_get_key_count(pos[bn]) > 0:
		o = a.position_track_interpolate(pos[bn], time)
	return Transform3D(Basis(q), o)

static func _glob(sk: Skeleton3D, a: Animation, rot: Dictionary, pos: Dictionary, b: int, time: float, cache: Dictionary) -> Transform3D:
	if cache.has(b):
		return cache[b]
	var t := _local(sk, a, rot, pos, b, time)
	var p := sk.get_bone_parent(b)
	if p >= 0:
		t = _glob(sk, a, rot, pos, p, time, cache) * t
	cache[b] = t
	return t
