extends SceneTree
## scripts/static_vars.json yangi: har skriptdagi yuqori darajadagi "static var" lar ro'yxatda bor
## (aks holda chiqishda kesh bo'shatilmaydi va o'yin rc 134 bilan yopiladi). Yangilash: python3 tools/qa/static_vars.py
## Ishga tushirish: godot --headless --path . -s tests/unit/core/test_static_vars.gd

var fails := 0

func check(cond: bool, msg: String) -> void:
	print(("PASS " if cond else "FAIL ") + msg)
	if not cond:
		fails += 1

func _init() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://scripts/static_vars.json"))
	check(data is Dictionary, "static_vars.json o'qildi")
	if data is Dictionary:
		var re := RegEx.create_from_string("(?m)^static var (\\w+)")
		var missing: Array = []
		var d := DirAccess.open("res://scripts")
		for f in d.get_files():
			if not f.ends_with(".gd"):
				continue
			var p := "res://scripts/" + f
			for m in re.search_all(FileAccess.get_file_as_string(p)):
				if not (data.get(p, []) as Array).has(m.get_string(1)):
					missing.append(p + ":" + m.get_string(1))
		check(missing.is_empty(), "hamma static var ro'yxatda %s" % str(missing))
	print("RESULT fails=%d" % fails)
	quit()
