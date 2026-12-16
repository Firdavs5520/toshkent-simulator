extends RefCounted
## Mashina xizmati joylari (master 1080-1083, 1099, 1100): haqiqiy OSM joylarida (car_repair -> "tuning", car_wash -> "moyka").
##  - "tuning": avtoservis. Ko'targichda o'yinchining o'z mashinasi, usta diagnostika qiladi, narx aytadi, ta'mirlaydi
##    (vaqt o'tadi, "tayyor" SMS), ko'targich ko'tarilganda mashina osti ko'rinadi. Burchakda vulkanizatsiya:
##    shina yamash, balans, yozgi/qishki shina almashtirish. Peshtaxtada tuning va moy katalogi.
##  - "moyka": avtomoyka. Kassada to'lanadi, ishchi ko'pik sepadi, suv bilan yuvadi, mashina yaltiraydi.
## Ikkalasida ham mashina eshik oldida bo'lishi kerak (o'yinchi o'z mashinasida kelgan).
## Interiors.gd yordamchilari (_box, _cyl, _m, _spot, _npc, _say) bilan quriladi (ShayxRooms kabi).
const CarFactory = preload("res://scripts/car_factory.gd")
const CarInspect = preload("res://scripts/car_inspect.gd")

static var I
static var _car: Node3D          # ko'targich yoki moyka joyidagi mashina nusxasi
static var _lift: Node3D         # ko'targich yelkalari (mashina bilan ko'tariladi)
static var _busy := false
static var _fx: Array = []       # moyka: ko'pik va suv zarrachalari

const TYRE_SET := {"yozgi": 1400000, "qishki": 1600000}
const PATCH := 40000
const BALANCE := 60000
const LAMP := 180000
const DENT := 120000      # bitta botiqni tekislash va bo'yash
const GLASS := 650000     # old oyna almashtirish

static func has(id: String) -> bool:
	return id in ["tuning", "moyka", "texkorik"]

## Texko'rik markazi uchun OSM car_repair / car_parts / tyres joylaridan servisdan boshqa, uyga eng yaqin bittasi.
static func seed_pois(city) -> void:
	if not "real_pois" in city or city.real_pois.has("texkorik") or not city.real_pois.has("home") or city.graph == null:
		return
	var home: Vector2 = city.real_pois["home"]
	var avoid: Vector2 = city.real_pois.get("tuning", Vector2(1e9, 1e9))
	var best := Vector2.ZERO
	var bd := INF
	for pz in city.doc.get("pois", []):
		if not pz["kind"] in ["car_repair", "car_parts", "tyres"]:
			continue
		var p := Vector2(pz["p"][0], pz["p"][1])
		if p.distance_to(avoid) < 150.0 or (city.shx_only and not city.play_rect.grow(-60.0).has_point(p)):
			continue
		if p.distance_to(home) < bd:
			bd = p.distance_to(home)
			best = p
	if bd < INF:
		city.real_pois["texkorik"] = city.graph.nearest_road(best, 200.0, 1).get("point", best)
		if "poi_nodes" in city:
			city.poi_nodes["texkorik"] = Vector3(city.real_pois["texkorik"].x, 0, city.real_pois["texkorik"].y)

static func build(it, id: String, w: float, d: float) -> void:
	I = it
	_busy = false
	_fx.clear()
	match id:
		"tuning":
			_servis(w, d)
		"moyka":
			_moyka(w, d)
		"texkorik":
			_car_copy(CarInspect.build(I, w, d), PI)

static func on_enter(it, id: String) -> void:
	I = it
	if not car_here():
		I._say({"tuning": "Usta", "moyka": "Moykachi"}.get(id, "Qabulchi"), "Assalomu alaykum! Mashinangiz qani? Darvoza oldiga olib keling, keyin ko'ramiz."
			+ (" Sug'urta stoli esa o'ng tomonda." if id == "texkorik" else ""))
		return
	match id:
		"tuning":
			I._say("Usta Bahrom", "Keling, aka! Mashinani ko'targichga qo'ydik. Nima bezovta qilyapti?")
		"moyka":
			I._say("Moykachi", "Assalomu alaykum! Kassada to'lang, hozir yarqiratib beramiz.")
		"texkorik":
			I._say("Qabulchi", "Assalomu alaykum! Texko'rik shu yerda, qabulda yoziling. Sug'urta: o'ng tomondagi stol.")

