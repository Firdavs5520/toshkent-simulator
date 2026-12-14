extends Node3D
const SpikeLog = preload("res://scripts/spike_log.gd")
## Hayot tizimi: ochlik va charchoq, hushdan ketish, radar kameralar, kechasi bezorilar.
## Ro'yxat: 6, 21, 86-90, 141, 212, 339, 341.

const Humanoid = preload("res://scripts/humanoid.gd")
const UI = preload("res://scripts/ui_kit.gd")
const Chilonzor = preload("res://scripts/chilonzor.gd")

## Sozlanadigan qiymatlar (soatiga, o'yin vaqtida)
const HUNGER_RATE := 4.5
const ENERGY_RATE := 3.5
const RUN_ENERGY := 6.0            # yugurganda qo'shimcha
const LOW := 20.0
const SPEED_LIMIT := 22.3          # 80 km/soat
const CAM_FINE := 250000
const HOOLIGAN_ASK := 50000

var main
var cams: Array = []               # {pos: Vector2, cool: float, flash: OmniLight3D}
var overlay: ColorRect             # charchoq qorong'ilashuvi
var flash: ColorRect               # radar chaqnashi
var gang: Array = []               # bezorilar {node, phase}
var gang_state := "none"           # none, walk, demand, flee
var _gang_t := 0.0
var no_police := false              # sinov uchun: militsiya mashinasi bezorilarni qo'rqitmaydi
var _gang_cool := 0.0
var _last_h := -1.0
var _warn_h := false
var _warn_e := false

func setup(m) -> void:
	main = m
	_build_cams()
	overlay = ColorRect.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.color = Color(0, 0, 0, 0)
	main.ui_root.add_child(overlay)
	main.ui_root.move_child(overlay, 0)
	flash = ColorRect.new()
	flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.color = Color(1, 1, 1, 0)
	main.ui_root.add_child(flash)

# ---------- radar kameralar (21, 341) ----------

## Asosiy ko'chalarda kvartal o'rtasida ustun, kamera va "80" belgisi.
func _build_cams() -> void:
	var c = main.city
	var pole: StandardMaterial3D = c.m(Color(0.55, 0.57, 0.6), 0.5, 0.6)
	var body: StandardMaterial3D = c.m(Color(0.92, 0.92, 0.9), 0.4)
	var lens: StandardMaterial3D = c.m(Color(0.05, 0.05, 0.08), 0.1, 0.3)
	var pts: Array = []   # [joy, ko'cha Z bo'ylabmi]
	for g in [-240.0, 240.0]:
		for a in [-360.0, -120.0, 120.0, 360.0]:
			pts.append([Vector2(g + 9.5, a), true])
			pts.append([Vector2(a, g - 9.5), false])
	for pt in pts:
		var p: Vector2 = pt[0]
		var base := Vector3(p.x, 0, p.y)
		c.cyl(base + Vector3(0, 3.0, 0), 0.09, 0.12, 6.0, pole, null, 10)
		c.box(base + Vector3(0, 6.2, 0), Vector3(0.5, 0.42, 0.75), body, false)
		c.box(base + Vector3(0, 6.18, 0.4), Vector3(0.3, 0.26, 0.06), lens, false)
		c.box(base + Vector3(0, 6.18, -0.4), Vector3(0.3, 0.26, 0.06), lens, false)
		# "80" belgisi ikki tomonlama, ko'cha bo'ylab qaragan
		var sg := Node3D.new()
		sg.position = base + Vector3(0, 3.6, 0)
		sg.rotation.y = 0.0 if pt[1] else PI / 2.0
		c.add_child(sg)
		var ringm := MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = 0.5
		rm.bottom_radius = 0.5
		rm.height = 0.04
		rm.radial_segments = 24
		ringm.mesh = rm
		ringm.material_override = c.m(Color(0.8, 0.08, 0.08), 0.5)
		ringm.rotation.x = PI / 2.0
		sg.add_child(ringm)
		var disc := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.41
		cm.bottom_radius = 0.41
		cm.height = 0.06
		cm.radial_segments = 24
		disc.mesh = cm
		disc.material_override = c.m(Color(0.95, 0.95, 0.95), 0.5)
		disc.rotation.x = PI / 2.0
		sg.add_child(disc)
		for side in [1.0, -1.0]:
			var sign := Label3D.new()
			sign.text = "80"
			sign.font_size = 96
			sign.pixel_size = 0.006
			sign.outline_size = 0
			sign.modulate = Color(0.05, 0.05, 0.05)
			sign.position = Vector3(0, 0, 0.035 * side)
			sign.rotation.y = 0.0 if side > 0.0 else PI
			sg.add_child(sign)
		var fl := OmniLight3D.new()
		fl.position = base + Vector3(0, 6.0, 0)
		fl.omni_range = 18.0
		fl.light_energy = 0.0
		fl.shadow_enabled = false
		c.add_child(fl)
		cams.append({"pos": p, "cool": 0.0, "flash": fl})

