extends RefCounted
## Odam modeli (piyodalar va o'yinchi uchun). Meshlar umumiy, shuning uchun yengil.

const CarFactory = preload("res://scripts/car_factory.gd")

static var _meshes := {}

static func _cap(r: float, h: float) -> CapsuleMesh:
	var k := "cap%f%f" % [r, h]
	if _meshes.has(k):
		return _meshes[k]
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 10
	c.rings = 4
	_meshes[k] = c
	return c

static func _part(parent: Node3D, mesh: Mesh, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

static func _limb(parent: Node3D, pivot: Vector3, r: float, h: float, m: Material) -> Node3D:
	var p := Node3D.new()
	p.position = pivot
	_part(p, _cap(r, h), Vector3(0, -h / 2.0, 0), m)
	parent.add_child(p)
	return p

## Bo'yi taxminan 1.75 m. meta "limbs" = [chap oyoq, o'ng oyoq, chap qo'l, o'ng qo'l]
static func build(shirt: Color, pants: Color, skin := Color(0.82, 0.62, 0.48), hair := Color(0.08, 0.06, 0.05)) -> Node3D:
	var root := Node3D.new()
	var ms := CarFactory.mat(shirt, 0.85)
	var mp := CarFactory.mat(pants, 0.85)
	var mk := CarFactory.mat(skin, 0.7)
	var mh := CarFactory.mat(hair, 0.9)
	var ll := _limb(root, Vector3(-0.11, 0.92, 0), 0.075, 0.9, mp)
	var rl := _limb(root, Vector3(0.11, 0.92, 0), 0.075, 0.9, mp)
	_part(root, _cap(0.2, 0.65), Vector3(0, 1.2, 0), ms)
	var la := _limb(root, Vector3(-0.27, 1.45, 0), 0.06, 0.66, ms)
	var ra := _limb(root, Vector3(0.27, 1.45, 0), 0.06, 0.66, ms)
	var head := _part(root, _cap(0.11, 0.26), Vector3(0, 1.66, 0), mk)
	_part(root, _cap(0.115, 0.16), Vector3(0, 1.74, -0.01), mh)
	root.set_meta("limbs", [ll, rl, la, ra])
	root.set_meta("head", head)
	return root

## Yurish animatsiyasi: phase o'zgarib turadi, amp 0 = tik turish.
static func animate(model: Node3D, phase: float, amp: float) -> void:
	var l: Array = model.get_meta("limbs")
	var s := sin(phase) * amp
	(l[0] as Node3D).rotation.x = s
	(l[1] as Node3D).rotation.x = -s
	(l[2] as Node3D).rotation.x = -s * 0.8
	(l[3] as Node3D).rotation.x = s * 0.8
