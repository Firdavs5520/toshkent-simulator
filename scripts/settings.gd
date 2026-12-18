extends Node
const Glass = preload("res://scripts/glass.gd")
## Sozlamalar: grafika, FPS, ovoz, boshqaruv, til. user://settings.cfg ga saqlanadi.

const Lang = preload("res://scripts/lang.gd")
const PATH := "user://settings.cfg"

const ACTIONS := [
	["gas", "Gaz", KEY_W], ["brake", "Tormoz / orqaga", KEY_S], ["left", "Chapga", KEY_A], ["right", "O'ngga", KEY_D],
	["handbrake", "Qo'l tormozi / sakrash", KEY_SPACE], ["run", "Yugurish", KEY_SHIFT], ["enter_car", "Mashinaga o'tirish / tushish", KEY_F],
	["interact", "Harakat (do'kon, zapravka)", KEY_E], ["camera", "Kamera (salon)", KEY_V], ["map", "Katta xarita", KEY_M],
	["phone", "Telefon", KEY_TAB], ["radio", "Radio stansiyasi", KEY_Q], ["horn", "Signal", KEY_H], ["reset", "Mashinani yo'lga qaytarish", KEY_R],
	["photo", "Fotorejim", KEY_P], ["menu", "Menyu / pauza", KEY_ESCAPE],
	["punch", "Musht (piyoda)", KEY_G], ["block", "Himoyalanish (piyoda)", KEY_B],
	["cruise", "Kruiz-kontrol", KEY_C], ["limiter", "Tezlik cheklovchi", KEY_L], ["hazard", "Avariya chirog'i", KEY_K], ["gear_up", "Uzatma yuqori (mexanika)", KEY_X], ["gear_down", "Uzatma past (mexanika)", KEY_Z],
]

var data := {
	"quality": 2,          # 0 past, 1 o'rta, 2 yuqori, 3 ultra
	"gl_fallback": false,
	"fov": 60.0,           # piyoda/uchish kamerasi vertikal FOV (68-70 da chekkadagi ustunlar qiyshiq ko'rinardi)  # Vulkan yuklanmay yopilgan kompyuter: o'yin OpenGL bilan qayta ishga tushadi
	"fps_limit": 0,        # 0 = cheksiz
	"vsync": true,
	"fullscreen": true,
	"render_scale": 1.0,
	"view_distance": 700.0,
	"traffic": 1.0,
	"volume": 0.8,
	"music": 0.6,
	"mouse": 0.25,
	"invert_y": false,
	"sfx": 0.8,
	"difficulty": 1,       # 0 oson, 1 oddiy, 2 qiyin
	"ui_scale": 1.0,
	"hud_map": true,
	"hud_speedo": true,
	"ui_mob": true,         # mobil-birinchi bosh menyu va HUD (12-18); false = eski "Tungi shahar"
	"touch_ui": 0,          # sensorli boshqaruv: 0 avto (telefonda yoqiq), 1 doim, 2 o'chiq
	"hud_look": "neo",      # "neo" Tungi shahar (UI prototipi) yoki "lavha" Ko'k lavha
	"hud_gauge": 0,         # 0 to'liq asboblar, 1 faqat tezlik
	"hud_alpha": 8.0,       # Ko'k lavha shaffofligi, % (0-20)
	"hud_signal": true,
	"map_rotate": true,
	"route_line": true,     # yo'lda yorug' GPS chizig'i
	"hud_style": "shisha",
	"hud_help": true,
	"hud_fade": true,
	"safe_area": 0.0,     # ekran chetidan HUD masofasi (px)
	"colorblind": false,
	"high_contrast": false,  # yuqori kontrast (58-maslahat): shisha to'qroq, matn yorqinroq
	"crash_reports": true,
	"crash_asked": false,  # xato hisobotlari uchun rozilik so'raldimi
	"detect_ver": "",      # avto-sozlash qaysi versiyada qilingan (yangi versiyada qayta tekshiriladi)
	"show_fps": false,
	"lang": "uz",
	"keys": {},
	"assist_preset": 0,    # haydash yordamchilari: 0 Yengil, 1 O'rtacha, 2 Haqiqiy, 3 o'zi tanlagan
	"assists": {},
	"gearbox": 0,          # 0 avtomat, 1 mexanika
	"tips_done": {},
}
var main  # o'yin skripti (grafika sozlamalarini qo'llash uchun)

