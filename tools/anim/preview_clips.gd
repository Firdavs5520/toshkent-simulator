extends SceneTree
## Klip kadrlari: har klipdan 5 ta kadr yonma-yon (yon va old tomondan), PNG ga.
## xvfb-run godot --path . -s tools/anim/preview_clips.gd -- <out_dir> <klip1,klip2,...>
const Humanoid = preload("res://scripts/humanoid.gd")

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if args.size() > 0 else "user://anim_prev"
	var names := (args[1] if args.size() > 1 else "O_Salom").split(",")
	var mode := args[2] if args.size() > 2 else "side"
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.78, 0.8, 0.83)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.62, 0.66)
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	w.add_child(sun)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	fl.mesh = pm
	w.add_child(fl)
	# peshtaxta (counter) 1.0 m balandlikda, 0.42 m oldinda
	var ct := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.9, 0.05, 0.8)
	ct.mesh = bm
	ct.position = Vector3(0, 1.0, 0.42 + 0.25)
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.55, 0.4, 0.3)
	ct.material_override = cm
	var cam := Camera3D.new()
	cam.fov = 40
	w.add_child(cam)
	var n := 5
	var people := []
	for i in n:
		var p := Humanoid.build(Color(0.1, 0.12, 0.14), Color(0.18, 0.22, 0.35), Color(0.8, 0.6, 0.46), Color(0.06, 0.045, 0.04), {"char": "ch42"})
		w.add_child(p)
		people.append(p)
	for nm in names:
		var counter: bool = nm in ["O_GiveDoc", "O_TakeCard", "O_CardTap", "O_Finger", "O_Sign"]
		for i in n:
			var p: Node3D = people[i]
			p.position = Vector3((i - 2) * 1.25, 0, 0) if mode == "front" else Vector3(0, 0, -(i - 2) * 1.25)
			p.rotation.y = 0.0
			var ap: AnimationPlayer = p.get_meta("ap")
			ap.playback_default_blend_time = 0.0
			ap.play(nm, 0.0)
			var ln: float = ap.current_animation_length
			ap.seek(ln * float(i) / float(n - 1) * 0.999, true)
			ap.pause()
			var pk := ""
			for pre in [["O_Kitob", "book"], ["O_Soyabon", "umbrella"], ["O_Muhr", "stamp"], ["O_Ziravor", "scoop"], ["O_OshKapgir", "ladle"], ["O_Kesish", "knife"], ["O_Supur", "broom"], ["O_NonQuchoq", "nonlar"], ["O_Qassob", "cleaver"], ["O_GilamQoq", "beater"], ["O_Patnis", "tray"], ["O_AravaItar", "arava"], ["O_Hassa", "hassa"], ["O_BenzinQuy", "nozzle"], ["O_OynaArt", "rag"], ["O_SomsaOl", "kosov"], ["O_Chelak", "chelak"], ["O_Gildirak", "balon"], ["O_YukOrt", "quti"], ["O_Velosiped", "velosiped"], ["O_Moped", "moped"], ["O_Rul", "rul"], ["O_Uzatma", "rul"], ["O_Kozgu", "rul"], ["O_Signal", "rul"]]:
				if nm.begins_with(pre[0]):
					pk = pre[1]
			Humanoid.prop(p, pk, pk != "")
			var old := p.get_node_or_null("Counter")
			if old:
				old.free()
			var sit: bool = nm.begins_with("O_Eat") or nm.begins_with("O_Non") or nm.begins_with("O_Choy") or nm.begins_with("O_Fotiha") or nm == "O_Chordona" or nm == "O_KitobSit" or nm == "O_Muhr" or nm == "O_Nard" or nm == "O_Yonbosh"
			if sit:
				var cr: bool = nm.ends_with("C") or nm == "O_Chordona" or nm == "O_Yonbosh"
				var c3 := ct.duplicate()
				c3.name = "Counter"
				p.add_child(c3)
				c3.mesh = BoxMesh.new()
				if cr:   # past xontaxta (0.37 m), odam so'ri yuzasida
					(c3.mesh as BoxMesh).size = Vector3(0.7, 0.04, 0.5)
					c3.position = Vector3(0, 0.355, 0.55)
				else:    # stol 0.75 m + kursi o'rindig'i 0.45 m
					(c3.mesh as BoxMesh).size = Vector3(0.7, 0.04, 0.5)
					c3.position = Vector3(0, 0.73, 0.62)
					var seat := c3.duplicate()
					(seat as MeshInstance3D).mesh = BoxMesh.new()
					((seat as MeshInstance3D).mesh as BoxMesh).size = Vector3(0.45, 0.04, 0.42)
					seat.position = Vector3(0, -0.29, -0.62)
					c3.add_child(seat)
			if counter:
				var c2 := ct.duplicate()
				c2.name = "Counter"
				c2.position = Vector3(0, 1.12, 0.55)
				(c2.mesh as BoxMesh).size = Vector3(0.9, 0.05, 0.8) if false else (c2.mesh as BoxMesh).size
				p.add_child(c2)
		if mode == "front":
			cam.position = Vector3(0, 1.25, 6.8)
			cam.look_at(Vector3(0, 0.95, 0))
		else:
			cam.position = Vector3(6.8, 1.25, 0)
			cam.look_at(Vector3(0, 0.95, 0))
		for k in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.save_png("%s/%s_%s.png" % [out, nm, mode])
		print("saved ", nm)
	quit()
