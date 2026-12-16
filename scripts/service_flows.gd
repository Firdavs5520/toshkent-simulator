extends RefCounted
## Sartaroshxona, kiyim do'koni va sport zali: qadamma-qadam haqiqiy jarayon (5-qoida, "doira + E" yo'q).
## Sartarosh: usta bilan gaplashish -> bo'sh kresloga o'tirish -> turmak tanlash -> usta qirqadi -> kassada to'lash -> chek SMS.
## Kiyim: kiyinish xonasiga kirish -> kiyib ko'rish -> kassada to'lash -> chek SMS (to'lamasdan chiqsa kiyim qoladi).
## Sport: murabbiyga to'lash -> chek SMS -> gantel, gilam, qop: 3 ta mashq -> natija.
## Holat `svc` da; interiors.gd shu yerga yo'naltiradi (talk, sat, on_leave, spots).

const Hero = preload("res://scripts/hero.gd")
const UI = preload("res://scripts/ui_kit.gd")
const Humanoid = preload("res://scripts/humanoid.gd")

var it                      # interiors.gd
var svc := {}               # {"id", "stage", ...}
var curtains: Array = []    # kiyinish xonasi pardalari (ichida yashiriladi)
var w := 0.0
var d := 0.0

func _init(interiors) -> void:
	it = interiors

func _main():
	return it.main

## Shu joy haqiqiy jarayon bilan ishlaydimi.
static func handles(id: String) -> bool:
	return id in ["sartarosh", "kiyim", "sport", "post", "hospital", "police"]

## Xona qurilgandan keyin: qo'shimcha harakat nuqtalari.
func build(id: String, rw: float, rd: float) -> void:
	w = rw
	d = rd
	svc = {"id": id, "stage": ""}
	match id:
		"kiyim":
			var fx := w / 2.0 - 0.8
			it._spot(Vector3(fx, 0, d - 2.1), 0.9, func(): return "E: Kiyinish xonasiga kirish" if svc["stage"] != "cabin" else "", cabin_enter)
			# kabina orqa devorida oyna
			it._mirror(Vector3(fx, 0, d - 0.08), PI)
		"post":
			_post_build()
		"hospital":
			_hosp_build()
		"sport":
			it._spot(Vector3(w / 2.0 - 1.3, 0, 3.3), 1.0, func(): return _gym_label("lift", "E: Gantel ko'tarish"), func(): exercise("lift"))
			it._spot(Vector3(2.8, 0, 6.0), 1.1, func(): return _gym_label("mat", "E: Gilamda cho'zilish"), func(): exercise("mat"))
			it._spot(Vector3(-w / 2.0 + 2.4, 0, d - 2.0), 1.0, func(): return _gym_label("bag", "E: Qopga zarba berish"), func(): exercise("bag"))

func _gym_label(k: String, t: String) -> String:
	if svc.get("stage", "") == "set":
		return ""
	if svc.get("stage", "") != "paid":
		return t + " (avval murabbiyga to'lang)"
	return t + " ✓" if svc.get("done", {}).has(k) else t

# ---------------------------------------------------------------- xodim bilan gaplashish

func talk(id: String) -> void:
	var m = _main()
	var st = m.state
	match id:
		"sartarosh":
			if svc["stage"] == "seat" and not it.seated:
				svc["stage"] = ""   # kreslodan turib ketgan: qaytadan
				m.menus.barber_order = Callable()
				var u: Node3D = it.npcs.get("Usta")
				if u and svc.has("usta_home"):
					it._walk(u, svc["usta_home"], func():
						if is_instance_valid(u):
							u.rotation.y = PI)
			if svc["stage"] == "pay":
				_pay("Usta", int(svc["price"]), "Sartaroshxona", String(svc["text"]), func(): svc = {"id": id, "stage": ""})
			elif svc["stage"] == "":
				it._say("Usta", "Assalomu alaykum! O'rtadagi kreslo bo'sh, marhamat o'tiring.")
				m.hud.toast("Bo'sh kresloga o'tiring", UI.CYAN)
			else:
				it._say("Usta", "Hozir, ozgina sabr.")
		"kiyim":
			if svc["stage"] == "pay":
				_pay("Sotuvchi", int(svc["cost"]), "Kiyim do'koni", "Kiyim", func():
					st.hero = Hero.sanitize(svc["hero"])
					st.clothes_dirt = 0.0
					m.style.bump(5.0, "yangi kiyim")
					m.foot.set_hero(st.hero)
					svc = {"id": id, "stage": ""})
			else:
				it._say("Sotuvchi", "Xush kelibsiz! Yoqqanini kiyinish xonasida kiyib ko'ring, to'lov shu yerda.")
				m.hud.toast("Kiyinish xonasi o'ng burchakda", UI.CYAN)
		"post":
			_post_talk()
		"hospital":
			_hosp_talk()
		"police":
			_police_talk()
		"sport":
			if svc["stage"] == "paid":
				it._say("Murabbiy", "Gantel, gilam va qop: uchala mashqni qiling.")
				return
			var price: int = m.econ.price(60000)
			if float(st.energy) < 25.0:
				it._say("Murabbiy", "Juda charchagansiz, uka. Avval dam oling.")
				return
			_pay("Murabbiy", price, "Sport zal", "Mashg'ulot, 1 soat", func():
				svc = {"id": id, "stage": "paid", "done": {}}
				it._say("Murabbiy", "Barakalla! Gantel, gilam va qop: uchalasini qiling.")
				m.hud.toast("3 ta mashq: gantel · gilam · qop", UI.CYAN))

