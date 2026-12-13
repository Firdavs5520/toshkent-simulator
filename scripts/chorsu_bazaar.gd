extends Node3D
## Chorsu bozori: qo'lda bezatilgan joy. Har rasta o'ziga xos: qovun-tarvuz uyumlari, anor,
## pomidor, non, qo'lda yozilgan narx taxtachalari; sotuvchilar xaridor chaqiradi, xaridorlar
## savdolashadi. Yaqinlashsangiz, gaplari tepasida ko'rinadi (ko'cha tilida).

const Humanoid = preload("res://scripts/humanoid.gd")

var C := Vector3(360, 0, 360)   # haqiqiy xaritada Chorsu gumbazi yoniga ko'chiriladi
var main
var _rng := RandomNumberGenerator.new()
var people: Array = []   # {node, anims, lines, bubble, t, said}
var _t := 0.0

## Rasta turlari: [nomi, mahsulot, taxtacha matni]
const ROWS := [
	["qovun", "QOVUN · Mirzacho'l asali\nShirin bo'lmasa — pulini qaytaraman (ertaga)"],
	["tarvuz", "TARVUZ · tanlang, kesib beramiz\nQizil chiqmasa — sizniki omadsiz"],
	["anor", "ANOR · 25 000\nYuragingizga foyda, cho'ntagingizga — yo'q"],
	["pomidor", "POMIDOR · bugun uzilgan\nKecha ham shunday degandim"],
	["non", "PATIR NON\nIssiq. Ikkita olsangiz — bittasi yo'lda yeyiladi"],
	["qovun", "QOVUN · Xorazm\nSavdolashish mumkin. Yutish — yo'q"],
	["anor", "ANOR · QO'QON\nDonasi qizil, narxi ham"],
	["tarvuz", "TARVUZ · 2 kg dan\nTaroziga ishonmang, menga ishoning"],
	["non", "NON · SOMSA\nSomsa tugadi. Non bor. Kayfiyat bor"],
	["pomidor", "BODRING-POMIDOR\nSalatga hamma narsa shu yerda"],
]
const SELLER_LINES := [
	"Aka, qovun oling, asal-ku asal!", "Opa, kelin, arzon beraman, kelinglar!", "Bo'pti, sizga oxirgi narx!",
	"Ukam, olmasang ham bir qara!", "Hozir uzildi, hali issiq!", "Sizga chegirma, chunki chiroylisiz!",
	"Ertalabdan beri birinchi xaridor sizsiz, baraka bering!", "Kecha shu narxda qolmagan edi!",
]
const BUYER_LINES := [
	"Qimmat-ku, aka, insof qiling!", "Yonidagida arzonroq ekan...", "Ikkitasini olsam qancha?",
	"Shirinmi o'zi? Kesib ko'rsating.", "Onam aytdi, faqat Chorsudan ol, dedi.", "Mayli, to'g'rilab bering.",
]

func setup(m) -> void:
	main = m
	C = main.real_xy3(Vector3(360, 0, 360))
	main.clear_area(Vector2(C.x, C.z), 80.0)
	_rng.seed = 1953
	# bozor maydoni: eski tosh plitka (o'tdan emas)
	var floor_mi := MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = 76.0
	fm.bottom_radius = 76.0
	fm.height = 0.06
	fm.radial_segments = 64
	floor_mi.mesh = fm
	var pav := StandardMaterial3D.new()
	pav.albedo_color = Color(0.62, 0.58, 0.52)
	pav.roughness = 0.95
	pav.uv1_triplanar = true
	pav.uv1_scale = Vector3(0.6, 0.6, 0.6)
	var noise := NoiseTexture2D.new()
	var fn := FastNoiseLite.new()
	fn.frequency = 0.08
	fn.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.noise = fn
	noise.width = 256
	noise.height = 256
	noise.seamless = true
	var grad := Gradient.new()
	grad.set_color(0, Color(0.5, 0.47, 0.42))
	grad.set_color(1, Color(0.78, 0.74, 0.67))
	noise.color_ramp = grad
	pav.albedo_texture = noise
	floor_mi.material_override = pav
	floor_mi.position = C + Vector3(0, 0.03, 0)
	add_child(floor_mi)
	var stall := 0
	for i in 16:
		var a := TAU * i / 16.0
		if sin(a) < -0.5:
			continue
		var out := Vector3(cos(a), 0, sin(a))
		var p := C + out * 48.0
		var row: Array = ROWS[stall % ROWS.size()]
		stall += 1
		_stall(p, out, row)
	# o'rtadagi yo'lakda xaridorlar: sumka bilan, savdolashayotganlar
	for k in 14:
		var a := _rng.randf_range(-0.6, PI + 0.6)
		var r := _rng.randf_range(58.0, 63.0)
		var pos := C + Vector3(cos(a) * r, 0, sin(a) * r)
		var lk: Array = Humanoid.random_look(_rng)
		var n := Humanoid.build(lk[0], lk[1], lk[2], lk[3], lk[4])
		add_child(n)
		n.position = pos
		n.rotation.y = atan2(C.x - pos.x, C.z - pos.z) + _rng.randf_range(-0.8, 0.8)
		var anims := ["M_Argue", "M_Dismiss", "M_Pockets", "M_Count", "M_Shrug", "M_Think", "M_Phone"]
		var an: String = anims[_rng.randi() % anims.size()]
		Humanoid.play(n, an)
		if an == "M_Phone":
			Humanoid.prop(n, "phone", true)
		elif _rng.randf() < 0.5:
			Humanoid.prop(n, "bag", true)
		people.append({"node": n, "anims": [an], "lines": BUYER_LINES, "bubble": null, "t": _rng.randf_range(2, 8), "said": 0.0})
	# kirishdagi katta yozuv
	var gate := Label3D.new()
	gate.text = "CHORSU BOZORI"
	gate.font_size = 160
	gate.pixel_size = 0.03
	gate.modulate = Color(1.0, 0.82, 0.3)
	gate.outline_size = 18
	gate.outline_modulate = Color(0.1, 0.25, 0.4)
	gate.position = C + Vector3(0, 16.5, 34.0)
	add_child(gate)

