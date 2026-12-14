extends Node
## Haydash yordamchilari (Haydash yordamchilari 1-90): rejimlar Yengil / O'rtacha / Haqiqiy, ABS, ESP, drift yordami,
## kruiz-kontrol va tezlik cheklovchi, favqulodda avto-tormoz, qatorda ushlash, parkovka datchigi (pip-pip),
## ko'r nuqta, piyoda ogohlantirishi, birinchi marta maslahatlar, "Yo'ldosh" maslahatlari, safar bahosi.
## Yordamchilar sezilmasligi kerak (29): kichik tuzatishlar, o'yinchi o'zi zo'r haydayotgandek his qiladi.

const Lang = preload("res://scripts/lang.gd")
const PRESETS := ["Yengil", "O'rtacha", "Haqiqiy"]
## Har bir yordamchi: [kalit, nom, belgi]
const LIST := [
	["abs", "ABS (tormozda g'ildirak qotmaydi)", "brake"],
	["esp", "Barqarorlik (ESP)", "esp"],
	["tcs", "Tortish nazorati", "esp"],
	["counter", "Drift yordami (aylanib ketmaslik)", "drift"],
	["corner", "Burilishda o'zi sekinlashish", "turn"],
	["smooth", "Rulni silliqlash", "wheel"],
	["aeb", "Favqulodda avto-tormoz", "warn"],
	["lane", "Qatorda ushlash", "lane"],
	["park", "Parkovka datchigi", "sensor"],
	["rear_cam", "Orqaga yurganda kamera orqaga qaraydi", "camera"],
	["blind", "Ko'r nuqta ogohlantirishi", "blind"],
	["speed_warn", "Tezlik chegarasi ogohlantirishi", "speed"],
	["radar_warn", "Radar ogohlantirishi (300 m)", "radar"],
	["antistall", "Mexanikada o'chib qolmaslik", "gear"],
	["tips", "Maslahatlar", "info"],
	["yoldosh", "Yo'ldosh (ovozli yordamchi)", "chat"],
]
## Rejimlar: qaysi yordamchi yoqilgan (88). Haqiqiy: faqat mashinada bor bo'lsa (89).
const P_ON := {
	0: ["abs", "esp", "tcs", "counter", "corner", "smooth", "aeb", "lane", "park", "rear_cam", "blind", "speed_warn", "radar_warn", "antistall", "tips", "yoldosh"],
	1: ["abs", "esp", "tcs", "smooth", "park", "rear_cam", "blind", "speed_warn", "radar_warn", "antistall", "tips", "yoldosh"],
	2: ["abs", "esp", "speed_warn", "rear_cam"],
}
## Haqiqiy rejimda faqat o'rnatilgan uskunalar ishlaydi (ustaxonada o'rnatiladi, 90).
const EQUIP := ["park", "blind", "abs", "esp", "dashcam"]

var main
var on := {}               # kalit -> bool (hozirgi holat)
# --- kruiz-kontrol va cheklovchi (8, 85) ---
var cruise := false
var cruise_v := 0.0
var limiter := false
var limit_v := 0.0
# --- shu kadrdagi holatlar (HUD o'qiydi) ---
var aeb_on := false          # avto-tormoz ishladi
var ped_warn := false        # oldinda piyoda (21, 80)
var front_warn := false      # oldinda yaqin to'siq
var rear_dist := -1.0        # orqa datchik masofasi (m), -1 = yo'q
var test_rear := -1.0        # faqat rasm testi uchun: orqa masofani majburlash
var front_dist := -1.0
var blind_l := false
var blind_r := false
var lane_on := false
var lane_side := 0           # qatorni almashtirish ogohlantirishi
var _beep_t := 0.0
var _scan_t := 0.0
var _beeper: AudioStreamPlayer
var _chime: AudioStreamPlayer
var _beep_wav: AudioStreamWAV
var _chime_wav: AudioStreamWAV
var _warn_wav: AudioStreamWAV
var _st_idle := 0.0
var _said := {}              # bir marta aytiladigan maslahatlar (shu safarda)
var _tips_done := {}         # birinchi marta maslahatlari (saqlanadi)
# --- safar statistikasi (55, 72) ---
var trip := {}