## O'yinchining o'z mashinasi eshik oldida (35 m ichida) turibdimi.
static func car_here() -> bool:
	var m = I.main
	if m.temp_vehicle or m.car == null:
		return false
	return m.car.global_position.distance_to(I.ret_pos) < 35.0

## Ichkaridagi mashina nusxasi: o'yinchi mashinasining o'zi (rangi, tuningi bilan).
static func _car_copy(pos: Vector3, yaw: float) -> void:
	var st = I.main.state
	_car = null
	if not car_here():
		return
	_car = CarFactory.build(CarFactory.SPECS[st.car], false, "", st.tune(st.car))
	_car.position = pos
	_car.rotation.y = yaw
	I.room.add_child(_car)

# ---------------- Avtoservis ----------------

static func _servis(w: float, d: float) -> void:
	I._shell(w, d, Color(0.82, 0.84, 0.86), Color(0.22, 0.32, 0.45), "", Color(0.46, 0.47, 0.48), 1.6, Color(0.95, 0.98, 1.0))
	I._sign("AVTOSERVIS · VULKANIZATSIYA", Vector3(0, 3.7, d - 0.12), 64, Color(0.12, 0.25, 0.45))
	var steel: Material = I._m(Color(0.55, 0.57, 0.6), 0.4, 0.7)
	var red: Material = I._m(Color(0.75, 0.12, 0.1), 0.5, 0.2)
	var dark: Material = I._m(Color(0.12, 0.12, 0.13), 0.7)
	var oil: Material = I._m(Color(0.08, 0.08, 0.07, 0.55), 0.2)
	# ko'targich: ikki ustun, to'rtta yelka; mashina o'rtada
	var lc := Vector3(-1.2, 0, d * 0.55)
	for sx in [-1.0, 1.0]:
		I._box(Vector3(0.32, 3.4, 0.32), lc + Vector3(sx * 1.55, 1.7, 0), red)
		I._box(Vector3(0.5, 0.06, 0.5), lc + Vector3(sx * 1.55, 0.03, 0), steel, false)
	_lift = Node3D.new()
	_lift.position = lc
	I.room.add_child(_lift)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var arm: MeshInstance3D = I._box(Vector3(1.0, 0.07, 0.14), Vector3(sx * 1.0, 0.12, sz * 0.75), steel, false, _lift)
			arm.rotation.y = sz * 0.35 * sx
	_car_copy(lc + Vector3(0, 0.0, 0), PI)
	if _car != null:
		_car.reparent(_lift)
		_car.position = Vector3(0, 0.0, 0)
	# ko'targich atrofida sariq xavfsizlik chizig'i
	var yel: Material = I._m(Color(0.95, 0.78, 0.1), 0.6)
	for sz in [-1.0, 1.0]:
		I._box(Vector3(4.2, 0.008, 0.1), lc + Vector3(0, 0.004, sz * 2.9), yel, false)
	for sx in [-1.0, 1.0]:
		I._box(Vector3(0.1, 0.008, 5.8), lc + Vector3(sx * 2.1, 0.004, 0), yel, false)
	# devordagi shina tokchasi
	for k in 6:
		var t: MeshInstance3D = I._cyl(0.32, 0.2, Vector3(w / 2.0 - 0.25, 0.75 + (k / 3) * 0.75, d * 0.35 + (k % 3) * 0.7), dark, false)
		t.rotation.z = PI / 2.0
	I._box(Vector3(0.3, 0.05, 2.3), Vector3(w / 2.0 - 0.25, 0.42, d * 0.35 + 0.7), steel, false)
	I._box(Vector3(0.3, 0.05, 2.3), Vector3(w / 2.0 - 0.25, 1.17, d * 0.35 + 0.7), steel, false)
	# moy dog'i, moy bochkasi, asbob taxtasi, ish stoli
	I._box(Vector3(1.4, 0.005, 0.9), lc + Vector3(0.3, 0.003, -0.6), oil, false)
	for k in 2:
		I._cyl(0.3, 0.9, Vector3(w / 2.0 - 0.6, 0.45, 2.0 + k * 0.7), I._m(Color(0.1, 0.32, 0.6), 0.5, 0.3), true)
	var board: Material = I._m(Color(0.35, 0.36, 0.34), 0.8)
	I._box(Vector3(0.06, 1.2, 3.0), Vector3(-w / 2.0 + 0.05, 1.9, d * 0.55), board, false)
	for k in 9:
		I._box(Vector3(0.05, 0.28, 0.05), Vector3(-w / 2.0 + 0.11, 1.7 + (k % 3) * 0.3, d * 0.55 - 1.1 + k * 0.27), steel, false)
	I._box(Vector3(0.8, 0.9, 2.4), Vector3(-w / 2.0 + 0.5, 0.45, d * 0.55 + 2.4), I._m(Color(0.32, 0.34, 0.36), 0.6, 0.4))
	# vulkanizatsiya burchagi: shina taxlami, balans dastgohi, kompressor
	var vc := Vector3(w / 2.0 - 1.8, 0, d - 2.6)
	for k in 5:
		I._cyl(0.33, 0.21, Vector3(vc.x + 0.9, 0.11 + k * 0.22, vc.z + 1.2), dark, k == 0)
	I._box(Vector3(0.8, 1.0, 0.7), vc + Vector3(0, 0.5, 0), I._m(Color(0.9, 0.55, 0.1), 0.5, 0.2))
	I._cyl(0.3, 0.06, vc + Vector3(0, 1.1, -0.36), steel, false).rotation.x = PI / 2.0
	I._cyl(0.25, 0.7, vc + Vector3(-1.0, 0.35, 0.2), red, true)
	I._sign("SHINA · BALANS · YAMASH", vc + Vector3(0, 2.4, 1.85), 40, Color(0.1, 0.1, 0.1))
	# qabul peshtaxtasi (eshik yonida)
	I._box(Vector3(2.6, 1.0, 0.7), Vector3(w / 2.0 - 2.0, 0.5, 2.8), I._m(Color(0.4, 0.3, 0.2), 0.6, 0.0, "wood", 1.4))
	for k in 3:
		I._light(Vector3(-1.5 + k * 1.5, 3.9, d * 0.5), 0.8, 9.0, Color(0.92, 0.97, 1.0), k == 1)
	I._npc(lc + Vector3(1.9, 0, -1.2), -PI * 0.5, "M_Work", "Usta Bahrom")
	I._npc(vc + Vector3(-0.2, 0, -0.9), 0.0, "M_Work", "Vulkanizatsiyachi")
	I._npc(Vector3(w / 2.0 - 2.0, 0, 3.4), PI, "M_Idle", "Qabulchi")
	I._spot(lc + Vector3(1.9, 0, -2.2), 1.5, func(): return "E: Ustaga ko'rsatish (diagnostika)", _diagnose)
	I._spot(vc + Vector3(-0.2, 0, -1.9), 1.4, func(): return "E: Vulkanizatsiya: shina", _tyres)
	I._spot(Vector3(w / 2.0 - 2.0, 0, 2.1), 1.3, func(): return "E: Katalog: tuning va moy almashtirish", _catalog)

