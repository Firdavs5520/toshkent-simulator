extends "res://scripts/fuel_station.gd"
## Jarima maydonchasi (master 1091, 1090 qisman): main.impound_pos() yonida o'ralgan maydon, shlagbaum, qorovul budkasi,
## ichida musodara qilingan mashinalar va o'yinchining mashinasi. Doira + E yo'q:
##  1. IIB bo'limida ruxsatnoma olinadi (service_flows: state.impound_permit = true).
##  2. Maydonchada qorovul oynasida ruxsatnoma va guvohnoma ko'rsatiladi, saqlash puli (kuniga) to'lanadi, chek SMS.
##  3. Shlagbaum ko'tariladi, mashina ochiladi (state.impounded = false), o'yinchi o'zi haydab chiqadi.
## Shoxobcha yordamchilari (_box, _label, _m, _crowd) fuel_station.gd dan olinadi; stansiya qurilishi o'chirilgan.

const STORE_DAY := 30000

var lot: Node3D
var _boom: Node3D
var _window := Vector3.ZERO
var _slot := Transform3D.IDENTITY

func _process(_delta: float) -> void:
	if lot != null or main == null or main.city == null or not main.real_map or not "graph" in main.city or main.city.graph == null:
		return
	if main.player_pos().distance_to(main.impound_pos()) > 400.0 and not main.state.impounded:
		return
	_build_lot()

func handles(_id: String) -> bool:
	return false

