extends RefCounted
## Dvigatel ovozi sintezi: aylanish (RPM), avtomat uzatmalar qutisi, yuk (gaz), shina chiyillashi,
## eshik va uzatma almashish ovozlari. Hammasi kod bilan yaratiladi (fayl kerak emas).
## 4 silindrli 4 taktli dvigatel: bir aylanishda 2 ta yonish -> asosiy chastota = RPM/60*2.

## 11025 Hz: dvigatel ovozi past chastotali, yarim tezlikda hisoblash RTX 3050 noutbukda kadrga ~3-4 ms tejaydi
const RATE := 11025.0
const IDLE := 850.0
const REDLINE := 6300.0
## uzatma: shu uzatmada REDLINE dagi tezlik (m/s) ulushi
const GEARS := [0.0, 0.2, 0.36, 0.54, 0.74, 0.95, 1.25]

var on := false               # dvigatel ishlayaptimi
var vol := 0.0                # umumiy balandlik (o'yinchi mashinada bo'lsa)
var top_speed := 33.0
var exhaust := 0              # 0 standart, 1 sport, 2 to'g'ri oqim
var small := false            # mototsikl / skuter: yuqori va ingichka ovoz
## Mashina fizikasi (vehicle_dyn.gd) uzatmani o'zi tanlaydi: 0 dan katta bo'lsa ovoz shunga ergashadi.
var ext_gear := 0
var ext_thr := -1.0           # fizikadagi silliq gaz (0..1), -1 = tugmadan

var rpm := IDLE
var gear := 1
var throttle := 0.0
var screech := 0.0            # 0..1
var _shift_t := 0.0
var _hold := 0.0           # uzatma almashayotgan vaqt (gaz kesiladi)
var _rpm_s := IDLE            # namuna darajasida silliqlangan RPM
var _thr_s := 0.0
var _ph := 0.0                # yonish fazasi
var _sub := 0.0               # yarim chastota (silindrlar farqi)
var _cyl_amp := 1.0
var _lp := 0.0
var _lp2 := 0.0
var _bp1 := 0.0
var _bp2 := 0.0
var _sq_ph := 0.0
var _sq_lp := 0.0
var _vol_s := 0.0
var _scr_s := 0.0
## bir martalik ovozlar: [tur, vaqt (namuna)]
var _shots: Array = []

func update(delta: float, speed: float, gas: bool, brake: bool, hb: bool, steer: float, grip: float) -> void:
	var sp := absf(speed)
	var want_thr := 1.0 if gas else 0.0
	if ext_thr >= 0.0:
		want_thr = ext_thr
	if ext_gear > 0 and ext_gear != gear:
		if ext_gear > gear:
			_shift_t = 0.16 if throttle > 0.5 else 0.07
			_shots.append(["shift", 0.0])
		gear = ext_gear
		_hold = 0.4
	if _shift_t > 0.0:
		_shift_t -= delta
		want_thr = 0.0
	throttle = move_toward(throttle, want_thr, delta * (6.0 if want_thr > throttle else 9.0))
	# avtomat quti: yuqori aylanishda yuqori uzatmaga, pastda pastga
	var r := minf(sp / maxf(1.0, top_speed), 1.0)
	var g_rpm := func(g: int) -> float:
		return IDLE * 0.9 + (REDLINE - IDLE) * clampf(r / float(GEARS[g]), 0.0, 1.15)
	var up_at := lerpf(2500.0, 5800.0, throttle)
	var down_at := lerpf(1600.0, 2600.0, throttle)
	_hold -= delta
	if _hold <= 0.0 and ext_gear <= 0:
		if gear < 6 and g_rpm.call(gear) > up_at and sp > 2.0:
			gear += 1
			_shift_t = 0.18 if throttle > 0.5 else 0.08
			_hold = 0.7
			_shots.append(["shift", 0.0])
		elif gear > 1 and g_rpm.call(gear) < down_at and g_rpm.call(gear - 1) < up_at - 400.0:
			gear -= 1
			_hold = 0.45
	if speed < -0.5:
		gear = 1
	var target: float = g_rpm.call(gear)
	if sp < 0.6:
		target = IDLE + throttle * 2400.0      # turgan joyda gaz bosish (neytral kabi)
	# yuk ostida aylanish sal tezroq ko'tariladi, gaz qo'yilganda pasayadi
	target += throttle * 180.0
	rpm = lerpf(rpm, clampf(target, IDLE * 0.85, REDLINE * 1.02), minf(1.0, delta * (7.0 if target > rpm else 4.0)))
	# shina: keskin burilish katta tezlikda, keskin tormoz, qo'l tormozi
	var lat := absf(steer) * sp / 24.0
	var s := 0.0
	if sp > 8.0:
		s = maxf(s, clampf((lat - 0.55) * 1.6, 0.0, 1.0))
	if brake and sp > 9.0 and speed > 0.0:
		s = maxf(s, clampf((sp - 9.0) / 14.0, 0.2, 0.8))
	if hb and sp > 5.0:
		s = maxf(s, clampf(sp / 18.0, 0.3, 1.0))
	if gas and sp < 6.0 and throttle > 0.9 and top_speed > 30.0:
		s = maxf(s, 0.25 * (1.0 - sp / 6.0))   # joyidan qattiq qo'zg'alish
	screech = s * (1.3 - grip * 0.3)