func _ready() -> void:
	load_cfg()
	if OS.get_environment("UI_MOB_OFF") == "1":   # sinov suratlari: eski UI (oldin/keyin)
		data["ui_mob"] = false
	_setup_actions()

func _setup_actions() -> void:
	for a in ACTIONS:
		var act: String = a[0]
		if not InputMap.has_action(act):
			InputMap.add_action(act, 0.2)
		var key: int = int(data["keys"].get(act, a[2]))
		_set_key(act, key)
	# geympad
	_joy_axis("gas", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_joy_axis("brake", JOY_AXIS_TRIGGER_LEFT, 1.0)
	_joy_axis("left", JOY_AXIS_LEFT_X, -1.0)
	_joy_axis("right", JOY_AXIS_LEFT_X, 1.0)
	_joy_btn("handbrake", JOY_BUTTON_A)
	_joy_btn("enter_car", JOY_BUTTON_Y)
	_joy_btn("interact", JOY_BUTTON_X)
	_joy_btn("camera", JOY_BUTTON_RIGHT_SHOULDER)
	_joy_btn("map", JOY_BUTTON_BACK)
	_joy_btn("menu", JOY_BUTTON_START)
	_joy_btn("phone", JOY_BUTTON_DPAD_UP)
	_joy_btn("radio", JOY_BUTTON_DPAD_RIGHT)
	_joy_btn("run", JOY_BUTTON_LEFT_STICK)       # chap tayoqchani bosish: yugurish
	_joy_btn("punch", JOY_BUTTON_B)
	_joy_btn("block", JOY_BUTTON_LEFT_SHOULDER)
	_joy_btn("horn", JOY_BUTTON_RIGHT_STICK)
	_joy_btn("reset", JOY_BUTTON_DPAD_DOWN)
	# musht: chap tugma, himoya: o'ng tugma
	for pair in [["punch", MOUSE_BUTTON_LEFT], ["block", MOUSE_BUTTON_RIGHT]]:
		var mb := InputEventMouseButton.new()
		mb.button_index = pair[1]
		InputMap.action_add_event(pair[0], mb)
	# qo'shimcha: strelkalar ham ishlaydi
	for pair in [["gas", KEY_UP], ["brake", KEY_DOWN], ["left", KEY_LEFT], ["right", KEY_RIGHT]]:
		var ev := InputEventKey.new()
		ev.physical_keycode = pair[1]
		InputMap.action_add_event(pair[0], ev)

func _set_key(act: String, key: int) -> void:
	for ev in InputMap.action_get_events(act):
		if ev is InputEventKey:
			InputMap.action_erase_event(act, ev)
	var e := InputEventKey.new()
	e.physical_keycode = key
	InputMap.action_add_event(act, e)

func rebind(act: String, key: int) -> void:
	data["keys"][act] = key
	_set_key(act, key)
	if act in ["gas", "brake", "left", "right"]:
		var arrows := {"gas": KEY_UP, "brake": KEY_DOWN, "left": KEY_LEFT, "right": KEY_RIGHT}
		var ev := InputEventKey.new()
		ev.physical_keycode = arrows[act]
		InputMap.action_add_event(act, ev)
	save_cfg()

func key_name(act: String) -> String:
	for ev in InputMap.action_get_events(act):
		if ev is InputEventKey:
			return OS.get_keycode_string((ev as InputEventKey).physical_keycode)
	return "-"

func _joy_axis(action: String, axis: int, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action, ev)

func _joy_btn(action: String, button: int) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)

