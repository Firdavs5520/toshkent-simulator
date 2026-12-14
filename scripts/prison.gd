extends Node3D
## O'ynaladigan qamoqxona (yo'l xaritasi 22): kameralar kunduzi ochiladi, kechasi yopiladi,
## hovlida ish (muddatni qisqartiradi), darvoza yuk mashinasi uchun vaqti-vaqti bilan ochiladi.
## Qochish: darvoza ochiq paytda soqchi ko'rmasa chiqib ketish mumkin (3 yulduz qidiruv).
## Zo'ravonlik yo'q: ko'rib qolsa soqchi kameraga qaytaradi va muddat qo'shiladi.
const SpikeLog = preload("res://scripts/spike_log.gd")
const Humanoid = preload("res://scripts/humanoid.gd")
const Uniforms = preload("res://scripts/uniforms.gd")
const CarFactory = preload("res://scripts/car_factory.gd")

const HALF := 35.0          # devorlar markazdan
const GATE_W := 14.0
const GATE_EVERY := 45.0    # darvoza har necha soniyada ochiladi
const GATE_OPEN := 11.0     # qancha ochiq turadi
const SEE_DIST := 17.0
const SEE_COS := 0.5        # ~120 daraja ko'rish
const WORK_CUT := 15.0      # bir smena muddatni shuncha qisqartiradi
const WORK_PAY := 5000
const CAUGHT_ADD := 30.0
const CELLS := 4
const CELL_W := 3.2
const CELL_D := 3.0
const MY_CELL := 1

var main
var built := false
var c := Vector2.ZERO
var gate_l: Node3D
var gate_r: Node3D
var gate_open := 0.0        # 0 yopiq .. 1 ochiq
var _gate_t := GATE_EVERY * 0.5
var _gate_want := false
var doors: Array = []       # kamera panjara eshiklari
var door_open := 0.0
var guards: Array = []      # {node, path, i, gate}
var van: Node3D
var bench: Node3D
var _work_t := 0.0
var _caught_t := 0.0
var _night_warned := false
var _rng := RandomNumberGenerator.new()

func setup(m) -> void:
	main = m
	_rng.seed = 22

func _process(delta: float) -> void:
	SpikeLog.begin("prison")
	_sl_process(delta)
	SpikeLog.end()

func _sl_process(delta: float) -> void:
	if main == null or not main.running:
		return
	c = main.prison_pos()
	var pp: Vector3 = main.player_pos()
	var near := Vector2(pp.x, pp.z).distance_to(c) < 160.0
	if not built and (near or main.in_prison > 0.0):
		_build()
	elif built and not near and main.in_prison <= 0.0:
		_free()
	if not built:
		return
	_step_gate(delta)
	_step_doors(delta)
	_step_guards(delta)
	if main.in_prison > 0.0:
		_step_inmate(delta, pp)

# ---------- qurish ----------

