extends SceneTree
## Mixamo personajini (T-poza, skin bilan FBX) o'yin skeletiga (Quaternius nomlari) o'tkazadi:
## yangi skelet suyak aylanishlari Quaternius bilan bir xil, bo'g'im joylari esa personajniki.
## Shunda UAL1 va mixamo_lib animatsiyalari to'g'ridan-to'g'ri ishlaydi.
## Natija: <out_dir>/<nom>.scn (Node3D/Armature/Skeleton3D/MeshInstance3D..), teksturalar ichida (WebP, 1K).
## Ishga tushirish (scratch loyihada): godot --headless --path . -s convert_mixamo_char.gd -- <out_dir> a.fbx b.fbx ...
## Xom FBX repoga qo'shilmaydi (Mixamo litsenziyasi).

const TARGET := "res://assets/people/Regular_Male_FullBody.gltf"
const TEX_MAX := 512
const NRM_MAX := 256

func _map() -> Dictionary:
	var m := {"Hips": "pelvis", "Spine": "spine_01", "Spine1": "spine_02", "Spine2": "spine_03", "Neck": "neck_01", "Head": "Head"}
	for s in [["Left", "l"], ["Right", "r"]]:
		var a: String = s[0]
		var b: String = s[1]
		m[a + "Shoulder"] = "clavicle_" + b
		m[a + "Arm"] = "upperarm_" + b
		m[a + "ForeArm"] = "lowerarm_" + b
		m[a + "Hand"] = "hand_" + b
		for f in [["Index", "index"], ["Middle", "middle"], ["Ring", "ring"], ["Pinky", "pinky"], ["Thumb", "thumb"]]:
			for k in 3:
				m[a + "Hand" + f[0] + str(k + 1)] = "%s_0%d_%s" % [f[1], k + 1, b]
			m[a + "Hand" + f[0] + "4"] = "%s_04_leaf_%s" % [f[1], b]
		m[a + "UpLeg"] = "thigh_" + b
		m[a + "Leg"] = "calf_" + b
		m[a + "Foot"] = "foot_" + b
		m[a + "ToeBase"] = "ball_" + b
		m[a + "Toe_End"] = "ball_leaf_" + b
	return m

static func _strip(n: String) -> String:
	var i := n.find("_")
	if n.begins_with("mixamorig") and i > 0:
		return n.substr(i + 1)
	if n.begins_with("mixamorig:"):
		return n.substr(10)
	return n

func _globals(sk: Skeleton3D) -> Array:
	var g := []
	g.resize(sk.get_bone_count())
	for i in sk.get_bone_count():
		var p := sk.get_bone_parent(i)
		g[i] = sk.get_bone_rest(i) if p < 0 else (g[p] as Transform3D) * sk.get_bone_rest(i)
	return g

