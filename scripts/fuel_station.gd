extends Node3D
## Yoqilg'i quyish shoxobchalari (master 1084, 1085, 1097, 1098): haqiqiy OSM joylarida (real_pois "fuel", "gas").
## Doira + E yo'q: mashina kolonka yonida to'xtaydi, quyuvchi xodim keladi, benzin turi va miqdori so'raladi,
## o'yinchi kassa oynasida to'laydi (chek SMS), xodim quyadi, kolonka tablosida litr va so'm oshib boradi.
## Metan: navbatda mashinalar, quyish paytida hamma mashinadan tushib, sariq chiziq orqasida turadi.
const CarFactory = preload("res://scripts/car_factory.gd")
const Humanoid = preload("res://scripts/humanoid.gd")

## Benzin turi: narx koeffitsienti (menus.PRICE_BENZIN ga nisbatan) va so'm.
const GRADES := {"AI-80": 0.86, "AI-92": 1.0, "AI-95": 1.13}
const METAN := 4500
const BENZIN := 11000
const RATE := 1.6           # litr/soniya (o'yinda tezlashtirilgan)
const STOP_R := 2.6         # kolonka yonida to'xtash radiusi

var main
var stations: Array = []    # [{id, root, lanes:[Vector3], kiosk:Vector3, worker, home:Vector3, screens:[Label3D], gas:bool}]
var job := {}               # joriy buyurtma: {st, lane, grade, litres, sum, state}
var _built := {}

func setup(m) -> void:
	main = m

func _process(delta: float) -> void:
	if main == null or main.city == null or not main.real_map or not "real_pois" in main.city:
		return
	for id in ["fuel", "gas"]:
		if not _built.has(id) and main.city.real_pois.has(id):
			_built[id] = true
			_build(id)
			return   # bir kadrda bittadan
	if job.get("state", "") == "fill":
		_fill(delta)
	elif job.get("state", "") in ["pay", "order"] and _car_gone():
		_say(job["st"], "Aka, qayoqqa? Kelib quyib keting!")
		_end()

## main._check_poi: shoxobcha bor joyda eski "E: zapravka" menyusi o'chadi.
func handles(id: String) -> bool:
	for s in stations:
		if s["id"] == id:
			return true
	return false

# ---------------------------------------------------------------- qurilish

