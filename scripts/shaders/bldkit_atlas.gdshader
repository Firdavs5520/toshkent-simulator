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
varying float wy;
varying float ins_rand;

void vertex() {
	tint = mix(vec3(1.0), INSTANCE_CUSTOM.rgb, COLOR.a);
	wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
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
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.3;
	ROUGHNESS = mix(orm.g, orm.g * 0.35, wet);
	METALLIC = orm.b;
	SPECULAR = 0.45;
	// pastga va yon tomonga qaragan sirtlar yerdan iliq yorug'lik oladi
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	EMISSION = a * vec3(1.0, 0.86, 0.66) * bounce * (1.0 - 0.7 * clamp(wn.y, 0.0, 1.0)) * orm.r;
#ifdef SEASON
	// fasl (bld_kit.gd SeasonGLSL.inject bilan yoqiladi): tom va tokchalarda qor, yomg'irda qoraroq
	vec3 wpos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sn = snow_amt(min(normalize(wn).y * 1.15, 1.0), wpos.xz);   // 30° li tomlar ham to'liq oqarsin
	ALBEDO = mix(ALBEDO * (1.0 - 0.25 * wetness), snow_col(ALBEDO, wpos.xz), sn);
	ROUGHNESS = mix(ROUGHNESS, 0.65, sn);
	EMISSION *= 1.0 - sn;
#endif
}
