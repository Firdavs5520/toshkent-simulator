extends SceneTree
## Odamlar xilma-xilligi testi (master 1226, 1236, 1237): har odamning o'z skeleti, oyoq yerda qoladi,
## yonma-yon bir xil model chiqmaydi, 100 odamda bir xil ko'rinish kam.
## Ishga tushirish: godot --headless --path . -s tests/unit/people/test_body_shape.gd

const Humanoid = preload("res://scripts/humanoid.gd")
const BodyShape = preload("res://scripts/body_shape.gd")

var fails := 0

func check(cond: bool, msg: String) -> void:
	print(("PASS " if cond else "FAIL ") + msg)
	if not cond:
		fails += 1

## Idle animatsiyasining birinchi kadrida: [o'ng to'piq balandligi, pelvis balandligi] (dunyo, m).
func _pose(body: Dictionary):
	var opts := {"female": false}
	if not body.is_empty():
		opts["body"] = body
	var p := Humanoid.build(Color.WHITE, Color.GRAY, Color(0.8, 0.6, 0.46), Color.BLACK, opts)
	root.add_child(p)
	var ap: AnimationPlayer = p.get_meta("ap")
	ap.play(&"Idle")
	await process_frame
	ap.seek(0.0, true)
	ap.advance(0.0)
	var sk: Skeleton3D = p.find_child("Skeleton3D", true, false)
	# skelet fazosida (bo'y koeffitsienti 1.0, shuning uchun dunyo bilan bir xil masshtab)
	var foot := sk.get_bone_global_pose(sk.find_bone("foot_r")).origin.y
	var pel := sk.get_bone_global_pose(sk.find_bone("pelvis")).origin.y
	p.free()
	return [foot, pel]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	# 1. bir xil seed -> bir xil gavda (odam o'yin davomida o'zgarmaydi)
	var r1 := RandomNumberGenerator.new()
	r1.seed = 42
	var r2 := RandomNumberGenerator.new()
	r2.seed = 42
	check(BodyShape.roll(r1, 1, false, 0.3) == BodyShape.roll(r2, 1, false, 0.3), "bir xil seed bir xil gavda beradi")

	# 2. uzun oyoq: pelvis balandroq, to'piq esa yerda qoladi (oyoq yerga botmaydi / osilmaydi)
	var base: Array = await _pose({})
	var long := {"thigh": 1.06, "calf": 1.06, "torso": 1.0, "arm": 1.0, "head": 1.0, "neck": 1.0,
		"shoulder": 1.0, "hip": 1.0, "weight": 0.0, "muscle": 0.0, "slouch": 0.0, "tilt": 0.0}
	var lp: Array = await _pose(long)
	check(lp[1] > base[1] + 0.03, "uzun oyoqli odamning beli balandroq (%.3f > %.3f)" % [lp[1], base[1]])
	check(absf(lp[0] - base[0]) < 0.015, "uzun oyoqli odamning to'pig'i yerda (%.3f vs %.3f)" % [lp[0], base[0]])
	var short := long.duplicate()
	short["thigh"] = 0.94
	short["calf"] = 0.94
	var sp: Array = await _pose(short)
	check(absf(sp[0] - base[0]) < 0.015, "kalta oyoqli odamning to'pig'i yerda (%.3f vs %.3f)" % [sp[0], base[0]])

	# 3. 100 tasodifiy odam: tayyor model yonma-yon takrorlanmaydi, to'liq bir xil ko'rinish kam
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var prev := ""
	var adj := 0
	var sigs := {}
	var heights := {}
	for i in 100:
		var lk: Array = Humanoid.random_look(rng)
		var o: Dictionary = lk[4]
		var c: String = o.get("char", "")
		if c != "" and c == prev:
			adj += 1
		if c != "":
			prev = c
		var b: Dictionary = o["body"]
		var sig := "%s|%s|%s|%s|%d|%d" % [c if c != "" else "base" + (lk[0] as Color).to_html() + (lk[1] as Color).to_html(), o.get("tint_top", ""), o.get("tint_low", ""), o.get("hat", ""),
			roundi(float(o["height"]) * 50.0), roundi(float(b["thigh"]) * 50.0)]
		sigs[sig] = int(sigs.get(sig, 0)) + 1
		heights[roundi(float(o["height"]) * float(b["thigh"]) * 100.0)] = true
	var dup := 0
	for s in sigs:
		if int(sigs[s]) > 1:
			dup += int(sigs[s])
	print("INFO 100 odamda takroriy ko'rinish: %d%%, bo'y turlari: %d" % [dup, heights.size()])
	check(adj == 0, "bir xil tayyor model ketma-ket chiqmaydi (%d)" % adj)
	check(dup <= 5, "100 odamda to'liq bir xil ko'rinish 5%% dan kam (%d%%)" % dup)
	check(heights.size() >= 12, "kamida 12 xil bo'y-oyoq nisbati (%d)" % heights.size())
	# qishda kalta shim/futbolka yo'q, ko'pchilik bosh kiyimda (1231)
	Humanoid.season = "Qish"
	var wr := RandomNumberGenerator.new()
	wr.seed = 11
	var summer := 0
	var hats := 0
	for i in 100:
		var o: Dictionary = Humanoid.random_look(wr)[4]
		summer += 1 if Humanoid.SUMMER_CHARS.has(o.get("char", "")) else 0
		hats += 1 if o.has("hat") else 0
	Humanoid.season = ""
	check(summer == 0, "qishda yozgi kiyimli model yo'q (%d)" % summer)
	check(hats >= 45, "qishda kamida 45%% bosh kiyimda (%d)" % hats)
	print("RESULT fails=%d" % fails)
	quit()
