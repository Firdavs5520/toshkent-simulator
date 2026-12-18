extends RefCounted
## O'zimiz noldan yasagan ko'cha jihozlari (internetdan hech narsa olinmagan): Toshkent kiosklari.
## Har bir tur bir marta qurilib, mesh lari keshlanadi; nusxalar shu mesh larni bo'lishadi (arzon).
## Old tomoni +Z (yo'lga qaraydi). Yozuvlar ikki tomondan ham to'g'ri o'qiladi (teskari yozuv yo'q).

const KIOSK_TYPES := ["gul", "gazeta", "somsa", "muzqaymoq", "poyabzal"]

static var _cache := {}      # tur -> Array[[ArrayMesh, Material]]
static var _mats := {}

# ------------------------------------------------------------------ mesh yig'uvchi

class Kit:
	var surf := {}           # material kaliti -> SurfaceTool
	var xf := Transform3D.IDENTITY

	func _st(k: String) -> SurfaceTool:
		if not surf.has(k):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			surf[k] = st
		return surf[k]

	## Uchburchak: n tomonga qaratiladi (Godot: old tomoni soat strelkasi bo'yicha).
	func tri(k: String, a: Vector3, b: Vector3, c: Vector3, n: Vector3, uv := true) -> void:
		a = xf * a; b = xf * b; c = xf * c
		n = (xf.basis * n).normalized()
		if (b - a).cross(c - a).dot(n) > 0.0:
			var t := b; b = c; c = t
		var st := _st(k)
		for p in [a, b, c]:
			st.set_normal(n)
			if uv:
				# dunyo o'lchamida tekis proyeksiya: tekstura har joyda bir xil zichlikda
				var an := n.abs()
				var u := Vector2(p.z, p.y) if an.x >= an.y and an.x >= an.z else (Vector2(p.x, p.z) if an.y >= an.z else Vector2(p.x, p.y))
				st.set_uv(u)
			st.add_vertex(p)

	func quad(k: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
		tri(k, a, b, c, n)
		tri(k, a, c, d, n)

	## Qirralari qiyalangan quti (chamfer): yorug'lik qirrada yaltiraydi, "kub" ko'rinmaydi.
	func cbox(k: String, c: Vector3, s: Vector3, b := 0.025) -> void:
		var h := s * 0.5
		b = minf(b, minf(h.x, minf(h.y, h.z)) * 0.45)
		var i := h - Vector3(b, b, b)
		for ax in 3:
			for sg in [-1.0, 1.0]:
				var n := Vector3.ZERO
				n[ax] = sg
				var u := (ax + 1) % 3
				var v := (ax + 2) % 3
				var pts: Array[Vector3] = []
				for q in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
					var p := Vector3.ZERO
					p[ax] = h[ax] * sg
					p[u] = i[u] * q[0]
					p[v] = i[v] * q[1]
					pts.append(c + p)
				quad(k, pts[0], pts[1], pts[2], pts[3], n)
		# 12 qirra
		for ax in 3:
			var u := (ax + 1) % 3
			var v := (ax + 2) % 3
			for su in [-1.0, 1.0]:
				for sv in [-1.0, 1.0]:
					var n := Vector3.ZERO
					n[u] = su; n[v] = sv
					var p0 := Vector3.ZERO; var p1 := Vector3.ZERO
					p0[u] = h[u] * su; p0[v] = i[v] * sv
					p1[u] = i[u] * su; p1[v] = h[v] * sv
					var a0 := p0; a0[ax] = -i[ax]
					var a1 := p0; a1[ax] = i[ax]
					var b0 := p1; b0[ax] = -i[ax]
					var b1 := p1; b1[ax] = i[ax]
					quad(k, c + a0, c + a1, c + b1, c + b0, n.normalized())
		# 8 burchak
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					var sg := Vector3(sx, sy, sz)
					tri(k, c + Vector3(h.x, i.y, i.z) * sg, c + Vector3(i.x, h.y, i.z) * sg, c + Vector3(i.x, i.y, h.z) * sg, sg.normalized())

	## Silindr (o'qi Y), seg bo'lak; r1 tepa radiusi.
	func cyl(k: String, c: Vector3, r: float, hgt: float, seg := 14, r1 := -1.0, caps := true) -> void:
		if r1 < 0.0:
			r1 = r
		for s in seg:
			var a0 := TAU * s / seg
			var a1 := TAU * (s + 1) / seg
			var d0 := Vector3(cos(a0), 0, sin(a0)); var d1 := Vector3(cos(a1), 0, sin(a1))
			var slope := (r - r1) / maxf(hgt, 0.001)
			var n := (d0 + d1).normalized() + Vector3(0, slope, 0)
			quad(k, c + d0 * r, c + d1 * r, c + d1 * r1 + Vector3(0, hgt, 0), c + d0 * r1 + Vector3(0, hgt, 0), n.normalized())
			if caps:
				tri(k, c + Vector3(0, hgt, 0), c + d0 * r1 + Vector3(0, hgt, 0), c + d1 * r1 + Vector3(0, hgt, 0), Vector3.UP)
				tri(k, c, c + d1 * r, c + d0 * r, Vector3.DOWN)

	## Yarim shar / gumbaz (tandir, gul boshi).
	func dome(k: String, c: Vector3, r: float, hgt: float, seg := 12, rings := 5) -> void:
		for ri in rings:
			var t0 := float(ri) / rings * PI * 0.5
			var t1 := float(ri + 1) / rings * PI * 0.5
			for s in seg:
				var a0 := TAU * s / seg; var a1 := TAU * (s + 1) / seg
				var p := func(t: float, a: float) -> Vector3: return c + Vector3(cos(a) * cos(t) * r, sin(t) * hgt, sin(a) * cos(t) * r)
				var nn := Vector3(cos((a0 + a1) * 0.5) * cos((t0 + t1) * 0.5), sin((t0 + t1) * 0.5) * (r / maxf(hgt, 0.01)), sin((a0 + a1) * 0.5) * cos((t0 + t1) * 0.5)).normalized()
				quad(k, p.call(t0, a0), p.call(t0, a1), p.call(t1, a1), p.call(t1, a0), nn)

	func commit(mats: Dictionary) -> Array:
		var out: Array = []
		for k in surf:
			var st: SurfaceTool = surf[k]
			st.generate_tangents()
			var am := st.commit()
			out.append([am, mats.get(k)])
		return out


# ------------------------------------------------------------------ materiallar (hammasi koddan)

static func _noise_tex(c0: Color, c1: Color, freq: float, sz := 256, seed := 1) -> ImageTexture:
	var nz := FastNoiseLite.new()
	nz.seed = seed
	nz.frequency = freq
	nz.fractal_octaves = 4
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in sz:
		for x in sz:
			var v := clampf(nz.get_noise_2d(x, y) * 0.5 + 0.5, 0.0, 1.0)
			img.set_pixel(x, y, c0.lerp(c1, v))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## Bo'yalgan metall: mayda notekislik + pastki qismida chang (eski, lekin toza Toshkent kioski).
static func _paint(col: Color, seed: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _noise_tex(col.darkened(0.08), col.lightened(0.05), 0.04, 256, seed)
	m.roughness = 0.42
	m.metallic = 0.25
	m.uv1_scale = Vector3(0.7, 0.7, 0.7)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

static func _awning_tex(a: Color, b: Color) -> ImageTexture:
	var img := Image.create(256, 64, false, Image.FORMAT_RGBA8)
	for x in 256:
		var on := (x / 32) % 2 == 0
		for y in 64:
			var c := a if on else b
			c = c.darkened(0.04 * sin(y * 0.6) + 0.02 * ((x * 7 + y * 13) % 5) / 5.0)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func mats() -> Dictionary:
	if not _mats.is_empty():
		return _mats
	var m := {}
	m["green"] = _paint(Color(0.16, 0.42, 0.3), 3)
	m["blue"] = _paint(Color(0.12, 0.3, 0.55), 5)
	m["cream"] = _paint(Color(0.86, 0.82, 0.72), 7)
	m["red"] = _paint(Color(0.62, 0.14, 0.12), 9)
	m["white"] = _paint(Color(0.9, 0.9, 0.88), 11)
	m["grey"] = _paint(Color(0.36, 0.37, 0.39), 13)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.09, 0.09, 0.1)
	dark.roughness = 0.6
	m["dark"] = dark
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.55, 0.68, 0.72, 0.28)
	glass.roughness = 0.04
	glass.metallic = 0.5
	glass.metallic_specular = 0.9
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	m["glass"] = glass
	var chrome := StandardMaterial3D.new()
	chrome.albedo_color = Color(0.75, 0.76, 0.78)
	chrome.metallic = 0.95
	chrome.roughness = 0.22
	m["chrome"] = chrome
	var rub := StandardMaterial3D.new()
	rub.albedo_color = Color(0.06, 0.06, 0.06)
	rub.roughness = 0.9
	m["rubber"] = rub
	for nm in ["aw_green", "aw_orange", "aw_blue", "aw_red"]:
		var am := StandardMaterial3D.new()
		var pair: Array = {"aw_green": [Color(0.18, 0.5, 0.32), Color(0.92, 0.9, 0.84)], "aw_orange": [Color(0.86, 0.42, 0.1), Color(0.95, 0.92, 0.82)],
			"aw_blue": [Color(0.15, 0.38, 0.7), Color(0.94, 0.94, 0.92)], "aw_red": [Color(0.72, 0.12, 0.12), Color(0.96, 0.94, 0.9)]}[nm]
		am.albedo_texture = _awning_tex(pair[0], pair[1])
		am.roughness = 0.92
		am.cull_mode = BaseMaterial3D.CULL_DISABLED
		am.uv1_scale = Vector3(1.0, 1.0, 1.0)
		am.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m[nm] = am
	var panel := StandardMaterial3D.new()          # ichi yoritilgan yozuv paneli
	panel.albedo_color = Color(0.95, 0.94, 0.9)
	panel.emission_enabled = true
	panel.emission = Color(1.0, 0.96, 0.86)
	panel.emission_energy_multiplier = 0.35
	panel.roughness = 0.5
	m["panel"] = panel
	var clay := StandardMaterial3D.new()
	clay.albedo_texture = _noise_tex(Color(0.62, 0.46, 0.32), Color(0.74, 0.58, 0.42), 0.08, 128, 21)
	clay.roughness = 0.95
	m["clay"] = clay
	var bread := StandardMaterial3D.new()
	bread.albedo_texture = _noise_tex(Color(0.62, 0.38, 0.16), Color(0.82, 0.58, 0.3), 0.2, 128, 23)
	bread.roughness = 0.8
	m["bread"] = bread
	var wood := StandardMaterial3D.new()
	wood.albedo_texture = _noise_tex(Color(0.36, 0.24, 0.14), Color(0.5, 0.34, 0.2), 0.3, 128, 25)
	wood.roughness = 0.75
	m["wood"] = wood
	var shelf := StandardMaterial3D.new()
	shelf.albedo_color = Color(0.3, 0.3, 0.32)
	shelf.roughness = 0.7
	m["shelf"] = shelf
	var cols := {"f_red": Color(0.82, 0.08, 0.14), "f_pink": Color(0.95, 0.5, 0.65), "f_yel": Color(0.98, 0.82, 0.16), "f_white": Color(0.96, 0.95, 0.92),
		"leaf": Color(0.16, 0.42, 0.14), "g_a": Color(0.85, 0.3, 0.2), "g_b": Color(0.2, 0.45, 0.75), "g_c": Color(0.9, 0.78, 0.3), "g_d": Color(0.3, 0.6, 0.4),
		"paper": Color(0.88, 0.87, 0.82), "brown": Color(0.38, 0.22, 0.12)}
	for k in cols:
		var cm := StandardMaterial3D.new()
		cm.albedo_color = cols[k]
		cm.roughness = 0.7
		m[k] = cm
	_mats = m
	return m


