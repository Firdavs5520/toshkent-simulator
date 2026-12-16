extends RefCounted
## O'z uyingiz (yo'l xaritasi 30): Chilonzor panel uyidagi ikki xonali kvartira, ichida yurib yashaladi.
## Dahliz, hammom, oshxona, yotoqxona, mehmonxona. Har ish o'z joyida, animatsiya bilan:
## karavotda uxlash, dushda yuvinish, plitada osh damlash, muzlatkichdan ovqat, supurgi bilan tozalash.
## Interiors.gd yordamchilari (_box, _m, _spot, _light...) bilan quriladi; xona "home" (slot 16).
const Humanoid = preload("res://scripts/humanoid.gd")
const UI = preload("res://scripts/ui_kit.gd")

const HH := 2.75            # shift balandligi (panel uy)
const T := 0.12             # devor qalinligi
const XW := 4.8             # yarim kenglik
const D := 10.5             # chuqurlik
const HALL := 0.9           # dahliz yarim kengligi
const SPLIT := 6.5          # mehmonxona boshlanadi
const DOOR_H := 2.1

static var I                # Interiors (joriy)

static func build(it) -> void:
	I = it
	var st = I.main.state
	var night: bool = float(I.main.nt) > 0.5
	_floors()
	_walls()
	_windows(night)
	_lights(night)
	_hall(st)
	_bath(st)
	_kitchen(st)
	_bedroom(st)
	_living(st, night)
	if float(st.home_clean) < 0.45:
		_mess()
	_arrive()

## Uyga kirganda dahlizda poyabzalni yechadi (ANI O_PoyabzalYech), keyin harakat erkin.
static func _arrive() -> void:
	if I.instant:
		return
	await I.get_tree().process_frame
	var f = I.main.foot
	if f == null or not Humanoid.has_anim(f.model, "O_PoyabzalYech"):
		return
	I.lock = true
	f.velocity = Vector3.ZERO
	f.act("O_PoyabzalYech", 3.4)
	await I.get_tree().create_timer(3.4).timeout
	I.lock = false

# ---------- qobiq ----------

static func _floors() -> void:
	var wood: Material = I._m(Color(0.95, 0.9, 0.85), 0.7, 0.0, "wood", 1.6)
	var lino: Material = I._m(Color(0.78, 0.7, 0.6), 0.75, 0.0, "wood", 1.0)
	var tile: Material = I._m(Color.WHITE, 0.3, 0.0, "white", 0.9)
	var terra: Material = I._m(Color(0.95, 0.92, 0.88), 0.5, 0.0, "terra", 0.9)
	_floor(Vector2(-HALL, HALL), Vector2(0, SPLIT), lino)
	_floor(Vector2(-XW, -HALL), Vector2(0, 2.8), tile)
	_floor(Vector2(-XW, -HALL), Vector2(2.8, SPLIT), terra)
	_floor(Vector2(HALL, XW), Vector2(0, SPLIT), wood)
	_floor(Vector2(-XW, XW), Vector2(SPLIT, D), wood)
	var c: MeshInstance3D = I._box(Vector3(XW * 2.0 + 0.4, 0.15, D + 0.4), Vector3(0, HH + 0.075, D / 2.0), I._m(Color(0.95, 0.95, 0.93), 0.95))
	I.ceilings.append(c)

static func _floor(xr: Vector2, zr: Vector2, mat: Material) -> void:
	I._box(Vector3(xr.y - xr.x, 0.2, zr.y - zr.x), Vector3((xr.x + xr.y) / 2.0, -0.1, (zr.x + zr.y) / 2.0), mat)

## Devor x = const bo'ylab (z0..z1), eshik o'rinlari [markaz z, kenglik].
static func _wall_x(x: float, z0: float, z1: float, doors: Array, mat: Material, mat2: Material = null) -> void:
	var cuts: Array = []
	for d in doors:
		cuts.append(Vector2(float(d[0]) - float(d[1]) / 2.0, float(d[0]) + float(d[1]) / 2.0))
	var a := z0
	for c in cuts:
		_seg_x(x, a, c.x, 0.0, HH, mat, mat2)
		_seg_x(x, c.x, c.y, DOOR_H, HH, mat, mat2)
		_door_frame(Vector3(x, 0, (c.x + c.y) / 2.0), c.y - c.x, true)
		a = c.y
	_seg_x(x, a, z1, 0.0, HH, mat, mat2)

static func _seg_x(x: float, z0: float, z1: float, y0: float, y1: float, mat: Material, mat2: Material) -> void:
	if z1 - z0 < 0.01:
		return
	var m: Material = mat
	I._box(Vector3(T, y1 - y0, z1 - z0), Vector3(x, (y0 + y1) / 2.0, (z0 + z1) / 2.0), m, y0 < 0.5)
	if mat2 != null and y0 < 0.5:
		# pastki kafel yoki panel (bir tomonda)
		I._box(Vector3(T + 0.02, 1.2, z1 - z0), Vector3(x, 0.6, (z0 + z1) / 2.0), mat2, false)

static func _wall_z(z: float, x0: float, x1: float, doors: Array, mat: Material) -> void:
	var a := x0
	for d in doors:
		var c0: float = float(d[0]) - float(d[1]) / 2.0
		var c1: float = float(d[0]) + float(d[1]) / 2.0
		_seg_z(z, a, c0, 0.0, HH, mat)
		_seg_z(z, c0, c1, DOOR_H, HH, mat)
		_door_frame(Vector3((c0 + c1) / 2.0, 0, z), c1 - c0, false)
		a = c1
	_seg_z(z, a, x1, 0.0, HH, mat)

static func _seg_z(z: float, x0: float, x1: float, y0: float, y1: float, mat: Material) -> void:
	if x1 - x0 < 0.01:
		return
	I._box(Vector3(x1 - x0, y1 - y0, T), Vector3((x0 + x1) / 2.0, (y0 + y1) / 2.0, z), mat, y0 < 0.5)

