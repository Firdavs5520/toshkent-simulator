extends SceneTree
## Mashina fizikasi va yordamchilar testi (Haydash yordamchilari 30): yordamchi yoqilgan va o'chirilgan holat taqqoslanadi.
## Ishga tushirish: godot --headless -s tests/unit/vehicle/test_vehicle_dyn.gd

const Dyn = preload("res://scripts/vehicle_dyn.gd")
const CarFactory = preload("res://scripts/car_factory.gd")

var fails := 0

func _car(name := "Kobra") -> RefCounted:
	var d = Dyn.new()
	for s in CarFactory.SPECS:
		if s["name"] == name:
			d.setup(s)
	return d

func check(cond: bool, msg: String) -> void:
	print(("PASS " if cond else "FAIL ") + msg)
	if not cond:
		fails += 1

## 100 km/soatdan to'liq tormoz: to'xtash masofasi va rul ishlashi.
func brake_test(abs_on: bool, grip: float) -> Array:
	var d = _car()
	d.a_abs = abs_on
	d.v = 27.8
	var dist := 0.0
	var head := 0.0
	var t := 0.0
	while d.v > 0.1 and t < 20.0:
		var yr: float = d.step(1.0 / 60.0, {"thr": 0.0, "brk": 1.0, "st": 0.5, "hb": false}, {"grip": grip})
		head += yr / 60.0
		dist += d.v / 60.0
		t += 1.0 / 60.0
	return [dist, head]

func drift_test(counter: bool, esp: bool) -> float:
	var d = _car()
	d.a_counter = counter
	d.a_esp = esp
	d.v = 20.0
	var mx := 0.0
	for i in 150:
		d.step(1.0 / 60.0, {"thr": 0.7, "brk": 0.0, "st": 1.0, "hb": i < 40}, {"grip": 1.0})
		mx = maxf(mx, d.slip_deg)
	return mx

func accel(name: String) -> float:
	var d = _car(name)
	var t := 0.0
	while d.v < 16.7 and t < 30.0:
		d.step(1.0 / 60.0, {"thr": 1.0, "brk": 0.0, "st": 0.0, "hb": false}, {"grip": 1.0})
		t += 1.0 / 60.0
	return t

func fuel100(name: String) -> float:
	var d = _car(name)
	d.v = 16.7
	var l := 0.0
	var dist := 0.0
	while dist < 1000.0:
		d.step(1.0 / 60.0, {"thr": 0.4, "brk": 0.0, "st": 0.0, "hb": false}, {"grip": 1.0, "mx": 16.7})
		l += d.fuel_used(1.0 / 60.0)
		dist += d.v / 60.0
	return l

