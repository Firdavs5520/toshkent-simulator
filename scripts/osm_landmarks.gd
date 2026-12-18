## Toshkentning mashhur binolari: haqiqiy OSM izi (o'rni, burchagi, o'lchami) ustida qo'lda chizilgan
## ko'rinish. Minor masjidi, Hazrati Imom, Ko'kaldosh madrasasi, Navoiy teatri, Ezgulik ravog'i,
## Hilton (Toshkent Siti), Xalqlar do'stligi saroyi, Bunyodkor stadioni.
## osm_city.build() ichida, plitkalardan OLDIN chaqiriladi: OSM dagi oddiy quti binolar yashiriladi.
extends RefCounted

## [kalit, lat, lon, nomi xaritada]
const LIST := [
	["minor", 41.33542, 69.27515, "Minor masjidi"],
	["hazrati_imom", 41.33747, 69.24121, "Hazrati Imom majmuasi"],
	["kokaldosh", 41.32335, 69.23628, "Ko'kaldosh madrasasi"],
	["navoi", 41.30927, 69.27130, "Alisher Navoiy teatri"],
	["ezgulik", 41.31578, 69.26905, "Ezgulik ravog'i"],
	["hilton", 41.31401, 69.24907, "Hilton (Toshkent Siti)"],
	["dostlik", 41.30831, 69.24129, "Xalqlar do'stligi saroyi"],
	["bunyodkor", 41.27984, 69.21260, "Bunyodkor stadioni"],
	["taxtapul", 41.33824, 69.25758, "Taxtapul darvozasi"],
	["hovendi", 41.32288, 69.25897, "Shayx Xovendi at-Tahur maqbarasi"],
	["kaldirgochbiy", 41.32322, 69.25892, "Qaldirg'ochbiy maqbarasi"],
	["yunusxon", 41.32309, 69.25739, "Yunusxon maqbarasi"],
	["barakxon", 41.33693, 69.23892, "Baroqxon madrasasi"],
	["muyi_muborak", 41.33706, 69.24032, "Mo'yi Muborak madrasasi"],
	["tilla_shayx", 41.33676, 69.23990, "Tilla Shayx masjidi"],
	["kaffol_shoshiy", 41.33818, 69.23808, "Qaffol Shoshiy maqbarasi"],
	["islom_markazi", 41.33523, 69.24036, "Islom sivilizatsiyasi markazi"],
	["muftiyat", 41.33800, 69.24240, "O'zbekiston musulmonlari idorasi"],
	["juma", 41.323653, 69.237311, "Juma masjidi (Xoja Ahror Valiy)"],
	["sohil", 41.33986, 69.25428, "Rivier savdo markazi"],
	["nest", 41.31207, 69.25195, "Nest One"],
	["chorsu", 41.32650, 69.23430, ""],
	["amir_temur", 41.31110, 69.27970, ""],
]
## Maydon/bog' ichidagi modellar: atrofiga maysa va yo'lak qo'yilmaydi (bozor va xiyobon o'zi bor), yozuv ham.
const NO_APPROACH := ["chorsu", "amir_temur"]

const DATA_PATH := "res://assets/city/landmarks.city"
const SeasonGLSL := preload("res://scripts/season_glsl.gd")

var city
var _body: StaticBody3D      # har bino o'z jismida (umumiy static_body kattalashmasin)
var obbs := {}          # kalit -> OBB (map_tour kadrlari uchun)
var mats := {}
var meshes := {}       # material kaliti -> _Mesh
var stats := {}
var plaza_tops: Array = []   # landmark maydon (plaza*) MeshInstance lari: plaza_top() uchun


## p nuqtasi landmark maydoni ustida bo'lsa uning sirti (dunyo y), aks holda NAN. Kaptarlar va boshqa
## yer ustidagi mayda narsalar uchun (maydon relyefdan ko'tarilgan, to'qnashuv jismi yo'q).
func plaza_top(p: Vector2) -> float:
	for pm in plaza_tops:
		if not is_instance_valid(pm) or not (pm as Node3D).is_inside_tree():
			continue
		var mi := pm as MeshInstance3D
		var l := mi.global_transform.affine_inverse() * Vector3(p.x, 0.0, p.y)
		var bb := mi.get_aabb()
		if l.x < bb.position.x or l.x > bb.end.x or l.z < bb.position.z or l.z > bb.end.z:
			continue
		# AABB tepasi emas (zinapoya/devor bo'lishi mumkin): mesh uchburchaklariga yuqoridan nur
		if not _plaza_tri.has(mi):
			_plaza_tri[mi] = mi.mesh.generate_triangle_mesh()
		var tm: TriangleMesh = _plaza_tri[mi]
		if tm == null:
			continue
		var r := tm.intersect_ray(Vector3(l.x, bb.end.y + 1.0, l.z), Vector3.DOWN)
		if not r.is_empty():
			return (mi.global_transform * (r["position"] as Vector3)).y
	return NAN
var _plaza_tri := {}


func build(c) -> void:
	city = c
	_materials()
	var t0 := Time.get_ticks_msec()
	_OsmGrass.clears.clear()     # a rebuilt city must not stack old clears
	var made := 0
	var js = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	var data: Dictionary = js.get("landmarks", {}) if js is Dictionary else {}
	for it in LIST:
		var key := String(it[0])
		if not data.has(key):
			continue
		var poly := PackedVector2Array()
		for q in data[key]["pts"]:
			poly.append(Vector2(float(q[0]), float(q[1])))
		if poly.size() < 3:
			continue
		var o := obb_of(poly)
		if data[key].has("front"):      # qo'lda berilgan old tomon (maydonga qaraydi)
			var fq: Array = data[key]["front"]
			o.append(Vector2(float(fq[0]), float(fq[1])).normalized())
		for bx in data[key].get("clear", []):   # majmua maydonidagi to'ldiruvchi uylar va daraxtlarni olib tashlash
			_clear_box(Rect2(Vector2(float(bx[0]), float(bx[1])), Vector2(float(bx[2]) - float(bx[0]), float(bx[3]) - float(bx[1]))))
		_hide_inside(o, 8.0 if key in ["minor", "hazrati_imom", "kokaldosh", "barakxon", "islom_markazi", "juma"] else 3.0)
		_body = StaticBody3D.new()
		_body.name = "LandmarkBody_" + key
		city.add_child(_body)
		var glb := "res://assets/bldkit/lm_%s.glb" % key
		if ResourceLoader.exists(glb) and not "--lmold" in OS.get_cmdline_user_args():
			_place_kit(key, glb, o)      # o'zimiz Blenderda noldan yasagan model (tools/bldkit/landmarks.py)
		else:
			var fn := Callable(self, "_lm_" + key)
			fn.call(poly, o, float(data[key]["h"]))
		if String(it[3]) != "":
			city.labels.append([String(it[3]), Vector2(float(o[0]), float(o[1]))])
		city.footprints.append(city._inner_rect(o))
		city.footprint_obb.append([float(o[0]), float(o[1]), float(o[2]), float(o[3]) / 2.0, float(o[4]) / 2.0])
		obbs[key] = o
		made += 1
	for k in meshes:
		var am: ArrayMesh = meshes[k].commit()
		if am == null:
			continue
		var mi := MeshInstance3D.new()
		mi.name = "Landmark_" + String(k)
		mi.mesh = am
		mi.material_override = mats[k]
		mi.visibility_range_end = 4500.0
		city.add_child(mi)
	stats = {"made": made, "ms": Time.get_ticks_msec() - t0}


## Eng kichik yuzali burilgan to'rtburchak (tomonlar yo'nalishlari bo'yicha): [cx, cz, burchak, L, W], L >= W.
static func obb_of(poly: PackedVector2Array) -> Array:
	var best: Array = []
	var ba := INF
	for i in poly.size():
		var d := poly[(i + 1) % poly.size()] - poly[i]
		if d.length() < 0.5:
			continue
		var ax := d.normalized()
		var ay := Vector2(-ax.y, ax.x)
		var x0 := INF; var x1 := -INF; var y0 := INF; var y1 := -INF
		for p in poly:
			x0 = minf(x0, p.dot(ax)); x1 = maxf(x1, p.dot(ax))
			y0 = minf(y0, p.dot(ay)); y1 = maxf(y1, p.dot(ay))
		var area := (x1 - x0) * (y1 - y0)
		if area < ba:
			ba = area
			var cc := ax * (x0 + x1) * 0.5 + ay * (y0 + y1) * 0.5
			var L := x1 - x0; var W := y1 - y0
			var ang := atan2(ax.y, ax.x)
			if W > L:
				ang += PI / 2.0
				var t := L; L = W; W = t
			best = [cc.x, cc.y, ang, L, W]
	return best