func setup(m) -> void:
	main = m
	_beep_wav = _tone(1950.0, 0.07, 0.35)
	_chime_wav = _chime_tone()
	_warn_wav = _tone(1250.0, 0.11, 0.5)
	_beeper = AudioStreamPlayer.new()
	_beeper.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	add_child(_beeper)
	_chime = AudioStreamPlayer.new()
	_chime.bus = _beeper.bus
	add_child(_chime)
	_tips_done = main.settings.data.get("tips_done", {}).duplicate()
	apply_settings()

# ---------------- sozlamalar ----------------

func preset() -> int:
	return int(main.settings.data.get("assist_preset", 0))

## Sozlamalardan yordamchilar holatini oladi (rejim yoki o'zi tanlagan).
func apply_settings() -> void:
	var pr := preset()
	var custom: Dictionary = main.settings.data.get("assists", {})
	for a in LIST:
		var k: String = a[0]
		if pr <= 2:
			on[k] = k in P_ON[pr]
		else:
			on[k] = bool(custom.get(k, k in P_ON[1]))
	_apply_car()

func set_preset(i: int) -> void:
	main.settings.set_value("assist_preset", i)
	apply_settings()

func set_one(k: String, v: bool) -> void:
	var custom: Dictionary = {}
	for a in LIST:
		custom[a[0]] = bool(on.get(a[0], false))
	custom[k] = v
	main.settings.data["assists"] = custom
	main.settings.set_value("assist_preset", 3)
	apply_settings()

## Haqiqiy hayot (89): uskuna shu mashinada bo'lmasa ishlamaydi.
func has_equip(k: String) -> bool:
	if preset() != 2:
		return true
	if main.car == null or main.car.dyn.p.is_empty():
		return false
	if k in ["abs", "esp"]:
		var t: Dictionary = main.state.tune(main.state.car) if main.state.has_method("tune") else {}
		return bool(main.car.dyn.p.get(k, false)) or bool(t.get(k, false))
	var tt: Dictionary = main.state.tune(main.state.car) if main.state.has_method("tune") else {}
	return bool(tt.get(k, false))

func is_on(k: String) -> bool:
	if not bool(on.get(k, false)):
		return false
	if preset() == 2 and k in EQUIP:
		return has_equip(k)
	return true

func _apply_car() -> void:
	if main == null or main.car == null:
		return
	var d = main.car.dyn
	d.a_abs = is_on("abs")
	d.a_esp = is_on("esp")
	d.a_tcs = is_on("tcs")
	d.a_counter = is_on("counter")
	d.a_corner = is_on("corner")
	d.a_smooth = is_on("smooth") or not bool(main.settings.data.get("assist_kb_raw", false))
	d.a_antistall = is_on("antistall")
	d.manual = int(main.settings.data.get("gearbox", 0)) == 1

## Sozlamalar menyusidagi "Haydash" bo'limi (menus.gd chaqiradi).
func build_settings(vb: Control, menus) -> void:
	var st = main.settings
	menus._option(vb, Lang.t("Yordamchilar"), [Lang.t("Yengil"), Lang.t("O'rtacha"), Lang.t("Haqiqiy")], mini(preset(), 2) if preset() <= 2 else 1, func(i):
		set_preset(i)
		menus._refresh())
	if preset() == 3:
		menus._info(vb, Lang.t("Rejim"), Lang.t("O'zim tanlaganman"))
	menus._option(vb, Lang.t("Uzatmalar qutisi"), [Lang.t("Avtomat"), Lang.t("Mexanika (Z / X)")], int(st.data.get("gearbox", 0)), func(i):
		st.set_value("gearbox", i)
		apply_settings())
	for a in LIST:
		var k: String = a[0]
		menus._check(vb, Lang.t(String(a[1])), bool(on.get(k, false)), func(v): set_one(k, v))
	if preset() == 2:
		menus._info(vb, Lang.t("Haqiqiy rejim"), Lang.t("Datchik va kamera faqat ustaxonada o'rnatilgan bo'lsa"))


