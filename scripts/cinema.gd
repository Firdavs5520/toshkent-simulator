extends CanvasLayer
const SpikeLog = preload("res://scripts/spike_log.gd")
## Kino rejimi: bosh menyu orqasidagi jonli shahar kadrlar, o'yin boshidagi kinematik intro,
## letterbox (qora chiziqlar), sarlavha kartalari va subtitrlar.

const UI = preload("res://scripts/ui_kit.gd")
const Glass = preload("res://scripts/glass.gd")
const LineIcons = preload("res://scripts/line_icons.gd")
const Lang = preload("res://scripts/lang.gd")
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
## Haqiqiy xaritada menyu foni: mashhur joylar atrofida sekin aylanib uchish (yuklanish rasmlari bilan bir xil burchaklar).
const MENU_SPOTS := [["kaldosh", Vector3(38, 12, 30), 9.0], ["hazrati imom", Vector3(-40, 14, 36), 8.0], ["taxtapul", Vector3(24, 7, 22), 5.0],
	["xalqlar do'stligi", Vector3(-130, 45, 120), 10.0]]

## Menyu orqasida uchiladigan o'zimiz modellagan mashhur joylar (tartib bo'yicha).
const MENU_LM := ["hazrati_imom", "kokaldosh", "sohil", "minor", "juma"]

func menu_shots() -> Array:
	var out := _menu_lm_shots()
	if out.size() >= 2:
		return out
	out = []
	if bool(main.get("real_map")) and main.city != null and main.city.get("labels") != null:
		for sp in MENU_SPOTS:
			for l in main.city.labels:
				if String(l[0]).to_lower().contains(String(sp[0])):
					var c := Vector3(l[1].x, float(sp[2]), l[1].y)
					var o: Vector3 = (sp[1] as Vector3) * 1.45   # menyu chapda: binoni uzoqroqdan, kengroq ko'rsatamiz
					var o2 := o.rotated(Vector3.UP, 0.35) * 0.92
					out.append([c + o, c + o2, c, c + Vector3(0, 1.0, 0), 14.0])
					break
		if out.size() >= 2:
			return out
	for sh in MENU_SHOTS:
		var off: Vector3 = main.real_xy3(sh[2]) - (sh[2] as Vector3)
		out.append([sh[0] + off, sh[1] + off, sh[2] + off, sh[3] + off, sh[4]])
	return out

## Mashhur joy o'ng uchdan birida, chapdagi menyu ustunidan uzoqda: uch-chorak burchak, sekin yon parvoz,
## kamera yer relyefidan balandda (avval tekis y bilan yer ichiga tushib qolishi mumkin edi).
func _menu_lm_shots() -> Array:
	var out := []
	var lm = main.city.get("landmarks") if main.city != null else null
	if lm == null:
		return out
	var doc = main.city.get("doc")
	for key in MENU_LM:
		if not lm.obbs.has(key):
			continue
		var o: Array = lm.obbs[key]
		var R: float = maxf(float(o[3]), float(o[4])) * 0.5
		var C := Vector3(float(o[0]), 0.0, float(o[1]))
		C.y = Terrain.h(C.x, C.z)
		var dist := R * 2.4 + 45.0
		var f: Vector2 = o[5] if o.size() > 5 else Vector2(cos(float(o[2])), sin(float(o[2])))
		var near := _near_blds(doc, Vector2(C.x, C.z), dist + 60.0, R * 1.15)
		var aim := C + Vector3(0, R * 0.22, 0)
		# 12 burchakdan atrofdagi binolar eng kam to'sadiganini tanlaymiz (old tomon va uch-chorak afzal)
		var best_d := Vector3.ZERO
		var best_n := 1 << 30
		for i in 12:
			var yaw := 0.55 + float((i + 1) / 2) * (0.5236 if i % 2 == 1 else -0.5236)
			var d := Vector3(f.x, 0.0, f.y).normalized().rotated(Vector3.UP, yaw)
			var p := C + d * dist
			p.y = maxf(C.y, Terrain.h(p.x, p.z)) + R * 0.75 + 8.0
			var n := _blocked(near, p, aim, C.y)
			if n < best_n:
				best_n = n
				best_d = d
		var p0 := C + best_d.rotated(Vector3.UP, -0.18) * dist
		var p1 := C + best_d.rotated(Vector3.UP, 0.18) * dist * 0.92
		p0.y = maxf(C.y, Terrain.h(p0.x, p0.z)) + R * 0.75 + 8.0
		p1.y = maxf(C.y, Terrain.h(p1.x, p1.z)) + R * 0.7 + 8.0
		var right0 := (aim - p0).normalized().cross(Vector3.UP).normalized()
		var right1 := (aim - p1).normalized().cross(Vector3.UP).normalized()
		out.append([p0, p1, aim - right0 * R * 0.85, aim - right1 * R * 0.85, 16.0])
	return out

