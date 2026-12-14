extends Node
const SpikeLog = preload("res://scripts/spike_log.gd")
## Ishlar va missiyalar: taksi, yetkazib berish, Damoq yo'nalishi, tez yordam, to'y korteji,
## avtomaktab imtihoni.

var PLACES := [
	["Amir Temur xiyoboni", Vector2(0, -72)],
	["\"O'zbekiston\" mehmonxonasi", Vector2(-140, -90)],
	["Mustaqillik maydoni", Vector2(140, -140)],
	["Toshkent Siti", Vector2(300, 5)],
	["Chorsu bozori", Vector2(360, 305)],
	["TV minorasi", Vector2(120, 345)],
	["Yunusobod", Vector2(-360, 245)],
	["Chilonzor", Vector2(360, -245)],
	["Mirobod", Vector2(-360, -245)],
	["Shayxontohur", Vector2(120, 235)],
	["Paxtakor", Vector2(240, 60)],
	["Kosmonavtlar", Vector2(-240, -60)],
]

var main
var kind := ""            # "" = ish yo'q
var stages: Array = []    # {pos: Vector2, text, name, stop, wait}
var cur := 0
var timer := -1.0
var pay := 0
var hits := 0
var _wait := 0.0
var _start_t := 0.0
var drift_pts := 0.0
var last_kind := ""        # qayta urinish uchun (193)
var fire: GPUParticles3D = null

## Ish jadvali (86): har ishning ish vaqti [boshlanish, tugash] soatda (tugash < boshlanish = tunda).
const HOURS := {"taxi": [0, 24], "delivery": [8, 21], "damoq": [6, 22], "truck": [7, 19], "fire": [0, 24], "ambulance": [0, 24],
	"patrol": [7, 23], "journalist": [9, 19], "wedding": [12, 21], "race": [21, 4], "drift": [20, 5]}
## Smenalar: nomi, boshlanish, tugash.
const SHIFTS := [["Ertalab", 7, 13], ["Kunduzi", 13, 19], ["Kechqurun", 19, 1]]
const SHIFT_BONUS := 0.2

static func in_hours(h: float, h0: float, h1: float) -> bool:
	if h1 >= 24.0 or h1 == h0:
		return h >= h0 or h1 >= 24.0
	if h1 > h0:
		return h >= h0 and h < h1
	return h >= h0 or h < h1

func open_now(k: String) -> bool:
	if not HOURS.has(k):
		return true
	var hr: Array = HOURS[k]
	return in_hours(float(main.state.hour), float(hr[0]), float(hr[1]))

func hours_text(k: String) -> String:
	if not HOURS.has(k):
		return ""
	var hr: Array = HOURS[k]
	if int(hr[1]) - int(hr[0]) >= 24:
		return "24/7"
	return "%02d:00–%02d:00" % [int(hr[0]), int(hr[1]) % 24]

## Smena belgilash: job = ish turi, si = SHIFTS indeksi. Bo'sh job = jadvalni bekor qilish.
func set_shift(job: String, si: int) -> void:
	var st = main.state
	if job == "":
		st.shift = {}
		return
	var sh: Array = SHIFTS[clampi(si, 0, SHIFTS.size() - 1)]
	var keep: int = int(st.shift.get("days", 0)) if String(st.shift.get("job", "")) == job else 0
	st.shift = {"job": job, "si": si, "h0": int(sh[1]), "h1": int(sh[2]), "days": keep, "done_day": -1, "warn_day": -1}

func in_shift() -> bool:
	var sh: Dictionary = main.state.shift
	return not sh.is_empty() and in_hours(float(main.state.hour), float(sh["h0"]), float(sh["h1"]))

