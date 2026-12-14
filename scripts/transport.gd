extends Node3D
const SpikeLog = preload("res://scripts/spike_log.gd")
## Jamoat transporti: velosiped va samokat ijarasi (232), avtobusda yo'lovchi (233), metro safari (49).
## Mototsikl va skuterni avtosalonda sotib olish mumkin (231).

const CarFactory = preload("res://scripts/car_factory.gd")
const UI = preload("res://scripts/ui_kit.gd")

const BUS_FARE := 2000
const METRO_FARE := 2000
const RENT := {CarFactory.BIKE: [5000, 300], CarFactory.SAMOKAT: [8000, 500]}   # boshlash, har daqiqa

var main
var racks: Array[Vector2] = []
var renting := false
var _rent_t := 0.0
var _bus: Node3D = null
var _bus_t := -1.0
var _bus_stop := Vector2.ZERO
# haqiqiy avtobus (city.buses, xarita threadi): chaqirilgan avtobus, bekat, eshik oldida turibdimi
var _rbus: Node3D = null
var _rb_stop := Vector2.INF
var _rb_here := false
var _rb_conn = null
var _fade: ColorRect

func setup(m) -> void:
	main = m
	for mt in main.city.metro:
		var p: Vector2 = mt[1] + Vector2(-4.5, 3.0)
		racks.append(p)
		_rack(p)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main.ui_root.add_child(_fade)

func _rack(p: Vector2) -> void:
	var n := Node3D.new()
	n.position = Vector3(p.x, 0, p.y)
	add_child(n)
	var metal := CarFactory.mat(Color(0.6, 0.62, 0.66), 0.35, 0.8)
	var base := MeshInstance3D.new()
	base.mesh = CarFactory.box_mesh(Vector3(3.2, 0.12, 0.5))
	base.material_override = metal
	base.position.y = 0.06
	n.add_child(base)
	var sign := Label3D.new()
	sign.text = "VELO · SAMOKAT\nijara"
	sign.font_size = 46
	sign.pixel_size = 0.006
	sign.modulate = Color(0.3, 1, 0.6)
	sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	sign.position = Vector3(0, 2.1, 0)
	n.add_child(sign)
	for i in 2:
		var b := CarFactory.build_two(CarFactory.SPECS[CarFactory.BIKE])
		b.position = Vector3(-0.8, 0, 0)
		b.rotation.y = PI / 2.0
		n.add_child(b)
		var s := CarFactory.build_two(CarFactory.SPECS[CarFactory.SAMOKAT])
		s.position = Vector3(0.9 + i * 0.6, 0, 0)
		s.rotation.y = PI / 2.0
		n.add_child(s)
		if i == 0:
			b.position.x = -1.4

# ---------- yaqin joylar ----------

func near_rack(p: Vector3) -> bool:
	for r in racks:
		if Vector2(p.x, p.z).distance_to(r) < 3.5:
			return true
	return false

func near_metro(p: Vector3) -> String:
	for mt in main.city.metro:
		if Vector2(p.x, p.z).distance_to(mt[1]) < 5.0:
			return String(mt[0])
	return ""

func near_stop(p: Vector3) -> Vector2:
	for b in main.city.bus_stops:
		if Vector2(p.x, p.z).distance_to(b) < 4.0:
			return b
	return Vector2.INF

func _buses():
	return main.city.get("buses") if main.city != null else null

## Signallarni bir marta ulash (city.buses kech paydo bo'lishi mumkin).
func _rb_connect() -> void:
	var bs = _buses()
	if bs == null or _rb_conn == bs:
		return
	_rb_conn = bs
	bs.arrived.connect(_on_bus_arrived)
	bs.departed.connect(_on_bus_departed)
	bs.fare.connect(_on_bus_fare)
	bs.player_alighted.connect(_on_bus_alighted)

func _on_bus_arrived(bus: Node3D, sp: Vector2, _nm: String) -> void:
	if bus == _rbus and sp.distance_to(_rb_stop) < 40.0:
		_rb_here = true
		main.hud.toast("Avtobus keldi! E: chiqish", UI.NEON)

func _on_bus_departed(bus: Node3D, sp: Vector2) -> void:
	var bs = _buses()
	if bus == _rbus and bs.riding != bus and sp.distance_to(_rb_stop) < 40.0 and _rb_here:
		_rb_here = false
		_rbus = null
		main.hud.toast("Avtobus ketib qoldi. E: yana kutish", Color(1, 0.7, 0.4))

func _on_bus_fare(bus: Node3D, amount: int) -> void:
	var st = main.state
	if int(st.money) < amount:
		_buses().refuse(bus)
		main.hud.toast("Yo'l kira uchun pul yo'q", Color(1, 0.5, 0.4))
		return
	st.add_money(-amount, "Avtobus yo'l kirasi")

