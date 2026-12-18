extends RefCounted
## "Rivier" savdo markazi ichi (40-band ro'yxatining 13-bandi). Tashqi bino: osm_landmarks "sohil".
## Ikki qavat: markazda tepasi shisha atrium, atrofida galereya, o'rtada ikki eskalator (yurib chiqiladi).
## Pastki va yuqori qavatda o'z nomli do'konlar (shisha vitrina, ichida mol, sotuvchi), kirishda
## ma'lumot stoli va qo'riqchi, atriumda kofe nuqtasi, yuqorida Anhor tomonga qaragan oziq-ovqat zali.
## Real brendlar yo'q: hamma do'kon nomlari o'ylab topilgan.
## Interiors.gd yordamchilari bilan quriladi (ShayxRooms kabi). Mahalliy koordinata: eshik z=0, x markazda.
const Humanoid = preload("res://scripts/humanoid.gd")
const UI = preload("res://scripts/ui_kit.gd")

static var I
static var _rng := RandomNumberGenerator.new()

const L2 := 5.0          # 2-qavat poli
const RT := 10.5         # tom (atrium shishasi)
const AX := 8.0          # atrium yarim kengligi (x)
const AZ0 := 7.0         # atrium old cheti
const AZ1 := 27.0        # atrium orqa cheti (oziq-ovqat zali boshlanadi)
const SHOP_D := 6.0      # do'kon chuqurligi
const ESC_A := 30.0      # eskalator qiyaligi, daraja

## [nomi, turi, vitrina rangi]: turi mol ko'rinishini tanlaydi
const SHOPS_1 := [["Ipak yo'li", "mato", Color(0.55, 0.12, 0.2)], ["Qadam", "poyabzal", Color(0.15, 0.2, 0.3)],
	["Signal", "telefon", Color(0.1, 0.45, 0.6)], ["Bolajon", "oyinchoq", Color(0.95, 0.6, 0.15)],
	["Bahor", "kiyim", Color(0.3, 0.55, 0.35)], ["Shirin", "shirinlik", Color(0.75, 0.3, 0.45)],
	["Nur optika", "optika", Color(0.2, 0.25, 0.28)], ["Oltin qo'l", "zargar", Color(0.5, 0.4, 0.15)]]
const SHOPS_2 := [["Chempion", "sport", Color(0.12, 0.35, 0.65)], ["Kitob olami", "kitob", Color(0.4, 0.25, 0.15)],
	["Uy-ro'zg'or", "uy", Color(0.35, 0.4, 0.42)], ["Lola", "atir", Color(0.8, 0.45, 0.55)],
	["Sarpo", "kiyim", Color(0.45, 0.2, 0.4)], ["Tezkor", "telefon", Color(0.15, 0.3, 0.25)],
	["Dilnoza", "kiyim", Color(0.7, 0.35, 0.25)], ["Bo'yra", "uy", Color(0.55, 0.45, 0.3)]]

static func seed_pois(city) -> void:
	var lm = city.get("landmarks")
	if lm == null or not "real_pois" in city or city.real_pois.has("rivier") or not lm.obbs.has("sohil"):
		return
	var o: Array = lm.obbs["sohil"]
	var c := Vector2(float(o[0]), float(o[1]))
	var ang := float(o[2])
	# old fasad Nurafshon ko'chasiga qaraydi (landmarks.city "sohil" front [0.393,-0.919]): qisqa o'q bo'yicha
	var front := Vector2(0.393, -0.919)
	var ax := Vector2(cos(ang), sin(ang))
	var half := float(o[3]) * 0.5 if absf(ax.dot(front)) > 0.7 else float(o[4]) * 0.5
	city.real_pois["rivier"] = c + front * (half + 3.0)

static func has(id: String) -> bool:
	return id == "rivier"

static func on_enter(it, _id: String) -> void:
	I = it
	I._say("Qo'riqchi", "Xush kelibsiz! Rivierga marhamat. Oziq-ovqat zali ikkinchi qavatda, eskalator o'rtada.")

static func build(it, _id: String, w: float, d: float) -> void:
	I = it
	_rng.seed = 7741 + int(I.main.state.day)
	var hw := w * 0.5
	_shell(hw, d)
	_upper(hw, d)
	_atrium(hw, d)
	_escalators()
	var i := 0
	for side in [-1.0, 1.0]:
		for k in 4:
			var z0 := 3.4 + float(k) * 6.9
			_shop(SHOPS_1[i], side, hw, z0, 6.6, 0.0)
			_shop(SHOPS_2[i], side, hw, z0, 6.6, L2)
			i += 1
	_entrance(hw)
	_kiosk(Vector3(5.2, 0, 10.0))
	_food_court(hw, d)
	_people(hw, d)

# ---------------- qobiq: pol, devorlar, tom ----------------