## Ko'targich mashinani ko'taradi (ostini ko'rish) yoki tushiradi.
static func _raise(up: bool) -> void:
	if _lift == null or not is_instance_valid(_lift):
		return
	var tw := _lift.create_tween()
	tw.tween_property(_lift, "position:y", 1.6 if up else 0.0, 2.2).set_trans(Tween.TRANS_SINE)
	if I.main.snd != null:
		I.main.snd.play("door_open", -14.0)

## Ta'mir narxi: kuzov holati, singan chiroqlar (menus._tuning bilan bir xil hisob).
static func repair_price() -> int:
	var st = I.main.state
	var hp: float = float(st.health.get(st.car, 100.0))
	var pd: Dictionary = st.parts.get(st.car, {})
	return int((100.0 - hp) * 6000) + (int(pd.get("hl", 0)) + int(pd.get("tl", 0))) * int(I.main.econ.price(LAMP)) \
		+ pd.get("dents", []).size() * int(I.main.econ.price(DENT)) + (int(I.main.econ.price(GLASS)) if pd.has("crack") else 0)

static func _diagnose() -> void:
	if _busy or I.main.story == null or I.main.story.dialog_open:
		return
	if not car_here():
		I._say("Usta Bahrom", "Mashinasiz nimani ko'ray, aka? Olib keling.")
		return
	_busy = true
	_raise(true)
	I._say("Usta Bahrom", "Qani, ko'taraylik-chi... Ostiga qarayman.")
	await I.get_tree().create_timer(2.6).timeout
	_busy = false
	var st = I.main.state
	var hp: float = float(st.health.get(st.car, 100.0))
	var pd: Dictionary = st.parts.get(st.car, {})
	var bits: Array = []
	if hp < 99.5:
		bits.append("kuzov va yurish qismi %d%%" % int(hp))
	if int(pd.get("hl", 0)) > 0:
		bits.append("%d ta fara singan" % int(pd["hl"]))
	if int(pd.get("tl", 0)) > 0:
		bits.append("%d ta orqa chiroq singan" % int(pd["tl"]))
	if pd.get("dents", []).size() > 0:
		bits.append("%d joyda kuzov ezilgan" % pd["dents"].size())
	if pd.has("crack"):
		bits.append("old oyna yorilgan, almashtiramiz")
	var oil: float = float(st.oil.get(st.car, 0.0))
	if oil > float(I.main.econ.OIL_KM) * 0.8:
		bits.append("moy almashtirish vaqti keldi (katalogda)")
	var price := repair_price()
	if price <= 0:
		I._say("Usta Bahrom", "Hammasi joyida, aka! Podveska, tormoz zo'r. Moyni vaqtida almashtirsangiz bas." if bits.is_empty() else "Kuzov joyida. " + ", ".join(bits) + ".")
		_raise(false)
		return
	I.main.story.ask([["Usta Bahrom", "Ko'rdim: " + ", ".join(bits) + "."],
		["Usta Bahrom", "Hammasini tuzataman: %s so'm, bir yarim soat. Qilaymi?" % I.UI.fmt(price)
			+ (" KASKO bor: sug'urta 80%% ini to'laydi, sizdan %s." % I.UI.fmt(CarInspect.player_share(I.main.state, price, false)) if CarInspect.valid(I.main.state, "kasko") else "")]],
		"Yo'q, keyin", "Ha, tuzating", func(i: int):
			if i == 1:
				_repair(price)
			else:
				_raise(false)
				I.main.hud.overhear("Usta Bahrom", "Mayli, ko'p kechiktirmang."))