# ------------------------------------------------------------------ kiosklar

## Kiosk tugunini qaytaradi (sign: yuqoridagi yozuv, sub: pastki kichik yozuv).
static func kiosk(kind: String, sign: String, sub: String, sign_col: Color) -> Node3D:
	if not _cache.has(kind):
		_cache[kind] = _build(kind)
	var root := Node3D.new()
	root.name = "Kiosk_" + kind
	root.set_meta("kiosk_kind", kind)
	for s in _cache[kind]:
		var mi := MeshInstance3D.new()
		mi.mesh = s[0]
		mi.material_override = s[1]
		mi.visibility_range_end = 160.0
		mi.visibility_range_end_margin = 10.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if s[1] == mats()["glass"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	var info: Dictionary = _sign_spot(kind)
	# yozuv panelga sig'sin: harf soni bo'yicha shrift kichrayadi
	var fs := clampi(int(info["w"] / (0.0045 * 0.62 * maxf(1.0, float(sign.length())))), 28, 72)
	_sign(root, sign, info["pos"], info["w"], fs, sign_col)
	if sub != "":
		_sign(root, sub, info["pos"] + Vector3(0, -0.34, 0.03), info["w"], 30, Color(0.12, 0.12, 0.12), false)
	return root

static func _sign_spot(kind: String) -> Dictionary:
	match kind:
		"gul": return {"pos": Vector3(0, 2.88, 1.08), "w": 2.9}
		"gazeta": return {"pos": Vector3(0, 2.62, 0.84), "w": 1.9}
		"somsa": return {"pos": Vector3(0, 2.86, 1.0), "w": 2.5}
		"muzqaymoq": return {"pos": Vector3(0, 1.32, 0.43), "w": 1.3}
		_: return {"pos": Vector3(0, 2.42, 0.82), "w": 1.5}

## Yozuv: old va orqa tomonga alohida, har biri faqat o'z tomonidan ko'rinadi (double_sided=false),
## shuning uchun hech qaysi tomondan teskari (oyna aksi) bo'lib ko'rinmaydi.
static func _sign(root: Node3D, txt: String, pos: Vector3, w: float, fs: int, col: Color, outline := true) -> void:
	for back in [false, true]:
		var lb := Label3D.new()
		lb.text = txt
		lb.font_size = fs
		lb.pixel_size = 0.0045 if outline else 0.0035
		lb.double_sided = false
		lb.modulate = col
		lb.width = w / lb.pixel_size
		lb.autowrap_mode = TextServer.AUTOWRAP_OFF
		if outline:
			lb.outline_size = 8
			lb.outline_modulate = Color(0.04, 0.04, 0.04)
		else:
			lb.outline_size = 0
		lb.position = Vector3(pos.x, pos.y, -pos.z if back else pos.z)
		lb.rotation.y = PI if back else 0.0
		lb.visibility_range_end = 60.0
		root.add_child(lb)

static func _build(kind: String) -> Array:
	var k := Kit.new()
	match kind:
		"gul": _gul(k)
		"gazeta": _gazeta(k)
		"somsa": _somsa(k)
		"muzqaymoq": _muzqaymoq(k)
		_: _poyabzal(k)
	return k.commit(mats())

## Oyna ramkasi: ustunlar va to'sinlar, orasi shisha.
static func _glass_wall(k: Kit, body: String, x0: float, x1: float, y0: float, y1: float, z: float, cols := 3) -> void:
	var fw := 0.05
	k.cbox("glass", Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, z), Vector3(x1 - x0, y1 - y0, 0.012), 0.002)
	for i in cols + 1:
		var x := lerpf(x0, x1, float(i) / cols)
		k.cbox(body, Vector3(x, (y0 + y1) * 0.5, z), Vector3(fw, y1 - y0 + fw, 0.07), 0.01)
	for y in [y0, y1]:
		k.cbox(body, Vector3((x0 + x1) * 0.5, y, z), Vector3(x1 - x0 + fw, fw, 0.07), 0.01)

static func _awning(k: Kit, mat: String, w: float, y: float, z: float, depth: float, drop: float) -> void:
	# qiya mato soyabon + oldida to'lqinli osilgan qirra
	var a := Vector3(-w / 2, y, z); var b := Vector3(w / 2, y, z)
	var c := Vector3(w / 2, y - drop, z + depth); var d := Vector3(-w / 2, y - drop, z + depth)
	var n := (b - a).cross(d - a).normalized()
	if n.y < 0.0:
		n = -n
	k.quad(mat, a, b, c, d, n)
	var seg := int(w / 0.25)
	for i in seg:
		var x0 := -w / 2 + w * i / seg
		var x1 := -w / 2 + w * (i + 1) / seg
		var yy := y - drop
		var zz := z + depth
		k.quad(mat, Vector3(x0, yy, zz), Vector3(x1, yy, zz), Vector3(x1, yy - 0.2, zz), Vector3(x0, yy - 0.16, zz), Vector3(0, 0, 1))
	# yon kronshteynlar
	for sx in [-1.0, 1.0]:
		k.cbox("chrome", Vector3(sx * (w / 2 - 0.05), y - drop * 0.5, z + depth * 0.5), Vector3(0.025, 0.025, Vector2(depth, drop).length()), 0.006)

