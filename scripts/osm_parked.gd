extends Node3D
const CarFactory = preload("res://scripts/car_factory.gd")
const RoadGraph = preload("res://scripts/road_graph.gd")
## To'xtab turgan mashinalar (haqiqiy xarita): avtoturargohlar (amenity=parking) qatorlarda va
## hovli ichidagi xizmat yo'llari (highway=service) chetida. O'yinchi atrofida 110 m halqa,
## har 30 m siljishda qayta yig'iladi. Har model bitta MultiMesh (sirtlar materiali bo'yicha birlashtirilgan),
## kuzov rangi MultiMesh instance rangi bilan -> jami ~25 chizish chaqiruvi. Yaqindagilariga to'qnashuv qutisi.

## Faqat o'zimiz noldan yasagan modellar (internetdan olingan mashinalar olib tashlandi, 2026-12-13).
## Yangi o'z modelimiz tayyor bo'lsa shu ro'yxatga qo'shiladi: [fayl yo'li, uzunlik].
## Neksus/Uchqun/Matis: _bake eshik tugunlarini noto'g'ri joylaydi (yonida qora teshik), tuzatilguncha faqat Kobra.
const MODELS := [["res://assets/cars/kobra.glb", 4.5]]
const RING := 170.0       # uzoq halqa: o'sha haqiqiy model, soddalashtirilgan LOD (~15% uchburchak)
const NEAR_TRIS := 24000
const NEAR := 35.0        # yaqin halqa: haqiqiy model (to'liq detal faqat yaqinda, RTX 3050 da uchburchaklar 3 mln edi)
const FAR_TRIS := 3000     # uzoq halqa LOD: bir mashinaga taxminan shuncha uchburchak
const REBUILD := 25.0
const COL_R := 60.0
const CELL := 64.0
const PAINT := [Color(0.95, 0.95, 0.94), Color(0.93, 0.93, 0.92), Color(0.1, 0.1, 0.11), Color(0.55, 0.59, 0.62),
	Color(0.72, 0.74, 0.76), Color(0.25, 0.3, 0.45), Color(0.6, 0.12, 0.12), Color(0.78, 0.72, 0.6), Color(0.2, 0.35, 0.25)]

var city: Node3D
var graph
var _models: Array = []        # [{mesh, L, W}]
var _mmi: Array[MultiMeshInstance3D] = []
var _slots := {}               # katak (64 m) -> Array[[pos Vector2, yaw, model, color]] (talab bo'yicha hisoblanadi)
var _park_cells := {}          # katak -> [maydon indekslari]
var _far_mmi: Array[MultiMeshInstance3D] = []
var _shadow_mmi: Array[MultiMeshInstance3D] = []   # yaqin mashinalar soyasi: LOD nusxadan
var _center := Vector2(1e9, 1e9)
var _body: StaticBody3D
var _shapes: Array[CollisionShape3D] = []
var stats := {"cars": 0}
var _ao_mmi: MultiMeshInstance3D


func setup(c: Node3D) -> void:
	city = c
	graph = c.graph
	for m in MODELS:
		var mesh := _bake(m[0], m[1])
		if mesh:
			# o'z Kobramiz to'liq detalda ~100k uchburchak: to'xtab turgan mashinaga yengil nusxa yetadi
			var full_t := _tris(mesh["mesh"])
			var near: ArrayMesh = mesh["mesh"]
			for step in 3:
				if _tris(near) <= NEAR_TRIS:
					break
				var nx := _lod_mesh(near, 0.15)
				if _tris(nx) >= _tris(near) * 0.95:
					break
				near = nx
			mesh["mesh"] = near
			print("[parked] near ", full_t, " -> ", _tris(near))
			_models.append(mesh)
	for i in _models.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _models[i]["mesh"]
		mm.instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF     # soyani yengil nusxa beradi (_shadow_mmi)
		add_child(mi)
		_mmi.append(mi)
	_body = StaticBody3D.new()
	add_child(_body)
	for i in _models.size():
		var fm := MultiMesh.new()
		fm.transform_format = MultiMesh.TRANSFORM_3D
		fm.use_colors = true
		var full_t := _tris(_models[i]["mesh"])
		var lm: ArrayMesh = _models[i]["mesh"]
		for it in 5:     # meshoptimizer bir urinishda ~30% gacha kamaytiradi: bir necha marta takrorlaymiz
			var nx := _lod_mesh(lm, 0.005)
			if _tris(nx) >= _tris(lm) * 0.95:
				break
			lm = nx
			if _tris(lm) <= FAR_TRIS:
				break
		fm.mesh = lm
		print("[parked] ", String(MODELS[i][0]).get_file(), " tris ", full_t, " -> far ", _tris(lm))
		var fmi := MultiMeshInstance3D.new()
		fmi.multimesh = fm
		fmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # uzoqdagi soyalar ko'rinmaydi, lekin soya kaskadlarida qayta chiziladi
		add_child(fmi)
		_far_mmi.append(fmi)
		var sm := MultiMesh.new()
		sm.transform_format = MultiMesh.TRANSFORM_3D
		sm.mesh = lm
		var smi := MultiMeshInstance3D.new()
		smi.multimesh = sm
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		add_child(smi)
		_shadow_mmi.append(smi)
	_index_parkings()


