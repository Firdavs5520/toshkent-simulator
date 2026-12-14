extends Node
const SpikeLog = preload("res://scripts/spike_log.gd")
## Turmush tarzi: kayfiyat (278), vazn va sport zal (269, 239), soch-soqol va sartarosh (270),
## kiyim iflosligi va kir yuvish (272), uy tozaligi (277), ovqat pishirish (274, 329),
## TV yangiliklari (219), blog va ijtimoiy tarmoq (220, 348, 349), mehmonlar va gap-gashtak (276, 335),
## ko'chmas mulk (215), biznes (216, 290), pul o'tkazmalari (351), ovqat buyurtmasi (350),
## kalit va signalizatsiya (346, 347), do'stlar yordam so'raydi (363).

const UI = preload("res://scripts/ui_kit.gd")

## [id, nom, narx, kunlik ijara]
const FLATS := [["chil2", "Chilonzor, 2 xonali kvartira", 40000000, 260000], ["yunus3", "Yunusobod, 3 xonali kvartira", 75000000, 480000],
	["siti", "Siti markazida penthaus", 160000000, 1050000]]
## [id, nom, narx, kunlik foyda]
const BIZ := [["dokon", "Mahalla do'koni", 12000000, 140000], ["moyka", "Avtomoyka \"Toza\"", 18000000, 210000],
	["choyxona", "Choyxona \"Chinor\"", 25000000, 300000], ["taksi", "Taksi parki (5 mashina)", 60000000, 750000]]
const NEWS_GENERIC := ["Toshkentda yangi metro bekati qurilishi boshlandi.", "Chorsu bozorida qovun narxi pasaydi.",
	"Ob-havo: hafta oxiri iliq, yomg'ir kutilmaydi.", "Chilonzorda yo'llar ta'mirlanmoqda: haydovchilar ehtiyot bo'lsin.",
	"Paxtakor yana g'alaba qozondi!", "Shahar hokimligi yangi bog' ochdi.", "Taksi narxlari 5% ga oshdi.",
	"Kechqurun Anhor bo'yida konsert bo'ladi."]

var main
var _day := -1
var _mood_shown := ""
var _order_t := -1.0
var _order: Array = []
var _help: Dictionary = {}
var _gap_next := 0

func setup(m) -> void:
	main = m

# ---------- kayfiyat ----------

func mood() -> float:
	return float(main.state.mood)

func mood_name() -> String:
	var m := mood()
	if m >= 75.0:
		return "A'lo"
	if m >= 50.0:
		return "Yaxshi"
	if m >= 30.0:
		return "O'rtacha"
	return "Yomon"

## Ish haqiga ta'sir: yaxshi kayfiyat +5%, yomon -10%.
func mood_k() -> float:
	var m := mood()
	if m >= 75.0:
		return 1.05
	if m < 30.0:
		return 0.9
	return 1.0

func bump(v: float, why := "") -> void:
	main.state.mood = clampf(mood() + v, 0.0, 100.0)
	if why != "" and absf(v) >= 5.0:
		main.hud.toast("Kayfiyat %s%d: %s" % ["+" if v > 0 else "", int(v), why], UI.NEON if v > 0 else Color(1, 0.6, 0.4))

func _mood_target() -> float:
	var st = main.state
	var t := 60.0
	if float(st.hunger) < 30.0: t -= 15.0
	if float(st.energy) < 25.0: t -= 12.0
	if float(st.clothes_dirt) > 0.6: t -= 10.0
	if float(st.home_clean) > 0.7: t += 6.0
	elif float(st.home_clean) < 0.3: t -= 8.0
	if int(st.hair_days) > 12: t -= 6.0
	if st.pet != "": t += 8.0
	if int(st.money) < 0: t -= 15.0
	if st.loan.size() > 0: t -= 4.0
	if main.weather.weather == "Ochiq": t += 4.0
	if float(st.weight) > 95.0: t -= 6.0
	t += float(st.properties.size()) * 2.0 + float(st.business.size()) * 2.0
	return clampf(t, 5.0, 100.0)

# ---------- vazn ----------

