extends SceneTree
## Ko'zgu (qahramon sozlash) mantiqi: saqlash tekshiruvi, tayyor obrazlar, tasodifiy, ism tekshiruvi.
## Ishga tushirish: godot --headless -s tests/unit/hero/test_hero.gd

const Hero = preload("res://scripts/hero.gd")
const Creator = preload("res://scripts/creator.gd")
const HeroMesh = preload("res://scripts/hero_mesh.gd")

var fails := 0

func check(cond: bool, msg: String) -> void:
	print(("PASS " if cond else "FAIL ") + msg)
	if not cond:
		fails += 1

func _valid(h: Dictionary) -> bool:
	return Hero.sanitize(h) == h

func _init() -> void:
	var d := Hero.default_hero()
	check(_valid(d), "default_hero toza")
	check(Hero.sanitize(null) == d, "lug'at emas -> odatiy")
	var bad := d.duplicate(true)
	bad["hair"] = "res://evil.tscn"
	bad["skin"] = 99
	bad["face"]["jaw"] = 7.0
	bad["mon"] = 2
	bad["day"] = 31
	bad["year"] = 1900
	bad["place"] = -3
	bad["junk"] = "x"
	var s := Hero.sanitize(bad)
	check(s["hair"] == d["hair"], "noma'lum soch -> odatiy")
	check(s["skin"] == Hero.SKINS.size() - 1, "teri chegarada")
	check(s["face"]["jaw"] == 1.0, "yuz surgichi -1..1")
	check(s["year"] == 1985 and s["day"] <= 28, "sana to'g'rilandi (fevral)")
	check(s["place"] == 0, "joy chegarada")
	check(not s.has("junk"), "begona kalit tashlandi")
	for i in Hero.PRESETS.size():
		check(_valid(Hero.preset(i, d)), "obraz %d toza" % i)
	var pf := Hero.preset(Hero.PRESETS.size() - 1, d)
	check(int(pf["sex"]) == 1 and pf["beard"] == "yoq" and String(pf["ota"]).ends_with("qizi"), "qiz obrazi: jins, soqolsiz, qizi")
	check(int(Hero.preset(0, pf)["sex"]) == 0, "yigit obraziga qaytish")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ok := true
	for i in 50:
		var r := Hero.randomize(d, rng)
		Hero.random_name(r, rng)
		ok = ok and _valid(r) and Creator.name_ok(r["ism"]) and Creator.name_ok(r["fam"]) and Creator.name_ok(r["ota"])
	check(ok, "50 tasodifiy qahramon toza")
	check(Creator.name_ok("O'tkir") and not Creator.name_ok("A") and not Creator.name_ok("Иван") and not Creator.name_ok("x1"), "ism tekshiruvi")
	var o := Hero.opts(d)
	check(o.has("hero") and o.has("body") and o["body"]["muscle"] >= 0.0, "Humanoid opts")
	# qiz qahramon: erkak fazosiga akslantirish qaytariladigan, jins almashsa ism/soqol mos
	var worst := 0.0
	for q in [Vector3(0.0, 1.656, 0.07), Vector3(0.4, 1.418, -0.05), Vector3(-0.11, 0.5, 0.0), Vector3(0.14, 1.0, 0.1), Vector3(0.05, 1.76, -0.1)]:
		worst = maxf(worst, (HeroMesh.from_m(HeroMesh.to_m(q)) - q).length())
	check(worst < 0.0005, "to_m/from_m qaytadi (%.5f)" % worst)
	check(absf(HeroMesh.to_m(Vector3(0, 1.656, 0)).y - 1.6986) < 0.0005, "ayol ko'zi erkak ko'zi balandligida")
	var fh := d.duplicate(true)
	fh["beard"] = "qalin"
	Hero.set_sex(fh, 1)
	check(fh["sex"] == 1 and fh["beard"] == "yoq" and String(fh["ota"]).ends_with("qizi") and String(fh["fam"]).ends_with("a"), "qizga o'tish")
	check(Hero.NAMES_F.has(fh["ism"]) and _valid(Hero.sanitize(fh)), "qiz ismi va toza")
	check(Hero.opts(fh)["female"] == true, "opts female")
	Hero.set_sex(fh, 0)
	check(String(fh["ota"]).ends_with("o'g'li") and fh["fam"] == d["fam"], "yigitga qaytish")
	var L = preload("res://scripts/lang.gd")
	L.female = true
	check(L.g("Kel, uka, o'tir.") == "Kel, singlim, o'tir." and L.g("Bratan, rekord!") == "Singlim, rekord!", "qizga murojaat")
	check(L.g("Aka, mashinangiz tayyor!") == "Opa, mashinangiz tayyor!" and L.g("Botir aka keldi") == "Botir aka keldi", "aka -> opa, ism tegilmaydi")
	check(L.g("Botir aka, Shimol yigitlari") == "Botir aka, Shimol yigitlari", "ism va boshqa so'zlar tegilmaydi")
	L.female = false
	check(L.g("Kel, uka") == "Kel, uka", "yigitda o'zgarmaydi")
	print("RESULT fails=%d" % fails)
	quit()