# ---------------- fizika oldidan: kiritishni o'zgartirish ----------------

## player_car.drive() chaqiradi: kruiz, cheklovchi, avto-tormoz, qatorda ushlash.
func filter(car, d: Dictionary, dt: float) -> Dictionary:
	_apply_car()
	aeb_on = false
	var v: float = car.v
	# kruiz (8, 85): tormoz bosilsa o'chadi, gaz bosilsa vaqtincha tezlashadi
	if cruise:
		if float(d["brk"]) > 0.1 or v < 2.0:
			cruise = false
			_hud_note("cruise_off")
		elif float(d["thr"]) < 0.05:
			d["thr"] = clampf((cruise_v - v) * 0.35 + 0.18, 0.0, 1.0)
	if limiter and v > limit_v - 0.3:
		d["thr"] = minf(float(d["thr"]), clampf((limit_v - v) * 0.5, 0.0, 1.0))
	# favqulodda avto-tormoz (7, 81): faqat Yengil rejimda, o'yinchi tormoz bermasa
	if is_on("aeb") and v > 4.0 and float(d["brk"]) < 0.6 and (front_warn or ped_warn):
		var ttc: float = front_dist / maxf(v, 0.1) if front_dist >= 0.0 else 9.0
		if ttc < 0.9:
			d["brk"] = 1.0
			d["thr"] = 0.0
			aeb_on = true
			cruise = false
	# qatorda ushlash (1, 82): rul qo'yib yuborilganda yengil to'g'rilash
	lane_on = false
	if is_on("lane") and v > 7.0 and absf(float(d["st"])) < 0.02 and not bool(d["hb"]):
		_st_idle += dt
		if _st_idle > 0.35:
			var n := _lane_nudge(car)
			if n != 0.0:
				d["st"] = n
				lane_on = true
	else:
		_st_idle = 0.0
	return d

func _lane_nudge(car) -> float:
	var g = main.city.get("graph") if main.real_map else null
	if g == null:
		return 0.0
	var p2 := Vector2(car.position.x, car.position.z)
	var r: Dictionary = g.nearest_road(p2, 20.0, 1)
	if r.is_empty():
		return 0.0
	var e: int = r["edge"]
	var dist: float = r["dist"]
	if dist < 14.0 or dist > float(g.e_len[e]) - 14.0:
		return 0.0     # chorraha yaqinida aralashmaymiz (burilish)
	var dir: Vector2 = r["dir"]
	var f := Vector2(sin(car.heading), cos(car.heading))
	var fw := f.dot(dir) > 0.0
	var ld := dir if fw else -dir
	var ang := ld.angle_to(f)
	if absf(ang) > deg_to_rad(14.0):
		return 0.0
	# o'z yo'nalishidagi eng yaqin qator markazi
	var n: int = int(g.e_f[e]) if fw else int(g.e_bk[e])
	if n <= 0:
		return 0.0
	var off: float = float(r["off"]) * (1.0 if fw else -1.0)   # harakat yo'nalishiga nisbatan o'ngga +
	var lw: float = float(g.e_lw[e])
	var base: float = (-(n * lw) / 2.0) if (int(g.e_bk[e]) == 0 or int(g.e_f[e]) == 0) else float(g.e_med[e]) / 2.0
	var lane := clampi(floori((off - base) / lw), 0, n - 1)
	var centre := base + (lane + 0.5) * lw
	var err := off - centre                          # + : o'ngga og'gan
	if absf(err) > lw * 0.8:
		return 0.0
	# Godot: heading oshsa chapga buriladi. ang>0 => f chapda. Kerakli rul: o'ngga og'gan bo'lsa chapga (+).
	var want := clampf(err * 0.22 + ang * 1.6, -0.22, 0.22)
	return want

# ---------------- har kadr: datchiklar, ovoz, maslahatlar ----------------

