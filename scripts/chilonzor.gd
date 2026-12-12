extends RefCounted
## Chilonzor tumani: birinchi to'liq sayqallangan namuna kvartal.
## Sovet davri 9 qavatli panel uylar, yon devorlarida o'zbekona mozaika,
## hovli (bolalar maydonchasi, garajlar, skameykalar), ariqlar, chinor va teraklar.
## Shahar ideal emas: axlat, devordagi yozuvlar, singan chiroq, yamoqli asfalt.
## Bu fayl keyin boshqa tumanlar uchun namuna bo'ladi.

const CarFactory = preload("res://scripts/car_factory.gd")

const ORIGIN := Vector2(240, -480)   # kvartal burchagi (city.gd BX bo'yicha)
const SIZE := 240.0
const PANEL_W := 3.6                 # bitta panel kengligi, m
const FLOOR_H := 2.8                 # qavat balandligi, m

var puddle_mat: StandardMaterial3D
var c                                 # city.gd (yordamchi funksiyalar)
var rng := RandomNumberGenerator.new()
var facade_mats: Array[StandardMaterial3D] = []
var mosaic_mat: StandardMaterial3D
var roof_mat: StandardMaterial3D
var concrete: StandardMaterial3D
var door_mat: StandardMaterial3D
var balcony_open: Array[Transform3D] = []
var balcony_glazed: Array[Transform3D] = []
var ac_units: Array[Transform3D] = []
var dishes: Array[Transform3D] = []
var benches: Array[Transform3D] = []
var bins: Array[Transform3D] = []
var litter: Array[Transform3D] = []
var night_signs: Array[Label3D] = []
var entrance_lights: Array[OmniLight3D] = []
var bulb_mat: StandardMaterial3D

func _init(city) -> void:
	c = city
	rng.seed = 7707

## Kvartalni quradi. city._blocks() bu kvartal uchun oddiy binolar o'rniga shuni chaqiradi.
func build() -> void:
	_materials()
	_ground()
	_layout()
	_courtyard()
	_garages()
	_ariqs()
	_parked_cars()
	_disorder()
	_multimeshes()

func w(u: float, v: float) -> Vector3:
	return Vector3(ORIGIN.x + u, 0, ORIGIN.y + v)

# ---------- materiallar ----------

func _materials() -> void:
	for tint in [Color8(214, 205, 186), Color8(196, 192, 182), Color8(222, 214, 196)]:
		facade_mats.append(_facade_mat(tint))
	mosaic_mat = StandardMaterial3D.new()
	mosaic_mat.albedo_texture = _mosaic_tex()
	mosaic_mat.roughness = 0.35
	mosaic_mat.metallic_specular = 0.6
	mosaic_mat.uv1_triplanar = true
	mosaic_mat.uv1_world_triplanar = true
	mosaic_mat.uv1_scale = Vector3(1.0 / 2.6, 1.0 / 2.6, 1.0 / 2.6)
	mosaic_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	roof_mat = c.m(Color(0.27, 0.27, 0.28), 0.95)
	concrete = StandardMaterial3D.new()
	concrete.albedo_texture = c.noise_color(0.06, Color(0.6, 0.59, 0.56), Color(0.74, 0.72, 0.68), 256)
	concrete.uv1_triplanar = true
	concrete.uv1_world_triplanar = true
	concrete.uv1_scale = Vector3(0.2, 0.2, 0.2)
	concrete.roughness = 0.95
	door_mat = c.m(Color(0.32, 0.22, 0.16), 0.6, 0.3)

