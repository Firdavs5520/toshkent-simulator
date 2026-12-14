extends CanvasLayer
## Starter HUD controller for the "UI prototip" concept (design/ui-prototype/index.html).
## Works on Godot 4.7 and 4.8. Builds its own Control tree in code, like the rest of the game's UI.
## NOT wired into the game: the in-game HUD stays "Ko'k lavha" (scripts/hud.gd) until the owner chooses.
##
## Performance rules (RTX 3050 laptop froze with screen-read blur):
## - no BackBufferCopy / SCREEN_TEXTURE blur; panels are plain translucent StyleBoxFlat;
## - static parts draw once; only the speed gauge and compass redraw, and only when their value changes;
## - one Tween per widget, killed before a new one starts.

signal wheel_closed(slot: int)

const C_GLASS := Color(0.047, 0.063, 0.094, 0.70)
const C_CARD := Color(0.07, 0.094, 0.141, 0.86)
const C_SUB := Color(1, 1, 1, 0.68)
const C_CYAN := Color("00f0ff")
const C_GOLD := Color("ffb800")
const C_HP := Color("10b981")
const C_ARMOR := Color("0ea5e9")
const C_STAM := Color("f59e0b")
const C_POLICE := Color("2563eb")
const C_RED := Color("ef4444")
const T_IN := 0.22          # entrance time, s (cubic ease-out ~ cubic-bezier(.16,1,.3,1))
const T_OUT := 0.14
const CALM_ALPHA := 0.72    # HUD opacity when walking peacefully

## Gameplay state the game pushes in. Setters update only what changed.
var health := 100: set = set_health
var armor := 75: set = set_armor
var stamina := 90: set = set_stamina
var wanted := 0: set = set_wanted
var cash := 0: set = set_cash
var bank := 0
var speed_kmh := 0.0: set = set_speed
var heading_deg := 0.0: set = set_heading
var in_car := false: set = set_in_car
var touch_mode := false: set = set_touch_mode

var _root: Control
var _bars: Array[ProgressBar] = []
var _bar_lbl: Array[Label] = []
var _cash_lbl: Label
var _cash_shown := 0.0
var _cash_tw: Tween
var _stars: Array[Label] = []
var _star_t := 0.0
var _mission: RichTextLabel
var _gauge: _Gauge
var _compass: _Compass
var _toasts: VBoxContainer
var _touch: Control
var _alpha_tw: Tween
var _busy_until := 0.0
var _alpha_target := -1.0


func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build()
	_apply_safe_area()
	get_viewport().size_changed.connect(_apply_safe_area)
	_refresh_bars()
	set_wanted(wanted)
	_update_calm()


# ---------- build ----------

