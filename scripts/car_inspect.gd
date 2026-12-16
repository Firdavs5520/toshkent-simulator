extends RefCounted
## Texnik ko'rik markazi va sug'urta bo'limi (master 1087, 1088): car_places.gd orqali "texkorik" xonasi.
##  - Qabulda yoziladi va to'lanadi, inspektor liniyada 6 ta tekshiruv qiladi (hujjat, chiroq, tormoz stendi,
##    shina, oyna va kuzov, chiqindi gaz), devordagi tablo har bosqich natijasini ko'rsatadi.
##    O'tsa: guvohnoma (SMS + hujjatlar), o'tmasa: nuqsonlar ro'yxati va 3 kun ichida bepul qayta tekshiruv.
##  - Sug'urta stoli: OSAGO (majburiy, boshqalarga zarar) yoki KASKO (o'z mashinang: servisda ta'mirning 80% ini to'laydi).
## Hujjatlar state.car_docs[car] = {"tex": kun, "osago": kun, "kasko": kun, "retry": kun} da saqlanadi.

static var I
static var _board: Label3D
static var _rollers: Array = []
static var _busy := false

const TEX := 150000
const OSAGO := 160000
const KASKO := 1200000
const DAYS := 60          # guvohnoma va polis amal qilish muddati (o'yin kunlari)
const KASKO_PART := 0.8   # KASKO ta'mirning qancha qismini to'laydi

## Mashina hujjati amal qiladimi (kind: tex / osago / kasko).
static func valid(st, kind: String, car := -1) -> bool:
	var c: int = int(st.car) if car < 0 else car
	var cd: Dictionary = st.car_docs.get(c, {})
	return int(cd.get(kind, 0)) >= int(st.day)

static func days_left(st, kind: String) -> int:
	return int(st.car_docs.get(int(st.car), {}).get(kind, 0)) - int(st.day)

## Ta'mir narxidan o'yinchi to'laydigan qism; KASKO bo'lsa qolganini sug'urta to'laydi va SMS yuboradi.
static func player_share(st, price: int, notify := true) -> int:
	if price <= 0 or not valid(st, "kasko"):
		return price
	var ins := int(round(price * KASKO_PART))
	if notify:
		st.message("Sug'urta \"Kafolat\"", "KASKO bo'yicha ta'mir uchun %s so'm to'landi. Sizning ulushingiz: %s so'm." % [_fmt(ins), _fmt(price - ins)])
	return price - ins

static func _fmt(n: int) -> String:
	return preload("res://scripts/ui_kit.gd").fmt(n)

static func _doc(st) -> Dictionary:
	if not st.car_docs.has(int(st.car)):
		st.car_docs[int(st.car)] = {}
	return st.car_docs[int(st.car)]

