class_name HeadLook
extends SkeletonModifier3D
## O'yinchi boshini yaqin turgan odamga buradi (ro'yxatdagi 1223): 5 m ichida, oldinda turgan
## eng yaqin odam. Bo'yin 40%, bosh 60%, burchak cheklangan, silliq kirib-chiqadi.
## Ulash: HeadLook.attach(model). Odamlar "hum_ap" guruhidan (humanoid.gd) topiladi.

const RANGE := 5.0
const FOV_DOT := 0.15        # oldinga yo'nalishdan ~80 gradusgacha
const MAX_ANGLE := 1.05      # ~60 gradus
const SCAN := 0.25           # odam qidirish oralig'i (s)
const BLEND := 4.0           # kirish/chiqish tezligi (1/s)

var enabled := true
var target: Node3D = null
var _w := 0.0
var _scan := 0.0
var _head := -1
var _neck := -1
var _fwd_head := Vector3.FORWARD

static func attach(model: Node3D) -> HeadLook:
	var sk: Skeleton3D = model.find_child("Skeleton3D", true, false)
	if sk == null or sk.find_bone("Head") < 0:
		return null
	for c in sk.get_children():
		if c is HeadLook:
			return c
	var h := HeadLook.new()
	h.name = "HeadLook"
	sk.add_child(h)
	return h

func _ready() -> void:
	var sk := get_parent() as Skeleton3D
	_head = sk.find_bone("Head")
	_neck = sk.find_bone("neck_01")
	# dam holatida yuz +Z ga qaraydi: shu yo'nalishni bosh suyagi fazosida saqlaymiz
	var rest := Transform3D.IDENTITY
	var b := _head
	while b >= 0:
		rest = sk.get_bone_rest(b) * rest
		b = sk.get_bone_parent(b)
	_fwd_head = rest.basis.inverse() * Vector3(0, 0, 1)

## Eng yaqin oldindagi odam (o'zidan tashqari).
func _pick(sk: Skeleton3D) -> Node3D:
	var me := sk.global_position
	var fwd := sk.global_transform.basis.z.normalized()
	var best: Node3D = null
	var bd := RANGE
	for ap in get_tree().get_nodes_in_group(&"hum_ap"):
		var m := (ap as Node).get_parent() as Node3D
		if m == null or not m.is_visible_in_tree() or m.is_ancestor_of(sk):
			continue
		var d := m.global_position - me
		var dist := d.length()
		if dist < 0.4 or dist > bd or fwd.dot(d / dist) < FOV_DOT:
			continue
		bd = dist
		best = m
	return best

func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or _head < 0 or not sk.is_inside_tree():
		return
	_scan -= delta
	if _scan <= 0.0:
		_scan = SCAN
		target = _pick(sk) if enabled else null
	var want := 1.0 if target != null and is_instance_valid(target) else 0.0
	_w = move_toward(_w, want, delta * BLEND)
	if _w <= 0.001 or target == null or not is_instance_valid(target):
		return
	var hg := sk.get_bone_global_pose(_head)
	var aim := sk.global_transform.affine_inverse() * (target.global_position + Vector3.UP * 1.55)
	var cur := (hg.basis * _fwd_head).normalized()
	var dir := (aim - hg.origin).normalized()
	var ang := minf(cur.angle_to(dir), MAX_ANGLE) * _w
	if ang < 0.01:
		return
	var ax := cur.cross(dir).normalized()
	for pair in [[_neck, 0.4], [_head, 0.6]]:
		var bi: int = pair[0]
		if bi < 0:
			continue
		var g := sk.get_bone_global_pose(bi)
		g.basis = Basis(ax, ang * float(pair[1])) * g.basis
		sk.set_bone_global_pose(bi, g)
		sk.force_update_bone_child_transform(bi)
