extends Node
## Avtomatik yangilanish.
## 1) Asosiy manba: repodagi "updates" shoxchasi. Unda latest.json (versiya va fayl manzili)
##    va ToshkentSimulator.zip (ichida exe) turadi. Uni tools/publish_update.sh yangilaydi,
##    shuning uchun qo'lda GitHub Release yaratish shart emas.
## 2) Zaxira manba: GitHub Releases (tag vX.Y.Z, asset ToshkentSimulator.exe), agar bo'lsa.
## Yuklab olingach o'yin o'zini almashtirib qayta ishga tushadi (Windows).

const VERSION := "0.9.138"
const REPO := "Firdavs5520/toshkent-simulator"
const ASSET := "ToshkentSimulator.exe"
const MANIFEST := "https://raw.githubusercontent.com/%s/updates/latest.json"
## Sinov uchun manifest manzili: --updurl=http://127.0.0.1:8765/latest.json (o'yinchi ishlatmaydi).
var manifest_url := ""

var http: HTTPRequest
var status := ""
var latest := ""
var _url := ""
var _zip := false          # yuklanadigan fayl zipmi (updates shoxchasi) yoki exe (Releases)
var _stage := 0            # 0 = latest.json, 1 = Releases
signal changed(text: String)

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--updurl="):
			manifest_url = a.trim_prefix("--updurl=")
		if a == "--updtest":
			_test = true
	_cleanup_old()
	if _test:
		_run_test.call_deferred()
	http = HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(_on_check)

## --updtest: manifestni tekshiradi, yamoq yoki to'liq yo'l bilan yangi exe ni yig'adi (almashtirmaydi), chiqadi.
## --updfull: yamoqni o'tkazib to'liq zip; --updchunk=N: Range bo'lagi (baytda).
func _run_test() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--updchunk="):
			chunk = int(a.trim_prefix("--updchunk="))
		if a == "--updfull":
			_man_force_full = true
	check()
	while status == "Tekshirilmoqda..." or status == "":
		await changed
	print("UPDTEST check: ", status, " latest=", latest)
	if _man_force_full:
		_man["patch"] = ""
	await install()
	print("UPDTEST END status=", status)
	get_tree().quit()

var _man_force_full := false

func _status(t: String) -> void:
	if _test and t != status:
		print("UPD ", t)
	status = t
	changed.emit(t)

func check() -> void:
	if _busy:   # yuklash ketayotganda qayta tekshirish uni buzmasin
		return
	if REPO == "":
		_status("Yangilanish manzili hali sozlanmagan (GitHub kerak). Versiya: " + VERSION)
		return
	_status("Tekshirilmoqda...")
	_stage = 0
	http.cancel_request()
	http.request(manifest_url if manifest_url != "" else MANIFEST % REPO, ["User-Agent: ToshkentSimulator", "Cache-Control: no-cache"])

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
			_man = j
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
var _man: Dictionary = {}   # latest.json to'liq (yamoq maydonlari uchun)
var _rq: HTTPRequest        # bo'lakli (Range) yuklovchi
var _dl_done := 0
var _dl_total := 0
var _step := 0.0            # xesh/yig'ish bosqichi ulushi (yuklash bo'lmaganda)
## Bitta Range so'rovi hajmi: sekin internetda ham tez-tez saqlanadi (uzilsa shu joydan davom etadi).
var chunk := 4 * 1024 * 1024
const DL_STATE := "/update_dl.json"

func install() -> void:
	if _busy:
		return
	if not has_update():
		check()
		return
	if OS.get_name() != "Windows" and not _test:
		_status("Avtomatik o'rnatish faqat Windows'da ishlaydi")
		return
	_busy = true
	var new_exe := OS.get_user_data_dir() + "/update.exe"
	var ok := false
	if _patch_ok():
		ok = await _install_patch(new_exe)
		if not ok and not _failed_hard:
			_status("Yamoq ishlamadi, to'liq versiya yuklanmoqda...")
	if not ok and not _failed_hard:
		ok = await _install_full(new_exe)
	if ok:
		_finish(new_exe)
	_busy = false

var _failed_hard := false   # tarmoq uzildi: to'liq yuklashga o'tmaymiz (keyingi safar shu joydan davom etadi)
var _test := false          # --updtest: Windows bo'lmasa ham yuklab yig'adi, almashtirmaydi

