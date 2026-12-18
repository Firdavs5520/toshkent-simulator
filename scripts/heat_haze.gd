## Yozgi issiq havo titrashi + uzoq chang (12-18 ro'yxat 17). main.gd kameraga qo'shadi.
## Faqat ochiq havoda, kunduzi, tashqarida; o'rta sifatdan yuqorida (past sifatda to'liq ekran nusxasi yo'q).
extends MeshInstance3D

var main: Node
var _t := 0.0
var _ok := true

func _init(m: Node) -> void:
	main = m
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mesh = q
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/shaders/heat_haze.gdshader")
	mat.render_priority = 127
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384.0
	position = Vector3(0, 0, -1)
	visible = false
	# GL compat da ekran nusxasi butun sahnani oqartiradi (bulutda tekshirildi): u yerda o'chiq
	_ok = RenderingServer.get_current_rendering_method() != "gl_compatibility"

## Soat va fasl bo'yicha kuch: yozda 11-18 titraydi, chang esa yoz/kuz kunduzi
static func amounts(season: String, wx: String, hour: float, night: float) -> Vector2:
	if wx != "Ochiq":
		return Vector2.ZERO
	var day := 1.0 - night
	var mid := smoothstep(10.0, 13.0, hour) * (1.0 - smoothstep(17.5, 19.5, hour))
	var heat: float = {"Yoz": 1.0, "Bahor": 0.25}.get(season, 0.0) * mid * day
	var dust: float = {"Yoz": 0.9, "Kuz": 0.45, "Bahor": 0.3}.get(season, 0.0) * day
	return Vector2(heat, dust)

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	var cam: Camera3D = get_parent()
	var inside: bool = main.interiors != null and main.interiors.inside != ""
	var a := Vector2.ZERO
	if main.weather and main.state and not inside and cam.projection == Camera3D.PROJECTION_PERSPECTIVE and int(main.gfx_q) >= 1 and _ok:
		a = amounts(main.weather.season_name(), main.weather.weather, float(main.state.hour), float(main.nt))
	visible = a.x + a.y > 0.01
	material_override.set_shader_parameter("heat", a.x)
	material_override.set_shader_parameter("dust", a.y)