## Smena boshlanganda telefonga eslatma (bir kunda bir marta).
func _shift_tick() -> void:
	var st = main.state
	var sh: Dictionary = st.shift
	if sh.is_empty() or int(sh.get("warn_day", -1)) == int(st.day) or int(sh.get("done_day", -1)) == int(st.day):
		return
	if in_shift():
		sh["warn_day"] = int(st.day)
		st.message("Ish jadvali", "%s smenangiz boshlandi (%02d:00–%02d:00): %s. Smenada bajarsangiz +20%%." % [String(SHIFTS[int(sh.get("si", 0))][0]), int(sh["h0"]), int(sh["h1"]) % 24, _title(String(sh["job"]))])

## Faqat Shayxontohur: eski nom -> tuman ichidagi haqiqiy joy (nomi, kenglik, uzunlik). Missiyalar eski nom bilan
## so'raydi (ALIAS), ekranda yangi nom chiqadi.
const SHX_PLACES := {"Amir Temur xiyoboni": ["Shayx Xovendi at-Tahur maqbarasi", 41.32288, 69.25897],
	"\"O'zbekiston\" mehmonxonasi": ["Ko'kaldosh madrasasi", 41.32335, 69.23628],
	"Mustaqillik maydoni": ["Hazrati Imom majmuasi", 41.33747, 69.24121],
	"Toshkent Siti": ["Taxtapul darvozasi", 41.33824, 69.25758],
	"Chorsu bozori": ["Chorsu bozori", 41.32650, 69.23430],
	"TV minorasi": ["Yunusxon maqbarasi", 41.32309, 69.25739]}
var ALIAS := {}

func setup(m) -> void:
	main = m
	if main.real_map:
		var shx: bool = bool(main.city.get("shx_only"))
		var labels := []
		if shx:
			var pr: Rect2 = main.city.play_rect.grow(-150.0)
			for l in main.city.labels:
				if pr.has_point(l[1]) and String(l[0]) != "":
					labels.append(l)
			labels.sort_custom(func(a, b): return String(a[0]) < String(b[0]))
		var out := []
		var li := 0
		for pl in PLACES:
			var nm: String = pl[0]
			var pos: Vector2 = main.real_xy(pl[1])
			if shx and SHX_PLACES.has(nm):
				var e: Array = SHX_PLACES[nm]
				pos = main.city._ll(float(e[1]), float(e[2]))
				ALIAS[nm] = String(e[0])
				nm = String(e[0])
			elif shx and li < labels.size():
				# tuman nomlari o'rniga Shayxontohur mahallalari
				var lb: Array = labels[(li * 7) % labels.size()]
				li += 1
				pos = lb[1]
				ALIAS[nm] = String(lb[0])
				nm = String(lb[0])
			out.append([nm, main.on_road(pos)])
		PLACES = out

func active() -> bool:
	return kind != ""

func _rand_place(exclude := Vector2(9999, 9999), min_d := 0.0) -> Array:
	for i in 50:
		var p: Array = PLACES[randi() % PLACES.size()]
		if p[1].distance_to(exclude) > maxf(min_d, 20.0):
			return p
	return PLACES[0]

