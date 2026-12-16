extends SceneTree
## O'zimizning animatsiyalarimiz (O_ prefiksi): kalit kadrlar kodda, qo'llar ikki suyakli IK bilan,
## tana asosi M_Idle (nafas olish, oyoqlar) ustiga quriladi. Natija: res://assets/people/own_lib.res
## Ishga tushirish: godot --headless --path . -s tools/anim/author_clips.gd
## Faqat aylanish treklari (+ tos pozitsiyasi): suyak uzunligi o'zgarsa ham (body_shape.gd) ishlaydi.

const CHAR := "res://assets/people/chars/ch42.scn"
const BASE_LIB := "res://assets/people/mixamo_lib.res"
const OUT := "res://assets/people/own_lib.res"
const FPS := 30.0
const SK := "Armature/Skeleton3D:"

var sk: Skeleton3D
var nb := 0
var parent := PackedInt32Array()
var rest_pos: Array[Vector3] = []
var rest_rot: Array[Quaternion] = []
var base: Animation
var blib: AnimationLibrary
var fist: Animation
var idx := {}

func _init() -> void:
	var s: Node = (load(CHAR) as PackedScene).instantiate()
	sk = s.find_child("Skeleton3D", true, false)
	nb = sk.get_bone_count()
	for i in nb:
		parent.append(sk.get_bone_parent(i))
		var r := sk.get_bone_rest(i)
		rest_pos.append(r.origin)
		rest_rot.append(r.basis.get_rotation_quaternion())
		idx[sk.get_bone_name(i)] = i
	var lib: AnimationLibrary = load(BASE_LIB)
	blib = lib
	fist = lib.get_animation("M_FightIdle")
	var out := AnimationLibrary.new()
	for c in clips():
		out.add_animation(c["name"], make(c))
	print("own_lib: ", out.get_animation_list())
	ResourceSaver.save(out, OUT)
	s.free()
	quit()

# ---------- poza hisoblash ----------

func sample(a: Animation, t: float) -> Dictionary:
	var rot := {}
	var pel := rest_pos[idx["pelvis"]]
	for tr in a.get_track_count():
		var bn := str(a.track_get_path(tr)).get_slice(":", 1)
		if not idx.has(bn):
			continue
		var tt := fmod(t, a.length)
		if a.track_get_type(tr) == Animation.TYPE_ROTATION_3D:
			rot[idx[bn]] = a.rotation_track_interpolate(tr, tt)
		elif a.track_get_type(tr) == Animation.TYPE_POSITION_3D and bn == "pelvis":
			pel = a.position_track_interpolate(tr, tt)
	var loc: Array[Quaternion] = []
	for i in nb:
		loc.append(rot.get(i, rest_rot[i]))
	return {"rot": loc, "pel": pel}

## Global (skelet fazosi) transformlar
func fk(loc: Array[Quaternion], pel: Vector3) -> Array[Transform3D]:
	var g: Array[Transform3D] = []
	g.resize(nb)
	for i in nb:
		var o := pel if i == idx["pelvis"] else rest_pos[i]
		var lt := Transform3D(Basis(loc[i]), o)
		g[i] = lt if parent[i] < 0 else g[parent[i]] * lt
	return g

## Suyakni global o'q atrofida aylantirish (loc o'zgaradi).
func rot_global(loc: Array[Quaternion], g: Array[Transform3D], b: int, q: Quaternion) -> void:
	var pg := Quaternion.IDENTITY if parent[b] < 0 else g[parent[b]].basis.get_rotation_quaternion()
	var bg := g[b].basis.get_rotation_quaternion()
	loc[b] = (pg.inverse() * (q * bg)).normalized()

## Suyakni (uning bolasi tomon yo'nalishini) nishonga qaratish.
func aim(loc: Array[Quaternion], pel: Vector3, b: int, child: int, target: Vector3) -> void:
	var g := fk(loc, pel)
	var cur := (g[child].origin - g[b].origin).normalized()
	var want := (target - g[b].origin).normalized()
	if cur.dot(want) > 0.99999:
		return
	rot_global(loc, g, b, Quaternion(cur, want))

## Ikki suyakli IK: yelka (ua) -> tirsak (la) -> kaft (h), pole tirsak qaraydigan nuqta.
var _arm := 0.0
## Yelkadan bilakkacha yetish masofasi (dam holatidagi suyaklar, 97%).
func arm_len() -> float:
	if _arm == 0.0:
		_arm = 0.97 * (rest_pos[idx["lowerarm_r"]].length() + rest_pos[idx["hand_r"]].length())
	return _arm

func ik(loc: Array[Quaternion], pel: Vector3, side: String, target: Vector3, pole: Vector3) -> void:
	ik2(loc, pel, idx["upperarm_" + side], idx["lowerarm_" + side], idx["hand_" + side], target, pole)

## Umumiy ikki suyakli IK (oyoq uchun ham: son -> boldir -> to'piq).
## front != 0: bo'g'imning dam holatidagi old tomoni (tizza uchun +Z); son o'z o'qi atrofida
## burilib, tizza pole tomonga qaraydi (aks holda oyoq "buralib" ko'rinadi).
func ik2(loc: Array[Quaternion], pel: Vector3, ua: int, la: int, h: int, target: Vector3, pole: Vector3, front := Vector3.ZERO) -> void:
	var g := fk(loc, pel)
	var sp := g[ua].origin
	var a := rest_pos[la].length()
	var b := rest_pos[h].length()
	var d := clampf((target - sp).length(), 0.05, (a + b) * 0.995)
	var dir := (target - sp).normalized()
	var pv := (pole - sp)
	pv = (pv - dir * pv.dot(dir)).normalized()
	var ca := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var elbow := sp + dir * (a * ca) + pv * (a * sqrt(1.0 - ca * ca))
	aim(loc, pel, ua, la, elbow)
	if front != Vector3.ZERO:
		var g1 := fk(loc, pel)
		var ax := (elbow - sp).normalized()
		var rg := fk(rest_rot, rest_pos[idx["pelvis"]])
		var cur := g1[ua].basis.get_rotation_quaternion() * (rg[ua].basis.get_rotation_quaternion().inverse() * front)
		cur = (cur - ax * cur.dot(ax)).normalized()
		var want := (pv - ax * pv.dot(ax)).normalized()
		rot_global(loc, g1, ua, Quaternion(ax, cur.signed_angle_to(want, ax)))
	aim(loc, pel, la, h, sp + dir * d)

## Kaftni burish: barmoqlar dir tomonga, kaft yuzi n tomonga.
func orient(loc: Array[Quaternion], pel: Vector3, side: String, dir: Vector3, n: Vector3, sx: float) -> void:
	var h: int = idx["hand_" + side]
	aim(loc, pel, h, idx["middle_01_" + side], fk(loc, pel)[h].origin + dir)
	var g := fk(loc, pel)
	var fwd := (g[idx["middle_01_" + side]].origin - g[h].origin).normalized()
	var across := (g[idx["index_01_" + side]].origin - g[idx["pinky_01_" + side]].origin).normalized()
	var cur := across.cross(fwd).normalized() * -sx
	var want := (n - fwd * n.dot(fwd))
	if want.length() < 0.01:
		return
	want = want.normalized()
	var ang := cur.signed_angle_to(want, fwd)
	rot_global(loc, g, h, Quaternion(fwd, ang))

# ---------- klip yasash ----------

var _lin := false   # klip "linear": true bo'lsa kalitlar orasida tekis (pedal aylanishi uchun)
func _ease(x: float) -> float:
	return x if _lin else x * x * (3.0 - 2.0 * x)

## Kalitlar orasidagi qiymat (silliq).
func at(keys: Array, t: float, k: String, def):
	var prev = null
	for key in keys:
		if not key.has(k):
			continue
		if float(key["t"]) <= t:
			prev = key
			continue
		if prev == null:
			return key[k]
		var u := _ease(clampf((t - float(prev["t"])) / maxf(0.001, float(key["t"]) - float(prev["t"])), 0.0, 1.0))
		var a = prev[k]
		var b = key[k]
		if a is float:
			return lerpf(a, b, u)
		return (a as Vector3).lerp(b, u)
	return prev[k] if prev != null else def

func make(c: Dictionary) -> Animation:
	var keys: Array = c["keys"]
	var ln: float = c["len"]
	_lin = c.get("linear", false)
	var an := Animation.new()
	an.length = ln
	an.loop_mode = Animation.LOOP_LINEAR if c.get("loop", false) else Animation.LOOP_NONE
	var tr := {}
	for i in nb:
		if sk.get_bone_name(i).ends_with("leaf_l") or sk.get_bone_name(i).ends_with("leaf_r") or i == 0:
			continue
		var t := an.add_track(Animation.TYPE_ROTATION_3D)
		an.track_set_path(t, NodePath(SK + sk.get_bone_name(i)))
		tr[i] = t
	var pt := an.add_track(Animation.TYPE_POSITION_3D)
	an.track_set_path(pt, NodePath(SK + "pelvis"))
	var fs := sample(fist, 0.0)["rot"] as Array[Quaternion]
	base = blib.get_animation(c.get("base", "M_Idle"))
	var yoff := Vector3(0, float(c.get("yoff", 0.0)), 0)
	var n := int(ceil(ln * FPS))
	for f in n + 1:
		var t := minf(ln, f / FPS)
		var s := sample(base, t + float(c.get("base_off", 0.0)))
		var loc: Array[Quaternion] = s["rot"]
		var pel: Vector3 = s["pel"]
		# tos treki ota suyak (root, Z tepaga) fazosida: pasaytirishni o'sha fazoga o'tkazamiz
		pel += Basis(rest_rot[parent[idx["pelvis"]]]).inverse() * Vector3(0, at(keys, t, "drop", 0.0), 0)
		var lean: float = at(keys, t, "lean", 0.0)     # oldinga egilish (gradus)
		var bow: float = at(keys, t, "bow", 0.0)       # bosh egish / ta'zim (gradus)
		var hyaw: float = at(keys, t, "hyaw", 0.0)     # bosh chap/o'ng
		var hpitch: float = at(keys, t, "hpitch", 0.0) # bosh past(+)/tepa(-)
		var tw: float = at(keys, t, "twist", 0.0)      # ko'krak burilishi
		var sd: float = at(keys, t, "side", 0.0)       # yonga og'ish (+ chapga)
		var right := Vector3(-1, 0, 0)
		for bn in ["spine_01", "spine_02", "spine_03"]:
			var g := fk(loc, pel)
			rot_global(loc, g, idx[bn], Quaternion(Vector3(0, 0, 1), deg_to_rad(-sd / 3.0)) * Quaternion(right, deg_to_rad(-(lean + bow * 0.5) / 3.0)) * Quaternion(Vector3.UP, deg_to_rad(tw / 3.0)))
		# yetish yordami (MR 1222): nishon qo'l yetmaydigan darajada oldinda-pastda bo'lsa, gavda qo'shimcha egiladi
		if not c.get("noreach", false) and not OS.has_environment("NO_REACH"):
			for _it in 24:
				var gr := fk(loc, pel)
				var need := false
				for side in ["r", "l"]:
					if at(keys, t, side + "w", 0.0) < 0.5:
						continue
					var tgr: Vector3 = at(keys, t, side, Vector3.ZERO) + yoff
					var sh := gr[idx["upperarm_" + side]].origin
					if tgr.z > sh.z + 0.05 and tgr.y < sh.y and sh.distance_to(tgr) > arm_len():
						need = true
				if not need:
					break
				for bn in ["spine_01", "spine_02", "spine_03"]:
					rot_global(loc, fk(loc, pel), idx[bn], Quaternion(right, deg_to_rad(-0.5)))
		# oyoqlar: rf/lf = to'piq nuqtasi, rk/lk = tizza qaraydigan nuqta, rfd/lfd = barmoqlar tomoni
		for side in ["r", "l"]:
			if not keys[0].has(side + "f"):
				continue
			ik2(loc, pel, idx["thigh_" + side], idx["calf_" + side], idx["foot_" + side], at(keys, t, side + "f", Vector3.ZERO), at(keys, t, side + "k", Vector3.ZERO), Vector3(0, 0, 1))
			var fd: Vector3 = at(keys, t, side + "fd", Vector3.ZERO)
			if fd.length() > 0.01:
				aim(loc, pel, idx["foot_" + side], idx["ball_" + side], fk(loc, pel)[idx["foot_" + side]].origin + fd.normalized())
		var g2 := fk(loc, pel)
		rot_global(loc, g2, idx["neck_01"], Quaternion(right, deg_to_rad(-(hpitch + bow) * 0.4)))
		g2 = fk(loc, pel)
		rot_global(loc, g2, idx["Head"], Quaternion(Vector3.UP, deg_to_rad(hyaw)) * Quaternion(right, deg_to_rad(-(hpitch + bow) * 0.6)))
		for side in ["r", "l"]:
			var w: float = at(keys, t, side + "w", 0.0)
			if w <= 0.001:
				continue
			var keep := loc.duplicate()
			var tg: Vector3 = at(keys, t, side, Vector3.ZERO) + yoff
			var sx := -1.0 if side == "r" else 1.0
			var pole: Vector3 = at(keys, t, side + "pole", Vector3(0.55 * sx, 0.6, -0.5) + yoff)
			ik(loc, pel, side, tg, pole)
			# kaft yo'nalishi: dir = barmoqlar tomoni, n = kaft yuzi qaragan tomon (skelet fazosida)
			var hd: Vector3 = at(keys, t, side + "dir", Vector3.ZERO)
			if hd.length() > 0.01:
				orient(loc, pel, side, hd.normalized(), at(keys, t, side + "n", Vector3(0, -1, 0)), sx)
			# barmoqlar: 0 bo'sh, 1 musht; "point" ko'rsatkich tik
			var grip: float = at(keys, t, side + "grip", 0.0)
			var point: bool = c.get(side + "point", false)
			for fb in ["index", "middle", "ring", "pinky", "thumb"]:
				var gk := 0.0 if (point and fb == "index") else grip
				for j in ["01", "02", "03"]:
					var bi: int = idx[fb + "_" + j + "_" + side]
					loc[bi] = loc[bi].slerp(fs[bi], gk)
			for i in nb:
				loc[i] = (keep[i] as Quaternion).slerp(loc[i], w)
			if w > 0.99 and OS.has_environment("ANIM_REACH"):
				var miss := fk(loc, pel)[idx["hand_" + side]].origin.distance_to(tg)
				if miss > 0.03:
					print("REACH ", c["name"], " ", side, " t=", snappedf(t, 0.01), " miss=", snappedf(miss, 0.01))
		if f == 0 and OS.has_environment("ANIM_DBG"):
			var gd := fk(loc, pel)
			print("DBG ", c["name"], " pel=", pel, " kneeR=", gd[idx["calf_r"]].origin, " ankR=", gd[idx["foot_r"]].origin, " shR=", gd[idx["upperarm_r"]].origin, " handR=", gd[idx["hand_r"]].origin, " head=", gd[idx["Head"]].origin)
		for i in tr:
			an.rotation_track_insert_key(tr[i], t, loc[i])
		an.position_track_insert_key(pt, t, pel)
	return an

