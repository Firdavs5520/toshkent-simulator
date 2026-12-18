extends Node3D
const SpikeLog = preload("res://scripts/spike_log.gd")
## Shahar: yo'llar, binolar va Toshkentning tanish joylari.
## Hammasi kod orqali quriladi. Joylar taxminiy, siqilgan masshtabda.
## Yo'nalishlar: shimol = +Z, sharq = -X.
## Keyingi bosqichda bu xarita OpenStreetMap ma'lumotlaridan Blender orqali yasaladi.

const Chilonzor = preload("res://scripts/chilonzor.gd")
const GL := [-480.0, -240.0, 240.0, 480.0]      # to'liq ko'chalar
const BX := [-480.0, -240.0, 0.0, 240.0]        # kvartallar boshi
# [x, z, radius]: bu joylarga oddiy binolar qo'yilmaydi
var EX := [
	[0.0, 0.0, 105.0],      # Amir Temur xiyoboni
	[-140.0, -120.0, 70.0], # "O'zbekiston" mehmonxonasi
	[140.0, -150.0, 95.0],  # Mustaqillik maydoni
	[360.0, 110.0, 95.0],   # Toshkent Siti
	[360.0, 360.0, 80.0],   # Chorsu bozori
	[120.0, 380.0, 55.0],   # TV minorasi
	[-350.0, 140.0, 72.0],  # Markaziy stadion (places.gd)
	[-130.0, -400.0, 48.0], # Shimoliy vokzal
	[-120.0, -452.0, 20.0], # temir yo'l
	[150.0, 150.0, 55.0],   # "Sehrli shahar" bog'i
	[352.0, 208.0, 46.0],   # avtoshou va tungi yig'ilish maydoni (crime.gd)
]

var rng := RandomNumberGenerator.new()
var static_body: StaticBody3D
var window_mats: Array[StandardMaterial3D] = []
var footprints: Array[Rect2] = []
## Haqiqiy xaritada: burilgan bino izlari [cx, cz, burchak, L/2, W/2] (footprints bilan bir xil tartibda).
var footprint_obb: Array = []
var road_lines: Array = []
var tree_points: Array[Vector2] = []
var tree_mm := {}                        # trunk/crown/poplar/pine MultiMesh (safety.gd sindiradi)
var lamp_mm: Array = []                  # [ustun, chiroq boshi]
var poplar_points: Array[Vector2] = []   # teraklar (baland, ingichka)
var pine_points: Array[Vector2] = []     # archalar
var chil
var roof_mat: StandardMaterial3D
var beacon_mat: StandardMaterial3D
var _t := 0.0
var plaster_normal: NoiseTexture2D
var asphalt_normal: NoiseTexture2D
var balconies: Array[Transform3D] = []
var lamps: Array[Light3D] = []
var lamp_mat: StandardMaterial3D
var no_tree: Array[Vector2] = []
var road_mats: Array[StandardMaterial3D] = []
var parks: Array = []        # [Vector2 markaz, radius] xarita uchun
var plazas: Array[Rect2] = []
var waters: Array[Rect2] = []
var labels: Array = []       # [nomi, Vector2]
var metro: Array = []        # [nomi, Vector2]
var bus_stops: Array = []    # [Vector2]
var intersections: Array[Vector2] = []
var light_mats := {}         # "x_red" ... "z_green"
var light_phase := 0.0
var poi_nodes := {}

## Xizmat joylari. pos = mashina to'xtaydigan maydoncha.
const POIS := [
	{"id": "dxm", "name": "Davlat xizmatlari markazi", "pos": Vector2(-200, -35), "col": Color(0.2, 0.45, 0.9)},
	{"id": "sim", "name": "Mobil aloqa do'koni", "pos": Vector2(200, 35), "col": Color(0.85, 0.3, 0.75)},
	{"id": "school", "name": "Avtomaktab", "pos": Vector2(-300, 265), "col": Color(0.95, 0.7, 0.1)},
	{"id": "tuning", "name": "Tuning va ta'mirlash", "pos": Vector2(-300, -265), "col": Color(0.6, 0.3, 0.95)},
	{"id": "fuel", "name": "Zapravka (benzin)", "pos": Vector2(-200, 35), "col": Color(0.95, 0.35, 0.15)},
	{"id": "gas", "name": "Zapravka (metan)", "pos": Vector2(200, -265), "col": Color(0.2, 0.75, 0.4)},
	{"id": "hospital", "name": "Kasalxona", "pos": Vector2(300, -265), "col": Color(0.9, 0.15, 0.15)},
	{"id": "police", "name": "Militsiya bo'limi", "pos": Vector2(-150, 265), "col": Color(0.15, 0.3, 0.8)},
	{"id": "home", "name": "Uy va garaj", "pos": Vector2(60, -265), "col": Color(0.3, 0.8, 0.5)},
	{"id": "post", "name": "Pochta", "pos": Vector2(60, 265), "col": Color(0.95, 0.75, 0.2)},
	{"id": "dealer", "name": "Avtosalon", "pos": Vector2(-420, 35), "col": Color(0.3, 0.85, 0.95)},
	{"id": "choyxona", "name": "Choyxona \"Chinor\"", "pos": Vector2(-60, 265), "col": Color(0.85, 0.55, 0.2)},
	{"id": "somsa", "name": "Tandir somsa", "pos": Vector2(420, -35), "col": Color(0.95, 0.6, 0.25)},
	{"id": "sport", "name": "Sport zal \"Polvon\"", "pos": Vector2(300, 265), "col": Color(0.95, 0.3, 0.3)},
	{"id": "sartarosh", "name": "Sartaroshxona", "pos": Vector2(-420, -35), "col": Color(0.85, 0.85, 0.95)},
	{"id": "kiyim", "name": "Kiyim do'koni", "pos": Vector2(420, 35), "col": Color(0.95, 0.5, 0.75)},
	{"id": "osh", "name": "Osh markazi", "pos": Vector2(-300, -35), "col": Color(0.95, 0.65, 0.2)},
	{"id": "kabob", "name": "Kabobxona \"Olov\"", "pos": Vector2(300, 35), "col": Color(0.9, 0.3, 0.15)},
	{"id": "fastfud", "name": "Fast-fud \"Tez\"", "pos": Vector2(-300, 35), "col": Color(1.0, 0.8, 0.1)},
	{"id": "kino", "name": "Kinoteatr \"Navro'z\"", "pos": Vector2(300, -35), "col": Color(0.6, 0.3, 0.95)},
	{"id": "moyka", "name": "Avtomoyka \"Toza\"", "pos": Vector2(-60, -265), "col": Color(0.2, 0.7, 1.0)},
	{"id": "prison", "name": "Qamoqxona", "pos": Vector2(-380, -352), "col": Color(0.5, 0.5, 0.55)},
]
const PRISON := Vector2(-380, -400)

func build() -> void:
	rng.seed = 20261212
	static_body = StaticBody3D.new()
	add_child(static_body)
	roof_mat = m(Color(0.47, 0.46, 0.44))
	plaster_normal = noise_normal(0.08, 1.2)
	for pz in POIS:
		var pp: Vector2 = pz["pos"]
		EX.append([pp.x, pp.y + _away(pp) * 12.0, 34.0])
	EX.append([PRISON.x, PRISON.y, 52.0])
	_map_data()
	asphalt_normal = noise_normal(0.35, 2.5, 256)
	_ground()
	_roads()
	_blocks()
	chil = Chilonzor.new(self)
	chil.build()
	_amir_temur()
	_hotel()
	_mustaqillik()
	_siti()
	_chorsu()
	_tv_tower()
	_outskirts()
	_road_trees()
	_trees()
	_balconies()
	_street_lamps()
	_pois()
	_prison()
	_traffic_lights()
	_bus_stops()
	_metro()
	_chunk_multimeshes()

## Barcha katta MultiMesh larni bo'laklarga bo'lish (FPS: faqat ko'rinadigan qism chiziladi).
const ChunkedMM = preload("res://scripts/chunked_mm.gd")
func _chunk_multimeshes() -> void:
	var swap := {}
	for n in find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := n as MultiMeshInstance3D
		if mmi.multimesh == null or mmi.multimesh.instance_count < 40 or mmi.multimesh.transform_format != MultiMesh.TRANSFORM_3D:
			continue
		var old: MultiMesh = mmi.multimesh
		var tris := 0
		if old.mesh:
			tris = old.mesh.get_faces().size() / 3
		# mayda narsalar (ustun, chiroq) yaqinroqda o'chadi; daraxtlar uzoqroqda
		var far := 420.0 if tris > 60 else 260.0
		swap[old] = ChunkedMM.split(mmi, far)
	for k in tree_mm:
		if swap.has(tree_mm[k]):
			tree_mm[k] = swap[tree_mm[k]]
	for i in lamp_mm.size():
		if swap.has(lamp_mm[i]):
			lamp_mm[i] = swap[lamp_mm[i]]

