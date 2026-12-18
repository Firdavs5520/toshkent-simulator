shader_type spatial;
// Bino to'plami: barcha shaffof bo'lmagan qismlar bitta atlasda (tools/bldkit/atlas.py).
// COLOR.rgb = rang ko'paytiruvchisi, COLOR.a = 1 bo'lsa bino rangi (INSTANCE_CUSTOM.rgb) qo'llanadi.
render_mode cull_back, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float wet = 0.0;
uniform float bounce = 0.09;   // quyoshli kunda yerdan (qum, asfalt) qaytgan iliq yorug'lik: soya tomon ko'kimtir bo'lib qolmasin

varying vec3 tint;
varying float wy;   // height above the ground under the vertex (relief-aware)
global uniform sampler2D terrain_h : filter_linear, repeat_disable;
global uniform vec4 terrain_rect;
varying float ins_rand;

// Mahalla tomlari (vertex COLOR.a 0.44..0.56): tunuka/shifer rangi har uyda boshqa; asosan kulrang-kumush (real Toshkent
// osmon suratlari), ba'zan oqargan qizil, zang, yashil, ko'k. (a - 0.5) * 50 = almashtirilgan list uchun palitra siljishi.
vec3 roof_pal(float k) {
	if (k < 0.2) return vec3(0.64, 0.66, 0.66);    // rux tunuka
	if (k < 0.36) return vec3(0.57, 0.57, 0.54);   // shifer
	if (k < 0.5) return vec3(0.48, 0.49, 0.48);    // eskirgan kulrang
	if (k < 0.6) return vec3(0.74, 0.75, 0.74);    // yangi rux
	if (k < 0.71) return vec3(0.5, 0.33, 0.27);    // oqargan qizil-jigarrang
	if (k < 0.8) return vec3(0.47, 0.36, 0.29);    // zang
	if (k < 0.88) return vec3(0.38, 0.47, 0.4);    // oqargan yashil
	if (k < 0.95) return vec3(0.4, 0.47, 0.55);    // oqargan ko'k
	return vec3(0.35, 0.35, 0.35);                 // qoramtir
}

void vertex() {
	tint = mix(vec3(1.0), INSTANCE_CUSTOM.rgb, COLOR.a);
	if (COLOR.a > 0.43 && COLOR.a < 0.57) {
		float off = round((COLOR.a - 0.5) * 50.0);
		// almashtirilgan list: ko'p uyda yo'q (asosiy rang), bo'lsa ko'pincha yaqin tus (kulrangning boshqasi)
		float pk = fract(INSTANCE_CUSTOM.a * 13.7 + off * 0.29);
		off *= pk < 0.45 ? 0.0 : (pk < 0.8 ? 0.35 : 1.0);
		tint = roof_pal(fract(INSTANCE_CUSTOM.a * 7.31 + 0.13 + off * 0.37));
	}
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wy = wp.y;
	if (terrain_rect.z > 0.0) {
		vec2 tuv = (wp.xz - terrain_rect.xy) / terrain_rect.zw + 0.5 / vec2(textureSize(terrain_h, 0));   // DEM points sit on texel centres
		wy -= textureLod(terrain_h, tuv, 0.0).r;
	}
	ins_rand = INSTANCE_CUSTOM.a;
}

void fragment() {
	vec3 a = texture(albedo_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	// yerga yaqin joylar changli va qoraroq (sachragan loy), tepada yomg'ir izlari ozroq
	float ground = smoothstep(0.0, 2.2, wy);
	a *= COLOR.rgb * tint;
	a *= mix(0.64, 1.0, ground * ground * (3.0 - 2.0 * ground));
	ALBEDO = a;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0;
	// Juma namunasi uslubi (Firdavs 12-17 tasdiqladi): soya tomonda osmon yorug'ligi kamroq, ayniqsa yon/pastga va
	// tepaga qaragan yuzada; devor tagida yerga tegish qorong'iligi. Quyosh tushgan joy deyarli o'zgarmaydi (AO faqat tarqoq yorug'likka).
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float down = clamp(0.5 - 0.5 * wn.y, 0.0, 1.0);
	float contact = mix(0.6, 1.0, smoothstep(0.0, 1.5, wy));
	AO = orm.r * (0.78 - 0.18 * down) * contact * mix(0.88, 0.72, clamp(wn.y, 0.0, 1.0));
	AO_LIGHT_AFFECT = 0.3;
	ROUGHNESS = mix(orm.g, orm.g * 0.35, wet);
	METALLIC = orm.b;
	SPECULAR = 0.45;
	// pastga va yon tomonga qaragan sirtlar yerdan iliq yorug'lik oladi
	float hfall = 0.6 + 0.4 * exp(-max(wy, 0.0) * 0.04);
	EMISSION = a * vec3(1.0, 0.82, 0.62) * bounce * down * 1.2 * hfall * orm.r;
#ifdef SEASON
	// fasl (bld_kit.gd SeasonGLSL.inject bilan yoqiladi): tom va tokchalarda qor, yomg'irda qoraroq
	vec3 wpos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sn = snow_amt(min(normalize(wn).y * 1.15, 1.0), wpos.xz);   // 30° li tomlar ham to'liq oqarsin
	ALBEDO = mix(ALBEDO * (1.0 - 0.25 * wetness), snow_col(ALBEDO, wpos.xz), sn);
	ROUGHNESS = mix(ROUGHNESS, 0.65, sn);
	EMISSION *= 1.0 - sn;
#endif
}
