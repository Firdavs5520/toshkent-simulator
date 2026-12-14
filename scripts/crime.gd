extends Node3D
const SpikeLog = preload("res://scripts/spike_log.gd")
## Ko'cha dunyosi (ixtiyoriy, zo'ravonliksiz): haydovchidan mashinani olish (14), tuman xo'jayinlari va hududlar (71, 287),
## mashina o'g'irlash buyurtmalari (288), gaplashib qarz undirish (289), militsiya maxfiy agenti (291),
## tungi mashina yig'ilishlari (292), avtoshou va retro mashinalar (293, 295), garajdagi kolleksiya (294).

const CarFactory = preload("res://scripts/car_factory.gd")
const Humanoid = preload("res://scripts/humanoid.gd")
const UI = preload("res://scripts/ui_kit.gd")

## [tuman, to'da nomi, xo'jayin, markaz]
var GANGS := [["Chilonzor", "Qora mushuklar", "Bahodir aka", Vector2(360, -360)], ["Yunusobod", "Shimol yigitlari", "Rustam Shaxsiy", Vector2(-360, 360)],
	["Mirobod", "Temir panjalar", "Akrom Polvon", Vector2(-360, -120)], ["Olmazor", "Bozor qo'riqchilari", "Sobir Qassob", Vector2(360, 300)]]
var MEET := Vector2(375, 205)        # Siti yonidagi tungi yig'ilish maydoni
var SHOW := Vector2(330, 205)
var GARAGE := Vector3(78, 0, -270)   # uy yonidagi kolleksiya qatori
var BUYER := Vector2(395, 395)       # Chorsu orqasidagi "ustaxona"

var main
var stolen := false
var order: Dictionary = {}        # {name, idx, pay}
var _debt: Dictionary = {}
var _debtor: Node3D
var _zone := ""
var _meet: Node3D
var _show: Node3D
var _coll: Node3D
var _coll_key := ""
var _boss: Array = []             # xo'jayin figuralari {node, gang}
var _task := ""                   # hozirgi crime vazifasi turi

func setup(m) -> void:
	main = m
	# haqiqiy xaritada: guruhlar o'z tumanida, maydon Siti yonida, garaj uy yonida
	if main.real_map:
		for g in GANGS:
			g[3] = main.real_xy(g[3])
		MEET = main.real_xy(MEET)
		SHOW = main.real_xy(SHOW)
		BUYER = main.on_road(main.real_xy(BUYER))
		GARAGE = main.real_xy3(GARAGE)
		main.clear_area((MEET + SHOW) / 2.0, 50.0)
		main.clear_area(Vector2(GARAGE.x, GARAGE.z), 20.0)
	_lot()
	for g in GANGS:
		var p: Vector2 = g[3] + Vector2(14, 14)
		var h := Humanoid.build(Color(0.08, 0.08, 0.09), Color(0.1, 0.1, 0.12))
		h.position = Vector3(p.x, 0, p.y)
		add_child(h)
		var l := Label3D.new()
		l.text = String(g[2])
		l.font_size = 40
		l.pixel_size = 0.005
		l.modulate = Color(1, 0.4, 0.3)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = Vector3(0, 2.2, 0)
		h.add_child(l)
		_boss.append({"node": h, "gang": g[1], "pos": p})

## Avtoshou va tungi yig'ilish uchun asfalt maydon (chiziqlari bilan).
func _lot() -> void:
	var c = main.city
	var asph: StandardMaterial3D = c.m(Color(0.17, 0.17, 0.18), 0.85)
	var line: StandardMaterial3D = c.m(Color(0.92, 0.92, 0.9), 0.8)
	var cx := (SHOW.x + MEET.x) / 2.0
	c.box(Vector3(cx, 0.04, SHOW.y + 3.5), Vector3(MEET.x - SHOW.x + 52.0, 0.06, 26.0), asph, false)
	for i in 18:
		var x := SHOW.x - 23.0 + i * 5.5
		c.box(Vector3(x, 0.08, SHOW.y - 2.8), Vector3(0.12, 0.02, 4.6), line, false)
		c.box(Vector3(x, 0.08, SHOW.y + 9.8), Vector3(0.12, 0.02, 4.6), line, false)
	main.city.labels.append(["Avtomaydon", Vector2(cx, SHOW.y)])

