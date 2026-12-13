shader_type spatial;
// Bino to'plami: barcha shaffof bo'lmagan qismlar bitta atlasda (tools/bldkit/atlas.py).
// COLOR.rgb = rang ko'paytiruvchisi, COLOR.a = 1 bo'lsa bino rangi (INSTANCE_CUSTOM.rgb) qo'llanadi.
render_mode cull_back, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float wet = 0.0;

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
	float ground = smoothstep(0.0, 1.3, wy);
	a *= COLOR.rgb * tint;
	a *= mix(0.78, 1.0, ground);
	ALBEDO = a;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.3;
	ROUGHNESS = mix(orm.g, orm.g * 0.35, wet);
	METALLIC = orm.b;
	SPECULAR = 0.45;
}