func _init() -> void:
	var dry_abs := brake_test(true, 1.0)
	var dry_no := brake_test(false, 1.0)
	var wet_abs := brake_test(true, 0.75)
	var wet_no := brake_test(false, 0.75)
	print("brake dry ABS %.1f m turn %.2f | no ABS %.1f m turn %.2f" % [dry_abs[0], dry_abs[1], dry_no[0], dry_no[1]])
	print("brake wet ABS %.1f m | no ABS %.1f m" % [wet_abs[0], wet_no[0]])
	check(dry_abs[0] < dry_no[0], "ABS shortens dry braking")
	check(wet_abs[0] < wet_no[0], "ABS shortens wet braking")
	check(absf(dry_abs[1]) > absf(dry_no[1]) * 2.0, "steering works under ABS braking")
	check(dry_abs[0] > 30.0 and dry_abs[0] < 60.0, "100 km/h dry stop 30-60 m (real ~40 m)")
	var dr_on := drift_test(true, false)
	var dr_off := drift_test(false, false)
	var dr_esp := drift_test(false, true)
	print("drift max slip: counter %.1f | none %.1f | esp %.1f" % [dr_on, dr_off, dr_esp])
	check(dr_off > 10.0, "handbrake makes a drift")
	check(dr_on < dr_off, "counter-steer assist limits drift angle")
	check(dr_on < 40.0, "with assist the car does not spin")
	var a_k := accel("Kobra")
	var a_m := accel("Damoq")
	print("0-60 km/h: Kobra %.1f s, Damoq %.1f s" % [a_k, a_m])
	check(a_k > 4.0 and a_k < 9.0, "Kobra 0-60 in 4-9 s")
	check(a_m > a_k, "Damoq slower than Kobra")
	var d = _car()
	for i in 60 * 25:
		d.step(1.0 / 60.0, {"thr": 1.0, "brk": 0.0, "st": 0.0, "hb": false}, {"grip": 1.0})
	check(d.gear >= 5, "auto gearbox reaches high gear (gear=%d v=%.1f)" % [d.gear, d.v])
	var m = _car()
	m.manual = true
	m.a_antistall = false
	m.gear = 4
	for i in 60:
		m.step(1.0 / 60.0, {"thr": 0.0, "brk": 0.0, "st": 0.0, "hb": false}, {"grip": 1.0})
	check(m.stalled, "manual in 4th at standstill stalls without anti-stall")
	var m2 = _car()
	m2.manual = true
	m2.a_antistall = true
	m2.gear = 4
	for i in 60:
		m2.step(1.0 / 60.0, {"thr": 0.0, "brk": 0.0, "st": 0.0, "hb": false}, {"grip": 1.0})
	check(not m2.stalled, "anti-stall keeps engine on")
	var fm := fuel100("Matis")
	var fk := fuel100("Kobra")
	var fo := fuel100("Oqqush")
	print("fuel per km: Matis %.3f Kobra %.3f Oqqush %.3f" % [fm, fk, fo])
	check(fm < fk and fk < fo, "fuel use differs per car")
	var sm = _car()
	sm.v = 30.0
	for i in 30:
		sm.step(1.0 / 60.0, {"thr": 0.3, "brk": 0.0, "st": 1.0, "hb": false}, {"grip": 1.0})
	check(absf(sm.roll) > 0.005, "body rolls in a turn (roll=%.3f)" % sm.roll)
	_tyre_tests()
	# faralar: kunduz ochiq havoda o'chiq, tunda va yomg'ir/tumanda yonadi
	var PC = load("res://scripts/player_car.gd")
	check(not PC.lights_on(0.0, "Ochiq"), "lights off by day")
	check(PC.lights_on(0.8, "Ochiq"), "lights on at night")
	check(PC.lights_on(0.0, "Yomg'ir") and PC.lights_on(0.0, "Tuman"), "lights on in rain/fog")
	check(is_equal_approx(PC.surface_grip("asphalt", "", false), 1.0), "asphalt full grip")
	check(PC.surface_grip("cobblestone", "", false) < 0.9 and PC.surface_grip("", "", true) < 0.75, "cobble/offroad less grip")
	check(PC.surface_grip("asphalt", "bad", false) < 1.0, "bad road less grip")
	check(PC.tyre_grip("qishki", "Qor") > PC.tyre_grip("yozgi", "Qor") and PC.tyre_grip("eski", "Ochiq") < 1.0, "winter tyre better on snow, old tyre worse")
	check(PC.surface_rough("asphalt", "", false) == 0.0 and PC.surface_rough("cobblestone", "", false) > 0.5, "cobble is rough, asphalt smooth")
	# yuk: 4 yo'lovchi bilan 0-50 sekinroq
	var t_empty := _t50(0.0)
	var t_full := _t50(300.0)
	check(t_full > t_empty * 1.1, "loaded car accelerates slower (%.2f vs %.2f s)" % [t_full, t_empty])
	print("RESULT fails=%d" % fails)
	quit(1 if fails > 0 else 0)


func _t50(kg: float) -> float:
	var d = _car("Neksus")
	d.load_kg = kg
	var t := 0.0
	while d.v < 50.0 / 3.6 and t < 30.0:
		d.step(1.0 / 60.0, {"thr": 1.0, "brk": 0.0, "st": 0.0, "hb": false}, {"grip": 1.0})
		t += 1.0 / 60.0
	return t


## Shina modeli (Pacejka), og'irlik ko'chishi va chegaradagi xatti-harakat.
func _manoeuvre(name: String, v0: float, secs: float, inp: Callable, assists := false) -> Dictionary:
	var d = _car(name)
	d.a_esp = assists
	d.a_counter = assists
	d.a_corner = assists
	d.v = v0
	var r := {"slip": 0.0, "ay": 0.0, "fmin": 1.0, "fmax": 0.0}
	var t := 0.0
	while t < secs:
		d.step(1.0 / 60.0, inp.call(t), {"grip": 1.0})
		r["slip"] = maxf(r["slip"], d.slip_deg)
		r["ay"] = maxf(r["ay"], absf(d.ay))
		r["fmin"] = minf(r["fmin"], d.fz_front)
		r["fmax"] = maxf(r["fmax"], d.fz_front)
		t += 1.0 / 60.0
	r["d"] = d
	return r