## Panel uy fasadi: 4 panel x 4 qavat tekstura. Har panel biroz boshqa rangda,
## choklar qorong'i, derazalarda har xil parda, ostida yomg'ir izlari.
func _facade_mat(tint: Color) -> StandardMaterial3D:
	var day := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	var lit := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	var rough := Image.create(512, 512, false, Image.FORMAT_RGBA8)
	lit.fill(Color.BLACK)
	rough.fill(Color(0.93, 0.93, 0.93))
	var curtains := [Color8(196, 170, 120), Color8(150, 60, 55), Color8(220, 215, 200), Color8(90, 120, 150), Color8(170, 140, 90), Color8(120, 150, 110)]
	for i in 4:
		for j in 4:
			var x0 := i * 128
			var y0 := j * 128
			var pv := rng.randf_range(-0.035, 0.035)
			var pc := Color(tint.r + pv, tint.g + pv, tint.b + pv * 1.2)
			day.fill_rect(Rect2i(x0, y0, 128, 128), pc)
			for k in 260:  # beton donachalari
				var d := rng.randf_range(-0.05, 0.05)
				day.set_pixel(x0 + rng.randi_range(0, 127), y0 + rng.randi_range(0, 127), Color(pc.r + d, pc.g + d, pc.b + d))
			# choklar
			day.fill_rect(Rect2i(x0, y0, 128, 2), pc.darkened(0.35))
			day.fill_rect(Rect2i(x0, y0, 2, 128), pc.darkened(0.35))
			# deraza
			var wx := x0 + 30
			var wy := y0 + 30
			var ww := 68
			var wh := 58
			var frame := Color8(236, 234, 228) if rng.randf() < 0.7 else Color8(110, 78, 50)
			day.fill_rect(Rect2i(wx - 4, wy - 4, ww + 8, wh + 8), frame)
			var glass := Color8(52, 66, 80)
			day.fill_rect(Rect2i(wx, wy, ww, wh), glass)
			for gy in wh:  # osmon aksi
				var t := float(gy) / wh
				day.fill_rect(Rect2i(wx, wy + gy, ww, 1), glass.lerp(Color8(120, 140, 160), (1.0 - t) * 0.45))
			var cc: Color = curtains[rng.randi() % curtains.size()]
			if rng.randf() < 0.75:
				var cw := rng.randi_range(12, 30)
				day.fill_rect(Rect2i(wx, wy, cw, wh), cc.darkened(0.25))
				day.fill_rect(Rect2i(wx + ww - cw, wy, cw, wh), cc.darkened(0.25))
			day.fill_rect(Rect2i(wx + ww / 2 - 2, wy, 4, wh), frame)
			day.fill_rect(Rect2i(wx, wy + 16, ww, 3), frame)
			day.fill_rect(Rect2i(wx - 6, wy + wh + 4, ww + 12, 5), pc.darkened(0.2))  # deraza tokchasi
			for s in rng.randi_range(2, 6):  # yomg'ir izlari
				var sx := wx + rng.randi_range(0, ww)
				var sl := rng.randi_range(10, 34)
				for sy in sl:
					var py := wy + wh + 9 + sy
					if py < y0 + 128:
						var a := 0.12 * (1.0 - float(sy) / sl)
						day.set_pixel(sx, py, day.get_pixel(sx, py).darkened(a))
			rough.fill_rect(Rect2i(wx, wy, ww, wh), Color(0.06, 0.06, 0.06))
			if rng.randf() < 0.42:
				var lc := Color(1.0, 0.82, 0.52) if rng.randf() < 0.75 else Color(0.78, 0.88, 1.0)
				lit.fill_rect(Rect2i(wx, wy, ww, wh), lc)
				if rng.randf() < 0.75:
					lit.fill_rect(Rect2i(wx, wy, 20, wh), cc.lightened(0.2))
	day.generate_mipmaps()
	lit.generate_mipmaps()
	rough.generate_mipmaps()
	var s := StandardMaterial3D.new()
	s.albedo_texture = ImageTexture.create_from_image(day)
	s.emission_enabled = true
	s.emission_texture = ImageTexture.create_from_image(lit)
	s.emission = Color.WHITE
	s.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	s.emission_energy_multiplier = 0.0
	s.roughness_texture = ImageTexture.create_from_image(rough)
	s.metallic = 0.1
	s.normal_enabled = true
	s.normal_texture = c.plaster_normal
	s.normal_scale = 0.3
	s.uv1_triplanar = true
	s.uv1_world_triplanar = true
	s.uv1_scale = Vector3(1.0 / (PANEL_W * 4.0), 1.0 / (FLOOR_H * 4.0), 1.0 / (PANEL_W * 4.0))
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	c.window_mats.append(s)
	return s