## Xona: chapda ko'rik liniyasi (chuqur, tormoz stendi, fara tekshirgich, gaz analizatori), o'ngda qabul va sug'urta.
static func build(it, w: float, d: float) -> Vector3:
	I = it
	_busy = false
	_rollers.clear()
	I._shell(w, d, Color(0.86, 0.88, 0.87), Color(0.12, 0.38, 0.32), "", Color(0.5, 0.51, 0.52), 1.6, Color(0.95, 0.98, 1.0))
	I._sign("TEXNIK KO'RIK · SUG'URTA", Vector3(0, 3.7, d - 0.12), 64, Color(0.08, 0.32, 0.26))
	var steel: Material = I._m(Color(0.55, 0.57, 0.6), 0.4, 0.7)
	var dark: Material = I._m(Color(0.1, 0.1, 0.11), 0.8)
	var yel: Material = I._m(Color(0.95, 0.78, 0.1), 0.6)
	var lc := Vector3(-w * 0.22, 0, d * 0.52)
	# ko'rik chuquri: qora o'yiq, sariq qirralar, ichiga tushadigan zina
	I._box(Vector3(0.9, 0.01, 5.2), lc + Vector3(0, 0.006, 0), dark, false)
	for sx in [-1.0, 1.0]:
		I._box(Vector3(0.08, 0.012, 5.2), lc + Vector3(sx * 0.49, 0.008, 0), yel, false)
	for k in 3:
		I._box(Vector3(0.9, 0.012, 0.06), lc + Vector3(0, 0.009, 2.45 - k * 0.12), steel, false)
	# tormoz stendi: old g'ildiraklar ostida ikki juft rolik
	for sx in [-1.0, 1.0]:
		I._box(Vector3(0.7, 0.01, 0.9), lc + Vector3(sx * 0.78, 0.006, -1.3), dark, false)
		for sz in [-0.18, 0.18]:
			var r: MeshInstance3D = I._cyl(0.09, 0.66, lc + Vector3(sx * 0.78, 0.04, -1.3 + sz), steel, false)
			r.rotation.z = PI / 2.0
			_rollers.append(r)
	# fara tekshirgich (mashina oldida), gaz analizatori aravachasi (orqada) shlangi bilan
	var hl := lc + Vector3(0.6, 0, -3.9)
	I._box(Vector3(0.08, 1.4, 0.08), hl + Vector3(0, 0.7, 0), steel, false)
	I._box(Vector3(0.6, 0.1, 0.5), hl + Vector3(0, 0.05, 0), dark, false)
	I._box(Vector3(0.45, 0.35, 0.4), hl + Vector3(0, 0.75, 0), I._m(Color(0.92, 0.93, 0.94), 0.4))
	I._box(Vector3(0.3, 0.2, 0.02), hl + Vector3(0, 0.75, 0.21), I._m(Color(0.2, 0.3, 0.4), 0.2, 0.0, "", 1.0, 0.6), false)
	var ga := lc + Vector3(1.4, 0, 3.4)
	I._box(Vector3(0.55, 0.9, 0.45), ga + Vector3(0, 0.55, 0), I._m(Color(0.85, 0.35, 0.1), 0.5, 0.2))
	I._box(Vector3(0.35, 0.22, 0.02), ga + Vector3(0, 0.85, -0.235), I._m(Color(0.1, 0.4, 0.2), 0.2, 0.0, "", 1.0, 0.8), false)
	for k in 4:
		I._cyl(0.05, 0.03, ga + Vector3(-0.2 + (k % 2) * 0.4, 0.05, -0.15 + (k / 2) * 0.3), dark, false)
	var hose: MeshInstance3D = I._cyl(0.025, 1.4, ga + Vector3(-0.6, 0.35, -0.3), dark, false)
	hose.rotation = Vector3(0.3, 0.0, 1.2)
	# liniya yonidagi natija tablosi (oyoqli ekran, har bosqichda yangilanadi)
	var bp := lc + Vector3(-2.3, 0, 0.4)
	for sz in [-1.0, 1.0]:
		I._box(Vector3(0.08, 1.5, 0.08), bp + Vector3(0, 0.75, sz * 1.1), steel, false)
	I._box(Vector3(0.1, 1.3, 2.5), bp + Vector3(0, 2.05, 0), I._m(Color(0.05, 0.07, 0.08), 0.3), false)
	_board = I._sign(_board_text({}), bp + Vector3(0.07, 2.05, 0), 22, Color(0.55, 1.0, 0.75), PI / 2.0, false)
	# qabul peshtaxtasi, kutish o'rindiqlari, narxlar plakati
	var wood: Material = I._m(Color(0.42, 0.31, 0.2), 0.6, 0.0, "wood", 1.4)
	var rc := Vector3(w / 2.0 - 2.4, 0, 3.0)
	I._box(Vector3(2.6, 1.0, 0.7), rc + Vector3(0, 0.5, 0), wood)
	I._box(Vector3(0.5, 0.35, 0.04), rc + Vector3(0.6, 1.2, 0.0), I._m(Color(0.1, 0.12, 0.15), 0.3, 0.3, "", 1.0, 0.5), false)
	for sx in [-0.9, 0.9]:
		I._box(Vector3(0.02, 0.9, 0.02), rc + Vector3(sx * 0.7, 3.45, 0), steel, false)
	I._box(Vector3(1.5, 0.34, 0.05), rc + Vector3(0, 2.85, 0), I._m(Color(0.08, 0.38, 0.3), 0.5), false)
	I._sign("QABUL", rc + Vector3(0, 2.85, -0.04), 28, Color.WHITE)
	for k in 4:
		I._box(Vector3(0.5, 0.45, 0.5), Vector3(w / 2.0 - 0.6, 0.23, 6.0 + k * 0.7), I._m(Color(0.2, 0.45, 0.6), 0.6))
	I._box(Vector3(0.04, 1.2, 1.6), Vector3(w / 2.0 - 0.05, 1.8, 7.0), I._m(Color(0.97, 0.97, 0.95), 0.6))
	I._sign("NARXLAR\nTexko'rik: %s\nOSAGO: %s\nKASKO: %s" % [_fmt(_p(TEX)), _fmt(_p(OSAGO)), _fmt(_p(KASKO))],
		Vector3(w / 2.0 - 0.09, 1.8, 7.0), 18, Color(0.1, 0.1, 0.12), -PI / 2.0, false)
	# sug'urta stoli: o'z peshlavhasi, kompyuter, mijoz kursisi
	var sc := Vector3(w / 2.0 - 2.4, 0, d - 4.0)
	I._box(Vector3(1.8, 0.76, 0.8), sc + Vector3(0, 0.38, 0), I._m(Color(0.95, 0.95, 0.96), 0.5))
	I._box(Vector3(0.55, 0.35, 0.04), sc + Vector3(-0.3, 0.98, 0.15), I._m(Color(0.1, 0.12, 0.15), 0.3, 0.3, "", 1.0, 0.5), false)
	I._box(Vector3(0.45, 0.45, 0.45), sc + Vector3(0, 0.23, -0.9), I._m(Color(0.15, 0.15, 0.18), 0.7))
	I._box(Vector3(2.2, 0.5, 0.04), sc + Vector3(0, 2.3, 0.9), I._m(Color(0.75, 0.15, 0.2), 0.4, 0.0, "", 1.0, 0.3), false)
	I._sign("SUG'URTA \"KAFOLAT\"", sc + Vector3(0, 2.3, 0.85), 30, Color.WHITE)
	for k in 3:
		I._light(Vector3(-2.0 + k * 2.5, 3.9, d * 0.5), 0.8, 9.0, Color(0.92, 0.97, 1.0), k == 1)
	I._npc(lc + Vector3(1.6, 0, -2.4), -PI * 0.5, "M_Work", "Inspektor Shuhrat")
	I._npc(rc + Vector3(0, 0, 0.7), PI, "M_Idle", "Qabulchi")
	I._npc(sc + Vector3(0, 0, 0.7), PI, "M_Idle", "Agent Dilnoza")
	I._spot(rc + Vector3(0, 0, -0.9), 1.3, _tex_prompt, _tex_start)
	I._spot(sc + Vector3(0, 0, -1.4), 1.3, func(): return "E: Sug'urta polisi (OSAGO yoki KASKO)", _insure)
	return lc

