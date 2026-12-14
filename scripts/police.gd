extends Node3D
const SpikeLog = preload("res://scripts/spike_log.gd")
## Militsiya: qidiruv darajasi (0-3 yulduz), quvish, ushlash, jarima yoki qamoq.

const CarFactory = preload("res://scripts/car_factory.gd")

var main
var wanted := 0
var lost_t := 0.0        # qochib qutulish vaqti
var caught_t := 0.0
var pursuers: Array = []  # {body, v, heading, model, stuck}
var _cool := {}          # qoidabuzarlik turi -> kutish vaqti

var extra   # police_extra.gd: yo'l to'sish va vertolyot (19)

func setup(m) -> void:
	main = m
	extra = preload("res://scripts/police_extra.gd").new()
	add_child(extra)
	extra.setup(self, m)

func cool(kind: String, t: float) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if _cool.get(kind, -999.0) > now:
		return false
	_cool[kind] = now + t
	return true

## Qoidabuzarlik. seen = militsiya ko'rdimi
func violation(kind: String, level: int, fine: int, seen: bool) -> void:
	if not cool(kind, 15.0):
		return
	if seen:
		var old := wanted
		wanted = clampi(maxi(wanted, level), 0, 5)
		lost_t = 0.0
		if wanted > old:
			main.hud.toast("YPX: %s! To'xtang!" % kind, Color(1, 0.35, 0.3))
			main.radio.siren(true)
	else:
		main.pay_fine(fine, "Kamera: " + kind)

func _spawn_pursuer() -> void:
	var spec: Dictionary = CarFactory.SPECS[0].duplicate()
	spec["col"] = Color(0.97, 0.97, 0.97)
	var body := CharacterBody3D.new()
	body.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var model := CarFactory.build(spec, false, "police")
	body.add_child(model)
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(spec["W"], 1.2, spec["L"])
	cs.shape = b
	cs.position.y = 0.9
	body.add_child(cs)
	add_child(body)
	# o'yinchidan 90 m orqada, eng yaqin yo'l tugunida
	var pp: Vector3 = main.player_pos()
	var back: Vector3 = -main.player_forward() * 90.0
	var id: int = main.nav.nearest(Vector2(pp.x + back.x, pp.z + back.z))
	var np: Vector2 = main.nav.pos[id]
	body.position = Vector3(np.x, 0, np.y)
	body.reset_physics_interpolation()
	pursuers.append({"body": body, "model": model, "v": 0.0, "heading": 0.0, "stuck": 0.0, "path": PackedVector2Array(), "repath": 0.0})

func clear() -> void:
	wanted = 0
	caught_t = 0.0
	for p in pursuers:
		(p["body"] as Node).queue_free()
	pursuers.clear()
	main.radio.siren(false)
	if extra != null:
		extra.clear()

func _physics_process(delta: float) -> void:
	SpikeLog.begin("police:ph")
	_sl_physics_process(delta)
	SpikeLog.end()

func _sl_physics_process(delta: float) -> void:
	if main == null or not main.running or main.in_prison > 0.0:
		return
	var on := fmod(Time.get_ticks_msec() / 1000.0, 0.4) < 0.2
	for p in pursuers:
		var mats: Array = p["model"].get_meta("siren")
		(mats[0] as StandardMaterial3D).emission_energy_multiplier = 6.0 if on else 0.0
		(mats[1] as StandardMaterial3D).emission_energy_multiplier = 0.0 if on else 6.0
	if wanted == 0:
		return
	while pursuers.size() < mini(wanted, 4):
		_spawn_pursuer()
	var pp: Vector3 = main.player_pos()
	var nearest := 9999.0
	for p in pursuers:
		var body: CharacterBody3D = p["body"]
		var to := pp - body.position
		var dist := to.length()
		nearest = minf(nearest, dist)
		# yo'l bo'yicha yoki to'g'ridan-to'g'ri
		var target := pp
		p["repath"] -= delta
		if dist > 45.0:
			if p["repath"] <= 0.0:
				p["path"] = main.nav.route(Vector2(body.position.x, body.position.z), Vector2(pp.x, pp.z))
				p["repath"] = 1.5
			var path: PackedVector2Array = p["path"]
			while path.size() > 1 and Vector2(body.position.x, body.position.z).distance_to(path[1]) < 10.0:
				path.remove_at(0)
			if path.size() > 1:
				target = Vector3(path[1].x, 0, path[1].y)
				if main.real_map:
					# haqiqiy xaritada: o'ng qatordan yuradi (markaz chizig'idan 1.8 m o'ngda)
					var dd: Vector2 = (path[1] - path[0]).normalized()
					target += Vector3(-dd.y, 0, dd.x) * 1.8
			p["path"] = path
		var want := atan2(target.x - body.position.x, target.z - body.position.z)
		p["heading"] = lerp_angle(p["heading"], want, minf(1.0, delta * 2.5))
		var top := (34.0 + 3.0 * maxf(0.0, wanted - 3.0)) if dist > 20.0 else maxf(4.0, dist * 0.8)
		p["v"] = move_toward(p["v"], top, 10.0 * delta)
		var f := Vector3(sin(p["heading"]), 0, cos(p["heading"]))
		body.velocity = f * p["v"]
		body.move_and_slide()
		body.position.y = 0.0
		body.rotation.y = p["heading"]
		if body.get_real_velocity().length() < 2.0:
			p["stuck"] += delta
			if p["stuck"] > 3.0:
				p["stuck"] = 0.0
				p["v"] = 0.0
				p["heading"] = want
		else:
			p["stuck"] = 0.0
		for w in p["model"].get_meta("wheels"):
			(w[1] as Node3D).rotation.x += p["v"] * delta / 0.34
	# ushlash: militsiya yonida, o'yinchi deyarli to'xtagan
	if nearest < 8.0 and absf(main.player_speed()) < 2.0:
		caught_t += delta
		main.hud.toast("Militsiya ushlamoqda... %d" % int(3.0 - caught_t + 1.0), Color(1, 0.4, 0.3))
		if caught_t > 3.0:
			main.arrest(wanted)
			clear()
			return
	else:
		caught_t = maxf(0.0, caught_t - delta)
	# qochib qutulish
	if nearest > 160.0:
		lost_t += delta
		if lost_t > 20.0:
			main.hud.toast("Militsiyadan qochib qutuldingiz", Color(0.4, 1, 0.5))
			clear()
	else:
		lost_t = 0.0