func on_eat(food: float) -> void:
	main.state.weight = float(main.state.weight) + food * 0.004
	_apply_body()

## Har taomning o'z ta'siri (328).
func food_effect(name: String) -> void:
	var st = main.state
	var n := name.to_lower()
	if "lavash" in n or "burger" in n or "kola" in n or "hot-dog" in n or "kartoshka" in n:
		st.weight = float(st.weight) + 0.35
		bump(3.0)
	elif "shashlik" in n or "kabob" in n or "jigar" in n:
		st.energy = minf(100.0, float(st.energy) + 8.0)
	elif "palov" in n or "osh" in n:
		bump(4.0)
	elif "salat" in n or "choy" in n or "sho'rva" in n:
		st.weight = maxf(58.0, float(st.weight) - 0.1)
		bump(1.0)
	_apply_body()

func _apply_body() -> void:
	var w: float = float(main.state.weight)
	main.foot.run_mult = clampf(1.12 - (w - 72.0) * 0.012, 0.75, 1.12)
	var h: Dictionary = main.state.hero
	if not h.is_empty():
		# Ko'zgu qahramoni: vazn gavda surgichiga o'tadi (model cho'zilmaydi), sezilarli o'zgarishda qayta quriladi
		var nw := clampf((w - 75.0) / 25.0, -0.6, 1.0)
		if absf(float(h["body"]["weight"]) - nw) > 0.04:
			h["body"]["weight"] = nw
			main.foot.set_hero(h)
		return
	if main.foot.model:
		var k := clampf(1.0 + (w - 75.0) * 0.012, 0.85, 1.45)
		main.foot.model.scale = Vector3(k, 1.0, k)

## paid: sport zalida murabbiyga oldindan to'langan (service_flows.gd).
func train(paid := false) -> String:
	var st = main.state
	var price: int = main.econ.price(60000)
	if not paid and int(st.money) < price:
		return "Pul yetmaydi: %s so'm" % UI.fmt(price)
	if not paid and float(st.energy) < 25.0:
		return "Juda charchagansiz. Avval dam oling."
	if not paid:
		st.add_money(-price, "Sport zal")
	st.energy = maxf(0.0, float(st.energy) - 25.0)
	st.hunger = maxf(0.0, float(st.hunger) - 15.0)
	st.weight = maxf(58.0, float(st.weight) - 0.7)
	st.hour = fmod(float(st.hour) + 1.0, 24.0)
	main.acts.add_xp("stamina", 3.0)
	if not st.hero.is_empty():
		# sport zalida mushak asta-sekin o'sadi (~30 mashg'ulotda to'liq)
		var b: Dictionary = st.hero["body"]
		b["muscle"] = minf(1.0, float(b["muscle"]) + 0.035)
		main.foot.set_hero(st.hero)
	_apply_body()
	bump(6.0, "sport")
	main.econ.event("gym")
	return "Mashg'ulot tugadi: vazn %.1f kg, chidamlilik oshdi." % float(st.weight)

# ---------- tashqi ko'rinish: kiyim, soch, soqol ----------

func apply_look() -> void:
	var st = main.state
	var lk: Dictionary = st.look
	main.foot.set_look(lk.get("shirt", Color(0.1, 0.12, 0.14)), lk.get("pants", Color(0.18, 0.22, 0.35)),
		String(lk.get("hat", "")), clampf(float(st.hair_days) / 20.0, 0.0, 1.0), int(st.beard_days) >= 4 and not bool(lk.get("shaved", false)), String(lk.get("outfit", "")))
	_apply_body()

func haircut(shave: bool) -> String:
	var st = main.state
	var price: int = main.econ.price(45000 if shave else 30000)
	if int(st.money) < price:
		return "Pul yetmaydi"
	st.add_money(-price, "Sartaroshxona")
	st.hair_days = 0
	if shave:
		st.beard_days = 0
	apply_look()
	bump(8.0, "yangi soch turmagi")
	return "Sartarosh ishini qoyil qildi!"

