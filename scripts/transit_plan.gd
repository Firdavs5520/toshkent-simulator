extends RefCounted
## Jamoat transporti yo'l rejasi (mashinasi yo'q odam Toshkentda qanday yuradi): piyoda, avtobus
## (bitta o'tish bilan), metro (liniyalar orasida o'tish bepul) va taksi. Faqat ma'lumot bilan ishlaydi:
## sahna yo'q, shuning uchun unit testda sinanadi (tests/unit/transit/test_transit_plan.gd).
##
## plan(from, to, lines, metro) -> {legs: [...], secs, cost, kind}
##   leg: {kind: "walk"|"bus"|"metro", from, to, secs, ...}
##   bus leg: ref, line (lines indeksi), board (bekat indeksi), alight, board_name, alight_name, stops (necha bekat)
##   metro leg: from_st, to_st (city.metro indekslari), via (o'tish bekati nomi yoki "")
## options(...) -> bir nechta variant (eng tezdan), taksi bilan birga: telefon ilovasi shu ro'yxatni ko'rsatadi.
##
## Vaqtlar REAL soniyada (o'yinda 1 soniya = 1 daqiqa): piyoda 2.2 m/s (on_foot.WALK), yo'l egriligi 1.3.

const WALK_V := 2.2
const DETOUR := 1.3
const BUS_V := 5.5           # o'rtacha (svetofor va bekatlar bilan; --bustest: 1.6 km ~300 s), osm_buses.CRUISE 10.5
const BUS_WAIT := 30.0       # bekatda o'rtacha kutish (transport.gd jadval kafolati 25 s)
const BUS_FARE := 2000
const METRO_FARE := 2000     # bir marta to'lanadi, liniyadan liniyaga o'tish bepul
const METRO_FIXED := 55.0    # kassa + turniket + eskalator + poyezd kutish + chiqish (metro_station.gd)
const METRO_HOP := 14.0      # bir bekat oralig'i (RIDE_T 12 s + to'xtash)
const MAX_WALK := 800.0      # bekatgacha piyoda eng ko'pi
const XFER_R := 160.0        # avtobusdan avtobusga o'tish: bekatlar orasi
const XFER_PEN := 20.0       # o'tishda ortiqcha "noqulaylik" (soniya)
const TAXI_BASE := 6000
const TAXI_KM := 2500
const TAXI_WAIT := 25.0
const TAXI_V := 9.0

## Toshkent metrosining haqiqiy liniyalari (tartib bilan). O'yinda faqat xaritada bor bekatlar ishlatiladi.
const METRO_LINES := [
	{"name": "O'zbekiston", "col": Color(0.16, 0.42, 0.85), "st": ["Beruniy", "Tinchlik", "Chorsu", "G'afur G'ulom",
		"Alisher Navoiy", "O'zbekiston", "Kosmonavtlar", "Oybek", "Toshkent", "Mashinasozlar", "Do'stlik"]},
	{"name": "Chilonzor", "col": Color(0.85, 0.2, 0.18), "st": ["Olmazor", "Chilonzor", "Mirzo Ulug'bek", "Novza",
		"Milliy bog'", "Bunyodkor", "Paxtakor", "Mustaqillik maydoni", "Amir Temur xiyoboni", "Hamid Olimjon",
		"Pushkin", "Buyuk Ipak Yo'li"]},
	{"name": "Yunusobod", "col": Color(0.2, 0.62, 0.32), "st": ["Turkiston", "Yunusobod", "Shahriston", "Bodomzor",
		"Minor", "Abdulla Qodiriy", "Yunus Rajabiy", "Ming O'rik"]},
]
## Piyoda o'tish yo'laklari (bir bekat ikki nom bilan): to'lov qayta olinmaydi.
const METRO_XFER := [["Alisher Navoiy", "Paxtakor"], ["Amir Temur xiyoboni", "Yunus Rajabiy"], ["Oybek", "Ming O'rik"]]


## Nomni solishtirish uchun: kichik harf, tutuq belgilarsiz, kirilcha emas.
static func norm(s: String) -> String:
	var t := s.to_lower()
	for ch in ["ʻ", "ʼ", "'", "`", "’", "‘", " metro bekati", " metrosi", " ", "-"]:
		t = t.replace(ch, "")
	return t


## Bekat nomi -> [liniya, tartib] ro'yxati (o'tish bekati ikki liniyada bo'ladi). Topilmasa [].
static func metro_slots(name: String) -> Array:
	var out: Array = []
	var n := norm(name)
	for li in METRO_LINES.size():
		var sts: Array = METRO_LINES[li]["st"]
		for k in sts.size():
			if norm(sts[k]) == n:
				out.append([li, k])
	return out


static func line_of(name: String) -> int:
	var s := metro_slots(name)
	return int(s[0][0]) if not s.is_empty() else -1