## Yon devor mozaikasi: moviy-firuza sakkiz qirrali yulduzlar (o'zbek naqshi).
func _mosaic_tex() -> ImageTexture:
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	var base := Color8(232, 228, 216)
	var blue := Color8(28, 76, 140)
	var tq := Color8(40, 170, 180)
	var gold := Color8(214, 170, 70)
	for y in 256:
		for x in 256:
			var px := float(x % 128) - 64.0
			var py := float(y % 128) - 64.0
			var a := absf(px)
			var b := absf(py)
			var sq := maxf(a, b)
			var dm := (a + b) * 0.7071
			var star := maxf(sq, dm)
			var col := base
			if star < 46.0:
				col = blue
			if star < 38.0:
				col = tq
			if star < 22.0:
				col = base
			if star < 14.0:
				col = gold
			var ex := absf(float(x % 128 - 64)) > 60.0 or absf(float(y % 128 - 64)) > 60.0
			if ex:
				col = blue.darkened(0.2)
			var tile := (x % 8 == 0) or (y % 8 == 0)  # mayda kafel choklari
			if tile:
				col = col.darkened(0.12)
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _ground() -> void:
	# hovli ichidagi asfalt yo'lak (eski, yamoqli)
	var drive := StandardMaterial3D.new()
	drive.albedo_texture = c.noise_color(0.05, Color(0.2, 0.2, 0.21), Color(0.33, 0.33, 0.34), 256)
	drive.uv1_scale = Vector3(18, 18, 18)
	drive.roughness = 0.9
	drive.normal_enabled = true
	drive.normal_texture = c.asphalt_normal
	for r in [[Vector2(120, 52), Vector2(178, 7)], [Vector2(120, 188), Vector2(178, 7)], [Vector2(52, 120), Vector2(7, 136)], [Vector2(188, 120), Vector2(7, 136)]]:
		var p: Vector2 = r[0]
		var s: Vector2 = r[1]
		c.plane(w(p.x, p.y) + Vector3(0, 0.06, 0), s, drive)
	# tuproq yo'lakchalar (odamlar bosib qilgan)
	var dirt: StandardMaterial3D = c.m(Color(0.5, 0.43, 0.33), 1.0)
	c.plane(w(120, 120) + Vector3(0, 0.055, 0), Vector2(2.2, 130), dirt, 0.5)
	c.plane(w(120, 120) + Vector3(0, 0.055, 0), Vector2(2.0, 110), dirt, -0.9)

# ---------- binolar ----------

## [u, v, uzunlik, chuqurlik, qavatlar, bo'ylab_x, turi]
func _layout() -> void:
	var list := [
		[78, 30, 86, 12, 9, true, "panel"], [176, 30, 72, 12, 9, true, "panel"],
		[30, 112, 100, 12, 9, false, "panel"], [210, 104, 90, 12, 9, false, "panel"],
		[160, 210, 70, 12, 9, true, "panel"],
		[96, 150, 44, 11, 4, true, "brick"], [150, 82, 40, 11, 4, false, "brick"],
		[186, 168, 16, 16, 16, true, "tower"],
	]
	var built := 0
	for b in list:
		var u: float = b[0]
		var v: float = b[1]
		var L: float = b[2]
		var D: float = b[3]
		var fl: int = b[4]
		var ax: bool = b[5]
		var kind: String = b[6]
		var s := Vector2(L, D) if ax else Vector2(D, L)
		var p := w(u, v)
		if c.blocked(Rect2(Vector2(p.x, p.z) - s / 2.0, s)):
			continue
		_panel_house(p, L, D, fl, ax, kind, built == 0)
		built += 1

