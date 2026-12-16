extends RefCounted
## Kasb kiyimi (master 1232): tayyor personaj ustki kiyimini ish kiyimiga aylantiradi.
## Asl teksturaning burmalari saqlanadi (yorqinligi), rangi kasbniki; signal kiyimda ko'krak va
## bel balandligida kumush nur qaytaruvchi chiziqlar (yeng ham shu balandlikda, haqiqiysi kabi).

## kasb -> [rang, chiziqlar bormi]
const JOBS := {
	"farrosh": [Color(1.0, 0.42, 0.06), true],    # ko'cha supuruvchi: to'q sariq signal kurtka
	"quruvchi": [Color(1.0, 0.78, 0.08), true],   # quruvchi: sariq jilet
	"kuryer": [Color(0.32, 0.72, 0.22), false],   # yetkazib beruvchi: yashil kurtka (brendsiz)
	"oquvchi": [Color(0.84, 0.86, 0.89), false],  # maktab formasi (1235): oq ko'ylak, shim/yubka to'q (humanoid kid tint_low)
}

static var _shader: Shader
static var _hair_shader: Shader

## Bo'yalgan (pushti, ko'k) sochni tabiiy rangga o'tkazish: teksturaning yorug'ligi saqlanadi, rangi col.
const HAIR_CODE := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 col : source_color = vec4(0.1, 0.07, 0.05, 1.0);
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float cut = 0.4;
void fragment() {
	vec4 t = texture(tex, UV);
	float l = dot(t.rgb, vec3(0.299, 0.587, 0.114));
	ALBEDO = col.rgb * (0.55 + l * 0.9);
	ROUGHNESS = 0.55;
	SPECULAR = 0.35;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = cut;
}
"""

static func natural_hair(mi: MeshInstance3D, c: Color) -> void:
	var src := mi.get_active_material(0) as BaseMaterial3D
	if src == null:
		return
	if _hair_shader == null:
		_hair_shader = Shader.new()
		_hair_shader.code = HAIR_CODE
	var m := ShaderMaterial.new()
	m.shader = _hair_shader
	m.set_shader_parameter("col", c)
	m.set_shader_parameter("tex", src.albedo_texture)
	m.set_shader_parameter("cut", src.alpha_scissor_threshold)
	mi.material_override = m

const CODE := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 col : source_color = vec4(1.0, 0.4, 0.05, 1.0);
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float bands = 1.0;
uniform float y1 = 1.0;
uniform float y2 = 1.2;
uniform float bw = 0.04;
uniform float uv_stripes = 0.0;   // >0: etak, yo'llar UV.x bo'ylab (tosga ilingan mesh)
uniform float ikat = 0.0;          // >0: chopon yo'llari (tana atrofida burchak bo'yicha, tik)
uniform vec4 col2 : source_color = vec4(0.6, 0.15, 0.12, 1.0);
uniform float plain = 0.0;          // >0: mato burmasi teksturadan olinmaydi (etak)
uniform float atlas = 0.0;         // >0: atlas/adras (abr): to'lqinli tik yo'llar, chegarasi xira
uniform vec4 col3 : source_color = vec4(0.95, 0.8, 0.2, 1.0);
varying vec3 mp;
varying vec3 mn;
void vertex() {
	mp = VERTEX;
	mn = NORMAL;
}
void fragment() {
	vec3 t = texture(tex, UV).rgb;
	// burmalar: piksel yorug'ligi / mato o'rtacha yorug'ligi (eng kichik mip) -> to'q mato ham to'q chiqmaydi
	vec3 avg = textureLod(tex, UV, 12.0).rgb;
	float lum = clamp(dot(t, vec3(0.299, 0.587, 0.114)) / max(dot(avg, vec3(0.299, 0.587, 0.114)), 0.04), 0.6, 1.2);
	if (plain > 0.0) { lum = 1.0; }
	vec3 base = col.rgb;
	if (ikat > 0.0) {
		// tik yo'llar: old/orqada x bo'yicha, yonlarda z bo'yicha (normalga qarab aralashadi)
		float w = smoothstep(0.35, 0.65, abs(mn.x) / (abs(mn.x) + abs(mn.z) + 1e-4));
		float u = uv_stripes > 0.0 ? UV.x * uv_stripes : mix(mp.x, mp.z, w) * ikat;
		float aa = max(fwidth(u), 1e-3);                 // yumshoq chegara: tishli chiqmaydi
		float s1 = abs(fract(u) - 0.5);                  // 0 = yo'l o'rtasi
		base = mix(col.rgb, col2.rgb, 1.0 - smoothstep(0.18 - aa, 0.18 + aa, s1));
		float s2 = abs(fract(u + 0.5) - 0.5);
		base = mix(base, vec3(0.78, 0.7, 0.48), (1.0 - smoothstep(0.03 - aa, 0.03 + aa, s2)) * 0.7);
	}
	if (atlas > 0.0) {
		float w = smoothstep(0.35, 0.65, abs(mn.x) / (abs(mn.x) + abs(mn.z) + 1e-4));
		float u = uv_stripes > 0.0 ? UV.x * uv_stripes : mix(mp.x, mp.z, w) * atlas;
		float y = uv_stripes > 0.0 ? UV.y * 0.55 : mp.y;
		// abr: yo'l to'lqinlanadi, chegarasi tishli-xira (ip bo'yalganda rang oqib ketgandek)
		float v = u + 0.22 * sin(y * 9.0 + floor(u) * 1.3) + 0.07 * sin(y * 63.0 + floor(u) * 2.3);
		float k = floor(v);
		float m0 = mod(k, 3.0);
		float m1 = mod(k + 1.0, 3.0);
		vec3 a = m0 < 0.5 ? col.rgb : (m0 < 1.5 ? col2.rgb : col3.rgb);
		vec3 b2 = m1 < 0.5 ? col.rgb : (m1 < 1.5 ? col2.rgb : col3.rgb);
		base = mix(a, b2, smoothstep(0.76, 0.98, fract(v)));
		base = mix(base, vec3(dot(base, vec3(0.33))), 0.3) * 0.66;   // ipak bo'yog'i: sof RGB emas, biroz bosiq
	}
	vec3 c = base * lum;
	float b = bands * max(step(abs(mp.y - y1), bw), step(abs(mp.y - y2), bw));
	ALBEDO = mix(c, vec3(0.78, 0.8, 0.82), b);
	METALLIC = b * 0.6;
	ROUGHNESS = mix(atlas > 0.0 ? 0.48 : 0.78, 0.3, b);   // atlas ipagi biroz yaltiraydi
}
"""