func _process(delta: float) -> void:
	SpikeLog.begin("city:p")
	_sl_process(delta)
	SpikeLog.end()

func _sl_process(delta: float) -> void:
	_t += delta
	if not light_mats.is_empty():
		_update_lights(delta)
	if beacon_mat:
		beacon_mat.emission_energy_multiplier = 4.0 if fmod(_t, 1.4) < 0.5 else 0.2

# ---------- yordamchi funksiyalar ----------

func m(c: Color, rough := 0.9, metal := 0.0) -> StandardMaterial3D:
	var s := StandardMaterial3D.new()
	s.albedo_color = c
	s.roughness = rough
	s.metallic = metal
	return s

func col(pos: Vector3, size: Vector3, minimap := true) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	cs.position = pos
	static_body.add_child(cs)
	if minimap:
		footprints.append(Rect2(pos.x - size.x / 2.0, pos.z - size.z / 2.0, size.x, size.z))

func box(pos: Vector3, size: Vector3, mt: Material, collide := true, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mt
	mi.position = pos
	if parent == null:
		add_child(mi)
	else:
		parent.add_child(mi)
	if collide:
		col(pos, size)
	return mi

func cyl(pos: Vector3, r_top: float, r_bot: float, h: float, mt: Material, parent: Node3D = null, seg := 24) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = seg
	mi.mesh = cm
	mi.material_override = mt
	mi.position = pos
	if parent == null:
		add_child(mi)
	else:
		parent.add_child(mi)
	return mi

func sphere(pos: Vector3, r: float, mt: Material, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	mi.mesh = sm
	mi.material_override = mt
	mi.position = pos
	if parent == null:
		add_child(mi)
	else:
		parent.add_child(mi)
	return mi

func plane(pos: Vector3, size: Vector2, mt: Material, rot_y := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	mi.mesh = pm
	mi.material_override = mt
	mi.position = pos
	mi.rotation.y = rot_y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func ring(pos: Vector3, r0: float, r1: float, mt: StandardMaterial3D, seg := 96) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var p00 := Vector3(cos(a0) * r0, 0, sin(a0) * r0)
		var p01 := Vector3(cos(a0) * r1, 0, sin(a0) * r1)
		var p10 := Vector3(cos(a1) * r0, 0, sin(a1) * r0)
		var p11 := Vector3(cos(a1) * r1, 0, sin(a1) * r1)
		for p in [p00, p01, p11, p00, p11, p10]:
			st.set_normal(Vector3.UP)
			st.add_vertex(p)
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mt
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func strut(a: Vector3, b: Vector3, r: float, mt: Material) -> void:
	var mi := cyl((a + b) / 2.0, r, r, a.distance_to(b), mt, null, 8)
	mi.quaternion = Quaternion(Vector3.UP, (b - a).normalized())

func blocked(r: Rect2) -> bool:
	for e in EX:
		var c := Vector2(e[0], e[1])
		var p := Vector2(clampf(c.x, r.position.x, r.end.x), clampf(c.y, r.position.y, r.end.y))
		if p.distance_to(c) < e[2]:
			return true
	return false

func near_ex(p: Vector2, f: float) -> bool:
	for e in EX:
		if p.distance_to(Vector2(e[0], e[1])) < e[2] * f:
			return true
	return false

# ---------- teksturalar ----------

func noise_normal(freq: float, strength: float, size := 512) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.frequency = freq
	n.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.width = size
	t.height = size
	t.seamless = true
	t.as_normal_map = true
	t.bump_strength = strength
	t.noise = n
	return t

func noise_color(freq: float, a: Color, b: Color, size := 512) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.frequency = freq
	n.fractal_octaves = 5
	var g := Gradient.new()
	g.set_color(0, a)
	g.set_color(1, b)
	var t := NoiseTexture2D.new()
	t.width = size
	t.height = size
	t.seamless = true
	t.color_ramp = g
	t.noise = n
	t.generate_mipmaps = true
	return t

func paver_tex() -> ImageTexture:
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.55, 0.53, 0.5))
	for i in 8:
		for j in 8:
			var v := rng.randf_range(0.72, 0.82)
			var off := 16 if j % 2 == 1 else 0
			img.fill_rect(Rect2i((i * 32 + off) % 256 + 1, j * 32 + 1, 30, 30), Color(v, v * 0.97, v * 0.92))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func win_tex(wall: Color, glass: Color, frame: Color, lit: bool, diamond := false) -> ImageTexture:
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color.BLACK if lit else wall)
	for i in 8:
		for j in 8:
			var x := i * 32
			var y := j * 32
			if lit and rng.randf() > 0.35:
				continue
			var gc := glass
			if lit:
				gc = Color(1.0, 0.85, 0.55) if rng.randf() < 0.8 else Color(0.75, 0.88, 1.0)
			if diamond:
				for py in range(4, 28):
					var hw := 12 - absi(py - 16)
					img.fill_rect(Rect2i(x + 16 - hw, y + py, hw * 2, 1), gc)
			else:
				if not lit:
					img.fill_rect(Rect2i(x + 5, y + 6, 22, 20), frame)
					img.fill_rect(Rect2i(x + 3, y + 26, 26, 2), frame.darkened(0.35))
					img.fill_rect(Rect2i(x + 15, y + 8, 2, 16), frame)
				img.fill_rect(Rect2i(x + 7, y + 8, 18, 16), gc)
				if not lit:
					img.fill_rect(Rect2i(x + 7, y + 8, 18, 4), gc.lightened(0.25))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func style(wall: Color, glass: Color, frame: Color, diamond := false, floor_h := 3.0) -> StandardMaterial3D:
	var s := StandardMaterial3D.new()
	s.albedo_texture = win_tex(wall, glass, frame, false, diamond)
	s.emission_enabled = true
	s.emission_texture = win_tex(wall, glass, frame, true, diamond)
	s.emission = Color.WHITE
	s.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	s.emission_energy_multiplier = 0.0
	s.roughness_texture = rough_tex(diamond)
	s.roughness = 1.0
	s.metallic = 0.15
	s.normal_enabled = true
	s.normal_texture = plaster_normal
	s.normal_scale = 0.4
	s.uv1_triplanar = true
	s.uv1_world_triplanar = true
	s.uv1_scale = Vector3(1.0 / 32.0, 1.0 / (floor_h * 8.0), 1.0 / 32.0)
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	window_mats.append(s)
	return s

## Derazalar silliq (osmon aks etadi), devor g'adir-budur.
func rough_tex(diamond: bool) -> ImageTexture:
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.92, 0.92, 0.92))
	for i in 8:
		for j in 8:
			if diamond:
				for py in range(4, 28):
					var hw := 12 - absi(py - 16)
					img.fill_rect(Rect2i(i * 32 + 16 - hw, j * 32 + py, hw * 2, 1), Color(0.08, 0.08, 0.08))
			else:
				img.fill_rect(Rect2i(i * 32 + 7, j * 32 + 8, 18, 16), Color(0.06, 0.06, 0.06))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func road_tex() -> ImageTexture:
	# 512 px = 20 m (3.9 sm/piksel): mayda shag'al donalari, g'ildirak izlari, yamoqlar, chiziqlar
	var W := 512
	var H := 1024
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 31
	noise.frequency = 0.012
	for y in H:
		for x in W:
			var n := noise.get_noise_2d(x, y) * 0.5 + 0.5
			var v := 50.0 + n * 10.0 + rng.randf_range(-5.0, 5.0)
			# g'ildirak izlari: silliqroq va biroz to'qroq
			for tx in [70.0, 180.0, 332.0, 442.0]:
				var d := absf(x - tx)
				if d < 26.0:
					v -= (1.0 - d / 26.0) * 6.0
			img.set_pixel(x, y, Color8(int(v), int(v), int(v + 2.0)))
	for i in 14000:
		var c := rng.randi_range(70, 110)
		img.set_pixel(rng.randi_range(0, W - 1), rng.randi_range(0, H - 1), Color8(c, c, c + 2))
	for i in 24:  # yamoqlar
		var c2 := rng.randi_range(36, 46)
		var px := rng.randi_range(20, W - 90)
		var py := rng.randi_range(0, H - 90)
		img.fill_rect(Rect2i(px, py, rng.randi_range(30, 80), rng.randi_range(30, 80)), Color8(c2, c2, c2 + 2))
	for i in 60:  # yoriqlar
		var x0 := float(rng.randi_range(0, W - 1))
		var y0 := float(rng.randi_range(0, H - 1))
		var ang := rng.randf() * TAU
		for k in rng.randi_range(20, 70):
			x0 += cos(ang)
			y0 += sin(ang)
			ang += rng.randf_range(-0.4, 0.4)
			if x0 >= 0 and x0 < W and y0 >= 0 and y0 < H:
				img.set_pixel(int(x0), int(y0), Color8(30, 30, 32))
	# chiziqlar: o'rtada uzuq, chetlarda yaxlit (biroz eskirgan)
	for y in H:
		var worn := 0.75 + 0.25 * noise.get_noise_2d(y * 3.0, 11.0)
		var lc := Color8(232, 230, 220).lerp(Color8(60, 60, 62), 1.0 - worn)
		if y < 480:
			for x in range(244, 268):
				img.set_pixel(x, y, lc)
		for x in range(16, 28):
			img.set_pixel(x, y, lc)
		for x in range(484, 496):
			img.set_pixel(x, y, lc)
	img.fill_rect(Rect2i(0, 0, 8, H), Color8(120, 118, 110))
	img.fill_rect(Rect2i(504, 0, 8, H), Color8(120, 118, 110))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# ---------- shahar qismlari ----------