static func _repair(price: int) -> void:
	var st = I.main.state
	if int(st.money) < CarInspect.player_share(st, price, false):
		I.main.hud.toast("Pul yetmaydi: %s so'm" % I.UI.fmt(CarInspect.player_share(st, price, false)), Color(1, 0.5, 0.35))
		_raise(false)
		return
	price = CarInspect.player_share(st, price)
	st.add_money(-price, "Avtoservis: ta'mir")
	_busy = true
	I._say("Usta Bahrom", "Choy iching, kutish joyi bor. Tayyor bo'lsa SMS keladi.")
	await I.get_tree().create_timer(1.5).timeout
	# vaqt o'tadi: bir yarim soat (qorong'ilashib-yorishib)
	if I.main.cinema != null:
		await I.main.cinema.fade_to(1.0, 0.4).finished
	st.hour = float(st.hour) + 1.5
	if float(st.hour) >= 24.0:
		st.hour = float(st.hour) - 24.0
		st.day = int(st.day) + 1
	I.main._update_env(true)
	st.health[st.car] = 100.0
	st.parts.erase(st.car)
	if I.main.car != null:
		I.main.car.refresh_damage()
	if I.main.cinema != null:
		I.main.cinema.fade_to(0.0, 0.5)
	_raise(false)
	st.message("Usta Bahrom", "Aka, mashinangiz tayyor! Kuzov tekislandi, chiroqlar yangi. Kelib oling. Chek: %s so'm." % I.UI.fmt(price))
	I.main.hud.toast("Mashina ta'mirlandi", I.UI.NEON)
	_busy = false

