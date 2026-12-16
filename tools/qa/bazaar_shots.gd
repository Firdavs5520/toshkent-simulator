extends RefCounted
## Chorsu bozori go'sht rastasi: qassob chopqi bilan (O_Qassob) — xaridor ko'zi, yon va tepadan kadrlar.
## xvfb-run godot --path . --rendering-driver opengl3 -- --bazaarshots   (natija: BAZAARSHOT_DIR yoki /tmp/bazaarshots)

static func run(m) -> void:
	var out := OS.get_environment("BAZAARSHOT_DIR")
	if out == "":
		out = "/tmp/bazaarshots"
	DirAccess.make_dir_recursive_absolute(out)
	m.force_new_start = true
	m.start_game(2, true)
	m.force_new_start = false
	m.state.hour = 11.0
	m._update_env(true)
	var st: Dictionary = {}
	for s in m.bazaar.stalls:
		if s["kind"] == "gosht":
			st = s
			break
	if st.is_empty():
		print("BAZAARSHOT no gosht stall")
		return
	var root: Node3D = st["root"]
	var seller: Node3D = st["seller"]
	Humanoid_play(seller)
	m._place_on_foot(root.to_global(Vector3(0, 0.3, 3.0)))
	m.foot.visible = false   # o'yinchi kadrni to'smasin
	if "visible" in m.hud:
		m.hud.visible = false
	await m.get_tree().create_timer(2.0).timeout
	m.free_cam = true
	# xaridor ko'zi (peshtaxta oldi), yon, tepadan
	var views := [["xaridor", Vector3(0.3, 1.6, 2.2)], ["yon", Vector3(2.6, 1.4, -0.6)], ["tepa", Vector3(1.2, 3.2, 2.4)]]
	for v in views:
		for k in 2:
			m.cam.global_position = root.to_global(v[1])
			m.cam.look_at(seller.global_position + Vector3(0, 1.05, 0.25), Vector3.UP)
			m.cam.reset_physics_interpolation()
			await m.get_tree().create_timer(0.37 * (k + 1)).timeout
			var fn := "%s/gosht_%s_%d.png" % [out, v[0], k]
			await m._shot(fn)
			print("BAZAARSHOT ", fn, " anim=", (seller.get_meta("ap") as AnimationPlayer).current_animation)

## Qassob har doim chopsin (kadrda ish harakati ko'rinsin).
static func Humanoid_play(seller: Node3D) -> void:
	load("res://scripts/humanoid.gd").play(seller, "O_Qassob")
