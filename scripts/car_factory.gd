extends RefCounted
## Mashina modellari.
## Kuzov yon profildan yasaladi (yuqori qismi torayadi, haqiqiy mashinadek).
## Meshlar va materiallar keshlanadi: 50 ta mashina ham kompyuterni qiynamaydi.
## Haqiqiy 3D model qo'shish: assets/cars/ papkasiga kobra.glb, neksus.glb ... faylini qo'ying.
## Nomlar o'yin uchun o'ylab topilgan: asl brend nomlari va logotiplari ishlatilmaydi.

const SPECS := [
	{"name": "Kobra", "kind": "oilaviy sedan", "col": Color(0.95, 0.95, 0.94), "L": 4.5, "W": 1.75, "max": 33.0, "acc": 9.0, "shape": "sedan", "price": 0, "tank": 45.0},
	{"name": "Neksus", "kind": "klassik sedan", "col": Color(0.55, 0.59, 0.62), "L": 4.48, "W": 1.66, "max": 30.0, "acc": 8.0, "shape": "sedan", "price": 60000000, "tank": 48.0},
	{"name": "Uchqun", "kind": "kichik xetchbek", "col": Color(0.82, 0.21, 0.18), "L": 3.64, "W": 1.59, "max": 28.0, "acc": 8.5, "shape": "hatch", "price": 45000000, "tank": 35.0},
	{"name": "Damoq", "kind": "mikroavtobus", "col": Color(0.95, 0.95, 0.93), "L": 3.7, "W": 1.45, "max": 24.0, "acc": 6.5, "shape": "van", "price": 50000000, "tank": 38.0},
	{"name": "Matis", "kind": "juda kichik mashina", "col": Color(0.44, 0.69, 0.29), "L": 3.46, "W": 1.49, "max": 26.0, "acc": 8.0, "shape": "hatch", "price": 30000000, "tank": 35.0},
	# ikki g'ildirakli (231, 232)
	{"name": "Shamol", "kind": "mototsikl", "col": Color(0.08, 0.08, 0.1), "L": 2.1, "W": 0.8, "max": 38.0, "acc": 12.0, "shape": "moto", "price": 15000000, "tank": 14.0, "two": true},
	{"name": "Chumoli", "kind": "skuter", "col": Color(0.92, 0.72, 0.18), "L": 1.8, "W": 0.7, "max": 17.0, "acc": 7.0, "shape": "scooter", "price": 6000000, "tank": 7.0, "two": true},
	{"name": "Velosiped", "kind": "velosiped (ijara)", "col": Color(0.15, 0.55, 0.85), "L": 1.75, "W": 0.6, "max": 8.5, "acc": 3.2, "shape": "bike", "price": -1, "tank": 1.0, "two": true, "rent": true},
	{"name": "Samokat", "kind": "elektr samokat (ijara)", "col": Color(0.2, 0.8, 0.4), "L": 1.1, "W": 0.5, "max": 7.5, "acc": 3.0, "shape": "samokat", "price": -1, "tank": 1.0, "two": true, "rent": true},
	# retro mashinalar: faqat avtoshou kunida sotiladi (293)
	{"name": "Oqqush", "kind": "retro sedan (kolleksiya)", "col": Color(0.86, 0.82, 0.7), "L": 4.7, "W": 1.8, "max": 29.0, "acc": 6.5, "shape": "sedan", "price": 35000000, "tank": 55.0, "show": true},
	{"name": "Lochin", "kind": "retro sedan (kolleksiya)", "col": Color(0.22, 0.32, 0.5), "L": 4.5, "W": 1.72, "max": 27.0, "acc": 6.0, "shape": "sedan", "price": 25000000, "tank": 50.0, "show": true},
]
## Tasodifiy yo'l harakati va to'xtab turgan mashinalar faqat shu birinchi N tadan olinadi (to'rt g'ildirakli).
const CARS := 5
const MOTO := 5
const SCOOTER := 6
const BIKE := 7
const SAMOKAT := 8
const RETRO1 := 9
const RETRO2 := 10

# Yon profil (z, y), metrda.
const PROFILES := {
	"sedan": {"ref": 4.5, "roof": 1.46,
		"body": [[2.2, 0.32], [2.25, 0.68], [2.1, 0.9], [1.25, 1.02], [0.55, 1.45], [-0.75, 1.42], [-1.35, 1.03], [-2.1, 0.98], [-2.25, 0.78], [-2.25, 0.32]],
		"glass": [[1.28, 1.0], [0.57, 1.44], [-0.77, 1.435], [-1.37, 1.0]]},
	"hatch": {"ref": 3.6, "roof": 1.48,
		"body": [[1.75, 0.32], [1.8, 0.65], [1.7, 0.88], [0.85, 1.0], [0.2, 1.48], [-1.7, 1.42], [-1.8, 1.0], [-1.8, 0.32]],
		"glass": [[0.9, 1.0], [0.22, 1.47], [-1.72, 1.43], [-1.82, 1.05]]},
	"van": {"ref": 3.7, "roof": 2.0,
		"body": [[1.85, 0.32], [1.85, 1.0], [1.75, 1.55], [1.45, 2.0], [-1.75, 2.0], [-1.85, 1.95], [-1.85, 0.32]],
		"glass": [[1.88, 1.25], [1.78, 1.52], [1.46, 1.96], [-1.87, 1.82], [-1.87, 1.25]]},
}

static var _mesh_cache := {}
static var _mat_cache := {}

