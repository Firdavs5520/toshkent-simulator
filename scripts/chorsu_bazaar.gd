extends Node3D
const SpikeLog = preload("res://scripts/spike_log.gd")
## Chorsu bozori: qo'lda bezatilgan joy. Har rasta o'ziga xos: qovun-tarvuz uyumlari, anor,
## pomidor, non, qo'lda yozilgan narx taxtachalari; sotuvchilar xaridor chaqiradi, xaridorlar
## savdolashadi. Yaqinlashsangiz, gaplari tepasida ko'rinadi (ko'cha tilida).

const Humanoid = preload("res://scripts/humanoid.gd")
const UI = preload("res://scripts/ui_kit.gd")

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
	["gosht", "MOL GO'SHTI · QO'Y GO'SHTI\nSuyagini ham hisoblab beraman"],
	# 11 ta rasta bor (16 burchakdan janubiy 5 tasi bo'sh): pastdagilar faqat ROWS uzaysa chiqadi
	["pomidor", "BODRING-POMIDOR\nSalatga hamma narsa shu yerda"],
	["ziravor", "ZIRAVORLAR · zira, qalampir, zarchava\nOshga solsangiz, qo'shnilar keladi"],
	["ziravor", "ZIRAVOR · KISHMISH · NOXAT\nHidiga pul olmayman"],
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
	if main.city.has_method("_season_tri"):   # yomg'irda ho'l, qishda qor (xarita fasl shaderi)
		floor_mi.material_override = main.city._season_tri(noise, 0.6, Color(0.72, 0.73, 0.77).srgb_to_linear(), 0.95, 0.0)   # mul chiziqli, albedo_color esa sRGB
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
		people.append({"node": n, "anims": [an, "O_Savdo", "O_Yoq"], "lines": BUYER_LINES, "who": "Xaridor", "bubble": null, "t": _rng.randf_range(2, 8), "said": 0.0})
	# real Chorsu has no floating sign over the entrance (photo check 12-17): label removed
	_make_porter()

## Shahar detali 58: aravakash: bozor yo'lagida temir arava itarib yuradi, odam yaqin
## bo'lsa "Posht, posht!" deb qichqiradi.
var _porter: Node3D
var _cart: Node3D
var _pa := 0.0
var _pshout := 0.0
var _own_cart := false   # ANI O_AravaItar + "arava" prop: qo'l dastada, arava skeletga bog'liq
func _make_porter() -> void:
	var lk: Array = Humanoid.random_look(_rng)
	_porter = Humanoid.build(lk[0], lk[1], lk[2], lk[3], lk[4])
	add_child(_porter)
	Humanoid.play(_porter, "Walk")
	if Humanoid.has_anim(_porter, "O_AravaItar"):
		_own_cart = true
		Humanoid.play(_porter, "O_AravaItar")
		Humanoid.prop(_porter, "arava", true)
	_cart = Node3D.new()
	add_child(_cart)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.35, 0.37, 0.4)
	steel.metallic = 0.6
	steel.roughness = 0.5
	_box(_cart, Vector3(0, 0.55, 0), Vector3(0.9, 0.08, 1.4), steel)
	for sx in [-1.0, 1.0]:
		_box(_cart, Vector3(sx * 0.45, 0.75, 0), Vector3(0.04, 0.4, 1.4), steel)
	_box(_cart, Vector3(0, 0.9, -0.75), Vector3(0.9, 0.04, 0.04), steel)
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.08, 0.08, 0.09)
	for sx in [-1.0, 1.0]:
		var w := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.22
		cm.bottom_radius = 0.22
		cm.height = 0.08
		w.mesh = cm
		w.material_override = wm
		w.rotation.z = PI / 2.0
		w.position = Vector3(sx * 0.5, 0.22, 0.35)
		_cart.add_child(w)
	# aravada qoplar
	var sack := StandardMaterial3D.new()
	sack.albedo_color = Color(0.8, 0.74, 0.58)
	for k in 3:
		_box(_cart, Vector3(-0.2 + float(k % 2) * 0.4, 0.78, -0.3 + float(k) * 0.3), Vector3(0.38, 0.36, 0.5), sack)

