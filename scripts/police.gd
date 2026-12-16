extends Node3D
const SpikeLog = preload("res://scripts/spike_log.gd")
## Militsiya (2026-12-16 qayta yozildi): qidiruv 0-5 yulduz, ko'rish (masofa + nur), oxirgi ko'rilgan
## joy va qidiruv doirasi, yulduzlar bittadan tushadi. 1 yulduz: patrul to'xtatadi, inspektor
## hujjat tekshiradi, protokol (jarima telefonga). 2+: quvish, yo'l to'sish, vertolyot (police_extra),
## to'xtab qolsangiz yoki H bilan taslim bo'lsangiz hibs. Pora mexanikasi yo'q (84).
## Tashqi API (boshqa fayllar ishlatadi): wanted, violation(), cool(), clear(), pursuers[{body}], extra,
## lost_t, searching, search_c, search_r.

const CarFactory = preload("res://scripts/car_factory.gd")
const Humanoid = preload("res://scripts/humanoid.gd")
const Uniforms = preload("res://scripts/uniforms.gd")
const CFG_PATH := "res://scripts/police.json"
const NAMES := ["Rustamov", "Karimov", "Yo'ldoshev", "Qodirov", "Nazarov", "Ergashev", "Sobirov", "Xolmatov"]
const RANKS := ["leytenant", "katta leytenant", "kapitan"]

var main
var cfg := {}
var wanted := 0
var lost_t := 0.0          # ko'rinmay o'tgan vaqt (prison.gd nolga tushiradi)
var caught_t := 0.0
var pursuers: Array = []   # {body, model, v, heading, stuck, path, repath, src, role, goal}
var extra                  # police_extra.gd: yo'l to'sish va vertolyot
var searching := false     # hech kim ko'rmayapti: minimapda qidiruv doirasi
var search_c := Vector3.ZERO
var search_r := 0.0
var offenses: Array = []   # [{kind, fine}] shu qidiruvda yig'ilgan
var stop := {}             # to'xtatish sahnasi: {st, t, officer, p, at, lines, li}
var arrest_s := {}         # hibs sahnasi: {officer, t, p}
var surrender := false
var _cool := {}
var _see_t := 0.0
var _say_t := 0.0
var _hint_t := 0.0
var _rng := RandomNumberGenerator.new()

func setup(m) -> void:
	main = m
	_rng.seed = 102
	var f := FileAccess.open(CFG_PATH, FileAccess.READ)
	if f != null:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			cfg = d
	extra = preload("res://scripts/police_extra.gd").new()
	add_child(extra)
	extra.setup(self, m)

func c(k: String, def):
	return cfg.get(k, def)

func cool(kind: String, t: float) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if _cool.get(kind, -999.0) > now:
		return false
	_cool[kind] = now + t
	return true

func fine_for(kind: String, fine: int) -> int:
	if fine > 0:
		return fine
	var t: Dictionary = c("fines", {})
	return int(t.get(kind, t.get("_default", 300000)))

## Qoidabuzarlik. seen = militsiya ko'rdimi (ko'rmasa: kamera jarimasi).
func violation(kind: String, level: int, fine: int, seen: bool) -> void:
	if not cool(kind, 15.0):
		return
	if not seen:
		main.pay_fine(fine, "Kamera: " + kind)
		return
	offenses.append({"kind": kind, "fine": fine_for(kind, fine)})
	_mark_seen()
	var old := wanted
	wanted = clampi(maxi(wanted, level), 0, 5)
	if not stop.is_empty() and wanted >= 2:
		_end_stop(false)
	if wanted > old and main.hud != null:
		var msg := "Militsiya: %s! To'xtang!" % kind if wanted >= 2 else "Militsiya: %s. Chetga chiqib to'xtang" % kind
		main.hud.toast(msg, Color(1, 0.35, 0.3))
	if wanted >= 2:
		main.radio.siren(true)

func _mark_seen() -> void:
	search_c = main.player_pos()
	lost_t = 0.0
	searching = false

func clear() -> void:
	wanted = 0
	caught_t = 0.0
	lost_t = 0.0
	searching = false
	surrender = false
	offenses.clear()
	_end_stop(true)
	if not arrest_s.is_empty():
		_free_officer(arrest_s)
		arrest_s = {}
	for p in pursuers:
		_despawn(p)
	pursuers.clear()
	main.radio.siren(false)
	if extra != null:
		extra.clear()

