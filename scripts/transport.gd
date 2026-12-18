extends Node3D
const SpikeLog = preload("res://scripts/spike_log.gd")
## Jamoat transporti: velosiped va samokat ijarasi (232), avtobusda yo'lovchi (233), metro safari (49).
## Mototsikl va skuterni avtosalonda sotib olish mumkin (231).

const CarFactory = preload("res://scripts/car_factory.gd")
const UI = preload("res://scripts/ui_kit.gd")
const Sound = preload("res://scripts/sound.gd")
const Humanoid = preload("res://scripts/humanoid.gd")
const TP = preload("res://scripts/transit_plan.gd")
const BusSeq = preload("res://scripts/bus_seq.gd")
const TaxiRide = preload("res://scripts/taxi_ride.gd")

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
# haqiqiy avtobus (city.buses, xarita threadi): jadval bo'yicha keladi, o'yinchi eshikdan kiradi,
# ichida validator yoki haydovchiga to'laydi, "To'xtash" tugmasini bosib tushadi (circle+E yo'q).
var _rb_conn = null
var _rb_pay := 0          # minganda to'lanmagan yo'l kira
var _rb_stop_req := false # "To'xtash" tugmasi bosilgan
var _rb_wait := 0.0       # bekatda kutish vaqti (jadval kafolati uchun)
var _rb_wait_p := Vector2.INF
var _fade: ColorRect
# yo'l rejasi (transit_plan.gd): mashinasiz odam uchun manzilgacha piyoda + avtobus/metro yo'riqnomasi
var plan := {}            # TP.plan natijasi (joriy joydan), bo'sh = reja yo'q
var _plan_t := 0.0
var _plan_to = null       # reja tuzilgan manzil
var _plan_req := Vector2.INF   # avtobus chaqirilgan bekat (bir marta)
var bseq: Node              # avtobusga chiqish/tushish sahnasi
var taxi: Node              # taksi safari (taxi_ride.gd)
var _ride_bus: Node3D = null
var _left_bus: Node3D = null  # hozirgina tushilgan avtobus: eshigi yana "kirish" taklif qilmaydi

func setup(m) -> void:
	main = m
	bseq = BusSeq.new()
	bseq.main = m
	add_child(bseq)
	taxi = TaxiRide.new()
	taxi.main = m
	add_child(taxi)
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

func _on_bus_arrived(bus: Node3D, _sp: Vector2, nm: String) -> void:
	var bs = _buses()
	if bus != bs.riding:
		return
	var nx: String = bs.next_stop_name()
	main.hud.toast("Bekat: %s.  Keyingi bekat: %s" % [nm, nx], UI.CYAN)
	var w = _dest()
	if w != null and not _rb_stop_req and _next_is_dest(bs, w):
		main.hud.toast("Keyingi bekat manzilingizga eng yaqin: E bilan To'xtash tugmasini bosing", UI.NEON)

func _on_bus_departed(_bus: Node3D, _sp: Vector2) -> void:
	pass

## Yo'l kira kiraverishda emas, ichkarida to'lanadi (validator yoki haydovchi): faqat pul yetishini tekshiramiz.
func _on_bus_fare(bus: Node3D, amount: int) -> void:
	if int(main.state.money) < amount:
		_buses().refuse(bus)
		main.hud.toast("Yo'l kira uchun pul yo'q (%s so'm)" % UI.fmt(amount), Color(1, 0.5, 0.4))
		return
	_rb_pay = amount

func _on_bus_alighted(_sp: Vector2, nm: String) -> void:
	var st = main.state
	if _rb_pay > 0:
		_pay_bus(false)   # to'lamagan bo'lsa tushishda haydovchiga naqd beradi
	# turib, eshikka borib, trotuarga tushadi (avtobus shu vaqt eshigini ochiq tutadi)
	if is_instance_valid(_ride_bus):
		var b: Node3D = _ride_bus
		_left_bus = b
		var dur: float = bseq.alight(b, main.foot.global_position, func(): _plan_t = 0.0)
		var bd: Dictionary = _buses()._dict(b)
		if not bd.is_empty():
			bd["t"] = maxf(float(bd["t"]), dur + 1.6)
	_ride_bus = null
	_rb_stop_req = false
	st.stats["bus"] = int(st.stats.get("bus", 0)) + 1
	main.hud.toast("%s bekatida tushdingiz" % nm if nm != "" else "Bekatda tushdingiz", UI.CYAN)

