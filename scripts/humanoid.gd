extends RefCounted
const Uniforms = preload("res://scripts/uniforms.gd")
const SpikeLog = preload("res://scripts/spike_log.gd")
const BodyShape = preload("res://scripts/body_shape.gd")
const Hero = preload("res://scripts/hero.gd")
## Odam modeli (piyodalar va o'yinchi uchun). Meshlar umumiy, shuning uchun yengil.

const CarFactory = preload("res://scripts/car_factory.gd")

static var _meshes := {}

static func _cap(r: float, h: float) -> CapsuleMesh:
	var k := "cap%f%f" % [r, h]
	if _meshes.has(k):
		return _meshes[k]
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 10
	c.rings = 4
	_meshes[k] = c
	return c

static func _part(parent: Node3D, mesh: Mesh, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

static func _limb(parent: Node3D, pivot: Vector3, r: float, h: float, m: Material) -> Node3D:
	var p := Node3D.new()
	p.position = pivot
	_part(p, _cap(r, h), Vector3(0, -h / 2.0, 0), m)
	parent.add_child(p)
	return p

## Haqiqiy odam modeli (Quaternius Universal Base Characters + Universal Animation Library, CC0).
## Kiyim suyaklar bo'yicha bo'yaladi: ko'ylak, shim, poyabzal, teri. Bo'yi ~1.8 m.
## Eski API saqlangan: build(shirt, pants, skin, hair) va animate(model, phase, amp).
const MALE := "res://assets/people/Regular_Male_FullBody.gltf"
const FEMALE := "res://assets/people/Regular_Female_FullBody.gltf"
const ANIMS := "res://assets/people/UAL1_Standard.glb"
const MIXAMO := "res://assets/people/mixamo_lib.res"
const Workwear = preload("res://scripts/workwear.gd")
const StanceFix = preload("res://scripts/stance_fix.gd")
const Headwear = preload("res://scripts/headwear.gd")
## Tizzasi to'g'rilanadigan turish kliplari (yurish/o'tirish emas)
## Yurish: faqat barmoqlar bo'shatiladi (musht qilib yurmaydi)
## O'zimizning yurish asosidagi kliplar (M_BagWalk ustida): bo'y o'lchamiga qarab tezligi moslanadi (MR 1219).
const OWN_WALKS := ["O_NonQuchoq", "O_Patnis", "O_AravaItar", "O_Hassa", "O_ChelakKot"]
const HAND_CLIPS := ["Walk", "Walk_Formal", "M_HappyWalk", "M_SadWalk", "M_FemWalk", "M_OldWalk"]
const STANCE_CLIPS := ["Idle", "Idle_Talking", "M_Idle", "M_IdleShift", "M_Bored", "M_Phone", "M_LookAround", "M_Text", "M_OldIdle"]
const OWN := "res://assets/people/own_lib.res"   # o'zimiz yasagan kliplar (tools/anim/author_clips.gd), O_ bilan
static var _scenes := {}
static var _lib: AnimationLibrary
static var _body_mesh := {}        # jins -> bo'yalgan ArrayMesh
static var _shader: Shader
static var _hair_mesh: Mesh
static var _rng := RandomNumberGenerator.new()

static func _anim_lib() -> AnimationLibrary:
	if _lib == null:
		var tmp: Node = (load(ANIMS) as PackedScene).instantiate()
		var ap: AnimationPlayer = tmp.find_child("AnimationPlayer", true, false)
		_lib = (ap.get_animation_library(&"") as AnimationLibrary).duplicate(true)
		# Mixamo'dan ko'chirilgan animatsiyalar (tools/anim/bake_mixamo.gd): M_ bilan boshlanadi
		if ResourceLoader.exists(MIXAMO):
			var mx: AnimationLibrary = load(MIXAMO)
			for an in mx.get_animation_list():
				_lib.add_animation(an, mx.get_animation(an))
		if ResourceLoader.exists(OWN):
			var ow: AnimationLibrary = load(OWN)
			for an in ow.get_animation_list():
				_lib.add_animation(an, ow.get_animation(an))
		# turgan kliplarda tizzani to'g'rilash (cho'kib turmasin), bir marta
		var tsk: Skeleton3D = tmp.find_child("Skeleton3D", true, false)
		if tsk != null:
			for n in STANCE_CLIPS:
				if _lib.has_animation(n):
					var fixed: Animation = StanceFix.apply(_lib.get_animation(n), tsk, "Armature/Skeleton3D")
					_lib.remove_animation(n)
					_lib.add_animation(n, fixed)
			for n in HAND_CLIPS:
				if _lib.has_animation(n):
					var rel: Animation = StanceFix.relax_hands(_lib.get_animation(n), tsk)
					_lib.remove_animation(n)
					_lib.add_animation(n, rel)
		tmp.free()
		for n in ["Idle", "Walk", "Walk_Formal", "Jog_Fwd", "Sprint", "Driving", "Sitting_Idle", "Idle_Talking", "Crouch_Idle", "Crouch_Fwd", "Push", "Swim_Idle", "Swim_Fwd", "Dance", "Jump"]:
			if _lib.has_animation(n):
				_lib.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	return _lib

## Kiyim zonasi suyak nomidan: 0 teri, 1 ko'ylak, 2 shim, 3 poyabzal, 4 bilak (yeng uzun bo'lsa ko'ylak)
static func _zone(bone: String) -> int:
	if bone.begins_with("spine") or bone.begins_with("clavicle") or bone.begins_with("upperarm"):
		return 1
	if bone.begins_with("lowerarm"):
		return 4
	if bone == "pelvis" or bone.begins_with("thigh") or bone.begins_with("calf"):
		return 2
	if bone.begins_with("foot") or bone.begins_with("ball"):
		return 3
	return 0

static func _paint(mi: MeshInstance3D, sk: Skeleton3D) -> ArrayMesh:
	var src: Mesh = mi.mesh
	var arr: Array = src.surface_get_arrays(0)
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n := verts.size()
	var per := bones.size() / n
	var bind_names := []
	var skin: Skin = mi.skin
	for b in skin.get_bind_count():
		var nm := String(skin.get_bind_name(b))
		if nm == "":
			nm = sk.get_bone_name(skin.get_bind_bone(b))
		bind_names.append(nm)
	# bel chizig'i: pelvis va spine_01 orasida
	var belt := 0.0
	var pv := sk.find_bone("spine_01")
	if pv >= 0:
		belt = (sk.get_bone_global_rest(pv).origin.y + sk.get_bone_global_rest(sk.find_bone("pelvis")).origin.y) * 0.5
	var hb := sk.find_bone("Head")
	var hp: Vector3 = sk.get_bone_global_rest(hb).origin if hb >= 0 else Vector3(0, 1.6, 0)
	var cols := PackedColorArray()
	cols.resize(n)
	var uv2 := PackedVector2Array()
	uv2.resize(n)
	for v in n:
		var best := 0
		var bw := -1.0
		for k in per:
			var w := weights[v * per + k]
			if w > bw:
				bw = w
				best = bones[v * per + k]
		var nm: String = bind_names[best] if best < bind_names.size() else ""
		var z := _zone(nm)
		if z == 2 and nm == "pelvis" and belt > 0.0 and verts[v].y > belt:
			z = 1
		if nm == "Head" or nm == "neck_01":
			var rel: float = verts[v].y - hp.y
			var dz: float = verts[v].z - hp.z
			# soch chizig'i: oldinda baland, orqada past (ensa)
			var line := lerpf(0.035, 0.155, clampf((dz + 0.02) / 0.11, 0.0, 1.0))
			if rel > line:
				z = 5
			elif dz > 0.035 and rel > -0.03 and rel < 0.06:
				z = 6
		# zonalar alohida kanallarda: chegaralar silliq chiziq bo'lib chiqadi
		cols[v] = Color(1.0 if z == 1 else 0.0, 1.0 if z == 2 else 0.0, 1.0 if z == 3 else 0.0, 1.0 if z == 4 else 0.0)
		uv2[v] = Vector2(1.0 if z == 5 else 0.0, 1.0 if z == 6 else 0.0)
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	# uzoqdagi odamlar uchun soddalashtirilgan variantlar (LOD): 14 ming uchburchakdan ~1-2 minggacha
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, src.surface_get_material(0), "body", (src.surface_get_format(0) & ~Mesh.ARRAY_FORMAT_VERTEX) | Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_TEX_UV2)
	im.generate_lods(25.0, 60.0, [])
	var out: ArrayMesh = im.get_mesh()
	print_verbose("Humanoid LODs: ", im.get_surface_lod_count(0))
	return out

static func _body_shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = """
shader_type spatial;
render_mode cull_back;
uniform sampler2D skin_tex : source_color, filter_linear_mipmap;
uniform sampler2D skin_nrm : hint_normal, filter_linear_mipmap;
uniform vec3 skin_tint = vec3(1.0);
uniform vec3 shirt : source_color = vec3(0.2, 0.3, 0.5);
uniform vec3 pants : source_color = vec3(0.1, 0.1, 0.12);
uniform vec3 shoes : source_color = vec3(0.08, 0.07, 0.07);
uniform float long_sleeve = 1.0;
uniform float pattern = 0.0;      // 0 oddiy, 1 ikat chiziqlar (chopon), 2 katak
uniform vec3 hair_col : source_color = vec3(0.06, 0.045, 0.04);
uniform float beard = 0.15;
uniform float girth = 0.0;
uniform float cut_y = -1000.0;    // mashinada: bu balandlikdan (dunyo) pastki qism chizilmaydi (oyoqlar poldan chiqmasin)
varying float wy;        // 0 ozg'in ... 1 to'la (ko'ylak va shim qismi kengayadi)
varying vec4 zc;
varying vec2 zh;
varying vec3 lpos;
void vertex() {
	zc = COLOR;
	zh = UV2;
	lpos = VERTEX;
	float body = clamp(COLOR.r + COLOR.g * 0.8, 0.0, 1.0);
	VERTEX += NORMAL * girth * 0.045 * body;
	wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}
float fabric(vec2 uv) {
	return 0.97 + 0.03 * sin(uv.x * 1400.0) * sin(uv.y * 1400.0);
}
void fragment() {
	if (wy < cut_y) { discard; }
	float w[7] = float[7](1.0 - zc.r - zc.g - zc.b - zc.a - zh.x - zh.y, zc.r, zc.g, zc.b, zc.a, zh.x, zh.y);
	int z = 0;
	for (int i = 1; i < 7; i++) { if (w[i] > w[z]) { z = i; } }
	vec3 sk = texture(skin_tex, UV).rgb * skin_tint;
	vec3 c = sk;
	float rough = 0.55;
	bool cloth = false;
	if (z == 1 || (z == 4 && long_sleeve > 0.5)) {
		c = shirt;
		if (pattern > 0.5 && pattern < 1.5) {
			float s = sin(lpos.y * 70.0 + sin(lpos.x * 30.0) * 1.5);
			c = mix(shirt, shirt.bgr * 1.2 + vec3(0.15, 0.05, 0.0), smoothstep(0.55, 0.9, s));
		} else if (pattern > 1.5) {
			float g = step(0.5, fract(lpos.y * 18.0)) + step(0.5, fract(lpos.x * 18.0));
			c = shirt * (0.8 + 0.2 * mod(g, 2.0));
		}
		cloth = true;
	} else if (z == 2) {
		c = pants;
		cloth = true;
	} else if (z == 3) {
		c = shoes;
		rough = 0.35;
		cloth = true;
	}
	if (z == 5) {
		float n = 0.85 + 0.15 * sin(UV.x * 2400.0 + sin(UV.y * 900.0) * 2.0);
		c = hair_col * n;
		rough = 0.75;
	} else if (z == 6) {
		c = mix(sk, hair_col * 1.1, beard);
	}
	if (cloth) {
		c *= fabric(UV);
		rough = z == 3 ? 0.35 : 0.85;
		// teri teksturasidagi soyalarni kiyimga ham beramiz (burmalar)
		float lum = dot(texture(skin_tex, UV).rgb, vec3(0.33));
		c *= 0.75 + 0.5 * clamp(lum * 1.6, 0.0, 1.0);
	} else if (z != 5) {
		NORMAL_MAP = texture(skin_nrm, UV).rgb;
		SSS_STRENGTH = 0.25;
	}
	ALBEDO = c;
	ROUGHNESS = rough;
}
"""
	return _shader

