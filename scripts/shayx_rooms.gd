extends RefCounted
## Shayxontohur ichki joylari (coordinator 10:10 tartibi, 2-band):
##  - "chorsu_ichi": Chorsu bozori gumbazi ichi: dumaloq zal, gumbaz shifti va tuynuk, aylana galereya,
##    ichki halqada go'sht va sut rastalari, tashqi halqada ziravor, quruq meva, yong'oq, non. Har rastada
##    sotuvchi bilan savdolashish (narx avval qimmat aytiladi, 3 urinish, tannarxdan pastga tushmaydi).
##  - "nonvoy": guzardagi tandirxona: tandir ichida olov, nonvoy non yopadi, peshtaxtada patir va obi non.
##  - "guzar_choy": guzar choyxonasi: so'rilar, samovar, qozonda osh; choyxonachidan choy yoki osh buyurtma
##    qilinadi, u laganda olib keladi, so'rida o'tirib yeyiladi.
## Interiors.gd yordamchilari (_box, _cyl, _m, _spot, _npc, _suri...) bilan quriladi (HomeFlat kabi).
const Humanoid = preload("res://scripts/humanoid.gd")
const UI = preload("res://scripts/ui_kit.gd")

static var I
static var _rng := RandomNumberGenerator.new()
static var _hg := {}        # joriy savdolashish

## [nomi, birligi, narx so'm, ochlik +, quvvat +, rang]
const GOODS := {
	"gosht": ["Mol go'shti", "kilosi", 115000, 0.0, 0.0, Color(0.62, 0.12, 0.12)],
	"qoy": ["Qo'y go'shti", "kilosi", 125000, 0.0, 0.0, Color(0.7, 0.2, 0.18)],
	"qazi": ["Qazi", "donasi", 160000, 25.0, 5.0, Color(0.45, 0.15, 0.12)],
	"qatiq": ["Qatiq", "bankasi", 14000, 12.0, 4.0, Color(0.96, 0.95, 0.9)],
	"suzma": ["Suzma", "kilosi", 38000, 15.0, 5.0, Color(0.97, 0.96, 0.92)],
	"qurt": ["Qurt", "o'n donasi", 10000, 6.0, 2.0, Color(0.95, 0.92, 0.82)],
	"ziravor": ["Osh ziravori (zira)", "100 grami", 9000, 0.0, 0.0, Color(0.55, 0.38, 0.18)],
	"qalampir": ["Qizil qalampir", "100 grami", 7000, 0.0, 0.0, Color(0.78, 0.14, 0.08)],
	"zirk": ["Zirk", "100 grami", 12000, 0.0, 0.0, Color(0.55, 0.1, 0.12)],
	"mayiz": ["Mayiz", "kilosi", 45000, 18.0, 6.0, Color(0.32, 0.18, 0.08)],
	"orik": ["Qand o'rik", "kilosi", 60000, 18.0, 6.0, Color(0.88, 0.55, 0.18)],
	"yongoq": ["Yong'oq", "kilosi", 70000, 16.0, 8.0, Color(0.62, 0.45, 0.25)],
	"bodom": ["Bodom", "kilosi", 120000, 14.0, 8.0, Color(0.75, 0.6, 0.42)],
	"patir": ["Patir non", "donasi", 6000, 20.0, 0.0, Color(0.85, 0.6, 0.3)],
}
const INNER := ["gosht", "qoy", "qazi", "qatiq", "suzma", "qurt", "gosht", "qatiq"]
const OUTER := ["ziravor", "qalampir", "zirk", "mayiz", "orik", "yongoq", "bodom", "patir", "ziravor", "mayiz", "orik", "yongoq"]
const HAGGLE_OK := ["Mayli, siz uchun %s!", "Bo'pti, %s, faqat boshqalarga aytmang!", "Xo'p, %s. Baraka bersin!"]
const HAGGLE_NO := ["Arzon bo'lmaydi, uka, o'zim zo'rg'a olib kelyapman.", "Bu narxda hech kim bermaydi, aylanib keling!",
	"Insof bilan aytyapman, bundan tushmaydi."]

## Xarita urug'i: kirish eshigi qaysi bino devorida (place_entrances shu nuqtaga eng yaqin devorni topadi).
## [xona, tayanch landmark kaliti, landmarkdan siljish (m, mahalliy o'q bo'yicha)]
const SEEDS := [["chorsu_ichi", "chorsu", 0.0], ["nonvoy", "hovendi", 70.0], ["guzar_choy", "taxtapul", 60.0]]

static func seed_pois(city) -> void:
	var lm = city.get("landmarks")
	if lm == null or not "real_pois" in city:
		return
	for s in SEEDS:
		var id: String = s[0]
		if city.real_pois.has(id) or not lm.obbs.has(s[1]):
			continue
		var o: Array = lm.obbs[s[1]]
		var c := Vector2(float(o[0]), float(o[1]))
		var ax := Vector2(cos(float(o[2])), sin(float(o[2])))
		var off: float = float(s[2])
		if off <= 0.0:
			# o'zining devori: markazdan uzun o'q bo'yicha devordan sal tashqarida
			city.real_pois[id] = c + ax * (float(o[3]) * 0.5 + 3.0)
		else:
			city.real_pois[id] = c + ax.orthogonal() * off

static func build(it, id: String, w: float, d: float) -> void:
	I = it
	_rng.seed = hash(id) + int(I.main.state.day)
	match id:
		"chorsu_ichi":
			_chorsu(w, d)
		"nonvoy":
			_nonvoy(w, d)
		"guzar_choy":
			_choyxona(w, d)

