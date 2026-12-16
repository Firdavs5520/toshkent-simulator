extends Control
const SpikeLog = preload("res://scripts/spike_log.gd")
## Mini-xarita (o'yinchi atrofidagi 400 m) va katta xarita (butun shahar).
## Binolar, bog'lar, suv, metro, xizmat joylari, navigator yo'li ko'rinadi.

const UI = preload("res://scripts/ui_kit.gd")
const LineIcons = preload("res://scripts/line_icons.gd")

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
	if vector and not big:
		return size.x * VIS / span   # chetlari so'nadi: ko'rinadigan doira ~ span metr
	if vector and big:
		return minf(size.x, size.y) / 2600.0 * zoom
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
			var pr = city.get("play_rect")
			if pr is Rect2 and (pr as Rect2).has_area() and bool(city.get("shx_only")):
				pan = pan.clamp((pr as Rect2).position, (pr as Rect2).end)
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
uniform float big_a = 1.0;     // mode 2 (shisha): katta xaritada qatlam quyuqroq
uniform vec2 vp = vec2(1920.0, 1080.0);
uniform vec2 fc = vec2(0.0);
uniform vec2 fhb = vec2(100.0);
uniform float fcircle = 1.0;
uniform float fsoft = 0.0;     // > 0: chetga qarab so'nadi (ramkasiz)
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
// mode 2 "shisha": och, yarim shaffof, rangsizroq; orqadagi xira dunyo ko'rinib turadi
const vec4 ICE[15] = vec4[15](
	vec4(1.0, 1.0, 1.0, 0.04), vec4(0.62, 0.9, 0.62, 0.22), vec4(0.7, 0.85, 0.7, 0.14), vec4(0.62, 0.92, 0.62, 0.22),
	vec4(0.55, 0.8, 1.0, 0.45), vec4(1.0, 1.0, 1.0, 0.1), vec4(1.0, 1.0, 1.0, 0.06), vec4(1.0, 1.0, 1.0, 0.05),
	vec4(1.0, 1.0, 1.0, 0.05), vec4(1.0, 1.0, 1.0, 0.2), vec4(1.0, 0.96, 0.9, 0.18), vec4(1.0, 1.0, 1.0, 0.08),
	vec4(1.0, 1.0, 1.0, 0.5), vec4(1.0, 1.0, 1.0, 0.72), vec4(1.0, 0.9, 0.7, 0.85));
float sd_round(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float best = 9.0;
	int bi = 0;
	for (int i = 0; i < 15; i++) {
		vec3 d = t.rgb - SRC[i];
		float e = dot(d, d);
		if (e < best) { best = e; bi = i; }
	}
	float fa = 1.0;
	if (fsoft > 0.0) {
		vec2 p = SCREEN_UV * vp - fc;
		float d = fcircle > 0.5 ? length(p) - fhb.x : sd_round(p, fhb, 40.0);
		fa = clamp(-d / fsoft, 0.0, 1.0);
	}
	if (mode == 2) {
		vec4 q = ICE[bi];
		vec3 qc = mix(q.rgb, q.rgb * vec3(0.75, 0.8, 1.0), night * 0.5);
		COLOR = vec4(qc, clamp(q.a * big_a, 0.0, 1.0) * t.a * COLOR.a * fa);
	} else {
		vec3 o = mode == 0 ? MINI[bi] : PAPR[bi];
		if (mode == 0) {
			o = mix(o, o * vec3(0.55, 0.62, 0.9), night * 0.7);
		} else {
			o = mix(o, o * vec3(0.62, 0.68, 0.92), night * 0.55);
		}
		COLOR = vec4(o, t.a * COLOR.a * fa);
	}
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
	if vector and city.get("graph") != null:
		if _layer != null:
			_layer.visible = true
		_draw_vector()
		return
	if _layer != null:
		_layer.visible = false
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


# ---------------------------------------------------------------------------
# Vektor xarita (muzli shisha HUD): yo'llar grafdan, binolar OBB dan, aniq va silliq chiziladi.
# Rasm (map_tex) ishlatilmaydi: kichik xaritada piksellar ko'rinmaydi. Geometriya o'yinchi atrofida
# keshlanadi va faqat ancha siljiganda yangilanadi; har kadr faqat Transform2D * massiv.
# ---------------------------------------------------------------------------
const VIS := 0.62                 # kichik xaritaning so'nmaydigan qismi (diametr ulushi)
const BCELL := 128.0
const ICE := Color(0.62, 0.88, 1.0)
## daraja -> [eni px, oq shaffofligi]
const RANK_W := [[2.0, 0.34], [2.6, 0.48], [3.2, 0.56], [4.2, 0.66], [4.8, 0.72], [6.0, 0.86], [7.0, 0.92]]
var vector := false
var _vc_c := Vector2(INF, INF)
var _vc_r := 0.0
var _vc_e: Array = []             # [PackedVector2Array, rank, markaz, radius]
var _vc_b: Array = []             # [PackedVector2Array, markaz]
var _bgrid := {}
var _bcount := 0
var _vc_gen := 0                  # kesh qayta qurilganda oshadi
var _layer: _Layer = null
var _layer_key := ""
## HUD uslubi beradigan ranglar (bir marta o'rnatiladi; o'zgarsa qatlam qayta quriladi).
var road_col := Color(1, 1, 1)          # yo'l rangi (alfa darajaga qarab ko'paytiriladi)
var bld_col := Color(1, 1, 1, -1.0)     # bino rangi; alfa < 0 bo'lsa standart xira oq
var route_col := ICE                    # navigator yo'li

## Statik qatlam: binolar va yo'llar dunyo koordinatalarida uchburchak massiv sifatida.
class _Layer extends Node2D:
	var tris: Array = []   # [[PackedInt32Array, PackedVector2Array, PackedColorArray], ...]
	func _draw() -> void:
		for t in tris:
			if (t[0] as PackedInt32Array).size() > 0:
				RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), t[0], t[1], t[2])

