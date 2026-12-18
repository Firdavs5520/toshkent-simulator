extends Node3D
const SpikeLog = preload("res://scripts/spike_log.gd")
## Piyodalar: trotuarlarda yuradi, to'xtab telefonda gaplashadi, tanishlari bilan salomlashib
## suhbatlashadi, xarid sumkasi yoki quti ko'tarib yuradi, mashina tez o'tsa qo'rqadi yoki so'kinadi,
## signal chalinsa qaraydi; urib yuborilsa yiqilib, keyin turadi.

const Humanoid = preload("res://scripts/humanoid.gd")
const Workwear = preload("res://scripts/workwear.gd")
const WorldLife = preload("res://scripts/world_life.gd")

var city
var main
## {node, axis_x, line, side, along, dir, spd, dodge, st, t, pair, walk_anim, carry, cool}
var peds: Array = []
var _rng := RandomNumberGenerator.new()
var _pair_t := 0.0
var _umb_t := 1.0
var _raining := false

## To'xtab qiladigan ishlar: [animatsiya, qo'ldagi buyum]
const ACTS := [
	["M_Phone", "phone"], ["M_PhonePace", "phone"], ["M_Text", "phone"], ["M_Text2", "phone"],
	["M_Stretch", ""], ["M_LookAround", ""], ["M_Drink", "bottle"], ["M_Think", ""], ["M_Count", ""],
	["M_Stretch", ""], ["M_Pockets", ""], ["M_Bored", ""], ["M_IdleShift", ""], ["M_LookBehind", ""],
]
const GREETS := ["M_Greet", "M_Handshake", "M_Wave"]
## Turtib o'tsangiz (yo'l xaritasi 8): sekin tegsangiz muloyim, yugurib urilsangiz jahli chiqadi,
## qayta-qayta turtsangiz baqiradi va mahalla obro'si tushadi. Har odam necha marta turtilganini eslaydi.
const BUMP_SOFT := ["Ehtiyot bo'ling, uka.", "Voy... mayli, hechqisi yo'q.", "Qarab yuring-da, aka."]
const BUMP_ANGRY := ["Ha, ko'zingiz qayerda?!", "Uka, yo'l keng-ku, nima turtasiz?", "Shoshilyapsizmi? Men ham shoshilyapman!", "Odamga o'xshab yuring-da!"]
const BUMP_FURY := ["Yana turtdingiz! Militsiyani chaqiraman!", "Bas qiling! Uyat emasmi?", "Yana bir marta turtsangiz, o'zingizdan ko'ring!"]
const PedLife = preload("res://scripts/ped_life.gd")
const TALKS := ["M_Argue", "M_Agree", "M_Laugh", "M_Yes", "M_Shrug", "M_Thanks", "M_No", "M_Dismiss", "M_IdleShift"]

func setup(c, m, count: int) -> void:
	city = c
	main = m
	_rng.seed = 99
	for i in count:
		var p := {"axis_x": true, "line": 0.0, "side": 1.0 if _rng.randf() < 0.5 else -1.0,
			"along": 0.0, "dir": 1.0 if _rng.randf() < 0.5 else -1.0,
			"dodge": 0.0, "st": "walk", "t": _rng.randf_range(4.0, 30.0), "pair": -1, "carry": "", "cool": 0.0}
		_dress(p)
		_init_pos(p)
		peds.append(p)

