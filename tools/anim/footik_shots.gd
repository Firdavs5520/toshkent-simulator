extends SceneTree
## FootIK tekshiruvi: odam zina pog'onasi chetida (o'ng oyoq pastda, chap oyoq tepada) va qiyalikda.
## Oyoq to'piqlari yerdan qancha balandda turishini chiqaradi, oldin/keyin rasm saqlaydi.
## xvfb-run godot --path . -s tools/anim/footik_shots.gd -- <out_dir>
const Humanoid = preload("res://scripts/humanoid.gd")

var bodies := []

func _box(w: Node3D, size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.62, 0.6, 0.56)
	mi.material_override = m
	sb.add_child(mi)
	sb.position = pos
	sb.rotation = rot
	w.add_child(sb)

func _person(w: Node3D, pos: Vector3, ik: bool) -> CharacterBody3D:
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
	cb.position = pos
	w.add_child(cb)
	Humanoid.play(p, "Idle")
	if ik:
		FootIK.attach(p, cb)
	cb.set_meta("model", p)
	bodies.append(cb)
	return cb

func _physics(_d: float) -> void:
	pass

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "/tmp/footik"
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_color = Color(0.78, 0.8, 0.83)
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.62, 0.66)
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	w.add_child(sun)
	_box(w, Vector3(30, 0.2, 30), Vector3(0, -0.1, 0))
	# pog'onalar: x>=0 tomon 0.17 m baland (ikki joyda: IKsiz va IK bilan)
	for xc in [0.0, 2.0]:
		_box(w, Vector3(1.2, 0.17, 1.2), Vector3(xc + 0.6, 0.085, 0))
	# qiyalik 14 gradus
	_box(w, Vector3(3.0, 0.2, 1.4), Vector3(8.0, 0.25, 0), Vector3(0, 0, deg_to_rad(14)))
	_person(w, Vector3(0.02, 0.4, 0), false)
	_person(w, Vector3(2.02, 0.4, 0), true)
	_person(w, Vector3(8.0, 1.0, 0), true)
	for i in 90:
		for cb in bodies:
			(cb as CharacterBody3D).velocity.y -= 14.0 / 60.0
			(cb as CharacterBody3D).move_and_slide()
		await physics_frame
	for cb in bodies:
		var p: Node3D = cb.get_meta("model")
		var sk: Skeleton3D = p.find_child("Skeleton3D", true, false)
		var o := "%s floor=%s root_y=%.3f" % [cb.name, cb.is_on_floor(), cb.global_position.y]
		for s in ["l", "r"]:
			var g := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("foot_" + s)).origin
			var bl := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("ball_" + s)).origin
			o += " ankle_%s=(%.2f, %.3f) ball_y=%.3f" % [s, g.x, g.y, bl.y]
		print("FOOT ", ["noIK_step", "IK_step", "IK_slope"][bodies.find(cb)], " ", o)
	var cam := Camera3D.new()
	cam.fov = 35
	w.add_child(cam)
	for shot in [["steps", Vector3(1.0, 0.45, 0.0), Vector3(0, 0.3, 4.2)], ["slope", Vector3(8.0, 0.7, 0), Vector3(0, 0.3, 3.2)]]:
		cam.position = shot[1] + shot[2]
		cam.look_at(shot[1])
		for k in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/footik_%s.png" % [out, shot[0]])
	print("FOOTIK DONE")
	quit()
