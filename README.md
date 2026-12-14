# Toshkent Simulator v0.4

Toshkentda bo'lib o'tadigan ochiq dunyo shahar o'yini. Godot 4.7 dvijokida (Jolt fizikasi) yozilgan.

## O'ynash (tayyor .exe)

`ToshkentSimulator.exe` faylini ikki marta bosing. Windows 10/11, 64-bit.
Agar Windows "noma'lum ilova" deb ogohlantirsa: "Подробнее / More info" > "Run anyway".
Birinchi ishga tushishda grafika tayyorlanadi (yuklanish ekrani), shundan keyin o'yin qotmasdan ishlaydi.

## Boshqaruv (Sozlamalar > Boshqaruv bo'limida o'zgartirsa bo'ladi)

| Tugma | Vazifasi |
| --- | --- |
| W A S D / strelkalar | Haydash, piyoda yurish |
| Sichqoncha | Piyoda bo'lganda kamerani burish |
| Bo'sh joy | Qo'l tormozi / sakrash |
| Shift | Yugurish |
| F | Mashinaga o'tirish / tushish |
| E | Harakat: do'kon, zapravka, DXM, avtomaktab... |
| V | Kamera: yaqin / uzoq / salon ichidan |
| M | Katta xarita (chap tugma bilan manzil belgilash) |
| TAB | Telefon |
| Q | Radio |
| H | Signal |
| R | Mashinani yo'lga qaytarish |
| Esc | Pauza / menyu |

Geympad ham ishlaydi.

## Nimalar bor

- 3 ta saqlash joyi, har daqiqada avtomatik saqlash.
- Sozlamalar: sifat (Past/O'rta/Yuqori/Ultra), FPS chegarasi, VSync, to'liq ekran, FSR, ko'rish masofasi, transport zichligi, ovoz, tugmalar, til (o'zbek/rus).
- Piyoda yurish, mashina saloni, navigator (yo'l va burilish ko'rsatmalari), to'liq shahar xaritasi.
- Jonli shahar: piyodalar, svetoforlar, Damoq bekatlari, militsiya va tez yordam mashinalari.
- Hujjatlar: pasport (DXM), SIM karta, avtomaktab (nazariya + amaliyot) va guvohnoma.
- Militsiya: jarima kameralari, 1-3 yulduzli quvish, qamoqxona.
- Telefon: xarita, ishlar, bank, xabarlar, hujjatlar, radio, ob-havo, taksi chaqirish, evakuator, promokod.
- Ishlar: taksi, yetkazib berish, Damoq yo'nalishi, tez yordam, to'y korteji.
- Tuning va ta'mir, benzin va metan zapravkalari, avtosalon, garaj.
- Kun/tun sikli, yomg'ir, qor, tuman. Radio (o'zingizning musiqangiz: o'yin yonida `radio` papkasiga .mp3/.ogg qo'ying).
- Avto-yangilanish: Menyu > "Yangilanishni tekshirish". O'yin GitHub Releases'dan yangi versiyani o'zi yuklab o'rnatadi.

## Loyihani ochish va o'zgartirish

1. https://godotengine.org/download dan Godot 4.7 ("Standard") ni yuklab oling.
2. Godot > Import > shu papkadagi `project.godot`.
3. F5 bosib o'yinni ishga tushiring.

## Fayllar

| Fayl | Nima qiladi |
| --- | --- |
| `scripts/main.gd` | Hamma tizimlarni birlashtiradi: kamera, rejimlar, qonunlar, navigator, saqlash |
| `scripts/menus.gd` | Yuklanish ekrani, bosh menyu, sozlamalar, telefon, do'konlar, avtomaktab |
| `scripts/city.gd` | Shahar, joylar, svetoforlar, bekatlar, metro, qamoqxona |
| `scripts/nav.gd` | Navigator (A* yo'l qidirish) |
| `scripts/traffic.gd`, `scripts/pedestrians.gd` | Transport va piyodalar |
| `scripts/police.gd` | Qidiruv, quvish, ushlash |
| `scripts/jobs.gd` | Ishlar va missiyalar |
| `scripts/weather.gd`, `scripts/radio.gd` | Ob-havo, vaqt; radio va ovozlar |
| `scripts/updater.gd` | Avto-yangilanish (GitHub Releases) |
| `scripts/settings.gd`, `scripts/lang.gd` | Sozlamalar va tarjima |
| `scripts/car_factory.gd`, `scripts/player_car.gd`, `scripts/on_foot.gd` | Mashinalar, salon, o'yinchi |

## Haqiqiy 3D mashina modeli qo'shish

1. Litsenziyasi tijoratga ruxsat beradigan (CC0 yoki CC-BY) modelni `.glb` formatida yuklab oling.
2. `assets/cars/` papkasiga `kobra.glb`, `neksus.glb`, `uchqun.glb`, `damoq.glb` yoki `matis.glb` nomi bilan qo'ying.
3. Model old tomoni +Z ga qaragan, uzunligi metrda bo'lishi kerak. Logotiplarni olib tashlang.

## PRlar avtomatik qo'shiladi (CI)
`.github/workflows/auto-merge.yml`: shu repodagi `claude/*` shoxchasidan `main` ga ochilgan har bir PR
GitHub Actions'da Godot 4.7.2 headless bilan tekshiriladi (import, `-- --autotest` "AUTOTEST DONE" gacha,
`tests/unit/**/test_*.gd` "RESULT fails=0"). Hammasi o'tsa, PR merge-commit bilan o'zi qo'shiladi.
Qoidalar: forklar hech qachon; draft PR kutadi; `no-auto-merge` yorlig'i bor PR qo'shilmaydi;
`.github/` ni o'zgartiradigan PRni faqat egasi qo'shadi. Windows exe eksporti va `updates` ga chiqarish
avvalgidek threadda qoladi.

## Yangi versiya chiqarish (avto-yangilanish uchun)

1. `scripts/updater.gd` dagi `VERSION` ni oshiring (masalan "0.3.0").
2. Godot: Project > Export > Windows Desktop > `ToshkentSimulator.exe`.
3. GitHub > Releases > New release: teg `v0.3.0`, faylni `ToshkentSimulator.exe` nomi bilan biriktiring.
4. O'yinchilar menyudagi tugma orqali yangilanadi.

## v0.4.0: Chilonzor (birinchi sayqallangan tuman)
- 9 qavatli panel uylar: har xil derazalar va pardalar, choklar, yomg'ir izlari, yon devorlarda moviy mozaika
- Balkonlar (ochiq va oynalangan), konditsionerlar, antennalar, podyezdlar va ularning chiroqlari
- Hovli: bolalar maydonchasi, domino stoli, kir simlari, temir garajlar, turgan mashinalar
- Ariqlar, chinor, terak va archa daraxtlari (shamolda tebranadi)
- Shahar ideal emas: axlat, devor yozuvlari, yamoqli asfalt, ko'lmaklar, singan chiroqlar
- Tong pushti va kechqurun oltin nur, AgX rang tizimi, tunda yorug'roq muhit
- Skrinshot rejimi: `--chilshots`