## Qatlamni kerak bo'lsa qayta quradi: kesh o'zgarsa, masshtab ~15% o'zgarsa yoki tun rangi o'zgarsa.
func _layer_update(k: float, night: float) -> void:
	if _layer == null:
		_layer = _Layer.new()
		_layer.show_behind_parent = true
		_layer.use_parent_material = true
		add_child(_layer)
	var key := "%d|%d|%d|%d|%s|%s" % [_vc_gen, int(big), roundi(log(maxf(k, 0.001)) / log(1.15)), roundi(night * 10.0), road_col.to_html(), bld_col.to_html() + str(bld_col.a < 0.0)]
	if key == _layer_key:
		return
	_layer_key = key
	var t0 := Time.get_ticks_usec()
	var px := 1.0 / maxf(k, 0.0001)      # 1 ekran pikseli dunyo metrlarida
	var tris: Array = []
	if k > 0.16:
		var bc := Color(1, 1, 1, (0.09 if big else 0.13) * (1.0 - 0.3 * night)) if bld_col.a < 0.0 else bld_col
		var bi := PackedInt32Array()
		var bp := PackedVector2Array()
		var bcol := PackedColorArray()
		for b in _vc_b:
			var poly: PackedVector2Array = b[0]
			var tri := Geometry2D.triangulate_polygon(poly) if poly.size() != 4 else PackedInt32Array([0, 1, 2, 0, 2, 3])
			var o := bp.size()
			for q in poly:
				bp.append(q)
				bcol.append(bc)
			for ix in tri:
				bi.append(o + ix)
		tris.append([bi, bp, bcol])
	var wmul := 0.8 if big else 0.85
	var zk := clampf(k / 0.45, 0.75, 1.35) if big else 1.0
	var shade := Color(0.04, 0.06, 0.09, 0.16)
	var sh := [PackedInt32Array(), PackedVector2Array(), PackedColorArray()]
	var wh := [PackedInt32Array(), PackedVector2Array(), PackedColorArray()]
	for e in _vc_e:
		var rk: int = e[1]
		if big and k < 0.22 and rk == 0:
			continue
		var rw: Array = RANK_W[clampi(rk, 0, 6)]
		# yaqinlashtirilganda 3D dagi haqiqiy en (bitta manba: road_graph.carriage_width), uzoqda o'qiladigan minimal en
		var ww: float = maxf(float(rw[0]) * wmul * zk * px, float(e[4]) if e.size() > 4 else 0.0)
		_strip(sh, e[0], ww + 1.6 * px, px, shade)
		_strip(wh, e[0], ww, px, Color(road_col, road_col.a * float(rw[1])))
	tris.append(sh)
	tris.append(wh)
	_layer.tris = tris
	_layer.queue_redraw()
	var ms := float(Time.get_ticks_usec() - t0) / 1000.0
	if ms > 20.0:
		print("MINIMAP qatlam %.0f ms (yo'l %d, bino %d)" % [ms, _vc_e.size(), _vc_b.size()])

