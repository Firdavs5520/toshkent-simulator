extends SceneTree
## O'zimizning O_ kliplar testi: kutubxona to'liq, faqat aylanish treklari (+tos), qo'llar peshtaxta ustida.
## Ishga tushirish: godot --headless --path . -s tests/unit/anim/test_own_clips.gd

const Humanoid = preload("res://scripts/humanoid.gd")
const CLIPS := ["O_Salom", "O_GiveDoc", "O_TakeCard", "O_CardTap", "O_Finger", "O_Sign", "O_PhotoPose", "O_WaitBoard", "O_TicketLook"]
const LOOPS := ["O_Sign", "O_PhotoPose", "O_WaitBoard"]
const COUNTER_TOP := 1.145   # DXM peshtaxtasi (interiors.gd _build_dxm)

var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1

## Har o'lchov uchun yangi odam: bir kadrda ketma-ket seek eski pozani qaytaradi.
func hand_at(_p: Node3D, anim: String, t: float, bone := "hand_r") -> Vector3:
	var p := Humanoid.build(Color(0.1, 0.12, 0.14), Color(0.18, 0.22, 0.35), Color(0.8, 0.6, 0.46), Color(0.06, 0.045, 0.04), {"char": "ch42"})
	root.add_child(p)
	var ap: AnimationPlayer = p.get_meta("ap")
	ap.playback_default_blend_time = 0.0
	ap.play(anim, 0.0)
	ap.seek(t, true)
	ap.advance(0.0)
	var sk: Skeleton3D = p.get_node("Armature/Skeleton3D")
	sk.force_update_all_bone_transforms()
	return sk.get_bone_global_pose(sk.find_bone(bone)).origin

func _init() -> void:
	var lib: AnimationLibrary = load("res://assets/people/own_lib.res")
	check(lib != null, "own_lib.res yuklandi")
	for c in CLIPS:
		var a := lib.get_animation(c) if lib.has_animation(c) else null
		check(a != null and a.length > 0.5, "%s bor" % c)
		if a == null:
			continue
		var bad := 0
		for t in a.get_track_count():
			var ty := a.track_get_type(t)
			if not (ty == Animation.TYPE_ROTATION_3D or (ty == Animation.TYPE_POSITION_3D and str(a.track_get_path(t)).ends_with(":pelvis"))):
				bad += 1
		check(bad == 0, "%s: faqat aylanish (+tos) treklari" % c)
		check((a.loop_mode == Animation.LOOP_LINEAR) == (c in LOOPS), "%s: takrorlanish to'g'ri" % c)
	var p: Node3D = null
	var fin := hand_at(p, "O_Finger", 1.39)
	var tip := hand_at(p, "O_Finger", 1.39, "index_03_r")
	check(fin.y > COUNTER_TOP and fin.y < 1.45 and fin.z > 0.25, "barmoq izi: kaft peshtaxta ustida, oldinda %s" % fin)
	check(tip.y < fin.y - 0.06, "barmoq izi: ko'rsatkich pastga qaragan")
	var give := hand_at(p, "O_GiveDoc", 1.1)
	check(give.y > COUNTER_TOP and give.z > 0.35, "hujjat uzatish: qo'l peshtaxta ustidan oldinga %s" % give)
	var sig := hand_at(p, "O_Sign", 1.0)
	check(sig.y > COUNTER_TOP and sig.z > 0.2, "imzo: qo'l planshet ustida %s" % sig)
	var sal := hand_at(p, "O_Salom", 1.2)
	check(sal.z > 0.05 and sal.z < 0.25 and sal.y > 1.1 and absf(sal.x) < 0.2, "salom: kaft ko'krakda %s" % sal)
	print("RESULT fails=%d" % fails)
	quit()
