extends SceneTree
## Ko'zgu: hamma yuz va gavda slayderlari -1 va +1 da ham animatsiya buzilmaydi
## (oyoq yerda qoladi, NaN yo'q). Master 1130.
## Ishga tushirish: godot --headless -s tests/unit/hero/test_extremes.gd

const Humanoid = preload("res://scripts/humanoid.gd")
const Hero = preload("res://scripts/hero.gd")
const HeroMesh = preload("res://scripts/hero_mesh.gd")

var fails := 0

func check(cond: bool, msg: String) -> void:
	print(("PASS " if cond else "FAIL ") + msg)
	if not cond:
		fails += 1

## Bir qahramon: anim davomida oyoq suyaklarining eng past va baland nuqtasi.
func _feet(w: Node3D, sex: int, v: float, an: String) -> Vector3:
	var h := Hero.default_hero()
	Hero.set_sex(h, sex)
	for b in Hero.BODY:
		h["body"][b[0]] = v
	for f in HeroMesh.FACE:
		h["face"][f[0]] = v
	var m: Node3D = Humanoid.build(Color.WHITE, Color.WHITE, Hero.skin_col(h), Hero.hair_col(h), Hero.opts(h))
	w.add_child(m)
	var ap: AnimationPlayer = m.get_meta("ap", null)
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	ap.play(an)
	var lo := 9.0
	var hi := -9.0
	var nan := 0.0
	for i in 30:
		await process_frame
		for fb in ["foot_l", "foot_r", "ball_l", "ball_r"]:
			var bi := sk.find_bone(fb)
			if bi < 0:
				continue
			var y := (sk.global_transform * sk.get_bone_global_pose(bi)).origin.y
			if is_nan(y):
				nan = 1.0
			lo = minf(lo, y)
			hi = maxf(hi, y)
	m.queue_free()
	return Vector3(lo, hi, nan)

func _init() -> void:
	await process_frame
	var w := Node3D.new()
	get_root().add_child(w)
	for sex in [0, 1]:
		for an in ["Idle", "Walk"]:
			var mid: Vector3 = await _feet(w, sex, 0.0, an)
			for v in [-1.0, 1.0]:
				var r: Vector3 = await _feet(w, sex, v, an)
				check(r.z == 0.0 and absf(r.x - mid.x) < 0.02,
					"jins %d, %s, slayder %+.0f: oyoq yerda (eng past %.3f, odatiy %.3f)" % [sex, an, v, r.x, mid.x])
	print("RESULT fails=%d" % fails)
	quit()