# ------------------------------------------------------------ o'zimiz yasagan modellar

var kit_mat: ShaderMaterial
var kit_glass: ShaderMaterial


func set_night(nt: float) -> void:
	if kit_glass:
		kit_glass.set_shader_parameter("night", nt)
	if kit_mat:
		kit_mat.set_shader_parameter("bounce", 0.09 * (1.0 - nt))
		kit_mat.set_shader_parameter("flood", smoothstep(0.4, 0.9, nt))
		var we: Environment = city.get_viewport().world_3d.environment if city and city.is_inside_tree() else null
		kit_mat.set_shader_parameter("gi", 1.0 if we and we.sdfgi_enabled else 0.0)


## Model: lokal X old fasad bo'ylab, +Z old fasaddan ko'chaga, markaz izning o'rtasida. Haqiqiy o'lchamda;
## OSM izidan katta bo'lsa kichraytiriladi. Yonidagi .col fayli: to'qnashuv qutilari (lokal).
var lawn_mat: Material = null
var _head_mat: StandardMaterial3D = null
## Yangi soya/yorug'lik (Juma namunasi, Firdavs 12-17 tasdiqladi) shu binolarda; bino turlari birma-bir qo'shiladi.
const LIGHT_SAMPLE := ["muftiyat", "juma", "hazrati_imom", "kokaldosh", "minor", "tilla_shayx", "barakxon", "muyi_muborak", "islom_markazi", "kaffol_shoshiy", "yunusxon", "kaldirgochbiy", "hovendi",
	"sohil", "dostlik", "bunyodkor", "hilton", "nest", "navoi", "amir_temur", "chorsu", "ezgulik", "taxtapul"]


func _place_kit_mats() -> void:
	kit_mat = ShaderMaterial.new()
	kit_mat.shader = Shader.new()
	kit_mat.shader.code = SeasonGLSL.inject((load("res://scripts/shaders/bldkit_lm.gdshader") as Shader).code)
	kit_mat.set_shader_parameter("albedo_tex", load("res://assets/bldkit/atlas_albedo.png"))
	kit_mat.set_shader_parameter("normal_tex", load("res://assets/bldkit/atlas_normal.png"))
	kit_mat.set_shader_parameter("orm_tex", load("res://assets/bldkit/atlas_orm.png"))
	kit_glass = ShaderMaterial.new()
	kit_glass.shader = load("res://scripts/shaders/bldkit_glass.gdshader")
	kit_glass.set_shader_parameter("solo", 1.0)
	kit_glass.set_shader_parameter("sample2", 1.0)   # all landmarks use the Juma glass look (one shared material)


## O'yindagi va tools/qa/lm_light.gd dagi materiallar bir xil bo'lsin.
func apply_kit_mats(m: MeshInstance3D, key: String) -> void:
	for si in m.mesh.get_surface_count():
		var sm := m.mesh.surface_get_material(si)
		var nm := sm.resource_name if sm else ""
		var glass := nm.begins_with("glass") or (nm == "" and si == 1)
		m.set_surface_override_material(si, kit_glass if glass else kit_mat)
	m.set_instance_shader_parameter("wear", 0.25 if key in MODERN else 1.0)   # new buildings: little dust, no rain streaks
	if BRICK_K.has(key):
		m.set_instance_shader_parameter("brick_k", BRICK_K[key])
	m.set_instance_shader_parameter("sample2", 1.0 if key in LIGHT_SAMPLE else 0.0)


func _place_kit(key: String, glb: String, o: Array) -> void:
	if kit_mat == null:
		_place_kit_mats()
	var fr := _front(o)
	var f: Vector2 = fr[0]
	var X := Vector3(f.y, 0, -f.x)
	var Z := Vector3(f.x, 0, f.y)
	var root := (load(glb) as PackedScene).instantiate() as Node3D
	var aabb := AABB()
	var plaza_bb: Array[AABB] = []
	var plaza_mi: Array[MeshInstance3D] = []
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		apply_kit_mats(m, key)
		m.visibility_range_end = 4500.0
		if m.name.begins_with("plaza"):       # maydon tosh yo'lagi: o'lcham/masshtabga kirmaydi
			m.visibility_range_end = 900.0
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			plaza_bb.append(m.get_aabb())
			plaza_mi.append(m)
			continue
		var bb := m.get_aabb()
		aabb = bb if first else aabb.merge(bb)
		first = false
	var s := 1.0
	if aabb.size.x > 0.1 and aabb.size.z > 0.1:
		s = clampf(minf(float(fr[1]) / aabb.size.x, float(fr[2]) / aabb.size.z) * 1.02, 0.8, 1.0)
	var c := Vector2(float(o[0]), float(o[1]))
	# relyef: model izining eng past burchagi ustida (y = 0 da qiyalikda ko'milib yoki osilib qolardi)
	var gy := 0.0
	if Terrain.on:
		gy = Terrain.h(c.x, c.y)
		for k in 4:
			var lc := Vector3(aabb.position.x if k % 2 == 0 else aabb.end.x, 0, aabb.position.z if k < 2 else aabb.end.z) * s
			gy = minf(gy, Terrain.h(c.x + X.x * lc.x + Z.x * lc.z, c.y + X.z * lc.x + Z.z * lc.z))
		gy -= 0.25
	root.transform = Transform3D(Basis(X * s, Vector3.UP * s, Z * s), Vector3(c.x, gy, c.y))
	if Terrain.on:   # flat paving at the building's lowest corner sank under the relief: lift each plaza to its own mean ground
		for pm in plaza_mi:
			var pb := pm.get_aabb()
			var hs := 0.0
			for k in 5:
				var lc := (pb.get_center() if k == 4 else Vector3(pb.position.x if k % 2 == 0 else pb.end.x, 0, pb.position.z if k < 2 else pb.end.z)) * s
				hs += Terrain.h(c.x + X.x * lc.x + Z.x * lc.z, c.y + X.z * lc.x + Z.z * lc.z)
			pm.position.y = maxf(0.0, hs / 5.0 - gy) / s
	root.name = "LandmarkKit_" + key
	HeadLook.poi.append(Vector3(c.x, gy + aabb.size.y * s * 0.55, c.y))   # piyoda qahramon qaraydi (vauv 20)
	for pm in plaza_mi:
		plaza_tops.append(pm)
	# model OSM izidan katta bo'lsa, uning ostidagi OSM binolarini ham yashiramiz
	var ac := aabb.get_center() * s
	var cw := c + Vector2(X.x, X.z) * ac.x + Vector2(Z.x, Z.z) * ac.z
	_hide_inside([cw.x, cw.y, atan2(X.z, X.x), aabb.size.x * s, aabb.size.z * s], 2.0)
	if "_tree_clear" in city:      # model ustida/ichida daraxt o'smasin
		city._tree_clear.append([c, Vector2(aabb.size.x, aabb.size.z).length() * s * 0.5 + (4.0 if key in NO_APPROACH or key in OWN_GROUNDS else 22.0)])   # + maydoncha
	for pb in plaza_bb:      # maydon ustida daraxt va OSM binolari bo'lmasin
		var pc := pb.get_center() * s
		var pw := c + Vector2(X.x, X.z) * pc.x + Vector2(Z.x, Z.z) * pc.z
		_hide_inside([pw.x, pw.y, atan2(X.z, X.x), pb.size.x * s, pb.size.z * s], 1.0)
		if "_tree_clear" in city:
			var st := 24.0
			var u := -pb.size.x * 0.5
			while u <= pb.size.x * 0.5 + 0.1:
				var v := -pb.size.z * 0.5
				while v <= pb.size.z * 0.5 + 0.1:
					city._tree_clear.append([pw + (Vector2(X.x, X.z) * u + Vector2(Z.x, Z.z) * v) * s, st * 0.75])
					v += st
				u += st
	city.add_child(root)
	preload("res://scripts/skyline_proxy.gd").track(city, root, aabb.size.y * s)   # uzoqdan osmon chizig'ida ko'rinsin
	if not key in NO_APPROACH:
		_approach(key, c, X, Z, s, aabb, plaza_bb)
	var cf := FileAccess.open(glb.replace(".glb", ".col"), FileAccess.READ)
	var ang := atan2(X.z, X.x)
	var lamp_pts: Array[Vector3] = []
	var heads: Array[Transform3D] = []
	while cf and not cf.eof_reached():
		var p := cf.get_line().split(" ", false)
		if p.size() >= 4 and p[0] == "P":      # maydon chirog'i boshi: tunda shahar chiroqlari kabi yonadi (SpotLight + yerdagi dog')
			var lp := Vector3(float(p[1]), 0, float(p[3]))
			var lift := 0.0
			for pm in plaza_mi:
				var pb := pm.get_aabb()
				if lp.x >= pb.position.x - 1.0 and lp.x <= pb.end.x + 1.0 and lp.z >= pb.position.z - 1.0 and lp.z <= pb.end.z + 1.0:
					lift = pm.position.y
			var lw := c + Vector2(X.x, X.z) * lp.x * s + Vector2(Z.x, Z.z) * lp.z * s
			lamp_pts.append(Vector3(lw.x, gy + (lift + 0.05) * s, lw.y))
			if p.size() >= 7:      # yonib turadigan bosh (plastic_white qutini sal kattaroq quti yopadi)
				var hb := Basis(X * (float(p[4]) + 0.03) * s, Vector3.UP * (float(p[5]) + 0.02) * s, Z * (float(p[6]) + 0.03) * s)
				heads.append(Transform3D(hb, Vector3(lw.x, gy + (lift + float(p[2])) * s, lw.y)))
			continue
		if p.size() == 4 and p[0] == "T":      # bog' daraxti (landmarks.py garden): o'yin daraxt to'plamida chiziladi
			if "tree_extra" in city:
				var tl := Vector3(float(p[1]), 0, float(p[2])) * s
				city.tree_extra.append([c + Vector2(X.x, X.z) * tl.x + Vector2(Z.x, Z.z) * tl.z, int(p[3])])
			continue
		if p.size() < 6:
			continue
		var x0 := float(p[0]) * s; var y0 := float(p[1]) * s; var z0 := float(p[2]) * s
		var x1 := float(p[3]) * s; var y1 := float(p[4]) * s; var z1 := float(p[5]) * s
		var lc := Vector3((x0 + x1) * 0.5, 0, (z0 + z1) * 0.5)
		var w := c + Vector2(X.x, X.z) * lc.x + Vector2(Z.x, Z.z) * lc.z
		_col_box(w, ang, x1 - x0, z1 - z0, gy + y0, gy + y1)   # relyef: model gy ga ko'tarilgan, kolliziya ham (avval yer ostida qolardi)
	if not lamp_pts.is_empty() and "_lamp_pts" in city:
		city._lamp_pts.append_array(lamp_pts)
		if city.has_method("_lamp_glow"):
			city._lamp_glow(city, lamp_pts, true)   # world-space points: not under the rotated, scaled root
	if not heads.is_empty():
		if _head_mat == null:
			_head_mat = StandardMaterial3D.new()
			_head_mat.albedo_color = Color(1.0, 0.95, 0.84)
			_head_mat.emission_enabled = true
			_head_mat.emission = Color(1.0, 0.86, 0.62)
			_head_mat.emission_energy_multiplier = 0.0
			if "window_mats" in city:
				city.window_mats.append(_head_mat)   # set_night yoqadi
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE
		var hmm := MultiMesh.new()
		hmm.transform_format = MultiMesh.TRANSFORM_3D
		hmm.mesh = bm
		hmm.instance_count = heads.size()
		for i in heads.size():
			hmm.set_instance_transform(i, heads[i])
		var hmi := MultiMeshInstance3D.new()
		hmi.multimesh = hmm
		hmi.material_override = _head_mat
		hmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hmi.visibility_range_end = 900.0
		city.add_child(hmi)


