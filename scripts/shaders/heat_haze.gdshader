// Yozgi issiq havo titrashi + uzoq chang (12-18 ro'yxat 17). Kameraga yopishgan to'liq ekran to'rtburchak:
// uzoqdagi yer/yo'l ustida tasvir sekin to'lqinlanadi, ufq tomonda havo changli-sarg'ish bo'ladi.
shader_type spatial;
render_mode unshaded, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float heat = 0.0;    // 0..1 titrash kuchi
uniform float dust = 0.0;    // 0..1 uzoq chang
uniform vec3 dust_col : source_color = vec3(0.88, 0.8, 0.66);

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

vec3 view_pos(vec2 uv, float d, mat4 inv_proj) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(uv, d) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(uv * 2.0 - 1.0, d);
#endif
	vec4 v = inv_proj * vec4(ndc, 1.0);
	return v.xyz / v.w;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 vp = view_pos(uv, texture(depth_tex, uv).r, INV_PROJECTION_MATRIX);
	float z = min(-vp.z, 4000.0);                       // osmon = juda uzoq
	vec3 wdir = normalize((INV_VIEW_MATRIX * vec4(vp, 0.0)).xyz);
	float low = 1.0 - smoothstep(0.02, 0.16, wdir.y);   // ufqqa yaqin qarash (tepa osmon titramaydi)
	// titrash: 60 m dan boshlanadi, 400 m da to'liq; yuqoriga suriladigan mayda to'lqinlar
	float k = heat * smoothstep(60.0, 400.0, z) * low;
	float w = sin(uv.y * 520.0 - TIME * 7.0 + sin(uv.x * 37.0 + TIME * 1.3) * 2.2)
			+ 0.5 * sin(uv.y * 910.0 - TIME * 11.0 + uv.x * 60.0);
	vec2 off = vec2(w * 0.0011, abs(w) * 0.0005) * k;
	vec3 col = textureLod(screen_tex, uv + off, 0.0).rgb;
	// chang: 250 m dan, ufq tomonda; yorqinlik saqlanadi, rang sarg'ish-kulrangga suriladi
	float f = dust * smoothstep(250.0, 1600.0, z) * low * 0.38;
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, dust_col * lum * 1.18, f);
	ALBEDO = col;
	// yaqin joylar (ta'sir yo'q) umuman qayta chizilmaydi: ekran nusxasi tonemap/aniqlikni o'zgartirmasin
	ALPHA = clamp(max(k * 12.0, f * 4.0), 0.0, 1.0);
}
