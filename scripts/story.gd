extends Node3D
const Uniforms = preload("res://scripts/uniforms.gd")
const SpikeLog = preload("res://scripts/spike_log.gd")
## Syujet (32, 72-76, 360-363): 20 missiya, dialoglar va tanlovlar; halol yoki ko'cha yo'li, ikki xil oxir.
## Kolleksiya (222): shahar bo'ylab 100 ta anor, tumanlarni 100% tugatish (311), yashirin missiya (46, 223).
## Tarixiy joylar haqida ma'lumot (221). Dialog oynasi va katta subtitrlar (167, 168).

const UI = preload("res://scripts/ui_kit.gd")
const Glass = preload("res://scripts/glass.gd")
const Lang = preload("res://scripts/lang.gd")
const Humanoid = preload("res://scripts/humanoid.gd")
const CarFactory = preload("res://scripts/car_factory.gd")

## Joy: "poi:<id>", PLACES nomi yoki Vector2.
const MISSIONS := [
	{"t": "Toshkentga xush kelibsiz", "giver": "Jasur", "at": "poi:home",
		"intro": [["Jasur", "Mana, tog'amning hovlisi. Taxtapul — eski shaharning eng zo'r joyi. Bugundan bu sening uying, bratan."], ["Jasur", "Sumkang... to'xta, bu seniki emas-ku! Avtobusda almashib ketibdi. Mayli, egasi topilar."], ["Jasur", "Avval mahallani tani: Taxtapul darvozasi, Hazrati Imom, Chorsu. Bozordan issiq non ol. Keyin Davlat xizmatlari markazi: hujjatsiz bu shaharda hech kimsan."]],
		"stages": [["Toshkent Siti", "Taxtapul darvozasini ko'ring", 0.0, 1.0, true, true], ["Mustaqillik maydoni", "Hazrati Imom majmuasiga boring", 0.0, 1.0, true, true],
			["Chorsu bozori", "Chorsu bozoridan issiq non oling", 0.0, 2.0, true, true], ["poi:dxm", "Davlat xizmatlari markaziga boring", 0.0, 1.5, true, true]],
		"outro": [["Xodima", "Navbat raqamingiz... ha, keling. Pasport uchun ariza shu yerda."]], "pay": 100000, "after": "dxm"},
	{"t": "Yangi raqam", "giver": "Jasur", "at": "poi:dxm",
		"intro": [["Jasur", "Ikki soatda chiqdingmi? Rekord, bratan! Endi sen ham toshkentliksan... qog'ozda."], ["Jasur", "Telefoning yo'qmi?! Toshkentda telefonsiz odam — choyxonasiz mahalladek. Bor, SIM karta ol. Sumka egasi ham seni shu raqamdan topadi."]],
		"stages": [["poi:sim", "Mobil aloqa do'koniga boring", 0.0, 1.5, true, true]], "after": "sim", "outro": [["Sumka egasi (telefonda)", "Alo, uka? Sumkalarimiz almashib ketibdi! Men avtomaktab oldidaman. Avtobusda keling, bekat shu yerda."], ["Jasur", "Avtobus — eng arzon yo'l: bekatda E bosib kuting, chiqqach kartani tegizing."]], "pay": 50000},
	{"t": "Birinchi avtobus", "giver": "Jasur", "at": "poi:sim", "skip_if": "licence",
		"intro": [["Jasur", "Bekat ana u yerda. Tablo qaysi avtobus necha daqiqada kelishini ko'rsatadi."], ["Jasur", "Avtobus kelganda o'rta eshikdan chiq, ichkarida validatorga karta tekkiz yoki haydovchiga 2 000 so'm ber. Avtomaktab bekati yaqinlashganda To'xtash tugmasini bos. Sumkani almashtirib ol, men kutaman."]],
		"stages": [["stop:sim", "Bekatga boring va avtobusni kuting (tablo qaysi raqam qachon kelishini ko'rsatadi)", 0.0, 1.0, true, true], ["poi:school", "Avtobusda avtomaktabga boring", 0.0, 1.5, true, true]],
		"outro": [["Sumka egasi", "Mana sizning sumkangiz! Ichida ona tandirining noni bor ekan, hidi butun avtobusga tarqaldi."], ["Sumka egasi", "Men shu avtomaktabda instruktorman, Botir akaning do'stiman. Yoziling, guvohnoma kerak bo'ladi."]], "pay": 30000},
	{"t": "Avtomaktab", "giver": "Botir aka", "at": "poi:school", "skip_if": "licence",
		"intro": [["Botir aka", "Vaalaykum... ha, sen Jasurning odamisan. U seni maqtadi. Jasur hammani maqtaydi, shuning uchun o'zim sinayman."], ["Botir aka", "Menga haydovchi kerak. Lekin guvohnomasiz odamni mashinamga yaqin yo'latmayman. Avtomaktabga yozil, imtihon pulini men to'layman."]],
		"stages": [["poi:school", "Avtomaktabga kiring", 0.0, 1.5, true, true]], "outro": [["Instruktor", "Pasportingiz bormi? Yaxshi. Avval kompyuterda 3 ta savol, keyin o'quv mashinamizda maydonchada haydaysiz. Qizil chiroqda to'xtang, hech narsaga urilmang."]], "pay": 60000, "after": "school"},
	{"t": "Metroda parkka", "giver": "Botir aka", "at": "poi:school", "need": "licence", "skip_if": "has_car",
		"intro": [["Botir aka (telefonda)", "Guvohnoma oldingmi? Barakalla. Endi parkimga kel, G'afur G'ulom bekati yonida."], ["Botir aka (telefonda)", "Metroda kel: Chorsu bekatiga tush, karta ol, turniketdan o't, poyezdga chiq. Toshkent metrosini ko'rmagan odam Toshkentni ko'rmagan."]],
		"stages": [["metro:Chorsu", "Chorsu metro bekatiga tushing (E)", 0.0, 1.0, true, true], ["metro:Gʻafur", "G'afur G'ulom bekatida chiqing", 0.0, 1.0, true, true]],
		"outro": [["Botir aka", "Metroni ham o'rganding. Endi seni hech qayerda adashmaysan deb o'ylayman."]], "pay": 20000},
	{"t": "Birinchi mashina", "giver": "Botir aka", "at": "metro:Gʻafur", "need": "licence", "skip_if": "has_car", "car_gift": true,
		"intro": [["Botir aka", "Guvohnomangni ko'rsat-chi... Hm, rasmda chiroyliroq ekansan."], ["Botir aka", "Mana kalit. Kobra eski, lekin halol mashina. O'ttiz yil menga xizmat qildi. Tirnasang, oyligingdan ushlayman."], ["Siz", "Rahmat, Botir aka! Avaylab haydayman."]],
		"stages": [["Amir Temur xiyoboni", "Kobrani Shayx Xovendi maqbarasi oldiga haydang (W gaz, S tormoz, F tushish)"]], "outro": [["Botir aka (telefonda)", "Ko'rdim, svetoforda to'xtading. Yaxshi. Endi ish bor: Ko'kaldosh oldida yo'lovchi kutyapti."]], "pay": 0},
	{"t": "Botir akaning taksisi", "giver": "Botir aka", "at": "Amir Temur xiyoboni",
		"intro": [["Botir aka", "Taksi ishi oddiy: yo'lovchini ol, aytgan joyiga eltib qo'y, pulni ol. Gapga solma, musiqani baland qo'yma."], ["Botir aka", "Ko'kaldosh madrasasi oldida yo'lovchi kutyapti. Chorsuga olib bor. Svetoforda ham to'xta — bu Qarshi emas."]],
		"stages": [["\"O'zbekiston\" mehmonxonasi", "Yo'lovchini oling"], ["Chorsu bozori", "Yo'lovchini Chorsuga olib boring"]],
		"outro": [["Botir aka", "Hm. Yomon emas. Mashinani tirnamading, yo'lovchini qo'rqitmading. Ertaga yana kel."]], "pay": 150000},
	{"t": "Issiq non", "giver": "Botir aka", "at": "Chorsu bozori",
		"intro": [["Botir aka", "Choyxonaga Chorsudan issiq non kerak. Sovuq non olib borsang, choyxonachi seni nonga qo'shib yeydi. Tez!"]],
		"stages": [["poi:choyxona", "Nonni choyxonaga tez yetkazing", 70.0]], "outro": [["Choyxonachi", "Hali issiq-a! Barakalla, bolam. Bugun osh sizdan... yo'q, pul bizdan, osh ham bizdan. Bo'pti, o'tiring!"]], "pay": 120000},
	{"t": "Mahalla hashari", "giver": "Mahalla raisi", "at": "Chilonzor",
		"intro": [["Mahalla raisi", "Yigit, siz yangimisiz? Shanba — hashar. Kelmaganlar ro'yxatini men yozaman, ro'yxat esa... uzun xotiraga ega."]],
		"stages": [[Vector2(352, -352), "Hovliga boring va yordam bering", 0.0, 8.0, true, true]], "outro": [["Mahalla raisi", "Ofarin! Kelasi to'yda sizni birinchi qatorga o'tqazamiz. Bu — mahallada eng katta mukofot."]], "pay": 80000, "rep": 5},
	{"t": "To'yga haydovchi", "giver": "Jasur", "at": "poi:home",
		"intro": [["Jasur", "Bratan, favqulodda holat! Amakimning o'g'li uylanyapti, kortej haydovchisi esa to'yda osh yeb qo'ydi. Mashina sen bilan, lenta mendan!"]],
		"stages": [["Amir Temur xiyoboni", "Amir Temur xiyobonida suratga tushishadi"], ["Mustaqillik maydoni", "To'yxonaga olib boring"]],
		"outro": [["Jasur", "Kelinning onasi yig'ladi, demak hammasi zo'r o'tdi! Mana to'y puli. Tortini ertaga olib kelaman, agar qolsa."]], "pay": 300000},
	{"t": "Qo'shni kasal", "giver": "Qo'shni ona", "at": "Chilonzor",
		"intro": [["Qo'shni ona", "Voy bolam, chollarim yuragini ushlab qoldi! Tez yordam kelguncha qarib qolamiz, o'zing olib bor!"]],
		"stages": [["poi:hospital", "Kasalxonaga tez yeting!", 90.0]], "outro": [["Shifokor", "O'z vaqtida keldingiz. Bobo yaxshi bo'ladi. Faqat endi kuniga uch tovoq osh yemasin, deb ayting."]], "pay": 50000, "rep": 6},
	{"t": "Qora Sardor", "giver": "Qora Sardor", "at": Vector2(300, -292),
		"intro": [["Qora Sardor", "Sen. Yangi taksist."], ["Qora Sardor", "Menga tez haydaydigan va kam gapiradigan odam kerak. Bitta posilka. Siti. Savol yo'q — pul ko'p. Savol bor — pul yo'q."]],
		"choice": ["Roziman (ko'cha yo'li)", "Yo'q, men halol ishlayman"], "stages": [], "outro": [], "pay": 0},
	{"t": "Posilka", "giver": "Qora Sardor", "at": Vector2(300, -292), "path": "street",
		"intro": [["Qora Sardor", "Mana posilka. Militsiyaga ko'rinma."]],
		"stages": [["Toshkent Siti", "Posilkani Sitiga olib boring", 100.0]], "outro": [["Qora Sardor", "Zo'r. Sen bilan ishlasa bo'ladi."]], "pay": 600000, "rep": -6, "wanted": 1},
	{"t": "Pochtachi", "giver": "Botir aka", "at": "poi:post", "path": "honest",
		"intro": [["Botir aka", "Sardorning mashinasi senikidan qimmat, lekin uyqusi senikidan yomon. Uzoqroq yur. Pochtaga odam kerak — kam pul, tinch uyqu."]],
		"stages": [["poi:post", "Posilkalarni oling", 0.0, 1.5, true, true], ["Toshkent Siti", "Sitiga yetkazing", 100.0]], "outro": [["Pochtachi", "Rahmat! Sizday odamlar kam."]], "pay": 200000, "rep": 4},
	{"t": "Tungi poyga", "giver": "Jasur", "at": "Toshkent Siti",
		"intro": [["Jasur", "Bugun kechasi Siti yonida yigitlar yig'iladi. Hammasi \"men eng tez\" deydi. Bir sen ham ko'rsat, Qashqadaryo sharafi uchun!"]],
		"stages": [[Vector2(240, 120), "Poyga: 1-nuqta", 0.0, 0.0, false], [Vector2(480, 360), "Poyga: 2-nuqta", 0.0, 0.0, false], [Vector2(240, -120), "Poyga: marraga!", 0.0, 0.0, false]],
		"timer": 75.0, "outro": [["Jasur", "Ular hali ham marrani qidiryapti! Bratan, sen afsonasan. Faqat onamga aytma, u meni poygachi deb o'ylamasin."]], "pay": 400000},
	{"t": "Bozordagi janjal", "giver": "Sotuvchi", "at": "Chorsu bozori",
		"intro": [["Sotuvchi", "Aka! Ikki sotuvchi bitta rasta uchun urishyapti! Biri \"otam turgan joy\" deydi, biri \"bobom\". Qovunlarim qo'rqib ketdi!"]],
		"choice": ["Gaplashib yarashtirish (100 000 so'm)", "Militsiya chaqirish"], "stages": [], "outro": [], "pay": 0},
	{"t": "Jasurning mashinasi", "giver": "Jasur", "at": "Yunusobod",
		"intro": [["Jasur", "Mashinam yo'lda qoldi. Benzin bor, kayfiyat bor, faqat dvigatel yo'q. Meni ustaxonaga olib bor."]],
		"stages": [["Yunusobod", "Jasurni oling"], ["poi:tuning", "Ustaxonaga olib boring"]], "outro": [["Jasur", "Usta \"ertaga tayyor\" dedi. Demak, kelasi oy. Rahmat, bratan, haqiqiy do'stsan."]], "pay": 100000, "rep": 2},
	{"t": "Mehmon", "giver": "Botir aka", "at": "\"O'zbekiston\" mehmonxonasi",
		"intro": [["Botir aka", "Chet ellik mehmon. Shaharni ko'rmoqchi. Uch joyga olib bor, chiroyli gapir, narxni oshirma. Oshirsang ham ko'p oshirma."]],
		"stages": [["Amir Temur xiyoboni", "Amir Temur xiyoboni"], ["TV minorasi", "TV minorasi"], ["Chorsu bozori", "Chorsu bozori"]],
		"outro": [["Mehmon", "Wow! Somsa, tower, bazaar... Rahmat! Men ham \"bo'pti\" deyishni o'rgandim. Bo'pti!"]], "pay": 350000},
	{"t": "Katta buyurtma", "giver": "Qora Sardor", "at": Vector2(300, -292),
		"intro": [["Qora Sardor", "Oxirgi ish. Bitta mashina. Uch million. Keyin bir-birimizni tanimaymiz. Hech qachon tanimaganmiz."]],
		"choice": ["Olaman (ko'cha yo'li)", "Militsiyaga xabar beraman"], "stages": [], "outro": [], "pay": 0},
	{"t": "Militsiyada", "giver": "Leytenant", "at": "poi:police",
		"intro": [["Leytenant", "O'tiring. Choy? Yo'q, choy keyin. Avval gapiring: Sardor haqida nima bilasiz?"]],
		"stages": [["poi:police", "Militsiya bo'limiga boring", 0.0, 1.5, true, true]], "outro": [["Leytenant", "Rahmat. Ismingizni hech kimga aytmaymiz. Choyni endi ichsangiz bo'ladi."]], "pay": 150000},
	{"t": "Taksi parki", "giver": "Botir aka", "at": "poi:hospital",
		"intro": [["Botir aka", "Uka, kasalxonadaman. Shifokorlar \"dam oling\" deyapti, men esa parkni o'ylayapman. Bir hafta sen boshqar. Ikki yo'lovchi kutyapti."]],
		"stages": [["Paxtakor", "Yo'lovchini oling"], ["Mirobod", "Mirobodga olib boring"], ["Kosmonavtlar", "Ikkinchi yo'lovchi"], ["Shayxontohur", "Shayxontohurga"]],
		"outro": [["Botir aka", "Kassada pul to'g'ri, mashinalar butun. O'ttiz yilda birinchi marta. Senga ishonsa bo'ladi, uka."]], "pay": 300000},
	{"t": "Uyga pul", "giver": "Onam", "at": "poi:post",
		"intro": [["Onam (telefonda)", "O'g'lim, yaxshimisan? Ovqat yeyapsanmi? Ozib ketmadingmi? Otang \"qachon kelarkan\" deb so'rayapti, o'zi esa telefonni bermaydi."], ["Siz", "Yaxshiman, ona. Hozir pul jo'nataman."]],
		"stages": [["poi:post", "Pochtadan uyga pul jo'nating", 0.0, 1.5, true, true]], "outro": [["Onam (telefonda)", "Keldi, bolam! Otang \"keraksiz edi\" dedi, keyin qo'shnilarga uch marta aytib chiqdi. Duo qilib turamiz."]], "pay": -500000, "rep": 5},
	{"t": "Yangi boshlanish", "giver": "Jasur", "at": "TV minorasi",
		"intro": [["Jasur", "Esingdami, birinchi kun vokzalda adashganding? Endi menga yo'l ko'rsatyapsan. Bratan... sen endi haqiqiy toshkentliksan."]],
		"stages": [["TV minorasi", "TV minorasi oldiga boring", 0.0, 1.5, true, true]], "outro": [], "pay": 1000000, "final": true},
]

