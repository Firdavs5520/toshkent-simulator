class_name Terrain
extends RefCounted
## Shahar relyefi (Copernicus DEM GLO-30, © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018,
## ESA Copernicus): binolar bo'rtmasi olib tashlangan silliq yer balandligi, metr, Shayxontohurning eng past
## nuqtasi = 0. tools/osm/build_terrain.py yasaydi. Barcha qatlamlar (yer, yo'l, trotuar, kanal) shu yerdan oladi.

const PATH := "res://assets/city/shx_terrain.bin"

static var on := false
static var x0 := 0.0
static var z0 := 0.0
static var cell := 10.0
static var nx := 0
static var nz := 0
static var hs := PackedFloat32Array()


## Faylni bir marta o'qiydi. Yo'q bo'lsa relyef o'chiq qoladi (hamma joy y = 0).
static func load_once() -> void:
	if on or not FileAccess.file_exists(PATH):
		return
	var b := FileAccess.get_file_as_bytes(PATH)
	if b.size() < 24:
		return
	x0 = b.decode_float(0)
	z0 = b.decode_float(4)
	cell = b.decode_float(8)
	nx = b.decode_s32(16)
	nz = b.decode_s32(20)
	hs = b.slice(24).to_float32_array()
	on = hs.size() == nx * nz
	publish()


## Relyefni shaderlarga beradi: global terrain_h (RF, metr) + terrain_rect (x0, z0, eni, bo'yi).
## O'chiq bo'lsa rect o'lchami 0: shaderlar dunyo y ni ishlatadi. uv = (xz - x0z0 + cell/2) / size (yarim teksel).
static func publish() -> void:
	if not on:
		RenderingServer.global_shader_parameter_set("terrain_rect", Vector4.ZERO)
		return
	var img := Image.create_from_data(nx, nz, false, Image.FORMAT_RF, hs.to_byte_array())
	RenderingServer.global_shader_parameter_set("terrain_h", ImageTexture.create_from_image(img))
	RenderingServer.global_shader_parameter_set("terrain_rect", Vector4(x0, z0, nx * cell, nz * cell))


## (x, z) dagi yer balandligi, bilinear. Relyef o'chiq bo'lsa 0.
static func h(x: float, z: float) -> float:
	if not on:
		return 0.0
	var fx := clampf((x - x0) / cell, 0.0, nx - 1.001)
	var fz := clampf((z - z0) / cell, 0.0, nz - 1.001)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var k := j * nx + i
	return lerpf(lerpf(hs[k], hs[k + 1], tx), lerpf(hs[k + nx], hs[k + nx + 1], tx), tz)


static func at(p: Vector2) -> float:
	return h(p.x, p.y)


## Yorug'lik uchun yer normali (5 m markaziy farq). Qiyalik EXAG marta kuchaytiriladi: haqiqiy 1-3% qiyalik (median 1.7%)
## soyada deyarli ko'rinmaydi, relyef o'qilsin deb. Relyef o'chiq bo'lsa UP.
const EXAG := 4.0
static func normal(x: float, z: float) -> Vector3:
	if not on:
		return Vector3.UP
	var dx := (h(x + 5.0, z) - h(x - 5.0, z)) / 10.0 * EXAG
	var dz := (h(x, z + 5.0) - h(x, z - 5.0)) / 10.0 * EXAG
	return Vector3(-dx, 1.0, -dz).normalized()


## Ko'pburchakni step x step kataklarga bo'ladi (relyefga egilishi uchun). Relyef o'chiq bo'lsa o'zi qaytadi.
static func pieces(poly: PackedVector2Array, step: float) -> Array:
	if not Terrain.on:
		return [poly]
	var bb := Rect2(poly[0], Vector2.ZERO)
	for q in poly:
		bb = bb.expand(q)
	if bb.size.x <= step and bb.size.y <= step:
		return [poly]
	var out: Array = []
	var x := floorf(bb.position.x / step) * step
	while x < bb.end.x:
		var z := floorf(bb.position.y / step) * step
		while z < bb.end.y:
			var cellp := PackedVector2Array([Vector2(x, z), Vector2(x + step, z), Vector2(x + step, z + step), Vector2(x, z + step)])
			for pc in Geometry2D.intersect_polygons(poly, cellp):
				if pc.size() >= 3:
					out.append(pc)
			z += step
		x += step
	return out