func _porter_step(delta: float, pp: Vector3) -> void:
	if _porter == null or _closed:
		if _porter:
			_porter.visible = false
			_cart.visible = false
		return
	_porter.visible = true
	_cart.visible = not _own_cart
	_pa = wrapf(_pa + delta * 1.2 / 60.0, -PI, PI)
	var a := _pa
	var p := C + Vector3(cos(a) * 60.5, 0, sin(a) * 60.5)
	var fwd := Vector3(-sin(a), 0, cos(a))
	_porter.position = p
	_porter.rotation.y = atan2(fwd.x, fwd.z)
	_cart.position = p + fwd * 1.3
	_cart.rotation.y = _porter.rotation.y
	_pshout -= delta
	if _pshout <= 0.0 and pp.distance_to(_cart.position) < 9.0:
		_pshout = 6.0
		if main.hud:
			main.hud.overhear("Aravakash", ["Posht, posht!", "Yo'l bering, aka, posht!", "Ehtiyot, opa, arava!"][_rng.randi() % 3])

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
	if row[0] == "ziravor":
		_spices(root)
	elif row[0] == "gosht":
		# qassob to'nkasi va peshtaxtada go'sht bo'laklari
		_box(root, Vector3(0, 0.96, -0.3), Vector3(0.5, 0.1, 0.4), wood)
		_meat(root)
	else:
		_pile(root, String(row[0]))
	_tarps.append(_tarp(root))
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
		if row[0] == "gosht" and absf(sk.position.x) < 0.9:
			sk.position.x = 0.9 * signf(sk.position.x + 0.001) + sk.position.x * 0.5   # qassob turgan joyda qop bo'lmasin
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
	board.rotation = Vector3(0, 0, _rng.randf_range(-0.07, 0.07))   # Label3D +Z ga qaraydi: xaridor (+Z) to'g'ri o'qiydi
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
	var anims := ["M_Wave", "M_Yell", "M_Count", "M_Bored", "M_Agree", "M_Point", "O_Chaqir", "O_Chaqir"]
	var an: String = anims[_rng.randi() % anims.size()]
	if an == "M_Point":
		an = "M_HandRaise"
	# ish harakati (ANI 1195, 1196, 1194): ziravorchi qoshiqda paketga soladi, qassob chopadi, qolganlar tarozida tortadi
	var work: String = {"ziravor": "O_Ziravor", "gosht": "O_Qassob"}.get(row[0], "O_Tarozi")
	if _rng.randf() < (0.7 if work == "O_Qassob" else 0.4):
		an = work
	if work == "O_Ziravor":
		Humanoid.prop(n, "scoop", true)
	elif work == "O_Qassob":
		Humanoid.prop(n, "cleaver", true)
		n.position = Vector3(0, 0, -0.78)   # chopqi to'nkaga yetsin
	Humanoid.play(n, an)
	people.append({"node": n, "anims": [an, "M_Wave", "M_Count", "O_Chaqir", work], "lines": SELLER_LINES, "who": "Sotuvchi", "bubble": null, "t": _rng.randf_range(2, 9), "said": 0.0})
	var st_d := {"root": root, "kind": String(row[0]), "seller": n}
	if String(GOODS.get(String(row[0]), ["", ""])[1]) != "donasi":
		st_d["scale"] = _scale(root)
	stalls.append(st_d)