static func has(id: String) -> bool:
	return id in ["chorsu_ichi", "nonvoy", "guzar_choy"]

static func on_enter(it, id: String) -> void:
	I = it
	match id:
		"chorsu_ichi":
			I._say("Sotuvchi", "Kelinglar, kelinglar! Go'sht yangi, qatiq bugungi, ziravor Farg'onadan!")
		"nonvoy":
			I._say("Nonvoy", "Assalomu alaykum! Tandirdan hozir chiqdi, issiq-issiq!")
		"guzar_choy":
			I._say("Choyxonachi", "Keling, uka! So'riga o'ting, choy damlab beray.")

# ---------------- Chorsu gumbazi ichi ----------------

static func _chorsu(w: float, d: float) -> void:
	var C := Vector3(0, 0, d * 0.5 + 0.5)
	var R := 18.5
	var stone: Material = I._m(Color(0.74, 0.72, 0.68), 0.7, 0.0, "marble", 4.0)
	var wall: Material = I._m(Color(0.9, 0.87, 0.8), 0.9)
	var tile: Material = I._m(Color(0.1, 0.45, 0.6), 0.35)
	# pol (to'rtburchak tayanch: chetida tushib ketmaslik uchun) va dumaloq naqshli markaz
	I._box(Vector3(w + 0.4, 0.2, d + 0.4), Vector3(0, -0.1, d * 0.5), stone)
	I._cyl(6.0, 0.02, C + Vector3(0, 0.011, 0), I._m(Color(0.55, 0.42, 0.3), 0.85), false)
	I._cyl(5.6, 0.022, C + Vector3(0, 0.012, 0), I._m(Color(0.82, 0.76, 0.62), 0.85), false)
	# kirish yo'lagi (z 0..C.z-R) va eshik
	var vz := C.z - R
	for sx in [-1.0, 1.0]:
		I._box(Vector3(0.3, 4.0, vz + 0.6), Vector3(sx * 1.8, 2.0, vz * 0.5), wall)
	I._box(Vector3(3.9, 0.6, vz + 0.6), Vector3(0, 4.0, vz * 0.5), wall)
	I._box(Vector3(3.9, 4.6, 0.2), Vector3(0, 2.3, -0.1), wall)
	I._sign("CHIQISH", Vector3(0, 3.2, 0.12), 34, Color(0.1, 0.6, 0.3), 0.0)
	I._spot(Vector3(0, 0, 0.9), 1.3, "E: Chiqish", I.leave)
	# aylana devor: 32 bo'lak, eshik oldida ochiq
	var n := 32
	for i in n:
		var a := TAU * (float(i) + 0.5) / float(n)
		var dir := Vector3(sin(a), 0, -cos(a))     # a=0 -> eshik tomoni (-z)
		if absf(wrapf(a, -PI, PI)) < 0.12:
			continue
		var seg: MeshInstance3D = I._box(Vector3(2 * R * sin(PI / n) + 0.15, 6.5, 0.5), C + dir * R + Vector3(0, 3.25, 0), wall)
		seg.rotation.y = atan2(dir.x, dir.z)
		# pastki ko'k koshin belbog'i
		var t: MeshInstance3D = I._box(Vector3(2 * R * sin(PI / n) + 0.1, 1.0, 0.05), C + dir * (R - 0.27) + Vector3(0, 0.6, 0), tile, false)
		t.rotation.y = seg.rotation.y
	# aylana galereya (2-qavat ayvoni): plita + panjara, ustunlar
	var gal: Material = I._m(Color(0.86, 0.82, 0.74), 0.8)
	var rail: Material = I._m(Color(0.28, 0.3, 0.32), 0.4, 0.6)
	for i in n:
		var a := TAU * (float(i) + 0.5) / float(n)
		var dir := Vector3(sin(a), 0, -cos(a))
		var p: MeshInstance3D = I._box(Vector3(2 * 15.8 * sin(PI / n) + 0.2, 0.3, 2.8), C + dir * (R - 1.5) + Vector3(0, 6.5, 0), gal, false)
		p.rotation.y = atan2(dir.x, dir.z)
		var r: MeshInstance3D = I._box(Vector3(2 * 15.4 * sin(PI / n) + 0.1, 0.9, 0.05), C + dir * (R - 2.9) + Vector3(0, 7.1, 0), rail, false)
		r.rotation.y = p.rotation.y
		if i % 4 == 0:
			I._cyl(0.22, 6.5, C + dir * (R - 2.9) + Vector3(0, 3.25, 0), gal, true)
		# 2-qavat do'konchalari: devordagi rangli jalyuzi va lavhacha
		if absf(wrapf(a, -PI, PI)) > 0.3:
			var sc := Color.from_hsv(fmod(float(i) * 0.137, 1.0), 0.45, 0.75)
			var sh: MeshInstance3D = I._box(Vector3(2 * R * sin(PI / n) - 0.5, 2.2, 0.06), C + dir * (R - 0.3) + Vector3(0, 7.8, 0), I._m(sc, 0.6, 0.2), false)
			sh.rotation.y = p.rotation.y
			var lb: MeshInstance3D = I._box(Vector3(2 * R * sin(PI / n) - 0.6, 0.35, 0.05), C + dir * (R - 0.34) + Vector3(0, 9.15, 0), I._m(Color(0.95, 0.92, 0.82), 0.5), false)
			lb.rotation.y = p.rotation.y
	# gumbaz shifti (ichdan ko'rinadi) va tepadagi tuynuk
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = R + 0.3
	sm.height = (R + 0.3) * 2.0
	sm.is_hemisphere = true
	sm.radial_segments = 48
	sm.rings = 16
	sm.flip_faces = true
	dome.mesh = sm
	var dm: StandardMaterial3D = I._m(Color(0.16, 0.46, 0.6), 0.7)   # gumbaz ichi: firuza-ko'k
	dm.cull_mode = BaseMaterial3D.CULL_DISABLED
	dome.material_override = dm
	dome.position = C + Vector3(0, 6.5, 0)
	dome.scale = Vector3(1, 0.62, 1)
	I.room.add_child(dome)
	I.ceilings.append(dome)
	var sky: Material = I._m(Color(0.85, 0.93, 1.0), 0.3, 0.0, "", 1.0, 2.6)
	I._cyl(2.6, 0.1, C + Vector3(0, 6.5 + (R + 0.3) * 0.62 - 0.4, 0), sky, false)
	# gumbaz qovurg'alari: 16 ta ingichka yoy (bo'laklardan)
	var rib: Material = I._m(Color(0.95, 0.93, 0.88), 0.8)
	for k in 16:
		var a := TAU * float(k) / 16.0
		for j in 6:
			var t0 := float(j) / 6.0 * PI * 0.5
			var t1 := float(j + 1) / 6.0 * PI * 0.5
			var p0 := Vector3(sin(a) * cos(t0) * R, sin(t0) * R * 0.62, -cos(a) * cos(t0) * R)
			var p1 := Vector3(sin(a) * cos(t1) * R, sin(t1) * R * 0.62, -cos(a) * cos(t1) * R)
			var mid := C + Vector3(0, 6.5, 0) + (p0 + p1) * 0.5 * 0.985
			var bx: MeshInstance3D = I._box(Vector3(0.35, 0.25, p0.distance_to(p1)), mid, rib, false)
			bx.look_at_from_position(mid, C + Vector3(0, 6.5, 0) + p1 * 0.985, Vector3.UP)
			I.ceilings.append(bx)
	# yorug'lik: tuynukdan tushadigan iliq nur + atrofda yumshoq chiroqlar
	I._light(C + Vector3(0, 15.0, 0), 2.2, 26.0, Color(1.0, 0.96, 0.88), true)
	for k in 6:
		var a := TAU * float(k) / 6.0
		I._light(C + Vector3(sin(a) * 11.0, 5.5, -cos(a) * 11.0), 0.8, 12.0, Color(1.0, 0.9, 0.75))
	# rastalar: ichki halqa (go'sht, sut), tashqi halqa (ziravor, quruq meva, non)
	for i in INNER.size():
		var a := TAU * (float(i) + 0.5) / float(INNER.size())
		_stall(C, a, 7.0, INNER[i])
	for i in OUTER.size():
		var a := TAU * (float(i) + 0.5) / float(OUTER.size())
		if absf(wrapf(a, -PI, PI)) < 0.35:
			continue   # kirish yo'li bo'sh qoladi
		_stall(C, a, 13.5, OUTER[i])
	# xaridorlar: rastalar orasida yuradi va turadi
	for k in 9:
		var a := _rng.randf() * TAU
		var rr := _rng.randf_range(9.5, 11.5)
		var p := C + Vector3(sin(a) * rr, 0, -cos(a) * rr)
		var np: Node3D = I._npc(p, a + PI * 0.5 * (1.0 if k % 2 == 0 else -1.0), "M_Idle" if k % 3 else "M_Talk")
		if k % 2 == 0:
			var b := a + _rng.randf_range(0.4, 0.9)
			I._walk(np, C + Vector3(sin(b) * rr, 0, -cos(b) * rr), Callable(), 0.9)
	I._sign("CHORSU BOZORI", Vector3(0, 4.6, C.z + R - 3.4), 130, Color(0.08, 0.32, 0.5), PI)
	# osma bayroqchalar (bayram gilami rangida) galereyalar orasida
	for k in 8:
		var a2 := TAU * float(k) / 8.0
		var fc: Color = [Color(0.85, 0.2, 0.15), Color(0.95, 0.75, 0.15), Color(0.1, 0.5, 0.75), Color(0.2, 0.6, 0.3)][k % 4]
		var fl: MeshInstance3D = I._box(Vector3(0.9, 1.6, 0.03), C + Vector3(sin(a2) * 9.0, 9.5, -cos(a2) * 9.0), I._m(fc, 0.8), false)
		fl.rotation.y = a2

