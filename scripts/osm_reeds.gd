extends RefCounted
## Kanal qirg'og'idagi qamish va qo'g'a to'plari (suv chizig'ida). Model ham, rang ham kodda: internetdan hech narsa yo'q.
const RoadGraph = preload("res://scripts/road_graph.gd")

static func reed_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for k in 26:
		var a := TAU * k / 26.0 + rng.randf_range(-0.25, 0.25)
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x)
		var h := rng.randf_range(0.6, 1.5)
		var lean := rng.randf_range(0.08, 0.35) * h
		var base := d * rng.randf_range(0.0, 0.3)
		var w := rng.randf_range(0.02, 0.04)
		var p := [base]
		for s in [0.4, 0.75, 1.0]:
			p.append(base + d * lean * s * s + Vector3(0, h * s, 0))
		for s in 3:
			var w0: float = w * (1.0 - s / 3.0)
			var w1: float = w * (1.0 - (s + 1) / 3.0)
			var v0: float = [0.0, 0.4, 0.75][s]
			var v1: float = [0.4, 0.75, 1.0][s]
			var q := [p[s] - side * w0, p[s] + side * w0, p[s + 1] + side * w1, p[s + 1] - side * w1]
			var u := [Vector2(0, v0), Vector2(1, v0), Vector2(1, v1), Vector2(0, v1)]
			for i in [0, 1, 2, 0, 2, 3]:
				st.set_uv(u[i]); st.set_normal(Vector3.UP); st.add_vertex(q[i])
	# 3 ta qo'g'a poyasi: ingichka poya + jigarrang boshcha (UV.x = 2 => boshcha rangi)
	for k in 3:
		var a := rng.randf_range(0.0, TAU)
		var base := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.12)
		var h := rng.randf_range(1.2, 1.7)
		var top := base + Vector3(rng.randf_range(-0.08, 0.08), h, rng.randf_range(-0.08, 0.08))
		var sd := Vector3(0.006, 0, 0.006)
		for q in [[base - sd, base + sd, top + sd, top - sd]]:
			for i in [0, 1, 2, 0, 2, 3]:
				st.set_uv(Vector2(0.5, [0.0, 0.0, 0.95, 0.95][i])); st.set_normal(Vector3.UP); st.add_vertex(q[i])
		var c := top - Vector3(0, 0.12, 0)
		for j in 6:
			var a0 := TAU * j / 6.0; var a1 := TAU * (j + 1) / 6.0
			var r0 := Vector3(cos(a0), 0, sin(a0)) * 0.018; var r1 := Vector3(cos(a1), 0, sin(a1)) * 0.018
			var q2 := [c + r0, c + r1, c + r1 + Vector3(0, 0.16, 0), c + r0 + Vector3(0, 0.16, 0)]
			for i in [0, 1, 2, 0, 2, 3]:
				st.set_uv(Vector2(2.0, 0.97)); st.set_normal((r0 + r1).normalized()); st.add_vertex(q2[i])
	return st.commit()


## Qamish o'sadigan joylar: kanal chizig'i bo'ylab 0.9 m qadam; 9 m li bo'laklarning ~40 % ida to'p bor
## (qamish yamoq-yamoq o'sadi, butun kanal bo'ylab bir tekis emas). off = o'qdan suv chizig'igacha masofa.
static func spots(line: PackedVector2Array, off: float, y: float, seed: int, skip: Callable) -> Array:
	var out := []
	for sd in [-1.0, 1.0]:
		var P: PackedVector2Array = RoadGraph.offset_line(line, sd * off)
		var acc := 0.0
		for i in P.size() - 1:
			var a := P[i]
			var b := P[i + 1]
			var L := a.distance_to(b)
			var n := int(L / 0.9)
			for k in n:
				var t := (k + 0.5) / n
				var p := a.lerp(b, t)
				var s := acc + L * t
				var patch := _h(Vector2(floorf(s / 9.0), sd * 7.0 + seed))
				if patch > 0.4:
					continue
				var r := _h(p * 1.7)
				if r > 0.85 or skip.call(p):
					continue
				var dir := (b - a).normalized()
				var nrm: Vector2 = Vector2(-dir.y, dir.x) * sd
				p += nrm * (r - 0.35) * 0.5          # suvga/qirg'oqqa ozgina siljish
				var sc := 0.8 + 0.6 * _h(p * 3.1)
				var tf := Transform3D(Basis(Vector3.UP, r * 40.0).scaled(Vector3(sc, sc * (0.85 + 0.3 * patch * 2.5), sc)),
					Vector3(p.x, y + (Terrain.h(p.x, p.y) if Terrain.on else 0.0), p.y))
				out.append(tf)
			acc += L
	return out


