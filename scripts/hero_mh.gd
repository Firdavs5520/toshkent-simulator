## MakeHuman (CC0) asosidagi realistik qahramon: tana, ko'z, qosh, kiprik, tish, soch kartalari, kiyim.
## Skelet o'yindagi UAL/Quaternius skeleti bilan bir xil (tools/mh/fit.py), shuning uchun hamma animatsiyalar ishlaydi.
extends RefCounted

const Humanoid = preload("res://scripts/humanoid.gd")
const DIR := "res://assets/people/hero_mh/m/"
## tools/mh/fit.py parts.json dagi "hide" tartibi: teri shu kiyim ostida yashiriladi
const HIDE := ["male_casualsuit01", "shoes01", "male_casualsuit03", "male_casualsuit05", "male_worksuit01", "male_elegantsuit01", "shoes02", "shoes03", "shoes04"]
static var _skin: Shader

## Ko'zgu sozlamasidan (hero.gd lug'ati) qahramon: Humanoid.build shu yerga yo'naltiradi (opts.hero, yigit).
static func from_hero(hd: Dictionary) -> Node3D:
	const Hero = preload("res://scripts/hero.gd")
	var r := build({"top": hd.get("mh_top", "male_casualsuit01"), "shoe": hd.get("mh_shoe", "shoes01"), "hair": hd.get("mh_hair", "short02"),
		"skin": Hero.skin_col(hd), "hair_col": Hero.hair_col(hd), "eye": Hero.MH_EYES[clampi(int(hd.get("eye", 0)), 0, Hero.MH_EYES.size() - 1)]})
	apply(r, hd)
	var b: Dictionary = hd.get("body", {})
	var hk := 1.0 + float(b.get("height", 0.0)) * 0.06      # bo'y: +-6 %
	var wk := 1.0 + float(b.get("weight", 0.0)) * 0.07 + float(b.get("muscle", 0.0)) * 0.03
	(r.get_node("Armature") as Node3D).scale = Vector3(wk, hk, wk)
	r.set_meta("walk_k", 1.0 / hk)
	return r

## Ko'zgu surgichlari jonli: teri/soch/ko'z rangi va yuz shakllari (qayta qurmasdan).
static func apply(root: Node3D, hd: Dictionary) -> void:
	const Hero = preload("res://scripts/hero.gd")
	var skin := Hero.skin_col(hd)
	var hair := Hero.hair_col(hd)
	var eye: String = Hero.MH_EYES[clampi(int(hd.get("eye", 0)), 0, Hero.MH_EYES.size() - 1)]
	var face: Dictionary = hd.get("face", {})
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name)
		var m := mi.get_surface_override_material(0)
		if m is ShaderMaterial:
			m.set_shader_parameter("tint", _tint(skin))
			for k in face:
				var v := float(face[k])
				for sg in ["-", "+"]:
					var bi := mi.find_blend_shape_by_name("fs_%s%s" % [k, sg])
					if bi >= 0:
						mi.set_blend_shape_value(bi, maxf(-v, 0.0) if sg == "-" else maxf(v, 0.0))
		elif m is BaseMaterial3D:
			if _is_hair(n):
				m.albedo_color = hair * 3.6
			elif n.contains("eyebrow"):
				m.albedo_color = hair * 2.0
			elif n.contains("high-poly"):
				m.albedo_texture = load("res://assets/people/hero_mh/eyes/%s_eye.png" % eye)

static func _tint(skin: Color) -> Color:
	return Color(skin.r / 0.80, skin.g / 0.60, skin.b / 0.46) * Color(0.84, 0.70, 0.60)

static func _is_hair(n: String) -> bool:
	for k in ["short", "hair", "bob", "long", "ponytail", "afro", "braid"]:
		if n.contains(k):
			return true
	return false