static func _hair() -> Mesh:
	if _hair_mesh == null:
		var sm := SphereMesh.new()
		sm.radius = 0.098
		sm.height = 0.11
		sm.is_hemisphere = true
		sm.radial_segments = 16
		sm.rings = 6
		_hair_mesh = sm
	return _hair_mesh

## shirt/pants: kiyim ranglari. opts: female, long_sleeve, pattern, shoes, hair_len, skin_k
static func build(shirt: Color, pants: Color, skin := Color(0.82, 0.62, 0.48), hair := Color(0.08, 0.06, 0.05), opts := {}) -> Node3D:
	var female: bool = opts.get("female", false)
	if opts.has("char"):
		return _build_char(opts)
	var path := FEMALE if female else MALE
	if not _scenes.has(path):
		_scenes[path] = load(path)
	var root := Node3D.new()
	root.name = "Person"
	var inst: Node3D = (_scenes[path] as PackedScene).instantiate()
	# tugunlarni root ostiga ko'chiramiz: Armature/Skeleton3D yo'li animatsiyalarga mos
	var arm: Node3D = inst.get_node("Armature")
	inst.remove_child(arm)
	inst.free()
	root.add_child(arm)
	var sk: Skeleton3D = arm.get_node("Skeleton3D")
	var key := "f" if female else "m"
	for c in sk.get_children():
		if c is MeshInstance3D:
			var mi: MeshInstance3D = c
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			if String(mi.name) == "Eyebrows":
				var em := StandardMaterial3D.new()
				em.albedo_color = hair.darkened(0.2)
				em.roughness = 1.0
				if female:    # ayol qoshi meshida kipriklar ham bor: tekstura shaffofligi kerak
					em.albedo_texture = load("res://assets/people/T_Hair_2_BaseColor.png")
					em.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					em.cull_mode = BaseMaterial3D.CULL_DISABLED
				mi.material_override = em
			elif String(mi.name).contains("Regular"):
				if not _body_mesh.has(key):
					_body_mesh[key] = _paint(mi, sk)
				mi.mesh = _body_mesh[key]
				var src: BaseMaterial3D = mi.mesh.surface_get_material(0) as BaseMaterial3D
				var m := ShaderMaterial.new()
				m.shader = _body_shader()
				if src:
					m.set_shader_parameter("skin_tex", src.albedo_texture)
					m.set_shader_parameter("skin_nrm", src.normal_texture)
				# teri rangi: tekstura asosida, biroz quyuqroq yoki ochroq
				var base := Color(0.82, 0.62, 0.48)
				m.set_shader_parameter("skin_tint", Vector3(skin.r / base.r, skin.g / base.g, skin.b / base.b))
				m.set_shader_parameter("shirt", shirt)
				m.set_shader_parameter("pants", pants)
				m.set_shader_parameter("shoes", opts.get("shoes", Color(0.07, 0.06, 0.06)))
				m.set_shader_parameter("long_sleeve", 1.0 if opts.get("long_sleeve", true) else 0.0)
				m.set_shader_parameter("pattern", float(opts.get("pattern", 0)))
				mi.material_override = m
				root.set_meta("body_mat", m)
	# soch
	var head := BoneAttachment3D.new()
	head.bone_name = "Head"
	sk.add_child(head)
	root.set_meta("head", head)
	var hl: float = opts.get("hair_len", 1.0)
	var bm: ShaderMaterial = root.get_meta("body_mat", null)
	if bm:
		bm.set_shader_parameter("hair_col", hair if hl > 0.01 else skin.darkened(0.15))
		bm.set_shader_parameter("beard", float(opts.get("beard", 0.12 if not female else 0.0)))
	if female and hl > 0.01 and opts.get("hat", "") != "romol" and not opts.has("hero"):   # sochni ro'mol yopadi
		var hm := StandardMaterial3D.new()
		hm.albedo_color = hair
		hm.roughness = 0.8
		var cap := MeshInstance3D.new()
		cap.mesh = _hair()
		cap.material_override = hm
		cap.position = Vector3(0, 0.09, -0.02)
		cap.scale = Vector3(1.06, 1.05, 1.18)
		head.add_child(cap)
		var tail := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.06
		cm.height = 0.34
		tail.mesh = cm
		tail.material_override = hm
		tail.position = Vector3(0, -0.02, -0.09)
		tail.rotation.x = 0.3
		head.add_child(tail)
	if bm:
		bm.set_shader_parameter("girth", float(opts.get("girth", 0.0)))
	# bo'y va gavda: har odam boshqacha (1.0 = 1.8 m)
	var hs: float = opts.get("height", 1.0)
	var ws: float = hs * (1.0 + float(opts.get("girth", 0.0)) * 0.1)
	arm.scale = Vector3(ws, hs, ws)
	if opts.has("hero"):
		Hero.dress(root, sk, opts["hero"])     # o'yinchi: Ko'zgu sozlamasi (yuz, soch, kiyim)
	_accessories(root, head, opts, hair, female)
	if opts.has("uniform"):
		Uniforms.dress(root, String(opts["uniform"]))
	if opts.has("body"):
		BodyShape.apply(root, sk, opts["body"])
	root.set_meta("walk", opts.get("walk", "Walk"))
	root.set_meta("idle", opts.get("idle", "Idle"))
	root.set_meta("walk_k", float(opts.get("walk_k", 1.0)))
	var ap := AnimationPlayer.new()
	ap.name = "AP"
	root.add_child(ap)
	ap.root_node = NodePath("..")
	ap.add_animation_library(&"", _anim_lib())
	ap.playback_default_blend_time = 0.2
	ap.play(&"Idle")
	ap.seek(_rng.randf() * 2.0, true)
	ap.add_to_group(&"hum_ap")      # anim_lod.gd uzoqdagilarni kamroq yangilaydi
	root.set_meta("ap", ap)
	root.set_meta("limbs", [])
	return root

## Tayyor personaj (Mixamo, o'yin skeletiga o'tkazilgan): o'z kiyimi, sochi, yuzi bilan.
static func _build_char(opts: Dictionary) -> Node3D:
	var path := "res://assets/people/chars/%s.scn" % opts["char"]
	if not _scenes.has(path):
		var t0 := Time.get_ticks_usec()
		_scenes[path] = load(path)
		SpikeLog.add("char_load", float(Time.get_ticks_usec() - t0) / 1000.0)
	var t1 := Time.get_ticks_usec()
	var inst: Node3D = (_scenes[path] as PackedScene).instantiate()
	var root := Node3D.new()
	root.name = "Person"
	var arm: Node3D = inst.get_node("Armature")
	inst.remove_child(arm)
	var cs: float = inst.get_meta("char_scale", 1.0)
	inst.free()
	root.add_child(arm)
	var sk: Skeleton3D = arm.get_node("Skeleton3D")
	for c in sk.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var head := BoneAttachment3D.new()
	head.bone_name = "Head"
	sk.add_child(head)
	root.set_meta("head", head)
	var hs: float = cs * float(opts.get("height", 1.0))
	arm.scale = Vector3(hs, hs, hs)
	_tint_char(sk, opts)
	if opts.has("chopon"):
		Workwear.chopon(root, int(opts["chopon"]))
	if opts.has("atlas"):
		Workwear.atlas(root, int(opts["atlas"]))
	if opts.get("hat", "") != "" or opts.get("glasses", false):
		var hat: String = opts.get("hat", "")
		var fit: Array = _head_fit(path, sk)
		var hf := Node3D.new()
		hf.name = "HatFit"
		# baza bosh o'lchamiga moslab (cho'qqi 0.211, yarim eni 0.074, markaz z 0.0075)
		var k: float = fit[1] / 0.074
		hf.position = Vector3(0, fit[0] - 0.211 * k, fit[2] - 0.0075 * k)   # cho'qqi va markaz aynan joyiga
		hf.scale = Vector3.ONE * k
		if fit.size() > 3:
			var e: Vector2 = fit[3]
			hf.set_meta("eye", Vector2((e.x - hf.position.y) / k, (e.y - hf.position.z) / k))
		head.add_child(hf)
		if hat == "romol" or hat == "doppi" or hat == "telpak":
			# ro'mol sochni yopadi; do'ppi kiyganlar (asosan keksalar) sochini kalta oldirgan
			for c in sk.get_children():
				if c is MeshInstance3D and "Hair" in String(c.name):
					c.visible = false
		_accessories(root, hf, opts, Color.BLACK, bool(opts.get("female", false)))
	if opts.has("body"):
		BodyShape.apply(root, sk, opts["body"])
	root.set_meta("walk", opts.get("walk", "Walk"))
	root.set_meta("idle", opts.get("idle", "Idle"))
	root.set_meta("walk_k", float(opts.get("walk_k", 1.0)))
	root.set_meta("char", opts["char"])
	SpikeLog.add("char_inst", float(Time.get_ticks_usec() - t1) / 1000.0)
	var ap := AnimationPlayer.new()
	ap.name = "AP"
	root.add_child(ap)
	ap.root_node = NodePath("..")
	ap.add_animation_library(&"", _anim_lib())
	ap.playback_default_blend_time = 0.2
	ap.play(&"Idle")
	ap.seek(_rng.randf() * 2.0, true)
	ap.add_to_group(&"hum_ap")      # anim_lod.gd uzoqdagilarni kamroq yangilaydi
	root.set_meta("ap", ap)
	root.set_meta("limbs", [])
	return root