static func _shell(hw: float, d: float) -> void:
	var floor_m: Material = I._m(Color(0.93, 0.92, 0.88), 0.25, 0.0, "marble", 1.6)
	var band: Material = I._m(Color(0.42, 0.4, 0.38), 0.3, 0.0, "marble", 1.6)
	var wall: Material = I._m(Color(0.95, 0.94, 0.91), 0.85)
	I._box(Vector3(2 * hw + 0.4, 0.2, d + 0.4), Vector3(0, -0.1, d * 0.5), floor_m)
	# yo'lak bo'yidagi to'q tasma va atrium ostida yulduz naqsh
	for sx in [-1.0, 1.0]:
		I._box(Vector3(0.25, 0.012, d - 4.0), Vector3(sx * (AX + 0.6), 0.006, d * 0.5 + 1.0), band, false)
	var star: Material = I._m(Color(0.86, 0.7, 0.42), 0.3, 0.2)
	var cz := (AZ0 + AZ1) * 0.5
	I._cyl(3.4, 0.014, Vector3(0, 0.007, cz), band, false)
	for k in 2:
		var sq: MeshInstance3D = I._box(Vector3(4.0, 0.016, 4.0), Vector3(0, 0.009, cz), star, false)
		sq.rotation.y = PI * 0.25 * float(k)
	I._cyl(1.2, 0.018, Vector3(0, 0.01, cz), I._m(Color(0.12, 0.38, 0.55), 0.3), false)
	# tashqi devorlar (to'liq balandlik), orqa devor 2-qavatda shisha (Anhor ko'rinadi)
	for sx in [-1.0, 1.0]:
		I._box(Vector3(0.3, RT + 0.4, d + 0.4), Vector3(sx * (hw + 0.15), (RT + 0.4) * 0.5, d * 0.5), wall)
	I._box(Vector3(2 * hw + 0.6, L2 + 0.4, 0.3), Vector3(0, (L2 + 0.4) * 0.5, d + 0.15), wall)
	I._box(Vector3(2 * hw + 0.6, 1.2, 0.3), Vector3(0, RT - 0.4, d + 0.15), wall)
	# oldingi devor: eshik ochig'i x -2.2..2.2, y 0..3.4
	var fw := hw - 2.2
	for sx in [-1.0, 1.0]:
		I._box(Vector3(fw, RT + 0.4, 0.3), Vector3(sx * (2.2 + fw * 0.5), (RT + 0.4) * 0.5, -0.15), wall)
	I._box(Vector3(4.4, RT + 0.4 - 3.4, 0.3), Vector3(0, 3.4 + (RT + 0.4 - 3.4) * 0.5, -0.15), wall)
	# tom: atrium ustida shisha, qolgani gips shift
	var ceil: Material = I._m(Color(0.96, 0.96, 0.94), 0.95)
	for sx in [-1.0, 1.0]:
		I.ceilings.append(I._box(Vector3(hw - AX, 0.3, d + 0.4), Vector3(sx * (AX + (hw - AX) * 0.5), RT + 0.15, d * 0.5), ceil, false))
	I.ceilings.append(I._box(Vector3(2 * AX, 0.3, AZ0 + 0.2), Vector3(0, RT + 0.15, AZ0 * 0.5 - 0.1), ceil, false))
	I.ceilings.append(I._box(Vector3(2 * AX, 0.3, d - AZ1 + 0.2), Vector3(0, RT + 0.15, (AZ1 + d) * 0.5 + 0.1), ceil, false))

static func _upper(hw: float, d: float) -> void:
	# 2-qavat plitasi atrium bo'shlig'i atrofida (pastdan shift, tepadan pol)
	var slab: Material = I._m(Color(0.93, 0.92, 0.88), 0.3, 0.0, "marble", 1.6)
	var under: Material = I._m(Color(0.97, 0.97, 0.95), 0.95)
	var t := 0.45
	var y := L2 - t * 0.5
	var parts := [
		[Vector3(hw - AX, t, d), Vector3(-(AX + (hw - AX) * 0.5), y, d * 0.5)],
		[Vector3(hw - AX, t, d), Vector3(AX + (hw - AX) * 0.5, y, d * 0.5)],
		[Vector3(2 * AX, t, AZ0), Vector3(0, y, AZ0 * 0.5)],
		[Vector3(2 * AX, t, d - AZ1), Vector3(0, y, (AZ1 + d) * 0.5)]]
	for p in parts:
		I._box(p[0], p[1], slab)
		I._box(Vector3(p[0].x, 0.02, p[0].z), p[1] - Vector3(0, t * 0.5 + 0.011, 0), under, false)
	# pastki qavat shiftidagi yumaloq chiroqlar
	var dl: Material = I._m(Color(1.0, 0.97, 0.9), 0.5, 0.0, "", 1.2, 2.2)
	for sx in [-1.0, 1.0]:
		for k in 6:
			var z := 3.5 + float(k) * 5.5
			I._cyl(0.18, 0.02, Vector3(sx * (AX + 2.8), L2 - t - 0.012, z), dl, false)
			if k % 2 == 0:
				I._light(Vector3(sx * (AX + 2.8), L2 - 0.8, z), 0.9, 11.0)
				I._light(Vector3(sx * (AX + 2.8), RT - 0.8, z), 0.8, 11.0)
	# galereya panjarasi: shisha + po'lat dastak, eskalator chiqish joyida ochiq
	var gl: Material = I._m(Color(0.8, 0.9, 0.92, 0.22), 0.05, 0.3)
	var steel: Material = I._m(Color(0.72, 0.73, 0.74), 0.25, 0.9)
	for sx in [-1.0, 1.0]:
		_rail(Vector3(sx * AX, L2, AZ0), Vector3(sx * AX, L2, AZ1), gl, steel)
	_rail(Vector3(-AX, L2, AZ0), Vector3(AX, L2, AZ0), gl, steel)
	_rail(Vector3(-AX, L2, AZ1), Vector3(-2.3, L2, AZ1), gl, steel)
	_rail(Vector3(2.3, L2, AZ1), Vector3(AX, L2, AZ1), gl, steel)
	# plita chetidagi oq qoplama (pastdan chiroyli ko'rinsin)
	var fas: Material = I._m(Color(0.98, 0.98, 0.97), 0.6)
	for sx in [-1.0, 1.0]:
		I._box(Vector3(0.08, 0.7, AZ1 - AZ0), Vector3(sx * (AX - 0.04), L2 - 0.35, (AZ0 + AZ1) * 0.5), fas, false)
	I._box(Vector3(2 * AX, 0.7, 0.08), Vector3(0, L2 - 0.35, AZ0 + 0.04), fas, false)
	I._box(Vector3(2 * AX, 0.7, 0.08), Vector3(0, L2 - 0.35, AZ1 - 0.04), fas, false)

