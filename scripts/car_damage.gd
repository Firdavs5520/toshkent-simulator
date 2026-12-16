extends RefCounted
## Kuzov shikasti (master 1076, 1077): istalgan mashina modelida ishlaydi (Kobra ham, tayyor .glb ham).
##  - Ezilish: zarba tomonida kuzov vertekslari ichkariga botadi (bamper, qanot, eshik), normal ham egiladi,
##    shuning uchun yorug'lik botiqda sinadi. Hisob fon ipida (WorkerThreadPool), kadr qotmaydi.
##  - Oyna yorilishi: kuchli old zarbada old oynada o'rgimchak to'ri kabi yoriq (shader, oyna nusxasi ustida).
## Ma'lumot state.parts[car]: "dents" = [[x,y,z, chuqurlik, yo'nalish x, z], ...], "crack" = [x,y,z] (model lokal).
## Ta'mirda parts tozalanadi va refresh qilinadi.

const R := 0.55           # botiq radiusi, m
const MAX_DENTS := 12

## Zarbani parts ga yozadi (vizualni o'zgartirmaydi; keyin apply()). zone: front/rear/left/right.
## Model lokal: old +z, chap +x (player_car faralari +z da).
static func add_hit(model: Node3D, zone: String, s: float, pd: Dictionary) -> bool:
	if s < 6.0 or model == null:
		return false
	var bb := body_aabb(model, false)
	if bb.size == Vector3.ZERO:
		return false
	var dir: Vector3 = {"front": Vector3(0, 0, 1), "rear": Vector3(0, 0, -1), "left": Vector3(1, 0, 0), "right": Vector3(-1, 0, 0)}.get(zone, Vector3(0, 0, 1))
	var c := bb.get_center()
	var ext := absf(dir.x) * bb.size.x * 0.5 + absf(dir.z) * bb.size.z * 0.5
	var side := Vector3(dir.z, 0, -dir.x)
	var span := absf(side.x) * bb.size.x * 0.5 + absf(side.z) * bb.size.z * 0.5
	# zarba nuqtasi: urilgan tomonda, bamper balandligida, yon tomonga biroz siljigan
	var j := sin(s * 12.9898 + float(pd.get("dents", []).size()) * 4.1)
	var p := c + dir * ext + side * (j * span * 0.45)
	p.y = bb.position.y + bb.size.y * (0.33 if zone in ["front", "rear"] else 0.42)
	var depth := clampf((s - 6.0) * 0.012, 0.03, 0.16)
	var dents: Array = pd.get("dents", [])
	dents.append([p.x, p.y, p.z, depth, dir.x, dir.z])
	while dents.size() > MAX_DENTS:
		dents.pop_front()
	pd["dents"] = dents
	if zone == "front" and s >= 12.0 and not pd.has("crack"):
		var wc := windshield(model, bb)
		if wc != Vector3.INF:
			pd["crack"] = [wc.x + bb.size.x * 0.12 * j, wc.y, wc.z]
	return true

## Old oyna markazi (model lokal): shisha vertekslaridan kuzovning yuqori, old yarmi va o'rta qismi.
## Faralar ham shaffof bo'lishi mumkin, ular past turgani uchun chiqib ketadi. Topilmasa INF.
static func windshield(model: Node3D, bb: AABB) -> Vector3:
	var acc := Vector3.ZERO
	var cnt := 0
	var ymin := bb.position.y + bb.size.y * 0.55
	var cz := bb.get_center().z
	var xmax := bb.size.x * 0.3
	for g in _meshes(model, true):
		var m: Mesh = g.mesh
		if m == null:
			continue
		var xf := _rel(model, g)
		for si in m.get_surface_count():
			for v0 in m.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]:
				var v: Vector3 = xf * v0
				if v.y > ymin and v.z > cz and absf(v.x - bb.get_center().x) < xmax:
					acc += v
					cnt += 1
	return acc / float(cnt) if cnt > 0 else Vector3.INF