func _check_cams(delta: float) -> void:
	for cam in cams:
		cam["cool"] = maxf(0.0, float(cam["cool"]) - delta)
		var fl: OmniLight3D = cam["flash"]
		if fl.light_energy > 0.0:
			fl.light_energy = maxf(0.0, fl.light_energy - delta * 40.0)
	if flash.color.a > 0.0:
		flash.color.a = maxf(0.0, flash.color.a - delta * 2.5)
	if main.mode != "car" or main.jobs.kind == "ambulance":
		return
	var pp: Vector3 = main.car.position
	var p2 := Vector2(pp.x, pp.z)
	var sp: float = absf(main.car.v)
	for cam in cams:
		if float(cam["cool"]) > 0.0:
			continue
		if p2.distance_to(cam["pos"]) < 16.0 and sp > SPEED_LIMIT:
			cam["cool"] = 30.0
			(cam["flash"] as OmniLight3D).light_energy = 12.0
			flash.color.a = 0.55
			main.pay_fine(CAM_FINE, "Tezlik %d km/soat (radar)" % int(sp * 3.6))

# ---------- ochlik va charchoq (6, 86-90, 339) ----------

func _needs(delta: float) -> void:
	var st = main.state
	var h: float = float(st.day) * 24.0 + float(st.hour)
	if _last_h < 0.0 or absf(h - _last_h) > 3.0:
		# yangi o'yin, uxlash yoki yuklash: farqni hisoblamaymiz
		_last_h = h
		return
	var dh := h - _last_h
	_last_h = h
	if dh <= 0.0 or main.in_prison > 0.0:
		return
	var run: bool = main.mode == "foot" and Input.is_action_pressed("run")
	var k: float = main.diff()
	st.hunger = maxf(0.0, float(st.hunger) - HUNGER_RATE * dh * k)
	st.energy = maxf(0.0, float(st.energy) - (ENERGY_RATE + (RUN_ENERGY * main.acts.run_cost_k() if run else 0.0)) * dh * k)
	if st.hunger < LOW and not _warn_h:
		_warn_h = true
		main.hud.toast("Qorningiz och! Choyxona yoki somsaxonaga boring", Color(1, 0.75, 0.3))
	elif st.hunger >= LOW:
		_warn_h = false
	if st.energy < LOW and not _warn_e:
		_warn_e = true
		main.hud.toast("Charchadingiz. Uyga borib uxlang yoki choy iching", Color(1, 0.75, 0.3))
	elif st.energy >= LOW:
		_warn_e = false
	if st.hunger <= 0.0 or st.energy <= 0.0:
		_faint(st.hunger <= 0.0)