static func _p(n: int) -> int:
	return int(I.main.econ.price(n))

const STEPS := ["Hujjatlar", "Chiroqlar", "Tormoz", "Shinalar", "Oyna, kuzov", "Chiqindi gaz"]

static func _board_text(res: Dictionary) -> String:
	var s := "TEXNIK KO'RIK\n"
	for k in STEPS:
		s += "\n%-12s %s" % [k, String(res.get(k, "· · ·"))]
	return s

static func _show(res: Dictionary) -> void:
	if is_instance_valid(_board):   # o'yinchi tekshiruv paytida chiqib ketgan bo'lishi mumkin
		_board.text = _board_text(res)

static func _tex_prompt() -> String:
	var st = I.main.state
	if _busy:
		return ""
	if valid(st, "tex"):
		return "E: Texko'rik amal qiladi (%d kun qoldi)" % days_left(st, "tex")
	if int(_doc(st).get("retry", -1)) >= int(st.day):
		return "E: Qayta tekshiruv (bepul)"
	return "E: Texko'rikka yozilish · %s so'm" % _fmt(_p(TEX))

static func _tex_start() -> void:
	var st = I.main.state
	if _busy or I.main.story == null or I.main.story.dialog_open:
		return
	if not I.CarPlaces.car_here():
		I._say("Qabulchi", "Mashinani darvoza oldiga olib keling, liniyaga o'zimiz qo'yamiz.")
		return
	if valid(st, "tex"):
		I._say("Qabulchi", "Guvohnomangiz hali %d kun amal qiladi. Muddati tugasa keling." % days_left(st, "tex"))
		return
	var retry: bool = int(_doc(st).get("retry", -1)) >= int(st.day)
	if not retry and not I.CarPlaces._pay(_p(TEX), "Texnik ko'rik"):
		return
	I._say("Qabulchi", "Qayta tekshiruv bepul. Inspektor liniyada kutyapti." if retry else "Chek oling. Inspektor Shuhrat aka liniyada tekshiradi.")
	_run()