# ------------------------------------------------------------ yordamchilar

func _m(k: String) -> Object:
	if not meshes.has(k):
		meshes[k] = city.new_mesh()
	return meshes[k]


## Landmark izi ichidagi barcha OSM binolari (qismlar, ichki hovli binolari) yashiriladi.
## Bino indekslari: faqat r ga tegadigan 256 m plitkalardagi binolar (butun shahar ro'yxatini 19x aylanmaslik uchun).
func _blds_in(r: Rect2) -> Array:
	var tiles: Dictionary = city.doc.get("tiles", {})
	if tiles.is_empty():
		return range(city.doc["buildings"].size())
	var T: float = city.TILE
	r = r.grow(64.0)   # bino plitkaga ustma-ustligi bilan yozilgan bo'lishi mumkin
	var out: Array = []
	for x in range(floori(r.position.x / T), floori(r.end.x / T) + 1):
		for y in range(floori(r.position.y / T), floori(r.end.y / T) + 1):
			var t = tiles.get("%d,%d" % [x, y])
			if t != null:
				out.append_array(t.get("b", []))
	return out

const TOWER_REACH := 45.0   ## minorasimon OSM binolar landmark OBB sidan shu masofagacha yashiriladi

func _hide_inside(o: Array, margin: float) -> void:
	var c := Vector2(float(o[0]), float(o[1]))
	var ax := Vector2(cos(float(o[2])), sin(float(o[2])))
	var ay := Vector2(-ax.y, ax.x)
	var blds: Array = city.doc["buildings"]
	var rr := float(o[3]) + margin + 5.0 + TOWER_REACH
	for i in _blds_in(Rect2(c - Vector2(rr, rr), Vector2(rr, rr) * 2.0)):
		var q: Array = blds[i][6]
		var d := Vector2(float(q[0]), float(q[1])) - c
		# OSM minarets of the complex: thin tall footprints just outside the OBB (our model has its own);
		# drawn as plain buildings they read as a white tower block beside the mosque
		var m := margin + (TOWER_REACH if float(blds[i][2]) >= 15.0 and maxf(float(q[3]), float(q[4])) < 10.0 else 0.0)
		if d.length() > float(o[3]) + m + 5.0:
			continue
		if absf(d.dot(ax)) <= float(o[3]) * 0.5 + m and absf(d.dot(ay)) <= float(o[4]) * 0.5 + m:
			city._hidden_b[int(i)] = true      # tiles JSON gives float indices; tile build looks up int keys


## OBB tomonlaridan qaysi biri ko'chaga qaraydi: [old yo'nalish (birlik), shu tomonning uzunligi, chuqurlik]
## Binoga piyoda yetib kelish: atrofida maysazor (tuproq emas) va eng yaqin ko'chaning trotuarigacha tosh yo'lak.
## Yo'lak trotuar chetida tugaydi (trotuarning o'zini xarita oqimi quradi).
## Modern landmarks get grey granite paths; DOOR_X = local x of the main door when it is not at the bbox centre.
const _OsmGrass := preload("res://scripts/osm_grass.gd")
const OWN_GROUNDS := ["hazrati_imom"]   # plaza + garden meshes cover the grounds: no extra 22 m tree-free ring (park trees around stay)
const MODERN := ["muftiyat", "nest", "sohil", "hilton", "islom_markazi", "dostlik", "bunyodkor", "hazrati_imom"]   # hazrati_imom: built 2007
const BRICK_K := {"hazrati_imom": 1.22, "tilla_shayx": 1.15}   # pale honey brick in real photos (atlas brick reads orange-brown)
const DOOR_X := {"sohil": 0.0}


