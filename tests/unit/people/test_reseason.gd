extends SceneTree
## Fasl almashganda odam qayta kiyinadi (Pedestrians._dress / reseason): eski model o'chadi, joyi saqlanadi.
const Peds = preload("res://scripts/pedestrians.gd")
const Humanoid = preload("res://scripts/humanoid.gd")
var fails := 0

func check(cond: bool, msg: String) -> void:
	print(("PASS " if cond else "FAIL ") + msg)
	if not cond:
		fails += 1

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var peds = Peds.new()
	root.add_child(peds)
	var p := {"st": "walk", "carry": "", "cool": 0.0, "pair": -1, "t": 5.0}
	peds._dress(p)
	var a: Node3D = p["node"]
	a.position = Vector3(3, 0, 4)
	peds.peds.append(p)
	peds.reseason("Qish")
	check(Humanoid.season == "Qish" and p.get("stale", false), "reseason belgilaydi")
	peds._dress(p)
	var b: Node3D = p["node"]
	await process_frame
	check(not is_instance_valid(a), "eski model o'chirildi")
	check(b != a and b.position.is_equal_approx(Vector3(3, 0, 4)), "yangi model eski joyda")
	check(not p.has("stale") and p.has("life"), "yangi hayot, belgi olib tashlandi")
	Humanoid.season = ""
	# bola doim maktab o'quvchisi (1235), yoshi 7-15
	var k := {"st": "walk", "carry": "", "kid": true, "age": 0, "spd": 1.2}
	peds.new_life(k)
	check(k["life"]["job"] == "oquvchi" and int(k["life"]["years"]) <= 15, "bola maktab o'quvchisi")
	print("RESULT fails=%d" % fails)
	quit(1 if fails > 0 else 0)
