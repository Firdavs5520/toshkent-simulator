extends Node
## Qo'l jangi, jarohat va kasalxona (yo'l xaritasi 25). Qon va shafqatsizlik yo'q:
## urilgan odam chayqaladi, yiqiladi va qochadi. Bezorilardan o'zini himoya qilish mumkin.
## Piyodaga sababsiz hujum: militsiya qidiradi, obro' tushadi.
const SpikeLog = preload("res://scripts/spike_log.gd")
const Humanoid = preload("res://scripts/humanoid.gd")
const UI = preload("res://scripts/ui_kit.gd")

const REACH := 1.7
const CONE := 0.55          # oldinga ~110 daraja
const PUNCH_CD := 0.55
const PUNCH_T := 0.45       # zarba animatsiyasi
const GANG_HITS := 3        # bezori nechta zarbadan yiqiladi
const PED_HITS := 2
const ENEMY_DMG := 7.0
const BLOCK_K := 0.25       # himoyada zarar ulushi
const ENEMY_CD := Vector2(1.3, 2.1)
const REGEN := 0.12         # HP/soniya (jarohat chegarasigacha)
const REGEN_CAP := 60.0
const INJURED := 35.0
const KO_BILL := 150000
const HEAL_PRICE := 80000

var main
var _cd := 0.0
var _combo := 0
var blocking := false
var _fight := false
var _foes: Array = []       # {node, hp, cd, down}
var _ko := false
var _rng := RandomNumberGenerator.new()

func setup(m) -> void:
	main = m
	_rng.seed = 25

func _process(delta: float) -> void:
	SpikeLog.begin("melee")
	_sl_process(delta)
	SpikeLog.end()

func hp() -> float:
	return float(main.state.hp)

var _limp := false
var _walk0 := ""
var _idle0 := ""
## Og'ir jarohatda oqsoqlanib yuradi va bukchayib turadi (Mixamo M_InjWalk/M_InjIdle), tuzalganda asl yurish qaytadi.
func _set_limp(on: bool) -> void:
	var m: Node3D = main.foot.model
	if m == null or not Humanoid.has_anim(m, "M_InjWalk"):
		return
	_limp = on
	if on:
		_walk0 = String(m.get_meta("walk", "Walk"))
		_idle0 = String(m.get_meta("idle", "Idle"))
		m.set_meta("walk", "M_InjWalk")
		if Humanoid.has_anim(m, "M_InjIdle"):
			m.set_meta("idle", "M_InjIdle")
	else:
		m.set_meta("walk", _walk0 if _walk0 != "" else "Walk")
		m.set_meta("idle", _idle0 if _idle0 != "" else "Idle")

func injured() -> bool:
	return hp() < INJURED

func _sl_process(delta: float) -> void:
	if main == null or not main.running or main.mode != "foot" or _ko:
		return
	_cd = maxf(0.0, _cd - delta)
	blocking = Input.is_action_pressed("block") and not main.ui_open()
	# sekin tiklanish (og'ir jarohat o'zi tuzalmaydi: kasalxona kerak)
	var h := hp()
	if h < REGEN_CAP and h >= INJURED * 0.5:
		main.state.hp = minf(REGEN_CAP, h + REGEN * delta)
	main.foot.run_mult = 0.55 if injured() else 1.0
	if injured() != _limp:
		_set_limp(injured())
	if _fight:
		_step_fight(delta)

func _unhandled_input(e: InputEvent) -> void:
	if main == null or not main.running or main.mode != "foot" or _ko or main.in_prison > 0.0:
		return
	if e.is_action_pressed("punch") and not main.ui_open() and _cd <= 0.0:
		punch()

## Zarba: oldingi eng yaqin bezori yoki o'tkinchiga tegadi.
func punch() -> void:
	_cd = PUNCH_CD
	_combo = (_combo + 1) % 2
	var fm: Node3D = main.foot.model
	main.foot.act(["M_Cross", "M_Hook"][_combo] if Humanoid.has_anim(fm, "M_Cross") else "M_Punch", PUNCH_T)
	var pp: Vector3 = main.foot.global_position
	var f := Vector3(sin(main.foot.facing), 0, cos(main.foot.facing))
	# bezorilar
	if main.life != null and not main.life.gang.is_empty():
		for g in main.life.gang:
			var n: Node3D = g["node"]
			if _foe_down(n):
				continue
			if _in_reach(pp, f, n.global_position):
				_hit_gang(g)
				return
	# o'tkinchilar
	if main.peds != null:
		for p in main.peds.peds:
			var n: Node3D = p["node"]
			if p["st"] in ["down", "getup"] or not n.visible:
				continue
			if _in_reach(pp, f, n.global_position):
				_hit_ped(p, n, pp)
				return
	if main.snd != null:
		main.snd.at("cloth", pp, -10.0)   # havoga musht: kiyim shitirlashi

