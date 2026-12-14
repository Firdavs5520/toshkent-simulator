extends Node
## Odamlar animatsiyasi LOD (qotishga qarshi, 2026-12-14).
## Shaharda 300+ odam bor, har birining AnimationPlayer i har kadr skeletni hisoblasa protsessor
## to'lib qoladi (RTX 3050 noutbukda kadr ~60 ms bo'lgan). Bu tugun hammasini qo'lda yangilaydi:
## yaqindagilar har kadr, uzoqroqdagilar 2/4/8 kadrda bir (yig'ilgan vaqt bilan, harakat tezligi
## o'zgarmaydi), kamera orqasidagilar yana kamroq. Uzoqdagilarning soyasi ham o'chadi.
## Humanoid.build har AnimationPlayer ni "hum_ap" guruhiga qo'shadi.

const SpikeLog = preload("res://scripts/spike_log.gd")
const BodyShape = preload("res://scripts/body_shape.gd")

## Masofa chegaralari (m): shu masofagacha har kadr / har 2 / har 4 kadrda, undan narida har 8 kadrda.
@export var near_d := 20.0
@export var mid_d := 45.0
@export var far_d := 90.0
## Shu masofadan narida odam soya tashlamaydi.
@export var shadow_d := 30.0

var _aps: Array = []
var _scan_t := 0.0
var _frame := 0
## ap instance id -> [yig'ilgan vaqt, soya yoqilganmi]
var _st := {}
## Oxirgi kadrda nechta animatsiya yangilandi (o'lchov uchun).
var updated := 0

func _ready() -> void:
	process_priority = 200          # harakat skriptlaridan keyin
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(dt: float) -> void:
	SpikeLog.begin("anim_lod")
	_run(dt)
	SpikeLog.end()

func _run(dt: float) -> void:
	_scan_t -= dt
	if _scan_t <= 0.0:
		_scan_t = 0.5
		_aps = get_tree().get_nodes_in_group(&"hum_ap")
		if _st.size() > _aps.size() * 2 + 64:
			_st.clear()
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var cp := cam.global_position
	var fwd := -cam.global_basis.z
	_frame += 1
	updated = 0
	for o in _aps:
		if not is_instance_valid(o):
			continue
		var ap := o as AnimationPlayer
		if ap == null or not ap.is_inside_tree():
			continue
		if ap.callback_mode_process != AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL:
			ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		if not ap.active or not ap.can_process():
			continue
		var root := ap.get_parent() as Node3D
		if root == null:
			continue
		var id := ap.get_instance_id()
		var s: Array = _st.get(id, [0.0, true])
		if not _st.has(id):
			_st[id] = s
		s[0] = float(s[0]) + dt
		if not root.is_visible_in_tree():
			continue
		var d := root.global_position - cp
		var dist := d.length()
		var step := 1
		if dist > far_d:
			step = 8
		elif dist > mid_d:
			step = 4
		elif dist > near_d:
			step = 2
		# kamera orqasida: ko'rinmaydi, kamroq yangilaymiz
		if dist > 8.0 and d.dot(fwd) < -0.25 * dist:
			step = maxi(step * 2, 4)
		var sh := dist < shadow_d
		if sh != bool(s[1]):
			s[1] = sh
			_set_shadow(root, sh)
		if step > 1 and (_frame + id) % step != 0:
			continue
		ap.advance(minf(float(s[0]), 0.5))
		BodyShape.post_pose(root)      # qomat: bukchayish, bosh qiyshayishi
		s[0] = 0.0
		updated += 1

func _set_shadow(root: Node3D, on: bool) -> void:
	var ms: Array = root.get_meta("lod_meshes", [])
	if ms.is_empty():
		ms = root.find_children("*", "MeshInstance3D", true, false)
		root.set_meta("lod_meshes", ms)
	var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for m in ms:
		if is_instance_valid(m):
			(m as GeometryInstance3D).cast_shadow = mode