func _build(id: String) -> void:
	var q: Vector2 = main.city.real_pois[id]
	var dir := Vector2(1, 0)
	var hw := 6.0    # yo'l yarim kengligi (qatnov qismi + ajratgich + trotuar)
	if "graph" in main.city and main.city.graph != null:
		var g = main.city.graph
		var rp: Dictionary = g.nearest_road(q, 80.0, 1)
		if rp.has("dir"):
			dir = Vector2(rp["dir"]).normalized()
		if rp.has("point"):
			q = rp["point"]
		if rp.has("edge"):
			var e: int = rp["edge"]
			hw = float(g.e_f[e] + g.e_bk[e]) * float(g.e_lw[e]) * 0.5 + float(g.e_med[e]) * 0.5 + float(g.e_sw[e])
	var right := Vector2(-dir.y, dir.x)
	# maydon yo'l chetidan boshlanadi (maydonning yo'lga qaragan cheti lokal z = +11), bino kam tomonda
	var off := hw + 11.5
	var side := 1.0 if _crowd(q + right * off) <= _crowd(q - right * off) else -1.0
	var c := q + right * side * off
	# shoxobcha o'rnidagi daraxt, to'xtagan mashina va OSM binosi olinadi (o'z binomiz bor)
	main.clear_area(c, 15.0)
	var root := Node3D.new()
	root.name = "FuelStation_" + id
	add_child(root)
	root.position = Vector3(c.x, 0, c.y)
	# lokal +z = yo'l tomoni, x = yo'l bo'ylab
	var toward := (q - c).normalized()
	root.rotation.y = atan2(toward.x, toward.y)
	var gas := id == "gas"
	var col := Color(0.1, 0.55, 0.3) if gas else Color(0.08, 0.3, 0.62)
	var night: bool = float(main.get("nt")) > 0.5 if main.get("nt") != null else false
	var s := {"id": id, "root": root, "gas": gas, "lanes": [], "screens": [], "pumps": []}
	# beton maydon va chiziqlar
	_box(root, Vector3(28, 0.04, 20), Vector3(0, 0.02, 1), _m(Color(0.56, 0.56, 0.55), 0.85), false)
	for lx in [-8.0, 0.0, 8.0]:
		_box(root, Vector3(0.12, 0.01, 9), Vector3(lx, 0.045, 2), _m(Color(0.95, 0.95, 0.9), 0.6), false)
	# soyabon (kanop) va ustunlar
	_box(root, Vector3(20, 0.7, 10), Vector3(0, 5.4, 2), _m(Color(0.95, 0.95, 0.95), 0.5), true)
	_box(root, Vector3(20.1, 0.5, 10.1), Vector3(0, 5.25, 2), _m(col, 0.4, 0.2), false)
	_box(root, Vector3(19.4, 0.02, 9.4), Vector3(0, 5.04, 2), _m(Color(1, 0.98, 0.92), 0.5, 0.0, 1.6 if night else 0.4), false)
	for px in [-4.0, 4.0]:
		_box(root, Vector3(0.45, 5.1, 0.45), Vector3(px, 2.55, 2), _m(Color(0.9, 0.9, 0.9), 0.5), true)
	var lt := OmniLight3D.new()
	lt.position = Vector3(0, 4.6, 2)
	lt.omni_range = 10.0
	lt.light_energy = 2.0 if night else 0.3
	lt.light_color = Color(1, 0.97, 0.9)
	root.add_child(lt)
	_label(root, ("METAN · \"YASHIL OLOV\"" if gas else "YOQILG'I · \"MOVIY YO'L\""), Vector3(0, 5.4, 7.08), 80, Color.WHITE, 0.0)
	# orolchalar va kolonkalar
	for px in [-4.0, 4.0]:
		_box(root, Vector3(1.3, 0.18, 4.5), Vector3(px, 0.09, 2), _m(Color(0.95, 0.8, 0.1), 0.6), true)
		var pump := Vector3(px, 0, 2)
		_box(root, Vector3(0.85, 1.9, 0.55), pump + Vector3(0, 1.13, 0), _m(Color(0.93, 0.93, 0.92), 0.4), true)
		_box(root, Vector3(0.87, 0.35, 0.57), pump + Vector3(0, 1.95, 0), _m(col, 0.4), false)
		for sx in [-1.0, 1.0]:
			# tablo (litr / so'm) ikki tomonda, shlang va pistolet
			_box(root, Vector3(0.02, 0.32, 0.42), pump + Vector3(sx * 0.44, 1.5, 0), _m(Color(0.05, 0.08, 0.06), 0.3, 0.0, 0.3), false)
			var lb := _label(root, "0.00 L\n0 so'm", pump + Vector3(sx * 0.455, 1.5, 0), 22, Color(0.5, 1.0, 0.6), sx * PI / 2.0)
			s["screens"].append(lb)
			_box(root, Vector3(0.06, 0.9, 0.06), pump + Vector3(sx * 0.46, 0.85, 0.18), _m(Color(0.08, 0.08, 0.08), 0.7), false)
			_box(root, Vector3(0.1, 0.22, 0.12), pump + Vector3(sx * 0.5, 1.12, 0.18), _m(col.darkened(0.2), 0.5), false)
			s["lanes"].append(root.position + Basis(Vector3.UP, root.rotation.y) * (pump + Vector3(sx * 2.0, 0, 0)))
		s["pumps"].append(root.position + Basis(Vector3.UP, root.rotation.y) * pump)
	# kassa (kichik bino, oynada kassir)
	var kz := -6.0
	# devorlardan yig'ilgan: old devorda haqiqiy oyna teshigi, ichida yorug' xona, peshtaxta va kassir ko'rinadi
	var wall := _m(Color(0.9, 0.89, 0.86), 0.8)
	var fz := kz + 2.2
	_box(root, Vector3(9, 3.3, 0.2), Vector3(0, 1.65, kz - 2.15), wall, true)
	for sx in [-4.4, 4.4]:
		_box(root, Vector3(0.2, 3.3, 4.5), Vector3(sx, 1.65, kz), wall, true)
	_box(root, Vector3(9, 0.2, 4.5), Vector3(0, 3.2, kz), wall, false)
	_box(root, Vector3(8.6, 0.02, 4.1), Vector3(0, 3.08, kz), _m(Color(1, 0.97, 0.9), 0.5, 0.0, 1.2 if night else 0.5), false)
	_box(root, Vector3(1.8, 3.3, 0.2), Vector3(-3.5, 1.65, fz), wall, true)       # chap
	_box(root, Vector3(2.4, 0.95, 0.2), Vector3(-1.5, 0.475, fz), wall, true)      # oyna osti
	_box(root, Vector3(2.4, 1.05, 0.2), Vector3(-1.5, 2.775, fz), wall, true)      # oyna usti
	_box(root, Vector3(1.35, 3.3, 0.2), Vector3(0.375, 1.65, fz), wall, true)      # oyna va eshik orasi
	_box(root, Vector3(2.0, 3.3, 0.2), Vector3(3.4, 1.65, fz), wall, true)         # o'ng
	_box(root, Vector3(1.1, 1.1, 0.2), Vector3(1.6, 2.75, fz), wall, false)        # eshik usti
	_box(root, Vector3(1.1, 2.2, 0.05), Vector3(1.6, 1.1, fz + 0.1), _m(Color(0.3, 0.35, 0.4), 0.3, 0.5), true)
	var glass := _m(Color(0.6, 0.72, 0.8), 0.05, 0.3)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color.a = 0.28
	_box(root, Vector3(2.4, 1.3, 0.03), Vector3(-1.5, 1.6, fz), glass, false)
	_box(root, Vector3(0.5, 0.04, 0.3), Vector3(-1.5, 0.97, fz + 0.12), _m(Color(0.75, 0.76, 0.78), 0.3, 0.8), false)   # pul tokchasi
	# ichkarida: peshtaxta, javonlar (moy, suv, gazak), ichki chiroq
	_box(root, Vector3(3.2, 1.0, 0.7), Vector3(-1.5, 0.5, fz - 0.6), _m(Color(0.35, 0.22, 0.12), 0.6), false)
	for k in 3:
		_box(root, Vector3(3.5, 0.05, 0.4), Vector3(1.8, 0.6 + k * 0.6, kz - 1.8), _m(Color(0.7, 0.7, 0.72), 0.5, 0.6), false)
		for j in 7:
			_box(root, Vector3(0.18, 0.32, 0.18), Vector3(0.4 + j * 0.45, 0.8 + k * 0.6, kz - 1.8), _m([Color(0.9, 0.7, 0.1), Color(0.2, 0.4, 0.8), Color(0.8, 0.15, 0.1)][(j + k) % 3], 0.5), false)
	_box(root, Vector3(9.2, 0.5, 4.7), Vector3(0, 3.5, kz), _m(col, 0.4, 0.2), false)
	_label(root, "KASSA · 24/7", Vector3(0, 3.5, kz + 2.37), 48, Color.WHITE, 0.0)
	var il := OmniLight3D.new()
	il.position = Vector3(0, 2.7, kz)
	il.omni_range = 5.0
	il.light_energy = 1.2
	root.add_child(il)
	var cashier := Humanoid.random_person(Color(0.1, 0.3, 0.6) if not gas else Color(0.1, 0.45, 0.25), hash(id) % 1000)
	root.add_child(cashier)
	cashier.position = Vector3(-1.5, 0.0, kz + 0.9)
	cashier.rotation.y = 0.0
	Humanoid.play(cashier, "Idle")
	s["kiosk"] = root.position + Basis(Vector3.UP, root.rotation.y) * Vector3(-1.5, 0, kz + 3.2)
	# narx ustuni
	_box(root, Vector3(0.3, 4.5, 0.3), Vector3(12.5, 2.25, 9.5), _m(Color(0.25, 0.25, 0.27), 0.5, 0.6), true)
	_box(root, Vector3(2.0, 2.6, 0.25), Vector3(12.5, 5.6, 9.5), _m(col, 0.4), false)
	_label(root, _price_text(gas), Vector3(12.5, 5.6, 9.64), 30, Color.WHITE, 0.0)
	# quyuvchi xodim (Toshkentga xos): orolcha yonida kutadi
	var w := Humanoid.random_person(Color(0.95, 0.5, 0.1), hash(id + "w") % 1000)
	root.add_child(w)
	w.position = Vector3(5.2, 0, 0.6)
	w.rotation.y = -PI / 2.0
	Humanoid.play(w, "Idle")
	s["worker"] = w
	s["home"] = w.position
	if gas:
		# metan: xavfsizlik chizig'i, ogohlantirish, navbatdagi mashinalar va tushib turgan haydovchilar
		_box(root, Vector3(20, 0.01, 0.2), Vector3(0, 0.05, -2.6), _m(Color(0.95, 0.8, 0.1), 0.6), false)
		_label(root, "DIQQAT! QUYISH PAYTIDA\nHAMMA MASHINADAN TUSHADI", Vector3(-4, 2.6, 2.3), 26, Color(0.95, 0.85, 0.2), 0.0)
		for k in 2:
			var ci: int = [1, 2][k] % CarFactory.SPECS.size()
			var qc: Node3D = CarFactory.build(CarFactory.SPECS[ci], false, "", {})
			root.add_child(qc)
			qc.position = Vector3(-6.0, 0, 9.5 + k * 5.2)
			qc.rotation.y = PI
			var d := Humanoid.random_person(Color(0, 0, 0, 0), hash(id) % 777 + k)
			root.add_child(d)
			d.position = Vector3(-9.0 - k * 0.8, 0, -3.4)
			d.rotation.y = PI * 0.1
			Humanoid.play(d, "Idle")
	stations.append(s)

