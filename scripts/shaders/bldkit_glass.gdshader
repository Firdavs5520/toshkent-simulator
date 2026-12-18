shader_type spatial;
// Deraza oynasi: aks + ichkari xona (interior mapping), tyul va pardalar, kechasi yonadigan chiroqlar.
// UV = oyna yuzasi 0..1; COLOR = (eni/4, bo'yi/4, tasodif, tur): tur 0 xona, .25 balkon, .5 zinapoya, .75 chiroq, 1 do'kon.
render_mode cull_back, depth_draw_opaque;

uniform float night = 0.0;
uniform float lit_share = 0.45;   // kechasi yonib turgan oynalar ulushi: kechqurun ko'p, yarim tunda kam, saharda yana bir oz (bld_kit.set_hour)
uniform float solo = 0.0;   // 1 = plain MeshInstance (landmarks), no per-instance data
uniform float sample2 = 0.0;   // 1 = yangi yorug'lik namunasi (Juma), bldkit_lm bilan bir xil
// oddiy uniform: instance uniform har bir uy oynasida 4096 lik buferni to'ldirib, uylar qora chiqardi (v0.9.100)

varying vec3 lp;      // modul fazosida nuqta
varying vec3 lcam;    // modul fazosida kamera
varying flat float ins_rand;
varying flat float vseed;   // flat: an interpolated seed carries per-pixel noise (GL compat) that the hashes blow up into speckle

float hash(float n) { return fract(sin(n) * 43758.5453); }

void vertex() {
	lp = VERTEX;
	lcam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	ins_rand = INSTANCE_CUSTOM.a;
	vseed = COLOR.b;
}

vec3 palette(float r) {
	// o'zbek uylari devor rangi: och sariq, oq, och yashil, pushti, havorang gul qog'oz
	vec3 c0 = vec3(0.86, 0.80, 0.66);
	vec3 c1 = vec3(0.90, 0.88, 0.84);
	vec3 c2 = vec3(0.72, 0.80, 0.70);
	vec3 c3 = vec3(0.86, 0.72, 0.70);
	vec3 c4 = vec3(0.70, 0.78, 0.86);
	if (r < 0.25) return c0;
	if (r < 0.5) return c1;
	if (r < 0.68) return c2;
	if (r < 0.84) return c3;
	return c4;
}