func _ground() -> void:
	var g := StandardMaterial3D.new()
	g.albedo_texture = noise_color(0.02, Color(0.45, 0.42, 0.33), Color(0.6, 0.56, 0.45))
	g.uv1_scale = Vector3(60, 60, 60)
	g.normal_enabled = true
	g.normal_texture = noise_normal(0.05, 2.0)
	g.roughness = 1.0
	plane(Vector3(0, 0, 0), Vector2(2600, 2600), g)

func _road(c: Vector3, length: float, along_x: bool, tex: Texture2D, side: Material) -> void:
	var mt := StandardMaterial3D.new()
	mt.albedo_texture = tex
	mt.uv1_scale = Vector3(1, length / 24.0, 1)
	mt.roughness = 0.82
	mt.metallic_specular = 0.25
	mt.normal_enabled = true
	mt.normal_texture = asphalt_normal
	mt.normal_scale = 0.3
	road_mats.append(mt)
	mt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var ry := PI / 2.0 if along_x else 0.0
	plane(Vector3(c.x, 0.12 if along_x else 0.13, c.z), Vector2(20, length), mt, ry)
	plane(Vector3(c.x, 0.08, c.z), Vector2(30, length + 10), side, ry)
	var half := length / 2.0
	if along_x:
		road_lines.append([Vector2(c.x - half, c.z), Vector2(c.x + half, c.z)])
	else:
		road_lines.append([Vector2(c.x, c.z - half), Vector2(c.x, c.z + half)])

func _roads() -> void:
	var rt := road_tex()
	var side := StandardMaterial3D.new()
	side.albedo_texture = paver_tex()
	side.uv1_triplanar = true
	side.uv1_world_triplanar = true
	side.uv1_scale = Vector3(0.25, 0.25, 0.25)
	side.normal_enabled = true
	side.normal_texture = noise_normal(0.1, 1.5, 256)
	side.roughness = 0.95
	side.metallic_specular = 0.15
	side.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	for g in GL:
		_road(Vector3(0, 0, g), 980.0, true, rt, side)
		_road(Vector3(g, 0, 0), 980.0, false, rt, side)
	_road(Vector3(0, 0, 286), 408.0, false, rt, side)
	_road(Vector3(0, 0, -286), 408.0, false, rt, side)
	_road(Vector3(286, 0, 0), 408.0, true, rt, side)
	_road(Vector3(-286, 0, 0), 408.0, true, rt, side)
	# Amir Temur xiyoboni atrofidagi aylanma yo'l
	ring(Vector3(0, 0.085, 0), 58, 87, m(Color(0.79, 0.76, 0.7)))
	ring(Vector3(0, 0.12, 0), 62, 82, m(Color(0.23, 0.24, 0.26)))
	ring(Vector3(0, 0.14, 0), 71.7, 72.3, m(Color(0.94, 0.93, 0.9)))

func _building(base: Vector3, size: Vector3, mt: StandardMaterial3D, collide := true, balc := false) -> void:
	if balc and size.y > 14.0:
		var along_x := size.x > size.z
		var long := size.x if along_x else size.z
		var n := int(long / 8.0)
		var fy := 7.2   # 1-qavatda balkon yo'q (bosh balandligida quti bo'lib turardi)
		while fy < size.y - 2.0:
			for i in n:
				if (i + int(fy)) % 3 == 0:
					continue
				var a := -long / 2.0 + 4.0 + i * 8.0
				for sd in [-1.0, 1.0]:
					var p := base + (Vector3(a, fy, sd * (size.z / 2.0 + 0.7)) if along_x else Vector3(sd * (size.x / 2.0 + 0.7), fy, a))
					var b := Basis() if along_x else Basis(Vector3.UP, PI / 2.0)
					balconies.append(Transform3D(b, p))
			fy += 3.0
	box(base + Vector3(0, size.y / 2.0, 0), size, mt, false)
	box(base + Vector3(0, size.y + 0.2, 0), Vector3(size.x + 0.4, 0.4, size.z + 0.4), roof_mat, false)
	if collide:
		col(base + Vector3(0, size.y / 2.0, 0), size)

func _blocks() -> void:
	var styles := [
		style(Color8(231, 224, 207), Color8(75, 92, 108), Color8(210, 200, 179)),
		style(Color8(239, 233, 220), Color8(86, 107, 125), Color8(221, 211, 192)),
		style(Color8(201, 157, 112), Color8(60, 72, 82), Color8(179, 133, 89)),
		style(Color8(217, 212, 199), Color8(79, 100, 118), Color8(191, 183, 166)),
	]
	var lawn := StandardMaterial3D.new()
	lawn.albedo_texture = noise_color(0.03, Color(0.2, 0.3, 0.12), Color(0.36, 0.44, 0.2))
	lawn.uv1_scale = Vector3(12, 12, 12)
	lawn.normal_enabled = true
	lawn.normal_texture = noise_normal(0.09, 3.0)
	lawn.roughness = 1.0
	lawn.metallic_specular = 0.1
	for bx in BX:
		for bz in BX:
			plane(Vector3(bx + 120, 0.04, bz + 120), Vector2(212, 212), lawn)
			if Vector2(bx, bz) == Chilonzor.ORIGIN:
				continue  # bu kvartalni chilonzor.gd quradi
			for e in 4:
				var t0 := 17.0 if e < 2 else 39.0
				var t1 := 223.0 if e < 2 else 201.0
				var t := t0 + rng.randf_range(0, 8)
				while t < t1 - 20.0:
					var L := minf(rng.randf_range(24, 64), t1 - t)
					var D := rng.randf_range(11, 15)
					var floors: int = [5, 9, 9, 9, 12, 16][rng.randi() % 6]
					var h := floors * 3.0 + 1.0
					var c := Vector2.ZERO
					var s := Vector2.ZERO
					match e:
						0:
							c = Vector2(bx + t + L / 2.0, bz + t0 + D / 2.0); s = Vector2(L, D)
						1:
							c = Vector2(bx + t + L / 2.0, bz + 223.0 - D / 2.0); s = Vector2(L, D)
						2:
							c = Vector2(bx + 17.0 + D / 2.0, bz + t + L / 2.0); s = Vector2(D, L)
						_:
							c = Vector2(bx + 223.0 - D / 2.0, bz + t + L / 2.0); s = Vector2(D, L)
					t += L + rng.randf_range(10, 20)
					if L < 14.0 or blocked(Rect2(c - s / 2.0, s)):
						continue
					_building(Vector3(c.x, 0, c.y), Vector3(s.x, h, s.y), styles[rng.randi() % styles.size()], true, true)
			for i in 12:
				var p := Vector2(bx + rng.randf_range(45, 195), bz + rng.randf_range(45, 195))
				if not near_ex(p, 1.0):
					tree_points.append(p)

