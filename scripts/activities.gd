extends Node3D
const SpikeLog = preload("res://scripts/spike_log.gd")
## Faoliyatlar: ko'nikmalar (69), mashina iflosligi va avtomoyka (118), bayramlar (43),
## mahalla tadbirlari: to'y, osh, hashar (44), yashirinish (83), pora yo'q (84),
## keyingi maqsad maslahatchisi (66).

const Chilonzor = preload("res://scripts/chilonzor.gd")
const CarFactory = preload("res://scripts/car_factory.gd")
const Humanoid = preload("res://scripts/humanoid.gd")
const UI = preload("res://scripts/ui_kit.gd")

const SKILLS := {"drive": ["Haydash", "km"], "stamina": ["Chidamlilik", "km yugurish"], "trade": ["Savdo", "bitim"]}
const XP_PER_LEVEL := [0.0, 5.0, 15.0, 30.0, 50.0, 80.0, 120.0, 170.0, 230.0, 300.0, 400.0]
const DIRT_PER_KM := 0.025
const WASH_PRICE := 30000
const WAX_PRICE := 90000
const HOLIDAYS := {3: "Navro'z", 16: "Ramazon hayiti", 22: "Mustaqillik kuni", 26: "Qurbon hayiti", 38: "Yangi yil"}
const GOAL_GAP := 420.0
const HIDE_TIME := 8.0

var main
var _last_pos := Vector3.ZERO
var _paint_mats: Array = []      # [{mat, base}]
var _paint_car := -1
var _paint_model: Node = null
var _dirt_t := 0.0
var _day := -1
var holiday := ""
var event := ""                  # "toy" / "osh" / "hashar" / ""
var _deco: Node3D
var _event_node: Node3D
var _event_snd: AudioStreamPlayer3D
var _swing: Node3D
var _ring: Node3D
var _t_swing := 0.0
var _bags: Array = []            # hashar axlat qoplari
var _fw: Array = []              # mushaklar
var _fw_t := 0.0
var _goal_t := 240.0
var _hide_t := 0.0
var _joined := false

func setup(m) -> void:
	main = m

# ---------- ko'nikmalar ----------

func level(k: String) -> int:
	var xp: float = float(main.state.skills.get(k, 0.0))
	var lv := 0
	for i in XP_PER_LEVEL.size():
		if xp >= XP_PER_LEVEL[i]:
			lv = i
	return lv

func add_xp(k: String, v: float) -> void:
	var before := level(k)
	main.state.skills[k] = float(main.state.skills.get(k, 0.0)) + v
	var after := level(k)
	if after > before:
		main.hud.toast("%s ko'nikmasi: %d-daraja!" % [SKILLS[k][0], after], UI.GOLD)

## Haydash darajasi: har daraja +1.5% tutilish.
func grip_bonus() -> float:
	return 1.0 + level("drive") * 0.015

## Chidamlilik: yugurishda energiya kamroq sarflanadi.
func run_cost_k() -> float:
	return 1.0 - level("stamina") * 0.06

## Savdo: sotuvchi ishlari va bitimlarda ko'proq pul.
func trade_k() -> float:
	return 1.0 + level("trade") * 0.04

func skills_text() -> Array:
	var out := []
	for k in SKILLS:
		var lv := level(k)
		var xp: float = float(main.state.skills.get(k, 0.0))
		var nxt: float = XP_PER_LEVEL[mini(lv + 1, XP_PER_LEVEL.size() - 1)]
		out.append("%s: %d-daraja (%.0f / %.0f %s)" % [SKILLS[k][0], lv, xp, nxt, SKILLS[k][1]])
	return out

func _track(delta: float) -> void:
	var pp: Vector3 = main.player_pos()
	var d := Vector2(pp.x - _last_pos.x, pp.z - _last_pos.z).length()
	_last_pos = pp
	if d > 30.0:      # teleport
		return
	var km := d / 1000.0 * 6.0   # o'yin masshtabi: xaritada ~6x
	if main.mode == "car" and not main.temp_vehicle:
		add_xp("drive", km)
		_add_dirt(km)
	elif main.mode == "foot" and Input.is_action_pressed("run"):
		add_xp("stamina", km * 2.0)

# ---------- ifloslik va moyka ----------

func dirt() -> float:
	return float(main.state.dirt.get(main.state.car, 0.0))