## Eshik o'rni atrofida oq yog'och nalichnik.
static func _door_frame(c: Vector3, w: float, along_z: bool) -> void:
	var fm: Material = I._m(Color(0.93, 0.92, 0.88), 0.5)
	var th := T + 0.05
	if along_z:
		I._box(Vector3(th, 0.08, w + 0.16), Vector3(c.x, DOOR_H + 0.04, c.z), fm, false)
		for s in [-1.0, 1.0]:
			I._box(Vector3(th, DOOR_H, 0.08), Vector3(c.x, DOOR_H / 2.0, c.z + s * (w / 2.0 + 0.04)), fm, false)
	else:
		I._box(Vector3(w + 0.16, 0.08, th), Vector3(c.x, DOOR_H + 0.04, c.z), fm, false)
		for s in [-1.0, 1.0]:
			I._box(Vector3(0.08, DOOR_H, th), Vector3(c.x + s * (w / 2.0 + 0.04), DOOR_H / 2.0, c.z), fm, false)

static func _walls() -> void:
	var outer: Material = I._m(Color(0.92, 0.88, 0.8), 0.92)
	var hallc: Material = I._m(Color(0.86, 0.8, 0.7), 0.92)
	var bathc: Material = I._m(Color.WHITE, 0.3, 0.0, "white", 0.6)
	var kit_tile: Material = I._m(Color(0.95, 0.97, 1.0), 0.3, 0.0, "white", 0.5)
	var bedc: Material = I._m(Color(0.78, 0.84, 0.88), 0.92)
	# tashqi devorlar
	I._box(Vector3(XW * 2.0 + 0.24, HH, T), Vector3(0, HH / 2.0, D + T / 2.0), outer)
	_seg_z(-T / 2.0, -XW, -HALL + 0.0, 0.0, HH, bathc)
	_seg_z(-T / 2.0, HALL, XW, 0.0, HH, bedc)
	I._box(Vector3(T, HH, D), Vector3(-XW - T / 2.0, HH / 2.0, D / 2.0), outer)
	I._box(Vector3(T, HH, D), Vector3(XW + T / 2.0, HH / 2.0, D / 2.0), outer)
	# kirish eshigi devori (dahliz)
	_seg_z(-T / 2.0, -HALL, -0.48, 0.0, HH, hallc)
	_seg_z(-T / 2.0, 0.48, HALL, 0.0, HH, hallc)
	_seg_z(-T / 2.0, -0.48, 0.48, DOOR_H, HH, hallc)
	# dahliz devorlari: chapda hammom va oshxona, o'ngda yotoqxona eshigi
	_wall_x(-HALL, 0.0, SPLIT, [[1.6, 0.8], [4.8, 0.9]], hallc)
	_wall_x(HALL, 0.0, SPLIT, [[3.6, 0.9]], hallc)
	# hammom-oshxona orasi
	_seg_z(2.8, -XW, -HALL, 0.0, HH, bathc)
	# oshxona va yotoqxona bilan mehmonxona orasi (dahliz oxiri ochiq)
	_wall_z(SPLIT, -XW, -HALL, [], outer)
	_wall_z(SPLIT, HALL, XW, [], bedc)
	# hammom ichida kafel (devorlarning ichki tomoniga yupqa qatlam)
	I._box(Vector3(0.02, HH - 0.1, 2.7), Vector3(-XW + 0.01, HH / 2.0, 1.4), bathc, false)
	# oshxona: ish yuzasi ustida kafel fartuk
	I._box(Vector3(0.02, 0.7, 1.8), Vector3(-XW + 0.01, 1.25, 5.45), kit_tile, false)
	# plintuslar
	var pl: Material = I._m(Color(0.42, 0.3, 0.2), 0.6)
	for z in [SPLIT + 0.08, D - 0.02]:
		I._box(Vector3(XW * 2.0, 0.08, 0.03), Vector3(0, 0.04, z), pl, false)
	for x in [-XW + 0.02, XW - 0.02]:
		I._box(Vector3(0.03, 0.08, D - SPLIT), Vector3(x, 0.04, (SPLIT + D) / 2.0), pl, false)
	# mehmonxona: gul naqshli gulqog'oz chizig'i (frizi)
	var fr: Material = I._m(Color(0.62, 0.42, 0.25), 0.8)
	I._box(Vector3(XW * 2.0, 0.1, 0.02), Vector3(0, 2.35, D - 0.07), fr, false)
	for x in [-XW + 0.07, XW - 0.07]:
		I._box(Vector3(0.02, 0.1, D - SPLIT), Vector3(x, 2.35, (SPLIT + D) / 2.0), fr, false)

static func _window(c: Vector3, yaw: float, size: Vector2, night: bool, curtain := Color(0, 0, 0, 0)) -> void:
	var fw := Vector3(sin(yaw), 0, cos(yaw))       # xona ichiga qaragan normal
	var view: Material = I._view_mat(night)
	I._quad(size, c + fw * 0.005, view, yaw)
	var glass: Material = I._m(Color(0.75, 0.85, 0.9, 0.16), 0.04, 0.3)
	var fm: Material = I._m(Color(0.95, 0.95, 0.94), 0.45)
	var pv := Node3D.new()
	pv.position = c
	pv.rotation.y = yaw
	I.room.add_child(pv)
	I._box(Vector3(size.x, size.y, 0.02), Vector3(0, 0, 0.03), glass, false, pv)
	for s in [-1.0, 1.0]:
		I._box(Vector3(0.07, size.y + 0.1, 0.1), Vector3(s * size.x / 2.0, 0, 0.05), fm, false, pv)
		I._box(Vector3(size.x + 0.1, 0.07, 0.1), Vector3(0, s * size.y / 2.0, 0.05), fm, false, pv)
	I._box(Vector3(0.05, size.y, 0.06), Vector3(0, 0, 0.05), fm, false, pv)
	I._box(Vector3(size.x + 0.3, 0.05, 0.24), Vector3(0, -size.y / 2.0 - 0.05, 0.12), fm, false, pv)   # deraza tokchasi
	if curtain.a > 0.0:
		var cm: Material = I._m(curtain, 0.95)
		for s in [-1.0, 1.0]:
			for k in 4:
				var b: MeshInstance3D = I._box(Vector3(0.12, size.y + 0.55, 0.05), Vector3(s * (size.x / 2.0 + 0.12 + float(k) * 0.1), 0.0, 0.18 + float(k % 2) * 0.04), cm, false, pv)
				b.position.y = 0.2
		I._box(Vector3(size.x + 1.3, 0.04, 0.04), Vector3(0, size.y / 2.0 + 0.48, 0.18), I._m(Color(0.7, 0.62, 0.4), 0.3, 0.8), false, pv)

