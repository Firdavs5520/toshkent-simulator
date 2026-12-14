extends Control
## Haydash HUD qo'shimchalari (shisha uslubi, style-bible.md): radar ogohlantirishi (21, 22), yordamchi belgilari
## (ABS/ESP/kruiz/cheklovchi/qator), avto-tormoz va piyoda ogohlantirishi (7, 21, 80), parkovka datchigi (16, 18, 61),
## ko'r nuqta (19, 79), birinchi marta maslahat (26), Yo'ldosh (36, 37), safar bahosi (72).
## Hamma narsa bitta _draw da chiziladi (tugunlar kam, kadr arzon). Matn kam, belgi ko'p (Firdavs 20:07).

const Glass = preload("res://scripts/glass.gd")
const LineIcons = preload("res://scripts/line_icons.gd")
const Lang = preload("res://scripts/lang.gd")

const AMBER := Color(1.0, 0.76, 0.3)
const RED := Color(1.0, 0.36, 0.36)

var main
var _radar_a := 0.0
var _tip := ""
var _tip_t := 0.0
var _yol := ""
var _yol_t := 0.0
var _card := {}
var _card_t := 0.0
var _pulse := 0.0
var _abs_t := 0.0
var _esp_t := 0.0
var _font: Font
var _fb: Font

func setup(m) -> void:
	main = m
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = Glass.font(500)
	_fb = Glass.font(700)

func tip(text: String) -> void:
	if text == "":
		return
	_tip = text
	_tip_t = 5.0

func yoldosh(text: String) -> void:
	_yol = text
	_yol_t = 4.5

func trip_card(stars: int, km: float, avg: float, hits: int, fines: int) -> void:
	_card = {"stars": stars, "km": km, "avg": avg, "hits": hits, "fines": fines}
	_card_t = 6.0

func _process(delta: float) -> void:
	if main == null or not main.booted:
		return
	var show: bool = main.running and main.hud.visible and not main.ui_open() and (main.interiors == null or main.interiors.inside == "")
	visible = show
	if not show:
		return
	_pulse += delta
	_tip_t = maxf(0.0, _tip_t - delta)
	_yol_t = maxf(0.0, _yol_t - delta)
	_card_t = maxf(0.0, _card_t - delta)
	var want_r := 1.0 if (main.mode == "car" and main.get("radars") != null and main.radars.warn_cam >= 0) else 0.0
	_radar_a = move_toward(_radar_a, want_r, delta / Glass.T_IN)
	if main.mode == "car":
		if main.car.dyn.abs_on:
			_abs_t = 0.6
		if main.car.dyn.esp_on or main.car.dyn.tcs_on:
			_esp_t = 0.6
	_abs_t = maxf(0.0, _abs_t - delta)
	_esp_t = maxf(0.0, _esp_t - delta)
	queue_redraw()

func _ui_k() -> float:
	return size.y / 1080.0

# ---------------- chizish ----------------

func _pane(r: Rect2, a := 1.0, edge := Glass.ICE) -> void:
	var rad := minf(r.size.y * 0.5, 22.0 * _ui_k())
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(Glass.GLASS, Glass.GLASS.a * 1.25 * a)
	sb.set_corner_radius_all(int(rad))
	sb.anti_aliasing = true
	sb.shadow_color = Color(0, 0, 0, 0.22 * a)
	sb.shadow_size = int(10 * _ui_k())
	sb.shadow_offset = Vector2(0, 4)
	draw_style_box(sb, r)
	# "Ipak ip": 1 px soch chiziq, tepada oq, pastda o'z rangi
	var line := StyleBoxFlat.new()
	line.draw_center = false
	line.set_border_width_all(1)
	line.border_color = Color(1, 1, 1, 0.42 * a).lerp(Color(edge, 0.7 * a), 0.5)
	line.set_corner_radius_all(int(rad))
	line.anti_aliasing = true
	draw_style_box(line, r)

func _text(t: String, p: Vector2, sz: float, col: Color, bold := false, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	var f := _fb if bold else _font
	draw_string(f, p, t, align, w, int(sz * _ui_k()), col)

func _tw(t: String, sz: float, bold := false) -> float:
	var f := _fb if bold else _font
	return f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz * _ui_k())).x

