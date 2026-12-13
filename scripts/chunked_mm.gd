extends RefCounted
## Katta MultiMesh ni shahar bo'laklariga (CELL m) bo'lingan nusxalar to'plami.
## Godot MultiMesh ni bitta butun deb chizadi: ko'rinmaydigan minglab daraxt ham (soyasi bilan) chiziladi.
## Bo'laklarda kamera ko'rmaydigan qism chizilmaydi, uzoqdagisi esa visibility_range bilan o'chadi.
## Eski API saqlangan: set/get_instance_transform(i) umumiy indeks bilan ishlaydi (safety.gd daraxt sindiradi).

const CELL := 96.0

var parts: Array[MultiMesh] = []
var _map := PackedInt64Array()   # umumiy indeks -> (bo'lak << 32) | ichki indeks
var instance_count := 0

static func split(mmi: MultiMeshInstance3D, far: float) -> RefCounted:
	var src: MultiMesh = mmi.multimesh
	var me = load("res://scripts/chunked_mm.gd").new()
	var n := src.instance_count
	me.instance_count = n
	me._map.resize(n)
	var cells := {}
	for i in n:
		var t := src.get_instance_transform(i)
		var key := Vector2i(floori(t.origin.x / CELL), floori(t.origin.z / CELL))
		if not cells.has(key):
			cells[key] = []
		(cells[key] as Array).append(i)
	var parent := mmi.get_parent()
	for key in cells:
		var ids: Array = cells[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = src.use_colors
		mm.use_custom_data = src.use_custom_data
		mm.mesh = src.mesh
		mm.instance_count = ids.size()
		var pi: int = me.parts.size()
		for j in ids.size():
			var gi: int = ids[j]
			mm.set_instance_transform(j, src.get_instance_transform(gi))
			if src.use_colors:
				mm.set_instance_color(j, src.get_instance_color(gi))
			if src.use_custom_data:
				mm.set_instance_custom_data(j, src.get_instance_custom_data(gi))
			me._map[gi] = (pi << 32) | j
		me.parts.append(mm)
		var c := MultiMeshInstance3D.new()
		c.multimesh = mm
		c.material_override = mmi.material_override
		c.cast_shadow = mmi.cast_shadow
		c.transform = mmi.transform
		c.layers = mmi.layers
		if far > 0.0:
			c.visibility_range_end = far
			c.visibility_range_end_margin = 20.0
			c.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		parent.add_child(c)
	parent.remove_child(mmi)
	mmi.queue_free()
	return me

func _loc(i: int) -> Array:
	var v: int = _map[i]
	return [parts[v >> 32], v & 0xffffffff]

func set_instance_transform(i: int, t: Transform3D) -> void:
	var l := _loc(i)
	(l[0] as MultiMesh).set_instance_transform(int(l[1]), t)

func get_instance_transform(i: int) -> Transform3D:
	var l := _loc(i)
	return (l[0] as MultiMesh).get_instance_transform(int(l[1]))

func set_instance_color(i: int, c: Color) -> void:
	var l := _loc(i)
	(l[0] as MultiMesh).set_instance_color(int(l[1]), c)
