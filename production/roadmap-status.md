# Ro'yxat holati (1–363)

Belgilar: [x] bajarildi, [~] qisman, [ ] hali, [o] onlayn: hozircha qilinmaydi (egasi 2026-12-12).

## Master ro'yxat (2026-12-14, 2025 ta ish)
Butun o'yin uchun bitta navbat: production/master-list.md (o'qish uchun), production/master-list.json (threadlar uchun), holat production/master-status.tsv.
Manba tools/masterlist/items_*.txt, qayta qurish: python3 tools/masterlist/build.py. Sahifa: https://claude.ai/artifact/L3SA6mGijfN5wAq41YKpW5
Qoida: band olishdan oldin master-status.tsv ga "olindi:<EGA>" yoziladi; PR izohida "MR <raqam>" yoziladi; tasdiqlangandan keyin yangi bandlar faqat oxiriga yangi guruh bo'lib qo'shiladi.

## Hisob 2026-12-14 (hamma ro'yxatlar)
Yangilanish 2026-12-14 09:00 UTC (v0.9.44): bajarildi 756 (25%, kecha 525), qisman 599, boshlanmagan 1 443. 1-363 da 7, 8, 9, 18, 19, 22, 25, 30, 73, 86, 97, 130-133 bajarildi deb belgilandi.
Chatda 12-14 dekabrda tasdiqlangan 53 ta ro'yxat, jami 2 976 band tekshirildi: bajarildi 525 (18%), bor lekin sodda 45, qisman 611, boshlanmagan 1 662, keyinga 32, rad/almashtirildi 36, takror 2, qayta tekshirilmagan 63 (QA 11-73).
To'liq ro'yxat: production/audit/hisob-2026-12-14.md; sahifa https://claude.ai/artifact/7rzFHZLdqd4pc2HcEq9uVA; reja hujjatida "Hisob" varag'i.
Bu fayldagi 1-363 uchun tuzatishlar: 10, 128, 130, 237 qisman; 139 bajarildi; 60 almashtirildi; 47, 175, 224, 242, 251 mobil yoki keyinga (egasi qarori).
"Bor, lekin sodda" (menyudagi eski tizim, haqiqiy joy va qadamlar yo'q): 33, 51, 87-89, 213-217, 219, 220, 240, 262, 263, 265-267, 269, 272, 274-278, 328, 329, 335-351, 353.

## Xarita kamchiliklari ovchisi (2026-12-18, skill map-defect-hunter)
- Skill: .claude/skills/map-defect-hunter (SKILL.md + vision-checklist.md, 28 band). Har xarita/bino/vauv hisobotidan oldin majburiy; "ideal" faqat TOZA hukmdan keyin.
- Ishga tushirish: `bash tools/qa/defect_hunt.sh shx` (1-o'tish tekshiruvlar, 2-o'tish ultra grafikada kadrlar). Kod: tools/qa/defect_hunt.gd (`--defecthunt`), tools/qa/defect_report.py (`--selftest`, `--merge-vision`).
- Hisobotlar: production/qa/defects-<sana>-<nom>.md, rasmlar /mnt/project-files/status/defects/<sana>-<nom>/.

## Mashinasiz safar: avtobus, metro, taksi (2026-12-17, transport thread)
- Yo'l rejasi: scripts/transit_plan.gd (piyoda / avtobus / 2 avtobus / metro / taksi, eng tezi; metro o'tishlari bepul). Test: tests/unit/transit/test_transit_plan.gd.
- transport.gd: _plan_update (GPS birinchi bekatga, HUD yuqori qatori plan_line), rejadagi avtobus bekatda kafolatli keladi.
- Avtobusga chiqish/tushish sahnasi: scripts/bus_seq.gd (eshik, validator, o'rindiq, ko'z kamerasi). osm_buses: tiqilinch "ghost" yechimi, avtobus 170 m dan chaqiriladi.
- Taksi: scripts/taxi_ride.gd (TezTaksi ilovasi va bekat taksisi: keladi, o'tqazadi, yo'l bo'ylab olib boradi, manzilda to'lov).
- Metro: metro_station.gd LOOKS (G'afur G'ulom, Alisher Navoiy, Paxtakor, Chorsu ko'rinishlari), liniya belgilari, Alisher Navoiy–Paxtakor bepul o'tish.
- Testlar: `-- --transittest`, `-- --taxitest`, `-- --bustest`, `-- --metrotest --osm` (rasm uchun xvfb + GL). Hammasi map-only rejimda o'chiq (transport _off).

## Haydash, yordamchilar, radarlar (v0.9.18, PR 21)
- Fizika: scripts/vehicle_dyn.gd (test: tests/unit/vehicle/test_vehicle_dyn.gd). Yordamchilar: scripts/driving_assist.gd, sozlamalar "Haydash". Radarlar: scripts/radars.gd (949 kamera, SMS jarima). HUD: scripts/drive_hud.gd. Rasm testi: `-- --driveshots --osm [--hudonly]`.
- Bajarildi: yordamchilar 1-8, 16, 19-23, 26-32, 36-39, 50-51, 55, 60-61, 72, 78-88; radarlar 1-4, 6, 9-17, 20-25, 30; mashinalar 15-17, 57-58, 60, 68-70, 146, 150. Qisman: yordamchi 90, radar 18.
- Keyingi: o'zimiz yasagan mashina modellari (Nexia3, Gentra, Spark, Damas, Malibu2), shikast qismlar bo'yicha, ustaxona/moyka/vulkanizatsiya/avtobazar ichkarisi, sug'urta, o'g'irlash 1-30. Batafsil: /mnt/project-files/status/cars.txt.

## Tezlik
- [x] 1. Godot 4.7, Jolt, qotishni yo'qotish (v0.3.0) (v0.3)
- [x] 2. Kuchsiz noutbuklar uchun "Juda past" rejim (v0.3.0) (v0.3)
- [~] 3. Uzoqdagi binolarni soddalashtirish, qismlab yuklash (v0.9 xarita: qismlab yuklash bor, LOD qisman)

## Qahramon va odamlar
- [x] 4. Yuzli 3D odam va animatsiyalar (v0.7)
- [x] 5. Qahramonni sozlash, kiyim do'koni
- [x] 6. Ochlik, charchoq, ovqat, uyqu (v0.5)
- [x] 7. Aholi bilan gaplashish (v0.6 qisman) (14-dek, v0.9.35-44)
- [x] 8. Turtsangiz janjal qilish (14-dek, v0.9.35-44)
- [x] 9. Har bir odamning o'z hayoti (14-dek, v0.9.35-44)

## Mashinalar
- [~] 10. Har xil 3D mashinalar (v0.7) (14-dek: internetdan olingan mashinalar olib tashlandi, faqat o'zimizning Kobra)
- [~] 11. Haqiqiy fizika, drift (qisman)
- [ ] 12. Urilganda pachoqlanish
- [~] 13. Eshik animatsiyasi (minish-tushish animatsiyasi bor, eshik ochilmaydi)
- [x] 14. Haydovchini tushirib mashina olish (v0.7, crime.gd)
- [x] 15. Davlat raqamlari (v0.5)
- [~] 16. Dvigatel va urilish ovozlari (sintez dvigatel bor)
- [~] 17. Har bir mashinaning o'z saloni (qisman)

## Militsiya va qonun
- [x] 18. YPX, PPS, IIB uniformalari (14-dek, v0.9.35-44)
- [x] 19. Yo'l to'sish va vertolyot (14-dek, v0.9.35-44)
- [ ] 20. Qurolli militsiya
- [x] 21. Radar va kameralar (v0.5)
- [x] 22. Ochilib-yopiladigan qamoqxona, qochish (14-dek, v0.9.35-44)
- [x] 23. Militsiya va davlat ishiga kirish (v0.6)

## Qurol va jang
- [ ] 24. To'pponcha, qurol do'koni
- [x] 25. Qo'l jangi, jarohat, kasalxona (14-dek, v0.9.35-44)

## Haqiqiy Toshkent
- [x] 26. OpenStreetMap ko'chalari (v0.9)
- [x] 27. Nest One, Hilton, Siti va boshqa binolar (v0.9, 8 ta landmark)
- [~] 28. Tumanlar (v0.4 qisman)
- [x] 29. Ichiga kiriladigan binolar (v0.9.6-0.9.10: 15 joy, xonalarga bo'lingan)
- [x] 30. O'z uyingiz va garaj (oldin qisman) (14-dek, v0.9.35-44)
- [x] 31. Ariq, chinor, bozor, metro kirishlari (v0.4)

## O'yin jarayoni
- [x] 32. Syujet va 20+ missiya (v0.6)
- [x] 33. Ko'proq ishlar (v0.6)
- [x] 34. Yangi xarita (v0.9, haqiqiy Toshkent)
- [x] 35. To'liq telefon
- [~] 36. Har bir harakatga animatsiya (v0.7 qisman)

## Onlayn
- [o] 37. Onlayn rejim va server
- [o] 38. Do'stlar, chat, ovozli aloqa
- [o] 39. Klanlar va hudud urushlari
- [o] 40. Sevishish, oila, to'y
- [o] 41. Biznes va savdo

## Milliy ruh va o'yin ichi
- [ ] 42. O'zbekcha ovozli dialoglar
- [x] 43. Navro'z, Ramazon, Mustaqillik
- [x] 44. Mahalla: to'y, osh, hashar
- [x] 45. Tirbandlik soatlari (v0.6)
- [x] 46. Yashirin missiyalar (v0.6)
- [ ] 47. Telefon va kompyuterda o'ynash
- [x] 48. Taksi ilovasi
- [~] 49. Metro poyezdlari
- [~] 50. O'zgaruvchan bozor narxlari (v0.5 qisman)
- [x] 51. Kredit, bank kartasi (v0.5)
- [~] 52. Avtomaktab va texosmotr (oldin qisman)
- [x] 53. Qish va muzli yo'llar (v0.6)
- [x] 54. Tungi shahar chiroqlari (v0.6)
- [x] 55. Fotorejim
- [x] 56. Yutuqlar va kundalik vazifalar (v0.5)
- [ ] 57. Sergeli mashina bozori
- [x] 58. Ko'cha hayvonlari (v0.6)

## Rivojlanish jarayoni
- [ ] 59. Oylik sinovchilar
- [o] 60. Har versiya GitHub Release orqali (almashtirildi: Releases o'rniga updates shoxchasi)
- [ ] 61. PostHog analitikasi
- [x] 62. Avtomatik xato hisobotlari
- [ ] 63. Telegram va TikTok'da auditoriya
- [ ] 64. Faqat kosmetik narsalar sotish
- [ ] 65. Avval Steam yoki itch.io, keyin do'konlar

## Gameplay
- [x] 66. Har 5–10 daqiqada yangi maqsad
- [ ] 67. Pul doim biror narsaga kerak
- [x] 68. Obro' tizimi (v0.5)
- [x] 69. Ko'nikmalar darajasi
- [x] 70. Tasodifiy voqealar (v0.6)
- [x] 71. Har tumanning o'z xo'jayini (v0.7, crime.gd)
- [x] 72. Missiyada 2–3 xil yo'l (v0.6)
- [x] 73. Missiya bahosi (v0.6 qisman) (14-dek, v0.9.35-44)
- [~] 74. Katta o'g'irlik missiyalari (v0.6 qisman)
- [x] 75. Tanlovli syujet (v0.6)
- [x] 76. Qahramonlar hikoyalari (v0.6)
- [x] 77. Ko'cha poygalari (v0.6)
- [x] 78. Drift musobaqalari (v0.6)
- [x] 79. Nitro va tezlik effektlari (v0.6)
- [ ] 80. Kaskadyor sakrashlari
- [~] 81. Benzin tugasa itarish yoki evakuator (oldin qisman)
- [x] 82. 1 dan 5 gacha qidiruv yulduzlari (v0.5)
- [x] 83. Yashirinish usullari
- [x] 84. Pora o'yinda yo'q (urinish qo'shimcha jazo beradi)
- [x] 85. Militsiya bo'lib o'ynash (v0.6)
- [x] 86. Ish jadvali (v0.5 qisman) (14-dek, v0.9.35-44)
- [x] 87. Kasallik va dorixona (v0.5)
- [x] 88. Kommunal to'lovlar (v0.5)
- [x] 89. Uy jihozlari (v0.5)
- [~] 90. Uy hayvoni (v0.5 qisman)
- [o] 91. Kooperativ missiyalar
- [o] 92. Klan bazasi
- [o] 93. Onlayn poyga reytingi
- [o] 94. Haftalik tadbirlar
- [o] 95. O'yinchilar savdosi
- [x] 96. Kamera tebranishi, sekin avariya (v0.6)
- [x] 97. Har harakatga ovoz (14-dek, v0.9.35-44)
- [ ] 98. O'zbekcha va ruscha gaplar
- [x] 99. Ob-havo o'yinga ta'sir qiladi (v0.6)
- [~] 100. Qiziqarli birinchi 10 daqiqa (v0.7 qisman)

## Dizayn
- [x] 101. Realistik, biroz yorqin uslub (v0.4)
- [x] 102. Detallar bir xil darajada (v0.4)
- [x] 103. Toshkent referens rasmlari (v0.4)
- [x] 104. Har tumanning o'z kayfiyati (v0.4 Chilonzor)
- [x] 105. Notekis yer, bordyur, ariq (v0.4)
- [x] 106. Balkon, konditsioner, kir (v0.4)
- [x] 107. Ko'cha mebeli (v0.4)
- [x] 108. Shamolda tebranadigan daraxtlar (v0.4)
- [x] 109. Har xil yonadigan derazalar (v0.4)
- [x] 110. Uzoqda tuman (v0.4)
- [x] 111. Kunning vaqtiga qarab rang (v0.4)
- [x] 112. Global yoritish (v0.7)
- [ ] 113. Ho'l yo'lda aks
- [x] 114. Bloom va rang gradatsiyasi (v0.7)
- [ ] 115. Chang, tutun, bug', fara nuri
- [ ] 116. Har mashinaning xarakteri
- [ ] 117. Metallik bo'yoq va chang
- [x] 118. Mashina moykasi
- [ ] 119. Tuning detallari
- [x] 120. Har xil odamlar (v0.7)
- [~] 121. Milliy kiyimlar
- [ ] 122. Guruh bo'lib turgan odamlar
- [x] 123. Kam narsali HUD (v0.5)
- [x] 124. Lotin va kirill shrifti (v0.7)
- [x] 125. Bir xil uslubdagi menyular (v0.7)
- [x] 126. Tugma animatsiyalari (v0.5)
- [x] 127. Haqiqiy telefon interfeysi
- [~] 128. Chiroyli xarita (v0.9.14 shisha M-xarita, qisman)
- [x] 129. Jonli asosiy menyu foni (v0.7)
- [x] 130. Yuklanish ekrani rasmlari (qisman, 14-dek hisob) (14-dek, v0.9.35-44)
- [x] 131. Tumanlar ovoz foni (14-dek, v0.9.35-44)
- [x] 132. Radio stansiyalari (14-dek, v0.9.35-44)
- [x] 133. Vaziyatga mos musiqa (14-dek, v0.9.35-44)
- [ ] 134. Oddiy, taniqli ikonka
- [ ] 135. Trailer uchun joylar

## Interfeys
- [x] 136. Rang palitrasi (v0.7)
- [x] 137. Shriftlar va o'zbek harflari (v0.7)
- [x] 138. Bir xil burchak va oraliqlar (v0.7)
- [x] 139. Shishasimon panellar (v0.5 qisman) (v0.9.15 shisha UI)
- [x] 140. Silliq oyna animatsiyasi (v0.5)
- [x] 141. Doira mini-xarita, sog'liq va ochlik (v0.5)
- [x] 142. Pul, soat, ob-havo (v0.5)
- [x] 143. Qidiruv yulduzlari (v0.5)
- [x] 144. Spidometr (v0.5)
- [x] 145. Missiya maqsadi (v0.5)
- [x] 146. Telefon bildirishnomalari
- [x] 147. HUD xiralashishi (v0.5)
- [x] 148. HUD sozlamalari (v0.5)
- [x] 149. Asosiy menyu kamerasi va logotip (v0.7)
- [x] 150. Katta menyu tugmalari (v0.7)
- [~] 151. Neon hover effekti (v0.5 qisman)
- [x] 152. Versiya va yangilanish belgisi (v0.5)
- [x] 153. Pauza menyusi yorliqlari
- [x] 154. Statistika (v0.5)
- [x] 155. Kattalashadigan xarita (v0.5)
- [x] 156. Rangli tumanlar (v0.5)
- [x] 157. Xarita belgilari va filtr (v0.5)
- [x] 158. O'z belgisi va GPS chizig'i (v0.5)
- [x] 159. Metro chiziqlari (v0.5)
- [x] 160. Smartfon ko'rinishi
- [x] 161. Telefon ilovalari
- [x] 162. Fon rasmi va g'ilof
- [x] 163. Qo'ng'iroq oynasi
- [x] 164. Aylanadigan mashina ko'rinishi (v0.5)
- [x] 165. Sinab ko'rish (v0.5)
- [x] 166. Xususiyat chiziqlari (v0.5)
- [x] 167. Dialog oynasi (v0.6)
- [x] 168. Katta subtitrlar (v0.6)
- [ ] 169. Geympad va klaviatura belgilari
- [x] 170. Rang ko'rmaydiganlar rejimi (v0.5)
- [x] 171. Esc har doim "Orqaga" (oldin)
- [x] 172. Yuklanishda faktlar (v0.5)
- [x] 173. Birinchi kirishda o'rgatish (v0.5)
- [o] 174. Onlayn panellar
- [ ] 175. Telefonga mos katta tugmalar

## Tuzatishlar
- [x] 176. Avtomatik orqaga yurish (oldin)
- [x] 177. Kamera devorga kirmasin (v0.5)
- [x] 178. Silliq kamera (v0.6)
- [x] 179. Sichqoncha sezgirligi va teskari Y (v0.5)
- [x] 180. Trotuar tomonga tushish (v0.6)
- [x] 181. Ag'darilgan mashinani to'g'rilash (oldin)
- [x] 182. Ustun va daraxtlar sinishi (v0.7)
- [x] 183. Binodan o'tib ketmaslik (v0.7)
- [x] 184. Osmonga uchish xatolari (v0.7)
- [x] 185. Tez yurganda to'siqdan o'tmaslik (v0.7)
- [ ] 186. Tiqilgan mashinalar aylanib o'tishi
- [x] 187. Odamlar mashinadan qochishi (v0.6)
- [ ] 188. Ko'z oldida paydo bo'lmaslik
- [ ] 189. Svetoforda to'g'ri to'xtash
- [ ] 190. Takrorlanmaslik
- [x] 191. Har 5 daqiqada avto-saqlash (oldin (60 s))
- [x] 192. Qulagandan keyin davom etish (v0.6)
- [x] 193. Missiyani joyida qayta boshlash (v0.6)
- [x] 194. Pul to'g'ri saqlanishi (v0.6)
- [ ] 195. Qamoqdan keyin narsalar
- [ ] 196. Imlo xatosiz o'zbek va rus tili
- [x] 197. Har xil ekran o'lchamlari (v0.5)
- [ ] 198. Oynalar ustma-ust chiqmasligi
- [x] 199. Chiroyli raqamlar (200 000 so'm, 1,2 mln so'm)
- [x] 200. Tugma vazifalari ekranda (v0.5)
- [x] 201. FPS hisoblagichi (v0.5)
- [x] 202. Kichraytirilganda to'xtash (v0.5)
- [ ] 203. 15 soniyadan tez yuklanish
- [ ] 204. Xotira tekshiruvi
- [ ] 205. Zaryadsiz noutbukda yengil rejim
- [x] 206. Alohida ovoz balandliklari (v0.5)
- [x] 207. Pauzada ovoz to'xtashi (v0.5)
- [ ] 208. Uzoq ovozlar pastroq
- [ ] 209. Har versiyadan oldin sinov ro'yxati
- [x] 210. "Xato haqida xabar berish" tugmasi (v0.5)
- [x] 211. O'zgarishlar ro'yxati (v0.5)

## Yangi
- [x] 212. Bezorilar (kechasi to'planadi, janjal qiladi, narsa tortib oladi; urishish, qochish yoki militsiya chaqirish), buzilgan chiroqlar, devor yozuvlari va axlat (v0.5)

## Iqtisod
- [x] 213. Inflyatsiya: narxlar va maosh sekin oshadi (v0.5)
- [x] 214. So'm va dollar kursi, valyuta ayirboshlash (v0.5)
- [x] 215. Ko'chmas mulk: kvartira olib ijaraga berish
- [x] 216. Biznes: choyxona, avtomoyka, do'kon, taksi parki
- [x] 217. Soliq to'lash, to'lamasangiz tekshiruv (v0.5)
- [ ] 218. Lotereya va qimor yo'q, o'rniga mahoratga asoslangan musobaqalar

## Syujet va dunyo
- [x] 219. Shahar yangiliklari: qilgan ishlaringiz TV va radioda
- [x] 220. Gazeta va ijtimoiy tarmoqda o'yinchi haqida postlar
- [x] 221. Tarixiy joylar haqida ma'lumot (v0.6)
- [x] 222. 100 ta yashirin kolleksiya buyumi (v0.6)
- [x] 223. Shahar afsonalari va sirli missiyalar (v0.6)
- [ ] 224. Viloyatlarga safar: Samarqand, Chimyon (keyingi qo'shimcha)

## NPC aqli
- [ ] 225. NPC sizni eslab qoladi
- [x] 226. Har xil haydovchilar: shoshqaloq, ehtiyotkor, signalchi (v0.6)
- [ ] 227. Taksistlar yo'lovchi uchun bahslashadi
- [ ] 228. Bozorda savdolashish
- [ ] 229. Militsiya patrul yo'nalishlari
- [x] 230. Guvohlar militsiyaga qo'ng'iroq qiladi (v0.6)

## Transport
- [x] 231. Mototsikl va skuter
- [x] 232. Velosiped va samokat ijarasi
- [x] 233. Avtobus va marshrutkada yo'lovchi bo'lish
- [~] 234. Tezyurar poyezd (o'z nomi bilan)
- [ ] 235. Samolyot va aeroport (keyinroq)
- [x] 236. Yuk mashinalari va yuk tashish ishi (v0.6)

## Ijtimoiy
- [~] 237. Bilyard, nard, shaxmat (v0.6) (menyuda faqat zar, shaxmat/billiard yo'q)
- [~] 238. Kafe va choyxonada suhbat (v0.6 qisman)
- [x] 239. Sport zal
- [x] 240. Futbol maydoni va mini-o'yin
- [x] 241. Kino va konsert zali

## Texnik
- [ ] 242. Modlar (keyinroq)
- [o] 243. Onlayn firibgarlikka qarshi himoya
- [o] 244. Server tushsa oflayn davom etish
- [o] 245. Bulutda saqlash
- [o] 246. Kompyuter va telefon o'rtasida progress
- [ ] 247. Kichik yangilanishlar (butun o'yinni qayta yuklamasdan)

## Qulaylik
- [x] 248. Qiyinlik darajalari (v0.5)
- [ ] 249. Avtomatik nishonga olish
- [x] 250. Shrift va interfeys kattaligi (v0.5)
- [ ] 251. Bir qo'lda o'ynash (telefonda)
- [ ] 252. Bolalar uchun yumshoq rejim

## Huquqiy va do'kon
- [ ] 253. Yosh reytingi rejasi
- [ ] 254. Maxfiylik siyosati va foydalanish shartlari
- [x] 255. Modellar, musiqa va shriftlar litsenziyalari ro'yxati (v0.7)
- [ ] 256. Logotipdagi Chevrolet belgisini almashtirish
- [ ] 256a. Chiqarishdan oldin: "Rivier" savdo markazi nomini tekshirish (real "Riviera Mall" nomiga yaqin; egasi 12-17 tanladi). Kerak bo'lsa boshqa nom.

## Marketing
- [ ] 257. Har hafta devlog video
- [ ] 258. Beta-test Telegram guruhi
- [ ] 259. Blogerlarga oldindan kalit
- [ ] 260. Do'stni taklif qilsa sovg'a

## Kasblar (mini-o'yinlar)
- [ ] 261. Shifokor: bemorni kasalxonaga yetkazish
- [x] 262. O't o'chiruvchi (v0.6)
- [x] 263. Oshpaz: choyxonada osh damlash (v0.6)
- [ ] 264. Quruvchi: kran va ekskavator
- [x] 265. Mexanik: ta'mirlash mini-o'yini (v0.6)
- [x] 266. Jurnalist: voqea joyidan surat (v0.6)
- [x] 267. Sotuvchi: mijozlarga xizmat (v0.6)
- [ ] 268. Avtomaktab instruktori

## Qahramon tanasi
- [x] 269. Sport bilan ozish, ko'p yesa semirish
- [x] 270. Soch va soqol o'sadi, sartaroshxona
- [ ] 271. Tatuirovka va aksessuarlar
- [x] 272. Kiyim iflos va yirtiq bo'ladi, kir yuvish
- [ ] 273. Vaqtincha jarohat izlari

## Uy hayoti
- [x] 274. Ovqat tayyorlash
- [x] 275. Televizor va kompyuter
- [x] 276. Mehmon chaqirish
- [x] 277. Uy tozaligi va kayfiyat
- [x] 278. Kayfiyat tizimi

## Shahar hayoti
- [x] 279. Yo'l ta'miri, vaqtincha yopiq ko'chalar (v0.6)
- [x] 280. Avariyadan keyin YPX va tez yordam keladi (v0.6)
- [x] 281. To'y kortejlari ko'chada (v0.6)
- [ ] 282. Juma kuni masjid oldida odamlar
- [ ] 283. Maktab vaqtida o'quvchilar
- [ ] 284. Yozda favvorada bolalar, qishda Qorbobo
- [~] 285. Tumanda svet o'chishi (v0.6 qisman)
- [x] 286. Ko'cha musiqachilari va sotuvchilar (v0.6)

## Jinoyat dunyosi
- [x] 287. Yashirin to'dalar va hududlar (v0.7, crime.gd)
- [x] 288. Mashina o'g'irlash buyurtmalari (v0.7, crime.gd)
- [x] 289. Qarz undirish (urishsiz, gaplashib) (v0.7, crime.gd)
- [x] 290. Halol biznes orqali boyish yo'li
- [x] 291. Militsiya agenti bo'lib to'daga kirish (v0.7, crime.gd)

## Mashina madaniyati
- [x] 292. Kechasi Siti yonida mashina yig'ilishlari (v0.7, crime.gd)
- [x] 293. Avtoshou va ko'rgazmalar (v0.7, crime.gd)
- [x] 294. Mashina kolleksiyasi va garaj (v0.7, crime.gd)
- [x] 295. Retro mashinalar (o'z nomi bilan) (v0.7, crime.gd)
- [x] 296. Glushitel tuningi
- [x] 297. Fara va gabarit ranglari

## Onlayn qo'shimcha
- [o] 298. Onlayn militsiya
- [o] 299. Onlayn sud
- [o] 300. Tuman hokimi saylovi
- [o] 301. Umumiy server tadbirlari
- [o] 302. O'yinchilar bizneslari raqobati
- [o] 303. Do'stlar bilan uy bo'lishish

## Kamera va media
- [ ] 304. Oxirgi 30 soniyani qayta ko'rish
- [ ] 305. Kino montaj rejimi
- [ ] 306. Skrinshotni Telegramga ulashish
- [ ] 307. Striming rejimi (mualliflik huquqisiz musiqa)

## Mukofot va motivatsiya
- [x] 308. Kundalik kirish sovg'asi (v0.5)
- [ ] 309. Mavsumiy tadbirlar va maxsus mashinalar
- [x] 310. Unvonlar: "Chilonzor qiroli", "Eng tez taksist" (v0.5)
- [x] 311. Tumanni 100% tugatish mukofoti (v0.6)

## Haqiqiy Toshkent joylari
- [~] 312. Magic City va Anhor bo'yi sayr joylari
- [ ] 313. Hayvonot bog'i
- [ ] 314. Botanika bog'i
- [x] 315. Mustaqillik maydonidagi favvoralar
- [ ] 316. Olay bozori va Chorsu ichki rastalari
- [ ] 317. Savdo markazlari (o'z nomi bilan)
- [x] 318. Stadion
- [ ] 319. Aeroport
- [x] 320. Shimoliy va Janubiy vokzal
- [ ] 321. Ring yo'li va Kichik halqa yo'li
- [ ] 322. Bodomzor, Mingo'rik, Qo'yliq
- [ ] 323. Ko'priklar va yer osti o'tish yo'llari

## Ovqat madaniyati
- [x] 324. Osh markazi, tushlikda navbat
- [x] 325. Somsa tandiri, non do'koni (v0.5)
- [x] 326. Shashlik va kabob joylari
- [x] 327. Fast-fud kafelari
- [x] 328. Har taomning o'z ta'siri
- [x] 329. Uyda qozon osish

## Bayramlar va tadbirlar
- [x] 330. Yangi yil: archa va salyut
- [~] 331. Navro'z: sumalak va ko'pkari mini-o'yini
- [ ] 332. Ramazonda iftor vaqtida bo'sh ko'chalar
- [x] 333. Mustaqillik kuni konserti
- [x] 334. Futbol kuni stadion atrofida tirbandlik
- [x] 335. Gap-gashtak va tug'ilgan kunlar

## Militsiya chuqurroq
- [x] 336. Jarima kvitansiyasi va to'lash muddati (v0.5)
- [x] 337. Jarima maydonchasi (v0.5)
- [x] 338. Guvohnomadan mahrum qilish (v0.5)
- [x] 339. Charchab haydasangiz ekran xiralashadi (v0.5)
- [x] 340. Radar ogohlantiruvchi qurilma (v0.5)
- [x] 341. Kamera rasmi telefonga jarima bilan keladi (v0.5)

## Mashina tafsilotlari
- [x] 342. Shina yorilishi va zapaska (v0.5)
- [x] 343. Moy almashtirish va servis (v0.5)
- [x] 344. Akkumulyator, qishda o't olmaslik (v0.5)
- [x] 345. Konditsioner benzin ko'proq yeydi (v0.5)
- [x] 346. Kalit yo'qolishi va zaxira kalit
- [x] 347. Signalizatsiya

## Telefon ichida
- [x] 348. Ijtimoiy tarmoq: postlar, layklar
- [x] 349. Bloger bo'lib pul topish
- [x] 350. Onlayn buyurtma va kuryer
- [x] 351. Bank o'tkazmalari
- [ ] 352. Navigatorda tirbandlik
- [x] 353. Telefonda mini-o'yinlar

## Dunyo his-tuyg'usi
- [~] 354. Shamol: daraxt, axlat, bayroqlar (v0.6 qisman)
- [ ] 355. Yozda issiqdan havo titrashi
- [x] 356. Kuzda to'kilgan barglar (v0.6)
- [x] 357. Bahorda gullagan o'riklar (v0.6)
- [x] 358. Ko'lmaklar asta quriydi (v0.6)
- [~] 359. Kechasi itlar hurishi, ertalab xo'rozlar (v0.6 qisman)

## O'yinchi tanlovlari
- [x] 360. Halol odam yoki jinoyatchi yo'li (v0.6)
- [x] 361. Har yo'lning o'z oxiri va mukofotlari (v0.6)
- [x] 362. Ota-ona bilan munosabat (v0.6)
- [x] 363. Do'stlar yordam so'rab qo'ng'iroq qiladi (v0.6 qisman)

## Holat: 2026-12-12 15:25 (pauza, egasi "davom et" deguncha)
- Tayyor [x]: 176 / 363 · qisman [~]: 22 · onlayn, keyinga [o]: 21 · qolgan [ ]: 144
- Kod: `claude/v0.5-hayot` (PR #4), VERSION 0.6.0, CHANGELOG yozildi, exe eksport qilindi.
- `updates` branchiga v0.6.0 hali chiqarilmadi (pauza vaqtida avtomatik rejim to'xtatdi). Avto-yangilanish hozir 0.5.0 ni beradi.

### Keyingi qadamlar
1. v0.6.0 ni chiqarish: `bash tools/publish_update.sh`, zipni /mnt/project-files/toshkent-simulator/ ga.
2. PR #4 ni merge qilish uchun egasidan bir marta so'rash.
3. Transport: mototsikl/skuter (231), velosiped/samokat (232), avtobusda yo'lovchi (233), metro (49).
4. Shahar joylari: Magic City/Anhor (312), Chorsu ichi (316), stadion (318), vokzallar (320), ko'priklar (323), osh markazi (324), shashlik/fast-fud (326, 327, 328).
5. Jinoyat yo'li: to'dalar hududlari (287), mashina o'g'irlash buyurtmalari (288), qarz undirish (289), agent (291), tungi yig'ilishlar (292).
6. Tuzatishlar: 182-190, 195, 198, 203-205, 208; menyu (149, 150, 169, 175).
7. 3D model kerak (yuzlar, pachoqlanish, eshik animatsiyasi): 4, 10, 12, 13.

## PAUZA 2026-12-13 15:20 (o'yin oqimi: "Build enterable shops and service buildings")
- Chiqarilgan: v0.9.5 (commit c887089, main = shu). Yangi boshlanish, ovoz tizimi (scripts/sound.gd), Jolt pol o'lchami, OBB bino izlari.
- Davom etish joyi: scripts/interiors.gd yozilmagan. Reja: ichki xonalar x=16000 atrofida (Jolt pol 40 km ichida), POI eshigidan kirish,
  Davlat xizmatlari markazi to'liq jarayon (qo'riqchi, navbat chiptasi, tablo, oyna, anketa, to'lov, surat, barmoq izi, imzo, ID karta + JShShIR),
  keyin SIM do'koni, Avtomaktab sinfi, choyxona/osh/kabob/fastfud (o'tirib buyurtma), pochta, kasalxona, militsiya, kiyim, sartarosh.
  Xarita ro'yxatidan ulush: 45-62, 79, 122-139, 148-151, 175-182, 261-280; optimizatsiya 44-54, 60-63; HUD 1-65.
- Ovoz: ~950 yuklangan fayl /mnt/project-files/toshkent-simulator/assets/audio/ (faqat 23 tasi ulangan). Keyin: fayl asosidagi dvigatel, signal, eshik, to'qnashuv.

## v0.9.6 (2026-12-13): kiriladigan binolar
- scripts/interiors.gd: 15 xona (dxm, sim, school, choyxona, osh, kabob, fastfud, somsa, post, hospital, police, kiyim, sartarosh, sport, kino),
  x = 16000 + slot*80. Kirishda xona quriladi, chiqishda o'chiriladi. main.player_pos() ichkarida eshik oldini qaytaradi (saqlash, xarita).
- DXM to'liq: qo'riqchi, terminal -> chipta, tablo (QUEUE_STEP 3.5 s, o'tirsangiz tezroq), 3-oyna, anketa (tekshiruv), boj, kamera surati
  (jilmayish qayta), barmoq izi (E ni 1.5 s bosib turish), imzo (scripts/sign_pad.gd), chop etish, ID karta (state.id_card, user://id_photo.png).
- SIM: ID tekshiruvi, 3 raqam (chiroyli +200 000), shartnoma imzosi, to'lov. Avtomaktab: qabulxona to'lovi, kompyuterda menus.start_quiz().
- Kafe: o'tirish -> ofitsiant -> menyu -> taom -> hisob (+10% xizmat, choychaqa). Kassa: buyurtma raqami, patnis, stolda yeyish.
- Sinov: `-- --intertest` (autotest oxirida ham), skrinshotlar `-- --intershots` (INTER_ONLY=dxm,sim ...). Dalil: production/qa/evidence/interiors-v0.9.6/.
- Keyingi: bozorlar va qolgan xarita ulushi (122-128, 148-151, 175-182, 261-280: bank, dorixona, supermarket, sud, notarius, soliq ...),
  keyin optimizatsiya 44-54, 60-63 va HUD 1-65.

## Holat: 2026-12-13 19:10 (v0.9.10 oldidan)
Asosiy ro'yxat 1–363: tayyor 222 · qisman 28 · qolgan 92 · onlayn, keyinga 21.
Yangi belgilangan: 26, 27, 29, 34 tayyor; 3, 11, 13, 16, 17 qisman.

### Bugungi ro'yxatlar (o'yin threadi ulushi)
Faqat haqiqatan ishlaydiganlar "tayyor" deb sanaldi.

| Ro'yxat | Jami | Tayyor | Qisman | Qolgan |
|---|---|---|---|---|
| Missiyalar 1–80 | 80 | 5 (pasport, SIM, avtomaktab, birinchi mashina, taksi) | 9 | 66 |
| Ichki joylar 81–115 | 35 | 5 (restoran, choyxona, ish vaqti, xodimlar, navbat) | 10 | 20 |
| Kundalik hayot 116–184 | 69 | 8 (ochlik, charchoq, ijara, kommunal, inflyatsiya, radio, fasl/ob-havo, GPS) | 12 | 49 |
| Optimizatsiya 44–54, 60–63 | 15 | 4 (45 FSR, 60 Sentry, 61 rejimlar, 63 FPS chegarasi) | 6 | 5 |
| HUD 1–65 | 65 | 13 | 12 | 40 |
| Ichki realizm 1–25 (bugun) | 25 | 12 (WC, xodimlar va rahbar xonasi, ombor, eshiklar/qulflar, derazalar, xona chiroqlari, konditsioner/radiator/soat, oshxona+bug', ish vaqti, xodimlar, tozalovchi+belgi, sinfxona) | 6 | 7 |
| Ichki joylar 26–200 (bugun) | 175 | 0 | 10 | 165 |
| NPC (ulush, 17 ta) | 17 | 0 | 5 | 12 |
| Mashinalar (ulush, 40 ta) | 40 | 3 (taksi, avtomaktab, yoqilg'i) | 10 | 27 |
| AI (ulush, 13 ta) | 13 | 0 | 2 | 11 |

## Xarita oqimi holati (13-dekabr, 18:55) — faqat chindan bitganlari "bitdi"

Raqamlar plan-doc "Bugungi ro'yxat (13-dekabr)" bo'yicha.

**Xarita 1–282, mening ulushim: 213 band** (o'yin oqimiga: 45–62, 79, 122–139, 148–151, 175–182, 261–280)
- Bitdi (16): 1, 2, 3, 7, 12, 36, 40, 42, 63, 82, 83, 192, 253, 254, 255, 256
- Qisman (43): 4, 8, 9, 15–25, 27, 29, 31, 33, 37, 41, 44, 64, 66, 70, 77, 78, 86, 88, 94, 104, 109, 157, 158, 159, 164, 183, 185, 188, 189, 190, 258, 259, 282
- Qolgan (154): 5,6,10,11,13,14,26,28,30,32,34,35,38,39,43,65,67,68,69,71,72,73,74,75,76,80,81,84,85,87,89,90,91,92,93,95,96,97,98,99,100,101,102,103,105,106,107,108,110,111,112,113,114,115,116,117,118,119,120,121,140,141,142,143,144,145,146,147,152,153,154,155,156,160,161,162,163,165,166,167,168,169,170,171,172,173,174,184,186,187,191,193,194,195,196,197,198,199,200,201,202,203,204,205,206,207,208,209,210,211,212,213,214,215,216,217,218,219,220,221,222,223,224,225,226,227,228,229,230,231,232,233,234,235,236,237,238,239,240,241,242,243,244,245,246,247,248,249,250,251,252,257,260,281

**Optimizatsiya 1–43, 55–59: 48 band**
- Bitdi (20): 1, 2, 3, 5, 9, 12, 13, 16, 17, 18, 19, 22, 26, 29, 35, 36, 39, 40, 42, 58
- Qisman (23): 4, 6, 7, 8, 10, 11, 14, 20, 21, 23, 24, 25, 27, 28, 30, 31, 32, 33, 34, 37, 41, 55, 56
- Qolgan (5): 15 (okklyuziya), 38 (baked GI), 43, 57 (RTX 3050 da 60 FPS hali yo'q, ~30), 59

**Yangi ro'yxatlar (18:41–18:46), mening ulushim, ish endi boshlandi**
- Svetoforlar 1–22: bitdi 0, qisman 3 (9, 11, 21), qolgan 19
- Mashinalar 33–42, 48–49 (12): bitdi 0, qisman 3 (33, 48, 49), qolgan 9
- NPC (8–19, 23–25, 38–47, 49; 26 band): bitdi 0, qisman 4 (16, 46, 47, 49), qolgan 22
- O'yin AI (1–19, 29–34, 38–40; 28 band): bitdi 0, qisman 3 (14, 38, 39), qolgan 25