## Panel uy: fasad, yon devor mozaikasi, podyezdlar, balkonlar, konditsionerlar, tom.
func _panel_house(base: Vector3, L: float, D: float, floors: int, along_x: bool, kind: String, rooftop_sign: bool) -> void:
	var h := floors * FLOOR_H + 0.6
	var size := Vector3(L, h, D) if along_x else Vector3(D, h, L)
	var mt: StandardMaterial3D = facade_mats[rng.randi() % facade_mats.size()]
	if kind == "brick":
		mt = c.style(Color8(176, 112, 78), Color8(60, 70, 80), Color8(220, 214, 200), false, FLOOR_H)
	c.box(base + Vector3(0, h / 2.0, 0), size, mt, false)
	c.col(base + Vector3(0, h / 2.0, 0), size)
	# tsokol (pastki beton qism)
	c.box(base + Vector3(0, 0.4, 0), size + Vector3(0.3, 0.0, 0.3) - Vector3(0, h - 0.8, 0), concrete, false)
	# tom: parapet va lift xonalari
	c.box(base + Vector3(0, h + 0.05, 0), Vector3(size.x - 0.3, 0.1, size.z - 0.3), roof_mat, false)
	for sd in [-1.0, 1.0]:
		if along_x:
			c.box(base + Vector3(0, h + 0.45, sd * (D / 2.0 - 0.1)), Vector3(L, 0.9, 0.2), concrete, false)
			c.box(base + Vector3(sd * (L / 2.0 - 0.1), h + 0.45, 0), Vector3(0.2, 0.9, D), concrete, false)
		else:
			c.box(base + Vector3(sd * (D / 2.0 - 0.1), h + 0.45, 0), Vector3(0.2, 0.9, L), concrete, false)
			c.box(base + Vector3(0, h + 0.45, sd * (L / 2.0 - 0.1)), Vector3(D, 0.9, 0.2), concrete, false)
	var n_ent := maxi(1, int(L / 26.0))
	for e in n_ent:
		var a := -L / 2.0 + L * (e + 0.5) / n_ent
		var mr := Vector3(a, h + 1.3, 0) if along_x else Vector3(0, h + 1.3, a)
		c.box(base + mr, Vector3(4.0, 2.6, 3.0) if along_x else Vector3(3.0, 2.6, 4.0), concrete, false)
		for k in rng.randi_range(0, 2):
			var dp := base + mr + Vector3(rng.randf_range(-6, 6), 1.5, rng.randf_range(-2, 2))
			dishes.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).rotated(Vector3.RIGHT, -0.5).scaled(Vector3(1, 0.35, 1)), dp))
		# podyezd (faqat bir tomonda, hovliga qaragan)
		var sd2 := 1.0 if (along_x and base.z < ORIGIN.y + SIZE / 2.0) or (not along_x and base.x < ORIGIN.x + SIZE / 2.0) else -1.0
		var off := (D / 2.0 + 0.05) * sd2
		var dpos := Vector3(a, 1.1, off) if along_x else Vector3(off, 1.1, a)
		c.box(base + dpos, Vector3(1.5, 2.2, 0.12) if along_x else Vector3(0.12, 2.2, 1.5), door_mat, false)
		var cpos := Vector3(a, 2.55, off + 0.8 * sd2) if along_x else Vector3(off + 0.8 * sd2, 2.55, a)
		c.box(base + cpos, Vector3(3.0, 0.18, 1.7) if along_x else Vector3(1.7, 0.18, 3.0), concrete, false)
		# podyezd chirog'i (kechasi yonadi; ba'zilari singan)
		var lpos := base + cpos + Vector3(0, -0.2, 0)
		if bulb_mat == null:
			bulb_mat = c.m(Color(1.0, 0.85, 0.6), 0.4)
			bulb_mat.emission_enabled = true
			bulb_mat.emission = Color(1.0, 0.78, 0.45)
		if rng.randf() > 0.2:
			c.box(lpos, Vector3(0.3, 0.12, 0.3), bulb_mat, false)
			var ol := OmniLight3D.new()
			ol.omni_range = 9.0
			ol.light_color = Color(1.0, 0.78, 0.5)
			ol.light_energy = 0.0
			ol.position = lpos + Vector3(0, -0.3, 0)
			c.add_child(ol)
			entrance_lights.append(ol)
		var spos := Vector3(a, 0.12, off + 0.9 * sd2) if along_x else Vector3(off + 0.9 * sd2, 0.12, a)
		c.box(base + spos, Vector3(2.4, 0.24, 1.6) if along_x else Vector3(1.6, 0.24, 2.4), concrete, false)
		var bp := base + (Vector3(a + 3.2, 0.0, off + 2.6 * sd2) if along_x else Vector3(off + 2.6 * sd2, 0.0, a + 3.2))
		benches.append(Transform3D(Basis(Vector3.UP, 0.0 if along_x else PI / 2.0), bp))
		bins.append(Transform3D(Basis(), base + (Vector3(a - 3.0, 0.55, off + 2.2 * sd2) if along_x else Vector3(off + 2.2 * sd2, 0.55, a - 3.0))))
	# yon devorlar: mozaika (Toshkent panel uylarining tanish belgisi)
	if kind != "brick":
		for sd in [-1.0, 1.0]:
			var mp := Vector3(sd * (L / 2.0 + 0.03), h * 0.62, 0) if along_x else Vector3(0, h * 0.62, sd * (L / 2.0 + 0.03))
			var ms := Vector3(0.06, h * 0.5, D * 0.45) if along_x else Vector3(D * 0.45, h * 0.5, 0.06)
			c.box(base + mp, ms, mosaic_mat, false)
	# balkonlar va konditsionerlar
	var bays := int(L / PANEL_W)
	for f in range(1, floors):
		for i in bays:
			var a2 := -L / 2.0 + PANEL_W * (i + 0.5)
			for sd in [-1.0, 1.0]:
				var r := rng.randf()
				var y := f * FLOOR_H
				var face := Vector3(a2, y, sd * (D / 2.0)) if along_x else Vector3(sd * (D / 2.0), y, a2)
				var bas := Basis() if along_x else Basis(Vector3.UP, PI / 2.0)
				var out := Vector3(0, 0, sd) if along_x else Vector3(sd, 0, 0)
				if kind == "panel" and i % 2 == 0 and r < 0.45:
					balcony_glazed.append(Transform3D(bas, base + face + out * 0.65 + Vector3(0, 1.25, 0)))
				elif kind == "panel" and i % 2 == 0 and r < 0.75:
					balcony_open.append(Transform3D(bas, base + face + out * 0.65 + Vector3(0, 0.55, 0)))
				elif r > 0.86:
					ac_units.append(Transform3D(bas, base + face + out * 0.2 + Vector3(PANEL_W * 0.32, 0.6, 0)))
				if r > 0.97:
					dishes.append(Transform3D(bas.rotated(Vector3.UP, rng.randf_range(-0.6, 0.6)).scaled(Vector3(0.7, 0.25, 0.7)), base + face + out * 0.4 + Vector3(-1.0, 1.6, 0)))
	if rooftop_sign:
		var lb: Label3D = c._sign("CHILONZOR", base + Vector3(0, h + 3.2, 0), 0.0 if along_x else PI / 2.0, Color(0.24, 1.0, 0.69), 420)
		lb.outline_size = 0
		night_signs.append(lb)