func _foe_down(n: Node3D) -> bool:
	for fo in _foes:
		if fo["node"] == n:
			return bool(fo["down"])
	return false

func _in_reach(pp: Vector3, f: Vector3, q: Vector3) -> bool:
	var to := q - pp
	to.y = 0.0
	var d := to.length()
	return d < REACH and (d < 0.6 or f.dot(to / d) > CONE)

func _thud(at: Vector3, heavy := false) -> void:
	if main.snd != null:
		if not main.snd.at("punch_heavy" if heavy else "punch", at, 0.0, 6.0, 40.0, 0.1):
			main.snd.at("step", at, 2.0, 6.0, 40.0, 0.25)

## Yiqilish ovozi (yerga gursillab tushish).
func fall_sound(at: Vector3) -> void:
	if main.snd != null:
		main.snd.at("fall", at, -2.0, 6.0, 40.0, 0.1)

# ---------- bezorilar ----------

func _hit_gang(g: Dictionary) -> void:
	var n: Node3D = g["node"]
	_thud(n.global_position, _combo == 1)
	if not _fight:
		_start_gang_fight()
	var foe: Dictionary = {}
	for fo in _foes:
		if fo["node"] == n:
			foe = fo
	if foe.is_empty() or foe["down"]:
		return
	foe["hp"] = int(foe["hp"]) - 1
	foe["cd"] = maxf(float(foe["cd"]), 0.8)
	if int(foe["hp"]) <= 0:
		foe["down"] = true
		Humanoid.play(n, "M_KnockDown" if Humanoid.has_anim(n, "M_KnockDown") else "M_Scared")
		get_tree().create_timer(0.7).timeout.connect(fall_sound.bind(n.global_position))
	else:
		Humanoid.play(n, ["M_HeadHit", "M_StomachHit"][_rng.randi() % 2] if Humanoid.has_anim(n, "M_HeadHit") else "M_Hit")

func _start_gang_fight() -> void:
	_fight = true
	_foes.clear()
	for g in main.life.gang:
		_foes.append({"node": g["node"], "hp": GANG_HITS, "cd": _rng.randf_range(0.6, 1.4), "down": false})
	main.life.gang_state = "fight"
	main.hud.toast("Bezorilar bilan mushtlashuv! Musht: G yoki sichqoncha, himoya: B yoki o'ng tugma", Color(1, 0.6, 0.4))

func _step_fight(delta: float) -> void:
	if main.life == null or main.life.gang.is_empty() or main.life.gang_state == "flee":
		if main.life != null and not main.life.gang.is_empty():
			main.hud.toast("Bezorilar qochib qoldi", UI.CYAN)
		_end_fight(false)
		return
	var pp: Vector3 = main.foot.global_position
	var up := 0
	for fo in _foes:
		var n: Node3D = fo["node"]
		if not is_instance_valid(n):
			continue
		if fo["down"]:
			continue
		up += 1
		var to := pp - n.global_position
		to.y = 0.0
		var d := to.length()
		n.rotation.y = atan2(to.x, to.z)
		if d > 1.3:
			n.global_position += to.normalized() * minf(d - 1.2, 3.2 * delta)
			Humanoid.play(n, "M_FightIdle" if Humanoid.has_anim(n, "M_FightIdle") else "Walk")
		fo["cd"] = float(fo["cd"]) - delta
		if float(fo["cd"]) <= 0.0 and d < 1.7:
			fo["cd"] = _rng.randf_range(ENEMY_CD.x, ENEMY_CD.y)
			Humanoid.play(n, "M_Punch" if Humanoid.has_anim(n, "M_Punch") else "M_Angry")
			_player_hit(ENEMY_DMG * (BLOCK_K if blocking else 1.0), n.global_position)
	if up == 0:
		_end_fight(true)

