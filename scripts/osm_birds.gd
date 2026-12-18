extends Node3D
## Shahar qushlari (mayda detallar 78, 79): kaptarlar trotuar, maydon, masjid va bozor oldida don cho'qiydi,
## chumchuqlar non do'koni / kafe oldida to'kilgan non ushoqlarini teradi. O'yinchi (yoki tez mashina)
## yaqinlashsa qanot qoqib uchib ketadi, keyinroq yana qo'nadi. Modellar kodda yasalgan (internetdan hech narsa yo'q).
## Hammasi 2 ta MultiMesh: kaptarlar va chumchuqlar. Qanot qoqish / bosh cho'qish vertex shaderda.

const RoadGraph = preload("res://scripts/road_graph.gd")
const RANGE := 95.0          # shu masofadagi joylarga qushlar qo'yiladi
const REBUILD := 30.0
const FLEE_R := 8.0          # kamera (piyoda o'yinchi orqasida) shu masofaga kelsa uchadi
const FLEE_CAR_R := 14.0     # tez harakatda (mashinada) shu masofada
const MAX_PIGEON := 90
const MAX_SPARROW := 60
const Y_WALK := 0.22

const SHOP_KINDS := ["bakery", "cafe", "fast_food", "restaurant", "confectionery", "convenience", "supermarket"]
const SQUARE_KINDS := ["place_of_worship", "attraction", "marketplace", "artwork", "memorial", "city_gate"]

var city: Node3D
var graph
var _mm := {}                # "kaptar"/"chumchuq" -> MultiMesh
var _flocks: Array = []      # [{kind, c: Vector2, y, birds: [...], gone_t, crumbs}]
var _center := Vector2(1e9, 1e9)
var _last_focus := Vector2.ZERO
var _speed := 0.0
var _crumb_mmi: MultiMeshInstance3D
var stats := {"birds": 0, "flocks": 0}


func setup(c: Node3D) -> void:
	city = c
	graph = c.graph
	var mat := ShaderMaterial.new()
	mat.shader = _shader()
	for kind in ["kaptar", "chumchuq"]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = _bird_mesh(kind)
		mm.instance_count = MAX_PIGEON if kind == "kaptar" else MAX_SPARROW
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-1e5, -100, -1e5), Vector3(2e5, 1200, 2e5))
		add_child(mi)
		_mm[kind] = mm
	# non ushoqlari: mayda och-sariq bo'lakchalar
	var cm := MultiMesh.new()
	cm.transform_format = MultiMesh.TRANSFORM_3D
	cm.use_colors = true
	var bx := BoxMesh.new()
	bx.size = Vector3(0.025, 0.012, 0.02)
	cm.mesh = bx
	cm.instance_count = 600
	cm.visible_instance_count = 0
	var cmat := StandardMaterial3D.new()
	cmat.vertex_color_use_as_albedo = true
	cmat.roughness = 0.95
	_crumb_mmi = MultiMeshInstance3D.new()
	_crumb_mmi.multimesh = cm
	_crumb_mmi.material_override = cmat
	_crumb_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_crumb_mmi.custom_aabb = AABB(Vector3(-1e5, -100, -1e5), Vector3(2e5, 1200, 2e5))
	add_child(_crumb_mmi)


## Har kadr osm_city dan chaqiriladi.
func update(focus: Vector3, delta: float) -> void:
	if _mm.is_empty() or delta <= 0.0:
		return
	var f := Vector2(focus.x, focus.z)
	var jump := f.distance_to(_last_focus)
	# teleport (yangi o'yin, xarita orqali ko'chish) tezlik emas
	_speed = 0.0 if jump > 20.0 else lerpf(_speed, jump / delta, 0.2)
	_last_focus = f
	if f.distance_to(_center) > REBUILD:
		_center = f
		_rebuild(f)
	_step(f, delta)


# ------------------------------------------------------------------ joylar

func _h(p: Vector2, salt: int) -> int:
	return absi(hash(Vector2i(floori(p.x * 0.5), floori(p.y * 0.5))) + salt)