## parts bo'yicha modelni yangilaydi: botiqlar asl meshdan qayta hisoblanadi, yoriq qo'yiladi yoki olinadi.
static func apply(model: Node3D, pd: Dictionary) -> void:
	if model == null or not is_instance_valid(model):
		return
	var dents: Array = pd.get("dents", [])
	for mi in _meshes(model, false):
		var orig: Mesh = mi.get_meta("dmg_orig") if mi.has_meta("dmg_orig") else mi.mesh
		if orig == null or not (orig is ArrayMesh or orig is PrimitiveMesh):
			continue
		if dents.is_empty():
			_scuff(mi, Transform3D.IDENTITY, [])
			if mi.has_meta("dmg_orig"):
				mi.mesh = orig
				mi.remove_meta("dmg_orig")
			continue
		var xf := _rel(model, mi)
		var bb := xf * orig.get_aabb()
		var near: Array = []
		for d in dents:
			if bb.grow(R).has_point(Vector3(d[0], d[1], d[2])):
				near.append(d)
		if near.is_empty():
			_scuff(mi, Transform3D.IDENTITY, [])
			if mi.has_meta("dmg_orig"):
				mi.mesh = orig
				mi.remove_meta("dmg_orig")
			continue
		mi.set_meta("dmg_orig", orig)
		_scuff(mi, xf.affine_inverse(), near)
		# massivlar asosiy ipda olinadi (RenderingServer o'qish), og'ir hisob fon ipida
		var arrs: Array = []
		for si in orig.get_surface_count():
			arrs.append([orig.surface_get_primitive_type(si) if orig is ArrayMesh else Mesh.PRIMITIVE_TRIANGLES, orig.surface_get_arrays(si), orig.surface_get_material(si)])
		# fon ipida faqat cho'qqilar hisobi; ArrayMesh asosiy ipda yig'iladi (RenderingServer fon ipidan xavfsiz emas)
		var job := func():
			deform(arrs, xf, near)
			_set_mesh.call_deferred(mi, arrs, orig)
		_tasks = _tasks.filter(func(t): return not WorkerThreadPool.is_task_completed(t) or _done(t))
		_tasks.append(WorkerThreadPool.add_task(job, false, "car dent"))
	for g in _meshes(model, true):
		var old: Node = g.get_node_or_null("Crack")
		if old:
			old.queue_free()
		if pd.has("crack") and g.mesh != null:
			var cp: Array = pd["crack"]
			var cr := MeshInstance3D.new()
			cr.name = "Crack"
			cr.mesh = g.mesh
			cr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var sm := ShaderMaterial.new()
			sm.shader = _crack_shader()
			sm.set_shader_parameter("hit", _rel(model, g).affine_inverse() * Vector3(cp[0], cp[1], cp[2]))
			cr.material_override = sm
			g.add_child(cr)

static func _set_mesh(mi: MeshInstance3D, arrs: Array, orig: Mesh) -> void:
	# kutilayotgan paytda ta'mir bo'lgan bo'lsa (asl meshga qaytgan), eski natijani qo'ymaymiz
	if is_instance_valid(mi) and mi.has_meta("dmg_orig") and mi.get_meta("dmg_orig") == orig:
		var nm := ArrayMesh.new()
		for si in arrs.size():
			nm.add_surface_from_arrays(arrs[si][0], arrs[si][1])
			nm.surface_set_material(si, arrs[si][2])
		mi.mesh = nm
		var sc: MeshInstance3D = mi.get_node_or_null("Scuff")
		if sc:
			sc.mesh = nm

## Botiq atrofida bo'yoq tirnalishi va ko'chishi (ustidagi shaffof qatlam). inv: model -> mesh lokal.
static func _scuff(mi: MeshInstance3D, inv: Transform3D, dents: Array) -> void:
	var sc: MeshInstance3D = mi.get_node_or_null("Scuff")
	var big := mi.mesh != null and mi.mesh.get_aabb().get_longest_axis_size() * mi.scale.x > 0.4   # nishon, raqam kabi mayda qismlar tirnalmaydi
	if dents.is_empty() or not big:
		if sc:
			sc.queue_free()
		return
	if sc == null:
		sc = MeshInstance3D.new()
		sc.name = "Scuff"
		sc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sc.material_override = ShaderMaterial.new()
		sc.material_override.shader = _scuff_shader()
		mi.add_child(sc)
	sc.mesh = mi.mesh
	var pts := PackedVector4Array()
	for k in 4:
		if k < dents.size():
			var d: Array = dents[dents.size() - 1 - k]
			var p: Vector3 = inv * Vector3(d[0], d[1], d[2])
			pts.append(Vector4(p.x, p.y, p.z, clampf(float(d[3]) / 0.1, 0.3, 1.0)))
		else:
			pts.append(Vector4(0, -100, 0, 0))
	sc.material_override.set_shader_parameter("pts", pts)