func _build_lot() -> void:
	var ip: Vector3 = main.impound_pos()
	var q := Vector2(ip.x, ip.z)
	var g = main.city.graph
	var rp: Dictionary = g.nearest_road(q, 80.0, 1)
	var dir := Vector2(rp.get("dir", Vector2(1, 0))).normalized()
	q = rp.get("point", q)
	var hw := 6.0
	if rp.has("edge"):
		var e: int = rp["edge"]
		hw = float(g.e_f[e] + g.e_bk[e]) * float(g.e_lw[e]) * 0.5 + float(g.e_med[e]) * 0.5 + float(g.e_sw[e])
	var right := Vector2(-dir.y, dir.x)
	# yo'llar orasidagi bo'sh joy: markazdan har qanday yo'l chetigacha >= 13 m (ikki qatnov qismli prospektlar ham)
	var c := q + right * (hw + 11.0)
	var best := -INF
	for along in [0.0, 20.0, -20.0, 40.0, -40.0]:
		for off in [hw + 11.0, hw + 15.0, hw + 20.0, hw + 27.0, hw + 35.0]:
			for side in [1.0, -1.0]:
				var cc: Vector2 = q + dir * along + right * side * off
				var gap := _road_gap(g, cc)
				var score: float = minf(gap, 16.0) * 10.0 - float(_crowd(cc)) * 4.0 - off * 0.3 - absf(along) * 0.2
				if gap >= 13.0 and score > best:
					best = score
					c = cc
	var rq: Dictionary = g.nearest_road(c, 80.0, 0)
	if not rq.is_empty():
		q = rq["point"]
	main.clear_area(c, 15.0)
	lot = Node3D.new()
	lot.name = "ImpoundLot"
	add_child(lot)
	lot.position = Vector3(c.x, 0, c.y)
	var toward := (q - c).normalized()
	lot.rotation.y = atan2(toward.x, toward.y)   # lokal +z = yo'l tomoni (darvoza)
	var conc: Material = _m(Color(0.5, 0.5, 0.49), 0.9)
	var post: Material = _m(Color(0.42, 0.44, 0.45), 0.5, 0.6)
	var mesh: Material = _m(Color(0.6, 0.62, 0.63, 0.35), 0.6, 0.5)
	(mesh as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_box(lot, Vector3(26, 0.05, 20), Vector3(0, 0.025, 0), conc, false)
	var drive := maxf(0.5, c.distance_to(q) - 10.0)   # darvozadan yo'lgacha kirish yo'lakchasi
	_box(lot, Vector3(6.4, 0.04, drive), Vector3(0, 0.02, 10.0 + drive * 0.5), _m(Color(0.2, 0.2, 0.21), 0.85), false)
	# panjara: ustunlar va to'r panellari (darvoza oralig'i x -3..3, z = +10)
	for i in 11:
		var x := -12.5 + i * 2.5
		for z in [-10.0, 10.0]:
			if z > 0.0 and absf(x) < 3.2:
				continue
			_box(lot, Vector3(0.08, 2.3, 0.08), Vector3(x, 1.15, z), post, true)
			if i < 10 and not (z > 0.0 and absf(x + 1.25) < 3.2):
				_box(lot, Vector3(2.5, 2.0, 0.02), Vector3(x + 1.25, 1.2, z), mesh, true)
	for i in 9:
		var z := -10.0 + i * 2.5
		for x in [-13.0, 13.0]:
			_box(lot, Vector3(0.08, 2.3, 0.08), Vector3(x, 1.15, z), post, true)
			if i < 8:
				_box(lot, Vector3(0.02, 2.0, 2.5), Vector3(x, 1.2, z + 1.25), mesh, true)
	# shlagbaum: chap ustunda burilish nuqtasi, qizil-oq chiziqli o'q
	_box(lot, Vector3(0.4, 1.1, 0.4), Vector3(-3.4, 0.55, 10.4), _m(Color(0.85, 0.75, 0.1), 0.6), true)
	_boom = Node3D.new()
	_boom.position = Vector3(-3.4, 1.05, 10.4)
	lot.add_child(_boom)
	for k in 6:
		_box(_boom, Vector3(1.0, 0.1, 0.1), Vector3(0.5 + k * 1.0, 0, 0), _m(Color(0.85, 0.1, 0.08) if k % 2 == 0 else Color(0.95, 0.95, 0.95), 0.5), false)
	# qorovul budkasi: oynali, ichida qorovul, tomida peshlavha
	var bc := Vector3(5.6, 0, 8.4)
	var wall: Material = _m(Color(0.82, 0.83, 0.8), 0.8)
	_box(lot, Vector3(2.4, 1.0, 2.6), bc + Vector3(0, 0.5, 0), wall, true)
	_box(lot, Vector3(2.4, 0.4, 2.6), bc + Vector3(0, 2.5, 0), wall, false)
	for sz in [-1.25, 1.25]:
		_box(lot, Vector3(2.4, 1.3, 0.1), bc + Vector3(0, 1.65, sz), wall, false)
	_box(lot, Vector3(0.1, 1.3, 2.6), bc + Vector3(1.15, 1.65, 0), wall, false)
	var glass: Material = _m(Color(0.6, 0.75, 0.85, 0.25), 0.1, 0.2)
	(glass as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_box(lot, Vector3(0.03, 1.2, 2.4), bc + Vector3(-1.18, 1.65, 0), glass, false)
	_box(lot, Vector3(0.5, 0.05, 1.0), bc + Vector3(-1.4, 1.02, 0), _m(Color(0.3, 0.3, 0.32), 0.5, 0.6), false)
	_box(lot, Vector3(2.8, 0.05, 3.0), bc + Vector3(0, 2.73, 0), _m(Color(0.15, 0.25, 0.45), 0.6), false)
	_box(lot, Vector3(2.8, 0.55, 0.06), bc + Vector3(0, 3.1, 1.3), _m(Color(0.1, 0.25, 0.5), 0.5), false)
	_label(lot, "JARIMA MAYDONCHASI · IIB", bc + Vector3(0, 3.1, 1.34), 40, Color.WHITE, 0.0)
	_label(lot, "QOROVUL · KASSA\n24/7", bc + Vector3(-1.21, 2.1, 0), 22, Color(0.1, 0.15, 0.25), -PI / 2.0)
	var guard := Humanoid.random_person(Color(0.2, 0.28, 0.2), 4711)
	lot.add_child(guard)
	guard.position = bc + Vector3(0.2, 0, 0)
	guard.rotation.y = -PI / 2.0
	Humanoid.play(guard, "Idle")
	_window = lot.to_global(bc + Vector3(-2.0, 0, 0))
	# musodara qilingan mashinalar (changli), o'yinchining joyi o'rtada, darvozaga qarab
	var rng := RandomNumberGenerator.new()
	rng.seed = 1091
	for k in 7:
		var sp: Dictionary = CarFactory.SPECS[[0, 1, 2, 4, 1, 0, 2][k]].duplicate()
		sp["col"] = Color.from_hsv(rng.randf(), 0.25, rng.randf_range(0.35, 0.75))
		var n := CarFactory.build(sp, false, "")
		lot.add_child(n)
		n.position = Vector3(-10.0 + (k % 4) * 3.2, 0, -7.0 + (k / 4) * 6.0)
		n.rotation.y = PI if k / 4 == 0 else 0.0
	_slot = lot.global_transform * Transform3D(Basis.IDENTITY, Vector3(6.0, 0.3, -2.0))
	if main.state.impounded:
		place_car()

## O'yinchining mashinasini maydonchadagi joyiga qo'yadi (main.arrest va yuklashda).
func place_car() -> void:
	if lot == null or main.car == null:
		return
	main.car.reset_to(_slot.origin, lot.rotation.y)

func prompt(pp: Vector3) -> String:
	if lot == null or main.mode != "foot" or not main.state.impounded or pp.distance_to(_window) > 1.8:
		return ""
	if not bool(main.state.get("impound_permit")):
		return "E: Qorovul: mashinani olish"
	return "E: Ruxsatnoma va guvohnomani ko'rsatish"

func interact() -> bool:
	if prompt(main.player_pos()) == "" or main.story == null or main.story.dialog_open:
		return false
	var st = main.state
	if not bool(st.impound_permit):
		main.hud.overhear("Qorovul", "Avval IIB bo'limidan ruxsatnoma oling, uka. Ruxsatnomasiz shlagbaumni ocholmayman.", 4.0)
		return true
	if not bool(st.licence):
		main.hud.overhear("Qorovul", "Guvohnomangiz yo'q-ku. Mashinani guvohnomasi bor odam olib chiqadi.", 4.0)
		return true
	var days := maxi(1, int(st.day) - int(st.impound_day))
	var sum: int = int(main.econ.price(STORE_DAY)) * days
	main.story.ask([["Qorovul", "Ruxsatnoma joyida. Saqlash puli: %d kun × %s = %s so'm. To'laysizmi?" % [days, _fmt(int(main.econ.price(STORE_DAY))), _fmt(sum)]]],
		"Keyin", "To'lash", func(i: int):
			if i == 1:
				release(sum, days))
	return true

## Saqlash pulini oladi, mashinani topshiradi va shlagbaumni ko'taradi. false = pul yetmadi.
func release(sum: int, days: int) -> bool:
	var st = main.state
	if int(st.money) < sum:
		main.hud.toast("Pul yetmaydi: %s so'm" % _fmt(sum), Color(1, 0.5, 0.35))
		return false
	st.add_money(-sum, "Jarima maydonchasi: saqlash")
	st.impounded = false
	st.impound_permit = false
	st.message("Jarima maydonchasi", "Saqlash uchun %s so'm to'landi (%d kun). Mashina topshirildi: %s." % [_fmt(sum), days, String(st.plate)])
	main.hud.overhear("Qorovul", "Mana kalit. Shlagbaumni ochaman, ehtiyot bo'lib chiqing.", 4.0)
	if _boom != null:
		create_tween().tween_property(_boom, "rotation:z", deg_to_rad(80.0), 2.0).set_trans(Tween.TRANS_SINE)
	return true

## Nuqtadan eng yaqin yo'l chetigacha (qatnov qismi + trotuar) masofa, m.
func _road_gap(g, p: Vector2) -> float:
	var gap := 99.0
	for e in g.edges_near(p, 60.0):
		var line: PackedVector2Array = g.e_pts[e]
		var half: float = float(g.carriage_width(e)) * 0.5 + float(g.e_sw[e])
		for i in line.size() - 1:
			var a := line[i]
			var ab := line[i + 1] - a
			var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
			gap = minf(gap, p.distance_to(a + ab * t) - half)
	return gap
