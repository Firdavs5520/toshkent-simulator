## O'tkinchilarning o'z hayoti (yo'l xaritasi 9): har bir piyodaga ism, yosh, kasb,
## qayerlik, kayfiyat va soatga qarab maqsad (ishga, bozorga, uyga...) beriladi.
## Ma'lumotlar shu yerda (data), pedestrians.gd faqat o'qiydi.
extends RefCounted

const NAMES_M := ["Sardor", "Jasur", "Bekzod", "Otabek", "Ulug'bek", "Sherzod", "Dilshod", "Akmal", "Farrux", "Bobur", "Rustam", "Nodir", "Javohir", "Shoxrux", "Anvar", "Karim", "Botir", "Ilhom", "Murod", "Sanjar"]
const NAMES_F := ["Dilnoza", "Madina", "Nilufar", "Gulnora", "Zulfiya", "Malika", "Shahnoza", "Feruza", "Sevara", "Mohira", "Kamola", "Nodira", "Dildora", "Munisa", "Saodat", "Barno", "Lola", "Hilola", "Gulchehra", "Yulduz"]
const DISTRICTS := ["Chilonzor", "Yunusobod", "Sergeli", "Olmazor", "Mirzo Ulug'bek", "Yakkasaroy", "Shayxontohur", "Yashnobod", "Uchtepa", "Bektemir", "Mirobod", "Yangihayot"]

## yosh guruhi (0 yosh, 1 o'rta, 2 keksa) bo'yicha kasblar: [kod, nomi, ish joyi]
const JOBS := {
	0: [["talaba", "talaba", "universitet"], ["oquvchi", "maktab o'quvchisi", "maktab"], ["kuryer", "kuryer", "buyurtma"], ["sotuvchi", "do'kon sotuvchisi", "do'kon"], ["dasturchi", "dasturchi", "ofis"]],
	1: [["oqituvchi", "o'qituvchi", "maktab"], ["haydovchi", "taksi haydovchisi", "bekat"], ["sotuvchi", "bozor sotuvchisi", "bozor"], ["quruvchi", "quruvchi", "qurilish"], ["hamshira", "hamshira", "poliklinika"], ["bank", "bank xodimi", "bank"], ["oshpaz", "oshpaz", "choyxona"], ["ofis", "ofis xodimi", "ofis"]],
	2: [["nafaqa", "nafaqaxo'r", ""], ["nafaqa", "nafaqaxo'r", ""], ["usta", "usta", "ustaxona"]],
}

## maqsad kodi -> [gap, tezlik koeffitsienti]
const GOALS := {
	"ish": ["Ishga ketyapman, kechikmay deb shoshyapman.", 1.2],
	"oqish": ["Darsga ketyapman, birinchi para domla qattiq.", 1.15],
	"tushlik": ["Tushlikka chiqdim, yaqinda bir choyxona bor, oshi zo'r.", 1.0],
	"uy": ["Uyga ketyapman, charchadim.", 0.9],
	"bozor": ["Bozorga, Chorsuga boryapman. Sabzi arzonlabdi deyishdi.", 0.85],
	"non": ["Non olgani chiqdim, issig'i tugab qolmasin.", 1.0],
	"masjid": ["Namozga boryapman, bolam.", 0.8],
	"sayr": ["Shunchaki sayr qilyapman, havo yaxshi.", 0.75],
	"buyurtma": ["Buyurtma olib ketyapman, mijoz kutib turibdi!", 1.35],
	"mehmon": ["Qarindoshlarnikiga mehmonga boryapmiz.", 0.95],
}

## kayfiyat: [kod, salomlashish]
const MOODS := [
	["yaxshi", "Assalomu alaykum! Yaxshimisiz?"],
	["yaxshi", "Va alaykum assalom, uka. Tinchlikmi?"],
	["charchagan", "Salom... kechirasiz, bugun juda charchadim."],
	["shoshilgan", "Kechirasiz, shoshib turibman!"],
	["xursand", "Salom! Bugun maoshni berishdi, kayfiyat a'lo!"],
	["xafa", "Salom. Hm... bugun omadim yurmayapti."],
]

