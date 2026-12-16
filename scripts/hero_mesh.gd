extends RefCounted
## O'yinchi qahramonining geometriyasi (Ko'zgu sozlamasi uchun): yuz shakli, soch, soqol va kiyimlar.
##
## Hammasi o'zimiz yasaymiz, tashqi model yo'q (CC0 Quaternius tanasi asosida):
## 1. Yuz: 21 ta "blend shape" (jag', iyak, burun, ko'z, qosh, lab...). Har biri fazoviy funksiya,
##    shuning uchun tana, ko'z, qosh, soch va soqolga bir xil qo'llanadi: hammasi birga siljiydi.
## 2. Kiyim, soch, soqol, poyabzal: tana sirtidan olingan alohida "qobiq" mesh. Silliq maydon (field)
##    bo'yicha uchburchaklar kesiladi (yoqa, yeng, etak chiziqlari tekis chiqadi), tana mushaklari
##    silliqlanadi (ko'ylak ostida "press" ko'rinmaydi), qalinlik beriladi va etakka ichki chekka qo'shiladi.
##    Qobiqlar tana bilan bir xil suyak og'irliklarida: animatsiyada birga harakatlanadi.
## 3. Kiyim ostidagi tana chizilmaydi (CUSTOM0.x): teri kiyimdan "teshib" chiqmaydi.

const MALE := "res://assets/people/Regular_Male_FullBody.gltf"
const FEMALE := "res://assets/people/Regular_Female_FullBody.gltf"

## Yuz surgichlari: [kalit, nom]. Qiymatlar -1..1.
const FACE := [
	["head_w", "Bosh kengligi"], ["face_len", "Yuz uzunligi"], ["forehead", "Peshona"],
	["jaw", "Jag' kengligi"], ["chin_l", "Iyak uzunligi"], ["chin_f", "Iyak oldinga"], ["chin_w", "Iyak kengligi"],
	["cheekbone", "Yonoq suyagi"], ["cheek", "Yonoq to'laligi"],
	["nose_len", "Burun uchi"], ["nose_w", "Burun kengligi"], ["nose_bridge", "Burun qirrasi"], ["nose_h", "Burun balandligi"],
	["eye_size", "Ko'z kattaligi"], ["eye_gap", "Ko'zlar oralig'i"], ["eye_tilt", "Ko'z qiyaligi"],
	["brow_h", "Qosh balandligi"], ["brow_d", "Qosh qirrasi"],
	["mouth_w", "Og'iz kengligi"], ["lips", "Lab qalinligi"], ["ears", "Quloq"],
	["brow_t", "Qosh qalinligi"], ["smile", "Tabassum"],
]

const BROW_Y := 1.707          # qosh meshida bundan pasti kipriklar
static var _base := {}            # oxirgi base() (fon quruvchilar uchun)
static var _bases := {}           # "m"/"f" -> tana massivlari, payvand guruhlari, suyak sinflari
static var _shells := {}          # uslub kaliti -> ArrayMesh
static var _parts := {}           # "eyes"/"brows" -> ArrayMesh (blend shape bilan)

# ---------------------------------------------------------------- yuz maydoni

static func _g(p: Vector3, c: Vector3, r: Vector3) -> float:
	var d := (p - c) / r
	return exp(-d.length_squared())

## Bitta yuz xususiyati uchun siljish (qiymat = 1 da). Funksiya fazoviy: istalgan meshga mos.
static func warp(p: Vector3, f: String) -> Vector3:
	var sx := signf(p.x) if absf(p.x) > 0.0005 else 0.0
	var ax := absf(p.x)
	var front := clampf((p.z + 0.02) / 0.06, 0.0, 1.0)
	match f:
		"head_w":
			var m := clampf((p.y - 1.56) / 0.05, 0.0, 1.0)
			return Vector3(p.x * 0.07 * m, 0, 0)
		"face_len":
			var k := minf(p.y - 1.70, 0.0) * clampf((p.y - 1.50) / 0.06, 0.0, 1.0)
			return Vector3(0, k * 0.11 * front, 0)
		"forehead":
			return Vector3(0, 0.002, 0.006) * _g(p, Vector3(0, 1.752, 0.085), Vector3(0.05, 0.028, 0.035))
		"jaw":
			return Vector3(sx * 0.011, 0, 0) * _g(Vector3(ax, p.y, p.z), Vector3(0.055, 1.598, 0.02), Vector3(0.035, 0.03, 0.06))
		"chin_l":
			return Vector3(0, -0.009, 0.001) * _g(p, Vector3(0, 1.585, 0.072), Vector3(0.032, 0.022, 0.04))
		"chin_f":
			return Vector3(0, 0, 0.009) * _g(p, Vector3(0, 1.585, 0.072), Vector3(0.03, 0.02, 0.04))
		"chin_w":
			return Vector3(sx * 0.006, 0, 0) * _g(Vector3(ax, p.y, p.z), Vector3(0.016, 1.587, 0.075), Vector3(0.02, 0.02, 0.03))
		"cheekbone":
			return Vector3(sx * 0.006, 0.001, 0.004) * _g(Vector3(ax, p.y, p.z), Vector3(0.052, 1.677, 0.06), Vector3(0.022, 0.016, 0.03))
		"cheek":
			return Vector3(sx * 0.007, 0, 0.004) * _g(Vector3(ax, p.y, p.z), Vector3(0.043, 1.635, 0.068), Vector3(0.022, 0.022, 0.03))
		"nose_len":
			return Vector3(0, -0.002, 0.011) * _g(p, Vector3(0, 1.655, 0.113), Vector3(0.016, 0.02, 0.03))
		"nose_w":
			return Vector3(sx * 0.006, 0, 0) * _g(Vector3(ax, p.y, p.z), Vector3(0.013, 1.646, 0.098), Vector3(0.012, 0.012, 0.02))
		"nose_bridge":
			return Vector3(0, 0, 0.008) * _g(p, Vector3(0, 1.684, 0.1), Vector3(0.011, 0.022, 0.02))
		"nose_h":
			return Vector3(0, 0.006, 0) * _g(p, Vector3(0, 1.652, 0.11), Vector3(0.018, 0.015, 0.03))
		"eye_size":
			var c := Vector3(0.031 * sx, 1.70, 0.07)
			var d := (p - c) * 0.16
			return Vector3(d.x, d.y, d.z * 0.3) * _g(p, c, Vector3(0.02, 0.014, 0.025))
		"eye_gap":
			return Vector3(sx * 0.005, 0, 0) * _g(Vector3(ax, p.y, p.z), Vector3(0.031, 1.70, 0.07), Vector3(0.022, 0.016, 0.03))
		"eye_tilt":
			return Vector3(0, (ax - 0.031) * 0.28, 0) * _g(Vector3(ax, p.y, p.z), Vector3(0.031, 1.70, 0.07), Vector3(0.022, 0.014, 0.03))
		"brow_h":
			return Vector3(0, 0.006, 0) * _g(Vector3(ax, p.y, p.z), Vector3(0.034, 1.716, 0.088), Vector3(0.03, 0.009, 0.03))
		"brow_d":
			return Vector3(0, 0, 0.006) * _g(Vector3(ax, p.y, p.z), Vector3(0.034, 1.716, 0.088), Vector3(0.032, 0.012, 0.03))
		"mouth_w":
			return Vector3(sx * 0.005, 0, 0) * _g(Vector3(ax, p.y, p.z), Vector3(0.022, 1.615, 0.085), Vector3(0.01, 0.008, 0.02))
		"lips":
			var g := _g(p, Vector3(0, 1.615, 0.09), Vector3(0.024, 0.009, 0.015))
			return Vector3(0, (p.y - 1.615) * 0.6, 0.003) * g
		"smile":
			# lab burchaklari yuqoriga va orqaga, yonoq biroz ko'tariladi
			var mc := _g(Vector3(ax, p.y, p.z), Vector3(0.022, 1.615, 0.085), Vector3(0.011, 0.009, 0.02))
			var ch := _g(Vector3(ax, p.y, p.z), Vector3(0.038, 1.632, 0.072), Vector3(0.016, 0.014, 0.025))
			return Vector3(sx * 0.004, 0.0075, -0.003) * mc + Vector3(0, 0.003, 0.002) * ch
		"ears":
			var ec := Vector3(0.082 * sx, 1.69, -0.012)
			var de := (p - ec) * 0.22
			return Vector3(de.x + sx * 0.004, de.y, de.z) * _g(p, ec, Vector3(0.02, 0.03, 0.03))
	return Vector3.ZERO