func _tyre_tests() -> void:
	var pk := 0.0
	var pk_deg := 0.0
	for i in range(1, 400):
		var f: float = Dyn.pacejka(deg_to_rad(i / 10.0))
		if f > pk:
			pk = f
			pk_deg = i / 10.0
	var slide: float = Dyn.pacejka(deg_to_rad(30.0))
	print("tyre peak %.2f at %.1f deg, at 30 deg %.2f" % [pk, pk_deg, slide])
	check(pk_deg > 5.0 and pk_deg < 11.0, "tyre grip peaks at 5-11 deg slip")
	check(slide > 0.75 and slide < 0.97, "tyre loses grip gradually past the peak")
	# chegaradagi yon tezlanish: quruq yo'lda 0.8-1.0 g, Damoq pastroq
	var rk := _manoeuvre("Kobra", 15.0, 8.0, func(t): return {"thr": 0.35, "brk": 0.0, "st": clampf(t / 7.0, 0.0, 1.0), "hb": false})
	var rd := _manoeuvre("Damoq", 15.0, 8.0, func(t): return {"thr": 0.35, "brk": 0.0, "st": clampf(t / 7.0, 0.0, 1.0), "hb": false})
	print("max lateral g: Kobra %.2f Damoq %.2f, slip %.1f / %.1f" % [rk["ay"] / 9.81, rd["ay"] / 9.81, rk["slip"], rd["slip"]])
	check(rk["ay"] / 9.81 > 0.8 and rk["ay"] / 9.81 < 1.0, "Kobra corners at 0.8-1.0 g")
	check(rd["ay"] < rk["ay"], "Damoq van corners less than Kobra")
	check(rk["slip"] < 6.0, "full steer with assists off does not spin a normal car (understeer at limit)")
	# og'irlik ko'chishi: tormozda oldga, gazda orqaga
	var bk := _manoeuvre("Kobra", 25.0, 2.0, func(t): return {"thr": 0.0, "brk": 1.0, "st": 0.0, "hb": false})
	var ak := _manoeuvre("Kobra", 0.0, 2.0, func(t): return {"thr": 1.0, "brk": 0.0, "st": 0.0, "hb": false})
	print("front axle load: braking %.2f, accelerating %.2f (static 0.61)" % [bk["fmax"], ak["fmin"]])
	check(bk["fmax"] > 0.7, "weight moves forward under braking")
	check(ak["fmin"] < 0.58, "weight moves back under acceleration")
	# burilishda tormoz: dum biroz chiqadi (haqiqiy), lekin aylanib ketmaydi
	var bt := _manoeuvre("Kobra", 22.0, 5.0, func(t): return {"thr": 0.4 if t < 2.0 else 0.0, "brk": 1.0 if t >= 2.0 else 0.0, "st": 0.45, "hb": false})
	print("brake in turn: slip %.1f" % bt["slip"])
	check(bt["slip"] > 1.0 and bt["slip"] < 25.0, "braking in a turn rotates the car a bit but does not spin")
	# slalom: yordamchisiz ham boshqariladi
	var sl := _manoeuvre("Damoq", 20.0, 8.0, func(t): return {"thr": 0.35, "brk": 0.0, "st": 0.5 * sin(t * TAU / 2.2), "hb": false})
	print("Damoq slalom slip %.1f" % sl["slip"])
	check(sl["slip"] < 20.0, "Damoq slalom stays controllable")
	# past tezlikda (parkovka) burilish kinematik va silliq
	var pr := _manoeuvre("Kobra", 2.0, 3.0, func(t): return {"thr": 0.1, "brk": 0.0, "st": 1.0, "hb": false})
	check(pr["slip"] < 1.0, "parking-speed turn has no slide")
	var radius: float = absf(pr["d"].v / pr["d"].yaw) if absf(pr["d"].yaw) > 0.01 else 99.0
	print("parking turn radius %.1f m" % radius)
	check(radius > 3.5 and radius < 7.0, "turning circle radius 3.5-7 m")
