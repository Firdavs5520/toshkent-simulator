extends SceneTree
## Mixamo FBX animatsiyalarini o'yin skeletiga (Quaternius UE nomlari) ko'chiradi va
## res://assets/people/mixamo_lib.res ga yozadi. Xom FBX fayllar repoga qo'shilmaydi (Mixamo litsenziyasi).
## Ishga tushirish: godot --headless --path . -s tools/anim/bake_mixamo.gd -- <fbx_papka>
## Usul: har kadrda manba suyaklarining dunyo aylanishi tinch holatdan farqi (delta) olinadi va
## nishon suyagining tinch holatiga qo'llanadi; tos (pelvis) siljishi bo'y nisbati bilan masshtablanadi.

const TARGET := "res://assets/people/Regular_Male_FullBody.gltf"
const OUT := "res://assets/people/mixamo_lib.res"
const FPS := 30.0

## fayl -> [o'yindagi nom, takrorlanadimi, joyida (gorizontal siljish olib tashlanadi)]
const CLIPS := {
	"Entering Car": ["M_EnterCar", false, false],
	"Exiting Car": ["M_ExitCar", false, false],
	"Driving": ["M_Driving", true, true],
	"Standing Idle": ["M_Idle", true, true],
	"Weight Shift": ["M_IdleShift", true, true],
	"Bored": ["M_Bored", true, true],
	"Look Around": ["M_LookAround", true, true],
	"Old Man Idle": ["M_OldIdle", true, true],
	"Old Man Walk": ["M_OldWalk", true, true],
	"Female Walk": ["M_FemWalk", true, true],
	"Catwalk Walk": ["M_CatWalk", true, true],
	"Happy Walk": ["M_HappyWalk", true, true],
	"Sad Walk": ["M_SadWalk", true, true],
	"Sad Idle": ["M_SadIdle", true, true],
	"Drunk Walk": ["M_DrunkWalk", true, true],
	"Drunk Idle": ["M_DrunkIdle", true, true],
	"Injured Walk": ["M_InjWalk", true, true],
	"Talking": ["M_Talk", true, true],
	"Talking On Phone": ["M_Phone", true, true],
	"Texting While Standing": ["M_Text", true, true],
	"Smoking": ["M_Smoke", true, true],
	"Waving": ["M_Wave", true, true],
	"Standing Arguing": ["M_Argue", true, true],
	"Yelling": ["M_Yell", true, true],
	"Clapping": ["M_Clap", true, true],
	"Leaning": ["M_Lean", true, true],
	"Sitting Idle": ["M_Sit", true, true],
	"Stand To Sit": ["M_StandToSit", false, false],
	"Sit To Stand": ["M_SitToStand", false, false],
	"Box Idle": ["M_BoxIdle", true, true],
	"Hit Reaction": ["M_Hit", false, true],
	"Knocked Down": ["M_KnockDown", false, false],
	"Standing Up": ["M_StandUp", false, false],
	"Hip Hop Dancing": ["M_Dance2", true, true],
	"Salsa Dancing": ["M_Dance3", true, true],
	"Start Walking": ["M_StartWalk", false, false],
	"Walk To Stop": ["M_WalkStop", false, false],
	"Run To Stop": ["M_RunStop", false, false],
	"Standing Turn Left 90": ["M_TurnL", false, true],
	"Standing Turn Right 90": ["M_TurnR", false, true],
	"Kneeling": ["M_Kneel", true, true],
	"Pushing": ["M_Pushing", true, true],
	"Angry": ["M_Angry", true, true],
}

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
		m[a + "UpLeg"] = "thigh_" + b
		m[a + "Leg"] = "calf_" + b
		m[a + "Foot"] = "foot_" + b
		m[a + "ToeBase"] = "ball_" + b
	var out := {}
	for k in m:
		out["mixamorig_" + k] = m[k]
	return out

func _globals(sk: Skeleton3D, local: Array) -> Array:
	var g := []
	g.resize(sk.get_bone_count())
	for i in sk.get_bone_count():
		var p := sk.get_bone_parent(i)
		g[i] = local[i] if p < 0 else (g[p] as Transform3D) * (local[i] as Transform3D)
	return g