func _draw() -> void:
	var k := _ui_k()
	var W := size.x
	var H := size.y
	if main == null or not main.booted:
		return
	if main.mode == "car":
		_draw_radar(k, W)
		_draw_assists(k, W, H)
		_draw_park(k, W, H)
		_draw_blind(k, W, H)
		_draw_alert(k, W, H)
	_draw_tip(k, W, H)
	_draw_yol(k, W)
	_draw_card(k, W, H)

## Radar: tepada markazda kapsula: kamera belgisi, masofa, chegara doirasi, tezligingiz (21, 22).
func _draw_radar(k: float, W: float) -> void:
	if _radar_a <= 0.01 or main.radars.warn_cam < 0:
		return
	var c: Dictionary = main.radars.cams[main.radars.warn_cam]
	var a := _radar_a
	var kmh := int(absf(main.car.v) * 3.6)
	var lim := int(c["limit"])
	var over := kmh > lim + 2
	var w := 334.0 * k
	var h := 64.0 * k
	var r := Rect2(W * 0.5 - w * 0.5, 26.0 * k - (1.0 - a) * 12.0 * k, w, h)
	_pane(r, a, RED if over else Glass.ICE)
	var cy := r.position.y + h * 0.5
	LineIcons.draw(self, "camera", Vector2(r.position.x + 34.0 * k, cy), 26.0 * k, Color(1, 1, 1, 0.95 * a), 1.7)
	_text("%d m" % int(round(main.radars.warn_dist / 10.0) * 10.0), Vector2(r.position.x + 60.0 * k, cy + 7.0 * k), 20, Color(1, 1, 1, 0.95 * a), true)
	# chegara belgisi: qizil halqa
	var sc := Vector2(r.position.x + 186.0 * k, cy)
	draw_circle(sc, 22.0 * k, Color(1, 1, 1, 0.92 * a))
	draw_arc(sc, 19.5 * k, 0.0, TAU, 40, Color(0.86, 0.1, 0.1, a), 4.5 * k, true)
	_text(str(lim), sc + Vector2(-20.0 * k, 6.5 * k), 17, Color(0.05, 0.05, 0.05, a), true, HORIZONTAL_ALIGNMENT_CENTER, 40.0 * k)
	var col := RED if over else Color(1, 1, 1, 0.92)
	if over:
		col.a = (0.65 + 0.35 * sin(_pulse * 9.0)) * a
	else:
		col.a *= a
	_text(str(kmh), Vector2(r.position.x + 218.0 * k, cy + 8.0 * k), 24, col, true)
	_text("km/soat", Vector2(r.position.x + 274.0 * k, cy + 7.0 * k), 11, Color(1, 1, 1, 0.55 * a))

## Yordamchilar qatori spidometr ustida: ABS, ESP, kruiz, cheklovchi, qator, mexanika uzatmasi.
func _draw_assists(k: float, W: float, H: float) -> void:
	var a = main.get("assist")
	if a == null:
		return
	var items: Array = []    # [matn, rang, belgi yoki ""]
	if _abs_t > 0.0:
		items.append(["ABS", AMBER])
	if _esp_t > 0.0:
		items.append(["ESP", AMBER])
	if a.cruise:
		items.append(["⟳ %d" % int(round(a.cruise_v * 3.6)), Glass.ICE])
	if a.limiter:
		items.append(["≤ %d" % int(round(a.limit_v * 3.6)), Glass.ICE])
	if a.lane_on:
		items.append(["▏▕", Color(Glass.MONEY, 0.9)])
	if main.car.dyn.manual:
		items.append(["M%d" % int(main.car.dyn.gear), Color(1, 1, 1, 0.9)])
	if main.car.dyn.stalled:
		items.append([Lang.t("Motor o'chdi"), RED])
	if items.is_empty():
		return
	var x := W - 36.0 * k
	var y := H - 214.0 * k
	for it in items:
		var t: String = it[0]
		var tw := _tw(t, 13, true) + 22.0 * k
		x -= tw
		var r := Rect2(x, y, tw, 28.0 * k)
		_pane(r, 0.9, it[1])
		_text(t, Vector2(x + 11.0 * k, y + 19.0 * k), 13, it[1], true)
		x -= 8.0 * k