static func _rail(a: Vector3, b: Vector3, gl: Material, steel: Material) -> void:
	var m := (a + b) * 0.5
	var ln := a.distance_to(b)
	var along_x := absf(b.x - a.x) > absf(b.z - a.z)
	var sz := Vector3(ln, 1.05, 0.03) if along_x else Vector3(0.03, 1.05, ln)
	I._box(sz, m + Vector3(0, 0.525, 0), gl)
	I._box(Vector3(ln + 0.06, 0.06, 0.08) if along_x else Vector3(0.08, 0.06, ln + 0.06), m + Vector3(0, 1.08, 0), steel, false)

static func _atrium(hw: float, d: float) -> void:
	var col: Material = I._m(Color(0.97, 0.96, 0.94), 0.5)
	var ring: Material = I._m(Color(0.8, 0.66, 0.4), 0.35, 0.6)
	# ustunlar atrium burchaklarida va chetida
	for sx in [-1.0, 1.0]:
		for k in 4:
			var z := AZ0 + (AZ1 - AZ0) * float(k) / 3.0
			var p := Vector3(sx * (AX + 0.45), RT * 0.5, z)
			I._cyl(0.38, RT, p, col, true)
			I._cyl(0.42, 0.12, Vector3(p.x, L2 + 0.06, z), ring, false)
	# shisha tom: po'lat to'r va tepasida osmon nuri
	var beam: Material = I._m(Color(0.85, 0.86, 0.87), 0.3, 0.8)
	var sky: Material = I._m(Color(0.86, 0.92, 1.0), 0.9, 0.0, "", 1.2, 1.6)
	I._box(Vector3(2 * AX, 0.05, AZ1 - AZ0), Vector3(0, RT + 0.9, (AZ0 + AZ1) * 0.5), sky, false)
	var glass: Material = I._m(Color(0.75, 0.85, 0.9, 0.18), 0.04, 0.3)
	I._box(Vector3(2 * AX, 0.03, AZ1 - AZ0), Vector3(0, RT + 0.3, (AZ0 + AZ1) * 0.5), glass, false)
	for k in 9:
		var x := -AX + 2.0 * AX * float(k) / 8.0
		I._box(Vector3(0.12, 0.3, AZ1 - AZ0), Vector3(x, RT + 0.2, (AZ0 + AZ1) * 0.5), beam, false)
	for k in 6:
		var z := AZ0 + (AZ1 - AZ0) * float(k) / 5.0
		I._box(Vector3(2 * AX, 0.22, 0.1), Vector3(0, RT + 0.2, z), beam, false)
	for k in 3:
		I._light(Vector3(0, RT - 0.5, AZ0 + 4.0 + float(k) * 6.0), 1.6, 16.0, Color(0.95, 0.97, 1.0))
	# atrium shiftidan osilgan atlas (ikat) bayroqlari: Toshkent ranglari
	var ikat := [Color(0.1, 0.35, 0.7), Color(0.95, 0.75, 0.2), Color(0.85, 0.2, 0.25), Color(0.98, 0.97, 0.94), Color(0.12, 0.55, 0.5)]
	for k in 4:
		var bx := -5.0 + float(k) * 3.33
		var bz := AZ0 + 5.0 + float(k % 2) * 9.0
		for st in 5:
			var cl: Color = ikat[(st + k) % 5]
			var piece: MeshInstance3D = I._box(Vector3(0.24, 3.4 - 0.25 * float((st * 3 + k) % 3), 0.02), Vector3(bx - 0.48 + float(st) * 0.24, RT - 1.9, bz), I._m(cl, 0.85), false)
			piece.position.y = RT - 0.2 - piece.mesh.size.y * 0.5
		I._box(Vector3(1.3, 0.04, 0.04), Vector3(bx, RT - 0.18, bz), I._m(Color(0.8, 0.66, 0.4), 0.35, 0.6), false)
	# atrium orolchasi: daraxtcha va o'tirgichlar (eskalatorlar oldida)
	var stone: Material = I._m(Color(0.55, 0.53, 0.5), 0.5, 0.0, "marble", 1.4)
	var soil: Material = I._m(Color(0.25, 0.18, 0.12), 0.95)
	var c := Vector3(0, 0, 12.0)
	I._box(Vector3(5.0, 0.48, 2.4), c + Vector3(0, 0.24, 0), stone)
	I._box(Vector3(4.6, 0.04, 2.0), c + Vector3(0, 0.48, 0), soil, false)
	var trunk: Material = I._m(Color(0.42, 0.32, 0.22), 0.9)
	var leaf: Material = I._m(Color(0.2, 0.45, 0.22), 0.8)
	for k in 3:
		var tp := c + Vector3(-1.5 + 1.5 * float(k), 0.5, 0.1 * float(k % 2))
		var th := 2.4 + 0.5 * float(k % 2)
		I._cyl(0.07, th, tp + Vector3(0, th * 0.5, 0), trunk, false, null, 0.1)
		I._ball(0.75, tp + Vector3(0, th + 0.3, 0), leaf)
		I._ball(0.55, tp + Vector3(0.35, th - 0.1, 0.2), I._m(Color(0.24, 0.5, 0.25), 0.8))
	# o'tirgich: orolcha yonlarida yog'och o'rindiqlar (mehmonlar o'tiradi)
	var wd := Color(0.55, 0.36, 0.2)
	for sx in [-1.0, 1.0]:
		I._box(Vector3(1.6, 0.42, 0.5), Vector3(sx * 4.6, 0.21, 12.0), I._m(wd, 0.6))
		I._chair(Vector3(sx * 4.6 - 0.4, 0.0, 12.0), PI * 0.5 * -sx, wd, Vector3.INF, "bench")
		I._chair(Vector3(sx * 4.6 + 0.4, 0.0, 12.0), PI * 0.5 * -sx, wd, Vector3.INF, "bench")