func _stall(p: Vector3, out: Vector3, row: Array) -> void:
	var yaw := atan2(out.x, out.z)
	var root := Node3D.new()
	add_child(root)
	root.position = p + out * 4.9
	root.rotation.y = yaw + _rng.randf_range(-0.08, 0.08)
	# taxta peshtaxta (biroz qiyshiq, eski)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.32, 0.2).lerp(Color(0.6, 0.45, 0.3), _rng.randf())
	wood.roughness = 0.95
	_box(root, Vector3(0, 0.45, 0), Vector3(3.2, 0.9, 1.3), wood)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = [Color(0.75, 0.15, 0.2), Color(0.15, 0.4, 0.7), Color(0.9, 0.75, 0.3), Color(0.2, 0.55, 0.45)][_rng.randi() % 4]
	_box(root, Vector3(0, 0.91, 0), Vector3(3.3, 0.02, 1.4), cloth)
	_pile(root, String(row[0]))
	# yerda ham uyum (qovun-tarvuz)
	if row[0] == "qovun" or row[0] == "tarvuz":
		var ground := Node3D.new()
		ground.position = Vector3(2.4, -0.9, 0.6)
		root.add_child(ground)
		_pile(ground, String(row[0]))
	# yashiklar va qoplar: har rastada boshqacha, notekis
	var crate := StandardMaterial3D.new()
	crate.albedo_color = Color(0.55, 0.42, 0.26)
	crate.roughness = 1.0
	var sack := StandardMaterial3D.new()
	sack.albedo_color = Color(0.8, 0.74, 0.58)
	sack.roughness = 1.0
	for j in _rng.randi_range(2, 5):
		var cp := Vector3(_rng.randf_range(-2.6, -1.8) if j % 2 == 0 else _rng.randf_range(1.8, 2.6), 0.2, _rng.randf_range(-1.4, 0.4))
		var cb := _box(root, cp, Vector3(0.6, 0.4, 0.45), crate)
		cb.rotation.y = _rng.randf_range(-0.5, 0.5)
		if _rng.randf() < 0.4:
			var c2 := _box(root, cp + Vector3(0, 0.4, 0), Vector3(0.6, 0.4, 0.45), crate)
			c2.rotation.y = _rng.randf_range(-0.6, 0.6)
	for j in _rng.randi_range(0, 3):
		var sk := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.25
		cm.height = 0.8
		sk.mesh = cm
		sk.material_override = sack
		sk.position = Vector3(_rng.randf_range(-1.6, 1.6), 0.35, -0.95 + _rng.randf_range(-0.2, 0.1))
		sk.rotation = Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf() * TAU, _rng.randf_range(-0.15, 0.15))
		sk.visibility_range_end = 120.0
		root.add_child(sk)
	# qo'lda yozilgan taxtacha
	var board := Label3D.new()
	board.text = row[1]
	board.font_size = 40
	board.pixel_size = 0.0033
	board.modulate = Color(0.1, 0.1, 0.12)
	board.outline_size = 0
	board.position = Vector3(-1.2, 1.55, 0.72)
	board.rotation.z = _rng.randf_range(-0.07, 0.07)
	board.width = 620
	board.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var bg := StandardMaterial3D.new()
	bg.albedo_color = Color(0.93, 0.9, 0.8)
	_box(root, Vector3(-1.2, 1.55, 0.7), Vector3(2.3, 0.75, 0.03), bg)
	_box(root, Vector3(-1.2, 1.0, 0.68), Vector3(0.05, 0.6, 0.05), wood)
	root.add_child(board)
	board.visibility_range_end = 45.0
	# sotuvchi peshtaxta ortida
	var lk: Array = Humanoid.random_look(_rng)
	var n := Humanoid.build(lk[0], lk[1], lk[2], lk[3], lk[4])
	root.add_child(n)
	n.position = Vector3(_rng.randf_range(-0.6, 0.6), 0, -0.95)
	var anims := ["M_Wave", "M_Yell", "M_Count", "M_Bored", "M_Agree", "M_Point"]
	var an: String = anims[_rng.randi() % anims.size()]
	if an == "M_Point":
		an = "M_HandRaise"
	Humanoid.play(n, an)
	people.append({"node": n, "anims": [an, "M_Wave", "M_Count"], "lines": SELLER_LINES, "bubble": null, "t": _rng.randf_range(2, 9), "said": 0.0})

