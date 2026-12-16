extends Node3D
const SpikeLog = preload("res://scripts/spike_log.gd")
## Ko'cha jihozlari va "qo'lda qo'yilgandek" detallar: skameykalar (ba'zilarida odamlar o'tirib
## gaplashadi, kuladi, choy ichadi), axlat qutilari, zanglagan kiosklar hazilli nomlar bilan,
## o'rik va chinor daraxtlari. Hammasi notekis: oraliqlar, burilish, qiyshayish tasodifiy.

const Humanoid = preload("res://scripts/humanoid.gd")
const StreetKit = preload("res://scripts/street_kit.gd")

var city
var main
var _rng := RandomNumberGenerator.new()
var _scenes := {}
var sitters: Array = []   # {node, anim}
var _t := 0.0

## Kiosk nomlari: mahalliy hazil, real brendlar yo'q
const KIOSKS := [
	["SOMSA BOBO", "Issiq somsa · tandirdan hozir chiqdi"],
	["GAZETA-JURNAL", "Kecha gazetasi yarim narxda"],
	["TELEFON TA'MIRI", "5 daqiqada! (aslida ertaga keling)"],
	["CHOYXONA \"DO'STLAR\"", "Choy bepul, gap pullik"],
	["KALIT YASASH", "Har qanday eshik · so'ramang qaysi"],
	["MUZQAYMOQ", "Plombir · 1990 yilgidek"],
	["SIM KARTA", "Raqam tanlang: 777 tugaydi"],
	["GUL DO'KONI", "Kechirim so'rash uchun ham"],
	["SHAURMA \"KATTA\"", "Kichigi yo'q"],
	["POYABZAL TA'MIRI", "Taqa, tovon, zamok · kutib turing"],
	["NON", "Patir non · Samarqanddan emas, lekin yaxshi"],
]

## Kiosk nomi -> o'zimiz yasagan model turi (street_kit.gd)
const KIOSK_KIND := {"SOMSA BOBO": "somsa", "GAZETA-JURNAL": "gazeta", "TELEFON TA'MIRI": "poyabzal", "CHOYXONA \"DO'STLAR\"": "somsa",
	"KALIT YASASH": "poyabzal", "MUZQAYMOQ": "muzqaymoq", "SIM KARTA": "gazeta", "GUL DO'KONI": "gul", "SHAURMA \"KATTA\"": "somsa", "NON": "somsa", "POYABZAL TA'MIRI": "poyabzal"}

## Skameykadagilar gapi (o'yinchi yaqinlashganda tepada chiqadi)
const BENCH_LINES := [
	"Bizning zamonda non besh tiyin edi...", "Kecha \"Paxtakor\" yutdi-ku, ko'rdingmi?", "Kelin topdingmi, bolam?",
	"Bu yo'lni uch marta asfalt qilishdi, uchalasida ham yomg'ir yog'di.", "Narxlar osmonda, biz yerda.",
	"Nevaram telefonda o'ynaydi, men skameykada.", "Qovun bu yil shirin, ammo qimmat.", "Hozirgi yoshlar shoshqaloq. Biz ham shunaqa edik.",
	"Avtobus keldimi? Yo'q? Bo'pti, gaplashib turamiz.", "Ana u mashinaga qara, ovozi traktorga o'xshaydi!",
]

func setup(c, m) -> void:
	city = c
	main = m
	_rng.seed = 4242
	if main.real_map:
		_setup_osm()
		return
	var grid := [-480.0, -240.0, 0.0, 240.0, 480.0]
	var benches := 0
	for g in city.GL:
		for ax in [true, false]:
			for side in [1.0, -1.0]:
				var a := -460.0 + _rng.randf_range(0.0, 40.0)
				while a < 460.0:
					var near_x := false
					for s in grid:
						if absf(a - s) < 26.0:
							near_x = true
					if not near_x:
						var r := _rng.randf()
						if r < 0.55:
							_bench(ax, g, side, a)
							benches += 1
						elif r < 0.68:
							_kiosk(ax, g, side, a)
						elif r < 0.85:
							_tree(ax, g, side, a)
					a += _rng.randf_range(38.0, 75.0)
	print("DECOR benches=", benches, " sitters=", sitters.size())