func start(k: String) -> void:
	if k != "school" and not main.state.sim:
		main.hud.toast("Buyurtmalar telefonga keladi: avval SIM karta oling", Color(1, 0.6, 0.3))
		return
	if main.state.car_locked and k != "school":
		main.hud.toast("Ish uchun mashina kerak: avval syujet bo'yicha Botir akadan kalit oling", Color(1, 0.6, 0.3))
		return
	if main.mode != "car" and k not in ["delivery"]:
		main.hud.toast("Avval mashinaga o'tiring", Color(1, 0.6, 0.3))
		return
	if not open_now(k):
		main.hud.toast("Hozir ish vaqti emas: %s" % hours_text(k), Color(1, 0.7, 0.35))
		return
	if k == "patrol" and not (main.state.licence and main.state.passport and int(main.state.rep) >= 0):
		main.hud.toast("Patrul uchun pasport, guvohnoma va yaxshi obro' kerak", Color(1, 0.6, 0.3))
		return
	stop(false)
	kind = k
	cur = 0
	hits = 0
	timer = -1.0
	stages.clear()
	var pp := Vector2(main.player_pos().x, main.player_pos().z)
	match k:
		"taxi":
			var a := _rand_place(pp)
			var b := _rand_place(a[1], 250.0)
			stages = [{"pos": a[1], "name": a[0], "text": "Yo'lovchi kutmoqda: %s" % a[0], "stop": true, "wait": 1.5, "msg": "Yo'lovchi o'tirdi", "load": 75.0},
				{"pos": b[1], "name": b[0], "text": "Yo'lovchini %sga olib boring" % b[0], "stop": true, "wait": 1.0, "load": 0.0}]
			pay = int(12000 + a[1].distance_to(b[1]) * 70)
		"delivery":
			var post: Vector3 = main.city.poi_nodes["post"]
			var b2 := _rand_place(Vector2(post.x, post.z), 200.0)
			stages = [{"pos": Vector2(post.x, post.z), "name": "Pochta", "text": "Pochtadan posilkani oling", "stop": true, "wait": 2.0, "msg": "Posilka olindi. Vaqt boshlandi!"},
				{"pos": b2[1], "name": b2[0], "text": "Posilkani %sga yetkazing" % b2[0], "stop": true, "wait": 1.5, "timer": 40.0 + Vector2(post.x, post.z).distance_to(b2[1]) / 9.0}]
			pay = int(20000 + Vector2(post.x, post.z).distance_to(b2[1]) * 60)
		"damoq":
			main.set_temp_vehicle(3, "")
			var line: float = [-240.0, 240.0][randi() % 2]
			for a2 in [-360.0, -120.0, 120.0, 360.0]:
				stages.append({"pos": Vector2(a2, line + 9.0), "name": "Bekat", "text": "Damoq yo'nalishi: keyingi bekat", "stop": true, "wait": 3.0, "msg": "Yo'lovchilar tushdi va chiqdi"})
			pay = 60000
		"ambulance":
			main.set_temp_vehicle(3, "ambulance")
			var a3 := _rand_place(pp, 150.0)
			var hosp: Vector3 = main.city.poi_nodes["hospital"]
			stages = [{"pos": a3[1], "name": a3[0], "text": "Tez yordam: bemor %sda kutmoqda" % a3[0], "stop": true, "wait": 3.0, "timer": 90.0, "msg": "Bemor mashinada. Kasalxonaga!"},
				{"pos": Vector2(hosp.x, hosp.z), "name": "Kasalxona", "text": "Bemorni kasalxonaga yetkazing", "stop": true, "wait": 2.0, "timer": 90.0}]
			pay = 150000
			main.radio.siren(true)
		"wedding":
			main.set_temp_vehicle(main.state.car, "wedding")
			var route := [_rand_place(pp, 100.0)]
			route.append(_rand_place(route[0][1], 150.0))
			route.append(PLACES[0])
			for r in route:
				stages.append({"pos": r[1], "name": r[0], "text": "To'y korteji: %sga ehtiyotkorlik bilan" % r[0], "stop": true, "wait": 2.0})
			pay = 400000
		"race":
			# ko'cha poygasi (77): kechasi Siti atrofida, nazorat nuqtalari, vaqtga
			for p in [Vector2(240, 120), Vector2(240, 360), Vector2(480, 360), Vector2(480, 0), Vector2(240, -120), Vector2(240, 0)]:
				stages.append({"pos": main.on_road(main.real_xy(p + Vector2(-5, 5))), "name": "Nazorat", "text": "Poyga: keyingi nazorat nuqtasi!", "stop": false, "wait": 0.0})
			timer = 95.0
			pay = 350000
		"drift":
			# drift musobaqasi (78): 60 soniyada qo'l tormozi bilan burilib ochko yig'ing
			drift_pts = 0.0
			stages = [{"pos": Vector2(9999, 9999), "name": "Drift", "text": "Drift: Space + burilish, ochko yig'ing", "stop": false, "wait": 0.0}]
			timer = 60.0
			pay = 0
		"fire":
			# o't o'chiruvchi (262)
			main.set_temp_vehicle(3, "")
			var fp := _rand_place(pp, 120.0)
			stages = [{"pos": fp[1], "name": fp[0], "text": "Yong'in: %s! Tez yeting" % fp[0], "stop": true, "wait": 8.0, "timer": 80.0, "msg": "Yong'in o'chirildi!", "fire": true}]
			pay = 250000
			_fire_at(fp[1])
			main.radio.siren(true)
		"truck":
			# yuk tashish (236): Chorsudan chekka hududlarga
			main.set_temp_vehicle(3, "")
			var dst: Vector2 = main.on_road(main.real_xy([Vector2(-470, 470), Vector2(470, -470), Vector2(-470, -300), Vector2(470, 300)][randi() % 4]))
			stages = [{"pos": main.on_road(main.real_xy(Vector2(360, 305))), "name": "Chorsu bozori", "text": "Yuk: Chorsu bozoridan mahsulot oling", "stop": true, "wait": 4.0, "msg": "Yuk ortildi. Ehtiyot haydang!", "load": 600.0},
				{"pos": dst, "name": "Ombor", "text": "Yukni omborga yetkazing (urilsangiz pul kamayadi)", "stop": true, "wait": 3.0, "load": 0.0}]
			pay = 220000
		"patrol":
			# militsiya patruli (85, 23): faqat guvohnoma va pasport bilan
			main.set_temp_vehicle(0, "police")
			for i in 4:
				var pt := _rand_place(pp, 80.0)
				stages.append({"pos": pt[1], "name": pt[0], "text": "Patrul: %s hududini tekshiring" % pt[0], "stop": true, "wait": 3.0, "msg": "Hudud tinch"})
			pay = 180000
		"journalist":
			# jurnalist (266): voqea joyidan surat
			var jp := _rand_place(pp, 100.0)
			stages = [{"pos": jp[1], "name": jp[0], "text": "Tahririyat: %sdan surat oling (to'xtab kuting)" % jp[0], "stop": true, "wait": 4.0, "msg": "📷 Surat olindi!"},
				{"pos": main.on_road(main.real_xy(Vector2(-200, -35))), "name": "Tahririyat", "text": "Suratni tahririyatga olib boring", "stop": true, "wait": 2.0}]
			pay = 90000
		"school":
			for p in [Vector2(-360, 245), Vector2(-475, 300), Vector2(-475, 455), Vector2(-300, 475), Vector2(-245, 360), Vector2(-300, 260)]:
				stages.append({"pos": main.on_road(main.real_xy(p)), "name": "Nazorat nuqtasi", "text": "Imtihon: nazorat nuqtasiga boring (urilmang, qizil chiroqdan o'tmang)", "stop": false, "wait": 0.0})
			timer = 170.0
			pay = 0
	_start_t = Time.get_ticks_msec() / 1000.0
	_enter_stage()
	main.hud.toast(_title(k) + " boshlandi", Color(0.4, 1, 0.5))

