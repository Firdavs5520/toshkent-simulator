extends RefCounted
## Mashina fizikasi (o'zimiz yozgan, Jolt bilan barqaror): bo'ylama tezlik, yon sirpanish, burilish tezligi,
## uzatmalar qutisi (avtomat / mexanika), ABS, ESP, tortish nazorati, drift yordami, og'irlik ko'chishi.
## Toza hisob: sahna tugunlari yo'q, shuning uchun tests/unit/vehicle ichida alohida tekshiriladi.
## Mashinalar ro'yxati 15, 16, 17, 57, 58, 60, 68, 69, 70; Haydash yordamchilari 2-6, 10, 50, 51, 86, 87.

const G := 9.81
## Uzatma: shu uzatmada qizil chiziqdagi tezlik (eng yuqori tezlikka nisbatan). engine_audio.gd bilan bir xil.
const GEARS := [0.0, 0.2, 0.36, 0.54, 0.74, 0.95, 1.25]
## Uzatma kuchi (past uzatmada tortish kuchli).
const GEAR_PULL := [0.0, 1.35, 1.12, 0.95, 0.8, 0.66, 0.55]

## Har bir mashinaning xarakteri (57, 58, 60). mass kg, brake m/s², grip (shina ilashuvi), wb g'ildirak bazasi m,
## lpk litr/100 km, sway kuzov tebranishi (arzon = ko'p), damp so'ndirish, steer_rate rul tezligi, abs/esp zavoddan.
const CHAR := {
	"Kobra": {"mass": 1185.0, "brake": 9.0, "grip": 0.95, "wb": 2.62, "lpk": 7.6, "sway": 1.0, "damp": 7.0, "steer_rate": 6.0, "abs": true, "esp": false},
	"Neksus": {"mass": 1120.0, "brake": 8.4, "grip": 0.9, "wb": 2.52, "lpk": 8.3, "sway": 1.25, "damp": 5.5, "steer_rate": 5.5, "abs": true, "esp": false},
	"Uchqun": {"mass": 990.0, "brake": 8.8, "grip": 0.92, "wb": 2.38, "lpk": 6.4, "sway": 1.15, "damp": 6.5, "steer_rate": 7.0, "abs": true, "esp": false},
	"Damoq": {"mass": 930.0, "brake": 7.4, "grip": 0.82, "wb": 2.24, "lpk": 8.6, "sway": 1.7, "damp": 4.5, "steer_rate": 5.0, "abs": false, "esp": false},
	"Matis": {"mass": 820.0, "brake": 8.2, "grip": 0.86, "wb": 2.34, "lpk": 5.6, "sway": 1.45, "damp": 5.0, "steer_rate": 7.5, "abs": false, "esp": false},
	"Shamol": {"mass": 210.0, "brake": 9.5, "grip": 1.0, "wb": 1.42, "lpk": 4.2, "sway": 0.0, "damp": 8.0, "steer_rate": 8.0, "abs": true, "esp": false},
	"Chumoli": {"mass": 120.0, "brake": 7.0, "grip": 0.85, "wb": 1.25, "lpk": 2.4, "sway": 0.0, "damp": 8.0, "steer_rate": 8.0, "abs": false, "esp": false},
	"Velosiped": {"mass": 90.0, "brake": 5.0, "grip": 0.8, "wb": 1.05, "lpk": 0.0, "sway": 0.0, "damp": 8.0, "steer_rate": 8.0, "abs": false, "esp": false},
	"Samokat": {"mass": 95.0, "brake": 4.5, "grip": 0.75, "wb": 0.9, "lpk": 0.0, "sway": 0.0, "damp": 8.0, "steer_rate": 8.0, "abs": false, "esp": false},
	"Oqqush": {"mass": 1420.0, "brake": 6.6, "grip": 0.8, "wb": 2.8, "lpk": 13.0, "sway": 2.0, "damp": 3.8, "steer_rate": 4.2, "abs": false, "esp": false},
	"Lochin": {"mass": 1080.0, "brake": 6.8, "grip": 0.8, "wb": 2.4, "lpk": 10.5, "sway": 1.9, "damp": 4.0, "steer_rate": 4.5, "abs": false, "esp": false},
}

# ---- sozlama (mashina) ----
var top := 33.0          # m/s
var acc := 9.0           # m/s², tortish
var p := {}              # CHAR qatori

# ---- yordamchilar (driving_assist.gd belgilaydi) ----
var a_abs := true
var a_esp := true
var a_tcs := true
var a_counter := true    # drift paytida qarama-qarshi rul yordami
var a_corner := true     # burilishga katta tezlikda kirishda biroz sekinlashish
var a_smooth := true     # klaviatura rulini silliqlash, tezlikda yumshatish
var a_antistall := true  # mexanikada o'chib qolmaslik
var manual := false      # mexanik uzatma (Z / X)

