extends Node
const SpikeLog = preload("res://scripts/spike_log.gd")
## Telefon tizimi: bildirishnomalar (146), qo'ng'iroqlar (163), batareya,
## fotorejim (55) va galereya, kontaktlar, fon rasmi va g'ilof (162).
## Ko'rinishi menus.gd ichidagi _phone() da chiziladi; bu yerda mantiq va HUD ustidagi oynalar.

const UI = preload("res://scripts/ui_kit.gd")
const PhoneIcon = preload("res://scripts/phone_icon.gd")
const Glass = preload("res://scripts/glass.gd")
const Lang = preload("res://scripts/lang.gd")

const WALLS := [["Tun", Color(0.05, 0.08, 0.18), Color(0.25, 0.05, 0.35)], ["Neon", Color(0.0, 0.25, 0.22), Color(0.02, 0.05, 0.12)],
	["Shom", Color(0.55, 0.2, 0.1), Color(0.12, 0.04, 0.15)], ["Osmon", Color(0.15, 0.45, 0.75), Color(0.02, 0.12, 0.3)],
	["Grafit", Color(0.16, 0.17, 0.19), Color(0.04, 0.04, 0.05)]]
const CASES := [["Qora", Color(0.08, 0.08, 0.09)], ["Kumush", Color(0.6, 0.62, 0.66)], ["Moviy", Color(0.1, 0.25, 0.55)],
	["Qizil", Color(0.55, 0.06, 0.08)], ["Oltin", Color(0.72, 0.56, 0.25)]]
const CONTACTS := [["Ona", "Onam"], ["Sardor", "Do'stim Sardor"], ["Mexanik", "Usta Rustam"], ["102", "Militsiya"], ["103", "Tez yordam"], ["104", "Gaz xizmati"]]
const PHOTO_DIR := "user://photos"
const CALL_GAP := 420.0          # tasodifiy qo'ng'iroqlar orasidagi o'rtacha vaqt (s)

var main
var unread := 0
var banner: PanelContainer
var _ban_from: Label
var _ban_text: Label
var _ban_icon: Control
var _call_av: Label
var _ban_t := 0.0
var _queue: Array = []
var call_box: PanelContainer
var _call_l: Label
var _call: Dictionary = {}
var _call_t := 0.0
var _next_call := 240.0
var photo := false
var _photo_ui: Control
var _photo_l: Label
var _p_yaw := 0.0
var _p_pitch := -0.2
var _p_dist := 6.0
var _p_off := Vector3.ZERO
var _p_fov := 70.0
var _p_filter := 0
var _flash: ColorRect
var _hud_vis := true

