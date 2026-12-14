## Yo'lda yorug' chiziq (shisha maslahati 45, ixtiyoriy): GPS yo'nalishi yo'l ustida ingichka havorang
## nur bo'lib oqadi. O'yinchidan 260 m oldinga, uchi so'nadi. Sozlama: "route_line" (Interfeys).
extends Node3D

const AHEAD := 260.0
const STEP := 3.0
const WIDTH := 0.8
const Y := 0.11

const SH := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
uniform vec4 col : source_color = vec4(0.45, 0.85, 1.0, 1.0);
uniform float strength = 0.6;
varying float along;
varying float across;
void vertex() {
	along = UV.x;
	across = UV.y;
}
void fragment() {
	// o'rtasi yorug', chetlari yumshoq; oldinga oqayotgan mayin to'lqin
	float edge = 1.0 - smoothstep(0.15, 1.0, abs(across * 2.0 - 1.0));
	float flow = 0.65 + 0.35 * sin(along * 0.45 - TIME * 4.0);
	float fade_near = smoothstep(2.0, 9.0, along);
	float fade_far = 1.0 - smoothstep(170.0, 260.0, along);
	ALBEDO = col.rgb;
	ALPHA = strength * edge * flow * fade_near * fade_far;
}
"""

var main
var mi: MeshInstance3D
var _last_sig := 0
var _t := 0.0

func setup(m) -> void:
	main = m
	mi = MeshInstance3D.new()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = SH
	mat.shader = sh
	mi.material_override = mat
	add_child(mi)
	mi.visible = false

func enabled() -> bool:
	return bool(main.settings.data.get("route_line", true))

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	var on: bool = enabled() and main.running and main.target != null and main.route.size() >= 2 and main.interiors.inside == ""
	mi.visible = on
	if not on:
		return
	var pp: Vector3 = main.player_pos()
	var sig := hash([main.route.size(), main.route[0], main.route[main.route.size() - 1], snappedf(pp.x, 4.0), snappedf(pp.z, 4.0)])
	if sig == _last_sig:
		return
	_last_sig = sig
	mi.mesh = build(main.route, Vector2(pp.x, pp.z))

## Yo'l nuqtalaridan lenta: o'yinchiga eng yaqin nuqtadan boshlab AHEAD metr, har STEP metrda bo'linadi.
static func build(r: PackedVector2Array, from: Vector2) -> ArrayMesh:
	var pts := PackedVector2Array()
	# eng yaqin bo'lak
	var bi := 0
	var bd := INF
	for i in r.size() - 1:
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(from, r[i], r[i + 1])
		var d := q.distance_to(from)
		if d < bd:
			bd = d
			bi = i
	var start: Vector2 = Geometry2D.get_closest_point_to_segment(from, r[bi], r[bi + 1])
	pts.append(start)
	var acc := 0.0
	var prev := start
	for i in range(bi + 1, r.size()):
		var seg: float = prev.distance_to(r[i])
		var n := maxi(1, int(ceil(seg / STEP)))
		for k in range(1, n + 1):
			var p: Vector2 = prev.lerp(r[i], float(k) / n)
			acc += pts[pts.size() - 1].distance_to(p)
			pts.append(p)
			if acc >= AHEAD:
				break
		prev = r[i]
		if acc >= AHEAD:
			break
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if pts.size() < 2:
		return null
	var along := 0.0
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	var us := PackedFloat32Array()
	for i in pts.size():
		var a := pts[maxi(0, i - 1)]
		var b := pts[mini(pts.size() - 1, i + 1)]
		var dir := (b - a).normalized()
		var nrm := Vector2(-dir.y, dir.x) * WIDTH * 0.5
		if i > 0:
			along += pts[i - 1].distance_to(pts[i])
		left.append(Vector3(pts[i].x + nrm.x, Y, pts[i].y + nrm.y))
		right.append(Vector3(pts[i].x - nrm.x, Y, pts[i].y - nrm.y))
		us.append(along)
	for i in pts.size() - 1:
		var l0 := left[i]; var r0 := right[i]; var l1 := left[i + 1]; var r1 := right[i + 1]
		for v in [[l0, us[i], 0.0], [r0, us[i], 1.0], [l1, us[i + 1], 0.0], [r0, us[i], 1.0], [r1, us[i + 1], 1.0], [l1, us[i + 1], 0.0]]:
			st.set_uv(Vector2(v[1], v[2]))
			st.set_normal(Vector3.UP)
			st.add_vertex(v[0])
	return st.commit()