func _mat(col: Color, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, collide := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		sb.add_child(cs)
		mi.add_child(sb)
	return mi

## Panjara: tik temir chiviqlar + yuqori/pastki ko'ndalang.
func _bars(parent: Node3D, w: float, h: float, mat: Material) -> void:
	var n := int(w / 0.14)
	for i in n + 1:
		var x := -w * 0.5 + i * (w / float(n))
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.018
		cm.bottom_radius = 0.018
		cm.height = h
		cm.radial_segments = 6
		cm.rings = 1
		mi.mesh = cm
		mi.position = Vector3(x, h * 0.5, 0)
		mi.material_override = mat
		parent.add_child(mi)
	for y in [0.05, h * 0.5, h - 0.05]:
		_box(parent, Vector3(w, 0.05, 0.05), Vector3(0, y, 0), mat)

func _build() -> void:
	built = true
	global_position = Vector3(c.x, 0.0, c.y)
	var steel := _mat(Color(0.32, 0.34, 0.36), 0.45, 0.7)
	var dark := _mat(Color(0.2, 0.21, 0.22), 0.6, 0.5)
	var wall := _mat(Color(0.62, 0.6, 0.56), 0.9)
	var floor_m := _mat(Color(0.5, 0.49, 0.46), 0.95)
	# darvoza: ikki surma tabaqa (to'qnashuv bilan)
	gate_l = AnimatableBody3D.new()
	gate_r = AnimatableBody3D.new()
	for gi in 2:
		var g: AnimatableBody3D = [gate_l, gate_r][gi]
		g.sync_to_physics = false
		add_child(g)
		g.position = Vector3((-1.0 if gi == 0 else 1.0) * GATE_W * 0.25, 0.0, HALF)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(GATE_W * 0.5, 6.0, 0.4)
		cs.shape = bs
		cs.position.y = 3.0
		g.add_child(cs)
		_box(g, Vector3(GATE_W * 0.5, 6.0, 0.18), Vector3(0, 3.0, 0), dark)
		for k in 5:
			_box(g, Vector3(GATE_W * 0.5, 0.12, 0.26), Vector3(0, 0.6 + k * 1.2, 0), steel)
	# ogohlantiruvchi chiroq darvoza ustida
	var lamp := _box(self, Vector3(0.5, 0.3, 0.3), Vector3(GATE_W * 0.5 + 0.6, 7.4, HALF + 0.3), CarFactory.glow(Color(1.0, 0.6, 0.1), 0.0))
	lamp.name = "GateLamp"
	# kameralar qatori: asosiy bino oldida (bino z = -18, old yuzi -11)
	var row_z := -11.0 + CELL_D * 0.5 + 0.05
	var x0 := -CELL_W * CELLS * 0.5
	_box(self, Vector3(CELL_W * CELLS + 0.3, 0.12, CELL_D + 0.4), Vector3(0, 0.06, row_z), floor_m)
	_box(self, Vector3(CELL_W * CELLS + 0.3, 0.25, CELL_D + 0.4), Vector3(0, 3.35, row_z), wall)
	for i in CELLS + 1:
		_box(self, Vector3(0.25, 3.3, CELL_D), Vector3(x0 + i * CELL_W, 1.65, row_z), wall, true)
	for i in CELLS:
		var cx := x0 + CELL_W * (i + 0.5)
		# karavot va kichik stol
		_box(self, Vector3(0.9, 0.45, 2.0), Vector3(cx - 0.9, 0.35, row_z - 0.3), _mat(Color(0.35, 0.38, 0.42), 0.8))
		_box(self, Vector3(0.85, 0.1, 1.9), Vector3(cx - 0.9, 0.62, row_z - 0.3), _mat(Color(0.78, 0.78, 0.74), 0.9))
		_box(self, Vector3(0.6, 0.7, 0.45), Vector3(cx + 1.0, 0.35, row_z - 1.0), _mat(Color(0.45, 0.42, 0.36), 0.8))
		# panjara: devor qismi + surma eshik
		var front := Node3D.new()
		add_child(front)
		front.position = Vector3(cx - CELL_W * 0.25, 0.0, row_z + CELL_D * 0.5)
		_bars(front, CELL_W * 0.5 - 0.15, 3.2, steel)
		var door := AnimatableBody3D.new()
		door.sync_to_physics = false
		add_child(door)
		door.position = Vector3(cx + CELL_W * 0.25, 0.0, row_z + CELL_D * 0.5 + 0.08)
		var dcs := CollisionShape3D.new()
		var dbs := BoxShape3D.new()
		dbs.size = Vector3(CELL_W * 0.5 - 0.15, 3.2, 0.12)
		dcs.shape = dbs
		dcs.position.y = 1.6
		door.add_child(dcs)
		_bars(door, CELL_W * 0.5 - 0.15, 3.2, steel)
		doors.append({"node": door, "x": door.position.x})
		var num := Label3D.new()
		num.text = str(i + 1)
		num.font_size = 64
		num.pixel_size = 0.004
		num.position = Vector3(cx, 3.6, row_z + CELL_D * 0.5 + 0.2)
		num.modulate = Color(0.95, 0.95, 0.9)
		add_child(num)
	# hovlida ish joyi: duradgorlik dastgohi
	bench = Node3D.new()
	add_child(bench)
	bench.position = Vector3(18.0, 0.0, 6.0)
	_box(bench, Vector3(2.4, 0.08, 1.0), Vector3(0, 0.9, 0), _mat(Color(0.55, 0.4, 0.25), 0.8))
	for lx in [-1.1, 1.1]:
		for lz in [-0.4, 0.4]:
			_box(bench, Vector3(0.08, 0.9, 0.08), Vector3(lx, 0.45, lz), _mat(Color(0.4, 0.3, 0.2), 0.8))
	for k in 5:
		_box(bench, Vector3(1.6, 0.06, 0.18), Vector3(0.6, 0.06 + k * 0.07, 1.4), _mat(Color(0.7, 0.55, 0.35), 0.8))
	_box(bench, Vector3(0.5, 0.08, 0.3), Vector3(-0.5, 0.98, 0.1), _mat(Color(0.75, 0.6, 0.4), 0.7))
	# ovqat stollari
	for k in 2:
		_box(self, Vector3(3.0, 0.08, 0.9), Vector3(-18.0, 0.8, 4.0 + k * 3.0), _mat(Color(0.5, 0.52, 0.55), 0.6, 0.3))
		for sz in [-0.75, 0.75]:
			_box(self, Vector3(3.0, 0.06, 0.35), Vector3(-18.0, 0.45, 4.0 + k * 3.0 + sz), _mat(Color(0.5, 0.52, 0.55), 0.6, 0.3))
	# soqchilar: biri darvozada, biri hovlida aylanib yuradi
	var yard := PackedVector3Array([Vector3(-22, 0, -4), Vector3(22, 0, -4), Vector3(22, 0, 24), Vector3(-22, 0, 24)])
	for gi in 2:
		var lk: Array = Uniforms.look("iib", _rng)
		var gm := Humanoid.build(lk[0], lk[1], lk[2], lk[3], lk[4])
		add_child(gm)
		if gi == 0:
			gm.position = Vector3(GATE_W * 0.5 + 2.0, 0.0, HALF - 3.0)
			gm.rotation.y = 0.0
			Humanoid.play(gm, "M_Idle")
			guards.append({"node": gm, "gate": true})
		else:
			gm.position = yard[0]
			Humanoid.play(gm, "Walk_Formal" if Humanoid.has_anim(gm, "Walk_Formal") else "Walk")
			guards.append({"node": gm, "gate": false, "path": yard, "i": 1})
	# yuk mashinasi (darvoza ochilganda kirib-chiqadi)
	var spec: Dictionary = CarFactory.SPECS[0].duplicate()
	spec["col"] = Color(0.3, 0.36, 0.3)
	van = CarFactory.build(spec, false)
	add_child(van)
	van.position = Vector3(0, 0, HALF + 14.0)
	van.rotation.y = PI

func _free() -> void:
	for ch in get_children():
		ch.queue_free()
	doors.clear()
	guards.clear()
	gate_l = null
	gate_r = null
	van = null
	bench = null
	built = false

# ---------- darvoza va eshiklar ----------

func _step_gate(delta: float) -> void:
	_gate_t -= delta
	if _gate_t <= 0.0:
		_gate_want = not _gate_want
		_gate_t = GATE_OPEN if _gate_want else GATE_EVERY
		if _gate_want and main.in_prison > 0.0 and main.hud != null:
			main.hud.overhear("Soqchi", "Darvozani oching, yuk mashinasi keldi!", 3.0)
	gate_open = move_toward(gate_open, 1.0 if _gate_want else 0.0, delta * 0.35)
	var slide := gate_open * GATE_W * 0.5
	gate_l.position.x = -GATE_W * 0.25 - slide
	gate_r.position.x = GATE_W * 0.25 + slide
	var lamp: MeshInstance3D = get_node_or_null("GateLamp")
	if lamp != null:
		var mt := lamp.material_override as StandardMaterial3D
		mt.emission_energy_multiplier = (4.0 if fmod(Time.get_ticks_msec() / 400.0, 2.0) < 1.0 else 0.5) if gate_open > 0.02 else 0.0
	# yuk mashinasi: ochilganda hovliga kiradi, yopilishdan oldin chiqadi
	var t := 1.0 - _gate_t / GATE_OPEN if _gate_want else 0.0
	var vz := HALF + 14.0
	if _gate_want and gate_open > 0.6:
		vz = lerpf(HALF + 14.0, HALF - 8.0, clampf(sin(clampf(t, 0.0, 1.0) * PI) * 1.4, 0.0, 1.0))
	van.position.z = move_toward(van.position.z, vz, delta * 6.0)

func _cells_open() -> bool:
	var h: float = float(main.state.hour)
	return h >= 7.0 and h < 21.0

func _step_doors(delta: float) -> void:
	door_open = move_toward(door_open, 1.0 if _cells_open() else 0.0, delta * 0.6)
	for d in doors:
		(d["node"] as Node3D).position.x = float(d["x"]) - door_open * (CELL_W * 0.5 - 0.2)

func _step_guards(delta: float) -> void:
	for g in guards:
		if g["gate"]:
			continue
		var n: Node3D = g["node"]
		var path: PackedVector3Array = g["path"]
		var tgt := path[int(g["i"])]
		var to := tgt - n.position
		to.y = 0.0
		if to.length() < 0.5:
			g["i"] = (int(g["i"]) + 1) % path.size()
			continue
		var dir := to.normalized()
		n.position += dir * 1.3 * delta
		n.rotation.y = lerp_angle(n.rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 4.0))

