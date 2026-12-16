extends RefCounted
## Tarjimalar: o'zbek (asosiy) va rus tili.

static var lang := "uz"

const RU := {
	"Boshlash": "Начать",
	"Ovqat": "Еда",
	"Kuch": "Силы",
	"FPS hisoblagichini ko'rsatish": "Показывать FPS",
	"Sichqonchani teskari (Y o'qi)": "Инвертировать мышь (ось Y)",
	"Davom etish": "Продолжить",
	"Yangi o'yin": "Новая игра",
	"Sozlamalar": "Настройки",
	"Chiqish": "Выход",
	"Saqlash": "Сохранить",
	"Yuklash": "Загрузить",
	"Bo'sh joy": "Пусто",
	"Orqaga": "Назад",
	"Grafika": "Графика",
	"Sifat": "Качество",
	"Past": "Низкое",
	"O'rta": "Среднее",
	"Yuqori": "Высокое",
	"Ultra": "Ультра",
	"Soyalar": "Тени",
	"FPS chegarasi": "Ограничение FPS",
	"Cheksiz": "Без ограничения",
	"Vertikal sinxronlash (VSync)": "Вертикальная синхронизация (VSync)",
	"To'liq ekran": "Полный экран",
	"Ekran aniqligi": "Масштаб разрешения",
	"Ko'rish masofasi": "Дальность прорисовки",
	"Transport zichligi": "Плотность трафика",
	"Ovoz": "Звук",
	"Umumiy ovoz": "Общая громкость",
	"Musiqa (radio)": "Музыка (радио)",
	"Sichqoncha sezgirligi": "Чувствительность мыши",
	"Til": "Язык",
	"Boshqaruv": "Управление",
	"Tugmani bosing...": "Нажмите клавишу...",
	"Yangilash": "Обновить",
	"Yangilanishni tekshirish": "Проверить обновления",
	"Yuklanmoqda": "Загрузка",
	"Shahar qurilmoqda": "Строим город",
	"Grafika tayyorlanmoqda": "Подготовка графики",
	"so'm": "сум",
	"km/soat": "км/ч",
	"Telefon": "Телефон",
	"Xarita": "Карта",
	"Ishlar": "Работа",
	"Bank": "Банк",
	"Hujjatlar": "Документы",
	"Xabarlar": "Сообщения",
	"Radio": "Радио",
	"Pasport": "Паспорт",
	"Haydovchilik guvohnomasi": "Водительское удостоверение",
	"SIM karta": "SIM-карта",
	"bor": "есть",
	"yo'q": "нет",
	"Yoqilg'i": "Топливо",
	"Holati": "Состояние",
	"Taksi": "Такси",
	"Yetkazib berish": "Доставка",
	"Damoq yo'nalishi": "Маршрутка",
	"Tez yordam": "Скорая помощь",
	"To'y korteji": "Свадебный кортеж",
	"Ishni tugatish": "Закончить работу",
	"Qidiruvda": "В розыске",
	"Qamoqxonada": "В тюрьме",
	"Kun": "День",
	"Tun": "Ночь",
	"Ochiq": "Ясно",
	"Yomg'ir": "Дождь",
	"Qor": "Снег",
	"Tuman": "Туман",
	"Ob-havo": "Погода",
	"Davlat xizmatlari markazi": "Центр госуслуг",
	"Mobil aloqa do'koni": "Салон связи",
	"Avtomaktab": "Автошкола",
	"Tuning va ta'mirlash": "Тюнинг и ремонт",
	"Zapravka (benzin)": "Заправка (бензин)",
	"Zapravka (metan)": "Заправка (метан)",
	"Kasalxona": "Больница",
	"Militsiya bo'limi": "Отдел милиции",
	"Qamoqxona": "Тюрьма",
	"Uy va garaj": "Дом и гараж",
	"Pochta": "Почта",
	"Avtosalon": "Автосалон",
	"Sotib olish": "Купить",
	"Yopish": "Закрыть",
	"Pul yetmaydi": "Не хватает денег",
	"Kamera": "Камера",
	"Mashinaga o'tirish": "Сесть в машину",
	"Mashinadan tushish": "Выйти из машины",
}

## Qahramon qiz bo'lsa: unga murojaat so'zlari (uka, bratan, yigit...) qizcha bo'ladi. on_foot.set_hero o'rnatadi.
static var female := false
const G_F := [["Ukajon", "Singiljon"], ["ukajon", "singiljon"], ["Ukam", "Singlim"], ["ukam", "singlim"], ["Uka", "Singlim"], ["uka", "singlim"],
	["Bratan", "Singlim"], ["bratan", "singlim"], ["Yigit", "Qizim"], ["yigit", "qiz"], ["O'g'lim", "Qizim"], ["o'g'lim", "qizim"], ["Aka", "Opa"]]
static var _g_re: RegEx

## Matnni qahramon jinsiga moslaydi (faqat butun so'zlar; "Botir aka" kabi ismlar tegilmaydi).
static func g(s: String) -> String:
	if not female or s.is_empty():
		return s
	if _g_re == null:
		_g_re = RegEx.create_from_string("(?<![\\p{L}'])(Ukajon|ukajon|Ukam|ukam|Uka|uka|Bratan|bratan|Yigit|yigit|O'g'lim|o'g'lim|Aka)(?![\\p{L}'])")
	var out := ""
	var at := 0
	for m in _g_re.search_all(s):
		out += s.substr(at, m.get_start() - at)
		var w := m.get_string()
		for pr in G_F:
			if pr[0] == w:
				w = pr[1]
				break
		out += w
		at = m.get_end()
	return out + s.substr(at)

static func t(s: String) -> String:
	if lang == "ru" and RU.has(s):
		return RU[s]
	return s
