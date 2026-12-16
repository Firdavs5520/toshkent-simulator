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
	1: [["oqituvchi", "o'qituvchi", "maktab"], ["haydovchi", "taksi haydovchisi", "bekat"], ["sotuvchi", "bozor sotuvchisi", "bozor"], ["quruvchi", "quruvchi", "qurilish"], ["hamshira", "hamshira", "poliklinika"], ["bank", "bank xodimi", "bank"], ["oshpaz", "oshpaz", "choyxona"], ["ofis", "ofis xodimi", "ofis"], ["farrosh", "farrosh", "ko'cha"]],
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

## Toshkentda ko'pchilik o'zbekcha, bir qismi ruscha yoki aralash gapiradi (98).
## "uz" | "ru" | "mix" ulushlari yoshga qarab.
const TONGUE_P := [[0.70, 0.12], [0.72, 0.14], [0.80, 0.14]]   # [uz, ru], qolgani mix
const RU_MOODS := {
	"yaxshi": "Здравствуйте! Как вы?", "charchagan": "Привет... извините, сегодня очень устал.",
	"shoshilgan": "Извините, я очень спешу!", "xursand": "Привет! Сегодня зарплату дали, настроение отличное!",
	"xafa": "Здравствуйте. Хм... сегодня не везёт."}
const MIX_MOODS := {
	"yaxshi": "Салам, брат! Как дела, ishlar zo'rmi?", "charchagan": "Салам... вообще charchadim bugun.",
	"shoshilgan": "Брат, извини, shoshib turibman!", "xursand": "Салам! Maoshni berishdi, короче настроение класс!",
	"xafa": "Салам. Bugun omadim yo'q, вообще."}
const RU_GOALS := {
	"ish": "На работу иду, боюсь опоздать.", "oqish": "На пару иду, преподаватель строгий.",
	"tushlik": "На обед вышел, тут рядом чайхана, плов отличный.", "uy": "Домой иду, устал.",
	"bozor": "На Чорсу иду, говорят, морковь подешевела.", "non": "За лепёшками вышел, пока горячие.",
	"masjid": "В мечеть иду, сынок.", "sayr": "Просто гуляю, погода хорошая.",
	"buyurtma": "Заказ везу, клиент ждёт!", "mehmon": "К родственникам в гости идём."}
const RU_JOBS := {"talaba": "студент", "oquvchi": "школьник", "bola": "ребёнок", "kuryer": "курьер", "sotuvchi": "продавец", "dasturchi": "программист",
	"oqituvchi": "учитель", "haydovchi": "таксист", "quruvchi": "строитель", "hamshira": "медсестра", "bank": "в банке",
	"oshpaz": "повар", "ofis": "в офисе", "usta": "мастер", "farrosh": "дворник"}
const RU_TIPS := [
	"На Чорсу утром самса горячая, потом заканчивается.", "Вечером в сквере Амира Темура красиво, огни.",
	"В метро карту заранее пополните, бывает очередь.", "Радаров много, на Малом кольце не гоните.",
	"В дождь такси дорожает, автобус дешевле.", "В ЦГУ сначала берёшь талон, потом ждёшь табло."]

static func _tongue(rng: RandomNumberGenerator, age: int) -> String:
	var tp: Array = TONGUE_P[clampi(age, 0, 2)]
	var r := rng.randf()
	return "uz" if r < float(tp[0]) else ("ru" if r < float(tp[0]) + float(tp[1]) else "mix")

## Gaplashganda maslahat: odamning tiliga mos.
static func tip(life: Dictionary, rng: RandomNumberGenerator) -> String:
	if String(life.get("tongue", "uz")) == "ru":
		return RU_TIPS[rng.randi() % RU_TIPS.size()]
	return TIPS[rng.randi() % TIPS.size()]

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
	var tg := _tongue(rng, age)
	var hello: String = mood[1]
	if tg == "ru":
		hello = String(RU_MOODS.get(mood[0], hello))
	elif tg == "mix":
		hello = String(MIX_MOODS.get(mood[0], hello))
	return {"tongue": tg, "name": nm, "job": job[0], "job_n": job[1], "work": job[2], "from": DISTRICTS[rng.randi() % DISTRICTS.size()],
		"mood": mood[0], "hello": hello, "years": [rng.randi_range(17, 29), rng.randi_range(30, 58), rng.randi_range(62, 84)][clampi(age, 0, 2)]}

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
	var tg := String(life.get("tongue", "uz"))
	if tg == "ru":
		var me := "Я %s, мне %s, я из района %s." % [String(nm).split(" ")[0], life["years"], life["from"]]
		me += " На пенсии, с внуками сижу." if life["job"] == "nafaqa" else " Работаю: %s." % String(RU_JOBS.get(life["job"], life["job_n"]))
		return [[nm, life["hello"]], [nm, me], [nm, String(RU_GOALS.get(life.get("goal", "sayr"), RU_GOALS["sayr"]))]]
	var who := "Men %s, %s yoshdaman, %sdanman." % [String(nm).split(" ")[0], life["years"], life["from"]]
	if life["job"] == "nafaqa":
		who += " Nafaqadaman, nevaralarim bilan ovoraman."
	else:
		who += " %s bo'lib ishlayman." % String(life["job_n"]).capitalize() if not (life["job"] in ["talaba", "oquvchi", "bola"]) else " %sman." % String(life["job_n"]).capitalize()
	if tg == "mix":
		who = "Короче, " + who.substr(0, 1).to_lower() + who.substr(1)
	return [[nm, life["hello"]], [nm, who], [nm, g[0]]]

static func speed_k(life: Dictionary) -> float:
	var g: Array = GOALS.get(life.get("goal", "sayr"), GOALS["sayr"])
	var k: float = g[1]
	if life.get("mood", "") == "shoshilgan":
		k *= 1.15
	elif life.get("mood", "") == "charchagan":
		k *= 0.9
	return k