## Yamoq ma'noli bo'lsa: manifestda bor, o'yin exe ichida PCK bilan ishlayapti.
func _patch_ok() -> bool:
	if String(_man.get("patch", "")) == "" or not _zip or (OS.has_feature("editor") and not _test):
		return false
	var zsz := float(_man.get("size", 0))
	return zsz <= 0.0 or float(_man.get("patch_size", 0)) < zsz * 0.7

func _fetch(url: String) -> PackedByteArray:
	_rq_ensure()
	var err := _rq.request(url, ["User-Agent: ToshkentSimulator", "Cache-Control: no-cache"])
	if err != OK:
		return PackedByteArray()
	var r: Array = await _rq.request_completed
	if int(r[0]) != HTTPRequest.RESULT_SUCCESS or int(r[1]) != 200:
		return PackedByteArray()
	return r[3]

func _rq_ensure() -> void:
	if _rq == null:
		_rq = HTTPRequest.new()
		_rq.timeout = 40.0
		add_child(_rq)

func _install_patch(new_exe: String) -> bool:
	_status("Yangilanish ro'yxati olinmoqda...")
	var pj := await _fetch(String(_man["patch"]))
	if pj.is_empty():
		return false
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	hc.update(pj)
	if hc.finish().hex_encode() != String(_man.get("patch_sha256", "")).to_lower():
		return false
	var p = JSON.parse_string(pj.get_string_from_utf8())
	if typeof(p) != TYPE_DICTIONARY:
		return false
	_status("O'rnatilgan versiya tekshirilmoqda...")
	var exe := _self_exe()
	var have: Dictionary = await _local_index(exe)
	var segs: Array = p.get("segs", [])
	var need_blob := false
	for sg in segs:
		var h := String(sg[0])
		if have.has(h):
			continue
		if int(sg[2]) < 0:
			print("UPDATE patch: bo'lak yo'q ", h, " -> to'liq")
			return false
		need_blob = true
	var blob := OS.get_user_data_dir() + "/update.blob"
	var bsz := int(p.get("blob_size", 0))
	if need_blob and bsz > 0:
		var key := "blob:" + String(p.get("blob_sha256", ""))
		if not await _rdl(p.get("blob_parts", []), int(p.get("part_size", 41943040)), bsz, blob, key, "faqat o'zgargan qismlar"):
			return false
		_status("Tekshirilmoqda...")
		if FileAccess.get_sha256(blob).to_lower() != String(p.get("blob_sha256", "")).to_lower():
			_dl_clear(blob)
			return false
	_status("Yangi versiya yig'ilmoqda...")
	var src := FileAccess.open(exe, FileAccess.READ)
	var bf: FileAccess = FileAccess.open(blob, FileAccess.READ) if need_blob and bsz > 0 else null
	var out := FileAccess.open(new_exe, FileAccess.WRITE)
	if src == null or out == null or (need_blob and bsz > 0 and bf == null):
		return false
	var done := 0
	var tot := maxi(int(p.get("exe_size", 1)), 1)
	for sg in segs:
		var h := String(sg[0])
		var ln := int(sg[1])
		var f: FileAccess = src
		if have.has(h):
			src.seek(int(have[h]))
		else:
			f = bf
			bf.seek(int(sg[2]))
		var left := ln
		while left > 0:
			var b := f.get_buffer(mini(left, 4 << 20))
			if b.is_empty():
				out.close()
				return false
			out.store_buffer(b)
			left -= b.size()
			done += b.size()
			if done % (32 << 20) < b.size():
				_step = float(done) / float(tot)
				await get_tree().process_frame
	out.close()
	src.close()
	if bf:
		bf.close()
	if FileAccess.get_sha256(new_exe).to_lower() != _sha:
		print("UPDATE patch: yig'ilgan exe xeshi mos emas -> to'liq")
		return false
	_dl_clear(blob)
	print("UPDATE patch OK: yuklandi %d bayt (to'liq zip %d)" % [bsz if need_blob else 0, int(_man.get("size", 0))])
	return true

func _install_full(new_exe: String) -> bool:
	var zip := OS.get_user_data_dir() + "/update.zip"
	var urls: Array = _parts if not _parts.is_empty() else [_url]
	if not _zip:
		# GitHub Releases zaxirasi: bitta exe, hajmi noma'lum bo'lishi mumkin
		var b := await _fetch(_url)
		if b.size() < 1000000:
			_status("Yuklab bo'lmadi. Qayta urinib ko'ring.")
			return false
		var o := FileAccess.open(new_exe, FileAccess.WRITE)
		o.store_buffer(b)
		o.close()
		return true
	var size := int(_man.get("size", 0))
	if size <= 0:
		_status("Yangilanish ma'lumoti eskirgan. Qayta tekshiring.")
		return false
	if not await _rdl(urls, int(_man.get("part_size", 41943040)), size, zip, "zip:" + _sha, "to'liq versiya"):
		return false
	_status("Ochilmoqda...")
	await get_tree().process_frame
	if not _unzip(zip, new_exe):
		_dl_clear(zip)
		_status("Yuklangan fayl buzilgan. Qayta urinib ko'ring.")
		return false
	_dl_clear(zip)
	return true