# ---- holat ----
var v := 0.0             # bo'ylama tezlik, m/s (+ oldinga)
var vl := 0.0            # yon tezlik, m/s (+ chapga)
var yaw := 0.0           # burilish tezligi rad/s (+ chapga)
var steer := 0.0         # -1..1 (+ chap), silliqlangan
var thr := 0.0           # 0..1 silliqlangan gaz
var gear := 1
var rpm := 0.1           # 0..1.1 (qizil chiziqqa nisbatan)
var shift_t := 0.0       # avtomat almashish paytida gaz kesiladi
var _hold := 0.0
var stalled := false
var ax := 0.0            # bo'ylama tezlanish (m/s²), kuzov egilishi uchun
var ay := 0.0            # yon tezlanish
var pitch := 0.0         # kuzov (rad)
var roll := 0.0
var _pv := 0.0
var _rv := 0.0
# ---- shu kadrdagi signal (HUD, ovoz, gamepad titrashi) ----
var abs_on := false
var esp_on := false
var tcs_on := false
var locked := false      # g'ildiraklar qotdi (ABS yo'q)
var spin := false        # joyida aylanib ketdi
var slip_deg := 0.0
var understeer := false
var shifted := 0         # +1 yuqoriga, -1 pastga (shu kadrda)
var rear_grip := 1.0     # orqa g'ildirak ilashuvi (drift)


func setup(spec: Dictionary, power := 1.0) -> void:
	top = float(spec["max"]) * power
	acc = float(spec["acc"]) * power
	p = CHAR.get(String(spec["name"]), CHAR["Kobra"]).duplicate()


func reset() -> void:
	v = 0.0
	vl = 0.0
	yaw = 0.0
	steer = 0.0
	thr = 0.0
	gear = 1
	stalled = false
	rear_grip = 1.0