func _rebuild(f: Vector2) -> void:
	# uzoqlashgan to'dalar olib tashlanadi, yangilari qo'shiladi (bir joy doim bir xil: xesh bo'yicha)
	var keep: Array = []
	var have := {}
	for fl in _flocks:
		if (fl["c"] as Vector2).distance_to(f) < RANGE + 20.0:
			keep.append(fl)
			have[fl["id"]] = true
	_flocks = keep
	var npig := 0
	var nspr := 0
	for fl in _flocks:
		if fl["kind"] == "kaptar":
			npig += (fl["birds"] as Array).size()
		else:
			nspr += (fl["birds"] as Array).size()
	# 1) do'kon / kafe / non do'koni oldida chumchuqlar, maydon va masjid oldida kaptarlar
	var cands: Array = []
	for pz in city.doc["pois"]:
		var p := Vector2(pz["p"][0], pz["p"][1])
		if absf(p.x - f.x) > RANGE or absf(p.y - f.y) > RANGE:
			continue
		var kd: String = pz["kind"]
		if kd in SHOP_KINDS and _h(p, 7) % 100 < 45:
			cands.append(["chumchuq", p, true])
		elif kd in SQUARE_KINDS:
			cands.append(["kaptar", p, false])
		elif kd in ["bakery", "marketplace"]:
			cands.append(["kaptar", p, true])
	# 2) keng trotuarlar bo'ylab kaptarlar (har ~45 m da bir nomzod, xesh bilan ~20%)
	for e in graph.edges_near(f, RANGE):
		var sw: float = graph.e_sw[e]
		if sw < 2.2:
			continue
		var L: float = graph.e_len[e]
		var d := 12.0
		while d < L - 12.0:
			var sp: Array = RoadGraph.sample(graph.e_pts[e], d)
			var q: Vector2 = sp[0]
			var hs := _h(q, e)
			if hs % 100 < 20 and q.distance_to(f) < RANGE:
				var t: Vector2 = sp[1]
				var side := 1.0 if hs % 2 == 0 else -1.0
				var p: Vector2 = q + Vector2(-t.y, t.x) * side * (graph.carriage_width(e) / 2.0 + sw * 0.55)
				cands.append(["kaptar", p, hs % 7 == 0])
			d += 45.0
	# 3) mashhur binolar (masjid, madrasa) old maydoni: kaptarlar to'dasi (vauv 3, Hazrati Imom). Maydon daraxtsiz zona
	#    (_tree_clear) bo'lgani uchun daraxt tekshiruvi o'tkazib yuboriladi
	var lm = city.get("landmarks")
	if lm != null:
		for key in lm.obbs:
			var o: Array = lm.obbs[key]
			var c := Vector2(float(o[0]), float(o[1]))
			if absf(c.x - f.x) > RANGE + 40.0 or absf(c.y - f.y) > RANGE + 40.0:
				continue
			var fr: Array = lm._front(o)
			var dir: Vector2 = fr[0]
			var side := Vector2(-dir.y, dir.x)
			var base: Vector2 = c + dir * (float(fr[2]) * 0.5 + 22.0)   # OBB fasaddan kattaroq: portal oldidagi ochiq maydon
			cands.append(["kaptar", base + side * 4.0, true, true])
			cands.append(["kaptar", base - side * 7.0 + dir * 8.0, false, true])
	for cd in cands:
		var kind: String = cd[0]
		var p0: Vector2 = cd[1]
		var id := "%s_%d_%d" % [kind, int(p0.x), int(p0.y)]
		if have.has(id):
			continue
		var p := p0
		if cd.size() < 4 and (cd[0] == "chumchuq" or cd[2]):
			# do'kon nuqtasi bino ichida bo'ladi: eng yaqin trotuar chetiga
			var nr: Dictionary = graph.nearest_road(p0, 40.0, 1)
			if nr.is_empty():
				continue
			var e: int = nr["edge"]
			var sw: float = graph.e_sw[e]
			if sw < 1.5:
				continue
			var dd: Vector2 = nr["dir"]
			var sd := 1.0 if (p0 - (nr["point"] as Vector2)).dot(Vector2(-dd.y, dd.x)) >= 0.0 else -1.0
			p = (nr["point"] as Vector2) + Vector2(-dd.y, dd.x) * sd * (graph.carriage_width(e) / 2.0 + sw * 0.7)
		if cd.size() < 4 and (city._tree_blocked(p) or city._tree_on_road(p, false)):
			continue
		var n := 0
		var hs := _h(p, 3)
		if kind == "kaptar":
			n = 5 + hs % 9
			if npig + n > MAX_PIGEON:
				continue
			npig += n
		else:
			n = 3 + hs % 5
			if nspr + n > MAX_SPARROW:
				continue
			nspr += n
		var fl_new := _make_flock(id, kind, p, n, cd[2])
		fl_new["gy"] = _ground(p)                # relyef / ko'tarilgan maydon ustida (avval y=0 da, ko'milib qolardi)
		if is_nan(float(fl_new["gy"])):           # tom yoki ayvon ustiga tushdi
			continue
		_flocks.append(fl_new)
		have[id] = true
	_write_crumbs()
	stats["flocks"] = _flocks.size()
	stats["birds"] = npig + nspr