func _end_fight(won: bool) -> void:
	_fight = false
	_foes.clear()
	if main.life != null and not main.life.gang.is_empty():
		main.life.gang_state = "flee"
		main.life._gang_t = 0.0
	if won:
		main.state.rep = int(main.state.rep) + 3
		main.state.stats["fights_won"] = int(main.state.stats.get("fights_won", 0)) + 1
		main.hud.toast("Bezorilarni quvib yubordingiz! Obro' +3", Color(0.6, 0.95, 0.6))

# ---------- o'tkinchilar ----------

func _hit_ped(p: Dictionary, n: Node3D, pp: Vector3) -> void:
	_thud(n.global_position)
	main.peds._break_pair(p)
	n.rotation.y = atan2(pp.x - n.global_position.x, pp.z - n.global_position.z)
	p["hits"] = int(p.get("hits", 0)) + 1
	if int(p["hits"]) >= PED_HITS:
		p["hits"] = 0
		get_tree().create_timer(0.7).timeout.connect(fall_sound.bind(n.global_position))
		main.peds._go(p, "down", "M_KnockDown" if Humanoid.has_anim(n, "M_KnockDown") else "M_Scared", 4.0)
	else:
		main.peds._go(p, "react", "M_HeadHit" if Humanoid.has_anim(n, "M_HeadHit") else "M_Scared", 1.2)
		main.hud.overhear(String(p.get("name", "O'tkinchi")), ["Voy! Nima qilyapsiz?!", "Yordam bering! Urishyapti!", "Militsiya!"][_rng.randi() % 3], 2.5)
	p["cool"] = 8.0
	main.state.rep = int(main.state.rep) - 4
	main.police.violation("Tinch odamga hujum", 2, 0, true)
	if main.world != null and main.world.has_method("witness"):
		main.world.witness()

# ---------- jarohat ----------

func _player_hit(dmg: float, from: Vector3) -> void:
	main.state.hp = maxf(0.0, hp() - dmg)
	_thud(main.foot.global_position)
	if not blocking:
		main.foot.act("M_GetHit" if Humanoid.has_anim(main.foot.model, "M_GetHit") else "M_Hit", 0.4)
	else:
		main.foot.act("M_Block" if Humanoid.has_anim(main.foot.model, "M_Block") else "M_Idle", 0.35)
	if main.hud.has_method("hit_flash"):
		main.hud.hit_flash(0.35 if blocking else 0.7)
	if hp() <= 0.0:
		knock_out()

## Hushdan ketish: kasalxonada uyg'onasiz, davolanish puli olinadi.
func knock_out() -> void:
	_ko = true
	_end_fight(false)
	main.foot.act("M_KnockDown" if Humanoid.has_anim(main.foot.model, "M_KnockDown") else "M_Idle", 3.0)
	main.hud.toast("Hushingizdan ketdingiz...", Color(1, 0.45, 0.4))
	await get_tree().create_timer(2.2).timeout
	var bill: int = mini(KO_BILL, maxi(int(main.state.money), 0))
	main.state.add_money(-bill, "Kasalxona: tez yordam va davolash")
	main.state.hp = 70.0
	main.state.message("Shahar kasalxonasi", "Sizni tez yordam olib keldi. Jarohatlar bog'landi, ahvolingiz yaxshi. To'lov: %s so'm." % main.fmt(bill))
	var hpos: Vector2 = main.poi_pos("hospital") if main.has_method("poi_pos") else Vector2.ZERO
	if hpos != Vector2.ZERO:
		main._place_on_foot(Vector3(hpos.x, 0.3, hpos.y) + Vector3(2.0, 0, 2.0))
	main.hud.toast("Kasalxonada uyg'ondingiz (-%s so'm)" % main.fmt(bill), Color(0.62, 0.88, 1.0))
	# yerdan sekin turadi (M_GetUp), keyin boshqaruv qaytadi
	if Humanoid.has_anim(main.foot.model, "M_GetUp"):
		var gl: float = maxf(1.5, Humanoid.anim_len(main.foot.model, "M_GetUp"))
		main.foot.act("M_GetUp", gl)
		await get_tree().create_timer(gl).timeout
	_ko = false

## Kasalxonada davolanish (menyudan): to'liq tuzaladi.
func heal_full() -> void:
	main.state.hp = 100.0