## h: top/shoe/hair (qism nomlari), skin, hair_col (Color), eye (tekstura nomi). Qaytaradi: Node3D (Armature/Skeleton3D + AP), meta "ap".
static func build(h := {}) -> Node3D:
	var root := Node3D.new()
	root.name = "Hero"
	var inst: Node = (load(DIR + "body.glb") as PackedScene).instantiate()
	var arm: Node3D = inst.get_node("Armature")
	inst.remove_child(arm)
	inst.free()
	root.add_child(arm)
	var sk: Skeleton3D = arm.get_node("Skeleton3D")
	var mask := 0
	for part in [String(h.get("top", "male_casualsuit01")), String(h.get("shoe", "shoes01")), String(h.get("hair", "short02"))]:
		if part == "" or not ResourceLoader.exists(DIR + part + ".glb"):
			continue
		var pi: Node = (load(DIR + part + ".glb") as PackedScene).instantiate()
		for mi: MeshInstance3D in pi.find_children("*", "MeshInstance3D", true, false):
			mi.get_parent().remove_child(mi)
			mi.owner = null
			sk.add_child(mi)
			mi.skeleton = NodePath("..")
		pi.free()
		if HIDE.has(part):
			mask |= 1 << HIDE.find(part)
	var skin: Color = h.get("skin", Color(0.80, 0.60, 0.46))
	var hair: Color = h.get("hair_col", Color(0.05, 0.04, 0.035))
	for mi: MeshInstance3D in arm.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i) as BaseMaterial3D
			mi.set_surface_override_material(i, _mat(String(mi.name), src, skin, hair, String(h.get("eye", "jigar")), mask))
	var ap := AnimationPlayer.new()
	ap.name = "AP"
	root.add_child(ap)
	ap.root_node = NodePath("..")
	ap.add_animation_library(&"", Humanoid._anim_lib())
	ap.playback_default_blend_time = 0.2
	ap.play(&"Idle")
	ap.add_to_group(&"hum_ap")
	root.set_meta("ap", ap)
	var head := BoneAttachment3D.new()
	head.bone_name = "Head"
	sk.add_child(head)
	root.set_meta("head", head)
	root.set_meta("walk", "Walk")
	root.set_meta("idle", "Idle")
	root.set_meta("walk_k", 1.0)
	root.set_meta("limbs", [])
	root.set_meta("mh", true)
	return root

static func _mat(n: String, src: BaseMaterial3D, skin: Color, hair: Color, h_eye := "brown", hide_mask := 0) -> Material:
	var m := StandardMaterial3D.new()
	m.albedo_texture = src.albedo_texture if src else null
	m.normal_texture = src.normal_texture if src else null
	m.normal_enabled = m.normal_texture != null
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = 0.75
	if n == "Human":    # teri: tekstura rangini tanlangan teri rangiga suramiz, g'ovak normal + yog'li/quruq joylar
		var sm := ShaderMaterial.new()
		sm.shader = _skin_shader()
		sm.set_shader_parameter("tex", m.albedo_texture)
		sm.set_shader_parameter("pores", load("res://assets/people/hero_mh/skin_pores_n.png"))
		sm.set_shader_parameter("rough", load("res://assets/people/hero_mh/skin_rough.png"))
		sm.set_shader_parameter("hide_mask", hide_mask)
		sm.set_shader_parameter("tint", _tint(skin))
		return sm
	elif _is_hair(n):
		m.albedo_color = hair * 3.6
		_cut(m, 0.35)
		m.roughness = 0.72
		m.metallic_specular = 0.3
		m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
		m.anisotropy_enabled = true
		m.anisotropy = 0.35
	elif n.contains("eyebrow") or n.contains("eyelash"):
		m.albedo_color = hair * 2.0 if n.contains("eyebrow") else Color(0.15, 0.13, 0.12)
		_cut(m, 0.5)
		m.roughness = 1.0
	elif n.contains("high-poly") or n.contains("low-poly"):
		m.roughness = 0.08
		m.albedo_texture = load("res://assets/people/hero_mh/eyes/%s_eye.png" % String(h_eye))
		m.albedo_color = Color(0.8, 0.78, 0.76)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS   # shoh parda shaffof, ichida qorachiq
	elif n.contains("teeth") or n.contains("tongue"):
		m.roughness = 0.35
	return m

static func _cut(m: BaseMaterial3D, t: float) -> void:
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = t
	m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
	m.cull_mode = BaseMaterial3D.CULL_DISABLED

static func _skin_shader() -> Shader:
	if _skin == null:
		_skin = Shader.new()
		_skin.code = """
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D pores : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rough : filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform int hide_mask = 0;
varying flat int bits;
void vertex() {
	bits = int(round(COLOR.r * 255.0)) | (int(round(COLOR.g * 255.0)) << 8);
}
void fragment() {
	if ((bits & hide_mask) != 0) { discard; }
	vec3 c = texture(tex, UV).rgb * tint.rgb;
	ALBEDO = c;
	vec2 puv = UV * 52.0;
	NORMAL_MAP = mix(vec3(0.5, 0.5, 1.0), texture(pores, puv).rgb, 0.3);
	float r = texture(rough, puv * 0.5).r;
	ROUGHNESS = clamp(0.52 + (r - 0.5) * 0.5, 0.35, 0.75);
	SPECULAR = 0.42;
	SSS_STRENGTH = 0.32;
	BACKLIGHT = vec3(0.35, 0.12, 0.08) * 0.25;
	RIM = 0.08;
	RIM_TINT = 0.7;
}
"""
	return _skin