## Chiziqni uchburchak tasmaga aylantiradi: o'rtasi to'liq rang, chetida 1 px yumshoq o'tish (antialias).
static func _strip(out: Array, pts: PackedVector2Array, w: float, px: float, col: Color) -> void:
	var n := pts.size()
	if n < 2:
		return
	var idx: PackedInt32Array = out[0]
	var vp: PackedVector2Array = out[1]
	var vc: PackedColorArray = out[2]
	var clear := Color(col, 0.0)
	var h := w * 0.5
	var o := vp.size()
	for i in n:
		var d0 := (pts[i] - pts[i - 1]).normalized() if i > 0 else Vector2.ZERO
		var d1 := (pts[i + 1] - pts[i]).normalized() if i < n - 1 else Vector2.ZERO
		var d := d0 + d1
		if d.length_squared() < 1e-6:
			d = d1 if d1 != Vector2.ZERO else d0
		d = d.normalized()
		var nr := Vector2(-d.y, d.x)
		var ml := 1.0
		if d0 != Vector2.ZERO and d1 != Vector2.ZERO:
			ml = clampf(1.0 / maxf(nr.dot(Vector2(-d0.y, d0.x)), 0.25), 1.0, 3.0)   # burchakda chiziq ingichkalashmasin
		var p := pts[i]
		vp.append(p + nr * (h + px) * ml)
		vp.append(p + nr * h * ml)
		vp.append(p - nr * h * ml)
		vp.append(p - nr * (h + px) * ml)
		vc.append(clear)
		vc.append(col)
		vc.append(col)
		vc.append(clear)
	for i in n - 1:
		var a := o + i * 4
		var b := a + 4
		for j in 3:
			idx.append(a + j)
			idx.append(b + j)
			idx.append(a + j + 1)
			idx.append(a + j + 1)
			idx.append(b + j)
			idx.append(b + j + 1)

func _bld_index() -> void:
	var obbs: Array = city.footprint_obb
	if obbs.size() == _bcount:
		return
	if obbs.size() < _bcount:
		_bgrid.clear()
		_bcount = 0
	for i in range(_bcount, obbs.size()):
		var o: Array = obbs[i]
		var hx: float = float(o[3])
		var hz: float = float(o[4])
		if hx < 2.0 or hz < 2.0:
			continue
		var cx: float = float(o[0])
		var cz: float = float(o[1])
		var cs := cos(float(o[2]))
		var sn := sin(float(o[2]))
		var u := Vector2(cs, sn)
		var v := Vector2(-sn, cs)
		var ce := Vector2(cx, cz)
		var poly := PackedVector2Array([ce + u * hx + v * hz, ce - u * hx + v * hz, ce - u * hx - v * hz, ce + u * hx - v * hz])
		var key := Vector2i(floori(cx / BCELL), floori(cz / BCELL))
		if not _bgrid.has(key):
			_bgrid[key] = []
		(_bgrid[key] as Array).append([poly, ce])
	_bcount = obbs.size()

func _vec_cache(c: Vector2, r: float) -> void:
	if c.distance_to(_vc_c) < r * 0.3 and absf(r - _vc_r) < _vc_r * 0.25:
		return
	_vc_gen += 1
	_vc_c = c
	_vc_r = r
	var rr := r * 1.6
	_vc_e.clear()
	var g = city.graph
	for e in g.edges_near(c, rr):
		var pts: PackedVector2Array = g.e_pts[e]
		var lo := pts[0]
		var hi := pts[0]
		for q in pts:
			lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y))
			hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y))
		_vc_e.append([pts, int(g.e_rank[e]), (lo + hi) * 0.5, (hi - lo).length() * 0.5, g.carriage_width(e)])
	_vc_e.sort_custom(func(a, b): return a[1] < b[1])
	_vc_b.clear()
	_bld_index()
	var k0 := Vector2i(floori((c.x - rr) / BCELL), floori((c.y - rr) / BCELL))
	var k1 := Vector2i(floori((c.x + rr) / BCELL), floori((c.y + rr) / BCELL))
	for x in range(k0.x, k1.x + 1):
		for y in range(k0.y, k1.y + 1):
			var cell = _bgrid.get(Vector2i(x, y))
			if cell != null:
				_vc_b.append_array(cell)

## dunyo -> ekran (mp() bilan bir xil): s = size/2 + R(rot) * (-k) * (p - c)
func _xf() -> Transform2D:
	var k := _scale()
	var c := _center()
	var r := 0.0 if big else rot
	var t := Transform2D(r, Vector2(-k, -k), 0.0, Vector2.ZERO)
	t.origin = size / 2.0 - t.basis_xform(c)
	return t