## Markazdan r ichidagi binolar [x, z, burchak, yarim_L, yarim_W, balandlik] (mashhur joyning o'zi tashqari).
static func _near_blds(doc, c: Vector2, r: float, skip_r: float) -> Array:
	var out := []
	if not doc is Dictionary or not doc.has("buildings"):
		return out
	for b in doc["buildings"]:
		var o: Array = b[6]
		var q := Vector2(float(o[0]), float(o[1]))
		var dd := q.distance_to(c)
		if dd < r and dd > skip_r:
			out.append([q.x, q.y, float(o[2]), float(o[3]) * 0.5, float(o[4]) * 0.5, maxf(maxf(float(b[2]), float(b[3]) * 3.0), 3.0)])
	return out

## Kameradan nishongacha bo'lgan nurdagi 24 nuqtadan nechtasi bino ichiga tushadi.
static func _blocked(near: Array, p: Vector3, aim: Vector3, gy: float) -> int:
	var n := 0
	for k in range(1, 24):
		var q := p.lerp(aim, float(k) / 24.0)
		for b in near:
			if q.y - gy > float(b[5]) + 1.0:
				continue
			var lq := Vector2(q.x - float(b[0]), q.z - float(b[1])).rotated(-float(b[2]))
			if absf(lq.x) < float(b[3]) and absf(lq.y) < float(b[4]):
				n += 1
				break
	return n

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
	small = Lang.g(small)
	big = Lang.g(big)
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

## Missiya turi -> muhr belgisi va rangi (creative 3: rangli muhr).
static func mission_seal(m: Dictionary) -> Array:
	var af := String(m.get("after", ""))
	if m.get("car_gift", false) or af == "school":
		return ["car", Color(0.95, 0.77, 0.42), "Hayot"]
	if af == "dxm":
		return ["id", Color(0.62, 0.89, 1.0), "Hujjat"]
	if af == "sim":
		return ["phone", Color(0.62, 0.89, 1.0), "Hujjat"]
	if int(m.get("wanted", 0)) > 0:
		return ["police", Color(1.0, 0.45, 0.45), "Xavf"]
	if int(m.get("pay", 0)) > 0:
		return ["taxi", Color(0.95, 0.77, 0.42), "Ish"]
	return ["flag", Color(0.62, 0.89, 1.0), "Hikoya"]

## Missiya manzili turidan siluet: davlat binosi, do'kon, avtomaktab, avtobozor yoki shahar osmoni.
static func place_kind(m: Dictionary) -> String:
	var af := String(m.get("after", ""))
	if af == "dxm":
		return "gov"
	if af == "sim":
		return "shop"
	if af == "school":
		return "school"
	if m.get("car_gift", false):
		return "bazaar"
	return "city"

