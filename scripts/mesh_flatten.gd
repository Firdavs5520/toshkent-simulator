extends RefCounted
## Yo'l harakatidagi mashina modelini "yassilash" (qotishga qarshi, 2026-12-14).
## Bitta Kobra modeli ~120 tugundan iborat edi: mashina har fizika kadrida siljiganda hammasining
## transformi qayta hisoblanadi (42 mashina = 5000 tugun har kadr). Bu yerda harakatlanmaydigan
## qismlar bir xil material bo'yicha bitta MeshInstance3D ga birlashtiriladi.
## G'ildiraklar, eshiklar, rul, yorug'lik manbalari va yozuvlar (Label3D) o'z holicha qoladi.
## Materiallar o'sha obyektlarning o'zi bo'lib qoladi: sirena rangini almashtirish ishlayveradi.

## Model ichidagi harakatlanmaydigan mesh larni birlashtiradi. Qaytaradi: olib tashlangan tugunlar soni.
## keep_doors=false: eshik va rul ham birlashtiriladi (yo'l harakatidagi mashinada ular ochilmaydi).
## Kesh: model imzosi (hash) -> birlashtirilgan mesh lar ro'yxati.
static var _cache := {}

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
	# Bir xil model (bir xil mesh lar, bir xil joylashuv) uchun birlashtirilgan mesh bir marta quriladi va
	# keshdan qayta ishlatiladi: aks holda har mashina o'z 56k uchli nusxasini oladi (xotira 40 baravar).
	# Materiallar "slot" tartibida (birinchi uchragan tartib) saqlanadi, har mashina o'z materialini oladi.
	var slot_of := {}          # material id -> slot
	var slot_mats: Array = []  # slot -> shu mashinaning materiali
	var sig := PackedStringArray()
	var parts: Array = []      # [mi, xf, gk, [[si, slot], ...]]
	for e in meshes:
		var mi: MeshInstance3D = e[0]
		var xf: Transform3D = e[1]
		var mesh: Mesh = mi.mesh
		var gk := "%d|%d|%d" % [int(mi.visibility_range_end * 10.0), int(mi.cast_shadow), int(mi.visibility_range_fade_mode)]
		var sl: Array = []
		for si in mesh.get_surface_count():
			if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var m: Material = mi.material_override
			if m == null:
				m = mi.get_surface_override_material(si)
			if m == null:
				m = mesh.surface_get_material(si)
			var mk := m.get_instance_id() if m != null else 0
			if not slot_of.has(mk):
				slot_of[mk] = slot_mats.size()
				slot_mats.append(m)
			sl.append([si, int(slot_of[mk])])
		parts.append([mi, xf, gk, sl])
		sig.append("%s:%s:%s:%s" % [_mesh_sig(mesh), str(xf), gk, str(sl)])
	var key := hash("\n".join(sig))
	var built: Array = _cache.get(key, [])
	if built.is_empty():
		var groups := {}   # gk -> {"mi": src, "slots": {slot: SurfaceTool}}
		for pt in parts:
			var gk: String = pt[2]
			if not groups.has(gk):
				groups[gk] = {"mi": pt[0], "slots": {}}
			var sts: Dictionary = groups[gk]["slots"]
			for ss in pt[3]:
				var slot: int = ss[1]
				if not sts.has(slot):
					var st := SurfaceTool.new()
					st.begin(Mesh.PRIMITIVE_TRIANGLES)
					sts[slot] = st
				(sts[slot] as SurfaceTool).append_from((pt[0] as MeshInstance3D).mesh, int(ss[0]), pt[1])
		for gk in groups:
			var g: Dictionary = groups[gk]
			var src: MeshInstance3D = g["mi"]
			var am := ArrayMesh.new()
			var surf_slots := PackedInt32Array()
			for slot in g["slots"]:
				var arr := (g["slots"][slot] as SurfaceTool).commit_to_arrays()
				if (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
					continue
				am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				am.surface_set_material(am.get_surface_count() - 1, slot_mats[slot])
				surf_slots.append(slot)
			if am.get_surface_count() == 0:
				continue
			built.append({"mesh": am, "slots": surf_slots, "shadow": src.cast_shadow,
				"vr": src.visibility_range_end, "vrm": src.visibility_range_end_margin, "fade": src.visibility_range_fade_mode})
		if _cache.size() >= 64:
			_cache.clear()
		_cache[key] = built
	for b in built:
		var am: ArrayMesh = b["mesh"]
		var out := MeshInstance3D.new()
		out.name = "Flat"
		out.mesh = am
		var ss: PackedInt32Array = b["slots"]
		for i in ss.size():
			var m: Material = slot_mats[ss[i]]
			if m != am.surface_get_material(i):
				out.set_surface_override_material(i, m)
		out.cast_shadow = b["shadow"]
		out.visibility_range_end = b["vr"]
		out.visibility_range_end_margin = b["vrm"]
		out.visibility_range_fade_mode = b["fade"]
		model.add_child(out)
	var removed := 0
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

## Mesh ning tarkib imzosi: protsedura bilan har safar yangidan qurilgan bir xil mesh lar ham mos keladi.
static func _mesh_sig(mesh: Mesh) -> String:
	if mesh.resource_path != "":
		return mesh.resource_path
	var a := str(mesh.get_aabb())
	if mesh is ArrayMesh:
		var am := mesh as ArrayMesh
		for si in am.get_surface_count():
			a += "/%d,%d" % [am.surface_get_array_len(si), am.surface_get_array_index_len(si)]
	else:
		a += mesh.get_class() + str(mesh.get_surface_count())
	return a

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
