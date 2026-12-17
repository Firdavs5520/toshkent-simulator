extends Node3D
## Metro bekati ichi (shahar detallari 61-63, jamoat transporti ro'yxati): kassa va turniket,
## eskalator (o'ngda turiladi, chapdan shoshilganlar o'tadi), har bekatning o'z rangi va naqshi
## (o'zimiz chizgan), platforma tablosi, poyezd kelishi, vagon ichida yo'lovchilar (kitob o'qiyotgan
## talaba, telefondagilar, keksaga joy beradigan yigit), "Keyingi bekat" e'loni, boshqa bekatda chiqish.
## interiors.gd ichki xona tizimi ustida quriladi: _box/_m/_sign/_light/_npc/_spot ishlatiladi.

const Humanoid = preload("res://scripts/humanoid.gd")
const UI = preload("res://scripts/ui_kit.gd")
const TP = preload("res://scripts/transit_plan.gd")

## Shayxontohurdagi 4 ta haqiqiy bekat o'z ko'rinishi bilan (manbalar: Wikipedia "Gafur Gulom (Tashkent Metro)",
## AramcoWorld 2020 "Tashkent's Underground Masterpieces"): ranglar va shakllar haqiqiy bekatga o'xshatilgan,
## naqsh va panno o'zimiz chizgan (rassomlar asarlari ko'chirilmaydi).
##   style: [nomi, devor, ustun, pol, chiroq, urg'u]; col: ustun shakli; ceil: shift; panels: devor pannolari
const LOOKS := {
	# Alisher Navoiy (O'zbekiston liniyasi): gumbazli shift, ko'k sopol va oltin, "Xamsa" sahnalari pannolarda
	"alishernavoiy": {"style": ["Alisher Navoiy", Color(0.93, 0.93, 0.9), Color(0.1, 0.28, 0.6), Color(0.5, 0.47, 0.44), Color(1.0, 0.9, 0.72), Color(0.86, 0.68, 0.3)],
		"col": "round", "ceil": "domes", "chand": 0, "pattern": 0,
		"panels": ["Farhod va Shirin", "Layli va Majnun", "Saddi Iskandariy", "Sab'ai sayyor"]},
	# G'afur G'ulom: iliq marmar va bronza, ko'p qirrali, tepasi yo'g'onlashgan ustunlar, chiroqlar gumbazlar ichida
	"gafurgulom": {"style": ["G'afur G'ulom", Color(0.92, 0.86, 0.76), Color(0.74, 0.62, 0.48), Color(0.42, 0.36, 0.3), Color(1.0, 0.85, 0.6), Color(0.62, 0.43, 0.22)],
		"col": "facet", "ceil": "hidden", "chand": -1, "pattern": 1,
		"panels": ["\"Shum bola\"", "\"Sen yetim emassan\"", "\"Toshkent\"", "\"Kuzatish\""]},
	# Paxtakor (Chilonzor liniyasi): sovet modernizmi, alyumin shift, shaxmat pol, kirishda mis "paxta" relyefi
	"paxtakor": {"style": ["Paxtakor", Color(0.94, 0.94, 0.92), Color(0.86, 0.86, 0.85), Color(0.2, 0.2, 0.22), Color(0.95, 0.97, 1.0), Color(0.78, 0.47, 0.25)],
		"col": "square", "ceil": "alu", "chand": 2, "pattern": 0, "floor": "checker", "relief": true,
		"panels": ["Oq oltin", "Paxta dalasi"]},
	# Chorsu: eski shahar bozori ruhi, terrakota va feruza, gumbaz shaklidagi chiroqlar
	"chorsu": {"style": ["Chorsu", Color(0.9, 0.82, 0.68), Color(0.62, 0.32, 0.18), Color(0.46, 0.38, 0.3), Color(1.0, 0.86, 0.66), Color(0.12, 0.5, 0.55)],
		"col": "flare", "ceil": "domes", "chand": 1, "pattern": 1,
		"panels": ["Chorsu gumbazi", "Eski shahar"]},
}

## Bekat uslublari: [nomi, devor, ustun, pol, chiroq, urg'u]
const STYLES := [
	["Feruza marmar", Color(0.9, 0.9, 0.86), Color(0.12, 0.55, 0.6), Color(0.55, 0.5, 0.46), Color(1.0, 0.92, 0.78), Color(0.1, 0.62, 0.68)],
	["Qizil granit", Color(0.86, 0.78, 0.68), Color(0.52, 0.16, 0.12), Color(0.3, 0.26, 0.24), Color(1.0, 0.85, 0.6), Color(0.85, 0.65, 0.25)],
	["Rishton ko'k", Color(0.92, 0.94, 0.96), Color(0.1, 0.25, 0.6), Color(0.62, 0.62, 0.64), Color(0.92, 0.95, 1.0), Color(0.15, 0.4, 0.85)],
	["Oniks yashil", Color(0.88, 0.9, 0.82), Color(0.15, 0.4, 0.28), Color(0.45, 0.44, 0.4), Color(1.0, 0.95, 0.82), Color(0.35, 0.7, 0.4)],
	["Qum va oxra", Color(0.92, 0.84, 0.7), Color(0.72, 0.5, 0.25), Color(0.5, 0.42, 0.34), Color(1.0, 0.88, 0.7), Color(0.85, 0.45, 0.15)],
	["Qora va kumush", Color(0.75, 0.76, 0.78), Color(0.1, 0.1, 0.12), Color(0.2, 0.2, 0.22), Color(0.9, 0.93, 1.0), Color(0.75, 0.78, 0.85)],
]
const DEPTH := 10.0          # platforma chuqurligi (m)
const ESC_Z0 := 16.0         # eskalator boshi
const ESC_Z1 := 38.0         # eskalator oxiri
const PLAT_Z0 := 40.0
const PLAT_Z1 := 112.0
const RIDE_T := 12.0         # vagonda yurish (soniya)

var I                         # interiors
var main
var here := 0                 # shu bekat indeksi (city.metro)
var dest := -1
var stage := "hall"           # hall -> paid -> platform -> waiting -> train -> ride -> arrived -> up
var _gate: Node3D             # turniket to'sig'i (to'lovdan keyin ochiladi)
var _gate_body: StaticBody3D
var _train: Node3D
var _doors: Array = []
var _t := 0.0
var _wagon: Node3D
var _streaks: Array = []
var _board3d: Label3D
var _style: Array
var _rng := RandomNumberGenerator.new()
var _final := -1              # o'tishli safar: o'tish bekatidan keyin boriladigan bekat (city.metro indeksi)
var _look := {}

