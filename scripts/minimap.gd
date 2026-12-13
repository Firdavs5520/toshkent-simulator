extends Control
const SpikeLog = preload("res://scripts/spike_log.gd")
## Mini-xarita (o'yinchi atrofidagi 400 m) va katta xarita (butun shahar).
## Binolar, bog'lar, suv, metro, xizmat joylari, navigator yo'li ko'rinadi.

const UI = preload("res://scripts/ui_kit.gd")

var city
var main
var big := false            # katta xarita rejimi
var span := 420.0           # kichik xaritada ko'rinadigan masofa (m)
var zoom := 1.0
var pan := Vector2.ZERO
var _drag := false
var show_poi := true        # filtrlar (157): 1 joylar, 2 metro, 3 tumanlar
var show_metro := true
var show_districts := true
var rot := 0.0              # kichik xarita burilishi (o'yinchi oldinga = tepaga)
var rotate_map := true      # false: shimol doim tepada
var radius := 0.0           # kichik xaritaning ko'rinadigan radiusi (px), HUD beradi
var tint := Color(0.62, 0.72, 0.92)   # lojuvard rang berish (kechasi to'qroq)
var big_tint := Color(1.0, 0.95, 0.86) # katta xarita: "qog'oz Toshkent" (kechasi ko'kish)
var hover := {}                        # sichqoncha ostidagi joy (HUD karta chizadi)
var hover_pos := Vector2.ZERO
var closed := {}                       # hozir yopiq joylar (xira ko'rinadi)
const DISTRICTS := [["Yunusobod", Vector2(-360, 360), Color(0.35, 0.6, 1.0)], ["Chilonzor", Vector2(360, -360), Color(1.0, 0.55, 0.25)],
	["Mirobod", Vector2(-360, -120), Color(0.75, 0.45, 1.0)], ["Shayxontohur", Vector2(120, 120), Color(0.3, 0.9, 0.6)],
	["Olmazor", Vector2(360, 300), Color(1.0, 0.85, 0.3)]]
const METRO_LINES := [[["Chilonzor", "Mustaqillik maydoni", "Amir Temur xiyoboni", "Yunus Rajabiy"], Color(0.9, 0.2, 0.2)],
	[["Chorsu", "Paxtakor", "Amir Temur xiyoboni", "Kosmonavtlar"], Color(0.2, 0.45, 0.95)],
	[["Bodomzor", "Amir Temur xiyoboni"], Color(0.2, 0.7, 0.35)],
	# haqiqiy xarita (OpenStreetMap nomlari)
	[["Chilonzor", "Mirzo Ulugʻbek", "Novza", "Milliy bogʻ", "Xalqlar doʻstligi", "Paxtakor", "Mustaqillik maydoni", "Amir Temur xiyoboni", "Hamid Olimjon", "Pushkin"], Color(0.9, 0.2, 0.2)],
	[["Beruniy", "Tinchlik", "Chorsu", "Gʻafur Gʻulom", "Alisher Navoiy", "Ozbekiston", "Kosmonavtlar", "Oybek", "Toshkent", "Mashinosozlar"], Color(0.2, 0.45, 0.95)],
	[["Shahriston", "Bodomzor", "Minor", "Abdulla Qodiriy", "Yunus Rajabiy", "Mingoʻrik"], Color(0.2, 0.7, 0.35)]]

func _unhandled_key_input(e: InputEvent) -> void:
	if not big or not is_visible_in_tree() or not e.is_pressed():
		return
	var k := (e as InputEventKey).physical_keycode
	if k == KEY_1:
		show_poi = not show_poi
	elif k == KEY_2:
		show_metro = not show_metro
	elif k == KEY_3:
		show_districts = not show_districts

func _process(_d: float) -> void:
	SpikeLog.begin("minimap:p")
	_sl_process(_d)
	SpikeLog.end()

func _sl_process(_d: float) -> void:
	if is_visible_in_tree():
		queue_redraw()

func _center() -> Vector2:
	if big:
		return pan
	var p: Vector3 = main.player_pos()
	return Vector2(p.x, p.z)

func _scale() -> float:
	if big:
		return minf(size.x, size.y) / (1050.0 if city.get("map_tex") == null else 2600.0) * zoom
	return size.x / span

## dunyo -> ekran (shimol tepada, sharq o'ngda: x kamayadi)
func mp(x: float, z: float) -> Vector2:
	var c := _center()
	var k := _scale()
	var d := Vector2((c.x - x) * k, (c.y - z) * k)
	if not big:
		d = d.rotated(rot)
	return size / 2.0 + d