## Liniyadagi 6 bosqich: har biri 2-3 soniya, tablo yangilanadi; oxirida guvohnoma yoki nuqsonlar ro'yxati.
static func _run() -> void:
	var st = I.main.state
	_busy = true
	var pd: Dictionary = st.parts.get(st.car, {})
	var hp: float = float(st.health.get(st.car, 100.0))
	var res := {}
	var bad: Array = []
	var say: Callable = func(t: String): I.main.hud.overhear("Inspektor Shuhrat", t)
	# 1. hujjatlar
	say.call("Texpasport, guvohnoma... OSAGO polisingiz %s." % ("bor" if valid(st, "osago") else "yo'q, sug'urta stoliga ham kiring"))
	await I.get_tree().create_timer(2.5).timeout
	res["Hujjatlar"] = "OK" if bool(st.licence) else "GUVOHNOMA YO'Q"
	if not bool(st.licence):
		bad.append("haydovchilik guvohnomasi yo'q")
	_show(res)
	# 2. chiroqlar (fara tekshirgich)
	say.call("Farani yoqing... yaqin, uzoq, burilish.")
	await I.get_tree().create_timer(2.5).timeout
	var lamps := int(pd.get("hl", 0)) + int(pd.get("tl", 0))
	res["Chiroqlar"] = "OK" if lamps == 0 else "%d TA SINGAN" % lamps
	if lamps > 0:
		bad.append("%d ta chiroq singan" % lamps)
	_show(res)
	# 3. tormoz stendi: roliklar aylanadi
	say.call("Stendga chiqdik. Tormozni bosing... qattiqroq!")
	var tw: Tween = I.get_tree().create_tween().set_parallel(true)
	for r in _rollers:
		if is_instance_valid(r):
			tw.tween_property(r, "rotation:x", r.rotation.x + TAU * 6.0, 3.0)
	if I.main.snd != null:
		I.main.snd.play("door_open", -16.0)
	await I.get_tree().create_timer(3.2).timeout
	var brake := clampi(int(hp * 0.9 + 8.0), 0, 98)
	res["Tormoz"] = "%d%% %s" % [brake, "OK" if brake >= 50 else "YOMON"]
	if brake < 50:
		bad.append("tormoz samaradorligi past (%d%%)" % brake)
	_show(res)
	# 4. shinalar
	say.call("Protektor chuqurligini o'lchayman...")
	await I.get_tree().create_timer(2.2).timeout
	var tyre := String(st.tyres.get(st.car, "yozgi"))
	res["Shinalar"] = "ESKI" if tyre == "eski" else "OK (%s)" % tyre
	if tyre == "eski" or bool(st.flat):
		bad.append("shina eskirgan" if tyre == "eski" else "shina teshik")
	_show(res)
	# 5. oyna va kuzov
	say.call("Old oyna, ko'zgular, kuzov...")
	await I.get_tree().create_timer(2.2).timeout
	var dents: int = pd.get("dents", []).size()
	res["Oyna, kuzov"] = "OYNA YORIQ" if pd.has("crack") else ("OK" if dents < 4 else "%d EZIK (OGOH)" % dents)
	if pd.has("crack"):
		bad.append("old oyna yorilgan")
	_show(res)
	# 6. chiqindi gaz
	say.call("Gaz analizatori... motorni o'rtacha aylantiring.")
	await I.get_tree().create_timer(2.8).timeout
	var oil: float = float(st.oil.get(st.car, 0.0))
	var co := snappedf(0.4 + oil / float(I.main.econ.OIL_KM) * 1.2, 0.1)
	res["Chiqindi gaz"] = "CO %.1f%% %s" % [co, "OK" if co <= 3.5 else "YUQORI"]
	if co > 3.5:
		bad.append("chiqindi gaz me'yordan yuqori (moyni almashtiring)")
	_show(res)
	_busy = false
	var cd: Dictionary = _doc(st)
	if bad.is_empty():
		cd["tex"] = int(st.day) + DAYS
		cd.erase("retry")
		var no := "TK-%06d" % (absi(hash(str(st.plate) + str(st.day))) % 1000000)
		I._say("Inspektor Shuhrat", "Hammasi joyida! Guvohnoma tayyor, %d kun amal qiladi. Oq yo'l!" % DAYS)
		st.message("Texko'rik markazi", "Texnik ko'rik guvohnomasi %s. Amal qiladi: %d-kungacha. Mashina: %s." % [no, int(cd["tex"]), String(st.plate)])
		I.main.hud.toast("Texko'rikdan o'tdi", I.UI.NEON)
	else:
		cd["retry"] = int(st.day) + 3
		I._say("Inspektor Shuhrat", "Afsus, o'tmadi: " + ", ".join(bad) + ". Tuzatib, 3 kun ichida keling, qayta tekshiruv bepul.")
		st.message("Texko'rik markazi", "Ko'rikdan o'tmadi. Nuqsonlar: " + ", ".join(bad) + ". Qayta tekshiruv %d-kungacha bepul." % int(cd["retry"]))
		I.main.hud.toast("Texko'rikdan o'tmadi", Color(1, 0.55, 0.35))

