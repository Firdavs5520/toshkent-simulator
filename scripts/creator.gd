extends Control
## "Ko'zgu": yangi o'yin boshida qahramonni sozlash (yuz, soch, teri, gavda, kiyim, shaxs).
## O'z 3D dunyosi bor SubViewport: eski shahar xonasi, iliq chiroq, suzani gilam, aylanuvchi kamera.
## Natija: done(hero) signali (Hero.sanitize qilingan lug'at), Esc/Orqaga: cancelled.

signal done(h: Dictionary)
signal cancelled

const Hero = preload("res://scripts/hero.gd")
const HeroMesh = preload("res://scripts/hero_mesh.gd")
const Humanoid = preload("res://scripts/humanoid.gd")
const Glass = preload("res://scripts/glass.gd")
const Sound = preload("res://scripts/sound.gd")

const TABS := [["star", "Obraz"], ["user", "Yuz"], ["layers", "Soch"], ["eye", "Teri"], ["dist", "Gavda"], ["shirt", "Kiyim"], ["wallet", "Shaxs"]]
## Har bo'lim uchun kamera: [masofa, nishon balandligi, FOV].
const CAMS := [[3.1, 0.98, 32.0], [0.95, 1.57, 26.0], [1.05, 1.6, 28.0], [1.0, 1.55, 28.0], [3.1, 0.98, 32.0], [2.6, 1.0, 32.0], [1.5, 1.45, 30.0]]
const MONTHS := ["yanvar", "fevral", "mart", "aprel", "may", "iyun", "iyul", "avgust", "sentabr", "oktabr", "noyabr", "dekabr"]

var h: Dictionary
var vp: SubViewport
var world: Node3D
var cam: Camera3D
var model: Node3D
var yaw := 0.35
var yaw_t := 0.35
var dist := 3.1
var dist_t := 3.1
var tgt := 0.98
var tgt_t := 0.98
var fov_t := 32.0
var tab := 0
var tab_btns: Array = []
var page: VBoxContainer
var err_l: Label
var _rebuild_at := -1.0
var _drag := false
var _rng := RandomNumberGenerator.new()
var _prev_3d := false

func _init(base: Dictionary = {}) -> void:
	h = Hero.sanitize(base) if not base.is_empty() else Hero.default_hero()
	_rng.seed = Time.get_ticks_usec()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = Glass.theme()
	# asosiy shahar 3D si ko'rinmaydi: kadrni bo'shatamiz (ko'zgu o'z dunyosida)
	_prev_3d = get_viewport().disable_3d
	get_viewport().disable_3d = true
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(svc)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.positional_shadow_atlas_size = 2048
	svc.add_child(vp)
	_room()
	_build_model()
	var sh := Glass.shade(Vector2(1, 0), 0.62, 0.0, 0.42)
	sh.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sh)
	_ui()
	_set_tab(0)
	Glass.add_ripples(self)

func _exit_tree() -> void:
	if is_inside_tree():
		get_viewport().disable_3d = _prev_3d

# ---------------------------------------------------------------- sahna