static func _gul(k: Kit) -> void:
	var W := 3.0; var D := 2.0; var H := 2.6
	# poydevor, pastki panel, karkas
	k.cbox("grey", Vector3(0, 0.08, 0), Vector3(W + 0.1, 0.16, D + 0.1), 0.03)
	k.cbox("green", Vector3(0, 0.45, 0), Vector3(W, 0.6, D), 0.04)
	k.cbox("green", Vector3(0, H - 0.12, 0), Vector3(W + 0.12, 0.24, D + 0.12), 0.05)
	k.cbox("green", Vector3(0, H + 0.02, 0), Vector3(W + 0.2, 0.05, D + 0.2), 0.02)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			k.cbox("green", Vector3(sx * (W / 2 - 0.04), H / 2, sz * (D / 2 - 0.04)), Vector3(0.08, H, 0.08), 0.015)
	_glass_wall(k, "green", -W / 2 + 0.05, W / 2 - 0.05, 0.76, H - 0.25, D / 2, 4)
	_glass_wall(k, "green", -W / 2 + 0.05, W / 2 - 0.05, 0.76, H - 0.25, -D / 2, 3)
	for sx in [-1.0, 1.0]:
		k.xf = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(sx * W / 2, 0, 0))
		_glass_wall(k, "green", -D / 2 + 0.05, D / 2 - 0.05, 0.76, H - 0.25, 0.0, 2)
		k.xf = Transform3D.IDENTITY
	# yozuv qutisi (ichidan yoritilgan)
	k.cbox("panel", Vector3(0, 2.88, D / 2 + 0.02), Vector3(W - 0.1, 0.5, 0.08), 0.02)
	k.cbox("panel", Vector3(0, 2.88, -D / 2 - 0.02), Vector3(W - 0.1, 0.5, 0.08), 0.02)
	_awning(k, "aw_green", W + 0.2, H - 0.25, D / 2 + 0.06, 0.7, 0.35)
	# ichida: javonlar va guldastalar
	k.cbox("shelf", Vector3(0, 0.95, -0.55), Vector3(W - 0.3, 0.05, 0.5), 0.01)
	k.cbox("shelf", Vector3(0, 1.45, -0.6), Vector3(W - 0.3, 0.05, 0.4), 0.01)
	# old tomonda gul chelaklari (2 qator, pog'onali)
	var fl := ["f_red", "f_pink", "f_yel", "f_white", "f_red", "f_pink"]
	for i in 6:
		var x := -1.25 + i * 0.5
		for row in 2:
			var z := D / 2 + 0.3 + row * 0.32
			var by := 0.0 if row == 1 else 0.22
			if row == 0:
				k.cbox("grey", Vector3(x, 0.11, z), Vector3(0.46, 0.22, 0.3), 0.02)
			k.cyl("chrome", Vector3(x, by, z), 0.12, 0.32, 10, 0.14)
			# poyalar va gul boshlari
			var fm: String = fl[(i + row * 3) % fl.size()]
			for f in 7:
				var a := f * 2.4 + i
				var rr := 0.03 + (f % 3) * 0.035
				var p := Vector3(x + cos(a) * rr, by + 0.32, z + sin(a) * rr)
				var top := p + Vector3(cos(a) * 0.05, 0.32 + (f % 4) * 0.05, sin(a) * 0.05)
				k.cbox("leaf", (p + top) * 0.5, Vector3(0.012, top.y - p.y, 0.012), 0.004)
				k.dome(fm, top, 0.045, 0.05, 7, 2)
				k.dome("leaf", top - Vector3(0, 0.03, 0), 0.05, 0.02, 6, 1)

static func _gazeta(k: Kit) -> void:
	var W := 2.0; var D := 1.6; var H := 2.4
	k.cbox("grey", Vector3(0, 0.06, 0), Vector3(W + 0.08, 0.12, D + 0.08), 0.02)
	k.cbox("blue", Vector3(0, H / 2 + 0.06, -0.1), Vector3(W, H - 0.12, D - 0.2), 0.05)
	k.cbox("blue", Vector3(0, H - 0.06, 0), Vector3(W + 0.16, 0.18, D + 0.16), 0.05)
	k.cbox("blue", Vector3(0, 0.5, D / 2 - 0.12), Vector3(W, 0.8, 0.25), 0.04)    # pastki old panel (peshtaxta)
	k.cbox("cream", Vector3(0, 0.92, D / 2 - 0.02), Vector3(W + 0.06, 0.05, 0.42), 0.015)   # peshtaxta usti
	_glass_wall(k, "blue", -W / 2 + 0.06, W / 2 - 0.06, 0.96, H - 0.32, D / 2 - 0.26, 3)
	# kichik deraza (pul berish teshigi)
	k.cbox("dark", Vector3(0, 1.08, D / 2 - 0.24), Vector3(0.36, 0.22, 0.02), 0.005)
	# ichidagi jurnallar: oynaga suyab qo'yilgan rangli muqovalar
	var g := ["g_a", "g_b", "g_c", "g_d", "paper"]
	for row in 3:
		for i in 6:
			var x := -0.75 + i * 0.3
			var y := 1.15 + row * 0.33
			k.xf = Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(x, y, D / 2 - 0.36))
			k.cbox(g[(i + row * 2) % g.size()], Vector3.ZERO, Vector3(0.24, 0.3, 0.01), 0.002)
			k.xf = Transform3D.IDENTITY
	# yon tomonda gazeta to'ri
	for sx in [-1.0, 1.0]:
		k.cbox("chrome", Vector3(sx * (W / 2 + 0.06), 1.2, 0.25), Vector3(0.02, 1.0, 0.6), 0.005)
		for r in 3:
			k.cbox("paper", Vector3(sx * (W / 2 + 0.1), 0.9 + r * 0.32, 0.25), Vector3(0.05, 0.26, 0.42), 0.006)
	k.cbox("panel", Vector3(0, 2.62, D / 2 + 0.07), Vector3(W - 0.08, 0.42, 0.06), 0.02)
	k.cbox("panel", Vector3(0, 2.62, -D / 2 - 0.07), Vector3(W - 0.08, 0.42, 0.06), 0.02)
	k.cbox("blue", Vector3(0, 2.62, 0), Vector3(W - 0.1, 0.4, D + 0.1), 0.02)
	_awning(k, "aw_blue", W + 0.1, H - 0.18, D / 2 + 0.08, 0.45, 0.22)