func _make_flock(id: String, kind: String, c: Vector2, n: int, crumbs: bool) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(id)
	var spread := 1.6 if kind == "kaptar" else 0.9
	var birds: Array = []
	for i in n:
		var p := c + Vector2(r.randf_range(-spread, spread), r.randf_range(-spread, spread))
		birds.append({"p": Vector3(p.x, Y_WALK, p.y), "yaw": r.randf() * TAU, "goal": p, "wait": r.randf_range(0.0, 3.0),
			"v": Vector3.ZERO, "ph": r.randf() * TAU, "tone": r.randf_range(0.82, 1.12), "fly": 0.0})
	var cr: Array = []
	if crumbs:
		for i in 14 + r.randi() % 10:
			cr.append(c + Vector2(r.randf_range(-0.7, 0.7), r.randf_range(-0.7, 0.7)))
	return {"id": id, "kind": kind, "c": c, "birds": birds, "state": 0, "gone_t": 0.0, "crumbs": cr, "spread": spread}


func _write_crumbs() -> void:
	var cm := _crumb_mmi.multimesh
	var i := 0
	for fl in _flocks:
		for q in fl["crumbs"]:
			if i >= cm.instance_count:
				break
			var a := float(absi(hash(q)) % 628) / 100.0
			cm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, a), Vector3(q.x, Y_WALK + 0.006 + float(fl.get("gy", 0.0)), q.y)))
			cm.set_instance_color(i, Color(0.86, 0.74, 0.5) if i % 3 else Color(0.95, 0.9, 0.78))
			i += 1
	cm.visible_instance_count = i


# ------------------------------------------------------------------ harakat

