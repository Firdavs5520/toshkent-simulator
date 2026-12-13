extends Node3D
const SpikeLog = preload("res://scripts/spike_log.gd")
## Kun/tun sikli va ob-havo (ochiq, yomg'ir, qor, tuman).
## 1 o'yin soati = 1 real daqiqa.

var main
var weather := "Ochiq"
var wet := 0.0
var _change_t := 240.0
var rain: GPUParticles3D
var snow: GPUParticles3D
var time_speed := 1.0 / 60.0   # soat / soniya

func setup(m) -> void:
	main = m
	rain = _particles(Color(0.7, 0.75, 0.85, 0.5), Vector2(0.03, 0.7), Vector3(0, -28, 0), 4000)
	snow = _particles(Color(1, 1, 1, 0.9), Vector2(0.12, 0.12), Vector3(0.5, -2.5, 0.3), 3000)

func _particles(c: Color, size: Vector2, grav: Vector3, amount: int) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(30, 1, 30)
	pm.gravity = grav
	pm.direction = Vector3(0, -1, 0)
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 3.0
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = size
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	q.material = m
	p.draw_pass_1 = q
	p.amount = amount
	p.lifetime = 1.4 if grav.y < -10.0 else 9.0
	p.visibility_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 60, 80))
	p.emitting = false
	p.local_coords = false
	add_child(p)
	return p

func set_weather(w: String) -> void:
	weather = w
	rain.emitting = w == "Yomg'ir"
	snow.emitting = w == "Qor"
	_change_t = randf_range(180.0, 420.0)

## Tun koeffitsienti: 0 = kunduz, 1 = to'liq tun
func night_factor(h: float) -> float:
	var elev := sin((h - 6.0) / 12.0 * PI)   # 6:00 da chiqadi, 18:00 da botadi
	return clampf(0.5 - elev * 2.5, 0.0, 1.0)

func sun_angle(h: float) -> float:
	return -maxf(8.0, sin((h - 6.0) / 12.0 * PI) * 70.0)

func _process(delta: float) -> void:
	SpikeLog.begin("weather:p")
	_sl_process(delta)
	SpikeLog.end()

func _sl_process(delta: float) -> void:
	if main == null or not main.running:
		return
	var st = main.state
	st.hour += delta * time_speed
	if st.hour >= 24.0:
		st.hour -= 24.0
		st.day += 1
	_change_t -= delta
	if _change_t <= 0.0:
		var r := randf()
		set_weather("Ochiq" if r < 0.55 else ("Yomg'ir" if r < 0.75 else ("Tuman" if r < 0.9 else "Qor")))
	var cam: Camera3D = main.cam
	rain.global_position = cam.global_position + Vector3(0, 14, 0)
	snow.global_position = cam.global_position + Vector3(0, 14, 0)
	wet = move_toward(wet, 1.0 if weather == "Yomg'ir" else 0.0, delta * 0.05)
	main.city.set_wet(wet)