# ---------- hudud ----------

func zone_of(p: Vector3) -> int:
	for i in GANGS.size():
		if Vector2(p.x, p.z).distance_to(GANGS[i][3]) < 115.0:
			return i
	return -1

func gang_rep(i: int) -> int:
	return int(main.state.gang_rep.get(String(GANGS[i][1]), 0))

func _add_gang(i: int, v: int) -> void:
	var nm: String = GANGS[i][1]
	main.state.gang_rep[nm] = int(main.state.gang_rep.get(nm, 0)) + v

# ---------- haydovchidan mashinani olish (14) ----------

## F: yaqindagi yo'l harakati mashinasini olish (haydovchi qochib ketadi, militsiya ko'rsa qidiruv).
func try_carjack() -> bool:
	if main.mode != "foot" or main.temp_vehicle:
		return false
	var pp: Vector3 = main.player_pos()
	for c in main.traffic.cars:
		if c["extra"] != "":
			continue
		var cp: Vector3 = main.traffic.pos_of(c)
		if cp.distance_to(pp) < 3.8:
			var spec: Dictionary = c["spec"]
			var idx := 0
			for i in CarFactory.CARS:
				if CarFactory.SPECS[i]["name"] == spec["name"]:
					idx = i
			var heading := atan2(float(c["dir"]), 0.0) if c["axis_x"] else (0.0 if float(c["dir"]) > 0.0 else PI)
			c["along"] = float(c["along"]) + 420.0 * float(c["dir"])   # mashina yo'qoladi, keyinroq qaytadi
			main.set_temp_vehicle(idx, "")
			main.car.reset_to(cp, heading)
			main._snap_camera()
			stolen = true
			var seen: bool = main._police_sees(80.0)
			main.police.violation("Mashinani tortib olish", 2, 800000, seen)
			if not seen:
				main.world.witness()
			main.state.rep = int(main.state.rep) - 4
			main.state.stats["carjack"] = int(main.state.stats.get("carjack", 0)) + 1
			main.hud.toast("Haydovchi qochib ketdi. Bu jinoyat: tez orada qidiruv boshlanishi mumkin!", Color(1, 0.5, 0.35))
			if not order.is_empty() and int(order["idx"]) == idx:
				main.set_target(BUYER, "Buyurtmachi ustaxonasi", Color(1, 0.4, 0.3))
			return true
	return false

func _check_stolen() -> void:
	if stolen and (not main.temp_vehicle or main.mode == "foot"):
		stolen = false
		if main.temp_vehicle:
			main.restore_vehicle()
			main.car.reset_to(main.state.car_pos, main.state.car_heading)

# ---------- buyurtmalar (288) ----------

func new_order() -> String:
	var i: int = 1 + randi() % (CarFactory.CARS - 1)
	order = {"idx": i, "name": CarFactory.SPECS[i]["name"], "pay": main.econ.wage(900000 + i * 150000)}
	main.state.message("Noma'lum raqam", "Menga %s kerak. Ko'chadan topib, Chorsu orqasidagi ustaxonaga olib kel. %s so'm beraman." % [order["name"], UI.fmt(int(order["pay"]))])
	return "Buyurtma: %s. Ko'chadagi mashinaga yaqinlashib F bosing, keyin ustaxonaga olib boring." % order["name"]

func _check_order() -> void:
	if order.is_empty() or not stolen or main.mode != "car":
		return
	if main.car.idx != int(order["idx"]):
		return
	var pp: Vector3 = main.player_pos()
	if Vector2(pp.x, pp.z).distance_to(BUYER) < 10.0 and absf(main.car.v) < 2.0:
		if main.police.wanted > 0:
			main.hud.set_hint("Ustaxona: avval quvg'indan qutuling!")
			return
		var pay: int = int(order["pay"])
		main.state.add_money(pay, "Sotildi: mashina buyurtmasi")
		main.state.stats["orders"] = int(main.state.stats.get("orders", 0)) + 1
		main.state.life_path = "street" if main.state.life_path == "" else main.state.life_path
		order = {}
		stolen = false
		main.restore_vehicle()
		main.car.reset_to(main.state.car_pos, main.state.car_heading)
		main.foot.position = Vector3(BUYER.x + 4.0, 0.3, BUYER.y)
		main.mode = "foot"
		main.foot.visible = true
		main.foot.process_mode = Node.PROCESS_MODE_INHERIT
		main.clear_target()
		main.hud.toast("Buyurtma bajarildi: +%s so'm. Obro' pasaydi." % UI.fmt(pay), Color(1, 0.75, 0.3))
		main.state.rep = int(main.state.rep) - 3