static func _tyres() -> void:
	if _busy or I.main.story == null or I.main.story.dialog_open:
		return
	if not car_here():
		I._say("Vulkanizatsiyachi", "G'ildirakni qayoqdan olay? Mashinani olib keling.")
		return
	var st = I.main.state
	if bool(st.flat):
		var pp := int(I.main.econ.price(PATCH))
		I.main.story.ask([["Vulkanizatsiyachi", "Mix kiribdi! Yamab, havosini to'g'rilab beraman: %s so'm." % I.UI.fmt(pp)]],
			"Keyin", "Yamang", func(i: int):
				if i == 1 and _pay(pp, "Vulkanizatsiya: yamash"):
					st.flat = false
					I.main.hud.overhear("Vulkanizatsiyachi", "Tayyor! Endi bemalol haydang."))
		return
	var cur := String(st.tyres.get(st.car, "yozgi"))
	var other := "qishki" if cur != "qishki" else "yozgi"
	var sp := int(I.main.econ.price(TYRE_SET[other]))
	I.main.story.ask([["Vulkanizatsiyachi", "Hozir %s shina. %s komplekti bor, to'rttasi balans bilan %s so'm. Yoki faqat balans: %s." % [cur, other.capitalize(), I.UI.fmt(sp), I.UI.fmt(int(I.main.econ.price(BALANCE)))]]],
		"Faqat balans", "%s shina qo'ying" % other.capitalize(), func(i: int):
			if i == 1:
				if _pay(sp, "Vulkanizatsiya: %s shina" % other):
					st.tyres[st.car] = other
					if I.main.car != null:
						I.main.car.tyre = other
					I.main.hud.overhear("Vulkanizatsiyachi", "Bo'ldi! %s" % ("Qorda ham ushlaydi." if other == "qishki" else "Yozga tayyor."))
			elif _pay(int(I.main.econ.price(BALANCE)), "Vulkanizatsiya: balans"):
				I.main.hud.overhear("Vulkanizatsiyachi", "Balans qildim, rul endi titramaydi."))

static func _catalog() -> void:
	if _busy:
		return
	if I.main.menus != null:
		I.main.menus.open_shop("tuning")

static func _pay(sum: int, why: String) -> bool:
	var st = I.main.state
	if int(st.money) < sum:
		I.main.hud.toast("Pul yetmaydi: %s so'm" % I.UI.fmt(sum), Color(1, 0.5, 0.35))
		return false
	st.add_money(-sum, why)
	if I.main.snd != null:
		I.main.snd.play("coins", -6.0)
	return true

# ---------------- Avtomoyka ----------------

static func _moyka(w: float, d: float) -> void:
	I._shell(w, d, Color(0.86, 0.92, 0.95), Color(0.1, 0.45, 0.7), "white", Color(0.8, 0.85, 0.88), 0.8, Color(0.92, 0.97, 1.0))
	I._sign("AVTOMOYKA \"TOZA\"", Vector3(0, 3.7, d - 0.12), 70, Color(0.05, 0.35, 0.6))
	# yuvish joyi: o'rtada novli pol, ikki chetida devor bo'ylab shlang va ko'pik bochkasi
	var bay := Vector3(0, 0, d * 0.58)
	I._box(Vector3(0.4, 0.01, 4.6), bay + Vector3(0, 0.005, 0), I._m(Color(0.25, 0.27, 0.29), 0.6, 0.5), false)
	_car_copy(bay, PI)
	for sx in [-1.0, 1.0]:
		I._cyl(0.25, 0.9, Vector3(sx * (w / 2.0 - 0.5), 0.45, bay.z - 1.8), I._m(Color(0.9, 0.2, 0.25) if sx < 0 else Color(0.2, 0.45, 0.9), 0.4, 0.2), true)
		I._cyl(0.12, 0.08, Vector3(sx * (w / 2.0 - 0.15), 1.4, bay.z - 1.8), I._m(Color(0.12, 0.12, 0.13), 0.6), false).rotation.z = PI / 2.0
	# nov panjarasi, ho'l pol dog'lari, shlang o'rami
	for k in 6:
		I._box(Vector3(0.36, 0.012, 0.06), bay + Vector3(0, 0.012, -2.2 + k * 0.85), I._m(Color(0.15, 0.15, 0.16), 0.4, 0.8), false)
	var wet: Material = I._m(Color(0.55, 0.62, 0.68, 0.35), 0.05)
	for p in [Vector3(-1.3, 0, -1.0), Vector3(1.2, 0, 0.8), Vector3(-0.8, 0, 2.6), Vector3(1.6, 0, -2.4)]:
		I._cyl(0.7, 0.004, bay + p + Vector3(0, 0.004, 0), wet, false)
	for k in 4:
		var hs: MeshInstance3D = I._cyl(0.32 - k * 0.04, 0.04, Vector3(w / 2.0 - 0.18, 1.2, bay.z + 1.2), I._m(Color(0.95, 0.75, 0.1), 0.6), false)
		hs.rotation.z = PI / 2.0
	# narx taxtasi va kassa
	I._sign("YUVISH  %s\nPOLIROVKA BILAN  %s" % [I.UI.fmt(int(I.main.econ.price(I.main.acts.WASH_PRICE))), I.UI.fmt(int(I.main.econ.price(I.main.acts.WAX_PRICE)))],
		Vector3(-w / 2.0 + 2.2, 2.5, d - 0.12), 34, Color(0.05, 0.2, 0.4), PI, false)
	I._box(Vector3(1.6, 1.0, 0.6), Vector3(-w / 2.0 + 1.4, 0.5, 2.4), I._m(Color(0.2, 0.45, 0.7), 0.5))
	for k in 2:
		I._light(Vector3(0, 3.9, d * 0.35 + k * d * 0.35), 0.9, 9.0, Color(0.92, 0.97, 1.0), k == 0)
	I._npc(Vector3(-w / 2.0 + 1.4, 0, 3.0), PI, "M_Idle", "Kassir")
	I._npc(bay + Vector3(1.9, 0, -1.4), -PI * 0.5, "M_Work", "Moykachi")
	for kind in ["foam", "water"]:
		_fx.append(_spray(bay + Vector3(0, 1.8, 0), kind))
	I._spot(Vector3(-w / 2.0 + 1.4, 0, 1.6), 1.3, func(): return "E: Kassa: yuvish yoki polirovka", _wash)

