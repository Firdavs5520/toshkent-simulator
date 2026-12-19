extends SceneTree
## Mobil-birinchi UI: joystik -> harakat tugmalari, sahna o'lchami (telefon/iPad), tugma o'lchamlari barmoqqa yetarli.
## Ishga tushirish: godot --headless --path . -s tests/unit/ui/test_mob_ui.gd

const MobUI = preload("res://scripts/mob_ui.gd")
const TouchPad = preload("res://scripts/touch_pad.gd")
const HudMob = preload("res://scripts/hud_mob.gd")

var fails := 0

func check(cond: bool, msg: String) -> void:
	print(("PASS " if cond else "FAIL ") + msg)
	if not cond:
		fails += 1

func _init() -> void:
	for a in ["gas", "brake", "left", "right", "run"]:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
	var p = TouchPad.new()
	p._stick_c = Vector2(300, 800)
	# oldinga yarim surish: yuradi, yugurmaydi
	p._stick_p = p._stick_c + Vector2(0, -TouchPad.STICK_R * 0.6)
	p._update_stick()
	check(TouchPad.stick.y > 0.55 and absf(TouchPad.stick.x) < 0.01, "oldinga surish = +y (%s)" % TouchPad.stick)
	check(Input.is_action_pressed("gas") and not Input.is_action_pressed("brake"), "oldinga: gas bosilgan, brake yo'q")
	check(not TouchPad.running, "yarim surish: yugurish yo'q")
	# oxirigacha o'ngga: yugurish
	p._stick_p = p._stick_c + Vector2(TouchPad.STICK_R * 2.0, 0)
	p._update_stick()
	check(TouchPad.running and Input.is_action_pressed("right") and not Input.is_action_pressed("gas"), "oxirigacha o'ngga: right + yugurish")
	check(TouchPad.stick.length() <= 1.0001, "joystik qiymati 1 dan oshmaydi")
	# o'lik zona: kichik titrash harakat bermaydi
	p._stick_p = p._stick_c + Vector2(4, 3)
	p._update_stick()
	check(TouchPad.stick == Vector2.ZERO and not Input.is_action_pressed("right"), "o'lik zona: harakat yo'q, tugmalar qo'yib yuborilgan")
	p.free()
	# geympad tayoqchasi: o'lik zona va silliq cho'zish
	check(TouchPad.pad_vec(Vector2(0.15, 0.1)) == Vector2.ZERO, "geympad: o'lik zonada nol")
	var pv := TouchPad.pad_vec(Vector2(0.6, 0.0))
	check(pv.x > 0.45 and pv.x < 0.55, "geympad: 0.6 -> ~0.5 (%s)" % pv)
	check(TouchPad.pad_vec(Vector2(1.0, 1.0)).length() <= 1.0001, "geympad: diagonal 1 dan oshmaydi")
	# barmoq o'lchamlari, 1080 balandlikka keltirib (~7.5 mm = 120 px dan katta). 12-19: hammasi kattaroq
	var k := 1080.0 / MobUI.H
	check(HudMob.ACT_D * k >= 200.0 and HudMob.BTN_D * k >= 150.0 and HudMob.TOP_D * k >= 130.0, "tugmalar barmoqqa yetarli")
	check(TouchPad.STICK_R * k >= 140.0, "joystik katta")
	print("RESULT fails=%d" % fails)
	quit(1 if fails > 0 else 0)