class _PlaceSil extends Control:
	var kind := "city"
	var k := 0.0
	func _init(kd: String) -> void:
		kind = kd
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _ready() -> void:
		var tw := create_tween()
		tw.tween_property(self, "k", 1.0, 1.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	func _process(_d: float) -> void:
		if k < 1.0:
			queue_redraw()
	func _ln(pts: Array) -> void:
		# chiziqlar chapdan o'ngga asta chiziladi
		var col := Color(1, 1, 1, 0.13)
		var lim := k * size.x
		var arr := PackedVector2Array()
		for p in pts:
			var v := Vector2(p[0], p[1])
			if v.x > lim:
				break
			arr.append(v)
		if arr.size() >= 2:
			draw_polyline(arr, col, 1.4, true)
	func _draw() -> void:
		var W := size.x
		var g := size.y - 4.0
		_ln([[0, g], [W, g]])
		match kind:
			"gov":
				var x0 := W * 0.3
				var x1 := W * 0.7
				_ln([[x0, g], [x0, g - 120], [x1, g - 120], [x1, g]])
				_ln([[x0 - 14, g - 120], [W * 0.5, g - 176], [x1 + 14, g - 120], [x0 - 14, g - 120]])
				for i in 7:
					var cx := lerpf(x0 + 24, x1 - 24, i / 6.0)
					_ln([[cx, g], [cx, g - 112]])
				_ln([[W * 0.5, g - 176], [W * 0.5, g - 226], [W * 0.5 + 34, g - 216], [W * 0.5, g - 206]])
			"shop":
				_ln([[W * 0.32, g], [W * 0.32, g - 120], [W * 0.68, g - 120], [W * 0.68, g]])
				var aw := []
				for i in 9:
					aw.append([lerpf(W * 0.3, W * 0.7, i / 8.0), g - 96 + (14 if i % 2 == 1 else 0)])
				_ln(aw)
				_ln([[W * 0.38, g], [W * 0.38, g - 70], [W * 0.62, g - 70], [W * 0.62, g]])
				_ln([[W * 0.42, g - 120], [W * 0.42, g - 146], [W * 0.58, g - 146], [W * 0.58, g - 120]])
			"school":
				_ln([[W * 0.26, g], [W * 0.26, g - 100], [W * 0.74, g - 100], [W * 0.74, g]])
				for r in 2:
					for i in 6:
						var wx := lerpf(W * 0.3, W * 0.66, i / 5.0)
						var wy := g - 86 + r * 42
						_ln([[wx, wy], [wx + 22, wy], [wx + 22, wy + 24], [wx, wy + 24], [wx, wy]])
				_ln([[W * 0.44, g - 100], [W * 0.44, g - 132], [W * 0.56, g - 132], [W * 0.56, g - 100]])
				_ln([[W * 0.8, g], [W * 0.8, g - 70], [W * 0.84, g - 76], [W * 0.84, g - 64], [W * 0.8, g - 58]])
			"bazaar":
				for t in 4:
					var cx := W * (0.24 + t * 0.17)
					_ln([[cx - 60, g - 56], [cx, g - 96], [cx + 60, g - 56]])
					_ln([[cx - 56, g - 56], [cx - 56, g], [cx + 56, g], [cx + 56, g - 56]])
				var cy := g - 6
				_ln([[W * 0.4, cy], [W * 0.41, cy - 20], [W * 0.45, cy - 34], [W * 0.53, cy - 34], [W * 0.57, cy - 20], [W * 0.6, cy - 18], [W * 0.6, cy]])
			_:
				# Toshkent osmoni: panel uylar, gumbaz, TV minorasi
				_ln([[W * 0.1, g], [W * 0.1, g - 70], [W * 0.2, g - 70], [W * 0.2, g]])
				_ln([[W * 0.22, g], [W * 0.22, g - 96], [W * 0.3, g - 96], [W * 0.3, g]])
				var dm := []
				for i in 13:
					var a := PI + PI * i / 12.0
					dm.append([W * 0.46 + cos(a) * 60.0, g - 70 + sin(a) * 60.0])
				_ln([[W * 0.4, g], [W * 0.4, g - 70]] + dm + [[W * 0.52, g - 70], [W * 0.52, g]])
				_ln([[W * 0.46, g - 130], [W * 0.46, g - 150]])
				_ln([[W * 0.6, g], [W * 0.6, g - 60], [W * 0.7, g - 60], [W * 0.7, g]])
				_ln([[W * 0.8, g], [W * 0.815, g - 150], [W * 0.815, g - 200], [W * 0.825, g - 236], [W * 0.835, g - 200], [W * 0.835, g - 150], [W * 0.85, g]])
				_ln([[W * 0.8, g - 170], [W * 0.85, g - 170]])

## Missiya boshlanishi: kino sarlavhasi (maket 10). Kino chiziqlari, rangli muhr, keng harfli nom,
## manzil, metro-uslub qadamlar va mukofot shishasi. Keyin hammasi yumshoq so'nadi.
func mission_card(num: int, m: Dictionary, steps: Array, money: int, dur := 4.2) -> void:
	if card:
		card.queue_free()
	card = Control.new()
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	var sh := Glass.shade(Vector2(0, 1), 0.0, 0.0, 0.5)
	sh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sh.modulate = Color(1, 1, 1, 0.0)
	card.add_child(sh)
	# kino chiziqlari
	var bars: Array[ColorRect] = []
	for top in [true, false]:
		var b := ColorRect.new()
		b.color = Color(0.02, 0.03, 0.04)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if top:
			UI.anchor(b, 0, 0, 1, 0, 0, 0, 0, 110)
		else:
			UI.anchor(b, 0, 1, 1, 1, 0, -110, 0, 0)
		card.add_child(b)
		bars.append(b)
	var stg := Glass.Stage.new()
	card.add_child(stg)
	# joy silueti (kreativ 2): manzil turining ingichka chiziqli rasmi sarlavha orqasida chiziladi
	var sil := _PlaceSil.new(place_kind(m))
	Glass.place(sil, 960 - 520, 96, 1040, 240)
	stg.add_child(sil)
	var seal := mission_seal(m)
	var sc: Color = seal[1]
	var ring := _SealRing.new(seal[0], sc)
	Glass.place(ring, 960 - 32, 210, 64, 64)
	stg.add_child(ring)
	var cap := Glass.cap("%s %d  ·  %s" % [Lang.t("Missiya"), num, Lang.t(seal[2])], 13, sc)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Glass.place(cap, 0, 288, 1920, 20)
	stg.add_child(cap)
	var title := Glass.spaced(String(m["t"]), 54, 300, 0.2)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.clip_text = true
	Glass.place(title, 120, 312, 1680, 80)
	stg.add_child(title)
	var ul := ColorRect.new()
	ul.color = Glass.ICE
	Glass.place(ul, 960 - 36, 404, 72, 2)
	stg.add_child(ul)
	var sub := Glass.lbl(String(m.get("giver", "")) + ("  ·  " + Lang.t(String(steps[0])) if steps.size() > 0 else ""), 18, 400, Glass.SUB)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Glass.place(sub, 0, 428, 1920, 26)
	stg.add_child(sub)
	if steps.size() >= 2:
		var stp := Glass.Steps.new(steps, 0)
		var w := minf(160.0 * steps.size(), 1100.0)
		Glass.place(stp, 960 - w / 2.0, 590, w, 40)
		stg.add_child(stp)
	if money != 0 or int(m.get("rep", 0)) != 0:
		var pane := Glass.Pane.new(Vector2(34, 18), Glass.GLASS, 22.0, 16.0, sc)
		var col := Glass.col(10)
		var c2 := Glass.cap(Lang.t("Mukofot"))
		c2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(c2)
		var rw := Glass.row(44)
		rw.alignment = BoxContainer.ALIGNMENT_CENTER
		if money != 0:
			rw.add_child(_rew("coin", ("+" if money > 0 else "−") + UI.fmt(absi(money)), "so'm", Glass.MONEY if money > 0 else Glass.DANGER))
		if int(m.get("rep", 0)) != 0:
			rw.add_child(_rew("star", "%+d" % int(m["rep"]), Lang.t("obro'"), Color.WHITE))
		if m.get("car_gift", false):
			rw.add_child(_rew("car", "Kobra", Lang.t("o'z mashinangiz"), Color.WHITE))
		col.add_child(rw)
		pane.add_child(col)
		stg.add_child(pane)
		pane.resized.connect(func(): pane.position = Vector2(960 - pane.size.x / 2.0, 716))
		pane.position = Vector2(760, 716)
	var hb := Glass.hints([["Enter", Lang.t("Boshlash")]])
	Glass.place(hb, 1920 - 260, 1080 - 150)
	stg.add_child(hb)
	# harakat: chiziqlar kirib keladi, matn yengil ko'tariladi, oxirida hammasi so'nadi
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(sh, "modulate:a", 1.0, 0.4)
	for b in bars:
		var y0 := b.position.y
		b.position.y += (-110.0 if b.anchor_top < 0.5 else 110.0)
		tw.tween_property(b, "position:y", y0, 0.5)
	var k := 0
	for n in stg.get_children():
		var ci := n as CanvasItem
		ci.modulate.a = 0.0
		tw.tween_property(ci, "modulate:a", 1.0, 0.35).set_delay(0.25 + k * 0.07)
		k += 1
	var c0 := card
	var hud_was: bool = main.hud.visible
	main.hud.visible = false   # kino sarlavhasida HUD yashirinadi (36-maslahat)
	var tw2 := create_tween()
	tw2.tween_interval(dur)
	tw2.tween_property(c0, "modulate:a", 0.0, 0.6)
	var wr: WeakRef = weakref(c0)
	tw2.tween_callback(func():
		if hud_was and not intro:
			main.hud.visible = true
		var o = wr.get_ref()
		if o:
			o.queue_free())

func _rew(kind: String, val: String, note: String, col: Color) -> VBoxContainer:
	var v := Glass.col(4)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var ic := Glass.Ico.new(kind, 22.0, col)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var a := Glass.lbl(val, 22, 600, col)
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(a)
	var b := Glass.lbl(note, 12, 500, Glass.SUB)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(b)
	v.custom_minimum_size.x = 110
	return v

## Missiya bahosi: 3 ta yulduz, olinganlari birin-ketin yonadi (73).
class _Stars extends Control:
	var n := 3
	var t := 0.0
	func _init(k: int) -> void:
		n = k
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(dt: float) -> void:
		t += dt
		if t < 3.0:
			queue_redraw()
	func _draw() -> void:
		var gold := Color(1.0, 0.82, 0.38)
		for i in 3:
			var c := Vector2(size.x / 2.0 + (i - 1) * 56.0, size.y / 2.0)
			var on := i < n and t > 0.5 + i * 0.35
			var k := clampf((t - 0.5 - i * 0.35) / 0.25, 0.0, 1.0) if i < n else 0.0
			var r := 22.0 * (1.0 + 0.25 * sin(k * PI))
			if on:
				draw_circle(c, r + 4.0, Color(gold, 0.14))
			LineIcons.draw(self, "star", c, r, gold if on else Color(1, 1, 1, 0.25), 2.4)

## Rangli muhr: ingichka halqa, ichida belgi, sekin porlaydi.
class _SealRing extends Control:
	var kind := "flag"
	var col := Color.WHITE
	var t := 0.0
	func _init(k: String, c: Color) -> void:
		kind = k
		col = c
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(dt: float) -> void:
		t += dt
		queue_redraw()
	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) * 0.5 - 2.0
		var pulse := 0.5 + 0.5 * sin(t * 2.2)
		draw_circle(c, r + 6.0, Color(col, 0.06 + 0.06 * pulse))
		draw_circle(c, r, Color(0.05, 0.07, 0.1, 0.55))
		draw_arc(c, r, 0, TAU, 64, col, 1.6, true)
		LineIcons.draw(self, kind, c, r * 0.95, col, 1.7)