# ---------------- eskalatorlar: yurib chiqiladigan qiya yo'lak ----------------

static func _escalators() -> void:
	var a := deg_to_rad(ESC_A)
	var run := L2 / tan(a)
	var ln := L2 / sin(a)
	var z0 := AZ1 - run
	var steel: Material = I._m(Color(0.62, 0.63, 0.64), 0.3, 0.9)
	var tread: Material = I._m(Color(0.25, 0.26, 0.27), 0.5, 0.7)
	var rub: Material = I._m(Color(0.05, 0.05, 0.05), 0.6)
	var gl: Material = I._m(Color(0.8, 0.9, 0.92, 0.25), 0.05, 0.3)
	var light: Material = I._m(Color(0.75, 0.9, 1.0), 0.5, 0.0, "", 1.2, 1.8)
	for sx in [-1.0, 1.0]:
		var pv := Node3D.new()
		pv.position = Vector3(sx * 1.25, 0, z0)
		pv.rotation.x = -a
		I.room.add_child(pv)
		I._box(Vector3(1.1, 0.12, ln), Vector3(0, -0.06, ln * 0.5), tread, true, pv)
		I._box(Vector3(1.5, 0.9, ln), Vector3(0, -0.6, ln * 0.5), steel, false, pv)
		for k in int(ln / 0.4):     # zinapoya qirralari (ko'zga zina bo'lib ko'rinsin)
			I._box(Vector3(1.08, 0.012, 0.02), Vector3(0, 0.006, 0.2 + float(k) * 0.4), steel, false, pv)
		for e in [-1.0, 1.0]:
			I._box(Vector3(0.025, 0.9, ln), Vector3(e * 0.6, 0.45, ln * 0.5), gl, true, pv)
			I._box(Vector3(0.09, 0.07, ln + 0.3), Vector3(e * 0.6, 0.93, ln * 0.5), rub, false, pv)
			I._box(Vector3(0.03, 0.02, ln), Vector3(e * 0.56, 0.08, ln * 0.5), light, false, pv)
		# pastki va yuqori tekis maydoncha (po'lat plita)
		I._box(Vector3(1.4, 0.02, 1.2), Vector3(sx * 1.25, 0.01, z0 - 0.6), steel, false)
		I._box(Vector3(1.4, 0.02, 1.2), Vector3(sx * 1.25, L2 + 0.01, AZ1 + 0.6), steel, false)
	# yo'nalish tablosi eskalator oldida, ikki oyoqli tayanchda
	var post: Material = I._m(Color(0.2, 0.21, 0.22), 0.35, 0.7)
	for sx in [-1.0, 1.0]:
		I._box(Vector3(0.06, 2.3, 0.06), Vector3(sx * 1.3, 1.15, z0 - 1.5), post, true)
	I._box(Vector3(2.9, 0.42, 0.06), Vector3(0, 2.3, z0 - 1.5), I._m(Color(0.1, 0.12, 0.14), 0.4), false)
	I._sign("2-qavat · Oziq-ovqat zali", Vector3(0, 2.3, z0 - 1.54), 30, Color(0.95, 0.97, 1.0), PI, false)

# ---------------- do'konlar ----------------

