extends RefCounted
## O'zimiz koddan yasagan Toshkent daraxtlari (internetdan hech narsa olinmagan).
## Turlar: chinor, tut, terak, akatsiya, archa, o'rik, qayrag'och, yong'oq; har biri VARIANTS xil (urug' bilan).
## Har daraxt: shoxlanadigan tana va shoxlar (egri, ingichkalashadigan quvur), uchlarida barg
## to'plamlari (koddan chizilgan barg teksturasi, alpha-to-coverage yumshoq chet), barglarda
## sharsimon normal (toj hajmli ko'rinadi), ichkarida to'qroq (AO), quyosh orqadan yoritadi
## (backlight), shamolda tebranadi. Ko'cha daraxtlarining tanasi pastdan oqlangan (INSTANCE_CUSTOM.x).
## Mesh: 2 sirt (po'stloq, barg). lod 0 yaqin, 1 uzoq (kam karta, soddaroq tana).

const SeasonGLSL = preload("res://scripts/season_glsl.gd")
const SPECIES := ["chinor", "tut", "terak", "akatsiya", "archa", "orik", "qayragoch", "yongoq"]
const VARIANTS := 3

static var _meshes := {}
static var _bark_mats := {}
static var _leaf_mats := {}

## Tur parametrlari: trunk = tana balandligi (m), h = umumiy balandlik, limbs = asosiy shoxlar soni,
## spread = shoxlarning yuqoriga nisbatan burchagi (rad), depth = shoxlanish chuqurligi,
## card = barg kartasi o'lchami, dens = har shox uchida to'plamlar, r0 = tana radiusi.
const P := {
	"chinor": {"trunk": 3.4, "h": 15.0, "limbs": 5, "spread": 0.75, "depth": 3, "card": 2.5, "dens": 7, "r0": 0.32, "leaf": Color(0.3, 0.47, 0.2)},
	"tut": {"trunk": 1.9, "h": 8.5, "limbs": 5, "spread": 0.95, "depth": 3, "card": 1.9, "dens": 6, "r0": 0.2, "leaf": Color(0.28, 0.46, 0.18)},
	"terak": {"trunk": 2.0, "h": 20.0, "limbs": 0, "spread": 0.22, "depth": 2, "card": 1.4, "dens": 3, "r0": 0.25, "leaf": Color(0.33, 0.5, 0.22)},
	"akatsiya": {"trunk": 2.6, "h": 10.0, "limbs": 4, "spread": 0.7, "depth": 3, "card": 2.0, "dens": 6, "r0": 0.2, "leaf": Color(0.38, 0.52, 0.2)},
	"archa": {"trunk": 0.6, "h": 9.0, "limbs": 0, "spread": 1.35, "depth": 1, "card": 1.7, "dens": 4, "r0": 0.18, "leaf": Color(0.13, 0.27, 0.16)},
	"orik": {"trunk": 1.2, "h": 5.5, "limbs": 4, "spread": 0.9, "depth": 3, "card": 1.6, "dens": 6, "r0": 0.14, "leaf": Color(0.32, 0.48, 0.2)},
	# qayrag'och (karagach): eski Toshkent ko'chalarining asosiy daraxti, zich dumaloq to'q toj, mayda barg
	"qayragoch": {"trunk": 2.4, "h": 12.5, "limbs": 6, "spread": 0.85, "depth": 3, "card": 2.2, "dens": 8, "r0": 0.27, "leaf": Color(0.24, 0.4, 0.17)},
	# yong'oq: hovlilarda, keng yoyiq toj, och yashil katta barg, och kulrang po'stloq
	"yongoq": {"trunk": 2.0, "h": 11.0, "limbs": 4, "spread": 1.05, "depth": 3, "card": 2.4, "dens": 5, "r0": 0.26, "leaf": Color(0.36, 0.5, 0.22)},
}


static func mesh(sp: String, variant: int, lod: int) -> ArrayMesh:
	var key := "%s_%d_%d" % [sp, variant, lod]
	if not _meshes.has(key):
		_meshes[key] = _build(sp, variant, lod)
	return _meshes[key]


# ------------------------------------------------------------------ geometriya