## Soqchi o'yinchini ko'ryaptimi (masofa + ko'rish burchagi).
func seen_by_guard(pp: Vector3) -> bool:
	for g in guards:
		var n: Node3D = g["node"]
		var to := pp - n.global_position
		to.y = 0.0
		var d := to.length()
		if d > SEE_DIST:
			continue
		if d < 3.0:
			return true
		var f := n.global_transform.basis.z
		if Vector2(f.x, f.z).normalized().dot(Vector2(to.x, to.z) / d) > SEE_COS:
			return true
	return false

# ---------- mahbus ----------

func cell_pos() -> Vector3:
	var x0 := -CELL_W * CELLS * 0.5
	return global_position + Vector3(x0 + CELL_W * (MY_CELL + 0.5) - 0.2, 0.3, -11.0 + CELL_D * 0.5 - 0.3)

## Ushlanganda chaqiriladi: kameraga qo'yadi.
func enter() -> void:
	c = main.prison_pos()
	if not built:
		_build()
	main.foot.position = cell_pos()
	main.foot.velocity = Vector3.ZERO
	_night_warned = false

## Hovlidan chiqib bo'lmaydi: faqat darvoza ochiq paytda o'rtadagi teshikdan.
func clamp_player() -> void:
	var f: Node3D = main.foot
	var lp := f.global_position - global_position
	var through_gate := gate_open > 0.75 and absf(lp.x) < GATE_W * 0.5 * gate_open - 0.6
	lp.x = clampf(lp.x, -HALF + 3.0, HALF - 3.0) if lp.z < HALF - 1.0 or not through_gate else lp.x
	lp.z = clampf(lp.z, -HALF + 3.0, (HALF + 16.0) if through_gate or lp.z > HALF + 0.5 else HALF - 3.0)
	f.global_position = global_position + lp