## Keyingi bekat qolgan bekatlar ichida manzilga eng yaqinmi.
func _next_is_dest(bs, w: Vector2) -> bool:
	var b: Dictionary = bs._dict(bs.riding)
	if b.is_empty():
		return false
	var stops: Array = b["line"]["stops"]
	var ni := int(b["next"])
	if ni >= stops.size():
		return false
	var dn: float = (stops[ni]["p"] as Vector2).distance_to(w)
	for i in range(ni + 1, stops.size()):
		if (stops[i]["p"] as Vector2).distance_to(w) < dn:
			return false
	return true

func _pay_bus(card: bool) -> void:
	var st = main.state
	var bs = _buses()
	var rt: Dictionary = bs.route_of(bs.riding) if bs.riding != null else {}
	var ref := String(rt.get("ref", ""))
	st.add_money(-_rb_pay, "Avtobus №%s yo'l kirasi" % ref)
	if card:
		st.message("Hamyon", "Chek: Avtobus №%s, %s. Karta: -%s so'm." % [ref, _rname(rt), UI.fmt(_rb_pay)])
		main.hud.toast("Validator: karta qabul qilindi  ·  chek telefonda", UI.NEON)
	else:
		main.hud.toast("Haydovchiga %s so'm berdingiz" % UI.fmt(_rb_pay), UI.CYAN)
	_rb_pay = 0

## Jadval kafolati: bekatda 25 s kutgan odamga shu bekatdan o'tadigan avtobus albatta keladi
## (atrofda avtobus bo'lmasa ham o'yin qotib qolmasin). Tugma yo'q, faqat kutish.
func _bus_schedule(delta: float) -> void:
	var bs = _buses()
	if bs == null or bs.riding != null or main.mode != "foot":
		_rb_wait = 0.0
		return
	var q: Vector3 = main.player_pos()
	var q2 := Vector2(q.x, q.z)
	if _rb_wait_p.distance_to(q2) > 18.0:
		var near: Array = bs.stops_near(q2, 18.0)
		_rb_wait = 0.0
		_rb_wait_p = near[0]["p"] if not near.is_empty() else Vector2.INF
		return
	_rb_wait += delta
	if _rb_wait >= 25.0:
		_rb_wait = -60.0   # keyingi kafolat bir daqiqadan keyin
		var bl := plan_bus_leg()
		bs.request_bus(_rb_wait_p, String(bl["ref"]) if not bl.is_empty() and (bl["from"] as Vector2).distance_to(_rb_wait_p) < 40.0 else "")

## "5 avtobus: Feruza mavzesi => Chorsu" -> "Feruza mavzesi – Chorsu"
func _rname(rt: Dictionary) -> String:
	var nm := String(rt.get("name", ""))
	if ":" in nm:
		nm = nm.get_slice(":", 1).strip_edges()
	return nm.replace("=>", "–").replace("->", "–")