func set_cloth(part: String, value, price: int) -> String:
	var st = main.state
	if int(st.money) < price:
		return "Pul yetmaydi"
	st.add_money(-price, "Kiyim do'koni")
	st.look[part] = value
	st.clothes_dirt = 0.0
	apply_look()
	bump(5.0, "yangi kiyim")
	return "Yangi kiyim sizga yarashdi!"

func laundry(paid: bool) -> String:
	var st = main.state
	if paid:
		var price: int = main.econ.price(25000)
		if int(st.money) < price:
			return "Pul yetmaydi"
		st.add_money(-price, "Kir yuvish xizmati")
	else:
		st.hour = fmod(float(st.hour) + 1.0, 24.0)
	st.clothes_dirt = 0.0
	return "Kiyimlar toza va dazmollangan."

# ---------- uy ----------

func clean_home(paid: bool) -> String:
	var st = main.state
	if paid:
		var price: int = main.econ.price(80000)
		if int(st.money) < price:
			return "Pul yetmaydi"
		st.add_money(-price, "Uy tozalash xizmati")
	else:
		st.hour = fmod(float(st.hour) + 1.5, 24.0)
		st.energy = maxf(0.0, float(st.energy) - 10.0)
	st.home_clean = 1.0
	bump(5.0, "uy toza")
	return "Uy yarqirab ketdi."

## Uyda qozon osish: masalliq sotib olinadi, keyin osh damlash mini-o'yini.
func cook_cost() -> int:
	return main.econ.price(55000)

func cooked() -> void:
	var st = main.state
	st.hunger = minf(100.0, float(st.hunger) + 70.0)
	on_eat(70.0)
	st.stats["cooked"] = int(st.stats.get("cooked", 0)) + 1
	main.econ.event("eat_osh")
	bump(10.0, "o'zingiz damlagan osh")

func invite_guests() -> String:
	var st = main.state
	var price: int = main.econ.price(220000)
	if int(st.money) < price:
		return "Dasturxon uchun %s so'm kerak" % UI.fmt(price)
	st.add_money(-price, "Mehmon kutish: dasturxon")
	st.rep = int(st.rep) + 3
	st.home_clean = maxf(0.0, float(st.home_clean) - 0.4)
	st.hour = fmod(float(st.hour) + 3.0, 24.0)
	bump(20.0, "do'stlar bilan suhbat")
	return "Mehmonlar mamnun ketishdi. Obro' +3"

func news() -> Array:
	var st = main.state
	var out: Array = []
	if int(st.stats.get("fines", 0)) > 3:
		out.append("YPX: shaharda qoidabuzarlar ko'paydi, radarlar soni oshiriladi.")
	if int(st.mission) >= 5:
		out.append("Shahar suhbatlari: yangi kelgan yosh yigit tez tanilib bormoqda.")
	if int(st.mission) >= 12:
		out.append("Kriminal xronika: shaharda shubhali bitimlar haqida mish-mishlar." if st.life_path == "street" else "Hokimlik halol tadbirkorlarni taqdirladi: ular orasida yangi nom bor.")
	if int(st.stats.get("ambulance", 0)) > 2:
		out.append("Tez yordam haydovchilari ichida bir ko'ngilli ayniqsa tez ishlayapti.")
	if main.acts.holiday != "":
		out.append("Bugun %s: shahar bayramona bezatildi." % main.acts.holiday)
	if not st.business.is_empty():
		out.append("Yangi biznes egasi mahallada ish o'rinlari yaratdi.")
	var rng := RandomNumberGenerator.new()
	rng.seed = int(st.day) * 77
	for i in 3:
		out.append(NEWS_GENERIC[rng.randi() % NEWS_GENERIC.size()])
	return out

# ---------- blog (ijtimoiy tarmoq) ----------

## Suratni blogga joylash: obunachilar suratlar soni va kayfiyatga bog'liq.
func post_photo() -> String:
	var st = main.state
	var shots: int = main.phone.photos().size()
	var posted: int = int(st.stats.get("posts", 0))
	if shots <= posted:
		return "Yangi surat yo'q. Fotorejimda (P) surat oling."
	st.stats["posts"] = posted + 1
	var gain := int((40 + randi() % 120) * (1.0 + float(st.followers) / 4000.0) * (1.2 if main.acts.holiday != "" else 1.0))
	st.followers = int(st.followers) + gain
	var likes := gain * (3 + randi() % 5)
	bump(4.0)
	return "Post joylandi: %d layk, +%d obunachi (jami %d)" % [likes, gain, int(st.followers)]

