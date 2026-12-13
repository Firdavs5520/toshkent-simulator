extends Node
## Xato hisobotlari (62): o'yin qulasa yoki skript xatosi bo'lsa, Sentry'ga yuboriladi.
## SDK'siz, oddiy HTTP: DSN bo'sh bo'lsa hech narsa yuborilmaydi.
## Sozlamalar → Interfeys: "Xato hisobotlarini yuborish" (o'chirsa bo'ladi).
## Yuboriladigan narsa: xato matni, o'yin versiyasi, OS va videokarta nomi, jurnalning oxirgi qismi.
## Shaxsiy ma'lumot (ism, pochta, saqlangan o'yin) yuborilmaydi.

## Sentry loyihasining DSN'i (Project Settings → Client Keys).
const DSN := "https://1e2d94c73953aeacea555eadbe05ee9c@o4512589158875136.ingest.de.sentry.io/4512589260390480"
const FLAG := "user://running.flag"
const MAX_PER_RUN := 5

var _sent := 0
var _queue: Array = []
var _mutex := Mutex.new()
var _logger

class ErrLogger extends Logger:
	var owner_node
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _bt: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		owner_node._push("%s (%s:%d %s)" % [rationale if rationale != "" else code, file.get_file(), line, function])
	func _log_message(_m: String, _e: bool) -> void:
		pass

func _ready() -> void:
	if DSN == "" or OS.has_feature("editor"):
		return
	# oldingi ishga tushirish to'g'ri yopilmagan bo'lsa: qulagan
	if FileAccess.file_exists(FLAG):
		_send("O'yin kutilmaganda yopildi (oldingi ishga tushirish)", _last_log())
	var f := FileAccess.open(FLAG, FileAccess.WRITE)
	if f:
		f.store_string(Time.get_datetime_string_from_system())
	_logger = ErrLogger.new()
	_logger.owner_node = self
	OS.add_logger(_logger)

func _exit_tree() -> void:
	if FileAccess.file_exists(FLAG):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(FLAG))

func _push(msg: String) -> void:
	_mutex.lock()
	if _queue.size() < 20:
		_queue.append(msg)
	_mutex.unlock()

func _process(_d: float) -> void:
	if _queue.is_empty():
		return
	_mutex.lock()
	var q := _queue.duplicate()
	_queue.clear()
	_mutex.unlock()
	for m in q:
		_send(m, "")

func _enabled() -> bool:
	var cf := ConfigFile.new()
	if cf.load("user://settings.cfg") == OK:
		return bool(cf.get_value("s", "crash_reports", true))
	return true

func _last_log() -> String:
	var dir := DirAccess.open("user://logs")
	if dir == null:
		return ""
	var files := Array(dir.get_files()).filter(func(n): return n.ends_with(".log") and n != "godot.log")
	files.sort()
	if files.is_empty():
		return ""
	var f := FileAccess.open("user://logs/" + String(files[-1]), FileAccess.READ)
	if f == null:
		return ""
	var t := f.get_as_text()
	return t.substr(maxi(0, t.length() - 6000))

## Shaxsiy ma'lumotni olib tashlaydi: foydalanuvchi papkasi nomlari, user:// yo'li.
func _scrub(t: String) -> String:
	var re := RegEx.new()
	re.compile("(?i)([A-Z]:[\\\\/]+Users[\\\\/]+)[^\\\\/\\s]+")
	t = re.sub(t, "$1<user>", true)
	re.compile("(/home/|/Users/)[^/\\s]+")
	t = re.sub(t, "$1<user>", true)
	return t.replace(OS.get_user_data_dir(), "user://")

func _send(msg: String, log_tail: String) -> void:
	if DSN == "" or _sent >= MAX_PER_RUN or not _enabled():
		return
	_sent += 1
	msg = _scrub(msg)
	log_tail = _scrub(log_tail)
	# DSN: https://KEY@HOST/PROJECT
	var rest := DSN.substr(DSN.find("://") + 3)
	var key := rest.substr(0, rest.find("@"))
	var host := rest.substr(rest.find("@") + 1)
	var project := host.substr(host.rfind("/") + 1)
	host = host.substr(0, host.rfind("/"))
	var url := "https://%s/api/%s/envelope/" % [host, project]
	var eid := ""
	for i in 32:
		eid += "0123456789abcdef"[randi() % 16]
	var ver := "0.0.0"
	if ResourceLoader.exists("res://scripts/updater.gd"):
		ver = load("res://scripts/updater.gd").VERSION
	var ev := {
		"event_id": eid, "timestamp": Time.get_unix_time_from_system(), "platform": "other", "level": "error",
		"release": "toshkent-simulator@" + ver, "message": {"formatted": msg},
		"contexts": {"os": {"name": OS.get_name(), "version": OS.get_version()}, "gpu": {"name": RenderingServer.get_video_adapter_name()}},
		"extra": {"log_tail": log_tail},
	}
	var body := JSON.stringify({"event_id": eid, "dsn": DSN}) + "\n" + JSON.stringify({"type": "event"}) + "\n" + JSON.stringify(ev) + "\n"
	var req := HTTPRequest.new()
	add_child(req)
	req.request_completed.connect(func(_r, _c, _h, _b): req.queue_free())
	req.request(url, ["Content-Type: application/x-sentry-envelope",
		"X-Sentry-Auth: Sentry sentry_version=7, sentry_key=%s, sentry_client=toshkent/%s" % [key, ver]], HTTPClient.METHOD_POST, body)
