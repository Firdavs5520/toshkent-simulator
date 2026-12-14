extends SceneTree
## HeadLook: oldinda chap tomonda odam tursa, bosh unga buriladi; orqada tursa burilmaydi.
## Ishga tushirish: godot --headless --path . -s tests/unit/anim/test_head_look.gd
const Humanoid = preload("res://scripts/humanoid.gd")

var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1

func _person() -> Node3D:
	var p := Humanoid.build(Color(0.1, 0.12, 0.14), Color(0.18, 0.22, 0.35), Color(0.8, 0.6, 0.46), Color(0.06, 0.045, 0.04), {"char": "ch42"})
	root.add_child(p)
	Humanoid.play(p, "Idle")
	return p

## Bosh qaragan tomon (dunyo fazosida, gorizontal) bir necha kadr o'tgach.
func _face(other_pos: Vector3) -> Vector3:
	var me := _person()
	var other := _person()
	other.position = other_pos
	var h := HeadLook.attach(me)
	var sk: Skeleton3D = me.find_child("Skeleton3D", true, false)
	var out := [Vector3.ZERO]
	sk.skeleton_updated.connect(func():
		var b := sk.get_bone_global_pose(sk.find_bone("Head")).basis * h._fwd_head
		out[0] = (sk.global_transform.basis * b) * Vector3(1, 0, 1))
	for i in 60:
		await process_frame
	me.queue_free()
	other.queue_free()
	await process_frame
	return (out[0] as Vector3).normalized()

func _init() -> void:
	await process_frame
	var left: Vector3 = await _face(Vector3(2.0, 0, 2.0))     # +X = qahramonning chap tomoni
	check(left.x > 0.35, "oldinda-chapdagi odamga qaradi %s" % left)
	var back: Vector3 = await _face(Vector3(0.5, 0, -2.5))
	check(absf(back.x) < 0.2 and back.z > 0.9, "orqadagi odamga burilmadi %s" % back)
	print("RESULT fails=%d" % fails)
	quit()