func _build() -> void:
	# bottom-left: vitals (minimap itself stays in the game's minimap.gd; it has its own cached layer)
	var vit := VBoxContainer.new()
	vit.name = "Vitals"
	vit.add_theme_constant_override("separation", 9)
	_place(vit, Control.PRESET_BOTTOM_LEFT, Vector2(64, -46), Vector2(384, 90))
	for c in [C_HP, C_ARMOR, C_STAM]:
		var row := HBoxContainer.new()
		var pb := ProgressBar.new()
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(300, 4)
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pb.add_theme_stylebox_override("background", _box(Color(1, 1, 1, 0.16), 2))
		pb.add_theme_stylebox_override("fill", _box(c, 2))
		var l := _label("100%", 14, Color.WHITE)
		l.custom_minimum_size.x = 50
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(pb)
		row.add_child(l)
		vit.add_child(row)
		_bars.append(pb)
		_bar_lbl.append(l)

	# top-right: money, wanted
	var tr := VBoxContainer.new()
	tr.name = "TopRight"
	tr.alignment = BoxContainer.ALIGNMENT_BEGIN
	_place(tr, Control.PRESET_TOP_RIGHT, Vector2(-60, 46), Vector2(520, 110))
	_cash_lbl = _label("0 SO'M", 40, Color.WHITE)
	_cash_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tr.add_child(_cash_lbl)
	var stars := HBoxContainer.new()
	stars.alignment = BoxContainer.ALIGNMENT_END
	for i in 5:
		var s := _label("★", 32, Color(1, 1, 1, 0.18))
		stars.add_child(s)
		_stars.append(s)
	tr.add_child(stars)

	# top-centre: compass
	_compass = _Compass.new()
	_compass.custom_minimum_size = Vector2(620, 52)
	_place(_compass, Control.PRESET_CENTER_TOP, Vector2(-310, 34), Vector2(620, 52))

	# bottom-centre: mission subtitle
	_mission = RichTextLabel.new()
	_mission.bbcode_enabled = true
	_mission.fit_content = true
	_mission.scroll_active = false
	_mission.autowrap_mode = TextServer.AUTOWRAP_OFF
	_mission.add_theme_font_size_override("normal_font_size", 24)
	_mission.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.82))
	_mission.add_theme_constant_override("shadow_offset_y", 3)
	_mission.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_mission, Control.PRESET_CENTER_BOTTOM, Vector2(-500, -64), Vector2(1000, 40))

	# bottom-right: speed gauge (driving only) + toast column above it
	_gauge = _Gauge.new()
	_gauge.visible = false
	_place(_gauge, Control.PRESET_BOTTOM_RIGHT, Vector2(-50, -36), Vector2(330, 300))
	_toasts = VBoxContainer.new()
	_toasts.add_theme_constant_override("separation", 12)
	_place(_toasts, Control.PRESET_BOTTOM_RIGHT, Vector2(-50, -360), Vector2(400, 380))

	# touch controls (mobile mode)
	_touch = Control.new()
	_touch.set_anchors_preset(Control.PRESET_FULL_RECT)
	_touch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch.visible = false
	_root.add_child(_touch)
	# Godot 4.7+ has a built-in VirtualJoystick node; this starter keeps plain buttons so it also runs headless.
	for spec in [["SAKRASH", Vector2(-70, -150), "jump"], ["YUGURISH", Vector2(-210, -90), "sprint"], ["E", Vector2(-90, -290), "interact"]]:
		var b := TouchScreenButton.new()
		b.action = spec[2]
		b.shape = CircleShape2D.new()
		(b.shape as CircleShape2D).radius = 55.0
		b.visibility_mode = TouchScreenButton.VISIBILITY_ALWAYS
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_place(holder, Control.PRESET_BOTTOM_RIGHT, spec[1], Vector2(110, 110), _touch)
		b.position = Vector2(55, 55)
		holder.add_child(b)
		var l := _label(spec[0], 15, Color.WHITE)
		l.set_anchors_preset(Control.PRESET_CENTER)
		holder.add_child(l)


## Places c at an anchor preset. off is measured from that anchor (negative = inward for right/bottom).
func _place(c: Control, preset: int, off: Vector2, sz: Vector2, parent: Control = null) -> void:
	(parent if parent else _root).add_child(c)
	c.set_anchors_preset(preset)
	var x0 := off.x - (sz.x if c.anchor_left == 1.0 else 0.0)
	var y0 := off.y - (sz.y if c.anchor_top == 1.0 else 0.0)
	c.offset_left = x0
	c.offset_top = y0
	c.offset_right = x0 + sz.x
	c.offset_bottom = y0 + sz.y


static func _box(col: Color, r: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(r)
	return s


## Plain translucent "glass" card (no blur). Use for dialog, toasts and phone frames.
static func glass_box(card := false) -> StyleBoxFlat:
	var s := _box(C_CARD if card else C_GLASS, 18)
	s.border_color = Color(1, 1, 1, 0.10)
	s.set_border_width_all(1)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 12
	s.set_content_margin_all(16)
	return s


static func _label(t: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.82))
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Keeps edge widgets inside the notch / Dynamic Island / rounded corners.
func _apply_safe_area() -> void:
	var win := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	if win.x <= 0 or safe.size.x <= 0 or not OS.has_feature("mobile"):
		_root.offset_left = 0; _root.offset_top = 0; _root.offset_right = 0; _root.offset_bottom = 0
		return
	var k := _root.get_viewport_rect().size.x / float(win.x)   # window px -> canvas units
	var wpos := DisplayServer.window_get_position()
	_root.offset_left = (safe.position.x - wpos.x) * k
	_root.offset_top = (safe.position.y - wpos.y) * k
	_root.offset_right = -(wpos.x + win.x - safe.end.x) * k
	_root.offset_bottom = -(wpos.y + win.y - safe.end.y) * k