## Bo'lakli, uzilsa davom etadigan yuklash. urls = ketma-ket qismlar (har biri part_size, oxirgisi qisqa),
## total = umumiy hajm. Holat (key) user:// da saqlanadi: o'yin yopilsa ham keyingi safar shu joydan davom etadi.
func _rdl(urls: Array, part_size: int, total: int, out: String, key: String, what: String) -> bool:
	_rq_ensure()
	var st_path := OS.get_user_data_dir() + DL_STATE
	var st = JSON.parse_string(FileAccess.get_file_as_string(st_path)) if FileAccess.file_exists(st_path) else null
	var pos := 0
	if typeof(st) == TYPE_DICTIONARY and String(st.get("key", "")) == key and String(st.get("out", "")) == out and FileAccess.file_exists(out):
		var rf := FileAccess.open(out, FileAccess.READ)
		pos = rf.get_length() if rf else 0
		if rf:
			rf.close()
		if pos > total:
			pos = 0
		elif pos > 0:
			print("UPDATE davom: %d / %d bayt" % [pos, total])
	if pos == 0:
		var nf := FileAccess.open(out, FileAccess.WRITE)
		if nf == null:
			_status("Yuklash faylini yozib bo'lmadi (disk to'lgan bo'lishi mumkin).")
			_failed_hard = true
			return false
		nf.close()
	var sf := FileAccess.open(st_path, FileAccess.WRITE)
	if sf:
		sf.store_string(JSON.stringify({"key": key, "out": out}))
		sf.close()
	_dl_total = total
	_dl_done = pos
	var fails := 0
	while pos < total:
		var part := floori(float(pos) / float(part_size))
		if part >= urls.size():
			_failed_hard = true
			return false
		var within := pos - part * part_size
		var plen := mini(part_size, total - part * part_size)
		var last := mini(within + chunk, plen) - 1
		_status("Yuklanmoqda (%s): %.1f / %.1f MB" % [what, pos / 1048576.0, total / 1048576.0])
		var err := _rq.request(String(urls[part]), ["User-Agent: ToshkentSimulator", "Range: bytes=%d-%d" % [within, last]])
		var r: Array = [HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray()]
		if err == OK:
			r = await _rq.request_completed
		var code := int(r[1])
		var body: PackedByteArray = r[3]
		var good := int(r[0]) == HTTPRequest.RESULT_SUCCESS and ((code == 206 and body.size() == last - within + 1) or (code == 200 and within == 0 and body.size() == plen))
		if not good:
			fails += 1
			if fails > 5:
				_status("Internet uzildi. Keyinroq \"Yangilash\" ni bosing: yuklash %.1f MB dan davom etadi." % (pos / 1048576.0))
				_failed_hard = true
				return false
			_status("Aloqa uzildi, qayta ulanmoqda (%d/5)..." % fails)
			await get_tree().create_timer(2.0 * fails).timeout
			continue
		fails = 0
		var f := FileAccess.open(out, FileAccess.READ_WRITE)
		if f == null:
			_failed_hard = true
			return false
		f.seek(pos)
		f.store_buffer(body)
		f.close()
		pos += body.size()
		_dl_done = pos
	_dl_total = 0
	return true

