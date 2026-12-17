# Master ishlar ro'yxati

TASDIQLANGAN: 2026-12-14 13:49 Firdavs: "hammasini qil" (1-2025 hammasi, navbat tartibida).

Jami 2025 ta ish. Manba: tools/masterlist/items_*.txt, holat: production/master-status.tsv.
Tur: T tuzatish, Q qo'shish, O o'chirish, Z o'zgartirish, K tekshirish. Navbat = bosqich (1 birinchi).

## A. Tezlik, qotish va barqarorlik (1-108, navbat 1)

1. [T] osm_city._load: OSM JSON hujjatini Variant o'rniga ustunli massivlarga o'tkazish (~330 MB RAM tejash) — XAR (bajarildi)
2. [T] Avtotest turida 50 ms dan uzun kadrlarni nolga tushirish: har bosqich uchun spikes.log tahlili — OYN
3. [T] Kirish (interyerga kirish) paytidagi qotishni yo'qotish: xonani oldindan fon ipida qurish — OYN
4. [T] Chiqishda interyer tugunlarini bir necha kadrga bo'lib o'chirish (queue_free to'lqini) — OYN (bajarildi)
5. [T] police.gd:87 va osm_city tile ishchilari orasidagi RID poygasini tuzatish (exe yopilishda yiqilish) — OYN
6. [T] Headless rejimda crash_report autoload sababli chiqishda osilib qolishni tuzatish — OYN
7. [T] Sentry TLS -27648 xatosi: yuborishni fon ipiga olish, xato bo'lsa jim o'tkazib yuborish — OYN
8. [Q] Shader oldindan isitish (warm-up) ro'yxatiga Shayxontohurning barcha yangi materiallarini qo'shish — OYN
9. [Q] Yuklash ekranida shader keshini to'ldirish bosqichi va real foiz — OYN
10. [Z] Birinchi ishga tushirishda shader kompilyatsiyasi sababli 1-2 soniyalik qotishni yashirish — OYN
11. [K] RTX 3050 laptop profilida 10 daqiqalik piyoda va mashina turi: o'rtacha FPS, 1% past FPS, eng uzun kadr — OYN
12. [Q] --spiketest natijasini PR izohiga avtomatik yozadigan skript (CI) — OYN
13. [Q] CI da exe avtotestida eng uzun kadr 50 ms dan oshsa PR ni to'xtatish qoidasi — OYN
14. [T] Tile qo'shilganda kolliziya tugunlarini keyingi kadrlarga taqsimlash (hozir 1 tile/kadr, kolliziya keyingi kadr) va o'lchash — XAR (bajarildi)
15. [Z] Tile ishchi iplari sonini protsessor yadrolariga qarab tanlash (2-4) — XAR (bajarildi)
16. [Q] Shayxontohur uchun statik bino meshlarini blok bo'yicha birlashtirish (draw call kamaytirish) — XAR (bajarildi)
17. [Q] Uzoq binolar uchun impostor (tekis rasm) LOD, 400 m dan keyin — XAR (bajarildi)
18. [Q] Occlusion culling: katta devorlar va binolar uchun OccluderInstance3D — XAR (bajarildi)
19. [K] Kadr boshiga draw call soni: maqsad 2500 dan kam (Shayxontohur markazi, kunduz) — OYN
20. [T] Trafik mashinalari soyalarini 40 m dan keyin o'chirish — HAY (bajarildi)
21. [Z] Daraxt MultiMesh larini blokka bo'lib, ko'rinmaganlarini butunlay yashirish — XAR (bajarildi)
22. [Q] Bir xil material uchun bitta ShaderMaterial nusxasi (material keshi) — dublikatlarni topuvchi --memreport bo'limi — OYN
23. [T] Minimap qatlamini qayta qurish chastotasini o'lchash; tunda rang almashishda bitta qayta qurish — OYN
24. [T] M-xarita ochilganda 15 ms; maqsad 8 ms (yorliqlarni keshlash) — OYN
25. [Z] GPS A* yo'l qidiruvini faqat Shayxontohur grafida ishlatish (tezroq) — OYN
26. [Q] Past RAM (8 GB) mashinalarda avtomatik "Past" profil: tekstura o'lchami yarmi, trafik zichligi 60% — OYN
27. [Q] Sozlamalarda "Tezlik ko'rsatkichi" (FPS, kadr vaqti, RAM) kichik burchak paneli — OYN (bajarildi)
28. [T] NPC animatsiya LOD: 30 m dan uzoqda 15 Hz, 60 m dan uzoqda to'xtatish (anim_lod) — Shayxontohur olomonida tekshirish — OYN
29. [T] Ko'p odam bir joyda (Chorsu) to'planganda kadr tushishini o'lchash va chegara qo'yish — OYN
30. [Q] Ovoz manbalari soniga chegara (bir vaqtda 32 ta), uzoqdagilarni o'chirish — OYN
31. [T] Radio WAV fon ipida yuklanishini tekshirish: stansiya almashganda qotmaslik — OYN
32. [T] Mashinaga minish/tushishda kamera almashuvida 1 kadrlik sakrash — OYN
33. [T] Saqlash (save) yozilayotganda kichik qotish: fon ipiga ko'chirish — OYN
34. [Q] Avtosaqlash vaqtida ekranda kichik belgi, qotishsiz — OYN (bajarildi)
35. [T] Yangi o'yin boshlanganda shahar yuklanishi: maqsad 20 soniyadan kam (SSD) — OYN
36. [Q] Yuklash vaqtini avtotestda o'lchab, oldingi versiya bilan solishtirish — OYN
37. [T] VRAM: 6 GB kartada 3 GB dan oshmasligi (Shayxontohur, Yuqori sifat) — OYN
38. [T] RAM: o'yin jarayonida 3 GB dan oshmasligi — uzun turdan keyin xotira o'sishi (leak) testi — OYN
39. [Q] 30 daqiqalik "soak" test: RAM har 5 daqiqada yoziladi, o'sish 50 MB dan oshmasin — OYN
40. [T] Tekstura siqish: barcha yangi bldkit va yo'l teksturalari VRAM siqilgan, mipmap bilan — OYN
41. [Q] LOD uzatish masofasini sifat darajasiga bog'lash (Past/O'rta/Yuqori/Ultra) — OYN
42. [Z] Zarrachalar (chang, tutun, yomg'ir) soniga sifat bo'yicha chegara — OYN
43. [T] Tunda chiroqlar (OmniLight) soni: faqat yaqin 16 ta haqiqiy chiroq, qolgani emissive — OYN
44. [Q] Ko'cha chiroqlari uchun yengil "soxta yorug'lik" (decal/emissive dog') o'rniga — OYN
45. [T] Soyalar: quyosh soyasi kaskadlari sifatga qarab 2/3/4 — OYN
46. [K] Avtomatik sifat tanlash (birinchi ishga tushirish) RTX 3050, GTX 1050, Intel UHD da qanday daraja tanlashini tekshirish — OYN
47. [Q] Sozlamalarda FPS cheklovi 30/60/90/120/cheksiz va VSync — saqlanishini tekshirish — OYN (bajarildi)
48. [T] Oyna rejimi almashganda (to'liq ekran/oyna) qotish va UI masshtab xatosi — OYN
49. [T] Alt+Tab qilib qaytganda tovush va kadr tezligi tiklanishi — OYN (bajarildi)
50. [Q] Fokus yo'qolganda o'yin avtomatik pauza — OYN (bajarildi)
51. [T] Juda uzoq sessiyada (2 soat) o'yin soati va jismoniy taymerlar siljimasligi — OYN
52. [Q] Crash bo'lganda oxirgi 200 qator logni saqlab, keyingi ishga tushishda "xabar yuborish" taklifi — OYN
53. [T] godot.log hajmini cheklash (1.6 GB bo'lgan holat takrorlanmasin): 20 MB dan keyin aylanish — OYN
54. [T] Takrorlanuvchi ogohlantirishlarni (har kadr) jim qilish, logni to'ldirmasin — OYN
55. [K] Vulkan RID limiti: har kadr qayta chiziladigan UI/xarita qolmaganini avtomatik tekshiruvchi test — OYN
56. [Q] Profil rejimi: --probe natijasini grafikka chizadigan tools/physplot ga o'xshash skript — OYN
57. [T] Birinchi 5 daqiqada ochiladigan barcha joylar (DXM, SIM) uchun oldindan yuklash — OYN
58. [Z] Odam modellari meshlarini bir xil skelet bo'yicha birlashtirish (qahramon yaratuvchi bilan kelishib) — OYN
59. [T] Mashina modeli birinchi marta paydo bo'lganda qotish: modellarni yuklash ekranida oldindan yuklash — OYN
60. [Q] Tayyor (yuklab olingan) mashina modellari uchun triangle byudjeti: 60k LOD0, 20k LOD1, 5k LOD2 — OYN
61. [Q] Har yangi assetga "tezlik pasporti": uchburchak, material, tekstura hajmi — CI tekshiradi — OYN
62. [T] Ichkari joylarda tashqi shaharni o'chirish (hozir fonda ishlayaptimi tekshirish) — OYN
63. [T] Metro poyezdi kelganda kadr tushishi — OYN
64. [T] Ob-havo almashganda (yomg'ir boshlanishi) qotish — OYN
65. [T] Kun-tun almashishida GI/ SDFGI qayta hisob qotishi — OYN
66. [Z] SSAO/SSIL sifatini "O'rta" da arzonroq rejimga — OYN
67. [Q] DLSS/FSR o'rniga Godot FSR2 masshtabi sozlamada (Ishlash/Sifat) — OYN
68. [K] Har relizdan oldin "17-band test ro'yxati" bo'yicha avtomatik hisobot fayli production/qa/ — OYN
69. [T] Saqlangan o'yin yuklanganda Shayxontohur tashqarisidagi joyda bo'lsa xavfsiz nuqtaga ko'chirish — OYN (bajarildi)
70. [T] Xarita chegarasidan (play_rect) chiqib ketish yo'llarini (mashina tezlikda devorni teshib o'tish) yopish — OYN (bajarildi)
71. [Q] Chegara yaqinida "Bu yer hali qurilmoqda" yumshoq xabar va qaytish — OYN (bajarildi)
72. [T] Mashina juda tez yurganda tile yuklanishi ulgurmay bo'sh yer ko'rinishi — OYN
73. [T] Jismoniy obyektlar uzoqda uxlatilishi (sleep) — 80 m dan keyin — OYN
74. [Z] Piyodalar navigatsiyasi so'rovlarini bir kadrga ko'pi bilan N ta — OYN
75. [T] Telefon ochilganda 3D sahna fonda kichik o'lchamda chizilsin (tejash) — OYN
76. [T] Pauza menyusida 3D sahna to'xtasin, faqat bitta qotgan kadr ko'rinsin — OYN
77. [Q] Yangilovchi (updater) yuklayotganda o'yin qotmasligi: yuklash fon ipida, tezlik cheklovi — OYN
78. [T] Kichik ekran (1366x768) da UI elementlari ustma-ust tushishi — OYN
79. [T] 4K ekranda UI juda kichik bo'lishi: masshtab avtomatik — OYN
80. [K] 1 soatlik o'yinda xato logida yangi ERROR qatorlari yo'qligini tekshirish — OYN
81. [Q] Har guruh (yo'llar, binolar, odamlar, mashinalar, UI) uchun kadr vaqti byudjeti jadvali — OYN
82. [Q] --probe chiqishida eng og'ir 10 tugun ro'yxati — OYN
83. [Q] Laptopda batareyada ishlaganda avtomatik "tejash" taklifi — OYN
84. [T] Ekran o'lchami o'zgartirilganda (oyna rejimida) post-effektlar qayta yaratilishi qotishi — OYN
85. [T] Kamera tez aylantirilganda (sichqoncha) tile yuklash portlashi — OYN
86. [Q] Mashina tezligiga qarab tile yuklash oldinga (yo'nalish bo'yicha prefetch) — OYN
87. [Q] Tile yuklash navbatini kameraga yaqinligi bo'yicha saralash — OYN
88. [Z] GDScript issiq funksiyalarida tip belgilash (statik tiplar) tezlik uchun — OYN
89. [Q] Eng og'ir GDScript funksiyalarini profil qilish va C++/GDExtension kerakmi baholash — OYN
90. [T] Ko'p Label3D (lavhalar) — uzoqda yashirish — OYN
91. [T] Har kadr string birlashtirish (HUD matnlari) — faqat o'zgarganda yangilash — OYN
92. [Q] Shayxontohur uchun oldindan pishirilgan (baked) yorug'lik xaritasi ichki joylarda — OYN
93. [Q] Ichki joylar uchun LightmapGI (yengil, sifatli) — OYN
94. [K] Chorsu bozori atrofi: kunduz o'rtacha FPS va eng uzun kadr — OYN
95. [K] Chorsu bozori atrofi: tunda chiroqlar bilan FPS — OYN
96. [K] Chorsu bozori atrofi: yomg'irda zarrachalar bilan FPS — OYN
97. [K] Hazrati Imom maydoni: kunduz o'rtacha FPS va eng uzun kadr — OYN
98. [K] Hazrati Imom maydoni: tunda chiroqlar bilan FPS — OYN
99. [K] Hazrati Imom maydoni: yomg'irda zarrachalar bilan FPS — OYN
100. [K] Navoiy ko'chasi tirbandlik soatida: kunduz o'rtacha FPS va eng uzun kadr — OYN
101. [K] Navoiy ko'chasi tirbandlik soatida: tunda chiroqlar bilan FPS — OYN
102. [K] Navoiy ko'chasi tirbandlik soatida: yomg'irda zarrachalar bilan FPS — OYN
103. [K] Tor mahalla ko'chalari: kunduz o'rtacha FPS va eng uzun kadr — OYN
104. [K] Tor mahalla ko'chalari: tunda chiroqlar bilan FPS — OYN
105. [K] Tor mahalla ko'chalari: yomg'irda zarrachalar bilan FPS — OYN
106. [K] Taxtapul darvozasi: kunduz o'rtacha FPS va eng uzun kadr — OYN
107. [K] Taxtapul darvozasi: tunda chiroqlar bilan FPS — OYN
108. [K] Taxtapul darvozasi: yomg'irda zarrachalar bilan FPS — OYN

## B. Shayxontohur yo'llari: qolgan partiyalar (109-246, navbat 2)

109. [Q] 1-band: katta prospekt o'rtasidagi keng ajratgichga daraxt qatori va panjara (OSM da ikki alohida yo'l bo'lsa ham oradagi yashil yer) — XAR (qisman)
110. [Z] 11-band: asfalt rangi yo'l turi bo'yicha (yangi qora / eski kulrang yamoqli) — barcha ko'chalarga tarqatish — XAR (bajarildi)
111. [Z] 20-band: zebra katta ko'chada yangi, kichigida o'chgan — OSM dagi 454 ta piyoda o'tish joyining hammasi — XAR (qisman)
112. [Z] 37-band: mahallada ustma-ust asfalt qatlamlari, chekkada pastki qatlam ko'rinishi — XAR (bajarildi)
113. [Z] 41-band: bo'lak yoshi bo'yicha quyosh/soya rang farqi — XAR (bajarildi)
114. [Z] 52-band: o'rta ko'chada o'chgan chiziqlar joy-joyida — XAR (bajarildi)
115. [Z] 212-band: mahalla, tor ko'cha, hovli yo'llarida notekis chetlar — XAR (bajarildi)
116. [Z] 215-band: OSM surface tegi bor ~600 ko'chaning hammasi o'z qoplamasi bilan — XAR (qisman)
117. [Q] 214-band: Copernicus DEM bo'yicha relyef — Chorsu 433 m, Taxtapul 458 m nishablik — XAR (bajarildi)
118. [Q] 6-band: chorrahalarda yo'l yuzasi birlashuvi (choklar ko'rinmasin) — XAR (bajarildi)
119. [Q] 12-band: lyuk qopqoqlari (yumaloq, kvadrat), yo'l sathidan biroz past/baland — XAR (bajarildi)
120. [Q] 13-band: yo'l chetidagi yomg'ir panjaralari (drain) ostida qorong'ilik — XAR (bajarildi)
121. [Q] 21-band: chorrahada to'xtash chizig'i va "STOP" yozuvi o'zbekcha — XAR (bajarildi)
122. [Q] 22-band: burilish strelkalari bo'yalgan (o'chgan/yangi) — XAR (bajarildi)
123. [Q] 24-band: tunda yo'l chiziqlarining nur qaytarishi (fara yorug'ida) — XAR (bajarildi)
124. [Q] 46-band: chuqurlar (pothole) — mashina urilganda silkinish va ovoz — XAR (bajarildi)
125. [Q] 47-band: yamoq asfalt to'rtburchaklari, chekkasi qora bitum chizig'i — XAR (bajarildi)
126. [Q] 48-band: yomg'irdan keyin chuqurlarda ko'lmak, asta quriydi — XAR (bajarildi)
127. [Q] 49-band: yo'l bo'ylab mayda yoriqlar to'ri (alligator) eski ko'chalarda — XAR (bajarildi)
128. [Q] 53-75 bandlar: yo'l belgilari partiyasi — OSM dagi barcha belgilar to'liq, o'z chizgan teksturamiz — XAR (bajarildi)
129. [Q] 76-80 bandlar: bordyur balandligi ko'cha turiga qarab (prospekt 18 sm, mahalla 8 sm, ba'zan yo'q) — XAR
130. [Q] 82-86 bandlar: trotuar plitasi turlari (yangi bruschatka, eski asfalt, singan plita) — XAR (bajarildi)
131. [Q] 92-band: ariq suvi mavsumga qarab (bahor to'la, kuz quruq) — XAR (bajarildi)
132. [Q] 94-96 bandlar: ariq tubidagi barg, axlat, suv o'ti — XAR (bajarildi)
133. [Q] 111-118 bandlar: chorraha turlari (aylanma, T, Y, ko'p tarmoqli), har biriga to'g'ri chiziqlar — XAR
134. [Q] 146-147 bandlar: tungi yo'l ko'rinishi (ho'l asfalt aksi, chiroq dog'lari) — XAR
135. [T] Two-way ko'cha ikki OSM chizig'i bo'lsa ular orasidagi yerda bo'sh tirqish qolishini tuzatish — XAR (bajarildi)
136. [T] Yo'l va trotuar orasida 2-5 sm "pog'ona" bo'shliqlari (mashina g'ildiragi tushib qoladi) — XAR (qisman)
137. [T] Ko'prik va kanal ustidagi yo'llarda yo'l sathi uzilishi — XAR
138. [T] Yo'l tugagan joyda (dead end) to'satdan kesilgan chekka — dumaloq tugash — XAR (bajarildi)
139. [T] Juda qisqa OSM bo'laklarida chiziqlar noto'g'ri yo'nalish — XAR (qisman)
140. [Q] Yo'l turlari tekshiruvi: --roadcheck Shayxontohur uchun alohida hisobot (xato foizi) — XAR (bajarildi)
141. [Q] Har partiya uchun yo'l rasmlari to'plami: piyoda, haydovchi, osmondan (oldin/keyin) — XAR (bajarildi)
142. [K] Shayxontohurdagi barcha nomli ko'chalarni OSM ro'yxati bilan solishtirish: tushib qolgani yo'q — XAR
143. [Q] Ko'cha nomi lavhalari (oq-ko'k) burchak uylarda, haqiqiy nomlar bilan — XAR (bajarildi)
144. [Q] Uy raqami lavhalari darvoza va podyezdlarda — XAR
145. [Z] Navoiy ko'chasi (keng prospekt) ko'rinishini real holatga moslash: tramvay izi yo'q, ajratgich — XAR
146. [Z] Abdulla Qodiriy va Beruniy ko'chalari kesishmasini real chorraha shakliga — XAR
147. [Q] Sag'bon va Zarqaynar ko'chalaridagi tor bo'laklar uchun alohida "eski shahar" uslubi — XAR
148. [Q] Chorsu atrofidagi aylanma harakat va avtobus to'xtash cho'ntaklari — XAR
149. [Q] Hazrati Imom majmuasi atrofidagi piyoda zonasi (mashina kirmaydi), tosh yotqizilgan — XAR
150. [Q] Taxtapul darvozasi atrofi: yo'l darvozani aylanib o'tadi, tosh maydoncha — XAR
151. [Q] Yer osti piyoda o'tish joyi (Chorsu): zinapoya, ichkarida savdo rastalari — XAR
152. [Q] Yer usti piyoda ko'prigi (prospektlarda bor joyda) — OSM bo'yicha — XAR
153. [Q] Bo'zsuv kanali ustidagi ko'priklar: har biri o'z shakli (beton, eski temir panjara) — XAR
154. [Q] Kanal bo'yidagi beton qirg'oq va panjara — XAR
155. [Q] Shiddatli yo'llarda temir to'siq (guard rail) — faqat haqiqiy joylarda — XAR
156. [Q] Avtobus bekatlari uchun yo'l cheti cho'ntaklari (bus bay) OSM bekatlari joyida — XAR
157. [Q] Taksi to'xtash joylari Chorsu va metro yonida, chiziq bilan — XAR
158. [Q] Avtoturargoh (parking) chiziqlari OSM parking maydonlarida — XAR
159. [Q] Benzin shoxobchasi kirish-chiqish yo'llari va yuzasi (beton) — XAR
160. [Q] Hovli ichki yo'llari va podyezd oldidagi kichik maydonchalar — XAR
161. [Q] Mahallada yo'l o'rtasidagi kichik "yotgan politsiyachi" (bump) — haqiqiy joylarda — XAR
162. [Q] Yo'l ta'miri zonalari (to'siq, konus, qazilgan chuqur) — tasodifiy, har kun boshqa joyda — XAR
163. [Q] Qor/yomg'irdan keyin yo'l chetida qum va loy chizig'i — XAR
164. [Q] Kuzda yo'l chetida barglar uyumi, shamolda uchadi — XAR
165. [Q] Trotuar chetidagi daraxt aylanasi (beton halqa yoki panjara) — XAR
166. [Q] Ko'cha bo'ylab yer osti kommunikatsiya chiziqlari (gaz quvuri sariq, devor bo'ylab) — XAR
167. [Z] Gaz quvurlari darvozalar ustidan ko'prik bo'lib o'tishi (mahallaga xos) — XAR
168. [Q] Yo'l yoqasida elektr ustunlari va simlar (Shayxontohurda ko'p) — sim chiziqlari osilib turadi — XAR
169. [Q] Svetofor ustunlari va kamera ustunlari (radar) bir uslubda — XAR
170. [Q] Yo'l chetida "Ehtiyot bo'ling, bolalar" belgisi maktablar yonida — XAR (bajarildi)
171. [Q] Maktab oldida sariq-qora zebra va tezlik bumplari — XAR
172. [Q] Masjid oldida juma kuni mashinalar ikki qator turishi (tirbandlik) — vaqt bo'yicha — XAR
173. [T] Yo'l chiziqlari yo'l chetidan chiqib ketgan joylar (keng burilishlarda) — XAR
174. [T] Kolliziya: trotuar bordyuridan mashina sakrab ketishi (juda baland kolliziya) — XAR
175. [T] Kolliziya: piyoda bordyurga qoqilib qolishi (step height) — XAR
176. [Q] Yo'l ustidagi yozuvlar: "AVTOBUS", "TAKSI", "STOP" — o'zbekcha, kirill aralash eski joylarda — XAR
177. [Q] Tor ko'chalarda bir tomonlama harakat belgilari — OSM oneway bo'yicha — XAR (bajarildi)
178. [K] Yo'l kengliklarini haqiqiy o'lchov bilan solishtirish (OSM lanes/width teglari) — XAR (bajarildi)
179. [Q] Lanes tegi bor yo'llarda chiziqlar soni aynan teg bo'yicha — XAR
180. [Q] Burilish yo'laklari (turn lanes) OSM turn:lanes bo'yicha strelkalar — XAR
181. [Q] Chorrahada piyoda orolchasi (refuge island) — katta chorrahalarda — XAR
182. [Q] Yo'l yoqasidagi o't-o'lan (bordyur va devor orasidagi tor yashil tasma) — XAR (qisman)
183. [Q] Mahalla yo'lida o'rtadan oqadigan ariq + taxta ko'prikchalar (33-band davomi, hamma mos ko'chalarga) — XAR
184. [Q] Darvoza oldidan ariq ustiga yotqizilgan beton plita (mashina kirishi uchun) — XAR
185. [Q] Yo'l chetida qum, shag'al, g'isht uyumlari (qurilish bo'layotgan hovlilar) — XAR
186. [Q] Mahalla ko'chasining tugash joyida aylanib olish maydonchasi — XAR
187. [T] Yo'l nomlari minimapda va GPS da bir xil yozilsin (o'zbek lotin) — XAR
188. [Q] Ko'cha nomini birinchi marta kirganda kichik sarlavha ("Sag'bon ko'chasi") — XAR
189. [Q] Yo'l turlariga qarab mashina g'ildiragi ovozi (asfalt, tosh, tuproq, beton plita) — XAR
190. [Q] Tuproq yo'lda chang ko'tarilishi (yozda) va loy (yomg'irda) — XAR
191. [Q] Tosh yo'lda mashina mayda silkinishi (kamera titrashi) — XAR
192. [Q] Yo'l belgisi ustunlarida eski e'lonlar va stikerlar — XAR
193. [K] Yo'llar 1-225 ro'yxatining har bandi uchun "qilindi" belgisi va rasm — Firdavsga bitta xabar — XAR
194. [K] Navoiy ko'chasi: yo'l qoplamasi, kengligi va chiziqlari haqiqatga mos — XAR
195. [K] Navoiy ko'chasi: trotuar, bordyur va daraxt qatori — XAR
196. [K] Navoiy ko'chasi: svetofor, belgilar va zebralar OSM bo'yicha — XAR
197. [K] Navoiy ko'chasi: kechki va tungi yoritish — XAR
198. [K] Navoiy ko'chasi: haydovchi va piyoda rasmlari oldin/keyin — XAR
199. [K] Abdulla Qodiriy ko'chasi: yo'l qoplamasi, kengligi va chiziqlari haqiqatga mos — XAR
200. [K] Abdulla Qodiriy ko'chasi: trotuar, bordyur va daraxt qatori — XAR
201. [K] Abdulla Qodiriy ko'chasi: svetofor, belgilar va zebralar OSM bo'yicha — XAR
202. [K] Abdulla Qodiriy ko'chasi: kechki va tungi yoritish — XAR
203. [K] Abdulla Qodiriy ko'chasi: haydovchi va piyoda rasmlari oldin/keyin — XAR
204. [K] Beruniy ko'chasi: yo'l qoplamasi, kengligi va chiziqlari haqiqatga mos — XAR
205. [K] Beruniy ko'chasi: trotuar, bordyur va daraxt qatori — XAR
206. [K] Beruniy ko'chasi: svetofor, belgilar va zebralar OSM bo'yicha — XAR
207. [K] Beruniy ko'chasi: kechki va tungi yoritish — XAR
208. [K] Beruniy ko'chasi: haydovchi va piyoda rasmlari oldin/keyin — XAR
209. [K] Farobiy ko'chasi: yo'l qoplamasi, kengligi va chiziqlari haqiqatga mos — XAR
210. [K] Farobiy ko'chasi: trotuar, bordyur va daraxt qatori — XAR
211. [K] Farobiy ko'chasi: svetofor, belgilar va zebralar OSM bo'yicha — XAR
212. [K] Farobiy ko'chasi: kechki va tungi yoritish — XAR
213. [K] Farobiy ko'chasi: haydovchi va piyoda rasmlari oldin/keyin — XAR
214. [K] Sag'bon ko'chasi: yo'l qoplamasi, kengligi va chiziqlari haqiqatga mos — XAR
215. [K] Sag'bon ko'chasi: trotuar, bordyur va daraxt qatori — XAR
216. [K] Sag'bon ko'chasi: svetofor, belgilar va zebralar OSM bo'yicha — XAR
217. [K] Sag'bon ko'chasi: kechki va tungi yoritish — XAR
218. [K] Sag'bon ko'chasi: haydovchi va piyoda rasmlari oldin/keyin — XAR
219. [K] Zarqaynar ko'chasi: yo'l qoplamasi, kengligi va chiziqlari haqiqatga mos — XAR
220. [K] Zarqaynar ko'chasi: trotuar, bordyur va daraxt qatori — XAR
221. [K] Zarqaynar ko'chasi: svetofor, belgilar va zebralar OSM bo'yicha — XAR
222. [K] Zarqaynar ko'chasi: kechki va tungi yoritish — XAR
223. [K] Zarqaynar ko'chasi: haydovchi va piyoda rasmlari oldin/keyin — XAR
224. [K] Qorasaroy ko'chasi: yo'l qoplamasi, kengligi va chiziqlari haqiqatga mos — XAR
225. [K] Qorasaroy ko'chasi: trotuar, bordyur va daraxt qatori — XAR
226. [K] Qorasaroy ko'chasi: svetofor, belgilar va zebralar OSM bo'yicha — XAR
227. [K] Qorasaroy ko'chasi: kechki va tungi yoritish — XAR
228. [K] Qorasaroy ko'chasi: haydovchi va piyoda rasmlari oldin/keyin — XAR
229. [K] Ko'kcha darvoza ko'chasi: yo'l qoplamasi, kengligi va chiziqlari haqiqatga mos — XAR
230. [K] Ko'kcha darvoza ko'chasi: trotuar, bordyur va daraxt qatori — XAR
231. [K] Ko'kcha darvoza ko'chasi: svetofor, belgilar va zebralar OSM bo'yicha — XAR
232. [K] Ko'kcha darvoza ko'chasi: kechki va tungi yoritish — XAR
233. [K] Ko'kcha darvoza ko'chasi: haydovchi va piyoda rasmlari oldin/keyin — XAR
234. [K] Samarqand darvoza ko'chasi: yo'l qoplamasi, kengligi va chiziqlari haqiqatga mos — XAR
235. [K] Samarqand darvoza ko'chasi: trotuar, bordyur va daraxt qatori — XAR
236. [K] Samarqand darvoza ko'chasi: svetofor, belgilar va zebralar OSM bo'yicha — XAR
237. [K] Samarqand darvoza ko'chasi: kechki va tungi yoritish — XAR
238. [K] Samarqand darvoza ko'chasi: haydovchi va piyoda rasmlari oldin/keyin — XAR
239. [K] Shayxontohur ko'chasi: yo'l qoplamasi, kengligi va chiziqlari haqiqatga mos — XAR
240. [K] Shayxontohur ko'chasi: trotuar, bordyur va daraxt qatori — XAR
241. [K] Shayxontohur ko'chasi: svetofor, belgilar va zebralar OSM bo'yicha — XAR
242. [K] Shayxontohur ko'chasi: kechki va tungi yoritish — XAR
243. [K] Shayxontohur ko'chasi: haydovchi va piyoda rasmlari oldin/keyin — XAR
244. [T] Yo'l shaderida uzoqda ko'rinadigan takroriy naqsh (tiling) — XAR
245. [T] Zebra chiziqlari yo'l yuzasiga "z-fighting" bilan miltillashi — XAR
246. [T] Yo'l chetidagi panjara (avenue fence) bekat oldida uzilmay qolgan joylar — XAR

## C. Chorrahalar, svetofor, belgilar (247-294, navbat 2)

247. [Q] Svetofor 4, 6-16, 19, 21-22 bandlari (qolgan svetofor ishlari) — XAR (qisman)
248. [Q] Piyoda svetofori: yashil odamcha, qolgan soniya tablosi, ovozli signal (ko'zi ojizlar uchun) — XAR
249. [Q] Svetofor taymeri (raqamli) katta chorrahalarda — XAR
250. [Q] Qo'shimcha seksiya (yashil strelka) bor joylarda chapga/o'ngga burilish — XAR
251. [Q] Tunda 23:00-06:00 sariq miltillash (55-band) — kichik chorrahalarda tekshirish — XAR
252. [Q] Svetofor ishlamay qolganda YPX inspektori qo'li bilan boshqarishi (tasodifiy voqea) — XAR
253. [Q] Chorrahada "Asosiy yo'l" belgisi va ustunlik qoidalari trafik AI da — XAR
254. [Q] "Yo'l bering" uchburchagi bor joyda AI to'xtab o'tishi — XAR
255. [Q] Aylanma harakat (krug) belgisi va AI qoidasi — XAR
256. [Q] Tezlik cheklovi belgilari (40/60/70) ko'cha turiga qarab, HUD bilan bir xil — XAR
257. [Q] "To'xtash taqiqlangan" belgilari va jarima mantig'i — XAR
258. [Q] "Kirish taqiqlangan" (g'isht) belgisi bir tomonlama ko'chalarda — XAR
259. [Q] Piyoda o'tish joyi belgisi (ko'k kvadrat) har zebra yonida — XAR
260. [Q] Belgilar orqa tomoni kulrang metall, ba'zilari qiyshaygan — XAR
261. [Q] Eski, rangi o'chgan belgilar mahallada; yangi, yorqin belgilar prospektda — XAR
262. [Q] Yo'nalish ko'rsatkichlari (ko'k lavha: "Chorsu ←, Olmazor →") katta chorrahalarda — XAR
263. [Q] Yer osti o'tish joyiga ko'rsatkich belgi — XAR
264. [Q] Avtobus bekati belgisi ("A" harfi) va marshrut raqamlari lavhasi — XAR
265. [Q] Svetofor ustunida ko'cha nomi lavhasi — XAR
266. [T] Svetofor boshlari yo'lga to'g'ri qaramaydigan joylar (burchakli chorrahalar) — XAR
267. [T] Bir chorrahada ikki svetofor bir-biriga zid fazada — XAR
268. [T] Svetofor yashil bo'lsa ham AI mashinalar turib qolishi (chorraha band holati) — XAR
269. [Q] Chorrahada sariq "to'r" (box junction) chizig'i katta chorrahalarda — XAR
270. [Q] Chorrahada kutayotgan mashinalar uchun "chap burilish kutish" joyi — XAR
271. [Q] Qizilda o'tgan o'yinchi uchun radar + YPX reaksiyasi (driving thread bilan) — XAR
272. [Q] Svetofor ustunlarida reklama lavhalari yo'q (haqiqatga mos), faqat belgilar — XAR
273. [Q] Svetofor nurining tunda yo'lga tushgan rangli aksi — XAR
274. [Q] Yomg'irda svetofor chiroqlari atrofida nur halqasi (bloom) — XAR
275. [K] Shayxontohurdagi barcha OSM traffic_signals tugunlari o'yinda borligini sanash — XAR
276. [K] Har chorrahada piyoda va mashina fazalari to'qnashmasligi testi — XAR
277. [Q] Piyodalar qizilda ham ba'zan o'tishi (jaywalking), lekin kam — XAR
278. [Q] Chorrahada tirbandlik paytida signal chalish ovozlari — XAR
279. [Q] Chorrahada gazeta/suv sotayotgan bolalar (51-band) — faqat katta chorrahalarda, kunduzi — XAR
280. [Q] Chorrahada derazani artuvchi yigitlar — rad etsa ketadi — XAR
281. [Q] Svetofor qizilda mashinalar orasida yurgan sotuvchilar (gul, salfetka) — XAR
282. [Q] Burilish chiroqlari (povorotnik) yonib-o'chishi AI mashinalarda burilishdan oldin — XAR
283. [Q] Tormoz chiroqlari AI mashinalarda to'xtaganda — XAR
284. [Q] Chorraha yaqinida "radar" ogohlantirish belgisi (kamera bor joyda 120 m oldin) — XAR
285. [Q] Ish vaqti tirbandlik: 08:00-09:30 va 17:30-19:00 chorrahalar to'la — XAR
286. [Q] Chorrahalarda tez yordam o'tganda mashinalar chetga surilishi — XAR
287. [Q] Yo'l bo'yi tezlikni ko'rsatuvchi "Sizning tezligingiz" tablosi (maktab yonida) — XAR
288. [Q] Chorrahadagi bordyur rampalari (nogironlar aravachasi uchun past joy) — XAR
289. [T] Zebra chizig'i bordyur rampasiga to'g'ri tushmasligi — XAR
290. [Q] Taktil plitka (sariq bo'rtiq) yangi trotuarlarda zebra oldida — XAR
291. [Q] Svetofor yonida tugma (piyoda chaqiruv) — bosish animatsiyasi — XAR
292. [Q] Chorrahada vaqtincha "ta'mir" svetofori (ko'chma) yo'l ishlari bo'lganda — XAR
293. [Q] Belgi va svetofor ustunlari uchun kolliziya, mashina urilsa egiladi (oddiy) — XAR
294. [Q] Urib yiqitilgan belgi keyingi kuni tiklangan bo'ladi — XAR

## D. Trotuar, bordyur, ariq, lyuk (295-325, navbat 2)

295. [Z] 15-16 bandlar: oq-qora bordyur faqat o'rta/katta ko'chada — hamma mos joyga — XAR (qisman)
296. [Z] 17, 91, 93 bandlar: beton ariqlar va taxta ko'prikchalar — qolgan mahalla ko'chalari — XAR (qisman)
297. [Z] 81-band: mahallada eski asfalt trotuar — yoriq va yamoqlar bilan — XAR (qisman)
298. [Q] Trotuar balandligi va pog'onalari piyoda kamerasida tabiiy ko'rinsin — XAR
299. [Q] Trotuarda daraxt ildizi ko'targan plitalar — XAR
300. [Q] Trotuar chetida bordyur bo'yoqlari (oq-qora) qishdan keyin o'chgan — XAR
301. [Q] Podyezd oldida trotuardan uyga beton yo'lakcha — XAR
302. [Q] Do'kon oldida trotuar ustiga chiqarilgan stol, yashik, tovar (game thread bilan) — XAR
303. [Q] Trotuarda to'xtatib qo'yilgan mashinalar (Toshkentga xos) — tor ko'chalarda — XAR
304. [Q] Trotuarda elektr va telefon taqsimlash qutilari (kulrang shkaf) — XAR
305. [Q] Trotuar bo'ylab "trotuar plitasi yangilanmoqda" ta'mir bo'laklari — XAR
306. [Q] Ariq suvi oqimi shaderi: tezlik, ko'pik, yaltirash — XAR (qisman)
307. [Q] Ariqqa tushgan barglar suv bilan oqadi — XAR
308. [Q] Ariq chetida o'sgan o't va qamish — XAR (qisman)
309. [Q] Ariqda yuvinayotgan, o'ynayotgan bolalar (yozda) — XAR
310. [Q] Ariqdan chelak bilan suv olayotgan ayol (hovli sug'orish) — XAR
311. [Q] Ariq ustiga osilgan tut daraxtlari — XAR
312. [Q] Ariq bo'yidagi so'rilar (choyxona, hovli oldi) — XAR
313. [Q] Ariq kesishgan joyda kichik shlyuz (temir qopqoq) — XAR
314. [Q] Beton ariq devorida yosun va suv izi — XAR (qisman)
315. [Q] Quruq ariqda axlat (plastik idish) — juda kam, realistik — XAR
316. [Q] Lyuk qopqoqlari ustida o'zbekcha/ruscha yozuv (o'z dizaynimiz) — XAR (bajarildi)
317. [Q] Ochiq qolgan lyuk (xavfli) — ustida to'siq, tasodifiy voqea — XAR
318. [Q] Lyuk ustidan mashina o'tganda "taq" ovozi — XAR (bajarildi)
319. [Q] Yomg'ir panjarasi (drain) ostiga suv oqib tushishi yomg'irda — XAR
320. [Q] Trotuar chetida bekat oldida yuqori bordyur (avtobusga chiqish uchun) — XAR
321. [T] Trotuar va bino devori orasida havoda turgan yoki yerga botgan qismlar — XAR
322. [T] Trotuar burilishlarda uchburchak tishlar (geometriya xatosi) — XAR
323. [Q] Trotuar ustida daraxt soyasi bo'ylab tushgan barglar (kuz) — XAR
324. [Q] Trotuar o'rtasida turgan beton gul tuvaklar (yangi joylarda) — XAR
325. [Q] Mahalla ko'chasida trotuar yo'q joylar — piyodalar yo'l chetida yuradi (AI bilan) — XAR

## E. Shayxontohur binolari va mahalla uylari (326-465, navbat 2)

326. [Q] Oddiy mahalla uylari real 3D: paxsa va g'isht devor, tom (shifer, temir), ayvon — BIN (qisman)
327. [Q] Mahalla uyining 6 xil turi: bir qavatli eski, ikki qavatli yangi, qurilayotgan, sotuvdagi, tashlandiq, boy hovli — BIN (bajarildi)
328. [Q] Darvozalar: temir naqshli (4 tur bor), yog'och o'ymakor, oddiy temir varaq — rangi har xil — BIN (bajarildi)
329. [Q] 32-band: darvoza ustidagi kichik ayvon va o'ymakor yog'och eshiklar — BIN (bajarildi)
330. [Q] Uy devorlarida ko'chgan suvoq, ostidan paxsa ko'rinadi (31-band) — BIN (bajarildi)
331. [Q] Devor tagida namlik dog'i va oq tuz izi (185-188 bandlar, buildings ulushi) — BIN (bajarildi)
332. [Q] To'y chodiri (shamiyona) hovli oldida — to'y kunlari — BIN (bajarildi)
333. [Q] Tom ustida suv baki, antenna, sun'iy yo'ldosh likopchasi — BIN (bajarildi)
334. [Q] Tom ustida qurutilayotgan meva (o'rik, uzum) yozda — BIN (bajarildi)
335. [Q] Hovli ichi (darvoza ochiq bo'lsa ko'rinadi): so'ri, tok ishkomi, tandir, gulzor — BIN (bajarildi)
336. [Q] Hovli devoridan oshib chiqqan tok va anor shoxlari — BIN (bajarildi)
337. [Q] Gaz hisoblagichi va quvur har uy devorida — BIN (bajarildi)
338. [Q] Elektr hisoblagichi qutisi darvoza yonida — BIN (bajarildi)
339. [Q] Ko'p qavatli uylar (Shayxontohurdagi 4-9 qavatli panel uylar) — OSM levels bo'yicha balandlik — BIN (bajarildi)
340. [Q] OSM da levels yo'q binolar uchun aqlli taxmin (maydon va turga qarab) — BIN (bajarildi)
341. [Q] Overture/Microsoft qo'shgan 3 761 bino uchun tom shakli va balandlik tekshiruvi — BIN (qisman)
342. [T] Bino ustma-ust tushishi (OSM va ML konturi bir joyda ikki marta) — BIN (bajarildi)
343. [T] Yo'lga chiqib turgan bino konturlari (ML xatosi) — yo'l chetidan kesish — BIN (bajarildi)
344. [T] Juda kichik "bino"lar (2x2 m) — kiosk yoki o'chirish — BIN (bajarildi)
345. [Q] Birinchi qavati do'kon bo'lgan uylar: vitrina, yozuv, jalyuzi — BIN (bajarildi)
346. [Q] Do'kon peshlavhalari (8 tur bor) — Shayxontohurdagi har do'konga mos nom (o'ylab topilgan) — BIN (bajarildi)
347. [Q] Kechasi do'kon jalyuzilari yopiq, ba'zilari ochiq (24/7) — BIN (bajarildi)
348. [Q] Shayxontohurdagi maktab binolari (OSM school) — sport maydoni, devor, darvoza — BIN (bajarildi)
349. [Q] Bog'chalar — rangli devor, o'yin maydonchasi — BIN (bajarildi)
350. [Q] Poliklinika va oilaviy shifokor punkti binolari — BIN (qisman)
351. [Q] Mahalla fuqarolar yig'ini binosi (har mahallada), oldida bayroq — BIN (bajarildi)
352. [Q] Kichik mahalla masjidlari (har mahallada): gumbaz, minora, tahoratxona — BIN (bajarildi)
353. [Q] Choyxona binolari (guzarlarda) — ayvon, so'ri, samovar tutuni — BIN (bajarildi)
354. [Q] Hammom (eski shahar) — gumbazli tom, mo'ri — BIN (bajarildi)
355. [Q] Novvoyxonalar — tandir og'zi ko'chaga qaragan — BIN (bajarildi)
356. [Q] Qassobxona va go'sht do'konlari — BIN (bajarildi)
357. [Q] Avtomobil ustaxonalari (garajlar qatori) — ochiq darvoza, mashina ko'tarilgan — BIN (qisman)
358. [Q] Garajlar qatori (temir garajlar, rangli eshiklar) panel uylar orqasida — BIN (bajarildi)
359. [Q] Qurilish maydonlari: kran, beton karkas, to'siq, ishchilar — BIN (qisman)
360. [Q] Tashlandiq bino: singan deraza, devor yozuvlari yo'q (toza) — BIN (bajarildi)
361. [Q] Yangi turar joy majmualari (Shayxontohurda qurilganlar) — zamonaviy fasad — BIN (bajarildi)
362. [Q] Bank filiali binosi (o'ylab topilgan nom), bankomat tashqarida — BIN
363. [Q] Pochta binosi tashqi ko'rinishi (ichkari game thread) — BIN
364. [Q] DXM binosi tashqi ko'rinishi haqiqiy Shayxontohur DXM joyida — BIN
365. [Q] Avtomaktab binosi va maydoncha (imtihon uchun) — BIN
366. [Q] Benzin shoxobchasi: soyabon, kolonkalar, do'kon (o'z nomimiz) — BIN
367. [Q] Metan quyish shoxobchasi va navbat (mashinalar qatori) — BIN
368. [Q] Vulkanizatsiya (shina ustaxonasi) — shinalar uyumi tashqarida — BIN (bajarildi)
369. [Q] Avtomoyka — qo'lda yozilgan narx taxtasi (52-band) — BIN
370. [Q] Dorixona — yashil xoch belgisi (o'z dizayn), vitrina — BIN
371. [Q] Supermarket (o'z nomi) — avtoturargoh, aravachalar — BIN
372. [Q] Kichik oziq-ovqat do'konlari ("magazin") har ko'chada — BIN
373. [Q] Telefon ta'mirlash va SIM do'konchalari (Chorsu atrofi) — BIN
374. [Q] Restoran va to'yxonalar — katta zal, chiroqli fasad — BIN
375. [Q] Mehmonxona (Chorsu mehmonxonasi o'rnida o'z nomi bilan) — BIN
376. [Q] Sirk binosi (Chorsu yonida) — gumbazli, o'z nomi bilan — BIN
377. [Q] Kitob do'koni va kutubxona — BIN
378. [Q] Sport majmuasi / stadion (mahalla stadioni) — BIN
379. [Q] Kasalxona majmuasi (tashqi ko'rinish, tez yordam kirishi) — BIN
380. [Q] Militsiya bo'limi binosi (tashqi ko'rinish, mashinalar turadi) — BIN
381. [Q] O't o'chirish qismi — qizil darvozalar, minora — BIN
382. [Q] Ko'p qavatli uylarda podyezd raqamlari va kvartira raqam lavhasi — BIN
383. [Q] Panel uylarda zinapoya derazalari (har qavat o'rtasida) — BIN (bajarildi)
384. [Q] Panel uylarning ostki (podval) derazalari va mushuklar — BIN
385. [Q] Balkonlarga yopishtirilgan qo'shimcha xonalar (Toshkentga xos) — BIN
386. [Q] Birinchi qavat egalari qurgan qo'shimcha kirishlar (do'konga aylantirilgan) — BIN
387. [Q] Panel uyda har xil rangli balkon oynalari va romlar (eski yog'och, yangi plastik) — BIN
388. [Q] Kechasi derazalar: har xil vaqtda yonadi/o'chadi, TV ko'kish nuri — BIN (bajarildi)
389. [Q] Bino LOD lari orasidagi o'tish (pop-in) ko'rinmasligi — BIN
390. [T] Bino devorlari yerga tegmay havoda turishi (relyef qo'shilgandan keyin ayniqsa) — BIN
391. [T] Bir xil bino modeli yonma-yon takrorlanishi — aylantirish va variant — BIN
392. [Q] Har binoga tasodifiy eskirish darajasi (yangi, o'rta, eski) — BIN
393. [Q] Bino fasadida yomg'ir izi (tomdan oqib tushgan qora chiziqlar) — BIN (bajarildi)
394. [Q] Konditsioner tomchilari ostida trotuarda dog' — BIN (bajarildi)
395. [Q] Derazalarda temir panjara (birinchi qavatlar) — BIN (bajarildi)
396. [Q] Deraza tokchalarida gul tuvaklar va mushuk — BIN (qisman)
397. [Q] Bino burchagida ko'cha nomi va uy raqami (oq-ko'k lavha) — BIN
398. [Q] Bino devoriga osilgan reklama bannerlari (o'z brendlarimiz, ko'p emas) — BIN
399. [Q] Fasaddagi elektr simlari va kabellar (eski binolarda tartibsiz) — BIN
400. [Q] Tom ustida kaptarxona (mahallada) — BIN
401. [Q] Tom ustidagi mo'rilar va qishda tutun (48-band) — BIN
402. [Q] Hovlida osilgan kir (har kuni har xil) — BIN (qisman)
403. [Q] Hovlida turgan mashina (ba'zilarida), velosiped, aravacha — BIN
404. [Q] Hovli devoriga suyab qo'yilgan narvon, belkurak — BIN (qisman)
405. [Q] Eski shahar uylari orasida tor yo'laklar (tupik) — piyoda o'tadi — BIN
406. [Q] OSM gate tugunlari (167 ta) — darvozalar aynan o'sha joylarda — BIN
407. [Q] OSM fountain (54 ta) — favvoralar joyida (ishlaydigan, kechasi yoritilgan) — BIN
408. [Q] Binolar va landmarklar orasidagi yashil hududlarni to'g'ri chegaralash — BIN
409. [K] Shayxontohur bino soni: OSM 9 933 + ML 3 761 — o'yinda nechta, ortiqchasi va yetishmaganini hisobot — BIN
410. [K] Har mahallani piyoda aylanib rasmga olish: takror, uchib turgan, kesishgan bino yo'qligi — BIN
411. [Z] Bino rangi: Shayxontohurga xos sarg'ish-oq suvoq, qizil g'isht, kulrang panel — palitra — BIN
412. [Q] Bino fasadi naqshlari (eski shahar uylarida girih, panjara) — o'zimizning naqshlar — BIN
413. [Q] Yangi binolarda o'zbek naqshli panjaralar va peshtoqlar — BIN
414. [Q] Kechasi fasad yoritgichlari (restoranlar, mehmonxona) — rangli LED lentalar — BIN
415. [Z] Ko'kcha mahallasi: uy turlari va tom shakllari real — BIN
416. [Z] Ko'kcha mahallasi: darvozalar, devorlar va ko'cha yuzi — BIN
417. [Z] Ko'kcha mahallasi: hovli ichi va daraxtlar — BIN
418. [Z] Ko'kcha mahallasi: do'konlar va guzar — BIN
419. [Z] Ko'kcha mahallasi: piyoda ko'zi bilan 10 ta rasm va 1-10 baho — BIN
420. [Z] Sebzor atrofi: uy turlari va tom shakllari real — BIN
421. [Z] Sebzor atrofi: darvozalar, devorlar va ko'cha yuzi — BIN
422. [Z] Sebzor atrofi: hovli ichi va daraxtlar — BIN
423. [Z] Sebzor atrofi: do'konlar va guzar — BIN
424. [Z] Sebzor atrofi: piyoda ko'zi bilan 10 ta rasm va 1-10 baho — BIN
425. [Z] Qorasaroy atrofi: uy turlari va tom shakllari real — BIN
426. [Z] Qorasaroy atrofi: darvozalar, devorlar va ko'cha yuzi — BIN
427. [Z] Qorasaroy atrofi: hovli ichi va daraxtlar — BIN
428. [Z] Qorasaroy atrofi: do'konlar va guzar — BIN
429. [Z] Qorasaroy atrofi: piyoda ko'zi bilan 10 ta rasm va 1-10 baho — BIN
430. [Z] Taxtapul atrofi: uy turlari va tom shakllari real — BIN
431. [Z] Taxtapul atrofi: darvozalar, devorlar va ko'cha yuzi — BIN
432. [Z] Taxtapul atrofi: hovli ichi va daraxtlar — BIN
433. [Z] Taxtapul atrofi: do'konlar va guzar — BIN
434. [Z] Taxtapul atrofi: piyoda ko'zi bilan 10 ta rasm va 1-10 baho — BIN
435. [Z] Chorsu atrofi: uy turlari va tom shakllari real — BIN
436. [Z] Chorsu atrofi: darvozalar, devorlar va ko'cha yuzi — BIN
437. [Z] Chorsu atrofi: hovli ichi va daraxtlar — BIN
438. [Z] Chorsu atrofi: do'konlar va guzar — BIN
439. [Z] Chorsu atrofi: piyoda ko'zi bilan 10 ta rasm va 1-10 baho — BIN
440. [Z] Hazrati Imom atrofi: uy turlari va tom shakllari real — BIN
441. [Z] Hazrati Imom atrofi: darvozalar, devorlar va ko'cha yuzi — BIN
442. [Z] Hazrati Imom atrofi: hovli ichi va daraxtlar — BIN
443. [Z] Hazrati Imom atrofi: do'konlar va guzar — BIN
444. [Z] Hazrati Imom atrofi: piyoda ko'zi bilan 10 ta rasm va 1-10 baho — BIN
445. [Q] Panel uylarning har birida OSM levels bo'yicha aniq qavatlar soni va podyezdlar soni — BIN
446. [Q] Uylar orasidagi hovlilarda garaj, kir yoyish, o'yin maydoni (yards) — Shayxontohurdagi har hovliga — BIN
447. [Q] Ko'p qavatli uylar tagida birinchi qavat do'konlarining kirishlari trotuarga — BIN
448. [Q] Tom ustidagi reklama yozuvlari (eski, o'z nomimiz bilan) baland uylarda — BIN
449. [Q] Binolarda kondensator suv quvurlari va konditsioner shlanglari — BIN
450. [Q] Panel uylarda qavatlar orasidagi choklar (germetik qora chiziqlar) — BIN
451. [Q] Eski uylarda yog'och derazalar, oyna ortida gazeta yopishtirilgan — BIN
452. [Q] Darvozalar ustidagi chiroq (kechasi yoniq) va qo'ng'iroq tugmasi — BIN
453. [Q] Hovli devorlarida eski eshik va kichik deraza (ko'chaga qaragan) — BIN
454. [Q] Ba'zi uylarda yangi plastik deraza va eski devor aralash (ta'mirlangan) — BIN
455. [Q] Uylar orasida "tor yo'lak" eshiklari (tupikka kirish) — BIN
456. [Q] Guzar markazida eski chinor ostida choyxona — BIN (qisman)
457. [Q] Ko'chalarda uylar balandligi bir tekis emas — ko'chaning ritmi — BIN
458. [Q] Burchakdagi do'konlar katta oynali vitrina bilan — BIN
459. [Q] Vitrinalar ichida mahsulotlar (rasm emas, 3D yengil) — BIN
460. [Q] Kechasi vitrina chiroqlari ko'chaga nur tushiradi — BIN
461. [Q] Binolarga tomdan oqib tushgan qor (qishda) va muz so'rg'ichlari — BIN
462. [T] Tom va devor tutashgan joyda yorug'lik o'tadigan tirqish — BIN
463. [T] Ba'zi ML konturli binolar juda baland (noto'g'ri qavat taxmini) — BIN
464. [T] Bino fasad teksturasi cho'zilib ketgan (stretched UV) uzun binolarda — BIN (qisman)
465. [T] Bino LOD o'tishida rang farqi (yaqin va uzoq rangi har xil) — BIN

## F. Landmarklar va tarixiy joylar (466-567, navbat 2)

466. [Z] Hazrati Imom majmuasi: Hazrati Imom masjidi, Baroqxon madrasasi, Muyi Muborak, Qaffol Shoshiy maqbarasi, Tillashayx masjidi — har biri alohida real 3D — BIN (bajarildi)
467. [Q] Hazrati Imom maydoni: tosh yo'laklar, favvoralar, daraxtlar, skameykalar, kaptarlar — BIN
468. [Q] Hazrati Imom minoralari kechasi yoritilgan — BIN
469. [Q] Juma kuni Hazrati Imomda ko'p odam, namozdan keyin chiqish oqimi (34-band) — BIN
470. [Z] Ko'kaldosh madrasasi: tashqi peshtoq naqshlari, hovli (ichiga kirish mumkin) — BIN (qisman)
471. [Z] Juma masjidi (Xo'ja Ahror Vali) — Chorsu yonida real 3D — BIN (bajarildi)
472. [Z] Chorsu bozori gumbazi: tashqi ko'k gumbaz, atrofdagi ochiq rastalar va pavilonlar — BIN (qisman)
473. [Q] Chorsu bozorining tashqi qismi: meva, sabzavot, ziravor (56-band), gilam, idish-tovoq rastalari — BIN
474. [Z] Shayxontohur maqbarasi (Shayx Xovendi Tohur) — hovli va qabrlar, chinor — BIN (qisman)
475. [Z] Yunusxon maqbarasi — peshtoq, sirkor plitalar — BIN (bajarildi)
476. [Z] Qaldirg'ochbiy maqbarasi — piramida shaklidagi gumbaz — BIN (bajarildi)
477. [Z] Taxtapul darvozasi — haqiqiy o'lcham va rang — BIN (bajarildi)
478. [Q] Har landmark oldida kichik ma'lumot lavhasi (o'zbekcha, tarix 2-3 gap) — BIN
479. [Q] Landmarkga birinchi kelganda "postcard" kamera ko'rinishi va nomi — BIN
480. [Q] Landmarklar atrofidagi turistlar (fotosurat tushayotgan, gid bilan guruh) — BIN
481. [Q] Turistik avtobuslar landmark yonida to'xtaydi — BIN
482. [Q] Esdalik sovg'a do'konchalari (Hazrati Imom, Chorsu yonida) — BIN
483. [Q] Landmarklar kechasi: maxsus yoritish, sokin musiqa yo'q (azon vaqtida azon) — BIN
484. [Q] Azon ovozi masjidlardan namoz vaqtlarida (5 marta), uzoqdan eshitiladi — BIN
485. [Q] Landmark ichki hovlilari: Ko'kaldosh hovlisi, Baroqxon hovlisi — ichkariga kirish va aylanish — BIN
486. [Q] Muyi Muborak kutubxonasi ichi (Usmon Qur'oni ko'rgazmasi) — sokin ichki joy, kirish odobi — BIN
487. [Q] Masjidga kirishda poyabzal yechish odobi (animatsiya bilan) — BIN
488. [Q] Landmark yonida mashinani to'xtatib bo'lmaydigan zona (belgilar, YPX) — BIN
489. [T] Landmarklar atrofidagi 60 m zonada devor/panjara chiqib qolishi (landmark wall skip) — BIN
490. [T] Mausoleum maysazorlaridagi past butalar yerda tekis yashil dog' bo'lib ko'rinishi — BIN
491. [T] Landmark modeli va OSM kontur orasida 1-3 m siljish — BIN
492. [Q] Landmarklar uchun LOD va uzoqdan siluet (Hazrati Imom minoralari uzoqdan ko'rinsin) — BIN
493. [Q] Shayxontohur bog'lari (OSM park) — skameyka, favvora, yo'laklar — BIN
494. [Q] Alisher Navoiy haykali yoki mahalliy haykallar (OSM monument bo'lsa) — BIN
495. [Q] Tarixiy qabristonlar (OSM) — devor bilan, ichkariga kirilmaydi, hurmat — BIN
496. [Q] Chorsu metro kirishlari (tashqi ko'rinish, gumbazli ayvon) — BIN
497. [Q] G'afur G'ulom metro kirishi — BIN
498. [Q] Tinchlik va Beruniy metro kirishlari (agar Shayxontohur chegarasida bo'lsa) — BIN
499. [K] Har landmarkni haqiqiy fotosuratlar bilan solishtirish (faqat referens) va 1-10 baho — BIN (qisman)
500. [Q] Landmarklar haqida telefondagi "Shahar qo'llanmasi" ilovasi (kashf qilish %) — BIN
501. [Q] Hazrati Imom majmuasining ichki hovlisida hujra eshiklari va ustaxonalar (hunarmandlar) — BIN
502. [Q] Baroqxon madrasasida hunarmand do'konlari (o'ymakor, kulol) — tashrif mumkin — BIN
503. [Q] Ko'kaldosh madrasasi oldida kaptarlar va bolalar — BIN
504. [Q] Chorsu gumbazi ichida ikki qavat rastalar (go'sht, sut mahsulotlari pastda) — BIN
505. [Q] Chorsu gumbazi tepasidan ko'rinish (balkon) — kamera nuqtasi — BIN
506. [Q] Juma masjidi hovlisida tahorat joyi va minbar — BIN
507. [Q] Landmarklar uchun kunduzgi va tungi rasm to'plami Firdavsga — BIN
508. [Z] Hazrati Imom masjidi: o'lcham va shakl referens bo'yicha aniq — BIN
509. [Z] Hazrati Imom masjidi: peshtoq, gumbaz va naqshlar yaqindan — BIN
510. [Z] Hazrati Imom masjidi: tungi yoritish — BIN
511. [Z] Hazrati Imom masjidi: atrofidagi maydon, yo'laklar va odamlar — BIN
512. [Z] Hazrati Imom masjidi: LOD va uzoqdan siluet — BIN
513. [Z] Baroqxon madrasasi: o'lcham va shakl referens bo'yicha aniq — BIN
514. [Z] Baroqxon madrasasi: peshtoq, gumbaz va naqshlar yaqindan — BIN
515. [Z] Baroqxon madrasasi: tungi yoritish — BIN
516. [Z] Baroqxon madrasasi: atrofidagi maydon, yo'laklar va odamlar — BIN
517. [Z] Baroqxon madrasasi: LOD va uzoqdan siluet — BIN
518. [Z] Muyi Muborak: o'lcham va shakl referens bo'yicha aniq — BIN
519. [Z] Muyi Muborak: peshtoq, gumbaz va naqshlar yaqindan — BIN
520. [Z] Muyi Muborak: tungi yoritish — BIN
521. [Z] Muyi Muborak: atrofidagi maydon, yo'laklar va odamlar — BIN
522. [Z] Muyi Muborak: LOD va uzoqdan siluet — BIN
523. [Z] Qaffol Shoshiy maqbarasi: o'lcham va shakl referens bo'yicha aniq — BIN
524. [Z] Qaffol Shoshiy maqbarasi: peshtoq, gumbaz va naqshlar yaqindan — BIN
525. [Z] Qaffol Shoshiy maqbarasi: tungi yoritish — BIN
526. [Z] Qaffol Shoshiy maqbarasi: atrofidagi maydon, yo'laklar va odamlar — BIN
527. [Z] Qaffol Shoshiy maqbarasi: LOD va uzoqdan siluet — BIN
528. [Z] Tillashayx masjidi: o'lcham va shakl referens bo'yicha aniq — BIN
529. [Z] Tillashayx masjidi: peshtoq, gumbaz va naqshlar yaqindan — BIN
530. [Z] Tillashayx masjidi: tungi yoritish — BIN
531. [Z] Tillashayx masjidi: atrofidagi maydon, yo'laklar va odamlar — BIN
532. [Z] Tillashayx masjidi: LOD va uzoqdan siluet — BIN
533. [Z] Ko'kaldosh madrasasi: o'lcham va shakl referens bo'yicha aniq — BIN
534. [Z] Ko'kaldosh madrasasi: peshtoq, gumbaz va naqshlar yaqindan — BIN
535. [Z] Ko'kaldosh madrasasi: tungi yoritish — BIN
536. [Z] Ko'kaldosh madrasasi: atrofidagi maydon, yo'laklar va odamlar — BIN
537. [Z] Ko'kaldosh madrasasi: LOD va uzoqdan siluet — BIN
538. [Z] Juma masjidi: o'lcham va shakl referens bo'yicha aniq — BIN (qisman)
539. [Z] Juma masjidi: peshtoq, gumbaz va naqshlar yaqindan — BIN (qisman)
540. [Z] Juma masjidi: tungi yoritish — BIN
541. [Z] Juma masjidi: atrofidagi maydon, yo'laklar va odamlar — BIN
542. [Z] Juma masjidi: LOD va uzoqdan siluet — BIN
543. [Z] Chorsu gumbazi: o'lcham va shakl referens bo'yicha aniq — BIN
544. [Z] Chorsu gumbazi: peshtoq, gumbaz va naqshlar yaqindan — BIN
545. [Z] Chorsu gumbazi: tungi yoritish — BIN
546. [Z] Chorsu gumbazi: atrofidagi maydon, yo'laklar va odamlar — BIN
547. [Z] Chorsu gumbazi: LOD va uzoqdan siluet — BIN
548. [Z] Shayxontohur maqbarasi: o'lcham va shakl referens bo'yicha aniq — BIN
549. [Z] Shayxontohur maqbarasi: peshtoq, gumbaz va naqshlar yaqindan — BIN
550. [Z] Shayxontohur maqbarasi: tungi yoritish — BIN
551. [Z] Shayxontohur maqbarasi: atrofidagi maydon, yo'laklar va odamlar — BIN
552. [Z] Shayxontohur maqbarasi: LOD va uzoqdan siluet — BIN
553. [Z] Yunusxon maqbarasi: o'lcham va shakl referens bo'yicha aniq — BIN
554. [Z] Yunusxon maqbarasi: peshtoq, gumbaz va naqshlar yaqindan — BIN
555. [Z] Yunusxon maqbarasi: tungi yoritish — BIN
556. [Z] Yunusxon maqbarasi: atrofidagi maydon, yo'laklar va odamlar — BIN
557. [Z] Yunusxon maqbarasi: LOD va uzoqdan siluet — BIN
558. [Z] Qaldirg'ochbiy maqbarasi: o'lcham va shakl referens bo'yicha aniq — BIN
559. [Z] Qaldirg'ochbiy maqbarasi: peshtoq, gumbaz va naqshlar yaqindan — BIN
560. [Z] Qaldirg'ochbiy maqbarasi: tungi yoritish — BIN
561. [Z] Qaldirg'ochbiy maqbarasi: atrofidagi maydon, yo'laklar va odamlar — BIN
562. [Z] Qaldirg'ochbiy maqbarasi: LOD va uzoqdan siluet — BIN
563. [Z] Taxtapul darvozasi: o'lcham va shakl referens bo'yicha aniq — BIN
564. [Z] Taxtapul darvozasi: peshtoq, gumbaz va naqshlar yaqindan — BIN
565. [Z] Taxtapul darvozasi: tungi yoritish — BIN
566. [Z] Taxtapul darvozasi: atrofidagi maydon, yo'laklar va odamlar — BIN
567. [Z] Taxtapul darvozasi: LOD va uzoqdan siluet — BIN

## G. Yer, relyef, daraxtlar, suv (568-612, navbat 2)

568. [Q] Relyef: DEM asosida yer balandligi (Chorsu past, Taxtapul baland), yo'llar unga moslashadi — XAR (bajarildi)
569. [T] Yer shaderida to'q sariq qum/xira dog' shikoyati (ground orange sand/blur) — XAR (bajarildi)
570. [Z] Yer turlari: maysa, quruq o't, tuproq, shag'al, beton — OSM landuse bo'yicha aniq — XAR (bajarildi)
571. [Q] Maysazorlarda o't tuplari (MultiMesh), yaqinda 3D, uzoqda tekstura — XAR (bajarildi)
572. [Q] Hovli va bog'larda gullar (atirgul, rayhon) mavsum bo'yicha — XAR
573. [Q] OSM daraxt tugunlari (1 696 ta) — aynan o'sha joylarga daraxt — XAR
574. [Q] Ko'cha bo'ylab daraxt qatorlari (chinor, tut, terak) — OSM tree_row bo'yicha — XAR
575. [Q] Chinor tanalari oqlangan (24-band bor) — barcha ko'chalarga — XAR
576. [Q] Tut daraxtlari yozda pishgan tut yerga to'kilgan, qora dog'lar — XAR
577. [Q] O'rik, olma, gilos daraxtlari hovlilarda, bahorda gullaydi — XAR
578. [Q] Tok ishkomlari (so'ri ustida), kuzda sarg'ayadi — XAR
579. [Q] Archa va qarag'aylar (bog'larda, ma'muriy binolar oldida) — XAR
580. [Q] Daraxt LOD lari: uzoqdan 24 uchburchakli karta o'rniga yaxshiroq impostor — XAR
581. [T] Daraxt shoxlari binolar ichiga kirib ketishi — XAR
582. [T] Daraxt tanasi yo'l ichida turgan joylar — XAR
583. [Q] Bo'zsuv kanali: suv oqimi, qirg'oq, ko'priklar, panjara, baliq tutayotgan odamlar — XAR (qisman)
584. [Q] Anhor kanali (Shayxontohur chegarasida bo'lsa) — keng suv, toshli qirg'oq — XAR (qisman)
585. [Q] OSM canal (32 ta) — kichik kanallar va ariqlar to'liq — XAR (qisman)
586. [Q] Suv aksi (SSR) va to'lqin shaderi, sifatga qarab — XAR (qisman)
587. [Q] Kanal bo'yidagi tol daraxtlari, suvga egilgan — XAR
588. [Q] Kanalga axlat tashlash taqiqlangan belgisi — XAR
589. [Q] Favvoralar suvi zarrachalari va ovozi, yozda bolalar o'ynaydi — XAR
590. [Q] Hovuz (bog'larda) — o'rdaklar — XAR
591. [Q] Yomg'irdan keyin ko'lmaklar aksi (46-band) va asta qurishi — XAR (qisman)
592. [Q] Qishda kanal chetlarida yupqa muz — XAR
593. [Q] Bog'larda yo'laklar: shag'al, asfalt, tosh plitka — XAR
594. [Q] Bog'larda skameykalar, axlat qutilari, chiroqlar (bir uslubda) — XAR
595. [Q] Bolalar o'yin maydonchalari: arg'imchoq, sirpanchiq, qum — bolalar o'ynaydi — XAR
596. [Q] Sport maydonchalari: futbol darvozasi, basketbol halqasi, turnik — XAR
597. [Q] Hovlilarda turnik va gilam qoqadigan temir ramka — XAR
598. [Q] Bo'sh yerlarda (pustir) yovvoyi o't, tikanak, eski g'isht — XAR (qisman)
599. [Q] Shamolda o'tlar va daraxtlar tebranishi kuchi ob-havoga bog'liq — XAR (qisman)
600. [Q] Yozda yerda quruq barglar va chang, kuzda ko'p barg (47-band) — XAR
601. [Q] Supuruvchilar barglarni uyib, yoqmaydi — qopga soladi — XAR
602. [Q] Daraxtlar ostida soya va AO dog'lari (bor) — qor bilan ham — XAR (qisman)
603. [Q] Gazon sug'orish shlanglari (bog'larda) ertalab — XAR
604. [K] Daraxt zichligini haqiqiy ko'chalar bilan solishtirish (Navoiy ko'chasi, Sag'bon) — XAR
605. [Q] Relyef bilan birga zinapoyalar (baland-past ko'chalar orasida) — XAR
606. [Q] Relyef bilan suv oqimi yo'nalishi (ariqlar pastga oqadi) — XAR
607. [Q] Daraxt turlarini Shayxontohur ko'chalariga mos tanlash (chinor ko'p, terak kam) — XAR
608. [Q] Kuzda chinor barglari sariq-jigarrang, ko'chalar oltin rangda — XAR
609. [Q] Qishda daraxtlar yalang'och, shoxlarda qor — XAR
610. [Q] Bahorda o'rik va gilos gullari, gulbarglar uchadi — XAR
611. [Q] Daraxtlarga qushlar qo'nadi va uchadi — XAR
612. [Q] Ko'cha daraxtlari tagida yer yoriqlari va ildizlar — XAR

## H. Ko'cha detallari va mebel (613-664, navbat 2)

613. [Q] Avtobus bekatlari, panjara, ustunlar bir o'z uslubida (map todo) — XAR
614. [Q] Skameykalar 3 tur (eski yog'och, temir, yangi beton) ko'cha turiga qarab — XAR
615. [Q] Axlat qutilari va konteynerlar (yashil katta konteyner hovlilarda) — XAR
616. [Q] Axlat mashinasi ertalab konteynerlarni bo'shatadi — XAR
617. [Q] Ko'cha chiroqlari: eski (kobra boshli) va yangi LED — ko'cha turiga qarab — XAR
618. [Q] Elektr ustunlari va simlar, ustunlarda e'lonlar (ish, kvartira, repetitor) — XAR
619. [Q] Telefon avtomatlari qoldiqlari (eski, ishlamaydi) — juda kam — XAR
620. [Q] Bankomatlar ko'chada (bank va do'kon yonida), ishlaydi — XAR
621. [Q] To'lov terminallari (paynet uslubidagi o'z nomimiz) do'konlarda — XAR
622. [Q] Gazeta kiosklari, gul kiosklari (bor) — Shayxontohurga joylashtirish — XAR (qisman)
623. [Q] Somsa va non sotiladigan kichik do'konchalar — XAR
624. [Q] Muzqaymoq aravachalari (yozda) — XAR
625. [Q] Makkajo'xori va kartoshka sotuvchilar (kuzda) — XAR
626. [Q] Shashlik mangali ko'cha bo'yida, tutun va hid (zarracha) — XAR
627. [Q] Choyxona oldidagi samovar va tandir — XAR
628. [Q] Sabzavot sotayotgan bobolar yo'l chetida (mavsumiy) — XAR
629. [Q] Gilam yoyib sotish (Chorsu yonida) — XAR
630. [Q] Kvas va limonad bochkalari (yozda) — XAR
631. [Q] Suv sotuvchi apparatlar (o'z nomi) — XAR
632. [Q] Velosiped va samokat ijarasi joylari (yangi ko'chalarda) — XAR
633. [Q] Ko'chadagi reklama shitlari (o'z brendlarimiz: "Neksus Motors", "Aloqa+", "Tandir Taom") — XAR
634. [Q] Bannerlar: "Navro'z muborak", "Mustaqillik kuni" — bayramda — XAR
635. [Q] Mahalla e'lonlar taxtasi (podyezd oldida, 11-band bor) — qiziq matnlar — XAR
636. [Q] Ko'cha bo'ylab past temir panjaralar (gazon atrofida) — XAR
637. [Q] Gul tuvaklar va beton to'siqlar (piyoda zonalarda) — XAR
638. [Q] Avtoturargoh to'siqlari va qorovul budkasi — XAR
639. [Q] Shlagbaum (hovli kirishlarida, yangi uylarda) — XAR
640. [Q] Domofon va pochta qutilari podyezdlarda — XAR
641. [Q] Velosiped qo'yish joylari — XAR
642. [Q] Ko'cha soati (Chorsu yonida katta soat) — XAR
643. [Q] Bayroq ustunlari ma'muriy binolar oldida — XAR
644. [Q] Yong'in gidrantlari (qizil) ko'cha bo'yida — XAR
645. [Q] Yer osti o'tish joyi tepasidagi panjara va soyabon — XAR
646. [Q] Qurilish to'siqlari (ko'k profnastil) qurilish maydonlarida — XAR
647. [Q] Ko'chada tashlab ketilgan eski mashina (kam, mahallada) — XAR
648. [Q] Arava va tachkalar (Chorsu atrofida, "Pasta, pasta!" — 58-band) — XAR
649. [Q] Sotuvchilarning soyabonlari va brezent chodirlari — XAR
650. [Q] Yozda ko'cha bo'ylab suv sepuvchi mashina — XAR
651. [Q] Ko'chadagi suv kranlari (eski temir kolonka) — XAR
652. [Q] Mushuklar uchun ovqat qo'yilgan idishlar (podyezd oldida) — XAR
653. [T] Ko'cha mebeli havoda turishi yoki yerga botishi (relyefdan keyin qayta tekshirish) — XAR
654. [T] Skameyka va axlat qutisi yo'l ustida turgan joylar — XAR
655. [K] Har ko'cha mebeli turiga kolliziya va mashina urilganda reaksiya — XAR
656. [Q] Mashina urilsa yiqiladigan yengil narsalar (konus, axlat qutisi, tuvak) — XAR
657. [Q] Har kuni tasodifiy o'zgaradigan mayda narsalar (qutilar, velosiped joyi) — XAR
658. [Q] Yo'l bo'yida "Sotiladi" yozuvli mashinalar (telefon raqami o'ylab topilgan) — XAR
659. [Q] Darvozalarda "Sotiladi" va "Ijaraga beriladi" yozuvlari — XAR
660. [Q] Devorlarda qo'lda yozilgan "Mashina qo'ymang!" yozuvlari — XAR
661. [Q] Ko'chada qo'yilgan bloklar va shinalar (joy band qilish uchun — Toshkentga xos) — XAR
662. [Q] Mahallada eshik oldidagi skameyka va keksalar uchun stul — XAR
663. [T] Kiosklar trotuar o'rtasini to'sib qo'yishi (piyodalar o'tolmaydi) — XAR
664. [T] Ko'cha chiroqlari kunduzi yoniq qolishi — XAR

## I. Yorug'lik, osmon, ob-havo, rang (665-742, navbat 2)

665. [Q] Toshkent uchun quyosh yo'li (kenglik 41.3°) va fasl bo'yicha kun uzunligi — XAR
666. [Q] Rang gradatsiyasi (LUT): har ob-havo uchun alohida — issiq yoz, kuz, qish, yomg'ir — XAR
667. [Q] Tonemapper AgX/Filmic tanlash va ekspozitsiya avtomatikasi, kunduz yorug'i kuydirmasin — XAR
668. [Q] Osmon: bulut qatlamlari, quyosh botishi ranglari, tungi yulduzlar (shahar nuri bilan xira) — XAR
669. [Q] Yozda issiqdan havo titrashi (45-band, roadmap 355) asfalt ustida — XAR
670. [Q] Tong: bo'sh tumanli ko'chalar, faqat non ko'targan odamlar (49-band) — XAR
671. [Q] Yomg'ir: tomchilar, ho'l asfalt aksi (roadmap 113), soyabonli odamlar, ariqlar to'ladi — XAR
672. [Q] Qor: tomlarda qor, yo'lda qor izi, qor ustida qadam ovozi (43, 48-band) — XAR
673. [Q] Tuman: ertalab kuzda, uzoq binolar xira — XAR
674. [Q] Chang bo'roni (bahorda kam) — sariq osmon — XAR
675. [Q] Shamol: axlat, barglar, bayroqlar harakati (roadmap 354) — XAR
676. [Q] Momaqaldiroq va chaqmoq (bahorda), chaqmoqda soyalar — XAR
677. [Q] Kamera linzasida yomg'ir tomchilari (mashinadan qaraganda oynada) — XAR
678. [Q] Mashina oynasida yomg'ir va dvornik (salon ko'rinishida) — XAR
679. [Q] Fara nuri tuman va changda ko'rinadi (volumetric, roadmap 115) — XAR
680. [Q] Tutun va bug': tandirdan, samovardan, kanalizatsiya lyukidan qishda — XAR
681. [Q] Tunda shahar nuri osmonda (sarg'ish halqa) — XAR
682. [Q] Oy fazalari va oy nuri — XAR
683. [Q] Ob-havo prognozi telefonda haqiqiy o'yin ob-havosiga mos — XAR
684. [Q] Fasl almashishi: bahor, yoz, kuz, qish — daraxt rangi, odamlar kiyimi — XAR
685. [T] Kunduzi soyalarning juda qora bo'lishi (ambient yetishmasligi) — XAR
686. [T] Ichki joydan chiqqanda ekspozitsiya keskin sakrashi — silliq moslashish — XAR
687. [T] Tunda ba'zi binolar umuman qorong'i (deraza chirog'i yo'q) — tekshirish — XAR
688. [Q] Har tuman/joy uchun o'z kayfiyat sozlamasi (Chorsu issiq rang, Hazrati Imom sovuqroq oq) — XAR
689. [Q] "Oltin soat" kamera ko'rinishlari menyu foni uchun — XAR
690. [K] Kun bo'yi har 2 soatda bir xil nuqtadan rasm: rang va yorug'lik baholash — XAR
691. [Q] Sifat darajasi bo'yicha volumetric tuman yoqish/o'chirish — XAR
692. [Q] Bloom chegarasi: oq devorlar porlamasin — XAR
693. [Q] Ho'l yuzalarda yaltirash (yomg'irdan keyin 30 daqiqa) — XAR
694. [Q] Qishda qisqa kun, yozda uzun kun — XAR
695. [Q] Kamera tuyg'usi: yengil vinyetka, plyonka donasi (sozlamada o'chiriladi) — XAR
696. [Q] Tuman/joy ochilish "postcard" ko'rinishlari (style 1-80 dan) — XAR
697. [Q] Har ob-havo uchun alohida ovoz va rang kombinatsiyasi sinovi — XAR
698. [K] Yomg'ir: yo'llar va yuzalar ko'rinishi — XAR
699. [K] Yomg'ir: odamlar kiyimi va xatti-harakati — XAR
700. [K] Yomg'ir: ovoz foni — XAR
701. [K] Yomg'ir: mashina tutishi va AI haydashi — XAR
702. [K] Yomg'ir: kadr vaqti — XAR
703. [K] Qor: yo'llar va yuzalar ko'rinishi — XAR
704. [K] Qor: odamlar kiyimi va xatti-harakati — XAR
705. [K] Qor: ovoz foni — XAR
706. [K] Qor: mashina tutishi va AI haydashi — XAR
707. [K] Qor: kadr vaqti — XAR
708. [K] Tuman: yo'llar va yuzalar ko'rinishi — XAR
709. [K] Tuman: odamlar kiyimi va xatti-harakati — XAR
710. [K] Tuman: ovoz foni — XAR
711. [K] Tuman: mashina tutishi va AI haydashi — XAR
712. [K] Tuman: kadr vaqti — XAR
713. [K] Jazirama issiq: yo'llar va yuzalar ko'rinishi — XAR
714. [K] Jazirama issiq: odamlar kiyimi va xatti-harakati — XAR
715. [K] Jazirama issiq: ovoz foni — XAR
716. [K] Jazirama issiq: mashina tutishi va AI haydashi — XAR
717. [K] Jazirama issiq: kadr vaqti — XAR
718. [K] Kuchli shamol: yo'llar va yuzalar ko'rinishi — XAR
719. [K] Kuchli shamol: odamlar kiyimi va xatti-harakati — XAR
720. [K] Kuchli shamol: ovoz foni — XAR
721. [K] Kuchli shamol: mashina tutishi va AI haydashi — XAR
722. [K] Kuchli shamol: kadr vaqti — XAR
723. [K] Tong 06:00: Chorsu atrofi rasm va rang tuzatish — XAR
724. [K] Tong 06:00: Hazrati Imom maydoni rasm va rang tuzatish — XAR
725. [K] Tong 06:00: Navoiy ko'chasi rasm va rang tuzatish — XAR
726. [K] Tong 06:00: Mahalla ko'chasi rasm va rang tuzatish — XAR
727. [K] Tong 06:00: Taxtapul rasm va rang tuzatish — XAR
728. [K] Tush 13:00: Chorsu atrofi rasm va rang tuzatish — XAR
729. [K] Tush 13:00: Hazrati Imom maydoni rasm va rang tuzatish — XAR
730. [K] Tush 13:00: Navoiy ko'chasi rasm va rang tuzatish — XAR
731. [K] Tush 13:00: Mahalla ko'chasi rasm va rang tuzatish — XAR
732. [K] Tush 13:00: Taxtapul rasm va rang tuzatish — XAR
733. [K] Kechki 19:00: Chorsu atrofi rasm va rang tuzatish — XAR
734. [K] Kechki 19:00: Hazrati Imom maydoni rasm va rang tuzatish — XAR
735. [K] Kechki 19:00: Navoiy ko'chasi rasm va rang tuzatish — XAR
736. [K] Kechki 19:00: Mahalla ko'chasi rasm va rang tuzatish — XAR
737. [K] Kechki 19:00: Taxtapul rasm va rang tuzatish — XAR
738. [K] Tun 23:00: Chorsu atrofi rasm va rang tuzatish — XAR
739. [K] Tun 23:00: Hazrati Imom maydoni rasm va rang tuzatish — XAR
740. [K] Tun 23:00: Navoiy ko'chasi rasm va rang tuzatish — XAR
741. [K] Tun 23:00: Mahalla ko'chasi rasm va rang tuzatish — XAR
742. [K] Tun 23:00: Taxtapul rasm va rang tuzatish — XAR

## J. Trafik AI (743-789, navbat 2)

743. [Q] Trafik zichligi soatga qarab (tong va kechki tirbandlik, tunda bo'sh) — XAR
744. [Q] AI haydovchilar xarakteri: shoshqaloq, ehtiyotkor, taksichi, keksa — XAR
745. [Q] AI yo'l chizig'ida yurishi, yo'lak almashtirishda signal berish — XAR
746. [Q] AI qizil chiroqda to'xtashi va yashil bo'lganda biroz kechikib jo'nashi — XAR
747. [Q] AI tezlik cheklovini va radarlarni hisobga olishi (radar 12 bor) — Shayxontohurda tekshirish — XAR
748. [Q] AI piyoda zebrada bo'lsa to'xtashi — XAR
749. [Q] AI tor mahalla ko'chalarida sekin yurishi, qarama-qarshi mashinaga yo'l berishi — XAR
750. [Q] AI signal chalishi (tirbandlikda, kimdir to'sib qo'yganda) — XAR
751. [Q] AI to'satdan to'xtagan mashinani aylanib o'tishi — XAR
752. [Q] AI avtobus bekatida avtobusni aylanib o'tishi — XAR
753. [Q] Taksilar yo'l chetida to'xtab yo'lovchi olishi — XAR
754. [Q] Marshrutka (Damoq) istalgan joyda to'xtashi (50-band) — XAR
755. [Q] Yuk mashinalari faqat tunda markazga kiradi — XAR
756. [Q] Tez yordam, o't o'chirish, militsiya mashinalari sirena bilan, AI yo'l beradi — XAR
757. [Q] To'y korteji: bezatilgan mashinalar, signal, sekin yurish (dam olish kunlari) — XAR
758. [Q] Avariyalar: AI mashinalar kamdan-kam to'qnashadi, YPX keladi, tirbandlik — XAR
759. [Q] AI mashinalar turli rangda va turli modelda (ready-made modellar kelgach) — XAR
760. [Q] AI mashinalar eskirgan/toza/chang — har xil holatda — XAR
761. [Q] Parkovka: AI mashinalar ko'cha chetiga to'xtab, odam tushib ketadi — XAR
762. [Q] Hovlilardan mashina chiqishi va kirishi — XAR
763. [Q] Trafik faqat Shayxontohur grafida (play_rect) — chegaradan tashqariga chiqmaydi, qaytib keladi — XAR (bajarildi)
764. [T] AI mashinalar bir-biriga kirib qolishi chorrahada — XAR
765. [T] AI mashinalar burilishda trotuarga chiqishi — XAR
766. [T] AI mashinalar to'xtab qolib, qayta jo'namasligi (deadlock) — XAR
767. [T] AI mashinalar havoda paydo bo'lishi (spawn) o'yinchi ko'z oldida — XAR
768. [Q] Spawn faqat ko'rinmaydigan joyda, 80 m dan uzoqda — XAR
769. [Q] Velosipedchilar va samokatchilar yo'l chetida — XAR (qisman)
770. [Q] Kuryerlar mopedda shoshib (40-band) — XAR
771. [Q] Eshak arava (eski shaharda, juda kam) — XAR
772. [Q] AI o'yinchi mashinasiga urilsa to'xtab, haydovchi tushib janjal qiladi — XAR
773. [Q] AI o'yinchi qizilda o'tsa signal chaladi — XAR
774. [Q] Tirbandlikda AI haydovchilar oynani ochib gaplashadi (ovoz) — XAR
775. [Q] Trafik AI ning tezlik byudjeti: 60 mashina yaqinda, uzoqdagilar soddalashtirilgan — XAR
776. [K] Trafik 30 daqiqa ishlab, tiqilib qolgan chorraha bormi — avtomatik test — XAR
777. [Q] Navigatorda tirbandlik ranglari (roadmap 352) trafik zichligidan — XAR
778. [Q] AI mashinalar faralari tunda, tumanda, yomg'irda yonadi — XAR
779. [Q] AI mashinalar dvornik ishlatadi yomg'irda — XAR
780. [Q] Mashinalar ustida yuk (tomda shkaf, gilam) — kamdan-kam — XAR
781. [Q] Ba'zi AI mashinalarda musiqa baland (oynasi ochiq) — XAR
782. [Q] Trafik mashinalarida haydovchi va yo'lovchi modellari (bo'sh mashina yurmasin) — XAR
783. [Q] Trafik AI uchun mashina turlari ulushi: Neksus 25%, Damoq 15%, Matis 15%, Uchqun 15%, boshqalar — XAR
784. [Q] AI mashinalarni o'yinchi kuzatsa bir xil manzilga tinimsiz yurmasin — tasodifiy maqsadlar — XAR
785. [Q] Avtobus va marshrutka bekatlarida trafik ularni kutadi yoki aylanib o'tadi — XAR
786. [Q] Tor ko'chada qarama-qarshi kelgan ikki mashina: biri orqaga yuradi — XAR
787. [T] AI mashinalar o'yinchi mashinasini ko'rmay orqadan urishi — XAR
788. [T] Trafik mashinalari tunda chiroqsiz yurishi — XAR
789. [T] Ba'zi AI mashinalar yo'ldan chiqib hovliga kirib qolishi — XAR

## K. Piyodalar va olomon (790-877, navbat 2)

790. [Q] Olomon zichligi va xilma-xilligi osm_peds da (todo qismi) — XAR (qisman)
791. [Q] Vaqtga qarab hayot: ertalab ishga, maktabga (37-band), tushlikda ovqatga, kechqurun oilalar — XAR
792. [Q] Talabalar universitetlar yonida, keksalar skameykalarda, bolalar o'yin maydonchasida — XAR
793. [Q] Ertalab darvoza oldini supurayotgan ayollar (36-band) — XAR
794. [Q] Do'kon oldida taburetkada suhbatlashayotgan erkaklar (38-band) — XAR
795. [Q] To'y kuni ko'chada stollar, karnay-surnay (39-band) — XAR
796. [Q] Shaxmat va nard o'ynayotgan keksalar (choyxona, bog') — XAR
797. [Q] Juma namoziga ketayotgan erkaklar oqimi — XAR
798. [Q] Bozorga sumka bilan ketayotgan ayollar, qaytayotganlar to'la sumka bilan — XAR
799. [Q] Telefonda gaplashib yurgan odamlar — XAR
800. [Q] Juft bo'lib, guruh bo'lib yurgan odamlar (roadmap 122) — XAR
801. [Q] Bolasini qo'lidan yetaklagan ota-onalar, kolyaskalar — XAR
802. [Q] Velosipedda non tashiyotgan bolalar — XAR
803. [Q] Piyodalar yomg'irda soyabon ochadi, tezroq yuradi, ayvon ostida kutadi — XAR
804. [Q] Issiqda soya tomonda yuradi — XAR
805. [Q] Piyodalar o'yinchi bilan to'qnashganda reaksiya (turtsa janjal bor) — yo'l berish, kechirim — XAR
806. [Q] Piyodalar mashina yaqin kelsa sakrab qochadi — XAR
807. [Q] Piyodalar avariya yoki janjal atrofida to'planadi, telefonda suratga oladi — XAR
808. [Q] Piyodalar avtobus bekatida kutadi va avtobusga chiqadi (avtobus bosqichi bilan) — XAR
809. [Q] Piyodalar do'kon, choyxona, masjidga kirib-chiqadi (eshik animatsiyasi) — XAR
810. [Q] Navbatda turish (non do'koni, somsa — 59-band) — XAR
811. [Q] Ko'cha sotuvchilari qichqiradi (57-band) — XAR
812. [Q] Tilanchilar yo'q (realistik, lekin hurmatli) — o'rniga mahalla yordami voqealari — XAR
813. [Q] Ko'chada it bilan sayr qilayotganlar — XAR
814. [Q] Ko'cha mushuklari va itlar (bor) — Shayxontohurga joylashtirish — XAR (qisman)
815. [Q] Kaptarlar (78-band bor) — Hazrati Imom maydonida ko'p, don sepayotgan odam — XAR
816. [Q] Chumchuqlar va qarg'alar — XAR
817. [T] Piyodalar devor ichidan o'tishi — XAR
818. [T] Piyodalar yo'l o'rtasida to'xtab qolishi — XAR
819. [T] Piyodalar bir joyda aylanib qolishi (navigatsiya xatosi) — XAR
820. [T] Piyodalar oyog'i yerga sirpanishi (foot sliding) — animatsiya tezligi bilan bog'lash — XAR
821. [Q] Olomon LOD: uzoqda oddiy karta odamlar, yaqinda to'liq — XAR
822. [Q] Shayxontohurda bir vaqtda 150-250 piyoda (tezlik byudjeti ichida) — XAR
823. [K] Chorsu bozori ichida 100 odam bilan kadr vaqti testi — XAR
824. [Q] Piyodalar gaplari (barks): o'zbekcha va ruscha, vaziyatga mos — XAR
825. [Q] Piyodalar o'yinchini tanisa salom beradi (mahalla obro'si yuqori bo'lsa) — XAR
826. [Q] Ba'zi piyodalar o'yinchidan yo'l so'raydi (kichik voqea) — XAR
827. [Q] Talaba: kun tartibi (soatlar bo'yicha joylar) — XAR
828. [Q] Talaba: kiyimi va ko'rinishi — XAR
829. [Q] Talaba: o'ziga xos gaplari (o'zbek/rus) — XAR
830. [Q] Talaba: o'yinchiga reaksiyasi — XAR
831. [Q] Zavod ishchisi: kun tartibi (soatlar bo'yicha joylar) — XAR
832. [Q] Zavod ishchisi: kiyimi va ko'rinishi — XAR
833. [Q] Zavod ishchisi: o'ziga xos gaplari (o'zbek/rus) — XAR
834. [Q] Zavod ishchisi: o'yinchiga reaksiyasi — XAR
835. [Q] Bozor sotuvchisi: kun tartibi (soatlar bo'yicha joylar) — XAR
836. [Q] Bozor sotuvchisi: kiyimi va ko'rinishi — XAR
837. [Q] Bozor sotuvchisi: o'ziga xos gaplari (o'zbek/rus) — XAR
838. [Q] Bozor sotuvchisi: o'yinchiga reaksiyasi — XAR
839. [Q] Keksa ota: kun tartibi (soatlar bo'yicha joylar) — XAR
840. [Q] Keksa ota: kiyimi va ko'rinishi — XAR
841. [Q] Keksa ota: o'ziga xos gaplari (o'zbek/rus) — XAR
842. [Q] Keksa ota: o'yinchiga reaksiyasi — XAR
843. [Q] Keksa ona: kun tartibi (soatlar bo'yicha joylar) — XAR
844. [Q] Keksa ona: kiyimi va ko'rinishi — XAR
845. [Q] Keksa ona: o'ziga xos gaplari (o'zbek/rus) — XAR
846. [Q] Keksa ona: o'yinchiga reaksiyasi — XAR
847. [Q] Yosh ona: kun tartibi (soatlar bo'yicha joylar) — XAR
848. [Q] Yosh ona: kiyimi va ko'rinishi — XAR
849. [Q] Yosh ona: o'ziga xos gaplari (o'zbek/rus) — XAR
850. [Q] Yosh ona: o'yinchiga reaksiyasi — XAR
851. [Q] Maktab bolasi: kun tartibi (soatlar bo'yicha joylar) — XAR
852. [Q] Maktab bolasi: kiyimi va ko'rinishi — XAR
853. [Q] Maktab bolasi: o'ziga xos gaplari (o'zbek/rus) — XAR
854. [Q] Maktab bolasi: o'yinchiga reaksiyasi — XAR
855. [Q] Taksichi: kun tartibi (soatlar bo'yicha joylar) — XAR
856. [Q] Taksichi: kiyimi va ko'rinishi — XAR
857. [Q] Taksichi: o'ziga xos gaplari (o'zbek/rus) — XAR
858. [Q] Taksichi: o'yinchiga reaksiyasi — XAR
859. [Q] Supuruvchi: kun tartibi (soatlar bo'yicha joylar) — XAR
860. [Q] Supuruvchi: kiyimi va ko'rinishi — XAR
861. [Q] Supuruvchi: o'ziga xos gaplari (o'zbek/rus) — XAR
862. [Q] Supuruvchi: o'yinchiga reaksiyasi — XAR
863. [Q] Imom: kun tartibi (soatlar bo'yicha joylar) — XAR
864. [Q] Imom: kiyimi va ko'rinishi — XAR
865. [Q] Imom: o'ziga xos gaplari (o'zbek/rus) — XAR
866. [Q] Imom: o'yinchiga reaksiyasi — XAR
867. [Q] Quruvchi: kun tartibi (soatlar bo'yicha joylar) — XAR
868. [Q] Quruvchi: kiyimi va ko'rinishi — XAR
869. [Q] Quruvchi: o'ziga xos gaplari (o'zbek/rus) — XAR
870. [Q] Quruvchi: o'yinchiga reaksiyasi — XAR
871. [Q] Ofis xodimi: kun tartibi (soatlar bo'yicha joylar) — XAR
872. [Q] Ofis xodimi: kiyimi va ko'rinishi — XAR
873. [Q] Ofis xodimi: o'ziga xos gaplari (o'zbek/rus) — XAR
874. [Q] Ofis xodimi: o'yinchiga reaksiyasi — XAR
875. [T] Piyodalar ichki joy eshigiga kirib g'oyib bo'lishi (eshik yopiq bo'lsa ham) — XAR
876. [T] Piyodalar tunda ham kunduzgi kabi ko'p — XAR
877. [T] Piyodalarning qadam ovozi uzoqdan ham baland — XAR

## L. Avtobuslar (2-navbat: tumandan keyin) (878-919, navbat 3)

878. [Q] Shayxontohurdan o'tadigan haqiqiy avtobus yo'nalishlari (OSM route=bus) ro'yxati va o'yinga yuklash — XAR (bajarildi)
879. [Q] Avtobus modeli: o'z dizaynimiz (katta shahar avtobusi), brendsiz, ichi modellashtirilgan — XAR (bajarildi)
880. [Q] Avtobus ichi: o'rindiqlar, tutqichlar, validator, haydovchi kabinasi, eshiklar — XAR (bajarildi)
881. [Q] Avtobus eshiklari ochilib-yopilishi animatsiyasi va ovozi — XAR (qisman)
882. [Q] Bekatlar OSM dagi haqiqiy joylarda, bordyur cho'ntagi bilan — XAR
883. [Q] Bekat tablosi (bus_tablo.gd bor): keyingi avtobus necha daqiqada — XAR
884. [Q] Avtobus jadvali: kunduz har 8-12 daqiqa, tunda yo'q — XAR
885. [Q] Avtobusga chiqish: o'yinchi bekatda kutadi, avtobus to'xtaydi, eshikdan kiradi — XAR (bajarildi)
886. [Q] To'lov: transport kartasi (validatorga tegizish) yoki naqd haydovchiga — "circle+E" yo'q — XAR (bajarildi)
887. [Q] Transport kartasini olish va to'ldirish: metro kassasi yoki kiosk — XAR
888. [Q] Avtobusda o'tirish yoki turib tutqichni ushlash animatsiyasi — XAR (bajarildi)
889. [Q] Avtobus ichidan kamera: deraza tashqarisida shahar o'tadi — XAR (bajarildi)
890. [Q] Bekat e'loni ovozi ("Keyingi bekat: Chorsu") — XAR
891. [Q] Kerakli bekatda tushish: tugma bosish (to'xtash so'rovi), eshik ochiladi — XAR (bajarildi)
892. [Q] Avtobusda vaqtni tezlashtirish (uzoq yo'lda) ixtiyoriy — XAR
893. [Q] Avtobus ichida boshqa yo'lovchilar (o'tirgan, turgan, gaplashgan) — XAR (bajarildi)
894. [Q] Tirbandlikda avtobus ham turib qoladi — XAR (bajarildi)
895. [Q] Avtobus haydovchisi bo'lib ishlash (keyinroq ish sifatida) — XAR
896. [Q] Avtobus ichida mayda voqealar: joy bo'shatish (keksaga), cho'ntakkesar (ixtiyoriy) — XAR
897. [Q] Avtobus yo'nalishlari M-xaritada qatlam sifatida — XAR
898. [Q] GPS da "avtobus bilan" yo'l variantlari — XAR (bajarildi)
899. [Q] Avtobus AI: bekatda to'xtash, chiqib ketishda signal, yo'lakdan yurish — XAR (qisman)
900. [Q] Avtobus kechikishi va to'lib ketishi (tirbandlik soatlarida) — XAR
901. [Q] Avtobus raqami old oynada va yon tomonda (LED tablo) — XAR (bajarildi)
902. [Q] Bekatda kutish uchun skameyka, soyabon, xarita lavhasi — XAR
903. [T] Avtobus burilishlarda boshqa mashinalarga tegishi (uzun mashina radiusi) — XAR
904. [K] Avtobusda boshdan oxirgacha yurish testi — softlock yo'q — XAR (bajarildi)
905. [Q] Elektrobus (yangi) va eski avtobus turlari — XAR
906. [Q] Avtobus ovozi: dvigatel, pnevmatik eshik, tormoz shivirlashi — XAR
907. [Q] Avtobus ichida reklama lavhalari (o'z brendlarimiz) — XAR
908. [Q] Bekatda kutayotgan odamlar avtobus kelganda harakatga keladi — XAR
909. [Q] Avtobus o'tib ketsa keyingisini kutish yoki taksi chaqirish taklifi — XAR (qisman)
910. [Q] Bekat oldida kutayotganlar uchun kiosk (suv, gazeta) — XAR
911. [Q] Avtobusda konduktor yoki validator tekshiruvchisi (kamdan-kam) — XAR
912. [Q] Avtobus kartasi balansi telefonda — XAR
913. [Q] Avtobus bekatlari nomlari haqiqiy (OSM name) — XAR (bajarildi)
914. [Q] Avtobus bekatlarida haqiqiy marshrut raqamlari lavhasi — XAR (bajarildi)
915. [Q] Avtobusni o'tkazib yuborsa yugurib yetib olish (haydovchi kutib turishi mumkin) — XAR
916. [Q] Avtobusda yo'lovchilar gapi (o'zbek/rus) — XAR
917. [Q] Avtobus haydovchisi bilan salomlashish — XAR
918. [Q] Avtobus yo'nalishlari jadvali telefonda — XAR
919. [Q] Tunda oxirgi avtobus (22:30) — keyin taksi — XAR

## M. Metro (3-navbat: avtobusdan keyin) (920-950, navbat 4)

920. [Q] Chorsu metro bekati ichi: o'z dizaynimiz, naqshlar, rang (61-band) — OYN (bajarildi)
921. [Q] G'afur G'ulom bekati ichi: alohida naqsh va rang — OYN (bajarildi)
922. [Q] Metro kirishida xavfsizlik tekshiruvi (ramka, sumka tekshirish) — OYN
923. [Q] Jeton/karta: kassada sotib olish, turniketdan o'tish — OYN
924. [Q] Eskalator: o'ngda turish, chapda shoshish (62-band) — OYN (bajarildi)
925. [Q] Platforma: poyezd kelishi, eshiklar ochilishi, odamlar chiqib-kirishi — OYN
926. [Q] Poyezd vagoni ichi: o'rindiqlar, tutqichlar, xarita, e'lonlar — OYN
927. [Q] Bekatlar orasidagi tunnel — qorong'i, chiroqlar o'tib ketadi — OYN
928. [Q] Metro e'lonlari ovozi o'zbekcha ("Ehtiyot bo'ling, eshiklar yopiladi") — OYN
929. [Q] Poyezd jadvali: 3-6 daqiqa, tunda yopiq (24:00-05:00) — OYN
930. [Q] Metroda tushib, boshqa bekatdan (Shayxontohur ichida) chiqish — OYN (bajarildi)
931. [Q] Metro chiziqlari M-xaritada va GPS da — OYN (qisman)
932. [Q] Metro bekatida politsiya posti — OYN
933. [Q] Metroda boshqa yo'lovchilar: talabalar, ishchilar, keksalar — OYN (qisman)
934. [Q] Metro ichida mayda do'konchalar yo'q (realistik), faqat kassa — OYN
935. [Q] Metro bekatlari arxitekturasi: ustunlar, qandillar, marmar (o'z dizayn) — OYN (bajarildi)
936. [Q] Poyezd ovozi: kelish, tormoz, eshik, harakat — OYN
937. [Q] Metro shovqini va aks-sado (ambience) — OYN
938. [T] Hozirgi metro joyi va kirishlarni Shayxontohur ichiga to'g'ri joylash — OYN
939. [T] Metroga tushish/chiqish paytidagi qotish (yuklash) — OYN
940. [K] Metro bilan safar testi — softlock yo'q, saqlash ishlaydi — OYN (bajarildi)
941. [Q] Metro xaritasi lavhasi bekatda (o'z dizaynimiz) — OYN
942. [Q] Metro bilan sayohat missiyasi (hikoyada) — OYN
943. [Q] Metroda qolib ketgan buyum (kichik voqea) — OYN
944. [Q] Metro kirishida "Metro" belgisi (o'z dizaynimiz, harf "M") — OYN
945. [Q] Bekat devorida bekat nomi va chiziq rangi — OYN (bajarildi)
946. [Q] Platformada keyingi poyezd taymeri — OYN
947. [Q] Vagonda bekat xaritasi chirog'i yonib boradi — OYN
948. [Q] Metroda rasmga olish taqiqlangan belgisi (realistik qoida) — OYN
949. [Q] Metro kassasida navbat ertalab — OYN
950. [Q] Metroda keksaga joy berish (obro') — OYN (qisman)

## N. Taksi va marshrutka (951-963, navbat 3)

951. [Q] Taksi ilovasi orqali chaqirish (bor) — Shayxontohur ichida ishlashi — OYN (bajarildi)
952. [Q] Ko'chada qo'l ko'tarib taksi to'xtatish (animatsiya) — OYN
953. [Q] Taksichi bilan narx kelishish (savdolashish, bribery emas) — OYN
954. [Q] Taksida o'tirish: orqa o'rindiq, haydovchi gaplashadi (hazil, sleng) — OYN (qisman)
955. [Q] Taksi yo'lda boshqa yo'lni tanlashi, tirbandlik — OYN
956. [Q] Taksida to'lov: naqd yoki karta, chek telefonga — OYN (qisman)
957. [Q] Marshrutka (Damoq): raqami, yo'nalishi, istalgan joyda to'xtaydi — OYN
958. [Q] Marshrutkada pul uzatish ("Uzatib yuboring!") — o'ziga xos lahza — OYN
959. [Q] Marshrutkada tiqilinch, turib ketish — OYN
960. [Q] Taksichi bo'lib ishlash: buyurtmalar, yo'lovchi baholaydi — OYN
961. [Q] Taksi stansiyasi (Chorsu yonida) — taksichilar chaqiradi — OYN
962. [Q] Taksichilar svetofor oldida yo'lovchi qidirishi — OYN
963. [K] Taksi bilan safar testi barcha asosiy joylarga — OYN

## O. Mashina modellari (tayyor litsenziyali) (964-1046, navbat 1)

964. [Q] Neksus: sMoKi modeli (90006f59) — badgelarni olib tashlash, eshiklarni ajratish, salon qo'shish — HAY (bajarildi)
965. [Q] Damoq: ItsDiyor modeli (bf0bdb9b) — import, o'lcham, salon, badgelar yo'q — HAY (rad)
966. [Q] Lochin: uzb_rx7 (99f15833) — teksturalash, poligon soddalashtirish (367k → 60k) — HAY
967. [Q] Matis: 61be0476 yoki iamsolskin 6a1a6ff1 — kelib chiqishi tekshirilgandan keyin — HAY (olindi:HAY)
968. [Q] Har yangi model uchun litsenziya yozuvi CREDITS va o'yindagi kreditlar ekranida — HAY (qisman)
969. [Q] Har modelda nomlar faqat bizniki: Neksus, Damoq, Uchqun, Matis, Kobra, Lochin — HAY (bajarildi)
970. [Q] Har model: LOD0/LOD1/LOD2, kolliziya shakli, g'ildirak markazlari — HAY (qisman)
971. [Q] Har model: ochiladigan eshiklar (4), kapot, bagaj — HAY
972. [Q] Har model: rul aylanadi, spidometr va taxometr strelkalari ishlaydi — HAY
973. [Q] Har model: fara, tormoz, povorotnik, orqa chiroqlar alohida material — HAY (bajarildi)
974. [Q] Har model: oynalar shaffof, salon ko'rinadi, ichida haydovchi o'tiradi — HAY
975. [Q] Har model: bo'yoq ranglari palitrasi (Toshkentga xos: oq, kumush, qora, qizil) — HAY (bajarildi)
976. [Q] Har model: chang va loy qatlami (shader), yuvilganda toza — HAY
977. [Q] Har model: davlat raqami joyi (old/orqa), O'zbekiston formatida o'z dizaynimiz — HAY
978. [Q] Har model: oldin/keyin rasm to'plami (yon, old, orqa, salon) — HAY
979. [Q] Gentra-ga o'xshash sedan uchun litsenziyali model qidirish (o'z nomi bilan) — HAY
980. [Q] Spark-ga o'xshash kichik mashina uchun litsenziyali model (BHP3D rad etilgan) — HAY (olindi:HAY)
981. [Q] Kobalt-ga o'xshash sedan — bepul variant topilmasa, Firdavsdan pullik ($92) uchun ruxsat so'rash — HAY
982. [Q] Malibu-ga o'xshash katta sedan (Oqqush nomi bilan) — HAY
983. [Q] Tracker/Captiva-ga o'xshash krossover (litsenziyasi aniq model) — HAY
984. [Q] Eski Jiguli-ga o'xshash mashina (mahallada ko'p) — o'z nomi — HAY
985. [Q] Eski Volga-ga o'xshash mashina (kam, keksalarda) — HAY
986. [Q] Labo-ga o'xshash kichik yuk mashinasi (bozor uchun) — HAY
987. [Q] Isuzu-ga o'xshash shahar avtobusi va yuk mashinasi (brendsiz) — HAY
988. [Q] Tez yordam mashinasi (Damoq asosida, oq-qizil) — HAY
989. [Q] Militsiya mashinasi (Neksus/Kobra asosida, ko'k-oq, chiroqlar) — HAY
990. [Q] O't o'chirish mashinasi — HAY
991. [Q] Axlat mashinasi va suv sepuvchi — HAY
992. [Q] Taksi bezagi (tom ustidagi chiroq, sariq rang) — HAY
993. [Q] Mototsikl va moped (kuryerlar) — HAY
994. [Q] Velosiped (bolalar, kuryerlar) — HAY
995. [O] Ichki o'z yasagan Neksus/Uchqun/Matis (Kobra warp, 5/10) — tayyor modellar kelgach almashtirish — HAY
996. [Z] Kobra o'z modeli — saqlab qolish yoki tayyor model bilan almashtirish qarori (sifat taqqoslash) — HAY
997. [T] Hozirgi modellarda bir xil old qism (fascia) — hammada bir xil ko'rinish — HAY
998. [T] Salonda haydovchi qo'llari rulga to'g'ri tushmasligi — HAY
999. [T] G'ildiraklar kuzovga kirib ketishi (burilishda) — HAY
1000. [K] Har modelni haydash rasmlari: piyoda balandligidan, haydovchi o'rnidan, tepadan — HAY
1001. [K] Har model uchburchak va VRAM byudjeti — HAY
1002. [Q] Mashina rangini tanlash ustaxonada (bo'yash) — HAY
1003. [Q] Avtosalonda yangi mashinalar ko'rgazmasi (game thread bilan) — HAY
1004. [Q] Avtobazarda eski mashinalar (har xil holatda, narx yozuvi oynada) — HAY
1005. [Q] Mashina ichidagi mayda narsalar: tasbeh, osma hid, telefon ushlagich — HAY
1006. [Q] Orqa oynada stikerlar ("Ehtiyot bo'ling, bola bor" — 54-band) — HAY
1007. [Q] Tonirovka darajasi (qonuniy chegara bilan, YPX tekshiradi) — HAY
1008. [K] Neksus: o'yindagi o'lcham haqiqiy proportsiyaga mos — HAY (bajarildi)
1009. [K] Neksus: salon va asboblar paneli — HAY (bajarildi)
1010. [K] Neksus: tunda chiroqlar — HAY (bajarildi)
1011. [K] Neksus: shikast holati — HAY (bajarildi)
1012. [K] Neksus: tezlik byudjeti (uchburchak, VRAM) — HAY
1013. [K] Damoq: o'yindagi o'lcham haqiqiy proportsiyaga mos — HAY
1014. [K] Damoq: salon va asboblar paneli — HAY
1015. [K] Damoq: tunda chiroqlar — HAY
1016. [K] Damoq: shikast holati — HAY
1017. [K] Damoq: tezlik byudjeti (uchburchak, VRAM) — HAY
1018. [K] Matis: o'yindagi o'lcham haqiqiy proportsiyaga mos — HAY
1019. [K] Matis: salon va asboblar paneli — HAY
1020. [K] Matis: tunda chiroqlar — HAY
1021. [K] Matis: shikast holati — HAY
1022. [K] Matis: tezlik byudjeti (uchburchak, VRAM) — HAY
1023. [K] Uchqun: o'yindagi o'lcham haqiqiy proportsiyaga mos — HAY
1024. [K] Uchqun: salon va asboblar paneli — HAY
1025. [K] Uchqun: tunda chiroqlar — HAY
1026. [K] Uchqun: shikast holati — HAY
1027. [K] Uchqun: tezlik byudjeti (uchburchak, VRAM) — HAY
1028. [K] Lochin: o'yindagi o'lcham haqiqiy proportsiyaga mos — HAY
1029. [K] Lochin: salon va asboblar paneli — HAY
1030. [K] Lochin: tunda chiroqlar — HAY
1031. [K] Lochin: shikast holati — HAY
1032. [K] Lochin: tezlik byudjeti (uchburchak, VRAM) — HAY
1033. [K] Kobra: o'yindagi o'lcham haqiqiy proportsiyaga mos — HAY
1034. [K] Kobra: salon va asboblar paneli — HAY
1035. [K] Kobra: tunda chiroqlar — HAY
1036. [K] Kobra: shikast holati — HAY (bajarildi)
1037. [K] Kobra: tezlik byudjeti (uchburchak, VRAM) — HAY
1038. [K] Oqqush: o'yindagi o'lcham haqiqiy proportsiyaga mos — HAY
1039. [K] Oqqush: salon va asboblar paneli — HAY
1040. [K] Oqqush: tunda chiroqlar — HAY
1041. [K] Oqqush: shikast holati — HAY
1042. [K] Oqqush: tezlik byudjeti (uchburchak, VRAM) — HAY
1043. [T] Mashina salonida haydovchi oyoqlari pedallarga to'g'ri kelmasligi — HAY
1044. [T] Mashina oynalari ichkaridan ko'rinmasligi (bir tomonli yuza) — HAY (bajarildi)
1045. [T] Mashina soyasi g'ildiraklar ostida yo'q (AO dog'i yetishmaydi) — HAY (bajarildi)
1046. [O] Kod ichida qolgan haqiqiy model nomlari (Nexia, Gentra, Spark...) — faqat bizning nomlar — HAY (bajarildi)

## P. Haydash fizikasi va yordamchilar (1047-1075, navbat 1)

1047. [Z] Fizika 4/10 → 7/10: Pacejka shinalar sozlamalari har model uchun (yangi modellar bilan) — HAY (qisman)
1048. [Q] Har model uchun og'irlik, kuch, uzatmalar, tormoz qiymatlari (CHAR jadvali) — yangi modellar — HAY
1049. [Q] Shina turi: yozgi, qishki, eski — tutish farqi — HAY (bajarildi)
1050. [Q] Yo'l qoplamasi bo'yicha tutish (asfalt, tosh, tuproq, ho'l, qor, muz) — HAY (bajarildi)
1051. [Q] Chuqur va bumplardan o'tganda podveska harakati — HAY (bajarildi)
1052. [Q] Yuk yoki yo'lovchi soni og'irlikka ta'sir qiladi — HAY (bajarildi)
1053. [Q] Qo'l tormozi bilan burilish (drift) — real chegara bilan — HAY
1054. [Q] Dvigatel o'chib qolishi (mexanikada) va qayta o't oldirish — HAY (bajarildi)
1055. [Q] Benzin tugaganda itarish yoki evakuator (roadmap 81 qisman) — HAY (qisman)
1056. [Q] Akkumulyator qishda o't olmasligi (bor) — Shayxontohurda tekshirish — HAY (qisman)
1057. [Q] 90-band: "Haqiqiy" rejim uskunalari ustaxonada o'rnatiladi (ustaxona joyi qurilmagan) — HAY (qisman)
1058. [Q] Kruiz va cheklovchi tugmalari salonda ko'rinadi (rulda chiroq) — HAY
1059. [Q] Parking kamerasi tasviri salon ekranida — HAY
1060. [Q] Yo'ldosh ovozli maslahatlari (hozir matn + jiringlash) — bepul TTS bilan o'zbekcha ovoz — HAY
1061. [Q] Rul g'ildiragi va pedal (gamepad/rul qurilmasi) qo'llab-quvvatlash — HAY
1062. [Q] Gamepad tebranishi: chuqur, urilish, ABS — HAY
1063. [T] Past tezlikda mashina sirpanib ketishi (park qilishda) — HAY (bajarildi)
1064. [T] Yuqori tezlikda burilishda mashina ag'darilishi juda oson — HAY (bajarildi)
1065. [T] Bordyurga tegib mashina havoga sakrashi — HAY (bajarildi)
1066. [K] Telemetriya testi har modelda: 0-100, tormoz yo'li, burilish radiusi — HAY
1067. [Q] Haydash kamerasi: tezlikda kamera uzoqlashadi, burilishda oldinga qaraydi — HAY (bajarildi)
1068. [Q] Salon kamerasi: bosh harakati, ko'zgularga qarash — HAY
1069. [Q] Ko'zgularda orqa ko'rinish (sifat sozlamasi bilan) — HAY
1070. [Q] Mashinadan chiqmasdan oynani ochish, radio, chiroqlar boshqaruvi — HAY
1071. [Q] Avtomaktab imtihoni uchun maydoncha mashqlari (fizika bilan) — HAY
1072. [T] Qo'l tormozi tortilgan holda mashinadan tushsa mashina siljishi — HAY
1073. [T] Orqaga yurishda kamera noqulay burchakka o'tishi — HAY (bajarildi)
1074. [T] Mashina suvga (kanalga) tushsa nima bo'lishi aniqlanmagan — cho'kish, evakuator — HAY
1075. [Q] Mashina ag'darilsa qayta o'girish (odamlar yordamida yoki evakuator) — HAY

## Q. Shikast, servis, benzin, moyka (1076-1100, navbat 5)

1076. [Q] Urilganda pachoqlanish (roadmap 12): kuzov qismlari bo'yicha deformatsiya — HAY (bajarildi)
1077. [Q] Qismlar shikasti: fara sinadi, bamper osiladi, oyna yoriladi, eshik ochilmaydi — HAY (qisman)
1078. [Q] Dvigatel shikasti: tutun, kuch kamayadi, o'chib qoladi — HAY (bajarildi)
1079. [Q] Shina yorilishi va zapaska almashtirish (bor) — animatsiya bilan — HAY (qisman)
1080. [Q] Ustaxona ichki joyi: mashinani ko'targich, usta, ehtiyot qismlar, narx kelishish — HAY (qisman)
1081. [Q] Ustaxonada ta'mir qadamlari: diagnostika, narx, kutish, tayyor SMS — HAY (bajarildi)
1082. [Q] Moyka ichki joyi: navbat, yuvish jarayoni (ko'pik, suv), narx taxtasi — HAY (qisman)
1083. [Q] Vulkanizatsiya ichi: shina balanslash, yamash, narx — HAY (bajarildi)
1084. [Q] Benzin shoxobchasi: kolonkaga to'xtash, qopqoq ochish, quyish, kassada to'lash — HAY (qisman)
1085. [Q] Metan shoxobchasi: navbat, hammaning tushib turishi (xavfsizlik), quyish — HAY (qisman)
1086. [Q] Moy almashtirish (bor) — ustaxonada modellashtirilgan jarayon — HAY (qisman)
1087. [Q] Texnik ko'rik: markaz, tekshiruv qadamlari, guvohnoma — HAY (bajarildi)
1088. [Q] Sug'urta: bo'lim, shartnoma, avariyada to'lov — HAY (bajarildi)
1089. [Q] Avariyada YPX chaqirish, sxema chizish, aybdorni aniqlash — HAY (bajarildi)
1090. [Q] Evakuator xizmati: chaqirish, mashinani olib ketish, jarima maydonchasi — HAY (qisman)
1091. [Q] Jarima maydonchasidan mashinani olish (to'lov, hujjat) — HAY (qisman)
1092. [Q] Mashina tozaligi kun sayin chang bilan oshadi — HAY (bajarildi)
1093. [Q] Avtomobil kaliti, signalizatsiya (bor) — model ichida tugma — HAY (qisman)
1094. [Q] Garaj: mashinani qo'yish, ta'mir qilish, tuning (o'z uyida) — HAY
1095. [Q] Tuning ustaxonasi: disklar, tonirovka, spoyler (brendsiz), rang — HAY
1096. [K] Har shikast turini avtotestda tekshirish (urilish → qism holati → ta'mir) — HAY (qisman)
1097. [Q] Benzin turi tanlash (80, 92, 95, metan) — mashinaga mosi — HAY (bajarildi)
1098. [Q] Benzin shoxobchasida yoqilg'i quyuvchi xodim (Toshkentga xos) — HAY (bajarildi)
1099. [Q] Moykada mashina yuvilgandan keyin yaltirash — HAY (bajarildi)
1100. [Q] Ustaxonada mashinaning ostini ko'rish (ko'targichda) — HAY (bajarildi)

## R. Radar, YPX, jarimalar (1101-1112, navbat 5)

1101. [Q] Ko'chma radar va inspektor (5, 7, 8-bandlar) — HAY
1102. [Q] Jarimaga e'tiroz bildirish (apellyatsiya) — telefon yoki bo'limda (19-band) — HAY
1103. [Q] 26-29 bandlar: radar qolgan ishlari — HAY
1104. [Q] 18-band: 3 ta kechiktirilgan jarimadan keyin YPX to'xtatishi — to'liq sahna — HAY (qisman)
1105. [Q] YPX to'xtatganda sahna: chetga chiqish, hujjat so'rash, tekshirish, jarima yoki ogohlantirish — HAY
1106. [Q] YPX postlari (Shayxontohur chegaralarida) — HAY
1107. [Q] Hujjatsiz haydash jarimasi va mashinani jarima maydonchasiga olib ketish — HAY
1108. [Q] Mast holatda haydash tekshiruvi (alkotester) — 18+ qoidaga mos — HAY
1109. [Q] Ko'rsatkich: guvohnoma ballari, mahrum qilish (bor) — telefon hujjatlarida — HAY (qisman)
1110. [Q] Pora mexanikasi yo'q: urinishda qo'shimcha jazo (bor) — sahnada tekshirish — HAY (qisman)
1111. [Q] Radar kameralari Shayxontohurdagi haqiqiy joylarda (949 ta umumiy, SHX dagilarni tekshirish) — HAY (bajarildi)
1112. [K] Jarima oqimi testi: kamera → SMS → to'lov → chegirma → kechikish — HAY (bajarildi)

## S. Qahramon yaratish (1113-1140, navbat 5)

1113. [Q] Yangi o'yin boshida qahramon yaratish (oyna oldida — "mirror" g'oyasi) — QAH (bajarildi)
1114. [Q] Yuz: shakl, burun, ko'z, qosh, lab, iyak — slayderlar (yengil, real chegaralar) — QAH (bajarildi)
1115. [Q] Soch turmagi 15+ (Toshkentga xos: kalta, "modniy", jingalak, kal) — QAH (bajarildi)
1116. [Q] Soqol va mo'ylov turlari — QAH (bajarildi)
1117. [Q] Teri rangi va yosh (18-35) — QAH (bajarildi)
1118. [Q] Bo'y va gavda (ozg'in, o'rtacha, to'la, sportchi) — skelet proportsiyalari — QAH (bajarildi)
1119. [Q] Kiyim boshlang'ich to'plami (viloyatdan kelgan yigit uslubi) — QAH (bajarildi)
1120. [Q] Ism, familiya, otasining ismi va tug'ilgan sana — DXM jarayonida ishlatiladi — QAH (bajarildi)
1121. [Q] Tug'ilgan joy ro'yxati (viloyatlar) — hikoyaga ta'sir — QAH (bajarildi)
1122. [Q] Ovoz turi tanlash (kelajakda ovozli gaplar uchun) — QAH (bajarildi)
1123. [Q] Tayyor shablonlar (6 ta) va "tasodifiy" tugma — QAH (bajarildi)
1124. [Q] Yaratilgan qahramon pasport surati uchun yuz (DXM suratida ko'rinadi) — QAH (bajarildi)
1125. [Q] Qahramon keyin sartaroshda, kiyim do'konida o'zgaradi — QAH (bajarildi)
1126. [Q] Qahramon yaratish ekrani dizayni: shisha panellar, ikat chiziq, Unbounded/Manrope — QAH (bajarildi)
1127. [Q] Kamera: yuzga yaqinlashish, butun gavda, aylantirish — QAH (bajarildi)
1128. [T] Qahramon terisi va kiyim chegarasida tirqish — QAH (qisman)
1129. [T] Ba'zi soch turmaklari boshdan oshib ketishi (clipping) — QAH (qisman)
1130. [K] Har slayder chekka qiymatlarida animatsiyalar buzilmasligi — QAH (bajarildi)
1131. [Q] Qahramon ma'lumoti saqlanadi va yuklanadi (save tizimi bilan) — QAH (bajarildi)
1132. [Q] Ayol qahramon varianti (keyinroq, hikoya mosligi bilan) — QAH (bajarildi)
1133. [Q] Yuz shtrixlari: xol, chandiq, ajinlar (yoshga qarab) — QAH (bajarildi)
1134. [Q] Ko'z rangi va qosh qalinligi — QAH (bajarildi)
1135. [Q] Tish va tabassum (sahnalarda ko'rinadi) — QAH (bajarildi)
1136. [Q] Qahramon yaratishda yorug'lik: studiya va ko'cha (oldindan ko'rish) — QAH (bajarildi)
1137. [Q] Tanlangan kiyim va soch o'yin boshida qarindosh uyida oynada ko'rinadi — QAH (olindi:QAH)
1138. [Q] Qahramonni keyin o'zgartirish faqat sartarosh, kiyim do'koni, sport zali orqali (realistik) — QAH (bajarildi)
1139. [Q] Gavda sport zalida o'zgaradi (asta-sekin) — QAH (bajarildi)
1140. [Q] Qahramon yaratish tezligi: 1 soniyadan kam yangilanish har slayderda — QAH (bajarildi)

## T. Animatsiyalar (o'zimiz va bake qilingan kutubxona) (1141-1225, navbat 5)

1141. [Q] DXM jarayoni animatsiyalari: chipta olish, kutish, hujjat berish, suratga tushish, barmoq izi, imzo — ANI (bajarildi)
1142. [Q] O'tirish va turish: stul, skameyka, so'ri (chordona), mashina o'rindig'i — ANI (qisman)
1143. [Q] Choyxonada choy quyish, piyola ushlash, non sindirish — ANI (qisman)
1144. [Q] Ovqat yeyish: qoshiq, qo'l bilan osh, somsa — ANI (qisman)
1145. [Q] Do'konda javondan olish, savatga solish, kassaga qo'yish — ANI (bajarildi)
1146. [Q] Pul berish va olish, karta terminalga tegizish — ANI (qisman)
1147. [Q] Telefonni olish, qarash, qulog'iga tutish — ANI (qisman)
1148. [Q] Eshik ochish ichkariga va tashqariga (kutubxonada bor) — bake va moslash — ANI
1149. [Q] Mashinaga minish/tushish (bor) — eshik ochilishi bilan sinxron — ANI (qisman)
1150. [Q] Mashina haydash: rul burish, uzatma almashtirish, signal — ANI (qisman)
1151. [Q] Avtobusda tutqichni ushlab turish, validatorga karta tegizish — ANI (bajarildi)
1152. [Q] Eskalatorda turish — ANI (bajarildi)
1153. [Q] Salomlashish: qo'l berish, qo'lni ko'ksiga qo'yish (o'zbekcha) — ANI (qisman)
1154. [Q] Ta'zim va hurmat ishoralari keksalarga — ANI (qisman)
1155. [Q] Namoz o'qish (bor) — masjidda, hurmatli kamera — ANI (qisman)
1156. [Q] Poyabzal yechish va kiyish (masjid, uyga kirish) — ANI (qisman)
1157. [Q] Dush qabul qilish (kamera xonadan tashqarida), yuvinish — ANI (bajarildi)
1158. [Q] Uxlash: yotoqqa yotish, turish, cho'zilish — ANI (qisman)
1159. [Q] Oshxonada ovqat pishirish: kesish, aralashtirish, qozon osish — ANI (bajarildi)
1160. [Q] Supurish, gilam qoqish — ANI (bajarildi)
1161. [Q] Kir yoyish — ANI (bajarildi)
1162. [Q] Ko'tarish va olib yurish: sumka, quti, qop — ANI (qisman)
1163. [Q] Arava itarish — ANI (qisman)
1164. [Q] Yugurish, sakrash, to'siqdan oshish (bor) — moslash — ANI (qisman)
1165. [Q] Zinadan chiqish va tushish (oyoq pog'onaga to'g'ri tushadi — IK) — ANI (qisman)
1166. [Q] Qiyalikda yurish (relyef bilan) — oyoq IK — ANI (qisman)
1167. [Q] Qo'l jangi zarbalari va himoya (bor) — o'yinchi va NPC — ANI (qisman)
1168. [Q] Yiqilish va turish (ragdoll aralash) — ANI (bajarildi)
1169. [Q] Jarohatlangan yurish — ANI (bajarildi)
1170. [Q] Mast yurish (18+ qoidaga mos, kam) — ANI
1171. [Q] Kutish holatlari: soatga qarash, cho'ntak kovlash, telefon — ANI (qisman)
1172. [Q] Suhbat ishoralari: bosh irg'ash, qo'l harakati, kulish — ANI (qisman)
1173. [Q] Sotuvchi chaqirig'i ishorasi (bozor) — ANI (qisman)
1174. [Q] Savdolashish ishoralari (qo'l silkish, "yo'q" ishorasi) — ANI (qisman)
1175. [Q] Shaxmat va nard o'ynash — ANI (qisman)
1176. [Q] Futbol o'ynash (bolalar) — ANI (qisman)
1177. [Q] Velosiped haydash — ANI (bajarildi)
1178. [Q] Mopedda yurish — ANI (qisman)
1179. [Q] Yuz animatsiyasi: ko'z pirpiratish, gapirganda lab harakati (vizemalar) — ANI
1180. [Q] Qo'l barmoqlari: narsani ushlaganda to'g'ri holat — ANI
1181. [Q] Kiyim va soch harakati (cloth/hair) — chopon, ro'mol — ANI
1182. [T] Oyoq sirpanishi (foot sliding) barcha yurish tezliklarida — ANI
1183. [T] Qo'llar narsaga kirib ketishi (stol, piyola) — ANI
1184. [T] O'tirganda tananing stulga kirib ketishi — ANI
1185. [T] Animatsiyalar orasida keskin o'tish — blend vaqtlari — ANI
1186. [K] Har animatsiyani 3 xil gavda o'lchamida tekshirish (odamlar xilma-xilligi bilan) — ANI
1187. [Q] Animatsiya kutubxonasi ro'yxati (nomi, manba, litsenziya) tools/ da — ANI (qisman)
1188. [O] Xom Mixamo fayllarini repoga qo'shmaslik (faqat bake) — mavjud xomlarini tekshirish — ANI
1189. [Q] Choyxonada so'rida yonboshlab o'tirish — ANI (qisman)
1190. [Q] Non ko'tarish (bir nechta non bag'riga bosib) — ANI (bajarildi)
1191. [Q] Tandirga non yopish (novvoy NPC) — ANI (bajarildi)
1192. [Q] Somsa tandirdan cho'p bilan olish — ANI (bajarildi)
1193. [Q] Oshpaz qozonda osh aralashtirish (katta kapgir) — ANI (bajarildi)
1194. [Q] Qassob go'sht chopishi — ANI (bajarildi)
1195. [Q] Sotuvchi tarozida tortishi — ANI (bajarildi)
1196. [Q] Ziravorni qoshiqda paketga solish — ANI (bajarildi)
1197. [Q] Gilam qoqish (hovlida) — ANI (bajarildi)
1198. [Q] Ariqdan chelak bilan suv olish — ANI (qisman)
1199. [Q] Darvozani ochish va yopish (ikki tavaqali) — ANI (qisman)
1200. [Q] Supurgi bilan supurish (ko'cha supuruvchi) — ANI (qisman)
1201. [Q] Bolalar quvlashmachoq o'ynashi — ANI (qisman)
1202. [Q] Keksalar hassaga suyanib yurishi — ANI (qisman)
1203. [Q] Ayollar sumka ko'tarib yurishi (ikki qo'lda) — ANI
1204. [Q] Telefonda gaplashib yurish (qo'l qulog'ida) — ANI
1205. [Q] Soyabon ochish va ushlab yurish — ANI (qisman)
1206. [Q] Qishda qo'llarni ishqalash, sovqotish — ANI (qisman)
1207. [Q] Issiqda peshona artish — ANI (qisman)
1208. [Q] Mashina kapotini ochib qarash (ustaxona, buzilganda) — ANI (qisman)
1209. [Q] G'ildirak almashtirish (domkrat) — ANI (qisman)
1210. [Q] Benzin quyish (pistolet ushlash) — ANI (qisman)
1211. [Q] Mashina oynasini artish (moyka) — ANI (qisman)
1212. [Q] Yuk ko'tarib aravaga ortish — ANI (qisman)
1213. [Q] Kitob o'qish (kutubxona, bekat) — ANI (qisman)
1214. [Q] Kompyuterda yozish (ofis, DXM xodimi — Sit To Type bor) — ANI (bajarildi)
1215. [Q] Hujjatni muhrlash (xodim) — ANI (bajarildi)
1216. [Q] Kassir pul sanashi (Counting bor) — ANI (bajarildi)
1217. [Q] Ofitsiant patnis ko'tarib yurishi — ANI (bajarildi)
1218. [Q] Choy quyish (choynakdan piyolaga uch marta qaytarish odati) — ANI (qisman)
1219. [Q] Animatsiya tezligi va qadam uzunligi har gavda o'lchamiga moslash (oyoq sirpanmasin) — ANI (qisman)
1220. [Q] Yurish uslublari: shoshqaloq, sokin, keksa, bola, charchagan — ANI
1221. [Q] Eshik tutqichiga qo'l to'g'ri tushishi (IK) — ANI
1222. [Q] Narsa olishda qo'l narsaga yetishi (IK) — ANI (qisman)
1223. [Q] Bosh va ko'z yaqin turgan odamga yoki qiziq narsaga qaraydi — ANI (qisman)
1224. [T] Qahramon burilganda oyoqlari joyida aylanishi (turn-in-place yo'q) — ANI
1225. [T] Yugurishdan to'xtaganda keskin to'xtash (Run To Stop ishlatilmagan) — ANI

## U. Odamlar xilma-xilligi (pauzada) (1226-1239, navbat 6)

1226. [Z] Har NPC uchun skelet proportsiyalari (bo'y, yelka, qorin) — ishni davom ettirish — ODM (bajarildi)
1227. [Q] Yuz variantlari: 30+ kombinatsiya (burun, ko'z, qosh, soqol) — ODM (qisman)
1228. [Q] Yosh: o'smir, yigit, o'rta yosh, keksa — yurish ham farq qiladi — ODM (bajarildi)
1229. [Q] Kiyim to'plamlari: ishchi, talaba, ofis, bozorchi, keksa (chopon, do'ppi), ayollar (ro'mol, atlas ko'ylak) — ODM (bajarildi)
1230. [Q] Milliy kiyimlar (roadmap 121): do'ppi, chopon, belbog', atlas, adras — ODM (bajarildi)
1231. [Q] Mavsumiy kiyimlar: qishda kurtka, telpak; yozda futbolka — ODM (bajarildi)
1232. [Q] Kasb kiyimlari: militsiya (bor), shifokor, oshpaz, quruvchi, supuruvchi (to'q sariq jilet) — ODM (bajarildi)
1233. [Q] Sochlar va bosh kiyimlar xilma-xilligi — ODM (qisman)
1234. [Q] Aksessuarlar: sumka, telefon, ko'zoynak, tasbeh, soyabon — ODM (bajarildi)
1235. [Q] Bolalar modellari (maktab formasi) — ODM (bajarildi)
1236. [T] Bir xil yuzli odamlar yonma-yon paydo bo'lishi — ODM (bajarildi)
1237. [K] 100 odam rasmida takrorlanish foizi — ODM (bajarildi)
1238. [T] Bolalar modellari kattalar animatsiyasida qo'llari cho'zilib ketishi — ODM (bajarildi)
1239. [Q] Odamlar terisi va kiyim matolari PBR (yaltiramasin) — ODM (bajarildi)

## V. Ichki joylar: mavjudlarini yaxshilash (1240-1313, navbat 5)

1240. [Z] DXM: Shayxontohur DXM joyiga ko'chirish (play_rect ichida) — OYN (bajarildi)
1241. [Z] DXM: navbat tablosi ovozli chaqiruvi o'zbekcha ovoz bilan (hozir matn) — OYN
1242. [Z] DXM: surat sifatsiz chiqsa qayta tushish (bor) — tekshirish — OYN (qisman)
1243. [Z] DXM: ertasi kuni tayyor SMS va kartani olish — saqlashdan keyin ham ishlashini tekshirish — OYN
1244. [Z] SIM do'koni: tarif tanlash, pasport ko'rsatish, shartnoma imzolash, SIM o'rnatish — OYN (bajarildi)
1245. [Z] Avtomaktab: nazariy test xonasi, maydoncha, shahar imtihoni — hammasi Shayxontohurda — OYN
1246. [Z] Choyxona "Chinor": stolga o'tirish, buyurtma, choy kelishi, to'lov — ofitsiant aylanishi — OYN (bajarildi)
1247. [Z] Osh markazi: tushlikda navbat (bor), qozon oldida oshpaz — OYN (bajarildi)
1248. [Z] Kabobxona: mangal tutuni, buyurtma, kutish — OYN (bajarildi)
1249. [Z] Fast-fud: kassa, raqam bilan chaqirish — OYN (bajarildi)
1250. [Z] Tandir somsa: navbat, tandirdan olish, issiq somsa — OYN (bajarildi)
1251. [Z] Pochta: posilka jo'natish/olish qadamlari, kommunal to'lov — OYN (bajarildi)
1252. [Z] Kasalxona: ro'yxatdan o'tish, navbat, shifokor ko'rigi, retsept, dorixona — OYN (bajarildi)
1253. [Z] Militsiya: ariza, jarima to'lash, jarima maydonchasi qog'ozi — OYN (bajarildi)
1254. [Z] Kiyim do'koni: kiyib ko'rish xonasi, oyna, kassa — OYN (bajarildi)
1255. [Z] Sartaroshxona: navbat, kreslo, soch olish (kamera), oynada natija — OYN (bajarildi)
1256. [Z] Sport zali: mashg'ulot asboblari, murabbiy, ko'nikma o'sishi — OYN (bajarildi)
1257. [Z] Kinoteatr: chipta, popkorn, zal, film (qisqa o'z filmimiz), chiqish — OYN (bajarildi)
1258. [Z] Uy: oshxona, vannaxona, yotoq, mehmonxona — har biri ishlaydi — OYN (bajarildi)
1259. [Z] Chorsu bozori ichi: savdolashish (bor), har rastada boshqa tovar, tarozi — OYN (bajarildi)
1260. [Z] Tandir non (guzar): navbat, non olish, issiq non hidi (zarracha) — OYN (qisman)
1261. [Z] Guzar choyxonasi: keksalar suhbati, shaxmat, so'ri — OYN (bajarildi)
1262. [T] Interyerlarning hammasini Shayxontohur ichiga (play_rect) ko'chirish va kirishlarni real binolarga bog'lash — OYN (bajarildi)
1263. [T] Kirish eshigi va ichki xona o'lchami mos kelmasligi (ichkari tashqaridan katta) — OYN (bajarildi)
1264. [T] Ichkarida kamera devor ichiga kirib ketishi — OYN (bajarildi)
1265. [T] Ichkarida NPC lar bir-biriga kirib qolishi — OYN (bajarildi)
1266. [Q] Har interyer uchun yaxshi kamera burchaklari (tor xonalarda) — OYN (bajarildi)
1267. [Q] Har interyerda deraza orqali tashqari ko'rinishi (fon rasmi yoki haqiqiy) — OYN (bajarildi)
1268. [Q] Har interyerda ish vaqti tashqi eshikda yozilgan — OYN (bajarildi)
1269. [Q] Yopiq vaqtda eshik qulf, ichkarida chiroq o'chiq — OYN (bajarildi)
1270. [Q] Har to'lovdan keyin chek telefonga (bor joylarda) — hammasida tekshirish — OYN (bajarildi)
1271. [K] DXM: Shayxontohurdagi real joyga ko'chirilgan va eshigi real binoda — OYN (bajarildi)
1272. [K] DXM: ichkari rasmlari 1-10 baho (8 dan past bo'lsa tuzatish) — OYN (bajarildi)
1273. [K] SIM do'koni: Shayxontohurdagi real joyga ko'chirilgan va eshigi real binoda — OYN (bajarildi)
1274. [K] SIM do'koni: ichkari rasmlari 1-10 baho (8 dan past bo'lsa tuzatish) — OYN (bajarildi)
1275. [K] Avtomaktab: Shayxontohurdagi real joyga ko'chirilgan va eshigi real binoda — OYN (bajarildi)
1276. [K] Avtomaktab: ichkari rasmlari 1-10 baho (8 dan past bo'lsa tuzatish) — OYN
1277. [K] Choyxona Chinor: Shayxontohurdagi real joyga ko'chirilgan va eshigi real binoda — OYN (bajarildi)
1278. [K] Choyxona Chinor: ichkari rasmlari 1-10 baho (8 dan past bo'lsa tuzatish) — OYN
1279. [K] Osh markazi: Shayxontohurdagi real joyga ko'chirilgan va eshigi real binoda — OYN (bajarildi)
1280. [K] Osh markazi: ichkari rasmlari 1-10 baho (8 dan past bo'lsa tuzatish) — OYN
1281. [K] Kabobxona: Shayxontohurdagi real joyga ko'chirilgan va eshigi real binoda — OYN (bajarildi)
1282. [K] Kabobxona: ichkari rasmlari 1-10 baho (8 dan past bo'lsa tuzatish) — OYN
1283. [K] Fast-fud: Shayxontohurdagi real joyga ko'chirilgan va eshigi real binoda — OYN (bajarildi)
1284. [K] Fast-fud: ichkari rasmlari 1-10 baho (8 dan past bo'lsa tuzatish) — OYN
1285. [K] Tandir somsa: Shayxontohurdagi real joyga ko'chirilgan va eshigi real binoda — OYN (bajarildi)
1286. [K] Tandir somsa: ichkari rasmlari 1-10 baho (8 dan past bo'lsa tuzatish) — OYN
1287. [K] Pochta: Shayxontohurdagi real joyga ko'chirilgan va eshigi real binoda — OYN
1288. [K] Pochta: ichkari rasmlari 1-10 baho (8 dan past bo'lsa tuzatish) — OYN
1289. [K] Kasalxona: Shayxontohurdagi real joyga ko'chirilgan va eshigi real binoda — OYN
1290. [K] Kasalxona: ichkari rasmlari 1-10 baho (8 dan past bo'lsa tuzatish) — OYN
1291. [K] Militsiya bo'limi: Shayxontohurdagi real joyga ko'chirilgan va eshigi real binoda — OYN
1292. [K] Militsiya bo'limi: ichkari rasmlari 1-10 baho (8 dan past bo'lsa tuzatish) — OYN
1293. [K] Kiyim do'koni: Shayxontohurdagi real joyga ko'chirilgan va eshigi real binoda — OYN
1294. [K] Kiyim do'koni: ichkari rasmlari 1-10 baho (8 dan past bo'lsa tuzatish) — OYN
1295. [K] Sartaroshxona: Shayxontohurdagi real joyga ko'chirilgan va eshigi real binoda — OYN
1296. [K] Sartaroshxona: ichkari rasmlari 1-10 baho (8 dan past bo'lsa tuzatish) — OYN
1297. [K] Sport zali: Shayxontohurdagi real joyga ko'chirilgan va eshigi real binoda — OYN
1298. [K] Sport zali: ichkari rasmlari 1-10 baho (8 dan past bo'lsa tuzatish) — OYN
1299. [K] Kinoteatr: Shayxontohurdagi real joyga ko'chirilgan va eshigi real binoda — OYN
1300. [K] Kinoteatr: ichkari rasmlari 1-10 baho (8 dan past bo'lsa tuzatish) — OYN
1301. [K] Uy: Shayxontohurdagi real joyga ko'chirilgan va eshigi real binoda — OYN
1302. [K] Uy: ichkari rasmlari 1-10 baho (8 dan past bo'lsa tuzatish) — OYN
1303. [K] Chorsu bozori ichi: Shayxontohurdagi real joyga ko'chirilgan va eshigi real binoda — OYN
1304. [K] Chorsu bozori ichi: ichkari rasmlari 1-10 baho (8 dan past bo'lsa tuzatish) — OYN
1305. [K] Tandir non: Shayxontohurdagi real joyga ko'chirilgan va eshigi real binoda — OYN (bajarildi)
1306. [K] Tandir non: ichkari rasmlari 1-10 baho (8 dan past bo'lsa tuzatish) — OYN
1307. [K] Guzar choyxonasi: Shayxontohurdagi real joyga ko'chirilgan va eshigi real binoda — OYN
1308. [K] Guzar choyxonasi: ichkari rasmlari 1-10 baho (8 dan past bo'lsa tuzatish) — OYN
1309. [T] DXM ichida navbat tablosi raqami o'yinchi raqamidan o'tib ketsa qayta chaqirilmasligi — OYN
1310. [T] Kafeda o'tirgandan keyin turish tugmasi ishlamay qolishi — OYN
1311. [T] Interyerdan chiqqanda qahramon eshik oldida emas, boshqa joyda paydo bo'lishi — OYN
1312. [T] Interyerda vaqt to'xtab qolishi yoki juda tez o'tishi — OYN
1313. [T] Interyerda NPC lar ish vaqti tugagach ham qolib ketishi — OYN

## W. Yangi ichki joylar Shayxontohurda (har biri qadamma-qadam) (1314-1472, navbat 5)

1314. [Q] Bank filiali: tashqi ko'rinish va kirish eshigi real binoda — OYN
1315. [Q] Bank filiali: ichki xonalar va mebel — OYN
1316. [Q] Bank filiali: xodimlar ishi va navbat — OYN
1317. [Q] Bank filiali: qadamma-qadam xizmat jarayoni — OYN
1318. [Q] Bank filiali: narx, to'lov va telefonga chek — OYN
1319. [Q] Bank filiali: ish vaqti, yopiq holat va kamera burchaklari — OYN
1320. [Q] Dorixona: tashqi ko'rinish va kirish eshigi real binoda — OYN
1321. [Q] Dorixona: ichki xonalar va mebel — OYN
1322. [Q] Dorixona: xodimlar ishi va navbat — OYN
1323. [Q] Dorixona: qadamma-qadam xizmat jarayoni — OYN
1324. [Q] Dorixona: narx, to'lov va telefonga chek — OYN
1325. [Q] Dorixona: ish vaqti, yopiq holat va kamera burchaklari — OYN
1326. [Q] Supermarket: tashqi ko'rinish va kirish eshigi real binoda — OYN
1327. [Q] Supermarket: ichki xonalar va mebel — OYN
1328. [Q] Supermarket: xodimlar ishi va navbat — OYN
1329. [Q] Supermarket: qadamma-qadam xizmat jarayoni — OYN
1330. [Q] Supermarket: narx, to'lov va telefonga chek — OYN
1331. [Q] Supermarket: ish vaqti, yopiq holat va kamera burchaklari — OYN
1332. [Q] Benzin shoxobchasi do'koni: tashqi ko'rinish va kirish eshigi real binoda — OYN
1333. [Q] Benzin shoxobchasi do'koni: ichki xonalar va mebel — OYN
1334. [Q] Benzin shoxobchasi do'koni: xodimlar ishi va navbat — OYN
1335. [Q] Benzin shoxobchasi do'koni: qadamma-qadam xizmat jarayoni — OYN
1336. [Q] Benzin shoxobchasi do'koni: narx, to'lov va telefonga chek — OYN
1337. [Q] Benzin shoxobchasi do'koni: ish vaqti, yopiq holat va kamera burchaklari — OYN
1338. [Q] Avtosalon: tashqi ko'rinish va kirish eshigi real binoda — OYN
1339. [Q] Avtosalon: ichki xonalar va mebel — OYN
1340. [Q] Avtosalon: xodimlar ishi va navbat — OYN
1341. [Q] Avtosalon: qadamma-qadam xizmat jarayoni — OYN
1342. [Q] Avtosalon: narx, to'lov va telefonga chek — OYN
1343. [Q] Avtosalon: ish vaqti, yopiq holat va kamera burchaklari — OYN
1344. [Q] Avtobazar: tashqi ko'rinish va kirish eshigi real binoda — OYN
1345. [Q] Avtobazar: ichki xonalar va mebel — OYN
1346. [Q] Avtobazar: xodimlar ishi va navbat — OYN
1347. [Q] Avtobazar: qadamma-qadam xizmat jarayoni — OYN
1348. [Q] Avtobazar: narx, to'lov va telefonga chek — OYN
1349. [Q] Avtobazar: ish vaqti, yopiq holat va kamera burchaklari — OYN
1350. [Q] Hammom: tashqi ko'rinish va kirish eshigi real binoda — OYN
1351. [Q] Hammom: ichki xonalar va mebel — OYN
1352. [Q] Hammom: xodimlar ishi va navbat — OYN
1353. [Q] Hammom: qadamma-qadam xizmat jarayoni — OYN
1354. [Q] Hammom: narx, to'lov va telefonga chek — OYN
1355. [Q] Hammom: ish vaqti, yopiq holat va kamera burchaklari — OYN
1356. [Q] Mahalla masjidi: tashqi ko'rinish va kirish eshigi real binoda — OYN
1357. [Q] Mahalla masjidi: ichki xonalar va mebel — OYN
1358. [Q] Mahalla masjidi: xodimlar ishi va navbat — OYN
1359. [Q] Mahalla masjidi: qadamma-qadam xizmat jarayoni — OYN
1360. [Q] Mahalla masjidi: narx, to'lov va telefonga chek — OYN
1361. [Q] Mahalla masjidi: ish vaqti, yopiq holat va kamera burchaklari — OYN
1362. [Q] Mahalla fuqarolar yig'ini: tashqi ko'rinish va kirish eshigi real binoda — OYN
1363. [Q] Mahalla fuqarolar yig'ini: ichki xonalar va mebel — OYN
1364. [Q] Mahalla fuqarolar yig'ini: xodimlar ishi va navbat — OYN
1365. [Q] Mahalla fuqarolar yig'ini: qadamma-qadam xizmat jarayoni — OYN
1366. [Q] Mahalla fuqarolar yig'ini: narx, to'lov va telefonga chek — OYN
1367. [Q] Mahalla fuqarolar yig'ini: ish vaqti, yopiq holat va kamera burchaklari — OYN
1368. [Q] Notarius idorasi: tashqi ko'rinish va kirish eshigi real binoda — OYN
1369. [Q] Notarius idorasi: ichki xonalar va mebel — OYN
1370. [Q] Notarius idorasi: xodimlar ishi va navbat — OYN
1371. [Q] Notarius idorasi: qadamma-qadam xizmat jarayoni — OYN
1372. [Q] Notarius idorasi: narx, to'lov va telefonga chek — OYN
1373. [Q] Notarius idorasi: ish vaqti, yopiq holat va kamera burchaklari — OYN
1374. [Q] Soliq inspeksiyasi: tashqi ko'rinish va kirish eshigi real binoda — OYN
1375. [Q] Soliq inspeksiyasi: ichki xonalar va mebel — OYN
1376. [Q] Soliq inspeksiyasi: xodimlar ishi va navbat — OYN
1377. [Q] Soliq inspeksiyasi: qadamma-qadam xizmat jarayoni — OYN
1378. [Q] Soliq inspeksiyasi: narx, to'lov va telefonga chek — OYN
1379. [Q] Soliq inspeksiyasi: ish vaqti, yopiq holat va kamera burchaklari — OYN
1380. [Q] Migratsiya va propiska bo'limi: tashqi ko'rinish va kirish eshigi real binoda — OYN
1381. [Q] Migratsiya va propiska bo'limi: ichki xonalar va mebel — OYN
1382. [Q] Migratsiya va propiska bo'limi: xodimlar ishi va navbat — OYN
1383. [Q] Migratsiya va propiska bo'limi: qadamma-qadam xizmat jarayoni — OYN
1384. [Q] Migratsiya va propiska bo'limi: narx, to'lov va telefonga chek — OYN
1385. [Q] Migratsiya va propiska bo'limi: ish vaqti, yopiq holat va kamera burchaklari — OYN
1386. [Q] Ijara agentligi: tashqi ko'rinish va kirish eshigi real binoda — OYN
1387. [Q] Ijara agentligi: ichki xonalar va mebel — OYN
1388. [Q] Ijara agentligi: xodimlar ishi va navbat — OYN
1389. [Q] Ijara agentligi: qadamma-qadam xizmat jarayoni — OYN
1390. [Q] Ijara agentligi: narx, to'lov va telefonga chek — OYN
1391. [Q] Ijara agentligi: ish vaqti, yopiq holat va kamera burchaklari — OYN
1392. [Q] Kutubxona: tashqi ko'rinish va kirish eshigi real binoda — OYN
1393. [Q] Kutubxona: ichki xonalar va mebel — OYN
1394. [Q] Kutubxona: xodimlar ishi va navbat — OYN
1395. [Q] Kutubxona: qadamma-qadam xizmat jarayoni — OYN
1396. [Q] Kutubxona: narx, to'lov va telefonga chek — OYN
1397. [Q] Kutubxona: ish vaqti, yopiq holat va kamera burchaklari — OYN
1398. [Q] Telefon ta'mirlash ustaxonasi: tashqi ko'rinish va kirish eshigi real binoda — OYN
1399. [Q] Telefon ta'mirlash ustaxonasi: ichki xonalar va mebel — OYN
1400. [Q] Telefon ta'mirlash ustaxonasi: xodimlar ishi va navbat — OYN
1401. [Q] Telefon ta'mirlash ustaxonasi: qadamma-qadam xizmat jarayoni — OYN
1402. [Q] Telefon ta'mirlash ustaxonasi: narx, to'lov va telefonga chek — OYN
1403. [Q] Telefon ta'mirlash ustaxonasi: ish vaqti, yopiq holat va kamera burchaklari — OYN
1404. [Q] Mebel do'koni: tashqi ko'rinish va kirish eshigi real binoda — OYN
1405. [Q] Mebel do'koni: ichki xonalar va mebel — OYN
1406. [Q] Mebel do'koni: xodimlar ishi va navbat — OYN
1407. [Q] Mebel do'koni: qadamma-qadam xizmat jarayoni — OYN
1408. [Q] Mebel do'koni: narx, to'lov va telefonga chek — OYN
1409. [Q] Mebel do'koni: ish vaqti, yopiq holat va kamera burchaklari — OYN
1410. [Q] To'yxona: tashqi ko'rinish va kirish eshigi real binoda — OYN
1411. [Q] To'yxona: ichki xonalar va mebel — OYN
1412. [Q] To'yxona: xodimlar ishi va navbat — OYN
1413. [Q] To'yxona: qadamma-qadam xizmat jarayoni — OYN
1414. [Q] To'yxona: narx, to'lov va telefonga chek — OYN
1415. [Q] To'yxona: ish vaqti, yopiq holat va kamera burchaklari — OYN
1416. [Q] Restoran: tashqi ko'rinish va kirish eshigi real binoda — OYN
1417. [Q] Restoran: ichki xonalar va mebel — OYN
1418. [Q] Restoran: xodimlar ishi va navbat — OYN
1419. [Q] Restoran: qadamma-qadam xizmat jarayoni — OYN
1420. [Q] Restoran: narx, to'lov va telefonga chek — OYN
1421. [Q] Restoran: ish vaqti, yopiq holat va kamera burchaklari — OYN
1422. [Q] Qassob do'koni: tashqi ko'rinish va kirish eshigi real binoda — OYN
1423. [Q] Qassob do'koni: ichki xonalar va mebel — OYN
1424. [Q] Qassob do'koni: xodimlar ishi va navbat — OYN
1425. [Q] Qassob do'koni: qadamma-qadam xizmat jarayoni — OYN
1426. [Q] Qassob do'koni: narx, to'lov va telefonga chek — OYN
1427. [Q] Qassob do'koni: ish vaqti, yopiq holat va kamera burchaklari — OYN
1428. [Q] Atelye (tikuvchi): tashqi ko'rinish va kirish eshigi real binoda — OYN
1429. [Q] Atelye (tikuvchi): ichki xonalar va mebel — OYN
1430. [Q] Atelye (tikuvchi): xodimlar ishi va navbat — OYN
1431. [Q] Atelye (tikuvchi): qadamma-qadam xizmat jarayoni — OYN
1432. [Q] Atelye (tikuvchi): narx, to'lov va telefonga chek — OYN
1433. [Q] Atelye (tikuvchi): ish vaqti, yopiq holat va kamera burchaklari — OYN
1434. [Q] Gul do'koni: tashqi ko'rinish va kirish eshigi real binoda — OYN
1435. [Q] Gul do'koni: ichki xonalar va mebel — OYN
1436. [Q] Gul do'koni: xodimlar ishi va navbat — OYN
1437. [Q] Gul do'koni: qadamma-qadam xizmat jarayoni — OYN
1438. [Q] Gul do'koni: narx, to'lov va telefonga chek — OYN
1439. [Q] Gul do'koni: ish vaqti, yopiq holat va kamera burchaklari — OYN
1440. [Q] Fotostudiya: tashqi ko'rinish va kirish eshigi real binoda — OYN
1441. [Q] Fotostudiya: ichki xonalar va mebel — OYN
1442. [Q] Fotostudiya: xodimlar ishi va navbat — OYN
1443. [Q] Fotostudiya: qadamma-qadam xizmat jarayoni — OYN
1444. [Q] Fotostudiya: narx, to'lov va telefonga chek — OYN
1445. [Q] Fotostudiya: ish vaqti, yopiq holat va kamera burchaklari — OYN
1446. [Q] Bank: karta ochish (pasport, shartnoma, PIN tanlash), karta 3 kunda tayyor SMS — OYN
1447. [Q] Bank: kredit olish (daromad ma'lumotnomasi, oylik to'lov jadvali), pora yo'q — OYN
1448. [Q] Bank: bankomatdan pul yechish va hisob to'ldirish animatsiyasi — OYN
1449. [Q] Dorixona: retsept bilan dori olish, maslahat, arzonroq analog taklifi — OYN
1450. [Q] Supermarket: savat yoki aravacha, javondan olish, tarozida tortish, kassa, paket — OYN
1451. [Q] Avtosalon: mashina tanlash, test-drayv, shartnoma, kredit yoki naqd, raqam olish — OYN
1452. [Q] Avtobazar: sotuvchi bilan savdolashish, mashinani tekshirish (kapot, yurgan masofa), notariusda rasmiylashtirish — OYN
1453. [Q] Hammom: kassa, yechinish xonasi, bug' xonasi, dellak xizmati, choy — OYN
1454. [Q] Propiska: ariza, uy egasining roziligi, hujjatlar, muhr — keyin ishga kirish ochiladi — OYN
1455. [Q] Ijara agentligi: kvartira ko'rish (Shayxontohurda 3 variant), shartnoma, oldindan to'lov — OYN
1456. [Q] Kutubxona: a'zo bo'lish, kitob olish, o'qish zali (ko'nikma o'sishi) — OYN
1457. [Q] Telefon ta'mirlash: singan ekranni almashtirish, kutish, tayyor qo'ng'iroq — OYN
1458. [Q] To'yxona: mehmon bo'lib kirish (hikoya), stollar, karnay-surnay, raqs — OYN
1459. [Q] Restoran: band qilish, ofitsiant, menyu, hisob — OYN
1460. [Q] Atelye: kostyum buyurtma qilish (o'lcham olish), tayyor bo'lishini kutish — OYN
1461. [Q] Fotostudiya: hujjat uchun surat (DXM ga muqobil), oilaviy surat — OYN
1462. [Q] Mahalla masjidi: tahorat xonasi, namoz vaqtlari taxtasi, imom bilan suhbat (hikoya) — OYN
1463. [Q] Mahalla idorasi: ma'lumotnoma olish, mahalla raisi bilan uchrashuv (obro') — OYN
1464. [Q] Choyxona va guzar uchun "mahalla yangiliklari" — keksalar hikoya maslahatlari beradi — OYN
1465. [Q] Har ichki joyga o'z musiqa/ovoz fonini qo'shish (bank sokin, bozor shovqinli) — OYN
1466. [K] Har yangi ichki joyni "circle+E yo'q" qoidasi bo'yicha tekshirish ro'yxati — OYN
1467. [Q] Kompyuter klubi (qimorsiz): soatlik to'lov, o'yinlar, do'stlar — OYN
1468. [Q] Kir yuvish xizmati (prachechnaya) — OYN
1469. [Q] Kalit yasash ustaxonasi — OYN
1470. [Q] Poyabzal ta'miri — OYN
1471. [Q] Kulolchilik ustaxonasi (Baroqxon yonida) — o'zing idish yasash mini-o'yini — OYN
1472. [Q] Hunarmandlar do'koni: do'ppi, pichoq, atlas — OYN

## X. Hikoya boshlanishi (Shayxontohur ichida) (1473-1508, navbat 5)

1473. [Q] Hikoya rejasini (ochilish 1-16, missiya oqimi 17-35) Firdavsga qisqa ko'rinishda ko'rsatish — u hali javob bermagan — OYN
1474. [Q] Kirish sahnasi: viloyatdan avtobusda kelish, Shayxontohurga tushish (avtobus bosqichi bilan bog'liq) — OYN (bajarildi)
1475. [Q] Birinchi tun: qarindoshning uyi (Shayxontohur mahallasida) — tanishuv sahnasi — OYN
1476. [Q] Birinchi kun: piyoda, telefon eski, SIM yo'q — guzarda yo'l so'rash — OYN
1477. [Q] 1-missiya: DXM da ID karta olish (bor, Shayxontohurga ko'chirish) — OYN (qisman)
1478. [Q] 2-missiya: SIM karta (pasportdan keyin) — OYN
1479. [Q] 3-missiya: Chorsuda birinchi ish (yuk tashish yoki sotuvchiga yordam) — OYN
1480. [Q] 4-missiya: propiska va ijara kvartira topish — OYN
1481. [Q] 5-missiya: bank kartasi va birinchi maosh — OYN
1482. [Q] 6-missiya: avtomaktabga yozilish — OYN
1483. [Q] 7-missiya: guvohnoma imtihoni (nazariya, maydoncha, shahar) — OYN
1484. [Q] 8-missiya: birinchi mashina — maxsus, chiroyli sahna (kino kamera, musiqa) — OYN
1485. [Q] Har missiya boshida va oxirida qisqa kino sahna (letterbox, HUD yashirin) — OYN
1486. [Q] Hikoya qahramonlari: qarindosh (amaki), mahalla raisi, Chorsu sotuvchisi, avtomaktab ustozi, yangi do'st, raqib — OYN
1487. [Q] Har qahramonning o'z xarakteri, gapirish uslubi, hazili (ts-uzbek-writing qoidalari) — OYN
1488. [Q] Telefon SMS va qo'ng'iroqlari qadamlarni bog'laydi — OYN
1489. [Q] Birinchi 20 daqiqa softlocksiz — avtotest bilan — OYN
1490. [T] Mavjud story.gd missiyalarini Shayxontohur joylariga ko'chirish — OYN
1491. [T] Missiya belgilari play_rect tashqarisida qolib ketgan joylarni tuzatish — OYN
1492. [Q] Qiyinlik tanlovi: Mehmon / Toshkentlik / Haqiqiy hayot — OYN
1493. [Q] Kunlik maqsadlar ro'yxati (bugungi kundalik) — hikoyaga mos — OYN
1494. [Q] "Toshkentda kim bo'ldim" yakuniy natija ekrani (uzoq maqsad) — OYN
1495. [Q] Tanlovlarning oqibati: kimga yordam berganing keyin qaytib keladi — OYN
1496. [Q] Hikoyada halol va noqonuniy yo'l tanlovi (birinchi bor 4-5 missiyada) — OYN
1497. [Q] Sahnalarda ovozli gaplar (bepul TTS bilan o'zbekcha, sifat tekshirilgandan keyin) — OYN
1498. [Q] Subtitrlar (o'zbek, rus, ingliz) — OYN
1499. [Q] Sahnani o'tkazib yuborish tugmasi (Esc ushlab turish) — OYN
1500. [Q] Missiyani qayta boshlash nuqtalari (checkpoint) — OYN
1501. [Q] Kirish sahnasida Shayxontohur panoramasi (avtobus oynasidan) — OYN
1502. [Q] Qarindosh (amaki) bilan birinchi suhbat — o'yin maqsadlari tabiiy tushuntiriladi — OYN
1503. [Q] Birinchi kecha: uyquga yotish orqali saqlash va vaqt tushuntiriladi — OYN
1504. [Q] O'quv (tutorial) bosqichlari majburiy emas, o'yin ichida maslahat sifatida — OYN
1505. [Q] Hikoya bob nomlari va bob ekrani (kino uslubida) — OYN
1506. [T] Ochilish sahnasida qahramon boshlanish nuqtasi Shayxontohur ichida emas (eski Chilonzor) — ko'chirish — OYN
1507. [T] Hikoya missiyalari orasida telefon SMS kelmay qolishi (saqlash/yuklashdan keyin) — OYN
1508. [T] Missiya maqsad belgisi yopiq binoga ko'rsatishi (ish vaqti tashqarisida) — OYN

## Y. Missiyalar va ishlar (Shayxontohurda) (1509-1584, navbat 5)

1509. [Q] Chorsu: "Ziravor yetkazish" — 5 rastaga ziravor tarqatish, birida narx janjali — OYN
1510. [Q] Chorsu: "Yo'qolgan hamyon" — egasini topish (halol yo'l mukofoti) — OYN
1511. [Q] Chorsu: "Arava poygasi" — "Pasta!" deb arava bilan tovar tashish, vaqt — OYN
1512. [Q] Hazrati Imom: "Turistlarga gid" — 4 joyni ko'rsatish, savollarga javob — OYN
1513. [Q] Hazrati Imom: "Kitob ko'rgazmasi" — muzeyga kitob yetkazish, ehtiyotkorlik — OYN
1514. [Q] Taxtapul: "Eski usta" — darvoza ta'miri uchun usta topish — OYN
1515. [Q] Mahalla: "To'yga tayyorgarlik" — stol tashish, osh qozoni, karnaychilarni chaqirish — OYN
1516. [Q] Mahalla: "Hashar" — ariq tozalash, daraxt ekish (obro') — OYN
1517. [Q] Mahalla: "Qo'shni kampir" — dori olib kelish, choy ichish — OYN
1518. [Q] Mahalla: "Yo'qolgan mushuk" — tomlar ustidan qidirish — OYN
1519. [Q] Guzar: "Non yetkazish" — velosipedda tong saharda non tarqatish — OYN
1520. [Q] Choyxona: "Osh kuni" — oshpazga yordam (sabzi to'g'rash mini-o'yini) — OYN
1521. [Q] Avtomaktab: "Imtihon kuni" — asabiy ustoz, kutilmagan to'siq — OYN
1522. [Q] Taksi ishi: 10 ta yo'lovchi, har birining o'z hikoyasi — OYN
1523. [Q] Kuryer ishi: ovqat yetkazish, sovib qolmasin — OYN
1524. [Q] Quruvchi ishi: g'isht terish mini-o'yini (Shayxontohurdagi qurilish) — OYN
1525. [Q] Bozor sotuvchisi ishi: rasta ijarasi, tovar olish, sotish, savdolashish — OYN
1526. [Q] Oshpaz ishi: osh markazida shogird bo'lish — OYN
1527. [Q] Sartarosh ishi: mijozlar soch turmagini tanlaydi — OYN
1528. [Q] Usta ishi: konditsioner, kran ta'miri qo'ng'iroq bo'yicha — OYN
1529. [Q] Ofis xodimi ishi: ish suhbati, kiyim talabi, kunlik vazifalar — OYN
1530. [Q] Har ishda daraja va ko'nikmalar (roadmap 69 bor) — yangi ishlarga — OYN
1531. [Q] Ish jadvali (bor): kechiksang oylik kamayadi — OYN (qisman)
1532. [Q] Tasodifiy ko'cha voqealari: avariyaga yordam, adashgan bola, yo'l so'ragan turist — OYN
1533. [Q] Mahalla obro'si: yaxshi ishlar → mahallada salomlashish, chegirma — OYN
1534. [Q] Yashirin missiyalar (bor) — Shayxontohurda yangilari: eski xarita, tom ustidagi kaptarboz — OYN (qisman)
1535. [Q] Kollektsiya: Shayxontohur eski eshiklari suratlari (telefon kamerasi bilan) — OYN
1536. [Q] Kollektsiya: 20 ta naqsh topish (girih) — OYN
1537. [Q] Mini-o'yin: nard (choyxonada, pulsiz — qimor yo'q) — OYN
1538. [Q] Mini-o'yin: shaxmat keksalar bilan — OYN
1539. [Q] Mini-o'yin: kaptar uchirish — OYN
1540. [Q] Missiya bahosi (yulduzlar) va qayta o'ynash — OYN
1541. [T] Missiyada ketma-ketlik buzilsa (NPC yo'qolsa) qayta paydo qilish — softlock yo'q — OYN
1542. [K] Har missiyani avtotestda boshdan oxirigacha o'ynash (bot) — OYN
1543. [Q] Taksichi: ish joyi real modellashtirilgan — OYN
1544. [Q] Taksichi: ishga kirish suhbati va hujjatlar — OYN
1545. [Q] Taksichi: kunlik vazifa mini-o'yini — OYN
1546. [Q] Taksichi: daraja, maosh va ko'nikma oshishi — OYN
1547. [Q] Kuryer: ish joyi real modellashtirilgan — OYN
1548. [Q] Kuryer: ishga kirish suhbati va hujjatlar — OYN
1549. [Q] Kuryer: kunlik vazifa mini-o'yini — OYN
1550. [Q] Kuryer: daraja, maosh va ko'nikma oshishi — OYN
1551. [Q] Quruvchi: ish joyi real modellashtirilgan — OYN
1552. [Q] Quruvchi: ishga kirish suhbati va hujjatlar — OYN
1553. [Q] Quruvchi: kunlik vazifa mini-o'yini — OYN
1554. [Q] Quruvchi: daraja, maosh va ko'nikma oshishi — OYN
1555. [Q] Bozor sotuvchisi: ish joyi real modellashtirilgan — OYN
1556. [Q] Bozor sotuvchisi: ishga kirish suhbati va hujjatlar — OYN
1557. [Q] Bozor sotuvchisi: kunlik vazifa mini-o'yini — OYN
1558. [Q] Bozor sotuvchisi: daraja, maosh va ko'nikma oshishi — OYN
1559. [Q] Oshpaz: ish joyi real modellashtirilgan — OYN
1560. [Q] Oshpaz: ishga kirish suhbati va hujjatlar — OYN
1561. [Q] Oshpaz: kunlik vazifa mini-o'yini — OYN
1562. [Q] Oshpaz: daraja, maosh va ko'nikma oshishi — OYN
1563. [Q] Sartarosh: ish joyi real modellashtirilgan — OYN
1564. [Q] Sartarosh: ishga kirish suhbati va hujjatlar — OYN
1565. [Q] Sartarosh: kunlik vazifa mini-o'yini — OYN
1566. [Q] Sartarosh: daraja, maosh va ko'nikma oshishi — OYN
1567. [Q] Usta: ish joyi real modellashtirilgan — OYN
1568. [Q] Usta: ishga kirish suhbati va hujjatlar — OYN
1569. [Q] Usta: kunlik vazifa mini-o'yini — OYN
1570. [Q] Usta: daraja, maosh va ko'nikma oshishi — OYN
1571. [Q] Ofis xodimi: ish joyi real modellashtirilgan — OYN
1572. [Q] Ofis xodimi: ishga kirish suhbati va hujjatlar — OYN
1573. [Q] Ofis xodimi: kunlik vazifa mini-o'yini — OYN
1574. [Q] Ofis xodimi: daraja, maosh va ko'nikma oshishi — OYN
1575. [Q] Shayxontohur bo'ylab "Eski shahar sirlari" — 5 qismli yashirin hikoya (tarixiy joylar orqali) — OYN
1576. [Q] "Choyxona do'sti" — bitta keksa bilan har kuni shaxmat, yutsang hikoya ochiladi — OYN
1577. [Q] "Bozordagi raqib" — sotuvchi sizning rastangizga xalaqit beradi, halol yo'l bilan yengish — OYN
1578. [Q] "Tungi non" — tunda novvoyxonada ishlab, saharda non tarqatish — OYN
1579. [Q] "To'y mashinasi" — to'y kortejida haydovchi bo'lish, vaqtida yetkazish — OYN
1580. [Q] "Yo'qolgan bola" — Chorsuda adashgan bolani ota-onasiga topish — OYN
1581. [Q] "Qishki gaz" — qo'shnining gazi o'chgan, ustani topish — OYN
1582. [Q] "Kanal qutqaruvi" — Bo'zsuvga tushib ketgan mushukni olish — OYN
1583. [Q] "Turist yo'lda" — chet ellik turistga Hazrati Imomga yo'l ko'rsatish (ingliz tilida bir-ikki so'z) — OYN
1584. [Q] "Birinchi maosh" — oilaga sovg'a olib, viloyatga yuborish (pochta orqali) — OYN

## Z. Kundalik hayot va uy (1585-1615, navbat 6)

1585. [Q] Ehtiyojlar: ochlik, chanqoq, charchoq, gigiyena, kayfiyat — HUD halqalari bilan — OYN
1586. [Q] Uyda dush (vannaxonaga kirib), suv isitgich, sovun — OYN
1587. [Q] Uyda ovqat pishirish: muzlatgichdan mahsulot, plita, qozon — retsept bilan — OYN
1588. [Q] Uyda stolga o'tirib ovqatlanish — OYN
1589. [Q] Uyda uxlash: yotoq, budilnik, vaqt o'tishi — OYN
1590. [Q] Uyda kir yuvish mashinasi va kir yoyish — OYN (bajarildi)
1591. [Q] Uyni tozalash (chang, idish) — kayfiyatga ta'sir — OYN
1592. [Q] Mebel sotib olish va joylashtirish (mebel do'konidan yetkazib berish) — OYN
1593. [Q] Kommunal to'lovlar: gaz, elektr, suv — kvitansiya pochta qutisida, to'lash ilova yoki pochtada — OYN
1594. [Q] Ijara to'lovi har oy, uy egasi qo'ng'iroq qiladi — OYN
1595. [Q] Narxlar o'zgarishi (bozor narxlari, roadmap 50 qisman) — fasl bo'yicha — OYN
1596. [Q] Jamg'arma va bank omonati — OYN
1597. [Q] Kredit to'lovi kechiksa jarima va SMS — OYN
1598. [Q] Ovqatlar ta'siri (bor): osh kuch beradi, somsa tez to'ydiradi — OYN (qisman)
1599. [Q] Kasallik: shamollash (qishda), dorixona, kasalxona — OYN
1600. [Q] Sog'liq: jarohatdan keyin tuzalish vaqti — OYN
1601. [Q] Uy hayvoni (roadmap 90 qisman): mushuk yoki it, ovqat, veterinar — OYN
1602. [Q] Qo'shnilar: salom, yordam so'rash, ziyofatga chaqirish — OYN
1603. [Q] Oila: ota-onaga qo'ng'iroq (bor), viloyatga pul yuborish — OYN (qisman)
1604. [Q] Do'stlar: birga choyxona, futbol — OYN
1605. [Q] Sovchilik va to'y (oflayn hikoya sifatida) — juda keyin — OYN
1606. [Q] Kiyimlar iflos bo'ladi, yuvish kerak — OYN
1607. [Q] Soch o'sadi, sartaroshga borish kerak — OYN
1608. [Q] Kun tartibi: ertalab nonushta, ishga, kechqurun dam olish — tavsiya — OYN
1609. [Q] Uyga mehmon kelishi (choy, dasturxon yozish) — OYN
1610. [Q] Uy ichi kamerasi: tor xonalarda yaxshi burchak — OYN
1611. [Q] Bozordan mahsulot olib uyda ovqat qilish arzonroq (kafe qimmat) — OYN
1612. [Q] Oshxonada retseptlar kitobi: osh, sho'rva, manti, lag'mon — OYN
1613. [Q] Ovqat pishirish mini-o'yini (vaqt va masalliq) — OYN
1614. [Q] Uyda choy damlash (choynak, piyola) — OYN
1615. [Q] Ertalab nonushta qilmasa kayfiyat tushadi — OYN

## AA. Telefon (1616-1653, navbat 6)

1616. [Q] Telefon dizayni: haqiqiy smartfon, o'z ikonkalarimiz (bor) — hamma ilovalar bir uslubda — OYN (qisman)
1617. [Q] Qo'ng'iroqlar: kontaktlar, kiruvchi qo'ng'iroq ekrani, rad etish — OYN
1618. [Q] SMS: banklar, DXM, operator, do'stlar — o'qilmagan belgisi — OYN
1619. [Q] Messenjer guruhlari: mahalla guruhi, oila guruhi, ish guruhi (kulgili xabarlar) — OYN
1620. [Q] Bank ilovasi: balans, o'tkazmalar (bor), kommunal to'lov, tarix — OYN (qisman)
1621. [Q] Taksi ilovasi (bor) — haydovchi kelayotgani xaritada — OYN (qisman)
1622. [Q] Ovqat yetkazish ilovasi (bor) — kuryer haqiqiy keladi (eshikni taqillatadi) — OYN (qisman)
1623. [Q] Xarita va GPS: o'zbekcha ovozli yo'nalish (bepul TTS) — OYN
1624. [Q] Kamera va galereya: suratga olish, saqlash (fotorejim bilan) — OYN
1625. [Q] Musiqa pleyer: o'z musiqalarimiz — OYN
1626. [Q] Ob-havo ilovasi — OYN
1627. [Q] Yangiliklar ilovasi: o'yindagi voqealar (avariyalar, bayramlar, sizning ishlaringiz) — OYN
1628. [Q] Hujjatlar bo'limi (bor): ID karta, guvohnoma, SIM, bank kartasi, propiska — OYN (qisman)
1629. [Q] Ijtimoiy tarmoq (bor): postlar, layklar — Shayxontohur joylaridan suratlar — OYN (qisman)
1630. [Q] Ish qidirish ilovasi: vakansiyalar, suhbatga yozilish — OYN
1631. [Q] Uy-joy ilovasi: ijaraga e'lonlar — OYN
1632. [Q] Mashina sotish ilovasi: e'lonlar, qo'ng'iroq, uchrashuv — OYN
1633. [Q] Eslatmalar: missiya qadamlari, xarid ro'yxati — OYN
1634. [Q] Soat va budilnik — OYN
1635. [Q] Sozlamalar: rinton, fon rasmi, ovoz — OYN
1636. [Q] Telefon zaryadi: tugasa ishlamaydi, uyda yoki kafeda zaryadlash — OYN
1637. [Q] Telefonni yo'qotish yoki sindirish (ta'mirga berish) — OYN
1638. [Q] Telefon ochiqligida yurish mumkin (sekin), haydashda xavfli (YPX jarima) — OYN
1639. [Q] Telefon animatsiyasi: qo'lga olish, ekran o'yinchi qo'lida — OYN
1640. [T] Telefon ekrani ochilganda HUD bilan ustma-ust tushishi — OYN
1641. [T] Telefonda uzun matnlar sig'masligi — OYN
1642. [Q] Telefon mini-o'yinlari (bor) — qimorsiz — OYN (qisman)
1643. [Q] Kalendar ilovasi: bayramlar, ish jadvali, to'lovlar — OYN
1644. [Q] Kontaktga ism berish va o'chirish — OYN
1645. [Q] Ovozli xabarlar messenjerda (qisqa) — OYN
1646. [Q] Telefon qulf ekrani: vaqt, bildirishnomalar — OYN
1647. [Q] Telefonda mashina kaliti ilovasi (signalizatsiya, eshik qulfi) — OYN
1648. [Q] Navigatorda "uyga" tugmasi — OYN
1649. [Q] Telefonda Shayxontohur "Shahar qo'llanmasi": tarixiy joylar, ish vaqtlari, kashf qilish — OYN
1650. [Q] Telefon ilovalari ochilish tezligi 0.2 s, qotishsiz — OYN
1651. [Q] Telefon fon rasmlari: Shayxontohur suratlari (o'yinchi o'zi olgan) — OYN
1652. [T] Telefon ochiq holda missiya sahnasi boshlansa telefon yopilmasligi — OYN
1653. [T] SMS lar tartibi saqlashdan keyin aralashib ketishi — OYN

## AB. HUD va menyular (1654-1693, navbat 6)

1654. [Z] Ko'k lavha HUD maslahatlarining qolgan todo/part bandlari (36-37, 44-45, 77-78, 88-90, 106, 127, 132-133, 138-140, 145, 147, 151-152, 155, 166, 168-169, 173, 181, 183, 185, 188, 194, 199) — OYN (qisman)
1655. [Q] Yangi UI prototipini (PR 41 blueprint) o'yinga asosiy uslub qilib kiritish, Ko'k lavha sozlamada qoladi — OYN
1656. [Q] Asosiy menyu: jonli fon (Shayxontohur uchishi), logotip animatsiyasi — OYN
1657. [Q] Logotipdagi Chevrolet/Malibu belgilarini olib tashlash (do'kondan oldin shart) — OYN
1658. [Q] Saqlash slotlari 10 ta, har birida rasm, joy, vaqt — OYN
1659. [Q] Pauza menyusi: orqa fon xira, xarita, missiyalar, telefon, sozlamalar — OYN
1660. [Q] Yuklash ekrani: Shayxontohur rasmlari va maslahatlar (o'zbekcha) — OYN
1661. [Q] M-xarita: 3D rejim, kashf qilish %, kollektsiyalar, radarlardan qochish yo'li, metro/piyoda yo'nalish — OYN
1662. [Q] M-xaritada faqat Shayxontohur (qolgani qorong'i), chegara chizig'i — OYN
1663. [Q] Mini-xarita yumaloq, pastki chapda, sog'liq va ehtiyoj halqalari — OYN
1664. [Q] Pul va soat yuqori o'ngda, spidometr pastki o'ngda (mashinada) — OYN
1665. [Q] Bildirishnomalar bir-birining ustiga chiqmasin (navbat) — OYN
1666. [Q] HUD kerak bo'lmaganda yashirinadi (piyoda turganda, sahnada) — OYN
1667. [Q] Missiya matni qisqa, yuqori chapda — OYN
1668. [Q] Kreditlar ekrani: barcha asset mualliflari, OSM, shriftlar — OYN
1669. [Q] Statistika ekrani: yurgan masofa, ishlagan pul, missiyalar — OYN
1670. [Q] Yutuqlar ekrani (bor) — Shayxontohurga mos yangilari — OYN (qisman)
1671. [Q] Boshqaruv sozlamalari: tugmalarni qayta tayinlash — OYN
1672. [Q] Gamepad uchun HUD ikonkalari (tugma belgilari almashadi) — OYN
1673. [Q] Ikonkalar "yorliqlarni ko'rsatish" sozlamasi — OYN
1674. [Q] Esc doim orqaga qaytaradi — hamma oynalarda tekshirish — OYN
1675. [Q] 0.2 s animatsiyalar, tugma ovozlari — OYN
1676. [T] Turli o'lchamli ekranlarda UI chekkadan chiqib ketishi — OYN
1677. [T] Ba'zi oynalarda sichqoncha va klaviatura fokusi yo'qolishi — OYN
1678. [K] Har ekran rasmi production/qa/evidence ga (UI qoidasi) — OYN
1679. [Q] Birinchi ochilishda til tanlash ekrani (o'zbek, rus, ingliz) — OYN
1680. [Q] Bosh menyuda "Davom etish" eng so'nggi saqlashdan — OYN
1681. [Q] Yuklash ekranida Shayxontohur haqidagi qiziq faktlar (haqiqiy, tekshirilgan) — OYN
1682. [Q] Pauza menyusida aylanuvchi 3D maketi (bor) — Shayxontohur maketi — OYN (qisman)
1683. [Q] Missiyaga kirish "film sarlavhasi" (bor) — barcha yangi missiyalarga — OYN (qisman)
1684. [Q] HUD da yo'l nomi va tezlik cheklovi (mashinada) — OYN
1685. [Q] HUD da ob-havo va harorat (kichik) — OYN
1686. [Q] Interaksiya ko'rsatkichi: "circle" emas, kichik matn yoki ikonka obyekt yonida — OYN
1687. [Q] Sozlamalar menyusi bo'limlari: Grafika, Ovoz, Boshqaruv, Haydash, Til, Qulaylik, HUD — OYN
1688. [Q] Har sozlama yonida qisqa tushuntirish (o'zbekcha) — OYN
1689. [Q] "Standart holatga qaytarish" tugmasi har bo'limda — OYN
1690. [Q] Bosh menyudan "Yangiliklar" (versiya yozuvlari) oynasi — OYN
1691. [T] HUD da pul o'zgarganda animatsiya ikki marta chiqishi — OYN
1692. [T] M-xarita yopilganda kamera bir lahza noto'g'ri joyda — OYN
1693. [T] Pauza menyusidan chiqqanda tugma bosilgan holatda qolishi (qahramon yuguradi) — OYN

## AC. Ovoz va musiqa (1694-1766, navbat 6)

1694. [Q] Har ko'cha turiga o'z ovoz foni: prospekt shovqini, mahalla jimligi, bozor (Chorsu), masjid hovlisi — OYN
1695. [Q] Azon besh vaqt, haqiqiy namoz vaqti bo'yicha, uzoqlik bilan so'nadi — OYN
1696. [Q] Qadam tovushlari yuza bo'yicha: asfalt, tosh, tuproq, yog'och, gilam, marmar — OYN
1697. [Q] Mashina dvigateli RPM va uzatma bilan (bor sintez) — har modelga o'z ovozi — OYN (qisman)
1698. [Q] Eshik ovozlari: mashina, uy, do'kon (qo'ng'iroqcha) — OYN
1699. [Q] Shina ovozlari: chiyillash, tosh yo'l, ko'lmak — OYN
1700. [Q] Urilish ovozlari: yengil, og'ir, oyna sinishi — OYN
1701. [Q] Signal ovozlari har mashinaga har xil — OYN
1702. [Q] Avtobus va metro ovozlari (L, M guruhlari bilan) — OYN
1703. [Q] Odamlar ovozi: o'zbekcha/ruscha shivir-shivir, bozor qichqiriqlari — OYN
1704. [Q] Bolalar o'yini ovozi maktab va hovlilardan — OYN
1705. [Q] Tandir va choyxona ovozi (samovar, piyola) — OYN
1706. [Q] Itlar hurishi tunda, xo'rozlar tongda (roadmap 359 qisman) — OYN
1707. [Q] Chigirtka yozda, qor g'ichirlashi qishda — OYN
1708. [Q] Yomg'ir va shamol ovozlari, tomga tushgan yomg'ir — OYN
1709. [Q] Derazalardan TV va oshxona ovozi kechqurun (42-band) — OYN
1710. [Q] To'y ovozi: karnay-surnay, doira, qo'shiq — OYN
1711. [Q] Radio stansiyalari (bor) — o'z musiqalarimiz, DJ gaplari o'zbekcha — OYN (qisman)
1712. [Q] Vaziyatga mos musiqa (bor) — missiya, ta'qib, tinch sayr — OYN (qisman)
1713. [Q] Menyu va UI ovozlari (tugma, ochilish, xato) — OYN
1714. [Q] Ovoz kanallari: musiqa, effektlar, shahar, ovoz, UI — alohida slayderlar — OYN
1715. [Q] Dialog paytida musiqa pasayadi (ducking) — OYN
1716. [Q] Masofa bilan so'nish va devorlar orqasida bo'g'iq ovoz — OYN
1717. [Q] Ichki joylarda aks-sado (reverb) xona o'lchamiga qarab — OYN
1718. [K] Ovoz balansi testi: hech narsa juda baland emas (LUFS o'lchov) — OYN
1719. [T] Bir vaqtda juda ko'p bir xil ovoz (masalan 20 ta signal) — chegaralash — OYN
1720. [T] Ba'zi ovozlar keskin uzilishi (fade yo'q) — OYN
1721. [Q] Chorsu bozori: kunduzgi ovoz foni — OYN
1722. [Q] Chorsu bozori: tungi ovoz foni — OYN
1723. [Q] Chorsu bozori: yomg'ir paytidagi ovoz foni — OYN
1724. [Q] Hazrati Imom maydoni: kunduzgi ovoz foni — OYN
1725. [Q] Hazrati Imom maydoni: tungi ovoz foni — OYN
1726. [Q] Hazrati Imom maydoni: yomg'ir paytidagi ovoz foni — OYN
1727. [Q] Navoiy ko'chasi: kunduzgi ovoz foni — OYN
1728. [Q] Navoiy ko'chasi: tungi ovoz foni — OYN
1729. [Q] Navoiy ko'chasi: yomg'ir paytidagi ovoz foni — OYN
1730. [Q] Mahalla ko'chasi: kunduzgi ovoz foni — OYN
1731. [Q] Mahalla ko'chasi: tungi ovoz foni — OYN
1732. [Q] Mahalla ko'chasi: yomg'ir paytidagi ovoz foni — OYN
1733. [Q] Bo'zsuv kanali bo'yi: kunduzgi ovoz foni — OYN
1734. [Q] Bo'zsuv kanali bo'yi: tungi ovoz foni — OYN
1735. [Q] Bo'zsuv kanali bo'yi: yomg'ir paytidagi ovoz foni — OYN
1736. [Q] Metro bekati: kunduzgi ovoz foni — OYN
1737. [Q] Metro bekati: tungi ovoz foni — OYN
1738. [Q] Metro bekati: yomg'ir paytidagi ovoz foni — OYN
1739. [Q] Neksus: dvigatel salt va tezlanish ovozi — OYN
1740. [Q] Neksus: eshik, signal va povorotnik ovozi — OYN
1741. [Q] Neksus: salon ichidan bo'g'iq ovoz — OYN
1742. [Q] Damoq: dvigatel salt va tezlanish ovozi — OYN
1743. [Q] Damoq: eshik, signal va povorotnik ovozi — OYN
1744. [Q] Damoq: salon ichidan bo'g'iq ovoz — OYN
1745. [Q] Matis: dvigatel salt va tezlanish ovozi — OYN
1746. [Q] Matis: eshik, signal va povorotnik ovozi — OYN
1747. [Q] Matis: salon ichidan bo'g'iq ovoz — OYN
1748. [Q] Uchqun: dvigatel salt va tezlanish ovozi — OYN
1749. [Q] Uchqun: eshik, signal va povorotnik ovozi — OYN
1750. [Q] Uchqun: salon ichidan bo'g'iq ovoz — OYN
1751. [Q] Lochin: dvigatel salt va tezlanish ovozi — OYN
1752. [Q] Lochin: eshik, signal va povorotnik ovozi — OYN
1753. [Q] Lochin: salon ichidan bo'g'iq ovoz — OYN
1754. [Q] Kobra: dvigatel salt va tezlanish ovozi — OYN
1755. [Q] Kobra: eshik, signal va povorotnik ovozi — OYN
1756. [Q] Kobra: salon ichidan bo'g'iq ovoz — OYN
1757. [Q] Oqqush: dvigatel salt va tezlanish ovozi — OYN
1758. [Q] Oqqush: eshik, signal va povorotnik ovozi — OYN
1759. [Q] Oqqush: salon ichidan bo'g'iq ovoz — OYN
1760. [Q] Musiqa: o'zimiz yaratgan 20 ta trek (estrada, maqom ruhida, elektron) — litsenziya toza — OYN
1761. [Q] Radio DJ gaplari bepul TTS bilan (sifat tekshiruvi) — OYN
1762. [Q] Choyxona ichida eski magnitofondan maqom ovozi — OYN
1763. [Q] To'y musiqasi o'zimiz yaratgan (karnay-surnay, doira) — OYN
1764. [T] Ichki joyga kirganda ko'cha ovozi to'liq o'chmasligi — OYN
1765. [T] Radio mashinadan tushganda ham eshitilib turishi — OYN
1766. [T] Azon va musiqa bir vaqtda baland chalinishi — azonda musiqa pasaysin — OYN

## AD. Militsiya va jinoyat yo'li (1767-1786, navbat 6)

1767. [Q] Qidiruv darajasi 1-5 (bor) — Shayxontohur ko'chalarida ta'qib marshrutlari — OYN (qisman)
1768. [Q] Ta'qibda yo'l to'sish (bor) — tor ko'chalarda realistik — OYN (qisman)
1769. [Q] Yashirinish (bor): hovlilar, tor yo'laklar — OYN (qisman)
1770. [Q] Hibsga olish sahnasi: kishan, mashinaga o'tqazish, bo'limga — OYN
1771. [Q] Tergov xonasi: savol-javob, tanlovlar — OYN
1772. [Q] Sud: zal, sudya, advokat, hukm (jarima, shartli, qamoq) — OYN
1773. [Q] Qamoqxona (bor): kun tartibi, qochish (ixtiyoriy) — OYN (qisman)
1774. [Q] Jinoyat yo'li hikoyasi: o'z xo'jayinlari (bor), qaytib halol yo'lga o'tish imkoni — OYN (qisman)
1775. [Q] Mashina o'g'irlash 1-30 (driving thread) — signalizatsiya, kalitsiz o't oldirish mini-o'yini — OYN
1776. [Q] Militsiya bo'lib o'ynash (bor) — Shayxontohurda patrul missiyalari — OYN (qisman)
1777. [Q] Qurolli militsiya (roadmap 20) — faqat og'ir jinoyatda, kam — OYN
1778. [Q] Pora yo'q, qimor yo'q — har yangi jinoyat missiyasida tekshirish — OYN
1779. [Q] Guvohlar militsiyaga qo'ng'iroq qiladi (telefon bilan) — OYN
1780. [Q] Jinoyat obro'ga ta'sir: mahallada sizdan qochishadi — OYN
1781. [T] Ta'qibda militsiya mashinalari devorga kirib qolishi — OYN
1782. [Q] Jinoyat yo'lida birinchi qadam ixtiyoriy va aniq ogohlantirilgan — OYN
1783. [Q] Halol yo'lda qolganlar uchun alohida mukofotlar (obro', ishonch) — OYN
1784. [Q] Militsiyaga ishga kirish (bor) — Shayxontohur bo'limida — OYN (qisman)
1785. [T] Qidiruv yulduzi sababsiz chiqishi (tasodifan NPC ga tegib ketganda) — OYN
1786. [T] Militsiya o'yinchini ichki joy ichida ham ta'qib qila boshlashi — OYN

## AE. Til va matnlar (1787-1796, navbat 6)

1787. [Q] Barcha yangi matnlar o'zbek lotin, tabiiy, hazil bilan (ts-uzbek-writing) — OYN
1788. [Q] Rus tili tarjimasi (lang.gd) — yangi matnlarni qo'shish — OYN
1789. [Q] Ingliz tili tarjimasi — OYN
1790. [Q] Kirill yozuvidagi eski lavhalar (ko'cha muhiti uchun) — OYN
1791. [Q] NPC gaplari bazasi: 500+ qisqa gap vaziyatlar bo'yicha — OYN
1792. [Q] Ovozli gaplar: bepul TTS (Kokoro/VoxCPM) o'zbek sifati tekshiruvi; yaxshi bo'lmasa Firdavsdan pullik variant so'rash — OYN
1793. [T] Matnlardagi imlo xatolari va o' / g' harflari (ʻ belgisi bir xil) — OYN
1794. [T] Uzun ruscha matnlar tugmalardan chiqib ketishi — OYN
1795. [K] Barcha ekranlarni 3 tilda rasmga olish — OYN
1796. [Q] Shriftda o'zbek harflari (oʻ gʻ) to'g'ri ko'rinishi barcha o'lchamlarda — OYN

## AF. Sozlamalar, saqlash, yangilovchi, xavfsizlik (1797-1817, navbat 6)

1797. [Q] Sozlamalar: sifat oldindan tanlovlari, slayderlar, FPS cheklovi, VSync (bor) — yangi parametrlar — OYN (qisman)
1798. [Q] Sozlamalarni o'zgartirganda jonli ko'rinish (oldin/keyin) — OYN
1799. [Q] Qulaylik: subtitr o'lchami, rang ko'rlik rejimi, kamera tebranishini o'chirish — OYN
1800. [Q] Saqlash fayllari tekshiriladi, ixtiyoriy resurs yuklanmaydi (bor) — yangi maydonlar bilan — OYN (qisman)
1801. [Q] Eski versiya saqlashlarini yangi versiyaga ko'chirish (migratsiya) — Shayxontohurga o'tish bilan — OYN
1802. [Q] Yangilovchi: imzolangan manifest, eski versiyaga qaytmaslik (bor) — har relizda tekshirish — OYN (qisman)
1803. [Q] Yangilanish yozuvlari o'zbekcha, qisqa — OYN
1804. [Q] Yangilovchi yuklash 100 MB dan kichik zip (GitHub limiti) — OYN (bajarildi)
1805. [Q] Sentry: shaxsiy ma'lumot yo'q (bor) — yangi maydonlarni tekshirish — OYN (qisman)
1806. [Q] Crash hisobotida qurilma ma'lumoti (GPU, RAM) — ism yo'q — OYN
1807. [T] Sozlama saqlanmay qolishi (ba'zi slayderlar) — OYN
1808. [T] Saqlash slotini o'chirish tasdiqsiz — OYN
1809. [K] Saqlash → yopish → yuklash testi har relizda — OYN
1810. [Q] Yangilanish mavjud bo'lsa bosh menyuda belgi va bir tugma bilan yangilash (bor) — tekshirish — OYN (qisman)
1811. [Q] Yangilanishdan keyin "nima yangi" oynasi bir marta — OYN
1812. [Q] Yangilanish yuklanmay qolsa (internet uzildi) davom ettirish — OYN
1813. [Q] Saqlash fayli buzilgan bo'lsa zaxira nusxadan tiklash — OYN
1814. [Q] Avtosaqlash har 5 daqiqa va muhim qadamlardan keyin — OYN
1815. [T] Saqlashdan keyin ob-havo va vaqt to'g'ri tiklanmasligi — OYN
1816. [T] Yuklangandan keyin mashina havoda yoki bino ichida paydo bo'lishi — OYN
1817. [T] Sozlamada til almashtirganda ba'zi matnlar eski tilda qolishi — OYN

## AG. Test va QA avtomatika (1818-1845, navbat 1)

1818. [Q] CI: har PR da exe eksport + avtotest + birinchi 20 daqiqa hikoya boti — OYN
1819. [Q] Rasm turi (screenshot tour): haydovchi, piyoda, yon, osmondan — Shayxontohurning 30 nuqtasi — OYN
1820. [Q] Rasmlarni oldingi versiya bilan solishtirish (pixel farq) va hisobot — OYN
1821. [Q] Uchib turgan/botgan obyektlarni topuvchi avtomatik test (raycast pastga) — OYN
1822. [Q] Kolliziyasiz devorlarni topuvchi test — OYN
1823. [Q] Missiya boti: har missiyani o'ynab chiqadi — OYN
1824. [Q] Ichki joylar boti: har joyga kirib, xizmat oladi, chiqadi — OYN
1825. [Q] Tezlik turi: hitch hisoboti PR izohiga — OYN
1826. [Q] Xotira turi: 30 daqiqa soak test — OYN
1827. [Q] Ovoz testi: LUFS va eng baland ovoz — OYN
1828. [Q] Til testi: tarjima kalitlari yetishmasligi — OYN
1829. [Q] Saqlash testi: har saqlash maydoni yuklanadi — OYN
1830. [Q] Yangilovchi testi: eski versiyadan yangiga yangilanish — OYN
1831. [K] production/qa/ da har reliz uchun QA hisoboti — OYN
1832. [K] QA hisoboti 11-73 (qayta tekshirilmagan 63 band) — qayta tekshirish — OYN
1833. [Q] Har relizdan oldin "first 20 minutes" videosi o'rniga rasmlar ketma-ketligi (avtomatik) — OYN
1834. [Q] Test natijalari bir sahifada (QA dashboard) — production/qa/latest.md — OYN
1835. [Q] Har yangi joy uchun avtomatik "kirish-chiqish" testi — OYN
1836. [Q] Bot qahramonni Shayxontohurning 100 tasodifiy nuqtasiga yuborib, tiqilib qolishni qidiradi — OYN
1837. [Q] Avtotestga Shayxontohur bo'ylab 5 daqiqalik haydash turi (hitch hisoboti) — OYN
1838. [Q] Avtotestga piyoda tur (tor ko'chalar va hovlilar) — OYN
1839. [Q] Avtotestga ichki joylar turi (har biriga kirib chiqish) — OYN
1840. [Q] Har PR da avtomatik rasm to'plami preview/<versiya>/ ga — OYN
1841. [Q] Eksport include filtri testi: barcha ma'lumot fayllari exe ichida — OYN
1842. [T] Avtotest exe 3 marta ishga tushirilganda 1 tasida chiqishda yiqilish (RID poygasi) — 10/10 o'tishi kerak — OYN
1843. [T] Unit testlar ba'zan chiqmasdan osilib qolishi (timeout bilan o'ldirish o'rniga to'g'ri chiqish) — OYN
1844. [Q] CI da Godot import keshini saqlash (tezroq PR tekshiruvi) — OYN
1845. [Q] Avtomatik "circle + E" qidiruvchi: kodda belgi-doira bilan interaksiya qolganini topadi — OYN

## AH. Huquq, litsenziya, kreditlar (1846-1859, navbat 9)

1846. [Q] Har asset uchun manba, muallif, litsenziya yozuvi (CREDITS.txt va o'yin ichida) — tekshiruv skripti — YANGI
1847. [Q] Yuklab olingan modellardagi brend yozuvlari va badgelarni tekshirish (avtomatik ro'yxat) — YANGI
1848. [Q] OSM krediti "© OpenStreetMap contributors" (bor) — Overture va Microsoft ML krediti qo'shish — YANGI (qisman)
1849. [Q] Copernicus DEM krediti — YANGI
1850. [Q] Shriftlar litsenziyasi (Unbounded, Manrope — OFL) kreditda — YANGI
1851. [Q] Do'konga chiqishdan oldin to'liq huquqiy tekshiruv (brendlar, logotip, yosh reytingi) — YANGI
1852. [Q] Maxfiylik siyosati matni (o'zbek, rus, ingliz) — YANGI
1853. [Q] Yosh reytingi (IARC) savolnomasi uchun ma'lumot — YANGI
1854. [O] Litsenziyasi noaniq yoki tijoratga ruxsatsiz assetlarni topib o'chirish — YANGI
1855. [K] Repoda xom Mixamo fayllari yo'qligini tekshirish — YANGI
1856. [Q] Musiqa va ovozlar uchun litsenziya ro'yxati (o'zimiz yaratganlar ham belgilanadi) — YANGI
1857. [Q] Do'kon nomlari va brendlar ro'yxati: haqiqiy brendga o'xshashi yo'qligini tekshirish — YANGI
1858. [Q] Haqiqiy shaxslar nomi ishlatilmasligi (siyosatchilar, mashhurlar) — YANGI
1859. [K] Repodagi har .glb modelda brend yozuvi yoki logotip yo'qligini rasm bilan tekshirish — YANGI

## AI. O'chirish va tozalash (1860-1878, navbat 1)

1860. [O] Ishlatilmaydigan eski Chilonzor shahar kodi (chilonzor.gd, city.gd eski qismlari) — bayroq ortida qoldirish yoki o'chirish qarori — OYN
1861. [O] Eski HUD uslublari (tablo, dasturxon, minimal, qog'oz xarita) — rad etilgan, koddan olib tashlash — OYN
1862. [O] Eski yuklab olingan mashinalar qoldiqlari (assets va kod havolalari) — OYN
1863. [O] 1 500 to'qilgan bino olib tashlandi — boshqa tumanlarda ham generator qoldiqlari tekshirish — OYN
1864. [O] Ishlatilmaydigan shaderlar va materiallar — OYN
1865. [O] Ishlatilmaydigan rasm va ovoz fayllari (asset audit) — OYN
1866. [O] Eski "circle + E" belgilari qolgan joylar — hammasini topib almashtirish — OYN
1867. [O] Repodagi katta eski build fayllari (agar bo'lsa) — tarixni tozalash emas, faqat yangilarini qo'shmaslik — OYN
1868. [O] Eski test skriptlari (scrubtest.gd va boshqalar) — keraksizini o'chirish — OYN
1869. [O] Loyiha fayllaridagi eski setup.exe va zip fayllar (project-files) — Firdavs ruxsati bilan — OYN
1870. [Z] Kod tuzilmasi: main.gd ni kichik modullarga bo'lish (o'qish oson) — OYN
1871. [Z] interiors.gd (3 000+ qator) ni joy bo'yicha fayllarga bo'lish — OYN
1872. [Z] Hamma sozlanadigan qiymatlarni (narxlar, vaqtlar) ma'lumot fayliga chiqarish — OYN
1873. [K] Kodda "TODO" va "shortcut" izohlarini ro'yxatga olish — OYN
1874. [O] Shayxontohur tashqarisidagi interyer va missiya nuqtalari (play_rect dan tashqari) — ko'chirib, eskisini o'chirish — OYN
1875. [O] Ishlatilmayotgan sozlamalar (eski HUD uslublari tanlovlari) — OYN
1876. [O] Tarjimasi yo'q yoki ishlatilmaydigan eski matn kalitlari — OYN
1877. [O] Takrorlangan funksiyalar (bir xil ish qiladigan ikki helper) — birlashtirish — OYN
1878. [O] Eski rasm testlari (preview) dan foydalanilmaydiganlari — loyiha papkasidan, Firdavs ruxsati bilan — OYN

## AJ. Fasllar, bayramlar, mayda detallar (1879-1903, navbat 7)

1879. [Q] Navro'z: sumalak qozoni mahallada (roadmap 331 qisman), ko'pkari mini-o'yini, bahor bezaklari — OYN
1880. [Q] Ramazon: iftor vaqtida bo'sh ko'chalar (roadmap 332), iftorga taklif, masjidlarda tarovih — OYN
1881. [Q] Ro'za va Qurbon hayiti: bayram namozi, mehmonga borish, sovg'alar — OYN
1882. [Q] Mustaqillik kuni: bayroqlar, konsert (bor), salyut — OYN (qisman)
1883. [Q] Yangi yil: archa (bor), Chorsuda yarmarka, qor — OYN (qisman)
1884. [Q] Xotira va qadrlash kuni (9-may): keksalarga gul — OYN
1885. [Q] O'qituvchilar kuni, Bilimlar kuni (1-sentabr): maktab bolalari gul bilan — OYN
1886. [Q] Kuzda paxta emas, shaharda barg supurish, qovun-tarvuz bozori — OYN (qisman)
1887. [Q] Yozda chillaxona issiq, odamlar soyada, kech ko'chaga chiqadi — OYN
1888. [Q] Qishda gaz bosimi pasayishi (uyda sovuq) — kichik voqea — OYN
1889. [Q] Futbol kuni: muxlislar, bayroqlar — OYN
1890. [Q] To'y mavsumi (kuz): har dam olish kuni kortejlar — OYN
1891. [Q] Tug'ilgan kun va gap-gashtak (bor) — Shayxontohurga moslash — OYN (qisman)
1892. [Q] Mahalla "osh" kuni (bor) — guzarda — OYN (qisman)
1893. [Q] Har fasl uchun menyu foni va yuklash rasmlari — OYN
1894. [Q] Juma kuni Hazrati Imom atrofida tirbandlik va odamlar — OYN
1895. [Q] Shanba-yakshanba bozor gavjumroq — OYN
1896. [Q] Maktab ta'tili (yozda) — kunduzi ko'chada bolalar ko'p — OYN
1897. [Q] Kechqurun hovlilarda oila bilan so'rida ovqatlanish — OYN
1898. [Q] Hayit kuni ko'chalarda bayram kiyimidagi bolalar, mehmondorchilik — OYN
1899. [Q] Navro'zda Hazrati Imom atrofida sayil — OYN
1900. [Q] Yangi yilda Chorsuda archa va bozor — OYN
1901. [Q] Qishda qor bo'roni kuni — maktablar yopiq, bolalar qor o'ynaydi — OYN
1902. [Q] Yozda kechqurun favvoralar atrofida oilalar — OYN
1903. [Q] Kuzda uzum va anor savdosi — OYN

## AK. Boshqa tumanlar (Shayxontohur ideal bo'lgandan keyin) (1904-1914, navbat 8)

1904. [Q] Chilonzor: panel uylar, Chilonzor bozori, metro — Shayxontohur shabloni bilan — XAR
1905. [Q] Olmazor: Shayxontohurga qo'shni, keyingi tuman sifatida — XAR
1906. [Q] Yunusobod: keng yo'llar, yangi uylar — XAR
1907. [Q] Markaz (Mirobod/Yakkasaroy): yangi minoralar, Amir Temur xiyoboni — XAR
1908. [Q] Tumanlar orasida chegarani ochish tartibi va o'tish — XAR
1909. [Q] Har tumanning o'z ko'rinishi, ovozi, kayfiyati — XAR
1910. [Q] Sergeli mashina bozori (roadmap 57) — XAR
1911. [Q] Bodomzor, Mingo'rik, Qo'yliq bozorlari (roadmap 322) — XAR
1912. [Q] Toshkent teleminorasi (uzoqdan siluet sifatida Shayxontohurdan ham) — XAR
1913. [Q] Shayxontohur tajribasidan "tuman shabloni" hujjati (qadamlar, asboblar, tekshiruvlar) — XAR
1914. [Q] Har yangi tuman uchun OSM + Overture + DEM yuklash skripti — XAR

## AL. Mobil va do'konlar (eng oxiri) (1915-1921, navbat 9)

1915. [Q] Sensorli boshqaruv (virtual joystick, tugmalar) — YANGI
1916. [Q] Telefonlar uchun sifat profili (Mobile renderer) — YANGI
1917. [Q] Batareya tejash rejimi — YANGI
1918. [Q] Android sinov versiyasi (yopiq, faqat Firdavs uchun) — YANGI
1919. [Q] Steam sahifasi uchun rasmlar va treyler joylari (roadmap 135) — YANGI
1920. [Q] Do'kon rasmlari va matnlari (o'zbek, rus, ingliz) — YANGI
1921. [Q] Onlayn imkoniyatlar (do'stlar, chat) — keyingi bosqich, hozir qilinmaydi — YANGI

## AM. Kamera va boshqaruv (1922-1939, navbat 6)

1922. [Q] Piyoda kamera: yelka ortidan, chap/o'ng yelka almashtirish — OYN
1923. [Q] Tor ko'chalarda kamera devorga urilmay yaqinlashishi — OYN
1924. [Q] Ichki joylarda kamera avtomatik yaqinroq va pastroq — OYN
1925. [Q] Birinchi shaxs rejimi (piyoda va mashinada) — OYN
1926. [Q] Mashina kamerasi variantlari: uzoq, yaqin, kapot, salon — OYN
1927. [Q] Kino kamera rejimi (sahnalar uchun) — phantom camera uslubi — OYN
1928. [Q] Kamera tebranishini o'chirish (qulaylik) — OYN
1929. [Q] Sichqoncha sezgirligi va invert — OYN
1930. [Q] Gamepad to'liq qo'llab-quvvatlash: Xbox, PlayStation, oddiy — OYN
1931. [Q] Gamepad sezgirligi va o'lik zona sozlamasi — OYN
1932. [Q] Klaviatura tugmalarini qayta tayinlash — OYN
1933. [Q] Ekranda tugma maslahatlari qurilmaga qarab — OYN
1934. [Q] Yugurish/yurish almashtirish (toggle) sozlamasi — OYN
1935. [Q] Avtomatik yurish (uzoq yo'lda) — OYN
1936. [T] Kamera ba'zan qahramon ichiga kirib ketishi — OYN
1937. [T] Zinapoyada kamera silkinishi — OYN
1938. [Q] Fotorejim (bor): Shayxontohur uchun filtrlar va ramkalar — OYN (qisman)
1939. [Q] Fotorejimda vaqt va ob-havoni o'zgartirish — OYN

## AN. Xarita, mini-xarita, GPS (1940-1957, navbat 2)

1940. [Q] Mini-xaritada faqat Shayxontohur, chegarada xira gradient — XAR
1941. [Q] Mini-xaritada binolar haqiqiy shakli, landmarklar ikonka bilan — XAR
1942. [Q] Mini-xaritada bir tomonlama ko'chalar strelkalari (yaqinlashtirganda) — XAR
1943. [Q] GPS: piyoda yo'l (tor yo'laklar va hovlilar orqali) — XAR
1944. [Q] GPS: avtobus/metro bilan yo'l varianti (3-4 navbat bilan) — XAR
1945. [Q] GPS ovozi o'zbekcha: "200 metrdan keyin o'ngga, Sag'bon ko'chasiga" — XAR
1946. [Q] GPS yo'l chizig'i yo'lda (dunyoda) yengil ko'rsatkich sifatida, sozlamada o'chiriladi — XAR
1947. [Q] M-xaritada joylar qidiruvi o'zbekcha nomlar bilan (bor) — Shayxontohur joylari — XAR (qisman)
1948. [Q] M-xaritada ish vaqtlari va "hozir ochiq" belgisi (bor) — yangi joylarga — XAR (qisman)
1949. [Q] M-xaritada kashf qilingan joylar foizi — XAR
1950. [Q] M-xaritada metro va avtobus qatlamlari — XAR
1951. [Q] M-xaritada radar kameralar qatlami (bor) — Shayxontohurdagilarni tekshirish — XAR (qisman)
1952. [T] GPS yo'li bir tomonlama ko'chaga teskari kirishi — XAR
1953. [T] GPS yo'li chegaradan (play_rect) tashqariga chiqishi — XAR (bajarildi)
1954. [K] Xarita va o'yin dunyosidagi joylar mosligi (10 nuqtada) — XAR
1955. [Q] GPS da "eng tez", "eng qisqa", "radarlarsiz" variantlari — XAR
1956. [Q] M-xaritada belgi qo'yish (o'z nuqtasi) va unga yo'l — XAR
1957. [Q] Mini-xarita tunda qorong'iroq rangda — XAR

## AO. Iqtisod va narxlar (1958-1970, navbat 6)

1958. [Q] Narxlar jadvali ma'lumot faylida: non, somsa, osh, choy, taksi, avtobus, benzin, ijara — YANGI
1959. [Q] Narxlar 2026 Toshkent darajasida (taxminiy, realistik so'mda) — YANGI
1960. [Q] Maosh darajalari har ish uchun va o'sishi — YANGI
1961. [Q] Oylik xarajat balansi: ijara + kommunal + ovqat ≈ boshlang'ich maoshning 70% — YANGI
1962. [Q] Mashina narxlari (yangi va eski) va ularga yetish vaqti (birinchi mashina ~3-5 o'yin soati) — YANGI
1963. [Q] Pul doim biror narsaga kerak (roadmap 67): yangi maqsadlar ro'yxati — YANGI
1964. [Q] Fasl bo'yicha narx o'zgarishi (qishda meva qimmat) — YANGI
1965. [Q] Savdolashishda chegirma chegarasi (10-20%) — YANGI
1966. [Q] Jarimalar miqdori (haqiqiy BHM nisbatida, o'yinga moslab) — YANGI
1967. [Q] Iqtisod balansini tekshiruvchi skript (simulyatsiya 30 o'yin kuni) — YANGI
1968. [Q] Bozorda narx kunning vaqtiga qarab (kechqurun arzonroq) — YANGI
1969. [Q] Do'konlarda chegirma kunlari — YANGI
1970. [Q] Inflyatsiya yo'q (oddiy), lekin fasl o'zgarishi bor — YANGI

## AP. Qulaylik (accessibility) (1971-1978, navbat 6)

1971. [Q] Subtitr o'lchami va fon — OYN
1972. [Q] Rang ko'rlik rejimlari (3 tur) — OYN
1973. [Q] Matn o'lchamini kattalashtirish — OYN
1974. [Q] Kamera tebranishi va harakat xiraligini o'chirish — OYN
1975. [Q] Bir qo'lda o'ynash uchun tugmalar — OYN
1976. [Q] Tez-tez bosishni ushlab turishga almashtirish (va aksincha) — OYN
1977. [Q] Muhim ovozlar uchun ekran belgisi (eshitmaydiganlar uchun) — OYN
1978. [Q] Missiya vaqtini sekinlashtirish yoki o'chirish (Mehmon qiyinligi) — OYN

## AQ. Hujjatlar va ish tartibi (threadlar uchun) (1979-1985, navbat 1)

1979. [Q] Ushbu master ro'yxat holatini production/master-status.tsv da har PR bilan yangilash qoidasi — YANGI
1980. [Q] production/roadmap-status.md ga master ro'yxat bo'limi va havola — YANGI
1981. [Q] Har thread o'z bandlarini olishdan oldin "olindi" belgisi (bir band ikki threadda bo'lmasin) — YANGI
1982. [Q] Har relizdan keyin master ro'yxat sahifasini yangilash — YANGI
1983. [Q] Har PR izohida master ro'yxat raqamlari (masalan "MR 123, 124") — YANGI
1984. [Q] Threadlar to'xtaganda qayerda qolgani production/session-state ga yoziladi — YANGI
1985. [Q] Yangi g'oyalar master ro'yxatga faqat yangi guruh sifatida oxiriga qo'shiladi — YANGI

## AR. Odamlar bilan muloqot va dialog (1986-1999, navbat 6)

1986. [Q] Dialog tizimi: tanlovli javoblar (2-4 variant), hurmatli/hazil/qo'pol ohang — OYN
1987. [Q] NPC bilan gaplashish: salom, yo'l so'rash, savdolashish, yordam so'rash — OYN
1988. [Q] Keksalarga "assalomu alaykum" va qo'lni ko'ksiga qo'yish — obro' oshadi — OYN
1989. [Q] Qo'pol gapirsang mahalla obro'si tushadi, ba'zilari janjal qiladi — OYN
1990. [Q] NPC xotirasi: kecha yordam bergan odam bugun tanib salom beradi — OYN
1991. [Q] Dialog oynasi dizayni: shisha panel, ism, rasm, matn animatsiyasi — OYN
1992. [Q] Dialogda lab harakati (vizemalar) va yuz ifodasi — OYN
1993. [Q] Ruscha gapiradigan NPC lar (aralash, realistik) — tanlovda o'zbekcha javob ham bor — OYN
1994. [Q] Hazillar va sleng: "Ha, bro", "Zo'r-ku", "Voy-bo'y" — joyiga mos — OYN
1995. [Q] Uzun dialoglarni o'tkazib yuborish (matn tez chiqishi) — OYN
1996. [Q] Dialog tarixini ko'rish (oxirgi 20 gap) — OYN
1997. [Q] Telefon orqali dialog (qo'ng'iroq) — xuddi shu tizim bilan — OYN
1998. [T] Ikki NPC bir vaqtda o'yinchi bilan gaplasha boshlashi — OYN
1999. [T] Dialog paytida NPC boshqa tomonga qarab turishi — OYN

## AS. Jang, jarohat va kasalxona (2000-2008, navbat 6)

2000. [Q] Qo'l jangi (bor): zarba, himoya, chetga chiqish — his-tuyg'u (hit-stop, ovoz) — OYN (qisman)
2001. [Q] Janjalni so'z bilan to'xtatish tanlovi (urushmasdan) — OYN
2002. [Q] Jarohat: ko'karish, qon yo'q (yosh reytingi), oqsoqlanib yurish — OYN
2003. [Q] Tez yordam chaqirish (103), mashina keladi, kasalxonaga olib ketadi — OYN
2004. [Q] Kasalxonada davolanish to'lovi va vaqt o'tishi — OYN
2005. [Q] Yiqilganda ragdoll va turish animatsiyasi — OYN
2006. [Q] Mashina urib ketganda piyodalar reaksiyasi va militsiya — OYN
2007. [Q] Jang paytida atrofdagilar ajratishga urinadi (keksalar "Bas qilinglar!") — OYN
2008. [T] Jangda kamera qahramondan uzoqlashib ketishi — OYN

## AT. Garaj, tuning va mashina egaligi (2009-2017, navbat 6)

2009. [Q] O'z garaji (uy yonida yoki garajlar qatorida) — kalit bilan ochiladi — HAY
2010. [Q] Garajda mashina ta'miri (oddiy ishlar: moy, filtr, lampochka) — HAY
2011. [Q] Tuning: disklar (o'z dizaynlarimiz), rang, tonirovka, spoyler, ovoz tizimi — HAY
2012. [Q] Mashina raqamini olish (IIB, navbat, davlat raqami tanlash) — HAY
2013. [Q] Mashinani sotish: e'lon, xaridor qo'ng'iroq qiladi, uchrashuv, notarius — HAY
2014. [Q] Mashina hujjatlari telefonda (texpasport, sug'urta) — HAY (qisman)
2015. [Q] Ishonchnoma bilan birovning mashinasini haydash (hikoyada) — HAY
2016. [Q] Bir nechta mashina egaligi va turargoh joyi — HAY
2017. [Q] Mashinada bagajdan narsa olish/solish — HAY

## AU. Uy-joy va ko'chib o'tish (2018-2025, navbat 6)

2018. [Q] Boshlang'ich: qarindoshning uyida bir xona (Shayxontohur mahallasida) — OYN
2019. [Q] Ijaraga kvartira: 3 variant (panel uy, hovli uy xonasi, yangi uy) har xil narx — OYN
2020. [Q] Ko'chib o'tish kuni: yuk mashinasi chaqirish, narsalarni tashish — OYN
2021. [Q] Uy sotib olish (uzoq maqsad, ipoteka bank orqali) — OYN
2022. [Q] Uy ta'miri: devor bo'yash, mebel almashtirish, usta chaqirish — OYN
2023. [Q] Uyda mehmonlar uchun dasturxon (tayyorlash, mehmon kutish) — OYN
2024. [Q] Qo'shnilar shovqini va munosabati — OYN
2025. [Q] Uy kalitini yo'qotish va usta chaqirish — OYN