func setup(interiors, idx: int) -> void:
	I = interiors
	main = I.main
	here = idx
	_rng.seed = hash(name_of(idx))

func name_of(i: int) -> String:
	return String(main.city.metro[i][0]) if i >= 0 and i < main.city.metro.size() else "Metro"

func style_of(i: int) -> Array:
	var lk: Dictionary = LOOKS.get(TP.norm(name_of(i)), {})
	if not lk.is_empty():
		return lk["style"]
	return STYLES[absi(hash(name_of(i))) % STYLES.size()]

## Shu bekat liniyasi: {name, col, st} yoki {}.
func line_info(i: int) -> Dictionary:
	var li := TP.line_of(name_of(i))
	return TP.METRO_LINES[li] if li >= 0 else {}

## city.metro dagi indeks (nom bo'yicha), topilmasa -1.
func idx_of(nm: String) -> int:
	for i in main.city.metro.size():
		if TP.norm(String(main.city.metro[i][0])) == TP.norm(nm):
			return i
	return -1

## Bekatni quradi (vestibyul, eskalator, platforma).
func build() -> void:
	_style = style_of(here)
	_look = LOOKS.get(TP.norm(name_of(here)), {})
	var li: Dictionary = line_info(here)
	var wall: Color = _style[1]
	var col: Color = _style[2]
	var flo: Color = _style[3]
	var lc: Color = _style[4]
	var acc: Color = _style[5]
	var wm: StandardMaterial3D = I._m(wall, 0.35)
	var fm: StandardMaterial3D = I._m(flo, 0.3, 0.0, "marble", 2.0)
	if String(_look.get("floor", "")) == "checker":
		fm = _checker_mat(flo, wall.darkened(0.08))
	var dark: StandardMaterial3D = I._m(Color(0.08, 0.08, 0.09), 0.6)
	# yer osti: butun bekatni o'rab turgan qorong'i qobiq (osmon ko'rinmasin)
	var shell := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(110, 40, 180)
	sb.flip_faces = true
	shell.mesh = sb
	shell.material_override = I._m(Color(0.05, 0.05, 0.055), 1.0)
	shell.position = Vector3(20, -6, 60)
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	I.room.add_child(shell)
	# --- vestibyul (y=0, z 0..16) ---
	I._box(Vector3(14, 0.2, 16.4), Vector3(0, -0.1, 8.0), fm)
	I._box(Vector3(14, 0.2, 16.4), Vector3(0, 4.6, 8.0), I._m(wall.lightened(0.1), 0.6), false)
	for sx in [-7.1, 7.1]:
		I._box(Vector3(0.2, 4.8, 16.4), Vector3(sx, 2.3, 8.0), wm)
	I._box(Vector3(14, 4.8, 0.2), Vector3(0, 2.3, -0.1), wm)
	# vestibyul oxiri: eskalator tunneliga kirish (devor tepasi va yonlari)
	I._box(Vector3(14, 1.4, 0.3), Vector3(0, 3.9, ESC_Z0 + 0.2), wm, false)
	for sx in [-6.4, 6.4]:
		I._box(Vector3(1.2, 4.8, 0.3), Vector3(sx, 2.3, ESC_Z0 + 0.2), wm)
	I._sign("PASTGA · POYEZDLARGA", Vector3(0, 3.95, ESC_Z0 + 0.03), 54, acc, PI)
	I._sign(name_of(here).to_upper(), Vector3(0, 3.7, 0.02), 110, acc, 0.0)
	I._sign("M", Vector3(-4.8, 3.7, 0.02), 140, li.get("col", Color(0.1, 0.35, 0.8)), 0.0)
	if not li.is_empty():
		I._sign(String(li["name"]).to_upper() + " LINIYASI", Vector3(0, 3.05, 0.02), 44, li["col"], 0.0, false)
	if bool(_look.get("relief", false)):
		_cotton_relief(Vector3(0, 3.9, 15.85))
	# kassa oynasi va kassir
	I._box(Vector3(0.2, 2.4, 3.0), Vector3(-6.9, 1.2, 5.0), I._m(Color(0.25, 0.3, 0.32), 0.4))
	I._box(Vector3(0.05, 1.0, 1.6), Vector3(-6.75, 1.5, 5.0), I._m(Color(0.6, 0.8, 0.9, 0.35), 0.05))
	I._sign("KASSA", Vector3(-6.7, 2.6, 5.0), 48, Color(1, 0.9, 0.6), PI / 2.0, false)
	I._npc(Vector3(-7.6, 0, 5.0), PI / 2.0, "M_Type", "", Color(0.2, 0.3, 0.55))
	# karta to'ldirish terminali
	I._box(Vector3(0.6, 1.6, 0.4), Vector3(6.5, 0.8, 6.0), I._m(Color(0.12, 0.35, 0.65), 0.4))
	I._box(Vector3(0.42, 0.32, 0.02), Vector3(6.5, 1.25, 6.21), I._m(Color(0.4, 0.9, 1.0), 0.2, 0.0, "", 1.2, 1.5), false)
	# turniketlar qatori (z = 12)
	var tm: StandardMaterial3D = I._m(Color(0.7, 0.72, 0.74), 0.25, 0.8)
	for k in 6:
		var x := -5.0 + k * 2.0
		I._box(Vector3(0.35, 1.0, 1.4), Vector3(x, 0.5, 12.0), tm)
		I._box(Vector3(0.12, 0.06, 0.12), Vector3(x + 0.1, 1.03, 11.6), I._m(Color(0.2, 1.0, 0.4), 0.3, 0.0, "", 1.2, 2.0), false)
	_gate = Node3D.new()
	I.room.add_child(_gate)
	for k in 5:
		var flap := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.6, 0.6, 0.05)
		flap.mesh = bm
		flap.material_override = I._m(Color(0.75, 0.85, 0.95, 0.5), 0.1)
		flap.position = Vector3(-4.0 + k * 2.0, 0.75, 12.0)
		_gate.add_child(flap)
	_gate_body = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(14, 2.0, 0.3)
	cs.shape = sh
	_gate_body.add_child(cs)
	_gate_body.position = Vector3(0, 1.0, 12.0)
	I.room.add_child(_gate_body)
	for k in 4:
		I._light(Vector3(-4.5 + k * 3.0, 4.2, 6.0), 0.9, 8.0, lc)
	# --- eskalator tunneli (z 16..40, y 0 -> -10) ---
	var slope := atan2(DEPTH, ESC_Z1 - ESC_Z0)
	var L := Vector2(ESC_Z1 - ESC_Z0, DEPTH).length()
	var mid := Vector3(0, -DEPTH / 2.0, (ESC_Z0 + ESC_Z1) / 2.0)
	var tunnel := Node3D.new()
	tunnel.position = mid
	tunnel.rotation.x = slope
	I.room.add_child(tunnel)
	var steps: StandardMaterial3D = I._m(Color(0.18, 0.18, 0.2), 0.5, 0.6)
	for k in 3:
		var x := -3.2 + k * 3.2
		I._box(Vector3(1.1, 0.1, L), Vector3(x, 0, 0), steps, false, tunnel)
		for sx in [-0.62, 0.62]:
			I._box(Vector3(0.12, 1.0, L), Vector3(x + sx, 0.5, 0), I._m(Color(0.78, 0.66, 0.42), 0.3, 0.7), false, tunnel)
			I._box(Vector3(0.1, 0.06, L), Vector3(x + sx, 1.02, 0), dark, false, tunnel)
		# lampa ustunchalari (Toshkent metrosiga xos)
		for j in 6:
			I._cyl(0.04, 0.8, Vector3(x + 1.6, 1.4, -L / 2.0 + 2.0 + j * (L - 4.0) / 5.0), I._m(Color(0.75, 0.62, 0.35), 0.3, 0.8), false, tunnel)
			I._ball(0.12, Vector3(x + 1.6, 1.85, -L / 2.0 + 2.0 + j * (L - 4.0) / 5.0), I._m(lc, 0.2, 0.0, "", 1.2, 2.5), tunnel)
	I._box(Vector3(11, 0.2, L), Vector3(0, 4.2, 0), I._m(wall.darkened(0.1), 0.6), false, tunnel)
	for sx in [-5.6, 5.6]:
		I._box(Vector3(0.2, 4.4, L), Vector3(sx, 2.1, 0), wm, false, tunnel)
	for j in 3:
		I._light(Vector3(0, -DEPTH * (0.2 + j * 0.3) + 3.0, ESC_Z0 + (ESC_Z1 - ESC_Z0) * (0.2 + j * 0.3)), 0.8, 10.0, lc)
	# eskalatordagi odamlar: o'ngda turganlar, chapdan biri shoshib o'tadi
	for j in 4:
		var f := 0.15 + j * 0.2
		var p := Vector3(0.25, -DEPTH * f + 0.05, ESC_Z0 + (ESC_Z1 - ESC_Z0) * f)
		var n: Node3D = I._npc(p, 0.0, ["M_Idle", "M_Phone", "M_Text"][j % 3], "", Color(0, 0, 0, 0), "phone" if j % 3 != 0 else "")
		n.rotation.x = 0.0
	# --- platforma (y = -10) ---
	var py := -DEPTH
	var pl := PLAT_Z1 - PLAT_Z0
	var pc := (PLAT_Z0 + PLAT_Z1) / 2.0
	I._box(Vector3(10, 0.2, pl + 2.0), Vector3(0, py - 0.1, pc), fm)
	I._box(Vector3(10, 0.2, 2.6), Vector3(0, py - 0.1, PLAT_Z0 - 0.6), fm)
	# yo'llar (relslar) va devorlar
	for sx in [-1.0, 1.0]:
		I._box(Vector3(5.0, 0.2, pl + 20.0), Vector3(sx * 7.5, py - 1.3, pc), dark)
		for rx in [-0.75, 0.75]:
			I._box(Vector3(0.08, 0.12, pl + 20.0), Vector3(sx * 7.5 + rx, py - 1.14, pc), I._m(Color(0.6, 0.6, 0.62), 0.3, 0.9), false)
		I._box(Vector3(0.25, 1.2, pl + 2.0), Vector3(sx * 5.12, py - 0.6, pc), I._m(Color(0.2, 0.2, 0.2), 0.7))
		# sariq chiziq: chetga yaqinlashmang
		I._box(Vector3(0.25, 0.02, pl), Vector3(sx * 4.6, py + 0.011, pc), I._m(Color(1.0, 0.8, 0.1), 0.5), false)
		var wm2 := _pattern_mat(_style, int(_look.get("pattern", -1)))
		I._box(Vector3(0.3, 6.5, pl + 20.0), Vector3(sx * 10.2, py + 1.95, pc), wm2)
		# devordagi katta bekat nomi (relslar ortida)
		for zz in [pc - 18.0, pc + 18.0]:
			I._sign(name_of(here).to_upper(), Vector3(sx * 10.03, py + 3.0, zz), 170, col.darkened(0.15), -sx * PI / 2.0)
	I._box(Vector3(21, 0.3, pl + 20.0), Vector3(0, py + 5.4, pc), I._m(wall.lightened(0.15), 0.5), false)
	# ustunlar: har bekatning o'z shakli
	var cm: StandardMaterial3D = I._m(col, 0.18, 0.2)
	var cap: StandardMaterial3D = I._m(acc.lightened(0.2), 0.25, 0.7)
	var kind := absi(hash(name_of(here) + "c")) % 3
	var ck := String(_look.get("col", ["round", "square", "flare"][kind]))
	var chand := int(_look.get("chand", kind))
	for k in 9:
		var z := PLAT_Z0 + 6.0 + k * 8.0
		for sx in [-2.6, 2.6]:
			match ck:
				"round":
					I._cyl(0.42, 5.2, Vector3(sx, py + 2.6, z), cm, true)
				"square":
					I._box(Vector3(0.8, 5.2, 0.8), Vector3(sx, py + 2.6, z), cm)
				"facet":
					# ko'p qirrali ustun, tepasi yo'g'onlashadi (G'afur G'ulom)
					var c1: MeshInstance3D = I._cyl(0.4, 4.2, Vector3(sx, py + 2.1, z), cm, true)
					(c1.mesh as CylinderMesh).radial_segments = 8
					var c2: MeshInstance3D = I._cyl(0.7, 1.0, Vector3(sx, py + 4.7, z), cm, false, null, 0.4)
					(c2.mesh as CylinderMesh).radial_segments = 8
				_:
					I._cyl(0.36, 5.2, Vector3(sx, py + 2.6, z), cm, true, null, 0.5)
			I._box(Vector3(1.2, 0.3, 1.2), Vector3(sx, py + 5.1, z), cap, false)
		# qandillar (yashirin chiroqli bekatda: gumbaz ichidan yorug'lik)
		if chand >= 0 and k % 2 == 0:
			_chandelier(Vector3(0, py + 4.6, z), lc, chand)
		if k % 2 == 0:
			I._light(Vector3(0, py + 3.8, z), 1.1, 14.0, lc, k == 4)
	_ceiling(py, pc, pl, wall, acc, lc)
	_panels(py, pc, acc, col)
	_line_signs(py, li)
	# platforma tablosi: keyingi poyezd
	_board3d = I._sign("Poyezd: 1:00", Vector3(0, py + 4.1, PLAT_Z0 + 2.5), 64, Color(1.0, 0.55, 0.15), PI, false)
	I._box(Vector3(2.6, 0.6, 0.1), Vector3(0, py + 4.1, PLAT_Z0 + 2.58), I._m(Color(0.04, 0.04, 0.05), 0.5), false)
	# skameykalar va kutayotganlar
	for k in 4:
		var z := PLAT_Z0 + 10.0 + k * 16.0
		I._box(Vector3(0.6, 0.45, 2.4), Vector3(0, py + 0.22, z), I._m(Color(0.45, 0.3, 0.18), 0.7))
		if k % 2 == 0:
			I._npc(Vector3(0, py, z - 0.6), PI / 2.0, "M_Sit")
	for k in 6:
		var x := (-3.8 if k % 2 == 0 else 3.8)
		I._npc(Vector3(x, py, PLAT_Z0 + 8.0 + k * 11.0), (-PI / 2.0 if x < 0 else PI / 2.0), ["M_Text", "M_Idle", "M_Phone", "M_Bored", "M_LookAround"][k % 5], "", Color(0, 0, 0, 0), "phone" if k % 2 == 0 else "")
	_spots()