# ---------- mashinalar ----------

func _in_view(p: Vector3) -> bool:
	var cam: Camera3D = main.cam
	return cam != null and cam.is_position_in_frustum(p + Vector3(0, 1, 0)) and cam.global_position.distance_to(p) < 400.0

## Patrul mashinasini yollaydi (yo'lda yurgan militsiya), bo'lmasa ko'rinmaydigan joyda yangisini chiqaradi.
func _spawn_pursuer(role: String) -> void:
	var pp: Vector3 = main.player_pos()
	var best = null
	var bd: float = c("recruit_r", 450.0)
	if main.traffic != null and "cars" in main.traffic:
		for tc in main.traffic.cars:
			if tc.get("extra", "") != "police" or tc.get("pursuit", false):
				continue
			var d: float = (tc["node"] as Node3D).position.distance_to(pp)
			if d < bd:
				bd = d
				best = tc
	var body := CharacterBody3D.new()
	body.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var model: Node3D
	var heading := 0.0
	if best != null:
		best["pursuit"] = true
		best["siren_on"] = true
		var tn: Node3D = best["node"]
		model = best["model"]
		heading = tn.rotation.y
		body.position = tn.position
		tn.visible = false
		(best["cs"] as CollisionShape3D).set_deferred("disabled", true)
		add_child(body)
		model.reparent(body, false)
	else:
		var spec: Dictionary = CarFactory.SPECS[0].duplicate()
		model = CarFactory.build(spec, false, "police")
		body.add_child(model)
		add_child(body)
		body.position = _spawn_point(pp)
		heading = atan2(pp.x - body.position.x, pp.z - body.position.z)
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(1.8, 1.2, 4.3)
	cs.shape = b
	cs.position.y = 0.9
	body.add_child(cs)
	body.rotation.y = heading
	body.reset_physics_interpolation()
	pursuers.append({"body": body, "model": model, "v": 0.0, "heading": heading, "stuck": 0.0, "back": 0.0,
		"path": PackedVector2Array(), "repath": 0.0, "src": best, "role": role, "goal": Vector2.INF})

## Yo'l tuguni: o'yinchidan spawn_min dan uzoq va kamerada ko'rinmaydigan (orqada yoki yon ko'chada).
func _spawn_point(pp: Vector3) -> Vector3:
	var mn: float = c("spawn_min", 120.0)
	var fw: Vector3 = main.player_forward()
	for i in 16:
		var a: float = PI + _rng.randf_range(-1.4, 1.4) if i < 10 else _rng.randf() * TAU
		var dv := Vector3(fw.x, 0, fw.z).rotated(Vector3.UP, a) * _rng.randf_range(mn, mn + 90.0)
		var id: int = main.nav.nearest(Vector2(pp.x + dv.x, pp.z + dv.z))
		var np: Vector2 = main.nav.pos[id]
		var q := Vector3(np.x, 0, np.y)
		if q.distance_to(pp) >= mn * 0.8 and not _in_view(q):
			return q
	var bk := pp - fw * (mn + 40.0)
	var np2: Vector2 = main.nav.pos[main.nav.nearest(Vector2(bk.x, bk.z))]
	return Vector3(np2.x, 0, np2.y)

## Quvish tugadi: mashina sirenasiz ketadi, ko'rinmay qolganda yo'q bo'ladi yoki yo'l harakatiga qaytadi.
func _release(p: Dictionary) -> void:
	p["role"] = "leave"
	p["path"] = PackedVector2Array()
	var pp: Vector3 = main.player_pos()
	var body: Node3D = p["body"]
	var away := (body.position - pp)
	away.y = 0.0
	if away.length() < 1.0:
		away = Vector3(1, 0, 0)
	var g := body.position + away.normalized() * 260.0
	p["goal"] = Vector2(g.x, g.z)
	if p["src"] != null:
		p["src"]["siren_on"] = false

func _despawn(p: Dictionary) -> void:
	var body: Node3D = p["body"]
	var src = p["src"]
	if src != null and is_instance_valid(src["node"]):
		var model: Node3D = p["model"]
		model.reparent(src["node"], false)
		model.transform = Transform3D.IDENTITY
		(src["node"] as Node3D).visible = true
		(src["cs"] as CollisionShape3D).set_deferred("disabled", false)
		src["siren_on"] = false
		src["pursuit"] = false
		if main.traffic.has_method("_place"):
			main.traffic._place(src, false)
	body.queue_free()

