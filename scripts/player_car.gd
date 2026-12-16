extends CharacterBody3D
## O'yinchi mashinasi: arkada fizikasi, yoqilg'i, shikastlanish, salon.

const CarFactory = preload("res://scripts/car_factory.gd")
const Humanoid = preload("res://scripts/humanoid.gd")
const VehicleDyn = preload("res://scripts/vehicle_dyn.gd")
const CarDamage = preload("res://scripts/car_damage.gd")

var spec: Dictionary
var idx := 0
var model: Node3D
var interior: Node3D
var v := 0.0
var steer := 0.0
var heading := 0.0
var bump := 0.0
var last_impact := 0.0     # oxirgi zarba kuchi (m/s)
var shape: CollisionShape3D
var head_light: SpotLight3D
var smoke: GPUParticles3D
var power := 1.0
var flat := false        # shina yorilgan (342)
var grip := 1.0          # yo'l ilashuvi: 1 quruq, 0.5 muz (53, 99)
var nitro_have := false  # tuningda nitro (79)
var nitro := 1.0         # 0..1 zaxira
var nitro_on := false
var driving := false
var dyn = VehicleDyn.new()   # fizika holati
var assist = null            # driving_assist.gd (main beradi)
var dmg_pull := 0.0          # urilgandan keyin rul tortishi
var hit_dir := Vector3.ZERO
var tune_engine := 0
var surf_k := 1.0            # yo'l qoplamasi tutishi (1 asfalt), 0.3 s da yangilanadi
var surf_name := "asfalt"
var _surf_t := 0.0
## Shina turi (1049): "yozgi", "qishki", "eski". Qorda yozgi/eski shina ko'p sirpanadi.
var tyre := "yozgi"
var rough := 0.0             # yo'l notekisligi 0..1 (1051): tosh yo'l, tuproq, chuqurlar
var _bump_d := 0.0
var _crank := 0.0            # shikastlangan motorni qayta o't oldirish (gaz bosib turiladi)
var tail_light: OmniLight3D   # orqa qizil: tormozda yorqin, kechasi xira
var lamp_f: Array[OmniLight3D] = []   # fara oynasini yorituvchi kichik chiroqlar
var lamp_r: Array[OmniLight3D] = []
var ao_blob: MeshInstance3D   # mashina ostidagi yumshoq soya dog'i (AO)

func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	shape = CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	add_child(shape)
	head_light = SpotLight3D.new()
	head_light.spot_range = 70.0
	head_light.spot_angle = 32.0
	head_light.light_energy = 0.0
	head_light.position = Vector3(0, 1.0, 2.0)
	head_light.rotation.y = PI
	head_light.rotation.x = -0.12
	add_child(head_light)
	head_light.visible = false
	tail_light = OmniLight3D.new()
	tail_light.light_color = Color(1.0, 0.08, 0.04)
	tail_light.omni_range = 2.6
	tail_light.light_energy = 0.0
	tail_light.shadow_enabled = false
	add_child(tail_light)
	smoke = GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 2.0
	pm.gravity = Vector3(0, 0.5, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	smoke.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.8, 0.8)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.25, 0.25, 0.25, 0.5)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	q.material = sm
	smoke.draw_pass_1 = q
	smoke.amount = 24
	smoke.lifetime = 2.0
	smoke.emitting = false
	smoke.position = Vector3(0, 1.0, 1.6)
	add_child(smoke)