func _room() -> void:
	world = Node3D.new()
	vp.add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.045, 0.05, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.58, 0.55)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.25
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	# orqa devor: iliq suvoq, ustida yumshoq yorug' dog'
	var wall := MeshInstance3D.new()
	var wm := PlaneMesh.new()
	wm.size = Vector2(9, 5)
	wm.orientation = PlaneMesh.FACE_Z
	wall.mesh = wm
	wall.position = Vector3(0, 2.2, -2.2)
	wall.material_override = _mat(WALL_SH)
	world.add_child(wall)
	var floor := MeshInstance3D.new()
	var fm := PlaneMesh.new()
	fm.size = Vector2(12, 8)
	floor.mesh = fm
	floor.material_override = _mat(FLOOR_SH)
	world.add_child(floor)
	var rug := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 1.05
	rm.bottom_radius = 1.07
	rm.height = 0.012
	rm.radial_segments = 64
	rug.mesh = rm
	rug.position.y = 0.006
	rug.material_override = _mat(RUG_SH)
	world.add_child(rug)
	# yorug'lik: iliq asosiy (soyali), sovuq orqa qirra, yumshoq to'ldiruvchi
	_env = env
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38, 28, 0)
	key.light_color = Color(1.0, 0.9, 0.78)
	key.light_energy = 1.35
	key.shadow_enabled = true
	key.shadow_blur = 2.5
	key.shadow_bias = 0.08
	key.shadow_normal_bias = 3.0
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 8.0
	world.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-18, 200, 0)
	rim.light_color = Color(0.9, 0.93, 1.0)
	rim.light_energy = 0.3
	world.add_child(rim)
	var fill := OmniLight3D.new()
	fill.position = Vector3(-1.6, 1.6, 1.8)
	fill.light_color = Color(1.0, 0.86, 0.72)
	fill.light_energy = 0.7
	fill.omni_range = 6.0
	world.add_child(fill)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(1.4, 2.4, -1.7)
	lamp.light_color = Color(1.0, 0.72, 0.42)
	lamp.light_energy = 1.2
	lamp.omni_range = 3.2
	world.add_child(lamp)
	_lights = [key, rim, fill, lamp]
	cam = Camera3D.new()
	world.add_child(cam)
	cam.current = true

var _env: Environment
var _lights: Array = []
var light_mode := 0
## Oldindan ko'rish yorug'i: [nom, fon, atrof, asosiy (rang, kuch, qiyalik), qirra, to'ldiruvchi, chiroq]
const LIGHTS := [
	["Studiya", Color(0.045, 0.05, 0.06), Color(0.62, 0.58, 0.55), 0.55, [Color(1.0, 0.9, 0.78), 1.35, -38.0], 0.3, 0.7, 1.2],
	["Ko'cha, kunduz", Color(0.55, 0.68, 0.82), Color(0.62, 0.7, 0.82), 0.9, [Color(1.0, 0.96, 0.88), 2.1, -55.0], 0.5, 0.25, 0.0],
	["Kechqurun", Color(0.32, 0.24, 0.22), Color(0.55, 0.45, 0.45), 0.45, [Color(1.0, 0.62, 0.36), 1.25, -12.0], 0.45, 0.35, 0.0],
	["Tun, chiroq ostida", Color(0.02, 0.025, 0.04), Color(0.22, 0.26, 0.38), 0.35, [Color(0.55, 0.62, 0.85), 0.25, -40.0], 0.15, 0.0, 2.6],
]

## Qahramonni turli yorug'da ko'rish (studiya, kunduzgi ko'cha, kechqurun, tungi chiroq).
func _set_light(i: int) -> void:
	light_mode = i
	var L: Array = LIGHTS[i]
	_env.background_color = L[1]
	_env.ambient_light_color = L[2]
	_env.ambient_light_energy = L[3]
	var key: DirectionalLight3D = _lights[0]
	key.light_color = L[4][0]
	key.light_energy = L[4][1]
	key.rotation_degrees.x = L[4][2]
	(_lights[1] as Light3D).light_energy = L[5]
	(_lights[2] as Light3D).light_energy = L[6]
	var lamp: OmniLight3D = _lights[3]
	lamp.light_energy = L[7]
	# tunda: ko'cha chirog'i (natriy, sariq) tepadan
	lamp.light_color = Color(1.0, 0.68, 0.34) if i == 3 else Color(1.0, 0.72, 0.42)
	lamp.position = Vector3(0.6, 3.0, 0.9) if i == 3 else Vector3(1.4, 2.4, -1.7)
	lamp.omni_range = 5.5 if i == 3 else 3.2

func _mat(code: String) -> ShaderMaterial:
	var s := Shader.new()
	s.code = code
	var m := ShaderMaterial.new()
	m.shader = s
	return m