## Nishon nuqtalari skelet fazosida (metr): +Z oldinga, -X o'yinchining o'ng tomoni, Y yerdan balandlik.
## r/l = bilak nuqtasi, rdir/ldir = barmoqlar yo'nalishi, rn/ln = kaft yuzi qaragan tomon, w = IK og'irligi.
func clips() -> Array:
	var rest_r := Vector3(-0.22, 0.95, 0.06)
	var down := Vector3(0, -1, 0.1)
	var fwd := Vector3(0, -0.15, 1)
	return [
		# Qo'lni ko'krakka qo'yib salom (o'zbekcha) va yengil ta'zim
		{"name": "O_Salom", "len": 2.6, "keys": [
			{"t": 0.0, "rw": 0.0, "r": rest_r, "rdir": down, "rn": Vector3(1, 0, 0), "bow": 0.0},
			{"t": 0.55, "rw": 1.0, "r": Vector3(-0.12, 1.25, 0.15), "rdir": Vector3(0.8, 0.55, 0.05), "rn": Vector3(0, 0, -1), "rgrip": 0.1},
			{"t": 0.9, "bow": 0.0},
			{"t": 1.3, "bow": 18.0},
			{"t": 1.8, "bow": 4.0, "rw": 1.0},
			{"t": 2.6, "rw": 0.0, "bow": 0.0, "r": rest_r, "rdir": down, "rn": Vector3(1, 0, 0)}]},
		# Hujjatni peshtaxta orqali uzatish
		{"name": "O_GiveDoc", "len": 2.2, "keys": [
			{"t": 0.0, "rw": 0.0, "r": rest_r, "rdir": down, "rn": Vector3(1, 0, 0), "lean": 0.0},
			{"t": 0.4, "rw": 1.0, "r": Vector3(-0.17, 1.2, 0.26), "rdir": Vector3(0.3, -0.1, 1), "rn": Vector3(0.2, -1, 0), "rgrip": 0.4, "hpitch": 10.0},
			{"t": 0.95, "r": Vector3(-0.1, 1.24, 0.44), "rdir": fwd, "lean": 14.0, "hpitch": 16.0},
			{"t": 1.3, "r": Vector3(-0.1, 1.23, 0.45), "lean": 14.0, "rgrip": 0.15},
			{"t": 1.75, "rw": 1.0, "r": Vector3(-0.2, 1.2, 0.12), "lean": 0.0, "hpitch": 0.0},
			{"t": 2.2, "rw": 0.0, "r": rest_r, "rdir": down, "rn": Vector3(1, 0, 0)}]},
		# Xodimadan kartani olib, ko'z oldida qarash
		{"name": "O_TakeCard", "len": 3.0, "keys": [
			{"t": 0.0, "rw": 0.0, "r": rest_r, "rdir": down, "rn": Vector3(1, 0, 0), "lean": 0.0, "rgrip": 0.0},
			{"t": 0.6, "rw": 1.0, "r": Vector3(-0.1, 1.24, 0.44), "rdir": fwd, "rn": Vector3(0.2, -1, 0), "lean": 14.0, "hpitch": 16.0},
			{"t": 0.9, "rgrip": 0.5},
			{"t": 1.5, "r": Vector3(-0.08, 1.24, 0.27), "rdir": Vector3(0.6, 0.7, 0.2), "rn": Vector3(0, 0.2, -1), "lean": 2.0, "hpitch": 26.0},
			{"t": 2.4, "rw": 1.0, "r": Vector3(-0.08, 1.25, 0.26), "hpitch": 25.0, "hyaw": -4.0},
			{"t": 3.0, "rw": 0.0, "r": rest_r, "rdir": down, "rn": Vector3(1, 0, 0), "hpitch": 0.0, "lean": 0.0}]},
		# Bank kartasini terminalga tegizish
		{"name": "O_CardTap", "len": 2.0, "keys": [
			{"t": 0.0, "rw": 0.0, "r": rest_r, "rdir": down, "rn": Vector3(1, 0, 0), "rgrip": 0.5},
			{"t": 0.5, "rw": 1.0, "r": Vector3(-0.12, 1.3, 0.32), "rdir": Vector3(0.15, -0.7, 0.7), "rn": Vector3(0, -1, -0.3), "lean": 8.0, "hpitch": 22.0},
			{"t": 0.75, "r": Vector3(-0.12, 1.27, 0.34)},
			{"t": 1.2, "r": Vector3(-0.12, 1.27, 0.34)},
			{"t": 1.5, "rw": 1.0, "r": Vector3(-0.2, 1.2, 0.12), "lean": 0.0, "hpitch": 0.0},
			{"t": 2.0, "rw": 0.0, "r": rest_r, "rdir": down, "rn": Vector3(1, 0, 0)}]},
		# Barmoq izi: ko'rsatkich skanerga, bosib turish (oxirgi kadrda qoladi)
		{"name": "O_Finger", "len": 1.4, "rpoint": true, "keys": [
			{"t": 0.0, "rw": 0.0, "r": rest_r, "rdir": down, "rn": Vector3(1, 0, 0), "rgrip": 0.0, "lean": 0.0},
			{"t": 0.7, "rw": 1.0, "r": Vector3(-0.12, 1.36, 0.31), "rdir": Vector3(0.05, -0.85, 0.5), "rn": Vector3(0, -0.65, -0.75), "rgrip": 0.9, "lean": 12.0, "hpitch": 25.0, "hyaw": -6.0},
			{"t": 1.0, "r": Vector3(-0.12, 1.34, 0.33)},
			{"t": 1.4, "r": Vector3(-0.12, 1.335, 0.33), "lean": 12.0}]},
		# Planshetga stilus bilan imzo (takrorlanadi); chap qo'l planshetni ushlaydi
		{"name": "O_Sign", "len": 2.4, "loop": true, "keys": [
			{"t": 0.0, "rw": 1.0, "r": Vector3(-0.1, 1.29, 0.31), "rdir": Vector3(0.45, -0.5, 0.75), "rn": Vector3(0.4, -0.8, -0.3), "rgrip": 0.75, "lean": 14.0, "hpitch": 30.0,
				"lw": 1.0, "l": Vector3(0.12, 1.21, 0.33), "ldir": Vector3(-0.2, -0.1, 1), "ln": Vector3(-0.3, -1, 0), "lgrip": 0.25},
			{"t": 0.4, "r": Vector3(-0.05, 1.29, 0.33)},
			{"t": 0.7, "r": Vector3(-0.08, 1.285, 0.3)},
			{"t": 1.0, "r": Vector3(-0.01, 1.29, 0.32)},
			{"t": 1.3, "r": Vector3(0.02, 1.285, 0.31)},
			{"t": 1.7, "r": Vector3(-0.06, 1.295, 0.32), "hyaw": 3.0},
			{"t": 2.4, "r": Vector3(-0.1, 1.29, 0.31), "hyaw": 0.0}]},
		# Surat uchun tik turish: qo'llar yonda, iyak tekis, sekin nafas
		{"name": "O_PhotoPose", "len": 4.0, "loop": true, "keys": [
			{"t": 0.0, "hpitch": -3.0, "lean": -2.0, "rw": 1.0, "r": Vector3(-0.23, 0.88, 0.02), "rdir": Vector3(0, -1, 0.05), "rn": Vector3(1, 0, 0),
				"lw": 1.0, "l": Vector3(0.23, 0.88, 0.02), "ldir": Vector3(0, -1, 0.05), "ln": Vector3(-1, 0, 0)},
			{"t": 2.0, "hpitch": -2.0, "lean": -1.5},
			{"t": 4.0, "hpitch": -3.0, "lean": -2.0}]},
		# Navbat tablosiga qarab kutish (bosh tepaga, ba'zan soatga qarash)
		{"name": "O_WaitBoard", "len": 6.0, "loop": true, "base_off": 1.0, "keys": [
			{"t": 0.0, "hpitch": -14.0, "hyaw": 10.0, "lw": 0.0, "l": Vector3(0.04, 1.16, 0.28), "ldir": Vector3(-1, 0.15, 0.3), "ln": Vector3(0, -1, 0)},
			{"t": 2.0, "hpitch": -16.0, "hyaw": 14.0},
			{"t": 2.6, "lw": 0.0},
			{"t": 3.2, "hpitch": 22.0, "hyaw": 4.0, "lw": 1.0},
			{"t": 4.2, "hpitch": 24.0, "lw": 1.0},
			{"t": 5.0, "hpitch": -12.0, "hyaw": 10.0, "lw": 0.0},
			{"t": 6.0, "hpitch": -14.0, "hyaw": 10.0}]},
		# Chiptani olib qarash
		{"name": "O_TicketLook", "len": 2.6, "keys": [
			{"t": 0.0, "rw": 0.0, "r": Vector3(-0.15, 1.22, 0.34), "rdir": fwd, "rn": Vector3(0.2, -1, 0), "rgrip": 0.6},
			{"t": 0.4, "rw": 1.0, "lean": 6.0, "hpitch": 15.0},
			{"t": 1.1, "r": Vector3(-0.08, 1.24, 0.26), "rdir": Vector3(0.6, 0.7, 0.2), "rn": Vector3(0, 0.2, -1), "lean": 0.0, "hpitch": 26.0},
			{"t": 2.0, "rw": 1.0, "r": Vector3(-0.08, 1.24, 0.26), "hpitch": 25.0},
			{"t": 2.6, "rw": 0.0, "r": rest_r, "rdir": down, "rn": Vector3(1, 0, 0), "hpitch": 0.0}]},
	] + sit_clips() + greet_clips() + daily_clips() + work_clips() + shop_clips() + home_clips() + craft_clips() + life_clips() + car_clips() + yard_clips() + play_clips() + ride_clips() + drive_clips()

## Chordona: so'ri ustida oyoqlarni chalishtirib o'tirish. Odam ildizi so'ri yuzasida (y=0).
## Tos M_Sit dan 0.37 m past; stol klipidagi qo'l nishonlari ham shuncha pastga (xontaxta ~0.37 m).
const C_DROP := -0.37
func legs() -> Dictionary:
	return {"drop": C_DROP,
		"rf": Vector3(0.02, 0.05, 0.31), "rk": Vector3(-0.9, 0.1, 0.05), "rfd": Vector3(1, -0.3, -0.1),
		"lf": Vector3(-0.01, 0.07, 0.21), "lk": Vector3(0.9, 0.1, 0.05), "lfd": Vector3(-1, -0.3, -0.1)}

func chordona(c: Dictionary) -> Dictionary:
	var d := c.duplicate(true)
	d["name"] = c["name"] + "C"
	d["yoff"] = C_DROP
	d["keys"][0].merge(legs(), true)
	return d

