extends SceneTree
## Jarima oqimi testi (master 1112): kamera -> SMS -> to'lov -> 50% chegirma -> muddat o'tsa x2.
## Ishga tushirish: godot --headless -s tests/unit/radars/test_fine_flow.gd

const Radars = preload("res://scripts/radars.gd")
const Econ = preload("res://scripts/economy.gd")
const GameState = preload("res://scripts/game_state.gd")

class FakeHud:
	var toasts: Array = []
	func toast(t, _c = null) -> void:
		toasts.append(t)

class FakeMain:
	var state = GameState.new()
	var hud = FakeHud.new()
	var econ = null
	var mode := "foot"
	func diff() -> float:
		return 1.0

var fails := 0

func check(cond: bool, msg: String) -> void:
	print(("PASS " if cond else "FAIL ") + msg)
	if not cond:
		fails += 1

func _fine(r, m) -> Dictionary:
	r.pending.append({"t": 0.1, "sum": Radars.BHM, "text": "Tezlik 95 km/soat (chegara 70)", "place": "Test ko'chasi", "time": "10:00",
		"plate": "01 A 123 BC", "car": "Neksus", "photo": "x", "big": false})
	r._deliver(0.2)
	return m.state.unpaid[-1] if not m.state.unpaid.is_empty() else {}

func _init() -> void:
	var m := FakeMain.new()
	var r = Radars.new()
	r.main = m
	var e = Econ.new()
	e.main = m
	m.state.day = 5
	m.state.money = 2000000
	var f := _fine(r, m)
	check(not f.is_empty() and int(f["sum"]) == Radars.BHM, "camera fine arrives as unpaid ticket")
	check(not m.state.messages.is_empty() and String(m.state.messages[0]["from"]) == "YPX kamera", "SMS from YPX kamera")
	check(int(f["disc_until"]) == 5 + Radars.DISC_DAYS and int(f["due"]) == 15, "discount and due days set")
	# chegirma muddatida to'lov: yarmi
	var before := int(m.state.money)
	e.pay_fine(0)
	check(before - int(m.state.money) == Radars.BHM / 2 and m.state.unpaid.is_empty(), "paid with 50% discount")
	# chegirmadan keyin: to'liq
	_fine(r, m)
	m.state.day = 5 + Radars.DISC_DAYS + 1
	check(e.fines_total() == Radars.BHM, "full sum after discount days")
	# muddat o'tdi: ikki barobar, faqat bir marta
	m.state.day = 16
	r._overdue()
	r._overdue()
	check(int(m.state.unpaid[0]["sum"]) == Radars.BHM * 2 and bool(m.state.unpaid[0]["late"]), "late fine doubles once")
	# pul yetmasa to'lanmaydi
	m.state.money = 0
	e.pay_fine(0)
	check(m.state.unpaid.size() == 1, "no payment without money")
	r.free()
	e.free()
	print("RESULT fails=%d" % fails)
	quit(1 if fails > 0 else 0)
