extends Node3D
## Avariya sahnasi (master 1089, 1090 qisman, 1088 OSAGO to'lovi): o'yinchi boshqa mashinaga uriladi.
##  1. Ikkinchi mashina to'xtaydi, haydovchisi tushib keladi. HUD tepasida: "Avariya: mashinadan tushing".
##  2. Piyoda haydovchi bilan gaplashish: YPX chaqirish yoki kelishib olish (faqat yengil zarbada).
##  3. YPX mashinasi keladi, inspektor ikkala mashina orasini o'lchaydi, sxema chizadi (ekranda tepadan ko'rinish),
##     aybdorni aniqlaydi: mashinaning old tomoni urilgan bo'lsa - o'yinchi, orqasi - ikkinchi haydovchi.
##  4. To'lov: aybdor bo'lsangiz OSAGO zararni qoplaydi (yo'q bo'lsa o'zingiz to'laysiz + jarima),
##     aybsiz bo'lsangiz ikkinchi tomon sug'urtasi ta'miringizni to'laydi.
##  5. Mashina yurolmasa: evakuator avtoservis darvozasiga olib boradi.
## Joydan qochish (60 m) = "avariya joyidan qochish": qidiruv 1 yulduz.
const CarFactory = preload("res://scripts/car_factory.gd")
const CarInspect = preload("res://scripts/car_inspect.gd")
const UI = preload("res://scripts/ui_kit.gd")

const MIN_HIT := 9.0          # shundan kuchli zarba sahna boshlaydi (m/s)
const NEAR := 6.5             # urilgan mashina shu masofada bo'lsa
const POLICE_WAIT := 22.0     # YPX kelish vaqti (s)
const TOW := 250000
const FINE := 340000          # aybdorga YPX jarimasi (ma'muriy)

var main
var stage := ""               # "" | wait_exit | talk | waiting_ypx | measure | done
var other: Dictionary = {}    # trafikdagi mashina yozuvi
var driver: Node3D
var cop: Node3D
var cop_car: Node3D
var spot := Vector3.ZERO
var strength := 0.0
var zone := "front"
var _t := 0.0
var _scheme: Control
var _gen := 0                 # sahna raqami: eski korutinalar yangi sahnaga tegmasin

func setup(m) -> void:
	main = m

func active() -> bool:
	return stage != ""

## main.apply_impact chaqiradi: yaqin trafik mashinasi bo'lsa sahna boshlanadi.
func on_impact(s: float) -> bool:
	if active() or s < MIN_HIT or main.temp_vehicle or main.car == null or main.traffic == null or not "cars" in main.traffic:
		return false
	if main.police != null and int(main.police.wanted) > 0:
		return false
	var cp: Vector3 = main.car.global_position
	var best := {}
	var bd := NEAR
	for c in main.traffic.cars:
		var n: Node3D = c["node"]
		if String(c.get("extra", "")) != "" or not n.visible:
			continue
		var d := n.global_position.distance_to(cp)
		if d < bd:
			bd = d
			best = c
	if best.is_empty():
		return false
	start(best, s, main.car_hit_zone())
	return true

func start(c: Dictionary, s: float, z: String) -> void:
	_gen += 1
	other = c
	other["spd"] = 0.0
	strength = s
	zone = z
	other["hold"] = 9999.0
	var on: Node3D = other["node"]
	spot = (on.global_position + main.car.global_position) * 0.5
	stage = "wait_exit"
	_t = 0.0
	driver = main.story.make_person("Ikkinchi haydovchi") if main.story != null else null
	if driver != null:
		add_child(driver)
		var side: Vector3 = on.global_transform.basis.x
		driver.global_position = on.global_position + side * 1.6
		driver.look_at(main.car.global_position * Vector3(1, 0, 1) + Vector3(0, driver.global_position.y, 0), Vector3.UP)
		_anim(driver, "M_Talk")
	main.hud.overhear("Ikkinchi haydovchi", ["Voy, aka! Ko'zingiz qayerda edi?!", "Ey, to'xtang! Mashinamni urdingiz!", "Shoshib qayoqqa ketyapsiz, uka?"][randi() % 3], 4.0)
	if main.snd != null:
		main.snd.play("car_horn", -6.0)

func _anim(p: Node3D, a: String) -> void:
	var H = load("res://scripts/humanoid.gd")
	H.play(p, a if H.has_anim(p, a) else "Idle")

