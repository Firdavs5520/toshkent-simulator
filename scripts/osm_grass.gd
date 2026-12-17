extends Node3D
## 3D o't tuplari: kamera atrofida S x S m maydonda MultiMesh, shamolda tebranadi.
## Tuplar dunyoga bog'langan (kamera yurganda suzmaydi): har nusxa shaderda kamera atrofiga "o'ralib" qo'yiladi
## (mod S), qayerda o'sishi va quruqligi assets/city/shx_grass.bin dan (tools/osm/build_grass_mask.py),
## balandligi Terrain dan. CPU har kadr faqat bitta uniform (kamera joyi) yozadi: qotish yo'q.

const MASK := "res://assets/city/shx_grass.bin"
const S := 40.0          # maydon tomoni, m
const PER_M2 := 8.0      # eng zich joyda tup / m2
const FADE_R := 19.0     # shu radiusda so'nib yo'qoladi (maydon chegarasi ko'rinmasin)

var _mat: ShaderMaterial
var _mmi: MultiMeshInstance3D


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
	var mask := Image.create_from_data(nx, nz, false, Image.FORMAT_RG8, raw.slice(24))
	_mat = ShaderMaterial.new()
	_mat.shader = _shader()
	_mat.set_shader_parameter("mask", ImageTexture.create_from_image(mask))
	_mat.set_shader_parameter("mrect", Vector4(x0, z0, cell * nx, cell * nz))
	if Terrain.on:
		var him := Image.create_from_data(Terrain.nx, Terrain.nz, false, Image.FORMAT_RF, Terrain.hs.to_byte_array())
		_mat.set_shader_parameter("hmap", ImageTexture.create_from_image(him))
		_mat.set_shader_parameter("hrect", Vector4(Terrain.x0, Terrain.z0, Terrain.cell * Terrain.nx, Terrain.cell * Terrain.nz))
		_mat.set_shader_parameter("hon", 1.0)
	_mat.set_shader_parameter("S", S)
	_mat.set_shader_parameter("fade_r", FADE_R)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _tuft()
	var n := int(S * S * PER_M2)
	mm.instance_count = n
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	for i in n:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(rng.randf() * S, 0.0, rng.randf() * S)))
	_mmi = MultiMeshInstance3D.new()
	_mmi.multimesh = mm
	_mmi.material_override = _mat
	_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mmi.custom_aabb = AABB(Vector3(-1e5, -200.0, -1e5), Vector3(2e5, 600.0, 2e5))
	add_child(_mmi)
	return true


func _process(_d: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if _mat and cam:
		_mat.set_shader_parameter("cam", cam.global_position)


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
varying vec3 col;
varying float hf;
float hs(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 lv = VERTEX - o;
	// nusxani kamera atrofiga o'raymiz: dunyoda joyi S qadamda qat'iy (kamera yurganda suzmaydi)
	vec2 w = cam.xz + mod(o.xz - cam.xz + S * 0.5, S) - S * 0.5;
	float r1 = hs(floor(w * 3.7)), r2 = hs(floor(w * 3.7) + 17.3), r3 = hs(floor(w * 3.7) + 41.9);
	vec2 m = texture(mask, (w - mrect.xy) / mrect.zw).rg;
	float d = length(w - cam.xz);
	float keep = step(r1, m.r) * (1.0 - smoothstep(fade_r * 0.35, fade_r, d));
	float sc = keep * mix(0.55, 1.35, r2) * mix(1.0, 0.75, m.g);
	float a = r3 * 6.2832;
	lv.xz = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * lv.xz;
	lv *= sc;
	float y = hon > 0.5 ? texture(hmap, (w - hrect.xy) / hrect.zw).r - 0.1 : -0.1;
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
void fragment() {
	// cull_disabled: orqa yuzda Godot normalni teskari qiladi -> barg qora ko'rinardi
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ALBEDO = col * mix(0.65, 1.15, hf);
	BACKLIGHT = col * 0.4;
	ROUGHNESS = 0.8;
	SPECULAR = 0.25;
}
"""
	return sh
