extends RefCounted
## Bosh kiyimlar (o'zimiz yasagan, procedural): chust do'ppisi va ro'mol.
## Koordinatalar baza bosh (Head suyagi fazosi) uchun: cho'qqi y 0.211, yarim eni 0.074.
## Tayyor personajlarga humanoid.gd "HatFit" tuguni orqali moslanadi.

static var _doppi: ArrayMesh
static var _doppi_mat: StandardMaterial3D
static var _romol: ArrayMesh

const D_HALF := 0.08      # do'ppi pastki yarim eni (bosh 0.074 + soch/qalinlik)
const D_TOP_HALF := 0.075
const D_WALL := 0.07
const D_DOME := 0.012
const D_BOTTOM := 0.143    # pastki chekka balandligi (cho'qqidan ~7 sm past)

## Yumaloq burchakli kvadrat (superellips n=4): burchak t uchun nuqta, yarim o'lcham h.
static func _sq(t: float, h: float) -> Vector2:
	var c := cos(t)
	var s := sin(t)
	return Vector2(signf(c) * pow(absf(c), 0.5), signf(s) * pow(absf(s), 0.5)) * h

## Chust do'ppisi: qora baxmal, to'rt yonida oq "qalampir" (bodom) naqsh, tepasi biroz gumbaz.
static func doppi() -> MeshInstance3D:
	if _doppi == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var seg := 48
		var rows := [[0.0, D_HALF, 0.0], [0.5, (D_HALF + D_TOP_HALF) * 0.5, 0.5], [1.0, D_TOP_HALF, 1.0]]
		var ring := func(k: float, h: float, y: float, v: float) -> Array:
			var out := []
			for i in seg + 1:
				var t := TAU * i / seg + PI / 4.0
				var p: Vector2 = _sq(t, h)
				out.append([Vector3(p.x, y, p.y), Vector2(float(i) / seg * 4.0, v)])
			return out
		var walls := []
		for r in rows:
			walls.append(ring.call(r[0], r[1], D_BOTTOM + D_WALL * r[0], 1.0 - r[2] * 0.9))
		for j in walls.size() - 1:
			for i in seg:
				var a: Array = walls[j][i]
				var b: Array = walls[j][i + 1]
				var c: Array = walls[j + 1][i + 1]
				var d: Array = walls[j + 1][i]
				for q in [a, b, c, a, c, d]:
					st.set_uv(q[1])
					st.add_vertex(q[0])
		# tepasi: gumbaz, qora (uv chap pastki qora burchak)
		var top_y := D_BOTTOM + D_WALL
		var rings := 4
		var prev: Array = walls[walls.size() - 1]
		for k in range(1, rings + 1):
			var f := 1.0 - float(k) / rings
			var y := top_y + D_DOME * (1.0 - f * f)
			var cur: Array = ring.call(0.0, D_TOP_HALF * f, y, 0.02)
			for i in seg:
				var a: Array = prev[i]
				var b: Array = prev[i + 1]
				var c: Array = cur[i + 1]
				var d: Array = cur[i]
				for q in [a, b, c, a, c, d]:
					st.set_uv(Vector2(0.01, 0.02))
					st.add_vertex(q[0])
			prev = cur
		st.generate_normals()
		_doppi = st.commit()
		_doppi_mat = StandardMaterial3D.new()
		_doppi_mat.albedo_texture = _bodom_tex()
		_doppi_mat.roughness = 0.85
		_doppi_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var mi := MeshInstance3D.new()
	mi.name = "Doppi"
	mi.mesh = _doppi
	mi.material_override = _doppi_mat
	# do'ppi peshonadan biroz orqaga surilib, orqaga qiyalab kiyiladi
	mi.rotation.x = -0.14
	mi.position = Vector3(0, 0.012, 0.0)
	return mi