func _initialize() -> void:
	var dir := ""
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		dir = args[0]
	var troot: Node = (load(TARGET) as PackedScene).instantiate()
	var tsk: Skeleton3D = troot.find_children("*", "Skeleton3D", true, false)[0]
	var tpath := String(troot.get_path_to(tsk))
	var trest := []
	for i in tsk.get_bone_count():
		trest.append(tsk.get_bone_rest(i))
	var tg := _globals(tsk, trest)
	var map := _map()
	var lib := AnimationLibrary.new()
	if ResourceLoader.exists(OUT):
		lib = load(OUT)
	var t_pelvis := tsk.find_bone("pelvis")
	for f in CLIPS:
		var path: String = dir + "/" + String(f) + ".fbx"
		if not FileAccess.file_exists(path):
			print("SKIP ", f)
			continue
		var doc := FBXDocument.new()
		var st := FBXState.new()
		if doc.append_from_file(path, st) != OK:
			print("FAIL ", f)
			continue
		var sroot: Node = doc.generate_scene(st)
		var ssk: Skeleton3D = sroot.find_children("*", "Skeleton3D", true, false)[0]
		var ap: AnimationPlayer = sroot.find_children("*", "AnimationPlayer", true, false)[0]
		var src: Animation = ap.get_animation(ap.get_animation_list()[0])
		var srest := []
		for i in ssk.get_bone_count():
			srest.append(ssk.get_bone_rest(i))
		var sg := _globals(ssk, srest)
		var s_hips := ssk.find_bone("mixamorig_Hips")
		var scale: float = (tg[t_pelvis] as Transform3D).origin.y / (sg[s_hips] as Transform3D).origin.y
		# manba treklari: suyak -> [pos trek, rot trek]
		var tr := {}
		for t in src.get_track_count():
			var bn := String(src.track_get_path(t).get_subname(0))
			var bi := ssk.find_bone(bn)
			if bi < 0:
				continue
			if not tr.has(bi):
				tr[bi] = [-1, -1]
			if src.track_get_type(t) == Animation.TYPE_POSITION_3D:
				tr[bi][0] = t
			elif src.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				tr[bi][1] = t
		# nishon suyaklari ro'yxati (ierarxiya tartibida)
		var pairs := []   # [target idx, source idx]
		for ti in tsk.get_bone_count():
			var tn := tsk.get_bone_name(ti)
			for sn in map:
				if map[sn] == tn:
					var si := ssk.find_bone(sn)
					if si >= 0:
						pairs.append([ti, si])
		var a := Animation.new()
		a.length = src.length
		var cfg: Array = CLIPS[f]
		a.loop_mode = Animation.LOOP_LINEAR if cfg[1] else Animation.LOOP_NONE
		var rt := {}
		for p in pairs:
			var ti: int = p[0]
			var k := a.add_track(Animation.TYPE_ROTATION_3D)
			a.track_set_path(k, NodePath(tpath + ":" + tsk.get_bone_name(ti)))
			rt[ti] = k
		var pt := a.add_track(Animation.TYPE_POSITION_3D)
		a.track_set_path(pt, NodePath(tpath + ":pelvis"))
		var n := int(ceil(src.length * FPS)) + 1
		var hips0 := Vector3.ZERO
		for fi in n:
			var time := minf(fi / FPS, src.length)
			var loc := srest.duplicate()
			for bi in tr:
				var tt: Transform3D = loc[bi]
				var q := tt.basis.get_rotation_quaternion()
				var o := tt.origin
				if tr[bi][1] >= 0:
					q = src.rotation_track_interpolate(tr[bi][1], time)
				if tr[bi][0] >= 0:
					o = src.position_track_interpolate(tr[bi][0], time)
				loc[bi] = Transform3D(Basis(q), o)
			var g := _globals(ssk, loc)
			var tglob := {}
			for p in pairs:
				var ti: int = p[0]
				var si: int = p[1]
				var ds: Quaternion = (g[si] as Transform3D).basis.get_rotation_quaternion() * (sg[si] as Transform3D).basis.get_rotation_quaternion().inverse()
				var gt: Quaternion = ds * (tg[ti] as Transform3D).basis.get_rotation_quaternion()
				tglob[ti] = gt
				var par := tsk.get_bone_parent(ti)
				var pq: Quaternion
				while par >= 0 and not tglob.has(par):
					par = tsk.get_bone_parent(par)
				# ota-suyak aylanishi: animatsiyalangan bo'lsa o'shani, bo'lmasa tinch holat
				var direct := tsk.get_bone_parent(ti)
				if direct >= 0 and tglob.has(direct):
					pq = tglob[direct]
				elif direct >= 0:
					pq = (tg[direct] as Transform3D).basis.get_rotation_quaternion()
				else:
					pq = Quaternion.IDENTITY
				var lq := (pq.inverse() * gt).normalized()
				a.rotation_track_insert_key(rt[ti], time, lq)
			var hp: Vector3 = ((g[s_hips] as Transform3D).origin - (sg[s_hips] as Transform3D).origin) * scale
			if fi == 0:
				hips0 = hp
			if cfg[2]:
				hp.x = 0.0
				hp.z = 0.0
			# pelvis ota-suyagi (root) tinch holatda; uning fazosiga o'tkazamiz
			var par_t: Transform3D = tg[tsk.get_bone_parent(t_pelvis)] if tsk.get_bone_parent(t_pelvis) >= 0 else Transform3D.IDENTITY
			var world_p: Vector3 = (tg[t_pelvis] as Transform3D).origin + hp
			a.position_track_insert_key(pt, time, par_t.affine_inverse() * world_p)
		var name: String = cfg[0]
		if lib.has_animation(name):
			lib.remove_animation(name)
		lib.add_animation(name, a)
		print("BAKED %s len=%.2f frames=%d scale=%.3f hips_move=%s" % [name, a.length, n, scale, str(((g_last_hips(ssk, src, srest, s_hips)) - (sg[s_hips] as Transform3D).origin) * scale)])
		sroot.free()
	ResourceSaver.save(lib, OUT, ResourceSaver.FLAG_COMPRESS)
	print("SAVED ", OUT, " anims=", lib.get_animation_list().size())
	troot.free()
	quit()

func g_last_hips(ssk: Skeleton3D, src: Animation, srest: Array, s_hips: int) -> Vector3:
	for t in src.get_track_count():
		if src.track_get_type(t) == Animation.TYPE_POSITION_3D and String(src.track_get_path(t).get_subname(0)) == ssk.get_bone_name(s_hips):
			return src.position_track_interpolate(t, src.length)
	return (srest[s_hips] as Transform3D).origin