## HUD tepa qatori (hud.top_info).
func info() -> String:
	match stage:
		"wait_exit":
			return "Avariya: mashinadan tushing, haydovchi bilan gaplashing"
		"talk":
			return "Avariya: ikkinchi haydovchi bilan gaplashing"
		"waiting_ypx":
			return "YPX yo'lda  ·  %d s  ·  joyni tark etmang" % int(maxf(0.0, POLICE_WAIT - _t))
		"measure":
			return "Inspektor o'lchayapti, sxema chizilyapti"
	return ""

func prompt(pp: Vector3) -> String:
	if stage in ["wait_exit", "talk"] and main.mode == "foot" and driver != null and pp.distance_to(driver.global_position) < 2.6:
		return "E: Ikkinchi haydovchi bilan gaplashish"
	return ""

func interact() -> bool:
	if prompt(main.player_pos()) == "" or main.story == null or main.story.dialog_open:
		return false
	stage = "talk"
	var light := strength < 13.0
	var lines := [["Ikkinchi haydovchi", "Mashinam ezildi! Nima qilamiz, YPX chaqiramizmi?"]]
	main.story.ask(lines, "Kelishib olamiz" if light else "Kelishib bo'lmaydi", "102: YPX chaqirish", func(i: int):
		if i == 0 and light:
			_settle()
		else:
			if i == 0:
				main.hud.overhear("Ikkinchi haydovchi", "Yo'q, zarar katta. Hamma narsa qonun bo'yicha bo'lsin.", 4.0)
			_call_ypx())
	return true

## Kelishuv (yevroprotokol o'rniga): aybdor zararni joyida to'laydi, YPX kerak emas.
func _settle() -> void:
	var sum := _damage_other()
	if _player_guilty():
		main.story.ask([["Ikkinchi haydovchi", "Bamperim va farani tuzatish %s so'm turadi. Hozir to'laysizmi?" % UI.fmt(sum)]],
			"Yo'q, YPX chaqiring", "To'layman", func(i: int):
				if i == 1 and int(main.state.money) >= sum:
					main.state.add_money(-sum, "Avariya: kelishuv")
					main.hud.overhear("Ikkinchi haydovchi", "Mayli, rahmat. Ehtiyot bo'lib haydang.", 4.0)
					_finish()
				else:
					if i == 1:
						main.hud.toast("Pul yetmaydi: %s so'm" % UI.fmt(sum), Color(1, 0.5, 0.35))
					_call_ypx())
	else:
		main.state.add_money(sum, "Sug'urta: kelishuv (ikkinchi haydovchi to'ladi)")
		main.hud.overhear("Ikkinchi haydovchi", "Ha, men orqadan urdim, aybim. Mana, ta'miringizga.", 4.0)
		_finish()

func _call_ypx() -> void:
	stage = "waiting_ypx"
	_t = 0.0
	main.state.message("102", "Murojaatingiz qabul qilindi. YPX ekipaji avariya joyiga yo'lda. Joyni tark etmang.")
	main.hud.toast("YPX chaqirildi", UI.CYAN)

func _process(delta: float) -> void:
	if stage == "" or main == null or not main.running:
		return
	_t += delta
	if driver != null and is_instance_valid(driver) and stage in ["wait_exit", "talk", "waiting_ypx"]:
		var pp: Vector3 = main.player_pos()
		var dp := driver.global_position
		if dp.distance_to(pp) > 1.5:
			driver.look_at(Vector3(pp.x, dp.y, pp.z), Vector3.UP)
			driver.rotate_y(PI)
	# qochish: mashina bilan 60 m dan uzoqlashsa
	if stage in ["wait_exit", "talk", "waiting_ypx"] and main.player_pos().distance_to(spot) > 60.0:
		main.hud.toast("Avariya joyidan qochdingiz!", Color(1, 0.35, 0.3))
		if main.police != null:
			main.police.violation("Avariya joyidan qochish", 1, FINE * 2, true)
		_finish()
		return
	if stage == "waiting_ypx" and _t >= POLICE_WAIT:
		_ypx_arrive()