## Bir yon uchun naqsh: qora fon, oq qalampir shakli (pastda dumaloq, tepaga egilgan dum), chetida oq hoshiya.
static func _bodom_tex() -> ImageTexture:
	var w := 128
	var h := 64
	var img := Image.create(w, h, true, Image.FORMAT_RGB8)
	var black := Color(0.035, 0.035, 0.04)
	var white := Color(0.9, 0.89, 0.84)
	img.fill(black)
	for y in h:
		for x in w:
			var u := (x + 0.5) / w     # 0..1 bir yon
			var v := (y + 0.5) / h     # 0 tepada (uv.v 1 - balandlik), 1 pastda
			var inside := false
			# qalampir: markaz (0.5, 0.62) dumaloq + tepaga va o'ngga egilgan dum
			var cx := 0.5
			var cy := 0.62
			var dx := (u - cx) * 2.0
			var dy := (v - cy)
			if dx * dx / 0.05 + dy * dy / 0.022 < 1.0:
				inside = true
			var tv := clampf((cy - v) / 0.42, 0.0, 1.0)   # 0 tanada, 1 uchida
			if v < cy and v > cy - 0.42:
				var tx := cx + 0.16 * tv * tv
				var tw := 0.1 * (1.0 - tv) + 0.008
				if absf(u - tx) < tw:
					inside = true
			# ichida qora ko'z (naqsh ichki chizig'i)
			if inside and pow((u - cx) * 2.0, 2) / 0.012 + pow(v - cy, 2) / 0.004 < 1.0:
				inside = false
			# pastki hoshiya
			if v > 0.9 and v < 0.95:
				inside = true
			if inside:
				img.set_pixel(x, y, white)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## Ro'mol: boshga yopishib turadi, yuz ochiq, iyak ostidan bo'yin-yelkaga tushadi, orqada tugun.
## pat: 0 tekis (mato to'qimasi), 1 nuqtali, 2 ikat to'lqin, 3 mayda gul, 4 hoshiyali.
static func romol(col: Color, pat := 0) -> Node3D:
	if _romol == null:
		var seg := 40
		# qatorlar: [y, rx, rz] tepadan pastga
		var prof := []
		for k in 9:
			var ph := PI * 0.5 * k / 8.0
			prof.append([0.09 + 0.132 * cos(ph), 0.093 * sin(ph) + 0.0005, 0.113 * sin(ph) + 0.0005])
		prof.append([0.02, 0.09, 0.11])
		prof.append([-0.05, 0.086, 0.104])
		prof.append([-0.10, 0.098, 0.112])
		prof.append([-0.15, 0.122, 0.128])
		var verts := PackedVector3Array()
		var uvs := PackedVector2Array()
		var arc := 0.0
		for j in prof.size():
			var r: Array = prof[j]
			if j > 0:   # v = profil bo'ylab yoy uzunligi: naqsh cho'zilmaydi
				var q: Array = prof[j - 1]
				arc += Vector2(float(r[0]) - float(q[0]), (float(r[1]) + float(r[2])) * 0.5 - (float(q[1]) + float(q[2])) * 0.5).length()
			for i in seg + 1:
				var t := TAU * i / seg
				verts.append(Vector3(sin(t) * r[1], r[0], cos(t) * r[2] - 0.006))
				uvs.append(Vector2(float(i) / seg * 8.0, arc / 0.075))   # 8 takror aylanada ~ 7 sm katak
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in verts.size():
			st.set_uv(uvs[k])
			st.add_vertex(verts[k])
		for j in prof.size() - 1:
			for i in seg:
				var a := j * (seg + 1) + i
				var b := a + 1
				var c := a + seg + 2
				var d := a + seg + 1
				var cen := (verts[a] + verts[b] + verts[c] + verts[d]) * 0.25
				# yuz ochiq: peshona chizig'idan iyakkacha oval; iyak ostida old tomoni ochiq
				var fx := cen.x / 0.066
				var fy := (cen.y - 0.03) / 0.107
				if cen.z > 0.0 and fx * fx + fy * fy < 1.0:
					continue
				if cen.z > 0.03 and cen.y < -0.06:
					continue
				for q in [a, b, c, a, c, d]:
					st.add_index(q)
		st.generate_normals()
		_romol = st.commit()
	var root := Node3D.new()
	root.name = "Romol"
	var m := ShaderMaterial.new()
	if _rm_shader == null:
		_rm_shader = Shader.new()
		_rm_shader.code = RM_CODE
	m.shader = _rm_shader
	m.set_shader_parameter("base", col)
	m.set_shader_parameter("acc", _accent(col))
	m.set_shader_parameter("pat", _pattern(pat))
	var s := MeshInstance3D.new()
	s.mesh = _romol
	s.material_override = m
	root.add_child(s)
	# ensa orqasidagi tugun va ikki uchi
	var kn := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.026
	sp.height = 0.04
	sp.radial_segments = 12
	sp.rings = 6
	kn.mesh = sp
	kn.position = Vector3(0, -0.06, -0.112)
	kn.material_override = m
	root.add_child(kn)
	for sx in [-1.0, 1.0]:
		var tl := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.045, 0.12, 0.006)
		tl.mesh = bm
		tl.position = Vector3(sx * 0.02, -0.125, -0.122)
		tl.rotation = Vector3(0.12, 0.0, sx * 0.12)
		tl.material_override = m
		root.add_child(tl)
	return root


static var _rm_shader: Shader
static var _pats := {}