# ---------------------------------------------------------------- tana bazasi

## Bo'yalgan tana massivlari (Humanoid._paint natijasi) va yordamchi ma'lumotlar.
# ---------------------------------------------------------------- ayol tanasi
# Barcha maydon/shakl/yuz formulalari erkak tanasi o'lchamlarida yozilgan. Ayol tanasi shu "erkak
# fazosi"ga silliq akslantiriladi (to_m), o'sha yerda quriladi va natija qaytariladi (from_m).
# Balandlik: tayanch nuqtalar bo'yicha bo'lakli chiziq (oyoq, tizza, son, ko'krak, yelka, bo'yin, bosh, ko'z, tepa).
const FY := [[0.0, 0.0], [0.0707, 0.0865], [0.5347, 0.5424], [0.9441, 0.9712], [1.2906, 1.3109], [1.4181, 1.4555],
	[1.4849, 1.5205], [1.5496, 1.5998], [1.656, 1.6986], [1.7664, 1.8101], [2.5, 2.544]]

static func _pl(y: float, a: int, b: int) -> float:
	if y <= FY[0][a]:
		return y - FY[0][a] + FY[0][b]
	for i in range(1, FY.size()):
		if y <= FY[i][a]:
			var t: float = (y - FY[i - 1][a]) / (FY[i][a] - FY[i - 1][a])
			return lerpf(FY[i - 1][b], FY[i][b], t)
	return y - FY[-1][a] + FY[-1][b]

# x: oyoqlar torroq (son 0.1114 -> 0.0906), qo'llar yelkadan tashqariga suriladi (0.1516 -> 0.1919).
static func _gx(ax: float, yf: float) -> float:
	var k := lerpf(0.0906 / 0.1114, 1.0, smoothstep(0.86, 1.0, yf))
	# bosh qismida faqat balandlik siljiydi: yuz shakllari (delta) o'zgarmay qo'llanadi
	return ax * k + 0.0403 * smoothstep(0.05, 0.22, ax) * smoothstep(1.18, 1.36, yf) * (1.0 - smoothstep(1.48, 1.56, yf))

## z: ayol yuzi biroz orqaroq, qo'l o'qi oldinroq (yelka suyagi z -0.0543 -> -0.0654).
static func _dz(axf: float, yf: float) -> float:
	return 0.007 * smoothstep(1.50, 1.56, yf) - 0.0111 * smoothstep(0.08, 0.2, axf) * smoothstep(1.18, 1.36, yf) * (1.0 - smoothstep(1.48, 1.56, yf))

static func to_m(p: Vector3) -> Vector3:
	return Vector3(signf(p.x) * _gx(absf(p.x), p.y), _pl(p.y, 0, 1), p.z + _dz(absf(p.x), p.y))

static func from_m(q: Vector3) -> Vector3:
	var yf := _pl(q.y, 1, 0)
	var t := absf(q.x)
	var lo := 0.0
	var hi := t * 1.3 + 0.01
	for i in 22:   # _gx ax bo'yicha o'suvchi: ikkiga bo'lib topamiz
		var mid := (lo + hi) * 0.5
		if _gx(mid, yf) < t:
			lo = mid
		else:
			hi = mid
	var axf := (lo + hi) * 0.5
	return Vector3(signf(q.x) * axf, yf, q.z - _dz(axf, yf))

static func _map(v: PackedVector3Array, back: bool) -> PackedVector3Array:
	var o := PackedVector3Array()
	o.resize(v.size())
	for i in v.size():
		o[i] = from_m(v[i]) if back else to_m(v[i])
	return o

## Kesh kaliti: ayol qismlari alohida.
static func _k(B: Dictionary, s: String) -> String:
	return ("f:" + s) if B.get("fem", false) else s

static func base(body_mesh: Mesh, sk: Skeleton3D, skin: Skin, fem := false) -> Dictionary:
	var bk := "f" if fem else "m"
	if _bases.has(bk):
		_base = _bases[bk]
		return _base
	var arr: Array = body_mesh.surface_get_arrays(0)
	if fem:
		arr = arr.duplicate()
		arr[Mesh.ARRAY_VERTEX] = _map(arr[Mesh.ARRAY_VERTEX], false)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n := v.size()
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var wts: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / n
	var names := []
	for b in skin.get_bind_count():
		var nm := String(skin.get_bind_name(b))
		if nm == "":
			nm = sk.get_bone_name(skin.get_bind_bone(b))
		names.append(nm)
	# suyak sinfi: 0 bosh, 1 bo'yin, 2 gavda, 3 qo'l, 4 kaft, 5 oyoq, 6 oyoq panjasi
	var cls := PackedByteArray()
	cls.resize(n)
	var arm_s := PackedFloat32Array()
	arm_s.resize(n)
	var sh := sk.get_bone_global_rest(sk.find_bone("upperarm_l")).origin
	var wr := sk.get_bone_global_rest(sk.find_bone("hand_l")).origin
	if fem:
		sh = to_m(sh)
		wr = to_m(wr)
	for i in n:
		var best := 0
		var bw := -1.0
		for k in per:
			if wts[i * per + k] > bw:
				bw = wts[i * per + k]
				best = bones[i * per + k]
		var nm: String = names[best] if best < names.size() else ""
		var c := 2
		if nm == "Head":
			c = 0
		elif nm == "neck_01":
			c = 1
		elif nm.begins_with("upperarm") or nm.begins_with("lowerarm"):
			c = 3
		elif nm.begins_with("hand") or nm.begins_with("thumb") or nm.begins_with("index") or nm.begins_with("middle") or nm.begins_with("ring") or nm.begins_with("pinky"):
			c = 4
		elif nm.begins_with("thigh") or nm.begins_with("calf"):
			c = 5
		elif nm.begins_with("foot") or nm.begins_with("ball"):
			c = 6
		cls[i] = c
		var p := v[i]
		var q := Vector3(absf(p.x), p.y, p.z)
		arm_s[i] = (q - sh).dot(wr - sh) / (wr - sh).length_squared()
	# payvand: UV choklari bo'yicha bir xil nuqtadagi uchlar bitta guruh (silliqlash va normal uchun)
	var key := {}
	var grp := PackedInt32Array()
	grp.resize(n)
	var gpos := PackedVector3Array()
	for i in n:
		var kk := Vector3i(roundi(v[i].x * 20000.0), roundi(v[i].y * 20000.0), roundi(v[i].z * 20000.0))
		if not key.has(kk):
			key[kk] = gpos.size()
			gpos.append(v[i])
		grp[i] = key[kk]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var adj := []
	adj.resize(gpos.size())
	for g in gpos.size():
		adj[g] = PackedInt32Array()
	for t in range(0, idx.size(), 3):
		for e in 3:
			var a := grp[idx[t + e]]
			var b := grp[idx[t + (e + 1) % 3]]
			if not (adj[a] as PackedInt32Array).has(b):
				(adj[a] as PackedInt32Array).append(b)
				(adj[b] as PackedInt32Array).append(a)
	# guruh normali (choklarda yorilmasin)
	var nr: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var gn := PackedVector3Array()
	gn.resize(gpos.size())
	for i in n:
		gn[grp[i]] += nr[i]
	for g in gn.size():
		gn[g] = gn[g].normalized()
	_base = {"arr": arr, "n": n, "per": per, "cls": cls, "arm_s": arm_s, "grp": grp, "gpos": gpos, "adj": adj, "gn": gn, "fem": fem}
	_bases[bk] = _base
	return _base

# ---------------------------------------------------------------- kiyim, soch, soqol maydonlari