## Kassada to'lash: karta bosish animatsiyasi, kassir sanaydi, chek telefonga SMS bo'lib keladi.
func _pay(who: String, sum: int, shop: String, what: String, done: Callable) -> void:
	var m = _main()
	var st = m.state
	if int(st.money) < sum:
		it._say(who, "Kechirasiz, %s so'm bo'ladi. Kartangizda yetmayapti." % UI.fmt(sum))
		m.hud.toast("Pul yetmaydi: %s so'm" % UI.fmt(sum), Color(1, 0.6, 0.4))
		return
	it.lock = true
	var f = m.foot
	var npc: Node3D = it.npcs.get(who)
	if npc:
		f.facing = atan2(npc.global_position.x - f.global_position.x, npc.global_position.z - f.global_position.z)
		f.model.rotation.y = f.facing
		Humanoid.play(npc, "O_Savdo" if Humanoid.has_anim(npc, "O_Savdo") else "M_Count")
	Humanoid.play(f.model, "O_CardTap" if Humanoid.has_anim(f.model, "O_CardTap") else "M_Button")
	if m.snd != null:
		m.snd.play("ui_click", -8.0)
	await it._wait(1.4)
	# kassir kassada sanaydi, chek chiqadi
	if npc and is_instance_valid(npc) and Humanoid.has_anim(npc, "M_Count"):
		Humanoid.play(npc, "M_Count")
		await it._wait(1.0)
	st.add_money(-sum, shop)
	st.message(shop, "Chek: %s — %s so'm. Karta orqali to'landi. Rahmat!" % [what, UI.fmt(sum)])
	if npc and is_instance_valid(npc):
		Humanoid.play(npc, "M_Thanks" if Humanoid.has_anim(npc, "M_Thanks") else "Idle")
	Humanoid.play(f.model, "Idle")
	it.lock = false
	it._say(who, "Rahmat! Chek telefoningizga keldi.")
	done.call()

# ---------------------------------------------------------------- sartarosh

## Kresloga o'tirildi (interiors.sit dan).
func barber_sat(s: Dictionary) -> void:
	var m = _main()
	if svc["stage"] == "pay":
		it._say("Usta", "Avval kassada to'lab qo'ying.")
		return
	svc["stage"] = "seat"
	svc["seat"] = s
	var u: Node3D = it.npcs.get("Usta")
	var cp: Vector3 = s["p"] - it.origin
	svc["usta_home"] = u.position if u else Vector3.ZERO
	it._walk(u, cp + Vector3(0.45, 0, -0.45), func():
		if svc.get("stage", "") != "seat" or not it.seated:
			return
		if u and is_instance_valid(u):
			u.rotation.y = atan2(-0.45, 0.45)
		it._say("Usta", "Qanday qilamiz? Tanlang, ko'zguda ko'rsataman.")
		m.menus.barber_order = order
		m.menus.open_shop("sartarosh")
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE)

## Menyudan buyurtma: kind "cut"/"shave"/"hair"/"beard". To'lov qirqishdan keyin kassada.
func order(kind: String, value: String, price: int, text: String) -> void:
	var m = _main()
	var st = m.state
	if int(st.money) < price:
		m.menus._toast("Pul yetmaydi: %s so'm kerak" % UI.fmt(price), Color(1, 0.6, 0.4))
		return
	m.menus.barber_order = Callable()
	m.menus.hide_all()
	m._capture_mouse()
	svc["stage"] = "cut"
	svc["price"] = price
	svc["text"] = text
	_cut(kind, value)

func _cut(kind: String, value: String) -> void:
	var m = _main()
	var st = m.state
	var s: Dictionary = svc["seat"]
	var u: Node3D = it.npcs.get("Usta")
	var cp: Vector3 = s["p"]
	it.lock = true
	# kamera ko'zgu tomonidan mijoz yuziga
	m.free_cam = true
	m.cam.global_position = cp + Vector3(0.35, 1.25, 1.15)
	m.cam.look_at(cp + Vector3(0, 1.08, 0), Vector3.UP)
	m.cam.reset_physics_interpolation()
	if u and is_instance_valid(u):
		Humanoid.play(u, "O_Qaychi" if Humanoid.has_anim(u, "O_Qaychi") else "M_IdleShift")
		Humanoid.prop(u, "scissors", true)
	if kind == "hair":
		preload("res://scripts/hero_mesh.gd").request_hair(value, int(m.state.hero.get("sex", 0)) == 1)
	if m.snd != null:
		m.snd.play("cloth", -10.0)
	await it._wait(3.0)
	if it.inside != "sartarosh":
		return
	# qirqish yakuni: qisqa qorayishda yangi ko'rinish
	var apply := func():
		match kind:
			"cut", "shave":
				st.hair_days = 0
				if kind == "shave":
					st.beard_days = 0
				m.style.apply_look()
			"hair", "beard":
				st.hero[kind] = value
				st.hair_days = 0
				m.foot.set_hero(st.hero)
		m.style.bump(8.0, "yangi soch turmagi")
	if m.cinema != null and not it.instant:
		var tw: Tween = m.cinema.fade_to(1.0, 0.35)
		await tw.finished
		apply.call()
		m.cinema.fade_to(0.0, 0.5)
	else:
		apply.call()
	if u and is_instance_valid(u):
		Humanoid.prop(u, "scissors", false)
		Humanoid.play(u, "Idle")
	it._say("Usta", "Tayyor! Ko'zguga qarang. Kassada to'lab ketasiz.")
	await it._wait(2.5)
	if it.inside != "sartarosh":
		return
	m.free_cam = false
	it.lock = false
	svc["stage"] = "pay"
	it.stand()
	m._snap_camera()
	if u and is_instance_valid(u):
		it._walk(u, svc.get("usta_home", u.position), func():
			if is_instance_valid(u):
				u.rotation.y = PI)
	m.hud.toast("Kassada to'lang: %s so'm" % UI.fmt(int(svc["price"])), UI.GOLD)