## Parkovka datchigi: pastda markazda mashina belgisi va orqa/old yoylar (yashil -> sariq -> qizil).
func _draw_park(k: float, W: float, H: float) -> void:
	var a = main.get("assist")
	if a == null or not a.is_on("park"):
		return
	var rev: bool = main.car.v < -0.1 or (Input.is_action_pressed("brake") and absf(main.car.v) < 1.0)
	var d: float = a.rear_dist if rev else (a.front_dist if main.car.v > 0.05 and main.car.v < 2.8 else -1.0)
	if d < 0.0 or d > 2.2:
		return
	var c := Vector2(W * 0.5, H - 150.0 * k)
	var r := Rect2(c - Vector2(70, 60) * k, Vector2(140, 120) * k)
	_pane(r, 0.95)
	# mashina (tepadan)
	var car_r := Rect2(c - Vector2(13, 24) * k, Vector2(26, 48) * k)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.set_border_width_all(int(maxf(1.0, 1.6 * k)))
	sb.border_color = Color(1, 1, 1, 0.85)
	sb.set_corner_radius_all(int(8 * k))
	draw_style_box(sb, car_r)
	var dirv := 1.0 if rev else -1.0
	var segs := 3
	var lit := clampi(int(ceil((2.2 - d) / 2.2 * 3.0)), 1, 3)
	for i in segs:
		var col := Glass.MONEY if i == 0 else (AMBER if i == 1 else RED)
		var on := i < lit
		var rr := (30.0 + i * 9.0) * k
		var ca := Vector2(c.x, c.y + dirv * 14.0 * k)
		var a0 := PI * 0.25 if rev else PI * 1.25
		draw_arc(ca, rr, a0, a0 + PI * 0.5, 18, Color(col, 0.95 if on else 0.15), 4.0 * k, true)
	_text("%.1f m" % d, Vector2(c.x - 40 * k, r.end.y - 8.0 * k if rev else r.position.y + 20.0 * k), 13, Color(1, 1, 1, 0.9), true, HORIZONTAL_ALIGNMENT_CENTER, 80 * k)

## Ko'r nuqta: ekran chetlarida sariq yumshoq nuqta (yon ko'zgu joyi).
func _draw_blind(k: float, W: float, H: float) -> void:
	var a = main.get("assist")
	if a == null:
		return
	for side in [-1, 1]:
		var on: bool = a.blind_l if side < 0 else a.blind_r
		if not on:
			continue
		var x := 70.0 * k if side < 0 else W - 70.0 * k
		var c := Vector2(x, H * 0.46)
		var warn: bool = a.lane_side == (1 if side < 0 else -1)
		var col := RED if warn else AMBER
		var pul := 0.75 + 0.25 * sin(_pulse * (12.0 if warn else 5.0))
		draw_circle(c, 26.0 * k, Color(col, 0.16 * pul))
		draw_circle(c, 15.0 * k, Color(col, 0.5 * pul))
		LineIcons.draw(self, "car", c, 18.0 * k, Color(0.08, 0.06, 0.02, 0.9), 2.0)

## Avto-tormoz / piyoda ogohlantirishi: markazda qizil belgi (7, 21, 80).
func _draw_alert(k: float, W: float, H: float) -> void:
	var a = main.get("assist")
	if a == null:
		return
	var txt := ""
	var icon := "warn"
	if a.aeb_on:
		txt = Lang.t("TORMOZ!")
	elif a.ped_warn:
		txt = Lang.t("Piyoda!")
		icon = "user"
	elif a.front_warn and absf(main.car.v) > 8.0 and a.is_on("aeb"):
		txt = Lang.t("Masofa!")
	if txt == "":
		return
	var w := _tw(txt, 18, true) + 76.0 * k
	var r := Rect2(W * 0.5 - w * 0.5, H * 0.24, w, 50.0 * k)
	var pul := 0.7 + 0.3 * sin(_pulse * 14.0)
	_pane(r, 1.0, RED)
	draw_circle(Vector2(r.position.x + 28.0 * k, r.position.y + 25.0 * k), 16.0 * k, Color(RED, 0.9 * pul))
	LineIcons.draw(self, icon, Vector2(r.position.x + 28.0 * k, r.position.y + 25.0 * k), 18.0 * k, Color(0.1, 0.02, 0.02), 2.2)
	_text(txt, Vector2(r.position.x + 54.0 * k, r.position.y + 32.0 * k), 18, Color(1, 0.92, 0.92), true)