## Kiyim/soch uslublari (geometriya qismi). Nomlar va narxlar hero.gd da.
const TOPS := {
	"futbolka": {"sleeve": 0.33, "neck": "crew", "hem": 0.90, "off": 0.009, "loose": 0.012, "smooth": 22, "r_arm": 0.06, "r_cuff": 0.06, "box_x": 0.15, "box_z": 0.106},
	"polo": {"sleeve": 0.31, "neck": "collar", "hem": 0.89, "off": 0.009, "loose": 0.012, "smooth": 22, "r_arm": 0.058, "r_cuff": 0.058, "box_x": 0.152, "box_z": 0.108},
	"koylak": {"sleeve": 0.985, "neck": "collar_v", "hem": 0.875, "off": 0.009, "loose": 0.014, "smooth": 22, "r_arm": 0.054, "r_cuff": 0.046, "box_x": 0.155, "box_z": 0.11},
	"sviter": {"sleeve": 0.975, "neck": "crew", "hem": 0.905, "off": 0.014, "loose": 0.006, "smooth": 24, "r_arm": 0.056, "r_cuff": 0.044, "box_x": 0.158, "box_z": 0.114},
	"xudi": {"sleeve": 0.985, "neck": "hood", "hem": 0.875, "off": 0.019, "loose": 0.01, "smooth": 26, "r_arm": 0.064, "r_cuff": 0.048, "box_x": 0.17, "box_z": 0.125},
	"kurtka": {"sleeve": 0.99, "neck": "collar", "hem": 0.86, "off": 0.024, "loose": 0.012, "smooth": 26, "r_arm": 0.07, "r_cuff": 0.056, "box_x": 0.18, "box_z": 0.132},
}
const BOTTOMS := {
	"jinsi": {"waist": 1.0, "hem": 0.072, "off": 0.007, "loose": 0.004, "smooth": 14, "r_knee": 0.066, "r_ankle": 0.061},
	"klassik": {"waist": 1.005, "hem": 0.062, "off": 0.009, "loose": 0.004, "smooth": 14, "r_knee": 0.07, "r_ankle": 0.066},
	"sport": {"waist": 1.0, "hem": 0.085, "off": 0.011, "loose": 0.0, "smooth": 14, "r_knee": 0.07, "r_ankle": 0.05},
	"shorti": {"waist": 1.0, "hem": 0.47, "off": 0.009, "loose": 0.004, "smooth": 12, "r_knee": 0.075, "r_ankle": 0.075},
}
const SHOES := {
	"krossovka": {"top": 0.108, "off": 0.011, "smooth": 6, "w": 0.052, "h": 0.106, "toe_h": 0.055, "tip": 2.2, "toe": 0.0},
	"tufli": {"top": 0.088, "off": 0.007, "smooth": 6, "w": 0.046, "h": 0.088, "toe_h": 0.042, "tip": 1.7, "toe": 0.018},
	"kedi": {"top": 0.098, "off": 0.008, "smooth": 6, "w": 0.049, "h": 0.096, "toe_h": 0.048, "tip": 2.6, "toe": 0.004},
}
## Soch: qalinlik (tepada, yonda, orqada), chiziq siljishi, uzunlik orqada, jingalak.
const HAIR := {
	"kal": {},
	"kalta": {"top": 0.004, "side": 0.003, "back": 0.003, "line": 0.0},
	"klassik": {"top": 0.013, "side": 0.007, "back": 0.006, "line": 0.0, "part": 1.0},
	"fade": {"top": 0.016, "side": 0.0015, "back": 0.0015, "line": 0.0, "fade": 1.0},
	"tepasi_uzun": {"top": 0.03, "side": 0.006, "back": 0.006, "line": 0.0, "quiff": 1.0},
	"jingalak": {"top": 0.022, "side": 0.016, "back": 0.016, "line": 0.003, "curl": 1.0},
	"uzun": {"top": 0.018, "side": 0.016, "back": 0.022, "line": -0.004, "long": 1.0},
	"harbiy": {"top": 0.0025, "side": 0.002, "back": 0.002, "line": 0.0},
	"yon_taroq": {"top": 0.02, "side": 0.008, "back": 0.007, "line": 0.0, "part": 1.0},
	"orqaga": {"top": 0.02, "side": 0.007, "back": 0.008, "line": 0.0, "slick": 1.0},
	"andercut": {"top": 0.026, "side": 0.0015, "back": 0.0015, "line": 0.0, "fade": 1.0, "slick": 1.0},
	"kirpi": {"top": 0.012, "side": 0.005, "back": 0.005, "line": 0.0, "spiky": 1.0},
	"oldinga": {"top": 0.016, "side": 0.007, "back": 0.007, "line": 0.0, "fwd": 1.0},
	"jingalak_kalta": {"top": 0.012, "side": 0.008, "back": 0.008, "line": 0.002, "curl": 1.0},
	"tolqin": {"top": 0.02, "side": 0.012, "back": 0.014, "line": 0.0, "wave": 1.0},
	# qizlar: "drape" tutamlari yelkagacha va undan pastga tushadi (len), "tie" bog'lash nuqtasi
	"kare": {"top": 0.014, "side": 0.012, "back": 0.012, "line": -0.002, "long": 1.0, "drape": 1.0, "len": 0.15},
	"yelkagacha": {"top": 0.014, "side": 0.012, "back": 0.014, "line": -0.003, "long": 1.0, "drape": 1.0, "len": 0.25},
	"uzun_tekis": {"top": 0.014, "side": 0.012, "back": 0.016, "line": -0.003, "long": 1.0, "drape": 1.0, "len": 0.40},
	"uzun_jingalak": {"top": 0.02, "side": 0.018, "back": 0.02, "line": -0.002, "long": 1.0, "drape": 1.0, "len": 0.34, "curl": 1.0},
	"ot_dumi": {"top": 0.007, "side": 0.005, "back": 0.006, "line": 0.0, "drape": 1.0, "len": 0.30, "tie": Vector3(0, 1.712, -0.112)},
	"tugun": {"top": 0.007, "side": 0.005, "back": 0.006, "line": 0.0, "drape": 1.0, "len": 0.0, "tie": Vector3(0, 1.775, -0.085)},
}

## Uzun soch tutami markaz chizig'i: ildizdan og'irlik bilan pastga, bosh va yelkadan tashqarida.
## Hammasi erkak fazosida (bosh markazi ~ (0, 1.69, -0.005)).
static func _strand(p: Vector3, n: Vector3, spec: Dictionary, rng: RandomNumberGenerator, segs: int) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var hc := Vector3(0, 1.69, -0.008)
	var c := p + n * 0.002
	pts.append(c)
	var L: float = float(spec["len"]) * rng.randf_range(0.85, 1.1)
	var tie = spec.get("tie", null)
	var sx := signf(p.x) if absf(p.x) > 0.002 else (1.0 if rng.randf() < 0.5 else -1.0)
	var dir := (n * 0.3 + Vector3(0, -0.4, -0.3)).normalized()
	if p.z > -0.03:
		dir = Vector3(sx * 0.8, -0.15, -0.55).normalized()   # oldingi soch o'rtadan ajralib, yuzni o'rab tushadi
	var fo := rng.randf() * 0.01   # yuz yonidagi tolalar bitta tekislikka yig'ilmasin
	var on_head := tie != null
	var bun_a := rng.randf() * TAU
	var total := 0.0
	var budget := L + (((tie as Vector3) - p).length() if tie != null else 0.0) + (0.12 if tie != null and L == 0.0 else 0.0)
	var step := maxf(budget / segs, 0.006)
	for i in segs:
		if on_head:
			var to := (tie as Vector3) - c
			if to.length() < step * 1.2:
				c = tie
				on_head = false
				dir = Vector3(0, -0.6, -0.6).normalized()
			else:
				dir = to.normalized()
				c += dir * step
				var r := (c - hc).length()   # bosh sirtida qoladi
				c = hc + (c - hc) / r * maxf(r, (p - hc).length())
		elif tie != null and L == 0.0:
			# tugun: bog'lash nuqtasi atrofida halqa
			bun_a += 0.9
			c = (tie as Vector3) + Vector3(cos(bun_a) * 0.032, sin(bun_a) * 0.028, -0.025 + sin(bun_a * 0.5) * 0.012)
		else:
			dir = (dir + Vector3(0, -0.35, -0.04)).normalized()
			if spec.has("curl"):
				dir = dir.rotated(Vector3.UP, sin(total * 70.0 + rng.randf()) * 0.5)
			c += dir * step
			# bosh, bo'yin va yelka/orqa tashqarisida
			var r := (c - hc).length()
			if c.y > 1.58 and r < 0.104:
				c = hc + (c - hc) / maxf(r, 0.001) * 0.104
			if c.z > -0.035 and c.y > 1.5 and c.y < 1.765 and absf(c.x) < 0.092:
				c.x = sx * (0.092 + fo)   # yuz ochiq qoladi
			if c.y <= 1.6:
				var ax := 0.07 if c.y > 1.5 else lerpf(0.07, 0.19, smoothstep(1.5, 1.42, c.y))
				var az := 0.07 if c.y > 1.5 else lerpf(0.07, 0.13, smoothstep(1.5, 1.38, c.y))
				var cz := -0.035
				var e := Vector2(c.x / ax, (c.z - cz) / az)
				if e.length() < 1.04:
					e = e.normalized() * 1.04
					c.x = e.x * ax
					c.z = e.y * az + cz
				if c.y < 1.55:
					c.z = minf(c.z, cz - az * 0.6)   # yelkadan pastda orqaga yotadi
			total += step
		pts.append(c)
	return pts