## Model sahnasini bitta ArrayMesh ga: har material uchun bitta sirt, ichki salon va raqamlar tashlanadi.
func _bake(path: String, L: float) -> Dictionary:
	if not ResourceLoader.exists(path) or load(path) == null:
		return {}
	var root: Node3D = CarFactory.real_model(path, CarFactory.SPECS[0])
	var meshes: Array[MeshInstance3D] = []
	CarFactory._collect(root, meshes)
	var groups := {}    # material -> [verts, normals, uvs, indices]
	for mi in meshes:
		if not mi.visible:
			continue
		var nm := String(mi.name).to_lower()
		if nm.contains("interior") or nm.contains("plate") or nm.contains("int_"):
			continue
		var xf: Transform3D = CarFactory._rel_xform(mi, root)
		var nb: Basis = xf.basis.inverse().transposed()
		for si in mi.mesh.get_surface_count():
			var mat: Material = mi.get_active_material(si)
			if mat == null or mat.resource_name.begins_with("int_"):
				continue
			var a := mi.mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ns = a[Mesh.ARRAY_NORMAL]
			var us = a[Mesh.ARRAY_TEX_UV]
			var ix = a[Mesh.ARRAY_INDEX]
			if not groups.has(mat):
				groups[mat] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedInt32Array()]
			var g: Array = groups[mat]
			var base: int = (g[0] as PackedVector3Array).size()
			for vi in vs.size():
				g[0].append(xf * vs[vi])
				g[1].append((nb * (ns[vi] if ns != null else Vector3.UP)).normalized())
				g[2].append(us[vi] if us != null else Vector2.ZERO)
			if ix != null:
				for q in ix:
					g[3].append(base + q)
			else:
				for q in vs.size():
					g[3].append(base + q)
	root.free()
	if groups.is_empty():
		return {}
	var am := ArrayMesh.new()
	for mat in groups:
		var g: Array = groups[mat]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = g[0]
		arr[Mesh.ARRAY_NORMAL] = g[1]
		arr[Mesh.ARRAY_TEX_UV] = g[2]
		arr[Mesh.ARRAY_INDEX] = g[3]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var m2: Material = mat
		if mat is BaseMaterial3D and (mat as BaseMaterial3D).resource_name.to_lower().contains("bodymat") or (mat as BaseMaterial3D).resource_name.to_lower() == "paint":
			# kuzov: instance rangi (MultiMesh rangi COLOR orqali keladi)
			var bm: BaseMaterial3D = (mat as BaseMaterial3D).duplicate()
			bm.vertex_color_use_as_albedo = true
			bm.albedo_color = Color(1, 1, 1)
			m2 = bm
		am.surface_set_material(am.get_surface_count() - 1, m2)
	var ab := am.get_aabb()
	return {"mesh": am, "L": L, "W": minf(ab.size.x, ab.size.z), "H": ab.size.y}


## Haqiqiy modelning soddalashtirilgan nusxasi (meshoptimizer LOD): uzoqda ham o'sha mashina, quti emas.
func _lod_mesh(am: ArrayMesh, keep: float) -> ArrayMesh:
	var im := ImporterMesh.new()
	for si in am.get_surface_count():
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, am.surface_get_arrays(si), [], {}, am.surface_get_material(si))
	im.generate_lods(25.0, 60.0, [])
	var out := ArrayMesh.new()
	for si in im.get_surface_count():
		var arr: Array = im.get_surface_arrays(si)
		var full: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var best := full
		for li in im.get_surface_lod_count(si):
			var ix: PackedInt32Array = im.get_surface_lod_indices(si, li)
			if ix.size() >= 36 and ix.size() >= int(full.size() * keep) and ix.size() < best.size():
				best = ix
		arr[Mesh.ARRAY_INDEX] = best
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(out.get_surface_count() - 1, im.get_surface_material(si))
	return out