func _add_dirt(km: float) -> void:
	var k := 1.0
	match main.weather.weather:
		"Yomg'ir": k = 3.0
		"Qor": k = 4.0
		"Tuman": k = 1.4
	if main.world.season() == "Kuz":
		k *= 1.3
	main.state.dirt[main.state.car] = minf(1.0, dirt() + km * DIRT_PER_KM * k)

func _collect_paint() -> void:
	_paint_mats.clear()
	_paint_car = main.state.car
	var model: Node = main.car.get("model")
	_paint_model = model
	if model == null:
		return
	var stack: Array = [model]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var mt := mi.material_override as StandardMaterial3D
			if mt and mt.clearcoat_enabled and is_equal_approx(mt.metallic, 0.45):
				if mt.has_meta("base"):
					_paint_mats.append({"mat": mt, "base": mt.get_meta("base")})
					continue
				var own := mt.duplicate() as StandardMaterial3D
				own.set_meta("base", mt.albedo_color)
				mi.material_override = own
				_paint_mats.append({"mat": own, "base": mt.albedo_color})

## Iflos mashina: rang xiralashadi, laki yo'qoladi.
func apply_dirt() -> void:
	if _paint_car != main.state.car or _paint_mats.is_empty() or not is_instance_valid(_paint_model) or _paint_model != main.car.get("model"):
		_collect_paint()
	var d := dirt()
	var mud := Color(0.36, 0.32, 0.26)
	var wax: bool = bool(main.state.tune(main.state.car).get("wax", false))
	for e in _paint_mats:
		var mt: StandardMaterial3D = e["mat"]
		mt.albedo_color = (e["base"] as Color).lerp(mud, d * 0.7)
		mt.roughness = lerpf(0.12 if wax else 0.2, 0.75, d)
		mt.clearcoat = lerpf(1.0, 0.1, d)
		mt.clearcoat_roughness = lerpf(0.02 if wax else 0.05, 0.6, d)

func wash(wax: bool) -> bool:
	var st = main.state
	var price: int = main.econ.price(WAX_PRICE if wax else WASH_PRICE)
	if int(st.money) < price:
		main.hud.toast("Pul yetmaydi: %s so'm" % UI.fmt(price), Color(1, 0.5, 0.4))
		return false
	st.add_money(-price, "Avtomoyka" + (" + polirovka" if wax else ""))
	st.dirt[st.car] = 0.0
	if wax:
		var t: Dictionary = st.tune(st.car).duplicate()
		t["wax"] = true
		st.tuning[st.car] = t
	_paint_mats.clear()
	if main.car != null:
		apply_dirt()
	main.econ.event("wash")
	return true

# ---------- bayramlar va mahalla ----------

func _new_day() -> void:
	var st = main.state
	# turgan mashinaga ham har kuni chang qo'nadi (1092): shamolli/quruq kunda ko'proq, yomg'ir yuvmaydi
	for c in st.owned:
		st.dirt[c] = minf(1.0, float(st.dirt.get(c, 0.0)) + (0.035 if main.weather.weather == "Ochiq" else 0.02))
	if main.car != null:
		apply_dirt()
	var d: int = (int(st.day) - 1) % 40
	var old := holiday
	holiday = HOLIDAYS.get(d, "")
	if holiday != "" and holiday != old:
		st.message("Mahalla", _holiday_text(holiday))
		if holiday in ["Ramazon hayiti", "Qurbon hayiti"]:
			var gift := int(main.econ.price(150000))
			st.add_money(gift, "Hayitlik: qarindoshlardan")
		if holiday == "Navro'z":
			st.message("Mahalla", "Hovlida sumalak pishirilmoqda! Kechqurun keling, hammaga yetadi.")
	_build_deco()
	# mahalla tadbiri: haftaning kuni bo'yicha
	var wd: int = int(st.day) % 7
	event = {1: "hashar", 3: "toy", 5: "osh"}.get(wd, "")
	if holiday == "Navro'z":
		event = "sumalak"
	_joined = false
	_build_event()
	if event != "":
		var info: String = {"hashar": "Bugun 9:00 dan 17:00 gacha hovlida hashar: axlatni yig'ishga yordam bering.",
			"toy": "Bugun kechqurun 18:00 dan hovlida to'y! Hammangiz taklif qilingansiz.",
			"osh": "Bugun ertalab 7:00 – 11:00 hovlida mahalla oshi. Marhamat!",
			"sumalak": "Navro'z: hovlida sumalak va bahor sayli."}[event]
		st.message("Mahalla raisi", info)

