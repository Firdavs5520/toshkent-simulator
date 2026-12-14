extends SceneTree
## Ko'zgu (qahramon sozlash) mantiqi: saqlash tekshiruvi, tayyor obrazlar, tasodifiy, ism tekshiruvi.
## Ishga tushirish: godot --headless -s tests/unit/hero/test_hero.gd

const Hero = preload("res://scripts/hero.gd")
const Creator = preload("res://scripts/creator.gd")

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
	print("RESULT fails=%d" % fails)
	quit()