## Syujet missiyasi uchun tayyor bosqichlar (story.gd).
func start_custom(k: String, st: Array, p: int, t := -1.0) -> void:
	stop(false)
	kind = k
	cur = 0
	hits = 0
	stages = st
	pay = p
	timer = t
	_start_t = Time.get_ticks_msec() / 1000.0
	_enter_stage()
	main.hud.toast("Missiya boshlandi", Color(0.95, 0.75, 0.2))

func _title(k: String) -> String:
	return {"taxi": "Taksi", "delivery": "Yetkazib berish", "damoq": "Damoq yo'nalishi", "ambulance": "Tez yordam", "wedding": "To'y korteji", "school": "Avtomaktab imtihoni",
		"race": "Ko'cha poygasi", "drift": "Drift musobaqasi", "fire": "O't o'chiruvchi", "truck": "Yuk tashish", "patrol": "Militsiya patruli", "journalist": "Jurnalist", "heist": "Katta ish"}.get(k, k)

func _fire_at(p: Vector2) -> void:
	fire = GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(3, 0.5, 3)
	pm.gravity = Vector3(0, 4, 0)
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 3.0
	pm.scale_min = 0.6
	pm.scale_max = 1.6
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 0.8, 0.3, 1))
	grad.set_color(1, Color(0.25, 0.22, 0.2, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	fire.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(1.2, 1.2)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	q.material = m
	fire.draw_pass_1 = q
	fire.amount = 160
	fire.lifetime = 2.2
	fire.position = Vector3(p.x + 12.0, 0.5, p.y + 12.0)
	main.add_child(fire)
	var ol := OmniLight3D.new()
	ol.light_color = Color(1, 0.55, 0.2)
	ol.light_energy = 4.0
	ol.omni_range = 16.0
	ol.position.y = 2.0
	fire.add_child(ol)

func drift_tick(delta: float) -> void:
	if kind != "drift" or main.mode != "car":
		return
	var c = main.car
	if Input.is_action_pressed("handbrake") and absf(c.v) > 8.0 and absf(c.steer) > 0.4:
		drift_pts += delta * absf(c.v) * absf(c.steer) * 10.0
	stages[0]["text"] = "Drift: %d ochko (Space + burilish)" % int(drift_pts)

func _enter_stage() -> void:
	var s: Dictionary = stages[cur]
	if s.has("timer"):
		timer = float(s["timer"])
	main.set_target(s["pos"], s["name"], Color(0.95, 0.75, 0.2) if cur > 0 else Color(0.2, 0.9, 0.4))
	_wait = 0.0

func task_text() -> String:
	if not active():
		return ""
	var s: Dictionary = stages[cur]
	var t: String = s["text"]
	if timer >= 0.0:
		t += "  Vaqt: %d s" % int(timer)
	return t

func on_hit(strength: float) -> void:
	if not active():
		return
	hits += 1
	if kind == "truck":
		pay = maxi(0, pay - int(strength * 3000))
		main.hud.toast("Yuk shikastlandi: -%d so'm" % int(strength * 3000), Color(1, 0.5, 0.4))
	if kind == "wedding":
		pay = maxi(0, pay - int(strength * 4000))
		main.hud.toast("Ehtiyot bo'ling! Mehmonlar norozi: -%d so'm" % int(strength * 4000), Color(1, 0.5, 0.4))
	if kind == "school":
		fail("Imtihon: mashina urildi")

func on_red_light() -> void:
	if kind == "school":
		fail("Imtihon: qizil chiroqdan o'tdingiz")

func fail(reason: String) -> void:
	main.hud.toast(reason + ". Ish bajarilmadi", Color(1, 0.4, 0.35))
	stop(true)

func stop(restore := true) -> void:
	if main.car != null:
		main.car.dyn.load_kg = 0.0
	if kind in ["damoq", "ambulance", "wedding", "fire", "truck", "patrol"] and restore:
		main.restore_vehicle()
	if kind == "school":
		main.end_school_car()
	if kind == "ambulance":
		main.radio.siren(false)
	if kind == "fire" or kind == "race" or kind == "drift" or kind == "truck" or kind == "patrol":
		main.radio.siren(false)
	if fire:
		fire.queue_free()
		fire = null
	if kind == "drift" and drift_pts > 0.0:
		var r := int(drift_pts) * 100
		main.state.add_money(r, "Drift musobaqasi")
		main.hud.toast("Drift: %d ochko · +%s so'm" % [int(drift_pts), main.fmt(r)], Color(0.4, 1, 0.5))
		drift_pts = 0.0
	if kind != "":
		last_kind = kind
	kind = ""
	stages.clear()
	timer = -1.0
	main.clear_target()

func _process(delta: float) -> void:
	SpikeLog.begin("jobs:p")
	_sl_process(delta)
	SpikeLog.end()

var _sh_t := 0.0
func _sl_process(delta: float) -> void:
	if main == null or not main.running:
		return
	_sh_t -= delta
	if _sh_t <= 0.0:
		_sh_t = 2.0
		_shift_tick()
	if not active():
		return
	drift_tick(delta)
	if timer >= 0.0:
		timer -= delta
		if timer < 0.0:
			if kind == "drift":
				stop(true)
			else:
				fail("Vaqt tugadi")
			return
	var s: Dictionary = stages[cur]
	var pp: Vector3 = main.player_pos()
	var d := Vector2(pp.x, pp.z).distance_to(s["pos"])
	var radius := 9.0 if s["stop"] else 14.0
	if d > radius:
		_wait = 0.0
		return
	if s.get("foot", false) and main.mode == "car":
		main.hud.set_hint("Mashinadan tushing (F) va piyoda kiring")
		_wait = 0.0
		return
	if bool(s.get("lose", false)) and int(main.police.wanted) > 0:
		main.hud.set_hint("Avval militsiyadan qutuling")
		_wait = 0.0
		return
	if s["stop"] and absf(main.player_speed()) > 3.0:
		main.hud.set_hint("To'xtang")
		return
	_wait += delta
	if _wait < float(s["wait"]):
		main.hud.set_hint("Kuting... %.1f" % (float(s["wait"]) - _wait))
		return
	main.hud.set_hint("")
	if s.has("msg"):
		main.hud.toast(s["msg"])
	if s.has("load") and main.car != null:
		main.car.dyn.load_kg = float(s["load"])   # yo'lovchi / yuk og'irligi (1052)
	if int(s.get("wanted", 0)) > 0:
		main.police.violation("Katta o'g'irlik", int(s["wanted"]), 0, true)
	cur += 1
	if s.has("timer") and not stages.is_empty() and cur < stages.size() and not stages[cur].has("timer"):
		timer = -1.0
	if cur >= stages.size():
		_complete()
	else:
		_enter_stage()

func _complete() -> void:
	var k := kind
	if k == "story":
		stop(false)
		main.story.on_stages_done()
		return
	if k == "heist":
		stop(true)
		main.crime.heist_finish()
		main.save_game()
		return
	if k == "school":
		main.state.licence = true
		main.state.message("Avtomaktab", "Tabriklaymiz! Haydovchilik guvohnomasi berildi.")
		main.hud.toast("Imtihon topshirildi! Guvohnoma olindi", Color(0.4, 1, 0.5))
		stop(true)
		main.save_game()
		return
	var bonus := 0
	if k in ["delivery", "ambulance"] and timer > 0.0:
		bonus = int(timer) * 500
	var total: int = int(main.econ.wage(pay) * main.style.mood_k()) + bonus
	if k in ["delivery", "truck", "taxi"]:
		main.acts.add_xp("trade", 1.0)
		total = int(total * main.acts.trade_k())
	var sh: Dictionary = main.state.shift
	if not sh.is_empty() and String(sh["job"]) == k and in_shift():
		total = int(total * (1.0 + SHIFT_BONUS))
		if int(sh.get("done_day", -1)) != int(main.state.day):
			sh["done_day"] = int(main.state.day)
			sh["days"] = int(sh.get("days", 0)) + 1
			main.state.message("Ish jadvali", "Smena bajarildi (+20%%). Ketma-ket %d kun." % int(sh["days"]))
	main.econ.event(k)
	main.state.rep = int(main.state.rep) + 1
	main.state.add_money(total, _title(k))
	main.state.stats[k] = int(main.state.stats.get(k, 0)) + 1
	main.hud.toast("+%s so'm" % main.fmt(total), Color(0.4, 1, 0.5))
	stop(true)
	main.save_game()
	if k == "taxi":
		get_tree().create_timer(3.0).timeout.connect(func():
			if main.mode == "car" and not active():
				start("taxi"))
