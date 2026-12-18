shader_type spatial;
// Do'kon peshtaxtasi yozuvi: assets/bldkit/signs.png dagi 24 qatordan biri, har nusxa uchun
// INSTANCE_CUSTOM.a (tasodif) bo'yicha tanlanadi. UV.x chapdan o'ngga (yozuv hech qachon teskari emas).
render_mode cull_back;

uniform sampler2D sign_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float night = 0.0;
uniform float rows = 24.0;

varying float row;

void vertex() {
	row = floor(fract(INSTANCE_CUSTOM.a * 13.37) * rows);
}

void fragment() {
	vec2 uv = vec2(UV.x, (row + clamp(UV.y, 0.01, 0.99)) / rows);
	vec3 c = texture(sign_tex, uv).rgb;
	ALBEDO = c;
	ROUGHNESS = 0.62;
	SPECULAR = 0.35;
	// kechasi tepadagi chiroq yoritadi
	EMISSION = c * night * 0.55 * (1.0 - 0.4 * UV.y);
}