const BEARD := {
	"yoq": {},
	"moylov": {"off": 0.004},
	"echki": {"off": 0.005},
	"kalta": {"off": 0.0045},
	"qalin": {"off": 0.011},
}

static func _neck_ang(p: Vector3) -> float:
	# 0 oldinda, 1 orqada
	return clampf(0.5 - 0.5 * (p.z - 0.0) / maxf(Vector2(p.x, p.z).length(), 0.001), 0.0, 1.0)

## Ustki kiyim maydoni: musbat = kiyim ichida (metrda taxminan). term: 0 yoqa, 1 etak, 2 yeng.
static func _top_field(p: Vector3, c: int, s: float, spec: Dictionary) -> Vector2:
	if c == 0 or c == 4:
		return Vector2(-1.0, 0)
	var back := _neck_ang(Vector3(p.x, p.y, p.z + 0.02))
	var ny := lerpf(1.468, 1.515, pow(back, 0.7))
	var nk: String = spec["neck"]
	if nk == "collar_v":
		ny -= 0.05 * exp(-pow(p.x / 0.03, 2.0)) * (1.0 - back)
	elif nk == "hood":
		ny -= 0.008
	var r := Vector2(p.x, p.z + 0.02).length()
	var neck := maxf(ny - p.y, r - 0.088)
	var hem := p.y - float(spec["hem"])
	var sl := 1.0
	if c == 3:
		sl = (float(spec["sleeve"]) - s) * 0.49
	var m := minf(neck, minf(hem, sl))
	var term := 0 if m == neck else (1 if m == hem else 2)
	return Vector2(m, term)

static func _bot_field(p: Vector3, c: int, spec: Dictionary) -> Vector2:
	if c == 0 or c == 1 or c == 3 or c == 4 or c == 6:
		if c != 6:
			return Vector2(-1.0, 0)
	var back := _neck_ang(Vector3(p.x, p.y, p.z + 0.04))
	var wy := float(spec["waist"]) - 0.02 * (1.0 - back)
	var w := wy - p.y
	var h := p.y - float(spec["hem"])
	return Vector2(minf(w, h), 0 if w < h else 1)

static func _shoe_field(p: Vector3, c: int, spec: Dictionary) -> Vector2:
	if c != 6 and c != 5:
		return Vector2(-1.0, 0)
	var top := float(spec["top"]) + 0.012 * clampf((-p.z - 0.05) / 0.05, 0.0, 1.0)   # tovonda biroz baland
	return Vector2(top - p.y, 0)

## Soch chizig'i balandligi bosh atrofidagi burchak bo'yicha (0 oldi, 1 orqa).
static func _hair_line(p: Vector3, spec: Dictionary) -> float:
	var a := _neck_ang(Vector3(p.x, p.y, p.z + 0.005))
	var y: float
	if a < 0.22:
		y = lerpf(1.757, 1.738, a / 0.22)
	elif a < 0.5:
		y = lerpf(1.738, 1.712, (a - 0.22) / 0.28)
	elif a < 0.75:
		y = lerpf(1.712, 1.66, (a - 0.5) / 0.25)
	else:
		y = lerpf(1.66, 1.625 - (0.05 if spec.has("long") else 0.0), (a - 0.75) / 0.25)
	return y + float(spec.get("line", 0.0))

static func _hair_field(p: Vector3, c: int, spec: Dictionary) -> Vector2:
	if spec.is_empty() or (c != 0 and c != 1):
		return Vector2(-1.0, 0)
	var t := p.y - _hair_line(p, spec)
	# quloqlar ochiq
	var ear := maxf(maxf(absf(Vector2(absf(p.x) - 0.084, p.y - 1.69).length()) - 0.032, 0.0), 0.0)
	if absf(p.x) > 0.062 and p.y < 1.728 and absf(p.z + 0.012) < 0.04 and not spec.has("long"):
		t = minf(t, -0.01 + ear * 0.0)
	return Vector2(t, 0)

static func _hair_thick(p: Vector3, spec: Dictionary) -> float:
	var a := _neck_ang(Vector3(p.x, p.y, p.z + 0.005))
	var up := clampf((p.y - 1.73) / 0.06, 0.0, 1.0)
	var side := float(spec["side"])
	var back := float(spec["back"])
	var th := lerpf(lerpf(side, back, smoothstep(0.4, 0.9, a)), float(spec["top"]), up)
	if spec.has("quiff"):
		th += 0.036 * pow(clampf(1.0 - a / 0.5, 0.0, 1.0), 0.7) * smoothstep(1.72, 1.78, p.y)
	if spec.has("fade"):
		th = lerpf(0.0015, float(spec["top"]), smoothstep(1.735, 1.77, p.y))
	if spec.has("curl"):
		th += 0.005 * (sin(p.x * 210.0) * sin(p.y * 190.0 + p.z * 170.0))
	if spec.has("long"):
		th += 0.012 * smoothstep(0.55, 1.0, a) * clampf((1.70 - p.y) / 0.08, 0.0, 1.0)
	return maxf(th, 0.0012)

static func _beard_field(p: Vector3, c: int, kind: String) -> Vector2:
	if kind == "yoq" or kind == "" or (c != 0 and c != 1):
		return Vector2(-1.0, 0)
	var ax := absf(p.x)
	# lab ochiq qoladi
	var lip := Vector2(p.x / 0.024, (p.y - 1.615) / 0.0085).length() - 1.0
	var must_front := p.z - 0.035
	var mo := minf(minf(0.03 - ax, minf(p.y - 1.621, 1.638 - p.y)), must_front) * 1.0
	mo = minf(mo, lip * 0.01 + 0.004)
	if kind == "moylov":
		return Vector2(minf(mo, 0.004 - maxf(0.0, -lip) * 0.0), 0)
	var chin := minf(minf(0.027 - ax, 1.612 - p.y), minf(p.y - 1.565, must_front + 0.01))
	chin = minf(chin, lip * 0.01)
	if kind == "echki":
		return Vector2(maxf(mo, chin), 0)
	# to'liq soqol: yonoqdan pastda, quloq oldidan iyakgacha
	var top := 1.66 - ax * 0.25
	var full := minf(top - p.y, p.y - (1.552 if kind == "qalin" else 1.562) + 0.03 * clampf(p.z / 0.06, 0.0, 1.0))
	full = minf(full, p.z + 0.02)
	full = minf(full, lip * 0.01)
	full = minf(full, 0.084 - ax)
	return Vector2(maxf(full, mo), 0)

# ---------------------------------------------------------------- qobiq yasash

## Taubin silliqlash (kichraymaydi): guruh pozitsiyalari ustida, faqat mask=true guruhlar siljiydi.
static func _smooth(pos: PackedVector3Array, adj: Array, mask: PackedFloat32Array, iters: int) -> PackedVector3Array:
	var p := pos.duplicate()
	for it in iters * 2:
		var lam := 0.5 if it % 2 == 0 else -0.53
		var q := p.duplicate()
		for g in p.size():
			if mask[g] <= 0.0:
				continue
			var nb: PackedInt32Array = adj[g]
			if nb.is_empty():
				continue
			var s := Vector3.ZERO
			for j in nb:
				s += p[j]
			q[g] = p[g] + ((s / float(nb.size())) - p[g]) * lam * mask[g]
		p = q
	return p

