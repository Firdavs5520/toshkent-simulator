extends SceneTree
## Piyoda yurish testi: oyoq qadami tana tezligiga teng (sirpanmaydi), klip almashganda qadam fazasi saqlanadi.
## Ishga tushirish: godot --headless --path . -s tests/unit/anim/test_gait.gd

const Humanoid = preload("res://scripts/humanoid.gd")
const OnFoot = preload("res://scripts/on_foot.gd")

var fails := 0

func check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1

func _init() -> void:
	await process_frame
	# 1. o'yinchining asosiy tezliklarida oyoq sirpanishi 3% dan kam
	for v in [OnFoot.WALK, 1.0, 1.6, 2.6, 4.0, OnFoot.RUN, OnFoot.RUN * 1.12]:
		var g := Humanoid.gait_for(v, "Idle")
		var pace: float = float(Humanoid.GAIT[g[0]][0]) * float(g[1])
		check(absf(pace - v) / v < 0.03, "gait %.2f m/s -> %s x%.2f, qadam %.2f m/s" % [v, g[0], g[1], pace])
	check(Humanoid.gait_for(0.05, "Walk")[0] == "Idle", "to'xtaganda Idle")
	# 2. hysteresis: 1.9 m/s da yugurishdan yurishga qaytmaydi, yurishdan yugurishga o'tmaydi
	check(Humanoid.gait_for(1.9, "Jog_Fwd")[0] == "Jog_Fwd" and Humanoid.gait_for(1.9, "Walk")[0] == "Walk", "hysteresis 1.9 m/s")
	# 3. Walk -> Jog almashganda chap oyoq fazasi saqlanadi
	var p := Humanoid.build(Color(0.1, 0.12, 0.14), Color(0.18, 0.22, 0.35), Color(0.8, 0.6, 0.46), Color(0.06, 0.045, 0.04), {"char": "ch42"})
	root.add_child(p)
	var ap: AnimationPlayer = p.get_meta("ap")
	Humanoid.locomote(p, 1.2)
	ap.seek(ap.current_animation_length * 0.5, true)
	Humanoid.locomote(p, 3.0)
	var ph := ap.current_animation_position / ap.current_animation_length
	var want := fposmod(0.5 + 0.917, 1.0)
	check(ap.current_animation == "Jog_Fwd" and absf(ph - want) < 0.03, "faza Walk 0.50 -> Jog %.3f (kutilgan %.3f)" % [ph, want])
	print("RESULT fails=%d" % fails)
	quit()
