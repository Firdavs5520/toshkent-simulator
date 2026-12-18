extends Node
const SpikeLog = preload("res://scripts/spike_log.gd")
## Ovoz tizimi: fayl ovozlari (res://assets/audio/<tur>/*.ogg|wav), kanallar (bus),
## suhbat paytida musiqa va shahar ovozining pasayishi, masofaga qarab so'nish,
## bir xil ovoz zerikarli takrorlanmasligi uchun tasodifiy variant va balandlik.
## Fayl yo'q bo'lsa jim (radio.gd sintezi zaxira bo'lib qoladi).

const ROOT := "res://assets/audio/"
const BUSES := ["Music", "SFX", "Ambience", "UI", "Voice"]
## Shahar fon ovozlari: nom -> papka
const AMB := ["amb_city_day", "amb_city_night", "amb_rain", "amb_crowd", "amb_park", "amb_kids", "amb_tv", "amb_pigeons", "amb_yard", "amb_wind", "water_loop"]
## Joy ovozi (vauv 17-18): masjid maydonlari tinch va kaptarli, savdo markazi oldida olomon, kanal bo'yida suv.
const QUIET_LM := ["hazrati_imom", "kokaldosh", "minor", "juma", "barakxon", "islom_markazi"]
const BUSY_LM := ["sohil"]
const WATER_CELL := 40.0
## Tuman ovoz foni (yo'l xaritasi 131): eski shaharda kaptarlar va olomon, mahallalarda hovli ovozlari
## (gilam qoqish, usta bolg'asi) va qushlar, markazda shahar shovqini kuchliroq.
const OLD_KEYS := ["kaldosh", "hazrati imom", "taxtapul", "chorsu", "xovendi"]
const CENTER_KEYS := ["amir temur xiyoboni", "mustaqillik"]
const OLD_R := 1500.0
const CENTER_R := 1300.0
var _anchors := {}          # "old"/"center" -> Array[Vector2]

static var inst: Node = null

var main
var bank := {}                       # tur -> Array[AudioStream]
var _last := {}                      # tur -> oxirgi variant (ketma-ket bir xil chiqmasin)
var _pool: Array[AudioStreamPlayer] = []
var _pool3: Array[AudioStreamPlayer3D] = []
var _amb := {}                       # nom -> AudioStreamPlayer
var _amb_want := {}
var district_kind := ""                 # "old", "mahalla", "center" yoki "" (sinov va HUD uchun)                  # nom -> chiziqli balandlik 0..1
var _duck := 0.0                     # 0..1
var indoor := false                  # bino ichida: shahar ovozi uzoqdan, bo'g'iq
var _t := 0.0
var _step_d := 0.0
var _dog_t := 20.0                    # kechasi itlar bir-biriga javob qaytaradi (shahar detali 44)

func setup(m) -> void:
	main = m
	inst = self
	_buses()
	_scan()
	for i in 12:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	for i in 16:
		var p3 := AudioStreamPlayer3D.new()
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3.unit_size = 6.0
		p3.max_distance = 140.0
		p3.panning_strength = 0.8
		p3.bus = "SFX"
		add_child(p3)
		_pool3.append(p3)
	for a in AMB:
		if bank.has(a):
			var ap := AudioStreamPlayer.new()
			ap.stream = (bank[a][0] as AudioStream).duplicate()
			if ap.stream is AudioStreamOggVorbis:
				(ap.stream as AudioStreamOggVorbis).loop = true
			ap.bus = "Ambience"
			ap.volume_db = -60.0
			add_child(ap)
			_amb[a] = ap
	print("SOUND bank: ", bank.size(), " turlar, ", _count(), " fayl")

func _count() -> int:
	var n := 0
	for k in bank:
		n += (bank[k] as Array).size()
	return n