## Haqiqiy xarita: o'yin boshlanadigan joy (Chilonzor) va Chorsu atrofidagi ko'chalar trotuari bo'ylab.
var _osm := false
var _o_base := Vector3.ZERO   # trotuarning tashqi cheti
var _o_n := Vector2.ZERO      # yo'ldan tashqariga normal

func _setup_osm() -> void:
	_osm = true
	var g = city.graph
	var benches := 0
	var placed := 0
	var centers := [city.spawn, main.real_xy(Vector2(360, 360)), Vector2.ZERO]
	var seen := {}
	for ci in centers.size():
		var cpos: Vector2 = centers[ci]
		var edges: Array = g.edges_near(cpos, 1400.0 if ci == 0 else 600.0)
		for e in edges:
			if seen.has(e) or int(g.e_rank[e]) < 2 or float(g.e_sw[e]) <= 0.0 or float(g.e_len[e]) < 70.0:
				continue
			seen[e] = true
			for side in [1, -1]:
				var half := float(g.carriage_width(e)) / 2.0 + float(g.e_sw[e])
				var line: PackedVector2Array = g.offset_line(g.e_pts[e], half * side)
				var L := 0.0
				for i in line.size() - 1:
					L += line[i].distance_to(line[i + 1])
				var a := 26.0 + _rng.randf_range(0.0, 30.0)
				while a < L - 26.0:
					var r := _rng.randf()
					var pd := _along(line, a)
					_o_base = Vector3(pd[0].x, 0, pd[0].y)
					var t: Vector2 = pd[1]
					_o_n = Vector2(-t.y, t.x) * float(side)
					# yo'lning chap/o'ng tomoni offset_line belgisiga bog'liq: normal yo'l markazidan uzoqlashsin
					var mid: Vector2 = _along(g.e_pts[e], minf(a, float(g.e_len[e]) - 1.0))[0]
					if (pd[0] - mid).dot(_o_n) < 0.0:
						_o_n = -_o_n
					if r < 0.5 and benches < 220:
						_bench(true, 0.0, 1.0, 0.0)
						benches += 1
					elif r < 0.62:
						_kiosk(true, 0.0, 1.0, 0.0)
					# daraxtlar haqiqiy xaritada osm_city ko'cha qatorlaridan (eman modeli qora va past poligonli ko'rinardi)
					placed += 1
					a += _rng.randf_range(40.0, 80.0)
				if placed > 700:
					break
	print("DECOR(osm) benches=", benches, " sitters=", sitters.size(), " placed=", placed)

## Siniq chiziq bo'ylab d masofadagi nuqta va yo'nalish: [Vector2, Vector2]
func _along(line: PackedVector2Array, d: float) -> Array:
	for i in line.size() - 1:
		var sl := line[i].distance_to(line[i + 1])
		if d <= sl or i == line.size() - 2:
			var t := (line[i + 1] - line[i]).normalized()
			return [line[i] + t * minf(d, sl), t]
		d -= sl
	return [line[0], Vector2.RIGHT]

## Ko'cha chizig'idan (g) chetga (side) off metr, along bo'ylab: dunyo nuqtasi
func _pt(ax: bool, g: float, side: float, along: float, off: float) -> Vector3:
	if _osm:
		var k := off - 13.6
		return _o_base + Vector3(_o_n.x, 0, _o_n.y) * k
	if ax:
		return Vector3(along, 0, g + side * off)
	return Vector3(g + side * off, 0, along)

