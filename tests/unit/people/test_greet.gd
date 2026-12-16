extends SceneTree
## O'yinchiga salom (Pedestrians._greets): yuzma-yuz, sekin o'tsa salomlashadi; orqasi o'girilgan yoki
## o'yinchi yugursa yo'q; har odam bir marta.
const Peds = preload("res://scripts/pedestrians.gd")
var fails := 0

func check(cond: bool, msg: String) -> void:
	print(("PASS " if cond else "FAIL ") + msg)
	if not cond:
		fails += 1

class Foot:
	var velocity := Vector3.ZERO

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var peds = Peds.new()
	root.add_child(peds)
	peds._rng.seed = 12345   # takrorlanadigan natija
	var foot := Foot.new()
	peds.main = {"foot": foot, "hud": null, "state": {"day": 2, "hour": 10.0}}
	var p := {"st": "walk", "carry": "", "cool": 0.0, "pair": -1, "t": 5.0, "spd": 1.2}
	peds._dress(p)
	p["age"] = 2
	p["kid"] = false
	var node: Node3D = p["node"]
	node.rotation.y = 0.0   # +Z ga qaraydi
	var hits := 0
	for i in 40:   # 60% ehtimol: 40 urinishda albatta bir nechta
		p.erase("hi")
		p["st"] = "walk"
		if peds._greets(p, node, Vector3.ZERO, Vector3(0, 0, 2.5)):
			hits += 1
	check(hits >= 10 and hits <= 36, "keksa yuzma-yuz kelganda ko'pincha salom beradi (%d/40)" % hits)
	check(p["st"] == "react" or hits == 0 or p.has("hi"), "salomdan keyin to'xtaydi")
	p.erase("hi")
	node.rotation.y = 0.0
	check(not peds._greets(p, node, Vector3.ZERO, Vector3(0, 0, -2.5)), "orqasidagi o'yinchini ko'rmaydi")
	check(not p.has("hi"), "ko'rmagani belgilanmaydi")
	foot.velocity = Vector3(0, 0, 5.0)
	check(not peds._greets(p, node, Vector3.ZERO, Vector3(0, 0, 2.5)), "yugurib o'tsa salom yo'q")
	foot.velocity = Vector3.ZERO
	p["hi"] = true
	print("RESULT fails=%d" % fails)
	quit(1 if fails > 0 else 0)
