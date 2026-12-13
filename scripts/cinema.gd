extends CanvasLayer
## Kino rejimi: bosh menyu orqasidagi jonli shahar kadrlar, o'yin boshidagi kinematik intro,
## letterbox (qora chiziqlar), sarlavha kartalari va subtitrlar.

const UI = preload("res://scripts/ui_kit.gd")
const Humanoid = preload("res://scripts/humanoid.gd")
const CarFactory = preload("res://scripts/car_factory.gd")

var main
var bars: Array[ColorRect] = []
var fade: ColorRect
var card: Control
var sub: Label
var _shots: Array = []      # {from, to, look_from, look_to, dur}
var _i := 0
var _t := 0.0
var active := false
var menu_mode := false
var intro := false
var _on_done: Callable
var _started := -1
var _actors: Array[Node3D] = []
var _hint: Label

## Menyu kadrlari hozirgi xaritaga moslab (har kadr qaragan joyi bo'yicha suriladi).
func menu_shots() -> Array:
	var out := []
	for sh in MENU_SHOTS:
		var off: Vector3 = main.real_xy3(sh[2]) - (sh[2] as Vector3)
		out.append([sh[0] + off, sh[1] + off, sh[2] + off, sh[3] + off, sh[4]])
	return out

## Bosh menyu orqa foni: Chilonzor, xiyobon, TV minorasi, Chorsu ustidan sekin kadrlar.
const MENU_SHOTS := [
	[Vector3(-11, 2.2, -260), Vector3(-11, 2.6, -170), Vector3(-6, 3, -150), Vector3(-6, 4, -60), 14.0],
	[Vector3(200, 55, -300), Vector3(290, 50, -310), Vector3(280, 6, -430), Vector3(350, 6, -440), 14.0],
	[Vector3(40, 18, 250), Vector3(75, 22, 290), Vector3(120, 120, 380), Vector3(120, 140, 380), 13.0],
	[Vector3(290, 14, 300), Vector3(300, 30, 320), Vector3(360, 6, 360), Vector3(360, 10, 360), 13.0],
	[Vector3(-60, 6, -40), Vector3(-20, 10, -60), Vector3(0, 6, 0), Vector3(0, 8, 0), 13.0],
]

func setup(m) -> void:
	main = m
	layer = 4
	for i in 2:
		var b := ColorRect.new()
		b.color = Color.BLACK
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if i == 0:
			UI.anchor(b, 0, 0, 1, 0, 0, -120, 0, 0)
		else:
			UI.anchor(b, 0, 1, 1, 1, 0, 0, 0, 120)
		add_child(b)
		bars.append(b)
	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fade)
	sub = UI.lbl("", 26, Color(1, 1, 1))
	sub.add_theme_font_override("font", UI.body_font(700))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI.anchor(sub, 0.15, 1, 0.85, 1, 0, -200, 0, -130)
	sub.modulate.a = 0.0
	add_child(sub)
	_hint = UI.lbl("Enter / Esc: o'tkazib yuborish", 15, Color(1, 1, 1, 0.55), false)
	_hint.add_theme_font_override("font", UI.body_font(600))
	UI.anchor(_hint, 1, 1, 1, 1, -330, -60, -30, -30)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.visible = false
	add_child(_hint)

# ---------- letterbox ----------

func letterbox(on: bool, t := 0.8) -> void:
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(bars[0], "offset_bottom", 96.0 if on else 0.0, t)
	tw.tween_property(bars[0], "offset_top", 0.0 if on else -120.0, t)
	tw.tween_property(bars[1], "offset_top", -96.0 if on else 0.0, t)
	tw.tween_property(bars[1], "offset_bottom", 0.0 if on else 120.0, t)

func fade_to(a: float, t := 0.6) -> Tween:
	var tw := create_tween()
	tw.tween_property(fade, "color:a", a, t)
	return tw

func subtitle(who: String, text: String, dur := 3.2) -> void:
	sub.text = ("[%s] " % who if who != "" else "") + text
	var tw := create_tween()
	tw.tween_property(sub, "modulate:a", 1.0, 0.25)
	tw.tween_interval(dur)
	tw.tween_property(sub, "modulate:a", 0.0, 0.3)

