shader_type spatial;
// Mashhur binolar (tools/bldkit/landmarks.py): bino to'plami atlasi, lekin UV takrorlanadi.
// UV = 4 m birlikda (cheksiz), UV2.x = atlas mintaqasi (0..19), COLOR.rgb = rang ko'paytiruvchisi.
render_mode cull_back, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float bounce = 0.09;
uniform float weather = 1.0;
uniform float gi = 0.0;          // 1 = SDFGI yoniq (ultra): qaytgan yorug'likni dvigatel o'zi hisoblaydi, soxtasi o'chadi
instance uniform float wear = 1.0;
instance uniform float brick_k = 1.0;   // per landmark: lighter honey brick (Hazrati Imom, real photos) without a new atlas cell   // per landmark: new buildings get less dust and streaks
instance uniform float sample2 = 0.0; // 1 = yangi soya/yorug'lik namunasi (hozircha faqat Juma masjidi, egasi 10/10 deguncha)
uniform float flood = 0.0;       // tunda pastdan yoritish (projektorlar)     // eskirish: chang, yomg'ir izlari, dog'lar (0 = yangi)
const float COLS = 4.0;
const float ROWS = 5.0;

varying float wy;
varying vec3 wp;
varying vec3 wnv;

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wy = wp.y;
	wnv = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// Koshin: sirlangan sopol naqshi (8 qirrali yulduzlar, oq chiziq, oxra xochlar); m = metrda yuza koordinatasi.
vec3 koshin(vec2 m, vec3 base) {
	vec2 p = m / 0.56;
	vec2 q = fract(p) - 0.5;
	float d = min(max(abs(q.x), abs(q.y)), (abs(q.x) + abs(q.y)) * 0.7071);
	float aa = fwidth(d) * 1.2 + 1e-4;
	float star = 1.0 - smoothstep(0.27 - aa, 0.27 + aa, d);
	float line = 1.0 - smoothstep(0.022 - aa, 0.022 + aa, abs(d - 0.27));
	float dot_c = 1.0 - smoothstep(0.07 - aa, 0.07 + aa, d);
	vec2 qc = q - sign(q) * 0.5;
	float cr = 1.0 - smoothstep(0.15 - aa, 0.15 + aa, abs(qc.x) + abs(qc.y));
	float lum = dot(base, vec3(0.3, 0.59, 0.11));
	vec3 acc = lum < 0.25 ? vec3(0.24, 0.6, 0.64) : vec3(0.1, 0.2, 0.55);
	vec3 c = mix(base, acc, star);
	c = mix(c, vec3(0.78, 0.6, 0.27), cr * 0.9);
	c = mix(c, vec3(0.92, 0.9, 0.85), max(line, dot_c));
	// uzoqda naqsh o'rtacha rangga eriydi (moire bo'lmasin)
	float fw = fwidth(p.x) + fwidth(p.y);
	return mix(c, mix(base, acc, 0.4) * 1.05, smoothstep(0.12, 0.35, fw));
}