## Missiya beruvchilarning ko'rinishi: ko'ylak, shim, teri, soch, opts (portret va shahardagi odam bir xil).
const LOOKS := {
	"Jasur": [Color(0.12, 0.42, 0.5), Color(0.1, 0.1, 0.12), Color(0.76, 0.56, 0.42), Color(0.05, 0.04, 0.03), {"hair_len": 0.35, "beard": 0.6, "pattern": 1}],
	"Botir aka": [Color(0.16, 0.3, 0.26), Color(0.2, 0.2, 0.22), Color(0.72, 0.52, 0.4), Color(0.45, 0.43, 0.42), {"hair_len": 0.2, "beard": 0.95, "long_sleeve": true, "hat": "doppi", "pattern": 2}],
	"Qora Sardor": [Color(0.05, 0.05, 0.06), Color(0.06, 0.06, 0.07), Color(0.7, 0.5, 0.38), Color(0.02, 0.02, 0.02), {"hair_len": 0.15, "beard": 0.85, "long_sleeve": true}],
	"Mahalla raisi": [Color(0.85, 0.85, 0.8), Color(0.25, 0.25, 0.28), Color(0.74, 0.55, 0.42), Color(0.55, 0.53, 0.5), {"hair_len": 0.1, "beard": 0.7, "long_sleeve": true, "hat": "doppi"}],
	"Qo'shni ona": [Color(0.55, 0.2, 0.35), Color(0.3, 0.12, 0.2), Color(0.8, 0.62, 0.5), Color(0.3, 0.28, 0.27), {"female": true, "long_sleeve": true, "pattern": 1}],
	"Onam (telefonda)": [Color(0.6, 0.25, 0.2), Color(0.35, 0.15, 0.12), Color(0.8, 0.62, 0.5), Color(0.25, 0.22, 0.2), {"female": true, "long_sleeve": true, "pattern": 1}],
	"Leytenant": [Color(0.22, 0.3, 0.45), Color(0.15, 0.18, 0.28), Color(0.78, 0.58, 0.45), Color(0.05, 0.04, 0.03), {"hair_len": 0.12, "beard": 0.1, "long_sleeve": true, "hat": "kepka"}],
	"Shifokor": [Color(0.93, 0.95, 0.96), Color(0.85, 0.88, 0.9), Color(0.8, 0.6, 0.48), Color(0.1, 0.08, 0.06), {"female": true, "long_sleeve": true}],
	"Sotuvchi": [Color(0.8, 0.62, 0.18), Color(0.2, 0.18, 0.15), Color(0.7, 0.5, 0.36), Color(0.05, 0.04, 0.03), {"hair_len": 0.3, "beard": 0.5, "pattern": 2}],
	"Choyxonachi": [Color(0.9, 0.9, 0.86), Color(0.2, 0.2, 0.22), Color(0.74, 0.54, 0.4), Color(0.4, 0.38, 0.36), {"hair_len": 0.1, "beard": 0.9, "hat": "doppi"}],
	"Mehmon": [Color(0.3, 0.55, 0.85), Color(0.75, 0.68, 0.55), Color(0.92, 0.78, 0.68), Color(0.75, 0.6, 0.35), {"hair_len": 0.4, "beard": 0.1}],
	"Xodima": [Color(0.2, 0.32, 0.55), Color(0.15, 0.17, 0.25), Color(0.82, 0.64, 0.52), Color(0.08, 0.06, 0.05), {"female": true, "long_sleeve": true}],
	"Instruktor": [Color(0.92, 0.92, 0.9), Color(0.16, 0.2, 0.32), Color(0.76, 0.56, 0.44), Color(0.12, 0.1, 0.08), {"hair_len": 0.15, "beard": 0.3, "long_sleeve": true}],
	"Botir aka (telefonda)": [Color(0.16, 0.3, 0.26), Color(0.2, 0.2, 0.22), Color(0.72, 0.52, 0.4), Color(0.45, 0.43, 0.42), {"hair_len": 0.2, "beard": 0.95, "long_sleeve": true, "hat": "doppi", "pattern": 2}],
	"Konsultant": [Color(0.1, 0.62, 0.42), Color(0.12, 0.13, 0.16), Color(0.8, 0.6, 0.46), Color(0.06, 0.05, 0.04), {"hair_len": 0.25, "beard": 0.1, "long_sleeve": true}],
	"Administrator": [Color(0.15, 0.3, 0.6), Color(0.14, 0.14, 0.18), Color(0.83, 0.65, 0.53), Color(0.1, 0.07, 0.05), {"female": true, "long_sleeve": true}],
	"Qo'riqchi": [Color(0.12, 0.13, 0.15), Color(0.1, 0.1, 0.12), Color(0.72, 0.52, 0.4), Color(0.04, 0.03, 0.03), {"hair_len": 0.1, "beard": 0.4, "long_sleeve": true}],
	"Usta": [Color(0.95, 0.95, 0.95), Color(0.15, 0.15, 0.18), Color(0.74, 0.54, 0.4), Color(0.05, 0.04, 0.03), {"hair_len": 0.3, "beard": 0.8}],
	"Murabbiy": [Color(0.75, 0.2, 0.15), Color(0.12, 0.12, 0.14), Color(0.72, 0.52, 0.4), Color(0.05, 0.04, 0.03), {"hair_len": 0.1, "beard": 0.3}],
	"Kassir": [Color(0.55, 0.15, 0.3), Color(0.15, 0.12, 0.15), Color(0.82, 0.64, 0.52), Color(0.12, 0.08, 0.05), {"female": true}],
	"Pochtachi": [Color(0.2, 0.35, 0.6), Color(0.15, 0.15, 0.2), Color(0.8, 0.6, 0.46), Color(0.08, 0.06, 0.05), {"female": true}],
}