## Har yangi avtobusga 4-8 o'tirgan yo'lovchi (seat_N nuqtalari, xarita threadining modeli).
var _pax_rng := RandomNumberGenerator.new()
func _bus_passengers() -> void:
	var bs = _buses()
	if bs == null:
		return
	for b in bs.active:
		var n: Node3D = b["node"]
		if not is_instance_valid(n) or n.has_meta("pax"):
			continue
		n.set_meta("pax", true)
		var seats: Array = []
		for i in 40:
			var sn := n.find_child("seat_%d" % i, true, false) as Node3D
			if sn == null:
				break
			seats.append(sn)
		_pax_rng.seed = hash(n.get_instance_id())
		for k in mini(seats.size(), 4 + _pax_rng.randi() % 5):
			var sn: Node3D = seats.pop_at(_pax_rng.randi() % seats.size())
			var lk: Array = Humanoid.random_look(_pax_rng)
			var m := Humanoid.build(lk[0], lk[1], lk[2], lk[3], lk[4])
			sn.add_child(m)
			m.position = Vector3(0, -0.455, -0.05)   # M_Sit: o'rindiq yuzasi ildizdan 0.45 m yuqorida
			Humanoid.play(m, "M_Sit" if _pax_rng.randf() < 0.6 else "M_SitTalk")
		# 0-2 kishi o'tish joyida tik turib, tepadagi tutqichni ushlab ketadi (O_Tutqich, ~1.85 m)
		var flat: Array = seats.filter(func(sn): return sn.position.y < 1.2 and absf(sn.position.z + 1.0) > 1.5)   # kamera oldini to'smasin
		for k in mini(flat.size(), _pax_rng.randi() % 3):
			var sn: Node3D = flat[_pax_rng.randi() % flat.size()]
			var lk: Array = Humanoid.random_look(_pax_rng)
			var m := Humanoid.build(lk[0], lk[1], lk[2], lk[3], lk[4])
			n.add_child(m)
			m.position = Vector3(-0.2, sn.position.y - 0.5, sn.position.z + 0.3)
			m.rotation.y = PI / 2.0 if _pax_rng.randf() < 0.5 else -PI / 2.0
			Humanoid.play(m, "O_Tutqich" if Humanoid.has_anim(m, "O_Tutqich") else "Idle")

func _dest():
	var bl := plan_bus_leg()
	if not bl.is_empty():
		return bl["to"]     # rejadagi tushish bekati
	var w = main.waypoint
	if w == null and main.target is Vector2:
		w = main.target
	return w

## Manzil (missiya yoki belgi): GPS ning o'zi (main.target yo'riqnoma bekatiga almashtirilgan bo'lishi mumkin).
func _final_target():
	if main.job_target != null:
		return main.job_target
	return main.waypoint

## Rejadagi birinchi avtobus bo'lagi (yoki {}).
func plan_bus_leg() -> Dictionary:
	if plan.is_empty():
		return {}
	for l in plan["legs"]:
		if l["kind"] == "bus":
			return l
	return {}

## Rejani har 2 s yangilaydi (joriy joydan): bekatga yetsa avtobus kutiladi, tushgandan keyin qolgan yo'l.
## Oldingi tanlov (shu avtobus/metro) hali deyarli eng yaxshi bo'lsa saqlanadi: reja sakrab turmasin.
func _plan_update(delta: float) -> void:
	_plan_t -= delta
	if _plan_t > 0.0:
		return
	_plan_t = 2.0
	var to = _final_target()
	var bs = _buses()
	var inside: bool = main.interiors != null and main.interiors.inside != ""
	if to == null or main.mode != "foot" or not main.real_map or inside or renting or taxi.busy():
		if to == null or main.mode != "foot":
			_set_plan({})
		return
	if bs != null and bs.riding != null:
		return            # avtobus ichida: reja tushgandan keyin yangilanadi
	var pp: Vector3 = main.player_pos()
	var from := Vector2(pp.x, pp.z)
	var lines: Array = bs.lines if bs != null else []
	var opts: Array = TP.options(from, to, lines, main.city.metro)
	var best: Dictionary = opts[0] if not opts.is_empty() else {}
	if not plan.is_empty() and _plan_to == to:
		var key := _plan_key(plan)
		for o in opts:
			if _plan_key(o) == key and float(o["secs"]) <= float(best["secs"]) * 1.15 + 10.0:
				best = o
				break
	_plan_to = to
	if best.is_empty() or best["kind"] in ["walk", "taxi"]:
		_set_plan({})
		return
	_set_plan(best)
	# rejadagi bekatda turibmiz: shu yo'nalish avtobusi albatta keladi (bir marta chaqiriladi)
	var bl := plan_bus_leg()
	if not bl.is_empty() and bs != null and from.distance_to(bl["from"]) < 22.0 and _plan_req.distance_to(bl["from"]) > 1.0:
		_plan_req = bl["from"]
		bs.request_bus(bl["from"], String(bl["ref"]))