func _drive(p: Dictionary, target: Vector3, top: float, delta: float) -> void:
	var body: CharacterBody3D = p["body"]
	var to := target - body.position
	to.y = 0.0
	var dist := to.length()
	var want: float = atan2(to.x, to.z) if dist > 0.5 else float(p["heading"])
	var diff := wrapf(want - float(p["heading"]), -PI, PI)
	# burilish: tezlikka bog'liq (velosiped modeli, rul 35 daraja, baza 2.6 m)
	var v: float = p["v"]
	var yaw_max := maxf(0.9, absf(v) * tan(0.6) / 2.6)
	if float(p["back"]) > 0.0:
		p["back"] = float(p["back"]) - delta
		v = move_toward(v, -4.0, 12.0 * delta)
		p["heading"] = float(p["heading"]) - signf(diff) * minf(absf(diff), yaw_max * delta)
	else:
		p["heading"] = float(p["heading"]) + clampf(diff, -yaw_max * delta, yaw_max * delta)
		# keskin burilishda sekinlashadi, nishonga yaqinda to'xtaydi
		var corner := lerpf(top, 7.0, clampf(absf(diff) / 1.4, 0.0, 1.0))
		var arrive := sqrt(maxf(0.0, dist - 3.0) * 2.0 * 7.0)
		var goal_v := minf(minf(top, corner), arrive)
		v = move_toward(v, goal_v, (7.0 if goal_v > v else 11.0) * delta)
	p["v"] = v
	var f := Vector3(sin(p["heading"]), 0, cos(p["heading"]))
	body.velocity = f * v
	body.move_and_slide()
	body.position.y = 0.0
	body.rotation.y = p["heading"]
	if absf(v) > 3.0 and body.get_real_velocity().length() < 1.5:
		p["stuck"] = float(p["stuck"]) + delta
		if float(p["stuck"]) > 1.2:
			p["stuck"] = 0.0
			p["back"] = 1.4
			p["v"] = 0.0
	else:
		p["stuck"] = maxf(0.0, float(p["stuck"]) - delta)
	for w in p["model"].get_meta("wheels", []):
		(w[1] as Node3D).rotation.x += v * delta / 0.34

## Yo'l grafi bo'yicha keyingi nuqta (o'ng qatorda); yaqinda to'g'ridan-to'g'ri.
func _road_target(p: Dictionary, goal: Vector3, delta: float) -> Vector3:
	var body: Node3D = p["body"]
	if body.position.distance_to(goal) < 40.0:
		return goal
	p["repath"] = float(p["repath"]) - delta
	if float(p["repath"]) <= 0.0:
		p["path"] = main.nav.route(Vector2(body.position.x, body.position.z), Vector2(goal.x, goal.z))
		p["repath"] = 1.5
	var path: PackedVector2Array = p["path"]
	while path.size() > 1 and Vector2(body.position.x, body.position.z).distance_to(path[1]) < 9.0:
		path.remove_at(0)
	p["path"] = path
	if path.size() < 2:
		return goal
	var dd: Vector2 = (path[1] - path[0]).normalized()
	return Vector3(path[1].x, 0, path[1].y) + Vector3(-dd.y, 0, dd.x) * 1.8

# ---------- ko'rish va qidiruv ----------

func _sees_from(from: Vector3, pp: Vector3, r: float) -> bool:
	if from.distance_to(pp) > r:
		return false
	var q := PhysicsRayQueryParameters3D.create(from + Vector3(0, 1.4, 0), pp + Vector3(0, 1.0, 0))
	var ex: Array[RID] = []
	for p in pursuers:
		ex.append((p["body"] as CollisionObject3D).get_rid())
	for n in [main.car, main.foot]:
		if n is CollisionObject3D:
			ex.append((n as CollisionObject3D).get_rid())
	q.exclude = ex
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _anyone_sees(pp: Vector3) -> bool:
	var r: float = float(c("see_base", 90.0)) + float(c("see_per_star", 15.0)) * wanted
	for p in pursuers:
		if p["role"] != "leave" and _sees_from((p["body"] as Node3D).position, pp, r):
			return true
	if main.traffic != null:
		for tc in main.traffic.police_near(pp, float(c("patrol_see", 55.0))):
			if _sees_from((tc["node"] as Node3D).position, pp, 999.0):
				return true
	if extra != null and extra.heli != null and extra.heli.global_position.distance_to(pp) < float(c("heli_see", 220.0)):
		return true
	return false