class B:
	var bark := SurfaceTool.new()
	var leaf := SurfaceTool.new()
	var rng := RandomNumberGenerator.new()
	var tips: Array = []          # [pos, dir, size]
	var lod := 0
	func _init() -> void:
		bark.begin(Mesh.PRIMITIVE_TRIANGLES)
		leaf.begin(Mesh.PRIMITIVE_TRIANGLES)

	func _tri(st: SurfaceTool, a: Array, b: Array, c: Array) -> void:
		# a/b/c = [pos, normal, uv, color]; old tomoni normal tomonga
		var n: Vector3 = a[1] + b[1] + c[1]
		if ((b[0] as Vector3) - a[0]).cross((c[0] as Vector3) - a[0]).dot(n) > 0.0:
			var t := b; b = c; c = t
		for v in [a, b, c]:
			st.set_normal(v[1]); st.set_uv(v[2]); st.set_color(v[3]); st.add_vertex(v[0])

	## Ingichkalashadigan quvur: nuqtalar yo'li bo'ylab, har nuqtada radius.
	func tube(path: Array, radii: Array, sides: int, v0: float) -> void:
		var rings: Array = []
		var up := Vector3.UP
		for i in path.size():
			var d: Vector3 = ((path[mini(i + 1, path.size() - 1)] as Vector3) - (path[maxi(i - 1, 0)] as Vector3)).normalized()
			var side := d.cross(up)
			if side.length() < 0.01:
				side = d.cross(Vector3.RIGHT)
			side = side.normalized()
			var fw := side.cross(d).normalized()
			var ring: Array = []
			for s in sides + 1:
				var a := TAU * s / sides
				var nrm := (side * cos(a) + fw * sin(a))
				ring.append([(path[i] as Vector3) + nrm * float(radii[i]), nrm])
			rings.append(ring)
		var vacc := v0
		for i in path.size() - 1:
			var seg := (path[i + 1] as Vector3).distance_to(path[i])
			var circ := TAU * float(radii[i])
			for s in sides:
				var u0 := float(s) / sides * maxf(1.0, circ / 0.6)
				var u1 := float(s + 1) / sides * maxf(1.0, circ / 0.6)
				var p00: Array = rings[i][s]; var p01: Array = rings[i][s + 1]
				var p10: Array = rings[i + 1][s]; var p11: Array = rings[i + 1][s + 1]
				var c := Color(1, 1, 1, 0.0)
				var A := [p00[0], p00[1], Vector2(u0, vacc), c]
				var Bv := [p01[0], p01[1], Vector2(u1, vacc), c]
				var C := [p11[0], p11[1], Vector2(u1, vacc + seg), c]
				var D := [p10[0], p10[1], Vector2(u0, vacc + seg), c]
				_tri(bark, A, Bv, C)
				_tri(bark, A, C, D)
			vacc += seg

	## Egri shox: boshlanish, yo'nalish, uzunlik, radius; tropizm = yuqoriga/pastga og'ish.
	func limb(p0: Vector3, dir: Vector3, L: float, r0: float, r1: float, segs: int, trop: float, wob: float) -> Array:
		var path: Array = [p0]
		var radii: Array = [r0]
		var p := p0
		var d := dir.normalized()
		for i in segs:
			d = (d + Vector3(rng.randf_range(-wob, wob), trop, rng.randf_range(-wob, wob))).normalized()
			p += d * (L / segs)
			path.append(p)
			radii.append(lerpf(r0, r1, float(i + 1) / segs))
		return [path, radii, d]

	## Barg to'plami: 2 ta kesishgan karta (yaqin LOD) yoki 1 ta katta (uzoq), sharsimon normal.
	func cluster(pos: Vector3, size: float, center: Vector3, crown_r: float, sway: float) -> void:
		var cards := 2 if lod == 0 else 1
		var a0 := rng.randf() * TAU
		for c in cards:
			var a := a0 + c * PI / 2.0 + rng.randf_range(-0.3, 0.3)
			var tilt := rng.randf_range(-0.5, 0.5)
			var rt := Vector3(cos(a), 0, sin(a))
			var upv := Vector3(0, cos(tilt), 0) + Vector3(-sin(a), 0, cos(a)) * sin(tilt)
			var hs := size * 0.5
			var q := [pos - rt * hs - upv * hs, pos + rt * hs - upv * hs, pos + rt * hs + upv * hs, pos - rt * hs + upv * hs]
			var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
			var vs: Array = []
			for i in 4:
				var v: Vector3 = q[i]
				var off := v - center
				var nrm := (off / maxf(crown_r, 0.5) + Vector3(0, 0.35, 0)).normalized()
				# AO: toj markaziga yaqin va pastki qism to'qroq
				var depth := clampf(off.length() / maxf(crown_r, 0.5), 0.0, 1.2)
				var ao := clampf(0.5 + 0.5 * depth + 0.12 * clampf(off.y / maxf(crown_r, 0.5), -1.0, 1.0), 0.25, 1.0)
				vs.append([v, nrm, uvs[i], Color(ao, rng.randf(), 0, sway)])
			_tri(leaf, vs[0], vs[1], vs[2])
			_tri(leaf, vs[0], vs[2], vs[3])