static func _windows(night: bool) -> void:
	_window(Vector3(-XW, 2.0, 3.9), PI / 2.0, Vector2(1.1, 1.05), night, Color(0.95, 0.92, 0.82))
	_window(Vector3(XW, 1.55, 4.6), -PI / 2.0, Vector2(1.4, 1.5), night, Color(0.32, 0.38, 0.6))
	_window(Vector3(-2.6, 1.55, D), PI, Vector2(1.5, 1.5), night, Color(0.62, 0.15, 0.16))
	# balkon eshigi (shishali) + deraza
	_window(Vector3(2.4, 1.25, D), PI, Vector2(0.8, 2.1), night)
	_window(Vector3(3.6, 1.55, D), PI, Vector2(1.0, 1.5), night, Color(0.62, 0.15, 0.16))

static func _lamp(pos: Vector3, energy: float, rng: float, shadow := false, chandelier := false) -> void:
	var warm := Color(1.0, 0.86, 0.66)
	var shade: Material = I._m(Color(1.0, 0.94, 0.82), 0.5, 0.0, "", 1.0, 1.6)
	I._cyl(0.012, 0.35, pos + Vector3(0, -0.17, 0), I._m(Color(0.3, 0.3, 0.3), 0.5, 0.6))
	if chandelier:
		var brass: Material = I._m(Color(0.8, 0.62, 0.3), 0.3, 0.9)
		I._cyl(0.35, 0.03, pos + Vector3(0, -0.36, 0), brass)
		for k in 5:
			var a := float(k) * TAU / 5.0
			I._ball(0.08, pos + Vector3(cos(a) * 0.33, -0.3, sin(a) * 0.33), shade)
	else:
		I._cyl(0.24, 0.2, pos + Vector3(0, -0.42, 0), shade, false, null, 0.12)
	I._light(pos + Vector3(0, -0.6, 0), energy, rng, warm, shadow)

static func _lights(night: bool) -> void:
	var k := 1.0 if night else 0.7
	_lamp(Vector3(0, HH, 2.6), 0.7 * k, 5.0)
	_lamp(Vector3(-2.85, HH, 1.4), 0.6 * k, 4.0)
	_lamp(Vector3(-2.85, HH, 4.6), 0.8 * k, 5.0)
	_lamp(Vector3(2.85, HH, 3.2), 0.8 * k, 6.0)
	_lamp(Vector3(0, HH, 8.5), 1.1 * k, 8.0, true, true)

# ---------- xonalar ----------

static func _hall(st) -> void:
	# kirish eshigi: qoplamali temir eshik, ko'zcha, tutqich, qulf
	var dm: Material = I._m(Color(0.32, 0.2, 0.13), 0.55, 0.2, "wood", 0.9)
	I._box(Vector3(0.92, 2.06, 0.06), Vector3(0, 1.03, 0.02), dm, false)
	var steel: Material = I._m(Color(0.75, 0.7, 0.55), 0.3, 0.9)
	I._box(Vector3(0.14, 0.03, 0.05), Vector3(0.33, 1.0, 0.08), steel, false)
	I._ball(0.02, Vector3(0, 1.55, 0.06), steel)
	I._box(Vector3(0.05, 0.12, 0.02), Vector3(0.33, 1.12, 0.06), steel, false)
	I._spot(Vector3(0, 0, 0.75), 0.95, "E: Chiqish (hovli va garaj)", I.leave)
	# poyabzal javoni, kalish, ilgich va paltolar
	var wd: Material = I._m(Color(0.55, 0.38, 0.22), 0.6, 0.0, "wood", 0.8)
	I._box(Vector3(0.35, 0.45, 0.7), Vector3(-0.7, 0.225, 0.55), wd)
	for i in 3:
		I._box(Vector3(0.11, 0.08, 0.27), Vector3(-0.75 + float(i % 2) * 0.12, 0.49, 0.32 + float(i) * 0.22), I._m([Color(0.1, 0.1, 0.1), Color(0.35, 0.2, 0.1), Color(0.6, 0.6, 0.62)][i], 0.6), false)
	I._box(Vector3(0.04, 0.05, 0.8), Vector3(HALL - 0.08, 1.7, 1.0), wd, false)
	var coats := [Color(0.15, 0.17, 0.22), Color(0.45, 0.3, 0.2)]
	for i in 2:
		I._box(Vector3(0.12, 0.85, 0.42), Vector3(HALL - 0.14, 1.25, 0.75 + float(i) * 0.48), I._m(coats[i], 0.95), false)
	# oyna va kichik stol: uy daftari (jihozlar, garaj)
	var mr := Node3D.new()
	mr.position = Vector3(HALL - 0.07, 0, 2.2)
	mr.rotation.y = -PI / 2.0
	I.room.add_child(mr)
	I._box(Vector3(0.6, 1.0, 0.04), Vector3(0, 1.45, 0), I._m(Color(0.35, 0.25, 0.15), 0.5), false, mr)
	I._box(Vector3(0.52, 0.92, 0.02), Vector3(0, 1.45, 0.025), I._m(Color(0.66, 0.72, 0.76), 0.08, 0.65), false, mr)
	I._box(Vector3(0.38, 0.75, 0.6), Vector3(-0.68, 0.375, 3.2), wd)
	I._box(Vector3(0.22, 0.03, 0.3), Vector3(-0.68, 0.765, 3.15), I._m(Color(0.1, 0.32, 0.5), 0.7), false)
	I._box(Vector3(0.12, 0.08, 0.06), Vector3(-0.62, 0.8, 3.4), I._m(Color(0.1, 0.1, 0.1), 0.4), false)  # uy telefoni
	I._spot(Vector3(-0.3, 0, 3.2), 0.75, "E: Uy daftari: jihozlar, uy hayvoni, garaj", func(): I._open_menu("home"))
	# elektr hisoblagich qutisi
	I._box(Vector3(0.05, 0.45, 0.32), Vector3(-HALL + 0.03, 2.1, 0.45), I._m(Color(0.85, 0.85, 0.82), 0.6), false)
	# supurgi burchakda
	var broom := Node3D.new()
	broom.position = Vector3(0.72, 0, 6.05)
	broom.rotation.z = 0.12
	I.room.add_child(broom)
	I._cyl(0.015, 1.1, Vector3(0, 0.75, 0), I._m(Color(0.6, 0.45, 0.25), 0.7), false, broom)
	I._cyl(0.1, 0.35, Vector3(0, 0.17, 0), I._m(Color(0.75, 0.6, 0.3), 0.95), false, broom, 0.16)
	I._spot(Vector3(0.3, 0, 5.8), 0.8, func(): return "E: Uyni supurib tozalash (1,5 soat) · tozalik %d%%" % int(float(st.home_clean) * 100.0), _clean)