## O'tirib bajariladigan klipler (asos M_Sit, kursi + stol 0.75 m), har biri chordona nusxasi bilan.
func sit_clips() -> Array:
	var lap_r := Vector3(-0.19, 0.6, 0.29)
	var lap_l := Vector3(0.21, 0.61, 0.25)
	var ldn := Vector3(0, -1, 0)
	var table_l := {"lw": 1.0, "l": Vector3(0.17, 0.79, 0.3), "ldir": Vector3(-0.3, -0.25, 1), "ln": ldn, "lgrip": 0.15}
	var eat := {"name": "O_EatSpoon", "len": 3.2, "loop": true, "base": "M_Sit", "keys": [
		({"t": 0.0, "rw": 1.0, "r": Vector3(-0.1, 0.84, 0.36), "rdir": Vector3(0.5, -0.5, 0.7), "rn": Vector3(0.3, -1, 0), "rgrip": 0.7, "hpitch": 22.0, "lean": 8.0} as Dictionary).merged(table_l),
		{"t": 0.5, "r": Vector3(-0.08, 0.81, 0.38), "rdir": Vector3(0.55, -0.6, 0.6)},
		{"t": 1.3, "r": Vector3(-0.07, 1.03, 0.22), "rdir": Vector3(0.5, 0.35, -0.2), "rn": Vector3(0.2, -0.3, 1), "hpitch": 4.0, "lean": 4.0},
		{"t": 1.6, "r": Vector3(-0.07, 1.04, 0.21), "hpitch": 2.0},
		{"t": 2.0, "r": Vector3(-0.1, 0.97, 0.27), "rdir": Vector3(0.5, 0.0, 0.5), "hpitch": 8.0},
		{"t": 3.2, "r": Vector3(-0.1, 0.84, 0.36), "rdir": Vector3(0.5, -0.5, 0.7), "rn": Vector3(0.3, -1, 0), "hpitch": 22.0, "lean": 8.0}]}
	var non := {"name": "O_NonSindir", "len": 3.4, "base": "M_Sit", "keys": [
		{"t": 0.0, "rw": 0.0, "lw": 0.0, "r": lap_r, "l": lap_l, "rdir": Vector3(0.3, -0.3, 1), "ldir": Vector3(-0.3, -0.3, 1), "rn": ldn, "ln": ldn, "hpitch": 10.0},
		{"t": 0.6, "rw": 1.0, "lw": 1.0, "r": Vector3(-0.08, 0.81, 0.33), "l": Vector3(0.08, 0.81, 0.33), "rdir": Vector3(0.6, -0.4, 0.8), "ldir": Vector3(-0.6, -0.4, 0.8), "rgrip": 0.55, "lgrip": 0.55, "hpitch": 24.0, "lean": 8.0},
		{"t": 1.0, "r": Vector3(-0.07, 0.86, 0.31), "l": Vector3(0.07, 0.86, 0.31)},
		{"t": 1.6, "r": Vector3(-0.15, 0.88, 0.29), "l": Vector3(0.15, 0.88, 0.29), "rdir": Vector3(0.1, 0.1, 1), "ldir": Vector3(-0.1, 0.1, 1), "rn": Vector3(0.7, -0.7, 0), "ln": Vector3(-0.7, -0.7, 0)},
		{"t": 2.3, "r": Vector3(-0.16, 0.81, 0.33), "l": Vector3(0.16, 0.81, 0.33), "rdir": Vector3(0.3, -0.4, 1), "ldir": Vector3(-0.3, -0.4, 1), "rn": ldn, "ln": ldn, "rw": 1.0, "lw": 1.0, "rgrip": 0.4, "lgrip": 0.4},
		{"t": 3.4, "rw": 0.0, "lw": 0.0, "r": lap_r, "l": lap_l, "rgrip": 0.0, "lgrip": 0.0, "hpitch": 8.0, "lean": 0.0}]}
	var choy := {"name": "O_Choy", "len": 7.0, "loop": true, "base": "M_Sit", "keys": [
		({"t": 0.0, "rw": 1.0, "r": Vector3(-0.13, 0.82, 0.31), "rdir": Vector3(0.2, -0.1, 1), "rn": Vector3(1, -0.2, 0), "rgrip": 0.45, "hpitch": 10.0} as Dictionary).merged(table_l),
		{"t": 1.0, "r": Vector3(-0.13, 0.82, 0.31)},
		{"t": 2.0, "r": Vector3(-0.07, 1.0, 0.2), "rdir": Vector3(0.45, 0.2, 0.6), "rn": Vector3(0.6, -0.6, -0.2), "hpitch": -6.0},
		{"t": 2.9, "r": Vector3(-0.06, 1.02, 0.19), "rdir": Vector3(0.45, 0.45, 0.45), "hpitch": -12.0},
		{"t": 3.8, "r": Vector3(-0.13, 0.82, 0.31), "rdir": Vector3(0.2, -0.1, 1), "rn": Vector3(1, -0.2, 0), "hpitch": 8.0},
		{"t": 5.5, "hyaw": 12.0, "hpitch": 2.0},
		{"t": 7.0, "r": Vector3(-0.13, 0.82, 0.31), "hyaw": 0.0, "hpitch": 10.0}]}
	# Duo (fotiha): kaftlar ochiq tepaga, keyin "Omin" bilan yuzga surtish
	var fot := {"name": "O_Fotiha", "len": 7.0, "base": "M_Sit", "keys": [
		{"t": 0.0, "rw": 0.0, "lw": 0.0, "r": lap_r, "l": lap_l, "rdir": Vector3(0.2, 0.5, 1), "ldir": Vector3(-0.2, 0.5, 1), "rn": Vector3(0.1, 1, -0.5), "ln": Vector3(-0.1, 1, -0.5), "bow": 0.0},
		{"t": 0.8, "rw": 1.0, "lw": 1.0, "r": Vector3(-0.08, 0.86, 0.27), "l": Vector3(0.08, 0.86, 0.27), "bow": 10.0},
		{"t": 4.0, "r": Vector3(-0.08, 0.87, 0.27), "l": Vector3(0.08, 0.87, 0.27), "bow": 12.0},
		{"t": 4.9, "r": Vector3(-0.065, 1.07, 0.17), "l": Vector3(0.065, 1.07, 0.17), "rdir": Vector3(0.05, 1, 0.1), "ldir": Vector3(-0.05, 1, 0.1), "rn": Vector3(0, 0, -1), "ln": Vector3(0, 0, -1), "bow": 2.0},
		{"t": 5.7, "r": Vector3(-0.09, 0.93, 0.17), "l": Vector3(0.09, 0.93, 0.17), "rw": 1.0, "lw": 1.0, "bow": 0.0},
		{"t": 7.0, "rw": 0.0, "lw": 0.0, "r": lap_r, "l": lap_l, "rdir": Vector3(0.3, -0.3, 1), "ldir": Vector3(-0.3, -0.3, 1), "rn": ldn, "ln": ldn}]}
	# Chordona dam olish: kaftlar tizzada, bosh atrofga qaraydi
	var rest := {"name": "O_Chordona", "len": 8.0, "loop": true, "base": "M_Sit", "keys": [
		({"t": 0.0, "rw": 1.0, "lw": 1.0, "r": Vector3(-0.29, 0.22, 0.2), "l": Vector3(0.29, 0.22, 0.2), "rdir": Vector3(-0.2, -0.6, 1), "ldir": Vector3(0.2, -0.6, 1), "rn": ldn, "ln": ldn,
			"rpole": Vector3(-0.8, 0.45, -0.3), "lpole": Vector3(0.8, 0.45, -0.3), "rgrip": 0.2, "lgrip": 0.2, "lean": 4.0} as Dictionary).merged(legs()),
		{"t": 2.5, "hyaw": 18.0, "hpitch": 3.0},
		{"t": 4.0, "hyaw": 18.0},
		{"t": 6.0, "hyaw": -10.0, "hpitch": 0.0},
		{"t": 8.0, "hyaw": 0.0}]}
	# Choy quyish: o'ng qo'lda choynak, chap qo'lda piyola; uch marta quyib, choynakka qaytarish odati
	var quy := {"name": "O_ChoyQuy", "len": 6.6, "base": "M_Sit", "keys": [
		{"t": 0.0, "rw": 1.0, "r": Vector3(-0.15, 0.83, 0.33), "rdir": Vector3(0.3, 0.0, 1), "rn": Vector3(1, -0.1, 0), "rgrip": 0.75, "hpitch": 18.0,
			"lw": 1.0, "l": Vector3(0.05, 0.82, 0.36), "ldir": Vector3(-0.7, 0.1, 0.7), "ln": Vector3(0, 1, 0), "lgrip": 0.45},
		{"t": 0.8, "r": Vector3(-0.1, 0.93, 0.36), "rdir": Vector3(0.6, 0.0, 0.8), "lean": 6.0, "hpitch": 22.0},
		{"t": 1.4, "rdir": Vector3(0.95, -0.35, 0.4), "rn": Vector3(0.4, 0.3, -0.8)},
		{"t": 2.0, "rdir": Vector3(0.6, 0.0, 0.8), "rn": Vector3(1, -0.1, 0)},
		{"t": 2.6, "rdir": Vector3(0.95, -0.35, 0.4), "rn": Vector3(0.4, 0.3, -0.8)},
		{"t": 3.2, "rdir": Vector3(0.6, 0.0, 0.8), "rn": Vector3(1, -0.1, 0)},
		{"t": 3.8, "rdir": Vector3(0.95, -0.35, 0.4), "rn": Vector3(0.4, 0.3, -0.8)},
		{"t": 4.6, "r": Vector3(-0.15, 0.83, 0.33), "rdir": Vector3(0.3, 0.0, 1), "rn": Vector3(1, -0.1, 0), "lean": 2.0},
		{"t": 5.4, "l": Vector3(0.0, 0.88, 0.34), "ldir": Vector3(-0.8, 0.2, 0.5), "rw": 1.0, "lw": 1.0, "hpitch": 12.0},
		{"t": 6.6, "rw": 0.0, "lw": 0.0, "r": lap_r, "l": lap_l, "rdir": Vector3(0.3, -0.3, 1), "ldir": Vector3(-0.3, -0.3, 1), "rn": ldn, "ln": ldn, "rgrip": 0.0, "lgrip": 0.0, "lean": 0.0}]}
	return [rest, quy, chordona(quy), eat, chordona(eat), non, chordona(non), choy, chordona(choy), fot, chordona(fot)]

## Salomlashish va bozor ishoralari (tik turib, asos M_Idle).
func greet_clips() -> Array:
	var rest_r := Vector3(-0.22, 0.95, 0.06)
	var rest_l := Vector3(0.22, 0.95, 0.06)
	var down := Vector3(0, -1, 0.1)
	var chest_l := {"lw": 1.0, "l": Vector3(0.1, 1.25, 0.15), "ldir": Vector3(-0.8, 0.55, 0.05), "ln": Vector3(0, 0, -1), "lgrip": 0.1}
	return [
		# Keksaga salom: qo'l ko'ksida, chuqurroq va sekinroq ta'zim
		{"name": "O_SalomKeksa", "len": 3.4, "keys": [
			{"t": 0.0, "rw": 0.0, "r": rest_r, "rdir": down, "rn": Vector3(1, 0, 0), "bow": 0.0, "lean": 0.0},
			{"t": 0.6, "rw": 1.0, "r": Vector3(-0.12, 1.25, 0.15), "rdir": Vector3(0.8, 0.55, 0.05), "rn": Vector3(0, 0, -1), "rgrip": 0.1},
			{"t": 1.0, "bow": 0.0, "lean": 0.0},
			{"t": 1.7, "bow": 22.0, "lean": 14.0},
			{"t": 2.4, "bow": 8.0, "lean": 4.0, "rw": 1.0},
			{"t": 3.4, "rw": 0.0, "bow": 0.0, "lean": 0.0, "r": rest_r, "rdir": down, "rn": Vector3(1, 0, 0)}]},
		# Qo'l berib ko'rishish: o'ng qo'l oldinga, chap qo'l ko'ksida, ikki marta silkitish
		{"name": "O_QolBerish", "len": 3.0, "keys": [
			({"t": 0.0, "rw": 0.0, "r": rest_r, "rdir": down, "rn": Vector3(1, 0, 0), "lw": 0.0} as Dictionary),
			({"t": 0.6, "rw": 1.0, "r": Vector3(-0.1, 1.12, 0.36), "rdir": Vector3(0.25, -0.1, 1), "rn": Vector3(1, 0, 0), "rgrip": 0.55, "bow": 8.0, "lean": 5.0} as Dictionary).merged(chest_l),
			{"t": 1.0, "r": Vector3(-0.1, 1.08, 0.37)},
			{"t": 1.3, "r": Vector3(-0.1, 1.14, 0.36)},
			{"t": 1.6, "r": Vector3(-0.1, 1.08, 0.37)},
			{"t": 2.1, "r": Vector3(-0.1, 1.12, 0.36), "rw": 1.0, "lw": 1.0, "bow": 4.0},
			{"t": 3.0, "rw": 0.0, "lw": 0.0, "r": rest_r, "l": rest_l, "rdir": down, "ldir": down, "rn": Vector3(1, 0, 0), "ln": Vector3(-1, 0, 0), "bow": 0.0, "lean": 0.0, "rgrip": 0.0, "lgrip": 0.0}]},
		# Sotuvchi chaqirig'i: kaft tepaga, barmoqlar "keling" deb bukiladi (takrorlanadi)
		{"name": "O_Chaqir", "len": 1.6, "loop": true, "keys": [
			{"t": 0.0, "rw": 1.0, "r": Vector3(-0.2, 1.18, 0.3), "rdir": Vector3(0.1, 0.25, 1), "rn": Vector3(0, 1, 0), "rgrip": 0.0, "hyaw": -6.0},
			{"t": 0.4, "r": Vector3(-0.19, 1.2, 0.26), "rgrip": 0.75},
			{"t": 0.8, "r": Vector3(-0.2, 1.18, 0.3), "rgrip": 0.0},
			{"t": 1.2, "r": Vector3(-0.19, 1.2, 0.26), "rgrip": 0.75, "hyaw": 6.0},
			{"t": 1.6, "r": Vector3(-0.2, 1.18, 0.3), "rgrip": 0.0, "hyaw": -6.0}]},
		# "Yo'q" ishorasi: kaft oldinga, qo'l chapga-o'ngga, bosh chayqaladi
		{"name": "O_Yoq", "len": 1.8, "keys": [
			{"t": 0.0, "rw": 0.0, "r": rest_r, "rdir": down, "rn": Vector3(1, 0, 0)},
			{"t": 0.4, "rw": 1.0, "r": Vector3(-0.16, 1.32, 0.3), "rdir": Vector3(0, 1, 0.15), "rn": Vector3(0, 0, 1), "hyaw": 0.0},
			{"t": 0.65, "r": Vector3(-0.24, 1.32, 0.3), "hyaw": 12.0},
			{"t": 0.9, "r": Vector3(-0.08, 1.32, 0.3), "hyaw": -12.0},
			{"t": 1.15, "r": Vector3(-0.22, 1.32, 0.3), "hyaw": 8.0, "rw": 1.0},
			{"t": 1.8, "rw": 0.0, "r": rest_r, "rdir": down, "rn": Vector3(1, 0, 0), "hyaw": 0.0}]},
		# Savdolashish: ikki kaft ochiq tepaga ("nega bunaqa qimmat?"), yelka qisish
		{"name": "O_Savdo", "len": 2.6, "keys": [
			{"t": 0.0, "rw": 0.0, "lw": 0.0, "r": rest_r, "l": rest_l, "rdir": down, "ldir": down, "rn": Vector3(1, 0, 0), "ln": Vector3(-1, 0, 0)},
			{"t": 0.6, "rw": 1.0, "lw": 1.0, "r": Vector3(-0.26, 1.1, 0.28), "l": Vector3(0.26, 1.1, 0.28), "rdir": Vector3(-0.3, 0.1, 1), "ldir": Vector3(0.3, 0.1, 1),
				"rn": Vector3(0, 1, 0), "ln": Vector3(0, 1, 0), "lean": -3.0, "hpitch": -4.0, "hyaw": 6.0},
			{"t": 1.5, "r": Vector3(-0.28, 1.13, 0.27), "l": Vector3(0.28, 1.13, 0.27), "rw": 1.0, "lw": 1.0, "hyaw": -4.0},
			{"t": 2.6, "rw": 0.0, "lw": 0.0, "r": rest_r, "l": rest_l, "rdir": down, "ldir": down, "rn": Vector3(1, 0, 0), "ln": Vector3(-1, 0, 0), "lean": 0.0, "hpitch": 0.0, "hyaw": 0.0}]},
	]

