extends RefCounted
## Fasl, qor va namlik uchun umumiy shader bo'lagi (global uniformlar weather.gd dan: season 0 bahor .. 3 qish,
## snow_cover 0..1, wetness 0..1). inject(code) bo'lakni "void vertex()" (yo'q bo'lsa "void fragment()") dan oldin qo'yadi.

const CODE := """
#define SEASON
global uniform float season;
global uniform float snow_cover;
global uniform float wetness;
float _sw(float s) { return 1.0 - clamp(abs(season - s), 0.0, 1.0); }
float _sh(vec2 p) { return fract(sin(dot(mod(p, 289.0), vec2(127.1, 311.7))) * 43758.5453); }
float _sn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(_sh(i), _sh(i + vec2(1.0, 0.0)), f.x), mix(_sh(i + vec2(0.0, 1.0)), _sh(i + vec2(1.0, 1.0)), f.x), f.y); }
// o'simlik rangi faslga: kuzda somon-sariq, qishda qo'ng'ir-xira, bahorda yangi yashil. leafy 0 = tosh (o'zgarmaydi)
vec3 season_tint(vec3 c, float leafy) {
	float g = leafy * clamp((c.g - max(c.r, c.b)) * 9.0, 0.0, 1.0);
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, vec3(l * 1.22, l * 1.02, l * 0.55), g * 0.8 * _sw(2.0));
	c = mix(c, vec3(l * 1.08, l * 0.96, l * 0.78) * 0.92, g * 0.85 * _sw(3.0));
	c = mix(c, c * vec3(0.96, 1.06, 0.94), g * _sw(0.0));
	// yoz (iyul jaziramasi): Toshkent o'ti changli, biroz sarg'aygan, golf maydonidek yorqin emas
	c = mix(c, mix(vec3(l), c, 0.8) * vec3(1.02, 0.94, 0.82), g * 0.75 * _sw(1.0));
	return c;
}
// tepaga qaragan yuzadagi qor ulushi (dog'-dog' bo'lib yog'adi va eriydi)
float snow_amt(float up, vec2 xz) {
	if (snow_cover < 0.001) return 0.0;
	float n = _sn(xz * 0.35) * 0.65 + _sn(xz * 1.7) * 0.35;
	float a = smoothstep(0.55, 0.85, up) * smoothstep(0.1, 0.45, snow_cover * 1.25 + (n - 0.5) * 0.7);
	// to'liq qorda ham yupqa joylar: 20-60 m li dog'larda o't/tuproq qor ostidan bilinib turadi
	float m = _sn(xz * 0.031 + vec2(5.3, 1.7)) * 0.7 + _sn(xz * 0.11) * 0.3;
	return a * (1.0 - 0.62 * smoothstep(0.47, 0.75, m) * (0.6 + 0.4 * _sn(xz * 2.3)));
}
const vec3 SNOW_COL = vec3(0.78, 0.8, 0.84);   // AgX da 0.86+ oqarib ketib, notekislik yo'qolardi
// qor bir tekis oq choyshab emas: ostidagi yerning notekisligi (do'nglik, chuqurcha, relyef soyasi) qor ustida
// ham ko'rinadi, shamol uyumlari va izlar qo'shiladi. c = qor tushmagan yuza rangi.
vec3 snow_col(vec3 c, vec2 xz) {
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	float under = clamp(l / 0.27, 0.72, 1.2);
	float drift = _sn(xz * 0.21 + vec2(3.1, 7.7)) * 0.6 + _sn(xz * 0.93) * 0.3 + _sn(xz * 4.1) * 0.1;
	float big = _sn(xz * 0.017 + vec2(9.1, 2.3)) * 0.65 + _sn(xz * 0.06) * 0.35;   // katta uyumlar va soyali pastliklar
	float k = mix(0.86, 1.0, under - 0.2) * (0.9 + 0.14 * drift) * (0.76 + 0.32 * big);
	return SNOW_COL * k * mix(vec3(1.0), vec3(0.95, 0.97, 1.03), 1.0 - drift);
}
"""

static func inject(code: String) -> String:
	var i := code.find("void vertex()")
	if i < 0:
		i = code.find("void fragment()")
	return code if i < 0 else code.substr(0, i) + CODE + "\n" + code.substr(i)


## Qor qatlami: tom materiallariga next_pass sifatida (StandardMaterial3D kodini o'zgartirmasdan):
## o'sha geometriya ustidan tepaga qaragan joyga qor chizadi, qor yo'q bo'lsa hech narsa chizmaydi.
static var _over: ShaderMaterial
static func snow_overlay() -> ShaderMaterial:
	if _over:
		return _over
	var sh := Shader.new()
	sh.code = inject("""
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	VERTEX += NORMAL * 0.02;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float a = snow_amt(wn.y, wp.xz);
	if (a < 0.01) { discard; }
	ALBEDO = snow_col(vec3(0.27), wp.xz);
	ALPHA = a * 0.95;
	ROUGHNESS = 0.65;
}
""")
	_over = ShaderMaterial.new()
	_over.shader = sh
	return _over