## Missiya tugaganda (glass): "BAJARILDI", nomi, mukofotlar birin-ketin markazda paydo bo'ladi,
## keyin mini-xarita tomonga uchib ketadi (41-maslahat), pul hisoblagichi aylanadi.
func reward_card(mission: String, money: int, rep: int, grade: Array = []) -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var sh := Glass.shade(Vector2(0, 1), 0.0, 0.0, 0.5)
	sh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(sh)
	var stg := Glass.Stage.new()
	root.add_child(stg)
	var ring := _SealRing.new("check", Glass.ICE)
	Glass.place(ring, 960 - 30, 300, 60, 60)
	stg.add_child(ring)
	var cap := Glass.cap(Lang.t("Missiya bajarildi"), 13, Glass.ICE)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Glass.place(cap, 0, 378, 1920, 20)
	stg.add_child(cap)
	var big := Glass.spaced(mission, 46, 300, 0.2)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.clip_text = true
	Glass.place(big, 120, 402, 1680, 70)
	stg.add_child(big)
	var ul := ColorRect.new()
	ul.color = Glass.ICE
	Glass.place(ul, 960 - 36, 484, 72, 2)
	stg.add_child(ul)
	var py := 520.0
	if grade.size() == 2:
		py = 610.0
		var stars := _Stars.new(int(grade[0]))
		Glass.place(stars, 960 - 100, 494, 200, 52)
		stg.add_child(stars)
		var wr := Glass.row(28)
		wr.alignment = BoxContainer.ALIGNMENT_CENTER
		for w in grade[1]:
			var hb := Glass.row(6)
			var good: bool = w[2]
			var c := Glass.ICE if good else Glass.SUB
			var ic := Glass.Ico.new(String(w[0]), 16.0, c)
			hb.add_child(ic)
			hb.add_child(Glass.lbl(String(w[1]), 14, 500, c))
			wr.add_child(hb)
		Glass.place(wr, 0, 552, 1920, 24)
		stg.add_child(wr)
	var items := []
	if money != 0:
		items.append(["coin", "", "so'm", Glass.MONEY if money >= 0 else Glass.DANGER, true])
	if rep != 0:
		items.append(["star", "%+d" % rep, Lang.t("obro'"), Color.WHITE, false])
	var pane: Control = null
	var ml: Label = null
	if not items.is_empty():
		pane = Glass.Pane.new(Vector2(34, 16), Glass.GLASS, 22.0, 16.0, Glass.ICE)
		var rw := Glass.row(44)
		rw.alignment = BoxContainer.ALIGNMENT_CENTER
		var k := 0
		for it in items:
			var v := _rew(it[0], it[1], it[2], it[3])
			if it[4]:
				ml = v.get_child(1)
			v.modulate.a = 0.0
			v.create_tween().tween_property(v, "modulate:a", 1.0, 0.3).set_delay(0.6 + k * 0.45)
			rw.add_child(v)
			k += 1
		pane.add_child(rw)
		stg.add_child(pane)
		pane.resized.connect(func(): pane.position = Vector2(960 - pane.size.x / 2.0, py))
		pane.position = Vector2(840, py)
	var upd := func(v: float):
		if ml:
			ml.text = ("+" if money >= 0 else "−") + UI.fmt(absi(int(v)))
	upd.call(0.0)
	root.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 1.0, 0.3)
	tw.tween_method(upd, 0.0, float(money), 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(1.6)
	if pane:
		# mukofot shishasi mini-xarita (chap past) tomonga uchib, kichrayib yo'qoladi
		tw.tween_callback(func(): pane.pivot_offset = pane.size / 2.0)
		tw.set_parallel(true)
		tw.tween_property(pane, "position", Vector2(170, 880), 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(pane, "scale", Vector2(0.2, 0.2), 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(pane, "modulate:a", 0.0, 0.55).set_ease(Tween.EASE_IN)
		tw.set_parallel(false)
	tw.tween_property(root, "modulate:a", 0.0, 0.45)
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
	var shx: bool = main.real_map and bool(main.city.get("shx_only"))
	if shx:
		# faqat Shayxontohur: avtobus uyga (Taxtapul) yaqin bekatda to'xtaydi; sahna ko'cha bo'ylab
		# sahna +z bo'ylab suriladi: yo'li shimol-janub bo'ylab ketgan eng yaqin bekat, odamlar trotuarda
		var sp: Vector2 = main.city.spawn
		var fp := sp
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for t in 80:
			var rs: Array = main.random_road_spot(rng, 350.0, "sidewalk", sp)
			if rs.is_empty() or absf((rs[1] as Vector2).y) < 0.93:
				continue
			fp = rs[0]
			break
		ST = Vector3(fp.x, 0, fp.y - 24.0)
	intro = true
	_hint.visible = true
	letterbox(true, 0.01)
	fade.color.a = 1.0
	fade_to(0.0, 1.4)
	main.radio.menu_music(true)
	var hero: Node3D = main.foot.clone_model()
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
	if shx:
		shots = shots.slice(2)
		shots[0][5] = _beat_shx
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
	subtitle("", "Qashqadaryodan kelgan avtobus Toshkentga yetib keldi.", 4.0)

func _beat3() -> void:
	Humanoid.play(_hero, "Walk")
	var tw := create_tween()
	tw.tween_property(_hero, "position", ST + Vector3(0.3, 0, 23.6), 6.3)
	tw.tween_callback(Humanoid.play.bind(_hero, "Idle"))
	title_card("Qashqadaryolik yigit", "YANGI HAYOT", 3.6, UI.NEON)

## Shayxontohur boshlanishi: Qashqadaryodan kelgan avtobus, sumka almashgan.
func _beat_shx() -> void:
	title_card("Ertalab, 07:40", "ESKI SHAHAR", 3.4)
	_later(3.6, subtitle.bind("", "Qashqadaryodan kelgan avtobus Shayxontohurda to'xtadi.", 3.0))
	Humanoid.play(_hero, "Walk")
	var tw := create_tween()
	tw.tween_property(_hero, "position", ST + Vector3(0.3, 0, 23.6), 6.3)
	tw.tween_callback(Humanoid.play.bind(_hero, "Idle"))

func _beat4() -> void:
	_hero.position = ST + Vector3(0.3, 0, 23.6)
	Humanoid.play(_hero, "Idle")
	Humanoid.play(_jasur, "Idle_Talking")
	subtitle("Jasur", "Keldingmi, do'stim! Qarshidan yo'l qanday bo'ldi?", 3.2)
	_later(3.9, subtitle.bind("Jasur", "Toshkentga xush kelibsan! Tog'amning hovlisi shu yaqinda, Taxtapulda.", 3.0))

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
	SpikeLog.begin("cinema:p")
	_sl_process(delta)
	SpikeLog.end()

func _sl_process(delta: float) -> void:
	if is_instance_valid(_bag) and is_instance_valid(_bag_hand) and is_instance_valid(_hero):
		_bag.global_position = _bag_hand.global_position + Vector3(0, -0.04, 0)
		_bag.global_rotation = Vector3(0, _hero.global_rotation.y, 0)
	if not active or _shots.is_empty():
		if _dof != null and main.cam != null and main.cam.attributes == _dof:
			main.cam.attributes = null      # o'yinda DOF yo'q: faqat kino kadrlarida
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
	var tf := 55.0 if menu_mode else 48.0
	# menyu (55) -> kirish (48): sekin o'tadi (uzluksiz Start); o'yindan kesilgan sahnalarda darhol
	cam.fov = tf if absf(cam.fov - tf) > 8.0 else move_toward(cam.fov, tf, delta * 4.0)
	_apply_dof(cam, cam.global_position.distance_to((sh[2] as Vector3).lerp(sh[3], e)))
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

## Kino kadrlarida maydon chuqurligi (vauv 11): qaralgan nuqta tiniq, uzoq fon va juda yaqin narsalar sal xira.
## Faqat yuqori/ultra sifatda (Forward+; Compatibility renderer DOF ni o'zi e'tiborsiz qoldiradi).
var _dof: CameraAttributesPractical = null
func _apply_dof(cam: Camera3D, focus: float) -> void:
	var q: int = int(main.settings.data.get("quality", 2)) if main.get("settings") != null else 2
	if q < 2:
		if cam.attributes == _dof and _dof != null:
			cam.attributes = null
		return
	if _dof == null:
		_dof = CameraAttributesPractical.new()
		_dof.dof_blur_far_enabled = true
		_dof.dof_blur_amount = 0.12
	focus = clampf(focus, 4.0, 900.0)
	_dof.dof_blur_far_distance = focus * 1.25 + 20.0
	_dof.dof_blur_far_transition = focus * 1.5 + 60.0
	_dof.dof_blur_near_enabled = focus < 40.0
	_dof.dof_blur_near_distance = focus * 0.35
	_dof.dof_blur_near_transition = focus * 0.3
	if cam.attributes != _dof:
		cam.attributes = _dof

## Uyqu (97-maslahat): ekran qorayadi, shisha soat millari kechadan ertalabgacha aylanadi, "TONG" yozuvi.
var sleeping := false
func sleep_card(from_h: float, to_h := 8.0, done := Callable()) -> void:
	sleeping = true
	var hud_was: bool = main.hud.visible
	main.hud.visible = false
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.05)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var stg := Glass.Stage.new()
	root.add_child(stg)
	var clk := _SleepClock.new()
	clk.h = from_h
	Glass.place(clk, 960 - 90, 340, 180, 180)
	stg.add_child(clk)
	var t := Glass.spaced(Lang.t("Tong"), 48, 200, 0.3)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Glass.place(t, 0, 560, 1920, 70)
	t.modulate.a = 0.0
	stg.add_child(t)
	var sub := Glass.lbl("%02d:00" % int(to_h), 16, 500, Glass.SUB)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Glass.place(sub, 0, 636, 1920, 24)
	sub.modulate.a = 0.0
	stg.add_child(sub)
	var span := fposmod(to_h - from_h, 24.0)
	root.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(root, "modulate:a", 1.0, 0.5)
	tw.tween_method(func(x: float): clk.h = from_h + x; clk.queue_redraw(), 0.0, span, 1.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func():
		if done.is_valid():
			done.call())
	tw.tween_property(t, "modulate:a", 1.0, 0.4)
	tw.parallel().tween_property(sub, "modulate:a", 1.0, 0.4)
	tw.tween_interval(0.9)
	tw.tween_callback(func():
		main.hud.visible = hud_was
		sleeping = false)
	tw.tween_property(root, "modulate:a", 0.0, 0.7)
	tw.tween_callback(root.queue_free)

class _SleepClock extends Control:
	var h := 22.0
	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) * 0.5 - 2.0
		draw_circle(c, r, Color(1, 1, 1, 0.05))
		draw_arc(c, r, 0, TAU, 96, Color(1, 1, 1, 0.35), 1.2, true)
		for i in 12:
			var a := TAU * i / 12.0
			var d := Vector2(sin(a), -cos(a))
			draw_line(c + d * (r - 10.0), c + d * (r - 4.0), Color(1, 1, 1, 0.5), 1.2, true)
		var ah := TAU * fmod(h, 12.0) / 12.0
		var am := TAU * fmod(h, 1.0)
		draw_line(c, c + Vector2(sin(ah), -cos(ah)) * r * 0.5, Color.WHITE, 2.4, true)
		draw_line(c, c + Vector2(sin(am), -cos(am)) * r * 0.78, Color(0.62, 0.89, 1.0), 1.6, true)
		draw_circle(c, 3.5, Color(0.62, 0.89, 1.0))