## O'z naqshimiz: devorga mozaika (girih yulduzlari yoki ikat to'lqini, bekat ranglarida).
func _pattern_mat(st: Array, force := -1) -> StandardMaterial3D:
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var a: Color = st[1]
	var b: Color = st[2]
	var c: Color = st[5]
	var kind := force if force >= 0 else absi(hash(String(st[0]))) % 2
	for y in n:
		for x in n:
			var u := float(x) / n * TAU
			var v := float(y) / n * TAU
			var col := a
			if kind == 0:
				# 8 qirrali yulduz to'ri
				var s1 := absf(sin(u * 2.0)) + absf(sin(v * 2.0))
				var s2 := absf(sin((u + v) * 1.414)) + absf(sin((u - v) * 1.414))
				if s1 < 0.35 or s2 < 0.28:
					col = b
				elif s1 < 0.5:
					col = c
			else:
				# ikat to'lqini: tishli chiziqlar
				var w := sin(u * 2.0 + sin(v * 3.0) * 1.2)
				if absf(w) < 0.22:
					col = b
				elif absf(w) < 0.34:
					col = c
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE / 2.4
	m.roughness = 0.35
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func _chandelier(p: Vector3, lc: Color, kind: int) -> void:
	var gold: StandardMaterial3D = I._m(Color(0.8, 0.65, 0.35), 0.25, 0.85)
	var glow: StandardMaterial3D = I._m(lc, 0.2, 0.0, "", 1.2, 3.0)
	I._cyl(0.03, 0.8, p + Vector3(0, 0.4, 0), gold)
	match kind:
		0:
			I._cyl(0.9, 0.08, p, gold)
			for j in 10:
				var a := TAU * j / 10.0
				I._ball(0.14, p + Vector3(cos(a) * 0.85, -0.18, sin(a) * 0.85), glow)
		1:
			for j in 3:
				I._cyl(0.25 + j * 0.25, 0.3, p + Vector3(0, -0.3 * j, 0), glow, false, null, 0.35 + j * 0.25)
		_:
			I._ball(0.5, p + Vector3(0, -0.3, 0), glow)
			for j in 6:
				var a := TAU * j / 6.0
				I._ball(0.18, p + Vector3(cos(a) * 0.75, -0.1, sin(a) * 0.75), glow)