func shot(kind: String) -> void:
	_shots.append([kind, 0.0])

func _noise() -> float:
	return randf() * 2.0 - 1.0

## Ikki aylanishlik garmonikalar jadvali (512 nuqta): parametrlar sezilarli o'zgarganda qayta quriladi.
var _tab := PackedFloat32Array()
var _tab_key := Vector3(-1, -1, -1)
func _table(fk: float, h2: float, h3: float) -> PackedFloat32Array:
	var key := Vector3(snappedf(fk, 0.02), snappedf(h2, 0.01), snappedf(h3, 0.01))
	if key == _tab_key and _tab.size() == 512:
		return _tab
	_tab_key = key
	_tab.resize(512)
	for i in 512:
		var u := float(i) / 256.0          # 0..2: _ph + _sub
		var p := u * TAU
		_tab[i] = sin(p) * 0.55 * key.x + sin(p * 2.0) * (key.y + 0.15) + sin(p * 3.0) * (key.z + 0.12) + sin(p * 4.0) * 0.16 + sin(p * 6.0) * 0.08 + sin(u * PI) * 0.35 * key.x
	return _tab

## n ta namuna (stereo) yaratadi. Parametrlar blok boshida bir marta hisoblanadi (tez).
func fill(n: int, extra: Callable = Callable()) -> PackedVector2Array:
	var buf := PackedVector2Array()
	buf.resize(n)
	var k := minf(1.0, n / RATE * 6.0)
	_rpm_s += (rpm - _rpm_s) * k
	_thr_s += (throttle - _thr_s) * minf(1.0, n / RATE * 9.0)
	var vol_to := vol if on else 0.0
	var v0 := _vol_s
	_vol_s += (vol_to - _vol_s) * minf(1.0, n / RATE * 2.5)
	var scr0 := _scr_s
	_scr_s += (screech - _scr_s) * minf(1.0, n / RATE * 5.0)
	var fire := _rpm_s / 60.0 * 2.0 * (1.6 if small else 1.0)
	var dph := fire / RATE
	var load := 0.35 + 0.65 * _thr_s
	var decay := 5.0 + 5.0 * (1.0 - load)
	var h2 := 0.32 * load
	var h3 := 0.18 * load
	var bark_k := 0.25 + 0.5 * load
	var cut: float = [0.09, 0.14, 0.2][exhaust] * (0.75 + 0.5 * load) * (1.5 if small else 1.0)
	# kuzov/glushitel rezonansi (state-variable band-pass): salt ishlashda ham eshitiladigan g'uvillash
	var f0 := 150.0 + _rpm_s / 60.0 * 1.6
	var svf_f := 2.0 * sin(PI * f0 / RATE)
	var svf_q := 0.45
	var cut2 := minf(0.95, cut * 1.6)
	var fk := clampf(_rpm_s / 2600.0, 0.3, 1.0)     # past aylanishda asosiy ton kuchsiz (quloq eshitmaydi), garmonikalar kuchliroq
	var rr := clampf(_rpm_s / REDLINE, 0.0, 1.0)
	var intake_k := 0.06 * _thr_s * rr
	var g := (0.55 + 0.45 * load) * (0.7 + 0.5 * rr) * float([1.0, 1.25, 1.5][exhaust]) * 1.4
	var eng_on := maxf(v0, _vol_s) > 0.0005
	var scr_on := maxf(scr0, _scr_s) > 0.01
	var tab := _table(fk, h2, h3) if eng_on else _tab
	if not eng_on and not scr_on and _shots.is_empty():
		return buf      # jimlik: namuna-namuna hisoblamaymiz (piyoda yurganda protsessor tejaladi)
	var sq_f := 900.0 + 260.0 * sin(Time.get_ticks_msec() * 0.011)
	var dsq := sq_f / RATE
	for i in n:
		var out := 0.0
		var vv := lerpf(v0, _vol_s, float(i) / n)
		if eng_on:
			_ph += dph
			if _ph >= 1.0:
				_ph -= 1.0
				_sub = 1.0 - _sub
				_cyl_amp = 0.82 + randf() * 0.3
			var env := exp(-_ph * decay)
			# garmonikalar jadvaldan (6 ta sin o'rniga bitta o'qish)
			var x: float = tab[int((_ph + _sub) * 256.0) & 511] * (0.6 + 0.4 * env)
			x = (x + (randf() * 2.0 - 1.0) * env * bark_k) * _cyl_amp
			_lp += (x - _lp) * cut
			_lp2 += (_lp - _lp2) * cut2
			# SVF
			var hp := x - _bp2 - svf_q * _bp1
			_bp1 += svf_f * hp
			_bp2 += svf_f * _bp1
			out = (_lp2 + _bp1 * 0.4 + (randf() * 2.0 - 1.0) * intake_k) * g * vv
		if scr_on:
			_sq_ph += dsq
			if _sq_ph >= 1.0:
				_sq_ph -= 1.0
			var nz := randf() * 2.0 - 1.0
			_sq_lp += (nz - _sq_lp) * 0.35
			out += (sin(_sq_ph * TAU) * 0.5 + (nz - _sq_lp) * 0.6) * _scr_s * 0.22
		buf[i] = Vector2(out, out)
	# bir martalik ovozlar
	var j := 0
	while j < _shots.size():
		var sh: Array = _shots[j]
		var start: float = sh[1]
		var len := 0.4
		var kind: String = sh[0]
		match kind:
			"shift":
				len = 0.12
			"door_close":
				len = 0.5
			"door_open":
				len = 0.35
			"start":
				len = 1.1
		for i in n:
			var t: float = (start + i) / RATE
			if t > len:
				break
			var v := 0.0
			match kind:
				"shift":
					v = sin(TAU * 70.0 * t) * exp(-t * 40.0) * 0.12
				"door_close":
					v = sin(TAU * (55.0 + 40.0 * exp(-t * 30.0)) * t) * exp(-t * 14.0) * 0.55 + (randf() * 2.0 - 1.0) * exp(-t * 60.0) * 0.25
				"door_open":
					v = (randf() * 2.0 - 1.0) * exp(-t * 120.0) * 0.35 + (randf() * 2.0 - 1.0) * exp(-maxf(0.0, t - 0.08) * 90.0) * (0.2 if t > 0.08 else 0.0) + sin(TAU * 140.0 * t) * exp(-t * 25.0) * 0.08
				"start":
					v = ((randf() * 2.0 - 1.0) * 0.25 + sin(TAU * 90.0 * t) * 0.3) * (0.75 + 0.25 * sin(TAU * 11.0 * t)) * exp(-t * 2.5) * 0.4
			buf[i] += Vector2(v, v)
		sh[1] = start + n
		if (start + n) / RATE > len:
			_shots.remove_at(j)
		else:
			j += 1
	return buf