## Yo'lga qarab turadigan burchak
func _face_road(ax: bool, side: float) -> float:
	if _osm:
		return atan2(-_o_n.x, -_o_n.y)
	if ax:
		return 0.0 if side < 0.0 else PI
	return PI / 2.0 if side < 0.0 else -PI / 2.0

func _inst(name: String) -> Node3D:
	var path := "res://assets/decor/" + name + ".glb"
	if ResourceLoader.exists("res://assets/props/courtyard/" + name + ".glb"):
		path = "res://assets/props/courtyard/" + name + ".glb"
	if not _scenes.has(path):
		if not ResourceLoader.exists(path):
			return null
		_scenes[path] = load(path)
	var n: Node3D = (_scenes[path] as PackedScene).instantiate()
	_far(n, 130.0)
	return n

func _far(n: Node, d: float) -> void:
	if n is GeometryInstance3D:
		var gi: GeometryInstance3D = n
		gi.visibility_range_end = d
		gi.visibility_range_end_margin = 10.0
		gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	for c in n.get_children():
		_far(c, d)

func _bench(ax: bool, g: float, side: float, a: float) -> void:
	# o'zimiz yasagan skameyka (assets/props/courtyard, CC0): internetdan olingan prop_bench olib tashlandi
	var b := _inst("bench_park_armrest" if _rng.randf() < 0.6 else "bench_soviet_concrete")
	if b == null:
		return
	var bp := _pt(ax, g, side, a, 13.9 + _rng.randf_range(-0.15, 0.2))
	if _osm and not _clear_of_roads(Vector2(bp.x, bp.z), 1.2):
		b.queue_free()
		return
	var root := Node3D.new()
	add_child(root)
	root.position = bp
	root.rotation.y = _face_road(ax, side) + _rng.randf_range(-0.06, 0.06)
	root.add_child(b)
	# yonida axlat qutisi (ba'zan ag'darilgan yoki to'lib ketgan)
	if _rng.randf() < 0.6:
		var t := _inst("trash_urn_concrete")
		if t:
			t.position = Vector3(1.45 * (1.0 if _rng.randf() < 0.5 else -1.0), 0.0, 0.05)
			t.rotation.y = _rng.randf() * TAU
			root.add_child(t)
	# o'tirganlar: suhbat, kulgi, choy, telefon
	if sitters.size() < 34 and _rng.randf() < 0.45:
		var n := 1 if _rng.randf() < 0.55 else 2
		for k in n:
			var lk: Array = Humanoid.random_look(_rng)
			# skameykada asosan keksalar (qoida 15): 2/3 hollarda keksa chiqquncha qayta tanlanadi
			if _rng.randf() < 0.66:
				for t in 6:
					if int(lk[4]["age"]) == 2:
						break
					lk = Humanoid.random_look(_rng)
			var p := Humanoid.build(lk[0], lk[1], lk[2], lk[3], lk[4])
			root.add_child(p)
			var x := (-0.45 + k * 0.9) if n == 2 else _rng.randf_range(-0.4, 0.4)
			p.position = Vector3(x, -0.03, -0.06)   # suyanchiqqa yaqin, o'rindiq ustida (oldinroqda osilib turardi)
			p.rotation.y = 0.0 + _rng.randf_range(-0.15, 0.15) + (0.35 * (1.0 if k == 0 else -1.0) if n == 2 else 0.0)
			var anims := ["M_SitTalk", "M_SitLaugh", "M_Sit"] if n == 2 else ["M_Sit", "M_SitDrink", "M_Sit", "M_SitAngry"]
			var an: String = anims[_rng.randi() % anims.size()]
			Humanoid.play(p, an)
			if an == "M_SitDrink":
				Humanoid.prop(p, "cup", true)
			sitters.append({"node": p, "anim": an, "said": 0.0, "cool": _rng.randf_range(0.0, 6.0), "bubble": null})