## Kanallar: Master (cheklovchi bilan, ovoz "yorilmaydi"), Music, SFX, Ambience, UI, Voice.
func _buses() -> void:
	for b in BUSES:
		if AudioServer.get_bus_index(b) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, b)
			AudioServer.set_bus_send(i, "Master")
	var m := AudioServer.get_bus_index("Master")
	if AudioServer.get_bus_effect_count(m) == 0:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -1.0
		lim.pre_gain_db = 0.0
		AudioServer.add_bus_effect(m, lim)
	# shahar ovozi mashina ichida bo'g'iq eshitiladi (past o'tkazgich)
	var a := AudioServer.get_bus_index("Ambience")
	if AudioServer.get_bus_effect_count(a) == 0:
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 20000.0
		AudioServer.add_bus_effect(a, lp)
	# menyu ochilganda o'yin dunyosi "shisha ortidan" bo'g'iq eshitiladi
	for b in ["SFX", "Ambience", "Voice"]:
		var bi := AudioServer.get_bus_index(b)
		var has_muf := false
		for k in AudioServer.get_bus_effect_count(bi):
			if AudioServer.get_bus_effect(bi, k).resource_name == "muffle":
				has_muf = true
		if not has_muf:
			var mf := AudioEffectLowPassFilter.new()
			mf.resource_name = "muffle"
			mf.cutoff_hz = 20000.0
			AudioServer.add_bus_effect(bi, mf)

func _scan() -> void:
	for d in ResourceLoader.list_directory(ROOT):
		if not d.ends_with("/"):
			continue
		var cat := d.trim_suffix("/")
		var arr: Array = []
		for f in ResourceLoader.list_directory(ROOT + d):
			if f.ends_with(".ogg") or f.ends_with(".wav") or f.ends_with(".mp3"):
				var s = load(ROOT + d + f)
				if s is AudioStream:
					arr.append(s)
		if not arr.is_empty():
			bank[cat] = arr

func has(cat: String) -> bool:
	return bank.has(cat)

func _pick(cat: String) -> AudioStream:
	var arr: Array = bank[cat]
	if arr.size() == 1:
		return arr[0]
	var i := randi() % arr.size()
	if i == int(_last.get(cat, -1)):
		i = (i + 1) % arr.size()
	_last[cat] = i
	return arr[i]

func _free2() -> AudioStreamPlayer:
	for p in _pool:
		if not p.playing:
			return p
	return _pool[0]

## 2D ovoz (interfeys, o'yinchining o'zi). Fayl bo'lmasa false.
func play(cat: String, db := 0.0, bus := "SFX", pitch_var := 0.05) -> bool:
	if not bank.has(cat):
		return false
	var p := _free2()
	p.stream = _pick(cat)
	p.bus = bus
	p.volume_db = db + randf_range(-1.0, 1.0)
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.play()
	return true

## Interfeys ovozi (bosish, xabar, pul). Boshqa skriptlardan: Sound.ui("click").
static func ui(cat: String, db := -4.0) -> void:
	if inst:
		inst.play(cat, db, "UI", 0.02)

## Shahardagi ovoz (signal, eshik, to'qnashuv): masofa bilan so'nadi.
func at(cat: String, pos: Vector3, db := 0.0, unit := 6.0, max_d := 140.0, pitch_var := 0.06) -> bool:
	if not bank.has(cat):
		return false
	var best: AudioStreamPlayer3D = null
	for p in _pool3:
		if not p.playing:
			best = p
			break
	if best == null:
		best = _pool3[0]
	best.stream = _pick(cat)
	best.global_position = pos
	best.volume_db = db
	best.unit_size = unit
	best.max_distance = max_d
	best.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	best.play()
	return true

## Joyga bog'langan halqa ovoz (to'y karnay-surnayi, Navro'z qo'shig'i, stadion shovqini).
## Tugun yo'qolsa ovoz ham birga yo'qoladi. Fayl bo'lmasa null.
func loop_at(cat: String, parent: Node3D, db := 0.0, unit := 10.0, max_d := 180.0) -> AudioStreamPlayer3D:
	if not bank.has(cat) or parent == null:
		return null
	var p := AudioStreamPlayer3D.new()
	var s: AudioStream = (bank[cat][0] as AudioStream).duplicate()
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	p.stream = s
	p.bus = "Ambience"
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.unit_size = unit
	p.max_distance = max_d
	p.volume_db = db
	p.panning_strength = 0.8
	p.autoplay = true
	parent.add_child(p)
	return p

