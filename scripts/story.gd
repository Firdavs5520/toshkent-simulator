extends Node3D
## Syujet (32, 72-76, 360-363): 20 missiya, dialoglar va tanlovlar; halol yoki ko'cha yo'li, ikki xil oxir.
## Kolleksiya (222): shahar bo'ylab 100 ta anor, tumanlarni 100% tugatish (311), yashirin missiya (46, 223).
## Tarixiy joylar haqida ma'lumot (221). Dialog oynasi va katta subtitrlar (167, 168).

const UI = preload("res://scripts/ui_kit.gd")
const Humanoid = preload("res://scripts/humanoid.gd")

## Joy: "poi:<id>", PLACES nomi yoki Vector2.
const MISSIONS := [
	{"t": "Toshkentga xush kelibsiz", "giver": "Jasur", "at": "poi:home",
		"intro": [["Jasur", "Keldingmi, do'stim! Farg'onadan yo'l qanday bo'ldi?"], ["Jasur", "Toshkentda hamma narsa hujjatdan boshlanadi. Avval Davlat xizmatlari markaziga bor."]],
		"stages": [["poi:dxm", "Davlat xizmatlari markaziga boring"]], "outro": [["Jasur", "Barakalla. Endi sen ham toshkentliksan, deyarli!"]], "pay": 100000},
	{"t": "Yangi raqam", "giver": "Jasur", "at": "poi:dxm",
		"intro": [["Jasur", "Telefonsiz bu shaharda ish yo'q. Mobil aloqa do'koniga bor."]],
		"stages": [["poi:sim", "Mobil aloqa do'koniga boring"]], "outro": [["Jasur", "Raqamingni Botir akaga berdim. U taksi parki egasi."]], "pay": 50000},
	{"t": "Botir akaning taksisi", "giver": "Botir aka", "at": "poi:sim",
		"intro": [["Botir aka", "Assalomu alaykum, uka. Jasur seni maqtadi. Bir sinab ko'raylik."], ["Botir aka", "Mehmonxona oldida yo'lovchi bor, uni Chorsuga olib bor."]],
		"stages": [["\"O'zbekiston\" mehmonxonasi", "Yo'lovchini oling"], ["Chorsu bozori", "Yo'lovchini Chorsuga olib boring"]],
		"outro": [["Botir aka", "Yaxshi haydar ekansan. Ertaga yana ish bor."]], "pay": 150000},
	{"t": "Issiq non", "giver": "Botir aka", "at": "Chorsu bozori",
		"intro": [["Botir aka", "Choyxonaga Chorsudan issiq non kerak. Sovib qolmasin!"]],
		"stages": [["poi:choyxona", "Nonni choyxonaga tez yetkazing", 70.0]], "outro": [["Choyxonachi", "Rahmat, bolam. Osh sizdan, pul bizdan!"]], "pay": 120000},
	{"t": "Mahalla hashari", "giver": "Mahalla raisi", "at": "Chilonzor",
		"intro": [["Mahalla raisi", "Shanba kuni hashar. Hovlini tozalashga yordam bering, odamlar sizni taniydi."]],
		"stages": [[Vector2(352, -352), "Hovliga boring va yordam bering", 0.0, 8.0]], "outro": [["Mahalla raisi", "Ofarin! Mahalla sizni unutmaydi."]], "pay": 80000, "rep": 5},
	{"t": "To'yga haydovchi", "giver": "Jasur", "at": "poi:home",
		"intro": [["Jasur", "Amakimning o'g'li uylanyapti. Kelinni olib kelishga haydovchi kerak!"]],
		"stages": [["Amir Temur xiyoboni", "Amir Temur xiyobonida suratga tushishadi"], ["Mustaqillik maydoni", "To'yxonaga olib boring"]],
		"outro": [["Jasur", "Hamma xursand! Mana senga to'y puli."]], "pay": 300000},
	{"t": "Qo'shni kasal", "giver": "Qo'shni ona", "at": "Chilonzor",
		"intro": [["Qo'shni ona", "Bolam, chollarim yuragini ushlab qoldi! Kasalxonaga olib boring!"]],
		"stages": [["poi:hospital", "Kasalxonaga tez yeting!", 90.0]], "outro": [["Shifokor", "O'z vaqtida keldingiz. Hammasi yaxshi bo'ladi."]], "pay": 50000, "rep": 6},
	{"t": "Qora Sardor", "giver": "Qora Sardor", "at": Vector2(300, -292),
		"intro": [["Qora Sardor", "Sen yangi taksistmisan? Menga tez va jim haydovchilar kerak."], ["Qora Sardor", "Bitta posilkani Sitiga olib borasan. Savol berma, ko'p pul olasan."]],
		"choice": ["Roziman (ko'cha yo'li)", "Yo'q, men halol ishlayman"], "stages": [], "outro": [], "pay": 0},
	{"t": "Posilka", "giver": "Qora Sardor", "at": Vector2(300, -292), "path": "street",
		"intro": [["Qora Sardor", "Mana posilka. Militsiyaga ko'rinma."]],
		"stages": [["Toshkent Siti", "Posilkani Sitiga olib boring", 100.0]], "outro": [["Qora Sardor", "Zo'r. Sen bilan ishlasa bo'ladi."]], "pay": 600000, "rep": -6, "wanted": 1},
	{"t": "Pochtachi", "giver": "Botir aka", "at": "poi:post", "path": "honest",
		"intro": [["Botir aka", "Sardordan uzoqroq yur, uka. Pochtaga yordam kerak ekan, o'sha halol ish."]],
		"stages": [["poi:post", "Posilkalarni oling"], ["Toshkent Siti", "Sitiga yetkazing", 100.0]], "outro": [["Pochtachi", "Rahmat! Sizday odamlar kam."]], "pay": 200000, "rep": 4},
	{"t": "Tungi poyga", "giver": "Jasur", "at": "Toshkent Siti",
		"intro": [["Jasur", "Bugun kechasi Siti yonida yigitlar yig'iladi. Sen ham bir ko'rsat!"]],
		"stages": [[Vector2(240, 120), "Poyga: 1-nuqta", 0.0, 0.0, false], [Vector2(480, 360), "Poyga: 2-nuqta", 0.0, 0.0, false], [Vector2(240, -120), "Poyga: marraga!", 0.0, 0.0, false]],
		"timer": 75.0, "outro": [["Jasur", "Sen bu shaharning eng tez haydovchisisan!"]], "pay": 400000},
	{"t": "Guvohnoma", "giver": "Botir aka", "at": "poi:home",
		"intro": [["Botir aka", "Uka, guvohnomasiz haydash xavfli. Avtomaktabga bor, imtihonni topshir."]],
		"stages": [["poi:school", "Avtomaktabga boring"]], "outro": [["Botir aka", "Imtihonni telefon yoki Avtomaktab orqali topshirasan."]], "pay": 50000},
	{"t": "Bozordagi janjal", "giver": "Sotuvchi", "at": "Chorsu bozori",
		"intro": [["Sotuvchi", "Ikki yigit rasta uchun urishyapti! Bir narsa qiling!"]],
		"choice": ["Gaplashib yarashtirish (100 000 so'm)", "Militsiya chaqirish"], "stages": [], "outro": [], "pay": 0},
	{"t": "Jasurning mashinasi", "giver": "Jasur", "at": "Yunusobod",
		"intro": [["Jasur", "Mashinam yo'lda qoldi... Sen meni Tuning ustaxonasiga olib bor."]],
		"stages": [["Yunusobod", "Jasurni oling"], ["poi:tuning", "Ustaxonaga olib boring"]], "outro": [["Jasur", "Haqiqiy do'st ekansan."]], "pay": 100000, "rep": 2},
	{"t": "Mehmon", "giver": "Botir aka", "at": "\"O'zbekiston\" mehmonxonasi",
		"intro": [["Botir aka", "Chet ellik mehmon shaharni ko'rmoqchi. Uch joyga olib bor."]],
		"stages": [["Amir Temur xiyoboni", "Amir Temur xiyoboni"], ["TV minorasi", "TV minorasi"], ["Chorsu bozori", "Chorsu bozori"]],
		"outro": [["Mehmon", "Toshkent ajoyib shahar! Thank you, rahmat!"]], "pay": 350000},
	{"t": "Katta buyurtma", "giver": "Qora Sardor", "at": Vector2(300, -292),
		"intro": [["Qora Sardor", "Oxirgi ish. Bir mashinani olib kelsang, 3 million beraman."]],
		"choice": ["Olaman (ko'cha yo'li)", "Militsiyaga xabar beraman"], "stages": [], "outro": [], "pay": 0},
	{"t": "Militsiyada", "giver": "Leytenant", "at": "poi:police",
		"intro": [["Leytenant", "Kelganingiz yaxshi bo'ldi. Gapiring, nima bilasiz?"]],
		"stages": [["poi:police", "Militsiya bo'limiga boring"]], "outro": [["Leytenant", "Rahmat. Shahar sizday odamlarga muhtoj."]], "pay": 150000},
	{"t": "Taksi parki", "giver": "Botir aka", "at": "poi:hospital",
		"intro": [["Botir aka", "Uka, kasalxonadaman. Parkni bir hafta sen boshqar: ikki yo'lovchini olib bor."]],
		"stages": [["Paxtakor", "Yo'lovchini oling"], ["Mirobod", "Mirobodga olib boring"], ["Kosmonavtlar", "Ikkinchi yo'lovchi"], ["Shayxontohur", "Shayxontohurga"]],
		"outro": [["Botir aka", "Senga ishonsa bo'ladi."]], "pay": 300000},
	{"t": "Uyga pul", "giver": "Onam", "at": "poi:post",
		"intro": [["Onam (telefonda)", "O'g'lim, yaxshimisan? Otang so'rayapti, qachon kelasan?"], ["Siz", "Yaqinda, ona. Hozir pul jo'nataman."]],
		"stages": [["poi:post", "Pochtadan uyga pul jo'nating"]], "outro": [["Onam (telefonda)", "Rahmat, bolam. Duo qilib turamiz."]], "pay": -500000, "rep": 5},
	{"t": "Yangi boshlanish", "giver": "Jasur", "at": "TV minorasi",
		"intro": [["Jasur", "Esingdami, birinchi kun? Endi sen Toshkentni bizdan yaxshi bilasan."]],
		"stages": [["TV minorasi", "TV minorasiga chiqing"]], "outro": [], "pay": 1000000, "final": true},
]

