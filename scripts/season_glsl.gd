extends RefCounted
## Fasl, qor va namlik uchun umumiy shader bo'lagi (global uniformlar weather.gd dan: season 0 bahor .. 3 qish,
## snow_cover 0..1, wetness 0..1). inject(code) bo'lakni "void vertex()" (yo'q bo'lsa "void fragment()") dan oldin qo'yadi.

const CODE := """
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
	return c;
}
// tepaga qaragan yuzadagi qor ulushi (dog'-dog' bo'lib yog'adi va eriydi)
float snow_amt(float up, vec2 xz) {
	if (snow_cover < 0.001) return 0.0;
	float n = _sn(xz * 0.35) * 0.65 + _sn(xz * 1.7) * 0.35;
	return smoothstep(0.55, 0.85, up) * smoothstep(0.1, 0.45, snow_cover * 1.25 + (n - 0.5) * 0.7);
}
const vec3 SNOW_COL = vec3(0.86, 0.88, 0.92);
"""

static func inject(code: String) -> String:
	var i := code.find("void vertex()")
	if i < 0:
		i = code.find("void fragment()")
	return code if i < 0 else code.substr(0, i) + CODE + "\n" + code.substr(i)