func setup(m) -> void:
	main = m
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer: Control = main.ui_root
	# xabar bildirishnomasi: tepada shisha karta, muzli belgi, kimdan, matn (36/66-maslahat)
	banner = Glass.Pane.new(Vector2(16, 10), Glass.GLASS, 24.0, 12.0)
	UI.anchor(banner, 0.5, 0, 0.5, 0, -270, -120, 270, -20)
	var hb := Glass.row(14)
	banner.add_child(hb)
	_ban_icon = Glass.IceDot.new("bubble", 40.0)
	_ban_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ban_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_ban_icon)
	var vb := Glass.col(2)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(vb)
	var top := Glass.row(8)
	vb.add_child(top)
	_ban_from = Glass.lbl("", 15, 700)
	_ban_from.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_ban_from)
	top.add_child(Glass.lbl(Lang.t("hozir"), 11, 500, Glass.SUB))
	_ban_text = Glass.lbl("", 14, 400, Color(1, 1, 1, 0.86))
	_ban_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ban_text.max_lines_visible = 2
	vb.add_child(_ban_text)
	banner.visible = false
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(banner)

	# kiruvchi qo'ng'iroq (90-maslahat): tepada shisha kapsula: dumaloq avatar, ism,
	# yashil "qabul" (Y) va qizil "rad" (N) dumaloq belgilar
	call_box = Glass.Pane.new(Vector2(14, 10), Glass.GLASS, 34.0, 12.0, Glass.MONEY)
	UI.anchor(call_box, 0.5, 0, 0.5, 0, -230, 24, 230, 96)
	call_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ch := Glass.row(14)
	call_box.add_child(ch)
	_call_av = Label.new()
	_call_av.custom_minimum_size = Vector2(48, 48)
	_call_av.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_call_av.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_call_av.add_theme_font_override("font", Glass.font(500))
	_call_av.add_theme_font_size_override("font_size", 22)
	var avs := StyleBoxFlat.new()
	avs.bg_color = Color(0.2, 0.55, 0.45)
	avs.set_corner_radius_all(24)
	avs.corner_detail = 12
	_call_av.add_theme_stylebox_override("normal", avs)
	_call_av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ch.add_child(_call_av)
	var cv := Glass.col(0)
	cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.alignment = BoxContainer.ALIGNMENT_CENTER
	ch.add_child(cv)
	cv.add_child(Glass.cap(Lang.t("QO'NG'IROQ"), 11, Glass.MONEY))
	_call_l = Glass.lbl("", 19, 500)
	cv.add_child(_call_l)
	for k in 2:
		var bv := Glass.col(2)
		bv.alignment = BoxContainer.ALIGNMENT_CENTER
		var dot := _CallDot.new(k == 0)
		bv.add_child(dot)
		var kl := Glass.cap(["Y", "N"][k], 10, Glass.SUB)
		kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bv.add_child(kl)
		ch.add_child(bv)
	call_box.visible = false
	layer.add_child(call_box)

	_photo_ui = Control.new()
	_photo_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_photo_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photo_ui.visible = false
	_photo_ui.process_mode = Node.PROCESS_MODE_ALWAYS
	# foto rejim (58/69-maslahat): burchak belgilari va pastda shisha panel
	_photo_ui.add_child(_Corners.new())
	var pp := Glass.Pane.new(Vector2(20, 10), Glass.GLASS, 22.0, 12.0)
	pp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.anchor(pp, 0.5, 1, 0.5, 1, -560, -92, 560, -36)
	var pr := Glass.row(14)
	pr.alignment = BoxContainer.ALIGNMENT_CENTER
	pr.add_child(Glass.Ico.new("camera", 20.0, Glass.ICE, 1.6))
	_photo_l = Glass.lbl("", 15, 500, Glass.ICE)
	_photo_l.custom_minimum_size.x = 70
	pr.add_child(_photo_l)
	pr.add_child(Glass.hints([["WASD", Lang.t("surish")], ["G'ildirak", Lang.t("masofa")], ["[ ]", "FOV"],
		["F", Lang.t("filtr")], ["Enter", Lang.t("surat")], ["Esc", Lang.t("chiqish")]]))
	pp.add_child(pr)
	_photo_ui.add_child(pp)
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_photo_ui.add_child(_flash)
	main.add_child.call_deferred(_wrap_layer(_photo_ui))

## Fon rasmi: osmon gradienti, quyosh/oy, Toshkent silueti (TV minorasi, panel uylar, Chorsu gumbazi)
## va pastda ikat naqshli tasma. Har bir mavzu uchun bir marta yaratiladi.
static var _walls := {}