func _approach(key: String, c: Vector2, X: Vector3, Z: Vector3, s: float, aabb: AABB, plaza_bb: Array[AABB]) -> void:
	var ax := Vector2(X.x, X.z)
	var az := Vector2(Z.x, Z.z)
	var bb := aabb
	for pb in plaza_bb:
		bb = bb.merge(pb)
	var lx0 := bb.position.x * s; var lx1 := bb.end.x * s
	var lz0 := bb.position.z * s; var lz1 := bb.end.z * s
	var W := func(u: float, v: float) -> Vector2: return c + ax * u + az * v
	# --- maysazor: har tomonda ko'chagacha (yo'lga 6 m qolguncha), ko'pi bilan 30 m
	var mg := [0.0, 0.0, 0.0, 0.0]     # -x, +x, -z, +z
	var dirs := [[-ax, Vector2(lx0, (lz0 + lz1) * 0.5)], [ax, Vector2(lx1, (lz0 + lz1) * 0.5)], [-az, Vector2((lx0 + lx1) * 0.5, lz0)], [az, Vector2((lx0 + lx1) * 0.5, lz1)]]
	for i in 4:
		var d: Vector2 = dirs[i][0]
		var lp: Vector2 = dirs[i][1]
		var p0: Vector2 = W.call(lp.x, lp.y)
		var m := 0.0
		while m < 30.0:
			var r: Dictionary = city.graph.nearest_road(p0 + d * (m + 4.0), 40.0)
			if not r.is_empty() and sqrt(float(r["d2"])) < _road_clear(int(r["edge"])) + 2.0:
				break
			m += 4.0
		mg[i] = m
	_OsmGrass.clears.append(PackedVector2Array([W.call(lx0, lz0), W.call(lx1, lz0), W.call(lx1, lz1), W.call(lx0, lz1)]))   # paved square: no tufts
	var lawn := PackedVector2Array([W.call(lx0 - mg[0], lz0 - mg[2]), W.call(lx1 + mg[1], lz0 - mg[2]), W.call(lx1 + mg[1], lz1 + mg[3]), W.call(lx0 - mg[0], lz1 + mg[3])])
	if lawn_mat == null:      # parvarish qilingan maysa: quruq/tuproq dog'larisiz
		lawn_mat = city._ground_mat(0.0, 0.0, Color(0.98, 1.04, 0.94)) if city.has_method("_ground_mat") and ResourceLoader.exists("res://assets/textures/ground_grass/ground_grass_albedo.png") else city.area_mats.get("park", null)
	var lm: Material = lawn_mat
	if lm:
		_ground_quad(lawn, 0.035, lm, "Lawn_" + key)
	# --- old tomondan ko'chaga yo'lak
	var start: Vector2 = W.call(float(DOOR_X.get(key, (lx0 + lx1) * 0.5 / s)) * s, lz1 - 1.0)
	var stop := Vector2.INF
	var dm := 6.0     # straight out of the door first: a skewed path across the lawn looks accidental
	while dm < 140.0:
		var r2: Dictionary = city.graph.nearest_road(start + az * dm, 40.0)
		if not r2.is_empty() and sqrt(float(r2["d2"])) < _road_clear(int(r2["edge"])) - 0.4:
			stop = start + az * maxf(dm - 2.0, 1.5)
			break
		dm += 1.0
	if stop == Vector2.INF:
		var rr: Dictionary = city.graph.nearest_road(start + az * 6.0, 160.0)
		if rr.is_empty():
			return
		var rp: Vector2 = rr["point"]
		stop = rp + (start - rp).normalized() * (_road_clear(int(rr["edge"])) - 0.4)
	var dirp := stop - start
	var Lp := dirp.length()
	if Lp < 1.5 or Lp > 140.0:
		return
	var t := dirp / Lp
	var n := Vector2(-t.y, t.x) * 3.5
	var rs := stop - t * 1.5        # oxirgi 1.5 m: trotuar balandligiga (Y_WALK 0.22) pandus
	var reg := 16.0 if key in MODERN else 19.0        # grey granite at modern buildings, warm limestone at old ones
	var pc := Color(0.74, 0.74, 0.74) if key in MODERN else Color(0.86, 0.82, 0.74)
	_ground_quad(PackedVector2Array([start - n, rs - n, rs + n, start + n]), 0.06, kit_mat, "Path_" + key, reg, pc)
	var nk := n * 1.1
	_OsmGrass.clears.append(PackedVector2Array([start - nk, stop - nk, stop + nk, start + nk]))
	_ground_quad(PackedVector2Array([rs - n, stop - n, stop + n, rs + n]), 0.06, kit_mat, "Ramp_" + key, reg, pc, 0.23)
	# yo'lak bo'ylab kerb (past chekka) va daraxtlarni tozalash
	for sgn in [-1.0, 1.0]:
		var e: Vector2 = n.normalized() * (3.5 + 0.2) * float(sgn)
		var k: Vector2 = n.normalized() * 0.15 * float(sgn)
		_ground_quad(PackedVector2Array([start + e - k, rs + e - k, rs + e + k, start + e + k]), 0.075, kit_mat, "Kerb_" + key, 19.0, Color(0.7, 0.68, 0.64))
	var dd := 0.0
	while dd <= Lp:
		city._tree_clear.append([start + t * dd, 5.0])
		dd += 6.0


func _road_clear(e: int) -> float:
	var g = city.graph
	return float(g.e_f[e] + g.e_bk[e]) * float(g.e_lw[e]) * 0.5 + float(g.e_med[e]) * 0.5 + float(g.e_sw[e])


## Yerga yotqizilgan tekis to'rtburchak (UV 4 m birlikda). region >= 0 bo'lsa landmark atlas mintaqasi (UV2.x).
func _ground_quad(q: PackedVector2Array, y: float, mat: Material, nm: String, region := -1.0, col := Color.WHITE, y_end := -1.0) -> void:
	var ys := [y, y if y_end < 0.0 else y_end, y if y_end < 0.0 else y_end, y]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sc := 0.25 if region >= 0.0 else 1.0
	for idx in [0, 2, 1, 0, 3, 2]:
		var p: Vector2 = q[idx]
		st.set_color(col)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(p.x, p.y) * sc)
		st.set_uv2(Vector2(region + 0.5, 0.0))
		st.add_vertex(Vector3(p.x, ys[idx], p.y))
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = st.commit()
	# o'rash yo'nalishi: yuqoriga qaragan bo'lishi kerak
	var a := (q[1] - q[0]).cross(q[2] - q[0])
	if a > 0.0:
		var st2 := SurfaceTool.new()
		st2.begin(Mesh.PRIMITIVE_TRIANGLES)
		for idx in [0, 1, 2, 0, 2, 3]:
			var p: Vector2 = q[idx]
			st2.set_color(col)
			st2.set_normal(Vector3.UP)
			st2.set_uv(Vector2(p.x, p.y) * sc)
			st2.set_uv2(Vector2(region + 0.5, 0.0))
			st2.add_vertex(Vector3(p.x, ys[idx], p.y))
		mi.mesh = st2.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 900.0
	city.add_child(mi)


func _clear_box(r: Rect2) -> void:
	var blds: Array = city.doc["buildings"]
	for i in _blds_in(r):
		var b: Array = blds[i]
		var q: Array = b[6]
		if b.size() > 7 and String(b[7]) != "":
			continue       # nomli tarixiy binolar qoladi
		if r.has_point(Vector2(float(q[0]), float(q[1]))):
			city._hidden_b[int(i)] = true
	# daraxtlar qoladi: majmua atrofi OSM da park (maysa, archa qatorlari); maydon va binolar ustini plaza_bb tozalaydi


func _front(o: Array) -> Array:
	var c := Vector2(float(o[0]), float(o[1]))
	var ax := Vector2(cos(float(o[2])), sin(float(o[2])))
	var ay := Vector2(-ax.y, ax.x)
	var L := float(o[3]); var W := float(o[4])
	if o.size() > 5:
		var fo: Vector2 = o[5]
		return [fo, L, W] if absf(fo.dot(ay)) > absf(fo.dot(ax)) else [fo, W, L]
	var best: Array = [ay, L, W]
	var bd := INF
	for s in [[ay, L, W], [-ay, L, W], [ax, W, L], [-ax, W, L]]:
		var dir: Vector2 = s[0]
		var probe: Vector2 = c + dir * (float(s[2]) * 0.5 + 12.0)
		var r: Dictionary = city.graph.nearest_road(probe, 120.0, 1)
		var d := 999.0 if r.is_empty() else sqrt(float(r["d2"]))
		# uzun tomon biroz afzal (portal odatda uzun fasadda)
		d -= 4.0 if float(s[1]) >= float(s[2]) else 0.0
		if d < bd:
			bd = d
			best = s
	return best