func _spots() -> void:
	I._spot(Vector3(0, 0, 11.0), 3.5, func(): return "E: kartani tekkizish (%s so'm)" % UI.fmt(main.transport.METRO_FARE) if stage == "hall" else "", _pay)
	I._spot(Vector3(0, 0, ESC_Z0 - 1.0), 2.2, func(): return "E: eskalatorda pastga tushish" if stage == "paid" else "", _down)
	I._spot(Vector3(0, -DEPTH, PLAT_Z0 + 4.0), 3.0, func(): return _plat_prompt(), _plat_e)
	I._spot(Vector3(0, 0, 2.0), 2.4, func(): return "E: ko'chaga chiqish" if stage in ["hall", "up"] else "", _exit)

func _pay() -> void:
	if stage != "hall":
		return
	var st = main.state
	var fare: int = main.transport.METRO_FARE
	if int(st.money) < fare:
		main.hud.toast("Kartada pul yetmaydi", Color(1, 0.5, 0.4))
		return
	st.add_money(-fare, "Metro yo'l kirasi")
	st.stats["metro"] = int(st.stats.get("metro", 0)) + 1
	stage = "paid"
	_gate_body.queue_free()
	for f in _gate.get_children():
		var t2 := (f as Node3D).create_tween()
		t2.tween_property(f, "scale:x", 0.05, 0.4)
	main.hud.toast("Turniket ochildi · %s so'm" % UI.fmt(fare), UI.CYAN)

func _down() -> void:
	_ride(Vector3(0.3, 0.1, ESC_Z0 - 0.5), Vector3(0.3, -DEPTH + 0.1, ESC_Z1 + 1.2), "platform")
	main.hud.toast("Eskalatorda o'ngda turing: chapdan shoshilganlar o'tadi", Color(0.85, 0.85, 0.85))
	# chapdan shoshilib o'tayotgan yigit
	var n: Node3D = I._npc(Vector3(-0.3, 0.1, ESC_Z0 - 1.5), 0.0, "Jog_Fwd")
	var tw := n.create_tween()
	tw.tween_property(n, "position", Vector3(-0.3, -DEPTH + 0.1, ESC_Z1 + 2.0), 0.2 if I.instant else 6.0)
	tw.tween_callback(func(): Humanoid.play(n, "Walk"))
	tw.tween_property(n, "position", Vector3(-3.5, -DEPTH, PLAT_Z0 + 30.0), 0.2 if I.instant else 9.0)