static var _canopy: ArrayMesh
## Soyabon gumbazi: 8 qovurg'a, ular orasida mato biroz cho'kadi va cheti ichkariga botadi (ANI 1205).
static func _umbrella_canopy() -> ArrayMesh:
	if _canopy != null:
		return _canopy
	const R := 0.52
	const H := 0.18
	const SEG := 48
	const RINGS := 7
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := []
	for ri in RINGS + 1:
		var s := float(ri) / RINGS
		var row := []
		for ai in SEG + 1:
			var a := TAU * ai / SEG
			var pan := pow(sin(a * 4.0), 2)     # 0 qovurg'ada, 1 panel o'rtasida
			var r := R * s * (1.0 - 0.07 * pan * s)
			var y := 0.1 - H * s * s * (1.0 + 0.25 * s) - 0.03 * pan * s
			row.append(Vector3(cos(a) * r, y, sin(a) * r))
		pts.append(row)
	for ri in RINGS:
		for ai in SEG:
			var a: Vector3 = pts[ri][ai]
			var b: Vector3 = pts[ri][ai + 1]
			var c: Vector3 = pts[ri + 1][ai]
			var d: Vector3 = pts[ri + 1][ai + 1]
			for v in [a, c, b, b, c, d]:
				st.add_vertex(v)
	st.generate_normals()
	_canopy = st.commit()
	return _canopy