## shahar haqida maslahatlar (gaplashganda so'rasangiz)
const TIPS := [
	"Chorsuda ertalab somsa issiq bo'ladi, keyin tugab qoladi.",
	"Kechqurun Amir Temur xiyobonida odam ko'p, chiroqlari chiroyli.",
	"Metroda kartani oldindan to'ldirib qo'ying, navbat bo'ladi.",
	"Radar ko'p, Kichik halqada tezlikni oshirmang.",
	"Juma kuni tushda masjid atrofida mashina qo'yadigan joy topilmaydi.",
	"Yomg'irda taksi qimmatlashadi, avtobus arzonroq.",
	"Davlat xizmatlari markazida navbat olib keyin kutasiz, tablo chaqiradi.",
	"Mahallada salom bermasangiz, gap tarqaladi. Obro' muhim!",
	"Bazmlarda karnay eshitilsa, yaqin atrofda to'y bo'lyapti.",
	"Choyxonada osh payshanba kuni eng mazali bo'ladi.",
]

## Yangi odam: piyoda qayta tug'ilganda (boshqa odam bo'lib chiqqanda) chaqiriladi.
static func roll(rng: RandomNumberGenerator, age: int, fem: bool) -> Dictionary:
	var nm: String = (NAMES_F if fem else NAMES_M)[rng.randi() % 20]
	if age == 1:
		nm += " opa" if fem else " aka"
	elif age == 2:
		nm += " xola" if fem else " ota"
	var jl: Array = JOBS[clampi(age, 0, 2)]
	var job: Array = jl[rng.randi() % jl.size()]
	var mood: Array = MOODS[rng.randi() % MOODS.size()]
	return {"name": nm, "job": job[0], "job_n": job[1], "work": job[2], "from": DISTRICTS[rng.randi() % DISTRICTS.size()],
		"mood": mood[0], "hello": mood[1], "years": [rng.randi_range(17, 29), rng.randi_range(30, 58), rng.randi_range(62, 84)][clampi(age, 0, 2)]}

## Soatga va kasbga qarab hozirgi maqsad.
static func goal(life: Dictionary, hour: float, rng: RandomNumberGenerator) -> String:
	var job: String = life.get("job", "")
	if job == "kuryer":
		return "buyurtma" if hour > 8.0 and hour < 23.0 else "uy"
	if job == "nafaqa":
		if hour < 10.0:
			return "non" if rng.randf() < 0.5 else "masjid"
		if hour < 13.0:
			return "bozor"
		return ["sayr", "masjid", "mehmon", "uy"][rng.randi() % 4]
	var study := job == "talaba" or job == "oquvchi"
	if hour >= 6.5 and hour < 9.5:
		return "oqish" if study else "ish"
	if hour >= 12.0 and hour < 14.0:
		return "tushlik"
	if hour >= 17.0 and hour < 20.0:
		return ["uy", "uy", "non", "bozor"][rng.randi() % 4]
	if hour >= 20.0 or hour < 6.5:
		return ["uy", "sayr", "mehmon"][rng.randi() % 3]
	return ["ish", "bozor", "sayr", "mehmon"][rng.randi() % 4] if not study else "oqish"

## Gaplashganda aytadigan gaplari: [[ism, gap], ...]
static func lines(life: Dictionary) -> Array:
	var nm: String = life["name"]
	var g: Array = GOALS.get(life.get("goal", "sayr"), GOALS["sayr"])
	var who := "Men %s, %s yoshdaman, %sdanman." % [String(nm).split(" ")[0], life["years"], life["from"]]
	if life["job"] == "nafaqa":
		who += " Nafaqadaman, nevaralarim bilan ovoraman."
	else:
		who += " %s bo'lib ishlayman." % String(life["job_n"]).capitalize() if not (life["job"] in ["talaba", "oquvchi"]) else " %sman." % String(life["job_n"]).capitalize()
	return [[nm, life["hello"]], [nm, who], [nm, g[0]]]

static func speed_k(life: Dictionary) -> float:
	var g: Array = GOALS.get(life.get("goal", "sayr"), GOALS["sayr"])
	var k: float = g[1]
	if life.get("mood", "") == "shoshilgan":
		k *= 1.15
	elif life.get("mood", "") == "charchagan":
		k *= 0.9
	return k