static func wallpaper(i: int) -> ImageTexture:
	if _walls.has(i):
		return _walls[i]
	var W := 360
	var H := 760
	var wl: Array = WALLS[clampi(i, 0, WALLS.size() - 1)]
	var c1: Color = wl[1]
	var c2: Color = wl[2]
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for y in H:
		var t := float(y) / H
		var row := c2.lerp(c1.lightened(0.25), clampf(t * 1.25, 0.0, 1.0))
		for x in W:
			img.set_pixel(x, y, row)
	# quyosh / oy
	var sun := Vector2(250, 430)
	var sc := c1.lightened(0.6)
	for y in range(330, 530):
		for x in range(150, 350):
			var d := Vector2(x, y).distance_to(sun)
			if d < 95.0:
				var a := clampf((95.0 - d) / 95.0, 0.0, 1.0) * 0.35
				if d < 52.0:
					a = 0.92
				img.set_pixel(x, y, img.get_pixel(x, y).lerp(sc, a))
	var sil := c2.darkened(0.55)
	sil.a = 1.0
	var far := c2.lerp(c1, 0.35).darkened(0.25)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + i
	# uzoq binolar
	var x0 := 0
	while x0 < W:
		var bw := rng.randi_range(18, 40)
		var bh := rng.randi_range(40, 120)
		img.fill_rect(Rect2i(x0, 560 - bh, bw, bh + 200), far)
		x0 += bw + rng.randi_range(0, 6)
	# TV minorasi
	var tx := 92
	img.fill_rect(Rect2i(tx - 3, 300, 6, 300), sil)
	img.fill_rect(Rect2i(tx - 10, 380, 20, 14), sil)
	img.fill_rect(Rect2i(tx - 7, 360, 14, 10), sil)
	img.fill_rect(Rect2i(tx - 1, 250, 2, 50), sil)
	for k in 3:
		img.fill_rect(Rect2i(tx - 26 + k * 2, 560 - k * 60, 4, 60), sil)
		img.fill_rect(Rect2i(tx + 22 - k * 2, 560 - k * 60, 4, 60), sil)
	# yaqin panel uylar (deraza chiroqlari bilan)
	x0 = -10
	var lit := Color(1.0, 0.82, 0.45)
	while x0 < W:
		var bw2 := rng.randi_range(46, 74)
		var bh2 := rng.randi_range(90, 170)
		var top := 640 - bh2
		img.fill_rect(Rect2i(x0, top, bw2, H - top), sil)
		for wy in range(top + 8, 630, 11):
			for wx in range(x0 + 5, x0 + bw2 - 5, 9):
				if rng.randf() < 0.22 and wx >= 0 and wx < W - 4:
					img.fill_rect(Rect2i(wx, wy, 4, 5), lit)
		x0 += bw2 + rng.randi_range(4, 16)
	# Chorsu gumbazi
	var dc := Vector2(285, 640)
	for y in range(560, 640):
		for x in range(220, 350):
			var e := Vector2((x - dc.x) / 62.0, (y - dc.y) / 70.0)
			if e.length() < 1.0:
				img.set_pixel(x, y, sil)
	img.fill_rect(Rect2i(215, 636, 140, H - 636), sil)
	# ikat tasma
	var ik: Image = (UI.ikat_tex() as ImageTexture).get_image()
	for y in 16:
		for x in W:
			var p := ik.get_pixel(x % ik.get_width(), y % ik.get_height())
			p.a = 0.9
			img.set_pixel(x, 700 + y, img.get_pixel(x, 700 + y).lerp(p, 0.75))
	var tex := ImageTexture.create_from_image(img)
	_walls[i] = tex
	return tex

func _wrap_layer(c: Control) -> CanvasLayer:
	var cl := CanvasLayer.new()
	cl.layer = 20
	cl.process_mode = Node.PROCESS_MODE_ALWAYS
	cl.add_child(c)
	return cl

# ---------- bildirishnomalar ----------

## Yangi o'yin yoki saqlash yuklanganda chaqiriladi.
func bind_state() -> void:
	unread = 0
	_queue.clear()
	_call = {}
	call_box.visible = false
	if not main.state.message_added.is_connected(_on_message):
		main.state.message_added.connect(_on_message)

func _on_message(from: String, text: String) -> void:
	unread += 1
	_queue.append([from, text])

func clear_unread() -> void:
	unread = 0

func notify(from: String, text: String) -> void:
	_queue.append([from, text])

# ---------- batareya ----------

func battery() -> int:
	var st = main.state
	return clampi(int(float(st.battery)), 1, 100)

func _drain(delta: float) -> void:
	var st = main.state
	# 1 o'yin soati = 60 s; to'liq zaryad ~30 o'yin soati yetadi
	var k := 2.0 if main.menus.cur == "phone" else 1.0
	st.battery = maxf(1.0, float(st.battery) - delta / 60.0 * 3.3 * k)
	if int(st.battery) == 15 and not bool(st.bat_warned):
		st.bat_warned = true
		notify("Telefon", "Batareya 15%. Uyda uxlaganda zaryadlanadi yoki do'kondan powerbank oling.")

