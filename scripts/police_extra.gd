extends Node3D
## Yo'l to'sish va vertolyot (yo'l xaritasi 19). police.gd ning qidiruv darajasini o'qiydi,
## quvish AI siga tegmaydi. 3+ yulduz: oldinda yo'l to'siladi. 4+ yulduz: vertolyot kuzatadi.
const SpikeLog = preload("res://scripts/spike_log.gd")
const CarFactory = preload("res://scripts/car_factory.gd")
const Humanoid = preload("res://scripts/humanoid.gd")
const Uniforms = preload("res://scripts/uniforms.gd")

const BLOCK_STARS := 3
const HELI_STARS := 4
const BLOCK_AHEAD := 170.0
const BLOCK_EVERY := 25.0
const BLOCK_LIFE := 70.0
const HELI_ALT := 55.0

var police
var main
var block: Node3D
var _block_t := 8.0
var _block_age := 0.0
var _siren_mats: Array = []
var heli: Node3D
var _rotor: Node3D
var _tail_rotor: Node3D
var _spot: SpotLight3D
var _heli_ang := 0.0
var _rng := RandomNumberGenerator.new()

func setup(p, m) -> void:
	police = p
	main = m
	_rng.seed = 19

func _process(delta: float) -> void:
	SpikeLog.begin("police_x")
	_sl_process(delta)
	SpikeLog.end()

func _sl_process(delta: float) -> void:
	if main == null or not main.running:
		return
	var w: int = police.wanted
	_step_block(delta, w)
	_step_heli(delta, w)
	if not _siren_mats.is_empty():
		var on := fmod(Time.get_ticks_msec() / 1000.0, 0.4) < 0.2
		for i in _siren_mats.size():
			(_siren_mats[i] as StandardMaterial3D).emission_energy_multiplier = 6.0 if (on == (i % 2 == 0)) else 0.0

# ---------- yo'l to'sish ----------

func _step_block(delta: float, w: int) -> void:
	if block != null:
		_block_age += delta
		var far: bool = block.global_position.distance_to(main.player_pos()) > 320.0
		if w < BLOCK_STARS or _block_age > BLOCK_LIFE or (far and _block_age > 15.0):
			clear_block()
		return
	if w < BLOCK_STARS or main.mode != "car" or not main.real_map:
		return
	_block_t -= delta
	if _block_t > 0.0 or absf(main.car_speed()) < 8.0:
		return
	_block_t = BLOCK_EVERY
	spawn_block(main.player_pos(), main.player_forward())

## O'yinchi yo'nalishida oldindagi yo'lni ikki militsiya mashinasi, to'siqlar va xodimlar bilan to'sadi.
func spawn_block(pp: Vector3, fwd: Vector3) -> bool:
	var g = main.city.graph if main.city != null and "graph" in main.city else null
	if g == null:
		return false
	var f2 := Vector2(fwd.x, fwd.z).normalized()
	var ahead := Vector2(pp.x, pp.z) + f2 * BLOCK_AHEAD
	var nr: Dictionary = g.nearest_road(ahead, 60.0, 2)
	if nr.is_empty():
		return false
	var e: int = nr["edge"]
	var q: Vector2 = nr["point"]
	var dir: Vector2 = nr["dir"]
	if dir.dot(f2) < 0.0:
		dir = -dir
	var right := Vector2(-dir.y, dir.x)
	var half: float = float(g.carriage_width(e)) * 0.5
	if half < 3.0:
		return false
	block = Node3D.new()
	block.name = "RoadBlock"
	add_child(block)
	block.global_position = Vector3(q.x, 0.0, q.y)
	block.rotation.y = atan2(dir.x, dir.y)
	_block_age = 0.0
	_siren_mats.clear()
	# ikki mashina yo'lga qiya turadi (orasida tor joy qoladi: urilsa to'xtatadi)
	var spec: Dictionary = CarFactory.SPECS[0].duplicate()
	for sx in [-1.0, 1.0]:
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		var model := CarFactory.build(spec, false, "police")
		body.add_child(model)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(float(spec["W"]), 1.3, float(spec["L"]))
		cs.shape = bs
		cs.position.y = 0.9
		body.add_child(cs)
		block.add_child(body)
		body.position = Vector3(sx * half * 0.45, 0.0, 0.0)
		body.rotation.y = PI / 2.0 + sx * 0.35
		if model.has_meta("siren"):
			_siren_mats.append_array(model.get_meta("siren"))
	# qizil-oq to'siqlar mashinalar oldida
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.85, 0.1, 0.1)
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.95, 0.95, 0.93)
	var n := int(half * 2.0 / 2.2)
	for i in n:
		var x := -half + 1.1 + i * 2.2
		if absf(x) < 0.8:
			continue
		var bar := Node3D.new()
		block.add_child(bar)
		bar.position = Vector3(x, 0.0, -4.5)
		for k in 4:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.42, 0.22, 0.06)
			mi.mesh = bm
			mi.material_override = red if k % 2 == 0 else white
			mi.position = Vector3(-0.63 + k * 0.42, 0.75, 0.0)
			bar.add_child(mi)
		for lx in [-0.75, 0.75]:
			var leg := MeshInstance3D.new()
			var lm := BoxMesh.new()
			lm.size = Vector3(0.05, 0.75, 0.3)
			leg.mesh = lm
			leg.material_override = white
			leg.position = Vector3(lx, 0.37, 0.0)
			bar.add_child(leg)
	# ikki PPS xodimi mashinalar orqasida
	for sx in [-1.0, 1.0]:
		var lk: Array = Uniforms.look("pps", _rng)
		var o := Humanoid.build(lk[0], lk[1], lk[2], lk[3], lk[4])
		block.add_child(o)
		o.position = Vector3(sx * (half * 0.45 + 2.6), 0.0, 3.0)
		o.rotation.y = PI
		Humanoid.play(o, "M_HandRaise" if Humanoid.has_anim(o, "M_HandRaise") else "M_Idle")
	if main.hud != null:
		main.hud.toast("Oldinda yo'l to'silgan!", Color(1, 0.4, 0.3))
	return true