## Nuqta hech bir ko'chaning qatnov qismi (va margin) ichida emasmi: chorrahalarda boshqa yo'llar ham tekshiriladi
func _clear_of_roads(p: Vector2, margin: float) -> bool:
	var g = city.graph
	for e in g.edges_near(p, 45.0):
		var lim := float(g.carriage_width(e)) / 2.0 + margin
		var line: PackedVector2Array = g.e_pts[e]
		for i in line.size() - 1:
			var ab: Vector2 = line[i + 1] - line[i]
			var L2 := ab.length_squared()
			if L2 < 0.0001:
				continue
			var t := clampf((p - line[i]).dot(ab) / L2, 0.0, 1.0)
			if p.distance_to(line[i] + ab * t) < lim:
				return false
	return true

func _kiosk(ax: bool, g: float, side: float, a: float) -> void:
	# o'zimiz yasagan kiosklar (scripts/street_kit.gd): internetdan olingan zanglagan kiosk olib tashlandi
	var info: Array = KIOSKS[_rng.randi() % KIOSKS.size()]
	var kind: String = KIOSK_KIND.get(String(info[0]), "gazeta")
	var kp := _pt(ax, g, side, a, 14.7 + _rng.randf_range(0.0, 0.4))
	if _osm and not _clear_of_roads(Vector2(kp.x, kp.z), 3.2):
		return   # chorraha yoki boshqa ko'chaning yo'li ustiga tushdi
	var col: Color = [Color(0.08, 0.08, 0.08), Color(0.06, 0.34, 0.24), Color(0.62, 0.08, 0.06), Color(0.08, 0.18, 0.45)][_rng.randi() % 4]
	var root: Node3D = StreetKit.kiosk(kind, info[0], info[1], col)
	add_child(root)
	root.position = kp
	root.rotation.y = _face_road(ax, side) + _rng.randf_range(-0.05, 0.05)
	root.add_to_group("kiosk")

func _tree(ax: bool, g: float, side: float, a: float) -> void:
	var pick := _rng.randf()
	var name := "tree_cherry" if pick < 0.5 else "tree_oak"
	var t := _inst(name)
	if t == null:
		return
	var h := _rng.randf_range(4.0, 6.0) if name == "tree_cherry" else _rng.randf_range(7.0, 10.0)
	var src_h := 3.76 if name == "tree_cherry" else 0.94
	t.scale = Vector3.ONE * (h / src_h)
	if name == "tree_oak":
		t.position.y = 0.444 * h / src_h
	t.position += _pt(ax, g, side, a, 15.0 + _rng.randf_range(0.0, 2.5))
	t.rotation.y = _rng.randf() * TAU
	add_child(t)
	_far(t, 220.0)

## Uzoqdagi o'tirganlarning animatsiyasi to'xtatiladi va yashiriladi.
func _process(delta: float) -> void:
	SpikeLog.begin("decor:p")
	_sl_process(delta)
	SpikeLog.end()

func _sl_process(delta: float) -> void:
	if main == null or not main.running:
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	var pp: Vector3 = main.player_pos()
	for s in sitters:
		var n: Node3D = s["node"]
		var d := n.global_position.distance_to(pp)
		n.visible = d < 90.0
		Humanoid.set_active(n, d < 60.0)
		if d < 60.0:
			Humanoid.play(n, s["anim"])
		# gap: yaqinda bo'lsa vaqti-vaqti bilan
		s["cool"] = float(s["cool"]) - 0.5
		var b: Label3D = s["bubble"]
		if b and b.visible:
			s["said"] = float(s["said"]) - 0.5
			b.visible = s["said"] > 0.0
		if d < 11.0 and s["cool"] <= 0.0 and main.hud and main.hud.overhear("Skameykada", BENCH_LINES[_rng.randi() % BENCH_LINES.size()]):
			if b == null:
				b = Humanoid.talk_mark(n, 1.45)
				s["bubble"] = b
			b.visible = true
			s["said"] = 3.5
			s["cool"] = _rng.randf_range(9.0, 16.0)