## Katta sarlavha kartasi: ustida kichik yozuv, katta nom, ikat tasma. Sekin kattalashib, so'nadi.
func title_card(small: String, big: String, dur := 3.5, color := UI.GOLD) -> void:
	if card:
		card.queue_free()
	card = Control.new()
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 10)
	UI.anchor(vb, 0, 0.5, 1, 0.5, 0, -110, 0, 110)
	card.add_child(vb)
	var s := UI.lbl(small.to_upper(), 22, color)
	s.add_theme_font_override("font", UI.body_font(800))
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(s)
	var b := UI.title(big, 76, Color.WHITE)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_color_override("font_shadow_color", Color(color.r, color.g, color.b, 0.5))
	b.add_theme_constant_override("shadow_offset_y", 5)
	vb.add_child(b)
	var strip := UI.ikat_strip(10)
	strip.custom_minimum_size.x = 420
	strip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(strip)
	card.modulate.a = 0.0
	card.pivot_offset = Vector2(get_viewport().get_visible_rect().size / 2.0)
	card.scale = Vector2(1.08, 1.08)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(card, "modulate:a", 1.0, 0.5)
	tw.tween_property(card, "scale", Vector2.ONE, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_property(card, "modulate:a", 0.0, 0.5)

## Missiya tugaganda: "MISSIYA BAJARILDI", nomi, pul hisoblagichi va obro'.
func reward_card(mission: String, money: int, rep: int) -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var shade := ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, 0.35)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.anchor(shade, 0, 0.5, 1, 0.5, 0, -150, 0, 150)
	root.add_child(shade)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 8)
	UI.anchor(vb, 0, 0.5, 1, 0.5, 0, -140, 0, 140)
	root.add_child(vb)
	var big := UI.title("MISSIYA BAJARILDI", 64, UI.GOLD)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	big.add_theme_constant_override("shadow_offset_y", 4)
	vb.add_child(big)
	var nm := UI.lbl(mission.to_upper(), 22, Color.WHITE)
	nm.add_theme_font_override("font", UI.body_font(800))
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(nm)
	var strip := UI.ikat_strip(8)
	strip.custom_minimum_size.x = 360
	strip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(strip)
	var ml := UI.title("", 40, UI.NEON if money >= 0 else UI.ANOR)
	ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(ml)
	if rep != 0:
		var rl := UI.lbl(("Obro' +%d" if rep > 0 else "Obro' %d") % rep, 20, UI.CYAN if rep > 0 else UI.ANOR)
		rl.add_theme_font_override("font", UI.body_font(700))
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(rl)
	var upd := func(v: float):
		ml.text = ("+ " if money >= 0 else "− ") + UI.fmt(absi(int(v))) + " so'm"
	upd.call(0.0)
	root.modulate.a = 0.0
	big.pivot_offset = Vector2(400, 40)
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 1.0, 0.3)
	tw.tween_method(upd, 0.0, float(money), 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.4)
	tw.tween_property(root, "modulate:a", 0.0, 0.5)
	tw.tween_callback(root.queue_free)

# ---------- kadrlar ----------

func play_shots(shots: Array, loop: bool, done := Callable()) -> void:
	_shots = shots
	_i = 0
	_t = 0.0
	active = true
	menu_mode = loop
	_on_done = done
	_started = -1
	main.free_cam = true

func stop() -> void:
	active = false
	intro = false
	_hint.visible = false
	main.free_cam = false
	_clear_actors()

# ---------- o'yin boshidagi intro ----------

const ST0 := Vector3(-130, 0, -395)    # Shimoliy vokzal (eski xaritada)
var ST := ST0                           # haqiqiy xaritada vokzalning haqiqiy joyi

## Eski vokzal atrofidagi nuqtani hozirgi vokzalga nisbatan joylaydi.
func _st(v: Vector3) -> Vector3:
	return ST + (v - ST0)

