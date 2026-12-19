extends RefCounted
## O'yinchi qahramoni: Ko'zgu sozlamasi ma'lumotlari (yuz, teri, soch, soqol, gavda, kiyim, ism)
## va uni modelga kiydirish. Saqlashda state.hero (faqat son, matn va lug'at: xavfsiz).
## Geometriya: hero_mesh.gd. Gavda: body_shape.gd. Sahna: creator.gd.

const HeroMesh = preload("res://scripts/hero_mesh.gd")
const BodyShape = preload("res://scripts/body_shape.gd")

## Teri ranglari: ochiqdan qoraygacha (O'zbekistondagi tabiiy oraliq).
const SKINS := [Color(0.93, 0.78, 0.66), Color(0.88, 0.7, 0.57), Color(0.84, 0.64, 0.5), Color(0.8, 0.6, 0.46),
	Color(0.74, 0.54, 0.4), Color(0.67, 0.48, 0.35), Color(0.58, 0.41, 0.3), Color(0.48, 0.33, 0.24)]
const HAIR_COLS := [["Qora", Color(0.035, 0.03, 0.03)], ["To'q jigarrang", Color(0.08, 0.055, 0.04)], ["Jigarrang", Color(0.17, 0.11, 0.07)],
	["Kashtan", Color(0.26, 0.14, 0.07)], ["Och jigarrang", Color(0.38, 0.26, 0.15)], ["Kulrang", Color(0.42, 0.41, 0.4)]]
const EYE_COLS := [["Qo'ng'ir", Color(0.36, 0.2, 0.09)], ["To'q qo'ng'ir", Color(0.18, 0.1, 0.05)], ["Yong'oq", Color(0.42, 0.33, 0.14)],
	["Yashil", Color(0.26, 0.38, 0.2)], ["Kulrang-ko'k", Color(0.36, 0.45, 0.52)]]
const HAIRS := [["kalta", "Kalta"], ["klassik", "Klassik"], ["fade", "Feyd"], ["tepasi_uzun", "Tepasi uzun"], ["jingalak", "Jingalak"], ["uzun", "Uzun"],
	["harbiy", "Harbiycha"], ["yon_taroq", "Yonga taralgan"], ["orqaga", "Orqaga taralgan"], ["andercut", "Andercut"], ["kirpi", "Kirpi"],
	["oldinga", "Oldinga taralgan"], ["jingalak_kalta", "Kalta jingalak"], ["tolqin", "To'lqinli"], ["kal", "Taqir"]]
const HAIRS_F := [["kare", "Kare"], ["yelkagacha", "Yelkagacha"], ["uzun_tekis", "Uzun tekis"], ["uzun_jingalak", "Uzun jingalak"],
	["ot_dumi", "Ot dumi"], ["tugun", "Tugun"], ["kalta", "Kalta"]]
## Jinsga mos turmaklar ro'yxati.
static func hairs(h: Dictionary) -> Array:
	return HAIRS_F if int(h.get("sex", 0)) == 1 else HAIRS
const BEARDS := [["yoq", "Yo'q"], ["moylov", "Mo'ylov"], ["echki", "Echki soqol"], ["kalta", "Kalta soqol"], ["qalin", "Qalin soqol"]]
const TOPS := [["futbolka", "Futbolka"], ["polo", "Polo"], ["koylak", "Ko'ylak"], ["sviter", "Sviter"], ["xudi", "Xudi"], ["kurtka", "Kurtka"]]
const BOTTOMS := [["jinsi", "Jinsi shim"], ["klassik", "Klassik shim"], ["sport", "Sport shim"], ["shorti", "Shorti"]]
const SHOES := [["krossovka", "Krossovka"], ["kedi", "Kedi"], ["tufli", "Tufli"]]
## Mato turi (cloth shader kind) har kiyimga.
## MakeHuman (CC0) qahramon qismlari: assets/people/hero_mh/m/<id>.glb (tools/mh/fit.py)
const MH_HAIRS := [["short02", "Klassik"], ["short04", "Orqaga taralgan"], ["short01", "Tartibsiz"]]
const MH_TOPS := [["male_casualsuit01", "Ko'ylak va jinsi"], ["male_casualsuit03", "Chiziqli ko'ylak"], ["male_casualsuit05", "Kurtka"],
	["male_elegantsuit01", "Kostyum"], ["male_worksuit01", "Kombinezon"]]
const MH_SHOES := [["shoes01", "Jigarrang tufli"], ["shoes04", "Qora tufli"], ["shoes02", "Krossovka"], ["shoes03", "Etik"]]
const MH_EYES := ["jigar", "qora", "yongoq", "jigar", "jigar"]
## Yigit qahramon MakeHuman tanasida (realistik); qiz hozircha eski tanada.
static func is_mh(h: Dictionary) -> bool:
	return int(h.get("sex", 0)) == 0

const CLOTH_KIND := {"futbolka": 0, "polo": 9, "koylak": 6, "sviter": 2, "xudi": 3, "kurtka": 8,
	"jinsi": 1, "klassik": 10, "sport": 7, "shorti": 1, "krossovka": 4, "kedi": 11, "tufli": 5}
const CLOTH_COLS := [["Oq", Color(0.9, 0.9, 0.88)], ["Qora", Color(0.07, 0.07, 0.08)], ["To'q ko'k", Color(0.1, 0.15, 0.3)],
	["Jinsi ko'k", Color(0.17, 0.26, 0.42)], ["Kulrang", Color(0.42, 0.43, 0.45)], ["Bej", Color(0.68, 0.6, 0.47)],
	["Zaytun", Color(0.3, 0.33, 0.22)], ["Bordo", Color(0.38, 0.08, 0.1)], ["Osmon", Color(0.45, 0.62, 0.8)],
	["Qizil", Color(0.66, 0.12, 0.12)], ["Jigarrang", Color(0.3, 0.2, 0.13)], ["Moviy-yashil", Color(0.1, 0.33, 0.35)]]