func charge(full := true) -> void:
	main.state.battery = 100.0 if full else minf(100.0, float(main.state.battery) + 50.0)
	main.state.bat_warned = false

# ---------- qo'ng'iroqlar ----------

## Kiruvchi qo'ng'iroq: Y qabul, N rad etish. on_accept qabul qilinganda chaqiriladi.
func incoming(from: String, lines: Array, on_accept := Callable()) -> void:
	if not _call.is_empty() or photo:
		return
	_call = {"from": from, "lines": lines, "cb": on_accept}
	_call_t = 18.0
	call_box.visible = true
	var who := String(from)
	_call_av.text = who.left(1).to_upper()
	(_call_av.get_theme_stylebox("normal") as StyleBoxFlat).bg_color = Color.from_hsv(float(absi(hash(who)) % 360) / 360.0, 0.5, 0.55)
	main.radio.ping(true)

func _call_text() -> String:
	return String(_call["from"])

func _accept() -> void:
	var c := _call
	_call = {}
	call_box.visible = false
	var cb: Callable = c["cb"]
	main.story.say(c["lines"], func():
		if cb.is_valid():
			cb.call())
	main.state.stats["calls"] = int(main.state.stats.get("calls", 0)) + 1

func _decline() -> void:
	_call = {}
	call_box.visible = false

func _random_call() -> void:
	var st = main.state
	if not st.sim or main.story.dialog_open or main.menus.any_open():
		return
	var h := float(st.hunger)
	var r := randi() % 4
	if r == 0 or h < 35.0:
		var tip := "Ovqatlanishni unutma, choyxonada palov bor." if h < 50.0 else "Ishlaring yaxshimi? Dam olishni ham unutma."
		incoming("Ona", [["Ona", "Assalomu alaykum, bolam! " + tip], ["Siz", "Va alaykum assalom, oyijon. Xavotir olmang."], ["Ona", "Barakalla. Ehtiyot bo'lib yur!"]], func():
			st.rep = int(st.rep) + 1)
	elif r == 1:
		incoming("Sardor", [["Sardor", "Oshna, kechqurun Chilonzorda gaplashib o'tiramizmi?"], ["Siz", "Ko'ramiz, ishlar ko'p."], ["Sardor", "Mayli, bo'sh bo'lsang qo'ng'iroq qil."]])
	elif r == 2 and not st.owned.is_empty():
		incoming("Usta Rustam", [["Usta Rustam", "Mashinangiz moyini tekshirib turing, har 60 km da almashtirish kerak."], ["Siz", "Rahmat, usta."]])
	else:
		incoming("Bank", [["Bank", "Hurmatli mijoz, kartangizga yangi kredit taklifi bor. Telefon → Bank."], ["Siz", "Tushunarli."]])

## Kontaktga qo'ng'iroq qilish (telefon ilovasidan).
func dial(id: String) -> String:
	var st = main.state
	match id:
		"103":
			if float(main.cur_health()) < 100.0 or float(st.sick) > 0.0 or float(st.hp) < 99.0:
				if int(st.money) < 120000:
					return "Tez yordam: xizmat 120 000 so'm, pulingiz yetmaydi."
				st.add_money(-120000, "Tez yordam chaqiruvi")
				st.sick = 0
				st.hp = 100.0
				return "Tez yordam keldi: sog'ligingiz tiklandi (-120 000 so'm)."
			return "Tez yordam: sizda shikoyat yo'qmi? Yaxshi, sog' bo'ling!"
		"102":
			return "Militsiya: navbatchi qisqa javob berdi: \"Rahmat, kuzatamiz\"."
		"104":
			return "Gaz xizmati: hududingizda nosozlik yo'q."
		"Ona":
			st.rep = int(st.rep) + 1
			return "Onangiz xursand bo'ldi: \"Bolam, ovozingni eshitdim, rahmat!\" (+1 obro')"
		"Sardor":
			return "Sardor: \"Bugun bandman, ertaga choyxonada ko'rishamiz!\""
		"Mexanik":
			return "Usta Rustam: \"Ta'mirlash ustaxonasiga keling, mashinangizni ko'raman\"."
	return ""

