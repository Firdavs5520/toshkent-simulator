extends Node3D
## 3D o't tuplari: kamera atrofida S x S m maydonda MultiMesh, shamolda tebranadi.
## Tuplar dunyoga bog'langan (kamera yurganda suzmaydi): har nusxa shaderda kamera atrofiga "o'ralib" qo'yiladi
## (mod S), qayerda o'sishi va quruqligi assets/city/shx_grass.bin dan (tools/osm/build_grass_mask.py),
## balandligi Terrain dan. CPU har kadr faqat bitta uniform (kamera joyi) yozadi: qotish yo'q.

const SeasonGLSL = preload("res://scripts/season_glsl.gd")
const MASK := "res://assets/city/shx_grass.bin"
const S := 40.0          # maydon tomoni, m
const PER_M2 := 8.0      # eng zich joyda tup / m2
const FADE_R := 19.0     # shu radiusda so'nib yo'qoladi (maydon chegarasi ko'rinmasin)

const LIT_S := 30.0     # mayda narsalar maydoni, m
const LIT_FADE := 14.0

var _mats: Array[ShaderMaterial] = []
## World polygons with no grass or litter (paved landmark squares and paths); osm_landmarks fills it before setup().
static var clears: Array[PackedVector2Array] = []


## Fayl yo'q bo'lsa false (o't chiqmaydi).
func setup() -> bool:
	if not FileAccess.file_exists(MASK):
		return false
	var raw := FileAccess.get_file_as_bytes(MASK).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	if raw.size() < 24:
		return false
	var x0 := raw.decode_float(0)
	var z0 := raw.decode_float(4)
	var cell := raw.decode_float(8)
	var nx := raw.decode_s32(16)
	var nz := raw.decode_s32(20)
	var mask := Image.create_from_data(nx, nz, false, Image.FORMAT_RGB8, raw.slice(24))
	for q in clears:
		var r := Rect2(q[0], Vector2.ZERO)
		for v in q:
			r = r.expand(v)
		for j in range(maxi(0, int((r.position.y - z0) / cell)), mini(nz, int((r.end.y - z0) / cell) + 1)):
			for i in range(maxi(0, int((r.position.x - x0) / cell)), mini(nx, int((r.end.x - x0) / cell) + 1)):
				if Geometry2D.is_point_in_polygon(Vector2(x0 + (i + 0.5) * cell, z0 + (j + 0.5) * cell), q):
					var c := mask.get_pixel(i, j)
					mask.set_pixel(i, j, Color(0.0, c.g, c.b))
	var base := ShaderMaterial.new()
	base.shader = _shader()
	base.set_shader_parameter("mask", ImageTexture.create_from_image(mask))
	base.set_shader_parameter("mrect", Vector4(x0, z0, cell * nx, cell * nz))
	if Terrain.on:
		var him := Image.create_from_data(Terrain.nx, Terrain.nz, false, Image.FORMAT_RF, Terrain.hs.to_byte_array())
		base.set_shader_parameter("hmap", ImageTexture.create_from_image(him))
		# tekstura teksel markazi = (i + 0.5) katak, Terrain.h esa i nuqtada: yarim katakka suriladi (aks holda 5 m siljib, 10+ sm xato)
		base.set_shader_parameter("hrect", Vector4(Terrain.x0 - Terrain.cell * 0.5, Terrain.z0 - Terrain.cell * 0.5, Terrain.cell * Terrain.nx, Terrain.cell * Terrain.nz))
		base.set_shader_parameter("hon", 1.0)
	_field(base, _tuft(), S, PER_M2, FADE_R, 0, Color(), Color(), 91)
	# mayda narsalar (yer yuzida yotadi, tebranmaydi): [mesh, m2 ga, rang a, rang b]; quruq/ochiq joyda ko'proq
	for L in [[_stone(), 3.0, Color(0.3, 0.28, 0.25), Color(0.72, 0.68, 0.6)],
			[_leaf(), 1.2, Color(0.42, 0.3, 0.12), Color(0.55, 0.45, 0.16)],
			[_brick(), 0.12, Color(0.33, 0.25, 0.2), Color(0.41, 0.31, 0.25)],   # changli, rangi o'chgan g'isht siniqlari
			[_paper(), 0.06, Color(0.7, 0.7, 0.66), Color(0.82, 0.8, 0.74)],
			[_paper(0.06, 0.04), 0.03, Color(0.4, 0.3, 0.26), Color(0.3, 0.32, 0.35)]]:   # quyoshda rangi o'chgan o'ramlar
		_field(base, L[0], LIT_S, L[1], LIT_FADE, 1, L[2], L[3], 17 + _mats.size())
	# kuzgi xazon (faqat kuzda): to'p-to'p yotadi, bir qismi shamolda dumalab uchadi. Tut/chinor bargi ~12 sm
	for L in [[14.0, Color(0.5, 0.38, 0.11), Color(0.64, 0.49, 0.17)],     # sariq
			[11.0, Color(0.38, 0.22, 0.09), Color(0.3, 0.23, 0.13)]]:    # zarg'aldoq-qo'ng'ir
		_field(base, _autumn_leaf(), LIT_S, L[0], LIT_FADE, 2, L[1], L[2], 61 + _mats.size())
	return true