## Bitta rasta: peshtaxta, ustida mol (rangli uyumlar), orqada sotuvchi, oldida savdolashish nuqtasi.
static func _stall(C: Vector3, a: float, r: float, kind: String) -> void:
	var g: Array = GOODS[kind]
	var dir := Vector3(sin(a), 0, -cos(a))
	var yaw := atan2(dir.x, dir.z)
	var base := C + dir * r
	var wood: Material = I._m(Color(0.5, 0.34, 0.2), 0.6, 0.0, "wood", 1.5)
	var top: Material = I._m(Color(0.86, 0.85, 0.8), 0.3)
	var counter: MeshInstance3D = I._box(Vector3(2.6, 0.95, 1.0), base + Vector3(0, 0.475, 0), wood)
	counter.rotation.y = yaw
	var tp: MeshInstance3D = I._box(Vector3(2.7, 0.05, 1.1), base + Vector3(0, 0.975, 0), top, false)
	tp.rotation.y = yaw
	# mol: go'sht = qizil bo'laklar va ilgakda osilgan; sut = oq bankalar; ziravor = konus uyumlar; quruq meva = tog'oralar
	var gc: Color = g[5]
	var side := dir.cross(Vector3.UP).normalized()
	var mat: Material = I._m(gc, 0.75)
	if kind in ["gosht", "qoy", "qazi"]:
		for k in 4:
			var q: MeshInstance3D = I._box(Vector3(0.4, 0.16, 0.3), base + side * (-0.9 + 0.6 * k) + Vector3(0, 1.08, 0), mat, false)
			q.rotation.y = yaw + _rng.randf_range(-0.3, 0.3)
		var bar: MeshInstance3D = I._box(Vector3(2.6, 0.05, 0.05), base + dir * 0.45 + Vector3(0, 2.3, 0), I._m(Color(0.6, 0.62, 0.64), 0.3, 0.8), false)
		bar.rotation.y = yaw
		for k in 3:
			I._box(Vector3(0.22, 0.6, 0.16), base + dir * 0.45 + side * (-0.7 + 0.7 * k) + Vector3(0, 1.85, 0), mat, false)
	elif kind in ["qatiq", "suzma", "qurt"]:
		for k in 6:
			I._cyl(0.09, 0.16, base + side * (-1.0 + 0.4 * k) + dir * _rng.randf_range(-0.2, 0.2) + Vector3(0, 1.08, 0), mat, false)
	elif kind in ["ziravor", "qalampir", "zirk"]:
		var cols := [gc, Color(0.85, 0.65, 0.15), Color(0.3, 0.45, 0.2), Color(0.6, 0.25, 0.1)]
		for k in 5:
			var c2: Color = cols[k % cols.size()]
			I._cyl(0.2, 0.08, base + side * (-1.0 + 0.5 * k) + Vector3(0, 1.04, 0), I._m(Color(0.75, 0.72, 0.68), 0.4), false)
			I._cyl(0.02, 0.22, base + side * (-1.0 + 0.5 * k) + Vector3(0, 1.18, 0), I._m(c2, 0.95), false, null, 0.19)
	else:
		for k in 4:
			I._cyl(0.3, 0.07, base + side * (-0.9 + 0.6 * k) + Vector3(0, 1.03, 0), I._m(Color(0.7, 0.55, 0.3), 0.6, 0.3), false)
			I._cyl(0.26, 0.09, base + side * (-0.9 + 0.6 * k) + Vector3(0, 1.1, 0), mat, false, null, 0.12)
	# soyabon (rasta rangida yo'l-yo'l) va osma chiroq
	var aw_c := gc.lerp(Color.WHITE, 0.55)
	for k in 4:
		var st: MeshInstance3D = I._box(Vector3(0.7, 0.04, 1.5), base + side * (-1.05 + 0.7 * k) + dir * 0.1 + Vector3(0, 2.55, 0),
			I._m(aw_c if k % 2 == 0 else Color(0.97, 0.96, 0.92), 0.8), false)
		st.rotation = Vector3(-0.18, yaw, 0)
	I._cyl(0.18, 0.12, base + Vector3(0, 2.35, 0), I._m(Color(1.0, 0.92, 0.7), 0.4, 0.0, "", 1.0, 1.6), false)
	# narx taxtachasi
	I._sign("%s\n%s so'm" % [String(g[0]).to_upper(), UI.fmt(int(g[2]))], base - dir * 0.56 + Vector3(0, 1.25, 0), 22, Color(0.1, 0.2, 0.35), yaw + PI, false)
	# sotuvchi (orqada, xaridorga qarab)
	var who := "Sotuvchi"
	var s: Node3D = I._npc(base + dir * 0.9, yaw + PI, "M_Idle")
	var spot_p := base - dir * 1.2
	I._spot(spot_p, 1.1, func(): return "E: %s olish (savdolashish)" % String(g[0]), func(): _start(kind, s, who))

