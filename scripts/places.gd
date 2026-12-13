extends Node3D
const SpikeLog = preload("res://scripts/spike_log.gd")
## Shahar joylari: Markaziy stadion va futbol (318, 240, 334), Shimoliy vokzal va tezyurar poyezd (320, 234),
## "Sehrli shahar" istirohat bog'i (312), Mustaqillik maydoni favvoralari (315),
## osh markazi, kabobxona, fast-fud va kinoteatr POI'lari city.gd da (324, 326, 327, 241).

const CarFactory = preload("res://scripts/car_factory.gd")
const Humanoid = preload("res://scripts/humanoid.gd")
const UI = preload("res://scripts/ui_kit.gd")

var STADIUM := Vector2(-350, 140)
var STATION := Vector2(-130, -395)
var PARK := Vector2(150, 150)
var RAIL_Z := -452.0
var RAIL_DX := 0.0   # relslar va poyezd stansiya bilan birga suriladi
const TRAIN_PERIOD := 160.0

var main
var c
var wheel: Node3D
var train: Node3D
var _train_t := 30.0
var fountains: Array[GPUParticles3D] = []
var crowd: Node3D
var _pens := {}

func setup(m) -> void:
	main = m
	c = m.city
	STADIUM = m.real_xy(STADIUM)
	var st0 := STATION
	STATION = m.real_xy(STATION)
	PARK = m.real_xy(PARK)
	# haqiqiy xaritada: bino va maydonlar ko'cha ustiga tushmasin (xarita aylanishi: vokzal yo'lda turgan edi)
	STADIUM = m.free_spot(STADIUM, [Rect2(-62, -48, 124, 96)])
	STATION = m.free_spot(STATION, [Rect2(-38, -12, 76, 60), Rect2(-75, -60, 150, 12)])
	PARK = m.free_spot(PARK, [Rect2(-45, -45, 90, 90)])
	RAIL_Z = STATION.y - 57.0
	RAIL_DX = STATION.x - st0.x
	m.clear_area(STADIUM, 75.0)
	m.clear_area(STATION + Vector2(0, 5), 150.0)
	m.clear_area(PARK, 70.0)
	_stadium()
	_station()
	_park()
	_fountains()

# ---------- stadion ----------

func _stadium() -> void:
	var s := STADIUM
	var grass: StandardMaterial3D = c.m(Color(0.16, 0.48, 0.18), 0.95)
	c.plane(Vector3(s.x, 0.08, s.y), Vector2(68, 44), grass)
	var line: StandardMaterial3D = c.m(Color(0.95, 0.95, 0.95), 0.8)
	c.box(Vector3(s.x, 0.1, s.y), Vector3(0.15, 0.02, 44), line, false)
	c.ring(Vector3(s.x, 0.1, s.y), 6.0, 6.2, line, 48)
	for k in [-1.0, 1.0]:
		c.box(Vector3(s.x + k * 34.0, 1.2, s.y), Vector3(0.15, 2.4, 7.3), line, false)
		c.box(Vector3(s.x + k * 34.0, 2.4, s.y), Vector3(0.15, 0.15, 7.3), line, false)
	var conc: StandardMaterial3D = c.m(Color(0.72, 0.72, 0.74), 0.8)
	var seat_cols := [Color(0.1, 0.35, 0.75), Color(0.85, 0.85, 0.85), Color(0.15, 0.55, 0.25)]
	# tribunalar: oval bo'ylab 24 bo'lak, har biri zinapoya
	for i in 24:
		var a := TAU * i / 24.0
		var rx := 52.0
		var rz := 36.0
		var p := Vector3(s.x + cos(a) * rx, 0, s.y + sin(a) * rz)
		var seg := Node3D.new()
		seg.position = p
		seg.rotation.y = -a + PI / 2.0
		add_child(seg)
		for st in 5:
			var hh := 1.0 + st * 1.6
			c.box(Vector3(0, hh / 2.0, st * 1.8), Vector3(14.5, hh, 1.8), c.m(seat_cols[(i + st) % 3], 0.7) if st > 0 else conc, false, seg)
		c.col(p + Vector3(0, 5, 0), Vector3(8, 10, 8), true)
	# chiroq minoralari
	for k in [[-1.0, -1.0], [1.0, -1.0], [-1.0, 1.0], [1.0, 1.0]]:
		var tp := Vector3(s.x + k[0] * 62.0, 0, s.y + k[1] * 44.0)
		c.cyl(tp + Vector3(0, 14, 0), 0.4, 0.6, 28, c.m(Color(0.6, 0.6, 0.62), 0.4, 0.7))
		c.box(tp + Vector3(0, 28.5, 0), Vector3(4, 2.5, 0.5), CarFactory.glow(Color(1, 1, 0.95), 2.5), false)
	c._sign("MARKAZIY STADION", Vector3(s.x, 13.5, s.y - 45.0), PI, Color(1, 1, 1), 220)
	main.city.labels.append(["Markaziy stadion", s])