## Kreslodan turish mumkinmi (qirqish paytida yo'q).
func busy() -> bool:
	return svc.get("stage", "") == "cut" or (svc.get("stage", "") == "seat" and _main().menus.cur != "")

# ---------------------------------------------------------------- kiyim

func cabin_enter() -> void:
	var m = _main()
	if svc["stage"] == "cabin":
		return
	if svc["stage"] == "pay":
		# to'lanmagan tanlovni qayta ko'rish: avvalgi kiyimga qaytamiz
		m.foot.set_hero(m.state.hero)
	svc["stage"] = "cabin"
	var f = m.foot
	it._fade(func():
		for c in curtains:
			if is_instance_valid(c):
				c.visible = false
		f.position = it.origin + Vector3(w / 2.0 - 0.8, 0.05, d - 0.75)
		f.velocity = Vector3.ZERO
		f.facing = PI
		f.model.rotation.y = PI
		f.reset_physics_interpolation()
		it.lock = true
		m.menus.fit_cabin = true
		m.menus.open_shop("kiyim")
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE)

## Kabinadan chiqish: hero = tanlangan (to'lanmagan) yoki avvalgisi.
func cabin_exit(chosen: Dictionary, cost: int) -> void:
	var m = _main()
	m.menus.fit_cabin = false
	var f = m.foot
	if cost > 0:
		svc = {"id": "kiyim", "stage": "pay", "hero": chosen, "cost": cost}
		m.foot.set_hero(chosen)
		m.hud.toast("Kassada to'lang: %s so'm" % UI.fmt(cost), UI.GOLD)
	else:
		svc = {"id": "kiyim", "stage": ""}
	it._fade(func():
		for c in curtains:
			if is_instance_valid(c):
				c.visible = true
		f.position = it.origin + Vector3(w / 2.0 - 0.8, 0.05, d - 2.3)
		f.facing = PI
		f.model.rotation.y = PI
		f.reset_physics_interpolation()
		it.lock = false
		m.free_cam = false
		m._snap_camera())

# ---------------------------------------------------------------- sport

func exercise(k: String) -> void:
	var m = _main()
	if svc.get("stage", "") != "paid":
		it._say("Murabbiy", "Avval kassada to'lang, keyin mashq.")
		return
	var f = m.foot
	var an: String = {"lift": "M_Lift", "mat": "M_Stretch", "bag": "M_Punch"}[k]
	f.facing = {"lift": PI / 2.0, "mat": PI, "bag": -PI / 2.0}[k]
	f.model.rotation.y = f.facing
	it.lock = true
	svc["stage"] = "set"
	m.free_cam = true
	var p: Vector3 = f.global_position
	# kamera xona markazi tomonidan (devor ortida qolmasin)
	var to_c: Vector3 = it.origin + Vector3(0, 0, d * 0.5) - p
	to_c.y = 0.0
	to_c = to_c.normalized()
	m.cam.global_position = p + to_c * 2.6 + to_c.cross(Vector3.UP) * 0.8 + Vector3(0, 1.5, 0)
	m.cam.look_at(p + Vector3(0, 0.9, 0), Vector3.UP)
	m.cam.reset_physics_interpolation()
	Humanoid.play(f.model, an if Humanoid.has_anim(f.model, an) else "M_Stretch")
	await it._wait(4.5)
	if it.inside != "sport":
		return
	Humanoid.play(f.model, "Idle")
	m.free_cam = false
	m._snap_camera()
	it.lock = false
	var done: Dictionary = svc.get("done", {})
	done[k] = true
	svc["done"] = done
	svc["stage"] = "paid"
	if done.size() >= 3:
		var res: String = m.style.train(true)
		svc = {"id": "sport", "stage": ""}
		it._say("Murabbiy", "Zo'r! Bugungi mashg'ulot tugadi.")
		m.hud.toast(res, UI.NEON)
	else:
		it._say("Murabbiy", ["Yaxshi! Davom eting.", "Nafasni to'g'ri oling!", "Barakalla, yana bittasi!"][done.size() % 3])

# ---------------------------------------------------------------- chiqish

## Xonadan chiqishda: to'lanmagan kiyim qoladi, qirqilgan soch uchun usta pulni oladi, mashq yarim qolsa ham hisoblanadi.
# ---------------------------------------------------------------- pochta (MR 1251)
# Jo'natish: ID karta -> chap stolda sovg'ani qutiga qadoqlash -> tarozida tortish -> manzil -> to'lov -> trek SMS.
# Olish: ID karta -> pochtachi javondan qutini olib keladi. Kommunal to'lov: kassada karta bilan.

