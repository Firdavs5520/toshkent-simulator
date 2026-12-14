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
	base = lib.get_animation("M_Idle")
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
func ik(loc: Array[Quaternion], pel: Vector3, side: String, target: Vector3, pole: Vector3) -> void:
	var ua: int = idx["upperarm_" + side]
	var la: int = idx["lowerarm_" + side]
	var h: int = idx["hand_" + side]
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

func _ease(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)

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
	var n := int(ceil(ln * FPS))
	for f in n + 1:
		var t := minf(ln, f / FPS)
		var s := sample(base, t + float(c.get("base_off", 0.0)))
		var loc: Array[Quaternion] = s["rot"]
		var pel: Vector3 = s["pel"]
		pel.y += at(keys, t, "drop", 0.0)
		var lean: float = at(keys, t, "lean", 0.0)     # oldinga egilish (gradus)
		var bow: float = at(keys, t, "bow", 0.0)       # bosh egish / ta'zim (gradus)
		var hyaw: float = at(keys, t, "hyaw", 0.0)     # bosh chap/o'ng
		var hpitch: float = at(keys, t, "hpitch", 0.0) # bosh past(+)/tepa(-)
		var tw: float = at(keys, t, "twist", 0.0)      # ko'krak burilishi
		var right := Vector3(-1, 0, 0)
		for bn in ["spine_01", "spine_02", "spine_03"]:
			var g := fk(loc, pel)
			rot_global(loc, g, idx[bn], Quaternion(right, deg_to_rad(-(lean + bow * 0.5) / 3.0)) * Quaternion(Vector3.UP, deg_to_rad(tw / 3.0)))
		var g2 := fk(loc, pel)
		rot_global(loc, g2, idx["neck_01"], Quaternion(right, deg_to_rad(-(hpitch + bow) * 0.4)))
		g2 = fk(loc, pel)
		rot_global(loc, g2, idx["Head"], Quaternion(Vector3.UP, deg_to_rad(hyaw)) * Quaternion(right, deg_to_rad(-(hpitch + bow) * 0.6)))
		for side in ["r", "l"]:
			var w: float = at(keys, t, side + "w", 0.0)
			if w <= 0.001:
				continue
			var keep := loc.duplicate()
			var tg: Vector3 = at(keys, t, side, Vector3.ZERO)
			var sx := -1.0 if side == "r" else 1.0
			var pole: Vector3 = at(keys, t, side + "pole", Vector3(0.55 * sx, 0.6, -0.5))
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
	]