## Ko'pik (oq, sekin) yoki suv (ko'kish, tez) purkagich zarrachalari.
static func _spray(at: Vector3, kind: String) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(1.0, 0.2, 2.3)
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 25.0
	pm.gravity = Vector3(0, -9.8 if kind == "water" else -1.5, 0)
	pm.initial_velocity_min = 1.0 if kind == "water" else 0.2
	pm.initial_velocity_max = 3.0 if kind == "water" else 0.6
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.06, 0.18) if kind == "water" else Vector2(0.22, 0.22)
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.75, 0.88, 1.0, 0.45) if kind == "water" else Color(1, 1, 1, 0.85)
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	if kind == "foam":
		# yumaloq yumshoq ko'pik pufagi (kvadrat emas)
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(0.5, 0.0)
		gt.width = 64
		gt.height = 64
		mt.albedo_texture = gt
	q.material = mt
	p.draw_pass_1 = q
	p.amount = 260 if kind == "water" else 180
	p.lifetime = 0.8 if kind == "water" else 2.2
	p.position = at
	p.emitting = false
	I.room.add_child(p)
	return p

static func _wash() -> void:
	if _busy or I.main.story == null or I.main.story.dialog_open:
		return
	if not car_here():
		I._say("Kassir", "Mashina qani, aka? Avval olib keling.")
		return
	var acts = I.main.acts
	I.main.story.ask([["Kassir", "Iflosligi %d%%. Oddiy yuvishmi yoki polirovka bilan (uzoq yaltiraydi)?" % int(acts.dirt() * 100.0)]],
		"Yuvish %s" % I.UI.fmt(int(I.main.econ.price(acts.WASH_PRICE))), "Polirovka bilan %s" % I.UI.fmt(int(I.main.econ.price(acts.WAX_PRICE))), func(i: int):
			if acts.wash(i == 1):
				_wash_show(i == 1))

## To'langandan keyin: ko'pik 4 s, suv 3 s, keyin yaltiroq (1082, 1099).
static func _wash_show(wax: bool) -> void:
	_busy = true
	I._say("Moykachi", "Hozir, aka! Avval ko'pik, keyin suv.")
	if _fx.size() == 2:
		(_fx[0] as GPUParticles3D).emitting = true
		await I.get_tree().create_timer(4.0).timeout
		(_fx[0] as GPUParticles3D).emitting = false
		(_fx[1] as GPUParticles3D).emitting = true
		await I.get_tree().create_timer(3.0).timeout
		(_fx[1] as GPUParticles3D).emitting = false
	if _car != null and is_instance_valid(_car):
		CarPlacesShine.shine(_car, wax)
	I.main.hud.toast("Mashina yarqirab ketdi!" if not wax else "Yuvildi va polirovka qilindi!", I.UI.NEON)
	I.main.hud.overhear("Moykachi", "Tayyor! Ko'zgudek bo'ldi.")
	_busy = false