## Atrofdagi bino izlari (yo'lning qaysi tomoni bo'shroq).
func _crowd(p: Vector2) -> int:
	if not "footprint_obb" in main.city:
		return 0
	var n := 0
	for o in main.city.footprint_obb:
		if absf(float(o[0]) - p.x) < 16.0 + float(o[3]) and absf(float(o[1]) - p.y) < 14.0 + float(o[3]):
			n += 1
	return n

func _price_text(gas: bool) -> String:
	if gas:
		return "METAN\n%s so'm/m³" % _fmt(_price_m())
	var t := ""
	for g in GRADES:
		t += "%s  %s\n" % [g, _fmt(_price_g(g))]
	return t.strip_edges()

func _price_g(g: String) -> int:
	return int(main.econ.price(int(BENZIN * float(GRADES[g])))) if main.econ != null else int(BENZIN * float(GRADES[g]))

func _price_m() -> int:
	return int(main.econ.price(METAN)) if main.econ != null else METAN

# ---------------------------------------------------------------- o'yin

func _nearest(pp: Vector3) -> Dictionary:
	for s in stations:
		if Vector3(s["root"].position).distance_to(pp) < 30.0:
			return s
	return {}

## Mashina qaysi kolonka yonida turibdi (-1: hech qaysi).
func _lane_of(s: Dictionary) -> int:
	if main.car == null:
		return -1
	var cp: Vector3 = main.car.global_position
	for i in s["lanes"].size():
		if Vector3(s["lanes"][i]).distance_to(Vector3(cp.x, 0, cp.z)) < STOP_R:
			return i
	return -1