static func _somsa(k: Kit) -> void:
	var W := 2.6; var D := 1.8; var H := 2.5
	k.cbox("grey", Vector3(0, 0.07, 0), Vector3(W + 0.1, 0.14, D + 0.1), 0.02)
	k.cbox("cream", Vector3(0, H / 2, -0.15), Vector3(W, H, D - 0.3), 0.05)
	k.cbox("red", Vector3(0, H, 0), Vector3(W + 0.14, 0.2, D + 0.14), 0.05)
	# keng ochiq peshtaxta: pastda yog'och, ustida issiq vitrinasi
	k.cbox("wood", Vector3(0, 0.48, D / 2 - 0.15), Vector3(W, 0.9, 0.3), 0.03)
	k.cbox("chrome", Vector3(0, 0.95, D / 2 - 0.12), Vector3(W - 0.1, 0.04, 0.4), 0.01)
	k.cbox("glass", Vector3(0, 1.17, D / 2 - 0.12), Vector3(1.3, 0.4, 0.36), 0.01)
	k.cbox("chrome", Vector3(0, 1.38, D / 2 - 0.12), Vector3(1.34, 0.03, 0.4), 0.01)
	for i in 9:     # vitrinadagi somsalar (uchburchak shakl)
		var x := -0.5 + (i % 5) * 0.25
		var z := D / 2 - 0.2 + (i / 5) * 0.14
		k.xf = Transform3D(Basis(Vector3.UP, i * 0.7), Vector3(x, 0.98, z))
		k.tri("bread", Vector3(-0.07, 0.0, -0.05), Vector3(0.07, 0.0, -0.05), Vector3(0, 0.055, 0.0), Vector3(0, 0.7, -0.7))
		k.tri("bread", Vector3(0.07, 0.0, -0.05), Vector3(0, 0.0, 0.07), Vector3(0, 0.055, 0.0), Vector3(0.6, 0.7, 0.3))
		k.tri("bread", Vector3(0, 0.0, 0.07), Vector3(-0.07, 0.0, -0.05), Vector3(0, 0.055, 0.0), Vector3(-0.6, 0.7, 0.3))
		k.xf = Transform3D.IDENTITY
	# patir nonlar taxlami
	for i in 5:
		k.cyl("bread", Vector3(0.95, 0.97 + i * 0.045, D / 2 - 0.12), 0.17, 0.04, 14, 0.16)
	# yonida tandir (loydan, qopqoqli)
	k.cyl("clay", Vector3(W / 2 + 0.6, 0.0, 0.1), 0.48, 0.55, 16, 0.5)
	k.dome("clay", Vector3(W / 2 + 0.6, 0.55, 0.1), 0.5, 0.48, 16, 5)
	k.cyl("dark", Vector3(W / 2 + 0.6, 0.98, 0.1), 0.17, 0.06, 12, 0.17)
	k.cyl("brown", Vector3(W / 2 + 0.6, 1.04, 0.1), 0.19, 0.03, 12, 0.19)
	k.cbox("panel", Vector3(0, 2.86, D / 2 + 0.05), Vector3(W - 0.1, 0.48, 0.06), 0.02)
	k.cbox("panel", Vector3(0, 2.86, -D / 2 - 0.05), Vector3(W - 0.1, 0.48, 0.06), 0.02)
	k.cbox("red", Vector3(0, 2.86, 0), Vector3(W - 0.12, 0.46, D + 0.06), 0.02)
	_awning(k, "aw_orange", W + 0.2, H - 0.1, D / 2 + 0.07, 0.85, 0.38)

static func _muzqaymoq(k: Kit) -> void:
	# arava: muzlatkich qutisi, ustida shisha qopqoq, ikki g'ildirak, tutqich, katta soyabon
	k.cbox("white", Vector3(0, 0.62, 0), Vector3(1.4, 0.62, 0.8), 0.06)
	k.cbox("blue", Vector3(0, 0.36, 0), Vector3(1.42, 0.1, 0.82), 0.03)
	k.cbox("glass", Vector3(0, 0.96, 0), Vector3(1.25, 0.05, 0.66), 0.01)
	k.cbox("chrome", Vector3(0, 0.95, 0), Vector3(1.32, 0.04, 0.72), 0.01)
	for i in 4:
		k.cbox(["g_c", "f_pink", "brown", "f_white"][i], Vector3(-0.42 + i * 0.28, 0.9, 0), Vector3(0.22, 0.06, 0.5), 0.02)
	for sx in [-1.0, 1.0]:
		k.xf = Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(sx * 0.6, 0.22, 0.0))
		k.cyl("rubber", Vector3(0, -0.04, 0), 0.22, 0.08, 16)
		k.cyl("chrome", Vector3(0, -0.05, 0), 0.1, 0.1, 10)
		k.xf = Transform3D.IDENTITY
	k.cbox("chrome", Vector3(0, 0.9, -0.55), Vector3(0.9, 0.03, 0.03), 0.008)
	for sx in [-1.0, 1.0]:
		k.cbox("chrome", Vector3(sx * 0.45, 0.82, -0.48), Vector3(0.03, 0.03, 0.18), 0.008)
	k.cbox("chrome", Vector3(0.55, 1.6, -0.25), Vector3(0.035, 2.0, 0.035), 0.01)     # soyabon ustuni
	k.xf = Transform3D(Basis(), Vector3(0.55, 2.55, -0.25))
	var seg := 12
	for s in seg:
		var a0 := TAU * s / seg; var a1 := TAU * (s + 1) / seg
		var m := "f_red" if s % 2 == 0 else "cream"
		var p0 := Vector3(cos(a0) * 1.15, -0.35, sin(a0) * 1.15)
		var p1 := Vector3(cos(a1) * 1.15, -0.35, sin(a1) * 1.15)
		k.tri(m, Vector3(0, 0.05, 0), p0, p1, (p0 + p1).normalized() + Vector3(0, 2.5, 0))
	k.xf = Transform3D.IDENTITY
	k.cbox("panel", Vector3(0, 1.32, 0.43), Vector3(1.2, 0.3, 0.04), 0.01)
	k.cbox("panel", Vector3(0, 1.32, -0.43), Vector3(1.2, 0.3, 0.04), 0.01)
	for sx in [-1.0, 1.0]:
		k.cbox("chrome", Vector3(sx * 0.58, 1.1, 0.0), Vector3(0.025, 0.4, 0.025), 0.006)
	k.cbox("chrome", Vector3(0, 1.32, 0), Vector3(1.2, 0.03, 0.82), 0.006)

static func _poyabzal(k: Kit) -> void:
	var W := 1.6; var D := 1.5; var H := 2.2
	k.cbox("grey", Vector3(0, 0.06, 0), Vector3(W + 0.08, 0.12, D + 0.08), 0.02)
	k.cbox("grey", Vector3(0, H / 2, -0.1), Vector3(W, H, D - 0.2), 0.04)
	k.cbox("grey", Vector3(0, H + 0.05, 0), Vector3(W + 0.14, 0.12, D + 0.14), 0.04)
	k.cbox("grey", Vector3(0, 0.45, D / 2 - 0.12), Vector3(W, 0.78, 0.25), 0.03)
	k.cbox("wood", Vector3(0, 0.86, D / 2 - 0.05), Vector3(W + 0.04, 0.05, 0.36), 0.012)
	_glass_wall(k, "grey", -W / 2 + 0.06, W / 2 - 0.06, 0.9, H - 0.3, D / 2 - 0.22, 2)
	# poyabzallar javonda (ta'mirdan chiqqan) va peshtaxtada
	for row in 2:
		k.cbox("shelf", Vector3(0, 1.15 + row * 0.42, D / 2 - 0.42), Vector3(W - 0.2, 0.03, 0.26), 0.006)
		for i in 4:
			var x := -0.5 + i * 0.33
			var col: String = ["brown", "dark", "brown", "g_a"][(i + row) % 4]
			k.cbox(col, Vector3(x, 1.2 + row * 0.42, D / 2 - 0.42), Vector3(0.1, 0.08, 0.24), 0.03)
			k.cbox(col, Vector3(x, 1.25 + row * 0.42, D / 2 - 0.49), Vector3(0.09, 0.1, 0.09), 0.03)
	k.cbox("dark", Vector3(0.45, 0.94, D / 2 - 0.05), Vector3(0.1, 0.12, 0.26), 0.03)
	k.cbox("panel", Vector3(0, 2.42, D / 2 + 0.05), Vector3(W - 0.08, 0.36, 0.05), 0.015)
	k.cbox("panel", Vector3(0, 2.42, -D / 2 - 0.05), Vector3(W - 0.08, 0.36, 0.05), 0.015)
	k.cbox("grey", Vector3(0, 2.42, 0), Vector3(W - 0.1, 0.34, D + 0.06), 0.015)
	_awning(k, "aw_red", W + 0.1, H - 0.12, D / 2 + 0.06, 0.4, 0.2)


## Butun sahnada teskari ko'rinadigan yozuvlarni tuzatadi: billboard bo'lmagan, ikki tomonli Label3D
## orqadan oyna aksidek o'qiladi. Ularni bir tomonli qilib, orqasiga to'g'ri o'qiladigan nusxa qo'yamiz.
static func fix_mirrored_labels(root: Node) -> int:
	var fixed := 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for ch in n.get_children():
			stack.append(ch)
		if n is Label3D:
			var lb := n as Label3D
			if lb.billboard != BaseMaterial3D.BILLBOARD_DISABLED or not lb.double_sided or lb.has_meta("kit_back"):
				continue
			lb.double_sided = false
			var bk := lb.duplicate() as Label3D
			bk.set_meta("kit_back", true)
			bk.transform = Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
			lb.add_child(bk)
			fixed += 1
	return fixed


