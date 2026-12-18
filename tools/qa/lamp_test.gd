extends Node3D
## Ko'cha chirog'i yorug'lik sinovi (Forward+): `godot --path . res://tools/qa/lamp_test.tscn`, MODE=omni|spot,
## E=12 R=22 AT=0.8 (spot sozlamasi), kadr /tmp/lamp_<MODE><E>.png. Asfalt, trotuar, devor va 3 ta chiroq 32 m oralig'ida, tun.
func _ready() -> void:
	var mode := OS.get_environment("MODE")
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.03, 0.07)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.22, 0.27, 0.42)
	env.ambient_light_energy = 1.3
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var road := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(12, 120); road.mesh = pm
	var rm := StandardMaterial3D.new(); rm.albedo_color = Color(0.2, 0.2, 0.21); rm.roughness = 0.85; road.material_override = rm
	add_child(road)
	for sx in [-1.0, 1.0]:
		var w := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(4, 0.22, 120); w.mesh = bm
		w.position = Vector3(sx * 8.0, 0.11, 0)
		var wm := StandardMaterial3D.new(); wm.albedo_color = Color(0.45, 0.43, 0.4); w.material_override = wm; add_child(w)
		var h := MeshInstance3D.new(); var hb := BoxMesh.new(); hb.size = Vector3(1, 9, 120); h.mesh = hb
		h.position = Vector3(sx * 13.0, 4.5, 0)
		var hm := StandardMaterial3D.new(); hm.albedo_color = Color(0.75, 0.7, 0.62); h.material_override = hm; add_child(h)
	for i in 3:
		var z := -32.0 * i
		var pole := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.08; cm.bottom_radius = 0.1; cm.height = 8.3
		pole.mesh = cm; pole.position = Vector3(6.6, 4.15, z); add_child(pole)
		var l: Light3D
		if mode == "omni":
			var o := OmniLight3D.new(); o.omni_range = 24.0; o.light_energy = 1.4; o.position = Vector3(6.6, 7.6, z); l = o
		else:
			var s := SpotLight3D.new(); s.rotation_degrees = Vector3(-90, 0, 0); s.spot_range = float(OS.get_environment("R")); s.spot_angle = 66.0
			s.spot_angle_attenuation = 0.7; s.spot_attenuation = float(OS.get_environment("AT")); s.light_energy = float(OS.get_environment("E")); s.position = Vector3(5.15, 8.35, z); l = s
		l.light_color = Color(1.0, 0.84, 0.62) if mode != "omni" else Color(1.0, 0.8, 0.55)
		add_child(l)
	var cam := Camera3D.new(); cam.fov = 65; add_child(cam)
	cam.position = Vector3(-2.5, 1.7, 14); cam.look_at(Vector3(1.5, 1.0, -50))
	for f in 20:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/lamp_%s%s.png" % [mode, OS.get_environment("E")])
	get_tree().quit()