## Piyoda qadam: on_foot.gd har kadrda bosib o'tilgan masofani beradi.
func foot_dist(d: float, running: bool) -> void:
	_step_d += d
	var stride := 1.45 if running else 0.78
	if _step_d >= stride:
		_step_d = 0.0
		var cat := "step_run" if running and bank.has("step_run") else "step"
		if bank.has("step_snow") and _snowy():
			cat = "step_snow"   # qishda qor g'ichirlaydi (43)
		elif main != null and main.interiors != null and String(main.interiors.inside) != "":
			# ichkarida pol turi (97): uyda/choyxonada gilam va yog'och, boshqa joyda plitka
			var ins := String(main.interiors.inside)
			if ins in ["home", "choyxona", "osh", "kabob"] and bank.has("step_carpet"):
				cat = "step_carpet" if randf() < 0.5 else "step_wood"
			elif bank.has("step_concrete"):
				cat = "step_concrete"
		elif main != null and main.mode == "foot" and _grass_here() and bank.has("step_grass"):
			cat = "step_grass"
		play(cat, -9.0 if not running else -6.0, "SFX", 0.08)

func _process(d: float) -> void:
	SpikeLog.begin("sound:p")
	_sl_process(d)
	SpikeLog.end()

func _sl_process(d: float) -> void:
	if main == null:
		return
	# suhbat va sahnalarda musiqa va shahar ovozi pasayadi
	var talk: bool = (main.story != null and main.story.dialog_open) or (main.cinema != null and main.cinema.busy())
	_duck = move_toward(_duck, 1.0 if talk else 0.0, d * (3.0 if talk else 1.2))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), lerpf(0.0, -9.0, _duck))
	_muffle(d)
	_t -= d
	if _t > 0.0:
		_fade_amb(d)
		return
	_t = 0.5
	_amb_want.clear()
	if not main.in_game or not main.running:
		_fade_amb(d)
		return
	var night: float = clampf(float(main.nt), 0.0, 1.0)
	var rain := 0.0
	if main.weather and String(main.weather.weather) in ["Yomg'ir", "Momaqaldiroq"]:
		rain = 1.0
	_amb_want["amb_city_day"] = 0.55 * (1.0 - night)
	# yozda kechasi chigirtkalar, qishda yo'q (43)
	var winter: bool = main.world != null and main.world.season() == "Qish"
	_amb_want["amb_city_night"] = 0.5 * night * (0.15 if winter else 1.0)
	var h: float = float(main.state.hour)
	var foot: bool = main.mode == "foot"
	# faqat xarita rejimi: o'yinchi yo'q, eshitish nuqtasi = kamera (yerga yaqin bo'lsa "piyoda", baland uchsa ovoz susayadi)
	var alt_k := 1.0
	if main.map_only and main.cam != null:
		var cp: Vector3 = main.cam.global_position
		var alt: float = cp.y - Terrain.h(cp.x, cp.z)
		foot = alt < 6.0
		alt_k = clampf(1.0 - (alt - 10.0) / 160.0, 0.25, 1.0)
	# mahallada kunduzi bolalar ovozi (41), kechqurun derazalardan televizor va oshxona (42)
	_amb_want["amb_kids"] = (0.3 if foot and h > 9.0 and h < 19.5 and not winter else 0.0) * (1.0 - rain)
	_amb_want["amb_tv"] = 0.28 if foot and h > 19.0 and h < 23.5 else 0.0
	_dogs(night)
	_amb_want["amb_rain"] = 0.7 * rain
	# bozor: Chorsu yaqinida olomon
	var pp: Vector3 = main.cam.global_position if main.map_only and main.cam != null else main.player_pos()
	var crowd := 0.0
	if main.city.poi_nodes.has("bazaar"):
		var bz: Vector3 = main.city.poi_nodes["bazaar"]
		crowd = clampf(1.0 - pp.distance_to(bz) / 140.0, 0.0, 1.0)
	# tuman xarakteri: eski shahar (Chorsu, Ko'kaldosh, Hazrati Imom atrofi), markaz (Amir Temur xiyoboni), qolgani mahalla
	var day := (1.0 - night) * (1.0 - rain)
	var kind := _district_kind(Vector2(pp.x, pp.z))
	district_kind = kind
	if kind == "old":
		crowd = maxf(crowd, 0.35)
		_amb_want["amb_pigeons"] = (0.45 if foot else 0.15) * day * (0.5 if winter else 1.0)
	elif kind == "mahalla":
		_amb_want["amb_yard"] = (0.32 if foot and h > 8.0 and h < 19.0 else 0.0) * day * (0.4 if winter else 1.0)
	elif kind == "center":
		_amb_want["amb_city_day"] = 0.7 * (1.0 - night)
	_amb_want["amb_park"] = (0.22 if foot and h > 5.5 and h < 19.0 and not winter and kind != "center" else 0.0) * (1.0 - rain)
	_amb_want["amb_crowd"] = 0.6 * crowd * (1.0 - night * 0.7)
	_place_sound(Vector2(pp.x, pp.z), day, foot)
	# baland uchganda shamol (jim emas): 15 m dan boshlab, 160 m da to'liq
	var lalt: float = pp.y - Terrain.h(pp.x, pp.z)
	_amb_want["amb_wind"] = clampf((lalt - 15.0) / 145.0, 0.0, 1.0) * 0.55 + (0.15 * rain if lalt > 8.0 else 0.0)
	if alt_k < 1.0:
		for k in _amb_want.keys():
			if k != "amb_rain" and k != "amb_wind":
				_amb_want[k] = float(_amb_want[k]) * alt_k
	# mashina ichida shahar ovozi bo'g'iq va pastroq
	var in_car: bool = main.mode == "car"
	var a := AudioServer.get_bus_index("Ambience")
	var lp := AudioServer.get_bus_effect(a, 0) as AudioEffectLowPassFilter
	if lp:
		lp.cutoff_hz = 900.0 if indoor else (1400.0 if in_car else 20000.0)
	AudioServer.set_bus_volume_db(a, (-14.0 if indoor else (-5.0 if in_car else 0.0)) + lerpf(0.0, -8.0, _duck))
	_fade_amb(d)

