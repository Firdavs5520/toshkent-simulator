// Uzoqdagi ko'cha chirog'i ostidagi yerdagi iliq yorug'lik dog'i (osm_city._lamp_glow). Faqat tunda, kameradan
// 45 m dan nari (yaqinda haqiqiy SpotLight3D yoritadi). Qo'shiluvchi, soya va yorug'liksiz: juda arzon.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float night = 0.0;
uniform float near_min = 0.0;   // maydon chiroqlari: yaqinda ham biroz qoladi (SpotLight hamma chiroqqa yetmaydi)
uniform float gain = 0.32;
varying float cam_d;

void vertex() {
	cam_d = length((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD);
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float k = exp(-r * r * 3.2) * (1.0 - smoothstep(0.82, 1.0, r));
	float far = max(smoothstep(40.0, 80.0, cam_d), near_min) * (1.0 - smoothstep(650.0, 900.0, cam_d));
	ALBEDO = vec3(1.0, 0.72, 0.42) * k * night * far * gain;
}