## Shahar detali 56: ziravor uyumlari: tog'oralarda rangli konuslar (qizil qalampir, sariq
## zarchava, jigarrang zira, to'q sariq paprika, yashil reyhon), ustida mayda chang.
func _spices(parent: Node3D) -> void:
	var cols := [Color(0.72, 0.12, 0.06), Color(0.93, 0.7, 0.12), Color(0.42, 0.28, 0.14), Color(0.88, 0.42, 0.1), Color(0.35, 0.45, 0.18), Color(0.6, 0.08, 0.12)]
	var bowl := StandardMaterial3D.new()
	bowl.albedo_color = Color(0.82, 0.8, 0.75)
	bowl.roughness = 0.6
	for i in 6:
		var x := -1.25 + float(i) * 0.5
		var z := -0.15 if i % 2 == 0 else 0.25
		var b := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.22
		bm.bottom_radius = 0.16
		bm.height = 0.08
		b.mesh = bm
		b.material_override = bowl
		b.position = Vector3(x, 0.96, z)
		b.visibility_range_end = 120.0
		parent.add_child(b)
		var c := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 0.2
		cm.height = _rng.randf_range(0.22, 0.34)
		cm.radial_segments = 14
		c.mesh = cm
		var m := StandardMaterial3D.new()
		m.albedo_color = cols[i % cols.size()]
		m.roughness = 1.0
		c.material_override = m
		c.position = Vector3(x, 1.0 + cm.height / 2.0, z)
		c.visibility_range_end = 120.0
		parent.add_child(c)
	# havodagi mayda ziravor changi (kunduzi, sekin ko'tariladi)
	var pt := GPUParticles3D.new()
	pt.amount = 40
	pt.lifetime = 4.0
	pt.visibility_aabb = AABB(Vector3(-2, -0.5, -1), Vector3(4, 3, 2))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(1.4, 0.05, 0.4)
	pm.gravity = Vector3(0, 0.04, 0)
	pm.initial_velocity_min = 0.02
	pm.initial_velocity_max = 0.08
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 60.0
	pm.color = Color(0.95, 0.75, 0.45, 0.35)
	pt.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.025, 0.025)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.vertex_color_use_as_albedo = true
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.material = dm
	pt.draw_pass_1 = qm
	pt.position = Vector3(0, 1.1, 0)
	pt.visibility_range_end = 40.0
	parent.add_child(pt)

## Shahar detali 60: kechqurun rastalar brezent bilan yopiladi (19:30 dan 7:00 gacha).
var _tarps: Array = []
var _closed := false
## Rastalar: {root, kind, seller} — savdolashish uchun (shahar detali 57)
var stalls: Array = []
var _haggle := {}        # joriy savdo: {stall, price, base, tries}

## Mahsulot: [ko'rsatma nomi, birlik, asosiy narx so'm, ovqat +, kuch +]
const GOODS := {
	"qovun": ["Qovun", "donasi", 18000, 30.0, 0.0], "tarvuz": ["Tarvuz", "donasi", 22000, 30.0, 5.0],
	"anor": ["Anor", "kilosi", 25000, 15.0, 5.0], "pomidor": ["Pomidor", "kilosi", 12000, 10.0, 0.0],
	"non": ["Patir non", "donasi", 6000, 20.0, 0.0], "ziravor": ["Osh ziravori", "100 grami", 9000, 0.0, 0.0],
	"gosht": ["Mol go'shti", "kilosi", 95000, 25.0, 5.0],
}
const HAGGLE_OK := ["Mayli, siz uchun %s!", "Bo'pti, %s, faqat boshqalarga aytmang!", "Xo'p, %s. Baraka bersin!"]
const HAGGLE_NO := ["Arzon bo'lmaydi, uka, o'zim zo'rg'a olib kelyapman.", "Bu narxda hech kim bermaydi, aylanib keling!",
	"Insof bilan aytyapman, bundan tushmaydi."]

## Yaqinda ochiq rasta bo'lsa: savdolashish taklifi.
func prompt(p: Vector3) -> String:
	if _closed or main.mode != "foot":
		return ""
	var st := _stall_near(p)
	if st.is_empty():
		return ""
	return "E: " + String(GOODS[st["kind"]][0]) + " olish (savdolashish)"

func _stall_near(p: Vector3) -> Dictionary:
	if p.distance_to(C) > 90.0:
		return {}
	for st in stalls:
		var r: Node3D = st["root"]
		var front := r.global_transform * Vector3(0, 0, 1.5)
		if Vector2(front.x, front.z).distance_to(Vector2(p.x, p.z)) < 1.8:
			return st
	return {}

