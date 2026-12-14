extends Node
const SpikeLog = preload("res://scripts/spike_log.gd")
## Iqtisod va kundalik hayot: inflyatsiya, valyuta, kredit, kommunal, soliq, jarima kvitansiyalari,
## kundalik sovg'a va vazifalar, yutuqlar, obro', kasallik, mashina xizmati.
## Ro'yxat: 50, 51, 56, 68, 87, 88, 213, 214, 217, 308, 310, 336, 338, 340, 342, 343, 344, 345.

const UI = preload("res://scripts/ui_kit.gd")

## Sozlanadigan qiymatlar
const INFLATION_DAY := 0.004       # kuniga +0.4%
const USD_BASE := 12600.0
const TAX_RATE := 0.12
const BILL_EVERY := 7              # kun
const BILL_BASE := 180000
const LOAN_SIZES := [5000000, 20000000, 60000000]
const LOAN_RATE := 0.18            # bir martalik foiz
const LOAN_DAYS := 20
const FINE_DAYS := 3               # kvitansiya muddati
const OIL_KM := 60.0               # moy almashtirish oralig'i (o'yin km)
const DAILY_GIFT := 50000

const ACHIEVEMENTS := [
	["first_job", "Birinchi ish", "Istalgan ishni bajaring"],
	["taxi10", "Tajribali taksist", "10 ta taksi buyurtmasi"],
	["delivery10", "Tezkor kuryer", "10 ta yetkazish"],
	["rich", "Millioner", "Hisobda 50 mln so'm"],
	["clean", "Halol haydovchi", "1 kun jarimasiz"],
	["osh", "Osh muxlisi", "5 marta palov yeng"],
	["prison", "Qamoqni ko'rgan", "Bir marta qamalish"],
	["licence", "Haydovchi", "Guvohnoma oling"],
	["owner2", "Kolleksioner", "2 ta mashina"],
	["night", "Tungi Toshkent", "Yarim tunda Chilonzorda bo'ling"],
]
const DAILY_TASKS := [
	["taxi", 3, "3 ta taksi buyurtmasi", 120000],
	["delivery", 2, "2 ta yetkazish", 100000],
	["eat", 2, "2 marta ovqatlaning", 40000],
	["km", 15, "15 km yo'l yuring", 80000],
	["fuel", 1, "Mashinaga yoqilg'i quying", 30000],
	["eat_osh", 1, "Choyxonada osh yeng", 35000],
	["wash", 1, "Mashinani yuvdiring", 30000],
	["photo", 2, "Shahardan 2 ta surat oling", 40000],
	["haggle", 1, "Bozorda savdolashing", 30000],
	["gym", 1, "Sport zalida shug'ullaning", 40000],
	["job", 1, "Bitta ishni oxiriga yetkazing", 60000],
]
## Kunlik vazifa belgilari (telefondagi kartalar uchun)
const DAILY_ICON := {"taxi": "taxi", "delivery": "bag", "eat": "food", "km": "route", "fuel": "fuel", "eat_osh": "tea",
	"wash": "car", "photo": "camera", "haggle": "cart", "gym": "health", "job": "flag"}

var main
var _last_day := -1
var _km_acc := 0.0
var _chase_t := 0.0
var _radar_beep := 0.0
var _flat_t := 0.0

func setup(m) -> void:
	main = m

# ---------- narxlar ----------

## Inflyatsiya hisobga olingan narx (213).
func price(base: int) -> int:
	return int(round(base * float(main.state.price_k) / 100.0) * 100)

## Ish haqi ham sekinroq oshadi.
func wage(base: int) -> int:
	return int(round(base * (1.0 + (float(main.state.price_k) - 1.0) * 0.8) / 100.0) * 100)

func usd_rate() -> float:
	var d: int = main.state.day
	return USD_BASE * float(main.state.price_k) * (1.0 + 0.012 * sin(d * 1.7) + 0.006 * sin(d * 4.3))

# ---------- kun almashishi ----------

