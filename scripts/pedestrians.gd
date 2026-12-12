extends Node3D
## Piyodalar: trotuarlarda yuradi, mashina yaqinlashsa chetga qochadi.

const Humanoid = preload("res://scripts/humanoid.gd")

var city
var main
var peds: Array = []   # {node, axis_x, line, side, along, dir, spd, phase, dodge, down}
var _rng := RandomNumberGenerator.new()

const SHIRTS := [Color(0.85, 0.85, 0.85), Color(0.2, 0.3, 0.55), Color(0.6, 0.15, 0.15), Color(0.15, 0.45, 0.3), Color(0.9, 0.7, 0.2), Color(0.1, 0.1, 0.1), Color(0.5, 0.3, 0.6), Color(0.85, 0.5, 0.6)]
const PANTS := [Color(0.12, 0.12, 0.15), Color(0.2, 0.25, 0.4), Color(0.35, 0.3, 0.25), Color(0.1, 0.1, 0.1)]

func setup(c, m, count: int) -> void:
	city = c
	main = m
	_rng.seed = 99
	for i in count:
		var model := Humanoid.build(SHIRTS[_rng.randi() % SHIRTS.size()], PANTS[_rng.randi() % PANTS.size()],
			Color(0.82, 0.62, 0.48).lerp(Color(0.55, 0.38, 0.28), _rng.randf()))
		add_child(model)
		var g: float = city.GL[_rng.randi() % city.GL.size()]
		peds.append({"node": model, "axis_x": _rng.randf() < 0.5, "line": g, "side": 1.0 if _rng.randf() < 0.5 else -1.0,
			"along": _rng.randf_range(-470, 470), "dir": 1.0 if _rng.randf() < 0.5 else -1.0, "spd": _rng.randf_range(1.0, 1.6),
			"phase": _rng.randf() * TAU, "dodge": 0.0, "down": 0.0})

func ped_pos(p: Dictionary) -> Vector3:
	var off: float = p["line"] + p["side"] * (11.8 + p["dodge"])
	if p["axis_x"]:
		return Vector3(p["along"], 0, off)
	return Vector3(off, 0, p["along"])

func _physics_process(delta: float) -> void:
	if main == null or not main.running:
		return
	var pp: Vector3 = main.player_pos()
	var car_v: float = main.car_speed() if main.mode == "car" else 0.0
	for p in peds:
		var node: Node3D = p["node"]
		if p["down"] > 0.0:
			p["down"] -= delta
			if p["down"] <= 0.0:
				node.rotation.x = 0.0
				p["along"] = -p["along"]
			continue
		var cur := ped_pos(p)
		var dist := cur.distance_to(pp)
		# mashina yaqinlashsa chetga qochish
		if main.mode == "car" and dist < 6.0 and absf(car_v) > 2.0:
			p["dodge"] = minf(p["dodge"] + delta * 6.0, 2.8)
			if dist < 1.8 and absf(car_v) > 7.0:
				p["down"] = 8.0
				node.rotation.x = -PI / 2.0
				main.on_ped_hit()
				continue
		else:
			p["dodge"] = maxf(p["dodge"] - delta * 1.5, 0.0)
		# chorrahada ortga qaytish
		var nxt: float = p["along"] + p["dir"] * p["spd"] * delta
		for s in [-480.0, -240.0, 0.0, 240.0, 480.0]:
			if absf(nxt - s) < 15.0 and absf(p["along"] - s) >= 15.0:
				p["dir"] = -p["dir"]
				nxt = p["along"]
		if absf(nxt) > 470.0:
			p["dir"] = -p["dir"]
		p["along"] = nxt
		node.position = ped_pos(p)
		node.rotation.y = ((PI / 2.0 * p["dir"]) if p["axis_x"] else (0.0 if p["dir"] > 0.0 else PI))
		var vis := dist < minf(220.0, main.view_distance)
		node.visible = vis
		if vis and dist < 90.0:
			p["phase"] += delta * p["spd"] * 5.0
			Humanoid.animate(node, p["phase"], 0.5)
