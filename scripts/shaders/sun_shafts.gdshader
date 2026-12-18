// Quyosh nurlari ("vauv" ro'yxati 6): ekran fazosida osmon niqobini quyosh tomon radial yig'ib, binolar,
// minoralar va daraxtlar orasidan tushgan nur tasmalarini qo'shadi (blend_add: kadr qayta yozilmaydi,
// shuning uchun GL compat dagi ekran nusxasi muammosi yo'q). Forward+ va Compatibility, o'rta sifatdan.
// Narx: 1 to'liq ekran o'tish, SAMPLES ta chuqurlik o'qish (RTX 3050 1080p da ~0.3 ms).
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec2 sun_uv = vec2(0.5);          // quyoshning ekrandagi joyi (0..1, ekran chetidan tashqarida ham bo'lishi mumkin)
uniform float strength = 0.0;             // GDScript: soat, havo, qarash yo'nalishi bo'yicha
uniform vec3 shaft_col : source_color = vec3(1.0, 0.8, 0.55);
uniform float aspect = 1.7778;
const int SAMPLES = 24;
const float REACH = 0.85;                 // nur uzunligi (ekran ulushi)
const float DECAY = 0.955;

float is_sky(vec2 uv) {
	float d = texture(depth_tex, clamp(uv, vec2(0.001), vec2(0.999))).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return step(0.99999, d);
#else
	return step(d, 0.00001);              // Forward+: teskari chuqurlik, osmon = 0
#endif
}

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 dv = (sun_uv - uv) * REACH / float(SAMPLES);
	// har piksel boshlanishini biroz suramiz: kam namuna bilan ham chiziqli "pog'ona" ko'rinmaydi
	float jit = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	vec2 p = uv + dv * jit;
	float acc = 0.0;
	float w = 1.0;
	for (int i = 0; i < SAMPLES; i++) {
		acc += is_sky(p) * w;
		w *= DECAY;
		p += dv;
	}
	acc /= (1.0 - pow(DECAY, float(SAMPLES))) / (1.0 - DECAY);   // 0..1
	acc = acc * acc;                      // tasmalar aniq: to'liq ochiq joy yorug', soya tasmasi qorong'i
	// quyoshga yaqin joyda kuchli, uzoqda so'nadi
	vec2 off = (uv - sun_uv) * vec2(aspect, 1.0);
	float fall = exp(-dot(off, off) * 2.2);
	// osmonning o'zi allaqachon yorug': nur asosan to'silgan (bino/daraxt) piksellar ustida ko'rinadi
	float occl = 1.0 - is_sky(uv) * 0.75;
	ALBEDO = shaft_col * acc * fall * occl * strength;
}
