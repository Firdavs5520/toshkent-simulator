extends RefCounted
## Har bir odamning o'z skeleti: bo'yi, oyoq-qo'l uzunligi, yelka va son kengligi, vazni, bosh o'lchami,
## qomati (keksalar bukchayadi). Bir xil model va animatsiyalardan yuzlab har xil gavda chiqadi.
##
## Qanday ishlaydi (animatsiyalar buzilmaydi, oyoq sirpanmaydi):
## 1. Suyak bo'g'imlari (rest origin) uzayadi/qisqaradi: tizza pastroq, yelka kengroq va h.k.
##    Animatsiyalarda faqat pelvis ning pozitsiyasi bor, qolganlari faqat aylanish, shuning uchun bu saqlanadi.
## 2. Teri (Skin bind pose) suyak o'qi bo'yicha cho'ziladi va qalinlashadi: son, qo'l, qorin go'shti
##    yangi bo'g'imlarga yopishib qoladi. Skin har odamga alohida nusxa (65 ta Transform, yengil).
## 3. Skeleton3D.motion_scale: oyoq uzaysa, pelvis animatsiyadagi balandligi ham shuncha ko'tariladi
##    (oyoq yerga botmaydi, havoda osilmaydi).
## 4. "stride" meta: qadam uzunligi. Humanoid.play yurish animatsiyasini shunga bo'lib tezlatadi/sekinlatadi,
##    shuning uchun uzun oyoqli odam kam qadam bosadi va oyoq yerda sirpanmaydi.
## 5. Qomat (bukchayish, yelka tushishi, bosh oldinga) animatsiyadan keyin qo'shiladi: post_pose().

## Qiymatlar diapazoni: o'yin dizayni uchun sozlanadigan (tuning knobs).
const RANGE := {
	"leg": 0.055,       # oyoq uzunligi +-5.5 %
	"torso": 0.045,     # gavda uzunligi
	"arm": 0.05,        # qo'l uzunligi
	"head": 0.04,       # bosh kattaligi
	"neck": 0.12,       # bo'yin uzunligi
}

## Tasodifiy gavda. age: 0 yosh, 1 o'rta, 2 keksa. girth: 0..1 (to'lalik, humanoid shader bilan bir xil).
static func roll(rng: RandomNumberGenerator, age: int, female: bool, girth: float) -> Dictionary:
	var g := func(r: float) -> float: return 1.0 + rng.randfn(0.0, r * 0.5)
	var leg: float = clampf(g.call(RANGE["leg"]), 1.0 - RANGE["leg"], 1.0 + RANGE["leg"])
	var b := {
		"thigh": leg * (1.0 + rng.randf_range(-0.02, 0.02)),
		"calf": leg * (1.0 + rng.randf_range(-0.02, 0.02)),
		# uzun oyoqli odamning gavdasi biroz qisqaroq bo'ladi (haqiqiy proporsiya)
		"torso": clampf(g.call(RANGE["torso"]) - (leg - 1.0) * 0.4, 0.94, 1.06),
		"arm": clampf(g.call(RANGE["arm"]) + (leg - 1.0) * 0.3, 0.94, 1.06),
		"head": clampf(g.call(RANGE["head"]), 0.95, 1.05),
		"neck": clampf(g.call(RANGE["neck"]), 0.86, 1.14),
		"shoulder": rng.randf_range(0.9, 1.0) if female else rng.randf_range(0.95, 1.11),
		"hip": rng.randf_range(1.0, 1.13) if female else rng.randf_range(0.94, 1.04),
		# vazn: -0.5 ozg'in ... 1 juda to'la. girth (shader) bilan mos.
		"weight": clampf(girth * 1.1 + rng.randf_range(-0.5, 0.15), -0.5, 1.0),
		# mushak: yigitlarda ko'proq
		"muscle": clampf(rng.randf_range(-0.3, 1.0) * (0.4 if female else 1.0) * (0.4 if age == 2 else 1.0), 0.0, 1.0),
		# qomat: 0 tik, 1 bukchaygan. Keksalar ko'proq bukchayadi, ba'zi yoshlar ham telefonga engashgan.
		"slouch": rng.randf_range(0.45, 1.0) if age == 2 else (rng.randf_range(0.0, 0.45) if rng.randf() < 0.5 else rng.randf_range(-0.25, 0.05)),
		# boshni bir tomonga sal qiyshaytirib yuradiganlar
		"tilt": rng.randf_range(-0.06, 0.06),
	}
	return b