func _col_box(c: Vector2, ang: float, L: float, W: float, y0: float, y1: float) -> void:
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(L, y1 - y0, W)
	cs.shape = sh
	cs.position = Vector3(c.x, (y0 + y1) * 0.5, c.y)
	cs.rotation.y = -ang
	_body.add_child(cs)


func _col_poly(poly: PackedVector2Array, h: float) -> void:
	var faces := PackedVector3Array()
	var n := poly.size()
	for i in n:
		var a := poly[i]; var b := poly[(i + 1) % n]
		var A := Vector3(a.x, 0, a.y); var B := Vector3(b.x, 0, b.y)
		var U := Vector3(0, h, 0)
		faces.append_array([A, B, B + U, A, B + U, A + U])
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	_body.add_child(cs)


## Silindr (minora, baraban, ustun): yon devor + ustki qopqoq. Normal tashqariga.
func _cyl(k: String, c: Vector2, r0: float, r1: float, y0: float, y1: float, col: Color, seg := 16, top := true) -> void:
	var m = _m(k)
	for i in seg:
		var a0 := TAU * i / seg; var a1 := TAU * (i + 1) / seg
		var d0 := Vector3(cos(a0), 0, sin(a0)); var d1 := Vector3(cos(a1), 0, sin(a1))
		var C0 := Vector3(c.x, y0, c.y); var C1 := Vector3(c.x, y1, c.y)
		var p00 := C0 + d0 * r0; var p10 := C0 + d1 * r0
		var p01 := C1 + d0 * r1; var p11 := C1 + d1 * r1
		for q in [[p00, d0], [p11, d1], [p10, d1], [p00, d0], [p01, d0], [p11, d1]]:
			m._push(q[0], q[1], Vector2(q[0].x + q[0].z, q[0].y), col)
		if top:
			for q in [C1, p11, p01]:
				m._push(q, Vector3.UP, Vector2(q.x, q.z), col)


## Gumbaz (piyoz shaklida bo'lishi mumkin): bo'yi r * tall.
func _dome(k: String, c: Vector2, y: float, r: float, col: Color, tall := 1.15, bulb := 0.0, seg := 20) -> void:
	var m = _m(k)
	var rings := 8
	var B := Vector3(c.x, y, c.y)
	for i in seg:
		var a0 := TAU * i / seg; var a1 := TAU * (i + 1) / seg
		var d0 := Vector3(cos(a0), 0, sin(a0)); var d1 := Vector3(cos(a1), 0, sin(a1))
		for j in rings:
			var e0 := PI / 2.0 * j / rings; var e1 := PI / 2.0 * (j + 1) / rings
			# bulb > 0: pastki qismi biroz bo'rtib chiqadi (Toshkent firuza gumbazlari)
			var s0 := cos(e0) * (1.0 + bulb * sin(e0 * 2.0)); var s1 := cos(e1) * (1.0 + bulb * sin(e1 * 2.0))
			var q00 := B + d0 * s0 * r + Vector3.UP * sin(e0) * r * tall
			var q10 := B + d1 * s0 * r + Vector3.UP * sin(e0) * r * tall
			var q01 := B + d0 * s1 * r + Vector3.UP * sin(e1) * r * tall
			var q11 := B + d1 * s1 * r + Vector3.UP * sin(e1) * r * tall
			for q in [q00, q11, q10, q00, q01, q11]:
				var nrm: Vector3 = ((q - B) * Vector3(1, 1.0 / tall, 1)).normalized()
				m._push(q, nrm, Vector2(q.x + q.z, q.y), col)


## Fasad tekisligidagi ko'pburchak: o nuqta, U gorizontal o'q (birlik), N normal; pts (u, v) metrda.
func _vpoly(k: String, pts: PackedVector2Array, o: Vector3, U: Vector3, N: Vector3, col: Color) -> void:
	var m = _m(k)
	var idx := Geometry2D.triangulate_polygon(pts)
	for i in idx:
		var p := pts[i]
		var w := o + U * p.x + Vector3.UP * p.y
		m._push(w, N, Vector2(w.x + w.z, w.y), col)


## Uchli ravoq (o'zbek peshtoqi va ravoqlar shakli): eni w, to'g'ri qismi hs, cho'qqisi ha.
static func arch_pts(w: float, hs: float, ha: float) -> PackedVector2Array:
	var pts := PackedVector2Array([Vector2(-w / 2, 0), Vector2(w / 2, 0), Vector2(w / 2, hs)])
	var n := 7
	for i in range(1, n):
		var t := float(i) / n
		var a := Vector2(w / 2, hs); var cc := Vector2(w / 2, hs + (ha - hs) * 0.62); var b := Vector2(0, ha)
		pts.append(a.lerp(cc, t).lerp(cc.lerp(b, t), t))
	pts.append(Vector2(0, ha))
	for i in range(n - 1, 0, -1):
		var t := float(i) / n
		var a := Vector2(-w / 2, hs); var cc := Vector2(-w / 2, hs + (ha - hs) * 0.62); var b := Vector2(0, ha)
		pts.append(a.lerp(cc, t).lerp(cc.lerp(b, t), t))
	pts.append(Vector2(-w / 2, hs))
	return pts


## Peshtoq: fasaddan chiqib turgan baland ramka + ichida firuza ravoq va qorong'i chuqurlik.
## f = fasad markazi (yer sathida), dir = old yo'nalish, w eni, h bo'yi, d chiqishi.
func _portal(f: Vector2, dir: Vector2, w: float, h: float, d: float, frame_k: String, frame_c: Color) -> void:
	var ang := atan2(dir.y, dir.x) + PI / 2.0
	var c := f + dir * (d * 0.5)
	var m = _m(frame_k)
	m.box_prism(c, ang, w, d, 0.0, h, frame_c)
	# yuqori bezak hoshiyasi (koshin)
	_m("tile").box_prism(c + dir * 0.05, ang, w + 0.3, d + 0.1, h - 1.4, h - 0.5, Color(1, 1, 1))
	var N := Vector3(dir.x, 0, dir.y)
	var U := Vector3(-dir.y, 0, dir.x)
	var face := Vector3(f.x, 0, f.y) + N * (d + 0.04)
	var aw := w * 0.62
	_vpoly("tile", arch_pts(aw + 1.2, h * 0.5, h * 0.78), face, U, N, Color(1, 1, 1))
	_vpoly("shade", arch_pts(aw, h * 0.47, h * 0.74), face + N * 0.03, U, N, Color(0.16, 0.2, 0.26))
	# ravoq ichidagi eshik va panjarali deraza
	_vpoly("wood", PackedVector2Array([Vector2(-aw * 0.2, 0), Vector2(aw * 0.2, 0), Vector2(aw * 0.2, h * 0.24), Vector2(-aw * 0.2, h * 0.24)]), face + N * 0.06, U, N, Color(1, 1, 1))
	_vpoly("tile", arch_pts(aw * 0.5, h * 0.32, h * 0.44), face + N * 0.05 + Vector3.UP * (h * 0.0), U, N, Color(0.55, 0.75, 0.95))


## Fasad bo'ylab ravoqli tokchalar qatori (hujralar, galereya).
func _arcade(a: Vector2, b: Vector2, out: Vector2, y0: float, hgt: float, step: float, col_shade: Color) -> void:
	var L := a.distance_to(b)
	var n := maxi(1, floori(L / step))
	var U3 := Vector3((b - a).x, 0, (b - a).y) / maxf(L, 0.01)
	var N := Vector3(out.x, 0, out.y)
	for i in n:
		var t := (float(i) + 0.5) / n
		var p := a.lerp(b, t)
		var o := Vector3(p.x, y0, p.y) + N * 0.05
		_vpoly("shade", arch_pts(step * 0.62, hgt * 0.62, hgt * 0.92), o, U3, N, col_shade)