var _scale_lbl: Label3D

func _post_build() -> void:
	var cz := d - 2.2
	var wood: Material = it._m(Color(0.55, 0.4, 0.26), 0.6, 0.0, "wood", 1.5)
	# qadoqlash stoli: yassi qutilar, skotch, qaychi
	var tp := Vector3(-w / 2.0 + 2.0, 0, 6.6)
	it._box(Vector3(1.4, 0.85, 0.7), tp + Vector3(0, 0.425, 0), wood)
	for k in 3:
		it._box(Vector3(0.5, 0.02, 0.4), tp + Vector3(-0.35, 0.86 + float(k) * 0.02, 0), it._m(Color(0.68, 0.52, 0.34), 1.0), false)
	it._cyl(0.05, 0.05, tp + Vector3(0.3, 0.88, 0.1), it._m(Color(0.85, 0.78, 0.55), 0.4), false)
	it._box(Vector3(0.32, 0.22, 0.26), tp + Vector3(0.4, 0.96, -0.15), it._m(Color(0.66, 0.5, 0.32), 1.0), false)
	it._sign("QADOQLASH", tp + Vector3(0, 1.6, 0.36), 34, Color(0.15, 0.3, 0.55), PI, false)
	it._spot(tp + Vector3(0, 0, -0.75), 0.8, func(): return "E: Sovg'ani qutiga qadoqlash" if svc["stage"] == "pack" else "", _post_pack)
	# tarozi peshtaxtada: platforma va raqamli ko'rsatkich
	var sp := Vector3(1.3, 0, cz - 0.2)
	it._box(Vector3(0.42, 0.06, 0.36), sp + Vector3(0, 1.13, 0), it._m(Color(0.75, 0.76, 0.78), 0.3, 0.8), false)
	it._box(Vector3(0.22, 0.12, 0.04), sp + Vector3(0, 1.22, 0.2), it._m(Color(0.08, 0.1, 0.1), 0.4), false)
	_scale_lbl = it._sign("0.00 kg", sp + Vector3(0, 1.22, 0.175), 26, Color(0.4, 1.0, 0.55), PI, false)
	it._spot(Vector3(1.4, 0, cz - 1.0), 0.75, func(): return "E: Qutini tarozi ustiga qo'yish" if svc["stage"] == "weigh" else "", _post_weigh)

func _post_talk() -> void:
	var m = _main()
	var st = m.state
	match String(svc.get("stage", "")):
		"pack":
			it._say("Pochtachi", "Chap tomondagi stolda qutiga qadoqlang, keyin tarozi ustiga qo'yasiz.")
			return
		"weigh":
			it._say("Pochtachi", "Qutini shu yerga, tarozi ustiga qo'ying.")
			return
		"pay":
			_pay("Pochtachi", int(svc["price"]), "O'zbekiston pochtasi", "Posilka: " + String(svc["city"]), _post_sent)
			return
	it._say("Pochtachi", "Assalomu alaykum! Posilka, xat yoki to'lov?")
	var vb: VBoxContainer = it._open_panel("Pochta bo'limi", 600, 420)
	var due := int(st.stats.get("parcel_due", 0))
	vb.add_child(UI.btn("Posilka jo'natish (onaga sovg'a)", func():
		it._close_panel()
		if not _has_id():
			return
		svc["stage"] = "pack"
		it._say("Pochtachi", "Yaxshi. Avval chapdagi stolda qutiga qadoqlang.")
		m.hud.toast("Qadoqlash stoli chap tomonda", UI.CYAN), 17))
	vb.add_child(UI.btn("Posilka olish" + (" · sizga posilka bor" if due > 0 and int(st.day) >= due else ""), func():
		it._close_panel()
		_post_receive(), 17))
	var bsum := 0
	for b in st.bills:
		bsum += int(b["sum"])
	var kb := UI.btn("Kommunal to'lov · %s so'm" % UI.fmt(bsum) if bsum > 0 else "Kommunal to'lov · qarz yo'q", func():
		it._close_panel()
		_pay("Pochtachi", bsum, "O'zbekiston pochtasi", "Kommunal: svet, gaz, suv", func():
			st.bills.clear()
			m.hud.toast("Kommunal to'landi", UI.NEON)), 17)
	kb.disabled = bsum <= 0
	vb.add_child(kb)
	vb.add_child(UI.btn("Kuryer ishi: posilka yetkazish", func():
		it._close_panel()
		m.menus.hide_all()
		m._capture_mouse()
		m.jobs.start("delivery"), 17))
	vb.add_child(UI.btn("Hech narsa (Esc)", it._close_panel, 16))

func _has_id() -> bool:
	var st = _main().state
	if (st.id_card as Dictionary).is_empty() and not bool(st.passport):
		it._say("Pochtachi", "Kechirasiz, pasport yoki ID karta kerak. Davlat xizmatlari markazida olasiz.")
		return false
	return true

