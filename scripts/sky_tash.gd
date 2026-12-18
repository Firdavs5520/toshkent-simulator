extends ShaderMaterial
## Toshkent osmoni materiali: ProceduralSkyMaterial bilan bir xil xususiyat nomlari (main.gd ularni o'zgartiradi),
## qo'shimcha bulut, shamol, tog' va tun. Shader: scripts/shaders/sky_tash.gdshader.

var sky_top_color := Color(0.38, 0.45, 0.54):
	set(v): sky_top_color = v; set_shader_parameter("sky_top_color", v)
var sky_horizon_color := Color(0.65, 0.66, 0.68):
	set(v): sky_horizon_color = v; set_shader_parameter("sky_horizon_color", v)
var ground_bottom_color := Color(0.2, 0.17, 0.13):
	set(v): ground_bottom_color = v; set_shader_parameter("ground_bottom_color", v)
var ground_horizon_color := Color(0.65, 0.66, 0.68):
	set(v): ground_horizon_color = v; set_shader_parameter("ground_horizon_color", v)
var cloud_cover := 0.3:
	set(v): cloud_cover = v; set_shader_parameter("cloud_cover", v)
var night := 0.0:
	set(v): night = v; set_shader_parameter("night", v)
var mountains := 1.0:
	set(v): mountains = v; set_shader_parameter("mountains", v)
## bulutlar siljishi (osmon birligida); main.gd vaqt bilan suradi
var wind_off := Vector2.ZERO:
	set(v): wind_off = v; set_shader_parameter("wind_off", v)

func _init() -> void:
	shader = preload("res://scripts/shaders/sky_tash.gdshader")