static func _plan_key(o: Dictionary) -> String:
	var k := String(o.get("kind", ""))
	for l in o.get("legs", []):
		if l["kind"] == "bus":
			k += "|" + String(l["ref"]) + "@" + String(l["alight_name"])
		elif l["kind"] == "metro":
			k += "|" + String(l["board_name"]) + ">" + String(l["alight_name"])
	return k

func _set_plan(p: Dictionary) -> void:
	var old: String = _plan_key(plan) if not plan.is_empty() else ""
	plan = p
	var g = guide_point()
	if main.transit_guide != g:
		main.transit_guide = g
		main._route_t = 0.0
	if not p.is_empty() and _plan_key(p) != old:
		main.hud.toast("Yo'l: " + TP.summary(p) + "  ·  ~" + TP.mins(float(p["secs"])), UI.CYAN)
	elif p.is_empty():
		_plan_req = Vector2.INF

## GPS shu nuqtaga olib boradi: rejadagi bekat/metro kirish joyi (piyoda bo'lak tugaguncha), aks holda null.
func guide_point():
	if plan.is_empty():
		return null
	var l0: Dictionary = plan["legs"][0]
	if l0["kind"] == "walk" and float(l0["secs"]) > 8.0:
		return l0["to"]
	return null

## Tepadagi qator matni (hud.top_info).
func plan_line() -> Array:
	if taxi != null and taxi.top_line() != "":
		return ["route", taxi.top_line()]
	if plan.is_empty():
		return []
	var l0: Dictionary = plan["legs"][0]
	var nx: Dictionary = plan["legs"][1] if plan["legs"].size() > 1 else {}
	if l0["kind"] == "walk" and float(l0["secs"]) > 8.0 and not nx.is_empty():
		if nx["kind"] == "bus":
			return ["route", "%s bekatiga piyoda %s  ·  keyin №%s avtobus" % [nx["board_name"], TP.mins(float(l0["secs"])), nx["ref"]]]
		if nx["kind"] == "metro":
			return ["metro", "\"%s\" metrosiga piyoda %s  ·  keyin %s gacha" % [nx["board_name"], TP.mins(float(l0["secs"])), nx["alight_name"]]]
	var bl := plan_bus_leg()
	if not bl.is_empty() and l0["kind"] != "metro":
		return ["route", "№%s avtobusni kuting  ·  %s bekatida tushasiz (%d bekat)" % [bl["ref"], bl["alight_name"], int(bl["stops"])]]
	if l0["kind"] == "metro" or (nx.get("kind", "") == "metro"):
		var ml: Dictionary = l0 if l0["kind"] == "metro" else nx
		return ["metro", "Metroga tushing  ·  %s gacha%s" % [ml["alight_name"], ("  ·  o'tish: " + String(ml["via"])) if String(ml["via"]) != "" else ""]]
	return []

## Eshigi ochiq turgan va o'yinchi eshik oldida (3 m) bo'lgan avtobus.
func _bus_at_door(p: Vector3):
	var bs = _buses()
	for b in bs.active:
		if b["node"] == _left_bus and b["state"] != "dwell":
			_left_bus = null      # jo'nab ketdi: keyingi safar yana minish mumkin
		if b["state"] != "dwell" or float(b["door"]) < 0.5 or b["node"] == _left_bus:
			continue
		for d in b["doors"]:
			if float(d[2]) > 0.0 and Vector2((d[0] as Node3D).global_position.x - p.x, (d[0] as Node3D).global_position.z - p.z).length() < 3.0:
				return b["node"]
	return null