func _step_search(delta: float, pp: Vector3) -> void:
	_see_t -= delta
	if _see_t <= 0.0:
		_see_t = 0.25
		if _anyone_sees(pp):
			_mark_seen()
			return
	lost_t += delta
	searching = lost_t > 3.0
	search_r = float(c("search_base", 80.0)) + float(c("search_per_star", 40.0)) * wanted
	var need: float = float(c("cool_base", 10.0)) + float(c("cool_per_star", 5.0)) * wanted
	if pp.distance_to(search_c) > search_r and lost_t > need:
		wanted -= 1
		lost_t = 3.0
		if wanted <= 0:
			main.hud.toast("Militsiyadan qochib qutuldingiz", Color(0.4, 1, 0.5))
			var keep := pursuers.duplicate()
			clear_soft()
			for p in keep:
				pursuers.append(p)
				_release(p)
		else:
			main.hud.toast("Qidiruv susaydi: %d★" % wanted, Color(1, 0.8, 0.4))
			search_c = search_c.lerp(pp, 0.5)

## Yulduzlar tushdi: mashinalar darhol yo'qolmaydi, sirenasiz ketadi.
func clear_soft() -> void:
	wanted = 0
	searching = false
	offenses.clear()
	pursuers.clear()
	main.radio.siren(false)
	if extra != null:
		extra.clear()

# ---------- asosiy sikl ----------

func _physics_process(delta: float) -> void:
	SpikeLog.begin("police:ph")
	_sl_physics_process(delta)
	SpikeLog.end()

func _sl_physics_process(delta: float) -> void:
	if main == null or not main.running or main.in_prison > 0.0:
		return
	var on := fmod(Time.get_ticks_msec() / 1000.0, 0.4) < 0.2
	for p in pursuers:
		var mats: Array = p["model"].get_meta("siren", [])
		if mats.size() >= 2:
			var lit: bool = p["role"] != "leave"
			(mats[0] as StandardMaterial3D).emission_energy_multiplier = 6.0 if lit and on else 0.0
			(mats[1] as StandardMaterial3D).emission_energy_multiplier = 6.0 if lit and not on else 0.0
	var pp: Vector3 = main.player_pos()
	# ketayotgan mashinalar
	for p in pursuers.duplicate():
		if p["role"] == "leave":
			var body: Node3D = p["body"]
			var g: Vector2 = p["goal"]
			_drive(p, _road_target(p, Vector3(g.x, 0, g.y), delta), 14.0, delta)
			if body.position.distance_to(pp) > 140.0 and not _in_view(body.position) or body.position.distance_to(pp) > 400.0:
				pursuers.erase(p)
				_despawn(p)
	if wanted == 0:
		return
	if main.interiors != null and main.interiors.inside != "":
		return
	if wanted == 1 and (not stop.is_empty() or offenses.size() > 0) and pursuers.filter(func(x): return x["role"] != "leave").size() <= 1:
		_step_stop(delta, pp)
		return
	if not stop.is_empty():
		_end_stop(false)
	_step_chase(delta, pp)

func _active() -> Array:
	return pursuers.filter(func(x): return x["role"] != "leave")

func _step_chase(delta: float, pp: Vector3) -> void:
	var mx: Array = c("max_chasers", [0, 1, 2, 3, 4, 4])
	if _active().size() < int(mx[clampi(wanted, 0, mx.size() - 1)]):
		_spawn_pursuer("chase")
	_step_search(delta, pp)
	if wanted == 0:
		return
	var tops: Array = c("top_speed", [0, 24, 30, 34, 37, 40])
	var rub: Array = c("rubber", [1, 1, 1.02, 1.05, 1.08, 1.1])
	var ps: float = absf(main.player_speed())
	var top: float = minf(float(tops[wanted]), maxf(14.0, ps * float(rub[wanted]) + 4.0))
	var pv: Vector3 = main.player_forward() * float(main.player_speed())
	var nearest := 9999.0
	var k := 0
	for p in _active():
		var body: Node3D = p["body"]
		var dist := body.position.distance_to(pp)
		nearest = minf(nearest, dist)
		var tgt: Vector3
		if searching:
			var gl: Vector2 = p["goal"]
			if gl == Vector2.INF or Vector2(body.position.x, body.position.z).distance_to(gl) < 15.0:
				var a := _rng.randf() * TAU
				var q := search_c + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(0.0, search_r)
				p["goal"] = Vector2(q.x, q.z)
				gl = p["goal"]
			tgt = _road_target(p, Vector3(gl.x, 0, gl.y), delta)
			_drive(p, tgt, top * 0.6, delta)
		else:
			# bir-ikki mashina oldinga (kesib chiqadi), qolganlari orqadan
			var lead: Vector3 = pp + pv * (0.8 + 0.4 * (k % 2))
			if dist < 14.0:
				lead = pp + pv * 0.3
			tgt = _road_target(p, lead, delta)
			_drive(p, tgt, top if dist > 18.0 else maxf(3.0, ps + 2.0), delta)
		k += 1
	_step_arrest(delta, pp, nearest)