func _holiday_text(h: String) -> String:
	return {"Navro'z": "Navro'z bayrami muborak! Ko'chalar bezatildi.", "Ramazon hayiti": "Ramazon hayiti muborak bo'lsin! Qarindoshlar hayitlik yubordi.",
		"Mustaqillik kuni": "Mustaqillik kuni muborak! Kechqurun 20:00 dan mushakbozlik.", "Qurbon hayiti": "Qurbon hayiti muborak! Qo'shnilar bilan dasturxon.",
		"Yangi yil": "Yangi yil arafasi! Markazda archa va chiroqlar."}.get(h, h)

func _yard() -> Vector3:
	var o: Vector2 = Chilonzor.ORIGIN
	return main.real_xy3(Vector3(o.x + 95.0, 0, o.y + 70.0))

func _event_open() -> bool:
	var h: float = main.state.hour
	match event:
		"hashar": return h >= 9.0 and h < 17.0
		"toy": return h >= 18.0 and h < 23.5
		"osh": return h >= 7.0 and h < 11.0
		"sumalak": return h >= 16.0 and h < 23.0
	return false

func _lamp_string(a: Vector3, b: Vector3, cols: Array, n := 14) -> void:
	for i in n:
		var t := float(i) / float(n - 1)
		var p := a.lerp(b, t)
		p.y -= sin(t * PI) * 0.8
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.09
		sm.height = 0.18
		sm.radial_segments = 6
		sm.rings = 3
		mi.mesh = sm
		mi.material_override = CarFactory.glow(cols[i % cols.size()], 3.0)
		mi.position = p
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_deco.add_child(mi)

func _flag(pos: Vector3) -> void:
	var pole := CarFactory.mat(Color(0.8, 0.8, 0.82), 0.4, 0.8)
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.06
	cm.height = 6.0
	m.mesh = cm
	m.material_override = pole
	m.position = pos + Vector3(0, 3, 0)
	_deco.add_child(m)
	# bayroq: ko'k, oq, yashil va qizil chiziqlar
	var y := 5.4
	for s in [[Color(0.0, 0.6, 0.85), 0.42], [Color(0.85, 0.1, 0.1), 0.04], [Color(0.97, 0.97, 0.97), 0.42], [Color(0.85, 0.1, 0.1), 0.04], [Color(0.1, 0.6, 0.25), 0.42]]:
		var b := MeshInstance3D.new()
		b.mesh = CarFactory.box_mesh(Vector3(1.8, s[1], 0.02))
		var fm := CarFactory.mat(s[0], 0.9)
		b.material_override = fm
		b.position = pos + Vector3(0.95, y, 0)
		y -= float(s[1])
		_deco.add_child(b)

func _build_deco() -> void:
	if _deco:
		_deco.queue_free()
		_deco = null
	if holiday == "":
		return
	_deco = Node3D.new()
	add_child(_deco)
	var cols := [Color(1, 0.2, 0.2), Color(1, 0.85, 0.2), Color(0.2, 0.9, 0.4), Color(0.2, 0.6, 1)]
	if holiday == "Mustaqillik kuni":
		cols = [Color(0.1, 0.6, 1), Color(1, 1, 1), Color(0.15, 0.85, 0.35)]
	# katta yo'llar bo'ylab chiroq iplari va bayroqlar
	for g in [-240.0, 240.0]:
		for a in [-300.0, -120.0, 60.0, 180.0, 360.0]:
			_lamp_string(Vector3(a, 7.5, g - 11.0), Vector3(a, 7.5, g + 11.0), cols)
			_lamp_string(Vector3(g - 11.0, 7.5, a), Vector3(g + 11.0, 7.5, a), cols)
			if holiday in ["Mustaqillik kuni", "Navro'z"]:
				_flag(Vector3(a + 6.0, 0, g + 12.5))
	if holiday == "Yangi yil":
		# shahar detali 73: katta archa va muz shaharcha Amir Temur xiyobonida (haykaldan 95 m janubda)
		var tp := Vector3(0, 0, 44) if main.real_map else _yard() + Vector3(22, 0, 12)
		if main.real_map:
			_ice_town(tp)
		var green := StandardMaterial3D.new()
		green.albedo_color = Color(0.07, 0.36, 0.18)
		green.roughness = 0.8
		green.emission_enabled = true
		green.emission = Color(0.06, 0.34, 0.15)
		green.emission_energy_multiplier = 0.9
		# 22 m archa: park daraxtlaridan baland ko'rinadi
		for i in 8:
			var cone := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.0
			cm.bottom_radius = 7.4 - i * 0.85
			cm.height = 4.2
			cm.radial_segments = 24
			cone.mesh = cm
			cone.material_override = green
			cone.position = tp + Vector3(0, 2.4 + i * 2.5, 0)
			_deco.add_child(cone)
		# spiral chiroq iplari
		for i in 220:
			var a2 := i * 0.42
			var hh := 0.8 + float(i) * 0.095
			var r := maxf(0.4, 7.1 * (1.0 - hh / 22.5))
			var b := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.16 if i % 3 else 0.26
			sm.height = sm.radius * 2.0
			sm.radial_segments = 8
			sm.rings = 4
			b.mesh = sm
			b.material_override = CarFactory.glow(cols[i % 4], 6.0)
			b.position = tp + Vector3(cos(a2) * r, hh, sin(a2) * r)
			_deco.add_child(b)