static func _bath(st) -> void:
	var white: Material = I._m(Color(0.96, 0.96, 0.96), 0.15)
	var chrome: Material = I._m(Color(0.85, 0.86, 0.88), 0.15, 1.0)
	# dush burchagi: poddon, shisha, dush boshi
	I._box(Vector3(0.9, 0.12, 0.9), Vector3(-4.3, 0.06, 0.5), white)
	var glass: Material = I._m(Color(0.8, 0.9, 0.95, 0.18), 0.03, 0.2)
	I._box(Vector3(0.02, 1.9, 0.9), Vector3(-3.84, 1.07, 0.5), glass, false)
	I._box(Vector3(0.45, 1.9, 0.02), Vector3(-4.07, 1.07, 0.95), glass, false)
	I._cyl(0.015, 1.1, Vector3(-4.72, 1.5, 0.5), chrome)
	var head: MeshInstance3D = I._cyl(0.09, 0.03, Vector3(-4.6, 2.05, 0.5), chrome)
	head.rotation.z = 0.5
	I._spot(Vector3(-4.3, 0, 0.6), 0.8, "E: Dush qabul qilish", _shower)
	# rakovina, ko'zgu, polka
	I._box(Vector3(0.55, 0.8, 0.42), Vector3(-2.3, 0.4, 0.27), I._m(Color(0.9, 0.9, 0.88), 0.5))
	I._box(Vector3(0.6, 0.12, 0.48), Vector3(-2.3, 0.86, 0.27), white)
	I._cyl(0.012, 0.18, Vector3(-2.3, 1.0, 0.1), chrome)
	I._box(Vector3(0.5, 0.7, 0.03), Vector3(-2.3, 1.55, 0.02), I._m(Color(0.66, 0.72, 0.76), 0.08, 0.65), false)
	I._box(Vector3(0.5, 0.03, 0.12), Vector3(-2.3, 1.15, 0.08), white, false)
	I._spot(Vector3(-2.3, 0, 0.8), 0.6, "E: Yuz yuvish", _wash_face)
	# unitaz
	I._cyl(0.2, 0.42, Vector3(-4.35, 0.21, 2.25), white, true, null, 0.16)
	I._box(Vector3(0.42, 0.04, 0.5), Vector3(-4.35, 0.44, 2.2), white, false)
	I._box(Vector3(0.18, 0.5, 0.4), Vector3(-4.66, 0.7, 2.25), white, false)
	# sochiq
	I._box(Vector3(0.04, 0.55, 0.35), Vector3(-1.0, 1.25, 0.6), I._m(Color(0.35, 0.6, 0.75), 0.95), false)
	# kir yuvish: mashina bo'lsa mashina, bo'lmasa tog'ora
	if "Kir yuvish mashinasi" in st.furniture:
		I._box(Vector3(0.6, 0.85, 0.58), Vector3(-3.25, 0.425, 2.45), I._m(Color(0.95, 0.95, 0.96), 0.3))
		I._cyl(0.2, 0.03, Vector3(-3.25, 0.5, 2.15), I._m(Color(0.3, 0.35, 0.4, 0.8), 0.05, 0.4)).rotation.x = PI / 2.0
		I._spot(Vector3(-3.25, 0, 1.8), 0.7, "E: Kir yuvish (1 soat)", func(): _laundry(false))
	else:
		I._cyl(0.32, 0.2, Vector3(-3.25, 0.1, 2.35), I._m(Color(0.6, 0.62, 0.65), 0.3, 0.8), false, null, 0.26)
		I._spot(Vector3(-3.25, 0, 1.85), 0.7, "E: Qo'lda kir yuvish (2 soat)", func(): _laundry(true))

