extends RefCounted
## Yo'l harakatidagi mashina modelini "yassilash" (qotishga qarshi, 2026-12-14).
## Bitta Kobra modeli ~120 tugundan iborat edi: mashina har fizika kadrida siljiganda hammasining
## transformi qayta hisoblanadi (42 mashina = 5000 tugun har kadr). Bu yerda harakatlanmaydigan
## qismlar bir xil material bo'yicha bitta MeshInstance3D ga birlashtiriladi.
## G'ildiraklar, eshiklar, rul, yorug'lik manbalari va yozuvlar (Label3D) o'z holicha qoladi.
## Materiallar o'sha obyektlarning o'zi bo'lib qoladi: sirena rangini almashtirish ishlayveradi.

## Model ichidagi harakatlanmaydigan mesh larni birlashtiradi. Qaytaradi: olib tashlangan tugunlar soni.
## keep_doors=false: eshik va rul ham birlashtiriladi (yo'l harakatidagi mashinada ular ochilmaydi).
static func flatten(model: Node3D, keep_doors := false) -> int:
	var keep := {}     # instance id -> true: tegilmaydigan pastki daraxtlar
	for w in model.get_meta("wheels", []):
		for n in w:
			if n is Node:
				keep[(n as Node).get_instance_id()] = true
	if keep_doors:
		var dd: Dictionary = model.get_meta("doors", {})
		for k in dd:
			if dd[k] is Node:
				keep[(dd[k] as Node).get_instance_id()] = true
		var sn = model.get_meta("steer_node", null)
		if sn is Node:
			keep[(sn as Node).get_instance_id()] = true
	else:
		model.set_meta("doors", {})
		if model.has_meta("steer_node"):
			model.remove_meta("steer_node")
	var meshes: Array = []
	_collect(model, model, Transform3D.IDENTITY, keep, meshes)
	if meshes.size() < 4:
		return 0
	# guruh kaliti: ko'rinish masofasi + soya -> material -> SurfaceTool
	var groups := {}
	var removed := 0
	for e in meshes:
		var mi: MeshInstance3D = e[0]
		var xf: Transform3D = e[1]
		var mesh: Mesh = mi.mesh
		var gk := "%d|%d|%d" % [int(mi.visibility_range_end * 10.0), int(mi.cast_shadow), int(mi.visibility_range_fade_mode)]
		if not groups.has(gk):
			groups[gk] = {"mi": mi, "mats": {}}
		var mats: Dictionary = groups[gk]["mats"]
		for si in mesh.get_surface_count():
			if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var m: Material = mi.material_override
			if m == null:
				m = mi.get_surface_override_material(si)
			if m == null:
				m = mesh.surface_get_material(si)
			var mk := m.get_instance_id() if m != null else 0
			if not mats.has(mk):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				mats[mk] = [st, m, 0]
			var ent: Array = mats[mk]
			(ent[0] as SurfaceTool).append_from(mesh, si, xf)
			ent[2] = int(ent[2]) + 1
	for gk in groups:
		var g: Dictionary = groups[gk]
		var src: MeshInstance3D = g["mi"]
		var am := ArrayMesh.new()
		for mk in g["mats"]:
			var ent: Array = g["mats"][mk]
			var st: SurfaceTool = ent[0]
			var arr := st.commit_to_arrays()
			if (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
				continue
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			am.surface_set_material(am.get_surface_count() - 1, ent[1])
		if am.get_surface_count() == 0:
			continue
		var out := MeshInstance3D.new()
		out.name = "Flat"
		out.mesh = am
		out.cast_shadow = src.cast_shadow
		out.visibility_range_end = src.visibility_range_end
		out.visibility_range_end_margin = src.visibility_range_end_margin
		out.visibility_range_fade_mode = src.visibility_range_fade_mode
		model.add_child(out)
	# asl mesh larni olib tashlash (bolasi bo'lsa, faqat mesh ini bo'shatamiz)
	for e in meshes:
		var mi: MeshInstance3D = e[0]
		if mi.get_child_count() == 0:
			mi.get_parent().remove_child(mi)
			mi.free()
			removed += 1
		else:
			mi.mesh = null
	removed += _prune(model, keep)
	return removed

static func _collect(n: Node, model: Node3D, xf: Transform3D, keep: Dictionary, out: Array) -> void:
	for c in n.get_children():
		if keep.has(c.get_instance_id()):
			continue
		if not (c is Node3D):
			continue
		var c3 := c as Node3D
		if not c3.visible:
			continue
		var cx := xf * c3.transform
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			if mi.mesh != null and mi.skin == null and mi.get_script() == null and mi.get_meta_list().is_empty():
				out.append([mi, cx])
		_collect(c, model, cx, keep, out)

## Bo'sh qolgan oddiy Node3D tugunlarni o'chiradi.
static func _prune(n: Node, keep: Dictionary) -> int:
	var k := 0
	for c in n.get_children():
		if keep.has(c.get_instance_id()):
			continue
		k += _prune(c, keep)
		if c.get_child_count() == 0 and c.get_class() == "Node3D" and c.get_script() == null and c.get_meta_list().is_empty():
			n.remove_child(c)
			c.free()
			k += 1
	return k