func _post_pack() -> void:
	var f = _main().foot
	it.lock = true
	f.velocity = Vector3.ZERO
	f.act("M_PickUp" if not Humanoid.has_anim(f.model, "O_JavonOl") else "O_JavonOl", 2.4)
	await it._wait(2.4)
	it.lock = false
	if it.inside != "post":
		return
	Humanoid.prop(f.model, "box", true)
	svc["stage"] = "weigh"
	svc["kg"] = snappedf(1.2 + randf() * 3.0, 0.05)
	_main().hud.toast("Quti tayyor: quruq meva, ro'mol, xat. Endi tarozi", UI.CYAN)

func _post_weigh() -> void:
	var m = _main()
	var f = m.foot
	it.lock = true
	f.velocity = Vector3.ZERO
	f.act("O_KassagaQoy" if Humanoid.has_anim(f.model, "O_KassagaQoy") else "M_Button", 1.4)
	await it._wait(1.4)
	it.lock = false
	if it.inside != "post":
		return
	Humanoid.prop(f.model, "box", false)
	var kg := float(svc["kg"])
	if _scale_lbl and is_instance_valid(_scale_lbl):
		_scale_lbl.text = "%.2f kg" % kg
	it._say("Pochtachi", "%.2f kilo. Qayerga jo'natamiz?" % kg)
	var vb: VBoxContainer = it._open_panel("Manzil · %.2f kg" % kg, 560, 400)
	for c in [["Samarqand", 1.0], ["Farg'ona", 1.15], ["Buxoro", 1.2], ["Nukus", 1.6]]:
		var city: String = c[0]
		var pr: int = m.econ.price(int(round((15000.0 + kg * 6000.0) * float(c[1]) / 500.0) * 500.0))
		vb.add_child(UI.btn("%s · %s so'm" % [city, UI.fmt(pr)], func():
			it._close_panel()
			svc["stage"] = "pay"
			svc["city"] = city
			svc["price"] = pr
			it._say("Pochtachi", "%s, onangiz nomiga. %s so'm, kartadan to'laysizmi?" % [city, UI.fmt(pr)])
			m.hud.toast("E: pochtachiga to'lash", UI.CYAN), 17))

func _post_sent() -> void:
	var m = _main()
	var st = m.state
	var trk := "RR%09dUZ" % (absi(hash(str(st.day) + String(svc["city"]))) % 1000000000)
	st.message("O'zbekiston pochtasi", "Posilka %s qabul qilindi: %s, %.2f kg. Yetkazish 2-3 kun." % [trk, String(svc["city"]), float(svc["kg"])])
	st.stats["posts_sent"] = int(st.stats.get("posts_sent", 0)) + 1
	st.stats["parcel_due"] = int(st.day) + 3   # onam javob posilka yuboradi
	m.style.bump(8.0, "onaga sovg'a")
	if _scale_lbl and is_instance_valid(_scale_lbl):
		_scale_lbl.text = "0.00 kg"
	svc = {"id": "post", "stage": ""}

func _post_receive() -> void:
	var m = _main()
	var st = m.state
	if not _has_id():
		return
	var due := int(st.stats.get("parcel_due", 0))
	if due <= 0 or int(st.day) < due:
		it._say("Pochtachi", "Ismingizga posilka yo'q hozircha. Kelsa SMS keladi.")
		return
	var pc: Node3D = it.npcs.get("Pochtachi")
	it._say("Pochtachi", "Bor! Bir daqiqa, javondan olib chiqaman.")
	if pc == null:
		_post_got()
		return
	var home := pc.position
	it.lock = true
	it._walk(pc, Vector3(-w / 2.0 + 1.0, 0, 3.3), func():
		if not is_instance_valid(pc):
			return
		pc.rotation.y = -PI / 2.0
		Humanoid.play(pc, "O_JavonOl" if Humanoid.has_anim(pc, "O_JavonOl") else "M_PickUp")
		await it._wait(1.6)
		if not is_instance_valid(pc):
			return
		Humanoid.prop(pc, "box", true)
		it._walk(pc, home, func():
			if is_instance_valid(pc):
				pc.rotation.y = PI
				Humanoid.prop(pc, "", false)
				Humanoid.play(pc, "M_IdleShift")
			it.lock = false
			_post_got()))

func _post_got() -> void:
	var m = _main()
	var st = m.state
	it.lock = false
	st.stats["parcel_due"] = 0
	st.fridge = int(st.fridge) + 2
	Humanoid.prop(m.foot.model, "box", true)
	st.message("Onam", "Bolam, posilka oldingmi? Ichida quruq meva, non va jiyda. Yaxshi ovqatlan!")
	it._say("Pochtachi", "Mana, imzo qo'ying. Onangizdan ekan, salomat bo'lsinlar!")
	m.style.bump(6.0, "onadan posilka")
	m.hud.toast("Posilka: quruq meva va non · uyda muzlatkichga (+2)", UI.GOLD)

# ---------------------------------------------------------------- kasalxona (MR 1252)
# Qabulxonada ro'yxat (ID) -> navbat raqami -> tablo chaqiradi -> xonadagi bemor stuliga o'tirish ->
# shifokor ko'rigi (savollar, tomoq, bosim) -> retsept SMS -> dorixona oynasida karta bilan dori.

var _tablo: Label3D

