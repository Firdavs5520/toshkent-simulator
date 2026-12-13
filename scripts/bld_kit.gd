extends RefCounted
## Modulli fasad to'plami: Blenderda noldan yasalgan deraza, balkon, podyezd, do'kon modullarini
## (tools/bldkit/kit.py -> assets/bldkit/<kit>.glb) OSM bino izining har qirrasi bo'ylab teradi.
##
## Har modul = bitta fasad oralig'i (BW) x bitta qavat (FH). Yaqin masofada (NEAR) modullar MultiMesh bo'lib
## chiziladi, uzoqda esa oddiy prizma devor (osm_city oyna teksturasi) qoladi.
## Fon oqimida ishlaydi: add_building() faqat ma'lumot yig'adi, emit() tugunlarni yaratadi (sahnaga qo'shmaydi).

const NEAR := 230.0           # modullar shu masofagacha ko'rinadi, undan nari prizma
const SMALL := 110.0          # konditsioner, antenna, quvur
const LO_D := 90.0            # shu masofadan nari modullarning yengil (_lo) varianti
const CELL := 64.0            # MultiMesh bo'laklari: ko'rinish masofasi va kesish bino guruhi bo'yicha ishlashi uchun
const KITS := ["p5", "p9"]

var meshes := {}              # "p5/win_wood" -> Mesh
var dims := {}                # "p5" -> {BW, FH, PL, PAR}
var atlas_mat: ShaderMaterial
var glass_mat: ShaderMaterial
var lod_mats := {}            # kit -> ShaderMaterial
var roof_mat: StandardMaterial3D
var ok := false


func load_kits() -> void:
	var alb := load("res://assets/bldkit/atlas_albedo.png") as Texture2D
	if alb == null:
		return
	atlas_mat = ShaderMaterial.new()
	atlas_mat.shader = load("res://scripts/shaders/bldkit_atlas.gdshader")
	atlas_mat.set_shader_parameter("albedo_tex", alb)
	atlas_mat.set_shader_parameter("normal_tex", load("res://assets/bldkit/atlas_normal.png"))
	atlas_mat.set_shader_parameter("orm_tex", load("res://assets/bldkit/atlas_orm.png"))
	roof_mat = StandardMaterial3D.new()
	roof_mat.albedo_texture = load("res://assets/bldkit/roof_albedo.png")
	roof_mat.normal_enabled = true
	roof_mat.normal_texture = load("res://assets/bldkit/roof_normal.png")
	roof_mat.roughness = 0.93
	roof_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	glass_mat = ShaderMaterial.new()
	glass_mat.shader = load("res://scripts/shaders/bldkit_glass.gdshader")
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
				am.surface_set_material(si, glass_mat if is_glass else atlas_mat)
			meshes["%s/%s" % [kit, mi.name]] = am
		root.free()
	ok = not meshes.is_empty()


func set_night(nt: float) -> void:
	if atlas_mat:
		atlas_mat.set_shader_parameter("bounce", 0.09 * (1.0 - nt))
	if glass_mat:
		glass_mat.set_shader_parameter("night", nt)
		for k in lod_mats:
			lod_mats[k].set_shader_parameter("night", nt)