# ---------- qarz undirish (289): faqat gap bilan ----------

const DEBT_LINES := [
	["Qarzdor", "Uka, hozir pulim yo'q, ertaga beraman..."],
	["Qarzdor", "Nimaga men to'lashim kerak? Kim yubordi seni?"],
	["Qarzdor", "Mayli, bir qismini beraman, qolganini keyin."],
]

func debt_task(gang: int) -> void:
	var id: int = main.nav.nearest(GANGS[gang][3] + Vector2(randf_range(-80, 80), randf_range(-80, 80)))
	var p: Vector2 = main.nav.pos[id] + Vector2(9.5, 9.5)   # chorrahaning burchagidagi yo'lak
	if _debtor:
		_debtor.queue_free()
	_debtor = Humanoid.build(Color(0.45, 0.32, 0.2), Color(0.2, 0.2, 0.25))
	_debtor.position = Vector3(p.x, 0, p.y)
	add_child(_debtor)
	_debt = {"gang": gang, "pos": p, "step": 0, "score": 0}
	_task = "debt"
	main.set_target(p, "Qarzdor", Color(1, 0.6, 0.3))
	main.hud.toast("Qarzdorni toping va gaplashing (urish yo'q, faqat gap)", UI.CYAN)

func _debt_talk() -> void:
	var step: int = _debt["step"]
	if step >= DEBT_LINES.size():
		var ok: bool = int(_debt["score"]) >= 2
		var g: int = _debt["gang"]
		if ok:
			var pay: int = main.econ.wage(260000)
			main.state.add_money(pay, "Qarz undirish: ulush")
			_add_gang(g, 2)
			main.hud.toast("Qarzdor pulni berdi. +%s so'm, %s sizni hurmat qiladi" % [UI.fmt(pay), GANGS[g][1]], UI.NEON)
		else:
			_add_gang(g, -1)
			main.hud.toast("Gap chiqmadi. Qarzdor ketib qoldi.", Color(1, 0.6, 0.4))
		_debt = {}
		if _debtor:
			_debtor.queue_free()
			_debtor = null
		_task = ""
		main.clear_target()
		return
	var line: Array = DEBT_LINES[step]
	var good: String = ["Hamma qarzini to'laydi, men faqat eslatgani keldim. Bugun bir qismini bersangiz yetadi.",
		"Meni yuborgan odam hurmatli. Kelishib olaylik, sizga ham, unga ham yaxshi bo'lsin.",
		"Rahmat, qolganiga muddat yozib qo'yaman. Va'dangizda turing."][step]
	var bad: String = ["Tez ber pulni, aks holda yomon bo'ladi!", "Kim yuborgani senga farqi yo'q!", "Hammasini hozir ber!"][step]
	main.story.ask([line], "Muloyim gapirish", "Do'q qilish", func(choice: int):
		if choice == 0:
			_debt["score"] = int(_debt["score"]) + 1
		else:
			main.state.rep = int(main.state.rep) - 1
		_debt["step"] = step + 1
		main.story.say([["Siz", good if choice == 0 else bad]], func(): _debt_talk()))

# ---------- xo'jayinlar, agent ----------

func near_boss(p: Vector3) -> int:
	for i in _boss.size():
		if Vector2(p.x, p.z).distance_to(_boss[i]["pos"]) < 3.5:
			return i
	return -1