## side: -1 chap devor (vitrina +x ga qaraydi), 1 o'ng devor. y: qavat poli.
static func _shop(s: Array, side: float, hw: float, z0: float, wz: float, y: float) -> void:
	var nm: String = s[0]
	var kind: String = s[1]
	var tone: Color = s[2]
	var xin := side * (hw - SHOP_D)          # vitrina chizig'i
	var xb := side * hw                      # orqa devor
	var cz := z0 + wz * 0.5
	var hh := L2 - 0.5 if y == 0.0 else RT - L2 - 0.5
	var face := PI * 0.5 if side < 0 else -PI * 0.5   # vitrina qaragan tomon (atriumga)
	var floor_m: Material = I._m(tone.lerp(Color(0.85, 0.82, 0.76), 0.75), 0.5, 0.0, "wood" if kind in ["kitob", "uy", "mato"] else "white", 1.2)
	var back: Material = I._m(tone.lerp(Color(0.95, 0.94, 0.9), 0.55), 0.8)
	var dividers: Material = I._m(Color(0.9, 0.89, 0.86), 0.8)
	I._box(Vector3(SHOP_D, 0.02, wz - 0.2), Vector3((xin + xb) * 0.5, y + 0.011, cz), floor_m, false)
	I._box(Vector3(0.06, hh, wz - 0.2), Vector3(xb - side * 0.04, y + hh * 0.5, cz), back, false)
	for e in [z0, z0 + wz]:
		I._box(Vector3(SHOP_D, hh + 0.5, 0.2), Vector3((xin + xb) * 0.5, y + (hh + 0.5) * 0.5, e), dividers)
	# vitrina: ikki shisha bo'lak, o'rtada 1.8 m eshik ochig'i, alyuminiy rom, tepada nom taxtasi
	var gl: Material = I._m(Color(0.78, 0.88, 0.92, 0.16), 0.03, 0.3)
	var frame: Material = I._m(Color(0.2, 0.21, 0.22), 0.35, 0.7)
	var gw := (wz - 1.8) * 0.5 - 0.1
	for e in [-1.0, 1.0]:
		var gz: float = cz + e * (0.9 + gw * 0.5)
		I._box(Vector3(0.03, 3.0, gw), Vector3(xin, y + 1.5, gz), gl)
		I._box(Vector3(0.08, 3.0, 0.06), Vector3(xin, y + 1.5, cz + e * 0.9), frame, false)
	I._box(Vector3(0.1, 0.06, wz - 0.2), Vector3(xin, y + 3.0, cz), frame, false)
	var fas: Material = I._m(tone, 0.45, 0.2)
	I._box(Vector3(0.12, hh - 3.0, wz - 0.2), Vector3(xin, y + 3.0 + (hh - 3.0) * 0.5, cz), fas, false)
	var lbl: Label3D = I._sign(nm, Vector3(xin - side * 0.08, y + 3.0 + (hh - 3.0) * 0.5, cz), 72, Color(1.0, 0.97, 0.9), face, true)
	lbl.pixel_size = 0.006
	I._light(Vector3((xin + xb) * 0.5, y + hh - 0.4, cz), 0.7, 7.0, Color(1.0, 0.95, 0.88))
	# ichidagi mol: turiga qarab
	var inner_x := xb - side * 0.5
	match kind:
		"kiyim", "mato", "sport":
			for r in 3:
				var rz := cz - 2.0 + float(r) * 2.0
				var rx := (xin + xb) * 0.5 + side * 0.2
				I._box(Vector3(0.04, 0.04, 1.4), Vector3(rx, y + 1.5, rz), frame, false)
				for k in 7:
					var hc := Color.from_hsv(fmod(_rng.randf() + (0.6 if kind == "sport" else 0.0), 1.0), 0.35 + 0.4 * _rng.randf(), 0.35 + 0.5 * _rng.randf())
					I._box(Vector3(0.42, 0.75, 0.05), Vector3(rx, y + 1.08, rz - 0.6 + float(k) * 0.2), I._m(hc, 0.9), false)
			_shelf(inner_x, y, cz, wz, side, kind)
		_:
			_shelf(inner_x, y, cz, wz, side, kind)
			# peshtaxta (vitrina ichida, o'rtada)
			var cx := (xin + xb) * 0.5 - side * 0.4
			I._box(Vector3(0.7, 1.0, 2.4), Vector3(cx, y + 0.5, cz), I._m(Color(0.92, 0.91, 0.88), 0.4))
			I._box(Vector3(0.66, 0.3, 2.36), Vector3(cx, y + 1.15, cz), I._m(Color(0.8, 0.9, 0.95, 0.3), 0.05, 0.2), false)
			for k in 6:
				I._box(Vector3(0.18, 0.06, 0.25), Vector3(cx, y + 1.04, cz - 0.9 + float(k) * 0.36), I._m(_goods_col(kind), 0.4, 0.3 if kind in ["zargar", "optika", "telefon"] else 0.0), false)
	if y == 0.0:
		var who := "Sotuvchi"
		var sp: Node3D = I._npc(Vector3(inner_x - side * 1.2, y, cz + 1.6), face, "Idle", "", tone.lightened(0.2))
		var line := _shop_line(nm, kind)
		I._spot(Vector3(xin - side * 0.2, 0, cz), 1.6, "E: %s do'koni · sotuvchi" % nm, func():
			I.focus = sp
			if kind == "shirinlik":
				_sweets()
			else:
				I._say(who, line))

static func _shelf(x: float, y: float, cz: float, wz: float, side: float, kind: String) -> void:
	var sh: Material = I._m(Color(0.93, 0.92, 0.9), 0.6)
	I._box(Vector3(0.5, 2.4, wz - 1.4), Vector3(x, y + 1.2, cz), sh)
	for lv in 4:
		var ly := y + 0.4 + float(lv) * 0.52
		I._box(Vector3(0.52, 0.03, wz - 1.4), Vector3(x - side * 0.01, ly, cz), I._m(Color(0.75, 0.74, 0.72), 0.5, 0.3), false)
		var n := int((wz - 1.6) / 0.42)
		for k in n:
			if _rng.randf() < 0.18:
				continue
			var bh := 0.18 + 0.22 * _rng.randf()
			I._box(Vector3(0.32, bh, 0.3), Vector3(x - side * 0.08, ly + bh * 0.5 + 0.015, cz - (wz - 1.6) * 0.5 + 0.21 + float(k) * 0.42), I._m(_goods_col(kind), 0.7), false)