func _car_gone() -> bool:
	return job.has("st") and (_lane_of(job["st"]) != job["lane"])

func prompt(pp: Vector3) -> String:
	var s := _nearest(pp)
	if s.is_empty():
		return ""
	var stt: String = job.get("state", "")
	if stt == "pay":
		if main.mode == "foot" and pp.distance_to(s["kiosk"]) < 2.4:
			return "E: Kassaga to'lash · %s so'm" % _fmt(job["sum"])
		return "Kassaga borib to'lang (F: mashinadan tushish)" if main.mode == "car" else ""
	if stt != "":
		return ""
	var ln := _lane_of(s)
	if ln < 0 or main.temp_vehicle:
		return ""
	if s["gas"]:
		if main.mode == "car":
			return "Metan: avval hamma mashinadan tushadi (F)"
		return "E: Quyuvchidan metan so'rash"
	if main.mode == "car" and absf(float(main.car.v)) < 0.6:
		return "E: Quyuvchini chaqirish"
	return ""

func interact() -> bool:
	var pp: Vector3 = main.player_pos()
	var s := _nearest(pp)
	if s.is_empty() or main.story == null or main.story.dialog_open:
		return false
	var stt: String = job.get("state", "")
	if stt == "pay" and main.mode == "foot" and pp.distance_to(s["kiosk"]) < 2.4:
		_pay()
		return true
	if stt != "":
		return false
	var ln := _lane_of(s)
	if ln < 0 or main.temp_vehicle:
		return false
	if s["gas"] and main.mode == "car":
		return false
	if not s["gas"] and (main.mode != "car" or absf(float(main.car.v)) >= 0.6):
		return false
	job = {"st": s, "lane": ln, "state": "order"}
	_order(s)
	return true