## Gavdani modelga qo'llaydi. build() oxirida chaqiriladi (skelet va meshlar tayyor bo'lgach).
static func apply(root: Node3D, sk: Skeleton3D, b: Dictionary) -> void:
	if sk == null or b.is_empty():
		return
	var w: float = b.get("weight", 0.0)
	var mu: float = b.get("muscle", 0.0)
	var fat := maxf(w, 0.0)
	var thin := minf(w, 0.0)          # manfiy: ozg'in
	var wt := 1.0 + fat * 0.16 + thin * 0.12
	# suyak -> [uzunlik koeffitsienti (bola bo'g'imi siljiydi), ko'ndalang qalinlik (X/Z)]
	var seg := {
		"thigh_l": [b["thigh"], 1.0 + fat * 0.14 + thin * 0.1 + mu * 0.04],
		"thigh_r": [b["thigh"], 1.0 + fat * 0.14 + thin * 0.1 + mu * 0.04],
		"calf_l": [b["calf"], 1.0 + fat * 0.08 + thin * 0.08 + mu * 0.03],
		"calf_r": [b["calf"], 1.0 + fat * 0.08 + thin * 0.08 + mu * 0.03],
		"spine_01": [b["torso"], wt + fat * 0.08],      # qorin
		"spine_02": [b["torso"], wt + fat * 0.04],
		"spine_03": [b["torso"], 1.0 + fat * 0.08 + thin * 0.08 + mu * 0.05],
		"upperarm_l": [b["arm"], 1.0 + fat * 0.12 + thin * 0.1 + mu * 0.1],
		"upperarm_r": [b["arm"], 1.0 + fat * 0.12 + thin * 0.1 + mu * 0.1],
		"lowerarm_l": [b["arm"], 1.0 + fat * 0.06 + thin * 0.06 + mu * 0.06],
		"lowerarm_r": [b["arm"], 1.0 + fat * 0.06 + thin * 0.06 + mu * 0.06],
		"neck_01": [b["neck"], 1.0 + fat * 0.1 + mu * 0.06],
		"pelvis": [1.0, 1.0 + fat * 0.08 + thin * 0.06],
	}
	# bind scale: [x, y (suyak o'qi), z]
	var bind_s := {}
	for bn in seg:
		var s: Array = seg[bn]
		bind_s[bn] = Vector3(s[1], s[0], s[1])
	var hk: float = b["head"]
	bind_s["Head"] = Vector3(hk, hk, hk)
	# bo'g'im siljishi: bola suyak -> koeffitsient (ota suyak uzunligi)
	var joint := {}
	for bn in seg:
		var k: float = seg[bn][0]
		if is_equal_approx(k, 1.0):
			continue
		var bi := sk.find_bone(bn)
		if bi < 0:
			continue
		for c in sk.get_bone_children(bi):
			joint[c] = Vector3(1.0, k, 1.0)
	# kenglik: yelka (clavicle -> upperarm), son (pelvis -> thigh) yon tomonga
	var shw: float = b["shoulder"] * (1.0 + mu * 0.04 + fat * 0.03)
	for side in ["l", "r"]:
		var ua := sk.find_bone("upperarm_" + side)
		if ua >= 0:
			joint[ua] = Vector3(1.0, shw, 1.0)
		var th := sk.find_bone("thigh_" + side)
		if th >= 0:
			var hw: float = b["hip"] * (1.0 + fat * 0.06)
			joint[th] = Vector3(hw, 1.0, hw)
	for bi in joint:
		var r := sk.get_bone_rest(bi)
		r.origin *= joint[bi] as Vector3
		sk.set_bone_rest(bi, r)
		sk.set_bone_pose_position(bi, r.origin)
	# teri: har mesh o'z Skin nusxasini oladi
	var by_name := {}
	for bn in bind_s:
		by_name[bn] = bind_s[bn]
	for c in sk.get_children():
		var mi := c as MeshInstance3D
		if mi == null or mi.skin == null:
			continue
		var skin: Skin = mi.skin.duplicate()
		for i in skin.get_bind_count():
			var nm := String(skin.get_bind_name(i))
			if nm == "":
				var bb := skin.get_bind_bone(i)
				nm = sk.get_bone_name(bb) if bb >= 0 else ""
			if by_name.has(nm):
				var s: Vector3 = by_name[nm]
				skin.set_bind_pose(i, Transform3D(Basis.from_scale(s), Vector3.ZERO) * skin.get_bind_pose(i))
		mi.skin = skin
	# oyoq uzunligi o'zgargani: pelvis animatsiyasi shuncha baland/past
	var pel := sk.find_bone("pelvis")
	var ph := 0.95
	if pel >= 0:
		ph = maxf(absf(sk.get_bone_global_rest(pel).origin.y), 0.5)
	var c_len := _bone_len(sk, "calf_l")     # yangi (o'zgargan) son uzunligi
	var f_len := _bone_len(sk, "foot_l")     # yangi boldir uzunligi
	var leg0: float = c_len / float(b["thigh"]) + f_len / float(b["calf"])
	var leg1 := c_len + f_len
	var ms := (ph + (leg1 - leg0)) / ph
	sk.motion_scale = ms
	# qadam uzunligi: oyoq uzunligi (yurish animatsiyasi tezligi shunga bo'linadi)
	root.set_meta("stride", ms)
	# boshdagi buyumlar (soch, do'ppi, ro'mol) bosh bilan birga kattalashadi
	var head: Node3D = root.get_meta("head", null)
	if head:
		for h in head.get_children():
			if h is Node3D:
				(h as Node3D).position *= hk
				(h as Node3D).scale *= hk
	# qomat: animatsiyadan keyin qo'shiladigan burilishlar
	var sl: float = b.get("slouch", 0.0)
	var post := []
	if absf(sl) > 0.02 or absf(float(b.get("tilt", 0.0))) > 0.01:
		for it in [["spine_02", Vector3.RIGHT, 0.07 * sl], ["spine_03", Vector3.RIGHT, 0.1 * sl], ["neck_01", Vector3.RIGHT, 0.13 * sl - 0.04 * sl],
				["Head", Vector3.RIGHT, -0.06 * sl], ["Head", Vector3.FORWARD, float(b.get("tilt", 0.0))],
				["clavicle_l", Vector3.FORWARD, -0.06 * sl], ["clavicle_r", Vector3.FORWARD, 0.06 * sl]]:
			var bi := sk.find_bone(it[0])
			if bi >= 0 and absf(float(it[2])) > 0.001:
				post.append([bi, Quaternion(it[1], float(it[2]))])
	if not post.is_empty():
		root.set_meta("post_pose", post)
		root.set_meta("post_sk", sk)
	root.set_meta("body", b)

static func _bone_len(sk: Skeleton3D, bn: String) -> float:
	var bi := sk.find_bone(bn)
	return sk.get_bone_rest(bi).origin.length() if bi >= 0 else 0.0

## Animatsiya yangilangandan keyin qomatni qo'shadi (anim_lod.gd har advance() dan keyin chaqiradi).
static func post_pose(root: Node) -> void:
	var post: Array = root.get_meta("post_pose", [])
	if post.is_empty():
		return
	var sk: Skeleton3D = root.get_meta("post_sk", null)
	if sk == null or not is_instance_valid(sk):
		return
	for p in post:
		var bi: int = p[0]
		sk.set_bone_pose_rotation(bi, sk.get_bone_pose_rotation(bi) * (p[1] as Quaternion))