## model: Humanoid.build natijasi (tayyor personaj); job: PedLife kasb kodi. Boshqa kasbda
## (odam qayta tug'ilganda) avvalgi kiyimi qaytariladi.
static func dress(model: Node3D, job: String) -> bool:
	if not model.has_meta("char") or model.has_meta("atlas"):
		return false   # atlas ko'ylakdagi ayolga ish kiyimi kiydirilmaydi
	if not JOBS.has(job):
		for mi in model.get_meta("ww_meshes", []):
			mi.material_override = mi.get_meta("ww_prev")
		model.remove_meta("ww_meshes")
		return false
	var sk: Skeleton3D = model.find_child("Skeleton3D", true, false)
	if sk == null or sk.find_bone("pelvis") < 0 or sk.find_bone("spine_03") < 0:
		return false
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	var pel := sk.get_bone_global_rest(sk.find_bone("pelvis")).origin.y
	var chest := sk.get_bone_global_rest(sk.find_bone("spine_03")).origin.y
	var span := chest - pel
	var spec: Array = JOBS[job]
	var done := false
	for c in sk.get_children():
		var mi := c as MeshInstance3D
		if mi == null:
			continue
		var n := String(mi.name)
		if not (n.contains("Shirt") or n.contains("Hoodie") or n.contains("Sweater") or n.contains("Suit") or n.contains("Cloth")):
			continue
		if not mi.has_meta("ww_prev"):
			mi.set_meta("ww_prev", mi.material_override)
		var src := mi.get_active_material(0) as BaseMaterial3D
		if mi.material_override is ShaderMaterial:   # allaqachon ish kiyimida: asl teksturani saqlaymiz
			src = null
		var m := ShaderMaterial.new()
		m.shader = _shader
		m.set_shader_parameter("col", spec[0])
		var tx: Texture2D = src.albedo_texture if src != null else (mi.material_override as ShaderMaterial).get_shader_parameter("tex")
		m.set_shader_parameter("tex", tx)
		m.set_shader_parameter("bands", 1.0 if spec[1] else 0.0)
		m.set_shader_parameter("y1", pel + span * 0.55)
		m.set_shader_parameter("y2", pel + span * 1.05)
		m.set_shader_parameter("bw", span * 0.06)
		mi.material_override = m
		done = true
	if done:
		var list: Array = []
		for c in sk.get_children():
			if c is MeshInstance3D and c.has_meta("ww_prev"):
				list.append(c)
		model.set_meta("ww_meshes", list)
	return done