func _hosp_build() -> void:
	_tablo = it._sign("NAVBAT\n—", Vector3(-1.6, 2.5, d - 2.0), 30, Color(0.3, 1.0, 0.5), PI, false)
	it._box(Vector3(1.0, 0.6, 0.04), Vector3(-1.6, 2.5, d - 1.96), it._m(Color(0.04, 0.06, 0.07), 0.3), false)
	# dorixona oynasi: dori shkafi yonida
	var ph := Vector3(w / 2.0 - 1.0, 0, 8.2)
	it._sign("DORIXONA", ph + Vector3(0.6, 2.3, 0), 30, Color(0.15, 0.55, 0.45), -PI / 2.0, false)
	it.npcs["Dorixonachi"] = it._npc(ph + Vector3(0.25, 0, 0), -PI / 2.0, "M_IdleShift", "", Color(0.93, 0.96, 0.96))
	it._spot(ph + Vector3(-0.9, 0, 0), 0.9, func(): return "E: Dorixona: retsept bo'yicha dori" if svc["stage"] == "pharm" else "", _hosp_pharm)

func _hosp_talk() -> void:
	var m = _main()
	var st = m.state
	match String(svc.get("stage", "")):
		"wait":
			it._say("Qabulxona", "Navbatingiz %s. Tablo chaqiradi, o'tirib turing." % String(svc["ticket"]))
			return
		"call":
			it._say("Qabulxona", "%s, %s ga kiring, shifokor kutyapti." % [String(svc["ticket"]), String(svc["room"])])
			return
		"pharm":
			it._say("Qabulxona", "Retsept bilan o'ngdagi dorixona oynasiga boring.")
			return
	it._say("Qabulxona", "Assalomu alaykum! Nima bezovta qilyapti?")
	var vb: VBoxContainer = it._open_panel("Qabulxona · ro'yxatdan o'tish", 620, 460)
	if int(st.sick) > 0:
		it._txt(vb, "Siz shamollagansiz (%d-daraja)" % int(st.sick), 16, Color(1, 0.7, 0.4))
	if float(st.hp) < 99.0:
		it._txt(vb, "Jarohat: sog'liq %d%%" % int(st.hp), 16, Color(1, 0.7, 0.4))
	for c in [["Isitma, yo'tal, tomoq og'rig'i", "cold"], ["Jarohat, lat yeyish", "hurt"], ["Umumiy tekshiruv", "check"]]:
		var kind: String = c[1]
		vb.add_child(UI.btn(String(c[0]), func():
			it._close_panel()
			_hosp_register(kind), 17))
	vb.add_child(UI.btn("Tez yordam haydovchisi ishi", func():
		it._close_panel()
		m.menus.hide_all()
		m._capture_mouse()
		m.jobs.start("ambulance"), 17))
	vb.add_child(UI.btn("Hech narsa (Esc)", it._close_panel, 16))

func _hosp_register(kind: String) -> void:
	var m = _main()
	var st = m.state
	if (st.id_card as Dictionary).is_empty() and not bool(st.passport):
		it._say("Qabulxona", "Pasport yoki ID karta kerak, kartochka ochamiz.")
		return
	var n := 10 + (int(st.day) * 7 + int(st.hour * 3.0)) % 40
	var room := "2-xona" if kind == "hurt" else "1-xona"
	svc = {"id": "hospital", "stage": "wait", "kind": kind, "ticket": "A-%d" % n, "room": room}
	it._say("Qabulxona", "Kartochkangiz ochildi. Navbat A-%d, %s. Tablo chaqiradi." % [n, room])
	m.hud.toast("Navbat: A-%d · kuting" % n, UI.CYAN)
	if _tablo and is_instance_valid(_tablo):
		_tablo.text = "NAVBAT\nA-%d  →  ..." % (n - 1)
	await it._wait(0.1 if it.instant else 7.0)
	if it.inside != "hospital" or svc.get("stage", "") != "wait":
		return
	svc["stage"] = "call"
	if _tablo and is_instance_valid(_tablo):
		_tablo.text = "NAVBAT\nA-%d  →  %s" % [n, room.to_upper()]
	if m.snd != null:
		m.snd.play("phone_ping", -6.0)
	m.hud.overhear("Tablo", "A-%d raqamli bemor, %s ga marhamat" % [n, room])
	m.hud.toast("Chaqirildingiz: %s · yo'lakdagi xonaga kiring" % room, UI.CYAN)

