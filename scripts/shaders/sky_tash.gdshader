// Toshkent osmoni ("vauv" ro'yxati 7): ProceduralSkyMaterial bilan bir xil gradient va quyosh diski,
// ustiga yumshoq to'p-to'p bulutlar (shamolda suriladi, quyosh tomoni oltin qirrali), sharqda uzoq
// Chimyon-Ugom tog'lari silueti (havo tumanida oqargan) va tunda yulduzlar. Forward+ va GL compat da ishlaydi.
shader_type sky;
render_mode use_debanding;

uniform vec4 sky_top_color : source_color = vec4(0.38, 0.45, 0.54, 1.0);
uniform vec4 sky_horizon_color : source_color = vec4(0.65, 0.66, 0.68, 1.0);
uniform vec4 ground_bottom_color : source_color = vec4(0.2, 0.17, 0.13, 1.0);
uniform vec4 ground_horizon_color : source_color = vec4(0.65, 0.66, 0.68, 1.0);
uniform float sky_curve = 0.15;
uniform float ground_curve = 0.02;
uniform float sun_angle_max = 0.52;
uniform float sun_curve = 0.15;
uniform float cloud_cover = 0.3;     // 0 tiniq ... 1 to'liq bulut
uniform vec2 wind_off = vec2(0.0);   // GDScript suradi (TIME ishlatilmaydi: radiance har kadr qayta hisoblanmasin)
uniform float night = 0.0;
uniform float mountains = 1.0;       // havo tiniqligi: tuman/yomg'irda tog' ko'rinmaydi

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 5; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return s;
}

// sharq-shimoli-sharqdagi tog'lar: azimut bo'yicha balandlik (radian, ufqdan)
float ridge(float az) {
	// o'yinda +z shimol, -x sharq. az = atan(sharq, shimol): 0 shimol, +1.57 sharq
	float t = az;
	float m = smoothstep(0.15, 0.55, t) * (1.0 - smoothstep(1.75, 2.25, t));   // ~10°..125° kompas
	float h = 0.55 * vnoise(vec2(t * 9.0, 3.1)) + 0.3 * vnoise(vec2(t * 23.0, 7.7)) + 0.15 * vnoise(vec2(t * 61.0, 1.3));
	h += 0.45 * exp(-pow((t - 0.85) * 5.0, 2.0));   // Katta Chimyon (~3300 m) shimoli-sharqda
	return m * (0.012 + 0.05 * h);   // 0.7°..3.5°: 60-90 km dagi 2-4 km tog'lar (biroz bo'rttirilgan)
}

void sky() {
	vec3 d = EYEDIR;
	float v_angle = acos(clamp(d.y, -1.0, 1.0));
	float c = (1.0 - v_angle / (PI * 0.5));
	vec3 sky = mix(sky_horizon_color.rgb, sky_top_color.rgb, clamp(1.0 - pow(1.0 - c, 1.0 / sky_curve), 0.0, 1.0));
	vec3 sun_c = LIGHT0_ENABLED ? LIGHT0_COLOR : vec3(1.0);
	float sun_e = LIGHT0_ENABLED ? LIGHT0_ENERGY : 0.0;
	vec3 L = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 1.0, 0.0);
	float mu = dot(d, L);
	// quyosh atrofidagi iliq halqa (Mie): tumanli Toshkent havosida keng va yumshoq
	sky += sun_c * sun_e * 0.06 * pow(max(mu, 0.0), 8.0) * (1.0 - night);

	if (d.y >= 0.0) {
		// tog'lar: ufq tumanida oqargan ko'kimtir siluet
		if (mountains > 0.01) {
			float az = atan(-d.x, d.z);
			float rh = ridge(az);
			float e = asin(clamp(d.y, 0.0, 1.0));
			if (e < rh) {
				vec3 mc = mix(sky_horizon_color.rgb * vec3(0.66, 0.74, 0.9), sky_horizon_color.rgb, 0.3);
				float snow = smoothstep(rh * 0.8, rh * 0.95, e) * smoothstep(0.045, 0.06, rh);   // faqat baland cho'qqilarda qor
				mc = mix(mc, sky_horizon_color.rgb * 1.08 + sun_c * 0.03, snow * 0.6);
				sky = mix(sky, mc, mountains * 0.75 * smoothstep(0.0, 0.002, rh - e + 0.001));
			}
		}
		// bulutlar: tekislikka proeksiya, ufqqa yaqin siqiladi va tumanga singadi
		if (cloud_cover > 0.001) {
			vec2 uv = d.xz / (d.y + 0.12) * 1.6 + wind_off;
			float n = fbm(uv);
			float n2 = fbm(uv * 2.7 + vec2(4.1, 1.7) + wind_off * 0.6);
			float cov = mix(0.72, 0.18, cloud_cover);
			float dens = smoothstep(cov, cov + 0.22, n * 0.75 + n2 * 0.25);
			if (!AT_CUBEMAP_PASS) {
				dens *= 0.85 + 0.15 * vnoise(uv * 14.0);   // mayda tolalar faqat ko'rinadigan osmonda
			}
			// quyoshga qaragan tomoni yorug', orqasi ko'kimtir-kulrang; oltin soatda qirralari to'q sariq
			float thick = smoothstep(cov, cov + 0.5, n);
			vec3 base = mix(sky_horizon_color.rgb * 0.92, vec3(0.42, 0.45, 0.5), thick * cloud_cover * 0.8);
			vec3 lit = base + sun_c * sun_e * (0.18 + 0.35 * pow(max(mu, 0.0), 3.0)) * (1.0 - thick * 0.6);
			lit += sun_c * sun_e * 0.5 * pow(max(mu, 0.0), 12.0) * (1.0 - dens) * 2.0;   // yupqa chetdan nur o'tadi
			lit = mix(lit, vec3(0.03, 0.035, 0.06), night * 0.92);
			float fade = smoothstep(0.0, 0.18, d.y);
			sky = mix(sky, lit, dens * fade * (0.55 + 0.45 * cloud_cover));
		}
		// yulduzlar (tunda, bulut yo'q joyda)
		if (!AT_CUBEMAP_PASS && night > 0.55) {
			vec2 g = d.xz / (d.y + 1.0) * 220.0;
			vec2 id = floor(g);
			float r = h21(id);
			float st = step(0.985, r) * smoothstep(0.5, 0.0, length(fract(g) - 0.5)) * (r - 0.985) * 60.0;
			sky += vec3(st) * smoothstep(0.55, 1.0, night) * smoothstep(0.05, 0.3, d.y) * (1.0 - cloud_cover);
		}
	} else {
		float cg = (v_angle - (PI * 0.5)) / (PI * 0.5);
		sky = mix(ground_horizon_color.rgb, ground_bottom_color.rgb, clamp(1.0 - pow(1.0 - cg, 1.0 / ground_curve), 0.0, 1.0));
	}

	// quyosh diski (ProceduralSkyMaterial dagidek)
	if (LIGHT0_ENABLED) {
		float sa = distance(d, L);
		if (sa < LIGHT0_SIZE) {
			sky = sun_c * sun_e;
		} else if (sa < sun_angle_max) {
			float c2 = (sa - LIGHT0_SIZE) / (sun_angle_max - LIGHT0_SIZE);
			sky = mix(sun_c * sun_e, sky, clamp(1.0 - pow(1.0 - c2, 1.0 / sun_curve), 0.0, 1.0));
		}
	}
	COLOR = sky;
}