var _water := {}           # katak -> Array[Vector2] (kanal o'qidagi nuqtalar, har ~8 m)
var _water_done := false

## Masjid maydoni, savdo markazi va kanal yaqinida ovozni o'zgartiradi (_amb_want ga yozadi).
func _place_sound(p: Vector2, day: float, foot: bool) -> void:
	var lm = main.city.get("landmarks") if main.city != null else null
	if lm != null:
		for key in lm.obbs:
			var o: Array = lm.obbs[key]
			var d: float = p.distance_to(Vector2(float(o[0]), float(o[1]))) - maxf(float(o[3]), float(o[4])) * 0.5
			if key in QUIET_LM and d < 70.0:
				var k := 1.0 - clampf(d / 70.0, 0.0, 1.0)
				_amb_want["amb_pigeons"] = maxf(float(_amb_want.get("amb_pigeons", 0.0)), 0.6 * k * day)
				_amb_want["amb_crowd"] = maxf(float(_amb_want.get("amb_crowd", 0.0)), 0.18 * k * day)
				_amb_want["amb_city_day"] = float(_amb_want.get("amb_city_day", 0.0)) * (1.0 - 0.5 * k)   # devor ortida tinch
			elif key in BUSY_LM and d < 90.0:
				var k2 := 1.0 - clampf(d / 90.0, 0.0, 1.0)
				_amb_want["amb_crowd"] = maxf(float(_amb_want.get("amb_crowd", 0.0)), 0.55 * k2 * (0.4 + 0.6 * day))
	var wd := _water_dist(p)
	_amb_want["water_loop"] = (0.5 if foot else 0.25) * (1.0 - clampf(wd / 35.0, 0.0, 1.0))

## Eng yaqin kanal o'qigacha masofa (m); kanal yo'q bo'lsa 1e9. Katak jadvali bir marta quriladi.
func _water_dist(p: Vector2) -> float:
	if not _water_done:
		_water_done = true
		var doc = main.city.get("doc") if main.city != null else null
		if doc is Dictionary and doc.has("lines"):
			for l in doc["lines"]:
				if not l.get("_canal", false):
					continue
				var pts: PackedVector2Array = l.get("_chain", main.city.P(l["pts"]))
				for i in range(pts.size() - 1):
					var a: Vector2 = pts[i]
					var b: Vector2 = pts[i + 1]
					var n := maxi(1, int(a.distance_to(b) / 8.0))
					for j in n + 1:
						var q := a.lerp(b, float(j) / n)
						var c := Vector2i(floori(q.x / WATER_CELL), floori(q.y / WATER_CELL))
						if not _water.has(c):
							_water[c] = []
						_water[c].append(q)
	if _water.is_empty():
		return 1e9
	var c0 := Vector2i(floori(p.x / WATER_CELL), floori(p.y / WATER_CELL))
	var best := 1e9
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			for q in _water.get(c0 + Vector2i(dx, dy), []):
				best = minf(best, p.distance_to(q))
	return best

