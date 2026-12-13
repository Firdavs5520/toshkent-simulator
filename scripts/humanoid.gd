extends RefCounted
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
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, (src.surface_get_format(0) & ~Mesh.ARRAY_FORMAT_VERTEX) | Mesh.ARRAY_FORMAT_COLOR | Mesh.ARRAY_FORMAT_TEX_UV2)
	out.surface_set_material(0, src.surface_get_material(0))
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
varying vec4 zc;
varying vec2 zh;
varying vec3 lpos;
void vertex() {
	zc = COLOR;
	zh = UV2;
	lpos = VERTEX;
}
float fabric(vec2 uv) {
	return 0.97 + 0.03 * sin(uv.x * 1400.0) * sin(uv.y * 1400.0);
}
void fragment() {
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
	if female and hl > 0.01:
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
	var ap := AnimationPlayer.new()
	ap.name = "AP"
	root.add_child(ap)
	ap.root_node = NodePath("..")
	ap.add_animation_library(&"", _anim_lib())
	ap.playback_default_blend_time = 0.2
	ap.play(&"Idle")
	ap.seek(_rng.randf() * 2.0, true)
	root.set_meta("ap", ap)
	root.set_meta("limbs", [])
	return root

## Animatsiya: nom va tezlik (blend bilan).
static func play(model: Node3D, anim: String, spd := 1.0) -> void:
	var ap: AnimationPlayer = model.get_meta("ap", null)
	if ap == null:
		return
	if ap.current_animation != anim:
		ap.play(anim, 0.2)
	ap.speed_scale = spd

## Harakat tezligiga (m/s) qarab yurish, yugurish yoki turish.
static func locomote(model: Node3D, speed: float, air := false) -> void:
	if air:
		play(model, "Jump", 1.0)
	elif speed < 0.3:
		play(model, "Idle", 1.0)
	elif speed < 2.6:
		play(model, "Walk", clampf(speed / 1.4, 0.6, 1.6))
	elif speed < 5.0:
		play(model, "Jog_Fwd", clampf(speed / 3.6, 0.8, 1.4))
	else:
		play(model, "Sprint", clampf(speed / 6.0, 0.8, 1.4))

## Uzoqdagi odamlarning animatsiyasini to'xtatib, protsessorni tejash.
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