func _physics_process(delta: float) -> void:
	if main == null or not main.booted or not main.running:
		return
	if main.mode != "car":
		if not trip.is_empty():
			_end_trip()
		rear_dist = -1.0
		front_dist = -1.0
		blind_l = false
		blind_r = false
		cruise = false
		return
	var car = main.car
	if trip.is_empty():
		_start_trip()
	_track_trip(delta)
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = 0.08
		_scan(car)
	# parkovka datchigi (16, 61): masofa qisqargan sari pip tezlashadi
	var dd := -1.0
	if rear_dist >= 0.0 and (car.v < -0.1 or (Input.is_action_pressed("brake") and absf(car.v) < 1.0)):
		dd = rear_dist
	elif front_dist >= 0.0 and car.v > 0.05 and car.v < 2.8:
		dd = front_dist
	if dd >= 0.0 and is_on("park") and dd < 2.2:
		_beep_t -= delta
		if _beep_t <= 0.0:
			_beeper.stream = _beep_wav
			_beeper.volume_db = linear_to_db(maxf(0.05, float(main.settings.data.get("sfx", 0.8)) * 0.5))
			_beeper.play()
			_beep_t = 0.05 if dd < 0.35 else lerpf(0.09, 0.6, clampf((dd - 0.35) / 1.85, 0.0, 1.0))
	else:
		_beep_t = 0.0
	# qatorni almashtirishda orqadan mashina (20)
	if is_on("blind"):
		var st: float = car.steer
		var side := 1 if st > 0.25 else (-1 if st < -0.25 else 0)
		if side != 0 and ((side > 0 and blind_l) or (side < 0 and blind_r)) and absf(car.v) > 6.0:
			if lane_side != side:
				lane_side = side
				_play(_warn_wav, 0.5)
		elif side == 0:
			lane_side = 0
	_hints(car)

## Nurlar bilan to'siqlarni o'lchaydi (har 80 ms), traffic ro'yxatidan ko'r nuqta va piyodalar.
func _scan(car) -> void:
	var space = car.get_world_3d().direct_space_state
	var L: float = float(car.spec["L"]) * 0.5
	var W: float = float(car.spec["W"]) * 0.5
	var f: Vector3 = car.forward()
	var lft := Vector3(f.z, 0, -f.x)
	var o: Vector3 = car.global_position + Vector3.UP * 0.6
	var ex := [car.get_rid()]
	var ray := func(from: Vector3, dir: Vector3, length: float) -> float:
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * length)
		q.exclude = ex
		var hit: Dictionary = space.intersect_ray(q)
		return -1.0 if hit.is_empty() else from.distance_to(hit["position"])
	# orqa: 3 nur
	rear_dist = -1.0
	if car.v < 1.0:
		for k in [-0.8, 0.0, 0.8]:
			var d: float = ray.call(o - f * L + lft * (W * k), -f, 2.5)
			if d >= 0.0 and (rear_dist < 0.0 or d < rear_dist):
				rear_dist = d
	if test_rear >= 0.0:
		rear_dist = test_rear
	# old: tezlikka qarab uzunroq
	var sp: float = absf(car.v)
	var flen := clampf(sp * 1.3 + 3.0, 3.0, 40.0)
	front_dist = -1.0
	for k in [-0.7, 0.0, 0.7]:
		var d2: float = ray.call(o + f * L + lft * (W * k), f.rotated(Vector3.UP, car.steer * 0.12), flen)
		if d2 >= 0.0 and (front_dist < 0.0 or d2 < front_dist):
			front_dist = d2
	front_warn = front_dist >= 0.0 and sp > 4.0 and front_dist / maxf(sp, 0.1) < 1.6
	# piyoda oldinda (21, 80): yo'l ustida, 2 soniyada yetib boriladigan masofada
	ped_warn = false
	if main.peds != null and sp > 3.0:
		var p0: Vector3 = car.global_position
		for pd in main.peds.peds:
			var pp: Vector3 = main.peds.ped_pos(pd)
			var rel := pp - p0
			var ahead := rel.dot(f)
			if ahead < L or ahead > sp * 2.0 + L:
				continue
			if absf(rel.dot(lft)) < W + 0.6:
				ped_warn = true
				if front_dist < 0.0 or ahead - L < front_dist:
					front_dist = ahead - L
				break
	# ko'r nuqta (19, 79): orqa yonidagi mashinalar
	blind_l = false
	blind_r = false
	if main.traffic != null and main.traffic.get("cars") != null and sp > 3.0:
		var p1: Vector3 = car.global_position
		for c in main.traffic.cars:
			var cp: Vector3 = (c["node"] as Node3D).position
			var rel2 := cp - p1
			if rel2.length_squared() > 400.0:
				continue
			var along := rel2.dot(f)
			var lat := rel2.dot(lft)
			if along < -9.0 or along > L * 0.4:
				continue
			if absf(lat) < 1.6 or absf(lat) > 5.0:
				continue
			if lat > 0.0:
				blind_l = true
			else:
				blind_r = true
	if not is_on("blind"):
		blind_l = false
		blind_r = false