## Muz shaharcha: archa atrofida shaffof muz bloklari, ravoq va tepasida yulduz.
func _ice_town(tp: Vector3) -> void:
	var ice := StandardMaterial3D.new()
	ice.albedo_color = Color(0.78, 0.92, 1.0, 0.5)
	ice.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ice.roughness = 0.06
	ice.metallic_specular = 1.0
	ice.rim_enabled = true
	ice.rim = 0.6
	ice.emission_enabled = true
	ice.emission = Color(0.35, 0.62, 0.95)
	ice.emission_energy_multiplier = 0.55
	# archa atrofida 6 ta muz minora (silindr + konus tepa)
	for k in 6:
		var a := TAU * (float(k) + 0.5) / 6.0
		var hgt := 2.2 + float(k % 2) * 1.2
		var base := tp + Vector3(cos(a) * 11.0, 0, sin(a) * 11.0)
		var tw := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.7
		cy.bottom_radius = 0.85
		cy.height = hgt
		cy.radial_segments = 12
		tw.mesh = cy
		tw.material_override = ice
		tw.position = base + Vector3(0, hgt / 2.0, 0)
		_deco.add_child(tw)
		var cap := MeshInstance3D.new()
		var cc := CylinderMesh.new()
		cc.top_radius = 0.0
		cc.bottom_radius = 0.95
		cc.height = 1.4
		cc.radial_segments = 12
		cap.mesh = cc
		cap.material_override = ice
		cap.position = base + Vector3(0, hgt + 0.7, 0)
		_deco.add_child(cap)
	# muz ravoq (yarim halqa) kirishda
	var arch := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 2.3
	tor.outer_radius = 3.0
	tor.rings = 32
	tor.ring_segments = 10
	arch.mesh = tor
	arch.material_override = ice
	var ag := TAU * 4.0 / 6.0
	arch.position = tp + Vector3(cos(ag) * 11.0, 0, sin(ag) * 11.0)
	arch.rotation = Vector3(PI / 2.0, 0, 0)
	arch.rotate_y(-ag + PI / 2.0)
	_deco.add_child(arch)
	# archa tepasida oltin yulduz
	var star := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.8
	sm.height = 1.6
	star.mesh = sm
	star.material_override = CarFactory.glow(Color(1.0, 0.82, 0.3), 7.0)
	star.position = tp + Vector3(0, 23.0, 0)
	_deco.add_child(star)
	var lt := OmniLight3D.new()
	lt.light_color = Color(1.0, 0.85, 0.6)
	lt.light_energy = 4.0
	lt.omni_range = 30.0
	lt.position = tp + Vector3(0, 8, 0)
	_deco.add_child(lt)
	var lt2 := OmniLight3D.new()
	lt2.light_color = Color(0.5, 0.75, 1.0)
	lt2.light_energy = 2.0
	lt2.omni_range = 16.0
	lt2.position = tp + Vector3(0, 2.5, -11.0)
	_deco.add_child(lt2)

func _crowd(center: Vector3, n: int, radius: float) -> void:
	var shirts := [Color(0.9, 0.9, 0.92), Color(0.15, 0.3, 0.6), Color(0.55, 0.1, 0.15), Color(0.2, 0.45, 0.3), Color(0.35, 0.3, 0.25)]
	for i in n:
		var a := TAU * i / n + randf() * 0.3
		var h := Humanoid.random_person(shirts[i % shirts.size()])
		h.position = center + Vector3(cos(a), 0, sin(a)) * radius * randf_range(0.7, 1.0)
		h.rotation.y = -a - PI / 2.0
		_event_node.add_child(h)