# ---------- setters ----------

func set_health(v: int) -> void:
	health = clampi(v, 0, 100); _refresh_bars(); bump()
func set_armor(v: int) -> void:
	armor = clampi(v, 0, 100); _refresh_bars()
func set_stamina(v: int) -> void:
	stamina = clampi(v, 0, 100); _refresh_bars()

func _refresh_bars() -> void:
	if _bars.is_empty():
		return
	var vals := [health, armor, stamina]
	for i in 3:
		_bars[i].value = vals[i]
		_bar_lbl[i].text = "%d%%" % vals[i]
	var low := health <= 25
	(_bars[0].get_theme_stylebox("fill") as StyleBoxFlat).bg_color = C_RED if low else C_HP

func set_cash(v: int) -> void:
	var gained := v > cash
	cash = v
	if not _cash_lbl:
		return
	if _cash_tw: _cash_tw.kill()
	_cash_tw = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_cash_tw.tween_method(_show_cash, _cash_shown, float(v), 0.6)
	if gained:
		_cash_lbl.modulate = C_HP
		_cash_tw.parallel().tween_property(_cash_lbl, "modulate", Color.WHITE, 0.9)

func _show_cash(x: float) -> void:
	_cash_shown = x
	_cash_lbl.text = fmt(int(x)) + " SO'M"

func set_wanted(v: int) -> void:
	wanted = clampi(v, 0, 5)
	for i in _stars.size():
		_stars[i].add_theme_color_override("font_color", Color(1, 1, 1, 0.18))
	_update_calm()

func set_speed(v: float) -> void:
	if is_equal_approx(v, speed_kmh): return
	speed_kmh = maxf(v, 0.0)
	if _gauge: _gauge.set_value(speed_kmh)

func set_heading(v: float) -> void:
	heading_deg = fposmod(v, 360.0)
	if _compass: _compass.set_heading(heading_deg)

func set_in_car(v: bool) -> void:
	in_car = v
	if _gauge: _fade(_gauge, v)
	_update_calm()

func set_touch_mode(v: bool) -> void:
	touch_mode = v
	if _touch: _touch.visible = v

func set_mission(text: String, dist_km := -1.0) -> void:
	var d := "" if dist_km < 0 else " [color=#ffffffad](%.1f km)[/color]" % dist_km
	_mission.text = "[center][color=#ffb800][b]VAZIFA:[/b][/color] %s%s[/center]" % [text, d]


## Short notice in the toast column. Slides in, dismisses itself, never overlaps others.
func toast(title: String, body: String, accent := C_CYAN, secs := 4.0) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", glass_box(true))
	var v := VBoxContainer.new()
	v.add_child(_label(title, 16, accent))
	var b := _label(body, 15, C_SUB)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size.x = 360
	v.add_child(b)
	p.add_child(v)
	_toasts.add_child(p)
	p.modulate.a = 0.0
	var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(p, "modulate:a", 1.0, T_IN)
	tw.tween_interval(secs)
	tw.tween_property(p, "modulate:a", 0.0, T_OUT)
	tw.tween_callback(p.queue_free)
	bump()


## Marks the HUD "busy" (full opacity) for a while: damage, alerts, money changes.
func bump(secs := 2.0) -> void:
	_busy_until = Time.get_ticks_msec() / 1000.0 + secs
	_update_calm()

