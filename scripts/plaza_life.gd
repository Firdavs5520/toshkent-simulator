extends Node3D
## Hazrati Imom maydonida hayot (vauv 13): ziyoratchilar maydon toshida sekin yuradi, to'xtab atrofga qaraydi,
## keksalar o'rindiqda suhbatlashadi, bolalar ota-onasi yonida. Faqat kamera yaqin bo'lsa ishlaydi.
## Odamlar trotuar grafiga bog'liq emas (osm_peds faqat ko'cha trotuarlarida yuradi, maydonda hech kim yo'q edi).

const Humanoid = preload("res://scripts/humanoid.gd")
const NEAR := 260.0          # kamera shundan uzoq bo'lsa yashirinadi va hisoblanmaydi
const WALKERS := 20
const FRONT := Vector2(0.955, -0.293)   # masjid old tomoni (sharq): orqadagi bog'ga emas, maydonga
const WALK_ANIM_SPD := 1.3   # Walk klipining o'z tezligi (m/s): oyoq sirpanmasin

var main
var C := Vector3.ZERO
var rect := Rect2()          # sharqdagi katta tosh maydon (osm_city.PLAZA_RECTS)
var people: Array = []       # {node, st, to, spd, t}
var _rng := RandomNumberGenerator.new()
var _raining := false
var _smokes: Array[GPUParticles3D] = []
var _smoke_t := 0.0
const SMOKES := 3            # eng yaqin yonayotgan tandirlar (vauv 16)

func setup(m, c: Vector3) -> void:
	main = m
	C = c
	_rng.seed = 1406
	for pr in main.city.PLAZA_RECTS:
		if String(pr["id"]) == "hast_imom":
			rect = pr["r"]
	# o'rindiqdagi keksalar
	var benches: Array = []
	var all_b: Array = main.city.get("plaza_bench_xf") if main.city.get("plaza_bench_xf") != null else []
	for xf in all_b:
		if rect.grow(2.0).has_point(Vector2((xf as Transform3D).origin.x, (xf as Transform3D).origin.z)):
			benches.append(xf)
	benches.shuffle()
	for i in mini(3, benches.size()):
		_sitter(benches[i])
	for i in WALKERS:
		var p := _free_point()
		if p == Vector3.INF:
			continue
		var kid := i % 5 == 4
		var n := _person(kid, false)
		n.position = p
		n.rotation.y = _rng.randf() * TAU
		people.append({"node": n, "st": "idle", "to": p, "spd": _rng.randf_range(0.85, 1.25) * (0.8 if kid else 1.0),
			"t": _rng.randf_range(0.5, 6.0)})
		Humanoid.play(n, "Idle")

func _person(kid: bool, old: bool) -> Node3D:
	# haqiqiy kiyimli modellar (Mixamo): kerakli yosh chiqquncha qayta tanlanadi
	var lk: Array = Humanoid.random_look(_rng)
	for k in 40:
		var oo: Dictionary = lk[4]
		if (not kid or bool(oo.get("kid", false))) and (not old or (int(oo.get("age", 1)) == 2 and not bool(oo.get("female", false)))) \
				and (kid or old or not bool(oo.get("kid", false))):
			break
		lk = Humanoid.random_look(_rng)
	var o: Dictionary = lk[4]
	if not o.has("char") and not bool(o.get("female", false)) and float(o.get("hair_len", 0.0)) < 0.05 and not o.has("hat"):
		o["hair_len"] = 0.15                               # kal odam bo'lmasin (12-16 fikri)
	var n := Humanoid.build(lk[0], lk[1], lk[2], lk[3], o)
	add_child(n)
	return n

func _sitter(xf: Transform3D) -> void:
	var n := _person(false, true)
	var f := xf.basis.z.normalized()
	var p := xf.origin + f * 0.12
	p.y = _ground(Vector2(p.x, p.z)) + 0.02
	n.position = p
	n.rotation.y = atan2(f.x, f.z)
	Humanoid.play(n, ["M_SitTalk", "M_SitLaugh", "M_Sit"][_rng.randi() % 3])

