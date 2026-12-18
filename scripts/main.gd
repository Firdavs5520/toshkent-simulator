extends Node3D
const PedLife = preload("res://scripts/ped_life.gd")
const Uniforms = preload("res://scripts/uniforms.gd")
const SpikeLog = preload("res://scripts/spike_log.gd")
const SkyTash = preload("res://scripts/sky_tash.gd")
const Hero = preload("res://scripts/hero.gd")
## Toshkent Simulator: asosiy skript.
## Hamma tizimlarni birlashtiradi: shahar, transport, piyodalar, militsiya, ishlar,
## ob-havo, radio, telefon, menyular, saqlash va avto-yangilanish.

const City = preload("res://scripts/city.gd")
const OsmCity = preload("res://scripts/osm_city.gd")   # haqiqiy Toshkent (OpenStreetMap)
const Nav = preload("res://scripts/nav.gd")
const Traffic = preload("res://scripts/traffic.gd")
const Peds = preload("res://scripts/pedestrians.gd")
const OsmTraffic = preload("res://scripts/osm_traffic.gd")
const DrivingAssist = preload("res://scripts/driving_assist.gd")
const Radars = preload("res://scripts/radars.gd")
const CarDamage = preload("res://scripts/car_damage.gd")
const DriveHud = preload("res://scripts/drive_hud.gd")
const OsmPeds = preload("res://scripts/osm_peds.gd")
const Police = preload("res://scripts/police.gd")
const Weather = preload("res://scripts/weather.gd")
const Interiors = preload("res://scripts/interiors.gd")
const Radio = preload("res://scripts/radio.gd")
const Sound = preload("res://scripts/sound.gd")
const Jobs = preload("res://scripts/jobs.gd")
const GameState = preload("res://scripts/game_state.gd")
const Settings = preload("res://scripts/settings.gd")
const Updater = preload("res://scripts/updater.gd")
const Glass = preload("res://scripts/glass.gd")
const MobUI = preload("res://scripts/mob_ui.gd")
const TouchPad = preload("res://scripts/touch_pad.gd")
const Hud = preload("res://scripts/hud.gd")
const Menus = preload("res://scripts/menus.gd")
const PlayerCar = preload("res://scripts/player_car.gd")
const OnFoot = preload("res://scripts/on_foot.gd")
const Life = preload("res://scripts/life.gd")
const Economy = preload("res://scripts/economy.gd")
const WorldLife = preload("res://scripts/world_life.gd")
const StreetScenes = preload("res://scripts/street_scenes.gd")
const Story = preload("res://scripts/story.gd")
const PhoneOS = preload("res://scripts/phone_os.gd")
const Activities = preload("res://scripts/activities.gd")
const Lifestyle = preload("res://scripts/lifestyle.gd")
const Transport = preload("res://scripts/transport.gd")
const Places = preload("res://scripts/places.gd")
const Crime = preload("res://scripts/crime.gd")
const Safety = preload("res://scripts/safety.gd")
const Cinema = preload("res://scripts/cinema.gd")
const CarSeq = preload("res://scripts/car_seq.gd")
const Humanoid = preload("res://scripts/humanoid.gd")
const CarFactory = preload("res://scripts/car_factory.gd")
const Decor = preload("res://scripts/decor.gd")
const Bazaar = preload("res://scripts/chorsu_bazaar.gd")
var decor
var bazaar
const UI = preload("res://scripts/ui_kit.gd")
const RouteLine = preload("res://scripts/route_line.gd")
const BusTablo = preload("res://scripts/bus_tablo.gd")
const FuelStation = preload("res://scripts/fuel_station.gd")
const CrashScene = preload("res://scripts/crash_scene.gd")
const ImpoundLot = preload("res://scripts/impound_lot.gd")
const Radial = preload("res://scripts/radial.gd")
const Lang = preload("res://scripts/lang.gd")

var city
var nav
var pending_hero: Dictionary = {}   # Ko'zgu sozlamasidan, yangi o'yin boshlanishida state.hero ga
## "Faqat xarita" rejimi (Firdavs, 2026-12-16): Start bosilsa faqat tayyor xarita qatlamlari ko'rinadi
## (osm_city.layers), o'yin tizimlari o'chiq (kod va ma'lumot joyida), erkin uchish/yurish kamerasi.
## Xarita threadi yangi qatlamni tugatganda MAP_LAYERS oshiriladi. Sinov rejimlarida (--autotest...) o'chiq.
const MAP_LAYERS := 9
var map_only := false
var mapcam
var real_map := false      # true: shahar OpenStreetMap dan (osm_city.gd), nav = city.graph
var traffic
var assist        # haydash yordamchilari (driving_assist.gd)
var radars        # radar kameralar (radars.gd)
var drive_hud     # haydash HUD qo'shimchalari
var peds
var police
var weather
var radio
var snd
var jobs
var state
var settings
var updater
var hud
var menus
var car
var foot
var life
var econ
var world
var story
var phone
var acts
var style
var transport
var places
var interiors   # kiriladigan binolar (ichki xonalar)
var radial      # Tab ushlab turilganda tezkor g'ildirak
var _tab_down := false
var _tab_t := 0.0
var route_line  # yo'lda yorug' GPS chizig'i (45)
var fuel_st     # yoqilg'i quyish shoxobchalari (1084, 1085)
var impound     # jarima maydonchasi: qorovul, ruxsatnoma, saqlash puli (1091)
var crash       # avariya sahnasi: YPX, sxema, sug'urta, evakuator (1089, 1090)
var tablo       # avtobus bekatlari: kelish tablosi va jadval (64)
var street      # ko'cha manzaralari (supuruvchi, o'quvchilar, kursidagilar, kuryerlar)
var crime
var safety
var cinema
var seq
var cam: Camera3D
var sun: DirectionalLight3D
var gfx_q := 1   # grafika sifati 0..3 (apply_quality)
var bounce: DirectionalLight3D   # SDFGI yo'q PC larda yerdan qaytgan iliq yorug'lik (_bounce_update)
var env: Environment
var sky_mat: SkyTash
var marker: Node3D
var marker_mat: StandardMaterial3D
var marker_label: Label3D
var marker_icon: Sprite3D
var ui_root: Control

var running := false
var booted := false
var mode := "car"          # "car" yoki "foot"
var cam_mode := 0          # 0 yaqin, 1 uzoq, 2 salon
var cam_yaw := 0.0
var cam_pitch := -0.25
var route := PackedVector2Array()
var target = null          # Vector2 yoki null (xaritada ko'rsatiladigan manzil)
var transit_guide = null   # Vector2 yoki null: GPS avval shu bekat/metroga olib boradi (transport.gd yo'l rejasi)
var target_color := Color(0.2, 0.9, 0.4)
var target_name := ""
var job_target = null
var waypoint = null
var view_distance := 700.0
## Kamera uzoq chegarasi: Nest One (266 m) kabi baland mashhur binolar SHX ning narigi chetidan ham ko'rinsin.
## Shahar plitkalari baribir view_distance bo'yicha yuklanadi; bu faqat uzoqdagi baland narsalarni kesmaydi.
## 3500 da uzoqdagi plitkalar ham chizilib draw call 785 -> ~1750 bo'ldi (kartatur o'lchovi 12-17), shuning uchun
## hozircha o'chiq (0 = eski view_distance + 300). Baland binolar uchun alohida "skyline" qatlami kerak.
const SKYLINE_FAR := 0.0
var max_lights := 24
var in_prison := 0.0
var melee    # melee.gd: qo'l jangi, jarohat (25)
var prison   # prison.gd: o'ynaladigan qamoqxona (22)
var _reset_cd := 0.0   # R (mashinani qaytarish) kutish vaqti
var temp_vehicle := false
var temp_fuel := 40.0
var nt := 0.0

var _route_t := 0.0
var _env_t := 0.0
var _save_t := 60.0
var _viol_t := 0.0
var _in_cross := false
var _menu_t := 0.0
var _poi_near := ""

const POI_ACTIONS := {
	"dxm": "Pasport va hujjatlar", "sim": "SIM karta", "school": "Avtomaktab", "tuning": "Tuning va ta'mir",
	"fuel": "Yoqilg'i quyish", "gas": "Metan quyish", "hospital": "Kasalxona", "police": "Militsiya bo'limi",
	"home": "Uy va garaj", "post": "Pochta", "dealer": "Avtosalon", "choyxona": "Choyxona: osh va choy", "somsa": "Somsa sotib olish", "moyka": "Avtomoyka",
	"osh": "Osh markazi", "kabob": "Kabobxona", "fastfud": "Fast-fud", "kino": "Kinoteatr",
	"sport": "Sport zal", "sartarosh": "Sartaroshxona", "kiyim": "Kiyim do'koni",
}

func _ready() -> void:
	var spk: Node = SpikeLog.new()
	spk.name = "SpikeLog"
	add_child(spk)
	var alod: Node = preload("res://scripts/anim_lod.gd").new()
	alod.name = "AnimLod"
	add_child(alod)
	settings = Settings.new()
	settings.main = self
	add_child(settings)
	Glass.neo = String(settings.data.get("hud_look", "neo")) == "neo"   # Tungi shahar uslubi (UI prototipi)
	Engine.set_meta("ui_neo", Glass.neo)
	var tu := int(settings.data.get("touch_ui", 0))   # mobil-birinchi: 0 avto, 1 doim, 2 o'chiq
	MobUI.forced = -1 if tu == 0 else (1 if tu == 1 else 0)
	state = GameState.new()
	_post_fx()
	cinema = Cinema.new()
	add_child(cinema)
	seq = CarSeq.new()
	seq.main = self
	add_child(seq)
	cinema.setup(self)
	ThemeDB.fallback_font = UI.body_font(700)   # Label3D lar ham yangi shriftda
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	ui_root = Control.new()
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.theme = UI.theme()
	layer.add_child(ui_root)
	menus = Menus.new()
	menus.main = self
	ui_root.add_child(menus)
	menus.setup()
	_boot()

## Yuklash: har bosqichdan keyin bir kadr kutamiz, shunda yuklanish ekrani yangilanadi.
func _boot() -> void:
	# Yuklash paytida kadrlar 30 bilan cheklanadi: GPU va protsessor 100% band bo'lib,
	# butun kompyuter qotib qolmasin (shaderlar shu paytda kompilyatsiya qilinadi).
	Engine.max_fps = 30
	# yuklanish ekrani ortida 3D shahar chizilmasin: har yuklash kadri GPU da qurilayotgan shaharni
	# chizib, shader kompilyatsiya qilib vaqt yeyardi. Isitishda va yuklash tugaganda qayta yoqiladi.
	get_viewport().disable_3d = true
	settings.boot_begin()
	if settings.gl_fallback_relaunch():
		get_tree().quit()
		return
	Humanoid.low_mem = settings.low_ram()
	print("RAM: %.1f GB, kam xotira rejimi=%s" % [float(OS.get_memory_info().get("physical", 0)) / 1073741824.0, Humanoid.low_mem])
	menus.show_loading(0.02, Lang.t("Yuklanmoqda"))
	await _frames(2)
	_env()
	menus.show_loading(0.08, Lang.t("Shahar qurilmoqda"))
	await _frames(1)
	real_map = "--osm" in OS.get_cmdline_user_args() or (not "--oldcity" in OS.get_cmdline_user_args() and bool(settings.data.get("real_map", true)))
	# xavfsizlik: xarita fayli yo'q bo'lsa yoki oldingi ishga tushish oxiriga yetmagan bo'lsa — eski shahar
	# (o'yin baribir ochiladi va yangilanish orqali tuzatish kela oladi)
	if real_map and not FileAccess.file_exists("res://assets/city/tashkent.city"):
		push_warning("[osm] xarita fayli topilmadi, eski shahar ishlatiladi")
		real_map = false
	# xavfsiz rejim: haqiqiy xarita qoladi (faqat grafika pasayadi); eski shaharga faqat
	# ketma-ket 3 marta ochilmasa o'tamiz, keyingi muvaffaqiyatli ochilishda yana haqiqiy xarita
	if real_map and settings.safe_mode and int(settings.failed_boots) >= 3 and not "--osm" in OS.get_cmdline_user_args():
		real_map = false
	var bargs := OS.get_cmdline_user_args()
	map_only = "--maponly" in bargs or (bool(settings.data.get("map_only", true)) and not _has_test_arg(bargs))
	map_only = map_only and real_map
	city = OsmCity.new() if real_map else City.new()
	if map_only:
		city.layers = MAP_LAYERS
	for la in bargs:     # --layers=N: xarita sinovi (map_tour) faqat N gacha qatlamlarni quradi
		if String(la).begins_with("--layers="):
			city.layers = int(String(la).get_slice("=", 1))
	city.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(city)
	if real_map and city.has_method("reserve"):
		# qo'lda quriladigan joylar o'rnidagi OSM binolari olib tashlanadi (stadion, vokzal, bog', Chorsu bozori)
		for rc in RESERVED:
			city.reserve(Vector2(rc[0], rc[1]), rc[2])
	print("BOOT bosqich: boshlandi %.1f s" % (Time.get_ticks_msec() / 1000.0))
	await city.build()
	print("BOOT bosqich: shahar tayyor %.1f s" % (Time.get_ticks_msec() / 1000.0))
	_boot_us = Time.get_ticks_usec()
	menus.show_loading(0.45, Lang.t("Shahar qurilmoqda"))
	await _frames(1)
	if real_map:
		nav = city.graph
		_osm_fix_car_pos()
	else:
		nav = Nav.new()
		nav.build(City.GL)
	var floor_body := StaticBody3D.new()
	var floor_cs := CollisionShape3D.new()
	floor_cs.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(floor_cs)
	add_child(floor_body)
	car = PlayerCar.new()
	add_child(car)
	car.set_spec(0, {})
	car.reset_to(state.car_pos, state.car_heading)
	foot = OnFoot.new()
	if real_map:
		foot.bound = 60000.0
		car.bound = 60000.0
	add_child(foot)
	foot.visible = false
	foot.process_mode = Node.PROCESS_MODE_DISABLED
	cam = Camera3D.new()
	cam.fov = float(settings.data.get("fov", 60.0))
	cam.near = 0.1
	cam.far = maxf(1500.0, SKYLINE_FAR)
	add_child(cam)
	cam.current = true
	cam.add_child(preload("res://scripts/heat_haze.gd").new(self))   # yozgi issiq havo titrashi + uzoq chang
	cam.add_child(preload("res://scripts/sun_shafts.gd").new(self))   # quyosh nurlari (vauv 6)
	# kamera va _process da siljiydigan narsalar interpolyatsiyasiz
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_marker()
	menus.show_loading(0.55, "Transport va odamlar")
	await _frames(1)
	traffic = OsmTraffic.new() if real_map else Traffic.new()
	add_child(traffic)
	if map_only and not MAP_LIFE: _off(traffic)   # faqat xarita: o'chiq tizim sozlanmaydi
	else: traffic.setup(city, self, 0.3 if map_only else float(settings.data["traffic"]))
	await _frames(1)   # Windows "javob bermayapti" demasin
	# fasl almashsa world_life peds.reseason() chaqiradi: odamlar uzoqda qayta paydo bo'lganda kiyim almashtiradi
	Humanoid.season = WorldLife.season_of(int(state.day))
	peds = OsmPeds.new() if real_map else Peds.new()
	add_child(peds)
	if map_only and not MAP_LIFE: _off(peds)
	else: peds.setup(city, self, 28 if map_only else int(140 * float(settings.data["traffic"])))
	await _frames(1)   # Windows "javob bermayapti" demasin
	police = Police.new()
	add_child(police)
	if map_only: _off(police)
	else: police.setup(self)
	prison = preload("res://scripts/prison.gd").new()
	add_child(prison)
	if map_only: _off(prison)
	else: prison.setup(self)
	melee = preload("res://scripts/melee.gd").new()
	add_child(melee)
	if map_only: _off(melee)
	else: melee.setup(self)
	weather = Weather.new()
	weather.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(weather)
	weather.setup(self)
	snd = Sound.new()
	add_child(snd)
	snd.setup(self)
	radio = Radio.new()
	add_child(radio)
	radio.setup(self)
	jobs = Jobs.new()
	add_child(jobs)
	if map_only: _off(jobs)
	else: jobs.setup(self)
	life = Life.new()
	life.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(life)
	if map_only: _off(life)
	else: life.setup(self)
	econ = Economy.new()
	add_child(econ)
	econ.setup(self)
	world = WorldLife.new()
	world.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(world)
	world.setup(self)
	await _frames(1)   # Windows "javob bermayapti" demasin
	tablo = BusTablo.new()
	add_child(tablo)
	if map_only: _off(tablo)
	else: tablo.setup(self)
	fuel_st = FuelStation.new()
	fuel_st.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(fuel_st)
	if map_only: _off(fuel_st)
	else: fuel_st.setup(self)
	crash = CrashScene.new()
	add_child(crash)
	if map_only: _off(crash)
	else: crash.setup(self)
	impound = ImpoundLot.new()
	impound.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(impound)
	if map_only: _off(impound)
	else: impound.setup(self)
	route_line = RouteLine.new()
	route_line.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(route_line)
	if map_only: _off(route_line)
	else: route_line.setup(self)
	street = StreetScenes.new()
	street.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(street)
	if map_only: _off(street)
	else: street.setup(self)
	await _frames(1)   # Windows "javob bermayapti" demasin
	story = Story.new()
	story.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(story)
	story.setup(self)
	acts = Activities.new()
	acts.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(acts)
	if map_only: _off(acts)
	else: acts.setup(self)
	style = Lifestyle.new()
	add_child(style)
	if map_only: _off(style)
	else: style.setup(self)
	transport = Transport.new()
	transport.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(transport)
	if map_only: _off(transport)
	else: transport.setup(self)
	places = Places.new()
	places.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(places)
	if map_only: _off(places)
	else: places.setup(self)
	await _frames(1)   # Windows "javob bermayapti" demasin
	interiors = Interiors.new()
	add_child(interiors)
	if map_only: _off(interiors)
	else: interiors.setup(self)
	await _frames(1)   # Windows "javob bermayapti" demasin
	decor = Decor.new()
	add_child(decor)
	if map_only: _off(decor)
	else: decor.setup(city, self)
	await _frames(1)   # Windows "javob bermayapti" demasin
	bazaar = Bazaar.new()
	add_child(bazaar)
	if map_only: _off(bazaar)
	else: bazaar.setup(self)
	# "Uy va garaj" nuqtasi mahalla uyi ichiga tushmasin: o'sha uy, daraxt va mashinalar olinadi
	if real_map and city.poi_nodes.has("home"):
		var hp: Vector3 = city.poi_nodes["home"]
		clear_area(Vector2(hp.x, hp.z), 12.0)
	crime = Crime.new()
	crime.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(crime)
	if map_only: _off(crime)
	else: crime.setup(self)
	safety = Safety.new()
	add_child(safety)
	safety.setup(self)
	updater = Updater.new()
	add_child(updater)
	hud = Hud.new()
	ui_root.add_child(hud)
	ui_root.move_child(hud, 0)
	hud.setup(self, city)
	await _frames(1)   # Windows "javob bermayapti" demasin
	hud.visible = false
	radial = Radial.new()
	ui_root.add_child(radial)
	radial.setup(self)
	assist = DrivingAssist.new()
	add_child(assist)
	assist.setup(self)
	car.assist = assist
	radars = Radars.new()
	radars.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(radars)
	radars.setup(self)
	await _frames(1)   # Windows "javob bermayapti" demasin
	drive_hud = DriveHud.new()
	ui_root.add_child(drive_hud)
	ui_root.move_child(drive_hud, 1)
	drive_hud.setup(self)
	phone = PhoneOS.new()
	add_child(phone)
	phone.setup(self)
	settings.apply()
	if map_only:
		mapcam = preload("res://scripts/map_cam.gd").new()
		add_child(mapcam)
		mapcam.setup(self)
		_map_only_apply()
	menus.show_loading(0.65, Lang.t("Grafika tayyorlanmoqda"))
	print("BOOT bosqich: tizimlar tayyor %.1f s" % (Time.get_ticks_msec() / 1000.0))
	get_viewport().disable_3d = false
	if not map_only:   # faqat xarita: odam/mashina/yomg'ir isinishi kerak emas
		await _warmup()
	menus.show_loading(1.0, "Tayyor")
	await _frames(1)
	booted = true
	_boot_us = 0
	print("BOOT tayyor: %.1f s, eng uzun bo'lak %.0f ms" % [Time.get_ticks_msec() / 1000.0, boot_worst_ms])
	settings.boot_end()
	if settings.safe_mode:
		hud.toast(Lang.t("Oldingi safar o'yin oxirigacha ochilmadi: grafika pasaytirildi (Sozlamalarda o'zgartirsa bo'ladi)"), UI.GOLD)
	safety._fp_index()   # bino izlari indeksi yuklash paytida (o'yinda 100 ms qotmasin)
	if real_map and "footprint_obb" in city:
		Interiors.obb_index(city.footprint_obb)   # eshik va ko'cha manzaralari uchun bino to'ri
	Engine.max_fps = int(settings.data["fps_limit"])
	var args := OS.get_cmdline_user_args()
	if "--autotest" in args:
		_autotest()
	elif "--opentest" in args:
		await _open_test()
		get_tree().quit()
	elif "--intertest" in args:
		await _inter_test()
		get_tree().quit()
	elif "--npcgap" in args:
		await _npc_gap_test()
		get_tree().quit()
	elif _arg_val(args, "--openingskip") != "":
		var sk: Node = load("res://scripts/opening_skip_test.gd").new()
		add_child(sk)
		await sk.run(self, float(_arg_val(args, "--openingskip")))
	elif "--headlookshot" in args:
		var hs: Node = load("res://tools/qa/headlook_shot.gd").new()
		add_child(hs)
		await hs.run(self)
		get_tree().quit()
	elif "--lifeshots" in args:
		var ls: Node = load("res://tools/qa/life_shots.gd").new()
		add_child(ls)
		await ls.run(self)
		get_tree().quit()
	elif "--flyclip" in args:
		var fc: Node = load("res://tools/qa/flyclip_test.gd").new()
		add_child(fc)
		await fc.run(self)
		get_tree().quit()
	elif "--openingshots" in args:
		var os_n: Node = load("res://tools/qa/opening_shots.gd").new()
		add_child(os_n)
		await os_n.run(self)
	elif "--mapshots" in args:
		await _map_only_shots()
		get_tree().quit()
	elif "--maptest" in args:
		await _map_test()
		get_tree().quit()
	elif "--animshots" in args:
		await load("res://tools/anim/dxm_anim_shots.gd").run(self)
		get_tree().quit()
	elif "--mobshots" in args:
		await load("res://tools/qa/mob_shots.gd").run(self)
		get_tree().quit()
	elif "--bazaarshots" in args:
		await load("res://tools/qa/bazaar_shots.gd").run(self)
		get_tree().quit()
	elif "--flowshots" in args:
		await load("res://tools/qa/service_flow_shots.gd").run(self)
		get_tree().quit()
	elif "--intershots" in args:
		await _inter_shots()
	elif "--shots" in args:
		_shots()
	elif "--chilshots" in args:
		_chil_shots()
	elif "--lifeshots" in args:
		_life_shots()
	elif "--worldshots" in args:
		_world_shots()
	elif "--v6shots" in args:
		_v6_shots()
	elif "--v7shots" in args:
		_v7_shots()
	elif "--v8shots" in args:
		_v8_shots()
	elif "--v9shots" in args:
		_v9_shots()
	elif "--v10shots" in args:
		_v10_shots()
	elif "--v11shots" in args:
		_v11_shots()
	elif "--personshots" in args:
		_person_shots()
	elif "--crowdshots" in args:
		_crowd_shots()
	elif "--familyshots" in args:
		_family_shots()
	elif "--charshots" in args:
		_char_shots()
	elif "--lookshots" in args:
		_look_shots()
	elif "--menushots" in args:
		_menu_shots()
	elif "--introshots" in args:
		_intro_shots()
	elif "--phoneshots" in args:
		_phone_shots()
	elif "--carshots" in args:
		_car_shots()
	elif "--talkshots" in args:
		_talk_shots()
	elif "--kobrashots" in args:
		_kobra_shots()
	elif "--cabinshots" in args:
		_cabin_shots()
	elif "--seqshots" in args:
		_seq_shots()
	elif "--driveshots" in args:
		preload("res://scripts/drive_shots.gd").run(self)
	elif "--spiketest" in args:
		_spike_test()
	elif "--playtest" in args:
		_playtest()
	elif "--pedshots" in args:
		_ped_shots()
	elif "--vehshots" in args:
		_veh_shots()
	elif "--decorshots" in args:
		_decor_shots()
	elif "--nyshot" in args:
		_ny_shot()
	elif "--streetshots" in args:
		_street_shots()
	elif "--festshots" in args:
		_fest_shots()
	elif "--stopshots" in args:
		_stop_shots()
	elif "--crashtest" in args:
		_crash_test.call_deferred()
	elif "--impoundtest" in args:
		_impound_test.call_deferred()
	elif "--fuelshots" in args:
		_fuel_shots()
	elif "--bustest" in args:
		_bus_test()
	elif "--glass2shots" in args:
		_glass2_shots()
	elif "--glass3shots" in args:
		_glass3_shots()
	elif "--glass4shots" in args:
		_glass4_shots()
	elif "--glass5shots" in args:
		_glass5_shots()
	elif "--routeline" in args:
		_routeline_shots()
	elif "--batest" in args:
		_ba_shots()
	elif "--prisontest" in args:
		_prison_test()
	elif "--loadshots" in args:
		_load_shots()
	elif "--streetspawntest" in args:
		_street_spawn_test()
	elif "--heisttest" in args:
		_heist_test()
	elif "--tonguetest" in args:
		_tongue_test()
	elif "--shifttest" in args:
		_shift_test()
	elif "--sfxtest" in args:
		_sfx_test()
	elif "--gradetest" in args:
		_grade_test()
	elif "--radiotest" in args:
		_radio_test()
	elif "--hometest" in args:
		_home_test()
	elif "--fighttest" in args:
		_fight_test()
	elif "--chaseshots" in args:
		_chase_shots()
	elif "--policeshots" in args:
		_police_shots()
	elif "--uniformshot" in args:
		_uniform_shot()
	elif "--romolshot" in args:
		_romol_shot()
	elif "--lifetest" in args:
		_life_test()
	elif "--bumptest" in args:
		_bump_test()
	elif "--haggletest" in args:
		_haggle_test()
	elif "--metrotest" in args:
		_metro_test()
	elif "--chorsushots" in args:
		_bazaar_shots()
	elif "--placeshots" in args:
		_place_shots()
	elif "--sitshots" in args:
		_sit_shots()
	elif "--osmshots" in args:
		_osm_shots()
	elif "--perfshots" in args:
		_perf_shots()
	elif "--fpsbench" in args:
		var fb: Node = load("res://tools/qa/fps_bench.gd").new()
		add_child(fb)
		fb.run(self)
	elif "--kitshots" in args:
		var ks: Node = load("res://tools/bldkit/kit_shots.gd").new()
		add_child(ks)
		ks.run(self)
	elif "--roaddiff" in args:
		var rd: Node = load("res://tools/osm/road_diff.gd").new()
		add_child(rd)
		rd.run(self)
	elif "--taxitest" in args:
		var tx: Node = load("res://tools/transit/taxi_test.gd").new()
		add_child(tx)
		tx.run(self)
	elif "--transittest" in args:
		var tp: Node = load("res://tools/transit/transit_test.gd").new()
		add_child(tp)
		tp.run(self)
	elif "--defecthunt" in args:     # xarita kamchiliklari ovchisi (skill map-defect-hunter)
		var dh: Node = load("res://tools/qa/defect_hunt.gd").new()
		add_child(dh)
		dh.run(self)
	elif "--maptour" in args:
		var mt: Node = load("res://tools/osm/map_tour.gd").new()
		add_child(mt)
		mt.run(self)
	elif "--mockframes" in args:
		_mock_frames.call_deferred()
	elif "--cleanshots" in args:
		_clean_shots()
	elif "--uishots" in args:
		_ui_shots()
	elif "--obzor" in args:
		_obzor()
	elif "--mfull" in args:
		_mfull_shots()
	elif "--hudshots" in args:
		_hud_shots()
	else:
		menus.show_main()
		if updater.REPO != "":
			if not updater.changed.is_connected(menus._on_upd):
				updater.changed.connect(menus._on_upd)
			updater.check()

## Xizmat joylari: haqiqiy xaritada eng yaqin haqiqiy joylarga ko'chirilgan.
# ---------- eski (1 km li o'yinchoq shahar) koordinatalarini haqiqiy xaritaga o'tkazish ----------
var _anchors: Array = []
## Haqiqiy xaritada joylar uchun bo'shatiladigan doiralar [x, z, r] (REAL_PLACES va Chorsu bilan mos).
const RESERVED := [[1630.5, 740.6, 80.0], [-568.6, -2051.0, 150.0], [2792.8, -829.1, 70.0], [3796.2, 1702.3, 85.0]]
## eski joy -> haqiqiy (kenglik, uzunlik)
const REAL_PLACES := {"stadium": [Vector2(-350, 140), 41.3178, 69.2602], "station": [Vector2(-130, -395), 41.2925, 69.2865],
	"park": [Vector2(150, 150), 41.3036, 69.2463]}   # [[eski Vector2, yangi Vector2], ...]

## Eski shahardagi joy -> haqiqiy xaritadagi joy. Eng yaqin tayanch nuqta (mashhur joy, xizmat joyi,
## tuman) topiladi va undan bir xil siljish bilan qo'yiladi. Eski xaritada o'zgarishsiz qaytadi.
func real_xy(p: Vector2) -> Vector2:
	if not real_map:
		return p
	if _anchors.is_empty():
		_build_anchors()
	var best: Array = _anchors[0]
	var bd := INF
	for a in _anchors:
		var d: float = p.distance_squared_to(a[0])
		if d < bd:
			bd = d
			best = a
	return shx_fold((best[1] as Vector2) + (p - (best[0] as Vector2)))

## Faqat Shayxontohur rejimi: o'yin hududidan tashqaridagi nuqtani tuman ichiga barqaror joylaydi
## (har xil joylar har xil joyga tushadi), keyin eng yaqin ko'chaga.
func shx_fold(q: Vector2) -> Vector2:
	if city == null or not bool(city.get("shx_only")):
		return q
	var pr: Rect2 = city.play_rect
	if pr.has_area() and pr.grow(-40.0).has_point(q):
		return q
	var inner := pr.grow(-220.0)
	var f := inner.position + Vector2(fposmod(q.x * 0.618 + q.y * 0.21, inner.size.x), fposmod(q.y * 0.618 - q.x * 0.17, inner.size.y))
	var r: Dictionary = city.graph.nearest_road(f, 400.0, 1)
	return r.get("point", f)

func real_xy3(v: Vector3) -> Vector3:
	var q := real_xy(Vector2(v.x, v.z))
	return Vector3(q.x, v.y, q.y)

## Eng yaqin yo'l ustidagi nuqta (haqiqiy xaritada); eski xaritada o'zi.
func on_road(p: Vector2, min_rank := 1) -> Vector2:
	if not real_map:
		return p
	var r: Dictionary = city.graph.nearest_road(p, 400.0, min_rank)
	return r.get("point", p)

## Haqiqiy xaritada: o'yin markazi (spawn) atrofida tasodifiy yo'l nuqtasi; eski xaritada ±r kvadrat.
func random_city_point(r: float, rng: RandomNumberGenerator = null) -> Vector2:
	var x := (rng.randf_range(-r, r) if rng else randf_range(-r, r))
	var z := (rng.randf_range(-r, r) if rng else randf_range(-r, r))
	if not real_map:
		return Vector2(x, z)
	return on_road(city.spawn + Vector2(x, z) * 2.0)

## Haqiqiy xarita: spawn atrofida (r metr) tasodifiy ko'cha joyi. where: "sidewalk" (trotuar o'rtasi)
## yoki "lane" (chetki qatnov bo'lagi). Qaytaradi [Vector2 joy, Vector2 yo'nalish (yo'l bo'ylab), Vector2 tashqi normal].
func random_road_spot(rng: RandomNumberGenerator, r: float, where := "sidewalk", center := Vector2.INF) -> Array:
	var g = city.graph
	var c0: Vector2 = city.spawn if center == Vector2.INF else center
	for attempt in 40:
		var q := c0 + Vector2(rng.randf_range(-r, r), rng.randf_range(-r, r))
		var near: Array = g.edges_near(q, 150.0)
		if near.is_empty():
			continue
		var e: int = near[rng.randi() % near.size()]
		if int(g.e_rank[e]) < 2 or float(g.e_len[e]) < 60.0:
			continue
		if where == "sidewalk" and float(g.e_sw[e]) <= 0.0:
			continue
		var pts: PackedVector2Array = g.e_pts[e]
		var d := rng.randf_range(25.0, float(g.e_len[e]) - 25.0)
		var i := 0
		while i < pts.size() - 2 and d > pts[i].distance_to(pts[i + 1]):
			d -= pts[i].distance_to(pts[i + 1])
			i += 1
		var t := (pts[i + 1] - pts[i]).normalized()
		var mid := pts[i] + t * minf(d, pts[i].distance_to(pts[i + 1]))
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var n := Vector2(-t.y, t.x) * side
		var cw: float = g.carriage_width(e)
		var off := (cw / 2.0 + float(g.e_sw[e]) * 0.5) if where == "sidewalk" else maxf(cw / 2.0 - 1.7, 1.5)
		return [mid + n * off, t, n]
	return [on_road(c0), Vector2.RIGHT, Vector2.UP]

## Joyni bo'shatish: haqiqiy xaritada shu doiradagi OSM binolari olib tashlanadi (qo'lda qurilgan joy uchun).
## Haqiqiy xaritada katta joy (vokzal, stadion, park) yo'l ustiga tushmasligi uchun eng yaqin bo'sh nuqta.
## rects: joy markaziga nisbatan Rect2 lar (bino, maydon, platforma). Eski xaritada p o'zgarmaydi.
func free_spot(p: Vector2, rects: Array, max_r := 320.0) -> Vector2:
	if not real_map:
		return p
	var step := 16.0
	var r := 0.0
	while r <= max_r:
		var n := maxi(1, int(TAU * r / step))
		for i in n:
			var a := TAU * i / n
			var q := p + Vector2(cos(a), sin(a)) * r
			if _rects_free(q, rects):
				return q
		r += step
	return p

func _rects_free(q: Vector2, rects: Array) -> bool:
	for rc in rects:
		var R: Rect2 = rc
		var x := R.position.x
		while x <= R.end.x:
			var z := R.position.y
			while z <= R.end.y:
				if city._tree_on_road(q + Vector2(x, z), true):
					return false
				z += 8.0
			x += 8.0
	return true

func clear_area(p: Vector2, r: float) -> void:
	if not real_map:
		return
	# bino markazi emas, uning chetlari ham hisobga olinadi (katta binolar ham olinadi)
	var blds: Array = city.doc["buildings"]
	var n0: int = city._hidden_b.size()
	for i in blds.size():
		var o: Array = blds[i][6]
		var half := maxf(float(o[3]), float(o[4])) * 0.5
		if Vector2(o[0], o[1]).distance_to(p) < r + half * 0.8:
			city._hidden_b[i] = true
	if city._hidden_b.size() > n0 and city.has_method("refresh_far") and not city.far_tiles.is_empty():
		city.refresh_far()
	# daraxt va to'xtab turgan mashinalar ham bu doirada qo'yilmaydi
	if "_tree_clear" in city:
		city._tree_clear.append([p, r])
	if "parked" in city and city.parked != null and city.parked.has_method("reset_slots"):
		city.parked.reset_slots()
	# allaqachon qurilgan plitkalar qayta quriladi
	for k in city.tiles.keys():
		if city.tile_center(k).distance_to(p) < r + city.TILE:
			city.tiles[k].queue_free()
			city.tiles.erase(k)

func _build_anchors() -> void:
	_anchors = [[Vector2.ZERO, Vector2.ZERO]]
	var old := {"hotel": Vector2(-140, -120), "mustaqillik": Vector2(140, -150), "chorsu": Vector2(360, 360),
		"tv": Vector2(120, 380), "siti": Vector2(360, 110)}
	for k in old:
		_anchors.append([old[k], city._ll(city.LANDMARKS[k][0], city.LANDMARKS[k][1])])
	for pz in City.POIS:
		if city.real_pois.has(pz["id"]):
			_anchors.append([pz["pos"], city.real_pois[pz["id"]]])
	_anchors.append([City.PRISON, city.prison_pos()])
	# qo'lda qurilgan joylar (places.gd) haqiqiy joylarida
	for k in REAL_PLACES:
		_anchors.append([REAL_PLACES[k][0], city._ll(REAL_PLACES[k][1], REAL_PLACES[k][2])])
	# tumanlar: nomi bo'yicha haqiqiy yorliq yoki metro bekati
	var districts := {"Yunusobod": Vector2(-360, 245), "Chilonzor": Vector2(360, -245), "Mirobod": Vector2(-360, -245),
		"Shayxontohur": Vector2(120, 235), "Paxtakor": Vector2(240, 60), "Kosmonavtlar": Vector2(-240, -60),
		"Olmazor": Vector2(360, 300)}
	for nm in districts:
		var found = null
		for l in city.metro + city.labels:
			var ln := String(l[0])
			if ln.begins_with(nm) or ln.to_lower().contains(nm.to_lower()):
				found = l[1]
				break
		if found != null:
			_anchors.append([districts[nm], found])

const _SHAYX_POIS := [["chorsu_ichi", "Chorsu bozori", Color(0.2, 0.5, 0.9)], ["nonvoy", "Tandir non", Color(0.85, 0.55, 0.25)],
	["guzar_choy", "Guzar choyxonasi", Color(0.2, 0.7, 0.55)]]

func poi_list() -> Array:
	if not real_map:
		return City.POIS
	var out: Array = city.poi_list()
	for e in _SHAYX_POIS:   # Shayxontohur ichki joylari (eshik interiors.place_entrances da)
		if city.real_pois.has(e[0]):
			out.append({"id": e[0], "name": e[1], "pos": city.real_pois[e[0]], "col": e[2]})
	return out

func prison_pos() -> Vector2:
	return city.prison_pos() if real_map else City.PRISON

## Haqiqiy xaritada saqlangan mashina joyi yo'lda bo'lmasa, Chilonzordagi boshlang'ich joyga.
func _osm_fix_car_pos() -> void:
	# eski (o'yinchoq shahar) koordinatalari haqiqiy xaritada ma'nosiz: bir marta boshlang'ich joyga
	if state.map_ver == "osm":
		var near: Dictionary = city.graph.nearest_road(Vector2(state.car_pos.x, state.car_pos.z), 30.0, 1)
		if not near.is_empty() and absf(float(near["off"])) < city.graph.carriage_width(near["edge"]) * 0.5:
			return
	var r: Dictionary = city.graph.nearest_road(city.spawn, 200.0, 2)
	var p: Vector2 = city.spawn
	var h := 0.0
	if not r.is_empty():
		var d: Vector2 = r["dir"]
		var e: int = r["edge"]
		if int(city.graph.e_f[e]) == 0:
			d = -d       # faqat teskari yo'nalishli bir tomonlama ko'cha
		p = r["point"] + Vector2(-d.y, d.x) * float(city.graph.e_lw[e]) * (float(city.graph.e_med[e]) * 0.5 / maxf(0.1, float(city.graph.e_lw[e])) + 0.5)
		h = atan2(d.x, d.y)   # o'yinchi mashinasi yo'l yo'nalishida (qarama-qarshi oqimga emas)
	state.car_pos = Vector3(p.x, 0, p.y)
	state.car_heading = h
	if state.map_ver != "osm":
		state.player_pos = state.car_pos + Vector3(cos(h), 0, -sin(h)) * 2.5
		state.map_ver = "osm"

## Haqiqiy xarita sinovi: o'yin ichidan kadrlar (ko'cha, mashina ichidan, havodan, minimap).
## Haqiqiy xaritadagi qo'lda qurilgan joylar: bozor, vokzal, stadion, bog', skameykalar.
func _place_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 11.0
	_update_env(true)
	free_cam = true
	var bz: Vector3 = bazaar.C
	var st: Vector2 = places.STATION
	var sd: Vector2 = places.STADIUM
	var pk: Vector2 = places.PARK
	var bench: Vector3 = Vector3.ZERO
	for c in decor.get_children():
		if c is Node3D and c.get_child_count() > 1:
			bench = (c as Node3D).global_position
			break
	var views := [["bazaar", bz + Vector3(-70, 35, -70), bz], ["station", Vector3(st.x, 30, st.y + 90), Vector3(st.x, 5, st.y)],
		["stadium", Vector3(sd.x + 80, 50, sd.y + 80), Vector3(sd.x, 0, sd.y)], ["park", Vector3(pk.x + 60, 30, pk.y + 60), Vector3(pk.x, 0, pk.y)],
		["bench", bench + Vector3(6, 2.5, 6), bench + Vector3(0, 1, 0)], ["gang", Vector3(crime.MEET.x + 40, 25, crime.MEET.y + 40), Vector3(crime.MEET.x, 0, crime.MEET.y)]]
	for v in views:
		cam.global_position = v[1]
		cam.look_at(v[2], Vector3.UP)
		city.set_focus(Vector3(v[2].x, 0, v[2].z))
		for i in 30:
			await get_tree().process_frame
		await get_tree().create_timer(1.5).timeout
		await _shot("/tmp/place_%s.png" % v[0])
	print("PLACES ok bazaar=", bz, " station=", st, " stadium=", sd, " park=", pk, " bench=", bench)
	get_tree().quit()

## Skameykada o'tirganlar yaqindan + gap yo'lagi o'yin kamerasida.
func _sit_shots() -> void:
	start_game(3, true)
	state.tut = 1
	state.hour = 11.0
	_update_env(true)
	await get_tree().create_timer(1.0).timeout
	var k := 0
	for s in decor.sitters:
		if k >= 3:
			break
		var n: Node3D = s["node"]
		var bn: Node3D = n.get_parent()
		var fw: Vector3 = bn.global_transform.basis.z
		var c := n.global_position + Vector3(0, 0.9, 0)
		_place_on_foot(bn.global_position + fw * 5.0 + Vector3(0, 0.3, 0))
		free_cam = true
		for v in [["front", fw * 2.4 + Vector3(0, 0.3, 0)], ["side", bn.global_transform.basis.x * 2.4 + Vector3(0, 0.2, 0)]]:
			cam.global_position = c + v[1]
			cam.look_at(c, Vector3.UP)
			if city.has_method("set_focus"):
				city.set_focus(c)
			for i in 20:
				await get_tree().process_frame
			await get_tree().create_timer(0.8).timeout
			var skd: Skeleton3D = n.get_node_or_null("Armature/Skeleton3D")
			print("SIT ", k, " vis=", n.is_visible_in_tree(), " pos=", n.global_position, " player=", player_pos(), " mode=", mode, " hips=", skd.get_bone_global_pose(0).origin if skd else Vector3.ZERO, " anim=", s["anim"], " char=", n.get_meta("char", ""))
			await _shot("/tmp/sit_%d_%s.png" % [k, v[0]])
		k += 1
	# o'yin kamerasi: o'yinchi skameyka yonida, maslahat + gap yo'lagi
	var s0: Dictionary = decor.sitters[0]
	var bn0: Node3D = (s0["node"] as Node3D).get_parent()
	free_cam = false
	_place_on_foot(bn0.global_position + bn0.global_transform.basis.z * 3.0 + Vector3(0, 0.3, 0))
	foot.facing = atan2(-bn0.global_transform.basis.z.x, -bn0.global_transform.basis.z.z) + 2.6
	s0["cool"] = 0.0
	for i in 90:
		hud.set_hint("O'rgatish 2/5: M bilan katta xaritani oching, manzilni belgilang")
		await get_tree().process_frame
	await _shot("/tmp/sit_game.png")
	print("SITSHOTS ok sitters=", decor.sitters.size())
	get_tree().quit()

func _osm_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 11.0
	_update_env(true)
	await get_tree().create_timer(2.0).timeout
	await _shot("/tmp/osm_game_0.png")
	free_cam = true
	var s: Vector2 = city.spawn
	# ko'cha darajasida: transport va piyodalar (12 soniya yurgandan keyin)
	await get_tree().create_timer(12.0).timeout
	var cp: Vector3 = car.position
	var fw: Vector3 = car.forward()
	cam.global_position = cp - fw * 14.0 + Vector3(0, 4.5, 0) + Vector3(-fw.z, 0, fw.x) * 6.0
	cam.look_at(cp + fw * 30.0, Vector3.UP)
	await get_tree().create_timer(1.0).timeout
	await _shot("/tmp/osm_game_traffic.png")
	var moving := 0
	var turning := 0
	for c in traffic.cars:
		if float(c["spd"]) > 1.0:
			moving += 1
		if not (c["turn"] as PackedVector2Array).is_empty():
			turning += 1
	print("[osmshots] cars=", traffic.cars.size(), " moving=", moving, " turning=", turning, " peds=", peds.peds.size(), " tiles=", city.tiles.size(), " fps=", Engine.get_frames_per_second())
	var views := [[Vector3(s.x + 120, 90, s.y + 120), Vector3(s.x, 0, s.y)], [Vector3(30, 4, -120), Vector3(0, 8, 0)]]
	var k := 1
	for v in views:
		cam.global_position = v[0]
		cam.look_at(v[1], Vector3.UP)
		city.set_focus(Vector3(v[0].x, 0, v[0].z))
		await get_tree().create_timer(2.0).timeout
		await _shot("/tmp/osm_game_%d.png" % k)
		k += 1
	free_cam = false
	hud.toggle_bigmap()
	await get_tree().create_timer(1.0).timeout
	await _shot("/tmp/osm_game_map.png")
	get_tree().quit()

## Dizayn maketlari uchun HUD'siz kadrlar (kunduzi, oqshom, tun).
func _clean_shots() -> void:
	start_game(3, true)
	state.tut = 5
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for h in [[11.0, "day"], [18.6, "dusk"], [22.5, "night"]]:
		state.hour = h[0]
		_update_env(true)
		hud.visible = false
		await get_tree().create_timer(4.0).timeout
		await _shot("/tmp/clean_%s.png" % h[1])
	get_tree().quit()

## Dizayn maketi uchun: HUD siz haqiqiy xarita kadrlari + atrofdagi yo'l/bino/joy ma'lumotlari (JSON).
func _mock_frames() -> void:
	force_new_start = true
	start_game(3, true)
	force_new_start = false
	state.tut = 5
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	state.hour = 10.5
	_update_env(true)
	await get_tree().create_timer(3.0).timeout
	var home: Vector3 = foot.position
	_place_on_foot(home + Vector3(30, 0.3, 10))
	Input.action_press("gas")
	await get_tree().create_timer(2.0).timeout
	hud.visible = false
	await get_tree().process_frame
	await _shot("/tmp/mf_foot.png")
	_mock_dump("/tmp/mf_foot.json", 420.0)
	Input.action_release("gas")
	hud.visible = true
	state.car_locked = false
	sync_car_lock()
	var fq: Vector2 = safety.free_point(Vector2(foot.position.x + 6.0, foot.position.z))
	car.reset_to(Vector3(fq.x, 0, fq.y), 0.0)
	_enter_car_mode()
	var cp: Vector3 = car.position
	set_waypoint(Vector2(cp.x + 300.0, cp.z + 420.0))
	Input.action_press("gas")
	await get_tree().create_timer(3.5).timeout
	hud.visible = false
	await get_tree().process_frame
	await _shot("/tmp/mf_car.png")
	_mock_dump("/tmp/mf_car.json", 520.0)
	Input.action_release("gas")
	_mock_dump("/tmp/mf_big.json", 1500.0)
	get_tree().quit()

func _mock_dump(path: String, r: float) -> void:
	var pp := player_pos()
	var c := Vector2(pp.x, pp.z)
	var out := {"c": [c.x, c.y], "rot": hud.map.rot, "kmh": absf(car.v) * 3.6, "edges": [], "blds": [], "pois": [], "route": [], "target": null, "district": story.district(c) if story != null else "", "street": hud.where_l.text}
	if real_map and city.get("graph") != null:
		var g = city.graph
		for e in g.edges_near(c, r):
			var pts := []
			for q in g.e_pts[e]:
				pts.append([snappedf(q.x - c.x, 0.1), snappedf(q.y - c.y, 0.1)])
			out["edges"].append({"r": g.e_rank[e], "w": g.carriage_width(e), "p": pts})
		for o in city.footprint_obb:
			var dx: float = float(o[0]) - c.x
			var dz: float = float(o[1]) - c.y
			if absf(dx) < r and absf(dz) < r:
				out["blds"].append([snappedf(dx, 0.1), snappedf(dz, 0.1), o[2], o[3], o[4]])
	for pz in poi_list():
		var pv: Vector2 = pz["pos"]
		if pv.distance_to(c) < r * 1.2:
			out["pois"].append({"n": Lang.t(pz["name"]), "id": pz.get("id", ""), "d": [pv.x - c.x, pv.y - c.y], "col": pz["col"].to_html(false)})
	for q in route:
		out["route"].append([snappedf(q.x - c.x, 0.1), snappedf(q.y - c.y, 0.1)])
	if target != null:
		var t: Vector2 = target
		out["target"] = [t.x - c.x, t.y - c.y]
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()

## HUD tekshiruvi: 6 holat (piyoda, mashina, missiya, ichkari, tun, katta xarita) -> /tmp/hud_<n>.png
func _hud_shots() -> void:
	force_new_start = true
	start_game(3, true)
	force_new_start = false
	state.tut = 5
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	state.hour = 10.5
	_update_env(true)
	await get_tree().create_timer(3.0).timeout
	var only := OS.get_environment("HUD_ONLY")
	var styles: Array = ["shisha"] if only == "" else Array(only.split(","))
	var home: Vector3 = foot.position
	for st: String in styles:
		hud.set_style(st)
		await get_tree().process_frame
		# 1 piyoda: ochlik kam, sotuvchi gapi, vazifa
		if mode == "car":
			_exit_car()
		state.hunger = 18.0
		state.energy = 70.0
		state.hour = 10.5
		_update_env(true)
		_place_on_foot(home + Vector3(30, 0.3, 10))
		Input.action_press("gas")
		hud.overhear("Sotuvchi", "Issiq somsa! Yangi uzilgan!")
		await get_tree().create_timer(2.0).timeout
		await _shot("/tmp/hud_%s_1_piyoda.png" % st)
		Input.action_release("gas")
		state.hunger = 80.0
		# 2 mashina: yo'l ko'rsatgich, pul o'zgarishi
		state.car_locked = false
		sync_car_lock()
		var fq: Vector2 = safety.free_point(Vector2(foot.position.x + 6.0, foot.position.z))
		car.reset_to(Vector3(fq.x, 0, fq.y), 0.0)
		_enter_car_mode()
		var cp: Vector3 = car.position
		set_waypoint(Vector2(cp.x + 300.0, cp.z + 420.0))
		Input.action_press("gas")
		await get_tree().create_timer(3.0).timeout
		hud.toast("Kundalik sovg'a: +50 000 so'm", UI.GOLD)
		state.money += 50000
		await get_tree().create_timer(0.6).timeout
		await _shot("/tmp/hud_%s_2_mashina.png" % st)
		Input.action_release("gas")
		# 3 missiya: kechqurun, SMS, qidiruv, sog'liq kam
		_exit_car()
		state.hour = 20.5
		_update_env(true)
		police.wanted = 2
		state.sick = 2
		hud.toast("Jasur: Avval pasport, keyin hamma narsa. Xizmatlar markaziga bor!", UI.CYAN)
		await get_tree().create_timer(1.6).timeout
		await _shot("/tmp/hud_%s_3_missiya.png" % st)
		police.wanted = 0
		state.sick = 0
		if waypoint != null:
			set_waypoint(waypoint)
	state.hour = 12.0
	_update_env(true)
	# 4 katta xarita (qog'oz)
	hud.toggle_bigmap()
	hud.bigmap.zoom = 1.8
	hud.big_search.text = "choy"
	hud._big_search_update()
	var hp: Dictionary = poi_list()[0]
	hud.bigmap.hover = hp
	await get_tree().process_frame
	hud.bigmap.hover_pos = hud.bigmap.mp(hp["pos"].x, hp["pos"].y)
	await get_tree().create_timer(1.0).timeout
	await _shot("/tmp/hud_xarita.png")
	hud.toggle_bigmap()
	if OS.get_environment("HUD_INSIDE") != "":
		interiors.instant = true
		interiors.place_entrances(true)
		var door: Vector3 = city.poi_nodes["dxm"]
		_place_on_foot(door + Vector3(2, 0.3, 0))
		interiors.enter("dxm")
		await get_tree().create_timer(2.0).timeout
		await _shot("/tmp/hud_ichkari.png")
	get_tree().quit()

var _boot_us := 0
var boot_worst_ms := 0.0
func _frames(n: int) -> void:
	# yuklash paytidagi eng uzun "javobsiz" bo'lak (Windows 5 s dan keyin "javob bermayapti" deydi)
	if _boot_us > 0:
		var ms := float(Time.get_ticks_usec() - _boot_us) / 1000.0
		boot_worst_ms = maxf(boot_worst_ms, ms)
		if ms > 500.0 or OS.has_environment("TS_MEMTRACE"):
			print("BOOT uzun bo'lak %.0f ms mem=%.0fMB %s" % [ms, OS.get_static_memory_usage() / 1048576.0, str(get_stack()[1]["line"]) if OS.has_environment("TS_MEMTRACE") else ""])
	for i in n:
		await get_tree().process_frame
	_boot_us = Time.get_ticks_usec()

## Shaderlarni oldindan tayyorlash: kamera shaharning har tomoniga qaraydi, tun/kun,
## yomg'ir/qor va salon bir marta chiziladi. Shunda o'yin paytida FPS tushib ketmaydi.
## Shader keshi shu versiya va videokarta uchun allaqachon tayyormi (user://warm.txt).
func _warm_key() -> String:
	return "%s|%s|%s" % [Updater.VERSION, RenderingServer.get_video_adapter_name(), ProjectSettings.get_setting("rendering/renderer/rendering_method", "")]

func _warmup() -> void:
	# Isitish faqat yangi versiyadan keyingi birinchi ochilishda: Vulkan pipeline keshi diskda qoladi,
	# keyingi ochilishlarda u 20-40 s ni bekorga yeyardi (Firdavs: "2 minut ochilyapti", 2026-12-16).
	if not "--warmup" in OS.get_cmdline_user_args() and FileAccess.get_file_as_string("user://warm.txt") == _warm_key():
		print("BOOT isitish o'tkazib yuborildi (kesh tayyor)")
		return
	var spots := [Vector3(0, 0, -150), Vector3(330, 0, 300), Vector3(140, 0, -100), Vector3(-300, 0, 260), Vector3(-380, 0, -330), Vector3(300, 0, 0)]
	if real_map:
		var sp0: Vector2 = city.spawn
		# faqat boshlanish joyi, 4 tomonga: har joyga sakrash yangi plitkalar qurdirib isitishni 2-3 daqiqaga cho'zardi
		spots = [Vector3(sp0.x, 0, sp0.y)]
	# odam modellari: yuklab, bir marta ko'rsatib shaderlarini tayyorlaymiz (birinchi uchrashuvda qotmasin)
	Humanoid.preload_chars()
	var warm_people: Array = []
	for n in (Humanoid.CHARS_M.slice(0, 4) + Humanoid.CHARS_F.slice(0, 4) if Humanoid.low_mem else Humanoid.CHARS_M + Humanoid.CHARS_F):
		var h: Node3D = Humanoid.build(Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE, {"char": n})
		add_child(h)
		warm_people.append(h)
	for kind in ["phone", "bag", "cup", "bottle", "box"]:
		Humanoid.prop(warm_people[0], kind, true)
	for n in traffic.all_nodes():
		(n as Node3D).visible = true
	weather.rain.emitting = true
	weather.snow.emitting = true
	car.set_interior(true)
	foot.visible = true
	var steps := spots.size() * 2 * 4
	var k := 0
	for night in [0.0, 1.0]:
		_set_daylight(night)
		city.set_night(night)
		for sp in spots:
			foot.position = sp + Vector3(3, 0, 3)
			for r in 4:
				var a := TAU * r / 4.0 + 0.6
				cam.position = sp + Vector3(0, 6, 0)
				cam.rotation = Vector3(-0.15, a, 0)
				weather.rain.global_position = cam.position + Vector3(0, 10, 0)
				weather.snow.global_position = cam.position + Vector3(0, 10, 0)
				city.update_lamps(sp, max_lights)
				for i in warm_people.size():
					(warm_people[i] as Node3D).global_position = cam.global_position + cam.global_transform.basis.z * -6.0 + cam.global_transform.basis.x * (float(i) - warm_people.size() / 2.0) * 0.5 - Vector3(0, 1.5, 0)
				k += 1
				menus.show_loading(0.65 + 0.33 * float(k) / steps, Lang.t("Grafika tayyorlanmoqda"))
				await _frames(3)
	weather.rain.emitting = false
	weather.snow.emitting = false
	for h in warm_people:
		(h as Node).queue_free()
	car.set_interior(false)
	foot.visible = false
	_update_env(true)
	var wf := FileAccess.open("user://warm.txt", FileAccess.WRITE)
	if wf:
		wf.store_string(_warm_key())

# ---------- muhit ----------

func _env() -> void:
	sky_mat = SkyTash.new()
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	# osmondan keladigan yorug'lik: soyali tomonlar ko'kish, quyosh tomoni iliq (tekis kulrang emas)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.85
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_hdr_threshold = 0.95
	env.glow_bloom = 0.04
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.0007
	env.fog_aerial_perspective = 0.55
	env.fog_sky_affect = 0.3
	env.ssr_max_steps = 32
	# "yumshoq yorug'lik" (Minecraft smooth lighting kabi): burchaklar, devor-yer tutashuvi, daraxt va mashina
	# ostlari keng va silliq qorayadi; AO quyosh tushgan joyda ham biroz seziladi, yorug'lik yuzalardan qaytadi (SSIL)
	env.ssao_radius = 2.6
	env.ssao_intensity = 2.8
	env.ssao_power = 1.25
	env.ssao_detail = 0.35
	env.ssao_horizon = 0.06
	env.ssao_sharpness = 0.9
	env.ssao_light_affect = 0.32
	env.ssao_ao_channel_affect = 0.6
	env.ssil_radius = 5.0
	env.ssil_intensity = 1.1
	env.ssil_sharpness = 0.9
	env.ssil_normal_rejection = 1.0
	env.sdfgi_use_occlusion = true
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.4
	env.sdfgi_energy = 0.9
	env.volumetric_fog_density = 0.002
	env.volumetric_fog_length = 160.0
	env.volumetric_fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.12
	env.adjustment_color_correction = _grade_lut()
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 200.0
	sun.shadow_blur = 1.2
	sun.light_angular_distance = 0.5
	sun.rotation_degrees = Vector3(-48, 35, 0)
	add_child(sun)
	bounce = DirectionalLight3D.new()
	bounce.shadow_enabled = false
	bounce.light_specular = 0.0
	bounce.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY   # osmonda ikkinchi quyosh chizilmasin
	bounce.visible = false
	add_child(bounce)
	_set_daylight(0.0)

## Rang gradatsiyasi (har kanal uchun egri chiziq): soyalar biroz salqin firuza,
## yorug' joylar iliq quyoshli, o'rtasi tabiiy. Toshkentning yozgi kuni.
func _grade_lut() -> GradientTexture1D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.18, 0.5, 0.8, 1.0])
	g.colors = PackedColorArray([Color(0.0, 0.012, 0.025), Color(0.15, 0.175, 0.19), Color(0.51, 0.5, 0.47), Color(0.83, 0.8, 0.74), Color(1.0, 0.98, 0.93)])
	var t := GradientTexture1D.new()
	t.gradient = g
	t.width = 256
	return t

## Grafika sifati: 0 past ... 3 ultra (settings.gd chaqiradi)
func apply_quality(q: int, vd: float) -> void:
	view_distance = vd
	gfx_q = q
	if cam:
		cam.far = maxf(vd + 300.0, SKYLINE_FAR)
	env.ssao_enabled = q >= 1
	# RTX 3050 (yuqori) da 60+ FPS: qimmat effektlar faqat ultra'da (v0.7 da SDFGI+SSIL FPS ni 70 dan 35 ga tushirgan)
	env.ssr_enabled = q >= 3
	env.ssil_enabled = q >= 2     # yarim o'lchamda (pastda), RTX 3050 da ~1 ms
	env.volumetric_fog_enabled = q >= 3
	env.sdfgi_enabled = q >= 3
	settings._apply_aa(get_viewport(), q)
	env.glow_enabled = q >= 1
	sun.shadow_enabled = q >= 1
	# uzoq soyalar (12-18 ro'yxat 14): yuqori 240 m, ultra 320 m. Yaqin bo'lak torroq (0.07), shunda uzoqlik oshsa ham
	# oyoq ostidagi soya xiralashmaydi; bo'laklar chegarasi aralashtiriladi (chiziq ko'rinmasin)
	sun.directional_shadow_max_distance = [90.0, 140.0, 240.0, 320.0][q]
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q <= 1 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1 = 0.07 if q >= 2 else 0.1
	sun.directional_shadow_split_2 = 0.18 if q >= 2 else 0.2
	sun.directional_shadow_split_3 = 0.42 if q >= 2 else 0.5
	sun.directional_shadow_blend_splits = q >= 2
	sun.directional_shadow_fade_start = 0.85
	RenderingServer.directional_shadow_atlas_set_size(4096 if q >= 3 else 2048, true)
	max_lights = [4, 12, 24, 32][q]
	RenderingServer.environment_set_ssao_quality([RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, RenderingServer.ENV_SSAO_QUALITY_LOW,
		RenderingServer.ENV_SSAO_QUALITY_MEDIUM, RenderingServer.ENV_SSAO_QUALITY_HIGH][q], true, 0.5, 2, 50, 300)
	RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_LOW if q <= 2 else RenderingServer.ENV_SSIL_QUALITY_MEDIUM, true, 0.5, 4, 50, 300)
	# yumshoq soya chetlari (quyosh disk o'lchami bilan): past sifatda ham qattiq "zinapoya" chet bo'lmasin
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][q])
	sun.light_angular_distance = [0.0, 0.3, 0.5, 0.6][q]
	_sun_ang = sun.light_angular_distance
	if car and car.head_light:
		car.head_light.shadow_enabled = q >= 2

var _sun_ang := 0.5   # sifat bo'yicha quyosh diski (bulutda shundan 4 ga yoyiladi)

func _set_daylight(n: float) -> void:
	nt = n
	var bad := 0.0
	if weather:
		bad = 0.6 if weather.weather in ["Yomg'ir", "Momaqaldiroq", "Qor"] else (0.4 if weather.weather == "Tuman" else 0.0)
	# bulutli osmon: yomg'ir/qorda deyarli to'liq kulrang (0.6 da tepasi hali ko'k qolardi)
	var ov := 0.0
	if weather:
		ov = {"Yomg'ir": 0.92, "Momaqaldiroq": 0.97, "Qor": 0.95, "Tuman": 0.75}.get(weather.weather, 0.0)
	var top := Color(0.13, 0.36, 0.78).lerp(Color(0.5, 0.54, 0.58) if weather == null or weather.weather != "Qor" else Color(0.66, 0.68, 0.71), ov)
	var hor := Color(0.7, 0.79, 0.88).lerp(Color(0.7, 0.72, 0.75), ov)
	sky_mat.sky_top_color = top.lerp(Color(0.01, 0.02, 0.07), n)
	sky_mat.sky_horizon_color = hor.lerp(Color(0.08, 0.1, 0.2), n)
	# tong pushti, kechqurun oltin (111-band)
	var gc := Color(1.0, 0.62, 0.62) if dawn else Color(1.0, 0.6, 0.32)
	var g := golden * (1.0 - bad) * (1.0 - n)
	sky_mat.sky_horizon_color = sky_mat.sky_horizon_color.lerp(gc, g * 0.75)
	sky_mat.sky_top_color = sky_mat.sky_top_color.lerp(Color(0.32, 0.4, 0.7), g * 0.4)
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	# ufq ostidagi osmon (baland kameradan binolar orasida ko'rinadi): tuman/yomg'irda jigarrang chiziq bo'lib qolardi
	sky_mat.ground_bottom_color = Color(0.4, 0.38, 0.33).lerp(sky_mat.sky_horizon_color * 0.85, maxf(ov, 0.5)).lerp(Color(0.02, 0.02, 0.04), n)
	# 9-qatlam: fasl ranglari (Toshkent: yozda changli issiq tuman, kuzda iliq oltin, qishda past oqish quyosh)
	var se: String = weather.season_name() if weather else "Yoz"
	var snowc: float = weather.snow_cover if weather else 0.0
	var sun_e := 2.3
	var sun_c := Color(1.0, 0.93, 0.8)
	match se:
		"Yoz":
			sky_mat.sky_horizon_color = sky_mat.sky_horizon_color.lerp(Color(0.84, 0.82, 0.74), 0.35 * (1.0 - n) * (1.0 - bad))
			sun_c = Color(1.0, 0.91, 0.74)
			sun_e = 2.45
		"Kuz":
			sun_c = Color(1.0, 0.86, 0.66)
			sun_e = 2.15
		"Qish":
			sky_mat.sky_top_color = sky_mat.sky_top_color.lerp(Color(0.42, 0.55, 0.72), 0.35 * (1.0 - n))
			sun_c = Color(0.96, 0.95, 0.98)
			sun_e = 1.85
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	sun.light_energy = lerpf(lerpf(sun_e, 0.8, bad), 0.22, n) * lerpf(1.0, 0.78, g)
	sun.light_color = sun_c.lerp(gc, g * 0.85).lerp(Color(0.55, 0.65, 1.0), n)
	if weather and weather.flash > 0.0:     # chaqmoq: bir lahzaga oq-ko'k yorug'lik
		sun.light_energy += weather.flash * 5.0
		sun.light_color = sun.light_color.lerp(Color(0.85, 0.9, 1.0), weather.flash)
	env.ambient_light_color = Color(0.55, 0.65, 0.8).lerp(Color(0.42, 0.5, 0.74), g * 0.6).lerp(Color(0.22, 0.27, 0.42), n)   # oltin soatda soya ko'kimtir: to'q sariq quyosh bilan qarama-qarshi
	# kunduzi kamroq tarqoq yorug'lik: soyalar va qiyaliklar o'qilsin (0.75 da hammasi tekis kulrang edi)
	env.ambient_light_energy = lerpf(0.6, 1.3, n)
	env.ambient_light_sky_contribution = lerpf(0.85, 0.3, n)
	if interiors != null and interiors.inside != "":
		# ichkarida: iliq, osmonsiz yorug'lik, tuman yo'q
		env.ambient_light_color = Color(0.92, 0.88, 0.8)
		env.ambient_light_energy = 0.55
		env.ambient_light_sky_contribution = 0.0
		if String(interiors.cafe.get("stage", "")) == "film":
			env.ambient_light_energy = 0.06   # kino zali: chiroq so'ndi
	env.fog_light_color = Color(0.64, 0.73, 0.86).lerp(gc, g * 0.5).lerp(Color(0.04, 0.06, 0.13), n)
	# ochiq kunda havo tiniq (Toshkent qishda ham 3-5 km ko'rinadi): 0.0015 da 500 m da yarmi oqarib ketardi
	env.fog_density = 0.0007 + (0.012 if bad == 0.4 else bad * 0.004)
	if se == "Yoz" and bad == 0.0:
		env.fog_density += 0.0005 * (1.0 - n)          # yozgi chang-tuman (ufq oqaradi)
		env.fog_light_color = env.fog_light_color.lerp(Color(0.86, 0.82, 0.72), 0.4 * (1.0 - n))
	env.fog_density *= _open_fog                     # kirish parvozi: havodan shahar tiniq ko'rinsin (0.5, sekin o'tadi)
	if interiors != null and interiors.inside != "":
		env.fog_density = 0.0
	else:
		env.ambient_light_energy += 0.25 * snowc * (1.0 - n)   # qor yorug'likni qaytaradi
	env.glow_intensity = lerpf(0.3, 0.7, n)
	# osmon (vauv 7): fasl bo'yicha siyrak to'p bulutlar, yomon havoda to'liq; tumanda tog' ko'rinmaydi
	sky_mat.cloud_cover = maxf({"Yoz": 0.22, "Kuz": 0.36, "Bahor": 0.42, "Qish": 0.45}.get(se, 0.3), ov)
	sky_mat.night = n
	sky_mat.mountains = (1.0 - ov) * (1.0 - bad)
	_tash_look(n, ov, se)

## Toshkent ko'rinishi (Firdavs Juma namunasida tasdiqlagan, 12-17 18:03; tools/qa/lm_light.gd _look bilan bir xil):
## yozda osmon oqish-changli, quyosh oqroq; iliq tarqoq yorug'lik; bulutda soya juda yumshoq va xira.
func _tash_look(n: float, ov: float, se: String) -> void:
	var day := (1.0 - golden) * (1.0 - n)
	var inside: bool = interiors != null and interiors.inside != ""
	if ov == 0.0 and se == "Yoz":
		sky_mat.sky_top_color = sky_mat.sky_top_color.lerp(Color(0.36, 0.52, 0.76), 0.45 * day)
		sky_mat.sky_horizon_color = sky_mat.sky_horizon_color.lerp(Color(0.86, 0.83, 0.74), 0.3 * day)
		sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
		sun.light_energy *= lerpf(1.0, 1.08, day)
		sun.light_color = sun.light_color.lerp(Color(1.0, 0.95, 0.86), 0.5 * day)
		if not inside:
			env.fog_density += 0.0004 * day
			env.fog_light_color = env.fog_light_color.lerp(Color(0.88, 0.83, 0.72), 0.5 * day)
	if not inside:
		env.ambient_light_color = env.ambient_light_color.lerp(Color(0.7, 0.68, 0.62), 0.35 * (1.0 - n))
		env.ambient_light_energy *= lerpf(1.0, 1.6, ov)
		env.ambient_light_sky_contribution = lerpf(env.ambient_light_sky_contribution, 1.0, ov)
	sun.shadow_opacity = lerpf(1.0, 0.22, ov)
	sun.light_specular = lerpf(0.5, 0.08, ov)
	sun.light_angular_distance = lerpf(_sun_ang, 4.0, ov)

func _update_env(force := false) -> void:
	var n: float = weather.night_factor(state.hour)
	var hr: float = state.hour
	dawn = hr < 12.0
	# oltin soat (12-18 ro'yxat 16): fasl bo'yicha haqiqiy quyosh balandligidan (avval 6-18 soat deb hisoblanardi:
	# yozda 17:00 da, quyosh hali 28° da, sarg'ayib qolar, 19:30 dagi haqiqiy oltin soat esa yo'q edi)
	var deg: float = weather.sun_elev(hr) * float(weather.SUN[weather.season_name()][2])
	golden = (1.0 - smoothstep(5.0, 20.0, deg)) * smoothstep(-3.0, 1.5, deg)
	if force or absf(n - nt) > 0.004 or true:
		_set_daylight(n)
		city.set_night(n)
		var bk = city.get("kit")
		if bk != null:
			bk.set_hour(hr)
	sun.rotation_degrees = Vector3(weather.sun_angle(state.hour), weather.sun_yaw(state.hour), 0)
	_bounce_update(n)

## Arzon "qaytgan yorug'lik" (12-18 ro'yxat 15): SDFGI faqat ultra'da (kuchli PC). Qolganida quyosh yoritgan
## yerdan soyadagi devor, ayvon shifti, ark ichiga iliq yorug'lik keladi: pastdan, quyoshga teskari tomonga
## yo'nalgan soyasiz yorug'lik. Yuqoriga qaragan yuzani (yer, tom) yoritmaydi, yaltiramaydi; narxi ~0.
func _bounce_update(n: float) -> void:
	var inside: bool = interiors != null and interiors.inside != ""
	var bad := 0.0
	if weather:
		bad = {"Yomg'ir": 0.75, "Momaqaldiroq": 0.85, "Qor": 0.6, "Tuman": 0.6}.get(weather.weather, 0.0)
	var k := (1.0 - n) * (1.0 - bad) * smoothstep(0.0, 8.0, -sun.rotation_degrees.x)   # quyosh ufqdan 8° tepada to'liq
	bounce.visible = not env.sdfgi_enabled and not inside and k > 0.02
	if not bounce.visible:
		return
	var d := -sun.global_basis.z          # quyosh nuri yo'nalishi (pastga)
	var h := Vector3(-d.x, 0.0, -d.z)
	if h.length() < 0.01:
		h = Vector3.RIGHT
	bounce.global_basis = Basis.looking_at((h.normalized() + Vector3(0.0, 0.55, 0.0)).normalized(), Vector3.UP)
	var snowc: float = weather.snow_cover if weather else 0.0
	# yer rangi (Toshkent changli loess) x quyosh rangi; qorda oqroq va kuchliroq
	bounce.light_color = Color(0.9, 0.76, 0.58).lerp(Color(0.92, 0.95, 1.0), snowc) * sun.light_color
	bounce.light_energy = sun.light_energy * 0.16 * k * (1.0 + 0.6 * snowc)

# ---------- manzil belgisi ----------

func _marker() -> void:
	marker = Node3D.new()
	marker.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	marker.visible = false
	add_child(marker)
	marker_mat = StandardMaterial3D.new()
	marker_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	marker_mat.albedo_color = Color(0.2, 0.9, 0.4, 0.35)
	var cyl := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 6.0
	cm.bottom_radius = 6.0
	cm.height = 5.0
	cm.cap_top = false
	cm.cap_bottom = false
	cyl.mesh = cm
	cyl.position.y = 2.5
	cyl.material_override = marker_mat
	cyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.add_child(cyl)
	var arrow := MeshInstance3D.new()
	var am := CylinderMesh.new()
	am.top_radius = 1.6
	am.bottom_radius = 0.0
	am.height = 3.0
	arrow.mesh = am
	arrow.position.y = 9.0
	arrow.material_override = marker_mat
	arrow.name = "Arrow"
	marker.add_child(arrow)
	marker_label = Label3D.new()
	marker_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker_label.font_size = 96
	marker_label.pixel_size = 0.03
	marker_label.outline_size = 16
	marker_label.position.y = 11.2
	marker_label.no_depth_test = true
	marker_label.font_size = 64
	marker.add_child(marker_label)
	# manzil belgisi: matn o'rniga bayroqcha (o'z belgilar to'plamimiz), ostida masofa
	var ivp := SubViewport.new()
	ivp.size = Vector2i(128, 128)
	ivp.transparent_bg = true
	ivp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var ic := Control.new()
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ic.draw.connect(func():
		ic.draw_circle(Vector2(64, 64), 58.0, Color(0.02, 0.02, 0.03, 0.85))
		ic.draw_arc(Vector2(64, 64), 58.0, 0, TAU, 48, Color(1.0, 0.78, 0.16), 5.0, true)
		UI.draw_icon(ic, "flag", Vector2(64, 64), 70.0, Color(1.0, 0.78, 0.16)))
	ivp.add_child(ic)
	marker.add_child(ivp)
	marker_icon = Sprite3D.new()
	marker_icon.texture = ivp.get_texture()
	marker_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker_icon.no_depth_test = true
	marker_icon.pixel_size = 0.022
	marker_icon.position.y = 14.0
	marker.add_child(marker_icon)

func set_target(pos: Vector2, nm: String, c: Color) -> void:
	job_target = pos
	target_name = nm
	target_color = c
	_refresh_target()

func clear_target() -> void:
	job_target = null
	_refresh_target()

## Xaritada sichqoncha bilan belgilangan nuqta
func set_waypoint(w: Vector2) -> void:
	if real_map and bool(city.get("shx_only")):
		w = w.clamp(city.play_rect.position, city.play_rect.end)
	if waypoint != null and (waypoint as Vector2).distance_to(w) < 15.0:
		waypoint = null
		hud.toast("Belgi olib tashlandi", UI.CYAN)
	else:
		waypoint = w
		hud.toast("Manzil belgilandi. Navigator yo'lni ko'rsatadi", UI.CYAN)
	_refresh_target()

func _refresh_target() -> void:
	if job_target != null:
		target = job_target
	elif waypoint != null:
		target = waypoint
		target_name = "Belgi"
		target_color = Color(0.3, 0.75, 1.0)
	else:
		target = null
	_route_t = 0.0
	if target == null:
		route = PackedVector2Array()
		marker.visible = false
	else:
		marker.visible = true
		var t: Vector2 = target
		marker.position = Vector3(t.x, 0, t.y)
		marker_mat.albedo_color = Color(target_color.r, target_color.g, target_color.b, 0.35)
		marker_label.text = ""
		marker_label.modulate = Color.WHITE

# ---------- o'yinchi ma'lumotlari ----------

func player_pos() -> Vector3:
	if car == null:
		return Vector3.ZERO
	if interiors != null and interiors.inside != "":
		return interiors.ret_pos   # ichkarida: xarita, saqlash va shahar eshik oldini ko'radi
	return car.position if mode == "car" else foot.position

func player_forward() -> Vector3:
	if mode == "car":
		return car.forward()
	return Vector3(sin(foot.facing), 0, cos(foot.facing))

func player_heading() -> float:
	return car.heading if mode == "car" else foot.facing

func player_speed() -> float:
	return car.v if mode == "car" else foot.speed

func car_speed() -> float:
	return car.v

func cur_fuel() -> float:
	if temp_vehicle:
		return temp_fuel
	return float(state.fuel.get(state.car, 0.0))

## Oxirgi zarba tushgan tomon (shikastlanish siluyeti uchun): front / rear / left / right.
func car_hit_zone() -> String:
	if car == null or not ("hit_dir" in car):
		return "front"
	var n: Vector3 = car.hit_dir
	var f: Vector3 = car.forward()
	var d := n.dot(f)
	if d < -0.5:
		return "front"
	if d > 0.5:
		return "rear"
	var left := Vector3(f.z, 0, -f.x)
	return "right" if n.dot(left) > 0.0 else "left"

func cur_health() -> float:
	if temp_vehicle:
		return 100.0
	return float(state.health.get(state.car, 100.0))

func fmt(n: int) -> String:
	return UI.fmt(n)

func free_task_text() -> String:
	if in_prison > 0.0:
		return "Qamoq muddati tugashini kuting"
	if not state.passport:
		return "Vazifa: Davlat xizmatlari markazidan pasport oling"
	if not state.sim:
		return "Vazifa: Mobil aloqa do'konidan SIM karta oling"
	if not state.licence:
		return "Vazifa: Avtomaktabda imtihon topshirib, guvohnoma oling"
	if state.car_locked:
		return "Vazifa: Botir aka Avtomaktab oldida kutyapti: mashina kalitini oling"
	return "Telefondan ish tanlang: taksi, yetkazish, tez yordam, to'y"

func where_text() -> String:
	var pp := player_pos()
	var p2 := Vector2(pp.x, pp.z)
	for pz in poi_list():
		if p2.distance_to(pz["pos"]) < 30.0:
			return "" + Lang.t(pz["name"])
	var best := ""
	var bd := 1e9
	for pl in jobs.PLACES:
		var d: float = p2.distance_to(pl[1])
		if d < bd:
			bd = d
			best = pl[0]
	return "" + best + " yaqinida"

func nav_text() -> String:
	if target == null or route.size() < 2:
		return ""
	var f := player_forward()
	var ins: Array = Nav.instruction(route, Vector2(f.x, f.z))
	var total := 0.0
	for i in route.size() - 1:
		total += route[i].distance_to(route[i + 1])
	var d := int(ins[0])
	var dist_s := ("%d m" % d) if d < 1000 else ("%.1f km" % (d / 1000.0))
	var tot_s := ("%d m" % int(total)) if total < 1000 else ("%.1f km" % (total / 1000.0))
	match ins[1]:
		"chapga":
			return "↰  %s dan keyin chapga   (%s)" % [dist_s, tot_s]
		"o'ngga":
			return "↱  %s dan keyin o'ngga   (%s)" % [dist_s, tot_s]
		"to'g'ri":
			return "↑  To'g'riga %s   (%s)" % [dist_s, tot_s]
		"orqaga":
			return "↶  Orqaga buriling   (%s)" % tot_s
		_:
			return "⚑  Manzil: %s" % dist_s

# ---------- o'yin boshqaruvi ----------

## slot: 1..3. fresh = yangi o'yin
func start_game(slot: int, fresh: bool) -> void:
	in_game = true
	var menu_xf: Transform3D = cam.global_transform   # kirish parvozi menyu kamerasidan uzluksiz davom etadi
	var menu_fov: float = cam.fov
	state = GameState.new()
	if fresh or not state.load_slot(slot):
		state = GameState.new()
		state.slot = slot
	if fresh:
		# Ko'zgu sozlamasi (creator.gd) yoki odatiy qahramon
		state.hero = Hero.sanitize(pending_hero) if not pending_hero.is_empty() else Hero.default_hero()
		pending_hero = {}
		state.weight = 75.0 + float(state.hero["body"]["weight"]) * 25.0   # Ko'zgu vazni = o'yindagi vazn
	elif not state.hero.is_empty():
		state.hero = Hero.sanitize(state.hero)
	foot.set_hero(state.hero)
	in_prison = 0.0
	temp_vehicle = false
	if cinema:
		cinema.stop()
		cinema.fade_to(0.0, 0.3)
	radio.menu_music(false)
	phone.bind_state()
	jobs.stop(false)
	police.clear()
	waypoint = null
	clear_target()
	_apply_car()
	if real_map:
		_osm_fix_car_pos()
	car.reset_to(state.car_pos, state.car_heading)
	_enter_car_mode()
	weather.set_weather("Ochiq")
	running = true
	hud.visible = true
	menus.hide_all()
	_update_env(true)
	_snap_camera()
	_capture_mouse()
	hud.toast("Xush kelibsiz, Toshkent! Saqlash joyi: %d" % slot)
	econ.reset_day()
	if not "--autotest" in OS.get_cmdline_user_args():
		econ.login_gift()
	if state.impounded:
		car.reset_to(impound_pos(), 0.0)
	if not fresh:
		# qamoq va piyoda holati yuklashda tiklanadi (qamoqdan "yuklash" bilan qochib bo'lmaydi)
		if float(state.prison) > 0.0:
			_place_on_foot(Vector3(prison_pos().x, 0.3, prison_pos().y))
			in_prison = float(state.prison)
			if prison != null:
				prison.enter()
		elif bool(state.on_foot) or state.impounded:
			var pp: Vector3 = state.player_pos
			if real_map and bool(city.get("shx_only")) and not city.play_rect.has_point(Vector2(pp.x, pp.z)):
				# eski saqlash tuman tashqarisida (master 69): uy yonidagi xavfsiz joyga
				var sp: Vector2 = safety.free_point(city.spawn)
				pp = Vector3(sp.x, 0, sp.y)
			_place_on_foot(pp + Vector3(0, 0.3, 0))
		_snap_camera()
	if fresh:
		state.story_ver = 3
		if _intro_allowed() or force_new_start:
			# yangi boshlanish: o'yinchi uyda piyoda, mashina "Birinchi mashina" missiyasida beriladi
			state.car_locked = true
			var hp: Vector3 = city.poi_nodes["home"]
			_place_on_foot(Vector3(hp.x + 9.0, 0.3, hp.z + 2.0))   # Jasur (missiya beruvchi) yonida
			_snap_camera()
	sync_car_lock()
	if fresh:
		save_game()
	if fresh and _intro_allowed():
		state.hour = 7.7
		_update_env(true)
		hud.visible = false
		cinema.play_intro(func():
			hud.visible = true
			_snap_camera()
			story.begin_first())
	if map_only:
		var opening: bool = fresh and not _has_test_arg(OS.get_cmdline_user_args())
		if not opening:
			state.hour = 10.0
			_update_env(true)
		mode = "foot"
		car.driving = false
		var sp: Vector2 = city.spawn if "spawn" in city else Vector2.ZERO
		_map_only_apply()
		mapcam.begin(Vector3(sp.x, 0.3, sp.y))
		_plaza_life()
		if opening:
			cam.global_transform = menu_xf
			cam.fov = menu_fov
			_map_only_opening()

## Oqshom oltin soati: quyosh ufqdan ~8° balandda bo'lgan soat (fasl bo'yicha).
func golden_evening_hour() -> float:
	var top: float = float(weather.SUN[weather.season_name()][2])
	var hr := 13.0
	while hr < 21.5 and weather.sun_elev(hr) * top > 8.0:
		hr += 0.02
	return hr

## "Vauv" kirish (vauv 2-4): Start bosilganda yuklash ekrani o'rniga kamera oltin soatda osmondan Hazrati Imom
## maydoniga sekin tushadi, kino chiziqlari, nom yozuvi; oxirida o'sha joydan erkin uchish boshlanadi.
## Enter/Esc bosilsa darhol o'tadi. Faqat yangi o'yinda (map-only), sinov rejimlarida emas.
var opening_active := false
var _open_fog := 1.0
var _open_tw: Tween
var _open_rolling := false
func _map_only_opening() -> void:
	var ob: Array = city.landmarks.obbs.get("hazrati_imom", []) if city.get("landmarks") != null else []
	if ob.is_empty():
		return
	opening_active = true
	_open_rolling = false
	var C := Vector3(float(ob[0]), 0.0, float(ob[1]))
	C.y = Terrain.h(C.x, C.z)
	var R: float = maxf(float(ob[3]), float(ob[4])) * 0.5
	# uzluksiz boshlanish (vauv 2): qora ekran yo'q. Kamera menyu parvozi turgan joyidan osmonga ko'tariladi,
	# shahar ustidan maydonga uchib boradi (yo'lda maydon atrofi yuklanadi). Soat va tuman sekin o'zgaradi.
	var p0: Vector3 = cam.global_position
	var l0: Vector3 = p0 - cam.global_basis.z * 80.0
	_open_tw = create_tween().set_parallel(true)
	_open_tw.tween_property(state, "hour", golden_evening_hour(), 4.0)
	_open_tw.tween_property(self, "_open_fog", 0.5, 4.0)
	cinema.letterbox(true, 1.2)
	mapcam.flying = false
	mapcam._hint.visible = false
	free_cam = true
	_open_follow(C)
	# quyosh yo'nalishi oxirgi (oltin) soatdan: quyosh orqada, oltin yuzalar ko'rinadi
	var sun_rot := Vector3(weather.sun_angle(golden_evening_hour()), weather.sun_yaw(golden_evening_hour()), 0)
	var to_sun: Vector3 = Basis.from_euler(sun_rot * PI / 180.0).z
	var hs := Vector3(to_sun.x, 0.0, to_sun.z).normalized()
	if hs.length() < 0.1:
		hs = Vector3.RIGHT
	var back := -hs
	var a1 := C + back.rotated(Vector3.UP, -0.1) * (R + 130.0) + Vector3(0, 55, 0)
	var sky := p0 + Vector3(0, maxf(150.0 - p0.y, 60.0), 0)
	var dist := Vector2(sky.x - a1.x, sky.z - a1.z).length()
	# oxirgi kadr: quyosh yonboshda, ~24 m balanddan (daraxt tojlaridan yuqori; daraxtlarda kolliziya yo'q). Bino to'smaydigan burchak tanlanadi
	var look_end := C + Vector3(0, 8.0, 0)
	var b1 := Vector3.ZERO
	var space := get_world_3d().direct_space_state
	for ang in [1.05, 0.75, 1.35, 0.45, 1.65, -0.4]:
		var cand := C + back.rotated(Vector3.UP, ang) * (R + 60.0)
		cand.y = Terrain.h(cand.x, cand.z) + 24.0
		if b1 == Vector3.ZERO:
			b1 = cand
		var q := PhysicsRayQueryParameters3D.create(cand, look_end)
		var hit := space.intersect_ray(q)
		if hit.is_empty() or (hit["position"] as Vector3).distance_to(look_end) < R * 0.7:
			b1 = cand
			break
	b1 = a1.lerp(b1, 0.62)                            # to'liq yaqinlashganda oldingi minora/bino to'sib qolardi
	b1.y = maxf(b1.y, Terrain.h(b1.x, b1.z) + 24.0)
	var shots := [
		[p0, sky, l0, C + Vector3(0, 18, 0), 4.0],
		[sky, a1, C + Vector3(0, 18, 0), C + Vector3(0, 14, 0), clampf(dist / 140.0, 6.0, 12.0)],
		[a1, b1, C + Vector3(0, 14, 0), look_end, 8.0, func():
			city.set_focus(C)
			cinema.title_card("Toshkent", "Hazrati Imom maydoni", 4.0)],
	]
	_open_rolling = true
	cinema.fade_to(0.0, 0.4)
	cinema.play_shots(shots, false, func(): _opening_end(b1, look_end))

## Parvoz paytida shahar kamera ostida va oldinda (maydon tomon 350 m) yuklanadi: aks holda yo'l bo'yi bo'sh yer ko'rinardi.
func _open_follow(C: Vector3) -> void:
	while opening_active and not (cinema.active and cinema._i >= 2):
		var p: Vector3 = cam.global_position
		city.set_focus(p + Vector3(C.x - p.x, 0.0, C.z - p.z).limit_length(350.0))
		await get_tree().process_frame

func _opening_end(at: Vector3, look: Vector3) -> void:
	opening_active = false
	cinema.letterbox(false, 0.9)
	if _open_tw:
		_open_tw.kill()
	_open_tw = create_tween()
	_open_tw.tween_property(self, "_open_fog", 1.0, 3.0)   # kirishdagi siyrak tumanni sekin qaytaradi
	var d := (look - at).normalized()
	mapcam.begin(Vector3(at.x, 0.3, at.z))
	cam.global_position = at
	mapcam.yaw = atan2(-d.x, -d.z)
	mapcam.pitch = asin(clampf(d.y, -1.0, 1.0))
	cam.rotation = Vector3(mapcam.pitch, mapcam.yaw, 0)
	# birinchi SMS (vauv 22): onadan, hikoya ohangida
	get_tree().create_timer(1.6).timeout.connect(func():
		cinema.subtitle(Lang.t("SMS · Onam"), Lang.t("Toshkentga yetib keldingmi, bolam? Hazrati Imomga borsang, duo qilib qo'y. Ehtiyot bo'l!"), 5.5))

## Kirish sahnasini o'tkazib yuborish (Enter/Esc).
func skip_opening() -> void:
	if not opening_active:
		return
	cinema.stop()
	# _shots da menyu parvozining eski kadrlari qolgan bo'lishi mumkin: faqat o'z kadrlarimiz boshlangan bo'lsa
	if _open_rolling and not cinema._shots.is_empty():
		var sh: Array = cinema._shots[cinema._shots.size() - 1]
		_opening_end(sh[1], sh[3])

## "Faqat xarita" rejimi rasmlari: Start bosilgandagi holat, uchish kadrlari va piyoda.
func _map_only_shots() -> void:
	start_game(3, true)
	await get_tree().create_timer(4.0).timeout
	print("MAPONLY map_only=%s layers=%d flying=%s traffic_on=%s hud=%s" % [map_only, int(city.get("layers")), mapcam.flying if mapcam else false,
		traffic.process_mode != Node.PROCESS_MODE_DISABLED, hud.visible])
	await _shot("/tmp/maponly_0start.png")
	if MobUI.touch_on():
		# sensor joystik uchish kamerasini oldinga suradimi (barmoq ~1 s ushlangan)
		var c0: Vector3 = cam.global_position
		TouchPad.stick = Vector2(0, 1)
		for q in 60:
			await get_tree().process_frame
		TouchPad.stick = Vector2.ZERO
		print("MAPTOUCH moved=%.1fm" % cam.global_position.distance_to(c0))
	var sp: Vector2 = city.spawn
	var views := [[Vector3(0, 60, 70), -0.7, 0.0], [Vector3(30, 8, 10), -0.25, 1.2], [Vector3(-120, 25, -60), -0.35, -2.2], [Vector3(80, 3, -40), -0.08, 0.6]]
	for i in views.size():
		var v: Array = views[i]
		cam.global_position = Vector3(sp.x, 0, sp.y) + (v[0] as Vector3)
		mapcam.yaw = float(v[2])
		mapcam.pitch = float(v[1])
		city.set_focus(Vector3(cam.global_position.x, 0, cam.global_position.z))
		await get_tree().create_timer(5.0).timeout
		await _shot("/tmp/maponly_%d.png" % (i + 1))
	mapcam.toggle()
	await get_tree().create_timer(3.0).timeout
	print("MAPONLY walk flying=%s foot=%s" % [mapcam.flying, foot.visible])
	await _shot("/tmp/maponly_walk.png")

## Sinov/skrinshot argumenti bormi ("--osm" dan boshqa har qanday "--" argument).
## "--name=value" argumentining qiymati, yo'q bo'lsa "".
static func _arg_val(args: PackedStringArray, name: String) -> String:
	for a in args:
		if String(a).begins_with(name + "="):
			return String(a).substr(name.length() + 1)
	return ""

static func _has_test_arg(args: PackedStringArray) -> bool:
	for a in args:
		if String(a).begins_with("--") and not a in ["--osm", "--maponly", "--mapshots"]:
			return true
	return false

## "Faqat xarita": xaritadan boshqa hamma tizim to'xtatiladi va yashiriladi (hech narsa o'chirilmaydi).
var plaza_life: Node3D = null
func _plaza_life() -> void:
	if not MAP_LIFE or plaza_life != null or city.get("landmarks") == null:
		return
	var ob: Array = city.landmarks.obbs.get("hazrati_imom", [])
	if ob.is_empty():
		return
	plaza_life = preload("res://scripts/plaza_life.gd").new()
	plaza_life.name = "PlazaLife"
	add_child(plaza_life)
	plaza_life.setup(self, Vector3(float(ob[0]), 0.0, float(ob[1])))

## Faqat xarita rejimida ham ko'cha hayoti (vauv 13-16): oz odam va oz mashina kamera atrofida.
var MAP_LIFE := not "--nolife" in OS.get_cmdline_user_args()   # --nolife: oldingi holat (oldin/keyin suratlar)
func _map_only_apply() -> void:
	for n in ([] if MAP_LIFE else [traffic, peds]) + [police, prison, melee, jobs, life, world, tablo, fuel_st, crash, route_line, street,
			story, acts, style, transport, places, interiors, decor, bazaar, crime, radars, assist, car, phone]:
		if n == null or not is_instance_valid(n):
			continue
		(n as Node).process_mode = Node.PROCESS_MODE_DISABLED
		if n is Node3D:
			(n as Node3D).visible = false
	for c in [drive_hud, radial]:
		if c != null and is_instance_valid(c):
			(c as CanvasItem).visible = false
			(c as Node).process_mode = Node.PROCESS_MODE_DISABLED
	if hud != null:
		hud.visible = false
	if mapcam != null:
		mapcam._hint.visible = running

## Intro faqat oddiy o'yinda (sinov va skrinshot rejimlarida emas, `--introshots` bundan mustasno).
func _intro_allowed() -> bool:
	if map_only:
		return false
	var args := OS.get_cmdline_user_args()
	if "--introshots" in args or "--obzor" in args:
		return true
	for a in args:
		if String(a).begins_with("--"):
			return false
	return true

func _apply_car() -> void:
	var lk: Dictionary = state.look
	car.set_rider(lk.get("shirt", Color(0.1, 0.12, 0.14)), lk.get("pants", Color(0.18, 0.22, 0.35)))
	radio.exhaust = int(state.tune(state.car).get("exhaust", 0))
	if state.plate == "":
		state.plate = CarFactory.plate_text()
	var tn: Dictionary = state.tune(state.car).duplicate()
	tn["plate"] = state.plate
	car.set_spec(state.car, tn)

func save_game() -> void:
	SpikeLog.begin("save")
	_save_game_inner()
	SpikeLog.end()

func _save_game_inner() -> void:
	if not running and not booted:
		return
	if not temp_vehicle and not state.car_locked:
		state.car_pos = car.position
		state.car_heading = car.heading
	state.player_pos = player_pos()
	state.prison = in_prison
	state.on_foot = mode == "foot"
	state.save()
	_save_thumb(int(state.slot))
	if hud and hud.has_method("saving_dot"):
		hud.saving_dot()

var last_frame: Image   # menyu ochilishidan oldingi toza kadr (saqlash rasmchasi uchun)
## Saqlash kartasi uchun kichik rasm (42-maslahat): menyu ochiq bo'lsa, oldingi toza kadr olinadi.
func _save_thumb(slot: int) -> void:
	# headless (testlar): soxta renderer teksturasi yo'q, rasmcha olinmaydi
	if DisplayServer.get_name() == "headless":
		return
	var img: Image = null
	if menus and menus.any_open():
		if last_frame == null:
			return   # menyu ustidagi kadr rasmcha bo'lmasin
		img = last_frame.duplicate()
	elif not hud.visible or cinema.active:
		return
	elif get_viewport().get_texture():
		img = get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return
	img.resize(384, 216, Image.INTERPOLATE_BILINEAR)
	img.save_jpg("user://slot%d.jpg" % slot, 0.8)

var _hud_was := true
func pause(on: bool) -> void:
	if on:
		running = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		# HUD xira fonga tushmasin: bir kadr yashirib, keyin dunyoni suratga olamiz
		var hv: bool = hud.visible
		hud.visible = false
		await RenderingServer.frame_post_draw
		last_frame = get_viewport().get_texture().get_image()
		_hud_was = hv
		menus.show_pause()
	else:
		menus.hide_all()
		hud.visible = _hud_was
		running = true
		_capture_mouse()

var force_new_start := false   # sinov: yangi boshlanishni majburlash
var in_game := false   # o'yin boshlangan (pauza bo'lsa ham); bosh menyuda false
func to_main_menu() -> void:
	save_game()
	in_game = false
	running = false
	hud.visible = false
	jobs.stop(false)
	police.clear()
	menus.show_main()

func _capture_mouse() -> void:
	if MobUI.touch_on() and bool(settings.data.get("ui_mob", true)):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # sensorli rejim: sichqoncha barmoq o'rnida
		return
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

## Joy (POI) ning o'yindagi joyi, topilmasa Vector2.ZERO.
func poi_pos(id: String) -> Vector2:
	for pz in poi_list():
		if pz["id"] == id:
			return pz["pos"]
	return Vector2.ZERO

func ui_open() -> bool:
	return menus.any_open() or hud.bigmap.visible or (story != null and story.dialog_open) or (cinema != null and cinema.busy()) or (interiors != null and interiors.panel_open)

func _snap_camera() -> void:
	cam.reset_physics_interpolation()
	if mode == "car":
		var f: Vector3 = car.forward()
		cam.position = car.position - f * 9.0 + Vector3.UP * 3.6
		cam.look_at(car.position + f * 5.0 + Vector3.UP * 1.4, Vector3.UP)
	else:
		cam_yaw = foot.facing

# ---------- mashina / piyoda ----------

func _enter_car_mode() -> void:
	mode = "car"
	foot.visible = false
	foot.process_mode = Node.PROCESS_MODE_DISABLED
	foot.position = Vector3(0, -50, 0)
	car.driving = true
	car.set_driver_model(foot.clone_model())
	car.set_interior(cam_mode == 2)

## Tushish sahnasi bilan (o'yinchi F bosganda). Skriptlar uchun _exit_car() darhol tushiradi.
func _exit_car_animated() -> void:
	if absf(car.v) > 3.0 or (jobs.active() and not (jobs.kind in ["delivery", "story"])) or car.cabin.is_empty() or car.is_two():
		_exit_car()
		return
	car.v = 0.0
	radio.engine_vol = 0.0
	seq.exit(func(p: Vector3) -> void:
		_exit_car()
		if p != Vector3.ZERO:
			foot.position = p + Vector3(0, 0.2, 0)
			foot.facing = car.heading + PI / 2.0
			foot.model.rotation.y = foot.facing
			cam_yaw = foot.facing - 0.6
		_snap_camera())

func _exit_car() -> void:
	if absf(car.v) > 3.0:
		hud.toast("Avval to'xtang", Color(1, 0.6, 0.3))
		return
	if jobs.active() and not (jobs.kind in ["delivery", "story"]):
		hud.toast("Ish davomida mashinadan tushib bo'lmaydi (telefon → Ishni tugatish)", Color(1, 0.6, 0.3))
		return
	mode = "foot"
	car.driving = false
	car.v = 0.0
	car.set_interior(false)
	var side: Vector3 = car.global_transform.basis.x.normalized()
	foot.position = car.position + side * (float(car.spec["W"]) / 2.0 + 0.9) + Vector3(0, 0.2, 0)
	foot.facing = car.heading
	foot.velocity = Vector3.ZERO
	foot.visible = true
	foot.process_mode = Node.PROCESS_MODE_INHERIT
	cam_yaw = car.heading
	cam_pitch = -0.2
	radio.engine_vol = 0.0

func _try_enter_car(animated := false) -> void:
	if state.car_locked and not temp_vehicle:
		if crime.try_carjack():
			return
		hud.toast("Sizda hali mashina yo'q: piyoda, metro, avtobus yoki samokat (telefon → TezTaksi)", Color(1, 0.7, 0.35))
		return
	if foot.position.distance_to(car.position) < 4.5:
		if state.impounded:
			hud.toast("Mashina jarima maydonchasida: IIB bo'limidan ruxsatnoma oling, maydonchada qorovulga ko'rsating", Color(1, 0.6, 0.3))
			return
		if not style.can_enter_car():
			return
		if not econ.engine_starts():
			return
		if animated and not car.cabin.is_empty() and not car.is_two():
			car.v = 0.0
			seq.enter(func(_p: Vector3) -> void:
				_enter_car_mode()
				radio.play_sfx("start")
				_snap_camera())
			return
		_enter_car_mode()
		_snap_camera()
	elif crime.try_carjack():
		return
	else:
		hud.toast("Mashinangiz uzoqda. Xaritada oq strelka bilan ko'rsatilgan", Color(1, 0.6, 0.3))

## Ish uchun vaqtinchalik mashina (Damoq, tez yordam, to'y)
func set_temp_vehicle(idx: int, extra: String) -> void:
	if not temp_vehicle and not state.car_locked:
		state.car_pos = car.position
		state.car_heading = car.heading
	temp_vehicle = true
	_hide_car(false)
	temp_fuel = float(CarFactory.SPECS[idx]["tank"])
	var tn: Dictionary = state.tune(idx) if idx == state.car else {}
	car.set_spec(idx, tn, extra)
	if mode != "car":
		car.position = foot.position + Vector3(2, 0, 0)
		_enter_car_mode()
	car.set_interior(cam_mode == 2)

## Avtomaktab amaliy imtihoni: o'quv mashinasi (Matis) maktab oldidagi yo'lda beriladi.
const SCHOOL_CAR := 4
func start_school_car() -> void:
	interiors.leave_now()
	if mode == "car" and not temp_vehicle:
		state.car_pos = car.position
		state.car_heading = car.heading
		car.v = 0.0
		_drop_to_foot()
	var sp: Vector3 = city.poi_nodes["school"]
	var r := on_road(Vector2(sp.x, sp.z))
	set_temp_vehicle(SCHOOL_CAR, "")
	car.reset_to(Vector3(r.x, 0, r.y), car.heading)
	_snap_camera()

## Imtihon tugadi (o'tdi yoki yiqildi): o'quv mashinasi qaytariladi, o'yinchi maktab yonida piyoda.
func end_school_car() -> void:
	if not temp_vehicle:
		return
	car.v = 0.0
	if mode == "car":
		_drop_to_foot()
	restore_vehicle()
	if not state.car_locked:
		car.reset_to(state.car_pos, state.car_heading)
	_snap_camera()

## Avtosalondan sinab ko'rish (165): 60 soniya, keyin salonga qaytariladi.
var test_drive_t := 0.0
func start_test_drive(idx: int) -> void:
	if jobs.active():
		hud.toast("Avval ishni tugating", Color(1, 0.6, 0.4))
		return
	var d: Vector3 = city.poi_nodes["dealer"]
	foot.position = d + Vector3(0, 0.3, 0)
	set_temp_vehicle(idx, "")
	car.reset_to(d, 0.0)
	_snap_camera()
	test_drive_t = 60.0
	hud.toast("Sinov haydovi: 60 soniya", UI.CYAN)

func _test_drive(delta: float) -> void:
	if test_drive_t <= 0.0:
		return
	test_drive_t -= delta
	hud.set_hint("Sinov: %d s" % int(test_drive_t))
	if test_drive_t <= 0.0 or not temp_vehicle:
		test_drive_t = 0.0
		var d: Vector3 = city.poi_nodes["dealer"]
		car.v = 0.0
		if mode == "car":
			_exit_car()
		restore_vehicle()
		car.reset_to(state.car_pos, state.car_heading)
		foot.position = d + Vector3(3, 0.3, 0)
		_snap_camera()
		hud.toast("Sinov tugadi. Yoqdimi? Avtosalonda sotib oling", UI.CYAN)

func restore_vehicle() -> void:
	if not temp_vehicle:
		return
	temp_vehicle = false
	if state.car_locked:
		# o'z mashinasi hali yo'q: vaqtinchalik transportdan piyoda tushiriladi
		if mode == "car":
			_drop_to_foot()
		_apply_car()
		_hide_car(true)
		return
	_apply_car()
	car.set_interior(cam_mode == 2 and mode == "car")

## Mashina yo'q holatini qo'llaydi (yashirin, to'qnashuvsiz). Vaqtinchalik transportda ko'rinadi.
func sync_car_lock() -> void:
	_hide_car(state.car_locked and not temp_vehicle)

func _hide_car(on: bool) -> void:
	car.visible = not on
	car.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT

## Tekshiruvsiz piyoda tushirish (ijara tugashi, imtihon mashinasi qaytarilishi).
func _drop_to_foot() -> void:
	var side: Vector3 = car.global_transform.basis.x.normalized()
	_place_on_foot(car.position + side * (float(car.spec["W"]) / 2.0 + 0.9) + Vector3(0, 0.2, 0))
	foot.facing = car.heading
	cam_yaw = car.heading

## "Birinchi mashina" missiyasi: Botir aka Kobrani beradi, mashina beruvchi yonidagi yo'lda turadi.
func gift_first_car(near: Vector3) -> void:
	state.car_locked = false
	state.car = 0
	if not 0 in state.owned:
		state.owned.append(0)
	state.fuel[0] = float(CarFactory.SPECS[0]["tank"])
	state.health[0] = 100.0
	var p := Vector2(near.x, near.z)
	var h := 0.0
	if real_map:
		var r: Dictionary = city.graph.nearest_road(p, 120.0, 2)
		if not r.is_empty():
			var d: Vector2 = r["dir"]
			var e: int = r["edge"]
			if int(city.graph.e_f[e]) == 0:
				d = -d
			p = r["point"] + Vector2(-d.y, d.x) * float(city.graph.e_lw[e]) * (float(city.graph.e_med[e]) * 0.5 / maxf(0.1, float(city.graph.e_lw[e])) + 0.5)
			h = atan2(d.x, d.y)
	else:
		p = on_road(p)
	if temp_vehicle:
		restore_vehicle()
	_apply_car()
	_hide_car(false)
	car.reset_to(Vector3(p.x, 0, p.y), h)
	state.car_pos = car.position
	state.car_heading = h
	hud.toast("Kobra kaliti sizda! Mashinaga yaqinlashib F bosing", UI.GOLD)
	save_game()

func switch_car(idx: int) -> void:
	state.car = idx
	_apply_car()
	var home: Vector3 = city.poi_nodes["home"]
	car.reset_to(home + Vector3(8, 0, 0), 0.0)
	_enter_car_mode()
	_snap_camera()

# ---------- qonun: jarima, militsiya, qamoq ----------

const IMPOUND := Vector3(-112, 0, 263)   # jarima maydonchasi (militsiya bo'limi yonida)

## Jarima maydonchasi: haqiqiy xaritada militsiya bo'limi yonidagi yo'l.
func impound_pos() -> Vector3:
	if not real_map:
		return IMPOUND
	var q := on_road(real_xy(Vector2(IMPOUND.x, IMPOUND.z)))
	return Vector3(q.x, 0, q.y)

## Qiyinlik koeffitsienti (248): jarimalar, ochlik tezligi.
func diff() -> float:
	return [0.6, 1.0, 1.4][clampi(int(settings.data.get("difficulty", 1)), 0, 2)]

func pay_fine(sum: int, reason: String, now := false) -> void:
	sum = int(sum * diff())
	if not now and ("amera" in reason or "radar" in reason):
		econ.receipt(sum, reason)
		state.stats["fines"] = int(state.stats.get("fines", 0)) + 1
		state.fines.push_front({"text": reason, "sum": sum})
		hud.toast("📷 Jarima kvitansiyasi: %s (%s so'm) · telefonga keldi" % [reason, fmt(sum)], Color(1, 0.55, 0.35))
		return
	state.add_money(-sum, "Jarima: " + reason)
	state.stats["fines"] = int(state.stats.get("fines", 0)) + 1
	state.fines.push_front({"text": reason, "sum": sum})
	state.message("YPX", "%s uchun %s so'm jarima yozildi." % [reason, fmt(sum)])
	hud.toast("Jarima: %s (-%s so'm)" % [reason, fmt(sum)], Color(1, 0.5, 0.35))

func _police_sees(r := 70.0) -> bool:
	if not traffic.police_near(player_pos(), r).is_empty():
		return true
	return not police.pursuers.is_empty()

func on_ped_hit() -> void:
	state.health[state.car] = maxf(0.0, cur_health() - 5.0)
	police.violation("Piyodani urib yubordi", 2, 1000000, _police_sees(70.0))
	econ.strike("piyodani urish")
	if not _police_sees(70.0):
		world.witness()
	state.rep = int(state.rep) - 3
	jobs.on_hit(10.0)

func arrest(level: int) -> void:
	# jarima hisobdagidan oshmaydi (pul manfiyga tushmasin)
	var fine := mini(500000 * level, maxi(int(state.money), 0))
	jobs.stop(true)
	state.add_money(-fine, "Sud jarimasi")
	state.stats["prison"] = int(state.stats.get("prison", 0)) + 1
	state.message("Sud", "Siz %d yulduzli qidiruvdan keyin ushlandingiz. Jarima %s so'm va %d soniya qamoq." % [level, fmt(fine), 30 * level])
	in_prison = 30.0 * level
	# mashina jarima maydonchasiga olib ketiladi (337)
	state.impounded = not temp_vehicle
	state.impound_permit = false
	state.impound_day = int(state.day)
	state.rep = int(state.rep) - 5
	car.reset_to(impound_pos(), 0.0)
	if impound != null:
		impound.place_car()
	car.set_interior(false)
	mode = "foot"
	car.driving = false
	foot.visible = true
	foot.process_mode = Node.PROCESS_MODE_INHERIT
	foot.position = Vector3(prison_pos().x, 0.3, prison_pos().y)
	foot.velocity = Vector3.ZERO
	radio.siren(false)
	if prison != null:
		prison.enter()
	hud.toast("Ushlandingiz! Qamoqxona: %d s" % int(in_prison), Color(1, 0.4, 0.35))
	save_game()

## O'yinchini berilgan joyga piyoda qo'yadi (mashinadan tashqarida).
func _place_on_foot(p: Vector3) -> void:
	mode = "foot"
	car.driving = false
	car.v = 0.0
	car.set_interior(false)
	foot.position = p
	foot.velocity = Vector3.ZERO
	foot.visible = true
	foot.process_mode = Node.PROCESS_MODE_INHERIT
	radio.engine_vol = 0.0

func _release() -> void:
	in_prison = 0.0
	foot.position = Vector3(prison_pos().x, 0.3, prison_pos().y + 44.0)
	hud.toast("Ozodsiz! Mashinangiz jarima maydonchasida (Militsiya bo'limi)", UI.NEON)
	waypoint = Vector2(car.position.x, car.position.z)
	_refresh_target()

func _check_laws(delta: float) -> void:
	_viol_t -= delta
	if mode != "car":
		return
	var pp: Vector3 = car.position
	var sp: float = absf(car.v)
	# guvohnomasiz haydash
	if not state.licence and sp > 4.0 and jobs.kind != "school" and _police_sees(45.0):
		police.violation("Guvohnomasiz haydash", 1, 0, true)
	# tezlik: shaharda 80 km/soat
	if sp > 22.3 and jobs.kind != "ambulance":
		# kamera jarimalari endi radar ustunlarida (life.gd)
		if _police_sees(60.0):
			police.violation("Tezlikni oshirish", 1, 0, true)
	# qizil chiroq
	var p2 := Vector2(pp.x, pp.z)
	var inside := _near_intersection(p2, 10.0)
	if inside and not _in_cross and sp > 4.0:
		var f: Vector3 = car.forward()
		var axis := "x" if absf(f.x) > absf(f.z) else "z"
		var light: String = city.light_state_at(p2, Vector2(f.x, f.z)) if real_map else city.light_state(axis)
		if light == "red":
			jobs.on_red_light()
			if jobs.kind != "ambulance":
				if _police_sees(80.0):
					police.violation("Qizil chiroqdan o'tish", 1, 0, true)
					econ.strike("qizil chiroq")
				elif real_map and radars != null and radars.red_cam_near(p2, Vector2(f.x, f.z)) and police.cool("red_cam", 10.0):
					radars.red_violation(p2)
				elif not real_map and police.cool("red_cam", 10.0):
					pay_fine(300000, "Qizil chiroqdan o'tish (kamera)")
	_in_cross = inside

func _near_intersection(p: Vector2, r: float) -> bool:
	for c in city.intersections:
		if absf(p.x - c.x) < r and absf(p.y - c.y) < r:
			return true
	return false

# ---------- kiritish ----------

func _input(e: InputEvent) -> void:
	if not running or ui_open():
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s: float = float(settings.data["mouse"]) * 0.01
		cam_yaw -= e.relative.x * s
		var iy := -1.0 if settings.data.get("invert_y", false) else 1.0
		cam_pitch = clampf(cam_pitch - e.relative.y * s * iy, -1.2, 0.5)
		var bus_ride: bool = city != null and city.get("buses") != null and city.buses.riding != null
		if (mode == "car" and cam_mode == 2) or bus_ride:
			_in_yaw = clampf(_in_yaw - e.relative.x * s, -1.3, 1.3)
			_in_pitch = clampf(_in_pitch - e.relative.y * s * iy, -0.4, 0.3)

## Tezkor g'ildirak yoki qisqa Tab tanlovini bajaradi.
func radial_action(id: String) -> void:
	match id:
		"phone":
			if state.tut == 2:
				state.tut = 3
			if menus.toggle_phone():
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			else:
				_capture_mouse()
		"map":
			if hud.toggle_bigmap():
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		"docs":
			menus._show("docs", false)
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		"wallet":
			if menus.toggle_phone():
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				menus._open_app("bank")
		"photo":
			if phone:
				phone.toggle_photo()
		"radio":
			if mode == "car":
				hud.toast(radio.next_station(), UI.CYAN)
			else:
				hud.toast("Radio faqat mashinada", Color(1, 0.6, 0.3))

func _radial_tick(delta: float) -> void:
	if not _tab_down:
		return
	_tab_t += delta / maxf(0.05, Engine.time_scale)
	if _tab_t > 0.22 and not radial.visible and not ui_open():
		radial.open()

func _unhandled_input(e: InputEvent) -> void:
	if not booted:
		return
	if opening_active and e is InputEventKey and e.pressed and (e as InputEventKey).keycode in [KEY_ENTER, KEY_ESCAPE, KEY_SPACE]:
		skip_opening()
		get_viewport().set_input_as_handled()
		return
	if menus.rebinding != "":
		return
	if cinema.busy():
		var adv: bool = e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E]
		if cinema.talking and adv:
			cinema.next_line()
			get_viewport().set_input_as_handled()
		elif e.is_action_pressed("menu") or adv:
			cinema.skip()
			get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("menu"):
		if not running and menus.any_open() and menus.can_back():
			menus.back()
		elif running and hud.bigmap.visible:
			hud.toggle_bigmap()
			_capture_mouse()
		elif running and menus.any_open():
			menus.hide_all()
			_capture_mouse()
		elif running:
			pause(true)
		elif menus.paused_open():
			pause(false)
		return
	if not running:
		return
	if map_only:
		if e.is_action_pressed("enter_car") and mapcam != null:
			mapcam.toggle()
		return
	if e.is_action_released("phone") and (_tab_down or radial.visible):
		_tab_down = false
		if radial.visible:
			radial.choose()
		else:
			radial_action("phone")
		return
	if e.is_action_pressed("map"):
		if state.tut == 1:
			state.tut = 2
		if hud.toggle_bigmap():
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			_capture_mouse()
	elif e.is_action_pressed("phone") and not e.is_echo() and menus.cur != "phone" and not ui_open() and not radial.visible:
		# qisqa bosish: telefon (qo'yib yuborilganda), ushlab turish: tezkor g'ildirak
		_tab_down = true
		_tab_t = 0.0
	elif e.is_action_pressed("phone"):
		if state.tut == 2:
			state.tut = 3
		if menus.toggle_phone():
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			_capture_mouse()
	elif ui_open():
		return
	elif e.is_action_pressed("enter_car") and in_prison <= 0.0:
		if seq.busy():
			seq.skip()
		elif mode == "car":
			_exit_car_animated()
		else:
			_try_enter_car(true)
	elif e.is_action_pressed("interact"):
		if in_prison > 0.0:
			if prison != null:
				prison.interact()
			return
		if interiors.interact():
			return
		if _poi_near != "" and interiors.has_room(_poi_near) and mode == "foot":
			interiors.enter(_poi_near)
			return
		if life.pay_gang() or econ.change_tire() or (fuel_st != null and fuel_st.interact()) or (crash != null and crash.interact()) or (impound != null and impound.interact()) or (bazaar != null and bazaar.interact()) or (street != null and street.interact()) or acts.interact() or transport.interact() or places.interact() or crime.interact() or world.interact() or story.interact() or (peds != null and peds.interact()):
			return
		if _poi_near != "":
			menus.open_shop(_poi_near)
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif e.is_action_pressed("camera"):
		cam_mode = (cam_mode + 1) % 3
		if mode == "car":
			car.set_interior(cam_mode == 2)
		hud.toast(["Kamera: yaqin", "Kamera: uzoq", "Kamera: salon ichidan"][cam_mode], UI.CYAN)
	elif e.is_action_pressed("radio"):
		hud.toast("" + radio.next_station(), UI.CYAN)
	elif e.is_action_pressed("reset") and mode == "car":
		# faqat tiqilib qolganda: qidiruvda emas, sekin yurganda, 20 s da bir marta, yaqin joyga
		if int(police.wanted) > 0:
			hud.toast("Qidiruvda mashinani qaytarib bo'lmaydi", Color(1, 0.6, 0.3))
		elif absf(car.v) > 2.0:
			hud.toast("Avval to'xtang", Color(1, 0.6, 0.3))
		elif _reset_cd > 0.0:
			hud.toast("Yana %d s kuting" % int(ceil(_reset_cd)), Color(1, 0.6, 0.3))
		else:
			var id: int = nav.nearest(Vector2(car.position.x, car.position.z))
			var np: Vector2 = nav.pos[id]
			var tgt := Vector3(np.x + 5.0, 0, np.y + 5.0)
			if tgt.distance_to(car.position) > 30.0:
				# uzoq bo'lsa, yo'l tomonga faqat 30 m
				tgt = car.position + (tgt - car.position).normalized() * 30.0
				tgt.y = 0.0
			car.reset_to(tgt, car.heading)
			_reset_cd = 20.0
			_snap_camera()

func _inp() -> Dictionary:
	var blocked := ui_open()
	return {
		"up": not blocked and Input.is_action_pressed("gas"),
		"down": not blocked and Input.is_action_pressed("brake"),
		"left": not blocked and Input.is_action_pressed("left"),
		"right": not blocked and Input.is_action_pressed("right"),
		"hb": not blocked and Input.is_action_pressed("handbrake"),
		"run": not blocked and Input.is_action_pressed("run"),
		"jump": not blocked and Input.is_action_pressed("handbrake"),
		# geympad: bosim kuchi (haydash yordamchilari 50)
		"thr": 0.0 if blocked else Input.get_action_strength("gas"),
		"brk": 0.0 if blocked else Input.get_action_strength("brake"),
		"st": 0.0 if blocked else Input.get_action_strength("left") - Input.get_action_strength("right"),
		"analog": not blocked and _analog_in(),
		"stick": Vector2.ZERO if blocked else (TouchPad.stick if TouchPad.stick != Vector2.ZERO else TouchPad.pad_move()),   # sensorli joystik yoki geympad (analog, piyoda)
	}

## Geympad o'ng tayoqchasi: kamerani aylantirish (tez surilsa tezroq).
func _pad_look(delta: float) -> void:
	if ui_open() or radial.visible:
		return
	var v := TouchPad.pad_vec(Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)))
	if v == Vector2.ZERO:
		return
	var k: float = float(settings.data["mouse"]) * 12.0 * delta * (0.5 + 0.5 * v.length())
	look_by(v.x * k, v.y * k * 0.7)

## Kamerani burish (sensor surish, geympad): "faqat xarita" uchishida uchish kamerasi, aks holda oddiy kamera.
func look_by(dx: float, dy: float) -> void:
	var iy := -1.0 if settings.data.get("invert_y", false) else 1.0
	if mapcam != null and mapcam.flying and map_only:
		mapcam.yaw -= dx
		mapcam.pitch = clampf(mapcam.pitch - dy * iy, -1.5, 1.4)
		return
	cam_yaw -= dx
	cam_pitch = clampf(cam_pitch - dy * iy, -1.2, 0.5)

## Geympad tugmasi to'liq bosilmagan (0 va 1 orasida) bo'lsa analog kiritish.
func _analog_in() -> bool:
	for a in ["gas", "brake", "left", "right"]:
		var s := Input.get_action_strength(a)
		if s > 0.02 and s < 0.98:
			return true
	return false

# ---------- asosiy sikl ----------

var _last_car := Vector3.ZERO
var _last_foot := Vector3.ZERO

## Teleport bo'lsa (ko'chirish, qamoq, evakuator) interpolyatsiyani tozalaymiz, aks holda "sirpanib" uchadi.
func _fix_teleports() -> void:
	if car.position.distance_to(_last_car) > 6.0:
		car.reset_physics_interpolation()
	if foot.position.distance_to(_last_foot) > 6.0:
		foot.reset_physics_interpolation()
	_last_car = car.position
	_last_foot = foot.position

## Mashinaga zarba: shikast, ish, guvohlar, effektlar (devor, mashina, daraxt, ustun).
func apply_impact(s: float) -> void:
	if not temp_vehicle:
		var h := maxf(0.0, cur_health() - s * 1.6)
		state.health[state.car] = h
		if h <= 0.0:
			hud.toast("Mashina buzildi! Ta'mirga olib boring yoki evakuator chaqiring", Color(1, 0.4, 0.35))
		_break_lamp(s)
		if CarDamage.add_hit(car.model, car_hit_zone(), s, _parts_of(state.car)):
			CarDamage.apply(car.model, state.parts[state.car])
		if crash != null:
			crash.on_impact(s)
	jobs.on_hit(s)
	world.on_crash(s)
	_crash_fx(s)

func _parts_of(c: int) -> Dictionary:
	if not state.parts.has(c):
		state.parts[c] = {}
	return state.parts[c]

## Kuchli zarba (~30 km/soatdan) urilgan tomondagi chiroqni sindiradi (1077); ta'mirda tiklanadi.
func _break_lamp(s: float) -> void:
	if s < 8.5:
		return
	var zone := car_hit_zone()
	var key := "hl" if zone == "front" else ("tl" if zone == "rear" else "")
	if key == "":
		return
	var pd: Dictionary = state.parts.get(state.car, {})
	if int(pd.get(key, 0)) >= 2:
		return
	pd[key] = int(pd.get(key, 0)) + (2 if s > 16.0 else 1)
	pd[key] = mini(2, int(pd[key]))
	state.parts[state.car] = pd
	hud.toast("Fara sindi" if key == "hl" else "Orqa chiroq sindi", Color(1, 0.55, 0.35))

func _physics_process(delta: float) -> void:
	SpikeLog.begin("main:ph")
	_sl_physics_process(delta)
	SpikeLog.end()

func _sl_physics_process(delta: float) -> void:
	if not booted:
		return
	_fix_teleports()
	if not running:
		car.idle(delta)
		return
	var inp := _inp()
	if seq.busy() or (transport != null and transport.bseq != null and (transport.bseq.busy() or transport.taxi.cam_active())):
		car.idle(delta)
		return
	if mode == "car":
		# yo'l holati (53, 99): yomg'irda va qorda sirpanchiq
		car.grip = {"Yomg'ir": 0.75, "Qor": 0.5, "Tuman": 0.95}.get(weather.weather, 1.0) * acts.grip_bonus()
		car.nitro_have = bool(state.tune(state.car).get("nitro", false)) and not temp_vehicle
		var used: float = car.drive(delta, inp, cur_fuel(), cur_health()) * econ.fuel_mult()
		if temp_vehicle:
			temp_fuel = maxf(0.0, temp_fuel - used)
		else:
			var f := maxf(0.0, cur_fuel() - used)
			if f <= 0.0 and float(state.fuel.get(state.car, 0.0)) > 0.0:
				hud.toast("Yoqilg'i tugadi! Telefon → Evakuator yoki zapravkaga", Color(1, 0.45, 0.35))
			state.fuel[state.car] = f
		if car.last_impact > 3.0:
			apply_impact(car.last_impact)
	else:
		car.idle(delta)
		if in_prison > 0.0:
			# qamoqxona hovlisidan chiqib bo'lmaydi (darvoza ochiq bo'lsa, o'rtasidan o'tish mumkin)
			if prison != null and prison.working():
				foot.velocity = Vector3.ZERO
			else:
				foot.walk(delta, inp, cam_yaw)
			if prison != null and prison.built:
				prison.clamp_player()
			else:
				foot.position.x = clampf(foot.position.x, prison_pos().x - 32.0, prison_pos().x + 32.0)
				foot.position.z = clampf(foot.position.z, prison_pos().y - 32.0, prison_pos().y + 32.0)
		elif interiors.frozen():
			foot.velocity = Vector3.ZERO
		elif foot.process_mode != Node.PROCESS_MODE_DISABLED:   # o'chirilgan tana fizika olamida yo'q
			foot.walk(delta, inp, cam_yaw)

## bulutlar shamolda sekin suriladi; 0.2 s da bir yangilanadi (osmon yoritilishi har kadr qayta hisoblanmasin)
var _wind_t := 0.0
var _wind := Vector2(0.37, 0.11)
func _sky_wind(delta: float) -> void:
	_wind_t += delta
	if _wind_t < 0.2 or sky_mat == null:
		return
	sky_mat.wind_off = sky_mat.wind_off + _wind * 0.006 * _wind_t
	_wind_t = 0.0

func _process(delta: float) -> void:
	SpikeLog.begin("main:p")
	_sl_process(delta)
	SpikeLog.end()

func _sl_process(delta: float) -> void:
	if running:
		_radial_tick(delta)
	if not booted:
		return
	_sky_wind(delta)
	_perf_guard(delta)
	_reset_cd = maxf(_reset_cd - delta, 0.0)
	if not running:
		# pauzada kamera joyida qoladi (avval bosh menyu kamerasi uchib ketardi: "mashina osmonda" xatosi)
		if not in_game:
			_menu_camera(delta)
		radio.engine_vol = 0.0
		return
	_pad_look(delta)
	_camera(delta)
	# tovush
	if mode == "car":
		radio.eng.top_speed = float(car.spec["max"])
		radio.eng.small = car.is_two()
		radio.eng.ext_gear = int(car.dyn.gear)
		radio.eng.ext_thr = float(car.dyn.thr)
		radio.eng.update(get_process_delta_time(), car.v, Input.is_action_pressed("gas") and not ui_open(), Input.is_action_pressed("brake"), Input.is_action_pressed("handbrake"), car.steer, car.grip)
		radio.engine_vol = (0.0 if car.spec.get("rent", false) else (0.16 if car.is_two() else 0.22)) if cur_fuel() > 0.0 else 0.0
		radio.horn_on = Input.is_action_pressed("horn") and not ui_open()
	else:
		radio.engine_vol = 0.0
		radio.horn_on = false
	radio.volume = float(settings.data["music"])
	radio.sfx = float(settings.data["sfx"])
	# qamoq
	if in_prison > 0.0:
		in_prison -= delta
		if in_prison <= 0.0:
			_release()
	# muhit, chiroqlar
	_env_t -= delta
	if _env_t <= 0.0:
		_env_t = 0.25
		_update_env()
		city.update_lamps(player_pos(), max_lights)
		var ep := player_pos()
		_edge_check(Vector2(ep.x, ep.z))
	# navigator
	if target != null:
		_route_t -= delta
		if _route_task >= 0 and WorkerThreadPool.is_task_completed(_route_task):
			_route_t = 0.0      # tayyor yo'lni darhol olamiz
		elif route.size() < 2 and _route_task < 0:
			_route_t = 0.0
		if _route_t <= 0.0:
			_route_t = 0.8
			var pp := player_pos()
			_route_update(Vector2(pp.x, pp.z))
			if waypoint != null and job_target == null and Vector2(pp.x, pp.z).distance_to(waypoint) < 12.0:
				waypoint = null
				hud.toast("Manzilga yetdingiz", UI.NEON)
				_refresh_target()
		marker.get_node("Arrow").position.y = 9.0 + sin(Time.get_ticks_msec() / 300.0) * 0.8
	_check_laws(delta)
	_check_poi()
	_tutorial()
	_test_drive(delta)
	# avtomatik saqlash
	_save_t -= delta
	if _save_t <= 0.0:
		_save_t = 60.0
		save_game()

## GPS yo'li orqa oqimda hisoblanadi (katta shaharda A* 60-100 ms olardi va har 0.8 s qotirardi).
## Yangidan faqat manzil o'zgarsa yoki o'yinchi oxirgi hisobdan 20 m uzoqlashsa; aks holda
## yo'lning boshi o'yinchiga suriladi.
var _route_task := -1
var _route_res := PackedVector2Array()
var _route_from := Vector2(INF, INF)
var _route_to = null
func _route_update(p2: Vector2) -> void:
	if _route_task >= 0 and WorkerThreadPool.is_task_completed(_route_task):
		WorkerThreadPool.wait_for_task_completion(_route_task)
		_route_task = -1
		if _route_to == (transit_guide if transit_guide != null else target):
			route = _route_res
	var goal = transit_guide if transit_guide != null else target
	var need: bool = _route_to != goal or p2.distance_to(_route_from) > 20.0 or route.size() < 2
	if need and _route_task < 0:
		_route_from = p2
		_route_to = goal
		var g = nav
		var b: Vector2 = goal
		if "--syncroute" in OS.get_cmdline_user_args():
			route = g.route(p2, b)
			return
		_route_task = WorkerThreadPool.add_task(func(): _route_res = g.route(p2, b), false, "gps route")
	if route.size() >= 2 and not need:
		route[0] = p2

## Birinchi kirishda o'rgatish (173): har bosqich bajarilganda keyingisi.
var _tut_start := Vector3.ZERO
func _tutorial() -> void:
	var t: int = state.tut
	if t >= 5 or ui_open():
		return
	if interiors and interiors.inside != "":
		hud.set_hint("")
		return
	var k := func(a: String) -> String: return settings.key_name(a)
	match t:
		0:
			if _tut_start == Vector3.ZERO:
				_tut_start = player_pos()
			if mode == "foot":
				# yangi boshlanish: o'yinchi piyoda, mashina keyinroq beriladi
				hud.set_hint("O'rgatish 1/5: %s %s %s %s bilan yuring, Shift: yugurish" % [k.call("gas"), k.call("left"), k.call("brake"), k.call("right")])
			else:
				hud.set_hint("O'rgatish 1/5: %s %s %s %s bilan haydang" % [k.call("gas"), k.call("left"), k.call("brake"), k.call("right")])
			if player_pos().distance_to(_tut_start) > (15.0 if mode == "foot" else 40.0):
				state.tut = 1
		1:
			hud.set_hint("O'rgatish 2/5: %s bilan katta xaritani oching, manzilni belgilang" % k.call("map"))
		2:
			hud.set_hint("O'rgatish 3/5: %s bilan telefonni oching (ish, bank, xabarlar)" % k.call("phone"))
		3:
			hud.set_hint("O'rgatish 4/5: %s bilan mashinadan tushing" % k.call("enter_car"))
			if mode == "foot":
				state.tut = 4
		4:
			hud.set_hint("O'rgatish 5/5: ko'k belgiga boring va %s bosing: pasport oling" % k.call("interact"))
			if _poi_near != "" or state.passport:
				state.tut = 5
				hud.toast("O'rgatish tugadi. Omad, Toshkent sizniki!", UI.NEON)

var _edge_msg_t := 0
## Tuman chegarasi (master 70, 71): yaqinlashganda yumshoq xabar; devordan o'tib ketsa ichkariga qaytarish.
func _edge_check(p: Vector2) -> void:
	if not real_map or not bool(city.get("shx_only")) or interiors.inside != "":
		return
	var pr: Rect2 = city.play_rect
	var inner := pr.grow(-70.0)
	if inner.has_point(p):
		return
	var now := Time.get_ticks_msec()
	if now - _edge_msg_t > 20000:
		_edge_msg_t = now
		hud.toast("Bu yer hali qurilmoqda. Shayxontohurga qayting", UI.CYAN)
	if not pr.grow(30.0).has_point(p):
		var back: Vector2 = city.graph.nearest_road(p.clamp(inner.position, inner.end), 400.0, 1).get("point", inner.get_center())
		if mode == "car":
			car.reset_to(Vector3(back.x, 0, back.y), car.heading)
		else:
			_place_on_foot(Vector3(back.x, 0.3, back.y))
		_snap_camera()

## Faqat xarita rejimi: tizimni sozlamasdan o'chiradi (main havolasi qoladi, so'rovlar Nil ga urilmasin).
func _off(n: Node) -> void:
	if "main" in n:
		n.set("main", self)
	n.process_mode = Node.PROCESS_MODE_DISABLED

func _check_poi() -> void:
	if map_only:
		return
	var pp := player_pos()
	var p2 := Vector2(pp.x, pp.z)
	_poi_near = ""
	var prompt := ""
	if in_prison > 0.0:
		hud.set_prompt(prison.prompt(pp) if prison != null else "")
		return
	if interiors.inside != "":
		hud.set_prompt(interiors.prompt())
		return
	prompt = story.prompt(pp)
	for pz in poi_list():
		if prompt != "":
			break
		if pz["id"] == "prison" or (fuel_st != null and fuel_st.handles(pz["id"])):
			continue
		if p2.distance_to(pz["pos"]) < 9.0:
			_poi_near = pz["id"]
			prompt = interiors.door_prompt(_poi_near) if interiors.has_room(_poi_near) else "E: " + POI_ACTIONS.get(pz["id"], pz["name"])
			break
	if prompt == "" and crash != null:
		prompt = crash.prompt(pp)
	if prompt == "" and impound != null:
		prompt = impound.prompt(pp)
	if prompt == "" and fuel_st != null:
		prompt = fuel_st.prompt(pp)
	if prompt == "" and bazaar != null:
		prompt = bazaar.prompt(pp)
	if prompt == "" and street != null:
		prompt = street.prompt(pp)
	if prompt == "":
		prompt = acts.prompt(pp)
	if prompt == "":
		prompt = transport.prompt(pp)
	if prompt == "":
		prompt = places.prompt(pp)
	if prompt == "":
		prompt = crime.prompt(pp)
	if prompt == "":
		prompt = world.prompt(pp)
	if prompt == "" and mode == "foot" and world.near_cart(pp):
		if world.cart_queue_busy(pp):
			prompt = "E: navbatga turish" if world._q_cart < 0 else ""
		else:
			_poi_near = "somsa"
			prompt = "E: somsa sotib olish"
	if prompt == "" and peds != null:
		prompt = peds.prompt(pp)
	if prompt == "" and mode == "foot" and foot.position.distance_to(car.position) < 4.5:
		prompt = "F: " + Lang.t("Mashinaga o'tirish")
	hud.set_prompt(prompt)

var free_cam := false   # skrinshot rejimi: kamerani qo'lda boshqarish
var golden := 0.0       # tong (manfiy emas) va kechqurun oltin nuri, 0..1
var dawn := true

var _in_yaw := 0.0
var _in_pitch := 0.0
func _camera(delta: float) -> void:
	if free_cam or seq.busy() or (transport != null and transport.bseq != null and (transport.bseq.cam_active() or transport.taxi.cam_active())):
		return
	# avtobusda yo'lovchi: kamera o'rindiqdagi ko'z joyida (xarita threadi cam_inside nuqtasi)
	var bsr = city.get("buses") if city != null else null
	if bsr != null and bsr.riding != null and is_instance_valid(bsr.riding):
		var ci := bsr.riding.find_child("cam_seat", false, false) as Node3D   # o'yinchi o'tirgan joy (bus_seq)
		if ci == null:
			ci = bsr.riding.find_child("cam_inside", true, false) as Node3D
		if ci != null:
			cam.global_transform = ci.global_transform
			cam.rotate_object_local(Vector3.UP, PI + _in_yaw)   # cam_inside orqaga qaragan: yo'lovchi oldinga qaraydi
			cam.rotate_object_local(Vector3.RIGHT, _in_pitch)
			cam.fov = 70.0
			return
	# fizika 60 Hz da, ekran esa tezroq: interpolyatsiya qilingan holatdan foydalanamiz
	if mode == "car":
		var ct: Transform3D = car.get_global_transform_interpolated()
		if cam_mode == 2:
			var seat := Vector3(0.38, 1.2, -0.3)
			if car.spec["shape"] == "van":
				seat = Vector3(0.36, 1.45, 0.3)
			if not car.cabin.is_empty():
				seat = car.cabin["eye"]
			if absf(car.v) > 6.0:
				_in_yaw = lerpf(_in_yaw, 0.0, minf(1.0, delta * 1.2))
				_in_pitch = lerpf(_in_pitch, 0.0, minf(1.0, delta * 1.2))
			# boshni sichqoncha bilan biroz burish mumkin (oynadan qarash)
			var mdir := Vector3(sin(_in_yaw), -0.1 + _in_pitch, cos(_in_yaw))
			cam.global_position = ct * seat
			var look: Vector3 = ct * (seat + mdir * 10.0)
			cam.look_at(look, ct.basis.y)
			cam.fov = 72.0
			return
		# past, yaqin quvish kamerasi: tezlik oshsa orqaga tortiladi, burilishda biroz og'adi
		var spd: float = absf(car.v)
		var sk: float = clampf(spd / 32.0, 0.0, 1.0)
		cam.fov = 58.0 + sk * 12.0   # 12-18: 66 da chekkadagi ustunlar qiyshayardi
		var f: Vector3 = ct.basis.z.normalized()
		# orqaga yurganda kamera orqaga qaraydi (yordamchilar 32), burilishda oldinroq qaraydi (31)
		var rev_on: bool = assist != null and assist.is_on("rear_cam") and car.v < -1.2 and cam_mode == 0
		_rev_k = move_toward(_rev_k, 1.0 if rev_on else 0.0, delta * 1.6)
		if _rev_k > 0.0:
			f = f.rotated(Vector3.UP, PI * smoothstep(0.0, 1.0, _rev_k))
		_look_k = lerpf(_look_k, float(car.dyn.yaw) * 0.18, minf(1.0, delta * 2.5))
		f = f.rotated(Vector3.UP, clampf(_look_k, -0.16, 0.16))
		var two: bool = car.is_two()
		var dist: float = (5.4 if two else 6.4) + sk * 1.6 if cam_mode == 0 else 13.0
		var hgt: float = (1.75 if two else 2.05) + sk * 0.2 if cam_mode == 0 else 5.5
		var want: Vector3 = ct.origin - f * dist + Vector3.UP * hgt
		want = _cam_clip(ct.origin + Vector3.UP * 1.4, want, car.get_rid())
		cam.position = cam.position.lerp(want, minf(1.0, delta * (5.0 + spd * 0.06)))
		var look: Vector3 = ct.origin + f * (6.0 + spd * 0.22) + Vector3.UP * (1.05 if cam_mode == 0 else 1.4)
		if _shake > 0.0:
			_shake = maxf(0.0, _shake - delta * 2.5)
			cam.position += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _shake * 0.35
		# yo'l titrashi katta tezlikda
		var t := Time.get_ticks_msec() / 1000.0
		cam.position.y += (sin(t * 23.0) * 0.5 + sin(t * 37.0) * 0.5) * 0.012 * sk * sk
		_cam_roll = lerpf(_cam_roll, -float(car.steer) * sk * 0.05, minf(1.0, delta * 3.0))
		cam.look_at(look, Vector3.UP.rotated(f, _cam_roll))
		if car.nitro_on:
			cam.fov = minf(cam.fov + 10.0, 92.0)
		_set_blur(clampf((spd - 14.0) / 30.0, 0.0, 1.0) * 0.06 + (0.03 if car.nitro_on else 0.0))
	else:
		cam.fov = float(settings.data.get("fov", 60.0))
		_set_blur(0.0)
		# yelka ortidan kamera: biroz o'ngda, yugurganda biroz uzoqlashadi
		var right := Vector3(cos(cam_yaw), 0, -sin(cam_yaw))
		var run_k: float = clampf(float(foot.speed) / 6.0, 0.0, 1.0)
		var head: Vector3 = foot.get_global_transform_interpolated().origin + Vector3.UP * 1.55
		# qadam hissi (vauv 10): yurganda kamera qadam bilan yengil tebranadi, yugurganda kuchliroq va FOV kengayadi
		var fsp: float = float(foot.speed) if foot.is_on_floor() else 0.0
		_bob_ph += delta * (4.2 + fsp * 0.9) * minf(fsp, 1.0)
		_bob_k = move_toward(_bob_k, clampf(fsp / 1.4, 0.0, 1.0), delta * 3.0)
		var bob_a := (0.018 + run_k * 0.03) * _bob_k * float(settings.data.get("cam_bob", 1.0))
		head += Vector3.UP * absf(sin(_bob_ph)) * bob_a * 1.6 + right * sin(_bob_ph) * bob_a * 0.6
		cam.fov += run_k * run_k * 6.0
		# yelka siljishi ham devorga kirmasin (tor yo'lak, devor yonida)
		var pivot: Vector3 = _cam_clip(head, head - right * 0.5, foot.get_rid())
		# ichkarida xonalar tor: kamera yaqinroq (1266)
		var dist: float = (2.4 + run_k * 0.3) if interiors != null and interiors.inside != "" else (3.3 + run_k * 0.6)
		var off := Vector3(-sin(cam_yaw) * cos(cam_pitch), -sin(cam_pitch), -cos(cam_yaw) * cos(cam_pitch)) * dist
		var want2 := pivot + off
		want2.y = maxf(want2.y, 0.4)
		want2 = _cam_clip(pivot, want2, foot.get_rid())
		# devor yaqinlashsa darhol ichkariga (lerp devor orqali o'tib ketmasin, 1264), uzoqlashganda silliq
		if want2.distance_to(pivot) < cam.position.distance_to(pivot):
			cam.position = want2
		else:
			cam.position = cam.position.lerp(want2, minf(1.0, delta * 12.0))
		cam.look_at(pivot, Vector3.UP)

var _bob_ph := 0.0
var _bob_k := 0.0

## Ekran effektlari (3D ustida, interfeys ostida): tezlikda harakat xiralashuvi, vinyetka, yengil don.
var fx_mat: ShaderMaterial
var _fx_rect: ColorRect
## Tezlik xiralashuvi: faqat sezilarli bo'lsa ekran nusxasi olinadi (aks holda qatlam yashirin, GPU tejaladi).
func _set_blur(v: float) -> void:
	if fx_mat == null:
		return
	fx_mat.set_shader_parameter("blur", v)
	if _fx_rect != null:
		_fx_rect.visible = v > 0.004 and settings != null and int(settings.data.get("quality", 2)) >= 2
func _post_fx() -> void:
	var l := CanvasLayer.new()
	l.layer = 1
	add_child(l)
	var r := ColorRect.new()
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# v0.9.51: vinyetka ekran nusxasisiz (yengil); tezlik xiralashuvi alohida qatlamda va faqat tez yurganda yoqiladi
	var vr := ColorRect.new()
	vr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vs := Shader.new()
	vs.code = """
shader_type canvas_item;
uniform float vignette = 0.28;
void fragment() {
	vec2 d = UV - vec2(0.5, 0.55);
	float v = smoothstep(0.95, 0.35, length(d * vec2(1.1, 1.0)));
	COLOR = vec4(0.0, 0.0, 0.0, (1.0 - v) * vignette);
}
"""
	var vm := ShaderMaterial.new()
	vm.shader = vs
	vr.material = vm
	l.add_child(vr)
	_fx_rect = r
	r.visible = false
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform sampler2D scr : hint_screen_texture, filter_linear_mipmap;
uniform float blur = 0.0;
uniform float vignette = 0.28;
uniform vec2 center = vec2(0.5, 0.55);
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - center;
	float k = blur * smoothstep(0.08, 0.55, length(d));
	vec3 c = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		c += texture(scr, uv - d * k * float(i) / 8.0).rgb;
	}
	c /= 8.0;
	COLOR = vec4(c, 1.0);
}
"""
	fx_mat = ShaderMaterial.new()
	fx_mat.shader = sh
	r.material = fx_mat
	l.add_child(r)

## Kuchli urilish (96): kamera tebranadi, vaqt bir zum sekinlashadi.
var _shake := 0.0
var _cam_roll := 0.0
var _rev_k := 0.0
var _look_k := 0.0
func _crash_fx(strength: float) -> void:
	_shake = clampf(strength / 20.0, 0.2, 1.0)
	if strength > 14.0 and Engine.time_scale >= 1.0:
		Engine.time_scale = 0.35
		get_tree().create_timer(0.35, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)

## Kamera devor yoki bino orqasiga o'tib ketmasin (177): nurdan to'siqgacha.
var _cam_sphere := SphereShape3D.new()
## Kamera to'sig'i: shar (0.2 m) bilan suriladi, nur yupqa devor chetidan o'tib ketmasin; shar boshidanoq tegsa nurga qaytadi.
func _cam_clip(from: Vector3, to: Vector3, ignore: RID) -> Vector3:
	var space := get_world_3d().direct_space_state
	_cam_sphere.radius = 0.2
	var sp := PhysicsShapeQueryParameters3D.new()
	sp.shape = _cam_sphere
	sp.transform = Transform3D(Basis(), from)
	sp.motion = to - from
	sp.exclude = [ignore]
	var r: PackedFloat32Array = space.cast_motion(sp)
	if r.size() == 2 and r[0] > 0.0:
		return to if r[0] >= 1.0 else from + (to - from) * maxf(0.0, r[0] - 0.02)
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [ignore]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return to
	var hp: Vector3 = hit["position"]
	return hp + (from - hp).normalized() * 0.35

## Chiqishda statik keshlarni bo'shatish (rc 134 "RenderingServer is null" o'rniga toza yopilish).
func _exit_tree() -> void:
	StaticCache.clear_all()

func _notification(what: int) -> void:
	# oyna fokusni yo'qotsa: pauza va ovoz o'chadi (202, 207)
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		AudioServer.set_bus_mute(0, true)
		if booted and running and DisplayServer.get_name() != "headless":
			pause(true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		AudioServer.set_bus_mute(0, false)

var _menu_a := 0.0
func _menu_camera(delta: float) -> void:
	if cinema and cinema.active:
		_env_t -= delta
		if _env_t <= 0.0:
			_env_t = 0.5
			_update_env()
		return
	_menu_a += delta * 0.04
	var c := Vector3(0, 0, 0)
	cam.position = c + Vector3(sin(_menu_a) * 190.0, 70.0, cos(_menu_a) * 190.0)
	cam.look_at(c + Vector3(0, 10, 0), Vector3.UP)
	_env_t -= delta
	if _env_t <= 0.0:
		_env_t = 0.5
		_update_env()

# ---------- sinov rejimlari ----------

## Shisha ekranlar suratlari + matn tekshiruvi (shishadan, ekran chetidan chiqmasin).
## Natija: /tmp/ui_<n>.png va konsolda "UICHECK OK/FAIL".
func _ui_shots() -> void:
	var only := OS.get_environment("UI_ONLY")
	force_new_start = true
	start_game(3, true)
	force_new_start = false
	print("UISHOT started")
	state.tut = 5
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	state.hour = 21.1
	_update_env(true)
	await get_tree().create_timer(3.0).timeout
	state.hour = 8.2
	hud.toast("Onam: Bolam, kelayotganda non olib kel", UI.CYAN)
	state.hour = 10.3
	hud.toast("Missiya: Pasport oling", UI.NEON)
	state.hour = 16.7
	hud.toast("Kundalik sovg'a: +50 000 so'm", UI.GOLD)
	state.hour = 21.1
	_update_env(true)
	Input.action_press("gas")
	await get_tree().create_timer(2.0).timeout
	Input.action_release("gas")
	await get_tree().create_timer(0.5).timeout
	var bad := 0
	var screens := [
		["04_pauza", func(): pause(true)],
		["05_sozlamalar", func(): menus.show_settings()],
		["05_sozlamalar_ovoz", func(): menus._set_switch(1)],
		["03_dialog", func():
			pause(false)
			story.ask([["Botir aka", "Uka, avtomaktabga yoziling. Ertaga soat to'qqizda birinchi dars, kechikmang."]], "Ha, hozir boraman", "Keyinroq (ertaga)", func(_i): pass)
			story._lines.clear()
			story._next()],
		["07_telefon", func():
			story.box.visible = false
			story.dialog_open = false
			menus.toggle_phone()],
		["08_hujjatlar", func():
			if state.id_card.is_empty():
				state.id_card = {"fam": "OLIMOV", "ism": "JASUR", "ota": "ALISHER O'G'LI", "birth": "14.03.2003", "no": "AD 4821733", "pinfl": "3 1403 03 482 0017", "until": "2036"}
			state.passport = true
			state.licence = true
			menus._open_app("docs")],
		["10_missiya_kartasi", func():
			menus.hide_all()
			cinema.mission_card(4, story.MISSIONS[3], ["Avtobozor", "Tanlash", "Savdolashish", "Hujjat", "Haydash"], 500000)],
		["10b_mukofot", func(): cinema.reward_card("Birinchi mashina", 500000, 5)],
		["11_saqlash", func():
			menus.hide_all()
			save_game()
			menus._show("save")],
		["12_tasdiq", func():
			menus._show("slots_new")
			menus._confirm(Lang.t("Bu joyda o'yin bor. Ustidan yozilsinmi?"), func(): pass)],
		["13_uyqu", func():
			pause(false)
			cinema.sleep_card(23.2, 8.0)],
		["14_yangi_kun", func(): state.day = int(state.day) + 1],
		["15_tuman", func(): hud.district_reveal("Shayxontohur")],
		["16_yutuq", func(): hud.achievement_drop("Birinchi ish", "Birinchi pulni halol topdingiz")],
		["17_qongiroq", func(): phone.incoming("Ona", [["Ona", "Bolam, ovqatlandingmi?"]])],
		["18_ob_havo", func():
			phone._decline()
			hud._wx_last = "Ochiq"
			weather.set_weather("Momaqaldiroq")
			hud._weather_check()],
		["19_foto", func():
			weather.set_weather("Ochiq")
			phone.toggle_photo()],
		["20_hamyon", func():
			if phone.photo:
				phone.toggle_photo()
			phone._decline()
			state.sim = true
			for e in [["Oylik: kuryer", 1200000], ["Osh markazi", -45000], ["Benzin AI-92", -180000], ["Taksi buyurtmasi", 65000], ["Kommunal to'lov", -230000], ["Sovg'a: yutuq", 100000]]:
				state.add_money(int(e[1]), String(e[0]))
			menus.toggle_phone()
			menus._open_app("bank")],
		["21_xabarlar", func():
			state.message("Ona", "Bolam, ovqatlandingmi? Kechqurun qo'ng'iroq qil.")
			state.message("Botir aka", "Ertaga soat 9 da avtomaktabda kutaman.")
			menus._phone_app = ""
			menus._open_app("msg")],
		["22_kontaktlar", func():
			menus._phone_app = ""
			menus._open_app("contacts")],
		["23_yutuqlar", func():
			menus._phone_app = ""
			menus._open_app("achv")],
		["24_ovqat", func():
			menus.hide_all()
			menus.open_shop("choyxona")],
		["26_ypx", func():
			menus.hide_all()
			state.sim = true
			econ.receipt(250000, "Tezlik oshirildi: 87 km/soat (60)")
			econ.receipt(150000, "Qizil chiroqqa o'tildi")
			state.unpaid[-1]["disc_until"] = int(state.day) + 7
			menus.toggle_phone()
			menus._open_app("ypx")],
		["25_xabar_kartasi", func():
			menus.hide_all()
			state.message("Mahalla raisi", "Shanba kuni hashar: hovlini birga tozalaymiz.")],
		["27_gildirak", func():
			menus.hide_all()
			radial.open()
			var ev := InputEventMouseMotion.new()
			ev.relative = Vector2(0, -90)
			radial._input(ev)],
		["28_gildirak_yop", func(): radial.close()],
		["06_bosh_menyu", func():
			if phone.photo:
				phone.toggle_photo()
			story.box.visible = false
			story.dialog_open = false
			to_main_menu()],
	]
	for sc in screens:
		if only != "" and not (String(sc[0]) in only):
			continue
		print("UISHOT open ", sc[0])
		sc[1].call()
		await get_tree().create_timer(1.5).timeout
		await _shot("/tmp/ui_%s.png" % sc[0])
		print("UISHOT shot ", sc[0])
		bad += _ui_check(String(sc[0]))
	print("UICHECK ", "OK" if bad == 0 else "FAIL %d" % bad)
	get_tree().quit()

func _ui_check(nm: String) -> int:
	var bad := 0
	var vr := get_viewport().get_visible_rect().grow(-8.0)
	for root in [menus, story.box, cinema, hud, phone]:
		for n in root.find_children("*", "Label", true, false):
			var l := n as Label
			if l.is_visible_in_tree() and l.text.strip_edges() != "":
				var r := l.get_global_rect()
				var tw := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x * l.get_global_transform().get_scale().x
				if l.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER and tw < r.size.x:
					r = Rect2(r.position.x + (r.size.x - tw) / 2.0, r.position.y, tw, r.size.y)
				elif l.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT and tw < r.size.x:
					r.size.x = tw
				if l.modulate.a * (l.get_parent() as CanvasItem).modulate.a > 0.05 and not vr.encloses(r):
					print("UICHECK %s SAFE: %s %s" % [nm, l.text.left(30), r])
					bad += 1
		for n in root.find_children("*", "PanelContainer", true, false):
			if n.has_method("text_inside") and n.is_visible_in_tree():
				for t in n.text_inside():
					print("UICHECK %s GLASS: %s" % [nm, t])
					bad += 1
	return bad

func _shot(path: String) -> void:
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame   # headless: kadr chizilmaydi, testlar rasm siz davom etadi
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)

func _shots() -> void:
	menus.show_main()
	await get_tree().create_timer(1.0).timeout
	await _shot("/tmp/shot_menu.png")
	start_game(3, true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	state.hour = 11.0
	_update_env(true)
	car.reset_to(Vector3(5, 0, -150), 0.0)
	_snap_camera()
	Input.action_press("gas")
	await get_tree().create_timer(1.2).timeout
	Input.action_release("gas")
	await get_tree().create_timer(0.6).timeout
	await _shot("/tmp/shot_drive.png")
	set_waypoint(Vector2(360, 305))
	await get_tree().create_timer(1.0).timeout
	hud.toggle_bigmap()
	await get_tree().create_timer(0.3).timeout
	await _shot("/tmp/shot_map.png")
	hud.toggle_bigmap()
	cam_mode = 2
	car.set_interior(true)
	await get_tree().create_timer(0.5).timeout
	await _shot("/tmp/shot_interior.png")
	cam_mode = 0
	car.set_interior(false)
	_exit_car()
	await get_tree().create_timer(0.8).timeout
	await _shot("/tmp/shot_foot.png")
	_enter_car_mode()
	car.reset_to(Vector3(330, 0, 245), -PI / 2.0)
	_snap_camera()
	await get_tree().create_timer(0.6).timeout
	await _shot("/tmp/shot_chorsu.png")
	menus.toggle_phone()
	await get_tree().create_timer(0.3).timeout
	await _shot("/tmp/shot_phone.png")
	menus.hide_all()
	menus.open_shop("tuning")
	await get_tree().create_timer(0.3).timeout
	await _shot("/tmp/shot_tuning.png")
	menus.hide_all()
	pause(true)
	menus.show_settings()
	await get_tree().create_timer(0.3).timeout
	await _shot("/tmp/shot_settings.png")
	pause(false)
	state.hour = 22.0
	_update_env(true)
	weather.set_weather("Yomg'ir")
	car.reset_to(Vector3(5, 0, -150), 0.0)
	_snap_camera()
	await get_tree().create_timer(1.0).timeout
	await _shot("/tmp/shot_night.png")
	get_tree().quit()

## Chilonzor skrinshotlari: --chilshots
func _chil_shots() -> void:
	start_game(3, true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	free_cam = true
	var views := [
		["aerial", 13.0, Vector3(250, 70, -230), Vector3(370, 0, -380)],
		["street", 11.0, Vector3(252, 1.7, -452), Vector3(330, 8, -470)],
		["yard", 15.0, Vector3(345, 2.2, -335), Vector3(362, 3, -366)],
		["garages", 7.0, Vector3(300, 3.5, -290), Vector3(330, 2, -275)],
		["evening", 17.2, Vector3(470, 30, -470), Vector3(360, 10, -360)],
		["night", 22.0, Vector3(300, 6, -300), Vector3(360, 4, -380)],
	]
	for v in views:
		state.hour = v[1]
		_update_env(true)
		car.reset_to(Vector3(v[2].x, 0, v[2].z) + Vector3(0, 0, 0), 0.0)
		cam.position = v[2]
		cam.look_at(v[3], Vector3.UP)
		cam.fov = 70.0
		city.update_lamps(v[2], max_lights)
		await get_tree().create_timer(1.2).timeout
		await _shot("/tmp/chil_%s.png" % v[0])
	get_tree().quit()

## v0.6 tekshiruvi: sotuvchi, hayvon, kuz, ta'mir.
func _world_shots() -> void:
	start_game(3, true)
	state.tut = 5
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	state.hour = 10.5
	_update_env(true)
	free_cam = true
	var cp: Vector2 = world.carts[0]
	cam.position = Vector3(cp.x - 5, 2.2, cp.y - 6)
	cam.look_at(Vector3(cp.x, 1.2, cp.y), Vector3.UP)
	await get_tree().create_timer(1.0).timeout
	await _shot("/tmp/w_cart.png")
	var a: Node3D = world.animals[0]["node"]
	cam.position = a.position + Vector3(2.5, 1.4, 2.5)
	cam.look_at(a.position + Vector3(0, 0.3, 0), Vector3.UP)
	await get_tree().create_timer(0.3).timeout
	await _shot("/tmp/w_dog.png")
	var wk: Node3D = world.works[0]
	cam.position = wk.position + Vector3(8, 4, 8)
	cam.look_at(wk.position, Vector3.UP)
	await get_tree().create_timer(0.3).timeout
	await _shot("/tmp/w_works.png")
	state.day = 25
	await get_tree().create_timer(0.3).timeout
	cam.position = Vector3(40, 40, -120)
	cam.look_at(Vector3(0, 0, 0), Vector3.UP)
	await get_tree().create_timer(0.6).timeout
	await _shot("/tmp/w_autumn.png")
	free_cam = false
	state.day = 2
	_update_env(true)
	var gp: Vector3 = story._giver_pos()
	car.reset_to(gp + Vector3(6, 0, 6), 0.0)
	_exit_car()
	foot.position = gp + Vector3(0, 0.3, -2.5)
	cam_yaw = 0.0
	_snap_camera()
	await get_tree().create_timer(0.6).timeout
	await _shot("/tmp/w_giver.png")
	story.interact()
	await get_tree().create_timer(0.5).timeout
	await _shot("/tmp/w_dialog.png")
	print("WORLDSHOTS season=", world.season(), " mission=", story.current().get("t", ""))
	get_tree().quit()

## v0.7 tekshiruvi: shahar joylari.
## Intro, missiya kartasi, dialog portreti va mukofot ekrani.
func _intro_shots() -> void:
	start_game(3, true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var marks := [1.2, 7.8, 15.5, 19.5, 22.0, 28.0, 31.5, 37.0]
	if bool(city.get("shx_only")):
		marks = [1.5, 5.5, 9.5, 15.5, 22.0]
	var last := 0.0
	for i in marks.size():
		await get_tree().create_timer(marks[i] - last).timeout
		last = marks[i]
		await _shot("/tmp/intro_%d.png" % i)
	await get_tree().create_timer(3.5).timeout
	await _shot("/tmp/intro_mission.png")
	print("INTRO active=%s mission_job=%s" % [cinema.intro, jobs.active()])
	jobs.stop(false)
	story.say([["Botir aka", "Assalomu alaykum, uka. Jasur seni maqtadi. Bir sinab ko'raylik."]], Callable())
	await get_tree().create_timer(2.0).timeout
	await _shot("/tmp/intro_dialog.png")
	story._next()
	story._finish()
	await get_tree().create_timer(1.8).timeout
	await _shot("/tmp/intro_reward.png")
	print("INTRO mission now=%d" % state.mission)
	get_tree().quit()

## Telefon: bosh ekran, ilova, bildirishnoma, qo'ng'iroq.
func _phone_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.sim = true
	state.hour = 17.5
	_update_env(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await get_tree().create_timer(1.0).timeout
	state.message("Jasur", "Bugun kechqurun Chorsuda osh! Kelasanmi?")
	state.message("Bank", "Hisobingizga 100 000 so'm tushdi")
	menus.toggle_phone()
	await get_tree().create_timer(0.8).timeout
	await _shot("/tmp/phone_home.png")
	menus._open_app("bank")
	await get_tree().create_timer(0.5).timeout
	await _shot("/tmp/phone_bank.png")
	for w in 5:
		state.phone_wall = w
		menus._phone_app = ""
		menus._refresh()
		await get_tree().create_timer(0.3).timeout
		await _shot("/tmp/phone_wall_%d.png" % w)
	menus.hide_all()
	phone.incoming("Botir aka", [["Botir aka", "Uka, ish bor!"]])
	await get_tree().create_timer(0.5).timeout
	await _shot("/tmp/phone_call.png")
	print("PHONE ok")
	get_tree().quit()

## Haqiqiy mashina modellari: har biri yonidan va old tomonidan.
func _car_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 14.0
	_update_env(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	free_cam = true
	for i in 5:
		var spec: Dictionary = CarFactory.SPECS[i]
		var m: Node3D = CarFactory.build(spec)
		add_child(m)
		var p := Vector3(-60 + i * 7.0, 0, -150)
		m.position = p
		print("CAR %s plates=%s len=%s" % [spec["name"], m.get_node("Body").get_child(0).get_meta("plates", []), m.get_node("Body").get_child(0).get_meta("len", 0)])
	await get_tree().create_timer(1.0).timeout
	for i in 5:
		var x := -60 + i * 7.0
		cam.position = Vector3(x + 2.2, 1.3, -150 + 5.0)
		cam.look_at(Vector3(x, 0.7, -150), Vector3.UP)
		await _shot("/tmp/car_%d_f.png" % i)
		cam.position = Vector3(x - 2.2, 1.3, -150 - 5.0)
		cam.look_at(Vector3(x, 0.7, -150), Vector3.UP)
		await _shot("/tmp/car_%d_r.png" % i)
	print("CARS ok")
	get_tree().quit()

## O'yinni avtomatik o'ynab ko'rish: piyodalar, mashinaga o'tirish, tezlikda haydash (3 kamera),
## burilish va qo'l tormozi, missiya nuqtasi (piyoda shart), pauza. Raqamlar konsolga, rasmlar /tmp/pt_*.png.
func _pt_stats(tag: String) -> void:
	print("PT %s fps=%d draws=%d prims=%d objs=%d car_y=%.2f cam_y=%.2f v=%.1f gear=%d rpm=%d scr=%.2f mode=%s" % [tag,
		Engine.get_frames_per_second(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		car.position.y, cam.global_position.y, car.v, radio.eng.gear, int(radio.eng.rpm), radio.eng.screech, mode])

## Kobra modeli: tashqaridan 5 burchak, eshik ochiq, haydash va salon (--kobrashots --tag=new). Rasmlar /tmp/ks_<tag>_*.png
func _kobra_shots() -> void:
	var tag := "x"
	var ci := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tag="):
			tag = a.substr(6)
		if a.begins_with("--car="):
			ci = int(a.substr(6))
	var hr := 15.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hour="):
			hr = float(a.substr(7))     # tungi faralarni tekshirish uchun
	start_game(3, true)
	state.tut = 5
	state.hour = hr
	_update_env(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	car.set_spec(ci, {})
	var p := Vector3(5, 0, -150)
	car.reset_to(p, 0.0)
	_snap_camera()
	await get_tree().create_timer(1.5).timeout
	Input.action_press("gas")
	await get_tree().create_timer(1.6).timeout
	Input.action_release("gas")
	await get_tree().create_timer(0.3).timeout
	await _shot("/tmp/ks_%s_drive.png" % tag)
	Input.action_press("brake")
	await get_tree().create_timer(1.5).timeout
	Input.action_release("brake")
	cam_mode = 2
	car.set_interior(true)
	await get_tree().create_timer(0.8).timeout
	await _shot("/tmp/ks_%s_cabin.png" % tag)
	cam_mode = 0
	car.set_interior(false)
	car.v = 0.0
	car.reset_to(p, 0.0)
	car.show_driver(true)
	free_cam = true
	traffic.visible = false
	await get_tree().create_timer(0.5).timeout
	var views := {"fl": [Vector3(2.7, 1.25, 4.3), Vector3(0, 0.7, 0.2), 50.0], "rl": [Vector3(-2.9, 1.4, -4.5), Vector3(0, 0.7, -0.3), 50.0],
		"side": [Vector3(6.0, 1.0, 0.0), Vector3(0, 0.72, 0.0), 45.0], "front": [Vector3(0.6, 1.0, 5.6), Vector3(0, 0.7, 0), 42.0],
		"rear": [Vector3(-0.6, 1.1, -5.6), Vector3(0, 0.75, 0), 42.0], "close": [Vector3(1.7, 0.95, 3.4), Vector3(0.45, 0.7, 1.8), 50.0]}
	for k in views:
		var v: Array = views[k]
		cam.fov = v[2]
		cam.global_position = car.to_global(v[0])
		cam.look_at(car.to_global(v[1]), Vector3.UP)
		await get_tree().create_timer(0.3).timeout
		await _shot("/tmp/ks_%s_%s.png" % [tag, k])
	var doors: Dictionary = car.model.get_meta("doors", {})
	print("KOBRA wheels=%d doors=%s steer=%s" % [car.model.get_meta("wheels", []).size(), doors.keys(), car.model.has_meta("steer_node")])
	for n in car.model.find_children("*door*", "", true, false):
		print("  node ", n.name, " ", n.get_class())
	if doors.has("door_fl"):
		(doors["door_fl"] as Node3D).rotation.y = -1.05
		(doors["door_rl"] as Node3D).rotation.y = -0.95
		car.show_driver(false)
		cam.fov = 50.0
		cam.global_position = car.to_global(Vector3(3.6, 1.5, 2.2))
		cam.look_at(car.to_global(Vector3(0.3, 0.8, -0.2)), Vector3.UP)
		await get_tree().create_timer(0.3).timeout
		await _shot("/tmp/ks_%s_doors.png" % tag)
	print("KOBRA ok")
	get_tree().quit()

## Yo'l harakati modellari: qatorga qo'yib, yon va old tomondan suratga olinadi.
func _veh_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 11.0
	_update_env(true)
	_exit_car()
	traffic.visible = false
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var base := Vector3(60, 0, City.GL[2] + 3.0)
	var list := []
	for kind in CarFactory.TRAFFIC:
		for e in CarFactory.TRAFFIC[kind]:
			if ResourceLoader.exists("res://assets/vehicles/" + String(e[0]) + ".glb"):
				list.append([kind, e])
	var row := Node3D.new()
	add_child(row)
	var x := 0.0
	var cols := [Color(0.9, 0.9, 0.9), Color(0.6, 0.1, 0.1), Color(0.2, 0.3, 0.6), Color(0.15, 0.15, 0.15)]
	for i in list.size():
		var kind: String = list[i][0]
		var e: Array = list[i][1]
		var m := CarFactory.traffic_model(e[0], float(e[1]), cols[i % 4] if bool(e[2]) else Color(0, 0, 0, 0))
		row.add_child(m)
		var w: float = m.get_meta("W")
		x += w / 2.0 + 1.2
		m.position = base + Vector3(x, 0, 0)
		x += w / 2.0
		print("VEHROW %s %s W=%.2f roof=%.2f" % [kind, e[0], w, float(m.get_meta("roof"))])
	free_cam = true
	foot.position = base + Vector3(0, 0, 30)
	for m in row.get_children():
		(m as Node3D).visible = false
	for m in row.get_children():
		for o in row.get_children():
			(o as Node3D).visible = o == m
		(m as Node3D).position = base + Vector3(0, 0, 30)
		var mp: Vector3 = (m as Node3D).position
		var dd: float = maxf(7.5, float(m.get_meta("L")) * 1.3)
		cam.global_position = mp + Vector3(dd * 0.45, 1.8, dd)
		cam.look_at(mp + Vector3(0, 0.8, 0), Vector3.UP)
		await get_tree().create_timer(0.25).timeout
		await _shot("/tmp/vf_%02d.png" % m.get_index())
	get_tree().quit()

## Chorsu bozori: rastalar va odamlar.
## Yangi yil archasi va muz shaharcha (shahar detali 73) kechqurun.
func _ny_shot() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 19.5
	_update_env(true)
	_exit_car()
	free_cam = true
	var tp := Vector3(0, 0, 44)
	foot.position = tp + Vector3(2.5, 0, -16)
	await get_tree().create_timer(2.0).timeout
	acts.holiday = "Yangi yil"
	acts._build_deco()
	print("NY deco children: ", acts._deco.get_child_count() if acts._deco else -1)
	await get_tree().create_timer(0.5).timeout
	cam.global_position = tp + Vector3(8, 2.4, -34)
	cam.look_at(tp + Vector3(0, 9, 0), Vector3.UP)
	await get_tree().create_timer(0.8).timeout
	await _shot("/tmp/ny_0.png")
	cam.global_position = tp + Vector3(-7, 1.8, -17)
	cam.look_at(tp + Vector3(0, 5, 0), Vector3.UP)
	await get_tree().create_timer(0.5).timeout
	await _shot("/tmp/ny_1.png")
	get_tree().quit()

## Ko'cha manzaralari (36-38, 40): har birini yaqindan suratga oladi -> /tmp/street_<tur>.png
func _street_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 8.0
	_update_env(true)
	_exit_car()
	free_cam = true
	await get_tree().create_timer(2.0).timeout
	street._t = 999.0
	var kinds: Array = ["sweep", "kids", "stool", "courier", "yard", "yard", "yard"]
	if OS.get_environment("STREET_ONLY") != "":
		kinds = Array(OS.get_environment("STREET_ONLY").split(","))
	var shot_i := 0
	for kind in kinds:
		shot_i += 1
		var sc: Dictionary = {}
		for i in 12:
			sc = await street._spawn(kind, foot.global_position)
			if not sc.is_empty():
				break
		if sc.is_empty():
			print("STREETSHOT ", kind, " FAIL")
			continue
		if sc.has("spd"):
			sc["along"] = 6.0
			sc["spd"] = 0.01
		street.scenes.append(sc)
		await get_tree().create_timer(1.2).timeout
		var n: Node3D = sc["node"]
		var tgt := n.global_position
		if kind == "kids":
			tgt = (sc["kids"][0]["node"] as Node3D).global_position
		var f := n.global_transform.basis.z if kind in ["sweep", "stool", "yard"] else Vector3(1, 0, 0)
		if kind in ["courier", "cyclist"]:
			f = n.global_transform.basis.x
		cam.global_position = tgt + f * 5.5 + Vector3(0, 1.7, 0)
		cam.look_at(tgt + Vector3(0, 0.9, 0), Vector3.UP)
		await get_tree().create_timer(0.4).timeout
		await _shot("/tmp/street_%s_%d.png" % [kind, shot_i])
		print("STREETSHOT ", kind, " OK ", tgt)
		for ch in n.get_children():
			if ch.has_meta("ap"):
				print("  anim ", (ch.get_meta("ap") as AnimationPlayer).current_animation, " ", ch.position)
	get_tree().quit()

## Shisha maslahatlari: tezkor g'ildirak, shikastlanish siluyeti, taksi hisoblagichi (/tmp/g2_N.png)
func _glass2_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 17.0
	state.licence = true
	state.car_locked = false
	_update_env(true)
	await get_tree().create_timer(2.5).timeout
	# 1: g'ildirak
	_exit_car()
	await get_tree().create_timer(1.0).timeout
	radial.open()
	await get_tree().create_timer(0.4).timeout
	var ev := InputEventMouseMotion.new()
	ev.relative = Vector2(90, 60)
	radial._input(ev)
	await get_tree().create_timer(0.3).timeout
	await _shot("/tmp/g2_0.png")
	print("G2 radial sel ", radial.sel, " ", radial._items[radial.sel][0], " time_scale ", Engine.time_scale)
	radial.close()
	print("G2 radial closed time_scale ", Engine.time_scale)
	# 2: mashinada shikastlanish
	_try_enter_car(false)
	await get_tree().create_timer(2.0).timeout
	print("G2 mode ", mode)
	car.hit_dir = -car.forward()
	state.health[state.car] = 42.0
	await get_tree().create_timer(0.6).timeout
	await _shot("/tmp/g2_1.png")
	print("G2 dmg visible ", hud.dmg_sil.visible, " zone ", hud.dmg_sil.zone, " tree ", hud.dmg_sil.is_visible_in_tree(), " rect ", hud.dmg_sil.get_global_rect(), " spd ", hud.spd_box.get_global_rect())
	# 3: taksi ishi, yo'lovchi o'tirgan
	state.sim = true
	state.passport = true
	jobs.start("taxi")
	jobs.cur = 1
	await get_tree().create_timer(0.8).timeout
	await _shot("/tmp/g2_2.png")
	print("G2 top ", hud.top_info(), " visible ", hud.top_line.visible)
	get_tree().quit()

## Shisha 3: mahalla obro'si nuqtalari, kasallik yuragi, xotirjam xato, telefondagi kunlik kartalar: /tmp/g3_N.png
func _glass3_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 16.5
	_update_env(true)
	_exit_car()
	await get_tree().create_timer(2.5).timeout
	state.rep = 19
	await get_tree().create_timer(0.5).timeout
	state.rep = 21
	state.sick = 3
	await get_tree().create_timer(0.3).timeout
	hud.toast("Pul yetmaydi: 45 000 so'm kerak", Color(1, 0.4, 0.3))
	await get_tree().create_timer(0.5).timeout
	await _shot("/tmp/g3_0.png")
	print("G3 rep row ", hud.rep_row.visible, " lvl ", hud.RepDots.level(int(state.rep)), " heart ", hud.needs["heart"].visible, " scale ", hud.needs["heart"].scale)
	var ds: Array = econ.ensure_dailies()
	econ.event(String(ds[1]["kind"]), 1)
	print("G3 dailies ", ds.map(func(d): return "%s %d/%d" % [d["kind"], int(d["have"]), int(d["need"])]))
	state.sick = 0
	menus.toggle_phone()
	await get_tree().create_timer(1.2).timeout
	await _shot("/tmp/g3_1.png")
	# saqlash: yot kalit va obyekt e'tiborsiz qoldiriladi
	state.save(9)
	var cf := ConfigFile.new()
	cf.load(state.path(9))
	cf.set_value("g", "evil_key", 5)
	cf.set_value("g", "money", "ko'p")
	cf.save(state.path(9))
	var m0: int = int(state.money)
	state.load_slot(9)
	print("G3 load money kept ", typeof(state.money) == TYPE_INT, " ", int(state.money) == m0, " dailies ", state.dailies.size())
	get_tree().quit()

## Shisha 4: tungi Toshkent ustida mualliflar, DXM navbat tablosi: /tmp/g4_N.png
func _glass4_shots() -> void:
	await get_tree().create_timer(4.0).timeout
	menus._show("credits")
	await get_tree().create_timer(3.0).timeout
	var cr = menus.panel_node
	cr.col.position.y = 300.0
	await get_tree().create_timer(0.3).timeout
	await _shot("/tmp/g4_0.png")
	print("G4 credits hour ", state.hour, " col h ", cr.col.size.y)
	cr._leave()
	await get_tree().create_timer(0.5).timeout
	print("G4 after credits hour ", state.hour, " cur ", menus.cur)
	start_game(3, true)
	state.tut = 5
	state.hour = 11.0
	_update_env(true)
	_exit_car()
	await get_tree().create_timer(2.0).timeout
	interiors.enter("dxm")
	await get_tree().create_timer(2.0).timeout
	interiors.take_ticket()
	interiors.dx["stage"] = "wait"
	interiors._upd_ticket()
	await get_tree().create_timer(0.5).timeout
	await _shot("/tmp/g4_1.png")
	print("G4 ticket ", interiors._tk_mine.text, " now ", interiors._tk_now.text, " note ", interiors._tk_note.text, " vis ", interiors._ticket_l.visible)
	interiors.dx["stage"] = "window"
	interiors._upd_ticket()
	await get_tree().create_timer(0.4).timeout
	await _shot("/tmp/g4_2.png")
	get_tree().quit()

## Shisha 5: kiyib ko'rish xonasi, mini-o'yin halqasi, sotuvchi buyurtma kartalari: /tmp/g5_N.png
func _glass5_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 12.0
	state.money = 900000
	_update_env(true)
	_exit_car()
	await get_tree().create_timer(2.0).timeout
	interiors.enter("kiyim")
	await get_tree().create_timer(2.5).timeout
	var o0 := String(state.look.get("outfit", ""))
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	menus._show("shop_kiyim")
	await get_tree().create_timer(0.6).timeout
	menus._fit_try["outfit"] = "ch33"
	menus._fit_apply()
	menus._refresh()
	await get_tree().create_timer(2.0).timeout
	await _shot("/tmp/g5_0.png")
	print("G5 fit try ", state.look.get("outfit"), " cost ", menus._fit_cost(), " free_cam ", free_cam)
	menus.hide_all()
	await get_tree().create_timer(0.4).timeout
	print("G5 fit closed outfit back ", String(state.look.get("outfit", "")) == o0, " free_cam ", free_cam, " money ", state.money)
	menus._seq_game("Osh damlash", ["Yog'ni qizdirish", "Piyoz qovurish", "Go'sht solish", "Sabzi to'g'rash", "Zirvak qaynatish", "Guruch solish", "Damlash"], 60000)
	menus._seq_i = 3
	menus._refresh()
	await get_tree().create_timer(0.8).timeout
	await _shot("/tmp/g5_1.png")
	menus.hide_all()
	menus._seller_game()
	menus._cust_res = [true, false]
	menus._cust = 2
	menus._refresh()
	await get_tree().create_timer(0.8).timeout
	await _shot("/tmp/g5_2.png")
	get_tree().quit()

## Yo'ldagi yorug' GPS chizig'i (45): mashinada va piyoda, kunduzi va kechasi: /tmp/rl_N.png
func _routeline_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 19.5
	state.licence = true
	state.car_locked = false
	_update_env(true)
	await get_tree().create_timer(2.5).timeout
	var p: Vector3 = car.global_position
	var f: Vector3 = car.forward()
	set_waypoint(Vector2(p.x + f.x * 600.0 + 200.0, p.z + f.z * 600.0))
	await get_tree().create_timer(2.5).timeout
	print("RL route ", route.size(), " vis ", route_line.mi.visible, " mesh ", route_line.mi.mesh != null)
	await _shot("/tmp/rl_0.png")
	state.hour = 12.0
	_update_env(true)
	await get_tree().create_timer(1.0).timeout
	await _shot("/tmp/rl_1.png")
	settings.set_value("route_line", false)
	await get_tree().create_timer(0.6).timeout
	print("RL off vis ", route_line.mi.visible)
	settings.set_value("route_line", true)
	get_tree().quit()

## Sozlamalardagi "oldin / keyin" surgichi: /tmp/ba_0.png
func _ba_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 17.5
	_update_env(true)
	_exit_car()
	await get_tree().create_timer(2.5).timeout
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	pause(true)
	await get_tree().create_timer(0.5).timeout
	menus.show_settings()
	await get_tree().create_timer(0.8).timeout
	var q0 := int(settings.data["quality"])
	await menus._ba_change(func(): settings.set_value("quality", 0 if q0 > 0 else 3))
	await get_tree().create_timer(1.0).timeout
	await _shot("/tmp/ba_0.png")
	print("BA have ", menus._ba_a != null, " ", menus._ba_b != null, " q ", q0, "->", settings.data["quality"], " card ", menus.panel_node.has_meta("ba"))
	settings.set_value("quality", q0)
	get_tree().quit()

## Piyodani turtish (8): yaqin odamga yugurib urilamiz, javobi va jahli chiqishi: /tmp/bump_N.png
func _bump_test() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 11.0
	_update_env(true)
	_exit_car()
	await get_tree().create_timer(3.0).timeout
	var fp: Vector3 = foot.global_position
	var best: Dictionary = {}
	var bd := INF
	for p in peds.peds:
		var n: Node3D = p["node"]
		var d := n.global_position.distance_to(fp)
		if d < bd and p["st"] == "walk":
			bd = d
			best = p
	if best.is_empty():
		print("BUMP RESULT FAIL no ped")
		get_tree().quit()
		return
	var rep0 := int(state.rep)
	var seen: Array = []
	for i in 3:
		best["cool"] = 0.0
		best["st"] = "walk"
		var node: Node3D = best["node"]
		var np := node.global_position
		foot.global_position = np + Vector3(0.5, 0.0, 0.0)
		foot.velocity = Vector3(-4.2, 0.0, 0.0)
		peds._bumped(best, node, np, foot.global_position)
		seen.append("%s/%d" % [best["st"], int(best["bumps"])])
		free_cam = true
		cam.global_position = np + Vector3(2.6, 1.7, 2.6)
		cam.look_at(np + Vector3(0, 1.2, 0))
		await get_tree().create_timer(0.9).timeout
		await _shot("/tmp/bump_%d.png" % i)
	var ok: bool = best["st"] == "react" and int(best["bumps"]) >= 5 and int(state.rep) < rep0
	print("BUMP RESULT ", "OK" if ok else "FAIL", " ", seen, " rep ", rep0, "->", state.rep)
	get_tree().quit()

## Yuklanish ekrani rasmlari (130): HUD siz shahar joylari, har biri o'z vaqtida: /tmp/load_<id>.png
const LOAD_SHOTS := [["kokaldosh", "kaldosh", 18.3, Vector3(38, 12, 30), 9.0], ["imom", "hazrati imom", 10.5, Vector3(-40, 14, 36), 8.0],
	["temur", "amir temur xiyoboni", 18.6, Vector3(34, 34, -40), 4.0], ["taxtapul", "taxtapul", 17.4, Vector3(24, 7, 22), 5.0],
	["chilonzor", "chilonzor-11", 8.2, Vector3(45, 20, 40), 10.0], ["dostlik", "xalqlar do'stligi", 17.8, Vector3(-130, 45, 120), 10.0],
	["chorsu", "#bazaar", 12.5, Vector3(40, 22, 44), 6.0]]
func _load_shots() -> void:
	start_game(3, true)
	state.tut = 5
	if OS.get_environment("PREVIEW") != "":
		settings.data["quality"] = 3
		settings.apply()
	var only := OS.get_environment("LOAD_ONLY")
	for e in LOAD_SHOTS:
		if only != "" and not String(e[0]) in only.split(","):
			continue
		var tgt := Vector2.INF
		if String(e[1]) == "#bazaar" and bazaar:
			var bc: Vector3 = bazaar.C
			tgt = Vector2(bc.x, bc.z)
		elif String(e[1]).begins_with("#"):
			var pv: Vector3 = city.poi_nodes.get(String(e[1]).substr(1), Vector3.ZERO)
			tgt = Vector2(pv.x, pv.z)
		else:
			for l in city.labels:
				if String(l[0]).to_lower().contains(String(e[1])):
					tgt = l[1]
					break
		if tgt == Vector2.INF:
			print("LOAD missing ", e[0])
			continue
		state.hour = float(e[2])
		_update_env(true)
		_place_on_foot(Vector3(tgt.x, 0.3, tgt.y) + Vector3(e[3].x, 0, e[3].z) * 0.6)
		hud.visible = false
		free_cam = true
		var t3 := Vector3(tgt.x, float(e[4]), tgt.y)
		cam.global_position = t3 + Vector3(e[3].x, e[3].y, e[3].z)
		cam.look_at(t3, Vector3.UP)
		cam.reset_physics_interpolation()
		await get_tree().create_timer(6.0).timeout
		await _shot("/tmp/load_%s.png" % e[0])
		print("LOAD shot ", e[0])
	get_tree().quit()

## Ko'cha manzaralari bir necha kadrga yoyib quriladi: har turi baribir to'liq chiqadi.
func _street_spawn_test() -> void:
	start_game(3, true)
	state.tut = 5
	_exit_car()
	await get_tree().create_timer(2.0).timeout
	var ok := 0
	var kinds := ["stool", "kids", "pps", "ypx_post", "sweep", "courier", "taxi_stop", "navruz"]
	for k in kinds:
		var f0 := Engine.get_process_frames()
		var sc: Dictionary = await street._spawn(k, foot.global_position)
		var nf := Engine.get_process_frames() - f0
		var good := not sc.is_empty() and is_instance_valid(sc.get("node"))
		print("STREETSPAWN ", k, " ok=", good, " frames=", nf)
		if good:
			ok += 1
			street.scenes.append(sc)
	print("STREETSPAWN RESULT ", "OK" if ok >= 6 else "FAIL", " ", ok, "/", kinds.size())
	get_tree().quit()

## Katta ishlar (74): obro' yetganda taklif, 4 bosqich, qidiruv, topshirish va mukofot.
func _heist_test() -> void:
	start_game(3, true)
	state.tut = 5
	state.car_locked = false
	await get_tree().create_timer(1.5).timeout
	var none_ok: bool = crime.next_heist(0).is_empty()
	state.gang_rep[String(crime.GANGS[0][1])] = 10
	var h: Array = crime.next_heist(0)
	crime.start_heist(0, h)
	var started: bool = jobs.kind == "heist" and jobs.stages.size() == 4 and bool(jobs.stages[2].get("lose", false))
	var m0: int = int(state.money)
	jobs.cur = 4
	jobs._complete()
	var paid: bool = int(state.money) > m0 and crime.heist_done("ombor") and state.life_path == "street"
	var nxt: Array = crime.next_heist(0)
	print("HEIST none=", none_ok, " start=", started, " paid=", paid, " next=", nxt.size())
	print("HEIST RESULT ", "OK" if none_ok and started and paid and (nxt.size() > 0 and String(nxt[0]) == "karvon") else "FAIL")
	get_tree().quit()

## O'zbekcha va ruscha gaplar (98): tillar ulushi, ruscha odamning hamma gaplari ruscha.
func _tongue_test() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var cnt := {"uz": 0, "ru": 0, "mix": 0}
	var ru_ok := true
	for i in 600:
		var lf: Dictionary = PedLife.roll(rng, i % 3, i % 2 == 0)
		lf["goal"] = "ish"
		cnt[lf["tongue"]] += 1
		if lf["tongue"] == "ru":
			for l in PedLife.lines(lf):
				var t := String(l[1])
				if not (t.contains("а") or t.contains("о") or t.contains("е")):
					ru_ok = false
	print("TONGUE ", cnt, " ru_ok=", ru_ok)
	print("TONGUE RESULT ", "OK" if ru_ok and int(cnt["uz"]) > 380 and int(cnt["ru"]) > 40 and int(cnt["mix"]) > 40 else "FAIL")
	get_tree().quit()

## Ish jadvali (86): ish vaqti, smena eslatmasi, smena bonusi.
func _shift_test() -> void:
	start_game(3, true)
	state.tut = 5
	state.sim = true
	state.car_locked = false
	await get_tree().create_timer(1.5).timeout
	state.hour = 23.0
	jobs.start("delivery")
	var closed_ok: bool = not jobs.active()
	jobs.set_shift("taxi", 0)
	state.hour = 8.0
	var msgs0: int = state.messages.size()
	jobs._shift_tick()
	var warn_ok: bool = state.messages.size() == msgs0 + 1
	jobs._shift_tick()
	warn_ok = warn_ok and state.messages.size() == msgs0 + 1
	var m0: int = int(state.money)
	jobs.kind = "taxi"
	jobs.pay = 100000
	jobs._complete()
	var got: int = int(state.money) - m0
	var bonus_ok: bool = int(state.shift.get("days", 0)) == 1 and int(state.shift.get("done_day", -1)) == int(state.day)
	jobs.stop(true)
	print("SHIFT closed=", closed_ok, " warn=", warn_ok, " got=", got, " bonus=", bonus_ok, " wrap=", jobs.in_hours(2.0, 21, 4), jobs.in_hours(12.0, 21, 4))
	print("SHIFT RESULT ", "OK" if closed_ok and warn_ok and bonus_ok and jobs.in_hours(2.0, 21, 4) and not jobs.in_hours(12.0, 21, 4) else "FAIL")
	get_tree().quit()

## Har harakatga ovoz (97): yangi turkumlar yuklangan, ichkarida pol ovozi, eshik, musht.
func _sfx_test() -> void:
	start_game(3, true)
	state.tut = 5
	await get_tree().create_timer(1.5).timeout
	var need := ["door_open", "door_close", "car_door_open", "car_door_close", "punch", "punch_heavy", "fall", "plate", "cloth",
		"pages", "pot", "creak", "coins", "latch", "meow", "water_loop", "step_wood", "step_carpet", "step_concrete", "step_grass"]
	var miss := []
	for c in need:
		if not snd.has(c):
			miss.append(c)
	var played: bool = snd.play("door_open", -6.0) and snd.at("punch", player_pos(), 0.0)
	_exit_car()
	await get_tree().create_timer(0.5).timeout
	var ok_in: bool = interiors.enter("home")
	await get_tree().create_timer(2.5).timeout
	var cat_in := ""
	if interiors.inside == "home":
		snd._step_d = 10.0
		snd.foot_dist(0.1, false)
		cat_in = "ok"
	interiors.leave_now()
	print("SFX miss=", miss, " played=", played, " home=", ok_in, " ", cat_in)
	print("SFX RESULT ", "OK" if miss.is_empty() and played and cat_in == "ok" else "FAIL")
	get_tree().quit()

## Missiya bahosi (73): toza va tez = 3, qidiruv + shikast = 1; kartochka rasmi.
func _grade_test() -> void:
	start_game(3, true)
	state.tut = 5
	await get_tree().create_timer(2.0).timeout
	story._active_t = "Sinov"
	story._grade_begin({}, 2)
	var g1: Array = story.grade_now()
	police.wanted = 2
	story._grade_tick()
	police.wanted = 0
	state.health[state.car] = float(state.health.get(state.car, 100.0)) - 40.0
	var g2: Array = story.grade_now()
	story._active_t = ""
	var ok: bool = int(g1[0]) == 3 and int(g2[0]) == 1
	print("GRADE g1=", g1[0], " g2=", g2[0])
	cinema.reward_card("Birinchi mashina", 180000, 3, [2, [["clock", "3:12", true], ["cap", "1★", false], ["car", "butun", true]]])
	await get_tree().create_timer(2.6).timeout
	await _shot("/tmp/grade_card.png")
	print("GRADE RESULT ", "OK" if ok else "FAIL")
	get_tree().quit()

## Radio (132) va vaziyatga mos musiqa (133): stansiyalar, jingl, quvish, choyxona.
func _radio_test() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 12.0
	_update_env(true)
	await get_tree().create_timer(2.0).timeout
	var got: Array = []
	for i in 5:
		var nm: String = radio.next_station()
		await get_tree().create_timer(0.6).timeout
		var sp: String = radio.file_player.stream.resource_path.get_file() if radio.file_player.stream else "-"
		got.append("%s:%s:%s" % [nm, sp, radio.file_player.playing])
	print("RADIO stations ", got)
	var st_ok := true
	for g in got.slice(0, 4):
		if not ":true" in g or ":-:" in g:
			st_ok = false
	# jingldan keyin trek
	radio.station = 0
	radio.next_station()
	radio._next_file()
	await get_tree().create_timer(0.3).timeout
	var tr_ok: bool = radio._phase == "track" and radio.file_player.stream.resource_path.contains("radio_fm")
	police.wanted = 3
	await get_tree().create_timer(3.0).timeout
	var chase_ok: bool = radio.chase.playing and radio._chase_v > 0.5
	police.wanted = 0
	police.clear() if police.has_method("clear") else null
	_exit_car()
	await get_tree().create_timer(1.0).timeout
	interiors.instant = true
	var cp: Vector3 = city.poi_nodes.get("choyxona", Vector3.ZERO)
	_place_on_foot(cp + Vector3(1, 0.3, 0))
	await get_tree().create_timer(0.3).timeout
	interiors.enter("choyxona")
	await get_tree().create_timer(2.0).timeout
	var venue_ok: bool = radio.venue.playing and radio._venue_id == "radio_maqom"
	interiors.leave_now()
	await get_tree().create_timer(0.5).timeout
	var amb := []
	for want in ["kaldosh", "chilonzor"]:
		for l in city.labels:
			if String(l[0]).to_lower().contains(want):
				var q: Vector2 = l[1]
				_place_on_foot(Vector3(q.x, 0.3, q.y))
				break
		await get_tree().create_timer(2.5).timeout
		amb.append("%s=%s/%s/%.2f/%.2f" % [want, hud._last_dist, snd.district_kind, snd._amb_want.get("amb_pigeons", 0.0), snd._amb_want.get("amb_yard", 0.0)])
	print("RADIO amb ", amb)
	var amb_ok: bool = String(amb[0]).contains("/old/") and String(amb[1]).contains("/mahalla/")
	var ok: bool = st_ok and tr_ok and chase_ok and venue_ok and amb_ok
	print("RADIO RESULT ", "OK" if ok else "FAIL", " stations ", st_ok, " track ", tr_ok, " chase ", chase_ok, " venue ", venue_ok, " ", radio._venue_id)
	get_tree().quit()

## O'z uyingiz (30): kvartira xonalari, uxlash, ovqat, dush: /tmp/home_N.png
func _home_test() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 19.5
	state.money = 2000000
	state.furniture = ["Divan", "Televizor", "Kompyuter", "Kir yuvish mashinasi"]
	state.pet = "Mushuk"
	state.home_clean = 0.3
	if OS.get_environment("PREVIEW") != "":
		settings.data["quality"] = 3
		settings.apply()
	_update_env(true)
	_exit_car()
	await get_tree().create_timer(2.0).timeout
	var hp: Vector3 = city.poi_nodes["home"]
	_place_on_foot(hp + Vector3(1.0, 0.3, 0))
	await get_tree().create_timer(0.5).timeout
	_check_poi()
	var entered: bool = interiors.enter("home")
	await get_tree().create_timer(1.5).timeout
	var o: Vector3 = interiors.origin
	print("HOME entered ", entered, " inside ", interiors.inside, " spots ", interiors.spots.size(), " seats ", interiors.seats.size())
	await _shot("/tmp/home_0.png")
	var cams := [[Vector3(0.3, 1.65, 0.5), Vector3(-0.2, 1.0, 6.5)], [Vector3(-1.2, 1.7, 1.4), Vector3(-4.6, 0.8, 1.2)],
		[Vector3(-1.2, 1.7, 3.2), Vector3(-4.4, 0.8, 5.6)], [Vector3(1.2, 1.7, 5.9), Vector3(4.2, 0.6, 1.2)],
		[Vector3(-0.4, 1.8, 6.8), Vector3(0.5, 0.5, 10.0)], [Vector3(4.2, 1.8, 7.0), Vector3(-4.0, 0.5, 9.5)]]
	free_cam = true
	for i in cams.size():
		cam.global_position = o + cams[i][0]
		cam.look_at(o + cams[i][1], Vector3.UP)
		cam.reset_physics_interpolation()
		await get_tree().create_timer(0.6).timeout
		await _shot("/tmp/home_%d.png" % (i + 1))
	for c in interiors.ceilings:
		c.visible = false
	cam.global_position = o + Vector3(0, 15.0, 3.0)
	cam.look_at(o + Vector3(0, 0, 5.4), Vector3.UP)
	cam.reset_physics_interpolation()
	await get_tree().create_timer(0.6).timeout
	await _shot("/tmp/home_plan.png")
	for c in interiors.ceilings:
		c.visible = true
	free_cam = false
	# harakatlar: dush, choy, osh (pul), muzlatkich, tozalash, uxlash
	interiors.instant = true
	var HF = interiors.HomeFlat
	var e0: float = state.energy
	await HF._shower()
	var f0 := int(state.fridge)
	await HF._fridge()
	var fridge_ok := int(state.fridge) == f0 - 1
	var m0 := int(state.money)
	await HF._cook()
	menus._seq_done.call()
	menus.hide_all()
	var cook_ok := int(state.money) < m0 and int(state.fridge) >= f0 + 2
	await HF._clean()
	var clean_ok: bool = float(state.home_clean) >= 0.99
	state.hour = 22.0
	var d0 := int(state.day)
	await HF._sleep()
	var sleep_ok: bool = int(state.day) == d0 + 1 and absf(float(state.hour) - 8.0) < 0.01 and float(state.energy) >= 99.0
	interiors.leave_now()
	await get_tree().create_timer(0.5).timeout
	var out_ok: bool = interiors.inside == ""
	var ok: bool = entered and fridge_ok and cook_ok and clean_ok and sleep_ok and out_ok
	print("HOME RESULT ", "OK" if ok else "FAIL", " fridge ", fridge_ok, " cook ", cook_ok, " clean ", clean_ok, " sleep ", sleep_ok, " out ", out_ok, " e ", e0, "->", state.energy)
	get_tree().quit()

## Qo'l jangi (25): bezorilarni yengish, o'tkinchiga hujum, hushdan ketish: /tmp/fight_N.png
func _fight_test() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 22.0
	state.money = 1000000
	_update_env(true)
	_exit_car()
	await get_tree().create_timer(3.0).timeout
	var pp: Vector3 = foot.global_position
	life.no_police = true
	life._spawn_gang(pp)
	var fpos := pp + Vector3(0, 0, 1.2)
	for i in life.gang.size():
		var n: Node3D = life.gang[i]["node"]
		n.global_position = fpos + Vector3((i - 1) * 0.5, 0, i * 0.15)
	foot.facing = 0.0
	free_cam = true
	cam.global_position = pp + Vector3(3.2, 1.9, 0.6)
	cam.look_at(pp + Vector3(0, 1.1, 0.6))
	var rep0 := int(state.rep)
	var hp0: float = state.hp
	for i in life.gang.size():
		for k in 3:
			var n: Node3D = life.gang[i]["node"]
			n.global_position = foot.global_position + Vector3(0, 0, 1.0)
			melee.punch()
			print("FIGHT punch ", i, k, " gs ", life.gang_state, " foes ", melee._foes.map(func(f): return [f["hp"], f["down"]]), " d ", n.global_position.distance_to(foot.global_position), " f ", foot.facing)
			await get_tree().create_timer(0.6).timeout
			if i == 0 and k == 1:
				await _shot("/tmp/fight_0.png")
	await get_tree().create_timer(0.3).timeout
	var won: bool = int(state.stats.get("fights_won", 0)) >= 1 and int(state.rep) >= rep0 + 3
	print("FIGHT gang won ", won, " hp ", hp0, "->", state.hp, " rep ", rep0, "->", state.rep)
	await _shot("/tmp/fight_1.png")
	# o'tkinchiga hujum
	var best: Dictionary = {}
	var bd := INF
	for p in peds.peds:
		var n: Node3D = p["node"]
		var d := n.global_position.distance_to(foot.global_position)
		if d < bd and n.visible and p["st"] == "walk":
			bd = d
			best = p
	var wanted_ok := false
	if not best.is_empty():
		var pn: Node3D = best["node"]
		foot.global_position = pn.global_position + Vector3(0, 0, -1.0)
		foot.facing = 0.0
		melee.punch()
		await get_tree().create_timer(0.6).timeout
		foot.global_position = pn.global_position + Vector3(0, 0, -1.0)
		melee.punch()
		print("FIGHT ped after 2 hits st ", best["st"])
		await get_tree().create_timer(0.4).timeout
		wanted_ok = police.wanted >= 2
		cam.global_position = pn.global_position + Vector3(2.8, 1.7, 1.2)
		cam.look_at(pn.global_position + Vector3(0, 0.6, 0))
		await get_tree().create_timer(0.6).timeout
		await _shot("/tmp/fight_2.png")
		print("FIGHT ped st ", best["st"], " wanted ", police.wanted)
	police.wanted = 0
	# hushdan ketish
	state.hp = 5.0
	var m0 := int(state.money)
	melee._player_hit(9.0, foot.global_position)
	await get_tree().create_timer(3.0).timeout
	var hpos := poi_pos("hospital")
	var near_h := hpos != Vector2.ZERO and Vector2(foot.global_position.x, foot.global_position.z).distance_to(hpos) < 8.0
	var ko_ok: bool = absf(state.hp - 70.0) < 1.0 and int(state.money) < m0
	print("FIGHT ko hp ", state.hp, " money ", m0, "->", state.money, " at hospital ", near_h)
	cam.global_position = foot.global_position + Vector3(3.0, 2.0, 3.0)
	cam.look_at(foot.global_position + Vector3(0, 1, 0))
	await get_tree().create_timer(0.8).timeout
	await _shot("/tmp/fight_3.png")
	state.hp = 20.0
	await get_tree().create_timer(0.5).timeout
	var limp: bool = foot.run_mult < 0.9
	var ok: bool = won and wanted_ok and ko_ok and near_h and limp
	print("FIGHT RESULT ", "OK" if ok else "FAIL", " won ", won, " wanted ", wanted_ok, " ko ", ko_ok, " hosp ", near_h, " limp ", limp)
	get_tree().quit()

## O'ynaladigan qamoqxona (22): kamera, ish, qochish, ushlanish: /tmp/prison_N.png
func _prison_test() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 12.0
	state.money = 1000000
	_update_env(true)
	await get_tree().create_timer(2.0).timeout
	arrest(2)
	await get_tree().create_timer(1.5).timeout
	var cp: Vector3 = prison.cell_pos()
	var in_cell: bool = Vector2(foot.position.x, foot.position.z).distance_to(Vector2(cp.x, cp.z)) < 1.5
	print("PRISON arrested sentence ", in_prison, " in_cell ", in_cell, " built ", prison.built)
	free_cam = true
	cam.global_position = cp + Vector3(1.5, 1.7, 5.5)
	cam.look_at(cp + Vector3(0, 1.0, 0), Vector3.UP)
	await get_tree().create_timer(1.0).timeout
	await _shot("/tmp/prison_0.png")
	# ish
	var b: Vector3 = prison.bench.global_position
	foot.position = b + Vector3(0, 0.3, -1.2)
	await get_tree().physics_frame
	var pr: String = prison.prompt(foot.global_position)
	var s0: float = in_prison
	var w_ok: bool = prison.interact()
	cam.global_position = b + Vector3(-3.5, 2.2, -4.0)
	cam.look_at(b + Vector3(0, 0.9, 0), Vector3.UP)
	await get_tree().create_timer(2.0).timeout
	await _shot("/tmp/prison_1.png")
	await get_tree().create_timer(5.0).timeout
	print("PRISON work prompt '", pr, "' started ", w_ok, " sentence ", s0, " -> ", in_prison)
	var worked: bool = in_prison < s0 - 10.0
	# ushlanish: darvoza ochiq, soqchi yonida
	prison._gate_want = true
	prison._gate_t = 30.0
	prison.gate_open = 1.0
	var gp: Vector3 = prison.global_position + Vector3(0, 0.3, prison.HALF + 5.0)
	var g0: Node3D = prison.guards[0]["node"]
	g0.global_position = gp + Vector3(1.5, -0.3, -1.0)
	var s1: float = in_prison
	foot.position = gp
	await get_tree().create_timer(0.5).timeout
	var caught: bool = in_prison > s1 + 20.0
	print("PRISON caught ", caught, " sentence ", s1, " -> ", in_prison)
	# qochish: soqchilar uzoqda
	for g in prison.guards:
		(g["node"] as Node3D).global_position = prison.global_position + Vector3(-30, 0, -30)
		g["gate"] = true
	cam.global_position = prison.global_position + Vector3(9, 4.5, prison.HALF + 12.0)
	cam.look_at(prison.global_position + Vector3(0, 2.0, prison.HALF), Vector3.UP)
	foot.position = prison.global_position + Vector3(0, 0.3, prison.HALF - 2.0)
	await get_tree().create_timer(1.0).timeout
	await _shot("/tmp/prison_2.png")
	foot.position = gp
	await get_tree().create_timer(0.5).timeout
	var escaped: bool = in_prison <= 0.0 and police.wanted == 3
	print("PRISON escaped ", escaped, " wanted ", police.wanted)
	print("PRISON RESULT ", "OK" if in_cell and worked and caught and escaped else "FAIL")
	police.clear()
	get_tree().quit()

## Yo'l to'sish va vertolyot (19): /tmp/chase_0.png (to'siq), /tmp/chase_1.png (kechasi vertolyot)
func _chase_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 16.5
	_update_env(true)
	await get_tree().create_timer(2.5).timeout
	var pp: Vector3 = player_pos()
	var fw: Vector3 = player_forward()
	police.wanted = 3
	var ok: bool = police.extra.spawn_block(pp, fw)
	print("CHASE block ", ok)
	free_cam = true
	if ok:
		var b: Node3D = police.extra.block
		var bf: Vector3 = b.global_transform.basis.z
		cam.global_position = b.global_position - bf * 22.0 + Vector3(0, 3.2, 0) + b.global_transform.basis.x * 3.0
		cam.look_at(b.global_position + Vector3(0, 0.8, 0), Vector3.UP)
		await get_tree().create_timer(1.5).timeout
		print("CHASE blockpos ", b.global_position, " cam ", cam.global_position, " kids ", b.get_child_count(), " vis ", b.is_visible_in_tree(), " player ", pp)
		await _shot("/tmp/chase_0.png")
	state.hour = 17.2
	_update_env(true)
	police.wanted = 4
	for i in 40:
		await get_tree().process_frame
	police.extra.heli.global_position = pp + Vector3(20, 40, 25)
	await get_tree().create_timer(1.0).timeout
	var hp: Vector3 = police.extra.heli.global_position
	cam.global_position = hp + Vector3(-11, -4, -9)
	cam.look_at(hp, Vector3.UP)
	await get_tree().create_timer(0.6).timeout
	await _shot("/tmp/chase_1.png")
	print("CHASE heli ", police.extra.heli != null, " spot ", police.extra._spot.visible, " pursuers ", police.pursuers.size())
	print("CHASE RESULT ", "OK" if ok and police.extra.heli != null else "FAIL")
	police.clear()
	get_tree().quit()

## Ko'chadagi YPX posti va PPS patruli (18): /tmp/pol_0.png, /tmp/pol_1.png
func _police_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 10.5
	_update_env(true)
	_exit_car()
	free_cam = true
	await get_tree().create_timer(2.5).timeout
	street._t = 999.0
	street.force = {"none": 1}
	var k := 0
	for kind in ["ypx_post", "pps"]:
		var sc: Dictionary = {}
		for i in 12:
			sc = await street._spawn(kind, foot.global_position)
			if not sc.is_empty():
				break
		if sc.is_empty():
			print("POLICE ", kind, " FAIL")
			continue
		street.scenes.append(sc)
		var n: Node3D = sc["node"]
		var tgt: Node3D = sc.get("officer", n.get_child(0))
		var fwd: Vector3 = tgt.global_transform.basis.z
		var sidev := Vector3(fwd.z, 0, -fwd.x)
		var look: Vector3 = tgt.global_position + Vector3(0, 1.1, 0)
		if sc.has("car"):
			var cg: Vector3 = (sc["car"] as Node3D).global_position
			print("POLICE car ", cg, " officer ", tgt.global_position)
			look = (look + cg) * 0.5
			sidev = (cg - tgt.global_position).normalized()
			cam.global_position = look + fwd * 7.0 - sidev * 4.0 + Vector3(0, 1.4, 0)
		else:
			cam.global_position = tgt.global_position + fwd * 4.5 + sidev * 2.0 + Vector3(0, 1.8, 0)
		cam.look_at(look, Vector3.UP)
		await get_tree().create_timer(1.2).timeout
		await _shot("/tmp/pol_%d.png" % k)
		print("POLICE ", kind, " OK at ", n.global_position)
		k += 1
	get_tree().quit()

## Uniformalar (18): YPX, PPS, IIB oldidan va orqasidan: /tmp/uni_0.png, /tmp/uni_1.png
func _uniform_shot() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 11.0
	_update_env(true)
	_exit_car()
	await get_tree().create_timer(2.0).timeout
	var fp: Vector3 = foot.global_position
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ms: Array = []
	for i in 3:
		var lk: Array = Uniforms.look(["ypx", "pps", "iib"][i], rng, i == 1 and false)
		var m := Humanoid.build(lk[0], lk[1], lk[2], lk[3], lk[4])
		add_child(m)
		m.global_position = fp + Vector3(-1.0 + 1.0 * i, 0, 3.4)
		m.rotation.y = PI
		Humanoid.play(m, "M_Idle")
		ms.append(m)
	free_cam = true
	cam.global_position = fp + Vector3(0, 1.5, 1.2)
	cam.look_at(fp + Vector3(0, 1.2, 3.4))
	await get_tree().create_timer(1.5).timeout
	await _shot("/tmp/uni_0.png")
	for m in ms:
		(m as Node3D).rotation.y = 0.0
	await get_tree().create_timer(0.5).timeout
	await _shot("/tmp/uni_1.png")
	get_tree().quit()

## Ro'mol yuzni yopmasligi: /tmp/romol.png
func _romol_shot() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 11.0
	_update_env(true)
	_exit_car()
	await get_tree().create_timer(2.0).timeout
	var fp: Vector3 = foot.global_position
	var fwd := Vector3(0, 0, 1)
	for i in 3:
		var m := Humanoid.build(Color(0.25, 0.4, 0.7), Color(0.2, 0.2, 0.25), Color(0.8, 0.62, 0.48), Color(0.1, 0.07, 0.05), {"female": true, "age": [0, 1, 2][i], "hat": "romol", "hat_col": [Color(0.75, 0.2, 0.3), Color(0.85, 0.6, 0.2), Color(0.9, 0.88, 0.82)][i]})
		add_child(m)
		m.global_position = fp + Vector3(-0.8 + 0.8 * i, 0, 3.0)
		m.rotation.y = PI
	free_cam = true
	cam.global_position = fp + Vector3(0, 1.55, 1.6)
	cam.look_at(fp + Vector3(0, 1.45, 3.0))
	await get_tree().create_timer(1.5).timeout
	await _shot("/tmp/romol.png")
	get_tree().quit()

## O'tkinchining o'z hayoti (9): yaqin odam bilan gaplashish: /tmp/life_N.png
func _life_test() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 8.0
	_update_env(true)
	_exit_car()
	await get_tree().create_timer(3.0).timeout
	var goals := {}
	var jobs := {}
	for q in peds.peds:
		goals[q["life"]["goal"]] = int(goals.get(q["life"]["goal"], 0)) + 1
		jobs[q["life"]["job"]] = int(jobs.get(q["life"]["job"], 0)) + 1
	print("LIFE goals@8 ", goals, " jobs ", jobs)
	var fp: Vector3 = foot.global_position
	var best: Dictionary = {}
	var bd := INF
	for q in peds.peds:
		var d: float = (q["node"] as Node3D).global_position.distance_to(fp)
		if d < bd and q["st"] == "walk":
			bd = d
			best = q
	best["life"]["mood"] = "yaxshi"
	best["life"]["hello"] = "Assalomu alaykum! Yaxshimisiz?"
	best["cool"] = 0.0
	var node: Node3D = best["node"]
	var np := node.global_position
	foot.global_position = np + Vector3(1.0, 0.0, 0.0)
	await get_tree().physics_frame
	var pr: String = peds.prompt(foot.global_position)
	var ok: bool = peds.interact()
	print("LIFE prompt '", pr, "' talk ", ok, " st ", best["st"], " lines ", PedLife.lines(best["life"]))
	print("LIFE char ", node.get_meta("char", "own"))
	free_cam = true
	cam.global_position = np + Vector3(2.2, 1.6, 1.8)
	cam.look_at(np + Vector3(0, 1.3, 0))
	await get_tree().create_timer(2.5).timeout
	await _shot("/tmp/life_0.png")
	var good: bool = ok and best["st"] == "talk" and pr.begins_with("E:") and goals.size() >= 2
	print("LIFE RESULT ", "OK" if good else "FAIL")
	get_tree().quit()

## Bekat tablosi, jadval, bekatdagi taksichi va avtobus (64, 65): /tmp/stop_N.png
## Haqiqiy avtobus (city.buses) bilan to'liq safar: bekatda kutish, chiqish, yo'l kira, manzil bekatida tushish.
func _bus_test() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 9.0
	state.money = 50000
	_exit_car()
	await get_tree().create_timer(2.0).timeout
	var bs = city.get("buses")
	if bs == null or bs.lines.is_empty():
		print("BUSTEST FAIL no buses")
		get_tree().quit()
		return
	var sp := Vector2(foot.global_position.x, foot.global_position.z)
	var near: Array = bs.stops_near(sp, 900.0)
	if near.is_empty():
		print("BUSTEST FAIL no stop near spawn")
		get_tree().quit()
		return
	var stop: Dictionary = near[0]
	foot.global_position = Vector3(stop["p"].x, city.Y_WALK + 0.3, stop["p"].y)
	foot.reset_physics_interpolation()
	var shots := DisplayServer.get_name() != "headless"
	await get_tree().create_timer(0.5).timeout
	print("BUSTEST stop ", stop["name"], " refs ", stop["refs"], " prompt: ", transport.prompt(foot.global_position))
	Engine.time_scale = 4.0
	if shots:
		bs.request_bus(stop["p"], "")   # rasm rejimi sekin: jadval kafolatini kutmaymiz
	# E bosilmaydi: avtobus jadval bo'yicha keladi; eshigi ochilgan avtobus eshigi oldiga boramiz
	var bus: Node3D = null
	var t := 0.0
	while bus == null and t < 150.0:
		await get_tree().create_timer(1.0).timeout
		t += 1.0
		if shots:   # dasturiy render kadri ~2 s, avtobus kadrda 0.3 s dan oshmaydi: simulyatsiyani tezlatamiz
			for k in 8:
				bs._sl_process(0.3)
		foot.global_position = Vector3(stop["p"].x, city.Y_WALK + 0.3, stop["p"].y)
		for b in bs.active:
			if b["state"] == "dwell" and (Vector2(b["node"].global_position.x, b["node"].global_position.z)).distance_to(stop["p"]) < 25.0:
				bus = b["node"]
	print("BUSTEST bus at stop=", bus != null, " after ", t, " s")
	if bus == null:
		print("BUSTEST RESULT FAIL")
		get_tree().quit()
		return
	var bd: Dictionary = bs._dict(bus)
	var door: Node3D = null
	for d in bd["doors"]:
		if float(d[2]) > 0.0:
			door = d[0]
	foot.global_position = door.global_position - bus.global_transform.basis.x.normalized() * 1.4
	foot.global_position.y = city.Y_WALK + 0.3
	# manzil: shu avtobus yo'nalishida 3 bekat keyingi
	var sts: Array = bd["line"]["stops"]
	var dest: Vector2 = sts[mini(int(bd["next"]) + 2, sts.size() - 1)]["p"]
	waypoint = dest
	while float(bd["door"]) < 0.6:
		await get_tree().process_frame
	print("BUSTEST door dist ", door.global_position.distance_to(foot.global_position), " door y ", door.global_position.y)
	if shots:
		Engine.time_scale = 1.0
		free_cam = true
		cam.global_position = foot.global_position + bus.global_transform.basis.x.normalized() * -6.0 + Vector3(0, 2.0, 0) - bus.global_transform.basis.z * 4.0
		cam.look_at(door.global_position + Vector3(0, 1.0, 0), Vector3.UP)
		await get_tree().create_timer(0.3).timeout
		await _shot("/tmp/bus_1_bekat.png")
	var pax := 0
	for sn in bus.find_children("seat_*", "", true, false):
		pax += sn.get_child_count()
	print("BUSTEST pax ", pax, " seats ", bus.find_children("seat_*", "", true, false).size(), " names ", bus.find_children("seat*", "", true, false).slice(0, 3).map(func(x): return x.name))
	print("BUSTEST door prompt: ", transport.prompt(foot.global_position))
	var m0 := int(state.money)
	print("BUSTEST board ", transport.interact(), " riding=", bs.riding != null, " pay_due ", transport._rb_pay, " prompt: ", transport.prompt(foot.global_position))
	transport._pay_bus(true)
	print("BUSTEST paid ", m0 - int(state.money), " msg ", state.messages[0] if state.messages.size() > 0 else "", " top ", hud.top_info())
	if shots:
		free_cam = false
		await get_tree().create_timer(1.5).timeout
		await _shot("/tmp/bus_2_ichida.png")
		free_cam = true
		var ci := bus.find_child("cam_inside", true, false) as Node3D
		cam.global_transform = ci.global_transform
		cam.rotate_object_local(Vector3.UP, -0.6)
		await get_tree().create_timer(0.3).timeout
		await _shot("/tmp/bus_2b_orqa.png")
		free_cam = false
	Engine.time_scale = 4.0
	var alighted := [false, ""]
	bs.player_alighted.connect(func(_p, nm): alighted[0] = true; alighted[1] = nm)
	bs.arrived.connect(func(bb, ap, nm): if bb == bus: print("BUSTEST arrived ", nm, " d_dest ", ap.distance_to(dest), " next=", bs._dict(bus).get("next"), " ride=", bs._ride.get("target", -1)))
	t = 0.0
	var pressed := false
	while not alighted[0] and t < 600.0:
		await get_tree().create_timer(1.0).timeout
		t += 1.0
		if shots:   # dasturiy render kadri ~2 s, avtobus kadrda 0.3 s dan oshmaydi: simulyatsiyani tezlatamiz
			for k in 8:
				bs._sl_process(0.3)
		if shots and bs.riding != null and bs._dict(bus).get("state") == "dwell" and t > 3.0:
			print("BUSTEST shot-mode alight: ", transport.prompt(foot.global_position), " -> ", transport.interact())
			pressed = true
			dest = Vector2(foot.global_position.x, foot.global_position.z)
		if not pressed and bs.riding != null and bs._dict(bus).get("state") == "drive" and transport._next_is_dest(bs, dest):
			pressed = true
			print("BUSTEST stop button state=", bs._dict(bus).get("state"), " next=", bs._dict(bus).get("next"), " prompt: ", transport.prompt(foot.global_position), " -> ", transport.interact(), " ride=", bs._ride.get("target", -1))
	Engine.time_scale = 1.0
	var fp := Vector2(foot.global_position.x, foot.global_position.z)
	print("BUSTEST alighted=", alighted[0], " at ", alighted[1], " dist_to_dest ", fp.distance_to(dest), " visible ", foot.visible, " bus_stat ", state.stats.get("bus", 0))
	if shots:
		await get_tree().create_timer(0.5).timeout
		free_cam = true
		cam.global_position = foot.global_position + Vector3(4, 2.2, 4)
		cam.look_at(foot.global_position + Vector3(0, 1.0, 0), Vector3.UP)
		await get_tree().create_timer(0.3).timeout
		await _shot("/tmp/bus_3_tushdi.png")
	print("BUSTEST RESULT ", "OK" if pressed and alighted[0] and fp.distance_to(dest) < 60.0 and m0 - int(state.money) == 2000 else "FAIL")
	get_tree().quit()

## Yoqilg'i shoxobchalari testi: qurilishi, kolonkaga to'xtash, buyurtma, kassa, quyish (1084, 1085).
## Avariya sahnasi sinovi: trafik mashinasi oldida turib "urilish", YPX, sxema, hukm (aybdor va aybsiz).
func _crash_test() -> void:
	start_game(3, true)
	state.tut = 5
	state.money = 3000000
	_update_env(true)
	await get_tree().create_timer(4.0).timeout
	var shots := DisplayServer.get_name() != "headless"
	for case in ["front", "rear"]:
		var c: Dictionary = {}
		for k in 200:
			for t in traffic.cars:
				var n: Node3D = t["node"]
				if String(t["extra"]) == "" and n.visible and n.global_position.distance_to(player_pos()) < 120.0:
					c = t
					break
			if not c.is_empty():
				break
			await get_tree().process_frame
		if c.is_empty():
			print("CRASH no traffic car")
			break
		var on: Node3D = c["node"]
		var fw: Vector3 = on.global_transform.basis.z
		car.reset_to(on.global_position - fw * 5.0, atan2(fw.x, fw.z))
		if case == "rear":
			car.reset_to(on.global_position + fw * 5.0, atan2(-fw.x, -fw.z))
		if mode == "foot":   # oldingi holatdan piyoda qolgan: yangi joydan uzoqda "qochish" bo'lib ketmasin
			_place_on_foot(car.global_position + car.global_transform.basis.x * 2.2 + Vector3(0, 0.3, 0))
		var m0: int = int(state.money)
		var u0: int = state.unpaid.size()
		crash.start(c, 15.0, case)
		await get_tree().create_timer(1.0).timeout
		var moved: float = on.global_position.distance_to(crash.spot)
		_exit_car()
		await get_tree().create_timer(0.6).timeout
		_place_on_foot(crash.driver.global_position + (car.global_position - crash.driver.global_position).normalized() * 1.5 + Vector3(0, 0.3, 0))
		await get_tree().process_frame
		print("CRASH %s stage=%s prompt=%s info=%s" % [case, crash.stage, crash.prompt(player_pos()), crash.info()])
		crash._call_ypx()
		crash._t = crash.POLICE_WAIT - 1.0
		await get_tree().create_timer(13.5).timeout
		if shots:
			free_cam = true
			cam.global_position = crash.spot + Vector3(7, 4.5, 7)
			cam.look_at(crash.spot, Vector3.UP)
			cam.reset_physics_interpolation()
			await get_tree().create_timer(1.0).timeout
			await _shot("/tmp/crash_%s.png" % case)
			free_cam = false
		await get_tree().create_timer(10.0).timeout
		print("CRASH %s stage=%s held_d=%.2f money=%d unpaid+%d msg=%s" % [case, crash.stage, moved, int(state.money) - m0, state.unpaid.size() - u0, state.messages[0]["text"]])
		if crash.active():
			crash._finish()
		await get_tree().create_timer(2.0).timeout
	print("CRASH DONE")
	get_tree().quit()

func _impound_test() -> void:
	start_game(3, true)
	state.tut = 5
	state.money = 3000000
	state.licence = true
	await get_tree().create_timer(3.0).timeout
	state.impounded = true
	state.impound_permit = false
	state.impound_day = int(state.day) - 2
	car.reset_to(impound_pos(), 0.0)
	_place_on_foot(impound_pos() + Vector3(0, 0.5, 0))
	for k in 300:
		if impound.lot != null:
			break
		await get_tree().process_frame
	if impound.lot == null:
		print("IMPOUND no lot")
		get_tree().quit()
		return
	impound.place_car()   # main.arrest bilan bir xil yo'l
	await get_tree().create_timer(1.0).timeout
	print("IMPOUND lot=%s car_d=%.1f" % [impound.lot.global_position, car.global_position.distance_to(impound._slot.origin)])
	_place_on_foot(impound._window + Vector3(0, 0.3, 0))
	await get_tree().create_timer(0.5).timeout
	var p1: String = impound.prompt(player_pos())
	impound.interact()
	var still := bool(state.impounded)
	state.impound_permit = true   # IIB bo'limidagi to'lov (service_flows) natijasi
	var p2: String = impound.prompt(player_pos())
	var m0 := int(state.money)
	var opened: bool = impound.interact() and story.dialog_open
	var ok: bool = impound.release(int(econ.price(impound.STORE_DAY)) * 2, 2)
	if DisplayServer.get_name() != "headless":
		free_cam = true
		cam.global_position = impound.lot.to_global(Vector3(16, 9, 18))
		cam.look_at(impound.lot.global_position, Vector3.UP)
		cam.reset_physics_interpolation()
		await get_tree().create_timer(2.5).timeout
		await _shot("/tmp/impound_1.png")
		cam.global_position = impound._window + Vector3(-4, 1.7, 3)
		cam.look_at(impound._window + Vector3(0, 1.2, 0), Vector3.UP)
		cam.reset_physics_interpolation()
		await get_tree().create_timer(1.0).timeout
		await _shot("/tmp/impound_2.png")
	print("IMPOUND p1=%s still=%s p2=%s dialog=%s ok=%s impounded=%s paid=%d" % [p1, still, p2, opened, ok, state.impounded, m0 - int(state.money)])
	print("IMPOUND DONE")
	get_tree().quit()

func _fuel_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = float(OS.get_environment("FUEL_HOUR")) if OS.get_environment("FUEL_HOUR") != "" else 11.0
	state.money = 3000000
	_update_env(true)
	await get_tree().create_timer(3.0).timeout
	for i in 20:
		if fuel_st.stations.size() >= 2:
			break
		await get_tree().process_frame
	print("FUEL stations=", fuel_st.stations.size())
	free_cam = true
	for s in fuel_st.stations:
		var id: String = s["id"]
		var root: Node3D = s["root"]
		var lane: Vector3 = s["lanes"][1]
		state.fuel[state.car] = 6.0
		car.reset_to(lane, root.rotation.y + PI)   # kolonka yonida, yo'ldan kirib kelgandek
		await get_tree().create_timer(1.0).timeout
		if s["gas"]:
			_exit_car()
			await get_tree().create_timer(0.5).timeout
		var b := root.global_transform.basis
		cam.global_position = root.global_position + b.z * 17.0 + b.x * 6.0 + Vector3(0, 13.0, 0)
		cam.look_at(root.global_position + Vector3(0, 2.0, 0), Vector3.UP)
		await get_tree().create_timer(0.5).timeout
		await _shot("/tmp/fuel_%s_0.png" % id)
		print("FUEL %s prompt=%s parts=%s lane=%d mode=%s" % [id, fuel_st.prompt(player_pos()), state.parts.get(state.car, {}).keys(), fuel_st._lane_of(s), mode])
		fuel_st.job = {"st": s, "lane": fuel_st._lane_of(s), "state": "order"}
		await fuel_st._walk(s, s["lanes"][fuel_st.job["lane"]])
		fuel_st.job.merge({"grade": "Metan" if s["gas"] else "AI-92", "litres": 20.0, "sum": 20 * (fuel_st._price_m() if s["gas"] else fuel_st._price_g("AI-92")), "state": "pay"}, true)
		cam.global_position = lane + b.z * 5.0 + b.x * 3.5 + Vector3(0, 1.7, 0)
		cam.look_at(lane + Vector3(0, 1.1, 0), Vector3.UP)
		await get_tree().create_timer(0.4).timeout
		await _shot("/tmp/fuel_%s_1.png" % id)
		if mode == "car":
			_exit_car()
		_place_on_foot(s["kiosk"] + Vector3(0, 0.3, 0))
		await get_tree().create_timer(0.3).timeout
		print("FUEL %s kiosk prompt=%s job=%s lane=%d d=%.2f mode=%s" % [id, fuel_st.prompt(player_pos()), fuel_st.job.get("state", "-"), fuel_st._lane_of(s), player_pos().distance_to(s["kiosk"]), mode])
		var m0: int = state.money
		fuel_st.interact()
		await get_tree().create_timer(8.0).timeout
		var kp: Vector3 = s["kiosk"]
		cam.global_position = kp + b.z * 4.0 + b.x * 2.0 + Vector3(0, 1.8, 0)
		cam.look_at(kp + Vector3(0, 1.4, 0), Vector3.UP)
		await get_tree().create_timer(0.4).timeout
		await _shot("/tmp/fuel_%s_2.png" % id)
		await get_tree().create_timer(6.0).timeout
		print("FUEL %s paid=%d fuel=%.1f job=%s msg=%s" % [id, m0 - int(state.money), cur_fuel(), fuel_st.job.get("state", "done"), state.messages.back() if state.messages.size() > 0 else ""])
	get_tree().quit()

func _stop_shots() -> void:
	var only_taxi := OS.get_environment("STOP_ONLY") == "taxi"
	start_game(3, true)
	state.tut = 5
	state.hour = 8.2
	state.money = 300000
	_update_env(true)
	_exit_car()
	free_cam = true
	await get_tree().create_timer(2.0).timeout
	var pp := Vector2(foot.global_position.x, foot.global_position.z)
	var best := Vector2.ZERO
	var bd := INF
	for st in city.doc["stations"]:
		if st["kind"] != "bus":
			continue
		var p := Vector2(st["p"][0], st["p"][1])
		if p.distance_to(pp) < bd:
			bd = p.distance_to(pp)
			best = p
	var xf: Transform3D = tablo._place(best)
	foot.global_position = xf.origin + xf.basis.z * 1.5 + Vector3(0, 0.3, 0)
	tablo._t = 0.0
	await get_tree().create_timer(2.5).timeout
	print("STOP boards: ", tablo.boards.size(), " next route: ", tablo.next_route(best))
	for k in tablo.boards:
		print("  tablo: ", (tablo.boards[k]["rows"] as Label3D).text.replace("\n", " | "))
	var o := xf.origin
	var bz := xf.basis.z
	var bx := xf.basis.x
	cam.global_position = o + bz * 4.2 + bx * -1.2 + Vector3(0, 1.8, 0)
	cam.look_at(o + bx * -1.2 + bz * 0.9 + Vector3(0, 2.1, 0), Vector3.UP)
	await get_tree().create_timer(0.4).timeout
	await _shot("/tmp/stop_0.png")
	cam.global_position = o + bz * 0.6 + bx * 1.55 + Vector3(0, 1.5, 0)
	cam.look_at(o + bx * 1.55 + bz * -0.74 + Vector3(0, 1.45, 0), Vector3.UP)
	await get_tree().create_timer(0.3).timeout
	await _shot("/tmp/stop_1.png")
	# taksichi
	street._t = 999.0
	street.force = {"none": 1}
	var sc: Dictionary = {}
	for i in 10:
		sc = await street._spawn("taxi_stop", foot.global_position)
		if not sc.is_empty():
			break
	if sc.is_empty():
		print("STOP taxi FAIL")
	else:
		street.scenes.append(sc)
		await get_tree().create_timer(1.0).timeout
		var dv: Node3D = sc["driver"]
		var n: Node3D = sc["node"]
		cam.global_position = dv.global_position + n.global_transform.basis.z * -3.5 + n.global_transform.basis.x * -2.5 + Vector3(0, 1.7, 0)
		cam.look_at(dv.global_position + Vector3(0, 1.1, 0), Vector3.UP)
		await get_tree().create_timer(0.4).timeout
		await _shot("/tmp/stop_2.png")
		foot.global_position = dv.global_position + n.global_transform.basis.x * -1.5 + Vector3(0, 0.3, 0)
		await get_tree().create_timer(0.3).timeout
		print("STOP taxi prompt: ", street.prompt(foot.global_position))
		for ch in n.get_children():
			if ch is AnimatableBody3D:
				for c2 in ch.get_children():
					print("  taxi part ", c2.name, " ", (c2 as Node3D).global_position if c2 is Node3D else "")
		var dst: Array = street._taxi_dest()
		var m0 := int(state.money)
		street._taxi_go(sc, dst, 20000, 2.0)
		await get_tree().create_timer(1.5).timeout
		print("STOP taxi paid ", m0 - int(state.money), " to ", dst, " now at ", foot.global_position)
	# avtobus
	foot.global_position = xf.origin + xf.basis.z * 0.5 + Vector3(0, 0.3, 0)
	transport._bus_stop = best
	await get_tree().create_timer(0.5).timeout
	print("STOP bus prompt: ", transport.prompt(foot.global_position))
	transport.interact()
	transport._bus_t = 0.05
	await get_tree().create_timer(1.0).timeout
	print("STOP bus spawned: ", transport._bus != null)
	if transport._bus:
		var nr0: Dictionary = transport._bus_road(best)
		print("STOP bus at ", transport._bus.global_position, " shelter ", xf.origin, " road pt ", nr0.get("point"), " off ", nr0.get("off"), " cw ", city.graph.carriage_width(int(nr0["edge"])), " best ", best, " stop ", transport._bus_stop)
	if transport._bus:
		var b: Node3D = transport._bus
		cam.global_position = o + bz * -1.0 + bx * 9.0 + Vector3(0, 2.6, 0)
		cam.look_at(b.global_position + Vector3(0, 1.4, 0), Vector3.UP)
		await get_tree().create_timer(0.4).timeout
		await _shot("/tmp/stop_3.png")
	get_tree().quit()

## Bayram/to'y manzaralari (39, 71, 72, 74, 75): suratlar /tmp/fest_<tur>.png
func _fest_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 10.0
	state.money = 200000
	_update_env(true)
	_exit_car()
	free_cam = true
	await get_tree().create_timer(2.0).timeout
	street._t = 999.0
	street.force = {"none": 1}
	var hours := {"hayit": 10.0, "hayit_door": 11.0, "fans": 17.5, "navruz": 20.5, "street_toy": 20.0, "motorcade": 16.0}
	var only := OS.get_environment("FEST_ONLY")
	for kind in ["hayit", "hayit_door", "fans", "navruz", "street_toy", "motorcade"]:
		if only != "" and not (kind in only.split(",")):
			continue
		state.hour = hours[kind]
		_update_env(true)
		var sc: Dictionary = {}
		for i in 14:
			sc = await street._spawn(kind, foot.global_position)
			if not sc.is_empty():
				break
		if sc.is_empty():
			print("FESTSHOT ", kind, " FAIL")
			continue
		if sc.has("kids"):
			sc["along"] = 6.0
			sc["spd"] = 0.01
		street.scenes.append(sc)
		if kind == "motorcade":
			for k in 30:
				street._motor_step(sc, 0.05)
			sc["spd"] = 0.01
		await get_tree().create_timer(1.2).timeout
		var n: Node3D = sc["node"]
		var tgt := n.global_position
		var f := n.global_transform.basis.z
		var dist := 6.5
		if sc.has("kids"):
			var k0: Node3D = sc["kids"][0]["node"]
			tgt = k0.global_position
			f = k0.global_transform.basis.z + k0.global_transform.basis.x * 0.7
		elif kind == "motorcade":
			var c1: Node3D = sc["cars"][0]["node"]
			tgt = c1.global_position
			f = c1.global_transform.basis.z * 1.0 + c1.global_transform.basis.x * 0.35
			dist = 12.0
		elif kind == "street_toy":
			tgt = n.global_position + n.global_transform.basis.z * 2.6
			f = n.global_transform.basis.z + n.global_transform.basis.x * 0.5
			dist = 9.0
		elif kind == "navruz":
			f = n.global_transform.basis.z + n.global_transform.basis.x * 0.4
			dist = 7.5
		cam.global_position = tgt + f.normalized() * dist + Vector3(0, 2.2, 0)
		cam.look_at(tgt + Vector3(0, 1.0, 0), Vector3.UP)
		await get_tree().create_timer(0.5).timeout
		await _shot("/tmp/fest_%s.png" % kind)
		print("FESTSHOT ", kind, " OK ", tgt)
		if kind == "hayit":
			var k0: Node3D = sc["kids"][0]["node"]
			foot.global_position = k0.global_position + Vector3(1.5, 0.3, 0)
			await get_tree().create_timer(0.3).timeout
			var m0: int = state.money
			print("FEST hayit prompt: ", street.prompt(foot.global_position))
			print("FEST hayit give: ", street.interact(), " paid ", m0 - int(state.money), " again: '", street.prompt(foot.global_position), "'")
		n.queue_free()
		street.scenes.erase(sc)
	# mahalla hovlisidagi Navro'z sumalagi va o'yinlar
	if only == "" or "yard" in only:
		state.hour = 20.0
		_update_env(true)
		acts.event = "sumalak"
		acts._build_event()
		await get_tree().create_timer(1.0).timeout
		var y: Vector3 = acts._yard()
		cam.global_position = y + Vector3(2.0, 3.2, 12.0)
		cam.look_at(y + Vector3(0, 1.0, 2.0), Vector3.UP)
		await get_tree().create_timer(0.5).timeout
		await _shot("/tmp/fest_yard.png")
		print("FESTSHOT yard OK visible=", acts._event_node.visible, " snd=", acts._event_snd != null)
	get_tree().quit()

## Metro bekati: kirish, to'lov, eskalator, platforma, poyezd, vagon, boshqa bekatda chiqish.
## Suratlar /tmp/metro_N.png
func _metro_test() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 9.0
	state.money = 100000
	_update_env(true)
	_exit_car()
	await get_tree().create_timer(2.0).timeout
	var mt: Array = city.metro[0]
	var want := OS.get_environment("METRO_START")   # masalan "Paxtakor": boshqa bekat rasmlari uchun
	for m in city.metro:
		if want != "" and String(m[0]).findn(want) >= 0:
			mt = m
	foot.position = Vector3(mt[1].x + 1.0, 0.3, mt[1].y + 1.0)
	await get_tree().create_timer(0.5).timeout
	print("METRO prompt: ", transport.prompt(foot.position))
	interiors.instant = true
	print("METRO enter: ", transport.interact(), " inside=", interiors.inside)
	await get_tree().create_timer(1.0).timeout
	var o: Vector3 = interiors.origin
	var M = interiors.metro
	var cams := []
	free_cam = true
	cam.global_position = o + Vector3(4, 2.0, 1.0)
	cam.look_at(o + Vector3(0, 1.2, 12), Vector3.UP)
	await _shot("/tmp/metro_0.png")
	foot.position = o + Vector3(0, 0.12, 10.6)
	await get_tree().create_timer(0.3).timeout
	print("METRO hall prompt: ", interiors.prompt())
	var m0: int = state.money
	interiors.interact()
	print("METRO paid: ", m0 - int(state.money), " stage ", M.stage)
	foot.position = o + Vector3(0, 0.12, 15.0)
	await get_tree().create_timer(0.3).timeout
	print("METRO esc prompt: ", interiors.prompt())
	interiors.interact()
	cam.global_position = o + Vector3(3.5, -2.0, 22.0)
	cam.look_at(o + Vector3(0, -6, 32), Vector3.UP)
	await get_tree().create_timer(0.1).timeout
	await _shot("/tmp/metro_1.png")
	await get_tree().create_timer(1.0).timeout
	print("METRO after esc stage ", M.stage, " foot ", foot.position - o)
	foot.position = o + Vector3(0, -9.88, 44.0)
	await get_tree().create_timer(0.3).timeout
	print("METRO plat prompt: ", interiors.prompt())
	cam.global_position = o + Vector3(2.0, -8.0, 42.0)
	cam.look_at(o + Vector3(0, -8.5, 80), Vector3.UP)
	await _shot("/tmp/metro_2.png")
	var di := 5 if city.metro.size() > 5 else 1
	if OS.get_environment("METRO_DEST") != "":
		di = M.idx_of(OS.get_environment("METRO_DEST"))
	M._wait_train(di)
	print("METRO to ", M.name_of(di), " via-dest ", M.name_of(M.dest), " final ", M._final)
	await get_tree().create_timer(0.9).timeout
	cam.global_position = o + Vector3(-3.0, -7.8, 60.0)
	cam.look_at(o + Vector3(7.5, -9.0, 80), Vector3.UP)
	await get_tree().create_timer(0.25).timeout
	await _shot("/tmp/metro_3.png")
	for k in 60:
		await get_tree().create_timer(0.2).timeout
		M = interiors.metro    # o'tish yo'lagidan keyin bekat qayta quriladi
		if M.stage == "ride":
			M._t = 4.0
			break
	print("METRO stage ", M.stage, " at ", M.name_of(M.here))
	cam.global_position = o + Vector3(40.0, -8.3, -7.5)
	cam.look_at(o + Vector3(40.0, -9.0, 4.0), Vector3.UP)
	await get_tree().create_timer(0.2).timeout
	await _shot("/tmp/metro_4.png")
	for k in 30:
		await get_tree().create_timer(0.2).timeout
		if interiors.metro and interiors.metro.stage == "arrived":
			break
	print("METRO arrived at ", interiors.metro.name_of(interiors.metro.here) if interiors.metro else "?", " stage ", interiors.metro.stage if interiors.metro else "-")
	if interiors.metro and interiors.metro.stage == "transfer":
		var mx: int = state.money
		print("METRO transfer prompt: ", interiors.metro._plat_prompt() if interiors.metro.has_method("_plat_prompt") else "")
		interiors.metro._transfer()
		for k in 120:
			await get_tree().create_timer(0.2).timeout
			var M2 = interiors.metro
			if M2.stage == "ride":
				M2._t = minf(M2._t, 1.0)
			if M2.stage == "arrived":
				break
		print("METRO after transfer at ", interiors.metro.name_of(interiors.metro.here), " stage ", interiors.metro.stage, " paid again ", mx - int(state.money))
	o = interiors.origin
	cam.global_position = o + Vector3(-2.5, -8.0, 50.0)
	cam.look_at(o + Vector3(2, -8.8, 85), Vector3.UP)
	await get_tree().create_timer(0.3).timeout
	await _shot("/tmp/metro_5.png")
	foot.position = o + Vector3(0, -9.88, 44.0)
	await get_tree().create_timer(0.2).timeout
	print("METRO up prompt: ", interiors.prompt())
	interiors.interact()
	await get_tree().create_timer(1.0).timeout
	foot.position = o + Vector3(0, 0.12, 2.2)
	await get_tree().create_timer(0.2).timeout
	print("METRO exit prompt: ", interiors.prompt(), " stage ", interiors.metro.stage)
	interiors.interact()
	await get_tree().create_timer(1.0).timeout
	print("METRO out inside='", interiors.inside, "' pos ", foot.position)
	print("METROTEST DONE")
	get_tree().quit()

## Bozorda savdolashish (57) va somsa navbati (59) tekshiruvi; /tmp/haggle_0.png, /tmp/queue_0.png
func _haggle_test() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 12.5
	state.money = 500000
	_update_env(true)
	_exit_car()
	await get_tree().create_timer(2.0).timeout
	var st: Dictionary = bazaar.stalls[0]
	var r: Node3D = st["root"]
	foot.global_position = r.global_transform * Vector3(0, 0, 1.5)
	await get_tree().create_timer(1.0).timeout
	print("HAGGLE prompt: ", bazaar.prompt(foot.global_position))
	var m0: int = state.money
	print("HAGGLE start: ", bazaar.interact())
	for step in 3:
		for k in 40:
			await get_tree().process_frame
			if story.choice_box.get_child_count() > 0:
				break
			if k % 5 == 4:
				story._next()
		print("HAGGLE price: ", bazaar._haggle.get("price"), " tries ", bazaar._haggle.get("tries"))
		if step == 0:
			await get_tree().create_timer(0.6).timeout
			await _shot("/tmp/haggle_0.png")
		var idx := 0 if step < 2 else 1
		if story.choice_box.get_child_count() > idx:
			(story.choice_box.get_child(idx) as BaseButton).pressed.emit()
		await get_tree().create_timer(0.3).timeout
	print("HAGGLE paid: ", m0 - int(state.money))
	# somsa navbati
	if not world.carts.is_empty():
		var c: Vector2 = world.carts[0]
		foot.global_position = Vector3(c.x, 0, c.y + 2.4)
		await get_tree().create_timer(2.6).timeout
		print("QUEUE len: ", world._queues.get(0, {}).get("nodes", []).size(), " prompt busy ", world.cart_queue_busy(foot.global_position))
		print("QUEUE join: ", world.interact())
		free_cam = true
		cam.global_position = Vector3(c.x + 5, 1.8, c.y + 4)
		cam.look_at(Vector3(c.x, 1.0, c.y + 1.5), Vector3.UP)
		await get_tree().create_timer(0.5).timeout
		await _shot("/tmp/queue_0.png")
		for k in 30:
			await get_tree().create_timer(1.0).timeout
			if menus.any_open():
				break
		print("QUEUE shop open: ", menus.any_open())
	print("HAGGLETEST DONE")
	get_tree().quit()

func _bazaar_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 10.0
	_update_env(true)
	_exit_car()
	free_cam = true
	var c: Vector3 = bazaar.C
	var views := [[Vector3(0, 2.0, 66), Vector3(0, 1.2, 50)], [Vector3(40, 1.7, 40), Vector3(33, 1.0, 33)], [Vector3(-46, 1.7, 30), Vector3(-42, 1.1, 20)], [Vector3(0, 30, 110), Vector3(0, 6, 30)]]
	# ziravor rastasi yaqindan (15-burchak: 337.5 daraja)
	var sa := TAU * 15.0 / 16.0
	var so := Vector3(cos(sa), 0, sin(sa))
	views.push_front([so * 58.6 + Vector3(0, 1.9, 0) + Vector3(-so.z, 0, so.x) * 1.5, so * 52.9 + Vector3(0, 1.0, 0)])
	var k := 0
	var hr := float(OS.get_environment("BAZ_HOUR")) if OS.get_environment("BAZ_HOUR") != "" else 10.0
	state.hour = hr
	_update_env(true)
	for v in views:
		foot.position = c + Vector3(v[0].x, 0, v[0].z) * 0.75
		await get_tree().create_timer(1.5).timeout
		foot.position = c + Vector3(v[1].x, 0, v[1].z) + Vector3(0, 0, -9)
		cam.global_position = c + v[0]
		cam.look_at(c + v[1], Vector3.UP)
		await get_tree().create_timer(0.5).timeout
		await _shot("/tmp/bazaar_%d.png" % k)
		k += 1
	# tarozi yaqindan: birinchi tarozili rasta, vazn yozuvi bilan
	for st_d in bazaar.stalls:
		var sl = st_d.get("scale")
		if sl == null or not is_instance_valid(sl):
			continue
		sl.text = "1.05"
		var sp: Vector3 = (sl as Node3D).global_position
		var fw: Vector3 = (sl as Node3D).global_transform.basis.z
		foot.position = sp + fw * 4.0
		await get_tree().create_timer(1.2).timeout
		cam.global_position = sp + fw * 1.1 + Vector3(0, 0.55, 0) + (sl as Node3D).global_transform.basis.x * 0.4
		cam.look_at(sp + Vector3(0, -0.02, 0), Vector3.UP)
		await get_tree().create_timer(0.4).timeout
		await _shot("/tmp/bazaar_tarozi.png")
		break
	get_tree().quit()

## Ko'cha jihozlari: skameykada o'tirganlar, kiosklar, daraxtlar.
func _decor_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 17.0
	_update_env(true)
	_exit_car()
	free_cam = true
	var k := 0
	var kiosks := []
	for n in decor.get_children():
		for c in n.get_children():
			if c is Label3D:
				kiosks.append(n)
				break
	var targets := []
	for i in [0, 3, 7]:
		if i < decor.sitters.size():
			targets.append((decor.sitters[i]["node"] as Node3D).get_parent())
	for i in [0, 2]:
		if i < kiosks.size():
			targets.append(kiosks[i])
	for t in targets:
		var tn: Node3D = t
		var fwd: Vector3 = tn.global_transform.basis.z
		foot.position = tn.global_position + fwd * 6.0 + Vector3(3, 0, 3)
		await get_tree().create_timer(1.2).timeout
		cam.global_position = tn.global_position + fwd * 4.2 + tn.global_transform.basis.x * 1.6 + Vector3(0, 1.7, 0)
		cam.look_at(tn.global_position + Vector3(0, 0.9 if k < 3 else 2.2, 0), Vector3.UP)
		await get_tree().create_timer(0.4).timeout
		await _shot("/tmp/decor_%d.png" % k)
		k += 1
	get_tree().quit()

## Piyodalar hayoti: suhbat, telefon, sumka, quti, yiqilish (skrinshotlar).
func _ped_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 11.0
	_update_env(true)
	_exit_car()
	await get_tree().create_timer(0.5).timeout
	var line: float = City.GL[2]
	var setups := [["chatA", ""], ["chatB", ""], ["act", "M_Phone"], ["bag", ""], ["box", ""], ["act", "M_Think"], ["act", "M_Drink"], ["down", ""], ["act", "M_Text"], ["walk", ""]]
	var used := []
	var along0 := 40.0
	for k in setups.size():
		var want: String = setups[k][0]
		var idx := -1
		for i in peds.peds.size():
			if i in used:
				continue
			var c: String = peds.peds[i]["carry"]
			if (want == "bag" and c == "bag") or (want == "box" and c == "box") or (not want in ["bag", "box"] and c == ""):
				idx = i
				break
		if idx < 0:
			continue
		used.append(idx)
		var p: Dictionary = peds.peds[idx]
		p["axis_x"] = true
		p["line"] = line
		p["side"] = 1.0
		p["along"] = along0 + k * 2.6
		p["dir"] = 1.0 if k % 2 == 0 else -1.0
		match want:
			"chatA", "chatB":
				p["along"] = along0 + (0.0 if want == "chatA" else 1.3)
				p["dir"] = 1.0 if want == "chatA" else -1.0
				p["st"] = "walk"
				p["t"] = 99.0
			"act":
				peds._go(p, "act", setups[k][1], 99.0, {"M_Phone": "phone", "M_Text": "phone", "M_Drink": "bottle"}.get(setups[k][1], ""))
			"down":
				peds._go(p, "down", "M_KnockDown", 99.0)
			_:
				p["st"] = "walk"
				p["t"] = 99.0
	var foc := Vector3(along0 + 10.0, 0, line + 11.8)
	foot.position = foc + Vector3(0, 0, 6)
	free_cam = true
	for k in 4:
		await get_tree().create_timer(1.6).timeout
		var a := -0.5 + k * 0.35
		cam.global_position = foc + Vector3(sin(a) * 11.0, 2.2, cos(a) * 11.0)
		cam.look_at(foc + Vector3(0, 1.0, 0), Vector3.UP)
		await _shot("/tmp/ped_%d.png" % k)
		for p in peds.peds:
			if p["st"] in ["greet", "chat"]:
				print("PED pair st=", p["st"], " pair=", p["pair"])
	# yaqindan: suhbatlashayotganlar
	cam.global_position = Vector3(along0 + 0.6, 1.6, line + 11.8 + 2.6)
	cam.look_at(Vector3(along0 + 0.6, 1.3, line + 11.8), Vector3.UP)
	await _shot("/tmp/ped_close.png")
	cam.global_position = Vector3(along0 + 2 * 2.6 + 1.6, 1.6, line + 11.8 + 2.2)
	cam.look_at(Vector3(along0 + 2 * 2.6, 1.3, line + 11.8), Vector3.UP)
	await _shot("/tmp/ped_close2.png")
	get_tree().quit()

## Qotish testi: turib, piyoda va mashinada; har bosqichda 33 ms+ kadrlar soni.
## Prints memory monitors plus the biggest textures and meshes in the scene (perf tool).
func _mem_report() -> void:
	var M := 1048576.0
	print("MEM static=%.0fMB peak=%.0fMB vram=%.0fMB tex=%.0fMB buf=%.0fMB objects=%d nodes=%d res=%d" % [
		OS.get_static_memory_usage() / M, OS.get_static_memory_peak_usage() / M,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / M,
		Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / M,
		Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / M,
		Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)])
	var texs := {}
	var meshes := {}
	var mats := {}
	for nd in get_tree().root.find_children("*", "", true, false):
		var mesh: Mesh = null
		var mm: Array = []
		if nd is MeshInstance3D:
			mesh = nd.mesh
			mm.append(nd.material_override)
			for i in nd.get_surface_override_material_count():
				mm.append(nd.get_surface_override_material(i))
		elif nd is MultiMeshInstance3D and nd.multimesh:
			mesh = nd.multimesh.mesh
			mm.append(nd.material_override)
		elif nd is GeometryInstance3D:
			mm.append(nd.material_override)
		if mesh:
			if not meshes.has(mesh):
				var v := 0
				for si in mesh.get_surface_count():
					mm.append(mesh.surface_get_material(si))
					if mesh is ArrayMesh:
						v += (mesh as ArrayMesh).surface_get_array_len(si)
				meshes[mesh] = [v, 0, mesh.resource_path if mesh.resource_path != "" else str(get_path_to(nd)).right(90)]
			meshes[mesh][1] += 1
			for si in mesh.get_surface_count():
				mm.append(mesh.surface_get_material(si))
		for m in mm:
			if m == null or mats.has(m):
				continue
			mats[m] = true
			for pr in m.get_property_list():
				if pr.type == TYPE_OBJECT:
					var t = m.get(pr.name)
					if t is Texture2D and not texs.has(t):
						var img_sz: int = t.get_width() * t.get_height() * 4
						texs[t] = [img_sz, t.resource_path, "%dx%d" % [t.get_width(), t.get_height()], t.get_class()]
	var tl := texs.keys()
	tl.sort_custom(func(a, b): return texs[a][0] > texs[b][0])
	var tot := 0
	for t in tl:
		tot += texs[t][0]
	print("MEM textures=%d approx_rgba=%.0fMB materials=%d meshes=%d" % [tl.size(), tot / M, mats.size(), meshes.size()])
	for i in mini(40, tl.size()):
		print("MEMTEX %.1fMB %s %s %s" % [texs[tl[i]][0] / M, texs[tl[i]][2], texs[tl[i]][3], texs[tl[i]][1]])
	var ml := meshes.keys()
	ml.sort_custom(func(a, b): return meshes[a][0] > meshes[b][0])
	var vt := 0
	for m in ml:
		vt += meshes[m][0]
	print("MEM mesh_verts=%d (~%.0fMB at 48 B/vert)" % [vt, vt * 48.0 / M])
	var faces := 0
	var shapes := {}
	for cs in get_tree().root.find_children("*", "CollisionShape3D", true, false):
		var sh: Shape3D = cs.shape
		if sh is ConcavePolygonShape3D and not shapes.has(sh):
			shapes[sh] = true
			faces += (sh as ConcavePolygonShape3D).get_faces().size()
	print("MEM concave_shapes=%d verts=%d (~%.0fMB)" % [shapes.size(), faces, faces * 12.0 / M])
	var groups := {}
	for m in ml:
		var key: String = String(meshes[m][2]).get_slice("/", 0) + "/" + String(meshes[m][2]).get_slice("/", 1)
		groups[key] = int(groups.get(key, 0)) + int(meshes[m][0])
	var gk := groups.keys()
	gk.sort_custom(func(a, b): return groups[a] > groups[b])
	for i in mini(20, gk.size()):
		print("MEMGROUP %d verts %s" % [groups[gk[i]], gk[i]])
	for i in mini(25, ml.size()):
		print("MEMMESH %d verts x%d %s" % [meshes[ml[i]][0], meshes[ml[i]][1], meshes[ml[i]][2]])

func _spike_test() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 10.0
	_update_env(true)
	var sl: Node = get_node("SpikeLog")
	await get_tree().create_timer(3.0).timeout
	if "--noanim" in OS.get_cmdline_user_args():
		var n := 0
		for ap in find_children("*", "AnimationPlayer", true, false):
			(ap as AnimationPlayer).active = false
			n += 1
		print("SPIKETEST noanim ", n)
	if "--proclist" in OS.get_cmdline_user_args():
		var cnt := {}
		for nd in get_tree().root.find_children("*", "", true, false):
			if nd.is_processing() or nd.is_physics_processing():
				var sc: Script = nd.get_script()
				var key: String = (sc.resource_path if sc else nd.get_class()) + (" P" if nd.is_processing() else "") + (" PH" if nd.is_physics_processing() else "")
				cnt[key] = int(cnt.get(key, 0)) + 1
		for k in cnt:
			print("PROCLIST ", cnt[k], " ", k)
	if "--maptime" in OS.get_cmdline_user_args():
		# katta xarita ochiq va yopiq holda kadr vaqti (xarita har kadr qayta chizilmasligini tekshirish)
		for on in [false, true, false]:
			if on != hud.bigmap.visible:
				hud.toggle_bigmap()
			await get_tree().create_timer(1.0).timeout
			var f0 := Engine.get_process_frames()
			var t0 := Time.get_ticks_usec()
			var worst := 0.0
			var lt := t0
			for i in 120:
				await get_tree().process_frame
				var nt := Time.get_ticks_usec()
				worst = maxf(worst, (nt - lt) / 1000.0)
				lt = nt
			print("MAPTIME big=%s avg=%.1fms worst=%.1fms" % [on, (Time.get_ticks_usec() - t0) / 1000.0 / float(Engine.get_process_frames() - f0), worst])
		get_tree().quit()
		return
	if "--memreport" in OS.get_cmdline_user_args():
		_mem_report()
		get_tree().quit()
		return
	if "--probe" in OS.get_cmdline_user_args():
		await _perf_probe()
		get_tree().quit()
		return
	for ph in [["stand", 30.0, ""], ["drive", 60.0, "gas"], ["walk", 30.0, "gas"]]:
		if ph[0] == "walk":
			Input.action_release("gas")
			_exit_car()
			await get_tree().create_timer(2.0).timeout
		var s0: int = sl.spikes
		var f0 := Engine.get_process_frames()
		var t0 := Time.get_ticks_msec()
		if ph[2] != "":
			Input.action_press(ph[2])
		var el := 0.0
		while el < float(ph[1]):
			var lp: Vector3 = car.position
			for q in 120:
				await get_tree().physics_frame
				if car.position.distance_to(lp) > 25.0:
					print("SPIKETEST_JUMP ", lp, " -> ", car.position, " mode=", mode)
				lp = car.position
			el += 2.0
			if ph[0] == "drive" and int(el) % 8 == 0:
				Input.action_press("left" if int(el) % 16 == 0 else "right")
				await get_tree().create_timer(0.6).timeout
				Input.action_release("left")
				Input.action_release("right")
		Input.action_release("gas")
		var fr := Engine.get_process_frames() - f0
		print("SPIKETEST %s frames=%d avg_ms=%.1f spikes=%d worst=%.1f pos=%s mem=%.0fMB peak=%.0fMB vram=%.0fMB tex=%.0fMB" % [ph[0], fr, float(Time.get_ticks_msec() - t0) / maxf(1.0, fr), sl.spikes - s0, sl.worst_ms, player_pos(),
			OS.get_static_memory_usage() / 1048576.0, OS.get_static_memory_peak_usage() / 1048576.0,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0])
	get_tree().quit()

func _playtest() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 10.0
	_update_env(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await get_tree().create_timer(1.5).timeout
	_pt_stats("spawn")
	await _shot("/tmp/pt_spawn.png")
	if "--breakdown" in OS.get_cmdline_user_args():
		for grp in [["peds", peds], ["traffic", traffic], ["city", city], ["places", places], ["life", life], ["world", world], ["acts", acts]]:
			var n: Node3D = grp[1] as Node3D
			if n == null:
				continue
			n.visible = false
			await get_tree().create_timer(0.3).timeout
			print("PT without %s prims=%d draws=%d" % [grp[0], Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
			n.visible = true
		sun.shadow_enabled = false
		await get_tree().create_timer(0.3).timeout
		print("PT without shadows prims=%d" % Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		# shahar ichidagi eng og'ir qismlar (uchburchak x nusxa)
		var tally := {}
		for n in city.find_children("*", "GeometryInstance3D", true, false):
			var mesh: Mesh = null
			var cnt := 1
			if n is MeshInstance3D:
				mesh = (n as MeshInstance3D).mesh
			elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh:
				mesh = (n as MultiMeshInstance3D).multimesh.mesh
				cnt = (n as MultiMeshInstance3D).multimesh.instance_count
			if mesh == null:
				continue
			var tri := 0
			for si in mesh.get_surface_count():
				var a: Array = mesh.surface_get_arrays(si)
				var idx = a[Mesh.ARRAY_INDEX]
				tri += (idx as PackedInt32Array).size() / 3 if idx != null and (idx as PackedInt32Array).size() > 0 else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
			var key := "%s:%s" % [n.get_class(), str(n.name).rstrip("0123456789@")]
			tally[key] = int(tally.get(key, 0)) + tri * cnt
		var keys := tally.keys()
		keys.sort_custom(func(x, y): return tally[x] > tally[y])
		for kk in keys.slice(0, 14):
			print("PT heavy %s tris=%d" % [kk, tally[kk]])
		sun.shadow_enabled = true
		get_tree().quit()
		return
	# piyodalar yaqindan
	_exit_car()
	var ped: Node3D = peds.peds[0]["node"]
	var best := 1e9
	for p in peds.peds:
		var d: float = (p["node"] as Node3D).global_position.distance_to(foot.global_position)
		if d < best:
			best = d
			ped = p["node"]
	free_cam = true
	var pp: Vector3 = ped.global_position
	for k in 3:
		cam.global_position = pp + Vector3(4.5 - k * 0.5, 1.7, 4.5)
		cam.look_at(pp + Vector3(0, 1.0, 0), Vector3.UP)
		await get_tree().create_timer(0.5).timeout
		await _shot("/tmp/pt_peds_%d.png" % k)
		pp = ped.global_position
	free_cam = false
	# mashinaga o'tirish
	foot.position = car.position + car.global_transform.basis.x.normalized() * 2.6 + Vector3(0, 0.2, 0)
	await get_tree().create_timer(0.3).timeout
	_try_enter_car(true)
	await get_tree().create_timer(4.6).timeout
	_pt_stats("entered")
	# haydash
	Input.action_press("gas")
	for k in 8:
		await get_tree().create_timer(1.0).timeout
		_pt_stats("drive%d" % k)
		if k == 3:
			await _shot("/tmp/pt_drive_cam0.png")
		if k == 5:
			cam_mode = 1
			car.set_interior(false)
		if k == 6:
			await _shot("/tmp/pt_drive_cam1.png")
			cam_mode = 2
			car.set_interior(true)
		if k == 7:
			await _shot("/tmp/pt_drive_cam2.png")
	cam_mode = 0
	car.set_interior(false)
	Input.action_press("left")
	Input.action_press("handbrake")
	await get_tree().create_timer(0.6).timeout
	_pt_stats("handbrake_turn")
	await _shot("/tmp/pt_turn.png")
	Input.action_release("handbrake")
	Input.action_release("left")
	Input.action_release("gas")
	Input.action_press("brake")
	await get_tree().create_timer(2.5).timeout
	Input.action_release("brake")
	_pt_stats("stopped")
	# missiya nuqtasi: mashinada yetib kelish -> piyoda shart
	if jobs.active():
		var stg: Dictionary = jobs.stages[jobs.cur]
		var sp: Vector2 = stg["pos"]
		car.reset_to(Vector3(sp.x + 3, 0, sp.y + 3), car.heading)
		await get_tree().create_timer(2.5).timeout
		print("PT mission stage=%d foot=%s hint=%s" % [jobs.cur, stg.get("foot", false), hud.hint_l.text])
		await _shot("/tmp/pt_mission_car.png")
		_exit_car()
		foot.position = Vector3(sp.x + 1, 0.3, sp.y + 1)
		await get_tree().create_timer(3.0).timeout
		print("PT mission after foot: active=%s mission=%d" % [jobs.active(), int(state.mission)])
	# pauza
	pause(true)
	await get_tree().create_timer(0.6).timeout
	await _shot("/tmp/pt_pause.png")
	menus._pause_panel("keys")
	await get_tree().create_timer(0.3).timeout
	await _shot("/tmp/pt_pause_keys.png")
	pause(false)
	print("PT done")
	get_tree().quit()

## Mashinaga o'tirish va tushish sahnasi.
func _seq_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 15.0
	_update_env(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_exit_car()
	var side: Vector3 = car.global_transform.basis.x.normalized()
	foot.position = car.position + side * 3.2 + car.forward() * 1.5 + Vector3(0, 0.2, 0)
	await get_tree().create_timer(0.6).timeout
	_try_enter_car(true)
	for i in 7:
		await get_tree().create_timer(0.6).timeout
		await _shot("/tmp/seq_in_%d.png" % i)
	await get_tree().create_timer(1.0).timeout
	print("SEQ after enter mode=%s busy=%s" % [mode, seq.busy()])
	await _shot("/tmp/seq_in_end.png")
	cam_mode = 2
	car.set_interior(true)
	await get_tree().create_timer(0.4).timeout
	await _shot("/tmp/seq_cabin.png")
	cam_mode = 0
	car.set_interior(false)
	await get_tree().create_timer(0.5).timeout
	await _shot("/tmp/seq_chase.png")
	_exit_car_animated()
	for i in 6:
		await get_tree().create_timer(0.6).timeout
		await _shot("/tmp/seq_out_%d.png" % i)
	await get_tree().create_timer(1.0).timeout
	print("SEQ after exit mode=%s busy=%s foot=%s car=%s" % [mode, seq.busy(), foot.position, car.position])
	await _shot("/tmp/seq_out_end.png")
	get_tree().quit()

## Salon: har mashinada haydovchi o'rindig'i, ko'z nuqtasi va rul (nur bilan topilgan) tekshiriladi.
func _cabin_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 13.0
	_update_env(true)
	free_cam = true
	for i in 5:
		var spec: Dictionary = CarFactory.SPECS[i]
		var m: Node3D = CarFactory.build(spec)
		add_child(m)
		var p := Vector3(-60 + i * 7.0, 0, -150)
		m.position = p
		var cab: Dictionary = m.get_node("Body").get_child(0).get_meta("cabin", {})
		m.add_child(CarFactory.build_real_interior(cab))
		print("CABIN %s %s" % [spec["name"], cab])
		var d := Humanoid.build(Color(0.8, 0.2, 0.2), Color(0.1, 0.1, 0.3))
		m.add_child(d)
		d.position = Vector3(cab["hip"]) - Vector3(0, 0.58, -0.04)
		Humanoid.play(d, "M_Driving")
	await get_tree().create_timer(1.0).timeout
	for i in 5:
		var x := -60 + i * 7.0
		var m2: Node3D = get_child(get_child_count() - 5 + i) as Node3D
		var cab: Dictionary = m2.get_node("Body").get_child(0).get_meta("cabin", {})
		cam.fov = 72.0
		cam.position = Vector3(x, 0, -150) + Vector3(cab["eye"]) + Vector3(0, 0, 0.0)
		cam.look_at(cam.position + Vector3(0, -0.55, 1), Vector3.UP)
		(m2.get_child(m2.get_child_count() - 1) as Node3D).visible = false
		await _shot("/tmp/cab_%d_eye.png" % i)
		(m2.get_child(m2.get_child_count() - 1) as Node3D).visible = true
		cam.fov = 50.0
		cam.position = Vector3(x + 3.2, 1.25, -150 + 0.2)
		cam.look_at(Vector3(x, 1.0, -150) + Vector3(cab["hip"]) * Vector3(1, 0, 1), Vector3.UP)
		await _shot("/tmp/cab_%d_side.png" % i)
	print("CABIN ok")
	get_tree().quit()

## Missiya suhbat sahnasi: E bosiladi, sahna o'ynaydi, keyin missiya boshlanadi.
func _talk_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.mission = 2
	state.hour = 16.5
	_update_env(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_exit_car()
	await get_tree().create_timer(0.5).timeout
	var gp: Vector3 = story._giver_pos()
	foot.position = gp + Vector3(0, 0.2, 2.2)
	await get_tree().create_timer(0.8).timeout
	await _shot("/tmp/talk_0.png")
	story.interact()
	var marks := [1.0, 3.2, 6.5, 10.5]
	var last := 0.0
	for i in marks.size():
		await get_tree().create_timer(marks[i] - last).timeout
		last = marks[i]
		await _shot("/tmp/talk_%d.png" % (i + 1))
	await get_tree().create_timer(9.0).timeout
	await _shot("/tmp/talk_end.png")
	print("TALK busy=%s job=%s" % [cinema.busy(), jobs.active()])
	get_tree().quit()

func _menu_shots() -> void:
	menus.show_main()
	for i in 3:
		await get_tree().create_timer(9.0).timeout
		await _shot("/tmp/menu_%d.png" % (i + 1))
		cinema._t = 13.95
	print("MENU ok")
	get_tree().quit()

## Umumiy ko'rinish tekshiruvi: ko'cha, hovli, mashina kamerasi.
func _look_shots() -> void:
	start_game(3, true)
	state.tut = 5
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	state.hour = 15.5
	_update_env(true)
	await get_tree().create_timer(0.6).timeout
	free_cam = true
	var views := [["street", Vector3(-150, 1.7, -60), Vector3(-150, 2.5, 10)], ["yard", Vector3(310, 1.7, -430), Vector3(345, 4, -400)],
		["avenue", Vector3(-11, 1.7, -200), Vector3(-11, 3, -100)], ["aerial", Vector3(200, 60, -330), Vector3(300, 0, -420)]]
	for v in views:
		cam.position = v[1]
		cam.look_at(v[2], Vector3.UP)
		await get_tree().create_timer(1.0).timeout
		await _shot("/tmp/look_%s.png" % v[0])
	free_cam = false
	car.reset_to(Vector3(-5, 0, -150), 0.0)
	_enter_car_mode()
	car.v = 18.0
	_snap_camera()
	for i in 40:
		await get_tree().physics_frame
	await _shot("/tmp/look_drive.png")
	print("LOOK ok")
	get_tree().quit()

## Mixamo personajlari qatori (kim kimligini ko'rish uchun).
func _char_shots() -> void:
	start_game(3, true)
	state.tut = 5
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	state.hour = 13.0
	_update_env(true)
	_exit_car()
	var base: Vector3 = foot.position
	var names := []
	for f in DirAccess.get_files_at("res://assets/people/chars"):
		if f.ends_with(".scn"):
			names.append(f.get_basename())
	names.sort()
	free_cam = true
	foot.visible = false
	var g := 0
	while g * 7 < names.size():
		var made := []
		for i in range(g * 7, mini(g * 7 + 7, names.size())):
			var h := Humanoid.build(Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE, {"char": names[i]})
			add_child(h)
			h.position = base + Vector3(-3.6 + (i - g * 7) * 1.2, 0, 5.0)
			h.rotation.y = PI
			Humanoid.play(h, "Idle")
			var l := Label3D.new()
			l.text = names[i]
			l.pixel_size = 0.003
			l.position = Vector3(0, 0.15, -0.5)
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			h.add_child(l)
			made.append(h)
		cam.position = base + Vector3(0, 1.2, 0.6)
		cam.look_at(base + Vector3(0, 0.95, 5.0), Vector3.UP)
		await get_tree().create_timer(1.0).timeout
		await _shot("/tmp/chars_g%d.png" % g)
		for h in made:
			h.queue_free()
		g += 1
	print("CHARS ok ", names.size())
	get_tree().quit()

## Olomon xilma-xilligi: 2 qator tasodifiy odam (seed bo'yicha), old va yondan.
func _crowd_shots() -> void:
	start_game(3, true)
	state.tut = 5
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	state.hour = 15.0
	_update_env(true)
	_exit_car()
	var base: Vector3 = foot.position
	var rng := RandomNumberGenerator.new()
	for row in 2:
		for i in 8:
			rng.seed = 1000 + row * 8 + i
			var lk: Array = Humanoid.random_look(rng)
			var h := Humanoid.build(lk[0], lk[1], lk[2], lk[3], lk[4])
			add_child(h)
			h.position = base + Vector3(-5.6 + i * 1.6, 0, 5.0 + row * 3.0)
			h.rotation.y = PI
			Humanoid.play(h, String(h.get_meta("idle")) if row == 0 else String(h.get_meta("walk")))
	free_cam = true
	foot.visible = false
	car.visible = false
	hud.visible = false
	for k in 2:
		cam.position = base + Vector3(0, 1.5, -1.0 + k * 3.0)
		cam.look_at(base + Vector3(0, 1.0, 5.0 + k * 3.0), Vector3.UP)
		await get_tree().create_timer(1.2).timeout
		hud.visible = false
		await _shot("/tmp/crowd_%d.png" % k)
	cam.position = base + Vector3(-2.4, 1.5, 3.2)
	cam.look_at(base + Vector3(-2.4, 1.3, 5.0), Vector3.UP)
	await get_tree().create_timer(0.4).timeout
	await _shot("/tmp/crowd_close.png")
	# yon ko'rinish: bo'y, qomat, qorin farqi ko'rinsin
	for h in get_children():
		if h is Node3D and h.has_meta("ap") and absf((h as Node3D).position.z - (base.z + 5.0)) < 0.1:
			(h as Node3D).rotation.y = PI / 2.0
			Humanoid.play(h, "Idle")
	cam.position = base + Vector3(0, 1.0, -0.5)
	cam.look_at(base + Vector3(0, 0.95, 5.0), Vector3.UP)
	await get_tree().create_timer(1.0).timeout
	hud.visible = false
	await _shot("/tmp/crowd_side.png")
	print("CROWD ok")
	get_tree().quit()

## Kechki oila tekshiruvi (--familyshots --osm): bola kattaning ortidan yuradimi, rasm /tmp/family_N.png.
func _family_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 18.5
	_update_env(true)
	_exit_car()
	await get_tree().create_timer(2.0).timeout
	if not peds.has_method("_family"):
		print("FAMILY skip (osm emas)")
		get_tree().quit()
		return
	var kid: Dictionary = {}
	for p in peds.peds:
		if p.get("kid", false):
			kid = p
			break
	if kid.is_empty():   # bola chiqmagan bo'lsa birini bolaga aylantiramiz
		kid = peds.peds[0]
		kid["kid"] = true
	var best := -1
	var bd := 1e9
	for i in peds.peds.size():
		var q: Dictionary = peds.peds[i]
		if q != kid and int(q.get("age", 1)) != 0 and q["st"] == "walk":
			var d: float = peds.ped_pos(q).distance_to(foot.position)
			if d < bd:
				bd = d
				best = i
	kid["follow"] = best
	peds.peds[best]["led"] = true
	kid["follow_new"] = true
	peds._follow(kid)
	free_cam = true
	foot.visible = false
	hud.visible = false
	for k in 3:
		await get_tree().create_timer(1.5).timeout
		var q: Dictionary = peds.peds[best]
		var a: Vector3 = peds.ped_pos(q)
		var f: Vector3 = (peds.ped_pos(kid) - a)
		cam.position = a + Vector3(f.z, 0, -f.x).normalized() * 3.5 + Vector3(0, 1.6, 0)
		cam.look_at(a + Vector3(0, 0.9, 0), Vector3.UP)
		hud.visible = false
		await _shot("/tmp/family_%d.png" % k)
		print("FAMILY k=%d gap=%.2f follow=%s" % [k, f.length(), kid.has("follow")])
	get_tree().quit()

## Yangi odam modeli tekshiruvi.
func _person_shots() -> void:
	start_game(3, true)
	state.tut = 5
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	state.hour = 16.5
	_update_env(true)
	_exit_car()
	var base: Vector3 = foot.position
	var looks := [[Color(0.75, 0.15, 0.15), Color(0.12, 0.13, 0.2), {}], [Color(0.1, 0.35, 0.6), Color(0.3, 0.27, 0.22), {"long_sleeve": false}],
		[Color(0.55, 0.12, 0.35), Color(0.08, 0.08, 0.1), {"female": true}], [Color(0.25, 0.45, 0.6), Color(0.1, 0.1, 0.12), {"pattern": 1}]]
	var ppl := []
	for i in looks.size():
		var lk: Array = looks[i]
		var h := Humanoid.build(lk[0], lk[1], Color(0.82, 0.62, 0.48).lerp(Color(0.55, 0.38, 0.28), i * 0.2), Color(0.08, 0.06, 0.05), lk[2])
		add_child(h)
		h.position = base + Vector3(-3.0 + i * 1.6, 0, 4.0)
		h.rotation.y = PI
		ppl.append(h)
	Humanoid.play(ppl[1], "Walk")
	Humanoid.play(ppl[2], "Idle_Talking")
	Humanoid.play(ppl[3], "Jog_Fwd")
	free_cam = true
	cam.position = base + Vector3(0, 1.5, -0.5)
	cam.look_at(base + Vector3(0, 1.0, 4.0), Vector3.UP)
	await get_tree().create_timer(1.5).timeout
	await _shot("/tmp/person_row.png")
	cam.position = base + Vector3(-1.4, 1.65, 2.6)
	cam.look_at(base + Vector3(-1.4, 1.55, 4.0), Vector3.UP)
	await get_tree().create_timer(0.3).timeout
	await _shot("/tmp/person_face.png")
	free_cam = false
	cam_yaw = 0.0
	_snap_camera()
	await get_tree().create_timer(0.5).timeout
	await _shot("/tmp/person_player.png")
	print("PERSON ok")
	get_tree().quit()

## v0.7 tekshiruvi: to'siqlar va xavfsizlik (182-185).
func _v11_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.money = 5000000
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	state.hour = 11.0
	_update_env(true)
	# eng yaqin oddiy daraxtni topamiz
	var tp: Vector2 = city.tree_points[40]
	car.reset_to(Vector3(tp.x, 0, tp.y - 25.0), 0.0)
	car.v = 20.0
	_snap_camera()
	var inp := {"up": true, "down": false, "left": false, "right": false, "hb": false, "run": false}
	for i in 240:
		var d := Vector2(car.position.x, car.position.z).distance_to(tp)
		if d < 0.3 or safety.broken_count > 0:
			break
		car.heading = atan2(tp.x - car.position.x, tp.y - car.position.z)
		car.drive(1.0 / 60.0, inp, 40.0, 100.0)
		safety._physics_process(1.0 / 60.0)
		await get_tree().physics_frame
	print("TREE broken=", safety.broken_count, " v=", car.v, " d=", Vector2(car.position.x, car.position.z).distance_to(tp), " tp=", tp, " car=", car.position)
	cam_yaw = car.heading + 0.8
	_snap_camera()
	await get_tree().create_timer(0.8).timeout
	await _shot("/tmp/v11_tree.png")
	# sekin urilish: sinmaydi, to'xtaydi
	var tp2: Vector2 = city.tree_points[60]
	car.reset_to(Vector3(tp2.x, 0, tp2.y - 6.0), 0.0)
	car.v = 5.0
	var b0: int = safety.broken_count
	for i in 120:
		car.heading = atan2(tp2.x - car.position.x, tp2.y - car.position.z)
		car.drive(1.0 / 60.0, {"up": false, "down": false, "left": false, "right": false, "hb": false, "run": false}, 40.0, 100.0)
		safety._physics_process(1.0 / 60.0)
		await get_tree().physics_frame
	print("SLOW broken_delta=", safety.broken_count - b0, " dist=", Vector2(car.position.x, car.position.z).distance_to(tp2))
	# bino ichiga tushib qolish
	var big: Rect2
	for r in city.footprints:
		if r.size.x > 20.0 and r.size.y > 20.0:
			big = r
			break
	car.reset_to(Vector3(big.get_center().x, 0, big.get_center().y), 0.0)
	for i in 60:
		await get_tree().physics_frame
	print("INSIDE after=", safety._inside(car.position))
	# yer ostiga tushish
	_exit_car()
	foot.position = Vector3(0, -20, 0)
	for i in 30:
		await get_tree().physics_frame
	print("FALL y=", foot.position.y, " pos=", foot.position)
	print("V11SHOTS ok")
	get_tree().quit()

## v0.7 tekshiruvi: ko'cha dunyosi (to'dalar, tungi yig'ilish, avtoshou, kolleksiya, o'g'irlash).
func _v10_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.rep = 10
	state.money = 90000000
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	state.hour = 21.0
	_update_env(true)
	_exit_car()
	var bp: Vector2 = crime._boss[0]["pos"]
	foot.position = Vector3(bp.x + 2.6, 0.3, bp.y + 1.6)
	cam_yaw = PI * 0.33
	_snap_camera()
	await get_tree().create_timer(0.6).timeout
	await _shot("/tmp/v10_boss.png")
	crime.interact()
	await get_tree().create_timer(0.4).timeout
	await _shot("/tmp/v10_bossmenu.png")
	story.dialog_open = false
	story.box.visible = false
	menus.hide_all()
	state.hour = 23.0
	_update_env(true)
	foot.position = Vector3(crime.MEET.x, 0.3, crime.MEET.y + 14.0)
	crime._events()
	free_cam = true
	cam.position = Vector3(crime.MEET.x, 9, crime.MEET.y + 22)
	cam.look_at(Vector3(crime.MEET.x, 0, crime.MEET.y), Vector3.UP)
	await get_tree().create_timer(1.0).timeout
	await _shot("/tmp/v10_meet.png")
	state.day = 5
	state.hour = 12.0
	_update_env(true)
	crime._events()
	cam.position = Vector3(crime.SHOW.x, 8, crime.SHOW.y + 20)
	cam.look_at(Vector3(crime.SHOW.x, 0, crime.SHOW.y), Vector3.UP)
	await get_tree().create_timer(1.0).timeout
	await _shot("/tmp/v10_show.png")
	for i in [1, 2, 4, CarFactory.MOTO, CarFactory.RETRO1]:
		state.owned.append(i)
	crime._collection()
	cam.position = crime.GARAGE + Vector3(8, 5, 10)
	cam.look_at(crime.GARAGE + Vector3(8, 0, 0), Vector3.UP)
	await get_tree().create_timer(1.0).timeout
	await _shot("/tmp/v10_garage.png")
	free_cam = false
	var c: Dictionary = {}
	for tc in traffic.cars:
		if tc["extra"] == "":
			c = tc
			break
	var cp: Vector3 = traffic.pos_of(c)
	foot.position = cp + Vector3(2.5, 0.3, 0)
	print("CARJACK: ", crime.try_carjack(), " mode=", mode, " wanted=", police.wanted)
	_snap_camera()
	await get_tree().create_timer(0.8).timeout
	await _shot("/tmp/v10_carjack.png")
	print("AGENT: ", crime.become_agent(), " agent=", state.agent)
	print("ORDER: ", crime.new_order(), " ", crime.order)
	crime.debt_task(0)
	print("DEBT: ", crime._debt)
	print("V10SHOTS ok achv=", state.achievements)
	get_tree().quit()

func _v9_shots() -> void:
	start_game(3, true)
	state.tut = 5
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	state.hour = 16.0
	_update_env(true)
	free_cam = true
	var shots := [["stadium", Vector3(-350, 55, 30), Vector3(-350, 0, 140)], ["park", Vector3(150, 14, 92), Vector3(160, 10, 150)],
		["fountain", Vector3(140, 8, -215), Vector3(140, 3, -182)], ["station", Vector3(-60, 60, -330), Vector3(-130, 0, -430)]]
	for sh in shots:
		if sh[0] == "station":
			places._train_t = 30.0
		cam.position = sh[1]
		cam.look_at(sh[2], Vector3.UP)
		await get_tree().create_timer(1.2).timeout
		await _shot("/tmp/v9_%s.png" % sh[0])
	free_cam = false
	var kp: Vector3 = city.poi_nodes["kabob"]
	_exit_car()
	foot.position = kp + Vector3(0, 0.3, 0)
	menus.open_shop("kabob")
	await get_tree().create_timer(0.5).timeout
	await _shot("/tmp/v9_kabob.png")
	print("V9SHOTS ok")
	get_tree().quit()

## v0.7 tekshiruvi: transport.
func _v8_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.sim = true
	state.money = 50000000
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	state.hour = 10.0
	_update_env(true)
	state.owned.append(CarFactory.MOTO)
	switch_car(CarFactory.MOTO)
	_snap_camera()
	await get_tree().create_timer(0.8).timeout
	await _shot("/tmp/v8_moto.png")
	_exit_car()
	var r: Vector2 = transport.racks[0]
	foot.position = Vector3(r.x + 2.5, 0.3, r.y + 3.0)
	cam_yaw = PI * 0.8
	_snap_camera()
	await get_tree().create_timer(0.6).timeout
	await _shot("/tmp/v8_rack.png")
	print("RENT: ", transport.rent(CarFactory.BIKE))
	await get_tree().create_timer(0.6).timeout
	await _shot("/tmp/v8_bike.png")
	_exit_car()
	await get_tree().create_timer(0.3).timeout
	var bs: Vector2 = city.bus_stops[4]
	foot.position = Vector3(bs.x, 0.3, bs.y)
	transport.interact()
	transport._bus_t = 0.01
	await get_tree().create_timer(0.5).timeout
	free_cam = true
	cam.position = Vector3(bs.x + 9, 4, bs.y + 9)
	cam.look_at(Vector3(bs.x, 1, bs.y), Vector3.UP)
	await get_tree().create_timer(0.3).timeout
	await _shot("/tmp/v8_bus.png")
	free_cam = false
	foot.position = Vector3(city.metro[0][1].x + 1.0, 0.3, city.metro[0][1].y + 1.0)
	menus.open_shop("metro")
	await get_tree().create_timer(0.4).timeout
	await _shot("/tmp/v8_metro.png")
	print("V8SHOTS renting=", transport.renting, " car=", state.car)
	get_tree().quit()

## v0.6b tekshiruvi: turmush tarzi (kiyim, uy, mulk, blog).
func _v7_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.sim = true
	state.passport = true
	state.money = 300000000
	state.furniture = ["Televizor", "Kompyuter"]
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	state.hour = 11.0
	_update_env(true)
	await get_tree().create_timer(0.5).timeout
	state.look = {"shirt": Color(0.35, 0.12, 0.35), "pants": Color(0.07, 0.07, 0.08), "hat": "doppi"}
	state.beard_days = 6
	state.weight = 92.0
	_exit_car()
	style.apply_look()
	cam_yaw = PI
	_snap_camera()
	await get_tree().create_timer(0.8).timeout
	await _shot("/tmp/v7_look.png")
	menus.open_shop("home")
	await get_tree().create_timer(0.4).timeout
	await _shot("/tmp/v7_home.png")
	menus.hide_all()
	menus.open_shop("kiyim")
	await get_tree().create_timer(0.4).timeout
	await _shot("/tmp/v7_kiyim.png")
	menus.hide_all()
	print("FLAT: ", style.buy_flat(0), " BIZ: ", style.buy_biz(1))
	menus.toggle_phone()
	menus._open_app("mulk")
	await get_tree().create_timer(0.4).timeout
	await _shot("/tmp/v7_mulk.png")
	menus._open_app("blog")
	await get_tree().create_timer(0.4).timeout
	await _shot("/tmp/v7_blog.png")
	menus.hide_all()
	state.day += 1
	await get_tree().create_timer(0.5).timeout
	print("V7SHOTS money=", state.money, " mood=", style.mood_name(), " short=", UI.short(1250000), " ", UI.short(2000000000))
	get_tree().quit()

## v0.6 tekshiruvi: telefon, bildirishnoma, qo'ng'iroq, pauza, moyka, bayram, to'y, ifloslik.
func _v6_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.sim = true
	state.passport = true
	state.phone_number = "+998 90 123 45 67"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	state.hour = 12.0
	_update_env(true)
	await get_tree().create_timer(0.8).timeout
	state.message("Sardor", "Oshna, kechqurun choyxonada uchrashamizmi?")
	await get_tree().create_timer(0.9).timeout
	await _shot("/tmp/v6_banner.png")
	menus.toggle_phone()
	await get_tree().create_timer(0.5).timeout
	await _shot("/tmp/v6_phone.png")
	menus._open_app("sozlama")
	await get_tree().create_timer(0.3).timeout
	await _shot("/tmp/v6_phone_settings.png")
	menus.hide_all()
	phone.incoming("Ona", [["Ona", "Bolam, ovqatlandingmi?"], ["Siz", "Ha, oyijon."]])
	await get_tree().create_timer(0.5).timeout
	await _shot("/tmp/v6_call.png")
	phone._decline()
	pause(true)
	await get_tree().create_timer(0.4).timeout
	var tabs: TabContainer = menus.panel_node.find_children("*", "TabContainer", true, false)[0]
	tabs.current_tab = 2
	await get_tree().create_timer(0.3).timeout
	await _shot("/tmp/v6_pause.png")
	pause(false)
	# ifloslik
	state.dirt[state.car] = 1.0
	acts.apply_dirt()
	var mp: Vector2 = Vector2(-60, -265)
	for pz in poi_list():
		if pz["id"] == "moyka":
			mp = pz["pos"]
	car.reset_to(Vector3(mp.x, 0, mp.y + 8.0), 0.0)
	_snap_camera()
	await get_tree().create_timer(1.0).timeout
	await _shot("/tmp/v6_dirty.png")
	acts.wash(true)
	await get_tree().create_timer(0.4).timeout
	await _shot("/tmp/v6_clean.png")
	# bayram va to'y (Navro'z emas: 3-hafta kuni to'y)
	state.day = 22 + 1    # Mustaqillik kuni: (day-1)%40 == 22
	state.hour = 20.5
	acts._day = -1
	await get_tree().create_timer(0.3).timeout
	acts.event = "toy"
	acts._build_event()
	_update_env(true)
	free_cam = true
	var y: Vector3 = acts._yard()
	cam.position = y + Vector3(14, 5, 14)
	cam.look_at(y + Vector3(0, 1.5, 0), Vector3.UP)
	await get_tree().create_timer(1.0).timeout
	await _shot("/tmp/v6_toy.png")
	cam.position = Vector3(232, 4, -205)
	cam.look_at(Vector3(40, 80, 40), Vector3.UP)
	for i in 6:
		acts._fw_t = 0.0
		acts._fireworks(0.1)
	await get_tree().create_timer(0.9).timeout
	await _shot("/tmp/v6_holiday.png")
	print("V6SHOTS holiday=", acts.holiday, " event=", acts.event, " skills=", acts.skills_text())
	get_tree().quit()

## v0.5 tekshiruvi: radar, raqamlar, choyxona, bezorilar, charchoq.
func _life_shots() -> void:
	start_game(3, true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	state.hour = 11.0
	_update_env(true)
	state.hunger = 64.0
	state.energy = 38.0
	car.reset_to(Vector3(244, 0, 96), 0.0)
	_snap_camera()
	await get_tree().create_timer(1.5).timeout
	await _shot("/tmp/life_hud.png")
	free_cam = true
	cam.position = car.position + Vector3(-1.2, 1.1, -3.2)
	cam.look_at(car.position + Vector3(0, 0.5, 0), Vector3.UP)
	await get_tree().create_timer(0.6).timeout
	await _shot("/tmp/life_plate.png")
	cam.position = Vector3(244, 2.0, 108)
	cam.look_at(Vector3(249.5, 4.0, 120), Vector3.UP)
	await get_tree().create_timer(0.6).timeout
	await _shot("/tmp/life_radar.png")
	var ch: Vector3 = city.poi_nodes["choyxona"]
	cam.position = ch + Vector3(-14, 4, -8)
	cam.look_at(ch + Vector3(0, 4, 24), Vector3.UP)
	await get_tree().create_timer(0.6).timeout
	await _shot("/tmp/life_choyxona.png")
	free_cam = false
	menus.open_shop("choyxona")
	await get_tree().create_timer(0.6).timeout
	await _shot("/tmp/life_menu.png")
	menus.hide_all()
	# kechasi Chilonzor hovlisi: bezorilar
	state.hour = 22.5
	_update_env(true)
	car.reset_to(Vector3(330, 0, -300), 0.0)
	_exit_car()
	foot.position = Vector3(362, 0.3, -366)
	cam_yaw = PI
	_snap_camera()
	life._gang_cool = 0.0
	await get_tree().create_timer(7.0).timeout
	free_cam = true
	var gl: Vector3 = foot.position
	if not life.gang.is_empty():
		gl = (life.gang[0]["node"] as Node3D).position
	var mid: Vector3 = (foot.position + gl) * 0.5
	var sd: Vector3 = (gl - foot.position).cross(Vector3.UP).normalized()
	cam.position = mid + sd * 6.0 + Vector3.UP * 3.0
	cam.look_at(mid + Vector3.UP * 1.0, Vector3.UP)
	await get_tree().create_timer(0.3).timeout
	await _shot("/tmp/life_gang.png")
	free_cam = false
	state.energy = 6.0
	await get_tree().create_timer(0.5).timeout
	await _shot("/tmp/life_tired.png")
	state.energy = 70.0
	econ.receipt(250000, "Tezlik 104 km/soat (radar)")
	state.bills.append({"text": "Kommunal", "sum": 180000, "due": state.day + 5})
	state.tax_due = 96000
	menus.toggle_phone()
	menus._phone_app = "bank"
	menus._refresh()
	await get_tree().create_timer(0.5).timeout
	await _shot("/tmp/life_bank.png")
	menus._phone_app = "stats"
	menus._refresh()
	await get_tree().create_timer(0.3).timeout
	await _shot("/tmp/life_stats.png")
	menus.hide_all()
	menus.open_shop("dealer")
	await get_tree().create_timer(0.8).timeout
	await _shot("/tmp/life_dealer.png")
	menus.hide_all()
	print("LIFESHOTS gang=", life.gang_state, " cams=", life.cams.size())
	get_tree().quit()

func _autotest() -> void:
	start_game(3, true)
	print("AUTOTEST start money=", state.money, " mode=", mode)
	Input.action_press("gas")
	await get_tree().create_timer(2.0).timeout
	Input.action_release("gas")
	print("AUTOTEST perf process_ms=", Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, " physics_ms=", Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, " objects=", Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	print("AUTOTEST drove pos=", car.position, " v=", car.v, " fuel=", cur_fuel())
	# old tomondan kuchli zarba: fara sinadi, ta'mirdan keyin tiklanadi (1077)
	var hp0 := cur_health()
	car.hit_dir = -car.forward()
	apply_impact(12.0)
	print("AUTOTEST lamp parts=", state.parts.get(state.car, {}).get("hl", 0), " ok=", int(state.parts.get(state.car, {}).get("hl", 0)) == 1)
	print("AUTOTEST dent n=", state.parts.get(state.car, {}).get("dents", []).size(), " crack=", state.parts.get(state.car, {}).has("crack"))
	state.parts.erase(state.car)
	car.refresh_damage()
	state.health[state.car] = hp0
	# piyoda
	car.v = 0.0
	_exit_car()
	print("AUTOTEST mode after exit=", mode)
	Input.action_press("gas")
	await get_tree().create_timer(1.0).timeout
	Input.action_release("gas")
	print("AUTOTEST foot pos=", foot.position, " speed=", foot.speed)
	foot.position = car.position + Vector3(1.5, 0, 0)
	_try_enter_car()
	print("AUTOTEST mode after enter=", mode)
	# hujjatlar
	menus.buy_passport()
	menus.buy_sim()
	print("AUTOTEST passport=", state.passport, " sim=", state.sim, " number=", state.phone_number, " money=", state.money)
	# navigator
	set_waypoint(Vector2(360, 305))
	await get_tree().create_timer(1.0).timeout
	print("AUTOTEST route pts=", route.size(), " nav=", nav_text())
	# taksi ishi
	jobs.start("taxi")
	print("AUTOTEST job=", jobs.kind, " text=", jobs.task_text())
	var s0: Vector2 = jobs.stages[0]["pos"]
	car.reset_to(Vector3(s0.x, 0, s0.y), 0.0)
	await get_tree().create_timer(2.2).timeout
	print("AUTOTEST stage=", jobs.cur)
	var s1: Vector2 = jobs.stages[1]["pos"]
	var m0: int = state.money
	car.reset_to(Vector3(s1.x, 0, s1.y), 0.0)
	await get_tree().create_timer(1.6).timeout
	print("AUTOTEST taxi paid=", state.money - m0)
	jobs.stop(true)
	# Damoq vaqtinchalik mashina
	jobs.start("damoq")
	print("AUTOTEST damoq car=", car.spec["name"], " temp=", temp_vehicle)
	jobs.stop(true)
	print("AUTOTEST restored car=", car.spec["name"], " temp=", temp_vehicle)
	# militsiya
	police.violation("Test", 2, 0, true)
	await get_tree().create_timer(0.5).timeout
	print("AUTOTEST wanted=", police.wanted, " pursuers=", police.pursuers.size())
	arrest(2)
	print("AUTOTEST prison=", in_prison, " mode=", mode)
	in_prison = 0.05
	await get_tree().create_timer(0.3).timeout
	print("AUTOTEST released prison=", in_prison, " foot=", foot.position)
	# tuning va zapravka
	state.money = 50000000
	menus.buy_tuning("engine", 1, 1000000)
	menus.refuel("fuel")
	print("AUTOTEST tune=", state.tune(state.car), " fuel=", cur_fuel())
	menus.buy_car(4)
	print("AUTOTEST owned=", state.owned)
	print("AUTOTEST promo=", menus.redeem("TOSHKENT"), " money=", state.money)
	print("AUTOTEST promo2=", menus.redeem("BOYVACHCHA"), " money=", state.money, " short=", UI.short(state.money))
	state.money -= 1000000000000
	# ob-havo va vaqt
	state.hour = 23.0
	_update_env(true)
	print("AUTOTEST night=", nt, " weather=", weather.weather)
	save_game()
	var st2 = GameState.new()
	print("AUTOTEST load=", st2.load_slot(3), " money=", st2.money, " owned=", st2.owned)
	print("AUTOTEST slot_info=", GameState.slot_info(3))
	await _open_test()
	await _inter_test()
	print("AUTOTEST DONE")
	get_tree().quit()

## Yangi boshlanish sinovi: piyoda start, pasport, SIM, avtomaktab, imtihon, birinchi mashina.
func _open_test() -> void:
	force_new_start = true
	start_game(2, true)
	force_new_start = false
	_shx_report()
	print("OPENTEST start mode=", mode, " locked=", state.car_locked, " car_vis=", car.visible, " mission=", state.mission)
	_try_enter_car()
	jobs.start("taxi")
	print("OPENTEST blocked mode=", mode, " job='", jobs.kind, "'")
	for i in 4:
		var m: Dictionary = story.current()
		print("OPENTEST mission ", state.mission, " ", m.get("t", ""))
		story._start(m)
		print("OPENTEST   active=", jobs.active(), " kind=", jobs.kind, " stages=", jobs.stages.size())
		await _run_stages()
		_flush_dialog()
		print("OPENTEST   menu open=", menus.visible if "visible" in menus else "?", " ", ui_open())
		menus.hide_all()
		if i == 0:
			menus.buy_passport()
		elif i == 1:
			menus.buy_sim()
	menus.hide_all()
	var m2: Dictionary = story.current()
	print("OPENTEST next=", m2.get("t", ""), " need_ok=", story._need_ok(m2), " passport=", state.passport, " sim=", state.sim)
	start_school_car()
	jobs.start("school")
	print("OPENTEST school kind=", jobs.kind, " mode=", mode, " temp=", temp_vehicle, " car_vis=", car.visible)
	await _run_stages()
	print("OPENTEST licence=", state.licence, " mode=", mode, " temp=", temp_vehicle, " car_vis=", car.visible)
	# metro syujeti: Chorsu -> G'afur G'ulom (bekatlar Shayxontohur ichida)
	var mm: Dictionary = story.current()
	print("OPENTEST mission ", state.mission, " ", mm.get("t", ""), " need_ok=", story._need_ok(mm))
	story._start(mm)
	print("OPENTEST   metro stages=", jobs.stages.size(), " p0=", jobs.stages[0]["pos"] if jobs.stages.size() > 0 else null)
	await _run_stages()
	_flush_dialog()
	story._start(story.current())
	print("OPENTEST gift locked=", state.car_locked, " car_vis=", car.visible, " dist=", foot.position.distance_to(car.position))
	foot.position = car.position + Vector3(1.5, 0, 0)
	_try_enter_car()
	print("OPENTEST enter mode=", mode)
	await _run_stages()
	_flush_dialog()
	print("OPENTEST next=", story.current().get("t", ""), " mission=", state.mission)
	# eski saqlash: "Guvohnoma" (11) -> "Bozordagi janjal"
	var cf := ConfigFile.new()
	cf.set_value("g", "mission", 11)
	cf.save("user://slot9.cfg")
	var old = GameState.new()
	old.load_slot(9)
	print("OPENTEST migrate 11 -> ", old.mission, " ", story.MISSIONS[old.mission]["t"])
	DirAccess.remove_absolute("user://slot9.cfg")

## Faqat Shayxontohur: spawn, joylar, metro, qamoq tuman ichidami (SHXCHECK qatorlari).
func _shx_report() -> void:
	if not real_map or not bool(city.get("shx_only")):
		return
	var pr: Rect2 = city.play_rect
	var out := []
	for id in city.real_pois:
		if not pr.has_point(city.real_pois[id]):
			out.append(id)
	for e in poi_list():
		if not pr.has_point(e["pos"]):
			out.append("list:" + String(e["id"]))
	print("SHXCHECK spawn ", city.spawn, " in=", pr.has_point(city.spawn), " prison in=", pr.has_point(prison_pos()), " metro=", city.metro.map(func(x): return x[0]), " pois=", city.real_pois.size(), " outside=", out)
	var fp := Vector3(foot.position)
	print("SHXCHECK player ", fp, " in=", pr.has_point(Vector2(fp.x, fp.z)), " district=", story.district(Vector2(fp.x, fp.z)))

## Sinov: ichki xonalar (DXM to'liq pasport jarayoni, SIM, avtomaktab, kafe, kassa, xizmat, ish vaqti).
## Har xonaga kirib, odamlar bir-biriga kirib qolmaganini tekshiradi (oraliq < 0.45 m).
func _npc_gap_test() -> void:
	force_new_start = true
	start_game(2, true)
	force_new_start = false
	interiors.instant = true
	interiors.place_entrances(true)
	state.money = 3000000
	interiors.no_auto_enter = true
	state.hour = 12.0
	var bad := 0
	for id in interiors.ROOMS:
		if id in ["metro", "home"]:
			continue
		var door: Vector3 = city.poi_nodes.get(id, Vector3(0, 0, 0))
		_place_on_foot(door + Vector3(2, 0.3, 0))
		interiors.enter(id)
		await get_tree().create_timer(0.6).timeout
		if interiors.inside != id:
			print("NPCGAP ", id, " not entered")
			continue
		var ps: Array = []
		for sk in interiors.room.find_children("*", "Skeleton3D", true, false):
			var p: Node3D = sk.get_parent() as Node3D
			if p and p.is_visible_in_tree():
				ps.append(p)
		var near: Array = []
		for i in ps.size():
			for j in range(i + 1, ps.size()):
				var a: Vector3 = ps[i].global_position
				var b: Vector3 = ps[j].global_position
				if Vector2(a.x - b.x, a.z - b.z).length() < 0.45 and absf(a.y - b.y) < 1.0:
					near.append("%s~%s @(%.1f,%.1f)" % [ps[i].name, ps[j].name, a.x - interiors.origin.x, a.z - interiors.origin.z])
		bad += near.size()
		# kamera: eshik devoriga orqa qilib turganda kamera devordan tashqariga chiqmasin
		foot.position = interiors.origin + Vector3(0.3, 0.12, 0.45)
		foot.velocity = Vector3.ZERO
		cam_yaw = 0.0
		cam_pitch = 0.25
		for k in 20:
			await get_tree().process_frame
		var cz: float = cam.global_position.z - interiors.origin.z
		if cz < 0.05:
			bad += 1
		print("NPCGAP ", id, " people=", ps.size(), " overlaps=", near.size(), " ", near, " camz=%.2f" % cz)
		interiors.leave_now()
		await get_tree().create_timer(0.2).timeout
	print("NPCGAP DONE bad=", bad)

func _inter_test() -> void:
	force_new_start = true
	start_game(2, true)
	force_new_start = false
	interiors.instant = true
	interiors.no_auto_enter = true
	interiors.place_entrances(true)
	print("INTERTEST entrances=%d/%d" % [interiors.entrances.size(), interiors.ROOMS.size()])
	for eid in interiors.entrances:
		var bs: Vector2 = interiors.entrances[eid].get("bsize", Vector2.ZERO)
		print("INTERTEST size ", eid, " room=%dx%d building=%.0fx%.0f" % [int(interiors.ROOMS[eid]["w"]), int(interiors.ROOMS[eid]["d"]), bs.x, bs.y])
	state.money = 3000000
	state.hour = 10.0
	var ok := true
	var door: Vector3 = city.poi_nodes["dxm"]
	_place_on_foot(door + Vector3(2, 0.3, 0))
	_check_poi()
	print("INTERTEST door prompt='", hud.prompt_l.text if "prompt_l" in hud else "?", "' near=", _poi_near)
	interiors.enter("dxm")
	await get_tree().create_timer(0.3).timeout
	print("INTERTEST dxm inside=", interiors.inside, " foot=", foot.position, " player_pos=", player_pos(), " seats=", interiors.seats.size(), " spots=", interiors.spots.size(), " stage=", interiors.dx.get("stage"))
	ok = ok and interiors.inside == "dxm" and player_pos().distance_to(door) < 12.0
	interiors.take_ticket()
	for i in 10:
		if interiors.dx["stage"] != "wait":
			break
		interiors._next_call()
	print("INTERTEST queue stage=", interiors.dx["stage"], " board=", interiors._board.text.replace("\n", " | "))
	var free: Dictionary = {}
	for s in interiors.seats:
		if s["free"]:
			free = s
			break
	interiors.sit(free)
	print("INTERTEST sit seated=", interiors.seated, " frozen=", interiors.frozen(), " prompt=", interiors.prompt())
	interiors.stand()
	interiors._win_cb()
	_flush_dialog()
	print("INTERTEST form panel=", interiors.panel_open, " ui_open=", ui_open())
	interiors._close_panel()
	var bad: String = interiors.submit_form({"fam": "K", "ism": "Sardor", "ota": "Akmal o'g'li", "day": 30, "mon": 2, "year": 2001, "sex": 0, "place": 0})
	var bad2: String = interiors.submit_form({"fam": "Karimov", "ism": "Sardor", "ota": "Akmal o'g'li", "day": 30, "mon": 2, "year": 2001, "sex": 0, "place": 0})
	var good: String = interiors.submit_form({"fam": "Karimov", "ism": "Sardor", "ota": "Akmal o'g'li", "day": 14, "mon": 3, "year": 2001, "sex": 0, "place": 0})
	print("INTERTEST form bad='", bad, "' bad2='", bad2, "' good='", good, "' stage=", interiors.dx["stage"])
	var m0: int = state.money
	_flush_dialog()
	_press_inter("Naqd")
	await get_tree().create_timer(0.1).timeout
	print("INTERTEST paid=", m0 - state.money, " stage=", interiors.dx["stage"])
	_flush_dialog()
	await get_tree().create_timer(1.0).timeout
	print("INTERTEST photo stage=", interiors.dx["stage"], " tries=", interiors.dx.get("tries"), " photo=", interiors.dx.get("photo") is Image, " free_cam=", free_cam)
	interiors.finger_done()
	_flush_dialog()
	_press_inter("Imzolash")
	await get_tree().create_timer(0.3).timeout
	print("INTERTEST sign strokes=", (interiors.dx.get("sign", []) as Array).size(), " stage=", interiors.dx["stage"])
	interiors._win_cb()
	_press_inter("Kartani olish")
	_flush_dialog()
	var idc: Dictionary = state.id_card
	print("INTERTEST id passport=", state.passport, " card=", idc.get("no"), " pinfl=", idc.get("pinfl"), " len=", String(idc.get("pinfl", "")).length(), " name=", idc.get("fam"), " ", idc.get("ism"), " until=", idc.get("until"))
	ok = ok and state.passport and String(idc.get("pinfl", "")).length() == 14
	save_game()
	print("INTERTEST save inside player_pos=", state.player_pos, " door=", door)
	interiors.leave_now()
	print("INTERTEST left inside='", interiors.inside, "' foot=", foot.position, " sun=", sun.visible)
	# SIM
	_place_on_foot(city.poi_nodes["sim"] + Vector3(2, 0.3, 0))
	interiors.enter("sim")
	interiors._sim_talk()
	_flush_dialog()
	_press_inter("+998")
	_press_inter("Start")
	_press_inter("Imzolash")
	_press_inter("Naqd")
	await get_tree().create_timer(0.3).timeout
	_flush_dialog()
	print("INTERTEST sim=", state.sim, " number=", state.phone_number, " tarif=", state.stats.get("tarif", ""))
	ok = ok and state.sim and String(state.stats.get("tarif", "")) == "Start"
	interiors.leave_now()
	# Avtomaktab
	_place_on_foot(city.poi_nodes["school"] + Vector3(2, 0.3, 0))
	interiors.enter("school")
	interiors._school_reg()
	_flush_dialog()
	_press_inter("Naqd")
	var pc: Dictionary = {}
	for s in interiors.seats:
		if s["free"] and s["kind"] == "pc":
			pc = s
			break
	interiors.sit(pc)
	print("INTERTEST school paid_used=", not interiors._school_paid, " menu=", menus.cur, " seated=", interiors.seated)
	ok = ok and menus.cur == "shop_school"
	menus.hide_all()
	interiors.stand()
	interiors.leave_now()
	# Kafe (ofitsiant)
	_place_on_foot(city.poi_nodes["osh"] + Vector3(2, 0.3, 0))
	interiors.enter("osh")
	state.hunger = 20.0
	var cs: Dictionary = {}
	for s in interiors.seats:
		if s["free"]:
			cs = s
			break
	var m1: int = state.money
	interiors.sit(cs)
	await get_tree().create_timer(0.5).timeout
	_flush_dialog()
	print("INTERTEST cafe stage=", interiors.cafe.get("stage"), " panel=", interiors.panel_open)
	_press_inter("Palov")
	await get_tree().create_timer(0.8).timeout
	print("INTERTEST cafe after order stage=", interiors.cafe.get("stage"))
	_press_inter("To'lash + 5")
	print("INTERTEST cafe hunger=", state.hunger, " paid=", m1 - state.money, " stage='", interiors.cafe.get("stage", ""), "'")
	ok = ok and float(state.hunger) > 60.0
	interiors.stand()
	interiors.leave_now()
	# Kassa (fast-fud)
	_place_on_foot(city.poi_nodes["fastfud"] + Vector3(2, 0.3, 0))
	interiors.enter("fastfud")
	state.hunger = 20.0
	var q0: int = interiors.queue.size()
	interiors._counter_cb()
	# navbat bo'lsa panel oldingilar xizmat olgandan keyin ochiladi
	for i in 60:
		if interiors._panel != null:
			break
		await get_tree().create_timer(0.05).timeout
	print("INTERTEST fastfud queue=", q0, " left=", interiors.queue.size())
	_press_inter("Lavash")
	await get_tree().create_timer(0.3).timeout
	interiors._counter_cb()
	var fs: Dictionary = {}
	for s in interiors.seats:
		if s["free"]:
			fs = s
			break
	interiors.sit(fs)
	await get_tree().create_timer(0.3).timeout
	print("INTERTEST fastfud hunger=", state.hunger, " stage='", interiors.cafe.get("stage", ""), "'")
	ok = ok and float(state.hunger) > 50.0
	interiors.stand()
	interiors.leave_now()
	# xizmatlar
	for id in ["post", "hospital", "police", "kiyim", "sartarosh", "sport", "kino", "choyxona", "kabob", "somsa"]:
		_place_on_foot(city.poi_nodes.get(id, door) + Vector3(2, 0.3, 0))
		state.hour = 12.0
		var e: bool = interiors.enter(id)
		var nn: int = interiors.room.get_child_count() if interiors.room else 0
		if interiors.ROOMS[id]["k"] == "service":
			interiors._service(id)
		print("INTERTEST room ", id, " entered=", e, " nodes=", nn, " seats=", interiors.seats.size(), " menu=", menus.cur)
		ok = ok and e
		menus.hide_all()
		interiors.leave_now()
	ok = await _flow_test() and ok
	# kino: chipta -> zaldagi o'rindiq -> film -> chiroq yonadi
	_place_on_foot(city.poi_nodes.get("kino", door) + Vector3(2, 0.3, 0))
	state.hour = 14.0
	interiors.enter("kino")
	var k0: int = int(state.stats.get("kino", 0))
	var kcs: Dictionary = {}
	for s in interiors.seats:
		if String(s.get("kind", "")) == "cinema" and s["free"]:
			kcs = s
			break
	interiors.sit(kcs)
	var no_ticket: bool = not interiors.seated
	interiors.buy_ticket("\"Kulgi ustasi\" (komediya)", 40000)
	interiors.sit(kcs)
	for i in 40:
		if interiors.cafe.get("stage", "") != "film":
			break
		await get_tree().create_timer(0.05).timeout
	print("INTERTEST kino screens=", interiors.cinema_screens.size(), " no_ticket_refused=", no_ticket, " watched=", int(state.stats.get("kino", 0)) - k0, " seated=", interiors.seated)
	ok = ok and no_ticket and int(state.stats.get("kino", 0)) == k0 + 1 and not interiors.seated
	interiors.leave_now()
	# pochta: qadoqlash -> tarozi -> manzil -> to'lov -> trek SMS; 3 kundan keyin onadan posilka olish
	_place_on_foot(city.poi_nodes.get("post", door) + Vector3(2, 0.3, 0))
	state.hour = 11.0
	var pas0: bool = state.passport
	state.passport = true
	interiors.enter("post")
	var pf = interiors.flow
	var ps0: int = int(state.stats.get("posts_sent", 0))
	var fr0: int = int(state.fridge)
	pf.svc["stage"] = "pack"
	await pf._post_pack()
	var st_w: String = pf.svc.get("stage", "")
	await pf._post_weigh()
	interiors._close_panel()
	pf.svc["stage"] = "pay"
	pf.svc["city"] = "Samarqand"
	pf.svc["price"] = 30000
	pf._post_talk()
	for i in 60:
		if int(state.stats.get("posts_sent", 0)) > ps0:
			break
		await get_tree().create_timer(0.05).timeout
	var due: int = int(state.stats.get("parcel_due", 0))
	state.day = due
	pf._post_receive()
	for i in 200:
		if int(state.fridge) > fr0:
			break
		await get_tree().create_timer(0.05).timeout
	print("INTERTEST post weigh_stage=", st_w, " sent=", int(state.stats.get("posts_sent", 0)) - ps0, " due_ok=", due > 0, " got=", int(state.fridge) - fr0, " lock=", interiors.lock)
	ok = ok and st_w == "weigh" and int(state.stats.get("posts_sent", 0)) == ps0 + 1 and int(state.fridge) == fr0 + 2 and not interiors.lock
	interiors.leave_now()
	# kasalxona: ro'yxat -> tablo -> 1-xona bemor stuli -> ko'rik -> retsept -> dorixona
	_place_on_foot(city.poi_nodes.get("hospital", door) + Vector3(2, 0.3, 0))
	state.hour = 10.0
	interiors.enter("hospital")
	var hf = interiors.flow
	var sick0: int = int(state.sick)
	state.sick = 1
	await hf._hosp_register("cold")
	var h_call: String = hf.svc.get("stage", "")
	if interiors.doc_rooms.size() > 0:
		interiors.sit(interiors.doc_rooms[0]["chair"])
	for i in 100:
		if hf.svc.get("stage", "") == "pharm":
			break
		await get_tree().create_timer(0.05).timeout
	var h_rx: String = hf.svc.get("stage", "")
	hf._hosp_pharm()
	for i in 60:
		if int(state.sick) == 0:
			break
		await get_tree().create_timer(0.05).timeout
	print("INTERTEST hospital docs=", interiors.doc_rooms.size(), " called=", h_call, " rx=", h_rx, " cured=", int(state.sick) == 0, " seated=", interiors.seated)
	ok = ok and h_call == "call" and h_rx == "pharm" and int(state.sick) == 0 and not interiors.seated
	state.sick = sick0
	interiors.leave_now()
	# militsiya: ariza -> tergovchi xonasi -> yozish, muhr -> raqam SMS; jarimalarni kassada to'lash
	_place_on_foot(city.poi_nodes.get("police", door) + Vector3(2, 0.3, 0))
	interiors.enter("police")
	var plf = interiors.flow
	var rp0: int = int(state.stats.get("reports", 0))
	plf.svc = {"id": "police", "stage": "report", "rep": plf.REPORTS[0]}
	if not interiors.police_office.is_empty():
		interiors.sit(interiors.police_office["chair"])
	for i in 100:
		if int(state.stats.get("reports", 0)) > rp0:
			break
		await get_tree().create_timer(0.05).timeout
	var un0: Array = state.unpaid.duplicate(true)
	state.unpaid = [{"text": "Tezlik", "sum": 100000, "due": state.day + 5}]
	var mo0: int = int(state.money)
	plf._pay("Leytenant", econ.fines_total(), "IIB: jarima", "test", func(): state.unpaid.clear())
	for i in 60:
		if state.unpaid.is_empty():
			break
		await get_tree().create_timer(0.05).timeout
	print("INTERTEST police office=", not interiors.police_office.is_empty(), " report=", int(state.stats.get("reports", 0)) - rp0, " fines_paid=", state.unpaid.is_empty(), " money-=", mo0 - int(state.money), " seated=", interiors.seated)
	ok = ok and int(state.stats.get("reports", 0)) == rp0 + 1 and state.unpaid.is_empty() and not interiors.seated
	state.unpaid = un0
	state.passport = pas0
	interiors.leave_now()
	# yopilish: 15 daqiqa oldin ogohlantirish, keyin chiroq o'chadi va chiqarib yuboriladi
	state.hour = 20.8
	_place_on_foot(city.poi_nodes.get("somsa", door) + Vector3(2, 0.3, 0))
	interiors.enter("somsa")
	await get_tree().create_timer(0.2).timeout
	var c_warn: int = interiors._close_st
	state.hour = 21.05
	await get_tree().create_timer(0.3).timeout
	var c_dark: int = interiors._close_st
	for i in 160:
		if interiors.inside == "":
			break
		await get_tree().create_timer(0.05).timeout
	print("INTERTEST closing warn=", c_warn, " dark=", c_dark, " out=", interiors.inside == "")
	ok = ok and c_warn == 1 and c_dark == 2 and interiors.inside == ""
	interiors.leave_now()
	# ish vaqti
	state.hour = 22.0
	var d0: int = state.day
	_place_on_foot(door + Vector3(2, 0.3, 0))
	var pr: String = interiors.door_prompt("dxm")
	var e2: bool = interiors.enter("dxm")
	print("INTERTEST closed prompt='", pr, "' entered=", e2, " hour=", state.hour, " day+", state.day - d0)
	ok = ok and not e2 and float(state.hour) < 9.0
	# eshik oldiga yo'ldan to'siqsiz borish mumkinmi (hovli devorlari, panjaralar)
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	for id in interiors.ROOMS:
		if not city.poi_nodes.has(id):
			continue
		var pp: Vector3 = city.poi_nodes[id]
		var rd := on_road(Vector2(pp.x, pp.z))
		var q := PhysicsRayQueryParameters3D.create(Vector3(rd.x, 1.0, rd.y), Vector3(pp.x, 1.0, pp.z))
		q.exclude = [foot.get_rid()]
		var hit := space.intersect_ray(q)
		print("INTERTEST door ", id, " road->door ", "%.1f m" % Vector2(rd.x, rd.y).distance_to(Vector2(pp.x, pp.z)), " blocked=", not hit.is_empty(),
			(" by " + str(hit["collider"].get_parent().name if hit["collider"].get_parent() else hit["collider"].name) + " at %.1f m" % Vector3(rd.x, 1.0, rd.y).distance_to(hit["position"])) if not hit.is_empty() else "")
	interiors.instant = false
	interiors.no_auto_enter = false
	print("INTERTEST RESULT ", "OK" if ok else "FAIL")

## Sartarosh, kiyim do'koni, sport zal: qadamma-qadam jarayon (service_flows.gd), to'lov kassada, chek SMS.
## Pochta/kasalxona/militsiya jarayoni o'rtasidan rasm: tarozida quti, shifokor ko'rigi, tergovchiga ariza.
func _flow_shot(id: String) -> void:
	var fl = interiors.flow
	if fl == null:
		return
	var pas0: bool = state.passport
	state.passport = true
	interiors.instant = false
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	match id:
		"post":
			fl.svc = {"id": "post", "stage": "weigh", "kg": 2.35}
			Humanoid.prop(foot.model, "box", true)
			var cz := float(interiors.ROOMS["post"]["d"]) - 2.2
			foot.position = interiors.origin + Vector3(1.4, 0.05, cz - 0.9)
			foot.facing = 0.0
			foot.model.rotation.y = 0.0
			fl._scale_lbl.text = "2.35 kg"
			a = foot.position
			b = interiors.origin + Vector3(0.0, 0.0, cz + 0.7)
		"hospital":
			fl.svc = {"id": "hospital", "stage": "call", "kind": "cold", "ticket": "A-14", "room": "1-xona"}
			state.sick = 1
			var ch: Dictionary = interiors.doc_rooms[0]["chair"]
			interiors.sit(ch)
			a = ch["p"]
			b = (interiors.doc_rooms[0]["npc"] as Node3D).global_position
		"police":
			fl.svc = {"id": "police", "stage": "report", "rep": fl.REPORTS[0]}
			var ch: Dictionary = interiors.police_office["chair"]
			interiors.sit(ch)
			a = ch["p"]
			b = (interiors.police_office["npc"] as Node3D).global_position
	await get_tree().create_timer(3.2).timeout
	var mid := (a + b) * 0.5
	var dir := (b - a)
	dir.y = 0.0
	dir = dir.normalized()
	var perp := dir.cross(Vector3.UP)
	free_cam = true
	# xodim yelkasi ortidan o'yinchiga qarab
	cam.global_position = b + dir * 0.85 + perp * 0.45 + Vector3(0, 1.6, 0)
	cam.look_at(mid - dir * 0.3 + Vector3(0, 0.85, 0), Vector3.UP)
	if id == "post":
		cam.global_position = mid + perp * 1.25 - dir * 0.4 + Vector3(0, 1.55, 0)
		cam.look_at(mid + Vector3(0, 0.9, 0), Vector3.UP)
	cam.reset_physics_interpolation()
	for i in 10:
		await get_tree().process_frame
	await _shot("/tmp/inter_%s_jarayon.png" % id)
	for i in 120:
		if not interiors.seated:
			break
		await get_tree().create_timer(0.1).timeout
	interiors.stand()
	Humanoid.prop(foot.model, "", false)
	interiors.instant = true
	state.passport = pas0
	state.sick = 0
	free_cam = false

func _flow_test() -> bool:
	var HeroS = preload("res://scripts/hero.gd")
	var hero0: Dictionary = state.hero
	state.hero = HeroS.default_hero()
	foot.set_hero(state.hero)
	state.money = 3000000
	state.energy = 100.0
	state.hour = 12.0
	var ok := true
	# sartarosh: gaplashish -> kreslo -> buyurtma -> qirqish -> kassa
	_place_on_foot(city.poi_nodes.get("sartarosh", Vector3.ZERO) + Vector3(2, 0.3, 0))
	interiors.enter("sartarosh")
	interiors._talk("sartarosh")
	var bs: Dictionary = {}
	for s in interiors.seats:
		if s["kind"] == "barber":
			bs = s
	interiors.sit(bs)
	await get_tree().create_timer(0.3).timeout
	var bmenu: String = menus.cur
	var m0: int = state.money
	if menus.barber_order.is_valid():
		menus.barber_order.call("hair", "kirpi", econ.price(60000), "Kirpi")
	await get_tree().create_timer(0.6).timeout
	var bst: String = interiors.flow.svc.get("stage", "")
	var unpaid: bool = state.money == m0
	interiors._talk("sartarosh")
	await get_tree().create_timer(0.3).timeout
	print("INTERTEST flow barber menu=", bmenu, " after_cut=", bst, " unpaid_before_till=", unpaid, " hair=", state.hero["hair"], " paid=", m0 - state.money, " stage='", interiors.flow.svc.get("stage", ""), "'")
	ok = ok and bmenu == "shop_sartarosh" and bst == "pay" and unpaid and state.hero["hair"] == "kirpi" and m0 - state.money == econ.price(60000)
	interiors.leave_now()
	# kiyim: kiyinish xonasi -> tanlash -> kassa
	_place_on_foot(city.poi_nodes.get("kiyim", Vector3.ZERO) + Vector3(2, 0.3, 0))
	interiors.enter("kiyim")
	interiors.flow.cabin_enter()
	await get_tree().create_timer(0.2).timeout
	var kmenu: String = menus.cur
	var top0: String = state.hero["top"]
	var top1: String = HeroS.TOPS[1][0] if HeroS.TOPS[0][0] == top0 else HeroS.TOPS[0][0]
	if not menus._fit_try.is_empty():
		menus._fit_try["hero"]["top"] = top1
	var cost: int = menus._fit_cost()
	menus._fit_pay = {"hero": (menus._fit_try["hero"] as Dictionary).duplicate(true), "cost": cost}
	menus._close()
	await get_tree().create_timer(0.3).timeout
	var kst: String = interiors.flow.svc.get("stage", "")
	m0 = state.money
	interiors._talk("kiyim")
	await get_tree().create_timer(0.3).timeout
	print("INTERTEST flow fitting menu=", kmenu, " cost=", cost, " stage_after_cabin=", kst, " top=", state.hero["top"], " paid=", m0 - state.money)
	ok = ok and kmenu == "shop_kiyim" and kst == "pay" and state.hero["top"] == top1 and m0 - state.money == cost and cost > 0
	interiors.leave_now()
	# sport: to'lov -> 3 mashq
	_place_on_foot(city.poi_nodes.get("sport", Vector3.ZERO) + Vector3(2, 0.3, 0))
	interiors.enter("sport")
	var mu0 := float(state.hero["body"]["muscle"])
	m0 = state.money
	interiors._talk("sport")
	await get_tree().create_timer(0.3).timeout
	var gst: String = interiors.flow.svc.get("stage", "")
	for k in ["lift", "mat", "bag"]:
		interiors.flow.exercise(k)
		await get_tree().create_timer(0.2).timeout
	print("INTERTEST flow gym after_pay=", gst, " paid=", m0 - state.money, " muscle ", mu0, "->", state.hero["body"]["muscle"], " stage='", interiors.flow.svc.get("stage", ""), "'")
	ok = ok and gst == "paid" and float(state.hero["body"]["muscle"]) > mu0 and m0 - state.money == econ.price(60000)
	interiors.leave_now()
	# qiz qahramon: ayol tanasi, ot dumi, kurtka bilan quriladi
	var fh: Dictionary = HeroS.default_hero()
	HeroS.set_sex(fh, 1)
	fh["hair"] = "ot_dumi"
	fh["top"] = "kurtka"
	var t0 := Time.get_ticks_msec()
	foot.set_hero(fh)
	var parts: Dictionary = foot.model.get_meta("hero_parts", {}) if foot.model else {}
	var fem_ok := parts.has("top") and parts.has("hair") and parts.has("cards")
	print("INTERTEST flow female parts=", parts.keys(), " build_ms=", Time.get_ticks_msec() - t0, " ota=", fh["ota"])
	ok = ok and fem_ok
	state.hero = hero0
	foot.set_hero(hero0)
	return ok

## Skrinshotlar: har xona o'yin kamerasidan va umumiy ko'rinish, DXM anketa va ID karta.
func _inter_shots() -> void:
	start_game(2, true)
	interiors.instant = true
	interiors.no_auto_enter = true
	interiors.place_entrances(true)
	state.hour = 11.0
	state.money = 3000000
	_update_env(true)
	var only := OS.get_environment("INTER_ONLY")
	var pv := OS.get_environment("PREVIEW") != ""
	if pv:
		settings.data["quality"] = 3
		settings.apply()
	for id in ["dxm", "sim", "school", "choyxona", "osh", "kabob", "fastfud", "somsa", "post", "hospital", "police", "kiyim", "sartarosh", "sport", "kino", "chorsu_ichi", "nonvoy", "guzar_choy", "tuning", "moyka", "texkorik"]:
		if only != "" and not id in only.split(","):
			continue
		_place_on_foot(city.poi_nodes.get(id, Vector3.ZERO) + Vector3(2, 0.3, 0))
		if interiors.entrances.has(id):
			var en: Dictionary = interiors.entrances[id]
			var nn: Vector3 = en["n"]
			_place_on_foot(en["door"] + nn * 4.2 + nn.cross(Vector3.UP) * 0.8 + Vector3(0, 0.3, 0))
			foot.facing = atan2(-nn.x, -nn.z)
			foot.rotation.y = foot.facing
			if id in ["tuning", "moyka", "texkorik"]:   # mashina xizmati: o'z mashinasi eshik oldida bo'lishi kerak
				car.reset_to(en["door"] + nn * 7.0, 0.0)
		state.hour = 11.0
		if pv:
			_snap_camera()
			for i in 40:
				_check_poi()
				await get_tree().process_frame
			await _shot("/tmp/inter_%s_0out.png" % id)
		interiors.enter(id)
		foot.position += Vector3(0, 0, 1.5)
		_snap_camera()
		for i in 30:
			await get_tree().process_frame
		await _shot("/tmp/inter_%s_a.png" % id)
		var r: Dictionary = interiors.ROOMS[id]
		free_cam = true
		cam.global_position = interiors.origin + Vector3(float(r["w"]) / 2.0 - 0.6, 3.3, 0.6)
		cam.look_at(interiors.origin + Vector3(-1.0, 0.8, float(r["d"]) * 0.62), Vector3.UP)
		if id == "chorsu_ichi":   # dumaloq zal: eshik oldidan gumbaz tomonga
			cam.global_position = interiors.origin + Vector3(3.0, 3.2, 6.0)
			cam.look_at(interiors.origin + Vector3(-2.0, 3.5, float(r["d"]) * 0.5 + 6.0), Vector3.UP)
		cam.reset_physics_interpolation()
		for i in 12:
			await get_tree().process_frame
		await _shot("/tmp/inter_%s_b.png" % id)
		if id in ["hospital", "police", "post"]:
			await _flow_shot(id)
		if pv and interiors.focus != null and is_instance_valid(interiors.focus):
			# ishchi yaqindan: yuzi tomonidan, biroz yonidan
			var fn: Node3D = interiors.focus
			var fz: Vector3 = fn.global_transform.basis.z
			var fx: Vector3 = fn.global_transform.basis.x
			free_cam = true
			cam.global_position = fn.global_position + fz * 0.9 + fx * 1.7 + Vector3(0, 1.6, 0)
			cam.look_at(fn.global_position + fz * 0.5 + Vector3(0, 1.0, 0), Vector3.UP)
			cam.reset_physics_interpolation()
			for i in 12:
				await get_tree().process_frame
			await _shot("/tmp/inter_%s_ishchi.png" % id)
		if pv and id == "tuning":
			# ko'targich ko'tariladi, ta'mir: vaqt o'tadi, holat 100, SMS (car_places.gd)
			state.health[state.car] = 60.0
			state.parts[state.car] = {"hl": 1}
			var CP = preload("res://scripts/car_places.gd")
			CP._raise(true)
			await get_tree().create_timer(2.6).timeout
			await _shot("/tmp/inter_tuning_lift.png")
			var h0: float = state.hour
			await CP._repair(CP.repair_price())
			print("CARPLACE repair hp=", state.health[state.car], " parts=", state.parts.get(state.car, {}), " hour ", h0, "->", state.hour, " msg=", state.messages[0]["from"])
		if pv and id == "texkorik":
			# ko'rik: avval singan fara bilan o'tmaydi, qayta tekshiruv bepul; keyin OSAGO + KASKO va KASKO bilan ta'mir ulushi
			var CI = preload("res://scripts/car_inspect.gd")
			state.licence = true
			state.parts[state.car] = {"hl": 1}
			var m0: int = int(state.money)
			CI._tex_start()
			await get_tree().create_timer(9.0).timeout
			await _shot("/tmp/inter_texkorik_stend.png")
			await get_tree().create_timer(9.0).timeout
			print("CARPLACE tex1 paid=", m0 - int(state.money), " docs=", state.car_docs.get(state.car, {}), " msg=", state.messages[0]["text"])
			state.parts.erase(state.car)
			var m1: int = int(state.money)
			CI._tex_start()
			await get_tree().create_timer(18.5).timeout
			await _shot("/tmp/inter_texkorik_tablo.png")
			print("CARPLACE tex2 paid=", m1 - int(state.money), " valid=", CI.valid(state, "tex"), " msg=", state.messages[0]["text"])
			for kind in ["osago", "kasko"]:
				var dd: Dictionary = state.car_docs[state.car]
				dd[kind] = int(state.day) + CI.DAYS
			print("CARPLACE ins kasko=", CI.valid(state, "kasko"), " share=", CI.player_share(state, 1000000, false))
		if pv and id == "moyka":
			state.dirt[state.car] = 0.8
			var CP2 = preload("res://scripts/car_places.gd")
			acts.wash(false)
			CP2._wash_show(false)
			await get_tree().create_timer(2.0).timeout
			await _shot("/tmp/inter_moyka_foam.png")
			await get_tree().create_timer(3.5).timeout
			await _shot("/tmp/inter_moyka_water.png")
			print("CARPLACE wash dirt=", acts.dirt())
		if pv:
			# har bir xona ichidan va yuqoridan reja (shiftsiz)
			for k in interiors.annex_rooms.size():
				var ar: Dictionary = interiors.annex_rooms[k]
				var sx: float = ar["side"]
				var dx: float = absf((ar["door"] as Vector3).x)
				var z0: float = ar["z0"]
				var z1: float = ar["z1"]
				var gz: float = (ar["door"] as Vector3).z
				var cz := z1 - 0.3 if gz - z0 < z1 - gz else z0 + 0.3
				cam.global_position = interiors.origin + Vector3(sx * (dx + 0.3), 2.4, cz)
				cam.look_at(interiors.origin + Vector3(sx * (dx + float(ar["deep"]) * 0.75), 0.6, (z0 + z1) / 2.0), Vector3.UP)
				cam.reset_physics_interpolation()
				for i in 8:
					await get_tree().process_frame
				await _shot("/tmp/inter_%s_r%d.png" % [id, k + 1])
			for c in interiors.ceilings:
				c.visible = false
			var span := float(r["w"]) + 16.0
			cam.global_position = interiors.origin + Vector3(0, span * 0.62, float(r["d"]) * 0.5 - span * 0.22)
			cam.look_at(interiors.origin + Vector3(0, 0, float(r["d"]) * 0.5), Vector3.UP)
			cam.reset_physics_interpolation()
			for i in 8:
				await get_tree().process_frame
			await _shot("/tmp/inter_%s_plan.png" % id)
			for c in interiors.ceilings:
				c.visible = true
		free_cam = false
		if id == "dxm" and pv:
			# terminal va tablo yaqindan
			free_cam = true
			cam.global_position = interiors.origin + Vector3(2.6, 1.7, 2.2)
			cam.look_at(interiors.origin + Vector3(4.5, 1.1, 3.3), Vector3.UP)
			cam.reset_physics_interpolation()
			for i in 10:
				await get_tree().process_frame
			await _shot("/tmp/inter_dxm_1terminal.png")
			interiors.take_ticket()
			interiors._next_call()
			interiors._next_call()
			cam.global_position = interiors.origin + Vector3(-5.0, 2.2, 8.6)
			cam.look_at(interiors.origin + Vector3(-11.0, 2.4, 8.6), Vector3.UP)
			cam.reset_physics_interpolation()
			for i in 10:
				await get_tree().process_frame
			await _shot("/tmp/inter_dxm_2tablo.png")
			free_cam = false
			interiors.dx.clear()
		if id == "dxm":
			interiors.take_ticket()
			interiors.dx["stage"] = "form"
			interiors.open_form()
			for i in 8:
				await get_tree().process_frame
			await _shot("/tmp/inter_dxm_form.png")
			interiors._close_panel()
			interiors.submit_form({"fam": "Karimov", "ism": "Sardor", "ota": "Akmal o'g'li", "day": 14, "mon": 3, "year": 2001, "sex": 0, "place": 0})
			_flush_dialog()
			interiors._close_panel()
			interiors.dx["stage"] = "photo"
			interiors.dx["tries"] = 1
			interiors.instant = not pv
			interiors.take_photo()
			if pv:
				await get_tree().create_timer(1.25).timeout
				await _shot("/tmp/inter_dxm_3photo.png")
				await get_tree().create_timer(3.5).timeout
			interiors.instant = true
			await get_tree().create_timer(1.5).timeout
			interiors.finger_done()
			_flush_dialog()
			for i in 6:
				await get_tree().process_frame
			await _shot("/tmp/inter_dxm_sign.png")
			_press_inter("Imzolash")
			await get_tree().create_timer(0.4).timeout
			interiors._win_cb()
			for i in 8:
				await get_tree().process_frame
			await _shot("/tmp/inter_dxm_card.png")
			_press_inter("Kartani olish")
			_flush_dialog()
			if pv:
				menus.toggle_phone()
				menus._open_app("docs")
				for i in 12:
					await get_tree().process_frame
				await _shot("/tmp/inter_dxm_phone.png")
				menus.hide_all()
			interiors._close_panel()
		if id == "kino":
			interiors.instant = false   # film real vaqtda ketsin
			interiors.buy_ticket("\"Toshkent tunlari\" (drama)", 45000)
			for s in interiors.seats:
				if String(s.get("kind", "")) == "cinema":
					interiors.sit(s)
					break
			print("KINOSHOT seated=", interiors.seated, " stage=", interiors.cafe.get("stage", ""), " ticket=", interiors.ticket)
			await get_tree().create_timer(9.0).timeout
			print("KINOSHOT after seated=", interiors.seated, " stage=", interiors.cafe.get("stage", ""))
			# o'yinchi orqasidan, ekranga qarab
			var fp: Vector3 = foot.global_position
			var fy: float = foot.facing
			free_cam = true
			cam.global_position = fp + Vector3(-sin(fy), 0, -cos(fy)) * 2.2 + Vector3(0, 1.9, 0)
			cam.look_at(fp + Vector3(sin(fy), 0, cos(fy)) * 6.0 + Vector3(0, 1.6, 0), Vector3.UP)
			cam.reset_physics_interpolation()
			for i in 10:
				await get_tree().process_frame
			await _shot("/tmp/inter_kino_film.png")
			free_cam = false
			interiors.stand()
			interiors.instant = true
		if id == "choyxona":
			for s in interiors.seats:
				if s["free"]:
					interiors.sit(s)
					break
			await get_tree().create_timer(0.6).timeout
			_flush_dialog()
			interiors._close_panel()
			_snap_camera()
			for i in 20:
				await get_tree().process_frame
			await _shot("/tmp/inter_choyxona_sit.png")
			interiors.stand()
		interiors.leave_now()
	print("INTERSHOTS DONE")
	get_tree().quit()

func _press_inter(prefix: String) -> void:
	if interiors._panel == null:
		print("INTERTEST   no panel for '", prefix, "'")
		return
	var st: Array = [interiors._panel]
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n is Button and String((n as Button).text).begins_with(prefix) and not (n as Button).disabled:
			(n as Button).pressed.emit()
			return
		st.append_array(n.get_children())
	print("INTERTEST   button not found '", prefix, "'")

func _flush_dialog() -> void:
	story._lines.clear()
	story._next()

func _run_stages() -> void:
	for n in 30:
		if not jobs.active():
			return
		var p: Vector2 = jobs.stages[jobs.cur]["pos"]
		if real_map and bool(city.get("shx_only")) and not city.play_rect.has_point(p):
			print("SHXCHECK stage OUTSIDE ", jobs.kind, " ", jobs.stages[jobs.cur].get("name", ""), " ", p)
		if bool(jobs.stages[jobs.cur].get("foot", false)) or mode != "car":
			foot.position = Vector3(p.x, 0.3, p.y)
			foot.velocity = Vector3.ZERO
		else:
			car.reset_to(Vector3(p.x, 0, p.y), car.heading)
		_snap_camera()
		await get_tree().create_timer(float(jobs.stages[jobs.cur].get("wait", 1.0)) + 0.6).timeout


## HUD radari o'yinchini kuzatadimi: piyoda yurib, keyin rasmni solishtiradi (xvfb bilan ishga tushiring).
func _map_test() -> void:
	force_new_start = true
	start_game(2, true)
	force_new_start = false
	await get_tree().create_timer(1.0).timeout
	var a: Vector3 = foot.position
	var shots := []
	var centers := []
	for step in 3:
		_place_on_foot(a + Vector3(float(step) * 60.0, 0.3, float(step) * 25.0))
		foot.facing = float(step) * 1.2
		for i in 20:
			await get_tree().process_frame
		var c: Vector2 = hud.map._center()
		centers.append(c)
		var img := get_viewport().get_texture().get_image()
		var r: Rect2 = hud.map_box.get_global_rect()
		img = img.get_region(Rect2i(r))
		shots.append(img)
		if OS.get_environment("MAPSHOT") != "":
			img.save_png("/tmp/maptest_%d.png" % step)
	var ok := true
	for i in range(1, shots.size()):
		var diff := 0.0
		var A: Image = shots[i - 1]
		var B: Image = shots[i]
		var n := 0
		for y in range(0, A.get_height(), 4):
			for x in range(0, A.get_width(), 4):
				var ca := A.get_pixel(x, y)
				var cb := B.get_pixel(x, y)
				diff += absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b)
				n += 1
		diff /= maxf(1.0, float(n))
		var moved: float = (centers[i] as Vector2).distance_to(centers[i - 1])
		print("MAPTEST step=", i, " center_moved=", snappedf(moved, 0.1), " pixel_diff=", snappedf(diff, 0.0001))
		ok = ok and moved > 30.0 and diff > 0.01
	print("MAPTEST RESULT ", "OK" if ok else "FAIL")


var _pg_t := 0.0
var _pg_frames := 0
var _pg_step := 0
## FPS 30 dan past bo'lsa (5 soniya o'rtacha) avval soya, keyin ko'rish masofasi, SSAO, qimmat effektlar
## pasayadi. Anti-aliasing hech qachon pasaymaydi. Sozlamalar faylga yozilmaydi (keyingi ochilishda qayta tekshiriladi).
func _perf_guard(delta: float) -> void:
	if not running or _pg_step >= 6 or "--autotest" in OS.get_cmdline_user_args() or Settings.is_shot_run(OS.get_cmdline_user_args()):   # kadrlarda grafika pasaymasin (Firdavs: doim eng yuqori)
		return
	_pg_t += delta
	_pg_frames += 1
	if _pg_t < 5.0:
		return
	var fps := float(_pg_frames) / _pg_t
	_pg_t = 0.0
	_pg_frames = 0
	if fps >= 30.0:
		return
	match _pg_step:
		0:
			sun.directional_shadow_max_distance = minf(sun.directional_shadow_max_distance, 110.0)
			RenderingServer.directional_shadow_atlas_set_size(2048, true)
		1:
			view_distance = maxf(300.0, view_distance - 150.0)
			if cam:
				cam.far = maxf(view_distance + 300.0, SKYLINE_FAR)
		2:
			# avval qimmat GI/effektlar o'chadi; SSAO (yarim o'lchamda arzon) sahnani "uchib turgan"dek
			# ko'rsatmaslik uchun oxirigacha saqlanadi
			env.sdfgi_enabled = false
			env.ssil_enabled = false
			env.ssr_enabled = false
			env.volumetric_fog_enabled = false
		3:
			if fps < 24.0:
				env.ssao_enabled = false
		4:
			# protsessor: odamlar animatsiyasi yanada kam yangilanadi, odamlar soya tashlamaydi
			var al := get_node_or_null("AnimLod")
			if al:
				al.near_d = 12.0
				al.mid_d = 30.0
				al.far_d = 60.0
				al.shadow_d = 12.0
		5:
			# uzoqdagi piyodalar ko'rinmaydi
			if peds and "max_vis" in peds:
				peds.max_vis = 75.0
	_pg_step += 1
	print("PERF guard step ", _pg_step, " fps=", snappedf(fps, 0.1))

## Umumiy ko'rinish videosi (Movie Maker bilan yoziladi, qat'iy FPS):
## `--write-movie /tmp/obzor/obzor.avi --fixed-fps 30 -- --obzor --osm`
## Bosh menyu -> yangi o'yin va intro -> dialog, missiya kartasi -> piyoda -> Kobra bilan haydash ->
## M xarita -> telefon, hujjatlar -> pauza, sozlamalar -> tun -> mukofot -> yakuniy sarlavha.
func _obzor() -> void:
	var w := func(sec: float): await get_tree().create_timer(sec).timeout
	print("OBZOR menu")
	menus.show_main()
	await w.call(4.0)
	var items: Array = []
	if menus.panel_node:
		items = menus.panel_node.find_children("*", "Button", true, false).filter(func(b): return b is Glass.Item)
	for i in mini(4, items.size()):
		(items[i] as Control).grab_focus()
		await w.call(1.1)
	print("OBZOR new game")
	force_new_start = true
	start_game(3, true)
	force_new_start = false
	state.tut = 5
	# intro: 13 s ko'rsatamiz, keyin o'tkazib yuboramiz
	await w.call(13.0)
	if cinema.intro:
		cinema.skip()
	# Jasur bilan suhbat: har 3.2 s keyingi gap
	for k in 12:
		await w.call(3.2)
		if story.dialog_open:
			story._next()
		elif k > 1:
			break
	print("OBZOR mission card")
	await w.call(4.6)
	# piyoda: oldinga yuradi
	Input.action_press("gas")
	Input.action_press("run")
	await w.call(5.0)
	Input.action_release("run")
	Input.action_release("gas")
	await w.call(0.8)
	print("OBZOR car")
	gift_first_car(foot.position)
	foot.position = car.position + car.global_transform.basis.x.normalized() * 2.6 + Vector3(0, 0.2, 0)
	await w.call(0.4)
	_try_enter_car(true)
	await w.call(4.8)
	await _obzor_drive(12.0)
	print("OBZOR map")
	hud.toggle_bigmap()
	await w.call(4.5)
	hud.toggle_bigmap()
	await _obzor_drive(3.0)
	print("OBZOR phone")
	menus.toggle_phone()
	await w.call(4.0)
	menus._open_app("docs")
	await w.call(4.5)
	menus.hide_all()
	await w.call(0.5)
	print("OBZOR pause")
	pause(true)
	await w.call(5.0)
	menus.show_settings()
	await w.call(3.0)
	menus._set_switch(1)
	await w.call(2.0)
	menus._set_switch(4)
	await w.call(2.0)
	pause(false)
	print("OBZOR night")
	state.hour = 21.3
	_update_env(true)
	await _obzor_drive(9.0)
	cinema.reward_card(Lang.t("Birinchi mashina"), 500000, 5)
	await _obzor_drive(4.5)
	Input.action_release("gas")
	print("OBZOR end")
	var end := Control.new()
	end.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.05)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	end.add_child(bg)
	var stg := Glass.Stage.new()
	end.add_child(stg)
	var t1 := Glass.cap("Toshkent", 16, Glass.ICE)
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Glass.place(t1, 0, 440, 1920, 24)
	stg.add_child(t1)
	var t2 := Glass.spaced("Simulator", 72, 200, 0.24)
	t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Glass.place(t2, 0, 470, 1920, 100)
	stg.add_child(t2)
	var t3 := Glass.lbl("v" + Updater.VERSION, 16, 500, Glass.SUB)
	t3.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Glass.place(t3, 0, 590, 1920, 24)
	stg.add_child(t3)
	ui_root.add_child(end)
	end.modulate.a = 0.0
	create_tween().tween_property(end, "modulate:a", 1.0, 0.8)
	await w.call(3.5)
	print("OBZOR done")
	get_tree().quit()

## Videoda mashinani yo'l bo'ylab haydash: oldindagi yo'l nuqtasiga qarab buriladi, ~45 km/soat.
func _obzor_drive(sec: float) -> void:
	var t := 0.0
	while t < sec:
		await get_tree().process_frame
		var dt := get_process_delta_time()
		t += dt
		if mode != "car" or not running:
			continue
		var p2 := Vector2(car.position.x, car.position.z)
		var f: Vector3 = car.forward()
		var ahead := p2 + Vector2(f.x, f.z) * 14.0
		var tgt := ahead
		if real_map:
			var r: Dictionary = city.graph.nearest_road(ahead, 60.0, 1)
			if not r.is_empty():
				tgt = r["point"]
		var des := atan2(tgt.x - p2.x, tgt.y - p2.y)
		var err := wrapf(des - float(car.heading), -PI, PI)
		if err > 0.05:
			Input.action_press("left")
			Input.action_release("right")
		elif err < -0.05:
			Input.action_press("right")
			Input.action_release("left")
		else:
			Input.action_release("left")
			Input.action_release("right")
		if float(car.v) < 12.5:
			Input.action_press("gas")
		else:
			Input.action_release("gas")
	Input.action_release("left")
	Input.action_release("right")

## M xarita skrinshotlari: butun shahar va 3 ta tuman (preview uchun).
func _mfull_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 12.0
	_update_env(true)
	await get_tree().create_timer(3.0).timeout
	hud.toggle_bigmap()
	var pl: Array = poi_list()
	var lo := Vector2(INF, INF)
	var hi := -lo
	for pz in pl:
		var q: Vector2 = pz["pos"]
		lo = lo.min(q)
		hi = hi.max(q)
	var bm = hud.bigmap
	var shots := [["M_toliq", (lo + hi) * 0.5, 0.3]]
	for want in [["markaz", 41.3111, 69.2797], ["chilonzor", 41.2754, 69.2048], ["eski_shahar", 41.3266, 69.2346]]:
		shots.append(["M_toliq_" + want[0], city._ll(want[1], want[2]), 1.2])
	shots.append(["M_yaqin_shx", city._ll(41.3266, 69.2346), 4.0])   # yaqin: yo'l 3D dagi haqiqiy enida
	for sh in shots:
		bm.pan = sh[1]
		bm.zoom = sh[2]
		bm.queue_redraw()
		await get_tree().create_timer(2.5).timeout
		await _shot("/tmp/%s.png" % sh[0])
		print("MFULL ", sh[0], " ", sh[1])
	get_tree().quit()


## --spiketest --probe: tizimlarni birma-bir o'chirib, kadr vaqti qanchaga tushishini o'lchaydi (headless).
func _perf_probe() -> void:
	var meas := func(label: String) -> void:
		await get_tree().process_frame
		var t0 := Time.get_ticks_usec()
		var p0 := 0.0
		for i in 240:
			await get_tree().process_frame
			p0 += Performance.get_monitor(Performance.TIME_PROCESS)
		print("PROBE %-14s frame=%.2fms proc=%.2fms nodes=%d" % [label, float(Time.get_ticks_usec() - t0) / 240000.0, p0 / 240.0 * 1000.0, int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
	await meas.call("base")
	await meas.call("base2")
	if traffic and "cars" in traffic and not traffic.cars.is_empty():
		var tot := 0
		for c in traffic.cars:
			tot += _count_sub(c["node"])
		print("PROBE cars=%d nodes_in_cars=%d" % [traffic.cars.size(), tot])
		var cls := {}
		for nd in (traffic.cars[0]["node"] as Node).find_children("*", "", true, false):
			var key := nd.get_class() + ("[" + String(nd.name).left(14) + "]" if nd.get_class() != "MeshInstance3D" else "")
			cls[key] = int(cls.get(key, 0)) + 1
		print("PROBE car0 ", cls)
	if peds and "peds" in peds:
		var tp := 0
		for p in peds.peds:
			tp += _count_sub(p["node"])
		print("PROBE peds=%d nodes_in_peds=%d" % [peds.peds.size(), tp])
	print("PROBE hum_ap=%d" % get_tree().get_nodes_in_group(&"hum_ap").size())
	var off: Array = []
	for grp in [["peds", peds], ["traffic", traffic], ["city", city]]:
		var n: Node = grp[1]
		if n == null:
			continue
		n.process_mode = Node.PROCESS_MODE_DISABLED
		await meas.call("-" + String(grp[0]) + " proc")
		(n as Node3D).visible = false if n is Node3D else true
		await meas.call("-" + String(grp[0]) + " vis")
		off.append(n)
	for c in get_children():
		if c is Node and not c in off and c.name != "SpikeLog":
			var pm: int = c.process_mode
			c.process_mode = Node.PROCESS_MODE_DISABLED
			await meas.call("-" + String(c.name).left(13))
			c.process_mode = pm

func _count_sub(n: Node) -> int:
	var k := 1
	for c in n.get_children():
		k += _count_sub(c)
	return k


## --perfshots: qotishga qarshi o'zgarishlarni ko'z bilan tekshirish (birlashtirilgan mashinalar, odamlar).
## Yaqindagi 3 ta yo'l mashinasi va piyodalar /tmp/perf_car_N.png, /tmp/perf_ped.png ga suratga olinadi.
func _perf_shots() -> void:
	start_game(3, true)
	state.tut = 5
	state.hour = 11.0
	_update_env(true)
	await get_tree().create_timer(8.0).timeout
	free_cam = true
	var pp := player_pos()
	var list: Array = traffic.cars.duplicate()
	list.sort_custom(func(a, b): return (a["node"] as Node3D).global_position.distance_to(pp) < (b["node"] as Node3D).global_position.distance_to(pp))
	for i in mini(3, list.size()):
		var n: Node3D = list[i]["node"]
		var cp := n.global_position
		var fw := -n.global_basis.z
		var side := Vector3(-fw.z, 0, fw.x)
		cam.global_position = cp + side * 5.5 + fw * 3.0 + Vector3(0, 1.8, 0)
		cam.look_at(cp + Vector3(0, 0.7, 0), Vector3.UP)
		await _shot("/tmp/perf_car_%d.png" % i)
	if peds and not peds.peds.is_empty():
		var pl: Array = peds.peds.duplicate()
		pl.sort_custom(func(a, b): return (a["node"] as Node3D).global_position.distance_to(pp) < (b["node"] as Node3D).global_position.distance_to(pp))
		var pn: Node3D = pl[0]["node"]
		cam.global_position = pn.global_position + Vector3(4.0, 1.7, 4.0)
		cam.look_at(pn.global_position + Vector3(0, 1.0, 0), Vector3.UP)
		await _shot("/tmp/perf_ped.png")
		cam.global_position = pn.global_position + Vector3(25.0, 6.0, 25.0)
		cam.look_at(pn.global_position + Vector3(0, 1.0, 0), Vector3.UP)
		await _shot("/tmp/perf_ped_far.png")
	print("PERFSHOTS ok")
	get_tree().quit()