## Birinchi marta maslahatlar (26) va Yo'ldosh (36-41).
func _hints(car) -> void:
	if not is_on("tips"):
		return
	var k := func(a: String) -> String: return main.settings.key_name(a)
	if absf(car.v) > 9.0:
		_tip_once("hb", "%s · %s" % [k.call("handbrake"), Lang.t("Qo'l tormozi: burilishda drift")])
	if absf(car.v) > 14.0:
		_tip_once("cruise", "%s · %s" % [k.call("cruise"), Lang.t("Kruiz-kontrol: tezlikni ushlab turadi")])
	if car.dyn.manual:
		_tip_once("gears", "%s / %s · %s" % [k.call("gear_down"), k.call("gear_up"), Lang.t("Uzatmani pasaytirish / oshirish")])
	if car.v < -0.5:
		_tip_once("reverse", Lang.t("Orqaga yurganda datchik pip-pip qiladi"))
	if not is_on("yoldosh"):
		return
	var fuel: float = main.cur_fuel() / maxf(1.0, float(car.spec["tank"]))
	if fuel < 0.15 and not car.spec.get("rent", false):
		if _say_once("fuel", Lang.t("Yoqilg'i kam qoldi. Eng yaqin zapravkani belgiladim.")):
			_route_to_fuel()
	if main.state.flat:
		_say_once("flat", Lang.t("Shina teshildi. Vulkanizatsiyaga boring."))
	if main.cur_health() < 35.0:
		_say_once("dmg", Lang.t("Mashina qattiq shikastlangan. Avtoservisga boring."))
	if float(main.state.energy) < 20.0:
		_say_once("tired", Lang.t("Charchadingiz. Choyxonada dam oling."))

func _tip_once(id: String, text: String) -> void:
	if _tips_done.has(id):
		return
	_tips_done[id] = true
	main.settings.data["tips_done"] = _tips_done
	main.settings.save_cfg()
	if main.get("drive_hud") != null:
		main.drive_hud.tip(text)

## Yo'ldosh: qisqa maslahat (shu safarda bir marta). true = birinchi marta aytildi.
func _say_once(id: String, text: String) -> bool:
	if _said.has(id):
		return false
	_said[id] = true
	say(text)
	return true

func say(text: String) -> void:
	if not is_on("yoldosh"):
		return
	_play(_chime_wav, 0.45)
	if main.get("drive_hud") != null:
		main.drive_hud.yoldosh(text)

func _route_to_fuel() -> void:
	if main.target != null:
		return     # missiya yo'lini buzmaymiz
	var pp: Vector3 = main.player_pos()
	var best := Vector2.ZERO
	var bd := INF
	for pz in main.city.poi_list() if main.city.has_method("poi_list") else []:
		if String(pz["id"]) in ["fuel", "gas"]:
			var q: Vector2 = pz["pos"]
			var d := q.distance_to(Vector2(pp.x, pp.z))
			if d < bd:
				bd = d
				best = q
	if bd < INF:
		main.set_waypoint(best)

func _play(w: AudioStreamWAV, vol: float) -> void:
	_chime.stream = w
	_chime.volume_db = linear_to_db(maxf(0.02, float(main.settings.data.get("sfx", 0.8)) * vol))
	_chime.play()

func _hud_note(_k: String) -> void:
	pass

# ---------------- kruiz va uzatma tugmalari ----------------