func clear_block() -> void:
	if block != null:
		block.queue_free()
		block = null
	_siren_mats.clear()

# ---------- vertolyot ----------

func _step_heli(delta: float, w: int) -> void:
	if w < HELI_STARS:
		if heli != null:
			# uzoqlashib ketadi, keyin yo'qoladi
			heli.global_position += Vector3(0, 6.0, 30.0) * delta
			if heli.global_position.distance_to(main.player_pos()) > 500.0:
				heli.queue_free()
				heli = null
		return
	if heli == null:
		_build_heli()
		var pp0: Vector3 = main.player_pos()
		heli.global_position = pp0 + Vector3(240.0, HELI_ALT + 20.0, 0.0)
		if main.hud != null:
			main.hud.toast("Vertolyot kuzatyapti!", Color(1, 0.4, 0.3))
	var pp: Vector3 = main.player_pos()
	_heli_ang += delta * 0.25
	var orbit := pp + Vector3(cos(_heli_ang) * 38.0, HELI_ALT, sin(_heli_ang) * 38.0)
	var hp := heli.global_position
	var to := orbit - hp
	heli.global_position = hp + to * minf(1.0, delta * 0.6)
	var v := to * 0.6
	var yaw := atan2(v.x, v.z) if Vector2(v.x, v.z).length() > 0.5 else heli.rotation.y
	heli.rotation.y = lerp_angle(heli.rotation.y, yaw, minf(1.0, delta * 1.5))
	heli.rotation.x = clampf(Vector2(v.x, v.z).length() * 0.012, 0.0, 0.25)
	_rotor.rotation.y += delta * 32.0
	_tail_rotor.rotation.x += delta * 40.0
	# kechasi projektor o'yinchiga qaraydi
	var h: float = float(main.state.hour)
	var night := h >= 19.0 or h < 6.0
	_spot.visible = night
	if night:
		_spot.look_at(pp, Vector3.UP)