# ---------- hibs ----------

func _step_arrest(delta: float, pp: Vector3, nearest: float) -> void:
	if not arrest_s.is_empty():
		_arrest_walk(delta, pp)
		return
	var slow: bool = absf(main.player_speed()) < 2.0
	if (nearest < float(c("arrest_r", 7.0)) and slow) or (surrender and nearest < 60.0):
		caught_t += delta
		var left := float(c("arrest_time", 3.0)) - caught_t
		if _say_t <= 0.0:
			main.hud.toast("Militsiya: Joyingizdan qimirlamang! %d" % maxi(1, ceili(left)), Color(1, 0.4, 0.3))
			_say_t = 1.0
		_say_t -= delta
		if left <= 0.0:
			_begin_arrest()
	else:
		caught_t = maxf(0.0, caught_t - delta)
		_hint_t -= delta
		if main.mode == "foot" and nearest < 50.0 and wanted >= 2 and _hint_t <= 0.0 and not surrender:
			main.hud.toast("H: taslim bo'lish (qo'llarni ko'tarish)", Color(1, 0.8, 0.4))
			_hint_t = 12.0

func _begin_arrest() -> void:
	var near_p = null
	var bd := 1e9
	var pp: Vector3 = main.player_pos()
	for p in _active():
		var d: float = (p["body"] as Node3D).position.distance_to(pp)
		if d < bd:
			bd = d
			near_p = p
	var start: Vector3 = (near_p["body"] as Node3D).position if near_p != null else pp + Vector3(6, 0, 0)
	arrest_s = {"officer": _officer("pps", start + Vector3(1.2, 0, 0)), "t": 0.0, "p": pp}

func _arrest_walk(delta: float, pp: Vector3) -> void:
	arrest_s["t"] = float(arrest_s["t"]) + delta
	var o: Node3D = arrest_s["officer"]
	# o'yinchi qochsa: hibs bekor, quvish davom etadi
	if pp.distance_to(arrest_s["p"]) > float(c("flee_r", 14.0)):
		_free_officer(arrest_s)
		arrest_s = {}
		caught_t = 0.0
		surrender = false
		main.hud.toast("Qochdingiz! Militsiya quvishni davom ettiryapti", Color(1, 0.4, 0.3))
		return
	if _walk_to(o, pp, 1.2, 3.6, delta) or float(arrest_s["t"]) > 9.0:
		if not arrest_s.has("said"):
			arrest_s["said"] = true
			Humanoid.play(o, "M_HandRaise" if Humanoid.has_anim(o, "M_HandRaise") else "Idle")
			if main.cinema != null:
				main.cinema.subtitle("Militsiya", "Qo'llaringizni ko'rsating. Siz hibsga olindingiz. Bo'limga borasiz.", 2.4)
			_finish_arrest()

func _finish_arrest() -> void:
	var lvl := wanted
	if main.cinema != null:
		await main.cinema.fade_to(1.0, 0.8).finished
	main.arrest(lvl)
	clear()
	if main.cinema != null:
		main.cinema.fade_to(0.0, 0.8)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode == KEY_H:
		if wanted >= 2 and main.mode == "foot" and not surrender:
			surrender = true
			main.hud.toast("Taslim bo'ldingiz: militsiya kelmoqda", Color(1, 0.8, 0.4))

# ---------- 1 yulduz: to'xtatish va protokol ----------