static func _kitchen(st) -> void:
	var cab: Material = I._m(Color(0.86, 0.78, 0.62), 0.6)
	var top: Material = I._m(Color(0.3, 0.28, 0.26), 0.35)
	var white: Material = I._m(Color(0.95, 0.95, 0.94), 0.3)
	var steel: Material = I._m(Color(0.75, 0.76, 0.78), 0.25, 0.9)
	# ish yuzasi (deraza ostida rakovina)
	I._box(Vector3(0.6, 0.86, 2.5), Vector3(-4.5, 0.43, 4.25), cab)
	I._box(Vector3(0.64, 0.04, 2.5), Vector3(-4.48, 0.88, 4.25), top, false)
	I._box(Vector3(0.42, 0.05, 0.5), Vector3(-4.5, 0.88, 3.9), steel, false)
	I._cyl(0.012, 0.25, Vector3(-4.72, 1.02, 3.9), steel)
	for i in 4:
		I._box(Vector3(0.02, 0.7, 0.58), Vector3(-4.19, 0.43, 3.25 + float(i) * 0.62), I._m(Color(0.8, 0.72, 0.56), 0.6), false)
	# osma shkaflar
	I._box(Vector3(0.35, 0.65, 1.3), Vector3(-4.62, 2.2, 5.6), cab, false)
	# gaz plita, qozon
	I._box(Vector3(0.6, 0.86, 0.6), Vector3(-4.5, 0.43, 5.85), white)
	I._box(Vector3(0.02, 0.4, 0.5), Vector3(-4.19, 0.45, 5.85), I._m(Color(0.1, 0.1, 0.12), 0.2), false)
	for k in 4:
		I._cyl(0.07, 0.02, Vector3(-4.62 + float(k % 2) * 0.26, 0.875, 5.7 + float(k / 2) * 0.3), I._m(Color(0.12, 0.12, 0.12), 0.4, 0.5))
	I._cyl(0.2, 0.18, Vector3(-4.49, 0.97, 5.72), I._m(Color(0.18, 0.18, 0.2), 0.35, 0.8), false, null, 0.14)   # qozon
	I._spot(Vector3(-3.95, 0, 5.8), 0.75, func(): return "E: Qozon osib osh damlash (masalliq %s so'm)" % UI.fmt(I.main.style.cook_cost()), _cook)
	# choynak
	I._ball(0.09, Vector3(-4.6, 0.97, 6.0), I._m(Color(0.85, 0.2, 0.15), 0.3))
	I._spot(Vector3(-3.95, 0, 3.3), 0.7, "E: Choy damlash", _tea)
	# muzlatkich
	I._box(Vector3(0.62, 1.75, 0.62), Vector3(-1.38, 0.875, 6.13), white)
	I._box(Vector3(0.6, 0.015, 0.02), Vector3(-1.38, 1.2, 5.81), I._m(Color(0.7, 0.7, 0.7), 0.4), false)
	I._box(Vector3(0.03, 0.35, 0.04), Vector3(-1.62, 1.45, 5.8), steel, false)
	I._box(Vector3(0.08, 0.08, 0.01), Vector3(-1.25, 1.55, 5.81), I._m(Color(0.1, 0.5, 0.9), 0.5), false)   # magnit
	I._spot(Vector3(-1.38, 0, 5.4), 0.6, func(): return "E: Muzlatkich: ovqat (%d porsiya)" % int(st.fridge), _fridge)
	# stol, dasturxon, ikki kursi
	I._box(Vector3(0.9, 0.04, 0.75), Vector3(-2.6, 0.74, 4.2), I._m(Color(0.6, 0.42, 0.26), 0.6, 0.0, "wood", 1.0))
	I._box(Vector3(0.96, 0.006, 0.8), Vector3(-2.6, 0.763, 4.2), I._m(Color(0.95, 0.9, 0.78), 0.9), false)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			I._box(Vector3(0.04, 0.72, 0.04), Vector3(-2.6 + sx * 0.4, 0.36, 4.2 + sz * 0.32), I._m(Color(0.35, 0.25, 0.15), 0.6), false)
	I._chair(Vector3(-2.6, 0, 3.55), 0.0, Color(0.55, 0.38, 0.22), Vector3(-2.6, 0.76, 4.2))
	I._chair(Vector3(-2.6, 0, 4.85), PI, Color(0.55, 0.38, 0.22), Vector3(-2.6, 0.76, 4.2))
	I._ball(0.1, Vector3(-2.5, 0.82, 4.2), I._m(Color(0.95, 0.9, 0.8), 0.4))   # non savatchasi o'rnida
	I._cyl(0.12, 0.05, Vector3(-2.75, 0.79, 4.25), I._m(Color(0.2, 0.35, 0.75), 0.3))   # lagan