func _amir_temur() -> void:
	var park := cyl(Vector3(0, 0.05, 0), 58, 58, 0.1, m(Color(0.44, 0.6, 0.31)), null, 64)
	park.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var stone := m(Color(0.85, 0.8, 0.7))
	plane(Vector3(0, 0.11, 0), Vector2(6, 116), stone)
	plane(Vector3(0, 0.11, 0), Vector2(6, 116), stone, PI / 2.0)
	ring(Vector3(0, 0.11, 0), 26, 31, stone.duplicate())
	cyl(Vector3(0, 0.115, 0), 14, 14, 0.03, stone, null, 48)
	# haykal: Amir Temur otda (haqiqiy xaritada o'zimiz yasagan model: assets/bldkit/lm_amir_temur.glb)
	if not statue_kit:
		_amir_temur_statue()
	# park daraxtlari (yo'laklar ustiga tushmaydi)
	for i in 170:
		var a := rng.randf() * TAU
		var r := rng.randf_range(16, 55)
		var mm := fmod(a, PI / 2.0)
		if mm < 0.14 or mm > PI / 2.0 - 0.14 or (r > 24 and r < 33):
			continue
		tree_points.append(Vector2(cos(a) * r, sin(a) * r))


## Eski xarita uchun oddiy haykal.
var statue_kit := false
func _amir_temur_statue() -> void:
	var granite := m(Color(0.42, 0.35, 0.31), 0.6)
	box(Vector3(0, 2.5, 0), Vector3(7, 5, 11), granite, false)
	col(Vector3(0, 2.5, 0), Vector3(12, 5, 12))
	var bronze := m(Color(0.48, 0.35, 0.18), 0.35, 0.7)
	var st := Node3D.new()
	st.position = Vector3(0, 5, 0)
	st.scale = Vector3.ONE * 1.6
	add_child(st)
	box(Vector3(0, 2.6, 0), Vector3(1.4, 1.5, 3.4), bronze, false, st)          # ot tanasi
	var neck := box(Vector3(0, 3.6, 1.6), Vector3(0.7, 1.6, 0.8), bronze, false, st)
	neck.rotation.x = 0.5
	box(Vector3(0, 4.3, 2.2), Vector3(0.6, 0.6, 1.3), bronze, false, st)        # bosh
	for lx in [-0.45, 0.45]:
		for lz in [-1.3, 1.3]:
			var leg := box(Vector3(lx, 1.0, lz), Vector3(0.3, 2.0, 0.3), bronze, false, st)
			if lz > 0 and lx < 0:
				leg.rotation.x = -0.9
				leg.position = Vector3(lx, 1.6, lz + 0.4)
	var tail := box(Vector3(0, 2.4, -1.9), Vector3(0.2, 1.2, 0.3), bronze, false, st)
	tail.rotation.x = -0.4
	box(Vector3(0, 3.9, -0.2), Vector3(0.9, 1.4, 0.6), bronze, false, st)       # chavandoz
	sphere(Vector3(0, 4.9, -0.2), 0.35, bronze, st)
	cyl(Vector3(0, 5.25, -0.2), 0.25, 0.36, 0.3, bronze, st)
	var arm := box(Vector3(0.55, 4.6, 0.3), Vector3(0.22, 0.22, 1.2), bronze, false, st)
	arm.rotation.x = -0.5

func _hotel() -> void:
	var lattice := style(Color8(235, 231, 220), Color8(79, 91, 102), Color8(235, 231, 220), true, 3.4)
	_building(Vector3(-140, 0, -120), Vector3(90, 58, 18), lattice)
	box(Vector3(-140, 3, -112), Vector3(100, 6, 32), m(Color(0.8, 0.78, 0.72)))
	var sign_l := Label3D.new()
	sign_l.text = "O'ZBEKISTON"
	sign_l.font_size = 256
	sign_l.pixel_size = 0.02
	sign_l.modulate = Color(0.98, 0.95, 0.85)
	sign_l.outline_size = 0
	sign_l.position = Vector3(-140, 62.5, -112)
	sign_l.rotation.y = PI   # yuzi xiyobon (+Z) tomonga
	add_child(sign_l)

func _mustaqillik() -> void:
	plane(Vector3(140, 0.1, -150), Vector2(130, 110), m(Color(0.87, 0.84, 0.77)))
	var white := m(Color(0.96, 0.95, 0.93), 0.6)
	# Ezgulik ravog'i: ustunlar orasidan mashina o'ta oladi
	var x := 95.0
	while x <= 185.0:
		box(Vector3(x, 8, -100), Vector3(1.8, 16, 1.8), white)
		x += 10.0
	box(Vector3(140, 17, -100), Vector3(96, 2.2, 3), white, false)
	# laylaklar
	var sx := 105.0
	while sx <= 175.0:
		var b := sphere(Vector3(sx, 18.9, -100), 0.8, white)
		b.scale = Vector3(1, 0.8, 1.8)
		cyl(Vector3(sx, 19.8, -99), 0.12, 0.18, 1.6, white)
		sx += 14.0
	# Mustaqillik monumenti: oltin globus
	cyl(Vector3(140, 2, -160), 6, 6.5, 4, m(Color(0.55, 0.5, 0.46), 0.5))
	cyl(Vector3(140, 12, -160), 1.5, 1.8, 16, m(Color(0.8, 0.77, 0.7), 0.5))
	sphere(Vector3(140, 24, -160), 4, m(Color(0.85, 0.65, 0.19), 0.25, 0.9))
	col(Vector3(140, 2, -160), Vector3(12, 4, 12))
	var water := m(Color(0.2, 0.5, 0.7), 0.1, 0.2)
	for fx in [108.0, 172.0]:
		plane(Vector3(fx, 0.25, -182), Vector2(22, 14), water)
		box(Vector3(fx, 0.3, -182), Vector3(23, 0.6, 15), m(Color(0.75, 0.72, 0.66)), true).scale = Vector3(1, 1, 1)
	var z := -200.0
	while z <= -110.0:
		tree_points.append(Vector2(82, z))
		tree_points.append(Vector2(198, z))
		z += 10.0

func _siti() -> void:
	var glass := style(Color8(69, 115, 154), Color8(155, 208, 239), Color8(53, 93, 125), false, 3.6)
	for t in [[320.0, 70.0, 26.0, 26.0, 96.0], [390.0, 80.0, 24.0, 24.0, 70.0], [340.0, 160.0, 30.0, 22.0, 118.0], [410.0, 170.0, 22.0, 22.0, 60.0]]:
		_building(Vector3(t[0], 0, t[1]), Vector3(t[2], t[4], t[3]), glass)
	plane(Vector3(375, 0.06, 125), Vector2(30, 40), m(Color(0.2, 0.5, 0.7), 0.1, 0.2))

func _chorsu() -> void:
	cyl(Vector3(360, 5, 360), 32, 32, 10, m(Color(0.85, 0.78, 0.64)), null, 48)
	cyl(Vector3(360, 9.6, 360), 32.6, 32.6, 1.2, m(Color(0.1, 0.65, 0.7), 0.4), null, 48)
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 32
	sm.height = 32
	sm.is_hemisphere = true
	sm.radial_segments = 48
	sm.rings = 16
	dome.mesh = sm
	dome.material_override = m(Color(0.12, 0.53, 0.75), 0.3, 0.2)
	dome.position = Vector3(360, 10, 360)
	dome.scale = Vector3(1, 0.6, 1)
	add_child(dome)
	cyl(Vector3(360, 30.5, 360), 3, 3, 3, m(Color(0.85, 0.78, 0.64)))
	sphere(Vector3(360, 32, 360), 3, m(Color(0.12, 0.53, 0.75), 0.3, 0.2))
	col(Vector3(360, 5, 360), Vector3(66, 10, 66))
	var awnings := [Color(0.85, 0.2, 0.2), Color(0.1, 0.55, 0.75), Color(0.95, 0.7, 0.1), Color(0.2, 0.6, 0.3)]
	for i in 16:
		var a := TAU * i / 16.0
		if sin(a) < -0.5:
			continue
		var p := Vector3(360 + cos(a) * 48, 0, 360 + sin(a) * 48)
		box(p + Vector3(0, 1.3, 0), Vector3(6, 2.6, 4), m(Color(0.8, 0.74, 0.62)))
		box(p + Vector3(0, 3.0, 0), Vector3(7, 0.2, 5.5), m(awnings[i % 4]), false)