func matchday() -> bool:
	var st = main.state
	return int(st.day) % 7 == 6 and float(st.hour) >= 17.0 and float(st.hour) < 21.5

func near_stadium(p: Vector3) -> bool:
	return Vector2(p.x, p.z).distance_to(STADIUM + Vector2(0, -47)) < 9.0

## Penalti seriyasi (240): 5 zarba; darvozabon tasodifiy tomonga sakraydi.
func penalty(dir: int) -> String:
	var keeper := randi() % 3
	var goal := dir != keeper or randf() < 0.15
	_pens["n"] = int(_pens.get("n", 0)) + 1
	if goal:
		_pens["g"] = int(_pens.get("g", 0)) + 1
	var txt := ("GOL! " if goal else "Darvozabon ushlab qoldi! ") + "(%d/%d)" % [int(_pens.get("g", 0)), int(_pens["n"])]
	if int(_pens["n"]) >= 5:
		var g: int = int(_pens.get("g", 0))
		var prize: int = main.econ.wage(g * 30000)
		if prize > 0:
			main.state.add_money(prize, "Sovg'a: penalti musobaqasi")
		main.style.bump(float(g) * 2.0)
		txt += "  ·  Natija %d/5, mukofot %s so'm" % [g, UI.fmt(prize)]
		_pens = {}
	return txt

func _crowd_update() -> void:
	var on := matchday()
	if on and crowd == null:
		crowd = Node3D.new()
		add_child(crowd)
		var cols := [Color(0.1, 0.35, 0.75), Color(0.95, 0.95, 0.95), Color(0.15, 0.55, 0.25)]
		for i in 26:
			var h := Humanoid.random_person(cols[i % 3], 500 + i)
			h.position = Vector3(STADIUM.x + randf_range(-30, 30), 0, STADIUM.y - 48.0 - randf_range(0, 10))
			h.rotation.y = randf() * TAU
			crowd.add_child(h)
		main.state.message("Sport yangiliklari", "Bugun kechqurun Markaziy stadionda o'yin! Atrofda tirbandlik bo'ladi.")
	elif not on and crowd != null:
		crowd.queue_free()
		crowd = null

# ---------- vokzal va poyezd ----------

func _station() -> void:
	var s := STATION
	var wall: StandardMaterial3D = c.m(Color(0.9, 0.86, 0.78), 0.8)
	c.box(Vector3(s.x, 7, s.y), Vector3(70, 14, 18), wall)
	c.box(Vector3(s.x, 15, s.y), Vector3(30, 6, 12), c.m(Color(0.25, 0.55, 0.75), 0.5), true)
	c.cyl(Vector3(s.x, 13, s.y - 9.2), 2.0, 2.0, 0.3, c.m(Color(0.95, 0.95, 0.95), 0.4), null, 24).rotation.x = PI / 2.0
	c._sign("SHIMOLIY VOKZAL", Vector3(s.x, 10.5, s.y + 9.2), 0.0, Color(0.15, 0.25, 0.4), 220)
	# platforma va relslar
	c.box(Vector3(s.x, 0.5, RAIL_Z + 7.0), Vector3(150, 1.0, 6), c.m(Color(0.6, 0.6, 0.6)), true)
	var rail: StandardMaterial3D = c.m(Color(0.45, 0.42, 0.4), 0.4, 0.8)
	for dz in [-0.75, 0.75]:
		c.box(Vector3(-120 + RAIL_DX, 0.12, RAIL_Z + dz), Vector3(230, 0.12, 0.08), rail, false)
	c.box(Vector3(-120 + RAIL_DX, 0.04, RAIL_Z), Vector3(230, 0.06, 3.2), c.m(Color(0.32, 0.28, 0.24)), false)
	main.city.labels.append(["Shimoliy vokzal", s])
	_station_square()
	# tezyurar poyezd "Burgut": lokomotiv va 4 vagon
	train = Node3D.new()
	add_child(train)
	var white := CarFactory.paint(Color(0.95, 0.95, 0.95))
	var stripe: StandardMaterial3D = c.m(Color(0.1, 0.4, 0.8), 0.5)
	var glass: StandardMaterial3D = c.m(Color(0.08, 0.1, 0.12), 0.1, 0.5)
	for i in 5:
		var x := -i * 21.0
		c.box(Vector3(x, 2.2, 0), Vector3(20, 3.6, 3.0), white, false, train)
		c.box(Vector3(x, 1.4, 0), Vector3(20.05, 0.35, 3.05), stripe, false, train)
		c.box(Vector3(x, 2.8, 0), Vector3(18, 0.9, 3.05), glass, false, train)
	var nose: MeshInstance3D = c.box(Vector3(11.5, 1.9, 0), Vector3(4, 3.0, 2.8), white, false, train)
	nose.rotation.z = -0.35
	var lb := Label3D.new()
	lb.text = "BURGUT"
	lb.font_size = 80
	lb.pixel_size = 0.01
	lb.modulate = Color(0.1, 0.4, 0.8)
	lb.position = Vector3(0, 2.2, 1.55)
	train.add_child(lb)
	train.position = Vector3(-600 + RAIL_DX, 0, RAIL_Z)
	train.visible = false