## Ko'cha chirog'i (Toshkent katta ko'chalari): sakkiz qirrali konussimon po'lat ustun, beton poydevor,
## egilgan qo'l va yassi uzun korpus. Kelib chiqishi ustun o'rtasida (y = -4.25 .. +4.25), +Z = yo'l tomoni.
## Qaytaradi: [ustun+korpus mesh (bitta sirt), yorug'lik linzasi mesh]. Linza korpus ostida, (0, 4.05, 1.55) atrofida.
static func street_lamp() -> Array:
	var k := Kit.new()
	var y0 := -4.25
	k.cyl("m", Vector3(0, y0, 0), 0.2, 0.35, 8, 0.17)              # poydevor qopqog'i
	k.cyl("m", Vector3(0, y0 + 0.35, 0), 0.11, 7.6, 8, 0.065, false)  # ustun
	k.cyl("m", Vector3(0, y0 + 0.35, 0), 0.13, 0.12, 8, 0.12)       # pastki halqa
	# egilgan qo'l: 6 bo'lakli yoy, ustun tepasidan yo'l tomonga
	var prev := Vector3(0, y0 + 7.9, 0)
	for i in 6:
		var t := float(i + 1) / 6.0
		var p := Vector3(0, y0 + 7.9 + sin(t * PI * 0.5) * 0.55, t * 1.35)
		var mid := (prev + p) * 0.5
		var dv := p - prev
		var b := Basis.looking_at(dv.normalized(), Vector3.UP if absf(dv.normalized().y) < 0.95 else Vector3.FORWARD)
		k.xf = Transform3D(b, mid)
		k.cbox("m", Vector3.ZERO, Vector3(0.07, 0.07, dv.length() + 0.04), 0.015)
		k.xf = Transform3D.IDENTITY
		prev = p
	# korpus: yassi, oldi tor, orqasi keng (LED "kobra" shakli)
	var hc := Vector3(0, y0 + 8.47, 1.55)
	k.cbox("m", hc, Vector3(0.36, 0.12, 0.78), 0.05)
	k.cbox("m", hc + Vector3(0, 0.07, -0.05), Vector3(0.3, 0.06, 0.6), 0.03)
	var surf := k.commit({})
	var lens := Kit.new()
	lens.cbox("l", hc + Vector3(0, -0.065, 0.02), Vector3(0.28, 0.025, 0.6), 0.01)
	return [surf[0][0], lens.commit({})[0][0]]


# ------------------------------------------------------------------ xiyobon o'rindig'i

## Bog'/maydon o'rindig'i: cho'yan yon oyoqlar, 5 ta yog'och taxta (o'rindiq + suyanchiq). Old tomoni +Z, eni 1.9 m.
## Qaytaradi [[mesh, material], ...] (MultiMesh uchun).
static func bench() -> Array:
	if not _cache.has("skameyka"):
		var k := Kit.new()
		for j in 3:
			k.cbox("wood", Vector3(0, 0.44, 0.14 - j * 0.14), Vector3(1.9, 0.04, 0.12), 0.01)
		for j in 2:
			k.xf = Transform3D(Basis(Vector3.RIGHT, -0.22), Vector3(0, 0.62 + j * 0.17, -0.25 - j * 0.035))
			k.cbox("wood", Vector3.ZERO, Vector3(1.9, 0.12, 0.035), 0.01)
		k.xf = Transform3D.IDENTITY
		for x in [-0.78, 0.78]:
			k.cbox("dark", Vector3(x, 0.21, 0.12), Vector3(0.06, 0.42, 0.06), 0.01)
			k.cbox("dark", Vector3(x, 0.21, -0.2), Vector3(0.06, 0.42, 0.06), 0.01)
			k.cbox("dark", Vector3(x, 0.42, -0.04), Vector3(0.07, 0.04, 0.44), 0.01)
			k.xf = Transform3D(Basis(Vector3.RIGHT, -0.22), Vector3(x, 0.7, -0.27))
			k.cbox("dark", Vector3.ZERO, Vector3(0.06, 0.5, 0.05), 0.01)
			k.xf = Transform3D.IDENTITY
			k.cbox("dark", Vector3(x, 0.55, 0.12), Vector3(0.06, 0.04, 0.3), 0.01)
		_cache["skameyka"] = k.commit(mats())
	return _cache["skameyka"]


## Ko'cha axlat qutisi (25). v 0: yashil metall chelak ikki ustunda (aylanadi), 1: beton gultuvak-urna,
## 2: kulrang plastik quti qopqoqli. [mesh, material] ro'yxati (MultiMesh uchun), old tomoni +Z.
static func bin(v: int) -> Array:
	var key := "urna_%d" % v
	if not _cache.has(key):
		var k := Kit.new()
		match v:
			0:
				for x in [-0.3, 0.3]:
					k.cbox("dark", Vector3(x, 0.45, 0), Vector3(0.05, 0.9, 0.05), 0.01)
				k.cbox("dark", Vector3(0, 0.62, 0), Vector3(0.62, 0.04, 0.04), 0.01)
				k.cyl("green", Vector3(0, 0.3, 0), 0.2, 0.48, 12, 0.23, false)
				k.cyl("dark", Vector3(0, 0.3, 0), 0.19, 0.02, 12)
			1:
				k.cyl("grey", Vector3(0, 0, 0), 0.3, 0.62, 12, 0.27, false)
				k.cyl("dark", Vector3(0, 0.56, 0), 0.24, 0.02, 12)
				k.cyl("grey", Vector3(0, 0.6, 0), 0.31, 0.05, 12)
			_:
				k.cbox("grey", Vector3(0, 0.42, 0), Vector3(0.48, 0.84, 0.48), 0.03)
				k.cbox("blue", Vector3(0, 0.87, 0), Vector3(0.52, 0.06, 0.52), 0.02)
				k.cbox("dark", Vector3(0, 0.75, 0.245), Vector3(0.3, 0.08, 0.01), 0.005)
		_cache[key] = k.commit(mats())
	return _cache[key]

## Elektr ustuni (28): 0 beton (9 m, och kulrang, konus), 1 eski yog'och (8 m). Ko'ndalang traversa X bo'ylab,
## uchida uchta oq izolyator; simlar wire_pts() dagi nuqtalarga ulanadi.
static func util_pole(v: int) -> Array:
	var key := "ustun_%d" % v
	if not _cache.has(key):
		var k := Kit.new()
		var h := 9.0 if v == 0 else 8.0
		if v == 0:
			k.cyl("cream", Vector3.ZERO, 0.17, h, 10, 0.1)
		else:
			k.cyl("wood", Vector3.ZERO, 0.15, h, 8, 0.12)
		k.cbox("dark" if v == 0 else "wood", Vector3(0, h - 0.45, 0), Vector3(1.45, 0.09, 0.09), 0.01)
		for x in [-0.6, 0.0, 0.6]:
			k.cyl("white", Vector3(x, h - 0.4, 0), 0.035, 0.14, 6)
		_cache[key] = k.commit(mats())
	return _cache[key]


## Simlar ulanadigan nuqtalar (ustunning mahalliy koordinatasida).
static func wire_pts(v: int) -> Array:
	var y := (9.0 if v == 0 else 8.0) - 0.26
	return [Vector3(-0.6, y, 0), Vector3(0.0, y, 0), Vector3(0.6, y, 0)]

## Reklama shiti (25): 6 x 3 m ikki tomonlama, bitta ustunda 5.5 m, ostida yoritgich kronshteynlari.
## Reklama yuzi alohida (osm_city o'z nomli reklamani Label3D bilan yozadi). Old tomoni +Z.
static func billboard() -> Array:
	if not _cache.has("shit"):
		var k := Kit.new()
		k.cyl("grey", Vector3(0, 0, 0), 0.2, 5.6, 12, 0.16)
		k.cbox("grey", Vector3(0, 5.75, 0), Vector3(1.2, 0.3, 0.5), 0.02)
		k.cbox("dark", Vector3(0, 7.3, 0), Vector3(6.3, 3.3, 0.34), 0.03)
		for z in [-0.6, 0.6]:
			k.cbox("dark", Vector3(0, 5.85, z), Vector3(5.6, 0.06, 0.06), 0.01)
		_cache["shit"] = k.commit(mats())
	return _cache["shit"]

# ------------------------------------------------------------------ avtobus bekati