func interact() -> bool:
	var p: Vector3 = main.player_pos()
	if prompt(p) == "" or main.story == null or main.story.dialog_open:
		return false
	var st := _stall_near(p)
	var g: Array = GOODS[st["kind"]]
	var base: int = main.econ.price(int(g[2]))
	# sotuvchi avval biroz qimmat aytadi
	var start := int(round(base * _rng.randf_range(1.15, 1.35) / 500.0)) * 500
	_haggle = {"stall": st, "price": start, "base": base, "tries": 0}
	var seller: Node3D = st["seller"]
	Humanoid.play(seller, "M_Wave")
	_offer(["Sotuvchi", "Kelin, aka, %s %s — %s so'm! Arzon beraman!" % [String(g[0]).to_lower(), g[1], UI.fmt(start)]])
	return true

func _offer(line: Array) -> void:
	var g: Array = GOODS[_haggle["stall"]["kind"]]
	var pr: int = _haggle["price"]
	var a := "Arzonroq qiling" if int(_haggle["tries"]) < 3 else "Kerak emas"
	main.story.ask([line], a, "Olaman: %s" % UI.fmt(pr), func(i: int):
		if i == 1:
			_buy()
		elif int(_haggle["tries"]) >= 3:
			main.hud.overhear("Sotuvchi", "Mayli, yana keling!")
		else:
			_try_haggle())

func _try_haggle() -> void:
	_haggle["tries"] = int(_haggle["tries"]) + 1
	var seller: Node3D = _haggle["stall"]["seller"]
	var pr: int = _haggle["price"]
	var floor_p := int(_haggle["base"]) * 0.85
	# har urinishda ko'nish ehtimoli kamayadi; tannarxdan pastga tushmaydi
	var chance := 0.75 - 0.18 * float(_haggle["tries"] - 1)
	if pr > floor_p and _rng.randf() < chance:
		var np := int(maxf(floor_p, pr * _rng.randf_range(0.86, 0.93)) / 500.0) * 500
		_haggle["price"] = np
		Humanoid.play(seller, "M_Agree")
		if main.snd:
			main.snd.play("cash", -14.0)
		_offer(["Sotuvchi", HAGGLE_OK[_rng.randi() % HAGGLE_OK.size()] % (UI.fmt(np) + " so'm")])
	else:
		Humanoid.play(seller, "M_No" if Humanoid.has_anim(seller, "M_No") else "M_Dismiss")
		var last: String = "Bo'ldi, aka, bu oxirgi narx!" if int(_haggle["tries"]) >= 3 else HAGGLE_NO[_rng.randi() % HAGGLE_NO.size()]
		_haggle["tries"] = maxi(int(_haggle["tries"]), 3) if int(_haggle["tries"]) >= 2 else _haggle["tries"]
		_offer(["Sotuvchi", last])

func _buy() -> void:
	var st = main.state
	var g: Array = GOODS[_haggle["stall"]["kind"]]
	var pr: int = _haggle["price"]
	if st.money < pr:
		main.hud.toast("Pul yetmaydi", Color(1, 0.5, 0.35))
		return
	st.add_money(-pr, "Chorsu: " + String(g[0]))
	var sl = _haggle["stall"].get("scale")
	if sl != null and is_instance_valid(sl):
		# tarozida tortib beradi: kilo tovar 0.95-1.15 kg, ziravor 100 g atrofida
		var kg := _rng.randf_range(0.95, 1.15) if String(g[1]) == "kilosi" else _rng.randf_range(0.098, 0.112)
		(sl as Label3D).text = "%.2f" % kg if kg >= 0.5 else "%.3f" % kg
		Humanoid.play(_haggle["stall"]["seller"], "O_Tarozi" if Humanoid.has_anim(_haggle["stall"]["seller"], "O_Tarozi") else "M_Count")
		main.hud.toast("Tarozida: %s kg" % ("%.2f" % kg if kg >= 0.5 else "%.3f" % kg), Color(0.75, 0.9, 1.0))
	if main.snd != null:
		main.snd.play("coins", -6.0)
	st.hunger = minf(100.0, float(st.hunger) + float(g[3]))
	st.energy = minf(100.0, float(st.energy) + float(g[4]))
	var saved := int(_haggle["base"] * 1.25) - pr
	Humanoid.play(_haggle["stall"]["seller"], "M_Thanks" if Humanoid.has_anim(_haggle["stall"]["seller"], "M_Thanks") else "M_Agree")
	main.hud.overhear("Sotuvchi", "Baraka toping! Yana keling!")
	if int(_haggle["tries"]) > 0 and saved > 0:
		main.econ.event("haggle")
		main.hud.toast("Savdolashdingiz: %s so'm tejaldi" % UI.fmt(saved), UI.GOLD)
	st.message("Chorsu bozori", "Chek: %s — %s so'm. Rahmat!" % [String(g[0]), UI.fmt(pr)])
