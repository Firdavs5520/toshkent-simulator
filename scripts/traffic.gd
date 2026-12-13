extends Node3D
const SpikeLog = preload("res://scripts/spike_log.gd")
## Shahar transporti: svetoforda to'xtaydi, oldidagi mashinani kutadi,
## Damoqlar bekatda to'xtaydi, militsiya va tez yordam ham yuradi.

const CarFactory = preload("res://scripts/car_factory.gd")

var city
var main
var cars: Array = []     # har biri: {node, axis_x, dir, line, along, cruise, spd, extra, wait, spec}
var _rng := RandomNumberGenerator.new()
var _t := 0.0

func setup(c, m, density: float) -> void:
	city = c
	main = m
	_rng.seed = 7
	var colors := [Color(0.96, 0.96, 0.94), Color(0.96, 0.96, 0.94), Color(0.94, 0.94, 0.92), Color(0.63, 0.65, 0.67), Color(0.12, 0.13, 0.14), Color(0.47, 0.51, 0.57), Color(0.55, 0.1, 0.12)]
	var per_lane := int(round(4.0 * density))
	var n := 0
	for g in city.GL:
		for ax in [true, false]:
			for d in [1.0, -1.0]:
				var cruise := _rng.randf_range(10.0, 14.0)
				for k in per_lane:
					n += 1
					var extra := ""
					var spec: Dictionary
					if n % 9 == 3:
						extra = "police"
						spec = CarFactory.SPECS[0].duplicate()
						spec["col"] = Color(0.97, 0.97, 0.97)
					elif n % 17 == 8:
						extra = "wedding"
						spec = CarFactory.SPECS[0].duplicate()
						spec["col"] = Color(0.98, 0.98, 0.97)
					elif n % 13 == 5:
						extra = "ambulance"
						spec = CarFactory.SPECS[3].duplicate()
						spec["col"] = Color(0.98, 0.98, 0.96)
					else:
						spec = CarFactory.SPECS[_rng.randi() % CarFactory.CARS].duplicate()
						if _rng.randf() < 0.8:
							spec["col"] = colors[_rng.randi() % colors.size()]
					var taxi: bool = extra == "" and spec["shape"] != "van" and _rng.randf() < 0.2
					# tayyor 3D modellar: militsiya, tez yordam, taksi, avtobus, ish mashinalari, shahar mashinalari
					var kind := ""
					if extra == "police" or extra == "ambulance":
						kind = extra
					elif n % 23 == 11:
						kind = "bus"
					elif extra == "" and spec["shape"] != "van":
						var r := _rng.randf()
						if taxi and r < 0.5:
							kind = "taxi"
						elif not taxi and r < 0.1:
							kind = "work"
						elif not taxi and r < 0.62:
							kind = "civil"
					_spawn(spec, taxi, extra, ax, d, g, -480.0 + k * (960.0 / per_lane) + _rng.randf_range(0, 60), cruise, kind)

func _spawn(spec: Dictionary, taxi: bool, extra: String, ax: bool, d: float, ln: float, a: float, cr: float, kind := "") -> void:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	var model: Node3D = null
	if kind != "":
		model = CarFactory.build_traffic(kind, _rng, spec["col"], extra)
	if model != null:
		spec = spec.duplicate()
		spec["L"] = float(model.get_meta("L"))
		spec["W"] = float(model.get_meta("W"))
		if kind == "bus":
			spec["shape"] = "van"
			cr *= 0.8
	else:
		model = CarFactory.build(spec, taxi, extra)
	body.add_child(model)
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(spec["W"], 1.2, spec["L"])
	cs.shape = b
	cs.position.y = 0.9
	body.add_child(cs)
	add_child(body)
	# haydovchi xarakteri (226): 0 ehtiyotkor, 1 oddiy, 2 shoshqaloq
	var style := _rng.randi() % 3 if extra == "" else 1
	cr *= [0.85, 1.0, 1.3][style]
	cars.append({"node": body, "model": model, "axis_x": ax, "dir": d, "line": ln, "along": a, "cruise": cr, "spd": cr, "style": style,
		"extra": extra, "wait": 0.0, "spec": spec, "van": spec["shape"] == "van", "pursuit": false})

func pos_of(c: Dictionary) -> Vector3:
	if c["axis_x"]:
		return Vector3(c["along"], 0, c["line"] + 5.0 * c["dir"])
	return Vector3(c["line"] - 5.0 * c["dir"], 0, c["along"])

func fwd_of(c: Dictionary) -> Vector3:
	return Vector3(c["dir"], 0, 0) if c["axis_x"] else Vector3(0, 0, c["dir"])