func set_spec(i: int, tuning: Dictionary, extra := "") -> void:
	idx = i
	spec = CarFactory.SPECS[i]
	if model:
		model.queue_free()
	if interior:
		interior.queue_free()
	model = CarFactory.build(spec, false, extra, tuning)
	add_child(model)
	var body0: Node = model.get_node("Body").get_child(0) if model.get_node("Body").get_child_count() > 0 else null
	cabin = body0.get_meta("cabin", {}) if body0 else {}
	if spec.get("two", false):
		_add_rider()
	elif not cabin.is_empty():
		_add_driver()
	interior = CarFactory.build_real_interior(cabin) if not cabin.is_empty() else CarFactory.build_interior(spec)
	if not cabin.is_empty():
		# salon ichi qorong'i bo'lmasin: yumshoq to'ldiruvchi yorug'lik (faqat salon kamerasida)
		var fill := OmniLight3D.new()
		fill.position = Vector3(0, float(Vector3(cabin["eye"]).y) + 0.1, float(Vector3(cabin["eye"]).z) + 0.2)
		fill.omni_range = 1.9
		fill.light_energy = 0.55
		fill.light_color = Color(1.0, 0.96, 0.9)
		fill.shadow_enabled = false
		interior.add_child(fill)
	interior.visible = false
	add_child(interior)
	refresh_damage.call_deferred()
	power = 1.0 + 0.08 * float(tuning.get("engine", 0))
	tune_engine = int(tuning.get("engine", 0))
	dyn.setup(spec, power)
	dyn.reset()
	head_light.light_color = tuning.get("lamp", Color(1.0, 0.97, 0.9))
	head_light.position = Vector3(0, 0.72, float(spec["L"]) / 2.0 + 0.05)
	if ao_blob == null:
		ao_blob = MeshInstance3D.new()
		ao_blob.mesh = PlaneMesh.new()
		ao_blob.material_override = _ao_mat()
		ao_blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ao_blob.position.y = 0.03
		add_child(ao_blob)
	(ao_blob.mesh as PlaneMesh).size = Vector2(float(spec["W"]) + 0.35, float(spec["L"]) + 0.3)
	for l in lamp_f + lamp_r:
		l.queue_free()
	lamp_f.clear()
	lamp_r.clear()
	var lp: Dictionary = model.get_meta("lamps", {})
	for side in ["front", "rear"]:
		if lp.has(side):
			for sx in [-1.0, 1.0]:
				var o := OmniLight3D.new()
				var q: Vector3 = lp[side]
				o.position = Vector3(q.x * sx, q.y, q.z)
				o.omni_range = 0.3
				o.light_energy = 0.0
				o.shadow_enabled = false
				o.light_color = Color(1.0, 0.95, 0.85) if side == "front" else Color(1.0, 0.1, 0.05)
				add_child(o)
				(lamp_f if side == "front" else lamp_r).append(o)
	tail_light.position = Vector3(0, 0.55, -float(spec["L"]) / 2.0 - 0.5)   # yerga tushadi, kuzovni qizilga bo'yamaydi
	(shape.shape as BoxShape3D).size = Vector3(spec["W"], 1.2, spec["L"])
	shape.position = Vector3(0, 0.9, 0)

func forward() -> Vector3:
	return Vector3(sin(heading), 0, cos(heading))

## Ikki g'ildirakli transportda haydovchi ko'rinadi (o'yinchi kiyimida).
var rider_shirt := Color(0.1, 0.12, 0.14)
var rider_pants := Color(0.18, 0.22, 0.35)
func _add_rider() -> void:
	var h := Humanoid.build(rider_shirt, rider_pants)
	var kind: String = spec["shape"]
	var sit := kind in ["moto", "scooter", "bike"]
	h.position = Vector3(0, 0.0 if not sit else -0.42, -0.25 if sit else -0.05)
	Humanoid.play(h, "Driving" if sit else "Idle")
	if kind in ["moto", "scooter"]:
		var hm := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.3
		hm.mesh = sm
		hm.material_override = CarFactory.paint(Color(0.1, 0.1, 0.12) if kind == "moto" else Color(0.95, 0.95, 0.95))
		hm.position = Vector3(0, 0.1, 0)
		(h.get_meta("head") as Node3D).add_child(hm)
	h.name = "Rider"
	model.get_node("Body").add_child(h)

## Haydovchi (o'yinchi) mashina ichida o'tiradi: oynadan ko'rinadi, qo'llar rulda.
var cabin := {}
var driver: Node3D
func _add_driver() -> void:
	driver = Humanoid.build(rider_shirt, rider_pants, Color(0.8, 0.6, 0.46), Color(0.06, 0.045, 0.04), {"hair_len": 0.5, "beard": 0.2, "long_sleeve": true})
	driver.name = "Driver"
	driver.position = Vector3(cabin["hip"]) - Vector3(0, 0.58, -0.04)
	Humanoid.play(driver, "M_Driving")
	var bm: ShaderMaterial = (driver.get_meta("body_mat") if driver.has_meta("body_mat") else null)
	if bm:
		bm.set_shader_parameter("cut_y", float(Vector3(cabin["hip"]).y) - 0.3)
	driver.visible = false
	model.get_node("Body").add_child(driver)