func _ride(a: Vector3, b: Vector3, next: String) -> void:
	var f = main.foot
	I.lock = true
	f.position = I.origin + a
	f.facing = 0.0 if b.z > a.z else PI
	f.model.rotation.y = f.facing
	# o'ng qo'l eskalator tutqichida (ANI 1151 klip), bo'lmasa oddiy turish
	Humanoid.play(f.model, "O_Eskalator" if Humanoid.has_anim(f.model, "O_Eskalator") else "Idle")
	f.reset_physics_interpolation()
	# o'ng tomonda oldinda turgan 1-2 kishi ham tutqichni ushlab tushadi/chiqadi
	var dz: float = signf(b.z - a.z)
	for k in 1 + _rng.randi() % 2:
		var off := Vector3(0, 0, dz * (1.6 + 1.4 * k))
		var m: Node3D = I._npc(a + off, f.facing, "O_Eskalator")
		var tn := m.create_tween()
		tn.tween_property(m, "position", b + off, 0.3 if I.instant else 9.0)
		tn.tween_callback(func(): Humanoid.play(m, "Walk"))
		tn.tween_property(m, "position", b + off * 4.0, 0.2 if I.instant else 4.0)
		tn.tween_callback(m.queue_free)
	var tw := create_tween()
	tw.tween_property(f, "position", I.origin + b, 0.3 if I.instant else 9.0)
	tw.tween_callback(func():
		Humanoid.play(f.model, "Idle")
		I.lock = false
		stage = next)

func _plat_prompt() -> String:
	match stage:
		"platform":
			return "E: qaysi bekatga borasiz?"
		"arrived":
			return "E: eskalatorda yuqoriga chiqish"
		"transfer":
			return "E: o'tish yo'lagi → %s (bepul)" % name_of(_final)
	return ""

func _plat_e() -> void:
	if stage == "platform":
		_choose()
	elif stage == "transfer":
		_transfer()
	elif stage == "arrived":
		_ride(Vector3(-0.3, -DEPTH + 0.1, ESC_Z1 + 1.2), Vector3(-0.3, 0.1, ESC_Z0 - 0.5), "up")

## Bekat tanlash: shu tarmoqdan boriladigan bekatlar (liniya bo'yicha, o'tish bepul), rejadagisi birinchi.
func _choose() -> void:
	var idx: Array = []
	var info := {}
	for i in main.city.metro.size():
		if i == here:
			continue
		var mp := TP.metro_path(name_of(here), name_of(i))
		if mp.is_empty():
			continue
		idx.append(i)
		info[i] = mp
	var want := _planned_dest()
	idx.sort_custom(func(x, y): return (0 if x == want else 1) * 100 + int(info[x]["hops"]) < (0 if y == want else 1) * 100 + int(info[y]["hops"]))
	var li := line_info(here)
	var vb: VBoxContainer = main.menus._dialog("Metro · %s" % name_of(here), 600, 520)
	main.menus._text(vb, ("%s liniyasi. " % li["name"] if not li.is_empty() else "") + "Qaysi bekatga? Boshqa liniyaga o'tish bepul.", 16, UI.CYAN)
	if idx.is_empty():
		main.menus._text(vb, "Bu bekatdan hozircha boshqa bekatga yo'l yo'q.", 15, Color(1, 0.7, 0.5))
	for i in idx:
		var di: int = i
		var mp: Dictionary = info[di]
		var t := "%s  ·  %d bekat" % [name_of(di), int(mp["hops"])]
		if String(mp["via"]) != "":
			t += "  ·  o'tish: " + String(mp["via"])
		if di == want:
			t = "★ " + t + "  (yo'l rejangiz)"
		main.menus._row(vb, t, func():
			main.menus._close()
			main._capture_mouse()
			_wait_train(di))
	main.menus._close_btn(vb)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

## Transport rejasidagi metro manzili (city.metro indeksi) yoki -1.
func _planned_dest() -> int:
	var T = main.transport
	if T == null or T.plan.is_empty():
		return -1
	for l in T.plan["legs"]:
		if l["kind"] == "metro":
			return int(l["to_st"])
	return -1

## Poyezd kutish. O'tishli safarda avval o'tish bekatiga boramiz (_final = asl manzil).
func _wait_train(di: int) -> void:
	var mp := TP.metro_path(name_of(here), name_of(di))
	_final = -1
	dest = di
	if not mp.is_empty() and String(mp["via"]) != "":
		var xf: String = String(mp["via"]).get_slice(" – ", 0)
		var xi := idx_of(xf)
		if xi >= 0 and xi != here:
			dest = xi
			_final = di
		elif xi == here:
			# o'tish shu bekatning o'zida: avval yo'lak orqali boshqa liniya platformasiga
			_final = di
			main.hud.overhear("Navbatchi", "%s liniyasiga o'tish yo'lagi o'ng tomonda, to'lov olinmaydi." % name_of(di), 3.5)
			_transfer()
			return
	stage = "waiting"
	_t = 0.5 if I.instant else 7.0
	main.hud.overhear("Diktor", "Hurmatli yo'lovchilar, poyezd yaqinlashmoqda. Sariq chiziqdan o'tmang!", 4.0)

## Bekatlar orasi (bir bekat ~ 5 s, 8..20 s).
func ride_secs() -> float:
	var mp := TP.metro_path(name_of(here), name_of(dest))
	return clampf(6.0 + 5.0 * float(mp.get("hops", 1)), 8.0, 20.0)

func _process(delta: float) -> void:
	if I == null or I.inside != "metro":
		return
	if _board3d and stage in ["platform", "waiting"]:
		var secs := int(_t) if stage == "waiting" else 60 - int(Time.get_ticks_msec() / 1000) % 60
		_board3d.text = "Poyezd: 0:%02d" % clampi(secs, 0, 59)
	match stage:
		"waiting":
			_t -= delta
			if _t <= 0.0:
				_arrive_train()
		"ride":
			_t -= delta
			for s in _streaks:
				var n: Node3D = s
				n.position.z -= delta * 40.0
				if n.position.z < -12.0:
					n.position.z += 24.0
			if _t <= 0.0:
				_end_ride()