static func _start(kind: String, seller: Node3D, who: String) -> void:
	if I.main.story == null or I.main.story.dialog_open:
		return
	var g: Array = GOODS[kind]
	var base: int = I.main.econ.price(int(g[2]))
	var start := int(round(base * _rng.randf_range(1.15, 1.35) / 500.0)) * 500
	_hg = {"kind": kind, "price": start, "base": base, "tries": 0, "seller": seller, "who": who}
	Humanoid.play(seller, "M_Wave" if Humanoid.has_anim(seller, "M_Wave") else "Idle")
	_offer([who, "Keling, aka, %s %s — %s so'm! Yangi keldi!" % [String(g[0]).to_lower(), g[1], UI.fmt(start)]])

static func _offer(line: Array) -> void:
	var pr: int = _hg["price"]
	var a := "Arzonroq qiling" if int(_hg["tries"]) < 3 else "Kerak emas"
	I.main.story.ask([line], a, "Olaman: %s" % UI.fmt(pr), func(i: int):
		if i == 1:
			_buy()
		elif int(_hg["tries"]) >= 3:
			I.main.hud.overhear(String(_hg["who"]), "Mayli, yana keling!")
		else:
			_haggle())

static func _haggle() -> void:
	_hg["tries"] = int(_hg["tries"]) + 1
	var seller: Node3D = _hg["seller"]
	var pr: int = _hg["price"]
	var floor_p := int(_hg["base"]) * 0.85
	var chance := 0.75 - 0.18 * float(_hg["tries"] - 1)
	if pr > floor_p and _rng.randf() < chance:
		var np := int(maxf(floor_p, pr * _rng.randf_range(0.86, 0.93)) / 500.0) * 500
		_hg["price"] = np
		Humanoid.play(seller, "M_Agree" if Humanoid.has_anim(seller, "M_Agree") else "Idle")
		_offer([String(_hg["who"]), HAGGLE_OK[_rng.randi() % HAGGLE_OK.size()] % (UI.fmt(np) + " so'm")])
	else:
		var last: String = "Bo'ldi, aka, bu oxirgi narx!" if int(_hg["tries"]) >= 3 else HAGGLE_NO[_rng.randi() % HAGGLE_NO.size()]
		if int(_hg["tries"]) >= 2:
			_hg["tries"] = 3
		_offer([String(_hg["who"]), last])