# ---------- hovli ----------

func _courtyard() -> void:
	var cen := w(120, 115)
	# qum va bolalar maydonchasi
	var sand: StandardMaterial3D = c.m(Color(0.78, 0.7, 0.52), 1.0)
	c.plane(cen + Vector3(0, 0.07, 0), Vector2(22, 16), sand)
	var red: StandardMaterial3D = c.m(Color(0.8, 0.18, 0.15), 0.5, 0.4)
	var yel: StandardMaterial3D = c.m(Color(0.95, 0.75, 0.1), 0.5, 0.4)
	var blu: StandardMaterial3D = c.m(Color(0.15, 0.45, 0.85), 0.5, 0.4)
	# arg'imchoq
	for sx in [-2.0, 2.0]:
		c.strut(cen + Vector3(-6 + sx, 0, -1.2), cen + Vector3(-6 + sx * 0.8, 2.6, 0), 0.05, red)
		c.strut(cen + Vector3(-6 + sx, 0, 1.2), cen + Vector3(-6 + sx * 0.8, 2.6, 0), 0.05, red)
	c.strut(cen + Vector3(-7.7, 2.6, 0), cen + Vector3(-4.3, 2.6, 0), 0.06, red)
	c.box(cen + Vector3(-6, 0.55, 0), Vector3(0.8, 0.06, 0.4), yel, false)
	# tepalik (gorka)
	c.box(cen + Vector3(4, 0.9, -3), Vector3(1.4, 1.8, 1.4), blu, false)
	var sl: MeshInstance3D = c.box(cen + Vector3(4, 0.95, -0.6), Vector3(0.9, 0.08, 3.6), yel, false)
	sl.rotation.x = 0.55
	# karusel
	c.cyl(cen + Vector3(5, 0.35, 4), 1.6, 1.6, 0.1, red, null, 16)
	c.cyl(cen + Vector3(5, 0.7, 4), 0.06, 0.06, 1.0, yel, null, 6)
	# qum qutisi
	c.box(cen + Vector3(-2, 0.15, 5), Vector3(4, 0.3, 0.2), blu, false)
	c.box(cen + Vector3(-2, 0.15, 3), Vector3(4, 0.3, 0.2), blu, false)
	# stol va o'rindiqlar (domino o'ynaydigan joy)
	var wood: StandardMaterial3D = c.m(Color(0.45, 0.3, 0.18), 0.8)
	var tp := w(70, 120)
	c.box(tp + Vector3(0, 0.75, 0), Vector3(2.2, 0.08, 1.2), wood, false)
	c.box(tp + Vector3(0, 0.37, 0), Vector3(0.15, 0.74, 0.15), concrete, false)
	for sd in [-1.0, 1.0]:
		benches.append(Transform3D(Basis(), tp + Vector3(0, 0, sd * 1.3)))
	# kir quritadigan simlar
	var pole: StandardMaterial3D = c.m(Color(0.35, 0.37, 0.4), 0.5, 0.6)
	var cloth := [Color8(230, 230, 230), Color8(200, 60, 60), Color8(60, 110, 190), Color8(230, 200, 80)]
	for k in 2:
		var lp := w(150 + k * 5, 145)
		c.strut(lp, lp + Vector3(0, 2.2, 0), 0.05, pole)
		c.strut(lp + Vector3(0, 0, 8), lp + Vector3(0, 2.2, 8), 0.05, pole)
		for j in 5:
			var cm: StandardMaterial3D = c.m(cloth[rng.randi() % cloth.size()], 1.0)
			cm.cull_mode = BaseMaterial3D.CULL_DISABLED
			c.box(lp + Vector3(0, 1.75, 1.2 + j * 1.4), Vector3(0.02, 0.8, 0.9), cm, false)
	# daraxtlar: chinor hovlida, teraklar yo'l bo'yida
	for i in 70:
		var p := Vector2(ORIGIN.x + rng.randf_range(40, 200), ORIGIN.y + rng.randf_range(42, 198))
		if _inside_building(p) or p.distance_to(Vector2(cen.x, cen.z)) < 14.0:
			continue
		if c.near_ex(p, 1.0):
			continue
		if rng.randf() < 0.25:
			c.pine_points.append(p)
		else:
			c.tree_points.append(p)
	for i in 30:
		var t := 20.0 + i * 6.8
		for p in [Vector2(ORIGIN.x + t, ORIGIN.y + 19.5), Vector2(ORIGIN.x + 19.5, ORIGIN.y + t)]:
			if not c.near_ex(p, 0.9) and not _inside_building(p):
				c.poplar_points.append(p)

