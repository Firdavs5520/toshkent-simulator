extends SceneTree
## "Vauv" ko'rinishi: quyosh nurlari kuchi (scripts/sun_shafts.gd) va osmon materiali (scripts/sky_tash.gd).
## Ishga tushirish: godot --headless --path . -s tests/unit/look/test_wow_look.gd

const Shafts = preload("res://scripts/sun_shafts.gd")
const SkyMat = preload("res://scripts/sky_tash.gd")

var fails := 0

func check(cond: bool, msg: String) -> void:
	print(("PASS " if cond else "FAIL ") + msg)
	if not cond:
		fails += 1

func _init() -> void:
	# nur: quyoshga qaraganda bor, teskari qaraganda yo'q, oltin soatda kunduzdan kuchli, tunda/yomg'irda yo'q
	var day := Shafts.amount(0.0, 0.0, "Ochiq", 0.9, 0.6)
	var gold := Shafts.amount(1.0, 0.0, "Ochiq", 0.9, 0.12)
	check(day > 0.05, "kunduzi quyoshga qarab nur bor (%.2f)" % day)
	check(gold > day, "oltin soatda nur kuchliroq (%.2f > %.2f)" % [gold, day])
	check(Shafts.amount(1.0, 0.0, "Ochiq", -0.5, 0.12) == 0.0, "quyoshga orqa o'girilganda nur yo'q")
	check(Shafts.amount(1.0, 0.8, "Ochiq", 0.9, 0.12) == 0.0, "tunda nur yo'q")
	check(Shafts.amount(1.0, 0.0, "Yomg'ir", 0.9, 0.12) == 0.0, "yomg'irda nur yo'q")
	check(Shafts.amount(1.0, 0.0, "Ochiq", 0.9, -0.1) == 0.0, "quyosh ufq ostida: nur yo'q")
	check(gold <= 1.0, "nur kuchi 1 dan oshmaydi (ekran oqarmasin)")
	# osmon: ProceduralSkyMaterial nomlari ishlaydi va shaderga yetadi
	var s = SkyMat.new()
	s.sky_top_color = Color(0.1, 0.2, 0.3)
	s.cloud_cover = 0.8
	check(s.sky_top_color == Color(0.1, 0.2, 0.3), "sky_top_color o'qiladi")
	check(is_equal_approx(float(s.get_shader_parameter("cloud_cover")), 0.8), "cloud_cover shaderga uzatildi")
	check(s.shader != null, "osmon shaderi yuklandi")
	print("RESULT fails=%d" % fails)
	quit(1 if fails > 0 else 0)