static func _bedroom(st) -> void:
	var wood: Material = I._m(Color(0.42, 0.27, 0.16), 0.55, 0.0, "wood", 0.9)
	# karavot: bosh tomoni devorda, ikat ko'rpa, ikki yostiq
	I._box(Vector3(2.05, 0.32, 1.65), Vector3(3.75, 0.16, 1.55), wood)
	I._box(Vector3(0.08, 1.0, 1.65), Vector3(XW - 0.06, 0.5, 1.55), wood, false)
	I._box(Vector3(1.95, 0.2, 1.55), Vector3(3.75, 0.42, 1.55), I._m(Color(0.95, 0.95, 0.92), 0.9), false)
	for z in [1.15, 1.95]:
		I._box(Vector3(0.35, 0.14, 0.6), Vector3(4.45, 0.58, z), I._m(Color(0.97, 0.96, 0.92), 0.95), false)
	var ikat := ImageTexture.create_from_image(_ikat_img())
	var bm := StandardMaterial3D.new()
	bm.albedo_texture = ikat
	bm.roughness = 0.95
	I._box(Vector3(1.45, 0.06, 1.62), Vector3(3.45, 0.55, 1.55), bm, false)
	I._spot(Vector3(2.45, 0, 1.55), 1.1, func(): return "E: Uxlash (ertalab 8:00 gacha)" if _night_h() else "E: Dam olish (2 soat)", _sleep)
	# tumbochka va chiroq
	I._box(Vector3(0.42, 0.5, 0.42), Vector3(4.5, 0.25, 0.3), wood)
	I._cyl(0.1, 0.25, Vector3(4.5, 0.62, 0.3), I._m(Color(1.0, 0.92, 0.75), 0.5, 0.0, "", 1.0, 1.0), false, null, 0.13)
	# kiyim javoni (ko'zguli eshik)
	I._box(Vector3(1.6, 2.2, 0.58), Vector3(3.35, 1.1, SPLIT - 0.35), wood)
	I._box(Vector3(0.6, 1.7, 0.02), Vector3(3.75, 1.2, SPLIT - 0.65), I._m(Color(0.66, 0.72, 0.76), 0.08, 0.65), false)
	for x in [2.95, 3.38]:
		I._box(Vector3(0.02, 0.2, 0.03), Vector3(x, 1.1, SPLIT - 0.66), I._m(Color(0.8, 0.7, 0.4), 0.3, 0.8), false)
	# kompyuter stoli (sotib olingan bo'lsa monitor va tizim bloki)
	I._box(Vector3(1.1, 0.04, 0.58), Vector3(1.6, 0.74, SPLIT - 0.36), wood)
	for sx in [-0.5, 0.5]:
		I._box(Vector3(0.04, 0.72, 0.55), Vector3(1.6 + sx, 0.36, SPLIT - 0.36), wood, false)
	if "Kompyuter" in st.furniture:
		I._box(Vector3(0.55, 0.34, 0.03), Vector3(1.6, 1.0, SPLIT - 0.5), I._m(Color(0.08, 0.08, 0.1), 0.3), false)
		I._box(Vector3(0.5, 0.29, 0.01), Vector3(1.6, 1.0, SPLIT - 0.52), I._m(Color(0.2, 0.45, 0.8), 0.3, 0.0, "", 1.0, 1.2), false)
		I._box(Vector3(0.2, 0.42, 0.42), Vector3(2.05, 0.21, SPLIT - 0.4), I._m(Color(0.1, 0.1, 0.12), 0.4))
		I._box(Vector3(0.4, 0.02, 0.14), Vector3(1.6, 0.77, SPLIT - 0.2), I._m(Color(0.15, 0.15, 0.16), 0.4), false)
		I._spot(Vector3(1.6, 0, SPLIT - 1.1), 0.7, "E: Kompyuter: blogga surat joylash", func(): _say_toast(I.main.style.post_photo()))
	else:
		I._box(Vector3(0.3, 0.04, 0.22), Vector3(1.5, 0.78, SPLIT - 0.4), I._m(Color(0.6, 0.15, 0.12), 0.7), false)   # kitoblar
	I._gilam(Vector3(3.75, 1.55, 0.02), 0.0, Vector2(1.7, 1.15), 1)    # devordagi gilam
	_rug(Vector3(2.3, 0.012, 3.6), 0.0, Vector2(1.4, 2.0), 1)

static func _living(st, night: bool) -> void:
	var wood: Material = I._m(Color(0.4, 0.26, 0.15), 0.5, 0.0, "wood", 0.9)
	I._gilam(Vector3(-XW + 0.02, 1.6, 8.5), PI / 2.0, Vector2(2.0, 1.3), 0)    # divan ustidagi gilam
	_rug(Vector3(0.2, 0.012, 8.5), PI / 2.0, Vector2(2.8, 4.2), 0)
	# divan (yoki eski kreslo) chap devorda
	var sofa: Material = I._m(Color(0.42, 0.18, 0.16) if "Divan" in st.furniture else Color(0.38, 0.36, 0.3), 0.95)
	var sl := 2.2 if "Divan" in st.furniture else 0.9
	I._box(Vector3(0.85, 0.42, sl), Vector3(-XW + 0.45, 0.21, 8.5), sofa)
	I._box(Vector3(0.22, 0.5, sl), Vector3(-XW + 0.15, 0.68, 8.5), sofa, false)
	for s in [-1.0, 1.0]:
		I._box(Vector3(0.85, 0.22, 0.18), Vector3(-XW + 0.45, 0.52, 8.5 + s * (sl / 2.0 - 0.09)), sofa, false)
	I.seats.append({"p": I.origin + Vector3(-XW + 0.62, 0.0, 8.5), "yaw": PI / 2.0, "free": true, "table": Vector3.INF, "kind": "chair"})
	# past stol (xontaxta), dasturxon, choynak-piyola
	I._box(Vector3(1.2, 0.06, 0.8), Vector3(-1.6, 0.42, 8.5), wood)
	for sx in [-0.52, 0.52]:
		for sz in [-0.33, 0.33]:
			I._box(Vector3(0.05, 0.4, 0.05), Vector3(-1.6 + sx, 0.2, 8.5 + sz), wood, false)
	I._box(Vector3(1.0, 0.005, 0.6), Vector3(-1.6, 0.455, 8.5), I._m(Color(0.65, 0.12, 0.14), 0.9), false)
	I._ball(0.07, Vector3(-1.75, 0.52, 8.45), I._m(Color(0.15, 0.35, 0.7), 0.3))
	for k in 3:
		I._cyl(0.035, 0.05, Vector3(-1.45 + float(k) * 0.1, 0.485, 8.65), I._m(Color(0.95, 0.95, 0.95), 0.3))
	I._spot(Vector3(-1.6, 0, 7.75), 0.75, func(): return "E: Mehmon chaqirish, dasturxon (%s so'm)" % UI.fmt(I.main.econ.price(220000)), func(): _say_toast(I.main.style.invite_guests()))
	# televizor tumbasi o'ng devorda
	I._box(Vector3(0.45, 0.5, 1.6), Vector3(XW - 0.25, 0.25, 8.5), wood)
	if "Televizor" in st.furniture:
		I._box(Vector3(0.05, 0.62, 1.05), Vector3(XW - 0.22, 0.86, 8.5), I._m(Color(0.05, 0.05, 0.06), 0.2), false)
		I._box(Vector3(0.01, 0.56, 0.98), Vector3(XW - 0.25, 0.86, 8.5), I._m(Color(0.35, 0.5, 0.8), 0.3, 0.0, "", 1.0, 1.6 if night else 1.0), false)
		I._spot(Vector3(XW - 1.6, 0, 8.5), 1.0, "E: Televizor: yangiliklar", _tv)
	else:
		I._box(Vector3(0.3, 0.3, 0.3), Vector3(XW - 0.25, 0.65, 8.2), I._m(Color(0.3, 0.22, 0.15), 0.6), false)   # eski radio
	if "Konditsioner" in st.furniture:
		I._box(Vector3(0.2, 0.28, 0.9), Vector3(XW - 0.1, 2.55, 7.3), I._m(Color(0.95, 0.95, 0.96), 0.4), false)
	# tokcha, gul, devordagi surat
	I._tokcha(Vector3(-0.4, 0, D - 0.02), PI)
	I._plant(Vector3(XW - 0.5, 0, D - 0.5))
	if st.pet != "":
		_pet(String(st.pet), Vector3(0.9, 0, 8.9))