## Umumiy qobiq: field(i) -> Vector2(qiymat, chegara turi), thick(i, p) -> qalinlik.
## rim: etak ichki chekkasi chuqurligi. opts: "collar" (yoqa turi 0 chegarasida tik lenta), "sole".
static func _shell(B: Dictionary, field: PackedFloat32Array, term: PackedByteArray, thick: PackedFloat32Array, smooth: int, opts := {}) -> ArrayMesh:
	var arr: Array = B["arr"]
	var n: int = B["n"]
	var per: int = B["per"]
	var grp: PackedInt32Array = B["grp"]
	var gpos: PackedVector3Array = B["gpos"]
	var gn: PackedVector3Array = B["gn"]
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var wts: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	# guruh bo'yicha maydon (eng katta qiymat) va silliqlash niqobi
	var gf := PackedFloat32Array()
	gf.resize(gpos.size())
	gf.fill(-9.0)
	var gt := PackedFloat32Array()
	gt.resize(gpos.size())
	for i in n:
		var g := grp[i]
		if field[i] > gf[g]:
			gf[g] = field[i]
		gt[g] = maxf(gt[g], thick[i])
	# chegaraga yaqin joylar kam silliqlanadi: etak chizig'i tana ustida qoladi
	var mask := PackedFloat32Array()
	mask.resize(gpos.size())
	for g in gpos.size():
		mask[g] = clampf(gf[g] / 0.03, 0.0, 1.0)
	var sp := _smooth(gpos, B["adj"], mask, smooth) if smooth > 0 else gpos
	# silliqlangan sirt tanadan ichkariga kirmasin (mushaklar kiyimni teshmasin)
	for g in sp.size():
		var d := (sp[g] - gpos[g]).dot(gn[g])
		if d < 0.0:
			sp[g] -= gn[g] * d
	# silliqlangan normal: qo'shni yuzlar bo'yicha qayta hisob (silliq sirtga mos)
	var sn := PackedVector3Array()
	sn.resize(gpos.size())
	for t in range(0, idx.size(), 3):
		var a := grp[idx[t]]
		var b := grp[idx[t + 1]]
		var c := grp[idx[t + 2]]
		var fn := (sp[b] - sp[a]).cross(sp[c] - sp[a])
		sn[a] += fn
		sn[b] += fn
		sn[c] += fn
	for g in sn.size():
		sn[g] = sn[g].normalized() if sn[g].length_squared() > 0.0 else gn[g]
	# qalinlik + kiyim shakli (shim pochasi tik tushadi, poyabzal qolipi, ko'ylak etagi)
	var cls: PackedByteArray = B["cls"]
	var gcls := PackedByteArray()
	gcls.resize(gpos.size())
	for i in n:
		gcls[grp[i]] = cls[i]
	var mode: String = opts.get("mode", "")
	var spec: Dictionary = opts.get("spec", {})
	var gq := PackedVector3Array()
	gq.resize(gpos.size())
	for g in gpos.size():
		var q: Vector3 = sp[g] + sn[g] * gt[g]
		if mode != "" and gf[g] > -0.05:
			q = _shape(q, gpos[g], gcls[g], mode, spec)
		gq[g] = q
	# shakldan keyingi normal
	var sn2 := PackedVector3Array()
	sn2.resize(gpos.size())
	for t in range(0, idx.size(), 3):
		var a := grp[idx[t]]
		var b := grp[idx[t + 1]]
		var c := grp[idx[t + 2]]
		var fn := (gq[b] - gq[a]).cross(gq[c] - gq[a])
		sn2[a] += fn
		sn2[b] += fn
		sn2[c] += fn
	var outp := PackedVector3Array()
	outp.resize(n)
	var outn := PackedVector3Array()
	outn.resize(n)
	for i in n:
		var g := grp[i]
		outp[i] = gq[g]
		outn[i] = sn2[g].normalized() if sn2[g].length_squared() > 0.0 else sn[g]
	# kesish: maydon 0 chizig'i bo'yicha uchburchaklarni bo'lish
	var P := PackedVector3Array()
	var N := PackedVector3Array()
	var U := PackedVector2Array()
	var BO := PackedInt32Array()
	var WE := PackedFloat32Array()
	var C0 := PackedFloat32Array()   # dam olish holati pozitsiyasi + chegaragacha masofa (0..1)
	var I := PackedInt32Array()
	var remap := {}
	var edges := []      # [a_new, b_new, term]
	var cut_cache := {}
	var add_v := func(i: int) -> int:
		if remap.has(i):
			return remap[i]
		var k := P.size()
		P.append(outp[i])
		N.append(outn[i])
		U.append(uv[i])
		for j in per:
			BO.append(bones[i * per + j])
			WE.append(wts[i * per + j])
		C0.append_array([v[i].x, v[i].y, v[i].z, clampf(field[i] / 0.025, 0.0, 1.0)])
		remap[i] = k
		return k
	var add_cut := func(a: int, b: int) -> int:
		# a ichida, b tashqarida
		var ck := Vector2i(mini(a, b), maxi(a, b))
		if cut_cache.has(ck):
			return cut_cache[ck]
		var t: float = field[a] / (field[a] - field[b])
		var k := P.size()
		P.append(outp[a].lerp(outp[b], t))
		N.append(outn[a].lerp(outn[b], t).normalized())
		U.append(uv[a].lerp(uv[b], t))
		var src := a if t < 0.5 else b
		for j in per:
			BO.append(bones[src * per + j])
			WE.append(wts[src * per + j])
		var rp := v[a].lerp(v[b], t)
		C0.append_array([rp.x, rp.y, rp.z, 0.0])
		cut_cache[ck] = k
		return k
	for t in range(0, idx.size(), 3):
		var ia := idx[t]
		var ib := idx[t + 1]
		var ic := idx[t + 2]
		var ins := [field[ia] >= 0.0, field[ib] >= 0.0, field[ic] >= 0.0]
		var cnt := int(ins[0]) + int(ins[1]) + int(ins[2])
		if cnt == 0:
			continue
		if cnt == 3:
			I.append_array([add_v.call(ia), add_v.call(ib), add_v.call(ic)])
			continue
		var tri := [ia, ib, ic]
		# aylantiramiz: yolg'iz uch birinchi bo'lsin
		var lone := 0
		for k in 3:
			if (cnt == 1 and ins[k]) or (cnt == 2 and not ins[k]):
				lone = k
		var a: int = tri[lone]
		var b: int = tri[(lone + 1) % 3]
		var c: int = tri[(lone + 2) % 3]
		if cnt == 1:
			var na: int = add_v.call(a)
			var ab: int = add_cut.call(a, b)
			var ac: int = add_cut.call(a, c)
			I.append_array([na, ab, ac])
			edges.append([ab, ac, term[b]])
		else:
			# a tashqarida, b va c ichida
			var nb: int = add_v.call(b)
			var nc: int = add_v.call(c)
			var ba: int = add_cut.call(b, a)
			var ca: int = add_cut.call(c, a)
			I.append_array([nb, nc, ca, nb, ca, ba])
			edges.append([ca, ba, term[a]])
	# etak: ichkariga qaytuvchi chekka (kiyim qalinligi ko'rinadi, tana tirqishdan ko'rinmaydi)
	var rim: float = opts.get("rim", 0.012)
	var collar: Dictionary = opts.get("collar", {})
	for e in edges:
		var a: int = e[0]
		var b: int = e[1]
		var tp: int = e[2]
		var ds := []
		for k in [a, b]:
			var q := P.size()
			var np := P[k] - N[k] * rim
			var nn := N[k]
			if collar.has(tp):
				# yoqa lentasi: yuqoriga va biroz tashqariga
				var hgt: float = collar[tp]
				var rp := Vector3(C0[k * 4], C0[k * 4 + 1], C0[k * 4 + 2])
				var out := Vector3(rp.x, 0, rp.z + 0.02).normalized()
				var front := clampf(1.0 - _neck_ang(Vector3(rp.x, 0, rp.z + 0.02)) * 2.2, 0.0, 1.0)
				np = P[k] + Vector3(0, hgt * (1.0 - 0.6 * front), 0) + out * (0.006 + 0.008 * front)
			P.append(np)
			N.append(nn)
			U.append(U[k])
			for j in per:
				BO.append(BO[k * per + j])
				WE.append(WE[k * per + j])
			C0.append_array([C0[k * 4], C0[k * 4 + 1], C0[k * 4 + 2], -1.0 if collar.has(tp) else -0.5])
			ds.append(q)
		# ikki tomonlama: kesilgan qirralar yo'nalishi har xil bo'lishi mumkin
		I.append_array([a, ds[0], b, b, ds[0], ds[1]])
		I.append_array([a, b, ds[0], b, ds[1], ds[0]])
	var out_arr := []
	out_arr.resize(Mesh.ARRAY_MAX)
	out_arr[Mesh.ARRAY_VERTEX] = P
	out_arr[Mesh.ARRAY_NORMAL] = N
	out_arr[Mesh.ARRAY_TEX_UV] = U
	out_arr[Mesh.ARRAY_BONES] = BO
	out_arr[Mesh.ARRAY_WEIGHTS] = WE
	out_arr[Mesh.ARRAY_CUSTOM0] = C0
	out_arr[Mesh.ARRAY_INDEX] = I
	return _with_shapes(out_arr, per, true, false, B.get("fem", false))

static func _smax(a: float, b: float, k: float) -> float:
	return 0.5 * (a + b + sqrt((a - b) * (a - b) + k * k)) - 0.5 * k * 0.0