func _build_event() -> void:
	if _event_node:
		_event_node.queue_free()
		_event_node = null
	_bags.clear()
	if event == "":
		return
	_event_node = Node3D.new()
	add_child(_event_node)
	var y := _yard()
	var wood := CarFactory.mat(Color(0.45, 0.3, 0.18), 0.8)
	match event:
		"toy", "osh", "sumalak":
			if event == "toy":
				# chodir: oq soyabon, uzun stollar
				var roof := MeshInstance3D.new()
				roof.mesh = CarFactory.box_mesh(Vector3(16, 0.1, 10))
				roof.material_override = CarFactory.mat(Color(0.96, 0.95, 0.92), 0.9)
				roof.position = y + Vector3(0, 3.6, 0)
				_event_node.add_child(roof)
				for cx in [-7.8, 7.8]:
					for cz in [-4.8, 4.8]:
						var p := MeshInstance3D.new()
						p.mesh = CarFactory.box_mesh(Vector3(0.12, 3.6, 0.12))
						p.material_override = CarFactory.mat(Color(0.85, 0.85, 0.85), 0.4, 0.6)
						p.position = y + Vector3(cx, 1.8, cz)
						_event_node.add_child(p)
				for k in 2:
					var t := MeshInstance3D.new()
					t.mesh = CarFactory.box_mesh(Vector3(12, 0.08, 1.2))
					t.material_override = CarFactory.mat(Color(0.95, 0.94, 0.9), 0.9)
					t.position = y + Vector3(0, 0.78, -2.0 + k * 4.0)
					_event_node.add_child(t)
				var lamp := OmniLight3D.new()
				lamp.light_color = Color(1, 0.85, 0.6)
				lamp.light_energy = 2.0
				lamp.omni_range = 14.0
				lamp.position = y + Vector3(0, 3.2, 0)
				_event_node.add_child(lamp)
				_crowd(y, 14, 6.5)
			else:
				# katta qozon o'choqda
				var q := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 1.1
				cm.bottom_radius = 0.7
				cm.height = 0.8
				q.mesh = cm
				q.material_override = CarFactory.mat(Color(0.12, 0.12, 0.13), 0.4, 0.9)
				q.position = y + Vector3(0, 1.0, 0)
				_event_node.add_child(q)
				var base := MeshInstance3D.new()
				base.mesh = CarFactory.box_mesh(Vector3(2.4, 0.6, 2.4))
				base.material_override = CarFactory.mat(Color(0.55, 0.35, 0.25), 0.95)
				base.position = y + Vector3(0, 0.3, 0)
				_event_node.add_child(base)
				var fire := OmniLight3D.new()
				fire.light_color = Color(1, 0.55, 0.2)
				fire.light_energy = 1.6
				fire.omni_range = 7.0
				fire.position = y + Vector3(0, 0.5, 1.4)
				_event_node.add_child(fire)
				var smoke := GPUParticles3D.new()
				var pm := ParticleProcessMaterial.new()
				pm.direction = Vector3(0, 1, 0)
				pm.initial_velocity_min = 0.6
				pm.initial_velocity_max = 1.2
				pm.gravity = Vector3(0, 0.3, 0)
				pm.scale_min = 0.6
				pm.scale_max = 1.4
				smoke.process_material = pm
				var qm := QuadMesh.new()
				var sm := StandardMaterial3D.new()
				sm.albedo_color = Color(0.9, 0.9, 0.9, 0.18)
				# yumaloq yumshoq tutun (kvadrat ko'rinmasin)
				var gt := GradientTexture2D.new()
				gt.fill = GradientTexture2D.FILL_RADIAL
				gt.fill_from = Vector2(0.5, 0.5)
				gt.fill_to = Vector2(1.0, 0.5)
				var gr := Gradient.new()
				gr.set_color(0, Color(1, 1, 1, 1))
				gr.set_color(1, Color(1, 1, 1, 0))
				gt.gradient = gr
				sm.albedo_texture = gt
				sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
				sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				qm.material = sm
				smoke.draw_pass_1 = qm
				smoke.amount = 24
				smoke.lifetime = 4.0
				smoke.position = y + Vector3(0, 1.5, 0)
				_event_node.add_child(smoke)
				for k in 2:
					var t := MeshInstance3D.new()
					t.mesh = CarFactory.box_mesh(Vector3(6, 0.08, 1.0))
					t.material_override = wood
					t.position = y + Vector3(0, 0.75, 4.5 + k * 2.6)
					_event_node.add_child(t)
				_crowd(y + Vector3(0, 0, 5.5), 10, 4.0)
		"hashar":
			var bag_m := CarFactory.mat(Color(0.08, 0.1, 0.09), 0.5)
			for i in 10:
				var b := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.35
				sm.height = 0.6
				b.mesh = sm
				b.material_override = bag_m
				b.position = y + Vector3(randf_range(-30, 30), 0.3, randf_range(-20, 20))
				_event_node.add_child(b)
				_bags.append(b)
			_crowd(y, 5, 9.0)
	# ovoz: to'yda karnay-surnay, Navro'zda qo'shiq va doira (39, 71)
	_event_snd = null
	if main.snd and event in ["toy", "sumalak"]:
		var sp := Node3D.new()
		sp.position = y
		_event_node.add_child(sp)
		_event_snd = main.snd.loop_at("amb_karnay" if event == "toy" else "amb_navruz", sp, 0.0, 14.0, 220.0)
	if event in ["toy", "sumalak"]:
		for k in 3:
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.8, 0.5)
			l.light_energy = 1.5
			l.omni_range = 11.0
			l.position = y + Vector3(-7.0 + k * 7.0, 3.0, 3.0)
			_event_node.add_child(l)
	if event == "sumalak":
		_navruz_games(y)
	_event_node.visible = _event_open()
	if _event_snd:
		_event_snd.stream_paused = not _event_node.visible

