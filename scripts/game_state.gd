extends RefCounted
## O'yinchi holati: pul, hujjatlar, mashinalar, xabarlar. 3 ta saqlash joyi.

const CarFactory = preload("res://scripts/car_factory.gd")
const Sound = preload("res://scripts/sound.gd")

var slot := 1
var money := 2000000
var passport := false
var sim := false
var phone_number := ""
var licence := false
var owned := [0]                 # SPECS indekslari
var car := 0                     # hozirgi mashina
var fuel := {}                   # car -> litr
var health := {}                 # car -> 0..100
var tuning := {}                 # car -> {color, rim, tint, low, neon, engine}
var hour := 9.0                  # o'yin vaqti
var day := 1
signal message_added(from: String, text: String)
var messages: Array = []         # [{from, text}]
var bank_log: Array = []         # [{text, sum}]
var stats := {"taxi": 0, "delivery": 0, "damoq": 0, "ambulance": 0, "wedding": 0, "fines": 0, "prison": 0}
var car_pos := Vector3(60, 0, -258)
var car_heading := 0.0
var map_ver := ""               # "osm" = koordinatalar haqiqiy xaritada (eski saqlashlar bo'sh)
var player_pos := Vector3(60, 0, -262)
var prison := 0.0               # qolgan qamoq vaqti (yuklashda tiklanadi)
var on_foot := false            # saqlanganda piyoda edimi
var car_locked := false         # yangi o'yin: o'z mashinasi "Birinchi mashina" missiyasigacha yo'q
var id_card := {}             # DXM da berilgan ID karta: fam, ism, ota, birth, no, pinfl, given, until
var story_ver := 0              # 2 = guvohnoma va mashina syujet boshida (eski saqlashlar qayta raqamlanadi)
var saved_at := ""
var promos: Array = []          # ishlatilgan promokodlar
var fines: Array = []           # [{text, sum}]
var hunger := 100.0             # 0..100, 0 = hushdan ketish
var energy := 100.0             # 0..100
var plate := ""                 # o'yinchi mashinasi raqami
# iqtisod (economy.gd)
var price_k := 1.0              # inflyatsiya koeffitsienti
var usd := 0
var loan := {}                  # {left, due}
var bills: Array = []           # [{text, sum, due}]
var unpaid: Array = []          # kamera jarimalari kvitansiyasi
var tax_due := 0
var tax_late := 0
var fine_day := 0
var licence_back := 0
var strikes := 0
var sick := 0
var fridge := 2
var shift := {}                  # ish jadvali (86): {"job", "h0", "h1", "days", "done_day", "warn_day"}
var grades := {}                 # missiya nomi -> eng yaxshi baho (1..3 yulduz)                 # muzlatkichdagi uy ovqati porsiyalari (30)
var hp := 100.0                # o'yinchi sog'lig'i (qo'l jangi, jarohat: 25)
var daily := {}
var dailies: Array = []          # 3 kunlik vazifa (shisha maslahati 94)
var achievements: Array = []
var rep := 0                    # obro'
var last_login := ""
var streak := 0
var oil := {}                   # car -> km moy almashtirilgandan beri
var odo := {}                   # car -> o'yinda yurilgan km (asboblar panelidagi probeg)
var seen_dist: Array = []       # kashf qilingan tumanlar (M xarita foizi)
var flat := false
var furniture: Array = []
var pet := ""
var impounded := false
var impound_permit := false      # IIB ruxsatnomasi olingan (1091)
var impound_day := 0             # mashina olib ketilgan kun (saqlash puli)
var tut := 0
var mission := 0                # syujet
var life_path := ""             # "honest" / "street"
var collected: Array = []
var districts_done: Array = []
var secret_done := false                    # o'rgatish bosqichi (173)
var battery := 100.0             # telefon quvvati, %
var bat_warned := false
var phone_wall := 0              # fon rasmi (162)
var phone_case := 0              # g'ilof rangi
var skills := {"drive": 0.0, "stamina": 0.0, "trade": 0.0}   # ko'nikma tajribasi (69)
var car_docs := {}               # mashina -> {"tex","osago","kasko","retry": amal qiladigan oxirgi kun} (1087, 1088)
var tyres := {}                  # mashina -> "yozgi" / "qishki" / "eski" (1049, vulkanizatsiyada almashtiriladi)
var parts := {}                  # mashina -> {"hl": singan faralar 0..2, "tl": orqa chiroqlar 0..2} (1077)
var dirt := {}                   # mashina iflosligi 0..1, mashina indeksi bo'yicha (118)
var mood := 65.0                 # kayfiyat 0..100 (278)
var weight := 75.0               # vazn, kg (269)
var hair_days := 0               # soch o'sishi (270)
var beard_days := 0
var clothes_dirt := 0.0          # kiyim iflosligi (272)
var home_clean := 0.8            # uy tozaligi (277)
var look := {}                   # kiyim: shirt, pants, hat
var hero := {}                   # Ko'zgu: yuz, soch, gavda, kiyim, ism (hero.gd). Bo'sh = eski saqlash
var properties: Array = []       # kvartiralar (215)
var business := {}               # biznes: id -> daraja (216)
var followers := 0               # blog obunachilari (348)
var key_lost := false            # (346)
var alarm := false               # (347)
var gang_rep := {}               # to'da nomi -> obro' (287)
var agent := false               # maxfiy agent yo'li (295)
var agent_info := 0

