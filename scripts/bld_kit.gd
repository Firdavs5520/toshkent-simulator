extends RefCounted
## Modulli fasad to'plami: Blenderda noldan yasalgan deraza, balkon, podyezd, do'kon modullarini
## (tools/bldkit/kit.py -> assets/bldkit/<kit>.glb) OSM bino izining har qirrasi bo'ylab teradi.
##
## Har modul = bitta fasad oralig'i (BW) x bitta qavat (FH). Yaqin masofada (NEAR) modullar MultiMesh bo'lib
## chiziladi, uzoqda esa oddiy prizma devor (osm_city oyna teksturasi) qoladi.
## Fon oqimida ishlaydi: add_building() faqat ma'lumot yig'adi, emit() tugunlarni yaratadi (sahnaga qo'shmaydi).

const SeasonGLSL = preload("res://scripts/season_glsl.gd")
const Icicles = preload("res://scripts/icicles.gd")
const NEAR := 230.0           # modullar shu masofagacha ko'rinadi, undan nari prizma
const SMALL := 110.0          # konditsioner, antenna, quvur
const LO_D := 90.0            # shu masofadan nari modullarning yengil (_lo) varianti
const CELL := 64.0
const PAR_W := 0.35           # tom parapeti qalinligi, m
const PAR_H := 0.45           # tom parapeti balandligi, m
## tom rangi (bldkit_roof.gdshader da tekstura x gain x shu rang) va ulushi
const ROOF_PAL := [[Color(0.52, 0.52, 0.54), 0.24], [Color(0.7, 0.69, 0.67), 0.32], [Color(0.86, 0.85, 0.82), 0.18],
	[Color(1.0, 1.0, 1.0), 0.12], [Color(0.74, 0.65, 0.55), 0.14]]            # MultiMesh bo'laklari: ko'rinish masofasi va kesish bino guruhi bo'yicha ishlashi uchun
const KITS := ["p5", "p9", "b4", "m9", "mh"]   # mh = mahalla: darvoza, ustun, so'ri (tools/bldkit/mahalla.py)

var meshes := {}              # "p5/win_wood" -> Mesh
var dims := {}                # "p5" -> {BW, FH, PL, PAR}
var atlas_mat: ShaderMaterial
var glass_mat: ShaderMaterial
var sign_mat: ShaderMaterial
var lod_mats := {}            # kit -> ShaderMaterial
var roof_mat: ShaderMaterial
var shutter_mat: ShaderMaterial   # do'kon jalyuzisi: faqat kechasi (set_night)
var ok := false


## Hovlidagi tandirlar (plaza_life.gd tutun chiqaradi). Plitkalar oqimlarda quriladi, shuning uchun qulf bilan.
var tandirs := PackedVector2Array()
var tandir_mx := Mutex.new()

func load_kits() -> void:
	var alb := load("res://assets/bldkit/atlas_albedo.png") as Texture2D
	if alb == null:
		return
	atlas_mat = ShaderMaterial.new()
	var ash := Shader.new()
	ash.code = SeasonGLSL.inject((load("res://scripts/shaders/bldkit_atlas.gdshader") as Shader).code)
	atlas_mat.shader = ash
	atlas_mat.set_shader_parameter("albedo_tex", alb)
	atlas_mat.set_shader_parameter("normal_tex", load("res://assets/bldkit/atlas_normal.png"))
	atlas_mat.set_shader_parameter("orm_tex", load("res://assets/bldkit/atlas_orm.png"))
	roof_mat = ShaderMaterial.new()
	var rsh := Shader.new()
	rsh.code = SeasonGLSL.inject((load("res://scripts/shaders/bldkit_roof.gdshader") as Shader).code)
	roof_mat.shader = rsh
	roof_mat.set_shader_parameter("albedo_tex", load("res://assets/bldkit/roof_albedo.png"))
	roof_mat.set_shader_parameter("normal_tex", load("res://assets/bldkit/roof_normal.png"))
	roof_mat.next_pass = SeasonGLSL.snow_overlay()
	sign_mat = ShaderMaterial.new()
	sign_mat.shader = load("res://scripts/shaders/bldkit_sign.gdshader")
	sign_mat.set_shader_parameter("sign_tex", load("res://assets/bldkit/signs.png"))
	glass_mat = ShaderMaterial.new()
	glass_mat.shader = load("res://scripts/shaders/bldkit_glass.gdshader")
	shutter_mat = ShaderMaterial.new()
	shutter_mat.shader = load("res://scripts/shaders/bldkit_shutter.gdshader")
	for kit in KITS:
		var path := "res://assets/bldkit/%s.glb" % kit
		var ps := load(path) as PackedScene
		if ps == null:
			continue
		var d := {"BW": 3.2, "FH": 2.8, "PL": 0.9, "PAR": 0.5, "ENT": 16.5}
		var f := FileAccess.open(path.replace(".glb", ".txt"), FileAccess.READ)
		if f:
			var parts := f.get_line().split(" ")
			for i in range(0, parts.size() - 1, 2):
				d[parts[i]] = float(parts[i + 1])
		dims[kit] = d
		if not ResourceLoader.exists("res://assets/bldkit/%s_lod.png" % kit):
			_load_meshes(kit, ps)
			continue
		var lm := ShaderMaterial.new()
		lm.shader = load("res://scripts/shaders/bldkit_lod.gdshader")
		lm.set_shader_parameter("lod_tex", load("res://assets/bldkit/%s_lod.png" % kit))
		lm.set_shader_parameter("lod_data", load("res://assets/bldkit/%s_lodd.png" % kit))
		lm.set_shader_parameter("lod_nrm", load("res://assets/bldkit/%s_lodn.png" % kit))
		for k in ["BW", "FH", "PL", "PAR"]:
			lm.set_shader_parameter(k, d[k])
		var lf := FileAccess.open("res://assets/bldkit/%s_lod.txt" % kit, FileAccess.READ)
		while lf and not lf.eof_reached():
			var row := lf.get_line().split(" ")
			if row.size() >= 3:
				lm.set_shader_parameter("R" + row[0], float(row[1]))
				lm.set_shader_parameter("H" + row[0], float(row[2]))
		lod_mats[kit] = lm
		_load_meshes(kit, ps)
	# qishki sumalak muzlar (xarita oqimi, scripts/icicles.gd): uy tomi chetiga, qor bo'lmasa uzunligi 0
	var im := Icicles.mesh().duplicate() as ArrayMesh
	im.surface_set_material(0, Icicles.material())
	meshes["ice"] = im
	_roof_props()
	ok = not meshes.is_empty()