func prompt(p: Vector3) -> String:
	if main.mode != "foot":
		return ""
	if bseq.busy():
		return "E: tezlatish"
	if taxi.prompt() != "":
		return taxi.prompt()
	var bs = _buses()
	if bs != null:
		if bs.riding != null:
			if _rb_pay > 0:
				return "E: yo'l kirani to'lash (%s so'm)  ·  validator yoki haydovchi" % UI.fmt(_rb_pay)
			var rb: Dictionary = bs._dict(bs.riding)
			if not rb.is_empty() and rb["state"] == "dwell":
				return "E: eshikdan tushish  ·  " + String(rb["line"]["stops"][int(rb["next"]) - 1]["name"])
			if _rb_stop_req:
				return "To'xtash so'raldi  ·  keyingi bekat: " + bs.next_stop_name()
			return "E: To'xtash tugmasi  ·  keyingi bekat: " + bs.next_stop_name()
		var db = _bus_at_door(p)
		if db != null:
			var rt: Dictionary = bs.route_of(db)
			return "E: avtobusga kirish  ·  №%s %s" % [String(rt.get("ref", "")), _rname(rt)]
		var near: Array = bs.stops_near(Vector2(p.x, p.z), 18.0)
		if not near.is_empty():
			return "%s bekati  ·  bu yerdan: №%s  ·  avtobusni kuting, tablo jadvalni ko'rsatadi" % [String(near[0]["name"]), ", №".join(near[0]["refs"])]
	if _bus_t >= 0.0:
		return "Avtobus kutilmoqda... %d s" % int(_bus_t) if _bus == null else "E: avtobusga chiqish (%s so'm)" % UI.fmt(BUS_FARE)
	if near_rack(p):
		return "E: velosiped yoki samokat ijarasi"
	var m := near_metro(p)
	if m != "":
		return "E: metroga tushish \"%s\"" % m
	if near_stop(p) != Vector2.INF:
		return "E: avtobus kutish"
	return ""

func interact() -> bool:
	if main.mode != "foot":
		return false
	var p: Vector3 = main.player_pos()
	if bseq.busy():
		bseq.skip()
		return true
	if taxi.state in ["come", "ride"]:
		taxi.skip()
		return true
	if _bus != null and _bus_t >= 0.0:
		_board_bus()
		return true
	var bs = _buses()
	if bs != null:
		if bs.riding != null:
			if _rb_pay > 0:
				var rt: Dictionary = bs.route_of(bs.riding)
				main.story.ask([["Haydovchi", "№%s. Yo'l kira %s so'm. Karta bo'lsa validatorga tekkizing." % [String(rt.get("ref", "")), UI.fmt(_rb_pay)]]],
					"Karta: validator", "Naqd: haydovchiga", func(i): _pay_bus(i == 0))
				return true
			var rb: Dictionary = bs._dict(bs.riding)
			if not rb.is_empty() and rb["state"] == "dwell":
				bs.request_stop(bs.riding)   # eshik ochiq: shu bekatda tushib ketamiz
				return true
			if not _rb_stop_req and not rb.is_empty():
				var stops: Array = rb["line"]["stops"]
				_rb_stop_req = true
				bs.ride_to(bs.riding, stops[mini(int(rb["next"]), stops.size() - 1)]["p"])
				Sound.ui("ui_click")
				main.hud.toast("Dzin! To'xtash so'raldi: keyingi bekatda eshik ochiladi", UI.CYAN)
			return true
		var db = _bus_at_door(p)
		if db != null:
			if bs.board_player(db):
				_rb_stop_req = false
				_ride_bus = db
				var rt: Dictionary = bs.route_of(db)
				main.hud.toast("№%s  ·  %s" % [String(rt.get("ref", "")), _rname(rt)], UI.CYAN)
				# eshikdan kirib, validatorga karta tekkizadi va o'tiradi (to'lov validatorda)
				var dur: float = bseq.board(db, func():
					if _rb_pay > 0:
						Sound.ui("ui_click")
						_pay_bus(true), func(): pass)
				var bd: Dictionary = bs._dict(db)
				bd["t"] = maxf(float(bd["t"]), dur + 1.2)
			return true
		if not bs.stops_near(Vector2(p.x, p.z), 18.0).is_empty() and not near_rack(p) and near_metro(p) == "":
			return true   # bekatda E hech narsa chaqirmaydi: avtobus jadval bo'yicha keladi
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
	_plan_update(delta)
	_bus_schedule(delta)
	_bus_passengers()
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
