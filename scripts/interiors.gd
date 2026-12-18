extends Node
const SpikeLog = preload("res://scripts/spike_log.gd")
## Kiriladigan binolar (xarita ro'yxati 45-62, 79, 129-139): har xizmat joyining ichki xonasi.
## "Doiraga kirib E bosish" o'rniga: eshikdan kirasiz, ichkarida xodimlar va odamlar, ish bosqichma-bosqich.
## Davlat xizmatlari markazi: qo'riqchi, navbat terminali, tablo, oyna, anketa, boj, surat, barmoq izi,
## imzo, chop etish, ID karta (JShShIR bilan). SIM do'koni: ID tekshiruvi, raqam tanlash, shartnoma.
## Avtomaktab: qabulxona, kompyuterda nazariy test. Kafelar: stolga o'tirasiz, ofitsiant keladi yoki
## kassada buyurtma, ovqat stolga keladi, keyin hisob. Boshqa joylar: xodim bilan gaplashib xizmat.
## Xonalar shahardan uzoqda (x = 16 km) quriladi, faqat ichkarida bo'lganda xotirada turadi.

const UI = preload("res://scripts/ui_kit.gd")
const Humanoid = preload("res://scripts/humanoid.gd")
const Sound = preload("res://scripts/sound.gd")
const SignPad = preload("res://scripts/sign_pad.gd")
const MetroStation = preload("res://scripts/metro_station.gd")
const HomeFlat = preload("res://scripts/home_flat.gd")
const ShayxRooms = preload("res://scripts/shayx_rooms.gd")
const CarPlaces = preload("res://scripts/car_places.gd")
const ServiceFlows = preload("res://scripts/service_flows.gd")
const RivierMall = preload("res://scripts/rivier_mall.gd")

const BASE := Vector3(16000, 0, 16000)
const H := 4.2
const PRICE_NICE := 200000
const QUEUE_STEP := 3.5           # tablo har necha soniyada keyingi raqamni chaqiradi
const PRINT_T := 6.0              # ID karta chop etilishi
const FINGER_T := 1.5             # barmoq izi uchun E ni bosib turish

## id -> t: nomi, k: turi, w/d: o'lcham (m), h: ish vaqti [ochiladi, yopiladi], slot: joyi
const ROOMS := {
	"dxm": {"t": "Davlat xizmatlari markazi", "k": "dxm", "w": 22.0, "d": 18.0, "h": [8, 20], "slot": 0},
	"sim": {"t": "\"Aloqa+\" mobil aloqa do'koni", "k": "sim", "w": 12.0, "d": 10.0, "h": [9, 21], "slot": 1},
	"school": {"t": "Avtomaktab", "k": "school", "w": 16.0, "d": 14.0, "h": [8, 19], "slot": 2},
	"choyxona": {"t": "Choyxona \"Chinor\"", "k": "cafe", "w": 16.0, "d": 14.0, "h": [6, 24], "slot": 3},
	"osh": {"t": "Osh markazi", "k": "cafe", "w": 18.0, "d": 14.0, "h": [7, 22], "slot": 4},
	"kabob": {"t": "Kabobxona \"Olov\"", "k": "cafe", "w": 14.0, "d": 12.0, "h": [10, 24], "slot": 5},
	"fastfud": {"t": "Fast-fud \"Tez\"", "k": "counter", "w": 14.0, "d": 12.0, "h": [8, 24], "slot": 6},
	"somsa": {"t": "Tandir somsa", "k": "counter", "w": 10.0, "d": 9.0, "h": [6, 21], "slot": 7},
	"post": {"t": "Pochta bo'limi", "k": "service", "w": 12.0, "d": 10.0, "h": [8, 18], "slot": 8, "who": "Pochtachi",
		"line": "Assalomu alaykum! Posilka, xat yoki to'lov?"},
	"hospital": {"t": "Shahar kasalxonasi · Qabulxona", "k": "service", "w": 16.0, "d": 12.0, "h": [0, 24], "slot": 9, "who": "Shifokor",
		"line": "Navbatchi shifokor shu yerda. Qayeringiz og'riyapti?"},
	"police": {"t": "Ichki ishlar bo'limi", "k": "service", "w": 14.0, "d": 11.0, "h": [0, 24], "slot": 10, "who": "Leytenant",
		"line": "Navbatchi qism. Ariza, jarima yoki jarima maydonchasidagi mashina?"},
	"kiyim": {"t": "Kiyim do'koni", "k": "service", "w": 14.0, "d": 11.0, "h": [9, 21], "slot": 11, "who": "Sotuvchi",
		"line": "Xush kelibsiz! Yangi kolleksiya keldi, kiyib ko'ring."},
	"sartarosh": {"t": "Sartaroshxona", "k": "service", "w": 11.0, "d": 9.0, "h": [8, 20], "slot": 12, "who": "Usta",
		"line": "Kel, uka, o'tir. Qanaqa qilamiz: kalta yoki modniy?"},
	"sport": {"t": "Sport zali", "k": "service", "w": 18.0, "d": 14.0, "h": [6, 23], "slot": 13, "who": "Murabbiy",
		"line": "Avval isinib ol, keyin boshlaymiz!"},
	"kino": {"t": "Kinoteatr", "k": "service", "w": 16.0, "d": 12.0, "h": [10, 24], "slot": 14, "who": "Kassir",
		"line": "Qaysi seansga? Bugun yangi film bor."},
	"metro": {"t": "Metro", "k": "metro", "w": 21.0, "d": 112.0, "h": [5, 24], "slot": 15},
	"home": {"t": "Uyingiz", "k": "home", "w": 9.6, "d": 10.5, "h": [0, 24], "slot": 16},
	"chorsu_ichi": {"t": "Chorsu bozori (gumbaz ichi)", "k": "chorsu", "w": 40.0, "d": 40.0, "h": [5, 19], "slot": 17},
	"nonvoy": {"t": "Tandir non (guzar)", "k": "nonvoy", "w": 10.0, "d": 9.0, "h": [5, 20], "slot": 18},
	"guzar_choy": {"t": "Guzar choyxonasi", "k": "guzar_choy", "w": 14.0, "d": 12.0, "h": [6, 23], "slot": 19},
	# mashina xizmati (car_places.gd, haydash threadi): OSM car_repair / car_wash joylarida
	"tuning": {"t": "Avtoservis \"Usta Bahrom\"", "k": "car_place", "w": 14.0, "d": 16.0, "h": [8, 20], "slot": 20},
	"moyka": {"t": "Avtomoyka \"Toza\"", "k": "car_place", "w": 10.0, "d": 14.0, "h": [7, 23], "slot": 21},
	"texkorik": {"t": "Texnik ko'rik markazi \"Ishonch\"", "k": "car_place", "w": 16.0, "d": 18.0, "h": [8, 18], "slot": 22},
	# "Rivier" savdo markazi ichi (rivier_mall.gd, binolar threadi): tashqi bino osm_landmarks "sohil"
	"rivier": {"t": "\"Rivier\" savdo markazi", "k": "rivier", "w": 40.0, "d": 34.0, "h": [10, 22], "slot": 23},
}

const MONTHS := ["yanvar", "fevral", "mart", "aprel", "may", "iyun", "iyul", "avgust", "sentabr", "oktabr", "noyabr", "dekabr"]
const BIRTH_PLACES := ["Toshkent sh., Chilonzor tumani", "Toshkent sh., Yunusobod tumani", "Toshkent sh., Mirzo Ulug'bek tumani",
	"Toshkent sh., Shayxontohur tumani", "Samarqand viloyati", "Farg'ona viloyati", "Andijon viloyati", "Namangan viloyati",
	"Buxoro viloyati", "Qashqadaryo viloyati", "Surxondaryo viloyati", "Xorazm viloyati", "Qoraqalpog'iston Respublikasi"]

const Glass = preload("res://scripts/glass.gd")
const Lang = preload("res://scripts/lang.gd")
var main
var inside := ""                  # hozirgi xona id, tashqarida ""
var room: Node3D
var origin := Vector3.ZERO
var ret_pos := Vector3.ZERO       # kirgan eshik oldi (saqlash va xarita shu nuqtani ko'radi)
var ret_facing := 0.0
var spots: Array = []             # {p: Vector3, r: float, t: String|Callable, cb: Callable}
var seats: Array = []             # {p: Vector3, yaw: float, free: bool, table: Vector3, kind: String}
var npcs := {}                    # nom -> Node3D
var seated := false
var flow = null                   # sartarosh/kiyim/sport qadamma-qadam jarayoni (service_flows.gd)
var lock := false                 # surat/barmoq paytida harakat yo'q
var panel_open := false
var instant := false              # sinov: kutishlar va qorong'ilashish yo'q
var no_auto_enter := false        # sinov: missiyadan keyin avtomatik kirmaslik
var dx := {}                      # DXM jarayoni
var cafe := {}                    # kafe jarayoni
var _school_paid := false
var _seat: Dictionary = {}
var _near: Dictionary = {}
var _near_seat: Dictionary = {}
var _busy := false
var _bound := 0.0
var _hold := 0.0
var _paid_card := false           # oxirgi to'lov kartadan (animatsiya uchun)
var _rng := RandomNumberGenerator.new()
var _layer: CanvasLayer
var _ui: Control
var _panel: Control
var _ticket_l: Control           # navbat tablosi: shisha karta o'ng tomonda (shisha maslahati 88)
var _tk_mine: Label
var _tk_now: Label
var _tk_note: Label
var _tk_pane
var _count_l: Label
var _flash: ColorRect
var _board: Label3D
var _mats := {}
var _ent_t := 0.0
var ceilings: Array = []      # shiftlar (reja suratida yashiriladi)
var annex_rooms: Array = []   # [{"label", "c": Vector3 (mahalliy markaz), "size": Vector2, "door": Vector3}]
var _annex: Array = []        # joriy xonaning yon qanotlari (ANNEX dan)
var entrances := {}      # id -> {"door": Vector3, "n": Vector3, "node": Node3D}
var metro: Node3D = null      # metro bekati (metro_station.gd), faqat ichkarida
var metro_idx := 0            # qaysi bekatga kiryapmiz (city.metro indeksi)
var _close_st := 0            # yopilish: 0 yo'q, 1 ogohlantirildi, 2 chiroq o'chdi (chiqarilmoqda)
var _close_t := 0.0
var focus: Node3D = null       # suratga olish uchun asosiy ishchi (oshpaz, somsapaz)

## Kirish rangi va peshlavha rangi (har joyning o'z ko'rinishi).
const ENT_STYLE := {
	"dxm": [Color(0.05, 0.38, 0.55), Color.WHITE], "sim": [Color(0.0, 0.62, 0.38), Color.WHITE],
	"school": [Color(0.1, 0.25, 0.6), Color(1.0, 0.85, 0.2)], "choyxona": [Color(0.55, 0.12, 0.1), Color(1.0, 0.86, 0.45)],
	"osh": [Color(0.75, 0.35, 0.05), Color.WHITE], "kabob": [Color(0.6, 0.08, 0.05), Color(1.0, 0.8, 0.3)],
	"fastfud": [Color(0.85, 0.12, 0.1), Color(1.0, 0.9, 0.2)], "somsa": [Color(0.5, 0.28, 0.1), Color(1.0, 0.92, 0.7)],
	"post": [Color(0.05, 0.25, 0.6), Color(1.0, 0.8, 0.1)], "hospital": [Color(0.95, 0.95, 0.95), Color(0.8, 0.1, 0.1)],
	"police": [Color(0.08, 0.15, 0.4), Color.WHITE], "kiyim": [Color(0.12, 0.12, 0.14), Color(0.95, 0.9, 0.8)],
	"sartarosh": [Color(0.12, 0.12, 0.14), Color(0.9, 0.2, 0.2)], "sport": [Color(0.1, 0.1, 0.12), Color(1.0, 0.45, 0.1)],
	"kino": [Color(0.3, 0.05, 0.25), Color(1.0, 0.8, 0.25)],
	"chorsu_ichi": [Color(0.08, 0.32, 0.58), Color(1.0, 0.9, 0.55)], "nonvoy": [Color(0.55, 0.32, 0.12), Color(1.0, 0.92, 0.7)],
	"guzar_choy": [Color(0.1, 0.4, 0.35), Color(1.0, 0.86, 0.45)],
}
static var _tex := {}

func setup(m) -> void:
	main = m
	_rng.randomize()
	_layer = CanvasLayer.new()
	_layer.layer = 7
	add_child(_layer)
	_ui = Control.new()
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.theme = UI.theme()
	_layer.add_child(_ui)
	_ticket_l = _build_ticket_card()
	_ticket_l.visible = false
	_ui.add_child(_ticket_l)
	_count_l = UI.title("", 140, Color.WHITE)
	_count_l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_count_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UI.anchor(_count_l, 0.5, 0.78, 0.5, 0.78, -200, -100, 200, 100)
	_count_l.visible = false
	_ui.add_child(_count_l)
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_flash)

func has_room(id: String) -> bool:
	return ROOMS.has(id)

func title(id: String) -> String:
	if id == "metro" and main and metro_idx < main.city.metro.size():
		return "Metro · " + String(main.city.metro[metro_idx][0])
	return String(ROOMS[id]["t"]) if ROOMS.has(id) else id

## Metroda boshqa bekatga yetib kelganda: eski bekat o'chadi, yangisi o'z uslubida quriladi.
func rebuild_metro(i: int) -> void:
	for c in room.get_children():
		c.queue_free()
	spots.clear()
	seats.clear()
	npcs.clear()
	metro_idx = i
	_build("metro")
	metro.stage = "arrived"

## Ish vaqti ichidami (h = [ochiladi, yopiladi], soatlarda).
func is_open(id: String) -> bool:
	var h: Array = ROOMS[id]["h"]
	var hr: float = float(main.state.hour)
	return hr >= float(h[0]) and hr < float(h[1])

## Eshik oldidagi yozuv (tashqarida).
func door_prompt(id: String) -> String:
	if main.mode == "car":
		return "F: Mashinadan tushing · %s" % title(id)
	if not is_open(id):
		return "E: %s yopiq, %02d:00 da ochiladi · kutish" % [title(id), int(ROOMS[id]["h"][0])]
	return "E: Ichkariga kirish · " + title(id)

# ---------- kirish va chiqish ----------

func enter(id: String) -> bool:
	if inside != "" or _busy or not ROOMS.has(id):
		return false
	if main.mode != "foot":
		main.hud.toast("Avval mashinadan tushing", Color(1, 0.6, 0.3))
		return false
	if int(main.police.wanted) > 0:
		main.hud.toast("Qidiruvdasiz: militsiyani uyingizga boshlab bormang" if id == "home" else "Qidiruvdasiz: qo'riqchi ichkariga kiritmaydi", Color(1, 0.45, 0.35))
		return false
	if not is_open(id):
		_wait_open(id)
		return false
	_busy = true
	if main.snd != null:
		main.snd.play("door_open", -6.0)
	_fade(func(): _do_enter(id))
	return true

func _wait_open(id: String) -> void:
	var h0: float = float(ROOMS[id]["h"][0])
	if float(main.state.hour) >= h0:
		main.state.day += 1
	main.state.hour = h0 + 0.05
	main._update_env(true)
	main.hud.toast("Kutdingiz. Soat %02d:00, %s ochildi" % [int(h0), title(id)], UI.CYAN)

func _fade(mid: Callable) -> void:
	if instant or main.cinema == null:
		mid.call()
		return
	var tw: Tween = main.cinema.fade_to(1.0, 0.3)
	tw.finished.connect(func():
		mid.call()
		main.cinema.fade_to(0.0, 0.45), CONNECT_ONE_SHOT)

func _do_enter(id: String) -> void:
	var r: Dictionary = ROOMS[id]
	inside = id
	origin = BASE + Vector3(float(r["slot"]) * 80.0, 0, 0)
	if id == "metro":
		# Jolt yer tekisligi (y=0) ostiga tushib bo'lmaydi: vestibyul tepada, platforma y=0 da
		origin.y += MetroStation.DEPTH
	var f = main.foot
	ret_pos = f.position
	ret_facing = f.facing
	room = Node3D.new()
	room.name = "Interior_" + id
	room.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	main.add_child(room)
	room.position = origin
	spots.clear()
	seats.clear()
	npcs.clear()
	cafe.clear()
	queue.clear()
	cinema_screens.clear()
	doc_rooms.clear()
	police_office = {}
	_close_st = 0
	focus = null
	flow = ServiceFlows.new(self) if ServiceFlows.handles(id) else null
	_build(id)
	if flow:
		flow.build(id, float(r["w"]), float(r["d"]))
	_bound = f.bound
	f.bound = 60000.0
	f.position = origin + Vector3(0, 0.12, 3.4 if id == "dxm" else 1.9)
	f.velocity = Vector3.ZERO
	f.facing = 0.0
	f.model.rotation.y = 0.0
	f.reset_physics_interpolation()
	main._snap_camera()
	_env(true)
	Sound.ui("ui_open", -10.0)
	main.hud.toast(title(id), UI.GOLD)
	_busy = false
	_on_enter(id)

## Ichkarida quyosh, yomg'ir zarrachalari o'chadi, shahar ovozi bo'g'iladi.
func _env(on: bool) -> void:
	main.sun.visible = not on
	if main.weather:
		if main.weather.rain:
			main.weather.rain.visible = not on
		if main.weather.snow:
			main.weather.snow.visible = not on
	if Sound.inst:
		Sound.inst.indoor = on

func leave() -> void:
	if inside == "" or _busy:
		return
	_busy = true
	if main.snd != null:
		main.snd.play("door_close", -6.0)
	_fade(_do_leave)

## Xonani bir necha kadrga bo'lib o'chiradi (master 4): bitta kadrda minglab tugun o'chsa qotish bo'lardi.
## Xona uzoqda (x=16000+), yashiriladi va to'xtatiladi; bolalari har kadr 40 tadan bo'shatiladi.
func _free_wave(n: Node) -> void:
	if n is Node3D:
		(n as Node3D).visible = false
	n.process_mode = Node.PROCESS_MODE_DISABLED
	while is_instance_valid(n) and n.get_child_count() > 0:
		var k := mini(40, n.get_child_count())
		for i in k:
			n.get_child(n.get_child_count() - 1 - i).queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	if is_instance_valid(n):
		n.queue_free()

## Darhol chiqish (amaliy imtihon boshlanganda, sinovda).
func leave_now() -> void:
	if inside != "":
		_do_leave()

func _do_leave() -> void:
	_close_panel()
	if flow:
		flow.on_leave()
		flow = null
	if dx.has("stage") and not String(dx["stage"]) in ["", "done", "have", "ticket"]:
		main.hud.toast("Navbatingiz bekor bo'ldi: keyin qaytadan navbat olasiz", Color(1, 0.7, 0.35))
		dx.clear()
	seated = false
	lock = false
	_seat = {}
	main.free_cam = false
	_count_l.visible = false
	_ticket_l.visible = false
	var f = main.foot
	if _bound > 0.0:
		f.bound = _bound
	f.position = ret_pos + Vector3(0, 0.15, 0)
	f.velocity = Vector3.ZERO
	f.facing = ret_facing + PI
	f.model.rotation.y = f.facing
	Humanoid.prop(f.model, "cup", false)
	_wait_idle(false)
	f.act_t = 0.0
	Humanoid.play(f.model, "Idle")
	f.reset_physics_interpolation()
	if room:
		_free_wave(room)
		room = null
	metro = null
	spots.clear()
	seats.clear()
	npcs.clear()
	cafe.clear()
	queue.clear()
	_board = null
	var was := inside
	inside = ""
	_env(false)
	main._snap_camera()
	_busy = false
	if was != "":
		main.save_game()

# ---------- yozuv va E ----------

func _spot(local: Vector3, r: float, text, cb: Callable) -> Dictionary:
	var s := {"p": origin + local, "r": r, "t": text, "cb": cb}
	spots.append(s)
	return s

## Ichkaridagi eng yaqin harakat yozuvi.
func prompt() -> String:
	if _busy or inside == "":
		return ""
	if seated:
		return _seat_prompt()
	var p: Vector3 = main.foot.position
	_near = {}
	_near_seat = {}
	var bd := INF
	for s in spots:
		var q: Vector3 = s["p"]
		var d := Vector2(p.x - q.x, p.z - q.z).length()
		if d < float(s["r"]) and d < bd:
			bd = d
			_near = s
	if _near.is_empty():
		var sd := 1.1
		for s in seats:
			if not s["free"]:
				continue
			var q: Vector3 = s["p"]
			var d := Vector2(p.x - q.x, p.z - q.z).length()
			if d < sd:
				sd = d
				_near_seat = s
		if not _near_seat.is_empty():
			return "E: " + ("O'tirib kutish" if inside == "dxm" else "O'tirish")
		return ""
	if inside == "dxm" and dx.get("stage", "") == "finger" and _near.get("id", "") == "win":
		return "E ni bosib turing: barmoq izi %d%%" % int(clampf(_hold / FINGER_T, 0.0, 1.0) * 100.0)
	var t = _near["t"]
	return String(t.call()) if t is Callable else String(t)

func interact() -> bool:
	if inside == "":
		return false
	if _busy or panel_open or lock:
		return true
	if seated:
		_seat_interact()
		return true
	prompt()
	if not _near.is_empty():
		(_near["cb"] as Callable).call()
	elif not _near_seat.is_empty():
		sit(_near_seat)
	return true

## Harakat to'xtatilganmi (o'tirgan, surat, panel).
func frozen() -> bool:
	return inside != "" and (seated or lock or _busy)

func _process(delta: float) -> void:
	SpikeLog.begin("interiors:p")
	_sl_process(delta)
	SpikeLog.end()

func _sl_process(delta: float) -> void:
	if main == null or not main.running:
		return
	_ent_t -= delta
	if _ent_t <= 0.0 and inside == "":
		_ent_t = 1.0
		place_entrances()
	if inside == "":
		return
	if inside == "dxm":
		_dxm_tick(delta)
	_close_tick(delta)

## Yopilish vaqti: 15 daqiqa oldin ogohlantirish, keyin chiroqlar o'chadi va xodim kuzatib qo'yadi.
func _close_tick(delta: float) -> void:
	if inside == "" or inside == "home" or _busy or room == null:
		return
	var h1: float = float(ROOMS[inside]["h"][1])
	if float(ROOMS[inside]["h"][0]) <= 0.0 and h1 >= 24.0:
		return
	if _close_st == 0 and is_open(inside) and float(main.state.hour) >= h1 - 0.25:
		_close_st = 1
		main.hud.toast("15 daqiqadan keyin yopiladi", Color(1, 0.75, 0.35))
	elif _close_st < 2 and not is_open(inside) and not lock:
		_close_st = 2
		_close_t = 5.0
		_close_panel()
		for l in room.find_children("*", "Light3D", true, false):
			create_tween().tween_property(l, "light_energy", (l as Light3D).light_energy * 0.12, 1.2)
		if main.snd != null:
			main.snd.play("ui_back", -8.0)
		main.hud.toast("Yopildik! Chiroqlar o'chdi, ertaga %02d:00 da kutamiz" % int(ROOMS[inside]["h"][0]), Color(1, 0.6, 0.3))
	elif _close_st == 2:
		_close_t -= delta
		if _close_t <= 0.0:
			_close_st = 3
			_busy = true
			_fade(func(): _do_leave())

func _unhandled_input(e: InputEvent) -> void:
	if panel_open and e.is_action_pressed("menu"):
		_close_panel()
		get_viewport().set_input_as_handled()

# ---------- materiallar va geometriya ----------

## Protsedura tekstura (bir marta): marmar, terrakota, yog'och, oq kafel, gilam.
static func _tile_tex(kind: String) -> ImageTexture:
	if _tex.has(kind):
		return _tex[kind]
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var nz := FastNoiseLite.new()
	nz.seed = hash(kind)
	nz.frequency = 0.03
	var rg := RandomNumberGenerator.new()
	rg.seed = hash(kind) + 7
	var tiles := {"marble": 2, "terra": 4, "white": 4, "wood": 4, "carpet": 1}.get(kind, 2) as int
	var tp := n / tiles
	var tint: Array = []
	for i in tiles * tiles:
		tint.append(rg.randf_range(-0.04, 0.04))
	for y in n:
		for x in n:
			var c := Color()
			var tx := x / tp
			var ty := y / tp
			var nv := nz.get_noise_2d(float(x), float(y))
			match kind:
				"marble":
					var v := 0.86 + float(tint[ty * tiles + tx]) - (0.12 if absf(nv) < 0.035 else 0.0) + nv * 0.03
					c = Color(v, v * 0.985, v * 0.95)
					if x % tp < 1 or y % tp < 1:
						c = Color(0.6, 0.6, 0.58)
				"terra":
					var v := float(tint[ty * tiles + tx]) + nv * 0.05
					c = Color(0.63 + v, 0.34 + v * 0.7, 0.21 + v * 0.5)
					if x % tp < 2 or y % tp < 2:
						c = Color(0.8, 0.74, 0.64)
				"white":
					var v := 0.93 + float(tint[ty * tiles + tx]) * 0.4 + nv * 0.015
					c = Color(v, v, v * 0.99)
					if x % tp < 1 or y % tp < 1:
						c = Color(0.72, 0.73, 0.74)
				"wood":
					var col := x / (n / 4)
					var row := (y + (col % 2) * (n / 4)) / (n / 2)
					var v := float(tint[(col * 3 + row) % tint.size()]) + sin(float(x) * 0.9 + nv * 9.0) * 0.025
					c = Color(0.46 + v, 0.31 + v * 0.8, 0.19 + v * 0.5)
					if x % (n / 4) < 1 or (y + (col % 2) * (n / 4)) % (n / 2) < 1:
						c = Color(0.25, 0.16, 0.1)
				_:
					var v := 0.5 + nv * 0.12 + rg.randf_range(-0.05, 0.05)
					c = Color(0.42 * v * 2.0, 0.08 * v * 2.0, 0.12 * v * 2.0)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_tex[kind] = t
	return t