## Vokzal oldi maydoni: tosh plitka, kirish eshiklari va soyabon, ustunlar, gulzorlar,
## o'rindiqlar, chiroqlar va taksi turargohi. Intro shu yerda o'tadi.
func _station_square() -> void:
	var s := STATION
	var front := s.y + 9.0
	var pav := StandardMaterial3D.new()
	pav.albedo_texture = c.paver_tex()
	pav.albedo_color = Color(0.92, 0.88, 0.8)
	pav.uv1_triplanar = true
	pav.uv1_world_triplanar = true
	pav.uv1_scale = Vector3(0.25, 0.25, 0.25)
	pav.roughness = 0.85
	c.box(Vector3(s.x, 0.05, front + 19.0), Vector3(76, 0.1, 38), pav, false)
	var stone: StandardMaterial3D = c.m(Color(0.78, 0.74, 0.68), 0.7)
	var dark: StandardMaterial3D = c.m(Color(0.06, 0.08, 0.1), 0.15, 0.6)
	var gold: StandardMaterial3D = c.m(Color(0.75, 0.6, 0.3), 0.4, 0.7)
	# kirish: shisha eshiklar, ustunlar, soyabon
	c.box(Vector3(s.x, 2.6, front + 0.1), Vector3(16, 5.2, 0.3), dark, false)
	for i in 5:
		c.box(Vector3(s.x - 6.4 + i * 3.2, 2.6, front + 0.3), Vector3(0.14, 5.2, 0.1), gold, false)
	for i in 6:
		c.cyl(Vector3(s.x - 12.5 + i * 5.0, 3.4, front + 5.2), 0.45, 0.5, 6.8, stone)
	c.box(Vector3(s.x, 7.0, front + 3.0), Vector3(30, 0.6, 6.6), stone)
	c.box(Vector3(s.x, 7.35, front + 6.2), Vector3(30, 0.3, 0.3), gold, false)
	# sharqona naqshli friz (ikat) va moviy koshin tasma
	var frieze := StandardMaterial3D.new()
	frieze.albedo_texture = UI.ikat_tex()
	frieze.uv1_scale = Vector3(18, 1, 1)
	frieze.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	frieze.roughness = 0.4
	c.box(Vector3(s.x, 8.4, front + 0.12), Vector3(70, 1.1, 0.12), frieze, false)
	c.box(Vector3(s.x, 13.2, front + 0.12), Vector3(70, 0.5, 0.14), c.m(Color(0.1, 0.4, 0.7), 0.3), false)
	# yon derazalar qatori
	for side in [-1, 1]:
		for i in 4:
			c.box(Vector3(s.x + side * (14.0 + i * 5.0), 4.0, front + 0.05), Vector3(3.2, 4.6, 0.12), dark, false)
	# gulzorlar va o'rindiqlar
	var soil: StandardMaterial3D = c.m(Color(0.25, 0.18, 0.12))
	var grass: StandardMaterial3D = c.m(Color(0.22, 0.42, 0.16))
	var flower: StandardMaterial3D = c.m(Color(0.85, 0.2, 0.28), 0.8)
	var wood: StandardMaterial3D = c.m(Color(0.45, 0.3, 0.18), 0.8)
	for side in [-1, 1]:
		var fx: float = s.x + side * 22.0
		c.box(Vector3(fx, 0.3, front + 18.0), Vector3(12, 0.6, 7), stone)
		c.box(Vector3(fx, 0.62, front + 18.0), Vector3(11.4, 0.06, 6.4), soil, false)
		for k in 14:
			var px := fx - 5.0 + float(k % 7) * 1.6
			var pz := front + 16.0 + float(k / 7) * 4.0
			c.box(Vector3(px, 0.8, pz), Vector3(0.7, 0.35, 0.7), flower if k % 3 != 0 else grass, false)
		for b in 2:
			var bz := front + 12.0 + b * 12.0
			c.box(Vector3(fx, 0.45, bz), Vector3(3.0, 0.1, 0.6), wood, false)
			c.box(Vector3(fx, 0.8, bz - 0.28), Vector3(3.0, 0.6, 0.08), wood, false)
			c.box(Vector3(fx, 0.22, bz), Vector3(2.6, 0.44, 0.4), dark, false)
	# chiroq ustunlari
	var lampm := CarFactory.glow(Color(1.0, 0.85, 0.6), 1.2)
	for i in 6:
		var lx := s.x - 30.0 + i * 12.0
		c.cyl(Vector3(lx, 2.5, front + 32.0), 0.08, 0.12, 5.0, dark, null, 8)
		var bulb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.28
		sm.height = 0.56
		bulb.mesh = sm
		bulb.material_override = lampm
		bulb.position = Vector3(lx, 5.1, front + 32.0)
		c.add_child(bulb)
	# taksi turargohi
	for i in 3:
		var car := CarFactory.build(CarFactory.SPECS[i % CarFactory.CARS], true)
		c.add_child(car)
		car.position = Vector3(s.x + 18.0 + i * 5.5, 0, front + 30.0)
		car.rotation.y = PI / 2.0
	c._sign("TAKSI", Vector3(s.x + 23.0, 3.0, front + 33.5), PI, Color(0.95, 0.75, 0.1), 120)