## Bemor stuliga o'tirildi (interiors.sit).
func patient_sat(s: Dictionary) -> void:
	var m = _main()
	var st = m.state
	if svc.get("stage", "") != "call":
		it._say("Shifokor", "Avval qabulxonada ro'yxatdan o'ting, navbat bilan kiramiz.")
		it.stand()
		return
	var di := 1 if String(svc["room"]) == "2-xona" else 0
	if it.doc_rooms.size() > di and it.doc_rooms[di]["chair"] != s:
		it._say("Shifokor", "Sizni %s chaqirdi, uka." % String(svc["room"]))
		it.stand()
		return
	svc["stage"] = "exam"
	var doc: Node3D = it.doc_rooms[di]["npc"] if it.doc_rooms.size() > di else null
	var lines: Array
	var rx := {}
	match String(svc["kind"]):
		"hurt":
			var hurt := float(st.hp) < 99.0
			lines = ["Qani, ko'raylik. Qayeringizga urildingiz?", "Suyak butun, xudoga shukur. Yarani tozalab bog'layman." if hurt else "Lat yemagansiz, faqat ko'kargan. Malham yozaman."]
			rx = {"name": "Bint, yod va malham", "price": 35000, "heal": true}
		"cold":
			var sick := int(st.sick) > 0
			lines = ["Og'zingizni oching, \"aaa\" deng.", "Tomog'ingiz qizargan, isitma 37.8. Shamollash." if sick else "Tomoq toza, isitma yo'q. Sog'lomsiz, vitamin ichib turing."]
			rx = {"name": "Paratsetamol va tomoq siropi" if sick else "Vitamin C", "price": 40000 if sick else 15000, "cure": sick}
		_:
			lines = ["Bosimingizni o'lchaymiz... 120 ga 80, juda yaxshi.", "Yuragingiz ham joyida. Ko'proq yuring, suv iching."]
			rx = {"name": "Vitaminlar", "price": 15000}
	for ln in lines:
		if doc and is_instance_valid(doc):
			Humanoid.play(doc, "M_Talk" if Humanoid.has_anim(doc, "M_Talk") else "M_IdleShift")
		it._say("Shifokor", ln)
		await it._wait(0.05 if it.instant else 2.8)
		if it.inside != "hospital":
			return
	if doc and is_instance_valid(doc):
		Humanoid.play(doc, "M_Write" if Humanoid.has_anim(doc, "M_Write") else "M_Type")
	await it._wait(0.05 if it.instant else 1.8)
	if it.inside != "hospital":
		return
	if doc and is_instance_valid(doc):
		Humanoid.play(doc, "M_Type")
	var no := "RX-%05d" % (absi(hash(str(st.day) + String(svc["ticket"]))) % 100000)
	svc["rx"] = rx
	svc["stage"] = "pharm"
	st.message("Shifo", "Retsept %s: %s. Dorixonada ko'rsating. Sog' bo'ling!" % [no, String(rx["name"])])
	st.stats["doctor_visits"] = int(st.stats.get("doctor_visits", 0)) + 1
	it._say("Shifokor", "Retseptni telefoningizga yubordim. Dorixona qabulxona yonida.")
	it.stand()

func _hosp_pharm() -> void:
	var m = _main()
	var st = m.state
	var rx: Dictionary = svc.get("rx", {})
	var pr: int = m.econ.price(int(rx.get("price", 15000)))
	_pay("Dorixonachi", pr, "Dorixona", String(rx.get("name", "Dori")), func():
		if rx.get("cure", false):
			st.sick = 0
			st.energy = minf(100.0, float(st.energy) + 10.0)
		if rx.get("heal", false):
			m.melee.heal_full()
		m.style.bump(4.0, "dori olindi")
		m.hud.toast("Dori olindi: %s · tuzalib ketasiz" % String(rx.get("name", "")), UI.NEON)
		svc = {"id": "hospital", "stage": ""})

# ---------------------------------------------------------------- militsiya (MR 1253)
# Navbatchi: ariza (tergovchi xonasida o'tirib yozasiz, imzo, raqam SMS), jarimalarni karta bilan to'lash,
# jarima maydonchasi ruxsatnomasi (guvohnoma bilan). Pora yo'q.

const REPORTS := [["Telefonim yo'qoldi", "phone", "Qayerda, qachon? Rangi, modeli qanaqa edi?"],
	["Mashinamni urib ketishdi", "car", "Raqamini ko'rdingizmi? Guvohlar bormi?"],
	["Qo'shnilar kechasi shovqin qiladi", "noise", "Qaysi uy, nechanchi qavat? Necha marta bo'ldi?"]]

func _police_talk() -> void:
	var m = _main()
	var st = m.state
	match String(svc.get("stage", "")):
		"report":
			it._say("Leytenant", "Yo'lakdagi tergovchi xonasiga kiring, o'sha yerda yozasiz.")
			return
	it._say("Leytenant", "Navbatchi qism. Ariza, jarima yoki jarima maydonchasidagi mashina?")
	var vb: VBoxContainer = it._open_panel("Ichki ishlar bo'limi", 640, 520)
	vb.add_child(UI.btn("Ariza yozish", func():
		it._close_panel()
		_police_report_menu(), 17))
	var ft: int = m.econ.fines_total()
	var fb := UI.btn("Jarimalarni to'lash · %d ta · %s so'm" % [st.unpaid.size(), UI.fmt(ft)] if ft > 0 else "Jarimalar · to'lanmagani yo'q", func():
		it._close_panel()
		_pay("Leytenant", ft, "IIB: jarima", "Jarimalar (%d ta)" % st.unpaid.size(), func():
			st.unpaid.clear()
			m.hud.toast("Jarimalar to'landi", UI.NEON)), 17)
	fb.disabled = ft <= 0
	vb.add_child(fb)
	if st.impounded and not bool(st.impound_permit):
		var ip: int = m.econ.price(200000)
		vb.add_child(UI.btn("Jarima maydonchasi ruxsatnomasi · %s so'm" % UI.fmt(ip), func():
			it._close_panel()
			if not bool(st.licence):
				it._say("Leytenant", "Haydovchilik guvohnomangiz yo'q. Mashinani faqat guvohnomasi bor odam olib ketadi.")
				return
			_pay("Leytenant", ip, "IIB: jarima maydonchasi", "Saqlash va ruxsatnoma", func():
				st.impound_permit = true
				var no := "JM-%05d" % (absi(hash(str(st.day) + "jm")) % 100000)
				st.message("IIB", "Ruxsatnoma %s: mashinangizni jarima maydonchasidan olishingiz mumkin. Guvohnoma va texpasportni ko'rsating." % no)
				it._say("Leytenant", "Mana ruxsatnoma, muhr bosildi. Maydonchada qorovulga ko'rsatasiz.")), 17))
	var w: int = m.police.wanted
	if w > 0:
		var sum := 1000000 * w
		vb.add_child(UI.btn("Aybni bo'yinga olish va jarima · %s so'm" % UI.fmt(sum), func():
			it._close_panel()
			_pay("Leytenant", sum, "IIB: jarima", "Ixtiyoriy kelib aybni bo'yinga olish", func():
				m.police.clear()
				m.hud.toast("Qidiruv bekor qilindi", UI.NEON)), 17))
	vb.add_child(UI.btn("Hech narsa (Esc)", it._close_panel, 16))