## Yangi o'yin boshida: poyezd keladi, qahramon vokzaldan chiqadi, Jasur kutib oladi, shahar ko'rinishi.
## Tugagach `done` chaqiriladi. Enter yoki Esc bilan o'tkazib yuborish mumkin.
func play_intro(done: Callable) -> void:
	ST = main.real_xy3(ST0)
	intro = true
	_hint.visible = true
	letterbox(true, 0.01)
	fade.color.a = 1.0
	fade_to(0.0, 1.4)
	main.radio.menu_music(true)
	var lk: Dictionary = main.state.look
	var hero: Node3D = Humanoid.build(lk.get("shirt", Color(0.85, 0.85, 0.82)), lk.get("pants", Color(0.18, 0.22, 0.35)),
		Color(0.8, 0.6, 0.46), Color(0.06, 0.045, 0.04), {"hair_len": 0.5, "beard": 0.2, "long_sleeve": true})
	var jasur: Node3D = Humanoid.build(Color(0.12, 0.42, 0.5), Color(0.1, 0.1, 0.12), Color(0.76, 0.56, 0.42),
		Color(0.05, 0.04, 0.03), {"hair_len": 0.35, "beard": 0.6, "pattern": 1})
	# sumka o'ng qo'lda: qo'l suyagiga bog'langan, osilib turadi (havoda suzmaydi)
	var bag := Node3D.new()
	var bb := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.14, 0.3, 0.42)
	bb.mesh = bm
	bb.position = Vector3(0, -0.2, 0)
	bb.material_override = CarFactory.mat(Color(0.35, 0.22, 0.12), 0.7)
	bag.add_child(bb)
	var hd := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.03, 0.05, 0.14)
	hd.mesh = hm
	hd.position = Vector3(0, -0.03, 0)
	hd.material_override = CarFactory.mat(Color(0.1, 0.07, 0.05), 0.6)
	bag.add_child(hd)
	var att := BoneAttachment3D.new()
	att.bone_name = "hand_r"
	(hero.get_node("Armature/Skeleton3D") as Skeleton3D).add_child(att)
	bag.top_level = true
	att.add_child(bag)
	_bag = bag
	_bag_hand = att
	for a in [hero, jasur]:
		main.add_child(a)
		_actors.append(a)
	hero.position = ST + Vector3(0, 0, 9.6)
	hero.rotation.y = 0.0
	jasur.position = ST + Vector3(1.2, 0, 26.0)
	jasur.rotation.y = PI
	Humanoid.play(jasur, "Idle")
	Humanoid.play(hero, "Idle")
	_hero = hero
	_jasur = jasur
	var shots := [
		# 1. Tong: poyezd kirib keladi
		[_st(Vector3(-160, 2.6, -446.5)), _st(Vector3(-152, 2.8, -446.0)), _st(Vector3(-60, 2.2, -452)), _st(Vector3(-90, 2.2, -452)), 7.0, _beat1],
		# 2. Vokzal tepasidan shahar tomonga
		[_st(Vector3(-200, 45, -430)), _st(Vector3(-175, 52, -380)), _st(Vector3(-120, 4, -370)), _st(Vector3(-60, 0, -260)), 6.5, _beat2],
		# 3. Qahramon vokzaldan chiqadi
		[ST + Vector3(-9, 1.6, 40), ST + Vector3(-7, 1.6, 36), ST + Vector3(0, 6.0, 9), ST + Vector3(0.2, 3.0, 18), 6.5, _beat3],
		# 4. Jasur kutib oladi
		[ST + Vector3(-1.4, 1.65, 21.4), ST + Vector3(-1.1, 1.62, 21.9), ST + Vector3(1.2, 1.55, 26), ST + Vector3(1.2, 1.55, 26), 7.5, _beat4],
		# 5. Qahramonning javobi
		[ST + Vector3(2.6, 1.62, 28.6), ST + Vector3(2.4, 1.6, 28.0), ST + Vector3(0.1, 1.5, 23.6), ST + Vector3(0.1, 1.5, 23.6), 4.5, _beat5],
		# 6. Shahar panoramasi va o'yin nomi
		[ST + Vector3(4, 2.5, 30), ST + Vector3(30, 70, 70), ST + Vector3(0, 1.5, 24), main.real_xy3(Vector3(60, 10, -200)), 8.0, _beat6],
	]
	_skip_cb = done
	play_shots(shots, false, func(): _end_intro(done))

var _hero: Node3D
var _jasur: Node3D

func _later(t: float, f: Callable) -> void:
	get_tree().create_timer(t).timeout.connect(func():
		if intro:
			f.call())

func _beat1() -> void:
	main.places._train_t = 4.0
	title_card("Ertalab, 07:40", "TOSHKENT", 4.5)

func _beat2() -> void:
	subtitle("", "Farg'onadan tezyurar poyezd \"Burgut\" yetib keldi.", 4.0)