## Asl meshdan botiqli nusxa (fon ipida chaqirsa bo'ladi: sahnaga tegmaydi). xf: mesh -> model lokal.
## arrs: [[primitive, arrays, material], ...] har surface uchun.
## Botiqlar bo'yicha cho'qqi va normallarni arrs ichida o'zgartiradi (fon ipida xavfsiz: RenderingServer chaqirilmaydi).
static func deform(arrs: Array, xf: Transform3D, dents: Array) -> void:
	var inv := xf.affine_inverse()
	for si in arrs.size():
		var arr: Array = arrs[si][1]
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var has_n := ns.size() == vs.size()
		for vi in vs.size():
			var v: Vector3 = xf * vs[vi]
			var moved := false
			var n: Vector3 = (xf.basis * ns[vi]).normalized() if has_n else Vector3.ZERO
			for d in dents:
				var p := Vector3(d[0], d[1], d[2])
				var r := v.distance_to(p)
				if r >= R:
					continue
				var dir := Vector3(d[4], 0, d[5])
				var k := 1.0 - r / R
				# ezilgan tunuka notekis: ozgina shovqin
				var crumple := 0.75 + 0.25 * sin(v.x * 23.0 + v.y * 31.0 + v.z * 17.0)
				var depth: float = float(d[3]) * k * k * crumple
				v -= dir * depth
				if has_n and r > 0.001:
					var rad := (v - p)
					rad -= dir * rad.dot(dir)
					n = (n - rad.normalized() * (2.0 * float(d[3]) * k / R)).normalized()
				moved = true
			if moved:
				vs[vi] = inv * v
				if has_n:
					ns[vi] = (inv.basis * n).normalized()
		arr[Mesh.ARRAY_VERTEX] = vs
		if has_n:
			arr[Mesh.ARRAY_NORMAL] = ns

## Kuzov (yoki shisha) meshlari qutisi, model lokal koordinatada.
static func body_aabb(model: Node3D, glass: bool) -> AABB:
	var out := AABB()
	var first := true
	for mi in _meshes(model, glass):
		var m: Mesh = mi.get_meta("dmg_orig") if mi.has_meta("dmg_orig") else mi.mesh
		if m == null:
			continue
		var b := _rel(model, mi) * m.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out

## Model ichidagi kuzov meshlari (g'ildirak, salon, chiroqsiz) yoki faqat shisha meshlari.
static func _meshes(model: Node3D, glass: bool) -> Array:
	var out: Array = []
	var stack: Array = [model]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var nm := String(n.name).to_lower()
		if n != model and (nm.contains("wheel") or nm.contains("interior") or nm.contains("tyre") or nm.contains("tire") or nm == "crack" or nm == "scuff" or nm.contains("steer")):
			continue
		for ch in n.get_children():
			stack.append(ch)
		if n is MeshInstance3D and n.visible:
			if _is_glass(n) == glass:
				out.append(n)
	return out

static func _is_glass(mi: MeshInstance3D) -> bool:
	var nm := String(mi.name).to_lower()
	if nm.contains("glass") or nm.contains("window") or nm.contains("windscreen") or nm.contains("shisha"):
		return true
	var mt: Material = mi.material_override
	if mt == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
		mt = mi.get_active_material(0)
	if mt is StandardMaterial3D:
		var sm: StandardMaterial3D = mt
		return sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and sm.albedo_color.a < 0.8 or String(sm.resource_name).to_lower().contains("glass")
	return false