func _on_bus_alighted(_sp: Vector2, nm: String) -> void:
	_rbus = null
	_rb_here = false
	_rb_stop = Vector2.INF
	var st = main.state
	st.stats["bus"] = int(st.stats.get("bus", 0)) + 1
	main.hud.toast("%s bekatida tushdingiz" % nm if nm != "" else "Bekatda tushdingiz", UI.CYAN)

## Manzil (yo'l belgisi yoki missiya) bo'lsa: shu bekatdan o'tadigan, manzilga eng yaqin boradigan yo'nalish.
func _best_ref(stop: Dictionary) -> String:
	var w = _dest()
	var refs: Array = stop["refs"]
	if w == null or refs.size() < 2:
		return String(refs[0]) if not refs.is_empty() else ""
	var best := String(refs[0])
	var bd := INF
	for ln in _buses().lines:
		if not ln["ref"] in refs:
			continue
		for s2 in ln["stops"]:
			var d: float = (s2["p"] as Vector2).distance_to(w)
			if d < bd:
				bd = d
				best = String(ln["ref"])
	return best

func _dest():
	var w = main.waypoint
	if w == null and main.target is Vector2:
		w = main.target
	return w

func prompt(p: Vector3) -> String:
	if main.mode != "foot":
		return ""
	var bs = _buses()
	if bs != null:
		if bs.riding != null:
			return "E: keyingi bekatda tushish  ·  " + bs.next_stop_name()
		if _rbus != null:
			var rt: Dictionary = bs.route_of(_rbus)
			if _rb_here:
				return "E: №%s avtobusga chiqish (%s so'm)" % [String(rt.get("ref", "")), UI.fmt(bs.FARE)]
			return "№%s avtobus kelmoqda..." % String(rt.get("ref", ""))
	if _bus_t >= 0.0:
		return "Avtobus kutilmoqda... %d s" % int(_bus_t) if _bus == null else "E: avtobusga chiqish (%s so'm)" % UI.fmt(BUS_FARE)
	if near_rack(p):
		return "E: velosiped yoki samokat ijarasi"
	var m := near_metro(p)
	if m != "":
		return "E: metroga tushish \"%s\"" % m
	if bs != null and not bs.stops_near(Vector2(p.x, p.z), 18.0).is_empty():
		return "E: avtobus kutish"
	if near_stop(p) != Vector2.INF:
		return "E: avtobus kutish"
	return ""

func interact() -> bool:
	if main.mode != "foot":
		return false
	var p: Vector3 = main.player_pos()
	if _bus != null and _bus_t >= 0.0:
		_board_bus()
		return true
	var bs = _buses()
	if bs != null:
		if bs.riding != null:
			bs.request_stop(bs.riding)
			main.hud.toast("Keyingi bekatda tushasiz", UI.CYAN)
			return true
		if _rbus != null and is_instance_valid(_rbus):
			if _rb_here and bs.board_player(_rbus):
				var w = _dest()
				if w != null:
					bs.ride_to(_rbus, w)
				var rt: Dictionary = bs.route_of(_rbus)
				main.hud.toast("№%s  ·  %s" % [String(rt.get("ref", "")), String(rt.get("name", ""))], UI.CYAN)
			return true
		var near: Array = bs.stops_near(Vector2(p.x, p.z), 18.0)
		if not near.is_empty() and not near_rack(p) and near_metro(p) == "":
			var stop: Dictionary = near[0]
			var ref := _best_ref(stop)
			_rbus = bs.request_bus(stop["p"], ref)
			if _rbus != null:
				_rb_stop = stop["p"]
				_rb_here = false
				main.hud.toast("№%s avtobus kutilmoqda  ·  %s" % [ref, String(stop["name"])], UI.CYAN)
				return true
	if near_rack(p):
		main.menus.open_shop("ijara")
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return true
	var mn := near_metro(p)
	if mn != "":
		# metro bekatiga kirish: kassa, turniket, eskalator, platforma, vagon (ichki xona)
		for i in main.city.metro.size():
			if String(main.city.metro[i][0]) == mn:
				main.interiors.metro_idx = i
				break
		main.interiors.enter("metro")
		return true
	var s := near_stop(p)
	if s != Vector2.INF and _bus_t < 0.0:
		_bus_stop = s
		_bus_t = randf_range(6.0, 14.0) / maxf(0.5, main.world.rush_k())
		main.hud.toast("Avtobus kutilmoqda: ~%d soniya" % int(_bus_t), UI.CYAN)
		return true
	return false

# ---------- ijara ----------

