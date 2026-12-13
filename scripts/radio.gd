extends Node
const SpikeLog = preload("res://scripts/spike_log.gd")
## Radio: kod bilan yaratilgan musiqa (mualliflik huquqi muammosi yo'q)
## va o'yin papkasidagi "radio" papkasidan o'zingizning .mp3/.ogg fayllaringiz.
## Shuningdek dvigatel ovozi, signal va sirena.

var main
var player: AudioStreamPlayer
var pb: AudioStreamGeneratorPlayback
var file_player: AudioStreamPlayer
var engine: AudioStreamPlayer
var epb: AudioStreamGeneratorPlayback
const RATE := 22050.0
const STATIONS := ["O'chiq", "Toshkent FM (doira)", "Retro FM", "Mening musiqam"]
var station := 0
var volume := 0.6
var sfx := 0.8          # effektlar balandligi (206)
var _files: Array[String] = []
var _file_i := 0
var _t := 0.0       # musiqa vaqti (namunalar)
var _seed := 1
# dvigatel
var engine_freq := 40.0
var exhaust := 0           # glushitel: 0 standart, 1 sport, 2 to'g'ri oqim (296)
var engine_vol := 0.0
var _ephase := 0.0
var _elp := 0.0
var _ev := 0.0
var horn_on := false
const EngineAudio = preload("res://scripts/engine_audio.gd")
var eng := EngineAudio.new()
## Bir martalik effekt: "door_open", "door_close", "start", "shift".
func play_sfx(kind: String) -> void:
	eng.shot(kind)
var _siren := false
var _hphase := 0.0
var _h2 := 0.0
var _sphase := 0.0

func setup(m) -> void:
	main = m
	player = _gen_player()
	player.bus = "Music"
	pb = player.get_stream_playback()
	engine = _gen_player(EngineAudio.RATE)
	engine.bus = "SFX"
	epb = engine.get_stream_playback()
	file_player = AudioStreamPlayer.new()
	file_player.bus = "Music"
	add_child(file_player)
	file_player.finished.connect(_next_file)
	_scan()

func _gen_player(rate := RATE) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = rate
	gen.buffer_length = 0.12
	p.stream = gen
	add_child(p)
	p.play()
	return p

func _scan() -> void:
	_files.clear()
	var dir := OS.get_executable_path().get_base_dir() + "/radio"
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		if f.get_extension().to_lower() in ["mp3", "ogg"]:
			_files.append(dir + "/" + f)

func next_station() -> String:
	station = (station + 1) % STATIONS.size()
	file_player.stop()
	if station == 3:
		_scan()
		if _files.is_empty():
			main.hud.toast("radio papkasiga .mp3 fayl qo'ying", Color.WHITE)
		else:
			_file_i = -1
			_next_file()
	_seed = station * 17 + 3
	return STATIONS[station]

func _next_file() -> void:
	if station != 3 or _files.is_empty():
		return
	_file_i = (_file_i + 1) % _files.size()
	var path := _files[_file_i]
	var stream: AudioStream
	if path.get_extension().to_lower() == "mp3":
		var s := AudioStreamMP3.new()
		s.data = FileAccess.get_file_as_bytes(path)
		stream = s
	else:
		stream = AudioStreamOggVorbis.load_from_file(path)
	file_player.stream = stream
	file_player.volume_db = linear_to_db(maxf(0.001, volume))
	file_player.play()

## Bosh menyu mavzusi: sekin, sharqona garmonik minor, doira va dutorga o'xshash chertish, uzun akkord fon.
var _menu := false
var _mt := 0.0
func menu_music(on: bool) -> void:
	_menu = on
	_mt = 0.0