## Odamga yangi ko'rinish (model, yosh, tezlik, qo'ldagi buyum, hayoti) beradi; eski modeli bo'lsa o'chadi.
func _dress(p: Dictionary) -> void:
	var lk: Array = Humanoid.random_look(_rng)
	var model := Humanoid.build(lk[0], lk[1], lk[2], lk[3], lk[4])
	add_child(model)
	if p.has("node"):
		model.transform = (p["node"] as Node3D).transform
		(p["node"] as Node3D).queue_free()
	p["node"] = model
	var old := int(lk[4]["age"]) == 2
	p["spd"] = _rng.randf_range(1.0, 1.6) * (0.75 if old else 1.0)
	p["age"] = int(lk[4]["age"])
	p["fem"] = bool(lk[4].get("female", false))
	p["kid"] = bool(lk[4].get("kid", false))
	p["kh"] = float(lk[4].get("height", 1.0))
	p["spd0"] = p["spd"]
	p["carry"] = ""
	p.erase("stale")
	new_life(p)
	# ba'zilar qo'lida nimadir ko'tarib yuradi
	var r := _rng.randf()
	if r < 0.12 and not old:
		p["carry"] = "bag"
		model.set_meta("walk", "M_BagWalk")
		model.set_meta("walk_k", 0.95)
	elif r < 0.16 and not old and not lk[4].get("female", false):
		p["carry"] = "box"
		model.set_meta("walk", "M_Carry")
		model.set_meta("walk_k", 0.9)
		p["spd"] = minf(p["spd"], 1.15)
	elif old and not lk[4].get("female", false) and r < 0.35:
		p["carry"] = "tasbeh"   # keksa otaxonlar qo'lida tasbeh (yurishi o'zgarmaydi)
	if p["carry"] != "":
		Humanoid.prop(model, p["carry"], true)

## Fasl almashdi: har odam keyingi safar ko'rinmas joyda qayta paydo bo'lganda yangi faslcha kiyinadi.
func reseason(s: String) -> void:
	Humanoid.season = s
	for p in peds:
		p["stale"] = true

## Yangi odam (9): ism, kasb, qayerlik, kayfiyat va hozirgi maqsadi.
func new_life(p: Dictionary) -> void:
	var life := PedLife.roll(_rng, int(p.get("age", 1)), bool(p.get("fem", false)))
	if p.get("kid", false):   # bola: kichigi (bo'yi past) bog'cha yoshida, kattasi maktab o'quvchisi
		var small := float(p.get("kh", 0.7)) < 0.67
		life["years"] = _rng.randi_range(4, 6) if small else _rng.randi_range(7, 15)
		var pupil := not small and school_time() and not _has_shorts(p.get("node"))
		life["job"] = "oquvchi" if pupil else "bola"   # forma faqat o'qish kuni va soatida
		life["job_n"] = "maktab o'quvchisi" if pupil else "bola"
		life["work"] = "maktab" if pupil else "uy"
	p["life"] = life
	p["name"] = life["name"]
	p["bumps"] = 0
	p.erase("hi")   # yangi odam: yana salomlashishi mumkin
	if p.has("node"):
		Workwear.dress(p["node"], String(life["job"]))   # farrosh, quruvchi, kuryer ish kiyimida
	_set_goal(p)

## O'qish vaqti: yakshanba emas, yozgi ta'til emas, 6:30-15:00 (maktabga yo'lda ham).
func school_time() -> bool:
	if main == null or main.state == null:
		return false
	var d := int(main.state.day)
	var h := float(main.state.hour)
	return (d + 5) % 7 != 6 and WorldLife.season_of(d) != "Yoz" and h >= 6.5 and h < 15.0