func _ypx_arrive() -> void:
	var g := _gen
	stage = "measure"
	_t = 0.0
	var on: Node3D = other["node"]
	var fwd: Vector3 = on.global_transform.basis.z
	var side := Vector3(fwd.z, 0, -fwd.x)
	var sp: Dictionary = CarFactory.SPECS[0].duplicate()
	sp["col"] = Color(0.97, 0.97, 0.97)
	cop_car = CarFactory.build(sp, false, "police")
	add_child(cop_car)
	var park := spot + side * 4.5 - fwd * 9.0
	cop_car.global_position = park - fwd * 30.0
	cop_car.rotation.y = atan2(fwd.x, fwd.z)
	var tw := create_tween()
	tw.tween_property(cop_car, "global_position", park, 4.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if main.radio != null:
		main.radio.siren(true)
	await tw.finished
	if g != _gen or not active():
		return
	if main.radio != null:
		main.radio.siren(false)
	cop = main.story.make_person("YPX inspektori") if main.story != null else null
	if cop != null:
		add_child(cop)
		cop.global_position = park + side * -1.4
		var tw2 := create_tween()
		tw2.tween_property(cop, "global_position", spot + side * 1.2, 3.0)
		_anim(cop, "Walk")
		await tw2.finished
		if g != _gen or not active() or not is_instance_valid(cop):
			return
		cop.look_at(Vector3(spot.x, cop.global_position.y, spot.z), Vector3.UP)
		cop.rotate_y(PI)
		_anim(cop, "M_Talk")
	main.hud.overhear("YPX inspektori", "Assalomu alaykum. Hujjatlaringiz: guvohnoma, texpasport, sug'urta polisi.", 4.0)
	await get_tree().create_timer(4.0).timeout
	if g != _gen or not active():
		return
	main.hud.overhear("YPX inspektori", "Tormoz izi, urilgan joy... Sxemani chizaman.", 4.0)
	await get_tree().create_timer(3.0).timeout
	if g != _gen or not active():
		return
	_show_scheme()
	await get_tree().create_timer(6.0).timeout
	if g != _gen or not active():
		return
	_verdict()

## Sxema: tepadan ko'rinish, ikkala mashina to'rtburchak, harakat yo'nalishi strelka bilan, urilgan nuqta qizil.
func _show_scheme() -> void:
	var on: Node3D = other["node"]
	_scheme = Scheme.new()
	_scheme.cars = [[main.car.global_position, main.car.global_transform.basis.z, UI.CYAN, "Siz"],
		[on.global_position, on.global_transform.basis.z, Color(1.0, 0.75, 0.3), "B"]]
	_scheme.hit = main.car.global_position + main.car.global_transform.basis.z * (2.0 if zone == "front" else (-2.0 if zone == "rear" else 0.0))
	_scheme.guilty = "Siz" if _player_guilty() else "B"
	_scheme.zone = zone
	main.hud.add_child(_scheme)

func _player_guilty() -> bool:
	return zone != "rear"   # orqadan urilgan haydovchi aybsiz; old yoki yon bilan urgan - aybdor

func _damage_other() -> int:
	return int(main.econ.price(int(clampf((strength - 6.0) * 90000.0, 300000.0, 4000000.0) / 1000.0) * 1000))

func _verdict() -> void:
	var g := _gen
	var st = main.state
	var sum := _damage_other()
	var no := "%06d" % (absi(hash(str(st.day) + str(st.hour) + str(st.plate))) % 1000000)
	if _player_guilty():
		var osago := CarInspect.valid(st, "osago")
		main.hud.overhear("YPX inspektori", "Aybdor - siz: oraliq masofa saqlanmagan. Bayonnoma №%s." % no, 5.0)
		main.econ.receipt(main.econ.price(FINE), "Avariya (aybdor), bayonnoma №" + no)
		if osago:
			st.message("Sug'urta \"Kafolat\"", "OSAGO: ikkinchi tomonga %s so'm zarar qoplandi. Sizdan to'lov olinmaydi." % UI.fmt(sum))
		else:
			main.econ.receipt(main.econ.price(200000), "OSAGO polisi yo'q")
			var pay := mini(sum, maxi(0, int(st.money)))
			st.add_money(-pay, "Avariya: ikkinchi tomon zarari")
			st.message("YPX", "OSAGO yo'qligi sababli zarar (%s so'm) o'zingizdan undirildi%s." % [UI.fmt(sum), "" if pay == sum else ", qolgani qarz bo'lib yozildi"])
	else:
		main.hud.overhear("YPX inspektori", "Siz aybsiz: orqadan urilgansiz. Ikkinchi haydovchiga bayonnoma №%s." % no, 5.0)
		var rep := sum
		st.add_money(rep, "Sug'urta: ikkinchi tomon OSAGO")
		st.message("Sug'urta \"Kafolat\"", "Ikkinchi tomon OSAGO si bo'yicha ta'miringiz uchun %s so'm o'tkazildi." % UI.fmt(rep))
	await get_tree().create_timer(5.0).timeout
	if g != _gen or not active():
		return
	if main.cur_health() <= 0.0:
		_offer_tow()
	else:
		main.hud.overhear("YPX inspektori", "Yo'lni bo'shating, oq yo'l.", 3.0)
		_finish()

func _offer_tow() -> void:
	var price: int = main.econ.price(TOW)
	main.story.ask([["YPX inspektori", "Mashinangiz yurolmaydi. Evakuator chaqiraymi? Avtoservisga olib boradi: %s so'm." % UI.fmt(price)]],
		"Yo'q", "Chaqiring", func(i: int):
			if i == 1 and int(main.state.money) >= price:
				main.state.add_money(-price, "Evakuator")
				_tow()
			_finish())

## Evakuator: mashina avtoservis darvozasi oldiga ko'chadi (servis ichida ta'mirlanadi).
func _tow() -> void:
	var dest = main.city.real_pois.get("tuning", null) if main.city != null and "real_pois" in main.city else null
	if dest == null:
		return
	if main.mode == "car":
		main._exit_car()
	var p := Vector3(dest.x, 0.3, dest.y)
	main.car.reset_to(p, 0.0)
	main.state.message("Evakuator", "Mashinangiz avtoservis darvozasi oldiga olib borildi. Usta kutyapti.")
	main.hud.toast("Evakuator mashinani servisga olib ketdi", UI.CYAN)

func _finish() -> void:
	_gen += 1
	stage = ""
	if not other.is_empty():
		other["hold"] = 0.0
	other = {}
	if _scheme != null and is_instance_valid(_scheme):
		var tw := _scheme.create_tween()
		tw.tween_property(_scheme, "modulate:a", 0.0, 0.4)
		tw.tween_callback(_scheme.queue_free)
	_scheme = null
	var gone: Array = [driver, cop, cop_car]
	driver = null
	cop = null
	cop_car = null
	await get_tree().create_timer(8.0).timeout
	for n in gone:
		if n != null and is_instance_valid(n):
			n.queue_free()


## Ekrandagi sxema paneli (shisha uslubida, o'ng tomonda).
class Scheme extends Control:
	var cars: Array = []
	var hit := Vector3.ZERO
	var guilty := ""
	var zone := ""
	const W := 340.0
	const H := 300.0

	func _ready() -> void:
		set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		position = Vector2(get_viewport_rect().size.x - W - 40.0, get_viewport_rect().size.y * 0.5 - H * 0.5)
		size = Vector2(W, H)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.25)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.08, 0.12, 0.82))
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.35), false, 1.0)
		var f := ThemeDB.fallback_font
		draw_string(f, Vector2(16, 30), "AVARIYA SXEMASI", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
		var c := Vector2(W * 0.5, H * 0.55)
		var mid: Vector3 = (cars[0][0] + cars[1][0]) * 0.5 if cars.size() == 2 else Vector3.ZERO
		var k := 16.0   # px / m
		# yo'l chiziqlari
		for i in 5:
			draw_line(Vector2(20 + i * 70, c.y), Vector2(50 + i * 70, c.y), Color(1, 1, 1, 0.25), 2.0)
		for e in cars:
			var p: Vector3 = e[0] - mid
			var fw: Vector3 = e[1]
			var ang: float = atan2(fw.x, fw.z)
			draw_set_transform(c + Vector2(p.x, p.z) * k, -ang, Vector2.ONE)
			draw_rect(Rect2(Vector2(-0.9, -2.2) * k, Vector2(1.8, 4.4) * k), Color(e[2], 0.35))
			draw_rect(Rect2(Vector2(-0.9, -2.2) * k, Vector2(1.8, 4.4) * k), e[2], false, 2.0)
			draw_line(Vector2(0, 2.2 * k), Vector2(0, 3.6 * k), e[2], 2.0)
			draw_line(Vector2(0, 3.6 * k), Vector2(-5, 3.0 * k), e[2], 2.0)
			draw_line(Vector2(0, 3.6 * k), Vector2(5, 3.0 * k), e[2], 2.0)
			draw_set_transform(c + Vector2(p.x, p.z) * k, 0.0, Vector2.ONE)
			draw_string(f, Vector2(-12, 6), String(e[3]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var hp := c + Vector2(hit.x - mid.x, hit.z - mid.z) * k
		draw_circle(hp, 6.0, Color(1.0, 0.3, 0.3))
		var who := "Aybdor: siz" if guilty == "Siz" else "Aybdor: B haydovchi"
		draw_string(f, Vector2(16, H - 18), who, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1.0, 0.45, 0.45) if guilty == "Siz" else Color(0.5, 1.0, 0.6))
