extends Node
## Avtomatik yangilanish.
## 1) Asosiy manba: repodagi "updates" shoxchasi. Unda latest.json (versiya va fayl manzili)
##    va ToshkentSimulator.zip (ichida exe) turadi. Uni tools/publish_update.sh yangilaydi,
##    shuning uchun qo'lda GitHub Release yaratish shart emas.
## 2) Zaxira manba: GitHub Releases (tag vX.Y.Z, asset ToshkentSimulator.exe), agar bo'lsa.
## Yuklab olingach o'yin o'zini almashtirib qayta ishga tushadi (Windows).

const VERSION := "0.9.36"
const REPO := "Firdavs5520/toshkent-simulator"
const ASSET := "ToshkentSimulator.exe"
const MANIFEST := "https://raw.githubusercontent.com/%s/updates/latest.json"

var http: HTTPRequest
var dl: HTTPRequest
var status := ""
var latest := ""
var _url := ""
var _zip := false          # yuklanadigan fayl zipmi (updates shoxchasi) yoki exe (Releases)
var _stage := 0            # 0 = latest.json, 1 = Releases
signal changed(text: String)

func _ready() -> void:
	_cleanup_old()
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
	_stage = 0
	http.cancel_request()
	http.request(MANIFEST % REPO, ["User-Agent: ToshkentSimulator", "Cache-Control: no-cache"])

func _check_releases() -> void:
	_stage = 1
	http.cancel_request()
	http.request("https://api.github.com/repos/%s/releases/latest" % REPO, ["User-Agent: ToshkentSimulator", "Accept: application/vnd.github+json"])

func _report() -> void:
	if latest == "" or not _newer(latest, VERSION):
		_status("Sizda eng yangi versiya: v" + VERSION)
	elif _url == "":
		_status("Yangi versiya %s bor, lekin fayl topilmadi" % latest)
	else:
		# oraliq versiyalar o'tkazib yuboriladi: har doim to'liq eng oxirgi versiya bitta faylda yuklanadi
		_status("Yangi versiya v%s bor (sizda v%s). Bitta yuklashda to'g'ridan-to'g'ri eng oxirgisiga o'tadi: \"Yuklab olish va o'rnatish\" tugmasini bosing." % [latest.trim_prefix("v"), VERSION])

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
	var ok := result == HTTPRequest.RESULT_SUCCESS and code == 200
	var j = JSON.parse_string(body.get_string_from_utf8()) if ok else null
	if _stage == 0:
		if ok and typeof(j) == TYPE_DICTIONARY and (String(j.get("url", "")) != "" or not (j.get("parts", []) as Array).is_empty()):
			latest = String(j.get("version", ""))
			_url = String(j.get("url", ""))
			_sha = String(j.get("exe_sha256", "")).to_lower()
			_zip = _url.ends_with(".zip")
			# katta versiyalar bo'laklarga bo'linadi (GitHub fayl chegarasi): ketma-ket yuklab, birlashtiramiz
			_parts = []
			for u in j.get("parts", []):
				_parts.append(String(u))
			if not _parts.is_empty():
				_zip = true
				if _url == "":
					_url = _parts[0]
			_report()
			return
		_check_releases()  # latest.json topilmadi: Releases'ni tekshiramiz
		return
	if result != HTTPRequest.RESULT_SUCCESS:
		_status("Internetga ulanib bo'lmadi. Internetni tekshirib, qayta urinib ko'ring.")
		return
	if code == 404:
		_status("Hali yangi versiya chiqarilmagan. Sizda eng so'nggisi: v" + VERSION)
		return
	if code == 403 or code == 429:
		_status("GitHub vaqtincha cheklov qo'ydi. Bir necha daqiqadan keyin urinib ko'ring.")
		return
	if not ok or typeof(j) != TYPE_DICTIONARY:
		_status("Yangilanish serveri javob bermadi (kod %d)" % code)
		return
	latest = String(j.get("tag_name", ""))
	_url = ""
	_zip = false
	for a2 in j.get("assets", []):
		if String(a2.get("name", "")) == ASSET:
			_url = String(a2.get("browser_download_url", ""))
	_report()

func has_update() -> bool:
	return _url != "" and _newer(latest, VERSION)

var _parts: Array = []
var _sha := ""        # exe ning SHA-256 xeshi (latest.json): buzilgan/o'zgartirilgan fayl o'rnatilmaydi
var _busy := false
var _part_i := 0
var _part_done := 0

func install() -> void:
	if _busy:
		return
	if not has_update():
		check()
		return
	if OS.get_name() != "Windows":
		_status("Avtomatik o'rnatish faqat Windows'da ishlaydi")
		return
	_status("Yuklab olinmoqda...")
	_busy = true
	if not _parts.is_empty():
		_part_i = 0
		_part_done = 0
		var z := FileAccess.open(OS.get_user_data_dir() + "/update.zip", FileAccess.WRITE)
		if z:
			z.close()
		_next_part()
		return
	dl.download_file = OS.get_user_data_dir() + ("/update.zip" if _zip else "/update.exe")
	dl.request(_url, ["User-Agent: ToshkentSimulator"])