## Kiyim shakli: tanadan olingan qobiqni kiyimning o'z shakliga keltiradi.
static func _shape(q: Vector3, p0: Vector3, c: int, mode: String, spec: Dictionary) -> Vector3:
	var side := 1.0 if p0.x >= 0.0 else -1.0
	if mode == "shoe":
		var cx := side * 0.0906
		var zh := -0.122
		var zt := 0.152 + float(spec.get("toe", 0.0))
		var u := clampf((q.z - zh) / (zt - zh), 0.0, 1.0)
		var wb := float(spec.get("w", 0.05))
		var w := lerpf(0.036, 0.043, smoothstep(0.0, 0.35, u))
		w = lerpf(w, wb, smoothstep(0.35, 0.68, u))
		if u > 0.68:
			var k := (u - 0.68) / 0.32
			w = wb * sqrt(maxf(0.0, 1.0 - pow(k, float(spec.get("tip", 2.4)))))
		var top := float(spec.get("h", 0.104))
		var hh := lerpf(top, float(spec.get("toe_h", 0.05)), smoothstep(0.36, 0.82, u))
		if u > 0.82:
			hh *= sqrt(maxf(0.0, 1.0 - pow((u - 0.82) / 0.18, 2.0))) * 0.5 + 0.5
		var yc := hh * 0.5
		var d := Vector2((q.x - cx) / maxf(w, 0.004), (q.y - yc) / maxf(hh * 0.5, 0.004))
		var a := atan2(d.y, d.x)
		var ne := 3.0
		var rb := 1.0 / pow(pow(absf(cos(a)), ne) + pow(absf(sin(a)), ne), 1.0 / ne)
		var t := Vector3(cx + cos(a) * rb * w, yc + sin(a) * rb * hh * 0.5, q.z + 0.012 * smoothstep(0.75, 1.0, u))
		t.y = maxf(t.y, -0.002)
		# to'piq atrofi: asl shakl (oyoq kiyim og'zi to'piqni o'raydi)
		var keep := smoothstep(0.055, 0.1, p0.y) * (1.0 - smoothstep(0.3, 0.45, u))
		return t.lerp(q, keep)
	if mode == "bot":
		if p0.y > 0.86 or c == 6:
			return q
		var cz: float
		if p0.y > 0.542:
			cz = -0.036
		else:
			cz = lerpf(-0.0875, -0.036, (p0.y - 0.0865) / 0.4559)
		var ctr := Vector2(side * 0.0906, cz + 0.012)
		var dd := Vector2(q.x, q.z) - ctr
		var r := dd.length()
		var knee := float(spec.get("r_knee", 0.064))
		var ank := float(spec.get("r_ankle", 0.06))
		var R := lerpf(ank, knee, smoothstep(0.08, 0.5, p0.y))
		R *= 1.0 - smoothstep(0.62, 0.86, p0.y)        # songa yaqinlashganda tana shakli
		# ichki tomonda (ikki oyoq orasi) kamroq
		var inner := clampf(-dd.x * side / maxf(r, 0.001), 0.0, 1.0)
		R *= 1.0 - inner * 0.18
		if r < R and r > 0.0001:
			var nr := lerpf(r, R, 0.92)
			dd = dd / r * nr
		return Vector3(ctr.x + dd.x, q.y, ctr.y + dd.y)
	if mode == "top":
		if c == 3:
			var ax := Vector2(q.y - 1.4555, q.z + 0.07)
			var r := ax.length()
			var s := (absf(p0.x) - 0.1919) / 0.4913
			var R := lerpf(float(spec.get("r_arm", 0.05)), float(spec.get("r_cuff", 0.043)), clampf(s, 0.0, 1.0))
			if s < float(spec["sleeve"]) and r < R and r > 0.0001:
				ax = ax / r * lerpf(r, R, 0.85)
			return Vector3(q.x, 1.4555 + ax.x, ax.y - 0.07)
		if c == 2 and p0.y < 1.22:
			var bx := float(spec.get("box_x", 0.15))
			var bz := float(spec.get("box_z", 0.108))
			var e := Vector2(q.x / bx, (q.z + 0.005) / bz)
			var r := e.length()
			var k := 1.0 - smoothstep(1.08, 1.22, p0.y)
			if r < 1.0 and r > 0.0001:
				e = e / r * lerpf(r, 1.0, 0.8 * k)
			return Vector3(e.x * bx, q.y, e.y * bz - 0.005)
	return q

## Massivga yuz blend shape'larini qo'shib ArrayMesh qaytaradi.
## brows: qosh meshi (qosh qalinligi faqat unga ta'sir qiladi: tasma o'rta chizig'idan cho'ziladi).
## fem: massiv erkak fazosida; shakllar shu yerda hisoblanadi, uchlar ayol tanasiga qaytariladi.
## shortcut: fem da normallar qayta akslantirilmaydi (siljish kichik), yorug'lik xato ko'rinsa Yakobian bilan aylantirish.
static func _with_shapes(a: Array, per: int, shapes := true, brows := false, fem := false) -> ArrayMesh:
	var am := ArrayMesh.new()
	var fmt := 0
	if a[Mesh.ARRAY_CUSTOM0] != null:
		fmt = Mesh.ARRAY_FORMAT_CUSTOM0 | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	if per == 8:
		fmt |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	# ayol: asos bir marta qaytariladi; boshda akslantirish deyarli siljish, deltalar o'zicha qo'shiladi
	var pf: PackedVector3Array = _map(a[Mesh.ARRAY_VERTEX], true) if fem else a[Mesh.ARRAY_VERTEX]
	var bs := []
	if shapes:
		# NORMALIZED + asl normallar: RELATIVE'dagi nol normal-delta siqilgan (octahedral)
		# formatda nol bo'lmay qoladi va yuz yorug'ligini buzadi
		am.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
		var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var head := false
		for p in pv:
			if p.y > 1.5:
				head = true
				break
		var mid := {}
		if head and brows:
			# har 4 mm x bo'lagi uchun qosh tasmasining o'rta balandligi
			var sum := {}
			for p in pv:
				if p.y < BROW_Y:
					continue   # kipriklar (shu meshda) qimirlamaydi
				var bk := int(floor(p.x / 0.004))
				sum[bk] = (sum.get(bk, Vector2.ZERO) as Vector2) + Vector2(p.y, 1.0)
			for bk in sum:
				# qo'shni bo'laklar bilan silliqlash: o'rta chiziq zinapoya bo'lmasin
				var acc := Vector2.ZERO
				for o in [-1, 0, 1]:
					acc += sum.get(bk + o, Vector2.ZERO)
				mid[bk] = acc.x / acc.y
		if head:
			for f in FACE:
				am.add_blend_shape(StringName(f[0]))
				var sa := []
				sa.resize(Mesh.ARRAY_MAX)
				var q := PackedVector3Array()
				q.resize(pv.size())
				for i in pv.size():
					var p := pv[i]
					if f[0] == "brow_t":
						var bm = mid.get(int(floor(p.x / 0.004)))
						q[i] = Vector3(0, (p.y - float(bm)) * 0.55, 0) if brows and bm != null and p.y >= BROW_Y else Vector3.ZERO
					else:
						q[i] = warp(p, f[0]) if p.y > 1.5 else Vector3.ZERO
				for i in pv.size():
					q[i] += pf[i]
				sa[Mesh.ARRAY_VERTEX] = q
				sa[Mesh.ARRAY_NORMAL] = a[Mesh.ARRAY_NORMAL]
				if a[Mesh.ARRAY_TANGENT] != null:
					sa[Mesh.ARRAY_TANGENT] = a[Mesh.ARRAY_TANGENT]
				bs.append(sa)
	if fem:
		a = a.duplicate()
		a[Mesh.ARRAY_VERTEX] = pf
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, bs, {}, fmt)
	return am