func _draw_vector() -> void:
	var k := _scale()
	var c := _center()
	var vr := size.length() * 0.5 / k          # ko'rinadigan radius (m)
	if big:
		# katta xarita: kesh ekrandagi hududga qarab (har siljishda emas)
		_vec_cache(c, maxf(vr, 300.0))
	else:
		_vec_cache(c, maxf(vr, 120.0))
	var xf := _xf()
	var night: float = clampf(night_k, 0.0, 1.0)
	# binolar va yo'llar: bitta "qatlam" ga bir marta chiziladi (3 ta chizish), har kadr faqat surilib/buriladi.
	# Oldin har kadr minglab ko'pburchak yangidan yaratilardi: kadr 500 ms gacha, video xotira
	# chegarasi to'lib log GB lab xato bilan to'lardi (Firdavsning kompyuteri, 2026-12-14).
	_layer_update(k, night)
	_layer.transform = xf
	# metro chiziqlari (katta xaritada, ingichka rangli)
	if big and show_metro:
		var st_pos := {}
		for ms in city.metro:
			st_pos[ms[0]] = ms[1]
		for ln in METRO_LINES.slice(3):
			var lp := PackedVector2Array()
			for nm in ln[0]:
				if st_pos.has(nm):
					lp.append(st_pos[nm])
			if lp.size() >= 2:
				draw_polyline(xf * lp, Color(ln[1].r, ln[1].g, ln[1].b, 0.55), 2.5, true)
	# navigator yo'li: muzli ko'k nur
	var path: PackedVector2Array = main.route
	if path.size() >= 2:
		var pts := xf * path
		var rc := Color(1.0, 0.85, 0.1) if main.settings.data.get("colorblind", false) else route_col
		draw_polyline(pts, Color(rc, 0.16), 14.0, true)
		draw_polyline(pts, Color(rc, 0.3), 9.0, true)
		draw_polyline(pts, rc, 4.4, true)
		draw_polyline(pts, Color(1, 1, 1, 0.9), 1.4, true)
	var cen := size / 2.0
	var rr2 := minf(size.x, size.y) * 0.5 * VIS if not big else INF
	# joylar: faqat belgi (nomi katta xaritada sichqoncha ustida, kartada)
	if show_poi:
		for pz in (city.poi_list() if city.has_method("poi_list") else city.POIS):
			var p: Vector2 = pz["pos"]
			var sp: Vector2 = xf * p
			if not big and sp.distance_to(cen) > rr2:
				continue
			if big and not Rect2(Vector2.ZERO, size).grow(-20).has_point(sp):
				continue
			var id: String = pz.get("id", "")
			var shut: bool = closed.has(id)
			var hv: bool = big and hover.get("id", "") == id
			var rad := (19.0 if hv else 16.0) if big else 11.0
			draw_circle(sp, rad + (6.0 if hv else 0.0), Color(1, 1, 1, 0.1) if hv else Color(0, 0, 0, 0))
			draw_circle(sp, rad, Color(0.05, 0.07, 0.1, 0.55 if big else 0.45))
			LineIcons.draw(self, poi_icon(id), sp, (18.0 if hv else 16.0) if big else 14.0, Color(1, 1, 1, 0.45 if shut else 1.0), 1.8)
			if big:
				var pc: Color = pz["col"]
				draw_circle(sp + Vector2(rad * 0.68, rad * 0.68), 3.6, Color(pc, 0.95 if not shut else 0.4))
	# radar kameralar (Radarlar 20, 24): kichik qizil nuqta + kamera belgisi
	if show_poi and main.get("radars") != null and main.radars.graph != null:
		var pc0: Vector3 = main.player_pos()
		var rr3 := 2600.0 if big else 260.0
		for rp in main.radars.map_points(Vector2(pc0.x, pc0.z), rr3):
			var sp2: Vector2 = xf * (rp[0] as Vector2)
			if not big and sp2.distance_to(cen) > rr2:
				continue
			if big and not Rect2(Vector2.ZERO, size).grow(-10).has_point(sp2):
				continue
			var rad2 := 8.0 if big else 6.5
			draw_circle(sp2, rad2, Color(0.75, 0.12, 0.12, 0.85))
			LineIcons.draw(self, "camera", sp2, rad2 * 1.4, Color(1, 1, 1, 0.95), 1.6)
	if big and show_districts:
		var lf := UI.body_font(300)
		# yozuvlar ustma-ust tushmasin: avval tumanlar/dahalar, keyin mahallalar; to'qnashgani tashlanadi
		var order: Array = city.labels.duplicate()
		order.sort_custom(func(a, b): return int(String(a[0]).to_upper().contains("MAHALLA")) < int(String(b[0]).to_upper().contains("MAHALLA")))
		var taken: Array[Rect2] = []
		for lb in order:
			var s3: Vector2 = xf * (lb[1] as Vector2)
			if Rect2(Vector2.ZERO, size).has_point(s3):
				var tt := String(lb[0]).to_upper()
				if zoom < 0.9 and tt.contains("MAHALLA"):
					continue
				var tw := lf.get_string_size(tt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
				var rc := Rect2(s3 - Vector2(tw / 2.0 + 10.0, 14.0), Vector2(tw + 20.0, 24.0))
				var hit := false
				for o in taken:
					if o.intersects(rc):
						hit = true
						break
				if hit:
					continue
				taken.append(rc)
				draw_string(lf, s3 - Vector2(120, 0), tt, HORIZONTAL_ALIGNMENT_CENTER, 240, 15, Color(1, 1, 1, 0.42))
	# manzil: muzli ko'k doira, ichida bayroqcha; kichik xaritada chetga yopishadi
	var tp = main.target
	if tp != null:
		var ts: Vector2 = xf * (tp as Vector2)
		if not big and ts.distance_to(cen) > rr2 - 4.0:
			ts = cen + (ts - cen).normalized() * (rr2 - 4.0)
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 260.0)
		draw_circle(ts, 18.0 + 4.0 * pulse, Color(ICE, 0.18))
		draw_circle(ts, 13.0 if not big else 16.0, ICE)
		LineIcons.draw(self, "flag", ts, 15.0 if not big else 18.0, Color(0.05, 0.13, 0.19), 2.2)
	# militsiya
	for p in main.police.pursuers:
		var bn: Node3D = p["body"]
		var ps: Vector2 = xf * Vector2(bn.position.x, bn.position.z)
		draw_circle(ps, 5.0, Color(1, 0.25, 0.3) if fmod(Time.get_ticks_msec() / 250.0, 2.0) < 1.0 else Color(0.3, 0.5, 1))
	if not big:
		return
	# katta xaritada o'yinchi: oq o'q + yengil ko'k nur; mashina belgisi
	var pp: Vector3 = main.player_pos()
	var pc2: Vector2 = xf * Vector2(pp.x, pp.z)
	for i in 4:
		draw_circle(pc2, 30.0 - i * 6.0, Color(ICE, 0.06))
	var h: float = main.player_heading()
	var f := Vector2(-sin(h), -cos(h))
	var fs := xf.basis_xform(f).normalized()
	arrow(self, pc2, fs, 1.3)
	if main.mode != "car" and main.car != null and not bool(main.state.get("car_locked")):
		var cs: Vector2 = xf * Vector2(main.car.position.x, main.car.position.z)
		draw_circle(cs, 15.0, Color(0.05, 0.07, 0.1, 0.55))
		LineIcons.draw(self, "car", cs, 17.0, Color.WHITE, 1.8)