const PLAQUES := [
	["Amir Temur xiyoboni", Vector2(10, -64), "1882-yilda bog' sifatida barpo etilgan. Markazdagi Amir Temur haykali 1993-yilda o'rnatilgan. Atrofdagi chinorlar shaharning eng keksa daraxtlaridan."],
	["\"O'zbekiston\" mehmonxonasi", Vector2(-128, -92), "1974-yilda qurilgan 17 qavatli mehmonxona. Fasaddagi sharqona panjara naqshi uni shaharning ramziga aylantirgan."],
	["Mustaqillik maydoni", Vector2(150, -132), "Toshkentning bosh maydoni. Bu yerda Mustaqillik monumenti va laylaklar tasvirlangan Ezgulik arkasi joylashgan."],
	["Chorsu bozori", Vector2(330, 318), "Bu joy asrlar davomida savdo chorrahasi bo'lgan. Hozirgi katta gumbazli bino 1980-yillarda qurilgan."],
	["Ko'kaldosh madrasasi", Vector2(322, 300), "XVI asrda qurilgan madrasa, Chorsu yonidagi tepalikda turadi. Toshkentning eng katta o'rta asr madrasalaridan biri."],
	["TV minorasi", Vector2(128, 338), "Balandligi 375 metr, 1985-yilda ishga tushirilgan. Markaziy Osiyodagi eng baland inshootlardan biri."],
]