## Sug'urta: turini tanlash, shartnomani o'qib imzolash, to'lash, polis SMS va hujjatlarda.
static func _insure() -> void:
	var st = I.main.state
	if _busy or I.main.story == null or I.main.story.dialog_open:
		return
	if st.owned.is_empty():
		I._say("Agent Dilnoza", "Avval mashina oling, keyin sug'urtalaymiz.")
		return
	var have: Array = []
	for k in ["osago", "kasko"]:
		if valid(st, k):
			have.append("%s %d kun" % [k.to_upper(), days_left(st, k)])
	var lines := [["Agent Dilnoza", "Assalomu alaykum! " + ("Sizda bor: " + ", ".join(have) + ". " if not have.is_empty() else "")
		+ "OSAGO majburiy: avariyada boshqalarga yetgan zararni qoplaydi. KASKO o'z mashinangizni: servisda ta'mirning 80% ini biz to'laymiz."]]
	I.main.story.ask(lines, "OSAGO · %s" % _fmt(_p(OSAGO)), "KASKO · %s" % _fmt(_p(KASKO)), func(i: int):
		var kind := "kasko" if i == 1 else "osago"
		var sum := _p(KASKO) if i == 1 else _p(OSAGO)
		I.main.story.ask([["Agent Dilnoza", "Shartnoma: %s, %d kun, mashina %s, summa %s so'm. Planshetga imzo qo'yasizmi?" % [kind.to_upper(), DAYS, String(st.plate), _fmt(sum)]]],
			"Yo'q, keyin", "Imzolash va to'lash", func(j: int):
				if j != 1:
					I.main.hud.overhear("Agent Dilnoza", "Mayli, o'ylab ko'ring.")
					return
				if not I.CarPlaces._pay(sum, "Sug'urta: " + kind.to_upper()):
					return
				var cd: Dictionary = _doc(st)
				cd[kind] = maxi(int(cd.get(kind, 0)), int(st.day)) + DAYS
				var no := "%s-%07d" % [kind.substr(0, 2).to_upper(), absi(hash(kind + str(st.plate) + str(st.day))) % 10000000]
				st.message("Sug'urta \"Kafolat\"", "Polis %s (%s) rasmiylashtirildi. Amal qiladi: %d-kungacha." % [no, kind.to_upper(), int(cd[kind])])
				I.main.hud.overhear("Agent Dilnoza", "Tayyor! Polis telefoningizga keldi.")
				I.main.hud.toast("Sug'urta: " + kind.to_upper(), I.UI.NEON)))
