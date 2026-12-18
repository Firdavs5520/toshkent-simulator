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
var splash: GPUParticles3D   # yomg'ir tomchilari yerga tegib sachraydi (kamera atrofida)
var time_speed := 1.0 / 60.0   # soat / soniya
## Qor qoplami 0..1 (qor yog'sa asta to'planadi, keyin sekin eriydi) va fasl (0 bahor..3 qish).
var snow_cover := 0.0
var season_i := 1
var _forced := false
var _pushed := false
## Chaqmoq: 0..1 yorug'lik chaqnashi (main._set_daylight qo'shadi), keyin 0.4-3 s da momaqaldiroq ovozi.
var flash := 0.0
var _bolt_t := 6.0
var _boom_t := -1.0
var _flick := 0.0
## Toshkent (41.3° sh.k.): [chiqish, botish, peshin balandligi°] har fasl uchun (bahor/kuz = tengkunlik).
const SUN := {"Bahor": [6.3, 18.9, 52.0], "Yoz": [4.9, 19.9, 71.0], "Kuz": [6.6, 18.3, 45.0], "Qish": [7.9, 17.1, 26.0]}
const SEASONS := ["Bahor", "Yoz", "Kuz", "Qish"]
var _force_day := -1

func setup(m) -> void:
	main = m
	rain = _particles(Color(0.7, 0.75, 0.85, 0.5), Vector2(0.03, 0.7), Vector3(0, -28, 0), 4000)
	snow = _particles(Color(1, 1, 1, 0.9), Vector2(0.12, 0.12), Vector3(0.5, -2.5, 0.3), 3000)
	splash = _splashes()
	# sinov: --weather=Yomg'ir|Qor|Tuman|Ochiq, --season=Bahor|Yoz|Kuz|Qish (ob-havo qotib qoladi)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--weather="):
			set_weather(a.get_slice("=", 1))
			_forced = true
			if weather == "Qor":
				snow_cover = 1.0
			elif weather == "Yomg'ir":
				wet = 1.0
		elif a.begins_with("--season=") and SEASONS.has(a.get_slice("=", 1)):
			_force_day = SEASONS.find(a.get_slice("=", 1)) * 10 + 5
			main.state.day = _force_day
	_push_globals()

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