## Kundalik holatlar: sovuqda qo'l ishqalash, issiqda peshona artish, kitob o'qish (tik va o'tirib).
func daily_clips() -> Array:
	var rest_r := Vector3(-0.22, 0.95, 0.06)
	var rest_l := Vector3(0.22, 0.95, 0.06)
	var down := Vector3(0, -1, 0.1)
	var book := {"rw": 1.0, "lw": 1.0, "r": Vector3(-0.1, 1.17, 0.3), "l": Vector3(0.1, 1.17, 0.3),
		"rdir": Vector3(0.5, 0.25, 0.8), "ldir": Vector3(-0.5, 0.25, 0.8), "rn": Vector3(0.6, 0.8, -0.1), "ln": Vector3(-0.6, 0.8, -0.1),
		"rgrip": 0.3, "lgrip": 0.3, "hpitch": 26.0, "hyaw": 0.0}
	var umb := {"rw": 1.0, "r": Vector3(-0.13, 1.12, 0.2), "rdir": Vector3(0.25, 0.1, 1.0), "rn": Vector3(1, 0, 0), "rgrip": 1.0, "hyaw": 0.0, "hpitch": 0.0}
	var kit_sit := {"rw": 1.0, "lw": 1.0, "r": Vector3(-0.1, 0.8, 0.32), "l": Vector3(0.1, 0.8, 0.32),
		"rdir": Vector3(0.5, 0.25, 0.8), "ldir": Vector3(-0.5, 0.25, 0.8), "rn": Vector3(0.6, 0.8, -0.1), "ln": Vector3(-0.6, 0.8, -0.1),
		"rgrip": 0.3, "lgrip": 0.3, "hpitch": 30.0, "lean": 6.0, "hyaw": 0.0}
	return [
		# Sovuqda: kaftlarni ishqalash, keyin og'izga yaqinlashtirib puflash (takrorlanadi)
		{"name": "O_QolIshqa", "len": 4.0, "loop": true, "keys": [
			{"t": 0.0, "rw": 1.0, "lw": 1.0, "r": Vector3(-0.04, 1.14, 0.26), "l": Vector3(0.04, 1.12, 0.26), "rdir": Vector3(0.3, 0.6, 0.7), "ldir": Vector3(-0.3, 0.6, 0.7),
				"rn": Vector3(1, 0, 0), "ln": Vector3(-1, 0, 0), "hpitch": 12.0, "lean": 4.0},
			{"t": 0.3, "r": Vector3(-0.04, 1.11, 0.29), "l": Vector3(0.04, 1.15, 0.24)},
			{"t": 0.6, "r": Vector3(-0.04, 1.15, 0.25), "l": Vector3(0.04, 1.11, 0.28)},
			{"t": 0.9, "r": Vector3(-0.04, 1.11, 0.29), "l": Vector3(0.04, 1.15, 0.24)},
			{"t": 1.2, "r": Vector3(-0.04, 1.15, 0.25), "l": Vector3(0.04, 1.11, 0.28)},
			{"t": 1.5, "r": Vector3(-0.04, 1.11, 0.29), "l": Vector3(0.04, 1.15, 0.24)},
			{"t": 2.0, "r": Vector3(-0.045, 1.36, 0.2), "l": Vector3(0.045, 1.36, 0.2), "rdir": Vector3(0.2, 0.9, 0.3), "ldir": Vector3(-0.2, 0.9, 0.3), "hpitch": 4.0},
			{"t": 2.8, "r": Vector3(-0.045, 1.36, 0.2), "l": Vector3(0.045, 1.36, 0.2)},
			{"t": 3.4, "r": Vector3(-0.04, 1.14, 0.26), "l": Vector3(0.04, 1.12, 0.26), "rdir": Vector3(0.3, 0.6, 0.7), "ldir": Vector3(-0.3, 0.6, 0.7), "hpitch": 12.0},
			{"t": 4.0, "r": Vector3(-0.04, 1.14, 0.26), "l": Vector3(0.04, 1.12, 0.26)}]},
		# Issiqda: kaft orqasi bilan peshonani artish va qo'lni silkitish
		{"name": "O_PeshonaArt", "len": 2.6, "keys": [
			{"t": 0.0, "rw": 0.0, "r": rest_r, "rdir": down, "rn": Vector3(1, 0, 0), "hpitch": 0.0},
			{"t": 0.6, "rw": 1.0, "r": Vector3(-0.1, 1.53, 0.17), "rdir": Vector3(1, 0.15, -0.1), "rn": Vector3(0, 0, 1), "hpitch": -8.0},
			{"t": 1.1, "r": Vector3(0.04, 1.54, 0.15), "hpitch": -6.0},
			{"t": 1.5, "r": Vector3(-0.22, 1.12, 0.2), "rdir": Vector3(0, -1, 0.3), "rn": Vector3(1, 0, 0), "hpitch": 0.0},
			{"t": 1.75, "r": Vector3(-0.26, 1.1, 0.2)},
			{"t": 2.0, "r": Vector3(-0.2, 1.08, 0.2), "rw": 1.0},
			{"t": 2.6, "rw": 0.0, "r": rest_r, "rdir": down, "rn": Vector3(1, 0, 0)}]},
		# Kitob o'qish (tik): ikki qo'lda kitob, ko'z qatorlar bo'ylab, sahifa varaqlash
		{"name": "O_Kitob", "len": 8.0, "loop": true, "keys": [
			({"t": 0.0} as Dictionary).merged(book),
			{"t": 2.0, "hyaw": -5.0},
			{"t": 4.0, "hyaw": 5.0, "r": Vector3(-0.1, 1.17, 0.3)},
			{"t": 4.6, "r": Vector3(0.05, 1.2, 0.31), "rdir": Vector3(0.6, 0.4, 0.7), "rn": Vector3(0.7, 0.3, -0.6)},
			{"t": 5.2, "r": Vector3(-0.1, 1.17, 0.3), "rdir": Vector3(0.5, 0.25, 0.8), "rn": Vector3(0.6, 0.8, -0.1), "hyaw": -5.0},
			{"t": 8.0, "hyaw": 0.0, "r": Vector3(-0.1, 1.17, 0.3)}]},
		# Kitob o'qish (o'tirib: bekat, skameyka)
		{"name": "O_KitobSit", "len": 8.0, "loop": true, "base": "M_Sit", "keys": [
			({"t": 0.0} as Dictionary).merged(kit_sit),
			{"t": 2.0, "hyaw": -5.0},
			{"t": 4.0, "hyaw": 5.0, "r": Vector3(-0.1, 0.8, 0.32)},
			{"t": 4.6, "r": Vector3(0.05, 0.83, 0.33), "rdir": Vector3(0.6, 0.4, 0.7), "rn": Vector3(0.7, 0.3, -0.6)},
			{"t": 5.2, "r": Vector3(-0.1, 0.8, 0.32), "rdir": Vector3(0.5, 0.25, 0.8), "rn": Vector3(0.6, 0.8, -0.1), "hyaw": -5.0},
			{"t": 8.0, "hyaw": 0.0, "r": Vector3(-0.1, 0.8, 0.32)}]},
		# Soyabon (yomg'irda): o'ng qo'l musht, dasta ko'krak oldida tik; yurish M_BagWalk asosida
		{"name": "O_SoyabonWalk", "len": 1.2666667, "loop": true, "base": "M_BagWalk", "keys": [
			({"t": 0.0} as Dictionary).merged(umb)]},
		{"name": "O_SoyabonTur", "len": 6.0, "loop": true, "keys": [
			({"t": 0.0} as Dictionary).merged(umb),
			{"t": 3.0, "hyaw": 12.0, "hpitch": -6.0},
			{"t": 6.0, "hyaw": 0.0, "hpitch": 0.0}]},
		# Sartarosh: chap qo'lda taroq sochni ko'taradi, o'ng qo'l qaychi bilan qirqadi (barmoqlar ochilib-yopiladi)
		{"name": "O_Qaychi", "len": 2.4, "loop": true, "keys": [
			{"t": 0.0, "rw": 1.0, "lw": 1.0, "r": Vector3(-0.06, 1.3, 0.42), "rdir": Vector3(0.3, 0.2, 1), "rn": Vector3(0, -1, 0), "rgrip": 0.45,
				"l": Vector3(0.1, 1.34, 0.44), "ldir": Vector3(-0.3, 0.3, 1), "ln": Vector3(0, -1, 0), "lgrip": 0.4, "lean": 16.0, "hpitch": 20.0, "hyaw": 0.0},
			{"t": 0.25, "rgrip": 0.9, "r": Vector3(-0.04, 1.31, 0.44)},
			{"t": 0.5, "rgrip": 0.45},
			{"t": 0.75, "rgrip": 0.9, "r": Vector3(-0.01, 1.33, 0.45)},
			{"t": 1.0, "rgrip": 0.45},
			{"t": 1.3, "l": Vector3(0.13, 1.37, 0.41), "hyaw": -7.0, "r": Vector3(-0.08, 1.29, 0.43)},
			{"t": 1.55, "rgrip": 0.9},
			{"t": 1.8, "rgrip": 0.45, "r": Vector3(-0.05, 1.28, 0.44)},
			{"t": 2.05, "rgrip": 0.9},
			{"t": 2.4, "rgrip": 0.45, "r": Vector3(-0.06, 1.3, 0.42), "l": Vector3(0.1, 1.34, 0.44), "hyaw": 0.0}]},
	]