func _new_day() -> void:
	var st = main.state
	st.price_k = float(st.price_k) * (1.0 + INFLATION_DAY)
	# kommunal (88)
	if st.day % BILL_EVERY == 0:
		var b := price(BILL_BASE + 40000 * int(st.furniture.size()))
		st.bills.append({"text": "Kommunal: svet, gaz, suv", "sum": b, "due": st.day + 5})
		st.message("Hududgaz / Elektr", "Kommunal to'lov: %s so'm. Muddat: %d-kun. Telefon → Bank." % [UI.fmt(b), st.day + 5])
	# kredit (51)
	if not st.loan.is_empty():
		if st.day > int(st.loan["due"]):
			var pen := int(st.loan["left"] * 0.05)
			st.loan["left"] = int(st.loan["left"]) + pen
			st.rep = int(st.rep) - 2
			st.message("Bank", "Kredit muddati o'tdi! Penya: %s so'm. Qarz: %s so'm." % [UI.fmt(pen), UI.fmt(int(st.loan["left"]))])
	# muddati o'tgan kvitansiyalar (336)
	for f in st.unpaid:
		if int(f["due"]) < st.day and not f.get("late", false):
			f["late"] = true
			f["sum"] = int(f["sum"]) * 2
			st.message("YPX", "Jarima muddatida to'lanmadi, ikki baravar: %s so'm (%s)." % [UI.fmt(int(f["sum"])), f["text"]])
	for b in st.bills:
		if int(b["due"]) < st.day and not b.get("late", false):
			b["late"] = true
			b["sum"] = int(int(b["sum"]) * 1.2)
			st.message("Kommunal", "To'lov kechikdi, penya bilan: %s so'm." % UI.fmt(int(b["sum"])))
	# soliq (217): har 10 kunda tekshiruv
	if st.day % 10 == 0 and int(st.tax_due) > 0:
		st.tax_late = int(st.tax_late) + 1
		if int(st.tax_late) >= 2:
			var tf := int(st.tax_due * 0.3)
			main.pay_fine(tf, "Soliq inspeksiyasi")
			st.tax_late = 0
		else:
			st.message("Soliq qo'mitasi", "Daromad solig'i: %s so'm. To'lanmasa keyingi safar tekshiruv. Telefon → Bank." % UI.fmt(int(st.tax_due)))
	# guvohnoma qaytarish (338)
	if int(st.licence_back) > 0 and st.day >= int(st.licence_back):
		st.licence_back = 0
		st.licence = true
		st.message("YPX", "Haydovchilik guvohnomangiz qaytarildi. Ehtiyot bo'lib haydang.")
	# kasallik o'tib ketmasa kuchayadi (87)
	if st.sick > 0:
		st.sick = mini(3, int(st.sick) + 1)
	_new_daily_task()
	if int(st.fine_day) < st.day - 1:
		_achieve("clean")

func _new_daily_task(quiet := false) -> void:
	var st = main.state
	# har kuni 3 xil vazifa (kun raqamidan, tasodifsiz: saqlab-yuklash natijani o'zgartirmaydi)
	var list: Array = []
	var n := DAILY_TASKS.size()
	var i0 := (int(st.day) * 7 + 3) % n
	for k in 3:
		var t: Array = DAILY_TASKS[(i0 + k * 4) % n]
		list.append({"kind": t[0], "need": t[1], "have": 0, "text": t[2], "reward": t[3], "day": st.day})
	st.dailies = list
	st.daily = list[0]
	if not quiet:
		st.message("Kundalik vazifa", "Bugun 3 ta vazifa: telefon ekranida. Har biriga mukofot bor.")

## Eski saqlanganlar uchun: bugungi 3 vazifa bo'lmasa jim yaratadi.
func ensure_dailies() -> Array:
	var st = main.state
	if st.dailies.size() != 3 or int((st.dailies[0] as Dictionary).get("day", -1)) != int(st.day):
		_new_daily_task(true)
	return st.dailies

## Kundalik vazifa va yutuqlar uchun hodisa.
func event(kind: String, n := 1) -> void:
	var st = main.state
	for d in ensure_dailies():
		if d["kind"] == kind and int(d["have"]) < int(d["need"]):
			d["have"] = int(d["have"]) + n
			if int(d["have"]) >= int(d["need"]):
				var r := price(int(d["reward"]))
				st.add_money(r, "Sovg'a: kundalik vazifa")
				main.hud.toast("Kundalik vazifa bajarildi! +%s so'm" % UI.fmt(r), Color(0.4, 1, 0.5))
	st.daily = st.dailies[0]
	if kind == "eat_osh":
		st.stats["osh"] = int(st.stats.get("osh", 0)) + 1
		if int(st.stats["osh"]) >= 5:
			_achieve("osh")