## Qo'ldagi buyum: "phone", "bag", "box", "bottle", "cup", "card"..., "book", "umbrella". Bir marta yaratiladi, keyin yoqib/o'chiriladi.
static func prop(model: Node3D, kind: String, on: bool) -> void:
	var props: Dictionary = model.get_meta("props", {})
	if not on:
		for k in props:
			(props[k] as Node3D).visible = false
		return
	if not props.has(kind):
		var sk: Skeleton3D = model.get_node_or_null("Armature/Skeleton3D")
		if sk == null:
			return
		var att := BoneAttachment3D.new()
		att.bone_name = "spine_03" if kind in ["box", "nonlar"] else ("root" if kind in ["arava", "velosiped", "moped", "rul"] else "hand_r")
		sk.add_child(att)
		var mi := MeshInstance3D.new()
		var m := StandardMaterial3D.new()
		m.roughness = 0.6
		match kind:
			"phone":
				var b := BoxMesh.new()
				b.size = Vector3(0.075, 0.15, 0.012)
				mi.mesh = b
				m.albedo_color = Color(0.05, 0.05, 0.06)
				m.metallic = 0.5
				mi.position = Vector3(0.0, 0.08, 0.03)
			"bag":
				var b := BoxMesh.new()
				b.size = Vector3(0.12, 0.34, 0.3)
				mi.mesh = b
				m.albedo_color = [Color(0.85, 0.85, 0.8), Color(0.75, 0.15, 0.15), Color(0.2, 0.45, 0.3)][randi() % 3]
				m.roughness = 0.9
				mi.position = Vector3(0.0, 0.24, 0.0)
			"box":
				var b := BoxMesh.new()
				b.size = Vector3(0.5, 0.36, 0.4)
				mi.mesh = b
				m.albedo_color = Color(0.62, 0.46, 0.3)
				m.roughness = 1.0
				mi.position = Vector3(0.0, 0.02, 0.38)
			"scissors":
				# sartarosh qaychisi: ikki ingichka po'lat tig' va qora halqalar
				var b := BoxMesh.new()
				b.size = Vector3(0.012, 0.13, 0.004)
				mi.mesh = b
				m.albedo_color = Color(0.78, 0.8, 0.82)
				m.metallic = 0.9
				m.roughness = 0.25
				mi.position = Vector3(0.0, 0.11, 0.035)
				mi.rotation.z = 0.12
				var b2 := MeshInstance3D.new()
				b2.mesh = b
				b2.rotation.z = -0.24
				b2.material_override = m
				mi.add_child(b2)
			"card", "ticket", "doc", "cash", "pen":
				# hujjatlar: ID/bank karta, navbat chiptasi, anketa varag'i, pul, stilus
				var b := BoxMesh.new()
				b.size = {"card": Vector3(0.054, 0.086, 0.003), "ticket": Vector3(0.06, 0.08, 0.002), "doc": Vector3(0.16, 0.22, 0.006),
					"cash": Vector3(0.07, 0.15, 0.008), "pen": Vector3(0.009, 0.14, 0.009)}[kind]
				mi.mesh = b
				m.albedo_color = {"card": Color(0.75, 0.86, 0.9), "ticket": Color(0.97, 0.96, 0.9), "doc": Color(0.96, 0.96, 0.94),
					"cash": Color(0.55, 0.66, 0.5), "pen": Color(0.12, 0.12, 0.14)}[kind]
				mi.position = Vector3(0.0, 0.1, 0.035) if kind != "pen" else Vector3(0.0, 0.07, 0.03)
				if kind == "pen":
					mi.rotation.x = 0.6
			"bottle", "cup":
				var c := CylinderMesh.new()
				c.top_radius = 0.03 if kind == "bottle" else 0.04
				c.bottom_radius = 0.035 if kind == "bottle" else 0.032
				c.height = 0.22 if kind == "bottle" else 0.1
				c.radial_segments = 10
				mi.mesh = c
				m.albedo_color = Color(0.25, 0.55, 0.35, 0.85) if kind == "bottle" else Color(0.95, 0.95, 0.92)
				if kind == "bottle":
					m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mi.position = Vector3(0.0, 0.08, 0.04)
			"book":
				# ochiq kitob: ikki qo'l orasida, sahifalar ko'zga qaragan (O_Kitob, O_KitobSit).
				# Joy tools/anim/probe_hand.gd bilan o'lchangan (hand_r fazosi).
				var b := BoxMesh.new()
				b.size = Vector3(0.27, 0.2, 0.012)
				mi.mesh = b
				m.albedo_color = [Color(0.45, 0.12, 0.1), Color(0.1, 0.2, 0.4), Color(0.15, 0.32, 0.2)][randi() % 3]
				mi.transform = Transform3D(Vector3(-0.418, 0.616, -0.668), Vector3(-0.175, 0.667, 0.725), Vector3(-0.891, -0.42, 0.171), Vector3(-0.052, 0.115, -0.011))
				for sx in [-1.0, 1.0]:
					var pg := MeshInstance3D.new()
					var pb := BoxMesh.new()
					pb.size = Vector3(0.125, 0.185, 0.008)
					pg.mesh = pb
					var pm := StandardMaterial3D.new()
					pm.albedo_color = Color(0.95, 0.93, 0.86)
					pm.roughness = 0.9
					pg.material_override = pm
					pg.position = Vector3(sx * 0.066, 0.0, 0.01)
					pg.rotation.y = -sx * 0.12
					mi.add_child(pg)
			"stamp":
				# muhr: musht ichida tik dasta, pastida rezina asos (O_Muhr); joy soyabon dastasi bilan bir xil
				var c := CylinderMesh.new()
				c.top_radius = 0.016
				c.bottom_radius = 0.019
				c.height = 0.09
				c.radial_segments = 10
				mi.mesh = c
				m.albedo_color = Color(0.3, 0.18, 0.1)
				mi.transform = Transform3D(Vector3(-0.959, 0.199, -0.203), Vector3(-0.257, -0.302, 0.918), Vector3(0.121, 0.932, 0.34), Vector3(-0.003, 0.049, 0.008))
				mi.translate_object_local(Vector3(0, -0.01, 0))
				var sb := MeshInstance3D.new()
				var sbm := BoxMesh.new()
				sbm.size = Vector3(0.05, 0.022, 0.05)
				sb.mesh = sbm
				var sbmat := StandardMaterial3D.new()
				sbmat.albedo_color = Color(0.18, 0.2, 0.35)
				sb.material_override = sbmat
				sb.position = Vector3(0, -0.055, 0)
				mi.add_child(sb)
			"scoop":
				# ziravor qoshig'i: barmoqlar bo'ylab dasta, uchida kichik kosacha (O_Ziravor)
				var c := CylinderMesh.new()
				c.top_radius = 0.005
				c.bottom_radius = 0.006
				c.height = 0.14
				c.radial_segments = 6
				mi.mesh = c
				m.albedo_color = Color(0.75, 0.75, 0.78)
				m.metallic = 0.8
				mi.position = Vector3(0.0, 0.08, 0.025)
				var bw := MeshInstance3D.new()
				var bwm := CylinderMesh.new()
				bwm.top_radius = 0.028
				bwm.bottom_radius = 0.02
				bwm.height = 0.018
				bwm.radial_segments = 10
				bw.mesh = bwm
				bw.material_override = m
				bw.position = Vector3(0, 0.08, 0)
				bw.rotation.x = PI / 2
				mi.add_child(bw)
			"ladle":
				# oshpaz kapgiri: musht ichidan qozonga qarab 1 m dasta, uchida yassi kapgir (O_OshKapgir)
				var c := CylinderMesh.new()
				c.top_radius = 0.012
				c.bottom_radius = 0.012
				c.height = 1.0
				c.radial_segments = 8
				mi.mesh = c
				m.albedo_color = Color(0.72, 0.72, 0.74)
				m.metallic = 0.85
				m.roughness = 0.35
				mi.transform = Transform3D(Vector3(0.974, -0.171, -0.15), Vector3(0.098, 0.911, -0.399), Vector3(0.205, 0.374, 0.904), Vector3(-0.003, 0.049, 0.008))
				mi.translate_object_local(Vector3(0, 0.4, 0))
				var lb := MeshInstance3D.new()
				var lbm := CylinderMesh.new()
				lbm.top_radius = 0.075
				lbm.bottom_radius = 0.06
				lbm.height = 0.02
				lbm.radial_segments = 14
				lb.mesh = lbm
				lb.material_override = m
				lb.position = Vector3(0, 0.5, 0)
				lb.rotation.x = 0.4
				mi.add_child(lb)
			"tasbeh":
				# tasbeh: 33 donali halqa barmoqlar orasidan osilib turadi, pastida popuk
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				var bead := SphereMesh.new()
				bead.radius = 0.0055
				bead.height = 0.011
				bead.radial_segments = 6
				bead.rings = 3
				mm.mesh = bead
				mm.instance_count = 33
				for i in 33:
					var a := TAU * i / 33.0
					mm.set_instance_transform(i, Transform3D(Basis(), Vector3(sin(a) * 0.035, 0.085 - cos(a) * 0.06, 0.0)))
				var mmi := MultiMeshInstance3D.new()
				mmi.multimesh = mm
				m.albedo_color = [Color(0.32, 0.16, 0.08), Color(0.08, 0.07, 0.06), Color(0.55, 0.42, 0.25)][randi() % 3]
				m.roughness = 0.45
				mmi.material_override = m
				mi.position = Vector3(0.0, 0.0, 0.02)
				mi.add_child(mmi)
				var ps := MeshInstance3D.new()
				var pc := CylinderMesh.new()
				pc.top_radius = 0.004
				pc.bottom_radius = 0.009
				pc.height = 0.04
				pc.radial_segments = 6
				ps.mesh = pc
				ps.material_override = m
				ps.position = Vector3(0, 0.165, 0)
				mmi.add_child(ps)
			"knife":
				# oshpichoq: dasta mushtda, tig' oldinga-pastga taxta tomon (O_Kesish)
				var b := BoxMesh.new()
				b.size = Vector3(0.022, 0.11, 0.026)
				mi.mesh = b
				m.albedo_color = Color(0.25, 0.15, 0.08)
				mi.transform = Transform3D(Vector3(0.98, -0.19, 0.061), Vector3(0.2, 0.945, -0.258), Vector3(-0.009, 0.265, 0.964), Vector3(-0.003, 0.049, 0.008))
				var bl := MeshInstance3D.new()
				var blm := BoxMesh.new()
				blm.size = Vector3(0.003, 0.18, 0.035)
				bl.mesh = blm
				var blmat := StandardMaterial3D.new()
				blmat.albedo_color = Color(0.78, 0.79, 0.8)
				blmat.metallic = 0.9
				blmat.roughness = 0.25
				bl.material_override = blmat
				bl.position = Vector3(0, 0.145, -0.004)
				mi.add_child(bl)
			"nonlar":
				# bag'irdagi 4 ta tandir noni: ko'krak oldida tik turgan dumaloq nonlar (O_NonQuchoq)
				var c := CylinderMesh.new()
				c.top_radius = 0.13
				c.bottom_radius = 0.13
				c.height = 0.035
				c.radial_segments = 16
				mi.mesh = c
				m.albedo_color = Color(0.78, 0.52, 0.26)
				m.roughness = 0.95
				mi.position = Vector3(0.0, -0.12, 0.2)
				mi.rotation.x = PI / 2
				for i in 3:
					var n2 := MeshInstance3D.new()
					n2.mesh = c
					n2.material_override = m
					n2.position = Vector3(0.005 * (i - 1), 0.04 * (i + 1), 0.012 * (i + 1))
					mi.add_child(n2)
			"cleaver":
				# qassob chopqisi: oshpichoq dastasi, keng va og'ir tig' (O_Qassob)
				var b := BoxMesh.new()
				b.size = Vector3(0.026, 0.12, 0.03)
				mi.mesh = b
				m.albedo_color = Color(0.22, 0.13, 0.07)
				mi.transform = Transform3D(Vector3(0.98, -0.19, 0.061), Vector3(0.2, 0.945, -0.258), Vector3(-0.009, 0.265, 0.964), Vector3(-0.003, 0.049, 0.008))
				var cl := MeshInstance3D.new()
				var clm := BoxMesh.new()
				clm.size = Vector3(0.005, 0.17, 0.09)
				cl.mesh = clm
				var clmat := StandardMaterial3D.new()
				clmat.albedo_color = Color(0.62, 0.63, 0.65)
				clmat.metallic = 0.85
				clmat.roughness = 0.4
				cl.material_override = clmat
				cl.position = Vector3(0, 0.14, -0.03)
				mi.add_child(cl)
			"beater":
				# gilam qoqgich: musht ichidan oldinga 0.7 m tol dasta, uchida to'qilgan kurakcha (O_GilamQoq)
				var c := CylinderMesh.new()
				c.top_radius = 0.011
				c.bottom_radius = 0.013
				c.height = 0.7
				c.radial_segments = 6
				mi.mesh = c
				m.albedo_color = Color(0.62, 0.48, 0.28)
				mi.transform = Transform3D(Vector3(-0.988, 0.038, -0.15), Vector3(-0.021, 0.927, 0.374), Vector3(0.154, 0.373, -0.915), Vector3(-0.003, 0.049, 0.008))
				mi.translate_object_local(Vector3(0, 0.3, 0))
				var pd := MeshInstance3D.new()
				var pdm := TorusMesh.new()
				pdm.inner_radius = 0.075
				pdm.outer_radius = 0.095
				pd.mesh = pdm
				pd.material_override = m
				pd.position = Vector3(0, 0.42, 0)
				pd.rotation.z = PI / 2
				pd.scale = Vector3(1, 1, 0.7)
				mi.add_child(pd)
			"tray":
				# ofitsiant patnisi: kaft ustida yassi dumaloq laganda ikki piyola choy (O_Patnis)
				var c := CylinderMesh.new()
				c.top_radius = 0.2
				c.bottom_radius = 0.19
				c.height = 0.015
				c.radial_segments = 20
				mi.mesh = c
				m.albedo_color = Color(0.75, 0.74, 0.7)
				m.metallic = 0.7
				m.roughness = 0.3
				mi.transform = Transform3D(Vector3(0.053, 0.523, -0.851), Vector3(-0.991, -0.078, -0.11), Vector3(-0.124, 0.849, 0.514), Vector3(-0.033, 0.046, 0.005))
				var pm := CylinderMesh.new()
				pm.top_radius = 0.042
				pm.bottom_radius = 0.026
				pm.height = 0.05
				pm.radial_segments = 12
				var pmat := StandardMaterial3D.new()
				pmat.albedo_color = Color(0.92, 0.93, 0.95)
				for v in [Vector3(0.07, 0.033, 0.04), Vector3(-0.06, 0.033, -0.05)]:
					var cup := MeshInstance3D.new()
					cup.mesh = pm
					cup.material_override = pmat
					cup.position = v
					mi.add_child(cup)
			"arava":
				# bozor aravasi: ikki g'ildirakli taxta, dastalari qo'lda (O_AravaItar); skelet fazosida, root suyagiga bog'liq
				var b := BoxMesh.new()
				b.size = Vector3(0.75, 0.06, 0.9)
				mi.mesh = b
				m.albedo_color = Color(0.5, 0.36, 0.22)
				m.roughness = 0.95
				var rb := sk.find_bone("root")
				mi.transform = sk.get_bone_global_rest(rb).affine_inverse() * Transform3D(Basis(), Vector3(0, 0.55, 1.3))
				var steel := StandardMaterial3D.new()
				steel.albedo_color = Color(0.28, 0.29, 0.3)
				steel.metallic = 0.7
				steel.roughness = 0.5
				for sx in [-1.0, 1.0]:
					var w := MeshInstance3D.new()
					var wm := CylinderMesh.new()
					wm.top_radius = 0.26
					wm.bottom_radius = 0.26
					wm.height = 0.06
					wm.radial_segments = 16
					w.mesh = wm
					w.material_override = steel
					w.position = Vector3(0.43 * sx, -0.29, 0.1)
					w.rotation.z = PI / 2
					mi.add_child(w)
					# dasta: taxtaning orqa chetidan qo'lgacha
					var h := MeshInstance3D.new()
					var hm := CylinderMesh.new()
					hm.top_radius = 0.016
					hm.bottom_radius = 0.016
					hm.height = 0.8
					hm.radial_segments = 6
					h.mesh = hm
					h.material_override = steel
					var a0 := Vector3(0.3 * sx, 0.03, -0.45)
					var a1 := Vector3(0.2 * sx, 0.49, -0.97)
					var dv := (a1 - a0)
					h.position = a0 + dv * 0.5
					h.basis = Basis(Quaternion(Vector3.UP, dv.normalized()))
					hm.height = dv.length() + 0.12
					mi.add_child(h)
				# yuk: qovun va qoplar
				var sack := MeshInstance3D.new()
				var sm := CapsuleMesh.new()
				sm.radius = 0.2
				sm.height = 0.7
				sack.mesh = sm
				var smat := StandardMaterial3D.new()
				smat.albedo_color = Color(0.8, 0.74, 0.58)
				smat.roughness = 1.0
				sack.material_override = smat
				sack.position = Vector3(0, 0.22, 0.05)
				sack.rotation.z = PI / 2
				mi.add_child(sack)
			"hassa":
				# keksa hassasi: musht ichidan yerga tushadigan yog'och tayoq, tepasi egilgan dasta (O_Hassa)
				var c := CylinderMesh.new()
				c.top_radius = 0.014
				c.bottom_radius = 0.011
				c.height = 0.93
				c.radial_segments = 6
				mi.mesh = c
				m.albedo_color = Color(0.36, 0.23, 0.13)
				mi.transform = Transform3D(Vector3(0.975, -0.194, 0.108), Vector3(0.146, 0.195, -0.97), Vector3(0.167, 0.962, 0.218), Vector3(-0.003, 0.049, 0.008))
				mi.translate_object_local(Vector3(0, 0.44, 0))
				var tip := MeshInstance3D.new()
				var tm := CylinderMesh.new()
				tm.top_radius = 0.016
				tm.bottom_radius = 0.016
				tm.height = 0.04
				tip.mesh = tm
				var rub := StandardMaterial3D.new()
				rub.albedo_color = Color(0.08, 0.08, 0.08)
				tip.material_override = rub
				tip.position = Vector3(0, 0.47, 0)
				mi.add_child(tip)
			"nozzle":
				# benzin pistoleti: qora dasta mushtda, oldinga-pastga temir nay bak og'ziga (O_BenzinQuy)
				var b := BoxMesh.new()
				b.size = Vector3(0.04, 0.16, 0.06)
				mi.mesh = b
				m.albedo_color = Color(0.1, 0.1, 0.11)
				mi.transform = Transform3D(Vector3(0.974, -0.194, 0.114), Vector3(0.221, 0.734, -0.642), Vector3(0.041, 0.65, 0.759), Vector3(-0.003, 0.049, 0.008))
				mi.translate_object_local(Vector3(0, 0.05, 0))
				var sp := MeshInstance3D.new()
				var spm := CylinderMesh.new()
				spm.top_radius = 0.011
				spm.bottom_radius = 0.011
				spm.height = 0.16
				sp.mesh = spm
				var chrome := StandardMaterial3D.new()
				chrome.albedo_color = Color(0.75, 0.76, 0.78)
				chrome.metallic = 0.9
				chrome.roughness = 0.25
				sp.material_override = chrome
				sp.position = Vector3(0, 0.15, 0)
				mi.add_child(sp)
			"kosov":
				# somsapazning uzun temir cho'pi: mushtdan tandir ichiga, uchi yassi qirg'ich (O_SomsaOl)
				var c := CylinderMesh.new()
				c.top_radius = 0.008
				c.bottom_radius = 0.008
				c.height = 0.75
				c.radial_segments = 6
				mi.mesh = c
				m.albedo_color = Color(0.3, 0.3, 0.32)
				m.metallic = 0.7
				m.roughness = 0.5
				mi.transform = Transform3D(Vector3(0.98, -0.177, -0.091), Vector3(0.124, 0.9, -0.418), Vector3(0.156, 0.399, 0.904), Vector3(-0.003, 0.049, 0.008))
				mi.translate_object_local(Vector3(0, 0.3, 0))
				var blade := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.07, 0.05, 0.004)
				blade.mesh = bm
				blade.position = Vector3(0, 0.39, 0)
				mi.add_child(blade)
				var hnd := MeshInstance3D.new()
				var hm2 := CylinderMesh.new()
				hm2.top_radius = 0.016
				hm2.bottom_radius = 0.016
				hm2.height = 0.14
				hnd.mesh = hm2
				var wood := StandardMaterial3D.new()
				wood.albedo_color = Color(0.4, 0.26, 0.14)
				hnd.material_override = wood
				hnd.position = Vector3(0, -0.3, 0)
				mi.add_child(hnd)
			"chelak":
				# rux chelak: dastasi mushtda, o'zi pastga osilgan (O_ChelakOl, O_ChelakKot)
				var c := CylinderMesh.new()
				c.top_radius = 0.11
				c.bottom_radius = 0.14
				c.height = 0.28
				c.radial_segments = 14
				mi.mesh = c
				m.albedo_color = Color(0.68, 0.7, 0.72)
				m.metallic = 0.8
				m.roughness = 0.35
				mi.transform = Transform3D(Vector3(0.993, 0.049, 0.105), Vector3(0.077, 0.399, -0.914), Vector3(-0.086, 0.916, 0.392), Vector3(-0.003, 0.049, 0.008))
				mi.translate_object_local(Vector3(0, 0.27, 0))
				# kamar dasta: mushtdan chelak chetiga
				var arc := MeshInstance3D.new()
				var tor := TorusMesh.new()
				tor.inner_radius = 0.135
				tor.outer_radius = 0.145
				tor.rings = 12
				arc.mesh = tor
				arc.position = Vector3(0, -0.14, 0)
				arc.rotation = Vector3(0, 0, PI / 2)
				arc.scale = Vector3(1, 1, 1)
				mi.add_child(arc)
				var water := MeshInstance3D.new()
				var wm := CylinderMesh.new()
				wm.top_radius = 0.13
				wm.bottom_radius = 0.13
				wm.height = 0.01
				water.mesh = wm
				var wmat := StandardMaterial3D.new()
				wmat.albedo_color = Color(0.25, 0.35, 0.38, 0.85)
				wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				wmat.roughness = 0.05
				water.material_override = wmat
				water.position = Vector3(0, -0.11, 0)
				water.rotation = Vector3(PI, 0, 0)
				mi.add_child(water)
			"balon":
				# balon kalit: mushtdan gaykaga 0.25 m dastak, uchida torets (O_Gildirak)
				var c := CylinderMesh.new()
				c.top_radius = 0.01
				c.bottom_radius = 0.01
				c.height = 0.3
				c.radial_segments = 6
				mi.mesh = c
				m.albedo_color = Color(0.22, 0.22, 0.24)
				m.metallic = 0.8
				m.roughness = 0.4
				mi.transform = Transform3D(Vector3(0.097, 0.069, -0.993), Vector3(-0.995, -0.004, -0.098), Vector3(-0.011, 0.998, 0.068), Vector3(-0.003, 0.049, 0.008))
				mi.translate_object_local(Vector3(0, 0.12, 0))
				var sock := MeshInstance3D.new()
				var sm2 := CylinderMesh.new()
				sm2.top_radius = 0.02
				sm2.bottom_radius = 0.02
				sm2.height = 0.09
				sock.mesh = sm2
				sock.position = Vector3(0, 0.14, 0.0)
				sock.rotation = Vector3(PI / 2, 0, 0)
				mi.add_child(sock)
			"quti":
				# karton quti ikki kaft orasida (O_YukOrt): o'ng qo'lga ilinadi, chap qo'l tomonga 0.19 m
				var b := BoxMesh.new()
				b.size = Vector3(0.3, 0.34, 0.28)
				mi.mesh = b
				m.albedo_color = Color(0.72, 0.56, 0.36)
				m.roughness = 0.95
				mi.transform = Transform3D(Vector3(0.096, 0.17, -0.981), Vector3(-0.991, -0.079, -0.11), Vector3(-0.096, 0.982, 0.161), Vector3(-0.003, 0.049, 0.008))
				mi.translate_object_local(Vector3(0, 0.19, 0))
				var tape := MeshInstance3D.new()
				var tm2 := BoxMesh.new()
				tm2.size = Vector3(0.302, 0.06, 0.282)
				tape.mesh = tm2
				var tmat := StandardMaterial3D.new()
				tmat.albedo_color = Color(0.8, 0.72, 0.5)
				tape.material_override = tmat
				mi.add_child(tape)
			"velosiped":
				# velosiped (O_Velosiped): skelet fazosida root suyagiga; egar 0.78, rul 1.0, g'ildirak radiusi 0.33
				var rb := sk.find_bone("root")
				mi.transform = sk.get_bone_global_rest(rb).affine_inverse()
				m.albedo_color = Color(0.12, 0.35, 0.6)
				m.metallic = 0.5
				m.roughness = 0.4
				var bb := Vector3(0, 0.3, 0.2)
				var st := Vector3(0, 0.72, -0.02)
				var ht := Vector3(0, 0.85, 0.5)
				var fh := Vector3(0, 0.33, 0.75)
				var rh := Vector3(0, 0.33, -0.33)
				for seg in [[bb, st], [st, ht], [bb, ht], [ht, fh], [bb, rh], [st, rh], [ht, Vector3(0, 1.0, 0.47)], [Vector3(-0.27, 1.0, 0.47), Vector3(0.27, 1.0, 0.47)], [st, Vector3(0, 0.76, -0.04)]]:
					mi.add_child(_tube(seg[0], seg[1], 0.016, m))
				var tyre := StandardMaterial3D.new()
				tyre.albedo_color = Color(0.06, 0.06, 0.06)
				tyre.roughness = 0.9
				for hub in [fh, rh]:
					var w := MeshInstance3D.new()
					var tm := TorusMesh.new()
					tm.inner_radius = 0.3
					tm.outer_radius = 0.34
					tm.rings = 24
					w.mesh = tm
					w.material_override = tyre
					w.position = hub
					w.rotation.z = PI / 2
					mi.add_child(w)
				var ring := MeshInstance3D.new()
				var rm := CylinderMesh.new()
				rm.top_radius = 0.1
				rm.bottom_radius = 0.1
				rm.height = 0.01
				ring.mesh = rm
				ring.material_override = tyre
				ring.position = bb + Vector3(-0.05, 0, 0)
				ring.rotation.z = PI / 2
				mi.add_child(ring)
				var sad := MeshInstance3D.new()
				var sm := BoxMesh.new()
				sm.size = Vector3(0.14, 0.05, 0.26)
				sad.mesh = sm
				sad.material_override = tyre
				sad.position = Vector3(0, 0.78, -0.04)
				mi.add_child(sad)
			"moped":
				# skuter-moped: FAQAT ko'rib chiqish uchun oddiy maket (o'yinda haqiqiy moped modeli kerak), O_Moped; skelet fazosida root suyagiga; oyoq taxtasi 0.2, o'rindiq 0.64, rul 0.98
				var rb := sk.find_bone("root")
				mi.transform = sk.get_bone_global_rest(rb).affine_inverse()
				m.albedo_color = Color(0.85, 0.82, 0.72)
				m.roughness = 0.35
				var dark := StandardMaterial3D.new()
				dark.albedo_color = Color(0.07, 0.07, 0.08)
				dark.roughness = 0.85
				for bx in [[Vector3(0.36, 0.04, 0.5), Vector3(0, 0.18, 0.2), m], [Vector3(0.32, 0.32, 0.62), Vector3(0, 0.42, -0.3), m],
						[Vector3(0.3, 0.09, 0.58), Vector3(0, 0.62, -0.18), dark], [Vector3(0.42, 0.62, 0.06), Vector3(0, 0.56, 0.55), m]]:
					var bmi := MeshInstance3D.new()
					var bm := BoxMesh.new()
					bm.size = bx[0]
					bmi.mesh = bm
					bmi.material_override = bx[2]
					bmi.position = bx[1]
					if bx[1].z > 0.5:
						bmi.rotation.x = -0.25
					mi.add_child(bmi)
				mi.add_child(_tube(Vector3(0, 0.3, 0.64), Vector3(0, 0.98, 0.5), 0.025, dark))
				mi.add_child(_tube(Vector3(-0.33, 0.98, 0.45), Vector3(0.33, 0.98, 0.45), 0.016, dark))
				for hub in [Vector3(0, 0.22, 0.75), Vector3(0, 0.22, -0.42)]:
					var w := MeshInstance3D.new()
					var wm := CylinderMesh.new()
					wm.top_radius = 0.22
					wm.bottom_radius = 0.22
					wm.height = 0.1
					wm.radial_segments = 18
					w.mesh = wm
					w.material_override = dark
					w.position = hub
					w.rotation.z = PI / 2
					mi.add_child(w)
			"rul":
				# rul halqasi: FAQAT ko'rib chiqish uchun (o'yinda mashinaning o'z ruli bor); O_Rul, O_Uzatma, O_Signal tekshiruvi
				var rb := sk.find_bone("root")
				var tm := TorusMesh.new()
				tm.inner_radius = 0.175
				tm.outer_radius = 0.205
				tm.rings = 24
				mi.mesh = tm
				m.albedo_color = Color(0.08, 0.08, 0.09)
				mi.transform = sk.get_bone_global_rest(rb).affine_inverse() * Transform3D(Basis(Vector3(1, 0, 0), PI / 2 - 0.42), Vector3(0, 0.89, 0.39))
			"rag":
				# moyka lattasi: kaftdagi g'ijim mikrofibra (O_OynaArt)
				var b := BoxMesh.new()
				b.size = Vector3(0.09, 0.11, 0.035)
				mi.mesh = b
				m.albedo_color = Color(0.2, 0.55, 0.85)
				m.roughness = 1.0
				mi.position = Vector3(0.0, 0.09, 0.035)
				mi.rotation = Vector3(0.2, 0.3, 0.1)
			"broom":
				# supurgi: uzun dasta o'ng mushtdan polga, tepasi chap qo'lda; uchida bog'langan supurgi (O_Supur)
				var c := CylinderMesh.new()
				c.top_radius = 0.013
				c.bottom_radius = 0.013
				c.height = 1.25
				c.radial_segments = 6
				mi.mesh = c
				m.albedo_color = Color(0.5, 0.35, 0.2)
				mi.transform = Transform3D(Vector3(0.925, -0.203, 0.321), Vector3(0.373, 0.317, -0.872), Vector3(0.075, 0.926, 0.369), Vector3(-0.003, 0.049, 0.008))
				mi.translate_object_local(Vector3(0, 0.22, 0))
				var bh := MeshInstance3D.new()
				var bhm := CylinderMesh.new()
				bhm.top_radius = 0.03
				bhm.bottom_radius = 0.13
				bhm.height = 0.32
				bhm.radial_segments = 10
				bh.mesh = bhm
				var bhmat := StandardMaterial3D.new()
				bhmat.albedo_color = Color(0.72, 0.6, 0.35)
				bhmat.roughness = 1.0
				bh.material_override = bhmat
				bh.position = Vector3(0, 0.74, 0)
				bh.scale = Vector3(1, 1, 0.35)
				mi.add_child(bh)
			"umbrella":
				# soyabon: dasta musht ichidan boshning ustiga (O_SoyabonWalk, O_SoyabonTur)
				var c := CylinderMesh.new()
				c.top_radius = 0.008
				c.bottom_radius = 0.008
				c.height = 0.98
				c.radial_segments = 6
				mi.mesh = c
				m.albedo_color = Color(0.1, 0.1, 0.11)
				m.metallic = 0.6
				mi.transform = Transform3D(Vector3(-0.959, 0.199, -0.203), Vector3(-0.257, -0.302, 0.918), Vector3(0.121, 0.932, 0.34), Vector3(-0.003, 0.049, 0.008))
				mi.translate_object_local(Vector3(0, 0.39, 0))
				var cv := MeshInstance3D.new()
				cv.mesh = _umbrella_canopy()
				var um := StandardMaterial3D.new()
				um.albedo_color = [Color(0.05, 0.05, 0.07), Color(0.08, 0.12, 0.3), Color(0.45, 0.08, 0.1), Color(0.2, 0.3, 0.25)][randi() % 4]
				um.roughness = 0.45
				um.cull_mode = BaseMaterial3D.CULL_DISABLED
				cv.material_override = um
				cv.position = Vector3(0, 0.42, 0)
				mi.add_child(cv)
				# uchidagi metall shpil va pastdagi yog'och dasta
				for part in [[0.006, 0.07, Vector3(0, 0.55, 0), Color(0.6, 0.6, 0.62)], [0.016, 0.13, Vector3(0, -0.43, 0), Color(0.32, 0.2, 0.12)]]:
					var pi := MeshInstance3D.new()
					var pc := CylinderMesh.new()
					pc.top_radius = part[0]
					pc.bottom_radius = part[0]
					pc.height = part[1]
					pc.radial_segments = 8
					pi.mesh = pc
					var pmat := StandardMaterial3D.new()
					pmat.albedo_color = part[3]
					pmat.roughness = 0.5
					pi.material_override = pmat
					pi.position = part[2]
					mi.add_child(pi)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		att.add_child(mi)
		props[kind] = att
		if kind == "scoop":
			# ziravor paketi chap qo'lda (O_Ziravor)
			var al := BoneAttachment3D.new()
			al.bone_name = "hand_l"
			sk.add_child(al)
			var pk := MeshInstance3D.new()
			var pb := BoxMesh.new()
			pb.size = Vector3(0.11, 0.15, 0.05)
			pk.mesh = pb
			var pkm := StandardMaterial3D.new()
			pkm.albedo_color = Color(0.93, 0.9, 0.82)
			pkm.roughness = 0.8
			pk.material_override = pkm
			pk.position = Vector3(0.0, 0.09, 0.04)
			al.add_child(pk)
			props["scoop_l"] = al
		model.set_meta("props", props)
	for k in props:
		(props[k] as Node3D).visible = (k == kind or k == kind + "_l")