static func _has_shorts(model) -> bool:
	if model == null:
		return false
	for mi in (model as Node).find_children("*Shorts*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).visible:
			return true
	return false

func _set_goal(p: Dictionary) -> void:
	var life: Dictionary = p["life"]
	var h: float = float(main.state.hour) if main != null and main.state != null else 12.0
	life["goal"] = PedLife.goal(life, h, _rng)
	p["goal_t"] = _rng.randf_range(40.0, 90.0)
	p["spd"] = float(p.get("spd0", p["spd"])) * PedLife.speed_k(life)
	var bag_k := 0.5 if life["goal"] in ["bozor", "non"] else (0.3 if life["goal"] == "ish" else 0.0)   # ishga ketayotganda sumka
	if p["carry"] == "" and _rng.randf() < bag_k and p.has("node") and not p.get("kid", false):
		p["carry"] = "bag"
		var n: Node3D = p["node"]
		n.set_meta("walk", "M_BagWalk")
		n.set_meta("walk_k", 0.95)
		Humanoid.prop(n, "bag", true)

## Gaplashish (7, 9): yaqin turgan o'tkinchi.
func _talk_near(pp: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var bd := 1.9
	for p in peds:
		if not (p["st"] in ["walk", "act", "chat", "greet"]) or float(p["cool"]) > 0.0:
			continue
		var d := ped_pos(p).distance_to(pp)
		if d < bd:
			bd = d
			best = p
	return best

func prompt(pp: Vector3) -> String:
	if main.mode != "foot" or main.story.dialog_open:
		return ""
	var p := _talk_near(pp)
	if p.is_empty():
		return ""
	return "E: %s bilan gaplashish" % p["name"]

func interact() -> bool:
	if main.mode != "foot" or main.story.dialog_open:
		return false
	var pp: Vector3 = main.player_pos()
	var p := _talk_near(pp)
	if p.is_empty():
		return false
	var node: Node3D = p["node"]
	var cur := ped_pos(p)
	var life: Dictionary = p["life"]
	_break_pair(p)
	node.rotation.y = atan2(pp.x - cur.x, pp.z - cur.z)
	if int(p.get("bumps", 0)) >= 4:
		_go(p, "react", "M_Dismiss" if Humanoid.has_anim(node, "M_Dismiss") else "M_No", 2.0)
		p["cool"] = 6.0
		main.hud.overhear(String(p["name"]), "Siz bilan gaplashmayman, turtib yurgansiz!", 3.0)
		return true
	if life["mood"] == "shoshilgan" and _rng.randf() < 0.6:
		_go(p, "react", "M_Dismiss" if Humanoid.has_anim(node, "M_Dismiss") else "M_LookBehind", 1.4)
		p["cool"] = 8.0
		main.hud.overhear(String(p["name"]), "Kechirasiz, shoshib turibman!", 2.5)
		return true
	_go(p, "talk", "M_Talk1" if Humanoid.has_anim(node, "M_Talk1") else "M_IdleShift", 999.0)
	var tip: String = PedLife.tip(life, _rng)
	main.story.ask(PedLife.lines(life), "Xayr, yaxshi boring", "Shahar haqida so'rash", func(i: int):
		if i == 1:
			main.story.say([[p["name"], tip]], func(): _end_talk(p))
		else:
			_end_talk(p))
	if not p.get("met", false):
		p["met"] = true
		main.state.rep = int(main.state.rep) + (1 if _rng.randf() < 0.3 else 0)
	return true

func _end_talk(p: Dictionary) -> void:
	if p["st"] == "talk":
		_walk(p)
	p["cool"] = 20.0

## Boshlang'ich joy (eski to'r shahri). osm_peds.gd buni haqiqiy trotuarlar bilan almashtiradi.
func _init_pos(p: Dictionary) -> void:
	p["axis_x"] = _rng.randf() < 0.5
	p["line"] = city.GL[_rng.randi() % city.GL.size()]
	p["along"] = _rng.randf_range(-470, 470)

func ped_pos(p: Dictionary) -> Vector3:
	var off: float = p["line"] + p["side"] * (11.8 + p["dodge"] + float(p.get("pass", 0.0)))
	if p["axis_x"]:
		return Vector3(p["along"], 0, off)
	return Vector3(off, 0, p["along"])

func _face(p: Dictionary, d: float) -> float:
	return ((PI / 2.0 * d) if p["axis_x"] else (0.0 if d > 0.0 else PI))

## Yomg'ir (ANI 1205): bo'sh qo'lli odamlarning ko'pchiligi soyabon ochadi, tugasa yopadi.
func _rain_umbrellas(on: bool) -> void:
	if on == _raining:
		return
	_raining = on
	for p in peds:
		var n: Node3D = p["node"]
		if on and p["carry"] == "" and _rng.randf() < 0.7:
			p["carry"] = "umbrella"
			n.set_meta("umb_prev", [n.get_meta("walk", "Walk"), n.get_meta("walk_k", 1.0), n.get_meta("idle", "Idle")])
			n.set_meta("walk", "O_SoyabonWalk")
			n.set_meta("walk_k", 0.95)
			n.set_meta("idle", "O_SoyabonTur")
		elif not on and p["carry"] == "umbrella":
			p["carry"] = ""
			var pv: Array = n.get_meta("umb_prev")
			n.set_meta("walk", pv[0])
			n.set_meta("walk_k", pv[1])
			n.set_meta("idle", pv[2])
		else:
			continue
		if p["st"] == "walk":
			_walk(p)
			Humanoid.play(n, "Walk")

## Holatga o'tish (animatsiya va buyum bilan).
func _go(p: Dictionary, st: String, anim: String, t: float, prop := "") -> void:
	p["st"] = st
	p["t"] = t
	var node: Node3D = p["node"]
	Humanoid.play(node, anim)
	if prop != "":
		Humanoid.prop(node, prop, true)
	elif p["carry"] != "":
		Humanoid.prop(node, p["carry"], true)
	else:
		Humanoid.prop(node, "", false)

func _walk(p: Dictionary) -> void:
	p["st"] = "walk"
	p["t"] = _rng.randf_range(12.0, 40.0)
	p["pair"] = -1
	if p["carry"] != "":
		Humanoid.prop(p["node"], p["carry"], true)
	else:
		Humanoid.prop(p["node"], "", false)

## Piyodalar ko'rinadigan eng uzoq masofa (main._perf_guard kuchsiz kompyuterda kamaytiradi).
var max_vis := 115.0

func _physics_process(delta: float) -> void:
	SpikeLog.begin("pedestrians:ph")
	_sl_physics_process(delta)
	SpikeLog.end()

func _sl_physics_process(delta: float) -> void:
	if main == null or not main.running:
		return
	var pp: Vector3 = main.player_pos()
	var in_car: bool = main.mode == "car"
	var car_v: float = main.car_speed() if in_car else 0.0
	var horn: bool = in_car and main.radio != null and main.radio.horn_on
	_umb_t -= delta
	if _umb_t <= 0.0:
		_umb_t = 2.0
		_rain_umbrellas(main.weather != null and main.weather.weather == "Yomg'ir")
	_pair_t -= delta
	if _pair_t <= 0.0:
		_pair_t = 0.5
		_find_pairs(pp)
	var base_d := delta
	var fr := Engine.get_physics_frames()
	for i in peds.size():
		var p: Dictionary = peds[i]
		var node: Node3D = p["node"]
		var cur := ped_pos(p)
		var dist := cur.distance_to(pp)
		var near := dist < 90.0
		# uzoqdagilar (55 m dan narida) har 3-kadrda yangilanadi, o'tkazilgan vaqt yig'iladi
		delta = base_d + float(p.get("acc", 0.0))
		if dist > 55.0 and (i + fr) % (6 if dist > 110.0 else 3) != 0:
			p["acc"] = delta
			continue
		p["acc"] = 0.0
		p["cool"] = maxf(0.0, float(p["cool"]) - delta)
		# to'xtab turganlarni aylanib o'tish
		p["pass_t"] = float(p.get("pass_t", 0.0)) - delta
		p["pass"] = move_toward(float(p.get("pass", 0.0)), 1.0 if p["pass_t"] > 0.0 else 0.0, delta * 1.5)
		p["t"] = float(p["t"]) - delta
		p["goal_t"] = float(p.get("goal_t", 60.0)) - delta
		if p["goal_t"] <= 0.0 and p.has("life"):
			_set_goal(p)
		var st: String = p["st"]
		# urib yuborilgan: yiqilib yotadi, keyin o'rnidan turadi
		if st == "down":
			if p["t"] <= 0.0:
				_go(p, "getup", "M_GetUp" if Humanoid.has_anim(node, "M_GetUp") else "M_StandUp", maxf(1.5, Humanoid.anim_len(node, "M_GetUp")))
			continue
		if st == "getup":
			if p["t"] <= 0.0:
				_walk(p)
				Humanoid.play(node, "Walk")
			continue
		# mashina yaqinlashsa chetga qochish
		if in_car and dist < 6.0 and absf(car_v) > 2.0:
			p["dodge"] = minf(p["dodge"] + delta * 6.0, 2.8)
			if dist < 1.8 and absf(car_v) > 7.0:
				Humanoid.set_active(node, true)
				var fall := "M_KnockDown" if _rng.randf() < 0.6 else "M_SweepFall"
				_go(p, "down", fall, Humanoid.anim_len(node, fall) + _rng.randf_range(3.0, 6.0))
				_break_pair(p)
				main.on_ped_hit()
				continue
			# tez o'tib ketsa: qo'rqadi
			if absf(car_v) > 11.0 and p["cool"] <= 0.0 and st != "scared":
				_break_pair(p)
				# chekinish: mashinadan uzoq tomonga yon qadam (oldingi M_Scared cho'kkalash mashinaga o'tirgandek ko'rinardi)
				var d0 := float(p["dodge"])
				p["dodge"] = d0 + 0.5
				var outv := ped_pos(p) - cur
				p["dodge"] = d0
				var fwd := Vector3(sin(node.rotation.y), 0.0, cos(node.rotation.y))
				var right := Vector3(-fwd.z, 0.0, fwd.x)
				var an := "M_StrafeR" if outv.dot(right) > 0.0 else "M_StrafeL"
				_go(p, "scared", an if Humanoid.has_anim(node, an) else "M_LookBehind", 1.1)
				p["cool"] = 6.0
		else:
			p["dodge"] = maxf(p["dodge"] - delta * 1.5, 0.0)
		# piyoda turtib o'tish
		if not in_car and dist < 0.8 and p["cool"] <= 0.0 and st in ["walk", "act", "chat", "greet"]:
			_bumped(p, node, cur, pp)
			continue
		# signal: yaqindagilar o'girilib qaraydi yoki baqiradi
		if horn and dist < 16.0 and p["cool"] <= 0.0 and st in ["walk", "act"]:
			_go(p, "react", "M_Yell" if _rng.randf() < 0.4 else "M_LookBehind", 2.0)
			p["cool"] = 8.0
			node.rotation.y = atan2(pp.x - cur.x, pp.z - cur.z)
		# yonidan sekin o'tayotgan o'yinchiga salom (qoida 15): keksalar qo'l ko'ksida, bolalar qo'l silkitadi
		if not in_car and st == "walk" and dist < 3.2 and dist > 1.1 and p["cool"] <= 0.0 and not p.has("hi") and _greets(p, node, cur, pp):
			continue
		match st:
			"scared":
				if p["t"] <= 0.0:
					# xavf o'tdi: ba'zilar mushtini silkitib so'kinadi
					if _rng.randf() < 0.45:
						_go(p, "react", "M_Angry", 2.6)
						node.rotation.y = atan2(pp.x - cur.x, pp.z - cur.z)
					else:
						_walk(p)
			"react":
				if p["t"] <= 0.0:
					_walk(p)
			"act":
				if p["t"] <= 0.0:
					_walk(p)
			"greet":
				if p["t"] <= 0.0:
					_go(p, "chat", TALKS[_rng.randi() % TALKS.size()], _rng.randf_range(2.5, 5.0))
			"chat":
				if p["t"] <= 0.0:
					p["chat_left"] = float(p.get("chat_left", 10.0)) - 4.0
					if p["chat_left"] <= 0.0:
						_break_pair(p)
						_walk(p)
					else:
						_go(p, "chat", TALKS[_rng.randi() % TALKS.size()], _rng.randf_range(2.5, 5.0))
			"walk":
				# ishga/darsga shoshayotganlar yo'lda to'xtab qolmaydi
				if p["t"] <= 0.0 and p["carry"] != "box" and String(p.get("life", {}).get("goal", "")) in ["ish", "oqish", "buyurtma"]:
					p["t"] = _rng.randf_range(8.0, 16.0)
				elif p["t"] <= 0.0 and p["carry"] != "box":
					var a: Array = ACTS[_rng.randi() % ACTS.size()]
					_go(p, "act", a[0], _rng.randf_range(5.0, 12.0), a[1])
					st = "act"
		if p["st"] == "walk":
			_advance(p, delta, pp)
			node.rotation.y = _face(p, p["dir"])
		elif p["st"] in ["greet", "chat"] and int(p["pair"]) >= 0:
			var q: Dictionary = peds[int(p["pair"])]
			node.rotation.y = _face(p, signf(float(q["along"]) - float(p["along"])))
		node.position = ped_pos(p)
		var vis := dist < minf(max_vis, main.view_distance)
		node.visible = vis
		Humanoid.set_active(node, vis and near)
		if vis and near:
			Humanoid.anim_lod(node, dist > 40.0, delta)
		if vis and near and p["st"] == "walk":
			Humanoid.play(node, "Walk", p["spd"] / 1.3)

const HI_OLD_M := ["Assalomu alaykum, bolam.", "Vaalaykum... ha, assalomu alaykum, o'g'lim.", "Salomat bo'ling, bolam."]
const HI_OLD_F := ["Yaxshimisiz, bolam? Omon bo'ling.", "Assalomu alaykum, bolam.", "Salomat bo'ling, qizim-o'g'lim."]
const HI_MID := ["Assalomu alaykum!", "Yaxshimisiz, aka?", "Salom, ishlar yaxshimi?"]
const HI_KID := ["Salom!", "Assalomu alaykum, amaki!", "Salom, aka!"]
const HI_RU := ["Здравствуйте!", "Добрый день!"]

## Yo'lda yuzma-yuz kelgan odam o'yinchi bilan salomlashadi (har odam bir marta). true = salomlashdi.
func _greets(p: Dictionary, node: Node3D, cur: Vector3, pp: Vector3) -> bool:
	var to := Vector2(pp.x - cur.x, pp.z - cur.z).normalized()
	var fw := Vector2(sin(node.rotation.y), cos(node.rotation.y))
	if fw.dot(to) < 0.55:
		return false   # orqasi o'girilgan yoki yon tomonda: ko'rmaydi
	var spd := 0.0
	if main.foot != null and "velocity" in main.foot:
		var v: Vector3 = main.foot.velocity
		spd = Vector2(v.x, v.z).length()
	if spd > 3.0:
		return false   # yugurib o'tsa salomga vaqt yo'q
	p["hi"] = true
	var age := int(p.get("age", 1))
	var kid: bool = p.get("kid", false)
	var chance: float = 0.35 if kid else ([0.15, 0.25, 0.6][clampi(age, 0, 2)])
	if _rng.randf() > chance:
		return false
	var lines: Array = HI_KID if kid else (HI_OLD_F if p.get("fem", false) else HI_OLD_M) if age == 2 else HI_MID
	if String(p.get("life", {}).get("tongue", "uz")) == "ru":
		lines = HI_RU
	var an := "M_Wave" if kid else "O_SalomKeksa"
	if not Humanoid.has_anim(node, an):
		an = "M_Wave"
	_break_pair(p)
	Humanoid.set_active(node, true)
	_go(p, "react", an, 1.8 if an == "M_Wave" else 3.2)
	node.rotation.y = atan2(pp.x - cur.x, pp.z - cur.z)
	p["cool"] = 4.0
	if main.hud != null and main.hud.has_method("overhear"):
		main.hud.overhear(String(p.get("name", "O'tkinchi")), String(lines[_rng.randi() % lines.size()]), 2.6)
	return true

func _bumped(p: Dictionary, node: Node3D, cur: Vector3, pp: Vector3) -> void:
	var spd := 0.0
	if main.foot != null and "velocity" in main.foot:
		var v: Vector3 = main.foot.velocity
		spd = Vector2(v.x, v.z).length()
	if spd < 0.6:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(p.get("bump_t", -999.0)) > 40.0:
		p["bumps"] = 0
	p["bump_t"] = now
	p["bumps"] = int(p.get("bumps", 0)) + (2 if spd > 3.5 else 1)
	var n: int = p["bumps"]
	_break_pair(p)
	Humanoid.set_active(node, true)
	node.rotation.y = atan2(pp.x - cur.x, pp.z - cur.z)
	var line := ""
	if n <= 1:
		_go(p, "react", "M_LookBehind", 1.6)
		line = BUMP_SOFT[_rng.randi() % BUMP_SOFT.size()]
		p["cool"] = 2.5
	elif n <= 3:
		_go(p, "react", "M_Angry" if Humanoid.has_anim(node, "M_Angry") else "M_Argue", 2.6)
		line = BUMP_ANGRY[_rng.randi() % BUMP_ANGRY.size()]
		p["cool"] = 3.0
	else:
		_go(p, "react", "M_Yell" if Humanoid.has_anim(node, "M_Yell") else "M_Angry", 3.0)
		line = BUMP_FURY[_rng.randi() % BUMP_FURY.size()]
		p["cool"] = 4.0
		main.state.rep = int(main.state.rep) - 1
	if main.hud != null and main.hud.has_method("overhear"):
		main.hud.overhear(String(p.get("name", "O'tkinchi")), line, 3.0)

## Yurish qadami (eski to'r): chorrahaga yetganda orqaga buriladi.
func _advance(p: Dictionary, delta: float, _pp: Vector3) -> void:
	var nxt: float = p["along"] + p["dir"] * p["spd"] * delta
	for s in [-480.0, -240.0, 0.0, 240.0, 480.0]:
		if absf(nxt - s) < 15.0 and absf(p["along"] - s) >= 15.0:
			p["dir"] = -p["dir"]
			nxt = p["along"]
	if absf(nxt) > 470.0:
		p["dir"] = -p["dir"]
	p["along"] = nxt

## Bir-biriga qarab kelayotgan ikki piyoda ba'zan to'xtab salomlashadi va gaplashadi.
func _find_pairs(pp: Vector3) -> void:
	var cand: Array = []
	for i in peds.size():
		var p: Dictionary = peds[i]
		if p["st"] == "walk" and p["carry"] != "box" and ped_pos(p).distance_to(pp) < 70.0:
			cand.append(i)
	# yo'lida to'xtab turgan odam bo'lsa, yon tomondan aylanib o'tadi
	for a in cand:
		var p: Dictionary = peds[a]
		for i in peds.size():
			var q: Dictionary = peds[i]
			if i == a or q["st"] == "walk" or q["axis_x"] != p["axis_x"] or q["line"] != p["line"] or q["side"] != p["side"]:
				continue
			var d: float = (float(q["along"]) - float(p["along"])) * float(p["dir"])
			if d > -1.2 and d < 4.0:
				p["pass_t"] = 1.2
	for a in cand:
		var p: Dictionary = peds[a]
		if p["st"] != "walk":
			continue
		for b in cand:
			if b == a:
				continue
			var q: Dictionary = peds[b]
			if q["st"] != "walk" or q["axis_x"] != p["axis_x"] or q["line"] != p["line"] or q["side"] != p["side"]:
				continue
			var d: float = float(q["along"]) - float(p["along"])
			# bir-biriga qarab kelyapti va yaqin
			if absf(d) < 1.6 and signf(d) == signf(p["dir"]) and signf(-d) == signf(q["dir"]):
				if _rng.randf() < 0.55:
					var g: String = GREETS[_rng.randi() % GREETS.size()]
					var t := maxf(1.6, Humanoid.anim_len(p["node"], g))
					p["pair"] = b
					q["pair"] = a
					var left := _rng.randf_range(8.0, 18.0)
					p["chat_left"] = left
					q["chat_left"] = left
					_go(p, "greet", g, t)
					_go(q, "greet", g, t)
				break

func _break_pair(p: Dictionary) -> void:
	var o := int(p["pair"])
	if o >= 0 and o < peds.size():
		var q: Dictionary = peds[o]
		q["pair"] = -1
		if q["st"] in ["greet", "chat"]:
			_walk(q)
	p["pair"] = -1