var night_k := 0.0

## Oq o'q (o'yinchi): f oldinga yo'nalish (ekranda), yumshoq soya bilan.
static func arrow(ci: CanvasItem, c: Vector2, f: Vector2, s := 1.0) -> void:
	var r := Vector2(-f.y, f.x)
	var pts := PackedVector2Array([c + f * 11.0 * s, c - f * 7.5 * s + r * 7.8 * s, c - f * 3.6 * s, c - f * 7.5 * s - r * 7.8 * s])
	var sh := PackedVector2Array()
	for q in pts:
		sh.append(q + Vector2(0, 1.6))
	ci.draw_colored_polygon(sh, Color(0, 0, 0, 0.35))
	ci.draw_colored_polygon(pts, Color.WHITE)

## Joy turi -> chiziqli belgi.
static func poi_icon(id: String) -> String:
	match id:
		"dxm", "police", "post", "notary", "tax", "court", "bank":
			return "gov"
		"sim":
			return "chat"
		"school":
			return "cap"
		"tuning", "dealer", "moyka":
			return "car"
		"fuel":
			return "fuel"
		"hospital", "sport", "pharmacy":
			return "health"
		"home":
			return "pin"
		"choyxona", "somsa", "osh", "kabob", "fastfud", "cafe":
			return "food"
		"kiyim":
			return "shirt"
		"sartarosh", "market", "shop":
			return "bag"
	return "pin"