func _train(delta: float) -> void:
	_train_t += delta
	var t := fmod(_train_t, TRAIN_PERIOD)
	# 0-20 kirib keladi, 20-45 turadi, 45-65 jo'naydi
	var x := 0.0
	if t < 20.0:
		x = lerpf(30.0, -110.0, ease(t / 20.0, 0.4))
	elif t < 45.0:
		x = -110.0
	elif t < 65.0:
		x = lerpf(-110.0, -330.0, ease((t - 45.0) / 20.0, 2.5))
	else:
		train.visible = false
		return
	train.visible = true
	train.position = Vector3(x + RAIL_DX, 0, RAIL_Z)

func train_at_platform() -> bool:
	var t := fmod(_train_t, TRAIN_PERIOD)
	return t >= 20.0 and t < 45.0

func near_station(p: Vector3) -> bool:
	return Vector2(p.x, p.z).distance_to(STATION + Vector2(0, 13)) < 10.0

# ---------- "Sehrli shahar" bog'i ----------

func _park() -> void:
	var s := PARK
	c.plane(Vector3(s.x, 0.07, s.y), Vector2(90, 90), c.m(Color(0.78, 0.74, 0.66), 0.9))
	# qal'a
	var pink: StandardMaterial3D = c.m(Color(0.95, 0.75, 0.82), 0.7)
	var blue: StandardMaterial3D = c.m(Color(0.25, 0.45, 0.85), 0.5)
	c.box(Vector3(s.x - 20, 6, s.y + 20), Vector3(16, 12, 12), pink)
	for k in [[-8.0, -6.0], [8.0, -6.0], [-8.0, 6.0], [8.0, 6.0]]:
		var tp := Vector3(s.x - 20 + k[0], 0, s.y + 20 + k[1])
		c.cyl(tp + Vector3(0, 8, 0), 2.0, 2.0, 16, pink, null, 16)
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 2.6
		cm.height = 5.0
		cone.mesh = cm
		cone.material_override = blue
		cone.position = tp + Vector3(0, 18.5, 0)
		add_child(cone)
	# charxpalak (aylanadi)
	var wp := Vector3(s.x + 18, 0, s.y - 15)
	var steel: StandardMaterial3D = c.m(Color(0.9, 0.9, 0.92), 0.4, 0.7)
	c.strut(wp + Vector3(-3, 0, 0), wp + Vector3(0, 16, 0), 0.25, steel)
	c.strut(wp + Vector3(3, 0, 0), wp + Vector3(0, 16, 0), 0.25, steel)
	wheel = Node3D.new()
	wheel.position = wp + Vector3(0, 16, 0)
	add_child(wheel)
	var cols := [Color(1, 0.3, 0.3), Color(1, 0.85, 0.2), Color(0.3, 0.8, 1), Color(0.4, 1, 0.5)]
	for i in 12:
		var a := TAU * i / 12.0
		var spoke := MeshInstance3D.new()
		spoke.mesh = CarFactory.box_mesh(Vector3(0.12, 13.0, 0.12))
		spoke.material_override = steel
		spoke.rotation.z = a
		spoke.position = Vector3(cos(a + PI / 2.0), sin(a + PI / 2.0), 0) * 6.5
		wheel.add_child(spoke)
		var cab := MeshInstance3D.new()
		cab.mesh = CarFactory.box_mesh(Vector3(1.4, 1.4, 1.4))
		cab.material_override = c.m(cols[i % 4], 0.6)
		cab.position = Vector3(cos(a), sin(a), 0) * 13.0
		cab.name = "cab%d" % i
		wheel.add_child(cab)
		var bulb := MeshInstance3D.new()
		bulb.mesh = CarFactory.box_mesh(Vector3(0.3, 0.3, 0.3))
		bulb.material_override = CarFactory.glow(cols[(i + 1) % 4], 4.0)
		bulb.position = Vector3(cos(a), sin(a), 0.2) * 13.0
		wheel.add_child(bulb)
	c._sign("SEHRLI SHAHAR", Vector3(s.x, 9, s.y - 45.5), PI, Color(1, 0.85, 0.3), 220)
	main.city.labels.append(["\"Sehrli shahar\" bog'i", s])