## Minora: pastdan torayadigan tana, koshin kamarlari, sharafa (ayvoncha), fonus va kichik gumbaz.
func _minaret(c: Vector2, r: float, h: float, body_k: String, body_c: Color) -> void:
	_cyl(body_k, c, r * 1.35, r * 1.35, 0.0, 3.0, body_c, 12)
	_cyl(body_k, c, r * 1.1, r * 0.8, 3.0, h * 0.82, body_c, 16, false)
	for t: float in [0.3, 0.5, 0.68]:
		var y := h * t
		var rr := lerpf(r * 1.1, r * 0.8, (y - 3.0) / (h * 0.82 - 3.0))
		_cyl("tile", c, rr + 0.05, rr + 0.05, y, y + 1.1, Color(1, 1, 1), 16, false)
	# sharafa: kengayib chiqqan ayvon
	_cyl(body_k, c, r * 1.25, r * 0.8, h * 0.80, h * 0.83, body_c, 16)
	_cyl("tile", c, r * 1.25, r * 1.25, h * 0.83, h * 0.87, Color(1, 1, 1), 16)
	_cyl("shade", c, r * 0.72, r * 0.72, h * 0.87, h * 0.95, Color(0.2, 0.22, 0.26), 16)
	_cyl(body_k, c, r * 0.95, r * 0.95, h * 0.95, h * 0.97, body_c, 16)
	_dome("tile", c, h * 0.97, r * 0.85, Color(1, 1, 1), 1.3, 0.12, 12)
	_cyl("gold", c, 0.08, 0.12, h * 0.97 + r * 1.1, h * 0.97 + r * 1.1 + 2.2, Color(1, 1, 1), 6)
	_col_box(c, 0.0, r * 2.4, r * 2.4, 0.0, h * 0.9)


# ------------------------------------------------------------ materiallar

func _materials() -> void:
	var mk := func(albedo: Color, rough: float, metal := 0.0, tex: Texture2D = null, scale := 1.0) -> StandardMaterial3D:
		var s := StandardMaterial3D.new()
		s.albedo_color = albedo
		s.roughness = rough
		s.metallic = metal
		s.vertex_color_use_as_albedo = true
		s.cull_mode = BaseMaterial3D.CULL_DISABLED
		if tex:
			s.albedo_texture = tex
			s.uv1_triplanar = true
			s.uv1_world_triplanar = true
			s.uv1_scale = Vector3.ONE * scale
			s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		return s
	mats["brick"] = mk.call(Color(1, 1, 1), 0.92, 0.0, _brick_tex(), 0.5)
	mats["white"] = mk.call(Color(0.95, 0.94, 0.91), 0.45, 0.0, _marble_tex(), 0.12)
	mats["tile"] = mk.call(Color(1, 1, 1), 0.3, 0.05, _tile_tex(), 0.45)
	mats["shade"] = mk.call(Color(1, 1, 1), 0.8)
	mats["wood"] = mk.call(Color(0.42, 0.27, 0.15), 0.7)
	mats["gold"] = mk.call(Color(0.9, 0.7, 0.25), 0.25, 0.9)
	mats["glass"] = mk.call(Color(1, 1, 1), 0.08, 0.55, _glass_tex(), 0.25)
	mats["stone"] = mk.call(Color(0.86, 0.82, 0.74), 0.85, 0.0, _marble_tex(), 0.08)
	mats["fin"] = mk.call(Color(0.36, 0.27, 0.2), 0.6)
	mats["grass"] = mk.call(Color(0.28, 0.5, 0.2), 0.95)


func _img_tex(img: Image) -> ImageTexture:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Pishiq g'isht: 128 px = 2 m, g'isht 25 x 8 sm, ohak choki.
func _brick_tex() -> Texture2D:
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	var r := RandomNumberGenerator.new()
	r.seed = 77
	for y in 128:
		var row := y / 5
		var off := 8 if row % 2 == 0 else 0
		for x in 128:
			var mortar := (y % 5 == 4) or ((x + off) % 16 == 15)
			var cid := row * 13 + (x + off) / 16
			var v := float(hash(cid) % 100) / 100.0
			var c := Color(0.80, 0.66, 0.47).lerp(Color(0.70, 0.55, 0.38), v * 0.7)
			if mortar:
				c = Color(0.86, 0.80, 0.70)
			c = c.darkened(r.randf() * 0.05)
			img.set_pixel(x, y, c)
	return _img_tex(img)


## Koshin: firuza fon, to'q ko'k panjara (girih) va oq yulduzchalar. 128 px = ~2.2 m.
func _tile_tex() -> Texture2D:
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var u := float(x % 32) - 16.0; var v := float(y % 32) - 16.0
			var dia := absf(u) + absf(v)
			var c := Color(0.07, 0.56, 0.68)
			if absf(dia - 13.0) < 1.6 or absf(u) < 0.8 or absf(v) < 0.8:
				c = Color(0.06, 0.18, 0.45)
			elif dia < 4.5:
				c = Color(0.93, 0.9, 0.8)
			elif dia < 6.5:
				c = Color(0.95, 0.75, 0.25)
			img.set_pixel(x, y, c)
	return _img_tex(img)


func _marble_tex() -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	var nz := FastNoiseLite.new()
	nz.frequency = 0.08
	for y in 64:
		for x in 64:
			var n := nz.get_noise_2d(x, y) * 0.5 + 0.5
			var joint := x % 32 == 0 or y % 16 == 0
			var c := Color(0.97, 0.96, 0.93).darkened(n * 0.08)
			if joint:
				c = c.darkened(0.12)
			img.set_pixel(x, y, c)
	return _img_tex(img)


## Shisha fasad: qavat chiziqlari va vertikal ustunchalar (128 px = 8 m: 2 qavat, 4 panel).
func _glass_tex() -> Texture2D:
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var c := Color(0.28, 0.42, 0.55).lerp(Color(0.55, 0.7, 0.82), float(y % 64) / 64.0 * 0.5)
			if y % 64 < 5:
				c = Color(0.75, 0.78, 0.8)
			elif x % 32 < 2:
				c = Color(0.62, 0.66, 0.7)
			img.set_pixel(x, y, c)
	return _img_tex(img)


# ------------------------------------------------------------ binolar

## Minor masjidi: oppoq marmar, katta firuza gumbaz, old tomonda peshtoq, ikki baland minora.
func _lm_minor(poly: PackedVector2Array, o: Array, _h: float) -> void:
	var c := Vector2(float(o[0]), float(o[1]))
	var fr := _front(o)
	var dir: Vector2 = fr[0]; var fw: float = fr[1]; var dep: float = fr[2]
	var side := Vector2(-dir.y, dir.x)
	var body_h := 13.0
	_m("white").prism(poly, 0.0, body_h, Color(1, 1, 1), 4.0, 4.0, true)
	_m("tile").prism(_shrink(poly, c, 1.003), body_h - 1.2, body_h - 0.3, Color(1, 1, 1), 4.0, 4.0, false)
	_arcade(c + dir * dep * 0.5 - side * fw * 0.45, c + dir * dep * 0.5 + side * fw * 0.45, dir, 1.0, 6.0, 4.0, Color(0.2, 0.24, 0.3))
	var dr := minf(fw, dep) * 0.3
	_cyl("white", c, dr * 1.02, dr * 1.02, body_h, body_h + dr * 0.55, Color(1, 1, 1), 24)
	_arcade_ring(c, dr * 1.03, body_h + dr * 0.1, dr * 0.35, 12)
	_dome("tile", c, body_h + dr * 0.55, dr, Color(1, 1, 1), 1.25, 0.1, 28)
	_cyl("gold", c, 0.12, 0.2, body_h + dr * 0.55 + dr * 1.25, body_h + dr * 0.55 + dr * 1.25 + 3.0, Color(1, 1, 1), 8)
	# burchak gumbazchalari
	for s: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			var q := c + side * fw * 0.36 * s + dir * dep * 0.36 * t
			_cyl("white", q, 2.2, 2.2, body_h, body_h + 1.5, Color(1, 1, 1), 12)
			_dome("tile", q, body_h + 1.5, 2.2, Color(1, 1, 1), 1.2, 0.08, 12)
	_portal(c + dir * dep * 0.5, dir, fw * 0.34, body_h + 9.0, 3.0, "white", Color(1, 1, 1))
	for s: float in [-1.0, 1.0]:
		_minaret(c + dir * (dep * 0.5 + 2.0) + side * (fw * 0.5 + 1.0) * s, 2.3, 52.0, "white", Color(1, 1, 1))
	_col_poly(poly, body_h)


