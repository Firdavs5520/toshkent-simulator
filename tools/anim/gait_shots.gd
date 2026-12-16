extends SceneTree
## O'yinchi yurishi: haqiqiy on_foot.gd boshqaruvchisi, tik turish -> yurish -> yugurish -> orqaga burilish -> to'xtash.
## Har bo'lakda tayanch oyoqning yerda sirpanishi (m/s) chiqadi va kadr varag'i PNG ga yoziladi.
## xvfb-run godot --path . -s tools/anim/gait_shots.gd -- <out.png>
const OnFoot = preload("res://scripts/on_foot.gd")
# [nom, soniya, up, run, orqaga]
const PLAN := [["turish", 0.6, false, false, false], ["yurish", 2.4, true, false, false], ["yugurish", 2.4, true, true, false],
	["burilish", 1.4, true, true, true], ["to'xtash", 1.2, false, false, true]]

func _init() -> void:
	var out := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "/tmp/gait.png"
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
	# yer: 0.5 m chiziqli, oyoq sirpanishi ko'rinsin
	var fl := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(200, 1, 200)
	cs.shape = bs
	cs.position.y = -0.5
	fl.add_child(cs)
	w.add_child(fl)
	for i in 160:
		var st := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(0.25, 40)
		st.mesh = pm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.35, 0.36, 0.38) if i % 2 == 0 else Color(0.62, 0.63, 0.64)
		st.material_override = m
		st.position = Vector3(0, 0.001, -10 + i * 0.25)
		st.rotation.y = PI / 2
		w.add_child(st)
	var foot: CharacterBody3D = OnFoot.new()
	w.add_child(foot)
	var cam := Camera3D.new()
	cam.fov = 40
	w.add_child(cam)
	var sk: Skeleton3D = foot.model.find_child("Skeleton3D", true, false)
	# animatsiya kadr vaqti bilan emas, aynan dt bilan yursin (xvfb sekin chizadi)
	var ap: AnimationPlayer = foot.model.get_meta("ap")
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	# FootIK (oyoq qadash) natijasi faqat skeleton_updated da o'qiladi
	var fp := {"l": Vector3.ZERO, "r": Vector3.ZERO}
	sk.skeleton_updated.connect(func():
		fp["l"] = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("foot_l")).origin
		fp["r"] = sk.global_transform * sk.get_bone_global_pose(sk.find_bone("foot_r")).origin)
	var frames := []
	var dt := 1.0 / 60.0
	var k := 0
	var yaw := 0.0
	for seg in PLAN:
		var slide := 0.0
		var sn := 0
		var prev_a := {}
		var prev_w := {}
		var n := int(seg[1] / dt)
		for f in n:
			if seg[4]:
				yaw = PI
			await physics_frame   # move_and_slide fizika qadamida chaqirilsin (aks holda kadr vaqtini oladi)
			foot.walk(dt, {"up": seg[2], "down": false, "left": false, "right": false, "run": seg[3], "jump": false}, yaw)
			ap.advance(dt)
			# tayanch oyoqni animatsiyaning o'zidan aniqlaymiz: yerga yaqin (to'piq < 0.16) va orqaga yuradi
			sk.force_update_all_bone_transforms()
			var al := sk.get_bone_global_pose(sk.find_bone("foot_l")).origin
			var ar := sk.get_bone_global_pose(sk.find_bone("foot_r")).origin
			await process_frame
			for b in ["l", "r"]:
				var a: Vector3 = al if b == "l" else ar
				var g: Vector3 = fp[b]
				if prev_a.has(b) and a.y < 0.16 and a.z < prev_a[b].z and foot.speed > 0.2:
					slide += Vector2(g.x - prev_w[b].x, g.z - prev_w[b].z).length() / dt
					sn += 1
				prev_a[b] = a
				prev_w[b] = g
			var c := foot.global_position
			cam.global_position = c + Vector3(-4.2, 1.1, 0)
			cam.look_at(c + Vector3(0, 0.9, 0))
			k += 1
			if k % 9 == 0 and frames.size() < 40:
				await RenderingServer.frame_post_draw
				var im := root.get_viewport().get_texture().get_image()
				im.resize(im.get_width() / 3, im.get_height() / 3)
				frames.append(im)
		print("SLIDE %s tezlik=%.2f sirpanish=%.2f m/s" % [seg[0], foot.speed, slide / maxf(sn, 1)])
	var fw: int = frames[0].get_width()
	var fh: int = frames[0].get_height()
	var cols := 8
	var sheet := Image.create(fw * cols, fh * ceili(frames.size() / float(cols)), false, frames[0].get_format())
	for i in frames.size():
		sheet.blit_rect(frames[i], Rect2i(0, 0, fw, fh), Vector2i((i % cols) * fw, (i / cols) * fh))
	sheet.save_png(out)
	print("SHEET ", out, " ", frames.size())
	quit()
