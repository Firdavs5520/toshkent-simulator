extends SceneTree
## Mashina fizikasi telemetriyasi: standart manevrlar CSV ga yoziladi (grafik uchun tools/physplot.py).
## Ishga tushirish: godot --headless -s tests/unit/vehicle/telemetry_vehicle_dyn.gd -- --dyn=res://scripts/vehicle_dyn.gd --out=/tmp/tel.csv

const CarFactory = preload("res://scripts/car_factory.gd")
const DT := 1.0 / 60.0

var rows: PackedStringArray = ["test,car,t,v,vl,yaw,steer,ay,ax,slip,roll,pitch,flags"]
var Dyn

func _car(name: String) -> RefCounted:
	var d = Dyn.new()
	for s in CarFactory.SPECS:
		if s["name"] == name:
			d.setup(s)
	return d

func _log(test: String, car: String, t: float, d) -> void:
	var f := ""
	if d.abs_on: f += "A"
	if d.esp_on: f += "E"
	if d.locked: f += "L"
	if d.understeer: f += "U"
	if d.spin: f += "S"
	rows.append("%s,%s,%.3f,%.3f,%.3f,%.4f,%.3f,%.3f,%.3f,%.2f,%.4f,%.4f,%s" % [test, car, t, d.v, d.vl, d.yaw, d.steer, d.ay, d.ax, d.slip_deg, d.roll, d.pitch, f])

func run(test: String, car: String, v0: float, secs: float, inp: Callable, assists := false) -> void:
	var d = _car(car)
	d.a_esp = assists
	d.a_counter = assists
	d.a_corner = assists
	d.v = v0
	var t := 0.0
	while t < secs:
		d.step(DT, inp.call(t), {"grip": 1.0})
		_log(test, car, t, d)
		t += DT

func _init() -> void:
	var dyn_path := "res://scripts/vehicle_dyn.gd"
	var out := "/tmp/tel.csv"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dyn="): dyn_path = a.substr(6)
		if a.begins_with("--out="): out = a.substr(6)
	Dyn = load(dyn_path)
	for car in ["Kobra", "Damoq"]:
		# 1. Rulni sekin to'liq burish, 15 m/s, gaz tezlikni ushlaydi: yon tezlanish chegarasi va understeer
		run("ramp_steer", car, 15.0, 8.0, func(t): return {"thr": 0.35, "brk": 0.0, "st": clampf(t / 7.0, 0.0, 1.0), "hb": false})
		# 2. Keskin rul (step steer) 25 m/s: javob vaqti va tebranish
		run("step_steer", car, 25.0, 4.0, func(t): return {"thr": 0.3, "brk": 0.0, "st": 0.25 if t > 0.5 else 0.0, "hb": false})
		# 3. Burilishda gazni qo'yib to'liq tormoz (lift-off / trail braking)
		run("brake_in_turn", car, 22.0, 5.0, func(t): return {"thr": 0.4 if t < 2.0 else 0.0, "brk": 1.0 if t >= 2.0 else 0.0, "st": 0.45, "hb": false})
		# 4. Qo'l tormozi bilan burilish (yordamchisiz)
		run("handbrake", car, 18.0, 4.0, func(t): return {"thr": 0.5, "brk": 0.0, "st": 1.0 if t < 2.5 else -0.3, "hb": t > 0.3 and t < 0.9})
		# 5. Ilon izi (slalom) 20 m/s
		run("slalom", car, 20.0, 8.0, func(t): return {"thr": 0.35, "brk": 0.0, "st": 0.5 * sin(t * TAU / 2.2), "hb": false})
		# 6. Xuddi 3 va 4, lekin ESP + drift yordami yoqilgan
		run("brake_in_turn_esp", car, 22.0, 5.0, func(t): return {"thr": 0.4 if t < 2.0 else 0.0, "brk": 1.0 if t >= 2.0 else 0.0, "st": 0.45, "hb": false}, true)
		run("handbrake_assist", car, 18.0, 4.0, func(t): return {"thr": 0.5, "brk": 0.0, "st": 1.0 if t < 2.5 else -0.3, "hb": t > 0.3 and t < 0.9}, true)
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string("\n".join(rows))
	f.close()
	print("TELEMETRY rows=%d -> %s" % [rows.size(), out])
	quit(0)