## Bir fizika qadami. inp: {thr 0..1, brk 0..1, st -1..1 (+chap), hb bool, analog bool}
## env: {grip (yo'l), mx (cheklangan maks. tezlik), cut (dvigatel yo'q: yoqilg'i tugadi), drag}
## Qaytaradi: harakatlanish yo'nalishidagi burilish (rad/s) - heading shunga qo'shiladi.
func step(dt: float, inp: Dictionary, env: Dictionary) -> float:
	abs_on = false
	esp_on = false
	tcs_on = false
	locked = false
	understeer = false
	shifted = 0
	var surf: float = float(env.get("grip", 1.0))
	var mx: float = minf(top, float(env.get("mx", top)))
	var mu: float = float(p["grip"]) * surf
	var a_max := G * mu                       # shina chegarasi (m/s²)
	var analog: bool = bool(inp.get("analog", false))
	# --- kiritishni silliqlash (3, 50, 51) ---
	var want_thr: float = clampf(float(inp.get("thr", 0.0)), 0.0, 1.0)
	var want_brk: float = clampf(float(inp.get("brk", 0.0)), 0.0, 1.0)
	if analog or not a_smooth:
		thr = want_thr
	else:
		thr = move_toward(thr, want_thr, dt * (3.2 if want_thr > thr else 7.0))
	var st_in: float = clampf(float(inp.get("st", 0.0)), -1.0, 1.0)
	var sp := absf(v)
	var rate: float = float(p["steer_rate"]) * (1.0 if analog else (0.75 if a_smooth else 1.15))
	if a_smooth and not analog and absf(st_in) < 0.01:
		rate *= 1.6                           # qo'yib yuborilganda rul tezroq markazga qaytadi
	steer = move_toward(steer, st_in, dt * rate * lerpf(0.55, 1.0, surf))
	var hb: bool = bool(inp.get("hb", false))
	var engine_ok: bool = not bool(env.get("cut", false)) and not stalled
	# --- uzatmalar qutisi ---
	_gearbox(dt, sp, mx)
	if shift_t > 0.0:
		shift_t -= dt
	# --- bo'ylama kuchlar ---
	var a_long := 0.0
	var reversing := v < -0.3 or (want_brk > 0.1 and sp < 0.6 and want_thr < 0.05)
	if want_brk > 0.05 and v > 0.5:
		# tormoz (6): talab qilingan sekinlashuv shina chegarasidan oshsa g'ildirak qotadi
		var demand: float = float(p["brake"]) * want_brk * (0.85 + 0.15 * surf)
		if demand > a_max * 0.95:
			if a_abs:
				abs_on = true
				demand = a_max * 0.92
			else:
				locked = true
				demand = a_max * 0.68
		a_long -= demand
	elif want_brk > 0.05 and reversing and engine_ok:
		a_long -= acc * 0.55 * want_brk        # orqaga
		gear = 1
	elif want_brk > 0.05 and v < -0.5:
		a_long += minf(float(p["brake"]) * want_brk, a_max)
	if thr > 0.02 and engine_ok and v > -0.5:
		var t_eff := thr if shift_t <= 0.0 else thr * 0.15
		var pull := acc * float(GEAR_PULL[gear]) * 0.56
		var r: float = sp / maxf(1.0, top * float(GEARS[gear]))
		if manual:
			if r > 1.03:
				pull = 0.0                     # qizil chiziq: o'chirgich
			elif r < 0.22 and gear >= 2:
				pull *= 0.3 + r * 2.5          # past aylanishda kuchsiz
		pull *= (1.0 - 0.55 * sp / maxf(mx, 1.0))
		if sp >= mx:
			pull = 0.0
		var a_engine := pull * t_eff
		# tortish nazorati: joyidan qattiq qo'zg'alganda g'ildirak aylanib ketmasin
		var limit := a_max * 0.9
		if a_engine > limit:
			if a_tcs:
				tcs_on = sp < 12.0 and t_eff > 0.6
				a_engine = limit
			else:
				a_engine = limit * 0.75        # g'ildirak buksovka qiladi
		a_long += a_engine
	# dvigatel tormozi, havo qarshiligi, g'ildirak qarshiligi
	var drag: float = 0.16 + 0.0006 * sp * sp + float(env.get("drag", 0.0))
	if thr < 0.05 and want_brk < 0.05:
		drag += 0.35 * sp / maxf(top, 1.0) * 3.0 * float(GEAR_PULL[gear])   # dvigatel bilan tormozlash
	if sp > 0.05:
		a_long -= drag * signf(v)
	if hb:
		a_long -= signf(v) * minf(3.2 * surf, sp / maxf(dt, 0.001))
	var nv := v + a_long * dt
	if signf(nv) != signf(v) and v != 0.0 and not reversing:
		nv = 0.0                               # tormoz orqaga yurgizmasin
	ax = (nv - v) / maxf(dt, 0.0001)
	v = clampf(nv, -9.0, mx + 0.5)
	if absf(v) < 0.05 and thr < 0.05 and want_brk < 0.05:
		v = 0.0
	sp = absf(v)
	# --- burilish (3, 4, 5, 68, 69, 70) ---
	var k_st := 1.0
	if a_smooth:
		k_st = lerpf(1.0, 0.32, clampf(sp / 32.0, 0.0, 1.0))
	else:
		k_st = lerpf(1.0, 0.5, clampf(sp / 32.0, 0.0, 1.0))
	var delta := steer * 0.6 * k_st
	if locked:
		delta *= 0.12                          # qotgan old g'ildirak bilan rul ishlamaydi
	var wb: float = float(p["wb"])
	var yaw_cmd := v * tan(delta) / wb
	# old shina chegarasi: talab qilingan yon tezlanish oshsa mashina "to'g'riga ketadi"
	var front_max := a_max * (0.95 if not hb else 1.0)
	if absf(yaw_cmd * v) > front_max and sp > 1.0:
		understeer = true
		yaw_cmd = signf(yaw_cmd) * front_max / sp
		if a_corner and want_brk < 0.05:
			v -= signf(v) * 1.6 * dt * clampf(sp / 12.0, 0.0, 1.0)   # burilishda o'zi biroz sekinlashadi
	# orqa ilashuv: qo'l tormozida keskin tushadi, keyin sekin tiklanadi (drift davom etadi)
	if hb and sp > 4.0:
		rear_grip = minf(rear_grip, 0.22)      # orqa g'ildirak qotdi: dumi chiqadi
	elif thr > 0.9 and sp < 14.0 and not a_tcs and absf(steer) > 0.6:
		rear_grip = minf(rear_grip, 0.7)       # gaz bilan dumini chiqarish
	var rec := 0.9 if thr > 0.4 else 1.8      # gaz bosib tursa drift uzoqroq
	rear_grip = move_toward(rear_grip, 1.0, dt * rec)
	var rear_k := rear_grip
	if rear_k < 0.6:
		yaw_cmd *= lerpf(1.0, 1.6, (0.6 - rear_k) / 0.38)
	# burilish tezligi (inertsiya): og'ir mashina sekinroq javob beradi
	var yaw_resp: float = 9.0 * clampf(1100.0 / float(p["mass"]), 0.6, 1.6)
	yaw = lerpf(yaw, yaw_cmd, minf(1.0, dt * yaw_resp * rear_k))
	# --- yon sirpanish: g'ildiraklar tezlik yo'nalishini mashina tomonga tortadi ---
	var lat_max := a_max * lerpf(0.55, 1.0, rear_k)
	var heading_rate := yaw
	# mashina burilganda tezlik vektori joyida qoladi -> yon tezlik paydo bo'ladi
	vl += -v * heading_rate * dt * (1.0 - rear_k) * 1.8
	var corr := minf(absf(vl) * 6.0 * rear_k * rear_k, lat_max * 1.1) * dt
	vl = move_toward(vl, 0.0, corr)
	slip_deg = rad_to_deg(atan2(absf(vl), maxf(sp, 0.5)))
	# sirpanishda tezlik yo'qoladi
	v -= signf(v) * minf(sp, absf(vl) * 0.35 * dt)
	# ESP (4): to'g'rilaydi, gazni kamaytiradi
	if a_esp and slip_deg > 9.0 and not hb:
		esp_on = true
		vl = move_toward(vl, 0.0, a_max * 0.6 * dt)
		yaw = lerpf(yaw, yaw_cmd * 0.8, minf(1.0, dt * 4.0))
		thr *= 0.7
	# drift yordami (5): burchak 32 darajadan oshmasin, mashina aylanib ketmaydi
	if a_counter and slip_deg > 18.0:
		yaw *= lerpf(1.0, 0.55, clampf((slip_deg - 18.0) / 16.0, 0.0, 1.0))
		vl = clampf(vl, -sp * 0.62, sp * 0.62)
	spin = slip_deg > 55.0 and sp > 3.0
	# --- kuzov og'ishi (68): prujina + so'ndirgich, arzon mashina ko'proq tebranadi ---
	ay = v * yaw
	var sway: float = float(p["sway"])
	var dmp: float = float(p["damp"])
	var p_t := clampf(-ax * 0.0042 * sway, -0.06, 0.06)
	var r_t := clampf(-ay * 0.0065 * sway, -0.09, 0.09)
	var kspr := 90.0
	_pv += ((p_t - pitch) * kspr - _pv * dmp * 2.0) * dt
	pitch += _pv * dt
	_rv += ((r_t - roll) * kspr - _rv * dmp * 2.0) * dt
	roll += _rv * dt
	rpm = clampf(sp / maxf(1.0, top * float(GEARS[gear])), 0.0, 1.1) if sp > 0.6 else 0.12 + thr * 0.35
	return heading_rate