## Haydovchini o'yinchining joriy kiyimidagi nusxa bilan almashtiradi.
func set_driver_model(m: Node3D) -> void:
	if cabin.is_empty() or is_two():
		m.free()
		return
	if driver:
		driver.queue_free()
	driver = m
	driver.name = "Driver"
	driver.position = Vector3(cabin["hip"]) - Vector3(0, 0.58, -0.04)
	Humanoid.play(driver, "M_Driving")
	var bm: ShaderMaterial = (driver.get_meta("body_mat") if driver.has_meta("body_mat") else null)
	if bm:
		bm.set_shader_parameter("cut_y", float(Vector3(cabin["hip"]).y) - 0.3)
	model.get_node("Body").add_child(driver)
	driver.visible = driving and not interior.visible

func show_driver(on: bool) -> void:
	if driver:
		driver.visible = on

func set_rider(shirt: Color, pants: Color) -> void:
	rider_shirt = shirt
	rider_pants = pants

func is_two() -> bool:
	return bool(spec.get("two", false))

func set_interior(on: bool) -> void:
	if is_two():
		on = false
	interior.visible = on
	if driver:
		driver.visible = driving and not on
	# kuzov ko'rinib turadi: ichkaridan kapot va oynalar ko'rinadi

## Qaytaradi: sarflangan yoqilg'i (litr). Fizika vehicle_dyn.gd da, yordamchilar driving_assist.gd da.
func drive(delta: float, inp: Dictionary, fuel: float, health: float) -> float:
	var mx: float = dyn.top
	if health <= 0.0:
		mx = 3.0
	elif health < 30.0:
		mx *= 0.7
	if flat:
		mx *= 0.5
	# nitro: Shift bosilganda 4 soniyagacha
	nitro_on = nitro_have and inp.get("run", false) and inp["up"] and nitro > 0.0 and v > 3.0
	var base_acc: float = dyn.acc
	if nitro_on:
		nitro = maxf(0.0, nitro - delta / 4.0)
		mx *= 1.3
		dyn.acc = base_acc * 1.8
	else:
		nitro = minf(1.0, nitro + delta / 20.0)
	# kiritish: geympad bosim kuchi (50), klaviatura 0/1
	var thr: float = float(inp.get("thr", 1.0 if inp["up"] else 0.0))
	var brk: float = float(inp.get("brk", 1.0 if inp["down"] else 0.0))
	var st: float = float(inp.get("st", (1.0 if inp["left"] else 0.0) - (1.0 if inp["right"] else 0.0)))
	if flat:
		st += 0.18 * minf(1.0, absf(v) / 8.0)   # yorilgan shina tortadi
	if dmg_pull != 0.0:
		st += dmg_pull * minf(1.0, absf(v) / 10.0)   # urilgan old g'ildirak bir tomonga tortadi (76)
	var d_in := {"thr": thr, "brk": brk, "st": st, "hb": bool(inp["hb"]), "analog": bool(inp.get("analog", false))}
	if assist != null:
		d_in = assist.filter(self, d_in, delta)
	dyn.v = v
	_engine_fault(delta, health, thr)
	_surface(delta)
	var turn: float = dyn.step(delta, d_in, {"grip": grip * surf_k, "mx": mx, "cut": fuel <= 0.0})
	dyn.acc = base_acc
	v = dyn.v
	steer = dyn.steer
	heading += turn * delta
	rotation.y = heading
	var fwd := forward()
	var left := Vector3(cos(heading), 0, -sin(heading))
	var pre := v
	velocity = fwd * v + left * dyn.vl
	move_and_slide()
	last_impact = 0.0
	if get_slide_collision_count() > 0:
		var n := get_slide_collision(0).get_normal()
		var head_on := -fwd.dot(n) * signf(pre)
		if head_on > 0.55 and absf(pre) > 4.0:
			v = -pre * 0.25
			bump = 0.5
			last_impact = absf(pre) * head_on
			hit_dir = n
		else:
			v = get_real_velocity().dot(fwd)
		dyn.vl *= 0.5
		dyn.v = v
	position.y = 0.0
	position.x = clampf(position.x, -bound, bound)
	position.z = clampf(position.z, -bound, bound)
	var sp := absf(v)
	_bumps(delta, sp)
	if is_two():
		model.rotation.z = lerpf(model.rotation.z, -steer * minf(1.0, sp / maxf(dyn.top, 1.0)) * 0.42, minf(1.0, delta * 6.0))
		model.rotation.x = 0.0
	else:
		model.rotation.z = dyn.roll
		model.rotation.x = dyn.pitch
	_road_bumps(delta, fwd, left)
	for w in model.get_meta("wheels"):
		(w[1] as Node3D).rotation.x += (0.0 if dyn.locked else v) * delta / 0.34
		if w[2]:
			(w[0] as Node3D).rotation.y = steer * 0.5
	if model.has_meta("steer_node"):
		(model.get_meta("steer_node") as Node3D).rotation.z = -steer * 1.4
	if interior.visible:
		var sw := interior.get_node("Steer") as Node3D
		sw.rotation.z = -steer * 1.4
		(interior.get_node("Speedo") as Label3D).text = "%d km/soat\n%.0f L" % [int(sp * 3.6), fuel]
	smoke.emitting = health < 30.0
	_lights(delta, brk)
	if spec.get("rent", false):
		return 0.0
	var used: float = dyn.fuel_used(delta)
	if nitro_on:
		used *= 1.6
	if tune_engine > 0:
		used *= 1.0 + 0.06 * float(tune_engine)   # kuchaytirilgan motor ko'p yeydi (87)
	return used

