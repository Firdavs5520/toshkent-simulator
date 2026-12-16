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
	# fon ipidagi soch quruvchilar keshga yozib ulgurmasin: avval tugashini kutamiz
	var hm: Script = load("res://scripts/hero_mesh.gd")
	if hm:
		var w = hm.get("_warm")
		if w is int and w >= 0:
			WorkerThreadPool.wait_for_task_completion(w)
			hm.set("_warm", -1)
		var rq = hm.get("_req")
		if rq is Dictionary:
			for k in rq:
				WorkerThreadPool.wait_for_task_completion(rq[k])
	var cd: Script = load("res://scripts/car_damage.gd")
	if cd:
		for t in cd.get("_tasks"):
			WorkerThreadPool.wait_for_task_completion(t)
		cd.set("_tasks", [])
	var n := 0
	for path in data:
		if path == "res://scripts/static_cache.gd" or not ResourceLoader.exists(path):
			continue
		var s: Script = load(path)
		if s == null:
			continue
		for name in data[path]:
			var v = s.get(name)
			if typeof(v) == TYPE_OBJECT:
				# bo'shatilgan tugun ham bo'lishi mumkin: "is" bilan tekshirib bo'lmaydi
				if v == null or not is_instance_valid(v) or not v is Script:
					s.set(name, null)
					n += 1
			elif v is Dictionary and not v.is_empty():
				s.set(name, {})
				n += 1
			elif v is Array and not v.is_empty():
				s.set(name, [])
				n += 1
	return n