void fragment() {
	float kind = COLOR.a;
	vec2 sz = COLOR.rg * 4.0;
	bool curt = kind > 0.8 && kind < 0.9;   // curtain wall (mall/office): open floor behind tinted glass
	// landmark meshes are no MultiMesh instances: INSTANCE_CUSTOM is garbage there (flickered per pixel in game)
	float sd = solo > 0.5 ? fract(floor(vseed * 255.0 + 0.5) / 255.0 * 7.13) : fract(vseed * 7.13 + ins_rand * 3.71);   // landmarks: snap the seed, in game it carries tiny per-pixel noise that the hashes blew up into speckle
	vec2 uv = vec2(UV.x, 1.0 - UV.y);   // glTF: UV.y 0 = tepa; bu yerda 0 = past
	// xona: oyna orqasida, oyna tekisligidan ichkariga
	vec3 rd = normalize(lp - lcam);
	bool hall = kind > 0.6 && kind < 0.7;
	if (curt) {   // landmark glass faces any way in model space: build the room ray from the face itself (x along wall, y up)
		vec3 upv = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
		vec3 xv = cross(upv, NORMAL);
		if (length(xv) > 0.3) {
			xv = normalize(xv);
			vec3 vv = normalize(VERTEX);
			rd = vec3(dot(vv, xv), dot(vv, cross(NORMAL, xv)), dot(vv, NORMAL));
		}
	}
	float depth = kind > 0.2 && kind < 0.3 ? 1.0 : (kind > 0.9 ? 5.0 : (hall ? 14.0 : (curt ? 9.0 : 3.6)));
	vec3 p = vec3(uv * sz, 0.0);
	vec3 bmin = vec3(-0.7, -0.9, -depth);
	vec3 bmax = vec3(sz.x + 0.7, sz.y + 0.45, 0.0);
	if (curt) { bmin.x = -200.0; bmax.x = 200.0; }   // one open floor across all panes: no side walls
	vec3 t1 = (bmin - p) / rd;
	vec3 t2 = (bmax - p) / rd;
	vec3 tf = max(t1, t2);
	float t = min(min(tf.x, tf.y), tf.z);
	vec3 h = p + rd * t;
	vec3 wall = palette(sd);
	vec3 room;
	float face;   // 0 orqa devor, 1 yon, 2 pol, 3 shift
	if (t == tf.z) { room = wall; face = 0.0; }
	else if (t == tf.y) { room = rd.y > 0.0 ? vec3(0.92) : vec3(0.42, 0.28, 0.2); face = rd.y > 0.0 ? 3.0 : 2.0; }
	else { room = wall * 0.85; face = 1.0; }
	// gilam: orqa devorda (o'zbek uylarida devorga osilgan gilam) yoki polda
	if (face == 0.0 && hash(sd * 91.0) < 0.35) {
		vec2 g = vec2(h.x / sz.x, h.y);
		if (g.x > 0.2 && g.x < 0.8 && g.y > 0.2 && g.y < 1.9) {
			float pat = step(0.5, fract((g.x + g.y) * 6.0)) * 0.15;
			room = mix(vec3(0.5, 0.12, 0.1), vec3(0.62, 0.2, 0.14), pat);
		}
	}
	if (face == 2.0 && hash(sd * 17.0) < 0.6) {
		room = mix(room, vec3(0.45, 0.1, 0.09), 0.8);
	}
	// mebel: shkaf siluetlari orqa devor yonida
	if (face == 0.0 && h.y < 1.9 && (h.x < 0.2 || h.x > sz.x - 0.2) && hash(sd * 3.0) < 0.5) {
		room = vec3(0.36, 0.25, 0.17);
	}
	float dist_fade = exp(-(-h.z) * 0.18);
	float day_in = 0.11 * dist_fade;
	bool lit = hash(sd * 13.7 + floor(ins_rand * 50.0)) < lit_share;
	// har xil chiroq: iliq lampochka, neytral, sovuq LED, televizor nuri (miltillaydi), xira tungi chiroq
	float lk = hash(sd * 5.3 + 0.7);
	vec3 lamp = vec3(1.0, 0.76, 0.46);
	float lamp_k = 0.9;
	if (lk > 0.48) lamp = vec3(1.0, 0.9, 0.74);
	if (lk > 0.68) lamp = vec3(0.84, 0.92, 1.0);
	if (lk > 0.84) {
		float fl = 0.6 + 0.25 * sin(TIME * 7.0 + sd * 40.0) + 0.15 * sin(TIME * 17.3 + sd * 9.0);
		lamp = vec3(0.42, 0.58, 1.0) * fl;
		lamp_k = 0.55;
	}
	if (lk > 0.95) { lamp = vec3(1.0, 0.62, 0.32); lamp_k = 0.35; }
	lamp_k *= 0.75 + 0.5 * hash(sd * 23.0);
	vec3 inner = room * (day_in + (lit ? night * lamp_k : 0.0) * lamp * dist_fade);
	// zinapoya: pastki yarmi yashil/ko'k moy bo'yoq, yuqorisi oq, kechasi lampochka
	if (kind > 0.4 && kind < 0.6) {
		vec3 sw = h.y < 1.2 ? vec3(0.3, 0.5, 0.45) : vec3(0.85, 0.85, 0.8);
		// kechasi: ba'zi qavatda xira lampochka (iliq), ba'zisi qorong'i; avval hammasi bir xil yashil yonardi
		bool slit = hash(sd * 31.0 + floor(ins_rand * 50.0)) < 0.55;
		inner = sw * 0.12 * dist_fade * (1.0 - night) + night * (slit ? mix(sw, vec3(0.8, 0.78, 0.72), 0.55) * 0.55 * vec3(1.0, 0.84, 0.6) : sw * 0.012);   // lampochka ostida yashil bo'yoq xira zaytun
	}
	// balkon: ichida narsalar (qutilar, bankalar) qorong'i siluet
	if (kind > 0.2 && kind < 0.3) {
		float stuff = step(h.y, 0.6 + 0.5 * hash(floor(h.x * 2.0) + sd * 11.0));
		inner = mix(inner, vec3(0.06, 0.05, 0.04), stuff * 0.7);
	}
	// do'kon: kunduzi ham yorug', javonlar
	// do'kon: kunduzi ham yorug'; orqa va yon devorlarda javonlar, har bir tovar o'z rangida, pol plitka, shiftda lampalar
	if (kind > 0.9) {
		vec3 iw = mix(vec3(0.86, 0.84, 0.8), palette(hash(sd * 47.0)), 0.35);
		if (face < 1.5) {
			float yy = h.y + 0.9;                       // pol ustidan balandlik
			float coord = face == 0.0 ? h.x : -h.z;
			float band = fract(yy * 2.4);
			float inshelf = step(0.2, yy) * step(yy, 2.7);
			vec2 cell = vec2(floor(coord * 5.0), floor(yy * 2.4));
			vec3 goods = pow(palette(hash(cell.x * 7.1 + cell.y * 13.3 + sd * 5.0)), vec3(2.2)) * (0.7 + 0.8 * hash(cell.x * 3.3 + cell.y * 1.7 + sd));
			float item = step(0.14, fract(coord * 5.0)) * step(0.22, band) * step(band, 0.22 + 0.7 * (0.5 + 0.5 * hash(cell.x + cell.y * 5.0)));
			iw = mix(iw, goods, item * inshelf);
			iw = mix(iw, vec3(0.3, 0.29, 0.27), step(band, 0.07) * inshelf);
		}
		if (face == 2.0) iw = mix(vec3(0.66, 0.64, 0.6), vec3(0.56, 0.55, 0.52), step(0.5, fract(floor(h.x * 2.0) * 0.5 + floor(h.z * 2.0) * 0.5)));
		if (face == 3.0) iw = mix(vec3(0.95, 0.94, 0.9), vec3(1.6, 1.58, 1.5), step(0.8, fract(h.x * 0.8)) * step(0.5, fract(h.z * 0.6)));
		inner = iw * (0.24 * dist_fade + 0.06 + night * 0.6);
	}
	// tyul va pardalar
	float tul = 0.0;
	vec3 cur = vec3(0.0);
	float cw = 0.12 + 0.18 * hash(sd * 29.0);
	if (kind < 0.2) {
		if (hash(sd * 41.0) < 0.75) tul = 0.62 + 0.1 * sin(uv.x * 60.0) * sin(uv.y * 40.0);
		float side = min(uv.x, 1.0 - uv.x);
		vec3 cc = palette(hash(sd * 7.0));
		cc = mix(cc * vec3(0.8, 0.55, 0.45), cc, hash(sd * 8.0));
		if (side < cw && hash(sd * 19.0) < 0.7) { cur = cc * (0.55 + 0.15 * sin(uv.x * 120.0)); tul = 1.0; }
	}
	vec3 px = vec3(uv.x * sz.x, uv.y * sz.y, 0.0);
	if (kind < 0.2) {
		float st = hash(sd * 53.0);
		vec3 cc2 = palette(hash(sd * 61.0)) * vec3(0.75, 0.6, 0.5);
		if (st < 0.12) {
			// og'ir parda deyarli yopiq, o'rtasida tirqish
			float gap = abs(uv.x - 0.5 - 0.1 * (hash(sd * 3.3) - 0.5));
			if (gap > 0.035) { cur = cc2 * (0.5 + 0.12 * sin(uv.x * 140.0)); tul = 1.0; }
		} else if (st < 0.24) {
			// rulonli parda: yuqori qismi tushirilgan
			float drop = 1.0 - 0.25 - 0.5 * hash(sd * 71.0);
			if (uv.y > drop) { cur = mix(vec3(0.85, 0.8, 0.7), cc2, 0.4) * (0.6 + 0.04 * step(0.5, fract(uv.y * 30.0))); tul = 1.0; }
		}
		// lambrekin: tepada qisqa bezak parda
		if (st > 0.6 && st < 0.8 && uv.y > 0.9 - 0.04 * sin(uv.x * 18.0)) { cur = cc2 * 0.7; tul = 1.0; }
	}
	vec3 tul_col = cur == vec3(0.0) ? vec3(0.82, 0.82, 0.8) : cur;
	float tul_light = cur == vec3(0.0) ? (0.08 + (lit ? night * 0.7 : 0.0)) : (0.14 + (lit ? night * 0.35 : 0.0));
	inner = mix(inner, tul_col * tul_light, tul);
	// deraza tokchasidagi gullar (gultuvak + barglar), tyul oldida
	if (kind < 0.2 && hash(sd * 83.0) < 0.42) {
		float np = 1.0 + floor(hash(sd * 89.0) * 3.0);
		for (float k = 0.0; k < 3.0; k += 1.0) {
			if (k >= np) break;
			float cx = sz.x * (0.18 + 0.64 * hash(sd * 97.0 + k * 13.1));
			float ph = 0.1 + 0.05 * hash(sd * 7.7 + k);
			float pw = 0.06 + 0.03 * hash(sd * 5.1 + k);
			float dx = px.x - cx;
			vec3 pot = hash(sd * 3.9 + k) < 0.6 ? vec3(0.55, 0.26, 0.15) : vec3(0.85, 0.85, 0.82);
			if (px.y < ph && abs(dx) < pw * (0.8 + 0.2 * px.y / ph)) inner = pot * (0.1 + (lit ? night * 0.25 : 0.0) + 0.06);
			vec2 lv = vec2(dx, (px.y - ph - 0.09) * 1.25);
			float lr = 0.1 + 0.06 * hash(sd * 1.3 + k) + 0.025 * sin(atan(lv.y, lv.x) * 7.0 + k * 3.0);
			if (px.y > ph - 0.01 && length(lv) < lr) {
				float shade = 0.5 + 0.5 * sin(dx * 60.0 + px.y * 40.0);
				inner = mix(vec3(0.08, 0.2, 0.06), vec3(0.16, 0.34, 0.1), shade) * (0.55 + (lit ? night * 0.3 : 0.0));
			}
		}
	}
	// katta zal (masjid, teatr): oq devor, ko'k koshin belbog', kechasi qandil yorug'i
	if (hall) {
		vec3 hw = vec3(0.92, 0.9, 0.85);
		if (h.y > 1.2 && h.y < 2.0) hw = vec3(0.12, 0.35, 0.55);
		if (face == 2.0) hw = vec3(0.3, 0.1, 0.08);   // dark maroon carpet: bright red read as flag stripes through the lattice from above
		float glow = exp(-length(h.xy - vec2(sz.x * 0.5, sz.y + 2.0)) * 0.25);
		inner = hw * (mix(0.085, 0.05, step(0.5, sample2)) * dist_fade + night * (0.6 + glow * 1.5)) * vec3(1.0, 0.92, 0.8);
		tul = 0.0;
	}
	// parda devor: ochiq qavat, shiftda yorug' panellar to'ri, kul rang pol, ichi kunduzi ham yorug'
	if (curt) {
		vec3 iw = vec3(0.86, 0.85, 0.82);
		if (face == 3.0) {
			// light strips parallel to the facade: depend on depth only, so they run on unbroken across pane joints
			float g = fract(h.z / 2.4);
			float pan = step(0.42, g) * step(g, 0.58);
			float aa = clamp(fwidth(h.z / 2.4) * 3.0, 0.0, 1.0);   // far away the strips melt into their mean (no shimmer)
			iw = mix(mix(vec3(0.72), vec3(1.0, 0.98, 0.92) * 1.9, pan), vec3(0.88, 0.87, 0.84), aa);
		}
		if (face == 2.0) iw = vec3(0.5, 0.49, 0.47);
		if (face == 0.0 && hash(floor(h.x / 2.5) + sd * 31.0) < 0.3) iw = palette(hash(floor(h.x / 2.5) + sd * 7.0)) * 0.9;   // shop fronts inside
		inner = iw * (0.16 * dist_fade + night * 0.7);
		tul = 0.0;
	}
	// chiroq (podyezd lampasi)
	if (kind > 0.7 && kind < 0.8) {
		inner = mix(vec3(0.5, 0.5, 0.48) * 0.4, vec3(1.0, 0.85, 0.6) * 4.0, night);
	}
	// iflos oyna: pastki chetlarda chang
	float dirt = smoothstep(0.25, 0.0, uv.y) * 0.25 + 0.05;
	ALBEDO = vec3(0.02) + vec3(0.12, 0.11, 0.09) * dirt;
	// osmon aksi (Fresnel): qiya qaraganda oyna ko'proq osmonni ko'rsatadi
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 sky = mix(vec3(0.32, 0.38, 0.44), vec3(0.55, 0.66, 0.78), clamp(-rd.y * 2.0 + 0.5, 0.0, 1.0));
	EMISSION = inner * (1.0 - fres * 0.6) + sky * (0.06 + fres * 0.5) * (1.0 - night * 0.85);
	if (curt) {
		vec3 tint = vec3(0.62, 0.78, 0.82);
		// mirror of a vertical pane: looking up shows sky, looking down shows the paved square
		vec3 env = mix(vec3(0.2, 0.2, 0.19), mix(vec3(0.62, 0.68, 0.72), vec3(0.34, 0.5, 0.72), clamp(rd.y * 2.2, 0.0, 1.0)), smoothstep(-0.12, 0.06, rd.y));
		float pane = hash(floor(p.x / 1.5) * 1.7 + floor(p.y / 4.0) * 5.3 + sd * 13.0);
		env *= 0.88 + pane * 0.24;
		EMISSION = inner * tint * (1.0 - fres * 0.7) + env * tint * (0.24 + fres * 0.6) * (1.0 - night * 0.85);
		// mullions about every 1.5 m and a transom about every 3 m: thin aluminium lines
		vec2 q = fract(uv * max(vec2(1.0), round(sz / vec2(1.5, 3.0))));   // even bays per pane, a bar on each pane edge
		float mul = max(step(q.x, 0.035), step(q.y, 0.02));
		EMISSION = mix(EMISSION, vec3(0.42, 0.44, 0.47) * (1.0 - night * 0.8), mul);
		ALBEDO = mix(ALBEDO, vec3(0.5, 0.52, 0.55), mul);
	}
	// oddiy uylar (kind < 0.2) ham: soya tomonda oyna ichi qorong'i, uzoqdan oq/sariq dog' bo'lib yonmaydi
	if ((solo > 0.5 && sample2 > 0.5) || (solo < 0.5 && kind < 0.2)) {
		// mashhur binolar: kunduzi ichkari quyosh tushgan tomonda yorug', soya tomonida qorong'i (avval hamma oyna
		// bir xil "yonib" turardi). Ichki rangning 3/4 qismi ALBEDO ga o'tadi va tashqi soya/quyoshga bo'ysunadi.
		vec3 ip = (curt ? inner * vec3(0.62, 0.78, 0.82) * (1.0 - fres * 0.7) : inner * (1.0 - fres * 0.6)) * (1.0 - night) * 0.75;
		EMISSION = max(EMISSION - ip, vec3(0.0));
		ALBEDO += ip * 0.4;   // haqiqiy foto: kunduzi ichkari tashqaridan ancha qorong'i (oyna asosan osmonni aks ettiradi)
	}
	ROUGHNESS = 0.04 + dirt * 0.3;
	METALLIC = 0.0;
	SPECULAR = 0.6;
}