## Avtobus bekati (6): egilgan tom, orqa va yon shisha, yog'och o'rindiq, yoritilgan e'lon qutisi,
## yo'nalish raqamlari yozilgan belgi ustuni. Old tomoni +Z (yo'lga), uzunligi X bo'ylab 5.4 m.
static func bus_stop(name: String, routes: String) -> Node3D:
	if not _cache.has("bekat"):
		var k := Kit.new()
		# ustunlar
		for x in [-2.6, 2.6]:
			k.cyl("grey", Vector3(x, 0, -0.78), 0.05, 2.62, 8)
			k.cyl("grey", Vector3(x, 0, 0.55), 0.05, 2.5, 8)
		# egilgan tom: 6 bo'lak yoy bo'ylab (oldi biroz past), oldida bekat nomi uchun panel
		for i in 6:
			var t := (float(i) + 0.5) / 6.0
			var z := lerpf(-1.0, 1.05, t)
			var y := 2.66 + 0.12 * sin(t * PI) - 0.1 * t
			var a := lerpf(0.18, -0.22, t)
			k.xf = Transform3D(Basis(Vector3.RIGHT, a), Vector3(0, y, z))
			k.cbox("blue", Vector3.ZERO, Vector3(5.7, 0.05, 0.38), 0.01)
		k.xf = Transform3D.IDENTITY
		k.cbox("white", Vector3(0, 2.52, 1.02), Vector3(5.5, 0.22, 0.04), 0.01)
		# orqa shisha va romlar
		k.quad("glass", Vector3(-2.55, 0.25, -0.78), Vector3(2.55, 0.25, -0.78), Vector3(2.55, 2.45, -0.78), Vector3(-2.55, 2.45, -0.78), Vector3(0, 0, 1))
		for y in [0.22, 1.25, 2.45]:
			k.cbox("grey", Vector3(0, y, -0.78), Vector3(5.2, 0.05, 0.06), 0.01)
		# chap yon shisha
		k.quad("glass", Vector3(-2.6, 0.25, -0.75), Vector3(-2.6, 0.25, 0.45), Vector3(-2.6, 2.4, 0.45), Vector3(-2.6, 2.4, -0.75), Vector3(1, 0, 0))
		# o'ng yonda yoritilgan e'lon qutisi (lightbox)
		k.cbox("grey", Vector3(2.6, 1.25, -0.15), Vector3(0.16, 1.95, 1.25), 0.02)
		k.cbox("panel", Vector3(2.6, 1.3, -0.15), Vector3(0.18, 1.7, 1.05), 0.01)
		# o'rindiq: 3 ta yog'och taxta, metall oyoqlar
		for j in 3:
			k.cbox("wood", Vector3(-0.3, 0.46, -0.5 + j * 0.13), Vector3(3.6, 0.04, 0.11), 0.01)
		k.cbox("wood", Vector3(-0.3, 0.72, -0.66), Vector3(3.6, 0.2, 0.04), 0.01)
		for x in [-1.9, -0.3, 1.3]:
			k.cbox("dark", Vector3(x, 0.22, -0.4), Vector3(0.06, 0.44, 0.4), 0.01)
		# yo'nalish belgisi ustuni
		k.cyl("grey", Vector3(3.35, 0, 0.85), 0.04, 3.0, 8)
		k.cbox("white", Vector3(3.35, 2.6, 0.85), Vector3(0.62, 0.62, 0.05), 0.02)
		k.cbox("blue", Vector3(3.35, 2.6, 0.83), Vector3(0.66, 0.66, 0.02), 0.01)
		_cache["bekat"] = k.commit(mats())
	var root := Node3D.new()
	root.name = "Bekat"
	for s in _cache["bekat"]:
		var mi := MeshInstance3D.new()
		mi.mesh = s[0]
		mi.material_override = s[1]
		mi.visibility_range_end = 300.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if s[1] == mats()["glass"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	var nm := name.to_upper()
	if nm.length() > 26:
		nm = nm.substr(0, 25) + "."
	_sign(root, nm, Vector3(0, 2.52, 1.05), 5.3, clampi(int(5.3 / (0.0045 * 0.62 * maxf(1.0, float(nm.length())))), 24, 44), Color(0.1, 0.22, 0.42), false)
	_sign(root, "A", Vector3(3.35, 2.75, 0.88), 0.5, 64, Color(0.12, 0.3, 0.62), false)
	_sign(root, routes, Vector3(3.35, 2.47, 0.88), 0.56, 30, Color(0.1, 0.1, 0.1), false)
	return root


# ------------------------------------------------------------------ bankomat, terminal, pochta, dorixona

## Kichik ko'cha jihozlari (23, 30). Old tomoni +Z. kind: "atm", "terminal", "pochta", "dorixona".
static func street_item(kind: String) -> Node3D:
	var key := "item_" + kind
	if not _cache.has(key):
		var k := Kit.new()
		match kind:
			"atm":
				# bankomat: to'q kulrang tumba, qiya ekran, klaviatura, tepasida yoritilgan bank paneli
				k.cbox("grey", Vector3(0, 0.75, 0), Vector3(0.78, 1.5, 0.62), 0.04)
				k.cbox("dark", Vector3(0, 1.28, 0.3), Vector3(0.5, 0.36, 0.04), 0.01)
				k.cbox("panel", Vector3(0, 1.3, 0.32), Vector3(0.4, 0.26, 0.02), 0.005)
				k.xf = Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0, 1.0, 0.36))
				k.cbox("chrome", Vector3.ZERO, Vector3(0.42, 0.03, 0.2), 0.01)
				k.xf = Transform3D.IDENTITY
				k.cbox("dark", Vector3(0, 0.86, 0.32), Vector3(0.26, 0.04, 0.02), 0.005)
				k.cbox("green", Vector3(0, 1.66, 0.02), Vector3(0.84, 0.3, 0.68), 0.03)
				k.cbox("panel", Vector3(0, 1.66, 0.36), Vector3(0.7, 0.18, 0.02), 0.005)
			"terminal":
				# to'lov terminali: tor, baland, sariq-oq, sensorli ekran
				k.cbox("white", Vector3(0, 0.8, 0), Vector3(0.52, 1.6, 0.42), 0.05)
				k.cbox("f_yel", Vector3(0, 1.72, 0), Vector3(0.56, 0.28, 0.46), 0.05)
				k.cbox("dark", Vector3(0, 1.25, 0.215), Vector3(0.38, 0.5, 0.02), 0.01)
				k.cbox("panel", Vector3(0, 1.27, 0.225), Vector3(0.32, 0.42, 0.01), 0.005)
				k.cbox("dark", Vector3(0, 0.82, 0.215), Vector3(0.18, 0.06, 0.02), 0.005)
			"pochta":
				# pochta qutisi: ko'k quti ustun ustida, qiya tom, sariq tasma, xat tirqishi
				k.cyl("grey", Vector3(0, 0, 0), 0.04, 0.85, 8)
				k.cbox("blue", Vector3(0, 1.12, 0), Vector3(0.42, 0.55, 0.3), 0.03)
				k.xf = Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0, 1.42, 0.01))
				k.cbox("blue", Vector3.ZERO, Vector3(0.46, 0.04, 0.36), 0.01)
				k.xf = Transform3D.IDENTITY
				k.cbox("f_yel", Vector3(0, 1.2, 0.152), Vector3(0.42, 0.07, 0.01), 0.003)
				k.cbox("dark", Vector3(0, 1.3, 0.152), Vector3(0.22, 0.025, 0.012), 0.003)
			_:
				# dorixona: ustundagi yashil xoch (ikki tomonlama, ichidan yoritilgan)
				k.cyl("grey", Vector3(0, 0, 0), 0.045, 2.75, 8)
				for z in [-0.06, 0.06]:
					k.cbox("pharm", Vector3(0, 3.1, z), Vector3(0.64, 0.2, 0.06), 0.01)
					k.cbox("pharm", Vector3(0, 3.1, z), Vector3(0.2, 0.64, 0.06), 0.01)
				k.cbox("grey", Vector3(0, 3.1, 0), Vector3(0.22, 0.22, 0.07), 0.01)
		var mm := mats()
		if not mm.has("pharm"):
			var ph := StandardMaterial3D.new()
			ph.albedo_color = Color(0.1, 0.75, 0.3)
			ph.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mm["pharm"] = ph
		_cache[key] = k.commit(mm)
	var root := Node3D.new()
	root.name = "Item_" + kind
	for s in _cache[key]:
		var mi := MeshInstance3D.new()
		mi.mesh = s[0]
		mi.material_override = s[1]
		mi.visibility_range_end = 120.0 if kind != "dorixona" else 220.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		root.add_child(mi)
	return root