## Bir martalik animatsiya uzunligi (soniya), bo'lmasa 0.
static func anim_len(model: Node3D, anim: String) -> float:
	var ap: AnimationPlayer = model.get_meta("ap", null)
	if ap == null or not ap.has_animation(anim):
		return 0.0
	return ap.get_animation(anim).length

static func has_anim(model: Node3D, anim: String) -> bool:
	var ap: AnimationPlayer = model.get_meta("ap", null)
	return ap != null and ap.has_animation(anim)

## Animatsiya: nom va tezlik (blend bilan). "Walk" va "Idle" har odamning o'z uslubiga almashadi.
static func play(model: Node3D, anim: String, spd := 1.0) -> void:
	var ap: AnimationPlayer = model.get_meta("ap", null)
	if ap == null:
		return
	if anim == "Walk":
		anim = model.get_meta("walk", "Walk")
		spd *= float(model.get_meta("walk_k", 1.0))
	elif anim == "Idle":
		anim = model.get_meta("idle", "Idle")
	if not ap.has_animation(anim):
		return
	# uzun oyoqli odam kamroq qadam bosadi: oyoq yerda sirpanmasin (body_shape.gd)
	if model.has_meta("stride") and (anim.contains("Walk") or anim.contains("Jog") or anim.contains("Sprint") or anim.contains("Run") or anim.contains("Carry") or anim in OWN_WALKS):
		spd /= float(model.get_meta("stride"))
	if ap.current_animation != anim:
		ap.play(anim, 0.2)
	ap.speed_scale = spd