static func _goods_col(kind: String) -> Color:
	match kind:
		"zargar":
			return Color(0.92, 0.75, 0.3).lerp(Color(0.9, 0.9, 0.92), _rng.randf() * 0.5)
		"telefon", "optika":
			return Color(0.08, 0.08, 0.1).lerp(Color(0.8, 0.82, 0.85), _rng.randf())
		"kitob":
			return Color.from_hsv(_rng.randf(), 0.5, 0.35 + 0.4 * _rng.randf())
		"shirinlik", "oyinchoq":
			return Color.from_hsv(_rng.randf(), 0.6, 0.85)
		_:
			return Color.from_hsv(_rng.randf(), 0.3 + 0.3 * _rng.randf(), 0.4 + 0.5 * _rng.randf())

static func _shop_line(nm: String, kind: String) -> String:
	match kind:
		"telefon":
			return "Telefon kerakmi? SIM-karta esa \"Aloqa+\" do'konida, pasport bilan."
		"poyabzal":
			return "Qishga issiq etik keldi. O'lchamingiz nechchi?"
		"zargar":
			return "To'yga tayyorgarlikmi? Uzuk, sirg'a, hammasi bor. Faqat aytib qo'yay: qimmat."
		"kitob":
			return "Yangi kitoblar o'ng tomonda. O'zbek adabiyoti ham ko'p."
		"oyinchoq":
			return "Bolajonlarga sovg'ami? Mana bu mashinacha zo'r yuradi!"
		"optika":
			return "Ko'zingizni tekshirib beramiz, o'n daqiqa."
		_:
			return "%s ga xush kelibsiz! Bemalol ko'ring, kerak bo'lsa chaqiring." % nm

static func _sweets() -> void:
	if I.main.story == null or I.main.story.dialog_open:
		return
	I.main.story.ask([["Sotuvchi", "Shirinlik qaysidan? Navvot ham bor, pishmish ham."]], "Pishmish (12 000)", "Halva (25 000)", func(i: int):
		_buy(I.main.econ.price(25000 if i == 1 else 12000) as int, "Rivier: shirinlik", 8.0, 6.0, "Sotuvchi"))

static func _buy(pr: int, reason: String, hunger: float, energy: float, who: String) -> void:
	var st = I.main.state
	if st.money < pr:
		I.main.hud.toast("Pul yetmaydi", Color(1, 0.5, 0.35))
		return
	st.add_money(-pr, reason)
	st.hunger = minf(100.0, float(st.hunger) + hunger)
	st.energy = minf(100.0, float(st.energy) + energy)
	if I.main.snd != null:
		I.main.snd.play("coins", -6.0)
	I.main.hud.overhear(who, "Rahmat! Yoqimli ishtaha!")
	st.message("Rivier", "Chek: %s — %s so'm. Rahmat!" % [reason.trim_prefix("Rivier: "), UI.fmt(pr)])

# ---------------- kirish, kofe, oziq-ovqat zali ----------------

static func _entrance(hw: float) -> void:
	var gl: Material = I._m(Color(0.78, 0.88, 0.92, 0.18), 0.03, 0.3)
	var frame: Material = I._m(Color(0.2, 0.21, 0.22), 0.35, 0.7)
	# shisha tambur: ikki yon devor, ichki eshik ochiq
	for sx in [-1.0, 1.0]:
		I._box(Vector3(0.03, 3.2, 2.6), Vector3(sx * 2.2, 1.6, 1.4), gl)
		I._box(Vector3(0.08, 3.2, 0.08), Vector3(sx * 2.2, 1.6, 2.7), frame, false)
	I._box(Vector3(4.5, 0.12, 2.8), Vector3(0, 3.26, 1.4), frame, false)
	I._box(Vector3(3.6, 0.015, 2.2), Vector3(0, 0.008, 1.4), I._m(Color(0.16, 0.16, 0.17), 0.95), false)   # oyoq artgich
	I._sign("CHIQISH", Vector3(0, 3.0, 0.02), 30, Color(0.1, 0.75, 0.35), 0.0, false)
	I._spot(Vector3(0, 0, 0.9), 1.3, "E: Chiqish", I.leave)
	# ma'lumot stoli (chapda) va qo'riqchi
	var desk: Material = I._m(Color(0.95, 0.94, 0.92), 0.4)
	I._box(Vector3(2.6, 1.05, 0.8), Vector3(-5.0, 0.525, 4.6), desk)
	I._box(Vector3(2.64, 0.06, 0.84), Vector3(-5.0, 1.08, 4.6), I._m(Color(0.12, 0.38, 0.55), 0.3), false)
	I._sign("Ma'lumot", Vector3(-5.0, 0.7, 4.19), 34, Color(0.12, 0.38, 0.55), PI, false)
	var info: Node3D = I._npc(Vector3(-5.0, 0, 5.4), PI, "Idle", "", Color(0.12, 0.38, 0.55))
	I._spot(Vector3(-5.0, 0, 3.6), 1.4, "E: Ma'lumot stoli", func():
		I.focus = info
		I._say("Administrator", "Kiyim do'konlari ikki qavatda, oziq-ovqat zali tepada, Anhor tomonda. Hojatxona ham tepada."))
	I._npc(Vector3(3.2, 0, 3.6), PI, "Idle", "", Color(0.15, 0.17, 0.2))
	# shiftdan osilgan katta yo'nalish tablosi
	I._box(Vector3(5.0, 0.8, 0.08), Vector3(0, L2 - 1.1, AZ0 - 0.3), I._m(Color(0.1, 0.12, 0.14), 0.4), false)
	I._sign("Do'konlar  ·  Oziq-ovqat zali 2-qavatda  ·  Do'konlar", Vector3(0, L2 - 1.1, AZ0 - 0.35), 26, Color(1, 1, 1), PI, false)

