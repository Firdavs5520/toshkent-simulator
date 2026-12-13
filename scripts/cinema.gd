extends CanvasLayer
## Kino rejimi: bosh menyu orqasidagi jonli shahar kadrlar, o'yin boshidagi kinematik intro,
## letterbox (qora chiziqlar), sarlavha kartalari va subtitrlar.

const UI = preload("res://scripts/ui_kit.gd")
const Humanoid = preload("res://scripts/humanoid.gd")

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
var _on_done: Callable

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

# ---------- kadrlar ----------

func play_shots(shots: Array, loop: bool, done := Callable()) -> void:
	_shots = shots
	_i = 0
	_t = 0.0
	active = true
	menu_mode = loop
	_on_done = done
	main.free_cam = true

func stop() -> void:
	active = false
	main.free_cam = false

func _process(delta: float) -> void:
	if not active or _shots.is_empty():
		return
	var sh: Array = _shots[_i]
	var dur: float = sh[4]
	_t += delta
	var k := clampf(_t / dur, 0.0, 1.0)
	var e := k * k * (3.0 - 2.0 * k) * 0.35 + k * 0.65    # yumshoq boshlanish, bir tekis harakat
	var cam: Camera3D = main.cam
	cam.position = (sh[0] as Vector3).lerp(sh[1], e)
	cam.look_at((sh[2] as Vector3).lerp(sh[3], e), Vector3.UP)
	cam.fov = 55.0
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