const WALL_SH := """
shader_type spatial;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 p = UV * vec2(9.0, 5.0);
	float g = n(p * 3.0) * 0.5 + n(p * 11.0) * 0.3 + n(p * 40.0) * 0.2;
	vec3 c = mix(vec3(0.42, 0.33, 0.25), vec3(0.55, 0.45, 0.34), g);
	// pastki panel: ikat yo'li
	float y = (1.0 - UV.y) * 5.0;
	float band = step(0.52, y) * step(y, 0.66);
	float ik = step(0.5, fract(p.x * 2.0 + n(vec2(p.x * 6.0, y * 30.0)) * 0.3));
	c = mix(c, mix(vec3(0.08, 0.17, 0.36), vec3(0.62, 0.48, 0.2), ik), band * 0.85);
	c *= mix(0.55, 1.0, smoothstep(0.0, 0.6, y));
	ALBEDO = c;
	ROUGHNESS = 0.92;
}
"""
const FLOOR_SH := """
shader_type spatial;
void fragment() {
	vec2 p = UV * vec2(12.0, 8.0);
	float plank = floor(p.x * 2.5);
	float r = fract(sin(plank * 91.7) * 4375.5);
	float grain = sin(p.y * 40.0 + sin(p.x * 9.0 + plank) * 2.0) * 0.5 + 0.5;
	vec3 c = mix(vec3(0.2, 0.12, 0.07), vec3(0.3, 0.19, 0.11), r * 0.6 + grain * 0.25);
	c *= 0.85 + 0.15 * step(0.03, fract(p.x * 2.5));
	ALBEDO = c;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}
"""
const RUG_SH := """
shader_type spatial;
varying vec3 lp;
void vertex() { lp = VERTEX; }
void fragment() {
	vec2 q = lp.xz / 1.05;
	float r = length(q);
	float a = atan(q.y, q.x);
	vec3 red = vec3(0.46, 0.08, 0.07);
	vec3 gold = vec3(0.72, 0.52, 0.2);
	vec3 navy = vec3(0.07, 0.1, 0.22);
	vec3 c = red;
	c = mix(c, navy, step(0.86, r));
	c = mix(c, gold, step(0.9, r) * step(r, 0.93));
	float petals = step(0.5, sin(a * 8.0) * 0.5 + 0.5 - abs(r - 0.6) * 2.5);
	c = mix(c, gold, petals * step(r, 0.82));
	float ring = step(abs(r - 0.32), 0.03);
	c = mix(c, navy, ring);
	c = mix(c, gold, step(r, 0.14));
	float fib = fract(sin(dot(floor(lp.xz * 300.0), vec2(12.9, 78.2))) * 43758.5);
	ALBEDO = c * (0.85 + fib * 0.15);
	ROUGHNESS = 0.95;
}
"""

func _build_model() -> void:
	if model:
		model.queue_free()
	model = Humanoid.build(Color.WHITE, Color.WHITE, Hero.skin_col(h), Hero.hair_col(h), Hero.opts(h))
	world.add_child(model)
	var ap: AnimationPlayer = model.get_meta("ap", null)
	if ap and ap.has_animation("Idle"):
		ap.play("Idle")
	if not Hero.is_mh(h):
		HeroMesh.warm_hair(Hero.hairs(h).map(func(a): return a[0]), int(h["sex"]) == 1)   # jins almashsa: shu jins turmaklari

func _process(dt: float) -> void:
	if _rebuild_at >= 0.0 and Time.get_ticks_msec() / 1000.0 >= _rebuild_at:
		# turmak fon ipida qurilayotgan bo'lsa, kutamiz (asosiy ipda qayta qurib qotmaslik uchun)
		if Hero.is_mh(h) or HeroMesh.hair_ready(String(h["hair"]), int(h["sex"]) == 1):
			_rebuild_at = -1.0
			_build_model()
		else:
			HeroMesh.request_hair(String(h["hair"]), int(h["sex"]) == 1)
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		yaw_t -= dt * 1.8
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		yaw_t += dt * 1.8
	var k := 1.0 - exp(-dt * 7.0)
	yaw = lerpf(yaw, yaw_t, k)
	dist = lerpf(dist, dist_t, k)
	tgt = lerpf(tgt, tgt_t, k)
	cam.fov = lerpf(cam.fov, fov_t, k)
	# model chap panel ortida qolmasin: nishonni biroz o'ngga suramiz
	var side := Vector3(cos(yaw), 0, -sin(yaw)) * dist * 0.18
	var t := Vector3(0, tgt, 0) - side
	var pos := t + Vector3(sin(yaw), 0.08 + (0.0 if dist < 1.2 else 0.05), cos(yaw)) * dist
	cam.look_at_from_position(pos, t)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_drag = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			dist_t = maxf(0.55, dist_t * 0.9)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			dist_t = minf(3.8, dist_t * 1.1)
	elif e is InputEventMouseMotion and _drag:
		yaw_t -= (e as InputEventMouseMotion).relative.x * 0.008

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		cancelled.emit()