## Poyezd tunneldan sekinlashib kiradi, eshiklar ochiladi.
func _arrive_train() -> void:
	stage = "train"
	_train = _make_train()
	var py := -DEPTH
	_train.position = Vector3(7.5, py - 1.2, PLAT_Z1 + 70.0)
	var tw := _train.create_tween()
	tw.tween_property(_train, "position:z", (PLAT_Z0 + PLAT_Z1) / 2.0, 0.3 if I.instant else 6.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		for d in _doors:
			var t2 := (d as Node3D).create_tween()
			t2.tween_property(d, "position:z", float(d.get_meta("z0")) + float(d.get_meta("dir")) * 0.65, 0.6)
		main.hud.overhear("Diktor", "Bekat: %s." % name_of(here), 3.0))
	tw.tween_interval(0.2 if I.instant else 2.0)
	tw.tween_callback(_board)

func _make_train() -> Node3D:
	var t := Node3D.new()
	I.room.add_child(t)
	var body: StandardMaterial3D = I._m(Color(0.14, 0.32, 0.62), 0.35, 0.3)
	var white: StandardMaterial3D = I._m(Color(0.92, 0.93, 0.95), 0.4)
	var glass: StandardMaterial3D = I._m(Color(0.75, 0.85, 0.9, 0.4), 0.05)
	_doors.clear()
	for w in 4:
		var z0 := -30.0 + w * 20.0
		I._box(Vector3(2.7, 2.9, 19.2), Vector3(0, 1.75, z0), body, false, t)
		I._box(Vector3(2.72, 0.5, 19.2), Vector3(0, 2.0, z0), white, false, t)
		for k in 4:
			var dz := z0 - 7.0 + k * 4.6
			I._box(Vector3(0.04, 0.9, 2.2), Vector3(-1.37, 2.15, dz + 1.6), glass, false, t)
		for k in 4:
			var dz := z0 - 7.4 + k * 4.6
			for side in [-1.0, 1.0]:
				var d: MeshInstance3D = I._box(Vector3(0.06, 2.0, 0.65), Vector3(-1.38, 1.4, dz + side * 0.33), I._m(Color(0.75, 0.76, 0.78), 0.3, 0.6), false, t)
				d.set_meta("z0", dz + side * 0.33)
				d.set_meta("dir", side)
				_doors.append(d)
	I._box(Vector3(2.6, 0.3, 0.2), Vector3(0, 2.8, 10.4 + 0.0), I._m(Color(1, 0.95, 0.8), 0.2, 0.0, "", 1.2, 3.0), false, t)
	return t

## Vagonga chiqish: alohida vagon ichi (o'tirgichlar, tutqichlar, yo'lovchilar).
func _board() -> void:
	I._fade(func():
		stage = "ride"
		_t = 0.6 if I.instant else ride_secs()
		_build_wagon()
		var f = main.foot
		f.position = I.origin + Vector3(40.0, -DEPTH + 0.12, 0.5)
		f.facing = PI / 2.0
		f.model.rotation.y = f.facing
		f.velocity = Vector3.ZERO
		f.reset_physics_interpolation()
		main._snap_camera()
		main.hud.overhear("Diktor", "Ehtiyot bo'ling, eshiklar yopiladi. Keyingi bekat — %s." % name_of(dest), 4.5)
		_scene_seat())

func _build_wagon() -> void:
	_wagon = Node3D.new()
	_wagon.position = Vector3(40.0, -DEPTH, 0)
	I.room.add_child(_wagon)
	var py := 0.0
	var fl: StandardMaterial3D = I._m(Color(0.35, 0.33, 0.3), 0.7)
	I._box(Vector3(2.8, 0.2, 18.0), Vector3(0, py - 0.1, 0), fl, true, _wagon)
	I._box(Vector3(2.8, 0.1, 18.0), Vector3(0, py + 2.35, 0), I._m(Color(0.9, 0.9, 0.88), 0.5), false, _wagon)
	for sx in [-1.45, 1.45]:
		I._box(Vector3(0.1, 2.5, 18.0), Vector3(sx, py + 1.2, 0), I._m(Color(0.82, 0.84, 0.8), 0.5), true, _wagon)
		# derazalar ortida tunnel qorong'iligi
		for k in 4:
			I._box(Vector3(0.04, 0.8, 2.6), Vector3(sx * 0.98, py + 1.55, -6.0 + k * 4.0), I._m(Color(0.02, 0.02, 0.03), 0.2), false, _wagon)
		# yumshoq o'rindiq qatorlari
		I._box(Vector3(0.5, 0.45, 14.0), Vector3(sx * 0.78, py + 0.22, 0), I._m(Color(0.55, 0.12, 0.1), 0.8), true, _wagon)
	for k in 5:
		I._cyl(0.025, 2.35, Vector3(0, py + 1.17, -6.0 + k * 3.0), I._m(Color(0.8, 0.8, 0.82), 0.2, 0.9), false, _wagon)
	for k in 3:
		I._box(Vector3(0.3, 0.04, 14.0), Vector3(0, py + 2.28, 0), I._m(Color(1, 0.97, 0.9), 0.2, 0.0, "", 1.2, 2.5), false, _wagon)
	I._light(Vector3(40.0, -DEPTH + 2.0, -3.0), 1.0, 8.0)
	I._light(Vector3(40.0, -DEPTH + 2.0, 4.0), 1.0, 8.0)
	# eshik ustidagi yugurik yozuv
	I._box(Vector3(1.4, 0.22, 0.05), Vector3(0, py + 2.1, 8.9), I._m(Color(0.03, 0.03, 0.03), 0.5), false, _wagon)
	I._sign("Keyingi: " + name_of(dest), Vector3(40.0, -DEPTH + 2.1, 8.86), 40, Color(1.0, 0.55, 0.1), PI, false)
	# derazalardan o'tib ketayotgan tunnel chiroqlari
	_streaks.clear()
	for sx in [-1.52, 1.52]:
		for k in 4:
			var m := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.05, 0.08, 0.9)
			m.mesh = bm
			m.material_override = I._m(Color(1.0, 0.85, 0.6), 0.3, 0.0, "", 1.2, 4.0)
			m.position = Vector3(sx, 1.4 + (k % 2) * 0.3, -12.0 + k * 6.0)
			_wagon.add_child(m)
			_streaks.append(m)

