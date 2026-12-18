## Quyosh nurlari ("vauv" 6): minora, daraxt va binolar orasidan tushgan nur tasmalari. main.gd kameraga qo'shadi.
## O'rta sifatdan yuqorida, ochiq havoda, kunduzi; oltin soatda eng kuchli. SDFGI/hajmli tumanga bog'liq emas.
extends MeshInstance3D

var main: Node

func _init(m: Node) -> void:
	main = m
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mesh = q
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/shaders/sun_shafts.gdshader")
	mat.render_priority = 126
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384.0
	position = Vector3(0, 0, -1)
	visible = false

## Kuch: quyosh balandligi (oltin soat), havo, qarash. Test qilinadigan sof funksiya.
static func amount(golden: float, night: float, wx: String, look: float, sun_up: float) -> float:
	if night > 0.6 or sun_up <= 0.0:
		return 0.0
	var w := 1.0 if wx == "Ochiq" else 0.0          # bulut/yomg'irda quyosh ko'rinmaydi
	var face := smoothstep(0.05, 0.7, look)          # quyoshga qarab turganda
	return lerpf(0.16, 0.6, golden) * w * face * (1.0 - night) * smoothstep(0.0, 0.05, sun_up)

func _process(_d: float) -> void:
	var cam := get_parent() as Camera3D
	var inside: bool = main.interiors != null and main.interiors.inside != ""
	if cam == null or main.sun == null or main.weather == null or inside or int(main.gfx_q) < 1 \
			or cam.projection != Camera3D.PROJECTION_PERSPECTIVE:
		visible = false
		return
	var to_sun: Vector3 = main.sun.global_basis.z          # quyosh tomon (nur teskarisi)
	var fwd := -cam.global_basis.z
	var a := amount(float(main.golden), float(main.nt), String(main.weather.weather), fwd.dot(to_sun), to_sun.y)
	visible = a > 0.01
	if not visible:
		return
	var vp := cam.get_viewport().get_visible_rect().size
	var sp := cam.unproject_position(cam.global_position + to_sun * 1000.0)
	var mat := material_override as ShaderMaterial
	mat.set_shader_parameter("sun_uv", sp / vp)
	mat.set_shader_parameter("strength", a)
	mat.set_shader_parameter("aspect", vp.x / maxf(vp.y, 1.0))
	mat.set_shader_parameter("shaft_col", Color(main.sun.light_color).lerp(Color(1.0, 0.96, 0.88), 0.3))