# ---------------------------------------------------------------- UI

func _ui() -> void:
	var stg := Glass.Stage.new()
	add_child(stg)
	stg.add_child(Glass.place(Glass.spaced("KO'ZGU", 40), 80, 56))
	stg.add_child(Glass.place(Glass.lbl("O'zingizni yarating: yuz, soch, gavda, kiyim va ism. O'yinda va hujjatlarda shunday bo'ladi.", 16, 500, Glass.SUB), 82, 112))
	var tabs := Glass.row(0)
	Glass.place(tabs, 64, 150)
	stg.add_child(tabs)
	for i in TABS.size():
		var b := Glass.TabBtn.new(TABS[i][0], TABS[i][1])
		b.custom_minimum_size = Vector2(84, 92)
		b.pressed.connect(_set_tab.bind(i))
		tabs.add_child(b)
		tab_btns.append(b)
	var pane := Glass.Pane.new(Vector2(28, 22))
	Glass.place(pane, 70, 262, 600, 700)
	stg.add_child(pane)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(544, 656)
	pane.add_child(sc)
	page = VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 2)
	sc.add_child(page)
	# pastki o'ng tugmalar
	var br := Glass.row(14)
	Glass.place(br, 1180, 960)
	stg.add_child(br)
	var rnd := _btn("Tasodifiy", false)
	rnd.pressed.connect(func():
		h = Hero.randomize(h, _rng)
		_changed(true)
		_set_tab(tab))
	br.add_child(rnd)
	var back := _btn("Orqaga", false)
	back.pressed.connect(func(): cancelled.emit())
	br.add_child(back)
	var ok := _btn("Tayyor", true)
	ok.pressed.connect(_finish)
	br.add_child(ok)
	err_l = Glass.lbl("", 15, 600, Glass.DANGER)
	Glass.place(err_l, 1180, 920)
	stg.add_child(err_l)
	stg.add_child(Glass.place(Glass.hints([["Sichqoncha", "aylantirish"], ["G'ildirak", "yaqinlashtirish"], ["Esc", "orqaga"]]), 1180, 1020))