var PLAQUES := [
	["Amir Temur xiyoboni", Vector2(10, -64), "1882-yilda bog' sifatida barpo etilgan. Markazdagi Amir Temur haykali 1993-yilda o'rnatilgan. Atrofdagi chinorlar shaharning eng keksa daraxtlaridan."],
	["\"O'zbekiston\" mehmonxonasi", Vector2(-128, -92), "1974-yilda qurilgan 17 qavatli mehmonxona. Fasaddagi sharqona panjara naqshi uni shaharning ramziga aylantirgan."],
	["Mustaqillik maydoni", Vector2(150, -132), "Toshkentning bosh maydoni. Bu yerda Mustaqillik monumenti va laylaklar tasvirlangan Ezgulik arkasi joylashgan."],
	["Chorsu bozori", Vector2(330, 318), "Bu joy asrlar davomida savdo chorrahasi bo'lgan. Hozirgi katta gumbazli bino 1980-yillarda qurilgan."],
	["Ko'kaldosh madrasasi", Vector2(322, 300), "XVI asrda qurilgan madrasa, Chorsu yonidagi tepalikda turadi. Toshkentning eng katta o'rta asr madrasalaridan biri."],
	["TV minorasi", Vector2(128, 338), "Balandligi 375 metr, 1985-yilda ishga tushirilgan. Markaziy Osiyodagi eng baland inshootlardan biri."],
]

