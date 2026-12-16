extends SceneTree
## Yurish kliplarining tabiiy tezligi (m/s): tayanch oyoq yerda orqaga sirpanish tezligi.
## Oyoq sirpanmasligi uchun speed_scale = harakat tezligi / shu qiymat bo'lishi kerak.
## godot --headless --path . -s tools/anim/measure_gait.gd -- Walk Jog_Fwd Sprint
const Humanoid = preload("res://scripts/humanoid.gd")
const N := 48

func _init() -> void:
	await process_frame
	var p := Humanoid.build(Color.RED, Color.BLUE, Color(0.8, 0.6, 0.46), Color.BLACK, {"char": "ch42"})
	root.add_child(p)
	var ap: AnimationPlayer = p.get_meta("ap")
	var sk: Skeleton3D = p.get_node("Armature/Skeleton3D")
	ap.playback_default_blend_time = 0.0
	for clip in OS.get_cmdline_user_args():
		if not ap.has_animation(clip):
			print("GAIT ", clip, " missing")
			continue
		var L := ap.get_animation(clip).length
		var ys := {"foot_l": [], "foot_r": []}
		var zs := {"foot_l": [], "foot_r": []}
		var hz := []
		ap.play(clip, 0.0)
		ap.speed_scale = 0.0
		for i in N:
			ap.seek(L * i / N, true)
			ap.advance(0.0)
			await process_frame
			sk.force_update_all_bone_transforms()
			for b in ys:
				var o := sk.get_bone_global_pose(sk.find_bone(b)).origin
				ys[b].append(o.y)
				zs[b].append(o.z)
			hz.append(sk.get_bone_global_pose(sk.find_bone("pelvis")).origin.z)
		# har oyoq: yerga yaqin va orqaga yurgan eng uzun uzluksiz bo'lak, v = masofa / vaqt
		var vs := []
		for b in ys:
			var ymin: float = ys[b].min()
			var best := 0
			var bv := 0.0
			for s0 in N:
				var n := 0
				while n < N - 1:
					var i := (s0 + n) % N
					var j := (i + 1) % N
					if ys[b][i] > ymin + 0.06 or zs[b][j] >= zs[b][i]:
						break
					n += 1
				if n > best:
					best = n
					bv = (zs[b][s0] - zs[b][(s0 + n) % N]) / (L * n / N)
			vs.append(bv)
		var med: float = (vs[0] + vs[1]) * 0.5
		if OS.has_environment("GAIT_RAW"):
			for i in N:
				print("RAW %d ly=%.3f lz=%.3f ry=%.3f rz=%.3f" % [i, ys["foot_l"][i], zs["foot_l"][i], ys["foot_r"][i], zs["foot_r"][i]])
		# faza: chap oyoq eng oldinda bo'lgan payt (0..1), kliplar orasida qadamni moslash uchun
		var fz: Array = zs["foot_l"]
		var ph := float(fz.find(fz.max())) / N
		print("GAIT %s len=%.3f v=%.2f L=%.2f R=%.2f phase=%.3f pelvis_dz=%.2f" % [clip, L, med, vs[0], vs[1], ph, hz[N - 1] - hz[0]])
	quit()