## Maydon yuzasining balandligi (landmark plitasi, bo'lmasa yer).
func _ground(q: Vector2) -> float:
	var lm = main.city.get("landmarks")
	if lm != null:
		var y: float = lm.plaza_top(q)
		if not is_nan(y):
			return y + 0.2
	return Terrain.h(q.x, q.y) + 0.22

## Yurish mumkin bo'lgan nuqta: katta maydon yoki masjid oldi, ustida bino/devor yo'q.
func _ok(q: Vector2) -> bool:
	var in_rect := rect.grow(-3.0).has_point(q)
	var front := Vector2(C.x, C.z).distance_to(q) < 70.0 and (q - Vector2(C.x, C.z)).dot(FRONT) > 18.0 and main.city.landmarks != null and not is_nan(main.city.landmarks.plaza_top(q))
	if not (in_rect or front):
		return false
	if not front:    # masjid oldi landmark toshi bilan qoplangan, OSM parki uning ostida qoladi
		for poly in main.city.plaza_lawns:
			if Geometry2D.is_point_in_polygon(q, poly):
				return false
	var g := _ground(q)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(Vector3(q.x, g + 30.0, q.y), Vector3(q.x, g - 1.0, q.y)))
	return hit.is_empty() or (hit["position"] as Vector3).y < g + 0.8

func _free_point() -> Vector3:
	for k in 30:
		var q: Vector2
		if rect.size.x > 1.0 and _rng.randf() < 0.35:
			q = Vector2(_rng.randf_range(rect.position.x, rect.end.x), _rng.randf_range(rect.position.y, rect.end.y))
		else:
			q = Vector2(C.x, C.z) + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(20.0, 65.0)
		if _ok(q):
			return Vector3(q.x, _ground(q), q.y)
	return Vector3.INF

## Hozirgi joydan 8-40 m nariroqdagi bo'sh nuqta (uzoq sakrashlar yo'q, yo'l tekshiruvi oson o'tadi).
func _near_point(from: Vector3) -> Vector3:
	for k in 12:
		var q := Vector2(from.x, from.z) + Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(8.0, 40.0)
		if _ok(q):
			return Vector3(q.x, _ground(q), q.y)
	return Vector3.INF

## Hovlidagi tandirdan ingichka tutun (vauv 16): kameraga eng yaqin 3 ta "yonayotgan" tandir (har ikkitadan biri).
func _tandir_smoke() -> void:
	var kit = main.city.get("kit")
	if kit == null:
		return
	var cp := Vector2(main.cam.global_position.x, main.cam.global_position.z)
	var best: Array = []
	kit.tandir_mx.lock()
	for q: Vector2 in kit.tandirs:
		var d := q.distance_to(cp)
		if d < 220.0 and (int(q.x * 7.0 + q.y * 13.0) & 1) == 0:
			best.append([d, q])
	kit.tandir_mx.unlock()
	best.sort_custom(func(a, b): return a[0] < b[0])
	var wet: bool = _raining
	for i in SMOKES:
		if i >= _smokes.size():
			_smokes.append(_smoke_node())
		var sm: GPUParticles3D = _smokes[i]
		sm.emitting = i < best.size() and not wet
		if i < best.size():
			var q: Vector2 = best[i][1]
			sm.global_position = Vector3(q.x, Terrain.h(q.x, q.y) + 1.15, q.y)