## Katta ishlar (74): to'da obro'si yetarli bo'lsa xo'jayin taklif qiladi. Faqat o'yin mexanikasi:
## joyni kuzatish, smena almashishini kutish, yukni olib qochish, militsiyadan qutulish, topshirish.
## [id, nomi, kerakli obro', to'lov, [bosqich matnlari], qidiruv darajasi]
const HEISTS := [
	["ombor", "Ombor ishi", 8, 1500000, ["Omborni kuzatib turing: qorovul smenasi almashsin", "Yuk mashinasini olib chiqing", "Militsiyadan qutuling", "Yukni ustaxonaga yetkazing"], 2],
	["karvon", "Kechki karvon", 16, 2600000, ["Karvon yo'liga chiqing va kuting", "Furgonni to'xtatmasdan kuzatib boring", "Militsiyadan qutuling", "Furgonni ustaxonaga topshiring"], 3],
	["siti", "Siti zargarlik do'koni", 26, 4200000, ["Do'kon orqasidagi hovliga boring, chiroq o'chishini kuting", "Seyf qutisini mashinaga ortib qoching", "Militsiyadan qutuling (vertolyotga ehtiyot bo'ling)", "Qutini ustaxonaga topshiring"], 4],
]

func heist_done(id: String) -> bool:
	return int(main.state.stats.get("heist_" + id, 0)) > 0

## Shu to'da uchun keyingi katta ish (yoki bo'sh).
func next_heist(i: int) -> Array:
	for h in HEISTS:
		if not heist_done(String(h[0])):
			return h if gang_rep(i) >= int(h[2]) else []
	return []

var _heist: Array = []
var _heist_gang := -1
func start_heist(i: int, h: Array) -> void:
	if main.mode != "car":
		main.hud.toast("Katta ish uchun mashinada bo'ling", Color(1, 0.6, 0.3))
		return
	var base: Vector2 = GANGS[i][3]
	var pp := Vector2(main.player_pos().x, main.player_pos().z)
	var a: Array = main.jobs._rand_place(pp, 300.0)
	var b: Array = main.jobs._rand_place(a[1], 600.0)
	var txt: Array = h[4]
	var st := [
		{"pos": a[1], "name": a[0], "text": "Katta ish: " + String(txt[0]), "stop": true, "wait": 6.0, "msg": "Smena almashdi. Hozir!"},
		{"pos": main.on_road(a[1] + Vector2(40, 30)), "name": "Yuk", "text": "Katta ish: " + String(txt[1]), "stop": true, "wait": 2.5, "wanted": int(h[5]), "msg": "Signalizatsiya! Militsiya yo'lga chiqdi"},
		{"pos": b[1], "name": b[0], "text": "Katta ish: " + String(txt[2]), "stop": false, "wait": 0.0, "lose": true},
		{"pos": BUYER, "name": "Ustaxona", "text": "Katta ish: " + String(txt[3]), "stop": true, "wait": 2.0},
	]
	_heist = h
	_heist_gang = i
	main.jobs.start_custom("heist", st, int(h[3]))
	main.hud.toast(String(h[1]) + ": " + String(txt[0]), UI.GOLD)

## jobs._complete chaqiradi.
func heist_finish() -> void:
	if _heist.is_empty():
		return
	var st = main.state
	var h := _heist
	var pay: int = main.econ.wage(int(h[3]))
	st.add_money(pay, "Katta ish: " + String(h[1]))
	st.stats["heist_" + String(h[0])] = 1
	st.life_path = "street"
	st.rep = int(st.rep) - 4
	if _heist_gang >= 0:
		_add_gang(_heist_gang, 6)
	if main.cinema:
		main.cinema.reward_card(String(h[1]), pay, -4)
	st.message(String(GANGS[maxi(_heist_gang, 0)][2]), "Zo'r ishlading. Ulushing: %s so'm. Endi militsiya seni taniydi, ehtiyot bo'l." % UI.fmt(pay))
	_heist = []
	_heist_gang = -1