func _achieve(id: String) -> void:
	var st = main.state
	if id in st.achievements:
		return
	st.achievements.append(id)
	for a in ACHIEVEMENTS:
		if a[0] == id:
			if main.hud.has_method("achievement_drop"):
				main.hud.achievement_drop(a[1], a[2])
			else:
				main.hud.toast("Yutuq: %s" % a[1], UI.GOLD)
			st.message("Yutuqlar", "Yangi yutuq: %s (%s)" % [a[1], a[2]])
			st.add_money(price(100000), "Sovg'a: yutuq")
	st.rep = int(st.rep) + 3

func _check_achievements() -> void:
	var st = main.state
	var s: Dictionary = st.stats
	var jobs := 0
	for k in ["taxi", "delivery", "damoq", "ambulance", "wedding"]:
		jobs += int(s.get(k, 0))
	if jobs > 0:
		_achieve("first_job")
	if int(s.get("taxi", 0)) >= 10:
		_achieve("taxi10")
	if int(s.get("delivery", 0)) >= 10:
		_achieve("delivery10")
	if st.money >= 50000000:
		_achieve("rich")
	if int(s.get("prison", 0)) > 0:
		_achieve("prison")
	if st.licence:
		_achieve("licence")
	if st.owned.size() >= 2:
		_achieve("owner2")
	if (st.hour >= 23.5 or st.hour < 0.5) and main.life._in_chilonzor(main.player_pos()):
		_achieve("night")

## Unvon (310): statistikadan.
func title() -> String:
	var st = main.state
	var s: Dictionary = st.stats
	if int(st.rep) >= 60:
		return "Toshkent faxri"
	if int(s.get("taxi", 0)) >= 25:
		return "Eng tez taksist"
	if int(s.get("delivery", 0)) >= 25:
		return "Shahar kuryeri"
	if int(s.get("prison", 0)) >= 3:
		return "Ko'cha bezori"
	if st.money >= 100000000:
		return "Chilonzor qiroli"
	if int(st.rep) >= 20:
		return "Hurmatli odam"
	return "Yangi kelgan"

## Kundalik kirish sovg'asi (308): real kunga bog'liq.
func login_gift() -> void:
	var st = main.state
	var today := Time.get_date_string_from_system()
	if st.last_login == today:
		return
	var yest := Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_system()) - 86400)
	st.streak = int(st.streak) + 1 if st.last_login == yest else 1
	st.last_login = today
	var g := price(DAILY_GIFT * mini(int(st.streak), 7))
	st.add_money(g, "Sovg'a: kundalik kirish (%d-kun)" % int(st.streak))
	main.hud.toast("Kundalik sovg'a: +%s so'm (%d kun ketma-ket)" % [UI.fmt(g), int(st.streak)], UI.GOLD)

# ---------- to'lovlar ----------

## Kamera jarimasi kvitansiya bo'lib keladi (336, 341).
func receipt(sum: int, text: String) -> void:
	var st = main.state
	st.unpaid.append({"text": text, "sum": sum, "due": st.day + FINE_DAYS})
	st.fine_day = st.day
	st.rep = int(st.rep) - 1
	st.message("YPX kamera", "%s. Jarima: %s so'm. To'lash muddati: %d-kun (Telefon → YPX)." % [text, UI.fmt(sum), st.day + FINE_DAYS])
	# 51-maslahat: qizil nuqtali qisqa xabar, tafsiloti telefondagi YPX ilovasida
	main.hud.toast("Jarima: %s so'm · YPX" % UI.fmt(sum), Color(1.0, 0.36, 0.36))

## Bitta jarimani to'lash (YPX ilovasidan).
func pay_fine(i: int) -> void:
	var st = main.state
	if i < 0 or i >= st.unpaid.size():
		return
	var sum := int(st.unpaid[i]["sum"])
	if int(st.day) <= int(st.unpaid[i].get("disc_until", -1)):
		sum = sum / 2
	if st.money < sum:
		main.hud.toast("Pul yetmaydi", Color(1, 0.6, 0.4))
		return
	st.add_money(-sum, "YPX jarima: " + String(st.unpaid[i]["text"]))
	st.unpaid.remove_at(i)
	main.hud.toast("Jarima to'landi", UI.NEON)

## Jarimalar jami: muddati ichida (disc_until) to'lansa 50% chegirma (Radarlar 16).
func fines_total() -> int:
	var st = main.state
	var tot := 0
	for f in st.unpaid:
		var s := int(f["sum"])
		if int(st.day) <= int(f.get("disc_until", -1)):
			s = s / 2
		tot += s
	return tot