func _police_report_menu() -> void:
	var m = _main()
	var st = m.state
	if (st.id_card as Dictionary).is_empty() and not bool(st.passport):
		it._say("Leytenant", "Ariza uchun pasport yoki ID karta kerak.")
		return
	var vb: VBoxContainer = it._open_panel("Ariza mavzusi", 600, 380)
	for r in REPORTS:
		var rr: Array = r
		vb.add_child(UI.btn(String(rr[0]), func():
			it._close_panel()
			svc = {"id": "police", "stage": "report", "rep": rr}
			it._say("Leytenant", "Tushundim. Tergovchi xonasiga o'ting, mehmon stuliga o'tiring.")
			m.hud.toast("Yo'lakdagi TERGOVCHI xonasi", UI.CYAN), 17))
	vb.add_child(UI.btn("Ortga (Esc)", it._close_panel, 16))

## Tergovchi xonasidagi mehmon stuliga o'tirildi.
func witness_sat(s: Dictionary) -> void:
	var m = _main()
	var st = m.state
	if svc.get("stage", "") != "report":
		it._say("Tergovchi", "Avval navbatchiga murojaat qiling.")
		it.stand()
		return
	svc["stage"] = "writing"
	var tn: Node3D = it.police_office.get("npc")
	var rep: Array = svc["rep"]
	for ln in ["Assalomu alaykum, eshitaman.", String(rep[2]), "Mana qog'oz. Hammasini o'z qo'lingiz bilan yozing, pastiga imzo."]:
		if tn and is_instance_valid(tn):
			Humanoid.play(tn, "M_Talk" if Humanoid.has_anim(tn, "M_Talk") else "M_IdleShift")
		it._say("Tergovchi", ln)
		await it._wait(0.05 if it.instant else 2.6)
		if it.inside != "police":
			return
	var f = m.foot
	Humanoid.play(f.model, "M_Write" if Humanoid.has_anim(f.model, "M_Write") else "M_SitTalk")
	if tn and is_instance_valid(tn):
		Humanoid.play(tn, "M_Type")
	await it._wait(0.05 if it.instant else 3.5)
	if it.inside != "police":
		return
	if tn and is_instance_valid(tn):
		Humanoid.play(tn, "O_Muhr" if Humanoid.has_anim(tn, "O_Muhr") else "M_Write")
		Humanoid.prop(tn, "stamp", Humanoid.has_anim(tn, "O_Muhr"))
	await it._wait(0.05 if it.instant else 1.6)
	if tn and is_instance_valid(tn):
		Humanoid.prop(tn, "", false)
		Humanoid.play(tn, "M_Type")
	var no := "%d-%04d" % [int(st.day), absi(hash(String(rep[1]) + str(st.day))) % 10000]
	st.message("IIB", "Arizangiz %s raqam bilan ro'yxatga olindi: \"%s\". 3 kun ichida uchastka inspektori bog'lanadi." % [no, String(rep[0])])
	st.stats["reports"] = int(st.stats.get("reports", 0)) + 1
	it._say("Tergovchi", "Ro'yxatga oldik. Raqamini telefoningizga yubordik. Inspektor qo'ng'iroq qiladi.")
	svc = {"id": "police", "stage": ""}
	it.stand()

func on_leave() -> void:
	var m = _main()
	if m == null or svc.is_empty():
		return
	var st = m.state
	match svc.get("id", ""):
		"kiyim":
			if svc.get("stage", "") in ["pay", "cabin"]:
				m.foot.set_hero(st.hero)
				m.hud.toast("To'lanmagan kiyim do'konda qoldi", Color(1, 0.7, 0.35))
			m.menus.fit_cabin = false
		"sartarosh":
			if svc.get("stage", "") == "pay":
				var sum := mini(int(svc["price"]), int(st.money))
				st.add_money(-sum, "Sartaroshxona")
				st.message("Sartaroshxona", "Chek: %s — %s so'm. Usta eshik oldida to'xtatdi, to'landi." % [String(svc["text"]), UI.fmt(sum)])
			m.menus.barber_order = Callable()
		"sport":
			if not (svc.get("done", {}) as Dictionary).is_empty():
				m.hud.toast(m.style.train(true), UI.NEON)
	svc = {}
	curtains.clear()