## Material (keshlanadi). tex: tekstura turi, tile: bitta tekstura necha metrni qoplaydi.
func _m(c: Color, rough := 0.85, metal := 0.0, tex := "", tile := 1.2, emit := 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%s|%.2f|%.2f" % [c.to_html(), rough, metal, tex, tile, emit]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if tex != "":
		m.albedo_texture = _tile_tex(tex)
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE / tile
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	if c.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats[key] = m
	return m

func _box(size: Vector3, pos: Vector3, mat: Material, collide := true, parent: Node3D = null) -> MeshInstance3D:
	var p: Node3D = parent if parent else room
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if collide and size.y < H * 0.8 and size.x < 6.0 and size.z < 6.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		sb.add_child(cs)
		sb.position = pos
		p.add_child(sb)
	return mi

func _cyl(r: float, h: float, pos: Vector3, mat: Material, collide := false, parent: Node3D = null, r2 := -1.0) -> MeshInstance3D:
	var p: Node3D = parent if parent else room
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r if r2 < 0.0 else r2
	cm.height = h
	cm.radial_segments = 18
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if collide else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = maxf(r, cm.bottom_radius)
		sh.height = h
		cs.shape = sh
		sb.add_child(cs)
		sb.position = pos
		p.add_child(sb)
	return mi

func _ball(r: float, pos: Vector3, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var p: Node3D = parent if parent else room
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 14
	sm.rings = 8
	mi.mesh = sm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(mi)
	return mi

## Devordagi yozuv. yaw: yozuv qaragan tomon (0 = +z, PI = -z, PI/2 = +x).
func _sign(text: String, pos: Vector3, size := 64, col := Color.WHITE, yaw := PI, title_font := true, parent: Node3D = null) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UI.title_font() if title_font else UI.body_font()
	l.font_size = size
	l.pixel_size = 0.004
	l.modulate = col
	l.outline_size = 0
	l.position = pos
	l.rotation.y = yaw
	l.double_sided = false
	l.shaded = false
	(parent if parent else room).add_child(l)
	return l

func _light(pos: Vector3, energy := 1.0, rng := 9.0, col := Color(1.0, 0.94, 0.84), shadow := false) -> void:
	var o := OmniLight3D.new()
	o.position = pos
	o.light_energy = energy
	o.omni_range = rng
	o.light_color = col
	o.shadow_enabled = shadow and main != null and main.settings != null and int(main.settings.data.get("quality", 2)) >= 2
	o.shadow_bias = 0.06
	room.add_child(o)

## Xona qobig'i: pol, shift, devorlar, panel, eshik, derazalar, chiroqlar.
func _shell(w: float, d: float, wall: Color, wains: Color, floor_tex: String, floor_c := Color.WHITE, tile := 1.2, light_c := Color(1.0, 0.94, 0.84)) -> void:
	var wm := _m(wall, 0.9)
	_box(Vector3(w + 0.4, 0.2, d + 0.4), Vector3(0, -0.1, d / 2.0), _m(floor_c, 0.35 if floor_tex in ["marble", "white"] else 0.8, 0.0, floor_tex, tile))
	ceilings.append(_box(Vector3(w + 0.4, 0.2, d + 0.4), Vector3(0, H + 0.1, d / 2.0), _m(Color(0.93, 0.93, 0.9), 0.95)))
	_box(Vector3(w + 0.4, H, 0.2), Vector3(0, H / 2.0, d + 0.1), wm)
	_box(Vector3(w + 0.4, H, 0.2), Vector3(0, H / 2.0, -0.1), wm)
	var pm := _m(wains, 0.6)
	var trim := _m(wains.darkened(0.35), 0.5)
	for sx in [-1.0, 1.0]:
		var gz := _side_door(sx)
		# yon devor, panel, plintus: yon qanotga eshik o'rni bo'lsa, bo'laklab
		_zwall(sx * (w / 2.0 + 0.1), 0.2, 0.0, d, gz, H, wm, true)
		_zwall(sx * (w / 2.0 - 0.02), 0.04, 0.0, d, gz, 1.1, pm, false)
		_zwall(sx * (w / 2.0 - 0.045), 0.03, 0.0, d, gz, 0.06, trim, false, 1.09)
		if gz >= 0.0:
			_door_casing(Vector3(sx * (w / 2.0 - 0.03), 0, gz), sx, wains.darkened(0.2))
	_box(Vector3(w, 1.1, 0.04), Vector3(0, 0.55, d - 0.02), pm, false)
	_box(Vector3(w, 1.1, 0.04), Vector3(0, 0.55, 0.02), pm, false)
	for z in [0.045, d - 0.045]:
		_box(Vector3(w, 0.06, 0.03), Vector3(0, 1.12, z), trim, false)
	# eshik: tashqari ko'rinishi, shisha, ramka, tutqich, CHIQISH yozuvi
	var night: float = clampf(float(main.nt), 0.0, 1.0)
	var view := _view_mat(night > 0.5)
	var fr := _m(Color(0.2, 0.21, 0.23), 0.4, 0.6)
	_quad(Vector2(1.9, 2.5), Vector3(0, 1.25, 0.012), view, 0.0)
	var glass := _m(Color(0.75, 0.85, 0.9, 0.18), 0.04, 0.3)
	_box(Vector3(1.9, 2.5, 0.02), Vector3(0, 1.25, 0.05), glass, false)
	_box(Vector3(0.1, 2.62, 0.14), Vector3(-0.99, 1.31, 0.07), fr, false)
	_box(Vector3(0.1, 2.62, 0.14), Vector3(0.99, 1.31, 0.07), fr, false)
	_box(Vector3(2.08, 0.12, 0.14), Vector3(0, 2.62, 0.07), fr, false)
	_box(Vector3(0.06, 2.5, 0.08), Vector3(0, 1.25, 0.07), fr, false)
	_box(Vector3(1.9, 0.14, 0.06), Vector3(0, 0.07, 0.07), fr, false)
	var steel := _m(Color(0.78, 0.79, 0.8), 0.25, 0.9)
	for hx in [-0.12, 0.12]:
		_box(Vector3(0.03, 0.55, 0.03), Vector3(hx, 1.1, 0.16), steel, false)
		_box(Vector3(0.03, 0.03, 0.09), Vector3(hx, 1.36, 0.12), steel, false)
		_box(Vector3(0.03, 0.03, 0.09), Vector3(hx, 0.84, 0.12), steel, false)
	_box(Vector3(2.6, 0.02, 1.3), Vector3(0, 0.011, 0.75), _m(Color(0.45, 0.43, 0.42), 0.95), false)  # eshik oldi gilamchasi
	_box(Vector3(0.7, 0.22, 0.04), Vector3(0, 2.95, 0.08), _m(Color(0.1, 0.75, 0.35), 0.5, 0.0, "", 1.0, 2.2), false)
	_sign("CHIQISH", Vector3(0, 2.95, 0.105), 34, Color.WHITE, 0.0)
	_spot(Vector3(0, 0, 0.9), 1.3, "E: Chiqish", leave)
	# derazalar (yon devorlarda): chuqur rom, tashqari ko'rinishi, jalyuzi, deraza tokchasi
	var sill := _m(Color(0.92, 0.92, 0.9), 0.4)
	var slat := _m(Color(0.93, 0.92, 0.88), 0.6)
	var nwin := int(d / 4.5)
	for i in nwin:
		var z := (float(i) + 0.75) * d / float(nwin + 0.5)
		for s in [-1.0, 1.0]:
			if _side_door(s) >= 0.0:
				continue
			var x: float = s * (w / 2.0 - 0.01)
			_quad(Vector2(2.0, 1.7), Vector3(x, 2.25, z), view, -s * PI / 2.0)
			_box(Vector3(0.02, 1.7, 2.0), Vector3(x - s * 0.04, 2.25, z), glass, false)
			# chuqurlik: devor qalinligi (ichkariga chiqib turgan qirralar)
			_box(Vector3(0.22, 0.1, 2.2), Vector3(x - s * 0.1, 1.35, z), sill, false)
			_box(Vector3(0.18, 0.08, 2.2), Vector3(x - s * 0.09, 3.14, z), fr, false)
			_box(Vector3(0.18, 1.8, 0.08), Vector3(x - s * 0.09, 2.25, z - 1.06), fr, false)
			_box(Vector3(0.18, 1.8, 0.08), Vector3(x - s * 0.09, 2.25, z + 1.06), fr, false)
			_box(Vector3(0.05, 1.7, 0.05), Vector3(x - s * 0.05, 2.25, z), fr, false)
			# jalyuzi: yuqori qismi yopiq, pastda ochiq (har xil balandlikda)
			var drop := 0.35 + 0.45 * float((i * 7 + int(s + 1.0) * 3) % 4) / 3.0
			var nsl := int(drop / 0.06)
			for k in nsl:
				var sl := _box(Vector3(0.012, 0.045, 1.96), Vector3(x - s * 0.13, 3.06 - float(k) * 0.06, z), slat, false)
				sl.rotation.z = s * 0.5
			_box(Vector3(0.04, 0.05, 2.0), Vector3(x - s * 0.13, 3.08 - drop, z), slat, false)
	# shift chiroqlari: ramkali panel (diffuzor) + nuqta chiroq; asosiysi soya tashlaydi
	var lp := _m(light_c, 0.5, 0.0, "", 1.0, 1.4)
	var lframe := _m(Color(0.86, 0.86, 0.85), 0.5, 0.3)
	var nx := maxi(1, int(round(w / 6.0)))
	var nzc := maxi(1, int(round(d / 6.0)))
	var first := true
	for ix in nx:
		for iz in nzc:
			var x := (float(ix) + 0.5) * w / float(nx) - w / 2.0
			var z := (float(iz) + 0.5) * d / float(nzc)
			_box(Vector3(1.26, 0.05, 1.26), Vector3(x, H - 0.025, z), lframe, false)
			_box(Vector3(1.12, 0.02, 1.12), Vector3(x, H - 0.055, z), lp, false)
			for g in [-0.28, 0.0, 0.28]:
				_box(Vector3(1.12, 0.03, 0.02), Vector3(x, H - 0.07, z + g), lframe, false)
				_box(Vector3(0.02, 0.03, 1.12), Vector3(x + g, H - 0.07, z), lframe, false)
			_light(Vector3(x, H - 0.5, z), 1.0, maxf(w, d) * 0.6, light_c, first)
			first = false
	# shift bilan devor orasidagi karniz
	var cm := _m(Color(0.95, 0.95, 0.93), 0.8)
	for z in [0.06, d - 0.06]:
		_box(Vector3(w, 0.12, 0.12), Vector3(0, H - 0.06, z), cm, false)
	for x in [-w / 2.0 + 0.06, w / 2.0 - 0.06]:
		_box(Vector3(0.12, 0.12, d), Vector3(x, H - 0.06, d / 2.0), cm, false)

## Tekis yuza (deraza ortidagi ko'cha ko'rinishi uchun). yaw: yuzaning qaragan tomoni.
func _quad(size: Vector2, pos: Vector3, mat: Material, yaw: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	mi.mesh = qm
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	room.add_child(mi)
	return mi

## Deraza ortidagi ko'rinish: osmon, panel uylar, daraxtlar (kun/tun).
func _view_mat(night: bool) -> StandardMaterial3D:
	var key := "view_%s" % night
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = _view_tex(night)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.albedo_color = Color(1, 1, 1) if not night else Color(0.9, 0.9, 1.0)
	_mats[key] = m
	return m

static func _view_tex(night: bool) -> ImageTexture:
	var key := "view_%s" % night
	if _tex.has(key):
		return _tex[key]
	var W := 384
	var Hh := 320
	var img := Image.create(W, Hh, false, Image.FORMAT_RGB8)
	var rg := RandomNumberGenerator.new()
	rg.seed = 4242
	var top := Color(0.42, 0.62, 0.9) if not night else Color(0.02, 0.03, 0.08)
	var hor := Color(0.86, 0.9, 0.95) if not night else Color(0.12, 0.1, 0.16)
	for y in Hh:
		var c := top.lerp(hor, clampf(float(y) / (Hh * 0.62), 0.0, 1.0))
		for x in W:
			img.set_pixel(x, y, c)
	# uzoqda masjid gumbazi va minora (Hazrati Imom tomon), feruza gumbaz
	var mx := rg.randi_range(int(W * 0.25), int(W * 0.75))
	var mb := int(Hh * 0.68)
	var dome := Color(0.2, 0.62, 0.66).lerp(hor, 0.3) if not night else Color(0.06, 0.08, 0.12)
	var brick := Color(0.78, 0.62, 0.44).lerp(hor, 0.35) if not night else Color(0.08, 0.08, 0.11)
	for yy in range(mb - 150, mb):
		for xx in range(mx - 40, mx + 40):
			if xx < 0 or xx >= W or yy < 0:
				continue
			var c := Color(-1, 0, 0)
			if yy > mb - 60:
				c = brick                                             # baraban
			elif Vector2(xx - mx, (yy - (mb - 60)) * 1.1).length() < 34.0:
				c = dome
			if c.r >= 0.0:
				img.set_pixel(xx, yy, c)
	for yy in range(mb - 156, mb):
		for xx in range(mx + 50, mx + 66):
			if xx >= 0 and xx < W and yy >= 0 and (absi(xx - (mx + 58)) < 5 or (absi(xx - (mx + 58)) < 8 and yy < mb - 146)):
				img.set_pixel(xx, yy, brick)
	# uzoqdagi panel uylar (xira) va yaqinroqdagilar
	for layer in 2:
		var x := -rg.randi_range(0, 40)
		var base := int(Hh * (0.68 if layer == 0 else 0.74))
		while x < W:
			# Shayxontohur: past mahalla uylari (g'isht, oq suvoq), uzoqda bir-ikki panel uy
			var bw := rg.randi_range(50, 110) if layer == 0 else rg.randi_range(60, 120)
			var bh := rg.randi_range(28, 70) if layer == 0 else rg.randi_range(36, 70)
			var wall: Color = Color(0.72, 0.72, 0.7) if layer == 0 else [Color(0.72, 0.48, 0.34), Color(0.88, 0.85, 0.78), Color(0.8, 0.66, 0.5)][rg.randi() % 3]
			if night:
				wall = Color(0.07, 0.07, 0.1) if layer == 0 else Color(0.1, 0.1, 0.13)
			elif layer == 0:
				wall = wall.lerp(hor, 0.45)
			for yy in range(maxi(0, base - bh), base):
				for xx in range(maxi(0, x), mini(W, x + bw)):
					var c := wall
					var lx := (xx - x) % 9
					var ly := (base - yy) % 11
					if lx > 2 and lx < 7 and ly > 3 and ly < 9 and yy > base - bh + 4:
						if night:
							c = Color(0.95, 0.78, 0.45) if hash(Vector2i(xx / 9, yy / 11)) % 3 == 0 else Color(0.05, 0.05, 0.08)
						else:
							c = wall.darkened(0.35 if layer == 1 else 0.15)
					img.set_pixel(xx, yy, c)
			x += bw + rg.randi_range(4, 30)
	# daraxtlar (yumaloq tojlar) va yo'l
	var ground := int(Hh * 0.74)
	for y in range(ground, Hh):
		for x in W:
			var c := Color(0.5, 0.5, 0.48) if not night else Color(0.08, 0.08, 0.09)
			if y > ground + 30:
				c = Color(0.3, 0.3, 0.31) if not night else Color(0.05, 0.05, 0.06)
			img.set_pixel(x, y, c)
	for t in 14:
		var cx := rg.randi_range(0, W)
		var cy := ground - rg.randi_range(10, 40)
		var r := rg.randi_range(18, 34)
		var leaf := Color(0.22, 0.42, 0.2).lerp(Color(0.32, 0.5, 0.24), rg.randf())
		if night:
			leaf = Color(0.03, 0.05, 0.04)
		for yy in range(maxi(0, cy - r), mini(Hh, ground + 10)):
			for xx in range(maxi(0, cx - r), mini(W, cx + r)):
				var dd := Vector2(xx - cx, (yy - cy) * 1.2).length()
				if dd < r or (absi(xx - cx) < 3 and yy > cy):
					var c := leaf.darkened(0.25 * float(yy - cy + r) / float(2 * r)) if dd < r else Color(0.25, 0.18, 0.12)
					img.set_pixel(xx, yy, c)
	img.generate_mipmaps()
	var tx := ImageTexture.create_from_image(img)
	_tex[key] = tx
	return tx

func _plant(pos: Vector3) -> void:
	_cyl(0.28, 0.5, pos + Vector3(0, 0.25, 0), _m(Color(0.75, 0.42, 0.25), 0.9), true, null, 0.22)
	var g := _m(Color(0.16, 0.42, 0.18), 0.8)
	_ball(0.45, pos + Vector3(0, 1.0, 0), g)
	_ball(0.32, pos + Vector3(0.18, 1.35, 0.1), g)
	_ball(0.28, pos + Vector3(-0.15, 1.3, -0.12), _m(Color(0.2, 0.5, 0.22), 0.8))

## Stul: o'tiradigan joy ro'yxatga yoziladi. yaw: o'tirgan odam qaraydigan tomon.
func _chair(local: Vector3, yaw: float, col: Color, table := Vector3.INF, kind := "chair") -> Dictionary:
	var pv := Node3D.new()
	pv.position = local
	pv.rotation.y = yaw
	room.add_child(pv)
	var m := _m(col, 0.6)
	var leg := _m(Color(0.18, 0.18, 0.2), 0.4, 0.7)
	_box(Vector3(0.46, 0.06, 0.44), Vector3(0, 0.45, 0), m, false, pv)
	_box(Vector3(0.46, 0.5, 0.05), Vector3(0, 0.75, -0.22), m, false, pv)
	for sx in [-0.2, 0.2]:
		for sz in [-0.19, 0.19]:
			_box(Vector3(0.035, 0.45, 0.035), Vector3(sx, 0.225, sz), leg, false, pv)
	var s := {"p": origin + local, "yaw": yaw, "free": true, "table": (origin + table) if table != Vector3.INF else Vector3.INF, "kind": kind}
	seats.append(s)
	return s

## Odam (xodim yoki mehmon). who berilsa hikoya ko'rinishi (portret bilan bir xil).
func _npc(local: Vector3, yaw: float, anim: String, who := "", shirt := Color(0, 0, 0, 0), prop := "") -> Node3D:
	var p: Node3D
	if who != "" and main.story:
		p = main.story.make_person(who)
	else:
		p = Humanoid.random_person(shirt, _rng.randi() % 100000)
	room.add_child(p)
	p.position = local
	p.rotation.y = yaw
	Humanoid.play(p, anim if Humanoid.has_anim(p, anim) else "Idle")
	if prop != "":
		Humanoid.prop(p, prop, true)
	if who != "":
		npcs[who] = p
	return p

## Oshpaz/novvoy: kattalar yoshidagi erkak, oq ish kiyimida (tasodifiy ko'rinish bilan ayol yoki kostyumli chiqib qolmasin).
func _cook(local: Vector3, yaw: float, anim: String) -> Node3D:
	var lk: Array = Humanoid.random_look(_rng)
	for k in 80:
		if int(lk[4].get("age", 1)) == 1 and not lk[4].get("female", false):
			break
		lk = Humanoid.random_look(_rng)
	var p: Node3D = Humanoid.build(Color(0.96, 0.96, 0.95), lk[1], lk[2], lk[3], lk[4])
	room.add_child(p)
	p.position = local
	p.rotation.y = yaw
	Humanoid.play(p, anim if Humanoid.has_anim(p, anim) else "Idle")
	return p

## Bo'sh o'rindiqqa mehmon o'tqazadi.
func _seat_guest(s: Dictionary, anims: Array) -> Node3D:
	var an: String = anims[_rng.randi() % anims.size()]
	var suri := String(s.get("kind", "")) == "suri"
	var lp: Vector3 = s["p"] - origin
	if not suri:
		lp += Vector3(sin(s["yaw"]), 0, cos(s["yaw"])) * -0.1 + Vector3(0, -0.03, 0)
	var p := _npc(lp, s["yaw"], an)
	if suri:
		an = _suri_anim(p, an)
	if an == "M_SitDrink" or an == "O_ChoyC":
		Humanoid.prop(p, "cup", true)
	s["free"] = false
	return p

## So'rida o'tirgan odamga chordona kliplari (yo'q bo'lsa eski klip qoladi).
func _suri_anim(m: Node3D, an: String) -> String:
	var own := "O_ChoyC" if an == "M_SitDrink" else ("O_EatSpoonC" if an == "eat" else "O_Chordona")
	if Humanoid.has_anim(m, own):
		Humanoid.play(m, own)
		return own
	if an == "eat":
		an = "M_SitDrink"
	Humanoid.play(m, an)
	return an

## Odamni xona ichida yurgizadi (soddalashtirilgan: to'g'ri chiziq).
func _walk(n: Node3D, to_local: Vector3, then := Callable(), spd := 1.3) -> void:
	if n == null or not is_instance_valid(n):
		return
	var from := n.position
	var dir := to_local - from
	dir.y = 0.0
	if dir.length() < 0.05:
		if then.is_valid():
			then.call()
		return
	n.rotation.y = atan2(dir.x, dir.z)
	Humanoid.play(n, "Walk")
	var tw := n.create_tween()
	tw.tween_property(n, "position", to_local, 0.02 if instant else dir.length() / spd)
	tw.finished.connect(func():
		if is_instance_valid(n):
			Humanoid.play(n, "Idle")
		if then.is_valid():
			then.call())

func _say(who: String, text: String) -> void:
	main.hud.overhear(who, text, 4.0)

# ---------- kinoteatr: chipta -> zalga kirish -> o'rindiq -> chiroq so'nadi -> film -> chiqish ----------

## Kassada chipta sotib olinganda (menus.gd "kino").
func buy_ticket(film: String, price: int) -> void:
	ticket = {"film": film, "price": price}
	main.hud.toast("Chipta: %s · ZAL 1 yoki 2 · yo'lakdan o'tib, qizil o'rindiqqa o'tiring" % film, UI.CYAN)

## O'zimizning qisqa "film"imiz: ekranda sahnalar va yozuvlar (har biri ~4 s).
const FILM_SCENES := {
	"drama": [[Color(0.1, 0.12, 0.3), "TOSHKENT TUNLARI"], [Color(0.9, 0.55, 0.2), "Viloyatdan kelgan yigit\nChorsuda birinchi kun"], [Color(0.2, 0.35, 0.6), "Yomg'ir. Bekat. Oxirgi avtobus..."], [Color(0.75, 0.25, 0.2), "\"Uka, shoshma. Shahar seni kutadi.\""], [Color(0.95, 0.8, 0.45), "Tong. Taxtapul darvozasi."], [Color(0.05, 0.05, 0.06), "TAMOM"]],
	"komediya": [[Color(0.95, 0.75, 0.2), "KULGI USTASI"], [Color(0.3, 0.7, 0.4), "Damasda 14 kishi\nva bitta xo'roz"], [Color(0.9, 0.4, 0.5), "Kelin salomi\nnoto'g'ri hovlida"], [Color(0.4, 0.5, 0.9), "\"Bu mening tandirim emas!\""], [Color(0.95, 0.9, 0.6), "Hamma to'yda raqsga tushdi"], [Color(0.05, 0.05, 0.06), "TAMOM"]],
	"jangari": [[Color(0.6, 0.08, 0.08), "TEZLIK"], [Color(0.15, 0.15, 0.2), "Tungi ko'cha. Ikki fara."], [Color(0.9, 0.5, 0.1), "Chorrahada qizil chiroq\n- u to'xtadi"], [Color(0.2, 0.4, 0.8), "\"Qoidani buzgan yutmaydi\""], [Color(0.85, 0.85, 0.9), "Militsiya: rahmat, fuqaro"], [Color(0.05, 0.05, 0.06), "TAMOM"]],
}

func _cinema_start(s: Dictionary) -> void:
	if ticket.is_empty():
		main.hud.toast("Avval kassadan chipta oling", Color(1, 0.6, 0.4))
		stand()
		return
	var scr: Dictionary = cinema_screens[int(s.get("screen", 0))] if int(s.get("screen", 0)) < cinema_screens.size() else {}
	if scr.is_empty():
		stand()
		return
	var film: String = ticket["film"]
	ticket = {}
	var genre := "komediya" if "Kulgi" in film else ("jangari" if "Tezlik" in film else "drama")
	cafe = {"stage": "film"}
	main.hud.toast("Chiroqlar so'ndi. Telefonni o'chiring", Color(0.85, 0.85, 0.85))
	var lamps: Array = []
	for c in room.get_children():
		if c is Light3D and c != scr["light"]:
			lamps.append([c, (c as Light3D).light_energy])
			(c as Light3D).light_energy *= 0.15
	var lbl: Label3D = scr["label"]
	var lt: OmniLight3D = scr["light"]
	var id := inside
	var quad: MeshInstance3D = scr["quad"]
	var qmat: StandardMaterial3D = scr["mat"]
	quad.visible = true
	main._update_env(true)
	for sc in FILM_SCENES[genre]:
		if inside != id or not seated:
			break
		qmat.albedo_color = (sc[0] as Color).darkened(0.25)
		lt.light_color = (sc[0] as Color).lightened(0.2)
		lt.light_energy = 1.6
		lbl.text = String(sc[1])
		lbl.modulate = Color(1, 1, 1, 0)
		var tw := lbl.create_tween()
		tw.tween_property(lbl, "modulate:a", 1.0, 0.05 if instant else 0.8)
		await _wait(4.0)
	if is_instance_valid(lbl):
		lbl.text = ""
	if is_instance_valid(quad):
		quad.visible = false
	for l in lamps:
		if is_instance_valid(l[0]):
			(l[0] as Light3D).light_energy = l[1]
	cafe = {}
	main._update_env(true)
	if inside != id:
		return
	var st = main.state
	st.hour = fmod(float(st.hour) + 1.5, 24.0)
	main.style.bump(12.0, "yaxshi film")
	st.stats["kino"] = int(st.stats.get("kino", 0)) + 1
	main.hud.toast("Film tugadi · kayfiyat ko'tarildi", UI.CYAN)
	if seated:
		stand()

# ---------- navbat (kassa, tandir): oldingizdagi xaridorlar birma-bir xizmat olib ketadi ----------

var doc_rooms: Array = []
var police_office := {}    # tergovchi xonasi: {npc, chair} (ariza berish, service_flows)   # kasalxona shifokor xonalari: [{npc, chair}] (1-xona terapevt, 2-xona jarroh)
var cinema_screens: Array = []   # [{light, label, pos, yaw}] kino zallari ekrani
var ticket := {}                   # kinoga chipta: {film, price}
var queue: Array = []        # [{node, pos}] oldinda turganlar, birinchisi kassada
var _queue_busy := false
const QUEUE_SERVE_T := 3.0

## Kassa oldida 0..pts.size() ta xaridor (soat va omadga qarab). pts[0] kassaga eng yaqin.
func _make_queue(pts: Array, yaw: float) -> void:
	var n := _rng.randi() % (pts.size() + 1)
	for k in n:
		queue.append({"node": _npc(pts[k], yaw, "M_IdleShift"), "pos": pts[k]})

## Navbat bo'lsa: kutish, har biri xizmat olib chiqib ketadi, qolganlar oldinga suriladi; keyin then.
func _wait_queue(then: Callable, leave_anim := "Walk", leave_prop := "") -> void:
	if queue.is_empty():
		then.call()
		return
	if _queue_busy:
		main.hud.toast("Navbatdasiz: oldingizda %d kishi" % queue.size(), Color(0.85, 0.85, 0.85))
		return
	_queue_busy = true
	main.hud.toast("Navbat: oldingizda %d kishi, kuting" % queue.size(), Color(0.85, 0.85, 0.85))
	var id := inside
	while not queue.is_empty():
		await _wait(QUEUE_SERVE_T)
		if inside != id:
			_queue_busy = false
			return
		var f: Dictionary = queue.pop_front()
		var m: Node3D = f["node"]
		if is_instance_valid(m):
			_walk(m, Vector3(0, 0, 0.6), func(): if is_instance_valid(m): m.queue_free())
			if Humanoid.has_anim(m, leave_anim):
				Humanoid.play(m, leave_anim)
				if leave_prop != "":
					Humanoid.prop(m, leave_prop, true)
		for k in queue.size():
			var pts: Vector3 = f["pos"] if k == 0 else queue[k - 1]["pos"]
			var q: Dictionary = queue[k]
			q["pos_next"] = pts
		for q in queue:
			var to: Vector3 = q["pos_next"]
			var qn: Node3D = q["node"]
			var yaw: float = qn.rotation.y if is_instance_valid(qn) else 0.0
			_walk(qn, to, func(): if is_instance_valid(qn): qn.rotation.y = yaw)
			q["pos"] = to
	_queue_busy = false
	_say("Sotuvchi", "Keyingisi! Marhamat.")
	then.call()

func _wait(t: float) -> void:
	await get_tree().create_timer(0.02 if instant else t).timeout

# ---------- xonalarni qurish ----------

func _build(id: String) -> void:
	var r: Dictionary = ROOMS[id]
	var w: float = r["w"]
	var d: float = r["d"]
	ceilings.clear()
	annex_rooms.clear()
	_annex = ANNEX.get(id, [])
	match String(r["k"]):
		"dxm":
			_build_dxm(w, d)
		"sim":
			_build_sim(w, d)
		"school":
			_build_school(w, d)
		"cafe", "counter":
			_build_food(id, w, d)
		"home":
			HomeFlat.build(self)
		"chorsu", "nonvoy", "guzar_choy":
			ShayxRooms.build(self, id, w, d)
		"car_place":
			CarPlaces.build(self, id, w, d)
		"rivier":
			RivierMall.build(self, id, w, d)
		"metro":
			metro = MetroStation.new()
			room.add_child(metro)
			metro.setup(self, metro_idx)
			metro.build()
		_:
			_build_service(id, w, d)
	for a in _annex:
		_build_annex(id, a, w, d)

func _on_enter(id: String) -> void:
	if ShayxRooms.has(id):
		ShayxRooms.on_enter(self, id)
		return
	if CarPlaces.has(id):
		CarPlaces.on_enter(self, id)
		return
	if RivierMall.has(id):
		RivierMall.on_enter(self, id)
		return
	match id:
		"dxm":
			if main.state.passport:
				dx = {"stage": "have"}
				_say("Qo'riqchi", "Assalomu alaykum! Hujjatingiz bor-ku, yana xizmat kerakmi? Terminaldan tanlang.")
			elif dx.is_empty() or String(dx.get("stage", "")) in ["", "done", "have"]:
				dx = {"stage": "ticket"}
				_say("Qo'riqchi", "Assalomu alaykum! Telefon va kalitlarni savatchaga. Navbatni terminaldan oling.")
		"sim":
			_say("Konsultant", "Assalomu alaykum! Aloqa+ ga xush kelibsiz, kassaga keling.")
		"school":
			_say("Administrator", "Assalomu alaykum! Ro'yxatdan o'tish qabulxonada, o'ng tomonda.")
		"fastfud", "somsa":
			_say("Kassir", "Xush kelibsiz! Buyurtma kassada.")
		"home":
			main.hud.toast("Uyingiz: karavot, oshxona, dush. Har ish o'z joyida", UI.CYAN)
			if String(main.state.pet) != "":
				_say(String(main.state.pet), "Miyov!" if main.state.pet == "Mushuk" else "Vov!")
		"metro":
			_say("Navbatchi", "Xush kelibsiz! Kartani turniketga tekkizing, eskalatorda o'ngda turing.")
		"choyxona", "osh", "kabob":
			_say("Ofitsiant", "Xush kelibsiz! Bo'sh joyga o'tiring, hozir kelaman.")
		_:
			var r: Dictionary = ROOMS[id]
			if r.has("who"):
				_say(String(r["who"]), "Assalomu alaykum! Marhamat, kiring.")

# ----- Davlat xizmatlari markazi -----

func _build_dxm(w: float, d: float) -> void:
	_shell(w, d, Color(0.92, 0.92, 0.88), Color(0.12, 0.32, 0.42), "marble", Color.WHITE, 1.4, Color(0.95, 0.97, 1.0))
	_sign("DAVLAT XIZMATLARI MARKAZI", Vector3(0, 3.75, d - 0.12), 92, Color(0.1, 0.3, 0.42))
	_sign("Xalq bilan muloqot · Tez · Oson · Shaffof", Vector3(0, 3.35, d - 0.12), 40, Color(0.35, 0.45, 0.5), PI, false)
	# 4 ta oyna: peshtaxta, shisha, raqam, operator
	var wood := _m(Color(0.52, 0.36, 0.24), 0.55, 0.0, "wood", 2.0)
	var glass := _m(Color(0.7, 0.85, 0.9, 0.3), 0.05)
	var dark := _m(Color(0.1, 0.11, 0.13), 0.4, 0.3)
	for i in 4:
		var x := _win_x(i)
		_box(Vector3(3.6, 1.1, 0.7), Vector3(x, 0.55, d - 2.3), wood)
		_box(Vector3(3.7, 0.05, 0.8), Vector3(x, 1.12, d - 2.3), _m(Color(0.85, 0.84, 0.8), 0.3), false)
		_box(Vector3(3.6, 1.0, 0.03), Vector3(x, 1.65, d - 2.25), glass, false)
		_box(Vector3(0.9, 0.18, 0.04), Vector3(x, 1.2, d - 2.25), dark, false)
		if i < 3:
			_box(Vector3(0.1, 2.6, 2.2), Vector3(x + 2.5, 1.3, d - 1.2), _m(Color(0.12, 0.32, 0.42), 0.6))
		_box(Vector3(1.3, 0.42, 0.06), Vector3(x, 2.75, d - 2.3), dark, false)
		_sign("%d-OYNA" % (i + 1), Vector3(x, 2.75, d - 2.34), 64, Color(0.3, 1.0, 0.55))
		_box(Vector3(1.4, 0.75, 0.6), Vector3(x, 0.375, d - 1.75), _m(Color(0.85, 0.85, 0.82), 0.6), false)
		var scr := Node3D.new()
		scr.position = Vector3(x + 0.55, 0.75, d - 1.85)
		room.add_child(scr)
		_box(Vector3(0.52, 0.34, 0.03), Vector3(0, 0.3, 0), dark, false, scr)
		_box(Vector3(0.48, 0.3, 0.01), Vector3(0, 0.3, -0.02), _m(Color(0.35, 0.6, 0.95), 0.3, 0.0, "", 1.0, 1.4), false, scr)
		_box(Vector3(0.05, 0.12, 0.05), Vector3(0, 0.07, 0.02), dark, false, scr)
		_npc(Vector3(x - 0.1, -0.03, d - 1.2), PI, "M_Type", "Xodima" if i == 2 else "", Color(0.2, 0.32, 0.55) if i != 2 else Color(0, 0, 0, 0))
		# oldida navbatdagi odam (3-oynadan tashqari)
		if i != 2 and _rng.randf() < 0.8:
			_npc(Vector3(x + _rng.randf_range(-0.4, 0.4), 0, d - 2.95), 0.0, ["Idle", "M_IdleShift", "M_Pockets"][_rng.randi() % 3])
	# 3-oyna jihozlari: veb-kamera, barmoq izi skaneri, imzo planshet, karta terminali
	var x3 := _win_x(2)
	_box(Vector3(0.1, 0.1, 0.08), Vector3(x3 - 0.55, 1.2, d - 2.5), dark, false)
	_cyl(0.025, 0.02, Vector3(x3 - 0.55, 1.2, d - 2.55), _m(Color(0.2, 0.4, 0.9), 0.1, 0.0, "", 1.0, 1.0)).rotation.x = PI / 2.0
	_box(Vector3(0.16, 0.06, 0.2), Vector3(x3 + 0.2, 1.17, d - 2.45), dark, false)
	_box(Vector3(0.1, 0.005, 0.12), Vector3(x3 + 0.2, 1.205, d - 2.45), _m(Color(0.2, 1.0, 0.45), 0.2, 0.0, "", 1.0, 2.0), false)
	_box(Vector3(0.3, 0.02, 0.22), Vector3(x3 + 0.7, 1.16, d - 2.45), _m(Color(0.15, 0.17, 0.2), 0.3, 0.2, "", 1.0, 0.3), false)
	_box(Vector3(0.09, 0.03, 0.16), Vector3(x3 - 1.1, 1.17, d - 2.45), dark, false)
	var ws := _spot(Vector3(x3, 0, d - 3.0), 1.35, _win_text, _win_cb)
	ws["id"] = "win"
	# qo'riqchi, metall detektor
	var grey := _m(Color(0.72, 0.73, 0.75), 0.35, 0.6)
	_box(Vector3(0.16, 2.2, 0.45), Vector3(-1.05, 1.1, 1.0), grey)
	_box(Vector3(0.16, 2.2, 0.45), Vector3(1.05, 1.1, 1.0), grey)
	_box(Vector3(2.26, 0.16, 0.45), Vector3(0, 2.28, 1.0), grey, false)
	_box(Vector3(0.3, 0.06, 0.02), Vector3(0, 2.28, 1.23), _m(Color(0.2, 1.0, 0.4), 0.2, 0.0, "", 1.0, 2.0), false)
	_box(Vector3(1.5, 0.95, 0.6), Vector3(-4.2, 0.475, 2.0), wood)
	_box(Vector3(0.55, 0.4, 0.4), Vector3(-3.0, 0.2, 1.6), _m(Color(0.25, 0.3, 0.35), 0.6), false)
	_npc(Vector3(-4.2, 0, 2.75), PI, "M_IdleShift", "Qo'riqchi")
	# navbat terminali
	var term := Node3D.new()
	term.position = Vector3(4.5, 0, 3.2)
	term.rotation.y = -PI / 2.0 + 0.3
	room.add_child(term)
	_box(Vector3(0.6, 1.25, 0.42), Vector3(0, 0.625, 0), _m(Color(0.15, 0.35, 0.45), 0.4, 0.3), true, term)
	var sc := _box(Vector3(0.48, 0.36, 0.03), Vector3(0, 1.12, 0.2), _m(Color(0.4, 0.8, 1.0), 0.2, 0.0, "", 1.0, 1.6), false, term)
	sc.rotation.x = -0.35
	_box(Vector3(0.2, 0.02, 0.06), Vector3(0, 0.78, 0.22), dark, false, term)
	_sign("NAVBAT", Vector3(0, 1.45, 0.215), 40, Color.WHITE, 0.0, true, term)
	_spot(Vector3(4.5, 0, 3.2) + Vector3(cos(0.3) * -0.0, 0, 0) + Vector3(-0.8, 0, 0.3), 1.3, _term_text, _term_cb)
	# kutish zali: 3 qator, 2 guruh, 8 o'rindiq
	var chair_c := Color(0.14, 0.4, 0.55)
	for row in 3:
		var z := 7.0 + float(row) * 1.5
		for g in 2:
			var x0 := -6.1 if g == 0 else 2.25
			_box(Vector3(4.4, 0.08, 0.5), Vector3(x0 + 1.93, 0.4, z), _m(Color(0.2, 0.2, 0.22), 0.4, 0.6), false)
			var sb := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = Vector3(4.4, 0.42, 0.42)
			cs.shape = sh
			sb.add_child(cs)
			sb.position = Vector3(x0 + 1.93, 0.21, z)
			room.add_child(sb)
			for k in 8:
				var s := _chair(Vector3(x0 + float(k) * 0.55, 0, z), 0.0, chair_c)
				if _rng.randf() < 0.32:
					var p := _seat_guest(s, ["M_Sit", "M_Sit", "M_SitAngry"])
					if _rng.randf() < 0.3:
						Humanoid.prop(p, "phone", true)
	# tablo (chap devorda)
	_box(Vector3(0.08, 1.6, 4.0), Vector3(-w / 2.0 + 0.08, 2.55, 8.6), dark, false)
	_board = _sign("", Vector3(-w / 2.0 + 0.13, 2.55, 8.6), 62, Color(0.3, 1.0, 0.55), PI / 2.0)
	_board.font = UI.body_font(700)
	_board.line_spacing = 6
	_upd_board()
	# axborot va bezak
	_box(Vector3(0.06, 1.8, 3.2), Vector3(w / 2.0 - 0.06, 2.3, 7.0), _m(Color(0.96, 0.96, 0.93), 0.7), false)
	var info := _sign("XIZMATLAR\n\n· Biometrik pasport (ID karta)\n· Haydovchilik guvohnomasini almashtirish\n· Doimiy ro'yxatga olish\n· Tug'ilganlik va nikoh guvohnomalari\n· Davlat boji: 200 000 so'm",
		Vector3(w / 2.0 - 0.1, 2.3, 7.0), 30, Color(0.12, 0.25, 0.32), -PI / 2.0, false)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info.width = 700
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for p in [Vector3(-w / 2.0 + 0.8, 0, d - 0.8), Vector3(w / 2.0 - 0.8, 0, d - 0.8), Vector3(-w / 2.0 + 0.8, 0, 0.8), Vector3(w / 2.0 - 0.8, 0, 3.8)]:
		_plant(p)
	_dxm_dress(w, d)
	# kuler
	_box(Vector3(0.35, 1.0, 0.35), Vector3(-w / 2.0 + 0.4, 0.5, 4.4), _m(Color(0.92, 0.92, 0.94), 0.4))
	_cyl(0.15, 0.42, Vector3(-w / 2.0 + 0.4, 1.21, 4.4), _m(Color(0.55, 0.75, 0.95, 0.6), 0.1))

## DXM zali bezaklari: bayroq, devor soati, tartib plakatlari, varaqalar stendi, poldagi navbat chizig'i. MR 1272
func _dxm_dress(w: float, d: float) -> void:
	var dark := _m(Color(0.12, 0.13, 0.15), 0.4, 0.3)
	# bayroq ustunda (asosiy yozuv chap tomonida)
	var fx := -w / 2.0 + 0.75
	_cyl(0.025, 2.6, Vector3(fx, 1.3, d - 2.0), _m(Color(0.8, 0.7, 0.35), 0.3, 0.8))
	_cyl(0.22, 0.05, Vector3(fx, 0.025, d - 2.0), dark, false)
	var stripes := [[Color(0.0, 0.6, 0.85), 0.2], [Color(0.85, 0.1, 0.1), 0.02], [Color.WHITE, 0.2], [Color(0.85, 0.1, 0.1), 0.02], [Color(0.1, 0.65, 0.3), 0.2]]
	var fy := 2.55
	for st in stripes:
		var hh: float = st[1]
		fy -= hh / 2.0
		var fl := _box(Vector3(0.95, hh, 0.012), Vector3(fx + 0.48, fy, d - 2.0), _m(st[0], 0.8), false)
		fl.rotation.z = 0.06
		fy -= hh / 2.0
	# devor soati (tablo ustida)
	var ck := _cyl(0.28, 0.05, Vector3(-w / 2.0 + 0.05, 3.7, 8.6), _m(Color(0.97, 0.97, 0.96), 0.4), false)
	ck.rotation.z = PI / 2.0
	_box(Vector3(0.01, 0.2, 0.02), Vector3(-w / 2.0 + 0.09, 3.76, 8.6), dark, false)
	_box(Vector3(0.01, 0.02, 0.15), Vector3(-w / 2.0 + 0.09, 3.7, 8.66), dark, false)
	# o'ng devorda pasport olish tartibi (5 qadam) plakati
	_box(Vector3(0.05, 1.5, 2.4), Vector3(w / 2.0 - 0.05, 2.2, 12.2), _m(Color(0.1, 0.3, 0.42), 0.6), false)
	var steps := _sign("PASPORT OLISH TARTIBI\n\n1. Navbat chiptasi\n2. Ariza-anketa\n3. Davlat boji\n4. Surat va barmoq izi\n5. Imzo, ertasi kuni karta",
		Vector3(w / 2.0 - 0.09, 2.2, 12.2), 26, Color.WHITE, -PI / 2.0, false)
	steps.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	steps.width = 560
	# varaqalar stendi (kirish yonida)
	var rk := Node3D.new()
	rk.position = Vector3(w / 2.0 - 1.2, 0, 2.2)
	rk.rotation.y = -PI / 2.0
	room.add_child(rk)
	_box(Vector3(0.6, 1.3, 0.05), Vector3(0, 0.65, 0), _m(Color(0.8, 0.8, 0.82), 0.3, 0.7), true, rk)
	for r in 3:
		for c in 2:
			_box(Vector3(0.22, 0.28, 0.02), Vector3(-0.14 + float(c) * 0.28, 0.6 + float(r) * 0.3, 0.04), _m(Color.from_hsv(0.55 + float(r * 2 + c) * 0.07, 0.4, 0.95), 0.6), false, rk)
	# poldagi navbat chizig'i 3-oyna oldida
	var tape := _m(Color(0.95, 0.75, 0.1), 0.6)
	_box(Vector3(2.0, 0.006, 0.06), Vector3(_win_x(2), 0.012, d - 3.6), tape, false)
	_sign("SHU YERDA KUTING", Vector3(_win_x(2), 0.016, d - 3.8), 26, Color(0.75, 0.55, 0.05), 0.0, false).rotation.x = -PI / 2.0

## Oynalar zaldan qaraganda chapdan o'ngga: 1, 2, 3, 4.
static func _win_x(i: int) -> float:
	return 7.5 - float(i) * 5.0

# ----- O'yinchi va xodima harakatlari (o'zimizning O_ kliplar: tools/anim/author_clips.gd) -----

## O'yinchini 3-oyna peshtaxtasi oldiga, qurilma ro'parasiga qo'yadi: o'ng qo'l qurilmaga tushadi.
func _at_counter(dev_x: float) -> void:
	var f = main.foot
	f.position = origin + Vector3(dev_x + 0.12, 0.05, float(ROOMS["dxm"]["d"]) - 2.85)
	f.velocity = Vector3.ZERO
	f.facing = 0.0
	f.model.rotation.y = 0.0
	f.reset_physics_interpolation()

## O'yinchi animatsiyasi (t < 0: klip uzunligicha). prop "" qo'ldagi buyumni yashiradi.
func _pact(anim: String, t := -1.0, prop := "") -> void:
	var f = main.foot
	if f == null or f.model == null or not Humanoid.has_anim(f.model, anim):
		return
	Humanoid.prop(f.model, prop, prop != "")
	f.act(anim, Humanoid.anim_len(f.model, anim) if t < 0.0 else t)

## O'yinchini oddiy holatga qaytaradi (qo'ldagi buyum yashiriladi).
func _pfree() -> void:
	var f = main.foot
	if f == null or f.model == null:
		return
	Humanoid.prop(f.model, "", false)
	f.act_t = 0.0
	Humanoid.play(f.model, "Idle")

## Navbat kutganda o'yinchi tik turib tabloga qaraydi (Idle o'rniga O_WaitBoard).
func _wait_idle(on: bool) -> void:
	var f = main.foot
	if f == null or f.model == null:
		return
	if on and Humanoid.has_anim(f.model, "O_WaitBoard"):
		if not f.model.has_meta("idle0"):
			f.model.set_meta("idle0", f.model.get_meta("idle", "Idle"))
		f.model.set_meta("idle", "O_WaitBoard")
	elif f.model.has_meta("idle0"):
		f.model.set_meta("idle", f.model.get_meta("idle0"))
		f.model.remove_meta("idle0")

## 3-oyna xodimasi bir necha soniya boshqa harakat qiladi, keyin yana kompyuterda yozadi.
func _clerk(anim: String, t := 3.5, prop := "") -> void:
	var c: Node3D = npcs.get("Xodima")
	if c == null or not is_instance_valid(c) or not Humanoid.has_anim(c, anim):
		return
	Humanoid.play(c, anim)
	if prop != "":
		Humanoid.prop(c, prop, true)
	get_tree().create_timer(t).timeout.connect(func():
		if is_instance_valid(c):
			if prop != "":
				Humanoid.prop(c, "", false)
			Humanoid.play(c, "M_Type"))

func _ticket_anim() -> void:
	_pact("M_Button", 1.2)
	await _wait(1.1)
	_pact("O_TicketLook", -1.0, "ticket")
	await _wait(2.5)
	if String(dx.get("stage", "")) == "wait":
		_pfree()
		_wait_idle(true)

func _upd_board() -> void:
	if _board == null:
		return
	var calls: Array = dx.get("calls", [])
	var t := "NAVBAT          OYNA\n"
	if calls.is_empty():
		t += "A-%03d   →   2\nA-%03d   →   4" % [41, 42]
	for c in calls.slice(maxi(0, calls.size() - 3)):
		t += "%s   →   %d\n" % [c[0], c[1]]
	_board.text = t.strip_edges()

func _ticket_name(n: int) -> String:
	return "A-%03d" % n

func _term_text() -> String:
	match String(dx.get("stage", "")):
		"ticket":
			return "E: Navbat chiptasini olish"
		"have":
			return "E: Terminal: xizmatlar"
	return "E: Terminal (chiptangiz %s)" % _ticket_name(int(dx.get("ticket", 0)))

func _term_cb() -> void:
	var stage := String(dx.get("stage", ""))
	if stage == "have":
		_say("Qo'riqchi", "Sizda ID karta bor. Boshqa xizmatlar hozircha onlayn: telefon orqali.")
		return
	if stage != "ticket":
		main.hud.toast("Chiptangiz bor: %s" % _ticket_name(int(dx.get("ticket", 0))), UI.CYAN)
		return
	var vb := _open_panel("Elektron navbat", 560, 420)
	_txt(vb, "Xizmatni tanlang:", 18)
	vb.add_child(UI.btn("Biometrik pasport (ID karta) olish", func():
		_close_panel()
		take_ticket(), 18))
	var b2 := UI.btn("Guvohnoma almashtirish (keyinroq)", func(): pass, 16)
	b2.disabled = true
	vb.add_child(b2)
	var b3 := UI.btn("Ro'yxatga olish (keyinroq)", func(): pass, 16)
	b3.disabled = true
	vb.add_child(b3)
	vb.add_child(UI.btn("Yopish (Esc)", _close_panel, 16))

## Navbat chiptasi: oldingizda 3-4 kishi.
func take_ticket() -> void:
	var now := 41 + _rng.randi() % 20
	dx["called"] = now
	dx["ticket"] = now + 3 + _rng.randi() % 2
	dx["calls"] = [[_ticket_name(now - 1), 4], [_ticket_name(now), 2]]
	dx["t"] = QUEUE_STEP
	dx["stage"] = "wait"
	Sound.ui("ui_click", -6.0)
	main.hud.toast("Chiptangiz: %s. Tabloni kuzating" % _ticket_name(int(dx["ticket"])), UI.GOLD)
	_upd_board()
	_upd_ticket()
	_ticket_anim()

## Burchakdagi navbat tablosi: "SIZ" va "HOZIR" raqamlari, pastda izoh. Navbat kelganda karta yonadi.
func _build_ticket_card() -> Control:
	var hold := Control.new()
	hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.anchor(hold, 1, 0, 1, 0, -300, 150, -40, 300)
	var p = Glass.Pane.new(Vector2(20, 14), Color(0.047, 0.07, 0.1, 0.5), 20.0, 14.0, Glass.ICE)
	p.size_flags_horizontal = Control.SIZE_SHRINK_END
	p.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hold.add_child(p)
	_tk_pane = p
	var c := Glass.col(8)
	p.add_child(c)
	var hr := Glass.row(8)
	hr.add_child(Glass.Ico.new("user", 14.0, Glass.SUB))
	hr.add_child(Glass.cap(Lang.t("Elektron navbat").to_upper(), 11))
	c.add_child(hr)
	var r := Glass.row(22)
	for k in 2:
		var cc := Glass.col(0)
		cc.add_child(Glass.cap(Lang.t("Siz" if k == 0 else "Hozir").to_upper(), 10, Glass.ICE if k == 0 else Glass.SUB))
		var n := Glass.lbl("", 30, 600 if k == 0 else 300, Glass.TXT if k == 0 else Color(1, 1, 1, 0.75))
		cc.add_child(n)
		if k == 0:
			_tk_mine = n
		else:
			_tk_now = n
		r.add_child(cc)
	c.add_child(r)
	_tk_note = Glass.lbl("", 12, 500, Glass.SUB)
	c.add_child(_tk_note)
	return hold

func _upd_ticket() -> void:
	var st := String(dx.get("stage", ""))
	_ticket_l.visible = inside == "dxm" and st in ["wait", "window"]
	if not _ticket_l.visible:
		return
	var mine := int(dx["ticket"])
	var now := int(dx.get("called", mine))
	_tk_mine.text = _ticket_name(mine)
	_tk_now.text = _ticket_name(now)
	var turn := st == "window"
	if turn:
		_tk_now.text = _ticket_name(mine)
		_tk_note.text = Lang.t("Navbatingiz keldi: 3-oyna")
		_tk_note.add_theme_color_override("font_color", Glass.ICE)
	else:
		var ahead := maxi(0, mine - now)
		_tk_note.text = Lang.t("Oldingizda %d kishi · o'tirib kuting") % ahead if ahead > 0 else Lang.t("Keyingisi siz")
		_tk_note.add_theme_color_override("font_color", Glass.SUB)
	_tk_pane.set_selected(turn)

func _dxm_tick(delta: float) -> void:
	var st := String(dx.get("stage", ""))
	if st == "wait":
		dx["t"] = float(dx["t"]) - delta * (2.5 if seated else 1.0)
		if float(dx["t"]) <= 0.0:
			_next_call()
	elif st == "finger":
		if _near.get("id", "") == "win" and not seated and not panel_open and Input.is_action_pressed("interact"):
			if _hold <= 0.0:
				_at_counter(_win_x(2) + 0.2)
				_pact("O_Finger", FINGER_T + 2.0)
			_hold += delta
			if _hold >= FINGER_T:
				finger_done()
		else:
			_hold = maxf(0.0, _hold - delta * 2.0)

## Tablo keyingi raqamni chaqiradi; biror mehmon o'rnidan turib oynaga boradi.
func _next_call() -> void:
	dx["called"] = int(dx["called"]) + 1
	dx["t"] = QUEUE_STEP
	var n := int(dx["called"])
	var win: int = 3 if n == int(dx["ticket"]) else [1, 2, 4][_rng.randi() % 3]
	(dx["calls"] as Array).append([_ticket_name(n), win])
	_upd_board()
	Sound.ui("msg", -8.0)
	if n == int(dx["ticket"]):
		dx["stage"] = "window"
		_wait_idle(false)
		main.hud.toast("%s → 3-OYNA. Navbatingiz keldi!" % _ticket_name(n), UI.NEON)
		_say("Tablo", "%s raqamli fuqaro, 3-oynaga marhamat." % _ticket_name(n))
	else:
		_say("Tablo", "%s, %d-oyna." % [_ticket_name(n), win])
		_guest_to_window(win)
	_upd_ticket()

func _guest_to_window(win: int) -> void:
	var cand: Array = []
	for c in room.get_children():
		if c.has_meta("ap") and not npcs.values().has(c) and c.position.z > 6.5 and c.position.z < 10.5:
			cand.append(c)
	if cand.is_empty():
		return
	var n: Node3D = cand[_rng.randi() % cand.size()]
	for s in seats:
		if (s["p"] as Vector3).distance_to(origin + n.position) < 0.3:
			s["free"] = true
	Humanoid.prop(n, "phone", false)
	var d: float = ROOMS["dxm"]["d"]
	var x := _win_x(win - 1)
	n.position.z -= 0.45
	_walk(n, Vector3(n.position.x, 0, 6.2), func():
		_walk(n, Vector3(x + _rng.randf_range(-0.3, 0.3), 0, d - 3.4), func():
			if is_instance_valid(n):
				n.rotation.y = 0.0
				Humanoid.play(n, "M_IdleShift")))

func _win_text() -> String:
	match String(dx.get("stage", "")):
		"ticket":
			return "3-oyna: avval terminaldan navbat oling"
		"wait":
			return "3-oyna: navbatingizni kuting (%s, hozir %s)" % [_ticket_name(int(dx["ticket"])), _ticket_name(int(dx["called"]))]
		"window", "form":
			return "E: Xodima bilan gaplashish (3-oyna)"
		"pay":
			return "E: Davlat bojini to'lash"
		"photo":
			return "E: Suratga tushish (kameraga qarang)"
		"sign":
			return "E: Elektron imzo chekish"
		"print":
			return "ID karta chop etilyapti..."
		"take":
			return "E: ID kartani olish"
	return "E: Xodima bilan gaplashish"

func _win_cb() -> void:
	match String(dx.get("stage", "")):
		"ticket":
			main.hud.toast("Avval terminaldan navbat chiptasini oling", Color(1, 0.7, 0.35))
		"wait":
			_say("Xodima", "Hozir %s ga xizmat qilyapmiz, navbatingizni kuting." % _ticket_name(int(dx["called"])))
		"window":
			dx["stage"] = "form"
			_upd_ticket()
			_at_counter(_win_x(2))
			_pact("O_Salom")
			_clerk("M_SitTalk", 6.0)
			main.story.say([["Xodima", "Assalomu alaykum! %s? Pasport, birinchi marta. Ariza-anketani to'ldiring." % _ticket_name(int(dx["ticket"]))],
				["Siz", "Ha, birinchi marta. Toshkentga yangi keldim."],
				["Xodima", "Hammasi to'g'ri yozilsin: ism-familiya kartaga shunday chiqadi."]], open_form)
		"form":
			open_form()
		"pay":
			_dxm_pay()
		"photo":
			take_photo()
		"finger":
			main.hud.toast("E ni bosib turing: barmog'ingiz skanerda", UI.CYAN)
		"sign":
			_dxm_sign()
		"print":
			_say("Xodima", "Printer ishlayapti, bir daqiqa.")
		"take":
			_id_panel()
		_:
			_say("Xodima", "Yana qanday yordam kerak? ID kartangiz telefoningizda ham bor.")

## Ariza-anketa: familiya, ism, otasining ismi, tug'ilgan sana, jinsi, tug'ilgan joyi.
func open_form() -> void:
	if main.snd != null:
		main.snd.play("pages", -8.0)
	var f: Dictionary = dx.get("form", {"fam": "Karimov", "ism": "Sardor", "ota": "Akmal o'g'li", "day": 14, "mon": 3, "year": 2001, "sex": 0, "place": 0})
	# Ko'zgu da kiritilgan ism, sana va joy anketaga o'tadi (o'yinchi tekshiradi va tasdiqlaydi)
	var hh: Dictionary = main.state.hero
	if not dx.has("form") and not hh.is_empty():
		f = {"fam": hh["fam"], "ism": hh["ism"], "ota": hh["ota"], "day": hh["day"], "mon": hh["mon"], "year": hh["year"], "sex": int(hh.get("sex", 0)),
			"place": clampi(int(hh["place"]), 0, BIRTH_PLACES.size() - 1)}
	var vb := _open_panel("Ariza-anketa · Biometrik pasport", 640, 640)
	_at_counter(_win_x(2) + 0.7)
	_pact("O_Sign", 600.0, "pen")   # panel ochilgandan keyin: _open_panel eski harakatni to'xtatadi
	_txt(vb, "Ma'lumotlar lotin harflarida, hujjatdagidek yoziladi.", 15, Color(0.7, 0.8, 0.85))
	var fields := {}
	for k in [["fam", "Familiya"], ["ism", "Ism"], ["ota", "Otasining ismi"]]:
		var hb := HBoxContainer.new()
		var l := UI.lbl(k[1], 17, Color(0.85, 0.9, 0.95), false)
		l.custom_minimum_size.x = 170
		hb.add_child(l)
		var le := LineEdit.new()
		le.text = String(f[k[0]])
		le.max_length = 24
		le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		le.custom_minimum_size.y = 40
		hb.add_child(le)
		vb.add_child(hb)
		fields[k[0]] = le
	var hb2 := HBoxContainer.new()
	var l2 := UI.lbl("Tug'ilgan sana", 17, Color(0.85, 0.9, 0.95), false)
	l2.custom_minimum_size.x = 170
	hb2.add_child(l2)
	var od := OptionButton.new()
	for i in 31:
		od.add_item(str(i + 1))
	od.select(int(f["day"]) - 1)
	hb2.add_child(od)
	var om := OptionButton.new()
	for m in MONTHS:
		om.add_item(m)
	om.select(int(f["mon"]) - 1)
	hb2.add_child(om)
	var oy := OptionButton.new()
	for y in range(1965, 2009):
		oy.add_item(str(y))
	oy.select(clampi(int(f["year"]) - 1965, 0, 2008 - 1965))
	hb2.add_child(oy)
	vb.add_child(hb2)
	var hb3 := HBoxContainer.new()
	var l3 := UI.lbl("Jinsi", 17, Color(0.85, 0.9, 0.95), false)
	l3.custom_minimum_size.x = 170
	hb3.add_child(l3)
	var osx := OptionButton.new()
	osx.add_item("Erkak")
	osx.add_item("Ayol")
	osx.select(int(f["sex"]))
	hb3.add_child(osx)
	vb.add_child(hb3)
	var hb4 := HBoxContainer.new()
	var l4 := UI.lbl("Tug'ilgan joyi", 17, Color(0.85, 0.9, 0.95), false)
	l4.custom_minimum_size.x = 170
	hb4.add_child(l4)
	var op := OptionButton.new()
	for p in BIRTH_PLACES:
		op.add_item(p)
	op.select(int(f["place"]))
	op.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb4.add_child(op)
	vb.add_child(hb4)
	var err := _txt(vb, "", 15, Color(1, 0.55, 0.45))
	vb.add_child(UI.btn("Tasdiqlash va topshirish", func():
		var nf := {"fam": (fields["fam"] as LineEdit).text.strip_edges(), "ism": (fields["ism"] as LineEdit).text.strip_edges(),
			"ota": (fields["ota"] as LineEdit).text.strip_edges(), "day": od.selected + 1, "mon": om.selected + 1,
			"year": 1965 + oy.selected, "sex": osx.selected, "place": op.selected}
		var e := submit_form(nf)
		if e != "":
			err.text = e
		else:
			_close_panel(), 18))
	vb.add_child(UI.btn("Keyinroq (Esc)", _close_panel, 16))

static func _name_ok(s: String) -> bool:
	if s.length() < 2:
		return false
	for ch in s:
		if not (ch.to_lower() in "abcdefghijklmnopqrstuvwxyz'ʻʼ‘’ -"):
			return false
	return true

## Anketani tekshiradi. Xato bo'lsa matnini qaytaradi, to'g'ri bo'lsa "" va boj bosqichiga o'tadi.
func submit_form(f: Dictionary) -> String:
	for k in ["fam", "ism", "ota"]:
		if not _name_ok(String(f[k])):
			return "%s: kamida 2 ta lotin harfi kerak." % {"fam": "Familiya", "ism": "Ism", "ota": "Otasining ismi"}[k]
	var dmax := [31, 29 if int(f["year"]) % 4 == 0 else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][int(f["mon"]) - 1] as int
	if int(f["day"]) > dmax:
		return "Bunday sana yo'q: %s oyida %d kun." % [MONTHS[int(f["mon"]) - 1], dmax]
	dx["form"] = f
	dx["stage"] = "pay"
	Sound.ui("ui_click", -6.0)
	if main.foot and inside == "dxm":
		_at_counter(_win_x(2))
		_pact("O_GiveDoc", -1.0, "doc")
		var xc: Node3D = npcs.get("Xodima")
		if xc != null and is_instance_valid(xc) and Humanoid.has_anim(xc, "O_Muhr"):
			_clerk("O_Muhr", 3.0, "stamp")   # anketa qabul qilindi: muhr bosiladi
		else:
			_clerk("M_SitTalk", 4.0)
	main.story.say([["Xodima", "Rahmat, %s %s. Endi davlat boji: %s so'm. Karta yoki naqd?" % [String(f["ism"]).capitalize(), String(f["fam"]).capitalize(), UI.fmt(main.menus.PRICE_PASSPORT)]]], _dxm_pay)
	return ""

func _dxm_pay() -> void:
	_pay_panel("Davlat boji · pasport", int(main.menus.PRICE_PASSPORT), "Pasport boji", func():
		if _paid_card:
			_at_counter(_win_x(2) - 1.1)
			_pact("O_CardTap", -1.0, "card")
		else:
			_at_counter(_win_x(2))
			_pact("O_GiveDoc", -1.0, "cash")
		dx["stage"] = "photo"
		main.story.say([["Xodima", "To'lov qabul qilindi, kvitansiya chiqdi. Endi kameraga qarang: suratga olamiz."],
			["Xodima", "Ko'zoynak yo'q, bosh kiyim yo'q, jilmaymang. Tayyormisiz?"]], take_photo))

## Osh yuzasi: guruch donalari, sabzi tolalari, no'xat (bir marta yasaladi).
static var _osh_t: ImageTexture
static func _osh_tex() -> ImageTexture:
	if _osh_t:
		return _osh_t
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	var rg := RandomNumberGenerator.new()
	rg.seed = 77
	for y in 64:
		for x in 64:
			var r := rg.randf()
			var c := Color(0.93, 0.8, 0.55) if r < 0.55 else (Color(0.95, 0.5, 0.15) if r < 0.85 else (Color(0.78, 0.62, 0.3) if r < 0.95 else Color(0.45, 0.28, 0.14)))
			img.set_pixel(x, y, c.darkened(rg.randf() * 0.12))
	_osh_t = ImageTexture.create_from_image(img)
	return _osh_t

## Kassir pulni sanaydi (M_Count) va yana navbatdagini kutadi.
func _count_cash(k) -> void:
	if k == null or not is_instance_valid(k) or not Humanoid.has_anim(k, "M_Count"):
		return
	Humanoid.play(k, "M_Count")
	await _wait(1.6)
	if is_instance_valid(k):
		Humanoid.play(k, "M_IdleShift")

## Kassa cheki telefonga SMS bo'lib keladi (naqd bozor/tandirda chek yo'q, real hayotdagidek).
func _receipt(what: String, sum: int) -> void:
	main.state.message(title(inside) if inside != "" else "Kassa", "Chek: %s — %s so'm. Rahmat!" % [what, UI.fmt(sum)])

## Umumiy to'lov paneli: karta yoki naqd. on_ok to'lov o'tganda chaqiriladi.
func _pay_panel(head: String, sum: int, reason: String, on_ok: Callable) -> void:
	var vb := _open_panel(head, 560, 400)
	_txt(vb, "To'lov: %s so'm" % UI.fmt(sum), 26, UI.GOLD)
	_txt(vb, "Balansingiz: %s so'm" % UI.fmt(int(main.state.money)), 16, Color(0.75, 0.85, 0.9))
	var err := _txt(vb, "", 15, Color(1, 0.55, 0.45))
	for how in ["Bank kartasi (terminal)", "Naqd pul"]:
		var hw: String = how
		vb.add_child(UI.btn(hw, func():
			if int(main.state.money) < sum:
				err.text = "Pul yetmaydi: yana %s so'm kerak. Ishlab keling (taksi, yetkazish)." % UI.fmt(sum - int(main.state.money))
				Sound.ui("ui_error", -6.0)
				return
			_paid_card = hw.begins_with("Bank")
			main.state.add_money(-sum, reason)
			Sound.ui("cash", -6.0)
			main.hud.toast(("Karta: " if hw.begins_with("Bank") else "Naqd: ") + "%s so'm to'landi" % UI.fmt(sum), UI.NEON)
			if _paid_card:
				_receipt(reason, sum)
			_close_panel()
			on_ok.call(), 18))
	vb.add_child(UI.btn("Keyinroq (Esc)", _close_panel, 16))

## Surat: kamera o'yinchining yuziga, 3-2-1, chaqnash. Birinchi safar jilmaysangiz qaytadan.
func take_photo() -> void:
	if lock:
		return
	lock = true
	var f = main.foot
	var d: float = ROOMS["dxm"]["d"]
	var camp: Vector3 = origin + Vector3(_win_x(2) - 0.55, 1.45, d - 2.5)
	f.position = origin + Vector3(_win_x(2) - 0.3, 0.05, d - 3.15)
	f.velocity = Vector3.ZERO
	var to: Vector3 = camp - f.position
	f.facing = atan2(to.x, to.z)
	f.model.rotation.y = f.facing
	Humanoid.prop(f.model, "", false)
	_pact("O_PhotoPose", 30.0)
	main.free_cam = true
	var head: Vector3 = f.position + Vector3(0, 1.6, 0)
	main.cam.global_position = head + (camp - head).normalized() * 0.95 + Vector3(0, 0.04, 0)
	main.cam.look_at(head, Vector3.UP)
	main.cam.reset_physics_interpolation()
	await _wait(0.8)
	var tries := int(dx.get("tries", 0))
	for n in [3, 2, 1]:
		_count_l.text = str(n)
		_count_l.visible = true
		Sound.ui("ui_click", -10.0)
		await _wait(0.65)
	_count_l.visible = false
	var img: Image = null
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		img = get_viewport().get_texture().get_image()
	_flash.color.a = 1.0
	create_tween().tween_property(_flash, "color:a", 0.0, 0.5)
	Sound.ui("ui_open", -4.0)
	dx["tries"] = tries + 1
	if tries == 0 and not instant and _rng.randf() < 0.55:
		await _wait(0.6)
		_say("Xodima", "Jilmaydingiz! Pasportga jiddiy turish kerak. Yana bir marta.")
		await _wait(1.6)
		lock = false
		take_photo()
		return
	if img and not img.is_empty():
		var s := mini(img.get_width(), img.get_height())
		var cw := int(s * 0.42)
		var ch := int(s * 0.54)
		var crop := img.get_region(Rect2i(img.get_width() / 2 - cw / 2, img.get_height() / 2 - ch / 2 - int(s * 0.03), cw, ch))
		crop.resize(210, 270, Image.INTERPOLATE_BILINEAR)
		dx["photo"] = crop
	await _wait(0.5)
	main.free_cam = false
	main._snap_camera()
	lock = false
	_pfree()
	dx["stage"] = "finger"
	_hold = 0.0
	_say("Xodima", "Zo'r chiqdi. Endi o'ng qo'l ko'rsatkich barmog'ini skanerga qo'ying va bosib turing.")

func finger_done() -> void:
	dx["stage"] = "sign"
	_hold = 0.0
	_pfree()
	Sound.ui("ui_open", -6.0)
	main.hud.toast("Barmoq izi olindi ✓", UI.NEON)
	main.story.say([["Xodima", "Barmoq izi bazaga tushdi. Oxirgisi: planshetga imzo cheking."]], _dxm_sign)

func _dxm_sign() -> void:
	_sign_panel("Elektron imzo", "Imzoingiz ID kartaga tushadi. Sichqoncha bilan chizing.", func(strokes: Array):
		sign_done(strokes))
	_at_counter(_win_x(2) + 0.7)
	_pact("O_Sign", 600.0, "pen")

func sign_done(strokes: Array) -> void:
	_pfree()
	dx["sign"] = strokes
	dx["stage"] = "print"
	_say("Xodima", "Hammasi tayyor. Karta chop etilyapti, bir daqiqa kuting.")
	await _wait(PRINT_T)
	if inside != "dxm" or String(dx.get("stage", "")) != "print":
		return
	dx["stage"] = "take"
	Sound.ui("msg", -6.0)
	main.hud.toast("ID kartangiz tayyor: 3-oynadan oling", UI.GOLD)

func _take_card_anim() -> void:
	if main.foot == null or inside != "dxm":
		return
	_at_counter(_win_x(2))
	_pact("O_TakeCard", -1.0, "card")
	await _wait(3.0)
	if inside == "dxm":
		_pact("O_Salom")
		await _wait(2.6)
		if inside == "dxm":
			_pfree()

## 14 xonali JShShIR: jins va asr, tug'ilgan sana (KKOOYY), tuman kodi, tartib raqam, nazorat raqami.
static func make_pinfl(f: Dictionary, rg: RandomNumberGenerator) -> String:
	var y := int(f["year"])
	var g := (3 if y < 2000 else 5) + (1 if int(f["sex"]) == 1 else 0)
	var s := "%d%02d%02d%02d%03d%03d" % [g, int(f["day"]), int(f["mon"]), y % 100, 260 + rg.randi() % 20, rg.randi() % 1000]
	var wts := [7, 3, 1]
	var sum := 0
	for i in s.length():
		sum += int(s[i]) * int(wts[i % 3])
	return s + str(sum % 10)

func _id_panel() -> void:
	if not dx.has("card"):
		var f: Dictionary = dx["form"]
		var today: Array = [int(main.state.day) % 28 + 1, 12, 2026]
		dx["card"] = {"fam": String(f["fam"]).to_upper(), "ism": String(f["ism"]).to_upper(), "ota": String(f["ota"]).to_upper(),
			"birth": "%02d.%02d.%d" % [int(f["day"]), int(f["mon"]), int(f["year"])], "sex": "ERKAK / M" if int(f["sex"]) == 0 else "AYOL / F",
			"place": BIRTH_PLACES[int(f["place"])], "no": "AD%07d" % (_rng.randi() % 10000000), "pinfl": make_pinfl(f, _rng),
			"given": "%02d.%02d.%d" % today, "until": "%02d.%02d.%d" % [today[0], today[1], int(today[2]) + 10], "by": "DXM 26001"}
	var c: Dictionary = dx["card"]
	var vb := _open_panel("ID karta tayyor", 760, 620)
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.83, 0.91, 0.93)
	sb.border_color = Color(0.25, 0.5, 0.58)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	card.add_theme_stylebox_override("panel", sb)
	vb.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	card.add_child(cv)
	cv.add_child(UI.ikat_strip(6.0))
	var hd := UI.lbl("O'ZBEKISTON RESPUBLIKASI · SHAXS GUVOHNOMASI", 18, Color(0.08, 0.28, 0.36), false)
	hd.add_theme_font_override("font", UI.title_font(700))
	cv.add_child(hd)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	cv.add_child(row)
	var ph := TextureRect.new()
	ph.custom_minimum_size = Vector2(150, 192)
	ph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if dx.get("photo") is Image:
		ph.texture = ImageTexture.create_from_image(dx["photo"])
	else:
		var gi := Image.create(4, 5, false, Image.FORMAT_RGB8)
		gi.fill(Color(0.6, 0.65, 0.7))
		ph.texture = ImageTexture.create_from_image(gi)
	row.add_child(ph)
	var fv := VBoxContainer.new()
	fv.add_theme_constant_override("separation", 2)
	row.add_child(fv)
	for it in [["Familiya", c["fam"]], ["Ism", c["ism"]], ["Otasining ismi", c["ota"]], ["Tug'ilgan sana", c["birth"]], ["Jinsi", c["sex"]],
			["Karta raqami", c["no"]], ["Berilgan / Amal qiladi", "%s  →  %s" % [c["given"], c["until"]]]]:
		fv.add_child(UI.lbl(String(it[0]).to_upper(), 11, Color(0.3, 0.42, 0.48), false))
		var v := UI.lbl(String(it[1]), 18, Color(0.05, 0.08, 0.12), false)
		v.add_theme_font_override("font", UI.body_font(700))
		fv.add_child(v)
	var bot := HBoxContainer.new()
	cv.add_child(bot)
	var sig := SignPad.new()
	sig.readonly = true
	sig.paper = false
	sig.custom_minimum_size = Vector2(200, 70)
	sig.strokes = dx.get("sign", [])
	bot.add_child(sig)
	var pv := VBoxContainer.new()
	bot.add_child(pv)
	pv.add_child(UI.lbl("JShShIR", 11, Color(0.3, 0.42, 0.48), false))
	var pl := UI.lbl(String(c["pinfl"]), 22, Color(0.05, 0.08, 0.12), false)
	pl.add_theme_font_override("font", UI.body_font(800))
	pv.add_child(pl)
	var mrz := UI.lbl("IUUZB%s<%s<<<<\n%s<<%s<<<<<<<<<<<" % [c["no"], c["pinfl"], String(c["fam"]).replace(" ", "<").replace("'", ""), String(c["ism"]).replace("'", "")], 13, Color(0.15, 0.2, 0.25), false)
	cv.add_child(mrz)
	vb.add_child(UI.btn("Kartani olish", func():
		_close_panel()
		give_id(), 20))

func give_id() -> void:
	var st = main.state
	var c: Dictionary = dx.get("card", {})
	st.passport = true
	st.id_card = c.duplicate()
	if dx.get("photo") is Image:
		(dx["photo"] as Image).save_png("user://id_photo.png")
	dx["stage"] = "done"
	_ticket_l.visible = false
	_take_card_anim()
	st.message("DXM", "Biometrik ID kartangiz berildi. Karta: %s · JShShIR: %s. Telefon → Hujjatlar." % [c.get("no", ""), c.get("pinfl", "")])
	Sound.ui("mission_done", -6.0)
	main.hud.toast("ID karta olindi! Endi SIM karta olishingiz mumkin", UI.NEON)
	main.story.say([["Xodima", "Tabriklayman, %s! Kartangiz 10 yil amal qiladi. Yo'qotmang." % String(c.get("ism", "")).capitalize()],
		["Siz", "Rahmat! Ikki soatda bitdi-ya."]], func(): pass)
	main.save_game()

# ----- SIM do'koni -----

func _build_sim(w: float, d: float) -> void:
	var green := Color(0.1, 0.62, 0.42)
	_shell(w, d, Color(0.96, 0.96, 0.95), green, "white", Color.WHITE, 1.0, Color(0.97, 0.98, 1.0))
	_box(Vector3(w, 0.5, 0.05), Vector3(0, 3.6, d - 0.05), _m(green, 0.5, 0.0, "", 1.0, 0.6), false)
	_sign("Aloqa+", Vector3(0, 3.6, d - 0.09), 110, Color.WHITE)
	# shior derazalardan yuqorida, yashil lentada (avval deraza ustiga tushardi)
	_box(Vector3(0.04, 0.42, d - 1.0), Vector3(-w / 2.0 + 0.03, 3.55, d / 2.0), _m(green, 0.5, 0.0, "", 1.0, 0.4), false)
	_sign("4G hamma joyda · Har oy bonus", Vector3(-w / 2.0 + 0.07, 3.55, d / 2.0), 40, Color.WHITE, PI / 2.0, false)
	_sim_dress(w, d, green)
	var cnt := _m(Color(0.95, 0.95, 0.96), 0.3)
	_box(Vector3(4.0, 1.05, 0.7), Vector3(0, 0.525, d - 2.0), cnt)
	_box(Vector3(4.1, 0.06, 0.8), Vector3(0, 1.08, d - 2.0), _m(green, 0.3), false)
	_box(Vector3(0.45, 0.3, 0.03), Vector3(0.9, 1.3, d - 1.95), _m(Color(0.4, 0.85, 0.6), 0.2, 0.0, "", 1.0, 1.4), false).rotation.y = PI
	_npc(Vector3(0, 0, d - 1.3), PI, "M_IdleShift", "Konsultant")
	_spot(Vector3(0, 0, d - 2.9), 1.5, func(): return "E: Konsultant bilan gaplashish" if not main.state.sim else "E: Tarif, powerbank", _sim_talk)
	# vitrina stollari va telefon maketlari
	for i in 2:
		var x := -2.6 + float(i) * 5.2
		_box(Vector3(2.2, 0.9, 1.0), Vector3(x, 0.45, 4.2), _m(Color(0.85, 0.86, 0.88), 0.3, 0.1))
		for k in 5:
			for side in [-1.0, 1.0]:
				# tik turgan telefon maketi: tagkursi, qora korpus, yorug' ekran, xavfsizlik simi
				var st := Node3D.new()
				st.position = Vector3(x - 0.8 + float(k) * 0.4, 0.9, 4.2 + side * 0.25)
				st.rotation.y = 0.0 if side < 0.0 else PI
				room.add_child(st)
				_box(Vector3(0.12, 0.02, 0.1), Vector3(0, 0.01, 0), _m(Color(0.75, 0.76, 0.78), 0.3, 0.6), false, st)
				var body := _box(Vector3(0.08, 0.16, 0.01), Vector3(0, 0.1, 0.0), _m(Color(0.08, 0.08, 0.1), 0.2, 0.6), false, st)
				body.rotation.x = 0.3
				var scr := _box(Vector3(0.07, 0.145, 0.004), Vector3(0, 0.1, -0.007), _m(Color.from_hsv(fmod(float(k) / 5.0 + (0.5 if side > 0.0 else 0.0), 1.0), 0.55, 1.0), 0.2, 0.0, "", 1.0, 1.1), false, st)
				scr.rotation.x = 0.3
				_cyl(0.004, 0.12, Vector3(0.03, 0.012, 0.05), _m(Color(0.2, 0.2, 0.22), 0.5), false, st).rotation.x = PI / 2.0
			_sign(["Lochin S", "Yulduz 5", "Tez A2", "Sharq X", "Nur Mini"][k] + "\n%s" % UI.fmt([1890000, 2450000, 1290000, 3900000, 990000][k]), Vector3(x - 0.8 + float(k) * 0.4, 0.95, 4.2 - 0.47), 14, Color(0.15, 0.2, 0.22), PI, false)
	_npc(Vector3(2.4, 0, 3.4), 0.0, "M_Phone", "", Color(0, 0, 0, 0), "phone")
	_plant(Vector3(w / 2.0 - 0.7, 0, d - 0.7))
	_plant(Vector3(-w / 2.0 + 0.7, 0, d - 0.7))
	for i in 3:
		_chair(Vector3(-w / 2.0 + 1.0, 0, 1.6 + float(i) * 0.6), PI / 2.0, green)

## SIM do'koni bezaklari: aksessuar devori, tarif plakatlari, ekran, terminal, X-banner. MR 1274
func _sim_dress(w: float, d: float, green: Color) -> void:
	var dark := _m(Color(0.12, 0.13, 0.15), 0.4, 0.3)
	var white := _m(Color(0.97, 0.97, 0.97), 0.4)
	# orqa devor: peshtaxta ikki yonida teshikli panel va ilingan aksessuarlar
	for sx in [-1.0, 1.0]:
		var cx: float = sx * 3.6
		_box(Vector3(2.4, 1.9, 0.04), Vector3(cx, 2.05, d - 0.08), _m(Color(0.9, 0.9, 0.88), 0.6), false)
		_box(Vector3(2.4, 0.2, 0.06), Vector3(cx, 3.08, d - 0.1), _m(green, 0.5, 0.0, "", 1.0, 0.3), false)
		_sign("AKSESSUARLAR" if sx < 0.0 else "G'ILOFLAR", Vector3(cx, 3.08, d - 0.14), 30, Color.WHITE)
		for r in 4:
			for c in 6:
				var hx: float = cx - 1.0 + float(c) * 0.4
				var hy := 1.35 + float(r) * 0.42
				_cyl(0.006, 0.08, Vector3(hx, hy + 0.12, d - 0.14), _m(Color(0.6, 0.6, 0.62), 0.3, 0.8), false).rotation.x = PI / 2.0
				var hue := fmod(float(r * 6 + c) * 0.137 + (0.3 if sx > 0.0 else 0.0), 1.0)
				# qadoq: rangli quti, oldida shaffof oyna o'rnida oq yorliq
				_box(Vector3(0.22, 0.3, 0.05), Vector3(hx, hy, d - 0.15), _m(Color.from_hsv(hue, 0.45, 0.85), 0.5), false)
				_box(Vector3(0.14, 0.12, 0.005), Vector3(hx, hy + 0.03, d - 0.178), white, false)
	# peshtaxtada to'lov terminali va SIM kartalar qutisi
	_box(Vector3(0.1, 0.04, 0.18), Vector3(-0.9, 1.13, d - 2.1), dark, false)
	_box(Vector3(0.08, 0.005, 0.07), Vector3(-0.9, 1.153, d - 2.14), _m(Color(0.3, 0.9, 0.5), 0.2, 0.0, "", 1.0, 1.2), false)
	_box(Vector3(0.3, 0.08, 0.15), Vector3(-0.3, 1.15, d - 1.85), _m(green.darkened(0.2), 0.4), false)
	# peshtaxta ustida ekran: tariflar
	_box(Vector3(1.6, 0.92, 0.06), Vector3(0, 2.45, d - 0.1), dark, false)
	var tv := _sign("TARIFLAR\nStart · 30 000\nFaol · 55 000\nCheksiz · 90 000", Vector3(0, 2.45, d - 0.14), 30, Color(0.55, 1.0, 0.75))
	tv.font = UI.body_font(700)
	# o'ng devorda uchta tarif plakati (derazalar orasida)
	for i in 3:
		var pz := d / 2.0 - 0.7 + float(i) * 0.7
		_box(Vector3(0.03, 0.85, 0.6), Vector3(w / 2.0 - 0.03, 2.1, pz), _m(Color.from_hsv(0.42 + float(i) * 0.05, 0.6, 0.55), 0.5), false)
		_sign(["START", "FAOL", "CHEKSIZ"][i] + "\n" + ["10 GB", "30 GB", "∞"][i], Vector3(w / 2.0 - 0.06, 2.15, pz), 22, Color.WHITE, -PI / 2.0, false)
	# kirishda X-banner
	var xb := Node3D.new()
	xb.position = Vector3(2.2, 0, 1.3)
	xb.rotation.y = -0.5
	room.add_child(xb)
	_box(Vector3(0.6, 1.6, 0.02), Vector3(0, 1.0, 0), _m(green, 0.5), false, xb)
	_sign("YANGI\nRAQAM\n5 daqiqada", Vector3(0, 1.2, -0.02), 16, Color.WHITE, PI, false, xb)
	_box(Vector3(0.4, 0.03, 0.3), Vector3(0, 0.02, 0), dark, false, xb)

func _sim_talk() -> void:
	var st = main.state
	if st.sim:
		_say("Konsultant", "Raqamingiz ishlayapti. Tarif yoki powerbank kerakmi?")
		_open_menu("sim")
		return
	if not st.passport:
		main.story.say([["Konsultant", "Assalomu alaykum! SIM karta faqat pasport bilan rasmiylashtiriladi, qonun shunaqa."],
			["Konsultant", "Davlat xizmatlari markazidan ID karta oling, keyin kelavering."]], func(): pass)
		return
	main.story.say([["Konsultant", "Assalomu alaykum! Yangi raqam? ID kartangizni bering, bazadan tekshiraman."],
		["Siz", "Mana."],
		["Konsultant", "%s... hammasi joyida. Uchta bo'sh raqam bor, tanlang." % String(st.id_card.get("ism", "")).capitalize() if not st.id_card.is_empty() else "Hammasi joyida. Uchta bo'sh raqam bor, tanlang."]], sim_numbers)

func _rand_number() -> String:
	return "+998 9%d %03d %02d %02d" % [[0, 1, 3, 4, 5, 7, 9][_rng.randi() % 7], _rng.randi() % 1000, _rng.randi() % 100, _rng.randi() % 100]

## Uchta raqam: ikkitasi oddiy, bittasi "chiroyli" (qo'shimcha to'lov).
func sim_numbers() -> void:
	var a := str(_rng.randi_range(1, 9))
	var nice := "+998 9%d %s %s %s" % [[0, 7, 9][_rng.randi() % 3], a.repeat(3), a.repeat(2), a + "0"]
	var opts := [[_rand_number(), 0], [_rand_number(), 0], [nice, PRICE_NICE]]
	var vb := _open_panel("Raqam tanlash", 600, 460)
	_txt(vb, "SIM karta: %s so'm. Chiroyli raqam: +%s so'm." % [UI.fmt(int(main.menus.PRICE_SIM)), UI.fmt(PRICE_NICE)], 16, Color(0.75, 0.85, 0.9))
	for o in opts:
		var oo: Array = o
		vb.add_child(UI.btn("%s%s" % [oo[0], "   ★ chiroyli" if int(oo[1]) > 0 else ""], func():
			_close_panel()
			sim_tariff(String(oo[0]), int(oo[1])), 20))
	vb.add_child(UI.btn("Keyinroq (Esc)", _close_panel, 16))

const SIM_TARIFFS := [["Start", 30000, "10 GB internet, 300 daqiqa"], ["Faol", 55000, "30 GB internet, cheksiz qo'ng'iroq"], ["Cheksiz", 90000, "cheksiz internet va qo'ng'iroq"]]

## Tarif tanlash (oylik to'lov telefon hisobidan yechiladi). MR 1244
func sim_tariff(number: String, extra: int) -> void:
	_say("Konsultant", "Qaysi tarif? Ko'p yursangiz \"Faol\" qulay.")
	var vb := _open_panel("Tarif tanlash", 620, 420)
	for t in SIM_TARIFFS:
		var tt: Array = t
		vb.add_child(UI.btn("%s · oyiga %s so'm · %s" % [tt[0], UI.fmt(main.econ.price(int(tt[1]))), tt[2]], func():
			_close_panel()
			sim_contract(number, extra, tt), 18))
	vb.add_child(UI.btn("Ortga (Esc)", _close_panel, 16))

func sim_contract(number: String, extra: int, tariff: Array = SIM_TARIFFS[0]) -> void:
	_sign_panel("Abonent shartnomasi", "Raqam: %s\nTarif \"%s\": oyiga %s so'm, %s.\nShartnoma pasport ma'lumotlaringizga rasmiylashtirildi." % [number, tariff[0], UI.fmt(main.econ.price(int(tariff[1]))), tariff[2]], func(_s: Array):
		_pay_panel("SIM karta", int(main.menus.PRICE_SIM) + extra, "SIM karta", func(): _sim_install(number, tariff)))

## Konsultant telefoningizni olib SIM ni o'rnatadi, tarmoqni tekshiradi, qaytaradi.
func _sim_install(number: String, tariff: Array) -> void:
	main.state.stats["tarif"] = String(tariff[0])
	var c: Node3D = npcs.get("Konsultant")
	_say("Konsultant", "Telefoningizni bering, SIM ni o'zim qo'yib beraman.")
	if c:
		Humanoid.prop(c, "phone", true)
		Humanoid.play(c, "M_Phone" if Humanoid.has_anim(c, "M_Phone") else "M_Button")
	await _wait(0.05 if instant else 3.0)
	if c and is_instance_valid(c):
		Humanoid.prop(c, "", false)
	if inside != "sim":
		return
	_say("Konsultant", "Tarmoq ushlayapti, 4G. Mana telefoningiz.")
	give_sim(number)

func give_sim(number: String) -> void:
	var st = main.state
	st.sim = true
	st.phone_number = number
	st.message("Aloqa+", "Raqamingiz faollashtirildi: %s. Ish buyurtmalari endi telefonga keladi." % number)
	Sound.ui("phone_ping", -4.0)
	main.hud.toast("SIM karta olindi: " + number, UI.NEON)
	var c: Node3D = npcs.get("Konsultant")
	if c:
		Humanoid.play(c, "M_Thanks" if Humanoid.has_anim(c, "M_Thanks") else "Idle")
	main.story.say([["Konsultant", "Tabriklayman! SIM faollashdi, telefoningizga xabar keldi."], ["Siz", "Zo'r, endi buyurtmalar keladi."]], func(): pass)
	main.save_game()

# ----- Avtomaktab -----

func _build_school(w: float, d: float) -> void:
	var blue := Color(0.15, 0.3, 0.6)
	_shell(w, d, Color(0.95, 0.93, 0.88), blue, "wood", Color.WHITE, 2.0)
	_sign("AVTOMAKTAB", Vector3(0, 3.8, d - 0.12), 90, blue)
	# qabulxona (o'ngda)
	_box(Vector3(2.2, 1.0, 0.7), Vector3(4.6, 0.5, 2.8), _m(Color(0.9, 0.9, 0.88), 0.4))
	_box(Vector3(2.3, 0.05, 0.8), Vector3(4.6, 1.02, 2.8), _m(blue, 0.4), false)
	_sign("QABUL", Vector3(4.6, 2.2, 3.2), 50, blue, 0.0)
	_npc(Vector3(4.6, -0.03, 3.5), PI, "M_Type", "Administrator")
	_spot(Vector3(4.6, 0, 2.0), 1.3, _school_text, _school_reg)
	# doska va yo'l belgilari
	_box(Vector3(5.0, 1.8, 0.05), Vector3(0, 2.0, d - 0.08), _m(Color(0.95, 0.96, 0.97), 0.3), false)
	_sign("YO'L HARAKATI QOIDALARI", Vector3(0, 2.7, d - 0.12), 44, Color(0.1, 0.15, 0.3))
	var signs := [[Color(0.85, 0.1, 0.1), "STOP"], [Color(0.1, 0.35, 0.8), "P"], [Color(0.9, 0.75, 0.1), "!"], [Color(0.85, 0.1, 0.1), "60"]]
	for i in signs.size():
		var sx := -1.8 + float(i) * 1.2
		var disc := _cyl(0.32, 0.02, Vector3(sx, 1.85, d - 0.12), _m(signs[i][0], 0.5))
		disc.rotation.x = PI / 2.0
		_sign(String(signs[i][1]), Vector3(sx, 1.85, d - 0.14), 46, Color.WHITE)
	_npc(Vector3(-3.2, 0, d - 1.2), PI, "Idle", "Instruktor")
	# kompyuter stollari: 2 qator x 3
	var desk := _m(Color(0.82, 0.8, 0.76), 0.5)
	var dark := _m(Color(0.1, 0.11, 0.13), 0.4, 0.3)
	var k := 0
	for row in 2:
		for col in 3:
			var x := -4.0 + float(col) * 4.0
			var z := 6.5 + float(row) * 2.6
			_box(Vector3(1.4, 0.75, 0.7), Vector3(x, 0.375, z + 0.55), desk)
			_box(Vector3(0.6, 0.38, 0.04), Vector3(x, 1.0, z + 0.75), dark, false)
			_box(Vector3(0.56, 0.34, 0.01), Vector3(x, 1.0, z + 0.725), _m(Color(0.3, 0.55, 0.95), 0.3, 0.0, "", 1.0, 1.5), false)
			_box(Vector3(0.45, 0.02, 0.16), Vector3(x, 0.76, z + 0.4), dark, false)
			var s := _chair(Vector3(x, 0, z), 0.0, blue, Vector3(x, 0.76, z + 0.5), "pc")
			if k in [0, 2, 3, 5]:
				_seat_guest(s, ["M_Type"])
			k += 1

func _school_text() -> String:
	var st = main.state
	if st.licence:
		return "E: Administrator (guvohnomangiz bor)"
	if _school_paid:
		return "Bo'sh kompyuterga o'tiring: nazariy test"
	return "E: Imtihonga yozilish (%s so'm)" % UI.fmt(int(main.menus.PRICE_SCHOOL))

func _school_reg() -> void:
	var st = main.state
	if st.licence:
		_say("Administrator", "Guvohnomangiz bor-ku! Ehtiyot bo'lib haydang.")
		return
	if not st.passport:
		main.story.say([["Administrator", "Ro'yxatdan o'tish uchun ID karta kerak. Davlat xizmatlari markaziga boring."]], func(): pass)
		return
	if _school_paid:
		_say("Administrator", "Ro'yxatdan o'tgansiz. Bo'sh kompyuterga o'tiring, test boshlanadi.")
		return
	main.story.say([["Administrator", "Assalomu alaykum! Imtihonga yozilasizmi? Avval kompyuterda nazariya, keyin shahar bo'ylab amaliy haydash."],
		["Administrator", "To'lov %s so'm. ID kartangizni bering." % UI.fmt(int(main.menus.PRICE_SCHOOL))]], func():
			_pay_panel("Avtomaktab imtihoni", int(main.menus.PRICE_SCHOOL), "Avtomaktab imtihoni", func():
				_school_paid = true
				_say("Administrator", "Rahmat! O'rtadagi bo'sh kompyuterga o'tiring. Omad!")))

## Kompyuterda o'tirganda nazariy test (menus dagi savollar, to'lovsiz).
func _start_quiz() -> void:
	if not _school_paid:
		main.hud.toast("Avval qabulxonada ro'yxatdan o'ting", Color(1, 0.7, 0.35))
		return
	_school_paid = false
	main.menus.start_quiz()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

## Test yiqildi: o'yinchi turadi, qayta yozilish kerak.
func quiz_failed() -> void:
	stand()
	_say("Instruktor", "Qoidalarni yana o'qing, keyin qaytadan yoziling.")

# ----- Kafelar va kassali ovqat joylari -----

func _build_food(id: String, w: float, d: float) -> void:
	var waiter: bool = ROOMS[id]["k"] == "cafe"
	match id:
		"choyxona":
			_shell(w, d, Color(0.94, 0.86, 0.7), Color(0.45, 0.22, 0.12), "terra", Color.WHITE, 1.6, Color(1.0, 0.85, 0.65))
		"osh":
			_shell(w, d, Color(0.95, 0.9, 0.8), Color(0.12, 0.35, 0.5), "terra", Color.WHITE, 1.6, Color(1.0, 0.88, 0.7))
		"kabob":
			_shell(w, d, Color(0.85, 0.75, 0.62), Color(0.3, 0.16, 0.1), "wood", Color.WHITE, 2.0, Color(1.0, 0.8, 0.6))
		"fastfud":
			_shell(w, d, Color(0.97, 0.96, 0.94), Color(0.85, 0.15, 0.12), "white", Color.WHITE, 1.0, Color(1.0, 0.98, 0.95))
		_:
			_shell(w, d, Color(0.92, 0.84, 0.7), Color(0.5, 0.3, 0.15), "terra", Color.WHITE, 1.6, Color(1.0, 0.86, 0.66))
	_sign(String(main.menus.FOOD_TITLES.get(id, title(id))).to_upper(), Vector3(0, 3.8, d - 0.12), 76, Color(0.35, 0.15, 0.08) if id != "fastfud" else Color(0.85, 0.15, 0.12))
	# devordagi suzani (ikat naqsh)
	if id in ["choyxona", "osh", "kabob"]:
		var sm := StandardMaterial3D.new()
		sm.albedo_texture = UI.ikat_tex()
		sm.uv1_scale = Vector3(3, 2, 1)
		sm.roughness = 0.9
		for zz in [d * 0.35, d * 0.7]:
			for s in [-1.0, 1.0]:
				var q := MeshInstance3D.new()
				var qm := QuadMesh.new()
				qm.size = Vector2(1.6, 1.2)
				q.mesh = qm
				q.material_override = sm
				q.position = Vector3(s * (w / 2.0 - 0.03), 2.0, zz + 1.4)
				q.rotation.y = -s * PI / 2.0
				room.add_child(q)
	# oshxona / peshtaxta orqada
	var cx := w / 2.0 - 2.4
	var wood := _m(Color(0.5, 0.33, 0.2), 0.6, 0.0, "wood", 2.0)
	_box(Vector3(3.6, 1.05, 0.7), Vector3(cx, 0.525, d - 1.9), wood)
	_box(Vector3(3.7, 0.05, 0.8), Vector3(cx, 1.07, d - 1.9), _m(Color(0.75, 0.74, 0.7), 0.3), false)
	match id:
		"osh":
			_cyl(0.85, 0.7, Vector3(cx - 0.6, 0.85, d - 0.9), _m(Color(0.12, 0.12, 0.13), 0.5, 0.5), true, null, 0.6)
			var osh_m := StandardMaterial3D.new()
			osh_m.albedo_texture = _osh_tex()
			osh_m.uv1_scale = Vector3(3, 3, 3)
			osh_m.roughness = 0.55
			_cyl(0.8, 0.05, Vector3(cx - 0.6, 1.2, d - 0.9), osh_m)
			# ustida bo'lak go'sht va bosh sarimsoq (osh tayyor)
			for k in 5:
				var ga := float(k) * TAU / 5.0
				_box(Vector3(0.12, 0.05, 0.09), Vector3(cx - 0.6 + cos(ga) * 0.3, 1.245, d - 0.9 + sin(ga) * 0.3), _m(Color(0.36, 0.2, 0.1), 0.7), false).rotation.y = ga
			_cyl(0.06, 0.06, Vector3(cx - 0.6, 1.25, d - 0.9), _m(Color(0.9, 0.85, 0.72), 0.6))
			_box(Vector3(1.0, 0.5, 1.0), Vector3(cx - 0.6, 0.25, d - 0.9), _m(Color(0.55, 0.5, 0.45), 0.9))
			# zal qozoni oldida oshpaz kapgir bilan osh suzadi (ANI O_OshKapgir)
			var qo := _cook(Vector3(cx - 0.6 - 1.05, 0, d - 0.9), PI / 2.0, "M_IdleShift")
			if Humanoid.has_anim(qo, "O_OshKapgir"):
				Humanoid.play(qo, "O_OshKapgir")
				Humanoid.prop(qo, "ladle", true)
			focus = qo
		"kabob":
			_box(Vector3(2.2, 0.85, 0.5), Vector3(cx, 0.425, d - 0.7), _m(Color(0.2, 0.2, 0.22), 0.5, 0.6))
			_box(Vector3(2.0, 0.04, 0.4), Vector3(cx, 0.86, d - 0.7), _m(Color(1.0, 0.35, 0.08), 0.6, 0.0, "", 1.0, 3.0), false)
			# sixlar: po'lat six, ustida go'sht va dumba bo'laklari navbatma-navbat
			var meat := _m(Color(0.42, 0.2, 0.1), 0.75)
			var fat := _m(Color(0.88, 0.8, 0.62), 0.6)
			var steel_s := _m(Color(0.7, 0.7, 0.72), 0.3, 0.9)
			for i in 6:
				var sx := cx - 0.8 + float(i) * 0.32
				_box(Vector3(0.008, 0.008, 0.62), Vector3(sx, 0.92, d - 0.7), steel_s, false)
				for j in 5:
					_box(Vector3(0.045, 0.04, 0.05), Vector3(sx, 0.925, d - 0.86 + float(j) * 0.075), fat if j % 2 == 1 else meat, false)
			_light(Vector3(cx, 1.2, d - 0.7), 0.8, 4.0, Color(1.0, 0.5, 0.2))
			# mangal tutuni (kulrang) va ustidagi tutun so'rgich
			_steam(Vector3(cx - 0.5, 1.0, d - 0.7), 28, Color(0.5, 0.5, 0.53, 0.55))
			_steam(Vector3(cx + 0.5, 1.0, d - 0.7), 28, Color(0.5, 0.5, 0.53, 0.55))
			_box(Vector3(2.4, 0.5, 0.7), Vector3(cx, 2.7, d - 0.65), _m(Color(0.6, 0.6, 0.62), 0.35, 0.8), false)
			_cook(Vector3(cx, 0, d - 0.2), PI, "M_Work")
		"somsa":
			_tandir(Vector3(-w / 2.0 + 1.3, 0, d - 1.4))
			# somsapaz tandir og'zidan issiq somsani uzib oladi (ANI O_Tandir)
			var tz := Vector3(-w / 2.0 + 1.3, 0, d - 1.4)
			var sp := tz + Vector3(1.0, 0, -0.2)
			var sb := _cook(sp, atan2(tz.x - sp.x, tz.z - sp.z), "M_Work")
			# kosov (uzun temir cho'p) bilan tandir devoridan somsa ko'chiradi (ANI O_SomsaOl); yo'q bo'lsa qo'l bilan
			if Humanoid.has_anim(sb, "O_SomsaOl"):
				Humanoid.play(sb, "O_SomsaOl")
				Humanoid.prop(sb, "kosov", true)
			elif Humanoid.has_anim(sb, "O_Tandir"):
				Humanoid.play(sb, "O_Tandir")
			focus = sb
			_steam(tz + Vector3(0, 1.1, 0), 14)
			_tandir(Vector3(-w / 2.0 + 3.0, 0, d - 1.1))
			# xamir stoli: zuvala, o'qlov, tayyor somsalar patnisda
			var tb := Vector3(-w / 2.0 + 2.2, 0, d - 3.0)
			_box(Vector3(1.6, 0.85, 0.8), tb + Vector3(0, 0.425, 0), _m(Color(0.5, 0.33, 0.2), 0.6, 0.0, "wood", 1.0))
			_box(Vector3(1.5, 0.02, 0.7), tb + Vector3(0, 0.86, 0), _m(Color(0.93, 0.9, 0.85), 0.9), false)
			for k in 5:
				_ball(0.06, tb + Vector3(-0.5 + float(k) * 0.12, 0.9, -0.15), _m(Color(0.95, 0.92, 0.86), 0.9)).scale = Vector3(1, 0.6, 1)
			_cyl(0.025, 0.5, tb + Vector3(0.3, 0.9, 0.1), _m(Color(0.75, 0.55, 0.3), 0.6)).rotation.z = PI / 2.0
			_npc(tb + Vector3(0, 0, 0.6), PI, "M_IdleShift", "", Color(0.95, 0.95, 0.95))
			for i in 8:
				_ball(0.07, Vector3(cx - 1.3 + float(i % 4) * 0.18, 1.12, d - 1.95 + float(i / 4) * 0.15), _m(Color(0.85, 0.6, 0.3), 0.7))
		"fastfud":
			_box(Vector3(3.4, 0.9, 0.06), Vector3(cx, 2.6, d - 0.08), _m(Color(0.1, 0.1, 0.12), 0.4, 0.0, "", 1.0, 0.2), false)
			var mb := _sign("MENYU\n" + "\n".join(main.menus.FOOD["fastfud"].map(func(it): return "%s — %s" % [it[0], UI.fmt(int(it[1]))])), Vector3(cx, 2.6, d - 0.12), 28, Color(1.0, 0.85, 0.3), PI, false)
			mb.line_spacing = 2
		_:
			_cyl(0.25, 0.6, Vector3(cx - 1.2, 1.37, d - 1.9), _m(Color(0.75, 0.6, 0.3), 0.3, 0.8))
			_cyl(0.12, 0.08, Vector3(cx - 1.2, 1.71, d - 1.9), _m(Color(0.75, 0.6, 0.3), 0.3, 0.8))
	var cook := _npc(Vector3(cx + 0.9, 0, d - 1.0), PI, "M_IdleShift", "", Color(0.95, 0.95, 0.93))
	cook.name = "Oshpaz"
	if waiter:
		npcs["Ofitsiant"] = _npc(Vector3(cx - 1.8, 0, d - 3.0), -PI / 2.0, "Idle", "", Color(0.96, 0.96, 0.95))
	else:
		npcs["Kassir"] = _npc(Vector3(cx, 0, d - 1.3), PI, "M_IdleShift", "", Color(0.85, 0.15, 0.12) if id == "fastfud" else Color(0.95, 0.95, 0.92))
		_spot(Vector3(cx, 0, d - 2.8), 1.4, _counter_text, _counter_cb)
		_make_queue([Vector3(cx + 0.6, 0, d - 2.5), Vector3(cx + 0.7, 0, d - 3.3), Vector3(cx + 0.8, 0, d - 4.1)], 0.0)
	# stollar
	var nx := int((w - 5.5) / 3.2)
	var nz := int((d - 5.0) / 2.8)
	var tc := _m(Color(0.6, 0.4, 0.25), 0.5, 0.0, "wood", 1.5) if id != "fastfud" else _m(Color(0.95, 0.95, 0.95), 0.3)
	var chc := Color(0.45, 0.25, 0.15) if id != "fastfud" else Color(0.85, 0.15, 0.12)
	for ix in nx:
		for iz in nz:
			var x := -w / 2.0 + 2.0 + float(ix) * 3.2
			var z := 3.2 + float(iz) * 2.8
			if id == "choyxona":
				_suri(Vector3(x + 0.6, 0, z))
				continue
			_box(Vector3(1.2, 0.05, 0.8), Vector3(x, 0.75, z), tc, false)
			var sb := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = Vector3(1.1, 0.75, 0.7)
			cs.shape = sh
			sb.add_child(cs)
			sb.position = Vector3(x, 0.375, z)
			room.add_child(sb)
			_box(Vector3(0.08, 0.72, 0.08), Vector3(x, 0.36, z), _m(Color(0.2, 0.2, 0.22), 0.4, 0.7), false)
			_box(Vector3(0.6, 0.03, 0.5), Vector3(x, 0.015, z), _m(Color(0.2, 0.2, 0.22), 0.4, 0.7), false)
			var busy := _rng.randf() < 0.55
			var cl: Array = []
			for side in [-1.0, 1.0]:
				for off in [-0.3, 0.3]:
					var yaw := 0.0 if side < 0 else PI
					var s := _chair(Vector3(x + off, 0, z + side * 0.8), yaw, chc, Vector3(x + off, 0.78, z + side * 0.2))
					cl.append(s)
			if busy:
				var nn := 1 + _rng.randi() % 3
				for i in nn:
					var s: Dictionary = cl[[0, 3, 1, 2][i]]
					_seat_guest(s, ["M_SitTalk", "M_Sit", "M_Sit", "M_SitDrink"])
					_plate(s["table"] - origin, id)
	if id == "choyxona":
		# samovar, choy javoni, suzana va lagan devorda
		var sv := Vector3(-w / 2.0 + 1.0, 0, d - 1.0)
		_box(Vector3(1.4, 0.9, 0.6), sv + Vector3(0.3, 0.45, 0), _m(Color(0.4, 0.24, 0.12), 0.6, 0.0, "wood", 1.0))
		var brass := _m(Color(0.85, 0.62, 0.25), 0.25, 0.9)
		_cyl(0.18, 0.42, sv + Vector3(0, 1.11, 0), brass, false, null, 0.22)
		_cyl(0.08, 0.12, sv + Vector3(0, 1.38, 0), brass)
		_ball(0.07, sv + Vector3(0, 1.47, 0), _m(Color(0.12, 0.35, 0.7), 0.25))
		_cyl(0.015, 0.1, sv + Vector3(0.2, 1.0, 0), brass).rotation.z = PI / 2.0
		for k in 4:
			_cyl(0.04, 0.05, sv + Vector3(0.45 + float(k) * 0.1, 0.93, 0.1), _m(Color(0.12, 0.35, 0.7), 0.25), false, null, 0.028)
		var sz := _m(Color(0.75, 0.15, 0.15), 0.95)
		_box(Vector3(2.2, 1.4, 0.03), Vector3(0, 2.6, d - 0.06), _m(Color(0.95, 0.88, 0.72), 0.95), false)
		for k in 5:
			_cyl(0.18, 0.02, Vector3(-0.8 + float(k) * 0.4, 2.6 + (0.3 if k % 2 == 0 else -0.25), d - 0.08), sz).rotation.x = PI / 2.0
		_cyl(0.42, 0.04, Vector3(w / 2.0 - 0.06, 2.6, d / 2.0), _m(Color(0.15, 0.4, 0.62), 0.3)).rotation.z = PI / 2.0
		_cyl(0.3, 0.045, Vector3(w / 2.0 - 0.07, 2.6, d / 2.0), _m(Color(0.95, 0.92, 0.85), 0.3)).rotation.z = PI / 2.0
	if id in ["choyxona", "osh"]:
		# shahar detali 70: devorda gilam va choynak-piyolali tokcha (kirish devorida)
		_gilam(Vector3(-w / 2.0 + 3.0, 2.45, 0.07), 0.0, Vector2(1.7, 2.3), 1 if id == "osh" else 0)
		_tokcha(Vector3(w / 2.0 - 2.6, 0, 0.07), 0.0)
	_plant(Vector3(-w / 2.0 + 0.7, 0, 0.8))

static var _gilam_tex := {}
## Devor gilami: to'q qizil maydon, markazda gul (medalyon), chetlarida naqshli hoshiya,
## pastida popuk. Tekstura kodda chiziladi va turi bo'yicha bir marta yaratiladi.
func _gilam(pos: Vector3, yaw: float, size: Vector2, kind := 0) -> void:
	if not _gilam_tex.has(kind):
		var W := 192
		var Hh := 260
		var pal: Array = [[Color(0.45, 0.06, 0.07), Color(0.12, 0.1, 0.25), Color(0.9, 0.78, 0.55), Color(0.08, 0.22, 0.3)],
			[Color(0.12, 0.16, 0.32), Color(0.5, 0.08, 0.08), Color(0.92, 0.82, 0.6), Color(0.6, 0.35, 0.1)]][kind % 2]
		var img := Image.create(W, Hh, false, Image.FORMAT_RGB8)
		img.fill(pal[0])
		var b := 18
		img.fill_rect(Rect2i(0, 0, W, b), pal[1])
		img.fill_rect(Rect2i(0, Hh - b, W, b), pal[1])
		img.fill_rect(Rect2i(0, 0, b, Hh), pal[1])
		img.fill_rect(Rect2i(W - b, 0, b, Hh), pal[1])
		# hoshiyadagi takror naqsh (kichik rombchalar)
		for t in range(4, W, 14):
			for yy in [9, Hh - 9]:
				for k in 4:
					img.fill_rect(Rect2i(t + k, yy - k, 8 - k * 2, 1), pal[2])
					img.fill_rect(Rect2i(t + k, yy + k, 8 - k * 2, 1), pal[2])
		for t in range(4, Hh, 14):
			for xx in [9, W - 9]:
				for k in 4:
					img.fill_rect(Rect2i(xx - k, t + k, 1, 8 - k * 2), pal[2])
					img.fill_rect(Rect2i(xx + k, t + k, 1, 8 - k * 2), pal[2])
		img.fill_rect(Rect2i(b, b, W - 2 * b, 2), pal[2])
		img.fill_rect(Rect2i(b, Hh - b - 2, W - 2 * b, 2), pal[2])
		img.fill_rect(Rect2i(b, b, 2, Hh - 2 * b), pal[2])
		img.fill_rect(Rect2i(W - b - 2, b, 2, Hh - 2 * b), pal[2])
		# markaziy medalyon va burchak gullari (romb + ichki to'rtburchak)
		var cx := W / 2
		var cy := Hh / 2
		for y in Hh:
			for x in W:
				var dx := absi(x - cx)
				var dy := absi(y - cy)
				var m := dx * 1.3 + dy
				if m < 70 and m > 62:
					img.set_pixel(x, y, pal[2])
				elif m <= 62 and m > 44:
					img.set_pixel(x, y, pal[1])
				elif m <= 44 and m > 40:
					img.set_pixel(x, y, pal[2])
				elif m <= 20:
					img.set_pixel(x, y, pal[3])
				for c in [Vector2i(b + 22, b + 22), Vector2i(W - b - 22, b + 22), Vector2i(b + 22, Hh - b - 22), Vector2i(W - b - 22, Hh - b - 22)]:
					var mm := absi(x - c.x) + absi(y - c.y)
					if mm < 14 and mm > 9:
						img.set_pixel(x, y, pal[2])
					elif mm <= 6:
						img.set_pixel(x, y, pal[3])
		# tuk shovqini: gilam tekis bo'yoq bo'lib ko'rinmasin
		var rng := RandomNumberGenerator.new()
		rng.seed = 70 + kind
		for i in 9000:
			var x := rng.randi() % W
			var y := rng.randi() % Hh
			img.set_pixel(x, y, img.get_pixel(x, y).darkened(rng.randf_range(0.0, 0.18)))
		img.generate_mipmaps()
		_gilam_tex[kind] = ImageTexture.create_from_image(img)
	var gm := StandardMaterial3D.new()
	gm.albedo_texture = _gilam_tex[kind]
	gm.roughness = 1.0
	_quad(size, pos, gm, yaw)
	var fw := Vector3(sin(yaw), 0, cos(yaw))
	var rt := Vector3(cos(yaw), 0, -sin(yaw))
	# popuklar pastda va yog'och xoda tepada
	var fr := _m(Color(0.92, 0.85, 0.7), 0.95)
	for k in 14:
		var bp := pos + rt * (-size.x / 2.0 + 0.06 + float(k) * (size.x - 0.12) / 13.0) + Vector3(0, -size.y / 2.0 - 0.05, 0) + fw * 0.01
		_box(Vector3(0.02, 0.1, 0.01), bp, fr, false)
	var rod := _cyl(0.025, size.x + 0.2, pos + Vector3(0, size.y / 2.0 + 0.03, 0) + fw * 0.03, _m(Color(0.4, 0.25, 0.12), 0.5))
	rod.rotation = Vector3(0, yaw, PI / 2.0)

## Devor tokchasi: oq suvoqli ravoq, ichida ikki tokcha, chinni choynak va to'rtta piyola,
## pastda lagan (shahar detali 70).
func _tokcha(base: Vector3, yaw: float) -> void:
	var fw := Vector3(sin(yaw), 0, cos(yaw))
	var rt := Vector3(cos(yaw), 0, -sin(yaw))
	var plaster := _m(Color(0.96, 0.94, 0.89), 0.95)
	var back := _m(Color(0.78, 0.72, 0.62), 0.95)
	var W := 1.1
	var y0 := 1.25
	var y1 := 2.75
	_quad(Vector2(W, y1 - y0), base + Vector3(0, (y0 + y1) / 2.0, 0) + fw * 0.005, back, yaw)
	for sx in [-1.0, 1.0]:
		_box(Vector3(0.12, y1 - y0 + 0.1, 0.18), base + rt * (sx * (W / 2.0 + 0.06)) + Vector3(0, (y0 + y1) / 2.0, 0) + fw * 0.09, plaster, false)
	# ravoq: yarim aylana bo'ylab kichik bo'laklar
	for k in 13:
		var a := PI * float(k) / 12.0
		var p := base + rt * (cos(a) * (W / 2.0 + 0.06)) + Vector3(0, y1 + sin(a) * 0.42, 0) + fw * 0.09
		var bx := _box(Vector3(0.16, 0.12, 0.18), p, plaster, false)
		bx.rotation = Vector3(0, yaw, a)
	_quad(Vector2(W, 0.4), base + Vector3(0, y1 + 0.18, 0) + fw * 0.005, back, yaw)
	var shelf := _m(Color(0.45, 0.28, 0.15), 0.6, 0.0, "wood", 0.8)
	var china := _m(Color(0.95, 0.96, 0.98), 0.25)
	var blue := _m(Color(0.15, 0.35, 0.75), 0.3)
	for lv in [y0, y0 + 0.75]:
		_box(Vector3(W, 0.04, 0.24), base + Vector3(0, lv, 0) + fw * 0.12, shelf, false)
	# yuqori tokcha: choynak (tana, qopqoq, jo'mrak, dasta)
	var tp := base + Vector3(0, y0 + 0.75 + 0.12, 0) + fw * 0.13 - rt * 0.22
	_ball(0.1, tp, china).scale = Vector3(1, 0.85, 1)
	_cyl(0.045, 0.04, tp + Vector3(0, 0.1, 0), blue)
	_ball(0.02, tp + Vector3(0, 0.13, 0), blue)
	var sp := _cyl(0.014, 0.12, tp + rt * 0.12 + Vector3(0, 0.02, 0), china, false, null, 0.022)
	sp.rotation = Vector3(0, yaw, -0.9)
	var hd := _cyl(0.012, 0.11, tp - rt * 0.11, blue)
	hd.rotation = Vector3(0, yaw, 0.3)
	for k in 4:
		var pp := base + Vector3(0, y0 + 0.75 + 0.05, 0) + fw * 0.13 + rt * (0.02 + float(k) * 0.11)
		_cyl(0.04, 0.05, pp, china, false, null, 0.026)
		_cyl(0.041, 0.012, pp + Vector3(0, 0.015, 0), blue)
	# pastki tokcha: tik turgan lagan va ikki kosa
	var lg := _cyl(0.24, 0.025, base + Vector3(0, y0 + 0.27, 0) + fw * 0.06, _m(Color(0.1, 0.32, 0.6), 0.3))
	lg.rotation = Vector3(PI / 2.0, yaw, 0)
	_cyl(0.16, 0.028, base + Vector3(0, y0 + 0.27, 0) + fw * 0.075, china).rotation = Vector3(PI / 2.0, yaw, 0)
	for sx in [-1.0, 1.0]:
		_cyl(0.07, 0.07, base + Vector3(0, y0 + 0.06, 0) + fw * 0.14 + rt * (sx * 0.38), china, false, null, 0.045)

## So'ri: ko'tarilgan yog'och supa, panjara, ko'rpachalar, xontaxta, choynak-piyola.
## Mehmonlar xontaxta atrofida o'tiradi (oyoqlar ko'rpacha ostida ko'rinmaydi).
func _suri(c: Vector3) -> void:
	var wood := _m(Color(0.42, 0.25, 0.13), 0.55, 0.0, "wood", 0.9)
	var dark := _m(Color(0.3, 0.17, 0.09), 0.5)
	var W := 2.3
	var D := 2.0
	_box(Vector3(W, 0.4, D), c + Vector3(0, 0.2, 0), wood)
	_box(Vector3(W + 0.06, 0.06, D + 0.06), c + Vector3(0, 0.42, 0), dark, false)
	# o'ymakor panjara (orqa va yonlarda)
	for sx in [-1.0, 1.0]:
		_box(Vector3(0.05, 0.05, D), c + Vector3(sx * (W / 2.0 - 0.03), 0.95, 0), dark, false)
		for k in 7:
			_box(Vector3(0.035, 0.5, 0.035), c + Vector3(sx * (W / 2.0 - 0.03), 0.7, -D / 2.0 + 0.15 + float(k) * (D - 0.3) / 6.0), dark, false)
	_box(Vector3(W, 0.05, 0.05), c + Vector3(0, 0.95, D / 2.0 - 0.03), dark, false)
	for k in 9:
		_box(Vector3(0.035, 0.5, 0.035), c + Vector3(-W / 2.0 + 0.15 + float(k) * (W - 0.3) / 8.0, 0.7, D / 2.0 - 0.03), dark, false)
	# ko'rpachalar (ikat chiziqli) va yostiqlar
	var cols := [Color(0.7, 0.12, 0.15), Color(0.12, 0.3, 0.6), Color(0.85, 0.6, 0.15), Color(0.15, 0.45, 0.3)]
	for side in [-1.0, 1.0]:
		var base: Color = cols[_rng.randi() % cols.size()]
		_box(Vector3(W - 0.2, 0.07, 0.6), c + Vector3(0, 0.47, side * 0.62), _m(base, 0.95), false)
		for st in 5:
			_box(Vector3(0.08, 0.072, 0.6), c + Vector3(-W / 2.0 + 0.35 + float(st) * 0.4, 0.472, side * 0.62), _m(cols[(st + 1) % cols.size()].lightened(0.15), 0.95), false)
		for k in 2:
			var cu := _box(Vector3(0.42, 0.28, 0.14), c + Vector3(-0.5 + float(k) * 1.0, 0.62, side * 0.9), _m(base.lightened(0.1), 0.95), false)
			cu.rotation.x = side * 0.25
	# xontaxta (past stol) va dasturxon
	_box(Vector3(1.1, 0.06, 0.6), c + Vector3(0, 0.84, 0), _m(Color(0.5, 0.3, 0.15), 0.5), false)
	for lx in [-0.48, 0.48]:
		for lz in [-0.24, 0.24]:
			_box(Vector3(0.05, 0.34, 0.05), c + Vector3(lx, 0.65, lz), dark, false)
	_box(Vector3(0.95, 0.005, 0.5), c + Vector3(0, 0.873, 0), _m(Color(0.92, 0.88, 0.78), 0.9), false)
	# choynak, piyolalar, non, mayiz
	var blue := _m(Color(0.12, 0.35, 0.7), 0.25)
	var tp := c + Vector3(0.3, 0.88, 0.05)
	_ball(0.075, tp + Vector3(0, 0.06, 0), blue).scale = Vector3(1, 0.85, 1)
	_cyl(0.012, 0.09, tp + Vector3(0.09, 0.07, 0), blue).rotation.z = -0.9
	_cyl(0.03, 0.02, tp + Vector3(0, 0.13, 0), blue)
	for k in 3:
		_cyl(0.035, 0.04, c + Vector3(-0.1 + float(k) * 0.12, 0.9, -0.15), _m(Color(0.95, 0.95, 0.95), 0.25), false, null, 0.025)
	_cyl(0.13, 0.025, c + Vector3(-0.3, 0.89, 0.05), _m(Color(0.82, 0.6, 0.32), 0.8))
	_cyl(0.07, 0.03, c + Vector3(-0.05, 0.89, 0.12), _m(Color(0.35, 0.18, 0.1), 0.8))
	# o'rindiqlar: har tomonda ikkitadan, xontaxtaga qarab
	var busy := _rng.randf() < 0.6
	var cl: Array = []
	for side in [-1.0, 1.0]:
		for off in [-0.42, 0.42]:
			var yaw := 0.0 if side < 0 else PI
			var sp := c + Vector3(off, 0.505, side * 0.55)  # ildiz ko'rpacha ustida (O_Chordona)
			var st := {"p": origin + sp, "yaw": yaw, "free": true, "table": origin + c + Vector3(off * 0.6, 0.88, side * 0.18), "kind": "suri"}
			seats.append(st)
			cl.append(st)
	if busy:
		var nn := 1 + _rng.randi() % 3
		for i in nn:
			var st: Dictionary = cl[[0, 3, 1, 2][i]]
			_seat_guest(st, ["M_SitTalk", "M_Sit", "M_SitDrink"])

const CLOTH := [Color(0.1, 0.14, 0.28), Color(0.92, 0.92, 0.9), Color(0.12, 0.12, 0.13), Color(0.76, 0.68, 0.55),
	Color(0.25, 0.38, 0.58), Color(0.45, 0.12, 0.14), Color(0.32, 0.38, 0.25), Color(0.6, 0.6, 0.62)]

## Kiyim ilgichi: xrom ramka, ilgichlarda ko'ylak/kurtka yoki shimlar.
func _rack(c: Vector3, pants := false) -> void:
	var chrome := _m(Color(0.78, 0.79, 0.8), 0.2, 0.9)
	for sx in [-0.95, 0.95]:
		_cyl(0.02, 1.6, c + Vector3(sx, 0.8, 0), chrome)
		_box(Vector3(0.05, 0.03, 0.5), c + Vector3(sx, 0.02, 0), chrome, false)
	_cyl(0.015, 1.9, c + Vector3(0, 1.6, 0), chrome).rotation.z = PI / 2.0
	for k in 9:
		var x := -0.8 + float(k) * 0.2
		var gc: Color = CLOTH[(k * 3 + int(c.x * 7.0)) % CLOTH.size()]
		var mat := _m(gc, 0.95)
		_cyl(0.008, 0.08, c + Vector3(x, 1.57, 0), chrome)
		_box(Vector3(0.02, 0.02, 0.42), c + Vector3(x, 1.52, 0), _m(Color(0.25, 0.18, 0.12), 0.6), false)
		if pants:
			for lz in [-0.1, 0.1]:
				_box(Vector3(0.03, 0.85, 0.17), c + Vector3(x, 1.08, lz), mat, false)
			_box(Vector3(0.035, 0.12, 0.4), c + Vector3(x, 1.46, 0), mat, false)
		else:
			_box(Vector3(0.05, 0.66, 0.44), c + Vector3(x, 1.18, 0), mat, false)
			for lz in [-1.0, 1.0]:
				var sl := _box(Vector3(0.045, 0.55, 0.1), c + Vector3(x, 1.22, lz * 0.25), mat, false)
				sl.rotation.x = lz * 0.18
			_box(Vector3(0.055, 0.05, 0.16), c + Vector3(x, 1.49, 0), _m(gc.darkened(0.25), 0.9), false)

## Maneken: tayanch, tana, bosh; ustida ko'ylak va shim.
func _mannequin(c: Vector3, yaw: float, top: Color, legs: Color) -> void:
	var n := Node3D.new()
	n.position = c
	n.rotation.y = yaw
	room.add_child(n)
	var skin := _m(Color(0.93, 0.92, 0.9), 0.4)
	_cyl(0.22, 0.03, Vector3(0, 0.015, 0), _m(Color(0.2, 0.2, 0.22), 0.3, 0.8), false, n)
	_cyl(0.02, 0.5, Vector3(0, 0.27, 0), _m(Color(0.7, 0.7, 0.72), 0.2, 0.9), false, n)
	for lx in [-0.09, 0.09]:
		_cyl(0.075, 0.85, Vector3(lx, 0.92, 0), _m(legs, 0.9), false, n, 0.06)
	_cyl(0.19, 0.6, Vector3(0, 1.62, 0), _m(top, 0.9), false, n, 0.16)
	_ball(0.16, Vector3(0, 1.95, 0), _m(top, 0.9), n).scale = Vector3(1.25, 0.5, 0.8)
	for ax in [-1.0, 1.0]:
		var arm := _cyl(0.05, 0.6, Vector3(ax * 0.24, 1.6, 0), _m(top, 0.9), false, n, 0.045)
		arm.rotation.z = ax * 0.12
	_cyl(0.05, 0.1, Vector3(0, 2.02, 0), skin, false, n)
	_ball(0.11, Vector3(0, 2.18, 0), skin, n).scale = Vector3(0.85, 1.1, 0.95)

## To'liq bo'yli oyna (ramka bilan).
func _mirror(c: Vector3, yaw: float) -> void:
	var n := Node3D.new()
	n.position = c
	n.rotation.y = yaw
	room.add_child(n)
	_box(Vector3(0.9, 2.0, 0.05), Vector3(0, 1.2, 0), _m(Color(0.15, 0.13, 0.12), 0.4, 0.5), false, n)
	_box(Vector3(0.8, 1.9, 0.02), Vector3(0, 1.2, 0.03), _m(Color(0.82, 0.88, 0.92), 0.02, 1.0), false, n)

## Sartarosh joyi: devorda yoritilgan oyna, tokcha, asboblar.
func _barber_station(c: Vector3, i: int) -> void:
	var wz := c.z - 0.06
	_box(Vector3(1.3, 1.4, 0.04), Vector3(c.x, 1.8, wz), _m(Color(0.12, 0.12, 0.13), 0.4, 0.5), false)
	_box(Vector3(1.2, 1.3, 0.02), Vector3(c.x, 1.8, wz - 0.03), _m(Color(0.8, 0.86, 0.9), 0.02, 1.0), false)
	_box(Vector3(1.2, 0.04, 0.03), Vector3(c.x, 2.52, wz - 0.05), _m(Color(1.0, 0.97, 0.9), 0.3, 0.0, "", 1.0, 2.5), false)
	_box(Vector3(1.4, 0.06, 0.38), Vector3(c.x, 1.0, c.z - 0.22), _m(Color(0.92, 0.92, 0.9), 0.3))
	_box(Vector3(1.3, 0.94, 0.34), Vector3(c.x, 0.5, c.z - 0.2), _m(Color(0.15, 0.15, 0.17), 0.5), false)
	var cols := [Color(0.1, 0.35, 0.7), Color(0.85, 0.85, 0.88), Color(0.7, 0.1, 0.1), Color(0.15, 0.55, 0.3)]
	for k in 4:
		_cyl(0.035, 0.18 + float(k % 2) * 0.06, Vector3(c.x - 0.45 + float(k) * 0.12, 1.12 + float(k % 2) * 0.03, c.z - 0.2), _m(cols[(k + i) % 4], 0.3))
	_box(Vector3(0.12, 0.03, 0.05), Vector3(c.x + 0.25, 1.045, c.z - 0.22), _m(Color(0.8, 0.8, 0.82), 0.2, 0.9), false)
	_cyl(0.04, 0.2, Vector3(c.x + 0.45, 1.13, c.z - 0.22), _m(Color(0.15, 0.15, 0.16), 0.4)).rotation.z = PI / 2.0

## Sartarosh kreslosi: xrom tayanch, charm o'rindiq, suyanchiq, bosh tayanch, oyoq tayanch.
func _barber_chair(local: Vector3, yaw: float) -> Dictionary:
	var pv := Node3D.new()
	pv.position = local
	pv.rotation.y = yaw
	room.add_child(pv)
	var chrome := _m(Color(0.8, 0.8, 0.82), 0.2, 0.95)
	var leather := _m(Color(0.45, 0.07, 0.08), 0.45)
	_cyl(0.3, 0.04, Vector3(0, 0.02, 0), chrome, false, pv)
	_cyl(0.06, 0.35, Vector3(0, 0.2, 0), chrome, false, pv)
	_box(Vector3(0.55, 0.12, 0.5), Vector3(0, 0.44, 0), leather, false, pv)
	var back := _box(Vector3(0.55, 0.7, 0.1), Vector3(0, 0.82, -0.27), leather, false, pv)
	back.rotation.x = -0.15
	_box(Vector3(0.3, 0.16, 0.08), Vector3(0, 1.3, -0.34), leather, false, pv)
	for ax in [-0.3, 0.3]:
		_box(Vector3(0.08, 0.06, 0.45), Vector3(ax, 0.62, 0.0), chrome, false, pv)
		_box(Vector3(0.03, 0.16, 0.03), Vector3(ax, 0.53, 0.18), chrome, false, pv)
	_box(Vector3(0.4, 0.03, 0.18), Vector3(0, 0.14, 0.45), chrome, false, pv)
	var s := {"p": origin + local, "yaw": yaw, "free": true, "table": Vector3.INF, "kind": "chair"}
	seats.append(s)
	return s

## Shtanga skameykasi: o'rindiq, tirgaklar, shtanga va disklar.
func _bench_press(c: Vector3) -> void:
	var steel := _m(Color(0.15, 0.15, 0.17), 0.35, 0.7)
	var pad := _m(Color(0.1, 0.1, 0.11), 0.5)
	_box(Vector3(0.3, 0.1, 1.25), c + Vector3(0, 0.45, 0), pad)
	_box(Vector3(0.08, 0.4, 0.08), c + Vector3(0, 0.2, 0.5), steel, false)
	_box(Vector3(0.08, 0.4, 0.08), c + Vector3(0, 0.2, -0.45), steel, false)
	for sx in [-0.5, 0.5]:
		_box(Vector3(0.06, 1.15, 0.06), c + Vector3(sx, 0.575, -0.55), steel, false)
	var bar := _cyl(0.014, 1.9, c + Vector3(0, 1.08, -0.55), _m(Color(0.75, 0.76, 0.78), 0.2, 0.95))
	bar.rotation.z = PI / 2.0
	for sx in [-0.72, 0.72]:
		for k in 2:
			var pl := _cyl(0.2 - float(k) * 0.05, 0.04, c + Vector3(sx + signf(sx) * float(k) * 0.05, 1.08, -0.55), _m(Color(0.08, 0.08, 0.09), 0.5, 0.3))
			pl.rotation.z = PI / 2.0

## Yugurish yo'lakchasi: asos, lenta, tutqichlar, ekran.
func _treadmill(c: Vector3) -> void:
	var body := _m(Color(0.2, 0.2, 0.22), 0.4, 0.5)
	_box(Vector3(0.75, 0.18, 1.8), c + Vector3(0.1, 0.09, 0), body)
	_box(Vector3(0.5, 0.02, 1.5), c + Vector3(0.1, 0.19, 0), _m(Color(0.06, 0.06, 0.07), 0.9), false)
	for sz in [-0.33, 0.33]:
		_box(Vector3(0.05, 1.1, 0.05), c + Vector3(0.45, 0.6, sz), body, false)
		_box(Vector3(0.35, 0.04, 0.04), c + Vector3(0.3, 1.05, sz), body, false)
	_box(Vector3(0.12, 0.35, 0.75), c + Vector3(0.48, 1.25, 0), body, false)
	_box(Vector3(0.02, 0.22, 0.4), c + Vector3(0.41, 1.28, 0), _m(Color(0.2, 0.6, 1.0), 0.3, 0.0, "", 1.0, 1.4), false)

## Gantellar javoni (har xil og'irlikdagi juftlar).
func _dumbbell_rack(c: Vector3) -> void:
	var steel := _m(Color(0.15, 0.15, 0.17), 0.35, 0.7)
	_box(Vector3(2.6, 0.06, 0.5), c + Vector3(0, 0.55, 0), steel, false)
	_box(Vector3(2.6, 0.06, 0.5), c + Vector3(0, 0.95, 0), steel, false)
	for sx in [-1.25, 1.25]:
		_box(Vector3(0.06, 1.0, 0.5), c + Vector3(sx, 0.5, 0), steel)
	var blk := _m(Color(0.07, 0.07, 0.08), 0.5, 0.3)
	var chrome := _m(Color(0.78, 0.79, 0.8), 0.2, 0.95)
	for row in 2:
		for k in 8:
			var x := -1.1 + float(k) * 0.31
			var r := 0.045 + float(k) * 0.006
			var y := 0.62 + float(row) * 0.4
			_cyl(0.015, 0.25, c + Vector3(x, y + r - 0.04, 0), chrome).rotation.x = PI / 2.0
			for e in [-0.11, 0.11]:
				_cyl(r, 0.06, c + Vector3(x, y + r - 0.04, e), blk).rotation.x = PI / 2.0
	_mirror(Vector3(c.x - 1.8, 0, c.z + 0.5), PI)
	_mirror(Vector3(c.x + 1.8, 0, c.z + 0.5), PI)

## Shtanga ramasi (squat rack).
func _squat_rack(c: Vector3) -> void:
	var red := _m(Color(0.7, 0.12, 0.1), 0.4, 0.6)
	for sx in [-0.6, 0.6]:
		for sz in [-0.6, 0.6]:
			_box(Vector3(0.07, 2.3, 0.07), c + Vector3(sx, 1.15, sz), red)
		_box(Vector3(0.07, 0.07, 1.27), c + Vector3(sx, 2.3, 0), red, false)
	_box(Vector3(1.27, 0.07, 0.07), c + Vector3(0, 2.3, -0.6), red, false)
	_box(Vector3(1.27, 0.07, 0.07), c + Vector3(0, 2.3, 0.6), red, false)
	_box(Vector3(1.6, 0.03, 1.6), c + Vector3(0, 0.015, 0), _m(Color(0.1, 0.1, 0.11), 0.9), false)
	var bar := _cyl(0.014, 2.0, c + Vector3(0, 1.4, -0.55), _m(Color(0.75, 0.76, 0.78), 0.2, 0.95))
	bar.rotation.z = PI / 2.0
	for sx in [-0.85, 0.85]:
		_cyl(0.22, 0.05, c + Vector3(sx, 1.4, -0.55), _m(Color(0.08, 0.08, 0.09), 0.5, 0.3)).rotation.z = PI / 2.0

## Tandir: loy gumbaz, og'zida olov, devoriga yopishgan somsalar.
func _tandir(c: Vector3) -> void:
	var clay := _m(Color(0.72, 0.52, 0.36), 0.95)
	_cyl(0.6, 0.7, c + Vector3(0, 0.35, 0), _m(Color(0.6, 0.45, 0.35), 0.95), true, null, 0.65)
	var dome := _ball(0.6, c + Vector3(0, 0.75, 0), clay)
	dome.scale = Vector3(1, 0.85, 1)
	_cyl(0.26, 0.12, c + Vector3(0, 1.25, 0), clay, false, null, 0.3)
	_cyl(0.2, 0.02, c + Vector3(0, 1.31, 0), _m(Color(1.0, 0.45, 0.1), 0.6, 0.0, "", 1.0, 3.5))
	_steam(c + Vector3(0, 1.45, 0), 10)
	var fire := OmniLight3D.new()
	fire.position = c + Vector3(0, 1.5, 0)
	fire.light_color = Color(1.0, 0.55, 0.2)
	fire.light_energy = 0.9
	fire.omni_range = 3.0
	room.add_child(fire)
	# tayyor somsalar tandir yonidagi patnisda (tandir ichida yopishgani tashqaridan ko'rinmaydi)
	var tray := c + Vector3(0.55, 0.31, 0.55)
	_cyl(0.2, 0.015, tray, _m(Color(0.75, 0.75, 0.78), 0.3, 0.8), false)
	for k in 6:
		var a := TAU * float(k) / 6.0
		var sp := _ball(0.045, tray + Vector3(cos(a) * 0.11, 0.035, sin(a) * 0.11), _m(Color(0.85, 0.55, 0.25), 0.7))
		sp.scale = Vector3(1.4, 0.6, 1.0)
		sp.rotation.y = a
	_box(Vector3(1.6, 0.6, 1.6), c + Vector3(0, 0.0, 0), _m(Color(0.55, 0.5, 0.45), 0.9), false)

## Stolga taom: likop va ustida ovqat (turi joyga qarab).
func _plate(local: Vector3, id: String) -> Node3D:
	var n := Node3D.new()
	n.position = local
	room.add_child(n)
	_cyl(0.15, 0.02, Vector3(0, 0.01, 0), _m(Color(0.96, 0.96, 0.94), 0.3), false, n)
	match id:
		"osh", "choyxona":
			_ball(0.11, Vector3(0, 0.04, 0), _m(Color(0.85, 0.55, 0.25), 0.8), n).scale = Vector3(1, 0.45, 1)
			_ball(0.03, Vector3(0.03, 0.08, 0.02), _m(Color(0.45, 0.25, 0.15), 0.7), n)
		"kabob":
			for i in 3:
				_box(Vector3(0.22, 0.03, 0.03), Vector3(0, 0.04, -0.06 + float(i) * 0.06), _m(Color(0.45, 0.22, 0.1), 0.7), false, n)
		"somsa":
			for i in 2:
				_ball(0.06, Vector3(-0.05 + float(i) * 0.1, 0.05, 0), _m(Color(0.88, 0.62, 0.3), 0.7), n).scale = Vector3(1.3, 0.8, 1)
		_:
			_box(Vector3(0.12, 0.07, 0.12), Vector3(0, 0.05, 0), _m(Color(0.8, 0.55, 0.25), 0.7), false, n)
			_cyl(0.04, 0.14, Vector3(0.18, 0.07, 0), _m(Color(0.75, 0.1, 0.1), 0.5), false, n)
	_cyl(0.035, 0.05, Vector3(-0.22, 0.025, 0.08), _m(Color(0.95, 0.95, 0.92), 0.3), false, n)
	return n

## Taom tanlash paneli (menus.FOOD narxlari, inflyatsiya bilan).
func _menu_panel(id: String, cb: Callable) -> void:
	var vb := _open_panel(String(main.menus.FOOD_TITLES.get(id, "Menyu")), 620, 520)
	_txt(vb, "Ovqat: %d%%  ·  Kuch: %d%%  ·  Balans: %s so'm" % [int(main.state.hunger), int(main.state.energy), UI.fmt(int(main.state.money))], 16, UI.GOLD)
	for f in main.menus.FOOD[id]:
		var it: Array = f
		var price: int = main.econ.price(int(it[1]))
		var extra := ""
		if float(it[2]) > 0.0:
			extra += " · ovqat +%d" % int(it[2])
		if float(it[3]) > 0.0:
			extra += " · kuch +%d" % int(it[3])
		var b := UI.btn("%s · %s so'm%s" % [it[0], UI.fmt(price), extra], func():
			_close_panel()
			cb.call(it), 17)
		b.disabled = int(main.state.money) < price
		vb.add_child(b)
	vb.add_child(UI.btn("Hech narsa (Esc)", _close_panel, 16))

func sit(s: Dictionary) -> void:
	if s.is_empty() or not s["free"]:
		return
	var f = main.foot
	seated = true
	_seat = s
	s["free"] = false
	var yaw: float = s["yaw"]
	f.position = (s["p"] as Vector3) + (Vector3.ZERO if String(s["kind"]) == "suri" else Vector3(sin(yaw), 0, cos(yaw)) * -0.04 + Vector3(0, 0.02, 0))
	f.velocity = Vector3.ZERO
	f.facing = yaw
	f.model.rotation.y = yaw
	f.reset_physics_interpolation()
	if String(s["kind"]) == "suri":
		_suri_anim(f.model, "M_Sit")
	else:
		Humanoid.play(f.model, "M_Sit")
	if String(s["kind"]) == "pc":
		_start_quiz()
		return
	if String(s["kind"]) == "barber" and flow:
		flow.barber_sat(s)
		return
	if String(s["kind"]) == "cinema":
		_cinema_start(s)
	if String(s["kind"]) == "patient" and flow:
		flow.patient_sat(s)
	if String(s["kind"]) == "witness" and flow:
		flow.witness_sat(s)
		return
	if inside in ["choyxona", "osh", "kabob"] and cafe.get("stage", "") == "":
		_call_waiter()
	elif inside in ["fastfud", "somsa"] and cafe.get("stage", "") == "carry":
		_eat()

func stand() -> void:
	if not seated:
		return
	var f = main.foot
	var yaw: float = _seat.get("yaw", 0.0)
	_seat["free"] = true
	seated = false
	f.position = (_seat["p"] as Vector3) - Vector3(sin(yaw), 0, cos(yaw)) * 0.55 + Vector3(0, 0.1, 0)
	f.reset_physics_interpolation()
	Humanoid.prop(f.model, "cup", false)
	Humanoid.play(f.model, "Idle")
	_seat = {}

func _seat_prompt() -> String:
	if flow and flow.busy():
		return "Usta ishlayapti..."
	match String(cafe.get("stage", "")):
		"film":
			return "Film ketyapti · E: zaldan chiqish"
		"called", "cooking", "serving":
			return "Ofitsiant kelyapti..."
		"eat":
			return "Yoqimli ishtaha! Ovqatlanyapsiz..."
		"bill":
			return "E: Hisobni to'lash"
	if inside == "dxm" and String(dx.get("stage", "")) == "wait":
		return "E: Turish · kutyapsiz (%s, hozir %s)" % [_ticket_name(int(dx["ticket"])), _ticket_name(int(dx["called"]))]
	return "E: Turish"

func _seat_interact() -> void:
	if flow and flow.busy():
		return
	match String(cafe.get("stage", "")):
		"called", "cooking", "serving", "eat":
			return
		"bill":
			_bill()
			return
	stand()

func _call_waiter() -> void:
	var wt: Node3D = npcs.get("Ofitsiant")
	if wt == null:
		return
	cafe = {"stage": "called"}
	await _wait(1.2)
	if not seated:
		cafe.clear()
		return
	var t: Vector3 = _seat["table"] - origin
	var side := Vector3(0.75, 0, 0) if t.x < 0.0 else Vector3(-0.75, 0, 0)
	_walk(wt, Vector3(t.x, 0, t.z) + side, func():
		if not is_instance_valid(wt) or not seated:
			return
		wt.rotation.y = atan2(-side.x, 0.0)
		cafe["stage"] = "order"
		main.story.say([["Ofitsiant", "Assalomu alaykum, xush kelibsiz! Nima olib kelay? Choy tekin."]], func():
			_menu_panel(inside, order)
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE))
	# panel yopilsa (hech narsa) — stage "order" qoladi, E bilan turish mumkin

## Ofitsiantga buyurtma: oshxonaga borib, taom bilan qaytadi.
func order(it: Array) -> void:
	cafe["dish"] = it
	cafe["stage"] = "cooking"
	main._capture_mouse()
	var wt: Node3D = npcs.get("Ofitsiant")
	_say("Ofitsiant", "%s, hozir!" % String(it[0]))
	var r: Dictionary = ROOMS[inside]
	var back := Vector3(float(r["w"]) / 2.0 - 4.2, 0, float(r["d"]) - 3.0)
	var here: Vector3 = wt.position if wt else back
	_walk(wt, back, func():
		await _wait(4.0)
		if inside == "" or not seated:
			return
		cafe["stage"] = "serving"
		_serve_walk(wt, here, func():
			if is_instance_valid(wt):
				Humanoid.prop(wt, "tray", false)
			if inside == "" or not seated:
				return
			cafe["plate"] = _plate(_seat["table"] - origin, inside)
			_say("Ofitsiant", "Marhamat, yoqimli ishtaha!")
			_eat()))

## Taomni patnisda olib borish (ANI O_Patnis + "tray"); _walk boshlagan Walk ustidan qo'yiladi.
func _serve_walk(wt: Node3D, to: Vector3, then: Callable) -> void:
	_walk(wt, to, then)
	if is_instance_valid(wt) and Humanoid.has_anim(wt, "O_Patnis"):
		Humanoid.play(wt, "O_Patnis")
		Humanoid.prop(wt, "tray", true)

func _eat() -> void:
	cafe["stage"] = "eat"
	var f = main.foot
	var on_suri: bool = seated and String(_seat.get("kind", "")) == "suri"
	var ea := _suri_anim(f.model, "eat") if on_suri else "M_SitDrink"
	if not on_suri:
		Humanoid.play(f.model, ea)
	Humanoid.prop(f.model, "cup", ea == "M_SitDrink")
	if not cafe.has("plate") and seated:
		cafe["plate"] = _plate(_seat["table"] - origin, inside)
	await _wait(6.0)
	if inside == "" or not seated:
		return
	Humanoid.prop(f.model, "cup", false)
	if on_suri:
		_suri_anim(f.model, "M_Sit")
	else:
		Humanoid.play(f.model, "M_Sit")
	if cafe.get("paid", false):
		_apply_food(cafe["dish"])
		_clear_plate()
		cafe = {}
		main.hud.toast("To'ydingiz!", UI.NEON)
	else:
		cafe["stage"] = "bill"
		_bill()

func _apply_food(it: Array) -> void:
	var st = main.state
	st.hunger = minf(100.0, float(st.hunger) + float(it[2]))
	st.energy = minf(100.0, float(st.energy) + float(it[3]))
	main.econ.event("eat")
	if String(it[0]).begins_with("Palov"):
		main.econ.event("eat_osh")

func _clear_plate() -> void:
	var p: Node3D = cafe.get("plate")
	if p and is_instance_valid(p):
		p.queue_free()

## Hisob: taom + 10% xizmat haqi + ixtiyoriy choychaqa.
func _bill() -> void:
	var it: Array = cafe["dish"]
	var price: int = main.econ.price(int(it[1]))
	var service := int(round(price * 0.1 / 1000.0)) * 1000
	var vb := _open_panel("Hisob", 520, 460)
	_txt(vb, "%s — %s so'm\nXizmat haqi 10%% — %s so'm" % [it[0], UI.fmt(price), UI.fmt(service)], 18)
	_txt(vb, "Jami: %s so'm" % UI.fmt(price + service), 24, UI.GOLD)
	for tip in [0, 5000, 10000]:
		var tp: int = tip
		vb.add_child(UI.btn("To'lash" + (" + %s so'm choychaqa" % UI.fmt(tp) if tp > 0 else ""), func():
			pay_bill(tp), 18))

func pay_bill(tip: int) -> void:
	var it: Array = cafe["dish"]
	var price: int = main.econ.price(int(it[1]))
	var service := int(round(price * 0.1 / 1000.0)) * 1000
	var st = main.state
	if int(st.money) < price + service + tip:
		Sound.ui("ui_error", -6.0)
		main.hud.toast("Pul yetmaydi! Ofitsiant xo'jayinni chaqiryapti...", Color(1, 0.45, 0.35))
		tip = 0
		service = 0
	_close_panel()
	if not main.life.eat(int(it[1]), float(it[2]), float(it[3]), String(it[0])):
		# pul umuman yetmasa: idish yuvib berasiz (vaqt o'tadi, charchaysiz)
		st.hour = fmod(float(st.hour) + 1.0, 24.0)
		st.energy = maxf(0.0, float(st.energy) - 15.0)
		st.hunger = minf(100.0, float(st.hunger) + float(it[2]))
		main.hud.toast("Pul yetmadi: bir soat idish yuvib berdingiz", Color(1, 0.7, 0.35))
	else:
		if service + tip > 0:
			st.add_money(-(service + tip), "Xizmat haqi va choychaqa")
		_receipt("%s + xizmat%s" % [it[0], " + choychaqa" if tip > 0 else ""], price + service + tip)
	Sound.ui("cash", -6.0)
	_say("Ofitsiant", "Rahmat! Yana keling." if tip == 0 else "Katta rahmat, aka! Yana keling!")
	_clear_plate()
	cafe = {}
	main._capture_mouse()
	var wt: Node3D = npcs.get("Ofitsiant")
	if wt:
		var r: Dictionary = ROOMS[inside]
		_walk(wt, Vector3(float(r["w"]) / 2.0 - 4.2, 0, float(r["d"]) - 3.0))

func _counter_text() -> String:
	match String(cafe.get("stage", "")):
		"cooking":
			return "Buyurtma #%d tayyorlanyapti..." % int(cafe["no"])
		"ready":
			return "E: Buyurtma #%d ni olish" % int(cafe["no"])
		"carry":
			return "Bo'sh stolga o'tiring va yeng"
	return "E: Kassada buyurtma berish"

func _counter_cb() -> void:
	match String(cafe.get("stage", "")):
		"cooking", "carry":
			return
		"ready":
			cafe["stage"] = "carry"
			Sound.ui("ui_click", -6.0)
			main.hud.toast("Patnis qo'lingizda: bo'sh stolga o'tiring", UI.CYAN)
			return
	_wait_queue(func():
		_menu_panel(inside, counter_order)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE)

## Kassada: darhol to'lanadi, raqam beriladi, tayyor bo'lsa chaqiriladi.
func counter_order(it: Array) -> void:
	var price: int = main.econ.price(int(it[1]))
	if int(main.state.money) < price:
		main.hud.toast("Pul yetmaydi", Color(1, 0.5, 0.35))
		return
	main.state.add_money(-price, String(it[0]))
	Sound.ui("cash", -6.0)
	var no := 10 + _rng.randi() % 80
	_receipt("%s (buyurtma %d)" % [it[0], no], price)
	cafe = {"stage": "cooking", "dish": it, "no": no, "paid": true}
	main._capture_mouse()
	_say("Kassir", "Buyurtma #%d. Ekranni kuzating." % no)
	_count_cash(npcs.get("Kassir"))
	await _wait(4.0)
	if inside == "" or cafe.get("no", -1) != no:
		return
	cafe["stage"] = "ready"
	Sound.ui("msg", -6.0)
	# kassir tayyor ovqatni peshtaxtaga qo'yadi (ANI klipi), keyin odatiy turish
	var ks: Node3D = npcs.get("Kassir")
	if is_instance_valid(ks) and Humanoid.has_anim(ks, "O_KassagaQoy"):
		Humanoid.play(ks, "O_KassagaQoy")
		get_tree().create_timer(2.5).timeout.connect(func(): if is_instance_valid(ks): Humanoid.play(ks, "M_IdleShift"))
	_say("Kassir", "%d-buyurtma tayyor!" % no)

# ----- Xizmat joylari (pochta, kasalxona, militsiya, kiyim, sartarosh, sport, kino) -----

func _build_service(id: String, w: float, d: float) -> void:
	var r: Dictionary = ROOMS[id]
	var who: String = r["who"]
	match id:
		"hospital":
			_shell(w, d, Color(0.95, 0.97, 0.97), Color(0.3, 0.6, 0.62), "white", Color.WHITE, 1.0, Color(0.95, 1.0, 1.0))
			_box(Vector3(0.9, 0.28, 0.04), Vector3(0, 3.2, d - 0.05), _m(Color(0.85, 0.1, 0.1), 0.5, 0.0, "", 1.0, 1.5), false)
			_box(Vector3(0.28, 0.9, 0.04), Vector3(0, 3.2, d - 0.05), _m(Color(0.85, 0.1, 0.1), 0.5, 0.0, "", 1.0, 1.5), false)
			_sign("QABULXONA", Vector3(0, 2.5, d - 0.1), 64, Color(0.15, 0.4, 0.45))
		"police":
			_shell(w, d, Color(0.88, 0.89, 0.9), Color(0.15, 0.22, 0.4), "marble", Color(0.85, 0.87, 0.9), 1.2)
			_sign("NAVBATCHI QISM", Vector3(0, 3.5, d - 0.12), 70, Color(0.15, 0.22, 0.4))
			_box(Vector3(0.05, 1.2, 2.0), Vector3(w / 2.0 - 0.06, 2.0, 4.0), _m(Color(0.95, 0.94, 0.9), 0.8), false)
			_sign("QIDIRUVDA\n\n?   ?   ?", Vector3(w / 2.0 - 0.1, 2.05, 4.0), 40, Color(0.6, 0.1, 0.1), -PI / 2.0)
		"kino":
			_shell(w, d, Color(0.2, 0.12, 0.22), Color(0.1, 0.06, 0.1), "carpet", Color.WHITE, 1.5, Color(1.0, 0.8, 0.7))
			_sign("KINOTEATR", Vector3(0, 3.7, d - 0.12), 84, Color(1.0, 0.8, 0.3))
			var films := [["TOSHKENT TUNLARI", Color(0.15, 0.3, 0.8)], ["CHILONZOR QAHRAMONI", Color(0.8, 0.25, 0.15)], ["OXIRGI MARSHRUTKA", Color(0.2, 0.6, 0.35)]]
			for i in films.size():
				var z := 2.5 + float(i) * 3.0
				_box(Vector3(0.05, 2.0, 1.4), Vector3(-w / 2.0 + 0.06, 2.0, z), _m(films[i][1], 0.5, 0.0, "", 1.0, 1.2), false)
				_sign(String(films[i][0]).replace(" ", "\n"), Vector3(-w / 2.0 + 0.1, 2.0, z), 30, Color.WHITE, PI / 2.0)
			_box(Vector3(0.7, 1.4, 0.6), Vector3(w / 2.0 - 1.0, 0.7, d - 2.0), _m(Color(1.0, 0.85, 0.35, 0.8), 0.2, 0.0, "", 1.0, 1.0))
			# 1-zal kirishi: qo'sh eshik, qizil parda, chiroqli yozuv
			var dz := d / 2.0
			_box(Vector3(0.12, 2.8, 2.6), Vector3(w / 2.0 - 0.07, 1.4, dz), _m(Color(0.55, 0.42, 0.15), 0.4, 0.7), false)
			_box(Vector3(0.06, 2.6, 2.3), Vector3(w / 2.0 - 0.12, 1.3, dz), _m(Color(0.5, 0.05, 0.08), 0.95), false)
			for k in 7:
				_box(Vector3(0.08, 2.6, 0.06), Vector3(w / 2.0 - 0.16, 1.3, dz - 1.05 + float(k) * 0.35), _m(Color(0.42, 0.03, 0.06), 0.95), false)
			_box(Vector3(0.05, 0.4, 1.4), Vector3(w / 2.0 - 0.1, 3.1, dz), _m(Color(0.1, 0.05, 0.08), 0.5), false)
			_sign("ZAL 1 · 14:30", Vector3(w / 2.0 - 0.13, 3.1, dz), 40, Color(1.0, 0.85, 0.3), -PI / 2.0)
			# baxmal arqonli to'siqlar
			var brass := _m(Color(0.85, 0.65, 0.25), 0.25, 0.9)
			for k in 4:
				var bp := Vector3(w / 2.0 - 1.4, 0, dz - 1.5 + float(k) * 1.0)
				_cyl(0.18, 0.04, bp + Vector3(0, 0.02, 0), brass)
				_cyl(0.025, 0.95, bp + Vector3(0, 0.5, 0), brass)
				_ball(0.045, bp + Vector3(0, 1.0, 0), brass)
				if k < 3:
					_cyl(0.02, 1.0, bp + Vector3(0, 0.88, 0.5), _m(Color(0.55, 0.05, 0.08), 0.9)).rotation.x = PI / 2.0
			# katta ekran: treyler (orqa devorda)
			_box(Vector3(3.2, 1.8, 0.06), Vector3(-2.6, 2.3, d - 0.08), _m(Color(0.05, 0.05, 0.06), 0.3), false)
			_box(Vector3(3.0, 1.65, 0.02), Vector3(-2.6, 2.3, d - 0.12), _m(Color(0.25, 0.4, 0.75), 0.3, 0.0, "", 1.0, 1.4), false)
			_sign("TEZ KUNDA\nTOSHKENT TUNLARI 2", Vector3(-2.6, 2.3, d - 0.14), 46, Color.WHITE)
		"sport":
			_shell(w, d, Color(0.85, 0.87, 0.9), Color(0.2, 0.2, 0.25), "wood", Color.WHITE, 2.0)
			_sign("SPORT ZALI", Vector3(0, 3.7, d - 0.12), 84, Color(0.9, 0.35, 0.1))
			for i in 4:
				_box(Vector3(2.0, 0.05, 1.0), Vector3(-5.0 + float(i) * 2.6, 0.025, 6.0), _m(Color(0.15, 0.35, 0.75), 0.8), false)
			for i in 6:
				_cyl(0.06, 0.32, Vector3(w / 2.0 - 0.5, 0.6 + float(i % 3) * 0.3, 3.0 + float(i / 3) * 0.6), _m(Color(0.1, 0.1, 0.1), 0.4, 0.6)).rotation.x = PI / 2.0
			_cyl(0.2, 1.1, Vector3(-w / 2.0 + 1.5, 1.4, d - 2.0), _m(Color(0.6, 0.1, 0.1), 0.7), true)
			_cyl(0.012, 0.9, Vector3(-w / 2.0 + 1.5, 2.4, d - 2.0), _m(Color(0.6, 0.6, 0.62), 0.3, 0.9))
			_box(Vector3(0.5, 0.06, 0.5), Vector3(-w / 2.0 + 1.5, H - 0.05, d - 2.0), _m(Color(0.2, 0.2, 0.22), 0.4, 0.6), false)
			_npc(Vector3(-3.0, 0, 6.0), 0.0, "M_IdleShift", "", Color(0.2, 0.2, 0.25))
			_npc(Vector3(1.6, 0, 6.2), PI / 2.0, "Idle", "", Color(0.75, 0.2, 0.15))
		"kiyim":
			_shell(w, d, Color(0.96, 0.94, 0.92), Color(0.3, 0.3, 0.32), "wood", Color.WHITE, 2.0)
			_sign("KIYIM-KECHAK", Vector3(0, 3.7, d - 0.12), 80, Color(0.2, 0.2, 0.22))
			for i in 3:
				_rack(Vector3(-4.0 + float(i) * 3.0, 0, 5.0), i % 2 == 1)
			_mirror(Vector3(w / 2.0 - 0.06, 0, 3.0), -PI / 2.0)
			_mannequin(Vector3(-w / 2.0 + 1.2, 0, 1.6), 0.6, Color(0.12, 0.16, 0.3), Color(0.85, 0.82, 0.75))
			_mannequin(Vector3(w / 2.0 - 1.2, 0, 1.6), -0.6, Color(0.55, 0.12, 0.15), Color(0.15, 0.15, 0.17))
			# kiyinish xonalari (parda bilan)
			for k in 2:
				var fx := w / 2.0 - 0.8 - float(k) * 1.3
				_box(Vector3(0.05, 2.2, 1.2), Vector3(fx - 0.6, 1.1, d - 0.8), _m(Color(0.3, 0.3, 0.32), 0.5), false)
				var cur := _box(Vector3(1.2, 2.0, 0.03), Vector3(fx, 1.15, d - 1.42), _m(Color(0.45, 0.12, 0.14), 0.95), false)
				if flow and k == 0:
					flow.curtains.append(cur)
				_cyl(0.015, 1.25, Vector3(fx, 2.2, d - 1.42), _m(Color(0.75, 0.76, 0.78), 0.3, 0.8)).rotation.z = PI / 2.0
			_sign("KIYINISH XONASI", Vector3(w / 2.0 - 1.45, 2.45, d - 1.45), 22, Color(0.2, 0.2, 0.22), PI, false)
			_npc(Vector3(-1.0, 0, 4.2), 0.3, "M_IdleShift")
		"sartarosh":
			_shell(w, d, Color(0.93, 0.92, 0.9), Color(0.2, 0.2, 0.22), "white", Color.WHITE, 1.0)
			_sign("SARTAROSHXONA", Vector3(0, 3.7, d - 0.12), 74, Color(0.6, 0.12, 0.12))
			for i in 3:
				var x := -3.4 + float(i) * 2.6
				_barber_station(Vector3(x, 0, d), i)
				var s := _barber_chair(Vector3(x, 0, d - 1.5), 0.0)
				if i != 1:
					_seat_guest(s, ["M_Sit"])
					var bb := _npc(Vector3(x + 0.45, 0, d - 1.95), atan2(-0.45, 0.45), "O_Qaychi", "", Color(0.95, 0.95, 0.95), "scissors")
					if not Humanoid.has_anim(bb, "O_Qaychi"):
						Humanoid.play(bb, "M_IdleShift")
				else:
					s["kind"] = "barber"
			for i in 3:
				var s2 := _chair(Vector3(-w / 2.0 + 0.8, 0, 2.0 + float(i) * 0.6), PI / 2.0, Color(0.3, 0.3, 0.32))
				if i == 1:
					_seat_guest(s2, ["M_Sit"])
		_:
			_shell(w, d, Color(0.93, 0.93, 0.9), Color(0.15, 0.3, 0.55), "marble", Color.WHITE, 1.2)
			_sign("POCHTA", Vector3(0, 3.7, d - 0.12), 90, Color(0.15, 0.3, 0.55))
			for i in 12:
				var bx := Vector3(-w / 2.0 + 0.35, 0.4 + float(i % 4) * 0.42, 2.5 + float(i / 4) * 0.8)
				_box(Vector3(0.5, 0.36, 0.6), bx, _m(Color(0.62, 0.46, 0.3).lightened(_rng.randf() * 0.15), 1.0), false)
			_npc(Vector3(1.8, 0, 3.6), 0.2, "M_Carry", "", Color(0, 0, 0, 0), "box")
	# xizmat peshtaxtasi va xodim
	var cz := d - 2.2
	if id != "sartarosh":
		_box(Vector3(3.6, 1.05, 0.7), Vector3(0, 0.525, cz), _m(Color(0.55, 0.38, 0.25), 0.55, 0.0, "wood", 2.0))
		_box(Vector3(3.7, 0.05, 0.8), Vector3(0, 1.07, cz), _m(Color(0.85, 0.84, 0.8), 0.3), false)
		_box(Vector3(0.45, 0.3, 0.03), Vector3(0.9, 1.3, cz + 0.05), _m(Color(0.35, 0.6, 0.95), 0.3, 0.0, "", 1.0, 1.3), false).rotation.y = PI
	_dress(id, w, d)
	if id == "sartarosh":
		cz = 2.8
		_box(Vector3(1.6, 1.0, 0.6), Vector3(w / 2.0 - 1.4, 0.5, cz), _m(Color(0.2, 0.2, 0.22), 0.4))
		_npc(Vector3(w / 2.0 - 1.4, 0, cz + 0.6), PI, "M_IdleShift", who)
		_spot(Vector3(w / 2.0 - 1.4, 0, cz - 0.9), 1.3, func(): return _talk_label(id, who), func(): _talk(id))
	else:
		_npc(Vector3(0, 0, cz + 0.7), PI, "M_IdleShift", who)
		_spot(Vector3(0, 0, cz - 0.9), 1.5, func(): return _talk_label(id, who), func(): _talk(id))
	if id in ["hospital", "police", "post", "kino"]:
		for i in 5:
			var s3 := _chair(Vector3(-2.2 + float(i) * 0.55, 0, 3.5), 0.0, Color(0.3, 0.45, 0.55))
			if _rng.randf() < 0.45:
				_seat_guest(s3, ["M_Sit", "M_SitAngry"] if id != "kino" else ["M_Sit", "M_SitTalk"])
	_plant(Vector3(w / 2.0 - 0.7, 0, 0.8))

## Xizmat joylarini to'ldirish: qo'shimcha jihoz, plakatlar, odamlar (bo'sh xona ko'rinmasin).
func _dress(id: String, w: float, d: float) -> void:
	var idles := ["Idle", "M_IdleShift", "M_Pockets", "M_LookAround", "M_Bored"]
	match id:
		"hospital":
			for i in 6:
				var s := _chair(Vector3(-w / 2.0 + 1.2 + float(i) * 0.55, 0, 6.5), 0.0, Color(0.3, 0.6, 0.62))
				if i % 2 == 0:
					_seat_guest(s, ["M_Sit", "M_SitAngry"])
			_box(Vector3(0.7, 0.6, 1.9), Vector3(w / 2.0 - 1.2, 0.6, 5.5), _m(Color(0.92, 0.94, 0.95), 0.4))
			_box(Vector3(0.75, 0.04, 1.95), Vector3(w / 2.0 - 1.2, 0.92, 5.5), _m(Color(0.6, 0.8, 0.85), 0.6), false)
			_npc(Vector3(w / 2.0 - 2.2, 0, 4.5), PI / 2.0, "M_IdleShift", "", Color(0.93, 0.95, 0.96))
			# kushetka oyoqlari va yostiq, parda, dori shkafi, shifokor xonasi eshigi
			for lz in [-0.85, 0.85]:
				for lx in [-0.3, 0.3]:
					_box(Vector3(0.04, 0.3, 0.04), Vector3(w / 2.0 - 1.2 + lx, 0.15, 5.5 + lz), _m(Color(0.7, 0.7, 0.72), 0.3, 0.8), false)
			_box(Vector3(0.5, 0.1, 0.35), Vector3(w / 2.0 - 1.2, 1.0, 6.25), _m(Color.WHITE, 0.9), false)
			_box(Vector3(0.03, 2.0, 2.2), Vector3(w / 2.0 - 1.9, 1.1, 5.5), _m(Color(0.55, 0.8, 0.82), 0.95), false)
			_box(Vector3(0.45, 1.8, 1.2), Vector3(w / 2.0 - 0.3, 0.9, 8.2), _m(Color(0.95, 0.96, 0.97), 0.3))
			_box(Vector3(0.02, 1.2, 1.05), Vector3(w / 2.0 - 0.54, 1.2, 8.2), _m(Color(0.7, 0.85, 0.9, 0.35), 0.05, 0.3), false)
			for k in 8:
				_box(Vector3(0.15, 0.1, 0.08), Vector3(w / 2.0 - 0.35, 0.8 + float(k / 4) * 0.4, 7.8 + float(k % 4) * 0.25), _m([Color(0.9, 0.9, 0.95), Color(0.85, 0.3, 0.3), Color(0.3, 0.6, 0.85)][k % 3], 0.5), false)
			_box(Vector3(1.0, 2.2, 0.06), Vector3(-w / 2.0 + 2.0, 1.1, d - 0.05), _m(Color(0.75, 0.82, 0.85), 0.5), false)
			_sign("RENTGEN XONASI\nKirish mumkin emas", Vector3(-w / 2.0 + 2.0, 2.45, d - 0.1), 22, Color(0.15, 0.4, 0.45), PI, false)
			_box(Vector3(1.2, 0.7, 0.05), Vector3(-w / 2.0 + 4.5, 2.4, d - 0.06), _m(Color(0.05, 0.08, 0.1), 0.3, 0.0, "", 1.0, 0.3), false)
			_sign("NAVBAT\nA-12  →  3-xona\nA-13  →  1-xona", Vector3(-w / 2.0 + 4.5, 2.4, d - 0.09), 20, Color(0.3, 1.0, 0.5), PI, false)
			_sign("Sog'lig'ingiz — boyligingiz", Vector3(-w / 2.0 + 0.1, 2.4, 6.0), 40, Color(0.15, 0.45, 0.48), PI / 2.0, false)
			_plant(Vector3(-w / 2.0 + 0.7, 0, d - 0.8))
		"police":
			for i in 3:
				_box(Vector3(0.05, 0.4, 0.5), Vector3(w / 2.0 - 0.08, 2.05, 3.4 + float(i) * 0.6), _m(Color(0.8, 0.78, 0.72), 0.9), false)
			_box(Vector3(1.6, 0.78, 0.8), Vector3(-w / 2.0 + 1.6, 0.39, 5.5), _m(Color(0.35, 0.3, 0.25), 0.6))
			_npc(Vector3(-w / 2.0 + 1.6, -0.03, 6.2), PI, "M_Write", "", Color(0.22, 0.3, 0.45))
			_npc(Vector3(2.6, 0, 5.2), -PI / 2.0, "M_IdleShift", "", Color(0.22, 0.3, 0.45))
			_npc(Vector3(1.8, 0, 5.1), PI / 2.0, "M_Pockets")
		"post":
			for i in 3:
				_npc(Vector3(-0.6 + float(i) * 0.6, 0, d - 3.4 - float(i) * 0.7), 0.0, idles[i % idles.size()])
			_box(Vector3(1.0, 1.2, 0.5), Vector3(w / 2.0 - 0.8, 0.6, 3.0), _m(Color(0.15, 0.3, 0.55), 0.4, 0.3))
			_sign("POSILKA\nTERMINALI", Vector3(w / 2.0 - 0.8, 1.5, 2.74), 30, Color.WHITE, PI, true)
		"kiyim":
			for i in 3:
				_rack(Vector3(-4.0 + float(i) * 3.0, 0, 7.0), i % 2 == 0)
			# devor javoni: buklangan kiyimlar va poyabzal
			for k in 4:
				_box(Vector3(0.5, 0.04, 2.4), Vector3(-w / 2.0 + 0.35, 0.6 + float(k) * 0.45, 4.0), _m(Color(0.6, 0.45, 0.3), 0.6), false)
				for j in 5:
					var gc: Color = CLOTH[(k * 5 + j) % CLOTH.size()]
					if k == 0:
						_box(Vector3(0.3, 0.1, 0.12), Vector3(-w / 2.0 + 0.35, 0.67, 3.05 + float(j) * 0.45), _m(gc.darkened(0.3), 0.5), false)
					else:
						for f in 3:
							_box(Vector3(0.34, 0.04, 0.3), Vector3(-w / 2.0 + 0.35, 0.64 + float(k) * 0.45 + float(f) * 0.045, 3.05 + float(j) * 0.45), _m(gc.lightened(float(f) * 0.06), 0.95), false)
			_npc(Vector3(2.5, 0, 6.2), PI, idles[_rng.randi() % idles.size()])
			_npc(Vector3(w / 2.0 - 0.9, 0, 3.0), PI / 2.0, "M_LookAround")
			# xaridor devor javonidan buklangan kiyim olib ko'radi
			_npc(Vector3(-w / 2.0 + 1.0, 0, 4.4), -PI / 2.0, "O_JavonOl")
		"sport":
			for i in 3:
				_bench_press(Vector3(3.5 + float(i) * 1.9, 0, d - 3.2))
			for i in 3:
				_treadmill(Vector3(-w / 2.0 + 1.0, 0, 7.0 + float(i) * 1.2))
			_dumbbell_rack(Vector3(0, 0, d - 0.6))
			_squat_rack(Vector3(w / 2.0 - 1.4, 0, 7.5))
			_box(Vector3(0.04, 2.0, 6.0), Vector3(w / 2.0 - 0.05, 2.0, d / 2.0), _m(Color(0.85, 0.9, 0.95), 0.02, 0.9), false)
			for i in 3:
				_npc(Vector3(-1.0 + float(i) * 2.2, 0, 8.5), 0.0, ["M_Cheer", "Idle", "M_IdleShift"][i], "", [Color(0.1, 0.1, 0.12), Color(0.2, 0.4, 0.8), Color(0.85, 0.85, 0.85)][i])
			_sign("Kuch — intizomda!", Vector3(0, 2.6, d - 0.12), 48, Color(0.2, 0.2, 0.25), PI, false)
		"kino":
			for i in 4:
				_npc(Vector3(-0.6 + float(i) * 0.5, 0, d - 3.4 - float(i) * 0.65), 0.0, idles[i % idles.size()], "", Color(0, 0, 0, 0), "phone" if i == 2 else "")
			_box(Vector3(2.2, 1.0, 0.6), Vector3(w / 2.0 - 2.4, 0.5, d - 3.6), _m(Color(0.6, 0.1, 0.12), 0.5))
			_sign("POPKORN · KOLA", Vector3(w / 2.0 - 2.4, 1.6, d - 3.92), 34, Color(1.0, 0.85, 0.3), PI)
			_npc(Vector3(w / 2.0 - 3.0, 0, 5.0), 0.4, "M_IdleShift")
			_npc(Vector3(w / 2.0 - 2.6, 0, 5.4), PI + 0.4, "Idle")
		"sartarosh":
			_sign("Soch olish · Soqol · Bolalar", Vector3(-w / 2.0 + 0.1, 2.5, 4.0), 40, Color(0.6, 0.12, 0.12), PI / 2.0, false)
			# narxlar taxtasi, sartarosh ustuni, jurnal stolchasi
			_box(Vector3(0.04, 1.0, 0.8), Vector3(-w / 2.0 + 0.06, 2.3, 6.2), _m(Color(0.1, 0.1, 0.12), 0.5), false)
			_sign("NARXLAR\nSoch — 60 000\nSoqol — 40 000\nBola — 40 000", Vector3(-w / 2.0 + 0.09, 2.3, 6.2), 20, Color(0.95, 0.9, 0.8), PI / 2.0, false)
			for k in 6:
				_cyl(0.09, 0.12, Vector3(-w / 2.0 + 0.2, 1.5 + float(k) * 0.12, 1.2), _m([Color(0.8, 0.1, 0.1), Color(0.95, 0.95, 0.95), Color(0.1, 0.25, 0.7)][k % 3], 0.3))
			_cyl(0.11, 0.05, Vector3(-w / 2.0 + 0.2, 2.25, 1.2), _m(Color(0.8, 0.8, 0.82), 0.25, 0.9))
			_cyl(0.3, 0.04, Vector3(-w / 2.0 + 1.0, 0.5, 3.2), _m(Color(0.2, 0.2, 0.22), 0.4))
			_cyl(0.03, 0.5, Vector3(-w / 2.0 + 1.0, 0.25, 3.2), _m(Color(0.6, 0.6, 0.62), 0.3, 0.8))
			for k in 3:
				_box(Vector3(0.22, 0.01, 0.3), Vector3(-w / 2.0 + 0.95 + float(k) * 0.05, 0.53 + float(k) * 0.01, 3.2), _m(CLOTH[k + 2], 0.6), false)
	if id in ["hospital", "police", "post", "kino", "sartarosh", "kiyim"]:
		_plant(Vector3(-w / 2.0 + 0.7, 0, 0.8))
		_light(Vector3(0, H - 0.6, 1.5), 0.5, 6.0)

func _talk(id: String) -> void:
	if flow:
		flow.talk(id)
	else:
		_service(id)

func _talk_label(id: String, who: String) -> String:
	if flow and String(flow.svc.get("stage", "")) in ["pack", "weigh"]:
		return ""   # pochta: qadoqlash/tarozi nuqtasi o'z yozuvini ko'rsatadi
	if flow and String(flow.svc.get("stage", "")) == "pay":
		return "E: Kassada to'lash"
	return "E: %s bilan gaplashish" % who

func _service(id: String) -> void:
	var r: Dictionary = ROOMS[id]
	_say(String(r["who"]), String(r["line"]))
	_open_menu(id)

func _open_menu(id: String) -> void:
	main.menus.open_shop(id)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# ---------- panellar ----------

func _open_panel(head: String, w := 600.0, h := 480.0) -> VBoxContainer:
	_close_panel()
	panel_open = true
	_panel = Control.new()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_ui.add_child(_panel)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(dim)
	var vb := UI.center_panel(_panel, w, h)
	vb.add_child(UI.ikat_strip(6.0))
	vb.add_child(UI.lbl(head, 28, UI.NEON))
	_panel.modulate.a = 0.0
	create_tween().tween_property(_panel, "modulate:a", 1.0, 0.2)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sound.ui("ui_open", -12.0)
	return vb

func _close_panel() -> void:
	if _panel and is_instance_valid(_panel):
		_panel.queue_free()
	_panel = null
	if main and main.foot and main.foot.act_t > 60.0:
		_pfree()   # anketa/imzo paytidagi uzun harakat to'xtaydi
	if panel_open:
		panel_open = false
		if main and not main.ui_open():
			main._capture_mouse()

func _txt(vb: Control, t: String, size := 17, c := Color(0.88, 0.92, 0.95)) -> Label:
	var l := UI.lbl(t, size, c, false)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 200
	vb.add_child(l)
	return l

## Imzo paneli: on_done(strokes) "Imzolash" bosilganda.
func _sign_panel(head: String, text: String, on_done: Callable) -> void:
	var vb := _open_panel(head, 600, 520)
	_txt(vb, text, 16)
	var pad := SignPad.new()
	pad.custom_minimum_size = Vector2(540, 200)
	vb.add_child(pad)
	var hb := HBoxContainer.new()
	vb.add_child(hb)
	var ok := UI.btn("Imzolash", func():
		var s := pad.strokes.duplicate()
		_close_panel()
		on_done.call(s), 18)
	ok.disabled = true
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(UI.btn("Tozalash", pad.clear_pad, 16))
	hb.add_child(ok)
	pad.changed.connect(func(): ok.disabled = pad.points() < 12)
	if instant:
		pad.auto_sign()


# ---------- tashqi kirishlar ----------

## Har xizmat joyi uchun eng yaqin binoning devorida eshik, ayvon, zina va peshlavha quradi.
## Joy belgisi (POI) yo'l o'rtasidan eshik oldiga ko'chadi. Binolar plitkalar bilan asta-sekin
## yuklanadi, shuning uchun har soniyada o'yinchiga yaqin (300 m) joylar tekshiriladi.
func place_entrances(force := false) -> void:
	if main.city == null or not main.real_map or not "real_pois" in main.city:
		return
	var obbs: Array = main.city.footprint_obb
	if obbs.is_empty():
		return
	ShayxRooms.seed_pois(main.city)
	CarPlaces.seed_pois(main.city)
	RivierMall.seed_pois(main.city)
	var pp: Vector3 = main.player_pos()
	for id in ROOMS:
		if id == "home" or entrances.has(id) or not main.city.real_pois.has(id):
			continue
		var q: Vector2 = main.city.real_pois[id]
		if not force and Vector2(pp.x, pp.z).distance_to(q) > 300.0:
			continue
		var e := _find_facade(q, obbs, Vector2(float(ROOMS[id]["w"]), float(ROOMS[id]["d"])))
		if e.is_empty():
			e = _find_facade(q, obbs)
		if e.is_empty():
			continue
		entrances[id] = e
		e["node"] = _build_entrance(id, e)
		var dp: Vector2 = Vector2(e["door"].x, e["door"].z) + Vector2(e["n"].x, e["n"].z) * 2.2
		main.city.real_pois[id] = dp
		if "poi_nodes" in main.city:
			main.city.poi_nodes[id] = Vector3(dp.x, 0, dp.y)
		if not force:
			return   # bir kadrda bittadan: 15 ta eshikni birdan qurish 170 ms qotirardi

## Yo'l nuqtasiga eng yaqin (kamida 10x8 m) bino devori: eshik nuqtasi va tashqariga qaragan normal.
## Bino izlari to'ri: _find_facade butun shahar (100 mingdan ortiq bino) o'rniga faqat atrofdagi kataklarni ko'radi.
const OBB_CELL := 128.0
static var _obb_grid := {}
static var _obb_src: Array = []
static func obb_index(obbs: Array) -> void:
	if is_same(_obb_src, obbs) and not _obb_grid.is_empty():
		return
	_obb_src = obbs
	_obb_grid = {}
	for o in obbs:
		var k := Vector2i(int(floor(float(o[0]) / OBB_CELL)), int(floor(float(o[1]) / OBB_CELL)))
		if not _obb_grid.has(k):
			_obb_grid[k] = []
		(_obb_grid[k] as Array).append(o)

static func _obbs_near(q: Vector2, obbs: Array) -> Array:
	obb_index(obbs)
	var out: Array = []
	var c := Vector2i(int(floor(q.x / OBB_CELL)), int(floor(q.y / OBB_CELL)))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			out.append_array(_obb_grid.get(c + Vector2i(dx, dz), []))
	return out

## need = xona zalining o'lchami (w, d): bino undan ancha kichik bo'lmasin (1263: ichkari tashqaridan katta ko'rinmasin).
static func _find_facade(q: Vector2, obbs: Array, need := Vector2.ZERO) -> Dictionary:
	var best := {}
	var bd := 60.0
	var big := maxf(need.x, need.y) * 0.8
	var small := minf(need.x, need.y) * 0.8
	for o in _obbs_near(q, obbs):
		var hl: float = float(o[3])
		var hw: float = float(o[4])
		if hl < 5.0 or hw < 4.0:
			continue
		if maxf(hl, hw) * 2.0 < big or minf(hl, hw) * 2.0 < small:
			continue
		var cx: float = float(o[0])
		var cz: float = float(o[1])
		if absf(cx - q.x) > 120.0 or absf(cz - q.y) > 120.0:
			continue
		var c := cos(float(o[2]))
		var sn := sin(float(o[2]))
		var dx := q.x - cx
		var dz := q.y - cz
		var u := dx * c + dz * sn
		var v := -dx * sn + dz * c
		if absf(u) < hl and absf(v) < hw:
			continue
		# qaysi devor: tashqariga ko'proq chiqqan o'q
		var nu := 0.0
		var nv := 0.0
		var eu := clampf(u, -hl + 2.0, hl - 2.0)
		var ev := clampf(v, -hw + 2.0, hw - 2.0)
		if absf(u) - hl > absf(v) - hw:
			nu = signf(u)
			eu = nu * hl
		else:
			nv = signf(v)
			ev = nv * hw
		var ex := cx + eu * c - ev * sn
		var ez := cz + eu * sn + ev * c
		var d := Vector2(ex, ez).distance_to(q)
		if d < bd:
			bd = d
			var n := Vector3(nu * c - nv * sn, 0, nu * sn + nv * c).normalized()
			best = {"door": Vector3(ex, 0, ez), "n": n, "bsize": Vector2(hl * 2.0, hw * 2.0)}
	return best

func _build_entrance(id: String, e: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Entrance_" + id
	main.add_child(root)
	var n: Vector3 = e["n"]
	root.position = e["door"] + n * 0.02
	root.rotation.y = atan2(n.x, n.z)       # +z = ko'chaga
	var st: Array = ENT_STYLE.get(id, [Color(0.2, 0.2, 0.25), Color.WHITE])
	var col: Color = st[0]
	var txt: Color = st[1]
	var night: bool = float(main.nt) > 0.5
	if CarPlaces.has(id):
		CarPlaces.build_entrance(self, id, root, night)
		return root
	var fr := _m(Color(0.16, 0.17, 0.19), 0.35, 0.7)
	var wall_c := _m(Color(0.86, 0.84, 0.8), 0.85)
	# eshik atrofidagi qoplama (devor ustida), ichkari yoritilgan shisha
	_box(Vector3(3.4, 3.4, 0.12), Vector3(0, 1.7, 0.06), _m(Color(0.42, 0.4, 0.38), 0.7, 0.0, "marble", 1.6), false, root)
	_box(Vector3(2.2, 2.5, 0.04), Vector3(0, 1.25, 0.13), _m(Color(1.0, 0.86, 0.62), 0.1, 0.0, "", 1.0, 0.9 if night else 0.35), false, root)
	_box(Vector3(2.2, 2.5, 0.02), Vector3(0, 1.25, 0.16), _m(Color(0.5, 0.62, 0.7, 0.45), 0.05, 0.4), false, root)
	_box(Vector3(0.1, 2.6, 0.12), Vector3(-1.12, 1.3, 0.17), fr, false, root)
	_box(Vector3(0.1, 2.6, 0.12), Vector3(1.12, 1.3, 0.17), fr, false, root)
	_box(Vector3(0.07, 2.5, 0.1), Vector3(0, 1.25, 0.17), fr, false, root)
	_box(Vector3(2.34, 0.12, 0.12), Vector3(0, 2.56, 0.17), fr, false, root)
	var steel := _m(Color(0.8, 0.8, 0.82), 0.25, 0.9)
	for hx in [-0.14, 0.14]:
		_box(Vector3(0.035, 0.7, 0.035), Vector3(hx, 1.1, 0.27), steel, false, root)
	# ayvon (soyabon) va ostidagi chiroqlar
	_box(Vector3(3.8, 0.16, 1.6), Vector3(0, 3.05, 0.8), _m(col, 0.5, 0.2), false, root)
	_box(Vector3(3.8, 0.04, 1.6), Vector3(0, 2.95, 0.8), _m(Color(0.9, 0.9, 0.88), 0.6), false, root)
	for lx in [-1.2, 1.2]:
		_box(Vector3(0.22, 0.03, 0.22), Vector3(lx, 2.93, 0.9), _m(Color(1.0, 0.92, 0.75), 0.5, 0.0, "", 1.0, 2.0), false, root)
	var ol := OmniLight3D.new()
	ol.position = Vector3(0, 2.6, 1.2)
	ol.light_energy = 1.6 if night else 0.5
	ol.omni_range = 6.0
	ol.light_color = Color(1.0, 0.9, 0.75)
	root.add_child(ol)
	# zinalar va pandus yo'lagi (ko'rinish uchun; o'yinchi ustidan o'tadi)
	var stone := _m(Color(0.62, 0.6, 0.57), 0.8, 0.0, "marble", 1.0)
	_box(Vector3(3.6, 0.14, 1.7), Vector3(0, 0.07, 0.9), stone, false, root)
	_box(Vector3(3.6, 0.07, 0.4), Vector3(0, 0.035, 1.95), stone, false, root)
	_box(Vector3(1.6, 0.02, 0.9), Vector3(0, 0.15, 0.75), _m(Color(0.18, 0.18, 0.2), 0.95), false, root)
	# peshlavha: ayvon ustida, ichidan yoritilgan
	var sign_w := clampf(float(String(ROOMS[id]["t"]).length()) * 0.24 + 1.0, 3.0, 7.0)
	_box(Vector3(sign_w, 0.85, 0.22), Vector3(0, 3.75, 0.2), _m(col.darkened(0.15), 0.4, 0.3), false, root)
	_box(Vector3(sign_w - 0.12, 0.72, 0.02), Vector3(0, 3.75, 0.32), _m(col, 0.4, 0.0, "", 1.0, 0.6 if night else 0.15), false, root)
	var lb := _sign(_short_title(id), Vector3(0, 3.75, 0.345), 72, txt, 0.0, true, root)
	lb.modulate = txt
	lb.outline_size = 0
	# yon tomonda ish vaqti taxtachasi
	var hh: Array = ROOMS[id]["h"]
	_box(Vector3(0.55, 0.4, 0.03), Vector3(1.55, 1.55, 0.14), _m(Color(0.95, 0.95, 0.93), 0.5), false, root)
	_sign("%s\n%02d:00 – %02d:00" % [_short_title(id), int(hh[0]), int(hh[1]) % 24 if int(hh[1]) != 24 else 24], Vector3(1.55, 1.55, 0.16), 12, Color(0.15, 0.15, 0.18), 0.0, false, root)
	# o'simlik tuvaklari
	for px in [-2.4, 2.4]:
		_cyl(0.3, 0.6, Vector3(px, 0.3, 0.6), _m(Color(0.35, 0.35, 0.37), 0.8), false, root, 0.24)
		_ball(0.36, Vector3(px, 0.85, 0.6), _m(Color(0.2, 0.42, 0.2), 0.85), root)
	return root

static func _short_title(id: String) -> String:
	var t: String = ROOMS[id]["t"]
	match id:
		"dxm":
			return "DAVLAT XIZMATLARI"
		"hospital":
			return "KASALXONA"
		"police":
			return "ICHKI ISHLAR BO'LIMI"
		"sim":
			return "Aloqa+"
	return t.to_upper() if t.length() < 18 else t


# ---------- xonalarga bo'lish: yon qanot (yo'lak + xonalar) ----------

## Har joyning haqiqiy tuzilishi: asosiy zal yonida yo'lak va xonalar.
## side: 1 o'ng, -1 chap devor; door: zal devoridagi eshik o'rni (z); deep: xonalar chuqurligi.
## rooms: [tur, yozuv, uzunlik (z bo'yicha), rejim]. Rejim: "open" (hamma uchun),
## "npc" (xodimlar xonasi, ichida odamlar, eshik ochiq), "lock" (xodimlar xonasi, eshik qulf).
const ANNEX := {
	"dxm": [{"side": 1, "door": 6.0, "deep": 5.0, "rooms": [
		["wc", "HOJATXONA", 3.5, "open"], ["office", "RAHBAR QABULXONASI", 4.0, "npc"], ["archive", "ARXIV", 4.0, "lock"],
		["print", "ID KARTA CHOP ETISH", 3.5, "npc"], ["staff", "XODIMLAR XONASI", 3.0, "lock"]]}],
	"sim": [{"side": 1, "door": 7.6, "deep": 4.5, "rooms": [
		["store", "OMBOR", 4.0, "lock"], ["tech", "TEXNIK XIZMAT", 3.0, "npc"], ["wc", "HOJATXONA", 3.0, "open"]]}],
	"school": [{"side": 1, "door": 3.0, "deep": 6.0, "rooms": [
		["class", "NAZARIYA XONASI", 6.5, "open"], ["office", "DIREKTOR", 4.0, "npc"], ["wc", "HOJATXONA", 3.5, "open"]]}],
	"choyxona": [{"side": -1, "door": 4.2, "deep": 5.5, "rooms": [
		["kitchen_qozon", "OSHXONA", 7.0, "npc"], ["store", "OMBOR", 3.0, "lock"], ["wc", "HOJATXONA", 4.0, "open"]]}],
	"osh": [{"side": -1, "door": 4.2, "deep": 6.0, "rooms": [
		["kitchen_qozon", "OSHXONA", 7.0, "npc"], ["dish", "IDISH YUVISH", 3.0, "npc"], ["wc", "HOJATXONA", 4.0, "open"]]}],
	"kabob": [{"side": -1, "door": 3.6, "deep": 5.0, "rooms": [
		["kitchen_mangal", "OSHXONA", 6.0, "npc"], ["store", "OMBOR", 3.0, "lock"], ["wc", "HOJATXONA", 3.0, "open"]]}],
	"fastfud": [{"side": -1, "door": 3.6, "deep": 5.0, "rooms": [
		["kitchen_fry", "OSHXONA", 6.0, "npc"], ["store", "OMBOR", 3.0, "lock"], ["wc", "HOJATXONA", 3.0, "open"]]}],
	"somsa": [{"side": 1, "door": 3.0, "deep": 4.5, "rooms": [
		["dough", "XAMIR XONASI", 5.0, "npc"], ["wc", "HOJATXONA", 4.0, "open"]]}],
	"post": [{"side": -1, "door": 7.6, "deep": 5.0, "rooms": [
		["sort", "SARALASH", 5.0, "npc"], ["store", "OMBOR", 2.5, "lock"], ["wc", "HOJATXONA", 2.5, "open"]]}],
	"hospital": [{"side": -1, "door": 2.4, "deep": 5.0, "rooms": [
		["wc", "HOJATXONA", 2.5, "open"], ["doctor", "1-XONA · TERAPEVT", 3.0, "open"], ["doctor", "2-XONA · JARROH", 3.0, "open"],
		["ward", "PALATA", 3.5, "open"]]}],
	"police": [{"side": 1, "door": 8.6, "deep": 5.0, "rooms": [
		["office", "TERGOVCHI", 3.0, "npc"], ["cell", "VAQTINCHA SAQLASH", 3.5, "lock"], ["staff", "NAVBATCHI XONA", 2.0, "lock"],
		["wc", "HOJATXONA", 2.5, "open"]]}],
	"kiyim": [{"side": -1, "door": 7.6, "deep": 5.0, "rooms": [
		["store", "OMBOR", 5.0, "lock"], ["staff", "XODIMLAR", 3.0, "npc"], ["wc", "HOJATXONA", 3.0, "open"]]}],
	"sartarosh": [{"side": 1, "door": 6.6, "deep": 4.5, "rooms": [
		["wash", "BOSH YUVISH", 3.5, "open"], ["store", "OMBOR", 2.5, "lock"], ["wc", "HOJATXONA", 3.0, "open"]]}],
	"sport": [{"side": -1, "door": 3.0, "deep": 5.0, "rooms": [
		["locker", "KIYINISH · ERKAKLAR", 4.5, "open"], ["locker", "KIYINISH · AYOLLAR", 4.5, "lock"], ["shower", "DUSH", 2.5, "open"],
		["wc", "HOJATXONA", 2.5, "open"]]}],
	"kino": [{"side": 1, "door": 6.0, "deep": 9.0, "rooms": [
		["cinema", "ZAL 1", 6.0, "open"], ["cinema", "ZAL 2", 6.0, "open"]]},
		{"side": -1, "door": 10.7, "deep": 4.0, "rooms": [
		["store", "PROYEKSIYA XONASI", 4.0, "lock"], ["staff", "XODIMLAR", 4.0, "lock"], ["wc", "HOJATXONA", 4.0, "open"]]}],
}
const CW := 1.8         # yo'lak kengligi
const DOOR_W := 1.3     # eshik o'rni kengligi

var _ax := {}           # joriy qanot: sx, x0 (xonalar boshlanishi, markazdan)

## Zal yon devoridagi eshik o'rni (z) yoki -1.
func _side_door(sx: float) -> float:
	for a in _annex:
		if float(a["side"]) == sx:
			return float(a["door"])
	return -1.0

## z bo'yicha devor (x da), gz >= 0 bo'lsa eshik o'rni bilan (yuqorida peshtoq).
func _zwall(x: float, th: float, z0: float, z1: float, gz: float, h: float, mat: Material, collide: bool, y0 := 0.0) -> void:
	if gz < 0.0:
		_box(Vector3(th, h, z1 - z0), Vector3(x, y0 + h / 2.0, (z0 + z1) / 2.0), mat, collide)
		return
	var a := gz - DOOR_W / 2.0
	var b := gz + DOOR_W / 2.0
	if a > z0:
		_box(Vector3(th, h, a - z0), Vector3(x, y0 + h / 2.0, (z0 + a) / 2.0), mat, collide)
	if z1 > b:
		_box(Vector3(th, h, z1 - b), Vector3(x, y0 + h / 2.0, (b + z1) / 2.0), mat, collide)
	if y0 + h > 2.4:
		var lo := maxf(y0, 2.4)
		_box(Vector3(th, y0 + h - lo, DOOR_W), Vector3(x, (lo + y0 + h) / 2.0, gz), mat, collide)

## x bo'yicha devor (z da), gx >= 0 bo'lsa (u o'qida) eshik o'rni bilan.
func _xwall(z: float, th: float, u0: float, u1: float, sx: float, h: float, mat: Material) -> void:
	_box(Vector3(u1 - u0, h, th), Vector3(sx * (u0 + u1) / 2.0, h / 2.0, z), mat)

## Eshik o'rni atrofidagi qoplama (ramka).
func _door_casing(c: Vector3, sx: float, col: Color) -> void:
	var m := _m(col, 0.5)
	for dz in [-DOOR_W / 2.0 - 0.04, DOOR_W / 2.0 + 0.04]:
		_box(Vector3(0.06, 2.45, 0.08), c + Vector3(0, 1.225, dz), m, false)
	_box(Vector3(0.06, 0.08, DOOR_W + 0.16), c + Vector3(0, 2.44, 0), m, false)

## Qanot ichidagi nuqta: a xona chuqurligi bo'yicha (0 = yo'lak devori), b = z.
func _P(a: float, y: float, b: float) -> Vector3:
	return Vector3(float(_ax["sx"]) * (float(_ax["x0"]) + a), y, b)

## Yo'lakka (zal tomonga) qaragan yaw va ichkariga qaragan yaw.
func _yaw_in() -> float:
	return float(_ax["sx"]) * PI / 2.0
func _yaw_out() -> float:
	return -float(_ax["sx"]) * PI / 2.0

func _build_annex(id: String, a: Dictionary, w: float, d: float) -> void:
	var sx: float = a["side"]
	var deep: float = a["deep"]
	var u_c0 := w / 2.0 + 0.2              # yo'lak boshlanishi
	var u_r0 := u_c0 + CW + 0.15           # xonalar boshlanishi
	var u_r1 := u_r0 + deep
	_ax = {"sx": sx, "x0": u_r0}
	var wall := _m(Color(0.93, 0.92, 0.88), 0.9)
	var lino := _m(Color(0.78, 0.78, 0.76), 0.5, 0.0, "marble", 1.0)
	# pol, shift, tashqi devorlar
	var cu := (u_c0 + u_r1 + 0.2) / 2.0
	var span := u_r1 + 0.2 - u_c0
	_box(Vector3(span, 0.2, d + 0.4), Vector3(sx * cu, -0.1, d / 2.0), lino)
	ceilings.append(_box(Vector3(span, 0.2, d + 0.4), Vector3(sx * cu, H + 0.1, d / 2.0), _m(Color(0.93, 0.93, 0.9), 0.95)))
	_box(Vector3(span, H, 0.2), Vector3(sx * cu, H / 2.0, -0.1), wall)
	_box(Vector3(span, H, 0.2), Vector3(sx * cu, H / 2.0, d + 0.1), wall)
	_box(Vector3(0.2, H, d), Vector3(sx * (u_r1 + 0.1), H / 2.0, d / 2.0), wall)
	# zaldan yo'lakka kirish yozuvi
	var labels: PackedStringArray = []
	for r in a["rooms"]:
		if String(r[3]) == "open" and not String(r[1]) in labels:
			labels.append(String(r[1]))
	_box(Vector3(0.04, 0.32, 1.9), Vector3(sx * (w / 2.0 - 0.04), 2.75, float(a["door"])), _m(Color(0.12, 0.3, 0.42), 0.4, 0.0, "", 1.0, 0.4), false)
	_sign("→ " + " · ".join(labels.slice(0, 2)), Vector3(sx * (w / 2.0 - 0.07), 2.75, float(a["door"])), 22, Color.WHITE, -sx * PI / 2.0, false)
	# yo'lak: plintus, chiroqlar, skameyka
	var nl := maxi(1, int(d / 4.0))
	for i in nl:
		var z := (float(i) + 0.5) * d / float(nl)
		_box(Vector3(0.7, 0.04, 0.7), Vector3(sx * (u_c0 + CW / 2.0), H - 0.02, z), _m(Color(1.0, 0.96, 0.88), 0.5, 0.0, "", 1.0, 1.4), false)
		_light(Vector3(sx * (u_c0 + CW / 2.0), H - 0.4, z), 0.55, 5.0)
	_box(Vector3(0.04, 0.12, d), Vector3(sx * (u_c0 + 0.02), 0.06, d / 2.0), _m(Color(0.3, 0.3, 0.32), 0.6), false)
	_corridor_details(sx, u_c0, d, float(a["door"]))
	# xonalar
	var z0 := 0.0
	var gaps: Array = []
	for r in a["rooms"]:
		var ln: float = r[2]
		var z1 := minf(d, z0 + ln)
		var gz := z0 + minf(1.0, ln / 2.0)
		if String(r[0]) == "cinema":
			gz = (z0 + z1) / 2.0
		gaps.append(gz)
		if z1 < d - 0.05:
			_xwall(z1, 0.15, u_r0 - 0.08, u_r1, sx, H, wall)
		annex_rooms.append({"label": String(r[1]), "kind": String(r[0]), "z0": z0, "z1": z1, "door": _P(0, 0, gz), "side": sx, "deep": deep})
		_room_door(String(r[1]), String(r[3]), gz, u_r0 - 0.075, sx)
		_light(_P(deep / 2.0, H - 0.5, (z0 + z1) / 2.0), 0.9 if String(r[0]) != "cinema" else 0.25, maxf(deep, ln) * 0.9)
		_box(Vector3(0.8, 0.04, 0.8), _P(deep / 2.0, H - 0.02, (z0 + z1) / 2.0), _m(Color(1.0, 0.96, 0.88), 0.5, 0.0, "", 1.0, 1.2 if String(r[0]) != "cinema" else 0.2), false)
		_furnish(id, String(r[0]), String(r[3]), deep, z0, z1)
		_room_details(String(r[0]), deep, z0, z1, u_r1)
		z0 = z1
	# yo'lak bilan xonalar orasidagi devor (har xonaga eshik o'rni)
	var zs := 0.0
	gaps.sort()
	for gz in gaps:
		_zwall(sx * (u_r0 - 0.075), 0.15, zs, gz + DOOR_W / 2.0, gz, H, wall, true)
		zs = gz + DOOR_W / 2.0
	if zs < d:
		_box(Vector3(0.15, H, d - zs), Vector3(sx * (u_r0 - 0.075), H / 2.0, (zs + d) / 2.0), wall)

## Xona eshigi: yozuvli taxtacha; "lock" yopiq va qulf, aks holda ochiq qanot.
func _room_door(label: String, mode: String, gz: float, u: float, sx: float) -> void:
	var leaf := _m(Color(0.62, 0.5, 0.38), 0.5, 0.0, "wood", 1.0)
	var steel := _m(Color(0.8, 0.8, 0.82), 0.25, 0.9)
	_door_casing(Vector3(sx * (u - 0.1), 0, gz), sx, Color(0.45, 0.35, 0.26))
	_door_casing(Vector3(sx * (u + 0.1), 0, gz), sx, Color(0.45, 0.35, 0.26))
	if mode == "lock":
		_box(Vector3(0.05, 2.35, DOOR_W - 0.05), Vector3(sx * u, 1.18, gz), leaf)
		_box(Vector3(0.12, 0.04, 0.04), Vector3(sx * (u - 0.06), 1.05, gz + 0.45), steel, false)
		_box(Vector3(0.02, 0.22, 0.5), Vector3(sx * (u - 0.04), 1.6, gz), _m(Color(0.75, 0.12, 0.1), 0.5), false)
		_sign("FAQAT XODIMLAR\nUCHUN", Vector3(sx * (u - 0.055), 1.6, gz), 14, Color.WHITE, -sx * PI / 2.0, false)
	else:
		# ochiq eshik qanoti devorga tegib turadi (yo'lak tomonda)
		var dl := _box(Vector3(0.05, 2.35, DOOR_W - 0.05), Vector3(sx * (u - 0.14), 1.18, gz + DOOR_W), leaf, false)
		dl.rotation.y = 0.12 * sx
	# yozuv taxtachasi (yo'lak tomonda, eshik yonida)
	_box(Vector3(0.02, 0.3, 0.95), Vector3(sx * (u - 0.09), 2.68, gz), _m(Color(0.12, 0.3, 0.42), 0.4), false)
	_sign(label, Vector3(sx * (u - 0.1), 2.68, gz), 18, Color.WHITE, -sx * PI / 2.0, false)

## Xona turiga qarab jihozlar va odamlar. a: chuqurlik (0..deep), z0..z1: xona chegarasi.
func _furnish(id: String, kind: String, mode: String, deep: float, z0: float, z1: float) -> void:
	var zc := (z0 + z1) / 2.0
	var ln := z1 - z0
	var white := _m(Color(0.96, 0.96, 0.95), 0.25)
	var steel := _m(Color(0.75, 0.76, 0.78), 0.25, 0.9)
	var wood := _m(Color(0.5, 0.33, 0.2), 0.6, 0.0, "wood", 1.0)
	var staff := mode != "lock"
	match kind:
		"wc":
			var tile := _m(Color(0.9, 0.93, 0.95), 0.3, 0.0, "white", 0.6)
			_box(Vector3(deep - 0.1, 0.02, ln - 0.2), _P(deep / 2.0, 0.011, zc), tile, false)
			_box(Vector3(0.03, 1.6, ln - 0.2), _P(deep - 0.02, 0.8, zc), tile, false)
			# kabinkalar (uzoq devorda) va unitazlar
			var nst := maxi(1, int((ln - 0.3) / 1.1))
			for k in nst:
				var bz := z0 + 0.2 + (float(k) + 0.5) * (ln - 0.4) / float(nst)
				var hw := (ln - 0.4) / float(nst) / 2.0
				_box(Vector3(1.5, 2.0, 0.04), _P(deep - 0.75, 1.05, bz - hw), _m(Color(0.35, 0.45, 0.55), 0.4), false)
				var dr := _box(Vector3(0.04, 1.9, hw * 2.0 - 0.15), _P(deep - 1.5, 1.05, bz), _m(Color(0.35, 0.45, 0.55), 0.4), false)
				if k % 2 == 0:
					dr.rotation.y = 0.9
				_box(Vector3(0.45, 0.4, 0.38), _P(deep - 0.3, 0.2, bz), white, false)
				_box(Vector3(0.18, 0.4, 0.36), _P(deep - 0.08, 0.6, bz), white, false)
			# qo'l yuvish joyi va oyna (eshik tomonda)
			_box(Vector3(1.6, 0.08, 0.5), _P(1.7, 0.85, z1 - 0.3), _m(Color(0.25, 0.25, 0.27), 0.3), false)
			for k in 2:
				_cyl(0.17, 0.12, _P(1.3 + float(k) * 0.8, 0.86, z1 - 0.32), white, false, null, 0.12)
				_cyl(0.015, 0.18, _P(1.3 + float(k) * 0.8, 0.98, z1 - 0.12), steel)
			_box(Vector3(1.5, 0.8, 0.02), _P(1.7, 1.5, z1 - 0.06), _m(Color(0.82, 0.88, 0.92), 0.02, 1.0), false)
			_box(Vector3(0.28, 0.32, 0.18), _P(2.9, 1.3, z1 - 0.12), white, false)
		"office", "print", "tech":
			var desk := _P(deep - 1.2, 0, zc)
			_box(Vector3(0.8, 0.05, 1.6), desk + Vector3(0, 0.75, 0), wood)
			for dz in [-0.7, 0.7]:
				_box(Vector3(0.7, 0.72, 0.05), desk + Vector3(0, 0.36, dz), wood, false)
			_box(Vector3(0.05, 0.35, 0.55), desk + Vector3(float(_ax["sx"]) * 0.25, 1.0, -0.2), _m(Color(0.08, 0.08, 0.09), 0.3), false)
			_box(Vector3(0.02, 0.3, 0.5), desk + Vector3(float(_ax["sx"]) * 0.22, 1.0, -0.2), _m(Color(0.3, 0.5, 0.8), 0.3, 0.0, "", 1.0, 1.0), false)
			_box(Vector3(0.25, 0.02, 0.45), desk + Vector3(-float(_ax["sx"]) * 0.1, 0.78, -0.2), _m(Color(0.15, 0.15, 0.16), 0.4), false)
			var ch := desk + Vector3(-float(_ax["sx"]) * 0.75, 0, 0)
			_chair(ch, _yaw_in(), Color(0.15, 0.15, 0.17))
			var tn: Node3D = null
			if staff:
				tn = _npc(ch + Vector3(0, -0.03, 0), _yaw_in(), "M_Type", "", Color(0.2, 0.3, 0.5) if id != "police" else Color(0.22, 0.3, 0.45))
			# shkaf va papkalar, mehmon stuli
			# ochiq javon: orqa, yon, 4 tokcha; papkalar ko'rinib turadi
			_box(Vector3(0.04, 2.0, 1.2), _P(deep - 0.03, 1.0, z0 + 0.75), wood)
			for dz in [0.17, 1.33]:
				_box(Vector3(0.45, 2.0, 0.04), _P(deep - 0.25, 1.0, z0 + dz), wood)
			for k in 5:
				_box(Vector3(0.45, 0.03, 1.2), _P(deep - 0.25, 0.05 + float(k) * 0.48, z0 + 0.75), wood, false)
			for k in 21:
				var row := k / 7
				var fz := z0 + 0.3 + float(k % 7) * 0.13
				var fh := 0.3 + 0.04 * float((k * 5) % 3)
				_box(Vector3(0.3, fh, 0.08), _P(deep - 0.24, 0.53 + float(row) * 0.48 + fh / 2.0, fz), _m(CLOTH[(k * 3) % CLOTH.size()], 0.7), false)
			# stolda qog'ozlar, ruchka; devorda ramkali hujjat
			for k in 3:
				var pp := _box(Vector3(0.22, 0.006 + 0.01 * float(k), 0.3), desk + Vector3(float(_ax["sx"]) * 0.05, 0.78 + 0.008 * float(k), 0.35 + 0.02 * float(k)), white, false)
				pp.rotation.y = 0.15 * float(k - 1)
			_cyl(0.005, 0.14, desk + Vector3(0.0, 0.79, 0.6), _m(Color(0.1, 0.2, 0.6), 0.3), false).rotation.x = PI / 2.0
			# ramka deraza yonida (deraza zc ± 0.8 oralig'ida)
			_box(Vector3(0.02, 0.5, 0.4), _P(deep - 0.01, 1.75, z1 - 0.45), _m(Color(0.35, 0.25, 0.15), 0.5), false)
			_box(Vector3(0.012, 0.42, 0.32), _P(deep - 0.02, 1.75, z1 - 0.45), _m(Color(0.96, 0.95, 0.9), 0.6), false)
			# mehmon stuli: stolning yon uchida, xodimga qarab (yonma-yon emas)
			var gp := desk + Vector3(0, 0, 1.15)
			var gyaw := atan2(ch.x - gp.x, ch.z - gp.z)
			var gch := _chair(gp, gyaw, Color(0.3, 0.3, 0.32), Vector3.INF, "witness" if id == "police" else "chair")
			if id == "police" and tn != null:
				police_office = {"npc": tn, "chair": gch}
			_plant(_P(0.5, 0, z1 - 0.5))
			if kind == "print":
				_box(Vector3(0.8, 0.6, 0.6), _P(0.9, 0.5, z0 + 0.6), _m(Color(0.85, 0.85, 0.87), 0.4))
				_box(Vector3(0.3, 0.02, 0.2), _P(0.9, 0.81, z0 + 0.6), _m(Color(0.2, 0.8, 0.5), 0.3, 0.0, "", 1.0, 1.5), false)
				_sign("KARTA PRINTER", _P(0.5, 0.6, z0 + 0.6), 14, Color(0.2, 0.2, 0.25), _yaw_out(), false)
			if kind == "tech":
				for k in 4:
					_box(Vector3(0.08, 0.01, 0.15), desk + Vector3(0, 0.785, 0.15 + float(k) * 0.12), _m(Color(0.05, 0.05, 0.06), 0.2), false)
		"archive", "store":
			var nrow := maxi(1, int((deep - 1.0) / 1.3))
			for i in nrow:
				var a := 1.2 + float(i) * 1.3
				for sh in 4:
					_box(Vector3(0.5, 0.04, ln - 1.0), _P(a, 0.3 + float(sh) * 0.55, zc), steel, false)
				_box(Vector3(0.5, 2.2, 0.04), _P(a, 1.1, z0 + 0.5), steel)
				_box(Vector3(0.5, 2.2, 0.04), _P(a, 1.1, z1 - 0.5), steel)
				for sh in 4:
					for k in int((ln - 1.2) / 0.35):
						var col: Color = CLOTH[(i + sh + k) % CLOTH.size()] if kind == "archive" else Color(0.62, 0.46, 0.3).lightened(float((k + sh) % 3) * 0.06)
						var sz := Vector3(0.32, 0.28, 0.08) if kind == "archive" else Vector3(0.42, 0.4, 0.3)
						_box(sz, _P(a, 0.3 + float(sh) * 0.55 + sz.y / 2.0 + 0.02, z0 + 0.7 + float(k) * 0.35), _m(col, 0.9), false)
		"staff":
			_box(Vector3(0.8, 0.45, 1.8), _P(deep - 0.5, 0.225, zc), _m(Color(0.3, 0.32, 0.4), 0.9))
			_box(Vector3(0.2, 0.5, 1.8), _P(deep - 0.12, 0.7, zc), _m(Color(0.3, 0.32, 0.4), 0.9), false)
			_box(Vector3(0.6, 0.05, 0.9), _P(deep - 1.4, 0.45, zc), wood)
			_cyl(0.08, 0.2, _P(deep - 1.4, 0.58, zc - 0.2), _m(Color(0.85, 0.85, 0.87), 0.3, 0.6))
			for k in 3:
				_cyl(0.035, 0.08, _P(deep - 1.3, 0.51, zc + float(k) * 0.12), white, false, null, 0.03)
			_box(Vector3(0.6, 1.8, 0.6), _P(0.5, 0.9, z1 - 0.4), white)
			if staff:
				var st := {"p": origin + _P(deep - 0.55, 0, zc - 0.4), "yaw": _yaw_out(), "free": true, "table": Vector3.INF, "kind": "chair"}
				_seat_guest(st, ["M_Sit", "M_SitTalk"])
				_npc(_P(deep - 1.6, 0, zc + 0.8), _yaw_in(), "M_Phone", "", Color(0, 0, 0, 0), "phone")
		"kitchen_qozon", "kitchen_mangal", "kitchen_fry":
			var tile := _m(Color(0.9, 0.9, 0.88), 0.4, 0.0, "white", 0.5)
			_box(Vector3(0.03, 1.8, ln - 0.2), _P(deep - 0.02, 0.9, zc), tile, false)
			# po'lat ish stoli markazda, plita uzoq devorda
			_box(Vector3(0.9, 0.9, ln * 0.5), _P(deep * 0.45, 0.45, zc), steel)
			for k in 4:
				_box(Vector3(0.3, 0.02, 0.4), _P(deep * 0.45, 0.91, zc - ln * 0.2 + float(k) * ln * 0.13), _m([Color(0.9, 0.85, 0.75), Color(0.4, 0.7, 0.3), Color(0.85, 0.3, 0.2), Color(0.95, 0.95, 0.9)][k], 0.8), false)
			if kind != "kitchen_qozon":
				_box(Vector3(0.8, 0.9, ln - 1.0), _P(deep - 0.4, 0.45, zc), _m(Color(0.2, 0.2, 0.22), 0.4, 0.6))
			if kind == "kitchen_qozon":
				# past g'isht o'choq: qozon labi ~0.8 m (O_OshKapgir klipi kapgirni shu balandlikka yetkazadi)
				var brick := _m(Color(0.62, 0.36, 0.24), 0.9)
				for k in 2:
					var qz := zc - 1.2 + float(k) * 2.4
					_box(Vector3(1.3, 0.4, 1.3), _P(deep - 0.6, 0.2, qz), brick)
					_cyl(0.55, 0.45, _P(deep - 0.6, 0.6, qz), _m(Color(0.1, 0.1, 0.11), 0.5, 0.5), false, null, 0.35)
					_cyl(0.5, 0.04, _P(deep - 0.6, 0.78, qz), _m(Color(0.82, 0.52, 0.22), 0.8))
					_cyl(0.3, 0.02, _P(deep - 0.6, 0.41, qz), _m(Color(1.0, 0.45, 0.1), 0.6, 0.0, "", 1.0, 3.0))
					_steam(_P(deep - 0.6, 0.95, qz))
					var oc := _npc(_P(deep - 1.4, 0, qz), _yaw_in(), "M_IdleShift", "", Color(0.96, 0.96, 0.95))
					if Humanoid.has_anim(oc, "O_OshKapgir"):
						Humanoid.play(oc, "O_OshKapgir")
						Humanoid.prop(oc, "ladle", true)
				_tandir(_P(1.0, 0, z0 + 1.0))
			elif kind == "kitchen_mangal":
				_box(Vector3(0.5, 0.06, ln - 1.4), _P(deep - 0.4, 0.93, zc), _m(Color(1.0, 0.35, 0.08), 0.6, 0.0, "", 1.0, 3.0), false)
				for k in int((ln - 1.6) / 0.25):
					_box(Vector3(0.6, 0.025, 0.025), _P(deep - 0.4, 1.0, z0 + 0.8 + float(k) * 0.25), _m(Color(0.45, 0.22, 0.1), 0.7), false)
				_box(Vector3(0.9, 0.6, ln - 1.0), _P(deep - 0.45, 2.6, zc), steel, false)
				_steam(_P(deep - 0.4, 1.1, zc), 20, Color(0.5, 0.5, 0.53, 0.55))
			else:
				for k in 2:
					_box(Vector3(0.6, 0.12, 0.5), _P(deep - 0.4, 0.96, zc - 0.6 + float(k) * 1.2), _m(Color(0.85, 0.6, 0.15), 0.3), false)
				_box(Vector3(0.9, 0.6, ln - 1.0), _P(deep - 0.45, 2.6, zc), steel, false)
			var fire := OmniLight3D.new()
			fire.position = _P(deep - 0.6, 1.4, zc)
			fire.light_color = Color(1.0, 0.6, 0.3)
			fire.light_energy = 0.7
			fire.omni_range = 3.5
			room.add_child(fire)
			_box(Vector3(0.7, 1.9, 0.7), _P(0.5, 0.95, z1 - 0.45), steel)
			_box(Vector3(0.6, 0.9, 1.0), _P(0.45, 0.45, z1 - 1.5), steel)
			_cyl(0.2, 0.15, _P(0.45, 0.85, z1 - 1.5), _m(Color(0.6, 0.62, 0.65), 0.2, 0.9))
			for k in 2:
				if k == 0 and kind == "kitchen_qozon":
					continue   # o'choq oldida qozonchilar turadi
				if k == 1:
					# ish stoliga qarab pichoq bilan sabzi/go'sht to'g'raydi (ANI O_Kesish, stol 0.9 m)
					_npc(_P(deep * 0.45 - 0.75, 0, zc + 0.5), _yaw_in(), "O_Kesish", "", Color(0.96, 0.96, 0.95), "knife")
					continue
				_npc(_P(deep * 0.45 + 0.75, 0, zc - 0.5), _yaw_in(), "M_IdleShift", "", Color(0.96, 0.96, 0.95))
		"dough", "dish", "sort", "wash":
			_box(Vector3(0.9, 0.85, ln - 1.2), _P(deep - 0.6, 0.425, zc), wood if kind != "dish" else steel)
			for k in int((ln - 1.4) / 0.3):
				var top := _P(deep - 0.6, 0.9, z0 + 0.8 + float(k) * 0.3)
				match kind:
					"dough":
						_ball(0.08, top, _m(Color(0.95, 0.92, 0.86), 0.9)).scale = Vector3(1, 0.6, 1)
					"dish":
						for f in 4:
							_cyl(0.12, 0.015, top + Vector3(0, float(f) * 0.02, 0), white, false)
					"sort":
						_box(Vector3(0.3, 0.22, 0.25), top + Vector3(0, 0.1, 0), _m(Color(0.62, 0.46, 0.3).lightened(float(k % 3) * 0.08), 0.9), false)
					_:
						_box(Vector3(0.35, 0.06, 0.25), top, _m(CLOTH[k % CLOTH.size()].lightened(0.3), 0.95), false)
			if kind == "dough":
				for k in 3:
					_cyl(0.22, 0.6, _P(0.5, 0.3, z0 + 0.5 + float(k) * 0.5), _m(Color(0.93, 0.9, 0.82), 0.95), false, null, 0.25)
			if kind == "wash":
				for k in 2:
					var bz := z0 + 0.8 + float(k) * 1.3
					_cyl(0.25, 0.2, _P(0.6, 0.95, bz), _m(Color(0.1, 0.1, 0.11), 0.3), false, null, 0.18)
					_barber_chair(_P(1.3, 0, bz), _yaw_out())
			if kind == "sort":
				for k in 5:
					_box(Vector3(0.6, 0.5, 0.5), _P(0.5, 0.25 + float(k / 3) * 0.5, z0 + 0.5 + float(k % 3) * 0.6), _m(Color(0.6, 0.45, 0.3), 0.9))
			if staff:
				_npc(_P(deep - 1.3, 0, zc), _yaw_in(), "M_IdleShift" if kind != "sort" else "M_Carry", "", Color(0.95, 0.95, 0.95) if kind != "sort" else Color(0.15, 0.3, 0.55), "box" if kind == "sort" else "")
		"class":
			_box(Vector3(0.04, 1.2, 2.6), _P(deep - 0.05, 1.8, zc), white, false)
			for k in 3:
				_cyl(0.2, 0.02, _P(deep - 0.08, 1.9, zc - 0.8 + float(k) * 0.8), _m([Color(0.85, 0.1, 0.1), Color(0.1, 0.35, 0.8), Color(0.95, 0.75, 0.1)][k], 0.4)).rotation.z = PI / 2.0
			_sign("YO'L HARAKATI QOIDALARI", _P(deep - 0.08, 2.55, zc), 20, Color(0.1, 0.2, 0.4), _yaw_out(), false)
			_npc(_P(deep - 0.8, 0, zc + 1.4), _yaw_out(), "M_IdleShift", "", Color(0.25, 0.3, 0.4))
			for row in 3:
				for col in 3:
					var dp := _P(0.9 + float(row) * 1.3, 0, zc - 1.6 + float(col) * 1.6)
					_box(Vector3(0.5, 0.05, 1.1), dp + Vector3(float(_ax["sx"]) * 0.35, 0.74, 0), wood)
					_box(Vector3(0.05, 0.72, 1.0), dp + Vector3(float(_ax["sx"]) * 0.55, 0.36, 0), wood, false)
					var st := _chair(dp, _yaw_in(), Color(0.12, 0.25, 0.55))
					if (row + col) % 2 == 0:
						_seat_guest(st, ["M_Sit", "M_Type"])
		"doctor":
			var desk := _P(deep - 1.0, 0, z0 + 1.0)
			_box(Vector3(0.8, 0.05, 1.3), desk + Vector3(0, 0.75, 0), white)
			_box(Vector3(0.75, 0.72, 0.05), desk + Vector3(0, 0.36, -0.6), white, false)
			_box(Vector3(0.05, 0.3, 0.45), desk + Vector3(float(_ax["sx"]) * 0.25, 0.98, 0), _m(Color(0.08, 0.08, 0.09), 0.3), false)
			var ch := desk + Vector3(-float(_ax["sx"]) * 0.7, 0, 0)
			_chair(ch, _yaw_in(), Color(0.95, 0.95, 0.95))
			var dn := _npc(ch + Vector3(0, -0.03, 0), _yaw_in(), "M_Type", "", Color(0.93, 0.95, 0.96))
			# bemor stuli: stolning yo'lak tomonida, shifokorga qarab (kasalxona jarayoni, service_flows)
			var pc := desk + Vector3(0, 0, 1.0)
			doc_rooms.append({"npc": dn, "chair": _chair(pc, PI, Color(0.3, 0.6, 0.62), Vector3.INF, "patient")})
			# kushetka, parda, ko'z jadvali, qo'l yuvgich
			_box(Vector3(0.7, 0.6, 1.8), _P(deep - 0.5, 0.3, z1 - 1.0), _m(Color(0.6, 0.8, 0.85), 0.6))
			_box(Vector3(0.5, 0.1, 0.35), _P(deep - 0.5, 0.65, z1 - 0.3), white, false)
			_box(Vector3(0.03, 1.8, 1.0), _P(deep - 1.2, 1.1, z1 - 1.0), _m(Color(0.55, 0.8, 0.82), 0.95), false)
			_box(Vector3(0.6, 0.8, 0.02), _P(1.0, 1.6, z0 + 0.06), white, false)
			_sign("Ш Б\nМ Н К\nЫ М Б Ш", _P(1.0, 1.6, z0 + 0.08), 18, Color(0.1, 0.1, 0.1), 0.0, false)
			_cyl(0.18, 0.12, _P(0.5, 0.85, z1 - 0.3), white, false, null, 0.13)
		"ward":
			var nb := maxi(1, int((ln - 0.4) / 1.1))
			for k in nb:
				var bz := z0 + 0.2 + (float(k) + 0.5) * (ln - 0.4) / float(nb)
				_box(Vector3(1.9, 0.5, 0.9), _P(deep - 1.0, 0.45, bz), _m(Color(0.92, 0.94, 0.96), 0.5))
				_box(Vector3(1.4, 0.12, 0.88), _P(deep - 1.2, 0.76, bz), _m(Color(0.6, 0.75, 0.88), 0.9), false)
				_box(Vector3(0.4, 0.12, 0.6), _P(deep - 0.25, 0.78, bz), white, false)
				_box(Vector3(0.05, 0.9, 0.9), _P(deep - 0.02, 0.9, bz), steel, false)
				_cyl(0.015, 1.7, _P(deep - 0.4, 0.85, bz + 0.5), steel)
				_box(Vector3(0.1, 0.2, 0.05), _P(deep - 0.4, 1.6, bz + 0.5), _m(Color(0.85, 0.9, 0.95, 0.7), 0.1), false)
				if k % 2 == 0:
					var st := {"p": origin + _P(deep - 1.9, 0.12, bz), "yaw": _yaw_out(), "free": true, "table": Vector3.INF, "kind": "chair"}
					_seat_guest(st, ["M_Sit"])
		"cell":
			var bars := _m(Color(0.25, 0.25, 0.27), 0.4, 0.8)
			var ba := 1.6
			for k in int((ln - 0.3) / 0.15):
				_cyl(0.015, 2.4, _P(ba, 1.2, z0 + 0.2 + float(k) * 0.15), bars, false)
			_box(Vector3(0.08, 0.08, ln - 0.2), _P(ba, 2.4, zc), bars, false)
			_box(Vector3(0.08, 2.4, ln - 0.2), _P(ba, 1.2, zc), _m(Color(0, 0, 0, 0.0), 1.0))
			_box(Vector3(0.5, 0.45, ln - 0.6), _P(deep - 0.3, 0.225, zc), _m(Color(0.4, 0.35, 0.3), 0.7))
			var st := {"p": origin + _P(deep - 0.35, 0, zc), "yaw": _yaw_out(), "free": true, "table": Vector3.INF, "kind": "chair"}
			_seat_guest(st, ["M_Sit", "M_SitAngry"])
		"locker":
			var lc := _m(Color(0.3, 0.45, 0.6), 0.4, 0.5)
			for k in int((ln - 0.4) / 0.45):
				var bz := z0 + 0.4 + float(k) * 0.45
				_box(Vector3(0.5, 1.9, 0.43), _P(deep - 0.27, 0.95, bz), lc)
				_box(Vector3(0.02, 0.15, 0.03), _P(deep - 0.53, 1.2, bz + 0.12), steel, false)
			_box(Vector3(0.4, 0.45, ln - 1.2), _P(deep - 1.4, 0.225, zc), wood)
			if mode != "lock":
				_npc(_P(deep - 2.0, 0, zc), _yaw_in(), "M_IdleShift", "", Color(0.2, 0.4, 0.8))
		"shower":
			var tile := _m(Color(0.85, 0.9, 0.95), 0.2, 0.0, "white", 0.5)
			_box(Vector3(0.03, 2.2, ln - 0.2), _P(deep - 0.02, 1.1, zc), tile, false)
			_box(Vector3(deep - 0.1, 0.02, ln - 0.2), _P(deep / 2.0, 0.011, zc), tile, false)
			for k in 3:
				var a := 1.2 + float(k) * 1.2
				_box(Vector3(0.04, 2.0, 1.2), _P(a - 0.6, 1.0, z1 - 0.7), _m(Color(0.7, 0.75, 0.8, 0.6), 0.1), false)
				# devordagi quvur, kran, yelka va dush boshi bir-biriga ulangan
				_cyl(0.014, 1.3, _P(a, 1.65, z1 - 0.04), steel)
				_cyl(0.014, 0.4, _P(a, 2.3, z1 - 0.22), steel).rotation.x = PI / 2.0
				_cyl(0.09, 0.03, _P(a, 2.27, z1 - 0.42), steel)
				_box(Vector3(0.12, 0.07, 0.06), _P(a, 1.05, z1 - 0.06), steel, false)
				_cyl(0.05, 0.01, _P(a, 0.012, z1 - 0.6), _m(Color(0.3, 0.3, 0.32), 0.4, 0.8))
			_box(Vector3(deep - 0.1, 2.2, 0.03), _P(deep / 2.0, 1.1, z1 - 0.02), tile, false)
			_box(Vector3(1.2, 0.45, 0.35), _P(0.9, 0.22, z0 + 0.4), _m(Color(0.55, 0.4, 0.25), 0.7), true)
			_box(Vector3(0.5, 0.03, 0.3), _P(0.9, 0.46, z0 + 0.4), _m(Color(0.9, 0.9, 0.95), 0.9), false)
		"cinema":
			# ekran uzoq devorda, zinapoyali qatorlar
			_box(Vector3(0.04, 2.6, ln - 0.8), _P(deep - 0.05, 2.1, zc), _m(Color(0.05, 0.05, 0.06), 0.3), false)
			var film := Color(0.25, 0.4, 0.75) if fmod(z0, 12.0) < 1.0 else Color(0.8, 0.45, 0.2)
			_box(Vector3(0.02, 2.4, ln - 1.0), _P(deep - 0.08, 2.1, zc), _m(film, 0.3, 0.0, "", 1.0, 1.6), false)
			var glow := OmniLight3D.new()
			glow.position = _P(deep - 1.5, 2.0, zc)
			glow.light_color = film.lightened(0.3)
			glow.light_energy = 0.8
			glow.omni_range = deep
			room.add_child(glow)
			# film ko'rsatiladigan alohida qatlam (o'z materiali: har sahnada rang o'zgaradi)
			var scm := StandardMaterial3D.new()
			scm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			scm.albedo_color = film
			scm.cull_mode = BaseMaterial3D.CULL_DISABLED
			var scq := MeshInstance3D.new()
			var sqm := QuadMesh.new()
			sqm.size = Vector2(ln - 1.0, 2.4)
			scq.mesh = sqm
			scq.material_override = scm
			scq.position = _P(deep - 0.1, 2.1, zc)
			scq.rotation.y = -_yaw_in()
			scq.visible = false
			room.add_child(scq)
			var sl := _sign("", _P(deep - 0.13, 2.15, zc), 56, Color.WHITE, -_yaw_in(), true)
			sl.double_sided = true
			sl.outline_size = 10
			sl.outline_modulate = Color(0, 0, 0, 0.85)
			cinema_screens.append({"light": glow, "label": sl, "quad": scq, "mat": scm})
			_box(Vector3(deep - 0.1, 0.02, ln - 0.2), _P(deep / 2.0, 0.011, zc), _m(Color(0.35, 0.06, 0.1), 0.95, 0.0, "carpet", 1.5), false)
			var seat_m := _m(Color(0.55, 0.06, 0.1), 0.7)
			for row in 5:
				var a := deep - 2.6 - float(row) * 1.05
				var hy := float(row) * 0.18
				if row > 0:
					_box(Vector3(1.05, hy, ln - 1.4), _P(a - 0.1, hy / 2.0, zc + 0.3), _m(Color(0.25, 0.05, 0.08), 0.9))
				for k in int((ln - 1.8) / 0.6):
					var bz := z0 + 1.2 + float(k) * 0.6
					_box(Vector3(0.5, 0.12, 0.5), _P(a, hy + 0.42, bz), seat_m, false)
					_box(Vector3(0.1, 0.6, 0.5), _P(a - 0.25, hy + 0.72, bz), seat_m, false)
					var st := {"p": origin + _P(a + 0.02, hy, bz), "yaw": _yaw_in(), "free": true, "table": Vector3.INF, "kind": "chair"}
					if (row * 7 + k * 3) % 5 == 0:
						_seat_guest(st, ["M_Sit", "M_SitDrink"])
					elif row == 2 and k % 2 == 0:
						# o'yinchi uchun bo'sh joy: chipta bilan o'tirsa film boshlanadi
						st["kind"] = "cinema"
						st["screen"] = cinema_screens.size() - 1
						seats.append(st)
			_box(Vector3(0.4, 0.15, 0.02), _P(0.3, 2.3, z1 - 0.12), _m(Color(0.1, 0.75, 0.35), 0.5, 0.0, "", 1.0, 2.0), false)

## Har xonaga mayda haqiqiy narsalar: tashqi devorda deraza (ko'cha ko'rinishi), batareya,
## konditsioner, soat, rozetka, chiqindi qutisi, e'lon.
func _room_details(kind: String, deep: float, z0: float, z1: float, u_r1: float) -> void:
	var ln := z1 - z0
	var zc := (z0 + z1) / 2.0
	var sx: float = _ax["sx"]
	var white := _m(Color(0.95, 0.95, 0.94), 0.4)
	var night: bool = float(main.nt) > 0.5
	if not kind in ["wc", "cell", "cinema", "store", "archive", "shower"] and ln >= 2.4:
		var wx := sx * (u_r1 - 0.01)
		var ww := minf(1.6, ln - 0.9)
		_quad(Vector2(ww, 1.4), Vector3(wx, 1.85, zc), _view_mat(night), -sx * PI / 2.0)
		_box(Vector3(0.02, 1.4, ww), Vector3(wx - sx * 0.04, 1.85, zc), _m(Color(0.75, 0.85, 0.9, 0.18), 0.04, 0.3), false)
		_box(Vector3(0.2, 0.08, ww + 0.15), Vector3(wx - sx * 0.1, 1.12, zc), white, false)
		_box(Vector3(0.16, 0.07, ww + 0.1), Vector3(wx - sx * 0.08, 2.58, zc), white, false)
		_box(Vector3(0.05, 1.4, 0.05), Vector3(wx - sx * 0.05, 1.85, zc), white, false)
		# deraza ostida batareya (qovurg'ali)
		for k in int(ww / 0.1):
			_box(Vector3(0.08, 0.5, 0.06), Vector3(wx - sx * 0.12, 0.6, zc - ww / 2.0 + 0.1 + float(k) * 0.1), white, false)
	# konditsioner (xona ichki devorida yuqorida)
	if not kind in ["wc", "cell", "store", "archive", "shower"]:
		_box(Vector3(0.22, 0.28, 0.85), _P(0.12, 3.5, zc), white, false)
		_box(Vector3(0.02, 0.04, 0.75), _P(0.24, 3.4, zc), _m(Color(0.7, 0.7, 0.72), 0.4), false)
	# soat, rozetka, chiqindi qutisi
	if not kind in ["wc", "shower", "cinema"]:
		var ck := _cyl(0.16, 0.04, Vector3(0, 0, 0), _m(Color(0.96, 0.96, 0.95), 0.4), false)
		ck.position = Vector3(sx * (u_r1 - 0.03), 2.9, z0 + 0.45)
		ck.rotation.z = PI / 2.0
		_box(Vector3(0.01, 0.12, 0.012), Vector3(sx * (u_r1 - 0.055), 2.93, z0 + 0.45), _m(Color(0.1, 0.1, 0.1), 0.4), false)
		_box(Vector3(0.01, 0.012, 0.09), Vector3(sx * (u_r1 - 0.055), 2.9, z0 + 0.49), _m(Color(0.1, 0.1, 0.1), 0.4), false)
	_box(Vector3(0.02, 0.08, 0.14), _P(deep - 0.01, 0.3, z1 - 0.3), white, false)
	_cyl(0.13, 0.32, _P(0.35, 0.16, z0 + 0.35), _m(Color(0.25, 0.27, 0.3), 0.5), false, null, 0.11)

## Yo'lak: o't o'chirgich, evakuatsiya rejasi, e'lonlar taxtasi, suv kuleri, farrosh va "ho'l pol" belgisi.
func _corridor_details(sx: float, u_c0: float, d: float, door_z: float) -> void:
	var red := _m(Color(0.8, 0.08, 0.06), 0.4, 0.3)
	var wx := sx * (u_c0 + 0.04)
	var ez := 0.6 if door_z > 2.0 else d - 0.6
	_cyl(0.08, 0.5, Vector3(sx * (u_c0 + 0.13), 0.75, ez), red)
	_box(Vector3(0.02, 0.3, 0.16), Vector3(sx * (u_c0 + 0.03), 1.35, ez), _m(Color(0.85, 0.1, 0.1), 0.5), false)
	_sign("O'T O'CHIRGICH", Vector3(sx * (u_c0 + 0.045), 1.35, ez), 9, Color.WHITE, sx * PI / 2.0, false)
	# evakuatsiya rejasi va e'lonlar
	var pz := clampf(door_z + 1.6, 1.0, d - 1.0)
	_box(Vector3(0.02, 0.5, 0.7), Vector3(wx, 1.6, pz), _m(Color(0.95, 0.95, 0.92), 0.5), false)
	_box(Vector3(0.01, 0.35, 0.55), Vector3(wx + sx * 0.012, 1.6, pz), _m(Color(0.2, 0.6, 0.3), 0.5), false)
	_sign("EVAKUATSIYA REJASI", Vector3(wx + sx * 0.02, 1.9, pz), 9, Color(0.1, 0.1, 0.1), sx * PI / 2.0, false)
	var nz := clampf(door_z - 1.8, 1.0, d - 1.0)
	_box(Vector3(0.03, 0.8, 1.2), Vector3(wx, 1.6, nz), _m(Color(0.55, 0.4, 0.25), 0.8), false)
	for k in 4:
		var nc: Color = [Color(1, 1, 0.85), Color(0.85, 0.95, 1), Color(1, 0.9, 0.9), Color(0.95, 0.95, 0.95)][k]
		_box(Vector3(0.01, 0.28, 0.21), Vector3(wx + sx * 0.02, 1.75 - float(k / 2) * 0.35, nz - 0.3 + float(k % 2) * 0.6), _m(nc, 0.9), false)
	_sign("E'LONLAR", Vector3(wx + sx * 0.03, 2.08, nz), 12, Color(0.95, 0.95, 0.9), sx * PI / 2.0, false)
	# farrosh pol yuvmoqda, sariq belgi
	var mz := clampf(door_z + 3.5, 1.5, d - 1.5)
	var cl := _npc(Vector3(sx * (u_c0 + 0.9), 0, mz), PI * 0.5 * sx, "M_IdleShift", "", Color(0.25, 0.45, 0.6))
	cl.set_meta("cleaner", true)
	_cyl(0.012, 1.2, Vector3(sx * (u_c0 + 0.6), 0.6, mz + 0.35), _m(Color(0.75, 0.6, 0.3), 0.6)).rotation.x = 0.35
	_box(Vector3(0.3, 0.04, 0.12), Vector3(sx * (u_c0 + 0.6), 0.02, mz + 0.55), _m(Color(0.85, 0.85, 0.8), 0.95), false)
	_box(Vector3(0.35, 0.25, 0.3), Vector3(sx * (u_c0 + 1.4), 0.13, mz - 0.6), _m(Color(0.2, 0.35, 0.7), 0.4), false)
	var yl := _m(Color(1.0, 0.82, 0.05), 0.4)
	for t in [-1.0, 1.0]:
		var sg := _box(Vector3(0.03, 0.6, 0.3), Vector3(sx * (u_c0 + 1.1) + t * 0.08, 0.3, mz + 1.4), yl, false)
		sg.rotation.z = t * 0.25
	_sign("HO'L POL!", Vector3(sx * (u_c0 + 1.2), 0.35, mz + 1.4), 12, Color(0.1, 0.1, 0.1), sx * PI / 2.0, false)
	# ho'l pol yaltirashi
	_box(Vector3(1.2, 0.004, 1.6), Vector3(sx * (u_c0 + 0.9), 0.003, mz + 0.4), _m(Color(0.7, 0.75, 0.8, 0.25), 0.02, 0.2), false)

## Qozon va tandir ustida bug'.
func _steam(pos: Vector3, amount := 18, tint := Color(1, 1, 1, 0.22)) -> void:
	if main.settings and int(main.settings.data.get("quality", 2)) < 1:
		return
	var pt := GPUParticles3D.new()
	pt.amount = amount
	pt.lifetime = 2.6
	pt.position = pos
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 12.0
	pm.initial_velocity_min = 0.25
	pm.initial_velocity_max = 0.5
	pm.gravity = Vector3(0, 0.05, 0)
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.25
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	var cr := Curve.new()
	cr.add_point(Vector2(0, 0.0))
	cr.add_point(Vector2(0.3, 1.0))
	cr.add_point(Vector2(1, 0.0))
	var ct := CurveTexture.new()
	ct.curve = cr
	pm.alpha_curve = ct
	pt.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.5, 0.5)
	var sm := StandardMaterial3D.new()
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.vertex_color_use_as_albedo = true
	sm.albedo_color = tint
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	sm.albedo_texture = gt
	qm.material = sm
	pt.draw_pass_1 = qm
	room.add_child(pt)