# ---------- fotorejim ----------

func toggle_photo() -> void:
	photo = not photo
	if photo:
		_hud_vis = main.hud.visible
		main.hud.visible = false
		get_tree().paused = true
		var p: Vector3 = main.player_pos()
		_p_off = Vector3.ZERO
		_p_yaw = main.cam_yaw
		_p_pitch = -0.2
		_p_dist = 7.0
		_p_fov = main.cam.fov
		_p_filter = 0
		_photo_ui.visible = true
		_place_cam(p)
	else:
		get_tree().paused = false
		main.hud.visible = _hud_vis
		_photo_ui.visible = false
		main.cam.fov = _p_fov if _p_fov > 1.0 else 70.0
		_apply_filter(0)
	_photo_text()

func _photo_text() -> void:
	_photo_l.text = Lang.t(["Oddiy", "Qora-oq", "Iliq", "Sovuq", "Kino"][_p_filter])

func _place_cam(p: Vector3) -> void:
	var c: Camera3D = main.cam
	var dir := Vector3(sin(_p_yaw) * cos(_p_pitch), -sin(_p_pitch), cos(_p_yaw) * cos(_p_pitch))
	var focus := p + Vector3(0, 1.2, 0) + _p_off
	c.global_position = focus + dir * _p_dist
	c.look_at(focus, Vector3.UP)

func _apply_filter(i: int) -> void:
	var env: Environment = main.env
	env.adjustment_enabled = i != 0
	env.adjustment_brightness = 1.0
	env.adjustment_contrast = [1.0, 1.15, 1.05, 1.05, 1.2][i]
	env.adjustment_saturation = [1.0, 0.0, 1.25, 0.85, 0.8][i]

func _take_photo() -> void:
	DirAccess.make_dir_recursive_absolute(PHOTO_DIR)
	_photo_ui.visible = false
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if _p_filter == 2:
		img.adjust_bcs(1.0, 1.0, 1.0)
	var t := Time.get_datetime_dict_from_system()
	var path := "%s/surat_%04d%02d%02d_%02d%02d%02d.png" % [PHOTO_DIR, t.year, t.month, t.day, t.hour, t.minute, t.second]
	img.save_png(path)
	_photo_ui.visible = true
	_flash.color.a = 0.9
	main.state.stats["photos"] = int(main.state.stats.get("photos", 0)) + 1
	main.econ.event("photo")

func photos() -> Array:
	var d := DirAccess.open(PHOTO_DIR)
	if d == null:
		return []
	var a := Array(d.get_files()).filter(func(n): return n.ends_with(".png"))
	a.sort()
	a.reverse()
	return a

func _input(e: InputEvent) -> void:
	if not photo:
		if not _call.is_empty() and e is InputEventKey and e.pressed and not e.echo:
			if e.keycode == KEY_Y:
				_accept()
				get_viewport().set_input_as_handled()
			elif e.keycode == KEY_N:
				_decline()
				get_viewport().set_input_as_handled()
		elif e.is_action_pressed("photo") and main.running and not main.ui_open():
			toggle_photo()
			get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_p_yaw -= e.relative.x * 0.005
		_p_pitch = clampf(_p_pitch - e.relative.y * 0.005, -1.4, 1.2)
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_p_dist = maxf(1.5, _p_dist - 0.6)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_p_dist = minf(30.0, _p_dist + 0.6)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_P, KEY_ESCAPE:
				toggle_photo()
			KEY_ENTER, KEY_KP_ENTER:
				_take_photo()
			KEY_F:
				_p_filter = (_p_filter + 1) % 5
				_apply_filter(_p_filter)
				_photo_text()
			KEY_BRACKETLEFT:
				main.cam.fov = clampf(main.cam.fov - 5.0, 20.0, 110.0)
			KEY_BRACKETRIGHT:
				main.cam.fov = clampf(main.cam.fov + 5.0, 20.0, 110.0)

