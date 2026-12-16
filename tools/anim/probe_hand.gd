extends SceneTree
## O'ng qo'l (hand_r) fazosida: chap qo'lgacha o'rta nuqta va dunyo yo'nalishlari. Buyum (prop) joyini topish uchun.
## godot --headless --path . -s tools/anim/probe_hand.gd -- <klip> <vaqt> [dasta qaraydigan nuqta x,y,z]
const Humanoid = preload("res://scripts/humanoid.gd")

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	await process_frame
	var p := Humanoid.build(Color.RED, Color.BLUE, Color(0.8, 0.6, 0.46), Color.BLACK, {"char": "ch42"})
	root.add_child(p)
	var ap: AnimationPlayer = p.get_meta("ap")
	ap.playback_default_blend_time = 0.0
	ap.play(a[0], 0.0)
	ap.seek(float(a[1]) if a.size() > 1 else 0.0, true)
	ap.advance(0.0)
	ap.speed_scale = 0.0
	for i in 4:
		await process_frame
	var sk: Skeleton3D = p.get_node("Armature/Skeleton3D")
	sk.force_update_all_bone_transforms()
	var hr := sk.get_bone_global_pose(sk.find_bone("hand_r"))
	var hl := sk.get_bone_global_pose(sk.find_bone("hand_l"))
	var inv := hr.affine_inverse()
	print("PROBE ", ap.current_animation, " ", ap.has_animation(a[0]), " mid_in_r=", inv * ((hr.origin + hl.origin) * 0.5), " up_in_r=", (hr.basis.inverse() * Vector3.UP).normalized(),
		" fwd_in_r=", (hr.basis.inverse() * Vector3(0, 0, 1)).normalized(), " hr=", hr.origin, " hl=", hl.origin)
	var mr := sk.get_bone_global_pose(sk.find_bone("middle_01_r")).origin
	var ml := sk.get_bone_global_pose(sk.find_bone("middle_01_l")).origin
	# kitob: ikki kaft o'rtasida, yuzi ko'zga qaragan; soyabon: musht ichidan boshga qarab
	var bn := Vector3(0, 0.75, -0.66).normalized()
	var bc := (mr + ml) * 0.5 + bn * 0.03
	var bx := Vector3(1, 0, 0)
	print("BOOK ", inv * Transform3D(Basis(bx, bn.cross(bx).normalized() * -1.0, bn).orthonormalized(), bc))
	var g := (hr.origin + mr) * 0.5
	var tgt := Vector3(0, 1.95, 0.02)
	if a.size() > 2:
		var c := a[2].split(",")
		tgt = Vector3(float(c[0]), float(c[1]), float(c[2]))
	var ud := (tgt - g).normalized()
	var ux := ud.cross(Vector3(0, 0, 1)).normalized()
	print("UMB ", inv * Transform3D(Basis(ux, ud, ux.cross(ud)).orthonormalized(), g), " g=", g, " mr=", mr)
	quit()