func near_wheel(p: Vector3) -> bool:
	return Vector2(p.x, p.z).distance_to(PARK + Vector2(18, -15)) < 8.0

# ---------- favvoralar ----------

func _fountains() -> void:
	for fx in [108.0, 172.0]:
		for k in 3:
			var f := GPUParticles3D.new()
			var pm := ParticleProcessMaterial.new()
			pm.direction = Vector3(0, 1, 0)
			pm.spread = 6.0
			pm.initial_velocity_min = 7.0
			pm.initial_velocity_max = 8.0
			pm.gravity = Vector3(0, -9.8, 0)
			pm.scale_min = 0.5
			pm.scale_max = 1.0
			f.process_material = pm
			var qm := QuadMesh.new()
			qm.size = Vector2(0.25, 0.25)
			var sm := StandardMaterial3D.new()
			sm.albedo_color = Color(0.85, 0.92, 1.0, 0.55)
			sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
			sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			qm.material = sm
			f.draw_pass_1 = qm
			f.amount = 160
			f.lifetime = 1.7
			f.position = Vector3(fx - 6.0 + k * 6.0, 0.4, -182.0)
			add_child(f)
			fountains.append(f)

# ---------- o'zaro ta'sir ----------

func prompt(p: Vector3) -> String:
	if main.mode != "foot":
		return ""
	if near_stadium(p):
		return "E: penalti musobaqasi" + ("  ·  bugun o'yin!" if matchday() else "")
	if near_station(p):
		return "E: vokzal kassasi" + ("  ·  \"Burgut\" platformada" if train_at_platform() else "")
	if near_wheel(p):
		return "E: charxpalakda aylanish (%s so'm)" % UI.fmt(main.econ.price(30000))
	return ""

func interact() -> bool:
	if main.mode != "foot":
		return false
	var p: Vector3 = main.player_pos()
	if near_stadium(p):
		main.menus.open_shop("stadion")
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return true
	if near_station(p):
		main.menus.open_shop("vokzal")
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return true
	if near_wheel(p):
		var pr: int = main.econ.price(30000)
		if int(main.state.money) < pr:
			main.hud.toast("Pul yetmaydi", Color(1, 0.5, 0.4))
			return true
		main.state.add_money(-pr, "Sehrli shahar: charxpalak")
		main.style.bump(10.0, "charxpalak")
		main.state.hour = fmod(float(main.state.hour) + 0.5, 24.0)
		return true
	return false

func _process(delta: float) -> void:
	SpikeLog.begin("places:p")
	_sl_process(delta)
	SpikeLog.end()

func _sl_process(delta: float) -> void:
	if main == null or not main.booted:
		return
	wheel.rotation.z += delta * 0.08
	for ch in wheel.get_children():
		if ch.name.begins_with("cab"):
			(ch as Node3D).rotation.z = -wheel.rotation.z
	_train(delta)
	if not main.running:
		return
	var on: bool = main.world.season() != "Qish" and float(main.state.hour) > 7.0 and float(main.state.hour) < 23.0
	var near: bool = main.player_pos().distance_to(Vector3(140, 0, -182)) < 260.0
	for f in fountains:
		f.emitting = on and near
	if Engine.get_process_frames() % 60 == 0:
		_crowd_update()