func _step(f: Vector2, delta: float) -> void:
	var counts := {"kaptar": 0, "chumchuq": 0}
	var fast := _speed > 6.0
	for fl in _flocks:
		var c: Vector2 = fl["c"]
		var dist := c.distance_to(f)
		if fl["state"] == 0 and dist < (FLEE_CAR_R if fast else FLEE_R) + fl["spread"]:
			fl["state"] = 1
			for b in fl["birds"]:
				var away := Vector2(b["p"].x, b["p"].z) - f
				if away.length() < 0.1:
					away = Vector2(1, 0)
				away = away.normalized().rotated(randf_range(-0.6, 0.6))
				b["v"] = Vector3(away.x * randf_range(2.5, 4.0), randf_range(2.0, 3.2), away.y * randf_range(2.5, 4.0))
				b["fly"] = 1.0
		elif fl["state"] == 1:
			fl["gone_t"] += delta
			if fl["gone_t"] > 6.0:
				fl["state"] = 2
				fl["gone_t"] = 0.0
		elif fl["state"] == 2:
			fl["gone_t"] += delta
			# o'yinchi uzoqlashgach (va biroz vaqt o'tgach) yana qo'nadi
			if fl["gone_t"] > 20.0 and dist > 28.0:
				var fresh := _make_flock(fl["id"], fl["kind"], c, (fl["birds"] as Array).size(), false)
				fl["birds"] = fresh["birds"]
				fl["state"] = 0
		if fl["state"] == 2:
			continue
		var mm: MultiMesh = _mm[fl["kind"]]
		for b in fl["birds"]:
			if fl["state"] == 0:
				_walk(b, fl, delta)
			else:
				var v: Vector3 = b["v"]
				v.y += 1.6 * delta
				v.x *= 1.0 + 0.25 * delta
				v.z *= 1.0 + 0.25 * delta
				b["v"] = v
				b["p"] += v * delta
				b["yaw"] = lerp_angle(b["yaw"], atan2(v.x, v.z), 6.0 * delta)
			var i: int = counts[fl["kind"]]
			if i >= mm.instance_count:
				break
			var sc: float = b["tone"] * 0.06 + 0.97
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, b["yaw"]).scaled(Vector3(sc, sc, sc)), (b["p"] as Vector3) + Vector3(0.0, float(fl.get("gy", 0.0)), 0.0)))
			mm.set_instance_color(i, Color(b["tone"], b["tone"], b["tone"]))
			var peck := 1.0 if fl["state"] == 0 and b["wait"] > 0.0 else 0.0
			mm.set_instance_custom_data(i, Color(b["fly"], b["ph"], peck, 0.0))
			counts[fl["kind"]] = i + 1
	for kind in _mm:
		(_mm[kind] as MultiMesh).visible_instance_count = counts[kind]


func _walk(b: Dictionary, fl: Dictionary, delta: float) -> void:
	if b["wait"] > 0.0:
		b["wait"] -= delta
		if b["wait"] <= 0.0:
			var c: Vector2 = fl["c"]
			var s: float = fl["spread"]
			b["goal"] = c + Vector2(randf_range(-s, s), randf_range(-s, s))
		return
	var p := Vector2(b["p"].x, b["p"].z)
	var g: Vector2 = b["goal"]
	var to := g - p
	var sp := 0.32 if fl["kind"] == "kaptar" else 0.55
	if to.length() < 0.05:
		b["wait"] = randf_range(0.8, 3.5)
		return
	var stepv := to.normalized() * minf(sp * delta, to.length())
	# kaptar yurganda bosh oldinga-orqaga: harakat "qadamlab" (tebranuvchi tezlik)
	stepv *= 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.012 + b["ph"])
	p += stepv
	b["p"] = Vector3(p.x, Y_WALK, p.y)
	b["yaw"] = lerp_angle(b["yaw"], atan2(to.x, to.y), 8.0 * delta)


# ------------------------------------------------------------------ model