func _sample_theme() -> float:
	var sec := _mt / RATE
	var bpm := 84.0
	var beat := sec * bpm / 60.0
	var step := int(beat * 2.0)
	var frac := beat * 2.0 - floorf(beat * 2.0)
	var bar := int(beat / 4.0)
	var prog := [0, -4, -2, -5]          # i - VI - VII - v
	var root: int = prog[bar % 4]
	var s := 0.0
	# uzun akkord fon (pad): kvinta va oktava, sekin tebranish
	for semi in [0, 7, 12, 15]:
		var f := _note_freq(110.0, root + semi)
		s += sin(TAU * f * sec + sin(sec * 0.7 + semi) * 0.6) * 0.035
	# doira: bum ... tak-tak
	var pat := [2, 0, 1, 0, 2, 1, 0, 1]
	var hit: int = pat[step % 8]
	if hit == 2:
		s += sin(TAU * (60.0 + 50.0 * exp(-frac * 25.0)) * sec) * exp(-frac * 14.0) * 0.42
	elif hit == 1:
		s += (randf() * 2.0 - 1.0) * exp(-frac * 35.0) * 0.1
	# dutor kuyi: sharqona garmonik minor, har 2-takt ibora
	var h := (step * 5 + bar * 3) % 12
	if h < 8 and bar >= 2:
		var semis: int = SCALE_A[(h * 2 + bar) % SCALE_A.size()] + root
		var mf := _note_freq(220.0, semis)
		var env := exp(-frac * 5.0)
		var ph := fmod(sec * mf, 1.0)
		s += (sin(ph * TAU) * 0.6 + sin(ph * TAU * 2.0) * 0.3 + sin(ph * TAU * 3.0) * 0.12) * env * 0.17
	return s

## Missiya musiqiy belgisi: boshlanishida doira zarbi va dutor arpedjiosi, tugaganda yorqin akkord.
var _sting_t := -1.0
var _sting_win := false

## Telefon tovushi: xabar (ikki nota) yoki qo'ng'iroq (uch marta).
var _ping_t := -1.0
var _ping_ring := false

func ping(ring := false) -> void:
	if not ring and main and main.snd and main.snd.play("phone_ping", -6.0, "UI", 0.0):
		return
	_ping_t = 0.0
	_ping_ring = ring

func _sample_ping() -> float:
	var sec := _ping_t / RATE
	var dur := 2.4 if _ping_ring else 0.5
	if sec > dur:
		_ping_t = -1.0
		return 0.0
	var f := 0.0
	var local := sec
	if _ping_ring:
		local = fmod(sec, 0.8)
		if local > 0.5:
			return 0.0
		f = 1318.5 if fmod(local, 0.1) < 0.05 else 1046.5
	else:
		f = 1568.0 if sec < 0.12 else 2093.0
		local = fmod(sec, 0.12) if sec < 0.24 else sec - 0.12
	return sin(TAU * f * sec) * exp(-local * 9.0) * 0.12

func sting(start: bool) -> void:
	if main and main.snd and main.snd.play("mission_start" if start else "mission_done", -5.0, "UI", 0.0):
		return
	_sting_t = 0.0
	_sting_win = not start

func _sample_sting() -> float:
	var sec := _sting_t / RATE
	if sec > 2.6:
		_sting_t = -1.0
		return 0.0
	var s := 0.0
	if not _sting_win:
		# ikki og'ir doira zarbi va ko'tariluvchi garmonik minor ibora
		for hit in [0.0, 0.32]:
			var f: float = sec - hit
			if f >= 0.0:
				s += sin(TAU * (58.0 + 60.0 * exp(-f * 22.0)) * f) * exp(-f * 9.0) * 0.5
		var notes := [0, 3, 7, 8, 11, 12]
		for i in notes.size():
			var f2 := sec - 0.55 - i * 0.11
			if f2 >= 0.0:
				var mf: float = _note_freq(220.0, notes[i])
				var ph := fmod(f2 * mf, 1.0)
				s += (sin(ph * TAU) * 0.6 + sin(ph * TAU * 2.0) * 0.3) * exp(-f2 * 4.0) * 0.16
	else:
		# g'alaba: major akkord, karnay kabi
		for semi in [0, 4, 7, 12, 16]:
			var f3: float = sec - 0.05 * semi / 4.0
			if f3 >= 0.0:
				var fr: float = _note_freq(261.6, semi)
				var ph2 := fmod(f3 * fr, 1.0)
				s += ((ph2 * 2.0 - 1.0) * 0.35 + sin(ph2 * TAU) * 0.5) * minf(1.0, f3 * 20.0) * exp(-f3 * 1.6) * 0.07
		s += sin(TAU * (60.0 + 40.0 * exp(-sec * 25.0)) * sec) * exp(-sec * 10.0) * 0.4
	return s

func siren(on: bool) -> void:
	_siren = on

# --- oddiy sintezator ---
const SCALE_A := [0, 2, 3, 5, 7, 8, 11, 12]     # sharqona garmonik minor
const SCALE_B := [0, 2, 4, 7, 9, 12, 14, 16]     # pentatonika