## Kiyim/soch qobig'i keshdan yoki yangidan. kind: "top"/"bot"/"shoe"/"hair"/"beard", style: uslub.
static func shell(B: Dictionary, kind: String, style: String) -> ArrayMesh:
	var key := _k(B, kind + ":" + style)
	var hit := _cget(_shells, key)
	if not hit.is_empty():
		return hit[0]
	var n: int = B["n"]
	var v: PackedVector3Array = (B["arr"] as Array)[Mesh.ARRAY_VERTEX]
	var cls: PackedByteArray = B["cls"]
	var arm_s: PackedFloat32Array = B["arm_s"]
	var f := PackedFloat32Array()
	f.resize(n)
	var tm := PackedByteArray()
	tm.resize(n)
	var th := PackedFloat32Array()
	th.resize(n)
	var smooth := 8
	var opts := {}
	var spec: Dictionary
	match kind:
		"top":
			spec = TOPS.get(style, TOPS["futbolka"])
			if B.get("fem", false):
				# qiz qo'li ingichka: yeng trubasi kichikroq (aks holda keng yeng qanotdek yassilanadi)
				spec = spec.duplicate()
				spec["r_arm"] = float(spec["r_arm"]) * 0.9
				spec["r_cuff"] = float(spec["r_cuff"]) * 0.9
			smooth = spec["smooth"]
			var nk: String = spec["neck"]
			if nk == "collar" or nk == "collar_v":
				opts["collar"] = {0: 0.03}
			elif nk == "hood":
				opts["collar"] = {0: 0.05}
			opts["rim"] = 0.007
			opts["mode"] = "top"
			opts["spec"] = spec
		"bot":
			spec = BOTTOMS.get(style, BOTTOMS["jinsi"])
			smooth = spec["smooth"]
			opts["rim"] = 0.007
			opts["mode"] = "bot"
			opts["spec"] = spec
		"shoe":
			spec = SHOES.get(style, SHOES["krossovka"])
			smooth = spec["smooth"]
			opts["rim"] = 0.01
			opts["mode"] = "shoe"
			opts["spec"] = spec
		"hair":
			spec = HAIR.get(style, {})
			smooth = 3
			opts["rim"] = 0.004
		"beard":
			spec = BEARD.get(style, {})
			smooth = 2
			opts["rim"] = 0.003
	for i in n:
		var p := v[i]
		var r := Vector2(-1, 0)
		match kind:
			"top":
				r = _top_field(p, cls[i], arm_s[i], spec)
				var loose := float(spec["loose"]) * clampf((1.15 - p.y) / 0.25, 0.0, 1.0)
				th[i] = float(spec["off"]) + loose
			"bot":
				r = _bot_field(p, cls[i], spec)
				th[i] = float(spec["off"]) + float(spec["loose"]) * clampf((0.55 - p.y) / 0.45, 0.0, 1.0)
			"shoe":
				r = _shoe_field(p, cls[i], spec)
				th[i] = float(spec["off"]) + 0.004 * clampf((p.z - 0.05) / 0.08, 0.0, 1.0)
			"hair":
				r = _hair_field(p, cls[i], spec)
				th[i] = _hair_thick(p, spec) if not spec.is_empty() else 0.0
			"beard":
				r = _beard_field(p, cls[i], style)
				th[i] = float(spec.get("off", 0.004))
		f[i] = r.x
		tm[i] = int(r.y)
	var m: ArrayMesh = null
	var any := false
	for x in f:
		if x >= 0.0:
			any = true
			break
	if any:
		m = _shell(B, f, tm, th, smooth, opts)
	_cput(_shells, key, m)
	return m

## Tana qoplanishi: qaysi uch kiyim ostida (1) — tana shaderida chizilmaydi.
static func cover(B: Dictionary, top: String, bot: String, shoe: String) -> PackedFloat32Array:
	var n: int = B["n"]
	var v: PackedVector3Array = (B["arr"] as Array)[Mesh.ARRAY_VERTEX]
	var cls: PackedByteArray = B["cls"]
	var arm_s: PackedFloat32Array = B["arm_s"]
	var out := PackedFloat32Array()
	out.resize(n * 4)
	var ts: Dictionary = TOPS.get(top, TOPS["futbolka"])
	var bs: Dictionary = BOTTOMS.get(bot, BOTTOMS["jinsi"])
	var ss: Dictionary = SHOES.get(shoe, SHOES["krossovka"])
	for i in n:
		var p := v[i]
		var m := maxf(_top_field(p, cls[i], arm_s[i], ts).x, maxf(_bot_field(p, cls[i], bs).x, _shoe_field(p, cls[i], ss).x))
		out[i * 4] = p.x
		out[i * 4 + 1] = p.y
		out[i * 4 + 2] = p.z
		out[i * 4 + 3] = m
	return out

## Tana: yuz blend shape'lari va qoplanish bilan alohida nusxa (kiyim to'plami bo'yicha kesh).
static func body(B: Dictionary, top: String, bot: String, shoe: String) -> ArrayMesh:
	var key := _k(B, "body:%s:%s:%s" % [top, bot, shoe])
	var hit := _cget(_shells, key)
	if not hit.is_empty():
		return hit[0]
	var a: Array = (B["arr"] as Array).duplicate()
	a[Mesh.ARRAY_CUSTOM0] = cover(B, top, bot, shoe)
	var m := _with_shapes(a, int(B["per"]), true, false, B.get("fem", false))
	_cput(_shells, key, m)
	return m

