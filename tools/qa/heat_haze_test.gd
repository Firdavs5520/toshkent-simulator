# Forward+ check: heat haze node on/off, near pixels must be unchanged. env ON=0/1
extends Node3D
var main_stub
class Stub extends Node:
	var interiors = null
	var weather
	var state
	var nt := 0.0
	var gfx_q := 2
class W extends RefCounted:
	var weather := "Ochiq"
	func season_name(): return "Yoz"
class S extends RefCounted:
	var hour := 14.0
func _ready():
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new(); env.sky.sky_material = ProceduralSkyMaterial.new()
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 30, 0); add_child(sun)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(6000, 6000); g.mesh = pm
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.6, 0.55, 0.45); g.material_override = m; add_child(g)
	for i in 30:
		var b := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(8, 6 + i % 5 * 3, 8); b.mesh = bm
		b.position = Vector3((i % 6 - 3) * 25, bm.size.y / 2, -20 - i * 40); add_child(b)
	var cam := Camera3D.new(); cam.far = 4000; cam.position = Vector3(0, 2, 0); add_child(cam)
	cam.current = true
	var st := Stub.new(); st.weather = W.new(); st.state = S.new(); add_child(st)
	if OS.get_environment("ON") == "1":
		cam.add_child(load("res://scripts/heat_haze.gd").new(st))
	for i in 20: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/hzt/on%s.png" % OS.get_environment("ON"))
	get_tree().quit()
