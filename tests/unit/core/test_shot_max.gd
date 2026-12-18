extends SceneTree
## Skrinshot ishga tushishlari eng yuqori grafikada (scripts/settings.gd is_shot_run).
## Ishga tushirish: godot --headless --path . -s tests/unit/core/test_shot_max.gd

const S = preload("res://scripts/settings.gd")

var fails := 0

func check(cond: bool, msg: String) -> void:
	print(("PASS " if cond else "FAIL ") + msg)
	if not cond:
		fails += 1

func _init() -> void:
	check(S.is_shot_run(PackedStringArray(["--osm", "--uishots"])), "--uishots = skrinshot")
	check(S.is_shot_run(PackedStringArray(["--maptour", "--tourplaces=n:1,2"])), "--maptour = skrinshot")
	check(S.is_shot_run(PackedStringArray(["--mockframes"])), "--mockframes = skrinshot")
	check(S.is_shot_run(PackedStringArray(["--maxgfx"])), "--maxgfx majburlaydi")
	check(not S.is_shot_run(PackedStringArray(["--autotest"])), "--autotest skrinshot emas")
	check(not S.is_shot_run(PackedStringArray(["--maponly", "--openingskip=5"])), "oddiy o'yin skrinshot emas")
	check(not S.is_shot_run(PackedStringArray(["--uishots", "--lowgfx"])), "--lowgfx o'chiradi")
	print("RESULT ", "OK" if fails == 0 else "FAIL %d" % fails)
	quit(1 if fails else 0)