var main
var box: PanelContainer
var name_l: Label
var text_l: Label
var choice_box: HBoxContainer
var dialog_open := false
var _lines: Array = []
var _on_done: Callable
var giver: Node3D
var mark: Label3D
var anors: Array = []          # {node, i}
var _plq_near := -1

func setup(m) -> void:
	main = m
	_build_ui()
	_build_anors()
	_build_plaques()
	giver = Humanoid.build(Color(0.25, 0.45, 0.7), Color(0.15, 0.15, 0.2))
	add_child(giver)
	mark = Label3D.new()
	mark.text = "!"
	mark.font_size = 160
	mark.pixel_size = 0.01
	mark.modulate = Color(1, 0.85, 0.2)
	mark.outline_size = 20
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.no_depth_test = true
	mark.fixed_size = false
	add_child(mark)

# ---------- dialog oynasi ----------

func _build_ui() -> void:
	box = PanelContainer.new()
	UI.anchor(box, 0.5, 1, 0.5, 1, -460, -260, 460, -110)
	box.visible = false
	main.ui_root.add_child(box)
	var vb := VBoxContainer.new()
	box.add_child(vb)
	name_l = UI.lbl("", 22, UI.GOLD)
	text_l = UI.lbl("", 24, Color.WHITE)
	text_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_l.custom_minimum_size.x = 860
	vb.add_child(name_l)
	vb.add_child(text_l)
	choice_box = HBoxContainer.new()
	choice_box.add_theme_constant_override("separation", 12)
	vb.add_child(choice_box)
	vb.add_child(UI.lbl("E / Enter: davom", 13, Color(0.6, 0.7, 0.8), false))