func _order(s: Dictionary) -> void:
	await _walk(s, Vector3(s["lanes"][job["lane"]]))
	var st = main.state
	var tank: float = float(CarFactory.SPECS[st.car]["tank"])
	var have: float = float(st.fuel.get(st.car, 0.0))
	var need := maxf(0.0, tank - have)
	if need < 1.0:
		_say(s, "Bak to'la-ku, aka! Yo'lingiz bexatar.")
		_end()
		return
	if s["gas"]:
		job["grade"] = "Metan"
		_ask_amount(s, need, _price_m())
		return
	var rec := rec_grades(st.car)
	main.story.ask([["Quyuvchi", "Assalomu alaykum! Qaysi benzindan quyay?"]], rec[0], rec[1], func(i: int):
		job["grade"] = rec[i]
		_ask_amount(s, need, _price_g(rec[i])))

func _ask_amount(s: Dictionary, need: float, price: int) -> void:
	var half := ceilf(need * 0.5)
	main.story.ask([["Quyuvchi", "Qanchaga? To'liq bak %d l — %s so'm, yarmi %d l — %s so'm." % [int(ceilf(need)), _fmt(int(ceilf(need)) * price), int(half), _fmt(int(half) * price)]]],
		"Yarmi", "To'liq", func(i: int):
			var l := ceilf(need) if i == 1 else half
			job["litres"] = l
			job["sum"] = int(l) * price
			job["state"] = "pay"
			_say(s, "Kassaga to'lab keling, aka, keyin quyaman." if not s["gas"] else "Kassaga to'lab keling. Hamma sariq chiziq orqasida tursin!"))

## Mashina uchun mos ikkita benzin turi: eski karbyuratorli mashinalar 80/92, yangilari 92/95.
static func rec_grades(car: int) -> Array:
	var nm := String(CarFactory.SPECS[car].get("name", ""))
	if nm in ["Damoq", "Matis", "Neksus", "Uchqun"]:
		return ["AI-80", "AI-92"]
	return ["AI-92", "AI-95"]

func _pay() -> void:
	var st = main.state
	var sum: int = job["sum"]
	if int(st.money) < sum:
		main.hud.toast("Pul yetmaydi: %s so'm" % _fmt(sum), Color(1, 0.5, 0.35))
		_say(job["st"], "Mayli, aka, kamroq quyamiz.")
		_end()
		return
	st.add_money(-sum, "Zapravka: %s" % job["grade"])
	if main.snd != null:
		main.snd.play("cash")
	st.message("Kassa \"%s\"" % ("Yashil olov" if job["st"]["gas"] else "Moviy yo'l"),
		"Chek: %s, %d %s — %s so'm. Rahmat!" % [job["grade"], int(job["litres"]), "m³" if job["st"]["gas"] else "l", _fmt(sum)])
	job["state"] = "fill"
	job["done"] = 0.0
	_say(job["st"], "Rahmat! Hozir quyaman.")
	var w: Node3D = job["st"]["worker"]
	if Humanoid.has_anim(w, "Crouch_Idle"):
		Humanoid.play(w, "Crouch_Idle")