func _physics_process(delta: float) -> void:
	SpikeLog.begin("traffic:ph")
	_sl_physics_process(delta)
	SpikeLog.end()

func _sl_physics_process(delta: float) -> void:
	if main == null or not main.running:
		return
	_t += delta
	var pp: Vector3 = main.player_pos()
	# yo'laklar bo'yicha guruhlash (oldidagi mashinani topish uchun)
	var lanes := {}
	for c in cars:
		if c["pursuit"]:
			continue
		var key := "%s%d%d" % [c["axis_x"], int(c["line"]), int(c["dir"])]
		if not lanes.has(key):
			lanes[key] = []
		lanes[key].append(c)
	for key in lanes:
		var arr: Array = lanes[key]
		arr.sort_custom(func(a, b): return a["along"] * a["dir"] < b["along"] * b["dir"])
		for i in arr.size():
			var c: Dictionary = arr[i]
			var target: float = c["cruise"] * main.world.rush_k()
			var mypos := pos_of(c)
			var f := fwd_of(c)
			# oldidagi mashina
			if i + 1 < arr.size():
				var gap: float = (arr[i + 1]["along"] - c["along"]) * c["dir"]
				if gap < (10.0 if c["style"] == 2 else 14.0):
					target = 0.0
				elif gap < 30.0:
					target = minf(target, float(arr[i + 1]["spd"]))
			# o'yinchi (mashinada yoki piyoda)
			var d := pp - mypos
			var ahead := d.dot(f)
			if ahead > 0.0 and ahead < 16.0 and absf(d.cross(f).y) < 3.2:
				target = 0.0
			# svetofor
			var axis := "x" if c["axis_x"] else "z"
			if city.light_state(axis) != "green":
				for s in [-480.0, -240.0, 0.0, 240.0, 480.0]:
					var stop: float = s - 14.0 * c["dir"]
					var dist: float = (stop - c["along"]) * c["dir"]
					if dist > -1.0 and dist < 28.0:
						target = minf(target, maxf(0.0, (dist - 1.0) * 0.6))
			# Damoq bekatda to'xtaydi
			if c["van"] and c["extra"] == "":
				if c["wait"] > 0.0:
					c["wait"] -= delta
					target = 0.0
				else:
					var bp := Vector2(mypos.x, mypos.z)
					for bi in city.bus_stops.size():
						if bi != c.get("last_stop", -1) and bp.distance_to(city.bus_stops[bi]) < 9.5:
							c["wait"] = 4.0
							c["last_stop"] = bi
			c["spd"] = move_toward(c["spd"], target, (14.0 if target < c["spd"] else 6.0) * delta)
			c["along"] += c["dir"] * c["spd"] * delta
			var wrapped := false
			if c["along"] > 495.0:
				c["along"] = -495.0
				wrapped = true
			elif c["along"] < -495.0:
				c["along"] = 495.0
				wrapped = true
			var node: AnimatableBody3D = c["node"]
			node.position = pos_of(c)
			if wrapped:
				node.reset_physics_interpolation()
			node.rotation.y = (PI / 2.0 * c["dir"]) if c["axis_x"] else (0.0 if c["dir"] > 0.0 else PI)
			var far := node.position.distance_squared_to(pp) > 250.0 * 250.0
			node.visible = node.position.distance_squared_to(pp) < main.view_distance * main.view_distance
			if not far:
				for w in c["model"].get_meta("wheels"):
					(w[1] as Node3D).rotation.x += c["spd"] * delta / 0.34

func _process(_d: float) -> void:
	SpikeLog.begin("traffic:p")
	_sl_process(_d)
	SpikeLog.end()

func _sl_process(_d: float) -> void:
	var on := fmod(Time.get_ticks_msec() / 1000.0, 0.5) < 0.25
	for c in cars:
		if c["extra"] != "" and c["model"].has_meta("siren"):
			var mats: Array = c["model"].get_meta("siren")
			(mats[0] as StandardMaterial3D).emission_energy_multiplier = 6.0 if on else 0.0
			(mats[1] as StandardMaterial3D).emission_energy_multiplier = 0.0 if on else 6.0

## Yaqin atrofdagi militsiya mashinalari
func police_near(p: Vector3, r: float) -> Array:
	var out := []
	for c in cars:
		if c["extra"] == "police" and (c["node"] as Node3D).position.distance_to(p) < r:
			out.append(c)
	return out

func all_nodes() -> Array:
	var out := []
	for c in cars:
		out.append(c["node"])
	return out