static func _buy() -> void:
	var st = I.main.state
	var g: Array = GOODS[_hg["kind"]]
	var pr: int = _hg["price"]
	if st.money < pr:
		I.main.hud.toast("Pul yetmaydi", Color(1, 0.5, 0.35))
		return
	st.add_money(-pr, "Chorsu: " + String(g[0]))
	if I.main.snd != null:
		I.main.snd.play("coins", -6.0)
	if float(g[3]) > 0.0:
		st.hunger = minf(100.0, float(st.hunger) + float(g[3]))
		st.energy = minf(100.0, float(st.energy) + float(g[4]))
	else:
		st.fridge = int(st.fridge) + 1   # go'sht/ziravor uyga: muzlatkichda 1 porsiya ovqat bo'ladi
	var saved := int(_hg["base"] * 1.25) - pr
	I.main.hud.overhear(String(_hg["who"]), "Baraka toping! Yana keling!")
	if int(_hg["tries"]) > 0 and saved > 0:
		I.main.econ.event("haggle")
		I.main.hud.toast("Savdolashdingiz: %s so'm tejaldi" % UI.fmt(saved), UI.GOLD)
	st.message("Chorsu bozori", "Chek: %s — %s so'm. Rahmat!" % [String(g[0]), UI.fmt(pr)])

# ---------------- Guzar tandirxonasi ----------------

static func _nonvoy(w: float, d: float) -> void:
	I._shell(w, d, Color(0.93, 0.86, 0.74), Color(0.55, 0.35, 0.2), "terra", Color.WHITE, 1.4, Color(1.0, 0.86, 0.66))
	I._sign("TANDIR NON", Vector3(0, 3.6, d - 0.12), 76, Color(0.45, 0.2, 0.08))
	var clay: Material = I._m(Color(0.72, 0.5, 0.32), 0.95)
	var brick: Material = I._m(Color(0.62, 0.3, 0.2), 0.9, 0.0, "brick", 1.0)
	# ikki tandir: g'isht supa ustida, og'zida olov
	for sx in [-2.2, 2.2]:
		var c := Vector3(sx, 0, d - 2.4)
		I._box(Vector3(1.9, 0.6, 1.9), c + Vector3(0, 0.3, 0), brick)
		# tandir: loydan gumbazsimon "ko'za", og'zi oldinga qiya, ichida cho'g'
		var td := MeshInstance3D.new()
		var tm := SphereMesh.new()
		tm.radius = 0.82
		tm.height = 1.5
		tm.radial_segments = 24
		tm.rings = 12
		td.mesh = tm
		td.material_override = clay
		td.position = c + Vector3(0, 1.25, 0)
		I.room.add_child(td)
		var col := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = 0.8
		cy.height = 1.4
		cs.shape = cy
		col.add_child(cs)
		col.position = td.position
		I.room.add_child(col)
		var mouth: MeshInstance3D = I._cyl(0.36, 0.12, c + Vector3(0, 1.85, -0.32), I._m(Color(0.22, 0.12, 0.08), 0.95), false)
		mouth.rotation.x = -0.55
		var ember: MeshInstance3D = I._cyl(0.3, 0.02, c + Vector3(0, 1.9, -0.36), I._m(Color(1.0, 0.42, 0.08), 0.8, 0.0, "", 1.0, 3.0), false)
		ember.rotation.x = -0.55
		# oq ohak halqa (an'anaviy bezak)
		I._cyl(0.84, 0.08, c + Vector3(0, 1.0, 0), I._m(Color(0.9, 0.88, 0.82), 0.9), false)
		var fl := OmniLight3D.new()
		fl.light_color = Color(1.0, 0.55, 0.2)
		fl.light_energy = 1.2
		fl.omni_range = 4.0
		fl.position = c + Vector3(0, 1.9, 0)
		I.room.add_child(fl)
	# nonvoy tandir oldida (non yopayotgandek), shogird xamir yoyadi
	# O_Tandir: tandir og'zi ~0.9-1.1 m oldinda (bu yerda og'iz d-2.72 da)
	I._npc(Vector3(-2.2, 0, d - 3.8), 0.0, "O_Tandir", "Nonvoy")
	var table: Material = I._m(Color(0.55, 0.38, 0.22), 0.6, 0.0, "wood", 1.6)
	I._box(Vector3(2.4, 0.85, 1.0), Vector3(2.6, 0.425, d - 5.0), table)
	I._box(Vector3(2.2, 0.03, 0.8), Vector3(2.6, 0.865, d - 5.0), I._m(Color(0.96, 0.95, 0.9), 0.9), false)
	for k in 4:
		I._cyl(0.17, 0.03, Vector3(1.8 + 0.5 * k, 0.9, d - 5.0), I._m(Color(0.95, 0.92, 0.85), 0.9), false)
	I._npc(Vector3(2.6, 0, d - 4.2), PI, "M_Work", "Shogird")
	# peshtaxta: tayyor nonlar (patir, obi non) savatlarda
	var ct: Material = I._m(Color(0.45, 0.3, 0.18), 0.6, 0.0, "wood", 1.2)
	I._box(Vector3(4.2, 1.0, 0.8), Vector3(0, 0.5, 3.4), ct)
	for k in 6:
		var p := Vector3(-1.6 + 0.64 * k, 1.05, 3.4)
		I._cyl(0.2, 0.05, p, I._m(Color(0.85, 0.6, 0.3), 0.8), false)
		I._cyl(0.08, 0.052, p + Vector3(0, 0.003, 0), I._m(Color(0.95, 0.85, 0.65), 0.8), false)
	I._light(Vector3(0, 3.6, d * 0.5), 1.0, 10.0, Color(1.0, 0.88, 0.7), true)
	# xaridor issiq nonlarni quchoqlab eshik tomon ketadi (ANI O_NonQuchoq + "nonlar")
	var buyer: Node3D = I._npc(Vector3(1.2, 0, 2.6), PI, "O_NonQuchoq", "", Color(0, 0, 0, 0), "nonlar")
	var bt := buyer.create_tween().set_loops()
	bt.tween_property(buyer, "position", Vector3(1.2, 0, 0.8), 0.1 if I.instant else 3.0)
	bt.tween_callback(func(): buyer.visible = false)
	bt.tween_interval(6.0)
	bt.tween_callback(func():
		buyer.position = Vector3(1.2, 0, 2.6)
		buyer.visible = true)
	I._spot(Vector3(0, 0, 2.5), 1.3, func(): return "E: Non olish: patir 6 000, obi non 4 000", _buy_bread)
	# ertalab va kechqurun tandir oldida navbat ko'proq bo'ladi
	I._make_queue([Vector3(0.7, 0, 2.6), Vector3(0.9, 0, 1.9)], 0.0)