## Hushdan ketish: kasalxonaga olib boriladi, davolanish puli olinadi, vaqt o'tadi.
func _faint(hungry: bool) -> void:
	var st = main.state
	if main.mode == "car":
		main._exit_car()
	var hp: Vector3 = main.city.poi_nodes["hospital"]
	main.foot.position = hp + Vector3(0, 0.3, 0)
	main.foot.velocity = Vector3.ZERO
	st.add_money(-150000, "Kasalxona: davolanish")
	st.hunger = 45.0
	st.energy = 50.0
	st.hour += 5.0
	if st.hour >= 24.0:
		st.hour -= 24.0
		st.day += 1
	_last_h = -1.0
	main.jobs.stop(true)
	main._update_env(true)
	main._snap_camera()
	st.message("Kasalxona", ("Ochlikdan" if hungry else "Charchoqdan") + " hushdan ketdingiz. Davolanish: 150 000 so'm. Ovqatlanishni va uxlashni unutmang.")
	main.hud.toast(("Ochlikdan" if hungry else "Charchoqdan") + " hushdan ketdingiz! Kasalxona: -150 000 so'm", Color(1, 0.45, 0.35))

func eat(price: int, food: float, energy: float, name: String) -> bool:
	var st = main.state
	if st.money < price:
		main.hud.toast("Pul yetmaydi", Color(1, 0.5, 0.35))
		return false
	price = main.econ.price(price)
	if st.money < price:
		main.hud.toast("Pul yetmaydi", Color(1, 0.5, 0.35))
		return false
	st.add_money(-price, name)
	main.econ.event("eat")
	if name.begins_with("Palov"):
		main.econ.event("eat_osh")
	st.hunger = minf(100.0, float(st.hunger) + food)
	st.energy = minf(100.0, float(st.energy) + energy)
	main.style.on_eat(food)
	main.style.food_effect(name)
	main.hud.toast("Yoqimli ishtaha! %s" % name, UI.NEON)
	return true

func slept() -> void:
	main.state.energy = 100.0
	if main.phone:
		main.phone.charge()
	main.state.hunger = maxf(10.0, float(main.state.hunger) - 15.0)
	_last_h = -1.0

func _overlay() -> void:
	var e: float = float(main.state.energy)
	var a := 0.0
	if e < LOW:
		a = (1.0 - e / LOW) * 0.45
		a *= 0.75 + 0.25 * sin(Time.get_ticks_msec() / 700.0)
	overlay.color.a = a

# ---------- bezorilar (212) ----------

func _night() -> bool:
	var h: float = main.state.hour
	return h >= 21.0 or h < 4.5

func _in_chilonzor(p: Vector3) -> bool:
	var o: Vector2 = Chilonzor.ORIGIN
	return p.x > o.x + 10.0 and p.x < o.x + 230.0 and p.z > o.y + 10.0 and p.z < o.y + 230.0

func _spawn_gang(pp: Vector3) -> void:
	_clear_gang()
	var back: Vector3 = -main.player_forward()
	back.y = 0.0
	if back.length() < 0.1:
		back = Vector3(0, 0, -1)
	back = back.normalized()
	var side := Vector3(back.z, 0, -back.x)
	var shirts := [Color(0.08, 0.08, 0.09), Color(0.2, 0.2, 0.22), Color(0.12, 0.15, 0.2)]
	for i in 3:
		var n := Humanoid.build(shirts[i], Color(0.1, 0.1, 0.12), Color(0.78, 0.58, 0.44), Color(0.05, 0.04, 0.04))
		add_child(n)
		n.position = pp + back * (22.0 + i * 1.5) + side * (i - 1) * 1.4
		gang.append({"node": n, "phase": float(i)})
	gang_state = "walk"
	_gang_t = 0.0

func _clear_gang() -> void:
	for g in gang:
		(g["node"] as Node3D).queue_free()
	gang.clear()
	gang_state = "none"