func _process(delta: float) -> void:
	SpikeLog.begin("phone_os:p")
	_sl_process(delta)
	SpikeLog.end()

func _sl_process(delta: float) -> void:
	if main == null or not main.booted:
		return
	if photo:
		var mv := Vector3.ZERO
		if Input.is_key_pressed(KEY_W): mv.z -= 1
		if Input.is_key_pressed(KEY_S): mv.z += 1
		if Input.is_key_pressed(KEY_A): mv.x -= 1
		if Input.is_key_pressed(KEY_D): mv.x += 1
		if mv != Vector3.ZERO:
			_p_off += mv.normalized().rotated(Vector3.UP, _p_yaw) * delta * 8.0
			_p_off = _p_off.limit_length(25.0)
		_place_cam(main.player_pos())
		_flash.color.a = maxf(0.0, _flash.color.a - delta * 3.0)
		return
	if not main.running:
		return
	_drain(delta)
	# bildirishnoma navbati
	if _ban_t > 0.0:
		_ban_t -= delta
		var k := clampf(minf(4.0 - _ban_t, _ban_t) * 3.0, 0.0, 1.0)
		var e := 1.0 + 2.2 * pow(k - 1.0, 3.0) + 1.2 * pow(k - 1.0, 2.0)    # ease-out-back: biroz o'tib qaytadi
		banner.offset_top = lerpf(-130.0, 22.0, e)
		banner.offset_bottom = banner.offset_top + 96.0
		banner.modulate.a = k
		if _ban_t <= 0.0:
			banner.visible = false
	elif not _queue.is_empty() and main.state.sim:
		var m: Array = _queue.pop_front()
		_ban_from.text = String(m[0])
		_ban_text.text = String(m[1]).left(140)
		banner.visible = true
		_ban_t = 4.0
		main.radio.ping()
	elif not _queue.is_empty():
		_queue.clear()
	# qo'ng'iroq
	if not _call.is_empty():
		_call_t -= delta
		_call_l.text = _call_text()
		call_box.scale = Vector2.ONE * (1.0 + 0.015 * sin(_call_t * 12.0))
		call_box.pivot_offset = call_box.size / 2.0
		if _call_t <= 0.0:
			var who: String = _call["from"]
			_decline()
			main.state.message(who, "Javob berilmagan qo'ng'iroq")
	else:
		_next_call -= delta
		if _next_call <= 0.0:
			_next_call = CALL_GAP * randf_range(0.6, 1.4)
			_random_call()


## Qo'ng'iroq kapsulasidagi dumaloq belgi: yashil trubka (qabul) yoki qizil xoch (rad).
class _CallDot extends Control:
	var ok := true
	func _init(accept: bool) -> void:
		ok = accept
		custom_minimum_size = Vector2(40, 40)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var c := Glass.MONEY if ok else Glass.DANGER
		var o := size / 2.0
		draw_circle(o, 19.0, Color(c, 0.22))
		draw_arc(o, 19.0, 0.0, TAU, 48, Color(c, 0.8), 1.2, true)
		Glass.LineIcons.draw(self, "phone" if ok else "close", o, 18.0, Color.WHITE, 1.6)


## Foto rejimdagi to'rt burchak belgisi (kamera ramkasi kabi ingichka oq chiziqlar).
class _Corners extends Control:
	func _init() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var m := 48.0
		var l := 40.0
		var c := Color(1, 1, 1, 0.7)
		var w := size.x
		var h := size.y
		for p in [[Vector2(m, m), 1, 1], [Vector2(w - m, m), -1, 1], [Vector2(m, h - m), 1, -1], [Vector2(w - m, h - m), -1, -1]]:
			var o: Vector2 = p[0]
			draw_line(o, o + Vector2(l * float(p[1]), 0), c, 1.5, true)
			draw_line(o, o + Vector2(0, l * float(p[2])), c, 1.5, true)
		draw_arc(size / 2.0, 14.0, 0.0, TAU, 40, Color(1, 1, 1, 0.35), 1.0, true)