func idle(delta: float) -> void:
	v = move_toward(v, 0.0, 10.0 * delta)
	dyn.v = v
	dyn.vl = 0.0
	dyn.thr = 0.0
	smoke.emitting = false
	_lights(delta, 0.0)

## Xarita chegarasi (eski shahar 492 m; haqiqiy xaritada main.gd kattalashtiradi).
var bound := 492.0

func reset_to(p: Vector3, h: float) -> void:
	position = p
	heading = h
	rotation.y = h
	v = 0.0
	dyn.reset()

## Saqlangan kuzov shikastini (botiq, tirnalish, oyna yorig'i) modelga qo'yadi; ta'mirdan keyin ham chaqiriladi.
func refresh_damage() -> void:
	var m = get_tree().current_scene if is_inside_tree() else null
	if m == null or m.get("state") == null or bool(m.get("temp_vehicle")):
		CarDamage.apply(model, {})
		return
	CarDamage.apply(model, m.state.parts.get(m.state.car, {}))

## Faralar: kechasi, yomg'ir/tuman/qorda o'zi yonadi; tormozda orqa chiroq yorqinlashadi.
func _lights(delta: float, brk: float) -> void:
	var m = get_tree().current_scene if is_inside_tree() else null
	var nt := 0.0
	var w := ""
	if m != null:
		nt = float(m.get("nt")) if m.get("nt") != null else 0.0
		var wx = m.get("weather")
		if wx != null and wx.get("weather") != null:
			w = String(wx.weather)
	var on := lights_on(nt, w)
	var bh := 0
	var bt := 0
	if m != null and m.get("state") != null and not bool(m.get("temp_vehicle")):
		var pd: Dictionary = m.state.parts.get(m.state.car, {})
		bh = int(pd.get("hl", 0))
		bt = int(pd.get("tl", 0))
	head_light.visible = on or head_light.light_energy > 0.05   # HUD "fara" belgisi shundan o'qiydi
	head_light.light_energy = move_toward(head_light.light_energy, (2.6 * (1.0 - bh * 0.5)) if on else 0.0, delta * 8.0)
	var tgt := (1.6 if brk > 0.1 else 0.0) + (0.35 if on else 0.0)
	tail_light.light_energy = move_toward(tail_light.light_energy, tgt * (1.0 - bt * 0.5), delta * 20.0)
	var hk := 1.0 / (1.0 - bh * 0.5) if bh < 2 else 0.0   # qolgan butun chiroq o'z yorug'ligida
	var tk := 1.0 / (1.0 - bt * 0.5) if bt < 2 else 0.0
	for i in lamp_f.size():
		lamp_f[i].light_energy = 0.0 if i < bh else head_light.light_energy * 0.6 * hk
	for i in lamp_r.size():
		lamp_r[i].light_energy = 0.0 if i < bt else tail_light.light_energy * 1.4 * tk