func say(lines: Array, done: Callable) -> void:
	_lines = lines.duplicate()
	_on_done = done
	dialog_open = true
	box.visible = true
	box.modulate.a = 0.0
	create_tween().tween_property(box, "modulate:a", 1.0, 0.2)
	_next()

func _next() -> void:
	for c in choice_box.get_children():
		c.queue_free()
	if _lines.is_empty():
		dialog_open = false
		box.visible = false
		if _on_done.is_valid():
			var cb := _on_done
			_on_done = Callable()
			cb.call()
		return
	var l: Array = _lines.pop_front()
	name_l.text = String(l[0])
	text_l.text = String(l[1])

func ask(q_lines: Array, a: String, b: String, cb: Callable) -> void:
	say(q_lines, func():
		dialog_open = true
		box.visible = true
		name_l.text = "Tanlov"
		text_l.text = "Nima qilasiz?"
		for i in 2:
			var idx := i
			var btn := UI.btn([a, b][i], func():
				dialog_open = false
				box.visible = false
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if DisplayServer.get_name() != "headless" else Input.MOUSE_MODE_VISIBLE
				cb.call(idx), 18)
			choice_box.add_child(btn)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE)

func _unhandled_input(e: InputEvent) -> void:
	if not dialog_open or choice_box.get_child_count() > 0:
		return
	if e.is_action_pressed("interact") or (e is InputEventKey and e.pressed and (e as InputEventKey).keycode in [KEY_ENTER, KEY_KP_ENTER]):
		get_viewport().set_input_as_handled()
		_next()

# ---------- missiyalar ----------

func _pos(p) -> Vector2:
	if p is Vector2:
		return p
	var s := String(p)
	if s.begins_with("poi:"):
		var v: Vector3 = main.city.poi_nodes[s.substr(4)]
		return Vector2(v.x, v.z)
	for pl in main.jobs.PLACES:
		if pl[0] == s:
			return pl[1]
	return Vector2.ZERO

func _pname(p) -> String:
	if p is Vector2:
		return "Manzil"
	var s := String(p)
	if s.begins_with("poi:"):
		for pz in main.city.POIS:
			if pz["id"] == s.substr(4):
				return pz["name"]
	return s

## Hozirgi missiya (yo'lga mos kelmaydiganlari o'tkazib yuboriladi).
func current() -> Dictionary:
	var st = main.state
	while int(st.mission) < MISSIONS.size():
		var m: Dictionary = MISSIONS[st.mission]
		var p: String = m.get("path", "")
		if p == "" or p == st.life_path or (p == "honest" and st.life_path == ""):
			return m
		st.mission = int(st.mission) + 1
	return {}

func _giver_pos() -> Vector3:
	var m := current()
	if m.is_empty():
		return Vector3(0, -100, 0)
	var g := _pos(m["at"])
	return Vector3(g.x + 11.0, 0, g.y + 4.0)

func prompt(p: Vector3) -> String:
	var m := current()
	if not m.is_empty() and not main.jobs.active() and p.distance_to(_giver_pos()) < 4.0:
		return "E: %s bilan gaplashish (%s)" % [m["giver"], m["t"]]
	if _plq_near >= 0:
		return "E: " + PLAQUES[_plq_near][0] + " haqida o'qish"
	return ""

func interact() -> bool:
	var p: Vector3 = main.player_pos()
	if _plq_near >= 0:
		var pq: Array = PLAQUES[_plq_near]
		say([[pq[0], pq[2]]], Callable())
		return true
	var m := current()
	if m.is_empty() or main.jobs.active() or p.distance_to(_giver_pos()) > 4.0:
		return false
	if m.has("choice"):
		ask(m["intro"], m["choice"][0], m["choice"][1], func(i: int): _choose(i))
	else:
		say(m["intro"], func(): _start(m))
	return true