static func _h(p: Vector2) -> float:
	return fposmod(sin(p.dot(Vector2(12.9898, 78.233))) * 43758.5453, 1.0)


static func build(parent: Node3D, tfs: Array) -> void:
	if tfs.is_empty():
		return
	var mesh := reed_mesh()
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = SeasonGLSL.inject(SHADER)
	# 128 m li kataklarga bo'linadi: visibility_range AABB markazidan o'lchanadi, bitta katta MultiMesh hech ko'rinmasdi
	var cells := {}
	for tf in tfs:
		var key := Vector2i(floori(tf.origin.x / 128.0), floori(tf.origin.z / 128.0))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(tf)
	for key in cells:
		var arr: Array = cells[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = arr.size()
		for i in arr.size():
			var t: Transform3D = arr[i]
			mm.set_instance_transform(i, t)
			var r := _h(Vector2(t.origin.x, t.origin.z) * 0.37)
			# ba'zi to'plar yashil, ba'zilari qurigan somon rang
			mm.set_instance_color(i, Color(r, _h(Vector2(r, 3.3)), 0.0))
		var mi := MultiMeshInstance3D.new()
		mi.name = "Reeds"
		mi.set_meta("qa_waterline", true)   # defect hunter: suv chizig'ida turadi, "ko'milgan" emas
		mi.multimesh = mm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 260.0
		mi.material_override = m
		parent.add_child(mi)


const SeasonGLSL = preload("res://scripts/season_glsl.gd")
const SHADER := """
shader_type spatial;
render_mode cull_disabled;
varying float hv;
varying float head;
varying vec3 tint;
void vertex() {
	hv = UV.y;
	head = step(1.5, UV.x);
	vec3 o = MODEL_MATRIX[3].xyz;
	// shamol: tepasi ko'proq, har to'p o'z fazasida
	float ph = TIME * 1.4 + o.x * 0.21 + o.z * 0.17;
	float sw = (sin(ph) * 0.6 + sin(ph * 2.3 + 1.0) * 0.25) * 0.09 * hv * hv;
	VERTEX.x += sw;
	VERTEX.z += sw * 0.5;
	vec3 green = mix(vec3(0.16, 0.22, 0.07), vec3(0.24, 0.27, 0.1), COLOR.g);
	vec3 dry = mix(vec3(0.42, 0.37, 0.22), vec3(0.34, 0.3, 0.18), COLOR.g);
	tint = mix(green, dry, smoothstep(0.55, 0.9, COLOR.r));
}
void fragment() {
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	vec3 c = tint * mix(0.55, 1.1, hv);
	c = mix(c, vec3(0.3, 0.18, 0.09), head);
	// pastki 15 sm: loy yuqi
	c = mix(vec3(0.2, 0.17, 0.11), c, smoothstep(0.0, 0.12, hv) * (1.0 - head) + head);
	c = season_tint(c, 1.0 - head) * (1.0 - 0.25 * wetness);
	ALBEDO = c;
	BACKLIGHT = c * 0.35 * (1.0 - head);
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
}
"""