## Avtoturargoh maydonlarini kataklarga yozib qo'yadi (joylar keyin, kerak bo'lganda hisoblanadi).
func _index_parkings() -> void:
	var doc: Dictionary = city.doc
	for ai in doc["areas"].size():
		var a: Dictionary = doc["areas"][ai]
		if a["k"] != "parking":
			continue
		var poly: PackedVector2Array = city.P(a["pts"])
		if poly.size() < 3:
			continue
		var r := Rect2(poly[0], Vector2.ZERO)
		for p in poly:
			r = r.expand(p)
		if r.get_area() > 40000.0:
			continue    # juda katta (bozor, stadion oldi): bo'sh qolsin
		for x in range(floori(r.position.x / CELL), floori(r.end.x / CELL) + 1):
			for y in range(floori(r.position.y / CELL), floori(r.end.y / CELL) + 1):
				var k := Vector2i(x, y)
				if not _park_cells.has(k):
					_park_cells[k] = []
				_park_cells[k].append(ai)


## Tozalangan joy (bozor, maydon) qo'shilganda keshlangan joylar qayta hisoblanadi.
func reset_slots() -> void:
	_slots.clear()
	_center = Vector2(1e9, 1e9)    # keyingi update() hammasini qayta quradi


func _cell_slots(k: Vector2i) -> Array:
	if _slots.has(k):
		return _slots[k]
	var out: Array = []
	var cr := Rect2(Vector2(k) * CELL, Vector2(CELL, CELL))
	var doc: Dictionary = city.doc
	# 1) avtoturargohlar: eng uzun tomon bo'ylab qatorlar
	for ai in _park_cells.get(k, []):
		var poly: PackedVector2Array = city.P(doc["areas"][ai]["pts"])
		var best := 0.0
		var dir := Vector2.RIGHT
		for i in poly.size():
			var d := poly[(i + 1) % poly.size()] - poly[i]
			if d.length() > best:
				best = d.length()
				dir = d.normalized()
		var nrm := Vector2(-dir.y, dir.x)
		var u0 := 1e9; var u1 := -1e9; var v0 := 1e9; var v1 := -1e9
		for p in poly:
			u0 = minf(u0, p.dot(dir)); u1 = maxf(u1, p.dot(dir))
			v0 = minf(v0, p.dot(nrm)); v1 = maxf(v1, p.dot(nrm))
		var v := v0 + 3.0
		var row := 0
		while v < v1 - 2.5:
			var u := u0 + 1.6
			while u < u1 - 1.4:
				var p := dir * u + nrm * v
				if cr.has_point(p):
					var hs := _hash(p)
					if (hs % 100) < 68 and Geometry2D.is_point_in_polygon(p, poly) and not city._tree_on_road(p, false) and not city._tree_blocked(p):
						var yaw := atan2(nrm.x, nrm.y) + (PI if (row % 2 == 1) != ((hs / 100) % 9 == 0) else 0.0)
						out.append(_slot(p, yaw, hs))
				u += 2.7
			v += 5.6 if row % 2 == 0 else 7.0    # ikki qator -> o'tish yo'lagi
			row += 1
	# 2) hovli xizmat yo'llari: bir tomonda, chetdan tashqarida
	var edges: Array = doc["edges"]
	for e in graph.edges_near(cr.get_center(), CELL * 0.75):
		if graph.e_rank[e] != 0 or String(edges[e]["hw"]) != "service":
			continue
		var L: float = graph.e_len[e]
		if L < 14.0:
			continue
		var line: PackedVector2Array = graph.e_pts[e]
		var cw: float = graph.carriage_width(e)
		var side := 1.0 if (e % 2 == 0) else -1.0
		var d := 5.0
		while d < L - 5.0:
			var sp: Array = RoadGraph.sample(line, d)
			var q: Vector2 = sp[0]
			var t: Vector2 = sp[1]
			var p: Vector2 = q + Vector2(-t.y, t.x) * side * (cw / 2.0 + 1.25)
			if cr.has_point(p):
				var hs := _hash(p)
				if (hs % 100) < 45 and not city._tree_on_road(p, false) and not city._tree_blocked(p):
					out.append(_slot(p, atan2(t.x, t.y) + (PI if hs % 2 == 0 else 0.0), hs))
			d += 5.2
	if _slots.size() > 3000:
		_slots.clear()
	_slots[k] = out
	return out


func _hash(p: Vector2) -> int:
	return absi(int(floor(p.x * 3.0)) * 73856093 ^ int(floor(p.y * 3.0)) * 19349663)


func _slot(p: Vector2, yaw: float, hs: int) -> Array:
	return [p, yaw, (hs / 7) % _models.size(), PAINT[(hs / 31) % PAINT.size()]]