func _update_calm() -> void:
	if not _root: return
	var busy := in_car or wanted > 0 or Time.get_ticks_msec() / 1000.0 < _busy_until
	var target := 1.0 if busy else CALM_ALPHA
	if is_equal_approx(_alpha_target, target): return
	_alpha_target = target
	if _alpha_tw: _alpha_tw.kill()
	_alpha_tw = create_tween()
	_alpha_tw.tween_property(_root, "modulate:a", target, 0.4)

func _fade(c: CanvasItem, show: bool) -> void:
	if show: c.visible = true
	var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(c, "modulate:a", 1.0 if show else 0.0, T_IN if show else T_OUT)
	if not show: tw.tween_callback(c.hide)


func _process(delta: float) -> void:
	# wanted stars: blue/red police cycle; more stars = faster pulse. Only colour overrides, no redraw.
	if wanted > 0:
		_star_t += delta / (1.3 - wanted * 0.16)
		var col := C_POLICE if fmod(_star_t, 1.0) < 0.5 else C_RED
		for i in wanted:
			_stars[i].add_theme_color_override("font_color", col)
	if _busy_until > 0.0 and Time.get_ticks_msec() / 1000.0 >= _busy_until:
		_busy_until = 0.0
		_update_calm()


## "14 500 000" (spaces, as UI.fmt in scripts/ui_kit.gd).
static func fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = " " + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


# ---------- widgets ----------

## Radial speedometer. Redraws only when the shown km/h changes by 1.
class _Gauge extends Control:
	var _v := 0.0
	var _shown := -1
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func set_value(v: float) -> void:
		_v = v
		if int(v) != _shown:
			_shown = int(v)
			queue_redraw()
	func _draw() -> void:
		var c := Vector2(165, 150)
		var r := 130.0
		var a0 := deg_to_rad(135.0)
		var a1 := deg_to_rad(405.0)
		draw_circle(c, r + 12.0, Color(0.047, 0.063, 0.094, 0.45))
		draw_arc(c, r, a0, a1, 64, Color(1, 1, 1, 0.14), 8.0, true)
		var f := clampf(_v / 200.0, 0.0, 1.0)
		if f > 0.0:
			draw_arc(c, r, a0, lerpf(a0, a1, f), 48, C_RED if f > 0.8 else C_CYAN, 8.0, true)
		var font := get_theme_default_font()
		draw_string(font, c + Vector2(-100, 28), str(_shown), HORIZONTAL_ALIGNMENT_CENTER, 200, 78)
		draw_string(font, c + Vector2(-100, 64), "KM/H", HORIZONTAL_ALIGNMENT_CENTER, 200, 14, C_SUB)


## Thin horizon compass. Letters every 90 degrees, ticks every 15.
class _Compass extends Control:
	var _h := 0.0
	const PPD := 4.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip_contents = true
	func set_heading(h: float) -> void:
		if absf(h - _h) < 0.25: return
		_h = h
		queue_redraw()
	func _draw() -> void:
		var w := size.x
		var y := size.y - 14.0
		draw_line(Vector2(0, y), Vector2(w, y), Color(1, 1, 1, 0.35), 1.0)
		var font := get_theme_default_font()
		var names := {0: "SH", 90: "SHQ", 180: "J", 270: "G'"}
		var start := int(floor((_h - 75.0) / 15.0)) * 15
		for d in range(start, start + 165, 15):
			var x := w * 0.5 + (d - _h) * PPD
			var dd := posmod(d, 360)
			var big := dd % 45 == 0
			draw_line(Vector2(x, y), Vector2(x, y - (14.0 if big else 8.0)), Color(1, 1, 1, 1.0 if big else 0.55), 2.0)
			if names.has(dd):
				draw_string(font, Vector2(x - 20, y - 18), names[dd], HORIZONTAL_ALIGNMENT_CENTER, 40, 16, C_GOLD if dd == 0 else Color.WHITE)
		draw_line(Vector2(w * 0.5, y + 2), Vector2(w * 0.5, y + 8), C_CYAN, 2.0)