void fragment() {
	float r = floor(UV2.x);
	vec2 cell = vec2(mod(r, COLS), floor(r / COLS));
	// mintaqa chetidan biroz ichkarida (mip qoni qo'shniga oqmasin)
	vec2 f = 0.008 + fract(UV) * 0.984;
	vec2 auv = (cell + f) / vec2(COLS, ROWS);
	vec2 dx = dFdx(UV) / vec2(COLS, ROWS);
	vec2 dy = dFdy(UV) / vec2(COLS, ROWS);
	vec3 tex = textureGrad(albedo_tex, auv, dx, dy).rgb;
	vec3 a = tex * COLOR.rgb;
	if (r == 17.0 && UV2.y < 0.5) a = tex * koshin(UV * 4.0, COLOR.rgb);
	if (r == 10.0) a = min(a * brick_k, vec3(1.0));
	vec3 orm = textureGrad(orm_tex, auv, dx, dy).rgb;
	a *= mix(0.8, 1.0, smoothstep(0.0, 1.5, wy));
	// --- eskirish (Toshkent changi, yomg'ir izlari) ---
	float metal = orm.b;
	float side = 1.0 - abs(wnv.y);
	float hc = dot(wp.xz, vec2(wnv.z, -wnv.x));          // devor bo'ylab gorizontal koordinata
	float streak = vn(vec2(hc * 2.2, wp.y * 0.12)) * vn(vec2(hc * 0.7 + 3.1, wp.y * 0.05));
	streak = smoothstep(0.25, 0.75, streak) * side;
	float blot = vn(wp.xz * 0.09 + wp.y * 0.05) * 0.6 + vn(wp.xz * 0.6 + wp.y * 0.4) * 0.4;
	vec3 dust = vec3(0.74, 0.66, 0.54);
	float dmix = (0.10 + 0.22 * smoothstep(2.5, 0.0, wy) + 0.18 * clamp(wnv.y, 0.0, 1.0)) * (1.0 - 0.8 * metal);
	float wt = weather * wear;
	a = mix(a, a * dust * 1.25, dmix * wt);
	a *= 1.0 - wt * (0.10 * streak + 0.07 * (blot - 0.5));
	orm.g = clamp(orm.g + wt * 0.08 * streak, 0.0, 1.0);
	ALBEDO = a;
	NORMAL_MAP = textureGrad(normal_tex, auv, dx, dy).rgb;
	// GI yo'q sifatlarda osmon yorug'ligi kamroq (soya tomoni yorqin-tekis emas, chuqurroq; tom va gumbaz ham),
	// yon/pastga qaragan yuzada yana kamroq: yarmini bino va yer to'sadi.
	vec3 wn0 = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float down0 = clamp(0.5 - 0.5 * wn0.y, 0.0, 1.0);
	// yerga tegish: devor tagidagi 1.5 m da burchak qorong'iligi (bino yerga "o'tiradi", havoda turmaydi)
	float contact = mix(0.55, 1.0, smoothstep(0.0, 1.5, wy));
	float s2 = step(0.5, sample2);
	// namuna: tarqoq yorug'lik umuman kamroq (ayniqsa tepaga qaragan maydon/karnizda) -> quyoshdan tushgan soyalar quyuqroq
	float up0 = clamp(wn0.y, 0.0, 1.0);
	AO = orm.r * mix(1.0, mix(0.78 - 0.18 * down0, 1.0, gi) * contact * mix(0.88, 0.72, up0), s2);
	AO_LIGHT_AFFECT = 0.3;
	// uzoqda normal va yaltirashni yumshatish (g'isht choklarida "uchqun" bo'lmasin)
	float vd = length(VERTEX);
	NORMAL_MAP_DEPTH = mix(1.0, 0.25, smoothstep(8.0, 60.0, vd));
	ROUGHNESS = mix(orm.g, max(orm.g, 0.75), (1.0 - metal) * smoothstep(5.0, 40.0, vd));
	METALLIC = orm.b;
	SPECULAR = 0.5;
	if (s2 > 0.5) {
		// material bo'yicha yaltirash: sirlangan koshin va silliq marmar quyoshda yaltiraydi, suvoq va ohaktosh xira
		float gl = 1.0 - smoothstep(30.0, 120.0, vd);
		if (r == 17.0) { ROUGHNESS = mix(ROUGHNESS, 0.4, gl); SPECULAR = 0.5; }
		else if (r == 16.0) { ROUGHNESS = mix(ROUGHNESS, 0.32, gl); SPECULAR = 0.55; }
		else if (r == 11.0 || r == 19.0 || r == 10.0) { ROUGHNESS = max(ROUGHNESS, 0.88); SPECULAR = 0.3; }
	}
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	// yerdan qaytgan iliq yorug'lik: ozgina, faqat yon va pastga qaragan yuzalarga (avvalgi tekis "nur" soyani yuvib yuborardi)
	float down = clamp(0.5 - 0.5 * wn.y, 0.0, 1.0);
	float hfall = 0.6 + 0.4 * exp(-max(wy, 0.0) * 0.04);
	EMISSION = mix(a * vec3(1.0, 0.86, 0.66) * bounce * (1.0 - 0.7 * clamp(wn.y, 0.0, 1.0)) * orm.r,
		a * vec3(1.0, 0.82, 0.62) * bounce * down * 1.2 * hfall * orm.r * (1.0 - gi), s2);
	float lit = mix(0.3, 1.0, side) * (0.45 + 0.55 * exp(-max(wy, 0.0) * 0.035)) * orm.r;
	EMISSION += a * vec3(1.0, 0.86, 0.66) * flood * 0.85 * lit;   // vauv 8: Toshkent masjidlari tunda pastdan iliq projektor bilan yoritiladi
#ifdef SEASON
	// maydon toshi va gumbaz tepalari: yomg'irda ho'l, qishda qor (osm_landmarks SeasonGLSL.inject qiladi)
	float sn = snow_amt(min(normalize(wn).y * 1.15, 1.0), wp.xz);
	ALBEDO = mix(ALBEDO * (1.0 - 0.3 * wetness * clamp(wn.y, 0.0, 1.0)), snow_col(ALBEDO, wp.xz), sn);
	ROUGHNESS = mix(mix(ROUGHNESS, 0.35, wetness * clamp(wn.y, 0.0, 1.0)), 0.65, sn);
	EMISSION *= 1.0 - sn;
#endif
}