## Faralar yonishi kerakmi: nt 0 kunduz .. 1 tun, w ob-havo nomi.
static func lights_on(nt: float, w: String) -> bool:
	return nt > 0.35 or w.contains("Tuman") or w.contains("Yomg") or w.contains("Qor")


var _rb_last := [0, 0]
var _rb_t := 0.0
var _jolt := 0.0
var _jolt_y := 0.0

## Yo'ldagi chuqur va lyuklar (osm_city.road_bump_at, shader bilan bir joyda): oldingi g'ildirak
## tushganda kuzov silkinadi va ovoz chiqadi (master 124, 318).
func _road_bumps(delta: float, fwd: Vector3, left: Vector3) -> void:
	_jolt = move_toward(_jolt, 0.0, delta * 5.0)
	var jy := -0.05 * _jolt * absf(sin(_jolt * 9.0))
	model.position.y += jy - _jolt_y
	_jolt_y = jy
	model.rotation.x += 0.035 * _jolt * sin(_jolt * 14.0)
	_rb_t -= delta
	if _rb_t > 0.0 or absf(v) < 2.0:
		return
	_rb_t = 0.04
	var m = get_tree().current_scene if is_inside_tree() else null
	var city = m.get("city") if m != null else null
	if city == null or not city.has_method("road_bump_at"):
		return
	for i in 2:
		var wp := global_position + fwd * 1.3 + left * (0.75 if i == 0 else -0.75)
		var k: int = city.road_bump_at(Vector2(wp.x, wp.z))
		if k > 0 and k != _rb_last[i]:
			var sp := minf(absf(v) / 14.0, 1.0)
			_jolt = maxf(_jolt, (0.6 if k == 1 else 0.3) * (0.4 + 0.6 * sp))
			var snd = m.get("snd")
			if snd != null:
				snd.at("road_bump" if k == 1 else "manhole_clank", wp, -6.0 + 6.0 * sp, 6.0, 40.0)
		_rb_last[i] = k

## Qoplama: yo'l grafidan (OSM surface/smoothness) va yo'ldan chiqqanini (o't, tuproq) aniqlaydi.
func _surface(delta: float) -> void:
	_surf_t -= delta
	if _surf_t > 0.0:
		return
	_surf_t = 0.3
	var m = get_tree().current_scene if is_inside_tree() else null
	if m == null or not bool(m.get("real_map")) or m.get("city") == null or m.city.get("graph") == null:
		return
	if m.get("state") != null and not bool(m.get("temp_vehicle")):
		tyre = String(m.state.tyres.get(m.state.car, "yozgi"))
	var wx = m.get("weather")
	var tk := tyre_grip(tyre, String(wx.weather) if wx != null and wx.get("weather") != null else "")
	var g = m.city.graph
	var r: Dictionary = g.nearest_road(Vector2(position.x, position.z), 60.0, 0)
	if r.is_empty():
		surf_name = "tuproq"
		surf_k = surface_grip("", "", true) * tk
		rough = surface_rough("", "", true)
		return
	var e: int = int(r["edge"])
	var half := (float(g.e_f[e]) + float(g.e_bk[e])) * float(g.e_lw[e]) * 0.5 + float(g.e_med[e]) * 0.5
	var off := Vector2(position.x, position.z).distance_to(r["point"]) > half + 1.5
	var sf: String = g.e_sf[e] if e < g.e_sf.size() else ""
	var sm: String = g.e_sm[e] if e < g.e_sm.size() else ""
	surf_name = "tuproq" if off else (sf if sf != "" else "asfalt")
	surf_k = surface_grip(sf, sm, off) * tk
	rough = surface_rough(sf, sm, off)