func _boss_menu(i: int) -> void:
	var st = main.state
	var g: Array = GANGS[i]
	var agent: bool = bool(st.agent)
	var hv := next_heist(i)
	if not hv.is_empty() and not agent:
		main.story.ask([[g[2], "Sen ishonchli yigit ekansan. Katta ish bor: \"%s\". Ulush katta, lekin xavfli. Militsiya ham, obro' ham..." % String(hv[1])]],
			"Roziman: %s" % String(hv[1]), "Yo'q, oddiy ish bering", func(c: int):
				if c == 0:
					start_heist(i, hv)
				else:
					debt_task(i))
		return
	var lines := [[g[2], "%s hududiga xush kelibsan. Bu yerda hamma meni taniydi. Ishing bormi?" % g[0]]]
	main.story.ask(lines, "Qarz undirishda yordam beraman", "Mashina buyurtmasi bormi?", func(choice: int):
		if choice == 0:
			debt_task(i)
		else:
			main.hud.toast(new_order(), Color(1, 0.75, 0.3))
		if agent:
			st.agent_info = int(st.agent_info) + 1
			if int(st.agent_info) >= 3:
				_agent_finish())

func _agent_finish() -> void:
	var st = main.state
	st.agent = false
	st.agent_info = 0
	st.life_path = "honest"
	var pay: int = main.econ.wage(2500000)
	st.add_money(pay, "Sovg'a: IIB maxfiy agent mukofoti")
	st.rep = int(st.rep) + 15
	st.message("IIB podpolkovnigi", "Ma'lumotlaringiz tufayli to'da a'zolari qo'lga olindi. Rahmat, vatanparvar! Mukofot: %s so'm." % UI.fmt(pay))
	main.hud.toast("Maxfiy agent topshirig'i bajarildi! Obro' +15", UI.GOLD)

## Militsiya bo'limida taklif qilinadi (291).
func become_agent() -> String:
	var st = main.state
	if int(st.rep) < 5:
		return "Sizga hali ishonmaymiz: obro' kamida 5 bo'lsin."
	if bool(st.agent):
		return "Siz allaqachon maxfiy agentsiz: 3 ta to'da xo'jayini bilan ishlang."
	st.agent = true
	st.agent_info = 0
	return "Maxfiy topshiriq: istalgan to'da xo'jayiniga yoqing va 3 marta ish oling. Ma'lumot avtomatik bizga keladi."

# ---------- tungi yig'ilish va avtoshou ----------

func _night() -> bool:
	var h: float = main.state.hour
	return h >= 22.0 or h < 2.0

func show_day() -> bool:
	return int(main.state.day) % 10 == 5 and float(main.state.hour) >= 10.0 and float(main.state.hour) < 19.0

func _cars_row(center: Vector2, n: int, specs: Array, neon: bool) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var cols := [Color(0.9, 0.1, 0.1), Color(0.05, 0.05, 0.06), Color(0.95, 0.95, 0.95), Color(0.1, 0.3, 0.8), Color(0.9, 0.75, 0.1)]
	var neons := [Color(0.2, 1, 0.4), Color(0.2, 0.5, 1), Color(1, 0.2, 0.8)]
	for i in n:
		var idx: int = specs[i % specs.size()]
		var t := {"color": cols[i % cols.size()], "low": 0.1 if neon else 0.0}
		if neon:
			t["neon"] = neons[i % 3]
		var m := CarFactory.build(CarFactory.SPECS[idx], false, "", t)
		m.position = Vector3(center.x - 20.0 + i * 5.5, 0, center.y + (0.0 if i % 2 == 0 else 7.0))
		m.rotation.y = PI / 2.0 if i % 2 == 0 else -PI / 2.0
		root.add_child(m)
	return root