func blog_income() -> int:
	var f: int = int(main.state.followers)
	if f < 1000:
		return 0
	return main.econ.wage(int(f * 18))

# ---------- mulk va biznes ----------

func buy_flat(i: int) -> String:
	var st = main.state
	var f: Array = FLATS[i]
	var price: int = main.econ.price(int(f[2]))
	if f[0] in st.properties:
		return "Bu kvartira sizniki."
	if int(st.money) < price:
		return "Pul yetmaydi: %s" % UI.short(price)
	st.add_money(-price, "Ko'chmas mulk: " + String(f[1]))
	st.properties.append(f[0])
	bump(15.0, "yangi kvartira")
	return "Tabriklaymiz! Ijara har kuni hisobingizga tushadi."

func buy_biz(i: int) -> String:
	var st = main.state
	var b: Array = BIZ[i]
	var price: int = main.econ.price(int(b[2]))
	if st.business.has(b[0]):
		var up: int = price / 2 * int(st.business[b[0]])
		if int(st.business[b[0]]) >= 3:
			return "Eng yuqori daraja."
		if int(st.money) < up:
			return "Kengaytirish uchun %s kerak" % UI.short(up)
		st.add_money(-up, "Biznesni kengaytirish: " + String(b[1]))
		st.business[b[0]] = int(st.business[b[0]]) + 1
		return "%s %d-darajaga ko'tarildi: foyda oshadi." % [b[1], int(st.business[b[0]])]
	if int(st.money) < price:
		return "Pul yetmaydi: %s" % UI.short(price)
	st.add_money(-price, "Biznes: " + String(b[1]))
	st.business[b[0]] = 1
	bump(15.0, "o'z biznesingiz")
	return "Endi siz tadbirkorsiz! Foyda har kuni keladi."

func biz_income(id: String) -> int:
	for b in BIZ:
		if b[0] == id:
			var lv: int = int(main.state.business.get(id, 0))
			var k := 1.0 + (lv - 1) * 0.6
			if id == "moyka" and main.weather.weather in ["Yomg'ir", "Qor"]:
				k *= 1.5
			return main.econ.wage(int(int(b[3]) * k * mood_k()))
	return 0

func _daily_income() -> void:
	var st = main.state
	var rent := 0
	for f in FLATS:
		if f[0] in st.properties:
			rent += main.econ.wage(int(f[3]))
	if rent > 0:
		st.add_money(rent, "Kvartira ijarasi")
	var biz := 0
	for id in st.business:
		biz += biz_income(String(id))
	if biz > 0:
		# ba'zan muammo: soliq tekshiruvi yoki ta'mir
		if randf() < 0.12:
			var cost := int(biz * 0.6)
			st.add_money(-cost, "Biznes xarajati: ta'mir va tekshiruv")
			st.message("Biznes", "Bugun kutilmagan xarajat bo'ldi: %s so'm." % UI.fmt(cost))
		st.add_money(biz, "Biznes daromadi")
	var bl := blog_income()
	if bl > 0:
		st.add_money(bl, "Blog reklamasi")
	if rent + biz + bl > 0:
		st.message("Bank", "Kunlik daromad: ijara %s, biznes %s, blog %s so'm." % [UI.fmt(rent), UI.fmt(biz), UI.fmt(bl)])

# ---------- pul o'tkazmalari va buyurtmalar ----------

func transfer(to: String, sum: int) -> String:
	var st = main.state
	if not st.sim:
		return "SIM karta kerak"
	if int(st.money) < sum:
		return "Mablag' yetarli emas"
	st.add_money(-sum, "O'tkazma: " + to)
	if to == "Ona":
		st.rep = int(st.rep) + 2
		bump(10.0, "onangizga yordam")
		st.message("Ona", "Rahmat, bolam! Duo qilib turaman.")
	else:
		bump(3.0)
		st.message(to, "Pul keldi, rahmat oshna!")
	return "%s so'm %s ga o'tkazildi." % [UI.fmt(sum), to]