## Joy turi: shahar yorliqlaridan topilgan langarlarga masofa bo'yicha.
func _district_kind(p: Vector2) -> String:
	if _anchors.is_empty() and main.city != null and "labels" in main.city:
		_anchors = {"old": [], "center": []}
		for l in main.city.labels:
			var nm := String(l[0]).to_lower()
			for k in OLD_KEYS:
				if nm.contains(k):
					_anchors["old"].append(l[1])
			for k in CENTER_KEYS:
				if nm.contains(k):
					_anchors["center"].append(l[1])
		if main.city.poi_nodes.has("bazaar"):
			var bz: Vector3 = main.city.poi_nodes["bazaar"]
			_anchors["old"].append(Vector2(bz.x, bz.z))
	if _anchors.is_empty():
		return ""
	for q in _anchors["old"]:
		if p.distance_to(q) < OLD_R:
			return "old"
	for q in _anchors["center"]:
		if p.distance_to(q) < CENTER_R:
			return "center"
	return "mahalla"

var _muf := 0.0

## O'yinchi bog'da yoki maysa ustida (yo'ldan uzoq) yuribdimi.
var _grass_t := 0.0
var _grass_v := false
func _grass_here() -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _grass_t < 1.0:
		return _grass_v
	_grass_t = now
	_grass_v = false
	if main.city != null and main.city.get("graph") != null and main.city.graph.has_method("nearest_road"):
		var pp: Vector3 = main.player_pos()
		var nr: Dictionary = main.city.graph.nearest_road(Vector2(pp.x, pp.z), 30.0)
		_grass_v = nr.is_empty() or float(nr["d2"]) > 22.0 * 22.0
	return _grass_v

func _snowy() -> bool:
	if main.weather and String(main.weather.weather) == "Qor":
		return true
	return main.world != null and main.world.season() == "Qish"

## Tunda uzoqda bir it hursa, boshqa tomondan ikkinchisi javob beradi.
func _dogs(night: float) -> void:
	_dog_t -= 0.5
	if night < 0.6 or _dog_t > 0.0 or not bank.has("dog_bark") or main.mode != "foot":
		return
	_dog_t = randf_range(18.0, 45.0)
	var pp: Vector3 = main.player_pos()
	var a := randf() * TAU
	var p1 := pp + Vector3(cos(a), 0.5, sin(a)) * randf_range(50.0, 110.0)
	at("dog_bark", p1, -2.0, 10.0, 220.0)
	var p2 := pp + Vector3(cos(a + 2.4), 0.5, sin(a + 2.4)) * randf_range(70.0, 140.0)
	get_tree().create_timer(randf_range(0.9, 1.8)).timeout.connect(func(): at("dog_bark", p2, -4.0, 10.0, 220.0))

## Menyu/pauza ochiq bo'lsa dunyo ovozlari past o'tkazgich bilan bo'g'iladi (0.25 s).
func _muffle(d: float) -> void:
	var want := 1.0 if (main.in_game and main.menus != null and main.menus.any_open()) else 0.0
	if is_equal_approx(_muf, want) and want == 0.0:
		return
	_muf = move_toward(_muf, want, d * 4.0)
	var cut := lerpf(20000.0, 650.0, sqrt(_muf))
	for b in ["SFX", "Ambience", "Voice"]:
		var bi := AudioServer.get_bus_index(b)
		for k in AudioServer.get_bus_effect_count(bi):
			var e := AudioServer.get_bus_effect(bi, k)
			if e.resource_name == "muffle":
				(e as AudioEffectLowPassFilter).cutoff_hz = cut

func _fade_amb(d: float) -> void:
	for k in _amb:
		var p: AudioStreamPlayer = _amb[k]
		var want: float = _amb_want.get(k, 0.0)
		var cur := db_to_linear(p.volume_db) if p.playing else 0.0
		cur = move_toward(cur, want, d * 0.25)
		if cur <= 0.002:
			if p.playing:
				p.stop()
			p.volume_db = -60.0
			continue
		if not p.playing:
			# har safar boshqa joydan boshlanadi: takror sezilmaydi
			p.play(randf() * maxf(0.0, p.stream.get_length() - 1.0))
		p.volume_db = linear_to_db(cur)