## Navro'z o'yinlari: arg'imchoq va bolalar davrasi (71).
func _navruz_games(y: Vector3) -> void:
	var pole := CarFactory.mat(Color(0.5, 0.35, 0.2), 0.8)
	var sw := Node3D.new()
	sw.position = y + Vector3(-9.0, 0, 3.0)
	_event_node.add_child(sw)
	for x in [-1.2, 1.2]:
		var p := MeshInstance3D.new()
		p.mesh = CarFactory.box_mesh(Vector3(0.12, 3.2, 0.12))
		p.material_override = pole
		p.position = Vector3(x, 1.6, 0)
		sw.add_child(p)
	var bar := MeshInstance3D.new()
	bar.mesh = CarFactory.box_mesh(Vector3(2.6, 0.12, 0.12))
	bar.material_override = pole
	bar.position = Vector3(0, 3.2, 0)
	sw.add_child(bar)
	_swing = Node3D.new()
	_swing.position = Vector3(0, 3.15, 0)
	sw.add_child(_swing)
	for x in [-0.3, 0.3]:
		var r := MeshInstance3D.new()
		r.mesh = CarFactory.box_mesh(Vector3(0.02, 2.5, 0.02))
		r.material_override = CarFactory.mat(Color(0.8, 0.75, 0.6), 0.9)
		r.position = Vector3(x, -1.25, 0)
		_swing.add_child(r)
	var seat := MeshInstance3D.new()
	seat.mesh = CarFactory.box_mesh(Vector3(0.7, 0.05, 0.3))
	seat.material_override = pole
	seat.position = Vector3(0, -2.5, 0)
	_swing.add_child(seat)
	var kid := Humanoid.build(Color(0.9, 0.3, 0.45), Color(0.15, 0.12, 0.3), Color(0.8, 0.6, 0.46), Color(0.08, 0.06, 0.05), {"female": true, "age": 0, "height": 0.66, "hair_len": 0.9})
	_swing.add_child(kid)
	kid.position = Vector3(0, -2.52, 0)
	Humanoid.play(kid, "M_Sit" if Humanoid.has_anim(kid, "M_Sit") else "Idle")
	_ring = Node3D.new()
	_ring.position = y + Vector3(7.0, 0, 3.0)
	_event_node.add_child(_ring)
	var cols := [Color(0.9, 0.3, 0.4), Color(0.3, 0.6, 0.9), Color(0.95, 0.8, 0.3), Color(0.4, 0.75, 0.45), Color(0.85, 0.5, 0.9)]
	for k in 5:
		var c := Humanoid.build(cols[k], Color(0.12, 0.12, 0.2), Color(0.8, 0.6, 0.46), Color(0.08, 0.06, 0.05), {"female": k % 2 == 0, "age": 0, "height": 0.64, "hair_len": 0.8 if k % 2 == 0 else 0.1})
		_ring.add_child(c)
		var a := TAU * k / 5.0
		c.position = Vector3(cos(a), 0, sin(a)) * 1.6
		c.rotation.y = -a
		Humanoid.play(c, "Walk")