func _unhandled_input(e: InputEvent) -> void:
	if main == null or not main.running or main.mode != "car" or main.ui_open():
		return
	if e.is_action_pressed("cruise"):
		if cruise:
			cruise = false
		elif absf(main.car.v) > 5.5:
			cruise = true
			cruise_v = main.car.v
			_tip_once("cruise", "")
	elif e.is_action_pressed("limiter"):
		limiter = not limiter
		if limiter:
			var lim: int = main.hud.get("_limit") if main.hud.get("_limit") != null else 70
			limit_v = float(lim) / 3.6
	elif e.is_action_pressed("gear_up"):
		main.car.dyn.shift(1)
	elif e.is_action_pressed("gear_down"):
		main.car.dyn.shift(-1)

# ---------------- safar bahosi (55, 72) ----------------

func _start_trip() -> void:
	_said.clear()
	trip = {"t": 0.0, "dist": 0.0, "hits": 0, "fines0": int(main.state.stats.get("fines", 0)), "over": 0.0, "harsh": 0.0, "max": 0.0}

func _track_trip(dt: float) -> void:
	var car = main.car
	trip["t"] = float(trip["t"]) + dt
	trip["dist"] = float(trip["dist"]) + absf(car.v) * dt
	trip["max"] = maxf(float(trip["max"]), absf(car.v))
	if car.last_impact > 3.0:
		trip["hits"] = int(trip["hits"]) + 1
	var lim: float = float(main.hud.get("_limit") if main.hud.get("_limit") != null else 70) / 3.6
	if absf(car.v) > lim + 2.8:
		trip["over"] = float(trip["over"]) + dt
	if absf(car.dyn.ax) > 7.0 or car.dyn.slip_deg > 15.0:
		trip["harsh"] = float(trip["harsh"]) + dt

## Safar yakuni: 5 yulduz (silliqlik, qoida, xavfsizlik). Statistikaga yoziladi.
func _end_trip() -> void:
	var t: Dictionary = trip
	trip = {}
	if float(t["dist"]) < 300.0:
		return
	var fines := int(main.state.stats.get("fines", 0)) - int(t["fines0"])
	var score := 5.0
	score -= minf(2.0, float(t["hits"]) * 0.7)
	score -= minf(1.5, float(fines) * 0.75)
	score -= minf(1.0, float(t["over"]) / maxf(1.0, float(t["t"])) * 4.0)
	score -= minf(1.0, float(t["harsh"]) / maxf(1.0, float(t["t"])) * 6.0)
	var stars := clampi(int(round(score)), 1, 5)
	var ds: Dictionary = main.state.stats.get("drive", {})
	ds["km"] = float(ds.get("km", 0.0)) + float(t["dist"]) / 1000.0
	ds["trips"] = int(ds.get("trips", 0)) + 1
	ds["stars"] = int(ds.get("stars", 0)) + stars
	ds["hits"] = int(ds.get("hits", 0)) + int(t["hits"])
	if stars == 5:
		ds["clean"] = int(ds.get("clean", 0)) + 1
	main.state.stats["drive"] = ds
	if main.get("drive_hud") != null:
		main.drive_hud.trip_card(stars, float(t["dist"]) / 1000.0, float(t["dist"]) / maxf(1.0, float(t["t"])) * 3.6, int(t["hits"]), fines)

# ---------------- ovozlar (kod bilan sintez) ----------------

static func _tone(freq: float, dur: float, amp: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var env := minf(1.0, t / 0.004) * minf(1.0, (dur - t) / 0.012)
		var s := sin(TAU * freq * t) * 0.8 + sin(TAU * freq * 2.0 * t) * 0.12
		data.encode_s16(i * 2, int(clampf(s * env * amp, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w

## Yumshoq ikki notali qo'ng'iroqcha (Yo'ldosh).
static func _chime_tone() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.55
	var n := int(dur * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / rate
		var s := 0.0
		for nt in [[0.0, 880.0], [0.14, 1318.5]]:
			var tt: float = t - float(nt[0])
			if tt > 0.0:
				s += sin(TAU * float(nt[1]) * tt) * exp(-tt * 7.0) * minf(1.0, tt / 0.005)
		data.encode_s16(i * 2, int(clampf(s * 0.35, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w