func screen_to_world(s: Vector2) -> Vector2:
	var c := _center()
	var k := _scale()
	var d := (s - size / 2.0) / k
	if not big:
		d = d.rotated(-rot)
	return Vector2(c.x - d.x, c.y - d.y)

func rw(r: Rect2) -> Rect2:
	var a := mp(r.end.x, r.end.y)
	return Rect2(a, r.size * _scale())

func _gui_input(e: InputEvent) -> void:
	if not big:
		return
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom = minf(zoom * 1.2, 6.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom = maxf(zoom / 1.2, 0.8 if city.get("map_tex") == null else 0.3)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_drag = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			var w := screen_to_world(mb.position)
			main.set_waypoint(w)
	elif e is InputEventMouseMotion:
		var mm := e as InputEventMouseMotion
		if _drag:
			pan += mm.relative / _scale()
		hover = {}
		hover_pos = mm.position
		var bd := 16.0
		for pz in (city.poi_list() if city.has_method("poi_list") else city.POIS):
			var p: Vector2 = pz["pos"]
			var d := mp(p.x, p.y).distance_to(mm.position)
			if d < bd:
				bd = d
				hover = pz

var external_tex := false   # rasmni pastdagi TexLayer (rang shaderi bilan) chizadi

## Haqiqiy xarita rasmi (OpenStreetMap, oldindan chizilgan): ci ustiga shu xaritaning ko'rinishida chiziladi.
func draw_tex_on(ci: CanvasItem) -> void:
	if city.get("map_tex") == null:
		return
	var k := _scale()
	var mr: Rect2 = city.map_rect
	var c0 := _center()
	var tl := Vector2((c0.x - mr.position.x) * k, (c0.y - mr.position.y) * k)
	if big:
		ci.draw_texture_rect(city.map_tex, Rect2(size / 2.0 + tl, mr.size * k), false)
	else:
		ci.draw_set_transform(size / 2.0, rot, Vector2.ONE)
		ci.draw_texture_rect(city.map_tex, Rect2(tl, mr.size * k), false)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Xarita rasmi qatlami: dunyo ranglariga bo'yaydigan shader bilan (mini: g'isht/chinor/gumbaz; katta: qog'oz).
class TexLayer extends Control:
	var mm
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(_d: float) -> void:
		if is_visible_in_tree():
			queue_redraw()
	func _draw() -> void:
		if mm != null:
			mm.draw_tex_on(self)

const RECOLOR_SHADER := """
shader_type canvas_item;
uniform int mode = 0;          // 0 mini-xarita (Toshkent ko'chasi ranglari), 1 qog'oz xarita
uniform float night = 0.0;
// osm_city.build_map_texture() ranglari -> eng yaqin rang sinfi -> o'z palitramiz
const vec3 SRC[15] = vec3[15](
	vec3(0.53, 0.51, 0.43), vec3(0.36, 0.55, 0.28), vec3(0.45, 0.52, 0.36), vec3(0.33, 0.58, 0.33),
	vec3(0.25, 0.5, 0.75), vec3(0.78, 0.74, 0.66), vec3(0.42, 0.42, 0.44), vec3(0.55, 0.56, 0.44),
	vec3(0.5, 0.47, 0.45), vec3(0.86, 0.83, 0.76), vec3(0.8, 0.74, 0.64), vec3(0.2, 0.2, 0.22),
	vec3(0.36, 0.37, 0.4), vec3(0.48, 0.48, 0.5), vec3(0.62, 0.56, 0.38));
const vec3 MINI[15] = vec3[15](
	vec3(0.25, 0.19, 0.14), vec3(0.24, 0.37, 0.17), vec3(0.27, 0.33, 0.2), vec3(0.22, 0.4, 0.2),
	vec3(0.12, 0.42, 0.7), vec3(0.4, 0.32, 0.24), vec3(0.31, 0.26, 0.21), vec3(0.3, 0.25, 0.18),
	vec3(0.3, 0.25, 0.2), vec3(0.6, 0.32, 0.22), vec3(0.52, 0.29, 0.2), vec3(0.13, 0.09, 0.07),
	vec3(0.82, 0.74, 0.58), vec3(0.93, 0.84, 0.64), vec3(0.98, 0.7, 0.28));
const vec3 PAPR[15] = vec3[15](
	vec3(0.93, 0.87, 0.74), vec3(0.72, 0.77, 0.55), vec3(0.78, 0.79, 0.62), vec3(0.7, 0.78, 0.56),
	vec3(0.52, 0.67, 0.8), vec3(0.91, 0.84, 0.71), vec3(0.87, 0.81, 0.7), vec3(0.9, 0.84, 0.7),
	vec3(0.88, 0.82, 0.71), vec3(0.83, 0.68, 0.55), vec3(0.79, 0.63, 0.5), vec3(0.52, 0.39, 0.27),
	vec3(0.99, 0.97, 0.92), vec3(0.99, 0.95, 0.85), vec3(0.94, 0.65, 0.4));
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float best = 9.0;
	int bi = 0;
	for (int i = 0; i < 15; i++) {
		vec3 d = t.rgb - SRC[i];
		float e = dot(d, d);
		if (e < best) { best = e; bi = i; }
	}
	vec3 o = mode == 0 ? MINI[bi] : PAPR[bi];
	if (mode == 0) {
		o = mix(o, o * vec3(0.55, 0.62, 0.9), night * 0.7);
	} else {
		o = mix(o, o * vec3(0.62, 0.68, 0.92), night * 0.55);
	}
	COLOR = vec4(o, t.a * COLOR.a);
}
"""

static func recolor_material(mode: int) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = RECOLOR_SHADER
	sm.shader = sh
	sm.set_shader_parameter("mode", mode)
	return sm

## Kichik xarita: o'yinchi oldinga qarab turgan tomon tepada bo'ladi.
func update_rot() -> void:
	if big or not rotate_map:
		rot = 0.0
		return
	var h: float = main.player_heading()
	var f := Vector2(-sin(h), -cos(h))
	rot = lerp_angle(rot, -PI / 2.0 - f.angle(), 0.25)

func _draw() -> void:
	var k := _scale()
	if not external_tex:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.36, 0.47, 0.3) if big else Color(0.05, 0.08, 0.16))
	if city.get("map_tex") != null:
		if not external_tex:
			draw_tex_on(self)
	else:
		draw_rect(rw(Rect2(-500, -500, 1000, 1000)), Color(0.55, 0.52, 0.42))
		for bx in [-480.0, -240.0, 0.0, 240.0]:
			for bz in [-480.0, -240.0, 0.0, 240.0]:
				draw_rect(rw(Rect2(bx + 14, bz + 14, 212, 212)), Color(0.5, 0.6, 0.38))
		for pl in city.plazas:
			draw_rect(rw(pl), Color(0.82, 0.78, 0.7))
		for wt in city.waters:
			draw_rect(rw(wt), Color(0.25, 0.5, 0.75))
		var rw_px := maxf(2.0, 20.0 * k)
		for l in city.road_lines:
			draw_line(mp(l[0].x, l[0].y), mp(l[1].x, l[1].y), Color(0.24, 0.25, 0.27), rw_px)
		draw_arc(mp(0, 0), 72.0 * k, 0, TAU, 64, Color(0.24, 0.25, 0.27), rw_px)
		for pk in city.parks:
			draw_circle(mp(pk[0].x, pk[0].y), float(pk[1]) * k, Color(0.36, 0.55, 0.28))
		for r in city.footprints:
			if absf(r.get_center().x) < 500.0 and absf(r.get_center().y) < 500.0:
				draw_rect(rw(r), Color(0.88, 0.85, 0.78))
		draw_circle(mp(360, 360), 32.0 * k, Color(0.12, 0.53, 0.75))
	var font: Font = UI.hud_font("semi")
	# tumanlar (156)
	if big and show_districts and city.get("map_tex") == null:
		for d in DISTRICTS:
			var dc: Color = d[2]
			draw_circle(mp(d[1].x, d[1].y), 150.0 * k, Color(dc.r, dc.g, dc.b, 0.16))
	# metro chiziqlari (159)
	if show_metro:
		var st_pos := {}
		for ms in city.metro:
			st_pos[ms[0]] = ms[1]
		for ln in (METRO_LINES.slice(3) if city.get("map_tex") != null else METRO_LINES.slice(0, 3)):
			var lp := PackedVector2Array()
			for nm in ln[0]:
				if st_pos.has(nm):
					lp.append(mp(st_pos[nm].x, st_pos[nm].y))
			if lp.size() >= 2:
				draw_polyline(lp, Color(ln[1].r, ln[1].g, ln[1].b, 0.75 if big else 0.45), 4.0 if big else 2.0, true)
	# navigator yo'li
	var path: PackedVector2Array = main.route
	if path.size() >= 2:
		var pts := PackedVector2Array()
		for p in path:
			pts.append(mp(p.x, p.y))
		var rc := Color(1.0, 0.85, 0.1) if main.settings.data.get("colorblind", false) else Color(0.15, 0.55, 1.0)
		draw_polyline(pts, Color(0, 0, 0, 0.5), maxf(5.0, 9.0 * k), true)
		draw_polyline(pts, rc, maxf(3.0, 7.0 * k), true)
	# xizmat joylari
	for pz in ((city.poi_list() if city.has_method("poi_list") else city.POIS) if show_poi else []):
		var p: Vector2 = pz["pos"]
		var s := mp(p.x, p.y)
		var pc: Color = pz["col"]
		var shut: bool = closed.has(pz.get("id", ""))
		if shut:
			pc = pc.darkened(0.55)
		var hr := 6.0 if not big else (10.0 if hover.get("id", "") == pz.get("id", "") else 8.0)
		draw_circle(s, hr, pc)
		draw_arc(s, hr, 0, TAU, 16, Color(1, 1, 1, 0.5 if shut else 1.0), 1.5)
		if big:
			draw_string_outline(font, s + Vector2(12, 5), pz["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0.05, 0.06, 0.1, 0.85))
			draw_string(font, s + Vector2(12, 5), pz["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.55 if shut else 1.0))
	for mt in (city.metro if show_metro else []):
		var s2 := mp(mt[1].x, mt[1].y)
		draw_rect(Rect2(s2 - Vector2(6, 6), Vector2(12, 12)), Color(0.1, 0.35, 0.85))
		draw_string(font, s2 - Vector2(4, -5), "M", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
		if big and zoom > 1.4:
			draw_string(font, s2 + Vector2(9, 4), mt[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.75, 0.85, 1.0))
	if big and show_districts:
		for lb in city.labels:
			var s3 := mp(lb[1].x, lb[1].y)
			draw_string_outline(UI.hud_font("title"), s3 - Vector2(80, 0), String(lb[0]).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 160, 13, 5, Color(0.98, 0.95, 0.88, 0.8))
			draw_string(UI.hud_font("title"), s3 - Vector2(80, 0), String(lb[0]).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 160, 13, Color(0.35, 0.22, 0.1, 0.9))
	# manzil
	var tp = main.target
	if tp != null:
		var pulse := 6.0 + 2.0 * sin(Time.get_ticks_msec() / 160.0)
		var ts := mp(tp.x, tp.y)
		var cen := size / 2.0
		var rr := radius if radius > 0.0 else minf(size.x, size.y) * 0.5
		if not big and ts.distance_to(cen) > rr - 14.0:
			# xaritadan tashqarida: chetda oltin o'q maqsad tomonga qaraydi
			var dir := (ts - cen).normalized()
			var tip := cen + dir * (rr - 6.0)
			var side := Vector2(-dir.y, dir.x)
			var tri := PackedVector2Array([tip, tip - dir * 14.0 + side * 8.0, tip - dir * 14.0 - side * 8.0])
			draw_colored_polygon(tri, main.target_color)
			draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color(0, 0, 0, 0.6), 1.5, true)
		else:
			draw_circle(ts, pulse, main.target_color)
			draw_arc(ts, pulse, 0, TAU, 24, Color.BLACK, 1.5)
	# militsiya
	for p in main.police.pursuers:
		var b: Node3D = p["body"]
		draw_circle(mp(b.position.x, b.position.z), 5.0, Color(1, 0.2, 0.2) if fmod(Time.get_ticks_msec() / 250.0, 2.0) < 1.0 else Color(0.2, 0.4, 1))
	if not big:
		return   # o'yinchi strelkasi, kompas va ramka HUD ustida chiziladi
	# o'yinchi
	var h: float = main.player_heading()
	var pp: Vector3 = main.player_pos()
	var c := mp(pp.x, pp.z)
	var f := Vector2(-sin(h), -cos(h))
	var r2 := Vector2(-f.y, f.x)
	var pts2 := PackedVector2Array([c + f * 11.0, c - f * 6.0 + r2 * 7.0, c - f * 3.0, c - f * 6.0 - r2 * 7.0])
	draw_colored_polygon(pts2, Color.WHITE)
	pts2.append(pts2[0])
	draw_polyline(pts2, Color.BLACK, 1.5)
	draw_string(font, Vector2(size.x / 2.0 - 8.0, 18.0), "Sh", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
	if big:
		# mashinangiz turgan joy (piyoda bo'lsangiz)
		if main.mode != "car" and main.car != null and not bool(main.state.get("car_locked")):
			var cs := mp(main.car.position.x, main.car.position.z)
			draw_rect(Rect2(cs - Vector2(9, 6), Vector2(18, 12)), Color(0.96, 0.77, 0.34))
			draw_rect(Rect2(cs - Vector2(9, 6), Vector2(18, 12)), Color(0.05, 0.06, 0.1), false, 1.5)
			draw_circle(cs + Vector2(-5, 6), 2.5, Color(0.05, 0.06, 0.1))
			draw_circle(cs + Vector2(5, 6), 2.5, Color(0.05, 0.06, 0.1))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.3, 0.19, 0.1, 0.25), false, 2.0)
