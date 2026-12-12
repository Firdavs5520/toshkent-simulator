extends SceneTree
func _init():
	var cr = load("res://scripts/crash_report.gd").new()
	print(cr._scrub("at C:\\Users\\Firdavs\\AppData\\x.gd and /home/bob/a"))
	quit()
