## Xizmat uniformalari (yo'l xaritasi 18): YPX inspektori, PPS patruli, IIB xodimi.
## O'zimizning dizayn: haqiqiy gerb va nishonlar ko'chirilmagan, faqat umumiy uslub.
## Humanoid.build(..., {"uniform": "ypx"|"pps"|"iib"}) chaqiradi.
extends RefCounted

## kod -> [ko'ylak, shim, furajka, furajka hoshiyasi, nom]
const KINDS := {
	"ypx": [Color(0.56, 0.68, 0.82), Color(0.12, 0.15, 0.24), Color(0.13, 0.17, 0.28), Color(0.85, 0.85, 0.82), "YPX"],
	"pps": [Color(0.15, 0.19, 0.28), Color(0.11, 0.13, 0.2), Color(0.12, 0.15, 0.24), Color(0.2, 0.42, 0.78), "PPS"],
	"iib": [Color(0.1, 0.13, 0.22), Color(0.09, 0.11, 0.18), Color(0.1, 0.13, 0.22), Color(0.7, 0.14, 0.16), "IIB"],
}
const GOLD := Color(0.86, 0.68, 0.28)
const LIME := Color(0.78, 0.95, 0.12)

## Uniformali odam uchun build() argumentlari: [shirt, pants, skin, hair, opts]
static func look(kind: String, rng: RandomNumberGenerator, fem := false) -> Array:
	var k: Array = KINDS.get(kind, KINDS["iib"])
	var skin := Color(0.84, 0.66, 0.52).lerp(Color(0.6, 0.42, 0.3), rng.randf())
	var o := {"female": fem, "uniform": kind, "long_sleeve": kind != "ypx" or rng.randf() < 0.5, "hat": "furajka",
		"hair_len": rng.randf_range(0.6, 0.9) if fem else rng.randf_range(0.05, 0.15),
		"beard": 0.0 if fem else rng.randf() * 0.25, "age": 1, "girth": rng.randf() * 0.4,
		"height": rng.randf_range(0.93, 0.98) if fem else rng.randf_range(0.98, 1.05), "shoes": Color(0.04, 0.04, 0.05),
		"walk": "Walk_Formal", "idle": "M_Idle"}
	return [k[0], k[1], skin, Color(0.05, 0.04, 0.03), o]