var main
var box: PanelContainer
var name_l: Label
var text_l: Label
var role_l: Label
var portrait_vp: SubViewport
var portrait_who := ""
var portrait_actor: Node3D
var _type_t := 0.0
var choice_box: HBoxContainer
var dialog_open := false
var _lines: Array = []
var _on_done: Callable
var giver: Node3D
var mark: Label3D
var anors: Array = []          # {node, i}
var _plq_near := -1
var hide_giver := false     # suhbat sahnasi paytida shahardagi odam yashiriladi

func setup(m) -> void:
	main = m
	if main.real_map:
		for pq in PLAQUES:
			pq[1] = main.real_xy(pq[1])
	_build_ui()
	_build_anors()
	_build_plaques()
	giver = Node3D.new()
	add_child(giver)
	mark = Label3D.new()
	mark.text = "!"
	mark.font_size = 160
	mark.pixel_size = 0.01
	mark.modulate = Color(1, 0.85, 0.2)
	mark.outline_size = 20
	mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	mark.no_depth_test = true
	mark.fixed_size = false
	add_child(mark)

# ---------- dialog oynasi ----------

func _build_ui() -> void:
	# Shisha dialog (maket 03): quti yo'q; pastda yumshoq soya, markazda ism, gap va
	# shisha doira tanlovlar. Portret kichik dumaloq.
	box = PanelContainer.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.04, 0.055, 0.08, 0.0))
	g.set_color(1, Color(0.04, 0.055, 0.08, 0.72))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 128
	var sbt := StyleBoxTexture.new()
	sbt.texture = gt
	sbt.content_margin_bottom = 40
	sbt.content_margin_top = 40
	box.add_theme_stylebox_override("panel", sbt)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.anchor(box, 0, 1, 1, 1, 0, -470, 0, 0)
	box.visible = false
	main.ui_root.add_child(box)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_END
	vb.add_theme_constant_override("separation", 8)
	box.add_child(vb)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(76, 76)
	svc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var cm := ShaderMaterial.new()
	var cs := Shader.new()
	cs.code = "shader_type canvas_item;\nvoid fragment() { float d = length(UV - 0.5) * 2.0; COLOR.a *= 1.0 - smoothstep(0.92, 1.0, d); }"
	cm.shader = cs
	svc.material = cm
	vb.add_child(svc)
	portrait_vp = SubViewport.new()
	portrait_vp.own_world_3d = true
	portrait_vp.transparent_bg = false
	portrait_vp.size = Vector2i(160, 160)
	portrait_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	svc.add_child(portrait_vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.12, 0.16, 0.22)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.55, 0.6, 0.7)
	env.environment.ambient_light_energy = 0.7
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	portrait_vp.add_child(env)
	var key := DirectionalLight3D.new()
	key.light_color = Color(1, 0.9, 0.78)
	key.light_energy = 1.6
	key.rotation = Vector3(-0.5, 0.6, 0)
	portrait_vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.62, 0.89, 1.0)
	rim.light_energy = 1.4
	rim.rotation = Vector3(-0.2, PI - 0.7, 0)
	portrait_vp.add_child(rim)
	var pc := Camera3D.new()
	pc.fov = 24.0
	pc.position = Vector3(0, 1.62, 1.25)
	portrait_vp.add_child(pc)
	pc.look_at(Vector3(0, 1.57, 0), Vector3.UP)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 10)
	vb.add_child(top)
	name_l = Glass.cap("", 13, Color(Glass.ICE, 0.95))
	top.add_child(name_l)
	role_l = Glass.lbl("", 12, 500, Color(1, 1, 1, 0.55))
	role_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(role_l)
	text_l = Glass.lbl("", 26, 400)
	text_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text_l.custom_minimum_size = Vector2(900, 72)
	text_l.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vb.add_child(text_l)
	choice_box = HBoxContainer.new()
	choice_box.alignment = BoxContainer.ALIGNMENT_CENTER
	choice_box.add_theme_constant_override("separation", 24)
	vb.add_child(choice_box)
	var hint := Glass.hints([["E", Lang.t("Davom etish")]])
	hint.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(hint)