# ---------- mushakbozlik ----------

func _fireworks(delta: float) -> void:
	var h: float = main.state.hour
	var on: bool = holiday in ["Mustaqillik kuni", "Yangi yil", "Navro'z"] and h >= 20.0 and h < 23.0
	if not on:
		return
	if main.player_pos().length() > 650.0:
		return
	_fw_t -= delta
	if _fw_t > 0.0:
		return
	_fw_t = randf_range(0.6, 1.6)
	var p := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 9.0
	pm.initial_velocity_max = 14.0
	pm.gravity = Vector3(0, -4, 0)
	pm.damping_min = 2.0
	pm.damping_max = 3.0
	var col: Color = [Color(1, 0.3, 0.3), Color(0.3, 0.7, 1), Color(1, 0.9, 0.3), Color(0.4, 1, 0.5), Color(1, 0.4, 0.9)][randi() % 5]
	var ramp := Gradient.new()
	ramp.set_color(0, col)
	ramp.set_color(1, Color(col.r, col.g, col.b, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = ramp
	pm.color_ramp = gt
	p.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.5, 0.5)
	var sm := StandardMaterial3D.new()
	sm.vertex_color_use_as_albedo = true
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = sm
	p.draw_pass_1 = qm
	p.amount = 90
	p.lifetime = 2.2
	p.one_shot = true
	p.explosiveness = 1.0
	p.position = Vector3(randf_range(-80, 80), randf_range(70, 110), randf_range(-80, 80))
	add_child(p)
	p.emitting = true
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 6.0
	l.omni_range = 120.0
	p.add_child(l)
	_fw.append({"node": p, "t": 2.6, "light": l})

# ---------- o'zaro ta'sir ----------

func prompt(p: Vector3) -> String:
	if _event_node and _event_node.visible:
		if event == "hashar":
			for b in _bags:
				if (b as Node3D).position.distance_to(p) < 2.2:
					return "E: axlat qopini yig'ish (%d qoldi)" % _bags.size()
		elif p.distance_to(_yard()) < 9.0 and not _joined:
			return {"toy": "E: to'yga qo'shilish (to'yona 100 000 so'm)", "osh": "E: mahalla oshidan tatib ko'rish",
				"sumalak": "E: sumalak tatib ko'rish"}.get(event, "")
	return ""

func interact() -> bool:
	var st = main.state
	var p: Vector3 = main.player_pos()
	if not (_event_node and _event_node.visible):
		return false
	if event == "hashar":
		for b in _bags:
			if (b as Node3D).position.distance_to(p) < 2.2:
				(b as Node).queue_free()
				_bags.erase(b)
				st.rep = int(st.rep) + 1
				st.add_money(int(main.econ.wage(15000)), "Sovg'a: hashar uchun mahalladan")
				main.hud.toast("Rahmat! Obro' +1" + (" · Hashar tugadi!" if _bags.is_empty() else ""), UI.NEON)
				if _bags.is_empty():
					st.message("Mahalla raisi", "Hashar uchun katta rahmat! Hovli toza bo'ldi.")
					st.rep = int(st.rep) + 3
				return true
		return false
	if p.distance_to(_yard()) > 9.0 or _joined:
		return false
	match event:
		"toy":
			if int(st.money) < 100000:
				main.hud.toast("To'yona uchun 100 000 so'm kerak", Color(1, 0.5, 0.4))
				return true
			st.add_money(-100000, "To'yona")
			st.hunger = minf(100.0, float(st.hunger) + 45.0)
			st.rep = int(st.rep) + 4
			main.story.say([["Kuyov otasi", "Xush kelibsiz! O'tiring, dasturxonga marhamat!"], ["Siz", "Muborak bo'lsin, baxtli bo'lishsin!"]], func(): pass)
		"osh", "sumalak":
			st.hunger = minf(100.0, float(st.hunger) + 40.0)
			st.energy = minf(100.0, float(st.energy) + 10.0)
			st.rep = int(st.rep) + 1
			main.econ.event("eat_osh" if event == "osh" else "eat")
			main.hud.toast("Osh bo'lsin! To'yib ovqatlandingiz" if event == "osh" else "Sumalak juda shirin! Bahor muborak", UI.NEON)
	_joined = true
	return true

func _near_police(r: float) -> bool:
	var pp: Vector3 = main.player_pos()
	for pu in main.police.pursuers:
		var b: Node3D = pu["body"]
		if is_instance_valid(b) and b.global_position.distance_to(pp) < r:
			return true
	return false

# ---------- yashirinish (83) ----------

func _hide(delta: float) -> void:
	if main.police.wanted <= 0:
		_hide_t = 0.0
		return
	var pp: Vector3 = main.player_pos()
	var spot := ""
	for pz in main.city.POIS:
		if pz["id"] in ["home", "tuning"] and Vector2(pp.x, pp.z).distance_to(pz["pos"]) < 9.0:
			spot = pz["id"]
	if spot == "" and main.mode == "foot" and main.life._in_chilonzor(pp):
		spot = "hovli"
	if spot == "" or _near_police(60.0) or main.player_speed() > 1.0:
		_hide_t = 0.0
		return
	_hide_t += delta * (1.5 if spot == "home" else 1.0)
	main.hud.set_hint("Yashiringansiz... %d s" % int(maxf(0.0, HIDE_TIME - _hide_t)))
	if _hide_t >= HIDE_TIME:
		main.police.clear()
		_hide_t = 0.0
		main.hud.toast({"home": "Garajda yashirindingiz. Qidiruv to'xtadi", "tuning": "Ustaxonada yashirindingiz. Qidiruv to'xtadi",
			"hovli": "Hovlida odamlar orasiga aralashdingiz. Qidiruv to'xtadi"}[spot], UI.NEON)

# ---------- keyingi maqsad (66) ----------

func next_goal() -> String:
	var st = main.state
	if not st.passport:
		return "Davlat xizmatlari markazida pasport oling."
	if not st.sim:
		return "Mobil aloqa do'konida SIM karta oling: telefon ilovalari ochiladi."
	if not st.licence:
		return "Avtomaktabda haydovchilik guvohnomasini oling."
	if float(st.hunger) < 35.0:
		return "Qorningiz och: choyxona yoki somsa aravachasiga boring."
	if not st.daily.is_empty() and int(st.daily["have"]) < int(st.daily["need"]):
		return "Kundalik vazifa: %s (%d/%d)." % [st.daily["text"], int(st.daily["have"]), int(st.daily["need"])]
	if int(st.mission) < 20:
		return "Xaritadagi \"!\" belgisi: navbatdagi hikoya topshirig'i kutmoqda."
	if dirt() > 0.6:
		return "Mashinangiz juda iflos: avtomoykaga boring."
	if st.collected.size() < 100:
		return "Shahar bo'ylab yashirin anorlarni toping (%d/100)." % st.collected.size()
	return "Telefon → Ishlar: yangi ish toping va pul ishlang."

func _goal(delta: float) -> void:
	if main.jobs.active() or main.story.dialog_open:
		_goal_t = maxf(_goal_t, 60.0)
		return
	_goal_t -= delta
	if _goal_t <= 0.0:
		_goal_t = GOAL_GAP * randf_range(0.8, 1.3)
		if main.phone:
			main.phone.notify("Maslahat", next_goal())

# ---------- asosiy sikl ----------

func _process(delta: float) -> void:
	SpikeLog.begin("activities:p")
	_sl_process(delta)
	SpikeLog.end()

func _sl_process(delta: float) -> void:
	if main == null or not main.running:
		return
	var st = main.state
	if _day != int(st.day):
		_day = int(st.day)
		_new_day()
	_track(delta)
	_dirt_t -= delta
	if _dirt_t <= 0.0:
		_dirt_t = 1.0
		apply_dirt()
		if _event_node:
			_event_node.visible = _event_open()
			if is_instance_valid(_event_snd):
				_event_snd.stream_paused = not _event_node.visible
	_hide(delta)
	_goal(delta)
	if is_instance_valid(_swing) and _event_node and _event_node.visible:
		_t_swing += delta
		_swing.rotation.x = sin(_t_swing * 1.9) * 0.45
	if is_instance_valid(_ring) and _event_node and _event_node.visible:
		_ring.rotation.y += delta * 0.8
	_fireworks(delta)
	for f in _fw.duplicate():
		f["t"] -= delta
		var l: OmniLight3D = f["light"]
		l.light_energy = maxf(0.0, l.light_energy - delta * 8.0)
		if f["t"] <= 0.0:
			(f["node"] as Node).queue_free()
			_fw.erase(f)