func _inside_building(p: Vector2) -> bool:
	for r in c.footprints:
		var rr: Rect2 = r
		if rr.grow(4.0).has_point(p):
			return true
	return false

## Temir garajlar qatori: har xil o'chgan ranglarda, ba'zilari zanglagan.
func _garages() -> void:
	var start := w(70, 205)
	if c.blocked(Rect2(Vector2(start.x - 2, start.z - 4), Vector2(40, 8))):
		start = w(40, 70)
	var cols := [Color8(70, 110, 80), Color8(90, 90, 95), Color8(130, 70, 50), Color8(60, 80, 120), Color8(150, 130, 80)]
	var n := 11
	for i in n:
		var gc: Color = cols[rng.randi() % cols.size()]
		var gm: StandardMaterial3D = c.m(gc.darkened(rng.randf_range(0.0, 0.3)), 0.7, 0.55)
		gm.normal_enabled = true
		gm.normal_texture = _corrugated()
		gm.uv1_triplanar = true
		gm.uv1_scale = Vector3(0.5, 0.5, 0.5)
		c.box(start + Vector3(i * 3.3, 1.2, 0), Vector3(3.2, 2.4, 6.0), gm, false)
		c.box(start + Vector3(i * 3.3, 2.45, 0.2), Vector3(3.3, 0.1, 6.6), roof_mat, false)
	c.col(start + Vector3((n - 1) * 3.3 / 2.0, 1.2, 0), Vector3(n * 3.3, 2.4, 6.0))
	var g: Label3D = c._sign("GARAJ 3", start + Vector3(-2.2, 2.0, 0), PI / 2.0, Color(0.9, 0.9, 0.85), 60)
	g.outline_size = 2

static var _corr_tex: NoiseTexture2D
func _corrugated() -> NoiseTexture2D:
	if _corr_tex == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_CELLULAR
		n.frequency = 0.2
		_corr_tex = NoiseTexture2D.new()
		_corr_tex.width = 128
		_corr_tex.height = 128
		_corr_tex.seamless = true
		_corr_tex.as_normal_map = true
		_corr_tex.bump_strength = 4.0
		_corr_tex.noise = n
	return _corr_tex