## Ish harakatlari (ANI 1193, 1195, 1196, 1215): muhr bosish, tarozi, ziravor, osh aralashtirish.
func work_clips() -> Array:
	var ldn := Vector3(-0.3, -1, 0)
	var paper_l := {"lw": 1.0, "l": Vector3(0.17, 0.8, 0.36), "ldir": Vector3(-0.3, -0.25, 1), "ln": ldn, "lgrip": 0.15}
	var fist := {"rdir": Vector3(0.25, 0.1, 1.0), "rn": Vector3(1, 0, 0), "rgrip": 1.0}
	var stall_l := {"lw": 1.0, "l": Vector3(0.16, 1.0, 0.3), "ldir": Vector3(-0.3, -0.3, 1), "ln": ldn, "lgrip": 0.2}
	return [
		# Xodim hujjatga muhr bosadi: avval yostiqchaga, keyin qog'ozga ikki marta (stol 0.75)
		{"name": "O_Muhr", "len": 3.4, "base": "M_Sit", "keys": [
			({"t": 0.0, "rw": 1.0, "r": Vector3(-0.26, 0.95, 0.34), "hpitch": 24.0, "lean": 8.0} as Dictionary).merged(fist).merged(paper_l),
			{"t": 0.5, "r": Vector3(-0.27, 0.885, 0.38)},
			{"t": 0.7, "r": Vector3(-0.27, 0.885, 0.38)},
			{"t": 1.2, "r": Vector3(-0.06, 1.0, 0.4)},
			{"t": 1.45, "r": Vector3(-0.05, 0.885, 0.42), "hpitch": 28.0},
			{"t": 1.65, "r": Vector3(-0.05, 0.885, 0.42)},
			{"t": 1.95, "r": Vector3(-0.05, 0.97, 0.41)},
			{"t": 2.2, "r": Vector3(-0.05, 0.885, 0.42)},
			{"t": 2.4, "r": Vector3(-0.05, 0.885, 0.42)},
			{"t": 3.0, "r": Vector3(-0.24, 0.95, 0.34), "hpitch": 20.0},
			{"t": 3.4, "rw": 1.0, "r": Vector3(-0.26, 0.95, 0.34), "hpitch": 24.0}]},
		# Sotuvchi tarozida tortadi: narsani pallaga qo'yadi, ko'rsatkichga qaraydi, qo'shib-olib tenglaydi (rasta 0.85)
		{"name": "O_Tarozi", "len": 4.6, "loop": true, "keys": [
			{"t": 0.0, "rw": 1.0, "lw": 1.0, "r": Vector3(-0.20, 1.03, 0.21), "rdir": Vector3(0.3, -0.5, 1), "rn": Vector3(0.3, -1, 0), "rgrip": 0.5,
				"l": Vector3(0.20, 1.03, 0.21), "ldir": Vector3(-0.3, -0.5, 1), "ln": ldn, "lgrip": 0.5, "hpitch": 22.0, "lean": 8.0, "hyaw": 0.0},
			{"t": 0.8, "l": Vector3(0.08, 1.01, 0.37), "r": Vector3(-0.08, 1.01, 0.37), "lean": 14.0},
			{"t": 1.2, "l": Vector3(0.09, 1.03, 0.35), "r": Vector3(-0.09, 1.03, 0.35)},
			{"t": 1.8, "l": Vector3(0.20, 1.03, 0.21), "r": Vector3(-0.22, 1.03, 0.21), "lean": 8.0, "hyaw": 10.0, "hpitch": 28.0},
			{"t": 2.6, "r": Vector3(-0.30, 1.01, 0.29), "hyaw": -10.0},
			{"t": 3.1, "r": Vector3(-0.07, 1.04, 0.36), "rgrip": 0.8, "hyaw": 6.0},
			{"t": 3.6, "r": Vector3(-0.20, 1.03, 0.21), "rgrip": 0.5, "hyaw": 10.0, "hpitch": 26.0},
			{"t": 4.6, "r": Vector3(-0.20, 1.03, 0.21), "l": Vector3(0.20, 1.03, 0.21), "hyaw": 0.0, "hpitch": 22.0}]},
		# Ziravorni qoshiqda paketga soladi: chap qo'lda ochiq paket, o'ng qo'l tovoqdan oladi
		{"name": "O_Ziravor", "len": 3.6, "loop": true, "keys": [
			({"t": 0.0, "rw": 1.0, "r": Vector3(-0.16, 1.00, 0.37), "rdir": Vector3(0.4, -0.6, 0.8), "rn": Vector3(0.3, -1, 0), "rgrip": 0.8, "hpitch": 26.0, "lean": 12.0} as Dictionary).merged(stall_l),
			{"t": 0.6, "r": Vector3(-0.14, 0.98, 0.41)},
			{"t": 1.0, "r": Vector3(-0.12, 1.03, 0.38), "rdir": Vector3(0.5, -0.2, 0.8)},
			{"t": 1.8, "r": Vector3(0.06, 1.10, 0.31), "rdir": Vector3(0.7, -0.1, 0.6), "hyaw": 8.0},
			{"t": 2.3, "r": Vector3(0.07, 1.10, 0.31), "rdir": Vector3(0.8, -0.6, 0.2), "rn": Vector3(0.2, -0.4, -0.9)},
			{"t": 2.6, "r": Vector3(0.06, 1.10, 0.31), "rdir": Vector3(0.8, -0.6, 0.2)},
			{"t": 3.6, "r": Vector3(-0.16, 1.00, 0.37), "rdir": Vector3(0.4, -0.6, 0.8), "rn": Vector3(0.3, -1, 0), "hyaw": 0.0}]},
		# Oshpaz katta kapgir bilan qozonda osh aralashtiradi: o'ng qo'l dastada, aylana harakat
		{"name": "O_OshKapgir", "len": 3.2, "loop": true, "keys": [
			({"t": 0.0, "rw": 1.0, "r": Vector3(0.00, 1.12, 0.30), "lw": 0.0,
				"hpitch": 30.0, "lean": 20.0, "twist": 0.0} as Dictionary).merged(fist),
			{"t": 0.8, "r": Vector3(0.07, 1.10, 0.35), "lean": 20.0, "twist": 6.0},
			{"t": 1.6, "r": Vector3(0.02, 1.08, 0.38), "lean": 22.0, "twist": 0.0},
			{"t": 2.4, "r": Vector3(-0.07, 1.10, 0.34), "lean": 20.0, "twist": -6.0},
			{"t": 3.2, "r": Vector3(0.00, 1.12, 0.30), "lean": 20.0, "twist": 0.0}]},
	]

## Do'kon va transport (ANI 1145, 1151, 1152): javondan olish, kassaga qo'yish, tutqich, eskalator.
func shop_clips() -> Array:
	var rest_r := Vector3(-0.22, 0.95, 0.06)
	var down := Vector3(0, -1, 0.1)
	var basket_l := {"lw": 1.0, "l": Vector3(0.24, 0.86, 0.06), "ldir": Vector3(0, -0.2, 1), "ln": Vector3(1, 0, 0), "lgrip": 1.0}
	return [
		# Javondan olish: yuqori tokchaga qo'l cho'zadi, oladi, yorlig'iga qaraydi, chap qo'ldagi savatga soladi
		{"name": "O_JavonOl", "len": 4.4, "keys": [
			({"t": 0.0, "rw": 0.0, "r": rest_r, "rdir": down, "rn": Vector3(1, 0, 0), "rgrip": 0.2, "hpitch": 0.0} as Dictionary).merged(basket_l),
			{"t": 0.7, "rw": 1.0, "r": Vector3(-0.14, 1.48, 0.42), "rdir": Vector3(0.1, 0.1, 1), "rn": Vector3(1, 0, 0), "rgrip": 0.2, "hpitch": -14.0},
			{"t": 1.0, "r": Vector3(-0.14, 1.5, 0.46), "rgrip": 0.8},
			{"t": 1.6, "r": Vector3(-0.1, 1.2, 0.3), "rdir": Vector3(0.3, 0.3, 1), "rn": Vector3(0.6, 0.3, -0.6), "hpitch": 24.0},
			{"t": 2.4, "r": Vector3(-0.08, 1.21, 0.31), "hyaw": 6.0},
			{"t": 3.1, "r": Vector3(0.12, 0.98, 0.16), "rdir": Vector3(0.3, -0.8, 0.4), "rn": Vector3(0.2, 0, -1), "hpitch": 30.0, "hyaw": 18.0},
			{"t": 3.5, "r": Vector3(0.14, 0.95, 0.14), "rgrip": 0.2},
			{"t": 4.4, "rw": 0.0, "r": rest_r, "rdir": down, "rn": Vector3(1, 0, 0), "hpitch": 0.0, "hyaw": 0.0}]},
		# Kassaga qo'yish: savatdan oladi, peshtaxtaga (0.9) qo'yadi
		{"name": "O_KassagaQoy", "len": 3.6, "keys": [
			({"t": 0.0, "rw": 0.0, "r": rest_r, "rdir": down, "rn": Vector3(1, 0, 0), "rgrip": 0.2, "hpitch": 10.0} as Dictionary).merged(basket_l),
			{"t": 0.6, "rw": 1.0, "r": Vector3(0.14, 0.96, 0.14), "rdir": Vector3(0.3, -0.8, 0.4), "rn": Vector3(0.2, 0, -1), "hpitch": 30.0, "hyaw": 18.0},
			{"t": 0.9, "r": Vector3(0.13, 0.98, 0.15), "rgrip": 0.8},
			{"t": 1.6, "r": Vector3(-0.08, 1.0, 0.42), "rdir": Vector3(0.2, -0.4, 1), "rn": Vector3(0.2, -1, 0), "hpitch": 26.0, "hyaw": 0.0, "lean": 10.0},
			{"t": 2.0, "r": Vector3(-0.06, 0.98, 0.44), "rgrip": 0.2},
			{"t": 2.6, "r": Vector3(-0.16, 1.0, 0.3), "lean": 4.0, "hpitch": 10.0},
			{"t": 3.6, "rw": 0.0, "r": rest_r, "rdir": down, "rn": Vector3(1, 0, 0), "lean": 0.0, "hpitch": 0.0}]},
		# Avtobusda tepadagi tutqichni ushlab turish: o'ng qo'l tepada, tana tebranadi, derazaga qaraydi
		{"name": "O_Tutqich", "len": 6.0, "loop": true, "keys": [
			{"t": 0.0, "rw": 1.0, "r": Vector3(-0.14, 1.84, 0.12), "rdir": Vector3(0, 1, 0.15), "rn": Vector3(0, 0, 1), "rgrip": 1.0, "lean": 0.0, "hyaw": -20.0, "twist": 0.0},
			{"t": 1.5, "lean": 3.0, "twist": 4.0, "hyaw": -26.0},
			{"t": 3.0, "lean": -2.0, "twist": -3.0, "hyaw": -14.0, "hpitch": 4.0},
			{"t": 4.5, "lean": 2.0, "twist": 2.0, "hyaw": 10.0, "hpitch": 0.0},
			{"t": 6.0, "rw": 1.0, "r": Vector3(-0.14, 1.84, 0.12), "lean": 0.0, "twist": 0.0, "hyaw": -20.0}]},
		# Eskalatorda turish: o'ng qo'l tutqichda (yonda, 0.95), atrofga qaraydi
		{"name": "O_Eskalator", "len": 7.0, "loop": true, "keys": [
			{"t": 0.0, "rw": 1.0, "r": Vector3(-0.32, 0.98, 0.16), "rdir": Vector3(-0.1, -0.2, 1), "rn": Vector3(0, -1, 0), "rgrip": 0.7, "hyaw": 0.0, "hpitch": -4.0},
			{"t": 2.0, "hyaw": -22.0},
			{"t": 3.5, "hyaw": -22.0, "hpitch": 6.0},
			{"t": 5.0, "hyaw": 12.0, "hpitch": -2.0},
			{"t": 7.0, "rw": 1.0, "r": Vector3(-0.32, 0.98, 0.16), "hyaw": 0.0, "hpitch": -4.0}]},
	]

## Uy ishlari (ANI 1157, 1159, 1160, 1161): kesish, supurish, kir yoyish, yuz yuvish.
func home_clips() -> Array:
	var fist := {"rdir": Vector3(0.25, 0.1, 1.0), "rn": Vector3(1, 0, 0), "rgrip": 1.0}
	var ldn := Vector3(-0.3, -1, 0)
	return [
		# Oshxonada pichoqda kesish: chap qo'l sabzini ushlaydi va asta suriladi, o'ng qo'l tez-tez to'g'raydi (stol 0.9)
		{"name": "O_Kesish", "len": 2.0, "loop": true, "keys": [
			({"t": 0.0, "rw": 1.0, "r": Vector3(-0.13, 1.03, 0.36), "lw": 1.0, "l": Vector3(0.07, 0.97, 0.38), "ldir": Vector3(-0.6, -0.4, 0.7), "ln": ldn, "lgrip": 0.35,
				"hpitch": 32.0, "lean": 14.0} as Dictionary).merged(fist),
			{"t": 0.25, "r": Vector3(-0.12, 0.97, 0.38)},
			{"t": 0.5, "r": Vector3(-0.12, 1.03, 0.37)},
			{"t": 0.75, "r": Vector3(-0.11, 0.97, 0.39)},
			{"t": 1.0, "r": Vector3(-0.11, 1.03, 0.38), "l": Vector3(0.08, 0.97, 0.39)},
			{"t": 1.25, "r": Vector3(-0.1, 0.97, 0.4)},
			{"t": 1.5, "r": Vector3(-0.1, 1.03, 0.39)},
			{"t": 1.75, "r": Vector3(-0.11, 0.97, 0.38)},
			{"t": 2.0, "rw": 1.0, "r": Vector3(-0.13, 1.03, 0.36), "l": Vector3(0.07, 0.97, 0.38)}]},
		# Supurgi bilan supurish: chap qo'l dastaning tepasida, o'ng qo'l pastroqda, o'ngdan chapga siltab
		{"name": "O_Supur", "len": 1.8, "loop": true, "keys": [
			({"t": 0.0, "rw": 1.0, "r": Vector3(-0.2, 0.9, 0.3), "lw": 1.0, "l": Vector3(-0.1, 1.12, 0.22), "ldir": Vector3(-0.2, 0.1, 1), "ln": Vector3(-1, 0, 0), "lgrip": 1.0,
				"hpitch": 26.0, "lean": 18.0, "twist": -8.0} as Dictionary).merged(fist),
			{"t": 0.8, "r": Vector3(0.02, 0.88, 0.34), "l": Vector3(0.08, 1.1, 0.24), "twist": 8.0},
			{"t": 1.8, "rw": 1.0, "r": Vector3(-0.2, 0.9, 0.3), "l": Vector3(-0.1, 1.12, 0.22), "twist": -8.0}]},
		# Kir yoyish: tog'oradan ho'l kiyimni oladi, silkitadi, ikki qo'llab arqonga (1.75) osadi
		{"name": "O_KirYoy", "len": 5.0, "loop": true, "keys": [
			{"t": 0.0, "rw": 1.0, "lw": 1.0, "r": Vector3(-0.1, 0.98, 0.42), "l": Vector3(0.1, 0.98, 0.42), "rdir": Vector3(0.2, -0.6, 0.8), "ldir": Vector3(-0.2, -0.6, 0.8),
				"rn": Vector3(0.2, -1, 0), "ln": ldn, "rgrip": 0.8, "lgrip": 0.8, "lean": 24.0, "hpitch": 30.0},
			{"t": 1.0, "r": Vector3(-0.12, 1.2, 0.34), "l": Vector3(0.12, 1.2, 0.34), "lean": 4.0, "hpitch": 4.0},
			{"t": 1.3, "r": Vector3(-0.14, 1.12, 0.36), "l": Vector3(0.14, 1.12, 0.36)},
			{"t": 1.6, "r": Vector3(-0.14, 1.24, 0.34), "l": Vector3(0.14, 1.24, 0.34)},
			{"t": 2.6, "r": Vector3(-0.22, 1.72, 0.32), "l": Vector3(0.22, 1.72, 0.32), "rdir": Vector3(0, 1, 0.3), "ldir": Vector3(0, 1, 0.3), "rn": Vector3(0, 0, 1), "ln": Vector3(0, 0, 1), "hpitch": -22.0, "lean": 0.0},
			{"t": 3.4, "r": Vector3(-0.24, 1.72, 0.33), "l": Vector3(0.24, 1.72, 0.33), "rgrip": 0.3, "lgrip": 0.3},
			{"t": 4.2, "r": Vector3(-0.2, 1.1, 0.3), "l": Vector3(0.2, 1.1, 0.3), "rdir": Vector3(0.2, -0.6, 0.8), "ldir": Vector3(-0.2, -0.6, 0.8), "rn": Vector3(0.2, -1, 0), "ln": ldn, "hpitch": 10.0, "lean": 10.0},
			{"t": 5.0, "rw": 1.0, "r": Vector3(-0.1, 0.98, 0.42), "l": Vector3(0.1, 0.98, 0.42), "rgrip": 0.8, "lgrip": 0.8, "lean": 24.0, "hpitch": 30.0}]},
		# Yuz yuvish (rakovina 0.85): kaftlarga suv olib yuzga sepadi, uch marta
		{"name": "O_Yuvinish", "len": 3.6, "loop": true, "keys": [
			{"t": 0.0, "rw": 1.0, "lw": 1.0, "r": Vector3(-0.05, 1.0, 0.42), "l": Vector3(0.05, 1.0, 0.42), "rdir": Vector3(0.4, -0.3, 0.9), "ldir": Vector3(-0.4, -0.3, 0.9),
				"rn": Vector3(0.5, 0.8, 0), "ln": Vector3(-0.5, 0.8, 0), "rgrip": 0.4, "lgrip": 0.4, "lean": 30.0, "hpitch": 24.0},
			{"t": 0.5, "r": Vector3(-0.05, 0.98, 0.44), "l": Vector3(0.05, 0.98, 0.44)},
			{"t": 1.1, "r": Vector3(-0.05, 1.32, 0.3), "l": Vector3(0.05, 1.32, 0.3), "rdir": Vector3(0.3, 0.9, 0.1), "ldir": Vector3(-0.3, 0.9, 0.1), "rn": Vector3(0.2, 0, -1), "ln": Vector3(-0.2, 0, -1), "hpitch": 34.0},
			{"t": 1.5, "r": Vector3(-0.06, 1.38, 0.27), "l": Vector3(0.06, 1.38, 0.27)},
			{"t": 2.1, "r": Vector3(-0.05, 1.0, 0.42), "l": Vector3(0.05, 1.0, 0.42), "rdir": Vector3(0.4, -0.3, 0.9), "ldir": Vector3(-0.4, -0.3, 0.9), "rn": Vector3(0.5, 0.8, 0), "ln": Vector3(-0.5, 0.8, 0), "hpitch": 24.0},
			{"t": 2.7, "r": Vector3(-0.05, 1.32, 0.3), "l": Vector3(0.05, 1.32, 0.3), "rdir": Vector3(0.3, 0.9, 0.1), "ldir": Vector3(-0.3, 0.9, 0.1), "rn": Vector3(0.2, 0, -1), "ln": Vector3(-0.2, 0, -1), "hpitch": 34.0},
			{"t": 3.6, "rw": 1.0, "r": Vector3(-0.05, 1.0, 0.42), "l": Vector3(0.05, 1.0, 0.42), "rdir": Vector3(0.4, -0.3, 0.9), "ldir": Vector3(-0.4, -0.3, 0.9), "rn": Vector3(0.5, 0.8, 0), "ln": Vector3(-0.5, 0.8, 0), "hpitch": 24.0}]},
	]