func _smoke_node() -> GPUParticles3D:
	var sm := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 8.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 0.9
	pm.gravity = Vector3(0.35, 0.15, 0.12)   # yengil shamol
	pm.damping_min = 0.1
	pm.damping_max = 0.2
	pm.scale_min = 0.5
	pm.scale_max = 0.9
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.35))
	sc.add_point(Vector2(1, 1.0))
	var st := CurveTexture.new()
	st.curve = sc
	pm.scale_curve = st
	var al := Gradient.new()
	al.set_color(0, Color(1, 1, 1, 0.0))
	al.add_point(0.15, Color(1, 1, 1, 1.0))
	al.set_color(al.get_point_count() - 1, Color(1, 1, 1, 0.0))
	var at := GradientTexture1D.new()
	at.gradient = al
	pm.color_ramp = at
	sm.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(1.6, 1.6)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.82, 0.8, 0.16)
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 1, 1, 1))
	gr.set_color(1, Color(1, 1, 1, 0))
	gt.gradient = gr
	mat.albedo_texture = gt
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.disable_receive_shadows = true
	qm.material = mat
	sm.draw_pass_1 = qm
	sm.amount = 18
	sm.lifetime = 7.0
	sm.visibility_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 14, 12))
	add_child(sm)
	return sm

## Yomg'irda (vauv 21) ko'pchilik soyabon ochadi, tinsa yopadi (pedestrians.gd bilan bir xil kliplar).
func _rain(on: bool) -> void:
	if on == _raining:
		return
	_raining = on
	for p in people:
		var n: Node3D = p["node"]
		if on and _rng.randf() < 0.75:
			n.set_meta("umb_prev", [n.get_meta("walk", "Walk"), n.get_meta("walk_k", 1.0), n.get_meta("idle", "Idle")])
			n.set_meta("walk", "O_SoyabonWalk")
			n.set_meta("walk_k", 0.95)
			n.set_meta("idle", "O_SoyabonTur")
			Humanoid.prop(n, "umbrella", true)
		elif not on and n.has_meta("umb_prev"):
			var pv: Array = n.get_meta("umb_prev")
			n.set_meta("walk", pv[0])
			n.set_meta("walk_k", pv[1])
			n.set_meta("idle", pv[2])
			n.remove_meta("umb_prev")
			Humanoid.prop(n, "", false)
		else:
			continue
		if p["st"] == "walk":
			Humanoid.play(n, "Walk", float(p["spd"]) / WALK_ANIM_SPD)
		else:
			Humanoid.play(n, "Idle")

## Yo'lda bino yoki o'rindiq yo'qmi (har 3 m da tekshiriladi).
func _path_ok(a: Vector3, b: Vector3) -> bool:
	var n := int(a.distance_to(b) / 3.0)
	for i in range(1, n):
		var q := Vector2(a.x, a.z).lerp(Vector2(b.x, b.z), float(i) / float(n))
		if not _ok(q):
			return false
	return true

func _process(delta: float) -> void:
	if main == null or main.cam == null:
		return
	var near: bool = main.cam.global_position.distance_to(C) < NEAR + rect.size.x
	if visible != near:
		visible = near
	if not near:
		return
	_rain(main.weather != null and main.weather.weather == "Yomg'ir")
	_smoke_t -= delta
	if _smoke_t <= 0.0:
		_smoke_t = 2.0
		_tandir_smoke()
	for p in people:
		var n: Node3D = p["node"]
		if p["st"] == "idle":
			p["t"] -= delta
			if p["t"] <= 0.0:
				var to := _near_point(n.position)
				if to != Vector3.INF and to.distance_to(n.position) > 6.0 and to.distance_to(n.position) < 80.0 and _path_ok(n.position, to):
					p["to"] = to
					p["st"] = "walk"
					Humanoid.play(n, "Walk", float(p["spd"]) / WALK_ANIM_SPD)
				else:
					p["t"] = 0.5
			continue
		var d: Vector3 = p["to"] - n.position
		d.y = 0.0
		var dist := d.length()
		if dist < 0.4:
			p["st"] = "idle"
			p["t"] = _rng.randf_range(3.0, 10.0)
			Humanoid.play(n, "Idle")
			continue
		var dir := d / dist
		n.rotation.y = lerp_angle(n.rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 4.0))
		var step := minf(dist, float(p["spd"]) * delta)
		var np := n.position + Vector3(sin(n.rotation.y), 0.0, cos(n.rotation.y)) * step
		np.y = _ground(Vector2(np.x, np.z))
		n.position = np