func _beat3() -> void:
	Humanoid.play(_hero, "Walk")
	var tw := create_tween()
	tw.tween_property(_hero, "position", ST + Vector3(0.3, 0, 23.6), 6.3)
	tw.tween_callback(Humanoid.play.bind(_hero, "Idle"))
	title_card("Farg'onalik yigit", "YANGI HAYOT", 3.6, UI.NEON)

func _beat4() -> void:
	_hero.position = ST + Vector3(0.3, 0, 23.6)
	Humanoid.play(_hero, "Idle")
	Humanoid.play(_jasur, "Idle_Talking")
	subtitle("Jasur", "Keldingmi, do'stim! Farg'onadan yo'l qanday bo'ldi?", 3.2)
	_later(3.9, subtitle.bind("Jasur", "Toshkentga xush kelibsiz! Mashina tayyor, uyda kutaman.", 3.0))

func _beat5() -> void:
	Humanoid.play(_jasur, "Idle")
	Humanoid.play(_hero, "Idle_Talking")
	subtitle("Siz", "Yo'l uzoq bo'ldi... Lekin bu shahar zo'r ekan!", 3.4)

func _beat6() -> void:
	Humanoid.play(_hero, "Walk")
	Humanoid.play(_jasur, "Walk")
	_hero.rotation.y = 0.27
	_jasur.rotation.y = 0.27
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_hero, "position", ST + Vector3(6, 0, 45), 8.0)
	tw.tween_property(_jasur, "position", ST + Vector3(7.2, 0, 45.5), 8.0)
	_later(2.0, title_card.bind("— Toshkent, O'zbekiston —", "TOSHKENT SIMULATOR", 4.8, UI.GOLD))

func _end_intro(done: Callable) -> void:
	if not intro:
		return
	intro = false
	_hint.visible = false
	active = false
	var tw := fade_to(1.0, 0.5)
	tw.tween_callback(func():
		_clear_actors()
		if card:
			card.queue_free()
			card = null
		sub.modulate.a = 0.0
		main.free_cam = false
		main.radio.menu_music(false)
		letterbox(false, 0.6)
		if done.is_valid():
			done.call()
		fade_to(0.0, 0.8))

## Introni yoki suhbat sahnasini o'tkazib yuborish (Enter: keyingi gap, Esc: hammasi).
func skip() -> void:
	if intro:
		_end_intro(_skip_cb)
	elif talking:
		_end_talk()

func busy() -> bool:
	return intro or talking

# ---------- missiya suhbat sahnalari ----------
# O'yinchi missiya beruvchiga yaqinlashib E bosganda: letterbox, ikki kishi yuzma-yuz,
# har bir gapda kamera gapiruvchiga (tinglovchining yelkasi ortidan), subtitrlar,
# oxirida kamera o'yinga qaytadi va boshqaruv o'yinchiga o'tadi.

var talking := false
var _talk_done: Callable
var _talk_lines: Array = []
var _t_actors := {}          # "giver" / "Siz" -> Node3D

func talk_scene(giver_pos: Vector3, who: String, lines: Array, done: Callable) -> void:
	if lines.is_empty():
		done.call()
		return
	talking = true
	_talk_done = done
	_talk_lines = lines
	_hint.text = "Enter: keyingi  ·  Esc: o'tkazib yuborish"
	_hint.visible = true
	letterbox(true, 0.35)
	main.hud.visible = false
	var pp: Vector3 = main.player_pos()
	var dir := Vector3(pp.x - giver_pos.x, 0, pp.z - giver_pos.z)
	if dir.length() < 0.3:
		dir = Vector3(0, 0, 1)
	dir = dir.normalized()
	var g: Node3D = main.story.make_person(who)
	var me: Node3D = main.story.make_person("Siz")
	main.add_child(g)
	main.add_child(me)
	_actors.append(g)
	_actors.append(me)
	g.position = Vector3(giver_pos.x, 0, giver_pos.z)
	me.position = g.position + dir * 1.6
	g.rotation.y = atan2(dir.x, dir.z)
	me.rotation.y = atan2(-dir.x, -dir.z)
	Humanoid.play(g, "Idle")
	Humanoid.play(me, "Idle")
	_t_actors = {"giver": g, "me": me}
	main.story.hide_giver = true
	if main.mode == "foot":
		main.foot.visible = false
	var side := dir.cross(Vector3.UP).normalized()
	var mid := (g.position + me.position) / 2.0
	var shots := []
	# ochilish: ikkalasi yon tomondan
	var wide := mid + side * 3.6 + Vector3.UP * 1.7
	shots.append([wide, wide + dir * 0.4 - side * 0.2, mid + Vector3.UP * 1.35, mid + Vector3.UP * 1.4, 2.0, _talk_beat.bind(-1)])
	for i in lines.size():
		var spk: String = lines[i][0]
		var me_talks := spk == "Siz"
		var sp: Node3D = me if me_talks else g
		var ls: Node3D = g if me_talks else me
		var to_sp := (sp.position - ls.position).normalized()
		var sd := to_sp.cross(Vector3.UP).normalized() * (0.72 if i % 2 == 0 else -0.72)
		var from := ls.position - to_sp * 1.15 + sd + Vector3.UP * 1.66
		var head := sp.position + Vector3.UP * 1.5 + sd * 0.35
		var dur := clampf(1.4 + String(lines[i][1]).length() * 0.055, 2.4, 7.0)
		shots.append([from, from + to_sp * 0.18, head, head + Vector3.UP * 0.02, dur, _talk_beat.bind(i)])
	play_shots(shots, false, _end_talk)

