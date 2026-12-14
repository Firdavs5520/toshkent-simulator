extends SceneTree
## FootIK: odam pog'ona chetida (o'ng oyoq pastki yerda). IK bilan o'ng to'piq pastga tushishi,
## chap to'piq pog'ona ustida qolishi kerak. Natija skelet yangilangandan keyin (skeleton_updated) o'qiladi.
## Ishga tushirish: godot --headless --path . -s tests/unit/anim/test_foot_ik.gd
const Humanoid = preload("res://scripts/humanoid.gd")
const STEP := 0.17

var fails := 0
var got := {}

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1

func _box(size: Vector3, pos: Vector3) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	sb.position = pos
	root.add_child(sb)

func _init() -> void:
	await process_frame
	_box(Vector3(10, 0.2, 10), Vector3(0, -0.1, 0))
	_box(Vector3(1.2, STEP, 1.2), Vector3(0.6, STEP / 2.0, 0))
	var cb := CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.75
	cs.shape = cap
	cs.position.y = 0.88
	cb.add_child(cs)
	var p := Humanoid.build(Color(0.1, 0.12, 0.14), Color(0.18, 0.22, 0.35), Color(0.8, 0.6, 0.46), Color(0.06, 0.045, 0.04), {"char": "ch42"})
	cb.add_child(p)
	cb.position = Vector3(0.02, 0.4, 0)
	root.add_child(cb)
	Humanoid.play(p, "Idle")
	var f := FootIK.attach(p, cb)
	check(f != null, "FootIK ulandi")
	check(FootIK.attach(p, cb) == f, "ikkinchi marta ulash yangisini yaratmaydi")
	var sk: Skeleton3D = p.find_child("Skeleton3D", true, false)
	sk.skeleton_updated.connect(func():
		for s in ["l", "r"]:
			got[s] = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("foot_" + s)).origin).y)
	for i in 90:
		cb.velocity.y -= 14.0 / 60.0
		cb.move_and_slide()
		await physics_frame
	await process_frame
	check(cb.is_on_floor(), "odam yerda turibdi")
	check(got.has("r") and got["r"] < STEP + 0.02, "o'ng to'piq pastki yerga tushdi y=%.3f" % got.get("r", -1.0))
	check(got.has("l") and got["l"] > STEP and got["l"] < STEP + 0.16, "chap to'piq pog'ona ustida y=%.3f" % got.get("l", -1.0))
	print("RESULT fails=%d" % fails)
	quit()