const RM_CODE := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 base : source_color;
uniform vec4 acc : source_color;
uniform sampler2D pat : filter_linear_mipmap, repeat_enable;
void fragment() {
	vec2 p = texture(pat, UV).rg;   // r = naqsh, g = to'qima yorug'ligi
	ALBEDO = mix(base.rgb, acc.rgb, p.r) * (0.9 + 0.1 * p.g);
	ROUGHNESS = 0.9;
	SPECULAR = 0.3;
}
"""

## Naqsh rangi: oq/och mato uchun to'q, to'q mato uchun och (oq yoki oltin).
static func _accent(c: Color) -> Color:
	if c.get_luminance() > 0.6:
		return Color(0.55, 0.12, 0.16)
	return Color(0.93, 0.9, 0.82) if c.r < 0.7 else Color(0.95, 0.82, 0.45)


## 128x128 takrorlanuvchi niqob: R = naqsh (0..1), G = ip to'qimasi. Har naqsh bir marta yasaladi.
static func _pattern(kind: int) -> Texture2D:
	kind = clampi(kind, 0, 4)
	if _pats.has(kind):
		return _pats[kind]
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RG8)
	for y in n:
		for x in n:
			var weave := 0.5 + 0.5 * sin(x * 1.6) * sin(y * 1.6)
			var v := 0.0
			match kind:
				1:   # nuqtalar shaxmat tartibda
					for c: Vector2 in [Vector2(32, 32), Vector2(96, 96)]:
						var d := Vector2(x, y).distance_to(c)
						v = maxf(v, clampf((9.0 - d) / 2.0, 0.0, 1.0))
				2:   # ikat: aylanma yo'llar, chetlari "yoyilgan" (ip bo'yog'i oqqan kabi)
					var w := sin((y / float(n)) * TAU * 2.0 + sin((x / float(n)) * TAU) * 0.35)
					var jag := 0.18 * sin(x * 0.9 + y * 0.2) * sin(x * 0.37)
					v = clampf((w - 0.35 + jag) * 3.0, 0.0, 1.0)
				3:   # mayda to'rt bargli gul
					for c: Vector2 in [Vector2(32, 32), Vector2(96, 96)]:
						var q := Vector2(x, y) - c
						var ang := atan2(q.y, q.x)
						var rr := 13.0 * absf(cos(ang * 2.0))
						v = maxf(v, clampf((rr - q.length()) / 2.0, 0.0, 1.0))
				4:   # ikki ingichka hoshiya chizig'i (v bo'ylab)
					var yy := float(y % 64)
					v = clampf(1.0 - absf(yy - 6.0) / 3.0, 0.0, 1.0) + clampf(1.0 - absf(yy - 15.0) / 1.2, 0.0, 1.0)
			img.set_pixel(x, y, Color(v, weave, 0.0))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_pats[kind] = t
	return t


static var _fur: Texture2D
static var _fur_n: Texture2D

## Qishki mo'ynali telpak: tepasi biroz tor silindr, yumshoq mo'yna (shovqin tekstura, xira).
static func telpak(col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Telpak"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.094
	cm.bottom_radius = 0.106
	cm.height = 0.115
	cm.radial_segments = 32
	cm.rings = 2
	mi.mesh = cm
	if _fur == null:
		var nt := NoiseTexture2D.new()
		nt.width = 128
		nt.height = 128
		nt.seamless = true
		var fn := FastNoiseLite.new()
		fn.frequency = 0.12
		fn.fractal_octaves = 4
		nt.noise = fn
		_fur = nt
		var nn := NoiseTexture2D.new()
		nn.width = 128
		nn.height = 128
		nn.seamless = true
		nn.as_normal_map = true
		nn.bump_strength = 12.0
		var fn2 := FastNoiseLite.new()
		fn2.frequency = 0.25
		nn.noise = fn2
		_fur_n = nn
	var m := StandardMaterial3D.new()
	m.albedo_color = col * 1.6
	m.albedo_texture = _fur
	m.uv1_scale = Vector3(6, 3, 1)
	m.normal_enabled = true
	m.normal_texture = _fur_n
	m.normal_scale = 1.5
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mi.material_override = m
	mi.position = Vector3(0, D_BOTTOM + 0.035, -0.004)   # pastki cheti peshonada, do'ppidan pastroq
	var dome := MeshInstance3D.new()   # tepasi yumaloq, quti emas
	var sm := SphereMesh.new()
	sm.radius = 0.094
	sm.height = 0.05
	sm.is_hemisphere = true
	dome.mesh = sm
	dome.position.y = 0.0575 - 0.008
	dome.material_override = m
	mi.add_child(dome)
	return mi