## Chopon ranglari: [asosiy, yo'l rangi]
## atlas uchliklari: qizil-sariq-yashil (xon atlas), ko'k-oq-binafsha, pushti-sariq-qora, yashil-oq-qizil
const ATLAS := [[Color(0.75, 0.08, 0.16), Color(0.95, 0.78, 0.12), Color(0.1, 0.45, 0.25)],
	[Color(0.12, 0.25, 0.7), Color(0.92, 0.92, 0.9), Color(0.45, 0.15, 0.55)],
	[Color(0.88, 0.25, 0.55), Color(0.98, 0.82, 0.2), Color(0.08, 0.07, 0.08)],
	[Color(0.1, 0.5, 0.35), Color(0.95, 0.94, 0.88), Color(0.78, 0.12, 0.12)]]
const CHOPON := [[Color(0.1, 0.13, 0.3), Color(0.45, 0.12, 0.14)], [Color(0.08, 0.22, 0.16), Color(0.5, 0.36, 0.12)],
	[Color(0.3, 0.07, 0.1), Color(0.12, 0.14, 0.32)], [Color(0.12, 0.12, 0.14), Color(0.36, 0.3, 0.2)]]

## Keksa erkak (1230): kostyum pidjagi -> yo'l-yo'l chopon, kamar -> belbog'. kind = CHOPON indeksi.
static func chopon(model: Node3D, kind: int) -> bool:
	var sk: Skeleton3D = model.find_child("Skeleton3D", true, false)
	if sk == null:
		return false
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	var spec: Array = CHOPON[posmod(kind, CHOPON.size())]
	var done := false
	for c in sk.get_children():
		var mi := c as MeshInstance3D
		if mi == null:
			continue
		var n := String(mi.name)
		if n.contains("Suit"):
			var src := mi.get_active_material(0) as BaseMaterial3D
			var m := ShaderMaterial.new()
			m.shader = _shader
			m.set_shader_parameter("col", spec[0])
			m.set_shader_parameter("col2", spec[1])
			m.set_shader_parameter("tex", src.albedo_texture if src != null else null)
			m.set_shader_parameter("bands", 0.0)
			m.set_shader_parameter("ikat", 9.0)   # ~11 sm qadam: keng yo'l + ingichka oltin ip
			mi.material_override = m
			done = true
			_skirt(sk, m)
		elif n.contains("Belt"):
			var bm := StandardMaterial3D.new()
			bm.albedo_color = Color(0.55, 0.42, 0.2) if kind % 2 == 0 else Color(0.62, 0.62, 0.6)
			bm.roughness = 0.9
			mi.material_override = bm
		elif n.contains("Tie"):
			mi.visible = false   # choponga galstuk taqilmaydi
	return done


## Atlas/adras ko'ylak (1230): ustki kiyim abr naqshida, beldan boldirgacha keng etak (ostidan lozim/shim
## ko'rinadi, haqiqiysi kabi). kind = ATLAS rang uchligi.
static func atlas(model: Node3D, kind: int) -> bool:
	var sk: Skeleton3D = model.find_child("Skeleton3D", true, false)
	if sk == null:
		return false
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	var spec: Array = ATLAS[posmod(kind, ATLAS.size())]
	var m: ShaderMaterial = null
	for c in sk.get_children():
		var mi := c as MeshInstance3D
		if mi == null:
			continue
		var n := String(mi.name)
		if not (n.contains("Shirt") or n.contains("Hoodie") or n.contains("Sweater") or n.contains("Cloth")):
			continue
		var src := mi.get_active_material(0) as BaseMaterial3D
		m = ShaderMaterial.new()
		m.shader = _shader
		m.set_shader_parameter("col", spec[0])
		m.set_shader_parameter("col2", spec[1])
		m.set_shader_parameter("col3", spec[2])
		m.set_shader_parameter("tex", src.albedo_texture if src != null else null)
		m.set_shader_parameter("bands", 0.0)
		m.set_shader_parameter("atlas", 11.0)
		mi.material_override = m
	if m == null:
		return false
	_skirt(sk, m, true)
	model.set_meta("atlas", kind)
	return true