## Gavda surgichlari: [kalit, nom]. -1..1
const BODY := [["height", "Bo'y"], ["weight", "Vazn"], ["muscle", "Mushak"], ["shoulder", "Yelka kengligi"], ["leg", "Oyoq uzunligi"], ["slouch", "Qomat"]]
## interiors.gd BIRTH_PLACES bilan bir xil tartib (DXM anketasi shu indeksni oladi).
const PLACES := ["Toshkent sh., Chilonzor tumani", "Toshkent sh., Yunusobod tumani", "Toshkent sh., Mirzo Ulug'bek tumani",
	"Toshkent sh., Shayxontohur tumani", "Samarqand viloyati", "Farg'ona viloyati", "Andijon viloyati", "Namangan viloyati",
	"Buxoro viloyati", "Qashqadaryo viloyati", "Surxondaryo viloyati", "Xorazm viloyati", "Qoraqalpog'iston Respublikasi"]
const NAMES := ["Sardor", "Jasurbek", "Bekzod", "Doniyor", "Javohir", "Otabek", "Sherzod", "Ulug'bek", "Azizbek", "Shoxruh", "Farrux", "Islom", "Akmal", "Temur", "Asadbek"]
const FAMS := ["Karimov", "Rahimov", "Tursunov", "Yusupov", "Ergashev", "Qodirov", "Nazarov", "Saidov", "Xolmatov", "Abdullayev", "Mirzayev", "Usmonov", "Rasulov", "Sobirov"]
const NAMES_F := ["Malika", "Dilnoza", "Madina", "Nilufar", "Sevara", "Shahnoza", "Kamola", "Mohira", "Feruza", "Munisa", "Zarina", "Gulnoza", "Dildora", "Laylo", "Iroda"]
const OTAS := ["Akmal", "Bahodir", "Rustam", "Anvar", "Shuhrat", "Olim", "Farhod", "Ravshan", "Ilhom", "Zafar", "Nodir", "Erkin", "Hamid", "Jamshid"]

## Yangi qahramon (odatiy ko'rinish).
static func default_hero() -> Dictionary:
	var face := {}
	for f in HeroMesh.FACE:
		face[f[0]] = 0.0
	var body := {}
	for b in BODY:
		body[b[0]] = 0.0
	return {"v": 1, "fam": "Karimov", "ism": "Sardor", "ota": "Akmal o'g'li", "day": 14, "mon": 3, "year": 2005, "place": 4,
		"face": face, "body": body, "skin": 3, "skin_k": 0.0, "eye": 0, "hair": "klassik", "hair_col": 0, "beard": "yoq", "stubble": 0.25, "mark": 0, "sex": 0, "voice": 1,
		"age": 0.1, "top": "futbolka", "top_col": 0, "bot": "jinsi", "bot_col": 3, "shoe": "krossovka", "shoe_col": 0,
		"mh_hair": "short02", "mh_top": "male_casualsuit01", "mh_shoe": "shoes01"}

## Tayyor obrazlar: [nom, o'zgarishlar]. Qolgani default_hero dan.
const PRESETS := [
	["Viloyatlik yigit", {"mh_hair": "short04", "mh_top": "male_casualsuit03", "mh_shoe": "shoes04", "skin": 4, "hair": "kalta", "beard": "yoq", "stubble": 0.35, "top": "polo", "top_col": 6, "bot": "klassik", "bot_col": 1, "shoe": "tufli", "shoe_col": 1,
		"face": {"jaw": 0.4, "cheekbone": 0.4, "nose_len": 0.2, "brow_d": 0.3}, "body": {"muscle": 0.3, "shoulder": 0.2}}],
	["Talaba", {"mh_hair": "short01", "mh_top": "male_casualsuit01", "mh_shoe": "shoes02", "skin": 2, "hair": "tepasi_uzun", "beard": "yoq", "stubble": 0.1, "top": "xudi", "top_col": 4, "bot": "jinsi", "bot_col": 3, "shoe": "krossovka", "shoe_col": 0,
		"face": {"face_len": 0.3, "jaw": -0.3, "eye_size": 0.3, "chin_l": 0.2}, "body": {"weight": -0.4, "height": 0.2}}],
	["Mahalla bolasi", {"mh_hair": "short04", "mh_top": "male_casualsuit05", "mh_shoe": "shoes02", "skin": 5, "hair": "fade", "beard": "moylov", "stubble": 0.5, "top": "sviter", "top_col": 1, "bot": "sport", "bot_col": 1, "shoe": "krossovka", "shoe_col": 1,
		"face": {"jaw": 0.6, "chin_w": 0.4, "nose_w": 0.3, "brow_h": -0.4}, "body": {"muscle": 0.6, "weight": 0.2}}],
	["Ofis xodimi", {"mh_hair": "short02", "mh_top": "male_elegantsuit01", "mh_shoe": "shoes04", "skin": 3, "hair": "klassik", "beard": "kalta", "stubble": 0.3, "top": "koylak", "top_col": 8, "bot": "klassik", "bot_col": 2, "shoe": "tufli", "shoe_col": 10,
		"face": {"cheek": 0.2, "lips": 0.2, "nose_bridge": 0.3}, "body": {"weight": 0.1}}],
	["Usta", {"mh_hair": "short01", "mh_top": "male_worksuit01", "mh_shoe": "shoes03", "skin": 6, "hair": "jingalak", "beard": "qalin", "stubble": 0.6, "top": "kurtka", "top_col": 6, "bot": "jinsi", "bot_col": 1, "shoe": "kedi", "shoe_col": 1,
		"face": {"head_w": 0.3, "jaw": 0.5, "nose_len": 0.4, "ears": 0.3}, "body": {"muscle": 0.4, "weight": 0.5, "height": -0.2}, "age": 0.45}],
	["Talaba qiz", {"sex": 1, "skin": 2, "hair": "ot_dumi", "hair_col": 1, "top": "xudi", "top_col": 9, "bot": "jinsi", "bot_col": 3, "shoe": "krossovka", "shoe_col": 0,
		"face": {"eye_size": 0.3, "lips": 0.2, "jaw": -0.3, "chin_l": -0.1}, "body": {"weight": -0.3, "height": -0.1}}],
	["Ofisdagi opa", {"sex": 1, "skin": 3, "hair": "kare", "hair_col": 0, "top": "koylak", "top_col": 0, "bot": "klassik", "bot_col": 1, "shoe": "tufli", "shoe_col": 1,
		"face": {"cheekbone": 0.3, "nose_len": -0.2, "lips": 0.1}, "body": {"weight": 0.05}, "age": 0.25}],
]