static func _buy_bread() -> void:
	if I.main.story == null or I.main.story.dialog_open:
		return
	I._wait_queue(_bread_dialog, "O_NonQuchoq", "nonlar")

static func _bread_dialog() -> void:
	if I.main.story == null or I.main.story.dialog_open:
		return
	I.main.story.ask([["Nonvoy", "Qaysi biridan beray? Patir yog'li, obi non yumshoq."]], "Obi non (4 000)", "Patir (6 000)", func(i: int):
		var pr := I.main.econ.price(6000 if i == 1 else 4000) as int
		var st = I.main.state
		if st.money < pr:
			I.main.hud.toast("Pul yetmaydi", Color(1, 0.5, 0.35))
			return
		st.add_money(-pr, "Tandirxona: non")
		st.hunger = minf(100.0, float(st.hunger) + 18.0)
		if I.main.snd != null:
			I.main.snd.play("coins", -6.0)
		I.main.hud.overhear("Nonvoy", "Issiqligida yeng! Baraka toping!"))

# ---------------- Guzar choyxonasi ----------------

static func _choyxona(w: float, d: float) -> void:
	I._shell(w, d, Color(0.95, 0.88, 0.72), Color(0.18, 0.38, 0.5), "terra", Color.WHITE, 1.6, Color(1.0, 0.86, 0.64))
	I._sign("GUZAR CHOYXONASI", Vector3(0, 3.7, d - 0.12), 70, Color(0.15, 0.3, 0.42))
	# so'rilar (4 ta), devorda suzani, burchakda samovar va o'choqdagi qozon
	for c in [Vector3(-3.2, 0, 4.6), Vector3(3.2, 0, 4.6), Vector3(-3.2, 0, 8.4), Vector3(3.2, 0, 8.4)]:
		I._suri(c)
	var ns: int = I.seats.size()
	_chess(Vector3(3.2, 0, 8.4), I.seats[ns - 4], I.seats[ns - 1])
	_nard(Vector3(3.2, 0, 4.6), I.seats[ns - 12], I.seats[ns - 9])
	_recline(I.seats[ns - 8])
	_shoe_guest(Vector3(-3.2, 0, 4.6), [I.seats[ns - 16], I.seats[ns - 13], I.seats[ns - 15]])
	# eshik yonida ikki keksa tik turib suhbatlashadi (O_Suhbat)
	var e1 := Vector3(-w / 2.0 + 1.0, 0, 6.0)
	var e2 := Vector3(-w / 2.0 + 1.5, 0, 6.8)
	_elder(e1, atan2(e2.x - e1.x, e2.z - e1.z), "O_Suhbat", 11)
	_elder(e2, atan2(e1.x - e2.x, e1.z - e2.z), "O_Suhbat", 23)
	var sm := StandardMaterial3D.new()
	sm.albedo_texture = UI.ikat_tex()
	sm.uv1_scale = Vector3(3, 2, 1)
	sm.roughness = 0.9
	for s in [-1.0, 1.0]:
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(2.2, 1.4)
		q.mesh = qm
		q.material_override = sm
		q.position = Vector3(s * (w / 2.0 - 0.03), 2.1, d * 0.5)
		q.rotation.y = -s * PI / 2.0
		I.room.add_child(q)
	# samovar: mis rangli tana, mo'ri, jo'mrak
	var brass: Material = I._m(Color(0.78, 0.55, 0.25), 0.3, 0.8)
	var sv := Vector3(w / 2.0 - 1.4, 0, d - 1.6)
	I._box(Vector3(1.4, 0.8, 0.9), sv + Vector3(0, 0.4, 0), I._m(Color(0.4, 0.28, 0.18), 0.6, 0.0, "wood", 1.0))
	I._cyl(0.28, 0.6, sv + Vector3(0, 1.1, 0), brass, false, null, 0.22)
	I._cyl(0.07, 0.5, sv + Vector3(0, 1.65, 0), brass, false)
	I._cyl(0.02, 0.15, sv + Vector3(0, 0.95, -0.3), brass, false).rotation.x = PI / 2.0
	for k in 3:
		I._ball(0.07, sv + Vector3(-0.45 + 0.12 * k, 0.86, 0.2), I._m(Color(0.12, 0.35, 0.7), 0.25))
	# o'choq va qozon (osh)
	var qz := Vector3(-w / 2.0 + 1.6, 0, d - 1.6)
	I._box(Vector3(1.6, 0.7, 1.6), qz + Vector3(0, 0.35, 0), I._m(Color(0.62, 0.3, 0.2), 0.9, 0.0, "brick", 1.0))
	I._cyl(0.65, 0.45, qz + Vector3(0, 0.92, 0), I._m(Color(0.12, 0.12, 0.13), 0.5, 0.5), true, null, 0.5)
	I._cyl(0.6, 0.04, qz + Vector3(0, 1.15, 0), I._m(Color(0.88, 0.62, 0.3), 0.8), false)
	I._light(Vector3(0, 3.7, d * 0.5), 1.0, 11.0, Color(1.0, 0.86, 0.66), true)
	I._npc(sv + Vector3(-1.2, 0, -0.4), PI, "M_Idle", "Choyxonachi")
	I._npc(qz + Vector3(0.9, 0, -0.9), PI * 0.75, "M_Work", "Oshpaz")
	I._spot(sv + Vector3(-1.2, 0, -1.4), 1.3, func(): return "E: Buyurtma: ko'k choy yoki osh", _order)