func order_food(i: int) -> String:
	var menu := [["Osh + salat", 48000, 60.0], ["Lavash va kola", 38000, 45.0], ["Pitsa", 85000, 70.0]]
	var it: Array = menu[i]
	var price: int = main.econ.price(int(it[1]) + 15000)
	if int(main.state.money) < price:
		return "Pul yetmaydi"
	if _order_t > 0.0:
		return "Oldingi buyurtma hali yo'lda."
	main.state.add_money(-price, "Yetkazib berish: " + String(it[0]))
	_order = it
	_order_t = 30.0
	return "Kuryer yo'lga chiqdi: ~30 daqiqa. Qayerda bo'lsangiz ham topib keladi."

static func food_menu() -> Array:
	return [["Osh + salat", 48000], ["Lavash va kola", 38000], ["Pitsa", 85000]]

# ---------- kalit va signalizatsiya ----------

func can_enter_car() -> bool:
	var st = main.state
	if bool(st.key_lost) and not main.temp_vehicle:
		main.hud.toast("Kalit yo'qolgan! Tuning ustaxonasida zaxira kalit oling (150 000 so'm)", Color(1, 0.5, 0.4))
		return false
	return true

func spare_key() -> String:
	var st = main.state
	var price: int = main.econ.price(150000)
	if int(st.money) < price:
		return "Pul yetmaydi"
	st.add_money(-price, "Zaxira kalit")
	st.key_lost = false
	return "Yangi kalit tayyor."

func buy_alarm() -> String:
	var st = main.state
	var price: int = main.econ.price(400000)
	if bool(st.alarm):
		return "Signalizatsiya allaqachon bor."
	if int(st.money) < price:
		return "Pul yetmaydi"
	st.add_money(-price, "Signalizatsiya")
	st.alarm = true
	return "Signalizatsiya o'rnatildi: o'g'rilar endi yaqinlashmaydi."

# ---------- do'st yordam so'raydi ----------

func _friend_help() -> void:
	var st = main.state
	if not _help.is_empty() or not st.sim or main.jobs.active():
		return
	var id: int = main.nav.nearest(main.random_city_point(420.0))
	var p: Vector2 = main.nav.pos[id]
	var kinds := [["Sardor", "Oshna, mashinam yo'lda o'chib qoldi, akkumulyatorni ulab yuborasanmi?"],
		["Jasur", "Uka, bozordan katta yuk oldim, uyga olib borishga yordam berasanmi?"],
		["Dilnoza opa", "Ukajon, bolamni maktabdan olib kelolmayapman, yordam bera olasizmi?"]]
	var k: Array = kinds[randi() % kinds.size()]
	main.phone.incoming(String(k[0]), [[k[0], k[1]], ["Siz", "Albatta, hozir yetib boraman!"]], func():
		_help = {"pos": p, "from": k[0]}
		main.set_target(p, "Yordam: " + String(k[0]), Color(0.3, 1, 0.6)))

func _check_help() -> void:
	if _help.is_empty():
		return
	var pp: Vector3 = main.player_pos()
	if Vector2(pp.x, pp.z).distance_to(_help["pos"]) < 10.0:
		var st = main.state
		st.rep = int(st.rep) + 4
		var gift: int = main.econ.wage(80000)
		st.add_money(gift, "Sovg'a: do'stga yordam")
		main.clear_target()
		main.hud.toast("%s minnatdor! Obro' +4, +%s so'm" % [_help["from"], UI.fmt(gift)], UI.NEON)
		bump(8.0)
		_help = {}

# ---------- kunlik va asosiy sikl ----------