func _note_freq(base: float, semis: int) -> float:
	return base * pow(2.0, semis / 12.0)

func _sample_music() -> float:
	var sec := _t / RATE
	var bpm := 104.0 if station == 1 else 118.0
	var beat := sec * bpm / 60.0
	var step := int(beat * 2.0)           # 8-lik notalar
	var frac := beat * 2.0 - floorf(beat * 2.0)
	var bar := int(beat / 4.0)
	var s := 0.0
	# doira / baraban
	var pat := [1, 0, 0, 1, 0, 0, 1, 0] if station == 1 else [1, 0, 1, 0, 1, 0, 1, 1]
	var hit: int = pat[step % 8]
	if hit == 1:
		var env := exp(-frac * 18.0)
		s += sin(TAU * (70.0 + 60.0 * exp(-frac * 30.0)) * sec) * env * 0.5
	if step % 2 == 1:
		s += (randf() * 2.0 - 1.0) * exp(-frac * 40.0) * 0.12
	# bas
	var prog := [0, 0, 5, 7] if station == 1 else [0, 9, 5, 7]
	var root: int = prog[bar % 4]
	var bf := _note_freq(55.0, root)
	s += (1.0 if fmod(sec * bf, 1.0) < 0.5 else -1.0) * 0.07
	# kuy
	var sc: Array = SCALE_A if station == 1 else SCALE_B
	var h := (step * 7 + bar * 13 + _seed) % 16
	if h < 11:
		var semis: int = sc[(h * 3 + bar) % sc.size()] + root
		var mf := _note_freq(440.0 if station == 1 else 330.0, semis)
		var env2 := exp(-frac * (4.0 if station == 1 else 7.0))
		var ph := fmod(sec * mf, 1.0)
		s += (sin(ph * TAU) + 0.3 * sin(ph * TAU * 2.0)) * env2 * 0.16
	return s

func _process(_d: float) -> void:
	SpikeLog.begin("radio:p")
	_sl_process(_d)
	SpikeLog.end()

func _sl_process(_d: float) -> void:
	var gen_on := station in [1, 2]
	if pb:
		var n := pb.get_frames_available()
		if not _menu and not gen_on and _ping_t < 0.0 and _sting_t < 0.0:
			# jim: namuna-namuna hisoblamaymiz, bir martada sukut beriladi
			if n > 0:
				var z := PackedVector2Array()
				z.resize(n)
				pb.push_buffer(z)
			n = 0
		for i in n:
			var v := 0.0
			if _menu:
				v = _sample_theme() * volume
				_mt += 1.0
			elif gen_on:
				v = _sample_music() * volume
				_t += 1.0
			if _ping_t >= 0.0:
				v += _sample_ping() * sfx
				if _ping_t >= 0.0:
					_ping_t += 1.0
			if _sting_t >= 0.0:
				v += _sample_sting() * sfx
				if _sting_t >= 0.0:
					_sting_t += 1.0
			pb.push_frame(Vector2(v, v))
	if epb:
		var n2 := epb.get_frames_available()
		if n2 > 0:
			eng.exhaust = exhaust
			eng.vol = engine_vol * sfx * 1.6
			eng.on = engine_vol > 0.0
			var buf := eng.fill(n2)
			if horn_on or _siren:
				var sec := Time.get_ticks_msec() / 1000.0
				for i in n2:
					var out := 0.0
					if horn_on:
						# ikki tonli signal (420 va 504 Hz), yumshatilgan
						_hphase = fmod(_hphase + 420.0 / EngineAudio.RATE, 1.0)
						_h2 = fmod(_h2 + 504.0 / EngineAudio.RATE, 1.0)
						out += ((1.0 if _hphase < 0.5 else -1.0) * 0.5 + sin(_h2 * TAU) * 0.5 + (1.0 if _h2 < 0.5 else -1.0) * 0.3) * 0.06 * sfx
					if _siren:
						var sf := 700.0 + 250.0 * sin(sec * 5.0)
						_sphase = fmod(_sphase + sf / EngineAudio.RATE, 1.0)
						out += sin(_sphase * TAU) * 0.05
					buf[i] += Vector2(out, out)
			epb.push_buffer(buf)
	if file_player.playing:
		file_player.volume_db = linear_to_db(maxf(0.001, volume))