## Qush modeli: UV.x qism belgisi (0 tana, 1 bosh, 2 chap qanot, 3 o'ng qanot), rang vertex rangida.
## Old tomoni +Z. Kaptar ~0.33 m, chumchuq ~0.15 m.
var _k := 1.0
func _bird_mesh(kind: String) -> ArrayMesh:
	var k := 1.0 if kind == "kaptar" else 0.48
	_k = k
	var body: Color
	var head: Color
	var wing: Color
	var bar: Color
	var belly: Color
	var neck: Color
	if kind == "kaptar":
		body = Color(0.5, 0.53, 0.58); head = Color(0.4, 0.42, 0.48); wing = Color(0.62, 0.65, 0.7)
		bar = Color(0.2, 0.21, 0.24); belly = Color(0.56, 0.58, 0.63); neck = Color(0.32, 0.45, 0.4)
	else:
		body = Color(0.5, 0.38, 0.26); head = Color(0.45, 0.42, 0.4); wing = Color(0.56, 0.42, 0.28)
		bar = Color(0.22, 0.15, 0.1); belly = Color(0.74, 0.7, 0.62); neck = Color(0.25, 0.2, 0.18)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# tana: ellipsoid
	_ellipsoid(st, Vector3(0, 0.11, -0.01) * k, Vector3(0.068, 0.062, 0.125) * k, body, belly, 0.0, 10, 7)
	# bo'yin (kaptarda yashil-binafsha tovlanadi)
	_ellipsoid(st, Vector3(0, 0.155, 0.075) * k, Vector3(0.042, 0.05, 0.045) * k, neck, neck.lightened(0.15), 1.0, 8, 5)
	# bosh va tumshuq
	_ellipsoid(st, Vector3(0, 0.195, 0.105) * k, Vector3(0.034, 0.033, 0.04) * k, head, head, 1.0, 8, 5)
	var bk := Color(0.25, 0.2, 0.18) if kind == "kaptar" else Color(0.3, 0.27, 0.22)
	_cone(st, Vector3(0, 0.19, 0.142) * k, Vector3(0, 0.186, 0.172) * k, 0.008 * k, bk, 1.0)
	# ko'zlar
	for sd in [-1.0, 1.0]:
		_ellipsoid(st, Vector3(sd * 0.027, 0.2, 0.115) * k, Vector3(0.006, 0.006, 0.006) * k, Color(0.9, 0.45, 0.1) if kind == "kaptar" else Color(0.05, 0.05, 0.05), Color(0.05, 0.03, 0.02), 1.0, 5, 3)
	# dum: yassi pona
	var tc := bar if kind == "kaptar" else body.darkened(0.2)
	_quad(st, Vector3(-0.03, 0.1, -0.12) * k, Vector3(0.03, 0.1, -0.12) * k, Vector3(0.045, 0.085, -0.24) * k, Vector3(-0.045, 0.085, -0.24) * k, body, tc, 0.0)
	# oyoqlar
	var leg := Color(0.75, 0.3, 0.3) if kind == "kaptar" else Color(0.45, 0.35, 0.3)
	for sd in [-1.0, 1.0]:
		_cone(st, Vector3(sd * 0.022, 0.06, 0.0) * k, Vector3(sd * 0.024, 0.0, 0.012) * k, 0.006 * k, leg, 0.0)
	# qanotlar: yoyilgan holatda modellanadi (yelka x=0.045), shader yig'ilgan holatga keltiradi
	for sd in [-1.0, 1.0]:
		var part := 2.0 if sd < 0 else 3.0
		var pts := [Vector3(0.045, 0.14, 0.06), Vector3(0.2, 0.145, 0.03), Vector3(0.32, 0.14, -0.04),
			Vector3(0.3, 0.14, -0.1), Vector3(0.16, 0.14, -0.1), Vector3(0.045, 0.14, -0.07)]
		var cols := [wing, wing, bar, bar, bar if kind == "kaptar" else wing.darkened(0.15), wing]
		for j in [[0, 1, 5], [1, 4, 5], [1, 2, 4], [2, 3, 4]]:
			var tri: Array = j
			if sd < 0:
				tri = [j[0], j[2], j[1]]
			for vi in tri:
				var v: Vector3 = pts[vi]
				st.set_color(cols[vi])
				st.set_uv(Vector2(part, _k))
				st.set_normal(Vector3(0, 1, 0))
				st.add_vertex(Vector3(v.x * sd, v.y, v.z) * k)
	return st.commit()


func _ellipsoid(st: SurfaceTool, c: Vector3, r: Vector3, top: Color, bot: Color, part: float, seg: int, rings: int) -> void:
	var pt := func(i: int, j: int) -> Array:
		var th := PI * float(j) / float(rings)
		var ph := TAU * float(i) / float(seg)
		var n := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
		return [c + n * r, n, top.lerp(bot, clampf(0.5 - n.y * 0.8, 0.0, 1.0))]
	for j in rings:
		for i in seg:
			var a: Array = pt.call(i, j)
			var b: Array = pt.call(i + 1, j)
			var cc: Array = pt.call(i + 1, j + 1)
			var d: Array = pt.call(i, j + 1)
			for v in [a, cc, b, a, d, cc]:
				st.set_color(v[2])
				st.set_uv(Vector2(part, _k))
				st.set_normal(v[1])
				st.add_vertex(v[0])