func _dl_clear(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	var st := OS.get_user_data_dir() + DL_STATE
	if FileAccess.file_exists(st):
		DirAccess.remove_absolute(st)

## Ishlab turgan exe (sinovda --updself=yo'l bilan almashtiriladi).
func _self_exe() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--updself="):
			return a.trim_prefix("--updself=")
	return OS.get_executable_path()

## exe ni bo'laklarga ajratadi (tools/update_patch.py segments() bilan bir xil):
## dvijok qismi, har bir PCK fayli ma'lumoti va ular orasidagi bo'shliqlar. [[offset, length], ...]
static func _segments(path: String) -> Array:
	var out: Array = []
	for sg in _raw_segments(path):
		var o: int = sg[0]
		var n: int = sg[1]
		while n > PIECE:   # katta bo'lak 1 MB lik qismlarga (update_patch.py _split bilan bir xil)
			out.append([o, PIECE])
			o += PIECE
			n -= PIECE
		out.append([o, n])
	return out

const PIECE := 1024 * 1024

static func _raw_segments(path: String) -> Array:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return []
	var n := f.get_length()
	var whole := [[0, n]]
	f.seek(n - 12)
	var size := f.get_64()
	if f.get_buffer(4).get_string_from_ascii() != "GDPC" or size <= 0 or size > n:
		return whole
	var start := n - 12 - size
	f.seek(start)
	if f.get_buffer(4).get_string_from_ascii() != "GDPC":
		return whole
	f.seek(start + 20)
	var flags := f.get_32()
	var base := f.get_64()
	var dir_ofs := f.get_64()
	if flags & 1 or not flags & 2:
		return whole
	f.seek(start + dir_ofs)
	var count := f.get_32()
	var regs: Array = []
	for i in count:
		var ln := f.get_32()
		f.seek(f.get_position() + ln)
		var ofs := f.get_64()
		var sz := f.get_64()
		f.seek(f.get_position() + 20)
		if sz > 0:
			regs.append([start + base + ofs, sz])
	regs.sort_custom(func(a, b): return a[0] < b[0])
	var out: Array = []
	var pos := 0
	for r in regs:
		if r[0] < pos:
			return whole
		if r[0] > pos:
			out.append([pos, r[0] - pos])
		out.append(r)
		pos = r[0] + r[1]
	if pos < n:
		out.append([pos, n - pos])
	return out

## O'z exe bo'laklari: xesh (sha256 ning 32 belgisi) -> offset.
func _local_index(path: String) -> Dictionary:
	var idx := {}
	var segs := _segments(path)
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return idx
	var tot := maxi(f.get_length(), 1)
	var done := 0
	for sg in segs:
		f.seek(sg[0])
		var hc := HashingContext.new()
		hc.start(HashingContext.HASH_SHA256)
		var left: int = sg[1]
		while left > 0:
			var b := f.get_buffer(mini(left, 4 << 20))
			if b.is_empty():
				break
			hc.update(b)
			left -= b.size()
			done += b.size()
			if done % (32 << 20) < b.size():
				_step = float(done) / float(tot)
				await get_tree().process_frame
		idx[hc.finish().hex_encode().substr(0, 32)] = sg[0]
	return idx

func progress() -> float:
	if _dl_total > 0:
		return float(_dl_done) / float(_dl_total)
	return _step

## Yangi exe tekshiriladi va ishlab turganining o'rniga qo'yiladi.
func _finish(new_exe: String) -> void:
	if _sha != "" and FileAccess.get_sha256(new_exe).to_lower() != _sha:
		DirAccess.remove_absolute(new_exe)
		_status("Yuklangan fayl tekshiruvdan o'tmadi (xesh mos emas). Qayta urinib ko'ring.")
		return
	if _test:
		print("UPDTEST tayyor: ", new_exe, " sha ok")
		_status("Sinov: yangi exe tayyor")
		return
	# Almashtirish o'yin ichida, bat faylsiz: Windows ishlab turgan exe ni qayta nomlashga ruxsat beradi.
	# 1) yangi exe o'yin papkasiga vaqtinchalik nom bilan ko'chiriladi, 2) ishlab turgan exe .old ga
	# qayta nomlanadi, 3) yangisi asl nomni oladi, 4) yangi versiya ishga tushadi. .old keyingi safar o'chiriladi.
	var exe := OS.get_executable_path()
	var dir := exe.get_base_dir()
	var staged := dir + "/" + exe.get_file().get_basename() + ".new.exe"
	var old := dir + "/" + exe.get_file().get_basename() + ".old.exe"
	if FileAccess.file_exists(staged):
		DirAccess.remove_absolute(staged)
	if DirAccess.copy_absolute(new_exe, staged) != OK:
		_status("Yangilanishni o'yin papkasiga yozib bo'lmadi. O'yinni boshqa papkaga o'rnating yoki administrator sifatida oching.")
		return
	if FileAccess.file_exists(old):
		DirAccess.remove_absolute(old)
	if DirAccess.rename_absolute(exe, old) != OK:
		DirAccess.remove_absolute(staged)
		_status("Ishlab turgan faylni almashtirib bo'lmadi. Qayta urinib ko'ring.")
		return
	if DirAccess.rename_absolute(staged, exe) != OK:
		DirAccess.rename_absolute(old, exe)   # orqaga qaytaramiz
		_status("Yangi faylni joyiga qo'yib bo'lmadi. Qayta urinib ko'ring.")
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
