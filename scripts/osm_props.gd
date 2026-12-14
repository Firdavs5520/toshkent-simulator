## Hovli va ko'cha jihozlari (assets/props/courtyard/*.glb, CC0): har model bir marta bitta ArrayMesh ga
## birlashtiriladi (material bo'yicha sirtlar). Plitka o'z nusxalarini yig'adi va har model uchun bitta
## MultiMeshInstance3D yaratadi: o'nlab jihoz = bir necha chizish chaqiruvi.
extends RefCounted

const CarFactory = preload("res://scripts/car_factory.gd")
const DIR := "res://assets/props/courtyard/"

var _cache := {}     # nom -> ArrayMesh (yoki null)
var _mx := Mutex.new()   # plitkalar fon oqimlarida to'ldiriladi: kesh bir vaqtda faqat bitta oqimda


func has(name: String) -> bool:
	return mesh(name) != null


## Modelning birlashtirilgan mesh'i (glb Y-yuqoriga, kelib chiqishi yer sathida markazda).
func mesh(name: String) -> ArrayMesh:
	_mx.lock()
	var hit := _cache.has(name)
	var c: ArrayMesh = _cache.get(name, null) if hit else null
	_mx.unlock()
	if hit:
		return c
	var path := DIR + name + ".glb"
	var am: ArrayMesh = null
	if ResourceLoader.exists(path):
		var ps = load(path)
		if ps is PackedScene:
			var root: Node3D = (ps as PackedScene).instantiate()
			am = _bake(root)
			root.free()
	_mx.lock()
	_cache[name] = am
	_mx.unlock()
	return am


func _bake(root: Node3D) -> ArrayMesh:
	var meshes: Array[MeshInstance3D] = []
	CarFactory._collect(root, meshes)
	var groups := {}
	for mi in meshes:
		var xf: Transform3D = CarFactory._rel_xform(mi, root)
		var nb: Basis = xf.basis.inverse().transposed()
		for si in mi.mesh.get_surface_count():
			var mat: Material = mi.get_active_material(si)
			var a := mi.mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ns = a[Mesh.ARRAY_NORMAL]
			var us = a[Mesh.ARRAY_TEX_UV]
			var ix = a[Mesh.ARRAY_INDEX]
			var key = mat if mat != null else "none"
			if not groups.has(key):
				groups[key] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedInt32Array(), mat]
			var g: Array = groups[key]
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
	if groups.is_empty():
		return null
	var am := ArrayMesh.new()
	for k in groups:
		var g: Array = groups[k]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = g[0]
		arr[Mesh.ARRAY_NORMAL] = g[1]
		arr[Mesh.ARRAY_TEX_UV] = g[2]
		arr[Mesh.ARRAY_INDEX] = g[3]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		if g[4] != null:
			am.surface_set_material(am.get_surface_count() - 1, g[4])
	return am


## Yer tekisligidagi joylashuv: p markaz, ax model +X o'qi yo'nalishi (2D), model -Z old tomoni = -ay.
static func xf(p: Vector2, ax: Vector2, y := 0.0, scale := 1.0) -> Transform3D:
	var X := Vector3(ax.x, 0, ax.y)
	var Z := Vector3(-ax.y, 0, ax.x)
	return Transform3D(Basis(X, Vector3.UP, Z).scaled(Vector3.ONE * scale), Vector3(p.x, y, p.y))


## Yig'ilgan nusxalardan MultiMeshInstance3D lar (nom -> Array[Transform3D]).
func emit(parent: Node3D, placed: Dictionary, vis_end := 220.0) -> int:
	var n := 0
	for name in placed:
		var am := mesh(name)
		var xs: Array = placed[name]
		if am == null or xs.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = am
		mm.instance_count = xs.size()
		for i in xs.size():
			mm.set_instance_transform(i, xs[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.visibility_range_end = vis_end
		mi.visibility_range_end_margin = 30.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		parent.add_child(mi)
		n += xs.size()
	return n