## Vagon ichidagi kichik voqea: talaba kitob o'qiydi, boshqalar telefonda, yigit keksaga joy beradi.
func _scene_seat() -> void:
	var w := Vector3(40.0, -DEPTH, 0)
	var student: Node3D = I._npc(w + Vector3(-1.0, 0, -4.0), PI / 2.0, "M_Sit")
	_book(student)
	for k in 3:
		var p: Node3D = I._npc(w + Vector3(1.0 if k % 2 == 0 else -1.0, 0, -1.5 + k * 2.4), (-PI / 2.0 if k % 2 == 0 else PI / 2.0), "M_Sit", "", Color(0, 0, 0, 0), "phone")
		p.position.x += 0.0
	var youth: Node3D = I._npc(w + Vector3(1.0, 0, 3.2), -PI / 2.0, "M_Sit")
	var lk: Array = Humanoid.random_look(_rng)
	var o: Dictionary = lk[4]
	o.erase("char")
	o["age"] = 2
	o["hat"] = "doppi"
	o["female"] = false
	o["beard"] = 0.8
	o["walk"] = "M_OldWalk"
	o["idle"] = "M_OldIdle"
	var elder := Humanoid.build(lk[0], lk[1], lk[2], Color(0.8, 0.8, 0.78), o)
	I.room.add_child(elder)
	elder.position = I.origin + w + Vector3(0.2, 0, 4.6)
	elder.rotation.y = PI
	Humanoid.play(elder, "M_OldIdle")
	await get_tree().create_timer(0.1 if I.instant else 3.5).timeout
	if stage != "ride" or not is_instance_valid(youth):
		return
	main.hud.overhear("Yigit", "Otaxon, marhamat, o'tiring!", 3.2)
	Humanoid.play(youth, "M_SitToStand" if Humanoid.has_anim(youth, "M_SitToStand") else "Idle")
	var tw := youth.create_tween()
	tw.tween_interval(1.2)
	tw.tween_property(youth, "position", youth.position + Vector3(-0.7, 0, 0.9), 1.0)
	tw.tween_callback(func(): Humanoid.play(youth, "Idle"))
	var te := elder.create_tween()
	te.tween_interval(2.2)
	te.tween_property(elder, "position", I.origin + w + Vector3(0.95, 0, 3.2), 1.2)
	te.tween_callback(func():
		elder.rotation.y = -PI / 2.0
		Humanoid.play(elder, "M_Sit")
		main.hud.overhear("Otaxon", "Rahmat, bolam, umringdan baraka top!", 3.5))

func _book(model: Node3D) -> void:
	var sk: Skeleton3D = model.get_node_or_null("Armature/Skeleton3D")
	if sk == null:
		return
	var att := BoneAttachment3D.new()
	att.bone_name = "hand_r"
	sk.add_child(att)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.16, 0.22, 0.03)
	mi.mesh = bm
	mi.material_override = I._m(Color(0.7, 0.15, 0.15), 0.7)
	mi.position = Vector3(0.0, 0.1, 0.06)
	att.add_child(mi)

## Manzil bekatiga yetib kelish: bekat qaytadan quriladi (o'z rangi bilan), o'yinchi platformada.
func _end_ride() -> void:
	stage = "switch"
	I._fade(func():
		var from_p: Vector2 = main.city.metro[here][1]
		var to_p: Vector2 = main.city.metro[dest][1]
		main.state.hour = fmod(float(main.state.hour) + from_p.distance_to(to_p) / 1000.0 / 40.0 + 0.05, 24.0)
		var fin := _final
		I.rebuild_metro(dest)
		if fin >= 0:
			# o'tish bekati: yo'lak orqali boshqa liniyaga (to'lov qayta olinmaydi)
			I.metro.stage = "transfer"
			I.metro._final = fin
			main.hud.overhear("Diktor", "%s bekati. %s bekatiga o'tish." % [I.metro.name_of(I.metro.here), I.metro.name_of(fin)], 4.0)
		var f = main.foot
		f.position = I.origin + Vector3(3.6, -DEPTH + 0.12, (PLAT_Z0 + PLAT_Z1) / 2.0)
		f.facing = PI
		f.model.rotation.y = f.facing
		f.reset_physics_interpolation()
		main._snap_camera()
		main.hud.toast("Bekat: %s" % I.metro.name_of(I.metro.here), UI.CYAN))

## O'tish yo'lagi: boshqa liniya platformasiga, poyezd shu yerda asl manzilga kutiladi.
func _transfer() -> void:
	var fin := _final
	var to := -1
	# o'tish juftligi: shu bekatning ikkinchi nomi (Alisher Navoiy <-> Paxtakor)
	for xf in TP.METRO_XFER:
		for k in 2:
			if TP.norm(xf[k]) == TP.norm(name_of(here)):
				to = idx_of(xf[1 - k])
	if to < 0:
		to = fin
	stage = "switch"
	I._fade(func():
		I.rebuild_metro(to)
		var M = I.metro
		var f = main.foot
		f.position = I.origin + Vector3(-3.6, -DEPTH + 0.12, PLAT_Z0 + 6.0)
		f.facing = 0.0
		f.model.rotation.y = f.facing
		f.reset_physics_interpolation()
		main._snap_camera()
		main.hud.toast("O'tdingiz: %s · to'lov qayta olinmadi" % M.name_of(M.here), UI.CYAN)
		if fin != to:
			M._wait_train(fin)
		else:
			M.stage = "arrived")

func _exit() -> void:
	var p: Vector2 = main.city.metro[here][1]
	I.ret_pos = Vector3(p.x + 3.0, 0.3, p.y + 3.0)
	I.leave()


## Shaxmat pol (Paxtakor): katta plitkalar.
func _checker_mat(a: Color, b: Color) -> StandardMaterial3D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			img.set_pixel(x, y, a if ((x / 32) + (y / 32)) % 2 == 0 else b)
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE / 2.4
	m.roughness = 0.22
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