func _tv_tower() -> void:
	var c := Vector3(120, 0, 380)
	var steel := m(Color(0.79, 0.81, 0.83), 0.4, 0.6)
	for k in 3:
		var a := PI / 2.0 + TAU * k / 3.0
		var foot := c + Vector3(cos(a) * 20, 0, sin(a) * 20)
		strut(foot, c + Vector3(cos(a) * 2.5, 70, sin(a) * 2.5), 1.1, steel)
		col(foot + Vector3(0, 2, 0), Vector3(4, 4, 4))
	cyl(c + Vector3(0, 115, 0), 2.0, 3.2, 230, steel, null, 12)
	col(c + Vector3(0, 5, 0), Vector3(7, 10, 7))
	cyl(c + Vector3(0, 100, 0), 9, 9, 9, m(Color(0.6, 0.65, 0.7), 0.3, 0.6), null, 24)
	cyl(c + Vector3(0, 108, 0), 7, 7, 4, m(Color(0.25, 0.35, 0.45), 0.2, 0.5), null, 24)
	for i in 6:
		var colr := Color(0.85, 0.15, 0.12) if i % 2 == 0 else Color(0.95, 0.95, 0.95)
		cyl(c + Vector3(0, 235 + i * 10, 0), 1.0 - i * 0.1, 1.4 - i * 0.1, 10, m(colr), null, 10)
	beacon_mat = StandardMaterial3D.new()
	beacon_mat.albedo_color = Color(1, 0.1, 0.1)
	beacon_mat.emission_enabled = true
	beacon_mat.emission = Color(1, 0.1, 0.1)
	sphere(c + Vector3(0, 292, 0), 1.2, beacon_mat)

func _outskirts() -> void:
	var styles := [style(Color8(226, 219, 203), Color8(80, 96, 110), Color8(205, 196, 176)), style(Color8(196, 160, 120), Color8(62, 72, 80), Color8(176, 136, 96))]
	for side in 4:
		var t := -580.0
		while t < 580.0:
			var L := rng.randf_range(30, 70)
			var D := rng.randf_range(12, 16)
			var off := rng.randf_range(515, 560)
			var h := rng.randf_range(15, 50)
			var c := Vector2.ZERO
			var s := Vector2(L, D)
			match side:
				0: c = Vector2(t + L / 2.0, off)
				1: c = Vector2(t + L / 2.0, -off)
				2:
					c = Vector2(off, t + L / 2.0); s = Vector2(D, L)
				_:
					c = Vector2(-off, t + L / 2.0); s = Vector2(D, L)
			_building(Vector3(c.x, 0, c.y), Vector3(s.x, h, s.y), styles[rng.randi() % 2], false)
			t += L + rng.randf_range(8, 25)

func _road_trees() -> void:
	for g in GL:
		var a := -470.0
		while a < 470.0:
			var skip := absf(a) < 22.0
			for g2 in GL:
				if absf(a - g2) < 22.0:
					skip = true
			if not skip:
				for sd in [-14.2, 14.2]:
					for p in [Vector2(a, g + sd), Vector2(g + sd, a)]:
						if not near_ex(p, 0.85) and not _no_tree(p):
							tree_points.append(p)
			a += rng.randf_range(10, 14)
	var b := 92.0
	while b < 470.0:
		var skip2 := false
		for g2 in GL:
			if absf(b - g2) < 22.0:
				skip2 = true
		if not skip2:
			for sg in [-1.0, 1.0]:
				for sd in [-14.2, 14.2]:
					for p in [Vector2(b * sg, sd), Vector2(sd, b * sg)]:
						if not near_ex(p, 0.85) and not _no_tree(p):
							tree_points.append(p)
		b += rng.randf_range(10, 14)

## Daraxtlar: chinor (keng, bir necha shox to'pi), terak (baland, ingichka), archa (konus).
## Barglar shamolda tebranadi (shader), hammasi MultiMesh: minglab daraxt ham FPS ni tushirmaydi.
func _trees() -> void:
	var trunk_x: Array[Transform3D] = []
	var crown_x: Array[Transform3D] = []
	var crown_c: Array[Color] = []
	var pop_x: Array[Transform3D] = []
	var pop_c: Array[Color] = []
	var pine_x: Array[Transform3D] = []
	var pine_c: Array[Color] = []
	for p in tree_points:
		var s := rng.randf_range(0.8, 1.35)
		trunk_x.append(Transform3D(Basis().scaled(Vector3(s, s * 1.15, s)), Vector3(p.x, 1.7 * s, p.y)))
		var base := Color(0.27, 0.45, 0.2).lerp(Color(0.43, 0.56, 0.24), rng.randf())
		for k in 3:  # uchta shox to'pi: dumaloq emas, tabiiy shakl
			var off := Vector3(rng.randf_range(-1.6, 1.6), rng.randf_range(-0.6, 0.9), rng.randf_range(-1.6, 1.6)) * s
			var cs := s * rng.randf_range(0.7, 1.0)
			var cb := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(cs, cs * rng.randf_range(0.75, 1.0), cs))
			crown_x.append(Transform3D(cb, Vector3(p.x, 5.0 * s, p.y) + off))
			crown_c.append(base.lerp(Color(0.5, 0.6, 0.28), rng.randf() * 0.3).darkened(rng.randf() * 0.12))
	for p in poplar_points:
		var s := rng.randf_range(0.9, 1.2)
		trunk_x.append(Transform3D(Basis().scaled(Vector3(s * 0.7, s * 2.2, s * 0.7)), Vector3(p.x, 3.3 * s, p.y)))
		pop_x.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(0.45 * s, 2.3 * s, 0.45 * s)), Vector3(p.x, 9.5 * s, p.y)))
		pop_c.append(Color(0.3, 0.46, 0.2).lerp(Color(0.42, 0.52, 0.22), rng.randf()))
	for p in pine_points:
		var s := rng.randf_range(0.7, 1.2)
		trunk_x.append(Transform3D(Basis().scaled(Vector3(s * 0.5, s * 0.6, s * 0.5)), Vector3(p.x, 0.9 * s, p.y)))
		for k in 2:
			pine_x.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * (1.0 - k * 0.35), s, s * (1.0 - k * 0.35))), Vector3(p.x, (3.2 + k * 2.4) * s, p.y)))
			pine_c.append(Color(0.14, 0.3, 0.17).lerp(Color(0.2, 0.36, 0.2), rng.randf()))
	var tm := CylinderMesh.new()
	tm.top_radius = 0.22
	tm.bottom_radius = 0.42
	tm.height = 3.4
	tm.radial_segments = 7
	tree_mm["trunk"] = _tree_mm(trunk_x, [], tm, m(Color(0.4, 0.33, 0.26), 0.95))
	var sm := SphereMesh.new()
	sm.radius = 2.6
	sm.height = 4.6
	sm.radial_segments = 9
	sm.rings = 5
	var leaf := _card_leaf_mat()
	tree_mm["crown"] = _tree_mm(crown_x, crown_c, _crown_mesh(11, 52, Vector3(2.9, 2.3, 2.9), false), leaf)
	tree_mm["poplar"] = _tree_mm(pop_x, pop_c, _crown_mesh(12, 40, Vector3(2.6, 2.6, 2.6), false), leaf)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 2.2
	cone.height = 4.0
	cone.radial_segments = 9
	tree_mm["pine"] = _tree_mm(pine_x, pine_c, _crown_mesh(13, 34, Vector3(2.2, 2.2, 2.2), true), leaf)