func _gearbox(dt: float, sp: float, _mx: float) -> void:
	_hold -= dt
	if v < -0.5:
		gear = 1
		return
	var r_at := func(g: int) -> float:
		return sp / maxf(1.0, top * float(GEARS[g]))
	if manual:
		# mexanikada past aylanishda o'chib qolish (86): yordamchi yoqilgan bo'lsa o'chmaydi
		if not a_antistall and gear >= 3 and r_at.call(gear) < 0.08 and thr < 0.3 and sp < 3.0:
			stalled = true
		return
	if _hold > 0.0:
		return
	var up_at := lerpf(0.38, 0.9, thr)
	var down_at := lerpf(0.2, 0.36, thr)
	if gear < 6 and r_at.call(gear) > up_at and sp > 2.0:
		gear += 1
		shifted = 1
		shift_t = 0.16 if thr > 0.5 else 0.07
		_hold = 0.7
	elif gear > 1 and r_at.call(gear) < down_at and r_at.call(gear - 1) < up_at - 0.06:
		gear -= 1
		shifted = -1
		_hold = 0.45


## Mexanika: uzatmani yuqori (+1) yoki past (-1) qiladi.
func shift(dir: int) -> void:
	if not manual:
		return
	var g := clampi(gear + dir, 1, 6)
	if g != gear:
		gear = g
		shifted = dir
		shift_t = 0.2
	if stalled and gear == 1:
		stalled = false


## Yoqilg'i sarfi (60): litr, shu qadamda bosib o'tilgan masofa va gazga qarab.
func fuel_used(dt: float) -> float:
	var lpk: float = float(p.get("lpk", 7.6))
	var dist := absf(v) * dt
	var per_m := lpk / 100000.0
	# o'yin vaqti tez o'tadi: eski muvozanat bilan mos ko'paytirgich (Kobra ~ oldingidek)
	return (dist * per_m * (0.6 + 0.9 * thr) * 9.0 + dt * 0.0008 * lpk / 7.6) if lpk > 0.0 else 0.0