func pay_all_fines() -> void:
	var st = main.state
	var tot := fines_total()
	if tot <= 0 or st.money < tot:
		main.hud.toast("Pul yetmaydi" if tot > 0 else "To'lanmagan jarima yo'q", Color(1, 0.6, 0.4))
		return
	st.add_money(-tot, "Jarimalar to'landi")
	st.unpaid.clear()
	main.hud.toast("Jarimalar to'landi", UI.NEON)

func pay_bills() -> void:
	var st = main.state
	var tot := 0
	for b in st.bills:
		tot += int(b["sum"])
	if tot <= 0 or st.money < tot:
		main.hud.toast("Pul yetmaydi" if tot > 0 else "To'lov yo'q", Color(1, 0.6, 0.4))
		return
	st.add_money(-tot, "Kommunal to'lov")
	st.bills.clear()
	main.hud.toast("Kommunal to'landi", UI.NEON)

func pay_tax() -> void:
	var st = main.state
	var t := int(st.tax_due)
	if t <= 0 or st.money < t:
		main.hud.toast("Pul yetmaydi" if t > 0 else "Soliq qarzi yo'q", Color(1, 0.6, 0.4))
		return
	st.tax_due = 0
	st.tax_late = 0
	st.add_money(-t, "Daromad solig'i")
	st.rep = int(st.rep) + 1
	main.hud.toast("Soliq to'landi. Rahmat!", UI.NEON)

func take_loan(i: int) -> void:
	var st = main.state
	if not st.loan.is_empty():
		main.hud.toast("Avvalgi kreditni yoping", Color(1, 0.6, 0.4))
		return
	if not st.passport:
		main.hud.toast("Kredit uchun pasport kerak", Color(1, 0.6, 0.4))
		return
	var s: int = LOAN_SIZES[i]
	if int(st.rep) < -10 and i > 0:
		main.hud.toast("Obro'yingiz past: bank katta kredit bermaydi", Color(1, 0.6, 0.4))
		return
	st.loan = {"left": int(s * (1.0 + LOAN_RATE)), "due": st.day + LOAN_DAYS}
	st.add_money(s, "Kredit")
	main.hud.toast("Kredit olindi: %s so'm" % UI.fmt(s), UI.NEON)

func repay_loan() -> void:
	var st = main.state
	if st.loan.is_empty():
		return
	var pay: int = mini(int(st.loan["left"]), st.money)
	if pay <= 0:
		main.hud.toast("Pul yetmaydi", Color(1, 0.6, 0.4))
		return
	st.add_money(-pay, "Kredit to'lovi")
	st.loan["left"] = int(st.loan["left"]) - pay
	if int(st.loan["left"]) <= 0:
		st.loan = {}
		st.rep = int(st.rep) + 2
		main.hud.toast("Kredit to'liq yopildi!", UI.NEON)

func exchange(to_usd: bool, amount: int) -> void:
	var st = main.state
	var r := usd_rate()
	if to_usd:
		var cost := int(amount * r * 1.01)
		if st.money < cost:
			main.hud.toast("Pul yetmaydi", Color(1, 0.6, 0.4))
			return
		st.add_money(-cost, "Valyuta: %d $ sotib olindi" % amount)
		st.usd = int(st.usd) + amount
	else:
		if int(st.usd) < amount:
			main.hud.toast("Dollar yetmaydi", Color(1, 0.6, 0.4))
			return
		st.usd = int(st.usd) - amount
		st.add_money(int(amount * r * 0.99), "Valyuta: %d $ sotildi" % amount)

## Jiddiy qoidabuzarlik (338): 3 tasidan keyin guvohnoma 3 kunga olinadi.
func strike(reason: String) -> void:
	var st = main.state
	if not st.licence:
		return
	st.strikes = int(st.strikes) + 1
	if int(st.strikes) >= 3:
		st.strikes = 0
		st.licence = false
		st.licence_back = st.day + 3
		st.message("YPX", "Takroriy qoidabuzarlik (%s) uchun guvohnoma 3 kunga olib qo'yildi." % reason)
		main.hud.toast("Guvohnoma 3 kunga olib qo'yildi!", Color(1, 0.4, 0.35))

# ---------- mashina va sog'liq ----------

