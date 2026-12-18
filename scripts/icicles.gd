extends RefCounted
## Qishki sumalak muzlar: tom chetiga osiladigan bir to'p muz (1 m bo'lak, 5-9 ta har xil uzunlikdagi konus).
## Faqat qishda ko'rinadi: shader snow_cover bo'yicha uzunligini 0 dan to'liqgacha o'stiradi (yozda nol o'lcham).
## Ishlatish (bino chetida, MultiMesh): mesh() + material(); nusxa transformi = chet o'rtasi, X o'qi chet bo'ylab,
## kelib chiqish nuqtasi chetning tagida (muzlar -Y ga osiladi). Nusxa rangi kerak emas.

const SeasonGLSL := preload("res://scripts/season_glsl.gd")

static var _mesh: ArrayMesh
static var _mat: ShaderMaterial


## 1 m chet bo'lagi uchun muzlar to'plami (konuslar 6 qirrali, uchi o'tkir).
static func mesh() -> ArrayMesh:
	if _mesh:
		return _mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var n := 7
	for k in n:
		var x := -0.5 + (float(k) + rng.randf_range(0.2, 0.8)) / n
		var L := rng.randf_range(0.08, 0.45) * (1.0 if rng.randf() < 0.75 else 0.35)
		var r := rng.randf_range(0.012, 0.03) * (0.6 + L)
		var tip := Vector3(x, -L, 0.0)
		for s in 6:
			var a0 := TAU * s / 6.0
			var a1 := TAU * (s + 1) / 6.0
			var p0 := Vector3(x + cos(a0) * r, 0.0, sin(a0) * r)
			var p1 := Vector3(x + cos(a1) * r, 0.0, sin(a1) * r)
			var nrm := (p1 - p0).cross(tip - p0).normalized()
			for v in [p0, tip, p1]:
				st.set_normal(nrm)
				st.set_uv(Vector2(0.0, -v.y / 0.45))   # UV.y = osilish chuqurligi ulushi
				st.add_vertex(v)
	_mesh = st.commit()
	return _mesh


## Shaffof-ko'kish muz; qor yo'q bo'lsa uzunligi 0 (ko'rinmaydi).
static func material() -> ShaderMaterial:
	if _mat:
		return _mat
	var sh := Shader.new()
	sh.code = SeasonGLSL.inject("""
shader_type spatial;
render_mode cull_disabled;
varying float dep;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	// har xil binoda har xil: qayerdadir ko'p, qayerdadir yo'q (issiq tom eritadi)
	float g = smoothstep(0.35, 0.9, snow_cover) * smoothstep(0.3, 0.6, _sn(w.xz * 0.05 + 1.3));
	VERTEX.y *= g;
	dep = UV.y;
}
void fragment() {
	ALBEDO = mix(vec3(0.78, 0.86, 0.9), vec3(0.55, 0.68, 0.76), dep);
	ROUGHNESS = 0.08;
	SPECULAR = 0.8;
	RIM = 0.4;
}
""")
	_mat = ShaderMaterial.new()
	_mat.shader = sh
	return _mat
