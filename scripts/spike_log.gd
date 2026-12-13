extends Node
## Kadr "qotish" o'lchagichi: 33 ms dan uzun har bir kadr user://spikes.log ga yoziladi.
## Og'ir joylar SpikeLog.begin("nom") / SpikeLog.end() bilan belgilanadi: qaysi biri vaqt olgani ko'rinadi.
## Faylda oxirgi 400 qator saqlanadi. F3 menyusi yoki crash report o'qishi mumkin.

const LIMIT_MS := 33.0
const MAX_LINES := 400

static var _sections: Dictionary = {}     # nom -> shu kadrdagi ms
static var _stack: Array = []
static var enabled := true

var _lines: PackedStringArray = []
var _last_us := 0
var _dirty_t := 0.0
var _frames := 0
var spikes := 0
var worst_ms := 0.0
var _obj_prev := 0.0
var _pipe_prev := 0.0
## --spikeavg: har 600 kadrda bo'limlarning o'rtacha ms i (qotish emas, doimiy yuk qayerda)
var _avg_on := OS.get_cmdline_user_args().has("--spikeavg")
var _tot := {}
var _tot_ms := 0.0
var _tot_n := 0

func _pipes() -> float:
	return Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)

## Og'ir bo'lim boshlanishi.
static func begin(name: String) -> void:
	if enabled:
		_stack.append([name, Time.get_ticks_usec()])

## Oxirgi boshlangan bo'lim tugashi.
static func end() -> void:
	if not enabled or _stack.is_empty():
		return
	var e: Array = _stack.pop_back()
	var ms := float(Time.get_ticks_usec() - int(e[1])) / 1000.0
	_sections[e[0]] = float(_sections.get(e[0], 0.0)) + ms

## Bitta voqea (masalan, resurs yuklash) uchun tayyor vaqtni qo'shish.
static func add(name: String, ms: float) -> void:
	if enabled:
		_sections[name] = float(_sections.get(name, 0.0)) + ms

func _ready() -> void:
	process_priority = -1000   # kadr boshida ishlaydi
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last_us = Time.get_ticks_usec()
	var f := FileAccess.open("user://spikes.log", FileAccess.READ)
	if f:
		_lines = f.get_as_text().split("\n", false)
		if _lines.size() > MAX_LINES:
			_lines = _lines.slice(_lines.size() - MAX_LINES)

func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	var ms := float(now - _last_us) / 1000.0
	_last_us = now
	_frames += 1
	var obj := Performance.get_monitor(Performance.OBJECT_COUNT)
	var pipes := _pipes()
	# yuklash/menyu paytidagi birinchi kadrlarni hisoblamaymiz
	if _frames > 30 and ms > LIMIT_MS:
		spikes += 1
		worst_ms = maxf(worst_ms, ms)
		var parts: Array = []
		var keys := _sections.keys()
		keys.sort_custom(func(a, b): return float(_sections[a]) > float(_sections[b]))
		for k in keys:
			if float(_sections[k]) >= 1.0:
				parts.append("%s=%.1f" % [k, float(_sections[k])])
		var line := "%s %.1fms proc=%.1f phys=%.1f draws=%d obj%+d pipelines%+d | %s" % [
			Time.get_time_string_from_system(), ms,
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			int(obj - _obj_prev),
			int(pipes - _pipe_prev),
			" ".join(parts) if not parts.is_empty() else "?"]
		_lines.append(line)
		if OS.is_debug_build() or OS.get_cmdline_user_args().has("--spikes"):
			print("SPIKE ", line)
		_dirty_t = 2.0
	_obj_prev = obj
	_pipe_prev = pipes
	if _avg_on:
		for k in _sections:
			_tot[k] = float(_tot.get(k, 0.0)) + float(_sections[k])
		_tot_ms += ms
		_tot_n += 1
		if _tot_n >= 600:
			var keys := _tot.keys()
			keys.sort_custom(func(a, b): return float(_tot[a]) > float(_tot[b]))
			var parts: Array = []
			for k in keys.slice(0, 12):
				parts.append("%s=%.2f" % [k, float(_tot[k]) / _tot_n])
			print("SPIKEAVG frame=%.2fms proc=%.2f | %s" % [_tot_ms / _tot_n, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, " ".join(parts)])
			_tot.clear(); _tot_ms = 0.0; _tot_n = 0
	_sections.clear()
	_stack.clear()
	if _dirty_t > 0.0:
		_dirty_t -= delta
		if _dirty_t <= 0.0:
			_save()

func _save() -> void:
	if _lines.size() > MAX_LINES:
		_lines = _lines.slice(_lines.size() - MAX_LINES)
	var f := FileAccess.open("user://spikes.log", FileAccess.WRITE)
	if f:
		f.store_string("\n".join(_lines) + "\n")

func _exit_tree() -> void:
	_save()