## Keksa erkak (oq soch, ko'pincha soqol va do'ppi): random_look ni keksa erkak chiqquncha qayta tashlaydi.
static func _elder(local: Vector3, yaw: float, anim: String, sd: int) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var lk: Array = Humanoid.random_look(rng)
	for k in 80:
		if int(lk[4].get("age", 0)) == 2 and not lk[4].get("female", false):
			break
		lk = Humanoid.random_look(rng)
	var p: Node3D = Humanoid.build(lk[0], lk[1], lk[2], lk[3], lk[4])
	I.room.add_child(p)
	p.position = local
	p.rotation.y = yaw
	Humanoid.play(p, anim if Humanoid.has_anim(p, anim) else "Idle")
	return p

## Shaxmat so'risi: xontaxtada katakli taxta va donalar, ikki tomonda o'yinchi (chordona). MR 1261
static func _chess(c: Vector3, sa: Dictionary, sb: Dictionary) -> void:
	var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
	for y in 8:
		for x in 8:
			img.set_pixel(x, y, Color(0.92, 0.84, 0.66) if (x + y) % 2 == 0 else Color(0.42, 0.26, 0.14))
	var bm := StandardMaterial3D.new()
	bm.albedo_texture = ImageTexture.create_from_image(img)
	bm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	bm.roughness = 0.6
	var top := c + Vector3(-0.05, 0.885, 0.0)
	I._box(Vector3(0.36, 0.02, 0.36), top, bm, false)
	var wp: Material = I._m(Color(0.95, 0.93, 0.86), 0.4)
	var bp: Material = I._m(Color(0.08, 0.07, 0.07), 0.4)
	var sq := 0.36 / 8.0
	for k in 16:
		# har tomonda 8 ta dona: o'yin o'rtasidagi holat (bir nechtasi oldinga surilgan)
		var side := -1.0 if k < 8 else 1.0
		var col := k % 8
		var row := 1 if (col * 3 + k) % 4 != 0 else 2 + (col % 2)
		var pz := side * (0.18 - sq * (float(row) + 0.5))
		var px := -0.18 + sq * (float(col) + 0.5)
		var tall := 0.035 if row > 1 or col % 3 != 0 else 0.05
		I._cyl(0.012, tall, top + Vector3(px, 0.01 + tall / 2.0, pz), wp if side < 0 else bp, false)
	for st in [sa, sb]:
		if st["free"]:
			_player(I._seat_guest(st, ["M_Sit"]))

## O'yinchi so'rida: dona suradi (ANI O_NardC chordona varianti), klip yo'q bo'lsa chordona qoladi.
static func _player(g: Node3D) -> void:
	if g and Humanoid.has_anim(g, "O_NardC"):
		Humanoid.play(g, "O_NardC")
		var ap: AnimationPlayer = g.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap:
			ap.seek(randf() * 6.0, true)   # ikki o'yinchi bir vaqtda qo'l uzatmasin