## Tom jihozlari (rx/*): oddiy shakllardan yasalgan, vertex rangli bitta material.
func _roof_props() -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.85
	mat.next_pass = SeasonGLSL.snow_overlay()
	var conc := Color(0.6, 0.58, 0.55); var brick := Color(0.55, 0.36, 0.27); var metal := Color(0.32, 0.32, 0.33)
	var zinc := Color(0.7, 0.71, 0.72)
	var bx := func(st: SurfaceTool, sz: Vector3, at: Vector3, c: Color, basis := Basis()) -> void:
		var bm := BoxMesh.new(); bm.size = sz
		st.set_color(c)
		var arr := bm.get_mesh_arrays()
		var cols := PackedColorArray(); cols.resize((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()); cols.fill(c)
		arr[Mesh.ARRAY_COLOR] = cols
		var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		st.append_from(am, 0, Transform3D(basis, at))
	var mk := func(parts: Callable) -> ArrayMesh:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		parts.call(st)
		var m := st.commit()
		m.surface_set_material(0, mat)
		return m
	# ventilyatsiya trubasi: g'isht ustun + beton qalpoq
	meshes["rx/vent"] = mk.call(func(st: SurfaceTool) -> void:
		bx.call(st, Vector3(1.0, 1.3, 0.6), Vector3(0, 0.65, 0), brick)
		bx.call(st, Vector3(1.2, 0.08, 0.8), Vector3(0, 1.52, 0), conc)
		bx.call(st, Vector3(0.12, 0.14, 0.12), Vector3(-0.35, 1.41, 0), conc)
		bx.call(st, Vector3(0.12, 0.14, 0.12), Vector3(0.35, 1.41, 0), conc))
	# eski TV antenna: ustun, 3 ko'ndalang va elementlar, tortqi
	meshes["rx/ant"] = mk.call(func(st: SurfaceTool) -> void:
		bx.call(st, Vector3(0.05, 3.2, 0.05), Vector3(0, 1.6, 0), metal)
		bx.call(st, Vector3(0.04, 0.04, 1.6), Vector3(0, 3.1, 0), metal)
		for k in 5:
			var z := -0.7 + k * 0.35
			bx.call(st, Vector3(1.1 - k * 0.12, 0.025, 0.025), Vector3(0, 3.1, z), metal)
		bx.call(st, Vector3(0.7, 0.025, 0.025), Vector3(0, 2.5, 0), metal)
		bx.call(st, Vector3(0.3, 0.06, 0.3), Vector3(0, 0.03, 0), conc))
	# sun'iy yo'ldosh likopchasi: qisqa ustun + qiya disk
	meshes["rx/dish"] = mk.call(func(st: SurfaceTool) -> void:
		bx.call(st, Vector3(0.06, 0.9, 0.06), Vector3(0, 0.45, 0), metal)
		var cm := CylinderMesh.new(); cm.top_radius = 0.42; cm.bottom_radius = 0.1; cm.height = 0.14; cm.radial_segments = 14
		var arr := cm.get_mesh_arrays()
		var cols := PackedColorArray(); cols.resize((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()); cols.fill(Color(0.88, 0.88, 0.86))
		arr[Mesh.ARRAY_COLOR] = cols
		var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		st.append_from(am, 0, Transform3D(Basis(Vector3.RIGHT, -1.0), Vector3(0, 0.95, 0.05)))
		bx.call(st, Vector3(0.3, 0.05, 0.3), Vector3(0, 0.025, 0), conc))
	# chiqish lyuki / shamollatish qutisi: rux tunuka qopqoqli
	meshes["rx/hatch"] = mk.call(func(st: SurfaceTool) -> void:
		bx.call(st, Vector3(1.0, 0.55, 1.0), Vector3(0, 0.275, 0), conc)
		bx.call(st, Vector3(1.15, 0.06, 1.15), Vector3(0, 0.58, 0), zinc))


func _load_meshes(kit: String, ps: PackedScene) -> void:
	var root := ps.instantiate()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (mi as MeshInstance3D).mesh
		if m == null:
			continue
		var am := m.duplicate() as Mesh
		for si in am.get_surface_count():
			# kit.py: 0-sirt = atlas, 1-sirt = oyna (bo'lsa)
			var sm := am.surface_get_material(si)
			var nm := sm.resource_name if sm else ""
			var is_glass := nm.begins_with("glass") or (nm == "" and si == 1)
			if nm.begins_with("atlas"):
				is_glass = false
			if String(mi.name) == "shutter":
				am.surface_set_material(si, shutter_mat)
			elif nm.begins_with("sign") or (nm == "" and si == 2):
				am.surface_set_material(si, sign_mat)
			else:
				am.surface_set_material(si, glass_mat if is_glass else atlas_mat)
		meshes["%s/%s" % [kit, mi.name]] = am
	root.free()



## Mahalla darvozasi (osm_city._tile_walls dan): a..b ochiq joy, ht devor balandligi, inn hovli ichiga qaragan
## normal. Darvoza tavaqalari (4 xil naqsh), ikki ustun va ba'zi hovlilarda darvoza ortida tok ostidagi so'ri.
## mh.glb bo'lmasa false qaytaradi (xarita o'z oddiy darvozasini quradi). obbs bo'sh = so'ri qo'yilmaydi.
func put_gate(batch: Batch, a: Vector2, b: Vector2, ht: float, col: Color, gate_col: Color, seed_v: int, inn: Vector2, obbs: Array, road_free := Callable(), on_carriage := Callable()) -> bool:
	if not meshes.has("mh/gate0"):
		return false
	var L := a.distance_to(b)
	if L < 1.5:
		return false
	var d := (b - a) / L
	var inw := inn.normalized()
	var z3 := Vector3(-d.y, 0, d.x)
	if z3.dot(Vector3(-inw.x, 0, -inw.y)) < 0.0:
		d = -d
		z3 = -z3
	var x3 := Vector3(d.x, 0, d.y)
	var mid := (a + b) * 0.5 + inw * 0.06
	var gw := L - 0.8
	var gh := ht + 0.15
	var v := h32(seed_v, 31) % 4
	# yog'och darvozalar: o'ymakor (gate4) va oddiy taxta (gate5); paxsa devorli eski hovlida ko'pincha yog'och
	var wr := hf(seed_v, 30)
	if paxsa_lot(seed_v):
		wr *= 0.32
	if meshes.has("mh/gate4") and wr < 0.1:
		v = 4
	elif meshes.has("mh/gate5") and wr < 0.24:
		v = 5
	elif meshes.has("mh/gate6") and hf(seed_v, 33) < 0.25:   # zarhal kovka naqshli yangi darvoza
		v = 6
	var gc := Color(gate_col.r, gate_col.g, gate_col.b, hf(seed_v, 32))
	# 335: ~15% darvozaning bir tavaqasi hovliga ochiq turadi (so'ri, tandir, gulzor ko'rinadi); to'y chodiri bor joyda emas
	var gkey := "mh/gate%d" % v
	if v < 4 and not obbs.is_empty() and hf(seed_v, 48) >= 0.03 and hf(seed_v, 49) < 0.15 and meshes.has(gkey + "_open"):
		gkey += "_open"
	batch.put(gkey, Transform3D(Basis(x3 * (gw / 2.2), Vector3.UP * (gh / 2.2), z3), Vector3(mid.x, 0, mid.y)), gc)
	# darvoza ayvoni (32): har ikkinchi-uchinchi darvoza ustida kichik tunuka soyabon, o'ymakor kronshteynlarda
	if meshes.has("mh/gcanopy") and hf(seed_v, 38) < 0.45:
		batch.put("mh/gcanopy", Transform3D(Basis(x3 * (gw / 2.2), Vector3.UP, z3), Vector3(mid.x, gh, mid.y)), Color(1, 1, 1, hf(seed_v, 39)))
	# ko'chadagi gaz quvuri darvoza ustidan U bo'lib o'tadi (devor quvuri bilan bir balandlikda)
	if meshes.has("mh/gasu") and hf(seed_v, 40) < 0.85:
		var gy := 2.2 * ht / 2.6
		var cm := (a + b) * 0.5
		batch.put("mh/gasu", Transform3D(Basis(x3 * (L / 3.0), Vector3.UP * (gh + 0.6 - gy), z3), Vector3(cm.x, gy, cm.y)), Color(1, 1, 1, 0))
	var pc := Color(col.r, col.g, col.b, 0.5)
	var pb := Basis(x3, Vector3.UP * ((ht + 0.35) / 2.6), z3)
	var posts := [(a + b) * 0.5 - Vector2(x3.x, x3.z) * (L * 0.5 - 0.2), (a + b) * 0.5 + Vector2(x3.x, x3.z) * (L * 0.5 - 0.2)]
	for e in posts:
		batch.put("mh/gpost", Transform3D(pb, Vector3(e.x, 0, e.y)), pc)
	# elektr hisoblagich qutisi darvoza ustunining ko'cha yuzida
	if meshes.has("mh/emeter") and hf(seed_v, 41) < 0.7:
		var ep: Vector2 = posts[h32(seed_v, 42) % 2]
		var eo := ep + Vector2(z3.x, z3.z) * 0.235
		if not on_carriage.is_valid() or not on_carriage.call(eo + Vector2(z3.x, z3.z) * 0.15):   # tor ko'chada quti qatnov qismiga chiqmasin
			batch.put("mh/emeter", Transform3D(Basis(x3, Vector3.UP, z3), Vector3(eo.x, 1.45, eo.y)), Color(1, 1, 1, 0))
	# to'y shamiyonasi (332): ~3% hovlida darvoza ortida 8x5 m chodir, tomi devordan oshib ko'rinadi
	var toy := false
	if not obbs.is_empty() and meshes.has("mh/shamiyona") and hf(seed_v, 48) < 0.03:
		var tc := mid + inw * 3.4
		var tx := Vector2(x3.x, x3.z)
		toy = true
		for u in [-4.3, -2.0, 0.0, 2.0, 4.3]:
			for w in [-2.6, 0.0, 2.6]:
				var tp: Vector2 = tc + tx * float(u) + inw * float(w)
				if _obb_hit(tp, obbs) or (road_free.is_valid() and not road_free.call(tp)):
					toy = false
		if toy:
			var tz := Vector3(-inw.x, 0, -inw.y)
			batch.put("mh/shamiyona", Transform3D(Basis(Vector3.UP.cross(tz), Vector3.UP, tz), Vector3(tc.x, 0, tc.y)), Color(1, 1, 1, 0))
	# hovli devori yonida: qishga o'tin/ko'mir, burchakda suv krani va chelak
	if not obbs.is_empty() and not toy:
		var in3 := Vector3(inw.x, 0, inw.y)
		var bx := Vector3.UP.cross(in3)
		var bx2 := Vector2(bx.x, bx.z)
		if hf(seed_v, 36) < 0.45 and meshes.has("mh/firewood"):
			var fp := mid + inw * 0.15 - bx2 * (L * 0.5 + 3.4)
			if not _obb_hit(fp + inw * 0.4 + bx2 * 1.0, obbs) and not _obb_hit(fp + inw * 0.4 + bx2 * 2.5, obbs):
				batch.put("mh/firewood", Transform3D(Basis(bx, Vector3.UP, in3), Vector3(fp.x, 0, fp.y)), Color(1, 1, 1, 0))
		if hf(seed_v, 37) < 0.5 and meshes.has("mh/tap"):
			var tp := mid + inw * 1.2 + bx2 * (L * 0.5 + 1.6)
			if not _obb_hit(tp, obbs):
				batch.put("mh/tap", Transform3D(Basis(bx, Vector3.UP, in3), Vector3(tp.x, 0, tp.y)), Color(1, 1, 1, 0))
	# hovli burchagida tandir yoki gulzor (darvozadan 2.5 m ichkarida, so'rining qarama-qarshi tomonida)
	if not obbs.is_empty() and not toy and meshes.has("mh/tandir"):
		var sd := 1.6 if hf(seed_v, 34) < 0.5 else -1.6
		var q := mid + inw * 2.6 + Vector2(x3.x, x3.z) * (sd + signf(sd) * 1.2)
		var pick := hf(seed_v, 47)
		var key := "mh/tandir" if pick < 0.3 else ("mh/gulzor" if pick < 0.65 else "")
		if key != "" and not _obb_hit(q, obbs) and not _obb_hit(q + inw * 1.0, obbs) and not _obb_hit(q - Vector2(x3.x, x3.z) * 1.6, obbs) and not _obb_hit(q + Vector2(x3.x, x3.z) * 1.6, obbs):
			batch.put(key, Transform3D(Basis(x3, Vector3.UP, z3), Vector3(q.x, 0, q.y)), Color(1, 1, 1, 0))
			if key == "mh/tandir":
				tandir_mx.lock()
				tandirs.append(q)
				tandir_mx.unlock()
	# so'ri: darvozadan 4 m ichkarida, bino ichiga tushmasa
	if not obbs.is_empty() and not toy and hf(seed_v, 33) < 0.5 and meshes.has("mh/suri"):
		var side := -1.6 if hf(seed_v, 34) < 0.5 else 1.6
		var c := mid + inw * 4.2 + Vector2(x3.x, x3.z) * side
		var ok_s := true
		for o in [Vector2(-2.0, -2.0), Vector2(2.0, -2.0), Vector2(-2.0, 2.0), Vector2(2.0, 2.0), Vector2.ZERO]:
			if _obb_hit(c + o, obbs):
				ok_s = false
				break
		if ok_s:
			var zf := -z3   # zinachasi darvoza tomonga emas, hovliga qaraydi
			batch.put("mh/suri", Transform3D(Basis(Vector3.UP.cross(zf), Vector3.UP, zf), Vector3(c.x, 0, c.y)), Color(1, 1, 1, hf(seed_v, 35)))
	return true


## Eski shahar hovli uylari (tools/bldkit/houses.py): model qaysi o'lchamga qurilgan (uzun tomon, chuqurlik).
## +z = ko'cha tomoni, -z = hovli (ayvon). Uzoqda "_lo" varianti (HOUSE_NEAR dan nari).
const HOUSE_DIMS := {"h0": Vector2(10.0, 8.0), "h1": Vector2(11.0, 8.0), "h2": Vector2(10.0, 8.0), "h3": Vector2(11.0, 8.0), "h4": Vector2(10.0, 8.0), "h5": Vector2(11.0, 8.0), "h6": Vector2(10.0, 8.0), "h7": Vector2(10.0, 8.0), "h8": Vector2(11.0, 8.0), "h9": Vector2(11.0, 8.0), "h10": Vector2(5.0, 3.6), "h11": Vector2(5.0, 3.6), "h12": Vector2(11.0, 8.0), "h13": Vector2(11.0, 8.0)}
## Uy turi -> tom chetining balandligi (houses.py YE): qishki muzlar shu chetga osiladi. Tekis tom, qurilish, ombor: yo'q.
const ICE_YE := {"h0": 3.45, "h1": 3.3, "h3": 6.3, "h4": 3.45, "h5": 3.3, "h6": 3.45, "h7": 3.45, "h9": 6.3, "h12": 3.65, "h13": 6.5}
const HOUSE_NEAR := 140.0
const HOUSE_LO := 260.0       # undan nari eng yengil "_far" quti (~40 uchburchak)
## Eski shahar devor bo'yoqlari: ohak oq, krem, och havorang, och yashil, och oxra.
const HOUSE_PAINT := [Color(1.0, 0.99, 0.96), Color(0.98, 0.93, 0.84), Color(0.86, 0.92, 0.98), Color(0.9, 0.96, 0.9),
	Color(1.0, 0.92, 0.76), Color(0.96, 0.95, 0.92), Color(0.78, 0.88, 0.97), Color(0.84, 0.95, 0.88),
	Color(0.95, 0.84, 0.62), Color(0.97, 0.97, 0.88), Color(1.0, 0.86, 0.7), Color(0.93, 0.9, 0.86)]

## Shu hovli (lot urug'i) devori suvalmagan eski paxsami (~14%).
static func paxsa_lot(lot: int) -> bool:
	return hf(lot, 51) < 0.14


## Ko'cha devori bo'lagi a..b (hovli devori, mh/wall*): balandlik ht, rang col (instance bo'yoq).
## street: devordan ko'cha tomonga birlik vektor (gaz quvuri, chang izi shu tomonda); ZERO = ichki devor.
## lot: shu hovli urug'i: devor turi (paxsa / pastki bo'yoq yo'li / tepa qoplama) butun hovli bo'yi bir xil.
func put_wall(batch: Batch, a: Vector2, b: Vector2, ht: float, col: Color, seed_v: int, street: Vector2, lot := -1) -> bool:
	if not meshes.has("mh/wall0"):
		return false
	var L := a.distance_to(b)
	if L < 0.2:
		return false
	var d := (b - a) / L
	var z3 := Vector3(-d.y, 0, d.x)
	var v := 3
	if street != Vector2.ZERO:
		if z3.dot(Vector3(street.x, 0, street.y)) < 0.0:
			z3 = -z3
			d = -d
		var ls := seed_v if lot < 0 else lot
		var r := hf(ls, 51)
		if r < 0.14 and meshes.has("mh/wall4"):
			v = 4
		elif r < 0.3 and meshes.has("mh/wall5"):
			v = 5
		elif r < 0.42 and meshes.has("mh/wall6"):
			v = 6
		elif r < 0.62 and meshes.has("mh/wall7"):   # yangi sariq g'isht devor
			v = 7
		elif r < 0.72 and meshes.has("mh/wall8"):   # arzon profnastil to'siq
			v = 8
		else:
			v = h32(ls, 50) % 3
	var mid := (a + b) * 0.5
	batch.set_cell(mid)
	var t := Transform3D(Basis(Vector3(d.x, 0, d.y) * ((L + 0.1) / 3.0), Vector3.UP * (ht / 2.6), z3), Vector3(mid.x, 0, mid.y))
	batch.put("mh/wall%d" % v, t, Color(col.r, col.g, col.b, hf(seed_v, 52)))
	# hovlidan oshib chiqqan tok yoki anor (har 5-6 bo'lakdan biri)
	if street != Vector2.ZERO and meshes.has("mh/wgreen0") and hf(seed_v, 53) < 0.18:
		batch.put("mh/wgreen%d" % (h32(seed_v, 54) % 2), t, Color(1, 1, 1, 0))
	return true


## Mahalla uyini OBB ga ([cx, cz, ang, L, W]) joylaydi. street: uy markazidan ko'chaga tomon (ayvon teskari tomonda).
## two = ikki qavatli. Model izga sig'masa (juda kichik yoki cho'ziq) false: xarita o'z prizmasini quradi.
func put_house(batch: Batch, obb: Array, street: Vector2, two: bool, seed_v: int) -> bool:
	if not meshes.has("mh/h0"):
		return false
	var L := float(obb[3]); var W := float(obb[4])
	var names := ["h0", "h1", "h2", "h4", "h5", "h6", "h0", "h1"]
	var nm: String = "h3" if two else names[h32(seed_v, 41) % names.size()]
	if two and meshes.has("mh/h9") and hf(seed_v, 46) < 0.3:   # boy hovli: oq ustunli ikki qavatli
		nm = "h9"
	# ko'chaga qaragan eski shahar uyi (qizil/kulrang sokol, oq panjarali katta derazalar, chuqur bo'g'ot)
	# faqat uy old devori ko'chaga yaqin bo'lsa (o'qdan 3.2 m gacha): orada hovli devori bo'lmaydi
	var a0 := float(obb[2])
	var gap := absf(street.dot(Vector2(-sin(a0), cos(a0)))) - float(obb[4]) * 0.5
	var along := absf(street.dot(Vector2(cos(a0), sin(a0))))   # yo'l uyning uzun tomoni ro'parasida bo'lsin, yonida emas
	if meshes.has("mh/h13") and street != Vector2.ZERO and gap > 0.5 and gap < 3.2 and along < float(obb[3]) * 0.4 and hf(seed_v, 48) < 0.7:
		nm = "h13" if two else "h12"
	# kam uchraydigan uylar: tashlandiq (~3%) va qurilayotgan (~4%)
	var rare := hf(seed_v, 45)
	if not two and rare < 0.03 and meshes.has("mh/h7"):
		nm = "h7"
	elif rare > 0.96 and meshes.has("mh/h8"):
		nm = "h8"
	var d: Vector2 = HOUSE_DIMS[nm]
	# hovlidagi kichik bino (3-7 m): omborxona / oshxona / garaj, uyning kichraytirilgani emas
	var small := not two and (L < d.x * 0.6 or W < d.y * 0.55) and meshes.has("mh/h10")
	if small:
		nm = "h11" if hf(seed_v, 47) < 0.4 else "h10"
		d = HOUSE_DIMS[nm]
	# uzun / chuqur iz (bir nechta yonma-yon uy bitta OSM binosi): bir xil uylar qatori, bitta uslub
	var nl := maxi(1, ceili(L / (d.x * 1.8)))
	if nm == "h12" or nm == "h13":   # ko'cha uyi cho'zilmasin (eshik/derazalar kattalashib ketardi): qator qilib bo'linadi
		nl = maxi(1, ceili(L / (d.x * 1.25)))
	var nw := maxi(1, ceili(W / (d.y * 1.6)))
	var sx := L / nl / d.x; var sz := W / nw / d.y
	if sx < 0.6 or sx > 1.8 or sz < 0.55 or sz > 1.6 or nl * nw > 6:
		return false
	var ang := float(obb[2])
	var x3 := Vector3(cos(ang), 0, sin(ang))
	var z3 := x3.cross(Vector3.UP)
	if Vector2(z3.x, z3.z).dot(street) < 0.0:
		x3 = -x3; z3 = -z3
	var sy := 0.95 + 0.1 * hf(seed_v, 42)
	var o2 := Vector2(float(obb[0]), float(obb[1]))
	var pc: Color = HOUSE_PAINT[h32(seed_v, 43) % HOUSE_PAINT.size()]
	batch.set_cell(o2)
	var own := is_nan(batch.lift)
	if own:
		var hx := Vector2(x3.x, x3.z) * L * 0.5; var hz := Vector2(z3.x, z3.z) * W * 0.5
		batch.begin(PackedVector2Array([o2 - hx - hz, o2 + hx - hz, o2 + hx + hz, o2 - hx + hz]))
	var ic := Color(pc.r, pc.g, pc.b, hf(seed_v, 44))
	var lift0 := batch.lift
	for i in nl:
		for j in nw:
			var off := x3 * (L * ((i + 0.5) / nl - 0.5)) + z3 * (W * ((j + 0.5) / nw - 0.5))
			if nl * nw > 1 and Terrain.on:   # qatordagi har uy o'z yeriga: butun iz eng past burchagida tepadagilari 0.7 m gacha botardi
				var c2 := o2 + Vector2(off.x, off.z)
				var hx2 := Vector2(x3.x, x3.z) * (L / nl * 0.5); var hz2 := Vector2(z3.x, z3.z) * (W / nw * 0.5)
				var bs := Batch.base_h(PackedVector2Array([c2 - hx2 - hz2, c2 + hx2 - hz2, c2 + hx2 + hz2, c2 - hx2 + hz2]))
				batch.lift = bs if is_nan(lift0) else maxf(lift0, bs)
			var t := Transform3D(Basis(x3 * sx, Vector3.UP * sy, z3 * sz), Vector3(o2.x, 0, o2.y) + off)
			batch.put("mh/" + nm, t, ic)
			if ICE_YE.has(nm):   # tom chetlari (ko'cha va hovli tomon) bo'ylab har metrga bir to'p muz
				var ye: float = (float(ICE_YE[nm]) - 0.12) * sy
				var lx := d.x * sx
				var n := maxi(1, roundi(lx))
				for side in [-1.0, 1.0]:
					if (side < 0.0 and j > 0) or (side > 0.0 and j < nw - 1):
						continue   # qator ichidagi umumiy chet: qo'shni uy ham shu yerga qo'yadi (ikki marta chizilib miltillardi)
					for k in n:
						var u := -lx * 0.5 + (float(k) + 0.5) * lx / n
						var po: Vector3 = t.origin + x3 * u + z3 * (side * d.y * sz * 0.5) + Vector3.UP * ye
						batch.put("ice", Transform3D(Basis(x3 * (lx / n), Vector3.UP, z3), po), Color.WHITE)
			var tf := t
			if two:
				tf.basis.y *= 1.83
			elif small:   # uzoq quti 10 x 8 m uy uchun: kichik binoga siqiladi
				tf.basis = Basis(x3 * (L / nl / 10.0), Vector3.UP * sy * 0.78, z3 * (W / nw / 8.0))
			# uzoq quti katta (256 m) bo'laklarda: shahar chetigacha kam chizish chaqiruvi
			batch._put("mh/hfar@F%d,%d" % [floori(o2.x / 256.0), floori(o2.y / 256.0)], tf, ic)
	batch.lift = lift0
	if own:
		batch.end()
	return true


var _og := {}
var _og_src: Array = []
const OG := 32.0
func _obb_hit(p: Vector2, obbs: Array) -> bool:
	if not is_same(_og_src, obbs):
		_og.clear()
		_og_src = obbs
		for o in obbs:
			var r := maxf(float(o[3]), float(o[4]))
			for gx in range(int(floor((float(o[0]) - r) / OG)), int(floor((float(o[0]) + r) / OG)) + 1):
				for gy in range(int(floor((float(o[1]) - r) / OG)), int(floor((float(o[1]) + r) / OG)) + 1):
					var key := Vector2i(gx, gy)
					if not _og.has(key):
						_og[key] = []
					_og[key].append(o)
	for o in _og.get(Vector2i(int(floor(p.x / OG)), int(floor(p.y / OG))), []):
		var dx := p.x - float(o[0])
		var dz := p.y - float(o[1])
		var ca := cos(float(o[2])); var sa := sin(float(o[2]))
		if absf(dx * ca + dz * sa) < float(o[3]) * 0.5 + 0.5 and absf(-dx * sa + dz * ca) < float(o[4]) * 0.5 + 0.5:   # obb: to'liq o'lchamlar
			return true
	return false

func set_night(nt: float) -> void:
	if atlas_mat:
		atlas_mat.set_shader_parameter("bounce", 0.09 * (1.0 - nt))
	if glass_mat:
		glass_mat.set_shader_parameter("night", nt)
	if shutter_mat:
		shutter_mat.set_shader_parameter("night", nt)
	if sign_mat:
		sign_mat.set_shader_parameter("night", nt)
		for k in lod_mats:
			lod_mats[k].set_shader_parameter("night", nt)


## Kechasi yonib turgan oynalar ulushi soatga qarab: 22 gacha ~55%, yarim tunda kamayadi, 2-4:30 da ~12%, saharda 30%.
static func lit_share(hr: float) -> float:
	var h := fposmod(hr - 12.0, 24.0)   # 0 = tush
	if h < 10.0:
		return 0.55
	if h < 14.0:
		return lerpf(0.55, 0.12, (h - 10.0) / 4.0)
	if h < 16.5:
		return 0.12
	return lerpf(0.12, 0.3, clampf((h - 16.5) / 1.5, 0.0, 1.0))

func set_hour(hr: float) -> void:
	var ls := lit_share(hr)
	if glass_mat:
		glass_mat.set_shader_parameter("lit_share", ls)
	for k in lod_mats:
		lod_mats[k].set_shader_parameter("lit_share", ls)
	if shutter_mat:   # do'konlar 21 gacha deyarli hammasi ochiq, 23 da chorak, tunda faqat 24/7 lar
		var h := fposmod(hr - 12.0, 24.0)
		shutter_mat.set_shader_parameter("open_share", 0.18 if h > 11.0 else lerpf(0.9, 0.18, clampf((h - 9.0) / 2.0, 0.0, 1.0)))


## Bir plitka uchun yig'uvchi.
class Batch:
	var xf := {}       # mesh kaliti -> Array[Transform3D]
	var cu := {}       # mesh kaliti -> Array[Color] (INSTANCE_CUSTOM)

	var lod := {}      # kit@bo'lak -> [tepalar, normal, UV (bay, balandlik), UV2 (paket), rang]: uzoq LOD prizma
	var cell := "0,0"  # joriy bino qaysi bo'lakda (set_cell)
	var roof := {}     # bo'lak -> [tepalar, UV]: tekis tom (o'z bitum teksturasi bilan)

	func roof_cap(poly: PackedVector2Array, y: float, seed_v := 0) -> void:
		var idx := Geometry2D.triangulate_polygon(poly)
		if idx.is_empty():
			return
		if not roof.has(cell):
			roof[cell] = [PackedVector3Array(), PackedVector2Array(), PackedColorArray(), PackedVector3Array()]
		var R: Array = roof[cell]
		var vs: PackedVector3Array = R[0]; var us: PackedVector2Array = R[1]
		var cs: PackedColorArray = R[2]; var ns: PackedVector3Array = R[3]
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_v * 7919 + 13
		var r := rng.randf()
		var rc: Color = ROOF_PAL[0][0]
		var acc := 0.0
		for e in ROOF_PAL:   # [rang, ulush]: har uyning tomi o'z rangida (bir xil to'q ko'k-kulrang dasturxon emas)
			acc += float(e[1])
			if r < acc:
				rc = e[0] as Color; break
		rc.a = 1.0
		var ly := _ly(poly[0].x, poly[0].y)
		for i in range(0, idx.size(), 3):
			var p0 := poly[idx[i]]; var p1 := poly[idx[i + 1]]; var p2 := poly[idx[i + 2]]
			var tri := [p0, p2, p1] if (p1 - p0).cross(p2 - p0) < 0.0 else [p0, p1, p2]   # yuqoriga qarasin
			for p in tri:
				vs.append(Vector3(p.x, y + _ly(p.x, p.y), p.y)); us.append(p / 4.0); cs.append(rc); ns.append(Vector3.UP)
		# parapet: tom chetida 0.45 m li och kulrang qirg'oq (tepadan qaraganda tom chegarasi ko'rinadi)
		var n := poly.size()
		var area := 0.0
		for i in n:
			area += poly[i].cross(poly[(i + 1) % n])
		var sg := 1.0 if area > 0.0 else -1.0
		var pc := Color(0.92, 0.9, 0.86, 0.0) * (0.85 + 0.15 * rng.randf())
		pc.a = 0.0
		var inn := PackedVector2Array()
		for i in n:
			var a0 := poly[(i - 1 + n) % n]; var a1 := poly[i]; var a2 := poly[(i + 1) % n]
			var n1 := (a1 - a0).normalized().orthogonal() * sg
			var n2 := (a2 - a1).normalized().orthogonal() * sg
			var m := (n1 + n2).normalized()
			var d := clampf(m.dot(n1), 0.35, 1.0)
			inn.append(a1 - m * PAR_W / d)   # orthogonal() o'ngga: sg bilan tashqariga, minus bilan ichkariga
		var h0 := y + ly; var h1 := h0 + PAR_H
		for i in n:
			var j := (i + 1) % n
			var o0 := poly[i]; var o1 := poly[j]; var i0 := inn[i]; var i1 := inn[j]
			var on := (o1 - o0).normalized().orthogonal() * sg
			var e3 := Vector3(on.x, 0, on.y)
			var L := o0.distance_to(o1) / 4.0
			# tashqi yuz, tepa qopqoq, ichki yuz
			_quad(vs, us, cs, ns, Vector3(o0.x, h0, o0.y), Vector3(o1.x, h0, o1.y), Vector3(o1.x, h1, o1.y), Vector3(o0.x, h1, o0.y), e3, L, pc)
			_quad(vs, us, cs, ns, Vector3(o0.x, h1, o0.y), Vector3(o1.x, h1, o1.y), Vector3(i1.x, h1, i1.y), Vector3(i0.x, h1, i0.y), Vector3.UP, L, pc * 1.08)
			_quad(vs, us, cs, ns, Vector3(i1.x, h0, i1.y), Vector3(i0.x, h0, i0.y), Vector3(i0.x, h1, i0.y), Vector3(i1.x, h1, i1.y), -e3, L, pc * 0.9)
		roof[cell] = [vs, us, cs, ns]
		# tom jihozlari: ventilyatsiya trubalari, eski TV antennalari, sun'iy yo'ldosh likopchalari, lyuklar
		var A := absf(area) / 2.0
		if A < 120.0:
			return
		var lo_p := poly[0]; var hi_p := poly[0]
		for q in poly:
			lo_p = Vector2(minf(lo_p.x, q.x), minf(lo_p.y, q.y)); hi_p = Vector2(maxf(hi_p.x, q.x), maxf(hi_p.y, q.y))
		var want := {"rx/vent": clampi(int(A / 70.0 * (0.6 + rng.randf())), 1, 16),
			"rx/ant": rng.randi_range(0, clampi(int(A / 160.0), 0, 6)),
			"rx/dish": rng.randi_range(0, clampi(int(A / 220.0), 0, 4)),
			"rx/hatch": rng.randi_range(0, 2)}
		for key in want:
			var got := 0
			for t in 40:
				if got >= int(want[key]):
					break
				var p := Vector2(rng.randf_range(lo_p.x, hi_p.x), rng.randf_range(lo_p.y, hi_p.y))
				if not _inside(poly, p, 1.3):
					continue
				var b := Basis(Vector3.UP, rng.randf() * TAU)
				if key == "rx/ant":
					b = b.scaled(Vector3.ONE * rng.randf_range(0.8, 1.25))
				put(key, Transform3D(b, Vector3(p.x, y + 0.02, p.y)), Color.WHITE)
				got += 1

	static func _inside(poly: PackedVector2Array, p: Vector2, r: float) -> bool:
		for o in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
			if not Geometry2D.is_point_in_polygon(p + o, poly):
				return false
		return true

	static func _quad(vs: PackedVector3Array, us: PackedVector2Array, cs: PackedColorArray, ns: PackedVector3Array,
			a: Vector3, b: Vector3, c: Vector3, d: Vector3, nrm: Vector3, L: float, col: Color) -> void:
		# a-b-c-d tashqariga (nrm) qarab soat strelkasiga teskari: Godot old yuzi CW, shuning uchun a, c, b
		var uv := [Vector2(0, 0), Vector2(L, 0), Vector2(L, 0.12), Vector2(0, 0.12)]
		var pts := [a, b, c, d]
		var flip := (b - a).cross(c - a).dot(nrm) > 0.0
		for k in ([0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]):
			vs.append(pts[k]); us.append(uv[k]); cs.append(col); ns.append(nrm)

	var lo := {}       # yengil varianti bor kalitlar (bld_kit.meshes dan)
	var sh := {}       # soya qutisi (_sh) bor kalitlar

	func set_cell(p: Vector2) -> void:
		cell = "%d,%d" % [floori(p.x / CELL), floori(p.y / CELL)]

	## Relyef: bino qismlari yer balandligiga ko'tariladi. begin(iz) dan end() gacha butun bino bitta
	## balandlikda (izning eng past burchagi, biroz chuqurroq): qavatlar bir tekis, hech bir burchak havoda
	## osilmaydi (avval hamma uy y = 0 da edi: qiyalikda bir tomoni ko'milib, boshqasi osilib turardi).
	## begin siz (devor, darvoza bo'laklari) har qism o'z nuqtasining yeri ustida.
	var lift := NAN
	func begin(poly: PackedVector2Array) -> void:
		lift = base_h(poly)
	func end() -> void:
		lift = NAN
	static func base_h(poly: PackedVector2Array) -> float:
		if not Terrain.on or poly.is_empty():
			return 0.0
		var m := INF
		var hi := -INF
		for q in poly:
			m = minf(m, Terrain.h(q.x, q.y))
			hi = maxf(hi, Terrain.h(q.x, q.y))
		var c := Vector2.ZERO
		for q in poly:
			c += q
		c /= float(poly.size())
		m = minf(m, Terrain.h(c.x, c.y))
		hi = maxf(hi, Terrain.h(c.x, c.y))
		m = maxf(m, hi - 1.0)   # osm_city.SLOPE_BURY: tepa tomon ko'pi 1 m ko'miladi, pastini sokol yopadi
		return m - 0.25   # yer 16 m kataklarda chiziqli egiladi va TERR_SAG bilan pastroq: poydevor ichkarida
	func _ly(x: float, z: float) -> float:
		if not is_nan(lift):
			return lift
		return Terrain.h(x, z) - 0.1 if Terrain.on else 0.0

	func lod_quad(kit_in: String, a: Vector2, b: Vector2, out: Vector2, y1: float, u1: float, pk: Vector2, col: Color) -> void:
		var kit := kit_in + "@" + cell
		if not lod.has(kit):
			lod[kit] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedVector2Array(), PackedColorArray()]
		var L: Array = lod[kit]
		var N := Vector3(out.x, 0, out.y)
		var ly := _ly(a.x, a.y)
		var A0 := Vector3(a.x, ly, a.y); var B0 := Vector3(b.x, ly, b.y)
		var A1 := Vector3(a.x, y1 + ly, a.y); var B1 := Vector3(b.x, y1 + ly, b.y)
		var vs: PackedVector3Array = L[0]; var ns: PackedVector3Array = L[1]
		var us: PackedVector2Array = L[2]; var u2: PackedVector2Array = L[3]; var cs: PackedColorArray = L[4]
		for q in [[A0, Vector2(0, 0)], [B1, Vector2(u1, y1)], [B0, Vector2(u1, 0)], [A0, Vector2(0, 0)], [A1, Vector2(0, y1)], [B1, Vector2(u1, y1)]]:
			vs.append(q[0]); ns.append(N); us.append(q[1]); u2.append(pk); cs.append(col)
		lod[kit] = [vs, ns, us, u2, cs]

	func put(key_in: String, t: Transform3D, c: Color) -> void:
		if lo.has(key_in):
			_put(key_in + "_lo@" + cell, t, c)
		if sh.has(key_in):
			_put(key_in + "_sh@" + cell, t, c)
		_put(key_in + "@" + cell, t, c)

	func _put(key: String, t: Transform3D, c: Color) -> void:
		t.origin.y += _ly(t.origin.x, t.origin.z)
		if not xf.has(key):
			xf[key] = []
			cu[key] = []
		xf[key].append(t)
		cu[key].append(c)


## Yangi yig'uvchi (qaysi modullarning yengil varianti borligini biladi).
func new_batch() -> Batch:
	var b := Batch.new()
	for k in meshes:
		if k.ends_with("_lo"):
			b.lo[k.trim_suffix("_lo")] = true
		elif k.ends_with("_sh"):
			b.sh[k.trim_suffix("_sh")] = true
	return b


## 32-bit butun hash: bldkit_lod.gdshader dagi h32 bilan bit-ma-bit bir xil (uzoq LOD xuddi shu derazalarni tanlaydi).
static func h32(a: int, b: int = 0, c: int = 0) -> int:
	var x := ((a * 73856093) ^ (b * 19349663) ^ (c * 83492791)) & 0xffffffff
	x = ((x ^ (x >> 13)) * 1274126177) & 0xffffffff
	x = x ^ (x >> 16)
	return x & 0x7fffffff


static func hf(a: int, b: int = 0, c: int = 0) -> float:
	return float(h32(a, b, c) % 100000) / 100000.0


## Panel uy fasadi. poly: izi (dunyo XZ), lv: qavatlar, seed_v: bino urug'i, tint: panel rangi.
## road_side: tashqi normal bo'yicha yo'lga qaragan qirralar uchun funksiya (Callable(Vector2 nuqta, Vector2 normal) -> float masofa).
## Qaytaradi: haqiqiy balandlik (parapet tepasi), tom balandligi.
func add_panel(batch: Batch, kit: String, poly_in: PackedVector2Array, lv: int, seed_v: int, tint_in: Color, road_dist: Callable, aband := false) -> Vector2:
	aband = aband and meshes.has(kit + "/win_aband_broken")
	var tint := tint_in * (0.8 if aband else 1.0)   # tashlandiq (360): xira, changli
	seed_v = seed_v & 0xffffff
	var D: Dictionary = dims[kit]
	var BW: float = D["BW"]; var FH: float = D["FH"]; var PL: float = D["PL"]; var PAR: float = D["PAR"]
	var poly := poly_in
	var n := poly.size()
	var area := 0.0
	for i in n:
		area += poly[i].x * poly[(i + 1) % n].y - poly[(i + 1) % n].x * poly[i].y
	var cen := Vector2.ZERO
	for q in poly:
		cen += q
	batch.set_cell(cen / maxf(1.0, float(n)))
	if area > 0.0:      # modul +Z = (-d.y, d.x) tashqariga qarashi uchun
		poly = poly.duplicate()
		poly.reverse()
	var top := PL + lv * FH
	# qirralar: uzunlik va yo'lga masofa
	var edges: Array = []
	var longest := 0.0
	for i in n:
		var a := poly[i]
		var b := poly[(i + 1) % n]
		var L := a.distance_to(b)
		if L < 0.3:
			continue
		var d := (b - a) / L
		var out := Vector2(-d.y, d.x)
		var mid := (a + b) * 0.5
		edges.append({"a": a, "d": d, "out": out, "L": L, "rd": float(road_dist.call(mid + out * 1.0, out)), "i": i})
		longest = maxf(longest, L)
	if edges.is_empty():
		return Vector2(top + PAR, top)
	# podyezd tomoni: uzun qirralar ichida yo'ldan eng uzog'i (hovli tomoni)
	var ent_e := -1
	var best := -INF
	var road_e := -1
	var road_best := INF
	for ei in edges.size():
		var e: Dictionary = edges[ei]
		if e["L"] < longest * 0.7:
			continue
		if e["rd"] > best:
			best = e["rd"]; ent_e = ei
		if e["rd"] < road_best:
			road_best = e["rd"]; road_e = ei
	var shops_ok: bool = not aband and road_e >= 0 and road_e != ent_e and road_best < 28.0 and hf(seed_v, 11) < 0.55
	var stride := 2 + h32(seed_v, 3) % 2
	var phase := h32(seed_v, 4) % stride
	var orn := hf(seed_v, 5) < 0.4 and not (lv >= 4 and hf(seed_v, 14) < 0.7)
	var gf_bars := hf(seed_v, 6)
	var modern := kit == "m9"   # yangi majmua: deraza turi va balkon ustun bo'yicha bir xil (vertikal chiziqlar)
	# yon devor kafel bilan qoplangan (firuza yoki oq + qizil chiziq), ustida qavatma-qavat mozaika tasma: real 70-80-yillar uylari
	var tw := hf(seed_v, 16)
	var tile := (0 if tw < 0.2 else (1 if tw < 0.34 else -1)) if (kit == "p5" or kit == "p9") and lv >= 4 and not aband else -1
	for ei in edges.size():
		var e: Dictionary = edges[ei]
		var L: float = e["L"]
		var d: Vector2 = e["d"]
		var out: Vector2 = e["out"]
		var a: Vector2 = e["a"]
		var cnt := maxi(1, roundi(L / BW))
		var sx := L / (cnt * BW)
		var blank_edge := L < longest * 0.45 or sx < 0.72 or sx > 1.35
		var basis := Basis(Vector3(d.x, 0, d.y) * sx, Vector3.UP, Vector3(out.x, 0, out.y))
		var ents := {}
		if ei == ent_e and not blank_edge:
			var nent := maxi(1, roundi(L / float(D.get("ENT", 16.5))))
			for k in nent:
				ents[clampi(int((float(k) + 0.5) * cnt / nent), 0, cnt - 1)] = true
		var is_road: bool = shops_ok and ei == road_e
		var nobalc: bool = e["rd"] < 6.0 and L < longest * 0.6
		# uzoq LOD: shu qirraning prizma devori, UV2 da shader uchun bino qoidalari
		var flags := (1 if blank_edge else 0) | (2 if ei == ent_e and not blank_edge else 0) | (4 if is_road else 0) | (8 if nobalc else 0) | (24 if aband else 0)
		var nent_l := maxi(1, roundi(L / float(D.get("ENT", 16.5))))
		var lt: Color = tint if not (blank_edge and tile >= 0) else (TILE_LOD[tile] as Color)   # uzoqdan ham kafel rangi
		batch.lod_quad(kit, a, a + d * L, out, top + PAR + 0.04, float(cnt),
			Vector2(float(cnt + 1024 * lv + 65536 * nent_l), float(flags + 32 * int(e["i"]))),
			Color(lt.r, lt.g, lt.b, float(seed_v) / 16777216.0))
		for c in cnt:
			var u := (float(c) + 0.5) * BW * sx
			var p := a + d * u
			var col_key := h32(seed_v, e["i"], c)
			var two := not blank_edge and hf(col_key, 1) < 0.3
			var balc_col := not blank_edge and not ents.has(c) and (c + phase) % stride == 0 and c > 0 and c < cnt - 1
			if blank_edge or nobalc or aband:
				balc_col = false
			for f in lv:
				var y := 0.0 if f == 0 else PL + f * FH
				var t := Transform3D(basis, Vector3(p.x, y, p.y))
				var r := h32(col_key, f, 7)
				var cust := Color(tint.r, tint.g, tint.b, hf(r, 2))
				var key := ""
				var style := _win_style(hf(col_key if modern else r, 3))
				if blank_edge:
					if tile >= 0:
						key = "blank_tile%d%s" % [tile, "_gf" if f == 0 else ""]
					else:
						key = ("blank_gf" if f == 0 else ("blank_orn" if orn and f >= 1 and f < lv - 1 and (c % 2 == 0) else "blank"))
				elif ents.has(c):
					key = "entrance" if f == 0 else "stair"
				elif aband:   # bo'sh uy: singan yoki taxta qoqilgan derazalar
					key = "win_aband_%s%s" % ["board" if hf(r, 3) < (0.7 if f == 0 else 0.35) else "broken", "_gf" if f == 0 else ""]
				elif f == 0:
					if is_road and c > 0 and c < cnt - 1 and hf(col_key, 9) < 0.7:
						key = "shop%d" % (h32(col_key, 10) % 3)
						if meshes.has(kit + "/shutter"):
							batch.put(kit + "/shutter", t, Color(1, 1, 1, hf(col_key, 12)))
					else:
						var bars := hf(r, 4) < gf_bars
						if two:
							key = "win_wood_two_gf_bars"
						else:
							key = "win_%s_gf%s" % [style, "_bars" if bars else ""]
				elif balc_col:
					var bk := hf(h32(col_key, 0 if modern else f, 21), 1)
					# Toshkentda balkonlarning ko'pi egalari tomonidan oynalangan: alyumin, oq plastik (ba'zan tagi rangli list), yog'och
					var kind := "open" if bk < 0.14 else ("alu" if bk < 0.42 else ("diy" if bk < 0.6 else ("pvc" if bk < 0.82 else "pvct")))
					if not meshes.has(kit + "/balc_" + kind):
						kind = "alu" if kind.begins_with("pvc") else kind
					key = "balc_%s%s" % [kind, "_top" if f == lv - 1 and kind != "open" else ""]
					# ochiq balkonlarning yarmida kir yoyilgan
					if kind == "open" and hf(r, 8) < 0.55:
						batch.put(kit + "/wash%d" % (h32(r, 22) % 3), t, cust)
					# oynali balkon parapetiga osilgan konditsioner
					elif kind != "open" and (kit == "p5" or kit == "p9") and hf(r, 7) < 0.4:
						var bax := Vector3(d.x, 0, d.y)
						var bsd := -1.0 if hf(r, 6) < 0.5 else 1.0
						var bo := Vector3(out.x, 0, out.y) * (1.05 if kit == "p5" else 0.0)
						batch.put(kit + "/ac", Transform3D(Basis(bax, Vector3.UP, Vector3(out.x, 0, out.y)), t.origin + bax * bsd * 0.55 + bo + Vector3.UP * 0.3), cust)
				elif two:
					key = "win_%s_two" % ("pvc" if style == "pvc" else "wood")
				else:
					key = "win_%s" % style
				batch.put(kit + "/" + key, t, cust)
				# konditsioner / antenna: deraza yonida, ba'zi xonadonlarda
				if not blank_edge and not ents.has(c) and f >= 1 and not balc_col and not aband:
					var q := hf(r, 5)
					if q < (0.2 if modern else 0.5):
						var side := -1.0 if hf(r, 6) < 0.5 else 1.0
						var ax := Vector3(d.x, 0, d.y)
						# yarmi deraza yonida, qolgani deraza tagida
						var at := t.origin + ax * side * (BW * sx * 0.5 - 0.55) + Vector3.UP * 0.35
						if hf(r, 7) < 0.4:
							at = t.origin + ax * side * 0.25 + Vector3.UP * 0.12
						batch.put(kit + "/ac", Transform3D(Basis(ax, Vector3.UP, Vector3(out.x, 0, out.y)), at), cust)
					elif q < 0.58 and not two:
						# deraza tagidagi kir ipi (temir qavslarda)
						batch.put(kit + "/winwash%d" % (h32(r, 23) % 3), t, cust)
					elif q > 0.87:
						var ax2 := Vector3(d.x, 0, d.y)
						batch.put(kit + "/dish", Transform3D(Basis(ax2, Vector3.UP, Vector3(out.x, 0, out.y)), t.origin + ax2 * 1.1 + Vector3.UP * 2.2), cust)
			# parapet
			batch.put(kit + "/parapet", Transform3D(basis, Vector3(p.x, top, p.y)), Color(tint.r, tint.g, tint.b, 0.5))
		# yon devordagi katta mozaika panno (girih, ikat, paxta, quyosh): ko'p Toshkent uylarida bor
		if blank_edge and tile >= 0 and L >= 2.0 * BW:
			var pm2 := a + d * (L * 0.5)
			var bs := Basis(Vector3(d.x, 0, d.y), Vector3.UP, Vector3(out.x, 0, out.y))
			for f in range(1, lv):
				batch.put(kit + "/mstrip%d" % (1 - tile), Transform3D(bs, Vector3(pm2.x, PL + f * FH, pm2.y)), Color.WHITE)
		elif blank_edge and lv >= 4 and L >= 3.0 * BW - 0.2 and hf(seed_v, 14) < 0.7:
			var mi := h32(seed_v, 15) % 4
			var f0 := (lv - 4) if lv > 6 else maxi(1, (lv - 3) / 2)
			var pm := a + d * (L * 0.5)
			batch.put(kit + "/mos%d" % mi, Transform3D(Basis(Vector3(d.x, 0, d.y), Vector3.UP, Vector3(out.x, 0, out.y)),
				Vector3(pm.x, PL + f0 * FH + 0.25, pm.y)), Color.WHITE)
		# tarnov quvuri qirra boshida
		if L > 9.0:
			var pp := a + d * 0.35
			var bp := Basis(Vector3(d.x, 0, d.y), Vector3.UP, Vector3(out.x, 0, out.y))
			for f in range(1, lv):
				batch.put(kit + "/pipe", Transform3D(bp, Vector3(pp.x, PL + f * FH, pp.y)), Color.WHITE)
	return Vector2(top + PAR, top)


const TILE_LOD := [Color(0.7, 0.86, 0.84), Color(1.0, 0.97, 0.93)]


static func _win_style(x: float) -> String:
	if x < 0.38:
		return "wood"
	if x < 0.52:
		return "wood_brown"
	return "pvc"


## Quti (~3x3 m) butunlay tom ustidami: markazi va 4 burchagi izning ichida.
static func _on_roof(poly: PackedVector2Array, p: Vector2, ax: Vector2) -> bool:
	var n := Vector2(-ax.y, ax.x)
	for o in [Vector2.ZERO, (ax + n) * 1.6, (ax - n) * 1.6, (-ax + n) * 1.6, (-ax - n) * 1.6]:
		if not Geometry2D.is_point_in_polygon(p + o, poly):
			return false
	return true


## Tomdagi lift/zinapoya qutilari (podyezd soni bo'yicha).
## poly: binoning izi; L/U shaklli va hovlili binolarda OBB o'qi hovli ustidan o'tadi, quti havoda qolmasin.
func add_roof(batch: Batch, kit: String, obb: Array, roof_y: float, seed_v: int, poly := PackedVector2Array()) -> void:
	var L := float(obb[3])
	var ENT := float((dims[kit] as Dictionary).get("ENT", 16.5))
	var ang := float(obb[2])
	var ax := Vector2(cos(ang), sin(ang))
	var c := Vector2(float(obb[0]), float(obb[1]))
	var nent := maxi(1, roundi(L / ENT))
	var b := Basis(Vector3.UP, -ang + (PI if seed_v % 2 == 0 else 0.0))
	for k in nent:
		var u := -L / 2.0 + (float(k) + 0.5) * L / nent
		var p := c + ax * u
		if not poly.is_empty() and not _on_roof(poly, p, ax):
			continue
		batch.put(kit + "/roofbox", Transform3D(b, Vector3(p.x, roof_y, p.y)), Color(0.9, 0.89, 0.86, 0.5))


## Yig'ilgan modullardan MultiMeshInstance3D tugunlari va uzoq LOD prizmasi.
func emit(batch: Batch, node: Node3D, far_end: float) -> void:
	for kc in batch.lod:
		var kit: String = kc.get_slice("@", 0)
		var L: Array = batch.lod[kc]
		var arrs := []
		arrs.resize(Mesh.ARRAY_MAX)
		arrs[Mesh.ARRAY_VERTEX] = L[0]
		arrs[Mesh.ARRAY_NORMAL] = L[1]
		arrs[Mesh.ARRAY_TEX_UV] = L[2]
		arrs[Mesh.ARRAY_TEX_UV2] = L[3]
		arrs[Mesh.ARRAY_COLOR] = L[4]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
		am.surface_set_material(0, lod_mats[kit])
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.visibility_range_begin = NEAR - 10.0
		mi.visibility_range_begin_margin = 10.0
		mi.visibility_range_end = far_end
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		mi.name = "kit_lod_" + kit
		node.add_child(mi)
		# yaqinda devor soyasini shu prizma tashlaydi (modullar derazalari soya tashlamaydi)
		var sh := MeshInstance3D.new()
		sh.mesh = am
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		sh.visibility_range_end = NEAR
		sh.name = "kit_shadow_" + kit
		node.add_child(sh)
	for cell in batch.roof:
		var R: Array = batch.roof[cell]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var vs: PackedVector3Array = R[0]; var us: PackedVector2Array = R[1]
		var cs: PackedColorArray = R[2]; var ns: PackedVector3Array = R[3]
		for i in vs.size():
			st.set_normal(ns[i])
			st.set_color(cs[i])
			st.set_uv(us[i])
			st.add_vertex(vs[i])
		st.generate_tangents()
		var rm := MeshInstance3D.new()
		rm.mesh = st.commit()
		rm.material_override = roof_mat
		rm.visibility_range_end = far_end
		rm.name = "kit_roof_" + cell.replace(",", "_")
		node.add_child(rm)
	for kc in batch.xf:
		var key: String = kc.get_slice("@", 0)
		var mesh: Mesh = meshes.get(key)
		if mesh == null:
			continue
		var xs: Array = batch.xf[kc]
		var cs: Array = batch.cu[kc]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true     # GL compat: rangsiz MultiMesh da shader COLOR = 0 bo'ladi (atlas uylari qop-qora chiqardi)
		mm.mesh = mesh
		mm.instance_count = xs.size()
		for i in xs.size():
			mm.set_instance_color(i, Color.WHITE)
			mm.set_instance_transform(i, xs[i])
			mm.set_instance_custom_data(i, cs[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		var small: bool = key.ends_with("/ac") or key.ends_with("/dish") or key.ends_with("/pipe") or key.contains("wash")
		var is_lo := key.ends_with("_lo")
		var full_lo := batch.lo.has(key)    # yengil varianti bor to'liq modul: faqat LO_D gacha
		mmi.visibility_range_end = SMALL if small else (LO_D if full_lo else NEAR)
		if key == "ice":
			mmi.visibility_range_end = 120.0
		if key.begins_with("rx/"):   # tom jihozlari: samolyot/dron balandligidan ham ko'rinsin
			mmi.visibility_range_end = NEAR
		if key.contains("/mos"):
			mmi.visibility_range_end = far_end * 0.6
		if key.begins_with("mh/"):
			mmi.visibility_range_end = 150.0 if (key.contains("suri") or key.contains("firewood") or key.contains("tap")) else 260.0
			if key == "mh/gulzor":   # 1.9k uchburchakli mayda gullar: 90 m dan nari ko'rinmaydi
				mmi.visibility_range_end = 90.0
		mmi.visibility_range_end_margin = 10.0
		if is_lo:
			mmi.visibility_range_begin = LO_D
			mmi.visibility_range_begin_margin = 10.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		# soyani faqat _sh qutilari tashlaydi (balkon, podyezd, do'kon, tomdagi quti); devor soyasi LOD prizmadan
		if key.begins_with("mh/gate") or key.begins_with("mh/gpost") or key.begins_with("mh/gcanopy"):
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		elif key.ends_with("_sh"):
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			mmi.visibility_range_end = NEAR
		elif key.begins_with("rx/vent") or key.begins_with("rx/hatch"):
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		else:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if key.begins_with("mh/h"):   # hovli uylari: to'liq -> HOUSE_NEAR -> yengil -> HOUSE_LO -> quti
			var is_far := key == "mh/hfar"
			mmi.visibility_range_begin = HOUSE_LO if is_far else (HOUSE_NEAR if is_lo else 0.0)
			mmi.visibility_range_end = far_end if is_far else (HOUSE_LO if is_lo else HOUSE_NEAR)
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if not (is_far or is_lo) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.name = "kit_" + kc.replace("/", "_").replace("@", "_").replace(",", "_")
		node.add_child(mmi)