func _car(delta: float) -> void:
	var st = main.state
	if main.mode != "car" or main.temp_vehicle:
		return
	var car = main.car
	var dist: float = absf(car.v) * delta / 1000.0
	_km_acc += dist
	if _km_acc >= 1.0:
		_km_acc -= 1.0
		event("km")
	var c: int = st.car
	st.oil[c] = float(st.oil.get(c, 0.0)) + dist
	st.odo[c] = float(st.odo.get(c, 0.0)) + dist
	if float(st.oil[c]) > OIL_KM:
		# moysiz dvigatel asta buziladi (343)
		st.health[c] = maxf(0.0, float(st.health.get(c, 100.0)) - dist * 4.0)
		if Engine.get_process_frames() % 1800 == 0:
			main.hud.toast("Moy almashtirish vaqti o'tdi! Tuning va ta'mirga boring", Color(1, 0.6, 0.3))
	# shina yorilishi (342)
	if car.last_impact > 7.0 and not st.flat and randf() < 0.25:
		st.flat = true
		main.hud.toast("Shina yorildi! To'xtab E ni bosing: zapaska qo'yish", Color(1, 0.5, 0.35))
	car.flat = st.flat
	# antiradar (340)
	if st.tune(c).get("antiradar", false):
		_radar_beep -= delta
		var p2 := Vector2(car.position.x, car.position.z)
		for cam in main.life.cams:
			if p2.distance_to(cam["pos"]) < 130.0 and _radar_beep <= 0.0:
				_radar_beep = 6.0
				main.hud.toast("Antiradar: oldinda kamera (80 km/soat)", UI.CYAN)
				break

## Konditsioner (345): yozgi kunduzi yoqilg'i 8% ko'proq.
func fuel_mult() -> float:
	var st = main.state
	if main.weather.weather == "Ochiq" and st.hour > 11.0 and st.hour < 18.0:
		return 1.08
	return 1.0

## Qishda akkumulyator (344): qor yoqqanda ertalab birinchi urinishda o't olmasligi mumkin.
func engine_starts() -> bool:
	var st = main.state
	if main.weather.weather == "Qor" and st.hour < 10.0 and randf() < 0.4:
		main.hud.toast("Sovuqda o't olmadi... Yana F ni bosing", Color(0.7, 0.85, 1))
		return false
	return true

func change_tire() -> bool:
	var st = main.state
	if not st.flat or main.mode != "car" or absf(main.car.v) > 1.0:
		return false
	st.flat = false
	main.car.flat = false
	main.hud.toast("Zapaska qo'yildi. Shinani ta'mirda almashtiring", UI.NEON)
	return true

## Kasallik (87): yomg'irda piyoda yoki och yurganda.
func _health(delta: float) -> void:
	var st = main.state
	if st.sick > 0:
		st.energy = maxf(0.0, float(st.energy) - delta * 0.02 * float(st.sick))
		return
	var risk := 0.0
	if main.mode == "foot" and main.weather.weather in ["Yomg'ir", "Qor"]:
		risk += 0.0006
	if float(st.hunger) < 15.0:
		risk += 0.0004
	if randf() < risk * delta:
		st.sick = 1
		st.message("Salomatlik", "Shamollab qoldingiz: kuchingiz tez tugaydi. Kasalxonada dori oling.")
		main.hud.toast("Shamollab qoldingiz! Kasalxona → Dori", Color(1, 0.7, 0.4))

# ---------- militsiya qidiruvi kuchayishi (82, 143) ----------

func _chase(delta: float) -> void:
	var w: int = main.police.wanted
	if w <= 0 or w >= 5:
		_chase_t = 0.0
		return
	_chase_t += delta
	if _chase_t > 50.0:
		_chase_t = 0.0
		main.police.wanted = w + 1
		main.hud.toast("Qidiruv kuchaydi: %d yulduz!" % (w + 1), Color(1, 0.35, 0.3))

func _process(delta: float) -> void:
	SpikeLog.begin("economy:p")
	_sl_process(delta)
	SpikeLog.end()

func _sl_process(delta: float) -> void:
	if main == null or not main.running:
		return
	var st = main.state
	if _last_day < 0:
		_last_day = st.day
		if st.daily.is_empty():
			_new_daily_task()
	if st.day != _last_day:
		_last_day = st.day
		_new_day()
	_car(delta)
	_health(delta)
	_chase(delta)
	if Engine.get_process_frames() % 120 == 0:
		_check_achievements()

func reset_day() -> void:
	_last_day = -1