## Ariqlar: kvartal chetida beton ariq, ichida suv (Toshkentning ramzi).
func _ariqs() -> void:
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.16, 0.24, 0.22)
	water.roughness = 0.05
	water.metallic = 0.3
	water.metallic_specular = 1.0
	water.normal_enabled = true
	water.normal_texture = c.noise_normal(0.15, 1.5, 256)
	water.uv1_scale = Vector3(8, 8, 8)
	var edges := [[Vector2(120, 16.5), true], [Vector2(120, 223.5), true], [Vector2(16.5, 120), false], [Vector2(223.5, 120), false]]
	for e in edges:
		var p: Vector2 = e[0]
		var ax: bool = e[1]
		var len := 200.0
		var cp := w(p.x, p.y)
		var wall := Vector3(len, 0.35, 0.18) if ax else Vector3(0.18, 0.35, len)
		for sd in [-0.6, 0.6]:
			c.box(cp + (Vector3(0, 0.1, sd) if ax else Vector3(sd, 0.1, 0)), wall, concrete, false)
		c.plane(cp + Vector3(0, 0.03, 0), Vector2(len, 1.0) if ax else Vector2(1.0, len), water)

## Hovlida turgan mashinalar.
func _parked_cars() -> void:
	var spots := []
	for i in 9:
		spots.append([w(40 + i * 18.0 + rng.randf_range(-2, 2), 48.5), PI / 2.0])
	for i in 6:
		spots.append([w(55.5, 70 + i * 16.0), 0.0])
	for i in 5:
		spots.append([w(184.5, 70 + i * 16.0), 0.0])
	for s in spots:
		if rng.randf() < 0.3:
			continue
		var p: Vector3 = s[0]
		if c.near_ex(Vector2(p.x, p.z), 1.0) or _inside_building(Vector2(p.x, p.z)):
			continue
		var spec: Dictionary = CarFactory.SPECS[rng.randi() % CarFactory.SPECS.size()].duplicate()
		var cols := [Color(0.95, 0.95, 0.94), Color(0.1, 0.1, 0.11), Color(0.55, 0.59, 0.62), Color(0.25, 0.3, 0.45), Color(0.6, 0.12, 0.12)]
		spec["col"] = cols[rng.randi() % cols.size()]
		var car := CarFactory.build(spec)
		c.add_child(car)
		var yaw: float = s[1]
		car.position = p
		car.rotation.y = yaw + (PI if rng.randf() < 0.5 else 0.0)
		var L: float = spec["L"]
		var W: float = spec["W"]
		c.col(p + Vector3(0, 0.75, 0), Vector3(L, 1.5, W) if absf(sin(yaw)) > 0.5 else Vector3(W, 1.5, L), false)

## Shahar ideal emas: axlat, yozuvlar, singan chiroq, yamoqlar.
func _disorder() -> void:
	for i in 160:
		var p := Vector2(ORIGIN.x + rng.randf_range(20, 220), ORIGIN.y + rng.randf_range(20, 220))
		if _inside_building(p):
			continue
		litter.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 1.4)), Vector3(p.x, 0.08, p.y)))
	# axlat konteynerlari maydonchasi
	var cp := w(205, 200)
	if not c.near_ex(Vector2(cp.x, cp.z), 1.0):
		var green: StandardMaterial3D = c.m(Color(0.18, 0.4, 0.22), 0.6, 0.5)
		for i in 3:
			c.box(cp + Vector3(i * 1.7, 0.65, 0), Vector3(1.5, 1.3, 1.2), green, true)
		c.box(cp + Vector3(1.7, 0.06, 1.6), Vector3(6.5, 0.12, 2.5), concrete, false)
	# garaj va yon devorlardagi yozuvlar
	var tags := ["ZO'R", "CHILONZOR 4EVER", "SEVAMAN", "BOBUR+MALIKA", "OSH 24/7", "KVARTAL 9"]
	var gcols := [Color(0.9, 0.2, 0.5), Color(0.2, 0.7, 1.0), Color(1.0, 0.85, 0.2), Color(0.95, 0.95, 0.95)]
	var gp := w(70, 208.2)
	for i in 3:
		var lb := Label3D.new()
		lb.text = tags[rng.randi() % tags.size()]
		lb.modulate = gcols[rng.randi() % gcols.size()]
		lb.font_size = 90
		lb.pixel_size = 0.012
		lb.outline_size = 0
		lb.shaded = true
		lb.double_sided = false
		lb.position = gp + Vector3(4 + i * 11.0, 1.2, 0)
		lb.rotation.z = rng.randf_range(-0.12, 0.12)
		c.add_child(lb)
	# yamoqli asfalt va chuqurlar
	var patch: StandardMaterial3D = c.m(Color(0.14, 0.14, 0.15), 0.85)
	for i in 14:
		var u := rng.randf_range(20, 220)
		var on_x := rng.randf() < 0.5
		var pp := w(u, -rng.randf_range(-4, 4)) if on_x else w(rng.randf_range(-4, 4), u)
		c.plane(pp + Vector3(0, 0.135, 0), Vector2(rng.randf_range(1.5, 4.0), rng.randf_range(1.0, 3.0)), patch, rng.randf() * PI)
	var puddle := StandardMaterial3D.new()
	puddle_mat = puddle
	puddle.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puddle.albedo_color = Color(0.1, 0.11, 0.12, 0.2)
	puddle.roughness = 0.02
	puddle.metallic_specular = 1.0
	for i in 8:
		var pp2 := w(rng.randf_range(40, 200), [52.0, 188.0][i % 2] + rng.randf_range(-2, 2))
		c.plane(pp2 + Vector3(0, 0.075, 0), Vector2(rng.randf_range(1.2, 2.6), rng.randf_range(0.8, 1.8)), puddle, rng.randf() * PI)