## Portretda kim gapirayotganini ko'rsatadi (odam modeli har safar qayta qurilmaydi).
func _portrait(who: String) -> void:
	var key := who
	if who == "Siz" or not LOOKS.has(who):
		key = who if who != "Siz" else "Siz"
	if key == portrait_who:
		return
	portrait_who = key
	if portrait_actor:
		portrait_actor.queue_free()
	portrait_actor = make_person(who)
	portrait_vp.add_child(portrait_actor)
	portrait_actor.rotation.y = 0.35
	Humanoid.play(portrait_actor, "Idle_Talking")

## Missiya beruvchi odamni ko'rinishi bilan quradi; "Siz" o'yinchining kiyimida.
func make_person(who: String) -> Node3D:
	var lk: Array
	if who == "Siz":
		return main.foot.clone_model()
	if who == "Leytenant":
		var urng := RandomNumberGenerator.new()
		urng.seed = 18
		lk = Uniforms.look("iib", urng)
	elif LOOKS.has(who):
		lk = LOOKS[who]
	else:
		var h := absi(hash(who))
		lk = [Color.from_hsv(float(h % 360) / 360.0, 0.45, 0.6), Color(0.15, 0.15, 0.2), Color(0.78, 0.58, 0.44), Color(0.06, 0.05, 0.04), {"hair_len": 0.3, "beard": 0.4 if h % 2 == 0 else 0.1}]
	var opts: Dictionary = lk[4]
	var p: Node3D = Humanoid.build(lk[0], lk[1], lk[2], lk[3], opts)
	return p

var _giver_model: Node3D

func _rebuild_giver(who: String) -> void:
	giver.set_meta("who", who)
	if _giver_model:
		_giver_model.queue_free()
	_giver_model = make_person(who)
	giver.add_child(_giver_model)
	Humanoid.play(_giver_model, "Idle")

func _role(who: String) -> String:
	return {"Jasur": "do'st", "Botir aka": "taksi parki egasi", "Qora Sardor": "ko'cha boshlig'i", "Mahalla raisi": "mahalla",
		"Leytenant": "militsiya", "Shifokor": "kasalxona", "Onam (telefonda)": "qo'ng'iroq", "Botir aka (telefonda)": "qo'ng'iroq", "Instruktor": "avtomaktab", "Xodima": "davlat xizmatlari", "Konsultant": "aloqa do'koni", "Administrator": "avtomaktab", "Qo'riqchi": "qo'riqlash", "Usta": "sartarosh", "Murabbiy": "sport zali", "Kassir": "kassa", "Siz": "", "Tanlov": ""}.get(who, "")

func say(lines: Array, done: Callable) -> void:
	_lines = lines.duplicate()
	_on_done = done
	dialog_open = true
	box.visible = true
	box.modulate.a = 0.0
	box.position.y += 24.0
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(box, "modulate:a", 1.0, 0.2)
	tw.tween_property(box, "position:y", box.position.y - 24.0, 0.25)
	portrait_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_next()

func _next() -> void:
	for c in choice_box.get_children():
		c.queue_free()
	if _lines.is_empty():
		dialog_open = false
		box.visible = false
		portrait_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if _on_done.is_valid():
			var cb := _on_done
			_on_done = Callable()
			cb.call()
		return
	var l: Array = _lines.pop_front()
	var who := String(l[0])
	name_l.text = who.to_upper()
	role_l.text = _role(who)
	text_l.text = Lang.g(String(l[1]))
	text_l.visible_ratio = 0.0
	_type_t = 0.0
	_portrait(who)

func ask(q_lines: Array, a: String, b: String, cb: Callable) -> void:
	say(q_lines, func():
		dialog_open = true
		box.visible = true
		# savol matni ko'rinib tursin (narx, shart): oxirgi gap tanlov ustida qoladi
		var last: Array = q_lines.back() if not q_lines.is_empty() else []
		name_l.text = String(last[0]).to_upper() if last.size() > 1 else "TANLOV"
		role_l.text = ""
		text_l.text = Lang.g(String(last[1])) if last.size() > 1 else "Nima qilasiz?"
		text_l.visible_ratio = 1.0
		for i in 2:
			var idx := i
			var opt: String = Lang.g([a, b][i])
			var btn := Glass.Bubble.new(Glass.choice_icon(opt, i), _short(opt), i + 1, i == 0)
			btn.tooltip_text = opt
			btn.pressed.connect(func():
				dialog_open = false
				box.visible = false
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if DisplayServer.get_name() != "headless" else Input.MOUSE_MODE_VISIBLE
				cb.call(idx))
			choice_box.add_child(btn)
			if i == 0:
				btn.call_deferred("grab_focus")
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE)