static func preset(i: int, base: Dictionary) -> Dictionary:
	var h := base.duplicate(true)
	var p: Dictionary = PRESETS[i][1]
	set_sex(h, int(p.get("sex", 0)))
	for f in HeroMesh.FACE:
		h["face"][f[0]] = 0.0
	for b in BODY:
		h["body"][b[0]] = 0.0
	for k in p:
		if k == "face" or k == "body":
			for kk in p[k]:
				h[k][kk] = p[k][kk]
		else:
			h[k] = p[k]
	return h

## Tasodifiy, lekin tabiiy qahramon (ism o'zgarmaydi).
static func randomize(base: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var h := base.duplicate(true)
	for f in HeroMesh.FACE:
		h["face"][f[0]] = clampf(rng.randfn(0.0, 0.38), -1.0, 1.0)
	for b in BODY:
		h["body"][b[0]] = clampf(rng.randfn(0.0, 0.35), -1.0, 1.0)
	h["skin"] = rng.randi_range(1, 6)
	h["skin_k"] = rng.randf_range(-0.4, 0.4)
	h["eye"] = [0, 0, 1, 1, 2, 3, 4][rng.randi() % 7]
	var hs := hairs(h)
	h["hair"] = hs[rng.randi() % (hs.size() - 1)][0]
	h["hair_col"] = [0, 0, 0, 1, 1, 2, 3][rng.randi() % 7]
	h["beard"] = BEARDS[rng.randi() % BEARDS.size()][0] if rng.randf() < 0.55 else "yoq"
	h["stubble"] = rng.randf_range(0.0, 0.6)
	if int(h.get("sex", 0)) == 1:
		h["beard"] = "yoq"
		h["stubble"] = 0.0
	h["age"] = rng.randf_range(0.0, 0.5)
	h["top"] = TOPS[rng.randi() % TOPS.size()][0]
	h["bot"] = BOTTOMS[rng.randi() % 3][0]
	h["shoe"] = SHOES[rng.randi() % SHOES.size()][0]
	h["top_col"] = rng.randi() % CLOTH_COLS.size()
	h["bot_col"] = [1, 2, 3, 4, 5, 10][rng.randi() % 6]
	h["shoe_col"] = [0, 1, 10][rng.randi() % 3]
	return h

static func random_name(h: Dictionary, rng: RandomNumberGenerator) -> void:
	var fem := int(h.get("sex", 0)) == 1
	h["ism"] = (NAMES_F if fem else NAMES)[rng.randi() % NAMES.size()]
	h["fam"] = FAMS[rng.randi() % FAMS.size()] + ("a" if fem else "")
	h["ota"] = OTAS[rng.randi() % OTAS.size()] + (" qizi" if fem else " o'g'li")

## Jinsni almashtiradi: ism, familiya, otasining ismi va soqol mos keladi.
static func set_sex(h: Dictionary, sex: int) -> void:
	if int(h.get("sex", 0)) == sex:
		return
	h["sex"] = sex
	var fem := sex == 1
	var fam := String(h["fam"])
	if fem and not fam.ends_with("a"):
		h["fam"] = fam + "a"
	elif not fem and fam.ends_with("va"):
		h["fam"] = fam.left(fam.length() - 1)
	var ota := String(h["ota"]).replace(" o'g'li", "").replace(" qizi", "")
	h["ota"] = ota + (" qizi" if fem else " o'g'li")
	var i := (NAMES if fem else NAMES_F).find(String(h["ism"]))
	h["ism"] = (NAMES_F if fem else NAMES)[maxi(i, 0)]
	if fem:
		h["beard"] = "yoq"
		h["stubble"] = 0.0
		h["hair"] = "yelkagacha"
	else:
		h["hair"] = "klassik"
		h["stubble"] = 0.25

## Saqlangan lug'atni tekshiradi: noma'lum kalit/uslub bo'lsa odatiy qiymat (buzilgan saqlash qotirmasin).
## Yuzdagi belgi: xol yoki chandiq (teri shaderida chiziladi, body_shader "mark").
## Ovoz turi: kelajakdagi ovozli gaplar shu tembrda yoziladi (hozircha saqlanadi).
const VOICES := [["past", "Past, yo'g'on"], ["orta", "O'rtacha"], ["baland", "Baland, yosh"], ["xirildoq", "Xirildoq"]]
const MARKS := [["yoq", "Yo'q"], ["xol_chap", "Xol: chap yonoq"], ["xol_ong", "Xol: o'ng yonoq"], ["xol_lab", "Xol: lab ustida"],
	["chandiq_qosh", "Chandiq: qosh"], ["chandiq_yonoq", "Chandiq: yonoq"]]

static func sanitize(h) -> Dictionary:
	var d := default_hero()
	if not (h is Dictionary):
		return d
	for k in d:
		if not h.has(k):
			continue
		var v = h[k]
		if typeof(d[k]) == TYPE_DICTIONARY and v is Dictionary:
			for kk in d[k]:
				if v.has(kk) and (typeof(v[kk]) == TYPE_FLOAT or typeof(v[kk]) == TYPE_INT):
					d[k][kk] = clampf(float(v[kk]), -1.0, 1.0)
		elif typeof(d[k]) == TYPE_STRING and v is String:
			d[k] = String(v).substr(0, 32)
		elif (typeof(d[k]) == TYPE_INT or typeof(d[k]) == TYPE_FLOAT) and (typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT):
			d[k] = v if typeof(d[k]) == TYPE_FLOAT else int(v)
	for pair in [["hair", HAIRS + HAIRS_F], ["beard", BEARDS], ["top", TOPS], ["bot", BOTTOMS], ["shoe", SHOES], ["mh_hair", MH_HAIRS], ["mh_top", MH_TOPS], ["mh_shoe", MH_SHOES]]:
		var ok := false
		for it in pair[1]:
			if it[0] == d[pair[0]]:
				ok = true
		if not ok:
			d[pair[0]] = default_hero()[pair[0]]
	d["skin"] = clampi(int(d["skin"]), 0, SKINS.size() - 1)
	d["place"] = clampi(int(d["place"]), 0, PLACES.size() - 1)
	d["year"] = clampi(int(d["year"]), 1985, 2007)
	d["mon"] = clampi(int(d["mon"]), 1, 12)
	var mdays := [31, 29 if int(d["year"]) % 4 == 0 else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	d["day"] = clampi(int(d["day"]), 1, mdays[int(d["mon"]) - 1])
	d["age"] = clampf(float(d["age"]), 0.0, 1.0)
	d["stubble"] = clampf(float(d["stubble"]), 0.0, 1.0)
	d["skin_k"] = clampf(float(d["skin_k"]), -1.0, 1.0)
	d["hair_col"] = clampi(int(d["hair_col"]), 0, HAIR_COLS.size() - 1)
	d["eye"] = clampi(int(d["eye"]), 0, EYE_COLS.size() - 1)
	d["mark"] = clampi(int(d["mark"]), 0, MARKS.size() - 1)
	d["sex"] = clampi(int(d["sex"]), 0, 1)
	d["voice"] = clampi(int(d["voice"]), 0, VOICES.size() - 1)
	if d["sex"] == 1:
		d["beard"] = "yoq"
		d["stubble"] = 0.0
	for k in ["top_col", "bot_col", "shoe_col"]:
		d[k] = clampi(int(d[k]), 0, CLOTH_COLS.size() - 1)
	return d

static func skin_col(h: Dictionary) -> Color:
	var i := int(h.get("skin", 3))
	var k: float = h.get("skin_k", 0.0)
	var c: Color = SKINS[clampi(i, 0, SKINS.size() - 1)]
	return c.lerp(Color(0.95, 0.8, 0.68) if k < 0.0 else Color(0.45, 0.31, 0.22), absf(k) * 0.25)

static func hair_col(h: Dictionary) -> Color:
	var c: Color = HAIR_COLS[clampi(int(h.get("hair_col", 0)), 0, HAIR_COLS.size() - 1)][1]
	return c.lerp(Color(0.5, 0.49, 0.48), clampf(float(h.get("age", 0.0)) - 0.35, 0.0, 1.0) * 0.6)

## Humanoid.build uchun opts.
static func opts(h: Dictionary) -> Dictionary:
	return {"hero": h, "female": int(h.get("sex", 0)) == 1, "hair_len": 0.0 if h["hair"] == "kal" else 0.4, "beard": float(h["stubble"]) * 0.75, "long_sleeve": true,
		"body": body_dict(h["body"])}

## Gavda surgichlari -> body_shape.gd lug'ati.
static func body_dict(b: Dictionary) -> Dictionary:
	var leg := 1.0 + float(b.get("leg", 0.0)) * 0.05
	var hgt := float(b.get("height", 0.0))
	return {"thigh": leg + hgt * 0.04, "calf": leg + hgt * 0.04, "torso": 1.0 + hgt * 0.025 - (leg - 1.0) * 0.4, "arm": 1.0 + hgt * 0.035 + (leg - 1.0) * 0.3,
		"head": 1.0, "neck": 1.0, "shoulder": 1.0 + float(b.get("shoulder", 0.0)) * 0.07, "hip": 1.0,
		"weight": clampf(float(b.get("weight", 0.0)), -0.5, 1.0), "muscle": clampf(0.3 + float(b.get("muscle", 0.0)) * 0.7, 0.0, 1.0),
		"slouch": float(b.get("slouch", 0.0)) * 0.5, "tilt": 0.0}

# ---------------------------------------------------------------- shaderlar

static var _cloth_sh: Shader
static var _hair_sh: Shader
static var _eye_sh: Shader
static var _card_sh: Shader
static var _body_sh: Shader

const BUMP := """
vec3 bump_n(vec3 n, vec3 vtx, float b, float k) {
	vec3 dpx = dFdx(vtx);
	vec3 dpy = dFdy(vtx);
	vec3 r1 = cross(dpy, n);
	vec3 r2 = cross(n, dpx);
	float det = dot(dpx, r1);
	vec3 gr = sign(det) * (dFdx(b) * r1 + dFdy(b) * r2);
	return normalize(abs(det) * n - gr * k);
}
float hsh(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
float vn(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hsh(i), hsh(i + vec3(1,0,0)), f.x), mix(hsh(i + vec3(0,1,0)), hsh(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hsh(i + vec3(0,0,1)), hsh(i + vec3(1,0,1)), f.x), mix(hsh(i + vec3(0,1,1)), hsh(i + vec3(1,1,1)), f.x), f.y), f.z);
}
"""

## Kiyim shaderi: mato turi bo'yicha to'qima, burmalar (bump), choklar, tugmalar, etak tikuvi.
static func cloth_shader() -> Shader:
	if _cloth_sh == null:
		_cloth_sh = Shader.new()
		_cloth_sh.code = """
shader_type spatial;
render_mode cull_back;
uniform vec3 col : source_color = vec3(0.5);
uniform vec3 col2 : source_color = vec3(0.92);
uniform int kind = 0;
uniform float dirt = 0.0;
varying vec4 rp;
void vertex() { rp = CUSTOM0; }
""" + BUMP + """
void fragment() {
	vec3 p = rp.xyz;
	float e = rp.w;
	vec3 c = col;
	float rough = 0.88;
	float spec = 0.3;
	float b = 0.0;
	float ax = abs(p.x);
	// umumiy burmalar: tirsak, tizza, bel, qo'ltiq ostida to'planadi
	float fold = vn(p * vec3(22.0, 9.0, 22.0)) * 0.6 + vn(p * vec3(55.0, 20.0, 55.0)) * 0.25;
	float zone = 0.25;
	zone += 0.9 * exp(-pow((ax - 0.44) / 0.06, 2.0)) * step(1.3, p.y);          // tirsak
	zone += 0.8 * exp(-pow((p.y - 0.52) / 0.07, 2.0)) * step(p.y, 0.9);          // tizza
	zone += 0.6 * exp(-pow((p.y - 1.0) / 0.04, 2.0));                              // bel
	zone += 0.7 * exp(-pow((p.y - 0.16) / 0.07, 2.0)) * step(p.y, 0.4);          // shim pochasi
	b += fold * zone * 0.006;
	float stitch = 0.0;
	if (kind == 1) {
		// jinsi: qiya to'qima, tizza va son oldida ochroq, yon chok sariq ip
		float tw = sin((p.y * 1.0 + (p.x + p.z) * 0.7) * 700.0) * 0.5 + 0.5;
		c = mix(c * 0.9, c * 1.1 + vec3(0.01, 0.02, 0.03), tw * 0.35) * (0.94 + 0.1 * vn(p * vec3(300.0, 40.0, 300.0)));
		float fade = smoothstep(0.03, 0.09, p.z + 0.02) * exp(-pow((p.y - 0.7) / 0.18, 2.0));
		c = mix(c, c * 1.35 + vec3(0.04, 0.05, 0.07), fade * 0.35);
		float lcz = p.y > 0.542 ? -0.024 : mix(-0.0755, -0.024, (p.y - 0.0865) / 0.4559);
		float lx = ax - 0.0906;
		float ang = atan(p.z - lcz, lx);
		stitch = (1.0 - smoothstep(0.0, 0.05, abs(ang))) * step(p.y, 0.98) * step(0.1, lx + 0.2);
		c = mix(c, vec3(0.75, 0.55, 0.25), stitch * 0.7);
		rough = 0.92;
	} else if (kind == 2) {
		// trikotaj: tik qovurg'alar, etakda zich
		float rf = (p.x + p.z) * 420.0;
		float rib = sin(rf) * 0.5 * clamp(1.5 - fwidth(rf), 0.0, 1.0) + 0.5;
		c *= 0.9 + 0.12 * rib;
		b += rib * 0.0006;
		if (e >= 0.0 && e < 0.25) { c *= 0.85; b += sin(rf * 1.6) * 0.0008 * clamp(1.5 - fwidth(rf * 1.6), 0.0, 1.0); }
	} else if (kind == 3) {
		// xudi: kenguru cho'ntak, bog'ich iplari
		c *= 0.94 + 0.08 * vn(p * 300.0);
		float pk = step(abs(p.x), 0.11) * step(0.94, p.y) * step(p.y, 1.08) * step(0.02, p.z);
		float pe = pk * (1.0 - step(abs(p.x), 0.105) * step(0.945, p.y) * step(p.y, 1.075));
		c = mix(c, c * 0.65, pe);
		b += pk * 0.0015;
		float dr = (1.0 - smoothstep(0.003, 0.005, abs(ax - 0.035))) * step(1.32, p.y) * step(p.y, 1.47) * step(0.04, p.z);
		c = mix(c, col2, dr);
		if (e >= 0.0 && e < 0.25) { c *= 0.88; }
	} else if (kind == 4 || kind == 11) {
		// krossovka/kedi: oq taglik, bog'ich, burun qopqog'i
		float sole = step(p.y, kind == 4 ? 0.028 : 0.022);
		c = mix(c, col2, sole);
		float lace = step(0.02, p.z) * step(0.045, p.y) * step(p.y, 0.098) * (1.0 - smoothstep(0.012, 0.018, abs(ax - 0.0906)));
		float zz = step(0.5, fract((p.z + abs(p.x - 0.0906 * sign(p.x))) * 70.0));
		c = mix(c, col2 * 0.95, lace * zz * 0.8);
		if (kind == 11) { c = mix(c, col2, step(0.11, p.z) * step(p.y, 0.05)); }
		rough = mix(0.7, 0.5, sole);
		b += lace * zz * 0.0008;
	} else if (kind == 5) {
		// tufli: charm, yaltiroq, taglik to'q
		c = mix(c, c * 0.35, step(p.y, 0.012));
		rough = 0.32;
		spec = 0.55;
		b += vn(p * 400.0) * 0.0004;
	} else if (kind == 6 || kind == 9) {
		// ko'ylak/polo: oldida tugma qatori, polo da qisqa
		float top_y = kind == 9 ? 1.37 : 0.9;
		float pl = (1.0 - smoothstep(0.009, 0.011, ax)) * step(0.03, p.z) * step(top_y, p.y);
		c = mix(c, c * 0.92, pl);
		float bt = step(0.03, p.z) * (1.0 - smoothstep(0.0025, 0.0035, length(vec2(p.x, fract(p.y / 0.075) * 0.075 - 0.037)))) * step(top_y, p.y) * step(p.y, 1.45);
		c = mix(c, col2, bt);
		b += pl * 0.0008 + bt * 0.0015;
		c *= 0.96 + 0.05 * sin((p.x + p.z) * 1600.0) * sin(p.y * 1600.0);
	} else if (kind == 7) {
		// sport shim: yonida uchta oq chiziq (lampas)
		float lcz = p.y > 0.542 ? -0.024 : mix(-0.0755, -0.024, (p.y - 0.0865) / 0.4559);
		float lx = ax - 0.0906;
		float ang = atan(p.z - lcz, lx);
		float s3 = step(abs(ang), 0.16) * step(0.5, fract(ang / 0.106 + 0.5));
		c = mix(c, col2, s3 * step(p.y, 0.98));
		rough = 0.75;
		if (e >= 0.0 && e < 0.3) { c *= 0.85; }
	} else if (kind == 8) {
		// kurtka: neylon, gorizontal tikilgan qatorlar, markazda zamok
		float q = abs(fract(p.y * 9.0) - 0.5);
		b += smoothstep(0.42, 0.5, q) * -0.002 + (0.5 - q) * 0.003;
		c *= 0.9 + 0.15 * (0.5 - q);
		float zip = (1.0 - smoothstep(0.003, 0.005, ax)) * step(0.03, p.z);
		c = mix(c, vec3(0.12), zip);
		rough = 0.45;
		spec = 0.5;
	} else if (kind == 10) {
		// klassik shim: old dazmol chizig'i
		float cr = 1.0 - smoothstep(0.0, 0.003, abs(ax - 0.093)) ;
		b += cr * step(0.0, p.z) * 0.0006;
		c *= 0.97 + 0.04 * sin(p.y * 2000.0 + p.x * 300.0);
	} else {
		c *= 0.96 + 0.05 * vn(p * 700.0);
	}
	// etak tikuvi: chegaradan 7 mm ichkarida ingichka chiziq
	if (e >= 0.0) {
		float hem = 1.0 - smoothstep(0.0, 0.08, abs(e - 0.3));
		c *= 1.0 - hem * 0.18;
		b -= hem * 0.0006;
	}
	if (e < -0.25) { c *= e < -0.75 ? 0.93 : 0.72; }   // yoqa lentasi va ichki chekka
	c = mix(c, c * vec3(0.72, 0.66, 0.58), dirt * vn(p * 30.0));
	NORMAL = bump_n(NORMAL, VERTEX, b, 6.0);
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = spec;
}
"""
	return _cloth_sh

## Soch tutamlari: har tasmada 20-30 ta tola, uchiga qarab siyraklashadi va ingichkalashadi.
static func card_shader() -> Shader:
	if _card_sh == null:
		_card_sh = Shader.new()
		_card_sh.code = """
shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
uniform vec3 col : source_color = vec3(0.04);
uniform float grey = 0.0;
varying vec4 rp;
void vertex() { rp = CUSTOM0; }
""" + BUMP + """
void fragment() {
	float sd = rp.w * 97.0;
	float x = UV.x * 18.0 + sd;
	float id = floor(x);
	float fx = fract(x);
	float r = hsh(vec3(id, sd, 3.0));
	// tola: ingichka chiziq, har biri o'z uzunligida tugaydi; chetlari piksel kengligida silliq (MSAA bilan alpha-to-coverage)
	float len = 0.55 + 0.45 * r;
	float wdt = 0.46 * (1.0 - UV.y / len * 0.55);
	float a = clamp((wdt - abs(fx - 0.5)) / max(fwidth(x), 1e-4) + 0.5, 0.0, 1.0);
	a *= clamp((len - UV.y) / max(fwidth(UV.y), 1e-4) + 0.5, 0.0, 1.0);
	a *= 1.0 - smoothstep(0.7, 1.0, abs(UV.x * 2.0 - 1.0) + hsh(vec3(id, 1.0, sd)) * 0.3);
	float tone = 0.65 + 0.5 * hsh(vec3(id, sd, 9.0));
	// tepadagi qobiq bilan bir xil yorqinlik (ildizda biroz to'qroq)
	vec3 c = col * tone * mix(0.82, 1.08, UV.y);
	float gm = step(1.0 - grey, hsh(vec3(id, sd, 5.0)));
	c = mix(c, vec3(0.42, 0.41, 0.4) * tone, gm * 0.8);
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	// tola yo'nalishi (UV.y) bo'yicha anizotrop yaltiroq: sochdagi yorug' chiziq
	vec3 dp1 = dFdx(VERTEX), dp2 = dFdy(VERTEX);
	vec2 du1 = dFdx(UV), du2 = dFdy(UV);
	vec3 b = cross(dp2, NORMAL) * du1.y + cross(NORMAL, dp1) * du2.y;
	if (dot(b, b) > 1e-12) {
		BINORMAL = normalize(b);
		TANGENT = normalize(cross(BINORMAL, NORMAL));
		ANISOTROPY = 0.45;
	}
	ALBEDO = c;
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.25;
	ALPHA_TEXTURE_COORDINATE = vec2(x, UV.y * 24.0);
	ROUGHNESS = 0.56;
	SPECULAR = 0.14 * mix(0.35, 1.0, UV.y);   // ildiz yaqinida (tepada yotgan tutamlar) oq dog' bo'lmasin
	AO = mix(0.6, 1.0, UV.y);
}
"""
	return _card_sh

## Soch va soqol: tolalar, chekkada siyraklashadi (alpha scissor), oqarish.
static func hair_shader() -> Shader:
	if _hair_sh == null:
		_hair_sh = Shader.new()
		_hair_sh.code = """
shader_type spatial;
render_mode cull_back;
uniform vec3 col : source_color = vec3(0.04);
uniform float grey = 0.0;
uniform float curl = 0.0;
uniform float edge_k = 1.0;
varying vec4 rp;
void vertex() { rp = CUSTOM0; }
""" + BUMP + """
void fragment() {
	vec3 p = rp.xyz;
	float e = rp.w;
	vec3 q = p - vec3(0.0, 1.62, -0.02);
	float th = atan(q.x, q.z);
	float ph = q.y * 40.0;
	float str = vn(vec3(th * 140.0, ph * 1.5 + curl * sin(th * 40.0) * 2.0, 0.0)) * 0.6 + vn(vec3(th * 420.0, ph * 3.0, 1.0)) * 0.4;
	float n2 = vn(p * vec3(260.0, 90.0, 260.0));
	float tone = 0.7 + 0.45 * str * (0.6 + 0.4 * n2);
	vec3 c = col * tone;
	float gm = step(1.0 - grey, vn(p * 700.0));
	c = mix(c, vec3(0.62, 0.61, 0.6) * tone, gm);
	if (e < -0.25) { c *= 0.6; }
	float thin = e >= 0.0 ? clamp(e * 1.7 * edge_k + 0.08, 0.0, 1.0) : 1.0;
	if (vn(p * 420.0) > thin + 0.05) { discard; }
	NORMAL = bump_n(NORMAL, VERTEX, str * 0.0016 + n2 * 0.0008, 6.0);
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	c *= 1.0 - fr * 0.35;
	ALBEDO = c;
	ROUGHNESS = 0.78 + 0.15 * n2;
	SPECULAR = 0.08;
}
"""
	return _hair_sh

## Ko'z: kamalak qavat rangi almashtiriladi (oqi va qorachig'i qoladi).
static func eye_shader() -> Shader:
	if _eye_sh == null:
		_eye_sh = Shader.new()
		_eye_sh.code = """
shader_type spatial;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec3 iris : source_color = vec3(0.36, 0.2, 0.09);
void fragment() {
	vec4 t = texture(tex, UV);
	float mx = max(t.r, max(t.g, t.b));
	float mn = min(t.r, min(t.g, t.b));
	float sat = mx - mn;
	float m = smoothstep(0.06, 0.16, sat) * smoothstep(0.06, 0.14, mx);
	float lum = dot(t.rgb, vec3(0.3, 0.55, 0.15));
	vec3 c = mix(t.rgb, iris * (0.55 + lum * 1.6), m);
	ALBEDO = c;
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
}
"""
	return _eye_sh

## Xol (to'q jigarrang dog') yoki chandiq (och, biroz pushti chiziq); faqat yuzning old tomonida.
const HERO_MARK := """
	if (mark > 0 && fp.z > 0.035 && fp.y > 1.55) {
		vec2 q = fp.xy;
		if (mark <= 3) {
			vec2 mp = mark == 1 ? vec2(0.04, 1.66) : (mark == 2 ? vec2(-0.037, 1.656) : vec2(0.013, 1.636));
			float md = length(q - mp);
			c = mix(c, vec3(0.16, 0.09, 0.06), smoothstep(0.0026, 0.0016, md));
		} else {
			vec2 a = mark == 4 ? vec2(0.024, 1.734) : vec2(-0.052, 1.668);
			vec2 b = mark == 4 ? vec2(0.032, 1.70) : vec2(-0.036, 1.636);
			vec2 ab = b - a;
			float t = clamp(dot(q - a, ab) / dot(ab, ab), 0.0, 1.0);
			float sd = length(q - a - ab * t);
			float sc = smoothstep(0.0024, 0.0008, sd) * (1.0 - 0.5 * abs(t * 2.0 - 1.0));
			c = mix(c, c * vec3(1.42, 1.08, 1.05) + vec3(0.1, 0.04, 0.045), sc);
		}
	}
"""

const HERO_SKIN := """
	{
		vec3 hq = hrp.xyz;
		float hax = abs(hq.x);
		float hf = clamp(0.5 - 0.5 * (hq.z + 0.005) / max(length(hq.xz + vec2(0.0, 0.005)), 0.001), 0.0, 1.0);
		float hl = hf < 0.22 ? mix(1.757, 1.738, hf / 0.22) : (hf < 0.5 ? mix(1.738, 1.712, (hf - 0.22) / 0.28) : (hf < 0.75 ? mix(1.712, 1.66, (hf - 0.5) / 0.25) : mix(1.66, 1.625, (hf - 0.75) / 0.25)));
		float scalp = smoothstep(hl - 0.006, hl + 0.004, hq.y) * has_hair * (1.0 - smoothstep(0.06, 0.075, hax) * (1.0 - smoothstep(1.715, 1.735, hq.y)) * step(abs(hq.z + 0.012), 0.04));
		float lipd = length(vec2(hq.x / 0.024, (hq.y - 1.615) / 0.0085));
		float st = (1.0 - smoothstep(1.645 - hax * 0.25, 1.668 - hax * 0.25, hq.y)) * smoothstep(1.548, 1.575, hq.y) * smoothstep(-0.03, 0.0, hq.z) * (1.0 - smoothstep(0.075, 0.088, hax)) * smoothstep(0.9, 1.25, lipd);
		if (hrp.y > 1.5) {
			c = mix(c, hair_col * 0.9, scalp * 0.92);
			c = mix(c, hair_col * 1.1, st * beard * 0.85);
			rough = mix(rough, 0.75, scalp);
		}
	}"""

## Tana shaderi (humanoid.gd) + kiyim ostini chizmaslik + yosh chiziqlari.
static func body_shader(src: Shader) -> Shader:
	if _body_sh == null:
		var code := src.code
		code = code.replace("uniform float cut_y", "uniform float age = 0.0;\nuniform float has_hair = 1.0;\nuniform int mark = 0;\nvarying vec4 hrp;\nuniform float cut_y")
		code = code.replace("void vertex() {", "void vertex() {\n\thrp = CUSTOM0;")
		code = code.replace("if (wy < cut_y) { discard; }", """if (wy < cut_y || hrp.w > 0.0015) { discard; }
	vec3 fp = hrp.xyz;
	float ax = abs(fp.x);
	float wr = exp(-pow((ax - 0.03) / 0.014, 2.0) - pow((fp.y - 1.638) / 0.02, 2.0)) * smoothstep(0.06, 0.09, fp.z);
	wr += 0.6 * exp(-pow((ax - 0.034) / 0.015, 2.0) - pow((fp.y - 1.688) / 0.005, 2.0)) * step(0.06, fp.z);
	wr += 0.4 * exp(-pow((fp.y - 1.75) / 0.004, 2.0)) * step(0.07, fp.z) * step(ax, 0.04);""")
		code = code.replace("vec3 sk = texture(skin_tex, UV).rgb * skin_tint;", "if (z >= 1 && z <= 6) { z = 0; }\n\tvec3 sk = texture(skin_tex, UV).rgb * skin_tint;")
		# soch chizig'i va soqol o'rni: silliq maydon (bo'yoq zonalari qirrali edi)
		code = code.replace("if (z == 5) {", HERO_SKIN + "\n\tif (z == 5) {")
		code = code.replace("ALBEDO = c;", "c *= 1.0 - clamp(wr, 0.0, 1.0) * age * 0.22 * float(z == 0 || z == 6);\n" + HERO_MARK + "\n\tALBEDO = c;")
		# qayta qurilgan tana tangentlari to'liq mos emas: normal xarita yumshoqroq, teri kamroq yaltiroq
		code = code.replace("NORMAL_MAP = texture(skin_nrm, UV).rgb;", "NORMAL_MAP = texture(skin_nrm, UV).rgb;\n\t\tNORMAL_MAP_DEPTH = 0.35;")
		code = code.replace("ROUGHNESS = rough;", "ROUGHNESS = max(rough, 0.68);\n\tSPECULAR = 0.3;")
		_body_sh = Shader.new()
		_body_sh.code = code
	return _body_sh

# ---------------------------------------------------------------- kiydirish

## Humanoid.build ichidan: tana, ko'z, qoshni qahramon meshlari bilan almashtiradi va kiyim/soch qo'shadi.
static func dress(root: Node3D, sk: Skeleton3D, h: Dictionary) -> void:
	var body_mi: MeshInstance3D
	var eyes: MeshInstance3D
	var brows: MeshInstance3D
	for c in sk.get_children():
		if c is MeshInstance3D:
			var nm := String(c.name)
			if nm.contains("Regular"):
				body_mi = c
			elif nm == "Eyes":
				eyes = c
			elif nm == "Eyebrows":
				brows = c
	if body_mi == null:
		return
	var fem := int(h.get("sex", 0)) == 1
	var B := HeroMesh.base(body_mi.mesh, sk, body_mi.skin, fem)
	body_mi.mesh = HeroMesh.body(B, h["top"], h["bot"], h["shoe"])
	var bm: ShaderMaterial = body_mi.material_override
	if bm:
		var nb := bm.duplicate() as ShaderMaterial
		nb.shader = body_shader(bm.shader)
		nb.set_shader_parameter("age", float(h.get("age", 0.0)))
		body_mi.material_override = nb
		root.set_meta("body_mat", nb)
	var heads := [body_mi]
	if eyes:
		var src_mat := eyes.mesh.surface_get_material(0) as BaseMaterial3D
		eyes.mesh = HeroMesh.part("eyes", eyes.mesh, fem)
		var em := ShaderMaterial.new()
		em.shader = eye_shader()
		var et: Texture2D = src_mat.albedo_texture if src_mat else null
		if et == null:    # ayol ko'zi materialida tekstura yo'q
			et = load("res://assets/people/T_Eye_Brown.png")
		em.set_shader_parameter("tex", et)
		em.set_shader_parameter("iris", EYE_COLS[int(h["eye"])][1])
		eyes.material_override = em
		heads.append(eyes)
	if brows:
		var mat := brows.material_override
		brows.mesh = HeroMesh.part("brows", brows.mesh, fem)
		brows.material_override = mat
		heads.append(brows)
	var parts := {}
	for kind in ["top", "bot", "shoe", "hair", "beard"]:
		var m := HeroMesh.shell(B, kind, String(h[kind]))
		if m == null:
			continue
		var mi := MeshInstance3D.new()
		mi.name = "Hero_" + kind
		mi.mesh = m
		mi.skin = body_mi.skin
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		sk.add_child(mi)
		mi.skeleton = NodePath("..")
		parts[kind] = mi
		heads.append(mi)
	var cm := HeroMesh.cards(B, String(h["hair"]))
	if cm:
		var ci := MeshInstance3D.new()
		ci.name = "Hero_cards"
		ci.mesh = cm
		ci.skin = body_mi.skin
		ci.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sk.add_child(ci)
		ci.skeleton = NodePath("..")
		parts["cards"] = ci
		heads.append(ci)
	root.set_meta("hero_parts", parts)
	root.set_meta("hero_heads", heads)
	colors(root, h)
	face(root, h)

## Ranglar va materiallar (qayta qurmasdan).
static func colors(root: Node3D, h: Dictionary) -> void:
	if root.has_meta("mh"):
		preload("res://scripts/hero_mh.gd").apply(root, h)
		return
	var parts: Dictionary = root.get_meta("hero_parts", {})
	for kind in ["top", "bot", "shoe"]:
		if not parts.has(kind):
			continue
		var mi: MeshInstance3D = parts[kind]
		var m := mi.material_override as ShaderMaterial
		if m == null:
			m = ShaderMaterial.new()
			m.shader = cloth_shader()
			mi.material_override = m
		var style := String(h[kind])
		m.set_shader_parameter("kind", int(CLOTH_KIND.get(style, 0)))
		var ci := int(h[kind + "_col"])
		var c: Color = CLOTH_COLS[ci][1]
		m.set_shader_parameter("col", c)
		m.set_shader_parameter("col2", Color(0.93, 0.93, 0.9) if ci != 0 else Color(0.12, 0.12, 0.13))
		if kind == "shoe" and style != "tufli":
			m.set_shader_parameter("col2", Color(0.93, 0.92, 0.88))
	var hc := hair_col(h)
	for kind in ["hair", "beard"]:
		if not parts.has(kind):
			continue
		var mi: MeshInstance3D = parts[kind]
		var m := mi.material_override as ShaderMaterial
		if m == null:
			m = ShaderMaterial.new()
			m.shader = hair_shader()
			mi.material_override = m
		# uzun soch qobig'i: tutamlar ostidagi to'qroq qatlam (yorug' qalpoq bo'lib ko'rinmasin)
		m.set_shader_parameter("col", hc * (0.55 if kind == "hair" and HeroMesh.HAIR.get(String(h["hair"]), {}).has("drape") else 1.0))
		m.set_shader_parameter("grey", clampf(float(h.get("age", 0.0)) * 0.5 - 0.05, 0.0, 0.5) * (1.4 if kind == "beard" else 1.0))
		m.set_shader_parameter("curl", 1.0 if h["hair"] == "jingalak" and kind == "hair" else 0.0)
		# qizlar sochi: peshona ustidagi chiziq zich (siyrak "kal" chegara bo'lmasin)
		m.set_shader_parameter("edge_k", 0.6 if kind == "beard" else (3.0 if int(h.get("sex", 0)) == 1 else 1.0))
	if parts.has("cards"):
		var cmi: MeshInstance3D = parts["cards"]
		var cmat := cmi.material_override as ShaderMaterial
		if cmat == null:
			cmat = ShaderMaterial.new()
			cmat.shader = card_shader()
			cmi.material_override = cmat
		cmat.set_shader_parameter("col", hc)
		cmat.set_shader_parameter("grey", clampf(float(h.get("age", 0.0)) * 0.5 - 0.05, 0.0, 0.5))
	var bm: ShaderMaterial = root.get_meta("body_mat", null)
	if bm:
		var sk := skin_col(h)
		var base := Color(0.82, 0.62, 0.48)
		bm.set_shader_parameter("skin_tint", Vector3(sk.r / base.r, sk.g / base.g, sk.b / base.b))
		bm.set_shader_parameter("hair_col", hc if h["hair"] != "kal" else sk.darkened(0.12))
		bm.set_shader_parameter("beard", float(h["stubble"]) * 0.75)
		bm.set_shader_parameter("age", float(h.get("age", 0.0)))
		bm.set_shader_parameter("has_hair", 0.0 if h["hair"] == "kal" else 1.0)
		bm.set_shader_parameter("mark", int(h.get("mark", 0)))
	for mi in root.get_meta("hero_heads", []):
		if is_instance_valid(mi) and String(mi.name) == "Eyebrows" and mi.material_override is StandardMaterial3D:
			var bmat := mi.material_override as StandardMaterial3D
			bmat.albedo_color = hc.darkened(0.15)
			bmat.roughness = 1.0
			bmat.metallic_specular = 0.05
		if is_instance_valid(mi) and String(mi.name) == "Eyes" and mi.material_override is ShaderMaterial:
			(mi.material_override as ShaderMaterial).set_shader_parameter("iris", EYE_COLS[int(h["eye"])][1])

## Yuz shakli: blend shape qiymatlari (darhol, GPU'da).
static func face(root: Node3D, h: Dictionary) -> void:
	if root.has_meta("mh"):
		preload("res://scripts/hero_mh.gd").apply(root, h)
		return
	var fd: Dictionary = h["face"]
	for mi in root.get_meta("hero_heads", []):
		if not is_instance_valid(mi) or (mi as MeshInstance3D).mesh == null:
			continue
		var m: MeshInstance3D = mi
		for f in HeroMesh.FACE:
			var i := m.find_blend_shape_by_name(StringName(f[0]))
			if i >= 0:
				m.set_blend_shape_value(i, clampf(float(fd.get(f[0], 0.0)), -1.0, 1.0))