func _mm(xf: Array[Transform3D], mesh: Mesh, mt: Material, shadows := true) -> void:
	if xf.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mt
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	c.add_child(mi)

func _multimeshes() -> void:
	var bo := BoxMesh.new()
	bo.size = Vector3(3.0, 1.1, 1.3)
	_mm(balcony_open, bo, concrete)
	var bg := BoxMesh.new()
	bg.size = Vector3(3.0, 2.5, 1.3)
	var gl := StandardMaterial3D.new()
	gl.albedo_texture = _glazed_tex()
	gl.roughness = 0.25
	gl.metallic = 0.2
	gl.uv1_triplanar = true
	gl.uv1_world_triplanar = true
	gl.uv1_scale = Vector3(1.0 / 3.0, 1.0 / 2.5, 1.0 / 3.0)
	_mm(balcony_glazed, bg, gl)
	var ac := BoxMesh.new()
	ac.size = Vector3(0.85, 0.55, 0.3)
	_mm(ac_units, ac, c.m(Color(0.92, 0.92, 0.9), 0.5), false)
	var dish := SphereMesh.new()
	dish.radius = 0.45
	dish.height = 0.9
	dish.radial_segments = 10
	dish.rings = 4
	_mm(dishes, dish, c.m(Color(0.85, 0.85, 0.85), 0.4, 0.5), false)
	var bench := BoxMesh.new()
	bench.size = Vector3(2.0, 0.45, 0.5)
	var bench_xf: Array[Transform3D] = []
	for t in benches:
		bench_xf.append(t.translated(Vector3(0, 0.22, 0)))
	_mm(bench_xf, bench, c.m(Color(0.35, 0.5, 0.3), 0.7))
	var bin := CylinderMesh.new()
	bin.top_radius = 0.3
	bin.bottom_radius = 0.25
	bin.height = 1.1
	bin.radial_segments = 8
	_mm(bins, bin, c.m(Color(0.25, 0.27, 0.3), 0.5, 0.6), false)
	var lt := BoxMesh.new()
	lt.size = Vector3(0.3, 0.02, 0.22)
	var lm: StandardMaterial3D = c.m(Color.WHITE, 0.9)
	lm.vertex_color_use_as_albedo = false
	var ltex: NoiseTexture2D = c.noise_color(0.3, Color(0.85, 0.85, 0.8), Color(0.55, 0.35, 0.3), 64)
	lm.albedo_texture = ltex
	_mm(litter, lt, lm, false)

func _glazed_tex() -> ImageTexture:
	var img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	img.fill(Color8(235, 233, 226))
	for i in 3:
		img.fill_rect(Rect2i(6 + i * 41, 10, 36, 62), Color8(70, 88, 104))
		img.fill_rect(Rect2i(6 + i * 41, 10, 36, 16), Color8(110, 130, 150))
	img.fill_rect(Rect2i(0, 78, 128, 50), Color8(205, 200, 190))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## Kechasi tom ustidagi neon yozuv yonadi.
var outage := false   # svet o'chgan (world_life.gd)

func set_night(n: float) -> void:
	if outage:
		n = 0.0
	for ol in entrance_lights:
		ol.light_energy = n * 1.6
		ol.visible = n > 0.05
	if bulb_mat:
		bulb_mat.emission_energy_multiplier = n * 3.0
	for lb in night_signs:
		lb.modulate = Color(0.24, 1.0, 0.69).lerp(Color(0.5, 2.6, 1.6), n)