## Tanlov yozuvini 2-3 so'zga qisqartiradi (to'liq matn sichqoncha ustida).
func _short(t: String) -> String:
	var core := t.get_slice("(", 0).strip_edges()
	var w := core.split(" ", false)
	return " ".join(w.slice(0, mini(3, w.size())))

func _unhandled_input(e: InputEvent) -> void:
	if dialog_open and choice_box.get_child_count() > 0 and e is InputEventKey and e.pressed:
		var kc := (e as InputEventKey).keycode
		if kc >= KEY_1 and kc <= KEY_9 and kc - KEY_1 < choice_box.get_child_count():
			get_viewport().set_input_as_handled()
			(choice_box.get_child(kc - KEY_1) as Button).pressed.emit()
		return
	if not dialog_open or choice_box.get_child_count() > 0:
		return
	if e.is_action_pressed("interact") or (e is InputEventKey and e.pressed and (e as InputEventKey).keycode in [KEY_ENTER, KEY_KP_ENTER]):
		get_viewport().set_input_as_handled()
		if text_l.visible_ratio < 1.0:
			text_l.visible_ratio = 1.0
		else:
			_next()

# ---------- missiyalar ----------

func _pos(p) -> Vector2:
	if p is Vector2:
		return main.real_xy(p)
	var s := String(p)
	if s.begins_with("poi:"):
		var v: Vector3 = main.city.poi_nodes[s.substr(4)]
		return main.safety.free_point(Vector2(v.x, v.z))
	if s.begins_with("metro:") or s.begins_with("stop:"):
		return _special_pos(s)
	s = String(main.jobs.ALIAS.get(s, s))
	for pl in main.jobs.PLACES:
		if pl[0] == s:
			return pl[1]
	return Vector2.ZERO

## "metro:<nom>" = shu metro bekati kirishi (nom boshlanishi bo'yicha, bo'lmasa eng yaqini);
## "stop:<poi id>" = shu joyga eng yaqin avtobus bekati.
func _special_pos(s: String) -> Vector2:
	var city = main.city
	if s.begins_with("metro:"):
		var nm := s.substr(6)
		for ms in city.metro:
			if String(ms[0]).begins_with(nm):
				return ms[1]
		return city.metro[0][1] if city.metro.size() > 0 else city.spawn
	var v: Vector3 = city.poi_nodes.get(s.substr(5), Vector3(city.spawn.x, 0, city.spawn.y))
	var best := Vector2(v.x, v.z)
	var bd := INF
	for b in city.bus_stops:
		var d := (b as Vector2).distance_to(Vector2(v.x, v.z))
		if d < bd and d > 25.0:
			bd = d
			best = b
	return best

func _pname(p) -> String:
	if p is Vector2:
		return "Manzil"
	var s := String(p)
	if s.begins_with("poi:"):
		for pz in main.city.POIS:
			if pz["id"] == s.substr(4):
				return pz["name"]
	if s.begins_with("metro:"):
		return "\"%s\" metro bekati" % s.substr(6)
	if s.begins_with("stop:"):
		return "Avtobus bekati"
	return String(main.jobs.ALIAS.get(s, s))

## Hozirgi missiya (yo'lga mos kelmaydiganlari o'tkazib yuboriladi).
func current() -> Dictionary:
	var st = main.state
	while int(st.mission) < MISSIONS.size():
		var m: Dictionary = MISSIONS[st.mission]
		var p: String = m.get("path", "")
		var sk: String = m.get("skip_if", "")
		var skip: bool = String(m["t"]) != _active_t and ((sk == "licence" and st.licence) or (sk == "has_car" and not st.car_locked))
		if not skip and (p == "" or p == st.life_path or (p == "honest" and st.life_path == "")):
			return m
		st.mission = int(st.mission) + 1
	return {}

func _giver_pos() -> Vector3:
	var m := current()
	if m.is_empty():
		return Vector3(0, -100, 0)
	var g := _pos(m["at"])
	var q: Vector2 = main.safety.free_point(Vector2(g.x + 11.0, g.y + 4.0)) as Vector2
	return Vector3(q.x, 0, q.y)

func prompt(p: Vector3) -> String:
	var m := current()
	if not m.is_empty() and not main.jobs.active() and p.distance_to(_giver_pos()) < (4.0 if main.mode == "foot" else 9.0):
		if not _need_ok(m):
			return "%s: avval Avtomaktabda imtihon topshiring (E: Avtomaktab)" % m["giver"]
		if main.mode != "foot":
			return "%s sizni kutyapti: mashinadan tushing (F)" % m["giver"]
		return "E: %s bilan gaplashish (%s)" % [m["giver"], m["t"]]
	if _plq_near >= 0:
		return "E: " + PLAQUES[_plq_near][0] + " haqida o'qish"
	return ""

func interact() -> bool:
	var p: Vector3 = main.player_pos()
	if _plq_near >= 0:
		var pq: Array = PLAQUES[_plq_near]
		say([[pq[0], pq[2]]], Callable())
		return true
	var m := current()
	if m.is_empty() or main.jobs.active() or p.distance_to(_giver_pos()) > 4.0 or main.mode != "foot":
		return false
	if not _need_ok(m):
		main.hud.toast("Botir aka: \"Guvohnoma bo'lmasa, kalit ham yo'q.\" Avtomaktabda imtihon topshiring", Color(1, 0.7, 0.35))
		return true
	var gp := _giver_pos()
	if m.has("choice"):
		main.cinema.talk_scene(gp, String(m["giver"]), m["intro"], func():
			ask([], m["choice"][0], m["choice"][1], func(i: int): _choose(i)))
	else:
		main.cinema.talk_scene(gp, String(m["giver"]), m["intro"], func(): _start(m))
	return true

func _choose(i: int) -> void:
	var st = main.state
	var t: String = current()["t"]
	if t == "Qora Sardor":
		st.life_path = "street" if i == 0 else "honest"
		main.hud.toast("Yo'l tanlandi: " + ("ko'cha" if i == 0 else "halol"), UI.GOLD)
	elif t == "Bozordagi janjal":
		if i == 0:
			st.add_money(-100000, "Janjalni yarashtirish")
			st.rep = int(st.rep) + 4
			main.hud.toast("Yigitlar yarashdi. Bozor sizni hurmat qiladi", UI.NEON)
		else:
			st.rep = int(st.rep) + 1
			main.hud.toast("Militsiya keldi, tartib tiklandi", UI.CYAN)
	elif t == "Katta buyurtma":
		if i == 0:
			st.life_path = "street"
			st.add_money(3000000, "Sardordan pul")
			st.rep = int(st.rep) - 12
			main.police.violation("O'g'irlangan mashina", 3, 0, true)
		else:
			st.life_path = "honest"
			st.rep = int(st.rep) + 10
			main.hud.toast("Siz to'g'ri qildingiz", UI.NEON)
	_finish()