func _step_stop(delta: float, pp: Vector3) -> void:
	if stop.is_empty():
		stop = {"st": "follow", "t": 0.0, "slow_t": 0.0}
		if _active().is_empty():
			_spawn_pursuer("stop")
		_say_t = 0.0
	var act := _active()
	if act.is_empty():
		return
	var p: Dictionary = act[0]
	var body: Node3D = p["body"]
	stop["t"] = float(stop["t"]) + delta
	var st: String = stop["st"]
	var in_car: bool = main.mode == "car"
	var ps: float = absf(main.player_speed())
	var dist := body.position.distance_to(pp)
	if st == "follow":
		var behind: Vector3 = pp - main.player_forward() * 10.0
		_drive(p, _road_target(p, behind, delta), maxf(16.0, ps + 6.0), delta)
		_say_t -= delta
		if _say_t <= 0.0 and dist < 70.0:
			_say_t = 6.0
			var who: String = ("%s haydovchisi" % String(main.car.spec.get("name", "Mashina"))) if in_car else "Fuqaro"
			main.hud.toast("📢 %s, o'ng tomonga o'tib to'xtang!" % who if in_car else "📢 %s, to'xtang! Militsiya!" % who, Color(1, 0.45, 0.35))
		if dist < 30.0 and ps < 1.0:
			stop["slow_t"] = float(stop["slow_t"]) + delta
		else:
			stop["slow_t"] = 0.0
		if float(stop["slow_t"]) > 1.5:
			stop["st"] = "park"
			stop["at"] = pp
			var f: Vector3 = main.player_forward()
			var right := Vector3(-f.z, 0, f.x)
			stop["park"] = pp - f * 8.0 + right * 0.4
		elif float(stop["t"]) > float(c("stop_wait", 25.0)) and dist < 60.0:
			_flee("To'xtash talabiga bo'ysunmaslik")
		return
	if pp.distance_to(stop["at"]) > float(c("flee_r", 14.0)):
		_flee("Inspektor talabiga bo'ysunmaslik")
		return
	if st == "park":
		_drive(p, stop["park"], 6.0, delta)
		if body.position.distance_to(stop["park"]) < 2.0 or float(p["v"]) < 0.3 and float(stop["t"]) > 4.0:
			p["v"] = 0.0
			var side := Vector3(cos(body.rotation.y), 0, -sin(body.rotation.y))
			stop["officer"] = _officer("ypx", body.position + side * 1.4)
			stop["st"] = "walk"
		return
	var o: Node3D = stop["officer"]
	if st == "walk":
		if _walk_to(o, _window_pos(), 0.4, 1.4, delta):
			o.rotation.y = atan2(pp.x - o.position.x, pp.z - o.position.z)
			Humanoid.play(o, "M_Talk" if Humanoid.has_anim(o, "M_Talk") else "Idle")
			stop["lines"] = _stop_lines()
			stop["li"] = -1
			stop["lt"] = 0.0
			stop["st"] = "talk"
		return
	if st == "talk":
		stop["lt"] = float(stop["lt"]) - delta
		if float(stop["lt"]) <= 0.0:
			stop["li"] = int(stop["li"]) + 1
			var lines: Array = stop["lines"]
			if int(stop["li"]) >= lines.size():
				_write_protocol()
				stop["st"] = "back"
				Humanoid.play(o, "Walk")
				return
			var ln: Array = lines[int(stop["li"])]
			var dur := clampf(1.2 + String(ln[1]).length() * 0.05, 2.2, 6.0)
			if main.cinema != null:
				main.cinema.subtitle(ln[0], ln[1], dur - 0.4)
			stop["lt"] = dur
		return
	if st == "back":
		var side2 := Vector3(cos(body.rotation.y), 0, -sin(body.rotation.y))
		if _walk_to(o, body.position + side2 * 1.2, 0.5, 1.4, delta):
			_end_stop(true)
			wanted = 0
			offenses.clear()
			_release(p)

func _window_pos() -> Vector3:
	if main.mode != "car":
		var pp: Vector3 = main.player_pos()
		var f: Vector3 = main.player_forward()
		return pp + f * 1.3
	var cb: Node3D = main.car
	var h: float = cb.rotation.y
	var left := Vector3(cos(h), 0, -sin(h))
	var w: float = float(main.car.spec.get("W", 1.8))
	return cb.position + left * (w * 0.5 + 0.55) + Vector3(sin(h), 0, cos(h)) * 0.2