## Shift bezagi: "domes" sayoz gumbazlar qatori, "hidden" gumbaz ichidan yashirin yorug'lik, "alu" alyumin panellar.
func _ceiling(py: float, pc: float, pl: float, wall: Color, acc: Color, lc: Color) -> void:
	var ceil := String(_look.get("ceil", ""))
	var top := py + 5.25
	match ceil:
		"domes", "hidden":
			var dm: StandardMaterial3D = I._m(wall.lightened(0.3), 0.5, 0.0, "", 1.2, 0.7)
			var rim: StandardMaterial3D = I._m(acc, 0.3, 0.7)
			var glow: StandardMaterial3D = I._m(lc, 0.2, 0.0, "", 1.2, 2.2 if ceil == "hidden" else 0.0)
			for k in 9:
				var z := PLAT_Z0 + 6.0 + k * 8.0 + 4.0
				if z > PLAT_Z1 - 1.0:
					break
				for x in ([0.0] if ceil == "hidden" else [-5.6, 0.0, 5.6]):
					# gumbaz o'rni: shiftga yopishgan yumaloq yorug' panel (yarim shar shift ortida qolib ketardi)
					var mi := MeshInstance3D.new()
					var cm := CylinderMesh.new()
					var rr := 2.3 if x == 0.0 else 1.6
					cm.top_radius = rr
					cm.bottom_radius = rr * 0.92
					cm.height = 0.08
					cm.radial_segments = 32
					cm.rings = 1
					mi.mesh = cm
					mi.material_override = glow if ceil == "hidden" else dm
					mi.position = Vector3(x, top - 0.06, z)
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					I.room.add_child(mi)
					var sm := cm
					var ring := MeshInstance3D.new()
					var tm := TorusMesh.new()
					tm.inner_radius = sm.top_radius - 0.08
					tm.outer_radius = sm.top_radius + 0.06
					tm.rings = 24
					ring.mesh = tm
					ring.material_override = rim
					ring.position = Vector3(x, top - 0.1, z)
					ring.scale = Vector3(1, 0.5, 1)
					ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					I.room.add_child(ring)
		"alu":
			var al: StandardMaterial3D = I._m(Color(0.78, 0.8, 0.82), 0.3, 0.85)
			var strip: StandardMaterial3D = I._m(lc, 0.2, 0.0, "", 1.2, 2.0)
			var z := PLAT_Z0 - 1.0
			while z < PLAT_Z1 + 1.0:
				for x in [-6.0, -3.0, 0.0, 3.0, 6.0]:
					I._box(Vector3(2.7, 0.06, 1.7), Vector3(x, top - 0.1, z), al, false)
				I._box(Vector3(14.0, 0.04, 0.12), Vector3(0, top - 0.13, z + 0.95), strip, false)
				z += 2.0

## Devor pannolari (relslar ortida, oltin ramkada): sahna nomi ostida.
func _panels(py: float, pc: float, acc: Color, col: Color) -> void:
	var names: Array = _look.get("panels", [])
	if names.is_empty():
		return
	var frame: StandardMaterial3D = I._m(acc, 0.3, 0.75)
	var inner := _pattern_mat([_style[0] + "p", col.lightened(0.35), col.darkened(0.2), _style[3], _style[4], acc], 0)
	var k := 0
	for zz in [pc - 34.0, pc, pc + 34.0]:
		for sx in [-1.0, 1.0]:
			var x: float = sx * 10.02
			I._box(Vector3(0.08, 2.6, 5.2), Vector3(x, py + 3.1, zz), frame, false)
			I._box(Vector3(0.06, 2.3, 4.9), Vector3(x - sx * 0.03, py + 3.1, zz), inner, false)
			I._sign(String(names[k % names.size()]), Vector3(x - sx * 0.08, py + 1.6, zz), 46, acc.lightened(0.25), -sx * PI / 2.0, false)
			k += 1

## Liniya belgilari: platforma boshida yo'nalishlar ("... tomon") va devorda liniya sxemasi.
func _line_signs(py: float, li: Dictionary) -> void:
	if li.is_empty():
		return
	var sts: Array = li["st"]
	var slot := TP.metro_slots(name_of(here))
	var pos := 0
	for sl in slot:
		if TP.METRO_LINES[sl[0]] == li:
			pos = int(sl[1])
	var lcol: Color = li["col"]
	var plate: StandardMaterial3D = I._m(Color(0.06, 0.07, 0.09), 0.5)
	for side in [[1.0, sts[sts.size() - 1]], [-1.0, sts[0]]]:
		var x: float = side[0] * 3.9
		I._box(Vector3(2.6, 0.5, 0.06), Vector3(x, py + 3.7, PLAT_Z0 + 1.6), plate, false)
		var edge := pos == (sts.size() - 1 if side[0] > 0 else 0)
		I._sign(("%s tomon" % side[1]) if not edge else "Oxirgi bekat", Vector3(x, py + 3.7, PLAT_Z0 + 1.56), 40, lcol.lightened(0.4), PI, false)
	# sxema: liniyadagi bekatlar, "SIZ SHU YERDA"
	var names := PackedStringArray()
	for i in sts.size():
		names.append(("[ %s ]" % sts[i]) if i == pos else String(sts[i]))
	I._box(Vector3(0.06, 0.9, 16.0), Vector3(-10.0, py + 5.0 - 0.45, PLAT_Z0 + 8.0), plate, false)
	I._sign("%s liniyasi:  %s" % [li["name"], "  ·  ".join(names)], Vector3(-9.95, py + 4.6, PLAT_Z0 + 8.0), 26, lcol.lightened(0.45), PI / 2.0, false)

## Mis relyef: paxta ko'saklari va barglar (Paxtakor vestibyuli, o'zimiz chizgan).
func _cotton_relief(p: Vector3) -> void:
	var cu: StandardMaterial3D = I._m(Color(0.72, 0.42, 0.24), 0.35, 0.85)
	var white: StandardMaterial3D = I._m(Color(0.96, 0.95, 0.92), 0.9)
	I._box(Vector3(9.0, 1.5, 0.1), p, cu, false)
	for k in 7:
		var c := p + Vector3(-3.6 + k * 1.2, 0.05 * float(k % 2), -0.1)
		for j in 5:
			var a := TAU * j / 5.0
			I._box(Vector3(0.36, 0.06, 0.04), c + Vector3(cos(a) * 0.28, sin(a) * 0.28, 0.02), cu, false).rotation.z = a
		for j in 4:
			var a2 := TAU * j / 4.0 + 0.4
			I._ball(0.16, c + Vector3(cos(a2) * 0.13, sin(a2) * 0.13, -0.08), white)