static func _mat(c: Color, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

static func _add(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi

static func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b

static func _cyl(r0: float, r1: float, h: float, seg := 16) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r0
	c.bottom_radius = r1
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c

static func _bone(sk: Skeleton3D, bone: String) -> BoneAttachment3D:
	var a := BoneAttachment3D.new()
	a.bone_name = bone
	sk.add_child(a)
	return a

## Furajka: tepasi keng, old tomonda qora qattiq soyabon, rangli hoshiya va oltin nishon.
static func cap(head: Node3D, kind: String) -> void:
	var k: Array = KINDS.get(kind, KINDS["iib"])
	var cm := _mat(k[2], 0.6)
	_add(head, _cyl(0.104, 0.1, 0.05), Vector3(0, 0.125, -0.005), _mat(k[3], 0.55))   # hoshiya
	_add(head, _cyl(0.142, 0.106, 0.055), Vector3(0, 0.175, -0.012), cm, Vector3(-0.08, 0, 0))   # toj
	_add(head, _cyl(0.142, 0.142, 0.008), Vector3(0, 0.204, -0.014), cm, Vector3(-0.08, 0, 0))
	_add(head, _box(Vector3(0.17, 0.01, 0.075)), Vector3(0, 0.112, 0.112), _mat(Color(0.03, 0.03, 0.035), 0.15, 0.3), Vector3(0.32, 0, 0))   # soyabon
	_add(head, _cyl(0.018, 0.018, 0.006, 10), Vector3(0, 0.162, 0.135), _mat(GOLD, 0.3, 0.8), Vector3(PI / 2.0 - 0.1, 0, 0))   # nishon

## Ko'krak va yelka detallari: pogon, nishon, YPX nimchasi va tayoqcha, PPS ratsiyasi.
static func dress(root: Node3D, kind: String) -> void:
	var sk: Skeleton3D = root.get_node_or_null("Armature/Skeleton3D")
	if sk == null:
		return
	var k: Array = KINDS.get(kind, KINDS["iib"])
	var ch := _bone(sk, "spine_03")
	# pogonlar (yelkada)
	for sx in [-1.0, 1.0]:
		_add(ch, _box(Vector3(0.05, 0.012, 0.13)), Vector3(sx * 0.15, 0.2, -0.0), _mat(k[1].lightened(0.05), 0.7))
		_add(ch, _box(Vector3(0.012, 0.014, 0.1)), Vector3(sx * 0.15, 0.207, 0.0), _mat(GOLD, 0.35, 0.7))
	# ko'krak nishoni (chap tomonda)
	_add(ch, _cyl(0.024, 0.024, 0.006, 6), Vector3(0.075, 0.08, 0.125), _mat(GOLD, 0.3, 0.8), Vector3(PI / 2.0, 0, 0))
	if kind == "ypx":
		# yorqin nimcha + kumush qaytargich chiziqlar, orqasida va oldida "YPX"
		var vest := _mat(LIME, 0.55)
		vest.emission_enabled = true
		vest.emission = LIME * 0.18
		var body := _add(ch, _cyl(0.175, 0.16, 0.4, 20), Vector3(0, -0.06, -0.01), vest)
		body.scale = Vector3(1.1, 1.0, 0.98)
		var refl := _mat(Color(0.86, 0.88, 0.9), 0.2, 0.6)
		refl.emission_enabled = true
		refl.emission = Color(0.5, 0.52, 0.55)
		for y in [-0.16, -0.06]:
			var st := _add(ch, _cyl(0.178, 0.173, 0.028, 20), Vector3(0, y, -0.01), refl)
			st.scale = Vector3(1.11, 1.0, 0.99)
		for back in [false, true]:
			var l := Label3D.new()
			l.text = k[4]
			l.font_size = 64 if back else 34
			l.pixel_size = 0.0022
			l.modulate = Color(0.05, 0.06, 0.1)
			l.outline_size = 0
			l.position = Vector3(0, 0.04 if back else 0.03, -0.186 if back else 0.163)
			l.rotation.y = PI if back else 0.0
			if not back:
				l.position.x = -0.06
			ch.add_child(l)
		# chiziqli tayoqcha o'ng qo'lda
		var hand := _bone(sk, "hand_r")
		var baton := Node3D.new()
		baton.position = Vector3(0, 0.08, 0.02)
		hand.add_child(baton)
		for i in 6:
			_add(baton, _cyl(0.014, 0.014, 0.08, 8), Vector3(0, i * 0.08, 0), _mat(Color(0.96, 0.96, 0.95) if i % 2 == 0 else Color(0.05, 0.05, 0.06), 0.4))
	elif kind == "pps":
		# ratsiya ko'krakda va yengdagi ko'k bog'ich "PPS"
		_add(ch, _box(Vector3(0.05, 0.1, 0.03)), Vector3(-0.085, 0.07, 0.13), _mat(Color(0.05, 0.05, 0.06), 0.5))
		_add(ch, _cyl(0.004, 0.004, 0.07, 6), Vector3(-0.1, 0.15, 0.13), _mat(Color(0.05, 0.05, 0.06), 0.5))
		var arm := _bone(sk, "upperarm_l")
		var band := _add(arm, _cyl(0.058, 0.058, 0.06, 14), Vector3(0, 0.12, 0), _mat(k[3], 0.5))
		band.rotation = Vector3.ZERO
		# bel kamari
		var pel := _bone(sk, "pelvis")
		var belt := _add(pel, _cyl(0.17, 0.17, 0.05, 18), Vector3(0, 0.1, 0.0), _mat(Color(0.04, 0.04, 0.045), 0.4))
		belt.scale = Vector3(1.0, 1.0, 0.75)