func _stop_lines() -> Array:
	var nm: String = NAMES[_rng.randi() % NAMES.size()]
	var rk: String = RANKS[_rng.randi() % RANKS.size()]
	var in_car: bool = main.mode == "car"
	var kinds: Array = []
	for o in offenses:
		if not o["kind"] in kinds:
			kinds.append(o["kind"])
	var why := ", ".join(kinds) if not kinds.is_empty() else "qoidabuzarlik"
	var total := _total()
	var L: Array = []
	if in_car:
		L.append(["Inspektor", "Assalomu alaykum. YPX inspektori, %s %s. Haydovchilik guvohnomasi va texpasportingizni ko'rsating." % [rk, nm]])
		L.append(["Siz", "Mana, marhamat." if main.state.licence else "Guvohnomam... hali yo'q."])
	else:
		L.append(["Inspektor", "Assalomu alaykum. Patrul-post xizmati, %s %s. Hujjatingiz bormi?" % [rk, nm]])
		L.append(["Siz", "Ha, mana."])
	L.append(["Inspektor", "Siz: %s. Bu qoidabuzarlik, protokol tuzaman." % why])
	if total > 0:
		L.append(["Inspektor", "Jarima %s so'm. Protokol telefoningizga keladi: 10 kun ichida to'lasangiz 50%% chegirma." % main.fmt(total)])
	if in_car and not main.state.licence:
		L.append(["Inspektor", "Guvohnomasiz haydash mumkin emas. Mashina jarima maydonchasiga olib ketiladi, avtomaktabga yoziling."])
	L.append(["Inspektor", "Ehtiyot bo'ling. Yo'lingiz ochiq." if not (in_car and not main.state.licence) else "Bo'shsiz. Piyoda yoki jamoat transportida boring."])
	return L

func _total() -> int:
	var t := 0
	for o in offenses:
		t += int(o["fine"])
	return t

## Protokol: jarima radars.gd dagi kabi to'lanmagan jarimalar ro'yxatiga (Telefon → Bank / YPX).
func _write_protocol() -> void:
	var st = main.state
	var place := ""
	var g = main.city.graph if main.city != null and "graph" in main.city else null
	var pp: Vector3 = main.player_pos()
	if g != null:
		var nr: Dictionary = g.nearest_road(Vector2(pp.x, pp.z), 60.0)
		if not nr.is_empty():
			place = String(g.e_name[int(nr["edge"])])
	var hh := int(st.hour)
	var tm := "%02d:%02d" % [hh, int((float(st.hour) - hh) * 60.0)]
	for o in offenses:
		var sum := int(int(o["fine"]) * main.diff())
		if sum <= 0:
			continue
		st.unpaid.append({"text": "Protokol: " + String(o["kind"]), "sum": sum, "due": int(st.day) + 10, "disc_until": int(st.day) + 10, "photo": "", "place": place, "time": tm})
		st.fines.push_front({"text": String(o["kind"]), "sum": sum})
		st.stats["fines"] = int(st.stats.get("fines", 0)) + 1
	var total := int(_total() * main.diff())
	st.message("YPX", "Ma'muriy protokol · %s · %s. %s Jarima: %s so'm (10 kun ichida 50%% chegirma, Telefon → Bank)." % [place if place != "" else "Shayxontohur", tm, ", ".join(offenses.map(func(x): return x["kind"])), main.fmt(total)])
	if main.mode == "car" and not st.licence and not main.temp_vehicle:
		st.impounded = true
		var cp: Vector3 = main.car.position
		var lf := _window_pos() - cp
		main._place_on_foot(cp + lf.normalized() * 1.6 + Vector3(0, 0.3, 0))
		main.car.reset_to(main.impound_pos(), 0.0)
		main.hud.toast("Mashina jarima maydonchasiga olib ketildi", Color(1, 0.5, 0.35))

func _flee(kind: String) -> void:
	_end_stop(false)
	offenses.append({"kind": kind, "fine": fine_for(kind, 0)})
	wanted = 2
	_mark_seen()
	main.radio.siren(true)
	main.hud.toast("Militsiya: %s! Quvish boshlandi" % kind, Color(1, 0.35, 0.3))

func _end_stop(_ok: bool) -> void:
	if stop.is_empty():
		return
	_free_officer(stop)
	stop = {}

# ---------- inspektor ----------

func _officer(kind: String, at: Vector3) -> Node3D:
	var lk: Array = Uniforms.look(kind, _rng)
	var o := Humanoid.build(lk[0], lk[1], lk[2], lk[3], lk[4])
	add_child(o)
	o.position = Vector3(at.x, 0, at.z)
	Humanoid.play(o, "Walk")
	return o