## Birinchi marta maslahat (26): pastda markazda, tugma belgisi bilan.
func _draw_tip(k: float, W: float, H: float) -> void:
	if _tip_t <= 0.0 or _tip == "":
		return
	var a := clampf(_tip_t / 0.3, 0.0, 1.0) * clampf((5.0 - _tip_t) / 0.2, 0.0, 1.0)
	var parts := _tip.split(" · ", true, 1)
	var key := parts[0] if parts.size() > 1 else ""
	var body := parts[1] if parts.size() > 1 else _tip
	var kw := (_tw(key, 13, true) + 18.0 * k) if key != "" else 0.0
	var w := kw + _tw(body, 15) + 44.0 * k
	var r := Rect2(W * 0.5 - w * 0.5, H - 262.0 * k, w, 44.0 * k)
	_pane(r, a)
	var x := r.position.x + 18.0 * k
	if key != "":
		var kr := Rect2(x, r.position.y + 9.0 * k, kw - 6.0 * k, 26.0 * k)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.14 * a)
		sb.set_corner_radius_all(int(7 * k))
		sb.set_border_width_all(1)
		sb.border_color = Color(1, 1, 1, 0.45 * a)
		draw_style_box(sb, kr)
		_text(key, Vector2(kr.position.x + 6.0 * k, kr.position.y + 18.0 * k), 13, Color(1, 1, 1, a), true)
		x += kw + 4.0 * k
	_text(body, Vector2(x, r.position.y + 28.0 * k), 15, Color(1, 1, 1, 0.92 * a))

## Yo'ldosh: chap tepada aylana "Y" belgisi va qisqa gap (36, 37).
func _draw_yol(k: float, W: float) -> void:
	if _yol_t <= 0.0 or _yol == "":
		return
	var a := clampf(_yol_t / 0.3, 0.0, 1.0) * clampf((4.5 - _yol_t) / 0.2, 0.0, 1.0)
	var w := _tw(_yol, 15) + 84.0 * k
	var r := Rect2(W * 0.5 - w * 0.5, 104.0 * k, w, 46.0 * k)
	_pane(r, a)
	var c := Vector2(r.position.x + 26.0 * k, r.position.y + 23.0 * k)
	draw_circle(c, 15.0 * k, Color(Glass.ICE, 0.95 * a))
	_text("Y", c + Vector2(-15.0 * k, 6.0 * k), 15, Color(0.04, 0.12, 0.18, a), true, HORIZONTAL_ALIGNMENT_CENTER, 30.0 * k)
	_text(_yol, Vector2(r.position.x + 52.0 * k, r.position.y + 29.0 * k), 15, Color(1, 1, 1, 0.94 * a))

## Safar bahosi (72): o'ngda shisha karta, 5 yulduz va 3 raqam.
func _draw_card(k: float, W: float, H: float) -> void:
	if _card_t <= 0.0 or _card.is_empty():
		return
	var a := clampf(_card_t / 0.3, 0.0, 1.0) * clampf((6.0 - _card_t) / 0.2, 0.0, 1.0)
	var r := Rect2(W - 330.0 * k, H * 0.32, 290.0 * k, 150.0 * k)
	r.position.x += (1.0 - a) * 30.0 * k
	_pane(r, a, Color(0.95, 0.77, 0.42))
	_text(Lang.t("Safar").to_upper(), r.position + Vector2(22, 34) * k, 12, Color(1, 1, 1, 0.62 * a), true)
	var st: int = _card["stars"]
	for i in 5:
		var c := r.position + Vector2(30.0 + i * 30.0, 64.0) * k
		LineIcons.draw(self, "star", c, 22.0 * k, Color(0.95, 0.77, 0.42, a) if i < st else Color(1, 1, 1, 0.22 * a), 1.8 if i < st else 1.4)
	var row := r.position + Vector2(22.0, 112.0) * k
	_text("%.1f km" % float(_card["km"]), row, 15, Color(1, 1, 1, 0.92 * a), true)
	_text("%d km/soat" % int(_card["avg"]), row + Vector2(92.0 * k, 0), 15, Color(1, 1, 1, 0.92 * a), true)
	var bad: int = int(_card["hits"]) + int(_card["fines"])
	_text(("✓ " + Lang.t("toza")) if bad == 0 else ("! %d" % bad), row + Vector2(192.0 * k, 0), 15, Glass.MONEY if bad == 0 else RED, true)
	_text(Lang.t("urilish · jarima") if bad > 0 else "", row + Vector2(0, 22.0 * k), 11, Color(1, 1, 1, 0.5 * a))