func load_cfg() -> void:
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		for k in data.keys():
			data[k] = cf.get_value("s", k, data[k])
	else:
		_auto_detect()
	# yangilangan o'yinchilar uchun ham videokartaga mos sozlama (eski xavfsiz rejim "past"da qolib ketmasin)
	if String(data.get("detect_ver", "")) != DETECT_VER:
		_auto_detect()
	Lang.lang = data["lang"]

const DETECT_VER := "0.9.4"   # o'zgartirilsa hamma o'yinchida sozlama qayta aniqlanadi

## Birinchi ishga tushishda: ichki (integratsiyalashgan) videokarta bo'lsa yengil sozlamalar.
func _auto_detect() -> void:
	var gpu := RenderingServer.get_video_adapter_name().to_lower()
	var weak := false
	# o'rta toifadagi va noutbuk kartalari: "o'rta" sifat bilan boshlaymiz
	var mid := "laptop" in gpu or "mobile" in gpu
	for w in ["3050", "2050", "1650", "1660", "1050", "1060", "rx 5500", "rx 6500", "rx 6400", "arc a3"]:
		if w in gpu:
			mid = true
	if mid:
		data["quality"] = 1
		data["view_distance"] = 550.0
	for w in ["llvmpipe", "swiftshader", "software", "microsoft basic", "intel", "uhd", "iris", "radeon(tm) graphics", "radeon graphics", "vega", "mx1", "mx2", "mx3"]:
		if w in gpu:
			weak = true
	if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
		weak = true
	if weak:
		data["quality"] = 0
		data["render_scale"] = 0.75
		data["view_distance"] = 450.0
		data["traffic"] = 0.6
	if not mid and not weak:
		data["quality"] = maxi(int(data["quality"]), 2)
		data["render_scale"] = maxf(float(data["render_scale"]), 1.0)
		data["view_distance"] = maxf(float(data["view_distance"]), 700.0)
		data["traffic"] = maxf(float(data["traffic"]), 1.0)
	elif mid:
		data["render_scale"] = maxf(float(data["render_scale"]), 1.0)
		data["traffic"] = maxf(float(data["traffic"]), 1.0)
	if low_ram():
		# 8 GB va kam operativ xotira: kamroq transport/odam, qisqaroq ko'rish masofasi (diskka "swap" qilib qotmasin)
		data["traffic"] = minf(float(data["traffic"]), 0.7)
		data["view_distance"] = minf(float(data["view_distance"]), 450.0)
		data["quality"] = mini(int(data["quality"]), 1)
	if OS.has_feature("mobile"):
		_mobile_preset()
	data["detect_ver"] = DETECT_VER
	print("GPU: ", gpu, " kuchsiz=", weak, " orta=", mid)
	save_cfg()

## Telefon/planshet: Mobile renderer, batareyani tejaydigan boshlang'ich sozlama.
## 4 GB gacha: past sifat, 30 FPS; undan ko'p: o'rta, 60 FPS. O'yinchi keyin sozlamada o'zgartira oladi.
func _mobile_preset(gb := -1.0) -> void:
	if gb < 0.0:
		gb = float(OS.get_memory_info().get("physical", 0)) / 1073741824.0
	var small := gb > 0.0 and gb <= 4.5
	data["quality"] = 0 if small else 1
	data["render_scale"] = 0.7 if small else 0.85
	data["view_distance"] = 350.0 if small else 450.0
	data["traffic"] = 0.4 if small else 0.6
	data["fps_limit"] = 30 if small else 60
	data["vsync"] = true
	data["fullscreen"] = true

## Kompyuterda 8 GB yoki kamroq operativ xotira bormi.
static func low_ram() -> bool:
	var phys := float(OS.get_memory_info().get("physical", 0))
	return "--lowram" in OS.get_cmdline_user_args() or (phys > 0.0 and phys <= 8.6 * 1073741824.0)

const BOOT_LOCK := "user://boot.lock"
var safe_mode := false   # oldingi ishga tushish oxiriga yetmagan bo'lsa
var failed_boots := 0     # ketma-ket nechta ishga tushish oxiriga yetmagan