func _step_inmate(delta: float, pp: Vector3) -> void:
	var lp := pp - global_position
	# qochish: darvozadan tashqariga chiqdi
	if lp.z > HALF + 4.0:
		if seen_by_guard(pp):
			_caught("Soqchi ko'rib qoldi! Kameraga qaytarildingiz, muddat +%d s" % int(CAUGHT_ADD))
		else:
			_escaped()
		return
	# darvoza oldida soqchi ko'rsa ogohlantiradi
	if lp.z > HALF - 5.0 and absf(lp.x) < GATE_W:
		_caught_t += delta if seen_by_guard(pp) else -delta
		_caught_t = maxf(_caught_t, 0.0)
		if _caught_t > 1.2:
			_caught("Darvozaga yaqinlashmang! Kameraga qaytarildingiz, muddat +%d s" % int(CAUGHT_ADD))
			return
	# kechasi kamerada bo'lish kerak
	if not _cells_open() and door_open < 0.05:
		var cp := cell_pos()
		if Vector2(pp.x, pp.z).distance_to(Vector2(cp.x, cp.z)) > CELL_W:
			if not _night_warned:
				_night_warned = true
				main.hud.overhear("Soqchi", "Chiroq o'chdi! Hamma kamerasiga!", 3.0)
			main.foot.position = cp
	elif _cells_open():
		_night_warned = false
	# ish
	if _work_t > 0.0:
		_work_t -= delta
		if _work_t <= 0.0:
			main.in_prison = maxf(1.0, float(main.in_prison) - WORK_CUT)
			main.state.add_money(WORK_PAY, "Qamoqda ish haqi")
			main.hud.toast("Smena tugadi: muddat -%d s, +%s so'm" % [int(WORK_CUT), main.fmt(WORK_PAY)], Color(0.6, 0.9, 0.6))
			Humanoid.play(main.foot.model, "M_Idle")

func _caught(msg: String) -> void:
	_caught_t = 0.0
	main.in_prison = float(main.in_prison) + CAUGHT_ADD
	main.foot.position = cell_pos()
	main.foot.velocity = Vector3.ZERO
	main.hud.toast(msg, Color(1, 0.45, 0.35))
	if main.snd != null:
		main.snd.play("ui_error", -4.0, "UI")

func _escaped() -> void:
	main.in_prison = 0.0
	main.state.prison = 0.0
	main.state.stats["escape"] = int(main.state.stats.get("escape", 0)) + 1
	main.state.rep = int(main.state.rep) - 10
	main.police.wanted = 3
	main.police.lost_t = 0.0
	main.radio.siren(true)
	main.hud.toast("Qochdingiz! Qidiruv: 3 yulduz", Color(1, 0.4, 0.3))
	main.state.message("Yangiliklar", "Qamoqxonadan bir mahbus qochib ketdi. Militsiya qidiruv e'lon qildi.")

func working() -> bool:
	return _work_t > 0.0

func prompt(pp: Vector3) -> String:
	if not built or main.in_prison <= 0.0 or _work_t > 0.0:
		return ""
	if pp.distance_to(bench.global_position) < 2.2:
		return "E: dastgohda ishlash (muddat -%d s)" % int(WORK_CUT)
	return ""

func interact() -> bool:
	if prompt(main.player_pos()) == "":
		return false
	_work_t = 6.0
	var m: Node3D = main.foot.model
	Humanoid.play(m, "M_Dig" if Humanoid.has_anim(m, "M_Dig") else "M_IdleShift", 0.8)
	main.hud.toast("Ishlayapsiz...", Color(0.8, 0.85, 0.9))
	return true