## Yurish kliplarining tabiiy tezligi (m/s, ch42 bo'yida) va chap oyoq eng oldinda bo'lgan faza (0..1).
## O'lchov: tools/anim/measure_gait.gd. Klip shu tezlikda o'ynasa oyoq yerda sirpanmaydi.
const GAIT := {"Walk": [0.80, 0.0], "Walk_Formal": [0.79, 0.0], "Jog_Fwd": [4.79, 0.917], "Sprint": [6.70, 0.854],
	"M_FemWalk": [0.97, 0.167], "M_HappyWalk": [1.21, 0.188], "M_SadWalk": [0.63, 0.0], "M_OldWalk": [0.30, 0.0],
	"M_InjWalk": [0.96, 0.0], "M_BagWalk": [0.80, 0.0]}

## Tezlikka (m/s) qarab [klip turi, speed_scale]. cur = hozirgi tur: chegarada titrab almashmasin (hysteresis).
## speed_scale = tezlik / klipning tabiiy tezligi, ya'ni oyoq qadami tana tezligiga teng.
static func gait_for(speed: float, cur: String, walk_clip := "Walk") -> Array:
	var kind := "Idle"
	if speed >= 0.15:
		kind = "Walk"
		if speed > (1.7 if cur in ["Jog_Fwd", "Sprint"] else 2.0):
			kind = "Jog_Fwd"
		if speed > (5.2 if cur == "Sprint" else 5.6):
			kind = "Sprint"
	match kind:
		"Idle":
			return ["Idle", 1.0]
		"Walk":
			return ["Walk", clampf(speed / float(GAIT.get(walk_clip, [0.8])[0]), 0.35, 2.6)]
		"Jog_Fwd":
			return ["Jog_Fwd", clampf(speed / 4.79, 0.45, 1.25)]
	return ["Sprint", clampf(speed / 6.70, 0.6, 1.3)]

## Harakat tezligiga (m/s) qarab yurish, yugurish yoki turish. Klip almashganda yangi klip
## oyoqlar turgan fazadan boshlanadi (chap oyoq oldinda bo'lsa, yangisida ham), qadam uzilmaydi.
static func locomote(model: Node3D, speed: float, air := false) -> void:
	var ap: AnimationPlayer = model.get_meta("ap", null)
	if ap == null:
		return
	if air:
		play(model, "Jump", 1.0)
		return
	var old := String(ap.current_animation)
	var op := ap.current_animation_position / maxf(ap.current_animation_length, 0.001) if old != "" else 0.0
	var wc := String(model.get_meta("walk", "Walk"))
	var cur := "Walk" if old == wc else old
	var g := gait_for(speed, cur, wc)
	play(model, g[0], g[1])
	var now := String(ap.current_animation)
	if now != old and GAIT.has(old) and GAIT.has(now):
		ap.seek(fposmod(op - float(GAIT[old][1]) + float(GAIT[now][1]), 1.0) * ap.current_animation_length)

## Uzoqdagi odamlarning animatsiyasini to'xtatib, protsessorni tejash.
## Animatsiya LOD: uzoqda (far=true) AnimationPlayer har kadr o'zi yangilanmaydi, chaqiruvchi
## yig'ilgan vaqt bilan kamroq yangilaydi (8 GB / RTX 3050 noutbukda protsessor yukini kamaytiradi).
static func anim_lod(_model: Node3D, _far: bool, _dt: float) -> void:
	pass   # endi scripts/anim_lod.gd hammasini markazdan boshqaradi

static func set_active(model: Node3D, on: bool) -> void:
	var ap: AnimationPlayer = model.get_meta("ap", null)
	if ap and ap.active != on:
		ap.active = on

## Yurish animatsiyasi (eski API): amp 0 = tik turish, 0.5 yurish, 0.9 yugurish.
static func animate(model: Node3D, phase: float, amp: float) -> void:
	if model.has_meta("ap"):
		locomote(model, 0.0 if amp < 0.05 else (1.4 if amp < 0.7 else 4.0))
		return
	var l: Array = model.get_meta("limbs")
	var s := sin(phase) * amp
	(l[0] as Node3D).rotation.x = s
	(l[1] as Node3D).rotation.x = -s
	(l[2] as Node3D).rotation.x = -s * 0.8
	(l[3] as Node3D).rotation.x = s * 0.8


