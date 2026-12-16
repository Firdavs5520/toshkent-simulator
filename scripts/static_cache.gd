class_name StaticCache
## O'yin yopilayotganda statik keshlar (mesh, material, tekstura) RenderingServer o'chishidan oldin bo'shatiladi.
## Aks holda ular skript bilan birga keyinroq o'chadi va "RenderingServer is null" xatolari bilan rc 134 bo'ladi.
## Ro'yxat: scripts/static_vars.json (tools/qa/static_vars.py yaratadi).

static func clear_all() -> int:
	var f := FileAccess.open("res://scripts/static_vars.json", FileAccess.READ)
	if f == null:
		return 0
	var data = JSON.parse_string(f.get_as_text())
	if not data is Dictionary:
		return 0
	var n := 0
	for path in data:
		if path == "res://scripts/static_cache.gd" or not ResourceLoader.exists(path):
			continue
		var s: Script = load(path)
		if s == null:
			continue
		for name in data[path]:
			var v = s.get(name)
			if v is Object and not v is Script:
				s.set(name, null)
				n += 1
			elif v is Dictionary and not v.is_empty():
				s.set(name, {})
				n += 1
			elif v is Array and not v.is_empty():
				s.set(name, [])
				n += 1
	return n