static func _build(sp: String, variant: int, lod: int) -> ArrayMesh:
	if lod >= 2:
		return _build_far(sp, variant)
	var pr: Dictionary = P[sp]
	var b := B.new()
	b.lod = lod
	b.rng.seed = hash(sp) + variant * 7919
	var rng := b.rng
	var H: float = pr["h"] * rng.randf_range(0.88, 1.1)
	var r0: float = pr["r0"]
	var sides := 7 if lod == 0 else 4
	var crown_c := Vector3.ZERO
	var crown_r := 1.0
	match sp:
		"terak", "archa":
			# tik o'q tana; atrofida qavat-qavat kalta shoxlar (terak: yuqoriga, archa: pastga egilgan)
			var segs := 8 if lod == 0 else 4
			var res: Array = b.limb(Vector3.ZERO, Vector3(rng.randf_range(-0.03, 0.03), 1, rng.randf_range(-0.03, 0.03)), H, r0, 0.03, segs, 0.0, 0.025)
			b.tube(res[0], res[1], sides, 0.0)
			crown_c = Vector3(0, H * 0.55, 0)
			crown_r = H * (0.16 if sp == "terak" else 0.3)
			var path: Array = res[0]
			var whorls := 14 if sp == "terak" else 16
			var y0: float = pr["trunk"]
			for w in whorls:
				var t := float(w) / (whorls - 1)
				var y := lerpf(y0, H * 0.97, t)
				var axis_p: Vector3 = path[clampi(int(y / H * segs), 0, path.size() - 1)]
				axis_p.y = y
				var n_br := 4 if sp == "terak" else 6
				var reach := (H * 0.13 * (1.0 - t * 0.6)) if sp == "terak" else (H * 0.36 * (1.0 - t) + 0.25)
				for k in n_br:
					var a := TAU * k / n_br + w * 0.9 + rng.randf_range(-0.3, 0.3)
					var hd := Vector3(cos(a), 0, sin(a))
					var dir := (hd + Vector3(0, 2.4 if sp == "terak" else -0.25, 0)).normalized()
					var lr: Array = b.limb(axis_p, dir, reach, r0 * 0.22 * (1.0 - t * 0.7) + 0.015, 0.01, 2, 0.06 if sp == "terak" else -0.08, 0.12)
					if lod == 0:
						b.tube(lr[0], lr[1], 3, 0.0)
					var pth: Array = lr[0]
					for q in pr["dens"]:
						var f := (float(q) + 0.6) / float(pr["dens"])
						var pp: Vector3 = (pth[0] as Vector3).lerp(pth[pth.size() - 1], f)
						if lod == 1 and q % 2 == 1:
							continue
						var sz: float = pr["card"] * rng.randf_range(0.8, 1.15) * (1.0 if sp == "terak" else (1.0 - t * 0.35)) * (1.6 if lod == 1 else 1.0)
						b.cluster(pp + Vector3(0, rng.randf_range(-0.2, 0.2), 0), sz, crown_c, crown_r, clampf(y / H, 0.2, 1.0))
		_:
			# yoyiluvchi toj: tana, keyin asosiy shoxlar, ular yana shoxlanadi; uchlarida barg to'plamlari
			var T: float = pr["trunk"] * rng.randf_range(0.85, 1.15)
			var tr: Array = b.limb(Vector3.ZERO, Vector3(rng.randf_range(-0.08, 0.08), 1, rng.randf_range(-0.08, 0.08)), T, r0, r0 * 0.78, 4 if lod == 0 else 2, 0.0, 0.05)
			# ildiz bo'g'zi: pastda biroz yo'g'onroq
			(tr[1] as Array)[0] = r0 * 1.25
			b.tube(tr[0], tr[1], sides, 0.0)
			var top: Vector3 = (tr[0] as Array)[-1]
			crown_r = (H - T) * 0.55
			crown_c = top + Vector3(0, crown_r * 0.75, 0)
			var stack: Array = []   # [pos, dir, len, radius, level]
			var nl: int = pr["limbs"]
			var a0 := rng.randf() * TAU
			for i in nl:
				var a := a0 + TAU * i / nl + rng.randf_range(-0.35, 0.35)
				var sp_a: float = pr["spread"] * rng.randf_range(0.8, 1.2)
				var dir := Vector3(cos(a) * sin(sp_a), cos(sp_a), sin(a) * sin(sp_a))
				stack.append([top - Vector3(0, rng.randf_range(0.0, 0.5), 0), dir, (H - T) * rng.randf_range(0.42, 0.55), r0 * 0.62, 0])
			# markaziy yetakchi shox (chinor, akatsiya)
			if sp == "chinor" or sp == "akatsiya" or sp == "qayragoch":
				stack.append([top, Vector3(0, 1, 0), (H - T) * 0.5, r0 * 0.55, 0])
			var maxd: int = pr["depth"]
			while not stack.is_empty():
				var e: Array = stack.pop_back()
				var lv: int = e[4]
				var L: float = e[2]
				var rr: float = e[3]
				var segs := (3 if lv == 0 else 2) if lod == 0 else 1
				var lr: Array = b.limb(e[0], e[1], L, rr, rr * 0.6, segs, 0.05 if sp != "tut" else -0.02, 0.18)
				if lod == 0 or lv == 0:
					b.tube(lr[0], lr[1], maxi(3, sides - lv * 2), 0.0)
				var pth: Array = lr[0]
				var end: Vector3 = pth[pth.size() - 1]
				var dend: Vector3 = lr[2]
				if lv + 1 < maxd:
					var kids := 3 if lv == 0 else 2
					for kk in kids:
						var ax := dend.cross(Vector3.UP)
						if ax.length() < 0.05:
							ax = Vector3.RIGHT
						var nd := dend.rotated(ax.normalized(), rng.randf_range(0.35, 0.8)).rotated(dend, TAU * kk / kids + rng.randf_range(-0.5, 0.5))
						# o'rtadan ham shox chiqadi
						var from: Vector3 = (pth[0] as Vector3).lerp(end, rng.randf_range(0.55, 1.0))
						stack.append([from, nd, L * rng.randf_range(0.55, 0.72), rr * 0.6, lv + 1])
				else:
					# barg to'plamlari: shox uchi atrofida va bo'ylab
					var nd2: int = pr["dens"] if lod == 0 else maxi(2, int(round(float(pr["dens"]) * 0.6)))
					for q in nd2:
						var f := rng.randf_range(0.35, 1.0)
						var pp: Vector3 = (pth[0] as Vector3).lerp(end, f) + Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.3, 0.8), rng.randf_range(-1.0, 1.0)) * float(pr["card"]) * 0.6
						var sz: float = pr["card"] * rng.randf_range(0.8, 1.2) * (1.5 if lod == 1 else 1.0)
						b.cluster(pp, sz, crown_c, crown_r, clampf(pp.y / H, 0.25, 1.0))
	b.bark.generate_tangents()
	var am := b.bark.commit()
	am.surface_set_material(0, bark_mat(sp))
	b.leaf.commit(am)
	am.surface_set_material(1, leaf_mat(sp))
	return am