## Missiya shartlari (masalan, guvohnoma) bajarilganmi.
func _need_ok(m: Dictionary) -> bool:
	match String(m.get("need", "")):
		"licence":
			return bool(main.state.licence)
	return true

var _active_t := ""   # boshlangan missiya (shartli o'tkazib yuborish unga tegmaydi)

## Missiya bahosi (73): vaqt, qidiruv va mashina shikasti hisobga olinadi.
var _g_t0 := 0.0
var _g_wanted := 0
var _g_car_hp := 100.0
var _g_par := 300.0

func _car_hp() -> float:
	return float(main.state.health.get(main.state.car, 100.0))

func _grade_begin(m: Dictionary, n_stages: int) -> void:
	_g_t0 = Time.get_ticks_msec() / 1000.0
	_g_wanted = 0
	_g_car_hp = _car_hp()
	_g_par = float(m.get("par", 150.0 + 110.0 * n_stages))

func _grade_tick() -> void:
	if _active_t != "" and main.police:
		_g_wanted = maxi(_g_wanted, int(main.police.wanted))

## 1..3 yulduz va sabablar: [yulduz, [ikonka, izoh, yaxshimi]...]
func grade_now() -> Array:
	var used := Time.get_ticks_msec() / 1000.0 - _g_t0
	var lost := _g_car_hp - _car_hp()
	var why := []
	var s := 3
	var fast := used <= _g_par
	why.append(["clock", "%d:%02d" % [int(used) / 60, int(used) % 60], fast])
	if not fast:
		s -= 1
	var clean := _g_wanted == 0
	why.append(["cap", Lang.t("toza") if clean else "%d★" % _g_wanted, clean])
	if not clean:
		s -= 1
	var safe := lost < 15.0
	why.append(["car", Lang.t("butun") if safe else "−%d%%" % int(lost), safe])
	if not safe:
		s -= 1
	return [maxi(1, s), why]

func _start(m: Dictionary) -> void:
	_active_t = String(m["t"])
	if m.get("car_gift", false):
		main.gift_first_car(_giver_pos())
	var stages: Array = []
	for sg in m["stages"]:
		var a: Array = sg
		var d := {"pos": _pos(a[0]), "name": _pname(a[0]), "text": "Syujet: " + String(a[1]), "stop": a[4] if a.size() > 4 else true,
			"wait": float(a[3]) if a.size() > 3 else 1.5}
		# piyoda bajariladigan bosqich: 6-element (true) bilan aniq belgilanadi (matnga bog'liq emas)
		d["foot"] = a.size() > 5 and bool(a[5])
		if not bool(d["stop"]):
			d["pos"] = main.on_road(d["pos"])   # poyga nuqtalari yo'l ustida
		if a.size() > 2 and float(a[2]) > 0.0:
			d["timer"] = float(a[2])
		stages.append(d)
	if stages.is_empty():
		_finish()
		return
	main.jobs.start_custom("story", stages, 0, float(m.get("timer", -1.0)))
	_grade_begin(m, stages.size())
	var names := []
	for d in stages:
		names.append(String(d["name"]))
	var pay: int = int(m.get("pay", 0))
	main.cinema.mission_card(int(main.state.mission) + 1, m, names, pay if pay < 0 else (main.econ.wage(pay) if pay > 0 else 0))
	main.radio.sting(true)

## Introdan keyin: birinchi missiya darhol boshlanadi (Jasur introda gaplashib bo'ldi).
func begin_first() -> void:
	if int(main.state.mission) != 0 or main.jobs.active():
		return
	var m: Dictionary = MISSIONS[0]
	main.cinema.talk_scene(_giver_pos(), String(m["giver"]), m["intro"], func(): _start(m))

## jobs.gd chaqiradi: missiya bosqichlari tugadi.
func on_stages_done() -> void:
	var m := current()
	var outro: Array = m.get("outro", [])
	if m.get("final", false):
		outro = _ending()
	say(outro, func(): _finish())

func _ending() -> Array:
	var st = main.state
	if st.life_path == "street":
		return [["Jasur", "Pulni ko'p topding, lekin militsiya seni taniydi..."], ["Jasur", "Hali kech emas. Halol yo'lga qaytish har doim mumkin."]]
	return [["Jasur", "Botir aka parkini senga topshirmoqchi. Sen bunga loyiqsan!"], ["Botir aka", "Taksi parki endi sizniki, uka. Toshkent sizniki!"]]

func _finish() -> void:
	var st = main.state
	var m := current()
	if m.is_empty():
		return
	var pay: int = int(m.get("pay", 0))
	var gr := grade_now()
	var stars: int = gr[0]
	var key := String(m["t"])
	var best: int = int(st.grades.get(key, 0))
	if stars > best:
		st.grades[key] = stars
	if pay > 0 and stars == 3:
		pay = int(pay * 1.1)   # a'lo baho: +10%
	if pay != 0:
		st.add_money(pay if pay < 0 else main.econ.wage(pay), ("Syujet: " if pay > 0 else "Uyga jo'natildi: ") + String(m["t"]))
	st.rep = int(st.rep) + int(m.get("rep", 0))
	if int(m.get("wanted", 0)) > 0:
		main.police.violation("Shubhali posilka", int(m["wanted"]), 0, true)
	st.mission = int(st.mission) + 1
	_active_t = ""
	var nx := current()
	main.cinema.reward_card(String(m["t"]), pay if pay < 0 else (main.econ.wage(pay) if pay > 0 else 0), int(m.get("rep", 0)), gr)
	main.radio.sting(false)
	# suhbatdan keyin kerakli oyna darhol ochiladi (pasport, SIM, imtihon): o'yinchi qidirib yurmaydi
	var af := String(m.get("after", ""))
	if (af == "dxm" and not st.passport) or (af == "sim" and not st.sim) or (af == "school" and not st.licence):
		# oyna emas: binoga kirasiz (ichkarida navbat, xodimlar, bosqichlar)
		get_tree().create_timer(2.2).timeout.connect(func():
			var pn = main.city.poi_nodes.get(af)
			if main.interiors and not main.interiors.no_auto_enter and main.mode == "foot" and main.interiors.inside == "" \
					and pn != null and main.foot.position.distance_to(pn) < 30.0 and not main.ui_open():
				main.interiors.enter(af))
	if not nx.is_empty():
		st.message(String(nx["giver"]), "Yangi missiya: \"%s\". Xaritadagi sariq ! belgisiga keling." % nx["t"])
	else:
		st.message("Toshkent Simulator", "Syujet tugadi! Siz %s yo'lni tanladingiz. Shahar sizni kutmoqda." % ("halol" if st.life_path != "street" else "ko'cha"))
	main.save_game()