## Ikki metro bekati orasidagi yo'l: {hops, via} yoki {} (bog'lanmagan). O'tish yo'lagi 1 hop + via nomi.
static func metro_path(a: String, b: String) -> Dictionary:
	var sa := metro_slots(a)
	var sb := metro_slots(b)
	if sa.is_empty() or sb.is_empty() or norm(a) == norm(b):
		return {}
	var best := {}
	for x in sa:
		for y in sb:
			if x[0] == y[0]:
				var h := absi(int(x[1]) - int(y[1]))
				if best.is_empty() or h < int(best["hops"]):
					best = {"hops": h, "via": ""}
	for xf in METRO_XFER:
		for pair in [[xf[0], xf[1]], [xf[1], xf[0]]]:
			var p1 := metro_slots(pair[0])
			var p2 := metro_slots(pair[1])
			for x in sa:
				for y in sb:
					if p1.is_empty() or p2.is_empty() or x[0] != p1[0][0] or y[0] != p2[0][0] or x[0] == y[0]:
						continue
					var h := absi(int(x[1]) - int(p1[0][1])) + 1 + absi(int(y[1]) - int(p2[0][1]))
					if best.is_empty() or h < int(best["hops"]):
						best = {"hops": h, "via": String(pair[0]) + " – " + String(pair[1])}
	return best


static func walk_secs(a: Vector2, b: Vector2) -> float:
	return a.distance_to(b) * DETOUR / WALK_V


static func _walk(a: Vector2, b: Vector2) -> Dictionary:
	return {"kind": "walk", "from": a, "to": b, "secs": walk_secs(a, b)}


static func taxi_fare(a: Vector2, b: Vector2) -> int:
	return int(round((TAXI_BASE + a.distance_to(b) * DETOUR / 1000.0 * TAXI_KM) / 500.0)) * 500


static func _finish(legs: Array, kind: String) -> Dictionary:
	var secs := 0.0
	var cost := 0
	var metro_paid := false
	for l in legs:
		secs += float(l["secs"])
		if l["kind"] == "bus":
			cost += BUS_FARE
		elif l["kind"] == "metro" and not metro_paid:
			cost += METRO_FARE
			metro_paid = true
	return {"legs": legs, "secs": secs, "cost": cost, "kind": kind}


## Eng yaxshi bitta avtobus varianti (o'tishsiz) va bitta o'tishli.
## lines: osm_buses.lines ({ref, stops: [{s, p, name}]}).
static func _bus_options(from: Vector2, to: Vector2, lines: Array) -> Array:
	var out: Array = []
	var board: Array = []    # [li, i, walk_secs]
	var alight: Array = []   # [li, j, walk_secs]
	for li in lines.size():
		var stops: Array = lines[li]["stops"]
		for i in stops.size():
			var p: Vector2 = stops[i]["p"]
			if p.distance_to(from) <= MAX_WALK:
				board.append([li, i, walk_secs(from, p)])
			if p.distance_to(to) <= MAX_WALK:
				alight.append([li, i, walk_secs(p, to)])
	# to'g'ridan-to'g'ri
	var best := {}
	for b in board:
		for a in alight:
			if a[0] != b[0] or int(a[1]) <= int(b[1]):
				continue
			var ln: Dictionary = lines[b[0]]
			var ride: float = (float(ln["stops"][a[1]]["s"]) - float(ln["stops"][b[1]]["s"])) / BUS_V
			var t: float = float(b[2]) + BUS_WAIT + ride + float(a[2])
			if best.is_empty() or t < float(best["t"]):
				best = {"t": t, "b": b, "a": a}
	if not best.is_empty():
		var ln: Dictionary = lines[best["b"][0]]
		var bp: Vector2 = ln["stops"][best["b"][1]]["p"]
		var ap: Vector2 = ln["stops"][best["a"][1]]["p"]
		out.append(_finish([_walk(from, bp), _bus_leg(lines, best["b"][0], best["b"][1], best["a"][1]), _walk(ap, to)], "bus"))
	# bitta o'tish bilan (birinchi avtobus i->j, ikkinchisi k->l, j va k yaqin)
	var best2 := {}
	for b in board:
		var l1: Dictionary = lines[b[0]]
		var s1: Array = l1["stops"]
		for j in range(int(b[1]) + 1, s1.size()):
			var pj: Vector2 = s1[j]["p"]
			var r1: float = (float(s1[j]["s"]) - float(s1[b[1]]["s"])) / BUS_V
			for a in alight:
				if a[0] == b[0]:
					continue
				var s2: Array = lines[a[0]]["stops"]
				for k in int(a[1]):
					var pk: Vector2 = s2[k]["p"]
					if pk.distance_to(pj) > XFER_R:
						continue
					var r2: float = (float(s2[a[1]]["s"]) - float(s2[k]["s"])) / BUS_V
					var t: float = float(b[2]) + BUS_WAIT + r1 + walk_secs(pj, pk) + BUS_WAIT + XFER_PEN + r2 + float(a[2])
					if best2.is_empty() or t < float(best2["t"]):
						best2 = {"t": t, "b": b, "j": j, "k": k, "a": a}
	if not best2.is_empty():
		var l1: Dictionary = lines[best2["b"][0]]
		var l2: Dictionary = lines[best2["a"][0]]
		var bp: Vector2 = l1["stops"][best2["b"][1]]["p"]
		var pj: Vector2 = l1["stops"][best2["j"]]["p"]
		var pk: Vector2 = l2["stops"][best2["k"]]["p"]
		var ap: Vector2 = l2["stops"][best2["a"][1]]["p"]
		out.append(_finish([_walk(from, bp), _bus_leg(lines, best2["b"][0], best2["b"][1], best2["j"]), _walk(pj, pk),
			_bus_leg(lines, best2["a"][0], best2["k"], best2["a"][1]), _walk(ap, to)], "bus2"))
	return out


