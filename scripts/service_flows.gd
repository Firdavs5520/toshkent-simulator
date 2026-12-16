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
	return id in ["sartarosh", "kiyim", "sport"]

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
	it._walk(u, cp + Vector3(0.42, 0, -0.22), func():
		if svc.get("stage", "") != "seat" or not it.seated:
			return
		if u and is_instance_valid(u):
			u.rotation.y = atan2(-0.42, 0.22)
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