func _talk_beat(i: int) -> void:
	var g: Node3D = _t_actors["giver"]
	var me: Node3D = _t_actors["me"]
	if i < 0:
		return
	var spk: String = _talk_lines[i][0]
	var me_talks := spk == "Siz"
	Humanoid.play(me if me_talks else g, "Idle_Talking")
	Humanoid.play(g if me_talks else me, "Idle")
	sub.modulate.a = 0.0
	var dur: float = _shots[i + 1][4]
	subtitle(spk, String(_talk_lines[i][1]), dur - 0.55)

## Enter: keyingi gapga o'tish.
func next_line() -> void:
	if talking and active:
		_t = (_shots[_i][4] as float) - 0.01

func _end_talk() -> void:
	if not talking:
		return
	talking = false
	active = false
	_hint.visible = false
	_hint.text = "Enter / Esc: o'tkazib yuborish"
	var tw := fade_to(1.0, 0.25)
	tw.tween_callback(func():
		_clear_actors()
		sub.modulate.a = 0.0
		main.story.hide_giver = false
		if main.mode == "foot":
			main.foot.visible = true
		main.free_cam = false
		main.hud.visible = true
		main._snap_camera()
		letterbox(false, 0.4)
		fade_to(0.0, 0.35)
		if _talk_done.is_valid():
			_talk_done.call())

var _skip_cb: Callable

func _clear_actors() -> void:
	for a in _actors:
		if is_instance_valid(a):
			a.queue_free()
	_actors.clear()

var _bag: Node3D
var _bag_hand: Node3D
func _process(delta: float) -> void:
	if is_instance_valid(_bag) and is_instance_valid(_bag_hand) and is_instance_valid(_hero):
		_bag.global_position = _bag_hand.global_position + Vector3(0, -0.04, 0)
		_bag.global_rotation = Vector3(0, _hero.global_rotation.y, 0)
	if not active or _shots.is_empty():
		return
	var sh: Array = _shots[_i]
	var dur: float = sh[4]
	if _started != _i:
		_started = _i
		if sh.size() > 5 and (sh[5] as Callable).is_valid():
			(sh[5] as Callable).call()
	_t += delta
	var k := clampf(_t / dur, 0.0, 1.0)
	var e := k * k * (3.0 - 2.0 * k) * 0.35 + k * 0.65    # yumshoq boshlanish, bir tekis harakat
	var cam: Camera3D = main.cam
	cam.position = (sh[0] as Vector3).lerp(sh[1], e)
	cam.look_at((sh[2] as Vector3).lerp(sh[3], e), Vector3.UP)
	cam.fov = 55.0 if menu_mode else 48.0
	if menu_mode and _t > dur - 0.7 and fade.color.a < 0.01:
		fade_to(1.0, 0.6)
	if _t >= dur:
		_t = 0.0
		_i += 1
		if _i >= _shots.size():
			if menu_mode:
				_i = 0
			else:
				active = false
				if _on_done.is_valid():
					_on_done.call()
				return
		if menu_mode:
			fade_to(0.0, 0.8)