## Bir plitka uchun yig'uvchi.
class Batch:
	var xf := {}       # mesh kaliti -> Array[Transform3D]
	var cu := {}       # mesh kaliti -> Array[Color] (INSTANCE_CUSTOM)

	var lod := {}      # kit@bo'lak -> [tepalar, normal, UV (bay, balandlik), UV2 (paket), rang]: uzoq LOD prizma
	var cell := "0,0"  # joriy bino qaysi bo'lakda (set_cell)
	var roof := {}     # bo'lak -> [tepalar, UV]: tekis tom (o'z bitum teksturasi bilan)

	func roof_cap(poly: PackedVector2Array, y: float) -> void:
		var idx := Geometry2D.triangulate_polygon(poly)
		if idx.is_empty():
			return
		if not roof.has(cell):
			roof[cell] = [PackedVector3Array(), PackedVector2Array()]
		var R: Array = roof[cell]
		var vs: PackedVector3Array = R[0]; var us: PackedVector2Array = R[1]
		for i in range(0, idx.size(), 3):
			var p0 := poly[idx[i]]; var p1 := poly[idx[i + 1]]; var p2 := poly[idx[i + 2]]
			var tri := [p0, p2, p1] if (p1 - p0).cross(p2 - p0) < 0.0 else [p0, p1, p2]   # yuqoriga qarasin
			for p in tri:
				vs.append(Vector3(p.x, y, p.y)); us.append(p / 4.0)
		roof[cell] = [vs, us]
	var lo := {}       # yengil varianti bor kalitlar (bld_kit.meshes dan)
	var sh := {}       # soya qutisi (_sh) bor kalitlar

	func set_cell(p: Vector2) -> void:
		cell = "%d,%d" % [floori(p.x / CELL), floori(p.y / CELL)]

	func lod_quad(kit_in: String, a: Vector2, b: Vector2, out: Vector2, y1: float, u1: float, pk: Vector2, col: Color) -> void:
		var kit := kit_in + "@" + cell
		if not lod.has(kit):
			lod[kit] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedVector2Array(), PackedColorArray()]
		var L: Array = lod[kit]
		var N := Vector3(out.x, 0, out.y)
		var A0 := Vector3(a.x, 0, a.y); var B0 := Vector3(b.x, 0, b.y)
		var A1 := Vector3(a.x, y1, a.y); var B1 := Vector3(b.x, y1, b.y)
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
func add_panel(batch: Batch, kit: String, poly_in: PackedVector2Array, lv: int, seed_v: int, tint: Color, road_dist: Callable) -> Vector2:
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
	var shops_ok: bool = road_e >= 0 and road_e != ent_e and road_best < 28.0 and hf(seed_v, 11) < 0.55
	var stride := 2 + h32(seed_v, 3) % 2
	var phase := h32(seed_v, 4) % stride
	var orn := hf(seed_v, 5) < 0.4 and not (lv >= 4 and hf(seed_v, 14) < 0.7)
	var gf_bars := hf(seed_v, 6)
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
		var flags := (1 if blank_edge else 0) | (2 if ei == ent_e and not blank_edge else 0) | (4 if is_road else 0) | (8 if nobalc else 0)
		var nent_l := maxi(1, roundi(L / float(D.get("ENT", 16.5))))
		batch.lod_quad(kit, a, a + d * L, out, top + PAR + 0.04, float(cnt),
			Vector2(float(cnt + 1024 * lv + 16384 * nent_l), float(flags + 32 * int(e["i"]))),
			Color(tint.r, tint.g, tint.b, float(seed_v) / 16777216.0))
		for c in cnt:
			var u := (float(c) + 0.5) * BW * sx
			var p := a + d * u
			var col_key := h32(seed_v, e["i"], c)
			var two := not blank_edge and hf(col_key, 1) < 0.3
			var balc_col := not blank_edge and not ents.has(c) and (c + phase) % stride == 0 and c > 0 and c < cnt - 1
			if blank_edge or nobalc:
				balc_col = false
			for f in lv:
				var y := 0.0 if f == 0 else PL + f * FH
				var t := Transform3D(basis, Vector3(p.x, y, p.y))
				var r := h32(col_key, f, 7)
				var cust := Color(tint.r, tint.g, tint.b, hf(r, 2))
				var key := ""
				var style := _win_style(hf(r, 3))
				if blank_edge:
					key = ("blank_gf" if f == 0 else ("blank_orn" if orn and f >= 1 and f < lv - 1 and (c % 2 == 0) else "blank"))
				elif ents.has(c):
					key = "entrance" if f == 0 else "stair"
				elif f == 0:
					if is_road and c > 0 and c < cnt - 1 and hf(col_key, 9) < 0.7:
						key = "shop%d" % (h32(col_key, 10) % 3)
					else:
						var bars := hf(r, 4) < gf_bars
						if two:
							key = "win_wood_two_gf_bars"
						else:
							key = "win_%s_gf%s" % [style, "_bars" if bars else ""]
				elif balc_col:
					var bk := hf(h32(col_key, f, 21), 1)
					var kind := "open" if bk < 0.33 else ("alu" if bk < 0.7 else "diy")
					key = "balc_%s%s" % [kind, "_top" if f == lv - 1 and kind != "open" else ""]
				elif two:
					key = "win_%s_two" % ("pvc" if style == "pvc" else "wood")
				else:
					key = "win_%s" % style
				batch.put(kit + "/" + key, t, cust)
				# konditsioner / antenna: deraza yonida, ba'zi xonadonlarda
				if not blank_edge and not ents.has(c) and f >= 1 and not balc_col:
					var q := hf(r, 5)
					if q < 0.34:
						var side := -1.0 if hf(r, 6) < 0.5 else 1.0
						var ax := Vector3(d.x, 0, d.y)
						var at := t.origin + ax * side * (BW * sx * 0.5 - 0.55) + Vector3.UP * 0.35
						batch.put(kit + "/ac", Transform3D(Basis(ax, Vector3.UP, Vector3(out.x, 0, out.y)), at), cust)
					elif q > 0.96:
						var ax2 := Vector3(d.x, 0, d.y)
						batch.put(kit + "/dish", Transform3D(Basis(ax2, Vector3.UP, Vector3(out.x, 0, out.y)), t.origin + ax2 * 1.1 + Vector3.UP * 2.2), cust)
			# parapet
			batch.put(kit + "/parapet", Transform3D(basis, Vector3(p.x, top, p.y)), Color(tint.r, tint.g, tint.b, 0.5))
		# yon devordagi katta mozaika panno (girih, ikat, paxta, quyosh): ko'p Toshkent uylarida bor
		if blank_edge and lv >= 4 and L >= 3.0 * BW - 0.2 and hf(seed_v, 14) < 0.7:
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


static func _win_style(x: float) -> String:
	if x < 0.38:
		return "wood"
	if x < 0.52:
		return "wood_brown"
	return "pvc"


## Tomdagi lift/zinapoya qutilari (podyezd soni bo'yicha).
func add_roof(batch: Batch, kit: String, obb: Array, roof_y: float, seed_v: int) -> void:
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
		for i in vs.size():
			st.set_normal(Vector3.UP)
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
		mm.mesh = mesh
		mm.instance_count = xs.size()
		for i in xs.size():
			mm.set_instance_transform(i, xs[i])
			mm.set_instance_custom_data(i, cs[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		var small: bool = key.ends_with("/ac") or key.ends_with("/dish") or key.ends_with("/pipe")
		var is_lo := key.ends_with("_lo")
		var full_lo := batch.lo.has(key)    # yengil varianti bor to'liq modul: faqat LO_D gacha
		mmi.visibility_range_end = SMALL if small else (LO_D if full_lo else NEAR)
		if key.contains("/mos"):
			mmi.visibility_range_end = far_end * 0.6
		mmi.visibility_range_end_margin = 10.0
		if is_lo:
			mmi.visibility_range_begin = LO_D
			mmi.visibility_range_begin_margin = 10.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		# soyani faqat _sh qutilari tashlaydi (balkon, podyezd, do'kon, tomdagi quti); devor soyasi LOD prizmadan
		if key.ends_with("_sh"):
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			mmi.visibility_range_end = NEAR
		else:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.name = "kit_" + kc.replace("/", "_").replace("@", "_").replace(",", "_")
		node.add_child(mmi)