func rent(idx: int) -> String:
	var st = main.state
	var price: int = main.econ.price(int(RENT[idx][0]))
	if not st.sim:
		return "Ijara ilova orqali: SIM karta kerak."
	if int(st.money) < price:
		return "Pul yetmaydi"
	st.add_money(-price, "Ijara: " + String(CarFactory.SPECS[idx]["name"]))
	main.set_temp_vehicle(idx, "")
	renting = true
	_rent_t = 0.0
	main._snap_camera()
	return "Yaxshi yo'l! Har daqiqa %s so'm. Tushish: F" % UI.fmt(main.econ.price(int(RENT[idx][1])))

func _end_rent() -> void:
	renting = false
	main.restore_vehicle()
	main.car.reset_to(main.state.car_pos, main.state.car_heading)
	main.hud.toast("Ijara tugadi. Rahmat!", UI.CYAN)

# ---------- avtobus va metro ----------

func _target_stop() -> Vector2:
	var w = main.waypoint
	if w == null and main.target is Vector2:
		w = main.target   # missiya manzili (masalan, avtomaktab)
	var best := _bus_stop
	if w == null:
		# manzil yo'q: tasodifiy uzoq bekat
		var stops: Array = main.city.bus_stops
		return stops[randi() % stops.size()]
	var bd := INF
	for b in main.city.bus_stops:
		var d: float = (b as Vector2).distance_to(w)
		if d < bd:
			bd = d
			best = b
	return best

func _spawn_bus() -> void:
	# shahar avtobusi: 11 m kuzov, deraza qatori, eshiklar, g'ildiraklar
	_bus = Node3D.new()
	add_child(_bus)
	var body := CarFactory.paint(Color(0.12, 0.42, 0.85))
	var glass := CarFactory.mat(Color(0.08, 0.12, 0.16), 0.1, 0.4)
	var dark := CarFactory.mat(Color(0.05, 0.05, 0.06), 0.8)
	var parts := [[Vector3(0, 1.55, 0), Vector3(2.5, 2.5, 11.0), body], [Vector3(0, 2.05, 0), Vector3(2.52, 0.95, 10.4), glass],
		[Vector3(0, 2.0, 5.51), Vector3(2.3, 1.3, 0.04), glass], [Vector3(-1.26, 1.2, 3.6), Vector3(0.04, 1.9, 1.1), glass],
		[Vector3(-1.26, 1.2, -1.0), Vector3(0.04, 1.9, 1.1), glass], [Vector3(0, 0.45, 0), Vector3(2.4, 0.3, 10.6), dark]]
	for pr in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = CarFactory.box_mesh(pr[1])
		mi.material_override = pr[2]
		mi.position = pr[0]
		_bus.add_child(mi)
	for z in [3.6, -3.4]:
		for x in [-1.15, 1.15]:
			var w := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.5
			cm.bottom_radius = 0.5
			cm.height = 0.3
			w.mesh = cm
			w.material_override = dark
			w.rotation.z = PI / 2.0
			w.position = Vector3(x, 0.5, z)
			_bus.add_child(w)
	var lbl := Label3D.new()
	var rn: int = main.tablo.next_route(_bus_stop) if main.tablo != null else -1
	lbl.text = "%d" % (rn if rn > 0 else 10 + randi() % 140)
	lbl.font_size = 90
	lbl.pixel_size = 0.006
	lbl.modulate = Color(1, 0.8, 0.2)
	lbl.position = Vector3(0, 2.75, 5.53)
	_bus.add_child(lbl)
	# bekat yo'l o'qidan 13 m chetda: avtobus yaqin bo'lakka, yo'l bo'ylab turadi
	var pos := _bus_stop
	var rot := 0.0
	for g in [-480.0, -240.0, 0.0, 240.0, 480.0]:
		if absf(absf(_bus_stop.y - g) - 13.0) < 0.5:
			pos.y = g + signf(_bus_stop.y - g) * 5.5
			rot = PI / 2.0
			break
		if absf(absf(_bus_stop.x - g) - 13.0) < 0.5:
			pos.x = g + signf(_bus_stop.x - g) * 5.5
			break
	_bus.position = Vector3(pos.x, 0, pos.y)
	_bus.rotation.y = rot
	# haqiqiy xaritada: bekat oldidagi o'ng bo'lakda, eshiklar trotuar tomonda
	if main.real_map and main.city.graph:
		# avtobus katta yo'lda to'xtaydi (dublyor/xizmat yo'li tor): avval 2-darajali yo'l
		var nr := _bus_road(_bus_stop)
		if not nr.is_empty():
			var d: Vector2 = nr["dir"]
			var side := 1.0 if float(nr["off"]) >= 0.0 else -1.0
			var rt := Vector2(-d.y, d.x) * side
			var cw: float = main.city.graph.carriage_width(int(nr["edge"]))
			var c: Vector2 = nr["point"] + rt * maxf(1.4, cw / 2.0 - 1.6)
			var x := -Vector3(rt.x, 0, rt.y)
			_bus.global_transform = Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), Vector3(c.x, 0, c.y))