func _next_part() -> void:
	_status("Yuklab olinmoqda... (%d / %d qism)" % [_part_i + 1, _parts.size()])
	dl.download_file = OS.get_user_data_dir() + "/update.part"
	dl.request(_parts[_part_i], ["User-Agent: ToshkentSimulator"])

func progress() -> float:
	var total := dl.get_body_size()
	if total <= 0:
		return 0.0
	var cur := float(dl.get_downloaded_bytes()) / float(total)
	if _parts.size() > 1:
		return (float(_part_i) + cur) / float(_parts.size())
	return cur

func _on_download(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_status("Yuklab bo'lmadi (kod %d). Qayta urinib ko'ring." % code)
		_busy = false
		return
	if not _parts.is_empty():
		# qismni umumiy zip oxiriga qo'shamiz
		var part := FileAccess.get_file_as_bytes(OS.get_user_data_dir() + "/update.part")
		var z := FileAccess.open(OS.get_user_data_dir() + "/update.zip", FileAccess.READ_WRITE)
		if z == null or part.is_empty():
			_status("Yuklangan qism buzilgan. Qayta urinib ko'ring.")
			_busy = false
			return
		z.seek_end()
		z.store_buffer(part)
		z.close()
		DirAccess.remove_absolute(OS.get_user_data_dir() + "/update.part")
		_part_i += 1
		if _part_i < _parts.size():
			_next_part()
			return
	var exe := OS.get_executable_path()
	var new_exe := OS.get_user_data_dir() + "/update.exe"
	if _zip and not _unzip(OS.get_user_data_dir() + "/update.zip", new_exe):
		_status("Yuklangan fayl buzilgan. Qayta urinib ko'ring.")
		_busy = false
		return
	if _sha != "" and FileAccess.get_sha256(new_exe).to_lower() != _sha:
		DirAccess.remove_absolute(new_exe)
		_status("Yuklangan fayl tekshiruvdan o'tmadi (xesh mos emas). Qayta urinib ko'ring.")
		_busy = false
		return
	# Almashtirish o'yin ichida, bat faylsiz: Windows ishlab turgan exe ni qayta nomlashga ruxsat beradi.
	# 1) yangi exe o'yin papkasiga vaqtinchalik nom bilan ko'chiriladi, 2) ishlab turgan exe .old ga
	# qayta nomlanadi, 3) yangisi asl nomni oladi, 4) yangi versiya ishga tushadi. .old keyingi safar o'chiriladi.
	var dir := exe.get_base_dir()
	var staged := dir + "/" + exe.get_file().get_basename() + ".new.exe"
	var old := dir + "/" + exe.get_file().get_basename() + ".old.exe"
	if FileAccess.file_exists(staged):
		DirAccess.remove_absolute(staged)
	if DirAccess.copy_absolute(new_exe, staged) != OK:
		_status("Yangilanishni o'yin papkasiga yozib bo'lmadi. O'yinni boshqa papkaga o'rnating yoki administrator sifatida oching.")
		_busy = false
		return
	if FileAccess.file_exists(old):
		DirAccess.remove_absolute(old)
	if DirAccess.rename_absolute(exe, old) != OK:
		DirAccess.remove_absolute(staged)
		_status("Ishlab turgan faylni almashtirib bo'lmadi. Qayta urinib ko'ring.")
		_busy = false
		return
	if DirAccess.rename_absolute(staged, exe) != OK:
		DirAccess.rename_absolute(old, exe)   # orqaga qaytaramiz
		_status("Yangi faylni joyiga qo'yib bo'lmadi. Qayta urinib ko'ring.")
		_busy = false
		return
	DirAccess.remove_absolute(new_exe)
	_status("O'rnatildi, o'yin qayta ochilmoqda...")
	OS.create_process(exe, [])
	get_tree().quit()

## Oldingi yangilanishdan qolgan eski exe va vaqtinchalik fayllarni o'chiradi.
func _cleanup_old() -> void:
	if OS.has_feature("editor"):
		return
	var exe := OS.get_executable_path()
	var base := exe.get_base_dir() + "/" + exe.get_file().get_basename()
	for f in [base + ".old.exe", base + ".new.exe", OS.get_user_data_dir() + "/update.bat", OS.get_user_data_dir() + "/update.exe"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)

## Zip ichidan exe ni chiqarib oladi.
func _unzip(zip_path: String, out_path: String) -> bool:
	var z := ZIPReader.new()
	if z.open(zip_path) != OK:
		return false
	for f in z.get_files():
		if f.get_file() == ASSET:
			var data := z.read_file(f)
			z.close()
			var o := FileAccess.open(out_path, FileAccess.WRITE)
			if o == null or data.size() < 1000000:
				return false
			o.store_buffer(data)
			o.close()
			DirAccess.remove_absolute(zip_path)
			return true
	z.close()
	return false