## Poldagi gilam (devordagi gilam teksturasi bilan, yotqizilgan).
static func _rug(pos: Vector3, yaw: float, size: Vector2, kind: int) -> void:
	if not I._gilam_tex.has(kind):
		return
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_texture = I._gilam_tex[kind]
	gm.roughness = 1.0
	mi.material_override = gm
	mi.position = pos
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	I.room.add_child(mi)

## Uy hayvoni: gilam ustida yotgan mushuk yoki it (o'z primitiv modeli).
static func _pet(kind: String, p: Vector3) -> void:
	var cat := kind == "Mushuk"
	var fur: Material = I._m(Color(0.85, 0.55, 0.25) if cat else Color(0.45, 0.32, 0.2), 0.95)
	var s := 1.0 if cat else 1.6
	var body: MeshInstance3D = I._ball(0.14 * s, p + Vector3(0, 0.11 * s, 0), fur)
	body.scale = Vector3(1.0, 0.75, 1.6)
	I._ball(0.09 * s, p + Vector3(0, 0.2 * s, 0.26 * s), fur)
	for sx in [-1.0, 1.0]:
		var ear: MeshInstance3D = I._cyl(0.0, 0.07 * s, p + Vector3(sx * 0.05 * s, 0.3 * s, 0.27 * s), fur, false, null, 0.03 * s)
		ear.rotation.z = -sx * 0.25
	var tail: MeshInstance3D = I._cyl(0.02 * s, 0.3 * s, p + Vector3(0.12 * s, 0.05, -0.22 * s), fur)
	tail.rotation = Vector3(PI / 2.0, 0.6, 0)
	I._spot(p, 0.9, "E: %sni erkalash" % kind, func():
		_sfx("meow" if cat else "dog_bark", -8.0 if cat else -14.0)
		I.main.style.bump(4.0, "uy hayvoni")
		_say_toast("%s xursand, kayfiyat ko'tarildi" % kind))

## Tartibsizlik: uy tozaligi past bo'lsa kiyimlar, idishlar, qog'ozlar sochilib yotadi.
static func _mess() -> void:
	var cols := [Color(0.2, 0.25, 0.4), Color(0.6, 0.1, 0.1), Color(0.85, 0.85, 0.8)]
	var spots := [Vector3(2.2, 0.03, 2.8), Vector3(-3.9, 0.45, 8.9), Vector3(1.3, 0.03, 9.4), Vector3(0.3, 0.03, 4.4)]
	for i in spots.size():
		var b: MeshInstance3D = I._box(Vector3(0.45, 0.06, 0.35), spots[i], I._m(cols[i % 3], 0.95), false)
		b.rotation.y = float(i) * 0.9
	for k in 3:
		I._cyl(0.1, 0.02, Vector3(-2.75 + float(k) * 0.18, 0.78, 4.05), I._m(Color(0.9, 0.9, 0.88), 0.3))
	for k in 5:
		I._ball(0.04, Vector3(-1.0 + float(k) * 0.55, 0.04, 7.2 + float(k % 2) * 1.6), I._m(Color(0.95, 0.95, 0.9), 0.9))

static func _ikat_img() -> Image:
	var w := 64
	var img := Image.create(w, w, false, Image.FORMAT_RGB8)
	var pal := [Color(0.55, 0.08, 0.15), Color(0.95, 0.8, 0.3), Color(0.1, 0.3, 0.55), Color(0.95, 0.92, 0.85)]
	for y in w:
		for x in w:
			var u := absf(float((x + int(sin(float(y) * 0.4) * 2.0)) % 16) - 8.0)
			var v := absf(float(y % 16) - 8.0)
			var d := u + v * 0.6
			img.set_pixel(x, y, pal[0] if d > 7.0 else (pal[1] if d > 5.0 else (pal[2] if d > 2.5 else pal[3])))
	img.generate_mipmaps()
	return img

# ---------- harakatlar ----------

static func _night_h() -> bool:
	var h: float = float(I.main.state.hour)
	return h >= 20.0 or h < 6.0

static func _say_toast(t: String) -> void:
	I.main.hud.toast(t, UI.CYAN)

## O'yinchini joyga qo'yib, animatsiya bilan harakat (yurish to'xtaydi).
static func _pose(local: Vector3, yaw: float, anim: String, t: float) -> void:
	var f = I.main.foot
	f.position = I.origin + local + Vector3(0, 0.05, 0)
	f.velocity = Vector3.ZERO
	f.facing = yaw
	f.model.rotation.y = yaw
	f.reset_physics_interpolation()
	f.act(anim if Humanoid.has_anim(f.model, anim) else "Idle", t)

static func _busy_do(local: Vector3, yaw: float, anim: String, t: float, done: Callable) -> void:
	I.lock = true
	_pose(local, yaw, anim, t)
	await I.get_tree().create_timer(0.05 if I.instant else t).timeout
	I.lock = false
	done.call()

## Harakat ovozi (97): bir martalik namuna.
static func _sfx(cat: String, db := -8.0) -> void:
	if I.main.snd != null and not I.instant:
		I.main.snd.play(cat, db)

## Davomli ovoz (dush suvi): t soniyadan keyin so'nadi.
static func _loop(cat: String, db: float, t: float) -> AudioStreamPlayer:
	var snd = I.main.snd
	if snd == null or I.instant or not snd.has(cat):
		return null
	var p := AudioStreamPlayer.new()
	p.stream = snd._pick(cat)
	p.volume_db = db
	p.bus = "SFX"
	I.add_child(p)
	p.play()
	var tw := p.create_tween()
	tw.tween_interval(maxf(0.1, t - 0.6))
	tw.tween_property(p, "volume_db", -40.0, 0.6)
	tw.tween_callback(p.queue_free)
	return p