func _tree_mm(xf: Array[Transform3D], cols: Array[Color], mesh: Mesh, mt: Material) -> Variant:
	if xf.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not cols.is_empty()
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
		if not cols.is_empty():
			mm.set_instance_color(i, cols[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mt
	add_child(mi)
	return mm

## Barg materiali: rang MultiMesh'dan, shamolda yengil tebranish, g'adir-budur yuza.
## Daraxt toji: ko'plab barg kartalari (shaffof tekstura), normallari sharsimon:
## uzoqdan yumshoq, yaqindan har bir barg ko'rinadi (6, 112: "shar" daraxtlar o'rniga).
func _crown_mesh(seed_v: int, cards: int, rad: Vector3, cone: bool) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in cards:
		var d := Vector3(r.randf_range(-1, 1), r.randf_range(-1, 1), r.randf_range(-1, 1))
		if d.length() > 1.0:
			d = d.normalized()
		d.y = d.y * 0.9
		var c := Vector3(d.x * rad.x, d.y * rad.y, d.z * rad.z) * 0.66
		if cone:
			var hh := r.randf_range(-1.0, 1.0)
			var w := (1.0 - (hh + 1.0) * 0.5) * 0.9 + 0.1
			c = Vector3(d.x * rad.x * w, hh * rad.y * 1.1, d.z * rad.z * w) * 0.62
		var size := r.randf_range(2.0, 2.9) * (0.8 if cone else 1.0)
		var b := Basis.from_euler(Vector3(r.randf_range(-1.2, 1.2), r.randf() * TAU, r.randf_range(-0.6, 0.6)))
		var ax := b.x * size * 0.5
		var ay := b.y * size * 0.5
		var corners := [c - ax - ay, c + ax - ay, c + ax + ay, c - ax + ay]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for k in [0, 1, 2, 0, 2, 3]:
			var p: Vector3 = corners[k]
			var nrm := Vector3(p.x / rad.x, p.y / rad.y, p.z / rad.z).normalized()
			if cone:
				nrm = Vector3(p.x, 0.35, p.z).normalized()
			st.set_normal(nrm)
			st.set_uv(uvs[k])
			st.add_vertex(p)
	return st.commit()

func _card_leaf_mat() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap;
uniform float wind = 1.0;
uniform vec3 season = vec3(1.0);
varying vec3 wpos;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = clamp(VERTEX.y * 0.3 + 0.6, 0.0, 1.0);
	float t = TIME * 1.4 + w.x * 0.11 + w.z * 0.07;
	VERTEX.x += (sin(t) * 0.1 + sin(t * 3.7 + VERTEX.z) * 0.03) * h * wind;
	VERTEX.z += (cos(t * 0.8) * 0.08 + cos(t * 4.1 + VERTEX.x) * 0.03) * h * wind;
	wpos = w;
}
void fragment() {
	vec4 tx = texture(leaf_tex, UV);
	ALPHA = tx.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	vec3 tint = mix(vec3(1.0), COLOR.rgb / vec3(0.36, 0.5, 0.23), 0.55);
	ALBEDO = tx.rgb * tint * mix(vec3(1.0), season, 0.85);
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
	BACKLIGHT = vec3(0.35, 0.45, 0.15);
	AO = 0.9;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("leaf_tex", load("res://assets/leaves.png"))
	leaf_mats.append(sm)
	return sm

func _leaf_mat() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_back;
uniform sampler2D leaf_noise : hint_normal;
uniform float wind = 1.0;
uniform vec3 season = vec3(1.0);
varying vec3 wpos;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = clamp(VERTEX.y * 0.4 + 0.5, 0.0, 1.0);
	float t = TIME * 1.3 + w.x * 0.07 + w.z * 0.05;
	VERTEX.x += sin(t) * 0.12 * h * wind;
	VERTEX.z += cos(t * 0.8) * 0.09 * h * wind;
	wpos = w;
}
void fragment() {
	float n = texture(leaf_noise, wpos.xz * 0.35 + wpos.y * 0.2).r;
	ALBEDO = mix(COLOR.rgb, COLOR.rgb * season, 0.85) * (0.82 + n * 0.3);
	NORMAL_MAP = texture(leaf_noise, UV * 3.0).rgb;
	NORMAL_MAP_DEPTH = 1.6;
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	BACKLIGHT = COLOR.rgb * 0.35;
}
"""
	var sm := ShaderMaterial.new()
	sm.shader = sh
	sm.set_shader_parameter("leaf_noise", noise_normal(0.25, 6.0, 256))
	leaf_mats.append(sm)
	return sm

var leaf_mats: Array[ShaderMaterial] = []
## Fasl rangi (356, 357): bahor gullari, yoz, kuz sariq-qizil, qish xira.
func set_season(tint: Color) -> void:
	for sm in leaf_mats:
		sm.set_shader_parameter("season", Vector3(tint.r, tint.g, tint.b))

func _balconies() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	# haqiqiy balkon: pol plitasi + old to'siq + yon to'siqlar (ichi ochiq), yaxlit quti emas
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in [[Vector3(5.0, 0.16, 1.4), Vector3(0, -0.47, 0)], [Vector3(5.0, 0.95, 0.07), Vector3(0, 0.0, 0.67)],
			[Vector3(0.07, 0.95, 1.4), Vector3(-2.47, 0.0, 0)], [Vector3(0.07, 0.95, 1.4), Vector3(2.47, 0.0, 0)],
			[Vector3(5.0, 0.06, 0.12), Vector3(0, 0.5, 0.67)]]:
		var bx := BoxMesh.new()
		bx.size = part[0]
		st.append_from(bx, 0, Transform3D(Basis(), part[1]))
	mm.mesh = st.commit()
	mm.instance_count = balconies.size()
	for i in balconies.size():
		mm.set_instance_transform(i, balconies[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m(Color(0.86, 0.84, 0.78), 0.85)
	add_child(mi)

## Ko'cha chiroqlari: kechasi yonadi.
func _street_lamps() -> void:
	lamp_mat = StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(1.0, 0.85, 0.6)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.8, 0.5)
	lamp_mat.emission_energy_multiplier = 0.0
	var pole := m(Color(0.25, 0.27, 0.3), 0.4, 0.7)
	var pole_mm := MultiMesh.new()
	pole_mm.transform_format = MultiMesh.TRANSFORM_3D
	var pm := CylinderMesh.new()
	pm.top_radius = 0.09
	pm.bottom_radius = 0.14
	pm.height = 8.0
	pm.radial_segments = 6
	pole_mm.mesh = pm
	var pts: Array[Vector3] = []
	for g in GL:
		var a := -460.0
		while a < 470.0:
			var ok := absf(a) > 20.0
			for g2 in GL:
				if absf(a - g2) < 18.0:
					ok = false
			if ok:
				pts.append(Vector3(a, 0, g + 11.0))
				pts.append(Vector3(g - 11.0, 0, a + 18.0))
			a += 40.0
	for k in 12:
		var ang := TAU * k / 12.0
		pts.append(Vector3(cos(ang) * 85.0, 0, sin(ang) * 85.0))
	pole_mm.instance_count = pts.size()
	var head_mm := MultiMesh.new()
	head_mm.transform_format = MultiMesh.TRANSFORM_3D
	var hm := BoxMesh.new()
	hm.size = Vector3(0.5, 0.2, 1.0)
	head_mm.mesh = hm
	head_mm.instance_count = pts.size()
	for i in pts.size():
		var p := pts[i]
		pole_mm.set_instance_transform(i, Transform3D(Basis(), p + Vector3(0, 4, 0)))
		head_mm.set_instance_transform(i, Transform3D(Basis(), p + Vector3(0, 8.05, 0)))
		_lamp_pts.append(p)
	for i in 32:
		var l := OmniLight3D.new()
		l.omni_range = 22.0
		l.light_color = Color(1.0, 0.8, 0.55)
		l.light_energy = 0.0
		l.visible = false
		add_child(l)
		lamps.append(l)
	lamp_mm = [pole_mm, head_mm]
	var a1 := MultiMeshInstance3D.new()
	a1.multimesh = pole_mm
	a1.material_override = pole
	add_child(a1)
	var a2 := MultiMeshInstance3D.new()
	a2.multimesh = head_mm
	a2.material_override = lamp_mat
	add_child(a2)

var _night := 0.0
var _lamp_pts: Array[Vector3] = []

func set_night(nt: float) -> void:
	_night = nt
	for mt in window_mats:
		mt.emission_energy_multiplier = nt * 1.2
	lamp_mat.emission_energy_multiplier = nt * 4.0
	var k = get("kit")
	if k != null:
		k.set_night(nt)
	var lmk = get("landmarks")
	if lmk != null and lmk.has_method("set_night"):
		lmk.set_night(nt)
	if chil:
		chil.set_night(nt)
	var hz = get("haze_mat")
	if hz != null:
		hz.set_shader_parameter("night", clampf(nt * 1.15, 0.0, 1.0))
	var gm = get("_glow_mat")
	if gm != null:
		gm.set_shader_parameter("night", nt * nt)
	var pg = get("_plaza_glow_mat")
	if pg != null:
		pg.set_shader_parameter("night", nt * nt)
	for l in lamps:
		l.light_energy = nt * nt * float(l.get_meta("e", 1.4))   # yomg'irli kunduz (nt ~0.4): ho'l yerda oq dog' bermasin, tunda o'sha 1.4

## Faqat o'yinchiga yaqin 24 ta chiroq haqiqiy yorug'lik beradi (FPS uchun).
var lamp_h := 7.6   # chiroq boshi balandligi (osm_city: 8.35)
func update_lamps(p: Vector3, max_lights := 24) -> void:
	if _night < 0.05:
		for l in lamps:
			l.visible = false
		return
	var near: Array = []
	for q in _lamp_pts:
		var d := Vector2(q.x - p.x, q.z - p.z).length_squared()
		if d < 160.0 * 160.0:
			near.append([d, q])
	near.sort_custom(func(a, b): return a[0] < b[0])
	for i in lamps.size():
		if i < near.size() and i < max_lights:
			lamps[i].position = near[i][1] + Vector3(0, lamp_h, 0)
			lamps[i].visible = true
		else:
			lamps[i].visible = false

func set_wet(w: float) -> void:
	for mt in road_mats:
		mt.roughness = lerpf(0.82, 0.18, w)
		mt.albedo_color = Color(1, 1, 1).lerp(Color(0.6, 0.6, 0.62), w)
	# ko'lmaklar asta quriydi (358)
	if chil and chil.puddle_mat:
		chil.puddle_mat.albedo_color.a = clampf(0.15 + w, 0.0, 1.0)


# ---------- 2-versiya: xizmat joylari, svetoforlar, bekatlar, metro ----------

func _away(p: Vector2) -> float:
	var best := 0.0
	var bd := 99999.0
	for rz in [-480.0, -240.0, 0.0, 240.0, 480.0]:
		if absf(p.y - rz) < bd:
			bd = absf(p.y - rz)
			best = rz
	return signf(p.y - best)

func _no_tree(p: Vector2) -> bool:
	for q in no_tree:
		if p.distance_to(q) < 9.0:
			return true
	return false

func _map_data() -> void:
	parks.append([Vector2(0, 0), 58.0])
	plazas.append(Rect2(75, -205, 130, 110))
	waters.append(Rect2(360, 105, 30, 40))
	labels.append_array([["Amir Temur xiyoboni", Vector2(0, 0)], ["\"O'zbekiston\" mehmonxonasi", Vector2(-140, -120)],
		["Mustaqillik maydoni", Vector2(140, -150)], ["Toshkent Siti", Vector2(360, 115)], ["Chorsu bozori", Vector2(360, 360)],
		["TV minorasi", Vector2(120, 380)], ["Yunusobod", Vector2(-360, 360)], ["Chilonzor", Vector2(360, -360)],
		["Mirobod", Vector2(-360, -120)], ["Shayxontohur", Vector2(120, 120)]])
	metro.append_array([["Amir Temur xiyoboni", Vector2(-16, 100)], ["Mustaqillik maydoni", Vector2(95, -88)], ["Paxtakor", Vector2(225, 16)],
		["Chorsu", Vector2(255, 330)], ["Bodomzor", Vector2(95, 255)], ["Yunus Rajabiy", Vector2(-255, 255)],
		["Chilonzor", Vector2(330, -225)], ["Kosmonavtlar", Vector2(-225, -16)]])
	for mt in metro:
		no_tree.append(mt[1])
	# avtobus/Damoq bekatlari: har bir to'liq ko'chada
	for g in GL:
		for a in [-360.0, 120.0]:
			bus_stops.append(Vector2(a, g + 13.0))
			bus_stops.append(Vector2(-a, g - 13.0))
			bus_stops.append(Vector2(g - 13.0, a))
			bus_stops.append(Vector2(g + 13.0, -a))
	for b in bus_stops:
		no_tree.append(b)
	for gx in GL:
		for gz in GL:
			intersections.append(Vector2(gx, gz))
		intersections.append(Vector2(0, gx))
		intersections.append(Vector2(gx, 0))

func _sign(text: String, pos: Vector3, rot_y: float, color: Color, size := 160) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.02
	l.outline_size = 24
	l.modulate = color
	l.position = pos
	l.rotation.y = rot_y
	add_child(l)
	return l

func _pois() -> void:
	var wall := style(Color8(222, 216, 204), Color8(70, 92, 112), Color8(200, 192, 176), false, 3.6)
	for pz in POIS:
		if pz["id"] == "prison":
			continue
		var p: Vector2 = pz["pos"]
		var aw := _away(p)
		var c: Color = pz["col"]
		# maydoncha (to'xtash joyi)
		var pad := StandardMaterial3D.new()
		pad.albedo_color = Color(c.r, c.g, c.b, 0.55)
		pad.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pad.emission_enabled = true
		pad.emission = c
		pad.emission_energy_multiplier = 0.6
		ring(Vector3(p.x, 0.16, p.y), 6.0, 7.0, pad)
		plane(Vector3(p.x, 0.09, p.y + aw * 6.0), Vector2(36, 26), m(Color(0.32, 0.33, 0.35), 0.8))
		# bino
		var bpos := Vector3(p.x, 0, p.y + aw * 24.0)
		var h := 9.0 if pz["id"] not in ["hospital", "dxm"] else 16.0
		_building(bpos, Vector3(34, h, 14), wall)
		box(bpos + Vector3(0, h - 1.2, -aw * 7.1), Vector3(26, 1.6, 0.3), m(c, 0.4), false)
		_sign(String(pz["name"]).to_upper(), bpos + Vector3(0, h - 1.2, -aw * 7.4), 0.0 if aw < 0 else PI, Color.WHITE, 140)
		if pz["id"] in ["fuel", "gas"]:
			# yoqilg'i quyish ustunlari va soyabon
			box(Vector3(p.x, 6.0, p.y), Vector3(22, 0.6, 12), m(c, 0.5), false)
			for dx in [-6.0, 6.0]:
				box(Vector3(p.x + dx, 3.0, p.y), Vector3(0.5, 6.0, 0.5), m(Color(0.9, 0.9, 0.9)), true)
				box(Vector3(p.x + dx, 0.9, p.y + 2.5), Vector3(1.0, 1.8, 0.6), m(Color(0.95, 0.95, 0.95), 0.4), true)
		if pz["id"] == "hospital":
			box(bpos + Vector3(0, h + 2.0, 0), Vector3(1.2, 4.0, 1.2), m(Color(0.9, 0.1, 0.1)), false)
			box(bpos + Vector3(0, h + 2.0, 0), Vector3(4.0, 1.2, 1.2), m(Color(0.9, 0.1, 0.1)), false)
		if pz["id"] == "choyxona":
			# so'ri (tapchan), gilam, xontaxta va samovar
			var wood := m(Color(0.42, 0.26, 0.14), 0.8)
			var rug := m(Color(0.62, 0.1, 0.12), 0.95)
			for i in 3:
				var tp := Vector3(p.x - 11.0 + i * 11.0, 0, p.y + aw * 13.5)
				box(tp + Vector3(0, 0.45, 0), Vector3(3.2, 0.12, 2.6), wood, true)
				for cx in [-1.4, 1.4]:
					for cz in [-1.1, 1.1]:
						box(tp + Vector3(cx, 0.2, cz), Vector3(0.12, 0.4, 0.12), wood, false)
				box(tp + Vector3(0, 0.53, 0), Vector3(2.9, 0.04, 2.3), rug, false)
				box(tp + Vector3(0, 0.75, 0), Vector3(1.1, 0.35, 0.8), wood, false)
				box(tp + Vector3(0, 0.95, -aw * 1.25), Vector3(3.2, 0.8, 0.08), wood, false)
			cyl(Vector3(p.x + 15.0, 0.9, p.y + aw * 15.0), 0.3, 0.35, 0.9, m(Color(0.75, 0.6, 0.3), 0.3, 0.8), null, 16)
		if pz["id"] == "moyka":
			# yuvish ramkasi: ikki ustun, tepa to'sin, aylanuvchi cho'tkalar
			var steel := m(Color(0.78, 0.8, 0.83), 0.35, 0.8)
			var brush := m(Color(0.15, 0.45, 0.95), 0.9)
			for sx in [-3.2, 3.2]:
				box(Vector3(p.x + sx, 2.4, p.y), Vector3(0.4, 4.8, 0.6), steel, true)
				cyl(Vector3(p.x + sx * 0.62, 1.6, p.y), 0.55, 0.55, 2.8, brush, null, 12)
			box(Vector3(p.x, 4.9, p.y), Vector3(7.0, 0.4, 0.8), steel, false)
			box(Vector3(p.x, 5.4, p.y), Vector3(5.0, 0.7, 0.2), m(c, 0.4), false)
		if pz["id"] == "somsa":
			# tandir: loydan yasalgan o'choq
			var clay := m(Color(0.72, 0.55, 0.38), 0.95)
			cyl(Vector3(p.x + 10.0, 0.75, p.y + aw * 14.0), 0.55, 0.85, 1.5, clay, null, 18)
			cyl(Vector3(p.x + 10.0, 1.52, p.y + aw * 14.0), 0.42, 0.42, 0.04, m(Color(0.08, 0.05, 0.04), 0.9), null, 18)
			box(Vector3(p.x + 4.0, 0.5, p.y + aw * 13.0), Vector3(2.4, 1.0, 0.8), m(Color(0.85, 0.82, 0.75), 0.6), true)
		if pz["id"] == "school":
			# avtomaktab maydonchasi: konuslar
			for i in 8:
				cyl(Vector3(p.x - 14 + i * 4, 0.4, p.y + aw * 3.0), 0.05, 0.3, 0.8, m(Color(1, 0.45, 0.1)), null, 8)
		poi_nodes[pz["id"]] = Vector3(p.x, 0, p.y)

func _prison() -> void:
	var c := PRISON
	var w := m(Color(0.55, 0.53, 0.5), 0.9)
	box(Vector3(c.x, 3.5, c.y - 35), Vector3(70, 7, 1.5), w)
	box(Vector3(c.x - 35, 3.5, c.y), Vector3(1.5, 7, 70), w)
	box(Vector3(c.x + 35, 3.5, c.y), Vector3(1.5, 7, 70), w)
	box(Vector3(c.x - 21, 3.5, c.y + 35), Vector3(28, 7, 1.5), w)
	box(Vector3(c.x + 21, 3.5, c.y + 35), Vector3(28, 7, 1.5), w)
	for dx in [-35.0, 35.0]:
		for dz in [-35.0, 35.0]:
			box(Vector3(c.x + dx, 6, c.y + dz), Vector3(4, 12, 4), w)
	_building(Vector3(c.x, 0, c.y - 18), Vector3(40, 10, 14), style(Color8(150, 146, 140), Color8(40, 44, 48), Color8(120, 116, 110)))
	plane(Vector3(c.x, 0.09, c.y), Vector2(68, 68), m(Color(0.45, 0.44, 0.42), 0.9))
	_sign("QAMOQXONA", Vector3(c.x, 8.5, c.y + 35.9), 0.0, Color(0.9, 0.9, 0.9))
	labels.append(["Qamoqxona", c])

func _light_mat(axis: String, colr: String, c: Color) -> StandardMaterial3D:
	var mt := StandardMaterial3D.new()
	mt.albedo_color = c.darkened(0.6)
	mt.emission_enabled = true
	mt.emission = c
	mt.emission_energy_multiplier = 0.0
	light_mats[axis + "_" + colr] = mt
	return mt

## Svetoforlar: hamma chorrahada bir xil fazada ishlaydi.
## X o'qi: 0-10 s yashil, 10-12 sariq, 12-24 qizil. Z o'qi aksincha.
func _traffic_lights() -> void:
	var pole_mm := MultiMesh.new()
	pole_mm.transform_format = MultiMesh.TRANSFORM_3D
	var pm := CylinderMesh.new()
	pm.top_radius = 0.1
	pm.bottom_radius = 0.12
	pm.height = 5.0
	pole_mm.mesh = pm
	var heads := []
	var lamps_by := {}
	for axis in ["x", "z"]:
		for colr in ["red", "yellow", "green"]:
			lamps_by[axis + "_" + colr] = []
	for c in intersections:
		# har burchakda bitta ustun, qarama-qarshi yo'nalishga qaragan
		var corners := [[Vector2(11.5, 11.5), "x", -1.0], [Vector2(-11.5, -11.5), "x", 1.0], [Vector2(-11.5, 11.5), "z", -1.0], [Vector2(11.5, -11.5), "z", 1.0]]
		for cr in corners:
			var p: Vector2 = c + cr[0]
			heads.append(Transform3D(Basis(), Vector3(p.x, 2.5, p.y)))
			var axis: String = cr[1]
			var face: float = cr[2]
			var off := Vector3(face * 0.25, 0, 0) if axis == "x" else Vector3(0, 0, face * 0.25)
			lamps_by[axis + "_red"].append(Vector3(p.x, 5.0, p.y) + off)
			lamps_by[axis + "_yellow"].append(Vector3(p.x, 4.55, p.y) + off)
			lamps_by[axis + "_green"].append(Vector3(p.x, 4.1, p.y) + off)
	pole_mm.instance_count = heads.size()
	for i in heads.size():
		pole_mm.set_instance_transform(i, heads[i])
	var pmi := MultiMeshInstance3D.new()
	pmi.multimesh = pole_mm
	pmi.material_override = m(Color(0.2, 0.22, 0.24), 0.5, 0.5)
	add_child(pmi)
	var box_mm := MultiMesh.new()
	box_mm.transform_format = MultiMesh.TRANSFORM_3D
	box_mm.mesh = _bm(Vector3(0.45, 1.5, 0.45))
	box_mm.instance_count = heads.size()
	for i in heads.size():
		box_mm.set_instance_transform(i, Transform3D(Basis(), heads[i].origin + Vector3(0, 2.05, 0)))
	var bmi := MultiMeshInstance3D.new()
	bmi.multimesh = box_mm
	bmi.material_override = m(Color(0.08, 0.08, 0.08), 0.6)
	add_child(bmi)
	var cols := {"red": Color(1, 0.1, 0.05), "yellow": Color(1, 0.75, 0.05), "green": Color(0.1, 1, 0.3)}
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	sm.radial_segments = 8
	sm.rings = 4
	for key in lamps_by.keys():
		var parts: PackedStringArray = key.split("_")
		var mt := _light_mat(parts[0], parts[1], cols[parts[1]])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = sm
		var arr: Array = lamps_by[key]
		mm.instance_count = arr.size()
		for i in arr.size():
			mm.set_instance_transform(i, Transform3D(Basis(), arr[i]))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mt
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

func _bm(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b

## "green", "yellow" yoki "red" (axis: "x" yoki "z")
func light_state(axis: String) -> String:
	var t := fmod(light_phase, 24.0)
	if axis == "z":
		t = fmod(t + 12.0, 24.0)
	if t < 10.0:
		return "green"
	if t < 12.0:
		return "yellow"
	return "red"

func _update_lights(delta: float) -> void:
	light_phase += delta
	for axis in ["x", "z"]:
		var st := light_state(axis)
		for colr in ["red", "yellow", "green"]:
			(light_mats[axis + "_" + colr] as StandardMaterial3D).emission_energy_multiplier = 5.0 if st == colr else 0.0

func _bus_stops() -> void:
	var glassm := m(Color(0.6, 0.75, 0.85), 0.1, 0.3)
	glassm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glassm.albedo_color.a = 0.35
	var roofm := m(Color(0.15, 0.45, 0.65), 0.5)
	for b in bus_stops:
		var along_x := absf(fmod(absf(b.y), 240.0) - 13.0) < 1.0 or absf(fmod(absf(b.y), 240.0) - 227.0) < 1.0
		var size := Vector3(6, 0.15, 2.2) if along_x else Vector3(2.2, 0.15, 6)
		box(Vector3(b.x, 2.7, b.y), size, roofm, false)
		var back := Vector3(0, 0, 1.0 * signf(b.y - roundf(b.y / 240.0) * 240.0)) if along_x else Vector3(signf(b.x - roundf(b.x / 240.0) * 240.0), 0, 0)
		box(Vector3(b.x, 1.35, b.y) + back, Vector3(6, 2.6, 0.08) if along_x else Vector3(0.08, 2.6, 6), glassm, false)
		box(Vector3(b.x, 0.5, b.y) + back * 0.6, Vector3(4, 0.12, 0.5) if along_x else Vector3(0.5, 0.12, 4), m(Color(0.5, 0.35, 0.2)), false)

func _metro() -> void:
	var blue := m(Color(0.1, 0.35, 0.8), 0.4)
	for mt in metro:
		var p: Vector2 = mt[1]
		cyl(Vector3(p.x, 2.0, p.y), 0.12, 0.12, 4.0, m(Color(0.3, 0.3, 0.32), 0.4, 0.6), null, 8)
		box(Vector3(p.x, 4.4, p.y), Vector3(1.2, 1.2, 1.2), blue, false)
		for r in [0.0, PI / 2.0, PI, -PI / 2.0]:
			var l := _sign("M", Vector3(p.x, 4.4, p.y) + Vector3(sin(r), 0, cos(r)) * 0.62, r, Color.WHITE, 90)
			l.outline_size = 0
		box(Vector3(p.x + 2.5, 0.6, p.y), Vector3(3, 1.2, 4), m(Color(0.55, 0.55, 0.58), 0.6), false)