func _choose(i: int) -> void:
	var st = main.state
	var t: String = current()["t"]
	if t == "Qora Sardor":
		st.life_path = "street" if i == 0 else "honest"
		main.hud.toast("Yo'l tanlandi: " + ("ko'cha" if i == 0 else "halol"), UI.GOLD)
	elif t == "Bozordagi janjal":
		if i == 0:
			st.add_money(-100000, "Janjalni yarashtirish")
			st.rep = int(st.rep) + 4
			main.hud.toast("Yigitlar yarashdi. Bozor sizni hurmat qiladi", UI.NEON)
		else:
			st.rep = int(st.rep) + 1
			main.hud.toast("Militsiya keldi, tartib tiklandi", UI.CYAN)
	elif t == "Katta buyurtma":
		if i == 0:
			st.life_path = "street"
			st.add_money(3000000, "Sardordan pul")
			st.rep = int(st.rep) - 12
			main.police.violation("O'g'irlangan mashina", 3, 0, true)
		else:
			st.life_path = "honest"
			st.rep = int(st.rep) + 10
			main.hud.toast("Siz to'g'ri qildingiz", UI.NEON)
	_finish()

func _start(m: Dictionary) -> void:
	var stages: Array = []
	for sg in m["stages"]:
		var a: Array = sg
		var d := {"pos": _pos(a[0]), "name": _pname(a[0]), "text": "Syujet: " + String(a[1]), "stop": a[4] if a.size() > 4 else true,
			"wait": float(a[3]) if a.size() > 3 else 1.5}
		if a.size() > 2 and float(a[2]) > 0.0:
			d["timer"] = float(a[2])
		stages.append(d)
	if stages.is_empty():
		_finish()
		return
	main.jobs.start_custom("story", stages, 0, float(m.get("timer", -1.0)))

## jobs.gd chaqiradi: missiya bosqichlari tugadi.
func on_stages_done() -> void:
	var m := current()
	var outro: Array = m.get("outro", [])
	if m.get("final", false):
		outro = _ending()
	say(outro, func(): _finish())

func _ending() -> Array:
	var st = main.state
	if st.life_path == "street":
		return [["Jasur", "Pulni ko'p topding, lekin militsiya seni taniydi..."], ["Jasur", "Hali kech emas. Halol yo'lga qaytish har doim mumkin."]]
	return [["Jasur", "Botir aka parkini senga topshirmoqchi. Sen bunga loyiqsan!"], ["Botir aka", "Taksi parki endi sizniki, uka. Toshkent sizniki!"]]

func _finish() -> void:
	var st = main.state
	var m := current()
	if m.is_empty():
		return
	var pay: int = int(m.get("pay", 0))
	if pay != 0:
		st.add_money(pay if pay < 0 else main.econ.wage(pay), ("Syujet: " if pay > 0 else "Uyga jo'natildi: ") + String(m["t"]))
	st.rep = int(st.rep) + int(m.get("rep", 0))
	if int(m.get("wanted", 0)) > 0:
		main.police.violation("Shubhali posilka", int(m["wanted"]), 0, true)
	st.mission = int(st.mission) + 1
	var nx := current()
	main.hud.toast("Missiya bajarildi: %s" % m["t"], UI.GOLD)
	if not nx.is_empty():
		st.message(String(nx["giver"]), "Yangi missiya: \"%s\". Xaritadagi sariq ! belgisiga keling." % nx["t"])
	else:
		st.message("Toshkent Simulator", "Syujet tugadi! Siz %s yo'lni tanladingiz. Shahar sizni kutmoqda." % ("halol" if st.life_path != "street" else "ko'cha"))
	main.save_game()

# ---------- anorlar (222, 311, 46) ----------

func _build_anors() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 1977
	var mesh := SphereMesh.new()
	mesh.radius = 0.22
	mesh.height = 0.4
	mesh.radial_segments = 10
	mesh.rings = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.05, 0.12)
	mat.emission_enabled = true
	mat.emission = Color(1, 0.15, 0.2)
	mat.emission_energy_multiplier = 1.2
	mat.roughness = 0.3
	var lines := [-480.0, -240.0, 0.0, 240.0, 480.0]
	for i in 100:
		var g: float = lines[r.randi() % lines.size()]
		var a := r.randf_range(-470, 470)
		var side := 12.5 if r.randf() < 0.5 else -12.5
		var p := Vector2(a, g + side) if r.randf() < 0.5 else Vector2(g + side, a)
		var n := MeshInstance3D.new()
		n.mesh = mesh
		n.material_override = mat
		n.position = Vector3(p.x, 0.6, p.y)
		n.visibility_range_end = 120.0
		add_child(n)
		anors.append({"node": n, "i": i})