## Bitta maydon: s x s m da tasodifiy nusxalar (har biri shaderda kamera atrofiga o'raladi).
func _field(base: ShaderMaterial, mesh: Mesh, s: float, per_m2: float, fade: float, kind: int, ca: Color, cb: Color, sd: int) -> void:
	var mt: ShaderMaterial = base.duplicate()
	mt.set_shader_parameter("S", s)
	mt.set_shader_parameter("fade_r", fade)
	mt.set_shader_parameter("kind", kind)
	mt.set_shader_parameter("ca", Vector3(ca.r, ca.g, ca.b))
	mt.set_shader_parameter("cb", Vector3(cb.r, cb.g, cb.b))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var n := int(s * s * per_m2)
	mm.instance_count = n
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	for i in n:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(rng.randf() * s, 0.0, rng.randf() * s)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mt
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-1e5, -200.0, -1e5), Vector3(2e5, 600.0, 2e5))
	add_child(mmi)
	_mats.append(mt)


func _process(_d: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		# ichki xonada (metro bekati, uy, do'kon) o't ko'rinmasin: maska faqat ko'cha uchun
		var m = get_tree().current_scene
		visible = not (m != null and m.get("interiors") != null and String(m.interiors.inside) != "")
		for mt in _mats:
			mt.set_shader_parameter("cam", cam.global_position)


## Yassi tosh: 7 qirrali past ko'pburchak, 1 sm atrofida (nusxada 0.5-1.5x).
static func _stone() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var top := Vector3(0, 0.012, 0)
	var ring: Array[Vector3] = []
	for k in 7:
		var a := TAU * k / 7.0
		var r := rng.randf_range(0.012, 0.022)
		ring.append(Vector3(cos(a) * r, rng.randf_range(0.0, 0.004), sin(a) * r * 0.8))
	for k in 7:
		var p0 := ring[k]
		var p1 := ring[(k + 1) % 7]
		var nrm := (p1 - top).cross(p0 - top).normalized()
		for p in [top, p1, p0]:
			st.set_uv(Vector2(0.5, 1.0))
			st.set_normal(nrm)
			st.add_vertex(p)
	return st.commit()


## Quruq barg: ozgina egilgan romb, 4-6 sm.
static func _leaf(k := 1.0) -> ArrayMesh:
	return _quad([Vector3(-0.025 * k, 0.004, 0), Vector3(0, 0.001, -0.012 * k), Vector3(0.025 * k, 0.006 * k, 0), Vector3(0, 0.001, 0.012 * k)])


## G'isht siniqi: 5x3x2.5 sm quti (pastki yuzisiz).
static func _brick() -> ArrayMesh:
	var bm := BoxMesh.new()
	bm.size = Vector3(0.035, 0.018, 0.024)
	var st := SurfaceTool.new()
	st.create_from(bm, 0)
	var arr := st.commit_to_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in v.size():
		v[i].y += 0.008
	arr[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Qog'oz / o'ram: yerdan biroz ko'tarilgan g'ijim to'rtburchak.
static func _paper(w := 0.1, d := 0.07) -> ArrayMesh:
	return _quad([Vector3(-w / 2, 0.003, -d / 2), Vector3(w / 2, 0.01, -d / 2), Vector3(w / 2, 0.002, d / 2), Vector3(-w / 2, 0.008, d / 2)])


## Kuzgi barg: o'rta tomir bo'ylab biroz bukilgan 6 burchakli yaproq, ~9 sm.
static func _autumn_leaf() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3(0.05, 0.003, 0); var stem := Vector3(-0.045, 0.002, 0)
	var rim := [Vector3(0.015, 0.009, -0.03), Vector3(-0.02, 0.008, -0.022), Vector3(-0.02, 0.008, 0.022), Vector3(0.015, 0.009, 0.03)]
	var mid := [Vector3(0.025, 0.002, 0), Vector3(-0.01, 0.001, 0)]
	for t in [[tip, rim[0], mid[0]], [mid[0], rim[0], rim[1]], [mid[0], rim[1], mid[1]], [mid[1], rim[1], stem],
			[tip, mid[0], rim[3]], [mid[0], rim[2], rim[3]], [mid[0], mid[1], rim[2]], [mid[1], stem, rim[2]]]:
		for v in t:
			st.set_uv(Vector2(0.5, 1.0))
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	return st.commit()


static func _quad(p: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_uv(Vector2(0.5, 1.0))
		st.set_normal(Vector3.UP)
		st.add_vertex(p[i])
	return st.commit()


## Bitta tup: 9 ta ingichka egilgan barg (har biri 2 uchburchak), UV.y = barg bo'yicha balandlik ulushi.
static func _tuft() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for k in 14:
		var a := TAU * k / 14.0 + rng.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x)
		var h := rng.randf_range(0.1, 0.3)
		var lean := rng.randf_range(0.05, 0.16)
		var base := d * rng.randf_range(0.0, 0.09)
		var w := rng.randf_range(0.008, 0.014)
		var mid := base + d * lean * 0.4 + Vector3(0, h * 0.55, 0)
		var tip := base + d * lean + Vector3(0, h, 0)
		var pts := [base - side * w, base + side * w, mid + side * w * 0.6, mid - side * w * 0.6]
		var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.55), Vector2(0, 0.55)]
		for t in [[0, 1, 2], [0, 2, 3]]:
			for i in t:
				st.set_uv(uvs[i])
				st.set_normal(Vector3.UP)
				st.add_vertex(pts[i])
		for i in [3, 2]:
			st.set_uv(uvs[i])
			st.set_normal(Vector3.UP)
			st.add_vertex(pts[i])
		st.set_uv(Vector2(0.5, 1.0))
		st.set_normal(Vector3.UP)
		st.add_vertex(tip)
	return st.commit()


