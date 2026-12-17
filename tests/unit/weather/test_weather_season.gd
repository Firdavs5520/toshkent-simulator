extends SceneTree
## 9-qatlam: fasl bo'yicha quyosh va ob-havo tanlovi.
## Ishga tushirish: godot --headless -s tests/unit/weather/test_weather_season.gd

const W = preload("res://scripts/weather.gd")

var fails := 0

func check(cond: bool, msg: String) -> void:
	print(("PASS " if cond else "FAIL ") + msg)
	if not cond:
		fails += 1

class FakeMain:
	var state := {"day": 1, "hour": 12.0}
	var city = null

func _init() -> void:
	var w = W.new()
	var m := FakeMain.new()
	w.main = m
	for si in 4:
		m.state.day = si * 10 + 5
		var se: String = W.SEASONS[si]
		var sp: Array = W.SUN[se]
		check(w.season_name() == se, "fasl %s" % se)
		check(absf(w.sun_elev(sp[0])) < 0.01 and absf(w.sun_elev(sp[1])) < 0.01, "%s: chiqish/botishda ufqda" % se)
		check(w.night_factor((sp[0] + sp[1]) * 0.5) == 0.0 and w.night_factor(fposmod(sp[1] + 3.0, 24.0)) == 1.0, "%s: peshin kun, botgach 3 soatda tun" % se)
	m.state.day = 5
	var h_sum := -W.SUN["Qish"][2]
	m.state.day = 35
	check(is_equal_approx(w.sun_angle(12.5), h_sum) or w.sun_angle(12.5) > h_sum - 0.5, "qishda peshin quyoshi past (26°)")
	m.state.day = 15
	check(w.sun_angle((4.9 + 19.9) * 0.5) <= -70.0, "yozda peshin quyoshi baland (71°)")
	m.state.day = 35
	check(w.night_factor(17.8) > w.night_factor(17.0), "qishda 17:00 dan keyin qorong'i tushadi")
	# quyosh peshinda janubda: yorug'lik shimolga (+Z) yo'naladi; tongda g'arbga (+X, chunki sharq = -X)
	m.state.day = 5
	var noon: float = (W.SUN["Bahor"][0] + W.SUN["Bahor"][1]) * 0.5
	var dn := Basis.from_euler(Vector3(deg_to_rad(-40.0), deg_to_rad(w.sun_yaw(noon)), 0)) * Vector3(0, 0, -1)
	check(dn.z > 0.7, "peshin quyoshi janubdan (yorug'lik +Z)")
	var dm := Basis.from_euler(Vector3(deg_to_rad(-10.0), deg_to_rad(w.sun_yaw(noon - 5.5)), 0)) * Vector3(0, 0, -1)
	check(dm.x > 0.7, "tong quyoshi sharqdan (yorug'lik +X)")
	var snow_summer := 0
	var rain_summer := 0
	var snow_winter := 0
	for i in 1000:
		var r := (i + 0.5) / 1000.0
		snow_summer += int(W.pick_weather("Yoz", r) == "Qor")
		rain_summer += int(W.pick_weather("Yoz", r) == "Yomg'ir")
		snow_winter += int(W.pick_weather("Qish", r) == "Qor")
	check(snow_summer == 0, "yozda qor yo'q")
	check(rain_summer < 60, "yozda yomg'ir kam (%d/1000)" % rain_summer)
	check(snow_winter > 100, "qishda qor bor (%d/1000)" % snow_winter)
	w.free()
	print("RESULT fails=%d" % fails)
	quit(1 if fails else 0)
