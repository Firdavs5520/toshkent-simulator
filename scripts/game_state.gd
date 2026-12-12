extends RefCounted
## O'yinchi holati: pul, hujjatlar, mashinalar, xabarlar. 3 ta saqlash joyi.

const CarFactory = preload("res://scripts/car_factory.gd")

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
var messages: Array = []         # [{from, text}]
var bank_log: Array = []         # [{text, sum}]
var stats := {"taxi": 0, "delivery": 0, "damoq": 0, "ambulance": 0, "wedding": 0, "fines": 0, "prison": 0}
var car_pos := Vector3(60, 0, -258)
var car_heading := 0.0
var player_pos := Vector3(60, 0, -262)
var saved_at := ""
var promos: Array = []          # ishlatilgan promokodlar
var fines: Array = []           # [{text, sum}]
var hunger := 100.0             # 0..100, 0 = hushdan ketish
var energy := 100.0             # 0..100
var plate := ""                 # o'yinchi mashinasi raqami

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

func add_money(sum: int, text: String) -> void:
	money += sum
	bank_log.push_front({"text": text, "sum": sum})
	if bank_log.size() > 30:
		bank_log.pop_back()

func message(from: String, text: String) -> void:
	messages.push_front({"from": from, "text": text})
	if messages.size() > 40:
		messages.pop_back()

func tune(i: int) -> Dictionary:
	return tuning.get(i, {})

static func path(s: int) -> String:
	return "user://slot%d.cfg" % s

func save(s := -1) -> void:
	if s > 0:
		slot = s
	var cf := ConfigFile.new()
	saved_at = Time.get_datetime_string_from_system(false, true)
	for k in ["money", "passport", "sim", "phone_number", "licence", "owned", "car", "fuel", "health", "tuning", "hour", "day", "messages", "bank_log", "stats", "car_pos", "car_heading", "player_pos", "saved_at", "promos", "fines", "hunger", "energy", "plate"]:
		cf.set_value("g", k, get(k))
	cf.save(path(slot))

func load_slot(s: int) -> bool:
	var cf := ConfigFile.new()
	if cf.load(path(s)) != OK:
		return false
	slot = s
	for k in cf.get_section_keys("g"):
		set(k, cf.get_value("g", k))
	return true

static func slot_info(s: int) -> String:
	var cf := ConfigFile.new()
	if cf.load(path(s)) != OK:
		return ""
	return "%s so'm · %s" % [str(cf.get_value("g", "money", 0)), str(cf.get_value("g", "saved_at", ""))]
