extends Node
## Avtomatik yangilanish: GitHub Releases'dan yangi versiyani tekshiradi,
## yuklab oladi va o'yinni o'zi almashtirib qayta ishga tushiradi.
## Sozlash: REPO ga "foydalanuvchi/repo" yozing (masalan "Firdavs5520/toshkent-simulator").
## Har bir yangi versiyada GitHub'da Release yarating, tag = versiya (masalan v0.3.0),
## va unga ToshkentSimulator.exe faylini biriktiring.

const VERSION := "0.3.0"
const REPO := "Firdavs5520/toshkent-simulator"
const ASSET := "ToshkentSimulator.exe"

var http: HTTPRequest
var dl: HTTPRequest
var status := ""
var latest := ""
var _url := ""
signal changed(text: String)

func _ready() -> void:
	http = HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(_on_check)
	dl = HTTPRequest.new()
	add_child(dl)
	dl.request_completed.connect(_on_download)

func _status(t: String) -> void:
	status = t
	changed.emit(t)

func check() -> void:
	if REPO == "":
		_status("Yangilanish manzili hali sozlanmagan (GitHub kerak). Versiya: " + VERSION)
		return
	_status("Tekshirilmoqda...")
	http.request("https://api.github.com/repos/%s/releases/latest" % REPO, ["User-Agent: ToshkentSimulator", "Accept: application/vnd.github+json"])

func _ver(s: String) -> Array:
	var out := []
	for p in s.trim_prefix("v").split("."):
		out.append(int(p))
	return out

func _newer(a: String, b: String) -> bool:
	var x := _ver(a)
	var y := _ver(b)
	for i in maxi(x.size(), y.size()):
		var xi: int = x[i] if i < x.size() else 0
		var yi: int = y[i] if i < y.size() else 0
		if xi != yi:
			return xi > yi
	return false

func _on_check(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and code == 404:
		_status("Hali yangi versiya chiqarilmagan. Sizda eng so'nggisi: v" + VERSION)
		return
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_status("Internet yoki GitHub bilan aloqa yo'q (kod %d)" % code)
		return
	var j = JSON.parse_string(body.get_string_from_utf8())
	if typeof(j) != TYPE_DICTIONARY:
		_status("Javob noto'g'ri")
		return
	latest = String(j.get("tag_name", ""))
	_url = ""
	for a in j.get("assets", []):
		if String(a.get("name", "")) == ASSET:
			_url = String(a.get("browser_download_url", ""))
	if not _newer(latest, VERSION):
		_status("Sizda eng yangi versiya: " + VERSION)
	elif _url == "":
		_status("Yangi versiya %s bor, lekin fayl topilmadi" % latest)
	else:
		_status("Yangi versiya %s bor. \"Yangilash\" tugmasini bosing." % latest)

func has_update() -> bool:
	return _url != "" and _newer(latest, VERSION)

func install() -> void:
	if not has_update():
		check()
		return
	if OS.get_name() != "Windows":
		_status("Avtomatik o'rnatish faqat Windows'da ishlaydi")
		return
	_status("Yuklab olinmoqda...")
	dl.download_file = OS.get_user_data_dir() + "/update.exe"
	dl.request(_url, ["User-Agent: ToshkentSimulator"])

func progress() -> float:
	var total := dl.get_body_size()
	if total <= 0:
		return 0.0
	return float(dl.get_downloaded_bytes()) / float(total)

func _on_download(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_status("Yuklab bo'lmadi (kod %d)" % code)
		return
	var exe := OS.get_executable_path()
	var new_exe := OS.get_user_data_dir() + "/update.exe"
	var bat := OS.get_user_data_dir() + "/update.bat"
	var f := FileAccess.open(bat, FileAccess.WRITE)
	f.store_string("@echo off\r\ntimeout /t 2 /nobreak >nul\r\nmove /y \"%s\" \"%s\"\r\nstart \"\" \"%s\"\r\n" % [new_exe.replace("/", "\\"), exe.replace("/", "\\"), exe.replace("/", "\\")])
	f.close()
	_status("O'rnatilmoqda, o'yin qayta ochiladi...")
	OS.create_process("cmd.exe", ["/c", bat.replace("/", "\\")])
	get_tree().quit()