## Eng uzoq LOD (220+ m): 3 qirrali tana va toj shakli bo'yicha 7-9 ta katta barg kartasi (~20 uchburchak).
static func _build_far(sp: String, variant: int) -> ArrayMesh:
	var pr: Dictionary = P[sp]
	var b := B.new()
	b.lod = 2
	b.rng.seed = hash(sp) + variant * 7919
	var rng := b.rng
	var H: float = pr["h"] * rng.randf_range(0.88, 1.1)
	var tall := sp == "terak" or sp == "archa"
	var T: float = (H * 0.15) if tall else float(pr["trunk"])
	b.tube([Vector3.ZERO, Vector3(0, T + 0.8, 0)], [pr["r0"], float(pr["r0"]) * 0.7], 3, 0.0)
	var cc := Vector3(0, (T + H) * 0.5, 0) if tall else Vector3(0, T + (H - T) * 0.5, 0)
	var rx: float = (H * (0.12 if sp == "terak" else 0.22)) if tall else (H - T) * 0.55
	var ry: float = (H - T) * 0.5
	var n := 9 if not tall else 7
	for i in n:
		var a := TAU * i / n + rng.randf_range(-0.3, 0.3)
		var yy := rng.randf_range(-0.6, 0.7)
		var pos := cc + Vector3(cos(a) * rx * 0.5 * sqrt(1.0 - yy * yy * 0.5), yy * ry * 0.75, sin(a) * rx * 0.5)
		b.cluster(pos, maxf(rx, ry * (0.55 if tall else 0.9)) * 1.05, cc, maxf(rx, ry), 0.6)
	var am := b.bark.commit()
	am.surface_set_material(0, bark_mat(sp))
	b.leaf.commit(am)
	am.surface_set_material(1, leaf_mat(sp))
	return am