static func _kiosk(c: Vector3) -> void:
	var wood: Material = I._m(Color(0.42, 0.28, 0.17), 0.6, 0.0, "wood", 1.0)
	var top: Material = I._m(Color(0.95, 0.94, 0.92), 0.3)
	I._box(Vector3(2.2, 1.05, 1.6), c + Vector3(0, 0.525, 0), wood)
	I._box(Vector3(2.3, 0.05, 1.7), c + Vector3(0, 1.075, 0), top, false)
	I._cyl(0.18, 0.4, c + Vector3(0.5, 1.3, 0.2), I._m(Color(0.75, 0.76, 0.78), 0.3, 0.9), false)   # kofe mashinasi
	I._box(Vector3(0.5, 0.45, 0.4), c + Vector3(-0.4, 1.32, 0.2), I._m(Color(0.15, 0.15, 0.16), 0.3, 0.6), false)
	I._box(Vector3(0.06, 2.4, 0.06), c + Vector3(-1.05, 1.2, -0.75), I._m(Color(0.2, 0.2, 0.2), 0.4, 0.7), false)
	I._box(Vector3(1.6, 0.45, 0.06), c + Vector3(-0.3, 2.3, -0.75), I._m(Color(0.42, 0.24, 0.14), 0.5), false)
	I._sign("Qahva burchagi", c + Vector3(-0.3, 2.3, -0.79), 30, Color(1, 0.95, 0.85), PI, true)
	var bar: Node3D = I._npc(c + Vector3(0, 0, 0.55), PI, "Idle", "", Color(0.35, 0.22, 0.14))
	I._spot(c + Vector3(0, 0, -1.3), 1.4, "E: Qahva burchagi · buyurtma", func():
		I.focus = bar
		if I.main.story == null or I.main.story.dialog_open:
			return
		I.main.story.ask([["Barista", "Qanaqa beray? Kapuchino ko'pikli, ko'k choy ham bor."]], "Ko'k choy (8 000)", "Kapuchino (22 000)", func(i: int):
			_buy(I.main.econ.price(22000 if i == 1 else 8000) as int, "Rivier: " + ("kapuchino" if i == 1 else "ko'k choy"), 2.0, 14.0 if i == 1 else 8.0, "Barista")))
	for k in 3:
		var tp := c + Vector3(-2.8 + float(k) * 0.2, 0, 1.8 + float(k) * 1.3)
		I._cyl(0.35, 0.03, tp + Vector3(0, 0.74, 0), top, false)
		I._cyl(0.04, 0.74, tp + Vector3(0, 0.37, 0), I._m(Color(0.2, 0.2, 0.2), 0.4, 0.7), true)
		I._chair(tp + Vector3(0.65, 0, 0), -PI * 0.5, Color(0.3, 0.3, 0.32), tp)

