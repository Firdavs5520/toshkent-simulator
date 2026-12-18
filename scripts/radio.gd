extends Node
const SpikeLog = preload("res://scripts/spike_log.gd")
const Sound = preload("res://scripts/sound.gd")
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
const STATIONS := ["O'chiq", "Toshkent FM", "Maqom FM", "Retro 90", "Lo-fi Chilonzor", "Mening musiqam"]
## Har stansiya: o'z musiqamiz (tools: /home/claude/work/radiogen/radio.py, numpy sintez), jingl va boshlovchi gaplari.
const CATS := ["", "radio_fm", "radio_maqom", "radio_retro", "radio_lofi"]
const JINGLE := ["", "j_fm", "j_maqom", "j_retro", "j_lofi"]
const USER := 5
const HOST := {
	1: ["Toshkent FM! Soat {time}, shahar uyg'oq, biz ham.", "Ob-havo: {weather}. Haydovchilar, ehtiyot bo'ling!", "Tirbandlik xabari: Chilonzorda harakat zich, aylanma yo'lni tanlang.",
		"Reklama: \"Chinor\" choyxonasi, oshimiz bilan maqtanamiz!", "Hozir eng ko'p so'ralgan qo'shiq. Sizga atab!", "Salom, Toshkent! Do'stlaringizga qo'ng'iroq qilishni unutmang."],
	2: ["Maqom FM. Shashmaqom ohanglari, sokin kayfiyat.", "Soat {time}. Choyingiz sovumasin, aziz tinglovchi.", "Ustoz sozandalardan ilhomlangan kuy. Doira va nay.",
		"Reklama: Chorsu bozori, ziravorlar qatori har kuni ochiq!"],
	3: ["Retro 90! Kassetalar davri qaytdi!", "Soat {time}. To'qsoninchi yillar ruhida davom etamiz!", "Esingizdami, diskotekada shu kuyga raqs tushardik?",
		"Reklama: TezTaksi, ilovada bir bosishda mashina!"],
	4: ["Lo-fi Chilonzor. Sekin, tinch, faqat siz va yo'l.", "Soat {time}. Tashqarida {weather}. Shoshilmang.", "Kechki shahar chiroqlari ostida yana bir kuy.",
		"Ishdan keyin dam oling. Biz shu yerdamiz."],
}
const HOST_DB := -6.0
var station := 0
var volume := 0.6
var sfx := 0.8          # effektlar balandligi (206)
var _files: Array[String] = []
var _phase := ""            # "jingle" yoki "track"
var _track_i := {}          # stansiya -> joriy trek
var _host_t := 0.0
var _rv := 0.0              # radio eshitilishi (mashinada 1, piyoda 0)
var chase: AudioStreamPlayer      # quvish musiqasi (133)
var venue: AudioStreamPlayer      # joy musiqasi: choyxonada maqom, fast-fudda estrada (133)
var _chase_v := 0.0
var _venue_v := 0.0
var _venue_id := ""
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
	# haqiqiy yozuv bo'lsa (CC0), o'shani chalamiz; bo'lmasa sintez
	if main != null and main.snd != null and kind in ["door_open", "door_close"]:
		var at: Vector3 = main.car.global_position if main.car != null else Vector3.ZERO
		if main.snd.at("car_" + kind, at, -2.0, 5.0, 40.0):
			return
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
	chase = AudioStreamPlayer.new()
	chase.bus = "Music"
	chase.volume_db = -60.0
	add_child(chase)
	venue = AudioStreamPlayer.new()
	venue.bus = "Music"
	venue.volume_db = -60.0
	add_child(venue)
	venue.finished.connect(func(): _venue_id = "")
	theme_player = AudioStreamPlayer.new()
	theme_player.bus = "Music"
	add_child(theme_player)
	# bosh kuy "Toshkent oqshomi" (o'zimiz sintez qilgan, tools/audio/theme.py); bo'lmasa eski kodli kuy orqa oqimda
	if ResourceLoader.exists(THEME_OGG):
		var og := load(THEME_OGG) as AudioStreamOggVorbis
		if og:
			og.loop = true
			og.loop_offset = THEME_LOOP
			_theme_wav = og
	if _theme_wav == null:
		_theme_task = WorkerThreadPool.add_task(_render_theme_task, true, "menu theme")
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
	_host_t = 0.0
	if station == USER:
		_scan()
		if _files.is_empty():
			main.hud.toast("radio papkasiga .mp3 fayl qo'ying", Color.WHITE)
		else:
			_file_i = -1
			_next_file()
	elif station > 0:
		_jingle_then_track(true)
	_seed = station * 17 + 3
	return STATIONS[station]

