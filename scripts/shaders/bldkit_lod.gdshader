shader_type spatial;
// Panel uyning uzoq LOD devori: Blenderda pishirilgan fasad atlasi (tools/bldkit/kit.py bake).
// Har oraliq/qavat uchun modul bld_kit.gd dagi qoidalar bilan AYNAN bir xil tanlanadi (h32 hash),
// shuning uchun 230 m da yaqin modullardan LOD ga o'tish deyarli bilinmaydi.
// UV = (oraliq raqami, balandlik m); UV2 = (cnt + 1024*qavatlar + 65536*podyezdlar, bayroqlar + 32*qirra);
// COLOR = (bino rangi, urug'/2^24).
render_mode cull_back;

uniform sampler2D lod_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D lod_data : filter_linear_mipmap, repeat_disable;
uniform sampler2D lod_nrm : hint_normal, filter_linear_mipmap, repeat_disable;
uniform float night = 0.0;
uniform float lit_share = 0.45;
uniform float BW = 3.2;
uniform float FH = 2.8;
uniform float PL = 0.9;
uniform float PAR = 0.5;

varying flat ivec4 info;   // cnt, lv, nent, flags
varying flat int edge_i;
varying flat int seed;
varying vec3 tint;

int h32(int a, int b, int c) {
	uint x = (uint(a) * 73856093u) ^ (uint(b) * 19349663u) ^ (uint(c) * 83492791u);
	x = (x ^ (x >> 13u)) * 1274126177u;
	x = x ^ (x >> 16u);
	return int(x & 0x7fffffffu);
}
float hf(int a, int b, int c) { return float(h32(a, b, c) % 100000) / 100000.0; }

void vertex() {
	int px = int(UV2.x + 0.5);
	int py = int(UV2.y + 0.5);
	info = ivec4(px % 1024, (px / 1024) % 64, px / 65536, py % 32);   // lv 6 bit: 16+ qavat (m9)
	edge_i = py / 32;
	seed = int(COLOR.a * 16777216.0 + 0.5);
	tint = COLOR.rgb;
}

// atlas kataklari (kit.py LOD_ROWS): qator boshi va balandligi px da, 1024x512
uniform float RU = 0.0;   uniform float HU = 112.0;
uniform float RS = 112.0; uniform float HS = 112.0;
uniform float RG = 224.0; uniform float HG = 148.0;
uniform float RP = 372.0; uniform float HP = 21.6;

int style_of(float x) { return x < 0.38 ? 0 : (x < 0.52 ? 1 : 2); }   // wood, wood_brown, pvc

void fragment() {
	int cnt = info.x; int lv = info.y; int nent = info.z; int flags = info.w;
	bool blank = (flags & 1) != 0;
	bool ent_edge = (flags & 2) != 0;
	bool road = (flags & 4) != 0;
	bool nobalc = (flags & 8) != 0;
	bool dark = (flags & 16) != 0;   // tashlandiq bino: hech qachon chiroq yonmaydi
	float u = UV.x;
	float y = UV.y;
	int c = clamp(int(floor(u)), 0, max(cnt - 1, 0));
	float fu = u - float(c);
	float top = PL + float(lv) * FH;
	int f = y < PL + FH ? 0 : int(floor((y - PL) / FH));
	bool par = y >= top;
	f = min(f, lv - 1);
	// podyezd ustunlari
	bool ent = false;
	if (ent_edge && !blank) {
		for (int k = 0; k < 16; k++) {
			if (k >= nent) break;
			int ec = clamp(int((float(k) + 0.5) * float(cnt) / float(nent)), 0, cnt - 1);
			if (ec == c) ent = true;
		}
	}
	int stride = 2 + h32(seed, 3, 0) % 2;
	int phase = h32(seed, 4, 0) % stride;
	bool orn = hf(seed, 5, 0) < 0.4;
	float gf_bars = hf(seed, 6, 0);
	int col_key = h32(seed, edge_i, c);
	bool two = !blank && hf(col_key, 1, 0) < 0.3;
	bool balc = !blank && !ent && (c + phase) % stride == 0 && c > 0 && c < cnt - 1 && !nobalc;
	int r = h32(col_key, f, 7);
	int st = style_of(hf(r, 3, 0));
	float row; float rh; int cell; float vloc;
	if (par) {
		row = RP; rh = HP; cell = 0; vloc = clamp((y - top) / (PAR + 0.04), 0.0, 1.0);
	} else if (f == 0) {
		row = RG; rh = HG; vloc = y / (PL + FH);
		if (blank) cell = 6;
		else if (ent) cell = 5;
		else if (road && c > 0 && c < cnt - 1 && hf(col_key, 9, 0) < 0.7) cell = 7;
		else {
			bool bars = hf(r, 4, 0) < gf_bars;
			if (two) cell = 3;
			else if (bars) cell = st == 2 ? 4 : 3;
			else cell = st;
		}
	} else {
		vloc = (y - PL - float(f) * FH) / FH;
		row = RU; rh = HU;
		if (blank) {
			row = RS; rh = HS;
			cell = (orn && f >= 1 && f < lv - 1 && c % 2 == 0) ? 2 : 1;
		} else if (ent) {
			row = RS; rh = HS; cell = 0;
		} else if (balc) {
			float bk = hf(h32(col_key, f, 21), 1, 0);
			int kind = bk < 0.33 ? 0 : (bk < 0.7 ? 1 : 2);   // open, alu, diy
			if (kind == 0) cell = 7;
			else if (f == lv - 1) { row = RS; rh = HS; cell = kind == 1 ? 3 : 4; }
			else cell = kind == 1 ? 5 : 6;
		} else if (two) {
			cell = st == 2 ? 4 : 3;
		} else {
			cell = st;
		}
	}
	vec2 px = vec2((float(cell) + fu) * BW * 40.0, row + (1.0 - vloc) * rh);
	vec2 tuv = px / vec2(1024.0, 512.0);
	// hosilalar uzluksiz koordinatadan (katak chegarasida mip sakramasin)
	vec2 dx = dFdx(vec2(u * BW * 40.0 / 1024.0, -y * 40.0 / 512.0));
	vec2 dy = dFdy(vec2(u * BW * 40.0 / 1024.0, -y * 40.0 / 512.0));
	vec4 a = textureGrad(lod_tex, tuv, dx, dy);
	vec3 d = textureGrad(lod_data, tuv, dx, dy).rgb;
	vec3 alb = a.rgb * mix(vec3(1.0), tint, d.r);
	float glass = d.g;
	// oynalar: kechasi tasodifiy yorug' xonalar
	float wid = hf(col_key, f, 77);
	vec3 lamp = wid < 0.8 ? vec3(1.0, 0.78, 0.48) : vec3(0.85, 0.92, 1.0);
	bool lit = !dark && hf(r, 13, 0) < lit_share;
	EMISSION = glass * (vec3(0.05, 0.055, 0.06) + (lit ? night * 0.85 : 0.0) * lamp * 0.6);
	ALBEDO = mix(alb, vec3(0.03), glass * 0.6);
	NORMAL_MAP = textureGrad(lod_nrm, tuv, dx, dy).rgb;
	ROUGHNESS = mix(0.9, 0.08, glass);
	SPECULAR = mix(0.4, 0.6, glass);
	AO = mix(1.0, d.b, 0.5);
}
