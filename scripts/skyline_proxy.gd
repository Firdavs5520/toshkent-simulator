## Uzoqdagi baland mashhur binolar (Nest One va h.k.) kamera far chegarasidan nariga o'tganda ham osmon
## chizig'ida ko'rinsin. cam.far ni oshirish draw call larni 2 barobar oshirdi (hamma uzoq plitkalar
## chizildi), shuning uchun faqat shu binolarning nusxasi kameraga yaqinroq qo'yiladi: nusxa kamera
## nuri bo'ylab d' = far * NEAR_K masofaga ko'chiriladi va d'/d marta kichraytiriladi. Perspektivada bu
## ekranda aynan bir xil tasvir beradi. Soya chizmaydi. Tumandagi farq: nusxa biroz tiniqroq ko'rinadi.
extends Node3D

const MIN_H := 60.0        ## shundan baland modellar kuzatiladi (metr)
const NEAR_K := 0.86       ## nusxa far ning qayeriga qo'yiladi
const SWITCH_K := 0.9      ## haqiqiy model d > far * SWITCH_K bo'lsa nusxaga almashadi

var _items: Array = []     # [real: Node3D, proxy: Node3D, centre: Vector3]


## Landmark ildizini kuzatuvga qo'shadi (balandligi MIN_H dan kichik bo'lsa e'tiborsiz).
static func track(city: Node3D, root: Node3D, height: float) -> void:
	if height < MIN_H:
		return
	var sp: Node = city.get_node_or_null("SkylineProxy")
	if sp == null:
		sp = (load("res://scripts/skyline_proxy.gd") as GDScript).new()
		sp.name = "SkylineProxy"
		city.add_child(sp)
	sp.add(root)


func add(root: Node3D) -> void:
	var proxy := Node3D.new()
	proxy.name = root.name + "_far"
	var aabb := AABB()
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.name.begins_with("plaza"):
			continue
		var c := m.duplicate() as MeshInstance3D
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.visibility_range_end = 0.0
		proxy.add_child(c)
		c.transform = root.global_transform.affine_inverse() * m.global_transform
		var bb := m.get_aabb()
		aabb = bb if first else aabb.merge(bb)
		first = false
	proxy.visible = false
	add_child(proxy)
	_items.append([root, proxy, aabb.get_center()])


func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	for it in _items:
		var real: Node3D = it[0]
		var proxy: Node3D = it[1]
		var d := eye.distance_to(real.global_transform * (it[2] as Vector3))
		var far := cam.far
		if d > far * SWITCH_K:
			var k := far * NEAR_K / d
			# shahar tugunining o'z transformi bor bo'lishi mumkin: global fazoda hisoblab, keyin qaytaramiz
			var g := get_parent_node_3d().global_transform if get_parent_node_3d() else Transform3D.IDENTITY
			var rg := g * real.transform
			var sc := Transform3D(Basis.IDENTITY.scaled(Vector3(k, k, k)), eye - eye * k)
			proxy.transform = g.affine_inverse() * sc * rg
			proxy.visible = true
			real.visible = false
		elif proxy.visible:
			proxy.visible = false
			real.visible = true
