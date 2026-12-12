extends RefCounted
## Navigator: ko'chalar grafi va eng qisqa yo'l (A*).

var astar := AStar2D.new()
var pos := {}        # id -> Vector2
var _ids := {}       # "x,z" -> id

func _id(p: Vector2) -> int:
	var k := "%d,%d" % [int(p.x), int(p.y)]
	if _ids.has(k):
		return _ids[k]
	var id := _ids.size()
	_ids[k] = id
	pos[id] = p
	astar.add_point(id, p)
	return id

func _link_line(points: Array) -> void:
	for i in points.size() - 1:
		astar.connect_points(_id(points[i]), _id(points[i + 1]))

func build(gl: Array) -> void:
	var full := [-480.0, -240.0, 0.0, 240.0, 480.0]
	for g in gl:
		var row := []
		var colm := []
		for a in full:
			row.append(Vector2(a, g))
			colm.append(Vector2(g, a))
		_link_line(row)
		_link_line(colm)
	# markaziy prospektlar va aylanma yo'l
	_link_line([Vector2(0, 72), Vector2(0, 240), Vector2(0, 480)])
	_link_line([Vector2(0, -72), Vector2(0, -240), Vector2(0, -480)])
	_link_line([Vector2(72, 0), Vector2(240, 0), Vector2(480, 0)])
	_link_line([Vector2(-72, 0), Vector2(-240, 0), Vector2(-480, 0)])
	# aylanma: 8 ta oraliq nuqta
	var ring := []
	for i in 9:
		var a := TAU * i / 8.0
		ring.append(Vector2(cos(a), sin(a)) * 72.0)
	ring[0] = Vector2(72, 0)
	ring[2] = Vector2(0, 72)
	ring[4] = Vector2(-72, 0)
	ring[6] = Vector2(0, -72)
	ring[8] = Vector2(72, 0)
	_link_line(ring)

func nearest(p: Vector2) -> int:
	return astar.get_closest_point(p)

## Yo'l nuqtalari ro'yxati: o'yinchidan manzilgacha.
func route(from: Vector2, to: Vector2) -> PackedVector2Array:
	var a := nearest(from)
	var b := nearest(to)
	var path := astar.get_point_path(a, b)
	var out := PackedVector2Array([from])
	# birinchi tugun orqada qolgan bo'lsa, uni tashlab ketamiz
	if path.size() >= 2 and from.distance_to(path[1]) < path[0].distance_to(path[1]):
		path.remove_at(0)
	out.append_array(path)
	out.append(to)
	return out

## Navigator ko'rsatmasi: [masofa, "chapga" | "o'ngga" | "to'g'ri" | "manzil"]
static func instruction(path: PackedVector2Array, heading_vec: Vector2) -> Array:
	if path.size() < 2:
		return [0.0, "manzil"]
	var d := path[0].distance_to(path[1])
	if path.size() == 2:
		return [d, "manzil"]
	var dir1 := (path[1] - path[0]).normalized()
	if dir1.dot(heading_vec) < -0.3 and d > 25.0:
		return [0.0, "orqaga"]
	var dir2 := (path[2] - path[1]).normalized()
	var cr := dir1.x * dir2.y - dir1.y * dir2.x
	if absf(cr) < 0.35:
		var rest := instruction(path.slice(1), dir1)
		if rest[1] in ["chapga", "o'ngga"]:
			return [d + float(rest[0]), rest[1]]
		return [d, "to'g'ri"]
	return [d, "chapga" if cr < 0.0 else "o'ngga"]