func _cone(st: SurfaceTool, a: Vector3, b: Vector3, r: float, col: Color, part: float) -> void:
	var ax := (b - a).normalized()
	var u := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var w := ax.cross(u)
	for i in 5:
		var a0 := TAU * i / 5.0
		var a1 := TAU * (i + 1) / 5.0
		var p0 := a + (u * cos(a0) + w * sin(a0)) * r
		var p1 := a + (u * cos(a1) + w * sin(a1)) * r
		var n := (u * cos(a0 + 0.6) + w * sin(a0 + 0.6))
		for v in [p0, p1, b]:
			st.set_color(col)
			st.set_uv(Vector2(part, _k))
			st.set_normal(n)
			st.add_vertex(v)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, c0: Color, c1: Color, part: float) -> void:
	for pair in [[a, c0], [c, c1], [b, c0], [a, c0], [d, c1], [c, c1]]:
		st.set_color(pair[1])
		st.set_uv(Vector2(part, _k))
		st.set_normal(Vector3.UP)
		st.add_vertex(pair[0])


func _shader() -> Shader:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
varying vec3 col;
void vertex() {
	float part = UV.x;
	float fly = INSTANCE_CUSTOM.x;
	float ph = INSTANCE_CUSTOM.y;
	float peck = INSTANCE_CUSTOM.z;
	col = COLOR.rgb;
	vec3 v = VERTEX;
	float k = UV.y;
	if (part > 1.5) {
		float sd = part < 2.5 ? -1.0 : 1.0;
		// yig'ilgan: qanot tana yonida orqaga qarab yotadi
		float ax = abs(v.x);
		vec3 folded = vec3(sd * (0.05 * k + ax * 0.06), v.y + 0.005 * k - ax * 0.06, v.z - ax * 0.55);
		// yoyilgan: yelka atrofida qoqiladi
		float a = sd * (0.15 + 0.85 * sin(TIME * 21.0 + ph));
		vec3 piv = vec3(sd * 0.045 * k, v.y, 0.0);
		vec3 q = v - piv;
		vec3 spread = piv + vec3(q.x * cos(a) - q.y * sin(a), q.x * sin(a) + q.y * cos(a), q.z);
		v = mix(folded, spread, fly);
	} else if (part > 0.5) {
		// bosh cho'qish: bo'yin atrofida pastga egiladi
		float s = sin(TIME * 2.6 + ph * 3.0);
		float a = peck * pow(max(s, 0.0), 6.0) * 1.1 + (1.0 - peck) * (1.0 - fly) * 0.08 * sin(TIME * 9.0 + ph);
		vec3 piv = vec3(0.0, 0.12, 0.03) * k;
		vec3 q = v - piv;
		v = piv + vec3(q.x, q.y * cos(a) - q.z * sin(a), q.y * sin(a) + q.z * cos(a));
	}
	VERTEX = v;
}
void fragment() {
	ALBEDO = col;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
}
"""
	return sh


## Yer balandligi: landmark maydoni sirti, bo'lmasa to'qnashuvli sirt (ko'tarilgan landmark maydoni, relyef) bo'yicha, bo'lmasa Terrain.h.
## Tom yoki ayvon ustiga tushsa (ostida yana sirt bor) NAN. Faqat to'da yasalganda chaqiriladi (kamdan-kam).
func _ground(p: Vector2) -> float:
	var th := Terrain.h(p.x, p.y)
	var lm = city.get("landmarks")
	if lm != null:
		var pt: float = lm.plaza_top(p)
		if not is_nan(pt):
			return pt - 0.2
	if not is_inside_tree():
		return th
	var ss := get_world_3d().direct_space_state
	var hit := ss.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, th + 60.0, p.y), Vector3(p.x, th - 60.0, p.y)))
	if hit.is_empty():
		return th
	var y1 := float((hit["position"] as Vector3).y)
	var below := ss.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, y1 - 0.3, p.y), Vector3(p.x, th - 60.0, p.y)))
	if not below.is_empty() and y1 - float((below["position"] as Vector3).y) > 2.5:
		return NAN
	return y1 - 0.2                              # Y_WALK (0.22) trotuar balandligi uchun edi: sirt ustida 2 sm