static func _shader() -> Shader:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;
uniform sampler2D mask : filter_linear, repeat_disable;
uniform sampler2D hmap : filter_linear, repeat_disable;
uniform vec4 mrect;
uniform vec4 hrect;
uniform float hon = 0.0;
uniform vec3 cam;
uniform float S = 40.0;
uniform float fade_r = 19.0;
uniform int kind = 0;
uniform vec3 ca;
uniform vec3 cb;
varying vec3 col;
varying float hf;
float hs(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 lv = VERTEX - o;
	// nusxani kamera atrofiga o'raymiz: dunyoda joyi S qadamda qat'iy (kamera yurganda suzmaydi)
	vec2 w = cam.xz + mod(o.xz - cam.xz + S * 0.5, S) - S * 0.5;
	float r1 = hs(floor(w * 3.7)), r2 = hs(floor(w * 3.7) + 17.3), r3 = hs(floor(w * 3.7) + 41.9);
	vec3 m = texture(mask, (w - mrect.xy) / mrect.zw).rgb;
	float d = length(w - cam.xz);
	float fade = 1.0 - smoothstep(fade_r * 0.35, fade_r, d);
	// o't: zichlik xaritasi bo'yicha; mayda narsa: o't o'sadigan har joyda, quruq/ochiq yerda ko'proq
	float keep = kind == 0 ? step(r1, m.r) : step(0.02, m.r) * step(r1, mix(0.25, 1.0, m.g) * (1.0 - m.r * 0.5));
	if (kind == 2) {   // xazon: kuz og'irligi, 6-15 m li to'plar (shamol yig'gan uyumlar), ochiq joyda siyrak
		float cl = smoothstep(0.35, 0.75, _sn(w * 0.11) * 0.7 + _sn(w * 0.43) * 0.3);
		keep = step(0.02, m.r + 0.03) * step(hs(o.xz * 1.37 + 5.1), _sw(2.0) * mix(0.25, 1.0, cl));   // nusxa o'z tasodifi: 27 sm katakda hammasi bir xil chiqmasin
	}
	// balandlik dog'lari (31): 8-25 m li o'rilmagan baland o't, oyoq bosgan past joylar; quruq o't pastroq
	float tall = kind == 0 ? mix(0.55, 1.75, smoothstep(0.25, 0.8, _sn(w * 0.06 + 3.1) * 0.65 + _sn(w * 0.19) * 0.35)) : 1.0;
	float sc = keep * fade * (kind == 0 ? mix(0.55, 1.35, r2) * mix(1.0, 0.7, m.g) * tall : (kind == 2 ? mix(1.0, 1.7, hs(o.xz * 2.9)) : mix(0.9, 2.2, r2)));
	// qor ostida o't pasayadi, mayda narsa ko'milib yo'qoladi
	sc *= 1.0 - smoothstep(0.15, 0.9, snow_cover) * (kind == 0 ? 0.7 : 1.0);
	float a = r3 * 6.2832;
	mat2 rot = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	lv.xz = rot * lv.xz;
	lv *= sc;
	float lev = m.b * 0.2 - 0.2;
	// relyefsiz: ochiq yer y=0, maydonlar Y_AREA (relyefda ular -TERR_SAG ga tushirilgan)
	float y = hon > 0.5 ? texture(hmap, (w - hrect.xy) / hrect.zw).r + lev : (lev + 0.15) * 0.44;
	if (kind == 2) {
		// 12% barg shamolda: 5 m yo'l bosib dumalaydi va sakraydi, sikl chetida kichrayib yo'qoladi (sakrash ko'rinmasin)
		float mv = step(0.88, r2);
		float cyc = fract(TIME * 0.09 + r1 * 7.0);
		w += vec2(0.8, 0.6) * cyc * 5.0 * mv;
		y = hon > 0.5 ? texture(hmap, (w - hrect.xy) / hrect.zw).r + lev : y;
		float tb = TIME * 6.0 * mv + r3 * 6.2832;
		lv.yz = mat2(vec2(cos(tb), sin(tb)), vec2(-sin(tb), cos(tb))) * lv.yz * mv + lv.yz * (1.0 - mv);
		lv *= 1.0 - mv * (1.0 - smoothstep(0.0, 0.08, cyc) * (1.0 - smoothstep(0.88, 1.0, cyc)));
		VERTEX = vec3(w.x, y + 0.025 + mv * abs(sin(cyc * 25.0)) * 0.3 * (1.0 - cyc), w.y) + lv;
		NORMAL.xz = rot * NORMAL.xz;
		col = mix(ca, cb, r2) * mix(0.8, 1.1, r1);
		hf = 1.0;
	} else if (kind == 1) {
		// maydonlar 24 m li tekis uchburchak: relyefdan bir necha sm farq qiladi, ko'milib ketmasin deb +2 sm
		VERTEX = vec3(w.x, y + 0.02, w.y) + lv;
		NORMAL.xz = rot * NORMAL.xz;
		col = mix(ca, cb, r2) * mix(0.85, 1.1, r1);
		hf = 1.0;
	} else {
		// shamol: sekin katta to'lqin + mayda titrash, barg uchiga qarab kuchayadi
		float t = TIME;
		float sw = sin(t * 1.6 + w.x * 0.31 + w.y * 0.23) * 0.7 + sin(t * 3.7 + w.x * 1.7 - w.y * 1.1) * 0.3;
		lv.xz += vec2(0.8, 0.6) * sw * 0.06 * UV.y * UV.y * sc;
		VERTEX = vec3(w.x, y, w.y) + lv;
		NORMAL = normalize(vec3(0.0, 1.0, 0.0) + vec3(lv.x, 0.0, lv.z) * 0.6);
		vec3 g = mix(vec3(0.13, 0.22, 0.05), vec3(0.2, 0.27, 0.08), r2);
		vec3 dr = mix(vec3(0.36, 0.32, 0.19), vec3(0.28, 0.26, 0.16), r1);
		col = mix(g, dr, clamp(m.g * 1.1 + (r3 - 0.5) * 0.3, 0.0, 1.0));
		hf = UV.y;
	}
}
void fragment() {
	// cull_disabled: orqa yuzda Godot normalni teskari qiladi -> barg qora ko'rinardi
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	vec3 c = kind == 0 ? season_tint(col * mix(0.65, 1.15, hf), 1.0) : col;
	if (kind == 2) { c *= 1.0 - 0.45 * wetness; }   // ho'l xazon to'q qo'ng'ir
	ALBEDO = mix(c * (1.0 - 0.3 * wetness), SNOW_COL, kind == 0 ? snow_cover * 0.55 * hf : 0.0);
	BACKLIGHT = c * 0.4 * (1.0 - snow_cover * 0.6);
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
}
"""
	sh.code = SeasonGLSL.inject(sh.code)
	return sh