func _arcade_ring(c: Vector2, r: float, y0: float, hgt: float, n: int) -> void:
	for i in n:
		var a := TAU * (float(i) + 0.5) / n
		var d := Vector2(cos(a), sin(a))
		var o := Vector3(c.x + d.x * r, y0, c.y + d.y * r)
		_vpoly("shade", arch_pts(TAU * r / n * 0.45, hgt * 0.6, hgt), o, Vector3(-d.y, 0, d.x), Vector3(d.x, 0, d.y), Color(0.18, 0.22, 0.3))


func _shrink(poly: PackedVector2Array, c: Vector2, s: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in poly:
		out.append(c + (p - c) * s)
	return out


## Hazrati Imom (Hastimom) jome masjidi: pishiq g'isht, keng peshtoq, ikki 54 m minora,
## ikki firuza gumbaz, old tomonda yog'och ustunli ayvon.
func _lm_hazrati_imom(poly: PackedVector2Array, o: Array, _h: float) -> void:
	var c := Vector2(float(o[0]), float(o[1]))
	var fr := _front(o)
	var dir: Vector2 = fr[0]; var fw: float = fr[1]; var dep: float = fr[2]
	var side := Vector2(-dir.y, dir.x)
	var body_h := 12.0
	_m("brick").prism(poly, 0.0, body_h, Color(1, 1, 1), 4.0, 4.0, true)
	_m("tile").prism(_shrink(poly, c, 1.004), body_h - 1.0, body_h - 0.2, Color(1, 1, 1), 4.0, 4.0, false)
	# yog'och ustunli ayvon (old tomonda, peshtoqning ikki yonida)
	var ang := atan2(dir.y, dir.x) + PI / 2.0
	for s: float in [-1.0, 1.0]:
		var a0 := c + dir * dep * 0.5 + side * fw * 0.2 * s
		var a1 := c + dir * dep * 0.5 + side * fw * 0.48 * s
		var n := maxi(2, floori(a0.distance_to(a1) / 4.0))
		for i in n + 1:
			var q := a0.lerp(a1, float(i) / n) + dir * 5.0
			_cyl("wood", q, 0.22, 0.28, 0.0, 7.0, Color(1, 1, 1), 8, false)
			_cyl("wood", q, 0.45, 0.32, 6.6, 7.0, Color(1, 1, 1), 8)
		_m("wood").box_prism(a0.lerp(a1, 0.5) + dir * 2.6, ang, a0.distance_to(a1) + 1.0, 6.0, 7.0, 7.8, Color(0.9, 0.85, 0.8))
	_arcade(c + dir * dep * 0.5 - side * fw * 0.47, c + dir * dep * 0.5 + side * fw * 0.47, dir, 0.6, 5.5, 3.6, Color(0.22, 0.2, 0.18))
	# ikki gumbaz
	for s: float in [-1.0, 1.0]:
		var q := c + side * fw * 0.22 * s - dir * dep * 0.05
		var dr := minf(fw * 0.16, dep * 0.3)
		_cyl("brick", q, dr, dr, body_h, body_h + dr * 0.6, Color(1, 1, 1), 20)
		_arcade_ring(q, dr * 1.01, body_h + dr * 0.08, dr * 0.42, 10)
		_dome("tile", q, body_h + dr * 0.6, dr, Color(1, 1, 1), 1.3, 0.14, 24)
		_cyl("gold", q, 0.1, 0.18, body_h + dr * 0.6 + dr * 1.3, body_h + dr * 0.6 + dr * 1.3 + 2.5, Color(1, 1, 1), 8)
	var pw := fw * 0.3
	_portal(c + dir * dep * 0.5, dir, pw, body_h + 10.0, 3.5, "brick", Color(1, 1, 1))
	for s: float in [-1.0, 1.0]:
		_minaret(c + dir * (dep * 0.5 + 2.4) + side * (pw * 0.5 + 3.2) * s, 2.6, 54.0, "brick", Color(1, 1, 1))
	_col_poly(poly, body_h)


## Ko'kaldosh madrasasi (XVI asr): baland peshtoq, burchaklarida guldasta minorachalar,
## fasad bo'ylab ikki qavat hujra tokchalari, orqada kichik gumbazlar.
func _lm_kokaldosh(poly: PackedVector2Array, o: Array, _h: float) -> void:
	var c := Vector2(float(o[0]), float(o[1]))
	var fr := _front(o)
	var dir: Vector2 = fr[0]; var fw: float = fr[1]; var dep: float = fr[2]
	var side := Vector2(-dir.y, dir.x)
	var body_h := 10.0
	_m("brick").prism(poly, 0.0, body_h, Color(1, 1, 1), 4.0, 4.0, true)
	var f0 := c + dir * dep * 0.5
	for row in 2:
		_arcade(f0 - side * fw * 0.47, f0 + side * fw * 0.47, dir, 0.5 + row * 4.6, 4.2, 3.2, Color(0.24, 0.2, 0.17))
	_m("tile").prism(_shrink(poly, c, 1.004), body_h - 0.9, body_h - 0.2, Color(1, 1, 1), 4.0, 4.0, false)
	_portal(f0, dir, fw * 0.36, 21.0, 4.0, "brick", Color(1, 1, 1))
	for s: float in [-1.0, 1.0]:
		for t: float in [-1.0, 1.0]:
			var q := c + side * (fw * 0.5) * s + dir * (dep * 0.5) * t
			_cyl("brick", q, 2.0, 1.7, 0.0, 15.0, Color(1, 1, 1), 12, false)
			_cyl("tile", q, 1.75, 1.75, 12.5, 13.5, Color(1, 1, 1), 12, false)
			_cyl("shade", q, 1.6, 1.6, 15.0, 16.5, Color(0.25, 0.22, 0.2), 12, false)
			_dome("tile", q, 16.5, 1.7, Color(1, 1, 1), 1.2, 0.1, 12)
	for s: float in [-1.0, 0.0, 1.0]:
		var q := c + side * fw * 0.25 * s - dir * dep * 0.2
		_dome("brick", q, body_h, 3.2, Color(1, 1, 1), 0.8, 0.0, 14)
	_col_poly(poly, body_h)


## Alisher Navoiy teatri: sarg'ish g'isht, old tomonda ikki qavat ravoqli lodjiya, o'rtada baland sahna bloki.
func _lm_navoi(poly: PackedVector2Array, o: Array, _h: float) -> void:
	var c := Vector2(float(o[0]), float(o[1]))
	var fr := _front(o)
	var dir: Vector2 = fr[0]; var fw: float = fr[1]; var dep: float = fr[2]
	var side := Vector2(-dir.y, dir.x)
	var ang := atan2(dir.y, dir.x) + PI / 2.0
	var body_h := 19.0
	var tint := Color(1.0, 0.92, 0.82)
	_m("brick").prism(poly, 0.0, body_h, tint, 4.0, 4.0, true)
	_m("stone").box_prism(c, ang, fw + 0.8, dep + 0.8, body_h - 1.6, body_h, Color(1, 1, 1))     # karniz
	_m("brick").box_prism(c - dir * dep * 0.1, ang, fw * 0.45, dep * 0.5, body_h, body_h + 9.0, tint)    # sahna bloki
	_m("stone").box_prism(c - dir * dep * 0.1, ang, fw * 0.45 + 0.6, dep * 0.5 + 0.6, body_h + 8.2, body_h + 9.0, Color(1, 1, 1))
	# old lodjiya: ustunlar + ikki qator ravoq
	var f0 := c + dir * (dep * 0.5)
	for row in 2:
		_arcade(f0 - side * fw * 0.42, f0 + side * fw * 0.42, dir, 1.2 + row * 7.6, 7.0, 4.2, Color(0.2, 0.18, 0.16))
	_m("stone").box_prism(f0 + dir * 1.5, ang, fw * 0.86, 3.0, 0.0, 0.7, Color(1, 1, 1))     # zinapoya
	_m("stone").box_prism(f0 + dir * 2.6, ang, fw * 0.8, 1.2, 0.0, 0.35, Color(1, 1, 1))
	_col_poly(poly, body_h)


## Ezgulik ravog'i: oq ustunlar qatori, ustida keng to'sin va laylaklar. Ustunlar orasidan o'tish mumkin.
func _lm_ezgulik(_poly: PackedVector2Array, o: Array, _h: float) -> void:
	var c := Vector2(float(o[0]), float(o[1]))
	var ang := float(o[2])
	var ax := Vector2(cos(ang), sin(ang))
	var L := maxf(float(o[3]), 40.0)
	var W := clampf(float(o[4]), 3.0, 8.0)
	var n := maxi(4, roundi(L / 9.0))
	for i in n + 1:
		var q := c + ax * (float(i) / n - 0.5) * (L - 2.0)
		_m("white").box_prism(q, ang, 1.6, W * 0.7, 0.0, 0.6, Color(1, 1, 1))
		_m("white").box_prism(q, ang, 1.2, W * 0.5, 0.6, 15.0, Color(1, 1, 1))
		_m("white").box_prism(q, ang, 1.8, W * 0.6, 14.4, 15.2, Color(1, 1, 1))
		_col_box(q, ang, 1.4, W * 0.55, 0.0, 15.0)
	_m("white").box_prism(c, ang, L + 1.0, W, 15.2, 17.6, Color(1, 1, 1))
	_m("tile").box_prism(c, ang, L + 1.05, W + 0.05, 16.0, 16.8, Color(1, 1, 1))
	_m("gold").box_prism(c, ang, L + 1.1, W * 0.4, 17.6, 17.8, Color(1, 1, 1))
	# laylaklar: tana, bo'yin, bosh, tumshuq, qanotlar
	var ay := Vector2(-ax.y, ax.x)
	var sn := maxi(3, roundi(L / 14.0))
	for i in sn:
		var q := c + ax * ((float(i) + 0.5) / sn - 0.5) * L * 0.9
		var fa := ang + (0.4 if i % 2 == 0 else -0.4)
		var fd := Vector2(cos(fa), sin(fa))
		_m("white").box_prism(q, fa, 1.6, 0.6, 18.0, 18.7, Color(1, 1, 1))
		_m("white").box_prism(q + fd * 0.6, fa, 0.18, 0.18, 18.6, 19.8, Color(1, 1, 1))
		_m("white").box_prism(q + fd * 0.75, fa, 0.45, 0.25, 19.7, 20.0, Color(1, 1, 1))
		_m("gold").box_prism(q + fd * 1.1, fa, 0.5, 0.08, 19.8, 19.9, Color(1, 1, 1))
		for s: float in [-1.0, 1.0]:
			var wq := q + Vector2(-fd.y, fd.x) * 0.9 * s
			_m("white").box_prism(wq, fa, 1.4, 1.2, 18.55, 18.65, Color(1, 1, 1))
		_m("white").box_prism(q - fd * 0.2 + ay * 0.15, fa, 0.08, 0.08, 17.8, 18.1, Color(1, 1, 1))


## Hilton (Toshkent Siti): shisha minora, yuqorida toraygan toj va tunda yonadigan chiziq.
func _lm_hilton(poly: PackedVector2Array, o: Array, h: float) -> void:
	var c := Vector2(float(o[0]), float(o[1]))
	var hh := maxf(h, 90.0)
	_m("glass").prism(poly, 0.0, hh, Color(1, 1, 1), 4.0, 4.0, true)
	_m("stone").prism(_shrink(poly, c, 1.01), 0.0, 6.0, Color(0.9, 0.9, 0.9), 4.0, 4.0, true)
	_m("stone").prism(_shrink(poly, c, 1.005), hh - 1.0, hh + 0.4, Color(0.95, 0.95, 0.95), 4.0, 4.0, true)
	_m("glass").prism(_shrink(poly, c, 0.7), hh, hh + 8.0, Color(0.85, 0.9, 1.0), 4.0, 4.0, true)
	_m("gold").prism(_shrink(poly, c, 0.72), hh + 8.0, hh + 8.4, Color(1, 1, 1), 4.0, 4.0, true)
	_col_poly(poly, minf(hh, 30.0))


## Xalqlar do'stligi saroyi: keng to'rtburchak hajm, jigarrang vertikal qovurg'alar, chiqib turgan tom, keng zinapoya.
func _lm_dostlik(poly: PackedVector2Array, o: Array, _h: float) -> void:
	var c := Vector2(float(o[0]), float(o[1]))
	var fr := _front(o)
	var dir: Vector2 = fr[0]; var fw: float = fr[1]; var dep: float = fr[2]
	var body_h := 24.0
	_m("stone").prism(poly, 0.0, 3.0, Color(0.85, 0.82, 0.76), 4.0, 4.0, true)
	_m("shade").prism(_shrink(poly, c, 0.97), 3.0, body_h, Color(0.32, 0.3, 0.3), 4.0, 4.0, false)
	# vertikal qovurg'alar (perimetr bo'ylab har 2.4 m)
	var n := poly.size()
	for i in n:
		var a := poly[i]; var b := poly[(i + 1) % n]
		var L := a.distance_to(b)
		var dd := (b - a) / maxf(L, 0.01)
		var fa := atan2(dd.y, dd.x)
		var cnt := floori(L / 2.4)
		for k in cnt:
			var q := a + dd * (float(k) + 0.5) * (L / maxf(cnt, 1))
			_m("fin").box_prism(q, fa, 0.5, 1.6, 3.0, body_h, Color(1, 1, 1))
	_m("stone").prism(_shrink(poly, c, 1.06), body_h, body_h + 2.0, Color(0.9, 0.88, 0.84), 4.0, 4.0, true)
	var fang := atan2(dir.y, dir.x) + PI / 2.0
	for s in 4:
		_m("stone").box_prism(c + dir * (dep * 0.5 + 2.0 + s * 1.2), fang, fw * 0.7, 1.2, 0.0, 1.6 - s * 0.4, Color(1, 1, 1))
	_col_poly(poly, body_h)


## Bunyodkor (Milliy) stadioni: oq tashqi panjara-devor, ichida qiya tribuna, yashil maydon, aylana soyabon.
func _lm_bunyodkor(poly: PackedVector2Array, o: Array, h: float) -> void:
	var c := Vector2(float(o[0]), float(o[1]))
	var hh := maxf(h, 24.0)
	_m("white").prism(poly, 0.0, hh, Color(1, 1, 1), 4.0, 4.0, false)
	_m("glass").prism(_shrink(poly, c, 0.995), hh * 0.25, hh * 0.85, Color(0.7, 0.75, 0.8), 4.0, 4.0, false)
	# tribuna: tashqi chetdan ichkariga pasayuvchi halqa
	var outer := _shrink(poly, c, 0.97)
	var inner := _shrink(poly, c, 0.62)
	var m = _m("stone")
	var cnt := outer.size()
	for i in cnt:
		var a0 := Vector3(outer[i].x, hh - 2.0, outer[i].y); var a1 := Vector3(outer[(i + 1) % cnt].x, hh - 2.0, outer[(i + 1) % cnt].y)
		var b0 := Vector3(inner[i].x, 1.0, inner[i].y); var b1 := Vector3(inner[(i + 1) % cnt].x, 1.0, inner[(i + 1) % cnt].y)
		var nrm := (a1 - a0).cross(b0 - a0).normalized()
		if nrm.y < 0.0:
			nrm = -nrm
		for q in [a0, a1, b1, a0, b1, b0]:
			m._push(q, nrm, Vector2(q.x + q.z, q.y), Color(0.75, 0.2, 0.18) if i % 2 == 0 else Color(0.18, 0.35, 0.7))
	# soyabon halqasi
	var rim := _shrink(poly, c, 1.01)
	var rim_in := _shrink(poly, c, 0.8)
	var mw = _m("white")
	for i in cnt:
		var a0 := Vector3(rim[i].x, hh + 0.5, rim[i].y); var a1 := Vector3(rim[(i + 1) % cnt].x, hh + 0.5, rim[(i + 1) % cnt].y)
		var b0 := Vector3(rim_in[i].x, hh + 2.5, rim_in[i].y); var b1 := Vector3(rim_in[(i + 1) % cnt].x, hh + 2.5, rim_in[(i + 1) % cnt].y)
		for q in [a0, a1, b1, a0, b1, b0]:
			mw._push(q, Vector3.UP, Vector2(q.x, q.z), Color(1, 1, 1))
	# maydon
	_m("grass").cap(_shrink(poly, c, 0.6), 1.05, Color(1, 1, 1))
	_col_poly(poly, hh)