## Ko'z va qosh meshlariga ham shu yuz shakllari.
static func part(name: String, src: Mesh, fem := false) -> ArrayMesh:
	var key := ("f:" + name) if fem else name
	if _parts.has(key):
		return _parts[key]
	var a: Array = src.surface_get_arrays(0)
	if fem:
		a[Mesh.ARRAY_VERTEX] = _map(a[Mesh.ARRAY_VERTEX], false)
	var per := (a[Mesh.ARRAY_BONES] as PackedInt32Array).size() / (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var m := _with_shapes(a, per, true, name == "brows", fem)
	m.surface_set_material(0, src.surface_get_material(0))
	_parts[key] = m
	return m

static var _cards := {}
## Soch tutamlari ("hair cards"): soch qobig'i ustida yuzlab ingichka tasmalar, o'sish yo'nalishi bo'yicha.
## Siluetni buzadi (dubulg'a ko'rinishi yo'qoladi), tolalar shaderda (alpha scissor) chiziladi.
## Har tasma qobiq uchburchagining suyak og'irliklarini oladi, yuz blend shape lari ham qo'llanadi.
static func cards(B: Dictionary, style: String) -> ArrayMesh:
	var ck := _k(B, style)
	var hit := _cget(_cards, ck)
	if not hit.is_empty():
		return hit[0]
	var spec: Dictionary = HAIR.get(style, {})
	var sh := shell(B, "hair", style)
	if sh == null or spec.is_empty():
		_cput(_cards, ck, null)
		return null
	var a := sh.surface_get_arrays(0)
	var sv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	if B.get("fem", false):
		sv = _map(sv, false)    # qobiq ayol tanasiga qaytarilgan: tutamlar erkak fazosida quriladi
	var sn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var sb: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var sw: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var sc: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var per := sb.size() / sv.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(style)
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var UV := PackedVector2Array()
	var C := PackedFloat32Array()
	var BO := PackedInt32Array()
	var W := PackedFloat32Array()
	var I := PackedInt32Array()
	var dens := 60000.0 if spec.has("curl") else 48000.0
	const SEG := 4
	for t in range(0, idx.size(), 3):
		var i0 := idx[t]
		var i1 := idx[t + 1]
		var i2 := idx[t + 2]
		var p0 := sv[i0]
		var p1 := sv[i1]
		var p2 := sv[i2]
		var ar := (p1 - p0).cross(p2 - p0).length() * 0.5
		var e := minf(sc[i0 * 4 + 3], minf(sc[i1 * 4 + 3], sc[i2 * 4 + 3]))
		if e < 0.0:
			continue   # etak (ichki chekka) uchburchaklari
		var cnt := ar * dens
		if spec.has("drape") and p0.y > 1.70:
			cnt *= 1.6   # uzun soch tepasi: qobiq emas, zich taralgan tutamlar
		var k := int(cnt) + (1 if rng.randf() < cnt - int(cnt) else 0)
		for _j in k:
			var u := rng.randf()
			var w := rng.randf()
			if u + w > 1.0:
				u = 1.0 - u
				w = 1.0 - w
			var p := p0 + (p1 - p0) * u + (p2 - p0) * w
			var n := (sn[i0] + (sn[i1] - sn[i0]) * u + (sn[i2] - sn[i0]) * w).normalized()
			if n.dot(p - Vector3(0, 1.66, -0.01)) < 0.0:
				n = -n   # qobiq normallari ichkariga qaragan
			var th := _hair_thick(p, spec)
			var edge := clampf(e / 0.3, 0.3, 1.0)   # soch chizig'ida kaltaroq
			var L := (0.012 + th * 2.0) * edge * rng.randf_range(0.75, 1.2)
			var up := rng.randf() * th * 0.9   # qatlamlar: hajm tasmalardan
			# o'sish yo'nalishi: tepadan pastga/orqaga, quiff da oldinga-yuqoriga
			var q := p - Vector3(0.0, 1.83, -0.04)
			var flow := Vector3(q.x, minf(q.y, 0.0) * 0.6 - 0.02, q.z).normalized()
			if spec.has("part"):
				flow = Vector3(-0.9 if p.x < 0.025 else 0.9, -0.25, -0.1 + q.z * 2.0).normalized()
			if spec.has("quiff") and p.y > 1.73 and p.z > -0.03:
				flow = Vector3(q.x * 0.4, 0.85, -0.15).normalized()
			if spec.has("slick"):
				flow = Vector3(q.x * 0.3, 0.05, -1.0).normalized()
			if spec.has("fwd"):
				flow = Vector3(q.x * 0.4, -0.2, 1.0).normalized()
			if spec.has("spiky"):
				flow = (flow * 0.4 + Vector3(0, 1, 0.2)).normalized()
			if spec.has("wave"):
				flow = flow.rotated(Vector3.UP, sin(p.y * 140.0 + p.x * 60.0) * 0.6)
			if not spec.has("long") and p.z > -0.01:
				flow.y = maxf(flow.y, 0.15 if p.y < 1.765 else -0.05)   # chakka/old soch peshonaga tushmaydi
				flow = flow.normalized()
			if spec.has("long") and not spec.has("drape") and absf(p.x) > 0.055 and p.z > -0.03 and p.y < 1.74:
				continue   # quloq oldida uzun tutam osilib qolmasin
			if style == "kalta" or style == "harbiy":
				L *= 0.45
			if spec.has("long"):
				flow = flow.lerp(Vector3(0, -1, 0), smoothstep(1.78, 1.68, p.y) * 0.8).normalized()
			if spec.has("curl"):
				flow = flow.rotated(n, rng.randf_range(-1.6, 1.6))
			# tepada qisqa tutamlar ham: uzun soch tepasi silliq qobiqdek ko'rinmasin
			if spec.has("drape") and not (p.y > 1.74 and rng.randf() < 0.5):
				var segs := 12 if float(spec["len"]) > 0.2 or spec.has("tie") else 7
				var pts := _strand(p, n, spec, rng, segs)
				var wd2 := rng.randf_range(0.012, 0.02) * (1.3 if spec.has("curl") else 1.0)
				var seed2 := rng.randf()
				var bi2 := idx[t + (0 if u + w < 0.34 else (1 if u > w else 2))]
				var base2 := V.size()
				for s in pts.size():
					var f := float(s) / (pts.size() - 1)
					var tg := (pts[mini(s + 1, pts.size() - 1)] - pts[maxi(s - 1, 0)]).normalized()
					var out := (pts[s] - Vector3(0, 1.62, -0.02)).normalized()
					if p.z > -0.03:
						out = (out + Vector3(0, 0.2, 0.4)).normalized()   # yuz yonidagi tutamlar oldinga ham qaraydi: qorong'i plastinka bo'lmasin
					var sd := tg.cross(out).normalized() * wd2 * (1.0 - 0.4 * f)
					for side in [-0.5, 0.5]:
						V.append(pts[s] + sd * side * 2.0)
						N.append(out)
						UV.append(Vector2(side + 0.5, f))
						C.append_array([p.x, p.y, p.z, seed2])
						for o in per:
							BO.append(sb[bi2 * per + o])
							W.append(sw[bi2 * per + o])
				for s in pts.size() - 1:
					var r := base2 + s * 2
					I.append_array([r, r + 1, r + 2, r + 1, r + 3, r + 2])
				continue
			if spec.has("drape"):
				# o'rtadan ajratib taralgan: tutam boshga yopishib yon-orqaga yotadi
				var side := (1.0 if p.x >= 0.0 else -1.0) if absf(p.x) > 0.014 else (1.0 if rng.randf() < 0.5 else -1.0)   # o'rtadagilar ikki tomonga: ajrim ingichka
				flow = Vector3(side * 0.85, -0.35, -0.35 + q.z * 1.5).normalized()
				L *= 1.5 if spec.has("curl") else 2.4
			var d := (flow - n * flow.dot(n))
			if d.length() < 0.01:
				d = n.cross(Vector3.RIGHT)
			d = d.normalized()
			var bt := n.cross(d).normalized()
			var wd := rng.randf_range(0.012, 0.02) * (1.3 if spec.has("curl") else 1.0)
			var lift := rng.randf_range(0.04, 0.2) * (0.3 if spec.has("drape") else (1.3 if spec.has("curl") else (3.0 if spec.has("spiky") else 1.0)))
			var tw := rng.randf_range(-0.3, 0.3)
			var seed := rng.randf()
			var bi := idx[t + (0 if u + w < 0.34 else (1 if u > w else 2))]
			var base := V.size()
			for s in SEG + 1:
				var f := float(s) / SEG
				var c := p + n * (up - 0.0015) + d * L * f + n * L * (lift * pow(f, 1.3) - 0.12 * f * f)
				var b2 := bt.rotated(d, tw * f) * wd * (1.0 - 0.45 * f)
				for side in [-0.5, 0.5]:
					V.append(c + b2 * side * 2.0)
					N.append(n)
					UV.append(Vector2(side + 0.5, f))
					C.append_array([p.x, p.y, p.z, seed])
					for o in per:
						BO.append(sb[bi * per + o])
						W.append(sw[bi * per + o])
			for s in SEG:
				var r := base + s * 2
				I.append_array([r, r + 1, r + 2, r + 1, r + 3, r + 2])
	if V.is_empty():
		_cput(_cards, ck, null)
		return null
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	o[Mesh.ARRAY_VERTEX] = V
	o[Mesh.ARRAY_NORMAL] = N
	o[Mesh.ARRAY_TEX_UV] = UV
	o[Mesh.ARRAY_CUSTOM0] = C
	o[Mesh.ARRAY_BONES] = BO
	o[Mesh.ARRAY_WEIGHTS] = W
	o[Mesh.ARRAY_INDEX] = I
	var m := _with_shapes(o, per, true, false, B.get("fem", false))
	_cput(_cards, ck, m)
	return m

# Kesh fon ipi (warm_hair) bilan bo'lishiladi: o'qish/yozish qulf ostida.
static var _mx := Mutex.new()
static var _warm := -1

static func _cget(d: Dictionary, k: String) -> Array:
	_mx.lock()
	var r := [d[k]] if d.has(k) else []
	_mx.unlock()
	return r

static func _cput(d: Dictionary, k: String, v) -> void:
	_mx.lock()
	d[k] = v
	_mx.unlock()

## Jins bo'yicha tana bazasi (yo'q bo'lsa asl meshdan quradi, ~30 ms, asosiy ipda).
static func base_for(fem: bool) -> Dictionary:
	if _bases.has("f" if fem else "m"):
		return _bases["f" if fem else "m"]
	var inst: Node = (load(FEMALE if fem else MALE) as PackedScene).instantiate()
	var sk: Skeleton3D = inst.get_node("Armature/Skeleton3D")
	var B := {}
	for c in sk.get_children():
		if c is MeshInstance3D and String(c.name).contains("Regular"):
			var keep := _base
			B = base((c as MeshInstance3D).mesh, sk, (c as MeshInstance3D).skin, fem)
			_base = keep if not keep.is_empty() else B
	inst.free()
	return B

## Barcha turmaklarni (qobiq + tutamlar) fon ipida oldindan quradi: tanlashda qotish bo'lmaydi.
## Asosiy ipdan chaqiriladi.
static func warm_hair(styles: Array, fem := false) -> void:
	if warming():
		return
	var B := base_for(fem)
	var job := func() -> void:
		for st in styles:
			cards(B, String(st))
	_warm = WorkerThreadPool.add_task(job, true, "hero_hair_warm")

## Fon quruvchi hali ishlayaptimi (tugagan bo'lsa vazifani bo'shatadi).
static func warming() -> bool:
	if _warm < 0:
		return false
	if not WorkerThreadPool.is_task_completed(_warm):
		return true
	WorkerThreadPool.wait_for_task_completion(_warm)
	_warm = -1
	return false

## Turmak keshda tayyormi (shu jins uchun).
static func hair_ready(style: String, fem := false) -> bool:
	var key := ("f:" + style) if fem else style
	var ok := not _cget(_cards, key).is_empty()
	if ok and _req.has(key):
		WorkerThreadPool.wait_for_task_completion(_req[key])
		_req.erase(key)
	return ok

static var _req := {}
## Tanlangan turmakni navbatsiz alohida fon vazifasida quradi (asosiy ipdan chaqiriladi).
static func request_hair(style: String, fem := false) -> void:
	var key := ("f:" + style) if fem else style
	if _req.has(key) or hair_ready(style, fem):
		return
	var B := base_for(fem)
	_req[key] = WorkerThreadPool.add_task(func() -> void: cards(B, style), true, "hero_hair_pick")