static func _bus_leg(lines: Array, li: int, i: int, j: int) -> Dictionary:
	var ln: Dictionary = lines[li]
	var st: Array = ln["stops"]
	return {"kind": "bus", "ref": String(ln["ref"]), "line": li, "board": i, "alight": j,
		"from": st[i]["p"], "to": st[j]["p"], "board_name": String(st[i]["name"]), "alight_name": String(st[j]["name"]),
		"stops": j - i, "secs": BUS_WAIT + (float(st[j]["s"]) - float(st[i]["s"])) / BUS_V}


## metro: city.metro ([[nomi, Vector2], ...]).
static func _metro_option(from: Vector2, to: Vector2, metro: Array) -> Dictionary:
	var best := {}
	for a in metro.size():
		var pa: Vector2 = metro[a][1]
		if pa.distance_to(from) > MAX_WALK * 1.5:
			continue
		for b in metro.size():
			var pb: Vector2 = metro[b][1]
			if b == a or pb.distance_to(to) > MAX_WALK * 1.5:
				continue
			var mp := metro_path(String(metro[a][0]), String(metro[b][0]))
			if mp.is_empty():
				continue
			var ride := METRO_FIXED + METRO_HOP * float(mp["hops"]) + (25.0 if String(mp["via"]) != "" else 0.0)
			var t := walk_secs(from, pa) + ride + walk_secs(pb, to)
			if best.is_empty() or t < float(best["t"]):
				best = {"t": t, "a": a, "b": b, "ride": ride, "via": mp["via"], "hops": mp["hops"]}
	if best.is_empty():
		return {}
	var pa: Vector2 = metro[best["a"]][1]
	var pb: Vector2 = metro[best["b"]][1]
	return _finish([_walk(from, pa), {"kind": "metro", "from": pa, "to": pb, "from_st": best["a"], "to_st": best["b"],
		"board_name": String(metro[best["a"]][0]), "alight_name": String(metro[best["b"]][0]), "via": best["via"],
		"stops": best["hops"], "secs": best["ride"]}, _walk(pb, to)], "metro")


## Hamma variantlar, eng tezdan sekiniga. Taksi doim oxirida (pulli qulaylik).
static func options(from: Vector2, to: Vector2, lines: Array, metro: Array) -> Array:
	var out: Array = [_finish([_walk(from, to)], "walk")]
	out.append_array(_bus_options(from, to, lines))
	var mo := _metro_option(from, to, metro)
	if not mo.is_empty():
		out.append(mo)
	out.sort_custom(func(x, y): return float(x["secs"]) < float(y["secs"]))
	# yurish shart bo'lmagan qisqa yo'lda transport taklif qilinmaydi
	var d := from.distance_to(to)
	if d < 450.0:
		out = out.filter(func(o): return o["kind"] == "walk")
	var taxi := {"legs": [{"kind": "taxi", "from": from, "to": to, "secs": TAXI_WAIT + d * DETOUR / TAXI_V}],
		"secs": TAXI_WAIT + d * DETOUR / TAXI_V, "cost": taxi_fare(from, to), "kind": "taxi"}
	out.append(taxi)
	return out


## Pulsiz/arzon eng tez variant (taksi emas): missiya yo'riqnomasi shuni ko'rsatadi.
static func plan(from: Vector2, to: Vector2, lines: Array, metro: Array) -> Dictionary:
	for o in options(from, to, lines, metro):
		if o["kind"] != "taxi":
			return o
	return {}


static func mins(secs: float) -> String:
	return "%d daq" % maxi(1, int(round(secs / 60.0)))


## Bir qator: "Piyoda 3 daq → №5 avtobus (2 bekat) → piyoda 1 daq"
static func summary(o: Dictionary) -> String:
	var parts: PackedStringArray = []
	for l in o["legs"]:
		match String(l["kind"]):
			"walk":
				if float(l["secs"]) >= 20.0:
					parts.append("piyoda " + mins(float(l["secs"])))
			"bus":
				parts.append("№%s avtobus (%d bekat)" % [l["ref"], int(l["stops"])])
			"metro":
				parts.append("metro %s → %s" % [l["board_name"], l["alight_name"]])
			"taxi":
				parts.append("taksi")
	return " → ".join(parts)