## Yuvilgan mashina nusxasini yaltiratadi (bo'yoq materiallari).
class CarPlacesShine:
	static func shine(n: Node, wax: bool) -> void:
		var stack: Array = [n]
		while not stack.is_empty():
			var c: Node = stack.pop_back()
			stack.append_array(c.get_children())
			if c is MeshInstance3D:
				var mt := (c as MeshInstance3D).material_override as StandardMaterial3D
				if mt != null and mt.metallic_specular >= 0.0 and mt.clearcoat_enabled:
					mt = mt.duplicate()
					mt.clearcoat = 1.0
					mt.clearcoat_roughness = 0.02 if wax else 0.06
					mt.roughness = minf(mt.roughness, 0.15)
					(c as MeshInstance3D).material_override = mt


## Ko'chadagi kirish: oddiy eshik o'rniga garaj darvozasi (yarim ko'tarilgan jalyuzi, ichi yoritilgan),
## yonida odam eshigi, peshlavha. Servisda shina taxlami, moykada ho'l asfalt va shlang.
static func build_entrance(it, id: String, root: Node3D, night: bool) -> void:
	I = it
	var blue := id == "moyka"
	var col: Color = {"moyka": Color(0.08, 0.32, 0.62), "texkorik": Color(0.08, 0.38, 0.3)}.get(id, Color(0.72, 0.16, 0.1))
	var conc: Material = I._m(Color(0.7, 0.68, 0.64), 0.9)
	var dark: Material = I._m(Color(0.16, 0.17, 0.19), 0.4, 0.7)
	# beton ramka va ustun qirralari
	I._box(Vector3(6.2, 4.0, 0.14), Vector3(0, 2.0, 0.07), conc, false, root)
	# darvoza teshigi: ichi yorug' (issiq chiroq), polda moy dog'i
	# ichkari: soyali chuqurlik taassuroti (pastga qorayadigan devor, yuqorida chiroq chizig'i, ichidagi jihozlar silueti)
	I._box(Vector3(4.2, 2.9, 0.03), Vector3(-0.5, 1.45, 0.16), I._m(Color(0.3, 0.29, 0.28), 0.8, 0.0, "", 1.0, 0.25 if night else 0.05), false, root)
	I._box(Vector3(4.2, 1.0, 0.01), Vector3(-0.5, 0.5, 0.18), I._m(Color(0.12, 0.12, 0.13), 0.9), false, root)
	I._box(Vector3(2.6, 0.06, 0.01), Vector3(-0.5, 2.55, 0.18), I._m(Color(1.0, 0.95, 0.85), 0.5, 0.0, "", 1.0, 2.5), false, root)
	if id == "moyka":
		I._box(Vector3(4.2, 0.35, 0.01), Vector3(-0.5, 1.3, 0.185), I._m(Color(0.08, 0.32, 0.62), 0.4), false, root)
		I._box(Vector3(0.04, 1.6, 0.02), Vector3(0.6, 1.6, 0.19), I._m(Color(0.1, 0.1, 0.1), 0.6), false, root)
	else:
		for px in [-1.9, 0.9]:
			I._box(Vector3(0.22, 2.2, 0.02), Vector3(px, 1.1, 0.19), I._m(Color(0.6, 0.12, 0.08), 0.5, 0.3), false, root)
		I._box(Vector3(2.6, 0.12, 0.02), Vector3(-0.5, 1.35, 0.19), I._m(Color(0.25, 0.25, 0.27), 0.5, 0.6), false, root)
	I._box(Vector3(4.2, 0.02, 0.6), Vector3(-0.5, 0.02, 0.45), I._m(Color(0.25, 0.25, 0.27), 0.9), false, root)
	# ko'tarilgan jalyuzi: yuqoridagi g'altak qutisi + pastga tushgan 6 ta tunuka plastinka
	I._box(Vector3(4.5, 0.42, 0.42), Vector3(-0.5, 3.12, 0.3), dark, false, root)
	var slat: Material = I._m(Color(0.74, 0.75, 0.76), 0.4, 0.8)
	for k in 6:
		I._box(Vector3(4.2, 0.1, 0.05), Vector3(-0.5, 2.85 - k * 0.105, 0.2), slat, false, root)
	# yon ustunlar: sariq-qora xavf chiziqlari
	for sx in [-2.68, 1.68]:
		for k in 7:
			I._box(Vector3(0.18, 0.2, 0.06), Vector3(sx, 0.1 + k * 0.4, 0.2), I._m(Color(0.95, 0.75, 0.1) if k % 2 == 0 else Color(0.08, 0.08, 0.08), 0.6), false, root)
	# o'ngda odam eshigi (temir, tutqichli)
	I._box(Vector3(0.95, 2.1, 0.05), Vector3(2.45, 1.05, 0.17), I._m(col.darkened(0.25), 0.5, 0.5), false, root)
	I._box(Vector3(0.14, 0.03, 0.05), Vector3(2.12, 1.0, 0.22), I._m(Color(0.85, 0.85, 0.86), 0.25, 0.9), false, root)
	# peshlavha (ichidan yoritilgan)
	I._box(Vector3(6.0, 0.8, 0.2), Vector3(0, 3.65, 0.22), I._m(col, 0.4, 0.2, "", 1.0, 0.7 if night else 0.15), false, root)
	var t: String = {"moyka": "AVTOMOYKA \"TOZA\"", "texkorik": "TEXNIK KO'RIK · SUG'URTA"}.get(id, "AVTOSERVIS · VULKANIZATSIYA")
	var lb = I._sign(t, Vector3(0, 3.65, 0.33), 64, Color.WHITE, 0.0, true, root)
	lb.outline_size = 0
	# ish vaqti
	var hh: Array = I.ROOMS[id]["h"]
	I._box(Vector3(0.6, 0.36, 0.03), Vector3(2.45, 2.35, 0.15), I._m(Color(0.95, 0.95, 0.93), 0.5), false, root)
	I._sign("%02d:00 – %02d:00" % [int(hh[0]), int(hh[1])], Vector3(2.45, 2.35, 0.17), 14, Color(0.15, 0.15, 0.18), 0.0, false, root)
	var ol := OmniLight3D.new()
	ol.position = Vector3(-0.5, 2.4, 1.0)
	ol.light_energy = 1.8 if night else 0.4
	ol.omni_range = 7.0
	ol.light_color = Color(1.0, 0.88, 0.7)
	root.add_child(ol)
	if blue:
		# ho'l asfalt dog'i va o'ralgan shlang
		I._box(Vector3(5.0, 0.01, 3.0), Vector3(-0.5, 0.012, 1.6), I._m(Color(0.12, 0.13, 0.15), 0.08, 0.2), false, root)
		var reel = I._cyl(0.35, 0.12, Vector3(3.3, 1.1, 0.22), I._m(Color(0.1, 0.35, 0.15), 0.6), false, root, 0.35)
		reel.rotation.x = PI / 2.0   # devorga osilgan shlang g'altagi
	elif id == "texkorik":
		# navbat taxtasi va "sug'urta" yorlig'i, kirish oldida to'xtash chizig'i
		I._box(Vector3(1.0, 0.8, 0.03), Vector3(-3.5, 1.5, 0.15), I._m(Color(0.96, 0.96, 0.94), 0.5), false, root)
		I._sign("TEXKO'RIK\nOSAGO · KASKO\nNAVBATSIZ", Vector3(-3.5, 1.5, 0.17), 16, Color(0.08, 0.3, 0.24), 0.0, true, root)
		I._box(Vector3(4.0, 0.012, 0.15), Vector3(-0.5, 0.012, 3.2), I._m(Color(0.95, 0.95, 0.95), 0.6), false, root)
	else:
		# shina taxlami va moy bochkasi
		var rub: Material = I._m(Color(0.07, 0.07, 0.08), 0.9)
		for k in 4:
			I._cyl(0.33, 0.22, Vector3(-3.4, 0.11 + k * 0.23, 0.6), rub, false, root, 0.33)
		I._cyl(0.3, 0.9, Vector3(3.3, 0.45, 0.5), I._m(Color(0.1, 0.3, 0.55), 0.5, 0.4), false, root, 0.3)
		I._box(Vector3(0.9, 0.6, 0.03), Vector3(-3.4, 1.4, 0.15), I._m(Color(0.95, 0.85, 0.1), 0.5), false, root)
		I._sign("VULKAN\n24/7", Vector3(-3.4, 1.4, 0.17), 18, Color(0.1, 0.1, 0.1), 0.0, true, root)