# ---------- anorlar (222, 311, 46) ----------

func _build_anors() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 1977
	var mesh := SphereMesh.new()
	mesh.radius = 0.22
	mesh.height = 0.4
	mesh.radial_segments = 10
	mesh.rings = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.05, 0.12)
	mat.emission_enabled = true
	mat.emission = Color(1, 0.15, 0.2)
	mat.emission_energy_multiplier = 1.2
	mat.roughness = 0.3
	var lines := [-480.0, -240.0, 0.0, 240.0, 480.0]
	for i in 100:
		var g: float = lines[r.randi() % lines.size()]
		var a := r.randf_range(-470, 470)
		var side := 12.5 if r.randf() < 0.5 else -12.5
		var p := Vector2(a, g + side) if r.randf() < 0.5 else Vector2(g + side, a)
		if main.real_map:
			p = main.random_road_spot(r, 2500.0, "sidewalk")[0]
		var n := MeshInstance3D.new()
		n.mesh = mesh
		n.material_override = mat
		n.position = Vector3(p.x, 0.6, p.y)
		n.visibility_range_end = 120.0
		add_child(n)
		anors.append({"node": n, "i": i})

func district(p: Vector2) -> String:
	var best := ""
	var bd := 1e9
	if main.real_map:
		for l in main.city.labels:
			var dd: float = p.distance_to(l[1])
			if dd < bd:
				bd = dd
				best = String(l[0])
		return best
	for d in main.hud.map.DISTRICTS:
		var dd: float = p.distance_to(d[1])
		if dd < bd:
			bd = dd
			best = d[0]
	return best

func _check_anors() -> void:
	var st = main.state
	var pp: Vector3 = main.player_pos()
	for a in anors:
		var n: MeshInstance3D = a["node"]
		if not n.visible:
			continue
		if int(a["i"]) in st.collected:
			n.visible = false
			continue
		n.rotation.y += 0.03
		if n.position.distance_to(pp + Vector3(0, 0.6, 0)) < 2.6:
			st.collected.append(int(a["i"]))
			n.visible = false
			var c: int = st.collected.size()
			main.hud.toast("Anor topildi! %d/100" % c, Color(1, 0.4, 0.45))
			if c % 10 == 0:
				st.add_money(main.econ.price(250000), "Sovg'a: %d ta anor" % c)
			if c == 25:
				st.message("Noma'lum", "Siz anorlarni yig'yapsiz... TV minorasi ostiga yarim tunda keling. (Yashirin missiya)")
			# tuman 100% (311)
			var dn := district(Vector2(n.position.x, n.position.z))
			var tot := 0
			var got := 0
			for b in anors:
				if district(Vector2(b["node"].position.x, b["node"].position.z)) == dn:
					tot += 1
					if int(b["i"]) in st.collected:
						got += 1
			if got == tot and not (dn in st.districts_done):
				st.districts_done.append(dn)
				st.add_money(main.econ.price(1000000), "Sovg'a: %s 100%%" % dn)
				main.hud.toast("%s tumani 100%%! +1 mln so'm" % dn, UI.GOLD)

## Yashirin missiya (46, 223): 25 anordan keyin yarim tunda TV minorasi ostida.
func _secret() -> void:
	var st = main.state
	if st.collected.size() < 25 or st.secret_done:
		return
	if (st.hour >= 23.5 or st.hour < 1.0) and Vector2(main.player_pos().x, main.player_pos().z).distance_to(main.real_xy(Vector2(120, 345))) < 10.0:
		st.secret_done = true
		say([["Sirli chol", "Anorlarni yig'ayotgan sen ekansan..."], ["Sirli chol", "Bu shaharning eng eski chinori tagida xazina bor, deyishadi. Mana, bu sening ulushing."]], func():
			st.add_money(main.econ.price(5000000), "Afsona: chinor xazinasi")
			main.hud.toast("Yashirin missiya: Chinor afsonasi!", UI.GOLD))

# ---------- tarixiy taxtachalar (221) ----------

func _build_plaques() -> void:
	var c = main.city
	for pq in PLAQUES:
		var p: Vector2 = pq[1]
		var base := Vector3(p.x, 0, p.y)
		c.box(base + Vector3(0, 0.6, 0), Vector3(0.12, 1.2, 0.12), c.m(Color(0.25, 0.22, 0.2), 0.6), false)
		c.box(base + Vector3(0, 1.3, 0), Vector3(0.9, 0.6, 0.06), c.m(Color(0.45, 0.32, 0.15), 0.4, 0.6), false)
		var l := Label3D.new()
		l.text = "i"
		l.font_size = 96
		l.pixel_size = 0.005
		l.modulate = Color(1, 0.9, 0.6)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.position = base + Vector3(0, 2.0, 0)
		l.visibility_range_end = 60.0
		c.add_child(l)

func _process(_d: float) -> void:
	SpikeLog.begin("story:p")
	_sl_process(_d)
	SpikeLog.end()

func _sl_process(_d: float) -> void:
	_grade_tick()
	if dialog_open and text_l.visible_ratio < 1.0:
		_type_t += _d
		text_l.visible_ratio = minf(1.0, _type_t * 45.0 / maxf(1.0, text_l.text.length()))
	if main == null or not main.running:
		return
	var pp: Vector3 = main.player_pos()
	var gp := _giver_pos()
	var show: bool = not main.jobs.active() and not current().is_empty() and not hide_giver
	giver.visible = show
	mark.visible = show
	if show and String(giver.get_meta("who", "")) != String(current()["giver"]):
		_rebuild_giver(String(current()["giver"]))
	if show:
		giver.position = gp
		giver.rotation.y = atan2(pp.x - gp.x, pp.z - gp.z)
		mark.position = gp + Vector3(0, 2.6 + 0.15 * sin(Time.get_ticks_msec() / 250.0), 0)
	_plq_near = -1
	for i in PLAQUES.size():
		if Vector2(pp.x, pp.z).distance_to(PLAQUES[i][1]) < 3.0:
			_plq_near = i
	if Engine.get_process_frames() % 3 == 0:
		_check_anors()
	_secret()