## Nard: ochilgan yog'och taxta, uchburchak kataklar, ikki rangli toshlar va zar; ikki o'yinchi.
static func _nard(c: Vector3, sa: Dictionary, sb: Dictionary) -> void:
	var img := Image.create(48, 32, false, Image.FORMAT_RGB8)
	img.fill(Color(0.72, 0.52, 0.3))
	for col in 12:
		var x0 := 1 + col * 4 if col < 6 else 3 + col * 4
		var cc := Color(0.45, 0.12, 0.08) if col % 2 == 0 else Color(0.95, 0.88, 0.7)
		var cb := Color(0.95, 0.88, 0.7) if col % 2 == 0 else Color(0.45, 0.12, 0.08)
		for yy in 13:
			var half := int(round(2.0 * (1.0 - float(yy) / 13.0)))
			for xx in range(2 - half, 2 + half):
				img.set_pixel(clampi(x0 + xx, 0, 47), 1 + yy, cc)
				img.set_pixel(clampi(x0 + xx, 0, 47), 30 - yy, cb)
	for yy in 32:
		img.set_pixel(23, yy, Color(0.3, 0.18, 0.1))
		img.set_pixel(24, yy, Color(0.3, 0.18, 0.1))
	var bm := StandardMaterial3D.new()
	bm.albedo_texture = ImageTexture.create_from_image(img)
	bm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	bm.roughness = 0.55
	var top := c + Vector3(-0.05, 0.885, 0.0)
	# taxta o'yinchilar orasida: uzun tomoni ular yo'nalishiga ko'ndalang
	I._box(Vector3(0.48, 0.03, 0.32), top, bm, false).rotation.y = PI / 2.0
	var wood: Material = I._m(Color(0.42, 0.25, 0.13), 0.5)
	I._box(Vector3(0.02, 0.05, 0.5), top + Vector3(0.17, 0.01, 0), wood, false)
	I._box(Vector3(0.02, 0.05, 0.5), top + Vector3(-0.17, 0.01, 0), wood, false)
	var wp: Material = I._m(Color(0.95, 0.93, 0.86), 0.4)
	var bp: Material = I._m(Color(0.12, 0.07, 0.05), 0.4)
	for k in 18:
		var side := -1.0 if k < 9 else 1.0
		var px := side * (0.11 - float(k % 3) * 0.028)
		var pz := -0.21 + float(k % 9 / 3) * 0.04 + (0.3 if k % 2 == 0 else 0.0)
		I._cyl(0.016, 0.01, top + Vector3(px, 0.02, pz), wp if side < 0 else bp, false)
	for k in 2:
		I._box(Vector3(0.016, 0.016, 0.016), top + Vector3(-0.02 + float(k) * 0.035, 0.024, 0.02 * k), wp, false).rotation.y = 0.5 * k
	for st in [sa, sb]:
		if st["free"]:
			_player(I._seat_guest(st, ["M_Sit"]))

## So'rida yonboshlab dam olgan mehmon (ANI O_Yonbosh): chap tirsagi ostida yostiq.
static func _recline(st: Dictionary) -> void:
	if not st["free"]:
		return
	var g: Node3D = I._seat_guest(st, ["M_Sit"])
	if g == null or not Humanoid.has_anim(g, "O_Yonbosh"):
		return
	Humanoid.play(g, "O_Yonbosh")
	var yw: float = float(st["yaw"])
	var left := Vector3(cos(yw), 0, -sin(yw))
	var lp: Vector3 = st["p"] - I.origin + left * 0.42
	var cush: MeshInstance3D = I._box(Vector3(0.45, 0.13, 0.3), Vector3(lp.x, 0.505 + 0.065, lp.z), I._m(Color(0.62, 0.12, 0.14), 0.9), false)
	cush.rotation.y = yw

## Mehmon so'ri chetida poyabzalini yechadi (O_PoyabzalYech), keyin chordona qurib o'tiradi; pastda tuflilar qoladi.
static func _shoe_guest(c: Vector3, cands: Array) -> void:
	var st = null
	for s in cands:
		if s["free"]:
			st = s
			break
	if st == null:
		return
	st["free"] = false
	var edge := c + Vector3(0.6, 0, -1.25)
	var g: Node3D = I._npc(edge, PI, "O_PoyabzalYech")
	var id: String = I.inside
	await I._wait(3.5)
	if I.inside != id or not is_instance_valid(g):
		return
	g.position = (st["p"] as Vector3) - I.origin
	g.rotation.y = st["yaw"]
	I._suri_anim(g, "M_Sit")
	var sh: Material = I._m(Color(0.12, 0.1, 0.09), 0.5)
	for sx in [-0.09, 0.09]:
		I._box(Vector3(0.1, 0.08, 0.27), edge + Vector3(sx, 0.04, -0.05), sh, false)

static func _order() -> void:
	if I.main.story == null or I.main.story.dialog_open:
		return
	I.main.story.ask([["Choyxonachi", "Nima olib kelay? Ko'k choy non bilan, yoki bugungi osh?"]], "Ko'k choy + non (8 000)", "Osh (32 000)", func(i: int):
		var pr := I.main.econ.price(32000 if i == 1 else 8000) as int
		var st = I.main.state
		if st.money < pr:
			I.main.hud.toast("Pul yetmaydi", Color(1, 0.5, 0.35))
			return
		st.add_money(-pr, "Guzar choyxonasi")
		if I.main.snd != null:
			I.main.snd.play("coins", -6.0)
		var ch: Node3D = I.npcs.get("Choyxonachi")
		# choyxonachi laganda olib keladi: eng yaqin bo'sh so'ri tomon yuradi, keyin o'tirib yeyiladi
		var best = null
		var bd := INF
		var fp: Vector3 = I.main.foot.position
		for s in I.seats:
			if s["free"] and String(s.get("kind", "")) == "suri":
				var dd: float = fp.distance_to(s["p"])
				if dd < bd:
					bd = dd
					best = s
		if ch != null and best != null:
			Humanoid.prop(ch, "plate", true)
			I._walk(ch, (best["table"] as Vector3) - I.origin + Vector3(0, -0.78, -0.6), func():
				Humanoid.prop(ch, "", false)
				I.main.hud.overhear("Choyxonachi", "Osh bo'lsin! So'riga o'tiring." if i == 1 else "Choy issiq, ehtiyot bo'ling!"))
		st.hunger = minf(100.0, float(st.hunger) + (55.0 if i == 1 else 12.0))
		st.energy = minf(100.0, float(st.energy) + (8.0 if i == 1 else 12.0))
		I.main.hud.toast("So'riga o'tirib dam oling" if best != null else "Rahmat!", UI.GOLD))