func _build_heli() -> void:
	heli = Node3D.new()
	heli.name = "Vertolyot"
	add_child(heli)
	var body_m := StandardMaterial3D.new()
	body_m.albedo_color = Color(0.94, 0.95, 0.96)
	body_m.metallic = 0.3
	body_m.roughness = 0.4
	var blue := StandardMaterial3D.new()
	blue.albedo_color = Color(0.1, 0.3, 0.75)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.08, 0.09, 0.1)
	dark.metallic = 0.5
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.15, 0.25, 0.32, 0.75)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic = 0.6
	glass.roughness = 0.1
	# kabina (cho'zilgan shar), oyna, dum
	var cab := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.3
	sm.height = 2.4
	cab.mesh = sm
	cab.scale = Vector3(1.0, 1.0, 1.7)
	cab.material_override = body_m
	heli.add_child(cab)
	var win := MeshInstance3D.new()
	var wm := SphereMesh.new()
	wm.radius = 1.0
	wm.height = 1.7
	win.mesh = wm
	win.scale = Vector3(1.05, 0.9, 1.0)
	win.position = Vector3(0, 0.25, 1.3)
	win.material_override = glass
	heli.add_child(win)
	var stripe := MeshInstance3D.new()
	var stm := CylinderMesh.new()
	stm.top_radius = 1.31
	stm.bottom_radius = 1.31
	stm.height = 0.35
	stripe.mesh = stm
	stripe.rotation.x = PI / 2.0
	stripe.scale = Vector3(1.0, 1.0, 1.0)
	stripe.position = Vector3(0, -0.2, 0)
	stripe.material_override = blue
	heli.add_child(stripe)
	for sx in [-1.0, 1.0]:
		var lb := Label3D.new()
		lb.text = "POLITSIYA"
		lb.font_size = 96
		lb.pixel_size = 0.006
		lb.modulate = Color(0.08, 0.22, 0.62)
		lb.outline_size = 0
		lb.position = Vector3(sx * 1.33, 0.15, -0.6)
		lb.rotation.y = sx * PI / 2.0
		heli.add_child(lb)
	var tail := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.18
	tm.bottom_radius = 0.42
	tm.height = 5.0
	tail.mesh = tm
	tail.rotation.x = -PI / 2.0
	tail.position = Vector3(0, 0.35, -4.2)
	tail.material_override = body_m
	heli.add_child(tail)
	var fin := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.12, 1.3, 0.8)
	fin.mesh = fm
	fin.position = Vector3(0, 0.95, -6.5)
	fin.material_override = blue
	heli.add_child(fin)
	# tirgaklar (chang'i)
	for sx in [-1.0, 1.0]:
		var sk := MeshInstance3D.new()
		var km := CylinderMesh.new()
		km.top_radius = 0.06
		km.bottom_radius = 0.06
		km.height = 3.4
		sk.mesh = km
		sk.rotation.x = PI / 2.0
		sk.position = Vector3(sx * 1.0, -1.45, 0.2)
		sk.material_override = dark
		heli.add_child(sk)
		for zz in [-0.8, 1.0]:
			var st := MeshInstance3D.new()
			var s2 := CylinderMesh.new()
			s2.top_radius = 0.04
			s2.bottom_radius = 0.04
			s2.height = 0.6
			st.mesh = s2
			st.position = Vector3(sx * 0.9, -1.15, zz)
			st.rotation.z = sx * 0.3
			st.material_override = dark
			heli.add_child(st)
	# asosiy parrak
	_rotor = Node3D.new()
	_rotor.position = Vector3(0, 1.45, 0)
	heli.add_child(_rotor)
	var hub := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.2
	hm.bottom_radius = 0.28
	hm.height = 0.35
	hub.mesh = hm
	hub.material_override = dark
	_rotor.add_child(hub)
	for k in 4:
		var bl := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.32, 0.05, 5.2)
		bl.mesh = bm
		bl.position = Vector3(0, 0.1, 0)
		bl.rotation.y = k * PI / 2.0
		var arm := Node3D.new()
		arm.rotation.y = k * PI / 2.0
		_rotor.add_child(arm)
		bl.rotation.y = 0.0
		bl.position = Vector3(0, 0.1, 2.7)
		bl.material_override = dark
		arm.add_child(bl)
	_tail_rotor = Node3D.new()
	_tail_rotor.position = Vector3(0.2, 0.95, -6.7)
	heli.add_child(_tail_rotor)
	for k in 2:
		var tb := MeshInstance3D.new()
		var tbm := BoxMesh.new()
		tbm.size = Vector3(0.04, 1.3, 0.14)
		tb.mesh = tbm
		tb.rotation.x = k * PI / 2.0
		tb.material_override = dark
		_tail_rotor.add_child(tb)
	# kechki projektor
	_spot = SpotLight3D.new()
	_spot.light_energy = 18.0
	_spot.spot_range = 140.0
	_spot.spot_angle = 9.0
	_spot.light_color = Color(1.0, 0.97, 0.9)
	_spot.shadow_enabled = false
	_spot.position = Vector3(0, -1.2, 1.6)
	heli.add_child(_spot)
	if main.snd != null:
		main.snd.loop_at("amb_heli", heli, 4.0, 40.0, 600.0)

func clear() -> void:
	clear_block()
	if heli != null:
		heli.queue_free()
		heli = null