static var _fits := {}
## Tayyor personaj boshining o'lchami Head suyagi fazosida: [cho'qqi y, yarim eni, old-orqa markazi z].
## Har model uchun bir marta hisoblanadi (soch hisobga olinmaydi: bosh kiyimda soch yashiriladi).
static func _head_fit(path: String, sk: Skeleton3D) -> Array:
	if _fits.has(path):
		return _fits[path]
	var inv := sk.get_bone_global_rest(sk.find_bone("Head")).affine_inverse()
	var top := -1.0
	var pts := []
	var eye := Vector3.ZERO
	var en := 0
	for mi in sk.get_children():
		if not (mi is MeshInstance3D) or (mi as MeshInstance3D).skin == null:
			continue
		if "Hair" in String(mi.name):
			continue
		if "Eyel" in String(mi.name):   # kiprik: ko'z balandligi (ko'zoynak shu yerga)
			for v in (mi as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				var ev: Vector3 = inv * v
				eye = Vector3(eye.x + ev.y, maxf(eye.y, ev.z) if en > 0 else ev.z, 0)
				en += 1
		for v in (mi as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var lv: Vector3 = inv * v
			if absf(lv.x) > 0.2 or lv.y < 0.0 or absf(lv.z) > 0.25:
				continue
			top = maxf(top, lv.y)
			pts.append(lv)
	if top < 0.0:
		top = 0.211
	var w := 0.0
	var z0 := 9.0
	var z1 := -9.0
	for lv in pts:
		if lv.y > top - 0.075 and lv.y < top - 0.06:
			w = maxf(w, absf(lv.x))
			z0 = minf(z0, lv.z)
			z1 = maxf(z1, lv.z)
	var r := [top, w if w > 0.05 else 0.074, (z0 + z1) * 0.5 if z1 > z0 else 0.0075]
	if en > 0:
		r.append(Vector2(eye.x / en, eye.y))   # [3] ko'z: bosh suyagi fazosida (balandlik, oldi z)
	_fits[path] = r
	return r

## Bosh kiyim, ko'zoynak, ro'mol: odamlar bir-biriga o'xshamasin.
static func _accessories(root: Node3D, head: Node3D, opts: Dictionary, hair: Color, female: bool) -> void:
	var hat: String = opts.get("hat", "")
	if hat == "doppi":
		head.add_child(Headwear.doppi())
	elif hat == "furajka":
		Uniforms.cap(head, String(opts.get("uniform", "iib")))
	elif hat == "kepka":
		var col: Color = opts.get("hat_col", Color(0.15, 0.2, 0.32))
		var km := StandardMaterial3D.new()
		km.albedo_color = col
		km.roughness = 0.75
		var c := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.108
		sm.height = 0.12
		sm.is_hemisphere = true
		c.mesh = sm
		c.position = Vector3(0, 0.1, -0.005)
		c.material_override = km
		head.add_child(c)
		var v := MeshInstance3D.new()
		var vm := BoxMesh.new()
		vm.size = Vector3(0.16, 0.012, 0.09)
		v.mesh = vm
		v.position = Vector3(0, 0.105, 0.12)
		v.rotation.x = 0.12
		v.material_override = km
		head.add_child(v)
	elif hat == "telpak":
		head.add_child(Headwear.telpak(opts.get("hat_col", Color(0.12, 0.09, 0.07))))
	elif hat == "romol":
		head.add_child(Headwear.romol(opts.get("hat_col", Color(0.75, 0.2, 0.3)), int(opts.get("romol_pat", 0))))
	if opts.get("glasses", false):
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(0.05, 0.05, 0.06)
		gm.metallic = 0.6
		gm.roughness = 0.3
		for sx in [-1.0, 1.0]:
			var g := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.019
			tm.outer_radius = 0.025
			tm.rings = 12
			tm.ring_segments = 4
			g.mesh = tm
			g.rotation.x = PI / 2.0
			var ey: Vector2 = head.get_meta("eye", Vector2(0.06, 0.083))
			g.position = Vector3(sx * 0.033, ey.x, ey.y + 0.012)
			g.material_override = gm
			head.add_child(g)
		var br := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(0.02, 0.004, 0.004)
		br.mesh = bb
		var ey2: Vector2 = head.get_meta("eye", Vector2(0.06, 0.083))
		br.position = Vector3(0, ey2.x + 0.002, ey2.y + 0.014)
		br.material_override = gm
		head.add_child(br)

## Tasodifiy odam: jins, yosh, bo'y, gavda, teri, soch, kiyim, yurish va turish uslubi.
## Qaytaradi: [shirt, pants, skin, hair, opts] (build() ga beriladi).
static func random_look(rng: RandomNumberGenerator) -> Array:
	var fem := rng.randf() < 0.45
	var r := rng.randf()
	var age := 0 if r < 0.3 else (1 if r < 0.8 else 2)   # 0 yosh, 1 o'rta, 2 keksa
	var skin := Color(0.86, 0.68, 0.53).lerp(Color(0.52, 0.36, 0.26), pow(rng.randf(), 1.3))
	var hairs := [Color(0.04, 0.03, 0.03), Color(0.1, 0.07, 0.05), Color(0.22, 0.15, 0.09), Color(0.35, 0.22, 0.12)]
	var hair: Color = hairs[rng.randi() % hairs.size()]
	if age == 2:
		hair = Color(0.62, 0.6, 0.58).lerp(Color(0.85, 0.85, 0.83), rng.randf())
	elif age == 1 and rng.randf() < 0.3:
		hair = hair.lerp(Color(0.6, 0.6, 0.6), 0.4)
	var shirts_m := [Color(0.88, 0.88, 0.86), Color(0.18, 0.26, 0.45), Color(0.12, 0.12, 0.13), Color(0.32, 0.36, 0.3), Color(0.55, 0.12, 0.12), Color(0.62, 0.55, 0.42), Color(0.3, 0.45, 0.6), Color(0.15, 0.32, 0.25)]
	var shirts_f := [Color(0.75, 0.2, 0.35), Color(0.9, 0.85, 0.75), Color(0.25, 0.4, 0.7), Color(0.55, 0.25, 0.6), Color(0.95, 0.6, 0.2), Color(0.12, 0.12, 0.14), Color(0.2, 0.55, 0.5), Color(0.85, 0.45, 0.5)]
	var shirt: Color = (shirts_f if fem else shirts_m)[rng.randi() % 8]
	shirt = shirt.lerp(Color(rng.randf(), rng.randf(), rng.randf()), 0.12)
	var pants_all := [Color(0.1, 0.1, 0.12), Color(0.18, 0.24, 0.4), Color(0.32, 0.28, 0.22), Color(0.22, 0.22, 0.24), Color(0.4, 0.38, 0.33)]
	var pants: Color = pants_all[rng.randi() % pants_all.size()]
	if fem and rng.randf() < 0.5:
		pants = shirt.darkened(0.25)   # uzun ko'ylak / atlas
	var o := {"female": fem}
	o["height"] = (rng.randf_range(0.9, 1.0) if fem else rng.randf_range(0.95, 1.06)) * (0.97 if age == 2 else 1.0)
	o["girth"] = clampf(rng.randf() * (0.6 if age == 0 else 1.0) + (0.25 if age == 2 else 0.0), 0.0, 1.0) if rng.randf() < 0.6 else 0.0
	o["long_sleeve"] = rng.randf() < (0.8 if fem or age == 2 else 0.5)
	o["pattern"] = 1 if (fem and rng.randf() < 0.3) else (2 if rng.randf() < 0.15 else 0)
	o["beard"] = 0.0 if fem else (rng.randf_range(0.5, 0.95) if age == 2 and rng.randf() < 0.7 else rng.randf() * 0.6)
	o["hair_len"] = (rng.randf_range(0.6, 1.0) if fem else rng.randf_range(0.05, 0.4)) if not (age == 2 and not fem and rng.randf() < 0.4) else 0.0
	o["shoes"] = [Color(0.06, 0.05, 0.05), Color(0.88, 0.88, 0.88), Color(0.3, 0.2, 0.12), Color(0.15, 0.15, 0.2)][rng.randi() % 4]
	o["glasses"] = rng.randf() < (0.35 if age == 2 else 0.12)
	if fem and (age == 2 or rng.randf() < 0.3):
		o["hat"] = "romol"
		o["hat_col"] = [Color(0.75, 0.2, 0.3), Color(0.9, 0.88, 0.82), Color(0.2, 0.3, 0.6), Color(0.15, 0.15, 0.16), Color(0.85, 0.6, 0.2)][rng.randi() % 5]
		o["romol_pat"] = rng.randi() % 5
	elif not fem and age == 2 and rng.randf() < 0.65:
		o["hat"] = "doppi"
	elif not fem and age == 0 and rng.randf() < 0.25:
		o["hat"] = "kepka"
		o["hat_col"] = [Color(0.1, 0.1, 0.12), Color(0.8, 0.15, 0.15), Color(0.9, 0.9, 0.9)][rng.randi() % 3]
	# yurish uslubi
	var walks: Array
	# turish: qo'lini yonga ochib turadigan kliplar (UAL Idle, M_LookAround) olib tashlandi, bo'shashgan turish ko'proq
	var idles: Array
	if age == 2:
		walks = ["M_OldWalk", "M_OldWalk", "Walk"]
		idles = ["M_OldIdle", "M_IdleShift"]
		o["walk_k"] = 0.8
	elif fem:
		walks = ["M_FemWalk", "M_FemWalk", "Walk", "M_HappyWalk"]
		idles = ["M_Idle", "M_IdleShift", "M_Idle", "M_IdleShift", "M_Text", "M_Phone"]
	else:
		walks = ["Walk", "Walk_Formal", "M_HappyWalk", "M_SadWalk", "Walk"]
		idles = ["M_Idle", "M_IdleShift", "M_Bored", "M_Phone", "M_Idle", "M_IdleShift", "M_Text"]
	o["walk"] = walks[rng.randi() % walks.size()]
	o["idle"] = idles[rng.randi() % idles.size()]
	o["age"] = age
	# har odamning o'z skeleti (bo'y, oyoq-qo'l, yelka, vazn, qomat). Alohida rng: qolgan tanlovlar o'zgarmaydi.
	var brng := RandomNumberGenerator.new()
	brng.seed = rng.randi()
	o["body"] = BodyShape.roll(brng, age, fem, float(o["girth"]))
	if season == "Qish" and not o.has("hat") and brng.randf() < 0.5:
		if fem:
			o["hat"] = "romol"   # qishda ro'mol ko'proq
			o["hat_col"] = [Color(0.15, 0.15, 0.16), Color(0.35, 0.12, 0.14), Color(0.2, 0.22, 0.3)][brng.randi() % 3]
			o["romol_pat"] = brng.randi() % 5
		else:
			o["hat"] = "telpak"
			o["hat_col"] = [Color(0.12, 0.09, 0.07), Color(0.3, 0.22, 0.15), Color(0.08, 0.08, 0.08)][brng.randi() % 3]
	# ko'pchilik: haqiqiy kiyimli realistik odamlar (Mixamo), do'ppi/ro'mol ham ularga kiydiriladi.
	if rng.randf() < CHAR_SHARE:
		var pool: Array = CHARS_F if fem else CHARS_M
		if low_mem:
			pool = pool.slice(0, 4)   # kam xotirada kamroq turli model
		if season == "Qish":
			pool = pool.filter(func(c): return not SUMMER_CHARS.has(c))
		elif season == "Yoz":
			pool = pool.filter(func(c): return not WARM_CHARS.has(c))
		if o.has("hat"):
			pool = pool.filter(func(c): return not CAP_CHARS.has(c))
		if not pool.is_empty():
			o["char"] = _pick_char(pool, rng)
			o["height"] = (rng.randf_range(0.94, 1.0) if fem else rng.randf_range(0.97, 1.05)) * (0.97 if age == 2 else 1.0)
			# bir xil model bo'lsa ham kiyim rangi boshqacha (1236): ustki va pastki kiyim, soch
			o["tint_top"] = CLOTH_TINTS[brng.randi() % CLOTH_TINTS.size()]
			if season == "Qish":
				o["tint_top"] = (o["tint_top"] as Color) * 0.72   # qishki kiyim to'qroq
			o["tint_low"] = CLOTH_TINTS[brng.randi() % CLOTH_TINTS.size()]
			o["tint_hair"] = HAIR_TINTS[brng.randi() % HAIR_TINTS.size()]
			o["tint_skin"] = SKIN_TINTS[brng.randi() % SKIN_TINTS.size()]
			o["shave"] = brng.randf() < 0.4
			# maktab yoshidagi bola (1235, 1238): kichik bo'y, nisbatan katta bosh, qisqa oyoq;
			# butun skelet bir xil kichrayadi, shuning uchun kattalar animatsiyasi qo'l-oyoqni cho'zmaydi.
			# Qadami kichik: oyoq sirpanmasin deb animatsiya tezroq (walk_k = 1/bo'y).
			var kpool: Array = (KID_F if fem else KID_M).filter(func(c): return pool.has(c))
			if age == 0 and brng.randf() < 0.18 and not kpool.is_empty():
				o["kid"] = true
				_recent_chars.pop_back()
				var kc: String = kpool[brng.randi() % kpool.size()]
				if kpool.size() > 1 and _recent_chars.size() > 0 and kc == _recent_chars.back():
					kc = kpool[(kpool.find(kc) + 1) % kpool.size()]   # yonma-yon bir xil chiqmasin
				_recent_chars.append(kc)
				o["char"] = kc
				o["height"] = brng.randf_range(0.62, 0.76)
				o["walk_k"] = 1.0 / float(o["height"])
				o.erase("hat")
				o["glasses"] = false
				o["shave"] = true
				o["tint_low"] = Color(0.32, 0.32, 0.38)   # maktab formasi: to'q shim/yubka
				var kb: Dictionary = o["body"]
				kb["head"] = 1.22
				kb["thigh"] = float(kb["thigh"]) * 0.96
				kb["calf"] = float(kb["calf"]) * 0.96
				kb["weight"] = minf(float(kb["weight"]), 0.0)
				kb["slouch"] = 0.0
			# ayollarning bir qismi atlas/adras ko'ylakda (1230); qishda palto kiyiladi
			elif fem and age >= 1 and season != "Qish" and brng.randf() < 0.3:
				o["atlas"] = brng.randi() % 4
				if not o.has("hat") and brng.randf() < 0.5:   # atlasga ko'pincha ro'mol o'raladi
					o["hat"] = "romol"
					o["hat_col"] = ([Color(0.9, 0.88, 0.82), Color(0.15, 0.15, 0.16), Color(0.75, 0.2, 0.3)] as Array)[brng.randi() % 3]
					o["romol_pat"] = brng.randi() % 5
			# keksa erkaklarning bir qismi chopon va belbog'da (1230): kostyumli modelga kiydiriladi
			elif age == 2 and not fem and brng.randf() < 0.35 and pool.has("ch23") and pool.has("ch33"):
				_recent_chars.pop_back()
				o["char"] = "ch23" if brng.randf() < 0.5 else "ch33"
				if not _recent_chars.is_empty() and o["char"] == _recent_chars.back():
					o["char"] = "ch33" if o["char"] == "ch23" else "ch23"   # yonma-yon bir xil chiqmasin
				_recent_chars.append(o["char"])
				o["chopon"] = brng.randi() % 4
	return [shirt, pants, skin, hair, o]

## Realistik shahar odamlari (assets/people/chars/<nom>.scn). Multfilm/kostyumlilari olib tashlangan.
const CHARS_M := ["ch01", "ch06", "ch08", "ch18", "ch21", "ch23", "ch31", "ch33", "ch38", "ch42"]
const CHARS_F := ["ch02", "ch07", "ch13", "ch26", "ch27", "ch37"]
const CHAR_SHARE := 1.0   # yasalgan (multfilmdek) gavda endi ishlatilmaydi: hammasi haqiqiy kiyimli modellar
## Fasl (main yuklanishda o'rnatadi): qishda kalta shim/futbolka yo'q, yozda sviter/xudi kam.
static var season := ""
const SUMMER_CHARS := ["ch01", "ch02", "ch38", "ch42"]
const WARM_CHARS := ["ch08", "ch31"]
## Bolaga mos modellar (yosh yuz, krossovka; poshnali tufli, kal bosh, soqol yo'q)
const KID_M := ["ch21", "ch31", "ch08"]
const KID_F := ["ch02", "ch13", "ch37"]
## Boshida o'z kepkasi/quloqchini bor modellar: ularga do'ppi/ro'mol kiydirilmaydi
const CAP_CHARS := ["ch06", "ch18", "ch42"]
## Kiyim teksturasiga ko'paytiriladigan ranglar (oq = asl rang). Toshkent ko'chasidagi sokin ranglar.
const CLOTH_TINTS := [Color(1, 1, 1), Color(1, 1, 1), Color(0.62, 0.72, 1.0), Color(1.0, 0.68, 0.66), Color(0.74, 0.9, 0.76),
	Color(1.0, 0.92, 0.7), Color(0.72, 0.72, 0.78), Color(0.85, 0.75, 1.0), Color(0.55, 0.55, 0.6), Color(0.9, 0.8, 0.68)]
## Teriga ko'paytiriladigan iliq ranglar: bir model har xil millat/quyoshda qoraygan odamdek (1227)
const SKIN_TINTS := [Color(1, 1, 1), Color(1.0, 0.94, 0.86), Color(0.95, 0.86, 0.76), Color(0.88, 0.76, 0.64), Color(0.8, 0.66, 0.54)]
const HAIR_TINTS := [Color(1, 1, 1), Color(0.55, 0.5, 0.48), Color(0.8, 0.65, 0.5), Color(0.35, 0.33, 0.33)]
## Oxirgi tanlangan modellar: yonma-yon bir xil odam chiqmasin (1236).
static var _recent_chars: Array = []

## Hovuzdan oxirgi tanlanganlarga o'xshamagan modelni oladi (rng bilan, natija takrorlanadigan).
static func _pick_char(pool: Array, rng: RandomNumberGenerator) -> String:
	var keep := mini(pool.size() / 2, 4)
	var c: String = pool[rng.randi() % pool.size()]
	for t in 6:
		if not _recent_chars.has(c):
			break
		c = pool[rng.randi() % pool.size()]
	_recent_chars.append(c)
	while _recent_chars.size() > keep:
		_recent_chars.pop_front()
	return c

## Tayyor personaj meshlariga rang beradi: ustki kiyim, shim, soch (material nusxasi).
static func _tint_char(sk: Skeleton3D, opts: Dictionary) -> void:
	for c in sk.get_children():
		var mi := c as MeshInstance3D
		if mi == null:
			continue
		var n := String(mi.name)
		var t: Color
		if n.contains("Shirt") or n.contains("Hoodie") or n.contains("Sweater") or n.contains("Suit") or n.contains("Cloth"):
			t = opts.get("tint_top", Color.WHITE)
		elif n.contains("Pants") or n.contains("Shorts"):
			t = opts.get("tint_low", Color.WHITE)
		elif n.contains("Hair") or n.contains("Beard"):
			if n.contains("Beard") and opts.get("shave", false):
				mi.visible = false   # soqolini olgan
				continue
			t = opts.get("tint_hair", Color.WHITE)
		elif n.contains("Body") and mi.mesh.get_surface_count() == 1:
			t = opts.get("tint_skin", Color.WHITE)   # teri rangi (bitta yuzali tana)
		else:
			continue
		if t == Color.WHITE:
			continue
		var m := mi.get_active_material(0) as BaseMaterial3D
		if m == null:
			continue
		m = m.duplicate()
		m.albedo_color = m.albedo_color * t
		mi.material_override = m
## 8 GB va kam xotirali kompyuterlarda true (main o'rnatadi)
static var low_mem := false
## O'yinchi uchun kiyim to'plamlari: [nom, ko'rinish]
const PLAYER_OUTFITS := [["Qizil futbolka", "ch42"], ["Qora sviter", "ch31"], ["Qora xudi", "ch06"], ["Polo", "ch01"], ["Sport kostyum", "ch08"], ["Kostyum-shim", "ch33"]]

static var _crowd_rng := RandomNumberGenerator.new()
## Tasodifiy odam yasaydi; shirt berilsa (alfa > 0) kiyim rangi o'sha bo'ladi (jamoa formasi, sotuvchi xalati).
static func random_person(shirt := Color(0, 0, 0, 0), seed := -1) -> Node3D:
	if seed >= 0:
		_crowd_rng.seed = seed
	var lk: Array = random_look(_crowd_rng)
	if shirt.a > 0.0:
		lk[0] = shirt
	return build(lk[0], lk[1], lk[2], lk[3], lk[4])


## Gapirayotgan odam boshi tepasidagi kichik "..." belgisi (matnning o'zi HUD gap yo'lagida).
static func talk_mark(n: Node3D, h := 1.95) -> Label3D:
	var b := Label3D.new()
	b.text = "• • •"
	b.font_size = 40
	b.pixel_size = 0.0035
	b.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	b.modulate = Color(1.0, 0.85, 0.4)
	b.outline_size = 10
	b.outline_modulate = Color(0.05, 0.05, 0.08)
	b.position = Vector3(0, h, 0)
	b.visibility_range_end = 25.0
	n.add_child(b)
	return b


## Hamma realistik odam modellarini oldindan yuklaydi (o'yin vaqtida birinchi ko'rinishda qotmasin).
static func preload_chars() -> void:
	for n in (CHARS_M.slice(0, 4) + CHARS_F.slice(0, 4) if low_mem else CHARS_M + CHARS_F):
		var path := "res://assets/people/chars/%s.scn" % n
		if not _scenes.has(path) and ResourceLoader.exists(path):
			_scenes[path] = load(path)


## Ikki nuqta orasidagi ingichka quvur (velosiped ramasi kabi propslar uchun).
static func _tube(a: Vector3, b: Vector3, r: float, mat: Material) -> MeshInstance3D:
	var t := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = a.distance_to(b)
	c.radial_segments = 6
	t.mesh = c
	t.material_override = mat
	var y := (b - a).normalized()
	var x := y.cross(Vector3(0, 0, 1)) if absf(y.z) < 0.9 else y.cross(Vector3(1, 0, 0))
	x = x.normalized()
	t.transform = Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
	return t