func _gang(delta: float) -> void:
	_gang_cool = maxf(0.0, _gang_cool - delta)
	var pp: Vector3 = main.player_pos()
	if gang_state == "none":
		if main.mode == "foot" and _night() and _gang_cool <= 0.0 and main.in_prison <= 0.0 and _in_chilonzor(pp):
			_gang_cool = 150.0
			_spawn_gang(pp)
			main.hud.toast("Orqangizdan kimdir kelyapti...", Color(1, 0.7, 0.4))
		return
	_gang_t += delta
	var police_near: bool = not no_police and not main.traffic.police_near(pp, 60.0).is_empty()
	var lead: Node3D = gang[0]["node"]
	var dist := Vector2(lead.position.x, lead.position.z).distance_to(Vector2(pp.x, pp.z))
	if gang_state != "flee" and (police_near or main.mode == "car" or dist > 60.0 or main.in_prison > 0.0):
		if police_near:
			main.hud.toast("Bezorilar militsiyani ko'rib qochib ketdi", UI.CYAN)
		gang_state = "flee"
		_gang_t = 0.0
	match gang_state:
		"walk":
			_move_gang(pp, 2.6, delta)
			if dist < 3.2:
				gang_state = "demand"
				_gang_t = 0.0
				main.hud.toast("\"Ey, uka! Pul bor-mi? %s so'm ber, tinch ketamiz\"" % UI.fmt(HOOLIGAN_ASK), Color(1, 0.6, 0.4))
		"demand":
			_face_gang(pp)
			main.hud.set_hint("E: %s so'm berish   ·   Qochish: Shift" % UI.fmt(HOOLIGAN_ASK))
			if dist > 9.0:
				gang_state = "walk"
			elif _gang_t > 9.0:
				var st = main.state
				var take: int = clampi(int(st.money * 0.1), 0, 300000)
				if take > 0:
					st.add_money(-take, "Bezorilar tortib oldi")
				st.message("Militsiya 102", "Bezorilar bilan muammo bo'lsa 102 ga qo'ng'iroq qiling. Kechasi yoritilgan joylarda yuring.")
				main.hud.toast("Bezorilar %s so'm tortib olib qochdi!" % UI.fmt(take), Color(1, 0.4, 0.35))
				gang_state = "flee"
				_gang_t = 0.0
		"flee":
			var away: Vector3 = lead.position - pp
			away.y = 0.0
			_move_gang(lead.position + away.normalized() * 20.0, 5.0, delta)
			if _gang_t > 6.0:
				_clear_gang()

func pay_gang() -> bool:
	if gang_state != "demand":
		return false
	var st = main.state
	if st.money < HOOLIGAN_ASK:
		main.hud.toast("Pulingiz yetmaydi!", Color(1, 0.5, 0.35))
		return true
	st.add_money(-HOOLIGAN_ASK, "Bezorilarga berildi")
	main.hud.toast("\"Rahmat, uka. Ko'rishguncha\"", Color(1, 0.75, 0.4))
	gang_state = "flee"
	_gang_t = 0.0
	return true

func _move_gang(to: Vector3, spd: float, delta: float) -> void:
	for g in gang:
		var n: Node3D = g["node"]
		var d: Vector3 = to - n.position
		d.y = 0.0
		if d.length() > 2.0:
			n.position += d.normalized() * spd * delta
			n.rotation.y = atan2(d.x, d.z)
			g["phase"] = float(g["phase"]) + delta * spd * 4.0
			Humanoid.animate(n, g["phase"], 0.55)
		else:
			Humanoid.animate(n, 0.0, 0.0)

func _face_gang(pp: Vector3) -> void:
	for g in gang:
		var n: Node3D = g["node"]
		var d: Vector3 = pp - n.position
		n.rotation.y = atan2(d.x, d.z)
		Humanoid.animate(n, 0.0, 0.0)

# ---------- sikl ----------

func _process(delta: float) -> void:
	SpikeLog.begin("life:p")
	_sl_process(delta)
	SpikeLog.end()

func _sl_process(delta: float) -> void:
	if main == null or not main.booted:
		return
	if not main.running:
		overlay.color.a = 0.0
		return
	_needs(delta)
	_overlay()
	_check_cams(delta)
	_gang(delta)