# ------------------------------------------------------------------ teksturalar va materiallar

## Barg teksturasi: tur shakli bo'yicha 40-90 ta barg (2x katta chizib kichraytiriladi: silliq chet).
static func _leaf_tex(sp: String) -> ImageTexture:
	var path := "user://treekit/leaf_%s_v2.png" % sp
	var img: Image
	if FileAccess.file_exists(path):
		img = Image.load_from_file(path)
	if img == null or img.is_empty():
		var S := 384
		img = Image.create(S, S, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(sp) + 11
		var base: Color = P[sp]["leaf"]
		var n: int = {"chinor": 26, "tut": 40, "terak": 45, "akatsiya": 120, "archa": 220, "orik": 46, "qayragoch": 70, "yongoq": 30}[sp]
		var lsz: float = {"chinor": 0.2, "tut": 0.14, "terak": 0.12, "akatsiya": 0.06, "archa": 0.11, "orik": 0.12, "qayragoch": 0.09, "yongoq": 0.18}[sp]
		# ichki qismdan tashqariga: to'plam shakli doira (chetlari siyrak)
		for i in n:
			var a := rng.randf() * TAU
			var rr := sqrt(rng.randf()) * 0.4
			var c := Vector2(0.5, 0.5) + Vector2(cos(a), sin(a)) * rr
			var ang := a + rng.randf_range(-0.8, 0.8) + (PI / 2.0 if sp == "archa" else 0.0)
			var sz: float = lsz * rng.randf_range(0.75, 1.25) * S
			var col := base.lightened(rng.randf_range(-0.12, 0.22) * (1.0 - rr)).darkened(rr * 0.25)
			col.h += rng.randf_range(-0.02, 0.02)
			_draw_leaf(img, sp, c * S, ang, sz, col)
		img.resize(S / 2, S / 2, Image.INTERPOLATE_LANCZOS)
		DirAccess.make_dir_recursive_absolute("user://treekit")
		img.save_png(path)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _draw_leaf(img: Image, sp: String, c: Vector2, ang: float, sz: float, col: Color) -> void:
	var S := img.get_width()
	var ca := cos(ang); var sa := sin(ang)
	var r := int(sz * 0.6) + 2
	for y in range(maxi(0, int(c.y) - r), mini(S, int(c.y) + r)):
		for x in range(maxi(0, int(c.x) - r), mini(S, int(c.x) + r)):
			var d := Vector2(x, y) - c
			var u := (d.x * ca + d.y * sa) / sz      # barg bo'yi bo'ylab -0.5..0.5
			var v := (-d.x * sa + d.y * ca) / sz
			var inside := false
			var shade := 1.0
			match sp:
				"chinor":
					# panjasimon 5 bo'lakli barg
					var rad := Vector2(u, v).length()
					var th := atan2(v, u)
					var lob := 0.32 + 0.16 * cos(th * 5.0)
					inside = rad < lob
					shade = 0.85 + 0.15 * cos(th * 5.0)
				"archa":
					inside = absf(v) < 0.035 and absf(u) < 0.5
					shade = 0.8 + 0.4 * (u + 0.5)
				"akatsiya":
					inside = (u * u) / 0.16 + (v * v) / 0.05 < 1.0
				"terak":
					var w := 0.36 * (1.0 - absf(u + 0.1) * 1.4)
					inside = absf(u) < 0.45 and absf(v) < w
				_:
					# tut, o'rik: uchli oval
					var w2 := 0.26 * sqrt(maxf(0.0, 1.0 - pow(absf(u) * 2.05, 2.2))) * (1.0 - 0.3 * u)
					inside = absf(v) < w2
			if inside:
				var vein := 1.0 - 0.18 * (1.0 - smoothstep(0.0, 0.03, absf(v)))
				var o := Color(col.r * shade * vein, col.g * shade * vein, col.b * shade * vein, 1.0)
				img.set_pixel(x, y, o)

static func _bark_tex(sp: String) -> ImageTexture:
	var nz := FastNoiseLite.new()
	nz.seed = hash(sp)
	var img: Image
	if sp == "chinor":
		# chinor: dog'li po'stloq (krem, kulrang-yashil, jigarrang bo'laklar)
		nz.noise_type = FastNoiseLite.TYPE_CELLULAR
		nz.frequency = 0.035
		nz.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
		img = nz.get_image(256, 256, false, false, false)
		img.convert(Image.FORMAT_RGBA8)
		var pal := [Color(0.72, 0.68, 0.55), Color(0.55, 0.55, 0.44), Color(0.47, 0.42, 0.33), Color(0.66, 0.64, 0.58)]
		for y in 256:
			for x in 256:
				var v := img.get_pixel(x, y).r
				img.set_pixel(x, y, pal[int(v * 3.99)])
	else:
		# boshqalar: tik yoriqli to'q po'stloq
		nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		nz.frequency = 0.05
		nz.fractal_octaves = 3
		img = Image.create(128, 256, false, Image.FORMAT_RGBA8)
		var pale := sp == "terak" or sp == "yongoq"
		var dark := Color(0.26, 0.2, 0.16) if not pale else Color(0.45, 0.43, 0.38)
		var lite := Color(0.42, 0.34, 0.27) if not pale else Color(0.66, 0.64, 0.58)
		for y in 256:
			for x in 128:
				var v := nz.get_noise_2d(x * 3.0, y * 0.35) * 0.5 + 0.5
				img.set_pixel(x, y, dark.lerp(lite, smoothstep(0.3, 0.7, v)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func bark_mat(sp: String) -> ShaderMaterial:
	if _bark_mats.has(sp):
		return _bark_mats[sp]
	var m := ShaderMaterial.new()
	m.shader = _bark_shader()
	m.set_shader_parameter("tex", _bark_tex(sp))
	_bark_mats[sp] = m
	return m

static func leaf_mat(sp: String) -> ShaderMaterial:
	if _leaf_mats.has(sp):
		return _leaf_mats[sp]
	var m := ShaderMaterial.new()
	m.shader = _leaf_shader()
	m.set_shader_parameter("tex", _leaf_tex(sp))
	m.set_shader_parameter("sway", 0.5 if sp == "archa" else (1.3 if sp == "terak" else 1.0))
	m.set_shader_parameter("deciduous", 0.0 if sp == "archa" else 1.0)
	# bahorda gullaydi: o'rik oq-pushti (barg chiqmasdan), akatsiya oq shingil (barg orasida)
	m.set_shader_parameter("blossom", {"orik": 1.0, "akatsiya": 0.45}.get(sp, 0.0))
	m.set_shader_parameter("petal", Color(1.0, 0.8, 0.84) if sp == "orik" else Color(0.97, 0.95, 0.85))
	_leaf_mats[sp] = m
	return m

static var _bsh: Shader
static var _lsh: Shader

static func _bark_shader() -> Shader:
	if _bsh:
		return _bsh
	_bsh = Shader.new()
	_bsh.code = """
shader_type spatial;
// INSTANCE_CUSTOM.x > 0.5: tananing pastki qismi ohak bilan oqlangan (Toshkent ko'chalari). Har daraxt boshqacha (30):
// balandligi 0.85-1.55 m, chekkasi notekis, oqaroq yangi yoki eskirib po'stloq ko'rinadigan, ba'zisi mis kuporosli
// ko'kish ohak, yuqori chekkadan oqib tushgan izlar, pastida loy sachrashi.
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
varying float ly;
varying float wash;
varying vec3 th;   // daraxt hashlari: x balandlik, y eskilik, z ko'kish
float _h1(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float _vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(_h1(i), _h1(i + vec2(1, 0)), f.x), mix(_h1(i + vec2(0, 1)), _h1(i + vec2(1, 1)), f.x), f.y);
}
void vertex() {
	ly = VERTEX.y;
	wash = INSTANCE_CUSTOM.x;
	vec2 o = floor(MODEL_MATRIX[3].xz * 2.0);
	th = vec3(_h1(o), _h1(o + 17.0), _h1(o + 41.0));
}
void fragment() {
	vec3 c = texture(tex, UV * vec2(1.0, 0.5)).rgb;
	float top = 0.85 + 0.7 * th.x;
	float edge = top + 0.05 * sin(UV.x * 18.0 + th.y * 6.0) + 0.06 * (_vn(vec2(UV.x * 9.0, th.x * 7.0)) - 0.5);
	// oqib tushgan izlar: chekkadan pastga 5-20 sm ingichka chiziqlar
	float drip = step(0.82, _vn(vec2(UV.x * 40.0, 3.0))) * (1.0 - smoothstep(0.0, 0.05 + 0.15 * _vn(vec2(UV.x * 40.0, 9.0)), ly - edge));
	float w = step(0.5, wash) * max(1.0 - smoothstep(edge - 0.03, edge + 0.02, ly), drip * step(edge - 0.02, ly));
	// eskilik: ohak ko'chgan joylardan po'stloq ko'rinadi
	float age = th.y;
	float peel = smoothstep(0.55, 0.75, _vn(vec2(UV.x * 7.0, ly * 6.0) + th.z * 9.0) + age * 0.35 - 0.2);
	w *= 1.0 - peel * smoothstep(0.6, 0.95, age);
	vec3 lime = mix(vec3(0.88, 0.88, 0.84), vec3(0.8, 0.86, 0.86), step(0.8, th.z));
	lime *= mix(1.0, 0.82, age) * (0.9 + 0.1 * c.r);
	lime = mix(lime, lime * vec3(0.95, 0.92, 0.86), age * _vn(vec2(UV.x * 5.0, ly * 3.0)));
	// pastki 25 sm loy sachrashi
	float mud = (1.0 - smoothstep(0.05, 0.28, ly)) * (0.4 + 0.6 * _vn(vec2(UV.x * 22.0, ly * 30.0)));
	lime = mix(lime, vec3(0.5, 0.43, 0.34), mud * 0.7);
	ALBEDO = mix(c, lime, w);
	ROUGHNESS = mix(0.92, 0.8, w);
	SPECULAR = 0.2;
}
"""
	return _bsh

static func _leaf_shader() -> Shader:
	if _lsh:
		return _lsh
	_lsh = Shader.new()
	_lsh.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
// COLOR.r = AO (toj ichi to'q), COLOR.g = tasodifiy, COLOR.a = shamol og'irligi.
// INSTANCE_CUSTOM.yz = daraxt rangi (siljish, yorqinlik).
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float sway = 1.0;
uniform float wind = 1.0;
uniform float deciduous = 1.0;
uniform float blossom = 0.0;
uniform vec3 petal : source_color = vec3(1.0, 0.8, 0.84);
varying float ao;
varying vec3 tint;
varying float fr;
varying float lr;
void vertex() {
	ao = COLOR.r;
	// INSTANCE_CUSTOM: x = oqlangan tana, y = rang siljishi (-1 sariqroq .. 1 ko'kroq), z = yorqinlik, w = 1 (berilgan)
	float yb = INSTANCE_CUSTOM.w > 0.5 ? INSTANCE_CUSTOM.y : 0.0;
	float br = INSTANCE_CUSTOM.w > 0.5 ? INSTANCE_CUSTOM.z : 1.0;
	tint = br * vec3(1.0 + 0.10 * -yb, 1.0, 1.0 + 0.14 * yb);
	vec3 o = MODEL_MATRIX[3].xyz;
	fr = _sh(floor(o.xz * 0.7));     // daraxtning kuzgi rangi (sariq .. to'q sariq)
	lr = COLOR.g;
	float ph = o.x * 0.13 + o.z * 0.17;
	float w = COLOR.a * sway * wind;
	// butun tojning sekin tebranishi + barglarning tez titrashi
	VERTEX.x += sin(TIME * 1.1 + ph + VERTEX.y * 0.25) * 0.12 * w;
	VERTEX.z += cos(TIME * 0.9 + ph * 1.3 + VERTEX.x * 0.2) * 0.09 * w;
	VERTEX += NORMAL * sin(TIME * 5.0 + COLOR.g * 40.0 + ph) * 0.025 * w;
}
void fragment() {
	vec4 t = texture(tex, UV);
	// kuzda bargning bir qismi to'kiladi, qishda deyarli hammasi (archa o'zgarmaydi)
	float au = _sw(2.0) * deciduous, wi = _sw(3.0) * deciduous;
	// gullagan daraxt: har daraxt o'z bosqichida (to'la gul .. to'kilayotgan)
	float bt = _sw(0.0) * blossom * smoothstep(0.1, 0.45, fract(fr * 7.13 + 0.2));
	if (lr < 0.18 * au + 0.88 * wi + 0.3 * bt) { discard; }
	vec3 c = t.rgb * tint * (0.72 + 0.43 * ao);
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	vec3 fall = mix(vec3(1.45, 1.12, 0.32), vec3(1.5, 0.78, 0.24), fr) * l * 1.3;
	c = mix(c, fall, au * smoothstep(0.0, 0.6, fract(lr * 7.3) + fr * 0.4) * (0.5 + 0.5 * fract(fr * 13.7)));   // ba'zi daraxt hali yashilroq
	c = mix(c, vec3(0.45, 0.36, 0.22) * l * 2.2, wi);
	c = mix(c, c * vec3(1.05, 1.08, 0.9), _sw(0.0) * deciduous);
	// gul: bargning bir qismi gul shingili (karta ichida mayda dog'lar), oqdan pushtiga daraxtga qarab
	float pc = step(fract(lr * 11.3), 0.9 * bt) * step(0.35, fract(sin(dot(floor(UV * 18.0), vec2(12.9898, 78.233))) * 43758.55) + 0.25 * bt);
	vec3 pcol = mix(vec3(0.97, 0.95, 0.93), petal, fract(fr * 3.7)) * (0.78 + 0.22 * ao) * (0.9 + 0.1 * lr);
	c = mix(c, pcol, pc);
	// yoz: Toshkent chinor/qayrag'och tojlari to'q, changli yashil (suratlarda och "laym" emas)
	float sl = dot(c, vec3(0.3, 0.59, 0.11));
	c = mix(c, mix(vec3(sl), c, 0.82) * vec3(0.8, 0.82, 0.8), _sw(1.0) * deciduous);
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	c = mix(c, SNOW_COL, snow_amt(wn.y, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz) * 0.6);
	ALBEDO = c;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.35;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(tex, 0));
	// ikki tomon ham bir xil sharsimon normal (toj hajmli yoritiladi)
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ROUGHNESS = 0.78;
	SPECULAR = 0.12;
	AO = ao;
	AO_LIGHT_AFFECT = 0.45;
	BACKLIGHT = mix(mix(vec3(0.2, 0.26, 0.07), vec3(0.45, 0.32, 0.08), au), vec3(0.35, 0.3, 0.3), pc) * (0.4 + 0.6 * ao);
}
"""
	_lsh.code = SeasonGLSL.inject(_lsh.code)
	return _lsh