## Stansiya treklari (Sound bankida yuklangan).
func _tracks(st_i: int) -> Array:
	if Sound.inst == null or st_i <= 0 or st_i >= CATS.size():
		return []
	return Sound.inst.bank.get(CATS[st_i], [])

func _jingle_then_track(first: bool) -> void:
	var tr := _tracks(station)
	if tr.is_empty():
		return
	_phase = "jingle"
	var j = null
	if Sound.inst and Sound.inst.bank.has("radio_jingle"):
		for js in Sound.inst.bank["radio_jingle"]:
			if String((js as AudioStream).resource_path).get_file().begins_with(JINGLE[station]):
				j = js
	if j != null:
		file_player.stream = j
		file_player.play()
	else:
		_play_track(first)
	if not first or randf() < 0.6:
		_host_line()

func _play_track(first: bool) -> void:
	var tr := _tracks(station)
	if tr.is_empty():
		return
	_phase = "track"
	var i := int(_track_i.get(station, randi() % tr.size()))
	if not first:
		i = (i + 1) % tr.size()
	_track_i[station] = i
	file_player.stream = tr[i]
	file_player.play(0.0 if not first else randf_range(0.0, 20.0))

## Boshlovchi gapi (matn: ekranda stansiya nomi bilan; ovoz yo'q, faqat jingl).
func _host_line() -> void:
	if main == null or main.hud == null or main.mode != "car" or not HOST.has(station):
		return
	var lines: Array = HOST[station]
	var t: String = lines[randi() % lines.size()]
	var h: float = float(main.state.hour)
	var w: String = String(main.weather.weather).to_lower() if main.weather else "ochiq"
	t = t.replace("{time}", "%02d:%02d" % [int(h), int((h - floorf(h)) * 60.0)]).replace("{weather}", w)
	main.hud.overhear("Radio · " + String(STATIONS[station]), t, 5.0)

func _next_file() -> void:
	if station > 0 and station < USER:
		if _phase == "jingle":
			_play_track(false if _track_i.has(station) else true)
		else:
			_jingle_then_track(false)
		return
	if station != USER or _files.is_empty():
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
	_theme_sync(true)

var theme_player: AudioStreamPlayer
var _theme_wav: AudioStream
var _theme_task := -1
var _theme_vol := -1.0
var _theme_fade := 1.0                 # 0..1: kirish sahnasi tugagach kuy sekin so'nadi
const THEME_OGG := "res://assets/audio/theme_main.ogg"
const THEME_LOOP := 4 * 4 * 60.0 / 84.0   # 4 taktli kirishdan keyin aylanadi

## Bosh kuy menyuda va "faqat xarita" kirish sahnasida (parvozda) chaladi; boshqa paytda sekin so'nadi.
func _theme_sync(restart := false) -> void:
	if _theme_task >= 0 and WorkerThreadPool.is_task_completed(_theme_task):
		WorkerThreadPool.wait_for_task_completion(_theme_task)
		_theme_task = -1
	if theme_player == null or _theme_wav == null:
		return
	var want: bool = _menu or (main != null and bool(main.get("opening_active")))
	if want:
		_theme_fade = 1.0
		if theme_player.stream != _theme_wav:
			theme_player.stream = _theme_wav
		if not theme_player.playing or restart:
			theme_player.play()
	elif theme_player.playing:
		_theme_fade -= get_process_delta_time() / 3.0
		if _theme_fade <= 0.0 or restart:
			theme_player.stop()
			_theme_fade = 1.0
	var v := volume * _theme_fade
	if _theme_vol != v:
		_theme_vol = v
		theme_player.volume_db = linear_to_db(maxf(0.0001, v))