func district(p: Vector2) -> String:
	var best := ""
	var bd := 1e9
	for d in main.hud.map.DISTRICTS:
		var dd: float = p.distance_to(d[1])
		if dd < bd:
			bd = dd
			best = d[0]
	return best

func _check_anors() -> void:
	var st = main.state
	var pp: Vector3 = main.player_pos()
	for a in anors:
		var n: MeshInstance3D = a["node"]
		if not n.visible:
			continue
		if int(a["i"]) in st.collected:
			n.visible = false
			continue
		n.rotation.y += 0.03
		if n.position.distance_to(pp + Vector3(0, 0.6, 0)) < 2.6:
			st.collected.append(int(a["i"]))
			n.visible = false
			var c: int = st.collected.size()
			main.hud.toast("Anor topildi! %d/100" % c, Color(1, 0.4, 0.45))
			if c % 10 == 0:
				st.add_money(main.econ.price(250000), "Sovg'a: %d ta anor" % c)
			if c == 25:
				st.message("Noma'lum", "Siz anorlarni yig'yapsiz... TV minorasi ostiga yarim tunda keling. (Yashirin missiya)")
			# tuman 100% (311)
			var dn := district(Vector2(n.position.x, n.position.z))
			var tot := 0
			var got := 0
			for b in anors:
				if district(Vector2(b["node"].position.x, b["node"].position.z)) == dn:
					tot += 1
					if int(b["i"]) in st.collected:
						got += 1
			if got == tot and not (dn in st.districts_done):
				st.districts_done.append(dn)
				st.add_money(main.econ.price(1000000), "Sovg'a: %s 100%%" % dn)
				main.hud.toast("%s tumani 100%%! +1 mln so'm" % dn, UI.GOLD)

## Yashirin missiya (46, 223): 25 anordan keyin yarim tunda TV minorasi ostida.
func _secret() -> void:
	var st = main.state
	if st.collected.size() < 25 or st.secret_done:
		return
	if (st.hour >= 23.5 or st.hour < 1.0) and Vector2(main.player_pos().x, main.player_pos().z).distance_to(Vector2(120, 345)) < 10.0:
		st.secret_done = true
		say([["Sirli chol", "Anorlarni yig'ayotgan sen ekansan..."], ["Sirli chol", "Bu shaharning eng eski chinori tagida xazina bor, deyishadi. Mana, bu sening ulushing."]], func():
			st.add_money(main.econ.price(5000000), "Afsona: chinor xazinasi")
			main.hud.toast("Yashirin missiya: Chinor afsonasi!", UI.GOLD))

# ---------- tarixiy taxtachalar (221) ----------

func _build_plaques() -> void:
	var c = main.city
	for pq in PLAQUES:
		var p: Vector2 = pq[1]
		var base := Vector3(p.x, 0, p.y)
		c.box(base + Vector3(0, 0.6, 0), Vector3(0.12, 1.2, 0.12), c.m(Color(0.25, 0.22, 0.2), 0.6), false)
		c.box(base + Vector3(0, 1.3, 0), Vector3(0.9, 0.6, 0.06), c.m(Color(0.45, 0.32, 0.15), 0.4, 0.6), false)
		var l := Label3D.new()
		l.text = "i"
		l.font_size = 96
		l.pixel_size = 0.005
		l.modulate = Color(1, 0.9, 0.6)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = base + Vector3(0, 2.0, 0)
		l.visibility_range_end = 60.0
		c.add_child(l)

func _process(_d: float) -> void:
	if main == null or not main.running:
		return
	var pp: Vector3 = main.player_pos()
	var gp := _giver_pos()
	var show: bool = not main.jobs.active() and not current().is_empty()
	giver.visible = show
	mark.visible = show
	if show:
		giver.position = gp
		giver.rotation.y = atan2(pp.x - gp.x, pp.z - gp.z)
		mark.position = gp + Vector3(0, 2.6 + 0.15 * sin(Time.get_ticks_msec() / 250.0), 0)
	_plq_near = -1
	for i in PLAQUES.size():
		if Vector2(pp.x, pp.z).distance_to(PLAQUES[i][1]) < 3.0:
			_plq_near = i
	if Engine.get_process_frames() % 3 == 0:
		_check_anors()
	_secret()