func _fill(delta: float) -> void:
	var s: Dictionary = job["st"]
	if _car_gone():
		_say(s, "Ehtiyot bo'ling, shlang uzilib ketadi!")
		_end()
		return
	if s["gas"] and main.mode == "car":
		if not job.get("warned", false):
			_say(s, "Aka, metan quyilyapti, tushib turing!")
			job["warned"] = true
		return
	var l: float = job["litres"]
	job["done"] = minf(l, float(job["done"]) + RATE * delta)
	var price := float(job["sum"]) / maxf(1.0, l)
	var ln: int = job["lane"]
	var lb: Label3D = s["screens"][ln]
	lb.text = "%.2f %s\n%s so'm" % [job["done"], "m³" if s["gas"] else "L", _fmt(int(float(job["done"]) * price))]
	if float(job["done"]) >= l:
		var st = main.state
		var tank: float = float(CarFactory.SPECS[st.car]["tank"])
		st.fuel[st.car] = minf(tank, float(st.fuel.get(st.car, 0.0)) + l)
		if job["grade"] in ["AI-80", "AI-92", "AI-95"] and rec_grades(st.car)[0] == "AI-92" and job["grade"] == "AI-80":
			st.health[st.car] = maxf(0.0, float(st.health.get(st.car, 100.0)) - 3.0)
		main.econ.event("fuel")
		main.hud.toast("Quyildi: %d %s %s" % [int(l), "m³" if s["gas"] else "l", job["grade"]], Color(0.5, 1, 0.6))
		_say(s, "Tayyor! Yo'lingiz bexatar bo'lsin.")
		_end()

func _end() -> void:
	if job.has("st"):
		var s: Dictionary = job["st"]
		var w: Node3D = s["worker"]
		var back: Vector3 = s["home"]
		var tw := create_tween()
		tw.tween_property(w, "position", back, 1.2)
		Humanoid.play(w, "Idle")
	job = {}

## Xodim mashina yoniga yurib keladi (lokal koordinatada).
func _walk(s: Dictionary, world_to: Vector3) -> void:
	var root: Node3D = s["root"]
	var w: Node3D = s["worker"]
	var to := root.to_local(world_to)
	var from := w.position
	var dirv := to - from
	dirv.y = 0
	if dirv.length() < 0.5:
		return
	to = from + dirv - dirv.normalized() * 1.0   # mashina yonida 1 m da to'xtaydi
	w.rotation.y = atan2(dirv.x, dirv.z)
	if Humanoid.has_anim(w, "Walk"):
		Humanoid.play(w, "Walk")
	var tw := create_tween()
	tw.tween_property(w, "position", to, clampf(dirv.length() / 1.4, 0.4, 4.0))
	await tw.finished
	Humanoid.play(w, "Idle")

func _say(_s: Dictionary, text: String) -> void:
	main.hud.overhear("Quyuvchi", text, 4.0)

func _fmt(n: int) -> String:
	return main.fmt(n) if main.has_method("fmt") else str(n)

# ---------------------------------------------------------------- yordamchilar

static var _mats := {}

func _m(c: Color, rough := 0.8, metal := 0.0, emit := 0.0) -> StandardMaterial3D:
	var k := str(c) + str(rough) + str(metal) + str(emit)
	if _mats.has(k):
		return _mats[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if emit > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = emit
	_mats[k] = m
	return m

func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, collide: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	if collide:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		sb.add_child(cs)
		mi.add_child(sb)
	return mi

func _label(parent: Node3D, text: String, pos: Vector3, size: int, col: Color, yaw: float) -> Label3D:
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = size
	lb.pixel_size = 0.004
	lb.modulate = col
	lb.outline_size = 0
	lb.position = pos
	lb.rotation.y = yaw
	parent.add_child(lb)
	return lb