func _tarp(parent: Node3D) -> Node3D:
	var t := Node3D.new()
	var m := StandardMaterial3D.new()
	m.albedo_color = [Color(0.15, 0.32, 0.6), Color(0.55, 0.6, 0.62), Color(0.2, 0.45, 0.3)][_rng.randi() % 3]
	m.roughness = 0.85
	_box(t, Vector3(0, 1.25, 0), Vector3(3.4, 0.7, 1.5), m)
	_box(t, Vector3(0, 0.95, 0.76), Vector3(3.4, 0.2, 0.02), m)
	t.rotation.z = _rng.randf_range(-0.03, 0.03)
	t.visible = false
	parent.add_child(t)
	return t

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

## Bozor tarozisi: oq emal kosa, temir oyoq, siferblat (xaridor tomonga qaragan raqamli ko'rsatkich).
func _scale(root: Node3D) -> Label3D:
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.82, 0.83, 0.85)
	steel.metallic = 0.5
	steel.roughness = 0.4
	var base := Vector3(1.3, 0.92, -0.3)
	_box(root, base + Vector3(0, 0.06, 0), Vector3(0.3, 0.12, 0.26), steel)
	var bowl := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.2
	bm.bottom_radius = 0.13
	bm.height = 0.06
	bowl.mesh = bm
	bowl.material_override = steel
	bowl.position = base + Vector3(0, 0.15, 0)
	bowl.visibility_range_end = 120.0
	root.add_child(bowl)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.06, 0.08, 0.08)
	_box(root, base + Vector3(0, 0.08, 0.135), Vector3(0.2, 0.07, 0.01), dark)
	var l := Label3D.new()
	l.text = "0.00"
	l.font_size = 30
	l.pixel_size = 0.0022
	l.modulate = Color(0.4, 1.0, 0.5)
	l.outline_size = 0
	l.position = base + Vector3(0, 0.08, 0.142)
	l.visibility_range_end = 25.0
	root.add_child(l)
	return l