func _events() -> void:
	var near_meet: bool = main.player_pos().distance_to(Vector3(MEET.x, 0, MEET.y)) < 260.0
	if _night() and near_meet and _meet == null:
		_meet = _cars_row(MEET, 8, [0, 1, 2, 4], true)
		for i in 10:
			var h := Humanoid.build([Color(0.1, 0.1, 0.12), Color(0.8, 0.1, 0.1), Color(0.9, 0.9, 0.9)][i % 3], Color(0.1, 0.1, 0.15))
			h.position = Vector3(MEET.x - 18.0 + i * 4.0, 0, MEET.y + 3.5)
			h.rotation.y = PI if i % 2 else 0.0
			_meet.add_child(h)
		for j in 3:
			var ol := OmniLight3D.new()
			ol.light_color = Color(1.0, 0.75, 0.45)
			ol.light_energy = 2.2
			ol.omni_range = 20.0
			ol.position = Vector3(MEET.x - 16.0 + j * 16.0, 7.0, MEET.y + 3.5)
			_meet.add_child(ol)
	elif (not _night() or not near_meet) and _meet != null:
		_meet.queue_free()
		_meet = null
	if show_day() and _show == null:
		_show = _cars_row(SHOW, 6, [CarFactory.RETRO1, CarFactory.RETRO2, 1, 2, CarFactory.MOTO, 0], false)
		var lb := Label3D.new()
		lb.text = "AVTOSHOU"
		lb.font_size = 120
		lb.pixel_size = 0.01
		lb.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		lb.modulate = Color(1, 0.85, 0.3)
		lb.position = Vector3(SHOW.x, 6, SHOW.y)
		_show.add_child(lb)
	elif not show_day() and _show != null:
		_show.queue_free()
		_show = null

func near_meet(p: Vector3) -> bool:
	return _meet != null and Vector2(p.x, p.z).distance_to(MEET) < 22.0

func near_show(p: Vector3) -> bool:
	return _show != null and Vector2(p.x, p.z).distance_to(SHOW) < 22.0

# ---------- kolleksiya (294) ----------

func _collection() -> void:
	var st = main.state
	var key := str(st.owned) + "/" + str(st.car)
	if key == _coll_key:
		return
	_coll_key = key
	if _coll:
		_coll.queue_free()
	_coll = Node3D.new()
	add_child(_coll)
	var k := 0
	for i in st.owned:
		if int(i) == int(st.car):
			continue
		var m := CarFactory.build(CarFactory.SPECS[int(i)], false, "", st.tune(int(i)))
		m.position = GARAGE + Vector3(k * 4.0, 0, 0)
		m.rotation.y = PI
		_coll.add_child(m)
		k += 1
	if st.owned.size() >= 5 and not "kolleksioner" in st.achievements:
		st.achievements.append("kolleksioner")
		main.hud.toast("Yutuq: Kolleksioner (5 ta transport)", UI.GOLD)

# ---------- o'zaro ta'sir ----------

func prompt(p: Vector3) -> String:
	if main.mode == "foot":
		if not _debt.is_empty() and Vector2(p.x, p.z).distance_to(_debt["pos"]) < 6.0:
			return "E: qarzdor bilan gaplashish"
		var b := near_boss(p)
		if b >= 0:
			return "E: %s bilan gaplashish (%s)" % [GANGS[b][2], GANGS[b][1]]
		if near_meet(p):
			return "E: tungi poygaga chaqirish"
		if near_show(p):
			return "E: avtoshou: retro mashinalar"
	return ""

func interact() -> bool:
	var p: Vector3 = main.player_pos()
	if main.mode != "foot":
		return false
	if not _debt.is_empty() and Vector2(p.x, p.z).distance_to(_debt["pos"]) < 6.0:
		_debt_talk()
		return true
	var b := near_boss(p)
	if b >= 0:
		_boss_menu(b)
		return true
	if near_meet(p):
		if main.mode == "foot" and main.foot.position.distance_to(main.car.position) > 30.0:
			main.hud.toast("Poygaga o'z mashinangizda keling", Color(1, 0.6, 0.4))
			return true
		main.jobs.start("race")
		return true
	if near_show(p):
		main.menus.open_shop("dealer")
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return true
	return false

func _process(_delta: float) -> void:
	SpikeLog.begin("crime:p")
	_sl_process(_delta)
	SpikeLog.end()

func _sl_process(_delta: float) -> void:
	if main == null or not main.running:
		return
	_check_stolen()
	_check_order()
	if Engine.get_process_frames() % 30 == 0:
		_events()
		_collection()
		var z := zone_of(main.player_pos())
		var zn := "" if z < 0 else String(GANGS[z][1])
		if zn != _zone:
			_zone = zn
			var h: float = main.state.hour
			if zn != "" and (h >= 20.0 or h < 5.0):
				main.hud.toast("%s hududi · %s" % [GANGS[z][0], zn], Color(1, 0.55, 0.4))