## mesh -> model lokal transform (daraxtda bo'lmasa ham ishlaydi).
static func _rel(model: Node3D, n: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var c: Node = n
	while c != null and c != model:
		if c is Node3D:
			t = (c as Node3D).transform * t
		c = c.get_parent()
	return t

## Fon ipidagi ezilish vazifalari: chiqishda StaticCache kutadi (aks holda mesh RenderingServer o'chgach bo'shaydi, rc 134).
static var _tasks: Array = []
static func _done(t: int) -> bool:
	WorkerThreadPool.wait_for_task_completion(t)
	return false

static var _shader: Shader
static var _sshader: Shader

static func _scuff_shader() -> Shader:
	if _sshader:
		return _sshader
	_sshader = Shader.new()
	_sshader.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;
uniform vec4 pts[4];
uniform float rad = 0.42;
varying vec3 lp;
float hh(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
void vertex() {
	lp = VERTEX;
	VERTEX += NORMAL * 0.002;
}
void fragment() {
	float a = 0.0;
	float bare = 0.0;
	for (int k = 0; k < 4; k++) {
		vec3 d = lp - pts[k].xyz;
		float r = length(d);
		float m = (1.0 - smoothstep(rad * 0.4, rad, r)) * pts[k].w;
		vec3 dir = normalize(vec3(0.9, 0.25 * float(k) - 0.3, 0.4));
		vec3 perp = normalize(cross(dir, vec3(0.0, 1.0, 0.2)));
		float u = dot(d, perp) * 110.0;
		float id = floor(u);
		float w = dot(d, dir);
		float on = step(0.55, hh(vec3(id, float(k), 1.0)));
		float len = rad * (0.15 + 0.45 * hh(vec3(id, 2.0, float(k))));
		float off = (hh(vec3(id, 3.0, float(k))) - 0.5) * rad;
		float scr = on * (1.0 - smoothstep(0.12, 0.3, abs(fract(u) - 0.5))) * (1.0 - smoothstep(len * 0.7, len, abs(w - off)));
		vec3 cell = floor(d * 26.0);
		float cd = length(fract(d * 26.0) - 0.5);
		float chip = step(0.82, hh(cell)) * (1.0 - smoothstep(0.18, 0.34, cd)) * (1.0 - smoothstep(0.0, rad * 0.55, r));
		a = max(a, max(scr * 0.75, chip) * m);
		bare = max(bare, chip * m);
	}
	ALBEDO = mix(vec3(0.18, 0.18, 0.19), vec3(0.72, 0.73, 0.75), bare);
	METALLIC = bare * 0.8;
	ROUGHNESS = 0.55;
	ALPHA = clamp(a, 0.0, 1.0);
}
"""
	return _sshader

static func _crack_shader() -> Shader:
	if _shader:
		return _shader
	_shader = Shader.new()
	# fragment() ichida return yo'q (Compatibility'da kompilyatsiya xatosi tsikliga olib kelgan)
	_shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 hit;
uniform float rad = 0.5;
varying vec3 lp;
varying vec3 ln;
float h1(float x) { return fract(sin(x * 127.1) * 43758.5453); }
void vertex() {
	lp = VERTEX;
	ln = normalize(NORMAL);
	VERTEX += NORMAL * 0.006;
}
void fragment() {
	vec3 d = lp - hit;
	vec3 t = normalize(cross(ln, abs(ln.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
	vec3 b = cross(ln, t);
	vec2 q = vec2(dot(d, t), dot(d, b));
	float r = length(q);
	float a = atan(q.y, q.x);
	float N = 15.0;
	float s = a / 6.28318 * N + sin(r * 37.0 + floor(a / 6.28318 * N) * 3.1) * 0.12;
	float id = floor(s);
	float arc = abs(fract(s) - 0.5) * 6.28318 / N * r;
	float reach = rad * (0.45 + 0.55 * h1(id + 7.0));
	float spoke = (1.0 - smoothstep(0.0008, 0.0028, arc)) * (1.0 - smoothstep(reach * 0.8, reach, r));
	float ring = 0.0;
	for (int k = 0; k < 3; k++) {
		float rk = (0.05 + float(k) * 0.07) * (1.0 + 0.25 * sin(a * 4.0 + float(k) * 2.0 + id));
		ring = max(ring, (1.0 - smoothstep(0.0008, 0.0026, abs(r - rk))) * step(h1(id * 3.0 + float(k)), 0.7));
	}
	float core = 1.0 - smoothstep(0.012, 0.03, r);
	ALBEDO = vec3(0.9, 0.93, 0.95);
	ALPHA = clamp(max(max(spoke, ring * 0.9), core * 0.55), 0.0, 1.0) * 0.85;
}
"""
	return _shader