## Avtobus to'xtaydigan yo'l: 32 m ichidagi kamida 6 m kenglikdagi eng yaqin yo'l (dublyor torligi uchun).
func _bus_road(p: Vector2) -> Dictionary:
	var g = main.city.graph
	var best := {}
	var bd := INF
	for e in g.edges_near(p, 32.0):
		if g.carriage_width(e) < 6.0:
			continue
		var line: PackedVector2Array = g.e_pts[e]
		for i in line.size() - 1:
			var q := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
			var d := q.distance_to(p)
			if d < bd:
				var dir := (line[i + 1] - line[i]).normalized()
				var off := (p - q).dot(Vector2(-dir.y, dir.x))
				bd = d
				best = {"edge": e, "point": q, "dir": dir, "off": off}
	if best.is_empty():
		best = g.nearest_road(p, 30.0, 1)
	return best

func _board_bus() -> void:
	var st = main.state
	if int(st.money) < BUS_FARE:
		main.hud.toast("Yo'l kira uchun pul yo'q", Color(1, 0.5, 0.4))
		return
	st.add_money(-BUS_FARE, "Avtobus yo'l kirasi")
	var to := _target_stop()
	_travel(Vector3(to.x, 0.3, to.y), _bus_stop.distance_to(to) / 1000.0 * 6.0 / 25.0, "Avtobus manzilga yetdi")
	_bus.queue_free()
	_bus = null
	_bus_t = -1.0
	st.stats["bus"] = int(st.stats.get("bus", 0)) + 1

func metro_to(i: int) -> void:
	var st = main.state
	if int(st.money) < METRO_FARE:
		main.hud.toast("Yo'l kira uchun pul yo'q", Color(1, 0.5, 0.4))
		return
	var from: Vector3 = main.player_pos()
	var mt: Array = main.city.metro[i]
	var p: Vector2 = mt[1]
	st.add_money(-METRO_FARE, "Metro yo'l kirasi")
	st.stats["metro"] = int(st.stats.get("metro", 0)) + 1
	_travel(Vector3(p.x + 3.0, 0.3, p.y + 3.0), Vector2(from.x, from.z).distance_to(p) / 1000.0 * 6.0 / 40.0 + 0.1, "Metro: \"%s\" bekati" % mt[0])

## Qora ekran orqali ko'chish: yo'lda o'tgan soatlar qo'shiladi.
func _travel(to: Vector3, hours: float, msg: String) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.35)
	tw.tween_callback(func():
		main.foot.position = to
		main.foot.velocity = Vector3.ZERO
		main.state.hour = fmod(float(main.state.hour) + hours, 24.0)
		main._snap_camera()
		main.hud.toast(msg, UI.CYAN))
	tw.tween_interval(0.4)
	tw.tween_property(_fade, "color:a", 0.0, 0.5)

func _process(delta: float) -> void:
	SpikeLog.begin("transport:p")
	_sl_process(delta)
	SpikeLog.end()

func _sl_process(delta: float) -> void:
	if main == null or not main.running:
		return
	if renting:
		if not main.temp_vehicle:
			renting = false
		elif main.mode == "foot":
			_end_rent()
		else:
			_rent_t += delta
			if _rent_t >= 60.0:
				_rent_t = 0.0
				var per: int = main.econ.price(int(RENT.get(main.car.idx, [0, 300])[1]))
				if int(main.state.money) < per:
					main.hud.toast("Ijara uchun pul tugadi", Color(1, 0.5, 0.4))
				else:
					main.state.add_money(-per, "Ijara: daqiqa")
	_rb_connect()
	if _rbus != null:
		var bs = _buses()
		var q: Vector3 = main.player_pos()
		if not is_instance_valid(_rbus) or (bs.riding == null and (Vector2(q.x, q.z).distance_to(_rb_stop) > 30.0 or main.mode != "foot")):
			_rbus = null
			_rb_here = false
	if _bus_t >= 0.0:
		var pp: Vector3 = main.player_pos()
		if Vector2(pp.x, pp.z).distance_to(_bus_stop) > 12.0 or main.mode != "foot":
			_bus_t = -1.0
			if _bus:
				_bus.queue_free()
				_bus = null
			return
		if _bus == null:
			_bus_t -= delta
			if _bus_t <= 0.0:
				_bus_t = 0.0
				_spawn_bus()
				main.hud.toast("Avtobus keldi! E: chiqish", UI.NEON)