static func _food_court(hw: float, d: float) -> void:
	var y := L2
	# orqa devor: katta oyna, tashqarida Anhor bo'yi (yashil daraxtlar va osmon nuri)
	var gl: Material = I._m(Color(0.75, 0.85, 0.9, 0.14), 0.03, 0.3)
	var mull: Material = I._m(Color(0.2, 0.21, 0.22), 0.35, 0.7)
	var sky: Material = I._m(Color(0.78, 0.87, 0.97), 0.9, 0.0, "", 1.2, 1.3)
	var trees: Material = I._m(Color(0.36, 0.48, 0.36, 0.9), 0.9, 0.0, "", 1.2, 0.5)   # havo pardasi ortidagi Anhor daraxtlari
	var wh := RT - 1.0 - (y + 0.4)
	I._box(Vector3(2 * hw, wh, 0.03), Vector3(0, y + 0.4 + wh * 0.5, d - 0.05), gl)
	for k in 11:
		I._box(Vector3(0.08, wh, 0.12), Vector3(-hw + 2.0 * hw * float(k) / 10.0, y + 0.4 + wh * 0.5, d - 0.05), mull, false)
	I._box(Vector3(2 * hw, 0.1, 0.14), Vector3(0, y + 0.4 + wh * 0.62, d - 0.05), mull, false)
	I._box(Vector3(2 * hw + 20, 9.0, 0.1), Vector3(0, y + 4.0, d + 8.0), sky, false)
	for k in 14:
		var tx := -hw - 6.0 + float(k) * (2 * hw + 12.0) / 13.0
		I._ball(2.0 + 0.8 * _rng.randf(), Vector3(tx, y + 1.0 + _rng.randf(), d + 6.0), trees)
	var big: Label3D = I._sign("RIVIER", Vector3(0, RT - 0.4, d - 0.25), 120, Color(0.98, 0.62, 0.2), PI, true)
	big.pixel_size = 0.008
	# ovqat peshtaxtalari: chapda milliy taomlar, o'ngda lavash va gril
	var counters := [["Qozon", Vector3(-hw + 3.5, y, d - 3.0), Color(0.55, 0.18, 0.12), "osh"], ["Tandir gril", Vector3(hw - 3.5, y, d - 3.0), Color(0.2, 0.3, 0.35), "lavash"]]
	for ct in counters:
		var p: Vector3 = ct[1]
		var tone: Color = ct[2]
		I._box(Vector3(4.0, 1.05, 0.8), p + Vector3(0, 0.525, 0), I._m(tone, 0.5))
		I._box(Vector3(4.1, 0.05, 0.9), p + Vector3(0, 1.075, 0), I._m(Color(0.9, 0.9, 0.9), 0.25, 0.4), false)
		I._box(Vector3(4.4, 0.7, 0.1), p + Vector3(0, 3.4, 0.7), I._m(tone.darkened(0.3), 0.5), false)
		I._sign(String(ct[0]), p + Vector3(0, 3.4, 0.64), 56, Color(1, 0.95, 0.85), PI, true)
		I._box(Vector3(4.0, 2.6, 0.06), p + Vector3(0, 1.3, 1.3), I._m(tone.lerp(Color.WHITE, 0.7), 0.8), false)
		var cook: Node3D = I._cook(p + Vector3(0, 0, 0.8), PI, "Idle")
		var kind: String = ct[3]
		var nm: String = ct[0]
		I._spot(p + Vector3(0, 0, -1.0), 1.5, "E: %s · buyurtma" % nm, func():
			I.focus = cook
			if I.main.story == null or I.main.story.dialog_open:
				return
			if kind == "osh":
				I.main.story.ask([["Oshpaz", "Osh bugun to'y oshi, qazi bilan. Yoki mastava?"]], "Mastava (28 000)", "To'y oshi (45 000)", func(i: int):
					_buy(I.main.econ.price(45000 if i == 1 else 28000) as int, "Rivier: " + ("to'y oshi" if i == 1 else "mastava"), 45.0 if i == 1 else 30.0, 6.0, "Oshpaz"))
			else:
				I.main.story.ask([["Oshpaz", "Lavash tovuqlimi, mol go'shtlimi?"]], "Tovuqli (32 000)", "Mol go'shtli (38 000)", func(i: int):
					_buy(I.main.econ.price(38000 if i == 1 else 32000) as int, "Rivier: lavash", 35.0, 5.0, "Oshpaz")))
	# stollar: oziq-ovqat zali bo'ylab, ba'zilarida mehmonlar
	var tm: Material = I._m(Color(0.96, 0.95, 0.93), 0.35)
	var leg: Material = I._m(Color(0.2, 0.2, 0.22), 0.4, 0.7)
	var chair_c := [Color(0.85, 0.55, 0.2), Color(0.2, 0.45, 0.5), Color(0.9, 0.9, 0.88)]
	var k := 0
	for row in 2:
		for c in 6:
			var tx := -10.0 + float(c) * 4.0 + (1.0 if row == 1 else 0.0)
			var tz := AZ1 + 1.8 + float(row) * 2.2
			if absf(tx) < 2.6 and row == 0:
				continue      # eskalator chiqish joyi bo'sh
			var t := Vector3(tx, y, tz)
			I._box(Vector3(1.1, 0.04, 0.75), t + Vector3(0, 0.76, 0), tm, false)
			I._box(Vector3(0.08, 0.74, 0.08), t + Vector3(0, 0.37, 0), leg, true)
			var cc: Color = chair_c[k % 3]
			var s1: Dictionary = I._chair(t + Vector3(0, 0, -0.6), 0.0, cc, t)
			var s2: Dictionary = I._chair(t + Vector3(0, 0, 0.6), PI, cc, t)
			if (k * 7) % 3 == 0:
				I._seat_guest(s1, ["eat", "M_SitDrink"])
			if (k * 5) % 4 == 1:
				I._seat_guest(s2, ["eat", "M_SitTalk", "M_SitDrink"])
			k += 1
	for x in [-6.0, 6.0]:
		I._light(Vector3(x, RT - 0.8, d - 3.5), 1.0, 12.0, Color(1.0, 0.93, 0.82))
	I._plant(Vector3(-hw + 1.0, y, AZ1 + 0.8))
	I._plant(Vector3(hw - 1.0, y, AZ1 + 0.8))

# ---------------- xaridorlar ----------------

static func _people(hw: float, d: float) -> void:
	var hr := float(I.main.state.hour)
	var n := 8 if hr < 12.0 else (16 if hr < 18.0 else 12)
	var lanes := [-(AX + 2.8), AX + 2.8]
	for i in n:
		var upper := i % 3 == 2
		var y := L2 if upper else 0.0
		var lx: float = lanes[i % 2] + _rng.randf_range(-1.2, 1.2)
		var z := _rng.randf_range(4.0, d - 2.0) if not upper else _rng.randf_range(5.0, AZ1 - 1.0)
		var p: Node3D = I._npc(Vector3(lx, y, z), 0.0 if _rng.randf() < 0.5 else PI, "Idle")
		if i % 2 == 0:
			_stroll(p, Vector3(lx, y, 4.5 if not upper else 5.0), Vector3(lx, y, (d - 3.0) if not upper else AZ1 - 1.0))
		elif _rng.randf() < 0.5:
			Humanoid.play(p, "M_Phone" if Humanoid.has_anim(p, "M_Phone") else "Idle")
	# ikki-uch kishi galereya panjarasiga suyanib pastga qarab turibdi
	for k in 3:
		var sx := -1.0 if k % 2 == 0 else 1.0
		I._npc(Vector3(sx * (AX + 0.6), L2, 10.0 + float(k) * 5.0), -sx * PI * 0.5, "Idle")

static func _stroll(p: Node3D, a: Vector3, b: Vector3) -> void:
	if p == null or not is_instance_valid(p) or I.room == null or not is_instance_valid(I.room):
		return
	I._walk(p, b, func():
		var tm: SceneTreeTimer = I.room.get_tree().create_timer(2.0 + _rng.randf() * 4.0)
		tm.timeout.connect(func(): _stroll(p, b, a)), 1.1)