## O'yinchi atrofidagi mashinalarni yangilaydi (osm_city._sl_process dan chaqiriladi).
func update(focus: Vector3) -> void:
	var f := Vector2(focus.x, focus.z)
	if f.distance_to(_center) < REBUILD or _models.is_empty():
		return
	_center = f
	var per: Array = []
	for i in _models.size():
		per.append([])
	var near: Array = []
	var far: Array = []
	var k0 := Vector2i(floori((f.x - RING) / CELL), floori((f.y - RING) / CELL))
	var k1 := Vector2i(floori((f.x + RING) / CELL), floori((f.y + RING) / CELL))
	for x in range(k0.x, k1.x + 1):
		for y in range(k0.y, k1.y + 1):
			for s in _cell_slots(Vector2i(x, y)):
				var p: Vector2 = s[0]
				var dd := p.distance_to(f)
				if dd > RING or city.tree_near(p, 2.6):
					continue
				if dd < NEAR:
					per[s[2]].append(s)
				else:
					far.append(s)
				if dd < COL_R:
					near.append(s)
	var fper: Array = []
	for i in _models.size():
		fper.append([])
	for s in far:
		fper[s[2]].append(s)
	for i in _models.size():
		var fmm := _far_mmi[i].multimesh
		var fl: Array = fper[i]
		fmm.instance_count = fl.size()
		for j in fl.size():
			var s: Array = fl[j]
			var p: Vector2 = s[0]
			fmm.set_instance_transform(j, Transform3D(Basis(Vector3.UP, s[1]), Vector3(p.x, 0.0, p.y)))
			fmm.set_instance_color(j, s[3])
	var total := 0
	for i in _models.size():
		var mm := _mmi[i].multimesh
		var list: Array = per[i]
		mm.instance_count = list.size()
		var smm := _shadow_mmi[i].multimesh
		smm.instance_count = list.size()
		for j in list.size():
			var s: Array = list[j]
			var p: Vector2 = s[0]
			mm.set_instance_transform(j, Transform3D(Basis(Vector3.UP, s[1]), Vector3(p.x, 0.0, p.y)))
			mm.set_instance_color(j, s[3])
			smm.set_instance_transform(j, Transform3D(Basis(Vector3.UP, s[1]), Vector3(p.x, 0.0, p.y)))
		total += list.size()
	stats["cars"] = total
	stats["far"] = far.size()
	# mashina ostidagi yumshoq AO dog'i (yaqin + 90 m gacha uzoq)
	if _ao_mmi == null and city.has_method("ao_blob_mesh"):
		var am := MultiMesh.new()
		am.transform_format = MultiMesh.TRANSFORM_3D
		am.mesh = city.ao_blob_mesh()
		_ao_mmi = MultiMeshInstance3D.new()
		_ao_mmi.multimesh = am
		_ao_mmi.material_override = city.ao_blob_mat()
		_ao_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_ao_mmi)
	if _ao_mmi:
		var aol: Array = []
		for i in _models.size():
			aol.append_array(per[i])
		for s2 in far:
			if (s2[0] as Vector2).distance_to(f) < 90.0:
				aol.append(s2)
		var amm := _ao_mmi.multimesh
		amm.instance_count = aol.size()
		for j in aol.size():
			var s3: Array = aol[j]
			var p3: Vector2 = s3[0]
			var md: Dictionary = _models[s3[2]]
			amm.set_instance_transform(j, Transform3D(Basis(Vector3.UP, s3[1]) * Basis.from_scale(Vector3(float(md["W"]) * 0.75, 1.0, float(md["L"]) * 0.62)), Vector3(p3.x, 0.1, p3.y)))
	# to'qnashuv qutilari
	while _shapes.size() < near.size():
		var cs := CollisionShape3D.new()
		cs.shape = BoxShape3D.new()
		_body.add_child(cs)
		_shapes.append(cs)
	for i in _shapes.size():
		var cs := _shapes[i]
		if i >= near.size():
			cs.disabled = true
			continue
		var s: Array = near[i]
		var md: Dictionary = _models[s[2]]
		(cs.shape as BoxShape3D).size = Vector3(float(md["W"]), 1.4, float(md["L"]))
		var p: Vector2 = s[0]
		cs.transform = Transform3D(Basis(Vector3.UP, s[1]), Vector3(p.x, 0.75, p.y))
		cs.disabled = false


static func _tris(m: Mesh) -> int:
	var n := 0
	for si in m.get_surface_count():
		var a: Array = m.surface_get_arrays(si)
		n += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if a[Mesh.ARRAY_INDEX] != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return n
