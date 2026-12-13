shader_type spatial;
// Mashhur binolar (tools/bldkit/landmarks.py): bino to'plami atlasi, lekin UV takrorlanadi.
// UV = 4 m birlikda (cheksiz), UV2.x = atlas mintaqasi (0..19), COLOR.rgb = rang ko'paytiruvchisi.
render_mode cull_back, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float bounce = 0.09;
const float COLS = 4.0;
const float ROWS = 5.0;

varying float wy;

void vertex() {
	wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	float r = floor(UV2.x);
	vec2 cell = vec2(mod(r, COLS), floor(r / COLS));
	// mintaqa chetidan biroz ichkarida (mip qoni qo'shniga oqmasin)
	vec2 f = 0.008 + fract(UV) * 0.984;
	vec2 auv = (cell + f) / vec2(COLS, ROWS);
	vec2 dx = dFdx(UV) / vec2(COLS, ROWS);
	vec2 dy = dFdy(UV) / vec2(COLS, ROWS);
	vec3 a = textureGrad(albedo_tex, auv, dx, dy).rgb * COLOR.rgb;
	vec3 orm = textureGrad(orm_tex, auv, dx, dy).rgb;
	a *= mix(0.8, 1.0, smoothstep(0.0, 1.5, wy));
	ALBEDO = a;
	NORMAL_MAP = textureGrad(normal_tex, auv, dx, dy).rgb;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.3;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
	SPECULAR = 0.5;
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	EMISSION = a * vec3(1.0, 0.86, 0.66) * bounce * (1.0 - 0.7 * clamp(wn.y, 0.0, 1.0)) * orm.r;
}