func _init() -> void:
	for i in CarFactory.SPECS.size():
		fuel[i] = float(CarFactory.SPECS[i]["tank"]) * 0.6
		health[i] = 100.0
		tuning[i] = {}
	messages = [
		{"from": "Do'stingiz", "text": "Toshkentga xush kelibsiz! Avval Davlat xizmatlari markaziga borib pasport oling (xaritada ko'k belgi)."},
		{"from": "Do'stingiz", "text": "Pasport bo'lsa, Mobil aloqa do'konidan SIM karta oling. Ish buyurtmalari telefonga keladi."},
		{"from": "Do'stingiz", "text": "Guvohnomasiz haydash qonunga zid: militsiya ko'rsa jarima. Avtomaktabda imtihon topshiring."},
	]

const UNTAXED := ["Promokod", "Kredit", "Sovg'a", "Valyuta", "Jarima", "Sug'urta", "Sotildi"]

func add_money(sum: int, text: String) -> void:
	money += sum
	if sum >= 1000:
		Sound.ui("cash", -9.0)
	if sum > 0:
		var taxed := true
		for u in UNTAXED:
			if text.begins_with(u):
				taxed = false
		if taxed:
			tax_due += int(sum * 0.12)
	bank_log.push_front({"text": text, "sum": sum})
	if bank_log.size() > 30:
		bank_log.pop_back()

func message(from: String, text: String) -> void:
	text = preload("res://scripts/lang.gd").g(text)
	messages.push_front({"from": from, "text": text})
	if messages.size() > 40:
		messages.pop_back()
	message_added.emit(from, text)

func tune(i: int) -> Dictionary:
	return tuning.get(i, {})

static func path(s: int) -> String:
	return "user://slot%d.cfg" % s

## Saqlanadigan kalitlar: yuklashda faqat shular o'rnatiladi (boshqa kalit yoki obyekt e'tiborsiz).
const SAVE_KEYS := ["money", "passport", "sim", "phone_number", "licence", "owned", "car", "fuel", "health", "tuning", "hour", "day", "messages", "bank_log", "stats", "car_pos", "car_heading", "player_pos", "saved_at", "promos", "fines", "hunger", "energy", "plate", "price_k", "usd", "loan", "bills", "unpaid", "tax_due", "tax_late", "fine_day", "licence_back", "strikes", "sick", "daily", "dailies", "achievements", "rep", "last_login", "streak", "oil", "flat", "furniture", "pet", "impounded", "impound_permit", "impound_day", "tut", "mission", "life_path", "collected", "districts_done", "secret_done", "battery", "phone_wall", "phone_case", "skills", "dirt", "mood", "weight", "hair_days", "beard_days", "clothes_dirt", "home_clean", "look", "properties", "business", "followers", "key_lost", "alarm", "gang_rep", "agent", "agent_info", "prison", "on_foot", "map_ver", "car_locked", "story_ver", "id_card", "hp", "fridge", "grades", "shift", "odo", "seen_dist", "hero", "parts", "tyres", "car_docs"]

func save(s := -1) -> void:
	if s > 0:
		slot = s
	var cf := ConfigFile.new()
	saved_at = Time.get_datetime_string_from_system(false, true)
	for k in SAVE_KEYS:
		cf.set_value("g", k, get(k))
	cf.set_value("g", "save_ver", 2)
	# avval vaqtinchalik faylga, keyin almashtirish: yozish paytida o'chsa slot buzilmaydi
	var tmp := path(slot) + ".tmp"
	if cf.save(tmp) == OK:
		var d := DirAccess.open("user://")
		if d:
			if FileAccess.file_exists(path(slot)):
				d.rename(path(slot).get_file(), path(slot).get_file() + ".bak")
			d.rename(tmp.get_file(), path(slot).get_file())
	else:
		cf.save(path(slot))

func load_slot(s: int) -> bool:
	var cf := ConfigFile.new()
	if cf.load(path(s)) != OK:
		# asosiy fayl buzilgan bo'lsa zaxira nusxadan
		if cf.load(path(s) + ".bak") != OK:
			return false
	slot = s
	for k in cf.get_section_keys("g"):
		if not (k in SAVE_KEYS):
			continue
		var v = cf.get_value("g", k)
		var want := typeof(get(k))
		var got := typeof(v)
		if got == TYPE_OBJECT or got == TYPE_CALLABLE or got == TYPE_SIGNAL:
			continue
		var num := (want in [TYPE_INT, TYPE_FLOAT]) and (got in [TYPE_INT, TYPE_FLOAT])
		if want != got and not num and want != TYPE_NIL:
			continue
		set(k, v)
	if int(story_ver) < 2:
		# v0.9.5: syujet boshiga "Avtomaktab" va "Birinchi mashina" qo'shildi, eski "Guvohnoma" olib tashlandi
		var mi := int(mission)
		if mi >= 12:
			mission = mi + 1
		elif mi == 11:
			mission = 13
		elif mi >= 2:
			mission = mi + 2
		story_ver = 2
	if int(story_ver) < 3:
		# v0.9.57: Shayxontohur boshlanishi: "Birinchi avtobus" (2) va "Metroda parkka" (4) qo'shildi
		var mj := int(mission)
		if mj == 2:
			mission = 3
		elif mj >= 3:
			mission = mj + 2
		story_ver = 3
	return true

static func slot_info(s: int) -> String:
	var cf := ConfigFile.new()
	if cf.load(path(s)) != OK:
		return ""
	return "%s so'm · %s" % [str(cf.get_value("g", "money", 0)), str(cf.get_value("g", "saved_at", ""))]
