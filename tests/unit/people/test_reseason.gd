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
	# bola: maktab vaqtida o'quvchi (1235), boshqa paytda oddiy bola; kichigi bog'cha yoshida
	var fake := {"state": {"day": 2, "hour": 8.0}}   # 2-kun dushanba, bahor, ertalab
	peds.main = fake
	var k := {"st": "walk", "carry": "", "kid": true, "age": 0, "spd": 1.2, "kh": 0.72}
	peds.new_life(k)
	check(k["life"]["job"] == "oquvchi" and int(k["life"]["years"]) >= 7, "o'qish kuni ertalab: maktab o'quvchisi")
	fake["state"]["hour"] = 19.0
	peds.new_life(k)
	check(k["life"]["job"] == "bola", "kechqurun formasiz")
	fake["state"] = {"day": 8, "hour": 8.0}   # yakshanba
	peds.new_life(k)
	check(k["life"]["job"] == "bola", "yakshanba formasiz")
	fake["state"] = {"day": 12, "hour": 8.0}   # yoz ta'tili
	peds.new_life(k)
	check(k["life"]["job"] == "bola", "yozgi ta'tilda formasiz")
	fake["state"] = {"day": 2, "hour": 8.0}
	k["kh"] = 0.63
	peds.new_life(k)
	check(k["life"]["job"] == "bola" and int(k["life"]["years"]) < 7, "kichkina bola bog'cha yoshida")
	peds.main = null
	print("RESULT fails=%d" % fails)
	quit(1 if fails > 0 else 0)