## Orqa oqimda: 18 takt kuyni hisoblab, 2-taktdan 18-taktgacha aylanadigan WAV yasaydi.
func _render_theme_task() -> void:
	var t0 := Time.get_ticks_msec()
	var bars := 18
	var bar_s := 4.0 * 60.0 / 84.0
	var n := int(bars * bar_s * RATE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 84
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var v := clampf(_theme_at(float(i) / RATE, rng), -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = int(RATE)
	w.stereo = false
	w.data = data
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_begin = int(2.0 * bar_s * RATE)
	w.loop_end = n
	_theme_wav = w
	print("RADIO menyu kuyi tayyor: %d ms" % (Time.get_ticks_msec() - t0))

## _sample_theme bilan bir xil kuy, lekin vaqt bo'yicha (holatsiz, oqimda ishlaydi).
static func _theme_at(sec: float, rng: RandomNumberGenerator) -> float:
	var beat := sec * 84.0 / 60.0
	var step := int(beat * 2.0)
	var frac := beat * 2.0 - floorf(beat * 2.0)
	var bar := int(beat / 4.0)
	var root: int = [0, -4, -2, -5][bar % 4]
	var s := 0.0
	for semi in [0, 7, 12, 15]:
		var f := 110.0 * pow(2.0, (root + semi) / 12.0)
		s += sin(TAU * f * sec + sin(sec * 0.7 + semi) * 0.6) * 0.035
	var hit: int = [2, 0, 1, 0, 2, 1, 0, 1][step % 8]
	if hit == 2:
		s += sin(TAU * (60.0 + 50.0 * exp(-frac * 25.0)) * sec) * exp(-frac * 14.0) * 0.42
	elif hit == 1:
		s += (rng.randf() * 2.0 - 1.0) * exp(-frac * 35.0) * 0.1
	var h := (step * 5 + bar * 3) % 12
	if h < 8 and bar >= 2:
		var semis: int = SCALE_A[(h * 2 + bar) % SCALE_A.size()] + root
		var mf := 220.0 * pow(2.0, semis / 12.0)
		var env := exp(-frac * 5.0)
		var ph := fmod(sec * mf, 1.0)
		s += (sin(ph * TAU) * 0.6 + sin(ph * TAU * 2.0) * 0.3 + sin(ph * TAU * 3.0) * 0.12) * env * 0.17
	return s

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

func _process(_d: float) -> void:
	SpikeLog.begin("radio:p")
	_sl_process(_d)
	SpikeLog.end()

func _sl_process(_d: float) -> void:
	if pb:
		var n := pb.get_frames_available()
		_theme_sync()
		if _ping_t < 0.0 and _sting_t < 0.0:
			# jim: namuna-namuna hisoblamaymiz, bir martada sukut beriladi
			if n > 0:
				var z := PackedVector2Array()
				z.resize(n)
				pb.push_buffer(z)
			n = 0
		for i in n:
			var v := 0.0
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
	_situational(_d)
	if file_player.playing:
		var want := 1.0 if main != null and (main.mode == "car" or station == USER) else 0.0
		_rv = move_toward(_rv, want, _d * 1.5)
		# quvish musiqasi chalinayotganda radio pasayadi
		file_player.volume_db = linear_to_db(maxf(0.001, volume * _rv * (1.0 - 0.7 * _chase_v)))
	if main != null and main.mode == "car" and station > 0 and station < USER:
		_host_t += _d
		if _host_t > 95.0:
			_host_t = 0.0
			_host_line()

## Vaziyatga mos musiqa (133): militsiya quvganda tarang sikl; choyxona, osh markazi,
## kabobxonada sekin maqom, fast-fud va somsaxonada estrada (joyning o'z radiosi).
func _situational(d: float) -> void:
	if main == null or not main.in_game:
		_chase_v = move_toward(_chase_v, 0.0, d)
		_venue_v = move_toward(_venue_v, 0.0, d)
	else:
		var w: int = int(main.police.wanted) if main.police else 0
		_chase_v = move_toward(_chase_v, 1.0 if w >= 2 and main.in_prison <= 0.0 else 0.0, d * (0.6 if w >= 2 else 0.25))
		var vid := ""
		if main.interiors and main.interiors.inside in ["choyxona", "osh", "kabob"]:
			vid = "radio_maqom"
		elif main.interiors and main.interiors.inside in ["fastfud", "somsa", "kiyim", "sartarosh"]:
			vid = "radio_fm"
		elif main.interiors and main.interiors.inside == "sport":
			vid = "radio_retro"
		if vid != "" and vid != _venue_id and Sound.inst and Sound.inst.bank.has(vid):
			var arr: Array = Sound.inst.bank[vid]
			venue.stream = arr[randi() % arr.size()]
			venue.play(randf_range(0.0, 30.0))
			_venue_id = vid
		var in_venue: bool = vid != "" and vid == _venue_id
		_venue_v = move_toward(_venue_v, 1.0 if in_venue else 0.0, d * 0.8)
		if _venue_v <= 0.0 and venue.playing and not in_venue:
			venue.stop()
			_venue_id = ""
	if _chase_v > 0.0 and not chase.playing and Sound.inst and Sound.inst.bank.has("music_chase"):
		var cs: AudioStream = Sound.inst.bank["music_chase"][0]
		if cs is AudioStreamOggVorbis:
			(cs as AudioStreamOggVorbis).loop = true
		chase.stream = cs
		chase.play()
	elif _chase_v <= 0.0 and chase.playing:
		chase.stop()
	chase.volume_db = linear_to_db(maxf(0.0001, volume * 0.8 * _chase_v))
	venue.volume_db = linear_to_db(maxf(0.0001, volume * 0.35 * _venue_v))