## Choponning beldan tizzagacha etagi: tosga ilingan, old tomoni ochiq (oyoqlar yurganda oldinga chiqadi).
## dress = true: atlas ko'ylak etagi, boldirning o'rtasigacha, atrofi yopiq va keng (yurganda oyoq chiqmaydi).
static func _skirt(sk: Skeleton3D, m: Material, dress := false) -> void:
	var pel := sk.find_bone("pelvis")
	var tl := sk.find_bone("thigh_l")
	var tr := sk.find_bone("thigh_r")
	var knee := sk.find_bone("calf_l")
	var foot := sk.find_bone("foot_l")
	if pel < 0 or tl < 0 or tr < 0 or knee < 0 or foot < 0 or sk.has_node("ChoponEtak"):
		return
	var pr := sk.get_bone_global_rest(pel)
	var top := pr.origin.y + 0.02
	var ky := sk.get_bone_global_rest(knee).origin.y
	var bot := ky + 0.02 if not dress else lerpf(ky, sk.get_bone_global_rest(foot).origin.y, 0.45)
	# chap/o'ng son: -X personajning o'ng tomoni (thigh_l +X da)
	var lx := signf(sk.get_bone_global_rest(tl).origin.x)
	var seg := 24
	var rows := 6
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in rows + 1:
		var f := float(j) / rows
		var y := lerpf(top, bot, f)
		var fd := pow(f, 0.6)   # ko'ylak etagi tosdan keyin tez kengayadi: son va tizza ichida qoladi
		var rx := lerpf(0.175, 0.225, f) if not dress else lerpf(0.18, 0.3, fd)
		var rz := lerpf(0.135, 0.19, f) if not dress else lerpf(0.15, 0.27, fd)
		for i in seg + 1:
			# chopon: -160..+160 gradus (0 = orqa), oldida 40 gradus ochiq; ko'ylak: butun aylana
			var a := deg_to_rad(lerpf(-160.0, 160.0, float(i) / seg)) if not dress else TAU * float(i) / seg - PI
			var v := Vector3(sin(a) * rx, y, -cos(a) * rz)   # personaj +Z ga qaraydi, orqasi -Z
			# teri: tepasi tosga, pasti yarmi o'sha tomondagi songa ergashadi (yurganda etak oyoq bilan tebranadi)
			var leg := f * f * 0.6
			var side := clampf(0.5 + sin(a) * lx * 0.9, 0.0, 1.0)
			st.set_bones(PackedInt32Array([0, 1, 2, 0]))
			st.set_weights(PackedFloat32Array([1.0 - leg, leg * side, leg * (1.0 - side), 0.0]))
			st.set_uv(Vector2(float(i) / seg, f))
			st.add_vertex(Vector3(pr.origin.x, 0, pr.origin.z) + v)
	for j in rows:
		for i in seg:
			var a0 := j * (seg + 1) + i
			for q in [a0, a0 + 1, a0 + seg + 2, a0, a0 + seg + 2, a0 + seg + 1]:
				st.add_index(q)
	st.generate_normals()
	var skin := Skin.new()
	for bi in [pel, tl, tr]:
		skin.add_bind(bi, sk.get_bone_global_rest(bi).affine_inverse())
	var mi := MeshInstance3D.new()
	mi.name = "ChoponEtak"
	mi.mesh = st.commit()
	mi.skin = skin
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	var sm := m.duplicate() as ShaderMaterial
	sm.set_shader_parameter("uv_stripes", 10.0 if not dress else 14.0)
	sm.set_shader_parameter("plain", 1.0 if dress else 0.0)   # ko'ylak etagida ustki kiyim teksturasi dog' bo'lib chiqardi
	mi.material_override = sm