## Non, tandir, qassob, hovli va ofitsiant kliplari (MR 1190 1191 1194 1197 1199 1217).
func craft_clips() -> Array:
	var fist := {"rdir": Vector3(0.25, 0.1, 1.0), "rn": Vector3(1, 0, 0), "rgrip": 1.0}
	return [
		# Nonlarni bag'riga bosib yurish: ikki qo'l ko'krak oldida, kaftlar ichkariga
		{"name": "O_NonQuchoq", "len": 1.2666667, "loop": true, "base": "M_BagWalk", "keys": [
			{"t": 0.0, "rw": 1.0, "lw": 1.0, "r": Vector3(-0.13, 1.12, 0.27), "l": Vector3(0.13, 1.12, 0.27),
				"rdir": Vector3(0.9, 0.1, 0.3), "ldir": Vector3(-0.9, 0.1, 0.3), "rn": Vector3(0, 0.1, -1), "ln": Vector3(0, 0.1, -1),
				"rgrip": 0.3, "lgrip": 0.3, "hpitch": 8.0}]},
		# Novvoy tandirga non yopadi: chap kaftdagi xamirni o'ngiga oladi, egilib tandir ichki devoriga bosadi
		{"name": "O_Tandir", "len": 4.0, "loop": true, "keys": [
			{"t": 0.0, "rw": 1.0, "lw": 1.0, "r": Vector3(-0.08, 1.08, 0.3), "l": Vector3(0.06, 1.05, 0.32),
				"rdir": Vector3(0.3, 0, 1), "ldir": Vector3(-0.3, 0, 1), "rn": Vector3(0, -1, 0), "ln": Vector3(0, 1, 0), "rgrip": 0.1, "lgrip": 0.1, "hpitch": 22.0},
			{"t": 0.6, "r": Vector3(-0.06, 1.06, 0.32)},
			{"t": 1.4, "r": Vector3(-0.1, 0.98, 0.52), "rdir": Vector3(0.1, -0.5, 1), "rn": Vector3(0, 0.3, 1), "l": Vector3(0.12, 1.0, 0.25), "lean": 32.0, "hpitch": 30.0},
			{"t": 2.0, "r": Vector3(-0.1, 0.94, 0.56), "lean": 36.0},
			{"t": 2.5, "r": Vector3(-0.1, 0.94, 0.56)},
			{"t": 3.2, "r": Vector3(-0.08, 1.08, 0.3), "rdir": Vector3(0.3, 0, 1), "rn": Vector3(0, -1, 0), "l": Vector3(0.06, 1.05, 0.32), "lean": 0.0, "hpitch": 22.0},
			{"t": 4.0, "rw": 1.0, "r": Vector3(-0.08, 1.08, 0.3), "l": Vector3(0.06, 1.05, 0.32)}]},
		# Qassob: chap qo'l go'shtni to'nkada ushlaydi, o'ng qo'l chopqini baland ko'tarib uradi
		{"name": "O_Qassob", "len": 1.6, "loop": true, "keys": [
			({"t": 0.0, "rw": 1.0, "r": Vector3(-0.16, 1.42, 0.26), "lw": 1.0, "l": Vector3(0.1, 0.97, 0.42), "ldir": Vector3(-0.6, -0.4, 0.7), "ln": Vector3(-0.3, -1, 0), "lgrip": 0.4,
				"hpitch": 28.0, "lean": 10.0} as Dictionary).merged(fist),
			{"t": 0.55, "r": Vector3(-0.16, 1.46, 0.24)},
			{"t": 0.75, "r": Vector3(-0.12, 1.0, 0.44), "lean": 16.0},
			{"t": 0.95, "r": Vector3(-0.12, 1.01, 0.44)},
			{"t": 1.6, "rw": 1.0, "r": Vector3(-0.16, 1.42, 0.26), "lean": 10.0}]},
		# Gilam qoqish: arqondagi gilamni o'ng qo'ldagi qoqgich bilan yelkadan uradi
		{"name": "O_GilamQoq", "len": 1.4, "loop": true, "keys": [
			{"t": 0.0, "rw": 1.0, "r": Vector3(-0.24, 1.5, 0.12), "rdir": Vector3(0.1, 1, -0.3), "rn": Vector3(1, 0, 0), "rgrip": 1.0, "hpitch": -6.0, "twist": -10.0},
			{"t": 0.5, "r": Vector3(-0.25, 1.54, 0.1)},
			{"t": 0.72, "r": Vector3(-0.16, 1.3, 0.48), "rdir": Vector3(0.1, 0.3, 1), "twist": 6.0, "lean": 6.0},
			{"t": 0.85, "r": Vector3(-0.16, 1.28, 0.48)},
			{"t": 1.4, "rw": 1.0, "r": Vector3(-0.24, 1.5, 0.12), "rdir": Vector3(0.1, 1, -0.3), "twist": -10.0, "lean": 0.0}]},
		# Ikki tavaqali darvozani ochish: ikki qo'l tavaqalarga qo'yiladi va oldinga-yonga itariladi
		{"name": "O_Darvoza", "len": 2.6, "loop": false, "keys": [
			{"t": 0.0, "rw": 0.0, "lw": 0.0, "r": Vector3(-0.2, 1.1, 0.4), "l": Vector3(0.2, 1.1, 0.4),
				"rdir": Vector3(0, 1, 0.2), "ldir": Vector3(0, 1, 0.2), "rn": Vector3(0, 0, 1), "ln": Vector3(0, 0, 1)},
			{"t": 0.6, "rw": 1.0, "lw": 1.0, "r": Vector3(-0.12, 1.12, 0.42), "l": Vector3(0.12, 1.12, 0.42), "lean": 6.0},
			{"t": 1.6, "r": Vector3(-0.36, 1.1, 0.4), "l": Vector3(0.36, 1.1, 0.4), "lean": 12.0},
			{"t": 2.1, "rw": 1.0, "lw": 1.0, "r": Vector3(-0.38, 1.08, 0.36), "l": Vector3(0.38, 1.08, 0.36)},
			{"t": 2.6, "rw": 0.0, "lw": 0.0, "lean": 0.0}]},
		# Ofitsiant patnisni yelka balandida kaftda ko'tarib yuradi, chap qo'l erkin
		{"name": "O_Patnis", "len": 1.2666667, "loop": true, "base": "M_BagWalk", "keys": [
			{"t": 0.0, "rw": 1.0, "r": Vector3(-0.27, 1.36, 0.3), "rdir": Vector3(0.4, 0, 1), "rn": Vector3(0, 1, 0), "rgrip": 0.15, "hpitch": 2.0}]},
	]


## Suhbat, arava, poyabzal (MR 1172 1163 1156).
func life_clips() -> Array:
	var down := Vector3(0.1, -1, 0.15)
	return [
		# Suhbat: bosh irg'aydi, o'ng qo'l bilan tushuntiradi, keyin kuladi (bosh orqaga, yelka silkinadi)
		{"name": "O_Suhbat", "len": 8.0, "loop": true, "keys": [
			{"t": 0.0, "rw": 0.0, "r": Vector3(-0.2, 0.95, 0.1), "rdir": down, "rn": Vector3(1, 0, 0), "hpitch": 0.0, "hyaw": 0.0},
			{"t": 0.4, "hpitch": 10.0}, {"t": 0.8, "hpitch": -2.0}, {"t": 1.2, "hpitch": 9.0}, {"t": 1.6, "hpitch": 0.0},
			{"t": 2.4, "rw": 1.0, "r": Vector3(-0.2, 1.12, 0.32), "rdir": Vector3(0.3, 0.4, 1), "rn": Vector3(0.6, 0.7, 0), "rgrip": 0.15, "hyaw": 6.0},
			{"t": 3.0, "r": Vector3(-0.14, 1.16, 0.36), "rn": Vector3(-0.2, 0.9, 0.2)},
			{"t": 3.6, "r": Vector3(-0.24, 1.1, 0.33), "rn": Vector3(0.7, 0.6, 0)},
			{"t": 4.2, "r": Vector3(-0.15, 1.15, 0.36), "rn": Vector3(-0.2, 0.9, 0.2)},
			{"t": 5.0, "rw": 0.0, "r": Vector3(-0.2, 0.95, 0.1), "rdir": down, "rn": Vector3(1, 0, 0), "hyaw": 0.0},
			{"t": 5.6, "hpitch": -12.0, "lean": -3.0}, {"t": 5.85, "hpitch": -6.0, "lean": 2.0}, {"t": 6.1, "hpitch": -12.0, "lean": -3.0},
			{"t": 6.35, "hpitch": -5.0, "lean": 3.0}, {"t": 6.7, "hpitch": -10.0, "lean": -2.0},
			{"t": 7.4, "hpitch": 2.0, "lean": 0.0}, {"t": 8.0, "hpitch": 0.0, "rw": 0.0}]},
		# Arava itarish: ikki qo'l dastada, biroz oldinga egilib yuradi (bozor aravakashi)
		{"name": "O_AravaItar", "len": 1.2666667, "loop": true, "base": "M_BagWalk", "keys": [
			{"t": 0.0, "rw": 1.0, "lw": 1.0, "r": Vector3(-0.2, 1.04, 0.33), "l": Vector3(0.2, 1.04, 0.33),
				"rdir": Vector3(0.2, -0.1, 1), "ldir": Vector3(-0.2, -0.1, 1), "rn": Vector3(0, -1, 0.1), "ln": Vector3(0, -1, 0.1),
				"rgrip": 0.85, "lgrip": 0.85, "lean": 14.0, "hpitch": -8.0}]},
		# Poyabzal yechish (eshik oldida): chap oyoq uchi bilan o'ng tovonni bosib chiqaradi, keyin aksincha, pastga qaraydi
		{"name": "O_PoyabzalYech", "len": 3.4, "loop": false, "keys": [
			{"t": 0.0, "hpitch": 0.0, "rw": 0.0, "lw": 0.0, "rf": Vector3(-0.085, 0.125, -0.1), "lf": Vector3(0.085, 0.125, -0.1),
				"rk": Vector3(-0.15, 0.5, 0.6), "lk": Vector3(0.15, 0.5, 0.6), "rfd": Vector3(0, 0, 1), "lfd": Vector3(0, 0, 1)},
			{"t": 0.5, "hpitch": 38.0, "lean": 12.0},
			{"t": 0.9, "lf": Vector3(0, 0.145, -0.22), "lfd": Vector3(-0.4, -0.3, 1)},
			{"t": 1.4, "rf": Vector3(-0.085, 0.175, 0.02), "rfd": Vector3(0, 0.3, 1), "lf": Vector3(0, 0.155, -0.2)},
			{"t": 1.7, "lf": Vector3(0.085, 0.125, -0.1), "lfd": Vector3(0, 0, 1), "rf": Vector3(-0.085, 0.125, -0.02), "rfd": Vector3(0, 0, 1)},
			{"t": 2.1, "rf": Vector3(0, 0.145, -0.22), "rfd": Vector3(0.4, -0.3, 1)},
			{"t": 2.6, "lf": Vector3(0.085, 0.175, 0.02), "lfd": Vector3(0, 0.3, 1), "rf": Vector3(0, 0.155, -0.2)},
			{"t": 2.9, "rf": Vector3(-0.085, 0.125, -0.02), "rfd": Vector3(0, 0, 1), "lf": Vector3(0.085, 0.125, -0.02), "lfd": Vector3(0, 0, 1)},
			{"t": 3.4, "hpitch": 0.0, "lean": 0.0}]},
	]