## Qoplama tutish koeffitsienti: asfalt 1, tosh/beton biroz kam, tuproq/o't 0.7, yomon yo'l yana kam.
static func surface_grip(sf: String, sm: String, offroad: bool) -> float:
	if offroad:
		return 0.7
	var k: float = {"asphalt": 1.0, "concrete": 0.97, "paving_stones": 0.9, "sett": 0.85, "cobblestone": 0.82,
		"compacted": 0.8, "gravel": 0.72, "fine_gravel": 0.75, "unpaved": 0.72, "dirt": 0.68, "ground": 0.68, "grass": 0.62, "sand": 0.6}.get(sf, 1.0)
	if sm in ["bad", "very_bad", "horrible", "very_horrible"]:
		k *= 0.92
	return k

## Shina va ob-havo (main.gd car.grip allaqachon yomg'ir 0.75 / qor 0.5 beradi; bu shunga nisbatan):
## qishki shina qorda ancha yaxshi, quruqda biroz kam; eski shina hamma joyda yomonroq.
static func tyre_grip(t: String, w: String) -> float:
	var wet := w.contains("Yomg")
	var snow := w.contains("Qor")
	match t:
		"qishki":
			return 1.6 if snow else (1.05 if wet else 0.95)
		"eski":
			return 0.9 if snow else (0.85 if wet else 0.88)
	return 1.0

## Qoplama notekisligi 0..1: asfalt 0, tosh yo'l 0.8, tuproq 0.7; yomon holat qo'shimcha.
static func surface_rough(sf: String, sm: String, offroad: bool) -> float:
	if offroad:
		return 0.75
	var k: float = {"asphalt": 0.0, "concrete": 0.1, "paving_stones": 0.4, "sett": 0.75, "cobblestone": 0.9,
		"compacted": 0.45, "gravel": 0.6, "fine_gravel": 0.5, "unpaved": 0.65, "dirt": 0.7, "ground": 0.7, "grass": 0.6, "sand": 0.5}.get(sf, 0.0)
	if sm in ["bad", "very_bad", "horrible", "very_horrible"]:
		k += 0.35
	return minf(1.0, k)

## Motor shikasti (1078): holat 15% dan past bo'lsa motor ba'zan o'chadi; gazni 1.5 s bosib turilsa
## qayta o't oladi (har urinish 60%). Mexanikada 1-uzatma ham o't oldiradi (vehicle_dyn.shift).
func _engine_fault(delta: float, health: float, thr: float) -> void:
	if is_two():
		return
	if not dyn.stalled:
		if health < 15.0 and absf(v) > 2.0 and randf() < 0.025 * delta:
			dyn.stalled = true
			_crank = 0.0
		return
	if dyn.manual:
		return
	_crank = _crank + delta if thr > 0.3 else 0.0
	if _crank >= 1.5:
		_crank = 0.0
		if health >= 15.0 or randf() < 0.6:
			dyn.stalled = false

## Notekis yo'lda kuzov tebranadi (1051): har 0.7-2.5 m da kichik turtki, tezlik bilan kuchayadi.
func _bumps(delta: float, sp: float) -> void:
	if rough <= 0.0 or sp < 1.5 or is_two():
		return
	_bump_d -= sp * delta
	if _bump_d > 0.0:
		return
	_bump_d = randf_range(0.7, 2.5)
	var k := rough * minf(1.0, sp / 14.0)
	var hole := randf() < 0.06 * rough   # ba'zan chuqur: kattaroq silkinish
	var a := 0.55 if hole else 0.16
	dyn.bump(randf_range(-1.0, 1.0) * a * k, randf_range(-1.0, 1.0) * a * 0.8 * k)

static var _ao: StandardMaterial3D
## Yumaloq qorong'i dog' (markazi to'q, chetlari yo'qoladi): g'ildiraklar ostida yer bilan bog'lanish.
static func _ao_mat() -> StandardMaterial3D:
	if _ao != null:
		return _ao
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.62))
	g.set_color(1, Color(0, 0, 0, 0.0))
	g.add_point(0.55, Color(0, 0, 0, 0.45))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 64
	t.height = 64
	_ao = StandardMaterial3D.new()
	_ao.albedo_texture = t
	_ao.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ao.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ao.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return _ao