func _free_officer(d: Dictionary) -> void:
	var o = d.get("officer")
	if o != null and is_instance_valid(o):
		(o as Node).queue_free()
	d.erase("officer")

## Inspektorni nuqtaga yurgizadi; yetib kelsa true.
func _walk_to(o: Node3D, to: Vector3, r: float, spd: float, delta: float) -> bool:
	var d := Vector3(to.x - o.position.x, 0, to.z - o.position.z)
	if d.length() <= r:
		Humanoid.locomote(o, 0.0)
		return true
	var s := minf(spd, d.length() / maxf(delta, 0.001))
	o.position += d.normalized() * s * delta
	o.rotation.y = lerp_angle(o.rotation.y, atan2(d.x, d.z), minf(1.0, delta * 8.0))
	Humanoid.locomote(o, s)
	return false

# ---------- sinov: --ypxstop (xvfb GL) ----------

## Patrul to'xtatishi: yo'lda turgan mashina, patrul keladi, inspektor hujjat tekshiradi, protokol.
## Rasmlar /tmp/stop_N_*.png, oxirida "STOP RESULT OK|FAIL".
func run_stop_test() -> void:
	main.start_game(3, true)
	main.state.tut = 5
	main.state.hour = 11.0
	main._update_env(true)
	await get_tree().create_timer(2.5).timeout
	if main.mode != "car":
		main._enter_car_mode()
	var pp: Vector3 = main.player_pos()
	var g = main.city.graph
	var nr: Dictionary = g.nearest_road(Vector2(pp.x, pp.z), 300.0, 2)
	var q: Vector2 = nr["point"]
	var d: Vector2 = nr["dir"]
	var right := Vector2(-d.y, d.x)
	var cp := q + right * (float(g.carriage_width(int(nr["edge"]))) * 0.5 - 1.4)
	main.car.reset_to(Vector3(cp.x, 0, cp.y), atan2(d.x, d.y))
	main.car.v = 0.0
	print("STOP road ", g.e_name[int(nr["edge"])], " at ", cp)
	await get_tree().create_timer(1.0).timeout
	var unpaid0: int = main.state.unpaid.size()
	violation("Tezlikni oshirish", 1, 0, true)
	main.free_cam = true
	var seen := {}
	var t := 0.0
	var ok_lines := false
	while t < 90.0:
		await get_tree().create_timer(0.25).timeout
		t += 0.25
		var st: String = stop.get("st", "done")
		var act := _active()
		var cpos: Vector3 = main.car.position
		var h: float = main.car.rotation.y
		var fw := Vector3(sin(h), 0, cos(h))
		var lf := Vector3(cos(h), 0, -sin(h))
		if st == "follow" and not act.is_empty():
			var pb: Vector3 = (act[0]["body"] as Node3D).position
			main.cam.global_position = cpos + fw * 7.0 - lf * 4.0 + Vector3(0, 2.4, 0)
			main.cam.look_at(cpos.lerp(pb, 0.6) + Vector3(0, 0.8, 0), Vector3.UP)
			if not seen.has("follow") and pb.distance_to(cpos) < 40.0:
				seen["follow"] = true
				await main._shot("/tmp/stop_1_patrul.png")
		elif st == "walk" or st == "talk" or st == "back":
			var o: Node3D = stop.get("officer")
			if o != null:
				main.cam.global_position = cpos + fw * 3.2 + lf * 3.4 + Vector3(0, 1.7, 0)
				main.cam.look_at(o.global_position + Vector3(0, 1.2, 0), Vector3.UP)
			if not seen.has(st) and (st != "talk" or int(stop.get("li", 0)) >= 2):
				seen[st] = true
				await main._shot("/tmp/stop_%d_%s.png" % [{"walk": 2, "talk": 3, "back": 4}[st], st])
			if st == "talk":
				ok_lines = true
		elif st == "done" and seen.has("back"):
			break
	var paid: bool = main.state.unpaid.size() > unpaid0
	print("STOP seen ", seen.keys(), " unpaid+ ", main.state.unpaid.size() - unpaid0, " wanted ", wanted, " t ", t)
	print("STOP RESULT ", "OK" if paid and ok_lines and wanted == 0 and seen.has("follow") else "FAIL")
	get_tree().quit()