## Yerdagi sachrashlar: tekis halqa 0.3 s ichida kattalashib so'nadi.
func _splashes() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(14, 0, 14)
	pm.gravity = Vector3.ZERO
	pm.initial_velocity_min = 0.0
	pm.initial_velocity_max = 0.0
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.2))
	sc.add_point(Vector2(1, 1))
	var sct := CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	var g := Gradient.new()
	g.set_color(0, Color(0.85, 0.88, 0.92, 0.2))
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.16, 0.16)
	q.orientation = PlaneMesh.FACE_Y
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float ring = smoothstep(0.55, 0.8, r) * (1.0 - smoothstep(0.85, 1.0, r));
	ALBEDO = vec3(0.82, 0.86, 0.92);
	ALPHA = ring * COLOR.a;
}"""
	m.render_priority = 1
	q.material = m
	p.draw_pass_1 = q
	p.amount = 900
	p.lifetime = 0.3
	p.visibility_aabb = AABB(Vector3(-16, -2, -16), Vector3(32, 4, 32))
	p.emitting = false
	p.local_coords = false
	add_child(p)
	return p

func set_weather(w: String) -> void:
	if _forced:
		return
	weather = w
	rain.emitting = w in ["Yomg'ir", "Momaqaldiroq"]
	splash.emitting = rain.emitting
	snow.emitting = w == "Qor"
	_change_t = randf_range(180.0, 420.0)

func _lightning(delta: float) -> void:
	flash = maxf(0.0, flash - delta * 6.0)
	if _flick > 0.0:            # ikkinchi chaqnash (haqiqiy chaqmoq 2-3 marta yonadi)
		_flick -= delta
		if _flick <= 0.0:
			flash = 0.8
	if _boom_t >= 0.0:
		_boom_t -= delta
		if _boom_t < 0.0 and main.get("snd") != null and main.snd.has("thunder"):
			main.snd.play("thunder", randf_range(-6.0, 0.0), "Ambience", 0.12)
	if weather != "Momaqaldiroq":
		return
	_bolt_t -= delta
	if _bolt_t <= 0.0:
		_bolt_t = randf_range(7.0, 22.0)
		flash = 1.0
		_flick = randf_range(0.08, 0.16)
		_boom_t = randf_range(0.4, 3.0)

## Toshkent iqlimi: yozda deyarli yomg'ir yo'q, qor faqat qishda, bahorda yomg'ir ko'p, kuz/qish tongi tumanli.
static func pick_weather(season: String, r: float) -> String:
	var t: Array = {"Bahor": [0.55, 0.9, 0.97], "Yoz": [0.95, 0.98, 1.0], "Kuz": [0.7, 0.85, 1.0], "Qish": [0.5, 0.65, 0.8]}[season]
	if r < t[0]:
		return "Ochiq"
	if r < t[1]:
		return "Momaqaldiroq" if season == "Bahor" and r > t[1] - 0.06 else "Yomg'ir"   # bahorda ba'zan momaqaldiroq
	if r < t[2]:
		return "Tuman"
	return "Qor"

func season_name() -> String:
	return SEASONS[posmod(int(main.state.day) - 1, 40) / 10] if main and main.state else "Yoz"

## Quyosh balandligi -1..1 (0 = ufq): fasl bo'yicha chiqish/botish vaqti (qishda kun qisqa).
func sun_elev(h: float) -> float:
	var sp: Array = SUN[season_name()]
	var hh := fposmod(h - sp[0], 24.0)
	var day_len: float = sp[1] - sp[0]
	if hh <= day_len:
		return sin(hh / day_len * PI)
	return -sin((hh - day_len) / (24.0 - day_len) * PI)

## Tun koeffitsienti: 0 = kunduz, 1 = to'liq tun
func night_factor(h: float) -> float:
	return clampf(0.5 - sun_elev(h) * 2.5, 0.0, 1.0)

## Quyosh nurining burchagi (gradus, manfiy = pastga): qishda peshin 26°, yozda 71°.
func sun_angle(h: float) -> float:
	var sp: Array = SUN[season_name()]
	return -maxf(6.0, sun_elev(h) * float(sp[2]))

## Quyosh yo'nalishi (DirectionalLight yaw, gradus). O'yinda shimol = +Z, sharq = -X (build_city.proj):
## tongda sharqdan (yorug'lik +X ga), peshinda janubdan (+Z ga), kechqurun g'arbdan. Avval 35+(h-12)*8 edi: quyosh shimolda turardi.
func sun_yaw(h: float) -> float:
	var sp: Array = SUN[season_name()]
	var noon: float = (sp[0] + sp[1]) * 0.5
	return 180.0 - clampf(h - noon, -8.0, 8.0) * 15.0

## Yer/daraxt/tom shaderlari o'qiy oladigan global qiymatlar: season (0..3), snow_cover, wetness.
func _push_globals() -> void:
	var si := SEASONS.find(season_name())
	if si != season_i or not _pushed:
		_pushed = true
		if main.city and main.city.has_method("set_ariq_season"):
			main.city.set_ariq_season(SEASONS[si])     # faqat-xarita rejimida world_life o'chiq: ariq fasli shu yerdan
	season_i = si
	RenderingServer.global_shader_parameter_set("season", float(season_i))
	RenderingServer.global_shader_parameter_set("snow_cover", snow_cover)
	RenderingServer.global_shader_parameter_set("wetness", wet)

func _process(delta: float) -> void:
	SpikeLog.begin("weather:p")
	_sl_process(delta)
	SpikeLog.end()

func _sl_process(delta: float) -> void:
	if main == null or not main.running:
		return
	var st = main.state
	if _force_day > 0:
		st.day = _force_day     # start_game() state ni yangilaydi: sinov fasli saqlanib qolsin
	st.hour += delta * time_speed
	if st.hour >= 24.0:
		st.hour -= 24.0
		st.day += 1
	_change_t -= delta
	if _change_t <= 0.0:
		_change_t = randf_range(180.0, 420.0)
		set_weather(pick_weather(season_name(), randf()))
	var cam: Camera3D = main.cam
	rain.global_position = cam.global_position + Vector3(0, 14, 0)
	snow.global_position = cam.global_position + Vector3(0, 14, 0)
	var gy := Terrain.h(cam.global_position.x, cam.global_position.z)
	splash.global_position = Vector3(cam.global_position.x, gy + 0.06, cam.global_position.z)
	splash.visible = cam.global_position.y - gy < 25.0   # baland kamerada ko'rinmaydi
	_lightning(delta)
	wet = move_toward(wet, 1.0 if weather in ["Yomg'ir", "Momaqaldiroq"] else 0.0, delta * 0.05)
	# qor ~3 daqiqada qoplaydi, ~15 daqiqada eriydi (qishda sekinroq)
	var melt := 1.0 / (900.0 if season_name() != "Qish" else 2400.0)
	snow_cover = move_toward(snow_cover, 1.0 if weather == "Qor" else 0.0, delta * (1.0 / 180.0 if weather == "Qor" else melt))
	_push_globals()
	main.city.set_wet(wet)