func _tex(t: Texture2D, mx: int, normal: bool) -> Texture2D:
	if t == null:
		return null
	var img := t.get_image()
	if img == null:
		return null
	if img.is_compressed():
		img.decompress()
	var s := img.get_size()
	if maxi(s.x, s.y) > mx:
		var k := float(mx) / maxi(s.x, s.y)
		img.resize(maxi(4, int(s.x * k)), maxi(4, int(s.y * k)), Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	var p := PortableCompressedTexture2D.new()
	p.keep_compressed_buffer = true   # saqlash uchun siqilgan ma'lumot xotirada qolsin
	# S3TC (BC): videokartada siqilgan holda turadi, 4-8 marta kam xotira (LOSSY esa to'liq RGBA ochilardi)
	p.create_from_image(img, PortableCompressedTexture2D.COMPRESSION_MODE_S3TC, normal)
	return p

func _material(src: Material) -> Material:
	if not (src is BaseMaterial3D):
		return src
	var m: BaseMaterial3D = src.duplicate()
	m.albedo_texture = _tex(m.albedo_texture, TEX_MAX, false)
	if m.albedo_texture:
		m.albedo_color = Color(1, 1, 1, 1)   # FBX dan 0.9 kulrang va 0.8 shaffoflik keladi
	m.normal_texture = _tex(m.normal_texture, NRM_MAX, true)
	m.roughness_texture = _tex(m.roughness_texture, NRM_MAX, false)
	m.metallic_texture = null
	m.metallic = 0.0
	m.metallic_specular = 0.35
	m.emission_texture = null
	m.emission_enabled = false
	m.ao_texture = null
	m.ao_enabled = false
	if m.roughness_texture == null:
		m.roughness = 0.75
	if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		# soch/kiprik: alpha scissor (tartib muammosisiz, soyali)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.4
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var troot: Node = (load(TARGET) as PackedScene).instantiate()
	var tsk: Skeleton3D = troot.find_children("*", "Skeleton3D", true, false)[0]
	var tg := _globals(tsk)
	var map := _map()
	var q_hip: float = (tg[tsk.find_bone("pelvis")] as Transform3D).origin.y
	for ai in range(1, args.size()):
		var path: String = args[ai]
		var doc := FBXDocument.new()
		var st := FBXState.new()
		if doc.append_from_file(path, st) != OK:
			print("FAIL ", path)
			continue
		var sroot: Node = doc.generate_scene(st)
		var ssk: Skeleton3D = sroot.find_children("*", "Skeleton3D", true, false)[0]
		var sg := _globals(ssk)
		# personaj suyagi -> Q suyagi (xaritada yo'q bo'lsa eng yaqin ota-suyak)
		var s2q := {}
		var qpos := {}   # Q indeks -> personaj bo'g'im joyi
		var s_hips := -1
		for i in ssk.get_bone_count():
			var nm := _strip(ssk.get_bone_name(i))
			if nm == "Hips":
				s_hips = i
			if map.has(nm):
				var qi := tsk.find_bone(map[nm])
				if qi >= 0:
					s2q[i] = qi
					qpos[qi] = (sg[i] as Transform3D).origin
		for i in ssk.get_bone_count():
			if not s2q.has(i):
				var p := ssk.get_bone_parent(i)
				while p >= 0 and not s2q.has(p):
					p = ssk.get_bone_parent(p)
				s2q[i] = s2q[p] if p >= 0 else tsk.find_bone("pelvis")
		var c_hip: float = (sg[s_hips] as Transform3D).origin.y
		var f := q_hip / c_hip       # bo'y Q ga normallashtiriladi, o'yinda 1/f bilan qaytariladi
		# yangi skelet
		var nsk := Skeleton3D.new()
		nsk.name = "Skeleton3D"
		var ng := []
		ng.resize(tsk.get_bone_count())
		for qi in tsk.get_bone_count():
			nsk.add_bone(tsk.get_bone_name(qi))
			var par := tsk.get_bone_parent(qi)
			nsk.set_bone_parent(qi, par)
			var b: Basis = (tg[qi] as Transform3D).basis.orthonormalized()
			var pos: Vector3
			if qpos.has(qi):
				pos = (qpos[qi] as Vector3) * f
			elif par >= 0:
				pos = (ng[par] as Transform3D).origin + ((tg[qi] as Transform3D).origin - (tg[par] as Transform3D).origin)
			else:
				pos = (tg[qi] as Transform3D).origin
			ng[qi] = Transform3D(b, pos)
			var loc: Transform3D = ng[qi] if par < 0 else (ng[par] as Transform3D).affine_inverse() * (ng[qi] as Transform3D)
			nsk.set_bone_rest(qi, loc)
			nsk.set_bone_pose(qi, loc)
		var skin := Skin.new()
		for qi in tsk.get_bone_count():
			skin.add_named_bind(tsk.get_bone_name(qi), (ng[qi] as Transform3D).affine_inverse())
		var name := path.get_file().get_basename().trim_prefix("char_").trim_prefix("mixamo_")
		var root := Node3D.new()
		root.name = name
		var arm := Node3D.new()
		arm.name = "Armature"
		root.add_child(arm)
		arm.add_child(nsk)
		nsk.owner = root
		arm.owner = root
		var tris := 0
		for mi in sroot.find_children("*", "MeshInstance3D", true, false):
			var smi: MeshInstance3D = mi
			var sskin: Skin = smi.skin
			if sskin == null or smi.mesh == null:
				continue
			# bind indeks -> personaj suyagi
			var bind_bone := []
			for b in sskin.get_bind_count():
				var bi := sskin.get_bind_bone(b)
				if bi < 0:
					bi = ssk.find_bone(sskin.get_bind_name(b))
				bind_bone.append(bi)
			var im := ImporterMesh.new()
			for s in smi.mesh.get_surface_count():
				var arr: Array = smi.mesh.surface_get_arrays(s)
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
				var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
				var wts: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
				var n := verts.size()
				if n == 0 or bones.size() == 0:
					continue
				var per := bones.size() / n
				var nb := PackedInt32Array()
				nb.resize(bones.size())
				for v in n:
					var xf := Transform3D()
					xf.basis = Basis()
					var acc := Vector3.ZERO
					var accn := Vector3.ZERO
					var wsum := 0.0
					for k in per:
						var w := wts[v * per + k]
						var bidx := bones[v * per + k]
						var sb: int = bind_bone[bidx] if bidx < bind_bone.size() else s_hips
						if sb < 0:
							sb = s_hips
						nb[v * per + k] = s2q[sb]
						if w <= 0.0:
							continue
						var m: Transform3D = (sg[sb] as Transform3D) * sskin.get_bind_pose(bidx)
						acc += (m * verts[v]) * w
						if norms.size() == n:
							accn += (m.basis * norms[v]) * w
						wsum += w
					if wsum > 0.0:
						verts[v] = acc / wsum * f
						if norms.size() == n:
							norms[v] = accn.normalized()
					else:
						verts[v] = verts[v] * f
				arr[Mesh.ARRAY_VERTEX] = verts
				if norms.size() == n:
					arr[Mesh.ARRAY_NORMAL] = norms
				arr[Mesh.ARRAY_BONES] = nb
				arr[Mesh.ARRAY_TANGENT] = null   # qayta hisoblanmaydi; normal xarita tangentsiz ham yaxshi ko'rinadi
				var fmt: int = smi.mesh.surface_get_format(s) & ~Mesh.ARRAY_FORMAT_TANGENT
				var mat: Material = smi.get_active_material(s)
				im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, _material(mat), "s%d" % s, fmt)
				tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if arr[Mesh.ARRAY_INDEX] != null else n / 3
			if im.get_surface_count() == 0:
				continue
			im.generate_lods(25.0, 60.0, [])
			var nmi := MeshInstance3D.new()
			nmi.name = String(smi.name)
			nmi.mesh = im.get_mesh()
			nmi.skin = skin
			nmi.skeleton = NodePath("..")
			nsk.add_child(nmi)
			nmi.owner = root
		root.set_meta("char_scale", 1.0 / f)
		var ps := PackedScene.new()
		ps.pack(root)
		var out := out_dir + "/" + name + ".scn"
		ResourceSaver.save(ps, out, ResourceSaver.FLAG_COMPRESS)
		print("CHAR %s height=%.2f scale=%.3f tris=%d -> %s" % [name, (sg[s_hips] as Transform3D).origin.y, 1.0 / f, tris, out])
		root.free()
		sroot.free()
	troot.free()
	quit()
