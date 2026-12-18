extends Node3D
## Vauv 11: kino kadridagi DOF ni Forward+ (Vulkan) da tekshirish, shahar yuklanmaydi.
## Run: VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json godot --path . --resolution 1600x900 res://tools/qa/dof_shot.tscn
## -> /tmp/dof/dof_off.png, /tmp/dof/dof_on.png (cinema._apply_dof bilan, fokus masjidda)

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sky.sky_material = sm
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-20, 70, 0)
	sun.light_color = Color(1.0, 0.82, 0.6)
	sun.shadow_enabled = true
	add_child(sun)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2000, 2000)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.7, 0.68, 0.64)
	g.material_override = gm
	add_child(g)
	var lm := (load("res://assets/bldkit/lm_hazrati_imom.glb") as PackedScene).instantiate() as Node3D
	add_child(lm)
	# yaqin o'rindiq o'rnida quti va uzoqdagi minoralar (fon xiraligini ko'rish uchun)
	for p in [Vector3(-3, 0.5, 70), Vector3(-2, 0.5, 62), Vector3(70, 15, -150), Vector3(-75, 25, -300), Vector3(95, 35, -600)]:
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.6, p.y * 2.0, 1.6) if p.y > 1.0 else Vector3(1.8, 0.9, 0.6)
		b.mesh = bm
		b.position = p
		add_child(b)
	var cam := Camera3D.new()
	cam.fov = 48.0
	add_child(cam)
	cam.position = Vector3(-1, 1.7, 75)
	cam.look_at(Vector3(0, 10, 0), Vector3.UP)
	cam.make_current()
	DirAccess.make_dir_recursive_absolute("/tmp/dof")
	for i in 30:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/dof/dof_off.png")
	var stub := Node.new()
	var sc := GDScript.new()
	sc.source_code = "extends Node\nvar settings = {\"data\": {\"quality\": 3}}\nvar cam\n"
	sc.reload()
	stub.set_script(sc)
	stub.set("cam", cam)
	var cin = load("res://scripts/cinema.gd").new()
	cin.main = stub
	cin._apply_dof(cam, cam.global_position.distance_to(Vector3(0, 10, 0)))
	print("DOF attrs=", cam.attributes, " far=", cin._dof.dof_blur_far_distance, " near=", cin._dof.dof_blur_near_enabled)
	for i in 30:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/dof/dof_on.png")
	# yaqin kadr: fokus 13 m dagi qutida (yaqin + uzoq xiralik)
	cin._apply_dof(cam, 13.0)
	for i in 30:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/dof/dof_close.png")
	cin._dof.dof_blur_amount = 0.12
	cin._apply_dof(cam, 6.0)
	for i in 30:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/dof/dof_strong.png")
	print("DOF shots ok")
	get_tree().quit()