func _new_day() -> void:
	var st = main.state
	st.hair_days = int(st.hair_days) + 1
	st.beard_days = int(st.beard_days) + 1
	st.clothes_dirt = minf(1.0, float(st.clothes_dirt) + 0.15)
	st.home_clean = maxf(0.0, float(st.home_clean) - 0.12)
	st.weight = maxf(58.0, float(st.weight) - 0.15)
	if int(st.hair_days) == 13:
		st.message("O'zingizga eslatma", "Sochingiz o'sib ketdi: sartaroshxonaga boring.")
	if float(st.home_clean) < 0.3:
		st.message("Uy", "Uyda tartibsizlik: tozalash kerak, kayfiyat tushmoqda.")
	_daily_income()
	# kalit yo'qolishi: kamdan-kam
	if not st.owned.is_empty() and randf() < 0.04 and not bool(st.key_lost):
		st.key_lost = true
		st.message("Siz", "Mashina kalitini qayerdadir tushirib qo'ydim... Tuning ustaxonasida zaxira kalit qilish mumkin.")
	# signalizatsiyasiz mashinadan magnitola o'g'irlanishi
	if not st.owned.is_empty() and not bool(st.alarm) and randf() < 0.05:
		st.message("Qo'shni", "Kechasi mashinangiz yonida kimdir aylanib yurdi. Signalizatsiya qo'yib oling!")
		st.add_money(-main.econ.price(250000), "Jarima: magnitola o'g'irlandi, yangisi")
	# gap-gashtak: har 10 kunda
	if int(st.day) % 10 == 0 and st.sim:
		_gashtak()
	# tug'ilgan kun: o'yinning 33-kuni va keyin har 40 kunda
	if int(st.day) % 40 == 33:
		st.message("Do'stlar", "Tug'ilgan kuningiz bilan! Bugun choyxonada siz uchun stol tayyor.")
		st.add_money(main.econ.price(300000), "Sovg'a: tug'ilgan kun")
		bump(20.0, "tug'ilgan kun")

func _gashtak() -> void:
	var st = main.state
	main.phone.incoming("Gap-gashtak", [["Jo'ralar", "Bugun gap bizda! Ulush 100 000 so'm, kelasanmi?"], ["Siz", "Albatta, yetib boraman!"]], func():
		var fee: int = main.econ.price(100000)
		if int(st.money) >= fee:
			st.add_money(-fee, "Gap-gashtak ulushi")
			st.stats["gap"] = int(st.stats.get("gap", 0)) + 1
			bump(12.0, "gap-gashtak")
			if int(st.stats["gap"]) % 5 == 0:
				var pot := fee * 6
				st.add_money(pot, "Sovg'a: gap navbati sizga keldi")
				main.hud.toast("Gap navbati sizga tushdi: +%s so'm" % UI.fmt(pot), UI.GOLD))

func _process(delta: float) -> void:
	SpikeLog.begin("lifestyle:p")
	_sl_process(delta)
	SpikeLog.end()

func _sl_process(delta: float) -> void:
	if main == null or not main.running:
		return
	var st = main.state
	if _day != int(st.day):
		if _day != -1:
			_new_day()
		_day = int(st.day)
		apply_look()
	# kayfiyat sekin maqsadga intiladi
	st.mood = move_toward(float(st.mood), _mood_target(), delta * 0.08)
	var mn := mood_name()
	if mn != _mood_shown:
		if _mood_shown != "":
			main.hud.toast("Kayfiyat: " + mn, UI.CYAN if mood() >= 50.0 else Color(1, 0.6, 0.4))
		_mood_shown = mn
	# kiyim iflosligi: yomg'irda va yugurganda tezroq
	var k := 1.0
	if main.weather.weather in ["Yomg'ir", "Qor"] and main.mode == "foot":
		k = 3.0
	st.clothes_dirt = minf(1.0, float(st.clothes_dirt) + delta / 60.0 * 0.004 * k)
	if _order_t > 0.0:
		_order_t -= delta
		if _order_t <= 0.0:
			st.hunger = minf(100.0, float(st.hunger) + float(_order[2]))
			on_eat(float(_order[2]))
			main.hud.toast("Kuryer keldi: %s. Yoqimli ishtaha!" % _order[0], UI.NEON)
			main.econ.event("eat")
	_check_help()
	if randf() < delta / 900.0:
		_friend_help()
