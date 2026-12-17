extends SceneTree
## Yo'l rejasi testi: piyoda / avtobus / o'tishli avtobus / metro (bepul o'tish) / taksi tanlovi.
## Ishga tushirish: godot --headless -s tests/unit/transit/test_transit_plan.gd

const TP = preload("res://scripts/transit_plan.gd")

var fails := 0

func check(cond: bool, msg: String) -> void:
	print(("PASS " if cond else "FAIL ") + msg)
	if not cond:
		fails += 1

## To'g'ri chiziqli yo'nalish: bekatlar har 400 m da (osm_buses.lines shakli).
func _line(ref: String, a: Vector2, b: Vector2, n: int) -> Dictionary:
	var stops: Array = []
	for i in n:
		var k := float(i) / float(n - 1)
		stops.append({"s": a.distance_to(b) * k, "p": a.lerp(b, k), "name": "%s-%d" % [ref, i]})
	return {"ref": ref, "stops": stops}

func _init() -> void:
	var lines := [_line("5", Vector2(0, 0), Vector2(4000, 0), 11), _line("17", Vector2(4000, 0), Vector2(4000, 4000), 11)]
	var metro := [["Chorsu", Vector2(0, 3000)], ["Gʻafur Gʻulom", Vector2(1500, 3000)], ["Alisher Navoiy", Vector2(3000, 3000)],
		["Paxtakor", Vector2(3100, 3150)]]
	# qisqa yo'l: faqat piyoda (+ taksi)
	var o := TP.options(Vector2(10, 5), Vector2(300, 5), lines, metro)
	check(o.size() == 2 and o[0]["kind"] == "walk" and o[1]["kind"] == "taxi", "300 m: piyoda va taksi")
	# bitta avtobus: 3.6 km bitta yo'nalish bo'ylab
	var p := TP.plan(Vector2(30, 40), Vector2(3600, 40), lines, metro)
	check(p["kind"] == "bus", "3.6 km bir yo'nalishda: avtobus (%s)" % p["kind"])
	var bl: Dictionary = p["legs"][1]
	check(bl["ref"] == "5" and int(bl["board"]) == 0 and int(bl["alight"]) == 9, "№5: 0-bekatdan 9-bekatgacha (%s->%s)" % [bl.get("board"), bl.get("alight")])
	check(p["cost"] == TP.BUS_FARE, "avtobus narxi bitta yo'l kira")
	# o'tishli: 5 dan 17 ga burchakda
	var p2 := TP.plan(Vector2(30, 40), Vector2(3960, 3600), lines, metro)
	var kinds: Array = p2["legs"].map(func(l): return l["kind"])
	check(p2["kind"] == "bus2" and kinds.count("bus") == 2, "burchakdan o'tib: ikki avtobus (%s)" % [kinds])
	check(p2["cost"] == 2 * TP.BUS_FARE, "ikki avtobus ikki yo'l kira")
	# metro: Chorsu -> Paxtakor = ko'k liniya, Alisher Navoiy da qizilga bepul o'tish
	var mp := TP.metro_path("Chorsu", "Paxtakor")
	check(int(mp.get("hops", -1)) == 3 and "Alisher Navoiy" in String(mp.get("via", "")), "Chorsu->Paxtakor 3 hop, o'tish Alisher Navoiy (%s)" % [mp])
	check(TP.metro_path("Gʻafur Gʻulom", "Chorsu").get("hops", -1) == 1, "G'afur G'ulom (ʻ bilan) topiladi, Chorsuga 1 hop")
	check(TP.metro_path("Chorsu", "Nomalum").is_empty(), "noma'lum bekat: yo'l yo'q")
	var pm := TP.plan(Vector2(20, 3010), Vector2(3100, 3170), lines, metro)
	check(pm["kind"] == "metro", "metro bekatlari orasida: metro (%s)" % pm["kind"])
	check(pm["cost"] == TP.METRO_FARE, "metro o'tish bilan ham bitta to'lov (%d)" % pm["cost"])
	# taksi doim bor, narxi masofaga bog'liq
	var ot := TP.options(Vector2(0, 0), Vector2(3000, 0), lines, metro)
	var tx: Dictionary = ot[ot.size() - 1]
	check(tx["kind"] == "taxi" and tx["cost"] > TP.taxi_fare(Vector2.ZERO, Vector2(1000, 0)), "taksi oxirida, uzoqqa qimmatroq (%d)" % tx["cost"])
	check(TP.summary(p).begins_with("piyoda") or "avtobus" in TP.summary(p), "qisqa matn: " + TP.summary(p))
	print("RESULT fails=%d" % fails)
	quit(1 if fails > 0 else 0)