## Go'sht rastasi: peshtaxtada yog'li bo'laklar, tepada ilgakda osilgan son va qovurg'alar.
func _meat(parent: Node3D) -> void:
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.55, 0.1, 0.09)
	red.roughness = 0.45
	var fat := StandardMaterial3D.new()
	fat.albedo_color = Color(0.93, 0.88, 0.8)
	fat.roughness = 0.6
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.6, 0.61, 0.63)
	steel.metallic = 0.8
	steel.roughness = 0.35
	# peshtaxtadagi bo'laklar: oval qizil kesim, bir chetida oq yog' hoshiyasi (biroz pastroq, kattaroq)
	for i in 9:
		var r := _rng.randf_range(0.07, 0.11)
		var pos := Vector3(-1.3 + i * 0.3 + _rng.randf_range(-0.06, 0.06), 0.935, 0.25 + _rng.randf_range(-0.1, 0.15))
		var c := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = r
		cm.bottom_radius = r
		cm.height = 0.035
		cm.radial_segments = 9
		c.mesh = cm
		var mt := red.duplicate() as StandardMaterial3D
		mt.albedo_color = red.albedo_color.lerp(Color(0.68, 0.18, 0.16), _rng.randf())
		c.material_override = mt
		c.position = pos
		c.scale = Vector3(1.5, 1.0, 1.0)
		c.rotation = Vector3(_rng.randf_range(-0.06, 0.06), _rng.randf() * TAU, 0)
		c.visibility_range_end = 60.0
		parent.add_child(c)
		var f := MeshInstance3D.new()
		var fm := CylinderMesh.new()
		fm.top_radius = r * 1.06
		fm.bottom_radius = r * 1.06
		fm.height = 0.03
		fm.radial_segments = 9
		f.mesh = fm
		f.material_override = fat
		f.position = Vector3(r * 0.12, -0.004, r * 0.1)
		c.add_child(f)
	# ilgak temiri va osilgan sonlar: sotuvchining orqasida, boshini to'smaydi
	var rz := -1.35
	for sx in [-1.5, 1.5]:
		_box(parent, Vector3(sx, 1.1, rz), Vector3(0.05, 2.0, 0.05), steel)
	_box(parent, Vector3(0, 2.08, rz), Vector3(3.1, 0.04, 0.04), steel)
	for x in [-1.05, -0.6, 0.75]:
		var xx: float = x + _rng.randf_range(-0.08, 0.08)
		_box(parent, Vector3(xx, 1.98, rz), Vector3(0.012, 0.18, 0.012), steel)
		# son: tepasi yo'g'on (yog' qatlami bilan), pastga ingichkalashadi, uchida oq suyak
		var h := _rng.randf_range(0.55, 0.7)
		var leg := MeshInstance3D.new()
		var lm := CylinderMesh.new()
		lm.top_radius = _rng.randf_range(0.12, 0.15)
		lm.bottom_radius = 0.045
		lm.height = h
		lm.radial_segments = 10
		leg.mesh = lm
		leg.material_override = red
		leg.position = Vector3(xx, 1.9 - h * 0.5, rz)
		leg.scale = Vector3(1.0, 1.0, 0.7)
		leg.visibility_range_end = 120.0
		parent.add_child(leg)
		var cap := MeshInstance3D.new()
		var cpm := CylinderMesh.new()
		cpm.top_radius = lm.top_radius * 1.04
		cpm.bottom_radius = lm.top_radius * 0.8
		cpm.height = h * 0.3
		cpm.radial_segments = 10
		cap.mesh = cpm
		cap.material_override = fat
		cap.position = Vector3(0, h * 0.35, 0.02)
		cap.scale = Vector3(1.0, 1.0, 0.9)
		leg.add_child(cap)
		var bone := MeshInstance3D.new()
		var bm := SphereMesh.new()
		bm.radius = 0.035
		bm.height = 0.07
		bone.mesh = bm
		bone.material_override = fat
		bone.position = Vector3(0, -h * 0.5, 0)
		leg.add_child(bone)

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
	var lines: Array = p["lines"]
	if main.hud == null or not main.hud.overhear(p.get("who", "Bozorda"), lines[_rng.randi() % lines.size()]):
		return
	var b: Label3D = p["bubble"]
	if b == null:
		b = Humanoid.talk_mark(n)
		p["bubble"] = b
	b.visible = true
	p["said"] = 3.2
	var anims: Array = p["anims"]
	Humanoid.play(n, anims[_rng.randi() % anims.size()])

func _process(delta: float) -> void:
	SpikeLog.begin("chorsu_bazaar:p")
	_sl_process(delta)
	SpikeLog.end()

func _sl_process(delta: float) -> void:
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
				b.visible = p["said"] > 0.0
	if near_c:
		_porter_step(delta, pp)
	if _t > 0.0:
		return
	_t = 0.4
	var h := float(main.state.hour)
	var closed := h >= 19.5 or h < 7.0
	if closed != _closed:
		_closed = closed
		for t in _tarps:
			(t as Node3D).visible = closed
	for p in people:
		var n: Node3D = p["node"]
		var d := n.global_position.distance_to(pp)
		n.visible = near_c and d < 110.0 and not (_closed and p.get("who", "") == "Sotuvchi")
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