static func mat(c: Color, rough := 0.5, metal := 0.0, key := "") -> StandardMaterial3D:
	var k := key + str(c) + str(rough) + str(metal)
	if _mat_cache.has(k):
		return _mat_cache[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	_mat_cache[k] = m
	return m

static func paint(c: Color) -> StandardMaterial3D:
	var k := "paint" + str(c)
	if _mat_cache.has(k):
		return _mat_cache[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = 0.45
	m.roughness = 0.2
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	m.clearcoat_roughness = 0.05
	_mat_cache[k] = m
	return m

static func glow(c: Color, energy: float, shared := true) -> StandardMaterial3D:
	var k := "glow" + str(c) + str(energy)
	if shared and _mat_cache.has(k):
		return _mat_cache[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	if shared:
		_mat_cache[k] = m
	return m

static func box_mesh(size: Vector3) -> BoxMesh:
	var k := "box" + str(size)
	if _mesh_cache.has(k):
		return _mesh_cache[k]
	var bm := BoxMesh.new()
	bm.size = size
	_mesh_cache[k] = bm
	return bm

static func _box(parent: Node3D, pos: Vector3, size: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = box_mesh(size)
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

static func _hw(y: float, width: float, taper: float) -> float:
	return width / 2.0 * (1.0 - taper * clampf((y - 0.95) / 0.55, 0.0, 1.0))

## Yon profildan kuzov: tepasi toraygan, shunda haqiqiy mashinadek ko'rinadi.
static func extrude(pts: Array, scale_z: float, width: float, taper := 0.13) -> ArrayMesh:
	var k := "ex2" + str(pts) + str(scale_z) + str(width)
	if _mesh_cache.has(k):
		return _mesh_cache[k]
	var poly := PackedVector2Array()
	for p in pts:
		poly.append(Vector2(p[0] * scale_z, p[1]))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := Geometry2D.triangulate_polygon(poly)
	for side in [1.0, -1.0]:
		for i in range(0, tris.size(), 3):
			var idx := [tris[i], tris[i + 1], tris[i + 2]]
			if side < 0:
				idx.reverse()
			for j in idx:
				var p: Vector2 = poly[j]
				st.add_vertex(Vector3(side * _hw(p.y, width, taper), p.y, p.x))
	var n := poly.size()
	for i in n:
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % n]
		var a1 := Vector3(_hw(a.y, width, taper), a.y, a.x)
		var a2 := Vector3(-_hw(a.y, width, taper), a.y, a.x)
		var b1 := Vector3(_hw(b.y, width, taper), b.y, b.x)
		var b2 := Vector3(-_hw(b.y, width, taper), b.y, b.x)
		for v in [a1, b2, b1, a1, a2, b2]:
			st.add_vertex(v)
	st.generate_normals()
	var mesh := st.commit()
	_mesh_cache[k] = mesh
	return mesh

static func _wheel_meshes() -> Array:
	if _mesh_cache.has("wheel"):
		return _mesh_cache["wheel"]
	var tm := CylinderMesh.new()
	tm.top_radius = 0.33
	tm.bottom_radius = 0.33
	tm.height = 0.22
	tm.radial_segments = 20
	var rm := CylinderMesh.new()
	rm.top_radius = 0.21
	rm.bottom_radius = 0.21
	rm.height = 0.235
	rm.radial_segments = 10
	_mesh_cache["wheel"] = [tm, rm]
	return [tm, rm]

static func _wheel(parent: Node3D, pos: Vector3, front: bool, wheels: Array, rim: Material) -> void:
	var meshes := _wheel_meshes()
	var piv := Node3D.new()
	piv.position = pos
	var spin := Node3D.new()
	var t := MeshInstance3D.new()
	t.mesh = meshes[0]
	t.material_override = mat(Color(0.04, 0.04, 0.04), 0.85)
	t.rotation.z = PI / 2.0
	spin.add_child(t)
	var r := MeshInstance3D.new()
	r.mesh = meshes[1]
	r.material_override = rim
	r.rotation.z = PI / 2.0
	spin.add_child(r)
	piv.add_child(spin)
	parent.add_child(piv)
	wheels.append([piv, spin, front])

static func roof_height(spec: Dictionary) -> float:
	if not PROFILES.has(spec["shape"]):
		return 1.3
	return float(PROFILES[spec["shape"]]["roof"])

## Mototsikl, skuter, velosiped va samokat: oddiy shakllardan, g'ildiraklari aylanadi.
static func build_two(spec: Dictionary, tuning := {}) -> Node3D:
	var root := Node3D.new()
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	var kind: String = spec["shape"]
	var L: float = spec["L"]
	var col: Color = tuning.get("color", spec["col"])
	var paint_m := paint(col)
	var metal := mat(Color(0.7, 0.72, 0.75), 0.3, 0.9)
	var dark := mat(Color(0.05, 0.05, 0.06), 0.8)
	var r := 0.33 if kind in ["moto", "bike"] else (0.22 if kind == "scooter" else 0.1)
	var wheels := []
	for k in [1.0, -1.0]:
		var piv := Node3D.new()
		piv.position = Vector3(0, r, k * (L / 2.0 - r))
		var spin := Node3D.new()
		var t := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = r
		tm.bottom_radius = r
		tm.height = 0.09 if kind in ["bike", "samokat"] else 0.16
		tm.radial_segments = 18
		t.mesh = tm
		t.material_override = dark
		t.rotation.z = PI / 2.0
		spin.add_child(t)
		var hub := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = r * 0.7
		hm.bottom_radius = r * 0.7
		hm.height = tm.height + 0.01
		hm.radial_segments = 8
		hub.mesh = hm
		hub.material_override = metal
		hub.rotation.z = PI / 2.0
		spin.add_child(hub)
		piv.add_child(spin)
		body.add_child(piv)
		wheels.append([piv, spin, k > 0.0])
	match kind:
		"moto":
			_box(body, Vector3(0, 0.62, 0.05), Vector3(0.32, 0.36, 1.0), paint_m)      # bak va rama
			_box(body, Vector3(0, 0.82, -0.35), Vector3(0.3, 0.1, 0.7), dark)          # o'rindiq
			_box(body, Vector3(0, 0.45, -0.1), Vector3(0.28, 0.3, 0.5), metal)        # dvigatel
			_box(body, Vector3(0.18, 0.35, -0.6), Vector3(0.08, 0.08, 0.7), metal)    # glushitel
			_box(body, Vector3(0, 1.0, 0.72), Vector3(0.7, 0.04, 0.04), metal)        # rul
			_box(body, Vector3(0, 0.85, 0.78), Vector3(0.22, 0.2, 0.12), glow(tuning.get("lamp", Color(1, 0.95, 0.8)), 2.5))
		"scooter":
			_box(body, Vector3(0, 0.38, -0.25), Vector3(0.42, 0.36, 0.8), paint_m)
			_box(body, Vector3(0, 0.62, -0.3), Vector3(0.36, 0.1, 0.6), dark)
			_box(body, Vector3(0, 0.3, 0.3), Vector3(0.36, 0.08, 0.5), paint_m)       # oyoq qo'yish
			_box(body, Vector3(0, 0.65, 0.62), Vector3(0.36, 0.7, 0.12), paint_m)     # old qalqon
			_box(body, Vector3(0, 1.05, 0.65), Vector3(0.6, 0.05, 0.05), metal)
			_box(body, Vector3(0, 0.88, 0.7), Vector3(0.16, 0.14, 0.06), glow(Color(1, 0.95, 0.8), 2.0))
		"bike":
			for seg in [[Vector3(0, 0.55, 0.15), Vector3(0.05, 0.05, 0.75), 0.45], [Vector3(0, 0.62, -0.22), Vector3(0.05, 0.05, 0.6), -0.9],
					[Vector3(0, 0.42, -0.32), Vector3(0.05, 0.05, 0.55), 0.0], [Vector3(0, 0.62, 0.55), Vector3(0.05, 0.05, 0.6), 0.35]]:
				var b := _box(body, seg[0], seg[1], paint_m)
				b.rotation.x = seg[2]
			_box(body, Vector3(0, 0.9, -0.3), Vector3(0.14, 0.05, 0.24), dark)       # egar
			_box(body, Vector3(0, 0.95, 0.62), Vector3(0.55, 0.03, 0.03), metal)     # rul
		"samokat":
			_box(body, Vector3(0, 0.14, 0), Vector3(0.16, 0.05, 0.9), dark)           # taxta
			var st := _box(body, Vector3(0, 0.6, 0.47), Vector3(0.04, 0.95, 0.04), paint_m)
			st.rotation.x = -0.12
			_box(body, Vector3(0, 1.07, 0.53), Vector3(0.45, 0.03, 0.03), metal)
	root.set_meta("wheels", wheels)
	root.set_meta("two", true)
	return root

## tuning: {"color": Color, "rim": Color, "tint": 0..1, "low": metr, "neon": Color}
## extra: "" | "police" | "ambulance" | "wedding"
## Haqiqiy model sozlamalari: burilish (old tomon +z bo'lishi uchun), logotip/nishon mesh nomlari.
const MODEL_FIX := {
	# kobra: o'zimiz noldan chizgan model (tools/carmodel, Blender skripti): g'ildiraklar, eshiklar va rul alohida tugunlar
	"kobra": {"yaw": 0.0, "glb_wheels": true, "cabin_fixed": true, "cabin": {"hip": Vector3(0.37, 0.53, -0.15), "eye": Vector3(0.37, 1.22, -0.26),
		"wheel": Vector3(0.37, 0.90, 0.323), "wheel_tilt": -0.42}, "badges": [0.735, 0.95], "plates": [0.44, 0.565]},
	# Neksus: tayyor CC BY model (sMoKi), tools/carmodel/import_ready.py bilan eshik/g'ildirak/salon qo'shilgan
	"neksus": {"yaw": 0.0, "glb_wheels": true, "cabin_fixed": true, "cabin": {"hip": Vector3(0.37, 0.502, -0.124), "eye": Vector3(0.37, 1.193, -0.234), "wheel": Vector3(0.37, 0.764, 0.317), "wheel_tilt": -0.42}, "badges": [0.64, 0.86], "plates": [0.40, 0.38],
		"lamps": {"front": Vector3(0.53, 0.62, 2.27), "rear": Vector3(0.67, 0.69, -2.3)}},
	"uchqun": {"yaw": 0.0, "glb_wheels": true, "cabin_fixed": true, "cabin": {"hip": Vector3(0.339, 0.498, -0.246), "eye": Vector3(0.339, 1.204, -0.343), "wheel": Vector3(0.339, 0.846, 0.171), "wheel_tilt": -0.42}, "badges": [0.691, 0.893], "plates": [0.414, 0.531]},
	"damoq": {"yaw": PI, "cabin": {"hip": Vector3(0.32, 0.85, 0.95)}, "wheel_a": 0.0, "badges": [0.8, 1.0], "plates": [0.55, 0.84]},
	"matis": {"yaw": 0.0, "glb_wheels": true, "cabin_fixed": true, "cabin": {"hip": Vector3(0.318, 0.461, -0.243), "eye": Vector3(0.318, 1.144, -0.343), "wheel": Vector3(0.318, 0.783, 0.189), "wheel_tilt": -0.42}, "badges": [0.639, 0.827], "plates": [0.383, 0.492]},
}
const OWN_GLB := "res://assets/cars/kobra.glb"
const KOBRA_L := 4.5

## O'z modelimizdagi "paint" materialini kerakli rangga almashtiradi (tuning rangi ham ishlaydi).
static func _repaint(n: Node, col: Color, mask := "") -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh != null:
			for i in mi.mesh.get_surface_count():
				var m := mi.mesh.surface_get_material(i)
				if m == null:
					continue
				var mn := String(m.resource_name).to_lower()
				if mn.begins_with("painttex"):
					var pm := _paint_tex(m, col, mask)
					if pm:
						mi.set_surface_override_material(i, pm)
				elif mn.begins_with("paint"):
					mi.set_surface_override_material(i, paint(col))
	for ch in n.get_children():
		_repaint(ch, col, mask)

## Tayyor modelning teksturali kuzovi: maska (<model>_mask.png) ostidagi och kulrang joy rangga ko'paytiriladi,
## zang, iflos, rezina va chiroqlar o'z holicha qoladi.
static var _ptex := {}
static func _paint_tex(m: Material, col: Color, mpath: String) -> Material:
	var base := m as BaseMaterial3D
	if base == null:
		return null
	var key := str(base.get_instance_id()) + str(col)
	if _ptex.has(key):
		return _ptex[key]
	if mpath == "" or not ResourceLoader.exists(mpath):
		return null
	var d := base.duplicate() as BaseMaterial3D
	var im := Image.create(4, 4, false, Image.FORMAT_RGB8)
	im.fill(col)
	d.detail_enabled = true
	d.detail_mask = load(mpath)
	d.detail_albedo = ImageTexture.create_from_image(im)
	d.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	_ptex[key] = d
	return d

const LOGO_WORDS := ["logo", "badge", "emblem", "chevrolet", "daewoo", "chevy", "znachok", "emblema"]
static var _models := {}

## .glb mashinani o'yinga moslaydi: uzunligi spec["L"] ga, old tomoni +z ga, g'ildiraklar yerga.
## Logotiplar yashiriladi, kuzov rangi tuning/spec rangiga bo'yaladi.
static func real_model(path: String, spec: Dictionary) -> Node3D:
	var key := path.get_file().get_basename()
	var scene: PackedScene = _models.get(path, null)
	if scene == null:
		scene = load(path)
		_models[path] = scene
	var inst: Node3D = scene.instantiate()
	var holder := Node3D.new()
	holder.add_child(inst)
	var fix: Dictionary = MODEL_FIX.get(key, {})
	inst.rotation.y = float(fix.get("yaw", 0.0))
	# umumiy chegaralar
	var aabb := AABB()
	var first := true
	var meshes: Array[MeshInstance3D] = []
	_collect(inst, meshes)
	for mi in meshes:
		var nm := String(mi.name).to_lower()
		var hide := false
		for w in LOGO_WORDS:
			if nm.contains(w):
				hide = true
		if hide:
			mi.visible = false
			continue
		mi.visibility_range_end = 190.0       # uzoqdagi yo'l harakati chizilmaydi (tuman ortida)
		mi.visibility_range_end_margin = 15.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		var t := _rel_xform(mi, holder)
		var b := t * mi.get_aabb()
		aabb = b if first else aabb.merge(b)
		first = false
	# eng uzun gorizontal o'q z bo'lsin
	if aabb.size.x > aabb.size.z * 1.2:
		inst.rotation.y += PI / 2.0
		aabb = AABB()
		first = true
		for mi in meshes:
			if not mi.visible:
				continue
			var b2 := _rel_xform(mi, holder) * mi.get_aabb()
			aabb = b2 if first else aabb.merge(b2)
			first = false
	var L: float = spec["L"]
	var k := L / maxf(0.01, aabb.size.z)
	inst.scale = Vector3.ONE * k
	var c := aabb.get_center() * k
	inst.position = Vector3(-c.x, -aabb.position.y * k, -c.z)
	# nishon va asl raqam lavhalari: old/orqa markazidagi kichik yassi bo'laklar (o'yin o'z raqamini qo'yadi)
	var Wm: float = spec["W"]
	for mi in meshes:
		if not mi.visible:
			continue
		var b3 := _rel_xform(mi, holder) * mi.get_aabb()
		var cc := b3.get_center()
		var mx := maxf(b3.size.x, maxf(b3.size.y, b3.size.z))
		var thin := minf(b3.size.x, minf(b3.size.y, b3.size.z))
		if absf(cc.x) < Wm * 0.18 and absf(cc.z) > L * 0.36 and mx < 0.62 and thin < 0.08 and cc.y < 1.3:
			mi.visible = false
			continue
		# salon ichidagi qismlar (o'rindiq, panel, rul): faqat yaqindan chiziladi (FPS uchun)
		var nm2 := String(mi.name).to_lower()
		var inner := false
		for w in ["interior", "bancos", "banco", "painel", "steering", "seat", "dash", "volante", "salon"]:
			if nm2.contains(w):
				inner = true
		if not inner and b3.size.x < Wm * 0.8 and b3.size.z < L * 0.55 and b3.position.y > 0.2 and b3.end.y < aabb.size.y * k * 0.85 and absf(cc.x) < Wm * 0.36 and absf(cc.z) < L * 0.3:
			inner = true
		if inner:
			mi.visibility_range_end = 28.0
			mi.visibility_range_end_margin = 4.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.set_meta("len", L)
	holder.set_meta("roof", aabb.size.y * k)
	holder.set_meta("wheels", [])
	# modelning o'z g'ildiraklari (wheel_fl > wheel_fl_spin), eshiklari (door_fl ... ilgak nuqtasida) va ruli (steer_wheel)
	if fix.get("glb_wheels", false):
		var wl2 := []
		for wk in ["fl", "fr", "rl", "rr"]:
			var piv := inst.find_child("wheel_" + wk, true, false) as Node3D
			if piv:
				var sp := piv.find_child("wheel_" + wk + "_spin", true, false) as Node3D
				wl2.append([piv, sp if sp else piv, wk.begins_with("f")])
		holder.set_meta("wheels", wl2)
	var dd := {}
	for dk in ["door_fl", "door_fr", "door_rl", "door_rr"]:
		var dn := inst.find_child(dk, true, false)
		if dn:
			dd[dk] = dn
	holder.set_meta("doors", dd)
	var sn := inst.find_child("steerwheel", true, false)
	if sn:
		holder.set_meta("steer_node", sn)
	# asl g'ildiraklari yo'q yoki noto'g'ri modelga o'zimizniki (aylanadi)
	if fix.has("own_wheels"):
		for mi in meshes:
			if String(mi.name).to_lower().begins_with("roda"):
				mi.visible = false
		var wl := []
		var rim := mat(Color(0.75, 0.76, 0.78), 0.25, 0.9)
		var wz: float = L * float(fix["own_wheels"])
		for sx in [-1.0, 1.0]:
			for fz in [-1.0, 1.0]:
				_wheel(holder, Vector3(sx * (Wm / 2.0 - 0.1), 0.31, fz * wz), fz > 0, wl, rim)
		holder.set_meta("wheels", wl)
	# asl brend nishonlari o'rniga o'yinning o'z belgisi (old va orqa markazda)
	var bys: Array = fix.get("badges", [])
	var pys: Array = fix.get("plates", [])
	var bz: Array = _badge_z(key, meshes, holder, bys)
	for j in bz.size():
		_emblem(holder, Vector3(0, float(bys[j]), float(bz[j])), j == 0)
	var pz: Array = _badge_z(key + "_p", meshes, holder, pys)
	if pz.size() == 2:
		holder.set_meta("plates", [Vector3(0, float(pys[0]), float(pz[0]) + 0.02), Vector3(0, float(pys[1]), float(pz[1]) - 0.02)])
	var cab := _cabin(key, meshes, holder, spec)
	if key == "kobra" and absf(float(spec["L"]) - KOBRA_L) > 0.01:
		# Kobra boshqa mashina o'rnida: o'tirish nuqtalari model bilan birga kichrayadi
		var sk := float(spec["L"]) / KOBRA_L
		for ck in ["hip", "eye", "wheel"]:
			if cab.has(ck):
				cab[ck] = (cab[ck] as Vector3) * sk
	holder.set_meta("cabin", cab)
	holder.set_meta("lamps", fix.get("lamps", {}))   # fara/orqa chiroq oynalari (o'yinchi mashinasi yoritadi)
	return holder

## Salon o'lchamlari nur bilan topiladi: haydovchi o'rindig'i (yostiq balandligi, suyanchiq),
## ko'z nuqtasi (tom ostidan pastroq) va rul. Natija keshda.
static var _cab_cache := {}
static func _ray_all(meshes: Array[MeshInstance3D], top: Node3D, from: Vector3, dir: Vector3, max_d: float) -> float:
	var best := max_d
	for mi in meshes:
		if not mi.visible or mi.mesh == null:
			continue
		var t := _rel_xform(mi, top)
		var inv := t.affine_inverse()
		var tm: TriangleMesh = _tri(mi)
		if tm == null:
			continue
		var hit: Dictionary = tm.intersect_ray(inv * from, (inv.basis * dir).normalized())
		if hit.is_empty():
			continue
		var d: float = from.distance_to(t * Vector3(hit["position"]))
		if d < best:
			best = d
	return best

static var _tri_cache := {}
static func _tri(mi: MeshInstance3D) -> TriangleMesh:
	var id := mi.mesh.get_instance_id()
	if not _tri_cache.has(id):
		_tri_cache[id] = mi.mesh.generate_triangle_mesh()
	return _tri_cache[id]

static func _cabin(key: String, meshes: Array[MeshInstance3D], top: Node3D, spec: Dictionary) -> Dictionary:
	var fix: Dictionary = MODEL_FIX.get(key, {})
	var W: float = spec["W"]
	var hip: Vector3 = fix.get("cabin", {}).get("hip", Vector3(W * 0.21, 0.5, -0.2))
	# ko'z: tosdan 0.64 m yuqori, biroz oldinda; rul: ko'zdan pastda va oldinda
	var c := {"hip": hip, "eye": hip + Vector3(0, 0.64, 0.1), "wheel": hip + Vector3(0, 0.3, 0.52)}
	for k in fix.get("cabin", {}):
		c[k] = fix["cabin"][k]
	if fix.get("cabin_fixed", false):
		return c
	# rul markazi: ko'zdan oldinga-pastga nurlar; yaqin (0.85 m gacha) urilgan burchaklar oralig'ining o'rtasi
	var eye: Vector3 = c["eye"]
	if fix.has("wheel_a"):
		var wa: float = fix["wheel_a"]
		if wa <= 0.0:
			c["no_emblem"] = true
			return c
		var wdir := Vector3(0, -wa, 1).normalized()
		var wd := _ray_all(meshes, top, eye, wdir, 1.6)
		if wd < 1.6:
			c["wheel"] = eye + wdir * (wd - 0.012)
			c["wheel_tilt"] = -atan(wa)
		return c
	var hits := []
	for i in 40:
		var a := 0.15 + i * 0.02
		var dir := Vector3(0, -a, 1).normalized()
		var d := _ray_all(meshes, top, eye, dir, 0.9)
		if d < 0.88 and d > 0.25:
			hits.append([a, d])
	if hits.size() >= 3:
		var mid: Array = hits[hits.size() / 2]
		var dir2 := Vector3(0, -float(mid[0]), 1).normalized()
		c["wheel"] = eye + dir2 * (float(mid[1]) - 0.012)
		c["wheel_tilt"] = -atan2(float(mid[0]), 1.0) + 0.0
	return c

static var _bz_cache := {}

## Old (+z) va orqa (-z) yuzaning o'rta chizig'idagi z ni topadi: berilgan balandlikdagi eng chetki uchlar.
static func _badge_z(key: String, meshes: Array[MeshInstance3D], top: Node3D, ys: Array) -> Array:
	if ys.size() < 2:
		return []
	if _bz_cache.has(key):
		return _bz_cache[key]
	# old va orqa tomondan markaz chizig'i bo'ylab nur: birinchi uchragan yuza
	var best := [-1e9, 1e9]
	for mi in meshes:
		if not mi.visible or mi.mesh == null:
			continue
		var t := _rel_xform(mi, top)
		var inv := t.affine_inverse()
		var tm: TriangleMesh = mi.mesh.generate_triangle_mesh()
		if tm == null:
			continue
		for j in 2:
			var from := Vector3(0, float(ys[j]), 20.0 if j == 0 else -20.0)
			var dir := Vector3(0, 0, -1.0 if j == 0 else 1.0)
			var hit: Dictionary = tm.intersect_ray(inv * from, (inv.basis * dir).normalized())
			if hit.is_empty():
				continue
			var w: Vector3 = t * Vector3(hit["position"])
			if j == 0 and w.z > best[0]:
				best[0] = w.z
			elif j == 1 and w.z < best[1]:
				best[1] = w.z
	var res := []
	if best[0] > -1e8 and best[1] < 1e8:
		res = [best[0] + 0.012, best[1] - 0.012]
	_bz_cache[key] = res
	return res

## O'yinning o'z belgisi: xrom oval ichida firuza "T" shakli (hech bir real brendga o'xshamaydi).
static func _emblem(parent: Node3D, pos: Vector3, front: bool) -> Node3D:
	var e := Node3D.new()
	e.position = pos
	e.rotation.y = 0.0 if front else PI
	parent.add_child(e)
	var oval := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.085
	cm.bottom_radius = 0.085
	cm.height = 0.02
	cm.radial_segments = 20
	oval.mesh = cm
	oval.rotation.x = PI / 2.0
	oval.scale = Vector3(1.55, 1.0, 1.0)
	oval.material_override = mat(Color(0.82, 0.83, 0.85), 0.15, 1.0, "chrome")
	e.add_child(oval)
	var inner := MeshInstance3D.new()
	var im := CylinderMesh.new()
	im.top_radius = 0.07
	im.bottom_radius = 0.07
	im.height = 0.022
	im.radial_segments = 20
	inner.mesh = im
	inner.rotation.x = PI / 2.0
	inner.scale = Vector3(1.55, 1.0, 1.0)
	inner.position.z = 0.002
	inner.material_override = mat(Color(0.05, 0.06, 0.08), 0.3, 0.2, "emb_dark")
	e.add_child(inner)
	var mark := glow(Color(0.2, 0.88, 0.78), 0.6)
	_box(e, Vector3(0, 0.025, 0.014), Vector3(0.12, 0.022, 0.01), mark)
	_box(e, Vector3(0, -0.01, 0.014), Vector3(0.024, 0.07, 0.01), mark)
	return e

static func _collect(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for ch in n.get_children():
		_collect(ch, out)

static func _rel_xform(n: Node3D, top: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != top:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t

## Yo'l harakati uchun tayyor modellar (assets/vehicles): [fayl, uzunlik m, turi, bo'yaladimi]
const TRAFFIC := {
	"civil": [["veh_ace11", 4.0, true], ["veh_carter98", 4.9, true], ["veh_compact07", 3.0, true], ["veh_illinois90", 5.0, true],
		["veh_kiri10", 4.4, true], ["veh_lolita91", 4.0, true], ["veh_milano95", 3.9, true], ["veh_sigil07", 4.4, true],
		["veh_tozzo98", 4.4, true], ["veh_trinity03", 4.4, true], ["veh_urban10", 4.3, true], ["veh_club90", 2.6, true]],
	"taxi": [["veh_taxi", 5.0, false]],
	"police": [["veh_police_sedan", 5.0, false], ["veh_police_suv", 4.4, false]],
	"ambulance": [["veh_ambulance", 5.2, false]],
	"work": [["veh_pickup", 5.2, true], ["veh_tow_truck", 5.7, false]],
	"bus": [["veh_bus", 11.0, false]],
	"moto": [["veh_motorcycle", 2.1, false]],
}
const TRAFFIC_YAW := {"veh_carter98": PI, "veh_illinois90": PI, "veh_sigil07": PI, "veh_trinity03": PI,
	"veh_police_sedan": PI, "veh_police_suv": PI, "veh_bus": PI}
const HIDE_MATS := ["numberplate", "carbadge", "badge", "logo", "emblem"]

## Tayyor modelni yo'l harakati uchun moslaydi: uzunligi L, old tomoni +z, g'ildiraklar yerda,
## asl raqam va nishonlar yashiriladi, o'yinning o'z raqami qo'yiladi. Natijada meta "W", "L", "roof".
static func traffic_model(file: String, L: float, col := Color(0, 0, 0, 0), livery := "") -> Node3D:
	var path := "res://assets/vehicles/" + file + ".glb"
	var scene: PackedScene = _models.get(path, null)
	if scene == null:
		scene = load(path)
		_models[path] = scene
	var root := Node3D.new()
	var holder := Node3D.new()
	root.add_child(holder)
	var inst: Node3D = scene.instantiate()
	holder.add_child(inst)
	var meshes: Array[MeshInstance3D] = []
	_collect(inst, meshes)
	var ab := AABB()
	var wheel_y := 1e9
	var head_c := Vector3.ZERO
	var heads := 0
	var first := true
	for mi in meshes:
		var nm := String(mi.name).to_lower()
		var hide := false
		for si in mi.mesh.get_surface_count():
			var m: Material = mi.get_active_material(si)
			if m:
				var mn := m.resource_name.to_lower()
				for w in HIDE_MATS:
					if mn.contains(w):
						hide = true
		for w in HIDE_MATS:
			if nm.contains(w):
				hide = true
		if hide:
			mi.visible = false
			continue
		var b := _rel_xform(mi, root) * mi.get_aabb()
		if nm.contains("wheel") or nm.contains("tire") or nm.contains("mishelin"):
			wheel_y = minf(wheel_y, b.position.y)
		if nm.contains("headlight"):
			head_c += b.get_center()
			heads += 1
		if nm.contains("lightbar") or nm.contains("suspension"):
			pass
		ab = b if first else ab.merge(b)
		first = false
		mi.visibility_range_end = 190.0
		mi.visibility_range_end_margin = 15.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if nm.contains("interior"):
			mi.visibility_range_end = 30.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# kuzov rangi (bo'yaladigan modellar); militsiya/tez yordam: chet el yozuvlari o'rniga oq kuzov
		if (col.a > 0.0 or livery != "") and not nm.contains("glass"):
			for si in mi.mesh.get_surface_count():
				var bm := mi.get_active_material(si) as BaseMaterial3D
				if bm and bm.resource_name.to_lower().contains("bodymat"):
					var nmat: BaseMaterial3D = bm.duplicate()
					if livery != "":
						nmat.albedo_texture = null
						nmat.albedo_color = Color(0.95, 0.95, 0.94)
					else:
						nmat.albedo_color = col
					mi.set_surface_override_material(si, nmat)
	# uzun o'q z bo'lsin, old tomoni (faralar) +z
	var yaw := 0.0
	# faralar (yoki old bamper) qaysi tomonda: butun model markaziga nisbatan
	if heads == 0:
		for mi in meshes:
			var nm3 := String(mi.name).to_lower()
			if mi.visible and (nm3.contains("bumper_front") or nm3.contains("front_bumper") or nm3.contains("bumper front")):
				head_c += (_rel_xform(mi, root) * mi.get_aabb()).get_center()
				heads += 1
	var long_x := ab.size.x > ab.size.z
	if long_x:
		yaw = -PI / 2.0
		if heads > 0 and head_c.x / heads < ab.get_center().x:
			yaw = PI / 2.0
	elif heads > 0 and head_c.z / heads < ab.get_center().z:
		yaw = PI
	# skrinshotlar bilan tekshirilgan tuzatishlar (avtomatik aniqlash adashgan modellar)
	yaw += float(TRAFFIC_YAW.get(file, 0.0))
	holder.rotation.y = yaw
	var ln := maxf(ab.size.x, ab.size.z)
	var k := L / maxf(0.01, ln)
	holder.scale = Vector3.ONE * k
	var ground := wheel_y if wheel_y < 1e8 else ab.position.y
	var c := ab.get_center()
	# markaz va yerga tushirish (aylantirilgandan keyin)
	var rc := Basis(Vector3.UP, yaw) * Vector3(c.x, 0, c.z) * k
	holder.position = Vector3(-rc.x, -ground * k, -rc.z)
	var W := minf(ab.size.x, ab.size.z) * k
	root.set_meta("L", L)
	root.set_meta("W", W)
	root.set_meta("roof", (ab.end.y - ground) * k)
	return root

## Yo'l harakati mashinasi tayyor modeldan (raqam lavhasi bilan). Model yo'q bo'lsa null.
static func build_traffic(kind: String, rng: RandomNumberGenerator, col := Color(0, 0, 0, 0), extra := "") -> Node3D:
	var list: Array = TRAFFIC.get(kind, [])
	if list.is_empty():
		return null
	var e: Array = list[rng.randi() % list.size()]
	if not ResourceLoader.exists("res://assets/vehicles/" + String(e[0]) + ".glb"):
		return null   # yo'l harakati o'zimizning build() ga o'tadi (Kobra yoki o'z profilimiz)
	var liv := extra if (extra == "police" or extra == "ambulance") else ""
	var m := traffic_model(e[0], float(e[1]), col if bool(e[2]) else Color(0, 0, 0, 0), liv)
	var root := Node3D.new()
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	body.add_child(m)
	var L: float = e[1]
	if kind != "moto":
		var txt := plate_text(extra)
		var py := 0.42 if kind != "bus" else 0.7
		_plate(body, Vector3(0, py, L / 2.0 + 0.02), 0.0, txt, extra)
		_plate(body, Vector3(0, py, -L / 2.0 - 0.02), PI, txt, extra)
		root.set_meta("plate", txt)
	var roof: float = m.get_meta("roof", 1.5)
	if liv != "":
		var W2: float = m.get_meta("W", 1.9)
		var sc := Color(0.1, 0.32, 0.78) if liv == "police" else Color(0.86, 0.1, 0.1)
		var sy := 0.78 if liv == "police" else 1.15
		var word := "POLITSIYA" if liv == "police" else "TEZ YORDAM 103"
		for sx in [-1.0, 1.0]:
			_box(body, Vector3(sx * (W2 / 2.0 - 0.02), sy, 0), Vector3(0.03, 0.17, L * 0.8), mat(sc, 0.35))
			var lb := Label3D.new()
			lb.text = word
			lb.font_size = 64
			lb.pixel_size = 0.0042
			lb.modulate = sc.darkened(0.25)
			lb.outline_size = 0
			lb.position = Vector3(sx * (W2 / 2.0 + 0.005), sy + 0.24, 0)
			lb.rotation.y = sx * PI / 2.0
			body.add_child(lb)
	if extra == "police" or extra == "ambulance":
		var red := glow(Color(1, 0.1, 0.1), 0.0, false)
		var blue := glow(Color(0.15, 0.35, 1), 0.0, false)
		var z := -0.25 if extra == "police" else L * 0.36
		_box(body, Vector3(-0.28, roof + 0.05, z), Vector3(0.42, 0.1, 0.2), red)
		_box(body, Vector3(0.28, roof + 0.05, z), Vector3(0.42, 0.1, 0.2), blue)
		root.set_meta("siren", [red, blue])
	elif kind == "taxi":
		_box(body, Vector3(0, roof + 0.1, -0.2), Vector3(0.7, 0.2, 0.3), glow(Color(1.0, 0.8, 0.1), 0.8))
	elif kind == "bus":
		# yo'nalish tablosi: raqam va manzil (old va orqada)
		var routes := ["51 · CHORSU", "67 · CHILONZOR", "11 · YUNUSOBOD", "93 · SERGELI", "45 · BESHYOG'OCH", "28 · OLMAZOR"]
		var rt: String = routes[rng.randi() % routes.size()]
		for fz in [1.0, -1.0]:
			_box(body, Vector3(0, roof - 0.32, fz * (L / 2.0 + 0.015)), Vector3(1.5, 0.26, 0.02), mat(Color(0.03, 0.03, 0.03), 0.4))
			var lb := Label3D.new()
			lb.text = rt
			lb.font_size = 56
			lb.pixel_size = 0.004
			lb.modulate = Color(1.0, 0.62, 0.1)
			lb.outline_size = 0
			lb.position = Vector3(0, roof - 0.32, fz * (L / 2.0 + 0.03))
			lb.rotation.y = 0.0 if fz > 0 else PI
			body.add_child(lb)
	root.set_meta("wheels", [])
	root.set_meta("L", L)
	root.set_meta("W", m.get_meta("W", 1.8))
	return root

static func build(spec: Dictionary, taxi := false, extra := "", tuning := {}) -> Node3D:
	if spec.get("two", false):
		return build_two(spec, tuning)
	var root := Node3D.new()
	var L: float = spec["L"]
	var W: float = spec["W"]
	var kind: String = spec["shape"]
	var prof: Dictionary = PROFILES[kind]
	var sz: float = L / float(prof["ref"])
	var wheels := []
	var body_root := Node3D.new()
	body_root.name = "Body"
	root.add_child(body_root)
	var glb := "res://assets/cars/" + String(spec["name"]).to_lower() + ".glb"
	# Firdavs 20:34: internetdan olingan modellar olib tashlandi. O'zimiz yasagan model hali yo'q
	# sedan va xetchbeklar o'z Kobramiz (o'lchami va rangi moslanadi); furgon va boshqalar o'z profilimizdan.
	if not ResourceLoader.exists(glb) and kind in ["sedan", "hatch"]:
		glb = OWN_GLB
	if (extra == "" or extra == "police") and ResourceLoader.exists(glb):
		var model := real_model(glb, spec)
		_repaint(model, Color(0.96, 0.96, 0.95) if extra == "police" else tuning.get("color", spec["col"]), glb.get_basename() + "_mask.png")
		body_root.add_child(model)
		var ptxt0: String = tuning.get("plate", "") if tuning.get("plate", "") != "" else plate_text(extra)
		var hl0: float = float(model.get_meta("len", spec["L"])) / 2.0
		var pl: Array = model.get_meta("plates", [Vector3(0, 0.4, hl0 + 0.03), Vector3(0, 0.44, -hl0 - 0.03)])
		_plate(body_root, pl[1], PI, ptxt0, extra)
		_plate(body_root, pl[0], 0.0, ptxt0, extra)
		root.set_meta("plate", ptxt0)
		if taxi:
			_box(body_root, Vector3(0, float(model.get_meta("roof", 1.4)) + 0.1, -0.2), Vector3(0.7, 0.22, 0.3), glow(Color(1.0, 0.8, 0.1), 0.8))
		if extra == "police":
			# oq-ko'k militsiya: yon chiziq, yozuv va tomdagi chiroqlar
			var Wp: float = spec["W"]
			var Lp: float = spec["L"]
			var rp := float(model.get_meta("roof", 1.4))
			var sc := Color(0.1, 0.32, 0.78)
			for sx in [-1.0, 1.0]:
				_box(body_root, Vector3(sx * (Wp / 2.0 + 0.004), 0.7, 0), Vector3(0.02, 0.13, Lp * 0.72), mat(sc, 0.35))
				var lb := Label3D.new()
				lb.text = "POLITSIYA"
				lb.font_size = 64
				lb.pixel_size = 0.004
				lb.modulate = sc.darkened(0.25)
				lb.outline_size = 0
				lb.position = Vector3(sx * (Wp / 2.0 + 0.02), 0.9, -0.1)
				lb.rotation.y = sx * PI / 2.0
				body_root.add_child(lb)
			var red := glow(Color(1, 0.1, 0.1), 0.0, false)
			var blue := glow(Color(0.15, 0.35, 1), 0.0, false)
			_box(body_root, Vector3(0, rp + 0.03, -0.25), Vector3(1.0, 0.05, 0.22), mat(Color(0.08, 0.08, 0.09), 0.5))
			_box(body_root, Vector3(-0.26, rp + 0.09, -0.25), Vector3(0.44, 0.09, 0.18), red)
			_box(body_root, Vector3(0.26, rp + 0.09, -0.25), Vector3(0.44, 0.09, 0.18), blue)
			root.set_meta("siren", [red, blue])
		root.set_meta("wheels", model.get_meta("wheels", []))
		root.set_meta("doors", model.get_meta("doors", {}))
		if model.has_meta("steer_node"):
			root.set_meta("steer_node", model.get_meta("steer_node"))
		root.set_meta("lamps", model.get_meta("lamps", {}))
		return root
	var low: float = tuning.get("low", 0.0)
	body_root.position.y = -low
	var col: Color = tuning.get("color", spec["col"])
	var body := MeshInstance3D.new()
	body.mesh = extrude(prof["body"], sz, W)
	body.material_override = paint(col)
	body_root.add_child(body)
	var glass := MeshInstance3D.new()
	glass.mesh = extrude(prof["glass"], sz, W + 0.03)
	var tint: float = tuning.get("tint", 0.0)
	glass.material_override = mat(Color(0.05, 0.08, 0.11).lerp(Color(0.01, 0.01, 0.01), tint), 0.03, 0.8, "glass")
	body_root.add_child(glass)
	var plastic := mat(Color(0.06, 0.06, 0.07), 0.6)
	_box(body_root, Vector3(0, 0.42, L / 2.0 - 0.02), Vector3(W + 0.02, 0.22, 0.12), plastic)
	_box(body_root, Vector3(0, 0.42, -L / 2.0 + 0.02), Vector3(W + 0.02, 0.22, 0.12), plastic)
	_box(body_root, Vector3(0, 0.3, 0), Vector3(W - 0.1, 0.12, L - 0.4), plastic)
	var hl := glow(tuning.get("lamp", Color(1.0, 0.96, 0.85)), 3.0)
	var tl := glow(Color(0.9, 0.05, 0.05), 2.0)
	var front_y: float = 0.72 if kind != "van" else 0.9
	for s in [-1.0, 1.0]:
		_box(body_root, Vector3(s * W * 0.34, front_y, L / 2.0 + 0.005), Vector3(0.38, 0.12, 0.05), hl)
		_box(body_root, Vector3(s * W * 0.36, front_y + 0.1, -L / 2.0 - 0.005), Vector3(0.32, 0.14, 0.05), tl)
	_box(body_root, Vector3(0, front_y - 0.02, L / 2.0 + 0.01), Vector3(W * 0.4, 0.14, 0.04), plastic)
	# davlat raqamlari (15): oldi va orqasi
	var ptxt: String = tuning.get("plate", "") if tuning.get("plate", "") != "" else plate_text(extra)
	_plate(body_root, Vector3(0, 0.44, -L / 2.0 - 0.055), PI, ptxt, extra)
	_plate(body_root, Vector3(0, 0.42, L / 2.0 + 0.055), 0.0, ptxt, extra)
	root.set_meta("plate", ptxt)
	if kind != "van":
		for s in [-1.0, 1.0]:
			_box(body_root, Vector3(s * (W / 2.0 + 0.06), 1.02, 1.1 * sz), Vector3(0.14, 0.1, 0.18), paint(col))
	var rim_col: Color = tuning.get("rim", Color(0.75, 0.76, 0.78))
	var rim := mat(rim_col, 0.25, 0.9)
	var wz := L * 0.32
	for sx in [-1.0, 1.0]:
		for fz in [-1.0, 1.0]:
			_wheel(root, Vector3(sx * (W / 2.0 - 0.06), 0.33, fz * wz), fz > 0, wheels, rim)
	root.set_meta("wheels", wheels)
	var neon = tuning.get("neon", null)
	if neon != null:
		var nl := OmniLight3D.new()
		nl.light_color = neon
		nl.light_energy = 1.5
		nl.omni_range = 3.5
		nl.position = Vector3(0, 0.15, 0)
		root.add_child(nl)
		_box(body_root, Vector3(0, 0.22, 0), Vector3(W - 0.2, 0.03, L - 0.6), glow(neon, 4.0))
	var roof_y := float(prof["roof"])
	if taxi:
		_box(body_root, Vector3(0, roof_y + 0.12, -0.2 * sz), Vector3(0.7, 0.22, 0.3), glow(Color(1.0, 0.8, 0.1), 0.8))
	if extra == "police" or extra == "ambulance":
		var stripe := Color(0.1, 0.3, 0.75) if extra == "police" else Color(0.85, 0.1, 0.1)
		_box(body_root, Vector3(0, 0.62 if extra == "police" else 0.75, 0), Vector3(W + 0.015, 0.16, L * 0.86), mat(stripe, 0.3))
		var red := glow(Color(1, 0.1, 0.1), 0.0, false)
		var blue := glow(Color(0.15, 0.35, 1), 0.0, false)
		var z := -0.1 if extra == "police" else 1.0
		_box(body_root, Vector3(-0.3, roof_y + 0.08, z), Vector3(0.5, 0.14, 0.26), red)
		_box(body_root, Vector3(0.3, roof_y + 0.08, z), Vector3(0.5, 0.14, 0.26), blue)
		root.set_meta("siren", [red, blue])
	elif extra == "wedding":
		var cols := [Color(1, 1, 1), Color(0.95, 0.3, 0.45), Color(0.95, 0.85, 0.3)]
		for i in 5:
			var b := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.18
			sm.height = 0.36
			b.mesh = sm
			b.material_override = mat(cols[i % 3], 0.3)
			b.position = Vector3(-0.6 + i * 0.3, front_y + 0.25, L / 2.0 - 0.3)
			body_root.add_child(b)
		_box(body_root, Vector3(0, roof_y + 0.05, 0), Vector3(0.08, 0.04, 1.6), mat(Color(0.95, 0.3, 0.45), 0.4))
	return root

static var _plate_rng := RandomNumberGenerator.new()
const PLATE_LETTERS := "ABCDEHKMOPTXY"
const REGIONS := ["01", "01", "01", "10", "20", "25", "30", "40", "50", "60", "70", "75", "80", "90", "95"]

## O'zbekiston formati: "01 A 123 BC" (shaxsiy). Militsiya: "01 1234 M"-ga o'xshash, alohida.
static func plate_text(extra := "") -> String:
	var r := _plate_rng
	var L := PLATE_LETTERS
	if extra == "police":
		return "01 %04d M" % r.randi_range(1, 9999)
	return "%s %s %03d %s%s" % [REGIONS[r.randi() % REGIONS.size()], L[r.randi() % L.length()], r.randi_range(1, 999),
		L[r.randi() % L.length()], L[r.randi() % L.length()]]

static func _plate(parent: Node3D, pos: Vector3, rot_y: float, txt: String, extra: String) -> void:
	var back := Color(0.95, 0.95, 0.93) if extra != "police" else Color(0.15, 0.3, 0.75)
	var b := _box(parent, pos, Vector3(0.52, 0.12, 0.02), mat(back, 0.4))
	b.visibility_range_end = 60.0
	var flag := _box(parent, pos + Vector3(0.22 * (1.0 if rot_y == 0.0 else -1.0), 0, 0.012 * (1.0 if rot_y == 0.0 else -1.0)), Vector3(0.06, 0.1, 0.005), mat(Color(0.1, 0.55, 0.8), 0.5))
	flag.visibility_range_end = 40.0
	var l := Label3D.new()
	l.text = txt
	l.font_size = 40
	l.pixel_size = 0.0016
	l.outline_size = 0
	l.modulate = Color(0.05, 0.05, 0.05) if extra != "police" else Color(1, 1, 1)
	l.position = pos + Vector3(-0.035 * (1.0 if rot_y == 0.0 else -1.0), 0, 0.013 * (1.0 if rot_y == 0.0 else -1.0))
	l.rotation.y = rot_y
	l.visibility_range_end = 35.0
	l.no_depth_test = false
	l.shaded = true
	parent.add_child(l)

## Salon: rul chap tomonda (O'zbekistondagidek).
## Haqiqiy model saloni: asl salon ko'rinadi, faqat rul o'rtasidagi brend belgisi o'yin belgisi bilan yopiladi.
static func build_real_interior(cab: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Interior"
	var s := Node3D.new()
	s.name = "Steer"
	root.add_child(s)
	var l := Label3D.new()
	l.name = "Speedo"
	l.visible = false
	root.add_child(l)
	if not cab.get("no_emblem", false):
		var e := _emblem(root, Vector3(cab["wheel"]), false)
		e.rotation.x = float(cab.get("wheel_tilt", -0.4))
		e.scale = Vector3.ONE * 0.72
		# rul markazidagi asl belgi ustiga chiqishi uchun haydovchi tomonga suramiz
		if cab.has("eye"):
			var to_eye: Vector3 = (Vector3(cab["eye"]) - e.position).normalized()
			e.position += to_eye * 0.045
	return root

static func build_interior(spec: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Interior"
	if spec.get("two", false):
		var s := Node3D.new()
		s.name = "Steer"
		root.add_child(s)
		var l := Label3D.new()
		l.name = "Speedo"
		root.add_child(l)
		return root
	var W: float = spec["W"]
	var L: float = spec["L"]
	var roof := roof_height(spec)
	var dark := mat(Color(0.08, 0.08, 0.09), 0.7)
	var trim := mat(Color(0.22, 0.2, 0.18), 0.8)
	var seat := mat(Color(0.18, 0.15, 0.13), 0.9)
	var dash_z := 0.75 if spec["shape"] != "van" else 1.2
	_box(root, Vector3(0, 0.95, dash_z), Vector3(W - 0.15, 0.32, 0.55), dark)
	_box(root, Vector3(0, 1.13, dash_z - 0.15), Vector3(W - 0.2, 0.04, 0.4), trim)
	_box(root, Vector3(0, roof - 0.06, -0.1), Vector3(W - 0.1, 0.05, L * 0.55), trim)
	for s in [-1.0, 1.0]:
		var pil := _box(root, Vector3(s * (W / 2.0 - 0.12), (roof + 1.0) / 2.0, dash_z + 0.25), Vector3(0.09, roof - 1.0, 0.09), trim)
		pil.rotation.x = 0.45
		_box(root, Vector3(s * (W / 2.0 - 0.08), 0.85, -0.2), Vector3(0.06, 0.45, 2.0), trim)
		_box(root, Vector3(s * 0.38, 0.7, -0.3), Vector3(0.5, 0.18, 0.55), seat)
		_box(root, Vector3(s * 0.38, 1.05, -0.58), Vector3(0.5, 0.65, 0.12), seat)
	_box(root, Vector3(0, 0.8, -0.1), Vector3(0.22, 0.2, 0.8), dark)
	var steer := Node3D.new()
	steer.name = "Steer"
	steer.position = Vector3(0.38, 1.08, dash_z - 0.35)
	steer.rotation.x = -0.45
	var tor := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.15
	tm.outer_radius = 0.19
	tor.mesh = tm
	tor.material_override = dark
	tor.rotation.x = PI / 2.0
	steer.add_child(tor)
	_box(steer, Vector3(0, 0, 0), Vector3(0.3, 0.04, 0.04), dark)
	root.add_child(steer)
	var sp := Label3D.new()
	sp.name = "Speedo"
	sp.text = "0"
	sp.font_size = 64
	sp.pixel_size = 0.0012
	sp.modulate = Color(0.4, 1.0, 0.6)
	sp.position = Vector3(0.0, 1.16, dash_z - 0.2)
	sp.rotation = Vector3(-0.35, PI, 0)
	root.add_child(sp)
	return root