static func _sleep() -> void:
	var st = I.main.state
	var full := _night_h()
	I.lock = true
	_sfx("creak", -8.0)
	_sfx("cloth", -10.0)
	_pose(Vector3(3.6, 0.45, 1.55), PI / 2.0, "M_Sleep", 4.0)
	var to_h := 8.0 if full else fmod(float(st.hour) + 2.0, 24.0)
	var finish := func():
		if full:
			if float(st.hour) > 8.0:
				st.day += 1
			st.hour = 8.0
			I.main.life.slept()
		else:
			st.hour = to_h
			st.energy = minf(100.0, float(st.energy) + 35.0)
		I.main._update_env(true)
		I.main.save_game()
		# uyg'onib kerishadi (ANI O_Chozilish; klip bo'lmasa oddiy turish)
		_pose(Vector3(2.45, 0, 1.55), PI / 2.0, "O_Chozilish", 3.6)
		I.lock = false
	if I.instant or I.main.cinema == null:
		finish.call()
	else:
		await I.get_tree().create_timer(1.2).timeout
		I.main.cinema.sleep_card(float(st.hour), to_h, finish)

static func _shower() -> void:
	var st = I.main.state
	I._steam(Vector3(-4.3, 1.9, 0.5), 22)
	_loop("water_loop", -10.0, 3.0)
	await _busy_do(Vector3(-4.3, 0.12, 0.5), PI / 2.0, "M_Idle", 3.0, func():
		st.hour = fmod(float(st.hour) + 0.3, 24.0)
		st.energy = minf(100.0, float(st.energy) + 8.0)
		I.main.style.bump(6.0, "iliq dush")
		st.stats["showers"] = int(st.stats.get("showers", 0)) + 1
		_say_toast("Yuvinib, tetiklashdingiz"))

static func _laundry(by_hand: bool) -> void:
	var st = I.main.state
	if by_hand:
		_loop("water_loop", -14.0, 2.5)
	else:
		_sfx("latch", -8.0)
	await _busy_do(Vector3(-3.25, 0, 1.75), PI, "M_PickUp" if by_hand else "M_Button", 2.5, func():
		_say_toast(I.main.style.laundry(false))
		if by_hand:
			st.hour = fmod(float(st.hour) + 1.0, 24.0)
			st.energy = maxf(0.0, float(st.energy) - 6.0))

static func _clean() -> void:
	var m: Node3D = I.main.foot.model
	var own := Humanoid.has_anim(m, "O_Supur")
	if own:
		Humanoid.prop(m, "broom", true)
	await _busy_do(Vector3(0.3, 0, 5.6), 0.0, "O_Supur" if own else "M_Dig", 3.5, func():
		if own and is_instance_valid(m):
			Humanoid.prop(m, "broom", false)
		_say_toast(I.main.style.clean_home(false))
		I.main.save_game())

## Rakovinada yuz yuvish (ANI O_Yuvinish, rakovina 0.85 m): biroz tetiklashtiradi.
static func _wash_face() -> void:
	var st = I.main.state
	_loop("water_loop", -14.0, 2.0)
	await _busy_do(Vector3(-2.3, 0, 0.75), PI, "O_Yuvinish", 2.5, func():
		st.energy = minf(100.0, float(st.energy) + 3.0)
		_say_toast("Yuzingizni yuvdingiz, ko'zingiz ochildi"))

static func _tea() -> void:
	_sfx("plate", -10.0)
	await _busy_do(Vector3(-3.95, 0, 3.4), -PI / 2.0, "M_Button", 2.0, func():
		var st = I.main.state
		st.hour = fmod(float(st.hour) + 0.25, 24.0)
		st.energy = minf(100.0, float(st.energy) + 5.0)
		I.main.style.bump(3.0, "issiq choy")
		_say_toast("Ko'k choy damlandi. Piyolada iching, kayfiyat ko'tarildi"))

static func _cook() -> void:
	var st = I.main.state
	var cost: int = I.main.style.cook_cost()
	if int(st.money) < cost:
		_say_toast("Masalliqqa %s so'm kerak" % UI.fmt(cost))
		return
	_sfx("pot", -6.0)
	await _busy_do(Vector3(-3.95, 0, 5.8), -PI / 2.0, "M_Button", 1.5, func():
		_sfx("pot", -8.0)
		st.add_money(-cost, "Bozor: osh masallig'i")
		I.main.menus._seq_game("Uyda osh damlash", ["O'choqni yoqish", "Qozonni qizdirish", "Go'shtni qovurish", "Piyoz va sabzi", "Zirvak", "Guruch", "Damlash"], 0, func():
			I.main.style.cooked()
			st.fridge = int(st.fridge) + 3
			_say_toast("Osh tayyor! Qolgani muzlatkichda (3 porsiya)")))

static func _fridge() -> void:
	var st = I.main.state
	if int(st.fridge) <= 0:
		_say_toast("Muzlatkich bo'sh. Bozordan masalliq olib osh damlang")
		return
	_sfx("latch", -10.0)
	await _busy_do(Vector3(-1.38, 0, 5.45), 0.0, "M_PickUp", 1.6, func():
		_sfx("plate", -8.0)
		st.fridge = int(st.fridge) - 1
		st.hunger = minf(100.0, float(st.hunger) + 35.0)
		I.main.style.on_eat(35.0)
		_say_toast("Uy ovqati isitib yeyildi. Qoldi: %d porsiya" % int(st.fridge)))

static func _tv() -> void:
	var vb: VBoxContainer = I._open_panel("Toshkent 24: yangiliklar", 640, 460)
	for n in I.main.style.news():
		I._txt(vb, "· " + String(n), 16)
	vb.add_child(UI.btn("Yopish (Esc)", I._close_panel, 16))
	I.main.style.bump(2.0, "yangiliklar")