# ------------------------------------------------------------------ o't, gul, tosh (25, 27)

## O't tutami / gul to'pi / mayda toshlar: kesishgan kartalar (o't, gul) yoki past poli tosh.
## kind: "ot" (o't), "gul_q" (qizil atirgul), "gul_s" (sariq barqutgul), "tosh".
static func tuft(kind: String) -> Array:
	var key := "tuft_" + kind
	if _cache.has(key):
		return _cache[key]
	var out: Array
	if kind == "tosh":
		var k := Kit.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		for i in 5:
			var c := Vector3(rng.randf_range(-0.25, 0.25), 0.0, rng.randf_range(-0.25, 0.25))
			k.dome("stone", c, rng.randf_range(0.04, 0.09), rng.randf_range(0.03, 0.06), 5, 2)
		var mm := mats()
		if not mm.has("stone"):
			var st := StandardMaterial3D.new()
			st.albedo_texture = _noise_tex(Color(0.45, 0.43, 0.4), Color(0.62, 0.6, 0.56), 0.5, 64, 31)
			st.roughness = 0.95
			mm["stone"] = st
		out = k.commit(mm)[0]
	else:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(kind)
		var blade := Color(0.33, 0.45, 0.17) if kind == "ot" else Color(0.2, 0.38, 0.14)
		for b in 26:
			var x0 := rng.randf_range(10, 54)
			var h := rng.randf_range(24, 60) if kind == "ot" else rng.randf_range(20, 44)
			var lean := rng.randf_range(-10, 10)
			for t in int(h):
				var f := float(t) / h
				var x := int(x0 + lean * f * f)
				var y := 63 - t
				var c := blade.lightened(rng.randf_range(-0.05, 0.15) + f * 0.15)
				if kind == "ot" and f > 0.75:
					c = c.lerp(Color(0.62, 0.58, 0.3), 0.5)
				for dx in (2 if f < 0.6 else 1):
					img.set_pixel(clampi(x + dx, 0, 63), clampi(y, 0, 63), c)
		if kind != "ot":
			var petal := Color(0.78, 0.1, 0.16) if kind == "gul_q" else Color(0.98, 0.7, 0.12)
			for fl in 9:
				var cx := rng.randi_range(12, 52)
				var cy := rng.randi_range(8, 30)
				for dy in range(-4, 5):
					for dx in range(-4, 5):
						if dx * dx + dy * dy <= 14:
							img.set_pixel(clampi(cx + dx, 0, 63), clampi(cy + dy, 0, 63), petal.lightened(rng.randf_range(-0.1, 0.15)).darkened(0.15 if dx * dx + dy * dy < 3 else 0.0))
		img.generate_mipmaps()
		var mt := StandardMaterial3D.new()
		mt.albedo_texture = ImageTexture.create_from_image(img)
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mt.alpha_scissor_threshold = 0.4
		mt.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		mt.roughness = 0.9
		mt.backlight_enabled = true
		mt.backlight = Color(0.25, 0.3, 0.1)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var W := 0.42 if kind == "ot" else 0.5
		var H := 0.38 if kind == "ot" else 0.45
		for c in 3:
			var a := c * PI / 3.0
			var d := Vector3(cos(a), 0, sin(a)) * W * 0.5
			var q := [-d, d, d + Vector3(0, H, 0), -d + Vector3(0, H, 0)]
			var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
			for i in [0, 1, 2, 0, 2, 3]:
				st.set_normal(Vector3.UP)
				st.set_uv(uv[i])
				st.add_vertex(q[i])
		out = [st.commit(), mt]
	_cache[key] = out
	return out


# ------------------------------------------------------------------ yo'l belgilari (53-75)

## O'zbekiston yo'l belgilari (Vena konvensiyasi, GOST ga yaqin), noldan koddan chizilgan.
## Turlar: give_way 2.4, main_road 2.1, stop 2.5, crossing 5.19, one_way 5.5, no_entry 3.1, bump 1.17, children 1.23.
const SIGN_KINDS := ["give_way", "main_road", "stop", "crossing", "one_way", "no_entry", "bump", "children", "parking",
	"speed30", "speed40", "speed50", "speed70"]
const _SIGN_PX := 96
const _RED := Color(0.78, 0.1, 0.1)
const _BLUE := Color(0.05, 0.3, 0.68)
const _WHITE := Color(0.93, 0.93, 0.9)
const _YEL := Color(0.97, 0.76, 0.1)
const _BLK := Color(0.07, 0.07, 0.08)

## Qavariq ko'pburchak ichidagi masofa (musbat = ichkarida), pts soat strelkasiga qarshi.
static func _convex(p: Vector2, pts: PackedVector2Array) -> float:
	var d := 9.0
	for i in pts.size():
		var a := pts[i]
		var e := (pts[(i + 1) % pts.size()] - a).normalized()
		d = minf(d, (p - a).cross(e) * -1.0)
	return d

static func _seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))

static func _ngon(n: int, r: float, rot: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		var a := rot + TAU * i / n
		out.append(Vector2(cos(a), sin(a)) * r)
	return out

## Piyoda belgisi (qora odamcha): c markaz, s o'lcham.
static func _walker(p: Vector2, c: Vector2, s: float) -> bool:
	var q := (p - c) / s
	if q.distance_to(Vector2(0.05, 0.78)) < 0.17:
		return true
	var t := 0.1
	return (_seg(q, Vector2(0.0, 0.58), Vector2(-0.08, 0.0)) < t or _seg(q, Vector2(-0.08, 0.0), Vector2(-0.4, -0.75)) < t
		or _seg(q, Vector2(-0.08, 0.0), Vector2(0.3, -0.75)) < t or _seg(q, Vector2(0.0, 0.5), Vector2(-0.38, 0.12)) < t * 0.8
		or _seg(q, Vector2(0.0, 0.5), Vector2(0.36, 0.2)) < t * 0.8)

## 5x7 piksel harflar (STOP uchun).
const _GLYPH := {"S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
	"T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
	"O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
	"P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
	"0": ["01110", "10001", "10011", "10101", "11001", "10001", "01110"],
	"3": ["11110", "00001", "00001", "01110", "00001", "00001", "11110"],
	"4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
	"5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
	"7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"]}

static func _text(p: Vector2, s: String, c: Vector2, h: float) -> bool:
	var cw := h / 7.0
	var x0 := c.x - (s.length() * 6 - 1) * cw * 0.5
	var col := floori((p.x - x0) / cw)
	var row := floori((c.y + h * 0.5 - p.y) / cw)
	if row < 0 or row > 6 or col < 0:
		return false
	var ch := col / 6
	if ch >= s.length() or col % 6 == 5:
		return false
	return String(_GLYPH[s[ch]][row])[col % 6] == "1"