## Ishga tushish boshlanishi: oldingi safar yuklash tugamagan bo'lsa (qotgan/yopilgan),
## bu safar xavfsiz (past) grafikada boshlaymiz.
func boot_begin() -> void:
	if FileAccess.file_exists(BOOT_LOCK):
		var lf := FileAccess.open(BOOT_LOCK, FileAccess.READ)
		var txt := lf.get_as_text() if lf else ""
		if lf:
			lf.close()
		# fayl ichida "n|vaqt": eski versiyalar faqat vaqt yozgan (= 1 marta)
		failed_boots = (int(txt.get_slice("|", 0)) if txt.contains("|") else 0) + 1
		safe_mode = true
		_user_vals = {}
		for k in ["quality", "render_scale", "view_distance", "traffic"]:
			_user_vals[k] = data[k]
		data["quality"] = 0
		data["render_scale"] = minf(float(data["render_scale"]), 0.75)
		data["view_distance"] = minf(float(data["view_distance"]), 450.0)
		data["traffic"] = minf(float(data["traffic"]), 0.6)
		print("BOOT: oldingi yuklash tugamagan, xavfsiz grafika yoqildi")
	_shot_max_apply()
	_mobile_sim_apply()
	var f := FileAccess.open(BOOT_LOCK, FileAccess.WRITE)
	if f:
		f.store_string("%d|%s" % [failed_boots, Time.get_datetime_string_from_system()])
		f.close()

## Ba'zi ichki kartalarda (12-18: AMD Radeon iGPU) Vulkan shader keshini yuklashda o'yin xabarsiz yopiladi.
## Ichki kartada 1 marta yoki istalgan kartada 2 marta yuklash tugamasa, keyingi safar o'yin OpenGL
## (gl_compatibility) bilan o'zini qayta ishga tushiradi va buni eslab qoladi. true = chaqiruvchi chiqishi kerak.
func gl_fallback_relaunch() -> bool:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility" or OS.has_feature("editor") or _headless():
		return false
	if "--no-gl-fallback" in OS.get_cmdline_user_args():
		return false
	var integrated := RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU
	if failed_boots >= 2 or (failed_boots >= 1 and integrated):
		data["gl_fallback"] = true
		save_cfg()
	if not bool(data.get("gl_fallback", false)):
		return false
	var args := PackedStringArray(["--rendering-method", "gl_compatibility", "--rendering-driver", "opengl3"])
	args.append_array(OS.get_cmdline_args())
	var ua := OS.get_cmdline_user_args()
	if not ua.is_empty():
		args.append("--")
		args.append_array(ua)
	# shortcut: qulf o'chiriladi, shunda OpenGL nusxasi xavfsiz (past) rejimga tushmaydi; OpenGL ham yiqilsa hisob yo'qoladi
	boot_end()
	print("BOOT: Vulkan bu kompyuterda yuklanmadi, OpenGL bilan qayta ishga tushirilmoqda")
	return OS.create_process(OS.get_executable_path(), args) > 0

func boot_end() -> void:
	if FileAccess.file_exists(BOOT_LOCK):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(BOOT_LOCK))

var shot_max := false
var mobile_sim := false

## Skrinshot/tur ishga tushishida grafika doim eng yuqori (Firdavs, 2026-12-18): ultra, to'liq
## o'lcham, eng uzoq ko'rish masofasi; xavfsiz rejimni ham bosib o'tadi. Faylga yozilmaydi.
## "--lowgfx" bilan o'chiriladi.
func _shot_max_apply() -> void:
	if not is_shot_run(OS.get_cmdline_user_args()):
		return
	shot_max = true
	for k in ["quality", "render_scale", "view_distance"]:
		if not _user_vals.has(k):
			_user_vals[k] = data[k]
	data["quality"] = 3
	data["render_scale"] = 1.0
	data["view_distance"] = 1000.0
	print("SHOTS: grafika eng yuqori (ultra)")