## Uyg'onib cho'zilish, benzin quyish, kapot, oyna artish, hassa bilan yurish (MR 1158 1210 1208 1211 1202).
func car_clips() -> Array:
	var fist := {"rdir": Vector3(0.25, 0.1, 1.0), "rn": Vector3(1, 0, 0), "rgrip": 1.0}
	return [
		# Cho'zilish: ikki qo'l boshdan tepaga, orqaga egiladi, esnaydi (bosh orqaga), keyin qo'llar tushadi
		{"name": "O_Chozilish", "len": 3.6, "loop": false, "keys": [
			{"t": 0.0, "rw": 0.0, "lw": 0.0, "r": Vector3(-0.2, 1.0, 0.1), "l": Vector3(0.2, 1.0, 0.1)},
			{"t": 0.9, "rw": 1.0, "lw": 1.0, "r": Vector3(-0.16, 1.86, 0.02), "l": Vector3(0.16, 1.86, 0.02),
				"rdir": Vector3(0, 1, 0), "ldir": Vector3(0, 1, 0), "rn": Vector3(0, 0, 1), "ln": Vector3(0, 0, 1), "rgrip": 0.3, "lgrip": 0.3, "hpitch": -18.0, "lean": -8.0},
			{"t": 1.8, "r": Vector3(-0.18, 1.88, -0.02), "l": Vector3(0.18, 1.88, -0.02), "hpitch": -24.0, "lean": -12.0},
			{"t": 2.6, "rw": 1.0, "lw": 1.0, "r": Vector3(-0.3, 1.3, 0.05), "l": Vector3(0.3, 1.3, 0.05), "hpitch": 0.0, "lean": 0.0},
			{"t": 3.6, "rw": 0.0, "lw": 0.0}]},
		# Benzin quyish: o'ng qo'lda pistolet bak og'zida (1.0 m, yon tomonda), chap qo'l kamarda
		{"name": "O_BenzinQuy", "len": 6.0, "loop": true, "keys": [
			({"t": 0.0, "rw": 1.0, "r": Vector3(-0.2, 1.08, 0.34), "hpitch": 18.0, "lw": 1.0, "l": Vector3(0.2, 1.0, -0.02),
				"ldir": Vector3(-0.3, -1, 0.2), "ln": Vector3(-1, 0, 0), "lgrip": 0.4} as Dictionary).merged(fist),
			{"t": 3.0, "r": Vector3(-0.2, 1.09, 0.35), "hpitch": 12.0, "hyaw": 18.0},
			{"t": 6.0, "rw": 1.0, "r": Vector3(-0.2, 1.08, 0.34), "hpitch": 18.0, "hyaw": 0.0}]},
		# Kapot ochib qarash: ikki qo'l mashina old qanotida (0.9 m), egilib motorga qaraydi, boshini buradi
		{"name": "O_KapotQara", "len": 5.0, "loop": true, "keys": [
			{"t": 0.0, "rw": 1.0, "lw": 1.0, "r": Vector3(-0.3, 0.95, 0.4), "l": Vector3(0.3, 0.95, 0.4),
				"rdir": Vector3(0, -0.2, 1), "ldir": Vector3(0, -0.2, 1), "rn": Vector3(0, -1, 0), "ln": Vector3(0, -1, 0), "lean": 30.0, "hpitch": 28.0},
			{"t": 1.8, "hyaw": -20.0}, {"t": 3.4, "hyaw": 18.0},
			{"t": 4.2, "r": Vector3(-0.18, 0.92, 0.47), "rgrip": 0.6, "hyaw": 0.0},
			{"t": 5.0, "rw": 1.0, "lw": 1.0, "r": Vector3(-0.3, 0.95, 0.4), "rgrip": 0.0}]},
		# Mashina oynasini artish: o'ng qo'l latta bilan aylanma, chap qo'l tomga tayanadi
		{"name": "O_OynaArt", "len": 2.4, "loop": true, "keys": [
			{"t": 0.0, "rw": 1.0, "r": Vector3(-0.15, 1.2, 0.42), "rdir": Vector3(0.1, 0.6, 0.8), "rn": Vector3(0, 0, 1), "rgrip": 0.5,
				"lw": 1.0, "l": Vector3(0.28, 1.4, 0.33), "ldir": Vector3(0, 0.3, 1), "ln": Vector3(0, -1, 0.2), "hpitch": 4.0},
			{"t": 0.6, "r": Vector3(-0.02, 1.27, 0.43)}, {"t": 1.2, "r": Vector3(0.05, 1.18, 0.43)},
			{"t": 1.8, "r": Vector3(-0.08, 1.1, 0.42)}, {"t": 2.4, "rw": 1.0, "r": Vector3(-0.15, 1.2, 0.42)}]},
		# Keksa hassaga suyanib yuradi: o'ng qo'l hassa dastasida son oldida, biroz bukchaygan
		{"name": "O_Hassa", "len": 1.2666667, "loop": true, "base": "M_BagWalk", "keys": [
			({"t": 0.0, "rw": 1.0, "r": Vector3(-0.25, 0.93, 0.19), "lean": 12.0, "hpitch": -6.0} as Dictionary).merged(fist),
			{"t": 0.63, "r": Vector3(-0.25, 0.92, 0.23)},
			{"t": 1.2666667, "rw": 1.0, "r": Vector3(-0.25, 0.93, 0.19)}]},
	]


## Nard, somsa, ariqdan chelak, g'ildirak almashtirish, yuk ortish (MR 1175 1192 1198 1209 1212).
func yard_clips() -> Array:
	var fist := {"rdir": Vector3(0.25, 0.1, 1.0), "rn": Vector3(1, 0, 0), "rgrip": 1.0}
	var ldn := Vector3(0, -1, 0)
	var lap_r := Vector3(-0.19, 0.6, 0.29)
	# Nard: chap kaft stol chetida; o'ng qo'l zarlarni musht ichida silkitib taxtaga tashlaydi, keyin toshni suradi
	var nard := {"name": "O_Nard", "len": 7.0, "loop": true, "base": "M_Sit", "keys": [
		{"t": 0.0, "rw": 1.0, "r": Vector3(-0.12, 0.88, 0.3), "rdir": Vector3(0.4, 0.2, 1), "rn": Vector3(0.6, -0.3, 0.2), "rgrip": 0.8, "hpitch": 26.0, "lean": 10.0,
			"lw": 1.0, "l": Vector3(0.19, 0.79, 0.3), "ldir": Vector3(-0.3, -0.25, 1), "ln": ldn, "lgrip": 0.15},
		{"t": 0.3, "r": Vector3(-0.1, 0.93, 0.31)}, {"t": 0.6, "r": Vector3(-0.12, 0.88, 0.3)},
		{"t": 0.9, "r": Vector3(-0.1, 0.93, 0.31)}, {"t": 1.2, "r": Vector3(-0.12, 0.89, 0.31)},
		{"t": 1.5, "r": Vector3(-0.04, 0.83, 0.42), "rdir": Vector3(0.3, -0.3, 1), "rn": ldn, "rgrip": 0.1, "lean": 14.0},
		{"t": 2.3, "r": Vector3(-0.06, 0.84, 0.38), "hpitch": 30.0},
		{"t": 3.0, "r": Vector3(0.0, 0.81, 0.4), "rdir": Vector3(0.2, -0.8, 0.6), "rgrip": 0.6, "lean": 14.0},
		{"t": 3.5, "r": Vector3(0.08, 0.81, 0.38)},
		{"t": 3.8, "r": Vector3(0.08, 0.83, 0.38), "rgrip": 0.2},
		{"t": 4.3, "r": Vector3(-0.08, 0.81, 0.41), "rgrip": 0.6},
		{"t": 4.8, "r": Vector3(-0.15, 0.81, 0.38)},
		{"t": 5.1, "r": Vector3(-0.15, 0.83, 0.37), "rgrip": 0.2, "hpitch": 18.0},
		{"t": 5.9, "r": Vector3(-0.14, 0.86, 0.3), "rdir": Vector3(0.4, 0.2, 1), "rn": Vector3(0.6, -0.3, 0.2), "rgrip": 0.8, "lean": 8.0, "hpitch": 10.0, "hyaw": -14.0},
		{"t": 7.0, "rw": 1.0, "r": Vector3(-0.12, 0.88, 0.3), "hpitch": 26.0, "lean": 10.0, "hyaw": 0.0}]}
	return [nard, chordona(nard),
		# Somsapaz: o'ng qo'ldagi uzun cho'p bilan tandir devoridan somsani ko'chiradi, chap kaft ostida tutadi
		{"name": "O_SomsaOl", "len": 3.2, "loop": true, "keys": [
			({"t": 0.0, "rw": 1.0, "r": Vector3(-0.14, 1.06, 0.36), "lean": 24.0, "hpitch": 30.0,
				"lw": 1.0, "l": Vector3(0.1, 1.0, 0.42), "ldir": Vector3(-0.4, 0, 1), "ln": Vector3(0, 1, 0), "lgrip": 0.2} as Dictionary).merged(fist),
			{"t": 0.7, "r": Vector3(-0.1, 1.0, 0.46), "lean": 30.0},
			{"t": 1.1, "r": Vector3(-0.1, 1.06, 0.45)},
			{"t": 1.5, "r": Vector3(-0.1, 0.99, 0.47)},
			{"t": 2.2, "r": Vector3(-0.12, 1.08, 0.36), "lean": 22.0, "hpitch": 24.0, "l": Vector3(0.06, 1.04, 0.38)},
			{"t": 3.2, "rw": 1.0, "r": Vector3(-0.14, 1.06, 0.36), "lean": 24.0, "hpitch": 30.0, "l": Vector3(0.1, 1.0, 0.42)}]},
		# Ariq bo'yida tiz cho'kib chelakni suvga botiradi va to'ldirib ko'taradi
		{"name": "O_ChelakOl", "len": 4.0, "loop": false, "base": "M_KneelIdle", "keys": [
			{"t": 0.0, "rw": 1.0, "r": Vector3(-0.22, 0.6, 0.22), "rdir": Vector3(0, -0.3, 1), "rn": Vector3(1, 0, 0), "rgrip": 0.9, "lean": 10.0, "hpitch": 20.0,
				"lw": 1.0, "l": Vector3(0.22, 0.55, 0.25), "ldir": Vector3(0, -0.6, 1), "ln": ldn, "lgrip": 0.1},
			{"t": 1.0, "r": Vector3(-0.2, 0.43, 0.42), "lean": 34.0, "hpitch": 34.0},
			{"t": 2.0, "r": Vector3(-0.2, 0.42, 0.43)},
			{"t": 3.0, "r": Vector3(-0.22, 0.62, 0.24), "lean": 12.0, "hpitch": 16.0},
			{"t": 4.0, "rw": 1.0, "r": Vector3(-0.22, 0.63, 0.22), "lean": 8.0, "hpitch": 8.0}]},
		# To'la chelakni ko'tarib yurish: qo'l tik pastda, gavda biroz chap tomonga (yuk og'irligi)
		{"name": "O_ChelakKot", "len": 1.2666667, "loop": true, "base": "M_BagWalk", "keys": [
			{"t": 0.0, "rw": 1.0, "r": Vector3(-0.32, 0.94, 0.04), "rdir": Vector3(0, -0.3, 1), "rn": Vector3(1, 0, 0), "rgrip": 0.9, "twist": 4.0, "hpitch": -4.0,
				"lw": 1.0, "l": Vector3(0.36, 1.0, 0.0), "ldir": Vector3(0.6, -0.8, 0), "ln": Vector3(0, 0, -1), "lgrip": 0.1}]},
		# G'ildirak almashtirish: tiz cho'kib balon kalitni gaykada buradi (dastak 0.25 m), chap kaft g'ildirak ustida
		{"name": "O_Gildirak", "len": 2.4, "loop": true, "base": "M_KneelIdle", "keys": [
			{"t": 0.0, "rw": 1.0, "r": Vector3(-0.255, 0.586, 0.36), "rdir": Vector3(0.269, 0.008, 1), "rn": Vector3(0.94, -0.342, 0), "rgrip": 1.0, "lean": 30.0, "hpitch": 26.0,
				"lw": 1.0, "l": Vector3(0.14, 0.66, 0.4), "ldir": Vector3(0, 1, 0.1), "ln": Vector3(0, 0, 1), "lgrip": 0.1},
			{"t": 0.6, "r": Vector3(-0.27, 0.5, 0.36), "rdir": Vector3(0.25, 0.1, 1), "rn": Vector3(1, 0, 0)},
			{"t": 1.2, "r": Vector3(-0.255, 0.414, 0.36), "rdir": Vector3(0.201, 0.179, 1), "rn": Vector3(0.94, 0.342, 0), "lean": 32.0},
			{"t": 1.5, "r": Vector3(-0.255, 0.414, 0.36), "rgrip": 0.4},
			{"t": 2.1, "r": Vector3(-0.255, 0.586, 0.36), "rdir": Vector3(0.269, 0.008, 1), "rn": Vector3(0.94, -0.342, 0), "rgrip": 1.0, "lean": 30.0},
			{"t": 2.4, "rw": 1.0, "r": Vector3(-0.255, 0.586, 0.36)}]},
	]