func _box(parent: Node3D, pos: Vector3, size: Vector3, mt: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mt
	mi.position = pos
	mi.visibility_range_end = 160.0
	parent.add_child(mi)
	return mi

## Mahsulot uyumi: notekis, har bir dona boshqacha (MultiMesh)
func _pile(parent: Node3D, kind: String) -> void:
	var mesh := SphereMesh.new()
	var col := Color.WHITE
	var sc := Vector3.ONE
	var count := 26
	match kind:
		"qovun":
			mesh.radius = 0.16
			mesh.height = 0.32
			col = Color(0.92, 0.78, 0.35)
			sc = Vector3(1.0, 0.8, 1.45)
			count = 16
		"tarvuz":
			mesh.radius = 0.2
			mesh.height = 0.4
			col = Color(0.15, 0.38, 0.14)
			sc = Vector3(1.0, 0.95, 1.15)
			count = 14
		"anor":
			mesh.radius = 0.06
			mesh.height = 0.12
			col = Color(0.65, 0.08, 0.1)
			count = 60
		"pomidor":
			mesh.radius = 0.045
			mesh.height = 0.08
			col = Color(0.85, 0.15, 0.08)
			count = 80
		"non":
			mesh.radius = 0.16
			mesh.height = 0.07
			col = Color(0.78, 0.52, 0.24)
			count = 18
	mesh.radial_segments = 12
	mesh.rings = 6
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color.WHITE
	mt.vertex_color_use_as_albedo = true
	mt.roughness = 0.55 if kind != "non" else 0.9
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	var r := mesh.radius
	for i in count:
		# piramida bo'lib to'planadi: pastda ko'p, tepada kam
		var layer := 0
		var u := _rng.randf()
		if u > 0.65:
			layer = 1
		if u > 0.9:
			layer = 2
		var spread := 1.3 - layer * 0.4
		var pos := Vector3(_rng.randf_range(-spread, spread), 0.92 + r * sc.y + layer * r * 1.5 * sc.y, _rng.randf_range(-0.5, 0.5) * (1.0 - layer * 0.3))
		var b := Basis(Vector3.UP, _rng.randf() * TAU).scaled(sc * _rng.randf_range(0.85, 1.15))
		if kind == "non":
			b = Basis(Vector3(1, 0, 0), _rng.randf_range(-0.2, 0.2)).scaled(Vector3(1, 1, 1) * _rng.randf_range(0.9, 1.1))
		mm.set_instance_transform(i, Transform3D(b, pos))
		mm.set_instance_color(i, col.lerp(col.lightened(0.25) if _rng.randf() < 0.5 else col.darkened(0.25), _rng.randf()))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mt
	mi.visibility_range_end = 120.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

## Yaqindagi odam gapiradi: tepasida qisqa matn chiqadi va so'nadi.
func _say(p: Dictionary) -> void:
	var n: Node3D = p["node"]
	var b: Label3D = p["bubble"]
	if b == null:
		b = Label3D.new()
		b.font_size = 46
		b.pixel_size = 0.004
		b.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		b.outline_size = 12
		b.outline_modulate = Color(0.05, 0.05, 0.08)
		b.modulate = Color(1, 1, 1)
		b.position = Vector3(0, 2.15, 0)
		b.no_depth_test = false
		n.add_child(b)
		p["bubble"] = b
	var lines: Array = p["lines"]
	b.text = lines[_rng.randi() % lines.size()]
	b.modulate.a = 1.0
	b.visible = true
	p["said"] = 3.2
	var anims: Array = p["anims"]
	Humanoid.play(n, anims[_rng.randi() % anims.size()])

func _process(delta: float) -> void:
	if main == null or not main.running:
		return
	var pp: Vector3 = main.player_pos()
	var near_c := pp.distance_to(C) < 130.0
	_t -= delta
	for p in people:
		var n: Node3D = p["node"]
		if p["said"] > 0.0:
			p["said"] = float(p["said"]) - delta
			var b: Label3D = p["bubble"]
			if b:
				b.modulate.a = clampf(float(p["said"]) / 0.6, 0.0, 1.0)
				b.visible = p["said"] > 0.0
	if _t > 0.0:
		return
	_t = 0.4
	for p in people:
		var n: Node3D = p["node"]
		var d := n.global_position.distance_to(pp)
		n.visible = near_c and d < 110.0
		Humanoid.set_active(n, near_c and d < 70.0)
		if not near_c:
			continue
		p["t"] = float(p["t"]) - 0.4
		# o'yinchi yaqin bo'lsa tez-tez gapiradi, uzoqda — kamdan-kam
		if p["t"] <= 0.0 and d < 14.0:
			_say(p)
			p["t"] = _rng.randf_range(4.0, 9.0)
		elif p["t"] <= 0.0:
			p["t"] = _rng.randf_range(3.0, 8.0)