func _btn(t: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(190, 54)
	b.add_theme_font_override("font", Glass.font(700))
	b.add_theme_font_size_override("font_size", 18)
	for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(12)
		sb.anti_aliasing = true
		var hv: bool = st != "normal"
		sb.bg_color = Color(0.114, 0.31, 0.612, 0.95 if hv else 0.85) if primary else Color(0.047, 0.07, 0.1, 0.7 if hv else 0.5)
		sb.border_color = Color(1.0, 0.82, 0.25, 0.95) if primary or hv else Color(1, 1, 1, 0.12)
		sb.set_border_width_all(2 if primary or hv else 1)
		b.add_theme_stylebox_override(st, sb)
	for st in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(st, Glass.TXT)
	return b

func _set_tab(i: int) -> void:
	tab = i
	for j in tab_btns.size():
		tab_btns[j].on = j == i
		tab_btns[j].queue_redraw()
	dist_t = CAMS[i][0]
	tgt_t = CAMS[i][1]
	fov_t = CAMS[i][2]
	for c in page.get_children():
		c.queue_free()
	match i:
		0: _p_presets()
		1: _p_face()
		2: _p_hair()
		3: _p_skin()
		4: _p_body()
		5: _p_clothes()
		6: _p_id()
	Glass.appear(page, 0.0, 6.0)

func _head(t: String) -> void:
	var l := Glass.lbl(t.to_upper(), 12, 700, Glass.ICE, 2)
	l.custom_minimum_size.y = 40
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	page.add_child(l)

func _slider(label: String, val: float, cb: Callable, mn := -1.0, mx := 1.0) -> void:
	var s := Glass.slider(mn, mx, 0.01, val)
	s.custom_minimum_size.x = 250
	s.value_changed.connect(cb)
	page.add_child(Glass.Row.new(label, s))

## Ko'p variantli tanlov: 3 tadan qatorlarga bo'lingan Seg lar (bitta tanlov).
func _choice(label: String, items: Array, sel: int, cb: Callable) -> void:
	_head(label)
	var segs: Array = []
	for r0 in range(0, items.size(), 3):
		var sg := Glass.Seg.new(items.slice(r0, r0 + 3), sel - r0 if sel >= r0 and sel < r0 + 3 else -1)
		segs.append(sg)
		page.add_child(sg)
		var off := r0
		sg.picked.connect(func(j: int):
			for o in segs:
				if o != sg:
					o.sel = -1
					o._style()
			cb.call(off + j))
	page.add_child(Glass.gap(6))

## Rang namunalari: dumaloq tugmalar qatori.
func _swatches(label: String, cols: Array, sel: int, cb: Callable) -> void:
	_head(label)
	var fl := HFlowContainer.new()
	fl.add_theme_constant_override("h_separation", 10)
	fl.add_theme_constant_override("v_separation", 10)
	page.add_child(fl)
	var all: Array = []
	for i in cols.size():
		var sw := Swatch.new(cols[i], i == sel)
		all.append(sw)
		sw.pressed.connect(func():
			for o in all:
				o.on = o == sw
				o.queue_redraw()
			cb.call(i))
		fl.add_child(sw)
	page.add_child(Glass.gap(6))

class Swatch extends Button:
	var col: Color
	var on := false
	func _init(c: Color, s: bool) -> void:
		col = c
		on = s
		flat = true
		custom_minimum_size = Vector2(44, 44)
		for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		pressed.connect(func(): Sound.ui("ui_click", -10.0))
	func _draw() -> void:
		var c := size / 2.0
		if on:
			draw_arc(c, 20.5, 0, TAU, 48, Color(1.0, 0.82, 0.25), 2.5, true)
		elif is_hovered():
			draw_arc(c, 20.5, 0, TAU, 48, Color(1, 1, 1, 0.5), 1.5, true)
		draw_circle(c, 16.0, col)
		draw_arc(c, 16.0, 0, TAU, 48, Color(1, 1, 1, 0.18), 1.0, true)

func _names(arr: Array) -> Array:
	var out := []
	for a in arr:
		out.append(a[1] if a is Array else a)
	return out

func _idx(arr: Array, key: String) -> int:
	for i in arr.size():
		if arr[i][0] == key:
			return i
	return 0

## O'zgarish: rebuild = shakl/kiyim/gavda (kechiktirilgan qayta qurish), aks holda faqat rang/yuz.
func _changed(rebuild: bool) -> void:
	if rebuild:
		_rebuild_at = Time.get_ticks_msec() / 1000.0 + 0.12
	elif model:
		Hero.colors(model, h)
		Hero.face(model, h)

# ---------------------------------------------------------------- sahifalar

func _p_presets() -> void:
	_choice("Jins", ["Yigit", "Qiz"], int(h.get("sex", 0)), func(i): Hero.set_sex(h, i); _changed(true); _set_tab(tab))
	_choice("Ovoz", _names(Hero.VOICES), int(h.get("voice", 0)), func(i): h["voice"] = i; _changed(false))
	_choice("Yorug'lik", LIGHTS.map(func(a): return a[0]), light_mode, func(i): _set_light(i))
	_head("Tayyor obrazlar")
	for i in Hero.PRESETS.size():
		var it := Glass.Item.new("user", Hero.PRESETS[i][0])
		it.pressed.connect(func():
			var sx := int(h["sex"])
			h = Hero.preset(i, h)
			_changed(true)
			if int(h["sex"]) != sx:
				_set_tab(tab))   # Jins tugmasi va soch ro'yxati yangilansin
		page.add_child(it)
	var r := Glass.Item.new("star", "Tasodifiy qahramon", "ism ham")
	r.pressed.connect(func():
		h = Hero.randomize(h, _rng)
		Hero.random_name(h, _rng)
		_changed(true))
	page.add_child(r)
	_head("Yosh ko'rinishi")
	_slider("Yosh", float(h["age"]), func(v): h["age"] = v; _changed(false), 0.0, 1.0)

func _p_face() -> void:
	if Hero.is_mh(h):
		for g in [["Iyak va jag'", ["jaw", "chin_l", "chin_f", "chin_w"]], ["Yonoq", ["cheekbone", "cheek"]], ["Burun", ["nose_len", "nose_w", "nose_bridge", "nose_h"]],
				["Og'iz va quloq", ["mouth_w", "lips", "smile", "ears"]]]:
			_head(g[0])
			for key in g[1]:
				var lab: String = HeroMesh.FACE.filter(func(f): return f[0] == key)[0][1]
				_slider(lab, float(h["face"].get(key, 0.0)), func(v): h["face"][key] = v; _changed(false))
		return
	var groups := [["Bosh va iyak", 0, 7], ["Yonoq", 7, 9], ["Burun", 9, 13], ["Ko'z va qosh", 13, 18], ["Lab va quloq", 18, 21], ["Qosh va tabassum", 21, 23]]
	for g in groups:
		_head(g[0])
		for fi in range(g[1], g[2]):
			var key: String = HeroMesh.FACE[fi][0]
			_slider(HeroMesh.FACE[fi][1], float(h["face"].get(key, 0.0)), func(v): h["face"][key] = v; _changed(false))

func _p_hair() -> void:
	if Hero.is_mh(h):
		_choice("Soch turmagi", _names(Hero.MH_HAIRS), _idx(Hero.MH_HAIRS, h["mh_hair"]), func(i): h["mh_hair"] = Hero.MH_HAIRS[i][0]; _changed(true))
		_swatches("Soch rangi", Hero.HAIR_COLS.map(func(a): return a[1]), int(h["hair_col"]), func(i): h["hair_col"] = i; _changed(false))
		return
	var hs := Hero.hairs(h)
	_choice("Soch turmagi", _names(hs), _idx(hs, h["hair"]), func(i): h["hair"] = hs[i][0]; _changed(true))
	_swatches("Soch rangi", Hero.HAIR_COLS.map(func(a): return a[1]), int(h["hair_col"]), func(i): h["hair_col"] = i; _changed(false))
	if int(h.get("sex", 0)) == 0:
		_choice("Soqol", _names(Hero.BEARDS), _idx(Hero.BEARDS, h["beard"]), func(i): h["beard"] = Hero.BEARDS[i][0]; _changed(true))
		_slider("Qirilgan soqol izi", float(h["stubble"]), func(v): h["stubble"] = v; _changed(false), 0.0, 1.0)

func _p_skin() -> void:
	_swatches("Teri rangi", Hero.SKINS, int(h["skin"]), func(i): h["skin"] = i; _changed(false))
	_slider("Ohangi", float(h["skin_k"]), func(v): h["skin_k"] = v; _changed(false))
	_swatches("Ko'z rangi", Hero.EYE_COLS.map(func(a): return a[1]), int(h["eye"]), func(i): h["eye"] = i; _changed(false))
	_slider("Yosh", float(h["age"]), func(v): h["age"] = v; _changed(false), 0.0, 1.0)
	_choice("Yuzdagi belgi", _names(Hero.MARKS), int(h["mark"]), func(i): h["mark"] = i; _changed(false))

func _p_body() -> void:
	_head("Gavda")
	for b in (Hero.BODY.slice(0, 3) if Hero.is_mh(h) else Hero.BODY):
		var key: String = b[0]
		_slider(b[1], float(h["body"].get(key, 0.0)), func(v): h["body"][key] = v; _changed(true))

func _p_clothes() -> void:
	if Hero.is_mh(h):
		_choice("Kiyim", _names(Hero.MH_TOPS), _idx(Hero.MH_TOPS, h["mh_top"]), func(i): h["mh_top"] = Hero.MH_TOPS[i][0]; _changed(true))
		_choice("Poyabzal", _names(Hero.MH_SHOES), _idx(Hero.MH_SHOES, h["mh_shoe"]), func(i): h["mh_shoe"] = Hero.MH_SHOES[i][0]; _changed(true))
		return
	var cols: Array = Hero.CLOTH_COLS.map(func(a): return a[1])
	_choice("Ustki kiyim", _names(Hero.TOPS), _idx(Hero.TOPS, h["top"]), func(i): h["top"] = Hero.TOPS[i][0]; _changed(true))
	_swatches("Rangi", cols, int(h["top_col"]), func(i): h["top_col"] = i; _changed(false))
	_choice("Shim", _names(Hero.BOTTOMS), _idx(Hero.BOTTOMS, h["bot"]), func(i): h["bot"] = Hero.BOTTOMS[i][0]; _changed(true))
	_swatches("Rangi", cols, int(h["bot_col"]), func(i): h["bot_col"] = i; _changed(false))
	_choice("Poyabzal", _names(Hero.SHOES), _idx(Hero.SHOES, h["shoe"]), func(i): h["shoe"] = Hero.SHOES[i][0]; _changed(true))
	_swatches("Rangi", cols, int(h["shoe_col"]), func(i): h["shoe_col"] = i; _changed(false))

func _p_id() -> void:
	_head("Pasport ma'lumotlari")
	page.add_child(Glass.lbl("Lotin harflarida yozing. ID karta va telefondagi hujjatlarda shunday chiqadi.", 14, 500, Glass.SUB))
	for f in [["fam", "Familiya"], ["ism", "Ism"], ["ota", "Otasining ismi"]]:
		var key: String = f[0]
		var le := LineEdit.new()
		le.text = String(h[key])
		le.max_length = 24
		le.custom_minimum_size = Vector2(260, 40)
		le.text_changed.connect(func(t): h[key] = t.strip_edges(); err_l.text = "")
		page.add_child(Glass.Row.new(f[1], le))
	_head("Tug'ilgan sana")
	_spin("Kun", int(h["day"]), 1, 31, func(v): h["day"] = v)
	_spin("Oy", int(h["mon"]), 1, 12, func(v): h["mon"] = v, MONTHS)
	_spin("Yil", int(h["year"]), 1985, 2007, func(v): h["year"] = v)
	_head("Tug'ilgan joy")
	var ob := OptionButton.new()
	for p in Hero.PLACES:
		ob.add_item(p)
	ob.selected = clampi(int(h["place"]), 0, Hero.PLACES.size() - 1)
	ob.custom_minimum_size = Vector2(500, 40)
	ob.item_selected.connect(func(i): h["place"] = i)
	page.add_child(ob)
	var r := Glass.Item.new("star", "Tasodifiy ism")
	r.pressed.connect(func():
		Hero.random_name(h, _rng)
		_set_tab(6))
	page.add_child(r)

## ‹ qiymat › aylantirgich.
func _spin(label: String, val: int, mn: int, mx: int, cb: Callable, names := []) -> void:
	var r := Glass.row(6)
	var cur := [val]
	var l := Glass.lbl("", 16, 700)
	l.custom_minimum_size.x = 110
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var show := func():
		l.text = names[cur[0] - 1] if names.size() > 0 else str(cur[0])
	show.call()
	for d in [-1, 1]:
		var b := Glass.RoundBtn.new("minus" if d < 0 else "plus", "", 34.0)
		b.pressed.connect(func():
			cur[0] = wrapi(cur[0] + d, mn, mx + 1)
			show.call()
			cb.call(cur[0]))
		if d < 0:
			r.add_child(b)
			r.add_child(l)
		else:
			r.add_child(b)
	page.add_child(Glass.Row.new(label, r))

static func name_ok(s: String) -> bool:
	if s.length() < 2:
		return false
	for ch in s:
		if not (ch.to_lower() in "abcdefghijklmnopqrstuvwxyz'ʻʼ‘’ -"):
			return false
	return true

func _finish() -> void:
	for f in [["fam", "Familiya"], ["ism", "Ism"], ["ota", "Otasining ismi"]]:
		if not name_ok(String(h[f[0]])):
			err_l.text = "%s: kamida 2 ta lotin harfi kerak" % f[1]
			_set_tab(6)
			return
	done.emit(Hero.sanitize(h))