## Belgi rangi p nuqtada (p: -1..1, y yuqoriga). a = 0 bo'lsa belgi tashqarisi.
static func _sign_px(kind: String, p: Vector2) -> Color:
	if kind.begins_with("speed"):   # 3.24 "Eng yuqori tezlik": oq doira, qizil halqa, qora son
		var r := p.length()
		if r > 0.98: return Color(0, 0, 0, 0)
		if r > 0.76: return _RED
		return _BLK if _text(p, kind.substr(5), Vector2.ZERO, 0.62) else _WHITE
	match kind:
		"give_way":
			var d := _convex(p, PackedVector2Array([Vector2(-0.98, 0.84), Vector2(0.0, -0.86), Vector2(0.98, 0.84)]))
			if d < 0.0: return Color(0, 0, 0, 0)
			return _WHITE if d > 0.2 else _RED
		"main_road":
			var d := _convex(p, PackedVector2Array([Vector2(0, -0.98), Vector2(0.98, 0), Vector2(0, 0.98), Vector2(-0.98, 0)]))
			if d < 0.0: return Color(0, 0, 0, 0)
			return _YEL if d > 0.2 else (_WHITE if d > 0.04 else _BLK)
		"stop":
			var d := _convex(p, _ngon(8, 0.99, PI / 8.0))
			if d < 0.0: return Color(0, 0, 0, 0)
			if d < 0.05: return _WHITE
			return _WHITE if _text(p, "STOP", Vector2.ZERO, 0.5) else _RED
		"no_entry":
			var r := p.length()
			if r > 0.98: return Color(0, 0, 0, 0)
			return _WHITE if absf(p.y) < 0.17 and absf(p.x) < 0.68 else _RED
		"parking":     # 6.4 "Joy to'xtash joyi": ko'k kvadrat, oq P
			if absf(p.x) > 0.96 or absf(p.y) > 0.96: return Color(0, 0, 0, 0)
			if absf(p.x) > 0.9 or absf(p.y) > 0.9: return _WHITE
			return _WHITE if _text(p, "P", Vector2.ZERO, 1.25) else _BLUE
		"crossing", "one_way":
			if absf(p.x) > 0.96 or absf(p.y) > 0.96: return Color(0, 0, 0, 0)
			if absf(p.x) > 0.9 or absf(p.y) > 0.9: return _WHITE
			if kind == "one_way":
				var arrow := (absf(p.x) < 0.12 and p.y < 0.25 and p.y > -0.75) or _convex(p, PackedVector2Array([Vector2(-0.42, 0.2), Vector2(0.42, 0.2), Vector2(0.0, 0.78)])) > 0.0
				return _WHITE if arrow else _BLUE
			var tri := _convex(p, PackedVector2Array([Vector2(-0.8, -0.72), Vector2(0.8, -0.72), Vector2(0.0, 0.8)]))
			if tri < 0.0: return _BLUE
			if _walker(p, Vector2(0.0, -0.1), 0.62): return _BLK
			if p.y < -0.55 and p.y > -0.68 and fmod(p.x + 2.0, 0.24) < 0.12: return _BLK
			return _WHITE
		_:
			# ogohlantiruvchi uchburchak (bump, children)
			var d := _convex(p, PackedVector2Array([Vector2(-0.98, -0.84), Vector2(0.98, -0.84), Vector2(0.0, 0.86)]))
			if d < 0.0: return Color(0, 0, 0, 0)
			if d < 0.17: return _RED
			if kind == "bump":
				var hump := p.y > -0.5 and p.y < -0.5 + 0.32 * maxf(0.0, cos(p.x * 2.4)) and absf(p.x) < 0.65
				return _BLK if hump or (absf(p.y + 0.55) < 0.04 and absf(p.x) < 0.65) else _WHITE
			if _walker(p, Vector2(-0.2, -0.22), 0.42) or _walker(p * Vector2(-1, 1), Vector2(-0.24, -0.3), 0.32): return _BLK
			return _WHITE

## Belgi teksturasi: chap yarmi old tomoni, o'ng yarmi orqasi (kulrang tunuka). 2x2 nuqtadan o'rtacha.
static func _sign_tex(kind: String) -> ImageTexture:
	var S := _SIGN_PX
	var img := Image.create(S * 2, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var acc := Color(0, 0, 0, 0)
			for o: Vector2 in [Vector2(0.25, 0.25), Vector2(0.75, 0.25), Vector2(0.25, 0.75), Vector2(0.75, 0.75)]:
				var p := Vector2((x + o.x) / S * 2.0 - 1.0, 1.0 - (y + o.y) / S * 2.0)
				var c := _sign_px(kind, p)
				acc += Color(c.r * c.a, c.g * c.a, c.b * c.a, c.a)
			var a := acc.a / 4.0
			var col := Color(acc.r / maxf(acc.a, 0.001), acc.g / maxf(acc.a, 0.001), acc.b / maxf(acc.a, 0.001), a)
			# eskirish: quyoshda bir oz oqargan, mayda dog'lar
			var w := 0.04 * float((x * 13 + y * 7) % 5) / 5.0
			img.set_pixel(x, y, col.lightened(w))
			# orqa tomoni ko'zgu (chap-o'ng teskari), kulrang
			img.set_pixel(S * 2 - 1 - x, y, Color(0.52, 0.53, 0.54, a).darkened(w))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## Yo'l belgisi ustun bilan: [[mesh, material], ...]. Old tomoni +Z, ustun (0,0,0) da, plita markazi 2.3 m.
static func road_sign(kind: String) -> Array:
	var key := "sign_" + kind
	if _cache.has(key):
		return _cache[key]
	var k := Kit.new()
	k.cyl("m", Vector3.ZERO, 0.035, 2.72, 8)
	k.cbox("m", Vector3(0, 2.3, 0.045), Vector3(0.06, 0.5, 0.03), 0.01)   # kronshteyn: ustun va plita orasida
	var mm := mats()
	if not mm.has("m"):
		mm["m"] = _paint(Color(0.55, 0.56, 0.57), 31)
	var out: Array = k.commit(mm)
	var s := 0.82 if kind in ["give_way", "bump", "children"] else 0.7
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Vector3(0, 2.3, 0.0)
	var h := s * 0.5
	for side in [0, 1]:
		var z := 0.072 if side == 0 else 0.06     # plita ustun oldida (ustun yuzini to'smasin)
		var nz := 1.0 if side == 0 else -1.0
		var u0 := 0.0 if side == 0 else 0.5
		# old tomonda x o'ngga, orqada teskari (tekstura ko'zgulangan)
		var q := [Vector3(-h, -h, z), Vector3(h, -h, z), Vector3(h, h, z), Vector3(-h, h, z)]
		var uv := [Vector2(u0, 1), Vector2(u0 + 0.5, 1), Vector2(u0 + 0.5, 0), Vector2(u0, 0)]
		if side == 1:
			uv = [Vector2(1.0, 1), Vector2(0.5, 1), Vector2(0.5, 0), Vector2(1.0, 0)]
		var idx := [0, 2, 1, 0, 3, 2] if side == 0 else [0, 1, 2, 0, 2, 3]     # Godot old yuzasi = soat strelkasi bo'yicha (aks holda yuz orqadan, ko'zgulangan ko'rinardi)
		for i in idx:
			st.set_normal(Vector3(0, 0, nz))
			st.set_uv(uv[i])
			st.add_vertex(c + q[i])
	var pm := StandardMaterial3D.new()
	pm.albedo_texture = _sign_tex(kind)
	pm.alpha_scissor_threshold = 0.5
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	pm.roughness = 0.45
	pm.metallic_specular = 0.7
	pm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	out.append([st.commit(), pm])
	_cache[key] = out
	return out


## Yo'l kamerasi (foto-video qayd): 5 m ustun, yo'l ustiga chiqqan qo'l, oq korpusli kamera. Old tomoni +Z.
static func road_camera() -> Array:
	if _cache.has("road_camera"):
		return _cache["road_camera"]
	var k := Kit.new()
	k.cyl("m", Vector3.ZERO, 0.07, 5.2, 10, 0.055)
	k.cbox("m", Vector3(0, 5.1, 0.6), Vector3(0.08, 0.08, 1.3), 0.015)
	k.cbox("white", Vector3(0, 4.92, 1.15), Vector3(0.2, 0.18, 0.42), 0.03)
	k.cbox("dark", Vector3(0, 4.92, 1.37), Vector3(0.15, 0.13, 0.03), 0.01)
	k.cbox("white", Vector3(0, 5.04, 1.12), Vector3(0.26, 0.02, 0.5), 0.005)       # quyosh soyabon
	k.cbox("grey", Vector3(0, 1.4, 0.09), Vector3(0.28, 0.4, 0.14), 0.02)          # ustundagi quti
	var mm := mats()
	if not mm.has("m"):
		mm["m"] = _paint(Color(0.55, 0.56, 0.57), 31)
	_cache["road_camera"] = k.commit(mm)
	return _cache["road_camera"]


## Sun'iy notekislik moduli (rezina "lejachiy politsiyachi"): 0.5 m eni, 0.9 m bo'yi, 5 cm baland. [sariq, qora].
static func bump_modules() -> Array:
	if _cache.has("bump"):
		return _cache["bump"]
	var out: Array = []
	for col in [Color(0.95, 0.72, 0.08), Color(0.08, 0.08, 0.08)]:
		var k := Kit.new()
		k.cbox("b", Vector3(0, 0.025, 0), Vector3(0.5, 0.05, 0.9), 0.022)
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.85
		out.append(k.commit({"b": m})[0])
	_cache["bump"] = out
	return out