## So'rida yonboshlash, bolalar futboli, qutini aravaga ortish (MR 1189 1176 1212).
func play_clips() -> Array:
	var ldn := Vector3(0, -1, 0)
	return [
		# Choyxonada so'rida yonboshlab dam olish: chordona oyoqlar, gavda chapga og'ib chap kaft yostiqqa tiraladi
		({"name": "O_Yonbosh", "len": 10.0, "loop": true, "base": "M_Sit", "keys": [
			({"t": 0.0, "side": 18.0, "lean": -6.0, "lw": 1.0, "l": Vector3(0.42, 0.13, -0.02), "ldir": Vector3(0.2, -0.2, 1), "ln": ldn, "lgrip": 0.15,
				"lpole": Vector3(0.9, 0.5, -0.6),
				"rw": 1.0, "r": Vector3(-0.27, 0.22, 0.2), "rdir": Vector3(-0.2, -0.6, 1), "rn": ldn, "rgrip": 0.2, "rpole": Vector3(-0.8, 0.45, -0.3), "hyaw": 0.0} as Dictionary).merged(legs()),
			{"t": 3.0, "hyaw": 20.0, "hpitch": 4.0},
			{"t": 5.0, "hyaw": 20.0},
			{"t": 7.5, "hyaw": -12.0, "hpitch": -2.0, "side": 20.0},
			{"t": 10.0, "hyaw": 0.0, "hpitch": 0.0, "side": 18.0}]} as Dictionary),
		# Bola to'pni tepadi: chap oyoq tayanch, o'ng oyoq orqadan oldinga siltanadi, qo'llar muvozanat
		{"name": "O_Tepish", "len": 1.3, "loop": false, "keys": [
			{"t": 0.0, "rf": Vector3(-0.09, 0.125, -0.12), "rk": Vector3(-0.1, 0.5, 0.6), "rfd": Vector3(0, 0, 1),
				"lf": Vector3(0.09, 0.125, -0.12), "lk": Vector3(0.1, 0.5, 0.6), "lfd": Vector3(0, 0, 1),
				"rw": 0.0, "lw": 0.0, "r": Vector3(-0.3, 0.98, -0.1), "l": Vector3(0.32, 1.1, 0.25), "hpitch": 16.0},
			{"t": 0.35, "rf": Vector3(-0.1, 0.35, -0.38), "rfd": Vector3(0, -0.6, 1), "lf": Vector3(0.1, 0.125, 0.05), "lean": 6.0,
				"rw": 1.0, "lw": 1.0, "r": Vector3(-0.28, 1.05, 0.25), "l": Vector3(0.38, 1.12, -0.05), "rdir": Vector3(0, -1, 0.3), "ldir": Vector3(0.3, -1, 0), "rn": Vector3(1, 0, 0), "ln": Vector3(-1, 0, 0)},
			{"t": 0.6, "rf": Vector3(-0.08, 0.2, 0.3), "rfd": Vector3(0, -0.5, 1), "lean": -4.0, "r": Vector3(-0.34, 1.0, -0.12), "l": Vector3(0.34, 1.12, 0.28)},
			{"t": 0.8, "rf": Vector3(-0.07, 0.42, 0.45), "rfd": Vector3(0, 0.2, 1), "lean": -8.0, "hpitch": 4.0},
			{"t": 1.3, "rf": Vector3(-0.09, 0.125, 0.12), "rfd": Vector3(0, 0, 1), "lean": 0.0, "rw": 0.0, "lw": 0.0, "hpitch": 10.0}]},
		# Qutini aravaga/yuk mashinasiga ortish: ikki qo'lda quti, ko'tarib oldinga qo'yadi, keyin qo'yib yuboradi
		{"name": "O_YukOrt", "len": 3.0, "loop": false, "keys": [
			{"t": 0.0, "rw": 1.0, "lw": 1.0, "r": Vector3(-0.19, 1.04, 0.3), "l": Vector3(0.19, 1.04, 0.3),
				"rdir": Vector3(0.1, 0, 1), "ldir": Vector3(-0.1, 0, 1), "rn": Vector3(1, 0, 0), "ln": Vector3(-1, 0, 0), "rgrip": 0.4, "lgrip": 0.4, "hpitch": 10.0},
			{"t": 0.8, "r": Vector3(-0.19, 1.2, 0.4), "l": Vector3(0.19, 1.2, 0.4), "lean": 4.0},
			{"t": 1.6, "r": Vector3(-0.19, 1.02, 0.46), "l": Vector3(0.19, 1.02, 0.46), "hpitch": 24.0},
			{"t": 2.0, "r": Vector3(-0.19, 1.0, 0.47), "l": Vector3(0.19, 1.0, 0.47), "rgrip": 0.4, "lgrip": 0.4},
			{"t": 2.3, "rgrip": 0.0, "lgrip": 0.0, "rw": 1.0, "lw": 1.0},
			{"t": 3.0, "rw": 0.0, "lw": 0.0, "hpitch": 0.0, "r": Vector3(-0.22, 0.95, 0.06), "l": Vector3(0.22, 0.95, 0.06)}]},
	]


## Velosiped va moped haydash (MR 1177 1178). Odam ildizi yerda; tos egarga ko'tariladi (drop > 0).
func ride_clips() -> Array:
	var ldn := Vector3(0, -1, 0)
	# pedal: krank markazi (0.3 m balandda, 0.2 m oldinda), radius 0.17; o'ng va chap oyoq qarama-qarshi
	var vk: Array = []
	var n := 12
	for i in n + 1:
		var a := TAU * float(i) / float(n)
		var k := {"t": float(i) / float(n),
			"rf": Vector3(-0.11, 0.3 + 0.17 * sin(a), 0.2 + 0.17 * cos(a)),
			"lf": Vector3(0.11, 0.3 - 0.17 * sin(a), 0.2 - 0.17 * cos(a)),
			"rfd": Vector3(0, -0.15 * cos(a), 1), "lfd": Vector3(0, 0.15 * cos(a), 1)}
		if i == 0:
			k.merge({"drop": 0.33, "rk": Vector3(-0.15, 0.9, 1.0), "lk": Vector3(0.15, 0.9, 1.0),
				"rw": 1.0, "lw": 1.0, "r": Vector3(-0.25, 1.04, 0.47), "l": Vector3(0.25, 1.04, 0.47),
				"rdir": Vector3(-0.1, -0.2, 1), "ldir": Vector3(0.1, -0.2, 1), "rn": ldn, "ln": ldn, "rgrip": 0.85, "lgrip": 0.85,
				"lean": 18.0, "hpitch": -14.0})
		vk.append(k)
	return [
		{"name": "O_Velosiped", "len": 1.0, "loop": true, "linear": true, "base": "M_Sit", "keys": vk},
		# Moped: oyoqlar taxtachada, qo'llar rulda, o'ng qo'l gaz dastasini buraydi
		{"name": "O_Moped", "len": 4.0, "loop": true, "base": "M_Sit", "keys": [
			{"t": 0.0, "drop": 0.2, "rf": Vector3(-0.16, 0.3, 0.22), "lf": Vector3(0.16, 0.3, 0.22), "rk": Vector3(-0.3, 0.8, 1.0), "lk": Vector3(0.3, 0.8, 1.0),
				"rfd": Vector3(0, -0.2, 1), "lfd": Vector3(0, -0.2, 1),
				"rw": 1.0, "lw": 1.0, "r": Vector3(-0.3, 0.98, 0.42), "l": Vector3(0.3, 0.98, 0.42),
				"rdir": Vector3(-0.2, -0.1, 1), "ldir": Vector3(0.2, -0.1, 1), "rn": ldn, "ln": ldn, "rgrip": 0.9, "lgrip": 0.9, "lean": 10.0, "hpitch": -10.0},
			{"t": 1.0, "rdir": Vector3(-0.2, -0.45, 1), "rn": Vector3(0, -1, -0.4)},
			{"t": 2.4, "rdir": Vector3(-0.2, -0.45, 1), "rn": Vector3(0, -1, -0.4), "hyaw": 8.0},
			{"t": 3.2, "rdir": Vector3(-0.2, -0.1, 1), "rn": ldn, "hyaw": 0.0},
			{"t": 4.0, "rdir": Vector3(-0.2, -0.1, 1), "rn": ldn}]},
	]


## Mashina haydash (MR 1150). Asos M_Driving; rul markazi skelet fazosida (0, 0.89, 0.39), radius 0.19,
## yuzasi haydovchiga 0.42 rad qiya (car_factory cabin "wheel" - "hip" o'rtachasi, player_car haydovchini hip - (0, 0.58, -0.04) ga qo'yadi).
const WHEEL_C := Vector3(0, 0.89, 0.39)
const WHEEL_R := 0.19
func wheel_pt(deg: float) -> Vector3:
	var u := Vector3(0, cos(0.42), -sin(0.42))
	var a := deg_to_rad(deg)
	return WHEEL_C + WHEEL_R * (cos(a) * Vector3(-1, 0, 0) + sin(a) * u)

func grip(t: float, turn: float) -> Dictionary:
	# o'ng qo'l soat 2 da (30 gradus), chap qo'l soat 10 da (150); turn > 0 rul chapga
	var ldn := Vector3(0, -0.4, 1)
	return {"t": t, "lean": 10.0, "rw": 1.0, "lw": 1.0, "r": wheel_pt(30.0 + turn), "l": wheel_pt(150.0 + turn),
		"rdir": Vector3(0.6, 0.3, 0.8).rotated(Vector3(0, 0, 1), deg_to_rad(-turn)), "ldir": Vector3(-0.6, 0.3, 0.8).rotated(Vector3(0, 0, 1), deg_to_rad(-turn)),
		"rn": ldn, "ln": ldn, "rgrip": 0.8, "lgrip": 0.8}

func drive_clips() -> Array:
	var c0 := grip(0.0, 0.0)
	return [
		# O'yin shu klipni steer bo'yicha seek qiladi: 0 s = rul to'liq chapga (60 gradus), 1 s = tekis, 2 s = o'ngga
		{"name": "O_Rul", "len": 2.0, "linear": true, "noreach": true, "base": "M_Driving", "keys": [
			(grip(0.0, 60.0) as Dictionary).merged({"hyaw": 10.0}), (grip(0.5, 30.0) as Dictionary).merged({"hyaw": 5.0}), (grip(1.0, 0.0) as Dictionary).merged({"hyaw": 0.0}),
			(grip(1.5, -30.0) as Dictionary).merged({"hyaw": -5.0}), (grip(2.0, -60.0) as Dictionary).merged({"hyaw": -10.0})]},
		# Uzatma almashtirish: o'ng qo'l richagga (o'ngda, pastda), keyin rulga qaytadi
		{"name": "O_Uzatma", "len": 1.4, "base": "M_Driving", "keys": [
			c0,
			{"t": 0.35, "r": Vector3(-0.28, 0.72, 0.3), "rdir": Vector3(0, -0.6, 1), "rn": Vector3(0, -1, 0), "rgrip": 0.7, "hyaw": -8.0, "hpitch": 10.0},
			{"t": 0.7, "r": Vector3(-0.28, 0.7, 0.24)},
			{"t": 1.05, "r": wheel_pt(30.0), "rdir": Vector3(0.6, 0.3, 0.8), "rn": Vector3(0, -0.4, 1), "rgrip": 0.8, "hyaw": 0.0, "hpitch": 0.0},
			(c0.duplicate() as Dictionary).merged({"t": 1.4}, true)]},
		# Ko'zgularga qarash: chap yon, ichki, o'ng yon ko'zgu (qo'llar rulda)
		{"name": "O_Kozgu", "len": 5.0, "loop": true, "base": "M_Driving", "keys": [
			(c0.duplicate() as Dictionary).merged({"hyaw": 0.0, "hpitch": 0.0}),
			{"t": 0.8, "hyaw": 55.0, "hpitch": 4.0}, {"t": 1.6, "hyaw": 55.0},
			{"t": 2.3, "hyaw": -18.0, "hpitch": -14.0}, {"t": 3.0, "hyaw": -18.0, "hpitch": -14.0},
			{"t": 3.7, "hyaw": -50.0, "hpitch": 4.0}, {"t": 4.3, "hyaw": -50.0},
			{"t": 5.0, "hyaw": 0.0, "hpitch": 0.0}]},
		# Quvlashmachoq (MR 1201): yugurib borib o'ng qo'l bilan oldindagi bolaga tegadi ("tutdim!"), bosh oldinga
		{"name": "O_Tegish", "len": 0.5333333, "loop": true, "base": "M_Sprint", "keys": [
			{"t": 0.0, "rw": 1.0, "r": Vector3(-0.14, 1.28, 0.5), "rdir": Vector3(0, 0.1, 1), "rn": Vector3(0, 0, 1), "rgrip": 0.1, "hpitch": -6.0}]},
		# Signal: o'ng kaft rul markaziga bosadi
		{"name": "O_Signal", "len": 1.2, "base": "M_Driving", "keys": [
			c0,
			{"t": 0.3, "r": WHEEL_C + Vector3(-0.03, 0.0, -0.06), "rdir": Vector3(0.3, 0.6, 0.6), "rn": Vector3(0, -0.4, 1), "rgrip": 0.2},
			{"t": 0.7, "r": WHEEL_C + Vector3(-0.03, -0.01, -0.05)},
			(c0.duplicate() as Dictionary).merged({"t": 1.2}, true)]},
	]