## Bulutda telefonni o'lchash: "--mobilesim" (6 GB telefon) yoki "--mobilesim=4" (4 GB). Faylga yozilmaydi.
func _mobile_sim_apply() -> void:
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--mobilesim"):
			mobile_sim = true
			for k in ["quality", "render_scale", "view_distance", "traffic", "fps_limit"]:
				if not _user_vals.has(k):
					_user_vals[k] = data[k]
			_mobile_preset(float(String(a).get_slice("=", 1)) if "=" in a else 6.0)
			print("MOBILESIM: ", data["quality"], " scale=", data["render_scale"], " view=", data["view_distance"])
			return

## Argumentlarda skrinshot, tur yoki kadr olish bormi ("--maxgfx" majburlaydi).
static func is_shot_run(args: PackedStringArray) -> bool:
	if "--lowgfx" in args:
		return false
	for a in args:
		var t := String(a).to_lower()
		if t == "--maxgfx" or (t.begins_with("--") and ("shot" in t or "tour" in t or "frames" in t)):
			return true
	return false

## Xavfsiz rejimda faylga o'yinchining asl qiymatlari yoziladi: past grafika faqat shu safar uchun.
var _user_vals := {}

func save_cfg() -> void:
	var cf := ConfigFile.new()
	for k in data.keys():
		cf.set_value("s", k, _user_vals[k] if (safe_mode or shot_max or mobile_sim) and _user_vals.has(k) else data[k])
	cf.save(PATH)

func set_value(k: String, v) -> void:
	data[k] = v
	_user_vals.erase(k)   # o'yinchi o'zi o'zgartirdi: shu qiymat saqlanadi
	if k == "lang":
		Lang.lang = v
	save_cfg()
	apply()

## Hamma sozlamani o'yinga qo'llaydi.
func apply() -> void:
	Glass.high_contrast = bool(data.get("high_contrast", false))
	Engine.set_meta("ui_hc", Glass.high_contrast)
	Glass.setup_cursor()
	# yuklash tugamaguncha 30 kadr chegarasi saqlanadi
	Engine.max_fps = 30 if (main and not main.booted) else int(data["fps_limit"])
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if data["vsync"] else DisplayServer.VSYNC_DISABLED)
	var fs: bool = data["fullscreen"]
	var cur := DisplayServer.window_get_mode()
	if fs and cur != DisplayServer.WINDOW_MODE_FULLSCREEN and not _headless():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not fs and cur == DisplayServer.WINDOW_MODE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var vp := get_viewport()
	var rs: float = data["render_scale"]
	vp.scaling_3d_scale = rs
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if rs >= 0.99 else Viewport.SCALING_3D_MODE_FSR
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.0001, float(data["volume"]))))
	var q: int = data["quality"]
	_apply_aa(vp, q)
	RenderingServer.directional_shadow_atlas_set_size([2048, 2048, 4096, 8192][q], true)
	if not _headless():
		get_tree().root.content_scale_factor = float(data["ui_scale"])
	if main and main.get("hud") != null:
		main.hud.apply_safe(float(data.get("safe_area", 0.0)))
	if main and main.has_method("apply_quality"):
		main.apply_quality(q, float(data["view_distance"]))

## Anti-aliasing har bir rejimda eng yuqori va avtomatik (Firdavs, 2026-12-13): TAA + MSAA
## (ultra 8x, qolganlari 4x), anizotropik filtr 16x. FPS kam bo'lsa AA emas, boshqa narsalar pasayadi.
func _apply_aa(vp: Viewport, q: int) -> void:
	vp.use_taa = true
	vp.msaa_3d = Viewport.MSAA_8X if q >= 3 else Viewport.MSAA_4X
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.anisotropic_filtering_level = Viewport.ANISOTROPY_16X
	vp.use_debanding = true
	if "--cloudshot" in OS.get_cmdline_user_args():
		# bulutdagi dasturiy render (llvmpipe) uchun: MSAA tizim xotirasini to'ldirib jarayonni o'ldiradi
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.use_taa = false
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA

func _headless() -> bool:
	return DisplayServer.get_name() == "headless"
